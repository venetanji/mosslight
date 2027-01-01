extends "res://game/pixel_ui.gd"

const Run=preload("res://game/run.gd")
const Combat=preload("res://game/combat.gd")
const AttackArt=preload("res://game/attack_art.gd")
const Cavern=preload("res://game/cavern.gd")
var VIEW=Cavern.VIEW
const Pack=preload("res://pack.gd")
var floor_cache=SubViewport.new()
var floor_layer=Node2D.new()
var cover=preload("res://game/cover.gd").new()
var scenery=preload("res://game/scenery.gd").new()
const Motion=preload("res://game/motion.gd")
var motion=Motion.new()
var body_sheets={}

var cast=[]
var form_textures={}
var guard_span=0.0
const REVEAL_TIME=.26
const LOSS_TIME=1.2
var opening=0.0
var loss_time=0.0
const LanternView=preload("res://game/lantern_view.gd")
var moss=preload("res://game/moss_frame.gd").new()
var ending=preload("res://game/nightheart.gd").new()
var score=preload("res://game/score.gd").new()
var atlas=preload("res://game/atlas.gd").new()
var game
var title=preload("res://game/title.gd").new()
var book=preload("res://game/checkpoints.gd").new()
# Seeded launches, pad diagnostics and simulation fixtures bypass local saves.
var direct=false
var rehearsal=""
var grove_demo=""
var wall_floor=0
var loss_action=""
var input_lock=0.0
var cam=Vector2.ZERO
var origin=Vector2.ZERO
var pad_check=false
# Tests can leave this empty to avoid reading or changing player preferences.
var intro_file="user://basics-v1"
var art_browser=JavaScriptBridge.get_interface("window") if OS.has_feature("web") else null
var intro=false
var practiced={}
var intro_delay=0.0
var verified={}
var fx=preload("res://game/atmosphere.gd").new()

# Simulation stays at 60 ticks. Only the renderer samples between completed ticks.
var previous_pos=Vector2.ZERO
var previous_cam=Vector2.ZERO
var previous_time=0.0
var previous_swing=-1.0
var blend=1.0
var sampled=false
var visual_time=0.0
var reading_time=0.0
var visual_pos=Vector2.ZERO

func remember_tick():
    sampled=true
    previous_pos=game.pos
    previous_cam=cam
    previous_time=game.elapsed
    previous_swing=game.strike
    for f in game.active: f.render_from=f.pos
    for b in game.bolts: b.render_from=b.pos
    for part in game.particles: part.render_from=part.pos

func sample_frame(alpha):
    blend=clampf(alpha,0,1) if sampled and game.mode in ["play","down"] and game.hit_pause<=0 else 1.0
    visual_time=lerpf(previous_time,game.elapsed,blend)
    visual_pos=previous_pos.lerp(game.pos,blend)
    origin=previous_cam.lerp(cam,blend).round()

func display_position(item):
    return item.get("render_from",item.pos).lerp(item.pos,blend)

func _process(_dt):
    if game and game.mode=="talk" and not title.page and not fx.reduced:
        reading_time+=_dt
        queue_redraw()
        return
    reading_time=0
    if game and game.mode=="won" and not title.page:
        ending.tick(self,_dt)
        queue_redraw()
        return
    if is_physics_processing() and (title.page or game.mode=="play" or (game.mode=="lost" and loss_time<LOSS_TIME)):
        queue_redraw()

func _ready():
    if not direct and art_browser and "party=1" in str(art_browser.location.search).trim_prefix("?").split("&"):
        get_tree().change_scene_to_file.call_deferred("res://net/join.tscn")
        set_process(false)
        set_physics_process(false)
        set_process_input(false)
        hide()
        return
    var win=get_window()
    win.title="Mosslight"
    if touch.browser: VIEW=touch.SIZE
    win.content_scale_size=Vector2i(VIEW)
    # Art C samples scenery, creatures and effects on one common pixel grid.
    win.content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
    win.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
    texture_filter=TEXTURE_FILTER_NEAREST
    for id in ["tiles","props","light","icons","weapons","type","swings","pairs","seal","buttons","landmarks","effects","ward","flight","grotto","fragments","relics","fall","worlds","willow"]:
        art[id]=load("res://game/"+id+".png")
    for id in Run.KINDS: cast.append(Pack.load_pack("res://game/"+id))
    score.attach(self)
    fx.attach(self)
    if art_browser and art_browser.reducedFX: fx.reduced=true
    cover.attach(self)
    floor_cache.disable_3d=true
    floor_cache.transparent_bg=true
    floor_cache.render_target_update_mode=SubViewport.UPDATE_DISABLED
    add_child(floor_cache)
    floor_layer.texture_filter=TEXTURE_FILTER_NEAREST
    floor_layer.draw.connect(draw_floor)
    floor_cache.add_child(floor_layer)
    Input.joy_connection_changed.connect(controller_changed)
    var ids=Input.get_connected_joypads()
    if ids: pad.select(ids[0])
    var number=randi_range(1000,9999)
    var seed_set=false
    var overhead="--top" in OS.get_cmdline_user_args()
    if art_browser and art_browser.pixelDemo in Run.Groves.KINDS:
        grove_demo=art_browser.pixelDemo
        overhead=art_browser.pixelTop
    if art_browser and art_browser.pixelBuild:
        rehearsal=art_browser.pixelBuild
        overhead=art_browser.pixelTop
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--grove=") and arg.trim_prefix("--grove=") in Run.Groves.KINDS:
            grove_demo=arg.trim_prefix("--grove=")
        if arg.begins_with("--walls="):
            wall_floor=clampi(int(arg.trim_prefix("--walls=")),1,Run.LAST_FLOOR)
            direct=true
        if arg.begins_with("--build="): rehearsal=arg.trim_prefix("--build=")
        if arg.begins_with("--glyphs=") and arg.trim_prefix("--glyphs=") in pad.FAMILIES:
            pad.preference=arg.trim_prefix("--glyphs=")
        if arg.begins_with("--seed="):
            number=int(arg.trim_prefix("--seed="))
            seed_set=true
            direct=true
    if "--kin" in OS.get_cmdline_user_args() or "--story" in OS.get_cmdline_user_args() or "--forms" in OS.get_cmdline_user_args() or "--finale" in OS.get_cmdline_user_args() or "--ending" in OS.get_cmdline_user_args():
        direct=true
        intro_file=""
    pad_check="--pad-check" in OS.get_cmdline_user_args()
    intro=not intro_file.is_empty() and not FileAccess.file_exists(intro_file)
    direct=direct or pad_check or "--top" in OS.get_cmdline_user_args()
    # Practice links use their own file and localStorage slots.
    if rehearsal in Run.Abilities.BUILDS:
        start_rehearsal(rehearsal,overhead)
    elif grove_demo:
        direct=true
        intro=false
        start(number if seed_set else 1002,overhead)
    elif art_browser and art_browser.pixelDemo in ["walls","spikes"]:
        direct=true
        intro_file=""
        book.prefix="user://pixel-demo-"
        wall_floor=1 if art_browser.pixelDemo=="walls" else 3
        start_walls(4826)
    elif art_browser and art_browser.pixelDemo:
        intro_file=""
        book.prefix="user://pixel-demo-"
        var demo_seed=5100 if art_browser.pixelDemo=="coast" else 4826
        var demo=Run.new(cast,demo_seed,art_browser.pixelDemo in ["jump","market"])
        if art_browser.pixelDemo in ["final","crown"]:
            demo.depth=5
            demo.level=40
            demo.max_hp=11
            demo.forms=[0,1,2,3]
            demo.form=2
            demo.gear=range(Run.WEAPONS.size())
            demo.weapon=3
            demo.market.charges=[2,2]
            demo.market.selected=1
            demo.load_floor()
        book.begin(demo,"Easy")
        bind_game(demo)
        if art_browser.pixelDemo=="crown":
            var room=game.cave.champions[1]
            for foe in game.cave.foes:
                if foe.room==room and not foe.elite: foe.hp=0
            game.enter_room(room)
            game.pos=game.cave.footing(room,game.active.back().pos.x-120)
            game.safe_ground=game.pos
            cam=target_camera()
            opening=0
        elif art_browser.pixelDemo in ["boss","final"]:
            game.enter_room(Cavern.BOSS)
            opening=0
        elif art_browser.pixelDemo in ["climb","coast"]:
            # Both seeds have a shift shrine on the upper shelf.
            game.enter_room(1)
            game.pos=game.cave.shrines[1][1]
            game.safe_ground=game.pos
            cam=target_camera()
            opening=0
        elif game.top:
            # This practice seed has a horizontal hazard in the first branch.
            var jumping=art_browser.pixelDemo=="jump"
            var room=1 if jumping else game.cave.path[2]
            if not jumping: game.visited=game.cave.path.slice(0,3)
            for foe in game.cave.foes:
                if foe.room==room: foe.hp=0
            game.enter_room(room)
            if jumping:
                var bed=game.cave.pools[room].back().rect
                game.pos=Vector2(bed.get_center().x,bed.position.y-3)
                game.face=Vector2.DOWN
            else:
                game.pos=game.market.position(game)-Vector2(30,0)
            game.safe_ground=game.pos
            cam=target_camera()
            opening=0
        else:
            var f=game.active[0]
            f.pos=Vector2(184,Cavern.FLOOR_Y)
            f.home=f.pos
            f.scale=1.0
            f.aim=Vector2.LEFT
            f.facing=-1
    elif direct:
        start(number,"--top" in OS.get_cmdline_user_args())
    else:
        fx.light.hide()
        fx.backdrop.hide()
        book.load_files()
        title.camp.load_data(book)
        title.settings.read(self)
    if pad_check:
        print("Pad check: ",Input.get_joy_name(pad.device) if pad.device>=0 else "waiting for controller")

func confirm_input(action):
    if pad_check and action not in verified:
        verified[action]=true
        print("Pad check: ",action)

func start(number,top):
    if grove_demo:
        var practice=Run.new(cast,number,top)
        practice.with_regions(true,true,true)
        practice.roll_forms()
        for room in practice.groves.sites:
            if practice.groves.sites[room].kind!=Run.Groves.KINDS.find(grove_demo): continue
            if room not in practice.cave.routes: break
            practice.enter_room(room)
            for f in practice.active: f.hp=0
            practice.groves.transfer(practice)
            practice.timeout=0
            bind_game(practice)
            return
    if wall_floor:
        start_walls(number)
        return
    var next=Run.new(cast,number,top)
    if "--finale" in OS.get_cmdline_user_args() or "--ending" in OS.get_cmdline_user_args():
        # Rehearse the last battle without reading or retiring a campaign.
        next.with_regions(true,true,true)
        next.roll_forms()
        next.forms=[0,1,2,3]
        next.gear=range(Run.WEAPONS.size())
        next.weapon=Run.Abilities.WAND
        next.level=12
        next.max_hp=12
        next.depth=Run.LAST_FLOOR
        next.load_floor()
        next.enter_room(Cavern.BOSS)
        next.awake=true
        Run.Combat.awaken(next.active[0],false)
        if "--ending" in OS.get_cmdline_user_args(): next.mode="won"
    elif "--story" in OS.get_cmdline_user_args():
        next.with_regions(true,true,true,true)
        next.roll_forms()
        for f in next.active: f.hp=0
        next.bag=[0,2,2,2]
        var site=Run.Lanterns.spot(next)
        next.pos=site
        for dx in [-22,22]:
            var at=site+Vector2(dx,0)
            if next.top and not next.cave.walkable(0,at): continue
            if not next.top and next.cave.footing(0,at.x)!=at: continue
            next.pos=at
            if Run.Lanterns.near(next): break
            next.pos=site
        next.safe_ground=next.pos
        next.bank=next.pos
        next.timeout=0
    elif "--kin" in OS.get_cmdline_user_args():
        # Isolated practice, with the normal door, reward and story rules.
        next.world.kin=true
        next.with_regions(true,true,true,true)
        next.roll_forms()
        next.forms=[0,1,2,3]
        next.change_form(next.active[0].kind)
        next.tell("{form} Change shape",1.8)
    elif "--forms" in OS.get_cmdline_user_args():
        # A direct launch never attaches the campaign save callbacks.
        next.with_regions(true,true,true)
        next.roll_forms()
        next.forms=[0,1,2,3]
        next.tell("Practice / Cycle forms",2.0)
    elif "--groves" in OS.get_cmdline_user_args():
        var extra="--lanterns" in OS.get_cmdline_user_args()
        next.with_regions(true,true,extra or "--shuffle-start" in OS.get_cmdline_user_args(),extra)
        next.roll_forms()
    elif "--districts" in OS.get_cmdline_user_args(): next.with_regions(true)
    elif "--regions" in OS.get_cmdline_user_args(): next.with_regions()
    elif "--routes" in OS.get_cmdline_user_args(): next.with_routes()
    if not next.skills.training and next.checkpoint!=Cavern.BOSS: next.skills.begin_run()
    bind_game(next)
    if direct and next.districts and "--lesson" in OS.get_cmdline_user_args():
        intro=false
        var room=next.cave.west.spring
        next.enter_room(room)
        for f in next.active: f.hp=0
        next.pos=next.cave.shrines[room][0]
        next.safe_ground=next.pos
        next.bank=next.pos
        next.timeout=0
        cam=target_camera()
        opening=0

func start_walls(number):
    var next=Run.new(cast,number,false)
    next.depth=wall_floor
    next.with_regions(true,true,true)
    next.roll_forms()
    var c=next.cave
    var room=c.ascent
    for f in c.foes:
        if f.room==room: f.hp=0
    next.enter_room(room)
    var shelf=c.ladders[room].back()
    next.pos=Vector2(c.shafts[room].front().get_center().x,shelf.position.y)
    next.safe_ground=next.pos
    next.bank=next.pos
    next.timeout=0
    intro=false
    bind_game(next)
    opening=0

func start_rehearsal(style,overhead):
    direct=true
    intro_file=""
    intro=false
    rehearsal=style
    var duel=Run.new(cast,4832,overhead)
    Run.Abilities.equip(duel,style)
    bind_game(duel)
    duel.enter_room(Cavern.BOSS)
    opening=0
    duel.tell(Run.WEAPONS[duel.weapon].name+" + "+duel.market.NAMES[2+duel.market.selected],2.0)

func fresh_seed():
    var seen={}
    for record in book.journal: seen[record.seed]=true
    # Avoid another portal into the same biome when unused seeds allow it.
    var previous=-1
    var layout=-1
    if book.journal:
        var last=book.journal.front()
        var shuffled=last.get("generator") in book.FloorIds.MIXED
        previous=Cavern.Regions.deal(last.seed,1,shuffled)[0]
        if shuffled: layout=Cavern.entrance_for(last.seed)
    var number=randi_range(1000,9999)
    var fallback=-1
    for i in range(9000):
        if number not in seen:
            if Cavern.entrance_for(number)!=layout and Cavern.Regions.deal(number,1,true)[0]!=previous:
                return number
            if fallback<0: fallback=number
        number=1000+(number-999)%9000
    return fallback if fallback>=0 else number

func new_run(difficulty):
    var next=Run.new(cast,fresh_seed(),false)
    next.world.kin=true
    next.with_regions(true,true,true,true)
    next.roll_forms()
    book.begin(next,difficulty)
    bind_game(next)

func resume_run():
    if book.slot: bind_game(book.restore(cast))

func bind_game(next):
    ending.time=0
    title.settings.reconnect=""
    title.page=""
    if not direct: input_lock=.25
    sampled=false
    opening=0
    loss_time=0
    score.silence()
    game=next
    guard_span=0.0
    atlas.refresh(game,true)
    if not direct:
        game.story_changed.connect(story_progress)
        game.guardian_defeated.connect(save_guardian)
        game.dissolved.connect(on_loss)
        game.completed.connect(on_victory)
        if not (art_browser and art_browser.pixelDemo): title.camp.begin(book,game)
        intro=not intro_file.is_empty() and title.settings.basics and can_teach()
    game.sound.connect(play_cue)
    game.room_entered.connect(arrive)
    game.mechanism_changed.connect(grove_progress)
    game.creature.connect(score.actor)
    if intro: begin_intro()
    motion.enter(game.active)
    scenery.compose(game)
    fx.lights.enter(game)
    refresh_floor()
    cam=target_camera()
    queue_redraw()

