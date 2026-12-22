#!/usr/bin/env python3
"""Draw the jump landing dust and the crate and stone debris as RGBA PNGs (docs/design/pixel-art.md, 착지 먼지와 파편 절).

Usage: python3 scenes/combat/art/sources/effects/draw_impact_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... 007.png (64x64, 8 frames each) for land, wood_chip, wood_break,
stone_chip and stone_break (#1047).

Standard library only. The PNG encoder is the one in draw_hit_effects.py, the Canvas comes from draw_skill_effects.py
and the dust puff from draw_status_effects.py, so the same command writes the same bytes without Pillow. Colours come
from the shared 32-colour unit palette. No anti-aliasing: every pixel is fully opaque or fully transparent. Settings
are recorded in impact_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_skill_effects import Canvas  # noqa: E402
from draw_status_effects import DUST_WHITE, FRAMES, Rng, dust_puff, shaded_ball  # noqa: E402

# The cell surface sits at (32, 48): debris flies up from the prop and falls back past the surface line.
SURFACE_X, SURFACE_Y = 32, 48
LAND_FEET_Y = 54  # landing dust uses the unit feet anchor (32, 56) like every unit effect
WOOD = ((74, 46, 38), (138, 92, 56), (176, 120, 72), (229, 169, 82))  # #4A2E26 #8A5C38 #B07848 #E5A952
STONE = ((58, 67, 84), (82, 94, 117), (127, 138, 156), (180, 188, 200))  # #3A4354 #525E75 #7F8A9C #B4BCC8


def land_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    # Two small puffs squash out from the feet on each side and thin out.
    spread = round(5 + 12 * (1 - (1 - t) ** 2))
    size = 3 if t < 0.5 else 2
    for side in (-1, 1):
        for step in range(2):
            dust_puff(canvas, 32 + side * (spread - step * 4), LAND_FEET_Y - step, max(1, size - step))
    if t < 0.25:
        for dx in (-3, 3):
            canvas.put(32 + dx, LAND_FEET_Y - 4, DUST_WHITE)
    canvas.outline()
    return canvas


def chunk(canvas, x, y, size, ramp, spin):
    """A small shaded block: dark edge, base, light face, one shine pixel when big enough."""
    dark, base, light, shine = ramp
    for dy in range(size):
        for dx in range(size):
            if (spin % 2) and (dx, dy) in ((0, 0), (size - 1, size - 1)) and size > 2:
                continue
            color = light if dx + dy < size - 1 else (base if dx + dy < size + 1 else dark)
            canvas.put(x + dx, y + dy, color)
    if size >= 3:
        canvas.put(x + spin % 2, y, shine)


def debris_frame(index, ramp, count, seed, dust):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    rng = Rng(seed)
    # Chunks burst from the middle of the prop, arc out under gravity and bounce once on the surface line.
    for number in range(count):
        angle = rng.uniform(-2.3, -0.85)
        speed = rng.uniform(52, 70)
        size = 4 if number % 3 == 0 else 3
        u = (t + 0.08) * 0.9
        x = SURFACE_X + math.cos(angle) * speed * u * 0.85
        y = SURFACE_Y - 10 + math.sin(angle) * speed * u + 70 * u * u
        if y > SURFACE_Y + 4:
            y = SURFACE_Y + 4 - (y - SURFACE_Y - 4) * 0.3
        chunk(canvas, round(x) - size // 2, round(y) - size // 2, size, ramp, number + index)
    if dust and t < 0.75:
        radius = 4 if t < 0.4 else 3
        for side in (-1, 1):
            dust_puff(canvas, SURFACE_X + side * round(6 + 10 * t), SURFACE_Y + 2, radius)
    canvas.outline()
    return canvas


EFFECTS = (
    ("land", land_frame),
    ("wood_chip", lambda index: debris_frame(index, WOOD, 4, 11, False)),
    ("wood_break", lambda index: debris_frame(index, WOOD, 9, 13, True)),
    ("stone_chip", lambda index: debris_frame(index, STONE, 4, 17, False)),
    ("stone_break", lambda index: debris_frame(index, STONE, 9, 19, True)),
)


def main(argv):
    if len(argv) != 2:
        print("usage: draw_impact_effects.py <output-directory>", file=sys.stderr)
        return 2
    for folder, draw in EFFECTS:
        output = Path(argv[1]) / folder
        output.mkdir(parents=True, exist_ok=True)
        for index in range(FRAMES):
            path = output / ("%03d.png" % index)
            path.write_bytes(draw(index).png())
            print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
