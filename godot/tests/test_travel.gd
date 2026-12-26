extends SceneTree

const Run=preload("res://game/run.gd")
const Travel=preload("res://game/travel.gd")
const Pack=preload("res://pack.gd")
const DT=1.0/60
var cast=[]

func _initialize():
    for kind in Run.KINDS: cast.append(Pack.load_pack("res://game/"+kind))
    check_crossings()
    check_pursuit()
    check_ambush()
    check_boar()
    check_duels()
    check_blasts()
    check_elites()
    check_live_hits()
    check_cuts()
    check_lift()
    print("PASS hunting on uneven floors, ambush timing, weapon damage and upward cuts")
    quit()

func check_crossings():
    var g=Run.new([],4826,false)
    var crossings=0
    var heights={}
    for room in g.cave.floors:
        g.enter_room(room)
        var base=g.active[0]
        var bed=g.cave.floors[room]
        for i in range(1,bed.size()):
            if bed[i]==bed[i-1]: continue
            var lip=i*g.Cavern.CELL
            for d in [-1,1]:
                heights[d*(bed[i]-bed[i-1])]=true
                for species in [3,15,10]: # hare, mole, owl
                    var f=base.duplicate(true)
                    f.native=species
                    f.sprite={3:2,15:3,10:1}[species]
                    f.home=g.cave.footing(room,lip-23*d)
                    f.pos=f.home
                    f.cool=10
                    g.active=[f]
                    g.awake=true
                    g.invincible=100
                    g.pos=g.cave.footing(room,lip+25*d)
                    var moved=false
                    var label="%d, room %d, edge %d, direction %d"%[species,room,lip,d]
                    for tick in 150:
                        g.monster(f,DT)
                        if species==15 and f.state=="burrow":
                            moved=true
                            continue
                        var floor_y=Travel.support(g.cave,room,f.pos.x)
                        assert(f.pos.y<=floor_y,"Inside a bank "+label)
                        if species==10:
                            assert(Travel.clear_air(g.cave,room,f.pos),label)
                            if f.pos.y<floor_y-5: moved=true
                        elif f.state=="jump":
                            if species==3 and f.pos.y<floor_y-5: moved=true
                        else:
                            for x in [-9.99,0,9.99]:
                                assert(f.pos.y==g.cave.ground_y(room,f.pos.x+x),"Floating after landing "+label)
                    assert(moved and f.state=="idle" and (f.pos.x-lip)*d>=8,"Stuck "+label)
                    assert(absf(g.pos.y-f.pos.y)<24,"Cannot reach player "+label)
                    crossings+=1
    assert(heights.size()==6 and crossings>=200)
    print("PASS ",crossings," uphill and downhill crossings with 16, 32 and 48 px steps")

# Use each actual pack member's size, rank, movement and unmodified attack
# cooldown. A hunter must get into attack range across every kind of step.
func check_pursuit():
    var seen={}
    var gaps={}
    for number in [4826,1,17,93]:
        var g=Run.new([],number,false)
        for stage in range(1,Run.LAST_FLOOR+1):
            g.depth=stage
            g.load_floor()
            for room in g.cave.floors:
                g.enter_room(room)
                var bed=g.cave.floors[room]
                var pack=g.active
                for actor in pack:
                    var id=actor.native if actor.native>=0 else -actor.sprite
                    var previous=0
                    for i in range(1,bed.size()):
                        if bed[i]==bed[i-1]: continue
                        # Matching elevations can conceal a narrow pit or ridge.
                        # A ranged monster must still clear the second lip.
                        if previous and i-previous<=7 and bed[previous-1]==bed[i] and not gaps.has(id):
                            var left=previous*Run.Cavern.CELL
                            var right=i*Run.Cavern.CELL
                            chase(g,actor,left,right,1)
                            chase(g,actor,right,left,-1)
                            gaps[id]=true
                        previous=i
                        for d in [-1,1]:
                            var key=Vector2i(id,(bed[i]-bed[i-1])*d)
                            if seen.has(key): continue
                            var lip=i*Run.Cavern.CELL
                            chase(g,actor,lip,lip,d)
                            seen[key]=true
    var species=Run.KINDS.size()-1+Travel.Regions.SPECIES.size()
    assert(seen.size()==species*6 and gaps.size()==species)
    print("PASS ",seen.size()," single and ",gaps.size()*2," double ledge chases by ",species," enemy types")

func chase(g,actor,x,exit_lip,d):
    var f=actor.duplicate(true)
    f.home=g.cave.footing(f.room,x-d*42)
    f.pos=f.home
    g.active=[f]
    g.awake=true
    g.invincible=10
    g.pos=g.cave.footing(f.room,exit_lip+d*38)
    var states={}
    for tick in 540:
        g.monster(f,DT)
        states[f.state]=true
        if f.state=="windup": break
    assert(f.state=="windup" and (f.pos.x-exit_lip)*d>8 and absf(g.pos.y-f.pos.y)<26,str([f.native,f.sprite,f.room,x,exit_lip,d]))
    if Travel.digs(f): assert(states.has("burrow"))
    elif not Travel.flies(f): assert(states.has("jump"))

