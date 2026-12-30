extends SceneTree

# The shell runner launches each phase in its own process, sharing only an
# isolated user directory. Never exercise replacement on a player's slot.
var h

class BrowserCopy:
    var records={}
    func readSlot(name): return records.get(name)
    func writeSlot(name,value):
        records[name]=value
        return true

func _initialize(): call_deferred("run")

func press(button):
    var event=InputEventJoypadButton.new()
    event.device=7
    event.button_index=button
    event.pressed=true
    h._input(event)
    event.pressed=false
    h._input(event)

func unlock():
    # Never simulate a 300 ms fall. It crosses multiple shelves in a
    # single step on seed 1017, unlike the actual 60 Hz scene.
    for tick in 18: h._physics_process(1.0/60)

func reload_slot():
    h.book.load_files()
    assert(not h.book.write_failed)
    assert(h.book.slot)
    h.resume_run()
    unlock()
    return h.game

func die(g):
    g.invincible=0
    g.damage(100,0)
    assert(g.mode=="lost" and g.hp==0)

func win_guardian(g):
    g.enter_room(g.Cavern.BOSS)
    var boss=g.active[0]
    for i in range(boss.stages):
        boss.stun=.5
        g.hit(boss,200,0)
    assert(g.cleared and boss.hp==0)

func enter_pool():
    assert(h.title.page=="pool")
    var previous=h.book.slot.duplicate(true)
    for tick in 155: h._physics_process(1.0/60)
    assert(h.title.page=="pool" and h.title.pool.time>h.title.pool.BORN)
    assert(h.book.slot==previous)
    press(JOY_BUTTON_Y)
    for tick in 95: h._physics_process(1.0/60)
    assert(not h.title.page and h.book.slot!=previous and h.game.checkpoint==0)

func easy():
    assert(not h.book.slot and not h.book.journal)
    press(JOY_BUTTON_A)
    press(JOY_BUTTON_A)
    assert(h.title.page=="home" and h.title.cursor==1)
    unlock()
    press(JOY_BUTTON_DPAD_DOWN)
    press(JOY_BUTTON_A)
    assert(h.title.page=="journal")
    press(JOY_BUTTON_B)
    unlock()
    press(JOY_BUTTON_A)
    press(JOY_BUTTON_DPAD_UP)
    unlock()
    press(JOY_BUTTON_A)
    press(JOY_BUTTON_A)
    enter_pool()
    assert(h.book.slot.mode=="Easy" and not h.game.top and h.intro)
    unlock()
    press(JOY_BUTTON_START)
    press(JOY_BUTTON_BACK)
    assert(not h.intro and h.game.mode=="play")
    var g=h.game
    var seed_number=g.world_seed
    var opening=g.cave.entrance
    var biomes=g.cave.biomes
    assert(opening>=0 and h.book.slot.generator=="lanterns-1")
    for i in 12:
        var candidate=h.fresh_seed()
        assert(g.Cavern.entrance_for(candidate)!=opening)
        assert(g.Cavern.Regions.deal(candidate,1,true)[0]!=biomes[0])
    g.recover_at(g.safe_ground)
    assert(g.hp==5 and g.mode=="play")
    g.active[0].hp=1
    g.hit(g.active[0],100,0)
    var bag=g.bag.duplicate()
    die(g)
    g=reload_slot()
    assert(g.world_seed==seed_number and g.checkpoint==0 and g.hp==6)
    assert(g.cave.entrance==opening and g.cave.biomes==biomes)
    assert(g.active[0].hp==0 and g.bag==bag and g.xp==1)
    g.hit(g.active[0],100,0)
    assert(g.bag==bag and g.xp==1)
    g.pos=g.cave.shrines[0][1]
    g.action(KEY_ENTER)
    assert(g.top)
    g.enter_room(1)
    g.market.charges=[2,3]
    g.market.selected=1
    g.market.keys=2
    g.spike_reward=true
    g.summit_loot[1]=true
    g.wing_loot[1]=true
    g.cave.food[1]=null
    die(g)
    g=reload_slot()
    assert(g.top and g.checkpoint==0 and g.pos==g.cave.shrines[0][1])
    assert(g.market.charges==[2,3] and g.market.selected==1 and g.market.keys==2)
    assert(g.spike_reward and g.summit_loot[1] and g.wing_loot[1] and g.cave.food[1]==null)
    g.shift_cd=0
    g.action(KEY_ENTER)
    assert(not g.top and g.pos==g.cave.shrines[0][1] and g.active[0].hp==0)
    g.enter_room(g.Cavern.BOSS)
    for i in range(3):
        die(g)
        press(JOY_BUTTON_A)
        unlock()
        g=h.game
        assert(g.checkpoint==g.Cavern.BOSS and g.hp==g.max_hp and g.active[0].hp==g.active[0].max_hp)
    press(JOY_BUTTON_START)
    press(JOY_BUTTON_RIGHT_SHOULDER)
    unlock()
    press(JOY_BUTTON_DPAD_DOWN)
    press(JOY_BUTTON_A)
    unlock()
    press(JOY_BUTTON_A)
    assert(h.title.page=="replace")
    unlock()
    press(JOY_BUTTON_A)
    assert(h.book.slot.seed==seed_number and h.title.page=="home")
    unlock()
    press(JOY_BUTTON_DPAD_DOWN)
    press(JOY_BUTTON_A)
    unlock()
    press(JOY_BUTTON_A)
    unlock()
    press(JOY_BUTTON_DPAD_DOWN)
    press(JOY_BUTTON_A)
    assert(h.title.page=="pool")
    unlock()
    press(JOY_BUTTON_A)
    assert(h.title.pool.time==h.title.pool.BORN)
    press(JOY_BUTTON_B)
    assert(h.title.page=="home" and h.book.slot.seed==seed_number)
    unlock()
    press(JOY_BUTTON_A)
    assert(h.game.world_seed==seed_number and not h.title.page and h.book.journal.size()==1)

