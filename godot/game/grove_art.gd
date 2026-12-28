extends RefCounted

const SHEET=preload("res://game/grove.png")
enum { ARCH, PRESS, CHAIN, VINE, LOCK, PLATE, POD, AWAKE, SPROUT, BUD, BLOOM, VEIN, CRACKED, MOTH, FLAP }

static func sprite(v,id,p,height=40):
    var src=Rect2(id%8*40,id/8*40,40,height)
    v.draw_texture_rect_region(SHEET,Rect2(p.round()-Vector2(20,40),src.size),src)

static func strand(v,id,x,y,length):
    for i in range(0,length,40):
        sprite(v,id,Vector2(x,y+i+40),mini(40,length-i))

static func lamps(v,p,count,spacing):
    for i in 3:
        var q=p+Vector2((i-1)*spacing,0)
        v.box(q.x-1,q.y-1,3,3,"97ffb3" if i<count else "ac724b")
        if i<count: v.glow(q,10,"7affb956")

static func track(v,g,site,base,phase,age):
    var y=base.y+(5 if g.top else 1)
    var start=base.x+site.weight(0)+8
    var plate=base.x+site.weight(site.OPEN)+8
    v.box(start-8,y-4,plate-start+8,5,"111627")
    for x in range(start,plate,8):
        v.box(x-7,y-3,6,2,"8f734f")
    for i in 3:
        var x=start+i*site.STRIDE
        v.box(x-5,y-4,11,4,"6df4b3" if i<phase else "d99b4d")
    var open=phase>=site.OPEN
    sprite(v,PLATE,Vector2(plate,y+(4 if open else 0)))
    v.glow(Vector2(plate,y-3),20,"75ffb66d" if open else "ffae374b")
    if phase==site.CLAIMED: return
    var travel=smoothstep(0,.14,age) if phase>0 else 1.0
    var sink=smoothstep(.14,.29,age) if open else 0.0
    if sink>=1: return
    var x=roundf(base.x+site.weight(phase)+8-site.STRIDE*(1-travel))
    var top=base.y-(48 if g.top else 160)
    var length=96 if g.top else 160
    strand(v,CHAIN,x,top,roundi(length*(1-sink)))
    sprite(v,PRESS,Vector2(x,y+roundf(sink*34)),roundi(40-sink*34))
    v.glow(Vector2(x,y-16),22,"ffc45142")

# The needle and the collision window sample the same simulation clock.
static func dial(v,g,site,base,phase):
    var p=base+Vector2(123,-96 if g.top else -111)
    var ready=site.aligned(g,phase) and g.door_cooldown<=0
    var tint="91ffbb" if ready else "ffc169"
    var notch=p.x+roundi(132*site.NOTCHES[site.pattern[phase]])
    var radius=roundi(132*site.WINDOWS[phase])
    var x=p.x+roundi(132*site.needle(g,phase))
    v.panel(p.x-9,p.y-8,151,17)
    v.box(p.x,p.y-1,133,3,"594a4b")
    for tick in 13: v.box(p.x+11*tick,p.y-2,1,5,"a9865e")
    v.box(notch-radius,p.y-4,radius*2+1,9,"286154")
    for side in [-1,1]: v.box(notch+side*radius,p.y-5,2,11,"84ffc0")
    v.glow(Vector2(x,p.y),17,"88ffbd88" if ready else "ffc45566")
    v.box(x-2,p.y-6,5,13,"0c192a")
    v.box(x-1,p.y-5,3,11,tint)
    for n in 3:
        v.box(x-3+n,p.y-11+n,7-2*n,1,tint)
    lamps(v,p+Vector2(66,15),phase,9)

static func seeds(v,g,site,base,phase):
    var row=base.y-(90 if g.top else 85)
    var bulbs=site.bulbs(g.checkpoint)
    var chosen=site.seed_at(g.pos-site.origin) if phase<site.OPEN and g.ground else -1
    var linked=site.LINKS[chosen] if chosen>=0 else 0
    var left=base.x+site.STATIONS.front()
    var span=site.STATIONS.back()-site.STATIONS.front()
    v.box(left,row-1,span,3,"0c1524")
    v.box(left,row,span,1,"507472")
    for i in 4:
        var p=base+Vector2(site.STATIONS[i],0)
        var lit=bulbs&(1<<i)
        var preview=linked&(1<<i)
        var color="85ffb5" if lit else "796289"
        if lit: v.glow(p-Vector2(0,17),33,"74ff9988")
        sprite(v,AWAKE if lit else POD,p)
        # Leaves along each root connect the switches to their lamps.
        for n in range(14,roundi(p.y-row)-29,5):
            v.box(p.x+(1 if n%2 else -1),row+n,2,2,"ffd779" if preview else "466663")
        if lit: v.glow(Vector2(p.x,row),21,"87ffad99")
        for j in range(-8,9):
            var w=8-absi(j)
            v.box(p.x-w,row+j,2*w+1,1,"0a1525")
            if w>1: v.box(p.x-w+1,row+j,2*w-1,1,color)
            if w>3: v.box(p.x-w+2,row+j,2*w-3,1,"dcffb1" if lit else "1e223a")
        if preview:
            for side in [-1,1]:
                v.box(p.x+side*11,row-4,1,9,"ffc065")
                for end in [-1,1]: v.box(p.x+side*10,row+end*5,2,1,"ffc065")

