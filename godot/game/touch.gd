extends RefCounted

signal mixer_pressed(point)

# The platform owns pointer capture. Drain press edges even for taps that
# start and finish in one tick. Held actions never depend on keyboard focus.
# One set of paths for browser and native touch controls.
const ICONS={
    "attack":"M4 20L18 6L20 4M8 16L5 13M8 16L11 19M11 10L18 3H21V6L14 13",
    "jump":"M5 12L12 5L19 12M12 6V21M7 19H3M21 19H17",
    "dash":"M6 5L13 12L6 19M13 5L20 12L13 19M2 12H6",
    "bomb":"M11 6A8 8 0 1 0 18 10L20 7L16 3L13 6ZM16 4L19 2L22 4M6 13L9 10",
    "hook":"M12 2V16M6 9H18M4 13V15A8 8 0 0 0 20 15V13M4 13L7 16M20 13L17 16",
    "parry":"M4 6L12 3L20 6V12L18 16L12 21L6 16L4 12ZM12 7V16",
    "door":"M5 20V4H18V20M3 21H21M13 12H15",
    "cast":"M12 2L15 9L22 12L15 15L12 22L9 15L2 12L9 9ZM4 2V6M2 4H6",
    "weapon":"M3 20L12 11M9 8L16 15M12 8L18 2H22V6L16 12M5 16L8 19",
    "form":"M3 17L5 11L8 7H16L19 11L21 17L17 20H7ZM9 12V14M15 12V14M8 3H16",
    "swap":"M3 8H20L15 3M21 16H4L9 21",
    "forge":"M3 6L10 3L14 7L10 11ZM10 9L20 19M4 14L10 20M3 21H13",
    "atlas":"M2 5L8 2L16 5L22 2V19L16 22L8 19L2 22ZM8 2V19M16 5V22",
    "pause":"M8 5V19M16 5V19",
    "skill":"M5 6L18 19M18 8V19H7M3 11L9 17",
    "sound":"M3 10H6L11 5V19L6 14H3ZM15 9L17 12L15 15M19 5L22 12L19 19",
    "muted":"M3 10H6L11 5V19L6 14H3ZM16 9L22 15M22 9L16 15",
}
const SIZE=Vector2(400,360)
const KEYS={
    "settings":KEY_O,"up":KEY_UP,"down":KEY_DOWN,"confirm":KEY_ENTER,"back":KEY_X,
    "attack":KEY_J,"jump":KEY_SPACE,"dash":KEY_SHIFT,"parry":KEY_L,
    "door":KEY_ENTER,"skill":KEY_K,"cast":KEY_F,"swap":KEY_V,
    "weapon":KEY_Q,"form":KEY_E,"forge":KEY_X,"pause":KEY_P,
    "fx":KEY_G,"sound":KEY_M,"checkpoint":KEY_R,"title":KEY_N,
    "1":KEY_1,"2":KEY_2,"3":KEY_3,"4":KEY_4
}
const LABELS={"door":"Use","attack":"Strike","jump":"Jump","dash":"Dash",
    "skill":"Dive","form":"Form","parry":"Parry","move":"Move"}
var browser=JavaScriptBridge.get_interface("window").mosslightTouch if OS.has_feature("web") else null
var move=Vector2.ZERO
var held={}
var previous={}

func page(v):
    return v.title.page if v.title.page else v.game.mode

func use_label(g):
    if g.Lanterns.near(g): return "Speak" if g.checkpoint==0 else "Read"
    if g.groves and g.groves.inside: return g.groves.target(g)
    if g.market.near(g): return "Trade"
    return "Shift" if g.shrine_index()>=0 else "Enter"

# Coordinates are fractions of the outer radius. Only crossing the
# rim generates a press. Returning inside RESET arms the next stroke.
const DEAD=.16
const WALK=.66
const RIM=.76
const TAP_RIM=.71
const RESET=.57
var strength=1.0
var rim=""
var arc=0
var jumped=false
var dashed=false
var carry=0.0
var carry_ticks=0
var contact=false
var buttons={}
var flick=Vector2.ZERO

func reset():
    held.clear()
    buttons.clear()
    release_stick()
    flick=Vector2.ZERO

func sync_button(action):
    if action==rim or buttons.has(action): held[action]=true
    else: held.erase(action)

