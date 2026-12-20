extends RefCounted

const VIEW=Vector2(640,360)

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
var terraces=[]
var shrines=[]
var pools=[]
var shafts={}
const PIT=0
const POISON=1
const LAVA=2
var layouts=[]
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
    # Draw encounters before carving. Switching perspective must keep foe IDs,
    # drops and variants even though each projection consumes different rolls.
    var style=roll(0,3)
    for room in range(BOSS):
        var step=path.find(room)
        var layout=(room+style)%4
        layouts.append(layout)
        var kind=families[step] if step in [0,1,2] else roll(1,3)
        var count=2+depth
        if room==0: count=depth
        for slot in range(count):
            var family=(kind-1+slot)%3+1
            var variant=slot in [1,3] or (slot==0 and room!=0 and layout==3) or (slot==4 and layout%2==0)
            add_foe(room,family,depth,slot,count,variant)
    add_foe(BOSS,boss_kind,depth,0,1,false)
    layouts.append(0)
    for i in range(9):
        props.append([])
        doors.append({})
        ladders.append([])
        terraces.append([])
        cells.append({})
        shrines.append([])
        pools.append([])
        if top: make_map(i)
        else: make_ledge(i)
        traversal(i,depth,world_seed)
    for f in foes:
        if f.boss: continue
        var room=rooms[f.room]
        var left=spawn(f.room).x+150
        var right=room.end.x-102
        if f.room==0: right=room.end.x-62 if top else SPIKE_X-109
        var fraction=float(f.slot)/maxi(1,f.count-1)
        var x=lerpf(left,right,fraction)
        # A close pair guards the arch. Other rooms spread fights across the floor.
        if f.room!=0 and layouts[f.room]==3 and f.slot==1:
            x=left+184
        var y=128+[-12,24,-20,29,-24][f.slot] if top else FLOOR_Y
        f.home=Vector2(x,y)
        f.pos=f.home
    gate=Vector2(336,128 if top else FLOOR_Y)
    doors[BOSS][links[BOSS][0]]=Vector2(48,gate.y)

# Matching shrine indices connect authored landmarks, never raw screen pixels.
func traversal(i,depth,number):
    if i==BOSS:
        shrines[i]=[Vector2(154,128 if top else FLOOR_Y)]
        return
    if top:
        if i==0:
            shrines[i]=[Vector2(64,128),Vector2(351,128)]
            return
        var bounds=rooms[i]
        shrines[i]=[Vector2(bounds.position.x+116,128),Vector2(192,bounds.position.y+72)]
        # Both routes have clear approaches, a hop across the narrow axis and
        # room to walk around the ends. The central combat lane stays open.
        for side in [-1,1]:
            var kind=posmod(number+i+depth+side,3)
            var width=72+8*depth+8*(layouts[i]%2)
            var y=128+side*(102+layouts[i]*6)
            pools[i].append({kind=kind,rect=Rect2(192-width/2,y-10,width,20)})
        return
    var high=ladders[i][-2]
    shrines[i]=[Vector2(78 if i==0 else 376,FLOOR_Y),Vector2(high.get_center().x,high.position.y)]
    # Reach the training shaft from the first shelf. Its lips are one-way
    # landing surfaces, so a missed climb always returns to the approach.
    var base=FLOOR_Y-106
    var height=192+32*(depth-1)+16*(layouts[i]%3)
    var shaft=Rect2(38,base-height,80,height-42)
    shafts[i]=shaft
    terraces[i].append(Rect2(22,base,112,25))
    terraces[i].append(Rect2(22,shaft.position.y,32,25))
    terraces[i].append(Rect2(102,shaft.position.y,32,25))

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

