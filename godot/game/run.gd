extends RefCounted

const Lanterns=preload("res://game/lanterns.gd")
var page=0
signal story_changed(payout)
const Cavern=preload("res://game/cavern.gd")
const Groves=preload("res://game/groves.gd")
const Combat=preload("res://game/combat.gd")
const Kinship=preload("res://game/kinship.gd")
const Ecology=preload("res://game/ecology.gd")
const Travel=preload("res://game/travel.gd")
const Abilities=preload("res://game/abilities.gd")
const FORMS=["Slime","Duskwing","Ironhorn","Morel","Moonveil","Reefclaw","Thornbud",
    "Storm Gull","Briar Boar","Spore Toad"]
const SPECIAL_NAMES=["Dash reset","Dive reset","Repel","Pierce","Snare","Grapple","Bomb","Gusts","Ram","Roots"]
const TRAITS=["{parry} Block to refresh dash","Dive hit / Quick recovery","{parry} Repel nearby foes","Pierce up to three",
    "Air jump / Snaring dive","{cast} Grapple / No spells","{parry} Bomb / No parry",
    "Dive fires twin gusts","{dash} Ram through enemies","Spore burst roots packs"]
const STORM_GULL=7
const BRIAR_BOAR=8
const SPORE_TOAD=Abilities.SPORE_TOAD
const NATIVE_FORMS={STORM_GULL:Cavern.RIVAL_SPECIES[1],BRIAR_BOAR:Cavern.RIVAL_SPECIES[2],
    SPORE_TOAD:Cavern.RIVAL_SPECIES[3]}
const MOONVEIL=4
const REEFCLAW=5
const THORNBUD=Abilities.THORNBUD
const KINDS=["slime","bat","beetle","cap","moth","crab","bud"]
const PARTS=["","Wing","Horn","Spore"]
const BOSSES=["","Vesper","Cairn","Queen Morella","Rimeheart","Kilnhorn"]
const LAST_FLOOR=5
enum Hit { OTHER, MELEE, POGO, SHOT, SPELL }
const World=preload("res://game/world.gd")
const Frame=World.Frame
var world
var market
var cosmetics=RandomNumberGenerator.new()

func region_name():
    return Cavern.Regions.NAMES[cave.region(checkpoint)]

const WEAPONS=Abilities.WEAPONS
const TWINS=Abilities.TWINS
const MAUL=Abilities.MAUL
const FAN=Abilities.FAN
signal sound(cue)
signal mechanism_changed
signal room_entered
signal credited(foe)
signal guardian_defeated
signal dissolved
signal completed
signal creature(foe,event)
var cast
var world_seed
var depth=1
var top=false
var cave:
    get: return world.cave
    set(value): world.cave=value
var other_cave:
    get: return world.other_cave
    set(value): world.other_cave=value
var shift_cd=0.0
var wall=0
var last_wall=0
var wall_grace=0.0
var kick=0.0
var safe_ground=Vector2.ZERO
const RECOVERY=.32
var recovery_time=0.0
var release_dash=false
var held_direction=Vector2.ZERO
var poison=0.0
var summit_loot:
    get: return world.summit_loot
    set(value): world.summit_loot=value
var wing_loot:
    get: return world.wing_loot
    set(value): world.wing_loot=value
var bank=Vector2.ZERO
var wall_lessons=0
var mode="play"
var finale=false
var seat=0
var reserves=[-1,-1,-1,-1]
var hp=6
var max_hp=6
var xp=0:
    get: return skills.progress(body()) if skills.training else xp
var level=1:
    get: return skills.tier(body()) if skills.training else level
var bag=[0,0,0,0]
var gear=[0]
var weapon=0
var forge_page=0
var forms=[0]
var rotation=[] # Full body IDs in binding order for expeditions.
var form=0
# Locks, damage affinities and inventory use the three families. Each bit
# picks the alternate body and combat trait for one family for this run.
var variants=0

var pos=Vector2.ZERO
var speed=Vector2.ZERO
var face=Vector2.RIGHT
var aim=Vector2.RIGHT
var ground=true
var coyote=0.0
var buffer=0.0
var jumped=0
# Side-view movement in pixels and seconds. Holding sustains the launch,
# then gravity rounds the apex. A release cuts upward momentum only once.
const LIFT=272.0
const MIN_LIFT=4.0/60
const MAX_LIFT=10.0/60
const GRAVITY=980.0
const FALL_GRAVITY=1150.0
const REBOUND=336.0
var jump_time=-1.0
var released=false
var spike_reward:
    get: return world.spike_reward
    set(value): world.spike_reward=value
var pogo_lock=0.0
var impact_time=0.0
var impact_point=Vector2.ZERO
var cut_buffer=0.0
var dash_buffer=0.0
const HOP_TIME=.42
var hop=0.0
var pool_grace=0.0
var pool_edge=Vector2.ZERO
const DASH_SPEED=293.0
var dash=0.0
var rammed=[]
var sprinting=false
var dash_dir=Vector2.ZERO
var recharge=0.0
var awake:
    get: return world.awake
    set(value): world.awake=value
var practicing=false
var strike=-1.0
var rising_cut=true
var struck=[]
var elapsed=0.0
var invincible=0.0
var dodge_time=0.0
var stagger=0.0
var hurt=0.0
var last_hit=""
var hit_caption_time=0.0
var checkpoint=0
var notice=""
var notice_part=0
var timeout=0.0
var particles=[]
var bolts:
    get: return world.bolts
    set(value): world.bolts=value
var drops=[]
var cleared:
    get: return world.cleared
    set(value): world.cleared=value
var shake=0.0
var recoil=Vector2.ZERO
var hit_pause=0.0
var sparks=[]
var deaths=[]
var flashes=[]
var phase=0.0
var moving=false
var attack_buffer=0.0
var cooldown=0.0
var recovery=1.0
var ability_cd=0.0
var guard=0.0
var dash_window=0.0
var dive=0.0
var dive_dir=Vector2.ZERO
var visited:
    get: return world.visited
    set(value): world.visited=value
var vaults=0
var hazard_clock:
    get: return world.hazard_clock
    set(value): world.hazard_clock=value
var trial:
    get: return world.trial
    set(value): world.trial=value
var trial_time:
    get: return world.trial_time
    set(value): world.trial_time=value
var blocked_hit:
    get: return world.blocked_hit
    set(value): world.blocked_hit=value
const DOOR_COOLDOWN=.55
var door_cooldown=0.0
var active:
    get: return world.active
    set(value): world.active=value
var rng:
    get: return world.rng
    set(value): world.rng=value

var legacy=false
var composed=false
var regional=false
var districts=false
var interactive=false
var shuffled=false
var lanterns=false
var groves
var crossing_ready=false
const FormSkills=preload("res://game/form_skills.gd")
var skills=FormSkills.new()

func _init(packs,number,overhead,classic=false,host=null):
    world=host.world if host else World.new()
    market=preload("res://game/market.gd").new(world.stall)
    cosmetics.seed=number+9127
    legacy=classic
    cast=packs
    world_seed=number
    top=overhead
    if host:
        # Attach to the current room without resetting its enemies or trial.
        depth=host.depth
        checkpoint=host.checkpoint
        pos=host.pos
        bank=pos
        safe_ground=pos
        return
    load_floor()

# Original saves use the low three bits. The upper three select the
# regional body instead. A family can only occupy one of the two banks.
static func valid_variants(roll):
    return roll is int and roll>=0 and roll<64 and (roll & (roll>>3))==0

static func variant_for(id):
    return 1<<(id-4) if id>3 else 0

static func body_id(family,roll):
    if not family: return 0
    if roll & variant_for(family+6): return family+6
    return family+3 if roll & variant_for(family+3) else family

static func animation_pack(id):
    # Regional sheets follow their family's weapon contact timeline.
    return id-6 if id in NATIVE_FORMS else id

func body(family=form):
    return body_id(family,variants)

func next_cost():
    if not skills.training: return 3
    return skills.SECOND if level==1 else skills.THIRD-skills.SECOND

func progress_fraction():
    return float(xp)/next_cost()

func special():
    return not skills.training or level==3

func bombs():
    return body()==THORNBUD and special()

func form_name(family=form):
    return FORMS[body(family)]

func roll_forms():
    var draw=RandomNumberGenerator.new()
    draw.seed=world_seed*617+97
    variants=0
    for family in [1,2,3]:
        variants|=variant_for(family+3*draw.randi_range(0,2))

func room_partner():
    return get_script().new(cast,world_seed,top,legacy,self)

func load_floor():
    finale=false
    cave=Cavern.new(world_seed,depth,top,legacy,regional,districts,shuffled,lanterns)
    if composed: cave.compose_routes(world_seed)
    if interactive: groves=Groves.new(cave,world_seed)
    other_cave=null
    if districts: Ecology.populate(cave)
    if world.kin:
        if not skills.training: skills.begin_run()
        Kinship.populate(cave,world_seed)
    summit_loot.clear()
    wing_loot.clear()
    rng.seed=world_seed+depth*677
    checkpoint=0
    spike_reward=false
    cleared=false
    visited=[]
    rest()
    cooldown=0
    ability_cd=0
    enter_room(checkpoint)

func with_regions(expanded=false,puzzles=false,shuffle_start=false,expand_west=false):
    lanterns=expand_west
    shuffled=shuffle_start
    interactive=puzzles
    districts=expanded
    composed=true
    regional=true
    load_floor()
    return self

func with_routes():
    composed=true
    cave.compose_routes(world_seed)
    return self

func shrine_index():
    if not ground: return -1
    var sites=cave.shrines[checkpoint]
    for i in range(sites.size()):
        if pos.distance_to(sites[i])<19: return i
    return -1

