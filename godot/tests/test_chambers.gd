extends SceneTree

const Run=preload("res://game/run.gd")
const Cavern=Run.Cavern
const DT=1.0/60
var climbs=0
var crossings=0

# The route must work as a slime, even if a player skipped all upgrades.
func climb(g,room):
    var c=g.cave
    g.enter_room(room)
    g.active.clear()
    if room not in c.shafts: c.traps.erase(room)
    var shelves=c.ladders[room]
    var start=shelves[0].get_center().x
    g.pos=Vector2(start,c.ground_y(room,start))
    for ledge in shelves:
        var short_jump=ledge.position.y>g.pos.y
        g.action(KEY_SPACE)
        for tick in range(75):
            var dx=ledge.get_center().x-g.pos.x
            var sprint=absf(dx)>3
            var dir=Vector2(signf(dx) if sprint else 0,0)
            g.step(dir,false,DT,tick<(7 if short_jump else 30),sprint)
            if g.ground: break
        assert(g.ground and g.pos.y==ledge.position.y and absf(g.pos.x-ledge.get_center().x)<ledge.size.x*.5,
            str([g.world_seed,g.depth,room,c.profile[room],ledge,g.pos]))
    if room in c.shafts: climb_vines(g,room)
    assert(room in g.summit_loot)
    climbs+=1

static func walk_to(g,x):
    for tick in 100:
        var dx=x-g.pos.x
        if absf(dx)<3 and not g.speed.x: return
        g.step(Vector2(signf(dx) if absf(dx)>2 else 0,0),false,DT)
    assert(false,str([g.pos,x]))

static func climb_vines(g,room,probe=true):
    var health=g.hp
    var c=g.cave
    var shafts=c.shafts[room]
    var perch=c.ridges[room].perch
    var label=[g.world_seed,g.depth,room]
    if probe: assert(g.form==0 and room not in g.summit_loot and health==g.max_hp)
    for j in shafts.size():
        var shaft=shafts[j]
        var target=shafts[j+1].get_center().x if j+1<shafts.size() else perch.x
        walk_to(g,shaft.get_center().x)
        # A missed grip returns to this landing, including at the turn.
        var start=g.pos
        g.action(KEY_SPACE)
        for tick in 65:
            g.step(Vector2.ZERO,false,DT,true)
            if g.ground: break
        assert(g.ground and g.pos==start)
        var kicks=g.wall_lessons
        var dir=Vector2.LEFT if (room+j)%2 else Vector2.RIGHT
        for hazard in c.ridges[room].hazards:
            if hazard.has("side") and shaft.intersects(hazard.rect):
                dir.x=-hazard.side
        if room in c.rails:
            # Launch when the ball crosses the middle toward the clean wall.
            var rail=c.rails[room][j]
            for tick in 210:
                var angle=rail.speed*g.hazard_clock+rail.phase
                if absf(sin(angle))<.045 and cos(angle)*dir.x>0: break
                g.step(Vector2.ZERO,false,DT)
        g.action(KEY_SPACE)
        for tick in 360:
            if g.pos.y<=shaft.position.y:
                dir.x=signf(target-g.pos.x) if absf(target-g.pos.x)>3 else 0.0
            elif g.wall and g.speed.y>=0:
                dir.x=-g.wall
                g.action(KEY_SPACE)
            g.step(dir,false,DT,true)
            assert(g.hp>=health,str([label,shaft,g.pos,tick,g.hazard_clock]))
            if g.ground: break
        assert(g.ground and g.pos.y==shaft.position.y and g.wall_lessons-kicks>=2,
            str([label,shaft,g.pos]))
    walk_to(g,perch.x)
    assert(g.hp>=health and room in g.summit_loot)
    if not probe: return
    if room==c.ascent:
        assert(g.near_door()==c.summit_exit)
    else:
        assert(g.shrine_index()==2)
        g.action(KEY_ENTER)
        assert(g.top and g.in_gallery())
        g.shift_cd=0
        g.action(KEY_ENTER)
        assert(not g.top and g.pos==perch)

