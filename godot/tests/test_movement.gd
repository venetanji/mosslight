extends SceneTree

const Cavern=preload("res://game/cavern.gd")
const DT=1.0/60
var scene
var g
var capture=false
var out=ProjectSettings.globalize_path("res://../work/pogo/")

func _initialize(): call_deferred("run")

func fresh(depth=1):
    scene.start(4826,false)
    g=scene.game
    g.depth=depth
    g.load_floor()
    for f in g.active: f.hp=0

func jump_height(hold):
    fresh()
    g.action(KEY_SPACE)
    var peak=0.0
    for tick in range(75):
        g.step(Vector2.ZERO,false,DT,tick<hold)
        peak=maxf(peak,Cavern.FLOOR_Y-g.pos.y)
        if tick==1: assert(g.speed.y<0)
        if g.ground: break
    assert(g.ground and g.pos.y==Cavern.FLOOR_Y)
    return peak

func check_jumps():
    var heights=[]
    for hold in [1,4,7,10,15,30,60]:
        heights.append(jump_height(hold))
    print("Jump heights in px for 1, 4, 7, 10, 15, 30, 60 ticks: ",heights)
    assert(heights[0]>20 and heights[0]<30 and heights[0]==heights[1])
    assert(heights[5]==heights[6] and heights[5]>72 and heights[5]<87)
    for i in range(2,6): assert(heights[i]>heights[i-1])
    # A release cannot be reversed by holding again. Walking off a ledge
    # permits one late jump, and an early press queues one on landing.
    fresh()
    g.ground=false
    g.pos.y=90
    for i in range(3): g.step(Vector2.ZERO,false,DT)
    g.action(KEY_SPACE)
    g.step(Vector2.ZERO,false,DT,true)
    assert(g.speed.y<0 and g.coyote==0)
    for i in range(6): g.step(Vector2.ZERO,false,DT,false)
    var speed=g.speed.y
    g.step(Vector2.ZERO,false,DT,true)
    assert(g.speed.y>speed)
    g.pos.y=Cavern.FLOOR_Y-4
    g.speed.y=180
    g.action(KEY_SPACE)
    for i in range(4): g.step(Vector2.ZERO,false,DT,true)
    assert(not g.ground and g.speed.y<0)
    fresh()
    g.action(KEY_SHIFT)
    g.step(Vector2.RIGHT,false,DT,false)
    assert(g.dash>0 and g.speed.x>250 and g.ground)
    fresh()
    g.action(KEY_ENTER)
    assert(g.top)
    g.action(KEY_SPACE)
    g.step(Vector2.ZERO,false,DT,false)
    assert(g.top and g.hop>0 and not g.ground and g.dash==0)
    assert(g.above_hazard() and not g.above_enemy())
    for i in range(10): g.step(Vector2.ZERO,false,DT,false)
    assert(g.above_hazard() and g.above_enemy())
    for i in range(18): g.step(Vector2.ZERO,false,DT,false)
    assert(g.ground and g.hop==0)
    g.action(KEY_SHIFT)
    g.step(Vector2.RIGHT,false,DT,false)
    assert(g.top and g.dash>0 and g.speed.y==0 and not g.has_spikes())

func held_dash():
    for top in [false,true]:
        fresh()
        if top: g.action(KEY_ENTER)
        var start=g.pos
        g.action(KEY_SHIFT)
        for j in range(62):
            g.step(Vector2.ZERO,false,DT,false,true)
            assert(g.speed==Vector2.RIGHT*g.DASH_SPEED)
        assert(g.sprinting and g.dash_window==0 and g.invincible==0 and g.recharge==0)
        assert(absf(g.pos.x-start.x-g.DASH_SPEED*62*DT)<.1)
        g.step(Vector2.LEFT,false,DT,false,true)
        assert(g.speed.x==-g.DASH_SPEED)
        g.action(KEY_SPACE)
        g.step(Vector2.ZERO,false,DT,true,true)
        assert(g.speed.x==-g.DASH_SPEED and not g.ground)
        g.step(Vector2.ZERO,false,DT,true,false)
        assert(g.speed.x==0 and not g.sprinting)
        g.step(Vector2.RIGHT,false,DT,true,true)
        g.damage(1,0,Vector2.LEFT)
        assert(g.hp==g.max_hp-1)
    print("PASS held dash, steering, jump, release and finite dodge window")

