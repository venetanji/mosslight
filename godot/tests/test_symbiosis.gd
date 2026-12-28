extends SceneTree

const Party=preload("res://game/symbiosis.gd")
const USE={actions=[KEY_ENTER]}
const IDLE=[{},{}]

func wing():
    var p=Party.new([],4833,false)
    var g=p.actors[1]
    var c=g.cave
    var w=c.west
    var r=w.fork
    var to=w.shortcut.front()
    var start=c.routes[r].wing_launch
    var high=c.doors[r][to]
    assert(high.y<=start.y-112)
    for a in p.actors:
        a.enter_room(r)
        a.pos=start
        for f in a.active: f.hp=0
    p.step([USE,USE])
    assert(not p.gates and not p.transitions)
    g.forms=[0,1]
    g.action(KEY_E)
    p.actors[0].skills.echo=1
    for t in 110:
        var dx=high.x-g.pos.x
        var jump={move=Vector2(signf(dx) if absf(dx)>3 else 0,0),jump=true}
        if t in [0,26]: jump.actions=[KEY_SPACE]
        p.step([jump,jump])
        if t==26: assert(g.jumped==2)
        if g.ground: break
    assert(g.ground and g.near_door()==to and not p.gates)
    assert(p.actors[0].near_door()==to)
    p.step([USE,{}])
    assert(not p.gates and not p.transitions)
    p.actors[0].skills.reset()
    var before=g.bag[1]
    p.step([{},USE])
    assert(p.gates=={Party.WEST:1} and p.revision==1 and not p.transitions)
    assert(c.doors[r][to]==start and g.bag[1]==before+1)
    for t in 120:
        var a=p.actors[0]
        var dx=start.x-a.pos.x
        var drop={move=Vector2(signf(dx) if absf(dx)>3 else 0,1)}
        if a.ground and a.pos.y<start.y: drop.actions=[KEY_SPACE]
        p.step([drop,{}])
        if a.ground and a.pos.y==start.y: break
    p.step([USE,{actions=[KEY_E]}])
    assert(g.form==0 and not p.transitions)
    # Leave the pad, cancelling the first vote. Descend through the new
    # one-way steps with down + jump, steering back to the take-off shelf.
    for t in 120:
        var dx=start.x-g.pos.x
        var drop={move=Vector2(signf(dx) if absf(dx)>3 else 0,1)}
        if g.ground and g.pos.y<start.y: drop.actions=[KEY_SPACE]
        var leaving={jump=true,actions=[KEY_SPACE] if t==0 else []}
        if t>0 and p.actors[0].ground and p.actors[0].pos.y<start.y: leaving={move=Vector2.DOWN,actions=[KEY_SPACE]}
        p.step([leaving,drop])
        if t>80 and g.ground and g.pos.y==start.y: break
    assert(p.ready==[-1,-1] and p.destination(g)==to and p.destination(p.actors[0])==to)
    p.step([{},USE])
    assert(not p.transitions)
    p.step([USE,{}])
    p.step([USE,USE])
    assert(p.transitions==1 and g.checkpoint==to and g.bag[1]==before+1)
    print("PASS Wing switch, shared step and lower pad")

func _initialize():
    wing()
    simulation()
    rescue_positions()
    network_timing()
    travel()
    wipes()
    recovery()
    bonding()
    campaign()
    parked_crystal()
    rivals()
    floor_routes()
    codec()
    durable_gate()
    retry()
    parking()
    devices()
    quit()

func simulation():
    for count in range(1,5):
        var p=Party.new([],4826,false,count)
        if count>1: p.present[0]=false
        var g=p.actors.back()
        var frames=[]
        var start=g.pos
        for i in count: frames.append(Party.Run.Frame.new(Vector2.RIGHT))
        g.awake=true
        g.trial=g.Cavern.RUSH
        p.simulate(frames)
        assert(is_equal_approx(g.trial_time,p.DT) and g.pos.x>start.x)
        if count>1: assert(p.actors[0].pos==start)
        for f in g.active:
            assert(f.seat in p.seats())
            f.hp=1
            g.hit(f,100,0)
        for i in count:
            assert((p.actors[i].xp>0 or p.actors[i].level>1)==p.present[i])
    print("PASS one clock, stable targets and shared credit")