func add_foe(room,kind,depth,slot,count,variant):
    var boss=room==BOSS
    var size_index=roll(0,2)
    var hp=([0,22,32,42][depth] if boss else 3+depth+size_index)
    var home=Vector2(268,128 if top else FLOOR_Y)
    foes.append({kind=kind,slot=slot,count=count,variant=variant,
        sprite=kind+3 if variant else kind,skin=(depth-1 if boss else roll(0,2)),
        room=room,scale=1.8 if boss else [.8,1.0,1.2][size_index],
        boss=boss,hp=hp,max_hp=hp,home=home,pos=home,flash=0.0,recoil=Vector2.ZERO,
        clock=0.0,cool=slot*.26,state="idle",aim=Vector2.LEFT,
        phase=0.0,pattern="",combo=[],wind=0.0,stun=0.0,turn=0,
        feedback="",feedback_time=0.0,contacts=[]})

func spawn(room):
    if room==BOSS: return Vector2(76,128 if top else FLOOR_Y)
    if top and room!=0: return Vector2(rooms[room].position.x+72,128)
    return Vector2(64,128 if top else FLOOR_Y)

func make_ledge(i):
    var style=layouts[i]
    var width=[1088,1264,1440,1200][style]
    if i==0: width=spike_end+96
    if i==BOSS: width=400
    var count=[6,5,7,5][style] if i==0 else [9,8,10,8][style]
    if i==BOSS: count=6
    rooms.append(Rect2(0,-count*64,width,FLOOR_Y+count*64))
    if i==BOSS:
        props[i]=[[2,Vector2(98,FLOOR_Y)],[2,Vector2(284,FLOOR_Y)]]
        food.append(null)
        return
    props[i]=[[2,Vector2(217 if i==0 else 75,FLOOR_Y)],[0,Vector2(326,FLOOR_Y)]]
    props[i].append([4+style,Vector2(147,FLOOR_Y)])
    if i!=0 or not links[i].any(func(to): return grid[to].y>grid[i].y):
        props[i].append([1,Vector2(266,FLOOR_Y)])
    props[i].append([2,Vector2(433,FLOOR_Y)])
    var east=512 if i==0 else width
    if i!=0:
        props[i].append([2,Vector2(width-112,FLOOR_Y)])
        props[i].append([4+style,Vector2(width-185,FLOOR_Y)])
        if i in traps: traps[i].x=width-242
    # Switchback shafts, rising stairs, a double bend and a stepped arch.
    var routes=[[0,1,0,1,0,1,2,3,2],[0,1,2,3,4,5,6,7],
        [0,1,2,1,0,1,2,3,2,1],[0,1,2,1,0,1,2,3]]
    var height=0
    for j in range(count):
        height+=roll(53,63)
        var x=202+routes[style][j]*(52 if i==0 else 78)+roll(-5,5)
        var span=128 if j==count-1 or (style==3 and j==2) else 96
        ladders[i].append(Rect2(x-span/2,FLOOR_Y-height,span,25))
        # Leave the summit clear for its arch. Seat the entire crystal or cap on stone.
        if j==2 or (j==count-1 and not links[i].any(func(to): return grid[to].y<grid[i].y)):
            props[i].append([style%2,Vector2(x-span/2+30,FLOOR_Y-height)])
    var perch=ladders[i].back().position+Vector2(64,0)
    food.append(ladders[i][1].position+Vector2(48,-11))
    if i!=0:
        # A second ascent carries the player over a moving thorn.
        for j in range(5+style%2):
            var x=east-110-j*(45 if style==1 else 75)
            var y=FLOOR_Y-[54,109,155,204,261,316][j]
            terraces[i].append(Rect2(x-48,y,96,25))
        props[i].append([2,terraces[i][1].position+Vector2(74,0)])
        # Low stepping stones break up the long central span.
        for j in range(3):
            var x=east*.56+(j-1)*101
            terraces[i].append(Rect2(x-48,FLOOR_Y-[53,108,55][j],96,25))
        props[i].append([2,terraces[i][-2].position+Vector2(32,0)])
        var gap_left=terraces[i][-1].end.x
        var gap_right=terraces[i][1].position.x
        props[i].append([4+(style+2)%4,Vector2(roundf((gap_left+gap_right)*.5),FLOOR_Y)])
    for to in links[i]:
        var d=grid[to]-grid[i]
        var floor_x=36 if d.x<0 else east-36 if d.x>0 else east*.5
        doors[i][to]=perch if d.y<0 else Vector2(floor_x,FLOOR_Y)

