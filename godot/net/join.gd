extends "res://game/party_view.gd"

const Client=preload("res://net/client.gd")
var client
var edges=[]
var return_to=""
var credential=""
var retry=Button.new()
var wait_release=false
var lobby=VBoxContainer.new()
var endpoint=LineEdit.new()
var code=LineEdit.new()
var message=Label.new()
var browser_pause

func _ready():
    super._ready()
    lobby.position=Vector2(VIEW.x/2-153,64)
    lobby.custom_minimum_size.x=306
    message.text="Mosslight   /   Private co-op"
    endpoint.placeholder_text="wss://host:8443"
    if not OS.has_feature("web") and OS.has_environment("MOSS_CA"):
        endpoint.text="wss://127.0.0.1:8443"
    code.placeholder_text="Invite code"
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
    if "--local-invite" in OS.get_cmdline_user_args() and OS.has_environment("MOSS_LOCAL_INVITE"):
        endpoint.text="wss://127.0.0.1:8443"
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

func _exit_tree():
    if browser_pause:
        art_browser.removeEventListener("blur",browser_pause)
        art_browser.document.removeEventListener("visibilitychange",browser_pause)
        art_browser.document.removeEventListener("freeze",browser_pause)

func browser_interrupted(args):
    if args[0].type=="visibilitychange" and not art_browser.document.hidden: return
    if client and party: suspend_connection()

func release_controls():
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
    if OS.has_environment("MOSS_CA"):
        ca=X509Certificate.new()
        if ca.load(OS.get_environment("MOSS_CA"))!=OK:
            message.text="Cannot read trusted certificate"
            return
    client=Client.new(cast)
    # A saved credential may only be sent to the original verified URL.
    var url=return_to if returning else endpoint.text.strip_edges()
    var result=client.dial(url,credential if returning else code.text.strip_edges(),ca,returning)
    endpoint.text=url
    code.clear()
    if result!=OK:
        message.text="Enter a secure URL and invite"
        client=null
        return
    lobby.hide()
    set_process_input(true)

func command(k):
    if k==KEY_H and party:
        super.command(k)
        return
    if k in Client.Wire.BUTTONS:
        if k==KEY_ENTER: pad.choice=1
        if k not in edges: edges.append(k)

func _physics_process(dt):
    if not client: return
    if party: remember_tick()
    if client.status!="Connection paused": client.poll()
    if client.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
        message.text=client.status
        retry.visible=not credential.is_empty()
        release_controls()
        lobby.show()
        set_process_input(false)
        party=null
        client=null
        edges.clear()
        queue_redraw()
        return
    if client.updated:
        client.updated=false
        seat=client.seat
        credential=client.token
        return_to=endpoint.text
        release_controls()
        if party!=client.party:
            party=client.party
            bind_game(party.actors[seat])
        else: arrive()
        edges.clear()
    if not party:
        queue_redraw()
        return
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
    client.submit({move=move,attack=Input.is_key_pressed(KEY_J) or pad.attacking() or touch.held.has("attack"),
        jump=Input.is_key_pressed(KEY_SPACE) or pad.jumping() or touch.held.has("jump"),
        dash=Input.is_key_pressed(KEY_SHIFT) or pad.dash_held or touch.held.has("dash"),
        use=Input.is_key_pressed(KEY_ENTER) or pad.held.get(JOY_BUTTON_Y,false) or touch.held.has("door"),
        actions=edges})
    edges=[]
    refresh(dt)

func _draw():
    if party: super._draw()
    if client and client.status:
        box(0,70,VIEW.x,24,"0b1324dd")
        label_at(VIEW.x/2,78,client.status,GOLD,1,true)
