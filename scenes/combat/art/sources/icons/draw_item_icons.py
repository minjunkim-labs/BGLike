"""Draw the item icons with the shared icon kit (#1010). Requires Pillow; no generative model and no input image.

Common items (sword, bow, armor, potion, oil bottle) and the 10 unique item icons on a 48px canvas, plus the potion
and oil bottle counters on a 32px canvas for the 16 logical px slots (#577), drawn for that size, not shrunk.
Style rules live in icon_style.py; directions for the uniques come from docs/design/growth/unique-items.md.
"""
import argparse
import json
import math
import sys
from pathlib import Path

from PIL import ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_style as S  # noqa: E402
from icon_style import arc, canvas, finish, gem, line, oval, point, poly  # noqa: E402

SIZE = 48
PIP_SIZE = 32


def layers(cols, box, step=1):
    """Concentric ovals, outermost first: a round part shaded from the rim in."""
    x0, y0, x1, y1 = box
    for i, c in enumerate(cols):
        oval(c, x0 + i * step, y0 + i * step, x1 - i * step, y1 - i * step)


def pauldron(x, y, ramp, flip=False):
    """Round shoulder plate centred at (x, y); ramp = dark, mid, light, highlight."""
    layers([0, ramp[0], ramp[1]], (x - 7, y - 6, x + 7, y + 6))
    s = -1 if flip else 1
    oval(ramp[2], x - 5, y - 4, x + 1, y)
    line(ramp[3], x - 4, y - 3, x - 1, y - 4)
    line(0, x - 6, y + 2, x + 6, y + 2)
    line(ramp[0], x - 6, y + 3, x + 6, y + 3)
    point(ramp[2], x - 4 * s, y + 4)


def torso(ramp, belt=True, tassets=True):
    """Front cuirass: plate in ramp (dark, mid, light, highlight), lit from the upper left."""
    body = (13, 10, 19, 8, 24, 12, 29, 8, 35, 10, 37, 20, 34, 29, 35, 41, 24, 43, 13, 41, 14, 29, 11, 20)
    poly(0, *body)
    poly(ramp[1], 14, 11, 19, 9, 24, 13, 29, 9, 34, 11, 36, 20, 33, 29, 34, 40, 24, 42, 14, 40, 15, 29, 12, 20)
    poly(ramp[2], 14, 11, 19, 9, 23, 13, 23, 28, 16, 29, 13, 20)
    poly(ramp[0], 30, 12, 34, 11, 36, 20, 33, 29, 34, 40, 30, 41)
    line(ramp[3], 16, 12, 19, 10, 21, 12)
    line(ramp[3], 15, 15, 15, 21)
    line(0, 24, 14, 24, 29)  # centre ridge
    line(ramp[3], 23, 15, 23, 22)
    line(ramp[0], 16, 22, 22, 24)
    line(ramp[0], 32, 22, 26, 24)
    if belt:
        poly(12, 13, 29, 35, 29, 35, 34, 13, 34)
        poly(13, 14, 30, 34, 30, 34, 33, 14, 33)
        line(14, 14, 30, 22, 30)
        line(12, 26, 33, 34, 33)
        poly(0, 21, 28, 27, 28, 27, 35, 21, 35)
        poly(8, 22, 29, 26, 29, 26, 34, 22, 34)
        poly(7, 24, 30, 25, 30, 25, 33, 24, 33)
        point(30, 22, 29)
    if tassets:
        for y in (37, 40):
            line(ramp[0], 14, y, 34, y)
        line(0, 24, 35, 24, 42)
        line(ramp[3], 15, 36, 20, 36)


def armor():
    torso([2, 3, 4, 5])
    pauldron(10, 14, [2, 3, 4, 5])
    pauldron(38, 14, [2, 3, 4, 5], True)
    # Indigo collar of the warrior cloak.
    poly(0, 17, 7, 24, 11, 31, 7, 31, 10, 24, 15, 17, 10)
    poly(17, 18, 8, 24, 12, 30, 8, 30, 9, 24, 14, 18, 9)
    line(18, 18, 8, 23, 11)
    for x in (8, 36):
        point(8, x, 12)
        point(30, x - 1, 11)


