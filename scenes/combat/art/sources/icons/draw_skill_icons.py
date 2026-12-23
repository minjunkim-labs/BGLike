"""Draw the skill and common action icons (48px) with the shared icon kit icon_style.py (#1010).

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


def flat(points):
    """[(x, y), ...] as the flat x, y, x, y arguments poly() and line() take."""
    return [v for point_xy in points for v in point_xy]


def burst(cx, cy, r1, r2):
    """Eight-point gold impact star with a cream core: points at r1, notches at r2."""
    for inset, c in ((0, 0), (1.6, 8), (3.4, 30)):
        star = []
        for i in range(16):
            a = math.pi * i / 8 + 0.39
            r = r1 - inset if i % 2 == 0 else r2 - inset * 0.7
            star.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        poly(c, *flat(star))
    oval(6, cx - 2, cy - 2, cx + 1, cy + 1)


def attack():
    S.sword()


def attack_bow():
    """The kit bow drawn with an arrow nocked, mirrored so it aims up-right like the sword and the other arrows."""
    S.bow(False)
    # Swap the kit's straight string for one pulled back to the nock.
    steel = S.palette_rgb()[5] + (255,)
    px = S.im.load()
    for y in range(SIZE):
        for x in range(SIZE):
            if px[x, y] == steel:
                px[x, y] = (0, 0, 0, 0)
    line(5, 38, 7, 35, 35)
    line(5, 7, 38, 35, 35)
    arrow((37, 37), (4, 4))
    S.restore(S.im.transpose(Image.Transpose.FLIP_LEFT_RIGHT))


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
    S.glow(19, 20, (28, 19, 42, 37))
    S.glow(20, 10, (23, 18, 31, 27))
    S.glow(20, 10, (31, 18, 41, 26))
    point(6, 25, 21)


def sweep():
    S.sweep()


def cross_slash():
    # Kit cross() with 38px blades: a slightly smaller X keeps it apart from the attack and counter silhouettes.
    S.blade(True, 38, 5, 5)
    S.blade(size=38, x=5, y=5)
    gem(24, 23, 3)


def helmet():
    """Closed steel helmet facing right: indigo plume, gold crest band and hinge, dark eye slit and breaths."""
    poly(18, 4, 14, 10, 5, 20, 3, 27, 5, 25, 10, 14, 12, 9, 20, 3, 23)
    poly(17, 4, 17, 9, 20, 3, 23)
    poly(17, 14, 12, 25, 10, 24, 8, 13, 9, 8, 14, 6, 19)
    line(5, 9, 8, 18, 5)
    # Skull: base, light upper left, shade along the bottom, glint.
    poly(4, 10, 22, 13, 13, 20, 8, 28, 8, 35, 12, 38, 20, 38, 24, 43, 29, 38, 39, 30, 43, 16, 41, 12, 34)
    poly(5, 13, 21, 15, 14, 21, 10, 28, 10, 33, 13, 20, 17, 16, 25)
    poly(3, 30, 43, 16, 41, 12, 34, 11, 28, 20, 35, 30, 36, 40, 34, 38, 39)
    poly(6, 16, 17, 19, 12, 25, 11, 20, 14)
    # Visor.
    poly(4, 22, 20, 38, 20, 43, 29, 38, 37, 25, 34)
    poly(5, 23, 21, 37, 21, 39, 24, 24, 24)
    poly(3, 25, 33, 41, 31, 38, 37)
    line(0, 21, 19, 38, 19)
    line(0, 21, 19, 24, 35, 38, 38)
    poly(0, 26, 24, 40, 24, 41, 27, 27, 27)
    for x in (30, 34, 38):
        line(0, x, 30, x, 33)
    poly(7, 17, 9, 21, 8, 23, 19, 20, 20)
    line(30, 19, 10, 21, 18)
    oval(7, 20, 20, 24, 24)
    point(30, 21, 21)


def steel_charge():
    # A helmet rams into an impact burst on the right, gold speed streaks behind it. No shield: that is Holy Veil.
    for x, y, w in ((4, 21, 8), (3, 27, 10), (5, 33, 8)):
        poly(7, x, y, x + w, y - 1, x + w, y + 3)
        line(8, x + 3, y, x + w - 1, y)
        line(6, x + w // 2, y, x + w - 2, y)
    burst(35, 29, 10.5, 5)
    part(helmet, 38, 2, 3)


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


# --- mage (#1022): stone is warm grey (15 dark, 16 mid, 27 light, 6 glint), earth is brown (12, 13, 14), gold marks
# motion and magic.

def rot(pts, a, cx, cy):
    c, s = math.cos(a), math.sin(a)
    out = []
    for x, y in pts:
        out += [cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c]
    return out


def chevron(x, y, up=True, c=(7, 8)):
    s = 1 if up else -1
    poly(0, x - 5, y - s * 1, x, y + s * 5 - s * 10, x + 5, y - s * 1, x + 5, y + s * 3, x, y - s * 2, x - 5, y + s * 3)
    poly(c[0], x - 4, y, x, y - s * 4, x + 4, y, x + 4, y + s * 2, x, y - s * 2, x - 4, y + s * 2)
    line(c[1], x - 3, y, x, y - s * 3)


def dust(cx, cy, r):
    oval(5, cx - r, cy - r + 1, cx + r, cy + r - 1)
    oval(6, cx - r + 1, cy - r + 1, cx + r - 2, cy)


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


def rock_wall():
    # A stone slab bursting up out of an earth heap; gold chevron = raise.
    mound(5, 34, 43, 46)
    # Rugged top (three rock peaks) so it reads as a rock wall, not a gravestone.
    poly(16, 11, 40, 11, 14, 15, 9, 19, 11, 23, 5, 28, 8, 31, 7, 33, 14, 33, 40)
    S.ramp(16, 15, 27, dw=3, lw=2)
    # Right side face for depth.
    poly(15, 33, 14, 37, 12, 37, 37, 33, 40)
    line(1, 34, 30, 36, 36)
    # Rock layers and cracks.
    line(0, 12, 18, 17, 20, 21, 18)
    line(0, 25, 18, 32, 17)
    line(0, 12, 31, 16, 30)
    line(0, 28, 31, 32, 32)
    line(6, 15, 10, 18, 12, 22, 6)
    line(6, 24, 6, 27, 9)
    gem(22, 26, 3)
    # Front lip of the heap over the wall foot, clods flying.
    poly(13, 8, 41, 18, 38, 30, 38, 40, 41, 36, 44, 12, 44)
    line(14, 11, 41, 18, 39)
    for x, y in ((6, 30), (39, 31)):
        oval(0, x - 2, y - 2, x + 2, y + 2)
        oval(13, x - 1, y - 1, x + 1, y + 1)
        point(14, x - 1, y - 1)
    chevron(42, 10, True)
    chevron(42, 18, True)


def rock_wall_dismiss():
    # The same wall broken: a jagged stump left in the heap, three blocky chunks tumbling away, dust, gold down chevron.
    mound(5, 34, 43, 46)
    poly(16, 12, 40, 12, 31, 16, 28, 19, 32, 24, 27, 28, 31, 32, 29, 32, 40)
    poly(15, 32, 29, 36, 28, 36, 37, 32, 40)
    for pts, a, cx, cy in (([(6, 19), (14, 16), (16, 24), (8, 27)], -30, 11, 21),
                           ([(16, 7), (24, 6), (25, 14), (17, 16)], 25, 20, 11),
                           ([(29, 15), (35, 13), (36, 20), (30, 21)], 35, 33, 17)):
        poly(16, *rot(pts, math.radians(a), cx, cy))
    S.ramp(16, 15, 27, dw=3, lw=2)
    line(0, 16, 35, 20, 39)
    line(0, 24, 33, 28, 33)
    poly(13, 8, 41, 18, 38, 30, 38, 40, 41, 36, 44, 12, 44)
    line(14, 11, 41, 18, 39)
    for x, y in ((26, 25), (13, 30)):
        oval(0, x - 2, y - 2, x + 1, y + 1)
        point(16, x - 1, y - 1)
        point(16, x, y - 1)
    dust(8, 33, 3)
    dust(40, 32, 3)
    chevron(40, 9, False)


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


def fissure():
    # A block of grassy ground torn in two by a wide black chasm, like the hole on the floor: grey rock wall inside,
    # glowing gold rim on both edges. Green tells it apart from the other brown earth icons.
    poly(0, 3, 17, 24, 6, 45, 17, 45, 29, 24, 41, 3, 29)
    poly(13, 4, 18, 24, 29, 24, 40, 4, 29)
    poly(12, 24, 29, 44, 18, 44, 29, 24, 40)
    poly(21, 5, 17, 24, 7, 43, 17, 24, 27)
    line(22, 5, 17, 24, 7)
    line(22, 6, 17, 24, 8)
    line(21, 25, 27, 43, 17)
    line(0, 4, 18, 24, 29, 44, 18)
    left = [(26, 5), (20, 10), (24, 14), (15, 19), (20, 23), (17, 26), (20, 32), (19, 36), (23, 43)]
    right = [(25, 43), (30, 36), (28, 32), (32, 28), (29, 23), (34, 17), (28, 13), (30, 6)]
    poly(0, *flat(left + right))
    poly(15, 24, 14, 15, 19, 20, 23, 17, 26, 20, 31, 22, 27, 24, 23, 20, 20, 26, 16)
    line(16, 24, 15, 16, 19, 20, 23)
    line(8, *flat(left[:6]))
    line(30, 20, 10, 24, 14, 15, 19)
    line(8, *flat(right[3:-1]))
    line(30, 29, 23, 34, 17, 28, 13)
    line(7, 17, 27, 20, 32, 19, 36)
    line(7, 32, 29, 28, 32, 30, 36)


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


def rock_sled():
    # A block of ground lifted out and sliding right (moves an ally without walking): stone top and faces, earth underside
    # torn off in jagged points, gold speed streaks behind and dust where it left the ground. Drawn on a 14..43 grid,
    # then scaled 1.1x so the block fills the box like its neighbours.
    def m(*v):
        return [round(12 + (a - 14) * 1.1) if i % 2 == 0 else round(6 + (a - 14) * 1.1) for i, a in enumerate(v)]

    for y, x0, x1, w in ((17, 5, 16, 3), (24, 5, 16, 4), (31, 6, 16, 3)):
        y = m(0, y)[1]
        _band([(x0, y), (x1, y)], w + 2, 0)
        _band([(x0 + 1, y), (x1 - 1, y)], w, 7)
        if w > 3:
            line(30, x0 + 2, y - 1, x1 - 3, y - 1)
    poly(13, *m(14, 29, 37, 29, 43, 23, 43, 27, 39, 33, 36, 31, 33, 38, 29, 32, 25, 37, 21, 32, 17, 36, 14, 31))
    S.ramp(13, 12, 14, dw=2, lw=1)
    poly(16, *m(14, 20, 37, 20, 37, 29, 14, 29))
    S.ramp(16, 15, 27, dw=2, lw=1)
    poly(15, *m(37, 20, 43, 14, 43, 23, 37, 29))
    poly(27, *m(14, 20, 20, 14, 43, 14, 37, 20))
    line(0, *m(14, 20, 37, 20, 43, 14))
    line(0, *m(37, 20, 37, 29))
    line(0, *m(14, 29, 37, 29, 43, 23))
    line(6, *m(21, 15, 40, 15))
    line(15, *m(19, 24, 25, 24, 28, 26))
    point(27, *m(15, 21))
    dust(9, 41, 3)
    dust(16, 42, 2)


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
    "attack": (attack, False),
    "attack_bow": (attack_bow, False),
    "second_wind": (second_wind, True),
    "sweep": (sweep, False),
    "cross_slash": (cross_slash, False),
    "steel_charge": (steel_charge, False),
    "holy_veil": (holy_veil, False),
    "battle_cry": (battle_cry, False),
    "opportunity": (opportunity, False),
    "counter": (counter, False),
    "aegisal": (aegisal, True),
    "bow_bash": (bow_bash, True),
    "shove": (S.shove, True),
    "jump": (S.jump, True),
    "potion": (potion, False),
    "oil_throw": (oil_throw, False),
    "trick_arrow": (trick_arrow, True),
    "firework_arrow": (firework_arrow, True),
    "whistle": (whistle, True),
    "reflex": (reflex, False),
    "stealth": (stealth, False),
    "keystone": (keystone, False),
    "rock_wall": (rock_wall, False),
    "rock_wall_dismiss": (rock_wall_dismiss, False),
    "antlion": (antlion, False),
    "fissure": (fissure, False),
    "stone_armor": (stone_armor, False),
    "rock_sled": (rock_sled, False),
    "stone_fairy": (stone_fairy, False),
}


def draw(action):
    shape, shade = ICONS[action]
    S.canvas(SIZE)
    shape()
    image = S.finish(shade)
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
