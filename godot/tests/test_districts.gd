extends "res://tests/test_composed.gd"

var detour_ticks=0
var odometer=0
var start_ticks=0

func full_run(top):
    start_ticks=ticks
    detour_ticks=0
    odometer=0
    await super.full_run(top)
    print("PASS districts ",top," ticks ",ticks-start_ticks," detour ",detour_ticks," optional rooms ",odometer)

func fight():
    await super.fight()
    if g.checkpoint!=0 or "--direct" in OS.get_cmdline_user_args(): return
    var before=ticks
    var w=g.cave.west
    var first=w.south if g.top else w.north
    var second=(w.north if g.top else w.south).duplicate()
    second.reverse()
    for room in [w.fork]+first+[w.spring]+second+[w.fork,0]:
        if room not in g.visited: odometer+=1
        await travel_to(room)
        if not g.room_clear(): await super.fight()
        if room==w.fork and g.depth<=3: assert(g.blocked(w.shortcut.front()))
        if room==w.outpost:
            var site=g.market.position(g)
            if g.top: await navigate(site)
            else: await shelves(site)
            press(KEY_ENTER)
            assert(g.mode=="shop")
            press(KEY_X)
        if room==w.spring:
            var top=g.top
            for index in [0,1]:
                var shrine=g.cave.shrines[room][index]
                if g.top: await navigate(shrine)
                else: await shelves(shrine)
                for i in 72: await step()
                press(KEY_ENTER)
                assert(g.top!=top if index==0 else g.top==top)
                assert(g.room_clear() and g.pos==g.cave.shrines[room][index])
        if room==w.fork and g.depth>3 and w.spring in g.visited: await crossing(w)
    detour_ticks+=ticks-before
    print("Loop ",g.depth," ticks ",ticks-before)

func crossing(w):
    var gate=w.shortcut.front()
    var target=g.door_position(gate)
    if g.top: await navigate(target)
    else: await shelves(target)
    for i in 120: await step()
    shift_to(w.seal)
    press(KEY_ENTER)
    assert(g.checkpoint==w.fork)
    press(KEY_L if w.seal==2 else KEY_J)
    for i in 50:
        await step()
        if g.crossing_ready: break
    assert(g.crossing_ready)
    press(KEY_ENTER)
    assert(g.checkpoint==gate)
    var route=w.shortcut.duplicate()
    var rank=g.market.upgrades[w.upgrade]
    for room in route:
        if room!=gate: await travel_to(room)
        odometer+=1
        await super.fight()
        if w.challenge in g.cave.links[room]:
            await travel_to(w.challenge)
            odometer+=1
            await super.fight()
            assert(g.market.upgrades[w.upgrade]==rank+1)
            await travel_to(room)
    await travel_to(w.spring)
    route.reverse()
    for room in route+[w.fork]: await travel_to(room)

func boss_fight(prefix):
    await super.boss_fight(prefix)
    var w=g.cave.west
    if "--direct" in OS.get_cmdline_user_args() or g.depth>3 or w.seal==1: return
    var before=ticks
    var back=g.cave.path.duplicate()
    back.reverse()
    for room in back.slice(1)+[w.fork]: await travel_to(room)
    await crossing(w)
    for room in g.cave.path: await travel_to(room)
    detour_ticks+=ticks-before
    print("Return ",g.depth," ticks ",ticks-before)
