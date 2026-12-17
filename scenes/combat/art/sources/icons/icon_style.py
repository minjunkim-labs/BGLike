"""Shared drawing kit for the BGLike icons (#1010). Requires Pillow; no generative model and no input image.

The style follows the unit sprites (docs/design/pixel-art.md 아이콘): 1px #090B0E outline on every outer edge,
dark inner lines between parts, light from the upper left, three or four shades per material taken from the
32-colour unit palette (palettes/unit_palette.hex), and each material shaded in clean stepped bands (ramp(), rim(), solid glow()) like the unit sprites, no dither.
Drawing functions paint onto the module canvas; call canvas(), draw, then finish() to get the outlined image.
The shapes started as Codex studies (2026-12-17) and were revised by Claude for #1010.
"""
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

PALETTE_FILE = Path(__file__).resolve().parent.parent / "palettes" / "unit_palette.hex"


PALETTE = PALETTE_FILE.read_text().split()


colors = ['#'+c for c in PALETTE]


def canvas(size=48):
    global im, d
    im = Image.new('RGBA', (size, size))
    d = ImageDraw.Draw(im)


def poly(c, *xy):
    d.polygon(xy, colors[c])


def line(c, *xy):
    d.line(xy, colors[c])


def oval(c, *box):
    d.ellipse(box, colors[c])


def gem(x, y, r=3):
    poly(0,x-r-1,y,x,y-r-1,x+r+1,y,x,y+r+1)
    poly(7,x-r,y,x,y-r,x+r,y,x,y+r)
    poly(8,x-r,y,x,y-r,x+1,y,x,y+1)
    line(6,x-1,y,x,y-1)


def sword():
    poly(12,4,39,15,28,19,32,8,43)
    for i in range(5):
        x,y=5+i*2,39-i*2
        line(9,x,y,x+3,y+3)
        line(10,x,y,x+1,y+1)
        line(0,x+2,y+1,x+4,y+3)
    gem(6,41)
    poly(3,11,28,33,6,44,3,41,14,19,36)
    poly(5,11,28,33,6,44,3,17,31)
    line(6,12,27,33,6,43,3)
    poly(3,18,30,43,5,39,13,21,31)
    line(2,20,34,41,13)
    line(2,24,29,33,20)
    line(6,26,17,34,9,39,7,29,17)
    line(2,18,28,34,12)
    line(0,19,29,24,24)
    line(0,13,25,22,33)
    line(4,16,25,22,19)
    line(6,24,22,28,18)
    poly(0,5,23,10,22,22,32,25,38,24,42,20,41,17,35,11,30,5,28)
    poly(7,6,24,10,23,21,33,24,39,22,41,17,34,6,27)
    line(8,6,25,10,25,20,34,23,39)
    line(6,6,24,9,24,12,26)
    line(8,7,27,10,28)
    gem(16,31,4)
    oval(0,14,29,18,33)
    line(18,15,31,16,30,17,31,16,32)
    d.point((15,30),colors[6])


