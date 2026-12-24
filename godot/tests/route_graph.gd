extends RefCounted

# A lattice step maps to one reversible jump and one overhead corridor.
# Grow a connected graph before choosing dimensions, portals or tiles.
const Cavern=preload("res://game/cavern.gd")
const DIRECTIONS=[Vector2i.RIGHT,Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN]
const ATTEMPTS=8
var nodes=[]
var edges=[]
var route=[]
var side=[]
var overhead=[]
var widths=[]
var portals=[]
var shrines=[]
var residents=[]
var reward
var fruit
var attempt
var rng=RandomNumberGenerator.new()

func pick(items):
    return items[rng.randi_range(0,items.size()-1)]

func neighbors(p):
    var adjacent=[]
    for d in DIRECTIONS:
        var i=nodes.find(p+d)
        if i>=0: adjacent.append(i)
    return adjacent

func grow():
    nodes=[Vector2i.ZERO]
    var count=rng.randi_range(14,26)
    var branch=rng.randf_range(.04,.44)
    var heading=pick(DIRECTIONS)
    var bias=rng.randf_range(.0,.45)
    for i in range(1,count):
        var start=pick(nodes) if rng.randf()<branch else nodes.back()
        var choices=[]
        for d in DIRECTIONS:
            var p=start+d
            if p in nodes: continue
            # Bound texture and camera extents in both projections.
            if absi(p.x)>8 or absi(p.y)>8 or absi(p.x-p.y)>10: continue
            choices.append(p)
        if choices.is_empty(): continue
        var next=pick(choices)
        if start+heading in choices and rng.randf()<bias: next=start+heading
        heading=next-start
        nodes.append(next)
    if nodes.size()<13: return false
    edges=[]
    for p in nodes: edges.append(neighbors(p))
    # Every neighboring pair connects, including later loop closures.
    var first=farthest(0).back()
    route=farthest(first)
    if route.size()<8: return false
    if rng.randi_range(0,1): route.reverse()
    return true

func farthest(start):
    var queue=[start]
    var via={start:-1}
    for i in queue:
        for j in edges[i]:
            if j in via: continue
            via[j]=i
            queue.append(j)
    var chain=[]
    var cursor=queue.back()
    while cursor!=-1:
        chain.push_front(cursor)
        cursor=via[cursor]
    return chain

func generate(number,depth,room,links,foes,retry):
    attempt=retry
    rng.seed=number*170141+depth*7193+room*373+retry
    if not grow(): return false
    # Reserve distinct nodes for doors, crystals, fruit and encounters.
    portals=[route.front(),route.back()]
    var free=range(nodes.size())
    for i in portals: free.erase(i)
    var pockets=free.filter(func(i): return i not in route)
    while portals.size()<links:
        var id=pick(pockets if pockets else free)
        portals.append(id)
        pockets.erase(id)
        free.erase(id)
    shrines=[route[2],route[-3]]
    for i in shrines: free.erase(i)
    if free.size()<foes+2: return false
    var cache=route[route.size()/2]
    free.erase(cache)
    if free.size()<foes+2: return false
    reward=pick(free)
    free.erase(reward)
    fruit=pick(free)
    free.erase(fruit)
    residents=[]
    for i in foes:
        var id=pick(free)
        residents.append(id)
        free.erase(id)
    embed()
    return true

# Rotating the lattice makes each axis a different diagonal jump. Rows
# sharing a column are at least 96 px apart, above a base jump's apex.
func embed():
    var columns=nodes.map(func(p): return p.x-p.y)
    var levels=nodes.map(func(p): return p.x+p.y)
    var x=[128]
    var height=[48]
    for i in range(columns.max()-columns.min()): x.append(x.back()+16*rng.randi_range(6,9))
    for i in range(levels.max()-levels.min()): height.append(height.back()+16*rng.randi_range(3,4))
    var pitch=Vector2(rng.randi_range(10,14),rng.randi_range(10,14))*16
    for i in nodes.size():
        side.append(Vector2(x[columns[i]-columns.min()],Cavern.FLOOR_Y-height[levels[i]-levels.min()]))
        widths.append(96 if i==reward else rng.randi_range(4,7)*16)
        overhead.append(Vector2(nodes[i])*pitch+Vector2(rng.randi_range(-1,1),rng.randi_range(-1,1))*16)

