extends RefCounted

const Regions=preload("res://game/regions.gd")
const TABS=["Runs","Bestiary","Recipes","Lore"]
const TIPS=["","Step away from the rush.","Jump past the charge.","Watch the spread of shots."]

const GROUND=302
const HEARTH=preload("res://game/hearth.png")
const FORMS=[0,2,3,4,5,6]
const POSES=144
const COLUMNS=24

# Ordinary idles have only a few distinct silhouettes. Use the dedicated
# camp drawings at native size, mirrored about their planted foot.
static func camp_cell(kind,t):
    var pose=posmod(floori(t*POSES+.00001)+kind*37,POSES)
    var row=FORMS.find(kind)*(POSES/COLUMNS)+pose/COLUMNS
    return Rect2(pose%COLUMNS*64,row*64,64,64)

static func companion(v,kind,side,p,t,zoom=1):
    if kind in v.Run.NATIVE_FORMS:
        v.glow(p-Vector2(0,15),28,"7ac49d55")
        v.sprite(kind,3,Vector2(side,0),p,"idle",v.motion.idle_frame(t,kind),zoom,Color.WHITE)
        return
    if kind==1:
        v.flight(3,Vector2(side,0),p,"idle",0,1.5,Color.WHITE,0)
        return
    v.draw_set_transform(p.round(),0,Vector2(side,1)*zoom)
    v.draw_texture_rect_region(HEARTH,Rect2(-32,-56,64,64),camp_cell(kind,t))
    v.draw_set_transform(Vector2.ZERO)


# The first five pixels of each cave column are grass above the collision line.
static func bank(v,right):
    for i in 9:
        var x=624-i*16 if right else i*16
        var y=GROUND+[0,12,29][maxi(0,i-6)]
        var col=(i*3+int(right))%4
        v.draw_texture_rect_region(v.art.tiles,Rect2(x,y-5,16,64),Rect2(col*16,0,16,64))
    var x=630 if right else 9
    v.draw_texture_rect_region(v.art.fragments,Rect2(x-16,GROUND-31,32,32),v.scenery.cell(18,32))

static func hearth(v,t,companions):
    bank(v,false)
    bank(v,true)
    v.glow(Vector2(91,288),70+4*sin(t*6),"ff9b498c")
    v.shadow(Vector2(91,GROUND),17)
    for i in 6:
        var x=76+i*5
        var y=299+int(i in [2,3])
        v.box(x,y,6,4,"34273a")
        v.box(x+1,y-1,4,3,"986051")
        v.box(x+1,y-1,3,1,"ffc667")
    for i in 3:
        var x=82+i*7
        var h=roundi(12+sin(t*8+i*2)*4)+int(i==1)*7
        for j in h:
            var w=roundi((1.0-float(j)/h)*4)
            v.box(x-w+sin(t*6+j*.2)*j*.13,298-j,2*w+1,1,"ff813e" if j>5 else "ffe39a")
    for i in 5:
        var drift=fposmod(t*12+i*8,40)
        v.box(90+sin(t+i)*8,283-drift,1,2,v.GOLD)
    var slime=Vector2(49,GROUND)
    v.shadow(slime,18)
    companion(v,0,1,slime,t)
    var ground=companions.filter(func(id): return id not in [1,4,v.Run.STORM_GULL])
    # The second pair settles on a shelf above the fire.
    if ground.size()>2:
        for i in 7:
            v.draw_texture_rect_region(v.art.tiles,Rect2(i*16,214,16,32),Rect2(i%4*16,64,16,32))
    if ground.size()>4:
        for i in 7:
            v.draw_texture_rect_region(v.art.tiles,Rect2(528+i*16,214,16,32),Rect2(i%4*16,64,16,32))
    for i in ground.size():
        var left=i in [2,3]
        var pair=mini(2,ground.size()-i+i%2)
        var x=(57 if left else 573)+(i%2-(pair-1)*.5)*50
        var p=Vector2(x,219 if i>=2 else GROUND)
        v.shadow(p,16)
        companion(v,ground[i],1 if left else -1,p,t)
    for id in [1,4,v.Run.STORM_GULL]:
        if id not in companions: continue
        var left=id==4
        var p=Vector2(76 if left else 570, (155 if ground.size()>2 else 246) if left else 237)
        if ground.size()>4 and id==1: p.y=155
        if id==v.Run.STORM_GULL: p=Vector2(580,(99 if ground.size()>4 else 158)+sin(t*3)*5)
        if id==1: p+=Vector2(sin(t+id)*7,sin(t*2+id)*5)
        companion(v,id,1 if left else -1,p,t)