func climb_risks():
    var g=Run.new([],4826,false)
    g.depth=4
    g.with_regions(true,true,true)
    var c=g.cave
    var room=c.ascent
    var shelf=c.fragile[room].front()
    var launch=c.ladders[room].back()
    assert(launch not in c.fragile[room] and c.ladders[room][1] not in c.fragile[room])
    g.enter_room(room)
    g.active.clear()
    g.pos=Vector2(shelf.get_center().x,shelf.position.y)
    g.step(Vector2.ZERO,false,DT)
    assert(g.ground and g.world.crumbling[shelf]==0)
    for frame in 59:
        if frame==6: g.action(KEY_SPACE)
        g.step(Vector2.ZERO,false,DT)
        if frame==10: assert(not g.ground and g.pos.y<shelf.position.y)
    assert(g.ground and g.pos.y==shelf.position.y)
    g.step(Vector2.ZERO,false,DT)
    assert(not g.ground and g.pos.y>shelf.position.y)
    for frame in 120: g.step(Vector2.ZERO,false,DT)
    assert(shelf not in g.world.crumbling)
    g.pos=Vector2(shelf.get_center().x,shelf.position.y)
    g.step(Vector2.ZERO,false,DT)
    assert(g.ground and shelf in g.world.crumbling)

    var shaft=c.shafts[room].front()
    var barbs=c.ridges[room].hazards.filter(func(h): return h.has("side") and shaft.intersects(h.rect)).front()
    for spikes in [true,false]:
        g.enter_room(room)
        g.active.clear()
        assert(g.world.crumbling.is_empty())
        g.pos=Vector2(shaft.get_center().x,launch.position.y)
        var dir=Vector2(barbs.side if spikes else -barbs.side,0)
        # Start with the ball at the clear wall, rolling into the first kick.
        if not spikes: g.hazard_clock=PI/c.rails[room].front().speed
        var before=g.hp
        g.action(KEY_SPACE)
        for frame in 60:
            if g.wall and g.speed.y>=0:
                dir.x=-g.wall
                g.action(KEY_SPACE)
            g.step(dir,false,DT,true)
            if g.hp<before: break
        assert(g.hp==before-1 and (g.pos.y>shaft.end.y-60)==spikes,str([spikes,g.pos,g.hp]))
    print("PASS wall spikes, mistimed ball, one-second drop and two-second reform")

func wall_routes():
    for number in [1,4826,1019]:
        var g=Run.new([],number,false).with_regions(true,true,true)
        for depth in range(1,Run.LAST_FLOOR+1):
            g.depth=depth
            g.load_floor()
            var c=g.cave
            assert(c.shafts[c.ascent].size()==1+int(depth>=3))
            assert(c.shafts[c.passage].size()==1+int(depth>=4))
            for room in [c.ascent,c.passage]:
                var legs=c.shafts[room].size()
                assert(c.rails.get(room,[]).size()==(legs if depth>=3 else 0))
                var spikes=c.ridges[room].hazards.filter(func(h): return h.has("side"))
                assert(spikes.size()==(legs if depth>=2 else 0))
                climb(g,room)
    print("PASS summit doors, amber gallery round trips and missed grips across five floors")

func hop(g,room):
    var c=g.cave
    c.traps.erase(room)
    var beds=c.pools[room].filter(func(pool): return pool.rect.size.y==16)
    var count=1
    if c.profile[room]==Cavern.CASCADE: count=2+int(g.depth>=4)
    if c.profile[room]==Cavern.RAVINE and g.depth>=3: count=2
    assert(beds.size()==2*count)
    for bed in beds:
        for dir in [Vector2.DOWN,Vector2.UP]:
            g.enter_room(room)
            g.active.clear()
            var middle=bed.rect.get_center()
            g.pos=middle-dir*22
            assert(c.walkable(room,g.pos))
            g.action(KEY_SPACE)
            for tick in range(30):
                g.step(dir,false,DT)
                if g.ground: break
            assert(g.ground and (g.pos-middle).dot(dir)>8 and g.poison==0 and g.hp==g.max_hp)
            crossings+=1

func trial_checks(top,success):
    var g=Run.new([],4826,top)
    for kind in [Cavern.CLEAN,Cavern.RUSH,Cavern.PARRY]:
        var room=g.cave.trials.find_key(kind)
        g.enter_room(room)
        assert(g.trial==kind)
        if kind==Cavern.CLEAN and not success: g.damage(1,0)
        if kind==Cavern.RUSH:
            g.trial_time=18.5 if success else 19.0
            assert(g.trial_seconds()==int(success))
        if kind==Cavern.PARRY and success:
            g.parry()
            g.damage(1,0)
        assert(g.trial_met()==success)
        var expected=g.bag.duplicate()
        for f in g.active:
            expected[f.kind]+=3 if f.elite else 1
            f.hp=1
            g.hit(f,3,0)
        if success:
            for part in [1,2,3]: expected[part]+=1
        assert(g.room_clear() and g.bag==expected)
        g.enter_room(0)
        g.enter_room(room)
        assert(g.room_clear() and g.bag==expected)

