extends SceneTree

var view
var cold=false
var interrupted=false
var reconnect_at=0
var confirmed=false
var joined=false
var seat=-1
var done=0
var requested=false
var switched=false

func press(button):
    var event=InputEventJoypadButton.new()
    event.device=view.pad.device
    event.button_index=button
    event.pressed=true
    view._input(event)
    event.pressed=false
    view._input(event)

func _initialize(): call_deferred("begin")

func begin():
    cold="--cold" in OS.get_cmdline_user_args()
    view=load("res://net/join.tscn").instantiate()
    root.add_child(view)
    view.endpoint.text="wss://127.0.0.1:"+OS.get_environment("MOSS_PORT")
    view.code.text=OS.get_environment("MOSS_CODE")
    if cold:
        seat=int(OS.get_environment("MOSS_SEAT"))
        view.code.text=FileAccess.get_file_as_string("user://proof%d"%seat)
    view.connect_party()
    # A live controller on the test machine must not steer the scripted clients.
    view.set_process_input(false)

func _physics_process(_dt):
    if done:
        var elapsed=Time.get_ticks_msec()-done
        if not view.party or view.game.mode!="won": return elapsed>400
        if view.ending.time>=.55 and view.ending.time<view.ending.DAWN:
            view.command(KEY_ENTER)
            assert(view.ending.time>=view.ending.DAWN and view.game.mode=="won")
            view.score.silence()
        if elapsed<980: return false
        assert(view.ending.time>=view.ending.DAWN)
        return true
    if reconnect_at and Time.get_ticks_msec()>=reconnect_at:
        reconnect_at=0
        view.retry.pressed.emit()
        view.set_process_input(false)
    if not view or not view.party or not view.client.lobby: return false
    var p=view.party
    var g=view.game
    if seat<0:
        seat=view.seat
        var f=FileAccess.open("user://proof%d"%seat,FileAccess.WRITE)
        assert(view.recovery_code.text.length()==48)
        f.store_string(view.recovery_code.text)
        f.close()
    assert(view.seat==seat)
    if p.ended:
        assert(p.outcome=="victory" and g.mode=="won")
        print("PASS owned seat ",seat," won tick ",p.tick)
        done=Time.get_ticks_msec()
        return false
    if not view.client.running:
        if not cold and not confirmed:
            view.command(KEY_ENTER)
            confirmed=true
        return false
    if view.wait_release: return false
    if "--kin-pack" in OS.get_cmdline_user_args():
        var foe=g.active[0]
        if not foe.has("anger"):
            assert(g.world.kin and g.friendly(foe) and g.room_clear())
            if seat==2 and p.tick>25: view.pad.held[JOY_BUTTON_X]=true
        else:
            view.pad.held.clear()
            assert(not g.room_clear() and g.friendly(foe)==(seat!=2))
            print("PASS owned seat ",seat," sees P3 exposed")
            done=Time.get_ticks_msec()
        return false
    if "--arena" in OS.get_cmdline_user_args(): return combat(p,g)
    if p.bonds[seat]==0:
        if seat==2:
            if not requested:
                view.pad.select(99)
                press(JOY_BUTTON_RIGHT_SHOULDER)
                press(JOY_BUTTON_B)
                assert(view.extra.preview==0)
                press(JOY_BUTTON_RIGHT_SHOULDER)
                press(JOY_BUTTON_LEFT_SHOULDER)
                assert(view.extra.preview==9)
                requested=true
            elif p.previews[seat]==9: press(JOY_BUTTON_A)
        elif not p.previews[seat]: view.command([KEY_7,KEY_8,KEY_9,KEY_4][seat])
        else: view.command(KEY_B)
        return false
    if 0 in p.bonds: return false
    if not g.form and not switched:
        if seat==2: press(JOY_BUTTON_RIGHT_SHOULDER)
        else: view.command(KEY_E)
        switched=true
        return false
    if not p.actors.all(func(a):return a.form!=0): return false
    assert(p.actors.map(func(a):return a.body())==[7,8,9,4])
    if not cold and p.transitions==0 or cold and p.transitions==1:
        if g.shift_cd<=0 and p.ready[seat]<0 and p.tick%12<3: view.command(KEY_ENTER)
        return false
    if cold or p.tick>=156:
        assert(p.bonds==[7,8,9,4] and g.top!=cold)
        print("PASS owned seat ",seat," transitions ",p.transitions," tick ",p.tick)
        done=Time.get_ticks_msec()
        return false
    if not cold and not interrupted and seat==2 and p.tick>68:
        interrupted=true
        view._notification(NOTIFICATION_APPLICATION_PAUSED)
        reconnect_at=Time.get_ticks_msec()+500
    return false

func combat(p,g):
    if not g.top:
        if not joined:
            view.command(KEY_ENTER)
            joined=true
        return false
    var f=g.active[0]
    if not interrupted and view.seat==0 and f.state=="open" and f.stun>1.5:
        interrupted=true
        view._notification(NOTIFICATION_APPLICATION_PAUSED)
        reconnect_at=Time.get_ticks_msec()+600
        return false
    var goal=p.crystal_point(g) if p.essence(g) else g.cave.gate
    var delta=(f.pos if f.hp>0 else goal)-g.pos
    view.pad.stick=Vector2.ZERO
    view.pad.held.clear()
    if f.hp<=0:
        if delta.length()>15: view.pad.stick=delta.normalized()
        elif p.essence(g): view.command(KEY_ENTER)
        elif g.hp>0 and p.ready[seat]<0 and p.tick%12<3:
            # A surviving teammate must explicitly offer to carry the fallen.
            view.command(KEY_C if p.seats(true).size()<p.seats().size() else KEY_ENTER)
        return false
    if f.has("heart"):
        var controls=preload("res://tests/nightheart_pilot.gd").controls(g,f)
        view.pad.stick=controls.move if g.awake else Vector2.LEFT
        if controls.attack: view.pad.held[JOY_BUTTON_X]=true
        for key in controls.actions: view.command(key)
        return false
    var near=delta.length()<28
    if not near or delta.dot(g.face)<0: view.pad.stick=delta.normalized()
    if near and (f.stun>.15 or (f.state=="windup" and f.pattern=="Fault")):
        view.pad.held[JOY_BUTTON_X]=true
    if f.state=="windup" and f.wind-f.clock<.18 and g.ability_cd<=0:
        if f.pattern=="Pulse": view.command(KEY_SHIFT)
        elif f.pattern!="Fault": view.command(KEY_L)
    return false
