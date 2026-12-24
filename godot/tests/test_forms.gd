extends "res://tests/test_mosslight.gd"

func practice(number,top,form):
    scene.start(number,top)
    g=scene.game
    assert(g.checkpoint==g.cave.west.spring and g.room_clear())
    assert(g.skills.lesson(g)==form and g.forms==[0])
    var home=g.pos
    press(KEY_L)
    assert(g.skills.echo==form and g.form==0 and g.forms==[0])
    assert(g.blocked(g.cave.west.shortcut.front()))
    var book=preload("res://game/checkpoints.gd").new()
    var snap=book.snapshot(g,[g.top,g.checkpoint,0])
    assert(snap.forms==[0] and snap.form==0 and "skills" not in snap)
    match form:
        1:
            press(KEY_SPACE)
            for i in 14: await step()
            press(KEY_SPACE)
            await step()
            assert(g.skills.lifted if top else g.jumped==2)
            if top:
                var old=g.hop
                press(KEY_SPACE)
                await step()
                assert(g.hop<old)
            else:
                jump_until=ticks+52
                var slow=false
                for i in 50:
                    await step()
                    if g.speed.y==88: slow=true
                assert(slow)
        2:
            assert(g.skills.anchored(g))
            g.recoil=Vector2.RIGHT*180
            await step(Vector2.RIGHT)
            assert(g.pos==home and g.recoil==Vector2.ZERO)
        3:
            assert(g.skills.lifetime>0)
            press(KEY_SPACE)
            await step()
            assert(g.skills.boosting and g.skills.lifetime==0)
            if top:
                for i in 26: await step()
                assert(g.hop>0)
            else: assert(g.speed.y < -g.LIFT)
    for i in 160: await step()
    g.pos=home
    g.ground=true
    press(KEY_ENTER)
    assert(g.top!=top and g.skills.echo==0 and g.form==0 and not g.skills.boosting)
    print("PASS spring form ",form," overhead ",top)

func order_checks():
    var seen={}
    for number in range(1000,1400):
        var c=Cavern.new(number,1,false)
        var key=str(c.order)
        if key in seen: continue
        seen[key]=true
        for top in [false,true]:
            var hero=scene.Run.new(scene.cast,number,top).with_regions(true)
            for depth in range(1,6):
                hero.depth=depth
                hero.load_floor()
                var w=hero.cave.west
                for room in hero.cave.path:
                    assert(hero.required_form(room) in [-1]+hero.forms)
                if depth<=3:
                    assert(w.seal==hero.cave.order[depth-1] and w.seal not in hero.forms)
                    hero.enter_room(hero.cave.BOSS)
                    var boss=hero.active[0]
                    for stage in boss.stages:
                        boss.stun=1
                        hero.hit(boss,120,0)
                    assert(w.seal in hero.forms)
                hero.change_form(w.seal)
                hero.enter_room(w.fork)
                for f in hero.active: f.hp=0
                hero.pos=hero.door_position(w.shortcut.front())
                hero.door_cooldown=0
                if w.seal==2: hero.action(KEY_L)
                if w.seal==3:
                    hero.action(KEY_J)
                    for tick in 36:
                        hero.step(Vector2.ZERO,false,1.0/60)
                        if hero.crossing_ready: break
                var before=hero.bag[w.seal]
                hero.action(KEY_ENTER)
                assert(hero.checkpoint==w.shortcut.front())
                assert(hero.bag[w.seal]==before+1)
                assert(hero.skills.crossing_reward(hero,w.shortcut.back())==0)
        if seen.size()==6: break
    assert(seen.size()==6)
    print("PASS six orders, five floors, both projections, unlocks and one-time returns")

func run():
    scene=load("res://game/mosslight.tscn").instantiate()
    scene.direct=true
    scene.intro_file=""
    root.add_child(scene)
    scene.set_physics_process(false)
    scene.pad.select(-1)
    scene.score.muted=true
    await physics_frame
    for top in [false,true]:
        for form in [1,2,3]: await practice([0,4833,4826,4832][form],top,form)
    order_checks()
    print("PASS absorption lessons")
    quit()
