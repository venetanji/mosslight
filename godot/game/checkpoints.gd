extends RefCounted

# A checkpoint is a recipe for a fresh simulation. Rebuild both projections
# from the seed. FloorIds translates persistent identities at the file boundary.
const FloorIds=preload("res://game/floor_ids.gd")
const Run=preload("res://game/run.gd")
const MODES=["Easy","Normal","Hard"]
const PLAYER=["hp","max_hp","xp","level","bag","gear","weapon","forms","form",
    "vaults","visited","spike_reward","cleared","wall_lessons"]
const VERSION=2
var ids
const MAX_BYTES=1048576
var browser=JavaScriptBridge.get_interface("mosslightSaves") if OS.has_feature("web") else null
var prefix="user://mosslight-"
var slot={}
var journal=[]
var write_failed=false

func read_file(name,fallback):
    # The browser copy contains the same file bytes. Older browser saves
    # and devices without localStorage still use the original user:// file.
    var record=PackedByteArray()
    if browser:
        var hex=browser.readSlot(name)
        if hex is String and hex.length()>=130 and hex.length()<=2*MAX_BYTES \
                and hex.length()%2==0 and hex.is_valid_hex_number() and hex[0] not in ["+","-"]:
            record=hex.hex_decode()
    if record.is_empty():
        var file=FileAccess.open(prefix+name,FileAccess.READ)
        if not file or file.get_length()<65 or file.get_length()>MAX_BYTES: return fallback
        record=file.get_buffer(file.get_length())
    var digest=record.slice(0,64).get_string_from_ascii()
    var bytes=record.slice(64)
    if bytes.hex_encode().sha256_text()!=digest: return fallback
    # bytes_to_var does not allow object instantiation.
    var data=bytes_to_var(bytes)
    if not data is Array or data.size()!=2 or not data[0] is int or data[0] not in [1,VERSION]: return fallback
    if name=="run" and data[1] is Dictionary and data[1]:
        var saved=data[1]
        if not valid_record(saved): return fallback
        if data[0]==1:
            if not saved.get("expanded",false) is bool: return fallback
            saved.generator=FloorIds.version(not saved.get("expanded",false))
            saved.erase("expanded")
        elif saved.get("generator") not in FloorIds.SUPPORTED: return fallback
        ids=FloorIds.new(recipe_cave(false,saved))
        if data[0]==VERSION and not ids.decode(saved): return fallback
    return data[1] if typeof(data[1])==typeof(fallback) else fallback

static func pack_record(data):
    var bytes=var_to_bytes([VERSION,data])
    var record=bytes.hex_encode().sha256_text().to_ascii_buffer()
    record.append_array(bytes)
    return record

func write_file(name,data):
    var path=prefix+name
    var record=pack_record(data)
    # Save retirements too, so a previous Hard run cannot reappear on reload.
    var mirrored=browser and browser.writeSlot(name,record.hex_encode())
    var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
    if file:
        file.store_buffer(record)
        file.flush()
        var ok=file.get_error()==OK
        file.close()
        if ok and DirAccess.rename_absolute(path+".tmp",path)==OK and OS.is_userfs_persistent(): return
    if not mirrored: write_failed=true

func valid_record(r):
    return r is Dictionary and r.get("id") is String and r.get("mode") in MODES \
        and Run.valid_variants(r.get("variants",0)) \
        and r.get("seed") is int and r.get("depth") is int and r.depth in range(1,6) \
        and r.get("guardians") is int and r.guardians in range(6)

func load_files():
    journal=read_file("journal",[]).filter(valid_record)
    slot=read_file("run",{})
    if not valid_record(slot) or not slot.get("spent") is bool or not valid_snapshot(slot.get("floor")) \
            or not valid_snapshot(slot.get("current")) or not valid_anchor(slot.get("shrine")) \
            or slot.floor.anchor[1]!=0 or slot.floor.anchor[2]!=-1:
        slot={}

# Original saves have no layout field. Keep the original graph and foe
# indices for the rest of this floor, then upgrade at the next gate.
func classic_floor():
    return slot.get("generator")==FloorIds.CLASSIC

func recipe_cave(top,record=slot):
    var recipe=record.get("generator")
    return Run.Cavern.new(record.seed,record.depth,top,recipe==FloorIds.CLASSIC,
        recipe in FloorIds.REGIONS,recipe in FloorIds.DISTRICT_RECIPES,recipe in FloorIds.MIXED,recipe==FloorIds.LANTERNS)

