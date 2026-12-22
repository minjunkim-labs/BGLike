#!/usr/bin/env python3
"""Draw the knockout burst (down) as RGBA PNGs (docs/design/pixel-art.md, 전투 불능 효과 절).

Usage: python3 scenes/combat/art/sources/effects/draw_down_effect.py <output-directory>
Writes <output-directory>/down/000.png ... 007.png (64x64, 8 frames).

Standard library only. The PNG encoder is the one in draw_hit_effects.py and the Canvas and palette come from
draw_skill_effects.py and the dust colours from draw_status_effects.py, so the same command writes the same
bytes without Pillow. No anti-aliasing: every pixel is
fully opaque or fully transparent. Settings are recorded in down_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_skill_effects import Canvas  # noqa: E402
from draw_status_effects import DUST_LIGHT, DUST_MID, DUST_WHITE, Rng, dust_puff  # noqa: E402

# Feet anchor is (32, 56) like every unit effect. 2026-12-22 #1045: redrawn with the unit palette dust puffs
# of draw_status_effects.py, 8 frames at 24 fps, bigger and brighter so it reads over dark ground and purple units.
FEET_X, FEET_Y = 32, 54
FRAMES = 8


def down_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    # A ring of big dust puffs bursts outward along the ground and shrinks.
    radius = round(6 + 20 * (1 - (1 - t) ** 2))
    size = 5 if t < 0.5 else (4 if t < 0.75 else 3)
    for side in (-1, 1):
        for step in range(3 if t < 0.7 else 2):
            dust_puff(canvas, FEET_X + side * (radius - step * 5), FEET_Y - step * 2, max(1, size - (step == 2)))
    # A taller puff column rises over the spot where the unit stood.
    if t < 0.75:
        dust_puff(canvas, FEET_X, FEET_Y - 6 - round(14 * t), max(2, 5 - round(4 * t)))
    # Shards scatter upward and fall back.
    rng = Rng(9)
    for number in range(8):
        angle = rng.uniform(-2.8, -0.35)
        speed = rng.uniform(18, 32)
        x = round(FEET_X + math.cos(angle) * speed * t)
        y = round(FEET_Y - 6 + math.sin(angle) * speed * t + 18 * t * t)
        if t < 0.85 or number % 2 == 0:
            canvas.put(x, y, DUST_WHITE if t < 0.3 else DUST_LIGHT)
            canvas.put(x + 1, y, DUST_MID)
    if t < 0.2:
        for dx in (-5, 0, 5):
            canvas.put(FEET_X + dx, FEET_Y - 8, DUST_WHITE)
    canvas.outline()
    return canvas


def main(argv):
    if len(argv) != 2:
        print("usage: draw_down_effect.py <output-directory>", file=sys.stderr)
        return 2
    output = Path(argv[1]) / "down"
    output.mkdir(parents=True, exist_ok=True)
    for index in range(FRAMES):
        path = output / ("%03d.png" % index)
        path.write_bytes(down_frame(index).png())
        print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
