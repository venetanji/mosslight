extends SceneTree
const Cavern=preload("res://game/cavern.gd")
var scene
var g
var render=false
var failed=false
var movie=false
var override_layout=false
var filming=false
var ticks=0
var jump_until=0
var frames=0
var out=ProjectSettings.globalize_path("res://../work/render/")

func _initialize(): call_deferred("run")

func press(key):
    if key==KEY_SPACE: jump_until=ticks+30
    var event=InputEventKey.new()
    event.pressed=true
    event.keycode=key
    scene._input(event)

func snap(id):
    if render:
        scene.queue_redraw()
        await process_frame
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(out+id+".png")

func step(dir=Vector2.ZERO,attack=false,sprint=false):
    ticks+=1
    scene.advance(dir,attack,1.0/60,ticks<=jump_until,sprint)
    # Film one of each lesson, plus representative traversal in both views.
    if movie and filming and ticks%4==0:
        await snap("movie/%05d"%frames)
        frames+=1

func fail(reason):
    failed=true
    print("FAIL ",reason," ",g.top," depth ",g.depth," room ",g.checkpoint," pos ",g.pos," hp ",g.hp," gear ",g.weapon," active ",g.active)
    quit(1)
    await create_timer(2.0).timeout

func on_bed():
    var c=g.cave
    return g.ground and g.pos.y==minf(c.ground_y(g.checkpoint,g.pos.x-5.99),c.ground_y(g.checkpoint,g.pos.x+5.99))

func walk(target):
    for i in range(800):
        var delta=target-g.pos
        if not g.top: delta.y=0
        if g.checkpoint in g.cave.floors and target.y==g.cave.ground_y(g.checkpoint,target.x):
            if delta.length()<3 and on_bed(): return
            if g.ground and not on_bed():
                press(KEY_SPACE)
                await step(Vector2.DOWN)
                continue
            if g.ground and g.cave.ground_y(g.checkpoint,g.pos.x+signf(delta.x)*15)<g.pos.y:
                press(KEY_SPACE)
            await step(delta.normalized() if delta.length()>=3 else Vector2.ZERO)
            continue
        if delta.length()<3: return
        if g.top and g.ground:
            for pool in g.cave.pools[g.checkpoint]:
                if pool.rect.has_point(g.pos+delta.normalized()*14): press(KEY_SPACE)
        await step(delta.normalized())
    await fail("walk to "+str(target))

func climb(room,count=99):
    if room not in g.cave.shafts or room in g.cave.floors:
        var steps=g.cave.ladders[room]
        var x=steps[0].get_center().x
        await walk(Vector2(x,g.cave.ground_y(room,x)))
        var vines=room in g.cave.shafts and count>2
        for shelf in steps.slice(0,steps.size() if vines else count):
            press(KEY_SPACE)
            if shelf.position.y>g.pos.y: jump_until=ticks+7
            for tick in range(75):
                var dx=shelf.get_center().x-g.pos.x
                var run=absf(dx)>3
                await step(Vector2(signf(dx) if run else 0,0),false,run)
                if g.ground and g.buffer<=0 and g.stagger<=0: break
            if g.pos.y!=shelf.position.y or absf(g.pos.x-shelf.get_center().x)>shelf.size.x*.5:
                return await fail("shelf "+str(shelf))
        if vines:
            shift_to(0)
            preload("res://tests/test_chambers.gd").climb_vines(g,room,false)
        return
    var shaft=g.cave.shafts[room].front()
    var first=g.cave.ladders[room][0]
    var target=first.end.x-19 if first.end.x<shaft.position.x else first.position.x+19
    await walk(Vector2(target,128))
    for shelf in g.cave.ladders[room]:
        var goal=target if shelf==first else shaft.get_center().x-2
        press(KEY_SPACE)
        for tick in range(70):
            var dx=goal-g.pos.x
            await step(Vector2(signf(dx) if absf(dx)>4 else 0,0))
            if g.ground and g.pos.y==shelf.position.y: break
        if g.pos.y!=shelf.position.y: return await fail("approach "+str(shelf))
    if count==2: return
    var dir=Vector2.RIGHT
    press(KEY_SPACE)
    for tick in range(300):
        if g.pos.y<=shaft.position.y:
            dir=Vector2.RIGHT if g.pos.x<shaft.end.x+38 else Vector2.ZERO
        elif g.wall and g.speed.y>=0:
            dir=Vector2(-g.wall,0)
            press(KEY_SPACE)
        await step(dir)
        if g.ground and g.pos.y==shaft.position.y:
            if g.pos.x<shaft.get_center().x:
                press(KEY_SPACE)
                dir=Vector2.RIGHT
            else: break
    if not g.ground or g.pos.y!=shaft.position.y: return await fail("shaft")
    if count==3: return
    var ridge=g.cave.ridges[room]
    for span in ridge.spans:
        var launched=false
        var hp=g.hp
        var hits=0
        for tick in range(260):
            var dx=span.landing.x+34-g.pos.x
            if not launched and g.pos.x>=span.launch.x-13:
                press(KEY_SPACE)
                launched=true
            var move=Vector2.RIGHT if dx>3 else Vector2.ZERO
            var gap=ridge.teeth.position.y-g.pos.y
            if span.kind=="spikes" and g.speed.y>0 and gap<43 and g.pogo_lock<=0 and g.strike<0:
                press(KEY_J)
                move.y=1
            if g.impact_time>.11: hits+=1
            await step(move,false,dx>3)
            if g.hp<hp or g.pos.y>span.launch.y+65: return await fail("ridge "+str(span))
            if launched and g.ground and g.pos.x>=span.landing.x: break
        if span.kind=="spikes" and hits==0: return await fail("crossed without rebound")
        if not g.ground or g.pos.x<span.landing.x: return await fail("landing "+str(span))
    await snap("climb")

func descend():
    if g.checkpoint in g.cave.shafts and g.checkpoint in g.cave.floors:
        # Walk back across each solid lip to drop through the vine shaft.
        var shafts=g.cave.shafts[g.checkpoint].duplicate()
        shafts.reverse()
        for shaft in shafts:
            if g.pos.y>shaft.position.y: continue
            await walk(Vector2(shaft.get_center().x,g.pos.y))
            for tick in 90:
                await step()
                if g.ground: break
    if g.checkpoint in g.cave.shafts and g.checkpoint not in g.cave.floors:
        var shaft=g.cave.shafts[g.checkpoint].front()
        if g.pos.y<0 and g.pos.x<shaft.end.x+102:
            await walk(Vector2(shaft.get_center().x,g.pos.y))
    if g.checkpoint in g.cave.shafts and g.checkpoint not in g.cave.floors and g.pos.y<0 and g.pos.x>g.cave.rooms[g.checkpoint].end.x-252:
        # A low jump clears the thorn hedge beneath the stone overhang.
        var perch=g.cave.ridges[g.checkpoint].perch
        await walk(perch+Vector2(22,0))
        press(KEY_SPACE)
        jump_until=ticks+9
        for i in range(115):
            await step(Vector2.RIGHT)
            if on_bed(): return
    for i in range(240):
        if on_bed(): return
        if g.ground: press(KEY_SPACE)
        await step(Vector2.DOWN)
    await fail("drop")

func shift_to(kind):
    assert(kind in g.forms)
    for j in range(g.forms.size()):
        if g.form==kind: return
        press(KEY_E)