static func ring(v,center,color,active):
    v.glow(center,25,Color(color, .32 if active else .12))
    for i in 24:
        var p=(center+Vector2.from_angle(TAU*i/24)*18).round()
        v.box(p.x-2,p.y-2,5,5,"111829")
        v.box(p.x-1,p.y-1,3,3,color if active or i%2==0 else "33565a")

static func ore(v,g,site,base,phase):
    var t=v.visual_time
    var vein=base+site.vein()
    var a=base+site.hoop(g.top,false)
    var b=base+site.hoop(g.top,true)
    var lift=Vector2(0,24 if g.top else 10)
    var moth=vein-Vector2(0,40)
    if phase==0:
        sprite(v,VEIN,vein)
    elif phase<site.OPEN:
        if g.top:
            for pos in [a,b]:
                v.box(pos.x-6,pos.y,13,1,"9ae4bd")
                for j in range(3,15,4): v.box(pos.x,pos.y-j,1,2,"8adcad")
        a-=lift
        b-=lift
        for i in range(1,10):
            var point=a.lerp(b,i*.1).round()
            v.box(point.x-1,point.y-1,2,2,"ebc575")
        ring(v,a,"ffc468",phase==1)
        ring(v,b,"88ffcf",phase==2)
        v.label_at(a.x,a.y-5,"{jump}",v.IVORY,1,true)
        v.label_at(b.x,b.y-5,"{dash}",v.IVORY,1,true)
        moth=(a if phase==1 else b)-Vector2(0,31)
    else:
        moth=base+Vector2(282,-42)
    moth.y+=4*sin(t*4)
    v.glow(moth,21,"ffbd5099")
    # Sweep each forewing around the thorax. Leave the antennae upright.
    var beat=0.0 if v.fx.reduced else .5-.5*cos(t*TAU*6)
    for side in [-1,1]:
        v.draw_set_transform(moth.round(),side*beat*.68,Vector2(side*(1-.42*beat),1))
        v.draw_texture_rect_region(SHEET,Rect2(1,-9,10,16),Rect2(221,51,10,16))
    v.draw_set_transform(Vector2.ZERO)
    v.draw_texture_rect_region(SHEET,Rect2(moth.round()-Vector2(3,9),Vector2(6,15)),Rect2(217,51,6,15))
    if phase>0: sprite(v,SPROUT,vein)

static func draw(v,g,site,at):
    var phase=site.step_at(g.checkpoint)
    var kind=site.sites[g.checkpoint].kind
    v.glow(at-Vector2(0,13),37,"74e2bc77")
    sprite(v,ARCH,at)
    lamps(v,at-Vector2(0,30),3 if not site.inside else phase,8)
    if not site.inside:
        if g.pos.distance_to(site.portal(g))<92: v.label_at(at.x,at.y-62,site.NAMES[kind],v.AQUA,1,true)
        return
    var base=(site.origin-v.origin).round()
    var now=site.clock(g) if g.world.party else v.visual_time
    var age=INF if v.fx.reduced else maxf(0,now-site.changed_at)
    var gate=base+Vector2(site.GATE+8,-48 if g.top else -160)
    var height=96 if g.top else 160
    var open=phase>=site.OPEN
    var lift=smoothstep(.14,.42,age) if phase==site.OPEN else float(open)
    strand(v,VINE,gate.x,gate.y,roundi(height*(1-lift)))
    if not open:
        var lock=gate+Vector2(0,24 if g.top else height/2)
        sprite(v,LOCK,lock+Vector2(0,20))
        lamps(v,lock,phase,5)
    match kind:
        site.STONE:
            track(v,g,site,base,phase,age)
            if not open: dial(v,g,site,base,phase)
        site.SEEDS: seeds(v,g,site,base,phase)
        site.ORE: ore(v,g,site,base,phase)
    var flower=(site.bloom(g)-v.origin).round()
    if not open:
        sprite(v,BUD,base+Vector2(384,0))
    elif phase==site.OPEN:
        if g.top:
            for i in 6:
                var x=base.x+320+posmod(i*17+int(v.visual_time*24),56)
                v.box(x,base.y-16+i*6,6,1,"71e9e5")
        v.glow(flower-Vector2(0,22),42,"ffbc4699")
        sprite(v,BLOOM,flower)
    else: sprite(v,SPROUT,flower)
    var msg=site.hint(g)
    var half=ceilf(v.label_width(v.label_parts(msg))*.5)+8
    v.panel(v.VIEW.x*.5-half,v.VIEW.y-64,half*2,20)
    v.label_at(v.VIEW.x*.5,v.VIEW.y-58,msg,v.IVORY,1,true)
    if not v.touch.browser or site.target(g)!="Back":
        v.label_at(at.x,at.y-62,"Back",v.AQUA,1,true)
