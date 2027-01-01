extends Node2D

# Present the same full-screen field and Touch input stream as the web game.
# Controls live outside the game camera, in the safe area of the display.
const MINT=Color("88ffda")
const GOLD=Color("ffca74")
const PAPER=Color("d3e8f1")
const EDGE=Color("365769")
const INK=Color("080f1e")
const STICK=preload("res://phone/thumbstick.png")
const FIELD=Vector2(400,360)
var display=SubViewport.new()
var view=preload("res://game/mosslight.tscn").instantiate()
var state={}
var controls={}
var fingers={}
var events=[]
var field=Rect2()
var left=Rect2()
var right=Rect2()
var header=Rect2()
var menu=Rect2()
var board=Rect2()
var center=Vector2.ZERO
var knob=Vector2.ZERO
var radius=80.0
var landscape=false
var caption=""
const PixelUI=preload("res://game/pixel_ui.gd")
const EMBLEMS=preload("res://phone/emblems.png")
var key_frame=StyleBoxTexture.new()

func _ready():
    key_frame.texture=preload("res://phone/moss-key.png")
    for side in 4: key_frame.set_texture_margin(side,16)
    display.size=Vector2i(FIELD)
    display.disable_3d=true
    display.audio_listener_enable_2d=true
    display.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    display.world_2d=World2D.new()
    add_child(display)
    view.touch.browser=self
    display.add_child(view)
    get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
    get_viewport().size_changed.connect(resize)
    resize()

func _notification(what):
    if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
        interrupt()

func clear():
    fingers.clear()
    events=["clear"]
    knob=Vector2.ZERO
    queue_redraw()

func interrupt():
    clear()
    if state.get("page")=="play": events.append("pause")

func resize():
    var bounds=Rect2(Vector2.ZERO,get_viewport_rect().size)
    if OS.get_name() in ["iOS","Android"]:
        var safe=Rect2(DisplayServer.get_display_safe_area())
        if safe.has_area(): bounds=bounds.intersection(safe)
    if not bounds.has_area(): return
    var wide=bounds.size.x>bounds.size.y
    if landscape!=wide: interrupt()
    landscape=wide
    board=Rect2()
    if state.get("page") in ["play","atlas"]:
        var unit=bounds.size.y/408.0 if wide else bounds.size.x/400.0
        # Snap the game texture to whole device pixels when that keeps
        # the intended phone framing and leaves both thumb zones clear.
        var snapped=roundf(unit)
        if snapped>=1 and absf(snapped-unit)<=.16*unit and minf(bounds.size.x,bounds.size.y)>=352*snapped:
            unit=snapped
        var size=(bounds.size/unit).round()
        scale=Vector2.ONE*unit
        position=bounds.position
        field=Rect2(Vector2.ZERO,size)
        display.size=Vector2i(size)
        if view.VIEW!=size: view.resize_touch(size)
        header=Rect2(8,50,size.x-16,46)
        left=Rect2(10,50,253,44)
        # The thumb rests on Strike. Leave a grip below both hands in portrait.
        var low=clampf(size.y*.05,14,27) if wide else clampf(size.y*.14,54,134)
        var reach=minf(88,(size.y-low-100)/3.0) if wide else clampf((size.x-210)/1.9,75,88)
        right=Rect2(size-Vector2(14,low)-Vector2(1.9,3)*reach,Vector2(1.9,3)*reach)
        # Keep the thumb rest in place while shortening the stroke to the rim.
        var rest=minf(85,(right.position.x-19)/2.1)
        center=Vector2(rest+15,size.y-rest-low)
        radius=roundf(rest*.78)
        menu=Rect2(9,size.y-(61 if wide else 105),size.x-18,52 if wide else 97)
    else:
        display.size=Vector2i(FIELD)
        if view.VIEW!=FIELD: view.resize_touch(FIELD)
        var design=Vector2(848 if not state.has("region") else 836,384) if wide else Vector2(400,728)
        var ratio=minf(bounds.size.x/design.x,bounds.size.y/design.y)
        var area=(bounds.size/ratio).min(Vector2(992,414) if wide else Vector2(428,886))
        scale=Vector2.ONE*ratio
        position=(bounds.get_center()-area*ratio*.5).round()
        if not state.has("region"):
            # Share a baseline and top edge with the animated title. On tall
            # phones center the pair instead of stretching the button rows.
            if wide:
                var origin=((area-Vector2(824,360))*.5).round()
                field=Rect2(origin,FIELD)
                board=Rect2(origin+Vector2(424,0),FIELD)
            else:
                var height=minf(360,area.y-414)
                var origin=((area-Vector2(400,388+height))*.5).round()
                field=Rect2(origin,FIELD)
                board=Rect2(origin+Vector2(6,388),Vector2(388,height))
            menu=board.grow_individual(-20,-22,-20,-18)
        elif wide:
            field=Rect2(Vector2(0,(area.y-360)*.5),FIELD)
            header=Rect2(412,0,area.x-424,52)
            menu=Rect2(416,60,area.x-432,area.y-74)
        else:
            header=Rect2(10,0,area.x-20,50)
            field=Rect2(Vector2((area.x-400)*.5,52),FIELD)
            menu=Rect2(12,426,area.x-24,area.y-442)
    layout()

