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
    await snap("native-home")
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
    await snap("native-game")
    var g=view.game
    point(1,phone.center)
    drag(.4,0)
    await ticks(4)
    var slow=g.speed.x
    drag(.74,0)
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
    print("PASS phone title, movement, down-cut, dash strike, cancellation and pause")
    view.score.silence()
    phone.queue_free()
    await process_frame
    quit()