func check_ambush():
    var g=Run.new(cast,4826,false)
    g.enter_room(1)
    var f=g.active[0]
    f.native=15
    f.slot=0
    f.sprite=3
    f.pos=g.cave.footing(1,g.pos.x+132)
    f.cool=4
    g.active=[f]
    var start=f.pos
    g.monster(f,DT)
    assert(f.pos==start and f.state=="idle")
    g.awake=true
    for i in 12: g.monster(f,DT)
    assert(g.targetable(f))
    for i in 18: g.monster(f,DT)
    assert(f.state=="burrow" and not g.targetable(f) and not g.room_clear())
    var ambush=f.destination
    while f.clock<Travel.RUMBLE: g.monster(f,DT)
    assert(f.pos==ambush and not g.shift_ready())
    var hp=g.hp
    var health=f.hp
    g.hit(f,100,0)
    assert(f.hp==health and g.market.targets(g,200).is_empty())
    g.bolts.append({owner=null,pos=f.pos,vel=Vector2.ZERO,power=6,kind=3,ttl=1.0})
    g.effects(DT)
    assert(f.hp==health and g.bolts.size()==1)
    g.bolts.clear()
    for tick in 35:
        g.monster(f,DT)
        assert(f.pos==ambush and f.state=="burrow" and g.hp==hp)
    # The last part of the warning gives time to move away and punish.
    g.pos.x+=51
    for tick in 20: g.monster(f,DT)
    assert(g.hp==hp and f.state=="jump" and f.pos.x==ambush.x and g.targetable(f))
    g.hit(f,2,0)
    assert(f.hp==health-2)
    for tick in 30: g.monster(f,DT)
    assert(f.state=="idle" and f.travel_cd>0)
    var overhead=Run.new([],4826,true)
    var other=overhead.active[0]
    other.native=15
    other.cool=10
    other.pos=overhead.pos+Vector2(135,0)
    overhead.awake=true
    for tick in 60:
        overhead.monster(other,DT)
        assert(other.state=="idle" and overhead.targetable(other))

func check_boar():
    for top in [false,true]:
        for dodge in [false,true]:
            var g=Run.new(cast,1110,top).with_regions(true,true,true)
            var f=g.active.front()
            assert(Travel.Regions.SPECIES[f.native]=="Briar boar")
            g.pos=f.pos-Vector2(65,0)
            g.awake=true
            var start=f.pos
            g.monster(f,DT)
            assert(f.state=="windup" and f.pattern=="Rush" and f.aim==Vector2.LEFT)
            var evading=false
            for tick in 90:
                if dodge and not evading and f.wind-f.clock<.09:
                    evading=true
                    if not top: g.action(KEY_SPACE)
                g.step(Vector2.DOWN if top and evading else Vector2.ZERO,false,DT,evading)
                assert(g.bolts.is_empty())
                if f.state=="windup": assert(f.pos==start)
                if f.state=="idle": break
            assert(f.state=="idle" and f.pos.x<start.x-60 and f.pos.y==start.y)
            assert(g.hp==g.max_hp-(0 if dodge else 2))
            if not dodge: assert(g.last_hit.begins_with("Rush"))
        var g=Run.new(cast,1110,top).with_regions(true,true,true)
        var f=g.active.front()
        f.elite=true
        f.hp=1
        g.pos=f.pos-Vector2(45,0)
        g.awake=true
        g.invincible=10
        var directions=[]
        for tick in 180:
            g.monster(f,DT)
            if f.state=="windup" and f.clock==0:
                assert(f.pattern=="Rush")
                directions.append(f.aim)
            if f.state=="open": break
        assert(directions==[Vector2.LEFT,Vector2.RIGHT] and f.stun>0 and g.bolts.is_empty())
        for elite in [false,true]:
            g=Run.new(cast,1110,top).with_regions(true,true,true)
            f=g.active.front()
            f.elite=elite
            f.hp=1
            g.pos=f.pos-Vector2(65,0)
            g.awake=true
            for tick in 75:
                if f.state=="strike" and g.pos.distance_to(f.pos)<36 and not g.guard:
                    g.action(KEY_L)
                g.step(Vector2.ZERO,false,DT)
            # The old charge ended inside the slime, inflicting contact
            # damage on tick 63 even though the guard had blocked the rush.
            assert(g.blocked_hit and g.guard==0 and g.hp==g.max_hp)
            assert(f.state=="open" and f.combo.is_empty() and f.pos.x>g.pos.x+24)
    print("PASS Briar boar locks direction, charges, can be dodged and never fires")

