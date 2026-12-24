extends "res://tests/test_party.gd"

const Host=preload("res://net/host.gd")
const Wire=Host.Wire
var host
var exchanges=0
var crossings=0
var navigator=-1

func issue(pair):
    if team.ended: return
    var prev=team.transitions
    for i in 2:
        var packet=Wire.encode(host.epoch,host.ack[i]+1,pair[i]).split(" ")
        assert(host.receive(i,packet))
        assert(not host.receive(i,packet))
    host.advance()
    exchanges+=1
    if prev!=team.transitions:
        for i in 2: assert(host.receive(i,["ok",host.layout,str(host.epoch)]))
        crossings+=1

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
        if stage=="shrine":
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

func run():
    scene=preload("res://game/party_view.gd").new()
    root.add_child(scene)
    host=Host.new(scene.cast,4826,false,"test-only-code")
    team=host.party
    scene.party=team
    g=team.actors[0]
    ally=team.actors[1]
    scene.bind_game(g)
    host.ready=[true,true]
    host.checkpoint()
    for floor_id in range(1,6):
        assert(g.depth==floor_id and ally.depth==floor_id)
        if floor_id==3:
            host.party=host.boundary.restore(scene.cast)
            team=host.party
            scene.party=team
            g=team.actors[0]
            ally=team.actors[1]
            scene.bind_game(g)
            assert(g.depth==3 and g.forms.size()==3)
        var path=g.cave.path
        for i in range(path.size()-1):
            if 2 in g.forms: shift_to(2)
            await fight()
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
    for i in 65: await step()
    assert(team.ended and g.mode=="won" and ally.mode=="won" and host.retries==0)
    print("PASS party expedition ",team.tick," ticks ",crossings," crossings")
    scene.queue_free()
    await process_frame
    quit()
