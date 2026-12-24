extends "res://game/run.gd"

const Graph=preload("res://tests/route_graph.gd")
const DT=1.0/60
var plan
var room=-1
var problem=""
var checks=0

func enter_room(next):
    var previous=checkpoint
    super.enter_room(next)
    if plan and next==room and depth==1:
        var entry=cave.path[cave.path.find(room)-1]
        pos=cave.doors[room].get(previous,cave.doors[room][entry])
        safe_ground=pos
        bank=pos

func shift_at(index):
    var before=top
    super.shift_at(index)
    if before==top or not plan or depth!=1: return
    # Offset projection assumes a horizontal bank. This room transfers a
    # live encounter to the corresponding graph home instead.
    for f in cave.foes:
        if f.room==room: f.pos=f.home

func install(limit=Graph.ATTEMPTS):
    for i in cave.path.slice(1,-1):
        if i not in [cave.passage,cave.ascent,cave.path[2]]:
            room=i
            break
    if room<0: return false
    var count=cave.foes.filter(func(f): return f.room==room).size()
    var probe=preload("res://game/run.gd").new([],world_seed,false)
    var pair=Cavern.new(world_seed,depth,true)
    var side=probe.cave
    for attempt in range(limit):
        var graph=Graph.new()
        if not graph.generate(world_seed,depth,room,cave.links[room].size(),count,attempt): continue
        # With no side pockets, extra doors can draw from the main route.
        # Enter would always shift here, making the exit unusable.
        if graph.shrines.any(func(id): return id in graph.portals): continue
        graph.carve(side,room)
        graph.carve(pair,room)
        if not validate(probe,side,graph.side,graph): continue
        if not validate(probe,pair,graph.overhead,graph): continue
        plan=graph
        cave=pair if top else side
        other_cave=side if top else pair
        enter_room(room)
        return true
    # No changes were made to the original floor.
    return false

func validate(probe,c,points,graph):
    probe.cave=c
    probe.top=c.top
    probe.enter_room(room)
    probe.active=[]
    for i in points.size():
        for j in graph.edges[i]:
            checks+=1
            if not replay(probe,points[i],points[j]):
                problem=str([world_seed,room,graph.attempt,c.top,i,j,points[i],points[j],probe.pos])
                return false
    # Chain the principal trip without resetting position or velocity.
    probe.pos=points[graph.route.front()]
    probe.speed=Vector2.ZERO
    for direction in [1,-1]:
        for step in range(1,graph.route.size()):
            var target=graph.route[step if direction==1 else -1-step]
            if not travel(probe,points[target]):
                problem=str([world_seed,room,"chain",c.top,step,target,probe.pos])
                return false
    if not c.top:
        var low=points.map(func(p): return p.y).max()
        for p in points:
            if p.y==low and not replay(probe,Vector2(p.x,Cavern.FLOOR_Y),p):
                problem=str([world_seed,room,"recovery",p])
                return false
    return true

# Use the shipped motion, collision and landing routines. No upgrades,
# extra jumps, dash invulnerability or teleports during an edge.
func replay(probe,a,b):
    probe.pos=a
    probe.speed=Vector2.ZERO
    probe.ground=true
    probe.jumped=0
    probe.jump_time=-1
    return travel(probe,b)

func travel(probe,b):
    var a=probe.pos
    if not probe.top: probe.action(KEY_SPACE)
    for tick in range(100):
        var d=b-probe.pos
        if probe.top:
            if d.length()<3: return true
            probe.step(d.normalized(),false,DT,false,true)
        else:
            var sprint=absf(d.x)>3
            probe.step(Vector2(signf(d.x) if sprint else 0,0),false,DT,tick<(5 if b.y>a.y else 30),sprint)
            if probe.ground: return probe.pos.y==b.y and absf(probe.pos.x-b.x)<6
    return false
