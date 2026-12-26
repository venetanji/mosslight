extends "res://tests/test_checkpoints.gd"

const Backup=preload("res://game/backup.gd")

func image(name):
    if DisplayServer.get_name()=="headless": return
    h.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../work/"+name+".png"))==OK)

func options():
    var t=h.title
    var s=t.settings
    # The shipped renderer remains Art C even if the old shortcut is pressed.
    var old_shortcut=InputEventKey.new()
    old_shortcut.keycode=KEY_C
    old_shortcut.pressed=true
    assert(h.motion.style_c)
    h._input(old_shortcut)
    assert(h.motion.style_c, "C is the only player-facing art style")
    press(JOY_BUTTON_A)
    unlock()
    press(JOY_BUTTON_DPAD_UP)
    press(JOY_BUTTON_A)
    unlock()
    assert(t.page=="settings" and s.basics)
    press(JOY_BUTTON_A)
    assert(h.score.muted)
    press(JOY_BUTTON_DPAD_DOWN)
    unlock()
    press(JOY_BUTTON_A)
    press(JOY_BUTTON_DPAD_DOWN)
    unlock()
    press(JOY_BUTTON_A)
    assert(not s.allow_shake and h.pad.preference=="ps")
    await image("settings")
    press(JOY_BUTTON_B)
    unlock()
    assert(t.page=="home")
    h.new_run("Normal")
    h.input_lock=0
    var g=h.game
    assert(h.intro and h.intro_action()=="move")
    assert(s.minimap)
    press(JOY_BUTTON_LEFT_STICK)
    assert(not s.minimap and g.mode=="play")
    h.command(KEY_H)
    assert(s.minimap)
    press(JOY_BUTTON_LEFT_STICK)
    press(JOY_BUTTON_START)
    press(JOY_BUTTON_Y)
    assert(g.mode=="atlas" and not s.minimap)
    press(JOY_BUTTON_B)
    press(JOY_BUTTON_START)
    assert(g.mode=="play" and not s.minimap)
    for i in 24: h.advance(Vector2.RIGHT,false,1.0/60)
    assert(h.intro_action()=="jump")
    await image("lesson")
    h.pad.showing=true
    h.controller_changed(7,false)
    assert(g.mode=="pause" and s.reconnect)
    h.controller_changed(7,true)
    assert(g.mode=="pause" and h.pad.device==7 and not h.pad.held)
    var panel=h.get_children().filter(func(n): return n.get_script()==preload("res://game/mix_panel.gd")).front()
    # The browser sees the pause menu on a physics tick, before the next
    # render callback. A queued touch in that interval must open Mix once.
    t.page="settings"
    panel._process(0)
    assert(not panel.visible)
    t.page=""
    var old_browser=panel.touch.browser
    panel.touch.browser=true
    panel.pointer(Vector2(322,35))
    panel._process(0)
    assert(panel.expanded, "Touch mixer press survives visibility transition")
    panel.pointer(Vector2(322,35))
    assert(not panel.expanded)
    panel.touch.browser=old_browser
    for i in h.score.CHANNELS.size():
        panel.selected=i
        for j in i+1: panel.adjust(-1)
    panel.selected=h.score.CHANNELS.size()
    panel.adjust(1)
    var stored=h.book.read_file("settings",{})
    assert(stored.levels==h.score.levels and stored.reduced_audio and stored.mute)
    press(JOY_BUTTON_LEFT_STICK)
    unlock()
    assert(t.page=="settings" and s.paused)
    t.cursor=3
    press(JOY_BUTTON_A)
    assert(not s.basics and not h.intro)
    press(JOY_BUTTON_B)
    assert(not t.page and g.mode=="pause")
    press(JOY_BUTTON_START)
    assert(g.mode=="play" and not s.reconnect)

