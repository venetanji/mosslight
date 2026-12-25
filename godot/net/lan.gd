extends RefCounted

# The datagram is a hint, never a source of credentials, certificates or URLs.
const BUILD=preload("res://net/symbiosis_wire.gd").BUILD
const PORT=38443
const TTL=4200
const MANUAL="Advanced"
var udp=PacketPeerUDP.new()
var next_send=0
var game_port=0
var rooms={}
var saved=""
var title=""
var manager=""
var can_host=false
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
    if not private_ip(ip) or udp.bind(0,ip)!=OK: return
    udp.set_broadcast_enabled(true)
    if udp.set_dest_address("255.255.255.255",PORT)==OK: game_port=port

func announce(host,now):
    if not game_port or now<next_send: return
    next_send=now+1000
    var free=host.boundary.owners.count("") if not host.boundary.launched and now<host.expires else 0
    var data="%s %d %d %d"%[BUILD,game_port,free,host.ids.size()]
    udp.put_packet(data.to_ascii_buffer())

func browse(directory):
    folder=directory
    var path=folder.path_join("server")
    if FileAccess.file_exists(path):
        var fields=FileAccess.get_file_as_string(path).strip_edges().split(" ")
        if fields.size() in [2,3] and valid_address(fields[0]) and fields[1].is_valid_identifier():
            saved=fields[0]
            title=fields[1].left(14)
            if fields.size()==3 and fields[2].is_valid_identifier(): manager=fields[2].left(12)
    can_host=OS.get_environment("MOSS_LAN_HOST")=="1"
    refresh_access()
    return udp.bind(PORT,"0.0.0.0")==OK

func receive(ip,bytes,now):
    if bytes.size()>64 or not private_ip(ip): return
    var fields=bytes.get_string_from_ascii().split(" ")
    if fields.size()!=4 or fields[0]!=BUILD or fields[3] not in ["2","3","4"]: return
    var address=ip+":"+fields[1]
    if not valid_address(address) or (rooms.size()>=16 and not rooms.has(address)): return
    var free=int(fields[2])
    if str(free)!=fields[2] or free<0 or free>int(fields[3]): return
    rooms[address]={free=free,total=int(fields[3]),seen=now}

func poll(now):
    if udp.is_bound():
        for i in mini(32,udp.get_available_packet_count()):
            var bytes=udp.get_packet()
            receive(udp.get_packet_ip(),bytes,now)
    for key in rooms.keys():
        if now-rooms[key].seen>TTL: rooms.erase(key)
    if now>=next_read:
        next_read=now+350
        refresh_access()

func entries():
    var items=rooms.keys()
    items.erase(saved)
    if saved: items.push_front(saved)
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

func target(address):
    if address==MANUAL:
        if saved: return {url="wss://"+saved,ca=folder.path_join("host.crt")}
        return {url=""}
    if not valid_address(address): return {}
    var result={url="wss://"+address}
    if address!=saved: return result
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
    if FileAccess.set_unix_permissions(tmp,0b110_000_000)!=OK:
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
