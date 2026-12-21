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
const Regions=preload("res://game/regions.gd")
var biomes=[]
var stage:int
var ascent:int
var summit_exit:int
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
var ridges={}
# A cell is solid unless the generator excavated it. Rows start at FLOOR_Y.
const CELL=16
const BODY=Vector2(6,16)
const BASE=FLOOR_Y-112
const PIT=0
const POISON=1
const LAVA=2
const SPIKES=3
const BRIARS=4
const SHARDS=5
# A single extra link from a ridge into a disconnected overhead gallery.
var passage:int
var beyond:int
var gallery=Rect2()
var far_gate=Vector2.ZERO
var layouts=[]
enum { OPEN, RAVINE, CASCADE, THICKET }
var profile=[]
var approaches=[]
var shrine_paths={}
var banks={}
var repairs=0
var rooms=[]
var cells=[]
const PROP_SIZE=[Vector2(52,33),Vector2(54,25),Vector2(22,56)]
var props=[]
var food=[]
var food_sites=[]
var foes=[]
var gate:Vector2
var top:bool
var rng=RandomNumberGenerator.new()

func region(room):
    var j=path.find(room)
    if j<0: return biomes[3]
    return biomes[mini(2,floori(3.0*j/path.size()))]

func roll(lo,hi):
    return rng.randi_range(lo,hi)

func _init(world_seed,depth,overhead):
    stage=depth
    biomes=Regions.deal(world_seed,stage)
    # Retain the three established family tiers for drops and form seals.
    depth=mini(3,stage)
    top=overhead
    spike_end=SPIKE_X+160+48*(depth-1)
    rng.seed=world_seed+stage*113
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
    # Deal all four scenery densities independently of terrain.
    profile.resize(BOSS+1)
    profile.fill(CASCADE)
    var bag=[OPEN,RAVINE,CASCADE,THICKET]
    var shape_rng=RandomNumberGenerator.new()
    shape_rng.seed=world_seed*71+stage*509
    var sequence=path.slice(1,-1)
    for i in range(1,BOSS):
        if i not in sequence: sequence.append(i)
    var previous=-1
    for i in sequence:
        if bag.is_empty(): bag=[OPEN,RAVINE,CASCADE,THICKET]
        var choice=shape_rng.randi_range(0,bag.size()-1)
        if bag[choice]==previous: choice=(choice+1)%bag.size()
        profile[i]=bag.pop_at(choice)
        previous=profile[i]
    var terrain_seed=world_seed+maxi(0,stage-3)*104729
    for i in range(9):
        approaches.append({})
        props.append([])
        doors.append({})
        ladders.append([])
        terraces.append([])
        cells.append({})
        shrines.append([])
        pools.append([])
        if i in [0,BOSS]:
            if top: make_map(i)
            else: make_ledge(i,depth,terrain_seed)
            traversal(i)
        elif top: make_wings(i,depth,terrain_seed)
        else: make_chamber(i,depth,terrain_seed)
        if top and i>0:
            var biome=region(i)
            for j in range(0,pools[i].size(),2):
                var bed=pools[i][j]
                bed.kind=Regions.WATER[biome] if bed.kind<SPIKES else Regions.TEETH[biome]
        if i==passage: link_gallery(i,depth,world_seed)
        if not top and i==ascent:
            var high=ridges[i].perch
            for to in doors[i]:
                if doors[i][to]==high:
                    doors[i][to]=doors[i][summit_exit]
                    break
            doors[i][summit_exit]=high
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
        var y=lane_y(f.room,x)+[-12,24,-20,29,-24][f.slot] if top else FLOOR_Y
        f.home=Vector2(x,y) if top else footing(f.room,x)
        f.pos=f.home
    # Keep the original footprint reserved after eating or restoring a checkpoint.
    food_sites=food.duplicate()
    gate=Vector2(336,128 if top else FLOOR_Y)
    doors[BOSS][links[BOSS][0]]=Vector2(48,gate.y)

# Matching shrine indices connect authored landmarks, never raw screen pixels.
func traversal(i):
    if i==BOSS:
        shrines[i]=[Vector2(154,128 if top else FLOOR_Y)]
        return
    if top:
        shrines[i]=[Vector2(64,128),Vector2(351,128)]
        return
    shrines[i]=[Vector2(78 if i==0 else 376,FLOOR_Y),Vector2(shafts[i].position.x+8,BASE)]

