extends RefCounted

# Only the real form opens locks. An echo at a cleared rest stop changes
# movement locally without ever entering the form inventory or save data.
const WING=1
const HORN=2
const SPORE=3
const COLORS=["","a8ecff","ffbd64","ffa2f5"]
# Indexed by actual body, including Slime. Empty for legacy checkpoints
# and fixed-stat combat rehearsals. Room and stance resets keep this table.
const SECOND=6
const THIRD=15
var training=[]

func begin_run():
    training.resize(10)
    training.fill(0)

static func valid_training(values):
    if not values is Array or values.size() not in [0,10]: return false
    for value in values:
        if not value is int or value<0 or value>THIRD: return false
    return true

func tier(id):
    if training[id]>=THIRD: return 3
    return 2 if training[id]>=SECOND else 1

func progress(id):
    return training[id] if training[id]<SECOND else training[id]-SECOND

func earn(id,amount):
    var before=tier(id)
    training[id]=mini(THIRD,training[id]+amount)
    return tier(id)>before

var echo=0
var lifted=false
# Spore pads and Reefclaw anchors are mutually exclusive. Their
# position and lifetime already travel together in every party snapshot.
const HOOK_REACH=128
const HOOK_SPEED=400
const HOOK_RECOVERY=1.2
var pad=Vector2.ZERO
var lifetime=0.0
var boosting=false
var float_time=0.0

func reset():
    echo=0
    lifted=false
    lifetime=0.0
    boosting=false
    float_time=0.0

func kind(g):
    return echo if echo else g.form

func lesson(g):
    if not g.districts or not g.cave.west or g.checkpoint!=g.cave.west.spring: return 0
    if not g.room_clear() or g.shrine_index()<0: return 0
    return g.cave.west.seal

func guard(g):
    if not g.districts: return
    var trial=lesson(g)
    if trial and trial not in g.forms:
        echo=trial
        var tip=["","Jump twice / Hold to glide","Brace / Stop recoil","Jump from the sprout"][trial]
        g.tell(g.form_name(trial)+" / "+tip,2.3)
    if not g.ground: return
    match kind(g):
        HORN:
            g.recoil=Vector2.ZERO
            g.speed=Vector2.ZERO
            g.guard=maxf(g.guard,.46)
            if g.body()==2 and not g.special(): return
            # Make space without damage, extra hits or interrupted tells.
            for f in g.active:
                if not g.targetable(f) or g.friendly(f) or f.elite or f.boss or f.state!="idle": continue
                var delta=f.pos-g.pos
                if delta.length()<=52: f.recoil=g.push_direction(delta)*155
            g.burst(g.pos,COLORS[HORN],9)
        SPORE: sprout(g)

func sprout(g):
    pad=g.pos
    lifetime=2.0
    g.burst(pad,COLORS[SPORE],8)

func pulling(g):
    return lifetime>0 and g.body()==g.REEFCLAW and not echo

func clear_pull(g,to):
    var steps=ceili(g.pos.distance_to(to)/4)
    for i in range(1,steps+1):
        var p=g.pos.lerp(to,float(i)/steps)
        if not (g.cave.walkable(g.checkpoint,p) if g.top else g.cave.clear_body(g.checkpoint,p)): return false
    return true

