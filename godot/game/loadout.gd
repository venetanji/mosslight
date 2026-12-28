extends RefCounted

const LINE="315458"
const LOW="ff9885"
const CAMP=preload("res://game/camp_view.gd")
const L=preload("res://game/lanterns.gd")

static func ingredients(g,i,missing=false):
    var text=[]
    var cost=g.WEAPONS[i].parts
    for id in [1,2,3]:
        var count=cost.count(id)-(g.bag[id] if missing else 0)
        if count>0: text.append("%d %s"%[count,g.PARTS[id]])
    return " + ".join(text)

static func shot_name(shot):
    if not shot: return ""
    if shot.get("spores",false): return "Root burst"
    if shot.get("targets",1)>1: return "Pierce 3"
    return "Triple shot" if shot.angles.size()>1 else "Dart"

# Describe the actual attack chosen by Abilities.shot, including overrides.
static func synergy(g,i):
    var innate=g.shot(0)
    var shot=g.shot(i)
    if shot:
        if not innate: return shot_name(shot)+" / Ranged Spore hit"
        if innate!=shot: return shot_name(shot)+" replaces "+shot_name(innate)
        return "Keeps "+shot_name(shot)+" / Spore damage"
    if not i: return "Whip uses your form's type"
    if g.body()==g.REEFCLAW: return "Armor / No spells"
    if i==g.Abilities.MAUL: return "Nova + Bloom 1 roots normal foes"
    if g.form==2: return "Half damage taken / Round up"
    if g.form==1: return "Long dash to close the gap"
    return "Parry to refresh your dash" if g.special() else "LV3 Dash reset"

static func matchup(g,i):
    var kind=g.attack_type(i)
    if not kind: return "Gel hits all families equally"
    var types=g.Combat.TYPES
    var strong=types[g.Combat.WEAK.find(kind)]
    var weak=types[g.Combat.RESISTS.find(kind)]
    if g.world.kin: return "Lures + beats %s / Weak vs %s"%[strong,weak]
    return "Strong vs %s / Weak vs %s"%[strong,weak]

static func stats(v,i,x,y,width):
    var g=v.game
    var w=g.WEAPONS[i]
    var values=[g.weapon_power(i),w.reach,g.weapon_cooldown(i)]
    var current=[g.weapon_power(),g.WEAPONS[g.weapon].reach,g.weapon_cooldown(g.weapon)]
    for n in 3:
        var center=x+roundi(width*(n+.5)/3)
        v.label_at(center,y,["Base hit","Reach","Cooldown"][n],v.DIM,1,true)
        var value=["%d"%values[0],"%d px"%values[1],"%.2f s"%values[2]][n]
        var diff=signf(values[n]-current[n])*(-1 if n==2 else 1)
        var tone=v.IVORY if not diff else v.AQUA if diff>0 else LOW
        v.label_at(center,y+15,value,tone,1,true)
        if diff: v.mark("up" if diff>0 else "down",center+22,y+15,tone)

static func key(v,k):
    var pad=v.pad
    if k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
        pad.scroll(1 if k in [KEY_DOWN,KEY_S] else -1,"forge")
        return 0
    if k in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]: return KEY_E
    if k in [KEY_ENTER,KEY_SPACE]: return KEY_Q if not pad.choice else KEY_1+pad.choice-1
    if k==KEY_Q: pad.choice=0
    elif k in [KEY_1,KEY_2,KEY_3]: pad.choice=k-KEY_1+1
    return k

