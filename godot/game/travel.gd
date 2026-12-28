extends RefCounted

# Movement on the excavated floor. The player can climb through one-way shelves
# above it, but hunters must get back to the combat lane after each crossing.
const Regions=preload("res://game/regions.gd")
const SINK=.16
const RUMBLE=SINK+.34
const RISE=RUMBLE+.72
const SURFACE=RISE+.15
const CROUCH=.12
const HALF_WIDTH=9.99

static func flies(f):
    if f.boss: return false
    return f.native in Regions.FLYING if f.native>=0 else f.sprite in [1,4]

static func digs(f):
    if f.boss: return false
    return f.native in Regions.BURROWING if f.native>=0 else f.sprite in [3,6]

# Start a crossing while there is still room to take off. Commit to one
# landing, so reversing direction mid-jump lets the slime dodge underneath.
static func pursue(g,f,lip):
    if f.travel_cd>0 or f.flash>0 or f.recoil.length_squared()>16: return false
    var dx=g.pos.x-f.pos.x
    var side=signf(dx)
    if digs(f):
        # Let the player see the creature before it dives. Offset the pack
        # so a second burrower doesn't always surface on the same beat.
        if f.turn==0 and f.clock<.32+f.slot*.12: return false
        if lip==INF and (absf(dx)<106 or f.combo): return false
        if g.cave.ground_y(f.room,g.pos.x)-g.pos.y>72: return false
        var x=clampf(g.pos.x+g.speed.x*.18,22,g.cave.rooms[f.room].end.x-22)
        f.destination=g.cave.footing(f.room,x)
        f.departure=f.pos
        f.state="burrow"
        f.clock=0.0
        g.burst(f.pos,"b88359",5)
        return true
    if lip==INF or absf(lip-f.pos.x)>33: return false
    var landing=g.cave.footing(f.room,lip+side*24)
    var lift=26+maxf(0,f.pos.y-landing.y)
    f.state="jump"
    f.destination=landing
    f.clock=0.0
    f.vy=-sqrt(2*g.GRAVITY*lift)
    f.duration=(-f.vy+sqrt(2*g.GRAVITY*(lift+landing.y-f.pos.y)))/g.GRAVITY
    return true

static func support(c,room,x):
    return minf(c.ground_y(room,x-HALF_WIDTH),c.ground_y(room,x+HALF_WIDTH))

static func jump(g,f,dt):
    if f.clock<CROUCH: return
    if f.clock-dt<CROUCH:
        g.burst(f.pos,"8ebc8b",4)
        g.creature.emit(f,"move")
    # Use the same gravity and separate horizontal/vertical collision as
    # the slime. At a tall step take off vertically until the feet clear it.
    var left=maxf(dt,f.duration-(f.clock-CROUCH)+dt)
    var vx=clampf((f.destination.x-f.pos.x)/left,-150,150)+f.recoil.x
    var x=clampf(f.pos.x+vx*dt,22,g.cave.rooms[f.room].end.x-22)
    if f.pos.y<=support(g.cave,f.room,x): f.pos.x=x
    var floor_y=support(g.cave,f.room,f.pos.x)
    f.pos.y+=(f.vy+g.GRAVITY*dt*.5+f.recoil.y)*dt
    f.vy+=g.GRAVITY*dt
    if f.vy>=0 and f.pos.y>=floor_y:
        f.pos.y=floor_y
        # A descending jump can touch the launch bank with the trailing
        # foot. Keep moving until that foot clears, then fall to the target.
        if floor_y<f.destination.y and f.clock<CROUCH+f.duration+.25:
            f.vy=0.0
            return
        # Recoil can move the center past an edge. Settle both feet on
        # the supporting bank before handing control back to ground AI.
        if g.cave.ground_y(f.room,f.pos.x)!=floor_y:
            f.pos.x+=-HALF_WIDTH if g.cave.ground_y(f.room,f.pos.x-HALF_WIDTH)==floor_y else HALF_WIDTH
        f.pos=g.cave.footing(f.room,f.pos.x)
        f.state="idle"
        f.clock=0.0
        f.cool=maxf(f.cool,.16)
        f.travel_cd=maxf(f.travel_cd,.18)
        g.burst(f.pos,"b9a57b",5)

# Dig toward a fixed spot. The warning completes even after the player
# leaves, and the monster can be punished immediately on breaking ground.
static func burrow(g,f,dt):
    var t=f.clock
    var x=lerpf(f.departure.x,f.destination.x,smoothstep(SINK,RUMBLE,t))
    f.pos=Vector2(x,g.cave.ground_y(f.room,x))
    if t>=RUMBLE and t-dt<RUMBLE:
        g.creature.emit(f,"rumble")
    if t>=RISE and t-dt<RISE:
        g.creature.emit(f,"surface")
        g.burst(f.destination,"eeb374",11)
    if t>=SURFACE:
        f.state="jump"
        f.clock=CROUCH
        f.vy=-146.0
        f.duration=-2*f.vy/g.GRAVITY
        f.travel_cd=2.4
        f.cool=maxf(f.cool,.55)

# Fly in world space. Climb before an uphill face, coast over drops and
# descend to striking height near the slime. Neither a rush nor recoil can
# phase through the roof or put a winged actor inside the next bank.
static func fly(g,f,velocity,edge,dt,flight_x):
    var c=g.cave
    var floor_y=support(c,f.room,f.pos.x)
    if f.state=="idle":
        var dx=g.pos.x-f.pos.x
        var cruise=smoothstep(35,139,absf(dx))
        var altitude=12+cruise*32+sin(f.phase*.55+f.slot)*4
        # Look ahead to the same wing-safe footing used for pursuit.
        var ahead=move_toward(f.pos.x,flight_x,42)
        var ceiling=maxf(floor_y-86,c.rooms[f.room].position.y+34)
        var clearance=minf(floor_y,support(c,f.room,ahead))-9
        var goal=clampf(g.pos.y-altitude,ceiling,clearance)
        # Let an upward hit lift the flyer clear of the blade before it
        # steers toward the slime again. Keep checking the roof throughout.
        if f.flash<=0 or velocity.y>=0:
            velocity.y+=clampf((goal-f.pos.y)*8,-154,122)
    var y=minf(f.pos.y+velocity.y*dt,floor_y-1)
    var x=clampf(f.pos.x+velocity.x*dt,22,edge)
    if clear_air(c,f.room,Vector2(f.pos.x,y)): f.pos.y=y
    if clear_air(c,f.room,Vector2(x,f.pos.y)): f.pos.x=x

static func clear_air(c,room,p):
    if p.y>support(c,room,p.x): return false
    for side in [-HALF_WIDTH,HALF_WIDTH]:
        if c.rock(room,p+Vector2(side,-29)) or c.rock(room,p+Vector2(side,-13)): return false
    return true