func link_gallery(i,depth,number):
    if not top:
        # Keep a separate landing for an ordinary north door, if present.
        for to in doors[i]:
            if doors[i][to]==ridges[i].perch: doors[i][to]=Vector2(shafts[i].end.x+47,shafts[i].position.y)
        shrines[i].append(ridges[i].perch)
        return
    # Leave four intact rows of rock between the two sets of walkable cells.
    # No dash, corner cut or other door can get into the passage.
    var count=depth+2
    var width=112*count+80+16*int(count%2==0)
    var left=192-width/2
    var y=int(rooms[i].end.y)+144
    gallery=Rect2(left,y-80,width,160)
    rooms[i].size.y+=224
    for x in range(left,left+width,CELL):
        for z in range(y-80,y+80,CELL):
            cells[i][Vector2i(x/CELL,z/CELL)]=posmod(x/16+z/16+number,4)
    shrines[i].append(Vector2(left+40,y))
    far_gate=Vector2(left+width-40,y)
    for j in range(count):
        var x=left+96+112*j
        var kind=[SPIKES,BRIARS,SHARDS][posmod(number+i+j,3)]
        if j%2: kind=[PIT,LAVA][posmod(number+j/2+depth,2)]
        pools[i].append({kind=kind,rect=Rect2(x-8,y-80,16,160)})
        if j==count-1: break
        # Alternate stone buttresses force a change of line between jumps.
        var high=posmod(j+number+i,2)==0
        for z in range(6):
            var row=y/16+(-5 if high else -1)+z
            for col in range(2): cells[i].erase(Vector2i((x+40)/CELL+col,row))

func plan_progression(world_seed,depth):
    # Separate streams keep the order independent of room geometry and view.
    var plan=RandomNumberGenerator.new()
    plan.seed=world_seed
    var bag=[1,2,3]
    for j in range(3):
        order.append(bag.pop_at(plan.randi_range(0,bag.size()-1)))
    boss_kind=order[depth-1] if stage<=3 else stage-3
    plan.seed=world_seed+stage*529
    var index=1+posmod(world_seed+stage*7,path.size()-3)
    passage=path[index]
    beyond=path[index+1]
    var climbs=path.slice(1,-1)
    climbs.erase(passage)
    ascent=climbs[posmod(world_seed*13+stage,climbs.size())]
    summit_exit=path[path.find(ascent)+1]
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
    return Vector2(trap.x,ground_y(room,trap.x)-61+sin(t)*47)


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
    # A starter whip takes four or five hits. Keep the late floors in
    # reach of a player who has skipped optional fights.
    var hp=([0,22,32,42][depth] if boss else 6+mini(depth,2)+size_index)
    var home=Vector2(268,128 if top else FLOOR_Y)
    var guardian=stage if boss and stage>3 else kind
    var native=-1
    if boss:
        native=Regions.GUARDIANS[guardian]
        if stage>3: hp=48 if stage==4 else 56
    elif count<3 or kind==1+region(room)%3:
        native=region(room)
    foes.append({native=native,guardian=guardian,
        mark=home,hits=0,kind=kind,slot=slot,count=count,variant=variant,rank=0,
        sprite=kind+3 if variant else kind,skin=(depth-1 if boss else roll(0,2)),
        room=room,scale=1.8 if boss else [.8,1.0,1.2][size_index],
        boss=boss,hp=hp,max_hp=hp,home=home,pos=home,flash=0.0,recoil=Vector2.ZERO,
        clock=0.0,cool=slot*.26,state="idle",aim=Vector2.LEFT,travel_cd=0.0,
        phase=0.0,pattern="",combo=[],wind=0.0,stun=0.0,turn=0,
        feedback="",effectiveness=0,feedback_time=0.0,contacts=[]})

func spawn(room):
    if room==BOSS: return Vector2(76,128 if top else FLOOR_Y)
    if top and room!=0:
        var x=rooms[room].position.x+72
        return Vector2(x,lane_y(room,x))
    return Vector2(64,128 if top else FLOOR_Y)

