extends RefCounted

# The puzzle state is shared across projections, players and checkpoints.
# Geometry and camera bounds are rebuilt from the current projection.
enum { STONE, SEEDS, ORE }
const KINDS=["stone","seeds","ore"]
const NAMES=["Weight garden","Root choir","Glowmoth vein"]
const STATIONS=[108,160,212,264]
const LINKS=[0b0011,0b0111,0b1110,0b1100]
const LIT=0b1111
# Each opening board takes between two and four different switches to solve.
const BOARDS=[2,4,5,6,7,9,10,11,13,14]
const BOARD_BASE=5
const NOTCHES=[.24,.50,.76]
const WINDOWS=[.18,.15,.125]
var opening
var mirrored
var lane
const OPEN=3
const CLAIMED=4
const Art=preload("res://game/grove_art.gd")
const TRACK_START=144
const STRIDE=48
const GATE=304
var sites={}
var state={}
var inside=false
var in_flight=false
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
    # Keep the original shuffle in the party layout digest.
    for i in [2,1]:
        var j=dice.randi_range(0,i)
        var other=pattern[i]
        pattern[i]=pattern[j]
        pattern[j]=other
    opening=BOARDS[dice.randi_range(0,BOARDS.size()-1)]
    mirrored=dice.randi_range(0,1)==1
    lane=dice.randi_range(-1,1)*20

func valid(data):
    if not data is Dictionary or data.size()!=state.size(): return false
    for site in sites.values():
        var value=data.get(site.id)
        if not value is int or value<0: return false
        if value>CLAIMED and (site.kind!=SEEDS or value>=BOARD_BASE+LIT): return false
    return true

# Old checkpoints hold 0, 1 or 2 successful presses. Give partial boards
# correspondingly shorter solutions. New boards store the actual light mask.
func bulbs(r):
    var value=state[sites[r].id]
    if value>=BOARD_BASE: return value-BOARD_BASE
    return [opening,6,8,LIT,LIT][value]

func step_at(r):
    var value=state[sites[r].id]
    if value==1 and in_flight and sites[r].kind==ORE: return 2
    if value<BOARD_BASE: return value
    var mask=bulbs(r)
    var lit=0
    for i in 4: lit+=(mask>>i)&1
    return mini(lit,2)

func clock(g):
    var party=g.world.team.get_ref() if g.world.team else null
    return party.tick*party.DT if party else g.elapsed

func needle(g,phase):
    return pingpong(clock(g)*[.62,.71,.80][phase],1.0)

func aligned(g,phase):
    return absf(needle(g,phase)-NOTCHES[pattern[phase]])<=WINDOWS[phase]

func vein():
    return Vector2(260 if mirrored else 112,0)

# Targets use foot coordinates. In profile a held jump reaches the crest
# just after the first hoop. Overhead, hop and dash along the marked lane.
func hoop(top,second):
    var x=164+(48 if top else 52)*int(second)
    return Vector2(372-x if mirrored else x,lane if top else -72 if second else -46)

func flight(actors):
    var first=actors[0]
    var r=first.checkpoint
    if sites[r].kind!=ORE: return
    var phase=step_at(r)
    if phase not in [1,2]: return
    var airborne=false
    for g in actors:
        if g.ground or g.hp<=0: continue
        airborne=true
        if g.pos.distance_to(origin+hoop(g.top,phase==2))>19: continue
        if phase==2 and g.dash<=0 and not g.sprinting: continue
        # Do not checkpoint in midair. A new party epoch at the first hoop
        # would clear buffered dash inputs and pause for network acknowledgments.
        if phase==1:
            in_flight=true
            g.burst(g.pos,"ffce76",9)
            g.sound.emit("moth_wings")
        else:
            in_flight=false
            update(g,OPEN)
        return
    if in_flight and not airborne:
        in_flight=false
        first.burst(origin+hoop(first.top,false),"ffce76",6)

func portal(g):
    var r=g.checkpoint
    if r not in sites or r not in g.cave.routes or not g.room_clear(): return Vector2.INF
    return landing(g)

# A disguise can change inside. Always return to the physical arch, even
# if the parent pack is now hostile and the entrance has closed.
func landing(g):
    if inside: return origin+Vector2(48,0)
    var plan=g.cave.routes[g.checkpoint]
    return (plan.overhead if g.top else plan.side)[plan.reward]

func transfer(g):
    toggle_space(g)
    arrive(g)

# Toggle shared geometry once, then place each participating actor.
func toggle_space(g):
    in_flight=false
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
    g.pos=landing(g)
    g.skills.reset()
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
    changed_at=clock(g)
    state[sites[room].id]=value
    build(g)
    g.burst(g.pos,"8debbd",10)
    if value==OPEN: g.tell("Vines open / Reach the bloom")
    g.mechanism_changed.emit()

static func weight(phase):
    return TRACK_START+STRIDE*mini(phase,OPEN)

func bloom(g):
    return origin+Vector2(384,0 if g.top else -48)

func at_chain(g,phase):
    var gap=weight(phase)-(g.pos.x-origin.x)
    return phase<OPEN and gap>=0 and gap<=32 and g.door_cooldown<=0

# The press spans the whole lane. Pods and the bloom have point targets.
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
            if at_chain(g,phase) and aligned(g,phase): return "Push"
        SEEDS:
            if seed_at(p)>=0: return "Tune"
    return ""

func seed_at(p):
    for i in STATIONS.size():
        if p.distance_to(Vector2(STATIONS[i],0))<25: return i
    return -1

func use(g):
    var action=target(g)
    if not action:
        if inside and g.ground and sites[g.checkpoint].kind==STONE and at_chain(g,step_at(g.checkpoint)):
            g.door_cooldown=.35
            g.sound.emit("block")
        return inside
    var phase=step_at(g.checkpoint)
    match action:
        "Enter","Back": transfer(g)
        "Push": update(g,phase+1)
        "Gather":
            for part in [1,2,3]: g.bag[part]+=1
            g.rest()
            update(g,CLAIMED)
            g.tell("Bloom / Full heal and one of each part")
        "Tune":
            var mask=bulbs(g.checkpoint)^LINKS[seed_at(g.pos-origin)]
            update(g,OPEN if mask==LIT else BOARD_BASE+mask)
    return true

func strike(g):
    if not inside or sites[g.checkpoint].kind!=ORE or "ore" in g.struck: return
    var d=origin+vein()-g.pos
    if step_at(g.checkpoint)!=0 or d.length()>g.WEAPONS[g.weapon].reach+8 or d.dot(g.aim)<0: return
    g.struck.append("ore")
    update(g,1)

func hint(g):
    var r=g.checkpoint
    var phase=step_at(r)
    if phase==CLAIMED: return "Bloom collected / Return left"
    if phase==OPEN:
        if not g.top and g.pos.y>origin.y-24: return "{jump} Jump onto the bloom shelf"
        return "Reach the bloom / {door} Gather"
    match sites[r].kind:
        STONE: return "{door} Push when the needle turns green"
        SEEDS: return "Light all four / {door} Flip a pod and its neighbors"
        _:
            if phase==0: return "{attack} Free the glowmoth"
            if phase==1: return "{jump} Jump through gold / {dash} Dash through mint"
            return "{dash} Through mint before landing"

func draw(v,g):
    var door=portal(g)
    if not door.is_finite(): return
    Art.draw(v,g,self,(door-v.origin).round())
