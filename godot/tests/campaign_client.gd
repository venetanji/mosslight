extends SceneTree

const Join=preload("res://net/join.tscn")
var view
var stream
var sent=0
var previous=-1
var interrupted=false
var resume_at=0
var saw_site=false
var saw_other_view=false

func _initialize(): call_deferred("begin")

func begin():
    view=Join.instantiate()
    root.add_child(view)
    view.set_physics_process(false)
    view.endpoint.text="wss://127.0.0.1:"+OS.get_environment("MOSS_PORT")
    view.code.text=OS.get_environment("MOSS_CODE")
    view.connect_party()

func _physics_process(_dt):
    if not view: return false
    if resume_at:
        if Time.get_ticks_msec()<resume_at: return false
        resume_at=0
        view.retry.pressed.emit()
        previous=-1
    for n in 12:
        var c=view.client
        if not c: return true
        c.poll()
        if c.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
            print("FAIL disconnected ",c.status," tick ",sent)
            return true
        if not c.party: return false
        if c.updated:
            c.updated=false
            view.seat=c.seat
            view.credential=c.token
            view.return_to=view.endpoint.text
            if view.party!=c.party:
                view.party=c.party
                view.bind_game(c.party.actors[c.seat])
            else: view.arrive()
        var g=view.game
        if not c.running and not (g.depth==2 and "--first" in OS.get_cmdline_user_args()): return false
        assert(c.party.recipe=="groves-1" and g.groves==c.party.actors[1-c.seat].groves)
        if not stream:
            stream=FileAccess.get_file_as_string("user://seat%d.txt"%c.seat).split("\n",false)
        if c.epoch!=previous:
            previous=c.epoch
            sent=c.last_state
            if g.groves.inside and g.groves.step_at(g.checkpoint)==4:
                if saw_site and g.top: saw_other_view=true
                print("Claimed ",g.groves.sites[g.checkpoint].id," top ",g.top," tick ",sent)
                saw_site=true
        if not interrupted and c.seat==0 and g.checkpoint==g.Cavern.BOSS and g.active[0].state=="windup":
            interrupted=true
            view._notification(NOTIFICATION_APPLICATION_PAUSED)
            view._physics_process(1.0/60)
            resume_at=Time.get_ticks_msec()+400
            return false
        if c.party.ended or (g.depth==2 and "--first" in OS.get_cmdline_user_args()):
            assert(saw_site and saw_other_view)
            assert(g.depth==2 or (g.depth==5 and g.mode=="won"))
            print("PASS campaign seat ",c.seat," floor ",g.depth," tick ",c.last_state,
                " crossings ",c.party.transitions," form ",g.form," parts ",g.bag)
            c.socket.close()
            return true
        var target=mini(c.last_state+9,stream.size())
        if sent>=target: return false
        while sent<target:
            if not c.send("i %d %d %s"%[c.epoch,sent+1,stream[sent]]): return true
            sent+=1
    return false
