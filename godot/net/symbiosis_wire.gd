extends RefCounted

const Wire=preload("res://net/wire.gd")
const Party=preload("res://game/symbiosis.gd")
# Five floors and per-seat guardian rewards.
const BUILD="ml-symbiosis-10"
const LAYOUT="ml-symbiosis-1"
const PUBLIC=["present","bonds","offer","receipts","previews","gates","encounter","proposal",
    "deadline","helping","ratchet","outcome","retry_used","difficulty","rewards"]
const MAX_BYTES=131072

static func build():
    return BUILD+"-kin" if "--kin" in OS.get_cmdline_user_args() else BUILD

static func layout(p):
    var g=p.actors[0]
    var c=g.cave
    var w=c.west
    var manifest=[LAYOUT,p.recipe,p.actors.size(),p.difficulty,c.path[1],w.fork,w.shortcut,w.seal,
        p.gates,Wire.layout(g,false,LAYOUT)]
    return var_to_bytes(manifest).hex_encode().sha256_text()

static func snapshot(p):
    var state=Wire.snapshot(p)
    for i in p.actors.size():
        state[2][i][1].pop_front()
        state[2][i][0].append(p.actors[i].variants)
    var extra=[p.actors[0].market.keys,Wire.fields(p,PUBLIC),
        p.actors.map(func(a): return a.reserves),p.actors[0].world.kin]
    state.append(extra)
    return state

static func valid_claims(bonds,rewards,depth):
    if not rewards is Dictionary: return false
    var taken=[]
    for id in bonds:
        if not id is int or id not in range(Party.Run.FORMS.size()) or id in taken: return false
        if id: taken.append(id)
    for floor_id in rewards:
        var c=rewards[floor_id]
        if not floor_id is int or floor_id<1 or floor_id>depth: return false
        if not c is Array or c.size()!=2 or c[0] not in range(bonds.size()): return false
        if c[1] not in range(1,Party.Run.FORMS.size()) or c[1] in taken: return false
        taken.append(c[1])
    return true

