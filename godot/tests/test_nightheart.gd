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

func stationary_wand(top):
    var g=view.Run.new(view.cast,4826,top)
    g.depth=g.LAST_FLOOR
    g.level=12
    g.max_hp=12
    g.load_floor()
    g.enter_room(g.Cavern.BOSS)
    g.weapon=g.Abilities.WAND
    var f=g.active[0]
    Combat.awaken(f,false)
    for tick in 900:
        g.step(Vector2.ZERO,true,1.0/60)
        if g.mode=="lost": break
    assert(g.mode=="lost" and f.hp==f.max_hp)

func pressure(top):
    var team=Party.new(view.cast,4826,top)
    var g=team.actors[0]
    var ally=team.actors[1]
    g.depth=g.LAST_FLOOR
    g.load_floor()
    for a in team.actors:
        a.depth=g.depth
        a.groves=g.groves
        a.enter_room(g.Cavern.BOSS)
        a.awake=true
        a.max_hp=12
        a.hp=12
    view.bind_game(g)
    view.opening=0
    var f=g.active[0]
    Combat.awaken(f,false)
    g.monster(f,Combat.UNFURL)
    f.seat=0
    var center=f.pos
    g.pos=center-Vector2(116,0)
    ally.pos=g.pos
    g.start_tell(f)
    assert(f.pattern=="Rush")
    var end=view.fx.rush_end(g,f)
    assert(end.x<g.pos.x and end==f.mark)
    f.clock=f.wind*.8
    await snap("lane"+str(top))
    # Move out of the painted path after the tell. The other player takes
    # exactly one hit, even after the standard short rush would have ended.
    g.pos.y-=60
    ally.pos=end
    g.release(f)
    for i in 60:
        g.monster(f,1.0/60)
        if i==11: await snap("rush"+str(top))
        if f.state!="strike": break
        ally.rival_contact(f,1)
        ally.body_contact(f)
    assert(f.pos==end and g.hp==12 and ally.hp==8)
    g.pos=f.pos
    g.body_contact(f)
    g.body_contact(f)
    assert(g.hp==10 and g.last_hit.begins_with("Nightheart"))
    g.invincible=0
    g.dodge_time=.1
    g.body_contact(f)
    g.dodge_time=0
    f.pattern="Pulse"
    g.expose(f)
    g.body_contact(f)
    assert(g.hp==10)
    g.hit(f,999,0)
    g.body_contact(f)
    assert(g.hp==10)
    for x in [end.x,center.x,336]:
        var mid=Combat.beam_center(x)
        for side in [-1,1]:
            var beam=mid+side*Combat.BEAM_OFFSET
            assert(Combat.in_light(beam,x))
            assert(g.cave.rooms[g.checkpoint].has_point(Vector2(beam,center.y-1)))
    # The second volley aims again, giving the player time to cross the gap.
    f.combo=Combat.guardian_sequence(f,g.depth,g.rng)
    assert(f.combo.slice(-3)==["Volley","Fan","Eclipse"])
    f.combo=f.combo.slice(-3)
    g.pos=center
    g.start_tell(f)
    g.release(f)
    assert(g.bolts.size()==5 and g.bolts[2].power==4)
    var aim=f.aim
    g.pos.y-=60
    g.start_tell(f)
    assert(f.aim!=aim and f.pattern=="Fan")
    g.release(f)
    assert(g.bolts.size()==8)
    g.expose(f)
    g.hit(f,999,0)
    assert(Combat.strike_power(f)==6 and g.bolts.is_empty())
    g.pos=center
    g.start_tell(f)
    assert(f.pattern=="Rush" and f.combo.front()=="Rush")
    g.release(f)
    for i in 60:
        g.monster(f,1.0/60)
        if f.state!="strike": break
    assert(g.hp==4)
    g.start_tell(f)
    assert(f.pattern=="Rush" and f.aim.x<0)
    print("PASS moving Nightheart, charge track, contact, volley and return rush ",top)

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
        expedition(top)
        stationary_wand(top)
        await pressure(top)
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
        assert(f.state=="open" and g.hp==g.max_hp and ally.hp==hp-4)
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
    assert(not duo.views[0].score.dawn.playing)
    duo.queue_free()
    # A stopped Vorbis player is released on the next audio mix.
    await create_timer(.12,true,false,true).timeout
    print("PASS Nightheart shield gates, Eclipse, shared victory and dawn")
    quit()

func expedition(top):
    var party=preload("res://game/symbiosis.gd").new(view.cast,4826,top)
    var pilot=preload("res://tests/nightheart_pilot.gd")
    var g=party.actors[0]
    while g.depth<g.LAST_FLOOR: party.descend()
    for a in party.actors:
        a.enter_room(g.Cavern.BOSS)
        a.gear.append(a.Abilities.BLADE)
        a.weapon=a.Abilities.BLADE
        a.skills.earn(0,a.skills.THIRD)
        a.max_hp=10
        a.rest()
    var f=g.active[0]
    g.Combat.awaken(f,true)
    var jumps=[0,0]
    var broke=false
    for tick in 7200:
        var inputs=[]
        for a in party.actors:
            var frame=pilot.controls(a,f)
            if KEY_SPACE in frame.actions: jumps[a.seat]=tick+30
            frame.jump=tick<jumps[a.seat]
            inputs.append(frame)
        party.step(inputs)
        if f.state=="open" and f.pattern=="Kiln": broke=true
        if g.cleared or party.ended: break
    print("Duo arena ",top," ticks ",party.tick," HP ",f.hp," party ",party.actors.map(func(a):return a.hp))
    assert(broke and g.cleared and not party.ended and f.scaled==2)
    print("PASS two-player Nightheart with movement and weapon inputs ",top)
