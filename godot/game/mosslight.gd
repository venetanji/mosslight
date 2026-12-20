extends Node2D

const Run=preload("res://game/run.gd")
const Combat=preload("res://game/combat.gd")
const Cavern=preload("res://game/cavern.gd")
const Pack=preload("res://pack.gd")
const IVORY="fff1c4"
const GOLD="ffc56b"
const AQUA="7fffd9"
const DIM="93b0ca"
const INK="080e21"
var art={}
var buttons=JSON.parse_string(FileAccess.get_file_as_string("res://game/buttons.json"))
var cast=[]
var sounds={}
var game
var cam=Vector2.ZERO
var origin=Vector2.ZERO
var muted=false
var pad_check=false
var verified={}
var fx=preload("res://game/atmosphere.gd").new()
var pad=preload("res://game/pad.gd").new()

func _ready():
    var win=get_window()
    win.title="Mosslight"
    win.content_scale_size=Vector2i(400,240)
    win.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
    win.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
    texture_filter=TEXTURE_FILTER_NEAREST
    for id in ["tiles","props","light","vault","icons","type","weapons","seal","buttons"]:
        art[id]=load("res://game/"+id+".png")
    for id in Run.KINDS: cast.append(Pack.load_pack("res://game/"+id))
    for cue in ["jump","slash","guard","hit","hurt","bell","feather","cast"]:
        var player=AudioStreamPlayer.new()
        player.stream=load("res://sound/"+cue+".wav")
        player.volume_db=-12
        add_child(player)
        sounds[cue]=player
    fx.attach(self)
    Input.joy_connection_changed.connect(controller_changed)
    var ids=Input.get_connected_joypads()
    if ids: pad.select(ids[0])
    var number=randi_range(1000,9999)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--glyphs=") and arg.trim_prefix("--glyphs=") in pad.FAMILIES:
            pad.preference=arg.trim_prefix("--glyphs=")
        if arg.begins_with("--seed="): number=int(arg.trim_prefix("--seed="))
    pad_check="--pad-check" in OS.get_cmdline_user_args()
    start(number,"--top" in OS.get_cmdline_user_args())
    if pad_check:
        print("Pad check: ",Input.get_joy_name(pad.device) if pad.device>=0 else "waiting for controller")

func confirm_input(action):
    if pad_check and action not in verified:
        verified[action]=true
        print("Pad check: ",action)

func start(number,top):
    game=Run.new(cast,number,top)
    game.sound.connect(play_cue)
    cam=target_camera()
    queue_redraw()

func play_cue(cue):
    if not muted: sounds[cue].play()

func controller_changed(id,connected):
    if connected and pad.device<0:
        pad.select(id)
        game.tell("Controller connected")
    elif not connected and pad.device==id:
        var active=pad.showing
        pad.select(-1)
        if active and game.mode=="play": game.mode="pause"
        for other in Input.get_connected_joypads():
            if other!=id: pad.select(other)
    queue_redraw()

func _input(event):
    var k=0
    if event is InputEventJoypadButton or event is InputEventJoypadMotion:
        var previous=pad.layout()
        k=pad.handle(event,game.mode)
        if previous!=pad.layout(): queue_redraw()
        if not k:
            if game.mode=="forge": queue_redraw()
            return
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_F2:
            pad.preference=pad.FAMILIES[(pad.FAMILIES.find(pad.preference)+1)%pad.FAMILIES.size()]
            queue_redraw()
            return
        pad.showing=false
        k=event.keycode
    else: return
    if pad_check and pad.showing: confirm_input(OS.get_keycode_string(k))
    if k==KEY_J:
        game.down_buffer=axis(KEY_DOWN,KEY_S) or pad.movement().y>.38
    command(k)

func command(k):
    if k==KEY_M: muted=not muted
    elif k==KEY_R and game.mode in ["lost","won","pause"]: start(game.world_seed,game.top)
    elif k==KEY_N and game.mode in ["lost","won","pause"]: start(randi_range(1000,9999),game.top)
    else:
        var prev=game.cave
        var room=game.checkpoint
        game.action(k)
        if prev!=game.cave or room!=game.checkpoint: cam=target_camera()
    queue_redraw()

func axis(a,b):
    return int(Input.is_key_pressed(a) or Input.is_key_pressed(b))

