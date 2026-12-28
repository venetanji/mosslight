extends RefCounted

# Each row of cells continues into the next. Only loops wrap around, and
# one-shots follow the actual attack window, including faster elite tells.
const CELL=112
const COLUMNS=24
const IDLE=0
const RUN=120
const WINDUP=240
const STRIKE=324
const STAGGER=378
const DEATH=408
const END=480
const RUN_HZ=144.0
const HIT_LENGTH=(DEATH-STAGGER)/RUN_HZ
const FALL_TIME=.32
const RISE_TIME=.38
# All five guardian takes share a grounded stretch before the final rest.
const FALL_START=DEATH+14
const KNEEL=DEATH+40
const PRONE=DEATH+50
const Regions=preload("res://game/regions.gd")
const Travel=preload("res://game/travel.gd")
# Match the upper midtones across opaque pixels in each 480-pose sheet.
# Leave room for naturally pale fur and luminous wing tips.
const LIGHT={
    0:1.15,1:1.10,2:1.28,3:.85,4:1.52,5:1.10,6:.89,7:1.10,8:1.13,9:1.75,
    10:1.08,12:.91,13:1.28,15:1.06,19:1.18,
    20:.94,21:1.74,22:1.89,23:1.27,24:1.84}

var style_c=true
var resident=-1
var sheet: Texture2D

func enter(foes):
    var id=-1
    for f in foes:
        if f.hp>0 and f.native>=0:
            id=f.native
            break
    use(id)

func use(id):
    if resident==id: return
    # Each room draws a single regional species. Never retain a run's worth
    # of uncompressed animation textures on the GPU.
    sheet=null
    resident=id
    if id>=0:
        var library="pixel_c" if style_c else "motion"
        sheet=load("res://game/%s/%d.png"%[library,id])

func select_art(next):
    if style_c==next: return
    style_c=next
    var current=resident
    use(-1)
    use(current)

func cell_size():
    if not style_c or resident<0: return CELL
    return 100 if resident>=Regions.SPECIES.size() else 56

func cell(frame):
    var side=cell_size()
    return Rect2((frame%COLUMNS)*side,floori(float(frame)/COLUMNS)*side,side,side)

static func once(first,after,progress):
    return clampf(first+progress*(after-first),first,after-1)

static func death(t,first=DEATH):
    return once(first,END,t/.86)

# Called once per completed simulation tick. Keep presentation data out of
# hit detection and never advance animation while a contact frame is held.
static func track(f,elapsed,dt,top):
    if f.hp<=0 or dt<=0: return
    var delta=f.pos-f.get("render_from",f.pos)
    if not top and not Travel.flies(f): delta.y=0
    if f.flash>f.get("last_flash",0.0):
        f.reaction=elapsed
    f.last_flash=f.flash
    var moving=f.state in ["idle","jump"] and delta.length_squared()>.0025 and elapsed-f.get("reaction",-1.0)>=HIT_LENGTH
    if moving and not f.get("walking",false): f.stride_start=elapsed-dt
    f.walking=moving
    # Up or down in the overhead view should not flip a whole silhouette.
    var horizontal=delta.x/dt if moving and absf(delta.x)>.04 else f.aim.x
    if absf(horizontal)>.06: f.facing=signf(horizontal)

static func face(f):
    if f.state in ["windup","strike"] and absf(f.aim.x)>.06: return signf(f.aim.x)
    return f.get("facing",-1.0 if f.aim.x<0 else 1.0)

# Crowned enemies stay upright during their shorter attack recovery.
static func stagger(age,left):
    const recoil=.10
    const recovery=.15
    var span=age+left-recoil-recovery
    if span<.15:
        # A last-second hit may finish animating after the shield returns.
        return once(STAGGER,DEATH,age/maxf(HIT_LENGTH,age+left))
    if age<recoil: return once(STAGGER,STAGGER+8,age/recoil)
    if left<recovery: return once(STAGGER+18,DEATH,1-left/recovery)
    var passes=1+2*floori((span+.001)/.8)
    var sway=pingpong((age-recoil)*passes/span,1.0)
    return STAGGER+8+sway*10

