extends RefCounted

# Only tagged Linux builds in the public repository are playable. An API
# response cannot supply a path, command line, alternate host or archive name.
const FEED="https://api.github.com/repos/venetanji/mosslight/releases"
const DOWNLOAD="https://github.com/venetanji/mosslight/releases/download/"
const ARCHIVE="Mosslight-linux-x86_64.zip"
const EXE="Mosslight.x86_64"
const FILES=[EXE,"release.txt","THIRD_PARTY_NOTICES.md","godot-copyright.txt"]
const MAX_DOWNLOAD=256*1024*1024
const PART="download.zip.part"
const STAGE=".installing"
const PAGE_SIZE=50

var root:String
var versions:String
var bundle=""
var installed={}
var available={}
var tags=[]
var last=""

func _init(directory:String):
    root=directory
    versions=root.path_join("versions")
    scan()

static func valid_tag(value):
    if not value is String or not value.begins_with("v"): return false
    var numbers=value.substr(1).split(".")
    if numbers.size()!=3: return false
    for part in numbers:
        if part.length()>6 or not part.is_valid_int() or part.to_int()<0 or str(part.to_int())!=part: return false
    return true

static func newer(a,b):
    var left=a.substr(1).split_floats(".")
    var right=b.substr(1).split_floats(".")
    for i in range(3):
        if left[i]!=right[i]: return left[i]>right[i]
    return false

static func hex_string(value,count):
    return value is String and value.length()==count and value.is_valid_hex_number() and value[0] not in ["+","-"]

static func receipt(folder):
    var file=folder.path_join("release.txt")
    if not FileAccess.file_exists(file) or not FileAccess.file_exists(folder.path_join(EXE)): return {}
    var fields=FileAccess.get_file_as_string(file).strip_edges().split(" ")
    if fields.size()!=3 or not valid_tag(fields[0]) or not hex_string(fields[1],64) or not hex_string(fields[2],40):
        return {}
    return {tag=fields[0],sha=fields[1],commit=fields[2],folder=folder}

func scan():
    installed.clear()
    var initial=receipt(root)
    bundle=initial.get("tag","")
    if bundle: installed[bundle]=initial
    if DirAccess.dir_exists_absolute(versions):
        for tag in DirAccess.get_directories_at(versions):
            if not valid_tag(tag): continue
            var info=receipt(versions.path_join(tag))
            if info.get("tag")==tag: installed[tag]=info
    last=""
    var selected=versions.path_join("selected")
    if FileAccess.file_exists(selected):
        var previous=FileAccess.get_file_as_string(selected).strip_edges()
        if installed.has(previous): last=previous
    sort_tags()

func sort_tags():
    var all=available.duplicate()
    all.merge(installed)
    tags=all.keys()
    tags.sort_custom(newer)

static func download_url(tag):
    return DOWNLOAD+tag+"/"+ARCHIVE

static func summary(body):
    # The first line of the tag annotation is a short player-facing headline.
    # Only render characters from the game's tiny font, never UI token markup.
    if not body is String: return ""
    var line=""
    for ch in body.left(130).get_slice("\n",0).to_upper():
        if ch in " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.!?+-/": line+=ch
    line=line.strip_edges()
    return line if line.length()<=44 else line.left(41).strip_edges()+"..."

static func parse(rows):
    var found={}
    for release in rows:
        if not release is Dictionary or release.get("draft",true) or release.get("prerelease",true): continue
        var tag=release.get("tag_name")
        if not valid_tag(tag) or not release.get("assets") is Array: continue
        for asset in release.assets:
            if not asset is Dictionary or asset.get("name")!=ARCHIVE or asset.get("state")!="uploaded": continue
            if asset.get("browser_download_url")!=download_url(tag): continue
            var digest=asset.get("digest")
            if not digest is String or not digest.begins_with("sha256:") or not hex_string(digest.substr(7),64): continue
            var size=asset.get("size")
            if typeof(size) not in [TYPE_INT,TYPE_FLOAT] or size<1 or size>MAX_DOWNLOAD or int(size)!=size: continue
            found[tag]={size=int(size),sha=digest.substr(7),headline=summary(release.get("body",""))}
            break
    return found