func _physics_process(dt):
    var move=Vector2(axis(KEY_RIGHT,KEY_D)-axis(KEY_LEFT,KEY_A),axis(KEY_DOWN,KEY_S)-axis(KEY_UP,KEY_W))
    if pad.use_door(game):
        var previous=game.checkpoint
        command(KEY_ENTER)
        if pad_check and previous!=game.checkpoint: confirm_input("door traversal")
        return
    if move==Vector2.ZERO:
        move=pad.movement()
        if pad_check and move!=Vector2.ZERO: confirm_input("movement")
    var jump_held=Input.is_key_pressed(KEY_SPACE) or pad.jumping()
    advance(move,Input.is_key_pressed(KEY_J) or pad.attacking(),dt,jump_held)

func target_camera():
    var room=game.cave.rooms[game.checkpoint]
    if game.top:
        if game.checkpoint==Cavern.BOSS: return Vector2.ZERO
        return Vector2(clampf(game.pos.x-200,room.position.x-10,room.end.x-390),
            clampf(game.pos.y-128,room.position.y-57,room.end.y-193))
    var x=clampf(game.pos.x-200,0,room.size.x-400)
    return Vector2(x,minf(0,game.pos.y-(90 if game.checkpoint==Cavern.BOSS else 119)))

func advance(move,attack,dt,jump_held=false):
    if game.mode!="play": return
    game.step(move,attack,dt,jump_held)
    cam=cam.lerp(target_camera(),minf(1,dt*10))
    queue_redraw()

func box(x,y,w,h,col):
    draw_rect(Rect2(roundf(x),roundf(y),roundf(w),roundf(h)),Color(col))

func glow(p,r,col):
    draw_texture_rect(art.light,Rect2(p.round()-Vector2(r,r),Vector2(r,r)*2),false,Color(col))

func tile(p,column,y,h,tint=Color.WHITE):
    draw_texture_rect_region(art.tiles,Rect2(p,Vector2(16,h)),Rect2(column*16,y,16,h),tint)

func icon(i,p,scale_factor=1):
    draw_texture_rect_region(art.icons,Rect2(p.round(),Vector2(8,8)*scale_factor),Rect2(8*i,0,8,8))

# Measure and draw from the same run of text and button sprites. Inline
# glyphs share the 7px font's center line, including on narrow HUD rows.
func label_parts(msg):
    var spans=msg.split("{")
    var parts=[spans[0]]
    for i in range(1,spans.size()):
        var pair=spans[i].split("}",true,1)
        var metric=buttons[pad.glyph(pair[0])]
        parts.append(Rect2(metric[0],0,metric[1],14))
        parts.append(pair[1])
    return parts

func label_width(parts):
    var width=0
    for part in parts:
        width+=part.length()*6 if part is String else int(part.size.x)
    return width

func label_at(x,y,msg,col=IVORY,zoom=1,center=false):
    var parts=label_parts(msg) if "{" in msg else [msg]
    var left=roundi(x)-floori(label_width(parts)*zoom*.5 if center else 0)
    for part in parts:
        if part is String:
            plain(left,y,part,col,zoom)
            left+=part.length()*6*zoom
        else:
            draw_texture_rect_region(art.buttons,Rect2(left,roundi(y)-3*zoom,part.size.x*zoom,part.size.y*zoom),part)
            left+=int(part.size.x)*zoom

func plain(left,y,msg,col,zoom):
    for ch in msg.to_upper():
        if ch!=" ":
            var src=Rect2((ch.unicode_at(0)-32)*6,0,6,8)
            var p=Vector2(left,roundi(y))
            var sz=Vector2(6,8)*zoom
            draw_texture_rect_region(art.type,Rect2(p+Vector2(0,zoom),sz),src,Color(INK))
            draw_texture_rect_region(art.type,Rect2(p,sz),src,Color(col))
        left+=6*zoom

func panel(x,y,w,h):
    box(x+2,y,w-4,h,"070e20f5")
    box(x,y+2,w,h-4,"070e20f5")
    box(x+3,y+1,w-6,1,"526785")
    box(x+3,y+h-2,w-6,1,"384666")
    for u in [x+1,x+w-2]:
        box(u,y+3,1,h-6,"405471")
        for v in [y+1,y+h-3]: box(u-1,v,3,2,"d29554")

func side_view():
    var c=game.cave
    fx.middle(self,game,origin)
    for r in [Rect2(0,Cavern.FLOOR_Y,c.rooms[game.checkpoint].size.x,120)]+c.ladders[game.checkpoint]:
        var p=r.position-origin
        if p.x>400 or p.x+r.size.x<0: continue
        for i in range(int(r.size.x/16)):
            var q=p+Vector2(i*16,-5)
            if r.size.y<80:
                tile(q,i%4,64,32)
            else:
                tile(q,i%4,0,64)
                box(q.x,q.y+64,16,60,"0a1126")

    if game.checkpoint==0: spike_lane()

