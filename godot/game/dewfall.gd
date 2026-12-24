extends RefCounted

# A kit occupies existing scenery slots. No new collision, random draws or
# world state. The route index survives perspective swaps and Continue.
enum { LILY, SPILLWAY, FIDDLEHEAD }
const REGIONAL=preload("res://game/regional.png")
# Three sway frames per size, two variants per view, roots on the last row.
const PLANTS=preload("res://game/fen_lilies.png")
const SIZES=[16,22,28,34,42,50,60,72,80,88,104]
var motif=-1
var overhead=false
var seed_id=0
var outcrops=[]

func select(g):
    var c=g.cave
    var room=g.checkpoint
    motif=-1
    outcrops.clear()
    if c.region(room)!=0: return
    motif=posmod(c.path.find(room),3)
    overhead=g.top
    seed_id=g.world_seed+room*31
    for prop in c.props[room]:
        if prop[0]>=4: outcrops.append(prop[1])

func plant_row():
    return 4+int(overhead)*2 if motif==LILY else -1

func frames():
    return PLANTS if plant_row()>=0 else REGIONAL

func regional_row():
    return motif-SPILLWAY

func source_rect(size,frame,variant):
    var row=plant_row()
    # Fit the largest native sprite inside the reserved space. The camera,
    # collision and scenery placement still use the original world units.
    var x=0
    var span=SIZES[0]
    for i in range(1,SIZES.size()):
        if SIZES[i]>size: break
        x+=3*span
        span=SIZES[i]
    if row>=0:
        row+=variant
    else:
        row=regional_row()
        # 72 is the only landmark width shared by both projections.
        if overhead and span==72: x=REGIONAL.get_width()-3*span
    return Rect2(x+frame*span,(row+1)*SIZES.back()-span,span,span)

func draw(v,base,size,t):
    var slot=posmod(hash(Vector3i(roundi(base.x),roundi(base.y),seed_id)),29)
    var phase=1.0 if v.fx.reduced else 1+sin(t*1.7+slot)
    var frame=mini(1,floori(phase))
    var variant=slot%2
    if overhead and size==80 and outcrops.size()==2: variant=int(base.x>outcrops[0].x)
    var source=source_rect(size,frame,variant)
    size=source.size.x
    var p=(base-v.origin).round()
    var dest=Rect2(p.x-floorf(size*.5),p.y-size,size if slot%3 else -size,size)
    if overhead:
        v.draw_texture_rect(v.art.light,Rect2(p.x-size*.5,p.y-size*.15,size,size*.28),false,Color("06091ca0"))
    var tint=Color.WHITE if plant_row()>=0 else Color("afbfd6" if variant else "c4cde0")
    v.sway_prop(frames(),dest,source,p.y,tint,phase-frame)

# The upper seam stays untouched. Hang tiny roots inside the stone face,
# also on the reverse (overhead) bank. No extra walkable-looking lip.
func rim(layer,p,world_x):
    var roll=posmod(floori(world_x/16)*7+seed_id,13)
    var h=[4,6,3][motif]+roll%3
    var x=p.x+roll%8
    layer.draw_rect(Rect2(x,p.y,8,h),Color("16404c"))
    if motif==SPILLWAY:
        layer.draw_rect(Rect2(x,p.y,6,h-1),Color("34546a"))
        layer.draw_rect(Rect2(x,p.y+2,5,1),Color("508483"))
    else:
        layer.draw_rect(Rect2(x+2,p.y,4,h-1),Color("23635c"))
        layer.draw_rect(Rect2(x+2,p.y,2,h-2),Color("409271"))
        if motif==FIDDLEHEAD: layer.draw_rect(Rect2(x,p.y+2,3,2),Color("76ae73"))
    if roll%4==0: layer.draw_rect(Rect2(x+3,p.y+h,2,2),Color("54b8bf"))
