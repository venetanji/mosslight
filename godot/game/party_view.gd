extends "res://game/mosslight.gd"

var party
var seat=0
var previous_team=[]
var previous_strikes=[]

func remember_tick():
    super.remember_tick()
    previous_team=party.actors.map(func(a): return a.pos)
    previous_strikes=party.actors.map(func(a): return a.strike)

func teammate_position(i):
    var at=party.actors[i].pos
    if party.actors[i].hp>0 and i<previous_team.size() and previous_team[i].distance_to(at)<64:
        at=previous_team[i].lerp(at,blend)
    return (at-origin).round()

func draw_teammate(i,p,tint):
    var a=party.actors[i]
    var attacking=a.strike>=0
    var action="strike" if attacking else "run" if a.moving and a.ground else "idle"
    var frame=idle_frame(a.body())
    var facing=a.face
    if attacking:
        frame=a.strike
        if i<previous_strikes.size() and previous_strikes[i]>=0 and previous_strikes[i]<=frame:
            frame=lerpf(previous_strikes[i],frame,blend)
        if a.top or a.aim.y==0: facing=a.aim
    elif action=="run":
        frame=maxf(0,a.phase-12*(game.elapsed-visual_time))
    if a.hop>0: p.y-=roundf(3+20*sin(PI*a.hop/Run.HOP_TIME))
    hero_trails(p,a)
    if a.dive>0:
        action="strike" if a.body()==Run.MOONVEIL else "dive"
        facing=a.dive_dir
        frame=clampf(6*(1-a.dive/.29),0,5.999)
    elif a.guard>0 and a.form in [0,2]:
        action="windup" if a.body()==Run.REEFCLAW else "guard"
        frame=clampf(6*(1-a.guard/(.46 if a.form else .18)),0,5.999)
    sprite(a.body(),3,facing,p,action,frame,1.0,tint)
    if attacking: draw_weapon_swing(a,p,frame)

# Draw fallen bodies in the party overlay on both screens, including when
# a rescuer stands on the same tile. Only the beacon clamps to the viewport.
func hero():
    if game.mode!="down": super.hero()

func rescue_ticks(i):
    var helper=party.helping.find(i) if game.world.symbiosis else 1-i
    return party.rescue[helper] if helper>=0 else 0

func fallen(i,p):
    var a=party.actors[i]
    var tint=COLORS[i]
    var beat=.5+.5*sin(visual_time*5)
    var calling=party.calling(i)
    var ticks=rescue_ticks(i)
    var color=AQUA if ticks else "ff896e"
    shadow(p,15)
    sprite(a.body(),3,a.face,p,"idle",0,Vector2(1.15,.42+.04*beat),Color("c3c9db"))
    var at=(p-Vector2(0,36)).clamp(Vector2(34,32),VIEW-Vector2(34,18))
    if not Rect2(Vector2.ZERO,VIEW).has_point(p):
        var d=(p-at).normalized()
        var edge=Vector2(28*signf(d.x),0) if absf(d.x)>absf(d.y) else Vector2(0,16*signf(d.y))
        var tip=at+edge
        for side in [-1,1]:
            draw_line(tip,tip-d*6+d.orthogonal()*5*side,Color(color),2)
    var x=at.x
    var y=at.y-roundi(beat*2)
    glow(Vector2(x,y),18+beat*(20 if calling else 7),Color(color,.6))
    box(x-17,y-7,34,14,"080e21ef")
    box(x-11,y-4,3,9,color)
    box(x-14,y-1,9,3,color)
    label_at(x+2,y-3,"P%d"%(i+1),tint)
    if ticks:
        box(x-17,y+7,34,4,INK)
        box(x-16,y+8,32.0*ticks/party.REVIVE,2,AQUA)
    elif calling and at.y<VIEW.y-20:
        label_at(x,y+9,"Help!",GOLD,1,true)

func party_member(i):
    var p=teammate_position(i)
    if i!=seat:
        fx.release(self,party.actors[i],origin)
        party.actors[i].market.draw_spells(self)
    if party.actors[i].mode=="down":
        fallen(i,p)
        return
    if i==seat: return
    var tint=COLORS[i]
    var marker=p.clamp(Vector2(18,65),VIEW-Vector2(18,42))
    draw_teammate(i,p,Color(tint,.88))
    if not Rect2(Vector2.ZERO,VIEW).has_point(p):
        var d=(p-marker).normalized()
        draw_line(marker,marker+d*10,Color(tint),2)
        for side in [-1,1]:
            draw_line(marker+d*10,marker+d*5+d.orthogonal()*4*side,Color(tint),2)
    var height=42 if party.actors[i].body() in Run.NATIVE_FORMS else 32
    label_at(marker.x,marker.y-height,"P%d"%(i+1),tint,1,true)

