extends RefCounted

# Atlas rows are ground cover, minerals, ruins and hanging plants / lamps / trees.
# Combine large shapes with a related set of smaller plants or stone chips.
const ANCHORS=[[1,3,15],[4,5,6],[8,10,11],[2,3,15]]
const ACCENTS=[[0,1,2,3],[0,4,6,7],[0,3,7,10],[0,1,2,3]]
const GLOW={4:"b062ff",5:"f287ff",6:"ffb042",11:"58eeff",14:"ffab31"}
var rng=RandomNumberGenerator.new()
var pieces=[]
var distant=[]
var last_anchor=-1
# The shelf tile has an solid stone at surface rows 0..3, then sparse vines.
const ROOT=2
const HOOK=3
const SWAY=.085
var occupied=[]
var overhead=false
var cells={}

func pick(options):
    return options[rng.randi_range(0,options.size()-1)]

func piece(id,at,size):
    var hanging=id in [12,13,14]
    var corner=(at-Vector2(size*.5,0 if hanging else size)).round()
    var src=Rect2(id%4*64,floori(id/4.0)*64,64,64)
    var tint=Color("aebcdb") if size>=32 else Color("ced8ef")
    pieces.append({id=id,corner=corner,size=size,src=src,tint=tint,
        flip=pick([-1,1]) if id!=11 else 1,phase=rng.randf_range(0,TAU)})

func claim(area):
    var padded=area.grow(3)
    for obstacle in occupied:
        if padded.intersects(obstacle): return false
    occupied.append(area)
    return true

func reserve(c,room):
    for p in c.shrines[room]:
        occupied.append(Rect2(p-Vector2(20,48),Vector2(40,50)))
    if c.top and room==c.passage: occupied.append(Rect2(c.far_gate-Vector2(24,51),Vector2(48,54)))
    for pool in c.pools[room]: occupied.append(pool.rect.grow(5))
    if room in c.shafts:
        occupied.append(c.shafts[room].grow(10))
    if room in c.ridges:
        var route=c.ridges[room]
        for h in route.hazards: occupied.append(h.rect)
        occupied.append(Rect2(route.perch-Vector2(18,28),Vector2(36,28)))
        occupied.append(Rect2(route.roost.position+Vector2(22,-28),Vector2(52,28)))
    for p in c.doors[room].values():
        occupied.append(Rect2(p-Vector2(24,51),Vector2(48,54)))
    if c.food[room]!=null:
        occupied.append(Rect2(c.food[room]-Vector2(10,13),Vector2(20,21)))
    var span=80 if overhead else 112
    var sizes=[Vector2(52,33),Vector2(54,25),Vector2(22,56)]
    for prop in c.props[room]:
        var size=sizes[prop[0]] if prop[0]<3 else Vector2(span,span)
        occupied.append(Rect2(prop[1]-Vector2(size.x*.5,size.y),size))
    if overhead:
        cells=c.cells[room]
        occupied.append(Rect2(c.pond(room)-Vector2(34,10),Vector2(68,20)))
    else:
        cells={}
        for shelf in c.ladders[room]+c.terraces[room]:
            occupied.append(Rect2(shelf.position+Vector2(0,9),Vector2(shelf.size.x,4)))

# Reserve a whole cluster before choosing its art. Its small accents can extend
# 0.38 + 0.54/2 of the main sprite width on either side.
func radius(size):
    return ceili(size*.65)+1

func cluster(base,style,size):
    var p=base.round()
    var r=radius(size)
    if overhead:
        # A planting needs solid floor across its entire footprint.
        for x in range(floori((p.x-r)/16),floori((p.x+r)/16)+1):
            if not cells.has(Vector2i(x,floori(p.y/16))): return false
    if not claim(Rect2(p.x-r,p.y-size,r*2,size)): return false
    if not overhead: p.y+=ROOT
    var side=pick([-1,1])
    var choices=ANCHORS[style].duplicate()
    choices.erase(last_anchor)
    last_anchor=pick(choices)
    piece(last_anchor,p,size)
    for s in [-1,1]:
        var h=maxi(10,roundi(size*rng.randf_range(.27,.54)))
        piece(pick(ACCENTS[style]),p+Vector2(s*side*size*.38,0),h)
    if size>=40:
        piece(pick([0,3,7,10]),p+Vector2(side*size*.18,0),roundi(size*.27))
    return true