func shift_ready(index=-1):
    if recovery_time>0 or (index==2 and not room_clear()): return false
    if shift_cd>0 or hit_pause>0 or hurt>0 or strike>=0 or dive>0 or guard>0 or dash>0: return false
    if not bolts.is_empty(): return false
    for f in active:
        if f.hp>0 and f.state in ["windup","strike","burrow","awakening"]: return false
    return true

func shift_at(index):
    if index!=shrine_index() or index<0 or not shift_ready(index): return
    if other_cave==null:
        other_cave=Cavern.new(world_seed,depth,not top,legacy,regional,districts,shuffled,lanterns)
        if composed: other_cave.compose_routes(world_seed)
    crossing_ready=false
    var from=cave
    cave=other_cave
    other_cave=from
    top=cave.top
    skills.reset()
    market.reset_room()
    # Transfer each actor, including its live combo, stun, cooldown and phase.
    # Only the home coordinates belong to the projection. In overhead rooms
    # the horizontal central lane is guaranteed to be walkable.
    pos=cave.shrines[checkpoint][index]
    for i in range(from.foes.size()):
        var f=from.foes[i]
        var dest=cave.foes[i]
        # A jump belongs to the platform crossing. Preserve the actor and
        # recovery, but discard the arc when projecting onto the overhead map.
        if f.state=="jump":
            f.state="idle"
            f.clock=0.0
            f.cool=maxf(f.cool,.16)
        var offset=f.pos.x-f.home.x
        var bounds=cave.rooms[f.room]
        var left=bounds.position.x+22
        var right=bounds.end.x-22
        if not top and f.room==0: right=Cavern.SPIKE_X-22
        var x=clampf(dest.home.x+offset,left,right)
        f.pos=Vector2(x,cave.lane_y(f.room,x)) if top else cave.footing(f.room,x)
        if top and cave.walkable(f.room,Vector2(x,dest.home.y)): f.pos.y=dest.home.y
        # Avoid dropping an actor directly onto the player's arrival point.
        if checkpoint==f.room and f.pos.distance_to(pos)<30:
            var side=1 if dest.home.x>=pos.x else -1
            x=clampf(pos.x+side*(34 if top else 46),left,right)
            f.pos=Vector2(x,cave.lane_y(f.room,x)) if top else cave.footing(f.room,x)
        # A branched channel has no unique y for a given horizontal offset.
        if f.room in cave.routes: f.pos=dest.home
        if f.has("heart"): f.pos=Vector2(Cavern.CENTER.x,Cavern.CENTER.y if top else Cavern.FLOOR_Y)
        from.foes[i]=dest
        cave.foes[i]=f
        var home=f.home
        f.home=dest.home
        dest.home=home
    for i in range(cave.food.size()):
        if from.food[i]==null: cave.food[i]=null
    finish_shift()

func finish_shift():
    safe_ground=pos
    face=Vector2.LEFT if face.x<0 else Vector2.RIGHT
    speed=Vector2.ZERO
    recoil=Vector2.ZERO
    wall=0
    last_wall=0
    wall_grace=0
    kick=0
    coyote=.095
    shift_cd=1.1
    door_cooldown=DOOR_COOLDOWN
    particles.clear()
    deaths.clear()
    sparks.clear()
    flashes.clear()
    drops.clear()
    impact_time=0
    room_entered.emit()
    burst(pos-Vector2(0,14),"ad94ff",22)
    sound.emit("shift")

func enter_room(room):
    position_in_room(room,true)

func position_in_room(room,setup):
    crossing_ready=false
    last_hit=""
    hit_caption_time=0
    skills.reset()
    market.reset_room()
    var previous=checkpoint
    checkpoint=room
    door_cooldown=DOOR_COOLDOWN if top and room!=previous else 0.0
    if room!=0 or depth!=1: practicing=false
    if setup:
        active=[]
        hazard_clock=0.0
        world.crumbling.clear()
        trial=cave.trials.get(room,-1)
        trial_time=0.0
        blocked_hit=false
    wall=0
    last_wall=0
    wall_grace=0
    kick=0
    poison=0
    shift_cd=0
    if setup:
        for f in cave.foes:
            if f.room!=room: continue
            f.erase("snare")
            if room not in visited:
                # Room difficulty must not drop by shifting before a door.
                var rank_level=1+(depth-1)*3+skills.training.max()/3 if skills.training else level
                f.rank=Combat.rank_for(f,rank_level,world_seed)
            active.append(f)
        if room not in visited: visited.append(room)
    pos=cave.spawn(room)
    if room!=previous and previous in cave.doors[room]:
        # Enter from above when descending a shaft. Empty rooms also remember
        # the entry side, so returning along a branch is spatially consistent.
        if room in cave.routes or room_clear() or (not top and cave.grid[previous].y<cave.grid[room].y):
            pos=cave.doors[room][previous]
    safe_ground=pos
    bank=pos
    recovery_time=0
    release_dash=false
    held_direction=Vector2.ZERO
    speed=Vector2.ZERO
    recoil=Vector2.ZERO
    hit_pause=0
    shake=0
    sparks.clear()
    deaths.clear()
    flashes.clear()
    face=Vector2.RIGHT
    buffer=0
    coyote=.1
    jumped=0
    jump_time=-1
    impact_time=0
    pogo_lock=0
    cut_buffer=0.0
    dash_buffer=0
    sprinting=false
    hop=0
    pool_grace=0
    dash=0
    dash_window=0
    guard=0
    dive=0
    recharge=0
    if setup: awake=false
    invincible=0
    dodge_time=0
    stagger=0
    hurt=0
    ground=true
    strike=-1
    attack_buffer=0
    particles.clear()
    if setup: bolts.clear()
    drops.clear()
    timeout=0
    if room in cave.rivals and active.any(func(f): return f.has("rival") and f.hp>0):
        tell("Rival / "+cave.rivals[room],2.0)
    elif room in cave.champions and active.back().hp>0:
        tell("Crowned "+Cavern.Regions.SPECIES[cave.region(room)],1.75)
    elif room!=Cavern.BOSS and ((room==0 and depth>1) or cave.region(previous)!=cave.region(room)):
        tell(region_name(),1.55)
    if cave.west:
        var label=cave.landmark(room)
        if room==cave.west.challenge and not room_clear() and districts:
            label="Warden / "+label
        if label: tell(label,2.0)
    room_entered.emit()

func targetable(f):
    if world.kin and groves and groves.inside: return false
    return f.hp>0 and f.state!="awakening" and (f.state!="burrow" or f.clock>=Travel.RISE)

func friendly(f):
    return world.kin and Kinship.friendly(self,f)

func room_clear():
    if world.kin: return Kinship.peaceful(self)
    return defeated()

func defeated():
    for f in active:
        if f.hp>0: return false
    return true

func in_gallery():
    return top and checkpoint==cave.passage and cave.gallery.has_point(pos)

func sealed(to):
    if top and checkpoint==cave.ascent and to==cave.summit_exit and to not in visited: return true
    return checkpoint==cave.passage and to==cave.beyond and to not in visited and not in_gallery()

func door_position(to):
    if in_gallery() and to==cave.beyond: return cave.far_gate
    return cave.doors[checkpoint][to]

func near_door():
    if in_gallery(): return cave.beyond if pos.distance_to(cave.far_gate)<27 else -1
    for to in cave.doors[checkpoint]:
        if pos.distance_to(cave.doors[checkpoint][to])<27: return to
    return -1

func required_form(to):
    if to==cave.vault and market.keys>0 and cave.locks[to] not in forms: return -1
    return -1 if to in visited else cave.locks.get(to,-1)

func blocked(to):
    return sealed(to) or (checkpoint==Cavern.BOSS and not cleared) or (required_form(to)>=0 and form!=required_form(to))

# Only the current room can still have a live encounter. Other known
# exits belong to rooms we already cleared, even when backtracking.
func exit_state(room,to):
    if room==checkpoint and not room_clear(): return "fight"
    if to in visited: return "visited"
    if top and room==cave.ascent and to==cave.summit_exit: return "amber"
    if room==cave.passage and to==cave.beyond and not in_gallery(): return "amber"
    var need=required_form(to)
    if need>=0 and form!=need: return "change" if need in forms else "locked"
    return "new"

func next_exit():
    if not room_clear(): return -1
    if in_gallery(): return cave.beyond
    # Breadth first through discovered rooms only. The first hop leads
    # toward the nearest unvisited exit that our current set of forms opens.
    var first={checkpoint:-1}
    var queue=[checkpoint]
    for room in queue:
        for to in cave.links[room]:
            if to in first: continue
            var hop=to if room==checkpoint else first[room]
            if to not in visited:
                if exit_state(room,to)!="locked": return hop
                continue
            first[to]=hop
            queue.append(to)
    # All accessible branches explored. Return to the cleared floor gate.
    return first.get(Cavern.BOSS,-1) if cleared else -1

func lesson():
    if checkpoint==Cavern.BOSS and active and active[0].has("heart"):
        return "Pulse / Dash   Eclipse / Light   Kiln / Hit twice" if top else "Pulse / Jump   Eclipse / Light   Kiln / Hit twice"
    if depth==4: return "{dash} Escape the ice before it breaks"
    if depth==5: return "{attack} Hit twice while the horns flare"
    if cave.boss_kind==2 and 1 not in forms: return "Fault / {attack} Strike Cairn up close"
    if cave.boss_kind==3 and 2 not in forms: return "Slime / {parry} Brace when bloom flashes"
    return Combat.lesson(cave.boss_kind,top,form_name(1),form_name(2))

