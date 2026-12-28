extends SceneTree

const Protocol=preload("res://net/symbiosis_wire.gd")
const Party=Protocol.Party
const Run=Party.Run
const Slot=preload("res://net/expedition_slot.gd")
const DT=1.0/60
const USE={actions=[KEY_ENTER]}
var scene

func _initialize(): call_deferred("run")

func routes():
    var total=0
    var peaceful=0
    var on_path=0
    var road=0
    for number in [1002,4826,4833,7134]:
        var g=Run.new(scene.cast,number,false)
        g.world.kin=true
        g.with_regions(true,true,true,true)
        g.forms=[0,1,2,3]
        for floor_number in range(1,6):
            if floor_number>1:
                g.depth=floor_number
                g.load_floor()
            var c=g.cave
            for room in c.grid.size():
                g.enter_room(room)
                var f=g.active[0]
                g.change_form(f.kind)
                total+=1
                if room in c.path: road+=1
                if f.has("settlement"):
                    assert(g.room_clear() and not g.defeated())
                    if room in c.locks: assert(f.kind==c.locks[room])
                if room in c.champions or room in c.rivals or room==c.BOSS: assert(not g.room_clear())
                if g.room_clear():
                    peaceful+=1
                    if room in c.path: on_path+=1
                g.change_form(0)
                assert(not g.room_clear())
    print("PASS peaceful rooms with all families unlocked ",peaceful,"/",total," / main path ",on_path,"/",road)

func bodies():
    for top in [false,true]:
        for id in range(1,10):
            var g=Run.new(scene.cast,4826,top)
            g.world.kin=true
            g.variants=Run.variant_for(id)
            var family=(id-1)%3+1
            g.forms=[0,family]
            g.hp=3
            g.action(KEY_E)
            assert(g.body()==id and g.hp==6+g.Kinship.HEARTS[id])
            for tick in 8: g.move(Vector2.RIGHT,DT)
            assert(is_equal_approx(g.speed.x,(107 if top else 136)*g.Kinship.PACE[id]*.01))
            g.damage(2,0)
            var wounded=g.hp
            for tick in 6: g.step(Vector2.ZERO,false,DT)
            g.action(KEY_E)
            assert(g.hp==3 and g.max_hp==6)
            g.hp+=1
            g.action(KEY_E)
            assert(g.hp==wounded and g.health(0)==4)
            g.invincible=0
            g.damage(99,0)
            g.action(KEY_E)
            assert(g.hp==0 and g.mode=="lost" and g.form==family)
    print("PASS nine bodies in both views / independent wounds, speed and lethal damage")

func snap(id):
    if "--frames" not in OS.get_cmdline_user_args(): return
    scene.cam=scene.target_camera()
    scene.opening=0
    scene.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    assert(root.get_texture().get_image().save_png("res://../work/kin-"+id+".png")==OK)