func normal():
    assert(h.book.slot.mode=="Easy" and not h.intro)
    h.command(KEY_ENTER)
    unlock()
    h.command(KEY_DOWN)
    h.command(KEY_ENTER)
    unlock()
    h.command(KEY_ENTER)
    unlock()
    h.command(KEY_DOWN)
    h.command(KEY_ENTER)
    unlock()
    enter_pool()
    assert(h.book.slot.mode=="Normal")
    var g=h.game
    g.gear.append(1)
    g.weapon=1
    g.market.keys=1
    win_guardian(g)
    g=reload_slot()
    assert(g.cleared and g.active[0].hp==0 and g.forms.size()==2)
    g.pos=g.cave.gate
    g.use_door()
    assert(g.depth==2 and h.book.journal[0].guardians==1)
    g.pos=g.cave.shrines[0][0]
    g.action(KEY_ENTER)
    assert(g.top)
    g.active[0].hp=1
    g.hit(g.active[0],100,0)
    g.bag[1]+=5
    g.market.keys=0
    g.hp=1
    g.recover_at(g.safe_ground)
    assert(g.mode=="lost")
    h.command(KEY_ENTER)
    unlock()
    g=h.game
    assert(not g.top and g.depth==2 and g.checkpoint==0 and g.visited==[0])
    assert(g.market.keys==1 and g.forms.size()==2 and g.form==g.forms[1] and g.weapon==1)
    assert(g.bag==[0,0,0,0] and g.xp==0 and g.active[0].hp>0)
    var vault=g.cave.vault
    assert(not g.blocked(vault))
    g.market.keys=0
    assert(g.blocked(vault)==(g.form!=g.cave.locks[vault]))
    g.market.keys=1
    g.enter_room(g.Cavern.BOSS)
    die(g)
    assert(h.book.slot.spent)

func hard():
    h.command(KEY_ENTER)
    unlock()
    h.command(KEY_ENTER)
    unlock()
    var g=h.game
    assert(h.book.slot.spent and g.checkpoint==g.Cavern.BOSS and g.depth==2)
    g.pos=g.cave.shrines[g.checkpoint][0]
    g.action(KEY_ENTER)
    g=reload_slot()
    assert(g.top and h.book.slot.spent)
    die(g)
    g=reload_slot()
    assert(g.checkpoint==0 and g.depth==2 and not g.top and h.book.journal.size()==2)
    assert(h.book.journal[0].guardians==1 and h.book.journal[0].depth==2)
    for boss in [false,true]:
        h.new_run("Hard")
        unlock()
        g=h.game
        if boss: g.enter_room(g.Cavern.BOSS)
        die(g)
        h.book.load_files()
        assert(not h.book.slot)
        h.command(KEY_ENTER)
        assert(h.title.page=="home" and h.title.cursor==1)