func clear_at(p,r,point):
    for g in p.actors:
        g.enter_room(r)
        for f in g.active: f.hp=0
        g.pos=point
        g.safe_ground=point
        g.bank=point
        g.door_cooldown=0

func travel():
    for count in range(2,5):
        var p=Party.new([],4826,false,count)
        var g=p.actors[0]
        var c=g.cave
        var fallen=p.actors.back()
        var all=[]
        var idle=[]
        for i in count:
            all.append(USE)
            idle.append({})
        clear_at(p,0,c.shrines[0][0])
        fallen.hp=0
        p.step(all)
        assert(not p.transitions and fallen.mode=="down")
        var frames=idle.duplicate()
        frames[0]={carry=true}
        p.step(frames)
        for i in range(1,count-1):
            frames=idle.duplicate()
            frames[i]={carry=true}
            p.step(frames)
        assert(g.top and p.transitions==1 and fallen.hp==0 and fallen.pos==g.pos)
        frames.fill({use=true})
        for i in 119: p.step(frames)
        assert(p.rescue[0]==119 and fallen.hp==0)
        if count>2: assert(p.rescue[1]==0)
        p.step(frames)
        assert(fallen.hp==2 and fallen.invincible==1.4)
        var w=c.west
        var r=w.fork
        var graph=g.cave.routes[r]
        clear_at(p,r,graph.overhead[graph.reward])
        p.step(all)
        assert(g.groves.inside and p.transitions==2)
        p.step(all)
        assert(not g.groves.inside and p.transitions==3)
        var vault=c.vault
        var parent=c.links[vault][0]
        clear_at(p,parent,g.cave.doors[parent][vault])
        g.market.keys=1
        frames=idle.duplicate()
        frames[0]=USE
        p.step(frames)
        assert(p.proposal.cost==1)
        p.step(frames)
        assert(not p.proposal and g.market.keys==1)
        p.step(all)
        assert(p.transitions==4 and g.market.keys==0 and g.checkpoint==vault)
        clear_at(p,c.BOSS,g.cave.gate)
        g.cleared=true
        p.step(all)
        assert(g.depth==1 and not p.proposal and not p.gate_ready(g))
        g.pos=p.crystal_point(g)
        p.step(all)
        assert(g.body()==p.rewards[1][1] and not p.gate_ready(g))
        g.pos=g.cave.gate
        p.step(all)
        assert(not p.ended and g.depth==2 and g.checkpoint==0)
    print("PASS typed travel, manual carry, single rescue and pooled debit")

func wipes():
    for level in ["easy","normal","hard"]:
        var p=Party.new([],4826,false,4,level)
        for a in p.actors: a.hp=0
        p.step([{},{},{},{}])
        assert(p.ended and p.outcome=={"easy":"checkpoint","normal":"floor","hard":"defeat"}[level])
    print("PASS all down precedes healing")

const Slot=preload("res://net/expedition_slot.gd")
func recovery():
    var p=Party.new([],4833,false,4,"hard")
    var store=Slot.new()
    assert(store.use_slot(Crypto.new().generate_random_bytes(8).hex_encode()))
    assert(store.begin(p))
    var codes=[]
    for i in 4:
        codes.append(store.reserve(i))
        p.actors[i].bag[1]=i+1
    store.launched=true
    assert(store.capture(p))
    var cold=Slot.new()
    assert(cold.use_slot(store.slot) and cold.read_slot())
    var next=cold.restore([])
    assert(next and cold.reclaim("0".repeat(48))==-1)
    for i in [3,2,1,0]:
        assert(cold.reclaim(codes[i])==i and next.actors[i].bag[1]==i+1)
    var before=store.memory
    store.file="user://missing-directory/fixture"
    assert(not store.write() and store.memory==before)
    for a in next.actors: a.hp=0
    next.after_damage()
    assert(cold.resolve(next) and not cold.read_slot() and not cold.restore([]))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(cold.file))
    print("PASS reverse proof recovery, failed write and terminal closure")

