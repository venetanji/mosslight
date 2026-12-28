extends "res://net/server.gd"

# Recorded inputs use a barrier here only. The clocked loss and reconnect
# test in test_symbiosis_host runs the normal clock with bounded input holds.
var finished=0

func _initialize():
    super._initialize()
    print("READY expedition")

func _physics_process(_dt):
    for n in 16:
        host.poll()
        var p=host.party
        if host.failed or host.until or host.suspended:
            if not finished: return true
        if finished:
            if Time.get_ticks_msec()-finished>2000 or host.ids==[0,0,0,0]:
                host.socket.close()
                return true
            return false
        if host.sync_pending:
            host.sync_pending=false
            for i in 4: host.snapshot(i)
        if not host.running() or host.queued.any(func(q):return not q): return false
        host.advance()
        assert(host.ack.all(func(a):return a==p.tick))
        if p.tick%3==0 or host.sync_pending:
            host.sync_pending=false
            for i in 4: host.snapshot(i)
        if p.tick%3000==0: print("Replay ",p.tick," room ",p.actors[0].checkpoint)
        if p.actors[0].depth==2:
            assert(not p.ended and p.transitions==10)
            print("PASS network floor ",p.tick," ticks, ",host.payload_bytes," bytes")
            finished=Time.get_ticks_msec()
    return false
