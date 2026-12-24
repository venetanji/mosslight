extends SceneTree

# The real pad switches devices on strong input. Keep physical controllers
# from taking over the synthetic gamepad while the route is running.
class TestPad extends "res://game/pad.gd":
    func handle(event,mode):
        if event.device!=device: return 0
        return super.handle(event,mode)


func _initialize(): call_deferred("run")

func key(code, down=true):
    var e=InputEventKey.new()
    e.keycode=code
    e.physical_keycode=code
    e.pressed=down
    Input.parse_input_event(e)

func run():
    var h=load('res://game/mosslight.tscn').instantiate()
    h.direct=true
    h.pad=TestPad.new()
    h.intro_file=""
    root.add_child(h)
    h.pad.select(-1)  # Keep the automated route isolated from physical input.
    await process_frame
    var g=h.game
    await verify_prompts(h)
    var initial=g.pos
    assert(not g.top)
    key(KEY_D)
    for i in range(20): await physics_frame
    key(KEY_D,false)
    assert(g.pos.x>initial.x+20)
    key(KEY_SPACE)
    for i in range(13): await physics_frame
    key(KEY_SPACE,false)
    assert(g.pos.y<initial.y-15)
    # Start a fresh encounter so a random enemy tell cannot lock the shrine.
    h.start(4826,false)
    g=h.game
    key(KEY_ENTER)
    await physics_frame
    key(KEY_ENTER,false)
    assert(g.top)
    var y=g.pos.y
    key(KEY_W)
    key(KEY_J)
    for i in range(10): await physics_frame
    key(KEY_W,false)
    key(KEY_J,false)
    assert(g.strike>=0 and g.pos.y<y)
    key(KEY_X)
    await physics_frame
    assert(g.mode=="forge")
    print("PASS live Mosslight controls, side movement and jump, perspective swap, overhead movement and attack, fuse panel")
    await movement(h)
    await forge_inputs(h)
    await spell_inputs(h)
    await parry_inputs(h)
    await dive_inputs(h)
    await controller(h)
    await retry_audio(h)
    await atlas_inputs(h)
    h.set_physics_process(false)
    await crystal_depth(h)
    await check_backdrops(h)
    h.score.silence()
    OS.delay_msec(150)
    h.queue_free()
    await process_frame
    await process_frame
    quit()

func check_backdrops(h):
    if DisplayServer.get_name()=="headless": return
    # Isolate the rendered backdrop from lights, actors and HUD.
    var layer=h.fx.backdrop
    var walls=layer.material.get_shader_parameter("grottoes").get_image()
    var size=Vector2i(h.fx.ROCK_SIZE)
    assert(walls.get_size()==size*Vector2i(4,2))
    for panel in 8:
        var origin=Vector2i(panel%4,panel/4)*size
        var air=0
        var total=0
        for y in range(8,size.y,16):
            for x in range(8,size.x,16):
                if walls.get_pixelv(origin+Vector2i(x,y)).r>=.75: air+=1
                total+=1
        assert(air>total*.05 and air<total*.45,"Missing cave wall or opening in panel %d"%panel)
    layer.z_index=2
    for top in [false,true]:
        h.start(4826,top)
        var g=h.game
        var seen={}
        for id in g.cave.Regions.NAMES.size():
            g.cave.biomes[0]=id
            h.queue_redraw()
            await RenderingServer.frame_post_draw
            assert(layer.material.get_shader_parameter("spring")==(id==0 and not top))
            assert(layer.material.get_shader_parameter("outside")==(id not in g.cave.Regions.INTERIORS))
            var image=root.get_texture().get_image()
            var brightest=0.0
            var samples=PackedColorArray()
            for y in range(8,360,16):
                for x in range(8,640,16):
                    var color=image.get_pixel(x,y)
                    brightest=maxf(brightest,color.get_luminance())
                    samples.append(color)
            assert(brightest>.08 and brightest<.45,"Backdrop brightness in %s"%g.cave.Regions.NAMES[id])
            var signature=hash(samples)
            assert(signature not in seen,"Duplicate background in %s"%g.cave.Regions.NAMES[id])
            seen[signature]=true
    layer.z_index=-1
    print("PASS distinct low-contrast backgrounds across all regions in both views")