func bonding():
    var p=Party.new([],4826,false,4)
    var store=Slot.new()
    assert(store.begin(p))
    clear_at(p,0,p.actors[0].cave.shrines[0][0])
    var race=[]
    race.resize(4)
    for i in [3,2,1,0]: race[i]={bond=[1,0,4]}
    p.step(race)
    p.step(race)
    assert(p.offer==1 and p.bonds==[4,0,0,0])
    p.step([{},{bond=[2,1,1]},{bond=[2,1,5]},{bond=[2,1,6]}])
    assert(p.offer==2 and p.bonds==[4,1,5,6])
    assert(store.capture(p))
    var next=store.restore([],"floor")
    for i in 4:
        var a=next.actors[i]
        a.action(KEY_E)
        assert(a.body()==p.bonds[i])
        a.action(KEY_E)
        assert(a.body()==0)
    print("PASS contested offer, duplicate request and four bonds across rewind")

func rivals():
    var wire=preload("res://net/symbiosis_wire.gd")
    var seen={}
    for top in [false,true]:
        for number in [4826,4827,4828]:
            var p=Party.new([],number,top,4)
            var g=p.actors[0]
            clear_at(p,0,g.cave.shrines[0][0])
            p.step([{bond=[1,0,7]},{bond=[1,0,8]},{bond=[1,0,9]},{}])
            assert(p.bonds==[7,8,9,0])
            for i in 3: p.actors[i].skills.earn(p.bonds[i],p.actors[i].skills.THIRD)
            var boar=p.actors[1]
            var toad=p.actors[2]
            var copy=Party.new([],number,top,4)
            for r in g.cave.rivals:
                g.enter_room(r)
                for a in p.actors.slice(1): a.position_in_room(r,false)
                for a in p.actors: a.change_form(a.forms.back())
                assert(g.body()==7 and boar.body()==8 and toad.body()==9)
                var f=g.active.filter(func(enemy): return enemy.has("rival")).front()
                var pack=g.active.filter(func(enemy): return not enemy.elite)
                assert(pack.size()==2 and f.rival==g.cave.rivals[r])
                var hp=f.hp
                p.encounter=[]
                p.step([{},{},{},{}])
                assert(f.hp==roundi(hp*3.1) and f.scaled==4)
                var first=g.Combat.sequence(f,1,g.rng)
                f.hp=hp
                var second=g.Combat.sequence(f,1,g.rng)
                assert(first!=second)
                seen[f.rival]=[first,second]
                g.awake=true
                g.ability_cd=0
                g.action(KEY_K)
                assert(g.bolts.size()==2 and g.bolts[0].vel==-g.bolts[1].vel)
                boar.pos=f.pos
                boar.action(KEY_SHIFT)
                boar.advance_actor(Vector2.RIGHT,false,p.DT,false,false)
                boar.body_contact(f)
                var damaged=f.hp
                boar.body_contact(f)
                assert(boar.dash>0 and damaged<hp and f.hp==damaged)
                g.bolts.clear()
                toad.pos=g.cave.shrines[r][0]
                toad.aim=Vector2.RIGHT
                toad.struck=[]
                toad.Abilities.launch(toad,2)
                assert(toad.bolts.front().spores)
                pack[0].pos=toad.pos
                pack[1].pos=toad.pos+Vector2(30,0)
                g.effects(0,p.actors)
                for enemy in pack: assert(enemy.hp<enemy.max_hp and enemy.snare>0)
                assert(toad.flashes.back().pattern=="Spores" and not f.has("snare"))
                f.state="windup"
                f.pattern=second.front()
                assert(wire.restore(copy,bytes_to_var(var_to_bytes(wire.snapshot(p)))))
                assert(copy.actors.map(func(a):return a.body())==[7,8,9,0])
                var replica=copy.actors[3]
                assert(replica.active[f.slot].rival==f.rival and replica.active[f.slot].hp==damaged)
                assert(copy.actors[2].flashes.back().pattern=="Spores")
                f.pattern="Brand"
                f.mark=replica.pos
                f.clock=0
                var ally=p.actors[3]
                var before=ally.hp
                ally.rival_contact(f,3)
                assert(ally.hp<before)
    assert(seen.size()==3 and seen.values()[0]!=seen.values()[1] and seen.values()[1]!=seen.values()[2])
    print("PASS three rival phases, party damage, ram, gusts and rooting spores in both projections")

