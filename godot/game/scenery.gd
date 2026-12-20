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

func pick(options):
    return options[rng.randi_range(0,options.size()-1)]

func piece(id,at,size):
    var hanging=id in [12,13,14]
    var corner=(at-Vector2(size*.5,0 if hanging else size)).round()
    var src=Rect2(id%4*64,floori(id/4.0)*64,64,64)
    var tint=Color("aebcdb") if size>=32 else Color("ced8ef")
    pieces.append({id=id,corner=corner,size=size,src=src,tint=tint,
        flip=pick([-1,1]) if id!=11 else 1,phase=rng.randf_range(0,TAU)})

func cluster(p,style,size):
    var side=pick([-1,1])
    var choices=ANCHORS[style].duplicate()
    choices.erase(last_anchor)
    last_anchor=pick(choices)
    piece(last_anchor,p,size)
    for s in [-1,1]:
        var h=roundi(size*rng.randf_range(.27,.54))
        piece(pick(ACCENTS[style]),p+Vector2(s*side*size*.38,1),h)
    if size>=40:
        piece(pick([0,3,7,10]),p+Vector2(side*size*.18,1),roundi(size*.27))

func compose(g):
    last_anchor=-1
    pieces.clear()
    distant.clear()
    var c=g.cave
    var room=g.checkpoint
    var bounds=c.rooms[room]
    var boss=room==c.BOSS
    # Keep generation entirely independent of encounters and attack sequences.
    rng.seed=g.world_seed*1543+g.depth*79+room*31+int(g.top)
    var style=c.layouts[room] if not boss else c.boss_kind
    if g.top:
        for item in c.props[room]:
            if item[0]<4: continue
            var p=item[1]
            for side in [-1,1]:
                cluster(p+Vector2(side*35,0),item[0]-4,rng.randi_range(21,34))
        if not boss:
            for side in [-1,1]:
                for sign_y in [-1,1]:
                    var x=bounds.get_center().x+side*(bounds.size.x*.5-70)
                    var y=bounds.get_center().y+sign_y*(bounds.size.y*.5-32)
                    cluster(Vector2(x,y),style,rng.randi_range(33,48))
                    if room!=0:
                        cluster(Vector2(x-side*102,y),pick([style,1,2]),rng.randi_range(22,38))
        return
    # Ruins and trees on the far shore scroll slower than the hanging rock.
    var x=pick([30,130,220])
    while x<bounds.size.x*.45+420:
        distant.append({x=x,size=rng.randi_range(92,156),id=pick([8,9,15,15] if style==3 else [8,9,9,15])})
        x+=rng.randi_range(214,355)
    if not boss:
        x=30
        var end=c.SPIKE_X-50 if room==0 else bounds.end.x-34
        while x<end:
            var clear=true
            for door in c.doors[room].values():
                if door.y==c.FLOOR_Y and absf(door.x-x)<48: clear=false
            for item in c.props[room]:
                if item[0]>=4 and absf(item[1].x-x)<39: clear=false
            if clear:
                var flavor=pick([style,style,(style+g.depth)%4])
                cluster(Vector2(x,c.FLOOR_Y),flavor,rng.randi_range(27,54))
            x+=rng.randi_range(77,129)
    for shelf in c.ladders[room]+c.terraces[room]:
        var edge=shelf.position+Vector2(pick([14,shelf.size.x-14]),-2)
        cluster(edge,style,rng.randi_range(19,31))
        var hook=shelf.position+Vector2(shelf.size.x*.5,17)
        piece(pick([12,13,14]),hook,rng.randi_range(22,34))
    # A continuous cave roof sits behind the hanging moss.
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
        var y=-12 if item.id==13 else shore-d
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
    for item in pieces:
        var q=item.corner-origin
        var size=item.size
        if q.x>v.VIEW.x or q.y>v.VIEW.y or q.x< -size or q.y< -size: continue
        var id=item.id
        var phase=t*1.8+item.phase
        if id in [12,14]:
            var swing=sin(phase)*.085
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
