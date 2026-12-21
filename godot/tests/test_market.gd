extends SceneTree

const Run=preload("res://game/run.gd")
const Combat=preload("res://game/combat.gd")

func _initialize(): call_deferred("run")

func check_sites(top):
    for seed_number in range(4826,4846):
        var g=Run.new([],seed_number,top)
        g.depth=1+seed_number%Run.LAST_FLOOR
        g.load_floor()
        var room=g.cave.path[2]
        g.enter_room(room)
        var p=g.market.position(g)
        assert(p!=null)
        g.pos=p
        assert(not g.market.near(g))
        for f in g.active: f.hp=0
        assert(g.market.near(g) and g.shrine_index()==-1 and g.near_door()==-1)
        if top:
            assert(g.cave.walkable(room,p))
            for pool in g.cave.pools[room]: assert(not pool.rect.grow(30).has_point(p))
        else:
            assert(g.cave.clear_body(room,p) and p.y==g.cave.ground_y(room,p.x))
        if room in g.cave.traps:
            assert(absf(p.x-g.cave.thorn(room,0).x)>=64)

func check_trades(top):
    var g=Run.new([],4826,top)
    g.enter_room(g.cave.path[2])
    for f in g.active: f.hp=0
    g.pos=g.market.position(g)
    g.action(KEY_ENTER)
    assert(g.mode=="shop")
    g.bag=[0,2,12,3]
    g.action(KEY_1)
    assert(g.bag==[0,2,12,3])
    g.hp-=4
    g.action(KEY_1)
    assert(g.hp==g.max_hp-1 and g.bag==[0,2,10,3])
    g.action(KEY_2)
    g.action(KEY_3)
    g.action(KEY_3)
    g.action(KEY_4)
    assert(g.market.keys==1 and g.market.charges==[4,2] and g.market.selected==1)
    g.action(KEY_F)
    assert(g.market.selected==0 and g.market.charges==[4,2])
    g.action(KEY_F)
    assert(g.bag==[0,0,1,1])
    g.action(KEY_4)
    assert(g.market.charges==[4,2] and g.bag==[0,0,1,1])
    g.action(KEY_X)
    assert(g.mode=="play")
    g.action(KEY_X)
    assert(g.mode=="forge")
    g.action(KEY_F)
    assert(g.market.selected==0 and g.market.charges==[4,2])
    g.action(KEY_X)
    g.action(KEY_F)
    assert(g.market.charges==[4,2]) # No target.
    var vault=g.cave.vault
    g.enter_room(g.cave.links[vault][0])
    for f in g.active: f.hp=0
    g.pos=g.cave.doors[g.checkpoint][vault]
    g.door_cooldown=0
    g.action(KEY_ENTER)
    assert(g.checkpoint==vault and g.market.keys==0)
    g.depth+=1
    g.load_floor()
    assert(g.market.charges==[4,2])

func check_spells(top):
    var g=Run.new([],4826,top)
    g.market.charges=[1,3]
    g.enter_room(g.cave.path[1])
    var victim=g.active.front()
    g.weapon=Combat.RESISTS[victim.kind]
    for i in g.active.size():
        var f=g.active[i]
        f.hp=40
        f.max_hp=40
        f.pos=g.pos+Vector2(20+i*5 if i<2 else 180,0)
    g.action(KEY_F)
    assert(g.awake and g.market.charges==[0,3] and g.market.selected==1)
    for i in g.active.size():
        var f=g.active[i]
        var power=4+int(top and f.kind==1)
        var dealt=Combat.damage(power,g.weapon,f.kind) if i<2 else 0
        assert(f.hp==40-dealt)
    g.action(KEY_F)
    assert(g.market.charges==[0,3]) # Cannot overlap casts.
    g.market.step(g,1)
    var before=victim.hp
    g.action(KEY_F)
    g.weapon=0
    for tick in 60: g.market.step(g,1.0/60)
    assert(g.market.charges==[0,2] and victim.hp==before-4)
    victim.hp=1
    var xp=g.xp
    g.action(KEY_F)
    assert(victim.hp==0 and g.xp==xp+1)
    g.enter_room(g.Cavern.BOSS)
    var boss=g.active.front()
    g.pos=boss.pos-Vector2(20,0)
    boss.stun=1
    g.market.step(g,1)
    assert(boss.hp==boss.max_hp) # Cuts never follow through a doorway.
    boss.stun=0
    g.action(KEY_F)
    g.market.step(g,1)
    assert(boss.hp==boss.max_hp and not g.market.has_stock())

func check_kiln(top):
    var g=Run.new([],4826,top)
    g.depth=Run.LAST_FLOOR
    g.load_floor()
    g.enter_room(g.Cavern.BOSS)
    var boss=g.active.front()
    g.pos=boss.pos-Vector2(24,0)
    g.market.charges=[0,1]
    g.market.selected=1
    g.start_tell(boss)
    assert(boss.pattern=="Kiln")
    g.action(KEY_F)
    assert(boss.hp==boss.max_hp and boss.stun==0)
    for tick in 30: g.step(Vector2.ZERO,false,1.0/60)
    assert(boss.stun>0 and boss.hp==boss.max_hp-4)

func press(pad,button,mode):
    var event=InputEventJoypadButton.new()
    event.device=pad.device
    event.button_index=button
    event.pressed=true
    var key=pad.handle(event,mode)
    event.pressed=false
    pad.handle(event,mode)
    return key

func check_pad():
    var pad=preload("res://game/pad.gd").new()
    pad.device=0
    press(pad,JOY_BUTTON_DPAD_UP,"shop")
    assert(pad.choice==4 and press(pad,JOY_BUTTON_A,"shop")==KEY_4)
    press(pad,JOY_BUTTON_DPAD_DOWN,"shop")
    assert(pad.choice==1 and press(pad,JOY_BUTTON_A,"shop")==KEY_1)
    assert(press(pad,JOY_BUTTON_B,"shop")==KEY_X)
    assert(press(pad,JOY_BUTTON_BACK,"play")==KEY_F)
    assert(press(pad,JOY_BUTTON_TOUCHPAD,"forge")==KEY_F)
    pad.preference="xbox"
    assert(pad.glyph("cast")=="view")
    pad.preference="ps"
    assert(pad.glyph("cast")=="create")

func run():
    check_pad()
    for top in [false,true]:
        check_sites(top)
        check_trades(top)
        check_spells(top)
        check_kiln(top)
    print("PASS market placement, trades, vault key, controller, spell charges, resistance, room boundaries and Kiln")
    quit()