func release_stick():
    move=Vector2.ZERO
    strength=1.0
    arc=0
    jumped=false
    dashed=false
    carry_ticks=0
    contact=false
    rim=""
    sync_button("jump")
    sync_button("dash")

# The launch shelf is 48 px below the mouth. Keep the diagonal jump
# gesture free of dash here so players can choose their first grip.
func in_shaft(g):
    if g.top: return false
    for shaft in g.cave.shafts.get(g.checkpoint,[]):
        if shaft.grow_individual(0,0,0,52).has_point(g.pos): return true
    return false

func steer(v,point):
    var distance=point.length()
    var threshold=RIM if contact else TAP_RIM
    contact=true
    if distance<DEAD:
        release_stick()
        contact=true
        return
    var top=v.game.top
    var unit=point/distance
    strength=clampf((distance-DEAD)/(WALK-DEAD),.16,1.0)
    if distance<=RESET:
        arc=0
        carry_ticks=0
        jumped=false
        dashed=false
        rim=""
    if rim=="jump" and unit.y>-.28: rim=""
    if rim=="dash" and not top and absf(unit.y)>.72: rim=""
    # Separate latches allow dash -> jump in one stroke. Keep the
    # reverse arc safe for ordinary midair steering. A firm diagonal
    # beyond the ring asks for both on the same simulation tick.
    var launch=not top and unit.y<=-.58
    # Only a new outward stroke or a deliberate reversal at a wall
    # can kick. Holding a diagonal through contact never repeats.
    var side=signf(unit.x) if absf(unit.x)>.30 else 0.0
    var grip=v.game.wall_grace>0 and not top
    var kick=grip and side==-v.game.last_wall and (arc!=side or rim!="jump") and absf(unit.x)>=.46
    var jump=launch and (not jumped or kick) and distance>=threshold
    if jump:
        arc=side
        if grip or in_shaft(v.game): dashed=true
    elif grip and jumped and launch and distance>RESET and arc!=-v.game.last_wall:
        # Maintain contact while the thumb rolls through twelve o'clock.
        # The player decides when to cross to the other side.
        side=v.game.last_wall
    var diagonal=launch and absf(unit.x)>=.53 and distance>=1.03 and not grip and not in_shaft(v.game)
    var dash=not dashed and distance>=threshold and (top or diagonal or (not jumped and not launch and absf(unit.y)<.58))
    if dash:
        dashed=true
        rim="dash"
        if not top:
            carry=signf(unit.x)
            carry_ticks=11
    if jump or (diagonal and dash):
        jumped=true
        rim="jump"
    if top:
        move=unit
    else:
        if jump and not side and carry_ticks>0: side=carry
        # Lift leaves a normal forward cut available. A shorter upward
        # stroke aims high, and rolling below centre aims a down-cut.
        var vertical=signf(unit.y) if absf(unit.y)>.48 and rim!="jump" else 0.0
        move=Vector2(side,vertical).normalized()
    sync_button("jump")
    sync_button("dash")
    if jump or dash: flick=move
    if dash and not buttons.has("dash"): v.command(KEY_SHIFT)
    if jump and not buttons.has("jump"): v.command(KEY_SPACE)

func read(v):
    if carry_ticks>0: carry_ticks-=1
    if flick!=Vector2.ZERO:
        flick=Vector2.ZERO
        move=Vector2.ZERO
    if previous.get("page")=="play" and (page(v)!="play" or previous.get("top")!=v.game.top):
        reset()
        browser.drain()
        return
    var events=browser.drain()
    if not events: return
    for event in events.split(" ",false):
        if event=="clear":
            reset()
        elif event.begins_with("@") and page(v)=="play":
            var xy=event.substr(1).split(",")
            if xy.size()==2: steer(v,Vector2(float(xy[0]),float(xy[1]))/100.0)
        elif event=="neutral":
            release_stick()
        elif event=="cancel":
            release_stick()
            flick=Vector2.ZERO
        elif event.begins_with("-"):
            var action=event.substr(1)
            buttons.erase(action)
            sync_button(action)
        elif event.begins_with("mix,") and page(v)=="pause":
            var coords=event.split(",")
            mixer_pressed.emit(Vector2(float(coords[1]),float(coords[2]))*SIZE)
        elif event=="atlas" and page(v)=="play":
            v.command(KEY_P)
            if page(v)=="pause": v.command(KEY_ENTER)
        elif event.begins_with("row"):
            v.title.cursor=int(event.substr(3))
            v.title.lock=0
            v.command(KEY_ENTER)
        elif event in KEYS:
            if event=="attack" and not v.title.page and v.game.mode=="play": v.game.cut_buffer=move.y
            if event in ["attack","dash","jump","door"]:
                # Jump is also a second, independent button press while
                # the left thumb is still holding the first leap.
                if buttons.has(event): continue
                buttons[event]=true
                if held.has(event) and event!="jump": continue
                held[event]=true
            if page(v)=="forge" and event in ["weapon","1","2","3"]:
                v.pad.choice=0 if event=="weapon" else int(event)
                v.queue_redraw()
                continue
            var key=KEYS[event]
            if page(v)=="forge": key=v.Loadout.key(v,key)
            elif event=="forge": v.pad.choice=1
            if key: v.command(key)
        if page(v)!=previous.get("page",""):
            reset()
            break
    # A fast tap can begin and end in one tick. Keep the facing for
    # that tick only, while still giving a released jump its short arc.
    if move==Vector2.ZERO: move=flick
    else: flick=Vector2.ZERO

