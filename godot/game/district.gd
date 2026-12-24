extends "res://game/western_spring.gd"

# Generate two independent walks down opposite banks. Leave a pocket on
# the inside of one bend for a chamber entered from the sealed crossing.
const Market=preload("res://game/market.gd")
var upgrade
var district_name
var terrain
var dice=RandomNumberGenerator.new()

func attach(c,number):
    dice.seed=number*5129+c.stage*809
    var guardian=c.boss_kind if c.stage<=3 else c.stage
    seal=guardian if c.stage<=3 else (3 if guardian==4 else 2)
    upgrade=guardian-2
    district_name=["","","Stonecutters","Spore gardens","Icebound port","Kiln road"][guardian]
    # Ridge, lowland and settlement, using the established biome rosters.
    terrain=[[],[],[17,9,15],[13,4,11],[3,8,10],[19,6,1]][guardian]
    width=dice.randi_range(3,5)
    first=c.grid.size()
    var offset=Vector2i(width,2-c.grid[0].y)
    for i in first: c.grid[i]+=offset
    c.dimensions+=offset
    c.dimensions.y=maxi(c.dimensions.y,5)
    fork=site(c,1,0)
    spring=site(c,width,0)
    join(c,0,fork)
    var turn=dice.randi_range(2,width-1)
    var bank=1 if dice.randi_range(0,1) else -1
    for x in range(2,width):
        var room=site(c,x,0)
        shortcut.append(room)
        c.locks[room]=seal
    connect_walk(c,shortcut)
    challenge=site(c,turn,bank)
    join(c,shortcut[turn-2],challenge)
    c.trials[challenge]=dice.randi_range(0,2)
    north=grow_bank(c,-1,turn if bank==-1 else -1)
    south=grow_bank(c,1,turn if bank==1 else -1)
    var upper=dice.randi_range(0,1)
    prizes[choose(north)]=upper
    prizes[choose(south)]=1-upper
    # A shop on the longer walk. Its site never shares a prize.
    var lane=north if north.size()>south.size() else south
    outpost=choose(lane.filter(func(r):return r not in prizes))

func choose(items):
    return items[dice.randi_range(0,items.size()-1)]

func grow_bank(c,side,gap):
    var lane=[]
    var row=1
    for x in range(1,width+1):
        # No vertical edge may touch the hidden cell at the inner bend.
        var next=dice.randi_range(1,2)
        if x==gap-1 or x==gap: next=2
        if x==width: next=1
        lane.append(site(c,x,row*side))
        if row!=next:
            row=next
            lane.append(site(c,x,row*side))
    connect_walk(c,lane)
    # Close a second local loop where the walk doubles back on itself.
    var chords=[]
    for i in lane.size():
        for j in range(i+3,lane.size()):
            if (c.grid[lane[i]]-c.grid[lane[j]]).length_squared()==1:
                chords.append([lane[i],lane[j]])
    if chords:
        var pair=choose(chords)
        join(c,pair[0],pair[1])
    return lane

func connect_walk(c,lane):
    var previous=fork
    for room in lane:
        join(c,previous,room)
        previous=room
    join(c,previous,spring)

func biome(room):
    if room in north: return terrain[0]
    if room in south: return terrain[1]
    return terrain[2]

func landmark(room):
    if room==fork: return district_name+" / "+prize(north)+" north / "+prize(south)+" south"
    if room==outpost: return district_name+" / Market"
    if room==spring: return district_name+" / Rest stop"
    if room==challenge: return "Hidden trial / "+Market.UPGRADES[upgrade]
    if room in shortcut: return "Crossing / Look for the side door"
    return super.landmark(room)

func reward(g):
    if g.checkpoint==challenge:
        if g.market.upgrades[upgrade]<Market.MAX_RANK:
            g.market.upgrades[upgrade]+=1
            g.tell(Market.UPGRADES[upgrade]+" +1",2.0)
        else:
            for part in [1,2,3]: g.bag[part]+=2
            g.tell("Fully upgraded / +2 each part",2.0)
    elif g.checkpoint==spring:
        g.hp=g.max_hp
        g.tell("Rest stop / Full heal",2.0)
    elif g.checkpoint==outpost: g.tell("Market open",2.0)
    else: super.reward(g)
