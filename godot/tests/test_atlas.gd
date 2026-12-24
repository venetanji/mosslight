extends SceneTree

const Atlas=preload("res://game/atlas.gd")
const Run=preload("res://game/run.gd")

func walk(g,map,destination):
    var steps=0
    while g.checkpoint!=destination:
        var to=map.next_exit(g)
        assert(to in g.cave.links[g.checkpoint])
        assert(g.exit_state(g.checkpoint,to)!="locked")
        if map.target: assert(to in g.visited)
        g.enter_room(to)
        map.refresh(g)
        steps+=1
        assert(steps<=g.cave.grid.size())

func exercise(g):
    var c=g.cave
    var m=Atlas.new()
    var start=g.checkpoint
    assert(not g.room_clear())
    m.open(g,false)
    assert(m.known.size()==1 and m.edges.is_empty() and m.next_exit(g)==-1)
    m.command(g,KEY_J)
    assert(m.guidance()=="Boss" and m.next_exit(g)==-1)
    # Exercise the graph, not collisions. The composed campaign tests
    # traverse the actual doors and crossings with live movement.
    for foe in c.foes: foe.hp=0
    m.command(g,KEY_ENTER)
    var first=m.here
    m.command(g,KEY_X)
    var adjacent=m.next_exit(g)
    assert(adjacent in c.links[start])
    g.enter_room(adjacent)
    m.open(g,true)
    assert(m.edges.size()==1 and m.edges.keys()[0] in m.ids.doors)
    var second=m.here
    var initial=m.stride
    m.command(g,KEY_Q)
    assert(m.stride>initial)
    m.command(g,KEY_ENTER)
    assert(m.pins==[first,second])
    # A drag pans the viewport without toggling a pin or selecting a room.
    var touch=InputEventScreenTouch.new()
    touch.pressed=true
    touch.position=m.point(second)
    m.pointer(touch)
    var drag=InputEventScreenDrag.new()
    drag.position=m.point(second)+(m.known[second]-m.known[first])*m.stride
    m.pointer(drag)
    touch.pressed=false
    touch.position=drag.position
    m.pointer(touch)
    assert(m.center==m.known[first] and m.cursor==second and m.pins==[first,second])
    touch.position=m.point(first)
    touch.pressed=true
    m.pointer(touch)
    touch.pressed=false
    m.pointer(touch)
    assert(m.cursor==first)
    m.focus(second)
    var delta=m.known[first]-m.known[second]
    m.command(g,Atlas.STEP.find_key(delta))
    assert(m.cursor==first and m.center==m.known[first])
    m.command(g,KEY_X)
    walk(g,m,c.BOSS)
    var visited=g.visited.duplicate()
    var random_state=g.rng.state
    for dest in [start,adjacent]:
        m.open(g,false)
        m.command(g,KEY_E)
        assert(m.target==m.ids.rooms[dest])
        m.command(g,KEY_X)
        walk(g,m,dest)
        assert(m.next_exit(g)==-1)
    assert(g.visited==visited and g.rng.state==random_state)
    m.open(g,false)
    m.command(g,KEY_J)
    m.command(g,KEY_J)
    assert(m.guidance()=="Off" and m.next_exit(g)==-1)
    m.command(g,KEY_J)
    assert(m.next_exit(g)==g.next_exit())
    m.command(g,KEY_ENTER)
    assert(m.pins==[first])
    m.refresh(g,true)
    assert(m.pins.is_empty())

func _initialize():
    var cast=[]
    for id in Run.KINDS: cast.append(preload("res://pack.gd").load_pack("res://game/"+id))
    for seed_number in [4826,5100]:
        for top in [false,true]:
            exercise(Run.new(cast,seed_number,top,true))
            for g in [Run.new(cast,seed_number,top).with_routes(), Run.new(cast,seed_number,top).with_regions(true)]:
                for depth in range(1,Run.LAST_FLOOR+1):
                    g.depth=depth
                    g.load_floor()
                    g.forms=[0]+g.cave.order.slice(0,mini(3,depth-1))
                    exercise(g)
    print("PASS atlas boss guidance, discovered edges, two pin returns, zoom, pan and hints")
    quit()