func spike_lane():
    var left=Cavern.SPIKE_X-origin.x
    var right=game.cave.spike_end-origin.x
    var base=Cavern.FLOOR_Y-origin.y
    if left>478: return
    var secured=game.spike_reward
    var tone=AQUA if secured else "ff7858"
    # Raised teeth and the points used for hit tests share the same tip line.
    box(left,base-4,right-left,9,"21162e")
    for tile_x in range(Cavern.SPIKE_X,game.cave.spike_end,16):
        var x=tile_x-origin.x
        box(x,base-4,15,3,"354959")
        box(x+1,base-4,13,1,tone)
        box(x+7,base+1,2,2,GOLD)
        if secured: continue
        for tip in [x+4,x+12]:
            var y=Cavern.SPIKE_TIP-origin.y
            for row in range(14):
                var radius=floori(row/4.0)
                box(tip-radius,y+row,2*radius+1,1,"992645")
                box(tip-radius,y+row,radius+1,1,"ff783e" if row>6 else "ffcd75")
            box(tip,y,1,3,IVORY)
        glow(Vector2(x+8,base-7),20,"ff4d2636")
        var t=fposmod(tile_x*.31+game.elapsed*.65,1.0)
        box(x+7+4*sin(tile_x+game.elapsed),base-15-t*22,1,2,GOLD)
    var cache=Vector2(right+54,base-12)
    glow(cache,44,"79ffe747" if secured else "ffc34865")
    box(cache.x-13,base-6,27,5,"283049")
    box(cache.x-11,base-7,23,2,tone)
    if not secured:
        for i in range(3):
            icon(i+2,cache+Vector2(12*i-16,-12+sin(game.elapsed*4+i)*3))
        icon(6,cache-Vector2(4,29))
        label_at(left-34,base-47,"Pogo >",GOLD,1,true)

func overhead():
    var cells=game.cave.cells[game.checkpoint]
    box(0,0,400,240,"090f23")
    var first=Vector2i((origin/16).floor())
    for j in range(-2,17):
        for i in range(-1,27):
            var at=first+Vector2i(i,j)
            var p=Vector2(at*16)-origin
            var style=posmod(at.x+at.y*7,4)
            if at in cells:
                tile(p,cells[at],96,16,[Color.WHITE,Color("a9afff"),Color("ffaddb")][game.depth-1])
                if not cells.has(at+Vector2i.UP): glow(p+Vector2(8,0),46,"06091c58")
                if not cells.has(at+Vector2i.UP): box(p.x,p.y,16,4,"080e224f")
                if not cells.has(at+Vector2i.LEFT): box(p.x,p.y,3,16,"11162e70")
                if not cells.has(at+Vector2i.RIGHT): box(p.x+13,p.y,3,16,"11162e70")
                if not cells.has(at+Vector2i.DOWN): box(p.x,p.y+13,16,3,"11162e70")
            elif cells.has(at+Vector2i.DOWN):
                tile(p,style,128,16)
                box(p.x,p.y+14,16,2,"0d1728")
            elif cells.has(at+Vector2i.DOWN*2):
                tile(p,style,112,16)
            elif cells.has(at+Vector2i.UP) or cells.has(at+Vector2i.LEFT) or cells.has(at+Vector2i.RIGHT):
                tile(p,style,144,16)
            else:
                tile(p,style,144,16,Color("515972"))
    var pond=Vector2(73 if game.checkpoint%2==0 else 281,165 if game.checkpoint%2==0 else 96)
    fx.spring(self,pond-origin,game.elapsed)
    var tint=["1cc5cb2e","696efa52","b944c649"][game.depth-1]
    glow(Cavern.CENTER-origin,154,tint)
    if game.checkpoint in [0,Cavern.BOSS]: draw_texture(art.seal,Cavern.CENTER-origin-Vector2(48,48))
    else:
        for j in range(5):
            var slab=Cavern.CENTER-origin+Vector2((j-2)*34,sin(j*17+game.checkpoint)*8).round()
            box(slab.x-16,slab.y-8,32,19,"16213e8a")
            box(slab.x-15,slab.y-8,30,16,"495c7559")
            box(slab.x-13,slab.y-8,25,1,"76b5b26e")
            box(slab.x-9,slab.y+4,9,1,"10193674")
            box(slab.x+7,slab.y-2,4,2,"17224258")

