extends RefCounted

# The local launcher chooses the provider. Neither discovery packets nor
# server profiles can supply executable paths, commands or arguments.
var process={}
var address=""
var requests={}
var invite=""
var buffer=""
var deadline=0

func start(lan,seats,level):
    if not lan.provider or not lan.saved or seats not in range(2,5) or level not in ["easy","normal","hard"]:
        return false
    address=lan.saved
    process=OS.execute_with_pipe(lan.provider,[str(seats),level,lan.BUILD],false)
    deadline=Time.get_ticks_msec()+40000
    return not process.is_empty()

func update():
    if not process or not OS.is_process_running(process.pid): return false
    if not invite and Time.get_ticks_msec()>deadline: return false
    # Nonblocking reads can split or combine lines. Keep the invite on
    # the local pipe and never forward provider diagnostics to the UI.
    process.stderr.get_buffer(4096)
    buffer+=process.stdio.get_buffer(1024).get_string_from_ascii()
    if buffer.length()>2048: return false
    while buffer.contains("\n"):
        var parts=buffer.split("\n",true,1)
        buffer=parts[1]
        var fields=parts[0].strip_edges().split(" ")
        if fields.size()!=2 or not fields[1].is_valid_hex_number(false): continue
        var code=fields[1]
        if fields[0]=="OPEN" and code.length()==10 and not invite:
            invite=code
        elif fields[0]=="GUEST" and code.length()==6 and invite:
            requests.clear()
            requests[code]=code
        elif fields[0]=="CLEAR":
            requests.erase(code)
    return true

func answer(id,accept):
    if not requests.has(id): return
    requests.erase(id)
    process.stdio.store_line(("YES " if accept else "NO ")+id)

func close():
    if not process: return
    if OS.is_process_running(process.pid): process.stdio.store_line("STOP")
    process.stdio.close()
    process.stderr.close()
    process={}
