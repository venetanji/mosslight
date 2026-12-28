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
    assert(Releases.put(path.path_join("server"),(server+" Studio G14").to_ascii_buffer()))
    assert(Releases.put(path.path_join("invite"),(server+" 123456abcd").to_ascii_buffer()))
    var picker=load("res://native/launcher.tscn").instantiate()
    picker.library=Releases.new(path)
    picker.offline=true
    OS.unset_environment("MOSS_LAN_HOST")
    OS.unset_environment("MOSS_LAN_PROVIDER")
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
    assert(lan.entries().size()==5 and lan.rooms[server].free==1)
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
    press(picker,JOY_BUTTON_Y)
    lan=picker.lan
    assert(lan.access=="wait" and lan.manager=="G14")
    press(picker,JOY_BUTTON_A)
    assert(picker.waiting and not picker.busy and not get_root().get_tree().has_meta("lan_target"))
    press(picker,JOY_BUTTON_B)
    assert(not picker.waiting and picker.lan)
    press(picker,JOY_BUTTON_DPAD_DOWN)
    assert(picker.room==Lan.HERE)
    if Array(IP.get_local_addresses()).any(Lan.private_ip):
        press(picker,JOY_BUTTON_A)
        assert(picker.setup and picker.option==3)
        for i in 3: press(picker,JOY_BUTTON_DPAD_UP)
        press(picker,JOY_BUTTON_DPAD_RIGHT)
        assert(picker.choices[0]==3)
        press(picker,JOY_BUTTON_B)
        assert(not picker.setup and picker.room==Lan.HERE)
    press(picker,JOY_BUTTON_DPAD_DOWN)
    assert(picker.room==Lan.FIND)
    press(picker,JOY_BUTTON_A)
    assert(picker.finding)
    press(picker,JOY_BUTTON_B)
    press(picker,JOY_BUTTON_DPAD_DOWN)
    assert(picker.room==Lan.MANUAL and not lan.target(Lan.MANUAL).has("invite"))
    press(picker,JOY_BUTTON_B)
    OS.set_environment("MOSS_LAN_HOST","1")
    press(picker,JOY_BUTTON_Y)
    lan=picker.lan
    assert(picker.room==server and lan.access=="host" and picker.lan_card()[0]=="Host on Studio")
    assert(Releases.put(path.path_join("invite"),"192.168.1.42:8443 123456abcd".to_ascii_buffer()))
    lan.refresh_access()
    assert(lan.access=="host")
    assert(Releases.put(path.path_join("session"),(server+" "+"a".repeat(32)).to_ascii_buffer()))
    assert(Releases.put(path.path_join("invite"),(server+" 123456abcd").to_ascii_buffer()))
    lan.refresh_access()
    assert(lan.access=="join")
    assert(Lan.save_seat(lan.target(server),"b".repeat(48)))
    DirAccess.remove_absolute(path.path_join("invite"))
    lan.refresh_access()
    assert(lan.access=="rejoin" and lan.target(server).invite=="b".repeat(48))
    assert(not lan.target("192.168.1.10:8443").has("invite"))
    assert(not lan.target(Lan.MANUAL).has("invite"))
    assert(Releases.put(path.path_join("session"),(server+" "+"c".repeat(32)).to_ascii_buffer()))
    lan.refresh_access()
    assert(lan.access=="active" and not lan.target(server).has("invite"))
    for name in ["session","seat"]: DirAccess.remove_absolute(path.path_join(name))
    await picker.tone.finished
    picker.queue_free()
    await process_frame
    if OS.get_name()=="Linux":
        # A managed server appears as a location, never a second Host action.
        OS.set_environment("MOSS_LAN_PROVIDER",OS.get_executable_path())
        var managed=load("res://native/launcher.tscn").instantiate()
        managed.library=Releases.new(path)
        managed.offline=true
        root.add_child(managed)
        managed.pad.select(99)
        press(managed,JOY_BUTTON_Y)
        assert(managed.room==Lan.HERE and not managed.lan.show_saved())
        press(managed,JOY_BUTTON_A)
        assert(managed.setup and managed.remote_selected() and managed.option==3)
        assert(managed.choices[0]==2 and managed.choices[1]==0)
        if managed.addresses.size()>1:
            press(managed,JOY_BUTTON_DPAD_UP)
            press(managed,JOY_BUTTON_DPAD_RIGHT)
            assert(not managed.remote_selected())
            press(managed,JOY_BUTTON_DPAD_LEFT)
            assert(managed.remote_selected())
        press(managed,JOY_BUTTON_B)
        await managed.tone.finished
        managed.queue_free()
        await process_frame
        OS.unset_environment("MOSS_LAN_PROVIDER")
        print("PASS host location and paired controller navigation")
    DirAccess.remove_absolute(path.path_join("server"))
    DirAccess.remove_absolute(path)
    OS.unset_environment("MOSS_LAN_DIR")
    OS.unset_environment("MOSS_LAN_HOST")
    var browser=load("res://native/launcher.tscn").instantiate()
    browser.standalone=true
    root.add_child(browser)
    assert(browser.lan and not browser.library and browser.room==Lan.HERE)
    var certificate="\n-----BEGIN CERTIFICATE-----\nexample\n-----END CERTIFICATE-----\n"
    var ts=Time.get_ticks_msec()
    for invalid in [msg+" @Lobby",msg+" @"+certificate,msg+" @invalid/name"+certificate]:
        browser.lan.receive("192.168.1.12",invalid.to_ascii_buffer(),ts)
    assert(browser.lan.rooms.is_empty())
    browser.lan.receive("192.168.1.12",(msg+" @Lobby"+certificate).to_ascii_buffer(),ts)
    browser.room=browser.lan.entries().front()
    var target=browser.lan.target(server)
    assert(target.title=="Lobby" and target.use_ip and target.invite=="request")
    assert(browser.lan_card()[3]=="Join")
    browser.lan.poll(ts+Lan.TTL+1)
    browser.align_rooms()
    assert(browser.room==Lan.HERE)
    # A broadcast reply arrives on the query socket with no manually
    # selected address. Use the packet sender as the lobby's address.
    var local=Array(IP.get_local_addresses()).filter(func(ip): return ip.begins_with("192.168."))
    var reply=PacketPeerUDP.new()
    if local and reply.bind(8443,local[0])==OK:
        assert(browser.lan.looking=="")
        assert(reply.set_dest_address(local[0],browser.lan.query.get_local_port())==OK)
        assert(reply.put_packet((msg+" @Nearby"+certificate).to_ascii_buffer())==OK)
        for attempt in 15:
            await process_frame
            if browser.lan.rooms.has(local[0]+":8443"): break
        assert(browser.lan.rooms.has(local[0]+":8443"))
        assert(browser.room==local[0]+":8443")
        print("PASS automatic LAN query replies use sender address")
        reply.close()
    if browser.tone.playing: await browser.tone.finished
    browser.queue_free()
    await process_frame
    print("PASS LAN discovery, expiry, private invites and controller navigation")
    quit()
