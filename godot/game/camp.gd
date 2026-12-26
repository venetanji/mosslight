extends RefCounted

# An optional companion to the journal. Discovery data never enters Run.
const Run=preload("res://game/run.gd")
const Regions=preload("res://game/regions.gd")
const SCHEMA=1
const LIMIT=128
var records={}
var creatures={}
var recipes=[]
var records_read=[]
var read_only=false
var current=""
var stamp=0.0

# Reconstruct past rewards from the journal even after a Hard loss. A
# practice echo or a guardian sighting is not an earned transformation.
func unlocked_forms(book):
    var found={}
    if book.slot:
        for family in book.slot.current.forms:
            if family: found[Run.body_id(family,book.slot.get("variants",0))]=true
    for row in book.journal:
        if not row.guardians: continue
        var order=Run.Cavern.guardian_order(row.seed)
        for i in mini(row.guardians,3): found[Run.body_id(order[i],row.get("variants",0))]=true
        if found.size()==Run.FORMS.size()-1: break
    var result=found.keys()
    result.sort()
    return result

static func valid(data):
    if not data is Dictionary or data.get("schema")!=SCHEMA: return false
    if not data.get("runs") is Dictionary or data.runs.size()>LIMIT: return false
    for id in data.runs:
        var r=data.runs[id]
        if not id is String or not r is Dictionary: return false
        if not r.get("seconds") is float or not is_finite(r.seconds) or r.seconds<0: return false
        if not r.get("deaths") is int or r.deaths<0 or not r.get("won") is bool: return false
        if not r.get("weapon") is int or r.weapon not in range(Run.WEAPONS.size()): return false
        if not r.get("form") is int or r.form not in range(4): return false
        if not r.get("region") is int or r.region not in range(Regions.NAMES.size()): return false
    var read=data.get("records_read",[])
    if not read is Array or read.size()>Run.LAST_FLOOR: return false
    for chapter in read:
        if not chapter is int or chapter not in range(Run.LAST_FLOOR) or read.count(chapter)!=1: return false
    if not data.get("recipes") is Array or not data.get("creatures") is Dictionary: return false
    for i in data.recipes:
        if not i is int or i not in range(Run.WEAPONS.size()) or data.recipes.count(i)!=1: return false
    for id in data.creatures:
        var f=data.creatures[id]
        if not id is int or id not in range(1-Run.KINDS.size(),Regions.SPECIES.size()+Run.BOSSES.size()-1): return false
        if not f is Dictionary or not f.get("defeated") is bool: return false
        if not f.get("region") is int or f.region not in range(Regions.NAMES.size()): return false
        if not f.get("kind") in [1,2,3] or not f.kind is int: return false
        if not f.get("seed") is int or not f.get("depth") in range(1,Run.LAST_FLOOR+1): return false
        for key in ["generator","room","foe"]:
            if not f.get(key) is String or f[key].length()>96 or "{" in f[key]: return false
    return true

func load_data(book):
    var data=book.read_file("camp",{})
    current=""
    records={}
    recipes=[]
    records_read=[]
    creatures={}
    read_only=false
    if data.is_empty(): return
    if not valid(data):
        read_only=true
        return
    records=data.runs
    creatures=data.creatures
    recipes=data.recipes
    records_read=data.get("records_read",[])

func begin(book,g):
    if read_only or not book.slot: return
    current=book.slot.id
    stamp=g.elapsed
    if current not in records:
        if records.size()>=LIMIT: records.erase(records.keys().front())
        records[current]={seconds=0.0,deaths=0,won=false}
    record(book,g)

func observe(book,g):
    var changed=false
    for chapter in Run.LAST_FLOOR:
        if chapter in records_read: continue
        if Run.Lanterns.marked(g,Run.Lanterns.RECORD,chapter+1):
            records_read.append(chapter)
            records_read.sort()
            changed=true
    for i in g.gear:
        if i not in recipes:
            recipes.append(i)
            changed=true
    for i in g.cave.foes.size():
        var f=g.cave.foes[i]
        if f.room!=g.checkpoint: continue
        var id=f.native if f.native>=0 else -f.sprite
        if id not in creatures:
            creatures[id]={region=g.cave.region(f.room),kind=f.kind,defeated=false,
                seed=g.world_seed,depth=g.depth,generator=book.slot.generator,
                room=book.ids.rooms[f.room],foe=book.ids.foes[i]}
            changed=true
        if f.hp<=0 and not creatures[id].defeated:
            creatures[id].defeated=true
            changed=true
    return changed

# Flush on discoveries, pause, room changes and outcomes, never per frame.
# Restoring creates a fresh simulation clock but retains the same journal ID.
func record(book,g,event=""):
    if not current or read_only: return
    var r=records[current]
    if book.slot and book.slot.id==current:
        var changed=observe(book,g)
        if event=="discovery" and not changed: return
    elif event not in ["death","win"]: return
    r.seconds+=maxf(0,g.elapsed-stamp)
    stamp=g.elapsed
    r.weapon=g.weapon
    r.form=g.form
    r.region=g.cave.region(g.checkpoint)
    if event=="death": r.deaths+=1
    if event=="win": r.won=true
    book.write_file("camp",{schema=SCHEMA,runs=records,creatures=creatures,recipes=recipes,records_read=records_read})
    if event in ["death","win"]: current=""

func name_for(id):
    if id<0: return Run.KINDS[-id]
    if id<Regions.SPECIES.size(): return Regions.SPECIES[id]
    return Run.BOSSES[Regions.GUARDIANS.find(id)]
