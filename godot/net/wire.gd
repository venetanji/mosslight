extends RefCounted

# Host -> player uses plain variants over an authenticated channel. Never
# decode variants from players. Player -> host is a tiny ASCII grammar.
# The clients must draw the host’s full charge lane and moving Eclipse beams.
const PROTOCOL="ml-duo-11"
const BUILD="ml-duo-4"
const GROVE_BUILD="ml-duo-3"
const SKILLS=["echo","lifted","pad","lifetime","boosting","float_time","training"]
const PREVIOUS="ml-duo-2"
const IDs=preload("res://game/floor_ids.gd")
const Groves=preload("res://game/groves.gd")
const BUTTONS=[KEY_SPACE,KEY_SHIFT,KEY_J,KEY_L,KEY_ENTER,KEY_X,KEY_Q,KEY_E,
    KEY_K,KEY_F,KEY_V,KEY_P,KEY_1,KEY_2,KEY_3,KEY_4]
const HELD=["attack","jump","dash","use"]
const ACTOR=[
    "depth","top","checkpoint","mode","finale","hp","max_hp","xp","level","bag",
    "gear","weapon","forge_page","forms","form","pos","speed","face","aim","ground",
    "shift_cd","wall","last_wall","wall_grace","kick","safe_ground","recovery_time",
    "release_dash","held_direction","poison","bank","coyote","buffer","jumped","jump_time",
    "released","pogo_lock","impact_time","impact_point","cut_buffer","dash_buffer","hop",
    "pool_grace","pool_edge","dash","sprinting","dash_dir","recharge","strike","rising_cut",
    "elapsed","invincible","dodge_time","stagger","hurt","last_hit","hit_caption_time",
    "notice","notice_part","timeout","recoil","hit_pause","phase","moving","attack_buffer",
    "cooldown","recovery","ability_cd","guard","dash_window","dive","dive_dir","vaults",
    "door_cooldown","deaths","flashes","drops","sparks","crossing_ready","page"]
const MARKET=["keys","charges","upgrades","selected","upgrading","_remaining","_spell",
    "_kind","_power","_swings","_cuts","_radius","_center","_slashes","_caster"]
const SHARED=["summit_loot","wing_loot","visited","spike_reward","awake","trial",
    "trial_time","blocked_hit","hazard_clock","cleared","lights"]
const PARTY=["tick","transitions","ready","rescue","votes","paused","ended"]

static func recipe(g):
    return IDs.version(g.legacy,g.composed,g.regional,g.districts,g.interactive)

static func room_id(g):
    var point=g.cave.grid[g.checkpoint]
    return "r%d.%d"%[point.x,point.y]

static func layout(g,previous=false,build=BUILD):
    var c=g.cave
    var r=g.checkpoint
    # Pushing stone mutates dictionary insertion order. Hash cell positions
    # canonically so late joiners can rebuild directly at the current step.
    var cells=c.cells[r]
    if g.groves and g.groves.inside:
        cells=cells.keys()
        cells.sort()
    var data=[PREVIOUS if previous else build,g.world_seed,g.depth,g.top,r,c.grid,c.links,c.locks,
        c.rooms[r],c.doors[r],c.shrines[r],c.pools[r],cells,c.ladders[r],c.terraces[r],
        c.traps.get(r),c.banks.get(r),c.ridges.get(r),c.gallery,c.gate]
    if not previous:
        data.append([recipe(g),room_id(g),g.groves.sites if g.groves else {},
            g.groves.pattern if g.groves else [],g.groves.state if g.groves else {}])
    return var_to_bytes(data).hex_encode().sha256_text()

static func fields(source,names):
    var out=[]
    for k in names: out.append(source.get(k))
    return out

static func apply_fields(target,names,values):
    assert(values.size()==names.size())
    for i in names.size(): target.set(names[i],values[i])

static func snapshot(p):
    var g=p.actors[0]
    var shots=[]
    for b in g.bolts:
        var shot=b.duplicate()
        shot.erase("struck")
        shot.owner=g.active.find(b.owner)
        shots.append(shot)
    var seats=[]
    for actor in p.actors: seats.append([fields(actor,ACTOR),fields(actor.market,MARKET),fields(actor.skills,SKILLS)])
    var sites=[p.recipe,room_id(g),g.groves!=null and g.groves.inside,
        g.groves.state if g.groves else {},p.revision,g.groves!=null and g.groves.in_flight]
    return [fields(p,PARTY),fields(g.world,SHARED),seats,g.active,shots,g.cave.food[g.checkpoint],sites]

static func upgrade_readers(state,shared_keys=false):
    # Old checkpoints predate the per-seat page and shared quest marks.
    if not state is Array or state.size()<3 or not state[1] is Array or not state[2] is Array: return
    for seat in state[2]:
        if not seat is Array or seat.size()!=3: continue
        if seat[1] is Array and seat[1].size()==MARKET.size()-1-int(shared_keys):
            seat[1].append(-1)
        if seat[2] is Array and seat[2].size()==SKILLS.size()-1:
            seat[2].append([])
    if state[1].size()!=SHARED.size()-1: return
    state[1].append(0)
    for seat in state[2]:
        if seat is Array and seat and seat[0] is Array and seat[0].size()==ACTOR.size()-1: seat[0].append(0)

