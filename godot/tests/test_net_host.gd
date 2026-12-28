extends "res://net/server.gd"

var finish=-1
var starts=0
var saved=0
var exposure=0
var previous=false
var stopped=[]
var frozen_frames=0

func _initialize():
    super._initialize()
    # Isolate the guardian encounter. No damage, progression or simulation
    # shortcuts after both players have arrived.
    for g in host.party.actors:
        var recipe=g.Combat.WEAK[g.cave.boss_kind]
        g.gear.append(recipe)
        g.weapon=recipe
        g.max_hp=10
        g.hp=10
        g.enter_room(g.Cavern.BOSS)
        g.pos=g.cave.shrines[g.checkpoint][0]
        g.safe_ground=g.pos
        g.bank=g.pos
    host.layout=Host.Wire.layout(host.party.actors[0])
    print("READY private test")

func _physics_process(dt):
    if finish>=0:
        host.poll()
        if host.ids==[0,0] or Time.get_ticks_msec()-finish>4000:
            print("PASS independent WSS guardian / ticks ",host.party.tick," exposures ",exposure,
                " ms ",finish-starts," bytes ",saved," host static bytes ",OS.get_static_memory_usage())
            host.socket.close()
            return true
        return false
    if super._physics_process(dt): return true
    var p=host.party
    if not p.tick: return false
    if not starts: starts=Time.get_ticks_msec()
    var a=p.actors[0]
    var b=p.actors[1]
    if host.until:
        var f=a.active[0]
        var observed=[p.tick,f.hp,f.clock,f.stun,a.hp,b.hp,a.xp,b.xp]
        if not stopped:
            stopped=observed
            assert(f.stun>0 and f.state=="open")
            print("Frozen party tick ",p.tick," guardian hp ",f.hp," recovery ",f.stun)
        assert(stopped==observed and not host.queued[0] and not host.queued[1])
        frozen_frames+=1
        return false
    if a.depth==1:
        var open=a.active[0].stun>0
        if open and not previous: exposure+=1
        previous=open
        if p.tick%180==0: print("Guardian ",a.active[0].hp," hp ",a.hp," ",b.hp," ready ",p.ready," pos ",a.pos," ",b.pos)
    else:
        assert(a.depth==2 and b.depth==2 and a.top and b.top and p.transitions==2)
        assert(a.level==1 and b.level==1 and a.skills.training[0]==3 and b.skills.training[0]==3 and a.forms==b.forms)
        assert(exposure>=2 and frozen_frames>=10)
        print("PASS live reconnect during guardian stagger / frames ",frozen_frames)
        finish=Time.get_ticks_msec()
        saved=host.payload_bytes
    assert(not p.ended)
    return false