func contacts():
    # A press over bare floor cannot bounce. A missed spike costs one heart.
    fresh()
    g.ground=false
    g.pos.y=142
    g.action(KEY_J)
    for tick in range(24): g.step(Vector2.DOWN,false,DT)
    assert(g.ground and g.impact_time==0)
    g.pos=Vector2(Cavern.SPIKE_X+14,150)
    g.ground=false
    for tick in range(20): g.step(Vector2.ZERO,false,DT)
    assert(g.hp==g.max_hp-1 and g.ground and g.pos.x<Cavern.SPIKE_X)
    # No renewed damage while the equipped weapon is recovering.
    for weapon in range(4):
        fresh()
        g.weapon=weapon
        var target=g.active[0]
        target.hp=20
        target.cool=5
        g.form=1
        g.jumped=2
        for attempt in range(2):
            g.ground=false
            g.pos=target.pos-Vector2(0,30)
            g.speed=Vector2.ZERO
            g.action(KEY_J)
            for tick in range(4): g.step(Vector2.DOWN,false,DT)
            assert(g.speed.y<0 and g.jumped==1 and g.impact_time>0)
            if attempt==0:
                assert(target.hp<20 and g.cooldown>0)
                target.max_hp=target.hp
                for tick in range(16): g.step(Vector2.ZERO,false,DT)
            else: assert(target.hp==target.max_hp)
        g.action(KEY_SPACE)
        g.step(Vector2.ZERO,false,DT,true)
        assert(g.jumped==2 and g.speed.y<0)
    fresh()
    var room=g.cave.path[2]
    g.enter_room(room)
    for f in g.active: f.hp=0
    g.pos=g.cave.thorn(room,0)-Vector2(0,23)
    g.ground=false
    g.action(KEY_J)
    for i in range(4): g.step(Vector2.DOWN,false,DT)
    assert(g.speed.y<0 and g.hp==g.max_hp)

func crossing(depth,weapon):
    fresh(depth)
    g.weapon=weapon
    g.pos.x=Cavern.SPIKE_X-40
    scene.cam=scene.target_camera()
    g.action(KEY_SPACE)
    var count=0
    var waiting=false
    for tick in range(210):
        if g.speed.y>0 and g.pos.y>Cavern.SPIKE_TIP-47 and g.pos.x<g.cave.spike_end and not waiting:
            g.action(KEY_J)
            waiting=true
        scene.advance(Vector2(1,1) if tick>1 else Vector2.RIGHT,false,DT,tick<30)
        if g.impact_time>0 and waiting and g.speed.y<0:
            count+=1
            waiting=false
        if capture and depth==3 and weapon==0 and tick%2==0:
            scene.queue_redraw()
            await process_frame
            await RenderingServer.frame_post_draw
            root.get_texture().get_image().save_png(out+"%03d.png"%int(tick/2))
        if g.spike_reward: break
    assert(count>=1 and g.hp==g.max_hp and g.spike_reward,"Failed crossing %d / %d at %s"%[depth,weapon,g.pos])
    assert(g.bag==[0,1,1,1])
    g.pos=g.cave.shrines[0][0]
    g.action(KEY_ENTER)
    assert(g.top)
    for j in range(70): g.step(Vector2.ZERO,false,DT)
    g.action(KEY_ENTER)
    assert(not g.top)
    assert(g.spike_reward and not g.has_spikes())
    g.pos.x=g.cave.spike_end+52
    g.step(Vector2.ZERO,false,DT)
    assert(g.bag==[0,1,1,1])

