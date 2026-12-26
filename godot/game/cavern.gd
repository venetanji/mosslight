extends RefCounted

const VIEW=Vector2(640,360)

# Both projections use the same graph. Coordinates within each room are local.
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
var entrance=-1
var legacy:bool
var dimensions:Vector2i
var ascent:int
var summit_exit:int
var order=[]
var boss_kind:int
var vault:int
var champions=[]
var rivals={}
const RIVALS=["","Squallwing","Brambletusk","Mirebell"]
const RIVAL_SPECIES=[-1,8,13,11]
var locks={} # Destination room -> form needed on first entry.
var traps={}
enum { CLEAN, RUSH, PARRY }
var trials={}
var grid=[]
var links=[]
var path=[]
var doors=[]
var ladders=[]
var terraces=[]
var shrines=[]
var pools=[]
var shafts={}
var arena_vines=Rect2()
var rails={}
var fragile={}
const CRUMBLE_TIME=1.0
const REFORM_TIME=2.0
var ridges={}
# A cell is solid unless the generator excavated it. Rows start at FLOOR_Y.
const CELL=16
const BODY=Vector2(6,16)
const SIDE_MARGIN=12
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
var routes={}
var inscriptions={}
var west
const Graph=preload("res://game/route_graph.gd")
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
    if west and room in west.hollows: return biomes[west.hollows.find(room)]
    if west and room>=west.first: return west.biome(room)
    var j=path.find(room)
    if j<0: return biomes[3]
    return biomes[mini(2,floori(3.0*j/path.size()))]

# Read-only location data for map clients. Keep discovery and lock
# state in Run, which can differ between visits to the same seeded floor.
func landmark(room):
    if room in west.hollows:
        return ["Lantern crossing","North bell","South bell","Votive kiln"][west.hollows.find(room)]
    return west.landmark(room)

func site_info(room):
    var marker={label="",role="room",biome=region(room),form=locks.get(room,-1)}
    if room==path[2]: marker.role="market"
    if room==BOSS: marker.role="guardian"
    if west and room>=west.first:
        marker.label=landmark(room)
        if room==west.fork: marker.role="fork"
        elif room==west.spring: marker.role="heal"
        elif room==west.outpost: marker.role="market"
        elif room==west.challenge: marker.role="trial"
        elif room in west.shortcut: marker.role="shortcut"
        elif room in west.prizes: marker.role="nova" if west.prizes[room]==0 else "flurry"
    return marker

func roll(lo,hi):
    return rng.randi_range(lo,hi)

static func room_count(depth,classic=false):
    return 9 if classic else 10+2*depth

static func entrance_for(number):
    return posmod(hash(Vector2i(number,7919)),6)

func _init(world_seed,depth,overhead,classic=false,regional=false,districts=false,shuffled=false,lanterns=false):
    legacy=classic
    stage=depth
    biomes=Regions.deal(world_seed,stage,shuffled)
    if shuffled and stage==1:
        entrance=entrance_for(world_seed)
    # Retain the three established family tiers for drops and form seals.
    depth=mini(3,stage)
    top=overhead
    spike_end=SPIKE_X+160+48*(depth-1)
    rng.seed=world_seed+stage*113
    maze()
    plan_progression(world_seed,depth)
    if not legacy:
        connect_branches(world_seed)
        deal_trials(world_seed)
        champions.append(vault)
        # Space the remaining crowns along the route after the market.
        for i in range(1,stage):
            champions.append(path[2+roundi(float(i)*(path.size()-4)/(stage-1))])
    if regional and stage<=3 and boss_kind==1:
        west=preload("res://game/western_spring.gd").new()
        west.attach(self,world_seed)
    elif districts:
        west=preload("res://game/district.gd").new()
        west.attach(self,world_seed)
    if lanterns: west.extend(self)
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
    var original_state=rng.state
    for room in range(grid.size()):
        if west and room==west.first:
            original_state=rng.state
            rng.seed=world_seed*6721+stage
        if room==BOSS:
            layouts.append(0)
            continue
        var step=path.find(room)
        var layout=(room+style)%4
        layouts.append(layout)
        var kind=families[step] if step in [0,1,2] else roll(1,3)
        var roster=Regions.ROSTERS[region(room)]
        var resident=roster.find(0)+1
        if room==0: kind=resident
        var count=2+depth
        if room==0: count=depth
        if west and room>=west.first: count=2 if room!=west.spring else 3
        if west and room in west.hollows: count=3
        if count==3 and room in champions: kind=resident%3+1
        for slot in range(count):
            var family=(kind-1+slot)%3+1
            var elite=room in champions and slot==count-1
            if elite: family=resident
            add_foe(room,family,depth,slot,count,elite)
    if west: rng.state=original_state
    add_foe(BOSS,boss_kind,depth,0,1)
    if not legacy: deal_rivals(world_seed)
    # Deal all four scenery densities independently of terrain.
    profile.resize(grid.size())
    profile.fill(CASCADE)
    var bag=[OPEN,RAVINE,CASCADE,THICKET]
    var shape_rng=RandomNumberGenerator.new()
    shape_rng.seed=world_seed*71+stage*509
    var sequence=path.slice(1,-1)
    for i in range(1,grid.size()):
        if i==BOSS: continue
        if i not in sequence: sequence.append(i)
    var previous=-1
    for i in sequence:
        if bag.is_empty(): bag=[OPEN,RAVINE,CASCADE,THICKET]
        var choice=shape_rng.randi_range(0,bag.size()-1)
        if bag[choice]==previous: choice=(choice+1)%bag.size()
        profile[i]=bag.pop_at(choice)
        previous=profile[i]
    var terrain_seed=world_seed+maxi(0,stage-3)*104729
    for i in range(grid.size()):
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
        else: make_chamber(i,depth,terrain_seed,shuffled and i in [ascent,passage])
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
        if f.room==0 and entrance>=0:
            left=276+16*(entrance%3) if top else STARTS[entrance].foe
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

