extends "res://game/party.gd"

# Only the private recipe uses these mechanisms. Gate IDs are scoped by
# (recipe, seed, floor), independent of the current projection and visitors.
const WEST="west/shortcut"
var gates={}
var airborne={}
var landed={}

var present=[]
var helping=[]
var difficulty="normal"
var proposal={}
var deadline=0
var outcome=""
var encounter=[]
var retry_used=false

const RECIPE="symbiosis-1"
const PRESS="entrance/press"
const POD="fork/pod"
const BLOOM="fork/bloom"
var ratchet=[]
var pending_gate={}
var flapped={}

func at_press(g):
    return g.depth==1 and PRESS not in gates and g.checkpoint==0 and g.near_door()==g.cave.path[1] and g.room_clear()

func open_gate(id,i):
    if id in gates: return
    gates[id]=i
    revision+=1
    cancel()
    var g=actors[i]
    rebuild(g.cave)
    rebuild(g.other_cave)
    if id==BLOOM:
        # Optional second solution to the fork's weight puzzle. Both paths
        # lead to the same OPEN -> CLAIMED edge and one party payout.
        var r=g.cave.west.fork
        if g.groves.step_at(r)<g.groves.OPEN:
            g.groves.state[g.groves.sites[r].id]=g.groves.OPEN
    for j in seats():
        var a=actors[j]
        if id==WEST: a.bag[g.cave.west.seal]+=1
        var hint={WEST:"opened west / Gather",PRESS:"raised press / Gather",POD:"released pod / Spore fire at second shrine",BLOOM:"opened the fork grove / Find the bloom"}
        a.tell("P%d "%(i+1)+hint[id],2)

func devices(inputs):
    for i in seats(true):
        var g=actors[i]
        var w=g.cave.west
        var genuine=g.mode=="play" and g.hurt<=0 and g.room_clear() and not g.groves.inside and not g.skills.echo
        if genuine and at_press(g) and g.ground and nearby(i)<0:
            if g.form==0 and inputs[i].get("use",false): ratchet[i]+=1
            else: ratchet[i]=0
            if ratchet[i]>=90 or (g.form==2 and g.guard>0): pending_gate[PRESS]=i
        else: ratchet[i]=0
        if not genuine or g.checkpoint not in [w.fork,w.spring]: continue
        if g.form==1 and g.top and g.skills.lifted and g.near_door() in w.shortcut: flapped[i]=true
        if i in flapped and (g.form!=1 or g.near_door() not in w.shortcut): flapped.erase(i)
        if g.form==1 and g.checkpoint==w.fork and (g.jumped==2 or g.skills.lifted):
            if g.pos.distance_to(g.cave.shrines[w.fork][0])<96: pending_gate[POD]=i
        if g.form==3 and g.checkpoint==w.fork and POD in gates and g.shrine_index()==1 and "cast" in g.struck and g.strike>=0:
            pending_gate[BLOOM]=i
        if g.crossing_ready and g.form==w.seal and g.form in [2,3]:
            pending_gate[WEST]=i
            g.crossing_ready=false
    if actors[0].bolts: return
    # Commit only after projectiles launched by any actor this tick drain.
    for id in pending_gate: open_gate(id,pending_gate[id])
    pending_gate.clear()

var bonds=[]
# Each floor grants one extra body to the first player who binds it.
var rewards={}
var offer=0
var receipts=[]
var previews=[]

func at_crystal(g):
    return g.hp>0 and g.mode=="play" and not g.groves.inside and g.room_clear() and g.shrine_index()>=0 and not g.bolts

func owners():
    var taken=bonds.duplicate()
    for claim in rewards.values(): taken.append(claim[1])
    return taken

func guardian_room(g):
    return g.checkpoint==Run.Cavern.BOSS and g.cleared