func plant_shelf(shelf,style):
    var first=pick([-1,1])
    for size in [rng.randi_range(22,31),18]:
        for side in [first,-first]:
            var offset=shelf.size.x*.5-radius(size)-3
            var p=Vector2(shelf.get_center().x+side*offset,shelf.position.y)
            if cluster(p,style,size): return

func hang(shelf,previous):
    var choices=[12,13,14]
    choices.erase(previous)
    var id=pick(choices)
    var side=pick([-1,1])
    for size in [rng.randi_range(25,34),22]:
        var reach=ceili(size*(.5+SWAY))
        for dx in [0,side*20,-side*20]:
            var hook=Vector2(shelf.get_center().x+dx,shelf.position.y+HOOK)
            # Ignore the hidden part of the chain embedded in this shelf.
            var area=Rect2(hook.x-reach,hook.y+13,reach*2,size-11)
            if claim(area):
                piece(id,hook,size)
                return id
    return previous

func compose(g):
    last_anchor=-1
    overhead=g.top
    occupied.clear()
    pieces.clear()
    distant.clear()
    var c=g.cave
    var room=g.checkpoint
    reserve(c,room)
    var bounds=c.rooms[room]
    if c.top and room==c.passage: bounds.end.y=c.gallery.position.y-64
    var boss=room==c.BOSS
    var shape=c.profile[room]
    # Keep generation entirely independent of encounters and attack sequences.
    rng.seed=g.world_seed*1543+g.depth*79+room*31+int(g.top)
    var style=c.layouts[room] if not boss else c.boss_kind
    if g.top:
        if c.structure[room]!=c.CHIMNEY:
            # Follow the actual banks of the curved and folded rooms. Avoid
            # planting along the middle of a bridge or in the gallery.
            var edges=[]
            for cell in cells:
                if (cell.y+1)*16>=bounds.end.y or abs(cell.y-8)<4: continue
                if not cells.has(cell+Vector2i.UP) and cells.has(cell+Vector2i.DOWN):
                    edges.append(Vector2(cell*16)+Vector2(8,28))
            var count=[3,6,10,14][shape]
            while not edges.is_empty() and count>0:
                var p=edges.pop_at(rng.randi_range(0,edges.size()-1))
                if cluster(p,pick([style,1,2]),rng.randi_range(18,28)): count-=1
        for item in c.props[room]:
            if item[0]<4: continue
            var p=item[1]
            for side in [-1,1]:
                var size=rng.randi_range(22,32)
                var at=p+Vector2(side*(44+radius(size)),0)
                if not cluster(at,item[0]-4,size):
                    cluster(p+Vector2(side*29,26),item[0]-4,20)
        if shape in [c.OPEN,c.RAVINE,c.THICKET]:
            for side in [-1,1]:
                for sy in [-1,1]:
                    var edge=Vector2(192+side*135,128+sy*(bounds.size.y*.5-32))
                    cluster(edge,style,rng.randi_range(23,39))
                    if shape==c.THICKET:
                        cluster(Vector2(192+side*248,128+sy*106),style,31)
        elif not boss:
            for side in [-1,1]:
                for sign_y in [-1,1]:
                    var x=bounds.get_center().x+side*(bounds.size.x*.5-98)
                    var y=bounds.get_center().y+sign_y*(bounds.size.y*.5-54)
                    cluster(Vector2(x,y),style,rng.randi_range(33,48))
                    if room!=0:
                        cluster(Vector2(x-side*91,y),pick([style,1,2]),rng.randi_range(22,38))
        return
    # Ruins and trees on the far shore scroll slower than the hanging rock.
    var x=pick([30,130,220])
    while x<bounds.size.x*.45+420:
        distant.append({x=x,size=rng.randi_range(92,156),id=pick([8,9,15,15] if style==3 else [8,9,9,15])})
        x+=rng.randi_range(214,355)
    var shelves=c.ladders[room]+c.terraces[room]
    if room in c.ridges:
        var route=c.ridges[room]
        for ledge in route.ledges+[route.roost]: plant_shelf(ledge,style)
    for shelf in shelves: plant_shelf(shelf,style)
    if not boss:
        x=40
        var end=c.SPIKE_X-50 if room==0 else bounds.end.x-38
        while x<end:
            var flavor=pick([style,style,(style+g.depth)%4])
            if not cluster(Vector2(x,c.FLOOR_Y),flavor,rng.randi_range(29,52)):
                cluster(Vector2(x,c.FLOOR_Y),flavor,19)
            x+=rng.randi_range(67,99)+[94,30,0,-19][shape]
    var previous=-1
    for shelf in shelves:
        if shelf.size.x>=80 and shape!=c.OPEN: previous=hang(shelf,previous)
    # The physical roof occludes this distant layer.
    x=0
    while x<bounds.size.x*.55+390:
        var size=rng.randi_range(46,92)
        distant.append({x=x,size=size,id=13})
        x+=rng.randi_range(65,135)

