extends RefCounted

const Combat=preload("res://game/combat.gd")
const Camp=preload("res://game/camp_view.gd")
const DAWN=13.0
var pool=preload("res://game/spawning_pool.gd").new()
var time=0.0

func star(v,p,r,c):
    v.box(p.x-r,p.y,r*2+1,1,c)
    v.box(p.x,p.y-r,1,r*2+1,c)
    if r>=4: v.box(p.x-1,p.y-1,3,3,c)

func sky(v,f):
    var t=v.visual_time
    var strength=smoothstep(0,1.4,f.clock) if f.state=="awakening" else 1.0
    var eclipse=f.state=="windup" and f.pattern=="Eclipse"
    var p=f.pos-v.origin
    v.box(0,0,v.VIEW.x,v.VIEW.y,Color(.09,.01,.18,strength*(.68 if eclipse else .41)))
    v.glow(p-Vector2(0,50),190,Color(.65,.05,.44,.52*strength))
    for i in 65:
        var a=fposmod(i*.618+t*(.07+.013*(i%7)),1)
        var q=p+Vector2(sin(i*28.1)*(279-84*a)+sin(t+i)*8,58-320*a)
        star(v,q,1 if i%7==0 else 0,Color(1,.55,.41,sin(a*PI)*strength))
    if not eclipse: return
    var progress=f.clock/f.wind
    v.box(0,0,v.VIEW.x,v.VIEW.y,Color(1,.1,.22,.08+.19*progress))
    for side in [-1,1]:
        var x=Combat.beam_center(f.pos.x)-v.origin.x+side*Combat.BEAM_OFFSET
        var w=Combat.BEAM_WIDTH
        for i in 8:
            v.box(x-w+4*i,0,(w-4*i)*2,v.VIEW.y,"38ffd516")
        for edge in [-1,1]:
            v.box(x+w*edge,0,1,v.VIEW.y,v.AQUA)
            for i in 3:
                var y=p.y-42+roundf(3*sin(6*t))+i*8
                v.draw_line(Vector2(x+edge*6,y),Vector2(x,y+5),Color(v.IVORY),2)
        for i in 22:
            v.box(x+sin(i*17)*30,fposmod(53*i-t*(42+i*4),v.VIEW.y),1,2+i%7,"bdffe799")

# A seed pod made of hinged petals. Each plate has a dark face and a hot seam.
func plate(v,p,axis,length,width,facet,rim):
    var d=axis*length
    var n=axis.orthogonal()*width
    var tip=p+d
    var knee=p+.46*d+n
    var base=p-.18*d
    var edge=p+.35*d-n
    v.draw_colored_polygon(PackedVector2Array([base,knee,tip,edge]),Color("080b20"))
    v.draw_colored_polygon(PackedVector2Array([p,knee-.03*d,p+.9*d]),Color(facet))
    v.draw_line(knee,tip,Color(rim))
    v.draw_line(p+.3*d,p+.78*d,Color(facet))

