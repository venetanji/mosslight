extends SceneTree

# Exercise the real join renderer on both sides of a death. Compare pixels,
# since a live socket and advancing host tick can still show a frozen room.
const Wire=preload("res://net/symbiosis_wire.gd")

class Observer extends "res://net/join.gd":
    func render_fraction(): return 1.0

func _initialize(): call_deferred("run")

func capture(view):
    view.queue_redraw()
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func sync(view,server):
    assert(Wire.restore(view.party,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
    view.samples.update(view.game,server.tick,0,false)

func run():
    root.size=Vector2i(640,360)
    var view=Observer.new()
    root.add_child(view)
    view.set_physics_process(false)
    view.lobby.hide()
    await process_frame
    for top in [false,true]:
        var server=Wire.Party.new(view.cast,4833,top,2)
        view.party=Wire.Party.new(view.cast,4833,top,2)
        var body=server.actors[0]
        var helper=server.actors[1]
        body.hp=0
        helper.invincible=20
        server.step([{},{}])
        assert(body.mode=="down")
        view.seat=0
        view.bind_game(view.party.actors[0])
        view.cam=view.target_camera().round()
        # Hold the bat still so positional changes cannot fake wingbeats.
        var bat=body.active.front()
        bat.native=-1
        bat.sprite=1
        bat.skin=3
        bat.state="idle"
        bat.scale=1.0
        body.active=[bat]
        var wingbeats={}
        var plane="overhead" if top else "platform"
        for i in 12:
            server.step([{actions=[KEY_ENTER]} if i==0 else {},{}])
            bat.pos=view.cam+Vector2(425,185)
            body.pos=view.cam+Vector2(320,240)
            sync(view,server)
            var image=await capture(view)
            var wings=image.get_region(Rect2i(401,148,48,35))
            wingbeats[hash(wings.get_data())]=true
            if i==4 and OS.has_environment("RESCUE_OUT"): image.save_png(OS.get_environment("RESCUE_OUT")+"/"+plane+"-fallen.png")
        assert(wingbeats.size()>=6,str(wingbeats.size()))
        assert(view.party.calling(0))
        view.seat=1
        view.bind_game(view.party.actors[1])
        view.cam=view.target_camera().round()
        for pos in [Vector2(250,212),Vector2(11,321),Vector2(850,204)]:
            body.pos=view.cam+pos
            sync(view,server)
            var shown=await capture(view)
            if OS.has_environment("RESCUE_OUT"): shown.save_png(OS.get_environment("RESCUE_OUT")+"/"+plane+"-rescue-%d.png"%int(pos.x))
            view.party.present[0]=false
            var hidden=await capture(view)
            var beacon=(pos-Vector2(0,36)).clamp(Vector2(34,32),Vector2(606,342))
            var signal_rect=Rect2i(Vector2i(beacon)-Vector2i(17,10),Vector2i(34,18))
            assert(shown.get_region(signal_rect).get_data()!=hidden.get_region(signal_rect).get_data())
            if pos.x>640:
                var edge=Rect2i(626,159,14,18)
                assert(shown.get_region(edge).get_data()!=hidden.get_region(edge).get_data())
            if pos.x<640:
                var feet=Rect2i(Vector2i(pos)-Vector2i(9,9),Vector2i(18,9))
                assert(shown.get_region(feet).get_data()!=hidden.get_region(feet).get_data())
        body.pos=helper.pos
        for i in 60: server.step([{}, {use=true}])
        sync(view,server)
        assert(view.rescue_ticks(0)==60)
        var progress=await capture(view)
        if OS.has_environment("RESCUE_OUT"): progress.save_png(OS.get_environment("RESCUE_OUT")+"/"+plane+"-aiding.png")
        for i in 60: server.step([{}, {use=true}])
        sync(view,server)
        assert(view.party.actors[0].hp==2 and not view.party.calling(0))
        print("PASS rescue body, edge beacon, revival and ",wingbeats.size()," bat poses / overhead ",top)
    view.queue_free()
    await process_frame
    quit()
