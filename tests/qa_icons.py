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
preview=Image.new('RGB',(768,210),'#cfa15d')
ImageDraw.Draw(preview).rectangle((0,158,768,210),fill='#485c96')
for n,icon in enumerate(icons):
    if n<2: icon=ImageChops.multiply(icon,Image.new('RGBA',icon.size,'#ffda31'))
    for y,size in [(0,128),(132,22),(169,18)]:
        small=icon.resize((size,size),Image.Resampling.LANCZOS)
        preview.paste(small,(n*128+(128-size)//2,y),small)
preview.save(Path(__file__).with_name('qa_preview.png'))