func boss(v,f,p):
    var t=v.visual_time
    var emerge=f.state=="awakening"
    var k=smoothstep(.34,1.96,f.clock) if emerge else 1.0
    if emerge and f.clock<.92:
        v.sheet_for(f.native).draw(v,f.native,v.motion.death(f.clock),f.shell-v.origin,
            f.aim.x,f.scale,Color(1,1,1,1-smoothstep(.36,.9,f.clock)))
    var open=f.state=="open"
    var charge=f.clock/f.wind if f.state=="windup" else 0.0
    var rush=f.pattern=="Rush" and f.state=="strike"
    var tuck=1.0 if rush else smoothstep(.36,1,charge) if f.pattern=="Rush" else 0.0
    var height=20.0 if open else lerpf(42,17,tuck)
    var q=(p-Vector2(0,k*(height+sin(t*3)*3))).round()
    if rush and not v.fx.reduced:
        for i in range(1,5):
            var trail=q-f.aim*i*12
            v.glow(trail,31,Color(1,.18,.26,.66-.13*i))
            for side in [-1,1]:
                var at=trail+f.aim.orthogonal()*side*(8+2*i)
                v.draw_line(at,at-f.aim*15,Color(1,.72,.28,1-i*.19),2)
    var hue=v.AQUA if open else ["ff784d","ff3d80","ffbc40"][Combat.phase(f)-1]
    if f.flash>0: hue=v.IVORY
    v.glow(q,55+35*k,hue+"9c")
    if k<.06:
        star(v,q,6,v.IVORY)
        return
    # Roots spiral from the eye to the collision anchor on the arena floor.
    for side in [-1,1]:
        for j in 3:
            var last=q
            for i in range(1,19):
                var a=i/18.0
                var bend=sin(a*TAU+t*2+j*2)*a*(1-a)*47
                var at=q.lerp(p,a)+Vector2(side*((12+j*14)*a+bend),-absf(bend)*.72)*k
                v.draw_line(last,at,Color(v.INK),7-6*a)
                v.draw_line(last,at,Color(hue+"b0"))
                last=at
    var radius=(44+3*sin(t*2)+charge*6)*k*(1-.36*tuck)
    var phase=Combat.phase(f)
    for i in 3:
        var angle=i*TAU/3+t*.49
        var d=Vector2.from_angle(angle)
        var lit=i>=phase-1
        for j in [0,3]:
            v.draw_arc(q,radius+j,angle+.13,angle+TAU/3-.13,38,Color("ffc678bb" if lit else "d6768140"))
        if lit:
            var at=q+d*(radius+2)
            v.glow(at,14,hue)
            plate(v,at-d*6,d,14,5,hue,v.IVORY)
            star(v,at,2,v.IVORY)
    for layer in 2:
        for i in 12:
            var a=i*TAU/12+.26*layer+sin(t*.8+layer*PI)*.14
            var d=Vector2.from_angle(a)
            var size=36-9*layer+(12 if i%3==0 else 0)+4*sin(t*3+i)+charge*8
            plate(v,q+d*(13 if open else 6)*k,d,k*size*(.53 if open else 1-.45*tuck),9*k,
                "423060" if layer==0 else "722951",hue if layer else "bd6b99")
    v.draw_circle(q,21*k,Color("100d26"))
    for i in 24:
        var d=Vector2.from_angle(i*TAU/24+.12*sin(t))
        v.draw_line(q+20*d*k,q+(25+4*(i%2))*d*k,Color(hue+"b9"),1)
    if open:
        for side in [-1,1]:
            star(v,q+Vector2(25*side,0),4,v.AQUA)
    v.draw_arc(q,20*k,0,TAU,48,Color(hue),2)
    v.glow(q,32,hue+"b0")
    var lid=k*(1 if open else .59+.35*charge+.07*sin(3*t))
    for i in range(-18,19):
        var h=roundi(lid*17*(1-pow(absf(i)/18,1.6)))
        v.box(q.x+i*k,q.y-h,1,2*h+1,hue)
    v.draw_circle(q,10*lid,Color(v.IVORY))
    if open: star(v,q,13,"0f8568")
    else:
        var eye=q+Vector2(clampf(f.aim.x,-1,1)*4,0)
        for i in range(-3,4):
            var h=(13-abs(i)*3)*lid
            v.box(eye.x+i,eye.y-h,1,2*h+1,v.INK)
        star(v,eye+Vector2(3,-3),2,"ffffff")

func shatter(v,death):
    var a=clampf((v.game.elapsed-death.start)/death.duration,0,1)
    var p=death.pos-v.origin-Vector2(0,32)
    v.glow(p,75+160*a,"ffdd84")
    for i in 48:
        var d=Vector2.from_angle(i*2.4)
        var r=(1-pow(1-a,3))*(41+i%9*17)
        v.draw_line(p+d*r,p+d*(r+18*(1-a)),Color(v.IVORY,1-a),2)
    v.draw_arc(p,110*a,0,TAU,96,Color(v.AQUA,1-a),2)
    star(v,p,roundi(24-18*a),v.IVORY)
    if v.game.finale and not v.fx.reduced:
        v.box(0,0,v.VIEW.x,v.VIEW.y,Color(v.IVORY,smoothstep(.56,.96,a)))


func tick(v,dt):
    if time==0:
        v.score.silence()
        if not v.score.muted: v.score.dawn.play()
    time+=dt

func skip():
    if time>=DAWN: return false
    if time>.45: time=DAWN
    return true