func begin_intro():
    intro=true
    practiced.clear()
    intro_delay=0
    # Let a new player practice movement before waking the first foe.
    game.practicing=not game.awake and not game.room_clear()

func finish_intro():
    intro=false
    game.practicing=false
    if not intro_file.is_empty():
        title.settings.basics=false
        title.settings.save(self)
        var flag=FileAccess.open(intro_file,FileAccess.WRITE)
        if flag:
            flag.store_string("done")
            flag.close()

func intro_action():
    if not intro or intro_delay>0: return ""
    for action in ["move","dash" if game.top else "jump","attack"]:
        if not practiced.has(action): return action
    return ""

func update_intro(dt):
    if not can_teach():
        finish_intro()
        return
    intro_delay=maxf(0,intro_delay-dt)
    var before=practiced.size()
    if game.moving: practiced.move=true
    if game.top and game.dash>0: practiced.dash=true
    if not game.top and game.jump_time>=0: practiced.jump=true
    if game.strike>=0: practiced.attack=true
    if practiced.has("move") and practiced.has("dash" if game.top else "jump") and practiced.has("attack"): finish_intro()
    elif practiced.size()!=before: intro_delay=.28

func can_teach():
    return game.depth==1 and game.checkpoint==0 and not game.room_clear() and game.pos.x<=350

func save_guardian():
    book.boundary(game)

func on_loss():
    loss_action=book.lose(game)
    title.camp.record(book,game,"death")

func on_victory():
    book.retire()
    title.camp.record(book,game,"win")

func story_progress(_payout):
    book.boundary(game)
    title.camp.record(book,game)

func grove_progress():
    score.grove(game)
    if not direct: book.boundary(game)

func arrive():
    atlas.refresh(game)
    if not direct: book.boundary(game,game.shrine_index() if game.shift_cd>0 else -1)
    sampled=false
    motion.enter(game.active)
    scenery.compose(game)
    fx.lights.enter(game)
    refresh_floor()
    cam=target_camera()
    opening=REVEAL_TIME
    loss_time=0
    if not direct: title.camp.record(book,game)
    score.cue("door")

func play_cue(cue):
    if not direct and cue in ["absorb","feather"]:
        title.camp.record(book,game,"discovery")
    if cue=="loss":
        loss_time=0
        opening=0
    score.cue(cue)

func controller_changed(id,connected):
    if connected and pad.device<0:
        pad.select(id)
        if title.settings.reconnect: title.settings.reconnect="Controller ready / Resume when ready"
    elif not connected and pad.device==id:
        var active=pad.showing
        pad.select(-1)
        if active and not title.page and game.mode=="play" and not game.finale:
            game.mode="pause"
            title.settings.reconnect="Controller disconnected / Reconnect or use keys"
        for other in Input.get_connected_joypads():
            if other!=id: pad.select(other)
    queue_redraw()

func _input(event):
    if not title.page and game.mode=="atlas" and (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouse):
        atlas.pointer(event)
        queue_redraw()
        return
    var k=0
    if event is InputEventJoypadButton or event is InputEventJoypadMotion:
        var previous=pad.layout()
        k=pad.handle(event,"pool" if title.page=="pool" else "title" if title.page else game.mode)
        if previous!=pad.layout(): queue_redraw()
        if not k:
            if not title.page and game.mode in ["forge","shop"]: queue_redraw()
            return
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_F2:
            pad.preference=pad.FAMILIES[(pad.FAMILIES.find(pad.preference)+1)%pad.FAMILIES.size()]
            title.settings.save(self)
            queue_redraw()
            return
        pad.showing=false
        k=event.keycode
    else: return
    if not title.page and game.mode=="forge":
        k=Loadout.key(self,k)
        queue_redraw()
        if not k: return
    elif not title.page and k==KEY_X and game.mode=="play": pad.choice=1
    if pad_check and pad.showing: confirm_input(OS.get_keycode_string(k))
    if not title.page and game.mode!="atlas" and k==KEY_J:
        var vertical=axis(KEY_DOWN,KEY_S)-axis(KEY_UP,KEY_W)
        game.cut_buffer=vertical if vertical else pad.movement().y
    command(k)

func command(k):
    if k==KEY_G:
        fx.reduced=not fx.reduced
        queue_redraw()
        return
    if title.page:
        title.choose(self,k)
        queue_redraw()
        return
    if game.mode=="won" and k==KEY_ENTER:
        if not direct and input_lock>0: return
        if ending.skip(): return
        ending.time=0
        score.silence()
    if game.mode=="play" and k==KEY_H:
        title.settings.minimap=not title.settings.minimap
        title.settings.save(self)
        queue_redraw()
        return
    if game.mode=="atlas" and k!=KEY_M:
        atlas.command(game,k)
        queue_redraw()
        return
    if game.mode=="pause" and k==KEY_ENTER:
        atlas.open(game,touch.browser)
        if phone_field(): atlas.fit_phone(VIEW)
        queue_redraw()
        return
    if not direct and input_lock>0 and k in [KEY_ENTER,KEY_SPACE,KEY_X,KEY_ESCAPE]: return
    if not direct and game.mode in ["lost","won","pause"]:
        if k==KEY_N or (k==KEY_ENTER and game.mode=="lost" and not book.slot):
            score.silence()
            fx.light.hide()
            fx.backdrop.hide()
            title.home(book)
            queue_redraw()
            return
        if k==KEY_R or (game.mode=="lost" and k==KEY_ENTER):
            if book.slot: resume_run()
            return
        if game.mode=="won" and k==KEY_ENTER:
            var difficulty=book.journal[0].mode
            game.action(k)
            book.begin(game,difficulty)
            title.camp.begin(book,game)
            input_lock=.25
            return
    if game.mode=="pause" and k==KEY_O:
        title.settings.open(self,true)
        queue_redraw()
        return
    if game.mode=="pause" and k in [KEY_V,KEY_F6] and can_teach():
        if intro: finish_intro()
        else:
            title.settings.basics=true
            begin_intro()
        title.settings.reconnect=""
        game.mode="play"
    elif k==KEY_M:
        score.muted=not score.muted
        title.settings.save(self)
        if score.muted: score.silence()
    elif direct and k==KEY_R and game.mode in ["lost","won","pause"]:
        if rehearsal in Run.Abilities.BUILDS: start_rehearsal(rehearsal,game.top)
        else: start(game.world_seed,game.top)
    elif direct and k==KEY_N and game.mode in ["lost","won","pause"]:
        rehearsal=""
        start(randi_range(1000,9999),game.top)
    else:
        game.action(k)
        if game.mode=="play": title.settings.reconnect=""
        if game.mode=="shop" and k==KEY_ENTER: pad.choice=1
        if game.mode=="pause" and not direct and k in [KEY_P,KEY_ESCAPE]: title.camp.record(book,game)
    queue_redraw()

func axis(a,b):
    return int(Input.is_key_pressed(a) or Input.is_key_pressed(b))

func _physics_process(dt):
    if touch.browser:
        touch.read(self)
        touch.update(self)
    if title.page:
        if title.page=="settings": title.settings.poll(self)
        title.tick(dt,self)
        return
    input_lock=maxf(0,input_lock-dt)
    var move=Vector2(axis(KEY_RIGHT,KEY_D)-axis(KEY_LEFT,KEY_A),axis(KEY_DOWN,KEY_S)-axis(KEY_UP,KEY_W))
    game.walk_strength=touch.strength if move==Vector2.ZERO and touch.move!=Vector2.ZERO else 1.0
    if move==Vector2.ZERO: move=touch.move
    if move==Vector2.ZERO:
        move=pad.movement()
        if pad_check and move!=Vector2.ZERO: confirm_input("movement")
    var jump_held=Input.is_key_pressed(KEY_SPACE) or pad.jumping() or touch.held.has("jump")
    var dash_held=Input.is_key_pressed(KEY_SHIFT) or pad.dash_held or touch.held.has("dash")
    remember_tick()
    advance(move,Input.is_key_pressed(KEY_J) or pad.attacking() or touch.held.has("attack"),dt,jump_held,dash_held)

func resize_touch(size):
    VIEW=size
    if OS.has_feature("web"): get_window().content_scale_size=Vector2i(size)
    cover.mask.size=Vector2i(size)
    cover.previous.clear()
    fx.VIEW=size
    for layer in [fx.light,fx.backdrop]:
        layer.size=size
        layer.material.set_shader_parameter("view_size",size)
    if game:
        if game.mode=="atlas": atlas.fit_phone(size)
        cam=target_camera()
        previous_cam=cam
    queue_redraw()

func phone_field():
    return touch.browser and VIEW!=touch.SIZE

# Center short rooms, keeping both arena boundaries in view.
func camera_axis(focus,lo,hi,span):
    if hi-lo<=span: return (lo+hi-span)*.5
    return clampf(focus-span*.5,lo,hi-span)

func camera_focus():
    return game.pos

const SIDE_ROCK=2*Cavern.CELL

# Reveal the bedrock beyond the last walkable cell on both sides.
# The boss arena stays centered so both climbing walls remain in shot.
func side_camera_x(focus,room):
    if phone_field() and VIEW.x>VIEW.y:
        return camera_axis(focus,room.position.x-VIEW.x*.25,room.end.x+VIEW.x*.25,VIEW.x)
    var border=0 if game.checkpoint==Cavern.BOSS else SIDE_ROCK
    return camera_axis(focus,room.position.x-border,room.end.x+border,VIEW.x)

func target_camera():
    var focus=camera_focus()
    var room=game.cave.rooms[game.checkpoint]
    # Leave room beneath the actor for both thumbs, even near a wall.
    if phone_field():
        var portrait=VIEW.y>VIEW.x
        var middle=VIEW.y*(.43 if portrait else .48)
        var edge=VIEW.x*(.24 if not portrait else .09)
        if game.in_gallery(): room=game.cave.gallery
        if game.top:
            return Vector2(camera_axis(focus.x,room.position.x-edge,room.end.x+edge,VIEW.x),focus.y-middle)
        var x=side_camera_x(focus.x,room)
        if game.checkpoint==Cavern.BOSS: return Vector2(x,room.end.y-(middle+99 if portrait else VIEW.y-66))
        return Vector2(x,minf(focus.y-middle,room.end.y-middle-74))
    if game.groves and game.groves.inside:
        var center=game.groves.origin.y-VIEW.y*.5
        if game.top: return Vector2(camera_axis(focus.x,room.position.x,room.end.x,VIEW.x),center)
        return Vector2(side_camera_x(focus.x,room),center-54)
    if game.in_gallery():
        var hall=game.cave.gallery
        return Vector2(camera_axis(focus.x,hall.position.x-8,hall.end.x+8,VIEW.x),
            hall.get_center().y-VIEW.y*.5)
    if game.top:
        if game.checkpoint==game.cave.passage: room.end.y=game.cave.gallery.position.y-64
        return Vector2(camera_axis(focus.x,room.position.x-10,room.end.x+10,VIEW.x),
            camera_axis(focus.y-14,room.position.y-48,room.end.y+20,VIEW.y))
    var x=side_camera_x(focus.x,room)
    # The arena fits in one shot. Keep the floor and enemy tells in frame
    # even when a player chains kicks up to the roof.
    if game.checkpoint==Cavern.BOSS: return Vector2(x,room.end.y-VIEW.y+80)
    return Vector2(x,clampf(focus.y-VIEW.y*.48,room.position.y,room.end.y-VIEW.y+80))

func advance(move,attack,dt,jump_held=false,dash_held=false):
    score.update(game,dt)
    if game.mode=="lost" and loss_time<LOSS_TIME:
        loss_time=minf(LOSS_TIME,loss_time+dt)
        queue_redraw()
    if game.mode!="play": return
    opening=maxf(0,opening-dt)
    var before=game.elapsed
    var frame=Run.Frame.new(move,attack,jump_held,dash_held)
    game.world.tick([game],[frame],dt)
    if sampled and game.elapsed>before:
        for f in game.active: motion.track(f,game.elapsed,game.elapsed-before,game.top)
    if intro: update_intro(dt)
    cam=cam.lerp(target_camera(),minf(1,dt*10))
    queue_redraw()

func tile(p,column,y,h,tint=Color.WHITE):
    draw_texture_rect_region(scenery.kit.stone(art.tiles),Rect2(p,Vector2(16,h)),Rect2(column*16,y,16,h),tint)

func icon(i,p,scale_factor=1):
    draw_texture_rect_region(art.icons,Rect2(p.round(),Vector2(8,8)*scale_factor),Rect2(8*i,0,8,8))

func region_id():
    return game.cave.region(game.checkpoint)

func hue():
    return Color(Cavern.Regions.HUE[region_id()])

func draw_floor_cache():
    var p=-floor_layer.position-origin
    if phone_field():
        # The mobile camera can see past the cached rock around the room.
        var end=p+Vector2(floor_cache.size)
        if p.y>0: box(0,0,VIEW.x,p.y,"080e20")
        if end.y<VIEW.y: box(0,end.y,VIEW.x,VIEW.y-end.y,"080e20")
        if p.x>0: box(0,0,p.x,VIEW.y,"080e20")
        if end.x<VIEW.x: box(end.x,0,VIEW.x-end.x,VIEW.y,"080e20")
    draw_texture(floor_cache.get_texture(),p)

func side_view():
    var c=game.cave
    # Stone covers the roots and hook pivots, including during a swing.
    landscape()
    draw_floor_cache()
    shaft_art()
    for r in c.ladders[game.checkpoint]+c.terraces[game.checkpoint]:
        var p=r.position-origin
        if p.x>VIEW.x or p.x+r.size.x<0 or p.y>VIEW.y+5 or p.y< -120: continue
        if r in c.fragile.get(game.checkpoint,[]):
            brittle_shelf(p,int(r.size.x),game.world.crumbling.get(r,0.0))
            continue
        var first=maxi(0,floori(-p.x/16))
        var end=mini(int(r.size.x/16),ceili((VIEW.x-p.x)/16))
        for i in range(first,end):
            var q=p+Vector2(i*16,-5)
            if r.size.y<80:
                tile(q,i%4,64,32)
                if scenery.kit.motif>=0: scenery.kit.rim(self,q+Vector2(0,7),q.x+origin.x)
            else:
                tile(q,i%4,0,64)
                box(q.x,q.y+64,16,60,"0a1126")

        if first==0: scenery.end_tile(self,scenery.LIP,p-Vector2(0,5),1)
        if end==int(r.size.x/16): scenery.end_tile(self,scenery.LIP,p+Vector2(r.size.x,-5),-1)

    if game.checkpoint==0: spike_lane()
    if game.checkpoint in c.ridges:
        var route=c.ridges[game.checkpoint]
        if route.teeth.has_area(): metal_teeth(route.teeth,false)
        for hazard in route.hazards: thorn_patch(hazard)
        if game.checkpoint not in game.summit_loot:
            var q=route.perch-origin-Vector2(0,14+roundf(sin(visual_time*4)*2))
            glow(q,21,"ffcd65bb")
            icon(3,q-Vector2(4,4))
        if game.checkpoint not in game.wing_loot:
            var p=route.roost.position+Vector2(48,-15)-origin
            glow(p,33,"6be4ffb2")
            for j in range(3): icon(2+j,p+Vector2(j*10-14,roundf(sin(visual_time*2+j)*3)))
            icon(0,p-Vector2(4,10))

