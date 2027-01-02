"""Draw the last four mage skill icons (48px) with the shared icon kit icon_style.py (#1010).

Pixels are placed by code; no generative model and no input image. Every other skill icon is cut from a generated sheet
by cut_icon_sheets.py (icon_sheets.json).
"""
import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_style as S  # noqa: E402
from icon_style import _band, arc, gem, line, oval, point, poly  # noqa: E402

SIZE = 48


def spark(x, y, r=3, c=30):
    poly(0, x - r - 1, y, x, y - r - 1, x + r + 1, y, x, y + r + 1)
    poly(8, x - r, y, x, y - r, x + r, y, x, y + r)
    line(c, x - r + 1, y, x + r - 1, y)
    line(c, x, y - r + 1, x, y + r - 1)


# --- mage (#1022): stone is warm grey (15 dark, 16 mid, 27 light, 6 glint), earth is brown (12, 13, 14), gold marks
# motion and magic.


def mound(x0, y0, x1, y1):
    """Earth heap the wall stands in."""
    oval(12, x0, y0, x1, y1)
    oval(13, x0 + 1, y0, x1 - 2, y1 - 2)
    oval(14, x0 + 3, y0 + 1, (x0 + x1) // 2, y1 - 4)


def keystone():
    # Basic attack: a rough wedge of rock (wide top, narrow foot) with a glowing gold crack, lobbed in a high arc (곡사).
    # Three gold dashes, growing toward the stone, follow the arc from the lower left.
    def on_arc(a):
        return (34 + 30 * math.cos(math.radians(a)), 42 + 30 * math.sin(math.radians(a)))

    for a0, a1, w in ((178, 186, 2), (193, 207, 3), (214, 236, 4)):
        dash = [on_arc(a) for a in range(a0, a1 + 1, 2)]
        _band(dash, w + 2, 0)
        _band(dash, w, 7)
        _band([(x - 0.4, y - 0.4) for x, y in dash[1:]], max(1, w - 2), 8 if w < 4 else 30)

    # The rock is laid out on the full canvas, then scaled 0.88x into the lower right corner.
    def m(*v):
        return [44 - (45 - a) * 0.88 if i % 2 == 0 else 45 - (43 - a) * 0.88 for i, a in enumerate(v)]

    def edge(c, *v):
        line(c, *map(round, m(*v)))

    poly(16, *m(15, 16, 21, 8, 33, 6, 43, 12, 45, 22, 40, 33, 33, 43, 27, 42, 20, 32, 15, 24))
    poly(27, *m(15, 16, 21, 8, 33, 6, 36, 11, 27, 17, 18, 19))
    poly(15, *m(36, 11, 43, 12, 45, 22, 40, 33, 33, 43, 31, 33, 37, 22))
    poly(15, *m(20, 32, 31, 33, 33, 43, 27, 42))
    edge(0, 36, 11, 27, 17, 18, 19)
    edge(0, 36, 11, 37, 22, 31, 33, 33, 42)
    edge(6, 17, 15, 22, 9, 32, 7)
    edge(6, 19, 20, 27, 18)
    edge(27, 17, 21, 21, 31)
    edge(16, 40, 14, 42, 21)
    crack = m(29, 20, 25, 25, 29, 27, 26, 32)
    _band(list(zip(crack[::2], crack[1::2])), 3, 7)
    line(30, *map(round, crack))


def antlion():
    # Sand funnel with a wide black hole and two bright sickle jaws with inner teeth reaching out of it, like the pit on
    # the floor. The jaws sit high: the cost marks cover the lower part of the slot.
    for c, box in ((0, (2, 13, 45, 45)), (14, (3, 14, 44, 44)), (13, (5, 15, 42, 41)), (12, (7, 16, 40, 38)),
                   (0, (9, 17, 38, 35))):
        oval(c, *box)
    arc(11, (3, 14, 44, 44), 20, 160)
    arc(11, (3, 14, 44, 44), 200, 340)
    arc(14, (6, 15, 41, 40), 30, 150)

    for side in (-1, 1):
        # x is the distance from the middle, y is squeezed so the jaws end above the cost marks.
        def m(*v):
            return [24 + side * a if i % 2 == 0 else round(3 + (a - 3) * 0.8) for i, a in enumerate(v)]

        poly(0, *m(3, 36, 13, 34, 20, 26, 21, 16, 16, 7, 4, 3, 8, 8, 11, 13, 4, 15, 5, 17, 11, 20, 10, 22, 4, 23, 5, 25,
                   8, 27, 3, 29))
        poly(10, *m(3, 35, 12, 33, 18, 26, 19, 17, 15, 9, 7, 5, 11, 11, 13, 15, 7, 16, 13, 19, 12, 23, 7, 24, 10, 27,
                    8, 30, 3, 31))
        # The light comes from the upper left: outer edge of the left jaw, inner edge of the right jaw.
        if side < 0:
            line(11, *m(12, 33, 18, 26, 19, 17, 15, 9, 9, 5))
            line(11, *m(17, 25, 18, 17, 14, 10))
            line(9, *m(10, 28, 13, 23, 14, 18))
            line(9, *m(8, 24, 12, 23))
            line(9, *m(3, 35, 9, 33))
        else:
            line(9, *m(4, 35, 12, 33, 18, 26, 19, 17, 17, 12))
            line(9, *m(5, 34, 12, 32, 17, 25, 18, 17))
            line(11, *m(8, 5, 12, 10, 14, 15))
            line(11, *m(10, 27, 13, 23, 14, 19))
            line(11, *m(8, 16, 13, 16))
        line(6, *m(8, 5, 10, 7))


def stone_armor():
    # A breastplate built of stone plates (not a shield): shoulders, neck notch, waist, gold earth rune.
    body = [(6, 12), (15, 7), (19, 11), (24, 13), (29, 11), (33, 7), (42, 12), (40, 22), (36, 26), (36, 38),
            (31, 43), (17, 43), (12, 38), (12, 26), (8, 22)]
    poly(16, *[v for p in body for v in p])
    S.ramp(16, 15, 27, dw=3, lw=2)
    # Shoulder rocks.
    for x0, s in ((5, 1), (43, -1)):
        pts = [x0, 13, x0 + s * 6, 8, x0 + s * 11, 11, x0 + s * 9, 19, x0 + s * 3, 21]
        poly(0, *pts)
        poly(16, x0 + s, 13, x0 + s * 6, 9, x0 + s * 10, 11, x0 + s * 8, 18, x0 + s * 3, 20)
    S.ramp(16, 15, 27, dw=2, lw=1)
    # Plate seams.
    line(0, 24, 14, 24, 42)
    line(0, 12, 26, 36, 26)
    line(0, 13, 34, 21, 34)
    line(0, 27, 34, 35, 34)
    line(0, 7, 13, 11, 21)
    line(0, 41, 13, 37, 21)
    # Neck rim lit.
    line(6, 16, 9, 19, 12, 23, 14)
    line(27, 26, 14, 29, 12, 32, 9)
    # Earth belt and rune gem.
    poly(0, 12, 37, 36, 37, 36, 41, 12, 41)
    poly(13, 13, 38, 35, 38, 35, 40, 13, 40)
    line(14, 13, 38, 30, 38)
    gem(24, 20, 4)


def stone_fairy():
    # The summoned stone fairy climbing out of an earth heap (summon): grey stone dome head with moss and a sprout,
    # brown earth face with the two amber eyes of the unit sprite, gold chest gem, gold sparks of the summoning.
    mound(4, 36, 44, 44)
    # Earth body and face.
    oval(0, 11, 16, 37, 42)
    oval(13, 12, 17, 36, 41)
    S.ramp(13, 12, 14, dw=3, lw=2)
    # Stone dome head over the face.
    poly(0, 8, 23, 10, 13, 16, 8, 24, 6, 32, 8, 38, 13, 40, 23, 34, 21, 24, 22, 14, 21)
    poly(4, 9, 22, 11, 13, 17, 9, 24, 7, 31, 9, 37, 13, 39, 22, 34, 20, 24, 21, 14, 20)
    S.ramp(4, 3, 5, dw=2, lw=2)
    line(0, 23, 8, 21, 13)
    line(0, 30, 10, 33, 16)
    # Moss on the dome and a two-leaf sprout.
    poly(21, 14, 11, 20, 8, 22, 11, 18, 13, 13, 13)
    line(22, 15, 11, 19, 9)
    poly(21, 30, 13, 35, 12, 37, 16, 32, 17)
    line(0, 24, 6, 24, 4)
    poly(22, 24, 5, 20, 3, 21, 6)
    poly(22, 25, 5, 29, 3, 28, 6)
    # Amber eyes and chest gem.
    for x in (19, 27):
        poly(0, x - 2, 25, x + 2, 25, x + 2, 29, x - 2, 29)
        poly(8, x - 1, 26, x + 1, 26, x + 1, 28, x - 1, 28)
        point(30, x - 1, 26)
    gem(24, 34, 3)
    # Front lip of the heap over the feet.
    poly(13, 9, 40, 18, 38, 30, 38, 39, 40, 36, 43, 12, 43)
    line(14, 12, 40, 18, 39)
    spark(7, 14, 3)
    spark(41, 27, 2)

ICONS = {
    "keystone": (keystone, False),
    "antlion": (antlion, False),
    "stone_armor": (stone_armor, False),
    "stone_fairy": (stone_fairy, False),
}


def draw(action):
    shape, shade = ICONS[action]
    S.canvas(SIZE)
    shape()
    image = S.finish(shade)
    return fit(image)


def fit(image):
    """Move the finished picture just enough to keep the 2px margin (kit shapes touch the edge)."""
    left, top, right, bottom = image.getbbox()
    dx = max(0, 2 - left) - max(0, right - (SIZE - 2))
    dy = max(0, 2 - top) - max(0, bottom - (SIZE - 2))
    if dx == dy == 0:
        return image
    moved = Image.new("RGBA", image.size)
    moved.paste(image, (dx, dy))
    return moved


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    record = json.loads((Path(__file__).parent / "skill_icon_generation.json").read_text())
    assert [icon["id"] for icon in record["icons"]] == list(ICONS)
    args.destination.mkdir(parents=True, exist_ok=True)
    for action in ICONS:
        image = draw(action)
        bounds = image.getbbox()
        assert bounds and min(bounds[:2]) >= 2 and max(bounds[2:]) <= SIZE - 2, (action, bounds)
        assert S.check_palette(image), action
        image.save(args.destination / f"{action}.png")
    print(json.dumps({"icons": len(ICONS), "canvas": [SIZE, SIZE]}))