func cross_gallery():
    var room=g.checkpoint
    var before=g.hp
    var c=g.cave
    for pool in c.pools[room]:
        if not c.gallery.encloses(pool.rect): continue
        var x=pool.rect.get_center().x
        var y=c.gallery.get_center().y
        if x<c.far_gate.x-112:
            var high=c.walkable(room,Vector2(x+56,y-40))
            y+=-40 if high else 40
        # Choose the next gap before leaving the bank. The end pillars
        # alternate, so a straight line through the room hits stone.
        await walk(Vector2(x-28,g.pos.y))
        await walk(Vector2(x-28,y))
        await walk(Vector2(x+28,y))
        if g.hp<before: return await fail("gallery hit")
    await walk(c.far_gate)
    assert(g.near_door()==c.beyond and g.hp==before)

func follow_bank(target):
    var c=g.cave
    if g.checkpoint in c.banks:
        var path=c.banks[g.checkpoint].duplicate()
        if target.x<g.pos.x: path.reverse()
        for p in path:
            if (p.x-g.pos.x)*(target.x-p.x)>0: await walk(p)
    await walk(target)

func return_to_center():
    var c=g.cave
    var path=c.approaches[g.checkpoint].get(g.near_door(),[])
    for i in range(path.size()-1,-1,-1): await walk(path[i])
    await follow_bank(Cavern.CENTER)

func use_passage():
    var room=g.checkpoint
    if g.top:
        await return_to_center()
        await follow_bank(g.cave.shrines[room][0])
        for tick in range(70): await step()
        press(KEY_ENTER)
        assert(not g.top)
    await descend()
    await climb(room)
    await walk(g.cave.shrines[room][2])
    for tick in range(12): await step()
    press(KEY_ENTER)
    assert(g.in_gallery() and g.shrine_index()==2)
    # Let the room reveal finish before recording the passage.
    for tick in ceili(scene.REVEAL_TIME*60): await step()
    await snap("gallery")
    await cross_gallery()

func travel_to(room):
    if g.sealed(room) and g.checkpoint==g.cave.ascent:
        await return_to_center()
        await follow_bank(g.cave.shrines[g.checkpoint][0])
        for tick in range(70): await step()
        press(KEY_ENTER)
        assert(not g.top)
    if g.sealed(room): await use_passage()
    var door=g.door_position(room)
    if g.top:
        if not g.in_gallery():
            await return_to_center()
            for corner in g.cave.approaches[g.checkpoint].get(room,[]): await walk(corner)
    elif door.y!=g.cave.ground_y(g.checkpoint,door.x):
        if g.pos.distance_to(door)>26:
            await descend()
            await climb(g.checkpoint,3 if g.checkpoint in g.cave.shafts and door.y==g.cave.shafts[g.checkpoint].front().position.y else 99)
    else: await descend()
    await walk(door)
    for i in range(14): await step()
    if g.near_door()!=room: await fail("door")
    var needed=g.required_form(room)
    if needed>0:
        shift_to(0)
        var previous=g.checkpoint
        press(KEY_ENTER)
        assert(g.checkpoint==previous)
        if filming:
            for i in range(45): await step()
        await snap("seal")
        shift_to(needed)
        for i in range(10): await step()
    press(KEY_ENTER)
    assert(g.checkpoint==room)

# Longer duels need a defense between cuts. React to approaching shots,
# shoulder charges and the last flash of a burrow, using the normal inputs.
func defend():
    if g.invincible>.06 or g.dodge_time>.06 or g.guard>0 or g.dash>0: return
    var danger=false
    for b in g.bolts:
        if b.owner!=null and g.pos.distance_to(b.pos+b.vel*.08)<19: danger=true
    for mob in g.active:
        if mob.hp<=0: continue
        var gap=g.pos.distance_to(mob.pos)
        if mob.state=="burrow":
            if mob.clock>=g.Travel.SURFACE-.09 and gap<25: danger=true
            continue
        if gap<19 and mob.flash<.03: danger=true
        if mob.state=="windup" and mob.wind-mob.clock<.07:
            # Brand and the rings detonate at the painted mark. A monster
            # can stand outside melee range while the player is in the blast.
            if mob.pattern in g.Combat.BLASTS:
                if g.Combat.in_blast(mob.pattern,g.pos.distance_to(mob.mark)): danger=true
            elif gap<(65 if mob.pattern=="Slam" else 30): danger=true
        if mob.state=="strike" and mob.pattern=="Rush" and gap<39 and mob.clock<.31: danger=true
    if danger:
        if g.ability_cd<=0: press(KEY_L)
        elif g.recharge<=0: press(KEY_SHIFT)

func cast_if_hurt(gap):
    if g.hp>5 or gap>=80 or not g.market.has_stock(): return
    # LT pulls Reefclaw into contact. Shift before spending a rescue spell.
    if g.body()==g.REEFCLAW: shift_to(0)
    press(KEY_F)

func fight():
    if not g.top: await descend()
    # Allow a walk across the room plus five heavy swings and several
    # dodges per enemy. Unreachable targets still fail the route.
    var walk_time=g.cave.rooms[g.checkpoint].size.x/100.0
    for i in range(ceili(60*(walk_time+10*g.active.size()))):
        if g.room_clear(): break
        var f=scene.nearest_foe()
        # All survivors can be underground. Don't track their hidden path.
        # Wait for the ground warning, then evade the nearest one.
        if not f:
            for other in g.active:
                if other.hp<=0 or other.state!="burrow" or other.clock<g.Travel.RUMBLE: continue
                if not f or other.destination.distance_to(g.pos)<f.destination.distance_to(g.pos): f=other
            if not f:
                defend()
                await step()
                continue
        var dir=f.pos-g.pos
        var reach=g.WEAPONS[g.weapon].reach
        if f.elite and g.fires_shot() and absf(dir.y)<12: reach=88
        var gap=dir.length() if g.top else absf(dir.x)
        var near=gap<reach+3 and (g.top or absf(dir.y)<26)
        var move=dir.normalized() if gap>reach-6 or dir.dot(g.face)<0 else Vector2.ZERO
        var left=f.wind-f.clock if f.state=="windup" else INF
        if f.state=="burrow":
            var escape=Vector2.RIGHT if g.pos.x>=f.destination.x else Vector2.LEFT
            if absf(g.pos.x-f.destination.x)>35: escape=Vector2.ZERO
            if g.pos.x<g.cave.rooms[g.checkpoint].position.x+45: escape=Vector2.RIGHT
            defend()
            await step(escape)
            continue
        if g.top:
            if left<.10 and g.recharge==0:
                move=-dir.normalized() if f.pattern=="Slam" else dir.normalized().orthogonal()
                press(KEY_SHIFT)
            elif g.checkpoint in g.cave.banks and gap>85:
                var x=g.pos.x+clampf(dir.x,-42,42)
                move=(Vector2(x,g.cave.lane_y(g.checkpoint,x))-g.pos).normalized()
            elif absf(dir.y)>20 and gap>100: move=Vector2(signf(dir.x),0)
            if not g.cave.walkable(g.checkpoint,g.pos+move*4):
                move=Vector2(0,signf(g.cave.lane_y(g.checkpoint,g.pos.x)-g.pos.y))
        else:
            move.y=0
            if gap<22 and dir.y< -17 and dir.y> -reach-6:
                move=Vector2.UP
                near=true
            if not g.ground and dir.y>18 and dir.y<reach+4 and gap<19 and g.speed.y>0 and g.strike<0 and g.pogo_lock==0:
                move.y=1
                press(KEY_J)
            if g.ground and not on_bed():
                move=Vector2.DOWN
                press(KEY_SPACE)
            elif g.ground and g.cave.ground_y(g.checkpoint,g.pos.x+signf(dir.x)*16)<g.pos.y:
                move.x=signf(dir.x)
                press(KEY_SPACE)
            elif left<.14 and g.ground and g.ability_cd>0 and g.guard<=0:
                if g.recharge<=0: press(KEY_SHIFT)
                elif not g.dash: press(KEY_SPACE)
            if g.ground and on_bed() and absf(dir.y)>=26 and gap<reach and not near: move.x=signf(dir.x)
            if f.state=="strike" and f.pattern=="Rush" and not g.ground: move.x=signf(dir.x)
        defend()
        if g.dash_buffer>0 and move.dot(dir)>=0:
            move=dir.normalized().orthogonal() if g.top else Vector2(-signf(dir.x),0)
        cast_if_hurt(gap)
        # A cut aimed before crossing the foe will face away on the far side.
        await step(move,near and (g.top or (g.dash<=0 and g.dash_buffer<=0)))
        if g.mode=="lost": break
    if not g.room_clear() or g.hp<=0: await fail("fight")
    for i in range(19): await step()
    var fruit=g.cave.food[g.checkpoint]
    if fruit!=null and g.hp<g.max_hp:
        if g.top:
            await follow_bank(Cavern.CENTER)
            await walk(fruit)
        else:
            await descend()
            await climb(g.checkpoint,2)
            await descend()

