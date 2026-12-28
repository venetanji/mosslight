extends RefCounted

# A room tick owns one encounter. The caller owns the actors, so this state
# never keeps a reference back to a Run. Actor order breaks pickup ties.
const Cavern=preload("res://game/cavern.gd")
class Frame:
    var direction
    var attacking
    var jumping
    var sprinting

    func _init(move=Vector2.ZERO,attack=false,jump=false,sprint=false):
        direction=move
        attacking=attack
        jumping=jump
        sprinting=sprint

var stall=preload("res://game/market.gd").Stall.new()
var cave
var other_cave
var summit_loot={}
var wing_loot={}
var visited=[]
var lights=0
var spike_reward=false
var active=[]
var bolts=[]
var rng=RandomNumberGenerator.new()
var awake=false
var trial=-1
var trial_time=0.0
var blocked_hit=false
var hazard_clock=0.0
var crumbling={}
var cleared=false
var kin=false
var team
var party=false
var symbiosis=false

# This is a room-local simulation seam. Party travel, target selection and
# reward sharing belong to the co-op rules. Solo uses the same phase order.
func tick(actors,frames,dt,participating=[]):
    assert(actors.size()==frames.size() and actors.size() in [1,2,3,4])
    var lead_index=participating.find(true) if participating else 0
    if lead_index<0: return
    # Expire slabs before resolving feet, once per room tick.
    if crumbling and actors[lead_index].hit_pause<=0:
        for shelf in crumbling.keys():
            crumbling[shelf]+=dt
            if crumbling[shelf]+.000001>=Cavern.CRUMBLE_TIME+Cavern.REFORM_TIME:
                crumbling.erase(shelf)
    var ready=[]
    var recovering=[]
    for i in actors.size():
        if participating and not participating[i]: continue
        var actor=actors[i]
        assert(actor.world==self and actor.checkpoint==actors[0].checkpoint)
        assert(i==0 or actor!=actors[0])
        # A partner can break cover while a player is using the smithy.
        if kin and actor.mode=="forge" and not actor.at_forge(): actor.mode="play"
        if actor.mode!="play": continue
        var frame=frames[i]
        var status=actor.advance_actor(frame.direction,frame.attacking,dt,frame.jumping,frame.sprinting)
        if status==actor.READY: ready.append(i)
        elif status==actor.RECOVERING: recovering.append(actor)
    if ready.is_empty():
        if recovering:
            recovering[0].effects(dt)
            for actor in recovering.slice(1): actor.visual_effects(dt)
        return
    var room=actors[0].checkpoint
    if awake and trial==Cavern.RUSH: trial_time+=dt
    if room in cave.rails or (awake and room in cave.traps): hazard_clock+=dt
    var live=[]
    for i in ready:
        var actor=actors[i]
        if actor.resolve_contact(dt): live.append(actor)
    if live.is_empty(): return
    # Commit a target when the tell starts. A second actor never adds a tick.
    var lead=live[0]
    if lead.groves and lead.groves.inside: lead.groves.flight(live)
    for f in active:
        var target=lead
        if kin and f.hp>0 and lead.Kinship.ordinary(f):
            if lead.groves and lead.groves.inside: continue
            target=lead.Kinship.target(f,live)
            if not target:
                lead.Kinship.settle(lead,f,dt)
                for a in live:
                    if a.mode=="play": a.body_contact(f)
                continue
            f.seat=target.seat
        elif party:
            if f.state=="idle" or not f.has("seat") or f.seat not in range(actors.size()) or actors[f.seat] not in live:
                for candidate in live:
                    if f.pos.distance_squared_to(candidate.pos)<f.pos.distance_squared_to(target.pos):
                        target=candidate
                f.seat=actors.find(target)
            else: target=actors[f.seat]
        if f.hp>0: target.monster(f,dt,live)
        if target.mode=="lost" and not party: return
        for actor in live:
            if actor==target or actor.mode!="play": continue
            if f.state=="strike" and (f.has("rival") or f.has("heart") or (f.elite and f.pattern in lead.Combat.BLASTS)):
                actor.rival_contact(f,actors.find(actor))
            actor.body_contact(f)
    for actor in live:
        if actor.mode=="play": actor.collect(dt)
    lead.effects(dt,live if party else [])
    for i in range(1,live.size()): live[i].visual_effects(dt)
    for actor in recovering: actor.visual_effects(dt)
