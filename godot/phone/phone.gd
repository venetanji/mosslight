extends Node2D

# Present the same 400x360 field and Touch input stream as the web game.
# Controls live outside the game camera, in the safe area of the display.
const MINT=Color("88ffda")
const GOLD=Color("ffca74")
const PAPER=Color("d3e8f1")
const EDGE=Color("365769")
const INK=Color("080f1e")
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
var center=Vector2.ZERO
var knob=Vector2.ZERO
var radius=80.0
var landscape=false
var caption=""
var font=ThemeDB.fallback_font

func _ready():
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
    if OS.get_name()=="iOS":
        var safe=Rect2(DisplayServer.get_display_safe_area())
        if safe.has_area(): bounds=bounds.intersection(safe)
    if not bounds.has_area(): return
    var wide=bounds.size.x>bounds.size.y
    if landscape!=wide: interrupt()
    landscape=wide
    var design=Vector2(836,384) if wide else Vector2(400,728)
    var ratio=minf(bounds.size.x/design.x,bounds.size.y/design.y)
    var area=(bounds.size/ratio).min(Vector2(992,414) if wide else Vector2(428,886))
    scale=Vector2.ONE*ratio
    position=(bounds.get_center()-area*ratio*.5).round()
    var playing=state.get("page")=="play"
    if wide:
        var margin=(area.x-400)*.5
        var x=margin if playing else 0.0
        field=Rect2(Vector2(x,(area.y-360)*.5),FIELD)
        header=Rect2(area.x-margin+8 if playing else 412,0,margin-16 if playing else area.x-424,52)
        left=Rect2(8,4,margin-16,area.y-8)
        right=Rect2(header.position.x,65,header.size.x,area.y-86)
        menu=Rect2(416,60,area.x-432,area.y-74)
    else:
        header=Rect2(10,0,area.x-20,50)
        field=Rect2(Vector2((area.x-400)*.5,52),FIELD)
        menu=Rect2(12,426,area.x-24,area.y-442)
        left=Rect2(9,426,area.x-18,area.y-438)
        right=Rect2(area.x*.49,512,area.x*.51-10,area.y-532)
    center=Vector2(left.get_center().x if wide else area.x*.24,right.get_center().y+ (36 if wide else 0))
    radius=92 if wide else 84
    layout()

func drain():
    var stream=" ".join(events)
    events.clear()
    return stream

func render(json):
    var next=JSON.parse_string(json)
    if state.get("page")!="home" and next.page=="home": print("Mosslight touch ready")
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

func layout():
    controls.clear()
    queue_redraw()
    if not state: return
    var s=state
    caption=""
    if s.has("region"):
        var x=header.end.x-48
        if s.page=="play":
            key("pause","II",Rect2(x,3,46,44))
            x-=50
        key("sound","Off" if s.muted else "Vol",Rect2(x,3,46,44))
    var items=[]
    var columns=2
    match s.page:
        "play":
            var belt=[["forge","Forge"],["weapon","Weapon"],["form","Form"]]
            if not s.hook: belt.append(["swap","Swap"])
            if s.dive: belt.append(["skill","Dive"])
            var belt_area=Rect2(left.position,Vector2(left.size.x,111 if landscape else 54))
            grid(belt_area,belt,(2 if belt.size()==4 else 3) if landscape else belt.size())
            var spell="LV3 Hook" if s.locked else "Grapple" if s.hook else s.get("spell","Cast")
            grid(right,[["door",s.get("use","Use")],["cast",spell],["dash","Dash"],
                ["parry","Bomb" if s.bomb else "Parry"],["jump","Hop" if s.top else "Jump"],["attack","Strike",true]],2)
            caption="Outer rim to dash" if s.top else "Up to jump    /    Sides to dash    /    Down to aim"
            return
        "opening": items=[["confirm","Skip intro"]]
        "pool":
            if not s.entering: items=[["confirm","Enter portal" if s.ready else "Skip awakening",true],["back","Back"]]
        "home":
            if s.has("save"):
                items.append(["row0","Continue",true])
                caption=s.save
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
            var names=["Sound","Icons","Shake","Basics","Map"]
            for i in names.size(): items.append(["row"+str(i),names[i]+"  "+s.values[i]])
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
            items=[["weapon","Zoom "+str(int(s.zoom))],["confirm","Unpin" if s.pin else "Pin",true],["form","To pin" if s.count else "Center"],["attack",s.hint],["back","Back"]]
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
                items.append([id,s.items[i][0],s.get("choice")==i])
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
    if state.page=="atlas" and (field.has_point(p) or view.atlas.finger==id+1):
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
        if not target or target in fingers.values(): return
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
    var title=str(text).to_upper()
    while px>10 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>rect.size.x-6: px-=1
    draw_string(font,Vector2(rect.position.x,rect.get_center().y+px*.36),title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,px,color)

func _draw():
    draw_rect(Rect2(-position/scale,get_viewport_rect().size/scale),INK)
    if not state: return
    draw_texture_rect(display.get_texture(),field,false)
    draw_rect(field,EDGE,false,1)
    var heading=header
    if state.has("region"): heading.size.x-=100 if state.page=="play" else 52
    label(heading,state.get("region","Mosslight"),MINT,14)
    if state.page=="play":
        draw_circle(center,radius,Color("112b39"))
        draw_circle(center,radius*.65,INK)
        draw_circle(center,radius*.65,EDGE,false,2,true)
        var cue=state.get("hint","")
        for i in 4:
            var angle=i*PI*.5
            var color=MINT if state.top or i%2==0 else Color("9bcaff")
            if state.rim=="dash" or cue=="dash" or (i==3 and (state.rim=="jump" or cue=="jump")): color=GOLD
            draw_arc(center,radius-2,angle-.70,angle+.70,24,color,3,true)
            var tip=center+Vector2.from_angle(angle)*(radius-10)
            for sign_y in [-1,1]: draw_line(tip,tip+Vector2(-9,sign_y*8).rotated(angle),color,3,true)
        draw_circle(center+knob*radius*.64,radius*.33,MINT if "stick" in fingers.values() else Color("346174"),true,-1,true)
        if not landscape: label(Rect2(0,482,400,28),caption,PAPER,13)
    elif caption: label(Rect2(menu.position,Vector2(menu.size.x,24)),caption,GOLD,14)
    for id in controls:
        var item=controls[id]
        var r=item[0]
        var active=id in fingers.values()
        var hint=id==state.get("hint")
        var color=GOLD if hint else MINT if item[2] else PAPER
        draw_rect(r,MINT if active else Color("154744") if item[2] else Color("14283b"))
        draw_rect(r,color if hint or item[2] else EDGE,false,1.5)
        label(r,item[1],INK if active else color)