const HeartPilot=preload("res://tests/nightheart_pilot.gd")

func boss_fight(prefix,attack_range=0):
    var f=g.active[0]
    assert(g.active.size()==1 and f.boss and (g.depth>3 or f.kind not in g.forms))
    var dive=f.guardian==2 and 1 in g.forms
    if dive: shift_to(1)
    if g.depth>3: shift_to(2)
    if f.kind==3: shift_to(2 if 2 in g.forms else 0)
    var pictured=false
    var lesson=false
    var phases={}
    var hits=0
    var heart=false
    for i in range(1800*(f.stages+3)):
        if f.hp<=0: break
        var delta=f.pos-g.pos
        var near=delta.length()<g.WEAPONS[g.weapon].reach-4
        if attack_range>0: near=delta.length()<attack_range
        if f.has("heart") and not heart:
            assert(phases.size()==[2,2,3,3,4][g.depth-1] and not g.cleared)
            phases.clear()
            heart=true
        if heart:
            if f.state=="windup" and f.pattern in g.Combat.TRIAL: phases[g.Combat.phase(f)]=true
            var controls=HeartPilot.controls(g,f)
            for key in controls.actions: press(key)
            await step(controls.move,controls.attack)
            if g.mode=="lost": break
            continue
        if f.guardian==5: near=delta.length()<110
        var dir=delta.normalized() if not near or delta.dot(g.face)<0 else Vector2.ZERO
        if not g.top: dir.y=0
        if f.state=="windup":
            if f.pattern in g.Combat.TRIAL: phases[g.Combat.phase(f)]=true
            var left=f.wind-f.clock
            if f.pattern in g.Combat.TRIAL:
                lesson=true
                if render and not pictured and f.clock>=f.wind*.5:
                    pictured=true
                    await snap(prefix+"-boss"+str(g.depth))
                if f.pattern=="Rime":
                    if g.pos.distance_to(f.mark)<72: dir=Vector2.RIGHT if f.mark.x<200 else Vector2.LEFT
                    else: dir=Vector2.ZERO
                    if g.pos.distance_to(f.mark)<15 and g.recharge==0: press(KEY_SHIFT)
                if f.pattern=="Kiln" and near and g.body()!=g.REEFCLAW and g.market.has_stock(): press(KEY_F)
                if f.pattern=="Pulse" and left<(.23 if g.top else .43) and g.dash_window==0 and g.ground: press(KEY_SHIFT if g.top else KEY_SPACE)
                if dive and delta.length()<100 and g.ability_cd==0 and delta.dot(g.face)>0:
                    press(KEY_SHIFT)
                    press(KEY_J)
                if f.pattern=="Bloom" and left<.24 and g.ability_cd==0: press(KEY_K)
            elif f.pattern in ["Brand","Flare"]:
                if g.pos.distance_to(f.mark)<48:
                    dir=Vector2.RIGHT if f.mark.x<200 else Vector2.LEFT
                else: dir=Vector2.ZERO
            elif f.pattern=="Crown":
                dir=delta.normalized() if delta.length()>38 and delta.length()<106 else Vector2.ZERO
            elif f.guardian==5:
                # Keep the wand at range and guard as the projectile arrives.
                if f.pattern=="Slam" and delta.length()<78: dir=-delta.normalized()
                if f.pattern=="Rush" and left<.1 and delta.length()<125 and g.ability_cd<=0: press(KEY_K)
            elif not g.top and g.form!=2:
                if f.pattern in ["Bolt","Fan","Volley"]:
                    # Run behind the locked shot and jump over its spawn.
                    dir=Vector2(-signf(f.aim.x),0)
                    if left<.22 and g.ground: press(KEY_SPACE)
                else:
                    if delta.length()<63: dir=Vector2(-signf(delta.x),0)
                    if left<.26 and g.ground: press(KEY_SPACE)
            elif left<.11 and g.ground and g.dash_window<=0:
                if g.form==2 and g.ability_cd<=0: press(KEY_K)
                elif g.recharge==0: press(KEY_SHIFT)
        # Cross the charge during the jump and keep clear of the body on landing.
        if not g.top and f.pattern=="Rush" and f.state=="strike" and g.form!=2:
            dir=Vector2(-signf(f.aim.x),0)
        if f.stun>0 and hits==0:
            await snap(prefix+"-open"+str(g.depth))
            hits+=1
        var fault=f.pattern in ["Fault","Kiln"] and f.state=="windup" and not dive
        if f.guardian==5 and not fault and f.stun<=0: defend()
        await step(dir,near and (f.stun>.15 or fault))
        if g.mode=="lost": break
    assert(heart==(g.depth==g.LAST_FLOOR))
    if f.hp>0 or not lesson or phases.size()!=f.stages or hits==0 or g.hp<=0: await fail("boss")
    for i in range(20): await step()

