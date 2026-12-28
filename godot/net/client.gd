extends RefCounted

const Party=preload("res://game/party.gd")
const Wire=preload("res://net/wire.gd")
const Protocol=preload("res://net/symbiosis_wire.gd")
signal teammate_sound(cue,offset)
var symbiosis=false
var proof=""
var lobby=[]
var request_number=""
var socket=WebSocketMultiplayerPeer.new()
var cast
var seat=-1
var party
var epoch=-1
var resuming=false
var recipes=Party.RECIPES
var code
var token=""
var hello=false
var running=false
var status="Connecting"
var layout=""
var seq=0
var waiting=[]
var remote_pos
var remaining=0
var corrections=[]
var updated=false
var last_ping=0
var last_state=-1

func _init(packs):
    cast=packs

func dial(url,invite,ca=null,returning=false,server_name=""):
    resuming=returning
    if not url.begins_with("wss://") or invite.is_empty(): return ERR_INVALID_PARAMETER
    code=invite
    # A WebGL frame or a terrain rebuild can stall polling for longer than
    # the default 64 KiB (~one second in the opening room at 20 Hz).
    socket.inbound_buffer_size=1024*1024
    socket.max_queued_packets=96
    return socket.create_client(url,TLSOptions.client(ca,server_name) if ca else null)

func send(message):
    socket.set_target_peer(1)
    return socket.put_packet(message.to_ascii_buffer())==OK

func stop(reason):
    socket.close()
    status=reason
    running=false
    waiting.clear()

# Only the host simulates combat. Mirror transitions on each listener,
# including counters that release and open the shield on the same tick.
static func encounter_audio(g,previous,has_sounds=false):
    for i in mini(previous.size(),g.active.size()):
        var f=g.active[i]
        var old=previous[i]
        if old.slot!=f.slot or old.hp<=0: continue
        if f.has("heart") and not old.has("heart"):
            if not has_sounds: g.sound.emit("shatter")
            continue
        if f.state=="windup" and old.state!="windup": g.creature.emit(f,"tell")
        if f.state=="burrow":
            var before=old.clock if old.state=="burrow" else 0.0
            if before<g.Travel.RUMBLE and f.clock>=g.Travel.RUMBLE: g.creature.emit(f,"rumble")
            if before<g.Travel.RISE and f.clock>=g.Travel.RISE: g.creature.emit(f,"surface")
        if f.state=="jump" and old.state!="jump": g.creature.emit(f,"move")
        if f.get("releases",0)>old.get("releases",0): g.creature.emit(f,"attack")
        if f.hp<=0:
            g.creature.emit(f,"death")
            g.sound.emit("absorb")
        elif not has_sounds and f.state=="open" and old.state!="open" and f.boss: g.sound.emit("shatter")
        elif not has_sounds and f.pattern=="Kiln" and f.hits>old.hits: g.sound.emit("block")
        elif f.hp<old.hp: g.creature.emit(f,"hit")
        elif old.state=="awakening" and f.state=="idle": g.sound.emit("bell")

func player_audio(events,after):
    var g=party.actors[seat]
    for event in events:
        if not event is Array or event.size()!=3 or not event[0] is int or event[0]<=after: continue
        if event[1] not in range(party.actors.size()) or not event[2] is String: continue
        var cue=event[2]
        if event[1]==seat or cue=="shatter": g.sound.emit(cue)
        else: teammate_sound.emit(cue,party.actors[event[1]].pos-g.pos)

func apply_state(message):
    if not party: return
    if message[5]<epoch: return
    var changed=message[1]!=layout or message[5]!=epoch
    if changed: last_state=-1
    epoch=message[5]
    var tick=message[4][0][0]
    if symbiosis:
        lobby=message[6]
        running=message[3]
        status="" if running else "Waiting for party"
    if symbiosis and tick==last_state: party.paused=message[4][0][5]
    if tick==last_state and message[3] and not running:
        # Both layout acknowledgments can arrive before another game tick.
        running=true
        status=""
    if tick<=last_state: return
    var previous_tick=last_state
    var interval=clampi(tick-last_state,1,3)
    last_state=tick
    var g=party.actors[seat]
    var previous=g.active
    var local=g.pos
    var remote=party.actors.map(func(a):return a.pos)
    var valid=Protocol.restore(party,message[4]) if symbiosis else Wire.restore(party,message[4])
    if not valid:
        stop("Invalid campaign state")
        return
    running=message[3]
    status="" if running else "Waiting for partner"
    if changed:
        layout=Protocol.layout(party) if symbiosis else Wire.layout(g)
        if layout!=message[1]:
            stop("Room mismatch")
            return
        seq=message[2]
        waiting.clear()
        remaining=0
        updated=true
        send("ok "+layout+" "+str(epoch))
    else:
        var has_sounds=symbiosis and lobby.size()>5 and lobby[5] is Array
        encounter_audio(g,previous,has_sounds)
        if has_sounds: player_audio(lobby[5],previous_tick)
        remote_pos=party.actors.map(func(a):return a.pos)
        for i in remote.size():
            if i!=seat: party.actors[i].pos=remote[i]
        remaining=interval
        while waiting and waiting[0].seq<=message[2]: waiting.pop_front()
        # Replaying a jump must not spawn another particle burst per packet.
        var count=g.particles.size()
        for frame in waiting: predict(frame)
        g.particles.resize(count)
        corrections.append(local.distance_to(g.pos))
        if corrections.size()>600: corrections.pop_front()

