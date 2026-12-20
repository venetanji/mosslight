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
enum { CHIMNEY, BELFRY, VIADUCT, FOLD, BASIN, CANOPY, STAIR }
var structure=[]
var approaches=[]
var rooms=[]
var cells=[]
var props=[]
var food=[]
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
    # Visual themes and enemy rolls are independent of terrain. Deal all
    # four densities along the guardian route before repeating one.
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
    # Draw without replacement, independently of room density and foes.
    var plans=[CHIMNEY,BELFRY,VIADUCT,FOLD,BASIN,CANOPY,STAIR]
    structure.resize(BOSS+1)
    structure.fill(CHIMNEY)
    for i in sequence:
        structure[i]=plans.pop_at(shape_rng.randi_range(0,plans.size()-1))
    # The entrance already teaches the chimney. Do not put one next door.
    var chimney=structure.find(CHIMNEY,1)
    if chimney in links[0]:
        var other=path[2]
        structure[chimney]=structure[other]
        structure[other]=CHIMNEY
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
        if structure[i]==CHIMNEY:
            if top: make_map(i)
            else: make_ledge(i,depth,terrain_seed)
            traversal(i,depth,world_seed)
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
        shrines[i]=[Vector2(bounds.position.x+116,128),Vector2(112,bounds.position.y+48)]
        # Two banks per crossing. Fins close the bypass at the outer bank,
        # leaving the center clear for fights and safe shrine transfers.
        for side in [-1,1]:
            var kind=posmod(number+i+depth+side,3)
            var y=128+side*88
            pools[i].append({kind=kind,rect=Rect2(112,y-10,160,20)})
            var row=128+side*152
            var half=64-16*(depth-1)
            var teeth=SPIKES+posmod(number+depth+i-side,3)
            pools[i].append({kind=teeth,rect=Rect2(192-half,row-8,half*2,16)})
            for x in range(bounds.position.x,bounds.end.x,CELL):
                if x<192-half or x>=192+half:
                    cells[i].erase(Vector2i(x/CELL,(row-8)/CELL))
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
    var native=-1
    if boss and stage>3:
        native=20 if stage==4 else 21
        hp=48 if stage==4 else 56
    elif not boss and (count<3 or kind==1+region(room)%3):
        native=region(room)
    foes.append({native=native,guardian=stage if boss and stage>3 else kind,
        mark=home,hits=0,kind=kind,slot=slot,count=count,variant=variant,rank=0,
        sprite=kind+3 if variant else kind,skin=(depth-1 if boss else roll(0,2)),
        room=room,scale=1.8 if boss else [.8,1.0,1.2][size_index],
        boss=boss,hp=hp,max_hp=hp,home=home,pos=home,flash=0.0,recoil=Vector2.ZERO,
        clock=0.0,cool=slot*.26,state="idle",aim=Vector2.LEFT,
        phase=0.0,pattern="",combo=[],wind=0.0,stun=0.0,turn=0,
        feedback="",effectiveness=0,feedback_time=0.0,contacts=[]})

func spawn(room):
    if room==BOSS: return Vector2(76,128 if top else FLOOR_Y)
    if top and room!=0: return Vector2(rooms[room].position.x+72,128)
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
        props[i]=[[2,Vector2(98,FLOOR_Y)],[2,Vector2(284,FLOOR_Y)]]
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

# Bound the walk back to the first jump after a fall. Allow space around
# the actual route for the entry, return lane and two cave shoulders.
const MAX_CHAMBER=111
const MAX_ROUTE=MAX_CHAMBER-12-16