func doors():
    var g=game
    var c=g.cave
    for to in c.doors[g.checkpoint]:
        var d=Vector2(c.grid[to]-c.grid[g.checkpoint])
        var p=c.doors[g.checkpoint][to]-origin
        if g.checkpoint==Cavern.BOSS and not g.cleared: continue
        if p.y<0: continue
        var tint=GOLD if to==Cavern.BOSS else DIM if to in g.visited else AQUA
        if g.blocked(to): tint="d891ff"
        if not g.room_clear(): tint="fe8978"
        # Reuse the carved arch and inset a compass arrow on every exit.
        draw_texture_rect_region(art.props,Rect2(p-Vector2(24,48),Vector2(48,51)),Rect2(192,0,64,64))
        var q=p-Vector2(0,16)
        glow(q,31,tint+"66")
        var n=Vector2(-d.y,d.x)
        draw_line(q-d*5,q+d*5,Color(tint),2)
        draw_polyline(PackedVector2Array([q+n*5,q+d*5,q-n*5]),Color(tint),2)
        if to==Cavern.BOSS: icon(5,q-Vector2(4,19))
        if not g.room_clear(): box(q.x-12,q.y+9,25,2,"ce5b54")
        elif g.required_form(to)>0:
            icon(g.required_form(to)+1,q-Vector2(4,21))
            if g.blocked(to): box(q.x-12,q.y+9,25,2,"da7dff")

func minimap():
    var c=game.cave
    panel(164,5,72,38)
    var start=Vector2(179,13)
    var gap=Vector2(21,11)
    for i in game.visited:
        var p=start+Vector2(c.grid[i])*gap
        for j in c.links[i]:
            var dest=start+Vector2(c.grid[j])*gap
            if j in game.visited:
                draw_line(p,dest,Color("7794b7"),2)
            elif i!=game.checkpoint or game.room_clear():
                # A stub marks a known exit without disclosing the next room.
                var tint="e699ff" if game.blocked(j) else GOLD
                draw_line(p,p.lerp(dest,.55),Color(tint),2)
    for i in game.visited:
        var p=start+Vector2(c.grid[i])*gap
        box(p.x-5,p.y-4,10,8,INK)
        box(p.x-4,p.y-3,8,6,AQUA if i==game.checkpoint else "6989a8")
        if i==Cavern.BOSS: icon(5,p-Vector2(4,4))
        elif i==game.checkpoint: box(p.x-1,p.y-1,2,2,IVORY)

func prop(id,p):
    if p.x< -36 or p.x>436 or p.y< -4 or p.y>305: return
    draw_texture_rect_region(art.props,Rect2(p.round()-Vector2(31,60),Vector2(64,64)),Rect2(id*64,0,64,64))
    if id==2:
        var t=game.elapsed*10+p.x+origin.x
        var q=p-Vector2(0,44)
        glow(q,62+int(sin(t)*4),"ff792e94")
        for j in range(5):
            var h=7+int(4*sin(t+j*14))
            box(q.x-5+2*j,q.y+4-h,3,h,"ff7026")
            box(q.x-4+2*j,q.y+4-h*.6,2,h*.6,"ffd664")
            box(q.x+sin(t+j)*6,q.y-fposmod(t+j*5,22),1,2,"ffbb51")
        box(q.x-2,q.y-1,5,5,"fff5ac")
    elif id==0: glow(p-Vector2(0,17),42,"2cbaff85")
    elif id==1: glow(p-Vector2(0,10),30,"ff71384f")
    elif id==3:
        if game.cleared:
            glow(p-Vector2(0,20),51,"4dfdebcc")
            for i in range(18):
                box(p.x+sin(i*7)*13,p.y-fposmod(game.elapsed*24+i*7,40),1,2,AQUA)
        else:
            icon(5,p-Vector2(4,24))

func sprite(kind,skin,dir,p,action,frame,ratio,flash):
    var m=cast[kind].actions[action]
    var facing="w" if dir.x<0 else "e"
    if game.top and absf(dir.y)>absf(dir.x): facing="n" if dir.y<0 else "s"
    var clip=m.clips[facing+str(skin)]
    var cell=Vector2(m.cell[0],m.cell[1])
    var pivot=Vector2(m.pivot[0],m.pivot[1])
    var src=Rect2(Vector2(int(frame)%int(m.frames),clip.row)*cell,cell)
    draw_set_transform(p.round(),0,Vector2(-1 if clip.flip else 1,1)*ratio)
    draw_texture_rect_region(m.tex,Rect2(-pivot,cell),src,Color(2.5,2.5,2.5) if flash else Color.WHITE)
    draw_set_transform(Vector2.ZERO)

