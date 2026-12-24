extends RefCounted

# A kit occupies existing scenery slots. No new collision, random draws or
# world state. The route index survives perspective swaps and Continue.
enum { LILY, SPILLWAY, FIDDLEHEAD }
const CELL=48
# Three sway frames per size, two variants per view, roots on the last row.
const PLANTS=preload("res://game/fen_lilies.png")
const SIZES=[16,22,28,34,42,50,60,72,80,88,104]
const COLORS=["10152c","172840","29435a","37657a","67889b",
    "10434b","177064","39a477","7acb85","c4df91",
    "257990","51c4bf","acf4d9","97515f","ea9072","ffda90"]
var motif=-1
var overhead=false
var seed_id=0
var outcrops=[]
var sheet
var palette=[]
var sprite:Image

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

# Draw the spillways and ferns once. Hard edges and a shared one-pixel
# outline also give Cover the exact mask for each swaying frame.
func block(x,y,w,h,tone):
    sprite.fill_rect(Rect2i(x,y,w,h),palette[tone])

func oval(x,y,rx,ry,tone):
    for j in range(-ry,ry+1):
        var span=roundi(rx*sqrt(1.0-pow(j/(ry+.35),2)))
        block(x-span,y+j,span*2+1,1,tone)

func spillway(top,alt,sway):
    # Off-centre broken masonry, inset sluice and two courses of moss.
    var y=(14 if top else 6)+alt*5
    for i in [0,1,2]:
        var x=6+i*12
        var lip=y+[10+alt*6,0,20-alt*7][i]
        for j in range(lip,46,7):
            block(x,j,12,7,0)
            block(x+1,j,11,6,2)
            block(x+2,j,7,5,3)
            block(x+1,j,9,1,4)
            block(x+3+posmod(i+j,5),j+3,3,1,2)
        block(x-1,lip,14,4,5)
        var h=4 if top else 1
        block(x-1,lip-h,14,h+1,7)
        block(x,lip-h,9,1,8)
        for k in [0,1,2]:
            block(x+k*4,lip,2,4+posmod(k*7+i,6),6)
    block(19,y+6,10,9,1)
    block(22,y+3,4,2,4)
    for k in range(3):
        var x=7+posmod(k*7+alt,9)
        block(x,28+k*4,2,5,5)
        block(x-1,30+k*4,2,1,8)
    block(21,y+7,6,5,0)
    for j in range(y+10,45):
        block(21,j,6,1,10)
        block(22,j,2,1,11)
        if posmod(j-sway*3,9)<3: block(25,j,1,1,12)
    oval(24,44,10,2,10)
    block(18+sway,43,9,1,12)

func fiddlehead(top,alt,sway):
    # One open coil and a younger crozier at its foot.
    for i in [0,1]:
        var x=(19 if i==0 else 35)+sway
        var y=(18 if top else 15)+alt*3+13*i
        var r=12-5*i
        var side=1-i*2
        for j in range(y,46):
            var u=x+side*(r-roundi(7.0*(j-y)/(46-y)))
            block(u-2,j,5,1,5)
            block(u-1,j,2,1,7)
            if j%6==1:
                block(u-6,j-2,5,2,6)
                block(u-7,j-3,4,2,8)
        # Ink the whole coil before drawing the uninterrupted inner vein.
        for vein in [false,true]:
            for j in 76:
                var a=-j*.115
                var radius=r*(1-j/82.0)
                var u=x+side*roundi(cos(a)*radius)
                var v=y+roundi(sin(a)*radius)
                if vein:
                    block(u-1,v-1,2,2,7 if j<48 else 8)
                    if j%7==0: block(u-1,v-2,2,1,9)
                else: block(u-2,v-2,4,4,5)
        block(x-1,y-1,3,3,11)
        block(x,y-1,1,2,12)

func build_sheet():
    if sheet!=null: return
    for value in COLORS: palette.append(Color(value))
    var atlas=Image.create(CELL*3,CELL*8,false,Image.FORMAT_RGBA8)
    for row in 8:
        var top=row>=4
        var alt=row%2
        for frame in 3:
            sprite=Image.create(CELL,CELL,false,Image.FORMAT_RGBA8)
            match SPILLWAY+(row%4)/2:
                SPILLWAY: spillway(top,alt,frame-1)
                FIDDLEHEAD: fiddlehead(top,alt,frame-1)
            for x in range(6,42,3):
                var h=2+posmod(x*7+alt,5)
                block(x,47-h,3,h,5)
                block(x-1,47-h,2,2,7)
                block(x,46-h,1,1,8)
            var at=Vector2i(frame,row)*CELL
            outline(atlas,at)
    sheet=ImageTexture.create_from_image(atlas)
    sprite=null

func outline(atlas,at):
    for y in range(1,CELL-1):
        for x in range(1,CELL-1):
            if sprite.get_pixel(x,y).a>0:
                atlas.fill_rect(Rect2i(at+Vector2i(x-1,y-1),Vector2i(3,3)),palette[0])
    atlas.blit_rect_mask(sprite,sprite,Rect2i(0,0,CELL,CELL),at)

func plant_row():
    return 4+int(overhead)*2 if motif==LILY else -1

func frames():
    return PLANTS if motif==LILY else sheet

func row_for(variant):
    return int(overhead)*4+(motif-SPILLWAY)*2+variant

func source_rect(size,frame,variant):
    var row=plant_row()
    if row<0: return Rect2(frame*CELL,row_for(variant)*CELL,CELL,CELL)
    # Fit the largest native sprite inside the reserved space. The camera,
    # collision and scenery placement still use the original world units.
    var x=0
    var span=SIZES[0]
    for i in range(1,SIZES.size()):
        if SIZES[i]>size: break
        x+=3*span
        span=SIZES[i]
    return Rect2(x+frame*span,(row+variant+1)*SIZES.back()-span,span,span)

func draw(v,base,size,t):
    var slot=posmod(hash(Vector3i(roundi(base.x),roundi(base.y),seed_id)),29)
    var frame=1 if v.fx.reduced else 1+roundi(sin(t*1.7+slot))
    var variant=slot%2
    if overhead and size==80 and outcrops.size()==2: variant=int(base.x>outcrops[0].x)
    var source=source_rect(size,frame,variant)
    if plant_row()>=0: size=source.size.x
    var p=(base-v.origin).round()
    var dest=Rect2(p.x-floorf(size*.5),p.y-size,size if slot%3 else -size,size)
    if overhead:
        v.draw_texture_rect(v.art.light,Rect2(p.x-size*.5,p.y-size*.15,size,size*.28),false,Color("06091ca0"))
    v.paint_prop(frames(),dest,source,p.y)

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
