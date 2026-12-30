extends RefCounted

# Reconstruct the particles from the same attack clocks on every view.
# No emitter state to reset on pause, room changes or snapshot replacement.
const Combat=preload("res://game/combat.gd")
const Regions=preload("res://game/regions.gd")
const FIRE=Color("ff733c")
const LIGHT=Color("fff6c6")
const SHADOW=Color("270e30")
const EYE=Color("ff3980")
const ICE=Color("68daff")
const PETAL=Color("ff84cb")

static func hue(f):
    if f.has("heart"): return EYE
    if f.native>=0 and f.native<Regions.HUE.size(): return Color(Regions.HUE[f.native])
    return Color(Combat.TINT[f.kind])

# A tapered facet. Keep its bright edge on the same side as it turns.
static func shard(v,p,d,length,width,c):
    var knee=p+d*length*.32
    var n=d.orthogonal()*width
    var tip=(p+d*length).round()
    v.draw_colored_polygon(PackedVector2Array([p.round(),(knee+n).round(),tip,(knee-n).round()]),c)
    v.draw_line((knee+n).round(),tip,Color(LIGHT,c.a),1)

static func star(v,p,r,c):
    v.box(p.x-r,p.y,2*r+1,1,c)
    v.box(p.x,p.y-r,1,2*r+1,c)

# Motes gather during the tell, then follow the actual firing directions.
static func cast(v,f,p,clock):
    var wind=f.state=="windup"
    var t=clampf(clock/f.wind if wind else clock/.22,0,1)
    if not wind and t>=1: return
    var c=hue(f)
    var size=1.4 if f.boss else 1.0
    var center=p-Vector2(0,10)
    if wind:
        var focus=center+f.aim*17*f.scale
        var count=14 if f.boss else 8
        for i in count:
            var u=fposmod(i*.618+t*1.6,1)
            var a=i*2.4+u*1.7+f.slot
            var at=focus+Vector2.from_angle(a)*(5+26*(1-u))*size
            var alpha=sin(u*PI)*(.3+.7*t)
            if i%3==0: star(v,at,1,Color(LIGHT,alpha))
            else: v.box(at.x,at.y,2,2,Color(c,alpha))
        # A single charging seed splits along the painted shot lanes.
        for i in 3:
            var angle=i*TAU/3+t*PI
            v.draw_arc(focus,6+9*(1-t),angle,angle+1.15,8,Color(c,t),2)
        v.glow(focus,12+18*t,Color(c,t*.84))
        star(v,focus,roundi(1+4*t*t),Color(LIGHT,t))
        return
    v.glow(center,35*size,Color(c,.84*(1-t)))
    for angle in Combat.bolt_angles(f.pattern):
        var dir=f.aim.rotated(angle)
        for side in [-1,1]:
            var ray=dir.rotated(side*(.24+t*.45))
            var at=center+ray*(7+22*t)*size
            v.draw_line(at.round(),(at+ray*(14-12*t)).round(),Color(c,1-t),2)
            star(v,at,1,Color(LIGHT,1-t))

static func rush(v,f,p,clock):
    var fade=1.0 if f.has("heart") else 1-smoothstep(Combat.RUSH_DURATION,.38,clock)
    var dir=f.aim
    var side=dir.orthogonal()
    var center=p-Vector2(0,10*f.scale)
    var c=hue(f)
    var speed=Combat.HEART_SPEED[Combat.phase(f)-1] if f.has("heart") else Combat.rush_speed(v.game.depth)
    var reach=minf(clock*speed,65)
    var radius=Combat.rush_radius(f)
    var grounded=not v.game.top and absf(dir.y)<.01
    # The bow wave wraps the attacker. Dust breaks off behind the shoulders.
    v.glow(center+dir*radius,25,Color(c,.62*fade))
    for j in 2:
        var r=radius-j*5
        var a=dir.angle()
        var lo=-.54 if grounded and dir.x<0 else -1.22
        var hi=.54 if grounded and dir.x>0 else 1.22
        v.draw_arc(center,r,a+lo,a+hi,17,Color(c,fade*(.95-j*.42)),3-j)
        v.draw_arc(center,r+1,a+lo*.65,a+hi*.65,11,Color(LIGHT,fade),1)
    for i in 14:
        var u=fposmod(i*.618+clock*3.6,1)
        var edge=1 if i%2 else -1
        var offset=edge*radius*(.66+.18*sin(i*17)+u*.47)
        var at=center+side*offset-dir*reach*u
        if grounded: at.y=minf(at.y,p.y-1)
        var end=at-dir*minf(reach,22*(1-u))
        var alpha=fade*(1-u*u)
        v.draw_line(at.round(),end.round(),Color(c,alpha),2 if i%3 else 1)
        if i%3==0: star(v,at,1,Color(LIGHT,alpha))

