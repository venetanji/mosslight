extends "res://net/server.gd"

var frozen=[]
var frames=0
var finish=0
var began=0

func _initialize():
    super._initialize()
    assert(host is Expedition)
    var p=host.party
    if not host.recovery:
        # Begin at a cleared entrance crystal. No authoritative state edits
        # after this fixture, including during interruption and cold resume.
        for g in p.actors:
            for f in g.active: f.hp=0
            g.pos=g.cave.shrines[0][0]
            g.safe_ground=g.pos
            g.bank=g.pos
        host.checkpoint()
    print("READY expedition")

func _physics_process(dt):
    if finish:
        host.tick()
        if Time.get_ticks_msec()-finish>1000:
            host.socket.close()
            return true
        return false
    if super._physics_process(dt): return true
    var p=host.party
    if not p.tick: return false
    if not began: began=Time.get_ticks_msec()
    if host.until:
        var state=[p.tick,p.actors.map(func(g):return g.pos),p.transitions]
        if not frozen: frozen=state
        assert(frozen==state)
        frames+=1
        return false
    if p.tick%180==0: print("tick ",p.tick," bonds ",p.bonds," shifts ",p.transitions," ack ",host.ack)
    if p.tick>900:
        push_error("Playtest did not finish")
        return true
    var cold="--cold" in OS.get_cmdline_user_args()
    if (p.transitions>=2 and cold) or (not cold and p.transitions==1 and frames>=8 and p.tick>=156):
        assert(p.bonds==[7,8,9,4])
        assert(p.actors.map(func(a):return a.body())==p.bonds)
        assert(p.actors.all(func(g):return g.top!=cold))
        finish=Time.get_ticks_msec()
        print("PASS four WSS seats / cold ",cold," ticks ",p.tick," ms ",finish-began,
            " frozen ",frames," bytes ",host.payload_bytes," max packet ",host.max_packet,
            " peak us ",host.peaks," late ticks ",host.late)
    return false