func essence(g):
    if not guardian_room(g): return 0
    if rewards.has(g.depth):
        var claim=rewards[g.depth]
        return 0 if present[claim[0]] else claim[1]
    var first=g.cave.boss_kind if g.depth<=3 else Run.MOONVEIL if g.depth==4 else Run.BRIAR_BOAR
    var taken=owners()
    # Prefer an unclaimed relative. A full family leaves another free body.
    for offset in 3:
        for variant in 3:
            var id=1+(first-1+variant*3+offset)%9
            if id not in taken: return id
    return 0

func can_preview(i):
    var g=actors[i]
    return not guardian_room(g) and not bonds[i] and at_crystal(g)

func crystal_point(g):
    return g.cave.gate-Vector2(92,0)

func at_essence(g):
    return guardian_room(g) and g.hp>0 and g.mode=="play" and not g.groves.inside and g.recovery_time<=0 \
        and g.pos.distance_to(crystal_point(g))<27 and essence(g)>0

func gate_ready(g):
    if not guardian_room(g) or not rewards.has(g.depth): return false
    var claim=rewards[g.depth]
    var owner=actors[claim[0]]
    return present[claim[0]] and owner.hp>0 and owner.mode=="play" and owner.body()==claim[1] \
        and owner.pos.distance_to(g.cave.gate)<34

func bind_essence(inputs):
    if not guardian_room(actors[0]): return false
    for i in seats(true):
        var g=actors[i]
        if KEY_ENTER not in inputs[i].get("actions",[]) or not at_essence(g) or nearby(i)>=0: continue
        var id=essence(g)
        # A parked owner can't reach the gate. Return the same body to
        # the crystal until another player takes it, without duplicating it.
        if rewards.has(g.depth):
            var old=rewards[g.depth][0]
            var a=actors[old]
            if a.body()==id: a.change_form(0)
            rewards.erase(g.depth)
            equip(old)
        rewards[g.depth]=[i,id]
        equip(i)
        g.change_form((id-1)%3+1,id)
        offer+=1
        revision+=1
        cancel()
        return true
    return false

func rotation_for(i):
    var ids=[0]
    if bonds[i]: ids.append(bonds[i])
    for claim in rewards.values():
        if claim[0]==i: ids.append(claim[1])
    return ids

func equip(i):
    var g=actors[i]
    g.rotation=rotation_for(i)
    g.forms=[0]
    var previous=g.variants
    g.variants=0
    for id in g.rotation:
        if not id: continue
        var family=(id-1)%3+1
        if family in g.forms: continue
        g.forms.append(family)
        var selected=Run.body_id(family,previous)
        g.variants|=Run.variant_for(selected if selected in g.rotation else id)
    if g.form not in g.forms: g.form=0
    while g.reserves.size()<Run.FORMS.size(): g.reserves.append(-1)

func allocate(inputs):
    # All requests observe one offer. Iterate stable seats rather than
    # packets, so unrelated choices can win in the same revision.
    var changed=false
    for i in seats():
        var request=inputs[i].get("bond",[])
        if request.size()!=3: continue
        var id=request[0]
        if id<=receipts[i][0]: continue
        var body=request[2]
        var g=actors[i]
        var result="Offer changed"
        if guardian_room(g) or not at_crystal(g): result="Return to a clear crystal"
        elif request[1]==offer and body in range(1,Run.FORMS.size()):
            if bonds[i]: result="Already bonded"
            elif body in owners(): result="Reserved / Choose again"
            else:
                bonds[i]=body
                equip(i)
                g.skills.reset()
                previews[i]=0
                result=Run.FORMS[body]+" bound / {form} Cycle"
                changed=true
        receipts[i]=[id,result]
        g.tell(result,2.0)
    if changed:
        offer+=1
        revision+=1
        cancel()
    return changed

func _init(cast,number,top,count=2,level="normal"):
    assert(count in [1,2,3,4] and level in ["easy","normal","hard"])
    super(cast,number,top,IDs.GROVES,count)
    recipe=RECIPE
    actors[0].world.symbiosis=true
    difficulty=level
    for a in [present,ready,votes,rescue,helping]: a.resize(count)
    for i in count:
        ratchet.append(0)
        bonds.append(0)
        equip(i)
        previews.append(0)
        receipts.append([0,""])
    present.fill(true)
    reset_inputs()

