extends RefCounted

# Append only. Checkpoints store the position in each table.
enum { WHIP, BLADE, PIKE, WAND, TWINS, MAUL, FAN }
enum { NOVA, FLURRY }
const Actions=preload("res://actions.gd")
const THORNBUD=6
const SPORE_TOAD=9
const SPORE_RADIUS=54
const POD={angles=[0.0],life=.88,speed=172,kind=3,spores=true}
const DART={angles=[0.0],life=1.05,speed=218,kind=3}
const MOREL_DART={angles=[0.0],life=1.05,speed=218,kind=3,targets=3}
const SPREAD={angles=[0.0,-.34,.34],life=.72,speed=218,kind=3}
const WEAPONS=[
    {name="Gel whip",parts=[],power=2,reach=38,rate=1.0,cooldown=.78,color="72ffc4",kind=-1,cue="whip"},
    {name="Wingblade",parts=[1,2],power=3,reach=48,rate=1.48,cooldown=.58,color="a8ecff",kind=1,cue="blade",alternate=true},
    {name="Briar pike",parts=[2,3],power=5,reach=68,rate=.83,cooldown=1.14,color="ffbd64",kind=2,cue="pike"},
    {name="Star wand",parts=[1,3],power=3,reach=34,rate=.95,cooldown=1.02,color="ffa2f5",kind=3,cue="wand",shot=DART},
    {name="Gale twins",parts=[1,1],power=3,reach=34,rate=1.55,cooldown=.55,color="79ffd6",kind=1,cue="blade",reverse=true,special="Both sides"},
    {name="Sun maul",parts=[2,2],power=5,reach=47,rate=.90,cooldown=1.03,color="ff9173",kind=2,cue="pike",push=1.8,special="Heavy push"},
    {name="Thorn fan",parts=[3,3],power=3,reach=34,rate=1.05,cooldown=1.18,color="cdb1ff",kind=3,cue="wand",shot=SPREAD,special="Triple shot"}]

const SPELLS=[
    {name="Nova",price=4,stock=2,cost=1,recovery=.62,reach=114,bloom_reach=20,power=4,
        effect="burst",snare={weapon=MAUL,bloom=1,duration=.55}},
    {name="Flurry",price=4,stock=2,cost=1,recovery=.62,reach=88,power=2,
        effect="sequence",cuts=4,interval=.105,angles=[-.88,.81,-.35,.39,-1.18,1.22]}]
const HASTE_STEP=.08
const FLIGHT_STEP=.20

static func power_at(index,bonus):
    var power=WEAPONS[index].power+bonus
    return maxi(2,power-1) if index else power

# The animation event supplies the active frames. Recovery starts on press,
# including windup. Form and weapon changes cannot restart the clock.
static func recovery(index,haste):
    return WEAPONS[index].cooldown*(1.0-HASTE_STEP*haste)

static func contact(animation,frame):
    return Actions.in_window(animation,int(frame),"hit")

static func shot(index,body,unlocked=true):
    # Explicit weapon patterns still take precedence over innate shots.
    if body in [3,SPORE_TOAD] and not unlocked: return WEAPONS[index].get("shot",DART)
    if body==SPORE_TOAD: return WEAPONS[index].get("shot",POD)
    if body==THORNBUD: return WEAPONS[index].get("shot",SPREAD)
    return WEAPONS[index].get("shot",MOREL_DART if body==3 else null)

# All darts retain the same ledger as the blade, even after a weapon swap.
static func launch(g,power):
    var projectile=g.shot(g.weapon)
    var speed=projectile.speed*(1.0+FLIGHT_STEP*g.market.upgrades[g.market.FLIGHT])
    for angle in projectile.angles:
        g.bolts.append({pos=g.pos,vel=g.aim.rotated(angle)*speed,ttl=projectile.life,
            owner=null,kind=projectile.kind,power=power,struck=g.struck,targets=projectile.get("targets",1)})
        g.bolts.back().used=g.body()
        if g.world.party: g.bolts.back().shooter=g.seat
        if projectile.get("spores",false): g.bolts.back().spores=true

static func gusts(g):
    # Separate from the dive itself, but the twin gusts share one hit.
    var targets=[]
    for side in [-1,1]:
        g.bolts.append({pos=g.pos,vel=g.dive_dir*side*300,ttl=.5,owner=null,kind=1,
            power=1+g.level_bonus(),struck=targets,gust=true})
        g.bolts.back().used=g.body()
        if g.world.party: g.bolts.back().shooter=g.seat