func down_hint():
    var ticks=rescue_ticks(seat)
    if ticks: return "Being revived   %d%%"%int(100*ticks/party.REVIVE)
    return "Help signal sent" if party.calling(seat) else "Down   {door} Call for help"

func render_fraction():
    return Engine.get_physics_interpolation_fraction()

func _process(_dt):
    if party and game.mode=="talk":
        super._process(_dt)
        if fx.reduced: queue_redraw()
        return
    reading_time=0
    if party and game.mode=="won":
        # One music player per device. Split screen shares the first view.
        if ending.time==0 and DisplayServer.get_name()!="headless" and (seat==0 or has_method("return_lan")):
            score.muted=false
            title.settings.read(self)
        super._process(_dt)
        return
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

func bind_game(next):
    score.muted=DisplayServer.get_name()=="headless" or (seat!=0 and not has_method("return_lan"))
    super.bind_game(next)
    if not score.muted: title.settings.read(self)

func track_foes(dt):
    if sampled:
        for f in game.active: motion.track(f,game.elapsed,dt,game.top)

func refresh(dt):
    if not score.muted:
        if party.paused or party.ended: score.pause_world(true)
        else: score.update(game,dt)
    opening=maxf(0,opening-dt)
    track_foes(dt)
    cam=cam.lerp(target_camera(),minf(1,dt*10))
    queue_redraw()

func _draw():
    if not party: return
    if game.mode=="won":
        fx.light.hide()
        fx.backdrop.hide()
        ending.draw(self,party)
        return
    if party.paused and game.mode in ["play","down"]:
        world()
        Loadout.party_pause(self)
        return
    if game.mode=="down": world()
    else: super._draw()
    if game.mode in ["talk","forge","shop"]:
        if party.paused: label_at(VIEW.x/2,14,"Paused / {pause} Resume",GOLD,1,true)
        elif game.mode=="forge" and game.groves:
            label_at(VIEW.x/2,336,Run.Lanterns.objective(game),GOLD,1,true)
        return
    if game.world.symbiosis:
        expedition_hud()
        return
    var other=party.actors[1-seat]
    var tint=COLORS[1-seat]
    if game.mode in ["play","down"]:
        party_member(1-seat)
        if game.mode=="down": party_member(seat)
        for foe in game.active:
            if foe.hp>0 and foe.state=="windup" and foe.has("seat"):
                var pos_on_screen=display_position(foe)-origin
                target_marker(foe,pos_on_screen)
    var center_x=VIEW.x/2
    box(center_x-98,3,196,16,"0b1324e0")
    label_at(center_x-89,7,"P%d  %d HP"%[seat+1,game.hp],COLORS[seat])
    label_at(center_x+11,7,"P%d  %d HP"%[2-seat,other.hp],tint)
    var status=""
    if party.ended: status="Victory" if game.mode=="won" else "Party down / R Retry"
    elif party.paused: status="Paused / Either player resumes"
    elif game.mode=="down": status=down_hint()
    elif other.mode=="down":
        status="Hold {door} nearby to revive   %d%%"%int(100*party.rescue[seat]/party.REVIVE)
    elif party.votes.has(true): status="Both players must confirm pause"
    elif party.ready[seat]>=0: status="Ready / Waiting for partner"
    elif party.ready[1-seat]>=0: status="Join partner and press Use"
    if status:
        box(center_x-138,VIEW.y-47,276,19,"0b1324ef")
        label_at(center_x,VIEW.y-42,status,GOLD,1,true)

func target_marker(f,q):
    if f.has("heart"): q.y-=51
    if game.world.kin and Run.Kinship.ordinary(f): q.x+=-14 if q.x>VIEW.x-25 else 14
    if f.has("rival"): q+=Vector2(-44 if q.x>VIEW.x-55 else 39,-6)
    label_at(q.x,q.y-48,"P%d"%(f.seat+1),COLORS[f.seat],1,true)

func gate_ready():
    return party.gate_ready(game) if game.world.symbiosis else super.gate_ready()

