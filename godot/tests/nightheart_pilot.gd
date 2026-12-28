extends RefCounted

# Read the locked charge lane and the live projectiles instead of chasing
# a moving, shielded body. These inputs also drive the co-op route tests.
static func controls(g,f):
    var actions=[]
    var delta=f.pos-g.pos
    var gap=delta.length()
    var dir=delta.normalized()
    var left=f.wind-f.clock
    var wind=f.state=="windup"
    var strike=f.state=="strike"
    var cutting=f.stun>.15 or (wind and f.pattern=="Kiln")
    var range_px=92 if g.fires_shot() else g.WEAPONS[g.weapon].reach-4
    var move=dir if gap>62 else -dir if gap<36 else Vector2.ZERO
    if cutting:
        move=dir if gap>range_px or dir.dot(g.face)<.84 else Vector2.ZERO
        if wind and gap<28: move=-dir
        if wind and gap<70 and g.body()!=g.REEFCLAW and g.market.has_stock(): actions.append(KEY_F)
    elif f.pattern=="Rush" and (wind or strike):
        var arrival=(left if wind else 0.0)-delta.dot(f.aim)/g.Combat.HEART_SPEED[g.Combat.phase(f)-1]
        move=Vector2.ZERO
        if arrival>=0 and arrival<(.12 if g.top else .26) and delta.dot(f.aim)<0:
            if g.top:
                move=-f.aim
                if g.recharge<=0: actions.append(KEY_SHIFT)
            elif g.ground: actions.append(KEY_SPACE)
    elif wind and f.pattern=="Pulse":
        if left<(.22 if g.top else .4) and g.ground and g.dash_window<=0:
            actions.append(KEY_SHIFT if g.top else KEY_SPACE)
    elif wind and f.pattern=="Eclipse":
        var center=g.Combat.beam_center(f.pos.x)
        var side=1 if g.pos.x>=center else -1
        var beam=center+side*g.Combat.BEAM_OFFSET
        if absf(beam-f.pos.x)<30: beam-=2*side*g.Combat.BEAM_OFFSET
        move=Vector2.RIGHT*signf(beam-g.pos.x) if absf(beam-g.pos.x)>5 else Vector2.ZERO
    elif wind and f.pattern=="Crown":
        move=dir if gap>40 and gap<105 else Vector2.ZERO
    elif wind and f.pattern=="Flare":
        move=Vector2.RIGHT if f.mark.x<200 else Vector2.LEFT
        # Use the other side of the safe ring if the eye blocks our path.
        if not g.top and absf(f.pos.x-f.mark.x)<90:
            var away=signf(f.mark.x-f.pos.x)
            var landing=f.mark.x+away*58
            var room=g.cave.rooms[g.checkpoint]
            if away and room.position.x+16<landing and landing<room.end.x-16:
                move=Vector2.RIGHT*away
        if g.pos.distance_to(f.mark)>54: move=Vector2.ZERO
    if f.pattern!="Rush" and g.invincible<.06 and g.dodge_time<.06 and g.guard<=0:
        for b in g.bolts:
            if b.owner!=null and g.pos.distance_to(b.pos+b.vel*.09)<21:
                if g.ability_cd<=0: actions.append(KEY_L)
                elif g.recharge<=0: actions.append(KEY_SHIFT)
                break
    return {move=move,actions=actions,attack=cutting and gap<=range_px+2 and dir.dot(g.face)>.7}
