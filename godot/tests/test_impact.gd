extends SceneTree

const DT=1.0/60
var view
var out=ProjectSettings.globalize_path("res://../work/hit/")

func _initialize(): call_deferred("run")

func snap(id):
    if DisplayServer.get_name()=="headless": return
    view.queue_redraw()
    await process_frame
    await RenderingServer.frame_post_draw
    assert(root.get_texture().get_image().save_png(out+id+".png")==OK)

func tick(count):
    for i in range(count): view.advance(Vector2.ZERO,false,DT)

func check_contact(top):
    view.start(4826,top)
    var g=view.game
    var f=g.active[0]
    g.pos=f.pos-Vector2(29,0)
    var start=g.pos
    var hp=f.hp
    view.command(KEY_J)
    for i in range(24):
        tick(1)
        if f.hp<hp: break
    assert(f.hp<hp and f.recoil.x>0 and g.recoil.x<0 and g.sparks.size()==1)
    var contact=f.pos
    var prefix="top" if top else "side"
    await snap(prefix+"-contact")
    tick(2)
    assert(f.pos==contact and g.pos==start)
    tick(5)
    assert(f.pos.x>contact.x and g.pos.x<start.x)
    await snap(prefix+"-recoil")
    tick(12)
    assert(g.sparks.is_empty())
    g.enter_room(0)
    assert(g.recoil==Vector2.ZERO and g.hit_pause==0)
    var direction=Vector2.DOWN if top else Vector2.LEFT
    g.guard=.1
    g.damage(1,1,direction)
    assert(g.hp==g.max_hp and g.recoil==Vector2.ZERO)
    g.guard=0
    g.damage(1,1,direction)
    var push=g.recoil.length()
    start=g.pos
    g.damage(3,1,-direction)
    assert(g.hp==g.max_hp-1 and g.recoil.dot(direction)>0)
    tick(3)
    assert(g.pos==start)
    tick(4)
    assert((g.pos-start).dot(direction)>6)
    await snap(prefix+"-hurt")
    tick(35)
    if top: assert(g.cave.walkable(0,g.pos))
    else: assert(g.ground)
    g.enter_room(0)
    g.form=2
    g.damage(1,1,direction)
    assert(g.recoil.length()<push)

func check_overlap(top):
    view.start(4826,top)
    var g=view.game
    var f=g.active[0]
    var away=Vector2.UP if top else Vector2.LEFT
    var start=f.pos+away*8
    g.pos=start
    g.awake=true
    g.practicing=true
    tick(1)
    g.practicing=false
    g.guard=.1
    tick(1)
    assert(g.hp==g.max_hp and f.flash>0 and f.recoil.dot(away)<0)
    # The deflected enemy cannot hurt us on the following tick.
    g.guard=0
    tick(1)
    assert(g.hp==g.max_hp)
    # Stage a fresh unguarded approach after the contact flash.
    f.flash=0
    f.recoil=Vector2.ZERO
    f.pos=start-away*8
    tick(1)
    assert(g.hp==g.max_hp-1 and g.recoil.dot(away)>0 and f.recoil.dot(away)<0)
    for i in range(8): view.advance(-away,false,DT)
    assert((g.pos-start).dot(away)>9 and g.hp==g.max_hp-1)
    if not top: assert(not g.ground and g.speed.y<0)
    # An enemy at the far end must stay there until approached.
    var far_room=1
    for room in range(2,g.Cavern.BOSS):
        if g.cave.rooms[room].size.x>g.cave.rooms[far_room].size.x: far_room=room
    g.enter_room(far_room)
    f=g.active.back()
    g.awake=true
    tick(6)
    assert(f.pos==f.home)
    if not top: assert(f.pos.x>800)
    g.enter_room(g.Cavern.BOSS)
    var boss=g.active[0]
    g.awake=true
    g.pos=boss.pos
    g.expose(boss)
    var hp=g.hp
    tick(1)
    assert(g.hp==hp and g.recoil==Vector2.ZERO)