func use_door():
    if groves and groves.use(self): return
    if market.near(self):
        market.upgrading=false
        mode="shop"
        return
    var shrine=shrine_index()
    if shrine>=0:
        shift_at(shrine)
        return
    if Lanterns.near(self):
        Lanterns.begin(self)
        return
    var to=near_door()
    if to>=0:
        var w=cave.west
        if w and to in w.shortcut and room_clear() and to not in visited:
            var need=w.seal
            if blocked(to):
                var name=["","Vesper","Cairn","Morella"][need]
                tell("Change to "+form_name(need) if need in forms else "Return after "+name,2.0)
                return
            if checkpoint in [w.fork,w.spring]:
                if need==2 and not crossing_ready:
                    tell("{parry} Brace as "+form_name(2)+", then {door}",2.0)
                    return
                if need==3 and not crossing_ready:
                    tell("{attack} Fire as "+form_name(3)+", then {door}",2.0)
                    return
        if sealed(to) and room_clear():
            if checkpoint==cave.ascent:
                tell("Shift at the shrine and climb")
                return
            tell("Climb to the amber shrine" if not top else "Find the amber shrine above the climb")
            return
        if door_cooldown<=0 and room_clear() and not blocked(to):
            if to==cave.vault and to not in visited and cave.locks[to] not in forms:
                market.keys-=1
            var part=skills.crossing_reward(self,to)
            enter_room(to)
            if part: tell("First crossing / +1 "+PARTS[part],1.8,part)
    elif checkpoint==Cavern.BOSS and pos.distance_to(cave.gate)<34:
        if not cleared: return
        elif depth==LAST_FLOOR:
            mode="won"
            completed.emit()
            sound.emit("clear")
        else:
            depth+=1
            legacy=false
            load_floor()
            sound.emit("bell")

func tell(msg,duration=1.15,part=0):
    notice_part=part
    notice=msg
    timeout=duration

func action(key):
    if finale: return
    if mode=="talk":
        Lanterns.action(self,key)
        return
    if key in [KEY_P,KEY_ESCAPE]:
        if mode in ["play","pause","forge","shop"]:
            mode="pause" if mode=="play" else "play"
        return
    if mode=="shop":
        if key==KEY_E: market.upgrading=not market.upgrading
        if key in [KEY_V,KEY_F]: market.cycle()
        if key in [KEY_1,KEY_2,KEY_3,KEY_4]: market.trade(self,key-KEY_1+1)
        if key==KEY_X: mode="play"
        return
    if mode=="forge":
        if key==KEY_E: forge_page=1-forge_page
        if key in [KEY_V,KEY_F]: market.cycle()
        if key==KEY_Q: fuse(0)
        elif key in [KEY_1,KEY_2,KEY_3]: fuse(forge_index(key-KEY_1+1))
        if key==KEY_X: mode="play"
        return
    if mode=="lost" and checkpoint==Cavern.BOSS and key==KEY_ENTER:
        mode="play"
        rest()
        cooldown=0
        ability_cd=0
        var fresh=Cavern.new(world_seed,depth,top,legacy,regional,districts,shuffled,lanterns)
        if active[0].has("heart"): Combat.awaken(fresh.foes.back(),false)
        cave.foes[-1]=fresh.foes.back()
        enter_room(checkpoint)
        return
    if mode=="won" and key==KEY_ENTER:
        depth=1
        max_hp-=Lanterns.heart_bonus(self)
        world.lights=0
        world_seed=(world_seed*17+42)%9000+1000
        mode="play"
        load_floor()
        tell("New cave")
        return
    if mode!="play" or recovery_time>0: return
    # Queue fresh presses during recoil, but don't fire instant actions.
    if stagger>0 and key not in [KEY_SPACE,KEY_SHIFT,KEY_J]: return
    match key:
        KEY_SPACE:
            buffer=.14
        KEY_SHIFT:
            dash_buffer=.14
        KEY_L: parry()
        KEY_J:
            attack_buffer=.14
        KEY_X:
            if world.kin and not at_forge():
                tell("Forge at a market or kiln")
                return
            forge_page=0
            mode="forge"
        KEY_Q:
            if gear.size()==1: tell("No other weapon")
            else:
                strike=-1
                weapon=gear[(gear.find(weapon)+1)%gear.size()]
                tell(WEAPONS[weapon].name)
                sound.emit("guard")
        KEY_E:
            if rotation.size()>1:
                var next=rotation[(rotation.find(body())+1)%rotation.size()]
                change_form((next-1)%3+1 if next else 0,next)
            elif forms.size()==1: tell("No other form")
            else:
                change_form(forms[(forms.find(form)+1)%forms.size()])
        KEY_V:
            if body()==REEFCLAW: return
            var previous=market.selected
            market.cycle()
            if previous!=market.selected:
                tell(market.NAMES[2+market.selected])
                sound.emit("guard")
            else:
                tell("No other spell" if market.has_stock() else "Buy spells at the market")
        KEY_F:
            if body()==REEFCLAW:
                if special(): skills.grapple(self)
                else: tell("Grapple at level 3")
            elif not market.has_stock(): tell("Buy spells at the market")
            else: market.cast(self)
        KEY_K: ability()
        KEY_ENTER: use_door()

func prime_crossing(kind):
    var w=cave.west
    if not w or form!=kind or w.seal!=kind or not room_clear(): return
    if checkpoint not in [w.fork,w.spring] or near_door() not in w.shortcut: return
    crossing_ready=true
    tell("Crossing open / {door} Enter",2.0)

func parry():
    if ability_cd>0 or dash>0: return
    if bombs():
        Abilities.bomb(self)
        return
    prime_crossing(2)
    if checkpoint==Cavern.BOSS and active[0].pattern=="Bloom" and active[0].state=="windup" and (form==2 or (form==0 and 2 not in forms)):
        guard=Combat.BLOOM_GUARD
        ability_cd=1.2
        sound.emit("guard")
    else:
        guard=.46 if form==2 else .18
        ability_cd=1.2 if form==2 else .75
        skills.guard(self)
        sound.emit("guard")

func ability():
    if form!=1:
        parry()
        return
    if ability_cd>0 or guard>0 or dive>0: return
    # Convert either opening input to a dive. Keep the hit list if the
    # weapon has already connected, so the same target isn't struck twice.
    if strike<0: struck=[]
    strike=-1
    attack_buffer=0
    dash_buffer=0
    dash=0
    practicing=false
    kick=0
    dive=.29
    ability_cd=1.05
    dive_dir=face
    if body()==STORM_GULL and special(): Abilities.gusts(self)
    invincible=maxf(invincible,dive)
    sound.emit("dive")

func rest():
    hp=max_hp
    reserves.fill(-1)

func grow_heart():
    var limit=10+vaults+Lanterns.heart_bonus(self)
    max_hp=mini(limit+(max_hp-capacity(0)),max_hp+1)

func capacity(family):
    return body_capacity(body(family))

func body_capacity(id):
    if not world.kin: return max_hp
    return max_hp-Kinship.HEARTS[body()]+Kinship.HEARTS[id]

func reserve_index(id):
    return id if rotation or not id else (id-1)%3+1

func body_health(id):
    if id==body(): return hp
    var saved=reserves[reserve_index(id)]
    return body_capacity(id) if saved<0 else mini(body_capacity(id),saved)

func health(family):
    return body_health(body(family))

func pace():
    var base=Kinship.PACE[body()] if world.kin else 100
    return base*(1+.05*(level-1)) if skills.training else base

func change_form(next,id=-1):
    if id<0: id=body(next)
    if world.kin or rotation:
        if hp<=0 or next not in forms or id==body(): return
        reserves[reserve_index(body())]=hp
        hp=body_health(id)
        max_hp=body_capacity(id)
    if rotation and next:
        variants&=~(variant_for(next+3)|variant_for(next+6))
        variants|=variant_for(id)
    skills.reset()
    dive=0
    guard=0
    form=next
    burst(pos-Vector2(0,10),"bcff91",26)
    if skills.training: tell("%s / LV %d"%[form_name(),level],.8)
    elif world.kin: tell(form_name(),.8)
    else: tell(form_name())
    sound.emit("shift")

func at_forge():
    if not ground or hp<=0 or recovery_time>0 or (groves and groves.inside): return false
    if market.near(self): return true
    return Lanterns.site(self)==Lanterns.KILN and Lanterns.near(self)

func forge_index(row):
    return row+3*forge_page if row else 0

func can_fuse(index):
    if world.kin and not at_forge(): return false
    var parts=WEAPONS[index].parts
    for part in parts:
        if bag[part]<parts.count(part): return false
    return index not in gear

func fuse(index):
    if world.kin and (mode!="forge" or not at_forge()): return
    if not can_fuse(index) and index not in gear:
        sound.emit("hurt")
        return
    if index not in gear:
        for part in WEAPONS[index].parts: bag[part]-=1
        gear.append(index)
    weapon=index
    strike=-1
    mode="play"
    tell(WEAPONS[index].name)
    burst(pos,WEAPONS[index].color,18)
    sound.emit("feather")

func step(dir,attacking,dt,jump_held=false,dash_held=false):
    world.tick([self],[Frame.new(dir,attacking,jump_held,dash_held)],dt)

enum { PAUSED, RECOVERING, READY }
var previous_footing
var recovery_direction
var recovery_dash

func advance_visuals(dt):
    elapsed+=dt
    for i in range(deaths.size()-1,-1,-1):
        if elapsed>=deaths[i].start+deaths[i].duration: deaths.remove_at(i)
    for effect in flashes.duplicate():
        effect.age+=dt
        if effect.age>=.34: flashes.erase(effect)
    for spark in sparks.duplicate():
        spark.age+=dt
        if spark.age>=.18: sparks.erase(spark)

