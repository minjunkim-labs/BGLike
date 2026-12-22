#!/usr/bin/env python3
"""Draw the 6 ability icons as 48x48 RGBA PNGs (docs/design/combat/ability.md 3-4, #795, #1010).

Usage: python3 scenes/combat/art/sources/icons/draw_ability_icons.py <output-directory>
Writes <output-directory>/{strength,agility,finesse,intelligence,will,health}.png.

Drawn with the shared icon kit icon_style.py (Pillow, no generative model, no input image): 1px #090B0E outline plus
dark inner part lines, upper-left light, 3-4 shades per material from the 32-colour unit palette. Each icon is mainly
in the ramp of its representative colour and keeps that exact colour (tests/combat_hud_test.gd). The icons show at
0.25 (12 logical px), so each is one big shape. Settings and briefs are in ability_icon_generation.json.
"""

import argparse
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_style as k  # noqa: E402

SIZE = 48
OUTLINE = (9, 11, 14)  # #090B0E
# Representative colour per ability as a unit palette index (docs/design/combat/ability.md 3-4).
COLOR = {"strength": 20, "agility": 22, "finesse": 8, "intelligence": 26, "will": 18, "health": 24}


def strength():
    """Flexed arm that reads by its silhouette at 0.25 (#1037): rose sleeve at the lower left, a round bicep, and the
    forearm with a square fist at the right, split from the bicep by an open notch. Every inner band is 2px or more."""
    # Skin: upper arm and bicep, forearm, fist. The notch between them stays empty.
    k.oval(10, 9, 17, 29, 42)
    k.d.rounded_rectangle((8, 30, 42, 44), 5, k.colors[10])
    k.poly(10, 33, 15, 42, 15, 42, 36, 33, 36)
    k.d.rounded_rectangle((25, 4, 43, 17), 4, k.colors[10])
    # One shaded band along the underside and the outer forearm, one lit band on the bicep, forearm and fist.
    k.poly(9, 12, 40, 34, 40, 39, 34, 39, 18, 42, 18, 42, 39, 38, 44, 12, 44)
    k.oval(11, 14, 19, 24, 27)
    k.d.rectangle((33, 19, 35, 31), k.colors[11])
    k.d.rounded_rectangle((28, 5, 40, 8), 1, k.colors[11])
    # Curled fingers: two notches facing the bicep.
    k.d.rectangle((25, 10, 32, 11), k.colors[12])
    k.d.rectangle((25, 14, 32, 15), k.colors[12])
    # Rose sleeve.
    k.d.rounded_rectangle((4, 27, 14, 44), 3, k.colors[20])
    k.d.rectangle((13, 27, 14, 44), k.colors[19])
    k.d.rectangle((5, 41, 14, 44), k.colors[19])
    return k.finish()


def limb(pts, w, c):
    """A limb or body part as a thick band with its own dark edge, so parts drawn later sit on it as pieces."""
    k._band(pts, w + 2, 0)
    k._band(pts, w, c)


def agility():
    """Big runner in a leaping stride toward the right, filling the icon: skin head with dark hair, olive tunic with
    a leather belt and gold gem, olive leggings, leather boots, front arm forward and back arm swung behind, front knee
    high and back leg stretched out, with two olive speed streaks behind. Clean 3-step bands, lit upper left."""
    for y, x0, x1 in ((21, 5, 12), (29, 5, 12)):
        k._band([(x0, y), (x1, y)], 4, 0)
        k._band([(x0 + 1, y), (x1 - 1, y)], 2, 22)
        k.line(27, x0 + 2, y - 1 + 1, x0 + 5, y)
    limb([(28, 17), (20, 22), (13, 18)], 5, 21)      # back arm (sleeve)
    limb([(13, 18), (11, 16)], 4, 10)                # back hand
    limb([(25, 29), (16, 36), (9, 38)], 7, 21)       # back leg
    limb([(9, 37), (7, 42)], 5, 12)                  # back boot
    limb([(33, 13), (25, 28)], 11, 22)               # torso
    limb([(26, 29), (36, 29), (37, 38)], 7, 22)      # front leg (knee high)
    limb([(36, 38), (40, 42)], 5, 13)                # front boot
    limb([(34, 15), (39, 21), (42, 15)], 5, 22)      # front arm (sleeve)
    limb([(42, 15), (42, 11)], 4, 10)                # front hand
    k.line(13, 22, 26, 31, 29)                       # belt
    k.line(12, 22, 27, 31, 30)
    k.line(21, 30, 13, 26, 22)                       # tunic fold
    k.line(21, 35, 29, 38, 33)                       # front knee crease
    k.line(12, 16, 33, 12, 36)                       # back knee crease
    k.gem(26, 27, 2)
    k.oval(0, 30, 2, 42, 14)
    k.oval(10, 31, 3, 41, 13)
    k.d.chord((30, 2, 42, 14), 190, 350, k.colors[0])
    k.d.chord((31, 3, 41, 13), 195, 345, k.colors[12])
    k.point(0, 39, 8)
    k.ramp(22, 21, 27, dw=2, lw=1)
    k.ramp(21, 1, 21, dw=1, lw=0)
    k.ramp(10, 9, 11, dw=1, lw=1)
    k.point(0, 38, 8)
    return k.finish(shade=True)