func floor_routes():
    var orders={}
    for n in range(1000,1400):
        var order=str(Party.Run.Cavern.guardian_order(n))
        if order in orders: continue
        orders[order]=n
        for top in [true,false]:
            var p=Party.new([],n,top,4)
            var g=p.actors[3]
            var c=g.cave
            var to=c.path[1]
            clear_at(p,0,c.doors[0][to])
            p.present=[false,false,false,true]
            for i in 89: p.step([{},{},{},{use=true}])
            assert(not p.gates and not p.transitions)
            p.step([{},{},{},{use=true}])
            assert(p.gates.has(p.PRESS) and not p.transitions)
            p.step([{},{},{},USE])
            assert(g.checkpoint==to and g.forms==[0])
            for room in c.path: assert(room not in c.locks)
        if orders.size()==6: break
    assert(orders.size()==6)
    print("PASS six orders in both views with one remaining Slime")

func codec():
    var wire=preload("res://net/symbiosis_wire.gd")
    var p=Party.new([],4833,false,4)
    var copy=Party.new([],4833,true,4)
    p.bonds=[1,4,5,6]
    for i in 4: p.equip(i)
    for top in [false,true]:
        if top:
            p=Party.new([],4833,true,4)
            p.open_gate(p.WEST,0)
        var packet=var_to_bytes(wire.snapshot(p))
        assert(packet.size()<wire.MAX_BYTES)
        assert(wire.restore(copy,bytes_to_var(packet)))
        assert(copy.bonds==p.bonds and wire.layout(copy)==wire.layout(p))
        for a in copy.actors: assert(a.groves==copy.actors[0].groves)
    var parts=wire.encode(3,5,{bond=[4,2,6]}).split(" ")
    assert(wire.decode(parts,3,4).bond==[4,2,6])
    for id in [7,8,9,10]:
        var request=wire.encode(3,5,{preview=id,bond=[4,2,id]}).split(" ")
        var decoded=wire.decode(request,3,4)
        if id==10: assert(decoded.is_empty())
        else: assert(decoded.preview==id and decoded.bond.back()==id)
    assert(not wire.decode(parts,3,5) and not wire.decode(parts,4,4))
    print("PASS four-seat codec, paired digests, stale inputs")

func durable_gate():
    var p=Party.new([],4833,false,4)
    var g=p.actors[0]
    var c=g.cave
    var w=c.west
    var store=Slot.new()
    assert(store.begin(p))
    clear_at(p,w.fork,c.routes[w.fork].wing_launch)
    p.open_gate(p.WEST,1)
    var reward=g.bag[1]
    p.open_gate(p.WEST,2)
    assert(g.bag[1]==reward)
    p.present[1]=false
    assert(store.capture(p))
    var next=store.restore([])
    assert(next and next.gates[p.WEST]==1 and not next.present[1])
    var to=w.shortcut.front()
    assert(next.destination(next.actors[3])==to)
    next.step([USE,{},USE,USE])
    assert(next.actors[0].checkpoint==to and next.actors[0].bag[1]==reward)
    var base=store.restore([],"floor")
    assert(not base.gates and to in base.actors[0].cave.locks)
    var corrupt=bytes_to_var(store.anchors.checkpoint)
    corrupt[4][0]="bad"
    store.anchors.checkpoint=var_to_bytes(corrupt)
    assert(not store.restore([]))
    print("PASS durable steps, no double reward, absent opener, corrupt ID rejection")