static func restore(p,state):
    if not state is Array or state.size()!=8 or not state[7] is Array or state[7].size() not in [2,3,4]: return false
    var extra=state.pop_back()
    var n=p.actors.size()
    if not extra[1] is Array: return false
    var legacy=extra[1].size()==PUBLIC.size()-1
    if legacy:
        if extra.size()==4: return false
        extra[1].append({})
    elif extra.size()!=4 or not extra[3] is bool: return false
    var kin=extra.size()==3 if legacy else extra[3]
    if not legacy or kin:
        if not extra[2] is Array or extra[2].size()!=n: return false
        for reserve in extra[2]:
            if not reserve is Array or reserve.size()!=(4 if legacy else Party.Run.FORMS.size()): return false
            for hp in reserve:
                if not hp is int or hp==0 or hp< -1 or hp>100: return false
    if not extra[0] is int or extra[1].size()!=PUBLIC.size(): return false
    for i in [0,1,3,4,9,10]:
        if not extra[1][i] is Array or extra[1][i].size()!=n: return false
    if extra[1][-2]!=p.difficulty or not extra[1][5] is Dictionary: return false
    if not state[2] is Array or state[2].size()!=n: return false
    if not state[0] is Array or state[0].size()!=Wire.PARTY.size(): return false
    if not state[1] is Array or state[1].size()!=Wire.SHARED.size(): return false
    for i in [2,3,4]:
        if not state[0][i] is Array or state[0][i].size()!=n: return false
    var bonds=extra[1][1]
    var top=null
    var depth=0
    var variants=[]
    for i in n:
        if not extra[1][0][i] is bool or extra[1][4][i] not in range(Party.Run.FORMS.size()): return false
        var receipt=extra[1][3][i]
        if not receipt is Array or receipt.size()!=2 or not receipt[0] is int: return false
    for id in extra[1][5]:
        if id not in [p.WEST,p.POD,p.BLOOM,p.PRESS] or extra[1][5][id] not in range(n): return false
    if not extra[1][6] is Array: return false
    for i in extra[1][6]:
        if i not in range(n): return false
    for i in n:
        var seat=state[2][i]
        if not seat is Array or seat.size()!=3: return false
        if not seat[0] is Array or seat[0].size()!=Wire.ACTOR.size()+int(not legacy): return false
        if not i:
            depth=seat[0][0]
            if not depth is int or depth not in range(1,Party.Run.LAST_FLOOR+1): return false
            if not valid_claims(bonds,extra[1][-1],depth): return false
        var roll=Party.Run.variant_for(bonds[i]) if legacy else seat[0].pop_back()
        if not Party.Run.valid_variants(roll): return false
        variants.append(roll)
        if not seat[1] is Array or seat[1].size()!=Wire.MARKET.size()-1: return false
        if not seat[2] is Array or seat[2].size()!=Wire.SKILLS.size(): return false
        if not seat[0][1] is bool or not seat[0][2] is int or seat[0][2]<0: return false
        if i==0: top=seat[0][1]
        if seat[0][0]!=depth or seat[0][1]!=top or seat[0][2]!=state[2][0][0][2]: return false
        seat[1].push_front(extra[0])
    if not state[3] is Array or not state[4] is Array: return false
    for f in state[3]:
        if not f is Dictionary or (f.has("seat") and f.seat not in range(n)): return false
    for b in state[4]:
        if not b is Dictionary or b.get("owner") not in range(-1,state[3].size()): return false
    var g=p.actors[0]
    # A rewind can remove steps even when room and projection are unchanged.
    if p.gates!=extra[1][5] and p.gates.has(p.WEST) and not extra[1][5].has(p.WEST):
        if g.groves.inside: g.groves.toggle_space(g)
        g.cave=Party.Run.Cavern.new(g.world_seed,depth,not top,false,true,true)
    Wire.apply_fields(p,PUBLIC,extra[1])
    if not Wire.restore(p,state): return false
    p.rebuild(g.cave)
    if kin and not g.world.kin: p.enable_kinship()
    if not kin and g.world.kin: return false
    for i in n:
        var a=p.actors[i]
        var forms=a.forms
        a.variants=variants[i]
        if not legacy or kin:
            a.reserves=extra[2][i]
            if legacy and bonds[i]>3:
                var family=(bonds[i]-1)%3+1
                var old=a.reserves[family]
                a.reserves[family]=-1
                while a.reserves.size()<Party.Run.FORMS.size(): a.reserves.append(-1)
                a.reserves[bonds[i]]=old
        p.equip(i)
        if forms!=a.forms or state[2][i][0][14] not in a.forms or a.variants!=variants[i]: return false
    return true

# Fixed ASCII suffix. A bond is a deliberate edge with a monotonic request
# number and offer revision. No position, gear, identity or damage fields.
static func encode(epoch,seq,data):
    var b=data.get("bond",[0,0,0])
    return Wire.encode(epoch,seq,data)+" %d %d %d %d %d"%[int(data.get("carry",false)),
        data.get("preview",-1),b[0],b[1],b[2]]

static func decode(parts,epoch,prev):
    if parts.size()!=12: return {}
    for i in range(7,12):
        if parts[i].length()>9 or not parts[i].is_valid_int(): return {}
    var frame=Wire.decode(parts.slice(0,7),epoch,prev)
    if not frame or parts[7] not in ["0","1"]: return {}
    var preview=int(parts[8])
    var id=int(parts[9])
    var revision=int(parts[10])
    var body=int(parts[11])
    if preview not in range(-1,Party.Run.FORMS.size()) or id<0 or revision<0 or body not in range(Party.Run.FORMS.size()): return {}
    frame.carry=parts[7]=="1"
    if preview>=0: frame.preview=preview
    if id and body: frame.bond=[id,revision,body]
    return frame
