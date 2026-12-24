extends "res://game/pixel_ui.gd"

# The desktop pause panel has a free column opposite the map. On narrow
# screens expose a separate sheet over the canvas, leaving Resume available.
const OPEN=Rect2(270,17,104,36)
var selected=0
var expanded=false
var score

func _ready():
    var host=get_parent()
    score=host.score
    pad=host.pad
    touch=host.touch
    if touch.browser: touch.mixer_pressed.connect(pointer)
    art=host.art
    z_index=3
    visible=false

func _process(_dt):
    sync_visibility()

func sync_visibility():
    var host=get_parent()
    var paused=not host.title.page and host.game.mode=="pause"
    if paused!=visible:
        visible=paused
        expanded=false
        queue_redraw()

func adjust(direction):
    if selected==score.CHANNELS.size():
        score.reduced=not score.reduced
    else:
        var bus=score.CHANNELS[selected]
        score.set_level(bus,score.levels[bus]+direction*10)
    var host=get_parent()
    host.title.settings.save(host)
    queue_redraw()

func pointer(p):
    # The browser publishes pause state in a physics tick. Accept the
    # queued tap against that state even before the next _process frame;
    # otherwise that frame resets expanded and silently drops the tap.
    sync_visibility()
    if not visible: return
    if touch.browser and OPEN.has_point(p):
        expanded=not expanded
        queue_redraw()
        return
    if touch.browser and not expanded: return
    var row=floori((p.y-66)/54) if touch.browser else floori((p.y-103)/31)
    if row<0 or row>score.CHANNELS.size(): return
    if not touch.browser and (p.x<18 or p.x>130): return
    selected=row
    adjust(1 if p.x>(200 if touch.browser else 74) else -1)

func _input(event):
    sync_visibility()
    if not visible: return
    # Mobile canvas presses already arrive via Touch.read. A second
    # delivery through the engine would immediately close the mixer.
    if touch.browser and (event is InputEventScreenTouch or event is InputEventMouseButton): return
    if event is InputEventScreenTouch and event.pressed:
        pointer(event.position)
    elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        if event.device!=InputEvent.DEVICE_ID_EMULATION: pointer(event.position)
    elif not touch.browser or expanded:
        var key=0
        if event is InputEventKey and event.pressed and not event.echo:
            key=event.keycode
        elif event is InputEventJoypadButton and event.pressed and event.device==pad.device:
            key={JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
                JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT}.get(event.button_index,0)
        if key in [KEY_UP,KEY_DOWN]:
            selected=posmod(selected+(1 if key==KEY_DOWN else -1),score.CHANNELS.size()+1)
            queue_redraw()
        if key in [KEY_LEFT,KEY_RIGHT]: adjust(1 if key==KEY_RIGHT else -1)

func _draw():
    if touch.browser:
        if expanded:
            box(12,12,376,336,INK)
            panel(12,12,376,336)
            label_at(44,30,"Audio",AQUA,2)
        panel(270,17,104,36)
        label_at(322,27,"Back" if expanded else "Mix",AQUA,2,true)
        if not expanded: return
    else:
        panel(18,69,112,222)
        label_at(74,80,"Mix",AQUA,2,true)
        label_at(74,266,"Arrows / D-pad",DIM,1,true)
    var x=200 if touch.browser else 74
    var zoom=2 if touch.browser else 1
    for i in range(score.CHANNELS.size()+1):
        var y=73+i*54 if touch.browser else 108+i*31
        var tint=GOLD if selected==i else IVORY
        var toggle=i==score.CHANNELS.size()
        var name="Reduced" if toggle else score.CHANNELS[i]
        var value=("On" if score.reduced else "Off") if toggle else str(score.levels[name])+"%"
        label_at(x,y,name+" "+value,tint,zoom,true)
        var radius=139 if touch.browser else 47
        label_at(x-radius,y,"-",tint,zoom,true)
        label_at(x+radius,y,"+",tint,zoom,true)
        if not toggle:
            var w=100*zoom-12
            box(x-w/2,y+zoom*12,w,zoom*3,"334964")
            box(x-w/2,y+zoom*12,w*score.levels[name]/100.0,zoom*3,AQUA)
