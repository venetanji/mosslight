extends RefCounted

const Regions=preload("res://game/regions.gd")
const ROSE="ff93ac"
const LINE="446681"
const KEY=["You","Boss","Market","Pin","New","Locked","Form","Shift"]

static func flag(v,p):
    v.box(p.x-3,p.y-5,2,11,ROSE)
    v.box(p.x-1,p.y-5,6,5,ROSE)
    v.box(p.x+5,p.y-4,2,3,ROSE)

static func legend(v,i,p):
    match i:
        0: v.current_room_mark(p)
        1: v.icon(5,p-Vector2(4,4))
        2: v.game.market.glyph(v,1,p.x-3,p.y-4)
        3: flag(v,p)
        _: v.exit_mark(p,["new","locked","change","amber"][i-4])
    v.label_at(p.x+14,p.y-4,KEY[i],v.IVORY)

static func terrain(v,m,room):
    var g=v.game
    var c=g.cave
    if room==c.BOSS: return "Floor gate" if g.cleared else "Guardian arena"
    if g.world.kin and c.site_info(room).role=="market": return "Market / Forge"
    if room==g.market.room_for(c): return "Market / Spells and vault keys"
    if room==c.vault: return "Hidden vault"
    var story=g.Lanterns.site(g,room)
    if story:
        var label=g.Lanterns.heading(g,room)
        if g.world.kin and story==g.Lanterns.KILN: label+=" / Forge"
        if g.Lanterns.marked(g,story): label+=" / "+("Lit" if story==g.Lanterns.KILN else "Visited")
        else: label+=" / "+("Speak" if story==g.Lanterns.KEEPER else "Read")
        return label
    var site=m.landmark(c,room)
    if site: return site
    if room==c.passage and c.beyond not in g.visited: return "Shift at the high crystal"
    if room==c.ascent and c.summit_exit not in g.visited: return "Climb in side view"
    if room in c.ridges or (g.top and room!=c.BOSS):
        if room not in g.summit_loot: return "Search the upper ledges"
        if room not in g.wing_loot: return "Glide to a hidden roost"
        return "Both caches found"
    return "Visited"

static func compass(v,m):
    var g=v.game
    if not g.room_clear(): return "Clear foes"
    if m.target==m.here: return "At pin"
    var n=m.next_exit(g)
    if n<0: return "At gate" if g.checkpoint==g.cave.BOSS else "No route"
    var delta=g.cave.grid[n]-g.cave.grid[g.checkpoint]
    var direction="West" if delta.x<0 else "East" if delta.x>0 else "North" if delta.y<0 else "South"
    var state=g.exit_state(g.checkpoint,n)
    if state=="change": return direction+" / "+g.form_name(g.required_form(n))
    if state=="amber": return direction+" / Shift"
    return direction

static func chart(v,m):
    var g=v.game
    var c=g.cave
    var r=m.frame
    v.box(r.position.x,r.position.y,r.size.x,r.size.y,"0b182b")
    for x in range(12,int(r.size.x),20):
        for y in range(12,int(r.size.y),20):
            v.box(r.position.x+x,r.position.y+y,1,1,"29405a")
    for pair in m.edges.values():
        var a=m.point(pair[0])
        var b=m.point(pair[1])
        v.draw_line(a,b,Color(LINE),4)
        v.draw_line(a,b,Color("90adc4"),1)
    for id in m.known:
        var p=m.point(id)
        var room=m.index[id]
        for n in c.links[room]:
            if m.ids.rooms[n] in m.known: continue
            var state=g.exit_state(room,n)
            if state=="fight": continue
            var tip=p+Vector2(c.grid[n]-c.grid[room]).normalized()*minf(30,m.stride*.5)
            v.draw_line(p,tip,Color(v.EXIT_TINT[state]),2)
            v.exit_mark(tip,state)
            if n==c.BOSS: v.icon(5,tip-Vector2(4,4))
    var next=m.next_exit(g)
    if next>=0:
        var d=Vector2(c.grid[next]-c.grid[g.checkpoint]).normalized()
        var start=m.point(m.here)
        var end=start.distance_to(m.point(m.ids.rooms[next])) if m.ids.rooms[next] in m.known else minf(30,m.stride*.5)
        for i in range(12,int(end)-5,6):
            var p=start+d*i
            v.box(p.x-1,p.y-1,3,3,v.GOLD)
    for id in m.known:
        var p=m.point(id)
        if not r.grow(20).has_point(p): continue
        var room=m.index[id]
        var hue=Regions.HUE[c.region(room)]
        v.box(p.x-9,p.y-8,19,17,v.INK)
        if id==m.here: v.current_room_mark(p)
        else:
            v.box(p.x-7,p.y-6,15,13,hue)
            v.box(p.x-5,p.y-4,11,9,"183149")
        if room==c.BOSS: v.icon(5,p-Vector2(4,4))
        elif c.site_info(room).role=="market": g.market.glyph(v,1,p.x-3,p.y-4)
        elif id==m.here: v.box(p.x-2,p.y-2,5,5,v.AQUA)
        elif m.landmark(c,room): v.box(p.x-2,p.y-3,5,7,v.IVORY)
        else: v.box(p.x-1,p.y-1,3,3,hue)
        var site=g.Lanterns.site(g,room)
        if site and not g.Lanterns.marked(g,site):
            v.LanternView.glint(v,p+Vector2(10,-9),3,v.GOLD)
        if id==m.cursor:
            for x in [-1,1]:
                for y in [-1,1]:
                    v.box(p.x+x*11-2,p.y+y*11,5,1,v.GOLD)
                    v.box(p.x+x*13,p.y+y*9,1,5,v.GOLD)
        if id in m.pins:
            flag(v,p+Vector2(11,-12))
            v.label_at(p.x+19,p.y-16,str(m.pins.find(id)+1),ROSE)
    # Mask the chart at the same integer boundaries in both render modes.
    v.box(0,0,v.VIEW.x,r.position.y,v.INK)
    v.box(0,r.end.y,v.VIEW.x,v.VIEW.y-r.end.y,v.INK)
    v.box(0,0,r.position.x,v.VIEW.y,v.INK)
    v.box(r.end.x,0,v.VIEW.x-r.end.x,v.VIEW.y,v.INK)
    v.draw_rect(r,Color(LINE),false,1)