func check_dash_contact(top):
    view.start(4826,top)
    var g=view.game
    var f=g.active[0]
    g.pos=f.pos-Vector2.RIGHT*28
    f.cool=10
    g.action(KEY_SHIFT)
    g.step(Vector2.RIGHT,false,DT,false,true)
    assert(g.dash>0 and g.dodge_time>0)
    g.damage(3,0,Vector2.LEFT,"Bolt")
    assert(g.hp==g.max_hp and g.stagger==0)
    for i in 5:
        g.step(Vector2.RIGHT,false,DT,false,true)
        if g.stagger>0: break
    assert(g.hp==g.max_hp-2 and g.last_hit.begins_with("Dash impact"))
    assert(g.dash==0 and g.dodge_time==0 and g.dash_window==0 and g.pos.x<f.pos.x)
    var at=g.pos
    g.action(KEY_J)
    for i in 5:
        assert(g.stagger>0)
        g.action(KEY_L)
        g.action(KEY_X)
        g.step(Vector2.RIGHT,true,DT,false,true)
        assert(g.guard==0 and g.mode=="play" and g.strike<0 and not g.sprinting)
        if i<3: assert(g.pos==at)
        else: assert(g.pos.x<at.x and not g.moving)
    assert(g.stagger==0)
    g.step(Vector2.RIGHT,false,DT,false,true)
    assert(g.moving and g.strike>=0 and not g.sprinting)
    f.pos=g.pos
    g.body_contact(f)
    assert(g.hp==g.max_hp-2)
    for sprint in [false,true]:
        g.enter_room(0)
        g.hp=g.max_hp
        g.awake=true
        g.pos=f.pos
        f.elite=not sprint
        g.sprinting=sprint
        if top:
            g.hop=g.HOP_TIME*.5
            g.body_contact(f)
            assert(g.hp==g.max_hp)
            g.hop=0
        g.body_contact(f)
        assert(g.hp==g.max_hp-2 and g.stagger>0 and not g.sprinting)
    # Guard the front of a charge, then let the body pass after guard expires.
    g.enter_room(0)
    g.hp=g.max_hp
    g.awake=true
    g.pos=f.pos-Vector2.RIGHT*18
    f.combo=["Rush"]
    g.start_tell(f)
    g.release(f)
    g.guard=.02
    g.step(Vector2.ZERO,false,DT)
    assert(g.blocked_hit)
    g.guard=0
    for i in 5: g.step(Vector2.ZERO,false,DT)
    assert(g.hp==g.max_hp and g.stagger==0)
    print("PASS dash collisions, parried rush and five-tick stagger, overhead ",top)

func check_deaths(top):
    view.start(4826,top)
    var g=view.game
    assert(view.art.fall.get_size()==Vector2(3584,3520))
    assert(view.art.grotto.get_size()==Vector2(448,224))
    for room in range(8):
        assert(view.landmark_variant(4826,1,room,false)!=view.landmark_variant(4826,1,room,true))
    var f=g.active[0]
    var xp=g.xp
    f.hp=1
    g.hit(f,100,1,Vector2.RIGHT)
    g.hit(f,100,1,Vector2.RIGHT)
    assert(g.deaths.size()==1 and g.xp==xp+1 and g.room_clear())
    assert(g.deaths[0].sprite==f.sprite and g.deaths[0].skin==f.skin)
    tick(10)
    assert(g.deaths.size()==1)
    tick(32)
    assert(g.deaths.is_empty())
    var score=view.score
    assert(score.themes.size()==6)
    for player in score.themes.values():
        assert(player.stream.loop and player.stream.get_length()>60)
    for depth in range(1,4):
        g.depth=depth
        g.load_floor()
        g.enter_room(1)
        var floor_theme=score.FLOORS[depth-1]
        assert(score.theme_for(g)==floor_theme)
        g.enter_room(g.Cavern.BOSS)
        assert(score.theme_for(g)==g.BOSSES[g.cave.boss_kind].to_lower().trim_prefix("queen "))
        var boss=g.active[0]
        for phase in range(boss.stages):
            g.expose(boss)
            g.hit(boss,500,1,Vector2.RIGHT)
            assert(g.deaths.size()==int(phase==boss.stages-1))
        assert(g.cleared and g.deaths[0].boss and g.form==boss.kind)
        assert(score.theme_for(g)==floor_theme)
        g.enter_room(0)
        assert(g.deaths.is_empty())

