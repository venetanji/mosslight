extends "res://tests/test_mosslight.gd"

const A=preload("res://game/abilities.gd")
var cues=[]
var distant_hits=0

func step(dir=Vector2.ZERO,attack=false,sprint=false):
    var boss=g.active.front()
    if boss.stun>.45 and g.market.has_stock() and g.market._remaining<=0:
        press(KEY_F)
    var before=boss.hp
    var far=g.pos.distance_to(boss.pos)>g.WEAPONS[g.weapon].reach+9*boss.scale
    await super.step(dir,attack,sprint)
    if far and boss.hp<before: distant_hits+=1

func check_catalog(top):
    var hero=scene.Run.new(scene.cast,4832,top)
    var names=["Gel whip","Wingblade","Briar pike","Star wand","Gale twins","Sun maul","Thorn fan"]
    var parts=[[],[1,2],[2,3],[1,3],[1,1],[2,2],[3,3]]
    var book=preload("res://game/checkpoints.gd").new()
    hero.gear=range(7)
    assert(A.WEAPONS.size()==7 and A.SPELLS.size()==2)
    assert(hero.market.NAMES.slice(2)==["Nova","Flurry"])
    for id in range(7):
        var w=A.WEAPONS[id]
        assert(w.name==names[id] and w.parts==parts[id])
        assert(hero.attack_type(id)==[0,1,2,3,1,2,3][id])
        assert(hero.weapon_power(id)==[2,2,4,2,2,4,2][id])
        assert(w.reach==[38,48,68,34,34,47,34][id])
        assert(w.cooldown==[.78,.58,1.14,1.02,.55,1.03,1.18][id])
        assert(A.recovery(id,hero.market.MAX_RANK)>.46)
        hero.weapon=id
        hero.market.selected=id%2
        hero.market.charges=[3,2]
        var saved=book.snapshot(hero,[top,0,-1])
        saved.erase("upgrades")
        book.slot={current=saved,depth=1,seed=4832,expanded=true}
        assert(book.valid_snapshot(saved))
        var restored=book.restore(scene.cast)
        assert(restored.weapon==id and restored.gear==hero.gear)
        assert(restored.market.charges==[3,2] and restored.market.selected==id%2)
    for spell in A.SPELLS:
        assert(spell.stock==2 and spell.price==3 and spell.cost==1 and spell.recovery==.62)
    var flurry=A.SPELLS[A.FLURRY]
    var cuts=flurry.cuts+hero.market.MAX_RANK
    assert(cuts==flurry.angles.size() and (cuts-1)*flurry.interval<flurry.recovery)
    assert(A.SPELLS[A.NOVA].snare.duration<A.SPELLS[A.NOVA].recovery)
    for kit in A.BUILDS.values():
        assert(hero.market.UPGRADES.has(kit.upgrade))
        assert(A.WEAPONS[kit.weapon].parts.size()==2)

func check_effects(top):
    var hero=scene.Run.new(scene.cast,4832,top)
    A.equip(hero,"warden")
    var f=hero.active[0]
    hero.active=[f]
    f.hp=40
    f.max_hp=40
    f.kind=2
    f.sprite=2
    f.cool=3.0
    f.pos=hero.pos+Vector2.RIGHT*150
    var m=hero.market
    assert(not m.cast(hero) and m.charges==[2,0])
    f.pos=hero.pos+Vector2.RIGHT*65
    assert(m.cast(hero) and m.charges==[1,0] and f.hp==34)
    assert(f.snare==.55 and f.recoil.x>0)
    var point=f.pos
    f.recoil=Vector2.ZERO
    hero.action(KEY_P)
    hero.step(Vector2.ZERO,false,1.0)
    assert(f.snare==.55 and not m.cast(hero))
    hero.action(KEY_P)
    for i in 32: hero.monster(f,1.0/60)
    assert(f.pos==point and f.snare>0)
    for i in 4: hero.monster(f,1.0/60)
    assert(not f.has("snare") and f.pos.x<point.x)
    m.step(hero,.61)
    assert(not m.cast(hero) and m.charges==[1,0])
    m.step(hero,.02)
    assert(m.cast(hero) and m.charges==[0,0])
    hero.enter_room(0)
    assert(not f.has("snare") and not m.cast(hero))
    var recipe=A.SPELLS[A.NOVA].snare
    for flags in [[true,false],[false,true]]:
        f.boss=flags[0]
        f.elite=flags[1]
        A.snare(f,recipe,A.MAUL,2)
        assert(not f.has("snare"))
    f.elite=false
    A.snare(f,recipe,A.MAUL,0)
    A.snare(f,recipe,A.WAND,1)
    assert(not f.has("snare"))

func check_ledger(top):
    var hero=scene.Run.new(scene.cast,4832,top)
    var f=hero.active[0]
    f.hp=40
    f.max_hp=40
    f.pos=hero.pos+Vector2.RIGHT*22
    hero.active=[f]
    hero.gear=[0,A.FAN]
    hero.weapon=A.FAN
    hero.start_recovery()
    hero.strike=0
    hero.swing(0)
    assert(f.hp==40 and hero.bolts.is_empty())
    hero.strike=2.2
    hero.swing(0)
    var hp=f.hp
    hero.swing(0)
    assert(hp<40 and f.hp==hp and hero.bolts.size()==3)
    hero.action(KEY_Q)
    hero.struck=[]
    for i in 60: hero.effects(1.0/60)
    assert(hero.weapon==0 and hero.cooldown==1.18 and hp==f.hp and hero.bolts.is_empty())

func run():
    scene=load("res://game/mosslight.tscn").instantiate()
    scene.direct=true
    scene.intro_file=""
    root.add_child(scene)
    scene.set_physics_process(false)
    scene.pad.select(-1)
    scene.score.muted=true
    await physics_frame
    for top in [false,true]:
        check_catalog(top)
        check_effects(top)
        check_ledger(top)
        for style in A.BUILDS:
            scene.start_rehearsal(style,top)
            press(KEY_P)
            press(KEY_R)
            g=scene.game
            assert(g.top==top and g.weapon==A.BUILDS[style].weapon and g.checkpoint==Cavern.BOSS)
            cues.clear()
            distant_hits=0
            jump_until=0
            g.sound.connect(func(cue): cues.append(cue))
            var start=ticks
            await boss_fight(style,105 if style=="ranger" else 0)
            print(style," top=",top," ticks=",ticks-start," charges=",g.market.charges," distant hits=",distant_hits," attacks=",cues.count(A.WEAPONS[g.weapon].cue))
            assert(g.cleared and g.hp>0 and ticks-start<=3600)
            assert(A.WEAPONS[g.weapon].cue in cues and "magic" in cues)
            assert(not g.market.has_stock())
            if style=="ranger": assert(distant_hits>0)
    print("PASS ability recipes and six guardian rehearsals")
    quit()