func button(h,code,down):
    var event=InputEventJoypadButton.new()
    event.device=h.pad.device
    event.button_index=code
    event.pressed=down
    Input.parse_input_event(event)
    await physics_frame
    await physics_frame

func tap(h,code):
    await button(h,code,true)
    await button(h,code,false)

func motion(h,axis,value):
    var event=InputEventJoypadMotion.new()
    event.device=h.pad.device
    event.axis=axis
    event.axis_value=value
    Input.parse_input_event(event)
    await physics_frame
    await physics_frame

func verify_prompts(h):
    var pad=h.pad
    assert(pad.detect("DualSense Wireless Controller")=="ps")
    assert(pad.detect("Sony Interactive Entertainment Wireless Controller")=="ps")
    assert(pad.detect("Xbox Wireless Controller")=="xbox")
    assert(pad.detect("XInput Gamepad")=="xbox")
    assert(pad.layout()=="keyboard" and pad.glyph("door")=="enter")
    for action in pad.GLYPHS:
        for icon in pad.GLYPHS[action]:
            assert(h.buttons.has(icon))
            var metric=h.buttons[icon]
            assert(metric[1]>0 and metric[0]+metric[1]<=h.art.buttons.get_width())
    for layout in ["ps","xbox","keyboard"]:
        key(KEY_F2)
        await physics_frame
        key(KEY_F2,false)
        assert(pad.layout()==layout)
        if layout!="keyboard":
            assert(pad.glyph("jump")==("cross" if layout=="ps" else "xbox_A"))
            assert(pad.glyph("attack")==("square" if layout=="ps" else "xbox_X"))
            assert(pad.glyph("parry")==("circle" if layout=="ps" else "xbox_B"))
            assert(pad.glyph("view")==("create" if layout=="ps" else "view"))
            assert(pad.glyph("dash")==("R2" if layout=="ps" else "RT"))
            assert(pad.glyph("form")==("R1" if layout=="ps" else "RB"))
            assert(h.label_parts("{skill}")==h.label_parts("{dash}+{attack}"))
            assert(pad.glyph("door")==("triangle" if layout=="ps" else "xbox_Y"))
        else:
            assert(h.label_parts("{skill}")==h.label_parts("{K}"))
        assert(h.label_width(h.label_parts("{skill} Dive"))<=82)
        for form in range(4):
            var text=h.Run.FORMS[form]+" absorbed  /  "+h.Run.TRAITS[form]
            assert(h.label_width(h.label_parts(text))<=374)
    assert(pad.preference=="auto")
    print("PASS keyboard, PlayStation and Xbox button art, family detection, layout cycling and hint widths")

func movement(h):
    h.start(4826,false)
    var g=h.game
    for f in g.active: f.hp=0
    # Measure actual key-up and controller release paths through _input.
    for use_pad in [false,true]:
        if use_pad: h.pad.select(7)
        for long_press in [false,true]:
            if use_pad: await button(h,JOY_BUTTON_A,true)
            else: key(KEY_SPACE)
            for tick in range(27):
                if tick==(23 if long_press else 2):
                    if use_pad: await button(h,JOY_BUTTON_A,false)
                    else: key(KEY_SPACE,false)
                await physics_frame
            var rise=g.Cavern.FLOOR_Y-g.pos.y
            assert(rise>68 if long_press else rise<28)
            for tick in range(32): await physics_frame
            assert(g.ground)
        if use_pad:
            await motion(h,JOY_AXIS_LEFT_Y,-1.0)
            await tap(h,JOY_BUTTON_X)
            await motion(h,JOY_AXIS_LEFT_Y,0.0)
        else:
            key(KEY_W)
            await physics_frame
            key(KEY_J)
            await physics_frame
            key(KEY_J,false)
            key(KEY_W,false)
            for tick in 3: await physics_frame
        assert(g.strike>=0 and g.aim==Vector2.UP and g.ground and not g.top)
        for tick in 48: await physics_frame
        g.pos=Vector2(g.Cavern.SPIKE_X+15,g.Cavern.SPIKE_TIP-35)
        g.ground=false
        g.coyote=0
        g.speed=Vector2(0,115)
        if use_pad:
            await motion(h,JOY_AXIS_LEFT_Y,1.0)
            await tap(h,JOY_BUTTON_X)
            await motion(h,JOY_AXIS_LEFT_Y,0.0)
        else:
            key(KEY_S)
            key(KEY_J)
            for i in range(5): await physics_frame
            key(KEY_J,false)
            key(KEY_S,false)
        assert(g.speed.y<0 and g.hp==g.max_hp)
        g.enter_room(0)
    print("PASS live keyboard and controller jump release, upward cut, downward strike and spike rebound")

