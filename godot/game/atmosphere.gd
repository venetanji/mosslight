extends RefCounted

const Combat=preload("res://game/combat.gd")
const AttackArt=preload("res://game/attack_art.gd")
const Travel=preload("res://game/travel.gd")
var VIEW=preload("res://game/cavern.gd").VIEW
const PANEL=Vector2(512,288)
const PAN_SCALE=.65
const ROCK_SIZE=Vector2(896,480)
var backdrop=ColorRect.new()
var light=ColorRect.new()
var lights=preload("res://game/scene_lights.gd").new()
var weather=preload("res://game/weather.gd").new()
var reduced="--reduced-fx" in OS.get_cmdline_user_args()

func attach(view):
    VIEW=view.VIEW
    for layer in [backdrop,light]:
        layer.size=VIEW
        layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
        layer.z_index=-1 if layer==backdrop else 1
        layer.material=ShaderMaterial.new()
        var file="vault" if layer==backdrop else "light"
        layer.material.shader=load("res://game/"+file+".gdshader")
        layer.material.set_shader_parameter("view_size",VIEW)
        view.add_child(layer)
    backdrop.material.set_shader_parameter("cavern",view.art.worlds)
    backdrop.material.set_shader_parameter("panel_size",PANEL)
    backdrop.material.set_shader_parameter("pan_scale",PAN_SCALE)
    backdrop.material.set_shader_parameter("grottoes",preload("res://game/grottoes.png"))

func update(g,cam,player,t):
    var room=g.checkpoint
    var id=g.cave.region(room)
    var spring=not g.top and room==0 and id==0
    backdrop.visible=true
    light.visible=g.mode=="play"
    backdrop.material.set_shader_parameter("spring",spring)
    backdrop.material.set_shader_parameter("panel_origin",Vector2(id%4,id/4)*PANEL)
    var bounds=g.cave.rooms[room]
    var ratio=((cam+VIEW*.5-bounds.position)/bounds.size).clamp(Vector2.ZERO,Vector2.ONE)
    var offset=ratio*(PANEL-VIEW*PAN_SCALE)
    var outside=id not in g.cave.Regions.INTERIORS
    backdrop.material.set_shader_parameter("outside",outside)
    if outside:
        var variant=posmod(g.world_seed+room*3+id*5+g.depth,8)
        var rock=Vector2(variant%4,variant/4)*ROCK_SIZE
        # Keep the same framing on phones. The closer rock travels faster than the horizon.
        var shift=ratio-Vector2(.5,.5)
        backdrop.material.set_shader_parameter("rock_panel",rock)
        rock+=(ROCK_SIZE-VIEW)*.5+shift*Vector2(248,112)
        offset=(PANEL-VIEW*PAN_SCALE)*.5+shift*Vector2(76,38)
        backdrop.material.set_shader_parameter("rock_origin",rock.round())
        backdrop.material.set_shader_parameter("bounce",Color(g.cave.Regions.HUE[id]))
    if spring:
        offset=Vector2(clampf(15+cam.x*.15,12,84),-76+cam.y*.21)
        backdrop.material.set_shader_parameter("seconds",t)
    backdrop.material.set_shader_parameter("scroll",offset)
    lights.update(light.material,g,Rect2(cam,VIEW),player,t,reduced)

# Keep the rift over the committed exit, even when the slime runs away.
# Little rocks lift faster as the ground gives way. The eyes blink once.
func rupture(v,p,t,progress):
    var hot=progress>.72
    var alpha=Combat.warning_alpha(progress)
    var light_color=Color("fff296" if hot else "ff904d",alpha)
    var width=6+roundi(progress*5)
    v.glow(p,18+progress*17,Color("ff743d" if hot else "ff5118",alpha))
    v.box(p.x-width,p.y-2,width*2+1,4,Color("180e24",alpha))
    for j in range(-width,width+1,3):
        var h=absi(j*7)%4
        v.box(p.x+j-1,p.y-2+h,4,2,light_color)
        v.box(p.x+j,p.y-3+h,2,1,Color("fff9c6",alpha))
    # Throw grit past the player's outline when they stand on the seam.
    # The seam itself stays narrow enough to fit the smallest ledge.
    for i in range(10):
        var side=1 if i%2 else -1
        var life=fposmod(t*2+progress*progress+floori(i/2.0)*.37,1)
        var x=p.x+side*(7+life*(13+i))
        var y=p.y-3-(9+progress*(i+11))*4*life*(1-life)
        v.box(x-1,y-1,4,4,Color("321e32",alpha))
        v.box(x,y,2,2,light_color if i%4<2 else Color("dc8556",alpha))
        if i%4<2: v.box(x,y,2,1,Color("fff8bc",alpha))
    if progress<1 and (progress<.43 or progress>.54):
        for side in [-1,1]:
            var x=p.x+side*4
            v.box(x-3,p.y-7,7,6,Color("150f28",alpha))
            v.box(x-2,p.y-5,4,2,light_color)
            v.box(x+side*2,p.y-6,1,2,light_color)

