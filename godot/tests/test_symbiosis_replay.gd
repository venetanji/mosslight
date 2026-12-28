extends SceneTree

var c
var sent=0
var previous=-1
var stream
var confirmed=false

func _initialize():
    var ca=X509Certificate.new()
    assert(ca.load(OS.get_environment("MOSS_CERT"))==OK)
    c=preload("res://net/client.gd").new([])
    c.symbiosis=true
    var url="wss://127.0.0.1:"+OS.get_environment("MOSS_PORT")
    assert(c.dial(url,OS.get_environment("MOSS_CODE"),ca)==OK)

func _physics_process(_dt):
    c.poll()
    if c.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED: return true
    if not c.party or not c.lobby: return false
    if not confirmed:
        confirmed=true
        c.send("launch "+str(c.epoch))
        stream=FileAccess.get_file_as_string("user://trace%d.txt"%c.seat).split("\n",false)
    if c.party.actors[0].depth==2:
        assert(not c.party.ended and c.party.tick==stream.size())
        print("PASS replay seat ",c.seat," tick ",c.party.tick)
        c.socket.close()
        return true
    if not c.running: return false
    if c.epoch!=previous:
        previous=c.epoch
        sent=c.last_state
    while sent<mini(stream.size(),c.last_state+9):
        assert(c.send("i %d %d %s"%[c.epoch,sent+1,stream[sent]]))
        sent+=1
    return false