func forge_inputs(h):
    h.start(4826,false)
    h.pad.select(7)
    var g=h.game
    g.bag=[0,1,1,0]
    for expected in [1,0]:
        await tap(h,JOY_BUTTON_BACK)
        if expected==0:
            await tap(h,JOY_BUTTON_DPAD_UP)
            assert(h.pad.choice==0)
            await tap(h,JOY_BUTTON_DPAD_UP)
            assert(h.pad.choice==3)
            await tap(h,JOY_BUTTON_DPAD_DOWN)
        await tap(h,JOY_BUTTON_A)
        assert(g.mode=="play" and g.weapon==expected and g.bag==[0,0,0,0])
    print("PASS four forge rows, wraparound, ingredient costs and re-equipping the whip")

func spell_inputs(h):
    for layout in ["ps","xbox"]:
        h.start(4826,layout=="ps")
        h.pad.select(7)
        h.pad.family=layout
        var g=h.game
        var m=g.market
        m.charges=[2,2]
        var foe=g.active[0]
        foe.pos=g.pos+Vector2.RIGHT*48
        foe.hp=100
        foe.max_hp=100
        foe.cool=10
        var forge=JOY_BUTTON_TOUCHPAD if layout=="ps" else JOY_BUTTON_BACK
        await tap(h,forge)
        assert(g.mode=="forge")
        await tap(h,JOY_BUTTON_RIGHT_STICK)
        assert(m.selected==m.FLURRY and g.mode=="forge")
        # Trigger held across a menu boundary must not cast on return.
        await motion(h,JOY_AXIS_TRIGGER_LEFT,.9)
        await tap(h,JOY_BUTTON_B)
        await motion(h,JOY_AXIS_TRIGGER_LEFT,.97)
        assert(g.mode=="play" and m.charges==[2,2])
        await motion(h,JOY_AXIS_TRIGGER_LEFT,.1)
        await motion(h,JOY_AXIS_TRIGGER_LEFT,.85)
        assert(m.charges==[2,1] and foe.hp<100)
        await tap(h,JOY_BUTTON_RIGHT_STICK)
        assert(m.selected==m.NOVA and m.charges==[2,1])
        for i in 45: await physics_frame
        await motion(h,JOY_AXIS_TRIGGER_LEFT,.6)
        await motion(h,JOY_AXIS_TRIGGER_LEFT,1.0)
        assert(m.charges==[2,1])
        await motion(h,JOY_AXIS_TRIGGER_LEFT,0)
        await motion(h,JOY_AXIS_TRIGGER_LEFT,.9)
        assert(m.charges==[1,1] and g.mode=="play")
        await motion(h,JOY_AXIS_TRIGGER_LEFT,0)
        g.enter_room(g.cave.path[2])
        for f in g.active: f.hp=0
        g.pos=m.position(g)
        await tap(h,JOY_BUTTON_Y)
        await tap(h,JOY_BUTTON_RIGHT_STICK)
        assert(g.mode=="shop" and m.selected==m.FLURRY and m.charges==[1,1])
        await tap(h,JOY_BUTTON_B)
        assert(g.mode=="play")
    print("PASS trigger casts, held input, live spell swaps and menu selection on both layouts")