func steam(v,p,t):
    for i in range(11):
        var age=fposmod(t*.39+i*.17,1.0)
        var drift=sin(age*5.0+i*2)*7+age*11
        var q=p+Vector2(drift,-age*44)
        v.glow(q,6+int(age*14),Color(.67,1.0,.95,.23*(1-age)))
        if i%3==0: v.box(q.x,q.y,1,2,Color(.6,1,.9,.7*(1-age)))

func spring(v,p,t):
    # Shallow puddle with a broken shoreline and travelling wavelets.
    for y in range(-8,9):
        var w=roundi(sqrt(65-y*y)*4+sin(y*8)*2)
        v.box(p.x-w,p.y+y,w*2,1,"113250" if abs(y)>6 else "175269")
        if abs(y)<6:
            var x=sin(y*7+t*1.6)*w*.62
            v.box(p.x+x-3,p.y+y,7,1,"3ca8ac" if y%3 else "2a7e94")
    if reduced: return
    for i in range(2):
        var age=fposmod(t*.9+i*.5,1)
        var r=Vector2(18,5)*age
        for j in range(20):
            var a=j*TAU/20.0
            var q=p+r*Vector2(cos(a),sin(a))
            v.box(q.x,q.y,2,1,Color(.5,1,.92,1-age))
    var feet=v.visual_pos-v.origin
    if absf(feet.x-p.x)<30 and absf(feet.y-p.y)<8:
        weather.ripple(v,feet,fposmod(t*2,1),Color("abfff6"))
    steam(v,p,t)

func embers(v):
    var t=v.visual_time
    for p in lights.fire:
        if p.x< -16 or p.x>VIEW.x+16: continue
        for j in range(8):
            var age=fposmod(j*.126+t*.55,1)
            var q=p+Vector2(sin(t*3+j*4)*age*13,-age*31)
            v.box(q.x,q.y,1,1,Color(1,.72,.36,1-age))

func obstacle(v,g,cam):
    var c=g.cave
    if g.checkpoint in c.traps:
        var trap=c.traps[g.checkpoint]
        var x=trap.x-26 if g.top else trap.x
        var center=trap.get("y",128) if g.top else c.ground_y(g.checkpoint,x)-61
        var radius=72 if g.top else 47
        for y in range(center-radius,center+radius,5):
            v.box(x-1-cam.x,y-cam.y,2,2,"ffae6288")
    for rail in c.rails.get(g.checkpoint,[]):
        var mid=rail.center-cam
        for x in range(-rail.span,rail.span+1,5):
            v.box(mid.x+x,mid.y-1,2,2,"ffae6299")
        for side in [-1,1]:
            var x=mid.x+side*(rail.span+8)
            v.box(x-3,mid.y-5,6,11,"47223b")
            v.box(x-1,mid.y-3,3,7,"ff6358")
            v.box(x,mid.y-1,1,3,"ffe485")
    for ball in c.thorns(g.checkpoint,g.hazard_clock):
        var p=ball-cam
        v.glow(p,33,"ff332e8c")
        v.effect(5,p,maxf(0,g.hazard_clock-g.elapsed+v.visual_time)*12)

# Nightheart runs to a fixed mark. Ordinary charges test before moving,
# whereas a bolt moves before it checks for walls or contact.
func rush_end(g,f):
    if f.has("heart"): return f.mark
    var hz=Engine.physics_ticks_per_second
    var step=f.aim*Combat.rush_speed(g.depth)/hz
    var room=g.cave.rooms[g.checkpoint]
    var end=f.pos
    for tick in range(1,ceili(Combat.RUSH_DURATION*hz)-1):
        if g.top:
            end=g.cave.slide(g.checkpoint,end,step)
            end=end.clamp(room.position+Vector2(16,16),room.end-Vector2(16,16))
        else:
            var x=clampf(end.x+step.x,22,room.end.x-22)
            if g.cave.ground_y(g.checkpoint,x+signf(step.x)*10)!=g.cave.ground_y(g.checkpoint,end.x): break
            end.x=x
    return end