# Dig a grid-aligned rectangle, sharing the same empty cells between movement,
# ceiling silhouettes and the baked rock layer. The overhead grid is separate.
func dig(i,left,roof,right,bottom):
    for x in range(left,right,CELL):
        for y in range(roof,bottom,CELL):
            cells[i][Vector2i(x/CELL,(y-FLOOR_Y)/CELL)]=true

func cell_at(p):
    return Vector2i(floori(p.x/CELL),floori((p.y-FLOOR_Y)/CELL))

func rock(i,p):
    return not cells[i].has(cell_at(p))

func clear_body(i,p):
    for x in [p.x-BODY.x+.01,p.x+BODY.x-.01]:
        if rock(i,Vector2(x,p.y-.01)) or rock(i,Vector2(x,p.y-BODY.y+.01)): return false
    return true

func make_ledge(i,depth,number):
    var style=layouts[i]
    var pick=RandomNumberGenerator.new()
    pick.seed=number*193+depth*37+i
    var shape=profile[i]
    var width=400 if i==BOSS else 1088 if i==0 else CELL*pick.randi_range(72,103)
    rooms.append(Rect2(0,-616,width,FLOOR_Y+616))
    var height=192+32*(depth-1)+(0 if i==0 else pick.randi_range(0,4)*16)
    var y=BASE-height
    var plan=["run","spikes"]
    if i!=0 and pick.randi_range(0,1): plan.reverse()
    var gap=144 if i==0 else 144+16*pick.randi_range(0,2)
    var runway=112
    var far=width-224
    var trench=far-240-(gap+runway)
    if trench-(gap+runway)>=352 and shape!=RAVINE:
        plan.insert(pick.randi_range(0,2),"run")
        trench-=gap+runway
    # Spend surplus trench width on an offset climb. Preserve both the
    # minimum rebound distance and a full runway on either bank.
    var offset=0
    if i>0 and i!=BOSS:
        var budget=mini(320,trench-352)
        offset=mini(budget,[0,320,64,176][shape]+16*pick.randi_range(0,3))
        trench-=offset
    # Scallop the roof. Tall vaults and low galleries share the same
    # uninterrupted combat lane, with headroom at every shaft mouth.
    var roof=8
    for x in range(0,width,32):
        roof=clampi(roof+16*pick.randi_range(-1,1),-8,24)
        var ceiling=roof
        if i!=0 and i!=BOSS:
            var wave=sin(x*TAU/width*2+style)
            ceiling=clampi(roof+16*roundi(wave*2)+[-32,16,0,16][shape],-40,56)
        if x<offset+256: ceiling=24
        if i==BOSS: ceiling-=64
        dig(i,x,ceiling,mini(x+32,width),FLOOR_Y)
    if i==BOSS:
        # Keep the approach and the guardian's windup clear of flare.
        props[i]=[[2,Vector2(29,FLOOR_Y)],[2,Vector2(width-29,FLOOR_Y)]]
        food.append(null)
        return
    props[i]=[[2,Vector2(217 if i==0 else 75,FLOOR_Y)],[0,Vector2(326,FLOOR_Y)],
        [4+style,Vector2(147,FLOOR_Y)],[2,Vector2(433,FLOOR_Y)]]
    if i!=0 or not links[i].any(func(to): return grid[to].y>grid[i].y):
        props[i].append([1,Vector2(266,FLOOR_Y)])
    var east=512 if i==0 else width
    var reverse=offset>=112 and shape==RAVINE
    ladders[i]=[Rect2(offset+(-80 if reverse else 144),128,112,25),Rect2(offset+16,BASE,128,25)]
    food.append(Vector2(offset+105,BASE-11))
    if i!=0:
        if shape==OPEN:
            props[i]=[[2,Vector2(278,FLOOR_Y)],[4+style,Vector2(135,FLOOR_Y)]]
        props[i].append([2,Vector2(width-112,FLOOR_Y)])
        if shape!=OPEN: props[i].append([4+style,Vector2(width-185,FLOOR_Y)])
        if i in traps: traps[i].x=width-242
        make_terraces(i,width,offset+(160 if reverse else 272),pick)
        # Low ledges can overlap a full-size floor lamp or landmark.
        for prop in props[i].duplicate():
            if prop[1].y!=FLOOR_Y or prop[0] in [0,1]: continue
            var size=Vector2(24,58) if prop[0]==2 else Vector2(80,80)
            var bounds=Rect2(prop[1]-Vector2(size.x/2,size.y),size)
            for ledge in ladders[i]+terraces[i]:
                if bounds.intersects(ledge):
                    props[i].erase(prop)
                    break
    shafts[i]=Rect2(offset+48,y,80,24-y)
    dig(i,offset+48,y,offset+128,24)
    var ledges=[]
    var spans=[]
    var left=offset+128
    var teeth=Rect2()
    for kind in plan:
        var edge=left+runway
        ledges.append(Rect2(left,y,runway,16))
        var length=trench if kind=="spikes" else gap
        var rise=0 if kind=="spikes" else 16*pick.randi_range(1,2)
        spans.append({kind=kind,launch=Vector2(edge,y),landing=Vector2(edge+length,y-rise)})
        if kind=="spikes":
            teeth=Rect2(edge,y+46,length,18)
            dig(i,edge,y,edge+length,y+64)
        else:
            dig(i,edge,y-rise,edge+length,72)
        left=edge+length
        y-=rise
    ledges.append(Rect2(far,y,128,16))
    var perch=Vector2(far+40,y)
    var roost=Rect2(width-112,y-128,96,16)
    # Carve a continuous upper tunnel following the changing floor. Widen
    # the last bay vertically for a second jump into the high side pocket.
    for x in range(16,width-16,CELL):
        var floor_y=shafts[i].position.y
        for span in spans:
            if x>=span.launch.x: floor_y=span.landing.y
        var clearance=16*(8+posmod(x/64+style,3))
        if i!=0:
            clearance+=16*[3,-1,0,1][shape]
            if shape==THICKET and posmod(x/96,3)==0: clearance=112
        if x>=far-32: clearance=224
        if x>=roost.position.x:
            dig(i,x,y-clearance,x+16,roost.position.y)
            dig(i,x,roost.position.y+48,x+16,y)
        else:
            dig(i,x,floor_y-clearance,x+16,floor_y)
    dig(i,far+128,y,width-16,72)
    # Embed the roots of each hanging hazard into the same rock the player
    # collides with. Only the metal bed participates in downward rebounds.
    var hazards=[]
    var metal=spans[plan.find("spikes")]
    var bramble=pick.randi_range(0,1)==1
    overhang(i,hazards,metal.launch.x-64,metal.launch.y,bramble)
    overhang(i,hazards,width-208,FLOOR_Y,not bramble)
    hazards.append({rect=Rect2(far+80,y-16,32,16),down=false,vine=not bramble})
    ridges[i]={spans=spans,ledges=ledges,teeth=teeth,roost=roost,perch=perch,hazards=hazards}

    for to in links[i]:
        var d=grid[to]-grid[i]
        var floor_x=36 if d.x<0 else east-36 if d.x>0 else east*.5
        doors[i][to]=perch if d.y<0 else Vector2(floor_x,FLOOR_Y)

