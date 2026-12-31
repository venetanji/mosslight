extends Node2D

const IVORY="fff1c4"
const GOLD="ffc56b"
const AQUA="7fffd9"
const DIM="93b0ca"
const INK="080e21"
var art={}
var buttons=JSON.parse_string(FileAccess.get_file_as_string("res://game/buttons.json"))
var touch=preload("res://game/touch.gd").new()
var pad=preload("res://game/pad.gd").new()

func box(x,y,w,h,col):
    draw_rect(Rect2(roundf(x),roundf(y),roundf(w),roundf(h)),Color(col))

func glow(p,r,col):
    draw_texture_rect(art.light,Rect2(p.round()-Vector2(r,r),Vector2(r,r)*2),false,Color(col))

# Measure and draw from the same run of text and button sprites. Inline
# glyphs share the 7px font's center line, including on narrow HUD rows.
func label_parts(msg):
    if touch.browser:
        # Touch buttons already carry action names. Keep the caption.
        var spans=msg.split("{")
        var clean=spans[0]
        for i in range(1,spans.size()): clean+=spans[i].get_slice("}",1)
        return [clean.strip_edges()]
    if "{skill}" in msg: msg=msg.replace("{skill}",pad.dive_prompt())
    var spans=msg.split("{")
    var parts=[spans[0]]
    for i in range(1,spans.size()):
        var pair=spans[i].split("}",true,1)
        var metric=buttons[pad.glyph(pair[0])]
        parts.append(Rect2(metric[0],0,metric[1],14))
        parts.append(pair[1])
    return parts

func label_width(parts):
    var width=0
    for part in parts:
        width+=part.length()*6 if part is String else int(part.size.x)
    return width

func label_at(x,y,msg,col=IVORY,zoom=1,center=false):
    var parts=label_parts(msg) if "{" in msg else [msg]
    var left=roundi(x)-floori(label_width(parts)*zoom*.5 if center else 0)
    for part in parts:
        if part is String:
            plain(left,y,part,col,zoom)
            left+=part.length()*6*zoom
        else:
            draw_texture_rect_region(art.buttons,Rect2(left,roundi(y)-3*zoom,part.size.x*zoom,part.size.y*zoom),part)
            left+=int(part.size.x)*zoom

func plain(left,y,msg,col,zoom):
    bitmap(self,art.type,left,y,msg,col,zoom)

static func bitmap(layer,sheet,left,y,msg,col,zoom):
    for ch in msg.to_upper():
        if ch!=" ":
            var src=Rect2((ch.unicode_at(0)-32)*6,0,6,8)
            var p=Vector2(left,roundi(y))
            var sz=Vector2(6,8)*zoom
            layer.draw_texture_rect_region(sheet,Rect2(p+Vector2(0,zoom),sz),src,Color(INK))
            layer.draw_texture_rect_region(sheet,Rect2(p,sz),src,Color(col))
        left+=6*zoom

func panel(x,y,w,h):
    box(x+2,y,w-4,h,"070e20f5")
    box(x,y+2,w,h-4,"070e20f5")
    box(x+3,y+1,w-6,1,"526785")
    box(x+3,y+h-2,w-6,1,"384666")
    for u in [x+1,x+w-2]:
        box(u,y+3,1,h-6,"405471")
        for v in [y+1,y+h-3]: box(u-1,v,3,2,"d29554")