func bolt_end(g,f,dir):
    var dt=1.0/Engine.physics_ticks_per_second
    var step=dir*Combat.bolt_speed(g.depth,f)*dt
    var end=f.pos
    var ttl=Combat.BOLT_LIFE
    while ttl>dt:
        if Combat.bolt_blocked(g,end+step): break
        end+=step
        ttl-=dt
    return end

func edge_color(t,color="ff764d"):
    var tone=Color(color).lerp(Color("fff3b4"),smoothstep(.65,1,t))
    return Color(tone,Combat.warning_alpha(t))

func chevron(v,p,dir,t,size=4):
    var wing=dir.orthogonal()*size
    var back=p-dir*size
    var arrow=PackedVector2Array([(back+wing).round(),p.round(),(back-wing).round()])
    v.draw_polyline(arrow,Color(v.INK,Combat.warning_alpha(t)),4)
    v.draw_polyline(arrow,edge_color(t,"ffaf5c"),2)

# Telegraphs follow simulation time. They freeze with the actor during hit stop.
func warning(v,g,f,p,cam):
    var t=f.clock/f.wind
    var beat=maxf(0,f.clock-g.elapsed+v.visual_time)*14
    var alpha=Combat.warning_alpha(t)
    var warm=Color(1.4,.88,.68,alpha)
    if f.boss or Combat.crowned_fox(f):
        var edge=edge_color(t)
        var ink=Color(v.INK,alpha)
        var fill=Color(1,.22,.1,.24*alpha)
        match f.pattern:
            "Rush":
                var end=rush_end(g,f)-cam
                var radius=Combat.rush_radius(f)
                var angle=(end-p).angle()-PI/2
                var outline=PackedVector2Array()
                for center in [end,p]:
                    for j in range(25):
                        outline.append(center+Vector2.from_angle(angle+PI*j/24)*radius)
                    angle+=PI
                v.draw_colored_polygon(outline,fill)
                outline.append(outline[0])
                v.draw_polyline(outline,ink,4)
                v.draw_polyline(outline,edge,2)
            "Rime","Slam","Fault","Kiln":
                var ice=f.pattern=="Rime"
                var center=f.mark-cam if ice else p
                var radius=Combat.RIME_RADIUS if ice else Combat.BURST_RADIUS.get(f.pattern,Combat.SLAM_RADIUS)
                v.draw_circle(center,radius,Color(.16,.65,1,.28*alpha) if ice else fill)
                v.draw_arc(center,radius,0,TAU,65,ink,4)
                v.draw_arc(center,radius,0,TAU,65,edge_color(t,"65dbff") if ice else edge,2)
                for j in range(12):
                    var dir=Vector2.from_angle(j*TAU/12)
                    if ice:
                        v.effect(1,center+dir*(radius-40*t),beat+j,.85,(-dir).angle(),Color(1,1,1,alpha))
                    else:
                        v.effect(4,center+dir*radius,1,.84,dir.angle()+PI/2,warm)
            "Pulse":
                if not g.top:
                    var room=g.cave.rooms[g.checkpoint]
                    var start=Vector2(room.position.x,g.Cavern.FLOOR_Y-Combat.PULSE_HEIGHT)-cam
                    var end=start+Vector2(room.size.x,0)
                    v.box(start.x,start.y,room.size.x,Combat.PULSE_HEIGHT,fill)
                    v.draw_line(start,end,ink,4)
                    v.draw_line(start,end,edge,2)
                    for x in range(20,int(room.size.x),40):
                        var q=start+Vector2(x,11+sin(beat+x)*3)
                        v.effect(1,q,beat+x,1+t*.35,0,warm)
        return
    match f.pattern:
        "Slam":
            for i in range(12):
                var dir=Vector2.from_angle(i*TAU/12)
                v.effect(4,p+dir*Combat.SLAM_RADIUS,1,.84,dir.angle()+PI/2,warm)
        "Rush","Bolt","Fan","Volley":
            var rush=f.pattern=="Rush"
            for a in Combat.bolt_angles(f.pattern):
                var dir=f.aim.rotated(a)
                for i in range(18,83 if rush else 145,18):
                    var q=p-Vector2(0,10)+dir*(i+fmod(beat,3)*3)
                    v.effect(2 if rush else f.kind,q,beat,.64 if rush else .49,dir.angle(),warm)