def finesse():
    """Upright open hand in a gold fingerless glove; skin fingertips, steel cuff."""
    fingers = [(13, 9, 19), (19, 4, 25), (25, 5, 31), (31, 9, 37)]
    for x, top, right in fingers:
        k.d.rounded_rectangle((x - 1, top - 1, right, 27), 3, k.colors[0])
        k.d.rounded_rectangle((x, top, right - 1, 26), 2, k.colors[10])
        k.line(11, x + 1, top + 1, x + 1, top + 4)
        k.d.rectangle((x, top + 7, right - 1, 26), k.colors[8])
        k.line(0, x, top + 7, right - 1, top + 7)
        k.line(30, x + 1, top + 8, x + 1, 24)
        k.line(7, right - 1, top + 8, right - 1, 26)
    # Thumb out to the left.
    k._band([(17, 31), (9, 25), (6, 20)], 8, 0)
    k._band([(17, 31), (9, 25), (6, 20)], 6, 8)
    k._band([(9, 25), (6, 20)], 6, 10)
    k.line(11, 5, 18, 6, 20)
    k.line(0, 8, 23, 12, 26)
    # Palm.
    k.d.rounded_rectangle((12, 24, 37, 40), 3, k.colors[0])
    k.d.rounded_rectangle((13, 25, 36, 39), 2, k.colors[8])
    k.poly(7, 30, 26, 36, 26, 36, 39, 26, 39)
    k.line(30, 14, 26, 24, 26)
    k.line(7, 19, 33, 27, 30)
    k.gem(22, 31, 2)
    # Steel cuff.
    for j, c in enumerate([0, 3, 4]):
        k.d.rectangle((13 + j, 38 + j, 36 - j, 45 - j), k.colors[c])
    k.line(5, 15, 40, 33, 40)
    k.line(6, 16, 40, 20, 40)
    # Knuckle seam and stitching across the palm, then light every glove piece upper left.
    k.line(7, 14, 28, 36, 28)
    for x in range(15, 36, 3):
        k.point(12, x, 36)
    k.ramp(8, 7, 30, dw=2, lw=1)
    k.ramp(10, 9, 11, dw=1, lw=1)
    return k.finish(shade=True)


def intelligence():
    """Teal brain seen from above: two hemispheres split by a dark fissure, each built from rounded gyri parted by
    dark folds; every gyrus lit upper left (pale teal) and shaded lower right, with a gold spark of thought."""
    k.oval(26, 4, 9, 42, 43)
    k.line(1, 23, 11, 23, 41)
    k.line(0, 23, 9, 23, 13)
    k.point(0, 22, 9)
    k.point(0, 24, 9)
    folds = [
        ((6, 2, 22, 22), 20, 100), ((9, 16, 29, 36), 190, 260), ((4, 22, 20, 38), 300, 360),
        ((10, 28, 24, 44), 200, 280), ((13, 4, 27, 18), 100, 170),
        ((26, 2, 42, 22), 80, 160), ((19, 16, 39, 36), 280, 350), ((28, 22, 44, 38), 180, 240),
        ((24, 28, 38, 44), 260, 340), ((21, 4, 35, 18), 10, 80),
    ]
    for box, start, end in folds:
        k.arc(1, box, start, end, 1)
    k.ramp(26, 25, 31, dw=2, lw=2)
    k.ramp(25, 2, 25, dw=1, lw=0)
    k.oval(6, 10, 14, 12, 16)
    k.point(6, 29, 11)
    k.gem(40, 7, 3)
    return k.finish(shade=True)