func journal():
    assert(not h.book.slot and h.book.journal.size()==4)
    assert(h.book.journal[0].mode=="Hard" and h.book.journal[2].guardians==1)
    for invalid in [{}, {"seed":123}, "bad data"]:
        h.book.write_file("run",invalid)
        h.book.load_files()
        assert(not h.book.slot and h.book.journal.size()==4)
    var file=FileAccess.open(h.book.prefix+"run",FileAccess.WRITE)
    var unsupported=var_to_bytes([999,{"seed":123}])
    file.store_buffer(unsupported.hex_encode().sha256_text().to_ascii_buffer())
    file.store_buffer(unsupported)
    file.close()
    h.book.load_files()
    assert(not h.book.slot and h.book.journal.size()==4)
    file=FileAccess.open(h.book.prefix+"run",FileAccess.WRITE)
    file.store_string("truncated")
    file.close()
    h.book.load_files()
    assert(not h.book.slot and h.book.journal.size()==4)

func terrain():
    # This room used to reroll scenery in both views when Continue freed
    # the original fruit site for a different arrangement of plants.
    for top in [false,true]:
        var g=h.Run.new(h.cast,4826,top)
        h.book.begin(g,"Normal")
        h.bind_game(g)
        g.enter_room(2)
        var pieces=h.scenery.pieces.duplicate(true)
        var landmarks=h.scenery.landmarks.duplicate(true)
        var tiles=g.cave.cells[2].duplicate(true)
        var homes=g.active.map(func(f): return f.home)
        g.hp-=1
        g.pos=g.cave.food[2]
        g.step(Vector2.ZERO,false,1.0/60)
        assert(g.cave.food[2]==null and g.hp==g.max_hp)
        h.book.boundary(g)
        g=reload_slot()
        assert(g.top==top and g.checkpoint==2 and g.cave.food[2]==null)
        assert(g.cave.cells[2]==tiles and g.active.map(func(f): return f.home)==homes)
        assert(h.scenery.pieces==pieces and h.scenery.landmarks==landmarks)

func fixture(name):
    var data=FileAccess.get_file_as_string("res://tests/v1-"+name+".hex").strip_edges().hex_decode()
    var file=FileAccess.open(h.book.prefix+"run",FileAccess.WRITE)
    file.store_buffer(data)
    file.close()
    return reload_slot()

func migration():
    var book=h.book
    for name in ["classic","expanded"]:
        var g=fixture(name)
        var classic=name=="classic"
        assert(not g.composed and g.legacy==classic and g.top!=classic and g.checkpoint==1)
        assert(g.pos==g.cave.shrines[1][1] and g.bag[1]==4)
        assert(g.active.front().rank==2 and g.active.back().hp==0 and g.cave.food[1]==null)
        for top in [true,false]:
            var c=g.Cavern.new(4826,1,top,classic)
            var ids=book.FloorIds.new(c)
            assert(ids.rooms==book.ids.rooms and ids.doors==book.ids.doors and ids.foes==book.ids.foes)
            var shapes=[c.grid,c.links,c.cells,c.ladders,c.doors,c.shrines,c.pools,c.foes.map(func(f):return f.home)]
            assert(var_to_bytes(shapes).hex_encode().sha256_text()==[
                "89645402eb03e497c662be6f450bde9763b48ec2af737f1bec2cad3b72727be4",
                "942e4915a252f69a169153fdafa410ee14b34ce2d0024d611c736b3fbfd30218",
                "50c73f724464de5734d43f605ae04ca005a0c5dac7344cc171b60264537c448e",
                "2c1887d8aa3e9913deda7b513df1e473a915fc133cd8dbbf20fcd205f2b6aae7"][2*int(classic)+int(top)])
        g.summit_loot[1]=true
        g.wing_loot[1]=true
        book.boundary(g,1)
        assert(book.journal[0].generator==book.FloorIds.version(classic))
        # Interrupt between writing the temp file and replacing the slot.
        var tmp=FileAccess.open(book.prefix+"run.tmp",FileAccess.WRITE)
        tmp.store_string("incomplete")
        tmp.close()
        g=reload_slot()
        assert(g.legacy==classic and g.pos==g.cave.shrines[1][1])
        assert(g.active.back().hp==0 and g.active.front().rank==2 and g.cave.food[1]==null)
        assert(1 in g.summit_loot and 1 in g.wing_loot)
        var raw=book.ids.encode(book.slot)
        var shuffled={}
        var keys=raw.current.foes.keys()
        keys.reverse()
        for key in keys: shuffled[key]=raw.current.foes[key]
        raw.current.foes=shuffled
        book.write_file("run",raw)
        g=reload_slot()
        assert(g.active.back().hp==0 and g.active.front().rank==2)
        for field in ["generator","doors","foes","collected"]:
            var bad=raw.duplicate(true)
            match field:
                "generator": bad.generator="future"
                "doors": bad.doors.pop_back()
                "foes": bad.current.foes.erase(keys[0])
                "collected": bad.current.collected.append("unknown")
            book.write_file("run",bad)
            book.load_files()
            assert(not book.slot and book.journal)
    book.prefix="user://missing-directory/fixture-"
    book.begin(h.Run.new(h.cast,4826,false),"Normal")
    assert(book.write_failed and book.slot and book.restore(h.cast).world_seed==4826)

