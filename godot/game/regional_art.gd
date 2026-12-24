extends "res://game/dewfall.gd"

# Each bank has a distinct silhouette, four material shades and an inset
# colour. Use the same three-frame, two-variant cells as the Dewfall kit.
enum { DEWFALL, CINDERWOOD, OPAL, FROSTPINE, AMBER, VELVET, SAFFRON,
    ROSEGLASS, SALTWIND, SUNROOT, CLOUDFORGE, SPOREHEART, MOONWELL, BRIAR,
    HONEY, VERDIGRIS, STARFALL, BONE, JADE, ASH }
enum { ROOTS, BANDS, FLAKES, CELLS, FILAMENTS }
# Shadow, body, facet, rim, accent. The outline remains deep blue.
const INKS=[
    [],
    ["36213b","673449","a04d46","dd7946","ffc476"],
    ["16334f","206475","38a1a1","8ae2cb","f6b4a1"],
    ["152944","26526b","41879a","88c1db","c6e3e5"],
    ["3b2836","784337","ac773d","e5b869","ffe4a8"],
    ["311d4d","5b3178","9052a0","ce87c4","f7bd7e"],
    ["432e41","90593c","ca8647","f1c569","94ced4"],
    ["432443","853c68","bb537c","ed8ea7","f7d2b4"],
    ["192b48","325775","4b94b1","9ccee0","ed935d"],
    ["233739","386746","64a755","afcf55","ffd56e"],
    ["24273f","44526b","6b88a0","a6c1c4","e59b59"],
    ["412044","7b3768","b95687","ed8b9e","f5d98f"],
    ["1a254c","35447b","5172ad","8aace4","c9e3f9"],
    ["21223a","334040","516643","90ad68","d96d80"],
    ["44283b","88473b","c78639","ebb650","ffe297"],
    ["173440","215858","379084","79b79b","e2a265"],
    ["282049","493575","7858b8","b59de0","f4cd8e"],
    ["39283b","694553","ad7962","d6a67a","f0d7a9"],
    ["133844","195951","329264","87c176","f4d084"],
    ["291e38","492e48","794044","b95b45","f99951"]]
const EDGES=[ROOTS,ROOTS,FILAMENTS,FLAKES,BANDS,FILAMENTS,BANDS,FLAKES,
    BANDS,ROOTS,CELLS,FILAMENTS,FLAKES,ROOTS,CELLS,CELLS,FLAKES,BANDS,ROOTS,FILAMENTS]
var biome=0
var role=""
var cache={}
var tiles={}
var source_tiles:Image
var inks=[]
var inside=false
var landing=Rect2()

func _init():
    for values in INKS:
        inks.append(values.map(func(hex): return Color(hex)))

func select(g):
    super.select(g)
    var c=g.cave
    var r=g.checkpoint
    var info=c.site_info(r) if c.has_method("site_info") else {}
    biome=info.get("biome",c.region(r))
    role=info.get("role","room")
    inside=false
    landing=Rect2()
    # Reserve the future arch before the pack has been cleared. Inside the
    # separate puzzle only the underlying rock receives the regional rim.
    if "groves" in g and g.groves:
        inside=g.groves.inside
        if r in g.groves.sites and r in c.routes:
            var plan=c.routes[r]
            var at=(plan.overhead if g.top else plan.side)[plan.reward]
            landing=Rect2(at-Vector2(32,60),Vector2(64,66))
    if biome==DEWFALL: return
    overhead=g.top
    seed_id=hash(Vector3i(g.world_seed,g.depth,r)) ^ hash(role)
    motif=biome+3
    for prop in c.props[r]:
        if prop[0]>=4: outcrops.append(prop[1])