func advance_actor(dir,attacking,dt,jump_held,dash_held):
    if recovery_time>0: release_dash=dash_held
    elif not dash_held: release_dash=false
    if held_direction!=Vector2.ZERO and dir.normalized().dot(held_direction)<.9:
        held_direction=Vector2.ZERO
    # Keep button buffers intact while the contact frame is held.
    if hit_pause>0:
        hit_pause=maxf(0,hit_pause-dt)
        if is_zero_approx(hit_pause): hit_pause=0
        return PAUSED
    advance_visuals(dt)
    if finale:
        effects(dt)
        if deaths.is_empty():
            finale=false
            mode="won"
            sound.emit("clear")
        return PAUSED
    shift_cd=maxf(0,shift_cd-dt)
    door_cooldown=maxf(0,door_cooldown-dt)
    timeout=maxf(0,timeout-dt)
    invincible=maxf(0,invincible-dt)
    dodge_time=maxf(0,dodge_time-dt)
    hurt=maxf(0,hurt-dt)
    hit_caption_time=maxf(0,hit_caption_time-dt)
    shake=maxf(0,shake-dt)
    recharge=maxf(0,recharge-dt)
    dash=maxf(0,dash-dt)
    dash_window=maxf(0,dash_window-dt)
    cooldown=maxf(0,cooldown-dt)
    guard=maxf(0,guard-dt)
    dive=maxf(0,dive-dt)
    ability_cd=maxf(0,ability_cd-dt)
    if districts or skills.pulling(self): skills.tick(self,dt)
    hop=maxf(0,hop-dt)
    if recovery_time>0:
        recovery_time=maxf(0,recovery_time-dt)
        return RECOVERING
    var staggered=stagger>0
    if held_direction!=Vector2.ZERO or staggered: dir=Vector2.ZERO
    if release_dash or staggered: dash_held=false
    if dash_buffer>0 or dash_held or dir.length_squared()>0 or attacking or attack_buffer>0 or buffer>0 or dive>0 or guard>0: awake=true
    pogo_lock=maxf(0,pogo_lock-dt)
    impact_time=maxf(0,impact_time-dt)
    # Capture short stick flicks at the press. Keep a launched cut facing
    # the same way even if the player releases the stick before contact.
    var vertical=cut_buffer if attack_buffer>0 and absf(cut_buffer)>.38 else dir.y
    var down_pressed=vertical>.38
    # One fresh press plus the other held input, in either order. Holding
    # both through the cooldown must not launch another dive.
    var combo=(attack_buffer>0 and (dash_held or dash_buffer>0)) or (dash_buffer>0 and attacking)
    var down_cut_queued=not top and down_pressed and (not ground or buffer>0)
    var diving=not staggered and form==1 and combo and not pogoing() and not down_cut_queued
    previous_footing=pos if top and ground else null
    move(dir,dt,jump_held,dash_held,diving)
    stagger=maxf(0,stagger-dt)
    if mode=="lost": return PAUSED
    buffer=maxf(0,buffer-dt)
    dash_buffer=maxf(0,dash_buffer-dt)
    # A downward cut is a deliberate press. Rebounds can chain even with a
    # slow weapon, but they cannot deal extra damage during its recovery.
    var downward=not top and not ground and down_pressed
    var ready=(attacking or attack_buffer>0) and cooldown<=0
    if downward: ready=attack_buffer>0 and pogo_lock<=0
    if ready and not staggered and strike<0 and dive<=0 and guard<=0:
        practicing=false
        if downward:
            pogo_lock=.30
            aim=Vector2.DOWN
        else:
            start_recovery()
            if WEAPONS[weapon].get("alternate",false): rising_cut=not rising_cut
            aim=Vector2.UP if not top and vertical<-.38 else face
        strike=0.0
        # An earlier projectile may still be in flight with its own hit list.
        struck=[]
        attack_buffer=0
        sound.emit(WEAPONS[weapon].cue)
    attack_buffer=maxf(0,attack_buffer-dt)
    if attack_buffer<=0: cut_buffer=0.0
    recovery_direction=dir
    recovery_dash=dash_held
    return READY

func resolve_contact(dt):
    if strike>=0: swing(dt)
    # Resolve a live blade before a body touching the same obstacle.
    if awake and not above_hazard() and (top or impact_time<=0):
        for thorn in cave.thorns(checkpoint,hazard_clock):
            if thorn.distance_to(pos-Vector2(0,9))<17:
                damage(1,0,pos-thorn)
    if has_spikes(): check_spikes()
    if top: check_pools(dt,previous_footing)
    elif checkpoint in cave.ridges: check_ridge()
    if recovery_time>0:
        held_direction=recovery_direction.normalized()
        release_dash=recovery_dash
        return false
    return mode=="play"

func collect(dt):
    market.step(self,dt)
    var fruit=cave.food[checkpoint]
    if fruit!=null and hp<max_hp and pos.distance_to(fruit)<21:
        hp=mini(max_hp,hp+2)
        cave.food[checkpoint]=null
        burst(fruit,"ff747d",10)
        sound.emit("feather")

func move(dir,dt,jump_held=false,dash_held=false,diving=false):
    kick=maxf(0,kick-dt)
    wall_grace=maxf(0,wall_grace-dt)
    var jumping=buffer>0 and stagger<=0
    if skills.pulling(self) and (jumping or dash_buffer>0 or hurt>0): skills.lifetime=0
    var pulling=skills.pulling(self) and dt>0
    if districts and skills.anchored(self):
        dir=Vector2.ZERO
        recoil=Vector2.ZERO
    var drift=recoil
    recoil*=exp(-12*dt)
    if not top:
        if dir.y>0 and jumping and ground and cave.shelf_landing(checkpoint,pos,pos,world.crumbling).has_area():
            pos.y+=3
            speed.y=50
            coyote=0
            jump_time=-1
            buffer=0
            jumping=false
            ground=false
        dir.y=0
        dir.x=signf(dir.x)
    moving=dir.length_squared()>0
    if moving:
        face=dir.normalized()
        phase+=dt*12
    if diving: ability()
    if dash_buffer>0 and stagger<=0 and recharge<=0 and dive<=0 and guard<=0:
        rammed.clear()
        dash=.19 if form==1 else .13
        dash_window=Combat.PULSE_DASH if checkpoint==Cavern.BOSS and active[0].pattern=="Pulse" else .40
        dash_dir=face
        recharge=.6
        dodge_time=dash+.07
        dash_buffer=0
        sound.emit("dash")
    # Only the initial press grants dodge frames and the Pulse counter.
    # Holding carries speed in the last facing direction even at neutral.
    sprinting=dash_held and dash<=0 and dive<=0 and guard<=0
    if sprinting:
        dash_dir=face
        if not moving: phase+=dt*12
        moving=true
    if top:
        # Resolve the landing before consuming another buffered jump.
        if jumping and ground:
            if districts: skills.launch(self)
            hop=HOP_TIME
            buffer=0
            sound.emit("leap")
        elif jumping and districts: skills.flap(self)
        ground=hop<=0
        speed=dash_dir*DASH_SPEED if dash>0 or sprinting else face*(107*pace()*.01) if moving else Vector2.ZERO
        if dive>0: speed=dive_dir*405
        if pulling: speed=skills.pull_velocity(self,dt)
        if groves and groves.inside and groves.step_at(checkpoint)==groves.OPEN:
            # A quiet eddy at the flower gives the player time to gather it.
            if pos.x>groves.origin.x+320 and pos.x<groves.bloom(self).x:
                speed.x+=24
        pos=cave.slide(checkpoint,pos,(speed+drift)*dt)
        return
    # Adapted from Bellfall Vale's buffered jump and late takeoff.
    coyote=.095 if ground else maxf(0,coyote-dt)
    if jumping and wall_grace>0 and not ground and hurt<=0 and dive<=0:
        kick=.19
        wall_lessons+=1
        wall_grace=0
        face=Vector2(-last_wall,0)
        speed.x=-last_wall*198
        wall=0
        coyote=.095
        dash=0
        sprinting=false
        burst(pos,"8bffc4",8)
    if jumping and (coyote>0 or (skills.kind(self)==1 and jumped<2)):
        if districts and coyote>0: skills.launch(self)
        jumped=1 if coyote>0 else 2
        jump_time=0
        released=false
        speed.y=-LIFT
        buffer=0
        coyote=0
        sound.emit("leap" if jumped==1 else "flutter")
        burst(pos,"7af7bb",6)
    if jump_time>=0:
        released=released or not jump_held
        if released and jump_time+0.00001>=MIN_LIFT:
            speed.y*=.42
            jump_time=-1
    if jump_time>=0 and jump_time+0.00001<MAX_LIFT:
        speed.y=-LIFT*(1.22 if skills.boosting else 1.0)
    else:
        speed.y=minf(425,speed.y+dt*(GRAVITY if speed.y<0 else FALL_GRAVITY))
    if districts and jumped==2 and skills.kind(self)==1 and jump_held and not ground:
        speed.y=minf(speed.y,88)
    if jump_time>=0:
        jump_time+=dt
        if speed.y>=0: jump_time=-1
    if kick>0 and dash<=0:
        speed.x=move_toward(speed.x,dir.x*136,dt*220)
        face=Vector2(signf(speed.x),0)
        sprinting=false
    elif dash>0 or sprinting: speed.x=dash_dir.x*DASH_SPEED
    elif dive>0: speed.x=dive_dir.x*405
    else:
        var walk=136*pace()*.01
        speed.x=move_toward(speed.x,dir.x*walk,dt*(2100 if ground else 2250))
        if absf(speed.x)>walk: speed.x=dir.x*walk
    if pulling: speed=skills.pull_velocity(self,dt)
    var prev=pos
    # Resolve the sides before the head and feet. Even a dive moves less
    # than one 16 px cell per tick, so an entire tile cannot be skipped.
    var right=cave.rooms[checkpoint].end.x-Cavern.SIDE_MARGIN
    pos.x=clampf(pos.x+(speed.x+drift.x)*dt,Cavern.SIDE_MARGIN,right)
    wall=0
    if not cave.clear_body(checkpoint,pos):
        var side=signf(pos.x-prev.x)
        var col=floorf((pos.x+side*Cavern.BODY.x)/16)
        pos.x=(col+(1 if side<0 else 0))*16-side*Cavern.BODY.x
        speed.x=0
        for shaft in cave.shafts.get(checkpoint,[]):
            if shaft.has_point(pos):
                climb_wall(side,dir)
                break
    elif checkpoint==Cavern.BOSS and cave.arena_vines.has_point(pos):
        # The arena is bounded by the movement clamp, not interior rock.
        if pos.x==Cavern.SIDE_MARGIN: climb_wall(-1,dir)
        elif pos.x==right: climb_wall(1,dir)
    pos.y+=(speed.y+drift.y)*dt
    if pos.y<prev.y and not cave.clear_body(checkpoint,pos):
        var head=cave.cell_at(pos-Vector2(0,Cavern.BODY.y))
        pos.y=Cavern.FLOOR_Y+(head.y+1)*16+Cavern.BODY.y
        speed.y=0
        jump_time=-1
    if pulling and not skills.pulling(self): speed=Vector2.ZERO
    var floor_y=cave.landing(checkpoint,prev,pos,world.crumbling)
    ground=floor_y!=-INF
    if ground:
        if speed.y>205: sound.emit("land")
        wall=0
        wall_grace=0
        kick=0
        pos.y=floor_y
        speed.y=0
        jumped=0
        jump_time=-1

