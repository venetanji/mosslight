extends RefCounted

# The pool belongs to the title, before a run or checkpoint exists.
const WATER=246
const GATE=138
const DROP=1.35
const BORN=2.35
const EXIT=.48
var time=0.0
var x=0.0
var direction=1
var moving=false
var approach=false
var leaving=0.0

func choose(v,k):
    if leaving>0: return
    if k in [KEY_X,KEY_ESCAPE]:
        v.score.silence()
        v.title.home(v.book)
    elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] and v.title.lock<=0:
        if time<BORN:
            time=BORN
            v.score.cue("feather")
        else:
            approach=true

func tick(v,dt):
    var before=time
    time+=dt
    if before<DROP and time>=DROP: v.score.play_effect("shift",.78)
    if before<BORN and time>=BORN: v.score.play_effect("bell",1.25)
    if time<BORN: return
    if leaving>0:
        leaving+=dt
        if leaving>=EXIT:
            v.new_run(v.title.difficulty)
            v.opening=v.REVEAL_TIME
            v.score.cue("door")
        return
    var axis=v.axis(KEY_RIGHT,KEY_D)-v.axis(KEY_LEFT,KEY_A)
    if not axis: axis=signi(roundi(v.pad.movement().x))
    if approach: axis=1
    var old=x
    x=clampf(x+axis*dt*140,-94,GATE)
    moving=x!=old
    if axis: direction=axis
    if approach and x>=GATE:
        leaving=dt
        v.score.play_effect("absorb",.85)

func ring(v,p,rx,ry,color,width=1):
    var points=PackedVector2Array()
    for i in 65:
        points.append((p+Vector2.from_angle(i*TAU/64)*Vector2(rx,ry)).round())
    v.draw_polyline(points,Color(color),width)

func platform(v,center,y):
    # One continuous moss bank. The pool's water spills over the island lip.
    for i in 20:
        var edge=maxi(0,abs(10-i)-8)
        var at=Vector2(center-128+16*i,y-5+edge*8)
        v.draw_texture_rect_region(v.art.tiles,Rect2(at,Vector2(16,64)),Rect2(i%4*16,0,16,64))
    for i in 6:
        v.box(center-128,y+29+i*5,320,5,Color(.02,.08,.16,.12+i*.13))
    v.box(center-128,y+59,320,22,"071328")
    for i in 82:
        var u=fposmod(i*71+sin(time*1.7+i)*6,400)-170
        var row=i%27
        v.box(center+u,y+77+row,3+i%15,1,Color(.25,.72,.80,.15+.13*sin(i+time*2)))

func pool(v,p):
    v.glow(p,130,"38edba69")
    for y in range(-15,16):
        var w=roundi(sqrt(1.0-y*y/240.0)*77)
        v.box(p.x-w,p.y+y,w*2,1,"124559" if y<-4 else "126068" if y<6 else "207977")
    ring(v,p,78,16,"173545",4)
    ring(v,p,77,15,"81f1c2",2)
    for i in 3:
        var a=fposmod(time*.48+i/3.0,1)
        ring(v,p,8+68*a,2+13*a,Color(.62,1,.89,1-a))
    for i in 26:
        var u=sin(i*8+time*.7)*55
        v.box(p.x+u,p.y+sin(i*17+time)*8,3+i%6,1,Color(.55,1,.88,.33+.32*sin(i+time*3)))
    for i in 9:
        var x=p.x-18+i*4
        var h=64+sin(time*2+i*7)*4
        v.box(x,p.y+14,4,h,Color(.12,.68,.68,.42+.25*sin(i)))
        v.box(x,p.y+15+fposmod(time*38+i*13,57),1,6,"baffea8e")
        v.box(x+sin(i)*4,p.y+78+sin(i+time*3)*2,6,1,"80dfd9ad")
    v.glow(p+Vector2(0,78),38,"5dffcc55")
    for i in 3:
        var a=fposmod(time*.52+i/3.0,1)
        ring(v,p+Vector2(0,79),19+36*a,1+6*a,Color(.45,1,.86,.48*(1-a)))
    # Two unfurling leaves echo the silhouette of the title sprout.
    for side in [-1,1]:
        var base=p+Vector2(side*68,6)
        for i in 12:
            var width=roundi(1+sin(PI*i/12)*3)
            v.box(base.x+i*side-width,base.y-i,2*width,1,"197f64")
            v.box(base.x+i*side,base.y-i,width,1,"7fe798")
        v.box(base.x-4,base.y-4,8,3,"ffaf5c")
        v.box(base.x-2,base.y-7,4,5,v.IVORY)
        v.glow(base,18,"ffd5707f")

