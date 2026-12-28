extends "res://net/server.gd"

var began=0
var finish=0
var frozen=[]
var interruptions=0

func _initialize():
    super._initialize()
    var p=host.party
    while p.actors[0].depth<p.Run.LAST_FLOOR: p.descend()
    for g in p.actors:
        var recipe=g.Combat.WEAK[g.cave.boss_kind]
        g.gear.append(recipe)
        g.weapon=recipe
        g.hp=10
        g.max_hp=10
        g.enter_room(g.Cavern.BOSS)
        g.pos=g.cave.shrines[g.checkpoint][0]
        g.bank=g.pos
        g.safe_ground=g.pos
    var lead=p.actors[0]
    lead.Combat.awaken(lead.active[0],true)
    # All four clients vote to shift before their first combat input.
    lead.monster(lead.active[0],lead.Combat.UNFURL)
    host.layout=host.Protocol.layout(p)
    host.checkpoint()
    print("READY expedition")

func _physics_process(dt):
    if finish:
        host.poll()
        if Time.get_ticks_msec()-finish>1200:
            host.socket.close()
            return true
        return false
    if super._physics_process(dt): return true
    var p=host.party
    if not p.tick: return false
    if not began: began=Time.get_ticks_msec()
    var g=p.actors[0]
    var f=g.active[0]
    if host.until:
        var current=[p.tick,f.hp,f.clock,f.stun,p.actors.map(func(a):return a.hp)]
        if not frozen: frozen=current
        assert(frozen==current and f.state=="open" and f.stun>0)
        interruptions+=1
    elif p.tick%180==0:
        print("Fight ",p.tick," ",g.top," ",f.state," ",f.pattern," HP ",f.hp," team ",p.actors.map(func(a):return a.hp)," ",p.ready)
    if p.ended:
        assert(f.has("heart") and p.outcome=="victory" and f.scaled==4 and interruptions>=8)
        assert(p.actors.all(func(a):return a.mode=="won"))
        assert(p.rewards.size()==1 and p.actors[p.rewards[g.depth][0]].body()==p.rewards[g.depth][1])
        finish=Time.get_ticks_msec()
        print("PASS clocked guardian / ticks ",p.tick," ms ",finish-began,
            " frozen ",interruptions," bytes ",host.payload_bytes," max packet ",host.max_packet,
            " peak us ",host.peaks," late ticks ",host.late)
    return false
