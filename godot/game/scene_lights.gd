extends RefCounted

# Four local sources alongside the player's steady fill. Positions and
# occluders use the same world coordinates in both camera projections.
const LIMIT=4
const FLAME=Color(.52,.27,.08)
const SHIFT=Color(.31,.15,.54)
const NOVA=Color(.10,.52,.36)
const FLURRY=Color(.54,.18,.38)
var sources=PackedVector4Array()
var colors=PackedColorArray()
var bounds=PackedVector4Array()
var count=0
var occlusion=true
var arrival=-1
var fire=[]
var lamps=[]

func _init():
    sources.resize(LIMIT)
    colors.resize(LIMIT)
    bounds.resize(LIMIT)

# Keep the wake on the arrival crystal even if the player dashes away.
func enter(g):
    arrival=g.shrine_index() if g.shift_cd>0 else -1

# Four short cell walks approximate the nearest wall on each axis. A soft
# edge in the existing lighting pass avoids a second mask / screen copy.
func aperture(g,p,radius):
    var c=g.cave
    var cells=c.cells[g.checkpoint]
    var offset=Vector2(0,0 if g.top else c.FLOOR_Y)
    var cell=Vector2i(((p-offset)/c.CELL).floor())
    var limit=Vector4.ONE*radius
    if not occlusion: return limit
    if not cells.has(cell): return Vector4.ZERO
    var local=p-offset-Vector2(cell*c.CELL)
    var distance=Vector4(local.x,local.y,c.CELL-local.x,c.CELL-local.y)
    for i in 4:
        var step=[Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN][i]
        var at=cell
        while distance[i]<radius:
            at+=step
            if not cells.has(at):
                limit[i]=distance[i]
                break
            distance[i]+=c.CELL
    return limit

func add(g,view,p,radius,tint,strength):
    if count==LIMIT or strength<=0 or not view.grow(radius).has_point(p): return
    var q=(p-view.position).round()
    sources[count]=Vector4(q.x,q.y,radius,strength)
    colors[count]=tint
    bounds[count]=aperture(g,p,radius)
    count+=1

func update(mat,g,view,player,t,reduced):
    count=0
    fire.clear()
    var room=g.checkpoint
    var flash=g.guard>0 or g.dive>0 or (g.strike>=2 and g.strike<4)
    mat.set_shader_parameter("source",(player-view.position-Vector2(0,13)).round())
    mat.set_shader_parameter("seconds",0.0 if reduced else t)
    mat.set_shader_parameter("flash",1.0 if flash and not reduced else 0.0)
    if reduced:
        mat.set_shader_parameter("light_count",0)
        return
    # Spells keep their cast position and type after movement or a swap.
    var m=g.market
    if m._remaining>0:
        var left=m._remaining+maxf(0,g.elapsed-t)
        if m._spell==m.NOVA:
            var age=maxf(0,1-left/m.SPELLS[m._spell].recovery)
            add(g,view,m._center,62+age*90,NOVA,1.0-age)
        elif not m._slashes.is_empty():
            var cut=m._slashes.back()
            add(g,view,cut.at,63,FLURRY,1-maxf(0,cut.time-left)/.19)
    var nearby=g.shrine_index()
    if g.shift_cd>0 and arrival>=0:
        var site=g.cave.shrines[room][arrival]
        add(g,view,site-Vector2(0,31),67+g.shift_cd*38,SHIFT,g.shift_cd)
    elif nearby>=0 and g.shift_ready(nearby):
        var site=g.cave.shrines[room][nearby]
        add(g,view,site-Vector2(0,31),62,SHIFT,.40)
    if not g.sparks.is_empty():
        var hit=g.sparks.back()
        add(g,view,hit.point,48,hit.color,.54*(1-hit.age/.18))
    lamps.clear()
    for prop in g.cave.props[room]:
        if prop[0]!=2: continue
        var p=prop[1]-Vector2(0,44)
        if view.grow(108).has_point(p): lamps.append(p)
    var center=view.get_center()
    lamps.sort_custom(func(a,b): return a.distance_squared_to(center)<b.distance_squared_to(center))
    for p in lamps:
        if count==LIMIT: break
        fire.append(p-view.position)
        var flicker=sin(t*8+p.x)+cos(t*12.1+p.y)
        add(g,view,p,97+flicker*4,FLAME,1.0)
    mat.set_shader_parameter("light_count",count)
    if count:
        mat.set_shader_parameter("sources",sources)
        mat.set_shader_parameter("colors",colors)
        mat.set_shader_parameter("bounds",bounds)
