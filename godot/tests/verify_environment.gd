extends SceneTree

# Run with Godot's compatibility renderer. Optional --gallery and --benchmark
# flags follow "--". No journal, save files, or ambient inputs.
var view
const OUT="res://../work/environment/"

func _initialize(): call_deferred("run")

func frame():
    view.queue_redraw()
    await RenderingServer.frame_post_draw

func capture(name):
    if "--gallery" not in OS.get_cmdline_user_args(): return
    var image=root.get_texture().get_image()
    var path=OUT+name+".png"
    var result=image.save_png(path)
    assert(result==OK)
    image.convert(Image.FORMAT_L8)
    result=image.save_png(OUT+name+"-grey.png")
    assert(result==OK)

func rooms():
    for number in [4826,5100,3556]:
        for top in [false,true]:
            view.start(number,top)
            var g=view.game
            var kit=view.scenery.kit
            for index in 3:
                var room=g.cave.path[index]
                g.enter_room(room)
                assert(kit.motif==index and kit.overhead==top)
                var before=g.rng.state
                view.opening=0
                var marks=view.scenery.landmarks
                if not marks.is_empty():
                    # Center the closest landmark inside the normal camera limits.
                    var nearest=marks[0].at
                    for mark in marks:
                        if mark.at.distance_to(g.pos)<nearest.distance_to(g.pos): nearest=mark.at
                    g.pos=nearest-Vector2(40,0)
                    view.cam=view.target_camera()
                await frame()
                await frame()
                assert(g.rng.state==before)
                assert(view.fx.weather.emitted<=view.fx.weather.LIMIT)
                assert(view.fx.lights.count<=view.fx.lights.LIMIT)
                capture("%d-%d-%s"%[number,index,"top" if top else "side"])
            g.enter_room(g.cave.path.back())
            assert(kit.motif==-1 and kit.outcrops.is_empty())
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        for id in g.cave.Regions.NAMES.size():
            g.cave.biomes[0]=id
            g.enter_room(0)
            view.opening=0
            g.elapsed=id*.31
            await frame()
            assert(view.fx.weather.emitted>0 and view.fx.weather.emitted<=view.fx.weather.LIMIT)
    print("PASS paired Dewfall sites, 20 regional weather settings, budget and RNG isolation")

# Exercise the integration of composed routes and actual scenery placement.
func campaign_sites():
    var visited=0
    var landmarks=0
    for number in [4826,5100,3556]:
        for top in [false,true]:
            view.start(number,top)
            var g=view.game
            var c=g.cave
            assert(g.composed and not c.routes.is_empty())
            for room in c.routes:
                g.enter_room(room)
                visited+=1
                var entries=c.shrines[room]+c.doors[room].values()
                for p in entries:
                    assert(c.walkable(room,p) if top else c.clear_body(room,p),str(number,room,top,p))
                for mark in view.scenery.landmarks:
                    var area=Rect2(mark.at-Vector2(mark.size/2,mark.size),Vector2.ONE*mark.size)
                    assert(view.scenery.supported(c,room,area))
                    assert(entries.all(func(p): return p.distance_to(mark.at)>=104))
                    assert(c.pools[room].all(func(pool): return not area.intersects(pool.rect)))
                    landmarks+=1
                if room==c.routes.keys()[0] and "--gallery" in OS.get_cmdline_user_args():
                    view.opening=0
                    view.cam=view.target_camera()
                    await frame()
                    await frame()
                    capture("route-%d-%d-%s"%[number,room,"top" if top else "side"])
    assert(landmarks>0)
    print("PASS composed scenery ",visited," views, ",landmarks," supported landmarks")

