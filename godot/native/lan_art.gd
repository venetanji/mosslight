extends "res://game/moss_frame.gd"

func signal_bars(v,x,y,lit,age):
    for i in 3:
        var h=4+i*4
        var on=lit or i<=int(age*3)%5-2
        v.box(x+i*5,y+12-h,3,h,"aee881" if on else "345752")
    if lit: v.glow(Vector2(x+6,y+6),16,"87ffd038")