func climb_wall(side,dir):
    if dir.x!=side or hurt>0 or dive>0: return
    wall=side
    last_wall=side
    wall_grace=.1
    speed.y=minf(speed.y,32)
    sprinting=false

func check_ridge():
    var route=cave.ridges[checkpoint]
    var bed=route.teeth
    var body=Rect2(pos-Cavern.BODY,Cavern.BODY+Vector2(Cavern.BODY.x,0))
    if bed.has_area() and (body.intersects(bed) or (pos.y==bed.end.y and bed.has_point(pos-Vector2.DOWN))):
        recover_at(bank)
        return
    for hazard in route.hazards:
        if not body.intersects(hazard.rect): continue
        # A dodge or dive cannot pass through barbs. Respect post-hit recovery.
        if hurt<=0 and (invincible<=0 or dive>0):
            guard=0
            invincible=0
            dodge_time=0
            damage(1,0)
            if hazard.has("side"):
                wall=0
                wall_grace=0
            speed.y=155 if hazard.down else -160
            jump_time=-1
            ground=false
            dive=0
            dash=0
            recoil.x=signf(pos.x-hazard.rect.get_center().x)*110
        return
    if not ground: return
    for ledge in route.ledges:
        if pos.y==ledge.position.y and pos.x>=ledge.position.x and pos.x<=ledge.end.x:
            bank=Vector2(ledge.get_center().x,pos.y)
    if pos.distance_to(route.perch)<23 and checkpoint not in summit_loot:
        summit_loot[checkpoint]=true
        bag[1]+=1
        hp=mini(max_hp,hp+1)
        burst(pos,"ffd286",18)
        sound.emit("feather")
        tell("+1",1.15,1)
    if pos.y==route.roost.position.y and absf(pos.x-route.roost.get_center().x)<34 and checkpoint not in wing_loot:
        wing_loot[checkpoint]=true
        rest()
        for part in range(1,4): bag[part]+=1
        burst(pos,"95faff",24)
        sound.emit("bell")
        tell("Full heal / +1 each part")

# A failed crossing cancels the old movement, including held sprint and
# buffered actions. Releasing or steering away re-arms the original input.
func recover_at(footing):
    guard=0
    invincible=0
    dodge_time=0
    damage(1,0)
    if mode=="lost": return
    pos=footing
    speed=Vector2.ZERO
    recoil=Vector2.ZERO
    moving=false
    ground=true
    stagger=0
    jump_time=-1
    jumped=0
    wall=0
    wall_grace=0
    hop=0
    impact_time=0
    poison=0
    recovery_time=RECOVERY
    burst(pos,"95f6df",16)

func check_pools(dt,footing=null):
    var grounded=not above_hazard() and dash<=0 and dive<=0
    pool_grace=maxf(0,pool_grace-dt) if grounded and footing!=null else 0.0
    poison=maxf(0,poison-dt)
    var safe=grounded and ground
    for pool in cave.pools[checkpoint]:
        # Leave enough dry ground to begin a fresh hop after recovery.
        if pool.rect.grow(14).has_point(pos): safe=false
        if not pool.rect.has_point(pos) or above_hazard(): continue
        # A walk onto the lip may precede the jump input by a few ticks.
        # Keep landings immediate and never let a sprint skip the whole bed.
        if grounded and footing!=null and not pool.rect.has_point(footing):
            pool_grace=.065
            pool_edge=footing
        if pool_grace>0 and pos.distance_to(pool_edge)<=7: continue
        # The raised beds require height. A dash can still clear liquid or pits.
        if pool.kind>=Cavern.SPIKES:
            recover_at(safe_ground)
            return
        if not grounded: continue
        if pool.kind==Cavern.POISON:
            # Even a walking slime clears a 16 px strip in 0.15 s. Hit on
            # contact, then let normal hurt immunity space out further hits.
            guard=0
            var before=hp
            damage(1,0,Vector2.ZERO,"Poison")
            if hp<before: poison=.32
        elif pool.kind==Cavern.PIT:
            recover_at(safe_ground)
            return
        else:
            guard=0
            damage(2,0,pos-pool.rect.get_center(),"Lava")
    if safe: safe_ground=pos

func above_hazard():
    return top and hop>0

func above_enemy():
    # Only the high part of the arc clears an enemy's body.
    return top and hop>.085 and hop<HOP_TIME-.085

func start_recovery():
    recovery=weapon_cooldown(weapon)
    cooldown=recovery

func has_spikes():
    return not top and checkpoint==0 and not spike_reward

func check_spikes():
    if pos.x>=cave.spike_end+42 and ground and pos.y==Cavern.FLOOR_Y:
        spike_reward=true
        for i in range(1,4): bag[i]+=1
        burst(pos,"ffcf78",22)
        sound.emit("bell")
        tell("+1 each part")
    elif pos.x>=Cavern.SPIKE_X-5 and pos.x<=cave.spike_end+5 and pos.y>=Cavern.SPIKE_TIP:
        burst(pos,"ff645b",14)
        recover_at(Vector2(Cavern.SPIKE_X-48,Cavern.FLOOR_Y))

func pogoing():
    return not top and strike>=0 and aim==Vector2.DOWN

func rebound(point):
    recoil=Vector2.ZERO
    speed.y=-REBOUND
    jump_time=-1
    jumped=1  # Refresh exactly one Duskwing air jump.
    coyote=0
    ground=false
    buffer=0
    strike=-1
    impact_point=point
    impact_time=.12
    shake=.04
    burst(point,"92ffe6",12)
    sound.emit("bounce")

func down_cut(dt):
    strike+=dt*21
    if strike>=6 or ground:
        strike=-1
        return
    if strike<1 or strike>=4.5: return
    var reach=WEAPONS[weapon].reach-8
    if checkpoint in cave.ridges:
        var bed=cave.ridges[checkpoint].teeth
        if pos.x>=bed.position.x and pos.x<bed.end.x and pos.y<=bed.position.y and bed.position.y-pos.y<=reach:
            rebound(Vector2(pos.x,bed.position.y))
            return
    if has_spikes() and pos.x>=Cavern.SPIKE_X-8 and pos.x<=cave.spike_end+8:
        var gap=Cavern.SPIKE_TIP-pos.y
        if gap>=0 and gap<=reach:
            rebound(Vector2(pos.x,Cavern.SPIKE_TIP))
            return
    for thorn in cave.thorns(checkpoint,hazard_clock):
        if absf(thorn.x-pos.x)<=19 and thorn.y>=pos.y and thorn.y-pos.y<=reach+12:
            rebound(thorn-Vector2(0,12))
            return
    for f in active:
        var gap=f.pos.y-pos.y
        if not targetable(f) or absf(f.pos.x-pos.x)>10+10*f.scale or gap<9*f.scale or gap>reach+18*f.scale: continue
        rebound(f.pos-Vector2(0,15*f.scale))
        if cooldown<=0:
            start_recovery()
            hit(f,weapon_power(),attack_type(),Vector2.ZERO,Hit.POGO)
        return

func attack_type(index=weapon):
    return form if WEAPONS[index].kind<0 else WEAPONS[index].kind

func weapon_cooldown(index):
    return Abilities.recovery(index,market.upgrades[market.HASTE])

func level_bonus():
    if skills.training: return [0,0,1,3][level]
    return mini(3,floori((level-1)/3.0))

func weapon_power(index=weapon):
    return Abilities.power_at(index,level_bonus())

func fires_shot(index=weapon):
    return shot(index)!=null

func shot(index):
    return Abilities.shot(index,body(),special())

