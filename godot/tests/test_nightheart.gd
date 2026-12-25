extends SceneTree

const Party=preload("res://game/party.gd")
const Combat=preload("res://game/combat.gd")
var view
var render=false

func _initialize(): call_deferred("run")

func snap(id):
    if not render: return
    view.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    var path=ProjectSettings.globalize_path("res://../work/final-"+id+".png")
    assert(root.get_texture().get_image().save_png(path)==OK)

func run():
    render="--frames" in OS.get_cmdline_user_args()
    view=load("res://game/mosslight.tscn").instantiate()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.set_physics_process(false)
    view.set_process(false)
    view.score.muted=true
    await physics_frame
    for top in [false,true]:
        var party=Party.new(view.cast,4826,top)
        var g=party.actors[0]
        var ally=party.actors[1]
        g.depth=g.LAST_FLOOR
        g.load_floor()
        ally.groves=g.groves
        for a in party.actors:
            a.depth=g.depth
            a.forms=[0,1,2,3]
            a.enter_room(g.Cavern.BOSS)
            a.awake=true
        view.bind_game(g)
        view.opening=0
        var f=g.active[0]
        for i in f.stages:
            g.expose(f)
            g.hit(f,999,0)
        assert(f.state=="awakening" and not g.cleared and not ally.cleared)
        g.hit(f,999,0)
        assert(f.hp==f.max_hp and not g.targetable(f))
        g.monster(f,1.85)
        await snap("reveal"+str(top))
        g.monster(f,1)
        g.expose(f)
        g.hit(f,999,0)
        assert(Combat.phase(f)==2)
        f.combo=["Eclipse"]
        g.start_tell(f)
        f.clock=1.55
        var x=f.pos.x
        assert(Combat.in_light(x-112,x) and Combat.in_light(x+44,x))
        assert(not Combat.in_light(x+113,x) and not Combat.in_light(x-43,x))
        g.pos.x=x-78
        ally.pos.x=x+119
        ally.invincible=0
        var hp=ally.hp
        await snap("eclipse"+str(top))
        g.release(f,party.actors)
        assert(f.state=="open" and g.hp==g.max_hp and ally.hp==hp-2)
        g.hit(f,999,0)
        assert(Combat.phase(f)==3)
        f.combo=["Kiln"]
        g.start_tell(f)
        g.hit(f,999,0)
        assert(f.state=="windup")
        g.hit(f,999,0)
        assert(f.state=="open")
        g.hit(f,999,0)
        assert(g.finale and ally.finale and g.deaths.back().heart and ally.deaths.back().heart)
        for tick in 70: party.step([{},{}])
        assert(party.ended and g.mode=="won" and ally.mode=="won")
        view.ending.tick(view,.2)
        assert(view.ending.skip() and view.ending.time<1)
        for t in [1.8,5.7,9.3,14.0]:
            view.ending.time=t
            if not top: await snap("dawn"+str(int(t)))
        assert(not view.ending.skip())
    view.queue_free()
    await process_frame
    var duo=load("res://game/local_party.tscn").instantiate()
    root.add_child(duo)
    duo.set_physics_process(false)
    for i in 2:
        duo.party.actors[i].mode="won"
        duo.views[i]._process(.6)
    duo.party.ended=true
    duo.confirm_win()
    for screen in duo.views: assert(screen.ending.time>=screen.ending.DAWN)
    if render:
        await process_frame
        await RenderingServer.frame_post_draw
        var path=ProjectSettings.globalize_path("res://../work/final-split.png")
        assert(root.get_texture().get_image().save_png(path)==OK)
    duo.confirm_win()
    assert(not duo.party.ended and duo.views[0].ending.time==0)
    print("PASS Nightheart shield gates, Eclipse, shared victory and dawn")
    quit()
