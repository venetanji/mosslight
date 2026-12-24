extends "res://tests/test_party.gd"

const Host=preload("res://net/host.gd")
const Wire=Host.Wire
const Join=preload("res://net/join.tscn")
var host
var clients=[]
var count=0

func network_tick():
    host.tick()
    for device in clients: device._physics_process(team.DT)
    count+=1
    if count%6==0: await process_frame

func settle(n):
    for i in n: await network_tick()

func check_packets():
    var one=Wire.encode(0,1,{move=Vector2.RIGHT,actions=[KEY_L]}).split(" ")
    assert(Wire.decode(one,0,0).actions==[KEY_L])
    assert(not Wire.decode(one,0,1))
    assert(not Wire.decode(one,1,0))
    for bad in ["i 0 1 101 0 0 0","i 0 1 -1 0 0 -1","i 0 1 0 0 0 65536","hit 0 2","i 0 2 0 0 0 0 1","i 0 1 NaN 0 0 3"]:
        assert(not Wire.decode(bad.split(" "),0,0))

func delayed_inputs(cast):
    # Time is in 60 Hz ticks. Three ticks in each direction, +/- one.
    var server=Host.new(cast,4826,false,"test-only-code")
    var mirror=preload("res://net/client.gd").new(cast)
    mirror.party=Host.Party.new(cast,4826,false)
    mirror.seat=0
    mirror.layout=server.layout
    server.ready=[true,true]
    var tx=[]
    var rx=[]
    var parries=0
    var sent=0
    var player=server.party.actors[0]
    for t in 360:
        var data={move=Vector2.RIGHT if t%60<30 else Vector2.LEFT,actions=[]}
        if t%100==0:
            data.actions=[KEY_L]
            sent+=1
        var packet=Wire.encode(0,t+1,data).split(" ")
        var f=Wire.decode(packet,0,t)
        mirror.waiting.append(f)
        mirror.predict(f)
        if t%37!=13:
            tx.append([t+2+t%3,packet])
        while tx and tx[0][0]<=t:
            var next=tx.pop_front()[1]
            assert(server.receive(0,next))
            assert(not server.receive(0,next))
        var before=player.guard
        server.advance()
        if player.guard>before: parries+=1
        if t%3==0:
            var msg=["state",server.layout,server.ack[0],true,Wire.snapshot(server.party)]
            rx.append([t+2+(t/3)%3,bytes_to_var(var_to_bytes(msg))])
        while rx and rx[0][0]<=t: mirror.apply_state(rx.pop_front()[1])
    assert(server.party.tick==360 and server.dropped>300 and server.ack[0]>350)
    mirror.corrections.sort()
    print("PASS simulated 100 ms RTT +/- 1 tick per leg, missing 1/37, duplicates ",server.dropped,
        " guard activations ",parries,"/",sent," correction px p95 ",mirror.corrections[int(mirror.corrections.size()*.95)])
    for i in 20: server.receive(0,Wire.encode(0,370+i,{}).split(" "))
    assert(server.queued[0].size()==12)

func socket_test():
    var key=CryptoKey.new()
    var cert=X509Certificate.new()
    assert(key.load(OS.get_environment("MOSS_KEY"))==OK)
    assert(cert.load(OS.get_environment("MOSS_CERT"))==OK)
    for i in 2:
        var device=Join.instantiate()
        root.add_child(device)
        device.set_physics_process(false)
        clients.append(device)
    delayed_inputs(clients[0].cast)
    var invite=Crypto.new().generate_random_bytes(5).hex_encode()
    host=Host.new(clients[0].cast,4826,false,invite)
    team=host.party
    var port=randi_range(24000,39000)
    assert(host.listen(port,"127.0.0.1",key,cert)==OK)
    # A wrong invite cannot reserve a seat or obtain a reconnect credential.
    var stranger=preload("res://net/client.gd").new([])
    assert(stranger.dial("wss://127.0.0.1:"+str(port),"incorrect",cert)==OK)
    for i in 180:
        host.poll()
        stranger.poll()
        if stranger.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED: break
        await process_frame
    assert(stranger.hello and not stranger.token and host.ids==[0,0])
    assert(stranger.socket.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED)
    for view in clients:
        view.endpoint.text="wss://127.0.0.1:"+str(port)
        view.code.text=invite
        view.connect_party()
    for i in 600:
        await network_tick()
        if clients.all(func(d):return d.client and d.client.running): break
    assert(clients.all(func(d):return d.client and d.client.running))
    if clients[0].seat==1: clients.reverse()
    assert(host.tokens[0]!=host.tokens[1] and host.tokens[0]==clients[0].client.token)
    assert(clients[0].game!=clients[1].game and clients[1].seat==1)
    var start=Time.get_ticks_msec()
    var initial=host.payload_bytes
    g=team.actors[0]
    ally=team.actors[1]
    for actor in team.actors: actor.pos=g.cave.shrines[0][0]
    await settle(15)
    clients[0].command(KEY_ENTER)
    clients[1].command(KEY_ENTER)
    await settle(45)
    assert(g.top and clients[0].game.top and clients[1].game.top)
    assert(team.transitions==1 and host.layout==Wire.layout(clients[1].game))
    g.damage(100,0)
    await settle(12)
    assert(clients[0].game.mode=="down")
    ally.pos=g.pos
    clients[1].pad.held[JOY_BUTTON_Y]=true
    await settle(150)
    clients[1].pad.held.clear()
    assert(g.hp==2 and clients[0].game.mode=="play")
    clients[0].pad.stick=Vector2.RIGHT
    clients[1].pad.stick=Vector2.LEFT
    await settle(24)
    assert(g.pos.x>ally.pos.x)
    print("PASS WSS two join scenes, shift, rescue / ticks ",team.tick," ms ",Time.get_ticks_msec()-start,
        " bytes ",host.payload_bytes-initial," static bytes (host + clients) ",OS.get_static_memory_usage())
    for view in clients:
        view.client.socket.close()
        view.queue_free()
    host.socket.close()
    clients.clear()
    await process_frame

func run():
    check_packets()
    await socket_test()
    await process_frame
    print("PASS private party")
    quit()
