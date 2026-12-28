extends "res://game/party_view.gd"

const Client=preload("res://net/client.gd")
var client
var check_link=false
var edges=[]
var return_to=""
var credential=""
var retry=Button.new()
var wait_release=false
var lobby=VBoxContainer.new()
var endpoint=LineEdit.new()
var code=LineEdit.new()
var message=Label.new()
var symbiosis="--symbiosis" in OS.get_cmdline_user_args()
var recovery_code=LineEdit.new()
var extra={}
var browser_pause
var launcher_target={}
var paired=false
var saved_seat=false
var local_host
var approval=0
var approve_after=0
var leave_prompt=false
var samples=preload("res://net/replica_motion.gd").new()

var correction=Vector2.ZERO
var previous_correction=Vector2.ZERO

func camera_focus():
    return game.pos+correction

# Only smooth the difference introduced by server reconciliation. The input
# for this tick moves the hero immediately, including at jump takeoff.
func reconcile(before):
    previous_correction=correction
    var delta=before-game.pos
    if client.updated or not client.running or party.paused or game.mode!="play" or game.hurt>0 or game.recovery_time>0 or delta.length()>28:
        correction=Vector2.ZERO
        previous_correction=Vector2.ZERO
        return
    correction=(correction+delta).limit_length(18)*.72
    if not game.top and game.ground: correction.y=0
    if correction.length_squared()<.01: correction=Vector2.ZERO

func track_foes(_dt):
    samples.update(game,client.last_state,client.epoch,client.updated)

func sample_frame(alpha):
    super.sample_frame(alpha)
    visual_time=samples.time_at(blend)
    visual_pos+=previous_correction.lerp(correction,blend)

func display_position(item):
    if item.has("net_from"): return samples.position_at(item,blend)
    return super.display_position(item)

func _ready():
    if get_tree().has_meta("lan_target"):
        launcher_target=get_tree().get_meta("lan_target")
        get_tree().remove_meta("lan_target")
        local_host=launcher_target.get("host")
        symbiosis=true
        paired=launcher_target.has("invite")
        saved_seat=paired and launcher_target.has("session") and launcher_target.invite.length()==48
    super._ready()
    lobby.position=Vector2(VIEW.x/2-153,64)
    lobby.custom_minimum_size.x=306
    message.text="Mosslight   /   Private co-op"
    endpoint.placeholder_text="wss://host:8443"
    if not OS.has_feature("web") and OS.has_environment("MOSS_CA"):
        endpoint.text="wss://127.0.0.1:8443"
    code.placeholder_text="Invite code"
    if symbiosis:
        message.text="Symbiosis / Private expedition"
        code.placeholder_text="Invite or private recovery code"
        recovery_code.editable=false
        recovery_code.position=Vector2(VIEW.x/2-230,182)
        recovery_code.size.x=460
    recovery_code.hide()
    add_child(recovery_code)
    code.secret=true
    var join=Button.new()
    join.text="Join party"
    join.pressed.connect(connect_party)
    retry.text="Reconnect"
    retry.visible=false
    retry.pressed.connect(func(): connect_party(true))
    for item in [message,endpoint,code,join,retry]: lobby.add_child(item)
    add_child(lobby)
    var ids=Input.get_connected_joypads()
    if ids: pad.select(ids[0])
    Input.joy_connection_changed.connect(controller_changed)
    set_physics_process(true)
    if launcher_target:
        set_process_input(true)
        endpoint.text=launcher_target.url
        message.text="Manual connection"
        lobby.position.y=72
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        var back=Button.new()
        back.text="Back to LAN"
        back.pressed.connect(return_lan)
        lobby.add_child(back)
        code.text_submitted.connect(func(_text): connect_party())
        if launcher_target.has("invite"):
            code.text=launcher_target.invite
            launcher_target.erase("invite")
            connect_party()
        elif endpoint.text: code.grab_focus()
        else: endpoint.grab_focus()
    elif "--local-invite" in OS.get_cmdline_user_args() and OS.has_environment("MOSS_LOCAL_INVITE"):
        endpoint.text="wss://127.0.0.1:8443"
        check_link=OS.get_environment("MOSS_LOCAL_CHECK")=="1" and DisplayServer.get_name()=="headless"
        var address=OS.get_environment("MOSS_CHECK_ADDRESS")
        if check_link and preload("res://net/lan.gd").valid_address(address): endpoint.text="wss://"+address
        code.text=OS.get_environment("MOSS_LOCAL_INVITE")
        OS.unset_environment("MOSS_LOCAL_INVITE")
        connect_party()
    if OS.has_feature("web"):
        # The web shell may only report a blur as a touch pause vote.
        # Suspend the socket even when Godot receives no app notification.
        browser_pause=JavaScriptBridge.create_callback(browser_interrupted)
        art_browser.addEventListener("blur",browser_pause)
        art_browser.document.addEventListener("visibilitychange",browser_pause)
        art_browser.document.addEventListener("freeze",browser_pause)

