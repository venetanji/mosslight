extends SceneTree

# Exercise the real phone scene. Use a fresh XDG_DATA_HOME for this test.
var phone
var view

func _initialize(): call_deferred("run")

func point(id,p,down=true,canceled=false):
    var e=InputEventScreenTouch.new()
    e.index=id
    e.position=phone.to_global(p)
    e.pressed=down
    e.canceled=canceled
    phone._input(e)

func drag(x,y):
    var e=InputEventScreenDrag.new()
    e.index=1
    e.position=phone.to_global(phone.center+phone.radius*Vector2(x,y))
    phone._input(e)

func tap(key):
    var p=phone.controls[key][0].get_center()
    point(2,p)
    point(2,p,false)

func ticks(n):
    for i in n: await physics_frame

func snap(name):
    if not OS.get_environment("MOSS_PHONE_SHOTS"): return
    await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(OS.get_environment("MOSS_PHONE_SHOTS")+"/"+name+".png")

func run():
    phone=preload("res://phone/phone.tscn").instantiate()
    root.add_child(phone)
    view=phone.view
    view.score.muted=true
    await ticks(4)
    if phone.state.page=="opening": tap("confirm")
    await ticks(20)
    assert(phone.state.page=="home" and not view.book.slot)
    assert(phone.board.has_area() and not phone.board.intersects(phone.field))
    if phone.landscape:
        assert(phone.board.position.y==phone.field.position.y and phone.board.end.y==phone.field.end.y)
    for item in phone.controls.values(): assert(phone.board.encloses(item[0]))
    await snap("native-home")
    view.title.settings.store_links=true
    tap("row3")
    await ticks(14)
    assert(phone.state.page=="settings" and phone.controls.row5[1]=="Privacy policy" and phone.controls.row6[1]=="Support")
    for name in ["row5","row6"]:
        var rect=phone.controls[name][0]
        assert(phone.board.encloses(rect) and rect.size.y>=44)
        for other in phone.controls:
            if other!=name: assert(not rect.intersects(phone.controls[other][0]))
    await snap("native-settings")
    tap("back")
    await ticks(20)
    assert(phone.state.page=="home" and not phone.controls.has("row5"))
    tap("row1")
    await ticks(4)
    assert(phone.state.page=="difficulty")
    tap("row0")
    await ticks(22)
    assert(phone.state.page=="pool")
    if not phone.state.ready:
        tap("confirm")
        await ticks(4)
    tap("confirm")
    await ticks(115)
    assert(phone.state.page=="play" and not view.game.top)
    assert(not phone.controls.has("dash"))
    assert(phone.EMBLEMS.get_width()==16*view.touch.ICONS.size())
    assert(phone.key_frame.texture.get_size()==Vector2(48,48))
    for id in phone.controls:
        assert(phone.emblem(id) in view.touch.ICONS)
    var strike=phone.controls.attack[0]
    var hop=phone.controls.jump[0]
    # Measure real travel in layout units as well as normalized gestures.
    assert(phone.radius<=67 and phone.center.x+phone.radius*1.1<phone.right.position.x)
    assert(phone.STICK.get_width()==2*phone.STICK.get_height())
    assert(strike.end.y<hop.position.y and strike.size.x>hop.size.x)
    for name in phone.controls:
        var r=phone.controls[name][0]
        assert(phone.field.encloses(r))
        for other in phone.controls:
            if other!=name: assert(not r.intersects(phone.controls[other][0]),str([name,other]))
    await snap("native-game")
    var g=view.game
    point(1,phone.center)
    drag(.4,0)
    await ticks(4)
    var slow=g.speed.x
    drag(.89,0)
    await ticks(5)
    assert(slow>0 and slow<g.speed.x and not g.sprinting and g.dash<=0)
    drag(.35,-.96)
    await ticks(3)
    assert(not g.ground and g.speed.y<0 and view.touch.held.has("jump"))
    drag(1,0)
    await ticks(1)
    assert(not view.touch.held.has("jump") and not view.touch.held.has("dash"))
    drag(0,.78)
    tap("attack")
    await ticks(2)
    assert(g.aim==Vector2.DOWN and g.strike>=0)
    await snap("native-down")
    drag(.5,0)
    drag(-1,0)
    await ticks(2)
    assert(g.dash>0 and g.dash_dir.x<0)
    drag(-.80,0)
    await ticks(2)
    assert(view.touch.held.has("dash"))
    point(1,phone.center,false,true)
    await ticks(2)
    assert(view.touch.move==Vector2.ZERO and not view.touch.held)
    await ticks(42)
    point(1,phone.center+Vector2.RIGHT*phone.radius)
    point(2,phone.controls.attack[0].get_center())
    await ticks(3)
    assert(g.dash>0 and g.strike>=0)
    phone.interrupt()
    await ticks(3)
    assert(phone.state.page=="pause" and not view.touch.held)
    await snap("native-pause")
    tap("pause")
    await ticks(5)
    assert(phone.state.page=="play" and not view.touch.held)
    tap("atlas")
    await ticks(4)
    assert(phone.state.page=="atlas" and view.atlas.frame.size.x==view.VIEW.x-20)
    tap("weapon")
    await ticks(3)
    assert(view.atlas.zoom==1)
    await snap("native-atlas")
    tap("back")
    await ticks(4)
    assert(phone.state.page=="pause")
    tap("pause")
    await ticks(4)
    assert(phone.state.page=="play" and view.VIEW==phone.field.size)
    print("PASS phone title, movement, down-cut, dash strike, cancellation, atlas and pause")
    view.set_physics_process(false)
    view.direct=true
    await check_spell_buttons()
    check_strokes()
    view.score.silence()
    phone.queue_free()
    await process_frame
    quit()

