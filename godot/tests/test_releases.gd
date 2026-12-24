extends SceneTree

const Releases=preload("res://native/releases.gd")

func _initialize(): call_deferred("run")

func release(tag,size,digest):
    return {"tag_name":tag,"draft":false,"prerelease":false,"assets":[
        {"name":Releases.ARCHIVE,"size":size,"digest":"sha256:"+digest,"state":"uploaded",
        "browser_download_url":Releases.download_url(tag)}]}

func controls(picker,button):
    var event=InputEventJoypadButton.new()
    event.device=picker.pad.device
    event.button_index=button
    event.pressed=true
    picker._input(event)
    event.pressed=false
    picker._input(event)

func run():
    var paths=OS.get_cmdline_user_args()
    var sandbox=paths[0]
    var archive=paths[1]
    var tag=paths[2]
    var fake="v0.0.1" if tag!="v0.0.1" else "v0.0.2"
    var bytes=FileAccess.open(archive,FileAccess.READ).get_length()
    var digest=FileAccess.get_sha256(archive)
    var good=release(tag,bytes,digest)
    var parsed=Releases.parse([good])
    assert(parsed.has(tag) and parsed[tag].sha==digest and parsed[tag].size==bytes)
    assert(Releases.summary("Travel light\n\nDetails")=="TRAVEL LIGHT")
    assert(Releases.summary("{bad} *tag*")=="BAD TAG")
    assert(Releases.summary("x".repeat(80)).length()==44)
    for bad in ["1.2.3","v1.2","v1.2.0-rc","../v1.2.0","v1.2.0/subdir","v+1.2.0","v1.-2.3","v1.02.3","v1.2.3\n","v9.9999999.9",null,{}]:
        assert(not Releases.valid_tag(bad))
    for field in ["draft","prerelease"]:
        var row=good.duplicate(true)
        row[field]=true
        assert(Releases.parse([row]).is_empty())
    for pair in [["size",-1],["size",Releases.MAX_DOWNLOAD+1],["state","new"],["digest",null],
            ["digest","sha256:"+("z".repeat(64))],["browser_download_url","https://example.com/other"],["name","other.zip"]]:
        var row=good.duplicate(true)
        row.assets[0][pair[0]]=pair[1]
        assert(Releases.parse([row]).is_empty())
    var versions=["v0.1.9","v1.0.0","v0.2.0","v0.1.10"]
    versions.sort_custom(Releases.newer)
    assert(versions==["v1.0.0","v0.2.0","v0.1.10","v0.1.9"])
    print("PASS typed release discovery and numeric version order")

    # A tiny older install plus the actual, just-exported release archive.
    var exe=sandbox.path_join(Releases.EXE)
    assert(Releases.put(exe,"pre-existing game".to_utf8_buffer()))
    var record=fake+" "+FileAccess.get_sha256(exe)+" "+"a".repeat(40)+"\n"
    assert(Releases.put(sandbox.path_join("release.txt"),record.to_utf8_buffer()))
    var lib=Releases.new(sandbox)
    assert(lib.verify(fake) and lib.choose(fake,sandbox))
    lib.available=parsed
    lib.sort_tags()
    assert(Releases.put(lib.partial(),"incomplete".to_utf8_buffer()))
    assert(lib.unpack(tag)=="Incomplete download")
    assert(DirAccess.copy_absolute(archive,lib.partial())==OK)
    lib.available[tag].sha="0".repeat(64)
    assert(lib.unpack(tag)=="Checksum mismatch")
    assert(lib.verify(fake) and lib.last==fake and not lib.installed.has(tag))
    lib.available[tag].sha=digest
    assert(lib.unpack(tag)=="")
    lib.discard_partial()
    assert(lib.verify(fake) and lib.verify(tag))
    var payload=lib.installed[tag].folder.path_join(Releases.EXE)
    assert(FileAccess.get_unix_permissions(payload)&0b001_000_000)
    assert(not FileAccess.file_exists(payload.get_base_dir().path_join("launch.sh")))
    var checkpoint=sandbox.path_join("mosslight-run")
    var journal=sandbox.path_join("mosslight-journal")
    assert(Releases.put(checkpoint,"first run".to_utf8_buffer()))
    assert(Releases.put(journal,"first journal".to_utf8_buffer()))
    for name in ["mosslight-camp","mosslight-settings"]:
        assert(Releases.put(sandbox.path_join(name),name.to_utf8_buffer()))
    assert(lib.choose(tag,sandbox) and not lib.choose("v999.0.0",sandbox))
    var backups=sandbox.path_join("backups")
    assert(FileAccess.get_file_as_string(backups.path_join(fake).path_join("mosslight-run"))=="first run")
    assert(FileAccess.get_file_as_string(backups.path_join(fake).path_join("mosslight-journal"))=="first journal")
    for name in ["mosslight-camp","mosslight-settings"]:
        assert(FileAccess.get_file_as_string(backups.path_join(fake).path_join(name))==name)
    var offline=Releases.new(sandbox)
    assert(offline.last==tag and offline.verify(fake) and offline.verify(tag))
    assert(Releases.put(checkpoint,"next run".to_utf8_buffer()))
    assert(offline.choose(fake,sandbox) and Releases.new(sandbox).last==fake)
    assert(FileAccess.get_file_as_string(backups.path_join(tag).path_join("mosslight-run"))=="next run")
    assert(FileAccess.get_file_as_string(checkpoint)=="next run")
    print("PASS per-version backups retain the shared checkpoint and journal")
    print("PASS verified Linux install, interrupted download, checksum, offline and rollback")

    var picker=load("res://native/launcher.tscn").instantiate()
    picker.library=offline
    picker.offline=true
    root.add_child(picker)
    picker.pad.select(99)
    assert(picker.selected==fake and picker.status=="Offline")
    var direction=JOY_BUTTON_DPAD_UP if offline.tags[0]==tag else JOY_BUTTON_DPAD_DOWN
    controls(picker,direction)
    assert(picker.selected==tag)
    controls(picker,JOY_BUTTON_DPAD_DOWN if direction==JOY_BUTTON_DPAD_UP else JOY_BUTTON_DPAD_UP)
    assert(picker.selected==fake)
    # Let the audio mixer release both cursor tones before closing the tree.
    # Quit during playback can leave leap.wav in use on fast headless runners.
    assert(picker.tone.playing)
    await picker.tone.finished
    assert(Releases.put(offline.partial(),"partial".to_utf8_buffer()))
    picker.downloading=tag
    controls(picker,JOY_BUTTON_B)
    assert(not picker.downloading and not FileAccess.file_exists(offline.partial()))
    assert(offline.verify(fake) and offline.verify(tag))
    picker.queue_free()
    await process_frame
    await process_frame
    print("PASS version picker controller selection and cancel")
    quit()
