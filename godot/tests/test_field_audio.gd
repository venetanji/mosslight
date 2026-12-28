extends SceneTree

const Field=preload("res://game/field.gd")
var h
var score

func _initialize(): call_deferred("run")

func last():
    return score.effects[score.active.back()]

func roster():
    var seen={}
    for top in [false,true]:
        h.start(4826,top)
        var g=h.game
        for depth in range(1,6):
            g.depth=depth
            g.load_floor()
            for f in g.cave.foes:
                var id=Field.identity(f)
                seen[id]=true
                score.stop_cues()
                var before=g.rng.state
                score.actor(f,"tell")
                assert(last().stream==score.samples["call%d"%id] and last().bus=="Warnings")
                assert(last().volume_db>=-12)
                assert(g.rng.state==before)
        g.enter_room(0)
        var f=g.active[0]
        f.pos=g.pos+Vector2(12,0)
        score.stop_cues()
        g.start_tell(f)
        assert(score.active.size()==1 and score.rank_of(score.active.back())==3)
        for pattern in ["Brand","Crown","Flare","Rime","Kiln","Volley","Fault","Pulse","Bloom","Bolt","Fan","Rush","Slam"]:
            f.pattern=pattern
            f.mark=g.pos+Vector2(-48,0)
            score.actor(f,"attack")
            assert(last().stream==score.effects[Field.RELEASE.get(pattern,pattern.to_lower())].stream)
            assert(last().bus=="Warnings" and score.active.size()<=score.FULL_LIMIT)
            if pattern in ["Brand","Crown","Flare","Rime"]:
                assert(last().position.x<h.get_viewport_rect().size.x/2)
        score.stop_cues()
        f.state="idle"
        g.hit(f,1,0)
        assert(score.effects[score.active[0]].stream==score.samples["reply%d"%Field.identity(f)])
        score.stop_cues()
        f.hp=1
        g.hit(f,999,0)
        assert(f.hp==0 and score.rank_of(score.active[0])==1)
    assert(seen.size()==31,str(seen.keys()))
    var hashes={}
    for sample in score.samples.values():
        assert(sample.get_length()>.1 and sample.data.size()>4000)
        hashes[hash(sample.data)]=true
    assert(hashes.size()==77)
    # A nominally punctual event can still miss the tell if its clip has
    # dead air. Require a strong sample in the first 30 ms before pitch.
    for id in 32:
        var call=score.samples["call%d"%id]
        var pcm=call.data
        var peak=0
        for i in int(call.mix_rate*.03):
            peak=maxi(peak,absi(pcm.decode_s16(i*2)))
        assert(peak>2600,"late onset for call %d"%id)
    for roll in [0,7,56]:
        h.game.variants=roll
        for form in 4:
            h.game.form=form
            var body=h.game.body()
            score.cue("bounce")
            assert(last().stream==score.samples["call%d"%Field.FORMS[body]])
    print("PASS 31 encounter identities, slime, 77 distinct cuts, 13 releases, hit and death in both views")

func travel():
    h.start(4826,false)
    var g=h.game
    var f=g.active[0]
    f.native=6
    f.departure=g.pos-Vector2(25,0)
    f.destination=g.pos+Vector2(64,0)
    f.state="burrow"
    f.clock=Field.Travel.RUMBLE
    Field.Travel.burrow(g,f,.016)
    var tell=last()
    assert(tell.stream==score.samples.call6 and tell.position.x>320)
    f.clock+=.016
    Field.Travel.burrow(g,f,.016)
    assert(score.active.size()==1)
    f.clock=Field.Travel.RISE
    Field.Travel.burrow(g,f,.016)
    assert(last().stream==score.samples.dig and score.active.size()==2)
    var a=score.scene.get_script().new()
    var b=score.scene.get_script().new()
    var pitches={}
    for i in 15:
        var pitch=a.variation("call6")
        assert(pitch==b.variation("call6"))
        pitches[pitch]=true
    assert(pitches.size()>1)
    score.stop_cues()
    score.spatial("paws",Vector2(0,400),0,-15,1)
    assert(score.active.is_empty())
    score.spatial("call6",Vector2(0,400),3,-8,1)
    assert(last().volume_db==-12)
    print("PASS burrow threshold, destination, cooldown, deterministic pitch and 2D range")

