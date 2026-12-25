extends "res://tests/test_checkpoints.gd"

func image(name):
    if DisplayServer.get_name()=="headless": return
    h.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    assert(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../work/"+name+".png"))==OK)

func run():
    h=load("res://game/mosslight.tscn").instantiate()
    var b=h.book
    b.prefix="user://camp-test-"
    h.intro_file=""
    root.add_child(h)
    h.pad.select(7)
    h.set_physics_process(false)
    h.score.muted=true
    var camp=h.title.camp
    var phase=OS.get_cmdline_user_args()[0]
    if phase=="loss":
        assert(camp.unlocked_forms(b).is_empty())
        var g=h.Run.new(h.cast,4826,false).with_routes()
        b.begin(g,"Hard")
        h.bind_game(g)
        assert(camp.creatures.size()==1 and camp.recipes==[0])
        var first=camp.creatures.values().front()
        assert(first.foe in b.ids.foes and first.room in b.ids.rooms)
        var start=g.checkpoint
        g.action(KEY_ENTER)
        assert(g.top and camp.creatures.size()==1)
        for f in g.active:
            for hit in 5: g.hit(f,100,0)
        assert(first.defeated)
        g.enter_room(g.cave.links[start].front())
        g.bag=[0,2,2,2]
        g.fuse(1)
        assert(1 in camp.recipes)
        for i in 120: g.step(Vector2.ZERO,false,1.0/60)
        die(g)
        assert(not b.slot and b.journal.size()==1)
        var r=camp.records[b.journal[0].id]
        assert(r.deaths==1 and r.seconds>1 and r.weapon==1)
        assert(camp.unlocked_forms(b).is_empty())
    elif phase=="restart":
        assert(not b.slot and b.journal.size()==1 and camp.recipes==[0,1])
        assert(camp.records[b.journal[0].id].deaths==1 and camp.creatures.size()>1)
        press(JOY_BUTTON_A)
        unlock()
        press(JOY_BUTTON_DPAD_DOWN)
        press(JOY_BUTTON_A)
        assert(h.title.page=="journal")
        await image("camp-runs")
        press(JOY_BUTTON_RIGHT_SHOULDER)
        assert(h.title.tab==1)
        await image("camp-beasts")
        for i in range(camp.creatures.size()):
            if camp.creatures.keys()[i]>=0: h.title.offset=i
        await image("camp-native")
        h.command(KEY_E)
        h.command(KEY_DOWN)
        assert(h.title.tab==2 and h.title.offset==1)
        await image("camp-recipes")
        press(JOY_BUTTON_B)
        assert(h.title.page=="home" and h.title.cursor==1)
        h.new_run("Normal")
        var id=b.slot.id
        assert(h.game.gear==[0] and h.game.forms==[0] and h.game.weapon==0)
        die(h.game)
        assert(b.slot.id==id and b.slot.mode=="Normal")
        reload_slot()
        assert(camp.records[id].deaths==1 and camp.recipes==[0,1])
        die(h.game)
        assert(camp.records[id].deaths==2 and b.journal.size()==2)
    elif phase=="legacy":
        var prior=b.journal.duplicate(true)
        var g=fixture("classic")
        assert(g.legacy and b.journal==prior)
        assert(camp.records.has(b.slot.id) and camp.recipes.has(1))
        var old=FileAccess.get_file_as_bytes(b.prefix+"run")
        b.write_file("camp",{schema=99})
        camp.load_data(b)
        assert(camp.read_only and not camp.creatures)
        camp.begin(b,g)
        assert(b.read_file("camp",{}).schema==99 and FileAccess.get_file_as_bytes(b.prefix+"run")==old)
        assert(b.journal==prior)
        var next=h.Run.new(h.cast,4826,false).with_regions(true,true)
        next.variants=56
        b.begin(next,"Hard")
        h.bind_game(next)
        win_guardian(next)
        var earned=next.body()
        assert(earned>=7 and camp.unlocked_forms(b).has(earned))
        assert(reload_slot().body()==earned)
        die(h.game)
        b.load_files()
        assert(not b.slot and camp.unlocked_forms(b).has(earned))
        b.journal=[{seed=4826,guardians=3},{seed=4826,guardians=5,variants=7}]
        h.title.home(b)
        assert(h.title.companions==[1,2,3,4,5,6])
        b.journal.append({seed=4826,guardians=3,variants=56})
        h.title.home(b)
        assert(h.title.companions==range(1,10))
        await image("camp-forms")
    assert(not b.write_failed)
    print("PASS camp ",phase)
    h.queue_free()
    await process_frame
    await process_frame
    quit()
