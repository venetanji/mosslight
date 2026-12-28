extends RefCounted

# Attack types follow the family order used by packs, parts and forms.
const TYPES=["Gel","Wing","Horn","Spore"]
const RESISTS=[0,3,1,2]
const WEAK=[0,2,3,1]
const TRIAL=["","Pulse","Fault","Bloom","Rime","Kiln","Eclipse"]
const UNFURL=2.45
const BEAM_OFFSET=78
const BEAM_WIDTH=34
const HEART_MOVES=[
    ["Rush","Fan","Pulse"],
    ["Crown","Rush","Volley","Fan","Eclipse"],
    ["Rush","Rush","Volley","Flare","Kiln"]]
const HEART_SPEED=[420,480,540]
const HEART_CONTACT=2

# Leave both beams on walkable ground even when the eye stops in a corner.
static func beam_center(x):
    return clampf(x,148,236)

static func in_light(x,center):
    return absf(absf(x-beam_center(center))-BEAM_OFFSET)<=BEAM_WIDTH

# Aim once, overshoot the player and leave room to pass behind the boss.
# When pinned against an edge, charge back through the arena.
static func charge_end(start,target,room,top):
    var margin=Vector2(32,26) if top else Vector2(38,0)
    var lo=room.position+margin
    var hi=room.end-margin
    if not top: target.y=start.y
    var end=(target+start.direction_to(target)*96).clamp(lo,hi)
    if start.distance_to(end)<96:
        end.x=hi.x if start.x<room.get_center().x else lo.x
    return end

# Keep the encounter slot and target identity across the shell break.
# The arena, rewards and party boundary all belong to the same fight.
static func awaken(f,expedition):
    f.heart=true
    f.shell=f.pos
    f.state="awakening"
    f.stages=HEART_MOVES.size()
    var segment=10 if expedition else 16
    f.max_hp=f.stages*roundi(segment*(1+.7*(f.get("scaled",1)-1)))
    f.hp=f.max_hp
    f.kind=0
    f.clock=0
    f.pattern=""
    f.combo.clear()
    f.contacts.clear()
    f.turn=0
    f.stun=0
    f.flash=0
    f.feedback_time=0
    f.recoil=Vector2.ZERO
    f.cool=.18
const TINT=["72ffc4","a8ecff","ffbd64","ffa2f5"]
const BRAND_RADIUS=36
const CROWN_INNER=48
const CROWN_OUTER=96
const FLARE_INNER=88
const FLARE_OUTER=136
const BLASTS=["Brand","Crown","Flare"]
const PUNISH=1.35
const PULSE_HEIGHT=23
const FAULT_RADIUS=40
const BURST_RADIUS={"Fault":96,"Kiln":120}
const PULSE_DASH=.56
const BLOOM_GUARD=.58
const RIME_RADIUS=54
const SLAM_RADIUS=62
const RUSH_DURATION=.31
const BOLT_LIFE=2.4
const BOLT_RADIUS=14
const REFLECT_RADIUS=32

static func warning_alpha(progress):
    return lerpf(.4,.7,clampf(progress,0,1))

static func counter_window(g,f):
    if f.pattern=="Pulse": return PULSE_DASH-.03 if g.top else .62
    if f.pattern=="Bloom": return BLOOM_GUARD-.03
    return 0

static func crowned_fox(f):
    return f.get("elite",false) and f.native==1

static func briar_boar(f):
    return f.get("native",-1)==13

static func rush_radius(f):
    return 14+10*f.scale

static func rush_speed(depth):
    return 215+depth*18

static func bolt_angles(pattern):
    if pattern=="Volley": return [-.68,-.34,0,.34,.68]
    return [-.38,0,.38] if pattern=="Fan" else [0]

static func bolt_speed(depth,f=null):
    if f and f.has("heart"): return 180+10*phase(f)
    return 102+depth*13

