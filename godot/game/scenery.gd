extends RefCounted

# Atlas rows are ground cover, minerals, ruins and hanging plants / lamps / trees.
# Combine large shapes with a related set of smaller plants or stone chips.
const ANCHORS=[[1,3,15],[4,5,6],[8,10,11],[2,3,15]]
const ACCENTS=[[0,1,2,3],[0,4,6,7],[0,3,7,10],[0,1,2,3]]
const GLOW={4:"b062ff",5:"f287ff",6:"ffb042",11:"58eeff",14:"ffab31"}
var rng=RandomNumberGenerator.new()
var pieces=[]
var distant=[]
var anchors=[]
var landmarks=[]
var spring=Vector2.ZERO
# The shelf tile has a solid stone at surface rows 0..3, then sparse vines.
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
    if c.food_sites[room]!=null:
        occupied.append(Rect2(c.food_sites[room]-Vector2(10,13),Vector2(20,21)))
    var span=80 if overhead else 112
    for prop in c.props[room]:
        var size=c.PROP_SIZE[prop[0]] if prop[0]<3 else Vector2(span,span)
        occupied.append(Rect2(prop[1]-Vector2(size.x*.5,size.y),size))
    if overhead:
        cells=c.cells[room]
        if room not in c.banks: occupied.append(Rect2(c.pond(room)-Vector2(34,10),Vector2(68,20)))
    else:
        cells={}
        for shelf in c.ladders[room]+c.terraces[room]:
            occupied.append(Rect2(shelf.position+Vector2(0,9),Vector2(shelf.size.x,4)))

# Cover the widest possible offset plus half the accent's width.
func radius(size):
    return ceili(size*.74)+1

func cluster(base,style,size):
    var p=base.round()
    var r=radius(size)
    if overhead:
        for x in range(floori((p.x-r)/16),floori((p.x+r)/16)+1):
            if not cells.has(Vector2i(x,floori(p.y/16))): return false
    if not claim(Rect2(p.x-r,p.y-size,r*2,size)): return false
    # Generation order and proximity differ at switchbacks and forks.
    var nearby=[]
    for other in anchors:
        if p.distance_squared_to(other.at)<144*144: nearby.append(other.id)
    var choices=ANCHORS[style].filter(func(id): return id not in nearby)
    if choices.is_empty():
        choices=range(12).filter(func(id): return id not in nearby)
    if choices.is_empty(): choices=ANCHORS[style]
    var id=pick(choices)
    anchors.append({id=id,at=p})
    if not overhead: p.y+=ROOT
    piece(id,p,size)
    var side=pick([-1,1])
    var accents=ACCENTS[style].duplicate()
    accents.erase(id)
    var count=pick([0,1,1,2,2,2,3])
    for j in range(count):
        var accent=pick(accents)
        accents.erase(accent)
        var h=roundi(size*rng.randf_range(.32,.54))
        var dx=size*rng.randf_range(.28,.46)
        if j==2:
            h=roundi(size*.3)
            dx=size*.12
        piece(accent,p+Vector2(side*dx,0),maxi(8,h))
        side=-side
    return true

func family_for(c,room):
    var weather=c.Regions.WEATHER[c.region(room)]
    return [0,2,1,1,3,3,2][weather]

# Deal the large art independently of traversal and visit order. The two
# views share a room's main motif, with spare designs for secondary sites.
func landmark_keys(g):
    var c=g.cave
    var art=RandomNumberGenerator.new()
    art.seed=g.world_seed*97+g.depth*331
    var unused=range(12)
    var primary=-1
    for i in range(1,c.grid.size()):
        if i==c.BOSS: continue
        if unused.is_empty(): unused=range(12)
        var family=family_for(c,i)
        var preferred=unused.filter(func(key): return key%4==family)
        var options=preferred if not preferred.is_empty() and art.randf()<.65 else unused
        var key=options[art.randi_range(0,options.size()-1)]
        unused.erase(key)
        if i==g.checkpoint: primary=key
    if unused.is_empty(): unused=range(12)
    unused.erase(primary)
    return [primary,pick(unused)]