static func forge(v):
    var g=v.game
    var small=v.VIEW.x<540
    var w=376 if small else 534
    var x=(v.VIEW.x-w)/2
    var left=x+19
    var right=x+w-19
    var divider=x+(151 if small else 236)
    var width=right-divider-11
    var mid=divider+11+width/2
    var keyboard=v.pad.layout()=="keyboard"
    v.moss.frame(v,x,40,w,278)
    v.label_at(left,59,"Forge",v.AQUA,2)
    v.label_at(left+73,64,"%d/2"%(g.forge_page+1),v.DIM)
    for part in [1,2,3]:
        var u=right-(4-part)*(73 if small else 83)
        v.part_icon(part,u,63)
        v.label_at(u+13,63,"%s %d"%[g.PARTS[part],g.bag[part]],v.IVORY)
    v.box(left,84,w-38,1,LINE)
    v.label_at(left,97,"Twin parts" if g.forge_page else "Mixed parts",v.GOLD)
    if not small: v.label_at(divider-109,97,"VS "+g.WEAPONS[g.weapon].name,v.DIM)
    var chosen=clampi(v.pad.choice,0,3)
    for row in 4:
        var index=g.forge_index(row)
        var item=g.WEAPONS[index]
        var have=index in g.gear
        var ready=g.can_fuse(index)
        var y=114+row*39
        var focus=chosen==row
        v.box(left,y,divider-left-5,36,"204948" if focus else "0b1a28")
        if focus: v.box(left,y,2,36,v.AQUA)
        var name_x=left+(9 if small else 82)
        if not small:
            if keyboard: v.label_at(left+9,y+14,"{weapon}" if not row else "{%d}"%row)
            v.weapon_art(index,left+53,y+18,45)
        v.label_at(name_x,y+7,item.name,item.color)
        var state="Equipped" if index==g.weapon else "Owned" if have else ingredients(g,index)
        v.label_at(name_x,y+21,state,v.AQUA if have or ready else v.DIM)
        if not have: v.mark("check" if ready else "lock",divider-20,y+8,v.AQUA if ready else LOW)
    var i=g.forge_index(chosen)
    var item=g.WEAPONS[i]
    var kind=g.attack_type(i)
    v.label_at(mid,95,item.name,item.color,2,true)
    var effect=["Form type","Fast cut","Long thrust","Spore dart","Both sides","Heavy push","Triple shot"][i]
    v.label_at(mid,118,g.Combat.TYPES[kind]+" / "+effect,v.IVORY,1,true)
    stats(v,i,divider+11,138,width)
    v.label_at(mid,173,matchup(g,i),v.DIM,1,true)
    v.box(divider+11,188,width,1,LINE)
    v.label_at(mid,198,g.form_name()+" / LV "+str(g.level),v.GOLD,1,true)
    v.label_at(mid,212,synergy(g,i),v.IVORY,1,true)
    var shot=g.shot(i)
    if shot:
        var speed=shot.speed*(1.0+g.Abilities.FLIGHT_STEP*g.market.upgrades[g.market.FLIGHT])
        v.label_at(mid,225,"Shot %d px/s / 1 hit per foe"%roundi(speed),v.DIM,1,true)
    else:
        v.label_at(mid,225,"Melee only",v.DIM,1,true)
    var missing=ingredients(g,i,true)
    var locked=i not in g.gear and missing!=""
    var action="Need "+missing if locked else "Equipped" if i==g.weapon else "Equip" if i in g.gear else "Forge + equip"
    v.box(divider+13,240,width-4,25,"432a34" if locked else "164442")
    v.label_at(mid,249,("" if locked or i==g.weapon else "{confirm} ")+action,LOW if locked else v.AQUA,1,true)
    v.box(left,278,w-38,1,LINE)
    var help=("Up / Down" if keyboard else "{move}")+" Choose    {form} Page    {back} Close"+g.market.swap_hint()
    if v.touch.browser: help="Tap a weapon to preview it"
    v.label_at(x+w/2,292,help,v.AQUA,1,true)

# One scale per stat across equipment. A longer rate bar means faster recovery.
static func meter(v,x,y,width,value,color,steps=8):
    var fill=clampi(roundi(value*width),0,width)
    v.box(x,y,width,6,"294051")
    if fill:
        v.box(x,y,fill,6,color)
        v.box(x,y+4,fill,2,"07102455")
    for k in range(1,steps): v.box(x+roundi(k*width/float(steps)),y,1,6,"0b1b28")

static func reserves(v,x,y):
    var g=v.game
    var ids=g.rotation if g.rotation else g.forms.map(func(family):return g.body(family))
    var step=mini(37,148/ids.size())
    for id in ids:
        var family=(id-1)%3+1 if id else 0
        var tint=g.Combat.TINT[family]
        v.box(x,y,step-1,12,"071024df")
        v.part_icon(family,x+2,y+2)
        meter(v,x+12,y+3,step-14,float(g.body_health(id))/g.body_capacity(id),tint,4)
        if id==g.body(): v.box(x+1,y+11,step-3,1,tint)
        x+=step

static func row(v,x,y,id,title,value,color,steps=8):
    if id=="heart": v.icon(0,Vector2(x,y))
    else: v.mark(id,x,y,color)
    v.label_at(x+13,y,title,v.IVORY)
    meter(v,x+58,y+1,88,value,color,steps)

static func affinities(v,x,y):
    var g=v.game
    var kind=g.attack_type()
    v.part_icon(kind,x,y)
    if not kind:
        v.label_at(x+15,y,"=",v.DIM)
        for i in 3: v.part_icon(i+1,x+32+i*15,y)
        return
    v.mark("up",x+22,y,v.AQUA)
    v.part_icon(g.Combat.WEAK.find(kind),x+34,y)
    v.mark("down",x+56,y,LOW)
    v.part_icon(g.Combat.RESISTS.find(kind),x+68,y)