func parry_inputs(h):
    for layout in ["ps","xbox"]:
        h.start(4826,layout=="xbox")
        h.pad.select(7)
        h.pad.family=layout
        var g=h.game
        for f in g.active: f.hp=0
        g.forms=[0,1,2,3]
        for form in g.forms:
            assert(g.form==form and g.guard==0)
            g.ability_cd=0
            await tap(h,JOY_BUTTON_B)
            assert(g.form==form and g.guard>0 and g.dive==0)
            assert((g.guard>.18)==(form==2))
            await tap(h,JOY_BUTTON_RIGHT_SHOULDER)
        assert(g.form==0)
        await tap(h,JOY_BUTTON_START)
        assert(g.mode=="pause")
        await tap(h,JOY_BUTTON_B)
        assert(g.mode=="play" and g.guard==0)
    print("PASS Circle/B parries in every form, R1/RB cycles forms and Circle/B closes pause")

func dive_inputs(h):
    for layout in ["ps","xbox"]:
        for top in [false,true]:
            h.start(4826,top)
            var g=h.game
            h.pad.select(7)
            h.pad.family=layout
            for f in g.active: f.hp=0
            g.forms=[0,1]
            g.form=1
            g.face=Vector2.RIGHT
            if layout=="ps":
                await button(h,JOY_BUTTON_X,true)
                assert(g.strike>=0 and g.dive==0)
                await motion(h,JOY_AXIS_TRIGGER_RIGHT,.94)
            else:
                await motion(h,JOY_AXIS_TRIGGER_RIGHT,.94)
                assert(g.dash>0 and g.dive==0)
                if top:
                    for i in range(15): await physics_frame
                    assert(g.sprinting)
                await button(h,JOY_BUTTON_X,true)
            assert(g.dive>0 and g.strike<0 and g.dash==0 and g.ability_cd>0)
            await button(h,JOY_BUTTON_X,false)
            await motion(h,JOY_AXIS_TRIGGER_RIGHT,0)
            await tap(h,JOY_BUTTON_B)
            assert(g.guard==0)
    print("PASS Duskwing dive in both views, Square then R2 and RT then X during dash or sprint")

