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
            hero.roll_forms()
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

func variant_checks():
    var draws={}
    var hero=scene.Run.new(scene.cast,1000,false)
    for number in range(1000,1500):
        hero.world_seed=number
        hero.roll_forms()
        draws[hero.variants]=number
    assert(draws.size()==27)
    for roll in range(64): assert(hero.valid_variants(roll)==draws.has(roll))
    for roll in [0,7,56]: print("Practice roll ",roll," seed ",draws[roll])
    for top in [false,true]:
        for roll in [0,7]:
            hero=scene.Run.new(scene.cast,draws[roll],top).with_regions(true,true)
            hero.roll_forms()
            assert(hero.variants==roll and hero.body()==0)
            hero.forms=[0,1,2,3]
            hero.action(KEY_E)
            assert(hero.body()==(4 if roll else 1))
            var foe=hero.active[0]
            foe.hp=40
            foe.max_hp=40
            foe.pos=hero.pos
            hero.awake=true
            hero.recharge=.6
            hero.ability()
            hero.body_contact(foe)
            assert((hero.recharge==0)==(roll==0) and (hero.ability_cd<.6)==(roll==0))
            assert(foe.hp<40 and (foe.get("snare",0)>0)==bool(roll))
            hero.action(KEY_E)
            assert(hero.body()==(5 if roll else 2))
            hero.ability_cd=0
            hero.action(KEY_L)
            var bolt={owner=foe,pos=hero.pos+Vector2(25,0),vel=Vector2.LEFT,ttl=1.0,kind=1,power=2}
            hero.bolts.append(bolt)
            hero.effects(1.0/60)
            assert((bolt.owner==null)==bool(roll))
            hero.bolts.clear()
            var nearby=foe.duplicate(true)
            nearby.pos+=Vector2.RIGHT*34
            nearby.recoil=Vector2.ZERO
            var far=nearby.duplicate(true)
            far.pos+=Vector2.RIGHT*40
            hero.active=[foe,nearby,far]
            hero.block_contact(foe,Vector2.LEFT)
            assert((nearby.recoil.x>0)==(roll==0) and far.recoil==Vector2.ZERO)
            nearby.recoil=Vector2.ZERO
            hero.guard=.25
            hero.block_contact(foe,Vector2.LEFT)
            assert(nearby.recoil==Vector2.ZERO)
            hero.action(KEY_E)
            assert(hero.body()==(6 if roll else 3))
            hero.struck=[]
            hero.aim=Vector2.RIGHT
            hero.Abilities.launch(hero,2)
            assert(hero.bolts.size()==(3 if roll else 1))
            assert(is_same(hero.bolts.back().struck,hero.struck))
            if not roll:
                var last=far.duplicate(true)
                hero.active.append(last)
                for j in 4:
                    hero.active[j].pos=hero.pos+Vector2.RIGHT*(6+j*3)
                    hero.active[j].hp=40
                hero.effects(1.0/60)
                assert(hero.bolts.is_empty() and hero.struck.size()==3 and last.hp==40)
                for j in 3: assert(hero.active[j].hp<40)
                hero.weapon=hero.Abilities.WAND
                hero.Abilities.launch(hero,2)
                assert(hero.bolts.front().targets==1)
            hero.change_form(0)
            hero.recharge=.3
            hero.guard=.12
            hero.block_contact(foe,Vector2.LEFT)
            assert(hero.recharge==0)
    print("PASS 27 form rolls, dive recovery, snare, guard timing, reflection, piercing and spread in both views")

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
    variant_checks()
    order_checks()
    print("PASS absorption lessons")
    quit()