func restore_backup():
    var b=h.book
    var t=h.title
    var s=t.settings
    assert(not s.minimap)
    assert(b.slot and h.score.muted and not s.basics and not s.allow_shake and h.pad.preference=="ps")
    assert(h.score.reduced and h.score.levels=={"Music":90,"Ambience":80,"Effects":70,"Warnings":60})
    assert(b.slot.generator=="lanterns-1")
    var previous=b.slot.id
    var original=Backup.export_text(b,t.camp)
    assert(original)
    # A fresh profile must be able to restore the game without having
    # touched any of its local files, including tutorial preferences.
    var target=Backup.Book.new()
    target.prefix="user://new-device-"
    var notes=Backup.Camp.new()
    assert(s.backup.preview(original,target,notes) and s.backup.apply(target,notes))
    assert(target.slot.id==previous and target.slot.generator==b.slot.generator)
    assert(target.restore(h.cast).groves!=null)
    assert(target.journal==b.journal and notes.creatures==t.camp.creatures)
    assert(target.restore(h.cast).world_seed==b.slot.seed and not target.read_file("settings",{}))
    var rows=b.journal
    b.journal=[]
    assert(s.backup.preview(Backup.export_text(b,t.camp),b,t.camp))
    assert(not b.journal and s.backup.pending.data.journal.front().id==previous)
    b.journal=rows
    s.backup.pending={}
    if DisplayServer.get_name()!="headless":
        var path=ProjectSettings.globalize_path("user://test-backup.moss")
        s.open(h,false)
        s.transfer(h,false)
        s.dialog.file_selected.emit(path)
        assert(FileAccess.get_file_as_string(path)==original)
        s.transfer(h,true)
        s.dialog.file_selected.emit(path)
        assert(t.page=="restore" and s.backup.pending)
        s.cancel(h)
        s.cancel(h)
    h.new_run("Hard")
    var hard=Backup.export_text(b,t.camp)
    var archive=b.slot.id
    die(h.game)
    assert(not b.slot and not s.backup.preview(hard,b,t.camp))
    var history=Backup.export_text(b,t.camp)
    h.new_run("Easy")
    var current=b.slot.id
    assert(s.backup.preview(history,b,t.camp) and s.backup.apply(b,t.camp))
    assert(b.slot.id==current and b.journal.front().id==current)
    var before=Backup.export_text(b,t.camp)
    var invalid=JSON.parse_string(original)
    invalid.run="0".repeat(130)
    for text in ["not JSON","{}",JSON.stringify(invalid),original.left(500)]:
        assert(not s.backup.preview(text,b,t.camp))
        assert(Backup.export_text(b,t.camp)==before)
    t.home(b)
    s.open(h,false)
    s.stage(h,original)
    assert(t.page=="restore" and t.cursor==0 and b.slot.id==current)
    await image("import")
    unlock()
    press(JOY_BUTTON_A)
    assert(t.page=="settings" and b.slot.id==current and not s.backup.pending)
    s.stage(h,original)
    unlock()
    press(JOY_BUTTON_DPAD_DOWN)
    press(JOY_BUTTON_A)
    assert(b.slot.id==previous and b.slot.mode=="Normal" and b.journal.size()==3)
    assert(t.camp.records[archive].deaths==1 and b.journal.front().id==previous)
    press(JOY_BUTTON_B)
    unlock()
    press(JOY_BUTTON_A)
    assert(not h.intro and h.game.mode=="play" and h.game.world_seed==b.slot.seed)
    # A failed write must not switch the in-memory checkpoint.
    assert(s.backup.preview(original,b,t.camp))
    b.prefix="user://missing-folder/failed-"
    assert(not s.backup.apply(b,t.camp) and b.slot.id==previous and b.write_failed)

func run():
    h=load("res://game/mosslight.tscn").instantiate()
    h.book.prefix="user://settings-test-"
    h.intro_file="user://settings-basics"
    root.add_child(h)
    h.pad.select(7)
    h.set_physics_process(false)
    var phase=OS.get_cmdline_user_args()[0]
    if phase=="options": await options()
    else: await restore_backup()
    print("PASS settings ",phase)
    h.score.silence()
    OS.delay_msec(200)
    h.queue_free()
    await process_frame
    await process_frame
    quit()
