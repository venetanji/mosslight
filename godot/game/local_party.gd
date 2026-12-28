extends Node

const Party=preload("res://game/party.gd")
const View=preload("res://game/party_view.gd")
const KEYS=[
    {KEY_A:KEY_LEFT,KEY_D:KEY_RIGHT,KEY_W:KEY_UP,KEY_S:KEY_DOWN,
    KEY_SPACE:KEY_SPACE,KEY_SHIFT:KEY_SHIFT,KEY_J:KEY_J,KEY_L:KEY_L,
    KEY_ENTER:KEY_ENTER,KEY_X:KEY_X,KEY_Q:KEY_Q,KEY_E:KEY_E,KEY_K:KEY_K,
    KEY_F:KEY_F,KEY_V:KEY_V,KEY_P:KEY_P,KEY_1:KEY_1,KEY_2:KEY_2,KEY_3:KEY_3,KEY_4:KEY_4},
    {KEY_LEFT:KEY_LEFT,KEY_RIGHT:KEY_RIGHT,KEY_UP:KEY_UP,KEY_DOWN:KEY_DOWN,
    KEY_KP_0:KEY_SPACE,KEY_KP_PERIOD:KEY_SHIFT,KEY_KP_1:KEY_J,KEY_KP_2:KEY_L,
    KEY_KP_ENTER:KEY_ENTER,KEY_KP_3:KEY_X,KEY_KP_4:KEY_Q,KEY_KP_5:KEY_E,KEY_KP_6:KEY_K,
    KEY_KP_7:KEY_F,KEY_KP_8:KEY_V,KEY_KP_9:KEY_P,KEY_7:KEY_1,KEY_8:KEY_2,KEY_9:KEY_3,KEY_0:KEY_4}]
var views=[]
var held=[{},{}]
var edges=[[],[]]
var party
var number=randi_range(1000,9999)
var top=false

func _ready():
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--seed="): number=int(arg.trim_prefix("--seed="))
        if arg=="--top": top=true
    for i in 2:
        var screen=SubViewport.new()
        screen.disable_3d=true
        screen.size=Vector2i(640,360)
        screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
        add_child(screen)
        var view=View.new()
        view.seat=i
        screen.add_child(view)
        views.append(view)
        var output=TextureRect.new()
        output.texture=screen.get_texture()
        output.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
        output.position=Vector2(640*i,0)
        output.size=Vector2(640,360)
        add_child(output)
    get_window().content_scale_size=Vector2i(1280,360)
    get_window().title="Mosslight / Two players"
    Input.joy_connection_changed.connect(func(_id,_connected): clear_inputs())
    start()

func confirm_win():
    if views[0].ending.time>=views[0].ending.DAWN:
        start()
    else:
        for view in views: view.ending.skip()

func start():
    var recipe=Party.IDs.EXPANDED if "--expedition" in OS.get_cmdline_user_args() else Party.IDs.GROVES
    party=Party.new(views[0].cast,number,top,recipe)
    if "--kin" in OS.get_cmdline_user_args():
        party.enable_kinship()
        for g in party.actors:
            g.forms=[0,1,2,3]
            g.change_form(g.active[0].kind)
    for i in 2:
        views[i].party=party
        views[i].bind_game(party.actors[i])
    clear_inputs()

func clear_inputs():
    held=[{},{}]
    edges=[[],[]]
    for view in views: view.pad.select(-1)

func _notification(what):
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT: clear_inputs()

func _input(event):
    if not party: return
    if event is InputEventKey and not event.echo:
        if event.keycode==KEY_H and event.pressed:
            for view in views: view.command(KEY_H)
            return
        if party.ended and party.actors[0].mode=="won" and event.pressed and event.keycode in [KEY_ENTER,KEY_KP_ENTER]:
            confirm_win()
            return
        if event.keycode==KEY_R and event.pressed and party.ended:
            start()
            return
        for i in 2:
            if event.keycode not in KEYS[i]: continue
            var action=KEYS[i][event.keycode]
            if event.pressed:
                held[i][action]=true
                if party.actors[i].mode=="forge":
                    action=View.Loadout.key(views[i],action)
                    if not action: continue
                elif action==KEY_X: views[i].pad.choice=1
                if action not in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]: edges[i].append(action)
            else: held[i].erase(action)
    elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
        var ids=Input.get_connected_joypads()
        var seat=1-ids.find(event.device)
        if seat not in [0,1]: return
        var pad=views[seat].pad
        if pad.device!=event.device: pad.select(event.device)
        var action=pad.handle(event,party.actors[seat].mode)
        if action==KEY_H:
            views[seat].command(KEY_H)
            return
        if action==KEY_ENTER and party.ended and party.actors[0].mode=="won":
            confirm_win()
            return
        if action==KEY_ENTER: pad.choice=1
        if action: edges[seat].append(action)
        if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y:
            if event.pressed: held[seat][KEY_ENTER]=true
            else: held[seat].erase(KEY_ENTER)

func sample(i):
    var keys=held[i]
    var move=Vector2(int(KEY_RIGHT in keys)-int(KEY_LEFT in keys),int(KEY_DOWN in keys)-int(KEY_UP in keys))
    var pad=views[i].pad
    if move==Vector2.ZERO: move=pad.movement()
    var frame={move=move.limit_length(),jump=KEY_SPACE in keys or pad.jumping(),
        dash=KEY_SHIFT in keys or pad.dash_held,attack=KEY_J in keys or pad.attacking(),
        use=KEY_ENTER in keys,actions=edges[i]}
    edges[i]=[]
    return frame

func _physics_process(dt):
    for view in views: view.remember_tick()
    party.step([sample(0),sample(1)])
    for view in views: view.refresh(dt)
