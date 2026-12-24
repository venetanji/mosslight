extends "res://net/server.gd"

# Advance only after both recorded inputs arrive. The clock is accelerated,
# but the WSS handshake, input bounds, simulation and snapshots are real.
var sent_epoch=-1
var frozen=[]
var last_floor=0
var finish=0
var solved=false
var resume_seen=false
var last_report=0

func _initialize():
    super._initialize()
    print("READY campaign relay")

func _physics_process(_dt):
    for i in 48:
        host.poll()
        # During a freeze the production tick still publishes the new epoch
        # to the surviving seat, even though combat cannot advance.
        if host.sync_pending: host.tick()
        var p=host.party
        var g=p.actors[0]
        var now=Time.get_ticks_msec()
        if finish:
            if host.ids==[0,0] or now-finish>5000:
                print("PASS campaign host tick ",p.tick," crossings ",p.transitions,
                    " bytes ",host.payload_bytes," elapsed ms ",finish-started)
                host.socket.close()
                return true
            return false
        if host.failed or host.retries or host.suspended: return true
        if now-last_report>10000:
            print("Host tick ",p.tick," floor ",g.depth," room ",g.checkpoint,
                " epoch ",host.epoch," ready ",host.ready," dropped ",host.dropped)
            last_report=now
        if host.until:
            var f=g.active[0]
            var encounter=[p.tick,f.hp,f.clock,f.state,g.hp,p.actors[1].hp]
            if not frozen:
                assert(f.hp>0 and g.checkpoint==g.Cavern.BOSS)
                frozen=encounter
                print("Frozen guardian ",encounter)
            assert(frozen==encounter)
        if not host.ready[0] or not host.ready[1]: return false
        if frozen and not resume_seen:
            print("PASS recovered live encounter ",p.tick)
            resume_seen=true
        if host.epoch!=sent_epoch:
            for seat in 2: host.snapshot(seat)
            sent_epoch=host.epoch
        if not host.queued[0] or not host.queued[1]: return false
        host.advance()
        assert(host.ack==[p.tick,p.tick])
        if p.tick%3==0 or sent_epoch!=host.epoch or p.ended:
            for seat in 2: host.snapshot(seat)
        if not solved and g.groves.inside and g.groves.step_at(g.checkpoint)==4:
            solved=true
            print("PASS host claim ",g.groves.sites[g.checkpoint].id," tick ",p.tick)
        if g.depth!=last_floor:
            print("Reached floor ",g.depth," tick ",p.tick)
            last_floor=g.depth
        if p.ended or (g.depth==2 and "--first" in OS.get_cmdline_user_args()):
            assert(solved and resume_seen and not host.retries)
            assert(g.depth==2 or (g.depth==5 and p.actors.all(func(a):return a.mode=="won")))
            finish=now
            return false
    return false
