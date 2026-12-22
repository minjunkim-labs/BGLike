#!/usr/bin/env python3
"""Draw mage combat effects (keystone projectile, fissure open/close) as RGBA PNGs (docs/design/pixel-art.md, 마법사 연출 절).

Usage: python3 scenes/combat/art/sources/effects/draw_mage_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... (8 frames each) for:
- keystone (32x32): the wedge stone of the skill icon, tumbling in flight
- fissure_open (64x64): the cell splits along a glowing crack and throws up clods
- fissure_close (64x64): the chasm shuts, the seam flashes and dust settles
and the glow layers fissure_open_glow and fissure_close_glow.

Standard library only. The canvas, palette and PNG encoder come from effect_canvas.py, the clods and dust from
draw_impact_effects.py and draw_status_effects.py, so the same command writes the same bytes without Pillow. Effect
frames have no anti-aliasing: every pixel is fully opaque or fully transparent. Settings are recorded in
mage_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_impact_effects import chunk  # noqa: E402
from draw_status_effects import dust_puff  # noqa: E402
from effect_canvas import (BONE, EARTH, EARTH_DARK, EARTH_LIGHT, FRAMES, GOLD, GOLD_LIGHT, IVORY, OUTLINE,  # noqa: E402
                           STONE_DARK, STONE_MID, Canvas, Rng, glow_ellipse, write_frames)

EARTH_RAMP = (EARTH_DARK, EARTH, EARTH_LIGHT, GOLD)
STONE_RAMP = (STONE_DARK, STONE_MID, BONE, IVORY)
# The cell surface sits at (32, 44) so the whole hole, its rim and the outline fit above the canvas margin
# (CombatHitEffects.FISSURE_ANCHOR). The mouth is the half size of the hole on the 64x32 cell diamond.
SURFACE_X, SURFACE_Y = 32, 44
MOUTH_X, MOUTH_Y = 23, 11.5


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


def chasm(canvas, size):
    """Jagged hole in the cell diamond: earth rim, a lit back wall and the dark below."""
    half_x, half_y = MOUTH_X * size, MOUTH_Y * size
    if half_y < 1:
        return
    for y in range(64):
        for x in range(64):
            dx, dy = x + 0.5 - SURFACE_X, y + 0.5 - SURFACE_Y
            jag = (0.08, -0.04, 0.03, -0.05, 0.06)[(x // 3 + (y // 2) * 2) % 5]
            reach = abs(dx) / half_x + abs(dy) / half_y + jag
            if reach > 1.0 + 2.0 / half_y:
                continue
            if reach > 1.0:
                color = EARTH_LIGHT if dx + dy * 2 < 0 else EARTH
            else:
                # Depth below the back edge of the hole, straight down the screen.
                depth = dy + half_y * (1.0 - abs(dx) / half_x)
                color = EARTH if depth < 3 else (EARTH_DARK if depth < 6 else OUTLINE)
            canvas.put(x, y, color)


def crack(canvas, reach, core, edge):
    """Zigzag seam along the long axis of the cell."""
    for step in range(-reach, reach + 1):
        y = SURFACE_Y + (0, -1, -2, -1, 0, 1, 2, 1)[(step + 32) // 2 % 8]
        fade = abs(step) > reach * 0.7
        canvas.put(SURFACE_X + step, y - 1, edge)
        canvas.put(SURFACE_X + step, y, edge if fade else core)
        canvas.put(SURFACE_X + step, y + 1, edge)


def clods(canvas, t, count, seed):
    """Earth and stone lumps thrown up from the mouth; each one is gone once it lands."""
    rng = Rng(seed)
    for number in range(count):
        angle = rng.uniform(-2.5, -0.65)
        speed = rng.uniform(48, 74)
        x = SURFACE_X + math.cos(angle) * speed * t * 0.75
        y = SURFACE_Y - 4 + math.sin(angle) * speed * t + 100 * t * t
        if y > SURFACE_Y:
            continue
        size = 5 if number % 4 == 0 else (4 if number % 2 else 3)
        chunk(canvas, round(x) - size // 2, round(y) - size // 2, size,
              STONE_RAMP if number % 3 == 0 else EARTH_RAMP, number)


def fissure_open_frame(index):
    canvas = Canvas(64, 64)
    if index == 0:
        crack(canvas, 18, IVORY, GOLD)
    else:
        chasm(canvas, (0.0, 0.45, 0.75, 0.95, 1.0, 1.0, 1.0, 1.0)[index])
        if index == 1:
            crack(canvas, 22, GOLD_LIGHT, GOLD)
        clods(canvas, index / FRAMES, 9, 23)
        if 2 <= index <= 6:
            for side in (-1, 1):
                dust_puff(canvas, SURFACE_X + side * (15 + index), SURFACE_Y - 1 - index // 2, (4, 4, 3, 2, 1)[index - 2])
    canvas.outline()
    return canvas


def fissure_open_glow(index):
    return glow_ellipse(SURFACE_X, SURFACE_Y - 2, 29, 15, GOLD, (0.9, 0.9, 0.65, 0.45, 0.3, 0.2, 0.1, 0.05)[index], 64, 64)


def fissure_close_frame(index):
    canvas = Canvas(64, 64)
    if index < 4:
        chasm(canvas, (1.0, 0.8, 0.5, 0.25)[index])
    if index >= 3:
        # The seam flashes as the edges meet, then cools down and shortens.
        core, edge = ((IVORY, GOLD), (IVORY, GOLD), (GOLD_LIGHT, EARTH_LIGHT), (GOLD, EARTH), (EARTH_LIGHT, EARTH))[index - 3]
        crack(canvas, (22, 20, 17, 12, 7)[index - 3], core, edge)
    if index >= 4:
        clods(canvas, (index - 3) * 0.2, 5, 31)
        for side in (-1, 1):
            for step in range(2):
                dust_puff(canvas, SURFACE_X + side * (6 + (index - 4) * 4 + step * 5), SURFACE_Y - 3 + step * 2,
                          max(1, (4, 4, 3, 2)[index - 4] - step))
    canvas.outline()
    return canvas


def fissure_close_glow(index):
    return glow_ellipse(SURFACE_X, SURFACE_Y - 2, 29, 15, GOLD, (0.05, 0.15, 0.4, 0.8, 0.9, 0.6, 0.35, 0.15)[index], 64, 64)


EFFECTS = (
    ("keystone", FRAMES, keystone_frame),
    ("fissure_open", FRAMES, fissure_open_frame),
    ("fissure_close", FRAMES, fissure_close_frame),
)
GLOWS = (
    ("fissure_open_glow", FRAMES, fissure_open_glow, (64, 64)),
    ("fissure_close_glow", FRAMES, fissure_close_glow, (64, 64)),
)


if __name__ == "__main__":
    sys.exit(write_frames(sys.argv, "draw_mage_effects.py", EFFECTS, GLOWS))