func retry():
    var p=Party.new([],4826,false,4)
    var store=Slot.new()
    assert(store.begin(p))
    for a in p.actors:
        a.enter_room(a.Cavern.BOSS)
        a.bag[1]=7
    assert(store.capture(p))
    var size=store.memory.size()
    for attempt in 2:
        for a in p.actors: a.hp=0
        p.after_damage()
        p=store.resolve(p)
        assert(p and p.retry_used==(attempt==0) and store.journal.attempts==attempt+1)
        assert(p.actors[0].bag[1]==(7 if attempt==0 else 0))
        assert(p.actors.all(func(a):return a.hp==a.max_hp))
    print("PASS guardian then floor retry / three anchors ",size," bytes")

func parking():
    var server=preload("res://net/symbiosis_host.gd").new([],4826,false,"test-only-code",4,"normal")
    server.checkpoint()
    server.boundary.launched=true
    server.ids=[1,2,3,4]
    server.ready.fill(true)
    server.disconnected(1)
    var until=server.until
    server.disconnected(2)
    assert(until==server.until and not server.running())
    server.expire(until)
    assert(server.suspended)
    var epoch=str(server.epoch)
    for i in [3,2]:
        assert(not server.receive(i,["ok","wrong",epoch]))
        assert(server.receive(i,["ok",server.layout,epoch]))
        assert(server.receive(i,["continue",epoch]))
    assert(not server.suspended and server.party.seats()==[2,3])
    assert(not server.receive(2,["ok",server.layout,epoch]))
    for i in [2,3]:
        assert(server.receive(i,["ok",server.layout,str(server.epoch)]))
    for t in 240:
        for i in [2,3]:
            if (t+i)%37==0: continue
            var packet=server.Protocol.encode(server.epoch,t+1,{move=Vector2.RIGHT if i==3 else Vector2.LEFT}).split(" ")
            assert(server.receive(i,packet) and not server.receive(i,packet))
        server.advance()
    assert(server.party.tick==240 and server.dropped>400)
    print("PASS grace, unanimous parking, stale ACK, missing and duplicate frames")

func devices():
    var cast=[]
    for kind in Party.Run.KINDS:
        cast.append(JSON.parse_string(FileAccess.get_file_as_string("res://game/"+kind+"/pack.json")))
    for top in [false,true]:
        for n in [4826,4832]:
            var p=Party.new(cast,n,top)
            var g=p.actors[0]
            var c=g.cave
            var w=c.west
            p.bonds=[w.seal,1]
            for i in 2:
                p.equip(i)
                p.actors[i].action(KEY_E)
            clear_at(p,w.fork,c.doors[w.fork][w.shortcut.front()])
            p.step([{actions=[KEY_L if w.seal==2 else KEY_J]},{}])
            var flying=false
            for t in 110:
                if g.bolts:
                    flying=true
                    assert(p.WEST not in p.gates)
                p.step(IDLE)
            assert(p.WEST in p.gates and (w.seal==2 or flying))
            for room in w.shortcut: assert(room not in c.locks)
            if w.seal!=3: continue
            clear_at(p,w.fork,c.shrines[w.fork][0])
            for t in 90:
                p.step([{}, {jump=true,actions=[KEY_SPACE] if t in [0,14] else []}])
            assert(p.POD in p.gates)
            clear_at(p,w.fork,c.shrines[w.fork][1])
            var before=g.bag[3]
            p.step([{actions=[KEY_J]},{}])
            for t in 100: p.step(IDLE)
            assert(p.BLOOM in p.gates and g.bag[3]==before)
            assert(g.groves.step_at(w.fork)==g.groves.OPEN)
            clear_at(p,w.fork,g.groves.portal(g))
            p.step([USE,USE])
            assert(g.groves.inside)
            for a in p.actors: a.pos=g.groves.bloom(a)
            p.step([USE,USE])
            p.step([USE,USE])
            assert(g.groves.step_at(w.fork)==g.groves.CLAIMED and g.bag[3]==before+1)
    print("PASS Horn brace, Spore bolt drain and Wing + Spore bloom in both views")