func full_run(top):
    var fixed=4826
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--seed="): fixed=int(arg.trim_prefix("--seed="))
    scene.start(fixed,top)
    g=scene.game
    var prefix="top" if top else "side"
    # The route uses scripted keyboard commands. Exercise both controller
    # layouts for the rendered runs unless a specific layout was requested.
    if render and not override_layout:
        scene.pad.preference="xbox" if top else "ps"
    if movie: print("START ",prefix," ",frames)
    filming=movie
    for i in range(42): await step()
    await snap(prefix)
    if render:
        press(KEY_P)
        await snap(prefix+"-pause")
        press(KEY_P)
    for depth in range(1,g.LAST_FLOOR+1):
        assert(g.depth==depth)
        var path=g.cave.path
        for i in range(path.size()-1):
            filming=movie and ((depth==1 and i==0) or (depth==3 and i==3 and not top))
            if 2 in g.forms: shift_to(2)
            await fight()
            if i==2:
                var recipe=g.Combat.WEAK[g.cave.boss_kind]
                assert(g.can_fuse(recipe) if depth<=3 else recipe in g.gear)
                press(KEY_X)
                scene.pad.choice=recipe
                await snap(prefix+"-forge")
                filming=movie and depth==1 and not top
                if filming:
                    for j in range(62): await step()
                press(KEY_1+recipe-1)
                assert(g.weapon==recipe)
                if depth>=3:
                    if g.top: await return_to_center()
                    else: await descend()
                    await follow_bank(g.market.position(g))
                    press(KEY_ENTER)
                    assert(g.mode=="shop")
                    press(KEY_3)
                    assert(g.market.charges[0]>=2)
                    press(KEY_X)
            filming=movie and depth==1 and i==1
            if not top and g.top:
                await return_to_center()
                await follow_bank(g.cave.shrines[g.checkpoint][0])
                for tick in range(70): await step()
                press(KEY_ENTER)
                assert(not g.top)
            await travel_to(path[i+1])
        filming=movie and (top==(depth==2))
        if filming: print("LESSON ",depth," ",frames)
        await boss_fight(prefix)
        assert(g.cleared and (depth>3 or g.form==g.cave.boss_kind))
        await snap(prefix+"-form"+str(depth))
        filming=false
        if depth==1:
            await vault_trip()
        if depth==g.LAST_FLOOR:
            for i in 60: await step()
            break
        await walk(g.cave.gate)
        for i in range(36): await step()
        if movie: print("GATE ",prefix," ",depth," ",frames)
        print(prefix," ",depth," level ",g.level," gear ",g.gear," forms ",g.forms)
        press(KEY_ENTER)
        filming=false
    assert(g.mode=="won")
    await snap(prefix+"-won")
    for i in range(36): await step()
    scene._process(.6)
    press(KEY_ENTER)
    assert(g.mode=="won" and scene.ending.time>=scene.ending.DAWN)
    press(KEY_ENTER)
    assert(g.mode=="play" and g.depth==1 and g.forms.size()==4 and g.gear.size()==4)
    var next_form=g.forms[(g.forms.find(g.form)+1)%g.forms.size()]
    var next_weapon=g.gear[(g.gear.find(g.weapon)+1)%g.gear.size()]
    press(KEY_E)
    assert(g.form==next_form)
    press(KEY_Q)
    assert(g.weapon==next_weapon)

func vault_trip():
    var c=g.cave
    var parent={Cavern.BOSS:-1}
    var queue=[Cavern.BOSS]
    while queue:
        var room=queue.pop_front()
        for j in c.links[room]:
            if not j in parent:
                parent[j]=room
                queue.append(j)
    var route=[]
    var at=c.vault
    while at!=Cavern.BOSS:
        route.push_front(at)
        at=parent[at]
    for next in route:
        filming=movie and next==c.vault and not g.top
        await travel_to(next)
        if not g.room_clear(): await fight()
    filming=false
    assert(g.vaults==1 and g.hp==g.max_hp)
    while g.checkpoint!=Cavern.BOSS:
        await travel_to(parent[g.checkpoint])

func placement_checks(c,number,depth,room):
    var decor=scene.scenery
    var context={cave=c,world_seed=number,depth=depth,checkpoint=room,top=c.top,
        market=preload("res://game/market.gd").new()}
    decor.compose(context)
    if room in c.banks and decor.spring.is_finite():
        var pool=Rect2(decor.spring-Vector2(34,10),Vector2(68,20))
        for corner in [pool.position,pool.end,Vector2(pool.end.x,pool.position.y),Vector2(pool.position.x,pool.end.y)]:
            assert(c.cells[room].has(Vector2i((corner/16).floor())))
    for mark in decor.landmarks:
        var area=Rect2(mark.at-Vector2(mark.size/2,mark.size),Vector2.ONE*mark.size)
        for site in c.shrines[room]+c.doors[room].values():
            assert(mark.at.distance_to(site)>=104)
        for hazard in c.pools[room]: assert(not area.intersects(hazard.rect))
        if room==c.path[2] and context.market.position(context)!=null:
            var shop=context.market.position(context)
            assert(not area.intersects(Rect2(shop-Vector2(22,46),Vector2(44,50))))
        for x in range(int(area.position.x),int(area.end.x),4):
            if c.top:
                assert(c.cells[room].has(Vector2i(floori(x/16.0),floori(mark.at.y/16.0))))
            else:
                assert(c.ground_y(room,x)==mark.at.y)
                for y in range(int(area.position.y),int(mark.at.y),16):
                    assert(not c.rock(room,Vector2(x,y)))
    for j in range(decor.anchors.size()):
        var anchor=decor.anchors[j]
        for k in range(j):
            var other=decor.anchors[k]
            assert(anchor.id!=other.id or anchor.at.distance_to(other.at)>=140)
    var shelves=c.ladders[room]+c.terraces[room]
    if room in c.ridges: shelves+=c.ridges[room].ledges+[c.ridges[room].roost]
    for item in decor.pieces:
        var rect=Rect2(item.corner,Vector2.ONE*item.size)
        for door in c.doors[room].values():
            assert(not rect.intersects(Rect2(door-Vector2(24,51),Vector2(48,54))))
        if c.top:
            for x in range(rect.position.x,rect.end.x):
                assert(c.cells[room].has(Vector2i(floori(x/16.0),floori(rect.end.y/16.0))))
            continue
        var hanging=item.id in [12,13,14]
        var base=rect.position.y-decor.HOOK if hanging else rect.end.y-decor.ROOT
        var supported=not hanging and base==c.ground_y(room,rect.position.x) and base==c.ground_y(room,rect.end.x-.01)
        if hanging: rect=rect.grow_individual(3,0,3,0)
        for shelf in shelves:
            if base!=shelf.position.y: continue
            if rect.position.x>=shelf.position.x and rect.end.x<=shelf.end.x:
                supported=true
                break
        assert(supported)
    for prop in c.props[room]:
        if c.top or prop[1].y==Cavern.FLOOR_Y: continue
        var half_width=11 if prop[0]==2 else 27
        var foot=Rect2(prop[1]-Vector2(half_width,0),Vector2(2*half_width,1))
        assert(shelves.any(func(r): return r.encloses(foot)))
        for door in c.doors[room].values():
            assert(not foot.intersects(Rect2(door-Vector2(24,51),Vector2(48,54))))

func map_checks():
    for top in [false,true]:
        scene.start(4826,top)
        g=scene.game
        var c=g.cave
        var dest=c.path[1]
        assert(g.exit_state(0,dest)=="fight" and g.next_exit()==-1)
        for f in c.foes: f.hp=0
        assert(g.exit_state(0,dest)=="new")
        c.locks[dest]=1
        assert(g.exit_state(0,dest)=="locked" and g.next_exit()!=dest)
        g.forms.append(1)
        assert(g.exit_state(0,dest)=="change")
        shift_to(1)
        assert(g.exit_state(0,dest)=="new")
        g.enter_room(dest)
        assert(g.exit_state(dest,0)=="visited")
        # Explore a leaf, leaving a reachable branch off the starting room.
        var leaf=c.links[0].filter(func(to): return c.links[to].size()==1)[0]
        g.enter_room(0)
        g.enter_room(leaf)
        assert(g.next_exit()==0)
        assert(g.visited.size()==3)
        g.enter_room(c.passage)
        assert(g.exit_state(c.passage,c.beyond)=="amber")
        g.visited=range(c.grid.size())
        g.cleared=true
        assert(g.next_exit() in c.links[c.passage])
        g.enter_room(Cavern.BOSS)
        assert(g.next_exit()==-1)
    print("PASS door marks, form requirements, amber seals and routes back to unexplored branches")