func passage(top):
    var g=Run.new(scene.cast,4826,top)
    g.world.kin=true
    g.with_regions(true,true,true,true)
    g.forms=[0,1,2,3]
    var c=g.cave
    var r=c.path[1]
    g.change_form(c.order[0])
    g.enter_room(r)
    scene.bind_game(g)
    assert(g.room_clear() and not g.defeated() and g.active.size()>=3)
    g.pos=g.Lanterns.spot(g)
    g.timeout=0
    await snap("pack-"+str(top))
    g.action(KEY_ENTER)
    assert(g.mode=="talk" and g.Lanterns.pages(g).size()==3)
    for i in 2: g.action(KEY_ENTER)
    await snap("record-"+str(top))
    g.action(KEY_ENTER)
    assert(g.mode=="play" and g.Lanterns.marked(g,g.Lanterns.RECORD))
    var f=g.active[0]
    g.pos=f.pos-Vector2(28,0)
    g.timeout=0
    assert(g.Kinship.attitude(g,f)==g.Kinship.KIN)
    await snap("kin-"+str(top))
    if "--frames" in OS.get_cmdline_user_args():
        g.mode="pause"
        await snap("pause-"+str(top))
        scene.touch.browser=true
        scene.VIEW=scene.touch.SIZE
        root.content_scale_size=Vector2i(scene.VIEW)
        for child in scene.get_children():
            if child is CanvasItem: child.queue_redraw()
        await snap("touch-"+str(top))
        scene.touch.browser=null
        scene.VIEW=Run.Cavern.VIEW
        root.content_scale_size=Vector2i(scene.VIEW)
        for child in scene.get_children():
            if child is CanvasItem: child.queue_redraw()
        g.mode="play"
        g.change_form(0)
        g.timeout=0
        await snap("hostile-"+str(top))
        g.change_form(g.Combat.WEAK[f.kind])
        g.timeout=0
        await snap("hunt-"+str(top))
        g.change_form(f.kind)
    g.pos=f.pos
    g.awake=true
    for i in 12: g.step(Vector2.ZERO,false,DT)
    assert(g.hp==g.max_hp and f.state=="idle" and g.xp==0)
    g.change_form(0)
    assert(not g.room_clear())
    g.change_form(f.kind)
    g.pos=c.doors[r][0]
    g.door_cooldown=0
    g.action(KEY_ENTER)
    assert(g.checkpoint==0 and f.hp==f.max_hp and g.bag==[0,0,0,0])
    g.enter_room(r)
    g.hit(f,1,0)
    g.change_form(0)
    g.change_form(f.kind)
    assert(not g.room_clear() and not g.friendly(g.active.back()))
    g.enter_room(c.BOSS)
    g.change_form(c.boss_kind)
    assert(not g.room_clear() and not g.friendly(g.active[0]))
    print("PASS story with living pack, exit, betrayal and guardian / overhead ",top)

func group(count):
    var p=Party.new(scene.cast,4826,true,count)
    p.enable_kinship()
    var a=p.actors[0]
    var room=a.cave.path[1]
    var kind=a.cave.order[0]
    for i in count:
        var g=p.actors[i]
        if i<3:
            p.bonds[i]=kind+3*i
            p.equip(i)
            g.change_form(kind)
        g.enter_room(room)
    return p

func coop():
    var p=group(2)
    var a=p.actors[0]
    var b=p.actors[1]
    var f=a.active[0]
    assert(a.room_clear() and b.room_clear())
    b.change_form(0)
    assert(a.room_clear() and b.friendly(f))
    # The other form is exposed in a mixed encounter.
    for member in a.active: member.erase("settlement")
    assert(not a.room_clear())
    a.pos=f.pos
    b.pos=f.pos+Vector2(36,0)
    a.awake=true
    p.step([{},{}])
    assert(f.seat==1 and a.hp==a.max_hp)
    var bolt={owner=f,vel=Vector2.ZERO,power=1,pos=a.pos,ttl=.3,kind=f.kind}
    a.bolts.append(bolt)
    a.effects(DT,[a,b])
    assert(a.hp==a.max_hp and bolt in a.bolts)
    a.bolts.clear()
    b.change_form(f.kind)
    assert(a.room_clear())
    b.weapon=Run.Abilities.WAND
    b.gear.append(b.weapon)
    b.pos=f.pos
    Run.Abilities.launch(b,1)
    a.effects(DT,[a,b])
    assert(f.hp<f.max_hp and a.friendly(f) and not b.friendly(f) and not a.room_clear())
    b.change_form(0)
    b.hp=3
    b.change_form(f.kind)
    b.hp=2
    var save=Slot.new()
    assert(save.begin(p))
    var copy=save.restore(scene.cast)
    assert(copy and copy.actors[0].friendly(copy.actors[0].active[0]))
    var remote=copy.actors[1]
    assert(remote.hp==2 and remote.health(0)==3 and not remote.friendly(remote.active[0]))
    b.damage(99,0)
    p.after_damage()
    assert(b.mode=="down" and b.health(0)==3)
    p.revive(1)
    assert(b.hp==2 and b.health(0)==3 and not a.room_clear())
    print("PASS co-op targeting, contact, bolt ownership, cold restore and revive")