func valid_anchor(a):
    if not a is Array or a.size()!=3 or not a[0] is bool: return false
    if not a[1] is int or not a[2] is int or a[2] not in range(-1,3): return false
    var cave=recipe_cave(a[0])
    return a[1] in range(cave.grid.size()) and a[2]<cave.shrines[a[1]].size()

func numbers(values,count,limit):
    if not values is Array or values.size()!=count: return false
    for value in values:
        if not value is int or value<0 or value>limit: return false
    return true

func valid_snapshot(s):
    if not s is Dictionary or not s.get("lights",0) is int: return false
    if s.get("lights",0)<0 or s.get("lights",0)>=Run.Lanterns.LIMIT: return false
    if not valid_anchor(s.get("anchor")): return false
    if not Run.FormSkills.valid_training(s.get("training",[])): return false
    var cave=recipe_cave(s.anchor[0])
    if "reserves" in s:
        if not s.reserves is Array or s.reserves.size()!=4: return false
        for hp in s.reserves:
            if not hp is int or hp==0 or hp< -1 or hp>100: return false
    if "anger" in s and not numbers(s.anger,cave.foes.size(),1): return false
    if slot.get("generator") in FloorIds.PUZZLES:
        var groves=preload("res://game/groves.gd").new(cave,slot.seed)
        if not groves.valid(s.get("groves")): return false
    elif "groves" in s: return false
    if "heart" in s and (not s.heart is bool or slot.depth!=Run.LAST_FLOOR or s.anchor[1]!=Run.Cavern.BOSS): return false
    if "trial" in s:
        if not s.trial is int or s.trial not in [-1,cave.trials.get(s.anchor[1],-1)]: return false
        if not s.get("blocked_hit") is bool or not s.get("trial_time") is float or not is_finite(s.trial_time) or s.trial_time<0: return false
    for key in ["hp","max_hp","xp","level","weapon","form","vaults","wall_lessons","keys","selected"]:
        if not s.get(key) is int or s[key]<0: return false
    if not s.get("gear") is Array or not numbers(s.gear,s.gear.size(),Run.WEAPONS.size()-1): return false
    if "upgrades" in s and not numbers(s.upgrades,4,preload("res://game/market.gd").MAX_RANK): return false
    for key in ["forms","visited","summit","wing","eaten"]:
        if not s.get(key) is Array or not numbers(s[key],s[key].size(),3 if key=="forms" else cave.grid.size()-1): return false
    return s.anchor[1] in s.visited and s.hp>0 and s.hp<=s.max_hp and s.selected<2 and s.form in s.forms and s.weapon in s.gear \
        and s.get("spike_reward") is bool and s.get("cleared") is bool and numbers(s.get("bag"),4,1000000) \
        and numbers(s.get("charges"),2,1000000) and numbers(s.get("dead"),cave.foes.size(),1) \
        and numbers(s.get("rank"),cave.foes.size(),2)

func snapshot(g,anchor,heal=false):
    var s={anchor=anchor,lights=g.world.lights,keys=g.market.keys,charges=g.market.charges,selected=g.market.selected,upgrades=g.market.upgrades,
        summit=g.summit_loot.keys(),wing=g.wing_loot.keys(),eaten=[],dead=[],rank=[]}
    if g.skills.training: s.training=g.skills.training
    if g.world.kin:
        s.reserves=[-1,-1,-1,-1] if heal else g.reserves
        s.anger=g.cave.foes.map(func(f): return f.get("anger",0) & 1)
    if g.groves: s.groves=g.groves.state
    if anchor[1]==g.checkpoint:
        if g.checkpoint==Run.Cavern.BOSS and g.active[0].has("heart") and not g.cleared: s.heart=true
        s.trial=g.trial
        s.trial_time=g.trial_time
        s.blocked_hit=g.blocked_hit
    for key in PLAYER: s[key]=g[key]
    if heal: s.hp=g.max_hp
    for i in range(g.cave.food.size()):
        if g.cave.food[i]==null: s.eaten.append(i)
    for f in g.cave.foes:
        s.dead.append(int(f.hp<=0))
        s.rank.append(f.rank)
    return s.duplicate(true)