func parallax(v,origin):
    for item in distant:
        var d=item.size
        var x=roundf(item.x-origin.x*(.55 if item.id==13 else .34))
        if x< -d or x>v.VIEW.x+d: continue
        var shore=223-floorf(origin.y*.21)
        var y=-12 if item.id==13 else shore-d+2
        var tint=Color("7186bfbb") if item.id==13 else Color("505da38c")
        var src=Rect2(item.id%4*64,floori(item.id/4.0)*64,64,64)
        var left=x-floorf(d*.5)
        v.draw_texture_rect_region(v.art.fragments,Rect2(left,y,d,d),src,tint)
        if item.id!=13:
            for i in range(5):
                var offset=roundf(sin(v.visual_time*2+i*2.1)*3)
                var reflection=Rect2(left+offset,shore+i*4,d,-3)
                var band=Rect2(src.position+Vector2(0,61-3*i),Vector2(64,3))
                v.draw_texture_rect_region(v.art.fragments,reflection,band,Color(.24,.42,.72,.42-.07*i))

func draw(v,origin,t,cover=null):
    for item in pieces:
        var q=item.corner-origin
        var size=item.size
        if q.x>v.VIEW.x or q.y>v.VIEW.y or q.x< -size or q.y< -size: continue
        if cover!=null and v.covers_hero(item.corner+Vector2(size*.5,size),size,size):
            cover.append(item)
        else:
            draw_piece(v,item,origin,t)

func draw_piece(v,item,origin,t):
    var q=item.corner-origin
    var size=item.size
    var id=item.id
    var phase=t*1.8+item.phase
    if overhead and size>=18:
        v.draw_texture_rect(v.art.light,Rect2(q.x-size*.18,q.y+size*.81,size*1.36,size*.4),false,Color("06091cb3"))
    if id in [12,14]:
        var swing=sin(phase)*SWAY
        v.draw_set_transform(q+Vector2(floorf(size*.5),0),swing,Vector2(item.flip,1))
        v.draw_texture_rect_region(v.art.fragments,Rect2(-size*.5,0,size,size),item.src,item.tint)
        v.draw_set_transform(Vector2.ZERO)
        q.x-=swing*size*.64
    else:
        v.draw_texture_rect_region(v.art.fragments,Rect2(q,Vector2(size*item.flip,size)),item.src,item.tint)
    if id in GLOW and size>=24:
        var center=q+Vector2(size*.5,size*(.64 if id==14 else .5))
        v.glow(center,size*(.66+.12*sin(phase)),Color(GLOW[id]+"72"))
    elif id in [2,15] and size>=25:
        for j in range(3):
            var age=fposmod(t*.41+item.phase+j*.36,1)
            var mote=q+Vector2((.48+.34*sin(phase+j*4))*size,size*(.7-age*.84))
            v.box(mote.x,mote.y,2,1,Color(1,.78,.51,sin(PI*age)))
