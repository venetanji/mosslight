extends RefCounted

# Both projections use the same tree. Coordinates within each room are local.
const BOSS=8
const FLOOR_Y=184
# A spur past the east exit keeps the optional spike run off every main path.
const SPIKE_X=560
const SPIKE_TIP=FLOOR_Y-18
var spike_end:int
const CENTER=Vector2(200,128)
const DIRECTIONS=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
var order=[]
var boss_kind:int
var vault:int
var locks={} # Destination room -> form needed on first entry.
var traps={}
var grid=[]
var links=[]
var path=[]
var doors=[]
var ladders=[]
var rooms=[]
var cells=[]
var props=[]
var food=[]
var foes=[]
var gate:Vector2
var top:bool
var rng=RandomNumberGenerator.new()

func roll(lo,hi):
    return rng.randi_range(lo,hi)

func _init(world_seed,depth,overhead):
    top=overhead
    spike_end=SPIKE_X+160+48*(depth-1)
    rng.seed=world_seed+depth*113
    maze()
    plan_progression(world_seed,depth)
    # Guarantee every recipe along the shortest route, even without detours.
    var families=[1,2,3]
    for i in range(2):
        var j=roll(i,2)
        var tmp=families[i]
        families[i]=families[j]
        families[j]=tmp
    for room in range(BOSS):
        var step=path.find(room)
        add_foe(room,families[step] if step in [0,1,2] else roll(1,3),depth)
        if step>=3 and (depth==3 or (depth==2 and step%2==1)):
            add_foe(room,foes.back().kind%3+1,depth,true)
    add_foe(BOSS,boss_kind,depth)
    for i in range(9):
        props.append([])
        doors.append({})
        ladders.append([])
        cells.append({})
        if top: make_map(i)
        else: make_ledge(i)
    gate=Vector2(336,128 if top else FLOOR_Y)
    doors[BOSS][links[BOSS][0]]=Vector2(48,gate.y)

func plan_progression(world_seed,depth):
    # Separate streams keep the order independent of room geometry and view.
    var plan=RandomNumberGenerator.new()
    plan.seed=world_seed
    var bag=[1,2,3]
    for j in range(3):
        order.append(bag.pop_at(plan.randi_range(0,bag.size()-1)))
    boss_kind=order[depth-1]
    plan.seed=world_seed+depth*529
    var leaves=[]
    for i in range(1,BOSS):
        if i not in path and links[i].size()==1: leaves.append(i)
    vault=leaves[plan.randi_range(0,leaves.size()-1)]
    locks[vault]=boss_kind
    # Only earlier floors can gate the main route. Place one seal per
    # earned form, never on the arena or the starting room.
    var candidates=path.slice(1,path.size()-1)
    for j in range(depth-1):
        var dest=candidates.pop_at(plan.randi_range(0,candidates.size()-1))
        locks[dest]=order[j]
    for i in range(1,BOSS):
        if i!=vault and i not in path and plan.randi_range(0,1):
            locks[i]=order[plan.randi_range(0,depth-1)]
        if i==path[2] or i==vault or plan.randi_range(0,2)==0:
            var x=plan.randi_range(348,378)
            var phase=plan.randf_range(0,TAU)
            traps[i]={x=x,phase=phase,speed=1.65+depth*.23}

func thorn(room,clock):
    var trap=traps[room]
    var t=clock*trap.speed+trap.phase
    if top: return Vector2(trap.x-26,128+sin(t)*72)
    return Vector2(trap.x,123+sin(t)*47)


func maze():
    # Grow a random tree from the west. Keep layouts with a junction and a
    # substantial boss route that goes both north and south.
    while true:
        grid=[Vector2i(0,1)]
        var parent=[-1]
        var distance=[0]
        var far=0
        while grid.size()<9:
            var edges=[]
            for i in range(grid.size()):
                for d in DIRECTIONS:
                    var to=grid[i]+d
                    if to.x in range(3) and to.y in range(3) and to not in grid:
                        edges.append([i,to])
            var edge=edges[roll(0,edges.size()-1)]
            parent.append(edge[0])
            grid.append(edge[1])
            distance.append(distance[edge[0]]+1)
            if distance.back()>distance[far]: far=grid.size()-1
        if distance[far]<5: continue
        links=[]
        for i in range(9): links.append([])
        # Relabel the farthest leaf as the arena in both views.
        var original=grid[BOSS]
        grid[BOSS]=grid[far]
        grid[far]=original
        var branching=false
        for i in range(1,9):
            var a=far if i==BOSS else BOSS if i==far else i
            var b=far if parent[i]==BOSS else parent[i]
            links[a].append(b)
            links[b].append(a)
            if links[b].size()>=3: branching=true
        if not branching: continue
        path=[BOSS]
        var node=far
        var north=false
        var south=false
        while node:
            node=parent[node]
            var dy=grid[path[0]].y-grid[node].y
            north=north or dy<0
            south=south or dy>0
            path.push_front(node)
        if north and south: return