# Keep the direction, timing and counter cues visible in front of the guardian.
func guardian_cue(v,g,f,p,cam):
    var t=f.clock/f.wind
    var beat=maxf(0,f.clock-g.elapsed+v.visual_time)*14
    var alpha=Combat.warning_alpha(t)
    var ink=Color(v.INK,alpha)
    var tint=Color(1,1,1,alpha)
    var target=g.pos-cam-Vector2(0,12)
    match f.pattern:
        "Bolt","Fan","Volley":
            var start=p-Vector2(0,10)
            for a in Combat.bolt_angles(f.pattern):
                var dir=f.aim.rotated(a)
                var end=bolt_end(g,f,dir)-cam-Vector2(0,10)
                if start.distance_to(end)<1: continue
                v.draw_line(start,end,ink,3)
                v.draw_line(start,end,edge_color(t),1)
                for i in range(10,int(start.distance_to(end)),25):
                    var q=start+dir*minf(start.distance_to(end),i+fmod(t*50,25))
                    chevron(v,q,dir,t,3)
        "Rush":
            var end=rush_end(g,f)-cam
            var dir=p.direction_to(end) if p.distance_to(end)>1 else f.aim
            for i in range(8,int(p.distance_to(end))+13,19):
                chevron(v,p+dir*(i+fmod(t*57,19)),dir,t,6)
        "Rime","Slam":
            var ice=f.pattern=="Rime"
            var center=f.mark-cam if ice else p
            var radius=Combat.RIME_RADIUS if ice else Combat.SLAM_RADIUS
            for j in range(8):
                var dir=Vector2.from_angle(j*PI/4)
                var q=center+dir*radius
                v.box(q.x-2,q.y-2,5,5,ink)
                v.box(q.x-1,q.y-1,3,3,Color(v.IVORY,alpha))
        "Bloom","Pulse":
            var bloom=f.pattern=="Bloom"
            var since=Combat.counter_window(g,f)-(f.wind-f.clock)
            var flash=1-smoothstep(0,.18,since) if since>=0 else 0
            if flash>0:
                v.glow(target,64,Color(1,.9,.57,.83*flash))
                v.draw_arc(target,24+12*(1-flash),0,TAU,48,Color(1,1,.84,flash),3)
            if not bloom and not g.top:
                if flash>0:
                    var room=g.cave.rooms[g.checkpoint]
                    var start=Vector2(room.position.x,g.Cavern.FLOOR_Y-Combat.PULSE_HEIGHT)-cam
                    v.box(start.x,start.y-1,room.size.x,3,Color(1,1,.86,flash))
                return
            var radius=lerpf(78,16,t)
            for j in range(8):
                var angle=j*PI/4+t*2
                var dir=Vector2.from_angle(angle)
                v.draw_arc(target,radius,angle-.23,angle+.23,8,ink,4)
                v.draw_arc(target,radius,angle-.23,angle+.23,8,edge_color(t,"ff91b2" if bloom else "ff9848"),2)
                v.effect(8 if bloom else 1,target+dir*radius,beat+j,.82,0 if bloom else (-dir).angle(),tint)
        "Fault":
            var center=p-Vector2(0,12)
            var dir=target.direction_to(center)
            for side in [-1,1]:
                chevron(v,center+Vector2(side*(Combat.FAULT_RADIUS-6*t),0),Vector2(-side,0),t,6)
            for i in range(60,int(center.distance_to(target))-10,19):
                chevron(v,center-dir*(i-fmod(beat,4)*3),dir,t)
        "Kiln":
            for side in [-1,1]:
                if f.hits>0 and side<0: continue
                var horn=p+Vector2(21*side,-38)
                v.glow(horn,20+t*18,Color("ff744f",alpha))
                v.effect(4,horn,beat,1+t,side*.6,tint)
                chevron(v,horn+Vector2(side*8,0),Vector2(-side,0),t,6)