# Grow a sequence of runs in tile coordinates. Switchbacks always gain
# at least six tiles over two jumps so falling onto a landing cannot catch
# the underside route. Long pitches need a sprint, even with a full jump.
func grow_route(shape,depth,pick):
    var route=[Vector2i(0,3)]
    var runs=1
    if shape==BELFRY: runs=pick.randi_range(3,5)
    if shape==FOLD: runs=pick.randi_range(2,3)
    if shape==CANOPY: runs=2
    var direction=1
    var west=0
    var east=0
    for lap in range(runs):
        var count=pick.randi_range(6,8)+depth
        match shape:
            BELFRY: count=pick.randi_range(2,4)
            FOLD: count=pick.randi_range(4,7)
            CANOPY: count=pick.randi_range(4,6) if lap==0 else pick.randi_range(2,5)
            BASIN: count=pick.randi_range(9,11)+depth
        for j in range(count):
            var rise=pick.randi_range(3,4)
            if shape==VIADUCT and j>=3: rise=pick.randi_range(0,1)
            if shape==FOLD and j>=2 and j<count-2: rise=pick.randi_range(0,2)
            if shape==BASIN and j>=3 and j<=4: rise=-pick.randi_range(2,3)
            var stride=pick.randi_range(6,9)
            if shape==BELFRY: stride=pick.randi_range(5,7)
            elif rise<3 or pick.randi_range(1,5)<=depth: stride=pick.randi_range(9,11)
            if route.size()==1: stride=pick.randi_range(7,9)
            var next=route.back()+Vector2i(direction*stride,rise)
            west=mini(west,next.x)
            east=maxi(east,next.x)
            if east-west>MAX_ROUTE: return route
            route.append(next)
        direction=-direction
    return route