func check_room_ends():
    var room=g.cave.rooms[g.checkpoint]
    var width=scene.VIEW.x
    g.pos.x=room.position.x+Cavern.SIDE_MARGIN
    var left=scene.target_camera().x
    g.pos.x=room.end.x-Cavern.SIDE_MARGIN
    var right=scene.target_camera().x+width
    # Even after a screen shake, show at least one solid column on either side.
    assert(left<=room.position.x-Cavern.CELL-2 and right>=room.end.x+Cavern.CELL+2)
    assert(left>=-scene.floor_layer.position.x and right<=scene.floor_cache.size.x-scene.floor_layer.position.x)

func room_ends():
    fresh()
    g.with_regions(true,true,true,true)
    var original=scene.VIEW
    for size in [original,scene.touch.SIZE]:
        scene.VIEW=size
        for room in g.cave.grid.size():
            if room==Cavern.BOSS: continue
            g.enter_room(room)
            check_room_ends()
        g.enter_room(g.groves.sites.keys()[0])
        g.groves.toggle_space(g)
        g.groves.arrive(g)
        check_room_ends()
        g.groves.toggle_space(g)
    scene.VIEW=original
    print("PASS platform room ends and grove walls at desktop and touch widths")

func arena_walls():
    for depth in range(1,scene.Run.LAST_FLOOR+1):
        fresh(depth)
        for side in [-1,1]:
            g.enter_room(Cavern.BOSS)
            var boss=g.active[0]
            boss.cool=10
            var camera=scene.target_camera()
            var toward=Vector2(side,0)
            var edge=Cavern.SIDE_MARGIN if side<0 else g.cave.rooms[Cavern.BOSS].end.x-Cavern.SIDE_MARGIN
            g.pos.x=edge-48*side
            g.action(KEY_SPACE)
            for tick in 42:
                g.step(toward,false,DT,true)
                if g.wall and g.speed.y>=0: break
            assert(g.wall==side and not g.ground and g.pos.x==edge)
            for tick in 8: g.step(toward,false,DT)
            assert(g.speed.y==32 and g.wall==side)
            var first=g.pos.y
            # Steer back to the same vine. The other wall is a room away.
            g.action(KEY_SPACE)
            for tick in 52:
                g.step(toward,false,DT,true)
                if tick==0: assert(g.kick>0 and g.speed.x*side<0)
                if g.wall: break
            assert(g.wall==side and g.pos.y<first-40 and scene.target_camera()==camera)
            g.step(-toward,false,DT)
            assert(not g.wall and g.wall_grace>0)
            g.action(KEY_SPACE)
            g.step(-toward,false,DT,true)
            assert(g.kick>0 and g.speed.y<0)
            for tick in 80:
                g.step(Vector2.ZERO,false,DT,true)
                if g.ground: break
            assert(g.ground and not g.wall and not g.wall_grace and not g.kick)
        g.pos=g.cave.shrines[Cavern.BOSS][0]
        g.action(KEY_ENTER)
        assert(g.top and not g.cave.arena_vines.has_area())
    print("PASS both guardian walls, same-wall climbs, late kicks and overhead shifts")