func check_duels():
    var g=Run.new([],4826,false)
    var sizes={}
    for stage in range(1,Run.LAST_FLOOR+1):
        g.depth=stage
        g.load_floor()
        var elite_rooms=[]
        for f in g.cave.foes:
            if f.boss: continue
            if f.has("rival"):
                assert(f.elite and f.room in g.cave.rivals)
                assert(f.native==g.cave.RIVAL_SPECIES[f.kind] and f.max_hp==[14,20,28,39,50][stage-1])
                continue
            if f.elite:
                assert(f.native==g.cave.region(f.room))
                assert(f.room not in elite_rooms and f.max_hp==[16,24,32,48,60][stage-1])
                assert(f.room==g.cave.vault or f.room in g.cave.path)
                elite_rooms.append(f.room)
                continue
            sizes[f.scale]=true
            for level in [1,4,7,10]:
                g.level=level
                for weapon in range(g.WEAPONS.size()):
                    # Check all forms of the whip as well as forged weapons.
                    for form in range(1 if weapon else 4):
                        g.form=form
                        var attack=g.attack_type(weapon)
                        var typed=g.Combat.damage(g.weapon_power(weapon),attack,f.kind)
                        var harm=g.Combat.pack_damage(typed,f.max_hp,g.level_bonus()==3,true,false,stage)
                        var blows=ceili(float(f.max_hp)/harm)
                        if level<10: assert(blows>=3 and blows<=5)
                        elif stage>=4: assert(blows in [3,4])
                        elif attack==g.Combat.RESISTS[f.kind]: assert(blows==3)
                        else: assert(blows==2)
                f.hp=f.max_hp
                g.hit(f,99,g.Combat.WEAK[f.kind])
                assert(f.hp>0)
        assert(elite_rooms.size()==stage and g.cave.vault in elite_rooms)
    assert(sizes.size()==3)

func check_blasts():
    for top in [false,true]:
        var g=Run.new(cast,4826,top)
        g.depth=5
        g.load_floor()
        g.enter_room(g.cave.vault)
        var f=g.active.back()
        g.awake=true
        for test in [["Brand",0,2],["Brand",37,0],["Crown",40,0],["Crown",72,2],["Crown",97,0]]:
            g.invincible=0
            g.hp=g.max_hp
            g.pos=f.pos-Vector2.RIGHT*60
            f.combo=[test[0]]
            g.start_tell(f)
            assert(f.wind>=.9 and f.mark==(g.pos if test[0]=="Brand" else f.pos))
            assert(not g.shift_ready())
            g.pos=f.mark-Vector2.RIGHT*test[1]
            g.release(f)
            assert(g.hp==g.max_hp-test[2] and f.stun==g.Combat.PUNISH)
            for tick in 78: g.monster(f,DT)
            assert(f.state=="open" and f.stun>0)
            for tick in 5: g.monster(f,DT)
            assert(f.state=="idle" and f.stun==0)
        # A low-power weapon has a damage floor, a spell does not.
        g.hit(f,1,0,Vector2.ZERO,Run.Hit.MELEE)
        assert(f.hp==56)
        g.hit(f,1,0)
        assert(f.hp==55)
        g.hit(f,6,g.Combat.WEAK[f.kind],Vector2.ZERO,Run.Hit.MELEE)
        assert(f.hp==46)
        g.pos=g.cave.shrines[g.checkpoint][0]
        g.ground=true
        g.hurt=0
        g.hit_pause=0
        g.shift_at(0)
        assert(g.top!=top and is_same(f,g.active.back()) and f.hp==46 and f.elite)

func check_elites():
    # Fight an isolated fifth-floor resident using only normal whip strikes.
    # Avoid reflecting projectiles so all HP removed comes from landed cuts.
    var counts=[]
    for top in [false,true]:
        for number in [4826,5]:
            var g=Run.new(cast,number,top)
            g.depth=5
            g.level=40
            g.max_hp=10
            g.load_floor()
            g.enter_room(g.cave.champions[1])
            var f=g.active.back()
            assert(f.elite and f.hp==60)
            g.active=[f]
            g.pos=f.pos-Vector2.RIGHT*30
            if not top: g.pos=g.cave.footing(f.room,g.pos.x)
            var seen={}
            var hits=0
            for tick in range(1200):
                var delta=f.pos-g.pos
                var move=delta.normalized() if delta.length()>32 or delta.dot(g.face)<0 else Vector2.ZERO
                if f.state=="windup":
                    seen[f.pattern]=true
                    if f.pattern in ["Volley","Fan"] and f.wind-f.clock<.07 and g.recharge<=0:
                        move=-delta.normalized()
                        g.action(KEY_SHIFT)
                    if f.pattern in ["Brand","Crown","Slam","Rush"] and f.wind-f.clock<.09 and g.ability_cd<=0:
                        g.action(KEY_L)
                var before=f.hp
                var armored=g.Combat.crowned_fox(f) and f.stun<=0
                g.step(move,true,DT)
                if f.hp!=before:
                    var power=g.weapon_power()+int(top and f.kind==1)
                    assert(before-f.hp==mini(before,ceili(power*.5) if armored else power))
                    hits+=1
                if f.hp==0 or g.hp==0: break
            assert(g.hp>0 and f.hp==0)
            if g.Combat.crowned_fox(f):
                assert(hits>15 and "Flare" in seen and "Volley" in seen and "Rush" in seen)
            else: assert(hits>=10 and hits<=15)
            assert("Brand" in seen and "Crown" in seen and g.xp==2 and g.bag[f.kind]==3)
            counts.append(hits)
    print("PASS floor 5 live Gel whip hits in side and overhead view ",counts)