func step():
    view.touch.read(view)
    view.touch.update(view)
    var t=view.touch
    view.game.walk_strength=t.strength
    view.game.step(t.move,false,1.0/60,t.held.has("jump"),t.held.has("dash"))

func prepare():
    phone.clear()
    view.touch.reset()
    view.touch.update(view)
    step()
    point(1,phone.center)

func check_spell_buttons():
    view.start(4826,false)
    var g=view.game
    var market=g.market
    phone.clear()
    view.touch.reset()
    view.touch.update(view)
    view.touch.read(view)
    assert(not phone.controls.has("forge") and phone.unavailable("cast"))
    tap("cast")
    assert(phone.events.is_empty() and not phone.fingers)
    g.enter_room(g.cave.path[1])
    var foe=g.active.front()
    foe.hp=40
    foe.max_hp=40
    foe.pos=g.pos+Vector2(16,0)
    market.charges=[1,2]
    market.selected=market.NOVA
    view.touch.update(view)
    assert(phone.state.casts==1 and phone.emblem("cast")=="nova")
    tap("swap")
    view.touch.read(view)
    view.touch.update(view)
    assert(phone.state.casts==2 and phone.emblem("cast")=="flurry")
    await snap("native-flurry")
    tap("swap")
    view.touch.read(view)
    view.touch.update(view)
    tap("cast")
    view.touch.read(view)
    view.touch.update(view)
    assert(market.charges==[0,2] and phone.state.casts==2 and phone.emblem("cast")=="flurry")
    assert(phone.unavailable("swap"))
    for count in [1,0]:
        market.step(g,1)
        tap("cast")
        view.touch.read(view)
        view.touch.update(view)
        assert(phone.state.casts==count)
    assert(phone.unavailable("cast"))
    g.variants=g.variant_for(g.REEFCLAW)
    g.form=2
    view.touch.update(view)
    assert(phone.emblem("cast")=="hook" and not phone.state.has("casts") and not phone.unavailable("cast"))
    g.form=0
    g.enter_room(market.room_for(g.cave))
    for f in g.active: f.hp=0
    g.pos=market.position(g)
    g.ground=true
    view.touch.update(view)
    assert(phone.controls.has("forge"))
    var weapon=phone.controls.weapon[0]
    g.pos.x+=48
    view.touch.update(view)
    assert(not phone.controls.has("forge") and phone.controls.weapon[0]==weapon)
    print("PASS spell selection, automatic switch, depletion, hook and proximity forge")

func check_strokes():
    for top in [false,true]:
        view.start(4826,false)
        view.game.top=top
        prepare()
        point(1,phone.center,false)
        step()
        point(1,phone.center+Vector2.RIGHT*phone.radius*.86)
        step()
        drag(.91,0)
        step()
        assert(view.touch.strength==1.0 and not view.touch.dashed and view.game.dash<=0)
        drag(.95,0)
        step()
        assert(view.touch.dashed and view.game.dash>0)
    print("PASS full-speed taps and drags below the dash rim in both views")
    for side in [-1,1]:
        for roll in [false,true]:
            view.start(4826,false)
            prepare()
            if roll:
                drag(.96*side,0)
                step()
                assert(view.game.dash>0 and view.game.ground)
                drag(0,-.93)
            else:
                drag(.8*side,-.8)
            step()
            assert(view.game.dash>0 and view.game.dash_dir.x==side and view.game.speed.y<0)
    print("PASS one-stroke diagonal and dash then jump in both directions")
    view.start(4826,false)
    prepare()
    var wing=view.game
    wing.form=1
    drag(0,-.95)
    for frame in 17: step()
    assert(wing.jumped==1 and view.touch.held.has("jump"))
    tap("jump")
    step()
    assert(wing.jumped==2 and wing.speed.y<0 and view.touch.held.has("jump"))
    point(1,phone.center,false)
    step()
    assert(not view.touch.held.has("jump"))
    print("PASS wing double jump from held stick plus right thumb tap")
    for depth in [1,2,3]:
        view.wall_floor=depth
        view.start_walls(4826)
        prepare()
        var g=view.game
        var c=g.cave
        var room=g.checkpoint
        var shaft=c.shafts[room].front()
        var exit_x=c.shafts[room][1].get_center().x if depth==3 else c.ridges[room].perch.x
        var side=signf(exit_x-g.pos.x)
        # As in test_chambers, time the start to the moving ball.
        if room in c.rails:
            var rail=c.rails[room][0]
            for i in 210:
                var angle=rail.speed*g.hazard_clock+rail.phase
                if absf(sin(angle))<.045 and cos(angle)*side>0: break
                step()
        var health=g.hp
        drag(side*.8,-.8)
        var kicks=0
        for i in 260:
            if g.pos.y<=shaft.position.y:
                drag(.64*signf(exit_x-g.pos.x),-.72)
            elif g.wall and g.speed.y>=0:
                assert(g.wall_lessons==kicks)
                if depth==1 and kicks==0:
                    # Hold against the wall, then pause in the middle of the arc.
                    for j in 10: step()
                    drag(0,-.93)
                    for j in 9: step()
                    assert(g.wall and not g.wall_lessons)
                side=-g.wall
                drag(side*.8,-.8)
                kicks+=1
            step()
            assert(g.dash<=0 and g.hp==health,str([depth,i,g.pos,g.hp]))
            if g.ground: break
        assert(kicks>=2 and g.wall_lessons==kicks and g.ground and g.pos.y==shaft.position.y,str([depth,g.pos,kicks]))
    print("PASS manual wall kicks, waiting on a grip, spikes and moving ball")
