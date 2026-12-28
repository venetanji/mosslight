extends SceneTree

const Party=preload("res://game/party.gd")
const Wire=preload("res://net/wire.gd")
const Boundary=preload("res://net/boundary.gd")
const USE={actions=[KEY_ENTER]}
const PAIR=[USE,USE]

func _initialize():
    call_deferred("run")

func run():
    # Check the previous party schema with its original terrain digest.
    var old=Party.new([],4826,true)
    var actor=old.actors[0]
    var slot=Boundary.new()
    var state=Wire.snapshot(old)
    state.pop_back()
    state[1].pop_back() # No shared quest marks.
    for seat in state[2]:
        seat[0].pop_back() # No dialogue page.
        seat[1].pop_back() # No caster identity.
        seat.pop_back()
        seat[0].pop_back()
    slot.memory=var_to_bytes([Wire.PREVIOUS,4826,true,Wire.layout(actor,true),state,
        actor.cave.foes,actor.cave.food,actor.rng.state])
    var migrated=slot.restore([])
    assert(migrated and migrated.recipe==Party.IDs.EXPANDED)
    assert(slot.capture(migrated) and slot.restore([]).actors[0].top)
    for top in [false,true]:
        var party=Party.new([],1002,top,Party.IDs.GROVES)
        var a=party.actors[0]
        var b=party.actors[1]
        var sites=a.groves
        assert(sites==b.groves and sites.sites.size()==3)
        var replica=Party.new([],1002,top,party.recipe)
        for room in sites.sites:
            for g in party.actors: g.enter_room(room)
            for f in a.active: f.hp=0
            for g in party.actors: g.pos=sites.portal(g)
            party.step([USE,{}])
            assert(not sites.inside)
            party.step([{},USE])
            assert(sites.inside)
            match sites.sites[room].kind:
                sites.STONE:
                    for i in 3:
                        for g in party.actors: g.pos=sites.origin+Vector2(128+48*i,0)
                        for tick in 230:
                            if sites.target(a)=="Push": break
                            party.step([{},{}])
                        assert(sites.target(a)=="Push" and sites.target(b)=="Push")
                        party.step(PAIR)
                        assert(sites.step_at(room)==i+1)
                        assert(slot.capture(party))
                        var mid=slot.restore([])
                        assert(mid.actors[0].groves.inside and mid.actors[1].groves.step_at(room)==i+1)
                        assert(Wire.layout(mid.actors[0])==Wire.layout(a))
                sites.SEEDS:
                    var moves=preload("res://tests/test_groves.gd").solution(sites.bulbs(room))
                    for index in moves:
                        for g in party.actors: g.pos=sites.origin+Vector2(sites.STATIONS[index],0)
                        var mask=sites.bulbs(room)
                        party.step(PAIR)
                        assert(sites.bulbs(room)==(mask^sites.LINKS[index]))
                        assert(slot.capture(party))
                        var mid=slot.restore([])
                        assert(mid and mid.actors[1].groves.bulbs(room)==sites.bulbs(room))
                sites.ORE:
                    for g in party.actors:
                        g.pos=sites.origin+sites.vein()-Vector2(20,0)
                        g.aim=Vector2.RIGHT
                        sites.strike(g)
                    assert(sites.step_at(room)==1)
                    var launch=sites.hoop(top,false)
                    var dash=sites.hoop(top,true)
                    a.pos=sites.origin+Vector2(launch.x,launch.y if top else 0)
                    # Try a relay overhead. The second player is already
                    # hopping between the two rings as the first reaches gold.
                    if top: b.pos=a.pos+Vector2((dash.x-launch.x)*.5,0)
                    var before=party.revision
                    for tick in 12:
                        var jump={actions=[KEY_SPACE] if tick==0 else [],jump=true}
                        party.step([jump,jump if top else {}])
                    assert(sites.step_at(room)==2 and party.revision==before)
                    assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(party)))))
                    assert(replica.actors[1].groves.in_flight and Wire.layout(replica.actors[0])==Wire.layout(a))
                    for tick in 14:
                        var sprint={actions=[KEY_SHIFT] if tick==0 else [],move=Vector2.RIGHT*signf(dash.x-launch.x),jump=true,dash=true}
                        party.step([{},sprint] if top else [sprint,{}])
                    assert(party.revision==before+1)
                    for tick in 55: party.step([{},{}])
            assert(sites.step_at(room)==sites.OPEN)
            for g in party.actors: g.pos=sites.origin+Vector2(384,0 if top else -48)
            party.step(PAIR)
            party.step(PAIR)
            assert(sites.step_at(room)==sites.CLAIMED and a.bag==b.bag)
            assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(party)))))
            assert(replica.actors[1].groves.state==sites.state)
            assert(Wire.layout(replica.actors[1])==Wire.layout(a))
            for g in party.actors: g.pos=sites.portal(g)
            party.step(PAIR)
            assert(not sites.inside)
            assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(party)))))
        assert(a.bag==[0,3,3,3])
        assert(slot.capture(party))
        var valid=slot.memory
        var v3=bytes_to_var(valid)
        v3[0]=Wire.GROVE_BUILD
        v3[4][6].pop_back() # No midair glowmoth in older slots.
        v3[3]=Wire.layout(a,false,Wire.GROVE_BUILD)
        for seat in v3[4][2]: seat.pop_back()
        slot.memory=var_to_bytes(v3)
        var converted=slot.restore([])
        assert(converted and converted.actors[0].groves.state==sites.state)
        b.skills.pad=Vector2(213,45)
        b.skills.lifetime=1.25
        assert(Wire.restore(replica,Wire.snapshot(party)))
        assert(replica.actors[1].skills.pad==b.skills.pad and replica.actors[1].skills.lifetime==1.25)
        assert(slot.capture(party) and slot.restore([]).actors[1].skills.pad==b.skills.pad)
        for damage in ["recipe","room","site","value","foe","edge"]:
            var record=bytes_to_var(valid)
            match damage:
                "recipe": record[4][6][0]="future-42"
                "room": record[4][6][1]="missing"
                "site": record[4][6][3]["alien"]=3
                "value": record[4][6][3][sites.state.keys()[0]]=9
                "foe": record[5].erase(record[5].keys()[0])
                "edge": record[9].pop_back()
            slot.memory=var_to_bytes(record)
            assert(slot.restore([])==null)
    print("PASS shared grove identities, duplicate inputs, both projections and prior party schema")
    quit()