func drain():
    var stream=" ".join(events)
    events.clear()
    return stream

func render(json):
    var next=JSON.parse_string(json)
    var changed=next.page!=state.get("page")
    if changed or next.get("top")!=state.get("top"): clear()
    state=next
    if changed: resize()
    else: layout()

func key(id,text,rect,highlight=false):
    controls[id]=[rect,text,highlight]

func grid(rect,items,columns):
    if not items: return
    var rows=ceili(float(items.size())/columns)
    var height=minf(70,(rect.size.y+7)/rows-7)
    var width=(rect.size.x+7)/columns-7
    var start=rect.get_center().y-(height+7)*rows*.5+3.5
    for i in items.size():
        var item=items[i]
        var x=rect.position.x+(i%columns)*(width+7)
        if columns==2 and i==items.size()-1 and i%2==0: x+=(width+7)*.5
        key(item[0],item[1],Rect2(x,start+floorf(float(i)/columns)*(height+7),width,height),item.size()>2 and item[2])

# Offsets are multiples of the strike diameter, matching web/touch.css.
func action_key(id,x,y,diameter):
    var unit=right.size.y/3.0
    var pos=(right.position+unit*Vector2(x,y)).round()
    key(id,"",Rect2(pos,Vector2.ONE*roundi(diameter*unit)),id=="attack")

func layout():
    controls.clear()
    queue_redraw()
    if not state: return
    var s=state
    caption=""
    if s.has("region") and s.page!="atlas":
        var x=header.end.x-48
        if s.page=="play":
            key("pause","II",Rect2(x,header.position.y,46,44))
            key("atlas","Map",Rect2(x-52,header.position.y,46,44))
        else: key("sound","Off" if s.muted else "Vol",Rect2(x,3,46,44))
    var items=[]
    var columns=2
    match s.page:
        "play":
            var belt=[["weapon","Weapon"],["form","Form"]]
            if not s.hook: belt.append(["swap","Swap"])
            if s.dive: belt.append(["skill","Dive"])
            if s.forge: belt.append(["forge","Forge"])
            var width=minf(52*belt.size()-7,controls.atlas[0].position.x-left.position.x-6)
            grid(Rect2(left.position,Vector2(width,44)),belt,belt.size())
            action_key("door",.09,.12,.68)
            action_key("cast",1.04,.17,.68)
            action_key("attack",0,.94,1)
            action_key("parry",1.12,1.07,.76)
            action_key("jump",.57,2.07,.9)
            caption="Outer rim to dash" if s.top else "Flick diagonally up for a dash jump"
            if s.shaft: caption="Roll across the top to kick off a wall"
            return
        "opening": items=[["confirm","Skip intro"]]
        "pool":
            if not s.entering: items=[["confirm","Enter portal" if s.ready else "Skip awakening",true],["back","Back"]]
        "home":
            if s.has("save"):
                items.append(["row0","Continue",true])
            items.append_array([["row1","New run",not s.has("save")],["row2","Camp journal"],["row3","Settings"]])
            columns=1
        "difficulty":
            caption="Choose difficulty"
            items=[["row0","Easy   /   Retry at shrines"],["row1","Normal   /   Restart floor",true],["row2","Hard   /   One life"],["back","Back"]]
            columns=1
        "replace":
            caption="Replace "+s.save+"?"
            items=[["row0","Keep run",true],["row1","Replace  /  "+s.difficulty]]
        "settings":
            var names=["Sound","Icons","Shake","Basics","Minimap"]
            for i in names.size(): items.append(["row"+str(i),names[i]+" / "+s.values[i]])
            if view.title.settings.store_links:
                items.append_array([["row5","Privacy policy"],["row6","Support"]])
            items.append(["back","Back"])
        "journal":
            var tabs=["Runs","Bestiary","Recipes","Lore"]
            items=[["weapon",tabs[posmod(int(s.tab)-1,4)]],["form",tabs[(int(s.tab)+1)%4]]]
            if s.scroll: items.append_array([["up","Previous"],["down","Next"]])
            items.append(["back","Back"])
        "pause":
            items=[["pause","Resume",true],["confirm","Map"],["settings","Settings"],["fx","Full FX" if s.reduced else "Reduce FX"],["checkpoint","Checkpoint"],["title","Title"]]
            if s.has("basics"): items.append(["swap",s.basics])
        "atlas":
            columns=5 if landscape else 3
            items=[["weapon","Zoom "+str(int(s.zoom))],["confirm","Unpin" if s.pin else "Pin",true],["form","To pin" if s.count else "Center"],["attack","Hints / "+s.hint],["back","Back"]]
        "lost":
            if not s.wait:
                if s.retry: items.append(["confirm",s.retry,true])
                items.append(["title","Title"])
        "won": items=[["confirm","Keep forms and gear",true],["title","Title"]]
        "talk":
            items=[["confirm","Continue",true],["back","Back"]]
            if s.ask: items.append(["form","Ask"])
        "shop","forge":
            for i in s.items.size():
                var id=str(i+1) if s.page=="shop" else str(i) if i else "weapon"
                items.append([id,str(i+1)+"  "+s.items[i][0],s.get("choice")==i])
            items.append(["form",s.next])
            if s.get("action",""): items.append(["confirm",s.action,true])
            if s.has("reserve"): items.append(["swap","To "+s.reserve])
            items.append(["back","Back"])
    var area=menu
    if caption:
        area.position.y+=26
        area.size.y-=26
    grid(area,items,columns)