def oil_bottle():
    """Squat bottle, teal glass, amber oil, cork."""
    d = S.d
    for j, c in enumerate([0, 25, 26]):
        d.rounded_rectangle((7 + j, 18 + j, 41 - j, 44 - j), 7, S.colors[c])
    d.rounded_rectangle((9, 26, 39, 42), 5, S.colors[8])
    poly(8, 10, 27, 18, 25, 28, 27, 38, 25, 38, 28, 10, 30)
    line(0, 9, 25, 18, 24, 28, 26, 38, 24)
    line(6, 11, 21, 12, 23)
    line(31, 12, 21, 16, 20)
    line(25, 36, 21, 39, 25)
    # Neck, lip and cork.
    poly(0, 18, 10, 30, 10, 31, 19, 17, 19)
    poly(26, 19, 11, 29, 11, 29, 18, 19, 18)
    poly(25, 26, 11, 29, 11, 29, 18, 26, 18)
    line(31, 20, 12, 20, 17)
    for j, c in enumerate([0, 3, 5]):
        d.rounded_rectangle((15 + j, 8 + j, 33 - j, 13 - j), 2, S.colors[c])
    line(6, 17, 9, 22, 9)
    poly(12, 18, 2, 30, 2, 29, 8, 19, 8)
    poly(13, 19, 3, 28, 3, 27, 7, 20, 7)
    line(14, 20, 3, 24, 3)
    gem(36, 22, 2)
    # Light the oil and glass in clean bands: deep amber lower right, pale gold upper left, one shine.
    S.ramp(8, 7, 30, dw=3, lw=1)
    S.ramp(7, 13, 7, dw=1, lw=0)
    S.ramp(26, 25, 31, dw=1, lw=1)
    d.rounded_rectangle((12, 30, 17, 35), 2, S.colors[30])
    point(6, 13, 31)
    shift(0, 1)


def nolbu_granary():
    """Armour whose breastplate is a big round gourd (박) with ribs, a curled stem and a leaf: humorous."""
    pauldron(10, 17, [2, 3, 4, 5])
    pauldron(38, 17, [2, 3, 4, 5], True)
    # Gourd: olive-yellow body in five ribs split by dark grooves; each rib lit upper left (pale gold) and shaded
    # lower right (dark olive), with a cream-yellow glow on the upper-left ribs.
    layers([0, 21], (9, 12, 39, 45))
    oval(22, 10, 13, 38, 44)
    for w in (5, 10):
        arc(12, (24 - w, 13, 24 + w, 44), 0, 360)
    S.ramp(22, 21, 30, dw=2, lw=1)
    S.glow(22, 27, (11, 14, 27, 30))
    S.glow(22, 30, (25, 15, 33, 26))
    point(6, 16, 18)
    point(6, 22, 16)
    # Belt over the gourd belly.
    poly(12, 10, 31, 38, 31, 37, 35, 11, 35)
    poly(13, 11, 32, 37, 32, 36, 34, 12, 34)
    line(14, 12, 32, 22, 32)
    poly(0, 21, 30, 27, 30, 27, 36, 21, 36)
    poly(8, 22, 31, 26, 31, 26, 35, 22, 35)
    point(7, 25, 33)
    point(30, 22, 31)
    # Stem with a curl and a leaf on top.
    poly(0, 21, 5, 26, 5, 27, 13, 21, 13)
    poly(21, 22, 6, 25, 6, 25, 12, 22, 12)
    line(22, 22, 7, 22, 11)
    poly(0, 26, 8, 33, 3, 38, 6, 33, 12, 27, 12)
    poly(22, 27, 9, 33, 4, 37, 6, 33, 11, 27, 11)
    line(21, 28, 10, 35, 6)
    arc(21, (14, 5, 21, 12), 90, 300, 2)