# The two recipes share progression, encounters and hazard budgets. The
# original generator remains the fallback if no graph fits the room.
func compose_routes(number):
    for r in range(1,grid.size()):
        if r in [BOSS,path[2],ascent,passage]: continue
        var count=foes.filter(func(f): return f.room==r).size()
        for attempt in Graph.ATTEMPTS:
            var plan=Graph.new()
            plan.floor_y=FLOOR_Y
            if not plan.generate(number,stage,r,links[r].size(),count,attempt): continue
            # Reject a branch that would trigger a shift instead of a door.
            if plan.shrines.any(func(id): return id in plan.portals): continue
            plan.carve(self,r,true)
            routes[r]=plan
            break
    if west and west.seal==1 and not top and west.fork in routes:
        # The west shortcut starts on the actual Duskwing air-jump cache.
        doors[west.fork][west.shortcut.front()]=ridges[west.fork].roost.position+Vector2(48,0)

# Matching shrine indices connect authored landmarks, never raw screen pixels.
func traversal(i):
    if i==BOSS:
        shrines[i]=[Vector2(154,128 if top else FLOOR_Y)]
        return
    if top:
        var far=SHORES[entrance].shrine if entrance>=0 else Vector2(351,128)
        shrines[i]=[Vector2(64,128),far]
        return
    if i==0 and entrance>=0: return # The bank and shelf define the two landings.
    shrines[i]=[Vector2(78 if i==0 else 376,FLOOR_Y),Vector2(shafts[i].front().position.x+8,BASE)]

func link_gallery(i,depth,number):
    if not top:
        # Keep a separate landing for an ordinary north door, if present.
        for to in doors[i]:
            if doors[i][to]==ridges[i].perch: doors[i][to]=Vector2(shafts[i].front().end.x+47,shafts[i].front().position.y)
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

static func guardian_order(world_seed):
    var plan=RandomNumberGenerator.new()
    plan.seed=world_seed
    var bag=[1,2,3]
    var result=[]
    for j in range(3):
        result.append(bag.pop_at(plan.randi_range(0,bag.size()-1)))
    return result

func plan_progression(world_seed,depth):
    # Separate streams keep the order independent of room geometry and view.
    order=guardian_order(world_seed)
    boss_kind=order[depth-1] if stage<=3 else stage-3
    var plan=RandomNumberGenerator.new()
    plan.seed=world_seed+stage*529
    var index=1+posmod(world_seed+stage*7,path.size()-3)
    passage=path[index]
    beyond=path[index+1]
    var climbs=path.slice(1,-1)
    climbs.erase(passage)
    ascent=climbs[posmod(world_seed*13+stage,climbs.size())]
    summit_exit=path[path.find(ascent)+1]
    var leaves=[]
    for i in range(1,grid.size()):
        if i==BOSS: continue
        if i not in path and links[i].size()==1: leaves.append(i)
    vault=leaves[plan.randi_range(0,leaves.size()-1)]
    locks[vault]=boss_kind
    # Only earlier floors can gate the main route. Place one seal per
    # earned form, never on the arena or the starting room.
    var candidates=path.slice(1,path.size()-1)
    for j in range(depth-1):
        var dest=candidates.pop_at(plan.randi_range(0,candidates.size()-1))
        locks[dest]=order[j]
    for i in range(1,grid.size()):
        if i==BOSS: continue
        if i!=vault and i not in path and plan.randi_range(0,1):
            locks[i]=order[plan.randi_range(0,depth-1)]
        if i==path[2] or i==vault or plan.randi_range(0,2)==0:
            var x=plan.randi_range(348,378)
            var phase=plan.randf_range(0,TAU)
            traps[i]={x=x,phase=phase,speed=1.65+depth*.23}

func thorn(room,clock):
    var trap=traps[room]
    var t=clock*trap.speed+trap.phase
    if top: return Vector2(trap.x-26,trap.get("y",128)+sin(t)*72)
    return Vector2(trap.x,ground_y(room,trap.x)-61+sin(t)*47)

func thorns(room,clock):
    var balls=[]
    if room in traps: balls.append(thorn(room,clock))
    for rail in rails.get(room,[]):
        balls.append(rail.center+Vector2(rail.span*sin(clock*rail.speed+rail.phase),0))
    return balls

