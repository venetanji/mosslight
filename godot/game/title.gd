extends RefCounted

const Checkpoints=preload("res://game/checkpoints.gd")
const RULES=[
    ["Keep progress. Return to shrine or floor start.","Unlimited guardian retries."],
    ["Death resets this floor. Earlier floors stay.","One guardian retry, then reset this floor."],
    ["Any death ends the run, even against a guardian.","Only the journal survives."]]
const DURATION=2.8
var page="opening"
var cursor=0
var age=0.0
var lock=0.0
var difficulty="Normal"
var offset=0
var launcher=OS.has_feature("native_release") and "--play" in OS.get_cmdline_user_args()
var logo=load("res://native/logo.png") if OS.has_feature("native_release") else null

func home(book):
    page="home"
    cursor=int(book.slot.is_empty())
    age=DURATION
    offset=0
    lock=.22

func tick(dt,book):
    age+=dt
    lock=maxf(0,lock-dt)
    if page=="opening" and age>=DURATION: home(book)

func choose(v,k):
    var book=v.book
    var accept=k in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]
    var back=k in [KEY_ESCAPE,KEY_X]
    if page=="opening":
        if accept or back: home(book)
        return
    if back:
        if page=="home" and launcher and lock<=0:
            v.get_tree().quit(11)
            return
        home(book)
        return
    var step=int(k in [KEY_DOWN,KEY_S])-int(k in [KEY_UP,KEY_W])
    if page=="journal":
        offset=clampi(offset+step,0,maxi(0,book.journal.size()-6))
        if accept: home(book)
        return
    if step:
        var first=int(page=="home" and book.slot.is_empty())
        cursor=first+posmod(cursor-first+step,(2 if page=="replace" else 3)-first)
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
        "difficulty":
            difficulty=Checkpoints.MODES[cursor]
            if book.slot:
                page="replace"
                cursor=0
            else: v.new_run(difficulty)
        "replace":
            if cursor==0: home(book)
            else: v.new_run(difficulty)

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
    v.glow(p,35+lit*114+8*sin(age*3),"66ffd98c")
    v.glow(p,18,"b9ffe1")
    v.box(p.x-2,p.y-4,5,9,v.AQUA)
    v.box(p.x-4,p.y-2,9,5,v.AQUA)
    v.box(p.x-1,p.y-2,3,5,v.IVORY)
    if logo:
        var appear=smoothstep(1.1,1.95,age)
        v.draw_texture_rect(logo,Rect2(173,roundi(26-10*appear),294,84),false,Color(1,1,1,appear))
    else:
        var title="Mosslight".left(clampi(int((age-1.25)*12),0,9))
        v.label_at(185,61,title,v.AQUA,5)
    if v.touch.browser and page!="journal":
        if v.book.write_failed: v.label_at(320,322,"Local save failed",v.GOLD,1,true)
        return
    if page=="opening":
        v.label_at(320,326,"{confirm} Skip",v.IVORY,1,true)
        return
    var book=v.book
    var slot=book.slot
    if page=="journal":
        v.panel(116,117,408,188)
        v.label_at(320,131,"Run Journal",v.GOLD,2,true)
        if book.journal.is_empty():
            v.label_at(320,207,"Your first cave awaits.",v.IVORY,1,true)
        else:
            v.label_at(159,161,"Seed       Mode         Deepest       Guardians",v.DIM)
            for i in range(mini(6,book.journal.size()-offset)):
                var r=book.journal[i+offset]
                var y=180+18*i
                v.label_at(159,y,str(r.seed),v.IVORY)
                v.label_at(225,y,r.mode,v.AQUA)
                v.label_at(303,y,"Floor "+str(r.depth),v.IVORY)
                v.label_at(387,y,"%d / 5"%r.guardians,v.GOLD)
            v.label_at(320,289,"%d - %d  /  %d"%[offset+1,mini(offset+6,book.journal.size()),book.journal.size()],v.DIM,1,true)
        if not v.touch.browser: v.label_at(320,326,"{move} Scroll    {back} Back",v.IVORY,1,true)
        return
    var rows=["Continue","New Run","Run Journal"]
    var lines=[]
    if page=="difficulty":
        rows=Checkpoints.MODES
        lines=RULES[cursor]
    elif page=="replace":
        rows=["Keep run","Replace"]
        lines=["Start on "+difficulty+" and erase the saved checkpoint?","Your journal will stay."]
    elif slot:
        lines=["%s    /    Floor %d    /    Seed %d"%[slot.mode,slot.depth,slot.seed]]
    v.panel(185,126,270,115)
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
        v.box(143,251,354,12+lines.size()*15,"060e20e6")
        for i in range(lines.size()): v.label_at(320,260+i*15,lines[i],v.IVORY,1,true)
    var hint="{move} Choose    {confirm} Select"
    if page!="home": hint+="    {back} Back"
    elif launcher: hint+="    {back} Versions"
    v.label_at(320,326,hint,v.IVORY,1,true)
    if logo and page=="home":
        v.label_at(12,342,v.get_tree().get_meta("mosslight_version",""),v.DIM)
    if book.write_failed: v.label_at(320,345,"Local save failed",v.GOLD,1,true)
