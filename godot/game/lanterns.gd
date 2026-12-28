extends RefCounted

# Each floor keeps its own seven marks. They belong to the expedition,
# while page turns and the optional conversation branch belong to a reader.
enum { NONE, KEEPER, RECORD, NORTH, SOUTH, KILN, CROSSING, LAST }
const WIDTH=7
const LIMIT=1<<(WIDTH*5)
const NAMES=["Iri the ringer","Nim of the ferry","Old Tallow","Sedge","Pip"]
const BODIES=[4,5,3,2,6]
const QUESTS=["Two small bells","A river folded","The borrowed hand","A seed in winter","The last watch"]
const PRIZES=["2 of each part","2 Nova charges","2 Flurry charges","1 max heart","A full heal and both spells"]
const TITLES=["The late summer","The first slime","Borrowed shapes","The shutter","The morning bell"]
const RECORDS=[
    ["For seven weeks the sun stood still. We hung wet sheets above the nests. The last one dried before we could tie the knots.",
    "We planted Nightshade over the well. We asked it for one long night. No one thought to teach a root the length of a night."],
    ["The vine drank the dawn from the well. Every creature left a little of itself in the last clear water.",
    "At midnight the water crawled out. It wore two leaves for ears. We laughed so hard we woke the young."],
    ["A wing remembers the way home. A horn remembers whom it stood before. A spore remembers the shape of a forest.",
    "Essence is that memory. Only the slimes can hold another life without driving their own one out."],
    ["We put five guardians between the vine and the sky. In the dark they forgot which side of the gate they stood on.",
    "Nightshade grew a heart inside the last guardian. Beneath the shell the Nightheart beats once for each stolen morning."],
    ["No single voice can wake the well. Take the essences of wing, horn and spore down to the Nightheart.",
    "Break its rhythm. Let every borrowed voice sound together. The root will hear a forest waking and know that night is over."]]
const MARGINS=[
    "Someone has drawn two little wings in the margin. At dusk we counted shadows on the wall. Tonight we counted one more. We saved you a place.",
    "The stone is worn smooth at shoulder height. Here we stood, horn against horn, while the young crossed the river on our backs.",
    "A ring of mushrooms grows from the letters. We knew you by your footsteps. All the way down the bank our roots were telling us you had come home."]
# Keep each request tied to a person who resisted the crown.
const WITNESSES=[
    "Nightshade took our king. Now his voice comes out of my sister's mouth. See that violet crown? She used to sing.",
    "When the king called, half my passengers stepped into the river. I rowed all night to bring the others home.",
    "I made five crowns for five realms. Nightshade grew through every jewel socket. I would have shut my forge, but a slime brought me a wing.",
    "A violet crown grew between my son's ears. The day you free our king, I want him to come home to an orchard.",
    "Our king still knocks twice before he enters. Then the root inside him speaks. I keep the gate for those two knocks."]
const WITNESS_REPLIES=[
    "She taught me two notes the king could never sing. Ring them for the ones still hiding. Break his crown and the bound will hear us too.",
    "The ones who could still say their names paid me in secrets. I tell them to the water so the river won't forget.",
    "It was mine. I lost it when the forge caught fire. The slime flew with it, then asked for a blade. I lit the kiln again.",
    "We planted it for the bats. My son would leave his window open to hear them eat.",
    "If I hear those two knocks again, I shall lift the bar. Even if it takes both hands."]
const GREET=[
    "Hold still. A little bell is ringing inside you. My sister wore one just like it when we climbed the well.",
    "This river has two faces. Turn your head and a waterfall becomes a path. My ferry has been moored to the wrong face for years.",
    "I used to cast a blade for every hand in the hollow. Then a slime came to my bench and offered me a wing.",
    "Hear that scraping under the ice? I buried the seed of our orchard here. It thinks the frost is a shell.",
    "I promised to take the last watch. I was so small they had to stand me on a stool to see the gate."]
const ASKS=["Your sister","The ferry","The wing","The orchard","The gate"]
const ANSWERS=[
    "She went down to cut the vine. I never heard her climb back. But when the slimes rose, every one of them knew her tune.",
    "My fare was a secret. I had a fine collection. Now I tell them to the water and they come back as rain.",
    "It was mine. I had lost it to the heat. When that slime flew, I felt the wind in a place I thought was gone.",
    "We planted it for the bats. A thousand red pears and never a ripe one for us. I would give a great deal to hear them eat again.",
    "The thing inside keeps time with my pulse. I tried holding my breath once. The whole cave went quiet."]
const NORTH_TEXT=[
    "The bronze lip is worn thin. A high note slips into your chest. Underneath it you can hear someone breathing.",
    "A boat drifts overhead. Its shadow is full of passengers. One of them reaches down to take your hand.",
    "A mould for a hand with no fingers. Someone has scratched a small, determined face into the clay.",
    "The bark is warm beneath the ice. A pear seed turns in its sleep.",
    "On a high ledge a scratch marks the height of a child. Above it are a hundred years of marks at the same height."]