func expedition():
    var g=fixture("classic")
    assert(g.legacy and g.cave.grid.size()==9 and g.market.upgrades==[0,0,0,0])
    win_guardian(g)
    g.pos=g.cave.gate
    g.use_door()
    g=reload_slot()
    assert(not g.legacy and g.depth==2 and g.cave.grid.size()==14)
    g.enter_room(13)
    g.summit_loot[13]=true
    g.cave.food[13]=null
    g.gear.append(g.FAN)
    g.weapon=g.FAN
    g.market.upgrades=[1,0,1,2]
    g.pos=g.cave.shrines[13][0]
    g.shift_at(0)
    g=reload_slot()
    assert(g.top and g.checkpoint==13 and g.cave.food[13]==null and 13 in g.summit_loot)
    assert(g.weapon==g.FAN and g.market.upgrades==[1,0,1,2])
    var room=g.cave.trials.find_key(g.Cavern.RUSH)
    g.enter_room(room)
    g.trial_time=9.5
    g.pos=g.cave.shrines[room][0]
    g.shift_at(0)
    g=reload_slot()
    assert(not g.top and g.trial_time==9.5 and g.trial_seconds()==13)
    g.depth=g.LAST_FLOOR
    g.load_floor()
    g.enter_room(g.Cavern.BOSS)
    var shell=g.active[0]
    for phase in shell.stages:
        g.expose(shell)
        g.hit(shell,200,0)
    assert(shell.has("heart") and not g.cleared)
    die(g)
    g=reload_slot()
    var heart=g.active[0]
    assert(heart.state=="awakening" and heart.has("heart") and heart.hp==heart.max_hp)
    for i in 160: g.step(Vector2.ZERO,false,1.0/60)
    for phase in heart.stages:
        g.expose(heart)
        g.hit(heart,200,0)
    h.book.load_files()
    assert(h.book.slot.is_empty() and h.book.journal[0].guardians==5)
    assert(g.finale and g.deaths.size()==1)
    g.action(KEY_ENTER)
    for i in 70: g.step(Vector2.ZERO,false,1.0/60)
    assert(g.mode=="won" and g.deaths.is_empty())
    h.book.journal.clear()
    for n in range(1000,9999): h.book.journal.append({seed=n})
    assert(h.fresh_seed()==9999)