# Give larger silhouettes first choice of space. The overhead bank supports
# the feet while the canopy may extend over the wall behind it.
func place_landmarks(g,sites):
    var c=g.cave
    var room=g.checkpoint
    var count=rng.randi_range(1,2)
    var keys=landmark_keys(g)
    var entrances=c.shrines[room]+c.doors[room].values()
    var tries=mini(48,sites.size())
    for attempt in range(tries):
        var p=sites.pop_at(rng.randi_range(0,sites.size()-1))
        var size=pick([60,72,80]) if overhead else pick([72,88,104])
        var area=Rect2(p-Vector2(size/2,size),Vector2.ONE*size)
        # Leave extra space around entrances, especially for stone arches.
        if entrances.any(func(site): return site.distance_to(p)<104): continue
        if landmarks.any(func(mark): return mark.at.distance_to(p)<280): continue
        if not supported(c,room,area) or not claim(area): continue
        landmarks.append({at=p,key=keys[landmarks.size()],size=size})
        if landmarks.size()==count: break

func supported(c,room,area,full=false):
    # The spring samples both rim points, including a seam on the right.
    var end=floori(area.end.x/16)+1 if full else ceili(area.end.x/16)
    for col in range(floori(area.position.x/16),end):
        if overhead:
            var first=area.position.y if full else area.end.y
            for row in range(floori(first/16),floori(area.end.y/16)+1):
                if not cells.has(Vector2i(col,row)): return false
        else:
            if c.ground_y(room,col*16)!=area.end.y: return false
            for y in range(int(area.end.y)-1,int(area.position.y)-1,-16):
                if c.rock(room,Vector2(col*16,y)): return false
    return true

func plant_shelf(shelf,style):
    var first=pick([-1,1])
    for size in [rng.randi_range(22,31),18]:
        for side in [first,-first]:
            var offset=(shelf.size.x*.5-radius(size)-3)*rng.randf_range(.35,1)
            var p=Vector2(shelf.get_center().x+side*offset,shelf.position.y)
            if cluster(p,style,size): return

func hang(shelf,previous):
    var choices=[12,13,14]
    choices.erase(previous)
    var id=pick(choices)
    var side=pick([-1,1])
    for size in [rng.randi_range(25,34),22]:
        var reach=ceili(size*.5)+3
        var offset=rng.randi_range(0,maxi(0,int(shelf.size.x/2)-reach))
        for dx in [side*offset,-side*offset,0]:
            var hook=Vector2(shelf.get_center().x+dx,shelf.position.y+HOOK)
            # Ignore the hidden part of the chain embedded in this shelf.
            var area=Rect2(hook.x-reach,hook.y+13,reach*2,size-11)
            if claim(area):
                piece(id,hook,size)
                return id
    return previous