func passage_checks():
    for depth in range(1,4):
        scene.start(4826,false)
        g=scene.game
        g.depth=depth
        g.load_floor()
        var room=g.cave.passage
        var exit=g.cave.beyond
        g.enter_room(room)
        g.pos=g.cave.shrines[room][2]
        press(KEY_ENTER)
        assert(not g.top,"Wait for the fight to finish before leaving the combat area")
        for f in g.cave.foes: f.hp=0
        g.forms=[0,1,2,3]
        if g.required_form(exit)>0: shift_to(g.required_form(exit))
        for overhead in [false,true]:
            assert(g.top==overhead)
            g.pos=g.cave.doors[room][exit]
            g.door_cooldown=0
            press(KEY_ENTER)
            assert(g.checkpoint==room and g.sealed(exit))
            g.pos=g.cave.shrines[room][0]
            g.shift_cd=0
            press(KEY_ENTER)
        g.pos=g.cave.shrines[room][2]
        g.shift_cd=0
        press(KEY_ENTER)
        assert(g.in_gallery() and not g.sealed(exit))
        await cross_gallery()
        press(KEY_ENTER)
        assert(g.checkpoint==exit)
        g.enter_room(room)
        assert(not g.sealed(exit) and g.pos==g.cave.doors[room][exit])
        for tick in range(36): await step()
        press(KEY_ENTER)
        assert(g.checkpoint==exit)
    print("PASS amber seals in both views, shrine entry, hazard crossings and two-way shortcuts")

func shrine_checks():
    scene.start(4826,false)
    g=scene.game
    g.enter_room(1)
    g.pos=Vector2(500,Cavern.FLOOR_Y)
    press(KEY_V)
    press(KEY_ENTER)
    assert(not g.top)
    g.pos=g.cave.shrines[1][1]
    g.hazard_clock=3.5
    g.cave.food[1]=null
    g.active[0].hp-=1
    var actor=g.active[0]
    var hp=actor.hp
    press(KEY_ENTER)
    assert(g.top and g.pos==g.cave.shrines[1][1] and g.cave.food[1]==null)
    assert(g.hazard_clock==3.5 and g.active[0].hp==hp and is_same(actor,g.active[0]))
    press(KEY_ENTER)
    assert(g.top)
    g.enter_room(Cavern.BOSS)
    g.pos=g.cave.shrines[Cavern.BOSS][0]
    var boss=g.active[0]
    g.awake=true
    g.start_tell(boss)
    var timer=boss.clock
    press(KEY_ENTER)
    assert(g.top and boss.clock==timer)
    boss.state="idle"
    g.bolts.append({pos=g.pos})
    press(KEY_ENTER)
    assert(g.top)
    g.bolts.clear()
    boss.state="open"
    boss.stun=.81
    boss.cool=.52
    boss.hp=4
    boss.combo=["Rush","Bolt"]
    g.cooldown=.73
    press(KEY_ENTER)
    assert(not g.top and g.awake and g.cooldown==.73)
    assert(is_same(boss,g.active[0]) and is_same(boss,g.cave.foes.back()))
    assert(boss.stun==.81 and boss.cool==.52 and boss.hp==4 and boss.combo==["Rush","Bolt"])
    print("PASS linked shrines, boss state, projectile lock, timing and no remote switching")

func chamber_checks():
    for number in [17,93,4826]:
        scene.start(number,false)
        g=scene.game
        var replay=Cavern.new(number,1,false)
        assert(replay.cells==g.cave.cells and replay.ladders==g.cave.ladders and replay.terraces==g.cave.terraces)
        for f in g.cave.foes: f.hp=0
        for room in range(1,Cavern.BOSS):
            g.enter_room(room)
            var ridge=g.cave.ridges[room]
            await descend()
            await climb(room)
            await walk(ridge.perch)
            assert(room in g.summit_loot and g.hp==g.max_hp)
            await descend()
            assert(on_bed() and g.hp==g.max_hp)
            for door in g.cave.doors[room].values():
                if door==ridge.perch: continue
                await walk(door)
                assert(g.pos.distance_to(door)<6)
    print("PASS 21 slime climbs, summit rewards, returns and bank doors")

func bank_checks():
    var trips=0
    for number in [17,93,4826]:
        scene.start(number,true)
        g=scene.game
        var c=g.cave
        var replay=Cavern.new(number,1,true)
        assert(replay.cells==c.cells and replay.doors==c.doors and replay.pools==c.pools)
        for f in c.foes: f.hp=0
        for room in range(1,Cavern.BOSS):
            g.enter_room(room)
            # Exercise locomotion and hops in isolation from timed attacks.
            c.traps.erase(room)
            await return_to_center()
            await follow_bank(c.shrines[room][0])
            assert(g.shrine_index()==0)
            await return_to_center()
            var path=c.shrine_paths[room]
            for bend in path: await walk(bend)
            await walk(c.shrines[room][1])
            assert(g.shrine_index()==1)
            for j in range(path.size()-1,-1,-1): await walk(path[j])
            await walk(Cavern.CENTER)
            for to in c.doors[room]:
                for bend in c.approaches[room][to]: await walk(bend)
                await walk(c.doors[room][to])
                assert(g.near_door()==to)
                await return_to_center()
                assert(g.hp==g.max_hp and g.pos.distance_to(Cavern.CENTER)<4)
                trips+=1
    print("PASS overhead door round trips ",trips)

