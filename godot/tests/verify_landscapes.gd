extends "res://tests/verify_environment.gd"

# Render two projections of the same generated room per region. Each crop
# is picked from a real game frame, at 1:1 logical resolution.
const TILE=Vector2i(136,116)
const REGIONS=preload("res://game/regions.gd")
const WEATHER_CASES=[3,11,19]
var choices={}

func focal():
    var decor=view.scenery
    var best={at=Vector2.ZERO,size=0}
    for point in decor.kit.outcrops:
        best={at=point,size=80 if decor.overhead else 104}
    for m in decor.landmarks:
        if m.size>best.size: best={at=m.at,size=m.size}
    for item in decor.pieces:
        if item.has("regional") and item.size>best.size:
            best={at=item.corner+Vector2(floorf(item.size*.5),item.size),size=item.size}
    return best

func scout(number,depth):
    var candidates={}
    for top in [false,true]:
        view.start(number,top)
        var g=view.game
        g.depth=depth
        g.load_floor()
        var c=g.cave
        for r in c.grid.size():
            if r==c.BOSS: continue
            # Only scout the art. Avoid creating animation textures until
            # a room is selected for capture.
            var context={cave=c,depth=depth,checkpoint=r,world_seed=number,top=top,
                market=preload("res://game/market.gd").new()}
            if "groves" in g: context.groves=g.groves
            var before=g.rng.state
            view.scenery.compose(context)
            var kit=view.scenery.kit
            var id=c.region(r)
            assert(kit.biome==id and kit.overhead==top and g.rng.state==before)
            if kit.landing.has_area():
                for m in view.scenery.landmarks:
                    assert(not kit.landing.intersects(Rect2(m.at-Vector2(m.size/2,m.size),Vector2.ONE*m.size)))
                for item in view.scenery.pieces:
                    if item.has("regional"):
                        assert(not kit.landing.intersects(Rect2(item.corner,Vector2.ONE*item.size)))
            var size=focal().size
            if not top:
                candidates[r]={size=size,id=id}
                continue
            assert(candidates[r].id==id)
            var score=mini(size,candidates[r].size)*3+size+candidates[r].size
            if size and candidates[r].size and (id not in choices or score>choices[id].score):
                choices[id]={number=number,depth=depth,room=r,score=score}

func visit(id,top):
    var site=choices[id]
    view.start(site.number,top)
    var g=view.game
    g.depth=site.depth
    g.load_floor()
    g.enter_room(site.room)
    view.opening=0
    var mark=focal()
    assert(mark.size and view.scenery.kit.biome==id)
    # Pan the review camera to the art. Leave terrain and actors intact.
    view.cam=(mark.at-Vector2(320,180+mark.size*.5)).round()
    g.elapsed=1.25
    return mark

func check_plants():
    var kit=view.scenery.kit
    var atlas=kit.PLANTS.get_image()
    var cells={}
    for id in [kit.DEWFALL,kit.AMBER]:
        kit.biome=id
        kit.motif=kit.LILY if id==kit.DEWFALL else id+3
        for top in [false,true]:
            kit.overhead=top
            assert(kit.frames()==kit.PLANTS)
            for size in range(16,105):
                var span=int(kit.source_rect(size,1,0).size.x)
                assert(span<=size and span in kit.SIZES)
                if size not in kit.SIZES: continue
                assert(span==size)
                for variant in 2:
                    var root_pixels
                    for frame_index in 3:
                        var rect=Rect2i(kit.source_rect(size,frame_index,variant))
                        assert(not cells.has(rect) and Rect2i(Vector2i.ZERO,atlas.get_size()).encloses(rect))
                        cells[rect]=true
                        var plant=atlas.get_region(rect)
                        var bounds=plant.get_used_rect()
                        assert(bounds.size.y>=size/2 and bounds.end.y==size)
                        # Imported transparent pixels can carry bleed colours.
                        var base=PackedByteArray()
                        for y in range(size-2,size):
                            for x in size: base.append(int(plant.get_pixel(x,y).a>.5))
                        if frame_index==0: root_pixels=base
                        else: assert(root_pixels==base)
    print("PASS ",cells.size()," native plant cells, both views and anchored sway")

