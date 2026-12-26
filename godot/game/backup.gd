extends RefCounted

const Book=preload("res://game/checkpoints.gd")
const Camp=preload("res://game/camp.gd")
const FORMAT="Mosslight/1"
const MAX_FILE=6*Book.MAX_BYTES+1024
var pending={}
var error=""

# Supply the normal checkpoint reader with in-memory records. The empty
# slot sentinel has a bad digest so the reader never falls back to disk.
class Source:
    var data
    func readSlot(name):
        return data[name] if data[name] else "0".repeat(130)

# An old or partially restored profile can have a checkpoint with no
# matching journal entry. Repair the copy without mutating live history.
static func history(book):
    var slot=book.slot
    if not slot or (book.journal and book.journal.front().id==slot.id): return book.journal
    var rows=book.journal.filter(func(r): return r.id!=slot.id)
    rows.push_front({id=slot.id,seed=slot.seed,mode=slot.mode,depth=slot.depth,
        guardians=slot.guardians,generator=slot.generator})
    if slot.has("variants"): rows[0].variants=slot.variants
    return rows

static func snapshot(book,camp):
    var notes={schema=Camp.SCHEMA,runs=camp.records,creatures=camp.creatures,recipes=camp.recipes,records_read=camp.records_read}
    return {run=book.ids.encode(book.slot) if book.slot else {},journal=book.journal,camp=notes}

static func export_text(book,camp):
    if camp.read_only: return ""
    var data=snapshot(book,camp)
    data.journal=history(book)
    var bundle={format=FORMAT}
    for name in data:
        var bytes=Book.pack_record(data[name])
        if bytes.size()>Book.MAX_BYTES: return ""
        bundle[name]=bytes.hex_encode() if data[name] else ""
    return JSON.stringify(bundle)

func preview(text,book,camp):
    pending={}
    error="Invalid or unsupported backup"
    if text.length()>MAX_FILE or camp.read_only: return false
    var parser=JSON.new()
    if parser.parse(text)!=OK: return false
    var bundle=parser.data
    if not bundle is Dictionary or bundle.get("format")!=FORMAT: return false
    for name in ["run","journal","camp"]:
        var hex=bundle.get(name)
        if not hex is String: return false
        if hex=="" and name!="camp": continue
        if hex.length()<130 or hex.length()>Book.MAX_BYTES*2 or hex.length()%2: return false
        if hex[0] in ["+","-"] or not hex.is_valid_hex_number(): return false
    var incoming=Book.new()
    incoming.browser=Source.new()
    incoming.browser.data=bundle
    incoming.load_files()
    var notes=incoming.read_file("camp",{})
    if not Camp.valid(notes): return false
    var raw=incoming.read_file("journal",[])
    if raw.size()!=incoming.journal.size() or (bundle.journal and not raw): return false
    var known={}
    for r in raw:
        if r.id in known or r.id.length()>96 or r.seed not in range(1000,10000): return false
        known[r.id]=r
    var slot=incoming.slot
    if bundle.run:
        if not slot or not raw or slot.id!=raw[0].id or slot.mode!=raw[0].mode or slot.seed!=raw[0].seed: return false
        if slot.get("variants",0)!=raw[0].get("variants",0): return false
        for s in [slot.current,slot.floor]:
            if s.max_hp>100 or s.level>10000 or s.xp>10000: return false
        if slot.mode=="Hard" and book.journal.any(func(r): return r.id==slot.id):
            error="This Hard run was already played here"
            return false
    if not raw and not notes.creatures and not notes.recipes and not notes.get("records_read",[]):
        error="No discoveries or runs to import"
        return false

    # Retain local-only runs and unlocks. Keep the active run first so a
    # journal-only transfer cannot change Continue or the next victory.
    var merged=snapshot(book,camp).duplicate(true)
    var local=history(book)
    for row in local:
        if row.id not in known:
            raw.append(row)
            continue
        var other=known[row.id]
        if other.mode!=row.mode or other.seed!=row.seed or other.get("variants",0)!=row.get("variants",0): return false
        other.depth=maxi(other.depth,row.depth)
        other.guardians=maxi(other.guardians,row.guardians)
    var active=slot if slot else book.slot
    if active:
        raw=raw.filter(func(r): return r.id!=active.id)
        raw.push_front(known.get(active.id,local.front() if local else {}))
    merged.journal=raw
    if slot: merged.run=incoming.ids.encode(slot)
    for id in notes.creatures:
        if id not in merged.camp.creatures: merged.camp.creatures[id]=notes.creatures[id]
        elif notes.creatures[id].defeated: merged.camp.creatures[id].defeated=true
    for chapter in notes.get("records_read",[]):
        if chapter not in merged.camp.records_read: merged.camp.records_read.append(chapter)
    merged.camp.records_read.sort()
    for i in notes.recipes:
        if i not in merged.camp.recipes: merged.camp.recipes.append(i)
    for id in notes.runs:
        var r=notes.runs[id]
        var old=merged.camp.runs.get(id)
        if old:
            r.seconds=maxf(old.seconds,r.seconds)
            r.deaths=maxi(old.deaths,r.deaths)
            r.won=r.won or old.won
        merged.camp.runs[id]=r
    var recent={}
    for row in raw:
        if recent.size()>=Camp.LIMIT: break
        if row.id in merged.camp.runs: recent[row.id]=merged.camp.runs[row.id]
    merged.camp.runs={}
    var order=recent.keys()
    order.reverse()
    for id in order: merged.camp.runs[id]=recent[id]
    for data in merged.values():
        if Book.pack_record(data).size()>Book.MAX_BYTES:
            error="Combined history too large"
            return false
    pending={slot=slot,data=merged}
    error=""
    return true

func apply(book,camp):
    if not pending: return false
    var previous=snapshot(book,camp)
    book.write_failed=false
    # Switch Continue last. Cancel, validation and history-only imports
    # never write the checkpoint. Roll back on a reported storage failure.
    var writes=["camp","journal"]
    if pending.slot: writes.append("run")
    for key in writes:
        book.write_file(key,pending.data[key])
        if book.write_failed:
            for undo in writes:
                book.write_file(undo,previous[undo])
                if undo==key: break
            error="Storage error / Check your saves"
            pending={}
            return false
    pending={}
    book.load_files()
    camp.load_data(book)
    return true
