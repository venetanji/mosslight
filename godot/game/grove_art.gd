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

static func seeds(v,site,base,phase):
    for i in 3:
        var p=base+Vector2(site.STATIONS[i],0)
        var n=site.pattern.find(i)
        var lit=n<phase
        if lit: v.glow(p-Vector2(0,20),33,"74ff9988")
        sprite(v,AWAKE if lit else POD,p)
        v.label_at(p.x,p.y-26,str(n+1),v.AQUA if lit else v.IVORY,1,true)

static func ore(v,t,base,phase,age):
    if phase<2: sprite(v,VEIN if phase==0 else CRACKED,base+Vector2(176,0))
    var u=0.0 if phase<2 else smoothstep(0,.65,age) if phase==2 else 1.0
    var moth=base+Vector2(176+80*u,-44+9*u-26*sin(u*PI)+4*sin(t*4))
    v.glow(moth,21,"ffbd5099")
    # Sweep each forewing around the thorax. Leave the antennae upright.
    var beat=0.0 if v.fx.reduced else .5-.5*cos(t*TAU*6)
    for side in [-1,1]:
        v.draw_set_transform(moth.round(),side*beat*.68,Vector2(side*(1-.42*beat),1))
        v.draw_texture_rect_region(SHEET,Rect2(1,-9,10,16),Rect2(221,51,10,16))
    v.draw_set_transform(Vector2.ZERO)
    v.draw_texture_rect_region(SHEET,Rect2(moth.round()-Vector2(3,9),Vector2(6,15)),Rect2(217,51,6,15))
    sprite(v,AWAKE if phase>=3 else SPROUT,base+Vector2(256,0))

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
    var age=INF if v.fx.reduced else maxf(0,v.visual_time-site.changed_at)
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
        site.STONE: track(v,g,site,base,phase,age)
        site.SEEDS: seeds(v,site,base,phase)
        site.ORE: ore(v,v.visual_time,base,phase,age)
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
