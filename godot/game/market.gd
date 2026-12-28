extends RefCounted

# Owned by the run. Only placement and spells in flight expire at a doorway.
const Abilities=preload("res://game/abilities.gd")
const SPELLS=Abilities.SPELLS
const NOVA=Abilities.NOVA
const FLURRY=Abilities.FLURRY
const COST=[3,5,SPELLS[NOVA].price,SPELLS[FLURRY].price]
const NAMES=["Nectar","Vault key",SPELLS[NOVA].name,SPELLS[FLURRY].name]
const HUES=["ff8e9c","ffd680","8efde7","ffaeeb"]
enum { HASTE, FLIGHT, BLOOM, ECHO }
const UPGRADES=["Haste","Flight","Bloom","Echo"]
const MAX_RANK=2
var upgrades=[0,0,0,0]
var upgrading=false
class Stall:
    var spot=null
    var keys=0

var stall
var keys:
    get: return stall.keys
    set(value): stall.keys=value
var charges=[0,0]
var selected=NOVA
var _sprite
var _remaining=0.0
var _spell=NOVA
var _kind=0
var _power=0
var _caster=-1
var _swings=0
var _cuts=0
var _radius=0
var _center=Vector2.ZERO
var _slashes=[]

func _init(shared=null):
    stall=shared if shared else Stall.new()

func reset_room():
    stall.spot=null
    _remaining=0.0
    _slashes.clear()

func room_for(cave):
    return cave.path[2]

func present(g):
    return (g.checkpoint==room_for(g.cave) or (g.cave.west and g.checkpoint==g.cave.west.outpost)) and g.room_clear()

# Search the central lane or the exposed banks once per
# visit, leaving enough room to trade without touching a door, shrine or trap.
func position(g):
    if stall.spot!=null: return stall.spot
    var c=g.cave
    var room=g.checkpoint
    if c.west and room==c.west.outpost and room in c.routes:
        var plan=c.routes[room]
        return (plan.overhead if g.top else plan.side)[plan.reward]
    var bounds=c.rooms[room]
    var sites=c.shrines[room]+c.doors[room].values()
    var best=-INF
    for x in range(int(bounds.position.x)+48,int(bounds.end.x)-48,8):
        var p=Vector2(x,c.lane_y(room,x)) if g.top else c.footing(room,x)
        if g.top and not c.walkable(room,p): continue
        if not g.top and not c.clear_body(room,p): continue
        var gap=120.0
        for site in sites: gap=minf(gap,p.distance_to(site))
        if room in c.traps:
            gap=minf(gap,absf(x-c.traps[room].x+(26 if g.top else 0)))
        for pool in c.pools[room]:
            gap=minf(gap,p.distance_to(p.clamp(pool.rect.position,pool.rect.end)))
        if gap<64: continue
        for item in c.props[room]:
            gap=minf(gap,p.distance_to(item[1])-(32 if item[0]>=4 else 0))
        var score=gap-p.distance_to(c.spawn(room))*.09
        if score>best:
            best=score
            stall.spot=p
    return stall.spot

func near(g):
    if not present(g) or g.recovery_time>0: return false
    var p=position(g)
    return p!=null and p.distance_to(g.pos)<=30

func has_stock():
    return charges[NOVA]+charges[FLURRY]>0

func cycle():
    if charges[1-selected]>0: selected=1-selected

func swap_hint():
    return "   {swap} To "+NAMES[2+(1-selected)] if charges.min()>0 else ""

func sale(g):
    return posmod(hash(g.world_seed)+g.depth,UPGRADES.size())

func price(g,slot):
    var descent=g.depth-1
    if upgrading:
        var base=7+3*descent if upgrades[slot]==0 else 17+5*descent
        return base-(2 if slot==sale(g) else 0)
    if slot==0: return COST[0]+descent
    # Price reserves from visible inventory. Spending charges lowers the next quote.
    var reserve=keys if slot==1 else floori(charges[slot-2]/2.0)
    return COST[slot]+2*descent+reserve*(2+descent)

func full(g,slot):
    if upgrading: return upgrades[slot]>=MAX_RANK
    return slot==0 and g.hp==g.max_hp

func available(g,slot):
    return not full(g,slot) and g.bag[1]+g.bag[2]+g.bag[3]>=price(g,slot)