func compose(g):
    anchors.clear()
    landmarks.clear()
    overhead=g.top
    occupied.clear()
    pieces.clear()
    distant.clear()
    var c=g.cave
    var room=g.checkpoint
    reserve(c,room)
    spring=c.pond(room)
    if room==c.path[2]:
        var shop=g.market.position(g)
        if shop!=null: occupied.append(Rect2(shop-Vector2(22,46),Vector2(44,50)))
    if room in c.traps:
        var center=c.thorn(room,0)
        var y=128 if overhead else c.ground_y(room,center.x)-61
        var radius_y=90 if overhead else 65
        occupied.append(Rect2(center.x-18,y-radius_y,36,radius_y*2))
    var bounds=c.rooms[room]
    if c.top and room==c.passage: bounds.end.y=c.gallery.position.y-64
    var boss=room==c.BOSS
    var shape=c.profile[room]
    # Keep generation entirely independent of encounters and attack sequences.
    rng.seed=g.world_seed*1543+g.depth*79+room*31+int(g.top)
    var style=c.layouts[room] if not boss else c.boss_kind
    # Prefer living forms in wet regions and stone in dry ones. Mix in
    # other families locally so adjacent ledges need not share one motif.
    var family=family_for(c,room)
    if room in c.banks or room in c.floors:
        occupied.append(Rect2(c.spawn(room)-Vector2(17,30),Vector2(34,34)))
        for f in c.foes:
            if f.room==room: occupied.append(Rect2(f.home-Vector2(18,30),Vector2(36,34)))
    if g.top:
        if room in c.banks:
            spring=Vector2.INF
            for attempt in range(16):
                var x=192+rng.randi_range(-220,220)
                var at=Vector2(x,roundf(c.lane_y(room,x))+pick([-36,36]))
                var pool=Rect2(at-Vector2(34,10),Vector2(68,20))
                if supported(c,room,pool,true) and claim(pool):
                    spring=at
                    break
            # Follow the actual banks of the curved and folded rooms. Avoid
            # planting along the middle of a bridge or in the gallery.
            var edges=[]
            var lower=[]
            for cell in cells:
                if (cell.y+1)*16>=bounds.end.y: continue
                var above=cells.has(cell+Vector2i.UP)
                var below=cells.has(cell+Vector2i.DOWN)
                if above==below: continue
                var p=Vector2(cell*16)+Vector2(8,28 if below else 10)
                if absf(p.y-c.lane_y(room,p.x))<(32 if below else 60): continue
                if below: edges.append(p)
                else: lower.append(p)
            place_landmarks(g,edges.duplicate())
            edges.append_array(lower)
            var count=[6,10,14,19][shape]
            while not edges.is_empty() and count>0:
                var p=edges.pop_at(rng.randi_range(0,edges.size()-1))
                var flavor=pick([style,family,rng.randi_range(0,3)])
                if cluster(p,flavor,rng.randi_range(19,38)) or cluster(p,flavor,16): count-=1
            return
        for item in c.props[room]:
            if item[0]<4: continue
            var p=item[1]
            for side in [-1,1]:
                var size=rng.randi_range(22,32)
                var at=p+Vector2(side*(44+radius(size)),0)
                if not cluster(at,item[0]-4,size):
                    cluster(p+Vector2(side*29,26),item[0]-4,20)
        if not boss:
            for side in [-1,1]:
                for sign_y in [-1,1]:
                    var x=bounds.get_center().x+side*(bounds.size.x*.5-98)
                    var y=bounds.get_center().y+sign_y*(bounds.size.y*.5-54)
                    cluster(Vector2(x,y),style,rng.randi_range(33,48))
        return
    # Ruins and trees on the far shore scroll slower than the hanging rock.
    if room in c.floors:
        var sites=[]
        for col in range(4,c.floors[room].size()-3):
            sites.append(Vector2(col*16,c.ground_y(room,col*16)))
        place_landmarks(g,sites)
    var x=rng.randi_range(30,220)
    while x<bounds.size.x*.45+420:
        var choices=[8,9,10,15]
        if not distant.is_empty(): choices.erase(distant.back().id)
        distant.append({x=x,size=rng.randi_range(78,156),id=pick(choices)})
        x+=rng.randi_range(214,355)
    var shelves=c.ladders[room]+c.terraces[room]
    if room in c.ridges:
        var route=c.ridges[room]
        for ledge in route.ledges: plant_shelf(ledge,style)
        if route.roost not in shelves: plant_shelf(route.roost,style)
    for shelf in shelves:
        if rng.randf()<[.42,.58,.76,.9][shape]:
            plant_shelf(shelf,pick([style,family,rng.randi_range(0,3)]))
    if not boss:
        x=rng.randi_range(40,105)
        var end=c.SPIKE_X-50 if room==0 else bounds.end.x-38
        while x<end:
            var flavor=pick([style,family,rng.randi_range(0,3)])
            var y=c.ground_y(room,x)
            for size in [rng.randi_range(29,52),19]:
                if c.ground_y(room,x-radius(size))!=y or c.ground_y(room,x+radius(size))!=y: continue
                if cluster(Vector2(x,y),flavor,size): break
            x+=rng.randi_range(56,122)+[88,32,0,-16][shape]
    var previous=-1
    for shelf in shelves:
        if shelf.size.x>=80 and rng.randf()<[.08,.32,.54,.69][shape]: previous=hang(shelf,previous)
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

func draw(v,origin,t):
    for mark in landmarks:
        var at=mark.at-origin
        if at.x< -mark.size or at.x>v.VIEW.x+mark.size or at.y<0 or at.y>v.VIEW.y+mark.size: continue
        v.landmark(at,mark.key%4,mark.key/4,mark.size)
    for item in pieces:
        var q=item.corner-origin
        var size=item.size
        if q.x>v.VIEW.x or q.y>v.VIEW.y or q.x< -size or q.y< -size: continue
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
        v.paint_prop(v.art.fragments,Rect2(q,Vector2(size*item.flip,size)),item.src,q.y+size,item.tint)
    if id in GLOW and size>=24:
        var center=q+Vector2(size*.5,size*(.64 if id==14 else .5))
        v.glow(center,size*(.66+.12*sin(phase)),Color(GLOW[id]+"72"))
    elif id in [2,15] and size>=25:
        for j in range(3):
            var age=fposmod(t*.41+item.phase+j*.36,1)
            var mote=q+Vector2((.48+.34*sin(phase+j*4))*size,size*(.7-age*.84))
            v.box(mote.x,mote.y,2,1,Color(1,.78,.51,sin(PI*age)))