func valley(v,cx,t,sunrise):
    var w=v.VIEW.x
    var sun=Vector2(cx+92,233-116*sunrise)
    for y in range(0,260,4):
        var a=Color("141238").lerp(Color("c35168"),smoothstep(0,200,y))
        var b=Color("4c6997").lerp(Color("ff9377"),smoothstep(0,138,y))
        b=b.lerp(Color("ffdb87"),smoothstep(114,194,y))
        v.box(0,y,w,4,a.lerp(b,sunrise))
    v.glow(sun,195,"ffbb72ed")
    for i in 12:
        var d=Vector2.from_angle(i*TAU/12+.12*sin(t*.22))
        v.draw_colored_polygon(PackedVector2Array([sun,sun+470*d,sun+470*d.rotated(.17)]),Color(1,.86,.5,.1*sunrise))
    v.draw_circle(sun,36,Color("fff9c7"))
    for i in 42:
        var x=fposmod(413*i+t*(1+i%3),w+100)-90
        var y=48+posmod(i*59,116)
        v.box(x,y,17+i%7*13,1+i%3,"fff4c052")
    for layer in 3:
        var color=["b26476","643d60","262649"][layer]
        for x in range(0,int(w),3):
            var u=float(x-cx)+47*layer
            var hill=sin(u*.03)*14+sin(u*.092)*5+sin(u*.67)*2+sin(u*.013)*15
            var y=roundi(192+layer*29-absf(x-cx)*(.22+.04*layer)+hill)
            v.box(x,y,3,269-y,color)
            if layer==2:
                var h=8+int(absf(sin(x*1.24))*23)
                for j in 3: v.box(x-j,y-h+j*4,2+j*2,h-j*4,color)
    for i in 17:
        var y=262+i*5
        v.box(0,y,w,5,Color("403557").lerp(Color("0a152f"),i/16.0))
        v.box(sun.x+sin(i+t*1.8)*17-i*4,y,20+7*i,1,"ff91664a")
    for i in 132:
        var x=fposmod(71*i+sin(t*1.3+i*.4)*6,w)
        var y=262+posmod(i*17,56)
        v.box(x,y,i%18+2,1,"de928236" if i%4 else "ffd88c77")
    for i in 7:
        var x=cx+fposmod(42+i*12+t*15,w+80)-w*.5-40
        var y=91+sin(i*17)*11+7*sin(i+t)
        for side in [-1,1]:
            v.draw_line(Vector2(x,y),Vector2(x+side*4,y+2*sin(t*6+i)-1),Color("482545"))

# The boughs grow from connected cubic arcs. Flecks, bark and moss use stable
# indices so their silhouettes don't reroll between presentation frames.
func branch(v,start,b,c,end,width,growth):
    if growth<=0: return
    var points=[]
    for i in 33:
        var a=minf(growth,i/32.0)
        points.append(start.bezier_interpolate(b,c,end,a))
        if a>=growth: break
    # Finish each ridge before adding the next so short segments join cleanly.
    for ridge in 4:
        var ink=Color(["201831","65304b","b75648","ffbe69"][ridge])
        for i in range(1,points.size()):
            var r=width*(1-.89*i/32.0)
            var offset=Vector2([0,.12,.25,.34][ridge]*r,0)
            var size=maxf(1,r*[1,.55,.29,.09][ridge])
            var from=points[i-1]+offset
            v.draw_line(from,points[i]+offset,ink,size)
            if size>2: v.draw_circle(from,size*.5,ink)

func leaves(v,p,seed_id,k,t):
    if k<.04: return
    for i in 11:
        var x=p.x+sin(i*41+seed_id)*k*35
        var y=p.y+k*(cos(13*i)*8+6)
        var h=k*(9+posmod(i*43+seed_id,36))
        v.box(x,y,1,h,"17343e")
        for j in 5:
            v.box(x+sin(j*2+t)*1.3,y+j*h/5,2,3,"55b07a")
        if i%3==0: star(v,Vector2(x,y+h),1,v.GOLD)
    for i in 26:
        var dx=sin(71*i+seed_id)*31
        var x=p.x+k*dx
        var y=p.y+k*(absf(dx)*.28+sin(i*13)*10)+sin(i+t*2)
        var size=k*(8+posmod(17*i+seed_id,10))
        for j in 6:
            var half=size*[.54,.9,1,.96,.77,.43][j]
            v.box(x-half,y-j*size*.25,half*2,ceilf(size*.25)+1,
                ["10283b","145051","18805c","33ac6b","8dd968","ffeb83"][j])
        v.box(x-2,y-size*1.5,4,2,v.IVORY)

func tree(v,p,t):
    var k=smoothstep(3.2,7.8,t)
    if not k: return
    var crown=p+Vector2(-8,-141)
    for side in [-1,1]:
        for i in 3:
            var a=smoothstep(5.1+i*.68,7.6+i*.55,t)
            var joint=p.bezier_interpolate(p+Vector2(-47,-54),p+Vector2(42,-81),crown,.33+i*.21)
            var end=p+Vector2(side*(120-i*35)+sin(i*3+side)*12,-89-i*31+side*13)
            if a>0:
                branch(v,joint,joint+Vector2(26*side,-49),end+Vector2(-14*side,51),end,14-i*2,a)
                if a>.84: branch(v,end.lerp(joint,.33)+Vector2(0,5),end,end,end+Vector2(15*side,-32),5,smoothstep(.84,1,a))
    branch(v,p,p+Vector2(-47,-54),p+Vector2(42,-81),crown,32,k)
    for side in [-1,1]:
        for i in 3:
            var a=smoothstep(3.4+i*.18,5.9,t)
            if a>0:
                branch(v,p+Vector2(-6,-10),p+Vector2(27*side,-36+i*16),
                    p+Vector2(43*side,16-i*8),p+Vector2((75-i*18)*side,6+i*3),12-i*2,a)
        for i in 3:
            var end=p+Vector2(side*(120-i*35)+sin(i*3+side)*12,-89-i*31+side*13)
            leaves(v,end,i+side*7,smoothstep(7.1+i*.54,9.1+i*.55,t),t)
    leaves(v,crown+Vector2(-3,-21),13,smoothstep(8.4,10.2,t),t)
    var heart=p+Vector2(-5,-30)
    v.glow(heart,31,"3cffeaae")
    star(v,heart,roundi(6*k),v.AQUA)
    star(v,heart,2,v.IVORY)