func composed():
    var probe=h.Run.new(h.cast,1017,false).with_regions(true)
    h.book.begin(probe,"Normal")
    h.bind_game(probe)
    probe.enter_room(1)
    var ledge=probe.cave.shrines[1][1]
    h.book.boundary(probe,1)
    probe=reload_slot()
    assert(probe.pos==ledge and probe.ground)
    h.new_run("Normal")
    unlock()
    var g=h.game
    assert(g.interactive and g.world.kin and g.forms==[0] and h.book.slot.generator=="lanterns-1")
    for depth in [1,3,5]:
        if depth!=1:
            g.depth=depth
            g.load_floor()
        var room=g.cave.routes.keys().front()
        g.enter_room(room)
        g.active[0].hp=0
        g.active[1].hp=2
        g.cave.food[room]=null
        g.summit_loot[room]=true
        for index in [0,1]:
            g.shift_cd=0
            g.pos=g.cave.shrines[room][index]
            var before=g.top
            g.action(KEY_ENTER)
            assert(g.top!=before)
            assert(g.active[0].hp==0 and g.active[1].hp==2)
            var c=g.cave
            g=reload_slot()
            assert(g.composed and g.cave.cells[room]==c.cells[room])
            assert(g.cave.doors[room]==c.doors[room] and g.pos==c.shrines[room][index])
            assert(g.cave.food[room]==null and room in g.summit_loot)
            assert(g.active[0].hp==0 and g.active[1].hp==g.active[1].max_hp)
            g.active[1].hp=2
    die(g)
    g=reload_slot()
    assert(g.composed and g.depth==5 and g.checkpoint==0)
    assert(h.book.journal.front().generator=="lanterns-1")

func western():
    # A previous composed run on the same seed must keep its old graph.
    var g=h.Run.new(h.cast,1002,false).with_routes()
    h.book.begin(g,"Easy")
    h.bind_game(g)
    g=reload_slot()
    assert(g.composed and not g.regional and not g.cave.west and h.book.slot.generator=="routes-1")
    g=h.Run.new(h.cast,1002,false).with_regions()
    h.book.begin(g,"Easy")
    h.bind_game(g)
    var w=g.cave.west
    g.market.keys=1
    g.enter_room(w.fork)
    assert(g.blocked(w.shortcut.front()))
    for r in w.prizes:
        g.enter_room(r)
        for f in g.active:
            for i in 12:
                if f.hp>0: g.hit(f,100,0)
        assert(g.room_clear() and g.market.charges[w.prizes[r]]==2)
        g.shift_cd=0
        g.pos=g.cave.shrines[r][0]
        g.action(KEY_ENTER)
        var top=g.top
        g=reload_slot()
        assert(g.top==top and g.regional and g.cave.west.prizes==w.prizes)
        assert(g.checkpoint==r and g.room_clear() and g.market.charges[w.prizes[r]]==2)
    assert(g.market.charges==[2,2])
    die(g)
    g=reload_slot()
    assert(g.checkpoint in w.prizes and g.room_clear() and g.market.charges==[2,2])
    win_guardian(g)
    g.enter_room(w.shortcut.front())
    g=reload_slot()
    assert(g.form==1 and g.cleared and g.checkpoint in w.shortcut)
    assert(g.market.keys==1 and g.exit_state(w.fork,w.shortcut.front())=="visited")
    for r in w.prizes:
        g.enter_room(r)
        assert(g.room_clear() and g.market.charges==[2,2])

func districts():
    # 37 rooms leave exactly one secondary landmark in the last deck.
    var probe=h.Run.new(h.cast,7840,false)
    probe.depth=5
    probe.with_regions(true)
    assert(probe.cave.grid.size()==37)
    for r in range(1,probe.cave.grid.size()):
        if r==probe.Cavern.BOSS: continue
        probe.enter_room(r)
        var pair=h.scenery.landmark_keys(probe)
        assert(pair.size()==2 and pair[0]!=pair[1])
    for expanded in [false,true]:
        var g=h.Run.new(h.cast,4826,false).with_regions(expanded)
        h.book.begin(g,"Easy")
        h.bind_game(g)
        g=reload_slot()
        assert(g.districts==expanded)
        if not expanded:
            assert(not g.cave.west and h.book.slot.generator=="regions-1")
            continue
        assert(h.book.slot.generator=="regions-2")
        win_guardian(g)
        var w=g.cave.west
        g.enter_room(w.shortcut.front())
        g.enter_room(w.challenge)
        for f in g.active:
            for i in 5: g.hit(f,100,0)
        assert(g.room_clear() and g.market.upgrades[w.upgrade]==1)
        var cells=g.cave.grid.duplicate()
        g.pos=g.cave.shrines[w.challenge][0]
        g.action(KEY_ENTER)
        assert(g.top)
        g=reload_slot()
        assert(g.top and g.cave.grid==cells and g.room_clear())
        assert(g.checkpoint==w.challenge and g.cleared and w.shortcut.front() in g.visited)
        die(g)
        g=reload_slot()
        g.enter_room(w.shortcut.front())
        g.enter_room(w.challenge)
        assert(g.room_clear() and g.market.upgrades[w.upgrade]==1)