func transitions():
    h.start(5100,false)
    var g=h.game
    var field=score.field
    var lamp=g.cave.props[g.checkpoint].filter(func(p):return p[0]==2).front()
    var original=g.pos
    g.pos=lamp[1]-Vector2(24,44)
    score.update(g,1.5)
    assert(score.ambience.stream==score.samples.embers and score.ambience.position.x>320)
    assert(not field.lamp(g,.5).is_finite())
    g.pos=original
    var paths={}
    for i in Field.Regions.NAMES.size():
        g.cave.biomes[0]=i
        score.update(g,.2)
        assert(field.ids.has(i))
        score.update(g,1)
        var player=field.beds[field.ids.find(i)]
        assert(player.playing and player.stream.loop and player.stream.get_length()>4)
        if i==0: assert(is_equal_approx(player.volume_db,field.bed_db))
        if i==13: assert(is_equal_approx(player.volume_db,field.bed_db-6))
        paths[player.stream.resource_path]=true
        var stream=player.get_stream_playback()
        if i==0:
            h.command(KEY_ENTER)
            score.update(h.game,.1)
            assert(h.game.top and player.get_stream_playback()==stream)
            g=h.game
    assert(paths.size()==20)
    for event in ["spring","gust","embers"]:
        score.detail(event,Vector2.ZERO)
        assert(score.ambience.volume_db==(-28 if event=="embers" else -34))
        score.update(g,.1)
        assert(score.ambience.volume_db==(-21 if event=="embers" else -27))
        score.ambience.stop()
    for i in 12:
        g.cave.biomes[0]=i
        score.update(g,.11)
        assert(field.beds.filter(func(p):return p.playing).size()<=2)
    score.update(g,1)
    score.update(g,1)
    assert(field.ids.has(11))
    h.command(KEY_P)
    score.update(g,.1)
    assert(score.paused and field.beds[field.ids.find(11)].stream_paused)
    h.command(KEY_P)
    score.update(g,.1)
    assert(not score.paused and not field.beds[field.ids.find(11)].stream_paused)
    score.reduced=true
    assert(field.ids==[-1,-1])
    score.stop_cues()
    score.actor(g.active[0],"idle")
    assert(score.active.is_empty())
    score.actor(g.active[0],"tell")
    assert(last().bus=="Warnings")
    score.reduced=false
    print("PASS 20 regional loops, reversal, projection continuity, pause, resume and reduced warnings")

func groves():
    for top in [false,true]:
        h.start(1002,top)
        var g=h.game
        var grove=g.groves
        var seen={}
        for room in grove.sites:
            g.enter_room(room)
            for f in g.active: f.hp=0
            grove.transfer(g)
            var kind=grove.sites[room].kind
            seen[kind]=true
            for step in [1,2,3,4]:
                g.pos=grove.origin+Vector2([0,154,205,256,384][step],0)
                grove.update(g,step)
                var key=Field.GROVE[kind]
                if step==2 and kind==grove.ORE: key="moth_wings"
                if step==3: key="vines"
                if step==4: key="bloom_pick"
                assert(last().stream==score.samples[key] and last().bus=="Effects")
            grove.transfer(g)
        assert(seen.size()==3)
    print("PASS stone, seed, ore, moth, opening and bloom cues at grove changes in both views")

func levels(buffer):
    var peak=0.0
    var energy=Vector2.ZERO
    for frame in buffer:
        peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
        energy+=frame*frame
    return [peak,energy]

func measure():
    h.start(4826,false)
    var g=h.game
    var meter=AudioEffectCapture.new()
    var f=g.active[0]
    score.silence()
    meter.buffer_length=.8
    AudioServer.add_bus_effect(0,meter)
    score.set_level("Effects",0)
    score.set_level("Ambience",0)
    score.set_level("Music",0)
    for side in [-1,1]:
        score.stop_cues()
        await create_timer(.18).timeout
        meter.clear_buffer()
        f.pos=g.pos+Vector2(side*180,0)
        score.actor(f,"tell")
        await create_timer(.26).timeout
        var data=levels(meter.get_buffer(meter.get_frames_available()))
        print("Warnings only, source ",side," peak ",data[0]," energy ",data[1])
        assert(data[0]>.005 and data[0]<1)
        assert(side*(data[1].y-data[1].x)>0)
    for bus in score.CHANNELS: score.set_level(bus,100)
    score.update(g,1)
    meter.clear_buffer()
    f.pos=g.pos
    for i in score.FULL_LIMIT: score.spatial("call21",Vector2.ZERO,3,-8,1.0)
    await create_timer(.27).timeout
    var peak=levels(meter.get_buffer(meter.get_frames_available()))[0]
    print("Eight overlapping warnings and background peak ",linear_to_db(peak)," dBFS")
    assert(peak>.01 and peak<.9)
    score.muted=true
    await create_timer(.22).timeout
    meter.clear_buffer()
    await create_timer(.08).timeout
    assert(levels(meter.get_buffer(meter.get_frames_available()))[0]<.00001)
    AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
    score.muted=false
    print("PASS native stereo direction, warning isolation, output ceiling and mute")