func interaction():
    if game.world.symbiosis and party.at_essence(game) and party.nearby(seat)<0:
        return ["door",party.crystal_point(game)-Vector2(0,76)," Bind"]
    return super.interaction()

func doors():
    super.doors()
    if not game.world.symbiosis or not party.guardian_room(game): return
    var foot=(party.crystal_point(game)-origin).round()
    var gate=(game.cave.gate-origin).round()
    if not party.essence(game):
        if not gate_ready():
            var claim=party.rewards[game.depth]
            label_at(gate.x,gate.y-73,Run.FORMS[claim[1]],GOLD,1,true)
        return
    # A split amber crown and a suspended core distinguish a single-use
    # essence from the small violet perspective shrines.
    var q=foot-Vector2(0,38+roundf(2*sin(visual_time*3)))
    shadow(foot,23)
    glow(q,61,"ffa52b97")
    for i in 12:
        var angle=TAU*i/12.0+visual_time*.7
        var a=foot+Vector2(22*cos(angle),5*sin(angle)-4).round()
        box(a.x-1,a.y,3,1,GOLD)
    for i in 14:
        var y=foot.y-5-i
        var w=17-i
        box(foot.x-w,y,2*w+1,1,"482542")
        box(foot.x-w,y,w,1,"af532d")
        box(foot.x-w,y,2,1,GOLD)
        box(foot.x+w-1,y,2,1,"f68a31")
    for side in [-1,1]:
        for i in 22:
            var x=q.x+side*(13+floori(i*.25))
            var w=mini(i,21-i)/3
            box(x-w,q.y+13-i,2*w+1,1,GOLD if i>9 else "ee732e")
    for i in range(-18,19):
        var w=mini(11,roundi((18-abs(i))*.8))
        box(q.x-w-1,q.y+i,2*w+3,1,"632441")
        box(q.x-w,q.y+i,w+1,1,"ffda58")
        box(q.x+1,q.y+i,w,1,"ef702b")
        box(q.x-w,q.y+i,1,1,IVORY)
        if abs(i)<10:
            var core=roundi((10-abs(i))*.55)
            box(q.x-core,q.y+i,core*2+1,1,"fffde0")
    for i in 9:
        var p=foot-Vector2(roundf(sin(i*43+visual_time)*23),fposmod(visual_time*16+i*11,60))
        box(p.x,p.y,1,2,GOLD)
    if not party.at_essence(game):
        label_at(q.x,q.y-32,"BIND",GOLD,1,true)
        for i in 4: box(q.x-4+i,q.y-22+i,9-2*i,1,GOLD)