static func out_of_reach(g,f):
    if g.pos.distance_to(f.pos)>144: return true
    if g.top: return not clear_line(g,f.pos,g.pos)
    return absf(g.pos.y-f.pos.y)>32 or g.cave.next_lip(f.room,f.pos.x,g.pos.x)!=INF

static func clear_line(g,a,b):
    var steps=ceili(a.distance_to(b)/4)
    for i in range(1,steps):
        if bolt_blocked(g,a.lerp(b,float(i)/steps)): return false
    return true

static func bolt_blocked(g,p):
    return not g.cave.walkable(g.checkpoint,p) if g.top else g.cave.rock(g.checkpoint,p-Vector2(0,10))

# Both circles lock when the tell begins. A Crown has a safe center.
static func in_blast(pattern,distance):
    if pattern=="Brand": return distance<=BRAND_RADIUS
    if pattern=="Flare": return distance<=BRAND_RADIUS or (distance>=FLARE_INNER and distance<=FLARE_OUTER)
    return pattern=="Crown" and distance>=CROWN_INNER and distance<=CROWN_OUTER

static func damage(power,attack,target):
    if not attack or not target: return power
    if attack==RESISTS[target]: return maxi(1,floori(power*.5))
    if attack==WEAK[target]: return ceili(power*1.5)
    return power

# Resolve affinity first. Limit the number of weapon hits a bad matchup
# can cost, without giving the same damage floor to friendly fire or spells.
static func pack_damage(typed,health,peak,weapon,elite=false,depth=1):
    # The regular pack's damage floor would reduce a 60 HP elite to three hits.
    # Keep the weak weapon fallback and let an affinity advantage pay off.
    if elite: return maxi(typed,ceili(health/15.0) if weapon else 1)
    var late=peak and depth>=4
    var minimum=ceili(health/(4.0 if late else 3.0 if peak else 5.0)) if weapon else 1
    return clampi(typed,minimum,ceili(health/(2.0 if peak and not late else 3.0)))

static func phase(f):
    return 1+mini(f.stages-1,floori(float(f.max_hp-f.hp)*f.stages/f.max_hp))

static func strike_power(f):
    if f.has("heart"): return 6 if phase(f)==3 else 4
    if crowned_fox(f): return 4 if f.hp*2<=f.max_hp else 3
    if not f.boss: return 2
    return 2+int(phase(f)>=3)+int(phase(f)==4)

const OPENERS=[[],["Rush","Bolt"],["Rush","Slam"],["Bolt","Fan"],
    ["Bolt","Fan","Rush"],["Slam","Rush","Fan"]]
const FINISHERS=[[],["Volley","Brand"],["Crown","Brand"],["Volley","Crown"],
    ["Brand","Volley"],["Crown","Brand","Volley"]]

static func guardian_sequence(f,depth,rng):
    if f.has("heart"): return HEART_MOVES[phase(f)-1].duplicate()
    var counter=TRIAL[f.guardian]
    if f.turn==0: return [counter]
    var stage=phase(f)
    var attacks=OPENERS[f.guardian]
    var heavy=FINISHERS[f.guardian].duplicate()
    if stage>=3: heavy=["Crown","Flare" if stage==4 else "Brand","Volley"]
    var count=mini(3,depth)+stage-1
    if stage==1: count=rng.randi_range(1,mini(3,depth))
    var moves=[]
    # Alternate basic and heavy attacks, drawing without replacement.
    # Each sequence still ends in the guardian's learnable shield counter.
    var basic=[]
    for i in count:
        if stage>1 and (count-i)%2==1:
            moves.append(heavy.pop_at(rng.randi_range(0,heavy.size()-1)))
        else:
            if basic.is_empty():
                basic=attacks.duplicate()
                if moves: basic.erase(moves.back())
            moves.append(basic.pop_at(rng.randi_range(0,basic.size()-1)))
    moves.append(counter)
    return moves

