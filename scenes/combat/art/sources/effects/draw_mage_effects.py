#!/usr/bin/env python3
"""Draw mage combat effects (keystone projectile) as RGBA PNGs (docs/design/pixel-art.md, 마법사 연출 절).

Usage: python3 scenes/combat/art/sources/effects/draw_mage_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... (8 frames each) for:
- keystone (32x32): the wedge stone of the skill icon, tumbling in flight

Standard library only. The canvas, palette and PNG encoder come from effect_canvas.py, so the same command
writes the same bytes without Pillow. Effect frames have no anti-aliasing: every pixel is fully opaque or fully
transparent. Settings are recorded in mage_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from effect_canvas import BONE, FRAMES, GOLD, GOLD_LIGHT, IVORY, STONE_DARK, STONE_MID, Canvas, write_frames  # noqa: E402


def keystone_frame(index):
    canvas = Canvas(32, 32)
    angle = index * math.pi / 4
    cos, sin = math.cos(angle), math.sin(angle)

    def inside(x, y):
        # Turn the screen point back into the upright wedge: wide top, narrow foot.
        u, v = x * cos + y * sin, -x * sin + y * cos
        return abs(v) <= 6.5 and abs(u) <= 7.5 - (v + 6.5) * 0.28

    for y in range(32):
        for x in range(32):
            dx, dy = x - 15.5, y - 15.5
            if not inside(dx, dy):
                continue
            if not inside(dx - 1.6, dy - 1.6):
                color = IVORY if not inside(dx - 0.8, dy - 0.8) else BONE
            elif not inside(dx + 2.2, dy + 2.2):
                color = STONE_DARK
            else:
                color = STONE_MID
            canvas.put(x, y, color)
    # The gold stud of the mage kit sits in the middle and turns with the stone.
    stud_x, stud_y = round(15.5 + 1.2 * sin), round(15.5 - 1.2 * cos)
    for dx, dy, color in ((0, 0, GOLD_LIGHT), (-1, 0, GOLD_LIGHT), (1, 0, GOLD), (0, -1, GOLD_LIGHT), (0, 1, GOLD)):
        canvas.put(stud_x + dx, stud_y + dy, color)
    canvas.outline()
    return canvas


EFFECTS = (
    ("keystone", FRAMES, keystone_frame),
)


if __name__ == "__main__":
    sys.exit(write_frames(sys.argv, "draw_mage_effects.py", EFFECTS))
