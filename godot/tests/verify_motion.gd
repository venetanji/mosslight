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

func run():
    var view=load("res://game/mosslight.tscn").instantiate()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.score.muted=true
    view.pad.select(-1)
    root.size=Vector2i(640,360)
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