# Tile heights increase upwards from the entrance. A missed jump lands on
# the bed of a cut, at most three tiles below either bank.
var floors={}
var fallbacks=0

func ground_y(i,x):
    if i not in floors: return FLOOR_Y
    var bed=floors[i]
    return FLOOR_Y-CELL*bed[clampi(floori(x/CELL),0,bed.size()-1)]

# Look for the first step, even if both ends of a ravine are level.
func next_lip(room,x,destination):
    if room not in floors: return INF
    var bed=floors[room]
    var col=clampi(floori(x/CELL),0,bed.size()-1)
    var end=clampi(floori(destination/CELL),0,bed.size()-1)
    var direction=signi(end-col)
    while col!=end:
        if bed[col]!=bed[col+direction]: return maxi(col,col+direction)*CELL
        col+=direction
    return INF

# Keep an actor's whole footprint on a single bank, including after a shift.
func footing(i,x):
    if i not in floors: return Vector2(x,FLOOR_Y)
    var y=ground_y(i,x)
    if ground_y(i,x-10)!=y: x=floorf(x/CELL)*CELL+10
    elif ground_y(i,x+10)!=y: x=(floorf(x/CELL)+1)*CELL-10
    return Vector2(x,y)

func grow_bed(width,pick):
    var bed=[]
    var h=0
    var span=pick.randi_range(10,15)
    while bed.size()<width:
        for j in range(mini(width-bed.size(),span)):
            bed.append(h)
        var rise=pick.randi_range(1,3)
        if h>=5 or (h> -5 and pick.randi_range(0,1)): rise=-rise
        h+=rise
        span=pick.randi_range(5,14)
        if rise<0 and pick.randi_range(0,1): span=pick.randi_range(3,5)
        if width-bed.size()-span<5: span=width-bed.size()
    return bed

