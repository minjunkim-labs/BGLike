"""Shared drawing kit for the BGLike icons (#1010). Requires Pillow; no generative model and no input image.

The style follows the unit sprites (docs/design/pixel-art.md 아이콘): 1px #090B0E outline on every outer edge,
dark inner lines between parts, light from the upper left, three or four shades per material taken from the
32-colour unit palette (palettes/unit_palette.hex), and each material shaded in clean stepped bands (ramp(), rim(), solid glow()) like the unit sprites, no dither.
Drawing functions paint onto the module canvas; call canvas(), draw, then finish() to get the outlined image.
The shapes started as Codex studies (2026-12-17) and were revised by Claude for #1010.
"""
from pathlib import Path

from PIL import Image, ImageDraw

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


def restore(base):
    global im,d
    im=base
    d=ImageDraw.Draw(im)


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


def brawn():
    fist(5,3,5)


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


def _band(pts, w, c):
    for (x0,y0),(x1,y1) in zip(pts,pts[1:]):
        d.line((x0,y0,x1,y1),colors[c],width=w)
    for x,y in pts:
        r=(w-1)/2
        if r>0.6:
            d.ellipse((x-r,y-r,x+r,y+r),colors[c])


def outline():
    pixels = im.load()
    for x in range(im.width):
        for y in range(im.height):
            if pixels[x,y][3] and pixels[x,y][:3] != (9,11,14):
                for i,j in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
                    if 0<=i<im.width and 0<=j<im.height and not pixels[i,j][3]:
                        d.point((i,j),colors[0])
    return im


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


def finish(shade=False):
    """Rim-shade skin, leather and metal edges (shade=True), then outline."""
    if shade:
        rim()
    return outline()


def ramp(c, dark, light, dw=2, lw=1):
    """Light a part: pixels of colour c within dw px of its lower-right edge become dark, within lw px of its
    upper-left edge become light. Parts split by other colours (inner lines) each get their own bands."""
    src=im.copy(); sp=src.load(); col=sp
    key=tuple(bytes.fromhex(PALETTE[c]))+(255,)
    def out(x,y):
        return not (0<=x<src.width and 0<=y<src.height) or col[x,y]!=key
    for x in range(src.width):
        for y in range(src.height):
            if sp[x,y]!=key: continue
            if any(out(x+i,y+i) or out(x+i,y) or out(x,y+i) for i in range(1,dw+1)):
                d.point((x,y),colors[dark])
            elif any(out(x-i,y-i) or out(x-i,y) or out(x,y-i) for i in range(1,lw+1)):
                d.point((x,y),colors[light])


def glow(c, light, box):
    """Paint the pixels of colour c inside a smaller solid ellipse (about 60% of box, toward its upper left) with
    light: one clean light band, no checker."""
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
