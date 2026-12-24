extends "res://tests/test_chambers.gd"

# Compare relative directions, so moving a room or widening a bank cannot
# by itself make a new signature. Keep both signs, including level steps.
func directions(points):
    var result=""
    for i in range(1,points.size()):
        var delta=points[i]-points[i-1]
        result+="L.R"[1+signi(delta.x)]+"U.D"[1+signi(delta.y)]
    return result

func audit_floor(side,top):
    var c=side.cave
    var other=top.cave
    var context=[side.world_seed,side.depth]
    assert(c.links==other.links and c.path==other.path and c.grid==other.grid,str(context))
    assert(c.path.front()==0 and c.path.back()==Cavern.BOSS,str(context))
    var reached=[0]
    var edges=0
    var leaves=0
    var index=0
    while index<reached.size():
        var room=reached[index]
        index+=1
        var adjacent=c.links[room]
        assert(c.shrines[room].size()==other.shrines[room].size(),str(context,room))
        leaves+=int(adjacent.size()==1)
        for dest in adjacent:
            assert(room in c.links[dest] and dest in c.doors[room] and dest in other.doors[room],str(context,room,dest))
            if room<dest: edges+=1
            if dest not in reached: reached.append(dest)
    assert(reached.size()==c.grid.size(),str(context))
    var route=[]
    for room in c.path:
        if route: assert(room in c.links[c.path[route.size()-1]],str(context,room))
        route.append(c.grid[room])
    var rooms=[]
    for room in c.floors:
        var shelves=c.ladders[room].map(func(r): return r.get_center())
        rooms.append({room=room,ascent=directions(shelves),bank=directions(other.banks[room])})
        # Exercise the same unupgraded movement and collision checks as CI.
        climb(side,room)
        hop(top,room)
    assert(rooms.size()==c.grid.size()-2,str(context))
    print("FLOOR ",JSON.stringify({
        seed=side.world_seed,depth=side.depth,nodes=reached.size(),edges=edges,
        loops=edges-reached.size()+1,leaves=leaves,main_path=directions(route),
        fallbacks=c.fallbacks,overhead_repairs=other.repairs,rooms=rooms
    }))

func _initialize():
    var seeds=OS.get_cmdline_user_args()
    assert(not seeds.is_empty())
    for number in seeds:
        var side=Run.new([],int(number),false)
        var top=Run.new([],int(number),true)
        for depth in range(1,Run.LAST_FLOOR+1):
            for game in [side,top]:
                game.depth=depth
                game.load_floor()
            audit_floor(side,top)
    print("PASS audit ",JSON.stringify({climbs=climbs,hops=crossings,depths=Run.LAST_FLOOR}))
    quit()
