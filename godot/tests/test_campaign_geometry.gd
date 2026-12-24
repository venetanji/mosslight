extends SceneTree

const Run=preload("res://game/run.gd")
const DT=1.0/60
var checks=0
var rooms=0
var original={}
var current={}
var fallbacks=0

func edge(g,a,b):
    g.pos=a
    g.safe_ground=a
    g.speed=Vector2.ZERO
    g.ground=true
    g.jumped=0
    g.jump_time=-1
    g.hop=0
    g.buffer=0
    var hp=g.hp
    if not g.top: g.action(KEY_SPACE)
    for tick in range(110):
        var d=b-g.pos
        if g.top:
            if d.length()<3:
                if g.ground: return true
                g.step(Vector2.ZERO,false,DT)
                continue
            if g.ground:
                for pool in g.cave.pools[g.checkpoint]:
                    if pool.rect.grow(34).has_point(g.pos):
                        g.action(KEY_SPACE)
                        break
            g.step(d.normalized(),false,DT,false,true)
        else:
            var sprint=absf(d.x)>3
            g.step(Vector2(signf(d.x) if sprint else 0,0),false,DT,tick<(5 if b.y>a.y else 30),sprint)
            if g.ground: return g.pos.y==b.y and absf(g.pos.x-b.x)<6
        if g.hp<hp or g.recovery_time>0: return false
    return false

func wing(g,r):
    var graph=g.cave.routes[r]
    var high=graph.wing_launch
    var roost=g.cave.ridges[r].roost
    g.form=1
    g.pos=high
    g.speed=Vector2.ZERO
    g.ground=true
    g.action(KEY_SPACE)
    for tick in range(110):
        if tick==26: g.action(KEY_SPACE)
        var dx=roost.get_center().x-g.pos.x
        g.step(Vector2(signf(dx) if absf(dx)>3 else 0,0),false,DT,true)
        if g.ground: break
    g.form=0
    return r in g.wing_loot and g.pos.y==roost.position.y

func movement(g,r):
    g.enter_room(r)
    var c=g.cave
    var graph=c.routes[r]
    var points=graph.overhead if g.top else graph.side
    for f in g.active:
        assert(c.walkable(r,f.home) if g.top else c.clear_body(r,f.home))
    g.active=[]
    for i in points.size():
        for j in graph.edges[i]:
            checks+=1
            if not edge(g,points[i],points[j]):
                print("FAIL ",[g.world_seed,g.depth,r,g.top,i,j,points[i],points[j],g.pos,g.recovery_time,g.hop])
                quit(1)
                return false
        if not g.top and points[i].y==c.FLOOR_Y-48:
            assert(edge(g,Vector2(points[i].x,c.FLOOR_Y),points[i]))
    if not g.top and not wing(g,r):
        print("FAIL wing ",[g.world_seed,g.depth,r,g.pos])
        quit(1)
        return false
    return true

func signatures(c):
    var result={}
    for r in c.floors:
        var steps=c.ladders[r]
        var key=""
        for i in range(1,steps.size()):
            var d=steps[i].get_center()-steps[i-1].get_center()
            key+=("R" if d.x>0 else "L")+("U" if d.y<0 else "D" if d.y>0 else "F")
        result[r]=key
    return result

func four_way():
    # Seed 4097, floor four used to lose a branch exit to a crystal.
    for top in [false,true]:
        var g=Run.new([],4097,top)
        g.depth=4
        g.composed=true
        g.load_floor()
        assert(1 in g.cave.routes and g.cave.links[1].size()==4)
        for to in g.cave.links[1]:
            g.enter_room(1)
            for foe in g.active: foe.hp=0
            g.pos=g.door_position(to)
            g.door_cooldown=0
            g.form=maxi(0,g.required_form(to))
            g.action(KEY_ENTER)
            assert(g.checkpoint==to and g.top==top)

func _initialize():
    four_way()
    var args=OS.get_cmdline_user_args()
    var start=int(args[0]) if args.size() else 0
    var count=int(args[1]) if args.size()>1 else 1
    for index in range(start,start+count):
        var number=1000+posmod(3826+7919*index,9000)
        var side=Run.new([],number,false)
        var top=Run.new([],number,true)
        for depth in range(1,6):
            if depth>1:
                for g in [side,top]:
                    g.depth=depth
                    g.load_floor()
            var a=side.cave
            var b=top.cave
            var old=signatures(a)
            var hazards=b.pools.map(func(pools): return pools.map(func(p): return p.kind))
            var special=[0,a.BOSS,a.passage,a.ascent]
            if a.path[2] not in special: special.append(a.path[2])
            var terrain=special.map(func(r): return [a.cells[r],b.cells[r]]).duplicate(true)
            a.compose_routes(number)
            b.compose_routes(number)
            assert(terrain==special.map(func(r): return [a.cells[r],b.cells[r]]))
            assert(a.routes.keys()==b.routes.keys() and a.path==b.path and a.locks==b.locks)
            assert(hazards==b.pools.map(func(pools): return pools.map(func(p): return p.kind)))
            fallbacks+=a.grid.size()-special.size()-a.routes.size()
            for r in a.routes:
                var plan=a.routes[r]
                var paired=b.routes[r]
                assert(plan.route==paired.route and plan.edges==paired.edges)
                assert(plan.shrines==paired.shrines and plan.portals==paired.portals)
                for i in 2:
                    assert(a.shrines[r][i]==plan.side[plan.shrines[i]])
                    assert(b.shrines[r][i]==plan.overhead[plan.shrines[i]])
                for dest in a.links[r]:
                    var id=plan.side.find(a.doors[r][dest])
                    assert(id not in plan.shrines)
                    assert(id>=0 and id==paired.overhead.find(b.doors[r][dest]))
                if not movement(side,r) or not movement(top,r): return
                var key=plan.signature()
                original[old[r]]=original.get(old[r],0)+1
                current[key]=current.get(key,0)+1
                rooms+=1
                print("PAIR ",number," ",depth," ",r," ",old[r]," ",key," ",plan.cycles()," ",plan.attempt)
    print("PASS campaign geometry ",rooms," rooms ",checks," directed edges ",fallbacks,
        " fallbacks, unique ",original.size()," -> ",current.size())
    quit()
