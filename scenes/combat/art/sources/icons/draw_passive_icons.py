"""Draw the passive slot icons (32x32, shown at 0.5 = 16 logical px) with the shared icon kit (#517, #1010).

Style: icon_style.py (docs/design/pixel-art.md 아이콘): 1px #090B0E outline plus dark inner part lines, upper-left light,
3-4 shades per material from the 32-colour unit palette in clean stepped bands (ramp()/rim(), no dither). Requires Pillow; no generative
model and no input image. Settings and briefs are in passive_icon_generation.json.
"""
import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_style as k  # noqa: E402

SIZE = 32


def phalanx():
    k.canvas(SIZE)
    k.phalanx()
    return k.finish(65)


def brawn():
    k.canvas(SIZE)
    k.brawn()
    return k.finish(50, shade=True)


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
    return k.finish(45, shade=True)


ICONS = {"phalanx": phalanx, "brawn": brawn, "moving_shot": moving_shot}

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
