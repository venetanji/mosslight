extends RefCounted

# Discovery never carries credentials. The quick lobby offers its ephemeral
# public certificate for a new session only. Paired servers keep their pin.
const BUILD=preload("res://net/symbiosis_wire.gd").BUILD
const PORT=38443
const TTL=4200
const MANUAL="Advanced"
const HERE="Host game"
const FIND="Find by IP"
const QUERY_SIZE=1200
var query=PacketPeerUDP.new()
var looking=""
var next_query=0
# Optional link-local alias for dedicated servers. Resolve asynchronously,
# then request a normal lobby announcement. DNS alone never creates a room.
const ALIAS="mosslight-host.local"
var resolver=-1
var next_resolve=0
var local_ip=""
var last_reply=0
const NAME="mosslight.local"
var public_cert=""
# A named dedicated lobby uses its own IP certificate. Quick lobbies use NAME.
var dedicated_name=""
var udp=PacketPeerUDP.new()
var next_send=0
var game_port=0
var rooms={}
var saved=""
var title=""
var manager=""
var can_host=false
var provider=""
var access="wait"
var next_read=0
var folder=""

static func private_ip(ip):
    if not ip.is_valid_ip_address() or ":" in ip: return false
    var parts=ip.split(".")
    return parts[0]=="10" or ip.begins_with("192.168.") or (
        parts[0]=="172" and int(parts[1]) in range(16,32))

static func valid_address(address):
    var fields=address.split(":")
    if fields.size()!=2 or not private_ip(fields[0]): return false
    var port=int(fields[1])
    return port>0 and port<=65535 and str(port)==fields[1]

func advertise(ip,port):
    if not private_ip(ip) or udp.bind(port if public_cert else 0,ip)!=OK: return
    local_ip=ip
    udp.set_broadcast_enabled(true)
    if udp.set_dest_address("255.255.255.255",PORT)==OK: game_port=port

func announce(host,now):
    if not game_port: return
    var destination=""
    var port=0
    if public_cert and now-last_reply>=100:
        for i in mini(8,udp.get_available_packet_count()):
            var bytes=udp.get_packet()
            if bytes.size()!=QUERY_SIZE or bytes!=lookup_packet(): continue
            if not private_ip(udp.get_packet_ip()) or udp.get_packet_port()<1024: continue
            destination=udp.get_packet_ip()
            port=udp.get_packet_port()
            last_reply=now
            break
    if not destination and now<next_send: return
    var free=host.boundary.owners.count("") if not host.boundary.launched and now<host.expires else 0
    var data="%s %d %d %d"%[BUILD,game_port,free,host.ids.size()]
    if public_cert and dedicated_name: data+=" @"+dedicated_name
    if public_cert: data+="\n"+public_cert
    var payload=data.to_ascii_buffer()
    if destination and payload.size()<=QUERY_SIZE and udp.set_dest_address(destination,port)==OK:
        udp.put_packet(payload)
    if now<next_send: return
    next_send=now+1000
    if udp.set_dest_address("255.255.255.255",PORT)==OK: udp.put_packet(payload)
    # A second client on the same computer might not receive broadcasts.
    if public_cert and udp.set_dest_address(local_ip,PORT)==OK: udp.put_packet(payload)

static func lookup_packet():
    # Never send a larger unicast reply than the query we received.
    return (BUILD+"?").rpad(QUERY_SIZE," ").to_ascii_buffer()

func find_host(ip):
    if not private_ip(ip): return false
    if not query.is_bound() and query.bind(0,"0.0.0.0")!=OK: return false
    if query.set_dest_address(ip,8443)!=OK: return false
    looking=ip
    next_query=0
    return true

func browse(directory):
    folder=directory
    var path=folder.path_join("server")
    if FileAccess.file_exists(path):
        var fields=FileAccess.get_file_as_string(path).strip_edges().split(" ")
        if fields.size() in [2,3] and valid_address(fields[0]) and fields[1].is_valid_identifier():
            saved=fields[0]
            title=fields[1].left(14)
            if fields.size()==3 and fields[2].is_valid_identifier(): manager=fields[2].left(12)
    if saved and OS.get_name()=="Linux":
        var program=OS.get_environment("MOSS_LAN_PROVIDER")
        if program.is_absolute_path() and FileAccess.file_exists(program): provider=program
    can_host=not provider and OS.get_environment("MOSS_LAN_HOST")=="1"
    refresh_access()
    # Ask once every two seconds as well as listening for announcements.
    # Some networks only admit a direct response to a client's own query.
    if query.bind(0,"0.0.0.0")==OK:
        query.set_broadcast_enabled(true)
    return udp.bind(PORT,"0.0.0.0")==OK

func receive(ip,bytes,now):
    if bytes.size()>1400 or not private_ip(ip): return
    var parts=bytes.get_string_from_ascii().split("\n",true,1)
    if parts[0].length()>64: return
    var fields=parts[0].split(" ")
    var label=""
    if fields.size()==5 and parts.size()==2 and fields[4].begins_with("@"):
        label=fields[4].substr(1)
        if not label.is_valid_ascii_identifier() or label.length()>14: return
        fields.resize(4)
    if fields.size()!=4 or fields[0]!=BUILD or fields[3] not in ["2","3","4"]: return
    var address=ip+":"+fields[1]
    if not valid_address(address) or (rooms.size()>=16 and not rooms.has(address)): return
    var free=int(fields[2])
    if str(free)!=fields[2] or free<0 or free>int(fields[3]): return
    var pem=""
    if parts.size()==2:
        pem=parts[1]
        if not pem.begins_with("-----BEGIN CERTIFICATE-----\n") or not pem.ends_with("-----END CERTIFICATE-----\n") or pem.count("-----")!=4: return
    rooms[address]={free=free,total=int(fields[3]),seen=now,cert=pem,label=label}

