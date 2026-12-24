extends SceneTree

const Motion=preload("res://game/motion.gd")
const Regions=preload("res://game/regions.gd")
const Run=preload("res://game/run.gd")
const DT=1.0/60.0

func check_ground_and_defeat():
    # The axolotl drops Wing parts but stays on the ground.
    var g=Run.new([],4826,false)
    g.enter_room(g.cave.path[1])
    var ground=0
    for f in g.active:
        if f.native<0: continue
        assert(f.native==0 and f.kind==1)
        g.awake=true
        # Test grounded motion on the flat entrance bank, away from jumps.
        f.home=g.cave.footing(g.checkpoint,40)
        f.pos=f.home
        g.pos=f.pos+Vector2(140,0)
        f.cool=3.0
        for frame in 30:
            g.monster(f,DT)
            assert(f.pos.y==f.home.y)
        ground+=1
    assert(ground>0)
    # The Bell imp has a walking gait. On level ground it must never
    # enter the airborne pursuit used by the other winged residents.
    var imp=g.active[0].duplicate(true)
    imp.native=Regions.SPECIES.find("Bell imp")
    imp.kind=1
    imp.sprite=1
    imp.home=g.cave.footing(g.checkpoint,40)
    imp.pos=imp.home
    imp.cool=3.0
    g.pos=imp.home+Vector2(140,0)
    for frame in 30:
        g.monster(imp,DT)
        assert(imp.pos.y==imp.home.y and imp.state=="idle")
    assert(imp.pos.x>imp.home.x)
    # Keeping the same lateral facing through a vertical approach prevents
    # a one-frame flip between the final attack and the defeat clip.
    for direction in [Vector2.LEFT,Vector2.RIGHT]:
        var overhead=Run.new([],4826,true)
        var actor=overhead.active[0]
        actor.render_from=actor.pos-direction
        actor.aim=direction
        Motion.track(actor,DT,DT,true)
        actor.render_from=actor.pos+Vector2.DOWN
        actor.aim=Vector2.UP
        Motion.track(actor,DT*2,DT,true)
        var last=Motion.face(actor)
        assert(last==direction.x)
        actor.hp=1
        overhead.hit(actor,2,1,Vector2.RIGHT)
        assert(overhead.deaths[0].face==last)
    print("PASS grounded regional monsters and consistent facing through defeat")

func check_stagger():
    for duration in [3.05,2.55]:
        var seen={}
        var actor={state="open"}
        var last=-1
        var repeated=0
        for tick in range(ceili(duration*144)):
            var t=tick/144.0
            var elapsed=ceilf(t*60)*DT
            actor.clock=elapsed
            actor.stun=duration-elapsed
            var pose=roundi(Motion.sample(actor,t,elapsed))
            repeated=repeated+1 if pose==last else 1
            assert(repeated<=10 and pose>=Motion.STAGGER and pose<Motion.DEATH)
            seen[pose]=true
            last=pose
        assert(seen.size()==30 and last==Motion.DEATH-1)
    print("PASS upright elite recovery at 144 Hz")

func check_knockdown():
    for duration in [3.05,2.55]:
        var actor={state="open",boss=true}
        var last=Motion.FALL_START
        var low={}
        for tick in range(ceili(duration*144)):
            var t=tick/144.0
            var elapsed=ceilf(t*60)*DT
            actor.clock=elapsed
            actor.stun=duration-elapsed
            var pose=floori(Motion.sample(actor,t,elapsed))
            if t<Motion.FALL_TIME:
                assert(pose>=last)
            elif duration-t>Motion.RISE_TIME:
                assert(pose>=Motion.KNEEL and pose<=Motion.PRONE)
                low[pose]=true
                actor.reaction=t
                assert(Motion.sample(actor,t,elapsed)==Motion.PRONE)
                actor.erase("reaction")
            else:
                assert(pose<=last+1)
            last=pose
        assert(low.size()==Motion.PRONE-Motion.KNEEL+1 and last<=Motion.FALL_START+1)
    print("PASS guardian collapse, grounded hits and rise in both vulnerability windows")

