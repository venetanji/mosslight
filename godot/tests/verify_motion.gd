extends SceneTree

# Use a real 144 Hz render loop against the game's 60 Hz physics. A separate
# canvas draws both directions of the same pose for a pixel comparison.
class Mirror extends Node2D:
    var motion=preload("res://game/motion.gd").new()
    func _draw():
        draw_rect(Rect2(0,0,256,128),Color("101727"))
        motion.draw(self,1,155,Vector2(64,96),1,2,Color.WHITE)
        motion.draw(self,1,155,Vector2(192,96),-1,2,Color.WHITE)

func _initialize(): call_deferred("run")

# Record only poses requested by the real wing renderer. A fallback to
# the six-frame bat sheet would never reach this method.
class CampView extends "res://game/mosslight.gd":
    var wing_poses={}
    func flight_frame(seconds):
        var pose=super.flight_frame(seconds)
        wing_poses[pose]=true
        return pose

func check_camp():
    var camp=CampView.new()
    camp.book.prefix="user://motion-test-"
    camp.intro_file=""
    root.add_child(camp)
    camp.score.muted=true
    camp.title.home(camp.book)
    camp.title.companions=[1,2,3,4,5,6]
    # Measure what the menu draws. A clock that advances over identical
    # frames used to pass even when the mushroom had only five poses.
    var forms=camp.title.CampView.FORMS
    var feet=[Vector2i(49,302),Vector2i(548,302),Vector2i(598,302),
        Vector2i(76,155),Vector2i(32,219),Vector2i(82,219)]
    var seen={}
    for id in forms: seen[id]={}
    for i in 150:
        await process_frame
        await RenderingServer.frame_post_draw
        var screen=root.get_texture().get_image()
        for j in forms.size():
            var crop=screen.get_region(Rect2i(feet[j]-Vector2i(20,42),Vector2i(40,42)))
            seen[forms[j]][hash(crop.get_data())]=true
    assert(camp.game==null and camp.wing_poses.size()==96)
    for id in forms:
        assert(seen[id].size()>=144,str([id,seen[id].size()]))
    var age=camp.title.age
    camp.title.home(camp.book)
    assert(camp.title.age==age)
    camp.queue_free()
    await process_frame
    print("PASS all 96 Duskwing poses and 144 rendered frames for each other form at camp")

# Exercise the real atlas lookup and draw path. Draw the entire cast in
# one frame to catch texture eviction before the renderer consumes it.
class FormView extends "res://game/mosslight.gd":
    const FORMS=[0,2,3,4,5,6]
    const MOVES=["idle","run","strike","windup","guard","stagger"]
    var tick=0
    func _draw():
        draw_rect(Rect2(0,0,640,360),Color("171a33"))
        visual_time=tick/144.0
        for row in FORMS.size():
            var id=FORMS[row]
            for col in MOVES.size():
                var move=MOVES[col]
                if not move in cast[id].actions: continue
                var clip=cast[id].actions[move]
                var t=idle_frame(id) if move=="idle" else tick*6.0/clip.poses
                sprite(id,3,Vector2.RIGHT,Vector2(30+60*col,50+60*row),move,t,1,Color.WHITE)
            # The enlarged violet bestiary portrait shares the idle clock.
            sprite(id,0,Vector2.RIGHT,Vector2(450+110*(row%2),100+row/2*112),"idle",idle_frame(id),2,Color.WHITE)

func check_forms():
    var view=FormView.new()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.set_physics_process(false)
    view.score.muted=true
    var samples=[]
    for row in view.FORMS.size():
        var id=view.FORMS[row]
        for col in view.MOVES.size():
            var move=view.MOVES[col]
            if move in view.cast[id].actions:
                samples.append([id,move,Rect2i(60*col,60*row,60,60),view.cast[id].actions[move].poses,{}])
        samples.append([id,"portrait",Rect2i(400+110*(row%2),10+row/2*112,100,100),144,{}])
    for i in 144:
        view.tick=i
        view.queue_redraw()
        await RenderingServer.frame_post_draw
        var screen=root.get_texture().get_image()
        for sample in samples:
            if i<sample[3]:
                sample[4][hash(screen.get_region(sample[2]).get_data())]=true
    for sample in samples:
        assert(sample[4].size()==sample[3],str([sample[0],sample[1],sample[4].size(),sample[3]]))
    view.queue_free()
    await process_frame
    print("PASS six playable form packs, every action and 144 distinct idle and bestiary poses")

