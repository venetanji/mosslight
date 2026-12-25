extends RefCounted

const Party=preload("res://game/party.gd")
const Wire=preload("res://net/wire.gd")
const INVITE_MS=300000
const SILENCE=3000
const GRACE=60000
var boundary=preload("res://net/boundary.gd").new()
var until=0
var suspended=false
var epoch=0
var retries=0
var sync_pending=false
var socket=WebSocketMultiplayerPeer.new()
var party
var invite
var expires
var layout
var ids=[0,0]
var tokens=["",""]
var ready=[false,false]
var ack=[0,0]
var queued=[[],[]]
var pending={}
var last_seen=[0,0]
var limits={}
var payload_bytes=0
var sent=0
var dropped=0
var failed=false

func _init(cast,number,top,code,recipe=Party.IDs.EXPANDED):
    party=Party.new(cast,number,top,recipe)
    invite=code
    expires=Time.get_ticks_msec()+INVITE_MS
    layout=Wire.layout(party.actors[0])

func listen(port,address,key,cert):
    checkpoint()
    if failed: return ERR_CANT_CREATE
    if invite.length()<10 or not key or not cert: return ERR_INVALID_PARAMETER
    socket.peer_connected.connect(connected)
    socket.peer_disconnected.connect(disconnected)
    socket.handshake_timeout=4
    socket.max_queued_packets=96
    return socket.create_server(port,address,TLSOptions.server(key,cert))

func connected(id):
    if pending.size()>=ids.size()*2:
        socket.disconnect_peer(id,true)
        return
    pending[id]=Time.get_ticks_msec()+5000

func disconnected(id):
    pending.erase(id)
    var seat=ids.find(id)
    if seat<0: return
    ids[seat]=0
    if not until and not suspended: until=Time.get_ticks_msec()+GRACE
    freeze()

func freeze():
    epoch+=1
    ready=[false,false]
    queued=[[],[]]
    party.ready=[-1,-1]
    party.rescue=[0,0]
    party.votes=[false,false]
    party.paused=false
    for actor in party.actors:
        actor.buffer=0
        actor.attack_buffer=0
        actor.dash_buffer=0
        actor.cut_buffer=0
        actor.sprinting=false
    # Both sockets may be closing inside the same poll. Wait until Godot
    # finishes processing disconnections before notifying surviving seats.
    sync_pending=true

func checkpoint():
    if not boundary.capture(party):
        failed=true
        push_error("Party checkpoint write failed")

func rewind(wipe):
    var restored=boundary.restore(party.actors[0].cast)
    if not restored:
        failed=true
        push_error("Party checkpoint incompatible")
        return
    restored.tick=party.tick
    party=restored
    layout=Wire.layout(party.actors[0])
    if wipe:
        retries+=1
        for g in party.actors: g.hp=g.max_hp
    else:
        suspended=true
        until=0
    freeze()

func expire(now):
    if until and now>=until:
        rewind(false)

func reject(id):
    disconnected(id)
    socket.disconnect_peer(id,true)

func send(id,message):
    if not id: return
    var peer=socket.get_peer(id)
    if not peer or peer.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
    socket.set_target_peer(id)
    var bytes=var_to_bytes(message)
    if socket.put_packet(bytes)!=OK:
        reject(id)
        return
    payload_bytes+=bytes.size()
    sent+=1

func snapshot(i):
    send(ids[i],["state",layout,ack[i],ready.all(func(b):return b),Wire.snapshot(party),epoch])

func join(id,fields,now):
    var addr=socket.get_peer_address(id)
    var limit=limits.get(addr,[now,0])
    if now-limit[0]>=60000: limit=[now,0]
    limit[1]+=1
    limits[addr]=limit
    if limit[1]>8 or fields.size()!=4 or fields[0] not in ["join","resume"] or fields[1]!=Wire.PROTOCOL:
        reject(id)
        return
    if party.recipe not in fields[3].split(","):
        reject(id)
        return
    var seat=-1
    if fields[0]=="resume" and fields[2].length()==48:
        seat=tokens.find(fields[2])
    elif fields[0]=="join" and now<expires and fields[2]==invite:
        seat=tokens.find("")
    if failed or seat<0 or ids[seat]:
        reject(id)
        return
    ids[seat]=id
    tokens[seat]=Crypto.new().generate_random_bytes(24).hex_encode()
    if 0 not in ids:
        until=0
        suspended=false
    last_seen[seat]=now
    pending.erase(id)
    var g=party.actors[0]
    send(id,["seat",Wire.PROTOCOL,seat,tokens[seat],g.world_seed,g.top,party.recipe])
    snapshot(seat)

func receive(i,fields):
    if not ready[i]:
        if fields.size()==3 and fields[0]=="ok" and fields[1]==layout and fields[2]==str(epoch):
            ready[i]=true
            if ready[1-i] and not party.tick and 0 not in ids: print("Both party seats ready / ",party.recipe)
            return true
        return false
    if not ready[1-i]: return false
    var q=queued[i]
    var frame=Wire.decode(fields,epoch,ack[i] if q.is_empty() else q.back().seq)
    if not frame or q.size()>=12:
        dropped+=1
        return false
    q.append(frame)
    return true

func advance():
    if failed or party.ended or not ready[0] or not ready[1]: return
    var inputs=[]
    for i in ids.size():
        var f={} if queued[i].is_empty() else queued[i].pop_front()
        if f: ack[i]=f.seq
        inputs.append(f)
    var before=party.transitions
    var revision=party.revision
    party.step(inputs)
    if party.ended and party.actors[0].hp<=0:
        rewind(true)
        return
    if before!=party.transitions or revision!=party.revision:
        epoch+=1
        queued=[[],[]]
        ready=[false,false]
        layout=Wire.layout(party.actors[0])
        checkpoint()

func poll():
    var now=Time.get_ticks_msec()
    expire(now)
    socket.poll()
    for id in pending.keys():
        if pending[id]<now: reject(id)
    for addr in limits.keys():
        if now-limits[addr][0]>60000: limits.erase(addr)
    var counts={}
    for n in mini(64,socket.get_available_packet_count()):
        var id=socket.get_packet_peer()
        var bytes=socket.get_packet()
        if id not in pending and id not in ids: continue
        counts[id]=counts.get(id,0)+1
        # Terrain generation can stall polling and batch legitimate packets.
        if counts[id]>16:
            dropped+=1
            continue
        if bytes.size()>128:
            reject(id)
            continue
        var fields=bytes.get_string_from_ascii().split(" ")
        if id in pending:
            join(id,fields,now)
            continue
        var i=ids.find(id)
        if i<0: continue
        if fields[0]=="ping" or receive(i,fields): last_seen[i]=now
    for i in ids.size():
        if ids[i] and now-last_seen[i]>SILENCE: reject(ids[i])

func tick():
    poll()
    var before=epoch
    var tick_before=party.tick
    advance()
    if sync_pending:
        sync_pending=false
        for i in 2:
            if ids[i]: snapshot(i)
        return
    if tick_before==party.tick: return
    if party.tick%3==0 or party.ended or before!=epoch:
        for i in 2: snapshot(i)
