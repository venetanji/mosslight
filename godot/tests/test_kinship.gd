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
    var hostiles=0
    var creatures=0
    var on_path=0
    var road=0
    var ordinary=0
    var empty=0
    var bound_rooms=0
    var divided_rooms=0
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
            var whole=false
            var divided=false
            for room in c.grid.size():
                g.enter_room(room)
                var f=g.active[0]
                total+=1
                # A player can switch bodies between kills. Only count foes
                # that no disguise can pacify, even with every form unlocked.
                for other in g.active:
                    creatures+=1
                    g.change_form(other.kind)
                    if not g.friendly(other): hostiles+=1
                g.change_form(f.kind)
                if room in c.path: road+=1
                var bound=g.active.filter(func(other):return g.Kinship.bound(g,other))
                var parts=0
                for other in g.active:
                    if other.boss: continue
                    var amount=g.Kinship.parts(g,other)
                    parts+=amount
                    if other.elite: assert(amount==3)
                    else:
                        ordinary+=1
                        if amount==0: empty+=1
                if room in [0,c.path[2]]:
                    assert(not g.room_clear() and bound.size()==g.active.size())
                if room==c.path[2]: assert(parts>=2)
                if room==c.path[1] or room in [c.west.north.back(),c.west.south.back(),c.west.outpost]:
                    assert(g.room_clear())
                if f.has("settlement"):
                    assert(g.room_clear()==bound.is_empty() and not g.defeated())
                    if room in c.locks: assert(f.kind==c.locks[room])
                    if bound.size()==g.active.size():
                        whole=true
                        bound_rooms+=1
                    elif bound:
                        divided=true
                        divided_rooms+=1
                        assert(g.friendly(g.active.back()))
                    if bound:
                        assert(not g.friendly(bound[0]))
                        g.cleared=true
                        assert(g.room_clear() and g.friendly(bound[0]))
                        g.cleared=false
                if room in c.champions or room in c.rivals or room==c.BOSS: assert(not g.room_clear())
                if g.room_clear():
                    peaceful+=1
                    if room in c.path: on_path+=1
                g.change_form(0)
                assert(not g.room_clear())
            assert(whole and divided)
    assert(hostiles>=creatures*.45 and peaceful>=total*.12 and peaceful<=total*.25)
    assert(empty>ordinary*.19 and empty<ordinary*.31)
    print("PASS loot ",empty," empty / ",ordinary," ordinary, corrupted packs ",bound_rooms," full / ",divided_rooms," mixed")
    print("Hostile in every form ",hostiles,"/",creatures)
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

func opening_fight(top):
    scene.start(4826,top)
    var g=scene.game
    var guard=g.active[0]
    assert(g.form==guard.kind and g.Kinship.bound(g,guard))
    assert(not g.room_clear() and g.exit_state(0,g.cave.path[1])=="fight")
    # Walk into range in the matching body without provoking the guard.
    for i in 420:
        var delta=guard.pos-g.pos
        var move=delta.normalized() if top else Vector2.RIGHT
        g.step(move if delta.length()>54 else Vector2.ZERO,false,DT)
        if guard.state=="windup": break
    assert(guard.state=="windup" and guard.hp==guard.max_hp)
    await snap("opening-"+str(top))
    g.change_form(g.Combat.WEAK[guard.kind])
    for i in 360:
        var delta=guard.pos-g.pos
        var move=delta.normalized() if top else Vector2(signf(delta.x),0)
        if not top and absf(delta.x)<18 and delta.y< -10: move=Vector2.UP
        g.step(move,true,DT)
        if g.room_clear(): break
    assert(g.room_clear() and g.defeated() and g.hp>0 and g.xp==1,str([guard.pos,g.pos,guard.hp,g.hp,g.xp]))
    print("PASS opening guard attacked a matching form and fell to player attacks / overhead ",top)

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

