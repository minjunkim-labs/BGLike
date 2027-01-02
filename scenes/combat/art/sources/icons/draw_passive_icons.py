"""Not used since 2026-12-30: cut_icon_sheets.py makes the passive icons now. Don't run this into the game folder.

Drew the passive slot icons (32x32, shown at 0.5 = 16 logical px) with the shared icon kit (#517, #1010).

Style: icon_style.py (docs/design/pixel-art.md 아이콘): 1px #090B0E outline plus dark inner part lines, upper-left light,
3-4 shades per material from the 32-colour unit palette in clean stepped bands (ramp()/rim(), no dither). Requires Pillow; no generative
model and no input image. Settings and briefs are in passive_icon_generation.json.
"""
import argparse
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_style as k  # noqa: E402

SIZE = 32


def phalanx():
    k.canvas(SIZE)
    k.phalanx()
    return k.finish()


def brawn():
    k.canvas(SIZE)
    k.brawn()
    return k.finish(shade=True)


def moving_shot():
    k.canvas(SIZE)
    # Leap arc (gold band, cream crest) from lower left up and over to a down-right tip.
    pts = [(6 + t, 26 - 0.14 * t * (16 - t)) for t in range(0, 15, 2)]
    k._band(pts, 5, 0)
    k._band(pts, 3, 7)
    k._band([(x - 0.4, y - 0.7) for x, y in pts[:-1]], 1, 8)
    k._band([(x - 0.4, y - 0.7) for x, y in pts[2:-3]], 1, 30)
    k.poly(0, 15, 23, 23, 18, 25, 29)
    k.poly(7, 17, 23, 23, 19, 24, 27)
    k.poly(8, 18, 22, 22, 20, 21, 23)
    # Arrow flying right: wooden shaft, steel head, teal fletching, dark joins between parts.
    k.poly(0, 4, 6, 22, 6, 22, 11, 4, 11)
    k.line(13, 5, 8, 21, 8)
    k.line(14, 5, 7, 21, 7)
    k.line(12, 5, 9, 21, 9)
    k.line(11, 8, 7, 12, 7)
    for i, c in enumerate([0, 3, 4, 5]):
        k.poly(c, 20 + i, 3 + i, 29 - i, 8, 20 + i, 13 - i)
    k.line(6, 22, 6, 25, 7)
    k.line(2, 22, 10, 26, 9)
    k.line(0, 20, 6, 20, 11)
    for top, c in ((True, 25), (False, 25)):
        s = -1 if top else 1
        k.poly(0, 2, 8 + 5 * s, 6, 8 + 5 * s, 10, 8, 4, 8)
        k.poly(c, 3, 8 + 4 * s, 6, 8 + 4 * s, 9, 8, 5, 8)
    k.line(26, 4, 4, 6, 4)
    k.line(31, 5, 4, 6, 5)
    k.line(26, 7, 6, 8, 7)
    k.line(0, 10, 6, 10, 10)
    return k.finish(shade=True)


def mole_feet():
    # The mole mage's digging paw, tilted 20 degrees so it digs toward the upper right and fills the box. Brown fur palm (mage fur
    # 9/12/10) with a pink pad, four chunky cream claws fanned forward and the tan coat sleeve (14) at the
    # wrist (#1022). Drawn in a local frame (claws toward -y), then rotated.
    a, scale, cx, cy = math.radians(20), 1.22, 16, 17
    c, s = math.cos(a) * scale, math.sin(a) * scale
    k.canvas(SIZE)

    def t(pts):
        return [v for x, y in pts for v in (cx + x * c - y * s, cy + x * s + y * c)]

    def ell(x, y, rx, ry, n=20):
        return t([(x + rx * math.cos(2 * math.pi * i / n), y + ry * math.sin(2 * math.pi * i / n)) for i in range(n)])

    k.poly(14, *t([(-4.2, 3), (4.2, 3), (4.6, 8.5), (-4.6, 8.5)]))  # coat sleeve
    for bx, lean, ln in ((-4.5, -14, 6), (-1.5, -4, 7), (1.6, 4, 7), (4.6, 14, 6)):
        dx, dy = math.sin(math.radians(lean)), -math.cos(math.radians(lean))
        m = ln * 0.55
        k.poly(27, *t([(bx - 2, -2), (bx + 2, -2), (bx + 1.6 + dx * m, -2 + dy * m), (bx + dx * ln, -4 + dy * ln),
                     (bx - 1.2 + dx * m, -2 + dy * m)]))
    k.poly(9, *ell(0, 1, 6.8, 5.4))
    k.ramp(9, 12, 10, dw=1, lw=1)  # before the pad, so the pad gets no dark ring
    k.poly(20, *ell(0.4, 1.6, 3.2, 2.4))
    k.ramp(27, 16, 6, dw=1, lw=1)
    k.ramp(20, 19, 10, dw=1, lw=1)
    k.ramp(14, 13, 27, dw=1, lw=1)
    return k.finish()


ICONS = {"phalanx": phalanx, "brawn": brawn, "moving_shot": moving_shot, "mole_feet": mole_feet}

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    record = json.loads((Path(__file__).parent / "passive_icon_generation.json").read_text(encoding="utf-8"))
    assert [icon["id"] for icon in record["icons"]] == list(ICONS)
    args.destination.mkdir(parents=True, exist_ok=True)
    for name, draw in ICONS.items():
        image = draw()
        assert k.check_palette(image), name
        bounds = image.getbbox()
        assert min(bounds[:2]) >= 2 and max(bounds[2:]) <= SIZE - 2, (name, bounds)
        image.save(args.destination / f"{name}.png")
        print(json.dumps({"icon": name, "canvas": [SIZE, SIZE], "content": bounds}))