static func touch_hearth(v,t,companions):
    var p=Vector2(v.VIEW.x/2,260)
    v.glow(p-Vector2(0,44),105,"61ffc565")
    for i in 6:
        v.draw_texture_rect_region(v.art.tiles,Rect2(56+i*48,245,48,96),Rect2(i%4*16,64,16,32))
    var count=0
    for id in companions:
        if id==v.Run.STORM_GULL:
            companion(v,id,-1,p+Vector2(0,-92+sin(t*3)*4),t)
        elif id in [1,4]:
            var side=1 if id==1 else -1
            var at=p+Vector2(100*side,-68+(sin(t*2+id)*5 if id==1 else 0))
            companion(v,id,-side,at,t)
        else:
            var side=1 if count%2 else -1
            var at=p+Vector2([65,102,137][count/2]*side,0)
            v.shadow(at,17)
            companion(v,id,-side,at,t)
            count+=1
    v.shadow(p,50)
    companion(v,0,1,p,t,3)

static func runs(v,camp,n):
    var rows=v.book.journal
    var start=clampi(n-1,0,maxi(0,rows.size()-3))
    v.label_at(154,158,"Seed       Mode         Deepest     Guardians",v.DIM)
    for i in range(start,mini(start+3,rows.size())):
        var row=rows[i]
        var y=177+18*(i-start)
        if i==n:
            v.box(144,y-5,352,17,"204052")
            v.box(144,y-5,3,17,v.GOLD)
        v.label_at(154,y,str(row.seed),v.IVORY)
        v.label_at(220,y,row.mode,v.IVORY)
        v.label_at(298,y,"Floor "+str(row.depth),v.IVORY)
        v.label_at(383,y,"%d / %d"%[row.guardians,v.Run.LAST_FLOOR],v.GOLD)
    var row=rows[n]
    if row.id not in camp.records:
        v.label_at(320,263,"Archived run / No field notes",v.DIM,1,true)
        return
    var r=camp.records[row.id]
    var state="In camp"
    if r.won: state="Victory"
    elif row.mode=="Hard" and r.deaths: state="Run ended"
    elif v.book.slot.get("id")!=row.id: state="Archived"
    var time=int(r.seconds)
    v.label_at(320,241,"%s    %d:%02d    Deaths %d"%[state,time/60,time%60,r.deaths],v.AQUA,1,true)
    v.weapon_art(r.weapon,175,270,48)
    v.label_at(216,257,v.Run.WEAPONS[r.weapon].name+" / "+v.Run.FORMS[v.Run.body_id(r.form,row.get("variants",0))],v.IVORY)
    v.label_at(216,275,"Last seen in "+Regions.NAMES[r.region],v.DIM)

