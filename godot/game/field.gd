extends RefCounted

# Audio only. Never write timers, identities or random draws into a run.
const Regions=preload("res://game/regions.gd")
const Travel=preload("res://game/travel.gd")
const Bank=preload("res://sound/field/cuts.gd")
const RELEASE={"Rime":"pulse","Kiln":"slam","Brand":"slam","Crown":"pulse","Volley":"fan","Flare":"slam"}
const GROVE=["stone","seed","ore"]
const FORMS=[31,25,26,27,28,29,30] # slime and the six body sprites
const RANGE=340.0
const WARNING_FLOOR=-4.0
# Trim only the louder weather recordings towards -25 LUFS before the
# perspective mix. Apply each cut to its own player during a crossfade.
const BED_TRIM_DB={
    "Amber Fen":-2, "Ash Crown":-2, "Blackbriar":-6, "Cloudforge":-8,
    "Honeystep":-4, "Jade Delta":-3, "Saltwind":-7, "Sporeheart":-1,
    "Starfall":-3, "Sunroot":-8, "Velvet Spires":-3
}
var beds=[]
var ids=[-1,-1]
var mix=[0.0,0.0]
var bed_db=-38.0
var locks={}
var idle_delay=1.6
var previous={}
var lamp_delay=1.3

static func identity(f):
    return f.native if f.native>=0 else 24+f.sprite

static func sample_bank():
    var samples={}
    var bank=""
    var data
    for key in Bank.CUTS:
        var cut=Bank.CUTS[key]
        if bank!=cut[0]:
            bank=cut[0]
            data=load("res://sound/field/"+bank+".wav").data
        var stream=AudioStreamWAV.new()
        stream.mix_rate=Bank.RATE
        stream.format=AudioStreamWAV.FORMAT_16_BITS
        stream.data=data.slice(cut[1]*2,cut[2]*2)
        samples[key]=stream
    return samples

# The world is painted manually. Convert hero-relative vectors to the
# viewport listener, retaining distance in both axes even in side view.
static func place(player,offset,warning):
    var screen=player.get_viewport().get_visible_rect().size
    player.position=screen*.5+Vector2(clampf(offset.x/220,-1,1)*screen.x*.34,0)
    var db=-18.0*minf(1,offset.length()/RANGE)
    return maxf(WARNING_FLOOR,db) if warning else db

func reset_room():
    locks.clear()
    idle_delay=1.6
    lamp_delay=1.3
    previous.clear()

func stop_beds():
    for player in beds: player.stop()
    ids=[-1,-1]
    mix=[0.0,0.0]
    bed_db=-38.0

# Keep two reversible fades. On a rapid third change, make space by
# fading out the quieter old layer before starting another decoder.
func blend(scene,dt):
    var target=ids.find(scene.region)
    if target<0:
        target=ids.find(-1)
        if target<0:
            target=0 if mix[0]>mix[1] else 1
        else:
            ids[target]=scene.region
            var name=Regions.NAMES[scene.region].to_lower().replace(" ","_")
            var player=beds[target]
            player.stream=load("res://sound/field/"+name+".ogg")
            player.stream.loop=true
            player.volume_db=-70
            player.play()
    var gain=-25 if scene.overhead else -28
    if scene.encounter!="quiet" or scene.duck>0: gain-=10
    bed_db=move_toward(bed_db,gain,dt*52)
    for i in 2:
        if ids[i]<0: continue
        mix[i]=move_toward(mix[i],1.0 if i==target else 0.0,dt/.85)
        if mix[i]==0 and i!=target:
            beds[i].stop()
            beds[i].stream=null
            ids[i]=-1
        else:
            var trim=BED_TRIM_DB.get(Regions.NAMES[ids[i]],0)
            beds[i].volume_db=bed_db+trim+linear_to_db(maxf(.001,sqrt(mix[i])))

func allow(key,seconds):
    if locks.has(key): return false
    locks[key]=seconds
    return true

# One nearby animal at a time. Movement samples depend on real travel,
# not render frame count. Never fill quiet space during an active tell.
func tick(score,g,dt):
    for key in locks.keys():
        locks[key]-=dt
        if locks[key]<=0: locks.erase(key)
    if score.reduced or score.scene.duck>0 or score.scene.encounter!="quiet": return
    idle_delay-=dt
    if idle_delay>0: return
    idle_delay=.6
    var nearest=null
    var best=180.0
    for f in g.active:
        if f.hp<=0 or f.state!="idle": continue
        var distance=g.pos.distance_to(f.pos)
        if distance<best:
            nearest=f
            best=distance
    if nearest==null: return
    var id=identity(nearest)
    var moved=nearest.pos.distance_to(previous.get(nearest.slot,nearest.pos))>8
    previous[nearest.slot]=nearest.pos
    score.actor(nearest,"move" if moved else "idle")
    idle_delay=3.1+posmod(g.world_seed+id+int(g.elapsed),28)*.1

# Same flame position as scene_lights.gd, independent of graphics settings.
func lamp(g,dt):
    lamp_delay-=dt
    if lamp_delay>0 or (g.groves and g.groves.inside): return Vector2.INF
    lamp_delay=.35
    var nearest=Vector2.INF
    for prop in g.cave.props[g.checkpoint]:
        if prop[0]!=2: continue
        var delta=prop[1]-Vector2(0,44)-g.pos
        if delta.length()<minf(86,nearest.length()): nearest=delta
    if nearest.is_finite(): lamp_delay=5.0+posmod(g.world_seed+g.checkpoint,4)
    return nearest

static func mechanism(g):
    var grove=g.groves
    var step=grove.step_at(g.checkpoint)
    var kind=grove.sites[g.checkpoint].kind
    var pos=grove.origin
    var key=GROVE[kind]
    if step==grove.CLAIMED:
        return ["bloom_pick",pos+Vector2(384,0 if g.top else -48)]
    if kind==grove.STONE:
        pos.x+=144+(step-1)*48
    elif kind==grove.SEEDS:
        if step==0: return ["reset",g.pos]
        pos.x+=grove.STATIONS[grove.pattern[step-1]]
    else:
        pos.x+=256 if step==grove.OPEN else 176
        if step==2: key="moth_wings"
    if step==grove.OPEN: return ["vines",grove.origin+Vector2(304,0)]
    return [key,pos]
