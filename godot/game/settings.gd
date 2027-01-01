extends RefCounted

const Backup=preload("res://game/backup.gd")
const ROWS=["Sound","Button icons","Camera shake","Basics","Minimap","Export save","Import save"]
const SUPPORT_URL="https://venetanji.github.io/mosslight/ios/"
const STORE_ROWS=["Privacy policy","Support"]
var store_links=OS.get_name()=="iOS"
var allow_shake=true
var basics=true
var minimap=true
var paused=false
var status=""
var backup=Backup.new()
var browser=JavaScriptBridge.get_interface("mosslightTransfer") if OS.has_feature("web") else null
var dialog
var waiting=false
var reconnect=""

func read(v):
    var p=v.book.read_file("settings",{})
    basics=v.intro
    if not p is Dictionary or p.get("version")!=1: return
    if p.get("icons") in v.pad.FAMILIES and not Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--glyphs=")):
        v.pad.preference=p.icons
    if p.get("shake") is bool: allow_shake=p.shake
    if p.get("basics") is bool: basics=p.basics
    if p.get("minimap") is bool: minimap=p.minimap
    if p.get("mute") is bool: v.score.muted=p.mute
    # Older settings contain only the master mute. Keep default levels
    # for absent, malformed or newly introduced channels.
    if p.get("levels") is Dictionary:
        for bus in v.score.CHANNELS:
            var value=p.levels.get(bus)
            if value is int and value>=0 and value<=100: v.score.set_level(bus,value)
    if p.get("reduced_audio") is bool and "--reduced-audio" not in OS.get_cmdline_user_args():
        v.score.reduced=p.reduced_audio

func save(v):
    if v.direct or (v.art_browser and v.art_browser.pixelDemo): return
    v.book.write_file("settings",{version=1,icons=v.pad.preference,shake=allow_shake,basics=basics,minimap=minimap,
        mute=v.score.muted,levels=v.score.levels.duplicate(),reduced_audio=v.score.reduced})

func open(v,from_pause):
    paused=from_pause
    status=""
    v.title.cursor=0
    v.title.page="settings"
    v.title.lock=.15

func labels(v):
    var icons={"auto":"Auto","ps":"PlayStation","xbox":"Xbox"}
    return ["Off" if v.score.muted else "On",icons[v.pad.preference],"On" if allow_shake else "Off",
        "On" if basics else "Off","On" if minimap else "Off"]

func cancel(v):
    waiting=false
    backup.pending={}
    if v.title.page=="restore":
        open(v,false)
        status="Import cancelled"
    elif paused:
        v.title.page=""
        paused=false
    else: v.title.home(v.book)

func row_count():
    return 5 if paused and not store_links else ROWS.size()

func choose(v,k):
    var t=v.title
    if dialog: return
    if k in [KEY_X,KEY_ESCAPE,KEY_P]:
        cancel(v)
        return
    var confirm=t.page=="restore"
    var step=int(k in [KEY_DOWN,KEY_S])-int(k in [KEY_UP,KEY_W])
    if step:
        t.cursor=posmod(t.cursor+step,2 if confirm else row_count())
        return
    if k not in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER] or t.lock>0: return
    t.lock=.15
    if confirm:
        if t.cursor==0:
            cancel(v)
            return
        var result=backup.apply(v.book,t.camp)
        open(v,false)
        status="Save imported" if result else backup.error
        return
    status=""
    match t.cursor:
        0:
            v.score.muted=not v.score.muted
            if v.score.muted: v.score.silence()
        1: v.pad.preference=v.pad.FAMILIES[(v.pad.FAMILIES.find(v.pad.preference)+1)%v.pad.FAMILIES.size()]
        2: allow_shake=not allow_shake
        3:
            basics=not basics
            if paused and v.can_teach():
                if basics: v.begin_intro()
                else: v.finish_intro()
            elif basics: status="Basics on next opening room"
        4: minimap=not minimap
        5,6:
            if store_links:
                var url=SUPPORT_URL+"#privacy" if t.cursor==5 else SUPPORT_URL
                if OS.shell_open(url)!=OK: status="Could not open browser"
            elif not paused: transfer(v,t.cursor==6)
            return
        _: return
    save(v)