# Remap only the moss in the existing lip strips. Keep the tile's
# original alpha (including shelf hooks) and its bright traversal seam.
func stone(base):
    if biome==DEWFALL: return base
    if biome not in tiles:
        if not source_tiles: source_tiles=base.get_image()
        var image=source_tiles.duplicate()
        var a=inks[biome]
        for strip in [0,64,112,128]:
            for y in range(strip,strip+12):
                for x in image.get_width():
                    var old=image.get_pixel(x,y)
                    if old.a==0 or old.g<old.b*.91 or old.g<old.r*1.12: continue
                    var value=old.g*3
                    var n=mini(2,int(value))
                    var tone=a[n].lerp(a[n+1],value-n)
                    if old.g>.72: tone=tone.lerp(Color.WHITE,(old.g-.72)*.9)
                    image.set_pixel(x,y,Color(tone,old.a))
        tiles[biome]=ImageTexture.create_from_image(image)
    return tiles[biome]

func rim(layer,p,world_x):
    if biome==DEWFALL:
        super.rim(layer,p,world_x)
        return
    var n=posmod(hash(Vector2i(floori(world_x/16),seed_id)),31)
    var a=inks[biome]
    var x=p.x+2+n%5
    var y=p.y
    # Leave the walkable seam intact. All marks fit the upper 9 pixels
    # of the stone face, including the reversed bank in overhead rooms.
    match EDGES[biome]:
        BANDS:
            layer.draw_rect(Rect2(p.x,y,16,3),a[0])
            layer.draw_rect(Rect2(p.x+n%3,y,12,1),a[2])
            layer.draw_rect(Rect2(x,y+3,7,2),a[1])
            if n%2: layer.draw_rect(Rect2(x+4,y+5,4,1),a[2])
        FLAKES:
            layer.draw_rect(Rect2(x-2,y,11,2),a[1])
            for j in 3:
                var h=2+posmod(n+j*3,6)
                layer.draw_rect(Rect2(x-1+3*j,y,2,h),a[2])
                layer.draw_rect(Rect2(x-1+3*j,y,1,h-1),a[3])
        CELLS:
            layer.draw_rect(Rect2(x,y,8,4),a[0])
            layer.draw_rect(Rect2(x+1,y+3,6,2),a[1])
            layer.draw_rect(Rect2(x+2,y+1,4,2),a[2])
            layer.draw_rect(Rect2(x+2,y+1,2,1),a[3])
        ROOTS,FILAMENTS:
            var bend=2 if EDGES[biome]==ROOTS else 0
            for j in 2:
                var h=2+posmod(n+j*5,5)
                layer.draw_rect(Rect2(x+j*5,y,3,h),a[0])
                layer.draw_rect(Rect2(x+j*5,y,1,h),a[2])
                layer.draw_rect(Rect2(x+j*5+bend-1,y+h-1,2,2),a[1 if bend else 3])

# Each view generates its six cells on first draw. The cache has at most
# 38 small textures and never grows with seed, floor, or visit count.
func frames():
    if biome==DEWFALL: return sheet
    var key=biome*2+int(overhead)
    if key in cache: return cache[key]
    var atlas=Image.create(CELL*3,CELL*2,false,Image.FORMAT_RGBA8)
    for alt in 2:
        for i in 3:
            sprite=Image.create(CELL,CELL,false,Image.FORMAT_RGBA8)
            paint(alt,i-1)
            for x in range(7,41,3):
                var h=2+posmod(x*7+alt+biome,5)
                block(x,47-h,3,h,1)
                block(x,47-h,2,2,2)
                if x%2: block(x,46-h,2,1,3)
            outline(atlas,Vector2i(i,alt)*CELL)
    sprite=null
    cache[key]=ImageTexture.create_from_image(atlas)
    return cache[key]

func row_for(variant):
    return super.row_for(variant) if biome==DEWFALL else variant

func block(x,y,w,h,tone):
    if biome==DEWFALL:
        super.block(x,y,w,h,tone)
    else:
        sprite.fill_rect(Rect2i(x,y,w,h),inks[biome][tone])

func stroke(x,y,u,v,width,tone):
    var length=maxi(1,maxi(absi(u-x),absi(v-y)))
    for i in range(length+1):
        var f=float(i)/length
        block(roundi(lerpf(x,u,f))-width/2,roundi(lerpf(y,v,f))-width/2,width,width,tone)

