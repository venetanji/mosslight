extends SceneTree

var view
var cold=false
var interrupted=false
var reconnect_at=0
var confirmed=false
var joined=false
var seat=-1
var done=0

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

func _physics_process(_dt):
    if done: return Time.get_ticks_msec()-done>400
    if reconnect_at and Time.get_ticks_msec()>=reconnect_at:
        reconnect_at=0
        view.retry.pressed.emit()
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
    if "--arena" in OS.get_cmdline_user_args(): return combat(p,g)
    if p.bonds[seat]==0:
        if not p.previews[seat]: view.command(KEY_1+seat)
        else: view.command(KEY_B)
        return false
    if 0 in p.bonds: return false
    if not cold and p.transitions==0 or cold and p.transitions==1:
        if g.shift_cd<=0 and p.ready[seat]<0 and p.tick%12<3: view.command(KEY_ENTER)
        return false
    if cold or p.tick>=156:
        assert(p.bonds==[1,2,3,4] and g.top!=cold)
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
    var delta=(f.pos if f.hp>0 else g.cave.gate)-g.pos
    view.pad.stick=Vector2.ZERO
    view.pad.held.clear()
    if f.hp<=0:
        if delta.length()>15: view.pad.stick=delta.normalized()
        elif p.ready[seat]<0 and p.tick%12<3: view.command(KEY_ENTER)
        return false
    var near=delta.length()<28
    if not near or delta.dot(g.face)<0: view.pad.stick=delta.normalized()
    if near and (f.stun>.15 or (f.state=="windup" and f.pattern=="Fault")):
        view.pad.held[JOY_BUTTON_X]=true
    if f.state=="windup" and f.wind-f.clock<.18 and g.ability_cd<=0:
        if f.pattern=="Pulse": view.command(KEY_SHIFT)
        elif f.pattern!="Fault": view.command(KEY_L)
    return false
