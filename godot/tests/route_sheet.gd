extends SceneTree

# Produce the review sheet directly from the cells used by movement.
const Lab=preload("res://tests/route_run.gd")
var svg=""

func label(x,y,size,value,color="e4f2e7"):
    svg+='<text x="%d" y="%d" font-size="%d" fill="#%s">%s</text>\n'%[x,y,size,color,value]

func plot(g,c,left,y,width,height):
    var graph=g.plan
    var points=graph.overhead if c.top else graph.side
    var r=g.room
    var rect=c.rooms[r]
    var scale=minf(width/rect.size.x,height/rect.size.y)
    var offset=Vector2(left+width*.5,y+height*.5)-rect.get_center()*scale
    svg+='<g transform="translate(%.2f %.2f) scale(%.5f)">\n'%[offset.x,offset.y,scale]
    var mask=""
    var air=c.cells[r]
    for cell in air:
        if c.top:
            if air.has(cell+Vector2i.LEFT): continue
            var n=1
            while air.has(cell+Vector2i.RIGHT*n): n+=1
            mask+="M%d %dh%dv16h-%dz"%[cell.x*16,cell.y*16,n*16,n*16]
        else:
            if air.has(cell+Vector2i.UP): continue
            var h=-cell.y*16
            mask+="M%d %dh16v%dh-16z"%[cell.x*16,c.FLOOR_Y-h,h]
    svg+='<path fill="#244455" d="%s"/>\n'%mask
    var lines=""
    for i in points.size():
        for j in graph.edges[i]:
            if j>i: lines+="M%d %dL%d %d"%[points[i].x,points[i].y,points[j].x,points[j].y]
    svg+='<path fill="none" stroke="#78b8cf" stroke-width="6" d="%s"/>\n'%lines
    var path=""
    for i in graph.route: path+="%d,%d "%[points[i].x,points[i].y]
    svg+='<polyline fill="none" stroke="#e9b86c" stroke-width="9" points="%s"/>\n'%path
    if not c.top:
        for shelf in c.ladders[r]:
            svg+='<rect x="%d" y="%d" width="%d" height="10" fill="#a8d1d6"/>'%[shelf.position.x,shelf.position.y,shelf.size.x]
    for i in points.size():
        var color="9bc7ce"
        var radius=9
        if i in graph.portals:
            color="72f6b6" if i==graph.route[0] else "ff886e"
            radius=22
        if i in graph.shrines:
            color="d8a2ff"
            radius=20
        svg+='<circle cx="%d" cy="%d" r="%d" fill="#%s"/>'%[points[i].x,points[i].y,radius,color]
    svg+="</g>\n"

func _initialize():
    svg='<svg xmlns="http://www.w3.org/2000/svg" width="1440" height="1144" font-family="DejaVu Sans,sans-serif">\n'
    svg+='<rect width="1440" height="1144" fill="#0b1722"/>'
    label(42,54,30,"Mosslight   /   Paired routes")
    label(42,86,16,"Side and overhead collision cells   ·   Each line was replayed in both directions", "98baca")
    label(845,53,16,"Start","72f6b6")
    label(925,53,16,"Door","ff886e")
    label(1005,53,16,"Shrine","d8a2ff")
    label(1100,53,16,"Main path","e9b86c")
    label(1225,53,16,"Other links","78b8cf")
    for index in 6:
        var number=1000+posmod(3826+index*7919,9000)
        var g=Lab.new([],number,false)
        if not g.install():
            push_error(str(number))
            quit(1)
            return
        var p=g.plan
        var x=36+index%2*698
        var y=112+index/2*338
        svg+='<rect x="%d" y="%d" width="670" height="316" rx="14" fill="#122534"/>'%[x,y]
        label(x+20,y+34,19,"Seed %d"%number)
        label(x+180,y+34,15,"%d landings    /    %d independent loops"%[p.nodes.size(),p.cycles()],"9cbdd0")
        plot(g,g.cave,x+20,y+54,340,204)
        plot(g,g.other_cave,x+390,y+54,260,204)
        label(x+20,y+294,15,p.signature(),"e9b86c")
    svg+="</svg>"
    var out=FileAccess.open("res://../preview/route-lab.svg",FileAccess.WRITE)
    out.store_line(svg)
    out.close()
    quit()
