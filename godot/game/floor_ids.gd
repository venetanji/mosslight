extends RefCounted

# IDs are scoped by (generator, seed, depth). Only gameplay props persist.
# No dependence on the order of decoration, the projection or a global foe list.
const CLASSIC="classic-1"
const EXPANDED="expedition-1"
const COMPOSED="routes-1"
const REGIONAL="regions-1"
const DISTRICTS="regions-2"
const GROVES="groves-1"
const SHUFFLED="groves-2"
const LANTERNS="lanterns-1"
const MIXED=[SHUFFLED,LANTERNS]
const PUZZLES=[GROVES,SHUFFLED,LANTERNS]
const REGIONS=[REGIONAL,DISTRICTS,GROVES,SHUFFLED,LANTERNS]
const DISTRICT_RECIPES=[DISTRICTS,GROVES,SHUFFLED,LANTERNS]
const SUPPORTED=[CLASSIC,EXPANDED,COMPOSED,REGIONAL,DISTRICTS,GROVES,SHUFFLED,LANTERNS]
const PROPS=["summit","wing","eaten"]
var rooms=[]
var doors=[]
var foes=[]

static func version(legacy,composed=false,regional=false,districts=false,interactive=false,shuffled=false,lanterns=false):
    if lanterns: return LANTERNS
    if shuffled: return SHUFFLED
    if interactive: return GROVES
    if districts: return DISTRICTS
    if regional: return REGIONAL
    if composed: return COMPOSED
    return CLASSIC if legacy else EXPANDED

func _init(cave):
    for p in cave.grid: rooms.append("r%d.%d"%[p.x,p.y])
    for room in range(rooms.size()):
        for to in cave.links[room]:
            if room<to:
                var pair=[rooms[room],rooms[to]]
                pair.sort()
                doors.append("/".join(pair))
    doors.sort()
    for f in cave.foes: foes.append("%s/foe/%d"%[rooms[f.room],f.slot])

func site(room,index):
    return rooms[room]+("/spawn" if index<0 else "/shrine/%d"%index)

func encode(slot):
    var saved=slot.duplicate(true)
    saved.doors=doors
    saved.rooms=rooms
    for anchor in [saved.shrine,saved.floor.anchor,saved.current.anchor]:
        anchor[1]=site(anchor[1],anchor[2])
        anchor.pop_back()
    for s in [saved.floor,saved.current]:
        s.visited=s.visited.map(func(i): return rooms[i])
        s.foes={}
        for i in range(foes.size()): s.foes[foes[i]]=[s.dead[i],s.rank[i]]
        if "anger" in s:
            var provoked=[]
            for i in foes.size():
                if s.anger[i]: provoked.append(foes[i])
            s.anger=provoked
        s.erase("dead")
        s.erase("rank")
        s.collected=[]
        for kind in PROPS:
            for room in s[kind]: s.collected.append(rooms[room]+"/"+kind)
            s.erase(kind)
    return saved

func decode(saved):
    # Reject mismatched maps before any state can reach the simulation.
    if saved.get("rooms")!=rooms or saved.get("doors")!=doors: return false
    saved.erase("rooms")
    saved.erase("doors")
    if not saved.get("floor") is Dictionary or not saved.get("current") is Dictionary: return false
    var sites={}
    var props={}
    for i in range(rooms.size()):
        for index in range(-1,3): sites[site(i,index)]=[i,index]
        for kind in PROPS: props[rooms[i]+"/"+kind]=[kind,i]
    for anchor in [saved.get("shrine"),saved.floor.get("anchor"),saved.current.get("anchor")]:
        if not anchor is Array or anchor.size()!=2 or not sites.has(anchor[1]): return false
        var pair=sites[anchor[1]]
        anchor[1]=pair[0]
        anchor.append(pair[1])
    for s in [saved.floor,saved.current]:
        if not s.get("visited") is Array or not s.get("collected") is Array: return false
        s.visited=s.visited.map(func(id): return rooms.find(id))
        if not s.get("foes") is Dictionary or s.foes.size()!=foes.size(): return false
        s.dead=[]
        s.rank=[]
        if "anger" in s:
            if not s.anger is Array or s.anger.size()>foes.size(): return false
            var anger=[]
            anger.resize(foes.size())
            anger.fill(0)
            for id in s.anger:
                if not id is String: return false
                var index=foes.find(id)
                if index<0 or anger[index]: return false
                anger[index]=1
            s.anger=anger
        for id in foes:
            var state=s.foes.get(id)
            if not state is Array or state.size()!=2: return false
            s.dead.append(state[0])
            s.rank.append(state[1])
        s.erase("foes")
        for kind in PROPS: s[kind]=[]
        for id in s.collected:
            if not props.has(id): return false
            var prop=props[id]
            s[prop[0]].append(prop[1])
        s.erase("collected")
    return true
