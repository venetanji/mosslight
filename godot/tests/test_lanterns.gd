extends "res://tests/test_groves.gd"

const L=preload("res://game/lanterns.gd")
const Wire=preload("res://net/symbiosis_wire.gd")
const Save=preload("res://game/checkpoints.gd")
const USE={actions=[KEY_ENTER]}

func snap(id):
    if "--frames" not in OS.get_cmdline_user_args(): return
    scene.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    var path=ProjectSettings.globalize_path("res://../work/polish-"+id+".png")
    assert(root.get_texture().get_image().save_png(path)==OK)

func open_site(a,r):
    a.enter_room(r)
    for f in a.active: f.hp=0
    a.ground=true
    a.pos=L.spot(a)
    a.timeout=0
    assert(a.pos.is_finite() and L.near(a),"Unreachable site %s"%str([a.world_seed,a.depth,r,a.top,a.pos]))
    a.action(KEY_ENTER)
    assert(a.mode=="talk")

func read(a):
    for i in 3:
        if a.mode=="talk": a.action(KEY_ENTER)
    assert(a.mode=="play")

func story(top):
    var a=scene.Run.new(scene.cast,4826,top).with_regions(true,true,true,true)
    for floor_number in range(1,6):
        a.depth=floor_number
        if floor_number>1: a.load_floor()
        var c=a.cave
        var rooms=c.west.hollows
        assert(rooms.size()==4 and c.links[rooms[0]].size()==4)
        assert(c.champions.has(rooms.back()))
        open_site(a,0)
        a.action(KEY_E)
        assert(a.page==-1)
        a.action(KEY_X)
        assert(not L.marked(a,L.KEEPER))
        open_site(a,0)
        read(a)
        open_site(a,c.path[1])
        read(a)
        open_site(a,rooms[-1])
        read(a)
        assert(not L.marked(a,L.KILN))
        for r in rooms.slice(0,3):
            open_site(a,r)
            var s=L.site(a)
            read(a)
            if L.wrong_view(a,s):
                assert(not L.marked(a,s))
                a.pos=a.cave.shrines[r][0]
                a.shift_cd=0
                a.action(KEY_ENTER)
                assert(not L.wrong_view(a,s))
                open_site(a,r)
                read(a)
            assert(L.marked(a,s))
        match a.depth:
            3:
                assert(not L.ready(a))
                a.fuse(1)
            4:
                assert(not L.ready(a))
                a.groves.state[a.groves.state.keys().front()]=a.groves.CLAIMED
            5:
                assert(not L.ready(a))
                a.forms=[0,1]
                a.form=1
        assert(L.ready(a))
        open_site(a,rooms[-1])
        read(a)
        var bag=a.bag.duplicate()
        var charges=a.market.charges.duplicate()
        var health=a.max_hp
        open_site(a,rooms[-1])
        read(a)
        assert(a.bag==bag and a.market.charges==charges and a.max_hp==health)
        assert(L.complete_count(a)==a.depth)
        if floor_number==4:
            a.xp=2
            a.grant_credit(a.active[0])
            assert(a.max_hp>=health)
    var book=Save.new()
    book.prefix="user://lantern-test-"
    var saved_room=a.checkpoint
    a.enter_room(0)
    book.begin(a,"Normal")
    a.enter_room(saved_room)
    book.boundary(a)
    var notes=preload("res://game/camp.gd").new()
    notes.begin(book,a)
    var restored=Save.new()
    restored.prefix=book.prefix
    restored.load_files()
    notes.load_data(restored)
    assert(notes.records_read==[0,1,2,3,4])
    var backup=preload("res://game/backup.gd").new()
    var text=backup.export_text(restored,notes)
    notes.records_read=[1]
    assert(backup.preview(text,restored,notes))
    assert(backup.pending.data.camp.records_read==[0,1,2,3,4] and notes.records_read==[1])
    assert(restored.slot and restored.slot.generator=="lanterns-1")
    var b=restored.restore(scene.cast)
    assert(L.complete_count(b)==5 and b.bag==a.bag and b.market.charges==a.market.charges)
    var previous=scene.Run.new(scene.cast,4826,top).with_regions(true,true,true)
    book.begin(previous,"Normal")
    restored.load_files()
    assert(restored.slot.generator=="groves-2" and not restored.restore([]).cave.west.hollows)
    for file in ["run","journal","camp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(book.prefix+file))
    print("PASS five lantern quests, projection rules, reward and checkpoint ",top)

func shot_during_dialogue(top):
    var duo=preload("res://net/host.gd").new(scene.cast,4826,top,"story-test",Wire.Wire.IDs.GROVES)
    var expedition_host=preload("res://net/symbiosis_host.gd").new(scene.cast,4826,top,"story-test",2,"normal")
    for host in [duo,expedition_host]:
        host.checkpoint()
        var reader=host.party.actors[0]
        var shooter=host.party.actors[1]
        shooter.gear.append(3)
        shooter.weapon=3
        shooter.Abilities.launch(shooter,3)
        assert(not host.boundary.capture(host.party))
        open_site(reader,0)
        shooter.Abilities.launch(shooter,3)
        read(reader)
        host.checkpoint()
        assert(not host.failed and reader.bolts)
        var restored=host.boundary.restore(scene.cast)
        assert(restored and not restored.actors[0].bolts and L.marked(restored.actors[0],L.KEEPER))

func expedition(top):
    var team=Wire.Party.new(scene.cast,4826,top,4)
    var replica=Wire.Party.new(scene.cast,4826,top,4)
    var slot=preload("res://net/expedition_slot.gd").new()
    assert(slot.begin(team))
    var legacy=bytes_to_var(slot.anchors.floor)
    legacy[2][1].pop_back()
    legacy[2][7].resize(2)
    legacy[2][7][1].pop_back() # No guardian claims or per-body variants.
    for seat in legacy[2][2]:
        seat[0].pop_back()
        seat[0].pop_back()
    slot.anchors.floor=var_to_bytes(legacy)
    var original=slot.restore(scene.cast,"floor")
    assert(original and not original.actors[0].world.lights)
    for actor in original.actors: assert(actor.page==0)
    var a=team.actors[0]
    var w=a.cave.west
    for room in [0,w.north.back(),w.south.back(),w.spring]:
        for actor in team.actors: actor.enter_room(room)
        for f in a.active: f.hp=0
        for actor in team.actors: actor.pos=L.spot(a)
        team.step([USE,{},{},{}])
        assert(a.mode=="talk" and team.actors[1].mode=="play")
        assert(Wire.restore(replica,Wire.snapshot(team).duplicate(true)))
        assert(replica.actors[0].mode=="talk" and replica.actors[0].page==0)
        for j in L.pages(a).size(): team.step([USE,{},{},{}])
        assert(a.mode=="play" and L.marked(a,L.site(a)))
    team.step([USE,USE,USE,USE])
    team.step([USE,USE,USE,USE])
    for actor in team.actors: assert(actor.bag==[0,2,2,2])
    assert(Wire.restore(replica,Wire.snapshot(team).duplicate(true)))
    assert(L.complete_count(replica.actors[3])==1)
    assert(slot.capture(team))
    var restored=slot.restore(scene.cast)
    assert(restored)
    for actor in restored.actors:
        assert(L.complete_count(actor)==1 and actor.bag==[0,2,2,2])
    print("PASS independent conversations and one shared payout ",top)

func gallery(top):
    g=scene.Run.new(scene.cast,4826,top).with_regions(true,true,true,true)
    var tag="top" if top else "side"
    if not top:
        scene.title.home(scene.book)
        scene.title.age=4
        await snap("title")
        scene.title.awaken(scene)
        scene.title.pool.time=3.8
        await snap("pool")
        scene.title.page=""
    for room in [0,g.cave.path[1],g.cave.west.hollows[1]]:
        open_site(g,room)
        g.pos.x-=21
        if room==0: scene.bind_game(g)
        scene.cam=scene.target_camera()
        scene.opening=0
        g.mode="play"
        var name=tag+str(L.site(g))
        await snap(name)
        press(KEY_ENTER)
        assert(g.mode=="talk")
        await snap(name+"-text")
        read(g)
    g.bag=[0,1,2,0]
    g.level=7
    g.forms=[0,1,2,3]
    g.form=3
    press(KEY_X)
    await snap(tag+"-forge")
    press(KEY_E)
    press(KEY_DOWN)
    press(KEY_DOWN)
    assert(scene.pad.choice==3)
    await snap(tag+"-pair")
    press(KEY_ENTER)
    assert(g.mode=="forge")
    press(KEY_UP)
    press(KEY_ENTER)
    assert(g.mode=="play" and g.weapon==5 and not g.bag[2])
    press(KEY_P)
    await snap(tag+"-pause")
    press(KEY_ENTER)
    await snap(tag+"-atlas")
    if top:
        g.mode="won"
        scene.ending.time=14
        await snap("ending")
    if not top:
        scene.title.page="journal"
        scene.title.tab=3
        scene.title.camp.records_read=[0,1,2,3,4]
        scene.title.offset=3
        await snap("journal")
        scene.title.page=""
    for body in 10:
        g.form=0 if not body else ((body-1)%3+1)
        g.variants=g.variant_for(body) if body else 0
        assert(g.body()==body)
        for i in 7: assert(scene.Loadout.synergy(g,i).length()<=34,scene.Loadout.synergy(g,i))

func full_run(top):
    if "--seeds" in OS.get_cmdline_user_args():
        var count=0
        for number in range(1000,1012):
            for solo in [true,false]:
                var a=scene.Run.new([],number,top)
                g=a
                a.depth=number%5+1 if solo else 1
                a.with_regions(true,true,solo,solo)
                a.world.symbiosis=not solo
                var c=a.cave
                for room in c.grid.size():
                    if not L.site(a,room): continue
                    open_site(a,room)
                    if top: assert(c.walkable(room,a.pos))
                    for bed in c.pools[room]:
                        assert(not bed.rect.has_point(a.pos))
                    a.action(KEY_X)
                    count+=1
        print("PASS reachable story sites ",count," ",top)
        return
    if "--walk" not in OS.get_cmdline_user_args():
        await gallery(top)
        story(top)
        expedition(top)
        shot_during_dialogue(top)
        return
    g=scene.Run.new(scene.cast,1002,top).with_regions(true,true,true,true)
    scene.bind_game(g)
    for i in 42: await step()
    await fight()
    var w=g.cave.west
    var h=w.hollows
    var p=L.spot(g)
    if top: await navigate(p)
    else: await walk(p)
    press(KEY_ENTER)
    assert(g.mode=="talk")
    read(g)
    for room in [w.fork]+w.north+[w.spring,h[0],h[1],h[0],h[2],h[0],h[3]]:
        await travel_to(room)
        if not g.room_clear(): await fight()
        if room in h and not L.marked(g,L.site(g)):
            await use_site(L.spot(g))
            assert(g.mode=="talk")
            read(g)
    assert(L.complete_count(g)==1)
    print("PASS walked the bell route ",top," ticks ",ticks)
