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
    g.bag=[0,2,19,3]
    g.action(KEY_1)
    assert(g.bag==[0,2,19,3])
    g.hp-=4
    g.action(KEY_1)
    assert(g.hp==g.max_hp-1 and g.bag==[0,2,16,3])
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
    for button in [JOY_BUTTON_BACK,JOY_BUTTON_TOUCHPAD]:
        assert(press(pad,button,"play")==KEY_X and pad.choice==1)
        assert(press(pad,button,"forge")==KEY_X)
    for mode in ["play","shop","forge"]:
        assert(press(pad,JOY_BUTTON_RIGHT_STICK,mode)==KEY_V)
    for menu in ["shop","forge"]:
        for button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
            assert(press(pad,button,menu)==KEY_E)
    pad.preference="xbox"
    assert(pad.glyph("cast")=="LT" and pad.glyph("swap")=="RS")
    pad.preference="ps"
    assert(pad.glyph("cast")=="L2" and pad.glyph("swap")=="R3")

func check_pairs(top):
    var g=Run.new([preload("res://pack.gd").load_pack("res://game/slime")],4826,top)
    var front=g.active[0]
    var back=front.duplicate(true)
    g.active=[front,back]
    front.pos=g.pos+Vector2.RIGHT*25
    back.pos=g.pos-Vector2.RIGHT*25
    for part in range(1,4):
        g.action(KEY_X)
        g.action(KEY_E)
        g.bag[part]=1
        g.action(KEY_1+part-1)
        assert(g.mode=="forge" and g.bag[part]==1)
        g.bag[part]=2
        g.action(KEY_1+part-1)
        assert(g.mode=="play" and g.weapon==3+part and g.bag[part]==0)
        assert(g.attack_type()==part)
        for f in g.active:
            f.max_hp=40
            f.hp=40
        g.aim=Vector2.RIGHT
        g.strike=2.2
        g.struck=[]
        g.swing(0)
        assert(front.hp<40 and (back.hp<40)==(g.weapon==Run.TWINS))
        if g.weapon==Run.TWINS: assert(front.recoil.x>0 and back.recoil.x<0)
        if g.weapon==Run.MAUL: assert(front.recoil.x>280/front.scale)
        if g.weapon==Run.FAN:
            assert(g.bolts.size()==3 and g.bolts[1].vel.y<0 and g.bolts[2].vel.y>0)
            var hp=front.hp
            for tick in 60: g.effects(1.0/60)
            assert(front.hp==hp and g.bolts.is_empty())

func check_upgrades(top):
    var g=Run.new([preload("res://pack.gd").load_pack("res://game/slime")],4826,top)
    g.enter_room(g.cave.path[2])
    for f in g.active: f.hp=0
    g.pos=g.market.position(g)
    g.action(KEY_ENTER)
    g.action(KEY_E)
    var m=g.market
    assert(m.upgrading)
    for slot in 4:
        for rank in 2:
            var cost=7+10*rank-(2 if slot==m.sale(g) else 0)
            g.bag=[0,cost-1,0,0]
            assert(not m.trade(g,slot+1))
            g.bag[2]+=1
            g.action(KEY_1+slot)
            assert(m.upgrades[slot]==rank+1 and g.bag==[0,0,0,0])
        g.bag[1]=100
        assert(not m.trade(g,slot+1) and g.bag[1]==100)
    g.action(KEY_X)
    var sale=m.sale(g)
    g.depth+=1
    g.load_floor()
    assert(m.sale(g)!=sale and m.upgrades==[2,2,2,2])
    var f=g.active[0]
    f.kind=2
    f.max_hp=40
    f.hp=40
    f.pos=g.pos+Vector2.RIGHT*149
    m.charges=[1,1]
    g.action(KEY_F)
    assert(f.hp==34)
    m.step(g,1)
    f.pos=g.pos+Vector2.RIGHT*50
    g.action(KEY_F)
    m.step(g,1)
    assert(f.hp==22)
    g.gear.append(Run.FAN)
    g.weapon=Run.FAN
    g.start_recovery()
    assert(is_equal_approx(g.cooldown,Run.WEAPONS[Run.FAN].cooldown*.84))
    g.strike=2.2
    g.swing(0)
    assert(is_equal_approx(g.bolts[0].vel.length(),218*1.4))
    var book=preload("res://game/checkpoints.gd").new()
    var snap=book.snapshot(g,[g.top,g.checkpoint,-1])
    book.slot={current=snap,depth=g.depth,seed=g.world_seed,expanded=true}
    assert(book.valid_snapshot(snap))
    var restored=book.restore([])
    assert(restored.weapon==Run.FAN and restored.market.upgrades==m.upgrades)
    snap.upgrades[0]=3
    assert(not book.valid_snapshot(snap))
    snap.erase("upgrades")
    assert(book.valid_snapshot(snap) and book.restore([]).market.upgrades==[0,0,0,0])

func check_prices():
    var g=Run.new([],4826,false)
    var m=g.market
    for d in 5:
        g.depth=d+1
        m.upgrading=false
        m.charges=[0,0]
        m.keys=0
        var basket=0
        for slot in 4: basket+=m.price(g,slot)
        assert(basket==16+7*d)
        var spell=m.price(g,2)
        var key=m.price(g,1)
        m.keys=1
        m.charges=[2,1]
        assert(m.price(g,1)==key+2+d)
        assert(m.price(g,2)==spell+2+d and m.price(g,3)==spell)
        m.charges[0]-=1
        assert(m.price(g,2)==spell)
        m.upgrading=true
        var sale=m.sale(g)
        m.upgrades[sale]=0
        assert(m.price(g,sale)==5+3*d)
        m.upgrades[sale]=1
        assert(m.price(g,sale)==15+5*d)
    print("PASS five floors of prices, reserve costs, spending and rotating discounts")

func run():
    check_prices()
    check_pad()
    for top in [false,true]:
        check_sites(top)
        check_trades(top)
        check_spells(top)
        check_kiln(top)
        check_pairs(top)
        check_upgrades(top)
    print("PASS paired weapons, two-rank upgrades, seeded shop discounts and save compatibility")
    print("PASS market placement, trades, vault key, controller, spell charges, resistance, room boundaries and Kiln")
    quit()
