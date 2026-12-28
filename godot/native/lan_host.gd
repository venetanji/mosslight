extends "res://net/symbiosis_host.gd"

# One temporary expedition lives alongside the host player's normal client.
# The first seat uses a private in-process invite. Guests must be approved
# over their existing TLS connection before we allocate a seat.
const Lan=preload("res://net/lan.gd")
var requests={}
var target={}
var address=""

static func open(cast,ip,count,difficulty,port=8443):
    if not Lan.private_ip(ip) or ip not in IP.get_local_addresses() or count not in range(2,5): return null
    var code=Crypto.new().generate_random_bytes(20).hex_encode()
    var h=load("res://native/lan_host.gd").new(cast,randi_range(1000,9999),false,code,count,difficulty)
    if not h.start(ip,port): return null
    h.lan.advertise(ip,port)
    if not h.lan.game_port:
        h.socket.close()
        return null
    return h

func start(ip,port):
    var crypto=Crypto.new()
    var key=crypto.generate_rsa(2048)
    if not key: return false
    var cert=crypto.generate_self_signed_certificate(key,"CN="+Lan.NAME)
    if not cert: return false
    snapshot_interval=1
    if listen(port,ip,key,cert)!=OK: return false
    lan=Lan.new()
    lan.public_cert=cert.save_to_string()
    address=ip+":"+str(port)
    target=Lan.local_target(address,lan.public_cert)
    target.invite=invite
    return true

func join(id,fields,now):
    if requests.has(id):
        if fields[0]!="ping": reject(id)
        return
    if fields.size()!=4 or fields[0]!="request":
        super.join(id,fields,now)
        return
    if fields[1]!=Protocol.BUILD or fields[3]!=party.recipe or not ids[0] or boundary.launched or now>=expires or not boundary.owners.has(""):
        reject(id)
        return
    var number=Crypto.new().generate_random_bytes(3).hex_encode().to_upper()
    requests[id]=number
    pending[id]=now+45000
    send(id,["request",number])

func disconnected(id):
    requests.erase(id)
    var seat=ids.find(id)
    if seat>0 and not boundary.launched:
        boundary.owners[seat]=""
        tokens[seat]=""
        confirmed[0]=false
    super.disconnected(id)

func answer(id,accept):
    if not requests.has(id): return
    requests.erase(id)
    if not accept or not pending.has(id) or pending[id]<Time.get_ticks_msec():
        reject(id)
        return
    super.join(id,["join",Protocol.BUILD,invite,party.recipe],Time.get_ticks_msec())

func update():
    tick()
    if ids[0] and not party.ended: lan.announce(self,Time.get_ticks_msec())
    return not failed and (boundary.launched or not boundary.owners.has("") or Time.get_ticks_msec()<expires)

func close():
    lan.udp.close()
    socket.close()