func portal(v,p,energy):
    # The arch stays dark until the slime lands.
    var eye=p-Vector2(0,41)
    v.glow(eye,86,Color(1,.56,.24,energy*.6))
    for j in range(-39,40):
        var w=ceili(25*sqrt(1.0-j*j/1600.0))
        v.box(eye.x-w,eye.y+j,w*2,1,"0a1229")
        var inner=roundi(w*energy)
        if inner>0:
            v.box(eye.x-inner,eye.y+j,2*inner,1,Color(.35,.17,.26,.8))
            v.box(eye.x-inner,eye.y+j,2,1,v.GOLD)
            v.box(eye.x+inner-2,eye.y+j,2,1,v.GOLD)
    for i in 18:
        var a=i*TAU/18
        var stone=eye+Vector2(33*cos(a),47*sin(a))
        v.draw_set_transform(stone.round(),Vector2(-33*sin(a),47*cos(a)).angle())
        v.box(-8,-6,16,13,"0b1529")
        v.box(-7,-5,14,10,"33415d")
        v.box(-6,-5,12,3,"546580")
        v.box(-6,3,12,2,"946350")
        if i%3==0: v.box(-1,-2,3,4,Color(1,.78,.38,energy))
    v.draw_set_transform(Vector2.ZERO)
    v.box(p.x-31,p.y-5,62,7,"182035")
    v.box(p.x-27,p.y-5,54,2,"9d7959")
    if energy<=0: return
    for i in 18:
        var u=fposmod(i*.63+time*.43,1)
        var w=(9+i%10)*sin(u*PI)
        v.box(eye.x+w*sin(time*2+i*7),p.y-u*77,1,3,Color(1,.78,.45,energy*sin(u*PI)))
    v.glow(eye,44,Color(1,.61,.27,energy))
    var seed=eye+Vector2(0,sin(time*2)*3)
    for j in range(-10,11):
        var w=1+floori((10-abs(j))*.55)
        v.box(seed.x-w,seed.y+j,2*w,1,Color(1,.93,.66,energy))
    v.glow(seed,16,Color(1,.85,.45,energy))

func draw(v,light):
    var cx=v.VIEW.x*.5
    var reduced=v.fx.reduced
    var rise=1.0 if reduced else smoothstep(0,.78,time)
    var water=Vector2(cx,WATER+roundf((1-rise)*135))
    var gate=water+Vector2(GATE,0)
    var ready=smoothstep(1.9,BORN,time)
    var contact=clampf((time-DROP)/.92,0,1)
    var burst=sin(contact*PI)
    v.box(0,0,v.VIEW.x,360,Color(.025,.055,.14,.24*rise))
    if not reduced:
        for i in 7:
            var w=5+i*7
            v.draw_colored_polygon(PackedVector2Array([Vector2(cx-w*.36,0),Vector2(cx+w*.36,0),
                water+Vector2(w*1.65,0),water-Vector2(w*1.65,0)]),Color(.38,1,.82,rise*(.026+.016*burst)))
    platform(v,cx,water.y)
    portal(v,gate,ready)
    pool(v,water)
    if not reduced and time>DROP+.5 and time<BORN:
        var link=(time-DROP-.5)/(BORN-DROP-.5)
        var spark=water.lerp(gate-Vector2(0,41),link)-Vector2(0,72*sin(PI*link))
        v.glow(spark,23,"ffd478")
        v.box(spark.x-1,spark.y-2,3,5,v.IVORY)
    if time<DROP:
        var u=clampf(time/DROP,0,1)
        var start=Vector2(cx,light.y)
        for i in range(10,-1,-1):
            var a=maxf(0,u-i*.019)
            var q=start.lerp(Vector2(cx,WATER),a*a)
            if not reduced: q.x+=sin(a*TAU)*25*sin(a*PI)
            if i==0: v.title.draw_light(v,q.round(),1)
            elif not reduced: v.box(q.x-1,q.y-2,2,4,Color(.54,1,.82,1-i*.09))
        return
    if not reduced and contact<1:
        v.glow(water,90+burst*94,Color(.48,1,.78,burst))
        for i in 24:
            var h=32+posmod(73*i,60)
            var q=water+Vector2((i-11.5)*6*contact,-4*h*contact*(1-contact))
            v.box(q.x,q.y,2,3,v.IVORY if i%4==0 else v.AQUA)
        ring(v,water,79*contact,16*contact,"baffed",2)
    var birth=smoothstep(DROP+.09,DROP+.57,time)
    var jump=0 if reduced else maxf(0,1-pow((time-DROP-.52)/.39,2))*38
    var fade=smoothstep(0,EXIT,leaving)
    var feet=water+Vector2(x,-jump-35*fade)
    var size=2.0*birth*(1-fade)
    if size>0:
        v.shadow(water+Vector2(x,0),size*(10-jump*.16))
        v.glow(feet-Vector2(0,18),61,"67ffc18a")
        v.sprite(0,3,Vector2(direction,0),feet,"run" if moving else "idle",time*(12 if moving else 6),size,Color.WHITE)
    if time>=BORN:
        var ink=smoothstep(BORN,BORN+.6,time)*(1.0-fade)
        v.label_at(cx,48,"The well has forgotten morning.",Color(v.IVORY,ink),1,true)
        v.label_at(cx,64,"Carry their voices to the root.",Color(v.AQUA,ink),1,true)
    if time>=BORN and not approach and not v.touch.browser:
        v.label_at(gate.x,gate.y-116,"{door} Enter",v.IVORY,1,true)
    if leaving>0:
        if reduced: v.box(0,0,v.VIEW.x,360,Color(.03,.06,.13,fade))
        else: v.fx.reveal(v,gate-Vector2(0,40),1.0-fade)