func swing(dt):
    if pogoing():
        down_cut(dt)
        return
    var w=WEAPONS[weapon]
    var anim=cast[animation_pack(body())].actions.strike
    strike+=anim.fps*w.rate*dt
    if strike>=anim.frames:
        strike=-1
        return
    if not Abilities.contact(anim,strike): return
    if groves: groves.strike(self)
    var power=weapon_power()
    if fires_shot() and not "cast" in struck:
        sound.emit("magic")
        struck.append("cast")
        prime_crossing(3)
        Abilities.launch(self,power)
    for f in active:
        if not targetable(f) or f in struck: continue
        var direction=Abilities.contact_direction(w,top,aim,f.pos-pos,f.scale)
        if direction!=Vector2.ZERO:
            struck.append(f)
            if f.boss and f.state=="windup" and f.pattern=="Fault" and 1 not in forms:
                expose(f)
            hit(f,power,attack_type(),direction,Hit.MELEE)
            if not f.boss: f.recoil*=w.get("push",1.0)

func impact(point,direction,color):
    sparks.append({point=point,dir=direction,age=0.0,color=Color(color)})

func push_direction(incoming):
    if not top: incoming.y=0
    return incoming.normalized() if incoming.length_squared()>0 else -face

func trial_seconds():
    return maxi(0,ceili(16+depth*3-trial_time))

func trial_met():
    match trial:
        Cavern.CLEAN: return true
        Cavern.PARRY: return blocked_hit
        Cavern.RUSH: return trial_seconds()>0
    return false

func damage(n,kind,incoming=Vector2.ZERO,source=""):
    if invincible>0 or dodge_time>0 or mode!="play": return
    var push=push_direction(incoming)
    var point=pos-Vector2(0,10)-push*7
    if guard>0:
        blocked_hit=true
        if source in ["Rush","Slam"]: counter_contact()
        impact(point,-push,"8affe3")
        sound.emit("block")
        return
    if trial==Cavern.CLEAN: trial=-1
    var taken=Combat.damage(n,kind,form)
    if skills.pulling(self): skills.lifetime=0
    var loss=mini(hp,ceili(taken*.5) if form==2 else taken)
    last_hit="%s  -%d HP"%[source,loss] if source else ""
    hit_caption_time=1.15 if source else 0.0
    hp-=loss
    invincible=.76
    hurt=.22
    shake=.12
    hit_pause=3.0/60
    impact(point,push,"ff715b")
    burst(point,"ff765d",12)
    if hp==0:
        mode="lost"
        dissolved.emit()
        sound.emit("loss")
        return
    sound.emit("hurt")
    # Three frozen ticks plus two ticks of recoil give 83 ms at 60 Hz.
    stagger=2.0/60
    release_dash=dash>0 or sprinting
    sprinting=false
    kick=0
    dash=0
    dash_window=0
    dive=0
    strike=-1
    buffer=0
    dash_buffer=0
    attack_buffer=0
    cut_buffer=0
    if incoming!=Vector2.ZERO:
        recoil=push*(108 if form==2 else 255)
        if not top:
            speed.x=0
            if ground:
                speed.y=-86 if form==2 else -130
                ground=false
                jump_time=-1

func hit(f,power,kind,incoming=Vector2.ZERO,source=Hit.OTHER,player_hit=true,used=-1):
    if not targetable(f): return
    if world.kin and player_hit: Kinship.provoke(self,f)
    # A shot from a perch must start an exchange. Hold the guard until
    # the marked blast resolves, then allow a ranged punish during stun.
    if f.elite and player_hit and source in [Hit.SHOT,Hit.SPELL] and f.stun<=0 and Combat.out_of_reach(self,f):
        if f.state=="idle" and (not Ecology.applies(self) or Ecology.available(self)):
            awake=true
            f.seat=seat
            start_tell(f,true)
        f.feedback=""
        f.feedback_time=.36
        impact(f.pos-Vector2(0,14),f.pos.direction_to(pos),"d7a6ff")
        sound.emit("block")
        return
    var shield=f.boss and f.stun<=0
    if incoming!=Vector2.ZERO:
        var push=Vector2.UP if not top and incoming.x==0 and incoming.y<0 else push_direction(incoming)
        var point=f.pos-Vector2(0,11*f.scale)-push*7*f.scale
        impact(point,-push if shield else push,"d7a6ff" if shield else "ffba58")
        if source==Hit.MELEE:
            hit_pause=maxf(hit_pause,2.0/60)
            if hurt<=0 and not (shield and f.pattern=="Kiln" and f.state=="windup"): recoil=-push*(99 if shield else 64)
        if not shield and not f.has("heart"): f.recoil=push*(32 if f.boss else 170/f.scale)
    if shield:
        if f.pattern=="Kiln" and f.state=="windup":
            f.hits+=1
            if f.hits>=2:
                expose(f)
                return
        # Pulse the shield in place of a damage number.
        f.feedback=""
        f.feedback_time=.36
        sound.emit("block")
        return
    # Aerial targets are exposed overhead. A beetle's shell yields to a pogo.
    if not f.boss and ((top and f.kind==1) or (f.kind==2 and pogoing())): power+=1
    var typed=Combat.damage(power,kind,f.kind)
    # Apply the firing body's damage limits even if we shifted before impact.
    var peak=skills.tier(used)==3 if skills.training and used>=0 else level_bonus()==3
    var dealt=typed if f.boss else Combat.pack_damage(typed,f.max_hp,peak,source not in [Hit.OTHER,Hit.SPELL],f.elite,depth)
    if Combat.crowned_fox(f) and f.stun<=0:
        dealt=ceili(dealt*.5)
        f.recoil=Vector2.ZERO
    var before=f.hp
    # A heavy swing can only finish the current segment.
    var limit=f.max_hp*(f.stages-Combat.phase(f))/f.stages if f.boss else 0
    if limit>0 and f.hp-dealt<=limit:
        f.hp=limit
        f.stun=0
        f.state="idle"
        f.clock=0
        f.cool=.85
        f.recoil=Vector2.ZERO
        f.combo.clear()
        bolts.clear()
        burst(f.pos-Vector2(0,20),"ff8655",24)
        sound.emit("bell")
    else:
        f.hp=maxi(0,f.hp-dealt)
    f.feedback=str(before-f.hp)
    f.effectiveness=signi(typed-power)
    f.feedback_time=.45
    f.flash=.12
    shake=maxf(shake,.055)
    burst(f.pos-Vector2(0,12),"ffca71",8)
    creature.emit(f,"hit" if f.hp>0 else "death")
    sound.emit("smack" if typed==power else "weak" if typed>power else "resist")
    if f.hp>0: return
    if f.boss and not f.has("heart") and depth==LAST_FLOOR:
        Combat.awaken(f,world.symbiosis)
        bolts.clear()
        sound.emit("shatter")
        return
    # Capture only presentation data. Rewards and exits unlock on the hit.
    deaths.append({native=f.native,pos=f.pos,sprite=f.sprite,skin=f.skin,scale=f.scale,
        face=f.get("facing",f.aim.x),
        push=f.recoil.normalized(),start=elapsed,duration=.96 if f.boss else .58,boss=f.boss})
    if f.has("heart"): deaths.back().heart=true
    elif f.boss and f.state=="open":
        deaths.back().fallen={age=f.clock,left=f.stun}
    sound.emit("absorb")
    if world.symbiosis and trial>=0 and defeated():
        f.trial_bonus=trial_met()
        trial=-1
    credited.emit(f)
    grant_credit(f,used)

func share_shatter(scorer):
    var death=scorer.deaths.back().duplicate()
    death.start=elapsed
    deaths.append(death)

func grant_credit(f,used=-1):
    var fallen=world.party and hp<=0
    if defeated():
        bolts.clear()
        if checkpoint==cave.vault:
            vaults+=1
            grow_heart()
            rest()
            sound.emit("bell")
    var amount=3 if f.boss else 2 if f.elite else 1
    var promoted=false
    if used<0: used=body()
    if skills.training:
        if not fallen: promoted=skills.earn(used,amount)
    else:
        xp+=amount
        if xp>=3:
            level+=1
            xp-=3
            promoted=true
    if promoted:
        grow_heart()
        if (world.kin or rotation) and used!=body():
            reserves[reserve_index(used)]=mini(body_capacity(used),body_health(used)+2)
        else: hp=mini(max_hp,hp+2)
        sound.emit("feather")
        if skills.training:
            var reward=" / "+SPECIAL_NAMES[used] if skills.tier(used)==3 else ""
            tell("%s / LV %d"%[FORMS[used],skills.tier(used)]+reward,1.8)
        else: tell("Level %d"%level)
    if f.boss:
        cleared=true
        if world.symbiosis:
            tell("Nightheart released" if f.has("heart") else "Crown broken / Essence at the crystal")
        elif depth<=3:
            if not f.kind in forms: forms.append(f.kind)
            change_form(f.kind)
            tell(form_name()+(" / Crown broken" if world.kin else " absorbed"),1.6)
        elif depth<LAST_FLOOR:
            market.charges[1]+=2
            market.selected=1
            tell("Crown broken / Flurry +2" if world.kin else "Flurry +2",1.6)
        bolts.clear()
        rest()
        guardian_defeated.emit()
        if depth==LAST_FLOOR and not world.symbiosis:
            finale=true
            completed.emit()
            tell("Nightheart released")
    else:
        var parts=Kinship.parts(self,f)
        if parts:
            bag[f.kind]+=parts
            drops.append({pos=f.pos-Vector2(0,16),part=f.kind,ttl=.72})
            if not promoted and (timeout<=0 or not notice.begins_with("Level")):
                tell("+%d"%parts,1.15,f.kind)
    if checkpoint==cave.vault and defeated():
        tell("+1 max HP")
    if trial>=0 and defeated():
        if trial_met():
            for part in [1,2,3]: bag[part]+=1
            sound.emit("bell")
            tell("Bonus  +1 of each part",2.0)
        trial=-1
    if f.get("trial_bonus",false):
        for part in [1,2,3]: bag[part]+=1
    if cave.west and defeated(): cave.west.reward(self)
    if fallen: hp=0