func brittle_shelf(p,w,age):
    var left=1.0-age/Cavern.CRUMBLE_TIME
    var gone=age-Cavern.CRUMBLE_TIME
    if gone>=0:
        # Only the two sockets remain solid-looking while the slab is gone.
        for x in [p.x,p.x+w-4]:
            box(x,p.y,4,3,"9b593e")
        if gone>Cavern.REFORM_TIME-.4:
            for x in range(0,w,5): box(p.x+x,p.y,2,1,GOLD)
    for j in range(0,w,8):
        var k=posmod(j/8*17,7)
        var x=p.x+j
        var y=p.y
        if gone>=0:
            if gone>.36: continue
            y+=roundf(gone*gone*(220+k*54))
            box(x+2,y,4,3,Color("b56a52",1-gone/.36))
            continue
        if left<.4: y+=roundf(sin(age*51+k))
        var h=6+k
        box(x,y-2,8,h+2,"311e36")
        box(x,y-1,7,h-2,"92444a")
        box(x+1,y,6,3,"d27446")
        box(x,y-2,8,2,"ffb953")
        box(x+2,y-2,4,1,"fff0aa")
        for n in range(4):
            box(x+3+(n+k)%2,y-2+n*2,1,2,"4a2541")
        if age>0:
            var t=fposmod(age*2+k*.29,1)
            box(x+4,y+h+roundf(t*t*24),2,2,Color("ffa454",1-t))
    if left>0 and age>0:
        box(p.x,p.y-5,w,2,INK)
        box(p.x,p.y-5,ceilf(w*left),2,GOLD if left>.4 else "ff564a")

func stone_rect(x,y,w,h,tint):
    floor_layer.draw_rect(Rect2(x,y,w,h),Color(tint))

# Each stone has a chipped face and a recessed mortar joint. The two
# edges of a single-tile column need independent highlights.
func rock_face(edge,y,side,n):
    var seam=4+n%8
    var x=edge if side>0 else edge-1
    stone_rect(edge-1,y,2,16,"0a1729")
    for course in [0,1]:
        var start=0 if course==0 else seam
        var h=(seam if course==0 else 16-seam)-1
        var offset=(n+course)%3-1
        var lip=x+side*offset
        stone_rect(lip+mini(0,side*3),y+start,4,h,"1c3048")
        stone_rect(lip+mini(0,side),y+start+1,2,h-2,"354d63")
        stone_rect(lip+side,y+start,1,1,"526c81")
        if h>=5: stone_rect(lip,y+start+1,1,h-4,"577086")

func near_air(air,at,distance):
    var dx=Vector2i(distance,0)
    var dy=Vector2i(0,distance)
    return air.has(at+dx) or air.has(at-dx) or air.has(at+dy) or air.has(at-dy)

func rock_end(edge,y,side,above,below):
    if above: scenery.end_tile(floor_layer,scenery.LIP,Vector2(edge,y-5),side)
    if below: scenery.end_tile(floor_layer,scenery.UNDERCUT,Vector2(edge,y+10),side)

func floor_cells():
    if game.groves and game.groves.inside: return game.groves.terrain
    return game.cave.cells[game.checkpoint]

func draw_bedrock():
    var c=game.cave
    var room=game.checkpoint
    var air=floor_cells()
    var start=-floor_layer.position
    var end=start+Vector2(floor_cache.size)
    var tint=Color("829ac5").lerp(hue(),.57)
    for j in range(floori((start.y-Cavern.FLOOR_Y)/16),ceili((end.y-Cavern.FLOOR_Y)/16)):
        for i in range(floori(start.x/16),ceili(end.x/16)):
            var at=Vector2i(i,j)
            if at in air: continue
            var x=i*16
            var y=Cavern.FLOOR_Y+j*16
            var hash_id=posmod(i*17+j*53+i*j+game.world_seed,31)
            var above=air.has(at+Vector2i.UP)
            var below=air.has(at+Vector2i.DOWN)
            var left=air.has(at+Vector2i.LEFT)
            var right=air.has(at+Vector2i.RIGHT)
            var rim=above or below or left or right
            var near=rim or near_air(air,at,2)
            stone_rect(x,y,16,16,"080e20")
            if not near:
                # Break up the straight boundary between the last row of
                # textured stone and the dark interior of a thick wall.
                if hash_id%5 and near_air(air,at,3):
                    floor_layer.draw_texture_rect_region(art.tiles,Rect2(x,y,16,16),Rect2(hash_id%4*16,144,16,16),Color(tint,.13+.06*(hash_id%4)))
                continue
            var col=hash_id%4*16
            var layer=Rect2(col,144,16,16)
            var light=1.0 if rim else .35+.08*(hash_id%5)
            floor_layer.draw_texture_rect_region(art.tiles,Rect2(x,y,16,16),layer,Color(tint,light))
            if above:
                floor_layer.draw_texture_rect_region(scenery.kit.stone(art.tiles),Rect2(x,y-5,16,21),Rect2(col,0,16,21))
                if scenery.kit.motif>=0: scenery.kit.rim(floor_layer,Vector2(x,y+2),x)
            if below:
                var chip=hash_id%4
                stone_rect(x,y+13,16,3,"1b2c41")
                stone_rect(x+chip,y+14,11,2,"324960")
                stone_rect(x+chip+1,y+15,6,1,"52647e")
                if hash_id%3==0: stone_rect(x+chip+2,y+16,5,1,"243450")
                if hash_id%3==1:
                    var src=scenery.cell(13,mini(16,10+hash_id%11))
                    floor_layer.draw_texture_rect_region(art.fragments,Rect2(Vector2(x+8-src.size.x*.5,y+13),src.size),src,tint)
                if hash_id%4==0:
                    for k in range(4):
                        stone_rect(x+3*k,y+13,2,5+posmod(hash_id*3+k*9,15),"295958")
                        stone_rect(x+3*k,y+13,2,3,"459486")
            if left:
                rock_face(x,y,1,hash_id)
                rock_end(x,y,1,above,below)
            if right:
                rock_face(x+16,y,-1,hash_id)
                rock_end(x+16,y,-1,above,below)
            if not rim and hash_id==7:
                for k in range(5): stone_rect(x+2*k,y+9-k,2,2,"354465")

    scenery.moss(floor_layer,game)
    if room==Cavern.BOSS: root_wall(c.arena_vines)
    for shaft in c.shafts.get(room,[]): root_wall(shaft)

# The thick roots and leaf shadows are part of the room texture. Only the
# tiny spores animate. Keep the bright edge on the actual gripping surface.
func root_wall(r):
    var pick=RandomNumberGenerator.new()
    pick.seed=game.world_seed*71+game.checkpoint*47+game.depth
    for side in [-1,1]:
        var edge=int(r.position.x if side<0 else r.end.x)
        var phase=pick.randf_range(0,TAU)
        for j in range(0,int(r.size.y),2):
            var y=int(r.position.y)+j
            var twist=sin(j*.13+phase)+sin(j*.043)*.7
            var taper=clampf(minf(j+2,r.size.y-j)/12.0,0,1)
            var depth=roundi((8+twist*3)*taper)
            stone_rect(edge+mini(0,side*(depth+4))-1,y,depth+6,2,"0b2633")
            stone_rect(edge+mini(0,side*depth)-1,y,depth+2,2,"164943")
            var bud=edge+side*pick.randi_range(-2,1)
            stone_rect(bud-1,y,3,2,"3d9464")
            for strand in [-1,1]:
                var x=edge+side*roundi(5+strand*twist*3*taper)
                stone_rect(x-2,y,5,2,"0b302e")
                stone_rect(x-1,y,3,2,"3e8350" if strand==1 else "25695a")
                stone_rect(x-side,y,1,2,"91bf63" if strand==1 else "55b288")
        var y=int(r.position.y)+12
        while y<r.end.y-9:
            var length=pick.randi_range(7,15)
            var tilt=pick.randi_range(-5,6)
            # A spray of pointed leaves curls out across the rock face.
            for k in range(length):
                var x=edge+side*(k+2)
                var v=y+roundi(tilt*k/float(length)+sin(k*PI/length)*3)
                var h=roundi(3*sin(k*PI/length))
                stone_rect(x,v-h,1,h*2+3,"0b2b34")
                stone_rect(x,v-h,1,h+1,"48a864")
                stone_rect(x,v+1,1,h,"216750")
                stone_rect(x,v-h,1,1,"9bd769" if k<length*.65 else "62b16b")
            # Let separate leaves hang at different heights along the lip.
            var tip=y+pick.randi_range(-4,7)
            var spread=pick.randi_range(3,7)
            for k in range(spread):
                var x=edge-side*k
                var v=tip+roundi(float(k*k)/spread)
                var h=roundi(2*sin(k*PI/spread))
                stone_rect(x,v-h,1,3+2*h,"0b3539")
                stone_rect(x,v-h,1,1+h,"71c969")
                stone_rect(x,v+1,1,1+h,"2c9263")
            if pick.randi_range(0,3)==0:
                stone_rect(edge-1,y+2,3,3,"f2b95b")
                stone_rect(edge,y+2,1,2,"ffef9e")
            y+=pick.randi_range(12,23)
        scenery.end_tile(floor_layer,scenery.CROWN,Vector2(edge,r.position.y-7),side)
        scenery.end_tile(floor_layer,scenery.TENDRIL,Vector2(edge,r.end.y-5),side)

func thorn_patch(hazard):
    var rect=hazard.rect
    if hazard.has("side"):
        var base=rect.get_center()-origin
        if not Rect2(-16,-16,672,392).has_point(base): return
        var side=hazard.side
        var anchor=base+Vector2(side*rect.size.x/2,-side*rect.size.y/2)
        draw_set_transform(anchor,side*PI/2)
        box(0,-3,rect.size.y,5,"581f45")
        for j in range(0,int(rect.size.y),8):
            for y in range(int(rect.size.x)):
                var radius=3-floori(y/3.0)
                box(j+4-radius,y,radius*2+1,1,"a12149")
                box(j+4-radius,y,radius+1,1,"ff555a")
                box(j+4-radius,y,1,1,"ffe2ac")
        draw_set_transform(Vector2.ZERO)
        glow(base,22,"ff376463")
        return
    var root=rect.position-origin
    if not hazard.down: root.y+=rect.size.y
    if root.x< -60 or root.x>660 or root.y< -36 or root.y>396: return
    var dy=1 if hazard.down else -1
    draw_set_transform(root,0,Vector2(1,dy))
    var w=int(rect.size.x)
    var variation=posmod(int(rect.position.x/16)+int(rect.position.y/16)*5,6) if game.top else 0
    if hazard.vine:
        # Broken leaf clusters and hooked thorns distinguish briars from facets.
        for x in range(w):
            var y=roundi(rect.size.y*.33+sin(x*.34)*2+cos(x*.55)*2)
            box(x,0,1,y+3,"241b34")
            box(x,y-3,1,5,"7b2a49")
            box(x,y,1,2,"db4764")
        for x in range(4,w,8):
            var bend=1 if (x/8+variation)%2==0 else -1
            var h=int(rect.size.y)-[1,5,0,3,6,2][(x/8+variation)%6]
            for y in range(h):
                var t=float(y)/h
                var u=x+roundi(bend*(sin(t*PI)*3-t*2))
                var r=roundi(3*(1-t*t))
                box(u-r,y,r*2+1,1,"881d45" if t<.87 else "ffd898")
                if r>0: box(u-r,y,r+1,1,"ff5860" if t<.7 else "ff976e")
                if r>1 and y%8==4:
                    for k in range(4): box(u+bend*(k+2),y+k,2,4-k,"ff8471")
            for k in range(6):
                var u=x-bend*k
                box(u,k+1,2,3+k%3,"25463b")
                box(u,k+2,1,2,"72ab51")
                box(x+bend*k,6-k,1,3,"47814c")
            box(x-2,1,4,2,"bfd15c")
    else:
        for x in range(4,w,8):
            var h=int(rect.size.y)-((x/8+variation)%3)*3
            for y in range(h):
                var radius=ceili((h-y)*4.0/h)
                var u=x+roundf(sin(x)*y*.09)
                box(u-radius,y,radius+1,1,"ef4778")
                box(u+1,y,radius,1,"7b2357")
                box(u-radius,y,1,1,"ffaeae")
            box(x-3,1,6,3,"5b2961")
    draw_set_transform(Vector2.ZERO)
    glow(root+Vector2(w/2,dy*8),26,"ff37643d")

func spike_lane():
    var left=Cavern.SPIKE_X-origin.x
    var right=game.cave.spike_end-origin.x
    var base=Cavern.FLOOR_Y-origin.y
    if left>VIEW.x+78: return
    var secured=game.spike_reward
    var tone=AQUA if secured else GOLD
    metal_teeth(Rect2(Cavern.SPIKE_X,Cavern.SPIKE_TIP,game.cave.spike_end-Cavern.SPIKE_X,18),secured)
    var cache=Vector2(right+54,base-12)
    glow(cache,44,"79ffe747" if secured else "ffc34865")
    box(cache.x-13,base-6,27,5,"283049")
    box(cache.x-11,base-7,23,2,tone)
    if not secured:
        for i in range(3):
            icon(i+2,cache+Vector2(12*i-16,-12+sin(game.elapsed*4+i)*3))
        icon(6,cache-Vector2(4,29))

func metal_teeth(rect,secured):
    var base=rect.end.y-origin.y
    if base<0 or base>VIEW.y+18: return
    var x0=rect.position.x-origin.x
    box(x0,base-4,rect.size.x,7,"1e253e")
    box(x0,base-4,rect.size.x,1,"82eab9" if secured else "b9d2ed")
    for j in range(0,int(rect.size.x),16):
        var x=x0+j
        if x< -16 or x>VIEW.x: continue
        box(x+6,base-2,3,3,GOLD)
        if secured: continue
        for center in [x+4,x+12]:
            for k in range(4):
                var y=base-18+k*4
                box(center-k,y,1+k*2,4,"556688")
                box(center-k,y,k+1,4,"bdddf3")
                box(center-k,y,1,4,IVORY)
            if posmod(int(visual_time*11)+j/8,23)==0:
                box(center-3,base-12,7,1,IVORY)
                box(center,base-15,1,7,IVORY)

# Bake tiles and contact shadows into one texture per room entry.
func refresh_floor():
    var room=game.cave.rooms[game.checkpoint]
    var margin=((VIEW-room.size)*.5).max(Vector2(10,48))+Vector2(SIDE_ROCK,48)
    var bounds=room.grow_individual(margin.x,margin.y,margin.x,margin.y)
    floor_cache.size=Vector2i(bounds.size.ceil())
    floor_layer.position=-bounds.position
    floor_layer.queue_redraw()
    floor_cache.render_target_update_mode=SubViewport.UPDATE_ONCE

func draw_floor():
    if not game: return
    if not game.top:
        draw_bedrock()
        return
    var cells=floor_cells()
    var bounds=Rect2(-floor_layer.position,Vector2(floor_cache.size))
    var first=Vector2i((bounds.position/16).floor())
    var last=Vector2i((bounds.end/16).ceil())
    var tint=Color.WHITE.lerp(hue(),.72)

    for j in range(first.y,last.y):
        for i in range(first.x,last.x):
            var at=Vector2i(i,j)
            var p=Vector2(at*16)
            var dst=Rect2(p,Vector2(16,16))
            if at in cells:
                floor_layer.draw_texture_rect_region(art.tiles,dst,Rect2(cells[at]*16,96,16,16),tint)
                if not cells.has(at+Vector2i.UP):
                    floor_layer.draw_texture_rect(art.light,Rect2(p-Vector2(38,46),Vector2(92,92)),false,Color("06091c58"))
                    floor_layer.draw_rect(Rect2(p.x,p.y,16,4),Color("080e224f"))
                if not cells.has(at+Vector2i.LEFT): floor_layer.draw_rect(Rect2(p.x,p.y,3,16),Color("11162e70"))
                if not cells.has(at+Vector2i.RIGHT): floor_layer.draw_rect(Rect2(p.x+13,p.y,3,16),Color("11162e70"))
                if not cells.has(at+Vector2i.DOWN): floor_layer.draw_rect(Rect2(p.x,p.y+13,16,3),Color("11162e70"))
            else:
                var column=posmod(i+j*7,4)
                var row=144
                var color=Color.WHITE
                if cells.has(at+Vector2i.DOWN): row=128
                elif cells.has(at+Vector2i.DOWN*2): row=112
                elif not (cells.has(at+Vector2i.UP) or cells.has(at+Vector2i.LEFT) or cells.has(at+Vector2i.RIGHT)):
                    color=Color("51597280")
                var texture=scenery.kit.stone(art.tiles) if row in [112,128] else art.tiles
                floor_layer.draw_texture_rect_region(texture,dst,Rect2(column*16,row,16,16),color)
                if row==128:
                    floor_layer.draw_rect(Rect2(p.x,p.y+14,16,2),Color("0d1728"))
                    if scenery.kit.motif>=0: scenery.kit.rim(floor_layer,p+Vector2(0,5),p.x)
                var above=cells.has(at+Vector2i.UP)
                if above or row==128:
                    if cells.has(at+Vector2i.LEFT): rock_end(p.x,p.y,1,above,row==128)
                    if cells.has(at+Vector2i.RIGHT): rock_end(p.x+16,p.y,-1,above,row==128)

    scenery.moss(floor_layer,game)

