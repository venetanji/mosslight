"""Bake reusable cavern layers and a 16 px tile set. All coordinates are native pixels."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageColor

OUT=Path("godot/game")
rng=random.Random(440)
rand=rng.randint
pick=rng.choice

def canvas(w,h,color=None):
    global im, pen
    im=Image.new("RGBA",(w,h),color)
    pen=ImageDraw.Draw(im)

def rect(x,y,w,h,col):
    if w>0 and h>0:
        pen.rectangle((x,y,x+w-1,y+h-1),fill="#"+col)

def poly(col,*pts):
    pen.polygon(pts,"#"+col)

def line(col,*pts):
    pen.line(pts,"#"+col)

def dot(x,y,col):
    rect(x,y,1,1,col)

def save(name):
    im.save(OUT/(name+".png"))

def mix(a,b,f):
    rgb=[round(u+(v-u)*f) for u,v in zip(ImageColor.getrgb("#"+a),ImageColor.getrgb("#"+b))]
    return "%02x%02x%02x"%tuple(rgb)

def vine(x,y,n,dark,lit):
    for i in range(n):
        if rand(0,5)==1:
            x+=pick([-1,1])
        dot(x,y+i,dark)
        if i%4==1 and rand(0,2):
            s=pick([-1,1])
            poly(pick([dark,lit]),(x,y+i),(x+3*s,y+i+1),(x+s,y+i+3))

def backdrop():
    canvas(600,240)
    for y in range(240):
        for x in range(0,600,2):
            dist=math.hypot((x-209)*.64,(y-55)*.8)
            rect(x,y,2,1,mix("0f203d","53d6cf",max(0,1-dist/152)**1.7))
    # Shafts shining through a fissure.
    beams=Image.new("RGBA",im.size)
    for x,w in [(214,14),(232,4),(253,35),(190,2),(179,7)]:
        ImageDraw.Draw(beams).polygon([(x,0),(x+w,0),(x+w-89,180),(x-105,180)],"#b3fff51f")
    im.alpha_composite(beams)
    for layer,(dark,light) in enumerate([("236080","2c7890"),("193f62","245572"),("112642","1c3d59")]):
        for x in range(-5,605,7+layer*4):
            w=rand(7,16)+layer*5
            y=int(111+layer*37-abs(x-212)*.5)+rand(-24,24)
            if layer==2 and 100<x<330: y+=23
            poly(dark,(x-5,240),(x,y+13),(x+w//3,y),(x+w-2,y-9),(x+w+3,240))
            rect(x+w-4,y+2,2,rand(18,39),light)
            rect(x+w-7,y+8,1,rand(14,30),light)
            for j in range(6):
                rect(x+rand(0,w),y+rand(15,62),rand(1,3),rand(1,16),light)
        if layer==0:
            for x in [127,154,181,208,235,262]:
                y=93
                rect(x,y,7,73,"235476")
                rect(x-2,y-6,11,7,"235476")
                rect(x,y-9,6,4,"235476")
                rect(x-3,y-6,13,1,"4098a2")
                rect(x,y,1,64,"32879b")
                for j in range(10):
                    h=13-int(math.sqrt(169-(j-10)**2))
                    rect(x+7+j,y+2,1,h,"235476")
                    rect(x+26-j,y+2,1,h,"235476")
                rect(x,y,27,3,"235476")
                for j in range(3):
                    vine(x+rand(2,24),y+3,rand(5,21),"235476","24647b")
        if layer==1:
            for x,y,w in [(117,77,13),(135,80,3),(234,111,20),(259,106,7),(366,72,9)]:
                rect(x-5,y-2,w+10,4,"193f62")
                rect(x,y,w,112,"267c91")
                for i in range(w):
                    rect(x+i,y,1,rand(74,120),pick(["348c9b","348c9b","389da6","226982"]))
                    rect(x+i,y,1,rand(2,14),"68c9c1")
                    rect(x+i,y+rand(9,55),1,rand(4,25),"47b3b3")
    # Layered stalactites, irregular columns and hanging roots.
    for layer,(dark,lit) in enumerate([("193b59","235271"),("0e1c39","152b48"),("090f25","101a34")]):
        for x in range(-12,615,8):
            n=int(min(abs(x-210)*.32,66))+rand(4,31)-layer*15
            w=rand(6,18)
            poly(dark,(x-w,-1),(x+w,-1),(x+4,n-10),(x,n+rand(0,21)),(x-3,n-5))
            if rand(0,3)==0: rect(x+2,n-19,2,17,lit)
            if rand(0,3)==0: vine(x,n-20,rand(20,72),dark,lit)
    for x in [6,51,329,379,451,486,568]:
        w=rand(13,25)
        for y in range(0,204,24):
            z=rand(-3,3)
            rect(x+z,y,w,25,"0c162e")
            rect(x+w-5+z,y,5,24,"132541")
            rect(x+w-2+z,y,2,22,"193451")
            rect(x+3+z,y+2,3,21,"111e38")
            rect(x-2+z,y-2,w+4,3,"142541")
            if rand(0,3)==0: vine(x+w+z,y,rand(17,47),"0c192e","193e4b")
        for side in [-1,1]:
            poly("0c162e",(x+w//2,10),(x+w//2+side*65,0),(x+w//2+side*22,42),(x+w//2,128))
    for i in range(250):
        x,y=rand(0,599),rand(60,190)
        dot(x,y,pick(["2b6177","2d7180","56afad"]))
    for x in range(-5,602,5):
        y=rand(203,236)
        poly("090f25",(x-14,240),(x,y),(x+14,240))
    save("vault")

def rocks(x,y,w,h,colors):
    for j in range(y,y+h,8):
        for i in range(x-8,x+w,13):
            u=i+rand(-3,4)
            v=j+rand(-2,2)
            l=rand(9,17)
            col=pick(colors[1:3])
            poly(colors[0],(u,v+3),(u+4,v),(u+l-3,v),(u+l,v+3),(u+l-2,v+8),(u+2,v+8))
            poly(col,(u+1,v+3),(u+4,v),(u+l-3,v),(u+l-1,v+3),(u+l-4,v+6),(u+2,v+6))
            poly(colors[3],(u+1,v+3),(u+4,v),(u+l-3,v),(u+l-6,v+2))
            rect(u+4,v,rand(1,4),1,colors[4])

def grass(x,y,w):
    for i in range(x,x+w):
        n=rand(3,8)
        rect(i,y,1,n+1,"131732")
        rect(i,y,1,n,"1a5557")
        rect(i,y,1,n//2+1,"24806b")
        rect(i,y,1,rand(1,3),"51b879")
        dot(i,y,pick(["c5f080","92de74","51b879"]))
        if rand(0,4)==0:
            line("53ab6a",(i,y),(i+rand(-2,2),y-rand(1,4)))
        if rand(0,14)==1: vine(i,y+4,rand(7,21),"1b4957","29715d")

def tiles():
    # Four variants of long ledge, thin ledge, floor, wall, and foundation.
    canvas(64,160)
    rect(0,5,64,91,"0a1126")
    rocks(0,9,64,52,["0a1025","151c39","192544","253457","304469"])
    grass(0,5,64)
    for j in range(25,65):
        for i in range(64):
            if j>=rand(29,53): dot(i,j,"0a1126")
    rect(0,64,64,32,"00000000")
    rocks(0,70,64,6,["0a1025","151c39","192544","253457","304469"])
    grass(0,69,64)
    rect(0,96,64,16,"243856")
    for i in range(55):
        x,y=rand(-2,63),rand(96,111)
        rect(x,y,rand(1,7),rand(1,3),pick(["273d5a","223450","20304c","304663"]))
        if i%7==0: rect(x,y+1,3,1,"1a2a45")
    rect(0,112,64,48,"0a1025")
    rocks(0,115,64,24,["0a1025","131e39","192544","273357","34496a"])
    grass(0,114,64)
    rect(0,144,64,16,"10192f")
    rocks(0,145,64,12,["0a1124","101831","131d38","1c2848","243553"])
    save("tiles")

def objects():
    canvas(320,64)
    for base in [31,95]:
        blue=base==31
        colors=["223469","2766b0","37c6eb","acfff1"] if blue else ["702543","de453d","ff943c","fff2a5"]
        a,b,c,d=colors
        for dx,h,skew in [(-9,18,-6),(10,22,7),(0,32,3),(-6,13,-4),(7,10,4)]:
            x,y=base+dx,60
            if blue:
                poly(a,(x-4,y),(x-5+skew,y-h+6),(x+skew,y-h),(x+4+skew,y-h+6),(x+4,y))
                poly(b,(x-3,y),(x-4+skew,y-h+6),(x+skew,y-h),(x+1,y))
                poly(c,(x+1,y-4),(x+skew,y-h),(x+3+skew,y-h+6))
                line(d,(x-3+skew,y-h+6),(x+skew,y-h),(x+3+skew,y-h+6))
            else:
                w=h//4
                line("441f35",(x,y),(x+skew,y-h//2))
                line("fbbf78",(x+1,y),(x+skew+1,y-h//2))
                x+=skew
                y-=h//2
                pen.ellipse((x-w-1,y-w,x+w+1,y+2),"#"+a)
                pen.ellipse((x-w,y-w,x+w,y),"#"+b)
                rect(x-w,y,2*w+1,1,d)
                rect(x-w+1,y-1,2*w,1,c)
                rect(x-1,y-w,3,2,d)
                dot(x-3,y-3,d)
    for x in [31,95,159,223,287]:
        for i in range(11):
            j=x+rand(-23,23)
            n=rand(2,11)
            poly(pick(["144356","24806b","1e5862"]),(j-2,60),(j+rand(-6,6),60-n),(j+1,60))
    # Brazier and basalt gate, with a recessed arch.
    for x in [159,223]:
        gate=x==223
        if gate:
            pen.ellipse((x-22,5,x+22,47),"#0b1025")
            rect(x-22,26,45,34,"0b1025")
            for r in [20,19,18,17,16]:
                pen.arc((x-r,27-r,x+r,27+r),180,360,"#"+("47627c" if r==20 else "273756"))
            for angle in range(0,181,20):
                cs=math.cos(math.radians(angle))
                sn=math.sin(math.radians(angle))
                line("10162b",(x+int(15*cs),27-int(15*sn)),(x+int(21*cs),27-int(21*sn)))
            poly("ffbc64",(x-4,8),(x,3),(x+4,8),(x,14))
            poly("8b4244",(x-2,8),(x,5),(x+2,8),(x,11))
        for k in ([x-19,x+19] if gate else [x]):
            for y in [28,36,44,52]:
                rect(k-5,y,11,8,"0a1025")
                rect(k-4,y,9,7,"273953")
                rect(k-3,y,2,6,"47627c")
                rect(k+2,y,2,6,"1a2545")
            for y in [26,54]:
                rect(k-7,y,15,6,"0a1124")
                rect(k-6,y+1,13,3,"425777")
                rect(k-6,y+1,11,1,"94a498")
            rect(k-3,35,7,12,"191d39")
            line("e48a4c",(k,36),(k-2,40),(k,44),(k+2,40),(k,36))
        if not gate:
            poly("653045",(x-10,20),(x+10,20),(x+5,27),(x-5,27))
            rect(x-10,20,21,2,"ffac52")
            rect(x-7,24,15,1,"d16448")
    # Weathered waystone.
    for y in range(15,60,10):
        rect(278,y,19,10,"101832")
        rect(279,y,17,9,"314767")
        rect(281,y,3,8,"455e74")
        rect(293,y,3,9,"233252")
    grass(277,14,21)
    vine(292,15,31,"134455","238264")
    save("props")
    canvas(128,128)
    for y in range(128):
        for x in range(128):
            f=max(0,1-math.hypot(x-64,y-64)/64)
            im.putpixel((x,y),(255,255,255,int(255*f**2.3)))
    save("light")

def seal():
    canvas(96,96)
    for r,col in [(45,"182a4988"),(44,"66c4ca4a"),(39,"101e3677"),(38,"6ad9c346"),(31,"61aaa941"),(28,"12224555")]:
        pen.ellipse((48-r,48-r,48+r,48+r),outline="#"+col)
    for j in range(16):
        a=math.pi*j/8
        def radial(r,offset=0):
            return (48+round(math.cos(a+offset)*r),48+round(math.sin(a+offset)*r))
        line("66a9b655",radial(39),radial(44))
        if j%2==0:
            line("31c2bc55",radial(25),radial(13,-.39),radial(7),radial(13,.39),radial(25))
            poly("50c4b959",radial(30),radial(34,-.07),radial(38),radial(34,.07))
    save("seal")

def landmarks():
    """Four 112px landmarks for the side and overhead projections."""
    canvas(448,112)
    # A ring of stepped, phosphorescent mushroom caps.
    for x,y,w in [(55,25,40),(22,67,18),(87,59,21),(65,84,14)]:
        rect(x-5,y,11,110-y,"13213e")
        rect(x-4,y,5,108-y,"685272")
        rect(x-4,y,2,98-y,"de805e")
        for dx in range(-w,w+1):
            f=math.sqrt(1-(dx/w)**2)
            h=int(w*f*.52)
            base=y+int(w*f*.15)
            rect(x+dx,y-h,1,base-y+h+5,"2c1e43")
            rect(x+dx,y-h+2,1,base-y+h,"883456")
            rect(x+dx,y-h+2,1,int(h*.6),"c75158")
            rect(x+dx,y-h+1,1,2,"ff9864")
            rect(x+dx,base,1,3,"f39c64" if dx%4 else "a14b61")
            if dx%5==1 and h>4:
                line("fc8662",(x+dx,base+2),(x+int(dx*.2),base+6))
        for j in range(w//3):
            k=rand(-w*2//3,w*2//3)
            rect(x+k,y-rand(1,w//3),rand(1,3),2,"ffe89a")
    # Amethyst teeth.
    for x,h,lean,w in [(154,72,-17,13),(167,97,8,14),(184,62,17,12),(145,40,-17,8),(177,45,2,11)]:
        tip=(x+lean,109-h)
        a=(x-w+lean,128-h)
        b=(x+w+lean,128-h)
        ridge=(x+lean+2,138-h)
        poly("201c49",tip,a,(x-w,109),(x+w,109),b)
        poly("624cb8",tip,a,(x,109),ridge)
        poly("343672",ridge,(x,109),(x+w,109),b)
        poly("ae86ec",tip,b,ridge)
        line("f1c2fc",a,tip,b)
        line("b993fb",a,ridge,(x,107))
        line("6562bf",b,(x+w,109))
    # Shattered shrine with an inlaid sun and hanging roots.
    for x,y in [(249,63),(312,53),(280,18)]:
        for j in range(y,110,13):
            rect(x-12,j,25,13,"0d1a35")
            rect(x-11,j,22,11,"244563")
            rect(x-11,j,4,11,"3b6981")
            rect(x+6,j,5,11,"162f53")
            rect(x-11,j,21,1,"56818b")
        rect(x-16,y-4,33,6,"3e6d76")
        rect(x-14,y-7,29,3,"578979")
        for u in [-11,10,13]: vine(x+u,y,rand(10,44),"144155","3b9668")
    for r,col in [(22,"0e1a32"),(20,"a58059"),(18,"283454"),(13,"dfa05c"),(11,"14243c")]:
        pen.ellipse((280-r,49-r,280+r,49+r),fill="#"+col)
    poly("ffdc83",(280,41),(285,49),(280,57),(275,49))
    for j in range(12):
        a=j*math.pi/6
        rect(279+int(16*math.cos(a)),48+int(16*math.sin(a)),2,2,"ffc965")
    # Twisted trunk, luminous willow leaves and trailing moss.
    poly("0e2539",(354,111),(383,83),(373,58),(391,31),(348,18),(408,24),
         (434,8),(417,36),(393,60),(404,82),(432,111))
    for j in range(7):
        x=383+j*3
        line("225353",(x-14,108),(x+4,81),(x-6,57),(x+14,28))
    for j in range(42):
        x=rand(348,434)
        y=rand(8,25)+int(abs(x-391)*.23)
        vine(x,y,rand(13,65),"175454","419f72")
        for k,col in enumerate(["10344a","22685e","359574"]):
            pen.ellipse((x-10,y-7,x+10,y+7-k*4),fill="#"+col)
        rect(x-3,y-7,4,1,"a0e47a")
    save("landmarks")

def ward():
    """Ruined columns frame the compact arena without implying a walkable floor."""
    canvas(120,360)
    rng.seed(1097)
    for x in [8,48]:
        for y in range(-9,370,25):
            z=rand(-2,2)
            w=rand(19,23)
            rect(x+z,y,w,25,"0b132a")
            rect(x+w-3+z,y,3,24,"203957")
            rect(x+w-1+z,y,1,22,"29516b")
            rect(x+4+z,y,5,22,"101e37")
            rect(x-2+z,y,w+4,3,"142942")
            rect(x-2+z,y+2,w+4,1,"070f21")
            if rand(0,1): vine(x+w+z,y,rand(17,50),"0d2539","24635f")
    for i in range(9):
        x=57+i*7
        y=79-int(math.sqrt(i)*20)
        rect(x,y-88,8,88,"0c152d")
        rect(x,y-4,8,4,"152744")
        rect(x,y,8,2,"1d4151")
        vine(x+rand(1,6),y,rand(17,73),"0d343d","267365")
    # A stone shrine with a narrow, inset lantern.
    for y in (102,195,224,259):
        rect(35,y,47,10,"090f21")
        rect(36,y,45,4,"1f3451")
        rect(40,y,37,1,"3e5a73")
        rect(72,y+3,8,5,"122236")
        vine(80,y,rand(14,32),"114049","29746a")
    for r,col in [(29,"0a142b"),(26,"31516a"),(23,"182643"),(18,"0a162e"),(10,"304364"),(7,"5477a3"),(4,"98eee4")]:
        poly(col,(57-r,151),(57,151-r*3//2),(57+r,151),(57,151+r*3//2))
    for i in range(7):
        r=rand(6,24)
        x=rand(0,101)
        y=rand(266,335)
        poly("0a182e",(x-r,360),(x-r+2,y+22),(x,y),(x+r,y+26),(x+r,360))
        line("24506a",(x,y),(x+r,y+26),(x+r,360))
    for i in range(12):
        x=rand(0,50)
        vine(x,0,rand(28,156),"0c2538","1e5256")
    save("ward")

def curtains():
    # 64 phases, shared by all depths. Clip each strand to its own length.
    canvas(32*32,112*4)
    for i in range(128):
        dark,lit=("0b2933","287659") if i>=64 else ("113b46","246054")
        for h in range(110):
            x=i%32*32+15+round(math.sin(i*math.tau/64+h*.09)*h*.09)
            y=i//32*112+h
            rect(x,y,2,1,dark)
            if h%5==0:
                side=-1 if h%10 else 1
                rect(x+side*2,y,3,2,lit)
                rect(x+side*3,y+1,2,2,dark)
                rect(x+side*2,y,1,1,"76b66b")
    save("curtains")

if __name__=="__main__":
    curtains()
    backdrop()
    tiles()
    objects()
    seal()
    landmarks()
    ward()