func start_tell(f,retaliate=false):
    var habitat=Ecology.applies(self)
    if retaliate:
        f.pattern="Brand"
        f.mark=pos
        f.aim=f.pos.direction_to(pos)
    # Boars keep their charge even in districts with ranged attack rules.
    elif habitat and not Combat.briar_boar(f):
        Ecology.plan(self,f)
    else:
        if f.combo.is_empty():
            f.combo=Combat.sequence(f,depth if f.boss or f.elite else mini(3,depth),rng)
            f.turn+=1
        f.pattern=f.combo.pop_front()
        f.mark=f.pos if f.pattern=="Crown" else pos
    f.hits=0
    f.wind=Combat.windup(f,mini(3,depth) if not f.boss else depth)
    if habitat: f.wind=maxf(f.wind,Ecology.TELL)
    creature.emit(f,"tell")
    f.state="windup"
    f.clock=0
    f.contacts.clear()
    if f.has("heart") and f.pattern=="Rush":
        f.mark=Combat.charge_end(f.pos,pos,cave.rooms[checkpoint],top)
        f.aim=f.pos.direction_to(f.mark)
        return
    var target=pos-f.pos
    if not top and f.pattern not in ["Bolt","Fan","Volley"] and not (f.pattern=="Rush" and Travel.flies(f)):
        target.y=0
    if target.length()>1: f.aim=target.normalized()

func expose(f):
    f.state="open"
    f.clock=0
    f.stun=2.45 if f.has("heart") else 3.05-.3*(Combat.phase(f)-1)
    f.combo.clear()
    f.feedback=""
    f.feedback_time=0
    bolts.clear()
    burst(f.pos-Vector2(0,18),"75ffe8",26)
    sound.emit("shatter")

func release(f,players=[]):
    f.state="strike"
    f.clock=0
    # A counter can skip the entire strike state between LAN snapshots.
    if world.party and (f.boss or f.has("rival")): f.releases=f.get("releases",0)+1
    creature.emit(f,"attack")
    if f.has("heart") and f.pattern=="Rush":
        rival_contact(f,f.get("seat",0))
        return
    if f.pattern=="Eclipse":
        var opened=false
        for a in players if players else [self]:
            if a.mode!="play": continue
            if Combat.in_light(a.pos.x,f.pos.x): opened=true
            else: a.damage(Combat.strike_power(f),0,a.pos-f.pos,"Eclipse")
        if opened: expose(f)
        return
    if f.pattern in Combat.BLASTS:
        if not f.boss: f.stun=Combat.PUNISH
        if Combat.in_blast(f.pattern,pos.distance_to(f.mark)) and not above_enemy():
            damage(Combat.strike_power(f),f.kind,pos-f.pos,f.pattern)
        return
    # A successful counter can replace the strike state on this very tick.
    if f.pattern=="Slam" or f.pattern in Combat.TRIAL:
        var center=pos-Vector2(0,12) if f.pattern in ["Pulse","Bloom"] else f.pos
        if f.pattern=="Rime": center=f.mark
        flashes.append({pattern=f.pattern,pos=center,target=pos,age=0.0})
    if f.pattern in Combat.TRIAL:
        if f.pattern=="Rime" and pos.distance_to(f.mark)>Combat.RIME_RADIUS:
            expose(f)
        elif f.pattern=="Pulse" and (dash_window>0 if top else pos.y<Cavern.FLOOR_Y-Combat.PULSE_HEIGHT):
            expose(f)
        elif f.pattern=="Bloom" and guard>0 and (form==2 or (form==0 and 2 not in forms)):
            expose(f)
        elif f.pattern not in Combat.BURST_RADIUS or pos.distance_to(f.pos)<=Combat.BURST_RADIUS[f.pattern]:
            # Avoiding the impact preserves health. Only a counter opens the shield.
            damage(Combat.strike_power(f)+(2 if f.has("heart") else 1),f.kind,pos-f.pos,f.pattern)
    elif f.pattern in ["Bolt","Fan","Volley"]:
        var aim=f.aim
        for angle in Combat.bolt_angles(f.pattern):
            bolts.append({pos=f.pos,vel=aim.rotated(angle)*Combat.bolt_speed(depth,f),
                ttl=Combat.BOLT_LIFE,owner=f,kind=f.kind,power=Combat.strike_power(f),pattern=f.pattern})
    elif f.pattern=="Slam":
        burst(f.pos,"ff9061",15)

func in_sight(f):
    var reach=1.35 if world.kin and Kinship.threat(self,f) else 1.0
    return absf(f.pos.x-pos.x)<=205*reach and (not top or absf(f.pos.y-pos.y)<=138*reach)

func monster(f,dt,players=[]):
    if f.state=="awakening":
        f.clock+=dt
        var center=Vector2(Cavern.CENTER.x,Cavern.CENTER.y if top else Cavern.FLOOR_Y)
        f.pos=f.shell.lerp(center,smoothstep(.55,1.65,f.clock))
        if f.clock>=Combat.UNFURL:
            f.state="idle"
            f.clock=0
            sound.emit("bell")
        return
    f.flash=maxf(0,f.flash-dt)
    f.feedback_time=maxf(0,f.feedback_time-dt)
    if not awake or practicing: return
    var rooted=Abilities.tick_status(f,dt)
    # Do not start attacks below the camera when arriving on a high ledge.
    if not f.boss and f.state=="idle" and f.recoil.length_squared()<1:
        if not top and f.pos.y-pos.y>85 and cave.ground_y(checkpoint,pos.x)-pos.y>48: return
        if not in_sight(f): return
    f.cool=maxf(0,f.cool-dt)
    f.travel_cd=maxf(0,f.travel_cd-dt)
    f.clock+=dt
    if f.state in ["jump","burrow"]:
        if f.state=="jump": Travel.jump(self,f,dt)
        else: Travel.burrow(self,f,dt)
        f.recoil*=exp(-12*dt)
        f.phase+=dt*12
        body_contact(f)
        return
    var delta=pos-f.pos
    var flying=not top and Travel.flies(f)
    var flight_x=cave.footing(checkpoint,pos.x).x if flying and f.state=="idle" else pos.x
    var velocity=Vector2.ZERO
    if f.state=="open":
        f.stun=maxf(0,f.stun-dt)
        if f.stun<=0:
            f.state="idle"
            f.cool=.32
    elif f.state=="windup":
        if f.pattern=="Fault" and dive>0 and form==1 and delta.length()<Combat.FAULT_RADIUS:
            dive=0
            speed=Vector2.ZERO
            expose(f)
        elif f.clock>=f.wind: release(f,players)
    elif f.state=="strike":
        if f.stun>0: f.stun=maxf(0,f.stun-dt)
        if f.has("heart") and f.pattern=="Rush":
            # Hit the entire painted lane, including its last point, on every
            # seat. Use seat IDs even if the original target goes down mid-rush.
            if f.pos!=f.mark:
                f.pos=f.pos.move_toward(f.mark,Combat.HEART_SPEED[Combat.phase(f)-1]*dt)
                rival_contact(f,f.get("seat",0))
            else:
                f.state="idle"
                f.cool=Combat.recovery(f,depth)
                f.clock=0
            return
        if f.pattern=="Rush" and f.clock<Combat.RUSH_DURATION: velocity=f.aim*Combat.rush_speed(depth)
        if f.pattern in ["Rush","Slam"] and f.clock<(Combat.RUSH_DURATION if f.pattern=="Rush" else .14):
            var radius=Combat.SLAM_RADIUS if f.pattern=="Slam" else Combat.rush_radius(f)
            if delta.length()<radius and -1 not in f.contacts:
                f.contacts.append(-1)
                if guard>0 and f.pattern=="Rush" and Combat.briar_boar(f):
                    block_contact(f,f.aim)
                    return
                if guard>0 and f.pattern=="Rush": f.contacts.append("parried")
                damage(Combat.strike_power(f),f.kind,f.aim if f.pattern=="Rush" else delta,f.pattern)
            for i in range(active.size()):
                var other=active[i]
                if other!=f and targetable(other) and i not in f.contacts and f.pos.distance_to(other.pos)<radius:
                    f.contacts.append(i)
                    hit(other,2,f.kind,other.pos-f.pos,Hit.OTHER,false)
        if f.clock>.38:
            if f.elite and Combat.briar_boar(f) and f.combo.is_empty():
                f.stun=Combat.PUNISH-.38
            f.state="open" if f.stun>0 else "idle"
            f.cool=Combat.recovery(f,mini(3,depth) if not f.boss else depth)
            f.clock=0
    else:
        var target=delta
        if not top: target.y=0
        if flying: target.x=flight_x-f.pos.x
        if target.length()>1: f.aim=target.normalized()
        var ready=not Ecology.applies(self) or Ecology.available(self)
        var lip=INF
        if not top and not f.boss and checkpoint in cave.floors and absf(target.x)>1:
            # A flyer needs its trailing wing clear of the lip to descend.
            var rear=f.pos.x-signf(target.x)*10 if flying else f.pos.x
            lip=cave.next_lip(checkpoint,rear,pos.x)
            if not rooted and not flying and (ready or not Travel.digs(f)) and Travel.pursue(self,f,lip): return
        var reach=[0,74,74,128,115,84,148][f.sprite]
        if f.has("rival"): reach=[0,125,90,160][f.kind]
        if Combat.crowned_fox(f): reach=154
        var lined_up=lip==INF and (not flying or absf(delta.y)<24)
        if ready and f.cool<=0 and lined_up and (f.boss or f.combo or target.length()<=reach):
            start_tell(f)
        elif (target.length()>32 or lip!=INF) and not f.boss:
            velocity=f.aim*([0,52,33,26,61,49,17][f.sprite]+depth*4)
        elif flying and not lined_up and dt>0:
            # Even the last fraction of a wing must clear the high bank
            # before the flyer can descend to a player hugging the step.
            velocity.x=clampf(target.x/dt,-52,52)
    if f.sprite==4 and top and f.state=="idle" and not f.has("heart"):
        velocity+=f.aim.orthogonal()*sin(f.phase)*34
    if f.sprite==5 and f.state=="strike" and f.clock>.22 and f.pattern=="Slam":
        velocity=-f.aim*94
    if rooted and f.state=="idle": velocity=Vector2.ZERO
    velocity+=f.recoil
    f.recoil*=exp(-12*dt)
    if top:
        f.pos=cave.slide(checkpoint,f.pos,velocity*dt)
        var room=cave.rooms[checkpoint]
        f.pos=f.pos.clamp(room.position+Vector2(16,16),room.end-Vector2(16,16))
    else:
        var edge=cave.rooms[checkpoint].end.x-22
        if has_spikes(): edge=Cavern.SPIKE_X-22
        if flying:
            Travel.fly(self,f,velocity,edge,dt,flight_x)
        else:
            # Cross ledges deliberately. Recoil and ground charges stop at the edge.
            var x=clampf(f.pos.x+velocity.x*dt,22,edge)
            if cave.ground_y(checkpoint,x+signf(velocity.x)*10)==cave.ground_y(checkpoint,f.pos.x):
                f.pos.x=x
    body_contact(f)
    f.phase+=dt*(12 if velocity.length()>0 else 7)