func _initialize():
    check_ground_and_defeat()
    check_stagger()
    check_knockdown()
    var m=Motion.new()
    var actor={native=1,boss=false,slot=0,pos=Vector2.ZERO,render_from=Vector2.ZERO,
        aim=Vector2.RIGHT,clock=0.0,state="idle",hp=5,flash=0.0}
    var t=10.0
    # A monster caught against a wall idles even when it is far from its spawn.
    actor.home=Vector2(100,0)
    m.track(actor,t,DT,false)
    for n in 120:
        assert(m.sample(actor,t+n/144.0,t+1)==m.IDLE+n)
    actor.pos.y-=1
    m.track(actor,t+DT,DT,false)
    assert(not actor.walking)
    m.track(actor,t+DT,DT,true)
    assert(actor.walking)
    # No walking in place from knockback. Turn with actual travel, keep the
    # previous facing when moving due north, and face the target for a tell.
    actor.pos=Vector2(-1,0)
    m.track(actor,t+DT,DT,false)
    assert(m.face(actor)==-1 and m.sample(actor,t,t+DT)==m.RUN)
    actor.aim=Vector2.UP
    actor.pos=Vector2(0,-1)
    m.track(actor,t+2*DT,DT,true)
    assert(m.face(actor)==-1)
    var seen={}
    for n in 120:
        var now=t+(n+.5)/144.0
        var frame=m.sample(actor,now,t+ceilf((now-t)*60)*DT)
        assert(frame==m.RUN+n)
        seen[frame]=true
    assert(seen.size()==120)
    assert(m.sample(actor,t+120.5/144.0,t+1)==m.RUN)
    actor.state="windup"
    actor.aim=Vector2.RIGHT
    assert(m.face(actor)==1)
    for duration in [.25,.57,1.2]:
        actor.wind=duration
        actor.clock=duration*.5+DT*.5
        assert(floori(m.sample(actor,t-DT*.5,t)) in [281,282])
        actor.clock=duration
        assert(m.sample(actor,t,t)==m.STRIKE-1)
    actor.state="strike"
    actor.clock=0.0
    assert(m.sample(actor,t,t)==m.STRIKE)
    actor.clock=.38
    assert(m.sample(actor,t,t)==m.STAGGER-1)
    actor.state="idle"
    actor.flash=.12
    m.track(actor,t+1,DT,false)
    assert(not actor.walking and m.sample(actor,t+1,t+1)==m.STAGGER)
    actor.flash=.10
    m.track(actor,t+1+DT,DT,false)
    assert(m.sample(actor,t+1+DT,t+1+DT)>m.STAGGER)
    assert(m.death(0)==m.DEATH and m.death(.86)==m.END-1 and m.death(1)==m.END-1)
    var cells={}
    for i in m.END:
        var rect=m.cell(i)
        assert(not cells.has(rect.position))
        cells[rect.position]=true
        assert(rect.size==Vector2(112,112) and Rect2(0,0,2688,2240).encloses(rect))
    assert(cells.size()==480)
    # Only the current species is retained. Guardians own their art even
    # when the first three fights shuffle into different floors.
    var total=Regions.SPECIES.size()+Run.LAST_FLOOR
    assert(total==25)
    var bosses={}
    for stage in range(1,Run.LAST_FLOOR+1):
        var c=Run.Cavern.new(4826,stage,false)
        var boss=c.foes.back()
        assert(boss.native==Regions.GUARDIANS[boss.guardian])
        assert(boss.native>=Regions.SPECIES.size() and boss.native<total)
        assert(not boss.native in bosses)
        bosses[boss.native]=true
    for id in total:
        actor.native=id
        m.enter([{native=-1,hp=1},actor])
        assert(m.resident==id and m.sheet!=null)
        var side=100 if id in bosses else 56
        assert(m.sheet.get_size()==Vector2(side*24,side*20))
        assert(m.cell(479).end==m.sheet.get_size())
        m.select_art(false)
        assert(m.resident==id and m.sheet.get_size()==Vector2(2688,2240))
        assert(m.cell(479).end==m.sheet.get_size())
        m.select_art(true)
        assert(m.resident==id and m.sheet.get_size()==Vector2(side*24,side*20))
        if id in bosses:
            var frames={}
            var pixels=m.sheet.get_image()
            var upright=pixels.get_region(Rect2i(m.cell(m.IDLE))).get_used_rect()
            for i in range(m.KNEEL,m.PRONE+1):
                var low=pixels.get_region(Rect2i(m.cell(i))).get_used_rect()
                assert(absi(low.end.y-79)<=1 and low.size.y<=upright.size.y-8)
            for i in range(m.STAGGER,m.DEATH):
                var tile=pixels.get_region(Rect2i(m.cell(i)))
                assert(not tile.is_invisible())
                frames[hash(tile.get_data())]=true
            assert(frames.size()==30)
        var handle=m.sheet.get_rid()
        m.enter([actor])
        assert(m.sheet.get_rid()==handle)
    m.enter([])
    assert(m.sheet==null and m.resident==-1)
    print("PASS motion for 25 creatures, 480 frames each, 144 Hz travel, attack timing and recoil")
    quit()
