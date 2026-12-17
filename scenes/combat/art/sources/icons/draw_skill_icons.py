"""Draw the 20 skill and common action icons (48px) with the shared icon kit icon_style.py (#1010).

Pixels are placed by code; no generative model and no input image. Attack is the item sword and potion the item
potion, drawn the same way as draw_item_icons.py. The arrow skills share arrow() so they read as one set, and the
bow skill uses the kit bow(). Attack, cross slash, opportunity and counter keep distinct silhouettes (mask IoU <= 0.5,
tests/combat_hud_test.gd).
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


def part(draw, size, x, y, turn=None, recolor=None):
    """Draw a kit shape on its own canvas, outline it, scale it and paste it at (x, y) on the current canvas."""
    base = S.im
    S.canvas()
    draw()
    if recolor:
        recolor()
    piece = S.outline().resize((size, size), Image.Resampling.NEAREST)
    if turn is not None:
        piece = piece.transpose(turn)
    base.paste(piece, (x, y), piece)
    S.restore(base)


def arrow(tail, tip, head=(3, 5, 4), head_low=None, fletch=True):
    """Wooden shaft from tail to tip, a steel head (head_low colours the lower half) and teal fletching."""
    (tx, ty), (hx, hy) = tail, tip
    n = math.hypot(hx - tx, hy - ty)
    ux, uy = (hx - tx) / n, (hy - ty) / n
    nx, ny = -uy, ux  # lower-right side for an up-right arrow
    P = lambda a, b: (hx - ux * a + nx * b, hy - uy * a + ny * b)
    T = lambda a, b: (tx + ux * a + nx * b, ty + uy * a + ny * b)
    _band([T(1, 0), P(9, 0)], 5, 0)
    _band([T(1, 0), P(9, 0)], 3, 13)
    _band([T(2, -1), P(10, -1)], 1, 14)
    if fletch:
        for s, c in ((-1, 26), (1, 25)):
            poly(0, *T(0, 0), *T(-1, s * 5), *T(7, s * 5), *T(11, 0))
            poly(c, *T(1, 0), *T(0, s * 4), *T(6, s * 4), *T(9, 0))
        line(31, *map(round, T(1, -3)), *map(round, T(5, -3)))
        line(0, *map(round, T(0, 0)), *map(round, T(10, 0)))
    poly(0, *P(-1, 0), *P(13, -7), *P(9, 0), *P(13, 7))
    poly(head[0], *P(0, 0), *P(12, -6), *P(9, 0), *P(12, 6))
    poly(head[1], *P(0, 0), *P(12, -6), *P(9, 0))
    line(6, *map(round, P(1, -1)), *map(round, P(8, -4)))
    if head_low:
        poly(head_low[0], *P(0, 0), *P(9, 0), *P(12, 6))
        line(head_low[1], *map(round, P(2, 1)), *map(round, P(8, 3)))
    line(0, *map(round, P(1, 0)), *map(round, P(9, 0)))


def spark(x, y, r=3, c=30):
    poly(0, x - r - 1, y, x, y - r - 1, x + r + 1, y, x, y + r + 1)
    poly(8, x - r, y, x, y - r, x + r, y, x, y + r)
    line(c, x - r + 1, y, x + r - 1, y)
    line(c, x, y - r + 1, x, y + r - 1)


def curl(cx, cy, r, start, end, colors=(25, 26, 31)):
    """Teal gust/breath curl like the kit bow gusts."""
    arc(0, (cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1), start, end, 5)
    arc(colors[0], (cx - r, cy - r, cx + r, cy + r), start, end, 3)
    arc(colors[1], (cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1), start + 20, end - 50, 1)


def heart(x, y, r):
    """Heart with its point at (x, y + 2r); lobes centred at x -/+ r."""
    for k, c in enumerate((0, 19, 20)):
        g = r - k
        oval(c, x - 2 * r + k, y - g, x - 1, y + g)
        oval(c, x + 1, y - g, x + 2 * r - k, y + g)
        poly(c, x - 2 * r + k + 1, y + 2, x + 2 * r - k - 1, y + 2, x, y + 2 * r + 2 - k * 2)
    poly(19, x + 2, y + 4, x + 2 * r - 3, y + 2, x, y + 2 * r - 1)
    oval(20, x - 2 * r + 4, y - r + 3, x - r + 1, y)
    line(6, x - 2 * r + 4, y - 1, x - 2 * r + 4, y - r + 5)
    line(6, x - 2 * r + 6, y - r + 3, x - r - 1, y - r + 3)
    _band([(x - 2 * r + 2, y + 3), (x - 1, y + 2 * r - 1)], 2, 19)
    _band([(x + 3, y - r + 3), (x + r, y - r + 2)], 1, 6)
    line(19, x + 2 * r - 3, y - 3, x + 2 * r - 3, y + 2)
    line(0, x, y - r + 3, x, y - 1)


def attack():
    S.sword()


def second_wind():
    # Heart for HP at the lower right, two teal breath strokes curling up at their right ends.
    heart(29, 25, 8)
    for x0, y, w, r in ((4, 12, 12, 4), (4, 21, 7, 3)):
        _band([(x0, y), (x0 + w, y)], 5, 0)
        _band([(x0, y), (x0 + w, y)], 3, 25)
        line(31, x0 + 1, y - 1, x0 + w - 2, y - 1)
        curl(x0 + w, y - r, r, 270, 540)
    line(26, 4, 13, 14, 13)
    # Light the heart like a ball: deep shade lower right, warm glow upper left.
    S.ramp(20, 19, 10, dw=2, lw=1)
    S.ramp(19, 12, 19, dw=1, lw=0)
    S.glow(19, 20, (28, 19, 42, 37), 3)
    S.glow(20, 10, (23, 18, 31, 27), 3)
    S.glow(20, 10, (31, 18, 41, 26), 4)
    point(6, 25, 21)


def sweep():
    S.sweep()


def cross_slash():
    # Kit cross() with 38px blades: a slightly smaller X keeps it apart from the attack and counter silhouettes.
    S.blade(True, 38, 5, 5)
    S.blade(size=38, x=5, y=5)
    gem(24, 23, 3)


def steel_charge():
    S.charge()


def holy_veil():
    S.shield()


def battle_cry():
    S.horn()


def opportunity():
    # Watching eye across the upper half: cream almond, teal iris, black pupil with a glint, steel lids.
    poly(0, 3, 14, 12, 4, 24, 2, 36, 4, 45, 14, 36, 24, 24, 27, 12, 24)
    poly(3, 4, 14, 12, 5, 24, 2, 36, 5, 44, 14, 36, 23, 24, 26, 12, 23)
    poly(6, 7, 14, 14, 7, 24, 5, 34, 7, 41, 14, 34, 21, 24, 23, 14, 21)
    poly(5, 9, 16, 24, 21, 39, 16, 34, 21, 24, 23, 14, 21)
    line(4, 5, 12, 12, 6, 24, 3, 32, 5)
    line(2, 6, 17, 13, 22, 24, 25, 35, 22, 42, 16)
    for k, c in enumerate((0, 25, 26)):
        oval(c, 17 + k, 7 + k, 31 - k, 21 - k)
    arc(31, (19, 9, 29, 19), 30, 110, 1)
    oval(0, 21, 11, 27, 17)
    point(6, 22, 12)
    point(6, 23, 12)
    point(6, 22, 13)
    # Small sword under the eye, blade pointing down-left.
    part(S.sword, 22, 4, 18, Image.Transpose.ROTATE_180)


def counter():
    S.counter()


def aegisal():
    # Aegisal (애기살): short arrows shot through a half tube guide. A long brass half tube lies diagonally with a
    # short arrow running along its open channel and out of its upper-right end; a second short arrow flies beside it
    # (+2 shots). Brass and wood in clean bands, lit upper left.
    _band([(6, 42), (30, 18)], 11, 0)
    _band([(6, 42), (30, 18)], 9, 7)
    _band([(5, 41), (29, 17)], 6, 8)
    _band([(7, 41), (30, 18)], 3, 12)
    line(30, 4, 38, 25, 17)
    line(6, 5, 37, 9, 33)
    for t in (0.3, 0.7):
        x, y = 6 + 24 * t, 42 - 24 * t
        _band([(x - 3, y - 3), (x + 3, y + 3)], 2, 0)
        line(30, round(x - 3), round(y - 4), round(x + 1), round(y))
    arrow((11, 37), (42, 6))
    arrow((24, 42), (42, 24))


def bow_bash():
    # Kit bow swung like a club: speed arcs behind it and an impact burst at the lower right.
    S.bow(False)
    for k, (x, y) in enumerate(((39, 17), (42, 24))):
        _band([(x - 6, y - 2), (x, y)], 3, 0)
        line(5 if k else 6, x - 5, y - 2, x - 1, y)
    cx, cy = 33, 34
    pts = []
    for i in range(16):
        a = math.pi * 2 * i / 16 + 0.2
        r = 10 if i % 2 == 0 else 5
        pts += [cx + r * math.cos(a), cy + r * math.sin(a)]
    poly(0, *pts)
    pts2 = []
    for i in range(16):
        a = math.pi * 2 * i / 16 + 0.2
        r = 8 if i % 2 == 0 else 4
        pts2 += [cx + r * math.cos(a), cy + r * math.sin(a)]
    poly(8, *pts2)
    oval(30, cx - 3, cy - 3, cx + 2, cy + 2)
    oval(6, cx - 2, cy - 2, cx, cy)
    line(7, cx + 1, cy + 4, cx + 6, cy + 6)


def potion():
    S.bottle()


def amber_bottle():
    # The kit bottle with amber oil in place of the red potion and no cross.
    S.bottle()
    rgb = S.palette_rgb()
    px = S.im.load()
    for x in range(48):
        for y in range(48):
            if not px[x, y][3]:
                continue
            k = rgb.index(px[x, y][:3])
            if 15 <= x <= 29 and 25 <= y <= 38 and k == 6:
                k = 8
            k = {19: 7, 20: 8, 29: 30}.get(k, k)
            px[x, y] = rgb[k] + (255,)


def oil_throw():
    # Oil stain on the floor, stream from the tipped bottle.
    oval(0, 12, 33, 45, 45)
    oval(12, 13, 34, 44, 44)
    oval(7, 14, 34, 41, 42)
    oval(8, 17, 35, 36, 40)
    line(30, 20, 37, 27, 37)
    line(6, 21, 37, 23, 37)
    _band([(34, 18), (37, 24), (36, 31), (34, 38)], 5, 0)
    _band([(34, 18), (37, 24), (36, 31), (34, 37)], 3, 8)
    _band([(34, 19), (36, 25), (35, 31)], 1, 30)
    oval(0, 38, 27, 42, 31)
    oval(8, 39, 28, 41, 30)
    part(amber_bottle, 32, 2, 2, Image.Transpose.ROTATE_270)


def trick_arrow():
    arrow((8, 40), (40, 8), head=(19, 20, 20), head_low=(25, 31))
    spark(11, 12, 5)
    spark(22, 6, 3)
    spark(6, 25, 3, 31)
    # A loose swirl at the lower right: the arrow does something unexpected.
    curl(36, 33, 6, 180, 470)
    spark(42, 42, 2, 31)


def firework_arrow():
    cx, cy = 31, 17
    for i in range(8):
        a = math.pi * i / 4 + math.pi / 8
        x, y = cx + 12 * math.cos(a), cy + 12 * math.sin(a)
        _band([(cx, cy), (x, y)], 5, 0)
        _band([(cx, cy), (x, y)], 3, 20 if i % 2 else 8)
        _band([(cx, cy), (x, y)], 1, 19 if i % 2 else 30)
        point(30 if i % 2 == 0 else 6, round(x), round(y))
    for k, c in enumerate((0, 7, 8)):
        oval(c, cx - 6 + k, cy - 6 + k, cx + 6 - k, cy + 6 - k)
    oval(30, cx - 3, cy - 3, cx + 1, cy + 1)
    point(6, cx - 2, cy - 2)
    arrow((7, 41), (24, 24))


def whistle():
    arrow((7, 41), (40, 8))
    # Hollow brass bulb behind the head, a dark hole and sound arcs to the lower right.
    for k, c in enumerate((0, 7, 8)):
        oval(c, 22 + k, 14 + k, 35 - k, 27 - k)
    oval(30, 25, 17, 28, 20)
    oval(0, 28, 20, 32, 24)
    point(6, 25, 17)
    for r, c in ((9, 26), (14, 25)):
        arc(0, (29 - r - 2, 21 - r - 2, 29 + r + 2, 21 + r + 2), 15, 75, 4)
        arc(c, (29 - r - 1, 21 - r - 1, 29 + r + 1, 21 + r + 1), 15, 75, 2)
    arc(31, (19, 11, 39, 31), 35, 55, 1)


def reflex():
    # Brass lightning bolt at the upper left, teal dash curve sweeping to the right with an arrow head.
    poly(0, 15, 3, 27, 3, 21, 14, 28, 14, 9, 36, 14, 21, 6, 21)
    poly(7, 16, 4, 25, 4, 19, 15, 26, 15, 11, 32, 15, 20, 8, 20)
    poly(8, 16, 4, 25, 4, 19, 15, 23, 15, 13, 28, 15, 19, 9, 19)
    line(30, 17, 5, 23, 5)
    line(30, 16, 6, 12, 17)
    line(30, 20, 17, 15, 24)
    pts = [(8, 40), (18, 41), (28, 38), (36, 31), (39, 24)]
    _band(pts, 7, 0)
    _band(pts, 5, 25)
    _band(pts[:-1], 3, 26)
    _band([(x, y + 2) for x, y in pts[:-1]], 1, 25)
    _band([(9, 39), (17, 39), (25, 37)], 1, 31)
    poly(0, 31, 25, 39, 13, 46, 26)
    poly(25, 33, 24, 39, 15, 44, 25)
    line(26, 38, 17, 35, 23)
    for y, w in ((30, 8), (35, 6)):
        _band([(4, y), (4 + w, y)], 3, 0)
        line(4, 5, y, 3 + w, y)


def stealth():
    # Indigo hooded cloak, shadowed face opening, two glowing teal eyes, brass clasp.
    poly(0, 24, 2, 35, 7, 40, 18, 41, 30, 45, 45, 3, 45, 7, 30, 8, 18, 13, 7)
    poly(17, 24, 3, 34, 8, 39, 18, 40, 30, 44, 44, 4, 44, 8, 30, 9, 18, 14, 8)
    poly(18, 24, 3, 14, 8, 9, 18, 8, 30, 4, 44, 14, 44, 16, 30, 17, 18, 24, 9)
    line(5, 23, 4, 15, 9, 11, 16)
    poly(23, 35, 11, 39, 18, 40, 30, 44, 44, 38, 44, 38, 30)
    line(24, 35, 11, 37, 18)
    line(17, 37, 15, 39, 27)
    line(17, 37, 31, 41, 43)
    line(1, 39, 34, 40, 43)
    # face opening
    poly(0, 24, 10, 33, 16, 35, 27, 30, 35, 18, 35, 13, 27, 15, 16)
    poly(2, 24, 12, 31, 17, 33, 27, 29, 33, 19, 33, 15, 27, 17, 17)
    poly(1, 24, 14, 30, 19, 31, 28, 28, 32, 20, 32, 17, 28, 18, 19)
    poly(0, 24, 21, 28, 24, 28, 29, 20, 29, 20, 24)
    for x in (19, 26):
        poly(26, x, 24, x + 4, 23, x + 3, 26, x, 26)
        line(31, x + 1, 24, x + 2, 24)
    line(0, 24, 37, 24, 44)
    line(17, 20, 40, 18, 44)
    line(23, 29, 40, 31, 44)
    # Cloth folds down the cloak, each fold lit on its left; shade every indigo panel lower right.
    for x0, x1 in ((12, 9), (16, 14), (32, 34), (36, 40)):
        line(1, x0, 30, x1, 44)
        line(18, x0 - 1, 31, x1 - 1, 41)
    line(1, 15, 12, 11, 20)
    line(1, 33, 12, 37, 20)
    S.ramp(18, 17, 5, dw=2, lw=1)
    S.ramp(17, 23, 18, dw=2, lw=0)
    gem(24, 37, 3)


ICONS = {
    "attack": (attack, 35, False),
    "second_wind": (second_wind, 60, True),
    "sweep": (sweep, 30, False),
    "cross_slash": (cross_slash, 65, False),
    "steel_charge": (steel_charge, 65, False),
    "holy_veil": (holy_veil, 70, False),
    "battle_cry": (battle_cry, 65, False),
    "opportunity": (opportunity, 55, False),
    "counter": (counter, 65, False),
    "aegisal": (aegisal, 50, True),
    "bow_bash": (bow_bash, 50, True),
    "shove": (S.shove, 60, True),
    "jump": (S.jump, 40, True),
    "potion": (potion, 101, False),
    "oil_throw": (oil_throw, 65, False),
    "trick_arrow": (trick_arrow, 50, True),
    "firework_arrow": (firework_arrow, 50, True),
    "whistle": (whistle, 50, True),
    "reflex": (reflex, 75, False),
    "stealth": (stealth, 75, False, {23: 17}),
}


def draw(action):
    shape, rate, shade, *extra = ICONS[action]
    S.canvas(SIZE)
    shape()
    image = S.finish(rate, shade, *extra)
    return fit(image, *SHIFT.get(action, (0, 0)))


def fit(image, dx=0, dy=0):
    """Move the finished picture by (dx, dy), then just enough to keep the 2px margin (kit shapes touch the edge)."""
    left, top, right, bottom = image.getbbox()
    dx += max(0, 2 - left - dx) - max(0, right + dx - (SIZE - 2))
    dy += max(0, 2 - top - dy) - max(0, bottom + dy - (SIZE - 2))
    if dx == dy == 0:
        return image
    moved = Image.new("RGBA", image.size)
    moved.paste(image, (dx, dy))
    return moved


# Cross slash moves down-right so its silhouette stays apart from the attack sword (IoU test).
SHIFT = {"cross_slash": (2, 2)}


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