func geometry():
    var repairs=0
    var bends=0
    var fallbacks=0
    var orders={}
    for number in range(64):
        var biomes={}
        for depth in range(1,g.LAST_FLOOR+1):
            var side=Cavern.new(number,depth,false)
            var top=Cavern.new(number,depth,true)
            assert(side.biomes==top.biomes)
            assert(side.ascent!=side.passage and side.ascent==top.ascent)
            assert(side.doors[side.ascent][side.summit_exit]==side.ridges[side.ascent].perch)
            var residents={}
            assert(side.champions==top.champions and side.champions.size()==depth)
            var crowned=[]
            assert(side.rivals==top.rivals and side.rivals.size()==2)
            assert(side.rivals.values()[0]!=side.rivals.values()[1])
            for f in side.foes:
                if f.boss: continue
                if f.has("rival"):
                    assert(f.room not in side.path and f.room!=side.vault and f.elite)
                    assert(f.native==side.RIVAL_SPECIES[f.kind] and f.rival==side.rivals[f.room])
                    continue
                var biome=side.region(f.room)
                var member=Cavern.Regions.ROSTERS[biome][f.kind-1]
                if member==0:
                    assert(f.native==biome)
                    residents[biome]=true
                else: assert(f.native==-1 and f.sprite==member and f.skin==biome%3)
                if f.elite:
                    assert(f.room in side.champions and f.room not in crowned and f.native==biome)
                    crowned.append(f.room)
            assert(crowned.size()==depth and side.vault in crowned)
            for id in side.biomes:
                assert(Cavern.Regions.ROSTERS[id].count(0)==1)
                assert(id not in biomes and id in residents)
                biomes[id]=true
            assert(side.grid==top.grid and side.links==top.links)
            assert(side.passage==top.passage and side.beyond==top.beyond)
            assert(top.path[top.path.find(top.passage)+1]==top.beyond and top.beyond!=Cavern.BOSS)
            assert(top.walkable(top.passage,top.far_gate))
            for x in range(top.gallery.position.x,top.gallery.end.x,16):
                assert(not top.walkable(top.passage,Vector2(x,top.gallery.position.y-16)))
            orders[str(side.order)]=true
            assert(side.order==top.order and side.locks==top.locks)
            assert(side.vault not in side.path and side.locks[side.vault]==side.boss_kind)
            assert(side.foes.back().guardian==(side.order[depth-1] if depth<=3 else depth))
            for j in side.path:
                if j in side.locks: assert(side.order.find(side.locks[j])<depth-1)
            for j in side.traps:
                assert(side.thorn(j,0)!=side.thorn(j,.4))
            assert(top.walkable(Cavern.BOSS,top.gate) and top.links[Cavern.BOSS].size()==1)
            var seen=[0]
            var turns=[]
            for room in seen:
                for j in top.links[room]:
                    if j not in seen: seen.append(j)
            assert(seen.size()==10+depth*2 and seen.size()==top.grid.size())
            assert(top.path.size()>=6+depth and top.links[top.vault].size()==1)
            for edge in [[top.ascent,top.summit_exit],[top.passage,top.beyond]]:
                var reachable=[0]
                for room in reachable:
                    for j in top.links[room]:
                        if room==edge[0] and j==edge[1]: continue
                        if j not in reachable: reachable.append(j)
                assert(Cavern.BOSS not in reachable)
            for i in range(1,top.path.size()):
                turns.append((top.grid[top.path[i]]-top.grid[top.path[i-1]]).y)
            assert(-1 in turns and 1 in turns and top.path.back()==Cavern.BOSS)
            assert(side.layouts==top.layouts and top.foes.size()==side.foes.size())
            assert(side.profile==top.profile and top.banks.size()==seen.size()-2)
            fallbacks+=side.fallbacks
            repairs+=top.repairs
            for room in top.banks:
                var rect=top.rooms[room]
                for x in range(rect.position.x+72,rect.end.x-32,16):
                    if not top.walkable(room,Vector2(x,128)):
                        bends+=1
                        break
            assert(side.shafts.keys()==[0])
            for neighbor in side.links[0]: assert(neighbor not in side.shafts)
            var shapes={}
            for id in side.path.slice(1,5): shapes[side.profile[id]]=true
            assert(shapes.size()==4)
            var population=[]
            population.resize(seen.size())
            population.fill(0)
            for i in range(top.foes.size()):
                var f=top.foes[i]
                assert(f.kind==side.foes[i].kind and f.hp==side.foes[i].hp)
                assert(f.elite==side.foes[i].elite and f.native==side.foes[i].native)
                assert(f.sprite==side.foes[i].sprite and f.skin==side.foes[i].skin)
                assert(f.sprite==f.kind+(3 if f.variant else 0))
                var home=side.foes[i].home
                assert(side.clear_body(f.room,home) and side.landing(f.room,home,home)==home.y)
                population[f.room]+=1
                assert(top.walkable(f.room,f.home) and f.boss==(f.room==Cavern.BOSS))
            assert(population[0]==mini(depth,3) and population[Cavern.BOSS]==1)
            for i in range(seen.size()):
                placement_checks(side,number,depth,i)
                placement_checks(top,number,depth,i)
                assert(side.shrines[i].size()==top.shrines[i].size())
                for site in top.shrines[i]:
                    assert(top.walkable(i,site))
                    # The 29 x 9 pool needs floor under its rim, beyond the player hitbox.
                    for x in [-14,14]:
                        for y in [-4,4]:
                            assert(Vector2i(((site.round()+Vector2(x,y))/Cavern.CELL).floor()) in top.cells[i])
                    for pool in top.pools[i]: assert(not pool.rect.grow(20).has_point(site))
                for site in side.shrines[i]:
                    assert(side.landing(i,site-Vector2.DOWN,site+Vector2.DOWN)==site.y)
                    for x in [-14,14]:
                        var rim=site+Vector2(x,0)
                        assert(not side.rock(i,rim-Vector2.DOWN))
                        assert(side.landing(i,rim-Vector2.DOWN,rim+Vector2.DOWN)==rim.y)
                if i>0 and i!=Cavern.BOSS:
                    assert(population[i]==2+mini(depth,3))
                    if i in side.shafts:
                        assert(side.rooms[i].size.x>=1088 and side.ladders[i].size()==2)
                        assert(side.terraces[i].size()==[1,4,6,8][side.profile[i]])
                    else:
                        assert(side.ladders[i].size()>=7 and side.ridges[i].roost in side.terraces[i])
                        assert(not side.ridges[i].teeth.has_area())
                        for ledge in side.ladders[i]+side.terraces[i]:
                            for x in range(ledge.position.x+6,ledge.end.x-5,8):
                                assert(side.clear_body(i,Vector2(x,ledge.position.y)))
                                assert(side.clear_body(i,Vector2(x,ledge.position.y-24)))
                    assert(top.rooms[i].size.x>=704 and top.rooms[i].size.y>=448)
                assert(top.walkable(i,top.spawn(i)))
                for j in top.doors[i]:
                    assert(top.walkable(i,top.doors[i][j]))
                    assert(i in top.links[j])
                    var from=Cavern.CENTER
                    for corner in top.approaches[i].get(j,[])+[top.doors[i][j]]:
                        for k in range(33):
                            assert(top.walkable(i,from.lerp(corner,k/32.0)))
                        from=corner
                    for other in side.doors[i]:
                        if j==other: continue
                        assert(side.doors[i][j].distance_to(side.doors[i][other])>54)
                        assert(top.doors[i][j].distance_to(top.doors[i][other])>54)
                    var exit_pos=side.doors[i][j]
                    assert(side.landing(i,exit_pos-Vector2.DOWN,exit_pos+Vector2.DOWN)==exit_pos.y)
                if i!=Cavern.BOSS:
                    var ridge=side.ridges[i]
                    if i in side.shafts: assert(ridge.teeth.size.x>=352 and ridge.spans.size()>=2)
                    var drop_x=side.rooms[i].end.x-32 if i in side.shafts else ridge.perch.x
                    for y in range(int(ridge.perch.y),side.ground_y(i,drop_x),16):
                        assert(side.clear_body(i,Vector2(drop_x,y)),"blocked return chute")
                    for span in ridge.spans:
                        assert(side.rock(i,span.launch-Vector2.RIGHT))
                        assert(side.rock(i,span.landing+Vector2.RIGHT))
                        assert(not side.rock(i,span.launch+Vector2.RIGHT))
                        if span.kind=="run": assert(span.landing.x-span.launch.x>=144)
                    for patch in ridge.hazards:
                        var pt=patch.rect.get_center()
                        pt.y=patch.rect.position.y-1 if patch.down else patch.rect.end.y+1
                        assert(side.rock(i,pt))
                var prev=Vector2.ZERO
                if i!=Cavern.BOSS:
                    prev.x=side.ladders[i][0].get_center().x
                    prev.y=side.ground_y(i,prev.x)
                for shelf in side.ladders[i]:
                    var limit=122 if i in side.shafts else 176
                    assert(absf(shelf.get_center().x-prev.x)<=limit)
                    assert(prev.y-shelf.position.y<=65)
                    prev=Vector2(shelf.get_center().x,shelf.position.y)
                for x in range(8,side.rooms[i].end.x,16):
                    var y=side.ground_y(i,x)
                    assert(side.landing(i,Vector2(x,y-2),Vector2(x,y+4))==y)
                    assert(side.clear_body(i,Vector2(x,y)))

    print("Overhead path repairs ",repairs,", rooms blocking a straight central crossing ",bends," of 4480")
    assert(bends>1120 and repairs<224)
    print("Fallbacks across 4480 chambers: ",fallbacks)
    assert(fallbacks<224) # Under 5% of the fixed corpus.
    assert(orders.size()==6)
    print("PASS scenery support and doorway clearance across 10240 room views")

