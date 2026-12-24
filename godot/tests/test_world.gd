extends SceneTree

const Run=preload("res://game/run.gd")
const Pack=preload("res://pack.gd")
const DT=1.0/60
var cast=[]

func trace(top):
    var g=Run.new(cast,4826,top)
    var samples=[]
    for tick in range(240):
        if tick in [12,109]: g.action(KEY_SPACE)
        if tick==45: g.action(KEY_SHIFT)
        if tick==132: g.action(KEY_L)
        if tick==160: g.action(KEY_J)
        var dir=Vector2.RIGHT if tick<74 else Vector2.LEFT if tick<134 else Vector2.ZERO
        g.step(dir,tick>=52,DT,tick<32,tick in range(45,53))
        var f=g.active.front()
        samples.append([g.pos,g.speed,g.ground,g.hp,g.xp,g.bag.duplicate(),g.strike,g.dash,
            g.cooldown,g.invincible,g.guard,g.elapsed,f.hp,f.pos,f.clock,f.pattern,f.state,g.bolts.size()])
    return var_to_bytes(samples).hex_encode().sha256_text()

func shared_room(top):
    var a=Run.new(cast,4826,top)
    var b=a.room_partner()
    var f=a.active[0]
    assert(is_same(a.cave,b.cave) and is_same(f,b.active[0]))
    b.market.keys=1
    b.market.upgrades[0]=1
    assert(a.market.keys==1 and a.market.upgrades[0]==0)
    var before=a.rng.state
    a.burst(a.pos,"ffffff",40)
    assert(a.rng.state==before)
    a.trial=a.Cavern.RUSH
    a.cave.traps[0]={x=380,phase=0.0,speed=1.0}
    f.pos=a.pos+Vector2.RIGHT*100
    f.state="windup"
    f.wind=1.0
    var shot={owner=f,pos=a.pos+Vector2.RIGHT*44,vel=Vector2.RIGHT*60,ttl=1.0,kind=1,power=1}
    a.bolts.append(shot)
    var frames=[Run.Frame.new(Vector2.RIGHT),Run.Frame.new(Vector2.LEFT)]
    for tick in range(8): a.world.tick([a,b],frames,DT)
    assert(b.pos.x<a.pos.x and f.clock==a.trial_time and is_equal_approx(f.clock,8*DT))
    assert(is_equal_approx(a.hazard_clock,8*DT) and is_equal_approx(shot.ttl,1-8*DT))
    a.hp=2
    b.hp=2
    b.pos=a.pos
    a.cave.food[0]=a.pos
    a.world.tick([a,b],[Run.Frame.new(),Run.Frame.new()],DT)
    assert(a.hp==4 and b.hp==2 and b.cave.food[0]==null)
    f.hp=1
    f.pos=a.pos+Vector2.RIGHT*25
    a.face=Vector2.RIGHT
    b.face=Vector2.RIGHT
    a.trial=-1
    for tick in range(28):
        a.world.tick([a,b],[Run.Frame.new(Vector2.ZERO,true),Run.Frame.new(Vector2.ZERO,true)],DT)
    assert(f.hp==0 and a.room_clear() and b.room_clear())
    assert(a.xp+b.xp==1 and a.bag[f.kind]+b.bag[f.kind]==1)
    assert(a.drops.size()+b.drops.size()==1)
    assert(a.bolts.is_empty())

func _initialize():
    for kind in Run.KINDS: cast.append(Pack.load_pack("res://game/"+kind))
    # Recorded against merged main 16d11a9 with Godot 4.8, before extraction.
    var expected=["d8535c9a10c2927d36c254c5dd10643cbc45d346824b81572f2578e2f99f73d8",
        "a080624ba3fa40191a3bfc7bf2b29ae0e2ad3ba8d43c9c6bf3295096d1937db0"]
    for top in [false,true]:
        assert(trace(top)==expected[int(top)])
        shared_room(top)
    print("PASS solo replays and two actors sharing one encounter in both views")
    quit()