func traversal():
    var kinds={}
    for depth in range(1,4):
        fresh(depth)
        for room in range(8):
            g.enter_room(room)
            if room not in g.cave.shafts: continue
            var shaft=g.cave.shafts[room].front()
            g.pos=Vector2(shaft.get_center().x,Cavern.BASE)
            var dir=Vector2.RIGHT
            var kicks=0
            g.action(KEY_SPACE)
            for frame in range(290):
                if g.pos.y<=shaft.position.y: dir=Vector2.RIGHT if g.pos.x<shaft.end.x+32 else Vector2.ZERO
                if g.wall and g.speed.y>=0:
                    dir.x=-g.wall
                    kicks+=1
                    g.action(KEY_SPACE)
                g.move(dir,DT,true)
                if g.ground and g.pos.y==shaft.position.y: break
            assert(kicks>=2 and g.ground and g.pos.y==shaft.position.y,"shaft %s %s %s"%[room,depth,g.pos])
        g.enter_room(0)
        g.pos=g.cave.shrines[0][0]
        g.action(KEY_ENTER)
        assert(g.top)
        for room in range(1,8):
            g.enter_room(room)
            for pool in g.cave.pools[room]:
                kinds[pool.kind]=true
                g.hp=g.max_hp
                g.invincible=0
                g.poison=0
                g.pos=pool.rect.get_center()
                var safe=g.safe_ground
                g.check_pools(.1)
                if pool.kind==Cavern.POISON:
                    assert(g.hp==g.max_hp-1 and g.last_hit.begins_with("Poison"))
                    g.check_pools(DT)
                if pool.kind==Cavern.PIT or pool.kind>=Cavern.SPIKES: assert(g.pos==safe)
                assert(g.hp==g.max_hp-(2 if pool.kind==Cavern.LAVA else 1))
                var axis=Vector2.RIGHT if pool.rect.size.y>pool.rect.size.x else Vector2.DOWN
                for direction in [axis,-axis]:
                    hop_across(room,pool.rect,direction,1,0)
                    hop_across(room,pool.rect,direction,1,4)
                    hop_across(room,pool.rect,direction,1,0,3)
                    hop_across(room,pool.rect,direction,13,0)
                    # Gallery buttresses leave less room on the approach.
                    if axis==Vector2.DOWN: hop_across(room,pool.rect,direction,22,0)
    assert(kinds.size()==6)
    print("PASS shaft climbs and two-way jumps across all six overhead hazards")

func hop_across(room,rect,dir,lead,delay,approach=0):
    g.enter_room(room)
    for f in g.active: f.hp=0
    g.hp=g.max_hp
    var half=absf(dir.dot(rect.size))*.5
    g.pos=rect.get_center()-dir*(half+lead)
    for tick in range(approach):
        g.step(dir,false,DT)
        assert(g.hp==g.max_hp and g.poison==0 and g.recovery_time==0,"Hit before jump on approach tick %d at %s"%[tick,rect])
    if approach: assert(rect.has_point(g.pos))
    g.action(KEY_SPACE)
    for tick in range(30):
        g.step(Vector2.ZERO if tick<delay else dir,false,DT)
        assert(g.hp==g.max_hp and g.poison==0 and g.recovery_time==0,
            "Hop from %dpx, delay %d, tick %d, dir %s across %s"%[lead,delay,tick,dir,rect])
        if g.ground: break
    assert(g.ground and dir.dot(g.pos-rect.get_center())>half,"hop %s %s %s -> %s"%[rect,lead,dir,g.pos])

func liquid_crossings():
    fresh()
    g.action(KEY_ENTER)
    var room=1
    g.enter_room(room)
    g.cave.traps.erase(room)
    var pool=g.cave.pools[room][0]
    var bed=pool.rect
    assert(bed.size.y==16)
    for kind in [Cavern.POISON,Cavern.LAVA,Cavern.PIT]:
        pool.kind=kind
        for dir in [Vector2.UP,Vector2.DOWN]:
            for motion in ["walk","sprint","dash","jump"]:
                g.enter_room(room)
                g.active.clear()
                g.hp=g.max_hp
                g.pos=bed.get_center()-dir*12
                g.safe_ground=g.pos
                if motion=="dash": g.action(KEY_SHIFT)
                if motion=="jump": g.action(KEY_SPACE)
                for tick in 30:
                    g.step(dir,false,DT,false,motion=="sprint")
                    if g.hp<g.max_hp or (g.pos-bed.get_center()).dot(dir)>10: break
                if motion in ["walk","sprint"]:
                    assert(g.hp==g.max_hp-(2 if kind==Cavern.LAVA else 1),str([kind,dir,motion,g.pos]))
                else:
                    assert(g.hp==g.max_hp and (g.pos-bed.get_center()).dot(dir)>10)
    pool.kind=Cavern.POISON
    g.enter_room(room)
    g.active.clear()
    g.hp=g.max_hp
    g.pos=bed.get_center()
    for tick in 30: g.step(Vector2.ZERO,false,DT)
    assert(g.hp==g.max_hp-1)
    for tick in 30: g.step(Vector2.ZERO,false,DT)
    assert(g.hp==g.max_hp-2)
    print("PASS walking, sprinting, repeat damage, clean dashes and jumps across 16 px pools in both directions")