func make_chamber(i,depth,number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*317+depth*79+i
    var shape=structure[i]
    var steps=grow_route(shape,depth,pick)
    var low=0
    var high_x=0
    var peak=0
    for step in steps:
        low=mini(low,step.x)
        high_x=maxi(high_x,step.x)
        peak=maxi(peak,step.y)
    var drift=pick.randi_range(7,12)-low
    var width=maxi(42,high_x+drift+pick.randi_range(10,16))
    var vault=pick.randi_range(0,3)+(4 if profile[i]==OPEN else 0)
    var flip=pick.randi_range(0,1)==1
    # A second slope can join the outermost switchback. Extend the room
    # to fit it so both approaches remain climbable from the combat floor.
    var fork=shape==CANOPY or (shape in [BELFRY,FOLD] and profile[i]==THICKET)
    if fork:
        var branch_height=0
        for step in steps:
            if step.x==high_x:
                branch_height=step.y
                break
        var x=high_x+drift
        var height=branch_height
        var branch=[]
        while height>4 and x+7+10<=MAX_CHAMBER:
            height-=mini(pick.randi_range(3,4),height-2)
            x+=pick.randi_range(5,7)
            branch.append(Vector2i(x,height))
        if height<=4:
            width=maxi(width,x+10)
            for point in branch:
                var col=width-point.x if flip else point.x
                terraces[i].append(Rect2(col*CELL-32,FLOOR_Y-point.y*CELL,64,25))
    var floor_width=width*CELL
    var islands=[]
    for j in range(steps.size()):
        var step=steps[j]
        var x=step.x+drift
        var tiles=pick.randi_range(3,6)
        if j==1 or j==steps.size()-1: tiles=9
        if j==0: tiles=6
        var y=FLOOR_Y-step.y*CELL
        ladders[i].append(Rect2((width-x if flip else x)*CELL-tiles*8,y,tiles*CELL,25))
        # Leave stone ribs under the elevated road and upper hairpins.
        # Reserve a full jump arc for lower routes and a clear return chute.
        if shape not in [VIADUCT,FOLD] or j<3 or j==steps.size()-1: continue
        if shape==FOLD:
            if step.y-steps[j-1].y>2 or absi(step.x-steps.back().x)<6: continue
            if steps.any(func(p): return absi(p.x-step.x)<9 and p.y<step.y and step.y-p.y<13): continue
        if j%2 or pick.randi_range(0,1):
            islands.append([step.x-tiles/2,step.y-1,tiles,pick.randi_range(1,2)])
    var shelves=ladders[i]+terraces[i]
    var perch=ladders[i].back().position+Vector2(ladders[i].back().size.x/2,0)
    var side=1 if perch.x<floor_width/2 else -1
    var roost=Rect2(perch.x+side*112-48,perch.y-128,96,25)
    terraces[i].append(roost)
    rooms.append(Rect2(0,roost.position.y-136,floor_width,FLOOR_Y-roost.position.y+136))
    # Start with a low cave and cut overlapping bays following each jump.
    for col in range(width):
        var x=col*CELL
        var high=9+pick.randi_range(0,2)
        for shelf in shelves:
            var distance=absf(shelf.get_center().x-x-8)/CELL
            var margin=9+vault
            if distance>margin: continue
            var taper=maxi(0,int(distance)-6)
            high=maxi(high,int((FLOOR_Y-shelf.position.y)/CELL)+8+vault/2-taper)
        if x>=minf(perch.x,roost.position.x)-64 and x<=maxf(perch.x,roost.end.x)+64:
            high=maxi(high,peak+15)
        dig(i,x,FLOOR_Y-high*CELL,x+CELL,FLOOR_Y)
    for block in islands:
        var left=block[0]+drift
        if flip: left=width-left-block[2]
        for col in range(left,left+block[2]):
            for y in range(block[1]-block[3]+1,block[1]+1):
                cells[i].erase(Vector2i(col,-y))
    var second=ladders[i][1]
    var shrine=second.position+Vector2(36,0)
    shrines[i]=[Vector2(112,FLOOR_Y),shrine]
    food.append(shrine+Vector2(48,-11))
    if i in traps:
        # Neither a shrine arrival nor the summit drop should land on thorns.
        var west=176 if absf(perch.x-176)>=32 else 224
        traps[i].x=west if flip else floor_width-128
    # Hanging teeth on the underside of solid bridges or in low side bays.
    var hazards=[]
    if not islands.is_empty():
        var block=islands[0]
        var col=block[0]+drift+block[2]/2
        if flip: col=width-col
        hazards.append({rect=Rect2((col-1)*CELL,FLOOR_Y-(block[1]-block[3])*CELL,32,32),down=true,vine=flip})
    else:
        # Leave a low, solid arch at the edge of the chamber. Widen its
        # shoulders towards the roof to anchor the hanging crystals.
        for j in range(8):
            var col=j if flip else width-1-j
            var bottom=8+maxi(0,j-4)*3
            for shelf in shelves:
                if col*CELL<shelf.end.x and (col+1)*CELL>shelf.position.x:
                    bottom=maxi(bottom,int((FLOOR_Y-shelf.position.y)/CELL)+8)
            for row in range(bottom,peak+16):
                cells[i].erase(Vector2i(col,-row))
        var x=floor_width-80 if not flip else 32
        hazards.append({rect=Rect2(x,FLOOR_Y-112,48,32),down=true,vine=shape==CANOPY})
    ridges[i]={ledges=[],spans=[],teeth=Rect2(),roost=roost,perch=perch,hazards=hazards}
    # Put an exit on the climb even when the dungeon branches horizontally.
    var high_exit=-1
    for to in links[i]:
        var d=grid[to]-grid[i]
        # Both vertical doors need independent landings in an amber room.
        var x=36 if d.x<0 else floor_width-36 if d.x>0 else floor_width/2+d.y*64
        doors[i][to]=Vector2(x,FLOOR_Y)
        if d.y<0 or (d.y==0 and high_exit<0 and to!=links[i][0]): high_exit=to
    if high_exit>=0 and i!=passage: doors[i][high_exit]=perch
    for fraction in [.31,.71]:
        var x=floor_width*fraction
        if doors[i].values().any(func(p): return p.y==FLOOR_Y and absf(p.x-x)<80): continue
        if shelves.any(func(r): return r.position.y>FLOOR_Y-96 and absf(x-r.get_center().x)<r.size.x/2+56): continue
        props[i].append([4+layouts[i],Vector2(x,FLOOR_Y)])
    for ledge in ladders[i].slice(2,-1):
        if ledge.size.x>=96 and pick.randi_range(0,1):
            props[i].append([2,ledge.position+Vector2(20,0)])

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

# Excavate connected chambers around a dry central path for ground enemies.
# Coordinates are in tiles, relative to the center of the map.
func chamber(i,x,y,w,h):
    carve(i,Rect2i(12+x-w,8+y-h,2*w,2*h))

func oval(i,x,y,w,h):
    for row in range(-h,h):
        var half=roundi(w*sqrt(1-pow((row+.5)/h,2)))
        carve(i,Rect2i(12+x-half,8+y+row,2*half,1))

# A spine of walkable cells supplies the encounter lane. Grow the upper
# and lower branches independently, recording the corners for navigation.
func make_wings(i,depth,number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*353+depth*53+i
    var shape=structure[i]
    var w=pick.randi_range(23,38)
    var h=pick.randi_range(17,28)
    if shape==BELFRY:
        w=pick.randi_range(22,26)
        h=pick.randi_range(24,34)
    if shape==VIADUCT:
        w=pick.randi_range(35,47)
        h=pick.randi_range(14,17)
    var center=Vector2(192,128)
    rooms.append(Rect2(center-Vector2(w,h)*CELL,Vector2(w,h)*CELL*2))
    var flip=1 if pick.randi_range(0,1) else -1
    chamber(i,0,0,w,3)
    oval(i,0,0,pick.randi_range(10,w-6),pick.randi_range(5,8))
    var sites=[Vector2(rooms[i].position.x+88,128)]
    for s in [-1,1]:
        var side=flip*s
        var x=side*pick.randi_range(5,w-9)
        var legs=pick.randi_range(1,mini(3,h/8))
        match shape:
            BELFRY:
                x=pick.randi_range(-5,5)
                legs=pick.randi_range(2,3)
            VIADUCT:
                x=side*pick.randi_range(w/2,w-10)
                oval(i,x,0,9,6)
            FOLD: legs=mini(3,h/8)
            BASIN:
                legs=1
                # The far bank of the ring has a second, dry approach.
                chamber(i,-x,s*(h/2),3,h/2)
                chamber(i,0,s*(h-5),absi(x)+3,3)
            CANOPY:
                oval(i,-x,s*6,7,pick.randi_range(5,9))
            STAIR:
                legs=mini(3,h/8)
                x=-side*pick.randi_range(6,w-8)
        var path=[center+Vector2(x*CELL,0)]
        var row=0
        for leg in range(legs):
            var end=h if leg==legs-1 else pick.randi_range(row+8,h-8*(legs-leg-1))
            var breadth=pick.randi_range(2,4) if profile[i]!=OPEN else 5
            carve(i,Rect2i(12+x-breadth,8+mini(s*row,s*end),breadth*2,end-row))
            # Keep a clear takeoff and landing on either side of each bed.
            var pair=end-row>=15 and depth>1
            var y=pick.randi_range(row+4,end-(10 if pair else 4))
            var kind=pick.randi_range(0,2)
            if (leg+shape+int(s<0))%2: kind+=SPIKES
            pools[i].append({kind=kind,rect=Rect2(192+(x-breadth)*CELL,128+s*y*CELL-8,breadth*32,16)})
            if pair:
                var extra=pick.randi_range(y+5,end-5)
                pools[i].append({kind=(kind+4)%6,rect=Rect2(192+(x-breadth)*CELL,128+s*extra*CELL-8,breadth*32,16)})
            if end==h: break
            row=end
            var next=-signi(x)*pick.randi_range(6,w-8)
            if shape==BELFRY: next=x+(-1 if x>0 else 1)*pick.randi_range(6,11)
            if shape==STAIR: next=clampi(x+side*pick.randi_range(8,14),-w+7,w-7)
            var span=absi(next-x)
            carve(i,Rect2i(12+mini(x,next)-3,8+s*row-3,span+6,6))
            if span>=13 and pick.randi_range(0,3)<depth:
                var cut=mini(x,next)+pick.randi_range(5,span-5)
                pools[i].append({kind=pick.randi_range(0,5),rect=Rect2(192+cut*CELL-8,128+s*row*CELL-48,16,96)})
            oval(i,x,s*row,pick.randi_range(4,7),pick.randi_range(4,6))
            path.append(center+Vector2(x,s*row)*CELL)
            path.append(center+Vector2(next,s*row)*CELL)
            x=next
        # The sanctuary and the door have separate landings in the end hall.
        oval(i,x,s*(h-5),7,5)
        chamber(i,x,s*(h-2),5,2)
        if s<0: sites.append(center+Vector2(x+3.5,s*(h-2))*CELL)
        for to in links[i]:
            var d=grid[to]-grid[i]
            if d.y==s:
                approaches[i][to]=path
                doors[i][to]=center+Vector2(x,s*(h-2))*CELL
            elif d.x==s:
                doors[i][to]=center+Vector2(s*(w-2)*CELL,0)
        var at=center+Vector2(s*(w-12)*CELL,40)
        var bounds=Rect2(at-Vector2(40,80),Vector2(80,80))
        if not pools[i].any(func(pool): return bounds.intersects(pool.rect)):
            props[i].append([4+posmod(layouts[i]+int(s>0),4),at])
    shrines[i]=sites
    food.append(Vector2(144,166))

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
        if i in [0,BOSS]: props[i].append([2,Vector2(x,70)])
        if i==BOSS: props[i].append([1,Vector2(x+side*23,201)])
    if i==BOSS:
        food.append(null)
        return
    # Trim the exterior around the main combat lane. Keep the doorway and
    # shrine approaches clear even in the narrowest part of a ravine.
    if i!=0:
        for cell in cells[i].keys():
            var dx=absf(cell.x-11.5)
            var dy=absf(cell.y-7.5)
            if dx<7 or dy<3: continue
            var trim=false
            match profile[i]:
                OPEN: trim=dx/w*dx/w+dy/h*dy/h>1.22
                RAVINE: trim=dx>7+maxf(0,8-dy)*3.8
                THICKET: trim=dy>10 and dx>10+posmod(cell.y*3+i,6)
            if trim: cells[i].erase(cell)
    # Rock outcrops and islands break up the space between crossings.
    for sx in [-1,1]:
        for sy in [-1,1]:
            var shape=profile[i]
            if shape==OPEN and sx*sy==1: continue
            var size=[Vector2i(5,2),Vector2i(2,4),Vector2i(4,3),Vector2i(3,2)][style]
            var offset=Vector2i(6+int(sx==sy)*3,4+int(style==3))
            if i==0: size=Vector2i(2,1)
            elif style==1 and sy>0: size=Vector2i(5,2)
            if shape==OPEN:
                size=Vector2i(3,2)
                offset=Vector2i(w/2,5)
            elif shape==RAVINE:
                size=Vector2i(4,3)
                offset=Vector2i(6,5)
            elif shape==THICKET:
                size=Vector2i(4+int(sx==sy),3)
                offset=Vector2i(6+int(sy>0),3+int(sx==sy))
            var at=Vector2i(12,8)+Vector2i(sx,sy)*offset
            if sx<0: at.x-=size.x-1
            if sy<0: at.y-=size.y-1
            for x in range(at.x,at.x+size.x):
                for y in range(at.y,at.y+size.y):
                    cells[i].erase(Vector2i(x,y))
            # The top of the last wall tile is the visible moss line.
            var base=Vector2(at*16)+Vector2(size.x*8,(size.y-1)*16)
            props[i].append([4+style if sy<0 else style%2,base])
            if shape==OPEN or shape==RAVINE:
                props[i].append([2,Vector2(192+sx*(w-5)*16,128+sy*40)])
            elif shape==THICKET:
                # Short staggered pillars leave distinct weaving lanes.
                for n in range(2):
                    var col=12+sx*(14+n*6)
                    var row=8+sy*(4+posmod(i+n+int(sx==sy),3))
                    for a in range(-1,2):
                        for b in range(-1,2): cells[i].erase(Vector2i(col+a,row+b))
                    props[i].append([2 if n else 4+posmod(style+sx,4),Vector2(col*16+8,(row+1)*16)])
            elif i!=0:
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
