extends RefCounted

const Run=preload("res://game/run.gd")
const IDs=preload("res://game/floor_ids.gd")
const RECIPES=[IDs.GROVES,IDs.EXPANDED]
const GROVE=3000
var recipe
var revision=0
const DT=1.0/60
const REVIVE=120
const HELP="Rescue requested"
const RANGE=38
const FLOOR_EXIT=1000
const CRYSTAL=2000
var actors=[]
var ready=[-1,-1]
var rescue=[0,0]
var votes=[false,false]
var paused=false
var ended=false
var tick=0
var transitions=0

func _init(cast,number,top,version=IDs.EXPANDED,count=2):
    assert(version in RECIPES)
    recipe=version
    var a=Run.new(cast,number,top)
    if recipe==IDs.GROVES: a.with_regions(true,true)
    a.roll_forms()
    actors=[a]
    a.world.party=true
    a.world.team=weakref(self)
    for i in range(1,count):
        var b=a.room_partner()
        b.variants=a.variants
        actors.append(b)
        b.regional=a.regional
        b.composed=a.composed
        b.districts=a.districts
        b.interactive=a.interactive
        b.groves=a.groves
    for i in count:
        actors[i].skills.begin_run()
        actors[i].seat=i
        actors[i].story_changed.connect(record_story.bind(i))
        actors[i].credited.connect(credit_others.bind(i))
        actors[i].mechanism_changed.connect(site_changed.bind(i))

func enable_kinship():
    var g=actors[0]
    g.world.kin=true
    g.Kinship.populate(g.cave,g.world_seed)

func record_story(payout,seat):
    revision+=1
    if payout:
        for i in actors.size():
            if i!=seat: Run.Lanterns.reward(actors[i])

func credit_others(foe,scorer):
    share(foe,1-scorer)

func site_changed(seat):
    revision+=1
    var g=actors[seat]
    var ally=actors[1-seat]
    var sites=g.groves
    # Only the triggering actor receives the built-in reward. The single
    # OPEN -> CLAIMED edge credits the other seat just once.
    if sites.step_at(g.checkpoint)==sites.CLAIMED:
        for part in [1,2,3]: ally.bag[part]+=1
        ally.rest()
        ally.tell("Bloom / Full heal and one of each part")
    ally.room_entered.emit()

func share(foe,seat):
    var ally=actors[seat]
    var down=ally.hp==0
    # The scorer resolves the shared trial once after both payouts.
    var trial=ally.trial
    if foe.has("heart"): ally.share_shatter(actors[1-seat])
    ally.grant_credit(foe)
    ally.trial=trial
    if down: ally.hp=0

func destination(g):
    if g.mode!="play" or g.hp==0 or g.recovery_time>0 or g.market.near(g): return -1
    if g.groves:
        if g.ground and g.pos.distance_to(g.groves.portal(g))<24: return GROVE
        if g.groves.inside: return -1
    var shrine=g.shrine_index()
    if shrine>=0: return CRYSTAL+shrine
    if not g.room_clear() or g.door_cooldown>0: return -1
    if g.checkpoint==Run.Cavern.BOSS and g.cleared and g.pos.distance_to(g.cave.gate)<34:
        return FLOOR_EXIT
    return g.near_door()

func gather():
    var at=ready[0]
    if at<0 or at!=ready[1]: return false
    var a=actors[0]
    var b=actors[1]
    if a.finale or b.finale: return false
    if at==GROVE:
        a.groves.transfer(a)
        a.groves.arrive(b)
    elif at>=CRYSTAL:
        var index=at-CRYSTAL
        if not a.shift_ready(index) or not b.shift_ready(index): return false
        a.shift_at(index)
        b.top=a.top
        b.skills.reset()
        b.crossing_ready=false
        b.market.reset_room()
        b.pos=a.pos
        b.finish_shift()
        a.bank=a.pos
        b.bank=b.pos
    elif at==FLOOR_EXIT:
        a.use_door()
        b.depth=a.depth
        b.groves=a.groves
        b.rest()
        b.cooldown=0
        b.ability_cd=0
        b.enter_room(0)
    else:
        var leader=0 if not a.blocked(at) else 1
        # Either seat may have primed the regional arch.
        if b.crossing_ready and not b.blocked(at): leader=1
        if actors[leader].blocked(at):
            for actor in actors: actor.tell("Check the seal")
            ready=[-1,-1]
            return false
        # Only one interaction can spend the party key.
        actors[leader].use_door()
        if actors[leader].checkpoint!=at: return false
        actors[1-leader].enter_room(at)
        actors[1-leader].pos=actors[leader].pos
        actors[1-leader].safe_ground=actors[leader].pos
        actors[1-leader].bank=actors[leader].pos
    ready=[-1,-1]
    rescue=[0,0]
    transitions+=1
    return true

func revive(seat):
    var g=actors[seat]
    g.mode="play"
    g.hp=2
    g.invincible=1.4
    g.hurt=0
    g.stagger=0
    g.hit_pause=0
    g.recoil=Vector2.ZERO
    g.recovery_time=0
    g.tell("Back up")
    rescue[1-seat]=0

