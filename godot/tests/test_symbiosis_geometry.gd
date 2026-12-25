extends "res://tests/test_campaign_geometry.gd"

const Party=preload("res://game/symbiosis.gd")

func _initialize():
    var seen={}
    var swept=0
    for n in [4833,4826,4832]+range(1000,1400):
        var order=str(Run.Cavern.guardian_order(n))
        if order in seen: continue
        seen[order]=n
        for top in [false,true]:
            var p=Party.new([],n,top,4)
            var g=p.actors[3]
            var c=g.cave
            var w=c.west
            p.open_gate(p.WEST,0)
            p.present[0]=false
            for r in [w.fork]+w.shortcut+[w.spring]:
                assert(r not in c.locks)
                g.enter_room(r)
                g.active=[]
                var graph=c.routes[r]
                var points=graph.overhead if top else graph.side
                for pos in c.doors[r].values(): assert(pos in points)
                for i in points.size():
                    for j in graph.edges[i]:
                        if not edge(g,points[i],points[j]):
                            print("FAIL ",[n,top,r,i,j,points[i],points[j],g.pos])
                            quit(1)
                            return
                        swept+=1
        if seen.size()==6: break
    assert(seen.size()==6)
    print("PASS Slime after specialist departure / ",swept," directed jumps and walks")
    quit()