func smithy(top):
    var g=Run.new(scene.cast,4826,top)
    g.world.kin=true
    g.with_regions(true,true,true,true)
    g.forms=[0,1,2,3]
    var c=g.cave
    scene.bind_game(g)
    g.bag=[0,1,1,0]
    g.action(KEY_X)
    g.fuse(1)
    assert(g.mode=="play" and not g.can_fuse(1) and g.gear==[0] and g.bag==[0,1,1,0])
    g.bag=[0,0,0,0]
    g.enter_room(c.path[2])
    for f in g.active:
        for i in 3: g.hit(f,100,0)
    g.deaths.clear()
    g.drops.clear()
    g.particles.clear()
    assert(g.bag[1]+g.bag[2]+g.bag[3]>=2)
    g.pos=g.market.position(g)-Vector2(52,0)
    await snap("smith-"+str(top))
    g.pos=g.market.position(g)
    g.ground=true
    g.timeout=0
    assert(g.at_forge() and "Forge" in scene.interaction()[2])
    await snap("market-"+str(top))
    g.action(KEY_X)
    assert(g.mode=="forge")
    for i in range(1,7):
        if g.can_fuse(i):
            g.fuse(i)
            break
    assert(g.gear.size()==2 and g.mode=="play")
    g.enter_room(0)
    g.action(KEY_Q)
    assert(g.weapon==0)
    g.enter_room(c.west.hollows.back())
    for f in g.active:
        for i in 3: g.hit(f,100,0)
    g.deaths.clear()
    g.drops.clear()
    g.particles.clear()
    g.pos=g.Lanterns.spot(g)
    g.timeout=0
    assert(g.at_forge())
    await snap("kiln-"+str(top))
    g.action(KEY_X)
    assert(g.mode=="forge")
    g.action(KEY_X)
    g.action(KEY_ENTER)
    assert(g.mode=="talk")
    g.action(KEY_X)
    for r in c.west.north:
        g.enter_room(r)
        if not g.active.any(func(f):return f.get("bound",false)): continue
        if g.active.all(func(f):return f.get("bound",false)): continue
        var f=g.active[0]
        var neighbor=g.active.back()
        g.change_form(f.kind)
        g.timeout=0
        g.pos=f.pos-Vector2(44,0)
        neighbor.pos=f.pos+Vector2(42,0)
        assert(g.Kinship.attitude(g,f)==g.Kinship.BOUND and g.friendly(neighbor))
        await snap("bound-"+str(top))
        for i in 3: g.hit(f,100,0)
        assert(g.room_clear() and g.friendly(neighbor) and not g.defeated())
        # Defeat the sovereign through the final damage event. A surviving
        # pack in a different room must become approachable on backtracking.
        var pack=c.foes.filter(func(other):return other.hp>0 and other.has("bound"))[0]
        assert(g.Kinship.bound(g,pack))
        g.enter_room(c.BOSS)
        var king=g.active[0]
        king.stun=1
        king.hp=1
        g.hit(king,1,0)
        assert(g.cleared)
        g.enter_room(pack.room)
        g.change_form(pack.kind)
        assert(not g.Kinship.bound(g,pack) and g.friendly(pack))
        print("PASS mixed pack, crown release, first forge, remote lockout and kiln ",top)
        return
    assert(false,"Expected a mixed bank")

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

func shared_forge():
    var p=group(4)
    var a=p.actors[0]
    var b=p.actors[1]
    for g in p.actors: g.enter_room(a.cave.path[2])
    for f in a.active:
        var count=a.drops.size()
        for i in 3: b.hit(f,100,0)
        assert(a.drops.size()==count+a.Kinship.parts(a,f))
        for g in p.actors: assert(g.bag==a.bag and g.drops.size()==a.drops.size() and g.level==a.level)
    var ledger=a.bag.duplicate()
    var site=a.market.position(a)
    for g in p.actors: g.pos=site
    b.pos=site+Vector2(45,0)
    p.step([{actions=[KEY_X]},{actions=[KEY_X]},{},{}])
    assert(a.mode=="forge" and b.mode=="play")
    var recipe=0
    for i in range(1,7):
        if a.can_fuse(i):
            recipe=i
            break
    assert(recipe)
    if recipe>3: p.step([{actions=[KEY_E]},{},{},{}])
    p.step([{actions=[KEY_1+(recipe-1)%3]},{},{},{}])
    assert(a.weapon==recipe and a.mode=="play" and b.bag==ledger and b.gear==[0])
    var mixed=a.cave.west.north.filter(func(r):
        return a.cave.foes.any(func(f):return f.room==r and f.has("bound")) and a.cave.foes.any(func(f):return f.room==r and not f.has("bound")))
    assert(mixed)
    for g in p.actors: g.enter_room(mixed[0])
    var save=Slot.new()
    assert(save.begin(p))
    var copy=save.restore(scene.cast)
    assert(copy and copy.actors[0].weapon==recipe and copy.actors[1].bag==ledger)
    for g in copy.actors:
        assert(g.Kinship.attitude(g,g.active[0])==g.Kinship.BOUND)
        assert(g.friendly(g.active.back()) and not g.room_clear())
    print("PASS four-seat loot, forge range, personal cost and corruption after restore")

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
    assert(a.world.kin and not a.room_clear() and not b.room_clear())
    assert(not a.friendly(a.active[0]) and not b.friendly(a.active[0]))
    for g in duo.party.actors:
        g.change_form(a.cave.order[0])
        g.enter_room(a.cave.path[1])
    assert(a.room_clear() and b.room_clear())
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
    for top in [false,true]:
        await opening_fight(top)
        await passage(top)
        await smithy(top)
    coop()
    shared_forge()
    passage_vote()
    scene.score.silence()
    scene.queue_free()
    await process_frame
    await process_frame
    await couch()
    quit()