func reset_inputs():
    cancel()
    votes.fill(false)
    paused=false
    ratchet.fill(0)
    rescue.fill(0)
    helping.fill(-1)
    for g in actors:
        g.buffer=0
        g.attack_buffer=0
        g.dash_buffer=0
        g.cut_buffer=0
        g.sprinting=false

func cancel():
    proposal={}
    ready.fill(-1)

func seats(living=false):
    var result=[]
    for i in actors.size():
        if present[i] and (not living or actors[i].hp>0): result.append(i)
    return result

func credit_others(foe,scorer):
    for i in seats():
        if i==scorer: continue
        if foe.has("heart"): actors[i].share_shatter(actors[scorer])
        actors[i].grant_credit(foe)

func site_changed(seat):
    revision+=1
    var g=actors[seat]
    for i in seats():
        if seat==i: continue
        var a=actors[i]
        if g.groves.step_at(g.checkpoint)==g.groves.CLAIMED:
            for part in [1,2,3]: a.bag[part]+=1
            if a.hp>0: a.rest()
        a.room_entered.emit()

func simulate(frames):
    var living=seats(true)
    if not living: return
    var g=actors[living[0]]
    if not encounter and not g.room_clear():
        encounter=seats()
        for f in g.active:
            if (f.boss or f.has("rival")) and not f.has("scaled"):
                f.scaled=encounter.size()
                f.max_hp=roundi(f.max_hp*(1+.7*(f.scaled-1)))
                f.hp=f.max_hp
    var mask=present.duplicate()
    for i in seats(): mask[i]=actors[i].hp>0
    g.world.tick(actors,frames,DT,mask)

func pad(c):
    var w=c.west
    var r=w.fork
    var graph=c.routes[r]
    # The launch shelf can itself be another portal or a shrine. In that
    # case restore the unused lower portal from before compose_routes.
    var point=graph.wing_launch
    for other in c.shrines[r]+c.doors[r].values()+[graph.side[graph.reward]]:
        if point.distance_to(other)<54 and other!=c.doors[r][w.shortcut.front()]:
            return graph.side[graph.portals[c.links[r].find(w.shortcut.front())]]
    return point

func rebuild(c):
    if not c: return
    # Prior guardians open the mandatory seals for the entire party.
    if c.stage>1:
        for room in c.path: c.locks.erase(room)
    if WEST not in gates: return
    var w=c.west
    for room in w.shortcut: c.locks.erase(room)
    if c.top:
        # Drain the approach on both banks, including the return route.
        for r in [w.fork,w.spring]: c.pools[r]=[]
        return
    if w.fork not in c.routes: return
    var r=w.fork
    var start=c.routes[r].wing_launch
    var end=c.ridges[r].roost.position+Vector2(48,0)
    if w.seal==1: c.doors[r][w.shortcut.front()]=pad(c)
    for i in [1,2]:
        var step=Rect2(start.lerp(end,i/3.0)-Vector2(28,0),Vector2(56,24))
        if step not in c.terraces[r]: c.terraces[r].append(step)

func watch_flight(i):
    var g=actors[i]
    var w=g.cave.west
    if g.mode!="play" or g.form!=1 or g.skills.echo or g.top or g.checkpoint!=w.fork or w.seal!=1 or WEST in gates:
        airborne.erase(i)
        landed.erase(i)
        return
    if g.jumped==2: airborne[i]=true
    if g.ground:
        if g.near_door()!=w.shortcut.front(): landed.erase(i)
        elif airborne.has(i): landed[i]=true
        airborne.erase(i)

func pull(i):
    var g=actors[i]
    if WEST in gates or WEST in pending_gate or g.hp<=0 or not g.room_clear() or g.bolts or g.hurt>0: return false
    if g.form!=1 or g.skills.echo or not g.ground or g.cave.west.seal!=1: return false
    if g.near_door() not in g.cave.west.shortcut: return false
    if g.top:
        if i not in flapped: return false
    elif i not in landed: return false
    pending_gate[WEST]=i
    return true