func add_foe(room,kind,depth,extra=false):
    var boss=room==BOSS
    var size_index=roll(0,2)
    var hp=([0,22,32,42][depth] if boss else 3+depth+size_index)
    var home=Vector2(268 if boss else 300 if extra else 214,128 if top else FLOOR_Y)
    if top and not boss: home.y+=26 if extra else -12
    foes.append({kind=kind,skin=(depth-1 if boss else roll(0,2)),
        room=room,scale=1.8 if boss else [.8,1.0,1.2][size_index],
        boss=boss,hp=hp,max_hp=hp,home=home,pos=home,flash=0.0,recoil=Vector2.ZERO,
        clock=0.0,cool=.42 if extra else .0,state="idle",aim=Vector2.LEFT,
        phase=0.0,pattern="",combo=[],wind=0.0,stun=0.0,turn=0,
        feedback="",feedback_time=0.0,contacts=[]})

func spawn(room):
    return Vector2(76 if room==BOSS else 64,128 if top else FLOOR_Y)

func make_ledge(i):
    var width=400 if i==BOSS else spike_end+96 if i==0 else 512
    rooms.append(Rect2(0,-192,width,FLOOR_Y+192))
    props[i]=[[2,Vector2(98,FLOOR_Y)],[0,Vector2(310,FLOOR_Y)]]
    if i==BOSS:
        props[i].append([2,Vector2(28,FLOOR_Y)])
        food.append(null)
        return
    props[i].append([1,Vector2(274,FLOOR_Y)])
    props[i].append([2,Vector2(433,FLOOR_Y)])
    var sign_dir=1 if roll(0,1) else -1
    var height=0
    var count=roll(3,4)
    for j in range(count):
        height+=roll(55,64)
        var x=240+sign_dir*roll(38,48)
        ladders[i].append(Rect2(x-48,FLOOR_Y-height,96,25))
        sign_dir*=-1
    var perch=ladders[i].back().position+Vector2(48,0)
    food.append(ladders[i][1].position+Vector2(48,-11))
    for to in links[i]:
        var d=grid[to]-grid[i]
        doors[i][to]=perch if d.y<0 else Vector2(256+220*d.x,FLOOR_Y)

func carve(i,rect):
    for x in range(rect.position.x,rect.end.x):
        for y in range(rect.position.y,rect.end.y):
            cells[i][Vector2i(x,y)]=roll(0,3)

func make_map(i):
    var w=11 if i==BOSS else roll(13,14)
    var rect=Rect2i(12-w,3,w*2,10) if i==BOSS else Rect2i(12-w,1,w*2,14)
    rooms.append(Rect2(rect.position*16,rect.size*16))
    carve(i,rect.grow(-1))
    carve(i,Rect2i(rect.position+Vector2i(2,0),rect.size-Vector2i(4,0)))
    carve(i,Rect2i(rect.position+Vector2i(0,2),rect.size-Vector2i(0,4)))
    for side in [-1,1]:
        var x=192+side*80
        props[i].append([2,Vector2(x,70)])
        props[i].append([1,Vector2(x+side*23,201)])
        if i==BOSS: continue
        var y=128+side*(48 if i%2 else -48)
        var spot=Vector2(x,y)
        cells[i].erase(Vector2i(spot/16))
        props[i].append([0,spot+Vector2(8,12)])
    if i==BOSS:
        food.append(null)
        return
    food.append(Vector2(144,174))
    for to in links[i]:
        var d=grid[to]-grid[i]
        doors[i][to]=Vector2(192+d.x*(16*w-22),128+d.y*91)

func walkable(room,p):
    for offset in [Vector2(-6,-4),Vector2(6,-4),Vector2(6,4),Vector2(-6,4)]:
        if not cells[room].has(Vector2i(((p+offset)/16).floor())): return false
    return true

func slide(room,p,delta):
    var dx=Vector2(delta.x,0)
    var dy=Vector2(0,delta.y)
    if walkable(room,p+dx): p+=dx
    if walkable(room,p+dy): p+=dy
    return p

func landing(room,prev,p):
    if p.y<prev.y: return -INF
    for shelf in ladders[room]:
        var y=shelf.position.y
        if prev.y<=y and p.y>=y and absf(p.x-shelf.get_center().x)<53:
            return y
    return FLOOR_Y if p.y>=FLOOR_Y else -INF