def petal(angle, length, width):
    """Pointed indigo petal from the lotus base (24, 37) at angle degrees (0 = straight up), split by a dark vein."""
    a = math.radians(angle)
    ux, uy = math.sin(a), -math.cos(a)
    bx, by = 24, 37
    tip = (bx + ux * length, by + uy * length)
    mid = (bx + ux * length * 0.55, by + uy * length * 0.55)
    side = (-uy * width, ux * width)
    left = (mid[0] - side[0], mid[1] - side[1])
    right = (mid[0] + side[0], mid[1] + side[1])
    k.poly(0, bx, by + 1, left[0] - 1, left[1], tip[0], tip[1] - 1, right[0] + 1, right[1])
    k.poly(18, bx, by, left[0], left[1], tip[0], tip[1], right[0], right[1])
    k.line(1, bx, by, (bx + tip[0]) / 2, (by + tip[1]) / 2)
    k.line(17, (bx + tip[0]) / 2, (by + tip[1]) / 2, tip[0] - ux * 2, tip[1] - uy * 2)


def will():
    """Indigo lotus: five pointed petals in three layers, each split by a vein and lit upper left (pale edge) and
    shaded lower right (deep indigo to plum), an indigo bowl and a gold gem at the base."""
    for angle, length, width in ((-68, 19, 6), (68, 19, 6), (-34, 25, 7), (34, 25, 7), (0, 31, 8)):
        petal(angle, length, width)
    k.d.chord((8, 27, 40, 44), 0, 180, k.colors[0])
    k.d.chord((9, 28, 39, 43), 0, 180, k.colors[18])
    k.line(0, 9, 36, 39, 36)
    for x in (15, 24, 33):
        k.line(1, x, 37, x + 2, 41)
    k.ramp(18, 17, 5, dw=3, lw=1)
    k.ramp(17, 23, 17, dw=1, lw=0)
    k.gem(24, 37, 3)
    k.point(6, 22, 9)
    return k.finish(shade=True)


def health():
    """Round purple heart with a gold heart-gem: purple ramp (indigo-plum lower right, lilac glow upper left),
    a dark crease down the middle and a curved fold in each lobe."""
    k.oval(24, 5, 7, 25, 27)
    k.oval(24, 23, 7, 43, 27)
    k.poly(24, 6, 21, 42, 21, 24, 43)
    k.line(0, 24, 8, 24, 11)
    k.line(1, 24, 12, 24, 40)
    k.line(5, 23, 13, 23, 22)
    k.arc(23, (27, 9, 43, 25), 95, 175, 1)
    k.arc(23, (9, 9, 25, 25), 95, 175, 1)
    k.ramp(24, 23, 5, dw=5, lw=1)
    k.ramp(23, 17, 23, dw=1, lw=0)
    k.glow(24, 5, (8, 10, 22, 22))
    k.glow(24, 5, (27, 10, 37, 18))
    k.oval(6, 10, 11, 14, 15)
    k.point(6, 28, 12)
    k.gem(24, 27, 4)
    return k.finish(shade=True)


ICONS = {
    "strength": strength,
    "agility": agility,
    "finesse": finesse,
    "intelligence": intelligence,
    "will": will,
    "health": health,
}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    record = json.loads((Path(__file__).parent / "ability_icon_generation.json").read_text(encoding="utf-8"))
    assert [icon["id"] for icon in record["icons"]] == list(ICONS)
    args.destination.mkdir(parents=True, exist_ok=True)
    for name, draw in ICONS.items():
        k.canvas(SIZE)
        image = draw()
        assert k.check_palette(image), name
        bounds = image.getbbox()
        assert min(bounds[:2]) >= 2 and max(bounds[2:]) <= SIZE - 2, (name, bounds)
        px = image.load()
        body = [px[x, y][:3] for x in range(SIZE) for y in range(SIZE) if px[x, y][3] and px[x, y][:3] != OUTLINE]
        fill_ratio = len(body) / float(SIZE * SIZE)
        assert fill_ratio >= 0.15, (name, fill_ratio)
        assert tuple(bytes.fromhex(k.PALETTE[COLOR[name]])) in body, (name, "representative colour")
        image.save(args.destination / f"{name}.png")
        print(json.dumps({
            "icon": name,
            "canvas": [SIZE, SIZE],
            "content": bounds,
            "fill_ratio": round(fill_ratio, 3),
        }))


if __name__ == "__main__":
    main()
