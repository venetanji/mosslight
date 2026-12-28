extends "res://game/pixel_ui.gd"

const Releases=preload("res://native/releases.gd")
const BACKDROP=preload("res://native/cavern.png")
const LOGO=preload("res://native/logo.png")
const VISIBLE_ROWS=3
const HEADERS=["User-Agent: Mosslight-Linux","Accept: application/vnd.github+json","Cache-Control: no-cache"]

var standalone=OS.has_feature("lan_browser")
var library
var selected=""
var offset=0
var age=0.0
var status="Checking"
var message=""
var downloading=""
var busy=""
var listing=HTTPRequest.new()
var transfer=HTTPRequest.new()
var page=1
var fetched={}
var tone=AudioStreamPlayer.new()
var repeat_time=0.0
var held_dir=0
var actions=[]
var offline=false
var installed_ok=true
const Lan=preload("res://net/lan.gd")
var lan
var room=""
var listening=false
var waiting=false
var starting_host
var setup=false
var finding=false
var digits=[]
var digit=3
var search_until=0
var option=0
var choices=[2,1,0]
var addresses=[]
const LEVELS=["easy","normal","hard"]
var foliage=preload("res://native/lan_art.gd").new()

func _ready():
    get_window().title="Mosslight"
    get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
    Engine.max_fps=60
    texture_filter=TEXTURE_FILTER_NEAREST
    for id in ["buttons","type","light"]:
        art[id]=load("res://game/"+id+".png")
    Input.joy_connection_changed.connect(select_pad)
    select_pad()
    add_child(tone)
    tone.stream=preload("res://sound/leap.wav")
    tone.volume_db=-19
    add_child(listing)
    listing.use_threads=true
    listing.timeout=7
    listing.body_size_limit=4*1024*1024
    listing.request_completed.connect(listed)
    add_child(transfer)
    transfer.use_threads=true
    transfer.timeout=600
    transfer.accept_gzip=false
    transfer.request_completed.connect(downloaded)
    if standalone:
        toggle_lan()
        if get_tree().has_meta("lan_return"):
            message=get_tree().get_meta("lan_return")
            get_tree().remove_meta("lan_return")
        return
    var folder=OS.get_environment("MOSSLIGHT_LIBRARY")
    if not library:
        library=Releases.new(folder if folder else OS.get_executable_path().get_base_dir())
    selected=library.last if library.last else library.bundle
    align_selection()
    library.discard_partial()
    offline=offline or OS.get_environment("MOSSLIGHT_OFFLINE")=="1"
    refresh()
    if OS.has_environment("MOSS_LAN_RESULT"):
        toggle_lan()
        if lan.access not in ["join","rejoin"]:
            message=OS.get_environment("MOSS_LAN_RESULT")
        OS.unset_environment("MOSS_LAN_RESULT")
    elif get_tree().has_meta("lan_return"):
        var feedback=get_tree().get_meta("lan_return")
        get_tree().remove_meta("lan_return")
        toggle_lan()
        if feedback is String: message=feedback
    print("Mosslight launcher | ",library.tags," | ",pad.layout())

func select_pad(_id=-1,_connected=false):
    var ids=Input.get_connected_joypads()
    pad.select(ids[0] if ids else -1)
    if ids: Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
    held_dir=0

func refresh():
    if downloading or busy: return
    message=""
    if offline:
        status="Offline"
        return
    listing.cancel_request()
    page=1
    fetched={}
    status="Checking"
    list_page()

func list_page():
    var url=Releases.FEED+"?per_page=%d&page=%d"%[Releases.PAGE_SIZE,page]
    if listing.request(url,HEADERS)!=OK: status="Offline"

