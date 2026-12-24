extends RefCounted

# Each room owns one small optional space. Only the logical step persists.
# Geometry and camera bounds are rebuilt from the current projection.
enum { STONE, SEEDS, ORE }
const KINDS=["stone","seeds","ore"]
const NAMES=["Weight garden","Three seeds","Glowmoth vein"]
const STATIONS=[128,192,256]
const OPEN=3
const CLAIMED=4
const Art=preload("res://game/grove_art.gd")
const TRACK_START=144
const STRIDE=48
const GATE=304
var sites={}
var state={}
var inside=false
var changed_at=-INF
var terrain={}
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
    changed_at=-INF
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
        bounds=c.rooms[r]
        origin=Vector2(ceilf(bounds.end.x/16)*16+480,128 if g.top else c.FLOOR_Y)
        c.rooms[r]=Rect2(origin-Vector2(0,176),Vector2(448,240))
        # Paint the continuous floor behind the moving press and gate.
        terrain.clear()
        for x in range(0,448,16):
            for y in rows(g):
                terrain[cell_at(g,x,y)]=posmod(x/16+y/16,4) if g.top else true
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

func rows(g):
    return range(-48,48,16) if g.top else range(-160,0,16)

func cell_at(g,x,y):
    var p=origin+Vector2(x,y)
    return Vector2i(p/16) if g.top else g.cave.cell_at(p)

func build(g):
    var r=g.checkpoint
    var c=g.cave
    var phase=step_at(r)
    var kind=sites[r].kind
    c.cells[r]=terrain.duplicate()
    if phase<OPEN:
        for y in rows(g):
            c.cells[r].erase(cell_at(g,GATE,y))
            if kind==STONE: c.cells[r].erase(cell_at(g,weight(phase),y))
    if not g.top and phase>=OPEN and not ledge:
        ledge=Rect2(origin+Vector2(336,-48),Vector2(96,24))
        c.terraces[r].append(ledge)

func update(g,value):
    var room=g.checkpoint
    changed_at=g.elapsed
    state[sites[room].id]=value
    build(g)
    g.burst(g.pos,"8debbd",10)
    if value==OPEN: g.tell("Vines open / Reach the bloom")
    g.mechanism_changed.emit()

static func weight(phase):
    return TRACK_START+STRIDE*mini(phase,OPEN)

func bloom(g):
    return origin+Vector2(384,0 if g.top else -48)

# A single reach check drives the prompt, touch button and Use action.
# The press spans the whole lane. Bulbs and the sprout have point targets.
func target(g):
    if not g.ground: return ""
    if g.pos.distance_to(portal(g))<24: return "Back" if inside else "Enter"
    if not inside: return ""
    var phase=step_at(g.checkpoint)
    if phase>=OPEN:
        return "Gather" if phase==OPEN and g.pos.distance_to(bloom(g))<25 else ""
    var p=g.pos-origin
    match sites[g.checkpoint].kind:
        STONE:
            var gap=weight(phase)-p.x
            if gap>=0 and gap<=32: return "Push"
        SEEDS:
            if seed_at(p)>=0: return "Wake"
        ORE:
            if phase==2 and p.distance_to(Vector2(256,0))<25: return "Water"
    return ""

func seed_at(p):
    for i in STATIONS.size():
        if p.distance_to(Vector2(STATIONS[i],0))<25: return i
    return -1

func use(g):
    var action=target(g)
    if not action: return inside
    var phase=step_at(g.checkpoint)
    match action:
        "Enter","Back": transfer(g)
        "Push","Water": update(g,phase+1)
        "Gather":
            for part in [1,2,3]: g.bag[part]+=1
            g.hp=g.max_hp
            update(g,CLAIMED)
            g.tell("Bloom / Full heal and one of each part")
        "Wake":
            var correct=pattern[phase]==seed_at(g.pos-origin)
            update(g,phase+1 if correct else 0)
            if not correct: g.tell("Seeds reset / Follow the numbers")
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
    if phase==OPEN:
        if not g.top and g.pos.y>origin.y-24: return "{jump} Jump onto the bloom shelf"
        return "Reach the bloom / {door} Gather"
    match sites[r].kind:
        STONE: return "Move right / {door} Push onto plate  %d/3"%phase
        SEEDS: return "{door} Wake seed %d"%[phase+1]
        _: return "{attack} Break the vein  %d/2"%phase if phase<2 else "{door} Water the sprout"

func draw(v,g):
    var door=portal(g)
    if not door.is_finite(): return
    Art.draw(v,g,self,(door-v.origin).round())