const SOUTH_TEXT=[
    "The low bell has no tongue. You hum into the crack. Something on the other bank hums back.",
    "A wet rope hangs straight up into the sky. When you pull it, the river rolls over in its bed.",
    "A little wing, cast in tin. The joint is so fine that a single breath will set it beating.",
    "The roots have grown around an empty nest. Each twig carries a green bud.",
    "A stool. One leg has been mended with a piece of the gate. Beside it lies a little heap of discarded keys."]
const FINISH=[
    "Two notes, a breath apart. Iri drops the rope. For the first time in years, someone else pulls it.",
    "The river turns. A small boat knocks twice against the landing. Nim has left the far lamp burning for you.",
    "The clay takes the shape of your grip. Old Tallow laughs. Tomorrow, every hand in the hollow will fit this hilt.",
    "A white flower pushes out through the frost. A bat arrives before the last petal opens.",
    "You step onto the stool. A small weight lifts from the wood beside you. Somewhere above, a child is running home."]

static func marked(g,bit,floor_number=g.depth):
    return (g.world.lights & (1<<((floor_number-1)*WIDTH+bit-1)))!=0

static func heart_bonus(g):
    return int(marked(g,KILN,4))

static func complete_count(g):
    var n=0
    for i in 5:
        if marked(g,KILN,i+1): n+=1
    return n

static func site(g,r=g.checkpoint):
    if not g.groves or g.groves.inside: return NONE
    var c=g.cave
    var w=c.west
    if r==0: return KEEPER
    if r==c.path[1]: return RECORD
    if w.hollows:
        if r in w.hollows: return [CROSSING,NORTH,SOUTH,KILN][w.hollows.find(r)]
    else:
        # The original two banks stay intact on resumed and LAN maps.
        if r==w.spring: return KILN
        if r==w.north.back(): return NORTH
        if r==w.south.back(): return SOUTH
        if g.world.symbiosis:
            if r==c.path[-2]: return LAST
            if r==c.path[3]: return CROSSING
    return NONE

static func spot(g):
    var c=g.cave
    var r=g.checkpoint
    if r in c.inscriptions: return c.inscriptions[r]
    if r in c.routes:
        var route=c.routes[r]
        # Another grove or a trader can already own the reward node.
        # The fruit is always on a separate accessible landing.
        var node=route.reward
        if r in g.groves.sites or r==c.west.outpost: node=route.fruit
        c.inscriptions[r]=(route.overhead if g.top else route.side)[node]
        return c.inscriptions[r]
    # Plain chambers and the starter shore have no reserved reward node.
    # Keep a clear approach and leave all higher-priority Use targets free.
    var sites=c.shrines[r]+c.doors[r].values()+[g.groves.portal(g)]
    if g.market.present(g) and g.market.position(g)!=null: sites.append(g.market.position(g))
    var bounds=c.rooms[r]
    var best=-INF
    for x in range(int(bounds.position.x)+36,int(bounds.end.x)-36,8):
        var p=Vector2(x,c.lane_y(r,x)) if g.top else c.footing(r,x)
        if g.top and not c.walkable(r,p): continue
        if not g.top and not c.clear_body(r,p): continue
        var gap=72.0
        for target in sites: gap=minf(gap,p.distance_to(target))
        for pool in c.pools[r]: gap=minf(gap,p.distance_to(p.clamp(pool.rect.position,pool.rect.end)))
        if r in c.traps: gap=minf(gap,absf(x-c.traps[r].x+(26 if g.top else 0)))
        var score=gap-.035*p.distance_to(c.spawn(r))
        if score>best:
            best=score
            c.inscriptions[r]=p
    return c.inscriptions.get(r,Vector2.INF)

static func near(g):
    if not site(g) or not g.ground or not g.room_clear() or g.recovery_time>0: return false
    if g.shrine_index()>=0 or g.near_door()>=0 or g.market.near(g) or g.groves.target(g): return false
    return g.pos.distance_to(spot(g))<=29

static func objective(g):
    if not g.groves: return ""
    if marked(g,KILN): return QUESTS[g.depth-1]+" / Complete"
    if not marked(g,KEEPER): return "Meet "+NAMES[g.depth-1]+" at the start"
    var west="Past west spring" if g.lanterns else "West banks"
    if not marked(g,NORTH) or not marked(g,SOUTH):
        var which="both bells"
        if marked(g,NORTH): which="south bell"
        if marked(g,SOUTH): which="north bell"
        if g.depth==2: which="north in top view" if not marked(g,NORTH) else "south in side view"
        return west+" / "+which
    if g.depth==3 and not g.weapon: return "Equip a forged weapon at the kiln"
    if g.depth==4 and g.groves.CLAIMED not in g.groves.state.values(): return "Claim a bloom in any puzzle grove"
    if g.depth==5 and not g.form: return "Take a creature form to the kiln"
    return "Light the kiln "+("west of the crossing" if g.lanterns else "at the spring")

