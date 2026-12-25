#!/usr/bin/env python3
"""Draw the 11 combat stat and currency icons as 48x48 RGBA PNGs (#824, #1010).

Usage: python3 scenes/combat/art/sources/icons/draw_stat_icons.py <output-directory>
Writes <output-directory>/{hp,ac,attack,range,movement,damage,time,area,gold,shell,refining_stone}.png.

Drawn with the shared icon kit icon_style.py (Pillow, no generative model, no input image): 1px #090B0E outline plus
dark inner part lines, upper-left light, 3-4 shades per material from the 32-colour unit palette. The icons show at
0.25 (12 logical px) beside the unit panel numbers, so each is one big shape. Shading is smooth stepped bands (3-4
shades per material, no dither), like the unit sprites. Colours (#1010): the stat icons match the game UI, not only the
unit palette, because the unit palette has no true green or sky blue. HP is a green heart in the on-screen HP bar
green (HEAL_GREEN: mid #70C76D = CombatUnit.HEAL_COLOR, dark #38843E, light #B2F0AE); AC is a steel shield with a
sky face and movement a sky boot, both in the existing UI blue AC_SKY (#2280C4, #5CC8FF, #BAECFF). These UI colours
are allowed per icon only (UI_COLORS below: hp the green, ac and movement the sky); everything else (outline, steel,
gold, leather) and the attack and range icons stay in the 32-colour unit palette. Attack is a bold diagonal steel sword
with a gold hilt and range a gold target with an arrow in it. The skill card adds damage (a red impact star with a
bright core), time (a gold hourglass) and area (a gold floor tile over a teal one). Gold (#1165) is one old Korean
coin with a square hole, so it stays apart from the ringed range target at 12 logical px. Shell (#1167) is a peach scallop, the chip of the
shell club: a five-lobed fan, so it stays apart from the round coin. The refining
stone (#1168) is one upright teal crystal, so neither its colour nor its shape is mistaken for the coin beside it. Team colours 28/29 are not used.

The module level stays standard library only: draw_status_icons.py imports AC_SKY, HEAL_GREEN, OUTLINE and encode_png
from here, so Pillow is imported only when this script draws.
"""

import argparse
import binascii
import json
from pathlib import Path
import struct
import sys
import zlib

SIZE = 48
OUTLINE = (9, 11, 14)  # #090B0E

# UI colours as (dark, mid, light). AC_SKY is the sky of the ac and movement stat icons;
# draw_status_icons.py imports both.
AC_SKY = ((34, 128, 196), (92, 200, 255), (186, 236, 255))         # #5CC8FF
# HP bar green: mid is CombatUnit.HEAL_COLOR (#70C76D).
HEAL_GREEN = ((56, 132, 62), (112, 199, 109), (178, 240, 174))
# Per-icon UI colour exceptions (same sets as scripts/test_icon_palette.py): each icon may add only its own trio,
# appended to the kit palette as indexes 32-34 (dark, mid, light). Icons not listed get the plain unit palette.
UI_COLORS = {"hp": HEAL_GREEN, "ac": AC_SKY, "movement": AC_SKY}
G_DARK, G_MID, G_LIGHT = SKY_DARK, SKY_MID, SKY_LIGHT = range(32, 35)