def honor_recovery():
    """Upright greatsword, double fuller, drooping gold guard, medal on a red ribbon at the pommel."""
    # Blade.
    poly(0, 18, 22, 18, 9, 24, 3, 30, 9, 30, 22)
    poly(4, 19, 22, 19, 9, 24, 4, 29, 9, 29, 22)
    poly(5, 19, 21, 19, 9, 24, 4, 24, 21)
    poly(3, 25, 9, 29, 9, 29, 21, 25, 21)
    line(6, 20, 10, 23, 6)
    line(6, 20, 11, 20, 19)
    line(2, 22, 10, 22, 20)  # double fuller
    line(2, 26, 10, 26, 20)
    line(0, 24, 6, 24, 21)
    # Guard drooping at both ends, gem in the middle.
    poly(0, 7, 26, 9, 21, 18, 21, 24, 20, 30, 21, 39, 21, 41, 26, 37, 26, 33, 25, 15, 25, 11, 26)
    poly(7, 8, 25, 10, 22, 18, 22, 24, 21, 30, 22, 38, 22, 40, 25, 37, 25, 33, 24, 15, 24, 11, 25)
    line(8, 10, 22, 18, 22, 24, 21, 30, 22, 37, 22)
    line(30, 11, 22, 16, 22)
    gem(24, 23, 2)
    # Grip and pommel.
    poly(0, 21, 26, 27, 26, 27, 32, 21, 32)
    poly(12, 22, 26, 26, 26, 26, 31, 22, 31)
    for y in (27, 29):
        line(14, 22, y, 25, y)
    layers([0, 7, 8], (20, 30, 28, 34))
    point(30, 22, 31)
    # Ribbon tails and the medal hanging under the pommel.
    poly(0, 22, 33, 26, 33, 33, 43, 29, 43, 24, 37, 19, 43, 15, 43)
    poly(19, 22, 34, 26, 34, 32, 42, 30, 42, 24, 36, 18, 42, 16, 42)
    line(20, 22, 34, 17, 41)
    line(20, 26, 34, 31, 41)
    layers([0, 7, 8], (18, 33, 30, 44))
    oval(17, 21, 36, 27, 41)
    oval(18, 22, 36, 26, 39)
    point(30, 23, 37)
    line(30, 20, 35, 22, 34)


