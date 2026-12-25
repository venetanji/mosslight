extends SceneTree

const Host=preload("res://net/symbiosis_host.gd")
const Client=preload("res://net/client.gd")
const Join=preload("res://net/join.gd")

func fixture():
    var host=Host.new([],4833,false,"movement-test",2,"easy")
    host.snapshot_interval=1
    host.checkpoint()
    host.boundary.launched=true
    host.ids=[1,2]
    host.ready.fill(true)
    for f in host.party.actors[0].active: f.hp=0
    return host

func input(host,tick,data):
    var packet=host.Protocol.encode(host.epoch,tick,data).split(" ")
    assert(host.receive(0,packet))

func jump(gap,release):
    var h=fixture()
    var g=h.party.actors[0]
    var start=g.pos.y
    var height=0.0
    for t in range(1,46):
        if t<4 or t>=4+gap:
            input(h,t,{jump=t<release,actions=[KEY_SPACE] if t==1 else []})
        h.advance()
        height=maxf(height,start-g.pos.y)
    return height

func check_hold():
    var h=fixture()
    input(h,1,{move=Vector2.RIGHT,jump=true,dash=true,attack=true,use=true,actions=[KEY_SPACE]})
    var first=h.next_input(0)
    assert(first.actions==[KEY_SPACE] and first.attack and first.use)
    for i in 3:
        var fallback=h.next_input(0)
        assert(fallback=={move=Vector2.RIGHT,jump=true,dash=true})
        assert(h.ack[0]==1 and h.next_input(1).is_empty())
    assert(h.next_input(0).is_empty())
    input(h,2,{jump=true})
    h.next_input(0)
    h.freeze()
    assert(h.next_input(0).is_empty())

func check_view():
    var h=fixture()
    var view=Join.new()
    root.add_child(view)
    view.set_physics_process(false)
    view.client=Client.new([])
    view.client.running=true
    view.party=h.party
    view.game=h.party.actors[0]
    var g=view.game
    var before=g.pos
    g.pos.x-=6
    var authority=g.pos
    view.reconcile(before)
    assert(g.pos==authority and view.camera_focus().x>authority.x+4)
    var focus=view.camera_focus()
    g.pos.x+=2
    view.sample_frame(1.0)
    assert(view.visual_pos.is_equal_approx(focus+Vector2(2,0)))
    for i in 20: view.reconcile(g.pos)
    assert(view.camera_focus()==g.pos)
    view.reconcile(g.pos+Vector2(6,0))
    view.reconcile(g.pos+Vector2(90,0))
    assert(view.camera_focus()==g.pos)
    view.free()

func _initialize():
    call_deferred("run")

func run():
    check_hold()
    check_view()
    var full=jump(0,24)
    var late=jump(3,24)
    var tap=jump(0,4)
    print("Jump height px: full ",full," three missing frames ",late," released ",tap)
    if full<=tap or not is_equal_approx(full,late):
        quit(1)
        return
    assert(jump(1,5)<full)
    print("PASS LAN held inputs, jump release and local camera correction")
    quit()