# Grow from a bank with enough horizontal space to leave it. Reject a
# landing if it cuts into the bed or crowds an earlier switchback.
func grow_route(bed,depth,pick):
    var width=bed.size()
    var x=pick.randi_range(6,width-6)
    var direction=1 if x<width/2 else -1
    var steps=[Vector2i(x,bed[x]+3)]
    var run=0
    for j in range(pick.randi_range(6,13)+depth):
        var stride=pick.randi_range(6,9)
        if x+direction*stride<5 or x+direction*stride>width-5 or (run>=2 and pick.randf()<.28):
            direction=-direction
            run=0
        x+=stride*direction
        var rise=pick.randi_range(3,4)
        if run>=2 and j>=3 and pick.randf()<.32: rise=pick.randi_range(-2,2)
        var point=Vector2i(x,steps.back().y+rise)
        if x<5 or x>width-5: return []
        for p in steps.slice(0,-1):
            if absi(p.x-x)<10 and absi(p.y-point.y)<6: return []
        steps.append(point)
        run+=1
    if steps.back().y<steps[-2].y: return []
    for p in [steps.front(),steps.back()]:
        if bed[p.x-1]!=bed[p.x]: return []
    for p in steps:
        for col in range(p.x-5,p.x+5):
            if bed[col]>p.y-2: return []
    return steps

# Cut connecting tunnels out of solid stone. Keep the entire ascent arc
# clear above the higher end and space below for one-way drops. Disjoint
# tunnels leave solid ribs between the combat lane and upper passages.
func tunnel(i,a,b,pick):
    var high=maxi(a.y,b.y)+pick.randi_range(7,10)
    var low=mini(a.y,b.y)-pick.randi_range(2,4)
    for col in range(mini(a.x,b.x)-5,maxi(a.x,b.x)+5):
        dig(i,col*CELL,FLOOR_Y-high*CELL,(col+1)*CELL,FLOOR_Y-maxi(low,floors[i][col])*CELL)