func check_native_scenery():
    var kit=view.scenery.kit
    var atlas=kit.REGIONAL.get_image()
    var cells={}
    for id in range(20):
        if id==kit.AMBER: continue
        kit.biome=id
        for motif in ([kit.SPILLWAY,kit.FIDDLEHEAD] if id==kit.DEWFALL else [id+3]):
            kit.motif=motif
            assert(kit.frames()==kit.REGIONAL)
            var flat=id in [kit.ASH,kit.CLOUDFORGE,kit.BONE] or (id==kit.DEWFALL and motif==kit.SPILLWAY)
            for top in [false,true]:
                kit.overhead=top
                for size in kit.SIZES:
                    if top and not flat and size!=72: continue
                    for frame_index in 3:
                        var rect=Rect2i(kit.source_rect(size,frame_index,0))
                        assert(rect.size==Vector2i.ONE*size and not cells.has(rect))
                        assert(Rect2i(Vector2i.ZERO,atlas.get_size()).encloses(rect))
                        cells[rect]=true
                        var cell=atlas.get_region(rect)
                        var bounds=cell.get_used_rect()
                        assert(bounds.size.y>=size/3 and bounds.end.y==size,str([id,rect,bounds]))
                        if flat and not top:
                            var base=cell.get_region(Rect2i(0,size-1,size,1)).get_used_rect()
                            assert(base.size.x>=bounds.size.x*.75,str([id,size,base]))
    var scenery=view.scenery
    for large in [false,true]:
        var image=(view.art.relics if large else view.art.fragments).get_image()
        var widths=scenery.LARGE if large else scenery.SMALL
        for id in (8 if large else 20):
            for size in range(widths.front(),widths.back()+1):
                var rect=Rect2i(scenery.cell(id,size,widths))
                assert(rect.size.x<=size and rect.size.x==rect.size.y)
                if size not in widths: continue
                assert(rect.size.x==size and Rect2i(Vector2i.ZERO,image.get_size()).encloses(rect))
                var bounds=image.get_region(rect).get_used_rect()
                assert(bounds.has_area(),str([id,rect]))
                if not large and id in [12,13,14]: assert(bounds.position.y==0)
                else: assert(bounds.end.y==size)
    print("PASS ",cells.size()," regional cells and native sizes for background props")

func gallery():
    check_plants()
    check_native_scenery()
    var sheet=Image.create(4*(TILE.x*2+8),5*(TILE.y+6),false,Image.FORMAT_RGB8)
    sheet.fill(Color("0a1121"))
    var masks={}
    var atlases={}
    for id in REGIONS.NAMES.size():
        print("Site ",REGIONS.NAMES[id]," ",choices[id])
        for top in [false,true]:
            var mark=visit(id,top)
            await frame()
            await frame()
            var kit=view.scenery.kit
            var base=view.art.tiles.get_image()
            var tile=kit.stone(view.art.tiles).get_image()
            if id!=0:
                for strip in [0,64,112]:
                    var rect=Rect2i(0,strip,64,8)
                    assert(tile.get_region(rect).get_data()!=base.get_region(rect).get_data())
            for y in base.get_height():
                for x in base.get_width(): assert(base.get_pixel(x,y).a==tile.get_pixel(x,y).a)
            var texture=kit.frames()
            if texture not in atlases: atlases[texture]=texture.get_image()
            var atlas=atlases[texture]
            var alpha=atlas.get_region(Rect2i(kit.source_rect(mark.size,1,0)))
            alpha.convert(Image.FORMAT_RGBA8)
            var bits=PackedByteArray()
            for y in alpha.get_height():
                for x in alpha.get_width(): bits.append(int(alpha.get_pixel(x,y).a>.5))
            if not top:
                assert(hash(bits) not in masks)
                masks[hash(bits)]=id
            var raw=root.get_texture().get_image()
            raw.convert(Image.FORMAT_RGB8)
            var center=Vector2i(mark.at-view.origin-Vector2(0,mark.size*.5))
            var corner=Vector2i((id%4)*(TILE.x*2+8)+int(top)*(TILE.x+2),(id/4)*(TILE.y+6))
            sheet.blit_rect(raw,Rect2i(center-TILE/2,TILE),corner)
            assert(view.fx.weather.emitted<=view.fx.weather.LIMIT)
            capture("region-%02d-%s"%[id,"top" if top else "side"])
    assert(masks.size()==20)
    assert(sheet.save_png(OUT+"landscapes.png")==OK)
    sheet.convert(Image.FORMAT_L8)
    assert(sheet.save_png(OUT+"landscapes-grey.png")==OK)
    print("PASS 20 distinct regional masks, paired rendered rooms and native scenery")