func tutorial_checks():
    for top in [false,true]:
        scene.start(4826,top)
        g=scene.game
        scene.begin_intro()
        assert(scene.intro_action()=="move")
        await snap("intro-top" if top else "intro")
        var enemy=g.active[0]
        var start=enemy.pos
        for tick in range(24): await step(Vector2.RIGHT)
        assert(scene.intro_action()==("dash" if top else "jump") and enemy.pos==start)
        await snap("intro-dash" if top else "intro-jump")
        press(KEY_SHIFT if top else KEY_SPACE)
        for tick in range(22): await step()
        assert(scene.intro_action()=="attack" and enemy.pos==start)
        await snap("intro-strike")
        press(KEY_J)
        await step()
        assert(not scene.intro and not g.practicing and scene.intro_action()=="")
        press(KEY_P)
        press(KEY_F6)
        assert(scene.intro and not g.practicing and g.mode=="play" and g.top==top)
        press(KEY_P)
        press(KEY_F6)
        assert(not scene.intro and g.mode=="play" and g.top==top)
        var to=g.cave.path[1]
        g.pos=g.cave.doors[0][to]
        assert(scene.interaction().is_empty())
        for f in g.active: f.hp=0
        assert(scene.interaction()[0]=="door")
        g.cave.locks[to]=1
        assert(scene.interaction().is_empty())
        g.forms.append(1)
        assert(scene.interaction()[0]=="form")
        g.form=1
        assert(scene.interaction()[0]=="door")
        g.enter_room(Cavern.BOSS)
        assert(scene.interaction().is_empty())
        var boss=g.active[0]
        boss.state="windup"
        boss.pattern="Pulse"
        boss.wind=1.4
        boss.clock=1.2
        assert(scene.interaction()[0]==("dash" if top else "jump"))
        g.cleared=true
        g.pos=g.cave.gate
        assert(scene.interaction()[0]=="door")
    print("PASS guided intro, replay, skip, open and sealed doors, boss and gate cues")

func checks():
    scene.start(4826,false)
    g=scene.game
    press(KEY_X)
    press(KEY_1)
    assert(g.mode=="forge" and g.gear==[0])
    press(KEY_X)
    press(KEY_E)
    assert(g.form==0)
    press(KEY_P)
    scene.advance(Vector2.RIGHT,true,.1)
    assert(g.elapsed==0)
    press(KEY_P)
    await fight()
    var bag=g.bag.duplicate()
    await walk(g.cave.shrines[0][0])
    press(KEY_ENTER)
    assert(g.top and g.room_clear() and g.bag==bag)
    for i in range(70): await step()
    press(KEY_ENTER)
    assert(not g.top and g.room_clear())
    await travel_to(g.cave.path[1])
    for i in range(2600):
        await step(Vector2(signf(g.active[0].pos.x-g.pos.x),0))
        if g.mode=="lost": break
        if i==0: press(KEY_J)
    assert(g.mode=="lost")
    press(KEY_R)
    assert(scene.game.world_seed==4826 and scene.game.hp==6)

func rank_checks():
    # Preserve the old rank table for saves made before body XP.
    for top in [false,true]:
        scene.start(4826,top)
        g=scene.game
        g.skills.training=[]
        var room=g.cave.path[1]
        g.level=9
        g.enter_room(room)
        var ranks=[]
        for f in g.active: ranks.append(f.rank)
        assert(ranks.count(2)==1 and ranks.count(1)==2)
        g.level=30
        g.pos=g.cave.shrines[room][0]
        g.shift_at(0)
        assert(g.top!=top)
        for f in g.active: assert(f.rank==ranks[f.slot])
        g.enter_room(0)
        g.enter_room(room)
        for f in g.active: assert(f.rank==ranks[f.slot])
        g.enter_room(Cavern.BOSS)
        assert(g.active[0].rank==0)
    for expected in [[1,3,0],[3,2,0],[6,1,0],[9,0,1],[15,0,2],[21,0,3]]:
        scene.start(4826,false)
        g=scene.game
        g.skills.training=[]
        g.level=expected[0]
        g.enter_room(g.cave.path[1])
        var ranks=[]
        for f in g.active: ranks.append(f.rank)
        assert(ranks.count(0)==expected[1])
        assert(ranks.count(2)==expected[2])
    var foe=g.active[0]
    for pattern in ["Rush","Bolt","Slam","Fan"]:
        foe.pattern=pattern
        var previous=INF
        var gap=INF
        for rank in range(3):
            foe.rank=rank
            var wind=g.Combat.windup(foe,3)
            assert(wind>=.42 and wind<previous)
            previous=wind
            foe.state="strike"
            foe.clock=.38
            g.awake=true
            g.monster(foe,1.0/60)
            assert(foe.cool<gap and foe.cool>0)
            gap=foe.cool
    print("PASS level-based enemy ranks, faster tells and recovery, persistent packs and unchanged bosses")

func combat_rules():
    scene.start(4826,false)
    g=scene.game
    var hidden=g.active[0]
    hidden.state="burrow"
    hidden.clock=g.Travel.RUMBLE
    assert(not scene.nearest_foe() and not g.room_clear())
    hidden.clock=g.Travel.RISE
    assert(scene.nearest_foe()==hidden)
    for kind in [1,2,3]:
        assert(g.Combat.damage(4,g.Combat.RESISTS[kind],kind)==2)
        assert(g.Combat.damage(4,g.Combat.WEAK[kind],kind)==6)
        assert(g.Combat.damage(4,0,kind)==4)
    scene.start(4826,false)
    g=scene.game
    g.depth=3
    g.load_floor()
    var duo=g.cave.path[3]
    g.enter_room(duo)
    var a=g.active[0]
    var b=g.active[1]
    assert(a.kind==g.Combat.RESISTS[b.kind] or a.kind==g.Combat.WEAK[b.kind])
    var expected=g.Combat.damage(2,a.kind,b.kind)
    g.bolts.append({pos=b.pos,vel=Vector2.ZERO,owner=a,kind=a.kind,power=2,ttl=1.0})
    await step()
    assert(b.hp==b.max_hp-expected and a.hp==a.max_hp)
    # Previewing a row must use the same damage and projectile rules as a swing.
    for i in range(4):
        assert(g.weapon_power(i)==[2,2,4,2][i])
        assert(g.fires_shot(i)==(i==3))
    g.form=3
    assert(g.attack_type(0)==3 and g.fires_shot(1))
    g.form=0
    # Equip changes, the forge and a shrine shift must not give a free second attack.
    g.bag=[0,1,1,1]
    press(KEY_X)
    press(KEY_2)
    await step(Vector2.ZERO,true)
    var original=g.cooldown
    assert(original>1)
    var remaining=g.bag.duplicate()
    press(KEY_X)
    press(KEY_Q)
    assert(g.mode=="play" and g.weapon==0 and g.bag==remaining and g.cooldown==original)
    press(KEY_X)
    press(KEY_2)
    g.pos=g.cave.shrines[duo][0]
    g.strike=-1
    g.bolts.clear()
    press(KEY_ENTER)
    assert(g.top and g.cooldown==original)
    for i in range(40): await step(Vector2.ZERO,true)
    assert(g.strike<0 and g.cooldown>0)
    for depth in range(1,4):
        scene.start(4826,false)
        g=scene.game
        g.depth=depth
        g.load_floor()
        g.enter_room(Cavern.BOSS)
        var boss=g.active[0]
        g.hit(boss,100,0)
        assert(boss.hp==boss.max_hp)
        # Attacking without performing the taught action can never win.
        for tick in range(1400):
            await step(Vector2.RIGHT,true)
            if g.mode=="lost": break
        assert(g.mode=="lost" and boss.hp==boss.max_hp)
        press(KEY_ENTER)
        assert(g.mode=="play" and g.hp==g.max_hp and g.active[0].turn==0)
        assert(g.checkpoint==Cavern.BOSS and g.active[0].hp==boss.max_hp)
    var patterns={}
    for j in range(16):
        var chain=g.Combat.sequence(g.active[0],3,g.rng)
        assert(chain.back()==g.Combat.TRIAL[g.cave.boss_kind] and chain.size()==(1 if j==0 else 6))
        patterns[str(chain)]=true
        g.active[0].turn+=1
        g.active[0].hp=1
    assert(patterns.size()>4)