func overhead():
    draw_floor_cache()
    if game.in_gallery():
        var r=game.cave.gallery
        var edge=r.position-origin
        for i in range(0,int(r.size.x),8):
            var h=posmod(i*5+i/8*7+game.world_seed,13)+3
            box(edge.x+i,edge.y-5,8,4,"24445b")
            box(edge.x+i,edge.y-5,6,1,"5ba499")
            box(edge.x+i,edge.y-3,2,h,"226365")
            box(edge.x+i,edge.y-4+h,2,2,"7cddb1")
            box(edge.x+i,edge.y+r.size.y,8,2,"305261")
        # Plant the quiet corners without obscuring a takeoff or a landing.
        for corner in [edge,edge+Vector2(r.size.x-32,0)]:
            for low in [false,true]:
                var at=corner+Vector2(0,125 if low else -8)
                var id=posmod(game.world_seed+game.depth+int(low)+int(corner.x),4)
                var src=scenery.cell(id,32)
                paint_prop(art.fragments,Rect2(at,Vector2(32,32)),src,at.y+32,Color("aacbd4"))
        for i in range(0,int(r.size.x),112):
            var point=edge+Vector2(i+38,4)
            if i+38>r.size.x-12: break
            box(point.x-3,point.y-22,7,16,"261933")
            box(point.x-2,point.y-22,5,12,"ae6a46")
            box(point.x-1,point.y-19,3,6,"ffdf81")
            box(point.x-5,point.y-21,11,2,"df9555")
            box(point.x-4,point.y-12,9,2,"f99b52")
            box(point.x-1,point.y-8,3,3,GOLD)
            glow(point,64,"ffaf564a")
            for j in range(7):
                var age=fposmod(visual_time*.37+j*.16,1)
                box(point.x+sin(i+j*6+age)*14,point.y-age*30,2,2,Color(1,.75,.4,1-age))
        return
    if scenery.spring.is_finite(): fx.spring(self,scenery.spring-origin,game.elapsed)
    var tint=Cavern.Regions.HUE[region_id()]+"42"
    glow(Cavern.CENTER-origin,154,tint)
    if game.checkpoint in [0,Cavern.BOSS]: draw_texture(art.seal,Cavern.CENTER-origin-Vector2(48,48))
    else:
        # Broken stepping stones follow the bends instead of marking a
        # straight crossing through the rock.
        for bend in game.cave.banks[game.checkpoint].slice(1,-1):
            if absf(bend.x-origin.x-VIEW.x*.5)>VIEW.x*.5+40: continue
            for j in range(-1,2):
                var x=bend.x+j*26
                var phase=int(x)+game.world_seed+game.checkpoint
                var y=game.cave.lane_y(game.checkpoint,x)+sin(phase)*13
                var p=Vector2(x,y).round()-origin
                var w=6+posmod(phase,7)
                box(p.x-w,p.y-4,w*2,9,"16213e8a")
                box(p.x-w+2,p.y-6,w*2-4,9,"495c7559")
                box(p.x-w+4,p.y-6,w,1,"76b5b26e")


func shrine_art(p,ready,amber=false):
    if p.x< -32 or p.x>VIEW.x+32 or p.y< -10 or p.y>VIEW.y+56: return
    var pulse=sin(visual_time*3)
    var hue=(GOLD if amber else "e2acff") if ready else "877caa"
    var shade=("c46332" if amber else "9148ee") if ready else "47385e"
    var shine=IVORY if ready else "9484a5"
    var ink="201937"
    var q=p-Vector2(0,31+roundf(pulse*2))
    glow(q,42+pulse*4,("ffaf3987" if amber else "b657ff87") if ready else "603fa540")
    # In profile the bottom pixel sits just above the ledge's front face.
    var center=p.round()-Vector2(0,0 if game.top else 5)
    for y in range(-4,5):
        var w=[13,13,12,10,6][abs(y)]
        box(center.x-w-1,center.y+y,2*w+3,1,ink)
        box(center.x-w,center.y+y,2*w+1,1,hue)
        if abs(y)<4:
            var inner=[11,11,10,6][abs(y)]
            box(center.x-inner,center.y+y,2*inner+1,1,ink)
        if abs(y)<2:
            var core=8-abs(y)*2
            box(center.x-core,center.y+y,2*core+1,1,shade)
    box(center.x-4,center.y,9,1,shine)
    for i in 4:
        var angle=visual_time*1.8+i*PI*.5
        var orbit=Vector2(cos(angle)*13,sin(angle)*4).round()
        var a=center+orbit
        box(a.x-1,a.y,3,1,shine)
        var b=q+orbit+Vector2(0,6)
        box(b.x-1,b.y-3,3,7,shade)
        box(b.x-2,b.y-1,5,3,hue)
        box(b.x,b.y-2,1,5,shine)
    for y in range(-11,12):
        var w=roundi((11-abs(y))*.75)
        box(q.x-w-1,q.y+y,2*w+3,1,ink)
        box(q.x-w,q.y+y,w+1,1,hue)
        box(q.x+1,q.y+y,w,1,shade)
    box(q.x,q.y-7,1,15,shine)
    box(q.x-1,q.y-4,3,9,shine)
    box(q.x-2,q.y-2,5,5,shine)
    box(q.x-3,q.y,7,1,shine)
    if ready:
        for j in range(7):
            var age=fposmod(visual_time*.49+j*.39,1)
            box(q.x+sin(3*age+9*j)*17,q.y+26-age*46,1,2,Color(Color(hue),sin(age*PI)))

func shaft_art():
    var c=game.cave
    var room=game.checkpoint
    if room==Cavern.BOSS: shaft_glow(c.arena_vines)
    for shaft in c.shafts.get(room,[]): shaft_glow(shaft)

func shaft_glow(r):
    if origin.x>r.end.x+24: return
    for side in [-1,1]:
        var x=r.get_center().x+side*r.size.x*.5-origin.x
        for k in range(6):
            var age=fposmod(visual_time*.42+k*.32+side*.24,1)
            box(x-side*(6+4*sin(k+age*3)),r.end.y-origin.y-age*r.size.y,1,2,Color(.46,1,.76,sin(age*PI)))
        glow(Vector2(x,r.end.y-origin.y),22,"64f6a452")

func pool_art(pool):
    var r=pool.rect
    if not Rect2(origin,VIEW).grow(32).intersects(r): return
    if pool.kind>=Cavern.SPIKES:
        # Build a bed from small tufts so thorns still point up in a vertical row.
        for y in range(r.position.y,r.end.y,16):
            for x in range(r.position.x,r.end.x,16):
                var cell=Rect2(x,y,16,16)
                if pool.kind==Cavern.SPIKES: metal_teeth(cell,false)
                else: thorn_patch({rect=cell,down=false,vine=pool.kind==Cavern.BRIARS})
        return
    if r.size.y>r.size.x:
        draw_set_transform(r.position-origin+Vector2(r.size.x,0),PI/2,Vector2(1,.8))
        liquid(Vector2.ZERO,int(r.size.y),pool.kind)
        draw_set_transform(Vector2.ZERO)
    else: liquid(r.position-origin,int(r.size.x),pool.kind)

func liquid(p,w,kind):
    var edge=["9087d8","cbec65","ffcf65"][kind]
    var core=["090d20","497126","bd322e"][kind]
    var lit=["302950","88be32","ff6c24"][kind]
    var tick=floori(visual_time*8)
    # Cracked banks, with a dark lip above the liquid and a bright near edge.
    box(p.x-2,p.y-2,w+4,24,"0a0c1d")
    for j in range(-4,w+4,4):
        var tooth=posmod(j*11+j*j/8,6)
        var x=p.x+j
        for side in [-1,1]:
            var y=p.y+10+side*(12+tooth)
            box(x,y-2,4,5,"111527")
            box(x,y-1,3,3,"34405a")
            box(x,y-1,3,1,"5b5f74")
    for j in range(0,w,4):
        var seed_px=posmod(j*13+j*j/4,7)
        var x=p.x+j
        box(x,p.y-3-seed_px%3,4,6,"3a3555")
        box(x,p.y-2-seed_px%3,4,1,edge)
        box(x,p.y,4,20,core)
        box(x,p.y,4,2+seed_px,lit)
        box(x,p.y+19-seed_px%3,4,1+seed_px%3,edge)
        box(x,p.y+20,4,1+seed_px%3,"252036")
        if kind==Cavern.PIT:
            box(x,p.y+2,2,seed_px+3,"1e1b36")
            box(x,p.y+16+seed_px%3,4,2,"40385d")
        else:
            var wave=roundi(2*sin(j*.24+tick*.57))
            box(x,p.y+10+wave,4,2+seed_px%2,lit)
            if (seed_px+tick/3)%3==0: box(x,p.y+10+wave,4,1,edge)
            if kind==Cavern.LAVA:
                var level=posmod(tick/2+j*3,11)
                box(x,p.y+5+wave,3,2,"802235")
                if level<6: box(x,p.y+14-wave,3,1,"ffde62")
            elif seed_px%3==0:
                box(x,p.y+6-wave,3,1,"d6ff81")
    for j in range(9):
        var age=fposmod(visual_time*(.48 if kind!=Cavern.LAVA else .97)+j*.31,1)
        var x=p.x+4+posmod(j*31,w-8)
        var y=p.y+14-age*(32 if kind else 11)
        if kind==Cavern.POISON:
            box(x-1,y,3,3,Color(.8,1,.4,1-age))
            box(x,y+1,1,1,core)
        else: box(x,y,1,2,Color(Color(edge),1-age))
    if kind:
        for j in range(12,w,24):
            glow(p+Vector2(j,9),26+2*sin(visual_time*4+j),Color(Color(lit),.32))

const EXIT_TINT={"new":"ffd363","visited":"91b4d7","fight":"ff816e",
    "locked":"d69aff","change":"73ffe2","amber":"ffab42"}

func exit_mark(p,state):
    var x=roundi(p.x)
    var y=roundi(p.y)
    var col=EXIT_TINT[state]
    box(x-4,y-5,9,11,INK)
    box(x-5,y-3,11,7,INK)
    match state:
        "new":
            for k in range(-4,5):
                var radius=[4,2,1,0,0][abs(k)]
                box(x-radius,y+k,2*radius+1,1,col)
            box(x-1,y-1,3,3,IVORY)
        "visited":
            for k in range(3): box(x-4+k,y+k,2,2,col)
            for k in range(6): box(x-2+k,y+2-k,2,2,col)
        "amber":
            for k in range(-4,5):
                var w=roundi((4-abs(k))*.8)
                box(x-w,y+k,2*w+1,1,col)
            box(x,y-2,1,5,INK)
        _:
            box(x-3,y-4,7,5,col)
            box(x-1,y-3,3,4,INK)
            if state=="change": box(x+1,y-2,4,3,INK)
            box(x-4,y-1,9,6,col)
            box(x,y,1,3,INK)

func doors():
    var g=game
    var c=g.cave
    for to in c.doors[g.checkpoint]:
        if g.in_gallery() and to!=c.beyond: continue
        var d=Vector2(c.grid[to]-c.grid[g.checkpoint])
        var p=g.door_position(to)-origin
        if g.checkpoint==Cavern.BOSS and not g.cleared: continue
        if p.y<0 or p.y>VIEW.y+64 or p.x< -28 or p.x>VIEW.x+28: continue
        var state=g.exit_state(g.checkpoint,to)
        var tint=EXIT_TINT[state]
        # Reuse the carved arch and inset a compass arrow on every exit.
        draw_texture_rect_region(art.fragments,Rect2(p.round()-Vector2(24,47),Vector2(48,48)),scenery.cell(16,48))
        var q=p-Vector2(0,16)
        glow(q,31,tint+"66")
        var n=Vector2(-d.y,d.x)
        draw_line(q-d*5,q+d*5,Color(tint),2)
        draw_polyline(PackedVector2Array([q+n*5,q+d*5,q-n*5]),Color(tint),2)
        var crest=p-Vector2(0,39)
        if state=="new": glow(crest,18+3*sin(visual_time*4),"ffc858ac")
        exit_mark(crest,state)
        if g.sealed(to):
            # The amber crystal matches the one on the high landing.
            for x in range(-9,10,6):
                box(q.x+x-1,q.y-10,4,23,"131427")
                box(q.x+x,q.y-10,1,23,"676078")
            for y in [-8,5]:
                box(q.x-12,q.y+y,25,3,"34263e")
                box(q.x-12,q.y+y,25,1,"ae765b")
            glow(q,27,"ffa8428f")
            for y in range(-8,9):
                var w=roundi((8-abs(y))*.65)
                box(q.x-w,q.y+y,w+1,1,GOLD)
                box(q.x+1,q.y+y,w,1,"c2643d")
            box(q.x,q.y-5,1,9,IVORY)
            continue
        if c.west and state!="fight" and absf(p.x-visual_pos.x+origin.x)<90:
            var hint=""
            if to==c.west.fork and g.checkpoint==0: hint="West fork"
            elif g.checkpoint==c.west.fork:
                if to in c.west.north: hint=c.west.prize(c.west.north)
                if to in c.west.south: hint=c.west.prize(c.west.south)
                if to in c.west.shortcut: hint=g.form_name(c.west.seal)
            if hint: label_at(crest.x,crest.y-17,hint,GOLD,1,true)
        if to in c.rivals and to not in g.visited:
            crown(crest-Vector2(13,0),GOLD)
        if to==Cavern.BOSS: icon(5,crest+Vector2(7,0))
        if not g.room_clear(): box(q.x-12,q.y+9,25,2,"ce5b54")
        elif g.required_form(to)>0:
            icon(g.required_form(to)+1,crest+Vector2(7,0))
            if g.blocked(to): box(q.x-12,q.y+9,25,2,"da7dff")

func current_room_mark(p):
    # Leave the center open for the market key or guardian.
    for dx in [-1,1]:
        for dy in [-1,1]:
            var x=p.x+dx*6-(1 if dx<0 else 0)
            var y=p.y+dy*6-(1 if dy<0 else 0)
            box(p.x+dx*5-2,y,5,2,AQUA)
            box(x,p.y+dy*5-2,2,5,AQUA)
            box(x,y,2,2,IVORY)

