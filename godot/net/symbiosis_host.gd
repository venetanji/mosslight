extends "res://net/host.gd"

const Protocol=preload("res://net/symbiosis_wire.gd")
const Slot=preload("res://net/expedition_slot.gd")
var confirmed=[]
var continuing=[]
var recovery=false
var peaks=0
var late=0
var max_packet=0
var snapshot_interval=3
var lan
# Bridge short packet gaps without repeating presses, attacks or votes.
const HOLD_TICKS=3
var held=[]
var gaps=[]
var listener_party
var sounds=[]

func _init(cast,number,top,code,count,level):
    super(cast,number,top,code)
    party=Protocol.Party.new(cast,number,top,count,level)
    if "--kin" in OS.get_cmdline_user_args(): party.enable_kinship()
    boundary=Slot.new()
    configure()

func configure():
    layout=Protocol.layout(party)
    var count=party.actors.size()
    for a in [ids,tokens,ready,queued,last_seen,ack,confirmed,continuing]: a.resize(count)
    ids.fill(0)
    tokens.fill("")
    ready.fill(false)
    confirmed.fill(false)
    continuing.fill(false)
    last_seen.fill(0)
    ack.fill(0)
    held.resize(count)
    gaps.resize(count)
    clear_held()
    for i in count: queued[i]=[]
    recovery=boundary.launched
    if recovery: suspended=true

func checkpoint():
    if not boundary.memory:
        failed=not boundary.begin(party)
    elif not recovery:
        failed=not boundary.capture(party)

func clear_held():
    held.fill(null)
    gaps.fill(0)

func freeze():
    sounds.clear()
    clear_held()
    epoch+=1
    ready.fill(false)
    continuing.fill(false)
    for q in queued: q.clear()
    party.reset_inputs()
    sync_pending=true

func disconnected(id):
    pending.erase(id)
    var i=ids.find(id)
    if i<0: return
    ids[i]=0
    confirmed[i]=false
    if not party.present[i] or party.ended: return
    if boundary.launched and not until and not suspended: until=Time.get_ticks_msec()+GRACE
    freeze()

func expire(now):
    if not until or now<until: return
    var prev=party
    var restored=boundary.restore(prev.actors[0].cast)
    if not restored:
        failed=true
        return
    party=restored
    party.tick=prev.tick
    party.present=prev.present.duplicate()
    layout=Protocol.layout(party)
    until=0
    suspended=true
    freeze()

func join(id,fields,now):
    var address=socket.get_peer_address(id)
    var limit=limits.get(address,[now,0])
    if now-limit[0]>=60000: limit=[now,0]
    limit[1]+=1
    limits[address]=limit
    if failed or party.ended or limit[1]>24 or fields.size()!=4 or fields[1]!=Protocol.build() or fields[3]!=party.recipe:
        reject(id)
        return
    var i=-1
    var proof=""
    if fields[0]=="resume" and fields[2].length()==48:
        i=tokens.find(fields[2])
    elif fields[0]=="recover":
        i=boundary.reclaim(fields[2])
    elif fields[0]=="join" and not boundary.launched and now<expires and fields[2]==invite:
        i=boundary.owners.find("")
        if i>=0:
            proof=boundary.reserve(i)
            if not proof:
                failed=true
                reject(id)
                return
    if i<0 or ids[i]:
        reject(id)
        return
    pending.erase(id)
    ids[i]=id
    last_seen[i]=now
    tokens[i]=Crypto.new().generate_random_bytes(24).hex_encode()
    confirmed[i]=boundary.launched
    ready[i]=false
    continuing.fill(false)
    var g=party.actors[0]
    send(id,["seat",Protocol.build(),i,tokens[i],g.world_seed,g.top,party.recipe,ids.size(),party.difficulty,proof])
    if party.seats().all(func(j): return ids[j]!=0):
        until=0
        suspended=false
        recovery=false
    sync_pending=true

func running():
    return boundary.launched and not suspended and not until and not failed and party.seats().size()>0 and party.seats().all(func(i): return ids[i] and ready[i])