func trade(g,index):
    if g.mode!="shop" or index<1 or index>4 or not near(g): return false
    var slot=index-1
    if not available(g,slot):
        g.sound.emit("block")
        return false
    for unit in price(g,slot):
        var most=1
        for i in [2,3]:
            if g.bag[i]>g.bag[most]: most=i
        g.bag[most]-=1
    if upgrading:
        upgrades[slot]+=1
    else:
        match slot:
            0: g.hp=mini(g.hp+3,g.max_hp)
            1: keys+=1
            _:
                selected=slot-2
                charges[selected]+=SPELLS[selected].stock
    g.sound.emit("bell")
    return true

func targets(g,radius):
    var foes=[]
    for f in g.active:
        if g.targetable(f) and f.pos.distance_to(g.pos)<=radius: foes.append(f)
    return foes

func cast(g):
    if g.body()==g.REEFCLAW: return false
    if g.mode!="play" or _remaining>0 or g.recovery_time>0 or g.hit_pause>0 or g.hurt>0: return false
    var spell=SPELLS[selected]
    if charges[selected]<spell.cost: return false
    _radius=spell.reach+spell.get("bloom_reach",0)*upgrades[BLOOM]
    var foes=targets(g,_radius)
    if foes.is_empty():
        g.tell("Move closer to cast")
        return false
    g.awake=true
    _spell=selected
    _remaining=spell.recovery
    _kind=g.attack_type()
    _caster=g.body()
    charges[selected]-=spell.cost
    if charges[selected]==0: cycle()
    _center=g.pos-Vector2(0,10)
    g.sound.emit("magic")
    if spell.effect=="burst":
        g.burst(_center,HUES[2],18)
        for f in foes:
            g.hit(f,spell.power+g.level_bonus()+upgrades[BLOOM],_kind,f.pos-g.pos,g.Hit.SPELL)
            Abilities.snare(f,spell.snare,g.weapon,upgrades[BLOOM])
    else:
        _swings=0
        _cuts=spell.cuts+upgrades[ECHO]
        _power=spell.power+floori(g.level_bonus()/2.0)
        strike(g,foes)
    return true

# Reacquire a living target for each cut. No references survive a kill, and
# switching gear in the forge cannot change the type of a spell mid-flight.
func strike(g,foes):
    _swings+=1
    if foes.is_empty(): return
    var target=foes.front()
    for f in foes:
        if f.pos.distance_squared_to(g.pos)<target.pos.distance_squared_to(g.pos): target=f
    var angle=SPELLS[_spell].angles[_swings-1]
    _slashes.append({at=target.pos-Vector2(0,11*target.scale),angle=angle,time=_remaining})
    g.hit(target,_power,_kind,target.pos-g.pos,g.Hit.SPELL,true,_caster)
    g.sound.emit("blade")

func step(g,dt):
    if _remaining<=0 or g.mode!="play": return
    _remaining=maxf(0,_remaining-dt)
    var spell=SPELLS[_spell]
    if spell.effect=="sequence":
        while _swings<_cuts and spell.recovery-_remaining>=_swings*spell.interval:
            strike(g,targets(g,_radius))
    if _remaining<=0: _slashes.clear()

# A midnight cloak, a berry-red parasol, a pack and a brass lantern.
const PALETTE={
    "#":"130f29","b":"352547","v":"635079","p":"a17e9b",
    "r":"872855","m":"d44263","R":"ff795e","P":"ffcf9e",
    "g":"285265","t":"329783","a":"83df9d","w":"edffd1",
    "o":"a35b35","y":"e59246","Y":"ffe381","s":"54404e"}