func flight_checks():
    assert(scene.art.flight.get_size()==Vector2(1024,1728))
    for top in [false,true]:
        scene.start(4826,top)
        g=scene.game
        var start=g.pos
        var enemy=g.active.front()
        var home=enemy.pos
        for tick in range(40):
            scene.remember_tick()
            g.elapsed=(tick+1)/60.0
            g.pos.x+=2
            enemy.pos.x-=1
            for frame in range(96):
                var sample=frame*60.0/144.0
                if floori(sample)!=tick: continue
                scene.sample_frame(sample-tick)
                assert(scene.flight_frame(scene.visual_time)==frame)
                assert(is_equal_approx(scene.visual_pos.x,start.x+2*sample))
                assert(is_equal_approx(scene.display_position(enemy).x,home.x-sample))
        assert(scene.flight_frame(g.elapsed)==0)
        g.hit_pause=.05
        scene.sample_frame(.1)
        assert(scene.visual_pos==g.pos)
        g.enter_room(Cavern.BOSS)
        scene.sample_frame(0)
        assert(scene.visual_pos==g.pos and scene.origin==scene.cam.round())
    print("PASS 144 Hz wingbeat, actor interpolation, hit stop and camera reset")

func scenery_checks():
    assert(scene.art.fragments.get_size()==Vector2(348,1280))
    # The tile starts five pixels above the collision plane. Check the art
    # itself so a new atlas or anchor cannot silently reintroduce hanging gaps.
    var tiles=scene.art.tiles.get_image()
    for x in range(64):
        for row in [scene.scenery.ROOT,scene.scenery.HOOK]:
            assert(tiles.get_pixel(x,64+5+row).a>.9)
        assert(tiles.get_pixel(x,5+scene.scenery.ROOT).a>.9)
    var used={}
    for top in [false,true]:
        scene.start(4826,top)
        g=scene.game
        var density={}
        var main_art=[]
        for room in range(1,Cavern.BOSS):
            g.enter_room(room)
            var first=scene.scenery.pieces.duplicate(true)
            var landmarks=scene.scenery.landmarks.duplicate(true)
            var spring=scene.scenery.spring
            if not landmarks.is_empty():
                assert(landmarks[0].key not in main_art)
                main_art.append(landmarks[0].key)
            scene.fx.update(g,scene.cam,g.pos,0.0)
            var rng_state=g.rng.state
            density[g.cave.profile[room]]=first.size()
            assert(first.size()>=6)
            if g.cave.profile[room] in [Cavern.CASCADE,Cavern.THICKET]: assert(first.size()>=24)
            for piece in first:
                assert(piece.id>=0 and piece.id<16)
                used[piece.id]=true
            g.enter_room(0)
            assert(first!=scene.scenery.pieces)
            g.enter_room(room)
            assert(first==scene.scenery.pieces and g.rng.state==rng_state)
            assert(landmarks==scene.scenery.landmarks and spring==scene.scenery.spring)
        assert(density[Cavern.THICKET]>density[Cavern.OPEN])
    for id in range(16):
        assert(used.has(id)==(id!=9)) # No decorative door arches.
    print("PASS persistent modular scenery in both views")

func animation_checks():
    assert(scene.get_window().content_scale_size==Vector2i(640,360))
    var cells={}
    for row in 9:
        for j in 144:
            var cell=scene.effect_cell(row,j/24.0)
            assert(not cells.has(cell) and Rect2(Vector2.ZERO,scene.art.effects.get_size()).encloses(cell))
            cells[cell]=true
    for weapon in 7:
        if weapon in [0,4]: cells.clear()
        var texture=scene.art.swings if weapon<4 else scene.art.pairs
        for clip in (3 if weapon==1 else 2):
            for j in 72:
                var cell=scene.swing_cell(weapon,j/12.0,clip==1,clip==2)
                assert(not cells.has(cell) and Rect2(Vector2.ZERO,texture.get_size()).encloses(cell))
                cells[cell]=true
    for i in range(scene.cast.size()):
        var actions=scene.cast[i].actions
        assert(actions.run.frames==72 and actions.idle.frames==144)
        assert(actions.strike.frames==6 and actions.strike.poses==72 and actions.strike.fps==16)
        assert(actions.strike.events.hit_start==2 and actions.strike.events.hit_end==4)
        if i>0: assert(actions.windup.frames==6 and not actions.windup.loop)
        if i>0: assert(actions.stagger.loop)
        if i in [0,2]: assert(actions.guard.frames==6)
        if i==1: assert(actions.dive.frames==6 and actions.dive.poses==72)
    for top in [false,true]:
        scene.start(4826,top)
        g=scene.game
        g.enter_room(Cavern.BOSS)
        var room=g.cave.rooms[Cavern.BOSS]
        var screen=Rect2(scene.target_camera(),Cavern.VIEW)
        assert(screen.has_point(g.pos) and screen.has_point(g.cave.gate))
        assert(is_equal_approx(screen.get_center().x,room.get_center().x))
        var boss=g.active.back()
        boss.pattern="Pulse"
        if top: g.dash_window=.2
        else: g.pos.y-=50
        g.release(boss)
        assert(boss.state=="open" and g.flashes.size()==1)
        g.hit_pause=.1
        g.step(Vector2.ZERO,false,.05)
        assert(g.flashes[0].age==0)
        g.enter_room(0)
        assert(g.flashes.is_empty())
    print("PASS widescreen cameras, animation packs, counter effects and room reset")

func run():
    render=DisplayServer.get_name()!="headless"
    scene=load("res://game/mosslight.tscn").instantiate()
    scene.direct=true
    scene.intro_file=""
    root.add_child(scene)
    scene.set_physics_process(false)
    scene.pad.select(-1)
    scene.score.muted=true  # Route playback advances many seconds per rendered frame.
    await physics_frame
    DirAccess.make_dir_recursive_absolute(out+"movie")
    flight_checks()
    animation_checks()
    scenery_checks()
    geometry()
    await chamber_checks()
    await bank_checks()
    shrine_checks()
    map_checks()
    await passage_checks()
    await tutorial_checks()
    await checks()
    rank_checks()
    await combat_rules()
    movie="movie" in OS.get_cmdline_user_args()
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--glyphs="): override_layout=true
    if render: root.size=Vector2i(640,360)
    await full_run(false)
    await full_run(true)
    if failed:
        quit(1)
        return
    print("PASS Mosslight routes, all guardian phases, retries, resistances, cooldowns, fusion and 320 paired layouts. Frames ",frames)
    scene.score.silence()
    scene.queue_free()
    await process_frame
    await process_frame
    quit()