# Walk and jump from the actual spawn to the wall-climb shrine. No sprint,
# combat powers or repositioning the player on the first ledge.
func starter_climb(g):
    var c=g.cave
    g.active.clear()
    var routes=[
        [[96,64]],
        [[156,212],[212,224]],
        [[160,160],[154,114],[114,108]],
        [[110,160],[250,288]],
        [[178,178]],
        [[144,200],[238,294],[294,288]]
    ]
    for hop_to in routes[c.entrance]:
        for tick in 90:
            var dx=hop_to[0]-g.pos.x
            g.step(Vector2(signf(dx) if absf(dx)>3 else 0,0),false,DT)
            if absf(dx)<=3 and g.speed.x==0: break
        assert(g.ground and absf(g.pos.x-hop_to[0])<=3,str([c.entrance,hop_to,g.pos]))
        g.action(KEY_SPACE)
        for tick in 70:
            var dx=hop_to[1]-g.pos.x
            g.step(Vector2(signf(dx) if absf(dx)>3 else 0,0),false,DT,true)
            if g.ground: break
    assert(g.shrine_index()==1,str([c.entrance,g.pos,c.shrines[0]]))
    g.shift_cd=0
    g.shift_at(1)
    assert(g.top and g.shrine_index()==1)

func check_shore(c):
    var pending=[Vector2i(c.spawn(0)/16)]
    var seen={}
    while pending:
        var here=pending.pop_back()
        if here in seen: continue
        seen[here]=true
        for dir in Cavern.DIRECTIONS:
            if c.cells[0].has(here+dir): pending.append(here+dir)
    var shore=Cavern.SHORES[c.entrance]
    # A particular seed might not have all four links.
    var targets=[c.food[0],c.pond(0),shore.lamp,Vector2(shore.north,40),Vector2(shore.south,248)]
    for p in c.shrines[0]+c.doors[0].values()+targets:
        assert(c.walkable(0,p) and Vector2i((p/16).floor()) in seen,str([c.entrance,p]))

func entrances():
    var profiles={}
    var maps={}
    var openers={}
    var layouts={}
    for number in range(1000,1256):
        var deck=[]
        for depth in range(1,6):
            deck.append_array(Cavern.Regions.deal(number,depth,true))
        var ordered=deck.duplicate()
        ordered.sort()
        assert(ordered==range(20))
        openers[deck[0]]=true
        if layouts.size()==6: continue
        var g=Run.new([],number,false).with_regions(true,true,true)
        var c=g.cave
        if c.entrance in layouts: continue
        layouts[c.entrance]=true
        profiles[str(c.floors[0].slice(0,32))]=true
        for p in c.shrines[0]+c.doors[0].values()+[g.pos,g.active[0].pos]:
            assert(c.clear_body(0,p) and c.landing(0,p,p)==p.y,str([number,p]))
        for j in range(1,34):
            assert(absi(c.floors[0][j]-c.floors[0][j-1])<=3)
        assert(c.region(0)==deck[0] and g.active[0].native==deck[0])
        assert(g.pos.distance_to(g.active[0].pos)>200 and g.shrine_index()==0)
        g.shift_at(0)
        maps[str(g.cave.cells[0].keys())]=true
        assert(g.top and g.cave.entrance==c.entrance and g.cave.biomes==c.biomes)
        check_shore(g.cave)
        assert(g.cave.walkable(0,g.active[0].home))
        g.shift_cd=0
        g.shift_at(0)
        assert(not g.top and g.cave==c)
        starter_climb(g)
    assert(profiles.size()==6 and maps.size()==6)
    assert(layouts.size()==6 and openers.size()==20)
    print("PASS six starter climbs, paired shrines and 20 shuffled opening biomes")

func _initialize():
    entrances()
    wall_routes()
    climb_risks()
    for top in [false,true]:
        trial_checks(top,false)
        trial_checks(top,true)
    print("PASS optional bonuses, failed objectives and revisits in both views")
    var routes={}
    for number in [1,17,93,4826]:
        var side=Run.new([],number,false)
        var top=Run.new([],number,true)
        for depth in range(1,Run.LAST_FLOOR+1):
            for g in [side,top]:
                g.depth=depth
                g.load_floor()
            var c=side.cave
            assert(c.trials==top.cave.trials and c.trials.size()==3)
            assert(c.trials.keys().filter(func(i): return i not in c.path).size()==1)
            var shapes={}
            for room in c.floors:
                var shape=c.profile[room]
                shapes[shape]=true
                assert(shape==top.cave.profile[room])
                var signature=str([c.ladders[room],top.cave.banks[room]])
                assert(not routes.has(signature))
                routes[signature]=true
                climb(side,room)
                hop(top,room)
            assert(shapes.size()==4)
    print("PASS chamber variety across ",climbs," climbs and ",crossings," directional hops")
    quit()