func effects():
    view.start(4826,false)
    var g=view.game
    var lights=view.fx.lights
    var before=g.rng.state
    var p=Vector2(100,g.cave.FLOOR_Y-8)
    assert(lights.aperture(g,p,64).w==8)
    lights.occlusion=false
    assert(lights.aperture(g,p,64).w==64)
    lights.occlusion=true
    view.command(KEY_ENTER)
    assert(g.top and lights.arrival==0)
    view.opening=0
    await frame()
    await frame()
    assert(lights.colors[0]==lights.SHIFT and lights.sources[0].w>1)
    var crystal=g.cave.shrines[0][0]-Vector2(0,31)
    var sample=Vector2i(crystal-view.origin)+Vector2i(16,0)
    var lit=root.get_texture().get_image().get_pixelv(sample)
    capture("shift")
    view.command(KEY_G)
    await frame()
    var reduced=root.get_texture().get_image().get_pixelv(sample)
    assert(lights.count==0 and lights.fire.is_empty() and view.fx.weather.emitted==0)
    assert(lit.b>reduced.b,"The arrival light should affect actual pixels")
    assert(g.rng.state==before)
    view.command(KEY_G)
    for spell in [g.market.NOVA,g.market.FLURRY]:
        view.start(4826,false)
        g=view.game
        g.pos=g.active[0].pos-Vector2(28,0)
        g.market.selected=spell
        g.market.charges[spell]=1
        view.command(KEY_F)
        await frame()
        assert(lights.count>0)
        assert(lights.colors[0]==(lights.NOVA if spell==g.market.NOVA else lights.FLURRY))
        capture("spell-%d"%spell)
    print("PASS wall clipping, live shift pixels, reduced FX, Nova and Flurry")

# Repeat the identical frozen crowd twice per mode, reversing run order.
# Measure wall time between rendered frames, excluding startup and warmup.
func benchmark():
    view.start(4826,true)
    var g=view.game
    g.depth=5
    g.load_floor()
    var busiest=0
    var size=0
    for room in g.cave.grid.size():
        g.enter_room(room)
        if g.active.size()>size:
            busiest=room
            size=g.active.size()
    g.enter_room(busiest)
    view.opening=0
    for i in size:
        var f=g.active[i]
        f.pos=g.pos+Vector2(64+i*52,24*(i%2))
        g.impact(f.pos-Vector2(0,14),Vector2.RIGHT,"ffbd7b")
    for x in [80,160,240,320]:
        g.cave.props[busiest].append([2,g.pos+Vector2(x,-32)])
    view.cam=(g.pos-Vector2(128,180)).round()
    print("Benchmark ",RenderingServer.get_video_adapter_name()," / ",OS.get_processor_name(),
        " floor 5 room ",busiest," actors ",size," + four fixture lamps, ",size," impacts")
    var samples=[[],[]]
    for reduced in [false,true,true,false]:
        view.fx.reduced=reduced
        for i in 72:
            g.elapsed=i/60.0
            var start=Time.get_ticks_usec()
            await frame()
            if i>=12: samples[int(reduced)].append((Time.get_ticks_usec()-start)/1000.0)
            if i==12:
                assert(view.fx.lights.count==(0 if reduced else view.fx.lights.LIMIT))
                capture("crowd-" + ("reduced" if reduced else "full"))
    for i in 2:
        var ms=samples[i]
        ms.sort()
        print(["Full","Reduced"][i]," n=",ms.size()," median/p95 ms ",ms[ms.size()/2]," / ",ms[ceili(.95*ms.size())-1])

func run():
    assert(DisplayServer.get_name()!="headless")
    root.size=Vector2i(640,360)
    DirAccess.make_dir_recursive_absolute(OUT)
    view=load("res://game/mosslight.tscn").instantiate()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.score.muted=true
    view.fx.reduced=false
    view.set_physics_process(false)
    await rooms()
    if "--routes" in OS.get_cmdline_user_args(): await campaign_sites()
    await effects()
    if "--benchmark" in OS.get_cmdline_user_args(): await benchmark()
    view.score.silence()
    view.queue_free()
    await process_frame
    await process_frame
    quit()
