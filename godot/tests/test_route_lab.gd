extends SceneTree

const Lab=preload("res://tests/route_run.gd")

func check_pair(g):
    var r=g.room
    var graph=g.plan
    assert(graph.shrines.all(func(id): return id not in graph.portals))
    var c=g.cave
    var other=g.other_cave
    assert(c.links==other.links and c.locks==other.locks)
    assert(r not in [c.path[2],c.ascent,c.passage,c.BOSS,0])
    var main=c.path.find(r)
    for i in [0,1]:
        var to=c.path[main+2*i-1]
        assert(c.doors[r][to]==graph.side[graph.portals[i]])
        assert(other.doors[r][to]==graph.overhead[graph.portals[i]])
    var f=g.active.front()
    f.hp-=1
    var hp=f.hp
    for index in [0,1]:
        for top in [true,false]:
            g.shift_cd=0
            g.pos=g.cave.shrines[r][index]
            g.action(KEY_ENTER)
            assert(g.top==top and g.pos==g.cave.shrines[r][index])
            assert(g.active.front().hp==hp and is_same(g.active.front(),f))
            for enemy in g.active:
                assert(enemy.pos==enemy.home)
                if top: assert(g.cave.walkable(r,enemy.pos))
                else: assert(g.cave.clear_body(r,enemy.pos))
    # Clear the encounter and use a real doorway. Re-entry must put the
    # player at the same endpoint without reviving the defeated pack.
    for enemy in g.active: enemy.hp=0
    var back=c.path[main-1]
    g.visited.append(back)
    g.pos=c.doors[r][back]
    g.door_cooldown=0
    g.action(KEY_ENTER)
    assert(g.checkpoint==back)
    g.enter_room(r)
    assert(g.room_clear() and g.pos==c.doors[r][back])

func baseline(g):
    var c=g.cave
    for r in c.path.slice(1,-1):
        if r in [c.path[2],c.ascent,c.passage]: continue
        var route=c.ladders[r]
        var result=""
        for i in range(1,route.size()):
            var d=route[i].get_center()-route[i-1].get_center()
            result+=("R" if d.x>0 else "L")+("U" if d.y<0 else "D" if d.y>0 else "F")
        print("BASE ",g.world_seed," ",r," ",result)
        return

func _initialize():
    var args=OS.get_cmdline_user_args()
    var start=int(args[0]) if args.size() else 0
    var count=int(args[1]) if args.size()>1 else 12
    var total=0
    for index in range(start,start+count):
        var number=1000+posmod(3826+index*7919,9000)
        var g=Lab.new([],number,false)
        baseline(g)
        if "--baseline" in args: continue
        if not g.install():
            print("FALLBACK ",number," ",g.problem)
            continue
        var p=g.plan
        var branched=p.edges.filter(func(n): return n.size()>2).size()
        var links=0
        for adj in p.edges: links+=adj.size()
        print("ROOM ",number," ",g.room," ",p.attempt," ",p.nodes.size()," ",links/2," ",
            p.cycles()," ",branched," ",p.signature()," ",g.cave.rooms[g.room].size," ",
            g.other_cave.rooms[g.room].size)
        total+=1
        check_pair(g)
    if "--baseline" in args:
        quit()
        return
    if start==0:
        # A four-way room with no pockets used to put a crystal on a door.
        var crossing=Lab.new([],2591,false)
        assert(crossing.install() and crossing.room==5)
        check_pair(crossing)
        var original=Lab.new([],4826,false)
        var c=original.cave
        assert(not original.install(0) and is_same(c,original.cave) and original.checkpoint==0)
        var repeat=Lab.new([],4826,true)
        var first=Lab.new([],4826,false)
        assert(first.install() and repeat.install())
        assert(first.plan.route==repeat.plan.route and first.cave.cells==repeat.other_cave.cells)
        assert(first.other_cave.cells==repeat.cave.cells)
        assert(first.plan.signature()=="RDRDLDLDLDLDLDLDLDLDLULULDLD")
    assert(total>0 and total>=count*.97)
    print("PASS route lab ",total," / ",count)
    quit()
