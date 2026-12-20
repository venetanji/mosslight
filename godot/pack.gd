extends RefCounted
static func load_pack(folder:String) -> Dictionary:
    var pack=JSON.parse_string(FileAccess.get_file_as_string(folder+"/pack.json"))
    assert(pack.version==1)
    for key in pack.actions:
        var m=pack.actions[key]
        var file=folder+"/"+m.atlas
        m.tex=load(file)
        assert(m.tex!=null and m.tex.get_width()==m.frames*m.cell[0])
        for c in m.clips.values():
            assert(c.row>=0 and (c.row+1)*m.cell[1]<=m.tex.get_height())
    return pack
