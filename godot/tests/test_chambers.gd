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
    c.traps.erase(room)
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
    assert(room in g.summit_loot)
    climbs+=1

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
            expected[f.kind]+=1
            f.hp=1
            g.hit(f,3,0)
        if success:
            for part in [1,2,3]: expected[part]+=1
        assert(g.room_clear() and g.bag==expected)
        g.enter_room(0)
        g.enter_room(room)
        assert(g.room_clear() and g.bag==expected)

func entrances():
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
        assert(c.region(0)==deck[0] and g.active[0].native==deck[0])
        assert(g.pos.distance_to(g.active[0].pos)>200 and g.shrine_index()==0)
        g.shift_at(0)
        assert(g.top and g.cave.entrance==c.entrance and g.cave.biomes==c.biomes)
        for p in g.cave.shrines[0]+g.cave.doors[0].values()+[g.cave.food[0],g.active[0].home]:
            assert(g.cave.walkable(0,p),str([number,p]))
        g.shift_cd=0
        g.shift_at(0)
        assert(not g.top and g.cave==c)
        g.active.clear()
        # Jump to the first shelf then cross to the upper shrine as Slime.
        var left=c.ladders[0][0].position.x<c.ladders[0][1].position.x
        var edge=c.ladders[0][0].end.x-8 if left else c.ladders[0][0].position.x+8
        g.pos.x=edge
        for i in 2:
            var shelf=c.ladders[0][i]
            g.action(KEY_SPACE)
            for tick in 70:
                var dx=shelf.get_center().x-g.pos.x
                var dir=signf(dx) if i==1 and absf(dx)>3 else 0.0
                g.step(Vector2(dir,0),false,DT,true)
                if g.ground: break
            assert(g.ground and g.pos.y==shelf.position.y,str([number,c.entrance,i,g.pos,shelf]))
    assert(layouts.size()==6 and openers.size()==20)
    print("PASS six starter climbs, paired shrines and 20 shuffled opening biomes")

func _initialize():
    entrances()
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
