#!/usr/bin/env python3
"""Draw the hit flash and its glow as 48x48 RGBA PNGs (docs/design/pixel-art.md, 타격 이펙트 절).

Usage: python3 scenes/combat/art/sources/effects/draw_hit_effects.py <output-directory>
Writes <output-directory>/hit_flash/000.png .. 005.png and hit_flash_glow/000.png .. 005.png.

Standard library only. The canvas, palette and PNG encoder come from effect_canvas.py, so the same command writes the
same bytes without Pillow. Effect frames have no anti-aliasing: every pixel is fully opaque or fully transparent.
Settings are recorded in hit_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from effect_canvas import (GOLD, GOLD_DARK, GOLD_LIGHT, IVORY, Canvas, glow_ellipse, shaded_ball,  # noqa: E402
                           spark, write_frames)

SIZE = 48
CENTER = 24
FLASH_FRAMES = 6
FLASH_COLORS = (IVORY, IVORY, GOLD_LIGHT, GOLD_LIGHT, GOLD, GOLD_DARK)
# The hit pops at once and spends the rest of its time falling apart: (long spark, short diagonal spark) radius.
SPARKS = ((13, 6), (20, 13), (17, 10), (9, 0), (0, 0), (0, 0))
CORES = (2, 5, 3, 0, 0, 0)
GLOW = (0.5, 0.9, 0.7, 0.45, 0.25, 0.1)


def flash_frame(index):
    canvas = Canvas(SIZE, SIZE)
    long, short = SPARKS[index]
    if short:
        spark(canvas, CENTER, CENTER, short, FLASH_COLORS[2:], turned=True)
    if long:
        spark(canvas, CENTER, CENTER, long, FLASH_COLORS)
    if CORES[index]:
        shaded_ball(canvas, CENTER, CENTER, CORES[index], GOLD, GOLD_LIGHT, IVORY, IVORY)
    # Embers leave from the third frame and shrink to single pixels.
    if index >= 2:
        for number in range(8):
            angle = (number + 0.5) * math.pi / 4
            distance = 9 + (index - 2) * 3.5 + (number % 3)
            x = round(CENTER + math.cos(angle) * distance)
            y = round(CENTER + math.sin(angle) * distance)
            length = max(1, 4 - (index - 2) - number % 2)
            for step in range(length):
                canvas.put(round(x - math.cos(angle) * step), round(y - math.sin(angle) * step),
                           IVORY if step == 0 and index < 4 else (GOLD if index < 5 else GOLD_DARK))
    canvas.outline()
    return canvas


def flash_glow(index):
    return glow_ellipse(CENTER, CENTER, 21, 21, GOLD, GLOW[index], SIZE, SIZE)


EFFECTS = (("hit_flash", FLASH_FRAMES, flash_frame),)
GLOWS = (("hit_flash_glow", FLASH_FRAMES, flash_glow, (SIZE, SIZE)),)


if __name__ == "__main__":
    sys.exit(write_frames(sys.argv, "draw_hit_effects.py", EFFECTS, GLOWS))
