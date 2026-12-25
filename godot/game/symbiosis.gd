extends "res://game/party.gd"

# Only the private recipe uses these mechanisms. Gate IDs are scoped by
# (recipe, seed, floor), independent of the current projection and visitors.
const WEST="west/shortcut"
var gates={}
var airborne={}
var landed={}

var present=[]
var helping=[]
var difficulty="normal"
var proposal={}
var deadline=0
var outcome=""
var encounter=[]
var retry_used=false

func _init(cast,number,top,count=2,level="normal"):
    assert(count in [1,2,3,4] and level in ["easy","normal","hard"])
    super(cast,number,top,IDs.GROVES,count)
    actors[0].world.symbiosis=true
    difficulty=level
    for a in [present,ready,votes,rescue,helping]: a.resize(count)
    present.fill(true)
    reset_inputs()

func reset_inputs():
    cancel()
    votes.fill(false)
    paused=false
    rescue.fill(0)
    helping.fill(-1)
    for g in actors:
        g.buffer=0
        g.attack_buffer=0
        g.dash_buffer=0
        g.cut_buffer=0
        g.sprinting=false

func cancel():
    proposal={}
    ready.fill(-1)

func seats(living=false):
    var result=[]
    for i in actors.size():
        if present[i] and (not living or actors[i].hp>0): result.append(i)
    return result

func credit_others(foe,scorer):
    for i in seats():
        if i!=scorer: actors[i].grant_credit(foe)

func site_changed(seat):
    revision+=1
    var g=actors[seat]
    for i in seats():
        if seat==i: continue
        var a=actors[i]
        if g.groves.step_at(g.checkpoint)==g.groves.CLAIMED:
            for part in [1,2,3]: a.bag[part]+=1
            if a.hp>0: a.hp=a.max_hp
        a.room_entered.emit()

func simulate(frames):
    var living=seats(true)
    if not living: return
    var g=actors[living[0]]
    if not encounter and not g.room_clear():
        encounter=seats()
        for f in g.active:
            if f.boss and not f.has("scaled"):
                f.scaled=encounter.size()
                f.max_hp=roundi(f.max_hp*(1+.7*(f.scaled-1)))
                f.hp=f.max_hp
    var mask=present.duplicate()
    for i in seats(): mask[i]=actors[i].hp>0
    g.world.tick(actors,frames,DT,mask)

func pad(c):
    var w=c.west
    var r=w.fork
    var graph=c.routes[r]
    # The launch shelf can itself be another portal or a shrine. In that
    # case restore the unused lower portal from before compose_routes.
    var point=graph.wing_launch
    for other in c.shrines[r]+c.doors[r].values()+[graph.side[graph.reward]]:
        if point.distance_to(other)<54:
            return graph.side[graph.portals[c.links[r].find(w.shortcut.front())]]
    return point

func rebuild(c):
    if not c or WEST not in gates: return
    var w=c.west
    for room in w.shortcut: c.locks.erase(room)
    if w.seal!=1 or c.top: return
    var r=w.fork
    var start=c.routes[r].wing_launch
    var end=c.ridges[r].roost.position+Vector2(48,0)
    c.doors[r][w.shortcut.front()]=pad(c)
    for i in [1,2]:
        var step=Rect2(start.lerp(end,i/3.0)-Vector2(28,0),Vector2(56,24))
        if step not in c.terraces[r]: c.terraces[r].append(step)

func watch_flight(i):
    var g=actors[i]
    var w=g.cave.west
    if g.mode!="play" or g.form!=1 or g.skills.echo or g.top or g.checkpoint!=w.fork or w.seal!=1 or WEST in gates:
        airborne.erase(i)
        landed.erase(i)
        return
    if g.jumped==2: airborne[i]=true
    if g.ground:
        if g.near_door()!=w.shortcut.front(): landed.erase(i)
        elif airborne.has(i): landed[i]=true
        airborne.erase(i)

func pull(i):
    var g=actors[i]
    if i not in landed or g.hp<=0 or not g.room_clear() or g.bolts or g.hurt>0: return false
    gates[WEST]=i
    revision+=1
    rebuild(g.cave)
    rebuild(g.other_cave)
    for actor in actors:
        actor.bag[1]+=1
        actor.tell("P%d lowered the steps / Gather below"%(i+1),2)
    return true

func destination(g):
    var to=super.destination(g)
    if to in g.cave.west.shortcut and g.cave.west.seal==1 and WEST not in gates: return -1
    return to

func step(inputs):
    for i in actors.size():
        watch_flight(i)
        if KEY_ENTER in inputs[i].get("actions",[]) and pull(i): return
    super.step(inputs)