func controller(h):
    h.start(4826,false)
    var g=h.game
    h.pad.select(7)
    h.pad.family="ps"
    key(KEY_P)
    await physics_frame
    key(KEY_P,false)
    assert(h.pad.layout()=="keyboard" and g.mode=="pause")
    await tap(h,JOY_BUTTON_START)
    assert(h.pad.layout()=="ps" and g.mode=="play")
    h.pad.family="xbox"
    assert(h.pad.glyph("fuse")=="view" and h.pad.glyph("weapon")=="LB" and h.pad.glyph("form")=="RB")
    var initial=g.pos
    await motion(h,JOY_AXIS_LEFT_X,.1)
    assert(g.pos==initial)
    await motion(h,JOY_AXIS_LEFT_X,.9)
    for i in range(12): await physics_frame
    await motion(h,JOY_AXIS_LEFT_X,0)
    assert(g.pos.x>initial.x+12 and h.pad.showing)
    await tap(h,JOY_BUTTON_A)
    assert(g.speed.y<0)
    await button(h,JOY_BUTTON_X,true)
    assert(h.pad.attacking() and g.strike>=0)
    await button(h,JOY_BUTTON_X,false)
    await tap(h,JOY_BUTTON_TOUCHPAD)
    assert(g.mode=="forge")
    g.bag=[0,1,1,1]
    await tap(h,JOY_BUTTON_DPAD_DOWN)
    await tap(h,JOY_BUTTON_A)
    assert(g.weapon==2 and g.mode=="play")
    await tap(h,JOY_BUTTON_LEFT_SHOULDER)
    assert(g.weapon==0)
    g.forms=[0,1]
    await tap(h,JOY_BUTTON_RIGHT_SHOULDER)
    assert(g.form==1 and g.dive==0)
    await tap(h,JOY_BUTTON_B)
    assert(g.form==1 and g.guard>0 and g.dive==0)
    g.guard=0
    g.ability_cd=0
    await tap(h,JOY_BUTTON_RIGHT_STICK)
    assert(g.dive==0 and g.guard==0 and g.mode=="play")
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.94)
    await tap(h,JOY_BUTTON_X)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,0)
    assert(g.dive>0)
    await tap(h,JOY_BUTTON_START)
    assert(g.mode=="pause")
    await tap(h,JOY_BUTTON_START)
    await tap(h,JOY_BUTTON_Y)
    assert(g.mode=="play" and not g.top)
    g.enter_room(0)
    for f in g.active: f.hp=0
    await motion(h,JOY_AXIS_LEFT_Y,-1)
    await motion(h,JOY_AXIS_LEFT_Y,0)
    await tap(h,JOY_BUTTON_DPAD_UP)
    assert(not g.top)
    await button(h,JOY_BUTTON_Y,true)
    assert(g.top)
    for tick in range(75): await physics_frame
    assert(g.top)
    await button(h,JOY_BUTTON_Y,false)
    await motion(h,JOY_AXIS_LEFT_Y,-1)
    # Walking into a shrine while holding north never activates it.
    g.pos=g.cave.shrines[0][0]+Vector2(0,24)
    for tick in range(11): await physics_frame
    assert(g.top)
    await motion(h,JOY_AXIS_LEFT_Y,0)
    g.face=Vector2.RIGHT
    await tap(h,JOY_BUTTON_A)
    assert(g.hop>0 and g.dash==0)
    for f in g.active: f.hp=0
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.5)
    assert(g.dash==0)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.9)
    assert(g.dash>0 and g.dash_dir==Vector2.RIGHT)
    for i in range(40): await physics_frame
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.93)
    assert(g.dash==0 and g.sprinting and g.speed.x==g.DASH_SPEED)
    assert(g.invincible==0 and g.dash_window==0)
    await motion(h,JOY_AXIS_LEFT_X,-1)
    assert(g.speed.x==-g.DASH_SPEED)
    await motion(h,JOY_AXIS_LEFT_X,0)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,0)
    assert(not g.sprinting and g.speed==Vector2.ZERO)
    for tick in range(70): await physics_frame
    g.pos=g.cave.shrines[0][0]
    await tap(h,JOY_BUTTON_Y)
    assert(not g.top)
    g.face=Vector2.RIGHT
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.8)
    assert(g.dash>0 and g.speed.x>250)
    for i in range(22): await physics_frame
    assert(g.sprinting and g.speed.x==g.DASH_SPEED)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,0)
    assert(not g.sprinting and g.speed.x==0)
    for tick in range(70): await physics_frame
    g.pos=g.cave.shrines[0][0]
    await tap(h,JOY_BUTTON_Y)
    assert(g.top)
    for tick in range(36): await physics_frame
    for f in g.active: f.hp=0
    var room=g.cave.path[1]
    g.pos=g.cave.doors[0][room]
    assert(g.checkpoint==0)
    await motion(h,JOY_AXIS_LEFT_Y,-1.0)
    await motion(h,JOY_AXIS_LEFT_Y,0)
    assert(g.checkpoint==0)
    await button(h,JOY_BUTTON_Y,true)
    assert(g.checkpoint==room)
    for f in g.active: f.hp=0
    g.pos=g.cave.doors[room][0]
    for i in range(3): await physics_frame
    assert(g.checkpoint==room)
    await button(h,JOY_BUTTON_Y,false)
    await tap(h,JOY_BUTTON_Y)
    assert(g.checkpoint==room and g.door_cooldown>0)
    for i in range(35): await physics_frame
    await tap(h,JOY_BUTTON_Y)
    assert(g.checkpoint==0 and g.door_cooldown>0)
    await bottom_door(h)
    await held_recovery(h)
    g=h.game
    h.controller_changed(7,false)
    assert(g.mode=="pause" and not h.pad.attacking())
    print("PASS controller events, dead zone, forge, combat, form, view, Y interaction, movement-only Up and disconnect")

