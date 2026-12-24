extends RefCounted

# Host -> player uses plain variants over an authenticated channel. Never
# decode variants from players. Player -> host is a tiny ASCII grammar.
const BUILD="ml-duo-2"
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
    "door_cooldown","deaths","flashes","drops","sparks"]
const MARKET=["keys","charges","upgrades","selected","upgrading","_remaining","_spell",
    "_kind","_power","_swings","_cuts","_radius","_center","_slashes"]
const SHARED=["summit_loot","wing_loot","visited","spike_reward","awake","trial",
    "trial_time","blocked_hit","hazard_clock","cleared"]
const PARTY=["tick","transitions","ready","rescue","votes","paused","ended"]

static func layout(g):
    var c=g.cave
    var r=g.checkpoint
    return var_to_bytes([BUILD,g.world_seed,g.depth,g.top,r,c.grid,c.links,c.locks,
        c.rooms[r],c.doors[r],c.shrines[r],c.pools[r],c.cells[r],c.ladders[r],c.terraces[r],
        c.traps.get(r),c.banks.get(r),c.ridges.get(r),c.gallery,c.gate]).hex_encode().sha256_text()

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
    for actor in p.actors: seats.append([fields(actor,ACTOR),fields(actor.market,MARKET)])
    return [fields(p,PARTY),fields(g.world,SHARED),seats,g.active,shots,g.cave.food[g.checkpoint]]

# Only the server runs combat. Display replicas need the current room,
# not all inactive combatants or the host RNG.
static func restore(p,state):
    apply_fields(p,PARTY,state[0])
    var g=p.actors[0]
    apply_fields(g.world,SHARED,state[1])
    for i in 2:
        var actor=p.actors[i]
        apply_fields(actor,ACTOR,state[2][i][0])
        apply_fields(actor.market,MARKET,state[2][i][1])
    if g.cave.stage!=g.depth or g.cave.top!=g.top:
        g.cave=g.Cavern.new(g.world_seed,g.depth,g.top)
    g.active=state[3]
    g.bolts=state[4]
    for b in g.bolts: b.owner=g.active[b.owner] if b.owner>=0 else null
    g.cave.food[g.checkpoint]=state[5]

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