func make_chamber(i,depth,number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*317+depth*79+i
    var width=pick.randi_range(48,108)
    var bed=grow_bed(width,pick)
    var steps=[]
    for attempt in range(12):
        steps=grow_route(bed,depth,pick)
        if not steps.is_empty(): break
    if steps.is_empty():
        # A monotone crossing on a level bed cannot hit terrain.
        fallbacks+=1
        bed.fill(0)
        for j in range(7): steps.append(Vector2i(5+j*6,3+j*3))
    floors[i]=bed
    var vault=9
    for col in range(width):
        if col%5==0: vault=pick.randi_range(8,15)
        var crown=bed.slice(maxi(0,col-3),col+4).max()+vault
        dig(i,col*CELL,FLOOR_Y-crown*CELL,(col+1)*CELL,ground_y(i,col*CELL))
    for j in range(steps.size()):
        var p=steps[j]
        var tiles=9 if j==1 or j==steps.size()-1 else pick.randi_range(4,7)
        ladders[i].append(Rect2(p.x*CELL-tiles*8,FLOOR_Y-p.y*CELL,tiles*CELL,25))
        if j>0: tunnel(i,steps[j-1],p,pick)
    # Try a second approach down to another bank from an early junction.
    var start=steps[1]
    var branch=[]
    var last=start
    var sign_x=signi(start.x-steps[0].x)
    for j in range(5):
        var p=last+Vector2i(sign_x*pick.randi_range(6,8),-3)
        if p.x<5 or p.x>width-5: break
        if steps.any(func(s): return absi(p.x-s.x)<6 and absi(p.y-s.y)<5): break
        if bed.slice(p.x-4,p.x+4).max()>p.y-2: break
        branch.append(p)
        if p.y-bed[p.x]<=4:
            last=start
            for point in branch:
                tunnel(i,last,point,pick)
                terraces[i].append(Rect2(point.x*CELL-32,FLOOR_Y-point.y*CELL,64,25))
                last=point
            break
        last=p
    var summit=steps.back()
    var perch=Vector2(summit.x*CELL,FLOOR_Y-summit.y*CELL)
    var side=1 if summit.x<width/2 else -1
    var wing=summit+Vector2i(side*pick.randi_range(5,10),pick.randi_range(6,8))
    tunnel(i,summit,wing,pick)
    var roost=Rect2(wing.x*CELL-48,FLOOR_Y-wing.y*CELL,96,25)
    terraces[i].append(roost)
    for col in range(summit.x-2,summit.x+2):
        dig(i,col*CELL,perch.y,(col+1)*CELL,ground_y(i,col*CELL))
    var ceiling=roost.position.y-160
    rooms.append(Rect2(0,ceiling,width*CELL,FLOOR_Y-bed.min()*CELL-ceiling))
    # Hang a patch from an outside wall, clear of the launch and drop lanes.
    var edge=0 if pick.randi_range(0,1) else width-1
    var lip=ground_y(i,edge*CELL)
    while not rock(i,Vector2(edge*CELL,lip-1)): lip-=CELL
    var patch={rect=Rect2(edge*CELL,lip,16,32),down=true,vine=pick.randi_range(0,1)==1}
    ridges[i]={ledges=[],spans=[],teeth=Rect2(),roost=roost,perch=perch,hazards=[patch]}
    var shrine=ladders[i][1].position+Vector2(36,0)
    shrines[i]=[Vector2(112,FLOOR_Y),shrine]
    food.append(shrine+Vector2(48,-11))
    if i in traps:
        var x=width*CELL-72
        if absf(perch.x-x)<48: x=200
        traps[i].x=footing(i,x).x
    var high_exit=-1
    for to in links[i]:
        var d=grid[to]-grid[i]
        var x=36 if d.x<0 else width*CELL-36 if d.x>0 else width*8+d.y*64
        doors[i][to]=footing(i,x)
        if d.y<0 or (d.y==0 and high_exit<0 and to!=links[i][0]): high_exit=to
    if high_exit>=0 and i!=passage: doors[i][high_exit]=perch
    # Alternate lamps, crystals and mushrooms on wider shelves. Only
    # decorate after all terrain rolls so the route never depends on art.
    var previous=-1
    for ledge in ladders[i].slice(2,-1):
        if ledge.size.x<96 or not pick.randi_range(0,1): continue
        var id=pick.randi_range(0,2)
        if id==previous: id=(id+pick.randi_range(1,2))%3
        var inset=16 if id==2 else 30
        var at=ledge.position+Vector2(pick.randi_range(inset,int(ledge.size.x)-inset),0)
        var size=PROP_SIZE[id]
        var area=Rect2(at-Vector2(size.x/2,size.y),size)
        if (ladders[i]+terraces[i]).any(func(r): return area.intersects(r)): continue
        if at.distance_to(shrine)<64 or at.distance_to(perch)<64: continue
        props[i].append([id,at])
        previous=id

func make_terraces(i,width,start,pick):
    var levels=[[56],[54,102,54],[48,92,52,98,52],[48,96,58,104,50,94,52]][profile[i]]
    var end=width-280
    var step=(end-start)/levels.size()
    for j in range(levels.size()):
        var span=mini(step-8,[176,128,96,80][profile[i]])
        span=maxi(48,span/16*16)
        var x=start+j*step+(step-span)/2
        var h=levels[j]+pick.randi_range(-4,4)
        var shelf=Rect2(x,FLOOR_Y-h,span,25)
        terraces[i].append(shelf)
        # Clear space for actors and hanging scenery above the upper row.
        if h>70:
            for col in range(x/16*16,x+span,16):
                dig(i,col,8,col+16,72)
    if profile[i]!=OPEN:
        terraces[i].append(Rect2(width-166,130,96,25))
    if profile[i]==THICKET:
        props[i].append([2,terraces[i][1].position+Vector2(24,0)])

func overhang(i,hazards,x,y,vine):
    var root=y-112
    for col in range(x,x+48,CELL):
        for height in range(root-CELL,root-16*9,-CELL):
            var cell=cell_at(Vector2(col,height))
            if not cells[i].has(cell): break
            cells[i].erase(cell)
    hazards.append({rect=Rect2(x,root,48,32),down=true,vine=vine})

func carve(i,rect):
    for x in range(rect.position.x,rect.end.x):
        for y in range(rect.position.y,rect.end.y):
            cells[i][Vector2i(x,y)]=roll(0,3)

func pond(room):
    return Vector2(73,165) if room%2==0 else Vector2(281,96)

# The main path is sorted west to east. Interpolate between bends so a
# projection switch preserves horizontal progress even on a winding bank.
func lane_y(i,x):
    if i not in banks: return CENTER.y
    var line=banks[i]
    var a=line.front()
    for j in range(1,line.size()):
        var b=line[j]
        if x<=b.x: return lerpf(a.y,b.y,clampf((x-a.x)/(b.x-a.x),0,1))
        a=b
    return a.y

# Stamp overlapping discs in tile space. Each row is a chord, so the cost
# is proportional to the excavated area. Only the rim varies in thickness.
func hollow(i,at,radius,pick):
    var center=at/CELL
    var rect=Rect2i(rooms[i].position/CELL,rooms[i].size/CELL)
    for y in range(ceili(center.y-radius),floori(center.y+radius)):
        if y<rect.position.y or y>=rect.end.y: continue
        var dy=y+.5-center.y
        var half=sqrt(radius*radius-dy*dy)
        var left=maxi(rect.position.x,roundi(center.x-half))
        var right=mini(rect.end.x,roundi(center.x+half))
        for x in range(left,right):
            cells[i][Vector2i(x,y)]=pick.randi_range(0,3)

func channel(i,a,b,radius,pick):
    var count=maxi(1,ceili(a.distance_to(b)/(CELL*2)))
    for j in range(count+1):
        hollow(i,a.lerp(b,float(j)/count),radius+pick.randf_range(0,.85),pick)

# Record just the bends between the hub and a junction on either bank.
func bank_path(i,x):
    var points=[]
    for p in banks[i]:
        if (p.x-CENTER.x)*(x-p.x)>0: points.append(p)
    if x<CENTER.x: points.reverse()
    points.append(Vector2(x,lane_y(i,x)))
    return points

# A separate corridor grows toward each vertical landing. It can meet the
# main path again elsewhere, leaving an island between the two approaches.
func tributary(i,side,depth,pick):
    var bounds=rooms[i]
    var left=int(bounds.position.x/CELL)+7
    var right=int(bounds.end.x/CELL)-7
    var x=pick.randi_range(left,right)
    var route=bank_path(i,x*CELL)
    var end=int((bounds.position.y if side<0 else bounds.end.y)/CELL)-side*4
    var neck=end-side*pick.randi_range(9,12)
    var last=route.back()
    while (neck-last.y/CELL)*side>6:
        x=clampi(x+pick.randi_range(-10,10),left,right)
        var y=last.y/CELL+side*pick.randi_range(5,6)
        var p=Vector2(x,roundf(y))*CELL
        channel(i,last,p,pick.randf_range(2.4,4.1),pick)
        hollow(i,p,pick.randf_range(4,7),pick)
        route.append(p)
        last=p
    x=clampi(x+pick.randi_range(-7,7),left,right)
    var fork=Vector2(x,neck)*CELL
    channel(i,last,fork,3,pick)
    route.append(fork)
    if pick.randf()<.72:
        var other=pick.randi_range(left,right)
        var elbow=Vector2(other,neck-side*pick.randi_range(0,4))*CELL
        channel(i,fork,elbow,2.4,pick)
        if absf(elbow.x-route.front().x)>CELL*10:
            channel(i,elbow,Vector2(elbow.x,lane_y(i,elbow.x)),2.7,pick)
        else:
            hollow(i,elbow,5,pick)
    # Reserve three dry tiles on each bank of the crossing. Beyond the
    # landing the passage can turn again before reaching the door.
    var crossing=neck+side*4
    var far=Vector2(x,crossing+side*3)*CELL
    var half=pick.randi_range(2,5-depth)
    channel(i,fork,far,half,pick)
    route.append(far)
    var bend=clampi(x+pick.randi_range(-11,11),left,right)
    var door=Vector2(bend,end)*CELL
    channel(i,far,door,3,pick)
    hollow(i,door,pick.randf_range(4.5,6.5),pick)
    var kind=pick.randi_range(0,2)+(SPIKES if side>0 else 0)
    pools[i].append({kind=kind,rect=Rect2((x-half)*CELL,crossing*CELL-8,half*CELL*2,16)})
    if side<0:
        shrine_paths[i]=route+[door]
        shrines[i].append(door+Vector2(56,0))
    for to in links[i]:
        if grid[to].y-grid[i].y==side:
            approaches[i][to]=route
            doors[i][to]=door

func make_wings(i,depth,number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*353+depth*53+i
    var w=pick.randi_range(23,39)
    var north=pick.randi_range(24,33)
    var south=pick.randi_range(24,33)
    rooms.append(Rect2(Vector2(12-w,8-north)*CELL,Vector2(2*w,north+south)*CELL))
    banks[i]=[CENTER]
    for side in [-1,1]:
        var last=CENTER
        var x=0
        var y=0
        while x<w-2:
            x+=pick.randi_range(6,10)
            if x>=w-6: x=w-2
            y=clampi(y+pick.randi_range(-5,5),-6,6)
            var p=CENTER+Vector2(side*x,y)*CELL
            channel(i,last,p,pick.randf_range(3.2,4.5),pick)
            hollow(i,p,pick.randf_range(4,7.5),pick)
            if side<0: banks[i].push_front(p)
            else: banks[i].append(p)
            last=p
    hollow(i,CENTER,6,pick)
    channel(i,CENTER,pond(i),3,pick)
    if i in traps:
        var x=traps[i].x-26
        channel(i,Vector2(x,128),Vector2(x,lane_y(i,x)),5.5,pick)
    var west=rooms[i].position.x+96
    shrines[i]=[Vector2(west,lane_y(i,west))]
    food.append(Vector2(144,166))
    for to in links[i]:
        var dx=grid[to].x-grid[i].x
        if dx==0: continue
        var door=banks[i].front() if dx<0 else banks[i].back()
        doors[i][to]=door
        approaches[i][to]=bank_path(i,door.x).slice(0,-1)
    for side in [-1,1]: tributary(i,side,depth,pick)
    # Bounded local repair preserves the same route and door identities.
    var paths=[shrine_paths[i]+[shrines[i][1]],bank_path(i,west)]
    for to in links[i]: paths.append(approaches[i][to]+[doors[i][to]])
    for route in paths:
        var a=CENTER
        for b in route:
            var count=maxi(1,ceili(a.distance_to(b)/CELL))
            for j in range(count+1):
                var p=a.lerp(b,float(j)/count)
                if not walkable(i,p):
                    hollow(i,p,2,pick)
                    repairs+=1
            a=b

func make_map(i):
    var style=layouts[i]
    var rect=Rect2i(1,3,22,10)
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
    # Fixed outcrops in the entrance tutorial.
    for sx in [-1,1]:
        for sy in [-1,1]:
            var at=Vector2i(12,8)+Vector2i(sx,sy)*Vector2i(6+int(sx==sy)*3,4+int(style==3))
            if sx<0: at.x-=1
            cells[i].erase(at)
            cells[i].erase(at+Vector2i.RIGHT)
            props[i].append([4+style if sy<0 else style%2,Vector2(at*16)+Vector2(16,0)])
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

func shelf_landing(room,prev,p):
    for shelf in ladders[room]+terraces[room]:
        var y=shelf.position.y
        if prev.y<=y and p.y>=y and absf(p.x-shelf.get_center().x)<shelf.size.x*.5+5:
            return y
    return -INF

func landing(room,prev,p):
    if p.y<prev.y: return -INF
    var shelf=shelf_landing(room,prev,p)
    if shelf!=-INF: return shelf
    for x in [p.x-BODY.x+.01,p.x+BODY.x-.01]:
        if rock(room,Vector2(x,p.y)):
            var surface=FLOOR_Y+cell_at(p).y*CELL
            if prev.y<=surface: return surface
    return -INF
