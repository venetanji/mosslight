extends RefCounted

# A single screen-sized mask records the frontmost plant or crystal at each
# pixel. Reuse the actual source and destination rectangles, including sway.
var mask=SubViewport.new()
var layer=Node2D.new()
var bodies=ShaderMaterial.new()
var actors=[]
var stamps=[]
var previous=[]
var active=false

func attach(view):
    mask.size=Vector2i(view.VIEW)
    mask.disable_3d=true
    mask.transparent_bg=true
    mask.render_target_update_mode=SubViewport.UPDATE_DISABLED
    view.add_child(mask)
    mask.add_child(layer)
    layer.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
    var shader=load("res://game/cover.gdshader")
    layer.material=ShaderMaterial.new()
    layer.material.shader=shader
    layer.material.set_shader_parameter("writing_depth",true)
    bodies.shader=shader
    bodies.set_shader_parameter("scenery_depth",mask.get_texture())

func begin(view):
    actors.clear()
    if not view.game.top: return
    if view.game.mode!="lost":
        actors.append([(view.visual_pos-view.origin).round(),32])
    for f in view.game.active:
        if f.hp>0: actors.append([(view.display_position(f)-view.origin).round(),ceilf(32*maxf(f.scale,1.0))])

func stamp(texture,dest,src,base):
    if dest.end.y<0 or dest.position.y>=mask.size.y: return
    # Negative widths mirror a fragment inside the same on-screen bounds.
    var left=dest.position.x
    var right=left+absf(dest.size.x)
    for actor in actors:
        var p=actor[0]
        var r=actor[1]
        if p.y>=roundf(base) or p.y+r<dest.position.y: continue
        if p.x+r<left or p.x-r>right: continue
        stamps.append([roundi(base),texture,dest,src])
        return

func paint(view):
    # Back to front, so a gap in a nearer prop can reveal a second prop.
    active=not stamps.is_empty()
    # Side views also use the shared atlas interpolation shader.
    if view.material!=bodies: view.material=bodies
    if not active: return
    # Animated light and moving bodies do not change a static mask.
    if stamps==previous:
        stamps.clear()
        return
    previous=stamps.duplicate()
    stamps.sort_custom(func(a,b):return a[0]<b[0])
    var rid=layer.get_canvas_item()
    RenderingServer.canvas_item_clear(rid)
    for item in stamps:
        var depth=item[0]+128
        var color=Color8(depth>>8,depth&255,0)
        RenderingServer.canvas_item_add_texture_rect_region(rid,item[2],item[1].get_rid(),item[3],color)
    mask.render_target_update_mode=SubViewport.UPDATE_ONCE
    stamps.clear()

func tint(player,feet,flash,light=1.0,bound=false):
    var brightness=2.5 if flash else light
    # The shader uses signed brightness for the violet palette while
    # preserving the depth mask, animation blend and hit flash.
    if bound: return Color(5 if active else 6,roundf(feet)+128,-brightness)
    if not active: return Color(brightness,brightness,brightness)
    # Values above ordinary flash brightness identify bodies in the canvas
    # shader. Anchor to feet even when the body is airborne.
    return Color(4 if player else 5,roundf(feet)+128,brightness)