func shadow(p,r):
    draw_set_transform(p.round(),0,Vector2(1,.26))
    draw_circle(Vector2.ZERO,r,Color("060a1c99"))
    draw_set_transform(Vector2.ZERO)

func monster(f):
    var p=(f.pos-origin).round()
    shadow(p,13*f.scale)
    var wind=f.state=="windup"
    var attack=f.state=="strike"
    var move="strike" if attack or wind else "run" if f.pos.distance_to(f.home)>3 else "idle"
    var frame=1 if wind else mini(5,int(f.clock*16)) if attack else int(f.phase)
    if f.kind==1: p.y+=roundf(sin(f.phase*.65)*3)
    if f.boss:
        var center=p-Vector2(0,24)
        var tint=AQUA if f.stun>0 else "da91ff"
        glow(center,69,tint+"6a")
        if f.stun<=0: draw_arc(center,37,0,TAU,32,Color("d59affa0"),2)
    if wind:
        var tint=Color("ff8860cd")
        var q0=p-Vector2(0,8)
        if f.pattern=="Slam": draw_arc(p,62,0,TAU,40,tint,2)
        elif f.pattern in ["Rush","Bolt","Fan"]:
            for a in ([-.38,0,.38] if f.pattern=="Fan" else [0]):
                var d=f.aim.rotated(a)
                var dist=77 if f.pattern=="Rush" else 144
                for i in range(14,dist,7): draw_line(q0+d*i,q0+d*(i+3),tint,1)
        elif f.pattern=="Pulse":
            if game.top: draw_arc(p,15+f.clock/f.wind*54,0,TAU,32,tint,2)
            else: box(0,Cavern.FLOOR_Y-3,400,3,"ff8d63")
        elif f.pattern=="Bloom":
            draw_arc(q0,78-55*f.clock/f.wind,0,TAU,32,tint,2)
        elif f.pattern=="Fault":
            draw_line(q0,game.pos-origin-Vector2(0,8),Color("ffbf7999"),2)
    sprite(f.kind,f.skin,f.aim,p,move,frame,f.scale,f.flash>.05)
    var h=[0,34,25,32][f.kind]*f.scale
    var q=p-Vector2(0,h)
    if game.active.size()>1:
        var near=true
        for other in game.active:
            if other.hp>0 and other.pos.distance_to(game.pos)<f.pos.distance_to(game.pos): near=false
        if near: icon(6,q-Vector2(4,24))
    if f.boss: icon(5,q-Vector2(8,11),2)
    elif f.hp<f.max_hp:
        box(q.x-11,q.y,22,4,INK)
        box(q.x-10,q.y+1,20.0*f.hp/f.max_hp,2,"ff6665")
    if wind and f.pattern not in Combat.TRIAL:
        glow(p-Vector2(0,15),36,"fc413672")
        var y=maxf(45,q.y-(23 if f.boss else 14))
        var x=clampf(q.x,23,377)
        label_at(x,y,f.pattern,"ffae79",1,true)
        box(x-17,y+9,34,2,INK)
        box(x-17,y+9,34*f.clock/f.wind,2,"ff7959")
    if f.feedback_time>0:
        label_at(clampf(p.x,32,368),maxf(47,p.y-21-25*(.45-f.feedback_time)),f.feedback,GOLD,1,true)

