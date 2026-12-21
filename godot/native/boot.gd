extends Node

# The native Linux template carries both scenes. The editor and web export
# keep their existing entry point. Only launch.sh asks for the picker.
func _ready():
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