func groves():
    var previous=h.Run.new(h.cast,4826,false).with_regions(true)
    h.book.begin(previous,"Normal")
    h.bind_game(previous)
    assert(not reload_slot().interactive)
    for mode in ["Easy","Normal"]:
        var g=h.Run.new(h.cast,1002,false).with_regions(true,true)
        h.book.begin(g,mode)
        assert(h.book.slot.generator=="groves-1" and g.cave.entrance==-1)
        h.bind_game(g)
        var r=g.cave.west.fork
        g.enter_room(r)
        for foe in g.active: foe.hp=0
        g.pos=g.cave.shrines[r][0]
        g.action(KEY_ENTER)
        assert(g.top)
        var id=g.groves.sites[r].id
        var original=g.cave.cells[r].duplicate()
        g.pos=g.groves.portal(g)
        g.action(KEY_ENTER)
        g.pos=g.groves.origin+Vector2(132,0)
        for tick in 220:
            if g.groves.target(g)=="Push": break
            g.step(Vector2.ZERO,false,1.0/60)
        g.action(KEY_ENTER)
        assert(g.groves.state[id]==1)
        var bad=h.book.slot.current.duplicate(true)
        bad.groves[id]=5
        assert(not h.book.valid_snapshot(bad))
        bad.groves.erase(id)
        bad.groves["unknown"]=1
        assert(not h.book.valid_snapshot(bad))
        g=reload_slot()
        assert(g.top and g.checkpoint==r and not g.groves.inside and g.groves.state[id]==1)
        assert(g.cave.cells[r]==original)
        g.pos=g.groves.portal(g)
        g.action(KEY_ENTER)
        for i in [1,2]:
            g.pos=g.groves.origin+Vector2(132+i*48,0)
            for tick in 220:
                if g.groves.target(g)=="Push": break
                g.step(Vector2.ZERO,false,1.0/60)
            g.action(KEY_ENTER)
        g.pos=g.groves.origin+Vector2(384,0)
        var parts=g.bag.duplicate()
        g.action(KEY_ENTER)
        g=reload_slot()
        assert(g.groves.state[id]==4 and g.bag[1]==parts[1]+1)
        die(g)
        g=reload_slot()
        if mode=="Easy":
            assert(g.top and g.checkpoint==r and g.groves.state[id]==4)
            assert(g.pos==g.cave.shrines[r][0] and g.bag[1]==parts[1]+1)
        else:
            assert(g.checkpoint==0 and g.groves.state[id]==0 and g.bag[1]==parts[1])

func storage():
    # Start with a file-only save from the original release.
    var g=h.Run.new(h.cast,4826,false)
    h.book.begin(g,"Hard")
    h.bind_game(g)
    var original=h.book.prefix
    h.book.browser=BrowserCopy.new()
    g=reload_slot()
    assert(not g.top and h.book.slot.mode=="Hard")
    # Keep the old file untouched to simulate closing before IndexedDB sync.
    h.book.prefix="user://pending-"
    g.pos=g.cave.shrines[0][0]
    g.action(KEY_ENTER)
    h.book.prefix=original
    g=reload_slot()
    assert(g.top and g.pos==g.cave.shrines[0][0])
    h.book.prefix="user://pending-"
    die(g)
    h.book.prefix=original
    h.book.load_files()
    assert(not h.book.slot and h.book.journal[0].mode=="Hard")

func run():
    h=load("res://game/mosslight.tscn").instantiate()
    h.book.prefix="user://fixture-"
    h.intro_file="user://fixture-intro"
    root.add_child(h)
    h.pad.select(7)
    h.set_physics_process(false)
    var phase=OS.get_cmdline_user_args()[0]
    match phase:
        "easy": easy()
        "normal": normal()
        "hard": hard()
        "journal": journal()
        "terrain": terrain()
        "storage": storage()
        "expedition": expedition()
        "migration": migration()
        "composed": composed()
        "western": western()
        "districts": districts()
        "groves": groves()
    print("PASS checkpoint ",phase)
    h.score.silence()
    OS.delay_msec(200)
    h.queue_free()
    await process_frame
    quit()