func held_recovery(h):
    h.start(4826,false)
    var g=h.game
    for f in g.active: f.hp=0
    g.pos.x=g.cave.SPIKE_X-16
    await motion(h,JOY_AXIS_LEFT_X,1)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.92)
    for i in range(36): await physics_frame
    assert(g.hp==g.max_hp-1 and g.recovery_time==0)
    assert(g.pos==Vector2(g.cave.SPIKE_X-48,g.cave.FLOOR_Y) and not g.sprinting)
    await motion(h,JOY_AXIS_LEFT_X,-1)
    assert(g.speed.x<0 and not g.sprinting)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,0)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,.92)
    for tick in range(11): await physics_frame
    assert(g.sprinting)
    await motion(h,JOY_AXIS_TRIGGER_RIGHT,0)
    await motion(h,JOY_AXIS_LEFT_X,0)
    print("PASS held stick and trigger after a spike reset, steering away and resuming sprint")

func bottom_door(h):
    var g=h.game
    var c=g.cave
    for f in c.foes: f.hp=0
    for lower in range(c.BOSS):
        for upper in c.links[lower]:
            if upper==c.BOSS or c.grid[upper].y>=c.grid[lower].y: continue
            g.enter_room(upper)
            g.enter_room(lower)
            for i in range(36): await physics_frame
            g.pos=c.doors[lower][upper]
            await button(h,JOY_BUTTON_Y,true)
            var entry=c.doors[upper][lower]
            assert(g.checkpoint==upper and entry.y>c.CENTER.y and g.near_door()==lower)
            assert(g.door_cooldown>0 and h.interaction().is_empty())
            await button(h,JOY_BUTTON_Y,false)
            h.command(KEY_ENTER)
            assert(g.checkpoint==upper)
            await motion(h,JOY_AXIS_LEFT_Y,-1)
            for i in range(39): await physics_frame
            assert(g.checkpoint==upper and g.pos.y<entry.y-50 and g.door_cooldown==0)
            # A press begun during the cooldown must never fire on expiry.
            g.pos=entry
            for i in range(3): await physics_frame
            assert(g.checkpoint==upper and h.interaction()[0]=="door")
            await motion(h,JOY_AXIS_LEFT_Y,0)
            await tap(h,JOY_BUTTON_DPAD_UP)
            assert(g.checkpoint==upper)
            await tap(h,JOY_BUTTON_Y)
            assert(g.checkpoint==lower and g.door_cooldown>0)
            print("PASS bottom entrance cooldown, early re-press, movement and deliberate return")
            return
    assert(false,"Missing vertical link")

func retry_audio(h):
    h.pad.select(7)
    for family in ["ps","xbox"]:
        h.pad.family=family
        h.start(4826,false)
        var g=h.game
        g.enter_room(g.Cavern.BOSS)
        for i in range(3): await physics_frame
        var music=h.score.themes[h.score.theme_for(g)]
        assert(music.playing and not h.score.muted)
        g.damage(99,0)
        assert(g.mode=="lost" and not music.playing)
        # A last swing can arrive while the defeat animation is still running.
        await tap(h,JOY_BUTTON_X)
        assert(not h.score.muted and h.score.effects.loss.playing,"strike muted defeat")
        await tap(h,JOY_BUTTON_A)
        assert(g.mode=="play" and music.playing and not h.score.muted)
        await tap(h,JOY_BUTTON_START)
        await tap(h,JOY_BUTTON_X)
        assert(g.mode=="pause" and h.score.muted and not music.playing)
        await tap(h,JOY_BUTTON_DPAD_LEFT)
        assert(h.score.levels.Music==90)
        await tap(h,JOY_BUTTON_DPAD_RIGHT)
        await tap(h,JOY_BUTTON_DPAD_UP)
        await tap(h,JOY_BUTTON_DPAD_RIGHT)
        assert(h.score.reduced and h.score.levels.Music==100)
        await tap(h,JOY_BUTTON_DPAD_LEFT)
        await tap(h,JOY_BUTTON_DPAD_DOWN)
        assert(not h.score.reduced)
        await tap(h,JOY_BUTTON_X)
        assert(not h.score.muted and music.playing)
        g.mode="won"
        await tap(h,JOY_BUTTON_X)
        assert(not h.score.muted)
    print("PASS late attacks preserve loss and retry music, pause mute works on both controller layouts")