func receive(i,fields):
    if fields.size()==3 and fields[0]=="ok" and fields[1]==layout and fields[2]==str(epoch):
        ready[i]=true
        sync_pending=true
        return true
    if not ready[i]: return false
    if fields.size()==2 and fields[1]==str(epoch):
        if fields[0]=="launch" and not boundary.launched:
            confirmed[i]=true
            sync_pending=true
            if confirmed.all(func(b):return b) and 0 not in ids:
                boundary.launched=true
                failed=not boundary.write()
                if not failed: print("Symbiosis seats ready / ",ids.size())
            return true
        if fields[0]=="continue" and suspended and party.present[i]:
            continuing[i]=true
            var remaining=party.seats().filter(func(j):return ids[j]!=0)
            if remaining and remaining.all(func(j):return continuing[j]):
                for j in party.seats(): party.present[j]=ids[j]!=0
                suspended=false
                recovery=false
                freeze()
                checkpoint()
            sync_pending=true
            return true
    if not running() or not party.present[i]: return false
    var q=queued[i]
    var f=Protocol.decode(fields,epoch,ack[i] if not q else q.back().seq)
    if not f or q.size()>=12:
        dropped+=1
        return false
    q.append(f)
    return true

# Deliver short attacks even when the strike begins and ends between
# snapshots. Movement audio is already predicted on the local client.
func record_sound(cue,i):
    if cue not in ["whip","blade","pike","wand","magic","dive","guard","smack","weak","resist","hurt","block","bounce","shift","shatter"]: return
    sounds.append([party.tick,i,cue])
    if sounds.size()>32: sounds.pop_front()

func track_sounds():
    if listener_party!=party:
        listener_party=party
        sounds.clear()
        for i in ids.size(): party.actors[i].sound.connect(record_sound.bind(i))
    while sounds and sounds.front()[0]<=party.tick-snapshot_interval: sounds.pop_front()

func snapshot(i):
    if not ids[i] or failed: return
    var meta=[ids.map(func(id):return id!=0),confirmed,continuing,boundary.launched,suspended,sounds]
    var msg=["state",layout,ack[i],running() and party.present[i],Protocol.snapshot(party),epoch,meta]
    max_packet=maxi(max_packet,var_to_bytes(msg).size())
    if max_packet>Protocol.MAX_BYTES:
        failed=true
        return
    send(ids[i],msg)

func next_input(i):
    if queued[i]:
        var f=queued[i].pop_front()
        ack[i]=f.seq
        held[i]={move=f.move,jump=f.jump,dash=f.dash}
        if f.use: held[i].use=true
        gaps[i]=0
        return f
    if held[i] and gaps[i]<HOLD_TICKS:
        gaps[i]+=1
        # Only sustain a rescue already in progress, never start a new use.
        if held[i].has("use") and (party.helping[i]<0 or party.nearby(i)!=party.helping[i]):
            held[i].erase("use")
        return held[i]
    return {}

func advance():
    if party.ended or not running(): return
    var inputs=[]
    for i in ids.size(): inputs.append(next_input(i))
    var transitions=party.transitions
    var revision=party.revision
    var was_paused=party.paused
    track_sounds()
    party.step(inputs)
    if was_paused!=party.paused:
        clear_held()
        sync_pending=true
    if party.ended:
        var next=boundary.resolve(party)
        if not next:
            failed=true
            return
        party=next
        layout=Protocol.layout(party)
        freeze()
        return
    var g=party.actors[0]
    var changed=transitions!=party.transitions or revision!=party.revision
    if changed:
        # A returning parked owner waits for a cleared, bolt-free boundary.
        for i in ids.size():
            if ids[i] and not party.present[i] and g.room_clear() and not g.bolts:
                party.present[i]=true
                var a=party.actors[i]
                a.pos=party.actors[party.seats(true).front()].bank
                a.bank=a.pos
                a.safe_ground=a.pos
        checkpoint()
        if failed: return
        layout=Protocol.layout(party)
        freeze()

# The live clock consumes one input per tick. A burst of delayed movement
# would otherwise keep every later press behind it for the rest of the room.
# Retain a tick of jitter tolerance and preserve discrete actions in order.
func trim_backlog():
    for q in queued:
        while q.size()>2:
            var f=q.front()
            if f.actions or f.carry or f.has("preview") or f.has("bond"): break
            if f.use!=q[1].use or f.jump!=q[1].jump or f.dash!=q[1].dash or f.attack!=q[1].attack: break
            q.pop_front()

func tick():
    var start=Time.get_ticks_usec()
    poll()
    trim_backlog()
    var before=party.tick
    advance()
    if not failed and (sync_pending or (before!=party.tick and party.tick%snapshot_interval==0)):
        sync_pending=false
        for i in ids.size(): snapshot(i)
    var elapsed=Time.get_ticks_usec()-start
    peaks=maxi(peaks,elapsed)
    if elapsed>16667: late+=1