func minimap(paused=false):
    var next=atlas.next_exit(game)
    if not paused and not title.settings.minimap:
        exit_beacon(next,VIEW.x,0)
        return
    var c=game.cave
    var span=Vector2(c.dimensions-Vector2i.ONE)
    var offset=Vector2.ZERO
    if not paused:
        # Frame discovered rooms and their exit stubs instead of painting
        # the entire unexplored grid over a new player's first encounter.
        var bounds=Rect2(Vector2(c.grid[game.checkpoint]),Vector2.ZERO)
        for room in game.visited:
            for to in c.links[room]: bounds=bounds.expand(Vector2(c.grid[to]))
        offset=bounds.position
        span=bounds.size
    var fit=span.max(Vector2.ONE)
    var gap=Vector2(minf(34,88/fit.x),54/fit.y).floor() if paused else (Vector2(160,90)/fit).min(Vector2(20,18)).floor()
    # Keep the route clear of the equipment and map buttons. In a wide
    # viewport it fits beside the controls, otherwise tuck it beneath.
    var inset=Vector2.ZERO
    if not paused and phone_field():
        # A landscape tablet has its spell button directly below Pause.
        # Fit the map between the left belt and the two top-right buttons.
        var limit=Vector2(128,64)
        if VIEW.x>=620:
            inset=Vector2(-154,0)
        elif VIEW.x>=490 and VIEW.x>VIEW.y:
            inset=Vector2(-112,0)
            limit.x=clampf(VIEW.x-400,45,128)
        elif VIEW.y<550:
            # On compact tablets use the strip above Pause. Leave room
            # for the market caption below the rooms.
            limit.y=14 if game.market.room_for(c)==game.checkpoint else 26
        else:
            inset=Vector2(0,96)
        gap=(limit/fit).min(Vector2(18,16)).floor().max(Vector2.ONE)
    var size=span*gap+Vector2(17,17)
    var start=Vector2(566,122)-span*gap/2 if paused else Vector2(VIEW.x-4-size.x+8,14)+inset
    if not paused:
        box(start.x-8,start.y-8,size.x,size.y,"060b1cc9")
        for dx in [-8,size.x-9]:
            for dy in [-8,size.y-9]: box(start.x+dx,start.y+dy,1,1,"59718c")
    start-=offset*gap
    var here=start+Vector2(c.grid[game.checkpoint])*gap
    for i in game.visited:
        var p=start+Vector2(c.grid[i])*gap
        for j in c.links[i]:
            var dest=start+Vector2(c.grid[j])*gap
            if j in game.visited:
                if j<i: continue
                draw_line(p,dest,Color(INK),4)
                draw_line(p,dest,Color("7794b7"),2)
            elif i!=game.checkpoint or game.room_clear():
                var tip=p.lerp(dest,.58).round()
                var state=game.exit_state(i,j)
                draw_line(p,tip,Color(EXIT_TINT[state]),2)
                exit_mark(tip,state)
    if next in game.visited:
        var dest=start+Vector2(c.grid[next])*gap
        var q=here.lerp(dest,.26+.48*fposmod(game.elapsed*1.4,1)).round()
        box(q.x-2,q.y-2,5,5,INK)
        box(q.x-1,q.y-1,3,3,GOLD)
    for i in game.visited:
        var p=start+Vector2(c.grid[i])*gap
        box(p.x-4,p.y-3,9,7,INK)
        box(p.x-3,p.y-2,7,5,AQUA if i==game.checkpoint else "6989a8")
        if i==Cavern.BOSS: icon(5,p-Vector2(4,4))
        elif i==game.checkpoint: box(p.x-1,p.y-1,3,3,IVORY)
    var trader=game.market.room_for(c)
    if trader in game.visited:
        var place=start+Vector2(c.grid[trader])*gap
        box(place.x-4,place.y-4,9,8,INK)
        game.market.glyph(self,1,place.x-3,place.y-4)
        if not paused and trader==game.checkpoint:
            var text="Market" if game.room_clear() else "Market closed"
            if game.world.kin and game.room_clear(): text="Market / Forge"
            var width=maxf(size.x,text.length()*6+8)
            box(VIEW.x-4-width+inset.x,6+size.y+inset.y,width,12,"060b1cc9")
            label_at(VIEW.x-4-width*.5+inset.x,8+size.y+inset.y,text,GOLD,1,true)
            size.y+=12
    if c.west:
        for i in game.visited:
            var site=start+Vector2(c.grid[i])*gap
            if i==c.west.spring: icon(0,site-Vector2(4,4))
            elif i==c.west.challenge: icon(5,site-Vector2(4,4))
            elif i==c.west.outpost: game.market.glyph(self,1,site.x-3,site.y-4)
            elif i in c.west.prizes: game.market.glyph(self,2+c.west.prizes[i],site.x-3,site.y-4)
    current_room_mark(here)
    if not paused: exit_beacon(next,VIEW.x-size.x-16+inset.x,size.y+16+inset.y)

func exit_beacon(next,map_left,map_bottom):
    if next<0 or (game.groves and game.groves.inside): return
    # One small beacon on the way out of a cleared room, even if the arch
    # is a screen away. It also leads out of a completed dead end.
    var target=game.door_position(next)-origin-Vector2(0,39)
    if game.sealed(next):
        var index=0 if game.top else 2
        target=game.cave.shrines[game.checkpoint][index]-origin-Vector2(0,39)
    var tip=target.clamp(Vector2(10,10),VIEW-Vector2(10,12))
    if tip==target and next not in game.visited: return
    if tip==target: tip.x+=17
    if tip.x>map_left: tip.y=maxf(map_bottom,tip.y)
    if tip.x<42+game.max_hp*10: tip.y=maxf(43,tip.y)
    glow(tip,15,"ffc74b81")
    if next in game.visited:
        var lead=(target-visual_pos+origin).normalized()
        for i in range(3):
            var q=tip-lead*(i*5)
            box(q.x-2,q.y-2,5,5,INK)
            box(q.x-1,q.y-1,3,3,GOLD if int(game.elapsed*5+i)%3 else IVORY)
    else: exit_mark(tip,game.exit_state(game.checkpoint,next))

const MAP_KEY=[["here","You are here"],["market","Market"],["new","Unexplored"],
    ["visited","Visited"],["fight","Clear foes"],["locked","Form locked"],
    ["change","Change form"],["amber","Shift view"],["back","Way back"]]

func map_legend(x,y):
    for row in MAP_KEY:
        var tint=IVORY
        match row[0]:
            "here":
                current_room_mark(Vector2(x,y))
                tint=AQUA
            "market":
                game.market.glyph(self,1,x-3,y-4)
                tint=GOLD
            "back":
                for i in 3: box(x-5+4*i,y-1,3,3,GOLD)
                tint=GOLD
            _: exit_mark(Vector2(x,y),row[0])
        label_at(x+12,y-3,row[1],tint)
        y+=13

func pause_map():
    panel(510,69,112,222)
    label_at(566,77,"Map %d/%d"%[game.visited.size(),game.cave.grid.size()],AQUA,1,true)
    minimap(true)
    box(519,163,94,1,"324761")
    map_legend(524,175)

func landmark_variant(seed_number,depth,room,right):
    var roll=posmod(seed_number+room*7+depth,3)
    if room==0: roll=1+posmod(seed_number+depth,2)
    return (roll+1)%3 if right else roll

func paint_prop(texture,dest,src,base,tint=Color.WHITE):
    draw_texture_rect_region(texture,dest,src,tint)
    if game.top: cover.stamp(texture,dest,src,base)

# Plants share a horizontal strip. The willow wraps onto the next row.
# Stamp the nearest silhouette for overhead occlusion.
func sway_prop(texture,dest,src,base,tint,weight):
    var step=src.size.x
    var next=src
    next.position.x+=step
    if next.end.x>texture.get_width():
        next.position=Vector2(0,src.position.y+step)
    var tag=Color(8+step+minf(weight,.99),tint.r,tint.g,tint.b)
    draw_texture_rect_region(texture,dest,src,tag)
    if game.top: cover.stamp(texture,dest,next if weight>=.5 else src,base)

func landmark(p,style,variant,span=0):
    if span==0: span=80 if game.top else 112
    var scale_px=span/112.0
    var rect=Rect2(p.round()-Vector2(span/2,span),Vector2(span,span))
    var texture=art.landmarks if variant==0 else art.grotto
    var src=Rect2(style*112,maxi(0,variant-1)*112,112,112)
    var col=["ff8755","ae7bff","ffcc62","87f685"][style]
    var t=visual_time+(p.x+origin.x)*.07
    var key=variant*4+style
    if key>=4: col=["ff9758","e789ff","5fefff","ffb946","ff923b","87ecff","ffad40","ff77d8"][key-4]
    if span<112:
        var cell=scenery.cell(maxi(0,variant-1)*4+style,span,scenery.LARGE)
        var at=p.round()-Vector2(cell.size.x*.5,cell.size.y)
        paint_prop(art.relics,Rect2(at,cell.size),cell,p.y-2,Color("c1c6dd"))
    elif key==3 or (game.checkpoint==0 and style==3 and region_id() in [0,4,9,13,18]):
        var phase=0.0 if fx.reduced else pingpong(t*15,59.0)
        var frame=mini(58,floori(phase))
        sway_prop(art.willow,rect,Rect2(frame%8*112,frame/8*112,112,112),p.y-2,Color("c1c6dd"),phase-frame)
    else:
        paint_prop(texture,rect,src,p.y-2,Color("c1c6dd"))
    var strength=.5+.5*sin(t*2.5)
    glow(p-Vector2(0,span*.64),span*.57,Color(Color(col),.19+.14*strength))
    if key==6:
        for i in range(5):
            var age=fposmod(t*1.05+i*.40,1)
            var q=p+Vector2(-6+i,-43)*scale_px
            box(q.x,q.y,1,41*scale_px,Color(.36,.84,1,.23))
            box(q.x,q.y+age*32*scale_px,1,8*scale_px,Color(.66,.96,1,.58*sin(PI*age)))
    elif key in [5,8,10]:
        var spots={5:[Vector2(0,-47)],8:[Vector2(20,-63)],10:[Vector2(-17,-53),Vector2(19,-53)]}
        for spot in spots[key]:
            glow(p+spot*scale_px,13+strength*13,Color(Color(col),.4+strength*.55))
    for i in range(8):
        var age=fposmod(t*.26+i*.37,1)
        var q=p+Vector2(sin(i*47+age*2)*span*.33,-span*(.23+age*.69))
        if key==9: q=p+Vector2((i%3-1)*24,-span*(.25+age*.58))
        box(q.x,q.y,2,2,Color(Color(col),sin(age*PI)))
        if key in [7,9,11] and age>.38 and age<.62:
            box(q.x-1,q.y,4,1,IVORY)
            box(q.x,q.y-2,1,5,IVORY)

func gate_ready():
    return game.cleared

func prop(id,p):
    if id>=4:
        if p.x< -64 or p.x>VIEW.x+64 or p.y<0 or p.y>VIEW.y+120: return
        var right=p.x+origin.x>192
        var variant=landmark_variant(game.world_seed,game.depth,game.checkpoint,right)
        landmark(p,id-4,variant)
        return
    if p.x< -36 or p.x>VIEW.x+36 or p.y< -4 or p.y>VIEW.y+65: return
    if id==2:
        paint_prop(art.props,Rect2(p.round()-Vector2(31,60),Vector2(64,64)),Rect2(id*64,0,64,64),p.y)
    else:
        var row=16 if id==3 else 17+id
        paint_prop(art.fragments,Rect2(p.round()-Vector2(32,63),Vector2(64,64)),scenery.cell(row,64),p.y)
    if id==2:
        var t=game.elapsed*10+p.x+origin.x
        var q=p-Vector2(0,44)
        glow(q,62+int(sin(t)*4),"ff792e94")
        for j in range(5):
            var h=7+int(4*sin(t+j*14))
            box(q.x-5+2*j,q.y+4-h,3,h,"ff7026")
            box(q.x-4+2*j,q.y+4-h*.6,2,h*.6,"ffd664")
            box(q.x+sin(t+j)*6,q.y-fposmod(t+j*5,22),1,2,"ffbb51")
        box(q.x-2,q.y-1,5,5,"fff5ac")
    elif id==0: glow(p-Vector2(0,17),42,"2cbaff85")
    elif id==1: glow(p-Vector2(0,10),30,"ff71384f")
    elif id==3:
        if gate_ready():
            glow(p-Vector2(0,20),51,"4dfdebcc")
            for i in range(18):
                box(p.x+sin(i*7)*13,p.y-fposmod(game.elapsed*24+i*7,40),1,2,AQUA)
        else:
            icon(5,p-Vector2(4,24))

# One 16-frame wingbeat at 24 fps becomes 96 articulated samples at 144 Hz.
# Face and wing timing are independent of the six combat event frames.
func flight_frame(seconds):
    return posmod(floori(seconds*144.0+.00001),96)

func flight(skin,dir,p,action,frame,ratio,color,offset):
    if ratio>1.5: ratio=2.0
    var beat=flight_frame(visual_time+offset)
    var facing=0
    if game and game.top and absf(dir.y)>absf(dir.x): facing=2 if dir.y<0 else 1
    var mouth=0
    if action=="windup": mouth=clampi(int(frame),0,5)
    elif action=="strike": mouth=clampi(8-int(frame)*2,0,5)
    var eye=p-Vector2(0,(19.5+cos(beat*TAU/96.0)*1.4)*ratio)
    draw_set_transform(eye.round(),0,Vector2(-1 if dir.x<0 else 1,1)*ratio)
    var wing=Rect2(beat%16*64,(skin*6+floori(beat/16.0))*64,64,64)
    draw_texture_rect_region(art.flight,Rect2(-32,-32,64,64),wing,color)
    var head=Rect2((skin*6+mouth)*32,1536+facing*64,32,32)
    draw_texture_rect_region(art.flight,Rect2(-16,-16,32,32),head,color)
    draw_set_transform(Vector2.ZERO)

# A regional ally, rival and the local pack can all be on screen together.
func sheet_for(native):
    if native not in Cavern.RIVAL_SPECIES: return motion
    if not body_sheets.has(native): body_sheets[native]=Motion.new()
    var sheet=body_sheets[native]
    sheet.select_art(motion.style_c)
    return sheet

# Sprite actions use a six-frame timeline, even for denser idle sheets.
func idle_frame(kind):
    if kind in Run.NATIVE_FORMS: return Motion.idle_frame(visual_time,kind)
    var idle=cast[kind].actions.idle
    return visual_time*idle.fps*6.0/idle.frames

func sprite(kind,skin,dir,p,action,frame,ratio,tint,offset=0.0,sink=0.0):
    if kind in Run.NATIVE_FORMS:
        var native=Run.NATIVE_FORMS[kind]
        var pose=frame
        match action:
            "run": pose=Motion.RUN+posmod(floori(frame*Motion.RUN_HZ/12),Motion.WINDUP-Motion.RUN)
            "guard","windup": pose=Motion.once(Motion.WINDUP,Motion.STRIKE,frame/6)
            "strike","dive": pose=Motion.once(Motion.STRIKE,Motion.STAGGER,frame/6)
            "stagger": pose=Motion.once(Motion.STAGGER,Motion.DEATH,frame/6)
            "death": pose=Motion.once(Motion.DEATH,Motion.END,frame/6)
        var light=Motion.LIGHT.get(native,1.0)
        if tint.r==4: tint.b*=light
        else: tint*=Color(light,light,light)
        sheet_for(native).draw(self,native,pose,p,dir.x,ratio,tint,sink)
        return
    if kind==1 and action in ["idle","run","windup","strike"] and not (ratio is Vector2):
        flight(skin,dir,p,action,frame,ratio,tint,offset)
        return
    var m=cast[kind].actions[action]
    var facing="w" if dir.x<0 else "e"
    if game and game.top and absf(dir.y)>absf(dir.x): facing="n" if dir.y<0 else "s"
    var clip=m.clips[facing+str(skin)]
    var cell=Vector2(m.cell[0],m.cell[1])
    var pivot=Vector2(m.pivot[0],m.pivot[1])
    var src=Rect2(Pack.cell(m,clip,frame),cell)
    if sink>0:
        pivot.y=ceilf(pivot.y*(1-sink))
        cell.y=pivot.y
        src.size.y=pivot.y
    draw_set_transform(p.round(),0,Vector2(-1 if clip.flip else 1,1)*ratio)
    draw_texture_rect_region(Pack.texture(m,form_textures),Rect2(-pivot,cell),src,tint)
    draw_set_transform(Vector2.ZERO)

func shadow(p,r):
    draw_set_transform(p.round(),0,Vector2(1,.26))
    draw_circle(Vector2.ZERO,r,Color("060a1c99"))
    draw_set_transform(Vector2.ZERO)

# Six timing keys, each with 24 subframes. Each strip contains nine effects.
func effect_cell(row,frame):
    var pose=posmod(floori(frame*24+.00001),144)
    return Rect2(32*(pose%48),32*(row+9*floori(pose/48.0)),32,32)