const BOMB_RECOVERY=1.8
const FUSE=.56

static func bomb(g):
    if not g.bombs() or g.hurt>0 or g.guard>0 or g.ability_cd>0: return
    if g.ground and g.districts: g.skills.sprout(g)
    g.awake=true
    g.ability_cd=BOMB_RECOVERY
    var throw_speed=g.face*166
    if not g.top: throw_speed.y=-108
    g.bolts.append({bomb=true,pos=g.pos,vel=throw_speed,ttl=FUSE,owner=null,
        shooter=g.seat,used=g.body(),power=3+g.level_bonus(),kind=3})
    g.sound.emit("wand")

# One short lob, one explosion. Stop at the last clear point so the
# blast cannot leak through a wall, even when the fuse ends on impact.
static func tick_bomb(g,b,dt):
    if not g.top: b.vel.y+=390*dt
    var next=b.pos+b.vel*dt
    var explode=g.Combat.bolt_blocked(g,next) or b.ttl<=0
    if not explode:
        b.pos=next
        for f in g.active:
            if g.targetable(f) and b.pos.distance_to(f.pos)<12*f.scale+4:
                explode=true
                break
    if not explode: return
    g.bolts.erase(b)
    g.flashes.append({pattern="Spores",pos=b.pos-Vector2(0,10),age=0.0})
    g.sound.emit("shatter")
    for f in g.active:
        if not g.targetable(f) or f.pos.distance_to(b.pos)>SPORE_RADIUS: continue
        if not g.Combat.clear_line(g,b.pos,f.pos): continue
        g.hit(f,b.power,3,f.pos-b.pos,g.Hit.SHOT,true,b.used)

static func spore_burst(g,b):
    g.flashes.append({pattern="Spores",pos=b.pos,age=0.0})
    for f in g.active:
        if not g.targetable(f) or f.pos.distance_to(b.pos)>SPORE_RADIUS: continue
        if not f.boss and not f.elite: f.snare=maxf(f.get("snare",0.0),.85)
        if f in b.struck: continue
        b.struck.append(f)
        g.hit(f,maxi(1,b.power/2),3,f.pos-b.pos,g.Hit.SHOT,true,b.used)

# Side cuts follow a strip, overhead cuts a half disc. Return a zero vector
# for a miss or the direction of the push for a connected swing.
static func contact_direction(w,top,aim,delta,scale):
    var along=delta.length() if top else absf(delta.dot(aim))
    if not top and aim==Vector2.UP: along-=10
    if along>=w.reach+9*scale or (not top and absf(delta.cross(aim))>=24+5*scale):
        return Vector2.ZERO
    if w.get("reverse",false) and (top or aim!=Vector2.UP) and delta.dot(aim)<0:
        return -aim
    return aim if delta.dot(aim)>-12*scale else Vector2.ZERO

# Only ordinary walking pursuit is rooted. Never extend a shield opening,
# freeze a tell, interrupt a leap or erase forced recoil.
static func snare(foe,recipe,weapon,bloom):
    if weapon!=recipe.weapon or bloom<recipe.bloom: return
    if foe.hp<=0 or foe.boss or foe.elite: return
    foe.snare=maxf(foe.get("snare",0.0),recipe.duration)

static func tick_status(foe,dt):
    if not foe.has("snare"): return false
    foe.snare-=dt
    if foe.snare<=0: foe.erase("snare")
    return true

# Each rehearsal starts with one recipe, one two-charge purchase and one
# upgrade rank. No new inventory slots, form changes or free refills.
const BUILDS={
    "duelist":{weapon=TWINS,spell=FLURRY,upgrade="Haste"},
    "ranger":{weapon=WAND,spell=NOVA,upgrade="Flight"},
    "warden":{weapon=MAUL,spell=NOVA,upgrade="Bloom"}}

static func equip(g,style):
    var kit=BUILDS[style]
    g.level=4
    g.max_hp=9
    g.hp=g.max_hp
    g.gear=[WHIP,kit.weapon]
    g.weapon=kit.weapon
    g.market.selected=kit.spell
    g.market.charges[kit.spell]=SPELLS[kit.spell].stock
    g.market.upgrades[g.market.UPGRADES.find(kit.upgrade)]=1