func listed(result,code,_headers,body):
    # Keep the exact asset used to start a download if a refresh finishes late.
    if downloading or busy:
        status="Online" if library.available else "Offline"
        return
    var rows=null
    if result==HTTPRequest.RESULT_SUCCESS and code==200:
        rows=JSON.parse_string(body.get_string_from_utf8())
    if not rows is Array:
        status="Try later" if code in [403,429] else "Offline"
        print("Release list unavailable | ",result," / ",code)
        return
    fetched.merge(Releases.parse(rows))
    if rows.size()==Releases.PAGE_SIZE:
        page+=1
        list_page()
        return
    library.available=fetched
    library.sort_tags()
    align_selection()
    status="Online"
    print("Mosslight releases | ",library.available.keys())

func align_selection():
    if library.tags.is_empty():
        selected=""
        return
    if not library.tags.has(selected): selected=library.tags.front()
    var index=library.tags.find(selected)
    offset=clampi(offset,maxi(0,index-VISIBLE_ROWS+1),index)
    offset=mini(offset,maxi(0,library.tags.size()-VISIBLE_ROWS))

func toggle_lan():
    if busy or downloading or setup or finding: return
    held_dir=0
    actions.clear()
    waiting=false
    message=""
    tone.play()
    if lan:
        lan.close_browser()
        lan=null
        return
    lan=Lan.new()
    var folder=OS.get_environment("MOSS_LAN_DIR")
    if standalone:
        listening=lan.browse("user://lan")
    else:
        listening=lan.browse(folder if folder else library.root.path_join("lan"))
    room=lan.entries().front()

func align_rooms():
    var items=lan.entries()
    if not items.has(room): room=items.front()

func move_cursor(direction):
    if finding:
        change_octet(digit,-direction)
        return
    if setup:
        option=clampi(option+direction,0,3)
        tone.play()
        return
    if lan:
        waiting=false
        message=""
        var items=lan.entries()
        var i=items.find(room)
        room=items[clampi(i+direction,0,items.size()-1)]
        align_rooms()
        tone.play()
        return
    if downloading or busy or not selected: return
    var index=library.tags.find(selected)
    var next=clampi(index+direction,0,library.tags.size()-1)
    if next!=index:
        message=""
        selected=library.tags[next]
        tone.play()
        align_selection()

func change_octet(index,delta):
    digit=index
    digits[index]=str(posmod(int(digits[index])+delta,256))
    lan.looking=""
    search_until=0
    message=""

func adjust(index,direction=1):
    option=index
    if index==0: choices[0]=2+posmod(choices[0]-2+direction,3)
    elif index==1: choices[1]=posmod(choices[1]+direction,LEVELS.size())
    elif index==2: choices[2]=posmod(choices[2]+direction,addresses.size())
    tone.play()

func remote_selected():
    return lan.provider and addresses and addresses[choices[2]]==lan.saved

func cancel_start(reason=""):
    if starting_host: starting_host.close()
    starting_host=null
    busy=""
    message=reason

func poll_start():
    if not starting_host.update():
        cancel_start("Host unavailable. Check power or lobby.")
    elif starting_host.invite:
        var host=starting_host
        starting_host=null
        connect_target({host=host,title=lan.title,url="wss://"+lan.saved,
            ca=lan.folder.path_join("host.crt"),invite=host.invite})

func open_host():
    if busy: return
    if remote_selected():
        busy="Starting "+lan.title+"..."
        starting_host=preload("res://native/paired_host.gd").new()
        if not starting_host.start(lan,choices[0],LEVELS[choices[1]]):
            cancel_start("Could not start "+lan.title+".")
        return
    busy="Starting lobby..."
    await RenderingServer.frame_post_draw
    var packs=[]
    for kind in preload("res://game/run.gd").KINDS:
        packs.append(JSON.parse_string(FileAccess.get_file_as_string("res://game/"+kind+"/pack.json")))
    var host=preload("res://native/lan_host.gd").open(packs,addresses[choices[2]],choices[0],LEVELS[choices[1]])
    if not host:
        busy=""
        message="Cannot host. Check network and port 8443."
        return
    var target=host.target.duplicate()
    target.host=host
    connect_target(target)

func connect_target(target):
    busy="Joining"
    get_tree().set_meta("lan_target",target)
    Engine.max_fps=0
    get_tree().change_scene_to_file("res://net/join.tscn")

