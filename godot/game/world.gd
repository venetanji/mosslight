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
var spike_reward=false
var active=[]
var bolts=[]
var rng=RandomNumberGenerator.new()
var awake=false
var trial=-1
var trial_time=0.0
var blocked_hit=false
var hazard_clock=0.0
var cleared=false

# This is a room-local simulation seam. Party travel, target selection and
# reward sharing belong to the co-op rules. Solo uses the same phase order.
func tick(actors,frames,dt):
    assert(actors.size()==frames.size() and actors.size() in [1,2])
    var ready=[]
    var recovering=[]
    for i in actors.size():
        var actor=actors[i]
        assert(actor.world==self and actor.checkpoint==actors[0].checkpoint)
        assert(i==0 or actor!=actors[0])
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
    if awake and room in cave.traps: hazard_clock+=dt
    var live=[]
    for i in ready:
        var actor=actors[i]
        if actor.resolve_contact(dt): live.append(actor)
    if live.is_empty(): return
    # Until party targeting exists, the first available actor draws aggro.
    var lead=live[0]
    for f in active:
        if f.hp>0: lead.monster(f,dt)
        if lead.mode=="lost": return
        for i in range(1,live.size()): live[i].body_contact(f)
    for actor in live:
        if actor.mode=="play": actor.collect(dt)
    lead.effects(dt)
    for i in range(1,live.size()): live[i].visual_effects(dt)
    for actor in recovering: actor.visual_effects(dt)