func draw(v,party=null):
    var t=time
    var cx=v.VIEW.x*.5
    var rise=smoothstep(2.6,9.6,t)
    var p=Vector2(cx,236+20*rise)
    v.visual_time=t
    valley(v,cx,t,rise)
    if rise<1:
        v.draw_texture_rect_region(v.art.worlds,Rect2(Vector2.ZERO,v.VIEW),Rect2(0,0,512,288),Color(1,1,1,1-rise))
        v.box(0,0,v.VIEW.x,v.VIEW.y,Color(.01,.03,.1,.67*(1-rise)))
    pool.time=t
    pool.platform(v,cx-32,p.y)
    pool.pool(v,p)
    tree(v,p,t)
    for i in 90:
        var a=fposmod(t*(.05+.01*(i%5))+i*.618,1)
        var at=p+Vector2((35+rise*230)*sin(i*7.23)+14*sin(6*a+i),-a*264)
        star(v,at,i%3 if i%4==0 else 0,Color(1,.99,.65,sin(a*PI)*(.3+.7*rise)))
    if t<4.5:
        var fall=smoothstep(.3,3.2,t)
        var seed=p+Vector2(23*sin(fall*TAU),-194)*(1-fall)
        v.glow(seed,48,"ffb04f")
        star(v,seed,8,v.IVORY)
        if not v.fx.reduced:
            v.box(0,0,v.VIEW.x,v.VIEW.y,Color(v.IVORY,1-smoothstep(.0,1.25,t)+.6*maxf(0,1-absf(t-3.2))))
    var bodies=[]
    if party:
        for a in party.actors: bodies.append(a.body())
    else:
        for family in v.game.forms: bodies.append(v.game.body(family))
    for i in bodies.size():
        var k=smoothstep(8+i*.53,8.7+i*.53,t)
        if k<=0: continue
        var side=-1 if i%2==0 else 1
        var foot=p+Vector2(side*(48+47*floori(i/2.0)),9 if i<2 else -5)
        if bodies[i]==1: foot.y-=31
        if k>.45: Camp.companion(v,bodies[i],-side,foot-Vector2(0,22*sin(k*PI)),t)
        if k<1: v.glow(foot-Vector2(0,16),42,Color(v.IVORY,sin(k*PI)))
        if party: v.label_at(foot.x,foot.y+4,"P%d"%(i+1),v.COLORS[i],1,true)
    v.box(0,0,v.VIEW.x,39,v.INK)
    v.box(0,321,v.VIEW.x,39,v.INK)
    if t>10.7:
        var a=smoothstep(10.7,12,t)
        v.label_at(cx,11,"Dawn returns",Color(v.IVORY,a),2,true)
        var lit=v.game.Lanterns.complete_count(v.game)
        var line="Nightshade folds its leaves. The well sings again."
        if lit: line="Nightshade sleeps. "+("A lamp burns" if lit==1 else "%d lamps burn"%lit)+" beside the well."
        v.label_at(cx,29,line,Color(v.AQUA,a),1,true)
        for side in [-1,1]:
            star(v,Vector2(cx+92*side,18),4,Color(v.GOLD,a))
            v.box(cx+side*115-14,18,28,1,Color(v.GOLD,a))
    if t>=DAWN:
        var text="Seed %d    Level %d    %d forms"%[v.game.world_seed,v.game.level,bodies.size()]
        var action="{confirm} Keep forms and gear    {new} "+("New cave" if v.direct else "Title")
        if party:
            text="Expedition complete    Seed %d"%v.game.world_seed
            action="{confirm} Return" if v.has_method("return_lan") else "{confirm} Play again"
        v.label_at(cx,327,text,v.GOLD,1,true)
        v.label_at(cx,343,action,v.AQUA,1,true)
    elif t>1:
        v.label_at(cx,336,"{confirm} Skip",v.DIM,1,true)
