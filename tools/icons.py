"""Bitmap lettering, equipment layers, HUD icons."""
from PIL import Image, ImageDraw
from pathlib import Path
import json

path=Path("godot/game")
# Seven rows of five bits per glyph.
alphabet={
"A":"0e11111f111111","B":"1e11111e11111e","C":"0f10101010100f","D":"1e11111111111e",
"E":"1f10101e10101f","F":"1f10101e101010","G":"0e11101711110e","H":"1111111f111111",
"I":"0e04040404040e","J":"0702020212120c","K":"11121418141211","L":"1010101010101f",
"M":"111b1515111111","N":"11191915131311","O":"0e11111111110e","P":"1e11111e101010",
"Q":"0e11111115120d","R":"1e11111e141211","S":"0f10100e01011e","T":"1f040404040404",
"U":"1111111111110e","V":"11111111110a04","W":"1111111515150a","X":"11110a040a1111",
"Y":"11110a04040404","Z":"1f01020408101f","0":"0e11131519110e","1":"040c040404040e",
"2":"0e11010204081f","3":"1e01010e01011e","4":"02060a121f0202","5":"1f10101e01011e",
"6":"0e10101e11110e","7":"1f010204080808","8":"0e11110e11110e","9":"0e11110f01010e",
".":"00000000000606","-":"0000001f000000","+":"0004041f040400","/":"01010204081010",
"%":"19190204081313",
"!":"04040404040004",":":"00040000040000",">":"00100804081000","?":"0e110102040004",
}
im=Image.new("RGBA",(96*6,8))
for ch,rows in alphabet.items():
    for y,bits in enumerate(bytes.fromhex(rows)):
        for x in range(5):
            if bits&(16>>x): im.putpixel(((ord(ch)-32)*6+x,y),(255,255,255,255))
im.save(path/"type.png")

icons=[
[".rr..rr.","rllrrrrr","rlrrrrrr","rrrrrrrr",".rrrrrr.","..rddr..","...dd..."],
[".dd..dd.","dssdddds","dsssssds","dsssssds",".dssssd.","..dssd..","...dd..."],
["......vv","...vvvvp","..vwwvp.",".vwvvpp.",".vvvpp..",".vpp....","vp......"],
["......ww",".....wyg","....wygg","..wwygg.",".wwygg..","gyygg...","ggg....."],
["..vvv...",".vwlwv..","vvvvvvp.","ppppppp.","..www...",".wywyg..","..ggg..."],
["...yy...","y..ww..y","yywywwyy","gyyyyyyg",".gyrryg.",".gggggg.",".yyyyyy."],
["...cc...","..cwwc..",".cwwllc.","cllwlllc",".cllllc.","..cllc..","...cc..."],
]
colors=dict(w="fffdda",r="f34f67",l="ffb5a2",d="822f50",s="351f40",v="d388ff",p="7547a8",y="ffcb63",g="b86a40",c="67fadd")
im=Image.new("RGBA",(8*len(icons),8))
for i,icon in enumerate(icons):
    for y,row in enumerate(icon):
        for x,k in enumerate(row):
            if k!=".": ImageDraw.Draw(im).point((i*8+x,y),"#"+colors[k])
