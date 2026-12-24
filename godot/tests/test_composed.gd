extends "res://tests/test_mosslight.gd"

# Use the shipped campaign driver for the tutorial, special crossings,
# market, vault, guardians, forms, forge and victory. Only ordinary room
# navigation needs a new controller.
var nav
var nav_room=-1
var nav_floor
var steering=Vector2.INF
var aim_cell=Vector2i.ZERO

func direction(target):
    if g.recovery_time>0 or g.held_direction!=Vector2.ZERO: return Vector2.ZERO
    var c=g.cave
    var r=g.checkpoint
    if nav_room!=r or not is_same(c,nav_floor):
        steering=Vector2.INF
        nav_room=r
        nav_floor=c
        nav=AStarGrid2D.new()
        nav.region=Rect2i(c.rooms[r].position/16,c.rooms[r].size/16)
        nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
        nav.update()
        nav.fill_solid_region(nav.region,true)
        for cell in c.cells[r]: nav.set_point_solid(cell,false)
    var path=nav.get_id_path(Vector2i((g.pos/16).floor()),Vector2i((target/16).floor()))
    var goal=Vector2(path.front())*16+Vector2(8,8)
    for i in range(1,mini(5,path.size())):
        var p=Vector2(path[i])*16+Vector2(8,8)
        var clear=true
        for j in range(1,17):
            if not c.walkable(r,g.pos.lerp(p,j/16.0)): clear=false
        if not clear: break
        goal=p
    if path.size()<=1: goal=target
    elif steering.is_finite() and aim_cell==path.back() and steering.distance_to(g.pos)>3 and steering.distance_to(g.pos)<85:
        var visible=true
        for j in range(1,17):
            if not c.walkable(r,g.pos.lerp(steering,j/16.0)): visible=false
        if visible: goal=steering
    steering=goal
    aim_cell=path.back()
    var move=(goal-g.pos).normalized()
    if g.ground:
        for bed in c.pools[r]:
            if bed.rect.grow(22).has_point(g.pos): press(KEY_SPACE)
    return move

func navigate(target):
    for i in 5000:
        if g.ground and g.pos.distance_to(target)<4: return
        var move=direction(target) if g.pos.distance_to(target)>=4 else Vector2.ZERO
        await step(move,false,move!=Vector2.ZERO and (g.hop>0 or g.buffer>0))
    await fail("channel "+str(target))

func jump_to(target):
    press(KEY_SPACE)
    if target.y>g.pos.y: jump_until=ticks+5
    for j in 90:
        var dx=target.x-g.pos.x
        var go=absf(dx)>3
        await step(Vector2(signf(dx) if go else 0,0),false,go)
        if g.ground and g.buffer<=0: break
    if g.pos.distance_to(target)>6: await fail("landing "+str(target))

func shelves(target):
    var graph=g.cave.routes[g.checkpoint]
    var dest=graph.side.find(target)
    var queue=[dest]
    var via={dest:-1}
    for i in queue:
        for j in graph.edges[i]:
            if j in via: continue
            via[j]=i
            queue.append(j)
    var next=-1
    for i in queue:
        if g.pos.distance_to(graph.side[i])<5 and g.ground:
            next=via[i]
            break
    if next<0 and g.pos.distance_to(target)>5:
        await descend()
        for i in queue:
            if graph.side[i].y!=Cavern.FLOOR_Y-48: continue
            next=i
            await walk(Vector2(graph.side[i].x,Cavern.FLOOR_Y))
            break
    while next>=0:
        await jump_to(graph.side[next])
        next=via[next]

func follow_bank(target):
    if g.checkpoint in g.cave.routes: await navigate(target)
    else: await super.follow_bank(target)

func return_to_center():
    if g.checkpoint not in g.cave.routes: await super.return_to_center()

func travel_to(room):
    if g.checkpoint not in g.cave.routes:
        await super.travel_to(room)
        return
    var target=g.door_position(room)
    if g.top: await navigate(target)
    else: await shelves(target)
    for i in 36: await step()
    var needed=g.required_form(room)
    if needed>0: shift_to(needed)
    press(KEY_ENTER)
    if g.checkpoint!=room: await fail("portal "+str(room))

func fight():
    if g.checkpoint not in g.cave.routes:
        await super.fight()
        return
    if not g.top:
        await super.fight()
        return
    for i in 15000:
        if g.room_clear(): break
        var foe=scene.nearest_foe()
        var reach=g.WEAPONS[g.weapon].reach
        var gap=g.pos.distance_to(foe.pos)
        var move=direction(foe.pos) if gap>reach-6 else Vector2.ZERO
        if gap<reach and (foe.pos-g.pos).dot(g.face)<0: move=(foe.pos-g.pos).normalized()
        defend()
        if g.dash_buffer>0: move=(foe.pos-g.pos).normalized().orthogonal()
        if g.hp<=5 and gap<80 and g.market.has_stock(): press(KEY_F)
        await step(move,gap<reach+3,move!=Vector2.ZERO and (g.hop>0 or g.buffer>0))
        if g.mode=="lost": break
    if not g.room_clear() or g.hp<=0: await fail("channel fight")
    for i in 22: await step()
    var fruit=g.cave.food[g.checkpoint]
    if fruit!=null and g.hp<g.max_hp: await navigate(fruit)

func climb(room,count=99):
    if room in g.cave.routes:
        var plan=g.cave.routes[room]
        await shelves(plan.side[plan.fruit])
    else: await super.climb(room,count)

func run():
    assert(Array(OS.get_cmdline_user_args()).any(func(arg): return arg in ["--routes","--regions","--districts","--groves"]))
    scene=load("res://game/mosslight.tscn").instantiate()
    scene.direct=true
    scene.intro_file=""
    root.add_child(scene)
    scene.set_physics_process(false)
    scene.pad.select(-1)
    scene.score.muted=true
    await physics_frame
    for top in [false,true]:
        if "--side-only" in OS.get_cmdline_user_args() and top: continue
        if "--top-only" in OS.get_cmdline_user_args() and not top: continue
        await full_run(top)
        assert(g.composed)
    print("PASS composed campaign")
    scene.score.silence()
    scene.queue_free()
    await process_frame
    await process_frame
    quit()