func poll():
    socket.poll()
    var connection=socket.get_connection_status()
    if connection==MultiplayerPeer.CONNECTION_DISCONNECTED:
        if status!="Room mismatch": stop("Disconnected / Check invite and build")
        return
    if connection!=MultiplayerPeer.CONNECTION_CONNECTED: return
    if not hello:
        if symbiosis:
            var op="resume" if resuming else "recover" if code.length()==48 else "join"
            if code=="request": op="request"
            send(op+" "+Protocol.build()+" "+code+" "+Protocol.Party.RECIPE)
        else: send(("resume " if resuming else "join ")+Wire.PROTOCOL+" "+code+" "+",".join(recipes))
        hello=true
        code=""
    var now=Time.get_ticks_msec()
    if now-last_ping>=1000:
        send("ping")
        last_ping=now
    while socket.get_available_packet_count()>0:
        var sender=socket.get_packet_peer()
        var bytes=socket.get_packet()
        if sender!=1 or bytes.size()>131072: continue
        var msg=bytes_to_var(bytes)
        if not msg is Array or msg.is_empty(): continue
        if symbiosis:
            if msg[0]=="request" and msg.size()==2 and msg[1] is String and msg[1].length()==6 and msg[1].is_valid_hex_number(false):
                request_number=msg[1]
            elif msg[0]=="seat" and msg.size()==10 and seat<0 and msg[1]==Protocol.build():
                if msg[6]!=Protocol.Party.RECIPE or msg[7] not in [2,3,4] or msg[2] not in range(msg[7]) or msg[8] not in ["easy","normal","hard"]:
                    stop("Incompatible expedition")
                    return
                seat=msg[2]
                token=msg[3]
                proof=msg[9]
                party=Protocol.Party.new(cast,msg[4],msg[5],msg[7],msg[8])
            elif msg[0]=="state" and msg.size()==7: apply_state(msg)
        elif msg[0]=="seat" and msg.size()==7 and msg[1]==Wire.PROTOCOL and seat<0:
            if msg[6] not in recipes:
                stop("Incompatible recipe")
                return
            seat=msg[2]
            token=msg[3]
            party=Party.new(cast,msg[4],msg[5],msg[6])
        elif msg[0]=="state" and msg.size()==6:
            apply_state(msg)

func predict(frame):
    var g=party.actors[seat]
    if party.paused or party.ended or g.mode!="play" or g.hurt>0 or g.recovery_time>0 or g.hit_pause>0: return
    # Preview locomotion only. The next server state replaces all local fields.
    for action in frame.actions:
        if action in [KEY_SHIFT,KEY_SPACE]: g.action(action)
    for key in ["dash","recharge","guard","dive"]:
        g.set(key,maxf(0,g.get(key)-party.DT))
    if g.districts or g.skills.pulling(g): g.skills.tick(g,party.DT)
    g.hop=maxf(0,g.hop-party.DT)
    if not frame.dash: g.release_dash=false
    if g.held_direction!=Vector2.ZERO and frame.move.normalized().dot(g.held_direction)<.9:
        g.held_direction=Vector2.ZERO
    var direction=frame.move if g.held_direction==Vector2.ZERO else Vector2.ZERO
    g.move(direction,party.DT,frame.jump,frame.dash and not g.release_dash)
    g.buffer=maxf(0,g.buffer-party.DT)
    g.dash_buffer=maxf(0,g.dash_buffer-party.DT)

func submit(data):
    if not running or party.ended: return
    party.actors[seat].age_particles(party.DT)
    if remaining>0:
        for i in party.actors.size():
            if i==seat: continue
            var remote=party.actors[i]
            remote.pos=remote.pos.lerp(remote_pos[i],1.0/remaining)
        remaining-=1
    # A paused expedition stops advancing its tick and acknowledging inputs.
    # poll() still sends keepalives. Only a resume edge belongs on the wire.
    if symbiosis and party.paused:
        waiting.clear()
        if KEY_P in data.get("actions",[]) and send(Protocol.encode(epoch,seq+1,{actions=[KEY_P]})):
            seq+=1
        return
    if waiting.size()>=90: return
    var packet=Protocol.encode(epoch,seq+1,data) if symbiosis else Wire.encode(epoch,seq+1,data)
    if not send(packet): return
    var frame=Protocol.decode(packet.split(" "),epoch,seq) if symbiosis else Wire.decode(packet.split(" "),epoch,seq)
    seq+=1
    waiting.append(frame)
    predict(frame)