func maze():
    var count=room_count(stage,legacy)
    var rows=3 if count<=15 else 4
    dimensions=Vector2i(ceili(float(count)/rows),rows)
    var minimum=5 if legacy else 5+stage
    # Grow from the west. The arena must be a distant leaf, with both
    # climb and descent along its route and room for optional branches.
    while true:
        grid=[Vector2i(0,1 if legacy else roll(1,rows-2))]
        var parent=[-1]
        var distance=[0]
        var far=0
        while grid.size()<count:
            var edges=[]
            for i in range(grid.size()):
                for d in DIRECTIONS:
                    var to=grid[i]+d
                    if to.x in range(dimensions.x) and to.y in range(rows) and to not in grid:
                        edges.append([i,to])
            var edge=edges[roll(0,edges.size()-1)]
            parent.append(edge[0])
            grid.append(edge[1])
            distance.append(distance[edge[0]]+1)
            if distance.back()>distance[far]: far=grid.size()-1
        if distance[far]<minimum: continue
        # Swap both ends of each edge before tracing the main route. Room
        # eight can itself have children on a floor with more than nine rooms.
        var ids=range(count)
        ids[BOSS]=far
        ids[far]=BOSS
        var original=grid[BOSS]
        grid[BOSS]=grid[far]
        grid[far]=original
        links=[]
        for i in range(count): links.append([])
        for i in range(1,count):
            var a=ids[i]
            var b=ids[parent[i]]
            links[a].append(b)
            links[b].append(a)
        if not links.any(func(neighbors): return neighbors.size()>=3): continue
        path=[BOSS]
        var node=far
        var north=false
        var south=false
        while node:
            node=parent[node]
            var dy=grid[path[0]].y-grid[ids[node]].y
            north=north or dy<0
            south=south or dy>0
            path.push_front(ids[node])
        if north and south and (legacy or count-path.size()>=3): return