static func draw(v,m):
    var g=v.game
    var c=g.cave
    var mobile=v.touch.browser
    var room=m.index[m.cursor]
    chart(v,m)
    var x=14 if mobile else 20
    v.label_at(x,17,"Floor %02d"%g.depth,v.AQUA,2)
    v.label_at(x+116,21,"%d/%d   Z%d"%[m.known.size(),m.ids.rooms.size(),m.zoom+1],v.DIM)
    var guide="Hints off" if m.guidance()=="Off" else m.guidance()+" / "+compass(v,m)
    v.label_at(v.VIEW.x-(103 if mobile else 129),20,guide,v.GOLD,1,true)
    var y=m.frame.end.y+10 if mobile else 270
    var name=Regions.NAMES[c.region(room)]
    v.label_at(x,y,name,Regions.HUE[c.region(room)],2)
    var tag="You" if m.cursor==m.here else "Room"
    if m.cursor in m.pins: tag="Pin %d"%(m.pins.find(m.cursor)+1)
    v.label_at(x+174,y+4,"%s   %s"%[tag,m.cursor],ROSE if m.cursor in m.pins else v.DIM)
    v.label_at(x,y+23,terrain(v,m,room),v.IVORY)
    if g.groves: v.label_at(x,y+35,g.Lanterns.objective(g),v.GOLD)
    if mobile:
        var wide=v.VIEW.x>v.VIEW.y
        var start=Vector2(398,y+6) if wide else Vector2(25,y+65)
        var spacing=(v.VIEW.x-start.x)/4
        if not wide or spacing>73:
            for i in KEY.size(): legend(v,i,start+Vector2((i%4)*spacing,floori(i/4.0)*21))
        return
    v.panel(446,52,176,251)
    v.label_at(464,66,"Map key",v.AQUA,2)
    for i in KEY.size(): legend(v,i,Vector2(470+(i%2)*76,102+floori(i/2.0)*22))
    v.box(462,186,144,1,LINE)
    var seen=[]
    for id in m.known:
        var region=c.region(m.index[id])
        if region not in seen: seen.append(region)
    # Keep the selected biome in the key even on a larger floor.
    seen.erase(c.region(room))
    seen.push_front(c.region(room))
    var spacing=clampi(96/seen.size(),12,19)
    for i in mini(seen.size(),8):
        var region=seen[i]
        v.box(465,200+i*spacing,9,8,Regions.HUE[region])
        v.label_at(485,200+i*spacing,Regions.NAMES[region],v.IVORY)
    v.box(20,314,600,1,LINE)
    var pan="D-pad" if v.pad.layout()!="keyboard" else "{move}"
    var controls=[pan+" Pan","{weapon} Zoom","{confirm} "+("Unpin" if m.cursor in m.pins else "Pin"),
        "{form} "+("To pin" if m.pins else "Center"),"{attack} Hints","{back} Back"]
    for i in controls.size(): v.label_at(67+i*101,331,controls[i],v.IVORY,1,true)
