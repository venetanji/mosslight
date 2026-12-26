extends RefCounted

# Godot's standardized south/east/west/north positions are Cross, Circle,
# Square and Triangle on a DualSense. Keep menu actions context-sensitive.
const PLAY={
    JOY_BUTTON_LEFT_STICK:KEY_H,
    JOY_BUTTON_RIGHT_STICK:KEY_V,
    JOY_BUTTON_A:KEY_SPACE, JOY_BUTTON_B:KEY_L, JOY_BUTTON_X:KEY_J, JOY_BUTTON_Y:KEY_ENTER,
    JOY_BUTTON_LEFT_SHOULDER:KEY_Q,
    JOY_BUTTON_RIGHT_SHOULDER:KEY_E, JOY_BUTTON_START:KEY_P
}
# The same physical button can mean different things in different menus.
# Keep action tokens independent of both the caption and the active device.
const FAMILIES=["auto","ps","xbox"]
const GLYPHS={
    #            Keyboard, PlayStation, Xbox
    "move":      ["arrows","stick","stick"],
    "door":      ["enter","triangle","xbox_Y"],
    "down":      ["down","stick_down","stick_down"],
    "jump":      ["space","cross","xbox_A"],
    "attack":    ["J","square","xbox_X"],
    "dash":      ["shift","R2","RT"],
    "parry":     ["L","circle","xbox_B"],
    "weapon":    ["Q","L1","LB"],
    "form":      ["E","R1","RB"],
    "fuse":      ["X","create","view"],
    "cast":      ["F","L2","LT"],
    "swap":      ["V","R3","RS"],
    "view":      ["V","create","view"],
    "pause":     ["P","menu","menu"],
    "mute":      ["M","square","xbox_X"],
    "restart":   ["R","L1","LB"],
    "new":       ["N","R1","RB"],
    "confirm":   ["enter","cross","xbox_A"],
    "back":      ["X","circle","xbox_B"]
}
var family="xbox"
var preference="auto"

static func detect(name):
    var lower=name.to_lower()
    for part in ["dualsense","dualshock","playstation","ps4","ps5","sony"]:
        if part in lower: return "ps"
    return "ps" if lower=="wireless controller" else "xbox"

func layout():
    if preference!="auto": return preference
    return family if showing else "keyboard"

func dive_prompt():
    return "{K}" if layout()=="keyboard" else "{dash}+{attack}"

func glyph(token):
    if token not in GLYPHS: return token
    var active=layout()
    return GLYPHS[token][0 if active=="keyboard" else 1 if active=="ps" else 2]

var device=-1
var showing=false
var stick=Vector2.ZERO
var held={}
var cast_latched=false
var dash_held=false
var dash_latched=false
var choice=1
var nav=0

func select(id):
    device=id
    showing=id>=0
    if showing: family=detect(Input.get_joy_name(id))
    stick=Vector2.ZERO
    held.clear()
    cast_latched=false
    dash_held=false
    dash_latched=false
    nav=0

func movement():
    var d=Vector2(int(held.get(JOY_BUTTON_DPAD_RIGHT,false))-int(held.get(JOY_BUTTON_DPAD_LEFT,false)),
        int(held.get(JOY_BUTTON_DPAD_DOWN,false))-int(held.get(JOY_BUTTON_DPAD_UP,false)))
    if d!=Vector2.ZERO: return d.normalized()
    if stick.length()<.24: return Vector2.ZERO
    var dir=stick.normalized()
    if absf(dir.x)<.22: dir.x=0
    if absf(dir.y)<.22: dir.y=0
    return dir.normalized()

func jumping():
    return held.get(JOY_BUTTON_A,false)

func attacking():
    return held.get(JOY_BUTTON_X,false)

func scroll(delta,mode):
    if mode=="shop":
        choice=1+posmod(choice-1+delta,4)
        return
    choice=posmod(choice+delta,4)

