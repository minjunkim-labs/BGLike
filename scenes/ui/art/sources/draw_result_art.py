#!/usr/bin/env python3
"""Draw the result window emblems and their soft glows (#1083, docs/design/pixel-art.md, 결과 창 절).

Usage: python3 scenes/ui/art/sources/draw_result_art.py <output-directory>
Writes <output-directory>/{victory,defeat,graduated}.png (128x92) and {victory,defeat,graduated}_glow.png (256x184).

Requires Pillow, like the icon scripts, and draws with their kit (scenes/combat/art/sources/icons/icon_style.py): 1px
#090B0E outline, light from the upper left, 32-colour unit palette. No generative model and no input image. Shown at
0.5 scale like the units, so one texel is half a logical px. The three outcomes differ by shape, not only by colour:
victory is a whole shield on crossed swords, defeat a split grey shield with a broken sword, act 3 completion the
victory emblem under a crown. The glow is one hue whose alpha falls in a few flat steps, the same look as the effect
glows (#1045).
"""

import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "combat/art/sources/icons"))
import icon_style as k  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

SIZE = (128, 92)
GLOW_SIZE = (256, 184)
CENTER = (64, 46)
# The canvas has an even size, so no pixel sits at the exact centre and the top level never appears: 6 visible steps.
GLOW_LEVELS = 7
# Unit palette indexes: (dark, mid, light) of each material.
GOLD = (7, 8, 30)
GLOWS = {"victory": ((229, 169, 82), 0.50), "defeat": ((190, 90, 100), 0.34), "graduated": ((255, 229, 154), 0.62)}


def new_canvas():
    k.im = Image.new("RGBA", SIZE)
    k.d = ImageDraw.Draw(k.im)


def paste_outlined(base):
    """Outline what is on the canvas and put it over base, which becomes the canvas again."""
    part = k.outline()
    base.alpha_composite(part)
    k.restore(base)


def layer(draw):
    base = k.im
    new_canvas()
    draw()
    paste_outlined(base)


def place(points, origin, angle, mirror=False):
    """Points given along a sword (x along the blade, y across it) as canvas coordinates."""
    ca, sa = math.cos(angle), math.sin(angle)
    out = []
    for x, y in points:
        px, py = origin[0] + x * ca - y * sa, origin[1] + x * sa + y * ca
        out += [round(SIZE[0] - 1 - px) if mirror else round(px), round(py)]
    return out


def sword(origin, angle, mirror=False, length=62, blade=(5, 6, 4), hilt=GOLD, broken=False):
    def p(c, *points):
        k.poly(c, *place(points, origin, angle, mirror))
    dark, mid, light = blade[2], blade[0], blade[1]
    end = length * 0.45 if broken else length
    if broken:
        p(mid, (0, -5), (end, -5), (end - 5, -1), (end + 3, 2), (end - 3, 5), (0, 5))
        p(light, (0, -5), (end, -5), (end - 4, -2), (0, -1))
    else:
        p(mid, (0, -5), (end - 8, -5), (end, 0), (end - 8, 5), (0, 5))
        near, far = (-5, 0) if not mirror else (0, 5)
        p(light, (0, near), (end - 8, near), (end, 0), (end - 8, far), (0, far))
        p(dark, (0, 5 if not mirror else -5), (end - 8, 5 if not mirror else -5), (end - 4, 2 if not mirror else -2),
          (0, 2 if not mirror else -2))
    p(14, (-14, -2), (0, -2), (0, 2), (-14, 2))
    p(hilt[1], (-4, -13), (1, -13), (1, 13), (-4, 13))
    p(hilt[0], (-4, -13), (-3, -13), (-3, 13), (-4, 13))
    x, y = place([(-15, 0)], origin, angle, mirror)
    k.oval(hilt[0], x - 4, y - 4, x + 4, y + 4)
    k.oval(hilt[1], x - 4, y - 4, x + 3, y + 3)
    k.oval(hilt[2], x - 3, y - 3, x, y)


def leaf(x, y, angle, side, shades, length=13, width=3.4):
    """One pointed leaf from (x, y): a lit half and a shaded half split by its midrib."""
    dark, mid, light = shades
    dx, dy = side * math.cos(angle), -math.sin(angle)
    nx, ny = dy * width, -dx * width
    if ny > 0:
        nx, ny = -nx, -ny
    tip = (x + dx * length, y + dy * length)
    near, far = (x + dx * length * 0.3, y + dy * length * 0.3), (x + dx * length * 0.65, y + dy * length * 0.65)
    k.poly(light if side < 0 else mid, x, y, near[0] + nx, near[1] + ny, far[0] + nx, far[1] + ny, *tip)
    k.poly(mid if side < 0 else dark, x, y, near[0] - nx, near[1] - ny, far[0] - nx, far[1] - ny, *tip)


