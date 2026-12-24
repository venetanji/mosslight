extends SceneTree

const Host=preload("res://net/host.gd")
const Run=preload("res://game/run.gd")
var host
var started=0

func _initialize():
    host=open_party()
    if not host: quit(1)
    started=Time.get_ticks_msec()

# A packaged Linux game boots a scene even when given --script.
# Share the same authority and startup validation with the editor runner.
static func open_party():
    var cast=[]
    for kind in Run.KINDS:
        cast.append(JSON.parse_string(FileAccess.get_file_as_string("res://game/"+kind+"/pack.json")))
    var key=CryptoKey.new()
    var cert=X509Certificate.new()
    if key.load(OS.get_environment("MOSS_KEY"))!=OK or cert.load(OS.get_environment("MOSS_CERT"))!=OK:
        return null
    var seed_number=4826
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--seed="): seed_number=int(arg.trim_prefix("--seed="))
    var recipe=Host.Party.IDs.GROVES
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--recipe="): recipe=arg.trim_prefix("--recipe=")
    if recipe not in Host.Party.RECIPES:
        push_error("Unsupported campaign recipe")
        return null
    var host=Host.new(cast,seed_number,"--top" in OS.get_cmdline_user_args(),OS.get_environment("MOSS_CODE"),recipe)
    var slot=Crypto.new().generate_random_bytes(8).hex_encode()
    for arg in OS.get_cmdline_user_args():
        if not arg.begins_with("--resume-party="): continue
        slot=arg.trim_prefix("--resume-party=")
        if not host.boundary.use_slot(slot) or not host.boundary.read_slot():
            push_error("Unknown party slot")
            return null
        host.party=host.boundary.restore(cast)
        if not host.party:
            push_error("Party checkpoint incompatible")
            return null
        host.layout=Host.Wire.layout(host.party.actors[0])
        seed_number=host.party.actors[0].world_seed
    if not host.boundary.use_slot(slot):
        return null
    print("Shared checkpoint ",slot)
    print("Party floor ",host.party.actors[0].depth," recipe ",host.party.recipe)
    var port=int(OS.get_environment("MOSS_PORT")) if OS.has_environment("MOSS_PORT") else 8443
    var address=OS.get_environment("MOSS_BIND") if OS.has_environment("MOSS_BIND") else "127.0.0.1"
    var error=host.listen(port,address,key,cert)
    if error!=OK:
        push_error(error_string(error))
        return null
    print("Private party listening on ",address," port ",port," seed ",seed_number)
    return host

func _physics_process(_dt):
    return step_party(host,started)

static func step_party(host,started):
    if not host: return true
    host.tick()
    if Engine.get_physics_frames()%600==0:
        print("Host ms ",Time.get_ticks_msec()-started," static bytes ",OS.get_static_memory_usage(),
            " state bytes ",host.payload_bytes," packets ",host.sent," rejected frames ",host.dropped)
    if host.failed or (host.tokens.has("") and Time.get_ticks_msec()>host.expires):
        host.socket.close()
        return true
    return false
