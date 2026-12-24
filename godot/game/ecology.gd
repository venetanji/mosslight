extends RefCounted

# Districts only. Actors and rewards keep their existing room/slot IDs.
const Combat=preload("res://game/combat.gd")
const TELL=.74
const CLEARANCE=18
const WARDEN_HP=[12,15,18,21,24]

static func populate(c):
    if not c.west or c.west.challenge<0: return
    # The locked trial is the end of a short optional dungeon. Promote one
    # member of its pair. Leave the armoured fox to its own encounter.
    for f in c.foes:
        if f.room!=c.west.challenge or f.native==1: continue
        f.elite=true
        f.hp=WARDEN_HP[c.stage-1]
        f.max_hp=f.hp
        f.scale=1.4
        return

static func applies(g):
    return g.districts and g.cave.west and g.checkpoint>=g.cave.west.first

# One attack at a time, including underground approaches and stray shots.
# The pack also waits through a warden's punish window. A player's shots
# and reflected bolts never suppress a tell.
static func available(g):
    for other in g.active:
        if other.hp>0 and other.state in ["windup","strike","open","burrow"]: return false
    for b in g.bolts:
        if b.owner!=null: return false
    return true

static func sheltered(g,p):
    var c=g.cave
    var room=g.checkpoint
    var margin=Combat.BRAND_RADIUS+CLEARANCE
    for site in c.shrines[room]:
        if p.distance_to(site)<margin: return true
    for door in c.doors[room].values():
        if p.distance_to(door)<margin: return true
    return false

# An intact fruit attracts spores. Its actual position, including the
# overhead projection, locks at the tell even if the fruit is then eaten.
static func bloom(g,f):
    var fruit=g.cave.food[g.checkpoint]
    if fruit==null or g.pos.distance_to(fruit)>68 or sheltered(g,fruit): return null
    if f.turn%2 or (not f.elite and f.slot!=1): return null
    return fruit

static func narrow(g,f):
    if not g.top: return absf(g.pos.y-f.pos.y)>18
    var normal=(g.pos-f.pos).normalized().orthogonal()*44
    return not g.cave.walkable(f.room,f.pos+normal) or not g.cave.walkable(f.room,f.pos-normal)

static func plan(g,f):
    var w=g.cave.west
    var mark=bloom(g,f)
    if mark!=null:
        f.pattern="Brand"
        f.mark=mark
    elif f.elite and f.turn%2==0 and not sheltered(g,g.pos):
        f.pattern="Brand"
        f.mark=g.pos
    elif narrow(g,f):
        # Throw down a terrace or along a channel instead of charging a wall.
        f.pattern="Bolt"
    elif f.elite:
        f.pattern="Slam" if f.hp*2>f.max_hp else "Fan"
    elif f.slot==0:
        f.pattern="Bolt" if f.room in w.north else "Rush"
    else:
        f.pattern="Slam" if g.pos.distance_to(f.pos)<54 else "Bolt"
    f.turn+=1
