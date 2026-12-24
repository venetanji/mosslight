extends SceneTree

const Lab=preload("res://tests/route_run.gd")

func _initialize(): call_deferred("start")

func start():
    var h=load("res://game/mosslight.tscn").instantiate()
    h.intro_file=""
    h.direct=true
    root.add_child(h)
    var game=Lab.new(h.cast,h.game.world_seed,h.game.top)
    if game.install():
        print("Route lab ",game.world_seed," room ",game.room," ",game.plan.signature(),
            " cycles ",game.plan.cycles()," directed replays ",game.checks)
    else:
        print("Original floor fallback ",game.world_seed," ",game.problem)
    h.bind_game(game)
    if "--verify-lab" in OS.get_cmdline_user_args():
        h.set_physics_process(false)
        assert(game.plan and h.direct and not h.book.slot)
        var was_top=game.top
        var sites=game.plan.overhead if was_top else game.plan.side
        # Reach the first crystal via actual scene commands and fixed ticks.
        # Park enemies for this route-only check. The pair suite shifts live foes.
        for f in game.active: f.hp=0
        for i in [1,2]:
            var target=sites[game.plan.route[i]]
            var downhill=target.y>game.pos.y
            if not was_top: h.command(KEY_SPACE)
            for tick in range(100):
                var delta=target-game.pos
                if was_top and delta.length()<3: break
                var sprint=was_top or absf(delta.x)>3
                var dir=delta.normalized() if was_top else Vector2(signf(delta.x) if sprint else 0,0)
                h.advance(dir,false,1.0/60,tick<(5 if downhill else 30),sprint)
                if not was_top and game.ground: break
            assert(game.pos.distance_to(target)<6)
        h.command(KEY_ENTER)
        assert(game.top!=was_top and game.shrine_index()==0 and not h.book.slot)
        print("PASS route lab scene ",was_top," to ",game.top)
        h.score.silence()
        OS.delay_msec(200)
        h.queue_free()
        await process_frame
        quit()
