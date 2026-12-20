"""Draw the Mosslight cast directly on the pixel grid and write v1 packs."""
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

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

def sprite(kind, skin, face, move, i):
    img = Image.new("RGBA", (48, 48))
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
    x, y = 23 + thrust, 39 - bob
    def poly(color, *coords):
        pen.polygon([(x+j,y+k) for j,k in coords], color)
    def box(color,l,t,r,h):
        pen.rectangle((x+l,y+t,x+r,y+h),color)
    def oval(color,l,t,r,h):
        pen.ellipse((x+l,y+t,x+r,y+h), color)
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
            elif move=="idle" and i==5 and kind=="slime":
                box(INK,k-1,t+2,k+1,t+2)
            else:
                box(INK,k-1,t,k+1,t+4)
                box(WHITE if not angry else GOLD,k,t+1,k+1,t+2)
                if angry:
                    poly(INK,(k-2*s,t+2),(k+2*s,t-1),(k+2*s,t+1))
            if not angry:
                box("#ff9392",k+s*2-1,t+4,k+s*2+1,t+4)
        if hit and i in [2,3]: oval(INK,mid-1,t+3,mid+1,t+5)
    if kind=="slime":
        w=12-bob//2 + int(hit and i in (0,1))
        h=17+bob
        # Rising bubbles, a jelly foot and two leaves on a flexing stem.
        y=39-max(0,bob-1)
        poly(INK,(-4,-h),(-9,-h-6),(-4,-h-6),(0,-h-3),(4,-h-8),(8,-h-8),(6,-h-3),(0,2-h))
        poly("#b9ee4a",(-7,-h-5),(-4,-h-5),(-1,-h-2))
        poly("#4cd269",(0,-h),(4,-h-7),(7,-h-7),(5,-h-4))
        box("#eeff85",4,-h-7,6,-h-7)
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
        for s in [-1,1]:
            k=21 if face!="e" or s<0 else 16
            def wingpoly(col,*args):
                def bone(u,v):
                    if u>=12:
                        if charge: u-=load
                        if dazed: u-=6
                        if move=="dive": return -u, v+(-4 if s<0 else 4)
                    return u*s,v
                poly(col,*[bone(u,v) for u,v in args])
            wingpoly(INK,(4,-9),(13,-14+wing),(k,-12+wing),(k+1,-6+wing),(k-3,-7+wing),(k-4,1+wing),(k-8,-3+wing//2),(9,3),(4,0))
            wingpoly(b,(5,-8),(13,-13+wing),(k-1,-11+wing),(k,-9+wing),(k-5,-9+wing),(k-5,-2+wing),(k-9,-5+wing//2),(9,0),(6,-2))
            wingpoly(d,(5,-7),(13,-13+wing),(k-1,-11+wing),(13,-11+wing))
            wingpoly(a,(7,-6),(k-5,-9+wing),(k-9,-6+wing//2))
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
            box(INK,k-2,-5,k+2,bob)
            box("#ad7161",k-1,min(-3,bob-1),k+1,bob-1)
        if load or brace:
            # Elytra lift independently above the head. Horn drops into line.
            lift=load*2 if not brace else (2,5,9,10,7,3)[i]
            for side in [-1,1]:
                tip=side*13
                poly(INK,(0,-8),(tip,-6),(tip,-16-lift),(side*4,-19-lift))
                poly(d,(side*3,-11),(tip-side,-8),(tip-side,-15-lift),(side*5,-17-lift))
                poly(b,(side*4,-12),(tip-side,-9),(side*5,-16-lift))
                box(e,side*7,-16-lift,side*7+1,-15-lift)
        oval(INK,-13,-17,12,-2)
        oval(a,-12,-16,11,-3)
        oval(c,-12,-16,8,-7)
        oval(d,-10,-16,5,-10)
        shine(-6,-15)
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
            poly(INK,(-3,-11),(angle*2,-20+angle),(3+angle*2,-22+angle*2),(2,-9))
            poly(WHITE,(-1,-11),(angle*2+1,-19+angle),(2+angle*2,-20+angle*2),(1,-11))
    if kind=="cap":
        for s in [-1,1]:
            j=5*s+step*s
            oval(INK,j-3,-6,j+3,bob)
            oval(b,j-2,-5,j+2,bob-1)
        oval(INK,-9,-17,9,-2)
        oval("#c77a65",-8,-16,8,-3)
        oval("#fff1b6",-7,-15,7,-5)
        eyes(-11,3)
        y-=bob
        if load:
            # Gills open and uncurl beneath the lifted cap.
            for u in range(-12,13,4):
                tip=u*(10+load)//10
                poly(INK,(u-2,-15),(tip,-10+load),(u+3,-13))
                poly(GOLD,(u,-14),(tip,-12+load),(u+1,-13))
            y-=load*2
            for side in [-1,1]:
                tip=side*(13+load)
                poly(INK,(0,-14),(tip,-11),(tip,-16),(0,-24))
                poly(d,(0,-15),(tip-side,-13),(tip-side,-15),(0,-22))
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
        x=23+thrust//2
        y=25-bob
        lift=(-6,-3,1,5,0,-4)[i]
        if charge: lift=(4,2,0,-3,-6,-7)[i]
        if dazed: lift=6
        for side in (-1,1):
            def wing(col,*points):
                poly(col,*[(side*u,v) for u,v in points])
            tip=20 if face!="e" or side<0 else 13
            if charge: tip-=load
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
        x=23+thrust//2
        for side in (-1,1):
            for leg in range(3):
                k=side*(7+leg*4)+step*(1 if leg%2 else -1)
                poly(INK,(side*4,-9),(k+side*2,-6),(k,bob),(k-side*2,-4))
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
            if charge:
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
            u=side*7+step
            oval(INK,u-5,-6,u+5,bob)
            oval("#518963",u-4,-5,u+4,bob-1)
            poly("#82d967",(0,-4),(side*16,-11),(side*12,-5))
        y-=17
        for u,v in [(-9,4),(9,4),(-10,-5),(10,-5),(0,-10),(0,8)]:
            if charge or hit:
                u+=round(u*load/14)
                v+=round(v*load/16)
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
            pen.line((px-2,py,px+2,py),GOLD)
            pen.line((px,py-2,px,py+2),WHITE)
    return img

def effects():
    """Each 32px row has six phases. Projectiles face east."""
    sheet=Image.new("RGBA",(192,288))
    for i in range(6):
        x=16+32*i
        pen=ImageDraw.Draw(sheet)
        def poly(col,*points):
            pen.polygon([(x+u,y+v) for u,v in points],col)
        def oval(col,u,v,r,h):
            pen.ellipse((x+u-r,y+v-h,x+u+r,y+v+h),col)
        def pixel(col,u,v):
            pen.point((x+u,y+v),col)
        # Sliver of starlight fired by the staff.
        y=16
        for j in range(3):
            k=(i+2*j)%6
            pixel("#ff89df",-6-k,j*3-3)
        for j,col in enumerate(["#982b85","#ff80db",WHITE]):
            w=6-j*2
            poly(col,(-w*2,0),(-1,-1),(0,-w),(2,-1),(w,0),(1,2),(0,w),(-1,1))
        # Wing family spits a small, independently flapping echo.
        y+=32
        lift=(-7,-3,0,4,1,-4)[i]
        for side in [-1,1]:
            v=lift+(4 if side==1 else 0)
            poly(INK,(-2,1),(-9,v),(-6,v-5),(-2,v-4),(2,0))
            poly("#6ec6ff",(-2,0),(-7,v-1),(-5,v-4),(1,0))
        poly(INK,(-4,-5),(0,-2),(4,-5),(5,1),(1,4),(-4,2))
        oval("#bf91ff",0,0,3,2)
        oval(INK,1,0,2,1)
        for u in [-1,2]: pixel(WHITE,u,0)
        # Splinters and twirling seed pods.
        y+=32
        poly(INK,(-8,-4),(1,-5),(7,0),(0,5),(-9,3),(-5,0))
        poly("#ff773a",(-7,2),(0,-3),(5,0),(0,3))
        poly(GOLD,(-5,-3),(1,-3),(5,0),(-2,0))
        poly(WHITE,(-5+i,-2),(-2+i,-1),(-5+i,0))
        y+=32
        for j in range(4):
            a=(i+j*3)*math.pi/6
            u,v=round(5*math.cos(a)),round(5*math.sin(a))
            oval(INK,u,v,2,2)
            oval("#ff76a2",u,v,1,1)
        oval(INK,0,0,4,4)
        oval(GOLD,0,0,3,3)
        oval("#962948",0,0,1,2)
        pixel(WHITE,1,-1)
        # Broken shards erupt from a fault. Bottom edge is the anchor.
        y+=32
        for u in [-7,6,0]:
            h=(4,11,23,28,17,5)[i]-(7 if u else 0)
            if h<1: continue
            peak=u+u//2
            poly(INK,(u-6,14),(peak,14-h),(u+6,14))
            poly("#c33947",(u-4,13),(peak,18-h),(u+4,13))
            poly("#ffa447",(u-4,13),(peak,18-h),(u,11))
            poly(WHITE,(peak-1,20-h),(peak,15-h),(peak+1,22-h))
        for u in [-10,7,11]:
            oval(GOLD,u,13-(i*5+u)%25,1,1)
        # A jawed briar climbs the hanging chain.
        y+=32
        for j in range(8):
            a=j*math.pi/4+i*math.pi/24
            def tooth(r,t):
                return (round(r*math.cos(a+t)),round(r*math.sin(a+t)))
            poly(INK,tooth(7,-.5),tooth(15,.14),tooth(7,.43))
            poly("#fc8c59",tooth(8,-.25),tooth(14,.14),tooth(9,.21))
        oval(INK,0,0,10,10)
        oval("#ac2344",0,0,9,9)
        oval("#ff6846",-1,-2,7,6)
        gap=(1,3,6,5,3,1)[i]
        oval(INK,0,1,8,gap)
        for u in [-5,0,5]:
            for s in [-1,1]:
                k=1+s*(gap-1)
                poly(WHITE,(u-1,k),(u+1,k),(u,k-s*2))
        # Wing crest, protective shell plates and a flowering spore.
        y+=32
        for s in [-1,1]:
            u=s*(10+i)
            poly(INK,(s,0),(u,-9),(u,-3),(s*6,4),(s*2,2))
            poly("#db91ff",(s,0),(u-s,-7),(u-s,-4),(s*6,2))
            poly(WHITE,(s,0),(u-s,-7),(s*7,-1))
        poly(INK,(-5,-3),(0,-9),(5,-3),(0,7))
        poly("#af50cf",(-3,-3),(0,-7),(3,-3),(0,4))
        oval(WHITE,0,-2,1,2)
        y+=32
        for s in [-1,1]:
            u=(7,10,12,13,11,8)[i]*s
            poly(INK,(s*4,-5),(u,-14),(u,6),(s*3,13),(s*6,3))
            poly("#248c89",(s*6,-5),(u-s,-11),(u-s,5),(s*6,9))
            poly(GOLD,(s*6,-5),(u-s,-11),(u-s,3))
            poly(WHITE,(s*6,-5),(u-s,-11),(u-s,-7))
        y+=32
        for j in range(5):
            a=j*math.tau/5+i*.25
            r=(2,4,6,7,6,3)[i]
            u,v=round(r*math.cos(a)),round(r*math.sin(a))
            oval(INK,u,v,4,4)
            oval("#ff6e96",u,v,3,3)
            oval("#ffbad3",u,v-1,2,1)
        oval(INK,0,0,5,5)
        oval(GOLD,0,0,4,4)
        oval(INK,0,0,1,3)
        pixel(WHITE,1,-2)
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
            pen=ImageDraw.Draw(cell)
            for sign in [-1,1]:
                # The far wing trails the nearer one by two display frames.
                ex,ey,tx,ty,fx,fy=wing_points((index+(2 if sign>0 else 0))/6)
                def point(u,v):
                    return (32+sign*round(u),32+round(v))
                root=point(5,1)
                elbow=point(ex,ey)
                knuckle=point(ex+.3*(tx-ex),ey+.32*(ty-ey)-1)
                tip=point(tx,ty)
                finger=point(fx,fy)
                joint=point(ex,ey+3)
                heel=point(6,9)
                def curve(p,q,sag):
                    return (round((p[0]+q[0])/2-sign*sag),round((p[1]+q[1])/2-sag))
                notch=curve(finger,tip,2)
                inner=curve(heel,finger,2)
                outline=[root,elbow,knuckle,tip,notch,finger,inner,heel]
                pen.polygon(outline,a)
                pen.polygon([root,elbow,knuckle,tip,joint,heel],b)
                pen.line([finger,joint,heel],fill=INK,width=1)
                pen.line([root,elbow,knuckle,tip],fill=c,width=5,joint="curve")
                pen.line([root,elbow,knuckle,tip],fill=d,width=2)
                pen.line([tip,notch,finger,inner,heel],fill=INK,width=2)
                pen.line([point(5,-1),point(ex,ey-2),point(ex+.3*(tx-ex),ey+.32*(ty-ey)-3),point(tx,ty-1)],INK,2)
                pen.line([point(ex,ey),point(ex+1,ey-3)],INK,2)
                pen.point(elbow,e)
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

def build():
    flight()
    effects()
    icon=sprite("slime",3,"e","idle",0)
    icon=icon.crop(icon.getbbox())
    badge=Image.new("RGBA",(32,32))
    badge.paste(icon,((32-icon.width)//2,(32-icon.height)//2))
    badge.resize((128,128),Image.Resampling.NEAREST).save(OUT.parent/"icon.png")
    for kind in SPECIES:
        path=OUT/kind
        path.mkdir(exist_ok=True,parents=True)
        pack=dict(version=1,character=kind,style="pixel",scale=1,actions={})
        moves=[("idle",7),("run",12),("strike",16)]
        if kind!="slime": moves.append(("windup",9))
        if kind in ("bat","beetle","cap"): moves.append(("stagger",8))
        if kind in ("slime","beetle"): moves.append(("guard",13))
        if kind=="bat": moves.append(("dive",21))
        for move,rate in moves:
            sheet=Image.new("RGBA",(6*48,12*48))
            clips={}
            for palette in range(4):
                for j,face in enumerate("esn"):
                    row=palette*3+j
                    for i in range(6):
                        frame=sprite(kind,palette,face,move,i)
                        left,top,right,bottom=frame.getbbox()
                        if min(left,top)<1 or max(right,bottom)>47:
                            raise ValueError(f"Clipped {kind} {move} {face} frame {i}")
                        sheet.paste(frame,(48*i,48*row))
                    clips[f"{face}{palette}"]=dict(row=row,flip=False,offset=0,source="pixel")
                    if face=="e":
                        clips[f"w{palette}"]=dict(row=row,flip=True,offset=0,mirror_of=f"e{palette}")
            sheet.save(path/(move+".png"))
            events={"hit_start":2,"hit_end":4} if move=="strike" else {}
            pack["actions"][move]=dict(atlas=move+".png",frames=6,cell=[48,48],pivot=[23,40],
                                      fps=rate,loop=move in ("idle","run","stagger"),events=events,clips=clips)
        (path/"pack.json").write_text(json.dumps(pack,indent=2)+"\n")

if __name__=="__main__":
    build()
