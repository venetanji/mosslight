extends RefCounted

# Each room owns one small optional space. Only the logical step persists.
# Geometry and camera bounds are rebuilt from the current projection.
enum { STONE, SEEDS, ORE }
const KINDS=["stone","seeds","ore"]
const NAMES=["Weight garden","Three seeds","Glowmoth vein"]
const STATIONS=[128,192,256]
const OPEN=3
const CLAIMED=4
var sites={}
var state={}
var inside=false
var original_cells
var bounds
var origin
var ledge
var pattern=[2,0,1]

static func manifest(c):
    var w=c.west
    var result={}
    if not w: return result
    for room in [w.fork]+w.prizes.keys():
        var kind=STONE if room==w.fork else SEEDS if room in w.north else ORE
        var p=c.grid[room]
        result[room]={kind=kind,id="r%d.%d/grove/%s"%[p.x,p.y,KINDS[kind]]}
    return result

func _init(c,seed_number):
    sites=manifest(c)
    for site in sites.values(): state[site.id]=0
    var dice=RandomNumberGenerator.new()
    dice.seed=seed_number*659+c.stage*17
    for i in [2,1]:
        var j=dice.randi_range(0,i)
        var other=pattern[i]
        pattern[i]=pattern[j]
        pattern[j]=other

func valid(data):
    if not data is Dictionary or data.size()!=state.size(): return false
    for id in state:
        if not data.get(id) is int or data[id] not in range(CLAIMED+1): return false
    return true

func step_at(r):
    return state[sites[r].id]

func portal(g):
    var r=g.checkpoint
    if r not in sites or r not in g.cave.routes or not g.room_clear(): return Vector2.INF
    if inside: return origin+Vector2(48,0)
    var plan=g.cave.routes[r]
    return (plan.overhead if g.top else plan.side)[plan.reward]

func transfer(g):
    toggle_space(g)
    arrive(g)

# Toggle shared geometry once, then place each participating actor.
func toggle_space(g):
    var c=g.cave
    var r=g.checkpoint
    if inside:
        if ledge: c.terraces[r].erase(ledge)
        ledge=null
        c.cells[r]=original_cells
        original_cells=null
        c.rooms[r]=bounds
        inside=false
    else:
        inside=true
        original_cells=c.cells[r]
        c.cells[r]={}
        bounds=c.rooms[r]
        origin=Vector2(ceilf(bounds.end.x/16)*16+480,128 if g.top else c.FLOOR_Y)
        c.rooms[r]=Rect2(origin-Vector2(0,176),Vector2(448,240))
        build(g)

func arrive(g):
    g.pos=portal(g)
    g.safe_ground=g.pos
    g.bank=g.pos
    g.speed=Vector2.ZERO
    g.recoil=Vector2.ZERO
    g.ground=true
    g.jump_time=-1
    g.jumped=0
    g.buffer=0
    g.hop=0
    g.dash=0
    g.dive=0
    g.bolts.clear()
    g.room_entered.emit()

func build(g):
    var r=g.checkpoint
    var c=g.cave
    var phase=step_at(r)
    var kind=sites[r].kind
    for x in range(0,448,16):
        # A full-height wall stops a dive or a double jump. The stone
        # advances one tile pair per push and cannot trap its operator.
        var solid=phase<OPEN and (x==304 or (kind==STONE and x==144+phase*48))
        for y in range(-48 if g.top else -160,48 if g.top else 0,16):
            var p=origin+Vector2(x,y)
            var cell=Vector2i(p/16) if g.top else c.cell_at(p)
            if solid: c.cells[r].erase(cell)
            else: c.cells[r][cell]=posmod(x/16+y/16,4) if g.top else true
    if not g.top and phase>=OPEN and not ledge:
        ledge=Rect2(origin+Vector2(336,-48),Vector2(96,24))
        c.terraces[r].append(ledge)

func update(g,value):
    var room=g.checkpoint
    state[sites[room].id]=value
    build(g)
    g.burst(g.pos,"8debbd",10)
    if value==OPEN: g.tell("Vines open / Reach the bloom")
    g.mechanism_changed.emit()