func carve_side(c,r):
    var width=int(side.map(func(p): return p.x).max())+128
    var ceiling=side.map(func(p): return p.y).min()-160
    c.rooms[r]=Rect2(0,ceiling,width,Cavern.FLOOR_Y-ceiling)
    c.floors[r]=[]
    c.floors[r].resize(width/16)
    c.floors[r].fill(0)
    c.ladders[r]=[]
    c.terraces[r]=[]
    # A missed jump returns to a combat floor. Cut headroom only where
    # an edge needs it, with an uninterrupted drop to the recovery floor.
    var roof=[]
    roof.resize(width/16)
    roof.fill(40)
    for i in nodes.size():
        var p=side[i]
        c.ladders[r].append(Rect2(p.x-widths[i]/2,p.y,widths[i],25))
        for j in edges[i]:
            if j<i: continue
            var q=side[j]
            for col in range(int(minf(p.x,q.x))/16-4,int(maxf(p.x,q.x))/16+4):
                roof[col]=minf(roof[col],minf(p.y,q.y)-112)
    for col in roof.size():
        c.dig(r,col*16,roof[col]-rng.randi_range(0,2)*16,(col+1)*16,Cavern.FLOOR_Y)
    c.ridges[r]={ledges=[],spans=[],teeth=Rect2(),hazards=[],
        perch=side[route[route.size()/2]],roost=c.ladders[r][reward]}

func carve_top(c,r):
    var bounds=Rect2(overhead[0],Vector2.ZERO)
    for p in overhead: bounds=bounds.expand(p)
    c.rooms[r]=bounds.grow(96)
    # No hub or bank is required. Keep a single reference point for the
    # old scenery API. All walking and collision use the excavated cells.
    c.banks[r]=[overhead[portals[0]]]
    c.approaches[r]={}
    c.shrine_paths.erase(r)
    c.pools[r]=[]
    for i in nodes.size():
        c.hollow(r,overhead[i],rng.randf_range(3,4),rng)
        for j in edges[i]:
            if j>i: c.channel(r,overhead[i],overhead[j],rng.randf_range(1.7,2.7),rng)

func carve(c,r):
    c.cells[r]={}
    c.props[r]=[]
    c.traps.erase(r)
    if c.top: carve_top(c,r)
    else: carve_side(c,r)
    var points=overhead if c.top else side
    c.shrines[r]=[points[shrines[0]],points[shrines[1]]]
    c.food[r]=points[fruit]-Vector2(0,10)
    c.food_sites[r]=c.food[r]
    # The first two portals are the actual predecessor and successor.
    var links=c.links[r].duplicate()
    var index=c.path.find(r)
    var order=[c.path[index-1],c.path[index+1]]
    for to in links:
        if to not in order: order.append(to)
    for i in order.size(): c.doors[r][order[i]]=points[portals[i]]
    for f in c.foes:
        if f.room!=r: continue
        var p=points[residents[f.slot]]
        # Ground hunters stay on the recovery floor. Keep the three slots
        # separated even where two graph nodes stack above the same column.
        var x=c.rooms[r].size.x*(f.slot+1.0)/(f.count+1.0)
        f.home=p if c.top else Vector2(x,Cavern.FLOOR_Y)
        f.pos=f.home

func signature():
    var result=""
    for i in range(1,route.size()):
        var d=side[route[i]]-side[route[i-1]]
        result+=("R" if d.x>0 else "L")+("U" if d.y<0 else "D")
    return result

func cycles():
    var total=0
    for adj in edges: total+=adj.size()
    return total/2-nodes.size()+1