func check_shield_feedback():
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        g.enter_room(g.Cavern.BOSS)
        var boss=g.active[0]
        var original=boss.hp
        g.hit(boss,2,0)
        assert(boss.hp==original and boss.feedback.is_empty() and boss.feedback_time>0)
        g.expose(boss)
        assert(boss.feedback_time==0 and g.timeout==0 and boss.stun>0)
        for attack in [g.Combat.WEAK[boss.kind],g.Combat.RESISTS[boss.kind],0]:
            var before=boss.hp
            g.hit(boss,2,attack)
            assert(boss.feedback==str(before-boss.hp))
            assert(boss.effectiveness==signi(before-boss.hp-2))
        assert(boss.stun>0 and boss.clock==0)
    print("PASS shield pulse, break and damage modifiers in both views")

func check_boss_prompts():
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        g.enter_room(g.Cavern.BOSS)
        var boss=g.active[0]
        for pattern in ["Rush","Bolt","Fan","Volley","Brand","Crown","Flare","Slam","Fault","Bloom","Kiln","Rime","Pulse"]:
            boss.combo=[pattern]
            g.start_tell(boss)
            if pattern in ["Pulse","Bloom"]:
                assert(view.boss_button(boss)=="")
            boss.clock=boss.wind-.24
            var button=view.boss_button(boss)
            var expected={"Pulse":"dash" if top else "jump","Rime":"dash","Fault":"attack","Bloom":"parry","Kiln":"attack"}
            assert(button==expected.get(pattern,""),pattern)
            var text=view.boss_hint(boss,button)
            assert(not text.is_empty())
            if button: assert(view.interaction()==[button,null])
            for layout in ["auto","ps","xbox"]:
                view.pad.preference=layout
                assert(view.label_width(view.label_parts(text))+66<view.touch.SIZE.x)
            view.pad.preference="auto"
        boss.pattern="Fault"
        g.forms.append(1)
        assert(view.boss_button(boss)=="form")
        g.form=1
        g.pos=boss.pos-Vector2(50,0)
        assert(view.boss_button(boss)=="skill")
        boss.pattern="Bloom"
        g.forms.append(2)
        assert(view.boss_button(boss)=="form")
        g.form=2
        assert(view.boss_button(boss)=="parry")
        g.expose(boss)
        assert(view.boss_button(boss)=="")
    print("PASS timed boss hints and counter inputs in both views")

func check_trajectories():
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        g.enter_room(g.Cavern.BOSS)
        g.awake=true
        var boss=g.active[0]
        for depth in [1,5]:
            g.depth=depth
            boss.pos=boss.home
            boss.combo=["Fan" if depth==1 else "Volley","Rush"]
            g.start_tell(boss)
            var ends=[]
            for angle in g.Combat.bolt_angles(boss.pattern):
                ends.append(view.fx.bolt_end(g,boss,boss.aim.rotated(angle)))
            g.release(boss)
            # Step each ray to the last live sample, away from the player.
            g.pos=Vector2(-1000,0)
            var shots=g.bolts.duplicate()
            assert(shots.size()==(3 if depth==1 else 5))
            for i in range(shots.size()):
                var b=shots[i]
                g.bolts=[b]
                var last=b.pos
                for tick in range(150):
                    last=b.pos
                    g.effects(DT)
                    if g.bolts.is_empty(): break
                assert(last.distance_to(ends[i])<.01)
            g.pos=boss.pos+Vector2(130,65 if top else 0)
            g.start_tell(boss)
            var end=view.fx.rush_end(g,boss)
            g.release(boss)
            # Contact is checked before movement, including the last tick.
            var last=boss.pos
            while boss.clock+DT<g.Combat.RUSH_DURATION:
                last=boss.pos
                g.monster(boss,DT)
            assert(last.distance_to(end)<.01)
            g.pos=g.cave.spawn(g.checkpoint)
    print("PASS guardian warning endpoints match strikes in both views")