func check_live_hits():
    # Count actual swings, including shots that launch within melee range.
    # Hold a training target in reach through recoil and cooldown.
    var duels=0
    for top in [false,true]:
        var g=Run.new(cast,4826,top)
        for level in [1,10]:
            for health in range(7,11):
                for family in [1,2,3]:
                    for loadout in [[0,0,25],[1,0,25],[2,0,25],[3,0,25],[3,0,78],[1,3,25]]:
                        g.enter_room(0)
                        g.xp=0
                        g.level=level
                        g.weapon=loadout[0]
                        g.form=loadout[1]
                        g.cooldown=0.0
                        var f=g.active[0]
                        f.hp=health
                        f.max_hp=health
                        f.kind=family
                        f.state="open"
                        f.stun=20.0
                        var swings=0
                        for tick in 420:
                            g.recoil=Vector2.ZERO
                            f.recoil=Vector2.ZERO
                            f.pos=g.pos+Vector2.RIGHT*loadout[2]
                            var ready=g.strike<0
                            g.step(Vector2.ZERO,true,DT)
                            if ready and g.strike>=0: swings+=1
                            if f.hp==0: break
                        var resisted=g.attack_type()==g.Combat.RESISTS[family]
                        assert(f.hp==0 and g.deaths.size()==1)
                        if level==1: assert(swings>=3 and swings<=5)
                        else: assert(swings==(3 if resisted else 2))
                        duels+=1
    print("PASS ",duels," weapon duels including close and ranged shots in both views")

func check_cuts():
    for airborne in [false,true]:
        for weapon in range(4):
            var g=Run.new(cast,4826,false)
            g.weapon=weapon
            g.face=Vector2.LEFT
            if airborne:
                g.pos.y-=24
                g.speed.y=-100
                g.ground=false
            var f=g.active[0]
            f.native=10
            f.pos=g.pos+Vector2.UP*34
            f.state="open"
            f.stun=4
            var side=f.duplicate(true)
            side.pos=g.pos+Vector2.LEFT*33
            g.active.append(side)
            g.action(KEY_J)
            g.step(Vector2.UP,true,DT)
            assert(g.aim==Vector2.UP and g.cooldown>0 and not g.pogoing() and g.face==Vector2.LEFT)
            for tick in 20: g.step(Vector2.ZERO,false,DT)
            assert(f.hp<f.max_hp and side.hp==side.max_hp)
            if weapon==3:
                assert(g.bolts.size()==1 and g.bolts[0].vel==Vector2.UP*218)
                var typed=g.Combat.damage(g.weapon_power(),3,f.kind)
                assert(f.hp==f.max_hp-g.Combat.pack_damage(typed,f.max_hp,false,true))
    var top=Run.new(cast,4826,true)
    top.action(KEY_J)
    top.step(Vector2(-1,-1),true,DT)
    assert(top.aim.is_equal_approx(Vector2(-1,-1).normalized()) and not top.pogoing())

func check_lift():
    for species in [2,3]:
        var g=Run.new([],4826,false)
        var f=g.active[0]
        f.native=species
        f.pos=g.pos-Vector2(0,21)
        f.cool=4
        g.awake=true
        if not Travel.flies(f):
            # Catch the hare at the top of its jump.
            f.state="jump"
            f.clock=Travel.CROUCH+.2
            f.destination=g.pos
            f.vy=0.0
            f.duration=.4
        var start=f.pos.y
        g.hit(f,2,0,Vector2.UP,Run.Hit.MELEE)
        for i in 6:
            g.monster(f,DT)
            assert(Travel.clear_air(g.cave,0,f.pos))
        assert(f.pos.y<start-3 and g.recoil.y>0)
        for i in 60: g.monster(f,DT)
        assert(f.state=="idle" and f.pos.y>=start)
    print("PASS upward knockback and recovery for airborne enemies")