func choose():
    if lan:
        if busy: return
        if setup:
            if option==3: open_host()
            else: adjust(option)
            return
        if finding:
            if lan.find_host(".".join(digits)):
                message="Looking for lobby..."
                search_until=Time.get_ticks_msec()+5500
            else: message="Choose a private LAN address."
            return
        if room==Lan.FIND:
            var ips=Array(IP.get_local_addresses()).filter(Lan.private_ip)
            digits=Array((ips.front() if ips else "192.168.1.1").split("."))
            finding=true
            digit=3
            message=""
            return
        if room==Lan.HERE:
            addresses=Array(IP.get_local_addresses()).filter(Lan.private_ip)
            # Put home Wi-Fi ahead of container bridges by default.
            addresses.sort_custom(func(a,b): return a.begins_with("192.168.") and not b.begins_with("192.168."))
            if lan.provider:
                addresses.push_front(lan.saved)
                choices[1]=0
            if not addresses:
                message="Connect to home Wi-Fi or Ethernet first."
                return
            choices[2]=0
            option=3
            setup=true
            waiting=false
            message=""
            return
        if room==lan.saved:
            var shown=lan.access
            lan.refresh_access()
            if lan.access=="host":
                if shown!="host": return
                busy="Starting "+lan.title
                queue_redraw()
                await RenderingServer.frame_post_draw
                get_tree().quit(12)
                return
            if lan.access not in ["join","rejoin"]:
                waiting=not waiting
                message=""
                tone.play()
                return
        var target=lan.target(room)
        if not target or (room==lan.saved and not target.has("invite")): return
        if target.has("certificate") and target.invite=="request" and not lan.rooms[room].free:
            message="This expedition is full."
            return
        connect_target(target)
        return
    if not selected or busy or downloading: return
    message=""
    if not library.installed.has(selected):
        download()
        return
    busy="Starting "+selected
    await RenderingServer.frame_post_draw
    if not library.verify(selected):
        busy=""
        library.installed.erase(selected)
        message="Damaged copy. Download again." if library.available.has(selected) else "Damaged copy. Check for updates."
        return
    if not library.choose(selected):
        busy=""
        message="Cannot save selection or backup."
        return
    print("Mosslight play | ",selected)
    get_tree().quit(10)

func download():
    if not library.available.has(selected):
        message="Refresh to download this copy."
        return
    if not library.ready_folder():
        message="Cannot write to game folder."
        return
    downloading=selected
    transfer.download_file=library.partial()
    transfer.body_size_limit=library.available[selected].size
    if transfer.request(Releases.download_url(selected),["User-Agent: Mosslight-Linux"])!=OK:
        cancel("Could not reach GitHub.")

func cancel(reason=""):
    transfer.cancel_request()
    library.discard_partial()
    downloading=""
    message=reason

func downloaded(result,code,_headers,_body):
    if not downloading: return
    if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
        print("Download failed | ",result," / ",code)
        cancel("Download failed. Try again.")
        return
    busy="Verifying "+downloading
    await RenderingServer.frame_post_draw
    var problem=library.unpack(downloading)
    library.discard_partial()
    busy=""
    downloading=""
    if problem:
        print("Install failed | ",problem)
        message=problem
        return
    print("Mosslight installed | ",selected)
    align_selection()
    choose()

func back():
    if busy: return
    if finding:
        finding=false
        lan.looking=""
        message=""
        search_until=0
    elif setup:
        setup=false
        message=""
    elif waiting: waiting=false
    elif standalone: get_tree().quit()
    elif lan: toggle_lan()
    elif downloading: cancel()
    else: get_tree().quit()

func _exit_tree():
    if lan: lan.close_browser()
    if starting_host: starting_host.close()
    listing.cancel_request()
    if downloading: cancel()