func crowd(id,top,measure):
    visit(id,top)
    var g=view.game
    var c=g.cave
    var room=g.checkpoint
    g.pos=c.spawn(room)
    view.cam=(g.pos-Vector2(112,190)).round()
    # Repeat members of the resident pack to fix the number of bodies
    # without changing the regional species animation loaded by the game.
    var pack=g.active.duplicate()
    g.active=[]
    for i in 5:
        var f=pack[i%pack.size()].duplicate()
        var x=g.pos.x+54+53*i
        f.pos=Vector2(x,c.lane_y(room,x)+12*(i%2) if top else c.ground_y(room,x))
        g.active.append(f)
        g.impact(f.pos-Vector2(0,14),Vector2.RIGHT,"ffbd7b")
    for offset in [80,160,240,320]:
        var x=g.pos.x+offset
        var y=c.lane_y(room,x)-28 if top else c.ground_y(room,x)
        c.props[room].append([2,Vector2(x,y)])
    var samples=[[],[]]
    for reduced in ([false,true,true,false] if measure else [false,true]):
        view.fx.reduced=reduced
        for i in (72 if measure else 12):
            g.elapsed=i/60.0
            var start=Time.get_ticks_usec()
            await frame()
            if i>=12: samples[int(reduced)].append((Time.get_ticks_usec()-start)/1000.0)
            if i==10:
                assert(view.fx.lights.count==(0 if reduced else view.fx.lights.LIMIT))
                assert(view.fx.weather.emitted<=view.fx.weather.LIMIT)
                if reduced: assert(view.fx.weather.emitted==0)
                capture("crowd-%02d-%s-%s"%[id,"top" if top else "side","reduced" if reduced else "full"])
    if not measure: return
    for i in 2:
        var ms=samples[i]
        ms.sort()
        print(REGIONS.NAMES[id]," top=",top," reduced=",bool(i)," n=",ms.size(),
            " median/p95 ms ",ms[ms.size()/2]," / ",ms[ceili(.95*ms.size())-1])

func crowd_sheet():
    var size=Vector2i(306,164)
    var sheet=Image.create(3*(size.x+4),2*(size.y+4),false,Image.FORMAT_RGB8)
    sheet.fill(Color("0a1121"))
    for i in WEATHER_CASES.size():
        for j in 2:
            var name="crowd-%02d-%s-%s.png"%[WEATHER_CASES[i],"top" if i==1 else "side","reduced" if j else "full"]
            var image=Image.load_from_file(ProjectSettings.globalize_path(OUT+name))
            image.convert(Image.FORMAT_RGB8)
            sheet.blit_rect(image,Rect2i(Vector2i(151,66),size),Vector2i(i*(size.x+4),j*(size.y+4)))
    assert(sheet.save_png(OUT+"regional-fx.png")==OK)