func rescue_positions():
    for top in [false,true]:
        var p=Party.new([],4833,top)
        var g=p.actors[1]
        var c=g.cave
        var point=g.pos
        for x in range(12,int(c.rooms[0].end.x)-12,4):
            var at=Vector2(x,g.pos.y) if top else c.footing(0,x)
            if at.distance_to(g.pos)<65: continue
            if top:
                if not c.walkable(0,at) or c.pools[0].any(func(pool):return pool.rect.has_point(at)): continue
            elif not p.stable_footing(g,at): continue
            point=at
            break
        assert(point.distance_to(g.pos)>=65)
        g.pos=point
        g.hp=0
        p.after_damage()
        assert(g.mode=="down" and g.pos==point and p.nearby(0)==-1)
        p.actors[0].pos=point
        assert(p.nearby(0)==1)
        if top:
            g.safe_ground=point
            c.pools[0].append({rect=Rect2(point+Vector2(25,-5),Vector2(10,10))})
            g.pos=point+Vector2(30,0)
            assert(p.rescue_point(g)==point)
        else:
            g.pos=point-Vector2(0,14)
            assert(p.rescue_point(g).distance_to(point)<16)
            g.pos=Vector2(c.SPIKE_X+8,c.FLOOR_Y)
            assert(p.stable_footing(g,p.rescue_point(g)))
            assert(p.rescue_point(g)!=g.pos)
    print("PASS revive at the fight, safe footing for falls and pools")

func network_timing():
    var server=preload("res://net/symbiosis_host.gd").new([],4833,false,"test-only-code",2,"normal")
    var q=server.queued[0]
    for seq in range(1,13):
        var data={move=Vector2.RIGHT}
        if seq==9: data.actions=[KEY_SPACE]
        if seq==11: data.preview=2
        var fields=server.Protocol.encode(0,seq,data).split(" ")
        q.append(server.Protocol.decode(fields,0,seq-1))
    server.trim_backlog()
    assert(q.front().seq==9 and q.front().actions==[KEY_SPACE])
    q.pop_front()
    server.trim_backlog()
    assert(q.front().seq==11 and q.front().preview==2)
    var g=server.party.actors[0]
    var samples=preload("res://net/replica_motion.gd").new()
    var foe=g.active.front().duplicate()
    var start=foe.pos
    foe.flash=0
    foe.state="idle"
    g.elapsed=1.0
    g.active=[foe]
    samples.update(g,0,1,true)
    for tick in [3,6]:
        var next=foe.duplicate()
        next.pos=start+Vector2(tick*2,0)
        g.active=[next]
        g.elapsed=1.0+tick/60.0
        samples.update(g,tick,1,false)
        assert(next.walking and next.facing==1 and is_equal_approx(next.stride_start,1.0))
        for i in 3:
            if i: samples.update(g,tick,1,false)
            assert(samples.position_at(next,.5).is_equal_approx(start+Vector2((tick-3+i)*2+1,0)))
            assert(next.pos==start+Vector2(tick*2,0))
    samples.update(g,6,2,true)
    assert(samples.position_at(g.active[0],0)==g.active[0].pos)
    print("PASS input backlog preserves actions and continuous monster stride")

