extends "res://tests/test_campaign_geometry.gd"

func _initialize():
    var args=OS.get_cmdline_user_args()
    var count=int(args[0]) if args.size() else 1
    var sizes={}
    var depths={}
    var expanded="--districts" in args
    var layouts={}
    var signatures={}
    var start=int(args[2]) if args.size()>2 else 0
    var steps=5 if expanded else 1
    for i in range(start*steps,(start+count)*steps):
        var number=1000+posmod(2+7919*int(i/steps),9000)
        var side=Run.new([],number,false)
        var top=Run.new([],number,true)
        var depth=i%5+1 if expanded else side.cave.order.find(1)+1
        side.depth=depth
        top.depth=depth
        if depth!=1: side.load_floor()
        var original_floor=side.cave
        side.with_regions(expanded)
        top.with_regions(expanded)
        var a=side.cave
        var b=top.cave
        var w=a.west
        sizes[w.width]=sizes.get(w.width,0)+1
        depths[depth]=depths.get(depth,0)+1
        assert(a.path==original_floor.path and a.order==original_floor.order)
        assert(a.champions==original_floor.champions)
        for r in original_floor.trials: assert(a.trials[r]==original_floor.trials[r])
        if w.challenge>=0:
            assert(w.challenge in a.trials and a.links[w.challenge].front() in w.shortcut)
            assert(w.outpost in w.north+w.south and w.outpost not in w.prizes)
            for g in [side,top]:
                g.enter_room(w.outpost)
                var c=g.cave
                var site=g.market.position(g)
                assert(c.walkable(w.outpost,site) if g.top else c.clear_body(w.outpost,site))
                for p in c.doors[w.outpost].values()+c.shrines[w.outpost]: assert(site.distance_to(p)>48)
            assert(a.site_info(w.outpost).role=="market" and a.site_info(w.challenge).role=="trial")
        var layout=[]
        var edges=0
        for r in range(w.first,a.grid.size()):
            edges+=a.links[r].size()
            layout.append(a.links[r].map(func(j):return a.grid[j]-a.grid[r]))
            signatures[a.routes[r].signature()]=true
        layouts[str(layout)]=true
        var cycles=(edges-1)/2-(a.grid.size()-w.first)+1
        assert(cycles>=2)
        print("DISTRICT ",number," ",depth," ",a.path.size()," ",a.grid.size()-w.first," ",cycles," ",w.north.size()," ",w.south.size()," ",w.shortcut.size())
        assert(a.grid==b.grid and a.links==b.links and a.locks==b.locks and w.prizes==b.west.prizes)
        assert(a.foes.filter(func(f): return f.room<w.first).map(roster)==original_floor.foes.map(roster))
        for r in w.first:
            var expected=original_floor.links[r].duplicate()
            if r==0: expected.append(w.fork)
            assert(a.links[r]==expected and a.locks.get(r)==original_floor.locks.get(r))
        for lane in [w.north,w.south,w.shortcut]:
            var previous=w.fork
            var prizes=[]
            for r in lane:
                assert(r in a.links[previous])
                assert(a.locks.get(r,0)==(w.seal if r in w.shortcut else 0))
                if r in w.prizes: prizes.append(w.prizes[r])
                previous=r
            assert(w.spring in a.links[previous])
            assert(prizes.size()==int(lane!=w.shortcut))
        assert(w.prize(w.north)!=w.prize(w.south))
        for r in range(w.first,a.grid.size()):
            assert(a.grid.find(a.grid[r])==r and Rect2i(Vector2i.ZERO,a.dimensions).has_point(a.grid[r]))
            assert(a.routes.has(r) and b.routes.has(r) and a.routes[r].edges==b.routes[r].edges)
            for to in a.links[r]:
                assert(r in a.links[to] and (a.grid[to]-a.grid[r]).length_squared()==1)
                for c in [a,b]:
                    var door=c.doors[r][to]
                    assert(c.shrines[r].all(func(p): return p.distance_to(door)>48))
                    assert(c.walkable(r,door) if c.top else c.clear_body(r,door))
                if w.seal==1 and r==w.fork and to==w.shortcut.front():
                    assert(a.doors[r][to]==a.ridges[r].roost.position+Vector2(48,0))
                else:
                    assert(a.routes[r].side.find(a.doors[r][to])==b.routes[r].overhead.find(b.doors[r][to]))
            if not movement(side,r) or not movement(top,r): return
            rooms+=1
    print("Unique districts ",layouts.size()," paths ",signatures.size())
    print("PASS regional geometry ",rooms," rooms ",checks," directed edges ",sizes," widths ",depths," floors")
    quit()

func roster(f):
    return [f.room,f.slot,f.kind,f.native,f.hp,f.elite,f.stages]