def kit(extra=()):
    """The icon kit with only the given (r, g, b) colours appended, so check_palette accepts no other UI colour."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import icon_style
    del icon_style.PALETTE[32:], icon_style.colors[32:]
    icon_style.PALETTE += ["%02x%02x%02x" % c for c in extra]
    icon_style.colors += ["#%02x%02x%02x" % c for c in extra]
    return icon_style


def heart(k, c):
    k.oval(c, 5, 7, 25, 27)
    k.oval(c, 23, 7, 43, 27)
    k.poly(c, 6, 21, 42, 21, 24, 43)


def hp(k):
    """Round green heart in the HP bar green, lit like a ball: dark green band along the lower right, light green band
    and a big light patch on the upper-left lobe with a cream glint, a dark dimple between the lobes. No crease or gem
    (the ability health heart is purple with a crease and gem; the second wind heart carries teal wind)."""
    heart(k, G_MID)
    k.line(0, 24, 8, 24, 11)
    k.line(G_DARK, 24, 12, 24, 14)
    k.ramp(G_MID, G_DARK, G_LIGHT, dw=4, lw=2)
    k.ramp(G_DARK, 1, G_DARK, dw=1, lw=0)
    k.oval(G_LIGHT, 9, 11, 19, 20)
    k.oval(G_LIGHT, 28, 11, 33, 15)
    k.oval(6, 11, 13, 14, 16)
    k.point(6, 29, 12)
    return k.finish()


def ac(k):
    """Steel heater shield with a sky-blue face (UI blue AC_SKY) and a centre ridge."""
    for i, c in enumerate([0, 5, 4, 3, 0]):
        k.poly(c, 8 + i, 5 + i, 40 - i, 5 + i, 40 - i, 22, 24, 44 - i, 8 + i, 22)
    for i, c in enumerate([SKY_DARK, SKY_MID]):
        k.poly(c, 13 + i * 3, 10, 35, 10, 35, 22, 24, 38 - i * 2, 13 + i * 3, 22)
    k.poly(SKY_LIGHT, 16, 11, 22, 11, 16, 17)
    k.line(0, 24, 9, 24, 40)
    k.line(6, 23, 10, 23, 36)
    k.line(2, 25, 10, 25, 38)
    for y, c in ((18, 0), (19, 4), (20, 5), (21, 3), (22, 0)):
        k.line(c, 11, y, 37, y)
    k.line(6, 12, 19, 22, 19)
    for x in (14, 34):
        k.oval(2, x - 1, 19, x + 1, 21)
        k.point(6, x - 1, 19)
    k.gem(24, 20, 4)
    k.line(6, 9, 6, 30, 6)
    k.line(6, 9, 7, 9, 18)
    return k.finish()


def attack(k):
    """Bold diagonal sword filling the canvas. Shown at 0.25, so every part is at least 2px and the blade has only a
    lit half and a shaded half (#1037)."""
    # Blade: a straight band with a square-cut point, split along its middle.
    k.poly(0, 13, 26, 35, 4, 44, 3, 43, 12, 21, 34)
    k.poly(4, 18, 31, 42, 6, 42, 12, 21, 33)
    k.poly(6, 14, 26, 35, 5, 43, 4, 42, 6, 18, 30)
    k.poly(3, 20, 32, 42, 10, 42, 12, 21, 33)
    # Crossguard: one gold bar across the blade.
    k.poly(0, 5, 24, 10, 19, 28, 37, 23, 42)
    k.poly(8, 7, 24, 10, 21, 26, 37, 23, 40)
    k.poly(30, 7, 24, 9, 22, 14, 27, 12, 29)
    k.poly(7, 18, 35, 20, 33, 26, 38, 23, 40)
    # Grip and pommel.
    k.poly(0, 12, 31, 17, 36, 11, 42, 6, 37)
    k.poly(14, 12, 33, 15, 36, 11, 40, 8, 37)
    k.oval(0, 3, 35, 13, 45)
    k.oval(8, 4, 36, 12, 44)
    k.oval(30, 5, 37, 8, 40)
    return k.finish()


def range_icon(k):
    """Gold target of two rings with a steel-headed arrow stuck in the centre from the upper right."""
    k.oval(0, 4, 8, 40, 44)
    k.oval(7, 5, 9, 39, 43)
    k.oval(8, 5, 9, 37, 41)
    k.oval(0, 10, 14, 34, 38)
    k.oval(7, 11, 15, 33, 37)
    k.oval(30, 11, 15, 31, 35)
    k.oval(8, 12, 16, 31, 35)
    k.oval(0, 16, 20, 28, 32)
    k.oval(7, 17, 21, 27, 31)
    k.oval(8, 17, 21, 25, 29)
    k.arc(6, (6, 10, 38, 42), 190, 250, 1)
    # Arrow: wooden shaft from the centre to the upper right, teal fletching.
    k._band([(22, 26), (40, 8)], 4, 0)
    k._band([(22, 26), (39, 9)], 2, 13)
    k.line(14, 25, 22, 37, 10)
    for i, c in enumerate([0, 25, 26]):
        k.poly(c, 34 + i, 5 + i, 44 - i, 4 + i, 43 - i, 14 - i)
    k.line(31, 37, 7, 41, 5)
    k.line(0, 22, 26, 25, 23)
    return k.finish(shade=True)


def movement(k):
    """Sky-blue boot (UI blue AC_SKY, same ramp as the AC face so the two read as a set) stepping right with a leather sole and a cream wing at the heel."""
    k.poly(0, 13, 6, 29, 6, 29, 22, 41, 25, 44, 30, 44, 37, 12, 37)
    k.poly(SKY_DARK, 14, 7, 28, 7, 28, 23, 40, 26, 43, 30, 43, 36, 13, 36)
    k.poly(SKY_MID, 15, 8, 22, 8, 22, 34, 15, 34)
    k.line(SKY_LIGHT, 16, 9, 16, 30)
    k.line(1, 28, 22, 28, 33)
    k.line(1, 29, 24, 38, 27)
    k.line(SKY_MID, 30, 26, 38, 28)
    for y in (13, 18):
        k.line(0, 22, y, 27, y)
        k.line(5, 22, y - 1, 26, y - 1)
    k.d.rectangle((12, 4, 30, 9), k.colors[0])
    k.d.rectangle((13, 5, 29, 8), k.colors[4])
    k.line(5, 14, 5, 27, 5)
    k.line(6, 15, 5, 19, 5)
    k.poly(0, 11, 36, 45, 36, 45, 41, 11, 41)
    k.poly(13, 12, 37, 44, 37, 44, 40, 12, 40)
    k.line(14, 13, 37, 30, 37)
    k.line(12, 12, 40, 44, 40)
    # Strap with a gold buckle across the shaft.
    k.line(0, 14, 23, 28, 23)
    k.line(4, 14, 24, 28, 24)
    k.line(3, 14, 25, 28, 25)
    k.line(0, 14, 26, 28, 26)
    k.gem(21, 24, 2)
    # Toe cap and lacing.
    k.poly(0, 31, 27, 40, 26, 44, 30, 44, 36, 31, 36)
    k.poly(SKY_MID, 32, 28, 40, 27, 43, 30, 43, 35, 32, 35)
    k.line(SKY_LIGHT, 34, 28, 39, 28)
    # Wing at the heel: three cream feathers, longest on top.
    for y, n in ((11, 10), (17, 9), (23, 7)):
        k.poly(0, 14, y - 1, 13 - n, y - 3, 14 - n, y + 2, 14, y + 5)
        k.poly(5, 13, y, 14 - n, y - 2, 15 - n, y + 2, 13, y + 4)
        k.line(6, 14 - n, y - 2, 12, y)
        k.line(3, 15 - n, y + 2, 13, y + 4)
    # Crease lines on the shaft and toe, then lower-right shade on each blue piece.
    k.line(1, 18, 28, 21, 31)
    k.line(1, 24, 9, 24, 12)
    k.line(1, 35, 29, 36, 33)
    k.ramp(SKY_DARK, 1, SKY_DARK, dw=1, lw=0)
    k.ramp(SKY_MID, SKY_DARK, SKY_LIGHT, dw=2, lw=1)
    return k.finish(shade=True)


def damage(k):
    """Red impact star with a bright core. Eight thick points, so it still reads as a hit at 12 logical px."""
    star = (24, 3, 29, 14, 39, 8, 34, 19, 45, 24, 34, 29, 39, 40, 29, 34, 24, 45, 19, 34, 9, 40, 14, 29, 3, 24, 14, 19, 9, 8, 19, 14)
    for c, scale in ((0, 1.0), (19, 0.9), (20, 0.8), (8, 0.55), (30, 0.42), (6, 0.24)):
        k.poly(c, *(round(24 + (v - 24) * scale) for v in star))
    return k.finish()


def time(k):
    """Gold hourglass with cream sand: two wide caps, two glass bulbs and the sand in both."""
    k.poly(0, 10, 9, 38, 9, 38, 14, 27, 24, 38, 34, 38, 39, 10, 39, 10, 34, 21, 24, 10, 14)
    k.poly(5, 13, 10, 35, 10, 35, 13, 24, 23, 13, 13)
    k.poly(5, 24, 25, 35, 35, 35, 38, 13, 38, 13, 35)
    k.poly(30, 17, 14, 31, 14, 24, 21)
    k.poly(8, 24, 14, 31, 14, 24, 21)
    k.line(30, 24, 21, 24, 32)
    k.poly(30, 16, 37, 24, 29, 32, 37)
    k.poly(8, 24, 30, 32, 37, 24, 37)
    k.line(6, 14, 11, 14, 13)
    for y in (4, 38):
        k.d.rectangle((6, y, 41, y + 6), k.colors[0])
        k.d.rectangle((7, y + 1, 40, y + 5), k.colors[7])
        k.d.rectangle((7, y + 1, 40, y + 3), k.colors[8])
        k.line(30, 8, y + 1, 26, y + 1)
    return k.finish()


def area(k):
    """Two stacked floor tiles: the gold one is the affected cell above the teal ground."""
    for y, rim, face, light in ((31, 25, 26, 31), (16, 7, 8, 30)):
        k.poly(0, 3, y, 24, y - 12, 45, y, 45, y + 3, 24, y + 14, 3, y + 3)
        k.poly(rim, 5, y, 24, y - 10, 43, y, 43, y + 2, 24, y + 12, 5, y + 2)
        k.poly(face, 5, y, 24, y - 10, 43, y, 24, y + 9)
        k.poly(light, 11, y - 1, 24, y - 8, 28, y - 6, 15, y + 1)
    return k.finish()


def gold(k):
    """One gold coin with a square hole (an old Korean yeopjeon): lit rim, sunken face and a dark hole 16px wide."""
    k.oval(0, 3, 4, 44, 45)
    k.oval(7, 4, 5, 43, 44)
    k.oval(8, 4, 5, 41, 42)
    k.oval(7, 9, 10, 37, 38)
    k.oval(8, 11, 12, 39, 40)
    k.arc(30, (6, 7, 40, 41), 170, 280, 3)
    k.d.rectangle((15, 16, 32, 33), k.colors[7])
    k.d.rectangle((16, 17, 31, 32), k.colors[0])
    k.line(30, 17, 33, 32, 33)
    k.line(30, 32, 18, 32, 33)
    return k.finish()


def shell(k):
    """One peach scallop shell: five lobes fanning up from a small hinge, with a dark groove between each pair."""
    hinge = (24, 41)
    lobes = [(10, 25), (15, 14), (24, 10), (32, 14), (37, 25)]
    for grow, c in ((1, 9), (0, 10)):
        for x, y in lobes:
            r = 6 + grow
            k.poly(c, x - r, y, x + r, y, hinge[0] + 3 + grow, hinge[1], hinge[0] - 3 - grow, hinge[1])
            k.oval(c, x - r, y - r, x + r, y + r)
        k.poly(c, 14 - grow, 37 - grow, 34 + grow, 37 - grow, 30 + grow, 43 + grow, 18 - grow, 43 + grow)
    for x, y in lobes[:4]:
        k.poly(11, x - 5, y, x + 2, y, hinge[0], hinge[1] - 3, hinge[0] - 2, hinge[1] - 3)
        k.oval(11, x - 5, y - 5, x + 3, y + 3)
    for x, y in lobes[1:3]:
        k.oval(6, x - 4, y - 4, x, y)
        k.line(6, x - 2, y, (x + hinge[0]) // 2 - 2, (y + hinge[1]) // 2)
    for x, y in ((11, 16), (19, 10), (29, 10), (37, 16)):
        k.d.line((x, y, *hinge), k.colors[9], 2)
    k.poly(10, 16, 38, 32, 38, 29, 42, 19, 42)
    k.line(11, 17, 38, 25, 38)
    k.line(9, 16, 37, 32, 37)
    return k.finish()


def refining_stone(k):
    """One upright teal crystal: a lit left face, a mid front face and a dark right face, with a small shard beside it."""
    k.poly(0, 17, 2, 30, 13, 30, 35, 19, 45, 6, 36, 6, 13)
    k.poly(26, 17, 4, 28, 14, 28, 34, 18, 43, 8, 35, 8, 14)
    k.poly(31, 17, 4, 8, 14, 8, 35, 13, 39, 13, 17)
    k.poly(25, 22, 17, 28, 14, 28, 34, 18, 43, 22, 38)
    k.line(6, 9, 15, 9, 32)
    k.line(6, 16, 6, 10, 13)
    k.line(0, 13, 17, 22, 17)
    k.line(0, 13, 17, 8, 14)
    k.line(0, 22, 17, 28, 14)
    k.poly(0, 33, 24, 41, 31, 40, 41, 31, 45, 24, 38, 26, 30)
    k.poly(26, 33, 26, 39, 32, 38, 40, 31, 43, 26, 37, 28, 31)
    k.poly(31, 33, 26, 28, 31, 26, 37, 30, 40, 32, 33)
    k.poly(25, 35, 34, 39, 32, 38, 40, 31, 43)
    return k.finish()


def png_chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", binascii.crc32(body) & 0xFFFFFFFF)


def encode_png(pixels, width=SIZE, height=SIZE):
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for x in range(width):
            color = pixels.get((x, y))
            if color is None:
                raw.extend((0, 0, 0, 0))
            else:
                raw.extend(color if len(color) == 4 else (*color, 255))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", header)
        + png_chunk(b"IDAT", zlib.compress(bytes(raw), level=9))
        + png_chunk(b"IEND", b"")
    )


ICONS = {
    "hp": hp,
    "ac": ac,
    "attack": attack,
    "range": range_icon,
    "movement": movement,
    "damage": damage,
    "time": time,
    "area": area,
    "gold": gold,
    "shell": shell,
    "refining_stone": refining_stone,
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.mkdir(parents=True, exist_ok=True)
    for name, draw in ICONS.items():
        k = kit(UI_COLORS.get(name, ()))
        k.canvas(SIZE)
        image = draw(k)
        assert k.check_palette(image), name
        bounds = image.getbbox()
        assert min(bounds[:2]) >= 2 and max(bounds[2:]) <= SIZE - 2, (name, bounds)
        px = image.load()
        filled = sum(1 for x in range(SIZE) for y in range(SIZE) if px[x, y][3] and px[x, y][:3] != OUTLINE)
        fill_ratio = filled / float(SIZE * SIZE)
        assert fill_ratio >= 0.15, (name, fill_ratio)
        if name == "hp":
            assert HEAL_GREEN[1] in {px[x, y][:3] for x in range(SIZE) for y in range(SIZE)}, "HP bar green"
        if name in ("ac", "movement"):
            assert AC_SKY[1] in {px[x, y][:3] for x in range(SIZE) for y in range(SIZE)}, (name, "AC sky")
        image.save(args.destination / f"{name}.png")
        print(json.dumps({
            "icon": name,
            "canvas": [SIZE, SIZE],
            "content": bounds,
            "fill_ratio": round(fill_ratio, 3),
        }))


if __name__ == "__main__":
    main()
