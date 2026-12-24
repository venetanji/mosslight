extends "res://tests/test_composed.gd"

# A complete first floor from the normal scene, with no grants, warps
# or disabled encounters. Take opposite branches on the two runs.
func full_run(top):
    scene.start(1002,top)
    g=scene.game
    var w=g.cave.west
    assert(w and g.regional and g.cave.boss_kind==1)
    for i in 42: await step()
    await fight()
    await travel_to(w.fork)
    await fight()
    var gate=w.shortcut.front()
    assert(g.exit_state(w.fork,gate)=="locked" and g.blocked(gate))
    if top:
        await navigate(g.door_position(gate))
        press(KEY_ENTER)
        assert(g.checkpoint==w.fork and g.notice=="Return after Vesper")
    var first=w.south if top else w.north
    var second=(w.north if top else w.south).duplicate()
    second.reverse()
    for room in first+[w.spring]+second:
        await travel_to(room)
        await fight()
        if room==w.spring:
            assert(g.hp==g.max_hp and gate not in g.visited)
            assert(g.market.charges[int(top)]==2 and g.market.charges[int(not top)]==0)
    assert(g.market.charges==[2,2])
    await travel_to(w.fork)
    await travel_to(0)
    print("Both caches ",top," ",g.market.charges," ticks ",ticks)
    var path=g.cave.path
    for i in range(1,path.size()):
        await travel_to(path[i])
        if path[i]==Cavern.BOSS: break
        await fight()
        if i==2:
            var recipe=g.Combat.WEAK[1]
            press(KEY_X)
            press(KEY_1+recipe-1)
            assert(g.weapon==recipe)
    await boss_fight("west")
    assert(g.cleared and g.form==1)
    print("Vesper cleared ",top," ticks ",ticks)
    var back=path.duplicate()
    back.reverse()
    for room in back.slice(1): await travel_to(room)
    if g.top!=top:
        var shrine=g.cave.shrines[0][0]
        if g.top: await return_to_center()
        else: await descend()
        await follow_bank(shrine)
        for i in 70: await step()
        press(KEY_ENTER)
        assert(g.top==top)
    await travel_to(w.fork)
    assert(not g.blocked(gate))
    if top: await travel_to(gate)
    else:
        await shelves(g.cave.routes[w.fork].wing_launch)
        var door=g.door_position(gate)
        press(KEY_SPACE)
        for i in 110:
            if i==26: press(KEY_SPACE)
            var dx=door.x-g.pos.x
            await step(Vector2(signf(dx) if absf(dx)>3 else 0,0))
            if g.ground: break
        assert(g.near_door()==gate and w.fork in g.wing_loot)
        press(KEY_ENTER)
        assert(g.checkpoint==gate)
    await fight()
    for room in w.shortcut.slice(1)+[w.spring]:
        await travel_to(room)
        if not g.room_clear(): await fight()
    var reverse=w.shortcut.duplicate()
    reverse.reverse()
    for room in reverse+[w.fork,0]+path.slice(1): await travel_to(room)
    await walk(g.cave.gate)
    for i in 36: await step()
    press(KEY_ENTER)
    assert(g.depth==2 and not g.cave.west and g.regional)
    print("PASS Western Spring ",top," ticks ",ticks)