func steer(p):
    var offset=(p-center)/radius
    knob=offset.limit_length()
    events.append("@%d,%d"%[roundi(100*offset.x),roundi(100*offset.y)])
    queue_redraw()

func _input(event):
    if not state: return
    if event is InputEventKey or event is InputEventJoypadButton:
        view._input(event)
        return
    if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
    var p=to_local(event.position)
    var id=event.index
    var playing=state.page=="play"
    var target=fingers.get(id,"")
    if state.page=="atlas" and ((not target and view.atlas.frame.has_point(p)) or view.atlas.finger==id+1):
        var copy=event.duplicate()
        copy.position=p-field.position
        view._input(copy)
        return
    if event is InputEventScreenDrag:
        if target=="stick": steer(p)
        return
    if event.pressed:
        if state.page=="pause" and field.has_point(p):
            var ratio=(p-field.position)/FIELD
            events.append("mix,%s,%s"%[ratio.x,ratio.y])
            return
        if playing and p.distance_to(center)<=radius*1.1:
            target="stick"
        else:
            for name in controls:
                if controls[name][0].has_point(p):
                    target=name
                    break
        if not target or target in fingers.values() or unavailable(target): return
        fingers[id]=target
        if target=="stick": steer(p)
        elif playing or target=="sound": events.append(target)
    elif target:
        fingers.erase(id)
        if target=="stick":
            events.append("cancel" if event.canceled else "neutral")
            knob=Vector2.ZERO
        elif playing: events.append("-"+target)
        elif target!="sound" and not event.canceled and target in controls and controls[target][0].has_point(p):
            events.append(target)
    queue_redraw()

func label(rect,text,color=PAPER,px=15):
    var title=str(text)
    if not title: return
    # Cancel the safe-area transform for text only. Every pixel in the
    # game's 5x7 lettering now occupies an integer block on the panel.
    var available=floori((rect.size.x-6)*scale.x/(6*title.length()))
    var zoom=maxi(1,mini(available,roundi(px*scale.y/10)))
    var corner=(rect.get_center()*scale-Vector2(3*title.length(),4)*zoom).round()
    draw_set_transform(Vector2.ZERO,0,Vector2.ONE/scale)
    PixelUI.bitmap(self,view.art.type,corner.x,corner.y,title,color,zoom)
    draw_set_transform(Vector2.ZERO)

func box(x,y,w,h,color):
    draw_rect(Rect2(x,y,w,h),Color(color))

func glow(p,r,color):
    draw_texture_rect(view.art.light,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,Color(color))

func board_row(id,item,active):
    var r=item[0]
    var home=state.page=="home"
    var focus=item[2]
    var color=INK if active else MINT if focus else Color("fff1c4")
    var fill=MINT if active else Color("17434d") if focus else Color("102f37")
    draw_rect(r,fill)
    box(r.position.x,r.end.y-1,r.size.x,1,"37655a" if focus else "1a4045")
    if home and focus:
        for side in [-1,1]:
            var p=(r.get_center()+Vector2(side*(r.size.x*.5-20),0)).round()
            glow(p,15,"ffc56b60")
            for i in range(-4,5):
                var span=4-absi(i)
                box(p.x-span,p.y+i,span*2+1,1,INK if active else GOLD)
    var text=r
    if home and id=="row0":
        text.position.y-=10
        var detail=r
        detail.position.y+=14
        label(detail,state.save,INK if active else GOLD,13)
    label(text,item[1],color,22 if home else 18)