func check_boss_damage():
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        g.enter_room(g.Cavern.BOSS)
        var f=g.active[0]
        g.awake=true
        g.pos=f.pos
        for state in ["idle","windup","strike","open"]:
            f.state=state
            g.body_contact(f)
            assert(g.hp==g.max_hp and g.last_hit.is_empty())
        for pattern in ["Fault","Kiln"]:
            for offset in [1,0]:
                g.pos=f.pos-Vector2.RIGHT*(g.Combat.BURST_RADIUS[pattern]+offset)
                f.combo=[pattern]
                g.start_tell(f)
                g.release(f)
                assert(f.stun==0)
                if offset: assert(g.hp==g.max_hp and g.last_hit.is_empty())
                else: assert(g.hp==g.max_hp-3 and g.last_hit.begins_with(pattern))
                g.enter_room(g.Cavern.BOSS)
                g.hp=g.max_hp
            g.pos=f.pos
            g.invincible=.1
            g.release(f)
            assert(g.hp==g.max_hp and g.invincible>0 and f.stun==0)
        for pattern in ["Bolt","Fan","Volley","Rush","Slam"]:
            f.pattern=pattern
            for health in [f.max_hp,1]:
                f.hp=health
                assert(g.Combat.windup(f,5)>=.65)
        for pattern in ["Bloom","Pulse"]:
            if pattern=="Pulse" and not top: continue
            g.enter_room(g.Cavern.BOSS)
            f.combo=[pattern]
            g.start_tell(f)
            f.clock=f.wind-.5
            g.action(KEY_L if pattern=="Bloom" else KEY_SHIFT)
            for tick in 32: g.step(Vector2.ZERO,false,DT)
            assert(f.state=="open" and g.hp==g.max_hp)
            f.stun=0
            g.ability_cd=0
        # A late projectile still names the attack that launched it.
        g.enter_room(g.Cavern.BOSS)
        f.hp=f.max_hp
        f.combo=["Volley"]
        g.start_tell(f)
        g.release(f)
        f.pattern="Rush"
        g.hp=1
        g.pos=f.pos-Vector2(6,0)
        g.effects(DT)
        assert(g.mode=="lost" and g.last_hit.begins_with("Volley"))
    print("PASS safe guardian contact, bounded shield attacks, dodge protection and hit attribution")

func check_phases():
    for top in [false,true]:
        view.start(4826,top)
        var g=view.game
        for depth in range(1,6):
            g.depth=depth
            g.load_floor()
            g.enter_room(g.Cavern.BOSS)
            var boss=g.active[0]
            assert(boss.stages==[2,2,3,3,4][depth-1])
            var counter=g.Combat.TRIAL[boss.guardian]
            assert(g.Combat.sequence(boss,depth,g.rng)==[counter])
            boss.turn=1
            for phase in range(1,boss.stages+1):
                assert(g.Combat.phase(boss)==phase and not g.cleared)
                var seen={}
                for i in 24:
                    var moves=g.Combat.sequence(boss,depth,g.rng)
                    assert(moves.pop_back()==counter)
                    var heavy=0
                    for j in moves.size():
                        if j: assert(moves[j]!=moves[j-1])
                        if moves[j] in g.Combat.BLASTS or moves[j]=="Volley": heavy+=1
                    assert((heavy>0)==(phase>1) and ("Flare" in moves)==(phase==4))
                    seen[str(moves)]=true
                assert(seen.size()>1)
                g.expose(boss)
                g.hit(boss,999,0)
                if phase==4:
                    assert(boss.has("heart") and boss.state=="awakening" and not g.cleared)
                    break
                assert(boss.hp==boss.max_hp*(boss.stages-phase)/boss.stages)
                if boss.hp>0:
                    assert(boss.stun==0 and boss.combo.is_empty())
                    g.hit(boss,999,0)
                    assert(g.Combat.phase(boss)==phase+1)
        g.form=0 # Measure the blast without affinity or Ironhorn armor.
        for distance in [0,36,37,87,88,136,137]:
            var boss=g.cave.foes.back()
            boss.hp=1
            boss.stun=0
            boss.combo=["Flare"]
            g.hp=10
            g.invincible=0
            g.pos=Vector2(80,128 if top else g.Cavern.FLOOR_Y)
            g.start_tell(boss)
            g.pos.x+=distance
            g.release(boss)
            assert(boss.stun==0 and g.hp==(7 if distance in [0,36,88,136] else 10))
    print("PASS phase gates, randomized heavy attacks and final Flare safe zones")