static func profile(v,x,y):
    var g=v.game
    var w=g.WEAPONS[g.weapon]
    var right=x+166
    v.box(x,y,158,90,"0b1b28")
    v.box(right,y,158,90,"0b1b28")
    CAMP.companion(v,g.body(),1,Vector2(x+25,y+37),v.visual_time)
    v.weapon_art(g.weapon,right+27,y+21,45)
    v.label_at(x+56,y+10,g.form_name(),v.AQUA)
    v.label_at(right+54,y+10,w.name,w.color)
    var id=g.body()
    var action=["parry","skill","parry","attack","skill","cast","parry","skill","dash","attack"][id]
    var prefix="{"+action+"} " if g.special() else "LV3 "
    v.label_at(x+56,y+24,prefix+g.SPECIAL_NAMES[id],v.GOLD if g.special() else v.DIM)
    if g.skills.training:
        for n in 3:
            v.box(x+12+n*10,y+35,8,3,v.GOLD if n<g.level else LINE)
        meter(v,x+56,y+35,92,g.progress_fraction(),v.AQUA,g.next_cost())
    var shot=g.shot(g.weapon)
    var effect=["Form type","Fast cut","Long thrust","Dart","Both sides","Heavy push","Triple shot"][g.weapon]
    if shot: effect="Piercing" if shot.get("targets",1)>1 else shot_name(shot)
    v.label_at(right+54,y+24,effect,v.DIM)
    var left=x+6
    row(v,left,y+43,"heart","Health",float(g.hp)/g.max_hp,"ff807f",g.max_hp)
    row(v,left,y+58,"stride","Move",g.pace()/130.0,v.AQUA)
    if g.world.kin or g.rotation: reserves(v,left,y+72)
    else:
        for n in g.forms.size():
            v.part_icon(g.forms[n],left+n*18,y+74)
            if g.form==g.forms[n]: v.box(left+n*18,y+84,8,1,v.AQUA)
    var fastest=g.Abilities.recovery(g.TWINS,g.market.MAX_RANK)
    row(v,right+6,y+43,"hit","Power",g.weapon_power()/7.0,v.GOLD,7)
    row(v,right+6,y+58,"reach","Reach",w.reach/68.0,"92d5ff")
    row(v,right+6,y+73,"tempo","Rate",fastest/g.weapon_cooldown(g.weapon),"d3afff")
    if g.world.kin:
        var offset=x+4
        for state in 4:
            v.attitude_icon(state,offset,y+105)
            v.label_at(offset+7,y+101,["Kin","Foe","Hunt","Bound"][state],v.IVORY)
            offset+=[35,35,41,0][state]
    else:
        v.label_at(x+6,y+101,"{attack} Strike   {dash} Sprint",v.DIM)
    v.label_at(right+6,y+101,"Matchup",v.DIM)
    affinities(v,right+67,y+101)

static func party_pause(v):
    var x=v.VIEW.x/2
    v.box(0,0,v.VIEW.x,v.VIEW.y,"05091ba5")
    v.moss.frame(v,x-179,84,358,188)
    v.label_at(x-160,103,"Paused",v.AQUA,2)
    v.label_at(x,107,"P%d"%(v.seat+1),v.COLORS[v.seat],1,true)
    v.label_at(x+86,107,"{pause} Resume",v.IVORY)
    profile(v,x-162,130)

static func pause(v):
    var g=v.game
    v.moss.frame(v,141,29,358,293)
    v.label_at(160,48,"Paused",v.AQUA,2)
    v.label_at(251,52,"%02d / %s   LV %d   Seed %d"%[g.depth,g.region_name(),g.level,g.world_seed],v.GOLD)
    v.box(158,72,324,1,LINE)
    profile(v,158,78)
    v.box(158,201,324,1,LINE)
    var quest=L.objective(g)
    if g.checkpoint==g.Cavern.BOSS and not g.cleared: quest=g.lesson()
    elif v.can_teach(): quest="{view} "+("Skip basics" if v.intro else "Replay basics")
    if quest: v.label_at(320,211,quest,v.GOLD,1,true)
    var rows=[["{move} Move","{jump} Jump","{dash} Dash","{door} Use"],
        ["{attack} Strike","{parry} Parry","{form} Form","{skill} Dive" if g.form==1 else "{weapon} Weapon"],
        ["{fuse} Forge","{cast} Cast","{swap} Swap","{mute} "+("Unmute" if v.score.muted else "Mute")]]
    if g.bombs(): rows[1][1]="{parry} Bomb"
    if g.body()==g.REEFCLAW:
        rows[2][1]="{cast} Grapple" if g.special() else "{cast} LV3"
        rows[2][2]="No spells"
    for row in rows.size():
        for col in 4: v.label_at(161+col*82,232+row*17,rows[row][col],v.IVORY)
    v.box(158,281,324,1,LINE)
    var restart="{restart} Restart    {new} New cave" if v.direct else "{restart} Checkpoint    {new} Title"
    v.label_at(161,295,restart,v.DIM)
    v.label_at(402,295,"{pause} Resume",v.AQUA)
    v.pause_map()
    v.label_at(566,303,"{door} Open map",v.GOLD,1,true)
    var options="O Settings    H Minimap    G FX    {F2} Icons" if v.pad.layout()=="keyboard" else "L3 Settings    L3 in play toggles minimap"
    v.label_at(320,333,options,v.DIM,1,true)
    if v.title.settings.reconnect: v.label_at(320,348,v.title.settings.reconnect,v.AQUA,1,true)