func unavailable(id):
    if state.page!="play": return false
    if id=="cast": return state.get("casts",-1)==0
    return id=="swap" and not state.has("reserve")

func emblem(id):
    if id=="sound" and state.muted: return "muted"
    if id=="cast": return state.cast_icon
    if id=="parry" and state.bomb: return "bomb"
    return id

# Step the corners in two-pixel increments inside the moss lip.
func inset(r,color):
    draw_rect(r.grow_individual(-6,0,-6,0),color)
    draw_rect(r.grow_individual(-3,-2,-3,-2),color)
    draw_rect(r.grow_individual(-1,-4,-1,-4),color)
    draw_rect(r.grow_individual(0,-6,0,-6),color)

func button(id,item):
    var r=item[0]
    var active=id in fingers.values() and not unavailable(id)
    if board.has_area():
        board_row(id,item,active)
        return
    var playing=state.page=="play"
    var action=playing and r.position.y>header.end.y
    var hint=id==state.get("hint")
    var ink=GOLD if hint else MINT if item[2] else Color("e2f6ce")
    # Nine-slice the moss outside the touch area so labels keep their width.
    var frame=Rect2(r.position.round(),r.size.round()).grow(3)
    if active: frame.position.y+=2
    draw_style_box(key_frame,frame)
    var face=frame.grow(-9)
    if active or hint or item[2]:
        var tint=Color("287d69") if active else Color("5c391b") if hint else Color("14483e")
        inset(face,Color.WHITE if active else ink)
        inset(face.grow(-1),tint)
    if playing or id=="sound":
        var dim=roundi(r.size.x*.56) if action else 26
        var at=frame.get_center()-Vector2.ONE*dim*.5
        var tile=view.touch.ICONS[emblem(id)]
        var faded=unavailable(id) or (id=="cast" and state.locked)
        var tint=Color("9aa5b08c") if faded else Color.WHITE
        draw_texture_rect_region(EMBLEMS,Rect2(at.round(),Vector2.ONE*dim),Rect2(tile*16,0,16,16),tint)
        if id=="cast" and state.has("casts"):
            var count=str(int(state.casts))
            var size=Vector2(maxi(19,10*count.length()+6),18)
            var badge=Rect2(frame.end-size-Vector2(3,3),size)
            var color=Color("9baaba") if faded else GOLD
            draw_rect(badge,INK)
            draw_rect(badge,color,false,1)
            label(badge,count,color,16)
    else: label(frame.grow(-5),item[1],ink,18)

func stick_sprite(frame,at,r,tint):
    var cell=STICK.get_height()
    var size=Vector2.ONE*r*2
    draw_texture_rect_region(STICK,Rect2((at-size*.5).round(),size),
        Rect2(frame*cell,0,cell,cell),tint)

func draw_stick():
    var pressed="stick" in fingers.values()
    stick_sprite(0,center,radius,Color.WHITE if pressed else Color("ffffffdf"))
    var cue=state.get("hint","")
    for i in 4:
        var angle=i*PI*.5
        if state.rim=="dash" or cue in ["move","dash"] or (i==3 and (state.rim=="jump" or cue=="jump")):
            glow(center+Vector2.from_angle(angle)*radius*.77,21,"ffca638c")
    if state.shaft:
        for side in [-1,1]:
            glow(center+Vector2(.49*side,-.64)*radius,14,"ffc16dbc")
    var at=center+knob*radius*.58
    stick_sprite(1,at,radius,Color.WHITE if pressed else Color("ddeddf"))

func _draw():
    draw_rect(Rect2(-position/scale,get_viewport_rect().size/scale),INK)
    if not state: return
    draw_texture_rect(display.get_texture(),field,false)
    if state.page not in ["play","atlas"]:
        draw_rect(field,EDGE,false,1)
        if board.has_area():
            view.moss.frame(self,board.position.x,board.position.y,board.size.x,board.size.y)
        else:
            var heading=header
            heading.size.x-=52
            label(heading,state.region,MINT,14)
    if state.page=="play":
        draw_stick()
        if not landscape and field.size.y>=580:
            label(Rect2(0,(field.size.y+right.end.y)*.5-14,field.size.x,28),caption,PAPER,12)
    elif caption: label(Rect2(menu.position,Vector2(menu.size.x,24)),caption,GOLD,14)
    for id in controls: button(id,controls[id])