const PEDDLER=[
    "                   ###",
    "               ### #a#",
    "               #ta##t#",
    "                ##gt#",
    "             #####g#####",
    "           ##mRRRPRRRRmm##",
    "          #mRRPwwPRRRRPPmm#",
    "         #mRRPwwwPRmmmPwwRm#",
    "        #mRmmmPPmmmmmmmPPmmm#",
    "       #mRPmmmmmrrrmmmrrrmmrm#",
    "      #mPPmmmrrr##########rrrm#",
    "     #mrmrr##bbvvvppppvvvb##rm#",
    "     #r##bvvpvppPPPPPPpppvvb##r#",
    "     ##bvvppppv########pppvvbb##",
    "      ##bbvvv#gb######bg#vvbb#",
    "        #####gt########tg####  ###",
    "        #oy#gtg########gt#    #YYy#",
    "       #oYy#gt##aw##aw##t#   #Yo#Y#",
    "      #oyoy#gt##aa##aa##t#   #y##o#",
    "     #oyyoy#bg##########g#    #oy#",
    "     #yoyyo#v#tggggggggt#v#   #yo#",
    "     #ooyoo#bv#atttttta#vb#  ##YY##",
    "     #yyyy#bvvv##tYYt##vvvb# #yYYy#",
    "     #oYYo#bvppvb#Yo#bvppvb# #YwwY#",
    "    #boyy#bvvvbbv####vbbvvvb##YwwY#",
    "    #booo#bvb#PP#vvvv#PP#bvb##YwwY#",
    "    #oooo#bbb#yy#vppv#yy#bbb##yYYy#",
    "    #yYYy#bbv####vppv####vbb# #yo#",
    "    #oyyo#bvvbbvvvppvvvbbvvb###yo#",
    "    #oooo#bvvbbvvbYYbvvbbvvb#Pyyo#",
    "     #oo#bbvbbvbb#YY#bbvbbvb#yyyo#",
    "     ###bvvbbvbbvv##vvbbvbbvb##yo#",
    "       #bvvbbvbvvb##bvvbvbbvb##yo#",
    "      #vbbbbbbvvbb##bbvvbbbbbv#yo#",
    "     #vppvvvvvvbbb##bbbvvvvvvp#yo#",
    "     ##bbbbbbbb###  ###bbbbbb##yo#",
    "       ###ooyy#        #yyoo# #oo#",
    "        ######          ####  ####"]

func sprite():
    if _sprite==null:
        var image=Image.create(36,PEDDLER.size(),false,Image.FORMAT_RGBA8)
        for y in PEDDLER.size():
            var row=PEDDLER[y]
            for x in row.length():
                if row[x]!=" ": image.set_pixel(x,y,Color(PALETTE[row[x]]))
        _sprite=ImageTexture.create_from_image(image)
    return _sprite

func draw(v):
    var g=v.game
    if present(g) and position(g)!=null:
        var p=(position(g)-v.origin).round()
        if g.world.kin: v.forge_sign(p-Vector2(0,50))
        v.shadow(p,19)
        var lamp=p+Vector2(13,-14)
        v.glow(lamp,46,"ff96446e")
        v.draw_texture(sprite(),p-Vector2(19,38))
        if fposmod(v.visual_time,3.8)<.12:
            v.box(p.x-3,p.y-21,6,2,"130f29")
            v.box(p.x-3,p.y-20,2,1,"83df9d")
            v.box(p.x+1,p.y-20,2,1,"83df9d")
        v.glow(lamp,16+sin(v.visual_time*5)*3,"fff38cad")
        for i in 4:
            var t=fposmod(i*.25+v.visual_time*.5,1)
            v.box(lamp.x+sin(t*6+i)*4,lamp.y-4-t*24,1,1,"ffe381")

func draw_spells(v):
    if _remaining<=0: return
    var left=_remaining+maxf(0,v.game.elapsed-v.visual_time)
    var t=maxf(0,1.0-left/SPELLS[_spell].recovery)
    if _spell==NOVA:
        var p=_center-v.origin
        v.glow(p,_radius,Color(.31,1,.81,.54*(1-t)))
        for i in 12:
            var angle=i*TAU/12.0+t*.28
            var tip=p+Vector2.from_angle(angle)*_radius*(1-pow(1-t,4))
            v.effect(0,tip,t*6,1.5,angle,Color(.63,1,.86,1-t))
            v.effect(7,p.lerp(tip,.86),t*6+1,1.1,angle+PI*.5,Color(.64,1,.9,1-t))
    else:
        for slash in _slashes:
            var age=maxf(0,slash.time-left)/.19
            if age>=1: continue
            v.draw_set_transform((slash.at-v.origin).round(),slash.angle,Vector2.ONE*1.25)
            v.draw_texture_rect_region(v.art.swings,Rect2(-51,-50,102,100),v.swing_cell(1,1+age*4,false,slash.angle>0),Color(1,.75,.94,1-age*age))
            v.draw_set_transform(Vector2.ZERO)

const GLYPHS=[
    [0,0,0,0,0,0,0,0],
    [112,136,136,116,8,20,10,4],
    [24,90,60,231,231,60,90,24],
    [19,38,77,26,52,104,208,160]]

func glyph(v,i,x,y,size=1):
    if i==0:
        v.icon(0,Vector2(x,y),size)
        return
    for row in 8:
        for bit in 8:
            if GLYPHS[i][row]&(128>>bit):
                v.box(x+bit*size,y+row*size,size,size,HUES[i])

