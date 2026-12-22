#!/usr/bin/env python3
"""Draw the earth burst and the collapse of the mage's rock wall as RGBA PNGs (docs/design/pixel-art.md, 바위벽 기둥 절).

Usage: python3 scenes/combat/art/sources/effects/draw_rock_wall_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... 007.png (96x96, 8 frames each) for wall_rise and wall_break.

Standard library only: canvas, PNG encoder, earth clods and random numbers come from draw_impact_effects.py. Colours come
from the shared 32-colour unit palette, so the pieces are the pillar's warm grey, not the steel grey of the small stone
debris. No anti-aliasing: every pixel is fully opaque or fully transparent. Settings are recorded in
rock_wall_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import draw_impact_effects as impact  # noqa: E402

SIZE = 96
# The cell surface centre in the picture; the pillar stands about 53 px above it and 24 px to each side.
SURFACE_X, SURFACE_Y = 48, 68
OUTLINE = (9, 11, 14)  # #090B0E
DARK, BASE, LIGHT, SHINE = (58, 67, 84), (104, 94, 98), (150, 140, 121), (226, 208, 160)  # #3A4354 #685E62 #968C79 #E2D0A0
EARTH = ((74, 46, 38), (138, 92, 56), (176, 120, 72), (229, 169, 82))  # #4A2E26 #8A5C38 #B07848 #E5A952
# Pieces of the pillar, back to front: start (across, up from the surface centre), width, landing (across, down).
PIECES = (
    (0, 40, 22, 6, -7), (-13, 33, 20, -28, 0), (13, 32, 18, 29, 1),
    (-12, 18, 22, -21, 9), (13, 17, 20, 20, 9), (1, 24, 24, -5, 13),
    (-13, 4, 18, -33, -4), (13, 3, 18, 34, -3), (1, 7, 20, 9, 17),
)


def block(canvas, cx, cy, width, chip):
    """A square stone seen like the pillar: lit top, base left face, dark right face, one corner chipped off."""
    half = width / 2
    shape = {}
    for y in range(width + 1):
        for x in range(width):
            across = abs(x + 0.5 - half)
            top, side = half / 2 - across / 2, half + half / 2 - across / 2 + half / 3
            if not (half / 2 - top <= y + 0.5 <= side):
                continue
            if (chip == 0 and x > width * 0.72 and y < width * 0.42) or (chip == 1 and x < width * 0.25 and y < width * 0.45) \
                    or (chip == 2 and y > width * 0.95 - across * 0.2):
                continue
            face = LIGHT if y + 0.5 < half / 2 + top else (BASE if x < half else DARK)
            shape[round(cx - half) + x, round(cy - half) + y] = face
    for x, y in shape:
        for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if near not in shape:
                canvas.put(*near, OUTLINE)
    for (x, y), color in shape.items():
        below = shape.get((x, y + 1))
        canvas.put(x, y, SHINE if color == LIGHT and below == BASE else color)


def dust_cloud(canvas, x, y, radius, side):
    """A low cloud of three joined puffs, lit from above, thinner than the round landing puff."""
    if radius < 1:
        return
    cloud = {}
    for dx, dy, size in ((0, 0, radius), (side * radius, 1, radius - 1), (-side * radius, 1, radius - 1)):
        for v in range(-size, size + 1):
            for h in range(-size, size + 1):
                if h * h + v * v * 1.6 <= size * size + size * 0.5:
                    cloud[x + dx + h, y + dy + v] = True
    for (h, v) in cloud:
        depth = next(step for step in range(1, 40) if (h, v - step) not in cloud)
        canvas.put(h, v, SHINE if depth == 1 else (LIGHT if depth <= max(2, radius) else BASE))


def break_frame(index):
    canvas = impact.Canvas(SIZE, SIZE)
    t = index / impact.FRAMES
    # The pillar comes apart: every piece slides outward, falls, lands on the cell and crumbles.
    for number, (x0, up, width, x1, down) in enumerate(PIECES):
        u = min(1.0, (t + 0.04) / (0.34 + up / 110))  # high pieces land later
        x = SURFACE_X + x0 + (x1 - x0) * u
        y = SURFACE_Y - up + (down + up) * u * u - 6 * math.sin(math.pi * u)
        size = round(width * (1 - 0.35 * u) * (1 if t < 0.6 else 1 - (t - 0.5) * 1.7))
        if size >= 4:
            block(canvas, x, y - size / 4, size, number % 3)
    dust = impact.Canvas(SIZE, SIZE)
    radius = (0, 3, 5, 5, 5, 4, 3, 2)[index]
    spread = 1 - (1 - t) ** 2
    for side, down in ((-1, 3), (1, 3), (-1, 12), (1, 12)):
        reach = (18 + 13 * spread) if down < 5 else (6 + 12 * spread)
        dust_cloud(dust, SURFACE_X + side * round(reach), SURFACE_Y + down - round(4 * t), radius - (down > 5), side)
    dust.outline()
    canvas.pixels.update(dust.pixels)
    return canvas


def rise_frame(index):
    canvas = impact.Canvas(SIZE, SIZE)
    t = index / impact.FRAMES
    rng = impact.Rng(23)
    # Earth clods jump up along the two front edges of the cell while the pillar pushes out behind them.
    for number in range(12):
        across = rng.uniform(-28, 28)
        speed = rng.uniform(46, 78)
        size = 5 if number % 3 == 0 else (4 if number % 3 == 1 else 3)
        u = t + 0.10
        x = SURFACE_X + across * (1 + 0.35 * u)
        ground = SURFACE_Y + 14 - abs(across) / 2
        y = ground - speed * u + 82 * u * u
        if y > ground + 3 or t > 0.8:
            continue
        impact.chunk(canvas, round(x) - size // 2, round(y) - size // 2, size, EARTH, number + index)
    # Low dust rolls away from the left, right and front corners.
    radius = (2, 4, 5, 5, 4, 3, 2, 1)[index]
    spread = 1 - (1 - t) ** 2
    for across, down in ((-22, 3), (22, 3), (-9, 12), (9, 12)):
        side = -1 if across < 0 else 1
        dust_cloud(canvas, round(SURFACE_X + across + side * 9 * spread), round(SURFACE_Y + down - 3 * t),
                   radius if down < 5 else radius - 1, side)
    canvas.outline()
    return canvas


EFFECTS = (("wall_rise", rise_frame), ("wall_break", break_frame))


def main(argv):
    if len(argv) != 2:
        print("usage: draw_rock_wall_effects.py <output-directory>", file=sys.stderr)
        return 2
    for folder, draw in EFFECTS:
        output = Path(argv[1]) / folder
        output.mkdir(parents=True, exist_ok=True)
        for index in range(impact.FRAMES):
            path = output / ("%03d.png" % index)
            path.write_bytes(draw(index).png())
            print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
