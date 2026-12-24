extends SceneTree

const Host=preload("res://net/host.gd")
const Run=preload("res://game/run.gd")
var host
var started=0

func _initialize():
    var cast=[]
    for kind in Run.KINDS:
        cast.append(JSON.parse_string(FileAccess.get_file_as_string("res://game/"+kind+"/pack.json")))
    var key=CryptoKey.new()
    var cert=X509Certificate.new()
    if key.load(OS.get_environment("MOSS_KEY"))!=OK or cert.load(OS.get_environment("MOSS_CERT"))!=OK:
        quit(1)
        return
    var seed_number=4826
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--seed="): seed_number=int(arg.trim_prefix("--seed="))
    host=Host.new(cast,seed_number,"--top" in OS.get_cmdline_user_args(),OS.get_environment("MOSS_CODE"))
    var port=int(OS.get_environment("MOSS_PORT")) if OS.has_environment("MOSS_PORT") else 8443
    var address=OS.get_environment("MOSS_BIND") if OS.has_environment("MOSS_BIND") else "127.0.0.1"
    var error=host.listen(port,address,key,cert)
    if error!=OK:
        push_error(error_string(error))
        quit(1)
        return
    started=Time.get_ticks_msec()
    print("Private party listening on ",address," port ",port," seed ",seed_number)

func _physics_process(_dt):
    if not host: return true
    host.tick()
    if Engine.get_physics_frames()%600==0:
        print("Host ms ",Time.get_ticks_msec()-started," static bytes ",OS.get_static_memory_usage(),
            " state bytes ",host.payload_bytes," packets ",host.sent," rejected frames ",host.dropped)
    if host.failed or (host.ids.has(0) and Time.get_ticks_msec()>host.expires):
        host.socket.close()
        return true
    return false