func atlas_inputs(h):
    h.pad.select(7)
    for family in ["ps","xbox"]:
        h.pad.family=family
        h.start(4826,false)
        var g=h.game
        var m=h.atlas
        var start=g.checkpoint
        var to=g.cave.links[start].front()
        g.enter_room(to)
        await tap(h,JOY_BUTTON_START)
        await tap(h,JOY_BUTTON_Y)
        assert(g.mode=="atlas" and m.cursor==m.here)
        var tick=g.elapsed
        var muted=h.score.muted
        await tap(h,JOY_BUTTON_A)
        await tap(h,JOY_BUTTON_LEFT_SHOULDER)
        var direction=g.cave.grid[start]-g.cave.grid[to]
        var buttons={Vector2i.UP:JOY_BUTTON_DPAD_UP,Vector2i.DOWN:JOY_BUTTON_DPAD_DOWN,
            Vector2i.LEFT:JOY_BUTTON_DPAD_LEFT,Vector2i.RIGHT:JOY_BUTTON_DPAD_RIGHT}
        await tap(h,buttons[direction])
        assert(m.cursor==m.ids.rooms[start] and m.zoom==1)
        await tap(h,JOY_BUTTON_A)
        await tap(h,JOY_BUTTON_RIGHT_SHOULDER)
        await tap(h,JOY_BUTTON_RIGHT_SHOULDER)
        assert(m.pins.size()==2 and m.target==m.ids.rooms[start])
        await tap(h,JOY_BUTTON_X)
        assert(not m.target and h.score.muted==muted)
        await tap(h,JOY_BUTTON_B)
        assert(g.mode=="pause" and h.game==g and g.elapsed==tick and g.checkpoint==to)
    for k in [KEY_ENTER,KEY_J,KEY_Q,KEY_N,KEY_R,KEY_ESCAPE]:
        key(k)
        await physics_frame
        key(k,false)
        await physics_frame
    assert(h.game.mode=="pause" and h.atlas.zoom==2 and h.atlas.guidance()=="Boss")
    print("PASS keyboard and both pad layouts navigate and pin without resume, mute or restart")

func crystal_depth(h):
    if DisplayServer.get_name()=="headless": return
    root.size=Vector2i(640,360)
    h.start(4826,true)
    var g=h.game
    var f=g.active[0]
    g.active=[f]
    var at=Vector2(170,114)
    g.elapsed=2.0
    h.cam=Vector2(-150,-24)
    h.scenery.pieces.clear()
    f.native=-1 # Use the beetle whose cheek pixels are sampled below.
    f.sprite=2
    f.skin=0
    f.scale=1.0
    f.aim=Vector2.LEFT
    f.phase=0
    f.home=at
    for enemy in [false,true]:
        g.pos=Vector2(75,114) if enemy else at
        f.pos=at if enemy else Vector2(75,114)
        var samples=[]
        # A damage flash changes exposed eyes and cheeks, never the hidden shape.
        for i in range(4):
            # Place the gap beside the native 80 px crystal over the cheek.
            g.cave.props[0]=[[5,at+Vector2(4,-2 if i in [0,3] else 42)]]
            g.invincible=.1 if i==2 else 0
            f.flash=g.invincible
            h.queue_redraw()
            await process_frame
            await RenderingServer.frame_post_draw
            samples.append(root.get_texture().get_image())
        var front=samples[0]
        var behind=samples[1]
        var flash=samples[2]
        var hidden=behind.get_pixel(320,130)
        assert(hidden==flash.get_pixel(320,130))
        assert(hidden.r>.48 and hidden.r>hidden.g if enemy else hidden.g>.67 and hidden.g>hidden.r)
        assert(front.get_pixel(320,130).g<.22)
        assert(samples[3].get_pixel(320,130)==front.get_pixel(320,130))
        # A transparent gap at the left edge keeps the original art and hit flash.
        var cheek=behind.get_pixel(311,130)
        assert(cheek==front.get_pixel(311,130))
        assert(flash.get_pixel(311,130).g>cheek.g+.1)
    print("PASS player and monster silhouettes, masked hit flashes, transparent gaps and depth reversal")
