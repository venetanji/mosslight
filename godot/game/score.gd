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
const Field=preload("res://game/field.gd")
const Landscape=preload("res://game/soundscape.gd")
const CHANNELS=["Music","Ambience","Effects","Warnings"]
const FADE_SECONDS=.55
const FULL_LIMIT=8
const LOW_LIMIT=5
var dawn
var effects={}
var themes={}
var scene=Landscape.new()
var levels={}
var active=[]
var weights={}
var music_db=-19.0
var field=Field.new()
var ambience
var detail_db=0.0
var slots=[]
var ranks={}
var samples={}
var paused=false
var view
var muted=false:
    set(value):
        muted=value
        if muted: silence()
var reduced=false:
    set(value):
        reduced=value
        if reduced and ambience:
            ambience.stop()
            field.stop_beds()
            for slot in slots:
                if slot in active and rank_of(slot)==0:
                    effects[slot].stop()
                    active.erase(slot)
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
    dawn=player_for("Music")
    dawn.stream=load("res://sound/dawn.ogg")
    dawn.volume_db=-11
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
    ambience=point_player("Ambience")
    field.beds=[player_for("Ambience"),player_for("Ambience")]
    samples=Field.sample_bank()
    for i in FULL_LIMIT:
        var slot="field%d"%i
        slots.append(slot)
        effects[slot]=point_player("Effects")
    view.tree_exiting.connect(silence)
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
    if dawn: dawn.stop()
    pause_world(false)
    field.stop_beds()
    field.reset_room()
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
        var rank=rank_of(name)
        if rank<=priority and (victim=="" or rank<rank_of(victim)):
            victim=name
    if victim=="": return false
    effects[victim].stop()
    active.erase(victim)
    return true

func play_effect(name,pitch):
    if muted or not effects.has(name): return
    var rank=rank_of(name)
    if not reserve(name,rank): return
    var player=effects[name]
    player.pitch_scale=pitch
    player.volume_db=LEVELS[name]-(5 if reduced and rank<2 else 0)
    player.play()

func voice(kind,size):
    play_effect(kind,clampf(1.0/sqrt(maxf(.01,size)),.75,1.18))

func cue(name):
    if muted: return
    if name in ["loss","clear"]: silence()
    if name=="door":
        # arrive() also runs on a shrine swap. Its shift event follows on
        # the same tick and takes the place of the door sound.
        stop_cues()
        field.reset_room()
        ambience.stop()
        scene.duck=0
        scene.near_water=false
        if view.game.shift_cd>0: return
    if name=="moth_wings":
        spatial(name,Vector2.ZERO,1,-11,scene.variation(name))
        return
    if name=="bounce" and not reduced:
        var key="call%d"%Field.FORMS[view.game.body()]
        spatial(key,Vector2.ZERO,1,-13,scene.variation(key))
        return
    play_effect(name,scene.pitch(name))

func theme_for(game):
    if game.checkpoint==game.Cavern.BOSS and not game.cleared:
        if game.active and game.active[0].has("heart"): return "morella" if game.cave.boss_kind!=3 else "vesper"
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

func point_player(bus):
    var player=AudioStreamPlayer2D.new()
    player.bus=bus
    player.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
    player.max_distance=4096
    player.attenuation=0.01 # distance gain is applied once in Field.place
    player.max_polyphony=1
    view.add_child(player)
    return player

func rank_of(name):
    return ranks.get(name,scene.PRIORITY.get(name,0))

func prune():
    for i in range(active.size()-1,-1,-1):
        var player=effects[active[i]]
        if not player.playing and not player.stream_paused: active.remove_at(i)

func reserve(name,rank):
    prune()
    active.erase(name)
    if active.size()>=(LOW_LIMIT if reduced else FULL_LIMIT) and not evict(rank): return false
    if rank>=2: scene.duck=.38
    active.append(name)
    return true

func spatial(key,offset,rank,gain,pitch):
    if muted or (rank<2 and offset.length()>Field.RANGE): return
    if reduced and rank==0: return
    prune()
    if active.size()==FULL_LIMIT and not evict(rank): return
    var slot=slots.front()
    for candidate in slots:
        if candidate not in active:
            slot=candidate
            break
    if not reserve(slot,rank): return
    var player=effects[slot]
    ranks[slot]=rank
    player.bus="Warnings" if rank>=2 else "Effects"
    player.stream=samples[key] if key in samples else effects[key].stream
    player.pitch_scale=pitch
    player.volume_db=gain+Field.place(player,offset,rank>=2)-(5 if reduced and rank<2 else 0)
    player.play()

