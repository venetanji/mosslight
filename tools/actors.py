"""Draw the Mosslight cast directly on the pixel grid and write v1 packs."""
import json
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
    step = (0,1,2,0,-1,-2)[i] if walk else 0
    bob = (0,2,3,2,0,-1)[i] if walk else (0,0,1,1,1,0)[i]
    thrust = (-1,-2,3,4,2,0)[i] if hit else 0
    if hit:
        bob = (-1,-2,1,2,1,0)[i]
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
            if move=="idle" and i==5 and kind=="slime":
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
        y-=9+bob
        wing=(-10,-5,3,9,2,-6)[i]
        if hit: wing=(-9,-11,7,8,1,-5)[i]
        for s in [-1,1]:
            k=21 if face!="e" or s<0 else 16
            def wingpoly(col,*args):
                poly(col,*[(u*s,v) for u,v in args])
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
    if kind=="beetle":
        for j in range(-9,10,6):
            k = j + (step if j%4==1 else -step)
            box(INK,k-2,-5,k+2,bob)
            box("#ad7161",k-1,-3,k+1,bob-1)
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
            poly(INK,(-3,-11),(0,-20),(3,-22),(2,-12))
            poly(WHITE,(-1,-11),(1,-19),(2,-20),(1,-12))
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
        for side in (-1,1):
            def wing(col,*points):
                poly(col,*[(side*u,v) for u,v in points])
            tip=20 if face!="e" or side<0 else 13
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
            u+=thrust if hit else 0
            oval(INK,u-6,v-6,u+6,v+6)
            oval(c,u-5,v-5,u+5,v+5)
            oval(e,u-3,v-4,u+1,v-2)
        oval(a,-9,-9,9,9)
        oval(INK,-8,-8,8,8)
        if face=="n":
            oval("#89b749",-6,-5,5,6)
        else:
            k=3 if face=="e" else 0
            oval(GOLD,k-4,-5,k+4,4)
            box(INK,k,-4,k+1,3)
            box(WHITE,k-2,-3,k,-2)
            for u in range(-4,5,4): poly(WHITE,(u-1,6),(u+1,6),(u,3 if hit else 5))
    return img

def build():
    icon=sprite("slime",3,"e","idle",0)
    icon=icon.crop(icon.getbbox())
    badge=Image.new("RGBA",(32,32))
    badge.paste(icon,((32-icon.width)//2,(32-icon.height)//2))
    badge.resize((128,128),Image.Resampling.NEAREST).save(OUT.parent/"icon.png")
    for kind in SPECIES:
        path=OUT/kind
        path.mkdir(exist_ok=True,parents=True)
        pack=dict(version=1,character=kind,style="pixel",scale=1,actions={})
        for move,rate in [("idle",7),("run",12),("strike",16)]:
            sheet=Image.new("RGBA",(6*48,12*48))
            clips={}
            for palette in range(4):
                for j,face in enumerate("esn"):
                    row=palette*3+j
                    for i in range(6):
                        sheet.paste(sprite(kind,palette,face,move,i),(48*i,48*row))
                    clips[f"{face}{palette}"]=dict(row=row,flip=False,offset=0,source="pixel")
                    if face=="e":
                        clips[f"w{palette}"]=dict(row=row,flip=True,offset=0,mirror_of=f"e{palette}")
            sheet.save(path/(move+".png"))
            events={"hit_start":2,"hit_end":4} if move=="strike" else {}
            pack["actions"][move]=dict(atlas=move+".png",frames=6,cell=[48,48],pivot=[23,40],
                                      fps=rate,loop=move!="strike",events=events,clips=clips)
        (path/"pack.json").write_text(json.dumps(pack,indent=2)+"\n")

if __name__=="__main__":
    build()
