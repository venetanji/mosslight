extends "res://tests/test_composed.gd"

var team
var ally
var actions=[]

const Host=preload("res://net/host.gd")
const Wire=Host.Wire
var host
var streams=[]
var seen_springs=0
var crossings=0
var navigator=-1

func issue(pair):
    if team.ended: return
    var prev=host.epoch
    for i in 2:
        var packet=Wire.encode(host.epoch,host.ack[i]+1,pair[i]).split(" ")
        if streams: streams[i].store_line(" ".join(packet.slice(3)))
        assert(host.receive(i,packet))
        assert(not host.receive(i,packet))
    host.advance()
    if prev!=host.epoch:
        assert(not host.failed)
        if g.groves.inside or (g.checkpoint==0 and g.depth>1 and g.visited.size()==1):
            var restored=host.boundary.restore(scene.cast)
            assert(restored and restored.actors[0].groves.state==g.groves.state)
            assert(restored.actors[0].groves.inside==g.groves.inside)
        for i in 2: assert(host.receive(i,["ok",host.layout,str(host.epoch)]))
        crossings=team.transitions

func press(button):
    if button==KEY_SPACE: jump_until=ticks+30
    if button in [KEY_ENTER,KEY_X,KEY_1,KEY_2,KEY_3,KEY_4,KEY_E,KEY_Q]:
        if button==KEY_ENTER and team.destination(g)>=0 and team.destination(g)!=team.destination(ally):
            print("Separated ",g.pos," ",ally.pos," at ",g.checkpoint," depth ",g.depth)
        issue([{actions=[button]},{actions=[button]}])
    else: actions.append(button)

func step(dir=Vector2.ZERO,attack=false,sprint=false):
    ticks+=1
    var frame={move=dir,attack=attack,jump=ticks<=jump_until,dash=sprint,actions=actions}
    var support=frame.duplicate()
    if g.checkpoint==g.Cavern.BOSS:
        support.attack=false
        if g.cleared:
            var gap=g.cave.gate-ally.pos
            support.move=gap.normalized() if gap.length()>5 else Vector2.ZERO
    if navigator==0: issue([frame,{}])
    elif navigator==1: issue([{},frame])
    else: issue([frame,support])
    actions=[]

# Combat can separate the players. Drive each to the next meeting point
# in turn, then require consent from both through the host.
func gather_at(room,stage):
    for seat in 2:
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

func travel_to(room):
    if g.sealed(room) and g.top: await gather_at(room,"shrine")
    if g.sealed(room): await gather_at(room,"summit")
    if g.required_form(room)>0: shift_to(g.required_form(room))
    await gather_at(room,"door")

func stroll(x):
    for i in 300:
        var d=g.groves.origin.x+x-g.pos.x
        await step(Vector2(signf(d) if absf(d)>3 else 0,0))
        if absf(d)<=3 and g.ground: return
    await fail("garden walk")

func garden():
    var r=g.checkpoint
    var sites=g.groves
    await gather_at(r,"portal")
    assert(sites.inside and sites==ally.groves)
    for i in 3:
        await stroll(130+i*48)
        for tick in 220:
            if sites.target(g)=="Push": break
            await step()
        # Alternate the operator. The partner waits beside the same stone.
        issue([USE,{}] if i%2==0 else [{},USE])
        assert(sites.step_at(r)==i+1)
    await stroll(326)
    if not g.top: press(KEY_SPACE)
    await stroll(384)
    var bags=[g.bag.duplicate(),ally.bag.duplicate()]
    for i in 2: issue([USE,USE])
    assert(sites.step_at(r)==sites.CLAIMED)
    for i in 2:
        for part in [1,2,3]: assert(team.actors[i].bag[part]==bags[i][part]+1)
    await stroll(48)
    issue([USE,USE])
    assert(not sites.inside)
    await gather_at(r,"center")
    await gather_at(r,"portal")
    assert(sites.inside and sites.step_at(r)==sites.CLAIMED)
    await stroll(48)
    issue([USE,USE])
    await gather_at(r,"center")
    print("PASS paired puzzle ",sites.sites[r].id," tick ",team.tick)

const USE={actions=[KEY_ENTER]}

func run():
    scene=preload("res://game/party_view.gd").new()
    root.add_child(scene)
    if "--record" in OS.get_cmdline_user_args():
        for i in 2: streams.append(FileAccess.open("user://seat%d.txt"%i,FileAccess.WRITE))
    host=Host.new(scene.cast,4826,false,"test-only-code",Host.Party.IDs.GROVES)
    team=host.party
    scene.party=team
    g=team.actors[0]
    ally=team.actors[1]
    scene.bind_game(g)
    host.ready=[true,true]
    host.checkpoint()
    for floor_id in range(1,6):
        assert(g.depth==floor_id and ally.depth==floor_id)
        var path=g.cave.path
        for i in range(path.size()-1):
            if 2 in g.forms: shift_to(2)
            await fight()
            if i==0:
                var west=g.cave.west
                var leg=west.south.duplicate()
                leg.reverse()
                for room in [west.fork]+west.north+[west.spring]+leg+[west.fork,0]:
                    await travel_to(room)
                    if g.checkpoint!=room: return await fail("regional door")
                    if not g.room_clear(): await fight()
                    if room==west.fork and floor_id==1 and g.groves.step_at(room)==0:
                        await garden()
                    if room==west.spring:
                        seen_springs+=1
                        var before=g.top
                        await gather_at(room,"center")
                        assert(before!=g.top and g.top==ally.top)
                        await gather_at(room,"center")
                        assert(before==g.top and g.top==ally.top)
                print("PASS regional loop ",floor_id," tick ",team.tick," visited ",g.visited.size())
            if i==2:
                var recipe=g.Combat.WEAK[g.cave.boss_kind]
                press(KEY_X)
                press(KEY_1+recipe-1)
                assert(g.weapon==recipe and ally.weapon==recipe)
            await travel_to(path[i+1])
            if g.checkpoint!=path[i+1]: return await fail("paired exit")
        await boss_fight("party")
        assert(ally.forms==g.forms and g.cleared)
        print("Party floor ",floor_id," ticks ",team.tick," crossings ",crossings)
        if floor_id==5: break
        await walk(g.cave.gate)
        for i in range(36): await step()
        press(KEY_ENTER)
        if "--first" in OS.get_cmdline_user_args(): break
    if "--first" in OS.get_cmdline_user_args():
        assert(seen_springs==1 and g.depth==2 and ally.depth==2)
    else:
        for i in 65: await step()
        assert(team.ended and g.mode=="won" and ally.mode=="won" and seen_springs==5)
    assert(host.retries==0)
    for file in streams: file.close()
    print("PASS party expedition ",team.tick," ticks ",crossings," crossings")
    scene.queue_free()
    await process_frame
    quit()
