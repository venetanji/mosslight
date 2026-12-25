extends SceneTree

const Lan=preload("res://net/lan.gd")
const Releases=preload("res://native/releases.gd")

func _initialize(): call_deferred("run")

func press(picker,button):
    var event=InputEventJoypadButton.new()
    event.device=picker.pad.device
    event.button_index=button
    event.pressed=true
    picker._input(event)
    event.pressed=false
    picker._input(event)

func run():
    var path=OS.get_user_data_dir().path_join("lan-test-"+str(OS.get_process_id()))
    assert(DirAccess.make_dir_recursive_absolute(path)==OK)
    var server="192.168.1.12:8443"
    assert(Releases.put(path.path_join("server"),(server+" Studio").to_ascii_buffer()))
    assert(Releases.put(path.path_join("invite"),(server+" 123456abcd").to_ascii_buffer()))
    var picker=load("res://native/launcher.tscn").instantiate()
    picker.library=Releases.new(path)
    picker.offline=true
    OS.set_environment("MOSS_LAN_DIR",path)
    root.add_child(picker)
    picker.pad.select(99)
    press(picker,JOY_BUTTON_Y)
    var lan=picker.lan
    assert(lan and picker.room==server and lan.title=="Studio")
    var msg=Lan.BUILD+" 8443 1 2"
    var now=Time.get_ticks_msec()
    for ip in ["127.0.0.1","8.8.8.8","10.0.0.1/evil","::1"]: lan.receive(ip,msg.to_ascii_buffer(),now)
    for bad in ["bad",msg+" invite",Lan.BUILD+" 8443 3 2",Lan.BUILD+" 99999 0 3"]:
        lan.receive("192.168.1.10",bad.to_ascii_buffer(),now)
    assert(lan.rooms.is_empty())
    lan.receive("192.168.1.10",msg.to_ascii_buffer(),now)
    lan.receive("192.168.1.10",msg.to_ascii_buffer(),now)
    lan.receive("192.168.1.12",msg.to_ascii_buffer(),now)
    assert(lan.entries().size()==3 and lan.rooms[server].free==1)
    assert(lan.target(server).invite=="123456abcd")
    press(picker,JOY_BUTTON_DPAD_DOWN)
    assert(lan.target(picker.room)=={url="wss://192.168.1.10:8443"})
    lan.poll(now+Lan.TTL+1)
    picker.align_rooms()
    assert(picker.room==server and lan.rooms.is_empty())
    press(picker,JOY_BUTTON_B)
    assert(not picker.lan)
    await picker.tone.finished
    DirAccess.remove_absolute(path.path_join("invite"))
    OS.set_environment("MOSS_LAN_HOST","1")
    press(picker,JOY_BUTTON_Y)
    press(picker,JOY_BUTTON_DPAD_DOWN)
    assert(picker.room=="Host on Studio" and not picker.lan.target(server).has("invite"))
    await picker.tone.finished
    picker.queue_free()
    await process_frame
    DirAccess.remove_absolute(path.path_join("server"))
    DirAccess.remove_absolute(path)
    print("PASS LAN discovery, expiry, private invites and controller navigation")
    quit()