static func knockdown(age,left,hit=INF):
    # The shield timer owns the fall and rise. A hit only jars the body
    # against the ground, even when several Flurry cuts land in succession.
    if age<FALL_TIME:
        return lerpf(FALL_START,PRONE,age/FALL_TIME)
    var breath=.5+.5*cos((age-FALL_TIME)*TAU/.84)
    var jolt=1-smoothstep(.02,.18,hit)
    var low=lerpf(KNEEL,PRONE,maxf(breath,jolt))
    return lerpf(FALL_START,low,clampf(left/RISE_TIME,0,1))

static func idle_frame(t,slot=0):
    return IDLE+(floori(t*RUN_HZ+.00001)+slot*37)%(RUN-IDLE)

static func sample(f,t,elapsed):
    var lag=maxf(0,elapsed-t)
    var clock=maxf(0,f.clock-lag)
    if f.state=="windup": return once(WINDUP,STRIKE,clock/maxf(.001,f.wind))
    if f.state=="strike": return once(STRIKE,STAGGER,clock/.38)
    var hit=maxf(0,t-f.get("reaction",-INF))
    if f.state=="open":
        if f.get("boss",false): return knockdown(clock,f.stun+lag,hit)
        return stagger(minf(clock,hit),f.stun+lag)
    if hit<HIT_LENGTH: return once(STAGGER,DEATH,hit/HIT_LENGTH)
    if f.state=="jump":
        if clock<Travel.CROUCH: return once(WINDUP,STRIKE,clock/Travel.CROUCH*.68)
        return once(RUN,WINDUP,(clock-Travel.CROUCH)/f.duration)
    if f.get("walking",false):
        var timer=maxf(0,t-f.stride_start)
        return RUN+floori(timer*RUN_HZ)%(WINDUP-RUN)
    return idle_frame(t,f.slot)

func draw(view,id,frame,p,direction,ratio,tint,sink=0.0):
    use(id)
    var src=cell(floori(frame))
    # Fractional one-shots use adjacent samples in the same clip. Red 5
    # masks enemies, 4 masks players, and 6 carries unmasked brightness.
    var fraction=frame-floorf(frame)
    if fraction>0 and view.material:
        if tint.r in [4.0,5.0,6.0]: tint.r+=minf(.99,fraction)
        elif tint.r==tint.g and tint.g==tint.b: tint=Color(6+minf(.99,fraction),0,tint.r,tint.a)
    if style_c:
        # Snap the art to world pixels while leaving simulation coordinates intact.
        var side=src.size.x
        var pivot=roundf(side*88.0/CELL)
        var stretch=ratio if ratio is Vector2 else Vector2.ONE
        if ratio is Vector2: ratio=1.0
        var size=roundf(56*ratio)
        var foot=roundf(44*ratio)
        var height=side
        if sink>0: height=ceili(pivot*(1-sink))
        var top=foot if sink<=0 else roundf(height*size/side)
        var target=Rect2(-roundf(size/2),-top,size,size if sink<=0 else top)
        src.size.y=height
        view.draw_set_transform(p.round(),0,Vector2(-1 if direction<0 else 1,1)*stretch)
        view.draw_texture_rect_region(sheet,target,src,tint)
        view.draw_set_transform(Vector2.ZERO)
        return
    view.draw_set_transform(p,0,Vector2(-1 if direction<0 else 1,1)*ratio)
    var dest=Rect2(-28,-44,56,56)
    if sink>0:
        src.size.y=ceilf(88*(1-sink))
        dest.position.y=-src.size.y*.5
        dest.size.y=src.size.y*.5
    view.draw_texture_rect_region(sheet,dest,src,tint)
    view.draw_set_transform(Vector2.ZERO)