func check_dive():
    for top in [false,true]:
        for form in range(4):
            view.start(4826,top)
            var g=view.game
            g.form=form
            var f=g.active[0]
            f.pos=g.pos+Vector2(12 if form==1 else 32,0)
            f.hp=12
            f.cool=10
            if form==1: g.kick=.15
            g.action(KEY_SHIFT)
            g.action(KEY_J)
            g.step(Vector2.RIGHT,true,DT,false,true)
            if form!=1:
                assert(g.dive==0 and g.strike>=0 and g.dash>0 and g.guard==0)
                continue
            assert(g.dive>0 and g.dash==0 and g.strike<0 and g.attack_buffer==0 and g.dash_buffer==0)
            assert(g.speed.x==405)
            var hp=12-g.Combat.damage(2+int(top and f.kind==1),1,f.kind)
            assert(f.hp==hp)
            for i in range(5):
                f.pos=g.pos+Vector2(8,0)
                g.step(Vector2.RIGHT,true,DT,false,true)
                assert(f.hp==hp)
            for foe in g.active: foe.hp=0
            for i in range(68): g.step(Vector2.RIGHT,true,DT,false,true)
            assert(g.dive==0 and g.ability_cd==0 and g.sprinting)
    view.start(4826,false)
    var bat=view.game
    bat.form=1
    bat.pos.y-=40
    bat.ground=false
    bat.action(KEY_SHIFT)
    bat.action(KEY_J)
    bat.step(Vector2.DOWN,true,DT,false,true)
    assert(bat.pogoing() and bat.dive==0)
    print("PASS bat-only dash attack, single Wing hit, held combo and downward cut priority")

func check_parry():
    for top in [false,true]:
        for form in range(4):
            view.start(4826,top)
            var g=view.game
            var enemy=g.active[0]
            g.form=form
            g.action(KEY_L)
            assert(g.guard>0 and g.form==form and g.dive==0)
            var shot={owner=enemy,pos=g.pos,vel=Vector2.LEFT*100,power=1,kind=1,ttl=.6}
            g.bolts.append(shot)
            tick(1)
            assert(g.hp==g.max_hp and shot.owner==null and shot.vel.x>0)
            tick(30)
            g.action(KEY_L)
            assert(g.guard==0 and g.ability_cd>0)