func effect(row,p,frame,ratio=1.0,angle=0.0,tint=Color.WHITE):
    draw_set_transform(p.round(),angle,Vector2.ONE*ratio)
    draw_texture_rect_region(art.effects,Rect2(-16,-16,32,32),effect_cell(row,frame),tint)
    draw_set_transform(Vector2.ZERO)

const SHIELD_WIDTH=[1,4,7,7,7,7,7,7,7,6,6,5,4,3,1]
const SHIELD_SEAM=[0,0,1,1,0,0,-1,-1,0,1,1,0,0,0,0]

# The two halves share a zigzag seam. The opening animation uses the
# boss clock so an immediate damage number can't cancel the break.
func shield_mark(f,p):
    var broken=f.stun>0
    if broken and f.clock>=.5: return
    var t=f.clock*2 if broken else 0.0
    var pulse=clampf(f.feedback_time/.36,0,1) if f.feedback.is_empty() else 0.0
    var gap=roundi(1+8*t) if broken else 0
    var y=roundi(p.y-5*sin(t*PI)+6*t*t-2*pulse)
    var alpha=1.0-smoothstep(.25,1.0,t)
    var ink=Color(Color(INK),alpha)
    var rim=Color(AQUA if broken else "d4afff").lerp(Color.WHITE,pulse)
    var fill=Color("287778" if broken else "6835b3").lerp(Color("ffca68"),pulse)
    glow(p,15+9*pulse,Color(rim,(.3+.55*pulse)*alpha))
    for side in [-1,1]:
        var x=roundi(p.x)+side*gap
        var light=side<0
        var edge=Color(Color(IVORY) if light else rim,alpha)
        var plate=Color(fill.lightened(.18) if light else fill.darkened(.29),alpha)
        # Raised top edge, straight sides and a tapered point.
        for row in range(SHIELD_WIDTH.size()):
            var w=SHIELD_WIDTH[row]
            var seam=SHIELD_SEAM[row]
            var start=seam if light else seam+1
            var left=x-w if light else x+start
            var length=w+start if light else w-start+1
            box(left,y+row-7,length,1,ink)
            if row==0 or row==14: continue
            box(left+int(light),y+row-7,length-1,1,edge)
            if row>=4 and row<=11:
                box(left+3*int(light),y+row-7,length-3,1,plate)
    if not broken:
        for j in range(-3,4):
            var w=roundi((3-abs(j))*.66)
            box(p.x-w,y+j,2*w+1,1,IVORY)
    if broken or pulse>0:
        var glint=Color(Color(IVORY),alpha if broken else minf(1,pulse*3))
        var spread=gap if broken else roundi(5*(1-pulse))
        for side in [-1,1]:
            var x=p.x+side*(11+spread)
            box(x-1,y-3,3,1,glint)
            box(x,y-4,1,3,glint)

func digging(f,p,tint):
    var t=maxf(0,f.clock-game.elapsed+visual_time)
    var sink=smoothstep(0,Run.Travel.SINK,t)-smoothstep(Run.Travel.RISE,Run.Travel.SURFACE,t)
    if sink<1:
        if f.native>=0:
            var frame=motion.once(motion.WINDUP,motion.STRIKE,sink)
            motion.draw(self,f.native,frame,p,motion.face(f),f.scale,tint,sink)
        else:
            sprite(f.sprite,f.skin,f.aim,p,"windup",sink*5,f.scale,tint,0,sink)

func burrow_warning(f):
    var t=maxf(0,f.clock-game.elapsed+visual_time)
    if t<Run.Travel.RUMBLE or t>=Run.Travel.RISE: return
    var progress=(t-Run.Travel.RUMBLE)/(Run.Travel.RISE-Run.Travel.RUMBLE)
    fx.rupture(self,(f.destination-origin).round(),t,progress)

func blast_zone(f,inner,outer):
    var center=(f.mark-origin).round()
    var ring=inner>0
    var charging=f.state=="windup"
    var t=maxf(0,f.clock-game.elapsed+visual_time)
    var progress=t/f.wind if charging else t/.38
    var alpha=Combat.warning_alpha(progress) if charging else 1-smoothstep(.4,1,progress)
    var hot=Color(1,.36,.19,.28*alpha)
    if ring:
        draw_arc(center,(outer+inner)*.5,0,TAU,65,hot,outer-inner)
    else:
        draw_circle(center,outer,hot)
    for radius in ([inner,outer] if ring else [outer]):
        draw_arc(center,radius,0,TAU,65,Color(1,.53,.27,alpha),2)
    if not charging and not fx.reduced:
        AttackArt.eruption(self,center,inner,outer,progress,AttackArt.hue(f))
        return
    # Embers close over the dangerous band. The inner circle stays clear.
    for j in range(24 if ring else 12):
        var angle=j*TAU/(24 if ring else 12)+.35*progress
        var dir=Vector2.from_angle(angle)
        var q=center+dir*lerpf(outer,inner,progress if charging else 1-progress)
        if charging:
            box(q.x-1,q.y-1,3,3,Color(IVORY,alpha))
        else:
            effect(4,q,t*14,.8,angle+PI/2,Color(1,1,1,alpha))

func elite_mark(f,q):
    var color=AQUA if f.stun>0 else GOLD
    var left=q.x-19
    box(left-1,q.y,40,5,INK)
    box(left,q.y+1,38.0*f.hp/f.max_hp,3,color)
    for i in range(1,4): box(left+roundi(i*9.5),q.y+1,1,3,INK)
    crown(Vector2(left-8,q.y),color)
    if f.has("rival"):
        label_at(clampf(q.x,40,VIEW.x-40),q.y-18,f.rival,color,1,true)

func crown(q,color):
    var x=q.x
    glow(Vector2(x,q.y),13,"ff9b4269")
    box(x-6,q.y-5,13,10,INK)
    for side in [-1,0,1]:
        box(x+4*side-1,q.y-3,3,5,color)
        box(x+5*side,q.y-4,1,2,IVORY)
    box(x-5,q.y,11,3,color)
    box(x-1,q.y-1,3,2,INK)

# Offsets from the foot pivot to each collapsed guardian's head, facing right.
const DAZE_CENTER=[Vector2.ZERO,Vector2(8,-40),Vector2(19,-52),
    Vector2(-14,-56),Vector2(22,-42),Vector2(7,-45)]

func dazed_stars(f,p):
    var lag=maxf(0,game.elapsed-visual_time)
    var age=maxf(0,f.clock-lag)
    var left=f.stun+lag
    var amount=smoothstep(.13,motion.FALL_TIME,age)*smoothstep(.1,motion.RISE_TIME,left)
    if amount<=0: return
    var offset=DAZE_CENTER[f.guardian]
    var center=p+Vector2(offset.x*motion.face(f),offset.y-12*(1-amount))
    for i in 3:
        var angle=age*TAU*1.12+i*TAU/3
        var front=sin(angle)>0
        for j in range(3,0,-1):
            var a=angle-.19*j
            var tail=(center+Vector2(19*cos(a),6*sin(a))).round()
            box(tail.x,tail.y,2,1,Color("ffbd52",amount*(1-.23*j)))
        var q=(center+Vector2(19*cos(angle),6*sin(angle))).round()
        var r=5 if front else 4
        glow(q,14,Color("ffb640",amount*.65))
        for y in range(-r,r+1):
            var w=[r,2,1,0,0,0][abs(y)]
            box(q.x-w-1,q.y+y,2*w+3,1,Color(INK,amount))
            box(q.x-w,q.y+y,2*w+1,1,Color("ffcd49" if front else "ff9c33",amount))
        box(q.x-1,q.y-1,3,3,Color(IVORY,amount))

func monster(f):
    var p=(display_position(f)-origin).round()
    if f.pattern in Combat.BLASTS and f.state in ["windup","strike"]:
        if f.pattern!="Crown": blast_zone(f,0,Combat.BRAND_RADIUS)
        if f.pattern=="Crown": blast_zone(f,Combat.CROWN_INNER,Combat.CROWN_OUTER)
        if f.pattern=="Flare": blast_zone(f,Combat.FLARE_INNER,Combat.FLARE_OUTER)
    if p.x< -160 or p.x>VIEW.x+160 or p.y< -100 or p.y>VIEW.y+160: return
    var bound=Run.Kinship.bound(game,f)
    var tint=cover.tint(false,p.y,f.flash>.05,motion.LIGHT.get(f.native,1.0),bound)
    if bound and f.state!="burrow":
        var core=p-Vector2(0,14*f.scale)
        glow(core,28*f.scale,"9d40ff69")
        for i in 4:
            var t=fposmod(visual_time*.72+f.slot*.43+i*.25,1.0)
            var side=1 if i%2 else -1
            var x=core.x+side*(9+sin(t*5+i)*5)*f.scale
            var y=core.y+(12-31*t)*f.scale
            box(x,y,2,2,Color("df8aff",sin(PI*t)))
    if f.state=="burrow":
        digging(f,p,tint)
        return
    if not game.top:
        var floor_y=game.cave.ground_y(f.room,p.x+origin.x)-origin.y
        shadow(Vector2(p.x,floor_y),13*f.scale*clampf(1-(floor_y-p.y)/145,.4,1))
    var wind=f.state=="windup"
    # A hunter can stop away from its spawn. Use actual travel and the
    # interpolated clock so stationary creatures breathe between attacks.
    var move="run" if f.get("walking",false) else "idle"
    var clock=maxf(0,f.clock-game.elapsed+visual_time)
    var frame=idle_frame(f.sprite)+f.slot*1.25
    if move=="run": frame=maxf(0,visual_time-f.stride_start)*12
    match f.state:
        "jump":
            move="windup" if clock<Run.Travel.CROUCH else "run"
            frame=6*clock/Run.Travel.CROUCH if move=="windup" else (clock-Run.Travel.CROUCH)*12
        "windup":
            move="windup"
            frame=clock/maxf(f.wind,.001)*6
        "strike":
            move="strike"
            frame=1.5+4.5*clock/.38
        "open":
            move="stagger"
            frame=clock*8
    if game.top and f.native<0 and f.sprite==4: p.y+=roundf(sin(f.phase*.65)*3)
    if f.has("heart"):
        ending.boss(self,f,p)
    elif f.boss:
        var center=p-Vector2(0,24)
        if f.guardian==5 and f.stun<=0:
            var heat=Combat.phase(f)
            glow(center,62+heat*10,"ff5b2088")
            for i in range(heat*5):
                var t=fposmod(visual_time*1.25+i*.41,1)
                var x=center.x+sin(i*14.1+t)*35
                box(x,p.y-70*t,2,4-3*t,Color(1,.32+.5*t,.12,1-t))
        glow(center,69,(AQUA if f.stun>0 else "da91ff")+"6a")
        if f.stun<=0:
            effect(7,center,visual_time*10,2.2,0,Color("d69cffcf"))
    if wind: fx.warning(self,game,f,p,origin)
    var h=[0,34,25,32,36,30,37][f.sprite]*f.scale
    if f.has("heart"):
        h=92
    elif f.native>=0:
        var pose=motion.sample(f,visual_time,game.elapsed)
        h=36*f.scale
        var at=display_position(f)-origin
        if f.boss and f.guardian==1:
            # Vesper hangs above its shadow and drops when stunned.
            var lift=1.0
            if f.state=="open":
                lift=1-smoothstep(0,motion.FALL_TIME,f.clock)*smoothstep(0,motion.RISE_TIME,f.stun)
            at.y-=(6+sin(visual_time*4)*2)*lift
        elif game.top and f.native in Cavern.Regions.FLYING:
            at.y-=4+sin(visual_time*4+f.slot)*2
            h+=4
        sheet_for(f.native).draw(self,f.native,pose,at,motion.face(f),f.scale,tint)
    else:
        sprite(f.sprite,f.skin,f.aim,p,move,frame,f.scale,tint,f.slot*.17)
    if f.state=="strike" and f.pattern=="Rush":
        if fx.reduced: effect(6,p-f.aim*10-Vector2(0,10),clock*18,.8,f.aim.angle())
        else: AttackArt.rush(self,f,p,clock)
    if not fx.reduced and (wind or f.state=="strike") and f.pattern in ["Bolt","Fan","Volley"]:
        AttackArt.cast(self,f,p,clock)
    var q=p-Vector2(0,h)
    if p.x<0 or p.x>VIEW.x or p.y<0 or p.y>VIEW.y+40: return
    var show_attitude=game.world.kin and Run.Kinship.ordinary(f)
    if game.active.size()>1 and not show_attitude:
        var near=true
        for other in game.active:
            if game.targetable(other) and not game.friendly(other) and other.pos.distance_to(game.pos)<f.pos.distance_to(game.pos): near=false
        if near: icon(6,q-Vector2(4,24))
    if f.rank:
        var rank_color=GOLD if f.rank==1 else "ff8066"
        for j in range(f.rank):
            var left=q.x-(33 if f.elite else 22)-j*6
            var y=q.y-6
            mark("speed",left,y+1,INK)
            mark("speed",left,y,IVORY if wind else rank_color)
    if f.boss:
        if wind: fx.guardian_cue(self,game,f,p,origin)
        if f.state=="open" and not f.has("heart"): dazed_stars(f,p)
    elif f.elite:
        elite_mark(f,q)
        if f.feedback_time>0 and f.feedback.is_empty():
            effect(7,p-Vector2(0,15),visual_time*12,1.6,0,Color("c6b1ff"))
        if Combat.crowned_fox(f):
            if wind: fx.guardian_cue(self,game,f,p,origin)
            var open=f.stun>0
            if not open:
                var center=p-Vector2(0,16)
                draw_arc(center,26,0,TAU,33,Color("ff9338a0"),1)
                for j in 5:
                    var spark=center+Vector2.from_angle(visual_time*2+j*TAU/5)*26
                    box(spark.x-1,spark.y-1,3,3,GOLD)
            label_at(q.x,q.y-15,"Open" if open else "Armor",AQUA if open else GOLD,1,true)
    else:
        var attitude=Run.Kinship.attitude(game,f) if show_attitude else -1
        if attitude>=0:
            attitude_icon(attitude,clampf(q.x,6,VIEW.x-6),maxf(7,q.y-(14 if wind else 8)))
        if f.hp<f.max_hp and attitude!=Run.Kinship.KIN:
            box(q.x-11,q.y,22,4,INK)
            box(q.x-10,q.y+1,20.0*f.hp/f.max_hp,2,"ff6665")
    if wind and not f.boss and f.pattern not in Combat.TRIAL:
        glow(p-Vector2(0,15),36,"fc413672")
        var y=maxf(24,q.y-6)
        var x=clampf(q.x,23,VIEW.x-23)
        box(x-13,y,26,2,INK)
        box(x-13,y,26*f.clock/f.wind,2,"ff7959")
    if f.has("snare"):
        for x in [-7,0,7]:
            box(p.x+x-1,p.y-3,3,5,INK)
            box(p.x+x,p.y-2,1,3,AQUA)
        box(p.x-8,p.y,17,1,AQUA)
    if f.feedback_time>0 and not f.feedback.is_empty():
        damage_mark(f,q)

func damage_mark(f,anchor):
    # Keep numbers clear of hit flashes and the dazed stars.
    var offset=31 if f.boss else 20
    var x=roundi(anchor.x+offset if anchor.x+offset<VIEW.x-14 else anchor.x-offset)
    var y=roundi(maxf(47,anchor.y-5-25*(.45-f.feedback_time)))
    var sign_y=-f.effectiveness
    var tint=GOLD
    var width=f.feedback.length()*6+(9 if sign_y else 0)
    var left=x-width/2
    box(left-2,y-1,width+3,10,"080e21dc")
    if sign_y:
        tint=AQUA if sign_y<0 else "ff997b"
        for j in range(-3,4):
            box(left+3+j,y+3+sign_y*(2-abs(j)),1,2,tint)
        left+=9
    plain(left,y,f.feedback,tint,1)

