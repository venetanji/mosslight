extends "res://game/mosslight.gd"

var party
var seat=0
var partner_pos=Vector2.ZERO
var partner_swing=-1.0

func remember_tick():
    super.remember_tick()
    var partner=party.actors[1-seat]
    partner_pos=partner.pos
    partner_swing=partner.strike

func render_fraction():
    return Engine.get_physics_interpolation_fraction()

func _process(_dt):
    if party and not party.paused and not party.ended: queue_redraw()

const COLORS=["76ebd7","ffc073"]

func _ready():
    direct=true
    intro_file=""
    super._ready()
    set_process_input(false)
    set_physics_process(false)
    Input.joy_connection_changed.disconnect(controller_changed)
    pad.select(-1)
    score.muted=true

func refresh(dt):
    opening=maxf(0,opening-dt)
    if sampled:
        for f in game.active: motion.track(f,game.elapsed,dt,game.top)
    cam=cam.lerp(target_camera(),minf(1,dt*10))
    queue_redraw()

func _draw():
    if not party: return
    if game.mode=="down": world()
    else: super._draw()
    var other=party.actors[1-seat]
    var tint=COLORS[1-seat]
    var p=(partner_pos.lerp(other.pos,blend)-origin).round()
    var marker=p.clamp(Vector2(18,64),VIEW-Vector2(18,28))
    if game.mode in ["play","down"]:
        if p==marker:
            var scale_px=Vector2(1,.48) if other.mode=="down" else 1.0
            var action="run" if other.moving and other.ground else "idle"
            if other.strike>=0: action="strike"
            var frame=other.strike if action=="strike" else other.phase if action=="run" else idle_frame(other.body())
            if action=="run": frame=maxf(0,frame-12*(game.elapsed-visual_time))
            if action=="strike" and partner_swing>=0 and partner_swing<=frame:
                frame=lerpf(partner_swing,frame,blend)
            sprite(other.body(),3,other.face,p-Vector2(0,other.hop*36),action,frame,scale_px,Color(tint,.88))
        else:
            var dir=(p-marker).normalized()
            draw_line(marker,marker+dir*9,Color(tint),2)
            for sign_y in [-1,1]:
                draw_line(marker+dir*9,marker+dir*4+dir.orthogonal()*4*sign_y,Color(tint),2)
        label_at(marker.x,marker.y-32,"P%d"%(2-seat),tint,1,true)
        for foe in game.active:
            if foe.hp>0 and foe.state=="windup" and foe.has("seat"):
                var pos_on_screen=foe.pos-origin
                label_at(pos_on_screen.x,pos_on_screen.y-48,"P%d"%(foe.seat+1),COLORS[foe.seat],1,true)
    var center_x=VIEW.x/2
    box(center_x-98,3,196,16,"0b1324e0")
    label_at(center_x-89,7,"P%d  %d HP"%[seat+1,game.hp],COLORS[seat])
    label_at(center_x+11,7,"P%d  %d HP"%[2-seat,other.hp],tint)
    var status=""
    if party.ended: status="Victory" if game.mode=="won" else "Party down / R Retry"
    elif party.paused: status="Paused / Either player resumes"
    elif game.mode=="down": status="Down / Wait for rescue"
    elif other.mode=="down":
        status="Hold Use nearby / %d%%"%int(100*party.rescue[seat]/party.REVIVE)
    elif party.votes.has(true): status="Both players must confirm pause"
    elif party.ready[seat]>=0: status="Ready / Waiting for partner"
    elif party.ready[1-seat]>=0: status="Join partner and press Use"
    if status:
        box(center_x-138,VIEW.y-47,276,19,"0b1324ef")
        label_at(center_x,VIEW.y-42,status,GOLD,1,true)