func hero():
    var g=game
    var p=(g.pos-origin).round()
    if g.ground: shadow(p,14)
    glow(p-Vector2(0,9),48,"53ffb33c")
    var blink=g.invincible>0 and int(g.elapsed*12)%3==0
    var attacking=g.strike>=0
    var dir=g.aim if attacking else g.face
    var frame=g.strike if attacking else g.phase if g.moving else g.elapsed*7
    sprite(g.form,3,dir,p,"strike" if attacking else "run" if g.moving else "idle",frame,1,blink or g.hurt>.1)
    if g.impact_time>0:
        var q=(g.impact_point-origin).round()
        var t=1.0-g.impact_time/.12
        glow(q,38*(1-t),"80ffdfad")
        for j in range(8):
            var ray=Vector2.from_angle(j*TAU/8)
            draw_line((q+ray*t*23).round(),(q+ray*(12+t*14)).round(),Color(AQUA if j%2 else IVORY),2)
        draw_arc(q,5+t*15,0,TAU,16,Color(IVORY),1)
    if g.guard>0:
        draw_arc(p-Vector2(0,10),21,0,TAU,24,Color(GOLD),3)
    if g.dive>0:
        for j in range(1,5): glow(p-g.dive_dir*j*7-Vector2(0,12),19,"92efffe0")
    if g.form:
        icon(6,p-Vector2(4,39 if g.form==1 else 35))
    if g.top and g.recharge>0:
        box(p.x-9,p.y+4,18,2,INK)
        box(p.x-9,p.y+4,18*(1-g.recharge/.6),1,AQUA)
    if attacking:
        var w=Run.WEAPONS[g.weapon]
        var t=g.strike
        var angle=dir.angle()+clampf((t-2.9)*.95,-1.1,1.14)*(-1 if dir.x<0 else 1)
        var pivot=p-Vector2(0,10)
        if g.pogoing():
            angle=PI*.5+clampf((t-2.5)*.14,-.32,.32)
            if t>=1 and t<4.5:
                var tip=pivot+Vector2(0,w.reach)
                glow(tip,19,"78ffdf84")
                draw_line(pivot+Vector2(0,10),tip,Color("adfff98c"),6)
                draw_arc(pivot,w.reach,PI*.32,PI*.68,16,Color(AQUA),5)
                draw_arc(pivot,w.reach+2,PI*.32,PI*.68,16,Color(IVORY),2)
        elif t>=2 and t<4:
            draw_arc(pivot,w.reach-2,dir.angle()-1.1,dir.angle()+1.1,20,Color(w.color+"87"),4)
            draw_arc(pivot,w.reach,dir.angle()-1.1,dir.angle()+1.1,20,Color(IVORY),1)
        draw_set_transform(pivot,angle,Vector2.ONE)
        draw_texture_rect_region(art.weapons,Rect2(3,-8,72,16),Rect2(0,g.weapon*16,72,16))
        draw_set_transform(Vector2.ZERO)

func world():
    var g=game
    origin=cam.round()
    if g.shake>0: origin+=Vector2(randi_range(-1,1),randi_range(-1,1))
    fx.update(g,origin)
    if g.top: overhead()
    else: side_view()
    var layers=g.cave.props[g.checkpoint].duplicate()
    doors()
    if g.checkpoint==Cavern.BOSS: layers.append([3,g.cave.gate])
    for f in g.active:
        if f.hp>0: layers.append([5,f.pos,f])
    # Give the player's silhouette priority over large attacking enemies.
    if g.top: layers.sort_custom(func(a,b):return a[1].y<b[1].y)
    layers.append([6,g.pos])
    for it in layers:
        if it[0]==6: hero()
        elif it[0]==5: monster(it[2])
        else: prop(it[0],it[1]-origin)
    fx.obstacle(self,g,origin)
    fx.foreground(self,g,origin)
    for food in [g.cave.food[g.checkpoint]]:
        if food==null: continue
        var p=food-origin-Vector2(4,5+roundf(sin(g.elapsed*3)*2))
        glow(p+Vector2(4,4),19,"ff4664ae")
        icon(0,p)
    for b in g.bolts:
        var p=b.pos-origin-Vector2(0,10)
        glow(p,20,"ef65cbb0" if b.owner==null else "ff512dd0")
        draw_circle(p.round(),4,Color(Combat.TINT[b.kind]))
        draw_circle(p.round(),2,Color(IVORY))
    for part in g.particles:
        draw_rect(Rect2((part.pos-origin).round(),Vector2(2,2)),part.color)
    for item in g.drops: icon(item.part+1,item.pos-origin-Vector2(4,4))
    for j in range(64):
        var x=fposmod(93*j+sin(g.elapsed+j)*4-origin.x*.78,400)
        var y=fposmod(j*133-g.elapsed*(6+j%9)-origin.y*.8,240)
        box(x,y,1,1,"fdea8a" if j%3 else "94fee9")
        if j%5==1: glow(Vector2(x,y),8,"ffd57165")
    if g.hurt>0: box(0,0,400,240,"ff474529")