func check_guardian_hits(view,f):
    var g=view.game
    var m=view.motion
    g.pos=f.pos-Vector2(29,0)
    g.expose(f)
    g.awake=true
    var contacts=0
    var paused=0
    var last=-1
    var seen={}
    for tick in 200:
        var hp=f.hp
        var time=g.elapsed
        view.remember_tick()
        view.advance(Vector2.ZERO,tick in [24,90],1.0/60)
        if f.state!="open": break
        var pose=m.sample(f,g.elapsed,g.elapsed)
        assert(pose>=m.FALL_START and pose<=m.PRONE)
        if f.clock>=m.FALL_TIME and f.stun>=m.RISE_TIME:
            assert(pose>=m.KNEEL)
        if f.hp<hp:
            contacts+=1
            assert(pose==m.PRONE)
        if g.elapsed==time:
            assert(pose==last)
            paused+=1
            continue
        last=pose
        seen[pose]=true
        if tick%15==0:
            await process_frame
            await RenderingServer.frame_post_draw
            assert(m.resident==f.native)
    assert(contacts==2 and paused==4 and seen.size()>=24)
    assert(f.state=="idle" and f.stun==0)

func check_defeats(view):
    view.set_physics_process(false)
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        var seen={}
        for depth in range(1,g.LAST_FLOOR+1):
            g.depth=depth
            g.load_floor()
            for f in g.cave.foes:
                if not f.boss and f.native not in [2,3,7]: continue
                if f.native in seen: continue
                g.enter_room(f.room)
                g.active=[f]
                g.pos=f.pos-Vector2(46,0)
                if not top and g.Travel.flies(f): f.pos.y-=40
                view.cam=view.target_camera()
                view.opening=0
                if f.boss:
                    await check_guardian_hits(view,f)
                    g.expose(f)
                    f.clock=1.0
                f.stun=1
                f.hp=1
                g.hit(f,2,0,Vector2.RIGHT)
                var shell=f.boss and depth==g.LAST_FLOOR
                if shell:
                    assert(f.state=="awakening" and f.has("heart") and f.shell==f.pos and not g.deaths)
                else: assert(g.deaths.size()==1 and g.deaths[0].native==f.native)
                if f.boss and not shell:
                    var fallen=g.deaths[0].fallen
                    var first=view.motion.knockdown(fallen.age,fallen.left)
                    assert(view.motion.death(0,first)>=view.motion.KNEEL)
                # Force the draw itself to request its texture after a kill.
                view.motion.use(-1)
                for phase in [.05,.42,.82]:
                    if shell: f.clock=phase
                    else: g.elapsed=g.deaths[0].start+g.deaths[0].duration*phase
                    view.queue_redraw()
                    await process_frame
                    await RenderingServer.frame_post_draw
                    assert(view.motion.resident==f.native)
                seen[f.native]=true
        assert(seen.size()==8)
    print("PASS airborne, grounded and guardian defeat animations rendered in both views")
    print("PASS all five guardians fall, take two hits while down and recover in both views")

func run():
    root.size=Vector2i(640,360)
    await check_camp()
    await check_forms()
    var view=load("res://game/mosslight.tscn").instantiate()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.score.muted=true
    view.pad.select(-1)
    await process_frame
    view.start(4826,false)
    var g=view.game
    var actor=g.active[0]
    g.pos=actor.pos-Vector2(156,0)
    actor.cool=4
    g.awake=true
    view.arrive()
    view.opening=0
    var poses={}
    for i in 180:
        await process_frame
        await RenderingServer.frame_post_draw
        var pose=view.motion.sample(actor,view.visual_time,g.elapsed)
        if pose>=view.motion.RUN and pose<view.motion.WINDUP:
            poses[pose]=true
            assert(view.motion.face(actor)<0)
    assert(poses.size()==120)
    assert(absf(g.elapsed-1.25)<.04)
    g.mode="pause"
    await process_frame
    await RenderingServer.frame_post_draw
    var paused=view.visual_time
    for i in 8: await process_frame
    assert(is_equal_approx(view.visual_time,paused))
    await check_defeats(view)
    view.queue_free()
    await process_frame
    var mirror=Mirror.new()
    mirror.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
    root.add_child(mirror)
    await process_frame
    await RenderingServer.frame_post_draw
    var screen=root.get_texture().get_image()
    var left=screen.get_region(Rect2i(0,0,128,128))
    var right=screen.get_region(Rect2i(128,0,128,128))
    assert(left.get_data()!=right.get_data())
    right.flip_x()
    assert(left.get_data()==right.get_data())
    mirror.queue_free()
    await process_frame
    print("PASS 120 distinct travel poses at 144 Hz, pause and exact mirrored fox")
    quit()
