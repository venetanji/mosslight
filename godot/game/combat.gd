extends RefCounted

# Attack types follow the family order used by packs, parts and forms.
const TYPES=["Gel","Wing","Horn","Spore"]
const RESISTS=[0,3,1,2]
const WEAK=[0,2,3,1]
const TRIAL=["","Pulse","Fault","Bloom","Rime","Kiln"]
const TINT=["72ffc4","a8ecff","ffbd64","ffa2f5"]
const BRAND_RADIUS=36
const CROWN_INNER=48
const CROWN_OUTER=96
const PUNISH=1.35
const PULSE_HEIGHT=23
const FAULT_RADIUS=40
const RIME_RADIUS=54
const SLAM_RADIUS=62
const RUSH_DURATION=.31
const BOLT_LIFE=2.4
const BOLT_RADIUS=14

static func warning_alpha(progress):
    return lerpf(.4,.7,clampf(progress,0,1))

static func counter_window(g,f):
    if f.pattern=="Pulse": return .39 if g.top else .62
    if f.pattern=="Bloom": return .45 if 2 in g.forms else .38
    return 0

static func rush_radius(f):
    return 14+10*f.scale

static func rush_speed(depth):
    return 215+mini(depth,3)*18

static func bolt_angles(pattern):
    return [-.38,0,.38] if pattern=="Fan" else [0]

static func bolt_speed(depth):
    return 102+mini(depth,3)*13

static func bolt_blocked(g,p):
    return not g.cave.walkable(g.checkpoint,p) if g.top else g.cave.rock(g.checkpoint,p-Vector2(0,10))

# Both circles lock when the tell begins. A Crown has a safe center.
static func in_blast(pattern,distance):
    if pattern=="Brand": return distance<=BRAND_RADIUS
    return pattern=="Crown" and distance>=CROWN_INNER and distance<=CROWN_OUTER

static func damage(power,attack,target):
    if not attack or not target: return power
    if attack==RESISTS[target]: return maxi(1,floori(power*.5))
    if attack==WEAK[target]: return ceili(power*1.5)
    return power

# Resolve affinity first. Limit the number of weapon hits a bad matchup
# can cost, without giving the same damage floor to friendly fire or spells.
static func pack_damage(typed,health,peak,weapon,elite=false):
    # The regular pack's damage floor would reduce a 60 HP elite to three hits.
    # Keep the weak weapon fallback and let an affinity advantage pay off.
    if elite: return maxi(typed,ceili(health/15.0) if weapon else 1)
    var minimum=ceili(health/(3.0 if peak else 5.0)) if weapon else 1
    return clampi(typed,minimum,ceili(health/(2.0 if peak else 3.0)))

static func sequence(f,depth,rng):
    if f.get("elite",false):
        # Introduce the new move alone, then alternate with a regional attack.
        # Each blast is followed by a long opening, even when the slime blocks.
        var blast="Crown" if depth>=5 and f.turn%2 else "Brand"
        if f.turn==0: return [blast]
        return [["Rush","Bolt","Slam","Fan"][(f.native+f.turn)%4],blast]
    # The first boss tell always presents the lesson. Subsequent cycles add
    # attacks ahead of it. Every link has its own aim lock and warning.
    var options=[[],["Rush","Bolt"],["Rush","Slam"],["Bolt","Fan"]][f.kind].duplicate()
    if f.variant:
        options=[[],["Fan","Rush"],["Slam","Rush"],["Fan","Bolt"]][f.kind].duplicate()
    if depth>=2: options.append(["","Fan","Bolt","Slam"][f.kind])
    if f.boss and depth>3:
        options=["Bolt","Fan","Rush"] if depth==4 else ["Slam","Rush","Bolt"]
        depth=3
    elif not f.boss and f.get("native",-1)>=0:
        # Regional packs favor particular ranges independently of drop type.
        options=[["Fan","Bolt"],["Rush","Slam"],["Bolt","Rush"],["Fan","Slam"],["Slam","Bolt"]][f.native%5].duplicate()
        if f.native%2: options.append("Rush" if "Rush" not in options else "Fan")
    var count=1
    if f.boss:
        if f.turn==0: count=0
        elif f.hp*2<=f.max_hp: count=depth+1
        else: count=rng.randi_range(1,depth)
    elif f.variant:
        count=2 if depth>1 or f.turn%2==1 else 1
    elif depth>1:
        count=rng.randi_range(1,depth)
    var moves=[]
    var last=f.pattern
    for i in range(count):
        var choices=options.duplicate()
        choices.erase(last)
        last=choices[rng.randi_range(0,choices.size()-1)]
        moves.append(last)
    if f.boss: moves.append(TRIAL[f.get("guardian",f.kind)])
    return moves

# Rotate the first promotion through the pack without consuming combat RNG.
# A room keeps the same mix when revisited or projected into the other view.
static func rank_for(f,level,seed_number):
    if f.boss or level<3: return 0
    var order=posmod(f.slot+seed_number+f.room*7,f.count)
    if level>=9 and order<1+floori((level-9)/6.0): return 2
    return 1 if order<1+floori((level-3)/3.0) else 0

static func recovery(f,depth):
    var gap=.16 if f.combo else .74-depth*.09
    return gap*[1.0,.82,.65][f.rank]

static func windup(f,depth):
    if f.pattern in ["Brand","Crown"]: return 1.13-.08*f.rank
    if f.pattern=="Kiln": return 2.35
    if f.pattern=="Rime": return 1.18
    if f.pattern in TRIAL:
        return (1.65 if f.turn==1 else 1.24) if f.pattern=="Fault" else (1.4 if f.turn==1 else 1.05)
    var duration=.82 if f.pattern=="Slam" else .66
    if f.boss and f.hp*2<=f.max_hp: duration-=.08
    return maxf(.42,(duration-.055*(depth-1))*[1.0,.88,.76][f.rank])

static func lesson(depth,top):
    match depth:
        1: return "{dash} Dash on pulse" if top else "{jump} Jump over pulse"
        2: return "Duskwing / {skill} Dive into Cairn on fault"
        _: return "Ironhorn / {parry} Guard when bloom flashes"