func run():
    h=load("res://game/mosslight.tscn").instantiate()
    h.direct=true
    h.intro_file=""
    root.add_child(h)
    h.set_physics_process(false)
    score=h.score
    roster()
    boss_audio()
    network_combat()
    travel()
    transitions()
    groves()
    await measure()
    score.update(h.game,.2)
    h.free()
    assert(score.active.is_empty() and score.weights.is_empty() and score.field.ids==[-1,-1])
    var duo=load("res://game/local_party.tscn").instantiate()
    root.add_child(duo)
    for view in duo.views:
        view.score.actor(view.game.active[0],"tell")
        view.score.update(view.game,1)
        assert(view.score.muted and view.score.active.is_empty() and view.score.field.ids==[-1,-1])
    duo.free()
    await create_timer(.16).timeout # let the last mixer buffers drain
    print("PASS field audio teardown and muted party views")
    quit()

func boss_audio():
    var client=preload("res://net/client.gd")
    h.start(4826,false)
    var g=h.game
    g.world.party=true
    for depth in range(1,6):
        g.depth=depth
        g.load_floor()
        g.enter_room(g.Cavern.BOSS)
        var f=g.active[0]
        var patterns=g.Combat.OPENERS[f.guardian]+g.Combat.FINISHERS[f.guardian]+[g.Combat.TRIAL[f.guardian]]
        if depth==5:
            g.Combat.awaken(f,true)
            for phase in g.Combat.HEART_MOVES: patterns.append_array(phase)
        for pattern in patterns:
            score.stop_cues()
            f.state="idle"
            f.pattern=pattern
            var old=g.active.duplicate(true)
            f.state="windup"
            client.encounter_audio(g,old)
            assert(last().bus=="Warnings" and score.rank_of(score.active.back())==3)
            old=g.active.duplicate(true)
            f.state="open" if pattern=="Eclipse" else "strike"
            f.releases=f.get("releases",0)+1
            score.stop_cues()
            client.encounter_audio(g,old)
            var effect=score.effects[Field.RELEASE.get(pattern,pattern.to_lower())]
            assert(score.active.any(func(key):return score.effects[key].stream==effect.stream and score.effects[key].bus=="Warnings"))
            score.stop_cues()
            client.encounter_audio(g,g.active.duplicate(true))
            assert(not score.active)
    print("PASS LAN guardian tells, Nightheart releases, instant counters and duplicate suppression")

func network_combat():
    var server=preload("res://net/symbiosis_host.gd").new(h.cast,4826,false,"test",2,"normal")
    var listener=preload("res://net/client.gd").new(h.cast)
    listener.party=server.Protocol.Party.new(h.cast,4826,false)
    listener.symbiosis=true
    listener.seat=1
    listener.layout=server.layout
    listener.epoch=0
    listener.last_state=0
    listener.teammate_sound.connect(score.teammate)
    h.bind_game(listener.party.actors[1])
    server.ids=[1,2]
    server.ready.fill(true)
    server.boundary.launched=true
    var p=server.party
    p.actors[0].weapon=1
    for i in 2: server.queued[i].append({seq=1,attack=true,move=Vector2.ZERO,jump=false,dash=false,use=false})
    server.advance()
    var f=p.actors[0].active[0]
    assert(not f.boss and not f.has("rival"))
    f.state="windup"
    f.pattern="Bolt"
    score.stop_cues()
    var packet=func():
        var meta=[[],[],[],true,false,server.sounds]
        return bytes_to_var(var_to_bytes(["state",server.layout,1,true,server.Protocol.snapshot(p),0,meta]))
    listener.apply_state(packet.call())
    assert("whip" in score.active)
    assert(score.active.any(func(key):return score.effects[key].stream==score.effects.blade.stream))
    assert(score.active.any(func(key):return score.effects[key].stream==score.samples["call%d"%Field.identity(f)]))
    score.stop_cues()
    listener.apply_state(packet.call())
    assert(not score.active)
    p.tick+=1
    p.actors[0].release(f)
    listener.apply_state(packet.call())
    assert(score.active.size()==1 and last().stream==score.effects.bolt.stream)
    score.stop_cues()
    p.tick+=1
    p.actors[1].hit(f,1,0)
    listener.apply_state(packet.call())
    assert("smack" in score.active)
    assert(score.active.any(func(key):return score.effects[key].stream==score.samples["reply%d"%Field.identity(f)]))
    print("PASS client mix for local and teammate swings, ordinary tell, release and damage")
