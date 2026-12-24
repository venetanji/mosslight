extends RefCounted

const Regions=preload("res://game/regions.gd")
const WIND=[0,7,0,11,-40,-17,57]
const FALL=[-7,-21,-16,22,182,18,-6]
const STRIDE=72
const LIMIT=48
const DRIPS=6
var emitted=0

# One repeatable emitter per world square. Each fades at its own cycle
# boundary. A camera move changes only the visible subset, never the phase.
func draw(v,g,cam,t,reduced):
    emitted=0
    if reduced: return
    var c=g.cave
    var room=g.checkpoint
    var id=c.region(room)
    var style=Regions.WEATHER[id]
    var hue=Color(Regions.HUE[id])
    var cells=c.cells[room]
    var offset=Vector2(0,0 if g.top else c.FLOOR_Y)
    var visible=Rect2(cam,v.VIEW).grow(6)
    if not g.top and id in [0,2,4,12,18]:
        drips(v,c,room,visible,cam,t,hue)
    var first=Vector2i((visible.position/STRIDE).floor())-Vector2i.ONE
    var end=Vector2i((visible.end/STRIDE).ceil())+Vector2i.ONE
    var gust=sin(t*1.35+room)*7+sin(t*.57)*4
    var seed_id=g.world_seed+room*733
    var velocity=Vector2(WIND[style],FALL[style])
    var rate=maxf(absf(velocity.x),absf(velocity.y))/STRIDE
    for y in range(first.y,end.y):
        for x in range(first.x,end.x):
            if emitted>=LIMIT: return
            var n=posmod(hash(Vector3i(x,y,seed_id)),65521)
            var speed=.8+(n%8)*.07
            var time=t*speed
            var age=fposmod(time*rate+n*.021,1)
            var drift=sin(time+n)*5+gust*age
            var pos=Vector2(x*STRIDE+n%STRIDE,y*STRIDE+(n/STRIDE)%STRIDE)
            pos+=velocity*(age-.5)/rate
            pos.x+=drift
            if not visible.has_point(pos): continue
            var at=Vector2i(((pos-offset)/c.CELL).floor())
            if not cells.has(at): continue
            var q=(pos-cam).round()
            var alpha=sin(PI*age)*.42
            emitted+=1
            match style:
                Regions.RAIN:
                    var ground=offset.y+(at.y+1)*c.CELL-cam.y
                    if g.top and age>.78:
                        ripple(v,q,(age-.78)/.22,hue)
                    elif not g.top and ground-q.y<=7 and not cells.has(at+Vector2i.DOWN):
                        ripple(v,Vector2(q.x,ground-1),1-(ground-q.y)/8,hue)
                    else:
                        v.box(q.x,q.y,1,4,Color(hue,alpha*.65))
                        v.box(q.x-1,q.y+4,1,3,Color(hue,alpha*.48))
                Regions.MOTES:
                    if n%4==0:
                        var pulse=.5+.5*sin(time*3+n)
                        v.box(q.x-1,q.y-1,4,4,Color(hue,.16*pulse*alpha))
                        v.box(q.x,q.y,2,2,Color("d3f794",alpha*(1+pulse)))
                    else: v.box(q.x,q.y,1,1,Color(hue,alpha))
                Regions.BUBBLES:
                    v.box(q.x,q.y,1,1,Color(hue,alpha))
                    if n%5==0:
                        v.box(q.x+1,q.y-1,2,1,Color(hue,alpha))
                        v.box(q.x+3,q.y,1,2,Color(hue,alpha))
                        v.box(q.x+1,q.y+2,2,1,Color(hue,alpha))
                Regions.PETALS:
                    v.box(q.x,q.y,2,1,Color(hue,alpha))
                    v.box(q.x+signf(drift),q.y+1,2,1,Color(hue,alpha))
                _:
                    var d=2 if n%5==0 and style==Regions.SNOW else 1
                    v.box(q.x,q.y,d,d,Color(hue.lerp(Color.WHITE,.36),alpha))

# Only let a bead fall from a solid ceiling into excavated cells. The
# maximum fall is three tiles, including the portion above the camera.
func drips(v,c,room,visible,cam,t,hue):
    var cells=c.cells[room]
    var first=floori((visible.position.y-c.FLOOR_Y-48)/16)
    var end=ceili((visible.end.y-c.FLOOR_Y)/16)
    for col in range(floori(visible.position.x/80),ceili(visible.end.x/80)):
        var x=col*5+posmod(col*7+room,5)
        for y in range(first,end):
            var cell=Vector2i(x,y)
            if not cells.has(cell) or cells.has(cell+Vector2i.UP): continue
            var age=fposmod(t*.62+col*.381+y*.73,1)
            if age>.72: continue
            var height=0
            while height<3 and cells.has(cell+Vector2i.DOWN*height): height+=1
            var fall=pow(maxf(0,age-.22)*2,2)
            var p=Vector2(x*16+8,c.FLOOR_Y+y*16+height*16*fall)-cam
            if not visible.has_point(p): continue
            v.box(p.x,p.y,1,2+fall*2,Color(hue,.64*(1-fall)))
            emitted+=1
            if emitted>=DRIPS: return

func ripple(v,p,age,hue):
    var r=1+roundi(age*4)
    for side in [-1,1]:
        v.box(p.x+side*r,p.y-roundi(8*age*(1-age)),2,1,Color(hue,.72*(1-age)))
    v.box(p.x-r,p.y,r*2,1,Color(hue,.36*(1-age)))
