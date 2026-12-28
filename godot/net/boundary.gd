extends RefCounted

const Wire=preload("res://net/wire.gd")
const Party=preload("res://game/party.gd")
const MAX_SIZE=4194304
var file=""
var memory=PackedByteArray()

func use_slot(slot):
    if slot.length()!=16 or not slot.is_valid_hex_number(): return false
    file="user://party-"+slot+".bin"
    return true

func capture(p):
    var g=p.actors[0]
    # Only the host writes these at shared boundaries or on a mechanism change.
    if p.ended: return false
    var ids=Party.IDs.new(g.cave)
    var foes={}
    var food={}
    for i in ids.foes.size(): foes[ids.foes[i]]=g.cave.foes[i]
    for i in ids.rooms.size(): food[ids.rooms[i]]=g.cave.food[i]
    var snapshot=Wire.snapshot(p)
    # A site update may occur during a swing. Resume puzzle progress but
    # never replay a projectile or a buffered strike on cold restore.
    if (g.groves and g.groves.inside) or g.room_clear(): snapshot[4]=[]
    elif g.bolts: return false
    memory=var_to_bytes([Wire.BUILD,g.world_seed,g.top,Wire.layout(g),snapshot,
        foes,food,g.rng.state,ids.rooms,ids.doors])
    if not file: return true
    var tmp=file+".next"
    var handle=FileAccess.open(tmp,FileAccess.WRITE)
    if not handle: return false
    handle.store_buffer(memory.hex_encode().sha256_text().to_ascii_buffer())
    handle.store_buffer(memory)
    handle.flush()
    var ok=handle.get_error()==OK
    handle.close()
    if not ok: return false
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(file))==OK

func read_slot():
    var handle=FileAccess.open(file,FileAccess.READ)
    if not handle or handle.get_length()<=64 or handle.get_length()>MAX_SIZE: return false
    var digest=handle.get_buffer(64).get_string_from_ascii()
    var bytes=handle.get_buffer(handle.get_length()-64)
    if bytes.hex_encode().sha256_text()!=digest: return false
    memory=bytes
    return true

func restore(cast):
    if memory.is_empty(): return null
    var data=bytes_to_var(memory)
    if not data is Array or data.size() not in [8,10]: return null
    var old=data[0]==Wire.PREVIOUS and data.size()==8
    if not old and (data[0] not in [Wire.BUILD,Wire.GROVE_BUILD] or data.size()!=10): return null
    var state=data[4]
    if not state is Array: return null
    if old:
        if state.size()!=6: return null
        for seat in state[2]: seat[0].append(false)
        var seat=state[2][0][0]
        var c=Party.Run.Cavern.new(data[1],seat[0],seat[1])
        var room=seat[2]
        if room<0 or room>=c.grid.size(): return null
        state.append([Party.IDs.EXPANDED,Party.IDs.new(c).rooms[room],false,{},0])
    if state.size()!=7 or not state[6] is Array or state[6].size() not in [5,6]: return null
    var recipe=state[6][0]
    if recipe not in Party.RECIPES: return null
    var p=Party.new(cast,data[1],data[2],recipe)
    if data[0]!=Wire.BUILD:
        # Prior builds had no echo, brace or spring in the player state.
        for seat in state[2]:
            if seat.size()!=2: return null
            seat.append(Wire.fields(p.actors[0].skills,Wire.SKILLS.slice(0,-1)))
    Wire.upgrade_readers(state)
    if not Wire.restore(p,state): return null
    var g=p.actors[0]
    if data[3]!=Wire.layout(g,old,data[0]) or g.cave.foes.size()!=data[5].size(): return null
    if old:
        g.cave.foes=data[5]
        g.cave.food=data[6]
    else:
        var ids=Party.IDs.new(g.cave)
        if data[8]!=ids.rooms or data[9]!=ids.doors or data[6].size()!=ids.rooms.size(): return null
        for i in ids.foes.size():
            var f=data[5].get(ids.foes[i])
            if not f is Dictionary or f.slot!=g.cave.foes[i].slot or f.room!=g.cave.foes[i].room: return null
            g.cave.foes[i]=f
        for i in ids.rooms.size():
            if not data[6].has(ids.rooms[i]): return null
            g.cave.food[i]=data[6][ids.rooms[i]]
    g.rng.state=data[7]
    g.active=g.cave.foes.filter(func(f):return f.room==g.checkpoint)
    if g.groves and g.groves.inside:
        for actor in p.actors:
            actor.strike=-1
            actor.attack_buffer=0
    return p