func destination(g):
    var to=super.destination(g)
    if to==FLOOR_EXIT and not gate_ready(g): return -1
    if to in g.cave.west.shortcut and WEST not in gates: return -1
    if at_press(g): return -1
    return to

func target(g):
    var at=destination(g)
    if at<0 or g.hurt>0: return {}
    var kind="door"
    var site=at
    var cost=0
    var down=seats().filter(func(i): return actors[i].hp<=0)
    if down and not g.room_clear(): return {}
    if at==GROVE: kind="return" if g.groves.inside else "grove"
    elif at>=CRYSTAL:
        kind="shrine"
        site=at-CRYSTAL
        if not g.shift_ready(site): return {}
    elif at==FLOOR_EXIT: kind="finish" if g.depth==Run.LAST_FLOOR else "descend"
    else:
        if g.sealed(at): return {}
        var need=g.cave.locks.get(at,-1)
        if at not in g.visited and need>0 and not seats(true).any(func(i):
                return actors[i].form==need and actors[i].near_door()==at):
            if at!=g.cave.vault or not g.market.keys: return {}
            cost=1
    return {room=g.checkpoint,top=g.top,inside=g.groves.inside,kind=kind,site=site,
        to=at,epoch=transitions,revision=revision,cost=cost,carry=down,roster=seats()}

func consent(i,carry):
    var t=target(actors[i])
    if not t: return
    if not proposal:
        if t.carry and not carry:
            actors[i].tell("Carry the fallen before leaving")
            return
        proposal=t
        deadline=tick+900
    if proposal!=t: return
    ready[i]=-1 if ready[i]>=0 else t.to
    if ready.max()<0: cancel()

func descend():
    var leader=actors[0]
    leader.depth+=1
    leader.load_floor()
    gates.clear()
    pending_gate.clear()
    encounter=[]
    retry_used=false
    offer+=1
    rebuild(leader.cave)
    for a in actors:
        a.mode="play"
        if a!=leader:
            a.depth=leader.depth
            a.groves=leader.groves
            a.rest()
            a.cooldown=0
            a.ability_cd=0
            a.position_in_room(0,false)
        a.tell("Floor %d / %d"%[a.depth,Run.LAST_FLOOR],2)

func gather():
    if not proposal: return false
    var live=seats(true)
    if not live or tick>=deadline or proposal.roster!=seats() or revision!=proposal.revision:
        cancel()
        return false
    for i in live:
        if ready[i]>=0 and target(actors[i])!=proposal: ready[i]=-1
    if ready.max()<0:
        cancel()
        return false
    if not live.all(func(i):return ready[i]>=0): return false
    var g=actors[live.front()]
    if g.bolts: return false
    var t=proposal
    match t.kind:
        "descend":
            descend()
            g=actors[0]
        "finish":
            ended=true
            outcome="victory"
            for a in actors: a.mode="won"
        "grove","return":
            g.groves.toggle_space(g)
            for a in actors: g.groves.arrive(a)
        "shrine":
            g.shift_at(t.site)
            rebuild(g.cave)
            for a in actors:
                if a==g: continue
                a.top=g.top
                a.pos=g.pos
                a.finish_shift()
        "door":
            if t.cost: g.market.keys-=1
            g.enter_room(t.to)
            encounter=[]
            for a in actors:
                if a!=g: a.position_in_room(t.to,false)
    for a in actors:
        # Actors are non-solid. Keep an exact shared landing on narrow
        # shelves and amber islands where lateral offsets can hit rock.
        a.pos=g.pos
        a.bank=g.pos
        a.safe_ground=g.pos
        a.skills.reset()
        a.market.reset_room()
        a.crossing_ready=false
        a.door_cooldown=Run.DOOR_COOLDOWN
        neutralize(a)
    previews.fill(0)
    transitions+=1
    reset_inputs()
    flapped.clear()
    airborne.clear()
    landed.clear()
    return true