func campaign():
    var wire=Slot.Protocol
    for top in [false,true]:
        var p=Party.new([],4826,top)
        if top: p.enable_kinship()
        var store=Slot.new()
        var clone=Party.new([],4826,not top)
        var g=p.actors[0]
        assert(store.begin(p))
        clear_at(p,0,g.cave.shrines[0][0])
        p.step([{bond=[1,0,g.cave.boss_kind]},{bond=[1,0,9]}])
        assert(p.bonds[0] and p.bonds[1]==9)
        for depth in range(1,6):
            assert(g.depth==depth and not p.ended and not g.cleared)
            assert(g.cave.path.all(func(r):return r not in g.cave.locks))
            assert(g.cave.vault in g.cave.locks)
            for a in p.actors: a.enter_room(g.Cavern.BOSS)
            assert(store.capture(p))
            var retry=store.restore([],"guardian")
            assert(retry and retry.actors[0].depth==depth and not retry.actors[0].cleared)
            var f=g.active[0]
            for segment in f.stages:
                g.expose(f)
                g.hit(f,999,0)
            assert(f.has("heart")==(depth==5))
            if depth==5:
                g.monster(f,g.Combat.UNFURL)
                for segment in 2:
                    g.expose(f)
                    g.hit(f,999,0)
                f.combo=["Kiln"]
                g.start_tell(f)
                var hp=f.hp
                g.hit(f,10,0)
                assert(f.hits==1 and f.hp==hp and not f.stun)
                p.actors[1].hit(f,10,0)
                assert(f.state=="open" and f.stun>2 and f.hp==hp)
                g.hit(f,999,0)
            assert(g.cleared and not p.ended and not g.finale)
            var prize=p.essence(g)
            assert(prize and prize not in p.owners())
            for a in p.actors:
                a.pos=g.cave.shrines[g.checkpoint][0]
                a.door_cooldown=0
            assert(not p.allocate([{bond=[depth+1,p.offer,prize]},{}]))
            assert(not p.can_preview(0) and not p.at_essence(g))
            for a in p.actors: a.pos=p.crystal_point(a)
            p.step([USE,USE])
            assert(g.body()==prize and not p.gate_ready(g))
            g.action(KEY_E)
            assert(p.rewards[depth]==[0,prize] and not p.essence(g))
            assert(g.rotation.size()==depth+2 and p.actors[1].rotation==[0,9])
            assert(not p.allocate([{},{bond=[100,p.offer,prize]}]))
            for id in g.rotation.slice(1):
                g.action(KEY_E)
                assert(g.body()==id and g.hp==g.max_hp)
                g.hp-=1
            assert(store.capture(p))
            var saved=store.restore([])
            assert(saved and saved.actors[0].rotation==g.rotation and saved.actors[0].body()==prize)
            var rewind=store.restore([],"floor")
            assert(rewind and rewind.actors[0].depth==depth and rewind.rewards==p.rewards)
            assert(wire.restore(clone,bytes_to_var(var_to_bytes(wire.snapshot(p)))))
            assert(wire.layout(clone)==wire.layout(p) and clone.actors[0].body()==prize)
            for a in [g,clone.actors[0],saved.actors[0]]:
                a.action(KEY_E)
                for id in a.rotation.slice(1):
                    a.action(KEY_E)
                    assert(a.body()==id and a.hp==a.max_hp-1)
                a.action(KEY_E)
                assert(a.form==0)
            for a in p.actors: a.pos=g.cave.gate
            p.step([USE,USE])
            assert(not p.proposal and g.depth==depth and not p.ended)
            for id in g.rotation.slice(1):
                g.action(KEY_E)
                assert(p.gate_ready(g)==(id==prize))
            p.step([USE,USE])
            g.action(KEY_E)
            if depth<5:
                assert(store.capture(p) and not store.anchors.has("guardian"))
                assert(wire.restore(clone,bytes_to_var(var_to_bytes(wire.snapshot(p)))))
                assert(wire.layout(clone)==wire.layout(p))
        assert(p.ended and p.outcome=="victory" and store.resolve(p) and store.journal.guardians==5)
    print("PASS five floors, one claim per guardian, multi-body health, cold restore and shared Kiln")

func parked_crystal():
    var p=Party.new([],4826,false)
    var g=p.actors[0]
    var other=p.actors[1]
    clear_at(p,g.Cavern.BOSS,p.crystal_point(g))
    g.cleared=true
    p.step([USE,{}])
    var id=g.body()
    assert(id and not p.essence(g))
    p.present[0]=false
    assert(p.essence(other)==id)
    p.step([{},USE])
    p.present[0]=true
    assert(p.rewards[1]==[1,id] and other.body()==id and g.rotation==[0] and g.body()==0)
    for a in p.actors: a.pos=g.cave.gate
    p.step([USE,{}])
    assert(p.proposal)
    p.step([{}, {actions=[KEY_E,KEY_ENTER]}])
    assert(not p.proposal and not p.gate_ready(g) and g.depth==1)
    print("PASS gold crystal reclaim and gate revalidation")
