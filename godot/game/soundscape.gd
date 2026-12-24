extends RefCounted

# No generated beds. A profile chooses occasional existing one-shots and
# a small offset to the floor mix. An empty event slot is intentional.
const PROFILES={
    "spring": {music=-1,air="",interval=0,water="cast"},
    "reef":   {music=-2,air="",interval=0,water="cast"},
    "drift":  {music=-1,air="slash",interval=11,water=""},
    "wind":   {music=0,air="slash",interval=7,water=""},
    "rain":   {music=-2,air="slash",interval=9,water="cast"},
    "stone":  {music=0,air="",interval=0,water=""}
}
# Same order as Regions.NAMES. Changing the deck never changes a biome's mix.
const BIOMES=[
    "spring","drift","reef","drift","rain","stone","wind","stone",
    "rain","drift","stone","reef","spring","rain","drift","stone",
    "drift","wind","rain","wind"]
const PRIORITY={
    "loss":4,"clear":4,
    "bat":3,"beetle":3,"cap":3,"hurt":3,"shatter":3,
    "rush":2,"slam":2,"fan":2,"bolt":2,"pulse":2,"fault":2,"bloom":2,
    "door":1,"shift":1,"bell":1,"guard":1,"block":1,"magic":1
}
const VARIED=["leap","land","whip","blade","smack","rush","bolt"]
var region=-1
var overhead=false
var encounter="quiet"
var music_db=-19.0
var next_gust=0.0
var gust=0
var near_water=false
var water_delay=0.0
var pan=0.0
var duck=0.0
var sequence={}

func bus_for(name):
    return "Warnings" if PRIORITY.get(name,0)>=2 else "Effects"

# Pitch variation is independent of global RNG, gameplay and other cues.
func pitch(name):
    if name not in VARIED: return 1.0
    var n=sequence.get(name,0)
    sequence[name]=n+1
    return .94+.01*posmod(hash(Vector2i(name.hash(),n)),13)

func pressure(g):
    if g.mode!="play": return "menu"
    if g.checkpoint==g.cave.BOSS and not g.cleared: return "guardian"
    for foe in g.active:
        if foe.hp>0 and foe.state in ["windup","strike","burrow"]: return "danger"
    return "quiet"

# Return at most one optional event. Projection switches preserve the gust
# clock. Water responds to the visible spring, not a hidden terrain sample.
func advance(g,spring,dt):
    var id=g.cave.region(g.checkpoint)
    var profile=PROFILES[BIOMES[id]]
    if id!=region:
        region=id
        gust=0
        next_gust=profile.interval*(.45+.05*posmod(g.world_seed+region,8))
    overhead=g.top
    encounter=pressure(g)
    duck=maxf(0,duck-dt)
    music_db=-19.0+profile.music-(1.5 if overhead else 0.0)
    if encounter=="menu":
        music_db=-30.0
        return ""
    if encounter=="guardian": music_db=-19.0
    if encounter=="danger" or duck>0: music_db-=5
    water_delay=maxf(0,water_delay-dt)
    var distance=g.pos.distance_to(spring) if overhead and spring.is_finite() else INF
    var entered=distance<36 and not near_water
    near_water=distance<(52 if near_water else 36)
    if encounter!="quiet" or duck>0: return ""
    if entered and water_delay==0 and profile.water!="":
        pan=clampf((spring.x-g.pos.x)/52,-.6,.6)
        water_delay=2.0
        return profile.water
    if profile.air!="":
        next_gust-=dt
        if next_gust<=0:
            pan=.48 if (gust+region)%2 else -.48
            gust+=1
            next_gust=profile.interval+posmod(g.world_seed+gust*7,4)
            return profile.air
    return ""