func deal_trials(number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*109+stage*599
    # Two main encounters after the shop, plus a reason to take a detour.
    var road=path.slice(3,-1)
    var branches=range(grid.size()).filter(func(i): return i not in path and i!=vault)
    var deck=[CLEAN,RUSH,PARRY]
    for sites in [road,branches,road]:
        var room=sites.pop_at(pick.randi_range(0,sites.size()-1))
        trials[room]=deck.pop_at(pick.randi_range(0,deck.size()-1))

func connect_branches(number):
    # Attach detours to their own stretch of the main road. No loop can
    # skip a shrine crossing, a form seal, the merchant or the arena.
    var anchor={}
    var queue=path.duplicate()
    for i in path: anchor[i]=path.find(i)
    for i in queue:
        for j in links[i]:
            if j not in anchor:
                anchor[j]=anchor[i]
                queue.append(j)
    var options=[]
    for i in range(1,grid.size()):
        if i in [BOSS,vault]: continue
        for j in range(1,i):
            if j in [BOSS,vault] or j in links[i] or grid[i]-grid[j] not in DIRECTIONS: continue
            var lo=mini(anchor[i],anchor[j])
            var hi=maxi(anchor[i],anchor[j])
            if hi-lo>1: continue
            if hi!=lo and (path[lo] in [ascent,passage] or path[hi] in locks): continue
            options.append([i,j])
    var pick=RandomNumberGenerator.new()
    pick.seed=number*377+stage*103
    for n in range(mini(options.size(),1+stage/2)):
        var pair=options.pop_at(pick.randi_range(0,options.size()-1))
        links[pair[0]].append(pair[1])
        links[pair[1]].append(pair[0])

# Promote existing slots so neither the terrain RNG nor saved kill IDs move.
# Prefer detours directly off the route, especially ones without a form seal.
func deal_rivals(number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*1013+stage*17
    var choices=[]
    for room in range(1,room_count(stage)):
        if room in path or room==vault: continue
        var direct=links[room].any(func(other): return other in path)
        var priority=int(direct)*4+int(room not in locks)*2+int(room not in trials)
        choices.append([room,priority+pick.randf()*.9])
    choices.sort_custom(func(a,b): return a[1]>b[1])
    var first=posmod(number+stage,3)
    for i in 2:
        var room=choices[i][0]
        var kind=1+(first+i)%3
        for f in foes:
            if f.room!=room or f.kind!=kind: continue
            f.rival=RIVALS[kind]
            f.native=RIVAL_SPECIES[kind]
            f.elite=true
            f.scale=1.4
            f.hp=[14,20,28,39,50][stage-1]
            f.max_hp=f.hp
            rivals[room]=f.rival
            break

func add_foe(room,kind,depth,slot,count,elite=false):
    var boss=room==BOSS
    var size_index=roll(0,2)
    var hp=[7,8,8,12,15][stage-1]+size_index
    if elite: hp=[16,24,32,48,60][stage-1]
    var home=Vector2(268,128 if top else FLOOR_Y)
    var guardian=stage if boss and stage>3 else kind
    var native=-1
    var variant=false
    var skin=depth-1
    if boss:
        native=Regions.GUARDIANS[guardian]
        hp=[24,36,54,72,104][stage-1]
    else:
        # Preserve the terrain RNG stream and saved foe indices.
        roll(0,2)
        var biome=region(room)
        var member=Regions.ROSTERS[biome][kind-1]
        if member==0: native=biome
        variant=member>3
        skin=biome%3
    foes.append({native=native,guardian=guardian,elite=elite,
        mark=home,hits=0,kind=kind,slot=slot,count=count,variant=variant,rank=0,
        sprite=kind+3 if variant else kind,skin=skin,stages=[2,2,3,3,4][stage-1] if boss else 1,
        room=room,scale=1.8 if boss else 1.4 if elite else [.8,1.0,1.2][size_index],
        boss=boss,hp=hp,max_hp=hp,home=home,pos=home,flash=0.0,recoil=Vector2.ZERO,
        clock=0.0,cool=slot*.26,state="idle",aim=Vector2.LEFT,travel_cd=0.0,
        phase=0.0,pattern="",combo=[],wind=0.0,stun=0.0,turn=0,
        feedback="",effectiveness=0,feedback_time=0.0,contacts=[]})

func spawn(room):
    if room==0 and entrance>=0 and not top: return footing(0,STARTS[entrance].spawn)
    if room in routes: return doors[room].values()[0]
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

# A bank ends at the given tile column, at a height relative to the spike
# runway. Keep each step within a basic slime jump in either direction.
# Shelves are listed in climbing order, ending at the mouth of the root shaft.
const STARTS=[
    # Drop from a high ledge into a shallow cut.
    {banks=[[10,3],[17,0],[26,-2]],spawn=96,foe=442,shaft=48,
        steps=[Rect2(16,72,128,25)],west=32,south=234,east=504,mark=344,lamp=184},
    # Scramble onto a central mesa. The west fork is above the start.
    {banks=[[11,0],[20,3],[27,1]],spawn=112,foe=448,shaft=208,
        steps=[Rect2(176,72,128,25)],west=40,south=240,east=504,mark=376,lamp=148,
        balcony=Rect2(0,120,80,25)},
    # Climb out of the basin by reversing direction at each shelf.
    {banks=[[5,0],[17,-3],[25,0],[32,2]],spawn=160,foe=390,shaft=80,
        steps=[Rect2(144,176,80,25),Rect2(64,120,80,25),Rect2(96,64,112,25)],
        west=36,south=240,east=478,mark=336,lamp=424},
    # Cross the high bridge or drop to the arch below it.
    {banks=[[9,0],[17,-3],[25,-1]],spawn=84,foe=430,shaft=272,
        steps=[Rect2(128,120,176,25),Rect2(256,64,112,25)],
        west=32,south=208,east=504,mark=336,lamp=478},
    # A high island with a lower route in each direction.
    {banks=[[7,0],[15,3],[24,0],[32,-2]],spawn=178,foe=406,shaft=144,
        steps=[Rect2(112,72,112,25)],west=32,south=448,east=488,mark=312,lamp=82,
        balcony=Rect2(400,152,96,25)},
    # Ascend a staircase of solid rock to the upper shrine.
    {banks=[[10,0],[16,2],[23,4],[31,2]],spawn=112,foe=342,shaft=272,
        steps=[Rect2(240,56,128,25)],west=32,south=208,east=524,mark=432,lamp=274}
]

func starter_floor(width):
    var plan=STARTS[entrance]
    var bed=[]
    for bank in plan.banks:
        while bed.size()<bank[0]: bed.append(bank[1])
    while bed.size()<width/CELL: bed.append(0)
    floors[0]=bed
    rooms[0].end.y-=bed.min()*CELL
    ladders[0]=plan.steps.duplicate()
    if plan.has("balcony"): terraces[0].append(plan.balcony)
    var summit=plan.steps.back()
    var shrine_x=plan.shaft+16
    shrines[0]=[spawn(0)+Vector2(12,0),Vector2(shrine_x,summit.position.y)]
    food[0]=Vector2(shrine_x+50,summit.position.y-11)
    props[0]=[[4+layouts[0],footing(0,plan.mark)],[2,footing(0,plan.lamp)]]

func starter_door(d):
    var plan=STARTS[entrance]
    var x=plan.west if d.x<0 else plan.east if d.x>0 else plan.south
    if plan.has("balcony") and x==plan.balcony.get_center().x:
        return Vector2(x,plan.balcony.position.y)
    return footing(0,x)

func make_ledge(i,depth,number):
    var style=layouts[i]
    var pick=RandomNumberGenerator.new()
    pick.seed=number*193+depth*37+i
    var shape=profile[i]
    var width=400 if i==BOSS else 1088 if i==0 else CELL*pick.randi_range(72,103)
    # Move the whole climb together so the upper jumps retain their lengths.
    var opening=i==0 and entrance>=0
    var shift=STARTS[entrance].shaft-48 if opening else 0
    width+=shift
    rooms.append(Rect2(0,-616,width,FLOOR_Y+616))
    if opening:
        food.append(null)
        starter_floor(width)
    var height=192+32*(depth-1)+(0 if i==0 else pick.randi_range(0,4)*16)
    var y=BASE-height
    var plan=["run","spikes"]
    if i!=0 and pick.randi_range(0,1): plan.reverse()
    var gap=144 if i==0 else 144+16*pick.randi_range(0,2)
    var runway=112
    var far=width-224
    var trench=far-shift-240-(gap+runway)
    if trench-(gap+runway)>=352 and shape!=RAVINE:
        plan.insert(pick.randi_range(0,2),"run")
        trench-=gap+runway
    # Spend surplus trench width on an offset climb. Preserve both the
    # minimum rebound distance and a full runway on either bank.
    var offset=shift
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
        if opening and (x<offset+48 or x>=offset+128) and x<480:
            ceiling=8-16*posmod(x/96+entrance,3)
        if i==BOSS: ceiling-=64
        for col in range(x,mini(x+32,width),CELL):
            dig(i,col,ceiling,col+CELL,ground_y(i,col))
    if i==BOSS:
        # At an outer boundary the player stops before the first solid cell.
        # Put the vine faces at the sides of the body, clear of the floor.
        var inset=SIDE_MARGIN-BODY.x
        arena_vines=Rect2(inset,-CELL/2,width-2*inset,FLOOR_Y-CELL/2)
        # Keep the approach and the guardian's windup clear of flare.
        props[i]=[[2,Vector2(29,FLOOR_Y)],[2,Vector2(width-29,FLOOR_Y)]]
        food.append(null)
        return
    var east=512 if i==0 else width
    var reverse=offset>=112 and shape==RAVINE
    if not opening:
        props[i]=[[2,Vector2(217 if i==0 else 75,FLOOR_Y)],[0,Vector2(326,FLOOR_Y)],
            [4+style,Vector2(147,FLOOR_Y)],[2,Vector2(433,FLOOR_Y)]]
        if i!=0 or not links[i].any(func(to): return grid[to].y>grid[i].y):
            props[i].append([1,Vector2(266,FLOOR_Y)])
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
    shafts[i]=[Rect2(offset+48,y,80,24-y)]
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
        var floor_y=shafts[i].front().position.y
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
        if d.y<0: doors[i][to]=perch
        elif opening: doors[i][to]=starter_door(d)
        else: doors[i][to]=Vector2(floor_x,FLOOR_Y)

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

func grow_bed(width,shape,pick):
    var bed=[]
    var h=0
    var span=pick.randi_range(10,15)
    while bed.size()<width:
        for j in range(mini(width-bed.size(),span)):
            bed.append(h)
        var rise=pick.randi_range(1,3)
        if shape==OPEN:
            # Low cuts between long, level banks below the viaduct.
            rise=-rise if h==0 else -h
        elif h>=5 or (h> -5 and pick.randi_range(0,1)): rise=-rise
        h+=rise
        span=pick.randi_range(5,14)
        if rise<0 and pick.randi_range(0,1): span=pick.randi_range(3,5)
        if shape==OPEN: span=pick.randi_range(11,17) if h==0 else pick.randi_range(3,6)
        if shape==CASCADE: span=pick.randi_range(4,8)
        if width-bed.size()-span<5: span=width-bed.size()
    return bed

# Grow from a bank with enough horizontal space to leave it. Reject a
# landing if it cuts into the bed or crowds an earlier switchback.
func grow_route(bed,depth,shape,pick):
    var width=bed.size()
    var x=pick.randi_range(6,width-6)
    var direction=1 if x<width/2 else -1
    var steps=[Vector2i(x,bed[x]+3)]
    var run=0
    for j in range(pick.randi_range(6,13)+depth):
        var stride=pick.randi_range(5,8) if shape==THICKET else pick.randi_range(6,9)
        if x+direction*stride<5 or x+direction*stride>width-5 or (run>=2 and pick.randf()<.28):
            direction=-direction
            run=0
        x+=stride*direction
        var rise=pick.randi_range(3,4)
        if shape==CASCADE and run>=2 and j>=3 and pick.randf()<.65:
            rise=pick.randi_range(-2,1)
        if legacy and run>=2 and j>=3 and pick.randf()<.32: rise=pick.randi_range(-2,2)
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

# Launch from a broad bank and use the full width for sprint jumps. In a
# ravine the ascent doubles back every one or two jumps over the same cut.
func high_route(bed,shape,pick):
    var edge=bed.size()-5
    var x=pick.randi_range(5,9)
    if shape==RAVINE:
        x=5
        for col in range(6,edge+1):
            if bed[col-1]==bed[col] and bed[col]>=bed[x]: x=col
    elif pick.randi_range(0,1):
        x=edge
        while bed[x]!=0 or bed[x-1]!=0: x-=1
    var steps=[Vector2i(x,bed[x]+3)]
    var direction=1 if x<bed.size()/2 else -1
    var count=pick.randi_range(8,11)+stage
    for j in range(count):
        var stride=pick.randi_range(9,10) if shape==OPEN else pick.randi_range(6,8)
        var dest=x+stride*direction
        if dest<5 or dest>edge:
            if shape==OPEN: break
            direction=-direction
            dest=x+stride*direction
        x=dest
        var rise=pick.randi_range(2,3) if shape==OPEN else pick.randi_range(3,4)
        steps.append(Vector2i(x,steps.back().y+rise))
        if shape==RAVINE and pick.randf()<.76: direction=-direction
    # The drop chute straddles the centre line between two ground tiles.
    if bed[x-1]!=bed[x]:
        steps[-1].x-=signi(x-steps[-2].x)
    return steps

# Cut connecting tunnels out of solid stone. Keep the entire ascent arc
# clear above the higher end and space below for one-way drops. Disjoint
# tunnels leave solid ribs between the combat lane and upper passages.
func tunnel(i,a,b,pick):
    var high=maxi(a.y,b.y)+pick.randi_range(7,10)
    var low=mini(a.y,b.y)-pick.randi_range(2,4)
    for col in range(mini(a.x,b.x)-5,maxi(a.x,b.x)+5):
        dig(i,col*CELL,FLOOR_Y-high*CELL,(col+1)*CELL,FLOOR_Y-maxi(low,floors[i][col])*CELL)

# Replace the upper shelf run with vine walls and a solid exit lip. A
# switchback starts over the landing, so missing it costs only that climb.
func vine_climb(i,launch,width,pick):
    shafts[i]=[]
    var count=2 if stage>=(3 if i==ascent else 4) else 1
    var direction=1 if launch.x<width/2 else -1
    var start=launch
    for leg in count:
        var span=pick.randi_range(4,5)*CELL
        var rise=(11+mini(stage,4)+pick.randi_range(0,2))*CELL
        var x=int(start.x)-32
        var y=int(start.y)-rise
        var lip=x+span if direction>0 else x
        var mouth=int(start.y)-48
        shafts[i].append(Rect2(x,y,span,mouth-y))
        # The lower platform tunnels have generous headroom. Close their
        # surplus air beside the shaft to give both faces continuous grip.
        for edge in [x-32,x+span]:
            for col in [edge,edge+CELL]:
                for row in range(y,mouth,CELL):
                    cells[i].erase(cell_at(Vector2(col,row)))
        dig(i,x,y,x+span,mouth)
        var last=leg==count-1
        var reach=192
        var left=x if direction>0 else lip-reach
        var right=lip+reach if direction>0 else x+span
        dig(i,left,y-(256 if last else 112),right,y)
        if last:
            var perch=Vector2(lip+direction*48,y)
            var roost=Rect2(lip+direction*124-48,y-112,96,25)
            return {perch=perch,roost=roost}
        # Mark the turn and leave enough headroom to clear the first lip.
        props[i].append([2,Vector2(lip+direction*48,y)])
        start=Vector2(lip+direction*128,y)
        direction=-direction

# The first full jump rises 81 px. Leave one clean grip, then sweep
# below the second grip so the player can read the timing from the bank.
func climb_hazards(i):
    var steps=ladders[i]
    var brittle=[]
    for j in range(steps.size()-2,1,-2):
        brittle.append(steps[j])
    if brittle: fragile[i]=brittle
    if stage<2: return
    # The third grip can just crest a 240 px climb. Put that grip
    # on the exit side even in the widest shafts.
    var exit_x=shafts[i][1].get_center().x if shafts[i].size()>1 else ridges[i].perch.x
    var side=signf(shafts[i].front().get_center().x-exit_x)
    for shaft in shafts[i]:
        var x=shaft.position.x if side<0 else shaft.end.x-11
        var teeth=Rect2(x,shaft.end.y-40,11,32)
        ridges[i].hazards.append({rect=teeth,side=side,down=true,vine=false})
        if stage>=3:
            if i not in rails: rails[i]=[]
            var center=Vector2(shaft.get_center().x,shaft.end.y-96)
            rails[i].append({center=center,span=shaft.size.x/2-10,
                phase=side*PI/2,speed=1.9+(stage-3)*.25})
        side=-side

func make_chamber(i,depth,number,vines=false):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*317+depth*79+i
    # Legacy saves replay the original, profile-independent random stream.
    var shape=-1 if legacy else profile[i]
    var width=pick.randi_range(48,108) if legacy else pick.randi_range([88,50,70,60][shape],[114,72,104,94][shape])
    var bed=grow_bed(width,shape,pick)
    var steps=[]
    if shape in [OPEN,RAVINE]:
        steps=high_route(bed,shape,pick)
    else:
        for attempt in range(12 if legacy else 32):
            steps=grow_route(bed,depth,shape,pick)
            if not steps.is_empty(): break
    if steps.is_empty():
        # Keep the generated banks even when a winding ascent won't fit.
        fallbacks+=1
        if legacy:
            bed.fill(0)
            for j in range(7): steps.append(Vector2i(5+j*6,3+j*3))
        else: steps=high_route(bed,RAVINE,pick)
    if vines:
        # Keep the first shrine and a short approach. End at a local high
        # point so the shaft can't cut across an earlier landing.
        var last=2
        for j in range(3,mini(steps.size(),pick.randi_range(4,7))):
            if steps[j].y>steps[last].y: last=j
        steps.resize(last+1)
    floors[i]=bed
    var vault=9
    for col in range(width):
        if col%5==0: vault=pick.randi_range(14,19) if shape==OPEN else pick.randi_range(8,15)
        var crown=bed.slice(maxi(0,col-3),col+4).max()+vault
        dig(i,col*CELL,FLOOR_Y-crown*CELL,(col+1)*CELL,ground_y(i,col*CELL))
    for j in range(steps.size()):
        var p=steps[j]
        var tiles=9
        if j!=1 and j!=steps.size()-1:
            tiles=pick.randi_range(4,7) if legacy else pick.randi_range([6,4,4,4][shape],[8,5,6,7][shape])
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
    var roost
    if vines:
        var summit_route=vine_climb(i,perch,width*CELL,pick)
        perch=summit_route.perch
        roost=summit_route.roost
    else:
        var side=1 if summit.x<width/2 else -1
        var wing=summit+Vector2i(side*pick.randi_range(5,10),pick.randi_range(6,8))
        tunnel(i,summit,wing,pick)
        roost=Rect2(wing.x*CELL-48,FLOOR_Y-wing.y*CELL,96,25)
    terraces[i].append(roost)
    var drop=shafts[i].front().end.y if vines else perch.y
    for col in range(summit.x-2,summit.x+2):
        dig(i,col*CELL,drop,(col+1)*CELL,ground_y(i,col*CELL))
    var ceiling=roost.position.y-160
    rooms.append(Rect2(0,ceiling,width*CELL,FLOOR_Y-bed.min()*CELL-ceiling))
    # Hang a patch from an outside wall, clear of the launch and drop lanes.
    var edge=0 if pick.randi_range(0,1) else width-1
    var lip=ground_y(i,edge*CELL)
    while not rock(i,Vector2(edge*CELL,lip-1)): lip-=CELL
    var patch={rect=Rect2(edge*CELL,lip,16,32),down=true,vine=pick.randi_range(0,1)==1}
    ridges[i]={ledges=[],spans=[],teeth=Rect2(),roost=roost,perch=perch,hazards=[patch]}
    if vines: climb_hazards(i)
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
        if ledge in fragile.get(i,[]): continue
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
    if room==0 and entrance>=0: return SHORES[entrance].pond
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
    var shape=-1 if legacy else profile[i]
    var left=int(bounds.position.x/CELL)+7
    var right=int(bounds.end.x/CELL)-7
    var x=pick.randi_range(left,right)
    var crossings=1
    if shape==CASCADE: crossings=2+int(stage>=4)
    elif shape==RAVINE and stage>=3: crossings=2
    if shape==THICKET: x=pick.randi_range(left,0) if side<0 else pick.randi_range(24,right)
    var route=bank_path(i,x*CELL)
    var end=int((bounds.position.y if side<0 else bounds.end.y)/CELL)-side*4
    var neck=end-side*(pick.randi_range(9,12)+8*(crossings-1))
    var last=route.back()
    var turn=1 if x<12 else -1
    while (neck-last.y/CELL)*side>6:
        if shape==RAVINE:
            x=clampi(x+turn*pick.randi_range(9,15),left,right)
            turn=-turn
        else:
            var spread=3 if shape==THICKET else 10
            x=clampi(x+pick.randi_range(-spread,spread),left,right)
        var y=last.y/CELL+side*pick.randi_range(5,6)
        var p=Vector2(x,roundf(y))*CELL
        channel(i,last,p,pick.randf_range(2.4,4.1) if legacy else [4.2,2.0,3.0,2.6][shape],pick)
        hollow(i,p,pick.randf_range(4,7) if legacy else [7,3,5,4][shape]+pick.randf(),pick)
        route.append(p)
        last=p
    x=clampi(x+pick.randi_range(-7,7),left,right)
    var fork=Vector2(x,neck)*CELL
    channel(i,last,fork,3,pick)
    route.append(fork)
    if shape==THICKET:
        # A second bank joins the fork from the opposite end. Keep the
        # long return route beyond the combat lane so it wraps a rock island.
        var other=pick.randi_range(24,right) if side<0 else pick.randi_range(left,0)
        var elbow=Vector2(other,neck-side*pick.randi_range(0,2))*CELL
        channel(i,fork,elbow,2.6,pick)
        channel(i,elbow,Vector2(elbow.x,lane_y(i,elbow.x)),2.6,pick)
        hollow(i,elbow,5,pick)
    elif (legacy or shape==OPEN) and pick.randf()<.72:
        var other=pick.randi_range(left,right)
        var elbow=Vector2(other,neck-side*pick.randi_range(0,4))*CELL
        channel(i,fork,elbow,2.4,pick)
        if absf(elbow.x-route.front().x)>CELL*10:
            channel(i,elbow,Vector2(elbow.x,lane_y(i,elbow.x)),2.7,pick)
        else:
            hollow(i,elbow,5,pick)
    # Line up each jump on dry ground, so even the starting hop clears
    # the bed in both directions. Alternate raised teeth and liquid.
    var far=fork
    for j in range(crossings):
        if j>0:
            x=clampi(x+pick.randi_range(-8,8),left,right)
            var landing=Vector2(x,neck+side*8*j)*CELL
            channel(i,far,landing,2.5,pick)
            route.append(landing)
            far=landing
        var crossing=neck+side*(4+8*j)
        var bank=Vector2(x,crossing+side*3)*CELL
        var half=pick.randi_range(2,5-depth)
        channel(i,far,bank,half,pick)
        route.append(bank)
        far=bank
        var raised=(side>0)!=(j%2==1)
        var kind=SPIKES if raised else 0
        if not legacy: kind+=pick.randi_range(0,2)
        pools[i].append({kind=kind,rect=Rect2((x-half)*CELL,crossing*CELL-8,half*CELL*2,16)})
    var bend=clampi(x+pick.randi_range(-11,11),left,right)
    var door=Vector2(bend,end)*CELL
    channel(i,far,door,3,pick)
    hollow(i,door,pick.randf_range(4.5,6.5),pick)
    if legacy: pools[i][-1].kind+=pick.randi_range(0,2)
    if side<0:
        shrine_paths[i]=route+[door]
        var site=door+Vector2(56,0)
        # The narrowest landing has only four tiles on the door's right.
        # Keep the rim and the shift destination together on clear floor.
        for y in [-4,4]:
            if Vector2i(((site+Vector2(17,y))/CELL).floor()) not in cells[i]:
                site.x-=11
                break
        shrines[i].append(site)
    for to in links[i]:
        if grid[to].y-grid[i].y==side:
            approaches[i][to]=route
            doors[i][to]=door

func make_wings(i,depth,number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*353+depth*53+i
    var shape=-1 if legacy else profile[i]
    var w=pick.randi_range(23,39) if legacy else pick.randi_range([32,23,26,31][shape],[41,28,35,39][shape])
    var extent=[25,36,35+8*int(stage>=4),33][shape]
    var north=pick.randi_range(24,33) if legacy else extent+pick.randi_range(0,7)
    var south=pick.randi_range(24,33) if legacy else extent+pick.randi_range(0,7)
    rooms.append(Rect2(Vector2(12-w,8-north)*CELL,Vector2(2*w,north+south)*CELL))
    banks[i]=[CENTER]
    for side in [-1,1]:
        var last=CENTER
        var x=0
        var y=0
        while x<w-2:
            x+=pick.randi_range(6,10)
            if x>=w-6: x=w-2
            if shape==OPEN: y=pick.randi_range(-2,2)
            elif shape==RAVINE: y=pick.randi_range(3,6)*(1 if y<0 else -1)
            else: y=clampi(y+pick.randi_range(-5,5),-6,6)
            var p=CENTER+Vector2(side*x,y)*CELL
            channel(i,last,p,pick.randf_range(3.2,4.5) if legacy else [5.2,3.4,3.2,3.6][shape],pick)
            hollow(i,p,pick.randf_range(4,7.5) if legacy else [7,4,5,4][shape]+pick.randf_range(0,2),pick)
            if side<0: banks[i].push_front(p)
            else: banks[i].append(p)
            last=p
    hollow(i,CENTER,11 if shape==OPEN else 6,pick)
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

# Headlands and islands leave a continuous east-west lane for pursuit.
const SHORES=[
    {cuts=[Rect2i(-2,1,8,5),Rect2i(16,11,14,6)],
        north=208,south=148,shrine=Vector2(376,140),pond=Vector2(58,208),lamp=Vector2(132,70)},
    {cuts=[Rect2i(4,1,3,5),Rect2i(17,1,3,5),Rect2i(4,12,3,5),Rect2i(17,12,3,5)],
        north=152,south=216,shrine=Vector2(384,206),pond=Vector2(213,77),lamp=Vector2(28,234)},
    {cuts=[Rect2i(-2,1,5,5),Rect2i(20,1,10,5),Rect2i(-2,12,9,5),Rect2i(16,12,14,5)],
        north=176,south=200,shrine=Vector2(356,146),pond=Vector2(278,166),lamp=Vector2(254,74)},
    {cuts=[Rect2i(5,11,3,6),Rect2i(15,11,4,6),Rect2i(23,1,7,5)],
        north=256,south=176,shrine=Vector2(370,206),pond=Vector2(28,228),lamp=Vector2(140,64)},
    {cuts=[Rect2i(0,3,6,3),Rect2i(18,3,6,3),Rect2i(14,11,6,3)],
        north=202,south=332,shrine=Vector2(414,190),pond=Vector2(62,201),lamp=Vector2(180,234)},
    {cuts=[Rect2i(-2,1,9,2),Rect2i(-2,3,5,2),Rect2i(17,13,13,4),Rect2i(22,10,8,3)],
        north=256,south=144,shrine=Vector2(324,172),pond=Vector2(197,210),lamp=Vector2(136,82)}
]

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
    # Preserve the centre lane and door approaches in both recipes.
    if entrance>=0:
        props[i]=[[2,SHORES[entrance].lamp]]
        for bank in SHORES[entrance].cuts:
            for x in range(bank.position.x,bank.end.x):
                for y in range(bank.position.y,bank.end.y):
                    cells[i].erase(Vector2i(x,y))
    for sx in [-1,1]:
        for sy in [-1,1]:
            var at=Vector2i(12,8)+Vector2i(sx,sy)*Vector2i(6+int(sx==sy)*3,4+int(style==3))
            if sx<0: at.x-=1
            if entrance>=0:
                if sy<0:
                    at=Vector2i(2 if sx<0 else 20,5)
                else:
                    at=Vector2i(11+sx*(5+entrance%4),13)
                    if not cells[i].has(at+Vector2i.UP): continue
            cells[i].erase(at)
            cells[i].erase(at+Vector2i.RIGHT)
            props[i].append([4+style if sy<0 else style%2,Vector2(at*16)+Vector2(16,0)])
    food.append(Vector2(144,174))
    for to in links[i]:
        var d=grid[to]-grid[i]
        var p=Vector2(192,128)
        if d.x!=0: p.x=rect.position.x*16+24 if d.x<0 else rect.end.x*16-24
        if d.y!=0: p.y=rect.position.y*16+24 if d.y<0 else rect.end.y*16-24
        if entrance>=0 and d.y!=0:
            p.x=SHORES[entrance].north if d.y<0 else SHORES[entrance].south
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

func shelf_landing(room,prev,p,crumbling=null):
    for shelf in ladders[room]+terraces[room]:
        if crumbling and crumbling.get(shelf,0.0)>=CRUMBLE_TIME: continue
        var y=shelf.position.y
        if prev.y<=y and p.y>=y and absf(p.x-shelf.get_center().x)<shelf.size.x*.5+5:
            return shelf
    return Rect2()

func landing(room,prev,p,crumbling=null):
    if p.y<prev.y: return -INF
    var shelf=shelf_landing(room,prev,p,crumbling)
    if shelf.has_area():
        # Geometry probes never start the timer. A second landing can't reset it.
        if crumbling!=null and room in fragile and shelf in fragile[room] and shelf not in crumbling:
            crumbling[shelf]=0.0
        return shelf.position.y
    for x in [p.x-BODY.x+.01,p.x+BODY.x-.01]:
        if rock(room,Vector2(x,p.y)):
            var surface=FLOOR_Y+cell_at(p).y*CELL
            if prev.y<=surface: return surface
    return -INF