def laurel(shades, leaves=5, radius=(46, 37)):
    """Two branches rising from below the shield, open at the top. side is +1 on the right."""
    for side in (-1, 1):
        stem = []
        for step in range(21):
            angle = math.radians(-58 + step * 5)
            stem.append((CENTER[0] + side * math.cos(angle) * radius[0], CENTER[1] - math.sin(angle) * radius[1]))
        k.d.line(stem, k.colors[shades[0]], width=2)
        for index in range(leaves):
            angle = math.radians(-46 + index * 21)
            x, y = CENTER[0] + side * math.cos(angle) * radius[0], CENTER[1] - math.sin(angle) * radius[1]
            leaf(x, y, angle + math.radians(38), side, shades)
            leaf(x, y, angle + math.radians(140), side, shades, 11)
        leaf(*stem[-1], math.radians(135), side, shades, 10)


def shield():
    k.shield(CENTER[0], CENTER[1] - 24, 21, 48)


def crown():
    x, y = CENTER[0], 3
    k.poly(8, x - 17, y + 4, x - 9, y + 11, x, y, x + 9, y + 11, x + 17, y + 4, x + 14, y + 20, x - 14, y + 20)
    k.poly(30, x - 16, y + 6, x - 9, y + 12, x - 1, y + 2, x - 1, y + 5, x - 9, y + 15, x - 14, y + 11)
    k.d.rectangle((x - 14, y + 17, x + 14, y + 21), k.colors[8])
    k.d.line((x - 14, y + 17, x + 14, y + 17), k.colors[30])
    k.d.line((x - 14, y + 21, x + 14, y + 21), k.colors[7])
    for dx, c in ((-9, 20), (0, 28), (9, 20)):
        k.d.rectangle((x + dx - 1, y + 18, x + dx + 1, y + 20), k.colors[c])
    for dx, dy in ((-17, 3), (0, -1), (17, 3)):
        k.d.ellipse((x + dx - 2, y + dy, x + dx + 2, y + dy + 4), k.colors[30])


def victory():
    new_canvas()
    layer(lambda: laurel(GOLD))
    for mirror in (True, False):
        layer(lambda: sword((36, 73), math.radians(-47), mirror, 84))
    layer(shield)
    return k.im


def graduated():
    victory()
    layer(crown)
    return k.im


def grey(image):
    """The same shield without its blue and gold."""
    remap = {17: 2, 18: 3, 7: 15, 8: 16, 30: 5}
    table = {tuple(bytes.fromhex(k.PALETTE[a])): tuple(bytes.fromhex(k.PALETTE[b])) for a, b in remap.items()}
    pixels = image.load()
    for y in range(image.height):
        for x in range(image.width):
            r, g, b, a = pixels[x, y]
            if a and (r, g, b) in table:
                pixels[x, y] = (*table[(r, g, b)], a)


CRACK = ((66, 18), (60, 30), (69, 38), (59, 49), (67, 58), (61, 74))


def crack_x(y):
    for (x0, y0), (x1, y1) in zip(CRACK, CRACK[1:]):
        if y0 <= y <= y1:
            return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return CRACK[0][0] if y < CRACK[0][1] else CRACK[-1][0]


def defeat():
    new_canvas()
    shield()
    grey(k.im)
    whole = k.im
    new_canvas()
    # Broken sword behind, leaning; its tip lies in front.
    layer(lambda: sword((34, 74), math.radians(-46), False, 62, (4, 5, 3), (12, 13, 14), True))
    for side in (-1, 1):
        half = Image.new("RGBA", SIZE)
        source, target = whole.load(), half.load()
        for y in range(SIZE[1]):
            edge = crack_x(y)
            for x in range(SIZE[0]):
                if source[x, y][3] and (x < edge if side < 0 else x >= edge):
                    target[x, y] = source[x, y]
        shifted = Image.new("RGBA", SIZE)
        if side < 0:
            shifted.alpha_composite(half, (0, 0), (4, 0))
        else:
            shifted.alpha_composite(half, (4, 4))
        base = k.im
        k.restore(shifted)
        paste_outlined(base)
    layer(lambda: (k.poly(5, 84, 77, 100, 70, 106, 74, 99, 78, 86, 82), k.poly(6, 84, 77, 100, 70, 103, 72, 86, 79)))
    return k.im


def glow(color, strength):
    """An ellipse of one colour whose alpha falls from the centre in GLOW_LEVELS flat steps."""
    image = Image.new("RGBA", GLOW_SIZE)
    pixels = image.load()
    cx, cy = (GLOW_SIZE[0] - 1) / 2, (GLOW_SIZE[1] - 1) / 2
    for y in range(GLOW_SIZE[1]):
        for x in range(GLOW_SIZE[0]):
            distance = math.hypot((x - cx) / cx, (y - cy) / cy)
            level = math.floor(max(0.0, 1.0 - distance) * GLOW_LEVELS) / GLOW_LEVELS
            if level > 0:
                pixels[x, y] = (*color, round(255 * strength * level * level))
    return image


EMBLEMS = {"victory": victory, "defeat": defeat, "graduated": graduated}


def main():
    if len(sys.argv) != 2:
        print("usage: draw_result_art.py <output-directory>", file=sys.stderr)
        return 2
    output = Path(sys.argv[1])
    output.mkdir(parents=True, exist_ok=True)
    for name, draw in EMBLEMS.items():
        image = draw()
        k.check_palette(image)
        image.save(output / f"{name}.png")
        glow(*GLOWS[name]).save(output / f"{name}_glow.png")
        print(json.dumps({"emblem": name, "content": image.getbbox()}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
