extends SceneTree

# Review diagram from the playable graph, including undiscovered sites.
const Run=preload("res://game/run.gd")
const NORTH="83cfff"
const SOUTH="ffbf70"
const SHORT="ce99ff"
const SPRING="6feabf"
const INK="101c29"
var districts="--districts" in OS.get_cmdline_user_args()
var svg=""

func label(x,y,size,value,color="e4f2e7"):
    svg+='<text x="%d" y="%d" font-size="%d" fill="#%s">%s</text>\n'%[x,y,size,color,value]

func panel(c,x,y,number):
    var w=c.west
    svg+='<rect x="%d" y="%d" width="574" height="294" rx="14" fill="#152937"/>\n'%[x,y]
    label(x+24,y+36,21,"Seed %d"%number)
    label(x+208,y+35,16,"Floor %d    /    %d western rooms"%[c.stage,c.grid.size()-w.first],"a4c2d1")
    var points=[]
    var gap=48 if districts else 60
    var start=Vector2(x+287,y+169)-Vector2(c.dimensions-Vector2i.ONE)*gap/2
    for p in c.grid: points.append(start+Vector2(p)*gap)
    for i in c.grid.size():
        for j in c.links[i]:
            if j<i: continue
            var tint="527287"
            if i in w.north or j in w.north: tint=NORTH
            if i in w.south or j in w.south: tint=SOUTH
            if i in w.shortcut or j in w.shortcut: tint=SHORT
            if i==0 and j==w.fork: tint=SPRING
            svg+='<path stroke="#%s" stroke-width="4" d="M%d %dL%d %d"/>\n'%[tint,points[i].x,points[i].y,points[j].x,points[j].y]
    for i in c.grid.size():
        var p=points[i]
        var tint="7798a9"
        var mark=""
        if i in w.north: tint=NORTH
        if i in w.south: tint=SOUTH
        if i in w.shortcut: tint=SHORT
        if i==w.outpost: mark="M"
        if i==w.challenge:
            tint=SHORT
            mark="T"
        if i in w.prizes: mark="N" if w.prizes[i]==0 else "F"
        if i==w.spring:
            tint=SPRING
            mark="S"
        if i==w.fork: tint=SPRING
        if i==0:
            tint="f3f6e5"
            mark="0"
        if i==c.BOSS:
            tint="ff897a"
            mark="G" if districts else "V"
        svg+='<circle cx="%d" cy="%d" r="%d" fill="#%s"/>\n'%[p.x,p.y,14 if mark else 7,tint]
        if mark: label(p.x-5,p.y+5,15,mark,INK)

func _initialize():
    svg='<svg xmlns="http://www.w3.org/2000/svg" width="1240" height="804" font-family="DejaVu Sans">\n'
    svg+='<rect width="1240" height="804" fill="#0b1722"/>'
    label(36,52,30,"Mosslight   /   District routes" if districts else "Mosslight   /   Western Spring")
    if districts:
        label(36,94,17,"N   Nova     F   Flurry     S   Rest stop     M   Market     T   Trial     0   Entrance     G   Guardian")
        label(944,94,17,"Form passage",SHORT)
    else:
        label(36,94,17,"N   Nova",NORTH)
        label(175,94,17,"F   Flurry",SOUTH)
        label(320,94,17,"S   Spring",SPRING)
        label(470,94,17,"Duskwing passage",SHORT)
        label(710,94,17,"0   Entrance")
        label(900,94,17,"V   Vesper","ff897a")
        label(1060,94,17,"Other rooms","8faebe")
    var chosen={}
    for i in 16:
        var number=1000+posmod(2+7919*i,9000)
        var g=Run.new([],number,false)
        g.depth=g.cave.order.find(1)+1
        if districts: g.depth=[2,5,3,4][i]
        g.with_regions(districts)
        var key=[g.depth,g.cave.west.width]
        if key in chosen: continue
        var n=chosen.size()
        panel(g.cave,36+n%2*594,124+n/2*312,number)
        chosen[key]=true
        if chosen.size()==4: break
    assert(chosen.size()==4)
    label(36,770,16,"Each dot is one room. The in-game map reveals connections as you explore.","9cbdd0")
    var out=FileAccess.open("res://../preview/districts.svg" if districts else "res://../preview/western-spring.svg",FileAccess.WRITE)
    out.store_line(svg+"</svg>")
    out.close()
    quit()
