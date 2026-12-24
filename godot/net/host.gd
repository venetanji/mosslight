extends RefCounted

const Party=preload("res://game/party.gd")
const Wire=preload("res://net/wire.gd")
const INVITE_MS=300000
const SILENCE=3000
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

func _init(cast,number,top,code):
    party=Party.new(cast,number,top)
    invite=code
    expires=Time.get_ticks_msec()+INVITE_MS
    layout=Wire.layout(party.actors[0])

func listen(port,address,key,cert):
    if invite.length()<10 or not key or not cert: return ERR_INVALID_PARAMETER
    socket.peer_connected.connect(connected)
    socket.peer_disconnected.connect(disconnected)
    socket.handshake_timeout=4
    socket.max_queued_packets=96
    return socket.create_server(port,address,TLSOptions.server(key,cert))

func connected(id):
    if pending.size()>=4:
        socket.disconnect_peer(id,true)
        return
    pending[id]=Time.get_ticks_msec()+5000

func disconnected(id):
    pending.erase(id)
    var seat=ids.find(id)
    if seat<0: return
    ids[seat]=0
    ready[seat]=false
    queued=[[],[]]
    failed=true

func reject(id):
    disconnected(id)
    socket.disconnect_peer(id,true)

func send(id,message):
    if not id: return
    socket.set_target_peer(id)
    var bytes=var_to_bytes(message)
    if socket.put_packet(bytes)!=OK:
        reject(id)
        return
    payload_bytes+=bytes.size()
    sent+=1

func snapshot(i):
    send(ids[i],["state",layout,ack[i],ready.all(func(b):return b),Wire.snapshot(party)])

func join(id,fields,now):
    var addr=socket.get_peer_address(id)
    var limit=limits.get(addr,[now,0])
    if now-limit[0]>=60000: limit=[now,0]
    limit[1]+=1
    limits[addr]=limit
    if limit[1]>8 or fields.size()!=3 or fields[0]!="join" or fields[1]!=Wire.BUILD:
        reject(id)
        return
    var seat=ids.find(0)
    if failed or now>=expires or seat<0 or fields[2]!=invite:
        reject(id)
        return
    ids[seat]=id
    tokens[seat]=Crypto.new().generate_random_bytes(24).hex_encode()
    last_seen[seat]=now
    pending.erase(id)
    var g=party.actors[0]
    send(id,["seat",Wire.BUILD,seat,tokens[seat],g.world_seed,g.top])
    snapshot(seat)

func receive(i,fields):
    if not ready[i]:
        if fields.size()==2 and fields[0]=="ok" and fields[1]==layout:
            ready[i]=true
            return true
        return false
    if not ready[1-i]: return false
    var q=queued[i]
    var frame=Wire.decode(fields,party.transitions,ack[i] if q.is_empty() else q.back().seq)
    if not frame or q.size()>=12:
        dropped+=1
        return false
    q.append(frame)
    return true

func advance():
    if failed or party.ended or not ready[0] or not ready[1]: return
    var inputs=[]
    for i in 2:
        var f={} if queued[i].is_empty() else queued[i].pop_front()
        if f: ack[i]=f.seq
        inputs.append(f)
    var before=party.transitions
    party.step(inputs)
    if before!=party.transitions:
        queued=[[],[]]
        ready=[false,false]
        layout=Wire.layout(party.actors[0])

func poll():
    socket.poll()
    var now=Time.get_ticks_msec()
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
        if receive(i,fields) or fields[0]=="ping": last_seen[i]=now
    for i in 2:
        if ids[i] and now-last_seen[i]>SILENCE: reject(ids[i])

func tick():
    poll()
    var before=party.transitions
    var tick_before=party.tick
    advance()
    if tick_before==party.tick: return
    if party.tick%3==0 or party.ended or before!=party.transitions:
        for i in 2: snapshot(i)
