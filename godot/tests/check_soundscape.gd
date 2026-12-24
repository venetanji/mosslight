extends RefCounted

const Landscape=preload("res://game/soundscape.gd")
const Regions=preload("res://game/regions.gd")
const DT=1.0/60

func check_profiles(view):
    assert(Landscape.BIOMES.size()==Regions.NAMES.size())
    var g=view.game
    var before=g.rng.state
    for id in Regions.NAMES.size():
        g.cave.biomes[0]=id
        var a=Landscape.new()
        var b=Landscape.new()
        for tick in 30:
            var event=a.advance(g,Vector2.INF,.5)
            assert(event==b.advance(g,Vector2.INF,.5) and a.pan==b.pan)
            assert(event=="" or event in view.score.samples)
        assert(a.region==id)
    assert(g.rng.state==before)
    var scene=Landscape.new()
    g.cave.biomes[0]=0
    var water=g.pos+Vector2(22,0)
    assert(scene.advance(g,water,DT)=="spring" and scene.pan>0)
    assert(scene.advance(g,water,3)=="")
    assert(scene.advance(g,Vector2.INF,DT)=="")
    assert(scene.advance(g,g.pos-Vector2(20,0),DT)=="spring" and scene.pan<0)
    g.cave.biomes[0]=8
    scene.advance(g,Vector2.INF,DT)
    var delay=scene.next_gust
    g.active[0].state="windup"
    assert(scene.advance(g,Vector2.INF,delay)=="")
    assert(scene.encounter=="danger" and scene.next_gust==delay)
    g.active[0].state="idle"
    assert(scene.advance(g,Vector2.INF,delay)=="gust")
    print("PASS deterministic biome events, spring direction and windup suppression")

func check_transitions(view):
    view.start(4826,false)
    var score=view.score
    var g=view.game
    for tick in 40: score.update(g,DT)
    var loop=score.themes.dewfall.get_stream_playback()
    var side=score.music_db
    view.command(KEY_ENTER)
    score.update(g,DT)
    assert(g.top and score.scene.overhead and score.music_db<side)
    assert(score.effects.shift.playing and not score.effects.door.playing)
    assert(score.themes.dewfall.get_stream_playback()==loop)
    g.enter_room(g.cave.path[1])
    assert(score.effects.door.playing and not score.effects.shift.playing)
    score.update(g,DT)
    assert(score.themes.dewfall.get_stream_playback()==loop)
    g.enter_room(g.cave.BOSS)
    score.update(g,.18)
    assert(score.scene.encounter=="guardian" and score.weights.size()==2)
    var battle=score.theme_for(g)
    assert(is_equal_approx(score.weights.dewfall+score.weights[battle],1))
    assert(score.weights.dewfall>score.weights[battle])
    g.enter_room(0)
    score.update(g,.25)
    assert(score.weights.size()==1 and score.themes.dewfall.get_stream_playback()==loop)
    for tick in 50:
        score.crossfade(score.FLOORS[tick%3],DT)
        assert(score.weights.size()<=2)
        assert(score.themes.values().filter(func(p):return p.playing).size()<=2)
    print("PASS uninterrupted projection swap, door cleanup and bounded reversible crossfade")

func check_mix(view):
    view.start(5100,true)
    var score=view.score
    var g=view.game
    var limiter=AudioServer.get_bus_effect(AudioServer.get_bus_index("Cave"),0)
    assert(limiter.ceiling_db<0)
    for bus in score.CHANNELS:
        var index=AudioServer.get_bus_index(bus)
        assert(AudioServer.get_bus_send(index)=="Cave")
        score.set_level(bus,-5)
        assert(AudioServer.is_bus_mute(index))
        score.set_level(bus,145)
        assert(not AudioServer.is_bus_mute(index) and AudioServer.get_bus_volume_db(index)==0)
    score.set_level("Music",40)
    score.voice("bat",1.0)
    assert(score.effects.bat.bus=="Warnings" and score.effects.land.bus=="Effects")
    for n in 4:
        for name in ["leap","land","flutter","dash","dive","bounce","smack","whip","blade"]:
            score.cue(name)
            assert(score.active.size()<=score.FULL_LIMIT)
    assert(score.effects.bat.playing)
    score.reduced=true
    assert(score.active.size()<=score.LOW_LIMIT)
    g.cave.biomes[0]=8
    score.update(g,15)
    assert(not score.ambience.playing)
    score.cue("rush")
    assert(score.effects.rush.playing and score.effects.rush.volume_db==score.LEVELS.rush)
    view.command(KEY_M)
    score.cue("block")
    score.voice("beetle",1.0)
    score.update(g,15)
    assert(score.active.is_empty() and score.weights.is_empty() and not score.ambience.playing)
    view.command(KEY_M)
    score.reduced=false
    score.update(g,15)
    assert(score.ambience.playing and score.ambience.bus=="Ambience")
    assert(score.levels.Music==40)
    score.set_level("Music",100)
    score.silence()
    print("PASS independent bus gain, voice priority, full mute and reduced audio")

func run(view):
    view.start(4826,true)
    check_profiles(view)
    check_transitions(view)
    check_mix(view)