func _input(event):
    if starting_host:
        if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode==KEY_X) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and Rect2(195,307,105,30).has_point(event.position)):
            cancel_start()
        return
    if busy: return
    var key=0
    if event is InputEventJoypadButton or event is InputEventJoypadMotion:
        key=pad.handle(event,"title")
        if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X:
            key=KEY_R
        if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
            key=KEY_N
        var direction=int(pad.held.get(JOY_BUTTON_DPAD_DOWN,false))-int(pad.held.get(JOY_BUTTON_DPAD_UP,false))
        if not direction and pad.nav: direction=pad.nav
        if direction!=held_dir:
            held_dir=direction
            repeat_time=.42
        if key: Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
    elif event is InputEventKey and event.pressed:
        held_dir=0
        pad.showing=false
        if event.echo and event.keycode not in [KEY_DOWN,KEY_UP,KEY_S,KEY_W]: return
        key=event.keycode
    elif event is InputEventMouseMotion and event.relative.length_squared()>4:
        Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
    elif event is InputEventMouseButton and event.pressed:
        if event.button_index==MOUSE_BUTTON_LEFT:
            for action in actions:
                if action[0].has_point(event.position):
                    action[1].call()
                    return
            if downloading: return
            if lan: return
            for i in range(offset,mini(offset+VISIBLE_ROWS,library.tags.size())):
                if row_rect(i).has_point(event.position):
                    selected=library.tags[i]
                    choose()
                    return
        if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: key=KEY_DOWN
        if event.button_index==MOUSE_BUTTON_WHEEL_UP: key=KEY_UP
        if event.button_index==MOUSE_BUTTON_RIGHT: key=KEY_ESCAPE
    match key:
        KEY_LEFT,KEY_Q,KEY_A:
            if finding: digit=posmod(digit-1,4)
            elif setup and option<3: adjust(option,-1)
        KEY_RIGHT,KEY_E,KEY_D:
            if finding: digit=posmod(digit+1,4)
            elif setup and option<3: adjust(option)
        KEY_DOWN,KEY_S: move_cursor(1)
        KEY_UP,KEY_W: move_cursor(-1)
        KEY_ENTER,KEY_SPACE,KEY_KP_ENTER: choose()
        KEY_ESCAPE,KEY_X: back()
        KEY_N:
            if standalone: play_solo()
            else: toggle_lan()
        KEY_R:
            if not lan: refresh()

func play_solo():
    if busy or setup or finding: return
    Engine.max_fps=0
    get_tree().change_scene_to_file("res://game/mosslight.tscn")

func _process(delta):
    age+=delta
    if starting_host:
        poll_start()
        queue_redraw()
        return
    if lan:
        var empty=lan.rooms.is_empty()
        var old=lan.access
        lan.poll(Time.get_ticks_msec())
        if finding and search_until:
            var address=lan.looking+":8443"
            if address in lan.rooms and lan.rooms[address].cert:
                room=address
                finding=false
                search_until=0
                message="Found the lobby."
            elif Time.get_ticks_msec()>=search_until:
                message="No reply. Check IP and firewall."
                search_until=0
                lan.looking=""
        if not finding and old!=lan.access: message=""
        if waiting and room==lan.saved and lan.access in ["join","rejoin"]:
            waiting=false
            choose()
            return
        if not setup and not finding and not lan.show_saved() and empty and lan.rooms and room==Lan.HERE:
            room=lan.entries().front()
            message=""
        align_rooms()
    if held_dir:
        repeat_time-=delta
        if repeat_time<=0:
            move_cursor(held_dir)
            repeat_time=.12
    queue_redraw()

func backdrop():
    draw_texture_rect(BACKDROP,Rect2(0,0,640,360),false)
    for i in range(80):
        box(i*6,0,6,360,Color(.013,.028,.09,.82*(1.0-smoothstep(0,470,i*6))))
    for i in range(32):
        var p=Vector2(fposmod(i*273+sin(i+age*.6)*7,640),fposmod(i*73-age*(2+i%6),360)).round()
        var light=.55+.4*sin(age*1.7+i*3)
        box(p.x,p.y,1+i%2,1+i%2,Color(1,.83,.48,light))
        glow(p,5+i%6,Color(1,.63,.22,light*.24))
    draw_texture_rect(LOGO,Rect2(32,24,294,84),false)