func update(v):
    if not previous and OS.has_feature("web"): browser.symbols(JSON.stringify(ICONS))
    var state={page=page(v)}
    if v.title.page:
        if v.book.slot:
            var slot=v.book.slot
            state.save="%s / Floor %d / Seed %d"%[slot.mode,slot.depth,slot.seed]
        if v.title.page=="settings":
            state.values=v.title.settings.labels(v)
            state.paused=v.title.settings.paused
        if v.title.page=="pool":
            state.ready=v.title.pool.time>=v.title.pool.BORN
            state.entering=v.title.pool.approach
        if v.title.page=="replace": state.difficulty=v.title.difficulty
        if v.title.page=="journal":
            state.scroll=v.title.count(v.book)>1
            state.tab=v.title.tab
    else:
        var g=v.game
        var m=g.market
        state.region="%02d / %s"%[g.depth,g.region_name()]
        state.muted=v.score.muted
        if g.mode=="talk": state.ask=g.checkpoint==0 and g.page>=0
        if g.mode=="atlas":
            state.pin=v.atlas.cursor in v.atlas.pins
            state.count=v.atlas.pins.size()
            state.hint=v.atlas.guidance()
            state.zoom=v.atlas.zoom+1
        if g.mode=="play":
            state.top=g.top
            state.rim=rim
            state.shaft=in_shaft(g)
            if g.groves and g.groves.inside: state.grove=true
            state.boss=g.checkpoint==g.cave.BOSS and not g.cleared
            state.dive=g.form==1
            state.bomb=g.bombs()
            state.hook=g.body()==g.REEFCLAW
            state.locked=state.hook and not g.special()
            var cue=v.interaction()
            state.hint=cue[0] if cue else v.intro_action()
            if state.hint=="door":
                state.use=use_label(g)
            if m.has_stock(): state.spell="%s %d"%[m.NAMES[2+m.selected],m.charges[m.selected]]
        if g.mode=="pause":
            state.reduced=v.fx.reduced
            if v.can_teach(): state.basics="Skip basics" if v.intro else "Replay basics"
        if g.mode=="lost":
            state.retry=v.loss_action if v.book.slot else ""
            state.wait=v.loss_time<v.LOSS_TIME
        if g.mode in ["forge","shop","play"] and m.charges.min()>0:
            state.reserve=m.NAMES[3-m.selected]
        if g.mode=="forge":
            state.choice=v.pad.choice
            var index=g.forge_index(v.pad.choice)
            state.action="Equip" if index in g.gear else "Forge" if g.can_fuse(index) else ""
            state.next="Mixed parts" if g.forge_page else "Twin parts"
            state.items=[]
            for row in 4:
                var i=g.forge_index(row)
                state.items.append([g.WEAPONS[i].name,i in g.gear or g.can_fuse(i)])
        if g.mode=="shop":
            state.next="Market" if m.upgrading else "Upgrades"
            state.items=[]
            for i in 4:
                state.items.append([(m.UPGRADES if m.upgrading else m.NAMES)[i],m.available(g,i)])
    if state!=previous:
        browser.render(JSON.stringify(state))
        previous=state
    if OS.has_feature("web"):
        var size=Vector2(browser.width,browser.height)
        if size!=v.VIEW: v.resize_touch(size)
