extends RefCounted

const Checkpoints=preload("res://game/checkpoints.gd")
const RULES=[
    ["Keep progress. Return to shrine or floor start.","Unlimited guardian retries."],
    ["Death resets this floor. Earlier floors stay.","One guardian retry, then reset this floor."],
    ["Any death ends the run, even against a guardian.","Only the journal survives."]]
const DURATION=2.8
var pool
var page="opening"
var cursor=0
var age=0.0
var lock=0.0
var difficulty="Normal"
var offset=0
var tab=0
var settings=preload("res://game/settings.gd").new()
var camp=preload("res://game/camp.gd").new()
var companions=[]
const CampView=preload("res://game/camp_view.gd")
var launcher=OS.has_feature("native_release") and "--play" in OS.get_cmdline_user_args()
var logo=load("res://native/logo.png") if OS.has_feature("native_release") else null

func count(book):
    return [book.journal.size(),camp.creatures.size(),camp.recipes.size(),camp.records_read.size()][tab]

func home(book):
    companions=camp.unlocked_forms(book)
    tab=0
    page="home"
    cursor=int(book.slot.is_empty())
    # Returning from the journal keeps the visible companions in phase.
    age=maxf(age,DURATION)
    offset=0
    lock=.22

func tick(dt,v):
    age+=dt
    lock=maxf(0,lock-dt)
    if page=="opening" and age>=DURATION: home(v.book)
    elif page=="pool": pool.tick(v,dt)

func awaken(v):
    pool=preload("res://game/spawning_pool.gd").new()
    page="pool"
    v.score.play_effect("magic",.72)

func choose(v,k):
    if page=="pool":
        pool.choose(v,k)
        return
    if page in ["settings","restore"]:
        settings.choose(v,k)
        return
    var book=v.book
    var accept=k in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]
    var back=k in [KEY_ESCAPE,KEY_X]
    if page=="opening":
        if accept or back: home(book)
        return
    if back:
        if page=="home" and OS.has_feature("lan_browser") and lock<=0:
            v.get_tree().change_scene_to_file.call_deferred("res://native/launcher.tscn")
            return
        if page=="home" and launcher and lock<=0:
            v.get_tree().quit(11)
            return
        home(book)
        return
    var step=int(k in [KEY_DOWN,KEY_S])-int(k in [KEY_UP,KEY_W])
    if page=="journal":
        var turn=int(k in [KEY_RIGHT,KEY_E])-int(k in [KEY_LEFT,KEY_Q])
        if turn:
            tab=posmod(tab+turn,CampView.TABS.size())
            offset=0
        offset=posmod(offset+step,maxi(1,count(book)))
        if accept: home(book)
        return
    if step:
        var first=int(page=="home" and book.slot.is_empty())
        cursor=first+posmod(cursor-first+step,(2 if page=="replace" else 4 if page=="home" else 3)-first)
        v.score.cue("leap")
    if not accept or lock>0: return
    lock=.22
    match page:
        "home":
            if cursor==0 and book.slot: v.resume_run()
            elif cursor==1:
                page="difficulty"
                cursor=1
            elif cursor==2: page="journal"
            elif cursor==3: settings.open(v,false)
        "difficulty":
            difficulty=Checkpoints.MODES[cursor]
            if book.slot:
                page="replace"
                cursor=0
            else: awaken(v)
        "replace":
            if cursor==0: home(book)
            else: awaken(v)

func draw_light(v,p,lit):
    v.glow(p,35+lit*114+8*sin(age*3),"66ffd98c")
    v.glow(p,18,"b9ffe1")
    v.box(p.x-2,p.y-4,5,9,v.AQUA)
    v.box(p.x-4,p.y-2,9,5,v.AQUA)
    v.box(p.x-1,p.y-2,3,5,v.IVORY)

func draw(v):
    var lit=smoothstep(.35,1.9,age)
    v.box(0,0,640,360,v.INK)
    v.draw_texture_rect_region(v.art.worlds,Rect2(0,0,640,360),Rect2(0,0,512,288),Color(.76,.91,1,lit))
    v.box(0,0,640,360,"05091b52")
    var rise=smoothstep(0,1.55,age)
    var p=Vector2(320+sin(rise*TAU)*46,288-246*rise+sin(age*2)*3).round()
    for i in range(48):
        var x=fposmod(i*149+sin(i+age*.7)*9,640)
        var y=fposmod(i*67-age*(4+i%8),360)
        var alpha=lit*(.35+.3*sin(age*2+i))
        v.box(x,y,2,2,Color(.55,1,.81,alpha))
    if page=="pool":
        v.draw_set_transform(Vector2.ZERO)
        pool.draw(v,p)
        return
    draw_light(v,p,lit)
    if logo:
        var appear=smoothstep(1.1,1.95,age)
        v.draw_texture_rect(logo,Rect2(173,roundi(26-10*appear),294,84),false,Color(1,1,1,appear))
    else:
        var title="Mosslight".left(clampi(int((age-1.25)*12),0,9))
        v.label_at(185,61,title,v.AQUA,5)
    if page in ["settings","restore"]:
        settings.draw(v)
        return
    if page in ["home","journal"] and not v.touch.browser: CampView.hearth(v,v.visual_time,companions)
    if v.touch.browser and page!="journal":
        if v.book.write_failed: v.label_at(320,322,"Local save failed",v.GOLD,1,true)
        return
    if page=="opening":
        v.label_at(320,326,"{confirm} Skip",v.IVORY,1,true)
        return
    var book=v.book
    var slot=book.slot
    if page=="journal":
        CampView.draw(v,self)
        return
    var rows=["Continue","New Run","Camp Journal","Settings"]
    var lines=[]
    if page=="difficulty":
        rows=Checkpoints.MODES
        lines=RULES[cursor]
    elif page=="replace":
        rows=["Keep run","Replace"]
        lines=["Start on "+difficulty+" and erase the saved checkpoint?","Your journal will stay."]
    elif cursor==2:
        lines=["%d creatures    /    %d recipes"%[camp.creatures.size(),camp.recipes.size()],"Discoveries stay here after defeat."]
    elif slot:
        lines=["%s    /    Floor %d    /    Seed %d"%[slot.mode,slot.depth,slot.seed]]
    var extra=33 if page=="home" else 0
    v.panel(185,126,270,115+extra)
    for i in range(rows.size()):
        var y=143+i*33+(16 if rows.size()==2 else 0)
        var color="738398" if page=="home" and i==0 and not slot else v.IVORY
        if i==cursor:
            v.box(195,y-7,250,29,"17434d")
            for x in [208,431]:
                v.box(x,y+5,5,5,v.GOLD)
                v.glow(Vector2(x+2,y+7),13,"ffc56b60")
            color=v.AQUA
        v.label_at(320,y,rows[i],color,2,true)
    if lines:
        v.box(143,251+extra,354,12+lines.size()*15,"060e20e6")
        for i in range(lines.size()): v.label_at(320,260+extra+i*15,lines[i],v.IVORY,1,true)
    var hint="{move} Choose    {confirm} Select"
    if page!="home": hint+="    {back} Back"
    elif OS.has_feature("lan_browser"): hint+="    {back} LAN games"
    elif launcher: hint+="    {back} Versions"
    v.label_at(320,326,hint,v.IVORY,1,true)
    if logo and page=="home":
        v.label_at(12,342,v.get_tree().get_meta("mosslight_version",""),v.DIM)
    if book.write_failed: v.label_at(320,345,"Local save failed",v.GOLD,1,true)
