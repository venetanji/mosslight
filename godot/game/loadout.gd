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
    var innate=g.Abilities.shot(0,g.body())
    var shot=g.Abilities.shot(i,g.body())
    if shot:
        if not innate: return shot_name(shot)+" / Ranged Spore hit"
        if innate!=shot: return shot_name(shot)+" replaces "+shot_name(innate)
        return "Keeps "+shot_name(shot)+" / Spore damage"
    if not i: return "Whip uses your form's type"
    if i==g.Abilities.MAUL: return "Nova + Bloom 1 roots normal foes"
    if g.form==2: return "Half damage taken / Round up"
    if g.form==1: return "Long dash to close the gap"
    return "Parry to refresh your dash"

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
    var shot=g.Abilities.shot(i,g.body())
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

static func pause(v):
    var g=v.game
    var i=g.weapon
    var w=g.WEAPONS[i]
    v.moss.frame(v,141,29,358,293)
    v.label_at(160,48,"Paused",v.AQUA,2)
    v.label_at(251,52,"%02d / %s   LV %d   Seed %d"%[g.depth,g.region_name(),g.level,g.world_seed],v.GOLD)
    v.box(158,72,324,1,LINE)
    CAMP.companion(v,g.body(),1,Vector2(185,120),v.visual_time)
    v.label_at(214,83,g.form_name()+"  /  "+w.name,w.color)
    v.label_at(214,98,"Guard to grow a jump pad" if g.form==3 and g.districts else g.TRAITS[g.body()],v.AQUA)
    v.label_at(214,113,synergy(g,i),v.IVORY)
    v.box(158,130,324,32,"0b1b28")
    stats(v,i,158,135,324)
    v.label_at(320,170,g.Combat.TYPES[g.attack_type()]+" melee   /   "+matchup(g,i),v.DIM,1,true)
    var foe=v.nearest_foe()
    var tip="Hold {attack} to keep striking     Hold {dash} to sprint"
    if foe and foe.kind:
        var types=g.Combat.TYPES
        tip="Nearest foe / Use "+types[g.Combat.WEAK[foe.kind]]+"    Resists "+types[g.Combat.RESISTS[foe.kind]]
    if g.world.kin:
        tip="%d%% speed   /   %s"%[g.pace(),"Kin let you pass until struck" if not foe else "Counter types draw pursuit"]
    if g.checkpoint==g.Cavern.BOSS and not g.cleared: tip=g.lesson()
    elif v.can_teach(): tip="{view} "+("Skip basics" if v.intro else "Replay basics")
    v.label_at(320,186,tip,v.IVORY,1,true)
    v.box(158,201,324,1,LINE)
    var quest=L.objective(g)
    if quest: v.label_at(320,211,"Lamps %d/5   "%L.complete_count(g)+quest,v.GOLD,1,true)
    else: v.label_at(320,211,"{door} Interact at doors and crystals",v.GOLD,1,true)
    var rows=[["{move} Move","{jump} Jump","{dash} Dash","{door} Use"],
        ["{attack} Strike","{parry} Parry","{form} Form","{skill} Dive" if g.form==1 else "{weapon} Weapon"],
        ["{fuse} Forge","{cast} Cast","{swap} Swap","{mute} "+("Unmute" if v.score.muted else "Mute")]]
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