func row_rect(i):
    return Rect2(42,140+(i-offset)*44,274,39)

func row(i):
    var rect=row_rect(i)
    var y=rect.position.y
    var tag=library.tags[i]
    var active=tag==selected
    var local=library.installed.has(tag)
    var latest=i==0 and library.available.has(tag)
    var col=AQUA if active else DIM
    var left=rect.position.x
    box(left+2,y,270,39,"2c8478" if active else "1f374f")
    box(left,y+2,274,35,"2c8478" if active else "1f374f")
    box(left+2,y+2,270,35,"103740" if active else "0b162a")
    if active:
        box(left+2,y,270,1,"67ebc4")
        box(left+2,y+38,270,1,"46b599")
        var tip=left+10+roundi(sin(age*4))
        for j in range(5): box(tip+j,y+15+j,1,9-2*j,GOLD)
        glow(Vector2(tip+2,y+19),12,"ffc56b52")
    label_at(left+24,y+12,tag,IVORY if active else "c1d8dc",2)
    var state="Installed" if local else "Download"
    if not local and library.available.has(tag):
        state="%d MB"%ceili(library.available[tag].size/1000000.0)
    if tag==library.last and local: state="Last played"
    elif latest and local: state="Latest"
    if latest and not local: state="New  "+state
    var stamp=GOLD if latest and not local else col
    label_at(left+242-state.length()*6,y+16,state,stamp)
    var tx=left+254
    if local:
        for j in range(4): box(tx-6+j,y+18+j,2,2,stamp)
        for j in range(7): box(tx-3+j,y+21-j,2,2,stamp)
    else:
        box(tx-2,y+12,2,8,stamp)
        for j in range(4): box(tx-5+j,y+17+j,8-2*j,1,stamp)
        box(tx-6,y+23,10,1,stamp)

func hint(x,key,caption,action):
    var text="{"+key+"} "+caption
    var w=label_width(label_parts(text))
    label_at(x,318,text,IVORY)
    actions.append([Rect2(x-6,307,w+12,30),action])

func _draw():
    backdrop()
    actions=[]
    if lan:
        draw_lan()
        return
    if not library: return
    label_at(44,117,"Versions",IVORY,2)
    var state=status
    if state=="Online" and library.tags and not library.installed.has(library.tags.front()):
        state="New release"
    var col=AQUA if state=="Online" else GOLD if state in ["Checking","New release"] else DIM
    var sx=313-6*state.length()
    label_at(sx,121,state,col)
    box(sx-12,122,5,5,col)
    glow(Vector2(sx-10,124),10,Color(col)*Color(1,1,1,.35+.18*sin(age*4)))
    for i in range(offset,mini(offset+VISIBLE_ROWS,library.tags.size())): row(i)
    if not library.tags: label_at(44,156,"No local builds found",DIM)
    if offset>0: label_at(326,147,"+",AQUA)
    if offset+VISIBLE_ROWS<library.tags.size(): label_at(326,251,"+",AQUA)
    if busy:
        label_at(44,280,busy,AQUA)
    elif downloading:
        var total=library.available[downloading].size
        var received=clampi(transfer.get_downloaded_bytes(),0,total)
        var progress=float(received)/total
        box(44,277,270,5,"0b162a")
        box(44,277,roundi(progress*270),5,AQUA)
        label_at(44,289,"Downloading   %d / %d MB"%[floori(received/1000000.0),ceili(total/1000000.0)],IVORY)
        hint(44,"back","Cancel",back)
    else:
        foliage.frame(self,362,99,226,60)
        var key="door" if pad.layout()!="keyboard" else "N"
        label_at(384,116,"{"+key+"} LAN co-op",AQUA,2)
        label_at(384,140,"Find a local expedition",IVORY)
        actions.append([Rect2(362,99,226,60),toggle_lan])
        if message: label_at(44,280,message,GOLD)
        elif library.available.has(selected):
            label_at(44,280,library.available[selected].headline,DIM)
        box(44,300,270,1,"3b6772")
        if selected: hint(44,"confirm","Play" if library.installed.has(selected) else "Get + play",choose)
        if not offline: hint(171,"attack" if pad.layout()!="keyboard" else "R","Refresh",refresh)
        hint(261,"back","Exit",back)