# Only the server runs combat. Display replicas need the current room,
# not all inactive combatants or the host RNG.
static func restore(p,state):
    if not state is Array or state.size()!=7: return false
    var sites=state[6]
    if not sites is Array or sites.size() not in [5,6] or sites[0]!=p.recipe: return false
    if sites.size()==6 and not sites[5] is bool: return false
    var g=p.actors[0]
    var previous_room=g.checkpoint
    var was_inside=g.groves!=null and g.groves.inside
    if was_inside and not sites[2]: g.groves.toggle_space(g)
    apply_fields(p,PARTY,state[0])
    if not state[1] is Array or state[1].size()!=SHARED.size(): return false
    if not state[1][-1] is int or state[1][-1]<0 or state[1][-1]>=g.Lanterns.LIMIT: return false
    apply_fields(g.world,SHARED,state[1])
    if not state[2] is Array or state[2].size()!=p.actors.size(): return false
    for i in p.actors.size():
        var actor=p.actors[i]
        if state[2][i].size()!=3 or state[2][i][2].size()!=SKILLS.size(): return false
        if not actor.FormSkills.valid_training(state[2][i][2][-1]): return false
        apply_fields(actor.skills,SKILLS,state[2][i][2])
        if not state[2][i][0] is Array or state[2][i][0].size()!=ACTOR.size(): return false
        if state[2][i][0][-1] not in range(-3,3): return false
        apply_fields(actor,ACTOR,state[2][i][0])
        var market=state[2][i][1]
        if not market is Array or market.size()!=MARKET.size() or market[-1] not in range(-1,actor.FORMS.size()): return false
        apply_fields(actor.market,MARKET,market)
    if g.checkpoint!=previous_room: g.market.stall.spot=null
    if g.cave.stage!=g.depth or g.cave.top!=g.top:
        g.cave=g.Cavern.new(g.world_seed,g.depth,g.top,false,g.regional,g.districts)
        if g.composed: g.cave.compose_routes(g.world_seed)
        if g.districts: g.Ecology.populate(g.cave)
        if g.interactive:
            g.groves=Groves.new(g.cave,g.world_seed)
            for actor in p.actors: actor.groves=g.groves
        g.market.stall.spot=null
    if g.checkpoint<0 or g.checkpoint>=g.cave.grid.size() or room_id(g)!=sites[1]: return false
    if g.groves:
        if not g.groves.valid(sites[3]): return false
        var changed=g.groves.state!=sites[3]
        g.groves.state=sites[3]
        if sites[2]:
            if g.checkpoint not in g.groves.sites: return false
            if not g.groves.inside: g.groves.toggle_space(g)
            elif changed:
                g.groves.changed_at=g.groves.clock(g)
                g.groves.build(g)
        g.groves.in_flight=sites.size()==6 and sites[5]
        if g.groves.in_flight and (not sites[2] or g.groves.sites[g.checkpoint].kind!=Groves.ORE \
                or g.groves.state[g.groves.sites[g.checkpoint].id]!=1): return false
    elif sites[2] or sites[3]!={} or (sites.size()==6 and sites[5]): return false
    p.revision=sites[4]
    g.active=state[3]
    g.bolts=state[4]
    for b in g.bolts: b.owner=g.active[b.owner] if b.owner>=0 else null
    g.cave.food[g.checkpoint]=state[5]
    return true

static func encode(epoch,seq,data):
    var move=data.get("move",Vector2.ZERO).limit_length()
    var mask=0
    for i in HELD.size():
        if data.get(HELD[i],false): mask|=1<<i
    var edges=0
    for key in data.get("actions",[]):
        if key in BUTTONS: edges|=1<<BUTTONS.find(key)
    return "i %d %d %d %d %d %d"%[epoch,seq,roundi(move.x*100),roundi(move.y*100),mask,edges]

static func decode(parts,epoch,prev):
    if parts.size()!=7 or parts[0]!="i": return {}
    for i in range(1,7):
        if parts[i].length()>9 or not parts[i].is_valid_int(): return {}
    var seq=int(parts[2])
    if int(parts[1])!=epoch or seq<=prev or seq>prev+180: return {}
    var x=int(parts[3])
    var y=int(parts[4])
    var mask=int(parts[5])
    var edges=int(parts[6])
    if absi(x)>100 or absi(y)>100 or mask<0 or mask>15 or edges<0 or edges>65535: return {}
    var frame={move=Vector2(x,y).limit_length(100)/100,actions=[],seq=seq}
    for i in HELD.size(): frame[HELD[i]]=bool(mask & (1<<i))
    for i in BUTTONS.size():
        if edges & (1<<i): frame.actions.append(BUTTONS[i])
    return frame
