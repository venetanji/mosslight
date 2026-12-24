extends "res://game/dewfall.gd"

# Regional stone and moss colours follow the landmark palette.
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

func plant_row():
    if biome==AMBER: return int(overhead)*2
    return super.plant_row()

# These shared silhouettes include a patch of soil, water or masonry at
# their feet. Let the foreground rock cover it in profile, even on shelves.
const FOOTPRINT={ROSEGLASS:10,SALTWIND:14,SPOREHEART:9,MOONWELL:9,
    BRIAR:6,HONEY:6,VERDIGRIS:14,STARFALL:4,JADE:6}

func draw(v,base,size,t):
    if not overhead and biome in FOOTPRINT:
        base.y+=roundi(FOOTPRINT[biome]*size/104.0)
    super.draw(v,base,size,t)

func regional_row():
    # Side elevations have flush roots. Rounded footprints belong on the map.
    if not overhead:
        if biome==ASH: return 20
        if biome==DEWFALL and motif==SPILLWAY: return 21
        if biome==CLOUDFORGE: return 22
        if biome==BONE: return 23
    if biome==DEWFALL: return super.regional_row()
    # Rows 0 and 1 are the spillway and fern. Amber uses the lily atlas.
    return biome+1 if biome<AMBER else biome