func close_browser():
    if resolver>=0:
        IP.erase_resolve_item(resolver)
        resolver=-1
    query.close()
    udp.close()

func poll_alias(now):
    if resolver<0:
        if now<next_resolve: return
        next_resolve=now+3000
        IP.clear_cache(ALIAS)
        resolver=IP.resolve_hostname_queue_item(ALIAS,IP.TYPE_IPV4)
        return
    var status=IP.get_resolve_item_status(resolver)
    if status==IP.RESOLVER_STATUS_WAITING: return
    if status==IP.RESOLVER_STATUS_DONE:
        var address=IP.get_resolve_item_address(resolver)
        if private_ip(address) and query.set_dest_address(address,8443)==OK:
            query.put_packet(lookup_packet())
    IP.erase_resolve_item(resolver)
    resolver=-1

func poll(now):
    if query.is_bound():
        if not looking and rooms.is_empty(): poll_alias(now)
        if now>=next_query:
            if query.set_dest_address(looking if looking else "255.255.255.255",8443)==OK:
                query.put_packet(lookup_packet())
            next_query=now+(1000 if looking else 2000)
        for i in mini(8,query.get_available_packet_count()):
            var bytes=query.get_packet()
            if (not looking or query.get_packet_ip()==looking) and query.get_packet_port()==8443:
                receive(query.get_packet_ip(),bytes,now)
    if udp.is_bound():
        for i in mini(32,udp.get_available_packet_count()):
            var bytes=udp.get_packet()
            receive(udp.get_packet_ip(),bytes,now)
    for key in rooms.keys():
        if now-rooms[key].seen>TTL: rooms.erase(key)
    if now>=next_read:
        next_read=now+350
        refresh_access()

func show_saved():
    return saved and (not provider or access in ["join","rejoin"])

func entries():
    var items=rooms.keys()
    items.erase(saved)
    if show_saved(): items.push_front(saved)
    items.append(HERE)
    items.append(FIND)
    items.append(MANUAL)
    return items

func fields_for(name):
    var path=folder.path_join(name)
    if not FileAccess.file_exists(path): return []
    var fields=FileAccess.get_file_as_string(path).strip_edges().split(" ")
    if fields.size()!=2 or fields[0]!=saved: return []
    return fields

func invitation():
    var fields=fields_for("invite")
    if not fields or fields[1].length()!=10 or not fields[1].is_valid_hex_number(false): return ""
    if absf(Time.get_unix_time_from_system()-FileAccess.get_modified_time(folder.path_join("invite")))>=295: return ""
    return fields[1]

# Only the paired wrapper supplies a local session ID. UDP announcements
# cannot select the certificate, the seat file or the destination.
func session_id():
    var fields=fields_for("session")
    if fields and fields[1].length()==32 and fields[1].is_valid_hex_number(false): return fields[1]
    return ""

func refresh_access():
    if not saved: return
    var t=target(saved)
    if t.has("invite"):
        access="rejoin" if t.invite.length()==48 else "join"
    elif rooms.has(saved) or session_id():
        access="active"
    else:
        access="host" if can_host else "wait"

static func local_target(address,pem):
    var digest=pem.sha256_text()
    var result={url="wss://"+address,certificate=pem,title="LAN "+digest.left(8).to_upper(),
        session=digest.left(32),folder=OS.get_user_data_dir(),invite="request"}
    var path=result.folder.path_join("seat")
    if FileAccess.file_exists(path):
        var fields=FileAccess.get_file_as_string(path).strip_edges().split(" ")
        if fields.size()==2 and fields[0]==address and fields[1].length()==80 and fields[1].begins_with(result.session) and fields[1].is_valid_hex_number(false):
            result.invite=fields[1].right(48)
    return result

func target(address):
    if address==MANUAL:
        if saved: return {url="wss://"+saved,ca=folder.path_join("host.crt")}
        return {url=""}
    if not valid_address(address): return {}
    var result={url="wss://"+address}
    if address!=saved:
        if rooms.has(address) and rooms[address].cert:
            var t=local_target(address,rooms[address].cert)
            if rooms[address].label:
                t.title=rooms[address].label
                t.use_ip=true
            # Quick lobbies release guests who leave before the run starts.
            if rooms[address].free: t.invite="request"
            return t
        return result
    result.ca=folder.path_join("host.crt")
    result.title=title
    var session=session_id()
    if session:
        result.session=session
        result.folder=folder
        var seat=fields_for("seat")
        if seat and seat[1].length()==80 and seat[1].begins_with(session) and seat[1].is_valid_hex_number(false):
            result.invite=seat[1].right(48)
            return result
    var code=invitation()
    if code: result.invite=code
    return result

static func save_seat(t,proof):
    if not t.has("session") or proof.length()!=48 or not proof.is_valid_hex_number(false): return false
    var path=t.folder.path_join("seat")
    var tmp=path+".tmp"
    var f=FileAccess.open(tmp,FileAccess.WRITE)
    if not f: return false
    # Windows stores seats under the current user's AppData ACL.
    if OS.get_name()!="Windows" and FileAccess.set_unix_permissions(tmp,0b110_000_000)!=OK:
        f.close()
        DirAccess.remove_absolute(tmp)
        return false
    f.store_line(t.url.trim_prefix("wss://")+" "+t.session+proof)
    f.flush()
    var ok=f.get_error()==OK
    f.close()
    if ok and DirAccess.rename_absolute(tmp,path)==OK: return true
    DirAccess.remove_absolute(tmp)
    return false
