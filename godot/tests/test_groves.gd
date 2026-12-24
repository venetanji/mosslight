extends "res://tests/test_composed.gd"

func climb(room,count=99):
    # Seed 1002's shuffled start has a high island before the fruit shelf.
    if room==0 and g.cave.entrance==4 and count==2:
        var x=g.cave.spawn(0).x
        await walk(g.cave.footing(0,x))
        await jump_to(g.cave.shrines[0][1])
        if g.cave.food[0]!=null: await walk(g.cave.food[0])
        return
    await super.climb(room,count)

func stroll(x):
    for i in 260:
        var d=g.groves.origin.x+x-g.pos.x
        await step(Vector2(signf(d) if absf(d)>3 else 0,0))
        if absf(d)<=3 and g.ground: return
    await fail("grove walk "+str(x))

func use_site(target):
    if g.top: await navigate(target)
    else: await shelves(target)
    for i in 72: await step()
    press(KEY_ENTER)

func frame():
    scene.queue_redraw()
    await process_frame
    await process_frame

func pad_button(button,down):
    var event=InputEventJoypadButton.new()
    event.device=0
    event.button_index=button
    event.pressed=down
    scene._input(event)

func push_track(p,room):
    scene.pad.select(0)
    if g.top:
        # The old centre-only reach check stranded the player at either edge.
        for i in 30: await step(Vector2.UP)
        assert(g.pos.y-p.origin.y < -30)
    pad_button(JOY_BUTTON_DPAD_RIGHT,true)
    for i in 3:
        for tick in 36: await step(scene.pad.movement())
        assert(p.target(g)=="Push" and scene.touch.use_label(g)=="Push")
        assert(scene.interaction()[0]=="door")
        assert(g.pos.x-p.origin.x<=p.weight(i)-6)
        pad_button(JOY_BUTTON_Y,true)
        pad_button(JOY_BUTTON_Y,false)
        assert(p.step_at(room)==i+1 and p.target(g)=="")
        if g.top and i==0:
            for tick in 55: await step(Vector2.DOWN)
            assert(g.pos.y-p.origin.y>30)
    pad_button(JOY_BUTTON_DPAD_RIGHT,false)
    if g.top:
        for tick in 30:
            if g.pos.y-p.origin.y<=1: break
            await step(Vector2.UP)
    scene.pad.select(-1)

func puzzle():
    var room=g.checkpoint
    var p=g.groves
    var site=p.sites[room]
    var top=g.top
    await use_site(p.portal(g))
    assert(p.inside)
    await frame()
    for i in 100: await step(Vector2.RIGHT,false,true)
    assert(g.pos.x-p.origin.x<304)
    match site.kind:
        p.STONE:
            await push_track(p,room)
        p.SEEDS:
            await stroll(p.STATIONS[p.pattern[1]])
            press(KEY_ENTER)
            assert(p.step_at(room)==0)
            for i in p.pattern:
                await stroll(p.STATIONS[i])
                assert(scene.touch.use_label(g)=="Wake")
                press(KEY_ENTER)
        p.ORE:
            await stroll(150)
            for j in 2:
                await step(Vector2.RIGHT)
                press(KEY_J)
                for i in 60: await step()
                assert(p.step_at(room)==j+1)
            await stroll(256)
            assert(scene.touch.use_label(g)=="Water")
            press(KEY_ENTER)
    assert(p.step_at(room)==p.OPEN)
    await frame()
    await stroll(326)
    if not g.top: press(KEY_SPACE)
    for i in 65:
        var d=p.origin.x+384-g.pos.x
        await step(Vector2(signf(d) if absf(d)>3 else 0,0))
    assert(g.ground and (g.top or g.pos.y==p.origin.y-48))
    # Give the current longer than it used to take to sweep past the bloom.
    for i in 120: await step()
    assert(p.target(g)=="Gather" and scene.touch.use_label(g)=="Gather")
    var parts=g.bag.duplicate()
    press(KEY_ENTER)
    press(KEY_ENTER)
    assert(p.step_at(room)==p.CLAIMED)
    for i in [1,2,3]: assert(g.bag[i]==parts[i]+1)
    await stroll(48)
    press(KEY_ENTER)
    assert(not p.inside)
    await use_site(g.cave.shrines[room][0])
    assert(g.top!=top)
    await use_site(p.portal(g))
    assert(p.inside and p.step_at(room)==p.CLAIMED)
    await frame()
    await stroll(330)
    await stroll(48)
    press(KEY_ENTER)
    await use_site(g.cave.shrines[room][1])
    assert(not p.inside and g.top==top)
    print("Revisited ",site.id," ",top)

func full_run(top):
    scene.start(1002,top)
    g=scene.game
    for i in 42: await step()
    await fight()
    var w=g.cave.west
    var back=w.south.duplicate()
    back.reverse()
    for room in [w.fork]+w.north+[w.spring]+back+[w.fork,0]:
        await travel_to(room)
        if not g.room_clear(): await fight()
        if room in g.groves.sites and g.groves.step_at(room)==0: await puzzle()
    assert(g.groves.state.values()==[4,4,4])
    print("PASS groves ",top)
