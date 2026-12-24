extends "res://tests/test_composed.gd"

const Ecology=preload("res://game/ecology.gd")
var blooms=0
var charges=0
var wardens=0
var tells=0
var playing=false

func step(dir=Vector2.ZERO,attack=false,sprint=false):
    await super.step(dir,attack,sprint)
    if not playing: return
    var committed=0
    for f in g.active:
        if f.hp<=0: continue
        if f.state in ["windup","strike","burrow"]: committed+=1
        if f.state!="windup": continue
        if f.clock==0: tells+=1
        assert(f.wind>=Ecology.TELL)
        if f.pattern=="Brand":
            assert(not Ecology.sheltered(g,f.mark))
    assert(committed<=1)

func setup_floor(top,floor_id,weapon):
    scene.start(4826,top)
    g=scene.game
    g.depth=floor_id
    g.level=1+3*(floor_id-1)
    g.max_hp=mini(10,5+floor_id)
    g.gear=[0,weapon]
    g.weapon=weapon
    g.load_floor()
    jump_until=0

func inspect(top,floor_id):
    setup_floor(top,floor_id,4)
    var c=g.cave
    var w=c.west
    var count=0
    for room in range(w.first,c.grid.size()):
        g.enter_room(room)
        assert(g.active.size()==(3 if room==w.spring else 2))
        assert(g.active[0].kind!=g.active[1].kind)
        for f in g.active:
            if f.elite:
                count+=1
                assert(room==w.challenge and f.max_hp==Ecology.WARDEN_HP[floor_id-1])
                assert(not g.Combat.crowned_fox(f))
            else:
                assert(f.max_hp<=[9,10,10,14,17][floor_id-1])
                assert(g.Combat.pack_damage(1,f.hp,false,true)*5>=f.hp)
        var caster=g.active[1]
        var fruit=c.food[room]
        if g.Combat.briar_boar(caster):
            if fruit!=null: g.pos=fruit
            g.start_tell(caster)
            assert(caster.pattern=="Rush" and caster.wind>=Ecology.TELL)
            assert(not Ecology.available(g))
            charges+=1
        elif fruit!=null and not Ecology.sheltered(g,fruit):
            g.pos=fruit
            g.start_tell(caster)
            assert(caster.pattern=="Brand" and caster.mark==fruit)
            assert(not Ecology.available(g))
            c.food[room]=null
            g.pos=c.shrines[room][0]
            var before=g.hp
            g.release(caster)
            assert(g.hp==before and caster.stun==g.Combat.PUNISH)
            caster.turn=0
            assert(Ecology.bloom(g,caster)==null)
            blooms+=1
        for site in c.shrines[room]+c.doors[room].values():
            assert(Ecology.sheltered(g,site))
            g.pos=site
            for f in g.active:
                f.turn=0
                g.start_tell(f)
                if f.pattern=="Brand": assert(f.mark.distance_to(site)>g.Combat.BRAND_RADIUS)
        for f in g.active: f.state="idle"
        assert(Ecology.available(g))
        g.bolts=[{owner=null}]
        assert(Ecology.available(g))
        g.bolts[0].owner=caster
        assert(not Ecology.available(g))
        g.bolts.clear()
    assert(count==int(w.challenge>=0))
    wardens+=count

func replay(top,floor_id,weapon):
    setup_floor(top,floor_id,weapon)
    var w=g.cave.west
    var before=ticks
    playing=true
    g.enter_room(w.fork)
    await fight()
    var bank=w.north if weapon!=5 else w.south
    for room in bank+[w.spring]:
        await travel_to(room)
        await fight()
    if w.challenge>=0:
        # Stage an already unlocked side door. The district campaign test
        # covers the actual guardian, absorption and return crossing.
        g.enter_room(g.cave.links[w.challenge][0])
        await fight()
        await travel_to(w.challenge)
        await fight()
        assert(g.market.upgrades[w.upgrade]==1)
    playing=false
    print("Habitat ",floor_id," ",top," ",g.WEAPONS[weapon].name," ",ticks-before," ticks")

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
        for floor_id in range(1,6): inspect(top,floor_id)
        for floor_id in [1,3,5]:
            for weapon in [4,3,5]: await replay(top,floor_id,weapon)
    assert(wardens==8 and blooms>0 and tells>0 and charges>0)
    print("PASS district ecology, 18 trails, ",wardens," wardens, ",blooms," fruit targets, ",tells," tells")
    scene.score.silence()
    scene.queue_free()
    await process_frame
    await process_frame
    quit()
