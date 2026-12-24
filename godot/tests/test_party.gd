extends "res://tests/test_mosslight.gd"

var duo
var team
var ally
var actions=[]
var assisting=false
const USE={actions=[KEY_ENTER]}
const IDLE=[{},{}]

func key(code,down):
    var event=InputEventKey.new()
    event.keycode=code
    event.pressed=down
    duo._input(event)

func select_game(top):
    duo.top=top
    duo.start()
    team=duo.party
    scene=duo.views[0]
    g=team.actors[0]
    ally=team.actors[1]

func place(room,at):
    for actor in team.actors:
        actor.enter_room(room)
        actor.pos=at
        actor.door_cooldown=0

func together(top):
    select_game(top)
    key(KEY_D,true)
    key(KEY_LEFT,true)
    for i in 10: duo._physics_process(team.DT)
    assert(g.pos.x>ally.pos.x and g.world==ally.world)
    duo.clear_inputs()
    team.step([{actions=[KEY_P]},{}])
    assert(not team.paused)
    team.step([{}, {actions=[KEY_P]}])
    var age=g.elapsed
    team.step(IDLE)
    assert(team.paused and g.elapsed==age)
    team.step([{actions=[KEY_P]},{}])
    assert(not team.paused)
    select_game(top)
    var enemy=g.active[0]
    var health=enemy.hp
    g.pos=g.cave.shrines[0][0]
    ally.pos=g.pos
    team.step([USE,{}])
    assert(g.top==top and team.ready[0]>=0)
    g.pos.x+=40
    team.step([{},USE])
    assert(g.top==top and team.ready[0]==-1)
    g.pos=ally.pos
    team.step([USE,{}])
    assert(g.top!=top and ally.top==g.top and g.pos==ally.pos)
    assert(g.active[0]==enemy and enemy.hp==health)
    # Shared key and vault, personal weapons and health.
    var vault=g.cave.vault
    var room=g.cave.links[vault][0]
    place(room,g.cave.doors[room][vault])
    for f in g.active: f.hp=0
    g.market.keys=1
    team.step([USE,USE])
    assert(g.checkpoint==vault and ally.checkpoint==vault and ally.market.keys==0)
    g.bag[1]=2
    assert(ally.bag[1]==0)
    for f in g.active:
        for i in 12: g.hit(f,200,0)
    assert(g.vaults==1 and ally.vaults==1 and ally.xp==g.xp)
    assert(g.bag[1]==ally.bag[1]+2)
    select_game(top)
    g.invincible=0
    g.damage(100,0)
    team.step(IDLE)
    assert(g.mode=="down" and not team.ended)
    ally.pos=g.pos
    for i in 60: team.step([{}, {use=true}])
    assert(team.rescue[1]==60)
    ally.invincible=0
    ally.damage(1,0)
    team.step(IDLE)
    assert(team.rescue[1]==0)
    for i in 20: team.step(IDLE)
    for i in 120: team.step([{}, {use=true}])
    assert(g.mode=="play" and g.hp==2)
    for actor in team.actors:
        actor.invincible=0
        actor.damage(100,0)
    team.step(IDLE)
    assert(team.ended)
    key(KEY_R,true)
    assert(duo.party!=team and not duo.party.ended)
    await process_frame
    await process_frame

# Play the first guardian via the stock controller for one seat. The
# partner follows defensively and both confirm each crossing.
func press(button):
    if button==KEY_SPACE: jump_until=ticks+30
    if button in [KEY_ENTER,KEY_X,KEY_1,KEY_2,KEY_3,KEY_4,KEY_E,KEY_Q]:
        team.step([{actions=[button]}, {actions=[button]}])
    else:
        actions.append(button)

func step(dir=Vector2.ZERO,attack=false,sprint=false):
    ticks+=1
    var frame={move=dir,attack=attack,jump=ticks<=jump_until,dash=sprint,actions=actions}
    var support=frame.duplicate()
    support.attack=attack and assisting
    team.step([frame,support])
    actions=[]

func encounter(top):
    select_game(top)
    assisting=true
    await fight()
    assisting=false
    assert(g.room_clear() and ally.hp>0 and g.xp==ally.xp and g.bag==ally.bag)
    var next=g.cave.path[1]
    for actor in team.actors: actor.pos=g.door_position(next)
    team.step([USE,USE])
    assert(g.checkpoint==next and ally.checkpoint==next and team.transitions==1)
    print("PASS shared encounter ",top)

func guardian(top):
    select_game(top)
    actions=[]
    var boss=g.Cavern.BOSS
    place(boss,g.cave.spawn(boss))
    var recipe=g.Combat.WEAK[g.cave.boss_kind]
    for actor in team.actors:
        actor.gear.append(recipe)
        actor.weapon=recipe
    await boss_fight("duo")
    assert(ally.forms==g.forms and ally.cleared and g.xp==ally.xp)
    for actor in team.actors: actor.pos=g.cave.gate
    team.step([USE,USE])
    assert(g.depth==2 and ally.depth==2 and g.checkpoint==0 and ally.checkpoint==0)
    print("PASS shared guardian ",top)

func run():
    duo=load("res://game/local_party.tscn").instantiate()
    root.add_child(duo)
    duo.set_physics_process(false)
    await physics_frame
    for top in [false,true]:
        await together(top)
        await encounter(top)
        await guardian(top)
    for view in duo.views:
        assert(view.direct and view.book.slot.is_empty())
        view.score.silence()
    duo.queue_free()
    await process_frame
    await process_frame
    print("PASS local party")
    quit()
