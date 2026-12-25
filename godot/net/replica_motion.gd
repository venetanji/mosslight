extends RefCounted

# Snapshots replace the monster dictionaries. Keep the previous poses across
# packets without moving the collision positions used by prediction.
const Motion=preload("res://game/motion.gd")
const HISTORY=["walking","stride_start","last_flash","reaction","facing"]
var previous={}
var epoch=-1
var tick=-1
var age=0
var span=1
var start=0.0
var finish=0.0

func fraction(blend):
    return minf(1.0,(age+blend)/span)

func position_at(f,blend):
    return f.net_from.lerp(f.pos,fraction(blend))

func time_at(blend):
    return lerpf(start,finish,fraction(blend))

func update(g,next_tick,next_epoch,reset):
    if not reset and next_epoch==epoch and tick==next_tick:
        age=mini(age+1,span)
        return
    var gap=next_tick-tick
    var snap=reset or next_epoch!=epoch or gap<=0 or gap>6
    var current={}
    for f in g.active:
        var old=previous.get(f.slot)
        f.net_from=f.pos
        if not snap and old and old.native==f.native and old.hp>0 and f.hp>0 and old.pos.distance_to(f.pos)<64:
            f.net_from=position_at(old,1.0)
            for key in HISTORY:
                if old.has(key): f[key]=old[key]
            f.render_from=old.pos
            Motion.track(f,g.elapsed,g.elapsed-finish,g.top)
        current[f.slot]=f
    previous=current
    start=g.elapsed if snap else time_at(1.0)
    finish=g.elapsed
    age=0
    span=clampi(gap,1,3)
    tick=next_tick
    epoch=next_epoch
