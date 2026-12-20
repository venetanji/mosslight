extends RefCounted

var backdrop=ColorRect.new()
var light=ColorRect.new()
var fire=[]

func attach(view):
    for layer in [backdrop,light]:
        layer.size=Vector2(400,240)
        layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
        layer.z_index=-1 if layer==backdrop else 1
        layer.material=ShaderMaterial.new()
        var file="vault" if layer==backdrop else "light"
        layer.material.shader=load("res://game/"+file+".gdshader")
        view.add_child(layer)
    backdrop.material.set_shader_parameter("cavern",view.art.vault)

func update(g,cam):
    var room=g.checkpoint
    var t=g.elapsed
    backdrop.visible=not g.top
    light.visible=g.mode=="play"
    if not g.top:
        var tone=[Vector3.ONE,Vector3(.7,.82,1.2),Vector3(1.24,.65,1.1)][g.depth-1]
        var offset=Vector2((room*48)%159,0)+cam*Vector2(.23,.21)
        backdrop.material.set_shader_parameter("seconds",t)
        backdrop.material.set_shader_parameter("tone",tone)
        backdrop.material.set_shader_parameter("scroll",offset)
    var mat=light.material
    fire.clear()
    for prop in g.cave.props[room]:
        if prop[0]==2: fire.append(prop[1]-cam-Vector2(0,44))
    mat.set_shader_parameter("fire_a",fire[0])
    mat.set_shader_parameter("fire_b",fire[1])
    mat.set_shader_parameter("source",g.pos-cam-Vector2(0,13))
    mat.set_shader_parameter("seconds",t)
    mat.set_shader_parameter("flash",1.0 if g.guard>0 or g.dive>0 or (g.strike>=2 and g.strike<4) else 0.0)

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
    for i in range(2):
        var age=fposmod(t*.9+i*.5,1)
        var r=Vector2(18,5)*age
        for j in range(20):
            var a=j*TAU/20.0
            var q=p+r*Vector2(cos(a),sin(a))
            v.box(q.x,q.y,2,1,Color(.5,1,.92,1-age))
    steam(v,p,t)

func moss(v,p,length,t,near):
    var dark="0b2933" if near else "113b46"
    var lit="287659" if near else "246054"
    for i in range(length):
        var sway=sin(t*1.4+p.x*.32+i*.13)*i*.092
        var x=p.x+sway
        var y=p.y+i
        v.box(x,y,2,1,dark)
        if i%5==0:
            var s=-1 if i%10 else 1
            v.box(x+s*2,y,3,2,lit)
            v.box(x+s*3,y+1,2,2,dark)
            v.box(x+s*2,y,1,1,"76b66b")
    var drop=fposmod(t*.41+p.x*.013,1.0)
    if drop<.6: v.box(p.x,p.y+length+drop*drop*152,1,2,"8de3d7a3")

func middle(v,g,cam):
    var t=g.elapsed
    # Three speeds separate distant water, suspended moss and walkable stone.
    var scroll=(cam*Vector2(.55,.42)).round()
    for i in range(14):
        var p=Vector2(i*39-13,0)-scroll
        var length=17+posmod(i*67+g.checkpoint*17,51)
        moss(v,p,length,t,false)
    var pool_y=147-floorf(cam.y*.21)
    for i in range(3):
        var x=[122,244,370][i]-(g.checkpoint*48)%159-floorf(cam.x*.23)
        if x< -16 or x>416: continue
        steam(v,Vector2(x,pool_y),t+i)
        for j in range(13):
            var age=fposmod(t*1.6+j*.078,1.0)
            v.box(x+sin(j*29.0)*(age*18+3),pool_y-28*age*(1-age),2,1,"95ede9ac")

func foreground(v,g,cam):
    var t=g.elapsed
    for i in range(7):
        var x=fposmod(i*97+37-cam.x*1.22,510)-35
        if x>41 and x<358: continue
        moss(v,Vector2(x,-8),72+(i*19)%38,t,true)
    for p in fire:
        for j in range(8):
            var age=fposmod(j*.126+t*.55,1)
            var q=p+Vector2(sin(t*3+j*4)*age*13,-age*31)
            v.box(q.x,q.y,1,1,Color(1,.72,.36,1-age))

func obstacle(v,g,cam):
    var c=g.cave
    if g.checkpoint not in c.traps: return
    var p=c.thorn(g.checkpoint,g.hazard_clock)-cam
    var lo=56 if g.top else 76
    var hi=200 if g.top else 170
    for y in range(lo,hi,5):
        v.box(p.x-1,y-cam.y,2,2,"ffae6288")
    v.glow(p,33,"ff332e8c")
    for j in range(8):
        var n=Vector2.from_angle(j*TAU/8+g.hazard_clock*2)
        var q=p+n*13
        v.draw_line(p,q.round(),Color("2a152c"),5)
        v.draw_line(p,q.round(),Color("ff9a60"),2)
    v.draw_circle(p.round(),9,Color("281730"))
    v.draw_circle(p.round(),7,Color("c23745"))
    v.draw_circle(p.round(),4,Color("ff9d50"))
    v.icon(6,p-Vector2(4,4))
