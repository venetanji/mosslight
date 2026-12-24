extends Node

const Server=preload("res://net/server.gd")
var party_host
var started=0

func _physics_process(_dt):
    if party_host and Server.step_party(party_host,started):
        get_tree().quit(1 if party_host.failed else 0)

# The native Linux template carries both scenes. The editor and web export
# keep their existing entry point. Only launch.sh asks for the picker.
func _ready():
    if "--party-host" in OS.get_cmdline_user_args():
        if DisplayServer.get_name()!="headless" or OS.get_environment("MOSS_BIND")!="127.0.0.1":
            get_tree().quit(1)
            return
        party_host=Server.open_party()
        if not party_host: get_tree().quit(1)
        started=Time.get_ticks_msec()
        return
    set_physics_process(false)
    if "--join" in OS.get_cmdline_user_args():
        call_deferred("open_scene","res://net/join.tscn")
        return
    if "--duo" in OS.get_cmdline_user_args():
        call_deferred("open_scene","res://game/local_party.tscn")
        return
    Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
    if "--launcher" in OS.get_cmdline_user_args():
        call_deferred("open_scene","res://native/launcher.tscn")
    else:
        var folder=OS.get_executable_path().get_base_dir()
        var info=preload("res://native/releases.gd").receipt(folder)
        get_tree().set_meta("mosslight_version",info.get("tag",""))
        var pads=Input.get_connected_joypads()
        print("Mosslight game | ",info.get("tag","local")," | ",get_window().size," | ",
            Input.get_joy_name(pads[0]) if pads else "keyboard")
        call_deferred("open_scene","res://game/mosslight.tscn")

func open_scene(path):
    if get_tree().change_scene_to_file(path)!=OK:
        get_tree().quit(1)
