extends RefCounted

# Godot's standardized south/east/west/north positions are Cross, Circle,
# Square and Triangle on a DualSense. Keep menu actions context-sensitive.
const PLAY={
    JOY_BUTTON_A:KEY_SPACE, JOY_BUTTON_B:KEY_E, JOY_BUTTON_X:KEY_J,
    JOY_BUTTON_LEFT_SHOULDER:KEY_Q,
    JOY_BUTTON_RIGHT_SHOULDER:KEY_L, JOY_BUTTON_START:KEY_P,
    JOY_BUTTON_RIGHT_STICK:KEY_K
}
# The same physical button can mean different things in different menus.
# Keep action tokens independent of both the caption and the active device.
const FAMILIES=["auto","ps","xbox"]
const GLYPHS={
    #            Keyboard, PlayStation, Xbox
    "move":      ["arrows","stick","stick"],
    "door":      ["enter","stick_up","stick_up"],
    "down":      ["down","stick_down","stick_down"],
    "jump":      ["space","cross","xbox_A"],
    "attack":    ["J","square","xbox_X"],
    "skill":     ["K","R3","RS"],
    "dash":      ["shift","R2","RT"],
    "parry":     ["L","R1","RB"],
    "weapon":    ["Q","L1","LB"],
    "form":      ["E","circle","xbox_B"],
    "fuse":      ["X","L2","LT"],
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

func glyph(token):
    if token not in GLYPHS: return token
    var active=layout()
    return GLYPHS[token][0 if active=="keyboard" else 1 if active=="ps" else 2]

var device=-1
var showing=false
var stick=Vector2.ZERO
var held={}
var trigger=false
var dash_held=false
var dash_latched=false
var choice=1
var nav=0
var door_latched=false
var up_held=false

func select(id):
    device=id
    showing=id>=0
    if showing: family=detect(Input.get_joy_name(id))
    stick=Vector2.ZERO
    held.clear()
    trigger=false
    dash_held=false
    dash_latched=false
    nav=0
    door_latched=false
    up_held=false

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

func scroll(delta):
    choice=1+posmod(choice-1+delta,3)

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
            if value<.3: trigger=false
            if value>.65 and not trigger:
                trigger=true
                showing=true
                choice=1
                return KEY_X
        if event.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]: return 0
        if absf(value)>.3: showing=true
        if event.axis==JOY_AXIS_LEFT_X: stick.x=value
        else:
            stick.y=value
            if absf(value)<.35: nav=0
            if mode=="forge" and absf(value)>.65 and nav==0:
                nav=signi(roundi(value))
                scroll(nav)
        return 0
    var b=event.button_index
    held[b]=event.pressed
    if not event.pressed: return 0
    showing=true
    if mode=="forge":
        match b:
            JOY_BUTTON_DPAD_UP: scroll(-1)
            JOY_BUTTON_DPAD_DOWN: scroll(1)
            JOY_BUTTON_A: return KEY_1+choice-1
            JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_RIGHT_STICK: return KEY_X
        return 0
    if mode=="pause" and b in [JOY_BUTTON_BACK,JOY_BUTTON_TOUCHPAD]: return KEY_F6
    if mode in ["pause","won","lost"]:
        match b:
            JOY_BUTTON_LEFT_SHOULDER: return KEY_R
            JOY_BUTTON_RIGHT_SHOULDER: return KEY_N
            JOY_BUTTON_X: return KEY_M
            JOY_BUTTON_START,JOY_BUTTON_B: return KEY_P
            JOY_BUTTON_A: return KEY_ENTER if mode!="pause" else KEY_P
        return 0
    return PLAY.get(b,0)

func use_door(game):
    var y=minf(stick.y,-1.0 if held.get(JOY_BUTTON_DPAD_UP,false) else 0.0)
    if y>-.3:
        door_latched=false
        up_held=false
    var fresh=not up_held
    if y<=-.7: up_held=true
    if y>-.7 or door_latched or game.mode!="play": return false
    # Walking north past a shrine must never change views by itself.
    if game.shrine_index()>=0:
        door_latched=true
        return fresh and game.shift_ready()
    var gate=game.checkpoint==game.Cavern.BOSS and game.cleared and game.pos.distance_to(game.cave.gate)<34
    if not gate and (not game.room_clear() or game.near_door()<0): return false
    # Consume an early repeat until neutral, but still pass Up through to movement.
    door_latched=true
    return gate or game.door_cooldown<=0