static func beast(v,camp,n):
    var id=camp.creatures.keys()[n]
    var f=camp.creatures[id]
    var hue=Regions.HUE[f.region]
    v.glow(Vector2(207,222),78,hue+"60")
    v.box(167,260,80,2,hue)
    v.label_at(268,168,camp.name_for(id),v.IVORY,2)
    v.label_at(268,197,Regions.NAMES[f.region]+" / Floor "+str(f.depth),hue)
    v.label_at(268,214,"Seed %d / %s"%[f.seed,f.room],v.DIM)
    var boss=id>=Regions.SPECIES.size()
    var status="Defeated" if f.defeated else "Sighted"
    var role="Guardian" if boss else v.Run.PARTS[f.kind]+" family"
    v.label_at(268,239,status+" / "+role,v.GOLD)
    v.label_at(268,259,"Watch for the opening." if boss else TIPS[f.kind],v.IVORY)
    # Sprite helpers reset the transform. Draw the portrait last in canvas
    # space so it also fits the 400px phone viewport.
    var offset=Vector2((v.VIEW.x-640)*.5,0)
    var p=Vector2(207,257)+offset
    if id>=0:
        var light=v.motion.LIGHT.get(id,1.0)
        v.motion.draw(v,id,v.motion.idle_frame(v.visual_time),p,1,2.0,Color(light,light,light))
    else: v.sprite(-id,0,Vector2.RIGHT,p,"idle",v.idle_frame(-id),2,Color.WHITE)
    v.draw_set_transform(offset)

static func recipe(v,camp,n):
    var id=camp.recipes[n]
    var w=v.Run.WEAPONS[id]
    v.glow(Vector2(210,218),60,w.color+"50")
    v.weapon_art(id,210,217,72)
    v.label_at(266,171,w.name,w.color,2)
    var parts=[]
    for part in w.parts: parts.append(v.Run.PARTS[part])
    v.label_at(266,206," + ".join(parts) if parts else "Starting weapon",v.IVORY)
    for i in w.parts.size(): v.part_icon(w.parts[i],266+i*15,224)
    v.label_at(266,247,"LV 1 hit %d / Reach %d px"%[v.Run.Abilities.power_at(id,0),w.reach],v.DIM)
    v.label_at(266,264,"Cooldown %.2f s"%w.cooldown,v.DIM)

static func lore(v,camp,n):
    var chapter=camp.records_read[n]
    var story=v.Run.Lanterns
    v.glow(Vector2(176,216),45,"69e7ad35")
    v.LanternView.glint(v,Vector2(174,213),14,v.AQUA)
    v.LanternView.glint(v,Vector2(174,213),11,v.INK)
    v.label_at(174,210,"%02d"%(1+chapter),v.GOLD,1,true)
    v.label_at(211,158,story.TITLES[chapter],v.GOLD,2)
    var y=184
    for entry in story.RECORDS[chapter]:
        for line in v.LanternView.lines(entry,47):
            v.label_at(211,y,line,v.IVORY)
            y+=12
        y+=7

static func draw(v,title):
    var camp=title.camp
    var n=title.offset
    var count=title.count(v.book)
    v.panel(128,106,384,201)
    for i in TABS.size():
        var x=182+92*i
        if i==title.tab:
            v.box(x-45,116,90,24,"17434d")
            v.box(x-45,140,90,2,v.GOLD)
        v.label_at(x,124,TABS[i],v.GOLD if i==title.tab else v.DIM,1,true)
    if count==0:
        var prompt=["Your first cave awaits.","Meet a creature to record it.","Equip a weapon to learn its recipe.","Read a gold pillar on the main path."][title.tab]
        v.label_at(320,205,prompt,v.IVORY,1,true)
        v.label_at(320,229,"Discoveries stay here after defeat.",v.DIM,1,true)
    else:
        match title.tab:
            0: runs(v,camp,n)
            1: beast(v,camp,n)
            2: recipe(v,camp,n)
            3: lore(v,camp,n)
        v.label_at(320,291,"%d / %d"%[n+1,count],v.DIM,1,true)
    if not v.touch.browser:
        v.label_at(320,321,"{weapon} {form} Pages    {move} Entries    {back} Back",v.IVORY,1,true)
    if camp.read_only or v.book.write_failed:
        v.label_at(320,344,"Field notes unavailable" if camp.read_only else "Local save failed",v.GOLD,1,true)