static func ready(g):
    if not marked(g,KEEPER) or not marked(g,NORTH) or not marked(g,SOUTH): return false
    match g.depth:
        3: return g.weapon!=0
        4: return g.groves.CLAIMED in g.groves.state.values()
        5: return g.form!=0
    return true

static func wrong_view(g,s):
    return g.depth==2 and ((s==NORTH and not g.top) or (s==SOUTH and g.top))

static func heading(g,r=g.checkpoint):
    var i=g.depth-1
    match site(g,r):
        KEEPER: return NAMES[i]
        RECORD: return TITLES[i]
        NORTH: return "North bell"
        SOUTH: return "South bell"
        CROSSING: return "Lantern crossing"
        LAST: return "Before the crown"
    return "Votive kiln"

static func witness(g,line):
    if g.cave.boss_kind==3 and g.depth<=3:
        return line.replace("king","queen").replace("his voice","her voice").replace("his crown","her crown")
    return line

static func reply(g):
    return witness(g,WITNESS_REPLIES[g.depth-1]) if g.world.kin else ANSWERS[g.depth-1]

static func pages(g):
    var i=g.depth-1
    var s=site(g)
    match s:
        KEEPER:
            if marked(g,KILN): return [FINISH[i]]
            var task="Ring the north and south bells "+("beyond the western spring." if g.lanterns else "at the far ends of the west banks.")
            if i==1: task+=" North from above. South from the side."
            if i==2: task+=" Forge a weapon at the market or kiln." if g.world.kin else " Bring a forged weapon."
            if i==3: task+=" First, claim a bloom from any puzzle grove."
            if i==4: task+=" Wear a borrowed shape."
            return [witness(g,WITNESSES[i]) if g.world.kin else GREET[i],task,"Light the kiln "+("west of the crossing" if g.lanterns else "at the spring")+". Your gift will be "+PRIZES[i]+"."]
        RECORD:
            if g.world.kin and g.active.any(func(f): return f.hp>0 and g.friendly(f)):
                return RECORDS[i]+[MARGINS[g.active[0].kind-1]]
            return RECORDS[i]
        LAST:
            var guardian=g.cave.boss_kind if g.depth<=3 else g.depth
            return [["","Vesper falls silent just before the ground sings. Leave the earth on that last beat.",
                "A fault runs through Cairn. Strike it close, or dive through it on borrowed wings.",
                "When Morella blooms, a horn can turn the petals back. A little slime can do it too.",
                "Rimeheart remembers every footprint. Leave the ice before it tightens.",
                "Behind Kilnhorn sleeps the root. Two blows when the kiln burns. Even two small hands can do it."][guardian],
                "One crystal holds one memory. Whoever binds it keeps their old shapes. The gate opens for us all."]
        CROSSING:
            return [RECORDS[i][1],["Ring both bells. Seek the kiln by the western spring.","Shift at a crystal. Read the north bell from above and the south bell from the side.","Bring a forged weapon to the kiln. Any blade will do.","Take the bloom from a puzzle grove before lighting the kiln.","Take a creature form before lighting the kiln. The root must hear a borrowed voice."][i]]
        NORTH,SOUTH:
            if wrong_view(g,s): return ["The bronze is silent. Shift at a crystal. Read this bell in "+("top view." if s==NORTH else "side view.")]
            var text=NORTH_TEXT[i] if s==NORTH else SOUTH_TEXT[i]
            return [text]
        KILN:
            if marked(g,KILN) or ready(g): return [FINISH[i]]
            return ["Ash rises from a hollow in the stone. A line glows beneath it.",objective(g)]
    return []

static func reward(g):
    match g.depth:
        1:
            for part in [1,2,3]: g.bag[part]+=2
        2,3:
            var spell=g.depth-2
            if not g.market.has_stock(): g.market.selected=spell
            g.market.charges[spell]+=2
        4:
            g.max_hp+=1
            if g.hp: g.hp+=1
        5:
            if g.hp: g.rest()
            for spell in 2: g.market.charges[spell]+=2
    g.tell(QUESTS[g.depth-1]+" / "+PRIZES[g.depth-1],3)

static func begin(g):
    g.mode="talk"
    g.page=0
    g.sound.emit("bell")

static func action(g,key):
    if key in [KEY_X,KEY_ESCAPE,KEY_P]:
        g.mode="play"
        return
    var s=site(g)
    if key==KEY_E and s==KEEPER:
        g.page=-g.page-1
        return
    if key not in [KEY_ENTER,KEY_SPACE]: return
    if g.page<0:
        g.page=-g.page-1
        return
    if g.page+1<pages(g).size():
        g.page+=1
        return
    g.mode="play"
    if s==NONE or marked(g,s) or wrong_view(g,s) or (s==KILN and not ready(g)): return
    g.world.lights|=1<<((g.depth-1)*WIDTH+s-1)
    if s==KILN: reward(g)
    else: g.tell(objective(g),3)
    g.sound.emit("feather" if s==KILN else "bell")
    g.story_changed.emit(s==KILN)