func release(v,g,cam):
    for burst in g.flashes:
        var age=maxf(0,burst.age-clampf(v.game.elapsed-v.visual_time,0,1.0/60))
        var t=age/.34
        var p=burst.pos-cam
        var tint=Color(1,1,1,1-smoothstep(.14,.34,age))
        var frame=minf(5.999,t*6)
        if not reduced and burst.pattern!="Spores":
            AttackArt.impact(v,burst.pattern,p,t)
        if burst.pattern=="Spores":
            var radius=g.Abilities.SPORE_RADIUS*sqrt(clampf(t,0,1))
            v.draw_arc(p,radius,0,TAU,40,Color("b0f779",tint.a),1)
            for j in 9:
                var dir=Vector2.from_angle(j*TAU/9)
                v.effect(8,p+dir*radius,frame,.65,dir.angle(),Color("a1f562",tint.a))
        elif burst.pattern=="Pulse" and not g.top:
            for j in range(16):
                var q=Vector2(13+j*25,g.Cavern.FLOOR_Y-12)-cam
                v.effect(1,q+Vector2(0,sin(j+t*7)*4),frame+j,1.6,0,tint)
                if not reduced:
                    for i in 3:
                        var u=clampf(t*1.2-i*.1,0,1)
                        var at=q+Vector2(8*i-8,12-Combat.PULSE_HEIGHT*sin(PI*u))
                        v.box(at.x,at.y,2,4,Color(AttackArt.ICE,1-u))
                        AttackArt.star(v,at,1,Color(AttackArt.LIGHT,1-u))
        elif burst.pattern in Combat.BURST_RADIUS:
            var radius=Combat.BURST_RADIUS[burst.pattern]
            v.draw_circle(p,radius,Color(1,.34,.08,tint.a*.32))
            v.draw_arc(p,radius,0,TAU,65,Color("ffb550",tint.a),3)
            for j in 24:
                var dir=Vector2.from_angle(j*TAU/24)
                v.effect(4,p+dir*radius,frame+j,1.35,dir.angle()+PI/2,tint)
        else:
            var row={"Slam":4,"Bloom":8,"Pulse":1,"Rime":1,"Kiln":4}[burst.pattern]
            var radius=32+13*t if row==4 else 20+75*t
            if burst.pattern in ["Slam","Rime"]:
                var ice=burst.pattern=="Rime"
                radius=Combat.RIME_RADIUS if ice else Combat.SLAM_RADIUS
                v.draw_arc(p,radius,0,TAU,65,Color("a5faff" if ice else "ffb550",tint.a),2)
            for j in range(12):
                var dir=Vector2.from_angle(j*TAU/12)
                var q=p+dir*radius
                v.effect(row,q,frame,1.15,dir.angle()+PI/2 if row==4 else dir.angle(),tint)

func contacts(v,g,origin):
    for index in mini(g.sparks.size(),1 if reduced else 4):
        var spark=g.sparks[g.sparks.size()-1-index]
        var t=spark.age/.18
        var p=(spark.point-origin).round()
        v.glow(p,34*(1-t),Color(spark.color,.8*(1-t)))
        if t<.45:
            for i in range(4):
                var ray=Vector2.from_angle(.34+i*PI/2)
                var tip=p+ray*(15 if i%2 else 9)*(1-t)
                v.draw_line(p,tip.round(),Color(v.IVORY),2)
        if reduced: continue
        for i in range(-3,4):
            var d=spark.dir.rotated(i*.36)
            var reach=26+cos(i*3)*8
            var tail=reach*(1-(1-t)*(1-t))
            var a=(p+d*tail).round()
            var b=(p+d*(tail+10*(1-t))).round()
            v.draw_line(a,b,Color(spark.color,1-t*t),2 if t<.55 else 1)
            v.box(b.x,b.y,1,1,Color(1,1,.86,1-t))

# Pixel-stepped iris from the new doorway. Its center follows movement.
func reveal(v,center,t):
    var extent=Vector2(maxf(center.x,VIEW.x-center.x),maxf(center.y,VIEW.y-center.y))
    var radius=(extent.length()+10)*t
    for y in range(0,int(VIEW.y),4):
        var d=radius*radius-pow(y+2-center.y,2)
        if d<=0:
            v.box(0,y,VIEW.x,4,v.INK)
            continue
        var span=floorf(sqrt(d)/4)*4
        var left=center.x-span
        var right=center.x+span
        if left>0:
            v.box(0,y,left,4,v.INK)
            v.box(left-2,y,2,4,"509785")
        if right<VIEW.x:
            v.box(right,y,VIEW.x-right,4,v.INK)
            v.box(right,y,2,4,"509785")