func hop_landing():
    fresh()
    g.action(KEY_ENTER)
    var room=1
    g.enter_room(room)
    for f in g.active: f.hp=0
    var bed=g.cave.pools[room][1].rect
    g.pos=bed.get_center()-Vector2.DOWN*(bed.size.y*.5+1)
    g.action(KEY_SPACE)
    g.action(KEY_SHIFT)
    g.step(Vector2.DOWN,false,DT)
    assert(g.dash>0 and g.above_hazard() and g.hp==g.max_hp)
    for i in range(30): g.step(Vector2.ZERO,false,DT)
    assert(g.ground and g.pos.y>bed.end.y and g.hp==g.max_hp)
    # Stopping over the spikes must still hurt, even with a second jump queued.
    g.pos=bed.get_center()+Vector2.DOWN*(bed.size.y*.5+1)
    g.action(KEY_SPACE)
    for tick in range(30):
        if tick==23: g.action(KEY_SPACE)
        g.step(Vector2.UP if tick<5 else Vector2.ZERO,false,DT)
        if g.recovery_time>0: break
    assert(g.recovery_time>0 and g.hp==g.max_hp-1)
    # Neither holding still on the lip nor sprinting across grants a free pass.
    for motion in ["stop","walk","sprint"]:
        g.enter_room(room)
        g.hp=g.max_hp
        g.pos=bed.get_center()-Vector2.DOWN*(bed.size.y*.5+1)
        for tick in range(8):
            var dir=Vector2.ZERO if motion=="stop" and tick>0 else Vector2.DOWN
            g.step(dir,false,DT,false,motion=="sprint")
            if g.recovery_time>0: break
        assert(g.recovery_time>0 and g.hp==g.max_hp-1,motion)
    print("PASS late takeoff, landing damage and grounded hazard contact")