func hero_trails(p,g=game):
    if g.skills.pulling(g):
        var start=p-Vector2(0,10)
        var tip=(g.skills.pad-origin).round()
        draw_line(start,tip,Color(INK),3)
        draw_line(start,tip,Color(AQUA),1)
        for i in range(5,int(start.distance_to(tip)),7):
            var link=start.move_toward(tip,i).round()
            box(link.x-1,link.y-1,3,3,"428d96")
            box(link.x-1,link.y-1,2,1,IVORY)
        glow(tip,16,"7cf5ff77")
        for s in [-1,1]:
            box(tip.x+3*s-1,tip.y-3,2,6,AQUA)
            box(tip.x+2*s-1,tip.y+2,3,2,IVORY)
        box(tip.x-1,tip.y+3,3,2,GOLD)
    if g.sprinting:
        for i in range(5):
            var u=fposmod(visual_time*3.7+i*.39,1.0)
            var q=p-Vector2(0,10)-g.dash_dir*(8+u*29)+g.dash_dir.orthogonal()*(i*4-8)
            draw_line(q.round(),(q-g.dash_dir*(2+u*9)).round(),Color(.46,1,.9,.83*(1-u)),1)
    elif g.dash>0:
        for j in range(1,4):
            var trail=p-g.dash_dir*(8+j*8)-Vector2(0,10)
            effect(6,trail,visual_time*21,1.3-j*.21,g.dash_dir.angle(),Color(.43,1,.85,.86-j*.2))
    if not g.top: glow(p-Vector2(0,9),48,"53ffb33c")

func hero():
    var g=game
    var p=(visual_pos-origin).round()
    var feet=p.y
    if not g.top and g.ground: shadow(p,14)
    if g.recovery_time>0:
        var lift=g.recovery_time/Run.RECOVERY
        for i in range(-2,3):
            box(p.x+i*6,p.y-5-(1-lift)*22+i*i*2,1,5,Color(.6,1,.87,lift))
        glow(p,26,Color(.29,1,.76,lift*.6))
    if g.hop>0: p.y-=roundf(3+20*sin(PI*g.hop/Run.HOP_TIME))
    hero_trails(p)
    var blink=(g.invincible>0 or g.dodge_time>0) and int(g.elapsed*12)%3==0
    var attacking=g.strike>=0
    var dir=g.aim if attacking else g.face
    var body=g.body()
    var lag=maxf(0,g.elapsed-visual_time)
    var swing=lerpf(previous_swing,g.strike,blend) if previous_swing>=0 and previous_swing<=g.strike else g.strike
    var frame=swing if attacking else maxf(0,g.phase-lag*12) if g.moving else idle_frame(body)
    var move="strike" if attacking else "run" if g.moving else "idle"
    # Remember longer Bloom counters even after the warning ends.
    if g.guard<=0: guard_span=0.0
    if g.guard>0 and g.form in [0,2]:
        move="guard"
        var normal=.46 if g.form==2 else .18
        guard_span=maxf(guard_span,Combat.BLOOM_GUARD if g.guard>normal else normal)
        frame=clampf((1-(g.guard+lag)/guard_span)*6,0,5.999)
    elif g.dive>0:
        move="dive"
        frame=clampf((1-(g.dive+lag)/.29)*6,0,5.999)
        dir=g.dive_dir
    if g.stagger>0:
        var release=clampf(1.0-(g.stagger+lag)*30,0,1)
        if g.form==0:
            sprite(0,3,dir,p,"idle",0,Vector2(1.22,.73).lerp(Vector2.ONE,release),cover.tint(true,feet,true))
        else:
            var flinch="stagger" if "stagger" in cast[Run.animation_pack(body)].actions else "windup"
            sprite(body,3,dir,p,flinch,2+release*3,1,cover.tint(true,feet,true))
    elif g.wall and g.form==0 and not attacking:
        var x=p.x+g.wall*7
        box(x-1,p.y-19,3,20,"58e7a5")
        for j in range(3):
            var trail=fposmod(visual_time*29+j*8,24)
            box(x-1,p.y-18-trail,2,3,Color(.55,1,.74,1-trail/24))
        sprite(0,3,-dir,p+Vector2(g.wall,0),"idle",frame,Vector2(.77,1.27),cover.tint(true,feet,blink))
    else:
        var facing=g.face if not g.top and dir.y!=0 else dir
        if body==Run.MOONVEIL and move=="dive": move="strike"
        if body==Run.REEFCLAW and move=="guard": move="windup"
        sprite(body,3,facing,p,move,frame,1,cover.tint(true,feet,blink or g.hurt>.1))
    if g.poison>0:
        var age=1.0-g.poison/.32
        for i in 5:
            var x=(i-2)*(4+age*4)
            box(p.x+x,p.y-2-sin(age*PI)*(9+4*(i%2)),2,2,Color("baf54b",1.0-age))
    if g.impact_time>0:
        var q=(g.impact_point-origin).round()
        var t=maxf(0,1.0-(g.impact_time+lag)/.12)
        glow(q,38*(1-t),"80ffdfad")
        for j in range(8):
            var ray=Vector2.from_angle(j*TAU/8)
            draw_line((q+ray*t*23).round(),(q+ray*(12+t*14)).round(),Color(AQUA if j%2 else IVORY),2)
        effect(6,q,t*6,1.4,-PI/2,Color(1,1,1,1-t))
    if g.cooldown>0:
        box(p.x-11,p.y+5,22,3,INK)
        box(p.x-10,p.y+6,20*(1-g.cooldown/g.recovery),1,GOLD)
    if g.ability_cd>0:
        box(p.x-11,p.y+8,22,3,INK)
        var span=Run.Abilities.BOMB_RECOVERY if body==Run.THORNBUD else 1.2
        box(p.x-10,p.y+9,20*maxf(0,1-g.ability_cd/span),1,AQUA)
    if g.guard>0:
        effect(7,p-Vector2(0,12),frame,1.55)
        if body==Run.REEFCLAW:
            draw_arc(p-Vector2(0,6),Run.Combat.REFLECT_RADIUS,0,TAU,32,Color("8affe3aa"),1)
    if g.dive>0:
        for j in range(1,5):
            var trail=p-g.dive_dir*j*10-Vector2(0,12)
            glow(trail,19,"92efff88")
            effect(6,trail,frame,1.1-.16*j,g.dive_dir.angle(),Color(.5,1,.84,1-.17*j))
    if g.form:
        icon(6,p-Vector2(4,39 if g.form==1 else 35))
    if g.recharge>0:
        box(p.x-9,p.y+4,18,2,INK)
        box(p.x-9,p.y+4,18*(1-g.recharge/.6),1,AQUA)
    if attacking: draw_weapon_swing(g,p,swing)

func draw_weapon_swing(g,p,swing):
    var dir=g.aim
    var down=g.pogoing()
    var flip=dir.x<0 or (dir.y!=0 and not g.top and g.face.x<0)
    var rising=g.weapon==1 and g.rising_cut and not down
    var pivot=p-Vector2(0,13 if g.form==1 else 10)
    draw_set_transform(pivot,dir.angle(),Vector2(1,-1 if flip else 1))
    var sheet=art.pairs if g.weapon>=Run.TWINS else art.swings
    var cell=swing_cell(g.weapon,swing,down,rising)
    draw_texture_rect_region(sheet,Rect2(-26,-51,102,100),cell)
    if g.weapon==Run.TWINS and (g.top or dir.y==0):
        draw_set_transform(pivot,dir.angle()+PI,Vector2(1,-1 if flip else 1))
        draw_texture_rect_region(sheet,Rect2(-26,-51,102,100),cell)
    draw_set_transform(Vector2.ZERO)

func swing_cell(weapon,t,down,rising=false):
    var clip=8 if rising else (weapon%4)*2+int(down)
    var index=clip*72+clampi(floori(t*12+.00001),0,71)
    return Rect2(index%27*102,floori(index/27.0)*100,102,100)

func landscape():
    if scenery.kit.inside: return
    for item in game.cave.props[game.checkpoint]:
        if item[0]<4: continue
        if scenery.kit.landing.has_area():
            var span=80 if game.top else 104
            if scenery.kit.landing.intersects(Rect2(item[1]-Vector2(span/2,span),Vector2.ONE*span)): continue
        if item[1] in scenery.kit.outcrops:
            var size=80 if game.top else 104
            if game.top and game.checkpoint==0 and game.cave.entrance>=0:
                var smaller=game.cave.entrance%2
                if item[1]==scenery.kit.outcrops[smaller]: size=60
            scenery.kit.draw(self,item[1]+Vector2.DOWN*2,size,visual_time)
        else: prop(item[0],item[1]-origin+Vector2.DOWN*2)
    scenery.draw(self,origin,visual_time)

func render_fraction():
    return Engine.get_physics_interpolation_fraction() if is_physics_processing() else 1.0

func world():
    var g=game
    sample_frame(render_fraction())
    if g.mode=="play" and g.shake>0 and title.settings.allow_shake:
        origin+=(Vector2(sin(g.shake*141),cos(g.shake*92))*minf(2,g.shake*22)).round()
    fx.update(g,origin,visual_pos,visual_time)
    cover.begin(self)
    if g.top: overhead()
    else: side_view()
    if g.checkpoint==Cavern.BOSS:
        var y=0 if g.top else Cavern.FLOOR_Y-origin.y-280
        for side in [-1,1]:
            var x=0 if side<0 else VIEW.x
            draw_texture_rect(art.ward,Rect2(x if side<0 else x-120,y,-side*120,360),false)
            var gem=Vector2(x-side*57,y+151)
            var hue=Combat.TINT[g.cave.boss_kind]
            glow(gem,49+sin(g.elapsed*3)*6,hue+"83")
            effect([0,6,7,8][g.cave.boss_kind],gem,visual_time*7,.75)
    if g.top:
        for f in g.active:
            if f.hp>0: shadow(display_position(f)-origin,13*f.scale)
        if g.mode!="lost":
            shadow(visual_pos-origin,14)
            glow(visual_pos-origin-Vector2(0,9),48,"53ffb33c")
        landscape()
        for pool in g.cave.pools[g.checkpoint]: pool_art(pool)
    fx.weather.draw(self,g,origin,visual_time,fx.reduced)
    if g.checkpoint==Cavern.BOSS and g.active and g.active[0].has("heart") and not g.cleared:
        ending.sky(self,g.active[0])
    var sites=g.cave.shrines[g.checkpoint]
    for i in range(sites.size()):
        var shift_here=g.top and i==0 and (g.sealed(g.cave.beyond) or g.sealed(g.cave.summit_exit))
        shrine_art(sites[i]-origin,g.shift_ready(i),i==2 or shift_here)
    doors()
    fx.release(self,g,origin)
    for death in g.deaths:
        if death.has("heart"): ending.shatter(self,death)
        else: fx.absorb(self,death)
    for item in g.cave.props[g.checkpoint]:
        if item[0]<4: prop(item[0],item[1]-origin)
    if g.checkpoint==Cavern.BOSS: prop(3,g.cave.gate-origin)
    cover.paint(self)
    g.market.draw(self)
    if g.groves: g.groves.draw(self,g)
    LanternView.draw(self)
    var foes=g.active
    if g.top:
        foes=foes.duplicate()
        foes.sort_custom(func(a,b):return display_position(a).y<display_position(b).y)
    for f in foes:
        if f.hp>0: monster(f)
    if g.mode!="lost": hero()
    if not g.top:
        for f in foes:
            if f.hp>0 and f.state=="burrow": burrow_warning(f)
    g.market.draw_spells(self)
    fx.obstacle(self,g,origin)
    fx.embers(self)
    for food in [g.cave.food[g.checkpoint]]:
        if food==null: continue
        var p=food-origin-Vector2(4,5+roundf(sin(g.elapsed*3)*2))
        glow(p+Vector2(4,4),19,"ff4664ae")
        icon(0,p)
    for b in g.bolts:
        if b.owner!=null:
            AttackArt.bolt(self,b,fx.reduced)
            continue
        var p=display_position(b)-origin-Vector2(0,10)
        if b.get("bomb",false):
            p=p.round()
            var hot=b.ttl<.18 and int(visual_time*18)%2
            glow(p,22,"ff9f5077")
            box(p.x-5,p.y-4,11,9,INK)
            box(p.x-3,p.y-6,7,13,INK)
            box(p.x-4,p.y-3,9,7,"7a356b")
            box(p.x-3,p.y-4,7,7,IVORY if hot else "e35672")
            box(p.x-2,p.y-3,3,2,"ffdda0")
            box(p.x-1,p.y-6,4,3,"85d45b")
            box(p.x+2,p.y-8,2,3,GOLD)
            box(p.x+3,p.y-9,2,2,IVORY)
            continue
        if b.get("gust",false):
            effect(6,p,visual_time*18,1.15,b.vel.angle(),Color("96ecff"))
            continue
        if b.get("spores",false):
            glow(p,25,"99ff6099")
            effect(8,p,visual_time*16,1,b.vel.angle(),Color("b6ff77"))
            continue
        glow(p,20,"ef65cbb0")
        effect(0,p,visual_time*16,1,b.vel.angle())
    for part in g.particles:
        draw_rect(Rect2((display_position(part)-origin).round(),Vector2(2,2)),part.color)
    for item in g.drops: icon(item.part+1,item.pos-origin-Vector2(4,4))
    if g.mode=="play":
        fx.contacts(self,g,origin)
        if g.hurt>0: box(0,0,VIEW.x,VIEW.y,Color(1,.18,.12,g.hurt*.6))

func boss_button(boss):
    var g=game
    if boss.state!="windup" or boss.pattern not in Combat.TRIAL: return ""
    var left=boss.wind-boss.clock
    match boss.pattern:
        "Rime":
            if g.pos.distance_to(boss.mark)<=Combat.RIME_RADIUS: return "dash"
        "Kiln": return "attack"
        "Pulse":
            if (g.dash_window>left if g.top else g.pos.y<Cavern.FLOOR_Y-Combat.PULSE_HEIGHT): return ""
            if left<Combat.counter_window(g,boss): return "dash" if g.top else "jump"
        "Fault":
            if 1 not in g.forms: return "attack"
            if g.form!=1: return "form"
            if g.pos.distance_to(boss.pos)<=139: return "skill"
        "Bloom":
            var need=2 if 2 in g.forms else 0
            if g.form!=need: return "form"
            if g.guard<=left and left<Combat.counter_window(g,boss): return "parry"
    return ""

# Timed inputs share the touch hint. Only show a button when it's time to act.
func boss_hint(f,button):
    var key="{"+button+"} " if button else ""
    match f.pattern:
        "Eclipse": return "Hold the light" if Combat.in_light(game.pos.x,f.pos.x) else "Enter either beam"
        "Rush":
            if f.has("heart"): return "Dash across" if game.top else "Jump the charge"
            return "Dodge the charge"
        "Bolt": return "Dodge the shot"
        "Fan","Volley": return "Weave between shots"
        "Brand": return "Leave the mark"
        "Crown": return "Avoid the ring"
        "Flare": return "Move between rings"
        "Slam": return "Leave the circle"
        "Rime": return key+"Escape the ice" if button else "Stay outside"
        "Kiln": return key+("Hit twice" if f.hits==0 else "One more hit")
        "Fault":
            match button:
                "form": return key+"Switch to "+game.form_name(1)
                "attack": return key+"Strike up close"
                "skill": return key+"Dive into Cairn"
            return "Move closer"
        "Pulse":
            if button: return key+("Dash now" if game.top else "Hold jump")
            if game.top: return "Dash on flash" if game.dash_window<=f.wind-f.clock else "Dashing"
            return "Jump on flash" if game.pos.y>=Cavern.FLOOR_Y-Combat.PULSE_HEIGHT else "Stay airborne"
        "Bloom":
            if button=="form": return key+"Switch to "+game.form_name(2 if 2 in game.forms else 0)
            if button=="parry": return key+"Parry now"
            return "Parry on flash" if game.guard<=f.wind-f.clock else "Guarding"
    return ""