func expedition_hud():
    var g=game
    var live=party.seats(true)
    var x=maxf(16+10*g.max_hp,VIEW.x/2-party.actors.size()*62)
    for i in party.actors.size():
        var a=party.actors[i]
        var tint=COLORS[i]
        var state="Away" if not party.present[i] else "Down" if not a.hp else "Ready" if party.ready[i]>=0 else str(a.hp)+" HP"
        box(x,2,122,16,"0b1324e8")
        var body=a.form_name()
        if party.previews[i] and party.can_preview(i):
            body="?"+a.FORMS[party.previews[i]]
        label_at(x+4,6,"P%d %s %s"%[i+1,body,state],tint)
        x+=124
    if g.mode in ["play","down"]:
        for i in live: party_member(i)
        for i in party.seats():
            if i not in live: party_member(i)
    for f in g.active:
        if f.hp>0 and f.state=="windup" and f.has("seat"):
            var q=display_position(f)-origin
            target_marker(f,q)
    var text=""
    var info=""
    var preview=0
    if party.ended: text="Expedition won" if party.outcome=="victory" else "Expedition ended"
    elif party.paused: text="Paused / {pause} Resume"
    elif not g.hp:
        text=down_hint()
        info="A teammate can hold Use beside you for 2 seconds"
        if party.difficulty=="easy": info="A teammate can revive you or clear the room"
    elif party.nearby(seat)>=0:
        text="Hold {door} to revive P%d   %d%%"%[party.nearby(seat)+1,int(100*party.rescue[seat]/party.REVIVE)]
        info="Stay close for 2 seconds"
    elif party.proposal:
        var t=party.proposal
        var missing=[]
        for i in live:
            if party.ready[i]<0: missing.append("P%d"%(i+1))
        var place="%s %d"%[t.kind,t.site]
        if t.kind=="descend": place="Floor %d / %d"%[g.depth+1,Run.LAST_FLOOR]
        if t.kind=="finish": place="Dawn"
        text="%s / %d of %d / Waiting %s"%[place,live.size()-missing.size(),live.size(),",".join(missing)]
        if t.cost: text+=" / 1 key"
        if t.carry: info="Carry "+",".join(t.carry.map(func(i):return "P%d"%(i+1)))
    elif party.at_press(g): text="Brace as Horn or hold Use as Slime / %d%%"%int(100*party.ratchet[seat]/90)
    elif party.seats().size()!=live.size() and party.destination(g)>=0 and party.destination(g)<party.CRYSTAL:
        text="C / Carry the fallen" if pad.layout()=="keyboard" else "D-pad up / Carry the fallen"
    elif party.guardian_room(g):
        var prize=party.essence(g)
        if prize:
            preview=prize
            text="Gate locked / "+Run.FORMS[prize]
            info="{door} Bind at the gold crystal" if party.at_essence(g) else "One player must bind at the gold crystal"
        elif not gate_ready():
            var claim=party.rewards[g.depth]
            preview=claim[1]
            var owner=party.actors[claim[0]]
            text="P%d / %s"%[claim[0]+1,Run.FORMS[preview]]
            if owner.hp<=0: info="Revive P%d to open the gate"%(claim[0]+1)
            elif owner.body()!=preview: info="{form} Change back to open the gate" if seat==claim[0] else "Waiting for P%d to change back"%(claim[0]+1)
            else: info="Take this shape to the right gate" if seat==claim[0] else "Follow P%d to the right gate"%(claim[0]+1)
        else:
            text="Gate open / Floor %d of %d"%[g.depth+1,Run.LAST_FLOOR] if g.depth<Run.LAST_FLOOR else "Gate open / Dawn"
            info="{door} Gather at the right gate"
    elif party.can_preview(seat):
        var body=party.previews[seat]
        text="1-9 Preview / B Bond / 0 Cancel / {door} Shift"
        if pad.layout()!="keyboard":
            text="{form} Browse / {door} Shift"
            if body: text="{weapon} {form} Browse / {confirm} Bond / {back} Cancel"
        if body:
            var hint="{skill} " if body==Run.STORM_GULL else "{attack} " if body==Run.SPORE_TOAD else ""
            info=g.FORMS[body]+" / "+hint+g.TRAITS[body]
            if g.world.kin:
                info="%s / %s / %d HP / %d%% speed"%[g.FORMS[body],g.PARTS[(body-1)%3+1],g.max_hp+g.Kinship.HEARTS[body],g.Kinship.PACE[body]]
                info+=" / LV3 "+g.SPECIAL_NAMES[body]
            elif g.skills.training: info=g.FORMS[body]+" / LV3 "+hint+g.TRAITS[body]
            preview=body
            if body in party.owners(): info+=" / Reserved"
    elif party.seats().size()!=live.size() and party.destination(g)>=0: text="C / Carry the fallen" if pad.layout()=="keyboard" else "D-pad up / Carry the fallen"
    elif party.votes.has(true): text="{pause} Vote to pause"
    elif g.depth==1 and g.room_clear() and g.checkpoint==0 and party.PRESS not in party.gates:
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
    var down=party.seats().filter(func(i): return not party.actors[i].hp)
    if g.hp and not party.ended and not party.paused and party.nearby(seat)<0:
        for i in down:
            if party.calling(i):
                info="P%d needs help   Hold {door} beside them to revive"%(i+1)
                break
    if text or info:
        var y=VIEW.y-60
        for i in down:
            var p=teammate_position(i)
            if absf(p.x-VIEW.x/2)<220 and p.y>=y-8:
                y=42
                break
        if preview:
            var at=Vector2(VIEW.x/2-207,y+29)
            box(at.x-25,y-10,50,44,"0b1324eb")
            glow(at-Vector2(0,14),33,"91ffc75c")
            shadow(at,16)
            sprite(preview,3,Vector2.RIGHT,at,"idle",idle_frame(preview),1,Color.WHITE)
        box(VIEW.x/2-(182 if preview else 195),y,377 if preview else 390,30,"0b1324eb")
        label_at(VIEW.x/2,y+5,text,GOLD,1,true)
        label_at(VIEW.x/2,y+18,info,"99e7df",1,true)
