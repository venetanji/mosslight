extends "res://net/server.gd"

var frozen=[]
var frames=0
var finish=0
var began=0
var pack="--kin-pack" in OS.get_cmdline_user_args()

func setup_pack(p):
    var lead=p.actors[0]
    var room=lead.cave.path[1]
    p.bonds[0]=lead.cave.order[0]
    p.equip(0)
    lead.change_form(lead.forms[1])
    for g in p.actors: g.enter_room(room)
    # One guide and three plain Slimes. The third player fires the wand.
    var archer=p.actors[2]
    archer.weapon=Run.Abilities.WAND
    archer.gear.append(archer.weapon)
    var f=lead.active[0]
    for cell in lead.cave.cells[room]:
        var pos=Vector2(cell)*16+Vector2(8,8)
        if not [0,16,32,48,64].all(func(dx):return lead.cave.walkable(room,pos+Vector2(dx,0))): continue
        for g in p.actors:
            g.pos=pos
            g.bank=pos
            g.safe_ground=pos
        f.pos=pos+Vector2(64,0)
        break
    assert(lead.room_clear() and f.pos.x==lead.pos.x+64)
    host.layout=host.Protocol.layout(p)
    host.checkpoint()

func _initialize():
    super._initialize()
    assert(host is Expedition)
    var p=host.party
    if pack: setup_pack(p)
    elif not host.recovery:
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
    if pack:
        var g=p.actors[0]
        if g.active[0].hp<g.active[0].max_hp:
            assert(g.active.all(func(f):return f.get("anger",0)==4))
            assert(g.friendly(g.active[0]) and not g.room_clear())
            finish=Time.get_ticks_msec()
            print("PASS four WSS seats / only P3 exposed")
        return false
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
