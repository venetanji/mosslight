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
    # Only the host writes these at shared boundaries with no shots in flight.
    if g.bolts or p.ended: return false
    memory=var_to_bytes([Wire.BUILD,g.world_seed,g.top,Wire.layout(g),Wire.snapshot(p),
        g.cave.foes,g.cave.food,g.rng.state])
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
    if not data is Array or data.size()!=8 or data[0]!=Wire.BUILD: return null
    var p=Party.new(cast,data[1],data[2])
    Wire.restore(p,data[4])
    var g=p.actors[0]
    if data[3]!=Wire.layout(g) or g.cave.foes.size()!=data[5].size(): return null
    g.cave.foes=data[5]
    g.cave.food=data[6]
    g.rng.state=data[7]
    g.active=g.cave.foes.filter(func(f):return f.room==g.checkpoint)
    return p