func stage(v,text):
    waiting=false
    if not backup.preview(text,v.book,v.title.camp):
        status=backup.error
        return
    v.title.page="restore"
    v.title.cursor=0
    v.title.lock=.25
    status=""

func poll(v):
    if not browser or not waiting: return
    var text=browser.take()
    if text is String:
        if text=="cancel":
            waiting=false
            status="Import cancelled"
        else: stage(v,text)

func transfer(v,loading):
    var text="" if loading else Backup.export_text(v.book,v.title.camp)
    if not loading and not text:
        status="Cannot export these records"
        return
    if browser:
        if loading:
            waiting=true
            status="Choose a Mosslight backup"
            browser.pick()
        else:
            JavaScriptBridge.download_buffer(text.to_utf8_buffer(),"Mosslight.moss","application/octet-stream")
            status="Download requested"
        return
    dialog=FileDialog.new()
    dialog.access=FileDialog.ACCESS_FILESYSTEM
    dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE if loading else FileDialog.FILE_MODE_SAVE_FILE
    dialog.use_native_dialog=true
    dialog.add_filter("*.moss","Mosslight backup")
    dialog.title="Import save" if loading else "Export save"
    v.add_child(dialog)
    dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
    if not loading: dialog.current_file="Mosslight.moss"
    dialog.canceled.connect(close_dialog)
    dialog.file_selected.connect(func(path):
        close_dialog()
        if loading:
            var f=FileAccess.open(path,FileAccess.READ)
            if not f or f.get_length()>Backup.MAX_FILE: status="Unreadable or oversized file"
            else: stage(v,f.get_as_text())
        else:
            if not path.to_lower().ends_with(".moss"):
                status="Use a .moss filename"
                return
            var f=FileAccess.open(path,FileAccess.WRITE)
            if not f:
                status="Could not export"
                return
            f.store_string(text)
            f.flush()
            status="Save exported" if f.get_error()==OK else "Could not export"
    )
    dialog.popup_centered_ratio(.8)

func close_dialog():
    dialog.hide()
    dialog.queue_free()
    dialog=null

func draw(v):
    var t=v.title
    v.panel(134,109,372,198)
    if t.page=="restore":
        var slot=backup.pending.slot
        v.label_at(320,124,"Import save?",v.GOLD,2,true)
        if slot:
            v.label_at(320,157,"%s / Floor %d / Seed %d"%[slot.mode,slot.depth,slot.seed],v.IVORY,1,true)
        v.label_at(320,177,"Replace Continue and merge history?" if slot else "Merge history and keep Continue?",v.GOLD,1,true)
        v.label_at(320,194,"Use a backup you trust.",v.DIM,1,true)
        for i in 2:
            if t.cursor==i: v.box(173,217+32*i,294,26,"17434d")
            v.label_at(320,222+32*i,["Cancel","Import"][i],v.AQUA if t.cursor==i else v.IVORY,2,true)
    else:
        var values=labels(v)
        for i in row_count():
            var y=120+i*22
            if t.cursor==i:
                v.box(146,y-4,348,21,"17434d")
                v.box(146,y-4,3,21,v.GOLD)
            var name=STORE_ROWS[i-5] if store_links and i>=5 else ROWS[i]
            v.label_at(160,y,name,v.AQUA if i==t.cursor else v.IVORY,2)
            if i<values.size(): v.label_at(473-values[i].length()*12,y,values[i],v.GOLD,2)
        var note=status
        if not note and store_links: note="Privacy and support open in your browser"
        if not note: note="Save transfer is on the title screen" if paused else "Backups include Continue and the journal"
        if v.book.write_failed: note="Local save failed"
        v.label_at(320,282,note,v.DIM,1,true)
    if not v.touch.browser: v.label_at(320,324,"{move} Choose    {confirm} Select    {back} Back",v.IVORY,1,true)
