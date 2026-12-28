extends RefCounted

# Practice rules. One body per family can be held by a player in a run.
# Index physical traits by body, recognition by the same family as the seals.
const HEARTS=[0,-1,1,0,-2,1,-1,-1,1,1]
const PACE=[100,114,92,97,118,89,108,111,96,94]

static func ordinary(f):
    return not f.boss and not f.elite and not f.has("rival")

# Preserve geometry, stable foe slots, regional art and the generation stream.
# The two banks have different residents. A sealed room favours its own family.
static func populate(c,number):
    # Use a private stream so the projections and the host agree without
    # advancing combat RNG. Keep the first record accessible in disguise.
    var draw=RandomNumberGenerator.new()
    draw.seed=number*1031+c.stage*509
    var taken={}
    var mixed={}
    var road=[]
    for r in c.path.slice(3,-1):
        if r not in c.champions and r not in c.trials: road.append(r)
    if road: taken[road[draw.randi_range(0,road.size()-1)]]=true
    var residents={}
    for r in taken: residents[r]=c.order[(c.stage-1)%3]
    for r in c.locks:
        residents[r]=c.locks[r]
        if r in c.path and r!=c.path[1]: mixed[r]=true
    residents[c.path[1]]=c.order[0]
    if c.west:
        for r in c.west.north: residents[r]=c.order[0]
        for r in c.west.south: residents[r]=c.order[1]
        for r in c.west.hollows: residents[r]=c.order[0]
        # Keep the bell landings, the outpost and the first shortcut quiet.
        # One pack per bank has fallen completely. Others still have survivors.
        for r in c.west.shortcut.slice(1): mixed[r]=true
        if c.west.hollows: mixed[c.west.hollows[0]]=true
        for lane in [c.west.north,c.west.south]:
            var options=lane.slice(0,-1)
            options.erase(c.west.outpost)
            if options.size()>1: taken[options.pop_at(draw.randi_range(0,options.size()-1))]=true
            for r in options: mixed[r]=true
    # The entrance and first forge always have a fight. Visiting packs
    # keep their original families, with alternating guards picked by seed.
    taken[0]=true
    taken[c.path[2]]=true
    for f in c.foes:
        if not ordinary(f): continue
        if f.room in taken: f.bound=true
        var visiting=f.room not in residents or f.room==c.vault or f.room in c.trials
        if visiting or f.room in c.champions or f.room in c.rivals:
            if (f.slot+f.room+number+c.stage)%2==0: f.bound=true
            continue
        var family=c.locks.get(f.room,residents[f.room])
        var biome=c.region(f.room)
        var member=c.Regions.ROSTERS[biome][family-1]
        f.settlement=true
        f.kind=family
        f.native=biome if member==0 else -1
        f.variant=member>3
        f.sprite=family+3 if f.variant else family
        if f.room in mixed and f.slot*2<f.count: f.bound=true

# At most one empty slot in a pack, rotated by seed. The first market
# always has at least three creatures, enough for a two-part recipe.
static func parts(g,f):
    if f.elite: return 3
    if not g.world.kin or f.count==1: return 1
    var roll=hash([g.world_seed,g.depth,f.room])
    var empty=posmod(roll,f.count)
    if f.slot!=empty: return 1
    return 0 if posmod(roll >> 8,4)<f.count else 1

static func bound(g,f):
    return g.world.kin and not g.cleared and f.get("bound",false)

static func friendly(g,f):
    if not ordinary(f) or bound(g,f) or f.get("anger",0) & (1<<g.seat): return false
    if g.form: return g.form==f.kind
    # Three distinct bodies per family, up to four seats. A resident can
    # lead plain Slimes through its own settlement. Each guest can betray it.
    if not f.has("settlement") or not g.world.team: return false
    var team=g.world.team.get_ref()
    if not team: return false
    for guide in team.actors:
        if guide.hp<=0 or guide.form!=f.kind: continue
        if not g.world.symbiosis or team.present[guide.seat]: return true
    return false

enum { KIN, HOSTILE, HUNTING, BOUND }

static func attitude(g,f):
    if bound(g,f): return BOUND
    if friendly(g,f): return KIN
    if f.get("anger",0) & (1<<g.seat) or threat(g,f): return HUNTING
    return HOSTILE

static func provoke(g,f):
    if not ordinary(f) or bound(g,f): return
    var mask=1<<g.seat
    if f.get("anger",0) & mask: return
    for other in g.active:
        if other.kind==f.kind and ordinary(other) and not bound(g,other):
            other.anger=other.get("anger",0) | mask

static func peaceful(g):
    if g.groves and g.groves.inside: return true
    var team=g.world.team.get_ref() if g.world.team else null
    for f in g.active:
        if f.hp<=0: continue
        if not team:
            if not friendly(g,f): return false
        else:
            for a in team.actors:
                if a.hp<=0 or (g.world.symbiosis and not team.present[a.seat]): continue
                if not friendly(a,f): return false
    return true

# A counter-family body or weapon draws pursuit from farther away.
# Never rotate a committed attack onto a different player.
static func threat(g,f):
    if not ordinary(f): return false
    var counter=g.Combat.WEAK[f.kind]
    return g.form==counter or g.attack_type()==counter

static func target(f,live):
    var best=null
    var score=INF
    for a in live:
        if a.hp<=0 or friendly(a,f): continue
        if f.state!="idle" and f.get("seat",-1)==a.seat: return a
        var d=f.pos.distance_squared_to(a.pos)
        if threat(a,f): d*=.44
        # A lure outside activation range must never pin a nearby defender.
        if not a.in_sight(f): d+=1000000
        if d<score:
            score=d
            best=a
    return best

static func settle(g,f,dt):
    # Finish traversals so a disguise never strands a walker in midair.
    if f.state in ["jump","burrow"]:
        f.clock+=dt
        if f.state=="jump": g.Travel.jump(g,f,dt)
        else: g.Travel.burrow(g,f,dt)
    else:
        if f.state!="idle":
            f.state="idle"
            f.cool=.45
            f.clock=0
            f.stun=0
            f.combo.clear()
            f.contacts.clear()
        f.recoil=Vector2.ZERO
    f.phase+=dt*7
    f.flash=maxf(0,f.flash-dt)
    f.feedback_time=maxf(0,f.feedback_time-dt)
    g.Abilities.tick_status(f,dt)
    f.erase("seat")