func passage_vote():
    var p=group(2)
    var a=p.actors[0]
    var f=a.active[0]
    for g in p.actors:
        g.pos=g.cave.doors[g.checkpoint][0]
        g.door_cooldown=0
    p.step([USE,USE])
    assert(p.transitions==1 and a.checkpoint==0 and f.hp==f.max_hp)
    var four=group(4)
    var g=four.actors[0]
    assert(g.room_clear())
    for i in 3: four.actors[i].change_form(0)
    assert(not g.room_clear())
    g.change_form(g.forms[1])
    assert(g.room_clear())
    four.present[0]=false
    assert(not g.room_clear())
    four.present[0]=true
    for member in g.active: member.erase("settlement")
    for i in [1,2]: four.actors[i].change_form(four.actors[i].forms[1])
    four.present[3]=false
    assert(g.room_clear())
    four.present[3]=true
    var enemy=g.active[0]
    var neutral=four.actors[3]
    var counter=four.actors[2]
    counter.change_form(0)
    neutral.pos=enemy.pos+Vector2(70,0)
    counter.pos=enemy.pos+Vector2(90,0)
    assert(g.Kinship.target(enemy,four.actors)==neutral)
    counter.weapon=g.Combat.WEAK[enemy.kind]
    assert(g.Kinship.target(enemy,four.actors)==counter)
    assert(g.Kinship.attitude(neutral,enemy)==g.Kinship.HOSTILE)
    assert(g.Kinship.attitude(counter,enemy)==g.Kinship.HUNTING)
    print("PASS peaceful consent, roster changes and weapon counter priority")

func couch():
    var duo=load("res://game/local_party.tscn").instantiate()
    root.add_child(duo)
    duo.set_physics_process(false)
    await physics_frame
    var a=duo.party.actors[0]
    var b=duo.party.actors[1]
    assert(a.world.kin and a.room_clear() and b.room_clear())
    var f=a.active[0]
    for view in duo.views:
        view.score.muted=true
        view.game.pos=f.pos-Vector2(20+view.seat*38,0)
        view.game.timeout=0
        view.cam=view.target_camera()
    var key=InputEventKey.new()
    key.pressed=true
    key.keycode=KEY_J
    duo._input(key)
    for i in 55:
        duo._physics_process(DT)
        if f.has("anger"): break
    assert(not a.friendly(f) and b.friendly(f) and not b.room_clear())
    assert(a.Kinship.attitude(a,f)==a.Kinship.HUNTING and b.Kinship.attitude(b,f)==b.Kinship.KIN)
    if "--frames" in OS.get_cmdline_user_args():
        await process_frame
        await process_frame
        await RenderingServer.frame_post_draw
        assert(root.get_texture().get_image().save_png("res://../work/kin-couch.png")==OK)
        duo.party.step([{actions=[KEY_P]},{actions=[KEY_P]}])
        assert(duo.party.paused)
        for view in duo.views: view.queue_redraw()
        await process_frame
        await process_frame
        await RenderingServer.frame_post_draw
        assert(root.get_texture().get_image().save_png("res://../work/kin-couch-pause.png")==OK)
    for view in duo.views: view.score.silence()
    duo.queue_free()
    await process_frame
    await process_frame
    print("PASS split-screen attack only exposes the player who hit")

func run():
    scene=load("res://game/mosslight.tscn").instantiate()
    scene.direct=true
    scene.intro_file=""
    root.add_child(scene)
    scene.set_physics_process(false)
    scene.score.muted=true
    await physics_frame
    routes()
    bodies()
    for top in [false,true]: await passage(top)
    coop()
    passage_vote()
    scene.score.silence()
    scene.queue_free()
    await process_frame
    await process_frame
    await couch()
    quit()
