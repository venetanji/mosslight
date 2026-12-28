extends "res://tests/test_party_campaign.gd"

const Server=preload("res://net/symbiosis_host.gd")
var traces=[]
var held_jump=[0,0,0,0]

func gather_at(room,stage):
    for seat in 4:
        navigator=seat
        g=team.actors[seat]
        jump_until=0
        if g.checkpoint in g.cave.routes:
            var target=g.cave.shrines[g.checkpoint][0] if stage=="center" else g.groves.portal(g) if stage=="portal" else g.door_position(room)
            if g.top: await navigate(target)
            else: await shelves(target)
        elif stage=="shrine":
            await return_to_center()
            await follow_bank(g.cave.shrines[g.checkpoint][0])
        elif stage=="summit":
            await descend()
            await climb(g.checkpoint)
            await walk(g.cave.shrines[g.checkpoint][2])
        else:
            var door=g.door_position(room)
            if g.in_gallery(): await cross_gallery()
            elif g.top:
                await return_to_center()
                for corner in g.cave.approaches[g.checkpoint].get(room,[]): await walk(corner)
            else:
                await descend()
                if door.y!=g.cave.ground_y(g.checkpoint,door.x):
                    var shaft=g.cave.shafts.get(g.checkpoint)
                    await climb(g.checkpoint,3 if shaft!=null and door.y==shaft.front().position.y else 99)
            await walk(door)
        for i in 12: await step()
    navigator=-1
    g=team.actors[0]
    for tick in 70: await step()
    press(KEY_ENTER)

func step(dir=Vector2.ZERO,attack=false,sprint=false):
    if navigator<0: return await super.step(dir,attack,sprint)
    ticks+=1
    var four=[{},{},{},{}]
    four[navigator]={move=dir,attack=attack,jump=ticks<=jump_until,dash=sprint,actions=actions}
    drive(four)
    actions=[]

func issue(pair):
    var frame=pair[0]
    var four=[frame,pair[1],frame,frame]
    if g.checkpoint==g.Cavern.BOSS and g.active[0].has("heart") and not g.cleared:
        # Each seat dodges according to its own distance from the eye.
        for i in range(1,4):
            var controls=HeartPilot.controls(team.actors[i],g.active[0])
            if KEY_SPACE in controls.actions: held_jump[i]=team.tick+30
            controls.jump=team.tick<held_jump[i]
            four[i]=controls
    if KEY_ENTER in frame.get("actions",[]) and team.at_press(g):
        for i in 92: drive([{use=true},{},{},{}])
    drive(four)

func drive(four):
    if team.ended: return
    var prev=host.epoch
    for i in 4:
        var packet=Server.Protocol.encode(prev,host.ack[i]+1,four[i]).split(" ")
        assert(host.receive(i,packet))
        if traces: traces[i].store_line(" ".join(packet.slice(3)))
    host.advance()
    assert(not host.failed and team==host.party)
    if prev!=host.epoch:
        for i in 4: assert(host.receive(i,["ok",host.layout,str(host.epoch)]))
        print("Boundary ",team.tick," room ",g.checkpoint," top ",g.top)

func run():
    scene=preload("res://game/party_view.gd").new()
    root.add_child(scene)
    host=Server.new(scene.cast,4826,false,"test-only-code",4,"normal")
    team=host.party
    scene.party=team
    g=team.actors[0]
    ally=team.actors[1]
    scene.bind_game(g)
    host.ids=[1,2,3,4]
    host.ready.fill(true)
    host.checkpoint()
    host.boundary.launched=true
    if "--record" in OS.get_cmdline_user_args():
        for i in 4: traces.append(FileAccess.open("user://trace%d.txt"%i,FileAccess.WRITE))
    var path=g.cave.path
    for i in range(path.size()-1):
        await fight()
        if i==2:
            var recipe=g.Combat.WEAK[g.cave.boss_kind]
            press(KEY_X)
            press(KEY_1+recipe-1)
            assert(g.weapon==recipe)
        await travel_to(path[i+1])
        if g.checkpoint!=path[i+1]: return await fail("four-seat exit")
    await boss_fight("symbiosis")
    assert(g.cleared and team.bonds==[0,0,0,0])
    # On Normal, a survivor must rescue fallen players before everyone walks.
    for i in 4:
        if team.actors[i].hp>0: continue
        navigator=team.seats(true).front()
        g=team.actors[navigator]
        await walk(team.actors[i].pos)
        var rescue=[{},{},{},{}]
        rescue[navigator]={use=true}
        for tick in team.REVIVE: drive(rescue)
        assert(team.actors[i].hp>0)
    navigator=0
    g=team.actors[0]
    await walk(team.crystal_point(g))
    drive([{actions=[KEY_ENTER]},{},{},{}])
    assert(team.rewards[1]==[0,g.body()])
    for i in 4:
        navigator=i
        g=team.actors[i]
        await walk(g.cave.gate)
    navigator=-1
    g=team.actors[0]
    for i in 36: await step()
    press(KEY_ENTER)
    assert(not team.ended and team.actors.all(func(a):return a.depth==2 and a.checkpoint==0))
    for f in traces: f.close()
    print("PASS four Slimes, full floor ",team.tick," ticks ",team.transitions," transactions")
    scene.queue_free()
    await process_frame
    quit()