func hud():
    var g=game
    panel(7,7,116,34)
    for i in range(g.max_hp):
        icon(0 if i<g.hp else 1,Vector2(15+i*(8 if g.max_hp>10 else 10),14))
    label_at(15,27,"LV "+str(g.level),GOLD)
    for i in range(3):
        box(44+23*i,27,22,6,"223450")
        if i<g.xp:
            box(44+23*i,27,22,6,"219678")
            box(44+23*i,27,22,3,AQUA)
    panel(281,7,112,34)
    label_at(337,14,"%02d / %s"%[g.depth,Run.FLOORS[g.depth]],IVORY,1,true)
    label_at(337,27,"{view} "+("Overhead" if g.top else "Platform"),AQUA,1,true)
    var boss=g.cave.foes.back()
    var arena=g.checkpoint==Cavern.BOSS
    if arena and not g.cleared:
        panel(131,7,139,34)
        label_at(201,13,Run.BOSSES[boss.kind]+(" / OPEN" if boss.stun>0 else ""),AQUA if boss.stun>0 else GOLD,1,true)
        box(140,24,120,5,"461f42")
        box(140,24,120.0*boss.hp/boss.max_hp,5,"ff6275")
        if boss.stun>0: box(140,32,120*boss.stun/3.05,3,AQUA)
        elif boss.state=="windup":
            box(140,32,120*boss.clock/boss.wind,3,GOLD)
    elif not arena: minimap()
    var msg=""
    var to=g.near_door()
    if arena and not g.cleared and not g.awake:
        msg=g.lesson()
    elif arena and g.cleared and g.pos.distance_to(g.cave.gate)<34:
        msg="{door} "+("Reach daylight" if g.depth==3 else "Descend")
    elif arena and boss.state=="windup" and boss.pattern in Combat.TRIAL:
        var left=boss.wind-boss.clock
        var need=1 if boss.kind==2 and 1 in g.forms else 2 if boss.kind==3 and 2 in g.forms else 0
        if boss.kind==1:
            if (g.dash_window>left if g.top else g.pos.y<Cavern.FLOOR_Y-23): msg="Hold steady"
            elif left<(.39 if g.top else .75): msg="{jump} Now"
            else: msg=g.lesson()
        elif g.form!=need and (boss.kind==3 or need!=0):
            msg="{form} Switch to "+Run.FORMS[need]
        elif boss.kind==2:
            if not need: msg=g.lesson()
            elif g.pos.distance_to(boss.pos)>139: msg="Move closer / Face Cairn"
            else: msg="{skill} Now / Dive into Cairn"
        elif g.guard>left: msg="Hold steady"
        elif left<(.45 if need else .38): msg="{skill} Now / Guard"
        else: msg=g.lesson()
    elif g.has_spikes() and g.pos.x>493 and to<0:
        msg="{down}+{attack} Pogo   /   Tap on each descent"
    elif g.room_clear() and to>=0:
        if g.blocked(to):
            var form=g.required_form(to)
            msg=("{form} Switch to " if form in g.forms else "Return as ")+Run.FORMS[form]
        else: msg="{door} "+(Run.BOSSES[boss.kind] if to==Cavern.BOSS else "Use door")
    elif g.timeout>0: msg=g.notice
    elif arena and g.cleared: msg="Gate to descend / Left door to explore"
    elif g.has_spikes() and g.room_clear() and g.pos.y>Cavern.FLOOR_Y-40:
        msg="Spike cache >   {down}+{attack} Pogo in air"
    elif not arena and g.room_clear():
        msg="Follow arrows   {door} Use door"
        if not g.top: msg="Climb shelves   {down}+{jump} Drop   {door} Use door"
    elif not arena and g.checkpoint==0 and not g.awake:
        msg="{move} Move   {jump} "+("Dash" if g.top else "Jump")+"   {attack} Attack   {pause} Help"
    if msg:
        var w=label_width(label_parts(msg))+22
        assert(w<=396,"Hint exceeds viewport: "+msg)
        var y=46 if g.pos.y-origin.y>113 or (g.has_spikes() and g.pos.x>493) else 180
        panel(200-w*.5,y,w,22)
        label_at(200,y+7,msg,AQUA,1,true)
    panel(7,203,386,35)
    label_at(14,210,"{form} "+Run.FORMS[g.form],AQUA)
    label_at(95,210,"{weapon} "+Run.WEAPONS[g.weapon].name,IVORY)
    box(95,226,85,3,"283350")
    box(95,226,85*(1-g.cooldown/g.recovery),3,GOLD)
    if g.form in [1,2] or (arena and boss.kind==3 and not g.form and 2 not in g.forms):
        label_at(14,225,"{skill} "+("Dive" if g.form==1 else "Guard"),DIM if g.ability_cd>0 else GOLD)
        if g.ability_cd>0: box(69,228,14*g.ability_cd/1.2,2,GOLD)
    else: label_at(14,225,"{pause} Help",DIM)
    for x in [87,187,280]: box(x,211,1,20,"2e435f")
    for i in range(1,4):
        icon(i+1,Vector2(165+i*29,217))
        label_at(175+i*29,217,str(g.bag[i]))
    var foe=null
    for f in g.active:
        if f.hp>0 and (foe==null or f.pos.distance_to(g.pos)<foe.pos.distance_to(g.pos)): foe=f
    if foe:
        label_at(290,212,"Resist "+Combat.TYPES[Combat.RESISTS[foe.kind]],DIM)
        label_at(290,223,"Weak   "+Combat.TYPES[Combat.WEAK[foe.kind]],GOLD)
    else:
        label_at(290,217,"{fuse} Fuse",GOLD)