func restore(cast):
    var s=slot.current.duplicate(true)
    var g=Run.new(cast,slot.seed,s.anchor[0],classic_floor())
    g.world.lights=s.get("lights",0)
    g.variants=slot.get("variants",0)
    # Use the same population stream as a new run. Earlier map recipes
    # keep their original encounter rules and checkpoint identities.
    g.world.kin=slot.get("generator") in FloorIds.MIXED
    if slot.get("generator") in FloorIds.REGIONS:
        g.with_regions(slot.generator in FloorIds.DISTRICT_RECIPES,
            slot.generator in FloorIds.PUZZLES,slot.generator in FloorIds.MIXED,slot.generator==FloorIds.LANTERNS)
    elif slot.get("generator")==FloorIds.COMPOSED: g.with_routes()
    if slot.depth!=1:
        g.depth=slot.depth
        g.load_floor()
    if g.groves: g.groves.state=s.groves.duplicate()
    for key in PLAYER: g[key]=s[key]
    g.skills.training=s.get("training",[])
    if g.world.kin:
        if "reserves" in s:
            g.reserves=s.reserves
        else:
            # The previous campaign stored only the shared bar. Preserve
            # missing hearts on the active shape and start the others full.
            var bonus=Run.Kinship.HEARTS[g.body()]
            g.max_hp=maxi(1,g.max_hp+bonus)
            g.hp=clampi(g.hp+bonus,1,g.max_hp)
        if not g.skills.training:
            var earned=clampi((g.level-1)*3+g.xp,0,g.skills.THIRD)
            g.skills.begin_run()
            for family in g.forms: g.skills.earn(g.body(family),earned)
    for key in ["keys","selected","charges"]: g.market[key]=s[key]
    if "upgrades" in s: g.market.upgrades=s.upgrades
    for room in s.summit: g.summit_loot[room]=true
    for room in s.wing: g.wing_loot[room]=true
    for room in s.eaten: g.cave.food[room]=null
    for i in range(g.cave.foes.size()):
        var f=g.cave.foes[i]
        f.rank=s.rank[i]
        if g.world.kin and "anger" in s and s.anger[i]: f.anger=1
        if s.dead[i]: f.hp=0
    if s.get("heart",false): Run.Combat.awaken(g.cave.foes.back(),false)
    g.checkpoint=s.anchor[1]
    g.enter_room(g.checkpoint)
    if "trial" in s:
        g.trial=s.trial
        g.trial_time=s.trial_time
        g.blocked_hit=s.blocked_hit
    if s.anchor[2]>=0:
        g.pos=g.cave.shrines[g.checkpoint][s.anchor[2]]
        g.safe_ground=g.pos
        g.bank=g.pos
        g.shift_cd=1.1
    g.invincible=.76
    return g

func begin(g,difficulty):
    slot={id=Crypto.new().generate_random_bytes(12).hex_encode(),seed=g.world_seed,
        mode=difficulty,depth=0,guardians=0}
    if g.variants: slot.variants=g.variants
    boundary(g)

func record(g):
    slot.guardians=maxi(slot.guardians,g.depth-1+int(g.cleared))
    var entry={id=slot.id,seed=slot.seed,mode=slot.mode,depth=slot.depth,guardians=slot.guardians,generator=slot.generator}
    if slot.has("variants"): entry.variants=slot.variants
    if journal and journal[0].id==slot.id:
        if journal[0]==entry: return
        journal[0]=entry
    else:
        journal=journal.filter(func(r): return r.id!=slot.id)
        journal.push_front(entry)
    write_file("journal",journal)

func boundary(g,shrine=-1):
    if slot.is_empty(): return
    var anchor=[g.top,g.checkpoint,shrine]
    if slot.depth!=g.depth:
        slot.generator=FloorIds.version(g.legacy,g.composed,g.regional,g.districts,g.interactive,g.shuffled,g.lanterns)
        ids=FloorIds.new(g.cave)
        slot.depth=g.depth
        slot.spent=false
        slot.shrine=anchor
        slot.floor=snapshot(g,anchor)
    if shrine>=0: slot.shrine=anchor
    slot.current=snapshot(g,anchor)
    record(g)
    write_file("run",ids.encode(slot))

func retire():
    slot={}
    # A write also requests a browser filesystem sync on Web.
    write_file("run",{})

# Commit the consequence before the dissolve animation or any retry input.
func lose(g):
    if slot.mode=="Hard":
        retire()
        return "Run ended"
    var message="Restart floor"
    if g.checkpoint==Run.Cavern.BOSS and not g.cleared and (slot.mode=="Easy" or not slot.spent):
        slot.spent=true
        slot.current=snapshot(g,[g.top,g.checkpoint,-1],true)
        message="Retry boss"
    elif slot.mode=="Easy":
        slot.current=snapshot(g,slot.shrine,true)
        if slot.shrine[2]>=0: message="Return to shrine"
    else:
        slot.current=slot.floor
        # The next encounter requires traversing the floor again.
        slot.spent=false
    write_file("run",ids.encode(slot))
    return message