func pick_room(address):
    if not lan or not lan.entries().has(address): return
    if address!=room: waiting=false
    room=address
    choose()

func lan_card():
    if standalone and room==Lan.FIND:
        return [Lan.FIND,"Use this if a game is missing.","Enter the address shown by its host.","Find"]
    if standalone and room==Lan.HERE and not lan.rooms:
        return ["Looking for games" if listening else "Discovery unavailable",
            "Open a lobby on the same network." if listening else "Try Find by IP below.",
            "Or choose Host game to start one.","Host"]
    if lan.provider and room==Lan.HERE:
        return ["Host game","Choose this device or "+lan.title+".","2 to 4 players on your home network.","Host"]
    if not lan.show_saved() and room==Lan.HERE:
        return ["Host game","2 to 4 players on your home network.","Explore five floors together.","Host"]
    if not lan.show_saved() and room in lan.rooms and lan.rooms[room].cert:
        var target=lan.target(room)
        if target.invite!="request": return [target.title,"Your seat is saved.","Rejoin this expedition.","Rejoin"]
        if not lan.rooms[room].free: return [target.title,"Game in progress.","No open seats.",""]
        return [target.title,"Join this expedition.","The host will confirm your request.","Join"]
    if not lan.show_saved():
        return ["Find a party","Searching for nearby hosts..." if listening else "Discovery unavailable","Choose a server or use Advanced.",""]
    var live=lan.rooms.get(lan.saved)
    match lan.access:
        "host":
            return ["Host on "+lan.title,"Start a private expedition.","Your party can join from LAN co-op.","Host"]
        "join":
            var detail="Your private invite is ready."
            if live and live.free: detail="%d of %d seats open"%[live.free,live.total]
            return ["Join "+lan.title,detail,"No code needed.","Join"]
        "rejoin":
            return ["Rejoin "+lan.title,"Your seat is saved.","Return to the current expedition.","Rejoin"]
        "active":
            if live and live.free==0:
                return [lan.title+" in use","This party is already underway.","Use Advanced for manual recovery.",""]
            return [lan.title,"Waiting for an invitation...","This screen updates automatically.",""]
    var guide="Start the server on the host device."
    if lan.manager: guide="On "+lan.manager+", choose Host on "+lan.title+"."
    return [lan.title,"Waiting for host...",guide,""]

func draw_setup():
    foliage.frame(self,40,103,314,191,true)
    label_at(62,119,"Host game",IVORY,2)
    label_at(62,143,"Dedicated server" if remote_selected() else "Private LAN / Host stays in game",GOLD)
    var labels=["Players","Difficulty","Location" if lan.provider else "Network","Open lobby"]
    var location=addresses[choices[2]]
    if remote_selected(): location=lan.title
    elif lan.provider: location="This device" if choices[2]==1 else "Local "+location
    var values=[str(choices[0]),LEVELS[choices[1]],location,""]
    for i in 4:
        var y=160+25*i
        if option==i:
            box(55,y-3,282,21,"16443e")
            label_at(61,y+3,">",GOLD)
        label_at(74,y+3,labels[i],AQUA if option==i else IVORY)
        if i<3:
            var value=values[i]+"  >"
            label_at(325-value.length()*6,y+3,value,GOLD if option==i else DIM)
            actions.append([Rect2(55,y-3,282,21),adjust.bind(i)])
        else: actions.append([Rect2(55,y-3,282,21),open_host])
    var guide="Start on "+lan.title+" and join automatically." if remote_selected() else "Choose a trusted home network."
    label_at(62,266,busy if busy else message if message else guide,GOLD if message else DIM)
    if starting_host: hint(203,"back","Cancel",cancel_start)
    if not busy:
        hint(44,"confirm","Host" if option==3 else "Change",choose)
        hint(203,"back","Back",back)

