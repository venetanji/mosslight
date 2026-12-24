"""Draw the Mosslight cast directly on the pixel grid and write v1 packs."""
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT = Path("godot/game")
INK = "#110e25"
GOLD = "#ffce68"
WHITE = "#fffdd5"
PALETTES = [
    "3c245c 783ba4 ab58cf f08de7 ffc5ed",
    "612339 a9354a e55c43 ff9951 ffe39a",
    "1c3456 245d89 368cc3 58cde3 bbf9ff",
    "0e4560 087c78 18bd87 64f893 d9ffb5",
]
SPECIES = ["slime", "bat", "beetle", "cap", "moth", "crab", "bud"]

def sprite(kind, skin, face, move, i, phase=None, camp=False, progress=None):
    # Camp poses share the combat drawings but have their own continuous
    # rig. Rasterize each pose at its display size with subpixel coverage.
    smooth = progress is not None
    samples = 16 if camp else 12 if smooth else 1
    size = 64 * samples if camp else 48 * samples
    img = Image.new("RGBA", (size, size))
    pen = ImageDraw.Draw(img)
    a,b,c,d,e = ["#"+v for v in PALETTES[skin].split()]
    walk = move == "run"
    hit = move == "strike"
    charge = move == "windup"
    dazed = move == "stagger"
    brace = move == "guard"
    # Distinct silhouettes at the end of anticipation and the start of recovery.
    load = i if charge else (5,4,3,2,1,0)[i] if hit else 0
    step = (0,1,2,0,-1,-2)[i] if walk else 0
    bob = (0,2,3,2,0,-1)[i] if walk else (0,0,1,1,1,0)[i]
    thrust = (-1,-2,3,4,2,0)[i] if hit else 0
    if hit:
        bob = (-1,-2,1,2,1,0)[i]
    if charge: bob = -load//2 if kind in ("cap","beetle","bud") else load//2
    if dazed: bob = (-3,-3,-2,-1,-2,-3)[i]
    if brace: bob = (-1,-2,-3,-3,-2,-1)[i]
    sway=0
    if phase is not None:
        step=round(2*math.sin(phase)) if walk else 0
        bob=round(1+2*math.sin(phase-.45)) if walk else round(.7-.7*math.cos(phase))
        sway=round((2 if walk else 1)*math.sin(phase-.87))
    if smooth:
        # A looping gait has no repeated endpoint. Combat poses follow
        # the existing six-key attack clock.
        phase = progress * math.tau
        step = 2.3*math.sin(phase) if walk else 0
        sway = (1.9 if walk else 1.25)*math.sin(phase-.87)
        bob = 1-.9*math.cos(phase)
        if walk:
            bob = 1.25-1.25*math.cos(phase*2-.45)
        if hit or charge:
            # The last windup pose is the deepest crouch of a strike.
            t = progress
            pull = t if charge else min(1,t*4)*max(0,1-(t-.25)*4)
            reach = 0 if charge else math.sin(math.pi*max(0,(t-.25)/.75))**1.4
            load = 5*pull
            thrust = -1.45*pull + 3.6*reach
            bob = -1.85*pull + 1.7*reach
            sway = -.8*pull + .9*reach
        if brace:
            lift = math.sin(math.pi*progress)
            bob = -2.8*lift
            sway = 1.5*math.sin(phase)
        if dazed:
            bob = -2+math.sin(phase)
        if kind in ("moth","crab"):
            thrust *= .4
    x, y = 23 + thrust, 39 - bob
    if camp or smooth:
        scale=1
        if camp:
            bob=1.05-.95*math.cos(phase)
            sway=1.55*math.sin(phase-.87)
            y=39-bob
            scale=1.2 if kind in ("crab","bud") else 1.5
        ox,oy=(32,56) if camp else (23,40)
        # Rock the upper silhouette around the contact point. A slight
        # change of width follows the breath, out of phase with the lean.
        lean = .054*math.sin(phase+.38) if smooth else 0
        stretch = .031*math.cos(phase-.47) if smooth else 0
        def point(u,v):
            u+=lean*(40-y-v)+stretch*u
            return (round((ox+(x-23+u)*scale)*samples),
                    round((oy+(y-40+v)*scale)*samples))
        def bounds(l,t,r,h):
            x0,y0=point(l,t)
            x1,y1=point(r+1,h+1)
            return x0,y0,x1-1,y1-1
    else:
        def point(u,v): return x+u,y+v
        def bounds(l,t,r,h): return x+l,y+t,x+r,y+h
    def poly(color, *coords):
        pen.polygon([point(j,k) for j,k in coords], color)
    def box(color,l,t,r,h):
        pen.rectangle(bounds(l,t,r,h),color)
    def oval(color,l,t,r,h):
        pen.ellipse(bounds(l,t,r,h),color)
    def shine(l,t):
        box(WHITE,l,t,l+2,t+1)
        box(WHITE,l-1,t+1,l,t+2)
    def eyes(t, gap=4, angry=False):
        if face=="n": return
        mid=3 if face=="e" else 0
        for s in (-1,1):
            k = mid+s*gap
            if dazed:
                poly(INK,(k-2*s,t+2),(k+2*s,t),(k+2*s,t+3))
            elif (camp or smooth and move=="idle") and kind=="slime":
                # Lower both lids over the glints instead of flashing them off.
                lid=max(0,1-abs(phase-5.1)/.39)
                box(INK,k-1,t+2*lid,k+1,t+4-2*lid)
                if lid<.72: box(WHITE,k,t+1+lid,k+1,t+2)
            elif not smooth and move=="idle" and i==5 and kind=="slime":
                box(INK,k-1,t+2,k+1,t+2)
            else:
                box(INK,k-1,t,k+1,t+4)
                box(WHITE if not angry else GOLD,k,t+1,k+1,t+2)
                if angry:
                    poly(INK,(k-2*s,t+2),(k+2*s,t-1),(k+2*s,t+1))
            if not angry:
                box("#ff9392",k+s*2-1,t+4,k+s*2+1,t+4)
        if hit and (reach>.6 if smooth else i in [2,3]): oval(INK,mid-1,t+3,mid+1,t+5)
    if kind=="slime":
        if camp or smooth and move=="idle": sway=2.0*math.sin(phase-.38)
        w=12-bob*.34 if camp or smooth else 12-bob//2 + int(hit and i in (0,1))
        h=17+bob
        # Rising bubbles, a jelly foot and two leaves on a flexing stem.
        y=39 if camp or smooth else 39-max(0,bob-1)
        x+=sway
        poly(INK,(-4,-h),(-9,-h-6),(-4,-h-6),(0,-h-3),(4,-h-8),(8,-h-8),(6,-h-3),(0,2-h))
        poly("#b9ee4a",(-7,-h-5),(-4,-h-5),(-1,-h-2))
        poly("#4cd269",(0,-h),(4,-h-7),(7,-h-7),(5,-h-4))
        box("#eeff85",4,-h-7,6,-h-7)
        x-=sway
        oval(INK,-w+1,-h,w-1,0)
        oval(INK,-w,-9,w,0)
        box(INK,-w+3,-6,w-3,0)
        oval(a,-w+1,-8,w-1,-1)
        oval(b,-w+2,1-h,w-2,-2)
        oval(c,-w+2,1-h,w-2,-4)
        oval(d,-w+4,1-h,w-3,-6)
        oval(e,-w+5,1-h,3,5-h)
        shine(-6,3-h)
        box(e,-9,8-h,-9,9-h)
        box(e,-7,-3,-5,-3)
        box(c,5,-2,8,-2)
        box(WHITE,6,4-h,7,4-h)
        eyes(7-h,4)
    if kind=="bat":
        if hit: x=23+max(0,min(1,thrust))
        y-=9+bob
        wing=(-10,-5,3,9,2,-6)[i]
        if hit: wing=(-9,-11,7,8,1,-5)[i]
        if charge: wing=(2,-1,-5,-8,-10,-11)[i]
        if dazed: wing=(7,8,9,8,7,6)[i]
        if move=="dive":
            wing=(-9,-5,0,3,5,4)[i]
            y=28
            x=25
        if smooth:
            wing=-8*math.cos(phase)
            if charge: wing=2-12*progress
            if hit: wing=-9*math.cos(phase*1.2)
            if dazed: wing=7+2*math.sin(phase)
            if move=="dive":
                wing=-9+14*math.sin(progress*math.pi*.6)
                y=31+2*math.sin(phase-.6)
                x=25+2*math.sin(progress*math.pi)
        half=wing/2 if smooth else wing//2
        for s in [-1,1]:
            k=21 if face!="e" or s<0 else 16
            if smooth: k=min(k,19)
            def wingpoly(col,*args):
                def bone(u,v):
                    if u>=12:
                        if charge: u-=load
                        if dazed: u-=6
                        if move=="dive": return -u, v+(-4 if s<0 else 4)
                    return u*s,v
                poly(col,*[bone(u,v) for u,v in args])
            wingpoly(INK,(4,-9),(13,-14+wing),(k,-12+wing),(k+1,-6+wing),(k-3,-7+wing),(k-4,1+wing),(k-8,-3+half),(9,3),(4,0))
            wingpoly(b,(5,-8),(13,-13+wing),(k-1,-11+wing),(k,-9+wing),(k-5,-9+wing),(k-5,-2+wing),(k-9,-5+half),(9,0),(6,-2))
            wingpoly(d,(5,-7),(13,-13+wing),(k-1,-11+wing),(13,-11+wing))
            wingpoly(a,(7,-6),(k-5,-9+wing),(k-9,-6+half))
            wingpoly(INK,(s*s,-12),(9,-20),(8,-8))
            wingpoly(c,(3,-12),(8,-18),(7,-8))
            wingpoly("#ff8b98",(4,-12),(7,-16),(6,-10))
        oval(INK,-9,-14,9,1)
        oval(a,-8,-13,8,0)
        oval(c,-7,-13,7,-5)
        oval(d,-4,-13,4,-10)
        if face!="n":
            oval(INK,-6,-10,7,-3)
            mid=2 if face=="e" else 0
            for j in [mid-3,mid+3]:
                box("#ff6858",j-1,-8,j+1,-6)
                box("#ffed86",j,-8,j+1,-7)
                poly(WHITE,(j-1,-4),(j+1,-4),(j,-1))
            if load>1:
                oval(INK,mid-4,-6,mid+4,load-2)
                oval("#fb4858",mid-2,-4,mid+2,load-3)
                for j in (mid-3,mid+3):
                    poly(WHITE,(j-1,-5),(j+1,-5),(j,-2))
            if dazed: box(INK,-6,-7,6,-5)
    if kind=="beetle":
        for j in range(-9,10,6):
            k = j + (step if j%4==1 else -step)
            foot=bob-(max(0,math.cos(phase)*(1 if j%4==1 else -1))*1.3 if smooth and walk else 0)
            box(INK,k-2,-5,k+2,foot)
            box("#ad7161",k-1,min(-3,foot-1),k+1,foot-1)
        if load or brace:
            # Elytra lift independently above the head. Horn drops into line.
            lift=load*2 if not brace else 10*lift if smooth else (2,5,9,10,7,3)[i]
            for side in [-1,1]:
                tip=side*13
                poly(INK,(0,-8),(tip,-6),(tip,-16-lift),(side*4,-19-lift))
                poly(d,(side*3,-11),(tip-side,-8),(tip-side,-15-lift),(side*5,-17-lift))
                poly(b,(side*4,-12),(tip-side,-9),(side*5,-16-lift))
                box(e,side*7,-16-lift,side*7+1,-15-lift)
        if camp or smooth:
            x+=sway*.45
        oval(INK,-13,-17,12,-2)
        oval(a,-12,-16,11,-3)
        oval(c,-12,-16,8,-7)
        oval(d,-10,-16,5,-10)
        shine(-6+1.5*math.sin(phase+.74) if smooth else -6, -15+.8*math.cos(phase+.74) if smooth else -15)
        for j in (-10,-6,-2):
            poly(b,(j,-6),(j+3,-14),(j+1,-7))
        if face!="n":
            x+=5 if face=="e" else 0
            oval(INK,-8,-13,8,-2)
            oval(a,-7,-12,7,-4)
            for s in [-1,1]:
                poly(GOLD,(4*s,-5),(9*s,-7),(8*s,-1))
            eyes(-10,3,True)
            angle=load if face=="e" else 0
            if camp or smooth: angle+=.45*math.sin(phase+.6)
            poly(INK,(-3,-11),(angle*2,-20+angle),(3+angle*2,-22+angle*2),(2,-9))
            poly(WHITE,(-1,-11),(angle*2+1,-19+angle),(2+angle*2,-20+angle*2),(1,-11))
    if kind=="cap":
        for s in [-1,1]:
            j=5*s+step*s
            foot=bob-(max(0,s*math.cos(phase))*1.7 if smooth and walk else 0)
            oval(INK,j-3,-6,j+3,foot)
            oval(b,j-2,-5,j+2,foot-1)
        oval(INK,-9,-17,9,-2)
        oval("#c77a65",-8,-16,8,-3)
        oval("#fff1b6",-7,-15,7,-5)
        eyes(-11,3)
        # A springy cap lags the stalk on the way up and settles on the
        # way down. The two feet stay anchored throughout the cycle.
        y-=.8-.8*math.cos(phase-.72) if camp or smooth else bob
        if load:
            # Gills open and uncurl beneath the lifted cap.
            for u in range(-12,13,4):
                tip=u*(10+load)/10 if smooth else u*(10+load)//10
                poly(INK,(u-2,-15),(tip,-10+load),(u+3,-13))
                poly(GOLD,(u,-14),(tip,-12+load),(u+1,-13))
            y-=load*2
            for side in [-1,1]:
                tip=side*(13+load)
                poly(INK,(0,-14),(tip,-11),(tip,-16),(0,-24))
                poly(d,(0,-15),(tip-side,-13),(tip-side,-15),(0,-22))
        x+=sway
        oval(INK,-14,-20,14,-10)
        oval(a,-13,-19,13,-11)
        oval(INK,-13,-27,13,-13)
        oval(c,-12,-26,12,-14)
        oval(d,-9,-26,9,-18)
        box(b,-11,-16,11,-14)
        box(e,-11,-14,11,-14)
        oval(WHITE,-8,-24,-3,-20)
        oval(e,4,-21,9,-18)
        box(WHITE,1,-25,3,-24)
        box(e,-11,-18,-9,-17)
    if kind=="moth":
        # Split swallowtails with luminous eyespots and a lantern abdomen.
        x=23+(thrust if smooth else thrust//2)
        y=25-bob
        lift=round(-5.5*math.cos(phase)) if phase is not None else (-6,-3,1,5,0,-4)[i]
        if camp:
            x+=2.5+1.45*math.sin(phase)
            y-=1.6*math.sin(phase-.5)
            lift=-6*math.cos(phase*2+.27)
        if smooth:
            y-=1.5+1.25*math.sin(phase-.5)
            lift=-5.7*math.cos(phase*(2 if move=="idle" else 1)+.27)
            if hit or charge: lift=-6*pull+6*reach
        elif charge: lift=(4,2,0,-3,-6,-7)[i]
        if dazed: lift=6
        for side in (-1,1):
            def wing(col,*points):
                poly(col,*[(side*u,v) for u,v in points])
            tip=20 if face!="e" or side<0 else 13
            if smooth: tip-=1.25+.85*math.cos(phase+.53)
            if charge or smooth and hit: tip-=load
            if dazed: tip-=5
            wing(INK,(0,-2),(tip-4,-12+lift),(tip,-11+lift),(tip-1,-2+lift),(13,4),(16,13),(7,9))
            wing(c,(2,-1),(tip-4,-10+lift),(tip-1,-10+lift),(tip-3,-2+lift),(10,4),(13,10),(7,7))
            wing(e,(4,0),(tip-4,-10+lift),(tip-2,-9+lift),(8,0))
            wing(a,(5,1),(12,1+lift),(9,3),(12,8))
            u=side*(tip-5)
            oval(INK,u-3,lift-7,u+3,lift-1)
            oval(GOLD,u-1,lift-5,u+1,lift-3)
            wing(GOLD,(2,-5),(5,-11),(8,-12),(5,-9))
        oval(INK,-4,-2,4,10)
        oval(GOLD,-2,0,2,8)
        oval(WHITE,-1,4,1,6)
        oval(INK,-6,-7,6,2)
        if face!="n":
            mid=2 if face=="e" else 0
            for u in [mid-3,mid+2]: box("#acfff5",u,-4,u+1,-2)
    if kind=="crab":
        # Stone carapace, paired crystal claws and six scuttling legs.
        x=23+(thrust if smooth else thrust//2)
        for side in (-1,1):
            for leg in range(3):
                k=side*(7+leg*4)+step*(1 if leg%2 else -1)
                foot=bob+.5 if camp or smooth else bob
                if smooth and walk: foot-=1.5*max(0,side*math.cos(phase+leg*2))
                poly(INK,(side*4,-9),(k+side*2,-6),(k,foot),(k-side*2,-4))
                box(d,k-1,-5,k,-4)
        oval(INK,-12,-16,12,-4)
        oval(b,-11,-15,11,-6)
        for u in [-6,0,6]:
            h=23-abs(u)
            poly(INK,(u-5,-12),(u,-h-3),(u+5,-12))
            poly(d,(u-3,-12),(u,-h),(u+3,-12))
            poly(e,(u-2,-13),(u,-h),(u,-14))
        oval(INK,-9,-12,9,-4)
        if face!="n":
            mid=3 if face=="e" else 0
            for u in (mid-4,mid+3): box(GOLD,u-1,-10,u+1,-8)
        for side in (-1,1):
            u=side*15
            v=-10+(step*side if not hit else (-2,-5,1,3,0,-1)[i])
            if smooth:
                v=-10+step*side
                if hit: v+=3*reach
            if camp or smooth:
                u-=side*(.7+.7*math.cos(phase+side*.8)+int(smooth)*.85)
                v+=1.6*math.sin(phase+side*1.2)
            if charge or smooth and hit:
                v-=load*3
                u-=side*load
            if dazed: v=-5
            oval(INK,u-6,v-6,u+6,v+5)
            oval(c,u-5,v-5,u+5,v+4)
            poly(INK,(u-4,v-6),(u+3,v-6),(u,v))
            box(e,u+2,v-3,u+3,v)
    if kind=="bud":
        # Walking flower with a toothed seed capsule.
        for side in (-1,1):
            u=side*7+step*(side if smooth else 1)
            foot=bob-(max(0,side*math.cos(phase))*1.6 if smooth and walk else 0)
            oval(INK,u-5,-6,u+5,foot)
            oval("#518963",u-4,-5,u+4,foot-1)
            poly("#82d967",(0,-4),(side*16,-11),(side*12,-5))
        y-=17
        x+=sway
        for u,v in [(-9,4),(9,4),(-10,-5),(10,-5),(0,-10),(0,8)]:
            if camp or smooth:
                bloom=.07*math.sin(phase+u*.08+v*.11)
                u,v=u*(1+bloom),v*(1+bloom)
            if charge or hit:
                u+=u*load/22 if smooth else round(u*load/14)
                v+=v*load/16 if smooth else round(v*load/16)
            if dazed: v+=3
            oval(INK,u-6,v-6,u+6,v+6)
            oval(c,u-5,v-5,u+5,v+5)
            oval(e,u-3,v-4,u+1,v-2)
        oval(a,-9,-9,9,9)
        oval(INK,-8,-8,8,8)
        if face=="n":
            oval("#89b749",-6,-5,5,6)
        else:
            k=3 if face=="e" else 0
            if load>1:
                for u in range(-4,5,4): poly(WHITE,(u-1,-6),(u+1,-6),(u,-3))
            oval(GOLD,k-4,-5,k+4,4)
            box(INK,k,-4,k+1,3)
            box(WHITE,k-2,-3,k,-2)
            for u in range(-4,5,4): poly(WHITE,(u-1,6),(u+1,6),(u,3 if hit else 5))
    if dazed:
        for j in range(2):
            k=(i+3*j)%6
            px=23+(-12,-6,6,12,6,-6)[k]
            py=(4,6,6,4,3,3)[k]
            if smooth:
                px=23+12*math.cos(phase+j*math.pi)
                py=5+1.6*math.sin(phase+j*math.pi)
            pen.line(tuple(round(n*samples) for n in (px-2,py,px+2,py)),GOLD,samples)
            pen.line(tuple(round(n*samples) for n in (px,py-2,px,py+2)),WHITE,samples)
    if camp or smooth:
        cell=img.resize((size//samples,)*2,Image.Resampling.BOX)
        if smooth and kind!="moth":
            # Folded feet and the lower petals meet the floor during a crouch.
            cell.paste((0,0,0,0),(0,40,48,48))
        return cell
    return img

def hearth():
    # Duskwing already has a separate 144 Hz wing rig. Each other form
    # takes six rows with 24 poses per row and a common foot at (32,56).
    forms=["slime","beetle","cap","moth","crab","bud"]
    sheet=Image.new("RGBA",(24*64,len(forms)*6*64))
    for row,kind in enumerate(forms):
        seen=set()
        for i in range(144):
            cell=sprite(kind,3,"e","idle",0,i*math.tau/144,camp=True)
            left,top,right,bottom=cell.getbbox()
            assert min(left,top)>0 and max(right,bottom)<64, (kind,i,cell.getbbox())
            if kind!="moth": assert bottom==56,(kind,i,bottom)
            seen.add(cell.tobytes())
            sheet.paste(cell,(i%24*64,(row*6+i//24)*64))
        assert len(seen)==144,(kind,len(seen))
    sheet.save(OUT/"hearth.png")

def effects():
    """Sample six timing keys continuously. Projectiles face east."""
    sheet=Image.new("RGBA",(48*32,27*32))
    scale=12
    for pose in range(144):
        i=pose/24
        phase=math.tau*pose/144
        def key(values):
            j=int(i)
            return values[j]+(values[(j+1)%6]-values[j])*(i-j)
        strip=Image.new("RGBA",(32*scale,288*scale))
        pen=ImageDraw.Draw(strip)
        def point(u,v):
            return round((16+u+.5)*scale),round((y+v+.5)*scale)
        def poly(col,*points):
            pen.polygon([point(u,v) for u,v in points],col)
        def oval(col,u,v,r,h):
            pen.ellipse([point(u-r-.5,v-h-.5),point(u+r+.5,v+h+.5)],col)
        def pixel(col,u,v):
            pen.rectangle([point(u-.5,v-.5),point(u+.5,v+.5)],col)
        # Sliver of starlight fired by the staff.
        y=16
        for j in range(3):
            k=(i+2*j)%6
            pixel("#ff89df",-6-k,j*3-3+math.sin(phase+j*2))
        for j,col in enumerate(["#982b85","#ff80db",WHITE]):
            w=6-j*2+.8*math.cos(phase)
            poly(col,(-w*2,0),(-1,-1),(0,-w),(2,-1),(w,0),(1,2),(0,w),(-1,1))
        # Wing family spits a small, independently flapping echo.
        y+=32
        lift=key((-7,-3,0,4,1,-4))
        for side in [-1,1]:
            v=lift+(4 if side==1 else 0)
            tip=-9+1.6*math.sin(phase+side*.4)
            poly(INK,(-2,1),(tip,v),(-6,v-5),(-2,v-4),(2,0))
            poly("#6ec6ff",(-2,0),(tip+2,v-1),(-5,v-4),(1,0))
        poly(INK,(-4,-5),(0,-2),(4,-5),(5,1),(1,4),(-4,2))
        oval("#bf91ff",0,0,3,2)
        oval(INK,1,0,2,1)
        for u in [-1,2]: pixel(WHITE,u,0)
        # Splinters and twirling seed pods.
        y+=32
        poly(INK,(-8,-4),(1,-5),(7,0),(0,5),(-9,3),(-5,0))
        poly("#ff773a",(-7,2),(0,-3),(5,0),(0,3))
        poly(GOLD,(-5,-3),(1,-3),(5,0),(-2,0))
        shine=-2-3*math.cos(phase)
        poly(WHITE,(shine,-2),(shine+3,-1),(shine,0))
        pixel(GOLD,-11+2*math.sin(phase),3*math.cos(phase))
        y+=32
        for j in range(4):
            a=phase+j*math.pi/2
            r=5.5+math.sin(phase+j*math.pi)
            u,v=r*math.cos(a),r*math.sin(a)
            oval(INK,u,v,2,2)
            oval("#ff76a2",u,v,1,1)
        oval(INK,0,0,4,4)
        oval(GOLD,0,0,3,3)
        oval("#962948",0,0,1,2)
        pixel(WHITE,1,-1)
        # Broken shards erupt from a fault. Bottom edge is the anchor.
        y+=32
        for u in [-7,6,0]:
            h=key((4,11,23,28,17,5))-(7 if u else 0)
            if h<1: continue
            peak=u+u//2
            poly(INK,(u-6,14),(peak,14-h),(u+6,14))
            poly("#c33947",(u-4,13),(peak,18-h),(u+4,13))
            poly("#ffa447",(u-4,13),(peak,18-h),(u,11))
            poly(WHITE,(peak-1,20-h),(peak,15-h),(peak+1,22-h))
        for u in [-10,7,11]:
            oval(GOLD,u+math.sin(phase+u),13-(i*25/6+u)%25,1,1)
        # A jawed briar climbs the hanging chain.
        y+=32
        for j in range(8):
            a=j*math.pi/4+i*math.pi/24
            def tooth(r,t):
                return (r*math.cos(a+t),r*math.sin(a+t))
            poly(INK,tooth(7,-.5),tooth(15,.14),tooth(7,.43))
            poly("#fc8c59",tooth(8,-.25),tooth(14,.14),tooth(9,.21))
        oval(INK,0,0,10,10)
        oval("#ac2344",0,0,9,9)
        oval("#ff6846",-1,-2,7,6)
        gap=key((1,3,6,5,3,1))
        oval(INK,0,1,8,gap)
        for u in [-5,0,5]:
            for s in [-1,1]:
                k=1+s*(gap-1)
                poly(WHITE,(u-1,k),(u+1,k),(u,k-s*2))
        # Wing crest, protective shell plates and a flowering spore.
        y+=32
        for s in [-1,1]:
            u=s*(12-2.5*math.cos(phase))
            tip=-9+3*math.sin(phase)
            poly(INK,(s,0),(u,tip),(u,tip+6),(s*6,4),(s*2,2))
            poly("#db91ff",(s,0),(u-s,tip+2),(u-s,tip+5),(s*6,2))
            poly(WHITE,(s,0),(u-s,tip+2),(s*7,-1))
        poly(INK,(-5,-3),(0,-9),(5,-3),(0,7))
        poly("#af50cf",(-3,-3),(0,-7),(3,-3),(0,4))
        oval(WHITE,0,-2,1,2)
        y+=32
        for s in [-1,1]:
            u=key((7,10,12,13,11,8))*s
            poly(INK,(s*4,-5),(u,-14),(u,6),(s*3,13),(s*6,3))
            poly("#248c89",(s*6,-5),(u-s,-11),(u-s,5),(s*6,9))
            poly(GOLD,(s*6,-5),(u-s,-11),(u-s,3))
            glint=4*math.sin(phase)
            poly(WHITE,(s*6,-5),(u-s,-10+glint),(u-s,-6+glint))
        y+=32
        for j in range(5):
            a=j*math.tau/5+i*math.tau/30
            r=key((2,4,6,7,6,3))
            u,v=r*math.cos(a),r*math.sin(a)
            oval(INK,u,v,4,4)
            oval("#ff6e96",u,v,3,3)
            oval("#ffbad3",u,v-1,2,1)
        oval(INK,0,0,5,5)
        oval(GOLD,0,0,4,4)
        oval(INK,0,0,1,3)
        pixel(WHITE,1,-2)
        sheet.paste(strip.resize((32,288),Image.Resampling.BOX),(pose%48*32,pose//48*288))
    sheet.save(OUT/"effects.png")

# FLUX 3.1 hover, frames 48..63. Elbow, tip and outer finger relative to
# the eyes on a 200px review grid. Extend tips beyond the source crop.
WING_KEYS = [
    (66,22,90,88,47,46), (60,15,84,91,49,42),
    (63,6,80,82,48,43),  (67,-5,75,72,54,38),
    (67,-35,94,54,55,29),(61,-45,104,18,57,23),
    (49,-59,118,-34,67,9),(44,-69,121,-60,78,-2),
    (46,-71,122,-97,83,-27),(39,-66,103,-117,90,-31),
    (36,-62,91,-113,79,-23),(51,-45,117,-91,80,-8),
    (62,-13,127,-57,84,12),(66,7,125,-24,90,32),
    (72,25,117,8,83,54),(67,31,105,55,70,59),
]

def wing_points(t):
    # Periodic Catmull-Rom keeps joint velocity continuous through the seam.
    k=math.floor(t)
    u=t-k
    keys=(WING_KEYS[j%len(WING_KEYS)] for j in range(k-1,k+3))
    return [(.5*(2*b+(c-a)*u+(2*a-5*b+4*c-d)*u*u+
                  (3*(b-c)+d-a)*u*u*u))/4.65 for a,b,c,d in zip(*keys)]

def flight():
    # 24 source samples/s x 6 subframes. Six rows per palette, followed
    # by separate faces so a cue can open the mouth at any wing phase.
    sheet=Image.new("RGBA",(16*64,27*64))
    for skin,ramp in enumerate(PALETTES):
        a,b,c,d,e=("#"+hexcode for hexcode in ramp.split())
        seen=set()
        for index in range(96):
            cell=Image.new("RGBA",(64,64))
            # Fit both edges to the same moving skeleton. Rasterize coverage
            # once, then grow the outline from the actual membrane pixels.
            scale=4
            rig=Image.new("RGBA",(64*scale,64*scale))
            pen=ImageDraw.Draw(rig)
            for sign in [-1,1]:
                ex,ey,tx,ty,fx,fy=wing_points((index+(2 if sign>0 else 0))/6)
                def point(u,v):
                    return (round((32+sign*u)*scale),round((32+v)*scale))
                def arc(p,q,bend):
                    # Quadratic bow toward the shoulder.
                    return [(round(x+(u-x)*t-bend*sign*scale*t*(1-t)*4),
                             round(y+(v-y)*t-bend*scale*t*(1-t)*4))
                            for t in (i/12 for i in range(13))
                            for (x,y),(u,v) in [(p,q)]]
                root,heel=point(4,1),point(5,9)
                elbow,tip,finger=point(ex,ey),point(tx,ty),point(fx,fy)
                spar=arc(root,elbow,.8)+arc(elbow,tip,1.1)
                edge=arc(tip,finger,1.6)+arc(finger,heel,1.3)
                pen.polygon(spar+edge,a)
                pen.polygon(spar+arc(tip,elbow,-2)+[heel],b)
                pen.line([finger,elbow,heel],fill=a,width=5)
                pen.line([elbow,finger],fill=c,width=3)
                pen.line(spar,fill=c,width=13,joint="curve")
                pen.line(spar,fill=d,width=6,joint="curve")
                x,y=elbow
                pen.ellipse((x-5,y-5,x+5,y+5),e)
            compact=rig.resize((64,64),Image.Resampling.BOX)
            mask=compact.getchannel("A").point(lambda v: 255 if v>=100 else 0)
            cell.paste(INK,(0,0,64,64),mask.filter(ImageFilter.MaxFilter(3)))
            compact.putalpha(mask)
            cell.alpha_composite(compact)
            left,top,right,bottom=cell.getbbox()
            assert min(left,top)>0 and max(right,bottom)<64, (index,cell.getbbox())
            seen.add(cell.tobytes())
            sheet.paste(cell,(index%16*64,(skin*6+index//16)*64))
        assert len(seen)==96, len(seen)
        # Indexed head redrawn from the green-screen take, with a separate
        # jaw, eyelids and fangs. The rear view hides the entire face.
        for face in range(3):
            for pose in range(6):
                cell=Image.new("RGBA",(32,32))
                pen=ImageDraw.Draw(cell)
                for side in (-1,1):
                    ear=16+side*8
                    pen.polygon([(ear,4),(ear-side,16),(16,15)],INK)
                    pen.polygon([(ear-side,7),(ear-side*2,14),(16+side*3,13)],c)
                    pen.line([(ear-side*2,9),(ear-side*3,12)],'#ff9383',2)
                pen.ellipse((7,10,25,24),INK)
                pen.ellipse((8,11,24,23),a)
                pen.ellipse((9,11,23,19),c)
                pen.ellipse((12,11,20,13),d)
                if face!=2:
                    mid=17 if face==0 else 16
                    pen.ellipse((mid-7,14,mid+6,22),INK)
                    jaw=max(0,pose-1)
                    if jaw:
                        pen.ellipse((mid-4,17,mid+3,21+jaw),INK)
                        pen.ellipse((mid-2,20,mid+1,20+jaw),'#fc455c')
                    for x in [mid-3,mid+3]:
                        pen.rectangle((x-1,16,x+1,18),'#ff6858')
                        pen.rectangle((x,16,x+1,17),'#ffef89')
                        pen.polygon([(x-1,20),(x+1,20),(x,23)],WHITE)
                sheet.paste(cell,((skin*6+pose)*32,24*64+face*64))
    sheet.save(OUT/"flight.png")

def jelly_fall(t):
    # The player compresses to a puddle. The two leaves take the last
    # luminous drop with them as they unfold and lift off.
    cell=Image.new("RGBA",(64,64))
    pen=ImageDraw.Draw(cell)
    def oval(x,y,w,h,col):
        x,y=round(x),round(y)
        pen.ellipse((x-w,y-h,x+w,y+h),col)
    squash=min(1,max(0,(t-.09)/.37))
    rise=max(0,(t-.4)/.6)
    height=round(17+4*math.sin(min(1,t/.2)*math.pi)-14*squash)
    w=round(12+6*squash-16*rise)
    if t<.97:
        pen.ellipse((32-w,46-height,32+w,46),INK)
        pen.ellipse((33-w,47-height,31+w,45),"#087c78")
        pen.ellipse((34-w,47-height,30+w,44),"#31e68a")
        if height>=9:
            oval(27,50-height,3,1,WHITE)
            for x in (28,36):
                y=46-height//2
                for s in (-1,1):
                    pen.line((x-2,y+s*2,x+2,y-s*2),INK,2)
        for i in (-1,1):
            u=min(1,squash+rise)
            oval(32+i*(w+4*u),44-9*math.sin(math.pi*u),2,2,"#7bf7ba")
    y=46-height-round(31*rise**.85)
    x=32+round(3*math.sin(t*12)*rise)
    if rise>0:
        size=round(min(1,rise*5)*6)
        oval(x,y,size+1,size+1,"#1ca693")
        oval(x,y-1,size,size,"#91ffce")
        oval(x-1,y-2,max(0,size-2),max(0,size-2),WHITE)
        if size>3:
            for k in (-2,2): oval(x+k,y,0,1,INK)
        y-=size
    for side in (-1,1):
        h=round(6+math.sin(t*24+side)*3)
        pen.polygon([(x,y+2),(x+side*9,y-h+3),(x+side*10,y-h-1),(x+side*4,y-h),(x,y-2)],INK)
        pen.polygon([(x,y),(x+side*8,y-h+2),(x+side*9,y-h),(x+side*4,y-h+1)],
                    "#d6ff75" if side<0 else "#70f68b")
    return cell

def remains(kind,skin):
    # Cut at anatomical joints. Pieces use independent arcs and rotation
    # about their own centres, preserving the palette of the living sprite.
    source=sprite(kind,skin,"e","idle",0)
    parts={}
    for y in range(48):
        for x in range(48):
            pixel=source.getpixel((x,y))
            if not pixel[3]: continue
            dx=x-23
            side=-1 if dx<0 else 1
            part=0
            if kind in ("bat","moth") and abs(dx)>6: part=side
            if kind=="cap" and y<=28: part=2
            if kind=="beetle" and y<29: part=side
            if kind=="crab":
                if abs(dx)>9 and y<35: part=side
                elif y<25: part=2
            if kind=="bud" and math.hypot(dx,y-22)>9 and y<33:
                part=side*(1 if y>21 else 2)
            if part not in parts: parts[part]=Image.new("RGBA",source.size)
            parts[part].putpixel((x,y),pixel)
    result=[]
    for key,img in parts.items():
        l,u,r,b=img.getbbox()
        result.append((key,img.crop((l,u,r,b)),(l+r)/2+9,(u+b)/2+6))
    return result

def monster_fall(parts,kind,t):
    cell=Image.new("RGBA",(64,64))
    u=max(0,(t-.11)/.89)
    for key,img,x,y in parts:
        flying=kind in ("bat","moth")
        if key==0:
            # A stunned body folds underneath the departing shell.
            h=max(1,round(img.height*(1-.91*min(1,u*1.8))))
            y+=min(1,u*1.8)*(45-y-h/2)
            frame=img.resize((img.width,h),Image.Resampling.NEAREST)
        else:
            side=-1 if key<0 else 1
            speed=4 if kind=="cap" else 8 if flying else 12
            x+=side*speed*u
            y+=(-28 if flying else -55)*u+67*u*u
            if abs(key)==2: y-=8*u
            spin=50 if kind=="cap" else 118 if flying else 168
            frame=img.rotate(-side*spin*u,expand=True)
            y=min(46-frame.height/2,y)
        # Recede into small glints, no alpha fringes or rotated textures at runtime.
        if t>.48:
            dissolve=(t-.48)/.52
            size=max(.12,1-dissolve*.88)
            frame=frame.resize((max(1,round(frame.width*size)),max(1,round(frame.height*size))),Image.Resampling.NEAREST)
            for j in range(3):
                a=(j*2.4+key)*1.3
                px=round(x+math.cos(a)*dissolve*9)
                py=round(y-15*dissolve+math.sin(a)*dissolve*6)
                if 0<px<63 and 0<py<63: cell.putpixel((px,py),(255,239,153,255))
        cell.alpha_composite(frame,(round(x-frame.width/2),round(y-frame.height/2)))
    return cell

def falls():
    # 1.2 s for the player, at most .96 / 1.2 s for an enemy.
    sheet=Image.new("RGBA",(56*64,55*64))
    def put(i,cell):
        sheet.paste(cell,(64*(i%56),64*(i//56)))
    for i in range(180):
        put(i,jelly_fall(i/179))
    for j,kind in enumerate(SPECIES[1:]):
        for skin in range(4):
            parts=remains(kind,skin)
            for i in range(120):
                put(180+(j*4+skin)*120+i,monster_fall(parts,kind,i/119))
    sheet.save(OUT/"fall.png")


def swing_pose(weapon,t,down,rising=False):
    """Hand, blade and wake share one pose. t is the combat animation clock."""
    scale=4
    cell=Image.new("RGBA",(112*scale,112*scale))
    pen=ImageDraw.Draw(cell)
    def ease(start,end):
        u=max(0,min(1,(t-start)/(end-start)))
        return u*u*(3-2*u)
    def at(p):
        return (round((32.5+p.real)*scale),round((56.5+p.imag)*scale))
    def poly(color,*points):
        pen.polygon([at(p) for p in points],color)
    def spark(p,r,color):
        if r<1: return
        poly(color,p-r,p-1-1j,p-1.35j*r,p+1-1j,p+r,p+1+1j,p+1.35j*r,p-1+1j)
    def stroke(color,points,width):
        pen.line([at(p) for p in points],color,width*scale,joint="curve")
    def ribbon(color,points,widths):
        left,right=[],[]
        for i,p in enumerate(points):
            delta=points[min(len(points)-1,i+1)]-points[max(0,i-1)]
            n=1j*delta/max(.01,abs(delta))*widths[i]
            left.append(p+n)
            right.append(p-n)
        poly(color,*left,*reversed(right))
    reach=[38,48,68,34,34,47,34][weapon]
    tone=["#58ffd1","#87eaff","#ffbd61","#ff86fd","#79ffd6","#ff9173","#cdb1ff"][weapon]
    load=ease(0,1.15)
    drive=ease(1.15,2.12)
    finish=ease(2.06,3.55)
    recover=ease(3.6,6)
    if down:
        drive=ease(0,1.1)
        recover=ease(4.4,6)
    if down or weapon==2:
        # A straight thrust with paired barbs and a short forked wake.
        angle=-.36*(1-drive)+.22*recover
        # The shaft flexes back as the thrust reaches full extension.
        angle+=.045*math.sin((t-2)*3)*drive*(1-recover)
        if weapon>=4: angle+=.16*drive*(ease(1,3)-.5)
        length=reach*(.62+.38*drive-.5*recover)
        if not down:
            length+=7*(1-load)
            angle+=.19*(1-load)
        strength=drive*(1-ease(3,4.65))
        for side in (-1,1):
            q=side*1j
            if strength>.1:
                poly(tone+"a0",length*.14+q*5,length*.52+q*10*strength,
                     length+q*2,length*.58+q*6*strength)
                poly(WHITE,length*.46+q*7*strength,length+q*2,length*.66+q*7*strength)
                spark(length*.74+q*(5+5*finish),3*strength,tone)
    elif weapon>=4:
        # The maul heaves overhead. The knives cross through a low arc
        # and the flower opens into a fan as the three darts are released.
        angle=[.32,.09,.22][weapon-4]*finish
        if weapon==5: angle+=.065*math.sin((t-2.1)*2.7)*drive*(1-recover)
        angle+=(-1.26 if weapon==5 else .84)*(load-drive)+.24*recover
        length=reach*(.72+.28*drive-.32*recover)
        for j in range(3):
            strength=drive*(1-ease(2.5,4.2))
            lag=(j+1)*(-.24 if weapon==5 else .22)*strength
            pt=length*complex(math.cos(angle+lag),math.sin(angle+lag))
            spark(pt,3*strength,WHITE if j==1 else tone)
    elif weapon==1:
        # Trace the tip's path through the shoulder lunge. The lower edge
        # rolls inward past the target, leaving three split feather streaks.
        def cut_time(s):
            u=max(0,min(1,(s-1.12)/2.45))
            return 1-(1-u)**2.55
        def edge(u):
            # A cubic flick accelerates out of an overhead guard, reaches
            # straight ahead on the first damage frame and tucks back in.
            v=1-u
            if rising:
                return (13+6j)*v**3+(36+8j)*3*u*v*v+(71+5j)*3*u*u*v+(22-32j)*u**3
            return (-12-32j)*v**3+(40-54j)*3*u*v*v+(65+4j)*3*u*u*v+(32+10j)*u**3
        head=cut_time(t)
        tail=cut_time(t-1.37)
        tip=edge(head)
        if head>tail:
            for start,end,width,color,shift in [
                (0,1,6,"#3676cba4",-3),(.15,1,4,"#58e4ffe0",0),
                (.27,.99,2,WHITE,2),(.04,.73,.85,"#88f9ff",7),
                (.19,.82,.85,"#94dfff",-12)]:
                pts,thick=[],[]
                for j in range(25):
                    k=j/24
                    pos=edge(tail+(head-tail)*(start+(end-start)*k))
                    pts.append(pos*(1+shift/48))
                    thick.append(width*math.sin(k*math.pi)**.72*min(1,4*(head-tail)))
                ribbon(color,pts,thick)
            for j in range(4):
                u=.21+.18*j
                if tail<u<head:
                    spark(edge(u)*1.18,3*math.sin((head-u)*5),WHITE)
        if rising:
            # Pull the blade through a low guard, then flick shards
            # upward off the point rather than mirroring into the floor.
            tip+=(10-12j)*(1-load)+(1+23j)*recover
            for j in range(3):
                k=finish
                pt=complex(37+5*j+8*k,-6-j*5-9*k)
                if .05<k<.92:
                    poly(tone,pt,pt+complex(4,-13)*k,pt+complex(2,-2))
        else:
            tip+=complex(18,15)*(1-load)-complex(12,20)*recover
        length=abs(tip)
        angle=math.atan2(tip.imag,tip.real)
    elif weapon==0:
        angle=0
        length=reach
    else:
        angle=-.34-1.12*load+1.46*drive+.16*finish-1.04*recover
        length=reach-6*load+6*drive-8*recover
    unit=complex(math.cos(angle),math.sin(angle))
    tip=length*unit
    hand=unit*(length*.19)
    if weapon==0:
        # The flexible gel trails the wrist, snaps straight, then curls back.
        pts=[]
        for j in range(25):
            k=j/24
            a=angle
            if not down:
                a+=(-.5-load*1.3+1.8*drive+.45*finish-.72*recover)*k
                a+=.55*math.sin(k*5-t*2.8)*(1-drive+finish)
            pts.append(complex(math.cos(a),math.sin(a))*(5+k*(length-5)))
        for w,color in [(6,INK),(5,"#087e82"),(3.8,"#2be7ac"),(1.3,"#c2ffd7")]:
            ribbon(color,pts,[w*(1-(j/25)**2) for j in range(25)])
        for j in range(3):
            spark(pts[-1]+complex(-j*4,(-1)**j*(6+j)),(3-j)*drive*(1-recover),tone)
    else:
        def local(u,h):
            return unit*complex(u*length/reach,h)
        def blade(color,*coords):
            poly(color,*[local(x,y) for x,y in coords])
        stroke(INK,[hand-unit*5,tip-unit*6],5)
        stroke("#bc6752",[hand-unit*4,tip-unit*7],3)
        if weapon==1:
            blade(INK,(12,-4),(33,-5),(48,-8),(43,1),(32,5),(12,5))
            blade("#4298d9",(13,-3),(33,-4),(46,-7),(40,1),(13,3))
            blade("#93eaff",(13,0),(36,-2),(46,-7),(36,3),(13,4))
            blade(WHITE,(13,3),(33,1),(46,-7),(40,0),(33,4),(13,4))
            blade(INK,(10,-8),(18,-5),(14,-2),(14,4),(17,7),(10,7))
            blade(GOLD,(11,-7),(17,-5),(13,-3),(13,4),(16,6),(11,6))
            spark(local(34,0),4*drive*(1-finish),WHITE)
        elif weapon==2:
            stroke(GOLD,[hand,tip-unit*10],1)
            for x in [44,50]:
                blade("#bf503b",(x,-6),(x+12,0),(x,6),(x+3,0))
            blade("#ff9046",(49,0),(55,-4),(68,0),(55,4))
            blade(WHITE,(49,0),(55,-3),(68,0))
        elif weapon==4:
            blade("#14768b",(9,-3),(25,-1),(34,-6),(27,2),(10,3))
            blade(tone,(10,-2),(24,0),(34,-6),(22,2),(10,2))
            blade(WHITE,(10,1),(24,0),(34,-6),(25,1))
            blade(GOLD,(8,-5),(11,-3),(11,4),(8,5))
        elif weapon==5:
            blade(INK,(28,-10),(47,-10),(47,10),(28,10))
            blade("#bd373c",(29,-8),(46,-8),(46,8),(29,8))
            blade("#ff803e",(30,-7),(45,-7),(45,3),(30,4))
            for x in [29,43]: blade(GOLD,(x,-9),(x+3,-9),(x+3,9),(x,9))
            blade("#d73c3c",(31,0),(37,-7),(44,0),(37,7))
            blade(WHITE,(33,0),(37,-4),(42,0),(37,4))
            spark(local(43,-6),4*drive*(1-finish),WHITE)
        elif weapon==6:
            for side in [-1,1,0]:
                y=side*(5+6*drive*(1-recover))
                x=34-6*abs(side)
                blade("#7529a4",(10,0),(18,y-4),(x,y),(18,y+4))
                blade(tone,(11,0),(19,y-3),(x,y),(19,y+2))
                blade(WHITE,(14,0),(21,y-2),(x,y))
                spark(local(x,y),3*drive*(1-finish),WHITE)
            blade(GOLD,(8,0),(13,-5),(18,0),(13,5))
        else:
            for r,color in [(9,INK),(7,"#963ac0"),(5,tone),(3,WHITE)]:
                blade(color,(25-r,0),(25,-r),(25+r,0),(25,r))
            for j in range(4):
                a=t*1.9+j*math.pi/2
                spark(local(25,0)+complex(math.cos(a),math.sin(a))*(9+10*finish),
                      3*load*(1-recover),WHITE if j%2 else tone)
        spark(hand-unit*4,2,GOLD)
    return cell.resize((112,112),Image.Resampling.BOX)


def swings():
    # 72 samples cover even a slow pike. The sword has a second rising cut.
    sheet=Image.new("RGBA",(27*102,24*100))
    pairs=Image.new("RGBA",(27*102,16*100))
    for weapon in range(7):
        for down,rising in [(False,False),(True,False)]+([(False,True)] if weapon==1 else []):
            count=72
            start=(8 if rising else (weapon%4)*2+int(down))*count
            for j in range(count):
                frame=swing_pose(weapon,6*j/count,down,rising)
                l,t,r,b=frame.getbbox()
                assert l>6 and t>5 and r<108 and b<105,(weapon,down,j,frame.getbbox())
                target=sheet if weapon<4 else pairs
                target.paste(frame.crop((6,5,108,105)),(102*((start+j)%27),100*((start+j)//27)))
    sheet.save(OUT/"swings.png")
    pairs.save(OUT/"pairs.png")


def build():
    swings()
    falls()
    flight()
    hearth()
    effects()
    icon=sprite("slime",3,"e","idle",0)
    icon=icon.crop(icon.getbbox())
    badge=Image.new("RGBA",(32,32))
    badge.paste(icon,((32-icon.width)//2,(32-icon.height)//2))
    badge.resize((128,128),Image.Resampling.NEAREST).save(OUT.parent/"icon.png")
    for kind in SPECIES:
        build_pack(kind)


# Poses are presentation samples. Combat still reads the original six
# timing keys, including hit_start and hit_end, from each action.
POSES={"idle":144,"run":72,"windup":120,"strike":72,"guard":90,"stagger":108,"dive":72}


def build_pack(kind):
    path=OUT/kind
    path.mkdir(exist_ok=True,parents=True)
    pack=dict(version=1,character=kind,style="pixel",scale=1,actions={})
    moves=[("idle",7),("run",12),("strike",16)]
    if kind!="slime": moves.extend([("windup",9),("stagger",8)])
    if kind in ("slime","beetle"): moves.append(("guard",13))
    if kind=="bat": moves.append(("dive",21))
    for move,rate in moves:
        count=POSES[move]
        columns=36 if count%36==0 else 30
        rows=count//columns
        clips={}
        cells=[]
        # Crop the whole action to the same extents, retaining the pivot
        # and a transparent pixel on every edge for all twelve views.
        l,t,r,b=48,48,0,0
        for palette in range(4):
            for j,face in enumerate("esn"):
                row=(palette*3+j)*rows
                for i in range(count):
                    progress=i/(count-1 if move=="windup" else count)
                    frame=sprite(kind,palette,face,move,0,progress=progress)
                    left,top,right,bottom=frame.getbbox()
                    if min(left,top)<1 or max(right,bottom)>47:
                        raise ValueError(f"Clipped {kind} {move} {face} frame {i}")
                    l,t,r,b=min(l,left-1),min(t,top-1),max(r,right+1),max(b,bottom+1)
                    cells.append(frame)
                clips[f"{face}{palette}"]=dict(row=row,flip=False,offset=0,source="pixel")
                if face=="e":
                    clips[f"w{palette}"]=dict(row=row,flip=True,offset=0,mirror_of=f"e{palette}")
        w,h=r-l,b-t
        sheet=Image.new("RGBA",(columns*w,12*rows*h))
        for i,frame in enumerate(cells):
            sheet.paste(frame.crop((l,t,r,b)),(i%columns*w,i//columns*h))
        # One palette across all poses avoids frame-to-frame color drift.
        sheet=sheet.quantize(256,Image.Quantize.FASTOCTREE,dither=Image.Dither.NONE)
        sheet.save(path/(move+".png"))
        events={"hit_start":2,"hit_end":4} if move=="strike" else {}
        loop=move in ("idle","run","stagger")
        frames=count if loop else 6
        action=dict(atlas=move+".png",frames=frames,cell=[w,h],pivot=[23-l,40-t],
                    fps=144 if frames>6 else rate,loop=loop,events=events,clips=clips)
        action.update(poses=count,columns=columns)
        pack["actions"][move]=action
    (path/"pack.json").write_text(json.dumps(pack,indent=2)+"\n")


if __name__=="__main__":
    build()
