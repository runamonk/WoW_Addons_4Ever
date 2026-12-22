from PIL import Image,ImageDraw,ImageFilter,ImageChops
from pathlib import Path
from math import pi,sin,cos
dest=Path(r'C:\Code\WoW_Addons_4Ever\DaylightUIPlugin_Quest\Media')
dest.mkdir(exist_ok=True)
S=4
def shape():
    return Image.new('L',(128*S,128*S))
def poly(m,points,c=255):
    ImageDraw.Draw(m).polygon([(round(x*S),round(y*S)) for x,y in points],fill=c)
def circle(m,x,y,r,c=255):
    ImageDraw.Draw(m).ellipse(((x-r)*S,(y-r)*S,(x+r)*S,(y+r)*S),fill=c)
def expand(m,r):
    return m.filter(ImageFilter.MaxFilter(2*int(S*r)+1))
def curve(points):
    out=[points[0]]
    for seg in points[1:]:
        if len(seg)==2:out.append(seg);continue
        a,b=out[-1];c,d,e,f,g,h=seg
        for i in range(1,21):
            t=i/20;u=1-t
            out.append((a*u**3+3*c*t*u*u+3*e*u*t*t+g*t**3,b*u**3+3*d*t*u*u+3*f*u*t*t+h*t**3))
    return out
icons=[]
def save(name,m,color,solid=None):
    edge=expand(solid or m,6).filter(ImageFilter.GaussianBlur(1.1*S))
    halo=edge.filter(ImageFilter.GaussianBlur(3*S))
    bg=Image.new('RGBA',m.size,(21,14,11,0))
    bg.putalpha(ImageChops.lighter(edge,halo))
    ink=Image.new('RGBA',m.size,color)
    ink.putalpha(m)
    bg=Image.alpha_composite(bg,ink).resize((128,128),Image.Resampling.LANCZOS)
    bg.save(dest/(name+'.png'))
    icons.append(bg)
m=shape()
poly(m,[(49,14),(79,14),(73,76),(55,76)])
circle(m,64,102,12)
save('offer',m,'#ffffff')
m=shape()
poly(m,curve([(29,24),(42,10,91,3,99,34),(107,66,71,65,73,81),(52,81),(50,53,78,55,76,39),(75,28,51,31,39,42)]))
circle(m,63,103,11)
save('turnin',m,'#ffffff')
m=shape()
poly(m,curve([(42,48),(29,60,14,82,18,96),(22,113,46,111,64,111),(82,111,106,113,110,96),(114,82,99,60,86,48)]))
poly(m,[(47,32),(34,13),(53,16),(63,12),(73,16),(95,13),(81,32)])
poly(m,[(40,36),(88,36),(88,44),(40,44)])
poly(m,curve([(32,92),(30,79,40,64,52,58),(44,70,42,79,42,92)]),0)
save('collect',m,'#f6ae34')
m=shape()
poly(m,[(14,12),(37,19),(85,69),(69,85),(19,37)])
poly(m,[(58,95),(95,58),(104,67),(67,104)])
poly(m,[(81,93),(93,81),(112,100),(100,112)])
circle(m,105,105,9)
other=m.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
base=ImageChops.lighter(m,other)
m=ImageChops.lighter(ImageChops.subtract(m,expand(other,2.5)),other)
save('defeat',m,'#f2614c',base)
m=shape()
circle(m,64,64,39)
for n in range(8):
    t=n*pi/4
    poly(m,[(64+x*cos(t)-y*sin(t),64+x*sin(t)+y*cos(t)) for x,y in [(30,-12),(51,-9),(51,9),(30,12)]])
circle(m,64,64,18,0)
save('interact',m,'#50ceca')
m=shape()
circle(m,64,64,45)
circle(m,64,64,34,0)
needle=shape()
poly(needle,[(102,22),(78,78),(26,106),(50,50)])
base=ImageChops.lighter(m,needle)
m=ImageChops.lighter(ImageChops.subtract(m,expand(needle,2.5)),needle)
circle(m,64,64,7,0)
save('explore',m,'#a4dd79',base)
# Zone services: mailbox, auction gavel, class trainer book (tinted in game), profession anvil, toolbar signpost.
m=shape()
ImageDraw.Draw(m).ellipse((10*S,26*S,92*S,82*S),fill=255)
poly(m,[(10,54),(92,54),(92,84),(10,84)])
poly(m,[(44,84),(58,84),(58,116),(44,116)])
poly(m,[(28,106),(74,106),(74,116),(28,116)])
poly(m,[(24,36),(30,34),(30,84),(24,84)],0)
poly(m,[(102,18),(110,18),(110,70),(102,70)])
poly(m,[(110,18),(124,18),(124,34),(110,34)])
save('mailbox',m,'#7fb8f0')
m=shape()
def turned(points,cx,cy,t):
    return [(cx+(x-cx)*cos(t)-(y-cy)*sin(t),cy+(x-cx)*sin(t)+(y-cy)*cos(t)) for x,y in points]
poly(m,turned([(30,32),(82,32),(82,60),(30,60)],56,46,-pi/4))
poly(m,turned([(50,46),(62,46),(62,116),(50,116)],56,46,-pi/4))
poly(m,[(14,100),(70,100),(70,114),(14,114)])
save('auction',m,'#f0cf5a')
m=shape()
poly(m,[(10,34),(60,44),(60,108),(10,98)])
poly(m,[(118,34),(68,44),(68,108),(118,98)])
poly(m,[(20,52),(50,58),(50,63),(20,57)],0)
poly(m,[(20,68),(50,74),(50,79),(20,73)],0)
poly(m,[(108,52),(78,58),(78,63),(108,57)],0)
poly(m,[(108,68),(78,74),(78,79),(108,73)],0)
save('trainer',m,'#ffffff')
m=shape()
poly(m,curve([(6,40),(14,52,28,56,34,56),(34,40)]))
poly(m,[(30,36),(116,36),(116,54),(98,58),(86,72),(86,84),(100,98),(100,112),(26,112),(26,98),(42,84),(42,72),(34,58)])
save('profession',m,'#e59a5c')
m=shape()
poly(m,[(58,14),(70,14),(70,118),(58,118)])
poly(m,[(24,24),(96,24),(112,38),(96,52),(24,52)])
poly(m,[(104,62),(32,62),(16,76),(32,90),(104,90)])
save('services',m,'#ffffff')
m=shape()
d=ImageDraw.Draw(m)
d.ellipse((26*S,8*S,102*S,120*S),fill=255)
d.ellipse((36*S,20*S,92*S,108*S),fill=0)
for i in range(160):
    t=i/159*3*pi
    r=4+26*i/159
    circle(m,64+r*cos(t),64+1.35*r*sin(t),4.5)
save('portal',m,'#a98bff')
m=shape()
ImageDraw.Draw(m).ellipse((36*S,60*S,92*S,110*S),fill=255)
for x,y,r in [(26,52,12),(48,28,13),(80,28,13),(102,52,12)]:
    circle(m,x,y,r)
save('pet',m,'#9bd65c')
preview=Image.new('RGB',(128*len(icons),210),'#cfa15d')
ImageDraw.Draw(preview).rectangle((0,158,128*len(icons),210),fill='#485c96')
for n,icon in enumerate(icons):
    if n<2: icon=ImageChops.multiply(icon,Image.new('RGBA',icon.size,'#ffda31'))
    for y,size in [(0,128),(132,22),(169,18)]:
        small=icon.resize((size,size),Image.Resampling.LANCZOS)
        preview.paste(small,(n*128+(128-size)//2,y),small)
preview.save(Path(__file__).with_name('qa_preview.png'))