func draw_lan():
    if finding:
        foliage.frame(self,40,104,314,178,true)
        label_at(62,123,"Find by IP",IVORY,2)
        label_at(62,150,"Use the address on the host screen.",DIM)
        for i in 4:
            var x=61+68*i
            box(x,172,58,36,"16443e" if i==digit else "091924")
            label_at(x+29,183,digits[i],GOLD if i==digit else IVORY,2,true)
            actions.append([Rect2(x,172,58,36),change_octet.bind(i,1)])
        label_at(62,225,"Left / Right select    Up / Down edit",DIM)
        label_at(62,250,message,GOLD)
        hint(44,"confirm","Find",choose)
        hint(203,"back","Back",back)
        return
    if setup:
        draw_setup()
        return
    label_at(44,112,"LAN co-op / Beta",IVORY,2)
    var items=lan.entries()
    var card=lan_card()
    var active=room==lan.saved
    var ready=lan.access in ["join","rejoin"] or (not lan.show_saved() and room in lan.rooms and lan.rooms[room].free>0)
    foliage.frame(self,38,144,304,78,active)
    var x=61
    if active:
        label_at(49,162,">",GOLD)
        actions.append([Rect2(38,144,304,78),choose])
    elif lan.show_saved(): actions.append([Rect2(38,144,304,78),pick_room.bind(lan.saved)])
    label_at(x,159,card[0],AQUA if ready else IVORY,2 if card[0].length()<=20 else 1)
    foliage.signal_bars(self,304,160,ready or lan.rooms.has(lan.saved),age)
    label_at(x,184,busy if busy else message if message else card[1],AQUA if ready else GOLD)
    label_at(x,199,"Joining automatically when ready." if waiting else card[2],"c2ddd4")
    var skip=int(lan.show_saved())
    var start=clampi(items.find(room)-1,skip,maxi(skip,items.size()-2))
    for i in range(start,mini(start+2,items.size())):
        var id=items[i]
        var y=231+32*(i-start)
        var selected_here=room==id
        var live=lan.rooms.get(id)
        box(42,y+1,296,28,"5ca98b" if selected_here else "264444")
        box(44,y+2,292,26,"123d39" if selected_here else "0a1926")
        if selected_here: label_at(50,y+11,">",GOLD)
        var name=id
        if live and live.cert: name=live.label if live.label else "LAN "+live.cert.sha256_text().left(8).to_upper()
        label_at(x,y+11,name,IVORY if selected_here else DIM)
        var detail="New party" if id==Lan.HERE else "Locate host" if id==Lan.FIND else "Manual entry"
        if live: detail="%d / %d open"%[live.free,live.total] if live.free else "In use"
        label_at(323-6*detail.length(),y+11,detail,AQUA if live else DIM)
        actions.append([Rect2(42,y,296,30),pick_room.bind(id)])
    if start>skip: label_at(346,239,"+",AQUA)
    if start+2<items.size(): label_at(346,273,"+",AQUA)
    var action=card[3] if active else "Open" if room==Lan.MANUAL else "Connect"
    if room==Lan.HERE: action="Set up"
    elif room==Lan.FIND: action="Find"
    elif room in lan.rooms and lan.rooms[room].cert and room!=lan.saved:
        action="Rejoin" if lan.target(room).invite!="request" else "Join" if lan.rooms[room].free else ""
    if active and not action: action="Join when ready"
    if not busy:
        if not waiting and action: hint(44,"confirm",action,choose)
        if standalone:
            hint(170,"door" if pad.layout()!="keyboard" else "N","Solo",play_solo)
            hint(274,"back","Exit",back)
        else:
            hint(44 if waiting else 224,"back","Cancel auto-join" if waiting else "Versions",back)
