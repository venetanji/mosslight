extends SceneTree

const Host=preload("res://net/symbiosis_host.gd")
const Client=preload("res://net/client.gd")
const Join=preload("res://net/join.gd")

func fixture(clear=true):
    var host=Host.new([],4833,false,"movement-test",2,"easy")
    host.snapshot_interval=1
    host.checkpoint()
    host.boundary.launched=true
    host.ids=[1,2]
    host.ready.fill(true)
    if clear:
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

class TestClient extends Client:
    var sent=[]
    func send(message):
        sent.append(message)
        return true

func check_long_pause():
    var h=fixture()
    var c=TestClient.new([])
    c.party=h.party
    c.symbiosis=true
    c.seat=0
    c.running=true
    c.epoch=h.epoch
    h.party.step([{actions=[KEY_P]},{actions=[KEY_P]}])
    assert(h.party.paused)
    for i in 180: c.submit({jump=true})
    assert(c.waiting.is_empty() and c.sent.is_empty())
    c.submit({actions=[KEY_P]})
    assert(c.sent.size()==1 and h.receive(0,c.sent.front().split(" ")))
    h.advance()
    assert(not h.party.paused)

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

func check_arena():
    var h=fixture(false)
    var client=Client.new([])
    client.seat=0
    client.party=fixture(false).party
    for team in [h.party,client.party]:
        for a in team.actors: a.enter_room(a.Cavern.BOSS)
        team.actors[0].active[0].cool=10
    var g=h.party.actors[0]
    var local=client.party.actors[0]
    var kicked=false
    for tick in range(1,56):
        var kick=g.wall==-1 and g.speed.y>=0
        var frame={move=Vector2.RIGHT if kicked or kick else Vector2.LEFT,
            dash=false,jump=true,actions=[KEY_SPACE] if tick==1 or kick else []}
        input(h,tick,frame)
        client.predict(frame)
        h.advance()
        assert(local.pos.is_equal_approx(g.pos) and local.wall==g.wall)
        if kick:
            assert(g.kick>0 and g.speed.x>0 and g.speed.y<0)
            kicked=true
        if tick%3==0:
            var snapshot=bytes_to_var(var_to_bytes(h.Protocol.snapshot(h.party)))
            assert(h.Protocol.restore(client.party,snapshot))
            assert(local.last_wall==g.last_wall and is_equal_approx(local.wall_grace,g.wall_grace))
    assert(kicked and g.pos.x>40)
    print("PASS predicted and authoritative arena kick across snapshots")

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

func check_downed():
    var h=fixture(false)
    var p=h.party
    var ally=p.actors[0]
    var helper=p.actors[1]
    helper.invincible=10
    ally.hp=0
    h.advance()
    assert(ally.mode=="down")
    var point=ally.pos
    var clock=ally.elapsed
    var replica=fixture(false).party
    var samples=preload("res://net/replica_motion.gd").new()
    for t in range(1,31):
        input(h,t,{move=Vector2.RIGHT,actions=[KEY_ENTER] if t==1 else []})
        h.advance()
        var state=bytes_to_var(var_to_bytes(h.Protocol.snapshot(p)))
        assert(h.Protocol.restore(replica,state))
        samples.update(replica.actors[0],p.tick,h.epoch,false)
    print("Downed client animation after 30 ticks: ",samples.time_at(1.0)-clock)
    assert(is_equal_approx(samples.time_at(1.0)-clock,.5))
    assert(ally.pos==point and not ally.hp and replica.calling(0))
    p.step([{}, {actions=[KEY_P]}])
    clock=ally.elapsed
    p.step([{},{}])
    assert(p.paused and ally.elapsed==clock)
    p.step([{}, {actions=[KEY_P]}])
    helper.pos=point
    for t in range(1,121):
        if t<42 or t>44: input_for_helper(h,t,true)
        h.advance()
        if t==60: assert(p.rescue[1]==60 and p.helping[1]==0)
    assert(ally.mode=="play" and ally.hp==2 and not p.calling(0))
    assert(not h.next_input(1).get("use",false))
    print("PASS downed view, help call, pause and two-second rescue across a packet gap")

func input_for_helper(host,tick,use):
    var packet=host.Protocol.encode(host.epoch,tick,{use=use}).split(" ")
    assert(host.receive(1,packet))

func _initialize():
    call_deferred("run")

func run():
    check_downed()
    check_hold()
    check_long_pause()
    check_arena()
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