func handle(event,mode):
    if event.device!=device:
        # Do not switch prompts on drift or release from a second pad.
        if device<0 or event.device not in Input.get_connected_joypads(): return 0
        if event is InputEventJoypadButton:
            if not event.pressed: return 0
        elif event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT] or absf(event.axis_value)<.65:
            return 0
        select(event.device)
    if event is InputEventJoypadMotion:
        var value=event.axis_value
        if event.axis==JOY_AXIS_TRIGGER_RIGHT:
            if value<.3:
                dash_held=false
                dash_latched=false
            if value>.65 and not dash_latched:
                dash_latched=true
                showing=true
                dash_held=mode=="play"
                if dash_held: return KEY_SHIFT
            return 0
        if event.axis==JOY_AXIS_TRIGGER_LEFT:
            if value<.3: cast_latched=false
            if value>.65 and not cast_latched:
                cast_latched=true
                showing=true
                if mode=="play": return KEY_F
            return 0
        if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return 0
        if absf(value)>.3: showing=true
        if event.axis==JOY_AXIS_LEFT_X: stick.x=value
        else:
            stick.y=value
            if absf(value)<.35: nav=0
            if mode in ["forge","shop","title"] and absf(value)>.65 and nav==0:
                nav=signi(roundi(value))
                if mode=="title": return KEY_DOWN if nav>0 else KEY_UP
                scroll(nav,mode)
        return 0
    var b=event.button_index
    if event.pressed and held.get(b,false): return 0
    held[b]=event.pressed
    if not event.pressed: return 0
    showing=true
    if mode=="talk":
        return {JOY_BUTTON_Y:KEY_ENTER,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_X,
            JOY_BUTTON_RIGHT_SHOULDER:KEY_E,JOY_BUTTON_START:KEY_X}.get(b,0)
    if mode=="pool":
        return {JOY_BUTTON_Y:KEY_ENTER,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_X}.get(b,0)
    if mode=="atlas":
        return {JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,
            JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,
            JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,
            JOY_BUTTON_X:KEY_J,JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_START:KEY_X,JOY_BUTTON_B:KEY_X}.get(b,0)
    if mode=="pause" and b==JOY_BUTTON_Y: return KEY_ENTER
    if mode=="title":
        match b:
            JOY_BUTTON_DPAD_UP: return KEY_UP
            JOY_BUTTON_DPAD_DOWN: return KEY_DOWN
            JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER: return KEY_Q
            JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER: return KEY_E
            JOY_BUTTON_A,JOY_BUTTON_START: return KEY_ENTER
            JOY_BUTTON_B: return KEY_X
        return 0
    if mode=="pause" and b==JOY_BUTTON_LEFT_STICK: return KEY_O
    if mode=="play" and b in [JOY_BUTTON_BACK,JOY_BUTTON_TOUCHPAD]:
        choice=1
        return KEY_X
    if mode in ["forge","shop"]:
        match b:
            JOY_BUTTON_RIGHT_STICK: return KEY_V
            JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER: return KEY_E
            JOY_BUTTON_DPAD_UP: scroll(-1,mode)
            JOY_BUTTON_DPAD_DOWN: scroll(1,mode)
            JOY_BUTTON_A: return KEY_Q if choice==0 else KEY_1+choice-1
            JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_BACK,JOY_BUTTON_TOUCHPAD: return KEY_X
        return 0
    if mode=="pause" and b in [JOY_BUTTON_BACK,JOY_BUTTON_TOUCHPAD]: return KEY_F6
    if mode in ["pause","won","lost"]:
        match b:
            JOY_BUTTON_LEFT_SHOULDER: return KEY_R
            JOY_BUTTON_RIGHT_SHOULDER: return KEY_N
            JOY_BUTTON_X: return KEY_M if mode=="pause" else 0
            JOY_BUTTON_START,JOY_BUTTON_B: return KEY_P
            JOY_BUTTON_A: return KEY_ENTER if mode!="pause" else KEY_P
        return 0
    return PLAY.get(b,0)
