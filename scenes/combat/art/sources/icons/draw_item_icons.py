"""Draw the potion and oil bottle counters (32px) for the 16 logical px slots (#577) with the shared icon kit (#1010).

Requires Pillow; no generative model and no input image. Every other item icon is cut from a generated sheet by
cut_icon_sheets.py (icon_sheets.json).
"""
import argparse
import json
import sys
from pathlib import Path


sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_style as S  # noqa: E402
from icon_style import arc, canvas, finish, line, oval, point, poly  # noqa: E402

SIZE = 48
PIP_SIZE = 32


def layers(cols, box, step=1):
    """Concentric ovals, outermost first: a round part shaded from the rim in."""
    x0, y0, x1, y1 = box
    for i, c in enumerate(cols):
        oval(c, x0 + i * step, y0 + i * step, x1 - i * step, y1 - i * step)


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