# Prefer a higher shelf in front, then a hostile creature, then rock.
# The anchor is a fixed point. A moving target cannot drag us through stone.
func hook_point(g):
    var c=g.cave
    var r=g.checkpoint
    var best=Vector2.INF
    var reach=HOOK_REACH
    if not g.top:
        for shelf in c.ladders[r]+c.terraces[r]:
            if shelf.position.y>g.pos.y-22 or g.world.crumbling.get(shelf,0.0)>=c.CRUMBLE_TIME: continue
            var x=clampf(g.pos.x+g.face.x*42,shelf.position.x+9,shelf.end.x-9)
            var p=Vector2(x,shelf.position.y)
            var distance=g.pos.distance_to(p)
            if distance>reach or (x-g.pos.x)*g.face.x< -6 or not clear_pull(g,p): continue
            best=p
            reach=distance
        if best!=Vector2.INF: return best
    for f in g.active:
        if not g.targetable(f) or g.friendly(f): continue
        var delta=f.pos-g.pos
        var distance=delta.length()
        if distance>reach or distance<54 or g.face.dot(delta.normalized())<.75: continue
        var p=f.pos-delta.normalized()*32
        if not clear_pull(g,p): continue
        best=p
        reach=distance
    if best!=Vector2.INF: return best
    var dir=g.face if g.top else Vector2(g.face.x,-1).normalized()
    for i in range(4,HOOK_REACH+1,4):
        var p=g.pos+dir*i
        if not (c.walkable(r,p) if g.top else c.clear_body(r,p)):
            return p-dir*4 if i>=32 else Vector2.INF
    return Vector2.INF

func grapple(g):
    if not g.special() or g.ability_cd>0 or g.dash>0 or g.hurt>0 or g.guard>0 or echo: return
    var to=hook_point(g)
    if to==Vector2.INF:
        g.tell("No anchor",.55)
        return
    pad=to
    lifetime=g.pos.distance_to(to)/HOOK_SPEED+.04
    g.ability_cd=HOOK_RECOVERY
    g.jump_time=-1
    g.kick=0
    g.buffer=0
    g.awake=true
    g.sound.emit("whip")

func pull_velocity(g,dt):
    var next=g.pos.move_toward(pad,HOOK_SPEED*dt)
    if next==pad: lifetime=0.0
    return (next-g.pos)/dt

func launch(g):
    boosting=lifetime>0 and kind(g)==SPORE and g.pos.distance_to(pad)<=25
    if not boosting: return
    lifetime=0.0
    if g.top: float_time=.18
    g.burst(pad,COLORS[SPORE],12)

func tick(g,dt):
    lifetime=maxf(0,lifetime-dt)
    if g.ground:
        lifted=false
        boosting=false
        float_time=0.0
    if float_time>0 and g.hop>0 and g.hop<=g.HOP_TIME*.5:
        g.hop+=minf(float_time,dt)
        float_time=maxf(0,float_time-dt)

func flap(g):
    if kind(g)!=WING or lifted or g.hop<=0 or g.hop>g.HOP_TIME*.60: return
    lifted=true
    g.hop=g.HOP_TIME*.90
    g.buffer=0
    g.sound.emit("flutter")
    g.burst(g.pos,COLORS[WING],6)

func anchored(g):
    return kind(g)==HORN and g.ground and g.guard>0

func crossing_reward(g,to):
    var w=g.cave.west
    if not g.districts or not w or to not in w.shortcut: return 0
    if w.seal!=g.form or w.seal not in g.forms: return 0
    for room in w.shortcut:
        if room in g.visited: return 0
    # enter_room saves the updated bag and first visit together.
    g.bag[w.seal]+=1
    return w.seal

func draw(v,g):
    if not g.districts or g.mode!="play": return
    if lifetime>0 and not pulling(g):
        var p=(pad-v.origin).round()
        v.box(p.x-11,p.y-2,22,4,v.INK)
        v.box(p.x-10,p.y-1,20*lifetime/2,2,COLORS[SPORE])
        for x in [-7,7]:
            v.box(p.x+x-1,p.y-6,2,4,"83df9d")
            v.box(p.x+x-3,p.y-7,6,2,COLORS[SPORE])
    if anchored(g) or echo:
        var p=(g.pos-v.origin).round()
        for side in [-1,1]:
            v.box(p.x+side*17-2,p.y-4,5,3,COLORS[kind(g)])
    var id=lesson(g)
    if id and g.timeout<=0:
        var text="{parry} Try "+g.form_name(id) if id not in g.forms else "Return / "+g.form_name(id)
        if v.touch.browser and id not in g.forms: text="Parry / Try "+g.form_name(id)
        v.label_at(11,26,text,COLORS[id])