func carve(i,rect):
    for x in range(rect.position.x,rect.end.x):
        for y in range(rect.position.y,rect.end.y):
            cells[i][Vector2i(x,y)]=roll(0,3)

func pond(room):
    return Vector2(73,165) if room%2==0 else Vector2(281,96)

func make_map(i):
    var style=layouts[i]
    var w=[26,29,32,28][style] if i!=BOSS else 11
    var h=[16,15,17,18][style] if i!=BOSS else 5
    var rect=Rect2i(12-w,8-h,w*2,h*2)
    if i==0: rect=Rect2i(-2,1,32,16)
    rooms.append(Rect2(rect.position*16,rect.size*16))
    carve(i,rect)
    for x in [rect.position.x,rect.end.x-1]:
        for y in [rect.position.y,rect.end.y-1]:
            cells[i].erase(Vector2i(x,y))
    for side in [-1,1]:
        var x=192+side*(80 if i==BOSS else 61)
        props[i].append([2,Vector2(x,70)])
        if i==BOSS: props[i].append([1,Vector2(x+side*23,201)])
    if i==BOSS:
        food.append(null)
        return
    # Preserve the two crossing lanes. Carve alcoves around the four corners.
    for sx in [-1,1]:
        for sy in [-1,1]:
            var size=[Vector2i(5,2),Vector2i(2,4),Vector2i(4,3),Vector2i(3,2)][style]
            var offset=Vector2i(6+int(sx==sy)*3,4+int(style==3))
            if i==0: size=Vector2i(2,1)
            elif style==1 and sy>0: size=Vector2i(5,2)
            var at=Vector2i(12,8)+Vector2i(sx,sy)*offset
            if sx<0: at.x-=size.x-1
            if sy<0: at.y-=size.y-1
            for x in range(at.x,at.x+size.x):
                for y in range(at.y,at.y+size.y):
                    cells[i].erase(Vector2i(x,y))
            # The top of the last wall tile is the visible moss line.
            var base=Vector2(at*16)+Vector2(size.x*8,(size.y-1)*16)
            props[i].append([4+style if sy<0 else style%2,base])
            if i!=0:
                var edge=Vector2(192+sx*(w-3)*16,128+sy*(h-3)*16)
                props[i].append([2,edge])
                # Carve a second set of islands, keeping the central cross open.
                var island=Vector2i(12+sx*(w-8),8+sy*(h-7))
                var half=Vector2i(2+style%2,1+int(sx==sy))
                for x in range(island.x-half.x,island.x+half.x+1):
                    for y in range(island.y-half.y,island.y+half.y+1):
                        cells[i].erase(Vector2i(x,y))
                var foot=Vector2(island*16)+Vector2(8,half.y*16)
                props[i].append([4+posmod(style+sx+int(sy>0),4),foot])
    food.append(Vector2(144,174))
    for to in links[i]:
        var d=grid[to]-grid[i]
        var p=Vector2(192,128)
        if d.x!=0: p.x=rect.position.x*16+24 if d.x<0 else rect.end.x*16-24
        if d.y!=0: p.y=rect.position.y*16+24 if d.y<0 else rect.end.y*16-24
        doors[i][to]=p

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
    for shelf in ladders[room]+terraces[room]:
        var y=shelf.position.y
        if prev.y<=y and p.y>=y and absf(p.x-shelf.get_center().x)<shelf.size.x*.5+5:
            return y
    return FLOOR_Y if p.y>=FLOOR_Y else -INF