func return_lan(feedback=""):
    if not launcher_target: return
    if client: client.stop("Cancelled")
    client=null
    get_tree().set_meta("lan_return",feedback)
    get_tree().change_scene_to_file("res://native/launcher.tscn")

func _input(event):
    var accept=event.is_action_pressed("ui_accept")
    var cancel=event.is_action_pressed("ui_cancel")
    if paired and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_X:
        cancel=true
    if approval and local_host:
        if (accept or cancel) and Time.get_ticks_msec()>=approve_after:
            local_host.answer(approval,accept)
            approval=0
            get_viewport().set_input_as_handled()
        return
    if symbiosis and party and party.ended and party.outcome=="defeat":
        if accept or cancel:
            if launcher_target: return_lan()
            else: get_tree().quit()
        return
    if launcher_target and party and party.paused and client and client.running:
        if leave_prompt:
            if accept: return_lan()
            elif cancel: leave_prompt=false
            return
        if cancel:
            leave_prompt=true
            return
        if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START:
            command(KEY_P)
            return
    if saved_seat and party and client and not client.running and cancel:
        get_viewport().set_input_as_handled()
        return_lan()
        return
    if launcher_target and not party:
        if cancel:
            get_viewport().set_input_as_handled()
            return_lan()
        return
    if event is InputEventJoypadButton and event.pressed and event.device==pad.device \
            and symbiosis and party and client and client.running and not party.paused and game.mode=="play":
        if event.button_index==JOY_BUTTON_DPAD_UP and party.seats().size()!=party.seats(true).size() and party.destination(game)>=0:
            extra.carry=true
            pad.showing=true
            get_viewport().set_input_as_handled()
            return
        if not party.can_preview(seat):
            super._input(event)
            return
        var body=extra.get("preview",party.previews[seat])
        var button=event.button_index
        if button==JOY_BUTTON_RIGHT_SHOULDER or (body and button==JOY_BUTTON_LEFT_SHOULDER):
            var step=1 if button==JOY_BUTTON_RIGHT_SHOULDER else -1
            extra.preview=party.essence(game) if party.guardian_room(game) else 1+posmod(body-1+step,Run.FORMS.size()-1)
        elif body and button==JOY_BUTTON_A:
            extra.bond=[party.receipts[seat][0]+1,party.offer,body]
        elif body and button==JOY_BUTTON_B:
            extra.preview=0
        else:
            super._input(event)
            return
        pad.showing=true
        get_viewport().set_input_as_handled()
        return
    super._input(event)

func _exit_tree():
    score.silence()
    if client: client.stop("Leaving")
    if local_host:
        local_host.close()
    if browser_pause:
        art_browser.removeEventListener("blur",browser_pause)
        art_browser.document.removeEventListener("visibilitychange",browser_pause)
        art_browser.document.removeEventListener("freeze",browser_pause)

func browser_interrupted(args):
    if args[0].type=="visibilitychange" and not art_browser.document.hidden: return
    if client and party: suspend_connection()

func release_controls():
    extra={}
    edges.clear()
    pad.select(pad.device)
    touch.held.clear()
    touch.move=Vector2.ZERO
    if touch.browser: touch.browser.drain()
    wait_release=true

func _notification(what):
    if what==NOTIFICATION_APPLICATION_PAUSED or (what==NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("web")):
        if client: suspend_connection()

func suspend_connection():
    release_controls()
    client.stop("Connection paused")

func connect_party(returning=false):
    var ca=null
    var cert=OS.get_environment("MOSS_CA")
    if launcher_target and endpoint.text.strip_edges()==launcher_target.url:
        cert=launcher_target.get("ca",cert)
    var server_name=""
    if launcher_target.has("certificate"):
        ca=X509Certificate.new()
        if not launcher_target.get("use_ip",false):
            server_name=preload("res://net/lan.gd").NAME
        if ca.load_from_string(launcher_target.certificate)!=OK:
            return_lan.call_deferred("Invalid host certificate.")
            return
    elif cert:
        ca=X509Certificate.new()
        if ca.load(cert)!=OK:
            if paired:
                return_lan.call_deferred("Check the saved host certificate.")
                return
            message.text="Cannot read trusted certificate"
            return
    client=Client.new(cast)
    client.symbiosis=symbiosis
    # A saved credential may only be sent to the original verified URL.
    var url=return_to if returning else endpoint.text.strip_edges()
    var result=client.dial(url,credential if returning else code.text.strip_edges(),ca,returning,server_name)
    endpoint.text=url
    code.clear()
    if result!=OK:
        if paired:
            return_lan.call_deferred("Host unavailable. Try again.")
            return
        message.text="Enter a secure URL and invite"
        client=null
        return
    lobby.hide()
    if launcher_target: Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
    set_process_input(true)