func fall_frame(v,p,row,phase,face,ratio,alpha):
    var count=180 if row==0 else 120
    var first=0 if row==0 else 180+(row-1)*120
    var i=first+clampi(floori(phase*count),0,count-1)
    var src=Rect2(i%56*64,floori(i/56.0)*64,64,64)
    var pulse=1+maxf(0,1-phase*9)*2.0
    v.draw_set_transform(p.round(),0,Vector2(-1 if face<0 else 1,1)*ratio)
    v.draw_texture_rect_region(v.art.fall,Rect2(-32,-46,64,64),src,Color(pulse,pulse,pulse,alpha))
    v.draw_set_transform(Vector2.ZERO)

func absorb(v,d):
    var t=clampf((v.visual_time-d.start)/d.duration,0,1)
    var p=d.pos-v.origin+d.push*13*(1-pow(1-t,4))
    if v.game.top:
        if d.native in Travel.Regions.FLYING: p.y-=4*(1-smoothstep(0,.6,t))
    else:
        # A defeated flyer or leaping hunter falls onto its bank.
        var floor_y=Travel.support(v.game.cave,v.game.checkpoint,d.pos.x)-v.origin.y
        p.y=minf(floor_y,p.y+.5*v.Run.GRAVITY*pow(t*d.duration,2))
    var source=p-Vector2(0,13*d.scale)
    var color=Color(["f094ff","ff9051","60e7ff","89ffca"][d.skin])
    var strength=1-smoothstep(.12,.8,t)
    v.glow(source,42*d.scale,Color(color,strength*.65))
    if d.get("native",-1)>=0:
        var scale=d.scale*(1-.46*smoothstep(.61,1,t))
        var light=v.motion.LIGHT.get(d.native,1.0)
        # A defeated guardian should never stand up to fall a second time.
        var first=v.motion.knockdown(d.fallen.age,d.fallen.left) if "fallen" in d else v.motion.DEATH
        v.sheet_for(d.native).draw(v,d.native,v.motion.death(t,first),p,d.face,scale,Color(light,light,light,1-smoothstep(.69,.98,t)))
    else: fall_frame(v,p,1+(d.sprite-1)*4+d.skin,t*1.2,d.face,d.scale,1-smoothstep(.5,.86,t))
    # Siphon the last motes home along separate arcs. No gameplay hitboxes.
    var target=v.visual_pos-v.origin-Vector2(0,10)
    for i in range(11 if d.boss else 5):
        var u=clampf((t-.12-i%5*.049)/.68,0,1)
        if u<=0 or u>=1: continue
        var bend=Vector2(sin(i*9.1)*27,-15-i%4*9)*d.scale
        var q=source.lerp(target,u*u)+bend*sin(u*PI)
        var last=maxf(0,u-.045)
        var tail=source.lerp(target,last*last)+bend*sin(last*PI)
        v.draw_line(tail.round(),q.round(),Color(color,.64),1)
        v.box(q.x-1,q.y-1,3,3,color)
        v.box(q.x,q.y,1,1,v.IVORY)
    if t>.6: v.glow(target,25,Color(color,sin((t-.6)*PI/.4)*.57))

func dissolve(v,g,p,t):
    v.box(0,0,VIEW.x,VIEW.y,Color(.016,.025,.085,.67*smoothstep(0,.73,t)))
    if g.form!=0 and t<.46:
        var fade=1-smoothstep(.14,.46,t)
        if g.body() in g.NATIVE_FORMS:
            v.sprite(g.body(),3,g.face,p,"death",6*t/.46,1,Color(1,1,1,fade))
        else: fall_frame(v,p,1+(g.body()-1)*4+3,t/.46,g.face.x,1,fade)
    var u=clampf((t-(.11 if g.form else 0))/(v.LOSS_TIME-(.11 if g.form else 0)),0,1)
    if u==0 and g.form!=0: return
    var fade=1-smoothstep(.78,1,u)
    var center=p-Vector2(0,9)
    if u>.26:
        for i in range(20):
            var f=minf(1,(u-.26)*(1.5+.11*(i%5)))
            var vel=Vector2.from_angle(-.18-2.78*i/19)*(40+11*(i%4))
            var q=center+vel*f+Vector2(0,54*f*f)
            var size=ceilf((1-f)*4)
            if size>0:
                v.box(q.x,q.y,size,size,Color(Color(v.AQUA if i%3 else v.IVORY),1-f*f))
    var rising=maxf(0,(u-.4)/.6)
    v.glow(center-Vector2(0,32*rising),40,Color(.28,1,.8,fade*.75))
    fall_frame(v,p,0,u,g.face.x,1,fade)
