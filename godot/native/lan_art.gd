extends RefCounted

# Use the same end tiles, moss tufts and palette as the playable ledges.
const Scenery=preload("res://game/scenery.gd")
var garden=Scenery.new()
var roll=RandomNumberGenerator.new()

func mushroom(v,x,y):
    v.box(x-1,y-7,3,7,"a26139")
    v.box(x,y-6,1,5,"ffe29b")
    v.box(x-6,y-7,13,2,"843c2e")
    v.box(x-5,y-9,11,3,"d76d31")
    v.box(x-3,y-11,7,3,"ffb74e")
    v.box(x-2,y-11,3,1,"fff2ae")
    v.box(x+2,y-9,2,1,"ffe99f")
    v.glow(Vector2(x,y-8),16,"ff922433")

func vine(v,x,y,length,side):
    for j in length:
        var u=x+side*roundi(2*sin(j*.24))
        v.box(u,y+j,2,1,"103334")
        v.box(u,y+j,1,1,"459467")
        if j%7==3:
            var s=side if j%2 else -side
            v.box(u+min(0,4*s),y+j,5,3,"124638")
            v.box(u+min(1,3*s),y+j,3,2,"378653")
            v.box(u+4*s,y+j-1,2,2,"91cc65")
    v.box(x+side*roundi(2*sin((length-1)*.24)),y+length,2,2,"bbdf77")

func frame(v,x,y,w,h,focus=true):
    var rim="64c898" if focus else "406365"
    v.box(x+3,y+4,w-6,h,"040f19cc")
    v.box(x,y+3,w,h-6,"112837")
    v.box(x+3,y,w-6,h,"192f3e")
    v.box(x+2,y+2,w-4,h-4,rim)
    v.box(x+3,y+3,w-6,h-6,"0a222a" if focus else "091827")
    v.box(x+4,y+4,w-8,3,"183d3b" if focus else "122638")
    v.box(x+4,y+h-6,w-8,2,"143634")
    roll.seed=541+w*17
    for side in [-1,1]:
        var edge=x+3 if side==1 else x+w-3
        var length=69 if side==1 else 51
        for j in range(6,length,9):
            garden.cushion(v,Vector2(edge+side*j,y+1),roll,true)
        garden.end_tile(v,garden.LIP,Vector2(edge,y-3),side)
        garden.end_tile(v,garden.CROWN,Vector2(edge+side*8,y-10),side)
        garden.end_tile(v,garden.UNDERCUT,Vector2(edge,y+h-8),side)
        vine(v,edge-side*2,y+4,mini(h-10,22 if side==1 else 38),side)
        garden.cushion(v,Vector2(edge+side*8,y+h-3),roll,true)
    garden.end_tile(v,garden.TENDRIL,Vector2(x+w-22,y),-1)
    for j in range(4):
        garden.cushion(v,Vector2(x+w-46-j*7,y+h-2),roll,true)
    mushroom(v,x+w-40,y-2)
    vine(v,x+w-8,y+2,16,-1)

func signal_bars(v,x,y,lit,age):
    for i in 3:
        var h=4+i*4
        var on=lit or i<=int(age*3)%5-2
        v.box(x+i*5,y+12-h,3,h,"aee881" if on else "345752")
    if lit: v.glow(Vector2(x+6,y+6),16,"87ffd038")