func use(g):
    if g.ground and g.pos.distance_to(portal(g))<24:
        transfer(g)
        return true
    if not inside: return false
    if not g.ground: return true
    var p=g.pos-origin
    var phase=step_at(g.checkpoint)
    if phase>=OPEN:
        if phase==OPEN and p.distance_to(Vector2(384,0 if g.top else -48))<25:
            for part in [1,2,3]: g.bag[part]+=1
            g.hp=g.max_hp
            update(g,CLAIMED)
            g.tell("Bloom / Full heal and one of each part")
        return true
    if absf(p.y)>26: return true
    match sites[g.checkpoint].kind:
        STONE:
            if absf(p.x-(144+phase*48))<32: update(g,phase+1)
        SEEDS:
            for i in STATIONS.size():
                if absf(p.x-STATIONS[i])>=22: continue
                var next=phase+1 if pattern[phase]==i else 0
                update(g,next)
                if next==0: g.tell("Seeds reset / Follow the numbers")
                break
        ORE:
            if phase==2 and absf(p.x-256)<24: update(g,OPEN)
    return true

func strike(g):
    if not inside or sites[g.checkpoint].kind!=ORE or "ore" in g.struck: return
    var phase=step_at(g.checkpoint)
    var d=origin+Vector2(176,0)-g.pos
    if phase>=2 or d.length()>g.WEAPONS[g.weapon].reach+8 or d.dot(g.aim)<0: return
    g.struck.append("ore")
    update(g,phase+1)
    if phase==1: g.tell("Glowmoth freed / Water the sprout")

func hint(g):
    var r=g.checkpoint
    var phase=step_at(r)
    if phase==CLAIMED: return "Bloom collected / Return left"
    if phase==OPEN: return "Reach the bloom / {door} Gather"
    match sites[r].kind:
        STONE: return "{door} Push the stone onto the plate"
        SEEDS: return "{door} Wake seed %d"%[phase+1]
        _: return "{attack} Break the vein" if phase<2 else "{door} Water the sprout"

func draw(v,g):
    var r=g.checkpoint
    var door=portal(g)
    if not door.is_finite(): return
    var at=(door-v.origin).round()
    var phase=step_at(r)
    var kind=sites[r].kind
    v.glow(at-Vector2(0,12),32,"74e2bc66")
    v.box(at.x-10,at.y-24,20,24,"20434a")
    v.box(at.x-7,at.y-21,14,21,"0f1c2b")
    for i in 3: v.box(at.x-5+i*4,at.y-23,3,3,"9df5ae")
    if not inside:
        if g.pos.distance_to(door)<92: v.label_at(at.x,at.y-62,NAMES[kind],v.AQUA,1,true)
        return
    var base=(origin-v.origin).round()
    var y=base.y
    var x=base.x
    # Keep the instruction below the chamber, away from the vine,
    # room notices and the interaction glyph above the arch.
    var msg=hint(g)
    var half=ceilf(v.label_width(v.label_parts(msg))*.5)+6
    v.box(v.VIEW.x*.5-half,v.VIEW.y-63,half*2,18,"081227ec")
    v.label_at(v.VIEW.x*.5,v.VIEW.y-58,msg,v.IVORY,1,true)
    v.label_at(at.x,at.y-62,"Back",v.AQUA,1,true)
    if phase<OPEN:
        for i in range(0,96 if g.top else 160,7):
            var h=y-i+(40 if g.top else -5)
            v.box(x+303,h,18,7,"387357")
            v.box(x+301+i%13,h-3,11,5,"90d878")
    if kind==STONE:
        v.box(x+275,y-3,29,4,"ffc168")
        var bx=x+144+48*mini(phase,3)
        v.box(bx-3,y-25,22,25,"617594")
        v.box(bx,y-23,14,19,"becacf")
        v.box(bx+6,y-18,4,9,"436478")
    elif kind==SEEDS:
        for i in 3:
            var px=x+STATIONS[i]
            var lit=pattern.find(i)<phase
            if lit: v.glow(Vector2(px,y-10),23,"84ff8677")
            v.box(px-8,y-15,16,15,"55995b" if lit else "695451")
            v.label_at(px,y-13,str(pattern.find(i)+1),v.IVORY,1,true)
    else:
        for i in range(maxi(0,2-phase)):
            v.box(x+165+i*12,y-20-i*7,11,20+i*7,"aa83ef")
            v.box(x+166+i*12,y-20-i*7,3,13,"ecc8ff")
        var moth=Vector2(x+176 if phase<2 else x+256,y-22+roundf(4*sin(g.elapsed*4)))
        v.glow(moth,16,"f9d06799")
        v.box(moth.x-5,moth.y,11,3,"ffe5ab")
        v.box(x+253,y-12,6,12,"71bc76")
    if phase>=OPEN:
        var height=0 if g.top else 48
        if height: v.box(x+336,y-height,96,6,"71bc76")
        if phase==OPEN:
            var bud=Vector2(x+384,y-height-9)
            v.glow(bud,28,"ffce5577")
            v.icon(0,bud-Vector2(4,4))