def shield(x=24,y=4,r=17,h=39):
    for i,c in enumerate([2,5,4,3,0,17,18]):
        a,b,t,z=x-r+i,x+r-i,y+i,y+h-i
        poly(c,x,t,a,t+5,a+1,t+h//3,a+4,z-9,x,z,b-4,z-9,b-1,t+h//3,b,t+5)
    line(6,x-r+1,y+6,x-1,y+1,x+8,y+4)
    line(6,x-r+2,y+9,x-r+3,y+15)
    line(3,x+r-3,y+7,x+r-4,y+14)
    poly(17,x,y+7,x+r-5,y+10,x+r-8,y+h-14,x,y+h-5)
    for s in [-1,1]:
        for u,v in [(r-3,7),(r-5,h//2),(6,h-8)]:
            oval(2,x+s*u-1,y+v-1,x+s*u+1,y+v+1)
            line(8,x+s*u-1,y+v,x+s*u,y+v-1)
    m=y+h//2-1
    for i,c in [(3,1),(2,7),(1,8)]:
        poly(c,x-i,y+6,x+i,y+6,x+i,m-i,x+r-6,m-i,x+r-7,m+i,x+i,m+i,x,y+h-5,x-i,m+i,x-r+7,m+i,x-r+6,m-i,x-i,m-i)
    line(0,x+3,y+8,x+3,m-4)
    line(0,x+2,m+5,x+1,y+h-7)
    line(6,x-1,y+7,x-1,m-2)
    line(6,x-r+7,m-1,x-2,m-1)
    gem(x,m,4)


def bottle():
    for i,c in enumerate([2,4,5,3]):
        oval(c,8+i,14+i,39-i,43-i)
    poly(4,17,10,30,10,30,17,35,22,12,22,17,16)
    poly(5,18,11,25,13,24,19,15,22,18,16)
    poly(3,27,11,30,12,30,17,33,20,27,18)
    oval(2,10,16,37,42)
    oval(19,11,17,36,41)
    poly(4,11,23,17,17,25,16,33,20,36,24,25,22,16,25)
    oval(20,12,24,33,39)
    poly(20,12,26,17,26,25,23,34,25,30,31,18,36,13,32)
    line(0,12,24,18,25,27,22,34,23)
    line(29,14,26,21,26,26,24,33,24)
    line(6,11,27,12,23,16,19,19,18)
    oval(6,14,21,17,24)
    line(0,32,36,35,32,36,27)
    line(0,12,30,14,35,18,38,25,40,30,39)
    line(5,11,31,13,35,17,38)
    line(5,36,28,36,31)
    line(6,29,36,31,35)
    for w,c in [(2,19),(1,6)]:
        poly(c,22-w,27,22+w,27,22+w,31-w,27,31-w,27,31+w,22+w,31+w,22+w,36,22-w,36,22-w,31+w,17,31+w,17,31-w,22-w,31-w)
    poly(12,17,4,29,4,28,11,18,11)
    poly(9,18,4,27,4,26,10,19,9)
    oval(10,17,3,29,6)
    line(6,19,4,23,4)
    for j,c in enumerate([0,3,5]):
        d.rounded_rectangle((14+j,9+j,33-j,15-j),2,colors[c])
    line(6,16,11,22,11)
    line(4,27,12,31,12)
    line(0,16,16,24,17,31,15)
    line(7,17,15,24,16,31,14)
    gem(29,16)


def blade(mirror=False, size=40, x=4, y=4):
    base=im
    canvas()
    sword()
    if size==40:
        for v in range(22,33):
            for u in range(6,24):
                if im.getpixel((u,v))==(9,11,14,255):
                    d.point((u,v),colors[1])
        line(2,13,25,22,33)
        line(2,19,29,24,24)
        line(3,18,28,34,12)
        line(3,24,29,33,20)
    part=outline().resize((size,size),Image.Resampling.NEAREST)
    if mirror:
        part=part.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    base.paste(part,(x,y),part)
    restore(base)


def restore(base):
    global im,d
    im=base
    d=ImageDraw.Draw(im)


def cross():
    blade(True)
    blade()
    gem(23,23,3)
    line(2,14,15,19,20)
    line(2,28,20,33,15)


def horn():
    poly(12,5,28,18,25,24,20,28,9,39,26,30,33,19,35,5,32)
    poly(7,6,28,18,26,26,17,29,10,37,26,27,32,16,33,6,31)
    poly(8,7,28,18,26,27,15,32,23,23,29,16,31,7,30)
    line(4,9,28,18,26,25,19)
    for x,y in [(6,27),(15,25),(22,21)]:
        line(2,x-1,y,x+2,y+8)
        line(3,x,y,x+3,y+8)
        line(5,x+1,y,x+3,y+6)
        line(3,x+2,y,x+5,y+7)
    poly(19,16,33,22,31,26,42,21,39,18,43)
    line(20,18,34,19,39,21,36,24,39)
    gem(20,32,3)
    for i,c in enumerate([0,4,5,0,12,9]):
        poly(c,26+i,10,32,7+i,39-i,14,42-i,25,36,28-i,30+i,21)
    line(6,28,11,30,18,34,23)
    line(8,37,7,39,4)
    line(8,41,11,44,9)
    line(8,43,16,44,16)


def streaks():
    for x,y,w in [(4,12,14),(8,18,17),(3,25,17),(7,34,15)]:
        poly(7,x,y,x+w,y-1,x+w,y+3)
        line(8,x+3,y,x+w-1,y)
        line(6,x+w//2,y,x+w-2,y)


def charge():
    streaks()
    shield(29,5,14,37)


def fist(x,y,w):
    # Four curled fingers, bound wrist and thumb.
    h=w*2
    poly(12,x,y+h,x+4*w,y+h,x+3*w,y+4*w,x+w,y+4*w)
    poly(10 if w==5 else 9,x+1,y+h,x+4*w-1,y+h,x+3*w,y+4*w,x+w,y+4*w)
    for i in range(4):
        a=x+i*w
        b=y+[2,0,1,3][i]
        for j,c in enumerate([1,9,10]):
            d.rounded_rectangle((a+j,b+j,a+w-j,b+h-j),2,colors[c])
        line(11,a+1,b+3,a+3,b+1)
    poly(3 if w==5 else 0,x,y+h,x+w,y+w,x+3*w,y+w+1,x+3*w,y+h,x+2*w,y+h+1,x+w,y+3*w)
    poly(9,x+1,y+h,x+w,y+w+1,x+3*w-1,y+w+2,x+3*w-1,y+h-1,x+2*w,y+h,x+w,y+3*w-2)
    if w==5:
        line(0,x+w,y+w,x+3*w,y+w+1)
    line(11,x+2,y+h,x+w,y+w+2,x+2*w,y+w+2)
    for j,c in enumerate([0,3,4]):
        d.rectangle((x+j,y+3*w+j,x+4*w-j,y+5*w-j),colors[c])
    line(5,x+2,y+3*w+2,x+3*w,y+3*w+2)
    gem(x+2*w,y+4*w,w-2)


def shove():
    streaks()
    fist(15,6,7)


def brawn():
    fist(5,3,5)


def opportunity():
    blade(size=35,x=2,y=10)
    poly(19,30,4,40,4,36,21,31,21)
    poly(20,31,5,38,5,34,19,32,19)
    line(0,31,6,32,16)
    line(9,32,6,33,15)
    gem(33,27)
    line(8,41,15,44,12)


def counter():
    blade(True,35,2,10)
    poly(12,12,12,23,6,35,8,41,15,41,25,44,25,37,35,29,24,34,24,34,17,28,12)
    poly(7,12,12,23,6,34,8,40,15,40,26,43,26,37,33,31,25,35,25,35,16,28,11)
    poly(8,13,12,23,6,33,8,39,15,39,27,41,27,37,31,33,26,36,26,36,16,28,10)
    line(0,35,17,35,24)
    line(0,15,11,23,7,32,8,37,13)


def phalanx():
    for x in (6,15,24):
        line(7,x,7,x,25)
        poly(3,x,3,x-3,10,x+3,10)
        line(6,x,4,x-2,9)
    for x,y in [(8,12),(23,12),(15,14)]:
        for i,c in enumerate([4,5,2,17]):
            poly(c,x-5+i,y+i,x+5-i,y+i,x+5-i,y+10-i,x,y+14-i,x-5+i,y+10-i)
        line(5,x-4,y+1,x+3,y+1)
        gem(x,y+6,2)
        line(7,x-2,y+6,x+2,y+6)
        line(8,x-1,y+5,x+1,y+5)


def texture(rate, extra=None):
    """Retired: the icons now use smooth stepped bands like the unit sprites (no dithered flats).
    Kept as a no-op so old calls still work; rate and extra are ignored."""
    return
    # Old dither, kept for reference: leather and skin tones (9,10,13,14) stayed smooth.
    shades = {1:2,2:3,3:2,4:3,5:4,6:5,7:8,8:7,17:18,18:17,19:20,20:19,25:26,26:25,29:20,31:26}
    shades.update(extra or {})
    rgb = [bytes.fromhex(c) for c in PALETTE]
    for x in range(im.width):
        for y in range(im.height):
            p=im.getpixel((x,y))
            if not p[3]:
                continue
            k=rgb.index(bytes(p[:3]))
            if k not in shades:
                continue
            same=sum(im.getpixel(t)==p for t in ((x+1,y),(x-1,y),(x,y-1),(x,y+1)))
            if ((x*137+y*311+x*y*73)**2 % 997) < rate*same:
                d.point((x,y),colors[shades[k]])


def _band(pts, w, c):
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
        d.line((x0,y0,x1,y1),colors[c],width=w)
    for x,y in pts:
        r=(w-1)/2
        if r>0.6:
            d.ellipse((x-r,y-r,x+r,y+r),colors[c])


def sweep():
    # Wide crescent slash (gold-cream) with a sword finishing the swing at lower left.
    m=Image.new('L',(48,48),0); md=ImageDraw.Draw(m)
    md.ellipse((3,3,45,45),255); md.ellipse((7,0,49,40),0)
    m2=Image.new('L',(48,48),0); ImageDraw.Draw(m2).polygon([(0,10),(48,10),(48,48),(0,48)],255)
    m=ImageChops.multiply(m,m2)
    im.paste(colors[8],(0,0),m)
    edge=Image.new('L',(48,48),0); ImageDraw.Draw(edge).ellipse((5,3,46,43),255)
    im.paste(colors[30],(0,0),ImageChops.multiply(m,edge))
    edge2=Image.new('L',(48,48),0); ImageDraw.Draw(edge2).ellipse((6,2,47,42),255)
    im.paste(colors[6],(0,0),ImageChops.multiply(m,edge2))
    blade(size=33,x=1,y=14)


def jump():
    # Leather boot in side view, steel cuff, gold buckle, dust puffs under the sole.
    poly(12,13,4,27,4,27,21,38,23,42,27,41,31,12,31)
    poly(13,14,5,26,5,26,22,38,24,41,27,40,30,13,30)
    poly(14,15,6,18,6,18,21,16,29,15,29)
    line(11,15,7,15,26)
    line(12,25,10,25,21)
    line(12,26,22,30,23)
    line(14,29,25,36,25,39,27)
    line(11,31,26,34,26)
    line(12,19,13,23,14)
    line(12,19,24,23,26,26,26)
    line(14,20,25,23,27)
    for y in (12,15,18):
        line(6,22,y,25,y-1)
        line(4,22,y+1,24,y)
    for j,c in enumerate([0,3,4]):
        d.rectangle((12+j,3+j,28-j,9-j),colors[c])
    line(5,14,5,24,5)
    line(6,15,5,19,5)
    line(2,15,7,26,7)
    gem(18,21,2)
    poly(0,11,30,43,30,43,34,11,34)
    poly(2,12,31,42,31,42,33,12,33)
    line(4,13,31,30,31)
    line(1,13,33,42,33)
    for cx,cy,r in [(14,40,3),(24,42,3),(34,40,3)]:
        oval(5,cx-r,cy-r+1,cx+r,cy+r-1)
        oval(6,cx-r+1,cy-r+1,cx+r-2,cy)
    line(8,19,37,18,44)
    line(8,29,37,30,44)


def outline():
    pixels = im.load()
    for x in range(im.width):
        for y in range(im.height):
            if pixels[x,y][3] and pixels[x,y][:3] != (9,11,14):
                for i,j in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
                    if 0<=i<im.width and 0<=j<im.height and not pixels[i,j][3]:
                        d.point((i,j),colors[0])
    return im


def bow(gusts=True):
    """Diagonal bow, string lower left to upper right, limb bulging up-left. No arrow."""
    A=(39.0,6.0); B=(6.0,39.0)
    nx,ny=-0.7071,-0.7071
    def P(t,off=0.0):
        s=math.sin(math.pi*t)
        bend=13.0*s**0.8 - 2.2*s**6
        return (A[0]+(B[0]-A[0])*t+nx*(bend+off), A[1]+(B[1]-A[1])*t+ny*(bend+off))
    ts=[i/40 for i in range(41)]
    line(5,int(A[0]),int(A[1]),int(B[0]),int(B[1]))
    _band([P(t,0.4) for t in ts],9,0)
    _band([P(t,0.4) for t in ts[1:-1]],7,12)
    _band([P(t,0.9) for t in ts[2:-2]],4,13)
    _band([P(t,1.3) for t in ts[3:-3]],2,7)
    _band([P(t,1.9) for t in ts[6:-6]],1,8)
    _band([P(t,-1.6) for t in ts[4:-4]],1,0)
    for t0 in (0.25,0.75):
        x,y=P(t0,0.0)
        _band([P(t0-0.025,-2.6),P(t0+0.025,2.6)],2,25)
        line(26,*map(round,P(t0-0.025,-1)),*map(round,P(t0-0.025,1)))
    for k in range(-3,4):
        x,y=P(0.5+k*0.012,0.0)
        oval(13,x-2,y-2,x+2,y+2)
    line(0,*map(round,P(0.43,-2.5)),*map(round,P(0.43,2.5)))
    line(0,*map(round,P(0.57,-2.5)),*map(round,P(0.57,2.5)))
    x,y=P(0.5,1.0); d.point((round(x),round(y)),colors[14])
    gem(int(A[0]),int(A[1]),2)
    gem(int(B[0]),int(B[1]),2)
    if not gusts:
        return
    for cx,cy,r in [(33,30,6),(24,38,5)]:
        d.arc((cx-r-1,cy-r-1,cx+r+1,cy+r+1),180,450,colors[0],width=5)
        d.arc((cx-r,cy-r,cx+r,cy+r),180,450,colors[25],width=3)
        d.arc((cx-r+1,cy-r+1,cx+r-1,cy+r-1),200,400,colors[26],width=1)
        d.point((cx,cy-r+1),colors[31])
        line(25,cx-r,cy,cx-r-6,cy+6)
        line(26,cx-r+1,cy+1,cx-r-4,cy+6)
    line(26,40,24,45,24)
    line(31,41,24,44,24)


RIM = {9:(12,10),10:(9,11),11:(10,11),13:(12,14),14:(13,27),7:(13,8),8:(7,6),3:(2,4),4:(3,5)}


def rim(keys=RIM):
    # Light from top-left: edge pixels facing down/right go one shade darker,
    # edge pixels facing up/left go one shade lighter. Gives clean shade bands, no speckle.
    rgb=[bytes.fromhex(c) for c in PALETTE]
    src=im.copy(); sp=src.load()
    def k(x,y):
        if not (0<=x<src.width and 0<=y<src.height): return None
        p=sp[x,y]
        return rgb.index(bytes(p[:3])) if p[3] else None
    for x in range(src.width):
        for y in range(src.height):
            c=k(x,y)
            if c not in keys: continue
            dark=any(k(x+i,y+j)!=c for i,j in ((1,0),(0,1),(1,1)))
            lite=any(k(x+i,y+j)!=c for i,j in ((-1,0),(0,-1)))
            if dark and not lite: d.point((x,y),colors[keys[c][0]])
            elif lite and not dark: d.point((x,y),colors[keys[c][1]])



def point(c, x, y):
    d.point((x, y), colors[c])


def arc(c, box, start, end, width=1):
    d.arc(box, start, end, colors[c], width=width)


def finish(rate=65, shade=False, extra=None):
    """Rim-shade skin, leather and metal edges (shade=True), then outline. No dither: rate and extra are ignored
    (kept so the draw scripts' calls stay the same)."""
    if shade:
        rim()
    return outline()


def ramp(c, dark, light, dw=2, lw=1, mix=0):
    """Light a part: pixels of colour c within dw px of its lower-right edge become dark, within lw px of its
    upper-left edge become light. mix is ignored (it used to add a dark/mid checker; the icons no longer dither).
    Parts split by other colours (inner lines) each get their own bands."""
    mix = 0
    src=im.copy(); sp=src.load(); col=sp
    key=tuple(bytes.fromhex(PALETTE[c]))+(255,)
    def out(x,y):
        return not (0<=x<src.width and 0<=y<src.height) or col[x,y]!=key
    for x in range(src.width):
        for y in range(src.height):
            if sp[x,y]!=key: continue
            if any(out(x+i,y+i) or out(x+i,y) or out(x,y+i) for i in range(1,dw+1)):
                d.point((x,y),colors[dark])
            elif (x+y)%2 and any(out(x+i,y+i) for i in range(1,dw+mix+1)):
                d.point((x,y),colors[dark])
            elif any(out(x-i,y-i) or out(x-i,y) or out(x,y-i) for i in range(1,lw+1)):
                d.point((x,y),colors[light])


def glow(c, light, box, step=2):
    """Paint the pixels of colour c inside a smaller solid ellipse (about 60% of box, toward its upper left) with
    light: one clean light band, no checker. step is ignored (it used to set the checker density)."""
    x0, y0, x1, y1 = box
    cx, cy, rx, ry = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
    cx, cy, rx, ry = cx - rx * 0.15, cy - ry * 0.15, max(rx * 0.6, 1), max(ry * 0.6, 1)
    key = tuple(bytes.fromhex(PALETTE[c])) + (255,)
    for x in range(int(x0), int(x1) + 1):
        for y in range(int(y0), int(y1) + 1):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1 and im.getpixel((x, y)) == key:
                point(light, x, y)


def palette_rgb():
    return [tuple(bytes.fromhex(c)) for c in PALETTE]


def check_palette(image):
    """Every opaque pixel is a unit palette colour at full alpha."""
    allowed = set(palette_rgb())
    # getdata is deprecated from Pillow 12.1; get_flattened_data is not in older Pillow.
    pixels = image.get_flattened_data() if hasattr(image, "get_flattened_data") else image.getdata()
    for r, g, b, a in pixels:
        if a and (a != 255 or (r, g, b) not in allowed):
            return False
    return True
