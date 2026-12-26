extends RefCounted

# A separate optional region. Its only connection to the original floor
# is the west door of the tutorial, so no loop can bypass a main-path seal.
const WING=1
var seal=WING
var outpost=-1
var challenge=-1
var fork
var spring
var north=[]
var south=[]
var shortcut=[]
var prizes={}
var width
var first
var hollows=[]

# A junction beyond the spring. Leave the two banks, the sealed shortcut
# and the mandatory guardian path independent of the lantern quest.
func extend(c):
    for i in c.grid.size(): c.grid[i].x+=2
    c.dimensions.x+=2
    for offset in [Vector2i(1,0),Vector2i(1,-1),Vector2i(1,1),Vector2i(2,0)]:
        var room=site(c,width+offset.x,offset.y)
        join(c,spring if not hollows else hollows[0],room)
        hollows.append(room)
    c.champions.append(hollows.back())
    c.trials[hollows[1]]=(c.stage-1)%3
    c.trials[hollows[2]]=c.stage%3


func attach(c,number):
    var pick=RandomNumberGenerator.new()
    pick.seed=number*1069+593
    width=pick.randi_range(3,4)
    first=c.grid.size()
    c.dimensions.x+=width
    for i in first: c.grid[i].x+=width
    fork=site(c,1,0)
    spring=site(c,width,0)
    join(c,0,fork)
    for x in range(1,width+1):
        north.append(site(c,x,-1))
        south.append(site(c,x,1))
        if x>1 and x<width:
            var door=site(c,x,0)
            shortcut.append(door)
            c.locks[door]=WING
    for lane in [north,south,shortcut]:
        var previous=fork
        for room in lane:
            join(c,previous,room)
            previous=room
        join(c,previous,spring)
    # A branch has its own spell cache. Reaching the spring by the other
    # route does not consume this one. Store claims through dead foe IDs.
    prizes[north[pick.randi_range(0,width-1)]]=0
    prizes[south[pick.randi_range(0,width-1)]]=1

func site(c,x,y):
    var room=c.grid.size()
    c.grid.append(c.grid[0]+Vector2i(-x,y))
    c.links.append([])
    return room

func join(c,a,b):
    c.links[a].append(b)
    c.links[b].append(a)

func biome(room):
    # The snow-fed ridge and the wetland meet in the Moonwell basin.
    if room in north: return 3 # Frostpine
    if room in south: return 4 # Amber Fen
    return 12 # Moonwell

func prize(lane):
    for room in lane:
        if room in prizes: return "Nova" if prizes[room]==0 else "Flurry"
    return ""

func landmark(room):
    if room==fork: return "West fork / Nova north / Flurry south"
    if room==spring: return "Western spring"
    if room in shortcut: return "Wing passage"
    if room in prizes: return "Nova cache" if prizes[room]==0 else "Flurry cache"
    return ""

func reward(g):
    if g.checkpoint==spring:
        g.hp=g.max_hp
        g.tell("Western spring / Full heal",2.0)
    elif g.checkpoint in prizes:
        var spell=prizes[g.checkpoint]
        if not g.market.has_stock(): g.market.selected=spell
        g.market.charges[spell]+=2
        g.tell(g.market.NAMES[2+spell]+" +2",2.0)
    elif g.checkpoint==fork:
        g.tell(landmark(fork),2.5)