func ready_folder():
    return DirAccess.make_dir_recursive_absolute(versions)==OK

func partial():
    return versions.path_join(PART)

func discard_partial():
    if FileAccess.file_exists(partial()): DirAccess.remove_absolute(partial())

static func put(path,bytes):
    var file=FileAccess.open(path,FileAccess.WRITE)
    if not file: return false
    file.store_buffer(bytes)
    file.flush()
    var ok=file.get_error()==OK and file.get_length()==bytes.size()
    file.close()
    return ok

func pointer(name,tag):
    var path=versions.path_join(name)
    return put(path+".tmp",(tag+"\n").to_utf8_buffer()) and DirAccess.rename_absolute(path+".tmp",path)==OK

func verify(tag):
    if not installed.has(tag): return false
    var local=installed[tag]
    var path=local.folder.path_join(EXE)
    return FileAccess.file_exists(path) and FileAccess.get_sha256(path)==local.sha

func snapshot_saves(folder):
    # The live slot stays shared. Keep one last known run and journal per
    # version before a different build can write a different save format.
    if not valid_tag(last): return true
    var location=folder.path_join("backups").path_join(last)
    for name in ["mosslight-run","mosslight-journal","mosslight-camp","mosslight-settings"]:
        var path=folder.path_join(name)
        if not FileAccess.file_exists(path): continue
        if DirAccess.make_dir_recursive_absolute(location)!=OK: return false
        var copy=location.path_join(name)
        if DirAccess.copy_absolute(path,copy+".tmp")!=OK: return false
        if DirAccess.rename_absolute(copy+".tmp",copy)!=OK: return false
    return true

func choose(tag,save_folder=OS.get_user_data_dir()):
    if not installed.has(tag) or not ready_folder(): return false
    if tag!=last and not snapshot_saves(save_folder): return false
    if not pointer("selected",tag): return false
    last=tag
    return true

# Write only the fixed set of payload files. launch.sh stays in place across
# upgrades. The original install is always available as a recovery picker.
func unpack(tag):
    if not valid_tag(tag) or not available.has(tag): return "Unknown version"
    var expected=available[tag]
    var archive=partial()
    var input=FileAccess.open(archive,FileAccess.READ)
    if not input or input.get_length()!=expected.size: return "Incomplete download"
    input.close()
    if FileAccess.get_sha256(archive)!=expected.sha: return "Checksum mismatch"
    var zip=ZIPReader.new()
    if zip.open(archive)!=OK: return "Invalid download"
    var staging=versions.path_join(STAGE)
    if DirAccess.make_dir_recursive_absolute(staging)!=OK: return "Storage unavailable"
    var entries=zip.get_files()
    for name in FILES:
        var member="Mosslight/"+name
        if entries.count(member)!=1: return "Missing release file"
        var data=zip.read_file(member)
        if data.is_empty() or not put(staging.path_join(name),data): return "Check free space"
    zip.close()
    var info=receipt(staging)
    var binary=staging.path_join(EXE)
    if info.get("tag")!=tag or FileAccess.get_sha256(binary)!=info.sha: return "Invalid build"
    if FileAccess.set_unix_permissions(binary,0b111_101_101)!=OK: return "Cannot run from this disk"
    var destination=versions.path_join(tag)
    if DirAccess.dir_exists_absolute(destination):
        # A failed install must never evict a playable copy.
        if verify(tag): return ""
        var quarantine=versions.path_join(".damaged-"+tag+"-"+str(Time.get_ticks_usec()))
        if DirAccess.rename_absolute(destination,quarantine)!=OK: return "Cannot repair copy"
    if DirAccess.rename_absolute(staging,destination)!=OK: return "Cannot finish install"
    var previous=tags.filter(func(t): return installed.has(t))
    if previous.is_empty() or newer(tag,previous.front()):
        pointer("picker",tag)
    scan()
    return ""
