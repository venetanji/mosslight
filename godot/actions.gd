extends RefCounted

static func in_window(m,k,kind):
    var e=m.get("events",{})
    return e.has(kind+"_start") and k>=e[kind+"_start"] and k<e[kind+"_end"]