static func sequence(f,depth,rng):
    if f.boss: return guardian_sequence(f,depth,rng)
    if f.has("rival"):
        var wounded=f.hp*2<=f.max_hp
        match f.kind:
            1: # Sweep the player into the safe eye of a ring.
                return ["Fan","Rush","Crown"] if wounded else ["Rush","Crown"]
            2: # Each charge can be parried to cancel the entire chain.
                return ["Rush","Rush","Slam"] if wounded else ["Rush","Slam"]
            3: # Leave a marked patch, then thread the gap between two blasts.
                return ["Volley","Flare"] if wounded else ["Fan","Brand"]
    if briar_boar(f):
        # A wounded champion turns for a separately aimed and warned charge.
        return ["Rush","Rush"] if f.elite and f.hp*2<=f.max_hp else ["Rush"]
    if crowned_fox(f):
        # Re-aim the return rush after a separate warning.
        if f.turn==0: return ["Rush","Brand"]
        if f.hp*2<=f.max_hp:
            return ["Rush","Rush","Volley","Flare" if f.turn%2==0 else "Crown"]
        return ["Fan","Rush","Crown"] if f.turn%2 else ["Rush","Slam","Brand"]
    if f.get("elite",false):
        # Introduce the new move alone, then alternate with a regional attack.
        # Each blast is followed by a long opening, even when the slime blocks.
        var blast="Crown" if depth>=3 and f.turn%2 else "Brand"
        if f.turn==0: return [blast]
        var lead=["Rush","Bolt","Slam","Fan"][(f.native+f.turn)%4]
        if depth>=4 and f.hp*2<=f.max_hp: return [lead,"Volley",blast]
        return [lead,blast]
    var options=[[],["Rush","Bolt"],["Rush","Slam"],["Bolt","Fan"]][f.kind].duplicate()
    if f.variant:
        options=[[],["Fan","Rush"],["Slam","Rush"],["Fan","Bolt"]][f.kind].duplicate()
    if depth>=2: options.append(["","Fan","Bolt","Slam"][f.kind])
    if f.get("native",-1)>=0:
        # Regional packs favor particular ranges independently of drop type.
        options=[["Fan","Bolt"],["Rush","Slam"],["Bolt","Rush"],["Fan","Slam"],["Slam","Bolt"]][f.native%5].duplicate()
        if f.native%2: options.append("Rush" if "Rush" not in options else "Fan")
    var count=1
    if f.variant:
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
    if f.has("heart"):
        if f.pattern=="Rush": return [.85,.72,.61][phase(f)-1]
        if f.pattern=="Fan" and phase(f)==2: return .55
    if f.pattern=="Flare": return 1.2
    if f.pattern=="Volley": return .86 if f.boss else .78
    if f.pattern in ["Brand","Crown"]: return 1.13-.08*f.rank
    if f.pattern=="Eclipse": return 2.15
    if f.pattern=="Kiln": return 3.2 if f.has("heart") else 2.7
    if f.pattern=="Rime": return 1.4
    if f.pattern in TRIAL:
        return (1.9 if f.turn==1 else 1.6) if f.pattern=="Fault" else (1.6 if f.turn==1 else 1.32)
    if f.boss:
        var base=.98 if f.pattern=="Slam" else .88
        return base-.035*(depth-1)-.03*(phase(f)-1)
    if f.has("rival"): return .82 if f.pattern=="Slam" else .68
    if crowned_fox(f): return .74 if f.pattern=="Slam" else .62
    var duration=.82 if f.pattern=="Slam" else .66
    return maxf(.42,(duration-.055*(depth-1))*[1.0,.88,.76][f.rank])

static func lesson(depth,top,wing,horn):
    match depth:
        1: return "{dash} Dash on pulse" if top else "{jump} Jump over pulse"
        2: return wing+" / {skill} Dive into Cairn on fault"
        _: return horn+" / {parry} Guard when bloom flashes"
