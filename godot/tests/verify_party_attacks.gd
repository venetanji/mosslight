extends SceneTree

# Render the observer's view after a real snapshot round trip. Compare with
# the same pose minus the weapon to catch a body-only teammate animation.
const Wire=preload("res://net/symbiosis_wire.gd")

class Observer extends "res://game/party_view.gd":
    var show_weapon=true
    var draws=0
    func draw_weapon_swing(actor,p,swing):
        assert(actor!=game)
        if show_weapon:
            draws+=1
            super.draw_weapon_swing(actor,p,swing)

func _initialize(): call_deferred("run")

func capture(view,show):
    view.show_weapon=show
    view.queue_redraw()
    await RenderingServer.frame_post_draw
    return root.get_texture().get_image()

func run():
    root.size=Vector2i(640,360)
    var view=Observer.new()
    root.add_child(view)
    await process_frame
    for top in [false,true]:
        var server=Wire.Party.new(view.cast,4833,top)
        var replica=Wire.Party.new(view.cast,4833,top)
        var actor=server.actors[1]
        server.step([{}, {attack=true,actions=[KEY_J]}])
        assert(actor.strike>=0)
        view.party=replica
        view.bind_game(replica.actors[0])
        view.cam=view.target_camera()
        actor.pos=view.cam+Vector2(310,202)
        for weapon in actor.WEAPONS.size():
            actor.weapon=weapon
            actor.strike=2.75
            actor.aim=Vector2.UP if top else Vector2.LEFT
            actor.rising_cut=weapon==1
            assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
            assert(replica.actors[1].aim==actor.aim and replica.actors[1].weapon==weapon)
            var before=await capture(view,false)
            var after=await capture(view,true)
            var rect=Rect2i(230,115,160,150)
            assert(before.get_region(rect).get_data()!=after.get_region(rect).get_data())
        assert(view.draws>=actor.WEAPONS.size())
        var poses=[]
        for body in [7,8,9]:
            server.bonds[1]=body
            server.equip(1)
            actor.change_form(actor.forms.back())
            actor.strike=2.75
            assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
            assert(replica.actors[1].body()==body)
            var pic=await capture(view,true)
            var pixels=pic.get_region(Rect2i(282,158,56,56)).get_data()
            assert(pixels not in poses)
            poses.append(pixels)
        assert(view.body_sheets.size()==3)
        # Menus stop just one actor's clock. A remote blast must still have
        # the same age as an identical one from a synchronized teammate.
        var region=Rect2i(383,146,112,112)
        var at=view.cam+Vector2(439,202)
        actor.strike=-1
        server.actors[0].elapsed=3
        actor.elapsed=1
        assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
        var plain=(await capture(view,false)).get_region(region).get_data()
        actor.flashes=[{pattern="Spores",age=.14,pos=at}]
        assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
        var burst=(await capture(view,false)).get_region(region).get_data()
        assert(burst!=plain)
        actor.elapsed=3
        assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
        assert((await capture(view,false)).get_region(region).get_data()==burst)
        actor.flashes=[]
        actor.market._spell=actor.market.NOVA
        actor.market._center=at
        actor.market._radius=42
        actor.market._remaining=actor.market.SPELLS[actor.market.NOVA].recovery*.7
        assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
        assert((await capture(view,false)).get_region(region).get_data()!=plain)
        print("PASS remote spells and independent blast clocks ",top)
        print("PASS distinct regional forms on observer, overhead ",top)
        view.draws=0
        print("PASS seven visible remote weapons, overhead ",top)
        await monster_shots(view,server,replica)
    view.queue_free()
    await process_frame
    quit()

# Hold the background, position and regional palette constant. The silhouette
# alone must identify each enemy family, even without trails or glow.
func monster_shots(view,server,replica):
    var g=server.actors[0]
    var f=g.active[0]
    var point=Vector2(322,132)
    var region=Rect2i(312,122,21,21)
    f.native=0
    f.combo=["Bolt"]
    g.start_tell(f)
    g.release(f)
    var shot=g.bolts.back()
    shot.pos=view.cam+point+Vector2(0,10)
    shot.vel=Vector2.LEFT*120
    shot.ttl=g.Combat.BOLT_LIFE-.3
    var original=view.fx.reduced
    for reduced in [true,false]:
        view.fx.reduced=reduced
        g.bolts=[]
        assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
        var poses=[(await capture(view,false)).get_region(region).get_data()]
        g.bolts=[shot]
        for kind in 4:
            f.kind=kind
            shot.kind=kind
            assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
            var pic=await capture(view,false)
            var pixels=pic.get_region(region).get_data()
            assert(pixels not in poses)
            poses.append(pixels)
        # With the clock frozen the trail must hold still. Age the shot
        # without moving its center and check that the trail animates.
        if not reduced:
            var tail=Rect2i(332,120,24,24)
            var last=(await capture(view,false)).get_region(tail).get_data()
            assert((await capture(view,false)).get_region(tail).get_data()==last)
            shot.ttl-=.12
            assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
            assert((await capture(view,false)).get_region(tail).get_data()!=last)
        # A parried bullet must stop displaying as hostile immediately.
        shot.owner=null
        assert(Wire.restore(replica,bytes_to_var(var_to_bytes(Wire.snapshot(server)))))
        var reflected=await capture(view,false)
        assert(reflected.get_region(region).get_data() not in poses)
        shot.owner=f
    view.fx.reduced=original
    print("PASS four enemy shots and reflection on observer, overhead ",g.top)