func boss_hud(f):
    var center=VIEW.x/2
    if f.state=="awakening":
        if f.clock>.52:
            box(center-92,42,184,32,"080c20e6")
            label_at(center,46,"Nightheart",GOLD,2,true)
            label_at(center,64,"The heart of Nightshade",IVORY,1,true)
        return
    if game.world.party: draw_set_transform(Vector2(0,19))
    var x=maxf(center-92,152)
    var broken=f.stun>0
    var tint=AQUA if broken else "d4afff"
    box(x,5,184,20,"070e20ed")
    label_at(x+49,8,"Nightheart" if f.has("heart") else Run.BOSSES[f.guardian],IVORY,1,true)
    if game.world.kin and not f.has("heart"): attitude_icon(Run.Kinship.BOUND,x+9,11)
    box(x+5,18,88,4,"461f42")
    var phase=Combat.phase(f)
    box(x+5,18,88.0*f.hp/f.max_hp,4,["ff6275","ff9456","ffd05e","fff1ac"][phase-1])
    for i in range(1,f.stages):
        box(x+5+roundf(88.0*i/f.stages),17,2,6,INK)
    if game.hit_caption_time>0 and game.last_hit:
        box(x+38,26,108,13,"270e19ee")
        label_at(x+92,29,game.last_hit,"ffab8d",1,true)
    shield_mark(f,Vector2(x+110,15))
    var kiln=f.pattern=="Kiln" and f.state=="windup"
    var status="Open" if broken else "Hit %d/2"%f.hits if kiln else "Shielded"
    label_at(x+154,11,status,GOLD if kiln else tint,1,true)
    if kiln:
        for i in 2: box(x+130+i*25,21,23,2,AQUA if f.hits>i else "745898")
    if broken:
        box(x+130,21,48,2,"264658")
        box(x+130,21,48*f.stun/(f.stun+f.clock),2,AQUA)
    if game.world.party: draw_set_transform(Vector2.ZERO)
    if f.state!="windup": return
    var button=boss_button(f)
    var hint=boss_hint(f,button)
    var color=GOLD if f.pattern in Combat.TRIAL else "ff957b"
    var width=maxi(192,label_width(label_parts(hint))+66)
    var left=roundi(center-width*.5)
    var y=VIEW.y-32 if not phone_field() else 45
    box(left,y,width,23,"070e20ed")
    label_at(left+23,y+6,f.pattern,color,1,true)
    box(left+46,y+4,1,12,"526785")
    label_at(center+23,y+6,hint,GOLD if button else IVORY,1,true)
    box(left+3,y+18,width-6,3,"344362")
    box(left+3,y+18,(width-6)*f.clock/f.wind,3,color)

# Boss counters live in the fixed attack strip. Other controls follow their target.
func interaction():
    var g=game
    if g.finale: return []
    if g.groves:
        var action=g.groves.target(g)
        if action in ["Enter","Back"]: return ["door",g.groves.portal(g)-Vector2(0,43)]
        if action: return ["door",g.pos-Vector2(0,52)]
        if g.groves.inside: return []
    if g.world.kin and g.at_forge():
        var trade=g.market.near(g)
        var spot=g.market.position(g) if trade else Run.Lanterns.spot(g)
        var caption=" Trade" if trade else " Read"
        return ["door",spot-Vector2(0,55 if trade else 67),caption+"  {fuse} Forge"]
    if g.market.near(g): return ["door",g.market.position(g)-Vector2(0,50)]
    if Run.Lanterns.near(g):
        return ["door",Run.Lanterns.spot(g)-Vector2(0,67)," Speak" if g.checkpoint==0 else " Read"]
    if g.wall!=0 and g.wall_lessons<2:
        return ["jump",g.pos-Vector2(g.wall*19,32)]
    var index=g.shrine_index()
    if index>=0 and not intro and g.shift_ready(index):
        return ["door",g.cave.shrines[g.checkpoint][index]-Vector2(0,63)]
    if g.checkpoint==Cavern.BOSS:
        if not g.cleared:
            var boss=g.active[0]
            var button=boss_button(boss)
            if button!="": return [button,null]
            return []
        if gate_ready() and g.pos.distance_to(g.cave.gate)<34:
            return ["door",g.cave.gate-Vector2(0,64)]
    if g.door_cooldown>0 or not g.room_clear(): return []
    var to=g.near_door()
    if to<0: return []
    var point=g.door_position(to)-Vector2(0,55)
    if g.sealed(to) or not g.blocked(to): return ["door",point]
    if g.required_form(to) in g.forms: return ["form",point]
    return []

func show_control(action,anchor,caption=""):
    var p=(anchor-origin).round()
    if p.x<0 or p.x>VIEW.x or p.y>VIEW.y: return
    var msg="{"+action+"}"+caption
    if touch.browser:
        caption=touch.use_label(game) if action=="door" else touch.LABELS[action]
        msg=caption+" / Forge" if action=="door" and game.world.kin and game.at_forge() else caption
    var half=ceilf(label_width(label_parts(msg))*.5)+4
    var x=clampf(p.x,half,VIEW.x-half)
    var y=clampf(p.y+roundf(1.5*sin(game.elapsed*4)),11,VIEW.y-13)
    if caption!="":
        box(x-half,y-9,half*2,18,"081227ec")
        box(x-2,y+9,5,1,INK)
        box(x-1,y+10,3,1,INK)
    else: glow(Vector2(x,y),16,"6bfad762")
    label_at(x,y-3,msg,IVORY,1,true)

func hud():
    var g=game
    g.market.hud(self)
    if g.trial>=0 and not g.room_clear():
        var task="Take no damage"
        var tint=GOLD
        if g.trial==Cavern.RUSH:
            task="Clear in %ds"%g.trial_seconds()
            if not g.trial_met(): task="Time up"
            if g.trial_seconds()<6: tint="ff957b"
        elif g.trial==Cavern.PARRY:
            task="{form} Change to block" if g.bombs() else "{parry} Block a hit"
            if g.blocked_hit:
                task="Blocked"
                tint=AQUA
        var text="Bonus  "+task
        var half=ceili(label_width(label_parts(text))*.5)+7
        var center=VIEW.x/2
        var line=100 if phone_field() else VIEW.y-24 if touch.browser else 22 if g.world.party else 7
        box(center-half,line,half*2,16,"071024da")
        label_at(center,line+4,text,tint,1,true)
    var spacing=9 if touch.browser else 10
    var width=g.max_hp*spacing
    box(7,7,width+6,16,"071024c0")
    for i in range(g.max_hp):
        icon(0 if i<g.hp else 1,Vector2(11+i*spacing,10))
    var count=g.next_cost()
    for i in count:
        var start=floori(width*i/float(count))
        var end=floori(width*(i+1)/float(count))
        var tint=GOLD if g.skills.training and g.level==3 else AQUA
        box(11+start,19,end-start-1,2,tint if i<g.xp else "344362")
    if g.gear.size()>1 and (not touch.browser or g.checkpoint!=Cavern.BOSS):
        var center=width+31
        box(center-17,7,35,16,"071024da")
        weapon_art(g.weapon,center,15,29)
        width+=37
    if score.muted and not touch.browser:
        var x=width+19
        box(x-5,8,19,14,"071024cd")
        box(x-2,13,3,4,DIM)
        for i in range(4): box(x+i,13-i,1,4+2*i,IVORY)
        for i in range(5):
            box(x+6+i,12+i,1,1,"ff8767")
            box(x+6+i,16-i,1,1,"ff8767")
    g.skills.draw(self,g)
    if (g.world.kin or g.rotation.size()>1) and g.timeout<=0 and g.hit_caption_time<=0 and not g.skills.lesson(g):
        Loadout.reserves(self,7,24)
    if g.timeout>0:
        if g.notice_part:
            part_icon(g.notice_part,11,26)
            label_at(23,26,g.notice,GOLD)
        else: label_at(11,26,g.notice,GOLD)
    if g.checkpoint!=Cavern.BOSS and g.hit_caption_time>0 and g.last_hit:
        var line=36 if g.timeout>0 else 24
        box(7,line,label_width(label_parts(g.last_hit))+8,13,"270e19ee")
        label_at(11,line+3,g.last_hit,"ffab8d")
    if g.checkpoint==Cavern.BOSS and not g.cleared:
        boss_hud(g.active[0])
    elif g.visited.size()>1 or g.room_clear(): minimap()
    # A single edge pip points to the next fight in a long chamber.
    if not intro and g.checkpoint!=Cavern.BOSS:
        var foe=nearest_foe()
        if foe:
            var target=foe.pos-origin-Vector2(0,12)
            if not Rect2(0,0,VIEW.x,VIEW.y).has_point(target):
                var tip=target.clamp(Vector2(10,49),VIEW-Vector2(10,20))
                var direction=(target-tip).normalized()
                var normal=direction.orthogonal()
                glow(tip,14,"ff764273")
                draw_polyline(PackedVector2Array([tip-direction*5+normal*4,tip,tip-direction*5-normal*4]),Color("ffac71"),2)
    LanternView.hint(self)
    var cue=interaction()
    if cue and cue[1]!=null:
        show_control(cue[0],cue[1],cue[2] if cue.size()>2 else "")
    elif intro:
        var action=intro_action()
        if action=="": return
        var caption={"move":" Move","jump":" Jump","dash":" Dash","attack":" Strike"}
        var target=visual_pos-Vector2(0,39)
        if action=="attack":
            var foe=nearest_foe()
            if foe and (foe.pos-origin).x>32 and (foe.pos-origin).x<VIEW.x-32:
                target=display_position(foe)-Vector2(0,50)
        show_control(action,target,caption[action])
        var step=1+int(practiced.has("move"))+int(practiced.has("dash" if game.top else "jump"))+int(practiced.has("attack"))
        var text="Basics %d/3  %s"%[mini(step,3),caption[action]]
        box(VIEW.x/2-68,8,136,16,"071427e0")
        label_at(VIEW.x/2,12,text,AQUA,1,true)

func nearest_foe():
    var foe=null
    for f in game.active:
        if game.targetable(f) and not game.friendly(f) and (foe==null or f.pos.distance_to(game.pos)<foe.pos.distance_to(game.pos)): foe=f
    return foe

# Eight-pixel marks share the part icons' grid and the lettering's baseline.
const MARKS={
    "anvil":[0,31,255,126,28,24,60,126],
    "bound":[0,129,153,219,255,126,0,126],
    "kin":[0,102,255,255,126,60,24,0],
    "hostile":[0,0,129,195,231,102,0,0],
    "hunting":[60,60,60,24,24,0,24,24],
    "stride":[3,7,14,60,120,224,192,108],
    "tempo":[0,68,102,51,51,102,68,0],
    "hit":[3,7,14,92,120,48,88,128],
    "reach":[0,0,36,66,255,66,36,0],
    "speed":[14,28,56,126,28,24,48,32],
    "check":[0,1,3,134,204,120,48,0],
    "lock":[60,102,66,255,231,231,255,126],
    "up":[0,24,60,102,195,129,0,0],
    "down":[0,0,129,195,102,60,24,0],
    "gel":[8,24,60,126,254,190,126,60],
    "shot":[4,6,3,255,3,6,4,0]
}

func mark(id,x,y,col):
    var rows=MARKS[id]
    for row in range(8):
        var bits=rows[row]
        for bit in range(8):
            if bits&(128>>bit): box(x+bit,y+row,1,1,col)

func forge_sign(p):
    if not game.world.kin or game.at_forge(): return
    var x=roundi(p.x)
    var y=roundi(p.y)
    box(x-7,y-5,14,10,INK)
    box(x-5,y-7,10,14,INK)
    box(x-5,y-6,10,1,"d38e56")
    box(x-5,y+5,10,1,"d38e56")
    mark("anvil",x-4,y-4,GOLD)

func attitude_icon(state,x,y):
    var id=["kin","hostile","hunting","bound"][state]
    var tint=[AQUA,GOLD,"ff655c","e3a0ff"][state]
    x=roundi(x)-4
    y=roundi(y)-4
    for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
        mark(id,x+d.x,y+d.y,INK)
    mark(id,x,y,tint)

func part_icon(kind,x,y):
    if kind: icon(kind+1,Vector2(x,y))
    else: mark("gel",x,y,AQUA)

func weapon_art(i,x,y,width):
    var length=[37,47,69,35,34,47,35][i]
    var h=mini(16,roundi(16.0*width/length))
    var w=mini(length,width)
    draw_texture_rect_region(art.weapons,Rect2(roundf(x-w*.5),y-floori(h*.5),w,h),Rect2(0,16*i,length,16))

const Loadout=preload("res://game/loadout.gd")

func menu():
    var g=game
    if g.mode=="talk":
        LanternView.dialogue(self)
        return
    box(0,0,VIEW.x,VIEW.y,"05091ba5")
    if g.mode=="atlas":
        atlas.draw(self)
        return
    if g.mode=="pause":
        if touch.browser: touch_pause()
        else: Loadout.pause(self)
        return
    if g.mode=="forge":
        Loadout.forge(self)
        return
    draw_set_transform((VIEW-Vector2(400,240))*.5)
    if g.mode=="shop":
        g.market.menu(self)
    else:
        panel(42,26,316,188)
        label_at(200,53,"Dissolved",GOLD,2,true)
        label_at(200,85,"Lost in "+g.region_name(),IVORY,1,true)
        label_at(200,107,"Level %d   /   %d weapons fused"%[g.level,g.gear.size()-1],AQUA,1,true)
        if g.last_hit:
            label_at(200,124,"Last hit   "+g.last_hit,"ffab8d",1,true)
        label_at(200,141,"Seed "+str(g.world_seed),DIM,1,true)
        if not direct:
            label_at(200,159,"{confirm} "+(loss_action if book.slot else "Run ended / Title"),AQUA,1,true)
        elif g.checkpoint==Cavern.BOSS: label_at(200,159,"{confirm} Retry boss",AQUA,1,true)
        label_at(200,182,"{restart} Replay     {new} New cave" if direct else "{new} Title",IVORY,1,true)

    draw_set_transform(Vector2.ZERO)

func touch_pause():
    var g=game
    panel(12,12,376,336)
    label_at(35,27,"Paused",AQUA,2)
    label_at(120,31,g.region_name(),GOLD)
    Loadout.profile(self,38,54)
    box(34,169,332,1,"334964")
    label_at(103,181,"Map %d/%d"%[g.visited.size(),g.cave.grid.size()],AQUA,1,true)
    draw_set_transform(Vector2(-463,108))
    minimap(true)
    draw_set_transform(Vector2.ZERO)
    map_legend(213,179)
    label_at(103,273,"LV %d   Seed %d"%[g.level,g.world_seed],DIM,1,true)
    box(34,294,332,1,"334964")
    if g.checkpoint==Cavern.BOSS and not g.cleared:
        label_at(200,314,g.lesson(),GOLD,1,true)
    else:
        label_at(200,314,Run.Lanterns.objective(g),GOLD,1,true)

func _draw():
    if title.page:
        # No world clock exists on a cold start. Sample between title
        # ticks so fast wingbeats can advance on every display frame.
        visual_time=title.age
        if is_physics_processing():
            visual_time+=Engine.get_physics_interpolation_fraction()/Engine.physics_ticks_per_second
        draw_set_transform(Vector2((VIEW.x-Cavern.VIEW.x)*.5,0))
        title.draw(self)
        draw_set_transform(Vector2.ZERO)
        if touch.browser and title.page not in ["journal","settings","restore","pool"]:
            title.CampView.touch_hearth(self,visual_time,title.companions)
        return
    if game.mode=="won":
        fx.light.hide()
        fx.backdrop.hide()
        ending.draw(self)
        return
    world()
    var center=(visual_pos-origin).round()
    if game.mode=="play":
        hud()
        if opening>0: fx.reveal(self,center-Vector2(0,10),1-opening/REVEAL_TIME)
    elif game.mode=="lost" and loss_time<LOSS_TIME:
        var age=loss_time
        if is_physics_processing():
            age+=Engine.get_physics_interpolation_fraction()/Engine.physics_ticks_per_second
        fx.dissolve(self,game,center,minf(age,LOSS_TIME))
    else: menu()
