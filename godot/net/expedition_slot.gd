extends RefCounted

# A single atomic file per run. Proofs and the attempt journal live outside
# the rewindable anchors. Session credentials never cross this boundary.
const Party=preload("res://game/symbiosis.gd")
const Protocol=preload("res://net/symbiosis_wire.gd")
const Boundary=preload("res://net/boundary.gd")
const FORMAT="symbiosis-slot-1"
var slot=""
var file=""
var memory=PackedByteArray()
var owners=[]
var anchors={}
var journal={}
var launched=false

func use_slot(id):
    if id.length()!=16 or not id.is_valid_hex_number(false): return false
    slot=id
    file=("user://kin-symbiosis-" if "--kin" in OS.get_cmdline_user_args() else "user://symbiosis-")+id+".bin"
    return true

func begin(p):
    owners.resize(p.actors.size())
    owners.fill("")
    journal={run=slot,seed=p.actors[0].world_seed,recipe=p.recipe,level=p.difficulty,
        bonds=p.bonds.duplicate(),offer=0,receipts=p.receipts.duplicate(true),attempts=0,retry=false,outcome="active",guardians=0}
    return capture(p)

func verifier(i,proof):
    return ("%s/%d/"%[slot,i]+proof).sha256_text()

func reclaim(proof):
    if proof.length()!=48: return -1
    for i in owners.size():
        if owners[i]==verifier(i,proof): return i
    return -1

func reserve(i):
    if launched or owners[i]: return ""
    var proof=Crypto.new().generate_random_bytes(24).hex_encode()
    owners[i]=verifier(i,proof)
    if not write():
        owners[i]=""
        return ""
    return proof

func write():
    var data=var_to_bytes([FORMAT,owners,anchors,journal,launched])
    if data.size()+64>Boundary.MAX_SIZE: return false
    if file:
        var tmp=file+".next"
        var handle=FileAccess.open(tmp,FileAccess.WRITE)
        if not handle: return false
        handle.store_buffer(data.hex_encode().sha256_text().to_ascii_buffer())
        handle.store_buffer(data)
        handle.flush()
        var ok=handle.get_error()==OK
        handle.close()
        if not ok or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(file))!=OK:
            return false
    memory=data
    return true

func read_slot():
    var reader=Boundary.new()
    reader.file=file
    if not reader.read_slot(): return false
    var data=bytes_to_var(reader.memory)
    if not data is Array or data.size()!=5 or data[0]!=FORMAT: return false
    if not data[1] is Array or data[1].size() not in [2,3,4]: return false
    for owner in data[1]:
        if not owner is String: return false
        if not owner and not data[4]: continue
        if owner.length()!=64 or data[1].count(owner)!=1: return false
    if not data[2] is Dictionary or not data[3] is Dictionary or not data[4] is bool: return false
    if data[3].get("outcome")!="active" or data[3].get("run")!=slot: return false
    if data[3].get("level") not in ["easy","normal","hard"]: return false
    if not data[3].get("seed") is int or data[3].get("recipe")!=Party.RECIPE: return false
    if not data[3].get("retry") is bool or not data[3].get("attempts") is int: return false
    if not data[3].get("offer") is int or not data[3].get("receipts") is Array: return false
    if data[3].receipts.size()!=data[1].size(): return false
    for receipt in data[3].receipts:
        if not receipt is Array or receipt.size()!=2 or not receipt[0] is int: return false
    owners=data[1]
    anchors=data[2]
    journal=data[3]
    launched=data[4]
    memory=reader.memory
    return true

func capture(p):
    var g=p.actors[0]
    if p.ended or (g.bolts and not g.groves.inside and not g.room_clear()): return false
    if g.depth!=journal.get("depth",1):
        anchors.clear()
        journal.retry=false
    journal.depth=g.depth
    journal.rewards=p.rewards.duplicate(true)
    journal.bonds=p.bonds.duplicate()
    journal.offer=p.offer
    journal.receipts=p.receipts.duplicate(true)
    var ids=Party.IDs.new(g.cave)
    var state=Protocol.snapshot(p)
    state[4]=[]
    var bytes=var_to_bytes([g.top,Protocol.layout(p),state,g.checkpoint,
        ids.rooms,ids.doors,ids.foes,g.cave.foes,g.cave.food,g.rng.state])
    if not anchors: anchors.floor=bytes
    if g.checkpoint==g.Cavern.BOSS and not g.awake and not g.cleared and not anchors.has("guardian"):
        anchors.guardian=bytes
    if g.cleared: journal.guardians=g.depth
    anchors.checkpoint=bytes
    return write()

func restore(cast,which="checkpoint"):
    if journal.get("outcome")!="active" or not anchors.get(which) is PackedByteArray: return null
    var data=bytes_to_var(anchors[which])
    if not data is Array or data.size()!=10 or not data[0] is bool: return null
    var p=Party.new(cast,journal.seed,data[0],owners.size(),journal.level)
    if journal.recipe!=p.recipe: return null
    var g=p.actors[0]
    var depth=journal.get("depth",1)
    if not depth is int or depth not in range(1,Party.Run.LAST_FLOOR+1): return null
    if depth>1:
        g.depth=depth
        g.load_floor()
        for a in p.actors: a.groves=g.groves
    var ids=Party.IDs.new(g.cave)
    if ids.rooms!=data[4] or ids.doors!=data[5] or ids.foes!=data[6]: return null
    if not data[7] is Array or data[7].size()!=ids.foes.size() or not data[8] is Array or data[8].size()!=ids.rooms.size(): return null
    for i in ids.foes.size():
        var f=data[7][i]
        var base=g.cave.foes[i]
        if not f is Dictionary or f.get("room")!=base.room or f.get("slot")!=base.slot: return null
        if f.has("seat") and f.seat not in range(owners.size()): return null
    Protocol.Wire.upgrade_readers(data[2],true)
    if not Protocol.restore(p,data[2]) or g.checkpoint!=data[3]: return null
    if Protocol.layout(p)!=data[1]: return null
    g.cave.foes=data[7]
    g.cave.food=data[8]
    g.active=g.cave.foes.filter(func(f):return f.room==g.checkpoint)
    g.rng.state=data[9]
    if not journal.get("bonds") is Array or journal.bonds.size()!=owners.size(): return null
    if not Protocol.valid_claims(journal.bonds,journal.get("rewards",{}),depth): return null
    p.rewards=journal.get("rewards",{}).duplicate(true)
    p.bonds=journal.bonds.duplicate()
    p.offer=journal.offer
    p.receipts=journal.receipts.duplicate(true)
    for i in owners.size():
        p.equip(i)
    p.retry_used=journal.retry
    for a in p.actors:
        if a.checkpoint!=g.checkpoint or a.top!=g.top or a.depth!=depth: return null
        a.mode="play" if a.hp else "down"
        a.skills.reset()
        a.market.reset_room()
        p.neutralize(a)
    p.reset_inputs()
    return p

func resolve(p):
    if journal.outcome!="active" or not p.ended: return null
    if p.outcome in ["victory","defeat"]:
        journal.outcome=p.outcome
        if p.outcome=="victory": journal.guardians=Party.Run.LAST_FLOOR
        anchors.clear()
        return p if write() else null
    var next=restore(p.actors[0].cast,p.outcome)
    if not next: return null
    journal.attempts+=1
    journal.retry=p.outcome=="guardian"
    if p.outcome=="floor": anchors.erase("guardian")
    next.retry_used=journal.retry
    next.present=p.present.duplicate()
    next.tick=p.tick
    for i in next.seats():
        var a=next.actors[i]
        a.rest()
        a.mode="play"
    return next if capture(next) else null