im.save(path/"icons.png")
im=Image.new("RGBA",(72,16*7))
p=ImageDraw.Draw(im)
for i,(a,b,c) in enumerate([("187994","35e9a6","deffcd"),("305583","7ec3f4","f2ffff"),("924638","ff9249","ffed97"),("64347e","e17cec","ffdbff")]):
    y=8+i*16
    def poly(col,*pts):
        p.polygon([(u,v+y) for u,v in pts],"#"+col)
    def bar(col,x,w,h):
        p.rectangle((x,y-h,x+w,y+h),"#"+col)
    if i==0:
        poly(a,(0,-3),(16,-4),(27,-2),(37,0),(16,4),(0,3))
        poly(b,(0,-3),(16,-3),(36,0),(8,2))
        poly(c,(17,-2),(26,-2),(36,0))
    else:
        bar("1c1431",0,20,2)
        bar("ae6246",1,19,1)
        bar("ffd471",2,2,2)
        if i==1:
            poly(a,(10,-4),(33,-3),(46,-7),(40,0),(31,4),(10,4))
            poly(b,(10,-3),(35,-2),(45,-6),(32,2),(10,2))
            poly(c,(10,1),(32,1),(45,-6),(34,3),(10,4))
            bar("ffbd67",9,3,6)
        elif i==2:
            bar("452439",6,52,2)
            bar("e9b971",6,52,1)
            for k in [46,52]:
                poly(a,(k,-6),(k+10,0),(k,6),(k+3,0))
            poly(b,(48,0),(54,-4),(68,0),(54,4))
            poly(c,(48,0),(54,-4),(68,0))
        else:
            poly(a,(16,0),(25,-7),(34,0),(25,7))
            poly(b,(19,0),(25,-6),(33,0),(25,6))
            poly(c,(23,0),(26,-4),(29,0),(26,4))
# Two matching knives, a brass sunburst hammer and a three-leaf fan.
y=8+4*16
for shift in [-3,3]:
    y+=shift
    bar("346c77",1,10,1)
    bar("ffda82",8,2,3)
    poly("148b92",(11,-2),(24,-1),(33,-4),(25,2),(11,2))
    poly("9fffe5",(11,-2),(23,-1),(33,-4),(21,0),(11,1))
    y-=shift
y+=16
bar("873a39",1,37,2)
bar("ffb14d",1,37,0)
bar("ffdd84",3,2,2)
bar("a43736",29,16,6)
bar("ff7c46",30,14,5)
for x in [28,43]: bar("ffd16b",x,3,7)
poly("cf3840",(31,0),(37,-6),(43,0),(37,6))
poly("fff9ad",(33,0),(37,-4),(41,0),(37,4))
y+=16
bar("945bb4",1,16,1)
for tip in [-5,5,0]:
    x=34-abs(tip)
    poly("8546b1",(12,0),(20,tip-2),(x,tip),(20,tip+2))
    poly("ffc7ff",(12,0),(22,tip-1),(x,tip))
poly("ffda82",(8,0),(13,-4),(18,0),(13,4))
im.save(path/"weapons.png")

# Inline controls share the HUD font, with a 13px face and a 1px shadow.
# Pack tightly, recording each advance so the game can center mixed prompts.
buttons={}
ink="#10192d"
rim="#abc8e0"
white="#fff6da"
gold="#ffda82"

def button(name,width):
    global pen, width_px
    width_px=width
    buttons[name]=Image.new("RGBA",(width,14))
    pen=ImageDraw.Draw(buttons[name])

def letters(text,color):
    x=(width_px-len(text)*6+1)//2
    for ch in text:
        for y,bits in enumerate(bytes.fromhex(alphabet[ch])):
            for j in range(5):
                if bits&(16>>j): pen.point((x+j,3+y),color)
        x+=6

def cap():
    r=width_px-1
    pen.rounded_rectangle((0,0,r,13),2,fill="#465e80")
    pen.rounded_rectangle((0,0,r,11),2,fill="#263958",outline=rim)
    pen.line((2,0,r-2,0),white)

for key in ["J","K","L","Q","E","X","P","M","R","N","1","2","3","V","F2","F","4"]:
    button(key,17 if len(key)>1 else 13)
    cap()
    letters(key,white)
button("shift",17)
cap()
pen.polygon([(3,6),(8,1),(13,6),(10,6),(10,10),(6,10),(6,6)],white)
button("space",23)
cap()
pen.line([(4,5),(4,8),(18,8),(18,5)],white)
button("enter",17)
cap()
pen.line([(12,3),(12,7),(4,7)],white)
pen.line([(6,4),(3,7),(6,10)],white)
button("arrows",23)
cap()
for pts in [[(2,6),(5,3),(5,9)],[(20,6),(17,3),(17,9)],
            [(11,2),(8,5),(14,5)],[(11,10),(8,7),(14,7)]]:
    pen.polygon(pts,white)
