extends SceneTree

var view
var joined=false
var reconnect_at=0
var interrupted=false

func _initialize(): call_deferred("begin")

func begin():
    view=load("res://net/join.tscn").instantiate()
    root.add_child(view)
    view.endpoint.text="wss://127.0.0.1:"+OS.get_environment("MOSS_PORT")
    view.code.text=OS.get_environment("MOSS_CODE")
    view.connect_party()

func _physics_process(_dt):
    if reconnect_at>0 and Time.get_ticks_msec()>=reconnect_at:
        reconnect_at=0
        assert(view.retry.visible)
        view.retry.pressed.emit()
    if not view or not view.party: return false
    var g=view.game
    if g.depth==2:
        assert(g.top and g.forms.size()==2 and g.level==1 and g.skills.training[0]==3)
        print("PASS independent seat ",view.seat," tick ",view.party.tick," corrections ",view.client.corrections.size())
        view.client.socket.close()
        return true
    if not view.client.running: return false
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
        else: view.command(KEY_ENTER)
        return false
    var near=delta.length()<28
    if not near or delta.dot(g.face)<0: view.pad.stick=delta.normalized()
    if near and (f.stun>.15 or (f.state=="windup" and f.pattern=="Fault")):
        view.pad.held[JOY_BUTTON_X]=true
    if f.state=="windup" and f.wind-f.clock<.18 and g.ability_cd<=0:
        if f.pattern=="Pulse": view.command(KEY_SHIFT)
        elif f.pattern!="Fault": view.command(KEY_L)
    return false