func command(k):
    if party and game.mode=="won":
        if k==KEY_ENTER and not ending.skip():
            if launcher_target: return_lan()
            else: get_tree().reload_current_scene()
        return
    if symbiosis and expedition_command(k): return
    if k==KEY_H and party:
        super.command(k)
        return
    if k in Client.Wire.BUTTONS:
        if k==KEY_ENTER: pad.choice=1
        if k not in edges: edges.append(k)

func _physics_process(dt):
    if local_host:
        if not local_host.update():
            return_lan("Lobby closed. Open a new party.")
            return
        if not local_host.requests.has(approval):
            approval=0
            if local_host.requests:
                approval=local_host.requests.keys().front()
                approve_after=Time.get_ticks_msec()+400
    if party and not party.paused: leave_prompt=false
    if party and game.mode=="won":
        if touch.browser:
            touch.read(self)
            touch.update(self)
        return
    if not client: return
    var before=game.pos if party else Vector2.ZERO
    if party: remember_tick()
    if client.status!="Connection paused": client.poll()
    if client.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
        if local_host:
            return_lan("Host disconnected. Start a new party.")
            return
        if paired and (saved_seat or credential.is_empty()):
            return_lan("Connection lost. Try Rejoin." if saved_seat else "Could not join. Check the host.")
            return
        message.text=client.status
        retry.visible=not credential.is_empty()
        release_controls()
        recovery_code.hide()
        lobby.show()
        if launcher_target: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
        set_process_input(not launcher_target.is_empty())
        party=null
        client=null
        edges.clear()
        queue_redraw()
        return
    if client.updated:
        previous_team.clear()
        previous_strikes.clear()
        client.updated=false
        seat=client.seat
        if symbiosis: get_window().title="Mosslight / Symbiosis P%d"%(seat+1)
        credential=client.token
        if symbiosis and client.proof:
            saved_seat=local_host!=null or preload("res://net/lan.gd").save_seat(launcher_target,client.proof)
            if not saved_seat:
                recovery_code.text=client.proof
                recovery_code.show()
            client.proof=""
        return_to=endpoint.text
        release_controls()
        if party!=client.party:
            party=client.party
            bind_game(party.actors[seat])
        else: arrive()
        edges.clear()
        if symbiosis and check_link: command(KEY_ENTER)
    if check_link and symbiosis and client.running and client.last_state>=105:
        print("PASS seat ",seat," synchronized at tick ",client.last_state)
        check_link=false
    if not party:
        queue_redraw()
        return
    reconcile(before)
    if touch.browser:
        touch.read(self)
        touch.update(self)
    var move=Vector2(axis(KEY_RIGHT,KEY_D)-axis(KEY_LEFT,KEY_A),axis(KEY_DOWN,KEY_S)-axis(KEY_UP,KEY_W))
    if move==Vector2.ZERO: move=touch.move
    if move==Vector2.ZERO: move=pad.movement()
    if wait_release:
        edges.clear()
        if move==Vector2.ZERO and not Input.is_key_pressed(KEY_J) and not Input.is_key_pressed(KEY_ENTER) and not Input.is_key_pressed(KEY_SHIFT) and not Input.is_key_pressed(KEY_SPACE):
            wait_release=false
        client.submit({})
        refresh(dt)
        return
    var data={move=move,attack=Input.is_key_pressed(KEY_J) or pad.attacking() or touch.held.has("attack"),
        jump=Input.is_key_pressed(KEY_SPACE) or pad.jumping() or touch.held.has("jump"),
        dash=Input.is_key_pressed(KEY_SHIFT) or pad.dash_held or touch.held.has("dash"),
        use=Input.is_key_pressed(KEY_ENTER) or pad.held.get(JOY_BUTTON_Y,false) or touch.held.has("door"),
        actions=edges}
    data.merge(extra)
    extra={}
    client.submit(data)
    edges=[]
    refresh(dt)