def frond(x, y, r, turn, tail):
    """Fern fiddlehead: an olive stem from tail (x, y) curling round (x, y) into a rolled tip; turn = +1 or -1."""
    n = 30
    pts = [tail]
    for i in range(n + 1):
        a = math.pi * (1.5 - 1.6 * turn * i / n)
        k = r * (1 - 0.45 * i / n)
        pts.append((x + k * math.cos(a), y - k * math.sin(a)))
    S._band(pts[:2], 4, 21)  # the stem lies on the plate: a dark olive edge, not an outline
    S._band(pts[1:], 5, 0)
    S._band(pts, 3, 22)
    S._band(pts[:2], 1, 27)
    S._band(pts[1: n // 2], 1, 27)
    ex, ey = pts[-1]
    ex, ey = round(ex - turn), round(ey)
    layers([0, 21, 22], (ex - 3, ey - 3, ex + 3, ey + 3))
    point(27, ex - 1, ey - 1)


def bracken_armor():
    """Teal cuirass wrapped by olive fern fiddleheads curling over both shoulders and the chest."""
    torso([2, 25, 26, 31], belt=False)
    pauldron(10, 14, [2, 25, 26, 31])
    pauldron(38, 14, [2, 25, 26, 31], True)
    poly(2, 13, 29, 35, 29, 35, 33, 13, 33)
    poly(21, 14, 30, 34, 30, 34, 32, 14, 32)
    line(22, 14, 30, 23, 30)
    frond(11, 12, 6, 1, (16, 31))
    frond(37, 12, 6, -1, (32, 31))
    for x, y, s in ((13, 24, -1), (35, 24, 1), (19, 37, -1), (29, 37, 1)):
        poly(21, x, y - 2, x + 5 * s, y - 1, x, y + 2)
        poly(22, x, y - 1, x + 4 * s, y - 1, x, y + 1)
        point(27, x + s, y - 1)
    gem(24, 31, 2)


def bow_limb(bend, ramp, tips, grip, width=9):
    """Diagonal bow like icon_style.bow(): string lower left to upper right, limb bulging up-left.
    bend(t) gives the limb's offset from the string; ramp = outline-side dark, base, mid, light; tips None = gold gems."""
    a = (38.0, 9.0)
    b = (9.0, 38.0)
    nx = ny = -0.7071

    def at(t, off=0.0):
        k = bend(t)
        return (a[0] + (b[0] - a[0]) * t + nx * (k + off), a[1] + (b[1] - a[1]) * t + ny * (k + off))
    ts = [i / 60 for i in range(61)]
    line(5, int(a[0]), int(a[1]), int(b[0]), int(b[1]))
    S._band([at(t, 0.4) for t in ts], width, 0)
    S._band([at(t, 0.4) for t in ts[1:-1]], width - 2, ramp[0])
    S._band([at(t, 0.9) for t in ts[3:-3]], width - 5, ramp[1])
    S._band([at(t, 1.3) for t in ts[4:-4]], 2, ramp[2])
    S._band([at(t, 1.9) for t in ts[9:-9]], 1, ramp[3])
    S._band([at(t, -1.6) for t in ts[6:-6]], 1, 0)
    for k in range(-3, 4):
        x, y = at(0.5 + k * 0.012)
        oval(grip, x - 2, y - 2, x + 2, y + 2)
    line(0, *map(round, at(0.43, -2.5)), *map(round, at(0.43, 2.5)))
    line(0, *map(round, at(0.57, -2.5)), *map(round, at(0.57, 2.5)))
    for x, y in (a, b):
        if tips:
            layers([0, tips[0], tips[1]], (x - 3, y - 3, x + 3, y + 3))
        else:
            gem(int(x), int(y), 2)
    return at


def wind_bow():
    """Bluish bow with a wavy limb and wind curls: light and breezy."""
    def bend(t):
        s = math.sin(math.pi * t)
        return 12.0 * s ** 0.8 - 2.2 * s ** 6 + 3.2 * math.sin(4 * math.pi * t) * s
    at = bow_limb(bend, [17, 18, 26, 31], None, 13)
    for t0 in (0.22, 0.78):
        S._band([at(t0 - 0.02, -2.4), at(t0 + 0.02, 2.4)], 2, 26)
    x, y = at(0.5, 1.0)
    point(31, round(x), round(y))
    for cx, cy, r in [(33, 30, 6), (23, 39, 5)]:
        arc(0, (cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1), 180, 450, 5)
        arc(25, (cx - r, cy - r, cx + r, cy + r), 180, 450, 3)
        arc(26, (cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1), 200, 400, 1)
        point(31, cx, cy - r + 1)
    line(26, 39, 23, 44, 23)
    line(31, 40, 23, 43, 23)


def oji_bow():
    """Black bamboo horn bow (각궁) with pale nodes, strong recurved tips and an arrow guide tube (통아) on the string."""
    def bend(t):
        s = math.sin(math.pi * t)
        # Recurve: tips swing back past the string line.
        return 14.0 * s ** 0.7 - 7.0 * s ** 10 - 3.0 * (1 - s) ** 3
    at = bow_limb(bend, [1, 23, 15, 16], (13, 27), 12, width=10)
    for t0 in (0.16, 0.3, 0.7, 0.84):
        S._band([at(t0, -2.8), at(t0, 3.2)], 2, 1)
        S._band([at(t0 + 0.012, -1.6), at(t0 + 0.012, 2.4)], 1, 5)
    # Guide tube (통아) on the arrow line, from the string to the grip, tied to the string with a cord.
    S._band([(31, 31), (21, 21)], 6, 0)
    S._band([(31, 31), (21, 21)], 4, 13)
    S._band([(30, 29), (21, 20)], 1, 14)
    S._band([(32, 30), (23, 21)], 1, 12)
    S._band([(27, 25), (25, 27)], 2, 0)
    line(27, 26, 25, 25, 26)
    oval(0, 30, 30, 34, 34)
    oval(12, 31, 31, 33, 33)
    line(16, 33, 33, 36, 36)


def wanderer_armor():
    """Light fairy boot in side view: tan leather, toe curling up, lace wraps, a small leaf, silver trim."""
    # Shaft and foot in one outline.
    poly(0, 12, 6, 26, 6, 25, 25, 30, 29, 37, 30, 41, 26, 45, 27, 43, 33, 36, 37, 10, 37, 11, 26)
    poly(14, 13, 7, 25, 7, 24, 26, 30, 30, 37, 31, 41, 27, 43, 28, 42, 32, 36, 36, 11, 36, 12, 26)
    poly(27, 14, 8, 17, 8, 16, 27, 14, 33, 12, 33, 13, 26)
    poly(13, 22, 8, 25, 7, 24, 26, 22, 26)
    poly(13, 26, 32, 42, 30, 42, 32, 36, 36, 20, 36)
    # Curled toe tip.
    arc(0, (39, 20, 47, 28), 200, 470, 3)
    arc(14, (40, 21, 46, 27), 210, 460, 1)
    point(27, 41, 25)
    # Silver cuff with a scalloped edge.
    poly(0, 10, 3, 28, 3, 28, 10, 10, 10)
    poly(4, 11, 4, 27, 4, 27, 9, 11, 9)
    line(5, 12, 5, 25, 5)
    line(6, 12, 5, 16, 5)
    line(3, 11, 8, 27, 8)
    for x in (13, 18, 23):
        poly(0, x - 1, 9, x + 3, 9, x + 1, 12)
        poly(4, x, 9, x + 2, 9, x + 1, 11)
    # Thin lace wraps around the ankle.
    for y in (14, 19, 24):
        line(0, 12, y + 2, 25, y - 1)
        line(5, 12, y + 1, 25, y - 2)
    # Sole with a silver welt.
    poly(0, 10, 36, 37, 36, 38, 39, 10, 39)
    poly(3, 11, 37, 36, 37, 36, 38, 11, 38)
    line(5, 12, 37, 30, 37)
    # Small leaf on the cuff.
    poly(0, 27, 1, 34, 0, 37, 3, 32, 8, 27, 7)
    poly(22, 28, 2, 34, 1, 36, 3, 32, 7, 28, 6)
    line(21, 29, 5, 34, 2)
    point(30, 30, 2)
    # Leather shading: creases at the ankle and instep, a stitched seam along the foot, dark band lower right.
    line(13, 27, 30, 30, 33)
    line(13, 31, 30, 33, 34)
    line(12, 24, 28, 26, 33)
    line(27, 23, 29, 25, 33)
    for x in range(14, 36, 3):
        point(12, x, 34)
        point(27, x + 1, 33)
    S.ramp(14, 13, 27, dw=2, lw=1)
    S.glow(13, 14, (20, 30, 38, 37))
    shift(-3, 3)


def ninth_life(used=False):
    """Leather chestpiece with cat ears, a cat bell and nine dots; only the ninth is lit. used: all off, faded."""
    if used:
        leather, trim, bell = [15, 16, 16, 5], (2, 3), (3, 4)
    else:
        leather, trim, bell = [12, 13, 14, 27], (17, 18), (7, 8)
    # Cat ears on the shoulders.
    for x, s in ((11, 1), (37, -1)):
        poly(0, x - 6, 15, x - 3 * s + 0, 2, x + 6, 15)
        poly(leather[1], x - 5, 14, x - 3 * s, 4, x + 5, 14)
        poly(trim[1] if used else 20, x - 2, 13, x - 3 * s, 7, x + 2, 13)
    torso(leather, belt=False, tassets=False)
    # Collar band.
    poly(0, 13, 9, 19, 7, 24, 11, 29, 7, 35, 9, 35, 12, 29, 10, 24, 14, 19, 10, 13, 12)
    poly(trim[0], 14, 10, 19, 8, 24, 12, 29, 8, 34, 10, 34, 11, 29, 9, 24, 13, 19, 9, 14, 11)
    # Hem and side seams as solid lines (no stitch dots).
    line(leather[0], 15, 39, 33, 39)
    line(leather[1], 34, 13, 34, 26)
    line(leather[1], 33, 30, 33, 38)
    # Nine studs in a 3 x 3 grid; only the last one is lit.
    for i in range(9):
        x, y = 19 + 5 * (i % 3), 23 + 5 * (i // 3)
        if i == 8 and not used:
            layers([0, 7, 8], (x - 3, y - 3, x + 3, y + 3))
            oval(30, x - 1, y - 1, x, y)
            point(6, x - 1, y - 1)
        else:
            oval(2 if used else 0, x - 1, y - 1, x + 1, y + 1)
            point(1 if used else leather[0], x, y)
    # Cat bell at the collar.
    layers([0, bell[0], bell[1]], (20, 11, 28, 19))
    line(0, 21, 16, 27, 16)
    point(0, 24, 17)
    point(6 if not used else 5, 22, 13)


def ninth_life_used():
    ninth_life(used=True)
    S.rim({16: (15, 5), 15: (2, 16)})  # grey has no rim in the kit; faded leather still needs its edges


def groundwater_guide():
    """Mage's staff on the diagonal: earthy root wood, a groundwater orb in the crook, a stream winding down the shaft."""
    shaft = [(7, 41), (15, 33), (22, 26), (29, 18)]
    S._band(shaft, 7, 0)
    # Crook: the root forks at the top and closes round the orb.
    arc(0, (21, 3, 44, 26), 100, 400, 7)
    S._band(shaft, 5, 12)
    arc(12, (22, 4, 43, 25), 104, 396, 5)
    S._band(shaft, 3, 13)
    arc(13, (23, 5, 42, 24), 108, 392, 3)
    S._band([(6, 39), (14, 31), (21, 24)], 1, 14)
    arc(14, (23, 5, 42, 24), 150, 300, 1)
    # Orb of groundwater, lit upper left.
    layers([0, 17, 25], (26, 8, 39, 21))
    oval(26, 28, 10, 35, 17)
    oval(31, 29, 11, 32, 14)
    point(6, 30, 12)
    # The stream leaves the orb, crosses the shaft twice and drips from the end.
    stream = [(32, 20), (33, 26), (29, 30), (22, 29), (17, 30), (17, 35), (21, 39), (19, 43)]
    S._band(stream, 6, 0)
    S._band(stream, 4, 25)
    S._band(stream, 2, 26)
    for x, y in ((32, 24), (26, 29), (17, 32), (20, 39)):
        point(31, x, y)
        point(31, x + 1, y)
    # Shaft passes over the stream once, so it reads as wound round the wood.
    S._band([(20, 28), (24, 24)], 5, 0)
    S._band([(20, 28), (24, 24)], 3, 13)
    line(14, 19, 27, 23, 23)
    for x, y in ((30, 40), (36, 33)):
        poly(0, x, y - 4, x + 3, y, x, y + 3, x - 3, y)
        poly(26, x, y - 2, x + 2, y, x, y + 2, x - 2, y)
        point(31, x - 1, y)


def obsidian_robe():
    """Small hooded mage robe of volcanic glass: near-black facets with sharp pale edges, tan hood lining, amber clasp."""
    # Sleeves behind the body.
    for s in (-1, 1):
        def x(v):
            return 24 + s * v
        poly(0, x(6), 15, x(13), 18, x(20), 33, x(15), 37, x(7), 30)
        poly(1, x(7), 17, x(12), 19, x(18), 32, x(15), 35, x(8), 28)
        poly(23, x(11), 19, x(12), 19, x(18), 31, x(16), 32)
        poly(12, x(19), 32, x(15), 36, x(13), 34, x(17), 30)
        line(14, x(18), 31, x(14), 34)
    # Body: flared skirt cut into facets.
    poly(0, 16, 15, 32, 15, 36, 43, 24, 45, 12, 43)
    poly(1, 17, 16, 31, 16, 35, 42, 24, 44, 13, 42)
    poly(2, 17, 17, 23, 18, 20, 30, 14, 41)
    poly(1, 23, 18, 23, 43, 18, 42, 20, 30)
    poly(23, 25, 24, 30, 30, 28, 42, 25, 43)
    poly(24, 18, 19, 21, 19, 18, 29)
    line(5, 17, 19, 14, 39)
    line(6, 21, 20, 19, 28)
    line(24, 30, 31, 28, 41)
    line(5, 33, 33, 34, 40)
    line(0, 24, 18, 24, 43)
    # Hood with a tan lining, open and empty.
    poly(0, 24, 2, 33, 8, 35, 17, 29, 21, 19, 21, 13, 17, 15, 8)
    poly(2, 24, 3, 32, 9, 34, 16, 29, 20, 19, 20, 14, 16, 16, 9)
    poly(1, 27, 5, 32, 9, 34, 16, 29, 20, 28, 12)
    poly(23, 23, 4, 17, 9, 15, 15, 18, 13, 20, 8)
    line(24, 30, 7, 33, 15)
    line(6, 22, 5, 18, 9)
    oval(0, 17, 8, 31, 21)
    oval(13, 18, 9, 30, 20)
    line(27, 19, 12, 21, 10)
    oval(0, 20, 11, 28, 20)
    # Shoulder shards.
    for s in (-1, 1):
        def x(v):
            return 24 + s * v
        poly(0, x(8), 21, x(12), 11, x(17), 20, x(14), 25)
        poly(2 if s < 0 else 1, x(9), 21, x(12), 13, x(16), 20, x(13), 23)
        line(5 if s < 0 else 24, x(12), 13, x(9), 20)
    # Belt with an amber clasp.
    poly(0, 15, 28, 33, 28, 34, 33, 14, 33)
    poly(13, 16, 29, 32, 29, 33, 32, 15, 32)
    line(14, 16, 29, 22, 29)
    gem(24, 30, 3)


def shift(dx=2, dy=2):
    """Move the picture; the kit bow geometry sits 1px from the top-left edge, short of the 2px margin."""
    S.restore(ImageChops.offset(S.im, dx, dy))


def plain_bow():
    S.bow(gusts=False)
    shift()


def potion_pip():
    """32px healing flask: round red flask, glass rim, cork; one bold shine."""
    layers([0, 2, 19], (4, 11, 28, 29))
    oval(20, 7, 16, 25, 27)
    line(0, 6, 16, 26, 16)
    line(29, 7, 17, 25, 17)
    line(20, 8, 18, 14, 18)
    line(5, 7, 14, 10, 12)
    point(6, 7, 19)
    point(6, 7, 20)
    poly(0, 11, 6, 21, 6, 21, 13, 11, 13)
    poly(3, 12, 8, 20, 8, 20, 12, 12, 12)
    line(5, 12, 8, 18, 8)
    poly(13, 12, 3, 20, 3, 20, 6, 12, 6)
    line(14, 13, 3, 16, 3)
    line(0, 11, 7, 21, 7)
    S.ramp(20, 19, 10, dw=3, lw=1)
    S.ramp(19, 12, 19, dw=1, lw=0)
    oval(10, 9, 19, 12, 22)
    point(6, 10, 20)


def bottle_empty_pip():
    """32px empty flask: potion_pip's silhouette in clear glass, no liquid and no cork."""
    layers([0, 3, 4], (4, 11, 28, 29))
    oval(1, 7, 14, 25, 26)  # the empty inside: dark, only the glass rim is lit
    arc(5, (6, 13, 26, 27), 120, 215)
    line(5, 7, 14, 10, 12)
    line(3, 12, 25, 20, 25)
    # Neck and an open lip.
    poly(0, 11, 5, 21, 5, 21, 13, 11, 13)
    poly(3, 12, 6, 20, 6, 20, 12, 12, 12)
    poly(1, 14, 8, 18, 8, 18, 14, 14, 14)
    line(5, 12, 8, 12, 11)
    poly(0, 9, 3, 23, 3, 23, 7, 9, 7)
    poly(4, 10, 4, 22, 4, 22, 6, 10, 6)
    line(5, 10, 4, 17, 4)
    oval(5, 9, 17, 11, 20)
    point(6, 9, 18)


def oil_bottle_pip():
    """32px squat oil bottle: teal glass top, amber oil, cork."""
    d = S.d
    for j, c in enumerate([0, 25, 26]):
        d.rounded_rectangle((3 + j, 12 + j, 28 - j, 29 - j), 4, S.colors[c])
    d.rounded_rectangle((5, 18, 26, 27), 3, S.colors[8])
    line(0, 5, 17, 26, 17)
    line(30, 6, 18, 17, 18)
    line(6, 6, 14, 6, 16)
    line(31, 6, 21, 6, 24)
    poly(0, 10, 7, 21, 7, 21, 13, 10, 13)
    poly(26, 11, 8, 20, 8, 20, 12, 11, 12)
    line(31, 12, 8, 12, 11)
    poly(0, 9, 6, 22, 6, 22, 9, 9, 9)
    poly(5, 10, 7, 21, 7, 21, 8, 10, 8)
    poly(13, 11, 3, 20, 3, 20, 5, 11, 5)
    line(14, 12, 3, 15, 3)
    S.ramp(8, 7, 30, dw=2, lw=1)
    S.ramp(7, 13, 7, dw=1, lw=0)
    d.rectangle((8, 20, 10, 22), S.colors[30])
    point(6, 8, 20)
    line(26, 8, 14, 15, 14)


# name: (size, draw, rim shade)
ICONS = {
    "sword": (SIZE, S.sword, False),
    "bow": (SIZE, plain_bow, False),
    "armor": (SIZE, armor, True),
    "potion": (SIZE, S.bottle, False),
    "oil_bottle": (SIZE, oil_bottle, True),
    "nolbu_granary": (SIZE, nolbu_granary, True),
    "honor_recovery": (SIZE, honor_recovery, True),
    "bracken_armor": (SIZE, bracken_armor, True),
    "wind_bow": (SIZE, wind_bow, False),
    "oji_bow": (SIZE, oji_bow, True),
    "wanderer_armor": (SIZE, wanderer_armor, True),
    "ninth_life": (SIZE, ninth_life, True),
    "ninth_life_used": (SIZE, ninth_life_used, True),
    "groundwater_guide": (SIZE, groundwater_guide, False),
    "obsidian_robe": (SIZE, obsidian_robe, False),
    "potion_pip": (PIP_SIZE, potion_pip, False),
    "oil_bottle_pip": (PIP_SIZE, oil_bottle_pip, False),
    "bottle_empty_pip": (PIP_SIZE, bottle_empty_pip, False),
}


def draw(name):
    size, paint, shade = ICONS[name]
    canvas(size)
    paint()
    return finish(shade)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.mkdir(parents=True, exist_ok=True)
    for name, (size, *_) in ICONS.items():
        image = draw(name)
        bounds = image.getbbox()
        assert bounds and min(bounds[:2]) >= 2 and max(bounds[2:]) <= size - 2, (name, bounds)
        assert S.check_palette(image), name
        image.save(args.destination / f"{name}.png")
        print(json.dumps({"icon": name, "canvas": [size, size], "content": bounds}))