func counter_contact():
    if not special(): return
    if body()==0 and recharge>0:
        recharge=0
        burst(pos,"8affe3",8)
    # Only a freshly raised Ironhorn guard pushes the surrounding pack.
    if body()!=2 or guard<=.34 or guard>.46: return
    for other in active:
        if other.boss or other.elite or not targetable(other) or friendly(other): continue
        var delta=other.pos-pos
        if delta.length_squared()>56*56: continue
        other.recoil=push_direction(delta)*320/other.scale
        burst(other.pos,"ffcd74",6)

func block_contact(f,away):
    blocked_hit=true
    f.recoil=-away*144/f.scale
    f.flash=.12
    counter_contact()
    if Combat.briar_boar(f) and f.state=="strike" and f.pattern=="Rush":
        # Stop the charge before it can finish inside the player and deal
        # contact damage when the short guard expires. Also covers a partner.
        f.state="open"
        f.clock=0
        f.stun=Combat.PUNISH if f.elite else .75
        f.combo.clear()
    impact(pos-Vector2(0,10),-away,"8affe3")
    sound.emit("block")

# A shared attack aims at one seat, but everyone in the telegraphed zone must
# dodge. Keep per-seat contacts separate from enemy indices in the ledger.
func rival_contact(f,seat):
    if f.hp<=0 or friendly(f): return
    if f.pattern in Combat.BLASTS:
        if f.clock==0 and Combat.in_blast(f.pattern,pos.distance_to(f.mark)) and not above_enemy():
            damage(Combat.strike_power(f),f.kind,pos-f.mark,f.pattern)
        return
    if f.pattern not in ["Rush","Slam"]: return
    var rush=f.pattern=="Rush"
    var key=-2-seat
    if key in f.contacts: return
    if not f.has("heart") and f.clock>=(Combat.RUSH_DURATION if rush else .14): return
    if pos.distance_to(f.pos)>=(Combat.rush_radius(f) if rush else Combat.SLAM_RADIUS): return
    f.contacts.append(key)
    if guard>0 and rush and Combat.briar_boar(f): block_contact(f,f.aim)
    else: damage(Combat.strike_power(f),f.kind,f.aim if rush else pos-f.pos,f.pattern)

func body_contact(f):
    # Active blades and successful counters resolve first. A stunned guardian
    # is safe to approach. The player's existing hurt timer handles overlaps.
    if not targetable(f) or not awake or practicing or f.state=="burrow": return
    var delta=pos-f.pos
    if f.has("heart") and f.stun<=0:
        # Charges have their own larger hit zone. Give melee fighters time to
        # step away when a successful break ends and the shell closes.
        if f.state=="strike" and f.pattern=="Rush": return
        if f.state=="windup" and f.pattern=="Kiln": return
        if f.state=="idle" and f.pattern in Combat.TRIAL and f.cool>0: return
        if above_enemy() or impact_time>0: return
        var center=delta if top else delta+Vector2(0,20)
        var radii=Vector2(24,20) if top else Vector2(24,30)
        if (center/radii).length_squared()<1:
            damage(Combat.HEART_CONTACT,0,delta,"Nightheart")
        return
    var width=8+8*f.scale
    var height=width*.78 if top else 13*f.scale
    if Vector2(delta.x/width,delta.y/height).length_squared()>=1: return
    if dive>0:
        if f not in struck:
            struck.append(f)
            hit(f,2+level_bonus(),1,dive_dir)
            if body()==1 and special() and (not f.boss or f.stun>0):
                recharge=0
                ability_cd=minf(ability_cd,.52)
                burst(pos,"85ecff",8)
            if body()==MOONVEIL and special() and f.hp>0 and not f.boss and not f.elite:
                f.snare=maxf(f.get("snare",0.0),1.1)
                burst(f.pos,"c5adff",8)
        return
    if dash>0 and body()==BRIAR_BOAR and special():
        if f not in rammed:
            rammed.append(f)
            hit(f,3+level_bonus(),2,dash_dir)
            if not f.boss: f.recoil=dash_dir*320/f.scale
        return
    if friendly(f): return
    # The five outer guardians deal damage through their signalled attacks.
    if f.boss or f.stun>0 or f.flash>0 or invincible>0 or impact_time>0 or above_enemy(): return
    # During a telegraph the waiting pack must leave room to dodge.
    if Ecology.applies(self) and f.state in ["idle","jump"] and not Ecology.available(self): return
    # A parried charge can still overlap after the guard ends.
    if f.state=="strike" and "parried" in f.contacts: return
    var away=push_direction(delta)
    if guard>0:
        block_contact(f,away)
        return
    # Dodge frames evade attacks, but bodies stop a dash.
    var rushing=dash>0 or sprinting
    dodge_time=0
    damage(2 if rushing or f.elite else 1,0,away,"Dash impact" if rushing else "Contact")
    f.recoil=-away*94/f.scale

func burst(p,color,n):
    for i in range(n):
        particles.append({pos=p,vel=Vector2.from_angle(cosmetics.randf()*TAU)*cosmetics.randf_range(16,80),
            ttl=cosmetics.randf_range(.15,.48),color=Color(color)})

func effects(dt,targets=[]):
    for b in bolts.duplicate():
        if bolts.is_empty(): break
        b.ttl-=dt
        var shooter=self
        if world.team and b.has("shooter"): shooter=world.team.get_ref().actors[b.shooter]
        if b.get("bomb",false):
            Abilities.tick_bomb(shooter,b,dt)
            continue
        b.pos+=b.vel*dt
        if b.ttl<=0 or Combat.bolt_blocked(self,b.pos):
            bolts.erase(b)
            continue
        if b.owner!=null:
            var touched=false
            for actor in targets if targets else [self]:
                var radius=Combat.BOLT_RADIUS
                if actor.guard>0 and actor.body()==REEFCLAW: radius=Combat.REFLECT_RADIUS
                if actor.mode!="play" or actor.friendly(b.owner) or actor.pos.distance_to(b.pos)>=radius: continue
                touched=true
                if actor.guard>0:
                    blocked_hit=true
                    if actor.body()==0: actor.counter_contact()
                    b.owner=null
                    if world.party: b.shooter=actor.seat
                    b.used=actor.body()
                    b.vel=-b.vel
                    actor.impact(b.pos,-b.vel.normalized(),"8affe3")
                    actor.sound.emit("block")
                else:
                    actor.damage(b.power,b.kind,b.vel,b.get("pattern","Bolt"))
                    bolts.erase(b)
                break
            if mode=="lost": return
            if touched: continue
        for f in active:
            if targetable(f) and f!=b.owner and b.pos.distance_to(f.pos)<12*f.scale+4:
                if "struck" in b:
                    if f in b.struck: continue
                    b.struck.append(f)
                var pierce=b.get("targets",1)>1
                if pierce:
                    b.targets-=1
                    burst(b.pos,"e1fc89",5)
                else: bolts.erase(b)
                shooter.hit(f,b.power,b.kind,b.vel,Hit.SHOT if "struck" in b else Hit.OTHER,b.owner==null,b.get("used",-1))
                if b.get("spores",false): Abilities.spore_burst(shooter,b)
                if not pierce or bolts.is_empty(): break
    visual_effects(dt)

func age_particles(dt):
    for p in particles.duplicate():
        p.pos+=p.vel*dt
        p.vel.y+=dt*120
        p.ttl-=dt
        if p.ttl<=0: particles.erase(p)

func visual_effects(dt):
    age_particles(dt)
    for item in drops.duplicate():
        item.ttl-=dt
        item.pos=item.pos.lerp(pos-Vector2(0,12),dt*7)
        if item.ttl<=0: drops.erase(item)
