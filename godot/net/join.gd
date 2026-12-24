extends "res://game/party_view.gd"

const Client=preload("res://net/client.gd")
var client
var edges=[]
var lobby=VBoxContainer.new()
var endpoint=LineEdit.new()
var code=LineEdit.new()
var message=Label.new()

func _ready():
    super._ready()
    lobby.position=Vector2(VIEW.x/2-153,64)
    lobby.custom_minimum_size.x=306
    message.text="Mosslight   /   Private co-op"
    endpoint.placeholder_text="wss://host:8443"
    code.placeholder_text="Invite code"
    code.secret=true
    var join=Button.new()
    join.text="Join party"
    join.pressed.connect(connect_party)
    for item in [message,endpoint,code,join]: lobby.add_child(item)
    add_child(lobby)
    var ids=Input.get_connected_joypads()
    if ids: pad.select(ids[0])
    Input.joy_connection_changed.connect(controller_changed)
    set_physics_process(true)

func connect_party():
    var ca=null
    if OS.has_environment("MOSS_CA"):
        ca=X509Certificate.new()
        if ca.load(OS.get_environment("MOSS_CA"))!=OK:
            message.text="Cannot read trusted certificate"
            return
    client=Client.new(cast)
    var result=client.dial(endpoint.text.strip_edges(),code.text.strip_edges(),ca)
    code.clear()
    if result!=OK:
        message.text="Enter a secure URL and invite"
        client=null
        return
    lobby.hide()
    set_process_input(true)

func command(k):
    if k in Client.Wire.BUTTONS:
        if k==KEY_ENTER: pad.choice=1
        if k not in edges: edges.append(k)

func _physics_process(dt):
    if not client: return
    if party: remember_tick()
    client.poll()
    if client.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
        message.text=client.status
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
