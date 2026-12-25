extends SceneTree

const Party=preload("res://game/symbiosis.gd")
const USE={actions=[KEY_ENTER]}
const IDLE=[{},{}]

func wing():
    var p=Party.new([],4833,false)
    var g=p.actors[1]
    var c=g.cave
    var w=c.west
    var r=w.fork
    var to=w.shortcut.front()
    var start=c.routes[r].wing_launch
    var high=c.doors[r][to]
    assert(high.y<=start.y-112)
    for a in p.actors:
        a.enter_room(r)
        a.pos=start
        for f in a.active: f.hp=0
    p.step([USE,USE])
    assert(not p.gates and not p.transitions)
    g.forms=[0,1]
    g.action(KEY_E)
    p.actors[0].skills.echo=1
    for t in 110:
        var dx=high.x-g.pos.x
        var jump={move=Vector2(signf(dx) if absf(dx)>3 else 0,0),jump=true}
        if t in [0,26]: jump.actions=[KEY_SPACE]
        p.step([jump,jump])
        if t==26: assert(g.jumped==2)
        if g.ground: break
    assert(g.ground and g.near_door()==to and not p.gates)
    assert(p.actors[0].near_door()==to)
    p.step([USE,{}])
    assert(not p.gates and not p.transitions)
    p.actors[0].skills.reset()
    var before=g.bag[1]
    p.step([{},USE])
    assert(p.gates=={Party.WEST:1} and p.revision==1 and not p.transitions)
    assert(c.doors[r][to]==start and g.bag[1]==before+1)
    for t in 120:
        var a=p.actors[0]
        var dx=start.x-a.pos.x
        var drop={move=Vector2(signf(dx) if absf(dx)>3 else 0,1)}
        if a.ground and a.pos.y<start.y: drop.actions=[KEY_SPACE]
        p.step([drop,{}])
        if a.ground and a.pos.y==start.y: break
    p.step([USE,{actions=[KEY_E]}])
    assert(g.form==0 and not p.transitions)
    # Leave the pad, cancelling the first vote. Descend through the new
    # one-way steps with down + jump, steering back to the take-off shelf.
    for t in 120:
        var dx=start.x-g.pos.x
        var drop={move=Vector2(signf(dx) if absf(dx)>3 else 0,1)}
        if g.ground and g.pos.y<start.y: drop.actions=[KEY_SPACE]
        var leaving={jump=true,actions=[KEY_SPACE] if t==0 else []}
        if t>0 and p.actors[0].ground and p.actors[0].pos.y<start.y: leaving={move=Vector2.DOWN,actions=[KEY_SPACE]}
        p.step([leaving,drop])
        if t>80 and g.ground and g.pos.y==start.y: break
    assert(p.ready==[-1,-1] and p.destination(g)==to and p.destination(p.actors[0])==to)
    p.step([{},USE])
    assert(not p.transitions)
    p.step([USE,{}])
    p.step([USE,USE])
    assert(p.transitions==1 and g.checkpoint==to and g.bag[1]==before+1)
    print("PASS Wing switch, shared step and lower pad")

func _initialize():
    wing()
    simulation()
    quit()

func simulation():
    for count in range(1,5):
        var p=Party.new([],4826,false,count)
        if count>1: p.present[0]=false
        var g=p.actors.back()
        var frames=[]
        var start=g.pos
        for i in count: frames.append(Party.Run.Frame.new(Vector2.RIGHT))
        g.awake=true
        g.trial=g.Cavern.RUSH
        p.simulate(frames)
        assert(is_equal_approx(g.trial_time,p.DT) and g.pos.x>start.x)
        if count>1: assert(p.actors[0].pos==start)
        for f in g.active:
            assert(f.seat in p.seats())
            f.hp=1
            g.hit(f,100,0)
        for i in count:
            assert((p.actors[i].xp>0 or p.actors[i].level>1)==p.present[i])
    print("PASS one clock, stable targets and shared credit")