func ridge_contacts():
    # Both kinds of hanging patch clear a tap but interrupt a full jump.
    var vines={}
    for depth in range(1,4):
        fresh(depth)
        var route=g.cave.ridges[0]
        for patch in route.hazards:
            if patch.down:
                for hold in [4,30]:
                    fresh(depth)
                    g.pos=Vector2(patch.rect.get_center().x,patch.rect.position.y+112)
                    g.action(KEY_SPACE)
                    for tick in range(45): g.step(Vector2.ZERO,false,DT,tick<hold)
                    assert(g.hp==g.max_hp-int(hold==30),"ceiling %s hold %s"%[patch,hold])
        for room in range(8):
            var patch=g.cave.ridges[room].hazards.back()
            if patch.vine not in vines:
                vines[patch.vine]=true
                fresh(depth)
                g.enter_room(room)
                for f in g.active: f.hp=0
                g.pos=Vector2(patch.rect.get_center().x,patch.rect.position.y-12)
                g.ground=false
                g.speed.y=100
                g.action(KEY_J)
                for tick in range(15): g.step(Vector2.DOWN,false,DT)
                assert(g.hp==g.max_hp-1 and g.hurt>0)
        for attack in [true,false]:
            fresh(depth)
            g.bank=Vector2(route.ledges[0].get_center().x,route.ledges[0].position.y)
            g.pos=Vector2(route.teeth.get_center().x,route.teeth.position.y-24)
            g.ground=false
            g.speed.y=110
            if attack: g.action(KEY_J)
            for tick in range(11): g.step(Vector2.DOWN,false,DT)
            if attack: assert(g.speed.y<0 and g.hp==g.max_hp)
            else: assert(g.pos==g.bank and g.hp==g.max_hp-1)
        fresh(depth)
        g.form=1
        g.pos=Vector2(204,128)
        var peak=g.pos.y
        for tick in range(60):
            if tick==0 or tick==12: g.action(KEY_SPACE)
            g.step(Vector2.ZERO,false,DT,true)
            peak=minf(peak,g.pos.y)
            assert(g.cave.clear_body(0,g.pos))
        assert(peak==24+Cavern.BODY.y)
        for form in [0,1]:
            fresh(depth)
            g.form=form
            g.pos=route.perch
            for tick in range(105):
                if tick==0 or tick==25: g.action(KEY_SPACE)
                var right=tick>=31 and g.pos.x<route.roost.position.x+40
                g.step(Vector2.RIGHT if right else Vector2.ZERO,false,DT,true)
                if g.ground and tick>25 and (form==0 or 0 in g.wing_loot): break
            assert((0 in g.wing_loot)==(form==1),"roost %s %s %s"%[form,g.pos,route.roost])
    assert(vines.size()==2)
    print("PASS solid roofs, variable clearance, crystal and briar damage, metal rebounds and Duskwing rewards")

func recovery():
    for kind in ["spur","trench","pit","spikes"]:
        fresh()
        var dir=Vector2.RIGHT
        if kind=="spur":
            g.pos.x=Cavern.SPIKE_X
        elif kind=="trench":
            var route=g.cave.ridges[0]
            g.pos=route.teeth.get_center()
            g.bank=route.perch
            g.ground=false
        else:
            g.action(KEY_ENTER)
            var found=false
            for room in range(1,8):
                g.enter_room(room)
                for f in g.active: f.hp=0
                for pool in g.cave.pools[room]:
                    if pool.kind!=(Cavern.PIT if kind=="pit" else Cavern.SPIKES): continue
                    g.pos=pool.rect.get_center()
                    found=true
                    break
                if found: break
            assert(found)
        if kind!="pit": g.action(KEY_SHIFT)
        g.step(dir,false,DT,false,true)
        assert(g.recovery_time>0 and g.hp==g.max_hp-1,kind)
        var at=g.pos
        for tick in range(35):
            if tick==12:
                g.action(KEY_SPACE)
                g.action(KEY_SHIFT)
            g.step(dir,false,DT,true,true)
            assert(g.pos==at and g.speed==Vector2.ZERO and not g.sprinting,kind)
        assert(g.recovery_time==0)
        g.step(Vector2.LEFT,false,DT)
        assert(g.pos.x<at.x and g.dash==0 and g.ground)
    print("PASS recovery delay, held direction, held sprint and buffered actions after four types of fall")

func run():
    scene=load("res://game/mosslight.tscn").instantiate()
    scene.direct=true
    scene.intro_file=""
    root.add_child(scene)
    scene.set_physics_process(false)
    scene.pad.select(-1)
    scene.score.muted=true
    capture=DisplayServer.get_name()!="headless"
    if capture:
        root.size=Vector2i(640,360)
        DirAccess.make_dir_recursive_absolute(out)
    check_jumps()
    held_dash()
    room_ends()
    arena_walls()
    traversal()
    liquid_crossings()
    hop_landing()
    ridge_contacts()
    recovery()
    contacts()
    for depth in range(1,4):
        for weapon in range(4): await crossing(depth,weapon)
    print("PASS jump heights, early and late inputs, air reset, pogo contacts and 12 spike crossings")
    scene.queue_free()
    await process_frame
    quit()