func menu():
    var g=game
    box(0,0,400,240,"05091ba5")
    if g.mode=="forge":
        panel(42,26,316,188)
        label_at(200,42,"Assimilate",AQUA,2,true)
        for i in range(1,4):
            var part=Run.PARTS[i]+" "+str(g.bag[i])
            icon(i+1,Vector2(78+(i-1)*92,70))
            label_at(91+(i-1)*92,70,part)
            var y=93+29*(i-1)
            var w=Run.WEAPONS[i]
            var have=i in g.gear
            var tint=GOLD if have or g.can_fuse(i) else DIM
            if pad.layout()=="keyboard":
                label_at(60,y+5,"{"+str(i)+"}")
            elif pad.choice==i:
                box(54,y-4,292,25,"20354f")
                box(54,y-4,2,25,AQUA)
                label_at(63,y+5,">",AQUA)
                if have or g.can_fuse(i): tint=AQUA
            label_at(83,y,w.name,tint)
            label_at(171,y,Run.PARTS[w.parts[0]]+" + "+Run.PARTS[w.parts[1]],IVORY)
            label_at(295,y,"Equip" if have else "Fuse" if g.can_fuse(i) else "Need",tint)
            label_at(83,y+11,["","Wing / Fast cuts","Horn / Long reach","Spore / Magic shot"][i],DIM)
            label_at(296,y+11,"%.2fS"%w.cooldown,DIM)
        var choose="{1} {2} {3} Choose" if pad.layout()=="keyboard" else "{scroll} Select    {confirm} Choose"
        label_at(200,191,choose+"    {back} Back",AQUA,1,true)
    elif g.mode=="pause":
        panel(22,9,356,222)
        label_at(200,20,"Mosslight",AQUA,2,true)
        var hint="Clear rooms / Find the crown" if g.top else "Hold {jump} for height    {down}+{attack} Air pogo"
        label_at(200,42,hint,IVORY,1,true)
        box(38,56,324,1,"334964")
        var rows=[
            ["{move} Move","{jump} "+("Dash" if g.top else "Jump"),"{door} Door"],
            ["{attack} Hold attack","{skill} Skill","{fuse} Fuse"],
            ["{weapon} Weapon","{form} Form","{view} View"]]
        for row in range(rows.size()):
            for column in range(3):
                label_at(40+column*112,66+row*18,rows[row][column],IVORY)
        box(38,118,324,1,"334964")
        label_at(200,127,Run.FORMS[g.form]+"  /  "+Run.TRAITS[g.form],AQUA,1,true)
        label_at(200,142,Run.WEAPONS[g.weapon].name+" / "+Combat.TYPES[g.attack_type()]+" / %.2fS"%Run.WEAPONS[g.weapon].cooldown,IVORY,1,true)
        label_at(200,158,"Seed "+str(g.world_seed)+"     {mute} Sound "+("off" if muted else "on"),GOLD,1,true)
        box(38,174,324,1,"334964")
        label_at(200,184,"{restart} Restart     {new} New cave",DIM,1,true)
        label_at(200,205,"{pause} Resume",AQUA,1,true)
        if pad.layout()=="keyboard" or pad.preference!="auto":
            label_at(40,205,"{F2} Icons",DIM)
            label_at(302,205,{"auto":"Auto","ps":"PS","xbox":"Xbox"}[pad.preference],DIM)
    else:
        panel(42,26,316,188)
        var won=g.mode=="won"
        label_at(200,53,"Dawn breaks" if won else "Dissolved",GOLD,2,true)
        label_at(200,85,"All three forms absorbed" if won else "Lost in "+Run.FLOORS[g.depth],IVORY,1,true)
        label_at(200,107,"Level %d   /   %d weapons fused"%[g.level,g.gear.size()-1],AQUA,1,true)
        label_at(200,141,"Seed "+str(g.world_seed),DIM,1,true)
        if not won and g.checkpoint==Cavern.BOSS: label_at(200,159,"{confirm} Retry boss",AQUA,1,true)
        if won: label_at(200,159,"{confirm} Keep forms and gear",AQUA,1,true)
        label_at(200,182,"{restart} Replay     {new} New cave",IVORY,1,true)

func _draw():
    world()
    if game.mode=="play": hud()
    else: menu()