func neutralize(g):
    g.speed=Vector2.ZERO
    g.recoil=Vector2.ZERO
    g.ground=true
    g.jump_time=-1
    g.crossing_ready=false
    g.strike=-1
    for k in ["guard","hop","dash","dive","recovery_time","jumped","attack_buffer","buffer","dash_buffer","cut_buffer","hit_pause","hurt","stagger"]:
        g.set(k,0)

func after_damage():
    for i in seats():
        var g=actors[i]
        if g.hp<=0 and g.mode!="down":
            g.mode="down"
            g.pos=rescue_point(g)
            neutralize(g)
            cancel()
            votes[i]=false
    if not seats(): return
    if not seats(true):
        reset_inputs()
        ended=true
        outcome="defeat" if difficulty=="hard" else "checkpoint" if difficulty=="easy" else "floor"
        if difficulty=="normal" and not retry_used and actors[0].checkpoint==Run.Cavern.BOSS:
            outcome="guardian"
        return
    if difficulty=="easy" and actors[0].defeated():
        for i in seats():
            if actors[i].hp<=0: revive(i)

func revive(i):
    var g=actors[i]
    g.mode="play"
    g.hp=2
    g.invincible=1.4
    g.tell("Back up")
    cancel()

func nearby(i):
    var best=-1
    var distance=RANGE
    for j in seats():
        if actors[j].mode!="down": continue
        var d=actors[j].pos.distance_to(actors[i].pos)
        if d<distance or (best<0 and d==distance):
            best=j
            distance=d
    return best

func step(inputs):
    if ended or not seats(): return
    after_damage()
    if ended: return
    for i in seats(true):
        if KEY_P in inputs[i].get("actions",[]):
            if paused:
                reset_inputs()
                return
            votes[i]=not votes[i]
    paused=seats(true).all(func(i):return votes[i])
    if paused: return
    tick+=1
    if bind_essence(inputs) or allocate(inputs): return
    var frames=[]
    var start=revision
    var aided=[]
    for i in actors.size():
        var g=actors[i]
        frames.append(Run.Frame.new())
        if not present[i]: continue
        if g.hp<=0:
            downed_tick(i,inputs[i])
            continue
        watch_flight(i)
        var data=inputs[i]
        if data.has("preview") and can_preview(i):
            previews[i]=data.preview
            if data.preview: g.skills.echo=(data.preview-1)%3+1
            else: g.skills.reset()
        var aid=nearby(i)
        var held=data.get("use",false) and g.mode=="play" and g.hurt<=0
        if not held or aid!=helping[i] or aid in aided:
            rescue[i]=0
            helping[i]=-1
        if held and aid>=0 and aid not in aided:
            aided.append(aid)
            helping[i]=aid
            ready[i]=-1
            continue
        for key in data.get("actions",[]):
            if key==KEY_P: continue
            if key==KEY_ENTER and g.mode=="play":
                if aid>=0 or revision!=start: continue
                if pull(i): continue
                if g.groves.inside and destination(g)!=GROVE: g.groves.use(g)
                elif g.market.near(g): g.mode="shop"
                elif Run.Lanterns.near(g): Run.Lanterns.begin(g)
                else: consent(i,false)
            elif key!=KEY_X or g.world.kin or g.room_clear(): g.action(key)
        if data.get("carry",false) and KEY_ENTER not in data.get("actions",[]): consent(i,true)
        frames[i]=Run.Frame.new(data.get("move",Vector2.ZERO),data.get("attack",false),
            data.get("jump",false),data.get("dash",false))
    simulate(frames)
    after_damage()
    if ended: return
    for i in seats():
        if helping[i]<0: continue
        var g=actors[i]
        if g.hp<=0 or g.hurt>0 or nearby(i)!=helping[i]:
            helping[i]=-1
            rescue[i]=0
            continue
        rescue[i]+=1
        if rescue[i]==REVIVE:
            revive(helping[i])
            helping[i]=-1
            rescue[i]=0
    devices(inputs)
    gather()