# Layer transients from the existing sound bank under the creature calls.
# Each pair keeps its own pitch and position on the warning bus.
const ACCENTS={
    "Rush":["dive",.67], "Volley":["bolt",.76], "Fan":["whip",.8],
    "Crown":["magic",.74], "Brand":["fault",1.32], "Flare":["bloom",.69],
    "Eclipse":["bell",.56], "Kiln":["fault",.69], "Rime":["shatter",1.32],
    "Pulse":["guard",.65], "Fault":["slam",.8], "Bloom":["magic",1.28]
}

func teammate(cue,offset):
    if cue not in LEVELS: return
    spatial(cue,offset,1,LEVELS[cue]-4,scene.pitch(cue))

func actor(f,event):
    if muted or view.game.mode!="play": return
    var offset=f.pos-view.game.pos
    var id=Field.identity(f)
    var key="call%d"%id
    var pitch=clampf(1.0/sqrt(f.scale),.84,1.14)*scene.variation(key)
    match event:
        "tell","rumble":
            if event=="rumble": offset=f.destination-view.game.pos
            if f.has("heart"):
                pitch*=.72
                if f.pattern=="Kiln": spatial("bell",offset,3,-13,1.42)
            spatial(key,offset,3,-8,pitch*(.86 if event=="rumble" else 1))
        "attack":
            var effect=Field.RELEASE.get(f.pattern,f.pattern.to_lower())
            if f.pattern in ["Brand","Crown","Flare","Rime"]: offset=f.mark-view.game.pos
            var rate=scene.variation(effect)
            var gain=LEVELS[effect]
            if f.boss or f.has("rival"):
                if f.pattern in ACCENTS:
                    var accent=ACCENTS[f.pattern]
                    spatial(accent[0],offset,2,-14 if f.has("heart") else -17,accent[1])
                gain+=3
                if f.has("heart"): rate*=.8
            spatial(effect,offset,2,gain,rate)
        "surface":
            spatial("dig",f.destination-view.game.pos,1,-13,pitch)
        "move":
            if field.allow("motion",.6):
                spatial("wings" if Field.Travel.flies(f) else "paws",offset,0,-20,pitch)
        "idle","death","hit":
            if event=="hit" and not field.allow("hit",.2): return
            var death=event=="death"
            var level=-14 if death else -21
            spatial("reply%d"%id,offset,1 if death else 0,level,pitch*{"idle":.96,"hit":1.24,"death":.72}[event])

func grove(game):
    if muted: return
    var cue=Field.mechanism(game)
    spatial(cue[0],cue[1]-game.pos,1,-11,scene.variation(cue[0]))

func pause_world(value):
    if value==paused: return
    paused=value
    for player in field.beds+[ambience]: player.stream_paused=value
    for name in active: effects[name].stream_paused=value

func update(game,dt):
    if muted or game.mode in ["lost","won"]: return
    pause_world(game.mode in ["pause","atlas"])
    var event=scene.advance(game,view.scenery.spring,0 if paused else dt)
    crossfade(theme_for(game),dt)
    if paused: return
    if game.mode=="play": field.tick(self,game,dt)
    if reduced: return
    field.blend(scene,dt)
    if not ambience.playing and scene.encounter=="quiet" and scene.duck==0:
        var offset=view.scenery.spring-game.pos if event=="spring" else Vector2(scene.pan*220,0)
        if event=="":
            offset=field.lamp(game,dt)
            if offset.is_finite(): event="embers"
        if event!="": detail(event,offset)
    if ambience.playing:
        var db=-21 if scene.overhead else -24
        if scene.encounter!="quiet" or scene.duck>0: db=-45
        ambience.volume_db=move_toward(ambience.volume_db,db+detail_db,dt*120)

func detail(event,offset):
    detail_db=Field.place(ambience,offset,false)
    if event in ["spring","gust"]: detail_db-=6
    ambience.stream=samples[event]
    ambience.volume_db=-28+detail_db
    ambience.pitch_scale=scene.variation(event)
    ambience.play()