func _draw():
    if party: super._draw()
    elif launcher_target and lobby.visible:
        moss.frame(self,139,38,362,270)
    if approval and local_host and local_host.requests.has(approval):
        moss.frame(self,134,110,372,140)
        label_at(320,131,"Request "+local_host.requests[approval],IVORY,2,true)
        label_at(320,163,"Only accept if both screens match.",GOLD,1,true)
        label_at(320,180,launcher_target.title,AQUA,1,true)
        label_at(320,212,"{confirm} Accept       {back} Decline",IVORY,1,true)
    elif party and party.ended and symbiosis and party.outcome=="defeat":
        moss.frame(self,154,128,332,103)
        label_at(320,151,"Expedition lost",IVORY,2,true)
        label_at(320,195,"{confirm} Leave expedition",GOLD,1,true)
    elif party and party.paused and launcher_target and client and client.running:
        if leave_prompt:
            moss.frame(self,146,128,348,103)
            label_at(320,151,"End the party for everyone?" if local_host else "Leave this expedition?",GOLD,1,true)
            label_at(320,195,"{confirm} Leave    {back} Stay",IVORY,1,true)
        else:
            label_at(320,338,"{back} Leave expedition",IVORY,1,true)
    elif client and symbiosis and party and not client.running and not party.ended:
        draw_roster()
    elif paired and client and not party:
        moss.frame(self,136,111,368,138)
        if client.request_number:
            label_at(320,131,"Request "+client.request_number,IVORY,2,true)
            label_at(320,163,"Ask the host to match both numbers.",GOLD,1,true)
            label_at(320,180,launcher_target.title,AQUA,1,true)
        else:
            label_at(320,158,"Joining "+launcher_target.title,IVORY,2,true)
        label_at(320,212,"{back} Cancel",AQUA,1,true)
    elif client and client.status and not (party and party.ended):
        box(0,70,VIEW.x,24,"0b1324dd")
        label_at(VIEW.x/2,78,client.status,GOLD,1,true)

func expedition_command(k):
    if not client or not party or not client.lobby: return false
    if not client.running:
        if k==KEY_ENTER or (saved_seat and k==KEY_SPACE):
            if client.lobby[4]: client.send("continue "+str(client.epoch))
            elif not client.lobby[3]:
                client.send("launch "+str(client.epoch))
                recovery_code.hide()
        return true
    if game.mode!="play": return false
    if k==KEY_C:
        extra.carry=true
        return true
    if party.can_preview(seat):
        if party.guardian_room(game):
            if k!=KEY_B: return false
            extra.bond=[party.receipts[seat][0]+1,party.offer,party.essence(game)]
            return true
        if k>=KEY_0 and k<=KEY_9:
            extra.preview=k-KEY_0
            return true
        if k==KEY_B and party.previews[seat]:
            extra.bond=[party.receipts[seat][0]+1,party.offer,party.previews[seat]]
            return true
    return false

func draw_roster():
    if not client.lobby: return
    var meta=client.lobby
    var center=VIEW.x/2
    if saved_seat:
        draw_paired_roster(meta)
        return
    var message_text="Waiting for layout checks or reconnect"
    if not meta[3]:
        message_text="Save your private recovery code / Enter when ready"
        if meta[1][seat]: message_text="Waiting for the other players"
    elif meta[4]: message_text="Wait for owners or Enter to continue without them"
    elif not party.present[seat]: message_text="Rejoining at the next safe crossing"
    var seats_text=[]
    for i in party.actors.size():
        var state="away" if not meta[0][i] else "ready" if meta[1][i] else "joined"
        seats_text.append("P%d %s"%[i+1,state])
    box(center-240,96,480,148,"0b1324f7")
    label_at(center,108,"Symbiosis / "+party.difficulty+" / You are P%d"%(seat+1),GOLD,1,true)
    label_at(center,131,"   ".join(seats_text),"99e7df",1,true)
    label_at(center,154,message_text,"ffffff",1,true)

func draw_paired_roster(meta):
    var mid=VIEW.x/2
    var total=party.actors.size()
    var width=maxi(336,94*total+36)
    box(0,0,VIEW.x,VIEW.y,"040e1b90")
    moss.frame(self,mid-width/2,92,width,176)
    label_at(mid,111,launcher_target.title+"  /  "+party.difficulty,IVORY,2,true)
    var step=mini(110,(width-32)/total)
    for i in total:
        var x=mid+(i-(total-1)*.5)*step
        var here=meta[0][i]
        var ready=meta[1][i]
        var tint=COLORS[i] if here else DIM
        box(x-step/2+2,140,step-4,53,"16443e" if here else "091924")
        label_at(x,149,"P%d"%(i+1)+(" / You" if i==seat else ""),tint,1,true)
        label_at(x,170,"Away" if not here else "Ready" if ready else "Joined",AQUA if here and ready else IVORY if here else DIM,2,true)
    var prompt="Waiting for your party..."
    if not meta[3] and not meta[1][seat]: prompt="{confirm} Ready up"
    elif meta[4]: prompt="{confirm} Continue with current players"
    elif not party.present[seat]: prompt="Rejoining at the next safe crossing"
    label_at(mid,210,prompt,GOLD,1,true)
    var footer="Seat saved    {back} Leave lobby"
    if launcher_target.has("certificate") and not meta[3]: footer="Waiting room    {back} Leave"
    if local_host: footer=local_host.address.trim_suffix(":8443")+"    {back} End party"
    label_at(mid,240,footer,DIM,1,true)
