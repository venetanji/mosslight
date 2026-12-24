extends RefCounted

# The six combat keys remain independent of the number of drawn poses.
# Only load sheets that are actually drawn, including for journal previews.
const CACHE_SIZE=12

static func load_pack(folder:String) -> Dictionary:
    var pack=JSON.parse_string(FileAccess.get_file_as_string(folder+"/pack.json"))
    assert(pack.version==1)
    for m in pack.actions.values():
        m.file=folder+"/"+m.atlas
        m.poses=int(m.get("poses",m.frames))
        m.columns=int(m.get("columns",m.frames))
        assert(m.poses%m.columns==0 and ResourceLoader.exists(m.file))
    return pack

static func texture(m,cache):
    # Draw commands hold texture IDs until the frame renders. Evict only
    # older frames, even when a preview exceeds the usual cache capacity.
    var now=Engine.get_process_frames()
    if cache.has(m.file):
        cache[m.file].used=now
        return cache[m.file].tex
    var tex=load(m.file)
    assert(tex!=null and tex.get_width()==m.columns*m.cell[0])
    for c in m.clips.values():
        assert(c.row>=0 and (c.row+m.poses/m.columns)*m.cell[1]<=tex.get_height())
    if cache.size()>=CACHE_SIZE:
        for key in cache.keys():
            if cache[key].used<now-1: cache.erase(key)
            if cache.size()<CACHE_SIZE: break
    cache[m.file]={tex=tex,used=now}
    return tex

static func cell(m,clip,frame):
    var index=floori(frame*m.poses/6.0+.00001)
    index=posmod(index,m.poses) if m.loop else clampi(index,0,m.poses-1)
    return Vector2(index%m.columns,clip.row+floori(float(index)/m.columns))*Vector2(m.cell[0],m.cell[1])
