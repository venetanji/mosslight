extends RefCounted

const L=preload("res://game/lanterns.gd")
const Camp=preload("res://game/camp_view.gd")
const MINT="a7ffd5"
const AMBER="ffce78"

static func glint(v,p,size,tint):
    for i in size:
        v.box(p.x-size+i+1,p.y-i,2*(size-i)-1,1,tint)
        v.box(p.x-size+i+1,p.y+i,2*(size-i)-1,1,tint)

static func pillar(v,p,s,lit):
    var x=p.x
    var y=p.y
    var col=MINT if lit else AMBER
    var t=v.visual_time+v.reading_time
    var pulse=sin(t*3)
    v.shadow(p,16)
    v.glow(p-Vector2(0,21),42+3*pulse,col+"55")
    # The fluted stone and the line of light share the same foot in both views.
    for step in 3:
        var half=14-step*2
        v.box(x-half,y-step*3-3,2*half,4,"111b30")
        v.box(x-half+1,y-step*3-3,2*half-2,1,"668790")
        v.box(x-half+1,y-step*3-2,half+3,1,"354b61")
    v.box(x-9,y-32,18,24,"101b2b")
    v.box(x-8,y-32,16,23,"334357")
    v.box(x-7,y-32,3,23,"617687")
    v.box(x-4,y-31,9,22,"122436")
    v.box(x+6,y-31,1,21,"476068")
    v.box(x-11,y-35,22,5,"172237")
    v.box(x-10,y-35,20,2,"749398")
    v.box(x-8,y-33,13,2,"41566c")
    for i in 4:
        v.box(x-10+3*i,y-36,4,2,"447955")
        v.box(x-10+3*i,y-37-i%2,3,2,"84bf67")
    v.box(x-9,y-34,2,9,"38865f")
    v.box(x-7,y-28,2,3,"82d36f")
    for i in 3:
        v.box(x+6-i*2,y-11+i,3,2,"42a373")
    v.box(x,y-26,1,15,col)
    for side in [-1,1]:
        for i in 4: v.box(x+side*i,y-18-i,1,2,col)
    glint(v,Vector2(x,y-25),3,col)
    glint(v,Vector2(x,y-25),1,"ffffff")
    if s in [L.NORTH,L.SOUTH]:
        v.box(x-5,y-44,11,7,"bc743e")
        v.box(x-3,y-46,7,7,AMBER)
        v.box(x-7,y-39,15,2,AMBER)
        v.box(x-1,y-48,3,2,"fff6aa")
    elif s==L.KILN:
        for i in 7:
            var h=roundi(7+6*cos(i*.8+t*5))
            v.box(x-6+i*2,y-36-h,2,h,col)
        v.glow(p-Vector2(0,43),24,col+"9a")
    else:
        glint(v,p-Vector2(0,44+pulse*2),5,col)
        glint(v,p-Vector2(0,44+pulse*2),3,v.INK)

static func draw(v):
    var g=v.game
    var s=L.site(g)
    if not s or not g.room_clear(): return
    var p=(L.spot(g)-v.origin).round()
    if not Rect2(-36,0,v.VIEW.x+72,v.VIEW.y+64).has_point(p): return
    if s==L.KEEPER:
        v.shadow(p,16)
        v.glow(p-Vector2(0,16),43,"ffe7885f")
        Camp.companion(v,L.BODIES[g.depth-1],-1 if g.pos.x<p.x else 1,p,v.visual_time+v.reading_time)
        glint(v,p-Vector2(0,45+sin(v.visual_time*3)*2),4,MINT if L.marked(g,s) else AMBER)
    else: pillar(v,p,s,L.marked(g,s))
    if g.world.kin and s==L.KILN: v.forge_sign(p-Vector2(0,65))
    if not v.fx.reduced:
        for j in 6:
            var t=fposmod((v.visual_time+v.reading_time)*.44+j*.17,1)
            var x=p.x+(14+4*t)*sin(j*11+t)
            v.box(x,p.y-58*t,1,2,Color(AMBER,sin(t*PI)))

static func hint(v):
    var g=v.game
    var s=L.site(g)
    if not s or not g.room_clear() or g.timeout>0 or v.intro or L.near(g): return
    if L.marked(g,s) or not g.ground: return
    var diff=L.spot(g)-g.pos
    var dir="west" if diff.x<0 else "east"
    if absf(diff.y)>absf(diff.x): dir="above" if diff.y<0 else "below"
    var text=("Speak" if s==L.KEEPER else "Read")+" / "+L.heading(g)+" / "+dir
    var y=56 if g.world.kin else 46 if g.world.party else 29
    v.box(7,y-3,10+6*text.length(),14,"091526de")
    v.label_at(12,y,text,v.GOLD)

static func lines(msg,n):
    var result=[""]
    for word in msg.split(" "):
        if result[-1].length()+word.length()+1>n: result.append("")
        if result[-1]: result[-1]+=" "
        result[-1]+=word
    return result

static func dialogue(v):
    var g=v.game
    var i=g.depth-1
    var s=L.site(g)
    var pages=L.pages(g)
    if not pages: return
    var ask=g.page<0
    var message=L.reply(g) if ask else pages[mini(g.page,pages.size()-1)]
    var w=mini(v.VIEW.x-24,490)
    var x=(v.VIEW.x-w)/2
    var y=193 if g.pos.y-v.origin.y<215 else 40
    var tint=v.GOLD if s==L.KEEPER else v.AQUA
    v.moss.frame(v,x,y,w,136)
    var p=Vector2(x+42,y+85)
    v.glow(p-Vector2(0,14),36,tint+"44")
    if s==L.KEEPER: Camp.companion(v,L.BODIES[i],1,p,v.visual_time+v.reading_time)
    else: pillar(v,p,s,true)
    v.box(x+78,y+18,1,78,"30615c")
    var left=x+92
    v.label_at(left,y+17,L.heading(g),tint,2)
    if s==L.KEEPER: v.label_at(left+1,y+34,L.QUESTS[i],v.DIM)
    if not ask: v.label_at(x+w-41,y+20,"%d/%d"%[g.page+1,pages.size()],v.DIM)
    var rows=lines(message,floori((w-110)/6.0))
    for j in rows.size(): v.label_at(left,y+(49 if s==L.KEEPER else 44)+j*12,rows[j],v.IVORY)
    v.box(x+19,y+101,w-38,1,"30615c")
    var last=g.page==pages.size()-1
    var next="Return" if ask else "Next" if not last else "Done"
    if last and s==L.KEEPER and not L.marked(g,s): next="Accept quest"
    if last and s==L.KILN and L.ready(g) and not L.marked(g,s): next="Light kiln"
    if not ask and s==L.KEEPER: v.label_at(x+19,y+114,"{form} Ask / "+L.ASKS[i],v.GOLD)
    else: v.label_at(x+19,y+114,L.QUESTS[i] if s!=L.RECORD else "Stone record",v.DIM)
    v.label_at(x+w-130,y+114,"{confirm} "+next,v.AQUA,1,true)
    v.label_at(x+w-50,y+114,"{back} Leave",v.DIM,1,true)
