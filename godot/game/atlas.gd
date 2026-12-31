extends RefCounted

# Read-only projection of one floor. Indices are used only at the boundary
# with Run. Pins and selection survive projection swaps and graph reordering.
const FloorIds=preload("res://game/floor_ids.gd")
const View=preload("res://game/atlas_view.gd")
const HINTS=["Explore","Boss","Off"]
const STEP={KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}
var scope=[]
var ids
var index={}
var known={}
var edges={}
var pins=[]
var target=""
var here=""
var cursor=""
var hint=0
var zoom=0
var frame=Rect2()
var center=Vector2.ZERO
var stride=0
var finger=-1
var anchor=Vector2.ZERO
var origin=Vector2.ZERO
var dragged=false
var path=[]

func refresh(g,new_run=false):
    var c=g.cave
    ids=FloorIds.new(c)
    var key=[g.world_seed,g.depth,ids.doors]
    if new_run or key!=scope:
        scope=key
        pins.clear()
        target=""
        zoom=0
    index.clear()
    known.clear()
    edges.clear()
    for i in ids.rooms.size(): index[ids.rooms[i]]=i
    for i in g.visited: known[ids.rooms[i]]=Vector2(c.grid[i])
    here=ids.rooms[g.checkpoint]
    # FloorIds stores canonical endpoint pairs. Reveal a corridor only
    # when both ends are known. Exit stubs are drawn separately.
    for door in ids.doors:
        var ends=door.split("/")
        if ends[0] in known and ends[1] in known: edges[door]=ends
    trace(g)

func open(g,mobile):
    refresh(g)
    g.mode="atlas"
    frame=Rect2(12,46,376,174) if mobile else Rect2(18,52,412,204)
    finger=-1
    focus(here)

func fit_phone(size):
    var footer=246 if size.y>size.x else 136
    frame=Rect2(10,43,size.x-20,size.y-43-footer)
    finger=-1
    focus(cursor)

func focus(id):
    cursor=id
    var bounds=Rect2(known[here],Vector2.ZERO)
    for p in known.values(): bounds=bounds.expand(p)
    var fit=(frame.size-Vector2(72,72))/bounds.size.max(Vector2.ONE)
    stride=clampi(floori(minf(fit.x,fit.y)),44,64)+zoom*32
    center=bounds.get_center()
    var extent=bounds.size*stride+Vector2(72,72)
    if zoom or extent.x>frame.size.x or extent.y>frame.size.y:
        center=known[id]

func point(id):
    return (frame.get_center()+(known[id]-center)*stride).round()

# Only the optional boss compass looks past the frontier. It reveals
# one direction, never the unseen rooms. A pin always uses known links.
func trace(g):
    path.clear()
    if target=="" and HINTS[hint]!="Boss": return
    var dest=target if target else ids.rooms[g.cave.BOSS]
    var queue=[here]
    var via={here:""}
    for id in queue:
        if id==dest:
            while id:
                path.push_front(id)
                id=via[id]
            return
        for to in g.cave.links[index[id]]:
            var next=ids.rooms[to]
            if next in via or (target and next not in known): continue
            var need=g.required_form(to)
            if need>=0 and need not in g.forms: continue
            via[next]=id
            queue.append(next)

func next_exit(g):
    if not target and HINTS[hint]=="Explore": return g.next_exit()
    if not g.room_clear() or path.size()<2: return -1
    if g.in_gallery(): return g.cave.beyond
    return index[path[1]]

func guidance():
    if target: return "Pin %d"%[pins.find(target)+1]
    return HINTS[hint]

func command(g,key):
    if key in [KEY_X,KEY_P,KEY_ESCAPE]:
        finger=-1
        g.mode="pause"
    elif key in STEP:
        var wanted=known[cursor]+STEP[key]
        for other in g.cave.links[index[cursor]]:
            var id=ids.rooms[other]
            if known.get(id)==wanted:
                focus(id)
                break
    elif key==KEY_Q:
        zoom=(zoom+1)%3
        focus(cursor)
    elif key==KEY_ENTER:
        if cursor in pins:
            pins.erase(cursor)
            if target==cursor: target=""
        else: pins.append(cursor)
    elif key==KEY_E:
        if pins:
            target=pins[(pins.find(target)+1)%pins.size()]
            focus(target)
        else: focus(here)
    elif key==KEY_J:
        if target: target=""
        else: hint=(hint+1)%HINTS.size()
        focus(here)
    trace(g)

func pointer(event):
    var mouse=event is InputEventMouseButton or event is InputEventMouseMotion
    if mouse and event.device==InputEvent.DEVICE_ID_EMULATION: return
    if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
    var id=0 if mouse else event.index+1
    if event is InputEventScreenDrag or event is InputEventMouseMotion:
        if finger!=id: return
        var delta=event.position-anchor
        if delta.length()>5: dragged=true
        if dragged:
            var bounds=Rect2(known[here],Vector2.ZERO)
            for p in known.values(): bounds=bounds.expand(p)
            center=(origin-delta/stride).clamp(bounds.position,bounds.end)
    elif event.pressed:
        if finger!=-1 or not frame.has_point(event.position): return
        finger=id
        anchor=event.position
        origin=center
        dragged=false
    elif finger==id:
        finger=-1
        if dragged or event.canceled or not frame.has_point(event.position): return
        for room in known:
            if point(room).distance_to(event.position)<=21:
                cursor=room
                break

# The regional pilot supplies labels for discovered locations. Older
# generators and floors without the optional region need no adapter.
func landmark(c,room):
    if room in c.rivals: return c.rivals[room]
    var west=c.get("west")
    return c.landmark(room) if west else ""

func draw(v):
    View.draw(v,self)
