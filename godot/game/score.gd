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
var effects={}
var themes={}
var muted=false

func attach(view):
    for cue in LEVELS:
        var player=AudioStreamPlayer.new()
        player.stream=load("res://sound/"+cue+".wav")
        player.volume_db=LEVELS[cue]
        view.add_child(player)
        effects[cue]=player
    for theme in FLOORS+GUARDIANS:
        var player=AudioStreamPlayer.new()
        player.stream=load("res://sound/"+theme+".ogg")
        player.stream.loop=true
        player.volume_db=-60
        view.add_child(player)
        themes[theme]=player

func silence():
    for player in effects.values(): player.stop()
    for player in themes.values(): player.stop()

func voice(kind,size):
    # One voice per species. Large creatures call lower, including guardians.
    if muted: return
    var player=effects[kind]
    player.pitch_scale=clampf(1.0/sqrt(size),.75,1.18)
    player.play()

func cue(name):
    if muted: return
    if name in ["loss","clear"]: silence()
    if name=="door":
        effects.loss.stop()
        effects.clear.stop()
    if name in ["leap","land","whip","blade","smack","rush","bolt"]:
        effects[name].pitch_scale=randf_range(.94,1.06)
    effects[name].play()

func theme_for(game):
    if game.checkpoint==game.Cavern.BOSS and not game.cleared:
        return GUARDIANS[game.cave.boss_kind-1]
    return FLOORS[(game.depth-1)%FLOORS.size()]

func update(game,dt):
    if muted or game.mode in ["lost","won"]: return
    var theme=theme_for(game)
    for key in themes:
        var player=themes[key]
        if key==theme:
            if not player.playing:
                player.volume_db=-48
                player.play()
            var target=-19 if game.mode=="play" else -30
            player.volume_db=move_toward(player.volume_db,target,dt*52)
        elif player.playing:
            player.volume_db-=dt*70
            if player.volume_db<=-54: player.stop()
