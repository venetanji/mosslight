extends RefCounted

const FLOORS=["dewfall","ruins","sporeheart"]
const GUARDIANS=["vesper","cairn","morella"]

const LEVELS={
    "bell":-13,"feather":-16,"hurt":-11,"guard":-16,"door":-14,"loss":-9,"clear":-9,
    "leap":-14,"flutter":-16,"land":-21,"dash":-15,"dive":-13,"bounce":-14,
    "whip":-15,"blade":-15,"pike":-14,"wand":-18,"magic":-15,"shift":-15,
    "smack":-11,"resist":-15,"weak":-12,"block":-14,"shatter":-11,"absorb":-17,
    "bat":-18,"beetle":-16,"cap":-16,"rush":-15,"slam":-13,"fan":-16,"bolt":-16,
    "pulse":-13,"fault":-13,"bloom":-13
}
const Landscape=preload("res://game/soundscape.gd")
const CHANNELS=["Music","Ambience","Effects","Warnings"]
const FADE_SECONDS=.55
const FULL_LIMIT=8
const LOW_LIMIT=5
var effects={}
var themes={}
var scene=Landscape.new()
var levels={}
var active=[]
var weights={}
var music_db=-19.0
var ambience=AudioStreamPlayer.new()
var samples={}
var panner
var view
var muted=false:
    set(value):
        muted=value
        if muted: silence()
var reduced=false:
    set(value):
        reduced=value
        if reduced:
            ambience.stop()
            while active.size()>LOW_LIMIT: evict(4)

func player_for(bus):
    var player=AudioStreamPlayer.new()
    # Use Godot's bus graph on the single-threaded web export as well.
    player.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
    player.bus=bus
    player.max_polyphony=1
    view.add_child(player)
    return player

func attach(host):
    view=host
    for bus in CHANNELS: set_level(bus,100)
    for name in LEVELS:
        var player=player_for(scene.bus_for(name))
        player.stream=load("res://sound/"+name+".wav")
        player.volume_db=LEVELS[name]
        effects[name]=player
    for theme in FLOORS+GUARDIANS:
        var player=player_for("Music")
        player.stream=load("res://sound/"+theme+".ogg")
        player.stream.loop=true
        player.volume_db=-60
        themes[theme]=player
    ambience.bus="Ambience"
    ambience.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
    view.add_child(ambience)
    panner=AudioServer.get_bus_effect(AudioServer.get_bus_index("Ambience"),0)
    for profile in scene.PROFILES.values():
        for clip in [profile.air,profile.water]:
            if clip!="" and not samples.has(clip):
                samples[clip]=load("res://sound/"+clip+".wav")
    reduced="--reduced-audio" in OS.get_cmdline_user_args()
    view.add_child(preload("res://game/mix_panel.gd").new())

func set_level(bus,percent):
    if bus not in CHANNELS: return
    var index=AudioServer.get_bus_index(bus)
    var level=clampi(percent,0,100)
    levels[bus]=level
    AudioServer.set_bus_mute(index,level==0)
    AudioServer.set_bus_volume_db(index,linear_to_db(maxi(1,level)/100.0))

func stop_cues():
    for name in active: effects[name].stop()
    active.clear()

func silence():
    stop_cues()
    for player in themes.values(): player.stop()
    weights.clear()
    ambience.stop()
    scene=Landscape.new()
    music_db=-19.0

# Break equal priorities by age. A step cannot evict a windup, even in
# reduced mode. Each named clip has exactly one reusable player.
func evict(priority):
    var victim=""
    for name in active:
        var rank=scene.PRIORITY.get(name,0)
        if rank<=priority and (victim=="" or rank<scene.PRIORITY.get(victim,0)):
            victim=name
    if victim=="": return false
    effects[victim].stop()
    active.erase(victim)
    return true

func play_effect(name,pitch):
    if muted or not effects.has(name): return
    for i in range(active.size()-1,-1,-1):
        if not effects[active[i]].playing: active.remove_at(i)
    var rank=scene.PRIORITY.get(name,0)
    active.erase(name)
    if active.size()>=(LOW_LIMIT if reduced else FULL_LIMIT) and not evict(rank): return
    if rank>=2: scene.duck=.38
    var player=effects[name]
    player.pitch_scale=pitch
    player.volume_db=LEVELS[name]-(5 if reduced and rank<2 else 0)
    player.play()
    active.append(name)

func voice(kind,size):
    play_effect(kind,clampf(1.0/sqrt(maxf(.01,size)),.75,1.18))

func cue(name):
    if muted: return
    if name in ["loss","clear"]: silence()
    if name=="door":
        # arrive() also runs on a shrine swap. Its shift event follows on
        # the same tick and takes the place of the door sound.
        stop_cues()
        scene.duck=0
        scene.near_water=false
        if view.game.shift_cd>0: return
    play_effect(name,scene.pitch(name))

func theme_for(game):
    if game.checkpoint==game.Cavern.BOSS and not game.cleared:
        return GUARDIANS[game.cave.boss_kind-1]
    return FLOORS[(game.depth-1)%FLOORS.size()]

func crossfade(target,dt):
    # If a third request arrives mid-fade, retire the quieter player first.
    # Reversing a fade never restarts either stream.
    if not weights.has(target):
        if weights.size()==2:
            var pair=weights.keys()
            target=pair[0] if weights[pair[0]]>=weights[pair[1]] else pair[1]
        else:
            weights[target]=0.0
            themes[target].volume_db=-70
            themes[target].play()
    music_db=move_toward(music_db,scene.music_db,dt*48)
    for key in weights.keys():
        var weight=move_toward(weights[key],1.0 if key==target else 0.0,dt/FADE_SECONDS)
        if weight==0 and key!=target:
            themes[key].stop()
            weights.erase(key)
        else:
            weights[key]=weight
            themes[key].volume_db=music_db+linear_to_db(maxf(.001,weight))

func update(game,dt):
    if muted or game.mode in ["lost","won"]: return
    var event=scene.advance(game,view.scenery.spring,dt)
    crossfade(theme_for(game),dt)
    if not reduced and event!="" and not ambience.playing:
        panner.pan=scene.pan
        ambience.stream=samples[event]
        ambience.volume_db=-38
        ambience.play()
    if ambience.playing:
        var db=-31 if scene.overhead else -34
        if scene.encounter!="quiet" or scene.duck>0: db=-52
        ambience.volume_db=move_toward(ambience.volume_db,db,dt*120)