# Inspect the actual frame with the player still on the arch. The old
# in-world hint lost its last letters behind the vine in side view, and
# the interaction glyph covered the return label in both projections.
func check_grove_labels(g):
    var image=root.get_texture().get_image()
    var at=(g.groves.portal(g)-view.origin).round()
    var width=view.label_width(view.label_parts(g.groves.hint(g)))
    var right=roundi(view.VIEW.x*.5)+ceili(width*.5)
    for rect in [Rect2i(right-6,int(view.VIEW.y)-58,6,8),Rect2i(int(at.x)-12,int(at.y)-62,24,8)]:
        var ink=0
        for y in range(rect.position.y,rect.end.y):
            for x in range(rect.position.x,rect.end.x):
                var pixel=image.get_pixel(x,y)
                # Allow for weather and vignette tint on the white and aqua font.
                if pixel.g>.70 and pixel.b>.53: ink+=1
        assert(ink>=6,"Occluded grove instruction or return label at %s"%rect)

# With the district or grove patch applied, visit the real west forks.
# Only a temporary test run is cleared to reveal each closed puzzle arch.
func optional_sites():
    var count=0
    var arches=0
    for depth in range(1,6):
        scout(1002,depth)
        for top in [false,true]:
            view.start(1002,top)
            var g=view.game
            g.depth=depth
            g.load_floor()
            var c=g.cave
            assert(c.has_method("site_info") and c.west)
            for room in [c.west.fork]+c.west.prizes.keys():
                g.enter_room(room)
                view.opening=0
                var kit=view.scenery.kit
                assert(kit.role==c.site_info(room).role and kit.biome==c.west.biome(room))
                count+=1
                if "groves" in g and g.groves and room in c.routes:
                    for f in g.active: f.hp=0
                    var at=g.groves.portal(g)
                    assert(kit.landing.has_point(at))
                    view.cam=(at-Vector2(320,205)).round()
                    await frame()
                    await frame()
                    capture("arch-%d-%d-%d"%[depth,room,int(top)])
                    g.groves.transfer(g)
                    assert(kit.inside and not view.scenery.pieces and not view.scenery.landmarks)
                    view.opening=0
                    await frame()
                    await frame()
                    check_grove_labels(g)
                    capture("puzzle-%d-%d-%d"%[depth,room,int(top)])
                    g.groves.transfer(g)
                    assert(not kit.inside)
                    arches+=1
                elif room==c.west.fork:
                    await frame()
                    await frame()
                    capture("fork-%d-%d"%[depth,int(top)])
    assert(count==30)
    if "--groves" in OS.get_cmdline_user_args(): assert(arches==count)
    print("PASS ",count," paired district sites and ",arches," puzzle entries and returns")

func run():
    assert(DisplayServer.get_name()!="headless")
    root.size=Vector2i(640,360)
    DirAccess.make_dir_recursive_absolute(OUT)
    view=load("res://game/mosslight.tscn").instantiate()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.score.muted=true
    view.fx.reduced=false
    view.set_physics_process(false)
    var args=OS.get_cmdline_user_args()
    if "--districts" in args or "--groves" in args:
        await optional_sites()
    else:
        for number in [4826,5100]:
            for depth in range(1,6): scout(number,depth)
        assert(choices.size()==REGIONS.NAMES.size())
        if "--benchmark" not in args: await gallery()
        if "--benchmark" in args or "--gallery" in args:
            print(RenderingServer.get_video_adapter_name()," / ",OS.get_processor_name())
            for id in WEATHER_CASES:
                print("Crowd ",id," ",choices[id])
                for top in [false,true]: await crowd(id,top,"--benchmark" in args)
            if "--gallery" in args: crowd_sheet()
            print("PASS six regional crowds at both FX levels")
    view.score.silence()
    view.queue_free()
    await process_frame
    await process_frame
    quit()
