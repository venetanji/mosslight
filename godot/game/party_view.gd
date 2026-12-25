extends "res://game/mosslight.gd"

var party
var seat=0
var partner_pos=Vector2.ZERO
var partner_swing=-1.0
var previous_team=[]

func remember_tick():
    super.remember_tick()
    if game.world.symbiosis:
        previous_team=party.actors.map(func(a): return a.pos)
        return
    var partner=party.actors[1-seat]
    partner_pos=partner.pos
    partner_swing=partner.strike

func render_fraction():
    return Engine.get_physics_interpolation_fraction()

func _process(_dt):
    if party and not party.paused and not party.ended: queue_redraw()

const COLORS=["76ebd7","ffc073","ef9fe6","a5c6ff"]

func _ready():
    direct=true
    intro_file=""
    super._ready()
    set_process_input(false)
    set_physics_process(false)
    Input.joy_connection_changed.disconnect(controller_changed)
    pad.select(-1)
    score.muted=true

func track_foes(dt):
    if sampled:
        for f in game.active: motion.track(f,game.elapsed,dt,game.top)

func refresh(dt):
    opening=maxf(0,opening-dt)
    track_foes(dt)
    cam=cam.lerp(target_camera(),minf(1,dt*10))
    queue_redraw()

func _draw():
    if not party: return
    if game.mode=="down": world()
    else: super._draw()
    if game.world.symbiosis:
        expedition_hud()
        return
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
                var pos_on_screen=display_position(foe)-origin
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

func expedition_hud():
    var g=game
    var live=party.seats(true)
    var x=VIEW.x/2-party.actors.size()*62
    for i in party.actors.size():
        var a=party.actors[i]
        var tint=COLORS[i]
        var state="Away" if not party.present[i] else "Down" if not a.hp else "Ready" if party.ready[i]>=0 else str(a.hp)+" HP"
        box(x,2,122,16,"0b1324e8")
        var body=a.form_name()
        if party.previews[i] and not party.bonds[i] and party.at_crystal(a):
            body="?"+a.FORMS[party.previews[i]]
        label_at(x+4,6,"P%d %s %s"%[i+1,body,state],tint)
        x+=124
        if not party.present[i] or i==seat or g.mode not in ["play","down"]: continue
        var at=a.pos
        if i<previous_team.size() and previous_team[i].distance_to(at)<64:
            at=previous_team[i].lerp(at,blend)
        var p=(at-origin).round()
        var marker=p.clamp(Vector2(18,65),VIEW-Vector2(18,42))
        if marker==p:
            var anim="strike" if a.strike>=0 else "run" if a.moving else "idle"
            var frame=a.strike if a.strike>=0 else a.phase if a.moving else idle_frame(a.body())
            sprite(a.body(),3,a.face,p-Vector2(0,a.hop*36),anim,frame,Vector2(1,.48) if not a.hp else 1.0,Color(tint,.86))
        else:
            var d=(p-marker).normalized()
            draw_line(marker,marker+d*10,Color(tint),2)
            for sign_y in [-1,1]: draw_line(marker+d*10,marker+d*5+d.orthogonal()*4*sign_y,Color(tint),2)
        label_at(marker.x+(i-seat)*9,marker.y-32,"P%d"%(i+1),tint,1,true)
    for f in g.active:
        if f.hp>0 and f.state=="windup" and f.has("seat"):
            var q=display_position(f)-origin
            label_at(q.x,q.y-48,"P%d"%(f.seat+1),COLORS[f.seat],1,true)
    var text=""
    var info=""
    if party.ended: text="Expedition won" if party.outcome=="victory" else "Expedition ended"
    elif party.paused: text="Paused / P to resume"
    elif not g.hp: text="Down / Ask for rescue"
    elif party.proposal:
        var t=party.proposal
        var missing=[]
        for i in live:
            if party.ready[i]<0: missing.append("P%d"%(i+1))
        text="%s %d / %d of %d / Waiting %s"%[t.kind,t.site,live.size()-missing.size(),live.size(),",".join(missing)]
        if t.cost: text+=" / 1 key"
        if t.carry: info="Carry "+",".join(t.carry.map(func(i):return "P%d"%(i+1)))
    elif party.nearby(seat)>=0: text="Hold Use / Rescue %d%%   C / Carry at exit"%int(100*party.rescue[seat]/120)
    elif party.at_press(g): text="Brace as Horn or hold Use as Slime / %d%%"%int(100*party.ratchet[seat]/90)
    elif party.at_crystal(g) and not party.bonds[seat]:
        var body=party.previews[seat]
        text="1-6 Preview / B Bond / 0 Cancel / Use Shift"
        if body:
            info=g.FORMS[body]+" / "+g.TRAITS[body]
            if body in party.bonds: info+=" / Reserved"
    elif party.seats().size()!=live.size() and party.destination(g)>=0: text="C / Propose carrying fallen players"
    elif party.votes.has(true): text="P / Vote to pause"
    elif g.room_clear() and g.checkpoint==0 and party.PRESS not in party.gates:
        text="Crystal / Bond here     Main exit / Horn brace or Slime hold"
    elif g.room_clear() and g.checkpoint==g.cave.west.fork and not g.groves.inside:
        var w=g.cave.west
        if party.WEST not in party.gates:
            text=["","Wing / Double jump then Use","Horn / Brace at arch","Spore / Fire at arch"][w.seal]+" or take either bank"
        if party.BLOOM not in party.gates:
            info="Bonus / "+("Spore fire at shrine 2" if party.POD in party.gates else "Wing air jump near shrine 1")
    if g.checkpoint==g.cave.west.fork and g.room_clear() and not g.groves.inside:
        for i in mini(2,g.cave.shrines[g.checkpoint].size()):
            var at=g.cave.shrines[g.checkpoint][i]-origin
            label_at(at.x,at.y-44,"Shrine %d"%(i+1),"b8ffdc",1,true)
    if text or info:
        box(VIEW.x/2-195,VIEW.y-60,390,30,"0b1324eb")
        label_at(VIEW.x/2,VIEW.y-55,text,GOLD,1,true)
        label_at(VIEW.x/2,VIEW.y-42,info,"99e7df",1,true)
