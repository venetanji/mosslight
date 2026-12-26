extends SceneTree

const Host=preload("res://native/lan_host.gd")
const Client=preload("res://net/client.gd")
var host
var players=[]

func _initialize(): call_deferred("run")

func dial(code):
    var ca=X509Certificate.new()
    assert(ca.load_from_string(host.lan.public_cert)==OK)
    var c=Client.new([])
    c.symbiosis=true
    assert(c.dial(host.target.url,code,ca,false,Host.Lan.NAME)==OK)
    players.append(c)
    return c

func until(done):
    var limit=Time.get_ticks_msec()+8000
    while not done.call() and Time.get_ticks_msec()<limit:
        assert(host.update())
        for c in players: c.poll()
        await create_timer(.008).timeout
    if not done.call():
        print("Timeout ",players.map(func(c):return [c.status,c.seat,c.last_state]))
        quit(1)
        await process_frame

func run():
    host=Host.new([],4826,false,"private-invite",2,"normal")
    var port=randi_range(30000,38000)
    assert(host.start("127.0.0.1",port))
    var lan=Host.Lan.new()
    var notice=Host.Lan.BUILD+" "+str(port)+" 1 2\n"+host.lan.public_cert
    lan.receive("192.168.1.77",notice.to_ascii_buffer(),10)
    var target=lan.target("192.168.1.77:"+str(port))
    assert(target.certificate==host.lan.public_cert and target.invite=="request")
    var owner=dial(host.invite)
    await until(func(): return owner.party and owner.updated)
    var stranger=dial("request")
    await until(func(): return stranger.request_number!="")
    assert(host.ids[1]==0 and host.boundary.owners[1]=="")
    host.answer(host.requests.keys().front(),false)
    await until(func():return stranger.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED)
    players.erase(stranger)
    var guest=dial("request")
    await until(func(): return guest.request_number!="")
    var id=host.requests.keys().front()
    assert(host.requests[id]==guest.request_number and host.ids[1]==0)
    host.answer(id,true)
    await until(func(): return guest.party and host.ready.all(func(r):return r))
    var old_proof=guest.proof
    guest.stop("leave lobby")
    players.erase(guest)
    await until(func():return not host.ids[1])
    assert(host.boundary.owners[1]=="" and host.boundary.reclaim(old_proof)==-1)
    guest=dial("request")
    await until(func():return guest.request_number!="")
    host.answer(host.requests.keys().front(),true)
    await until(func():return guest.party and host.ready.all(func(r):return r))
    for c in players: assert(c.send("launch "+str(c.epoch)))
    await until(func():return guest.running and guest.last_state>5)
    var proof=guest.proof
    guest.stop("test")
    players.erase(guest)
    await until(func():return not host.running())
    var returning=dial(proof)
    await until(func():return returning.running and returning.last_state>15)
    assert(returning.seat==1 and host.requests.is_empty())
    for c in players: c.stop("done")
    host.socket.close()
    print("PASS LAN host, discovery, declined and approved seats, launch and rejoin")
    quit()