func pole(x,y,u,v,w=4):
    stroke(x,y,u,v,w,0)
    stroke(x-1,y,u-1,v,w-2,2)
    stroke(x-1,y,u-1,v,1,3)

func bead(x,y,r):
    oval(x,y,r,r,0)
    oval(x,y-1,r-1,r-1,2)
    oval(x-1,y-2,maxi(1,r-3),maxi(1,r-3),3)
    block(x-1,y-2,2,1,4)

func paint(alt,sway):
    var x=23+sway
    var y=8+alt*4+int(overhead)*6
    var cap=3 if overhead else 1
    match biome:
        CINDERWOOD,BRIAR:
            # A charred pollard or thorn thicket. Each fork grows from
            # the previous segment. Amber scars contrast with berry tips.
            var thorn=biome==BRIAR
            pole(22,44,26,26,8)
            pole(26,26,18,y+6,6)
            pole(18,y+6,21,y-3)
            for i in 4:
                var s=1 if i%2 else -1
                var u=24+s*(12+(alt+i)%3*3)
                var v=y+3+i*6
                pole(21+i,v+7,u,v)
                pole(u,v,u+sway,v-6,3)
                if thorn:
                    bead(u+sway,v-6,3)
                    if i>=2: stroke(u-s*6,v+3,u-s*4,v-2,2,3)
                else:
                    for j in 3:
                        oval(u+sway+j*3-3,v-5-j%2*3,3,cap+1,1+j%2)
                    block(u-1,v-8,4,2,3)
            stroke(21,38,23,30,1,4)
            if thorn:
                for s in [-1,1]:
                    stroke(23,43,23+14*s,37,3,1)
                    stroke(23+14*s,37,23+15*s,30+sway,2,2)
                    block(22+15*s,30+sway,3,2,4)
        OPAL:
            pole(22,45,23,y+10,6)
            for i in 4:
                var s=1 if i%2 else -1
                var u=23+s*(8+i*2)
                var v=y+i*6
                pole(23,v+12,u,v+7)
                pole(u,v+7,u+sway,v)
                bead(u+sway,v,3+i%2)
            bead(23,y+9,6)
        FROSTPINE:
            pole(23,45,23,y+1,5)
            for i in range(3,-1,-1):
                var r=7+i*3
                var v=y-5+i*7
                for j in 11:
                    var extent=1+floori(r*(j+1)/11.0)
                    block(x-extent,v+j,extent*2,2,0 if j>=9 else 1)
                    block(x-extent,v+j,extent+1,2,2)
                    if j<=5+cap: block(x-extent,v+j,extent*2,1,3)
                    if j<5: block(x-extent,v+j,extent,1,4)
                for k in range(-i,i+1):
                    var u=x+k*4
                    var h=2+posmod(k*3+i+alt,4)
                    block(u,v+7,3,h,2 if k<0 else 1)
                    block(u,v+6,2,2,3)
                block(x-r+1,v+9,2,4,2)
                block(x+r-4,v+9,2,3,3)
        AMBER,JADE:
            # Ribbon reeds or segmented bamboo with lanceolate shoots.
            for i in 5:
                var u=9+i*7
                var v=y+posmod(i*7+alt*5,15)
                var tip=u+sway+i-2
                pole(17+i*3,45,tip,v,4 if biome==JADE else 3)
                if biome==AMBER:
                    oval(tip,v,2,6,1)
                    block(tip-1,v-5,2,8,3)
                    block(tip,v-6,1,3,4)
                else:
                    if i%2==0:
                        stroke(tip,v+2,tip+6,v-4,3,2)
                        stroke(tip+3,v-1,tip+8,v-5,1,3)
                    for j in range(v,39,8):
                        var stem=roundi(lerpf(tip,17+i*3,float(j-v)/(45-v)))
                        block(stem-2,j,5,2,1)
                        block(stem-2,j,4,1,3)
                for s in [-1,1]:
                    stroke(u,v+8,u+s*5,v+3,2,2)
                    block(u+s*5,v+1,2,3,3)
        VELVET:
            for i in 3:
                var u=12+i*11
                var v=y+[7,0,12][i]
                pole(20+3*i,44,u,v+4)
                pole(u,v+4,u+5,v-2,3)
                var pend=u+5+sway
                stroke(u+5,v-2,pend,v+3,2,2)
                for j in 10:
                    var w=2+j/3
                    block(pend-w,v+3+j,2*w+1,1,1)
                    block(pend-w+1,v+3+j,w,1,2)
                block(pend-3,v+8,6,2,3)
                oval(pend,v+12,6,cap,3)
                oval(pend,v+12,4,cap-1,0)
                block(pend-1,v+12,2,4,4)
        SAFFRON,SALTWIND:
            # A frayed pennant at a windbreak, or a reefed lateen sail.
            var sail=biome==SALTWIND
            pole(18,45,18,y-3)
            stroke(7,39,18,y+3,1,2)
            for j in range(26 if sail else 13):
                var w=5+j*3/4 if sail else 20+roundi(2*sin(j*.45))
                var u=19+roundi(sway*sin(j*.15))
                block(u,y+j,w,1,1 if j%9<2 else 2)
                block(u,y+j,3,1,3)
                block(u+w-2,y+j,2,1,4 if j%6<3 else 3)
            # Stitched bands follow the cloth instead of resembling an exit.
            for j in range(4 if sail else 6):
                block(24+j,y+5+j,2,1,3)
                block(24+j,y+7+j,2,1,1)
            if sail:
                for j in 8: block(23+j,y+16+j/2,2,2,3)
                stroke(13,y+27,42,y+24,2,0)
                stroke(10,37,32,37,4,1)
                stroke(27,36,39,29,3,2)
            else:
                for i in 4: block(20+i*5,y+13,3,3+posmod(alt*3+i*7,8),2)
                for i in 3: oval(16+i*6,44-i*3,9-i,3,1+i)
        ROSEGLASS,ASH:
            # Prism faces have a single cut peak. Basalt vents have
            # flat cooled tops and a glowing fissure down the shadow face.
            for i in [0,2,1]:
                var u=11+i*12
                var v=y+[10,-2,5][i]
                var r=5+i%2
                block(u-r,v+5,r*2,40-v,0)
                block(u-r+1,v+5,r,39-v,1)
                block(u-r+1,v+6,2,35-v,2)
                if biome==ROSEGLASS:
                    for j in 9:
                        var w=1+j*r/9
                        block(u-w,v+j-3,w*2,1,2)
                        block(u-w,v+j-3,w,1,3)
                    stroke(u-r+1,v+7,u+2,v+12,1,3)
                    block(u-2,v-1,2,3,4)
                    stroke(u+3,v+9,u+3,v+14,1,2)
                    block(u-2,v+13,1,3,3)
                else:
                    oval(u,v+5,r,cap+1,2)
                    oval(u,v+5,r-2,cap,0)
                    block(u-2,v+4,5,1,4)
                    for j in range(v+6,41):
                        var fissure=u+roundi(sin(j*.45+i)*2)
                        block(fissure,j,2,1,4 if (j+sway)%7<3 else 3)
        SUNROOT:
            pole(19,44,x,y+8,6)
            for s in [-1,1]:
                stroke(21,35,21+s*13,25,4,1)
                stroke(21,34,21+s*13,24,2,3)
                stroke(18,39,18+s*10,44,3,2)
            for i in 11:
                var u=x+roundi(cos(TAU*i/11)*11)
                var v=y+7+roundi(sin(TAU*i/11)*(7+cap))
                oval(u,v,4,3,2)
                block(u-1,v-2,4,2,3)
            oval(x,y+7,9,5+cap,0)
            oval(x,y+6,7,4+cap,1)
            for i in 7:
                block(x-5+posmod(i*7,11),y+3+i,2,2,4)
        CLOUDFORGE:
            for i in 3:
                var u=10+i*12
                var v=y+[7,0,13][i]
                block(u-4,v,9,45-v,0)
                block(u-3,v,6,44-v,1)
                block(u-2,v,2,44-v,2)
                for j in range(v+4,40,11):
                    block(u-5,j,11,3,0)
                    block(u-4,j,8,2,2)
                    block(u-3,j,1,1,4)
                oval(u,v,6,cap+1,3)
                oval(u,v,4,cap,0)
                stroke(u,v-1,u+sway,v-4,2,2)
            block(8,35,32,5,1)
            block(8,35,32,1,3)
            for i in 4: block(11+i*7,37,3,2,4)
        SPOREHEART:
            for i in 2:
                var u=x-4+16*i
                var v=y+3+18*i
                var w=15-i*6
                pole(u+2,44,u,v,7-i*2)
                oval(u,v,w,5+cap,1)
                oval(u,v-2,w-2,5+cap,2)
                oval(u,v+3,w,cap+1,3)
                oval(u,v+4,w-2,cap,0)
                for k in [-1,1]: oval(u+k*(w-5),v-1,2,1,3)
                for j in 4:
                    block(u-w/2+j*3,v+4,1,cap,3)
                    block(u-w/2+j*3,v-3-j%2*2,2,2,4)
        MOONWELL,STARFALL,VERDIGRIS:
            # A carved crescent, inclined orrery or copper water wheel.
            var v=y+10
            var wheel=biome==VERDIGRIS
            pole(15,45,22,v,5)
            pole(32,45,23,v,5)
            for i in range(2):
                var w=28-i*6
                block(23-w/2,41-i*4,w,5,0)
                block(23-w/2,41-i*4,w,1,2)
            if biome==MOONWELL:
                for j in range(-14,15):
                    var w=roundi(sqrt(210-j*j))
                    var cut=roundi(sqrt(maxi(0,158-(j+3)*(j+3))))
                    var width=mini(w*2,7+w-cut)
                    block(24-w,v+j,width,1,1)
                    block(24-w,v+j,2,1,2)
                    block(24-w+width-2,v+j,2,1,3)
                bead(28+sway,v-2,4)
            else:
                for i in range(84):
                    var angle=TAU*i/84
                    var u=23+roundi(15*cos(angle))
                    var z=v+roundi((15-int(overhead)*2)*sin(angle))
                    if wheel and i%7==0: stroke(23,v,u,z,2,1)
                    block(u-1,z-1,3,3,1)
                    block(u-1,z-1,2,2,2)
                    if wheel and i%7==0: block(u-2,z-2,4,4,3 if i%21==0 else 2)
                    if not wheel:
                        var height=roundi(6*sin(angle)+8*cos(angle))
                        block(u,v+height,2,1,3)
                bead(23,v,6 if wheel else 4)
                if not wheel: bead(11+sway,v-11,3)
                else: block(22+sway,v-1,2,2,4)
        HONEY:
            pole(23,46,22,y+6,5)
            for coord in [[0,0],[-1,1],[1,1],[0,2],[-2,2],[2,2]]:
                var u=x+coord[0]*7
                var v=y+coord[1]*9
                for j in range(-6,7):
                    var w=6-maxi(0,absi(j)-3)
                    block(u-w,v+j,w*2,1,2 if j<0 else 1)
                    if absi(j)<5: block(u-w+2,v+j,w*2-4,1,0)
                block(u-2,v+2,4,2,3)
                if coord[0]==0: block(u-2,v-1,2,2,4)
        BONE:
            for i in range(4):
                var u=9+7*i
                var v=y+i*5
                pole(u,44,u-1,v+9,5)
                pole(u-1,v+9,u+5,v+1)
                pole(u+5,v+1,u+11,v-2,3)
                block(u-2,v+10,2,4,4)
            stroke(8,42,40,39,5,0)
            stroke(8,40,40,37,2,2)
            for i in range(5): block(10+6*i,39-i,3,3,3)
