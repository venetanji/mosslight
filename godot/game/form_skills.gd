extends RefCounted

# Only the real form opens locks. An echo at a cleared rest stop changes
# movement locally without ever entering the form inventory or save data.
const WING=1
const HORN=2
const SPORE=3
const COLORS=["","a8ecff","ffbd64","ffa2f5"]
var echo=0
var lifted=false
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
            # Make space without damage, extra hits or interrupted tells.
            for f in g.active:
                if not g.targetable(f) or g.friendly(f) or f.elite or f.boss or f.state!="idle": continue
                var delta=f.pos-g.pos
                if delta.length()<=52: f.recoil=g.push_direction(delta)*155
            g.burst(g.pos,COLORS[HORN],9)
        SPORE:
            pad=g.pos
            lifetime=2.0
            g.burst(pad,COLORS[SPORE],8)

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
    if lifetime>0:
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
