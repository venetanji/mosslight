extends RefCounted

signal mixer_pressed(point)

# The browser owns pointer capture. Drain press edges even for taps that
# start and finish in one tick. Held actions never depend on keyboard focus.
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

func read(v):
    var events=browser.drain()
    if not events: return
    for event in events.split(" ",false):
        if event=="clear":
            move=Vector2.ZERO
            held.clear()
        elif event.begins_with("@"):
            move=Vector2(int(event[1])-1,int(event[2])-1).normalized()
        elif event.begins_with("-"):
            held.erase(event.substr(1))
        elif event.begins_with("mix,") and page(v)=="pause":
            var coords=event.split(",")
            mixer_pressed.emit(Vector2(float(coords[1]),float(coords[2]))*SIZE)
        elif event.begins_with("row"):
            v.title.cursor=int(event.substr(3))
            v.title.lock=0
            v.command(KEY_ENTER)
        elif event in KEYS:
            if event=="attack" and not v.title.page and v.game.mode=="play": v.game.cut_buffer=move.y
            if event in ["attack","dash","jump","door"]: held[event]=true
            if page(v)=="forge" and event in ["weapon","1","2","3"]:
                v.pad.choice=0 if event=="weapon" else int(event)
                v.queue_redraw()
                continue
            var key=KEYS[event]
            if page(v)=="forge": key=v.Loadout.key(v,key)
            elif event=="forge": v.pad.choice=1
            if key: v.command(key)
        if page(v)!=previous.get("page",""):
            held.clear()
            move=Vector2.ZERO
            break

func update(v):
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