# A rescue stays in the fight. Only move a body when a teammate could
# not safely stand there for the full two-second hold.
static func rescue_point(g):
    var c=g.cave
    var room=g.checkpoint
    if g.top:
        for pool in c.pools[room]:
            if pool.rect.has_point(g.pos): return g.safe_ground
        return g.pos
    if stable_footing(g,g.pos): return g.pos
    var candidates=[g.bank]
    for shelf in c.ladders[room]+c.terraces[room]:
        var x=clampf(g.pos.x,shelf.position.x+6,shelf.end.x-6)
        candidates.append(Vector2(x,shelf.position.y))
    candidates.append(c.footing(room,g.pos.x))
    for x in range(12,int(c.rooms[room].end.x)-11,c.CELL):
        candidates.append(c.footing(room,x))
    var best=g.bank
    var distance=INF
    for point in candidates:
        var d=g.pos.distance_squared_to(point)
        if d<distance and stable_footing(g,point):
            best=point
            distance=d
    return best

static func stable_footing(g,p):
    var c=g.cave
    var room=g.checkpoint
    if not c.clear_body(room,p) or c.landing(room,p,p)!=p.y: return false
    if room in c.fragile and c.shelf_landing(room,p,p) in c.fragile[room]: return false
    if g.has_spikes() and p.x>=c.SPIKE_X-5 and p.x<=c.spike_end+5 and p.y>=c.SPIKE_TIP: return false
    if room in c.ridges:
        var route=c.ridges[room]
        var body=Rect2(p-c.BODY,Vector2(c.BODY.x*2,c.BODY.y))
        if route.teeth.has_area() and (body.intersects(route.teeth) or route.teeth.has_point(p-Vector2.DOWN)): return false
        for hazard in route.hazards:
            if body.intersects(hazard.rect): return false
    return true

func calling(i):
    var g=actors[i]
    return g.mode=="down" and g.notice==HELP and g.timeout>0

# The downed player still watches a live room. Keep presentation time and
# effects running without ticking their movement, combat or interactions.
func downed_tick(i,data):
    var g=actors[i]
    g.advance_visuals(DT)
    g.visual_effects(DT)
    g.timeout=maxf(0,g.timeout-DT)
    if KEY_ENTER in data.get("actions",[]) and not calling(i):
        g.tell(HELP,3.0)

func after_damage():
    for i in 2:
        var g=actors[i]
        if g.hp<=0 and g.mode=="lost":
            g.mode="down"
            g.pos=rescue_point(g)
            g.ground=true
            g.speed=Vector2.ZERO
            g.strike=-1
            g.guard=0
            g.dive=0
            g.dash=0
            g.hop=0
            g.buffer=0
            g.attack_buffer=0
            g.dash_buffer=0
            ready=[-1,-1]
            rescue=[0,0]
    if actors.all(func(g):return g.hp<=0):
        ended=true
        return
    for i in 2:
        if actors[i].mode=="down" and actors[i].defeated(): revive(i)

# The two seats supply held input and edge-triggered actions separately.
func step(inputs):
    if ended: return
    tick+=1
    after_damage()
    if ended: return
    for i in 2:
        if KEY_P in inputs[i].get("actions",[]):
            if paused:
                votes=[false,false]
                paused=false
                return
            votes[i]=not votes[i]
    if votes[0] and votes[1]: paused=true
    if paused: return
    var frames=[]
    var start_revision=revision
    for i in 2:
        var g=actors[i]
        var other=actors[1-i]
        var data=inputs[i]
        if g.mode=="down": downed_tick(i,data)
        var use=data.get("use",false)
        var aiding=other.mode=="down" and g.pos.distance_to(other.pos)<=RANGE
        var actions=data.get("actions",[])
        var healing=aiding and use and g.mode=="play" and g.hurt<=0
        rescue[i]=rescue[i]+1 if healing else 0
        if g.mode not in ["down","won"] and not g.finale:
            for action in actions:
                if action==KEY_P: continue
                if action==KEY_ENTER and g.mode=="play":
                    if not aiding:
                        if g.groves and g.groves.inside and destination(g)!=GROVE:
                            # Simultaneous Use on one seed should not reset it.
                            if revision==start_revision: g.groves.use(g)
                        elif g.market.near(g) or Run.Lanterns.near(g): g.use_door()
                        else: ready[i]=destination(g)
                elif action!=KEY_X or g.world.kin or g.room_clear(): g.action(action)
        if ready[i]!=destination(g) or aiding: ready[i]=-1
        var frame=Run.Frame.new(data.get("move",Vector2.ZERO),data.get("attack",false),data.get("jump",false),data.get("dash",false))
        frames.append(Run.Frame.new() if healing else frame)
    if gather(): return
    actors[0].world.tick(actors,frames,DT)
    after_damage()
    for i in 2:
        if actors[i].hurt>0: rescue[i]=0
        if rescue[i]>=REVIVE and actors[1-i].mode=="down": revive(1-i)
    if actors[0].mode=="won" and actors[1].mode=="won": ended=true