button("down",13)
cap()
pen.line((6,3,6,9),white)
pen.line([(3,6),(6,9),(9,6)],white)

def disk(color,border):
    pen.ellipse((0,1,12,13),fill="#334561")
    pen.ellipse((0,0,12,12),fill=color,outline=border)

for name,color in [("cross","#80c6ff"),("square","#ff94cc"),("circle","#ff827e"),("triangle","#64ffc4")]:
    button(name,13)
    disk(ink,rim)
    if name=="cross":
        for x in range(3,10):
            pen.line((x,max(3,x-1),x,min(9,x+1)),color)
            pen.line((x,max(3,11-x),x,min(9,13-x)),color)
    elif name=="triangle": pen.line([(6,2),(11,9),(2,9),(6,2)],color,width=2)
    elif name=="square": pen.rectangle((3,3,9,9),outline=color,width=2)
    else: pen.ellipse((2,2,10,10),outline=color,width=2)
for ch,color,edge in [("A","#74e985","#c7ffb3"),("B","#ff7a69","#ffc09b"),("X","#61bbff","#bceaff"),("Y","#ffcd48","#fff7a4")]:
    button("xbox_"+ch,13)
    disk(color,edge)
    letters(ch,ink)
for name in ["L1","R1","LB","RB","LT","L2","RT","R2"]:
    button(name,19)
    pts=[(3,0),(15,0),(18,3),(18,10),(16,12),(2,12),(0,10),(0,3)]
    if name in ["L2","LT","R2","RT"]:
        pts=[(3,0),(13,0),(18,5),(18,11),(17,12),(1,12),(0,11),(0,3)]
    if name in ["R2","RT"]: pts=[(18-x,y) for x,y in pts]
    pen.polygon([(x,y+1) for x,y in pts],"#405779")
    pen.polygon(pts,"#d7e8f3",outline="#f9f9ed")
    pen.line((2,11,16,11),rim)
    letters(name,ink)

for name in ("R3","RS"):
    button(name,17)
    pen.ellipse((0,1,16,13),fill="#425b7c",outline=rim)
    pen.ellipse((0,0,16,12),fill="#223753",outline=white)
    letters(name,white)
button("menu",13)
disk("#243655",rim)
for y in (4,6,8): pen.line((3,y,9,y),white)
button("view",15)
pen.rectangle((0,1,9,9),outline=rim,width=2)
pen.rectangle((4,4,14,12),fill=ink,outline=white,width=2)
button("create",15)
pen.line((7,0,7,4),white,width=2)
pen.line((1,3,4,6),white,width=2)
pen.line((13,3,10,6),white,width=2)
pen.rounded_rectangle((1,8,13,12),2,fill=rim,outline=white)
for name in ("stick","stick_up","stick_down","scroll"):
    button(name,15 if name=="stick" else 23)
    pen.ellipse((0,2,14,13),fill="#425b7c",outline=rim)
    pen.ellipse((1,0,13,11),fill="#223753",outline=white)
    pen.ellipse((3,2,11,9),outline="#637fa2")
    pen.line([(6,3),(6,8),(9,8)],white)
    if name in ("stick_up","scroll"):
        pen.polygon([(19,0),(16,4),(22,4)],gold)
        if name=="stick_up": pen.rectangle((18,4,20,10),gold)
    if name in ("stick_down","scroll"):
        pen.polygon([(19,12),(16,8),(22,8)],gold)
        if name=="stick_down": pen.rectangle((18,2,20,8),gold)

atlas=Image.new("RGBA",(sum(b.width for b in buttons.values()),14))
metrics={}
x=0
for name,b in buttons.items():
    atlas.paste(b,(x,0))
    metrics[name]=[x,b.width]
    x+=b.width
atlas.save(path/"buttons.png")
(path/"buttons.json").write_text(json.dumps(metrics)+"\n")