# A common warm rim marks danger even for icy or green regional species.
# Only the core is solid. Tails never extend back past the firing point.
static func bolt(v,b,reduced):
    # Enemy shots travel straight until reflection. Sample the same instant as
    # their caster, even when a 20 Hz snapshot replaced the entire bolt array.
    var lifetime=maxf(0,Combat.BOLT_LIFE-b.ttl)
    var lag=clampf(v.game.elapsed-v.visual_time,0,minf(lifetime,3.0/60))
    var age=lifetime-lag
    var p=b.pos-b.vel*lag-v.origin-Vector2(0,10)
    if not Rect2(Vector2(-48,-48),v.VIEW+Vector2(96,96)).has_point(p): return
    var f=b.owner
    var d=b.vel.normalized()
    var n=d.orthogonal()
    var c=hue(f)
    var r=7 if f.boss else 5
    var spin=age*10
    if not reduced:
        v.glow(p,19+r,Color(c,.68))
        var length=minf(age*b.vel.length(),38 if f.boss else 28)
        for j in 2:
            var points=PackedVector2Array()
            for i in 8:
                var u=i/7.0
                var y=sin(spin*1.7-6*u)*u*7
                if f.kind==1: y=sin(floorf(age*20)+i*17)*3
                elif f.kind==2: y=3*(1-u)
                points.append((p-d*length*u+n*y*(1 if j else -1)).round())
            v.draw_polyline(points,Color(c,.54 if j else .3),2 if j else 3)
        for i in 5:
            var u=fposmod(i*.618+age*3,1)
            var at=p-d*length*u+n*sin(i*36+spin)*u*10
            v.box(at.x,at.y,2,2,Color(LIGHT,1-u))
    p=p.round()
    v.draw_circle(p,r+2,SHADOW)
    v.draw_circle(p,r+1,FIRE)
    v.draw_circle(p,r,c)
    match f.kind:
        0: # A miniature eclipse with a rotating corona.
            v.draw_circle(p,r-1,SHADOW)
            for i in 4:
                var at=p+Vector2.from_angle(i*PI/2+spin)*r
                star(v,at,1,LIGHT)
            v.box(p.x-1,p.y-4,3,9,EYE)
            v.box(p.x,p.y-2,1,5,LIGHT)
        1: # A dart with a forked lightning wake.
            shard(v,p-d*r,d,2*r+4,r-1,SHADOW)
            v.draw_line((p-d*r).round(),(p+d*(r+2)).round(),LIGHT,2)
        2: # A tumbling chunk of hot ore.
            for i in 3:
                var dir=Vector2.from_angle(i*TAU/3+spin)
                shard(v,p+dir*2,dir,r+2,3,SHADOW)
            v.box(p.x-2,p.y-2,4,4,LIGHT)
        3: # Four petals around a poisonous seed.
            for i in 4:
                var at=(p+Vector2.from_angle(i*PI/2+spin)*r).round()
                v.draw_circle(at,3,SHADOW)
                v.draw_circle(at,2,c)
            star(v,p,3,LIGHT)

# Shards have staggered lifetimes. Their tips stay within the marked blast,
# including the clear island in the middle of a Crown or Flare.
static func eruption(v,p,inner,outer,t,c):
    var count=clampi(roundi(outer/4),10,32)
    for i in count:
        var u=clampf((t-.12*fposmod(i*.618,1))*1.14,0,1)
        var a=i*TAU/count
        var d=Vector2.from_angle(a)
        var width=outer-inner
        var reach=minf(width*.74,34+sin(i*47)*13)
        var tip=outer-reach*(1-u)*(1-u)
        var length=minf(tip-inner-2,reach*sin(pow(u,.65)*PI))
        if length<4: continue
        var at=p+d*(tip-length)
        shard(v,at,d,length,2+i%4,Color(c,1-u*u))
        var spark=p+Vector2.from_angle(a+.1)*(tip-2)
        star(v,spark,1,Color(LIGHT,1-u))

static func impact(v,pattern,p,t):
    if t>=1: return
    var fade=1-t*t
    var wave=1-(1-t)*(1-t)*(1-t)
    match pattern:
        "Rime": eruption(v,p,0,Combat.RIME_RADIUS,t,ICE)
        "Kiln": eruption(v,p,0,Combat.BURST_RADIUS.Kiln,t,FIRE)
        "Bloom":
            for i in 10:
                var d=Vector2.from_angle(i*TAU/10+t*.75)
                var at=p+d*(12+wave*40)
                shard(v,at,d,8+26*(1-t),3+5*(1-t),Color(PETAL,fade*.85))
                star(v,at+d*35,2,Color(LIGHT,fade))
        "Fault","Slam":
            var radius=Combat.BURST_RADIUS.get(pattern,Combat.SLAM_RADIUS)
            for i in 11:
                var d=Vector2.from_angle(i*TAU/11)
                var points=PackedVector2Array([p.round()])
                for j in range(1,6):
                    var ray=d.rotated(sin(i*7+j*15)*.13)
                    points.append((p+ray*radius*wave*j/5).round())
                v.draw_polyline(points,Color(SHADOW,fade),4)
                v.draw_polyline(points,Color(FIRE,fade),2)
                star(v,points[-1],2,Color(LIGHT,fade))
    if pattern=="Pulse" and not v.game.top: return
    var color=ICE if pattern in ["Pulse","Rime"] else PETAL if pattern=="Bloom" else FIRE
    for i in 24:
        var d=Vector2.from_angle(i*2.4)
        var reach=(Combat.BURST_RADIUS.get(pattern,52)-8)*(.79+.21*cos(i*16))
        var at=p+d*wave*reach
        v.box(at.x,at.y,2,2,Color(color,fade))
        if i%3==0: star(v,at,1,Color(LIGHT,fade))