func hud(v):
    var show_spells=has_stock() and v.game.body()!=v.game.REEFCLAW
    if not keys and not show_spells: return
    var x=10
    var y=40
    if show_spells:
        # Keep the reserve visible so swapping never needs a menu.
        for slot in [selected,1-selected]:
            if charges[slot]<=0: continue
            var active=slot==selected
            var offset=0 if v.touch.browser else 23
            var width=offset+21+6*str(charges[slot]).length()
            v.box(x-3,y-4,width+4,16,"080d22d9")
            if not v.touch.browser: v.label_at(x,y,"{cast}" if active else "{swap}")
            glyph(v,slot+2,x+offset,y)
            v.label_at(x+offset+12,y,str(charges[slot]),v.IVORY if active and _remaining<=0 else v.DIM)
            if active and _remaining>0: v.box(x,y+10,(width-2)*(1-_remaining/SPELLS[_spell].recovery),1,HUES[slot+2])
            x+=width+6
    if keys:
        v.box(x-3,y-4,30,16,"080d22d9")
        glyph(v,1,x,y)
        v.label_at(x+12,y,str(keys),v.GOLD)

func menu(v):
    var g=v.game
    var keyboard=v.pad.layout()=="keyboard"
    v.panel(8,24,384,202)
    v.label_at(200,39,"Upgrades" if upgrading else "Market",v.AQUA,2,true)
    v.label_at(66,42,"{form} "+("Market" if upgrading else "Upgrades"),v.GOLD)
    v.draw_texture(sprite(),Vector2(21,28))
    for i in range(1,4):
        var x=273+(i-1)*37
        v.part_icon(i,x,42)
        v.label_at(x+12,42,str(g.bag[i]),v.IVORY if g.bag[i] else v.DIM)
    v.box(61,58,318,1,"334964")
    v.label_at(273,64,"Rank" if upgrading else "Bag",v.DIM,1,true)
    v.label_at(351,64,"Any parts",v.DIM,1,true)
    var owned=["%d/%d"%[g.hp,g.max_hp],str(keys),str(charges[0]),str(charges[1])]
    var details=["+3 HP","Open vault","2 casts / Area","2 casts / %d hits"%(4+upgrades[ECHO])]
    if not upgrading: v.label_at(66,64,"Extra stock costs more",v.DIM)
    if upgrading:
        details=["-8% recovery","+20% shot speed","Nova +1 / +20 range","Flurry +1 cut"]
        v.label_at(66,64,"Ranks last the whole run",v.DIM)
    for i in 4:
        var y=86+30*i
        var chosen=not v.touch.browser and not keyboard and v.pad.choice==i+1
        var ready=available(g,i)
        v.box(18,y-9,364,26,"203954" if chosen else "101e35" if i%2==0 else "0c172d")
        if chosen:
            v.box(18,y-9,2,26,v.AQUA)
            v.label_at(26,y,">",v.AQUA)
        elif v.touch.browser: v.label_at(26,y,str(i+1),v.DIM)
        elif keyboard: v.label_at(24,y,"{"+str(i+1)+"}")
        if upgrading and i<2: v.mark("speed" if i==0 else "shot",55,y,HUES[i])
        else: glyph(v,i,51,y-4,2)
        v.label_at(78,y,UPGRADES[i] if upgrading else NAMES[i],HUES[i])
        v.label_at(137 if upgrading else 146,y,details[i],v.IVORY if ready else v.DIM)
        v.label_at(273,y,"%d/%d"%[upgrades[i],MAX_RANK] if upgrading else owned[i],v.IVORY,1,true)
        if not upgrading and i==selected+2 and has_stock(): v.mark("check",298,y,v.AQUA)
        if full(g,i): v.mark("check",347,y,v.AQUA)
        else:
            if upgrading and i==sale(g): v.label_at(305,y,"Sale",v.GOLD)
            v.label_at(351,y,str(price(g,i)),v.GOLD if ready else "ff8976",1,true)
            if not ready: v.mark("lock",367,y,"ff8976")
    v.box(21,195,358,1,"334964")
    if v.touch.browser:
        v.label_at(200,206,"Tap an item below to buy",v.AQUA,1,true)
        return
    var buy="{1} {2} {3} {4}" if keyboard else "{scroll}  {confirm}"
    v.label_at(200,206,buy+" Buy"+swap_hint()+"    {back} Back",v.AQUA,1,true)