func check_audio():
    var score=view.score
    for name in score.LEVELS:
        var player=score.effects[name]
        assert(player.stream!=null and player.stream.get_length()>.1)
    view.start(4826,false)
    var g=view.game
    view.command(KEY_SPACE)
    tick(1)
    assert(score.effects.leap.playing)
    tick(50)
    assert(g.ground and score.effects.land.playing)
    view.start(4826,false)
    g=view.game
    g.weapon=3
    view.command(KEY_J)
    tick(1)
    assert(score.effects.wand.playing)
    tick(12)
    assert(score.effects.magic.playing)
    for kind in [1,2,3]:
        view.start(4826,true)
        g=view.game
        var f=g.active[0]
        f.kind=kind
        f.native=-1
        f.sprite=kind
        f.scale=.8
        g.start_tell(f)
        var voice=score.effects[score.active.back()]
        assert(voice.stream==score.samples["call%d"%(24+kind)])
        assert(voice.playing and voice.pitch_scale>1)
        f.scale=1.8
        g.start_tell(f)
        voice=score.effects[score.active.back()]
        assert(voice.playing and voice.pitch_scale<1)
        for pattern in ["Rush","Slam","Fan","Bolt"]:
            f.pattern=pattern
            g.release(f)
            var strike=score.effects[score.active.back()]
            assert(strike.playing and strike.stream==score.effects[pattern.to_lower()].stream)
    view.command(KEY_M)
    g.start_tell(g.active[0])
    assert(score.active.is_empty() and not score.effects.cap.playing)
    view.command(KEY_M)

func run():
    DirAccess.make_dir_recursive_absolute(out)
    view=load("res://game/mosslight.tscn").instantiate()
    view.direct=true
    view.intro_file=""
    root.add_child(view)
    view.set_physics_process(false)
    view.pad.select(-1)
    root.size=Vector2i(640,360)
    await process_frame
    check_audio()
    preload("res://tests/check_soundscape.gd").new().run(view)
    check_trajectories()
    check_boss_damage()
    check_phases()
    check_dive()
    check_parry()
    check_shield_feedback()
    check_boss_prompts()
    check_deaths(false)
    check_deaths(true)
    check_overlap(false)
    check_overlap(true)
    check_dash_contact(false)
    check_dash_contact(true)
    await check_contact(false)
    await check_contact(true)
    view.start(4826,false)
    var g=view.game
    var score=view.score
    tick(40)
    assert(score.themes.dewfall.playing and score.themes.dewfall.stream.loop)
    var dest=g.cave.path[1]
    g.pos=g.cave.doors[0][dest]
    view.command(KEY_ENTER)
    assert(view.opening==0 and g.checkpoint==0)
    for foe in g.active: foe.hp=0
    view.command(KEY_ENTER)
    assert(view.opening>0 and g.checkpoint==dest and score.effects.door.playing)
    tick(6)
    await snap("reveal")
    tick(12)
    assert(view.opening==0)
    g.enter_room(g.Cavern.BOSS)
    tick(42)
    var battle=score.themes[score.theme_for(g)]
    assert(battle.playing and not score.themes.dewfall.playing)
    var boss=g.active[0]
    g.pos=boss.pos-Vector2(35,0)
    g.hit(boss,3,1,Vector2.RIGHT,g.Hit.MELEE)
    assert(boss.hp==boss.max_hp and boss.recoil==Vector2.ZERO and g.recoil.x<0)
    await snap("shield")
    g.damage(50,1,Vector2.LEFT)
    var clock=g.elapsed
    assert(g.mode=="lost" and score.effects.loss.playing and not battle.playing)
    tick(8)
    await snap("squash")
    tick(16)
    await snap("burst")
    tick(23)
    await snap("fade")
    tick(27)
    assert(g.elapsed==clock and view.loss_time==view.LOSS_TIME)
    await snap("lost")
    view.command(KEY_ENTER)
    tick(1)
    assert(g.mode=="play" and view.loss_time==0 and not score.effects.loss.playing)
    g.damage(50,1,Vector2.LEFT)
    tick(2)
    view.command(KEY_ENTER)
    assert(g.mode=="play" and g.hp==g.max_hp and view.loss_time==0)
    view.command(KEY_M)
    tick(1)
    for sound in score.effects.values()+score.themes.values(): assert(not sound.playing)
    view.command(KEY_M)
    tick(1)
    assert(battle.playing)
    score.silence()
    OS.delay_msec(200)
    view.queue_free()
    await process_frame
    await process_frame
    print("PASS recoil, guard, shield, hit pause, room reveal, music, loss and instant retry")
    quit()
