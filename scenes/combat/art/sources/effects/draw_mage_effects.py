#!/usr/bin/env python3
"""Draw mage combat effects (keystone projectile, fissure open/close) as RGBA PNGs (docs/design/pixel-art.md, 마법사 연출 절).

Usage: python3 scenes/combat/art/sources/effects/draw_mage_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... (8 frames each) for:
- keystone (32x32): the wedge stone of the skill icon, tumbling in flight
- fissure_open (64x64): clods and dust thrown up along the crack
- fissure_close (64x64): dust and a few lumps as the edges meet
and the glow layers fissure_open_glow and fissure_close_glow. The game draws the opening crack itself
(scenes/combat/ground_art.gd, fissure_shift.gdshader); these frames only add light and debris on each cell.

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
from effect_canvas import (BONE, EARTH, EARTH_DARK, EARTH_LIGHT, FRAMES, GLOW_LEVELS, GOLD, GOLD_LIGHT, IVORY, MARGIN,  # noqa: E402
                           STONE_DARK, STONE_MID, Canvas, Rng, write_frames)

EARTH_RAMP = (EARTH_DARK, EARTH, EARTH_LIGHT, GOLD)
STONE_RAMP = (STONE_DARK, STONE_MID, BONE, IVORY)
# The cell surface sits at (32, 44) so flying clods, the light and the outline fit inside the canvas margin
# (CombatHitEffects.FISSURE_ANCHOR). The crack crosses the 64x32 cell diamond to the lower right edge, half of it is
# (SEAM_X, SEAM_Y); the game mirrors the frames for a crack to the lower left. GLOW_OVERLAP is in cells.
SURFACE_X, SURFACE_Y = 32, 44
SEAM_X, SEAM_Y = 16, 8
GLOW_OVERLAP = 0.3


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


def clods(canvas, t, count, seed, reach):
    """Earth and stone lumps thrown up along the crack; each one is gone once it lands."""
    rng = Rng(seed)
    for number in range(count):
        start = (2 * number + 1) / count - 1.0 + rng.uniform(-0.1, 0.1)
        ground = SURFACE_Y + start * SEAM_Y
        speed = rng.uniform(44, 70)
        x = SURFACE_X + start * SEAM_X + rng.uniform(-14, 14) * t
        # The crack opens from its middle, so the lumps do not all leave at once.
        y = ground - 2 - speed * t + 100 * t * t
        if y > ground or t <= 0:
            continue
        size = (5, 3, 4, 3)[number % 4] if reach else 3
        chunk(canvas, round(x) - size // 2, round(y) - size // 2, size,
              STONE_RAMP if number % 3 == 0 else EARTH_RAMP, number)


def seam_dust(canvas, spread, radius):
    """Dust rolls away from both sides of the crack, in uneven puffs so that three cells in a row do not look stamped."""
    for start, side, size, late in ((-0.85, 1, 0, 0), (-0.3, -1, 1, 2), (-0.1, 1, -1, -2), (0.55, -1, -1, 1), (0.8, 1, 0, 2)):
        if radius + size > 0:
            reach = spread + late
            dust_puff(canvas, round(SURFACE_X + start * SEAM_X - side * reach),
                      round(SURFACE_Y + start * SEAM_Y + side * reach / 2) - 2, radius + size)


def seam_glow(strength, width):
    """Soft light along the crack. Bands run across it and the two ends fade, so neighbouring cells add up to one even beam."""
    pixels = {}
    for y in range(MARGIN, 64 - MARGIN):
        for x in range(MARGIN, 64 - MARGIN):
            right = (x + 0.5 - SURFACE_X) / 64 + (y + 0.5 - SURFACE_Y) / 32
            down = -(x + 0.5 - SURFACE_X) / 64 + (y + 0.5 - SURFACE_Y) / 32
            level = math.ceil(max(0.0, 1.0 - abs(down) / width) ** 1.5 * GLOW_LEVELS) / GLOW_LEVELS
            fade = min(1.0, max(0.0, (0.5 + GLOW_OVERLAP - abs(right)) / (2 * GLOW_OVERLAP)))
            alpha = round(255 * strength * level * fade)
            if alpha:
                pixels[(x, y)] = (*GOLD, alpha)
    return pixels


def fissure_open_frame(index):
    canvas = Canvas(64, 64)
    clods(canvas, index / FRAMES, 6, 23, True)
    if 1 <= index <= 5:
        seam_dust(canvas, 5 + index + min(index, 3), (2, 2, 2, 1, 1)[index - 1])
    canvas.outline()
    return canvas


def fissure_open_glow(index):
    return seam_glow((0.9, 0.9, 0.65, 0.45, 0.3, 0.2, 0.1, 0.05)[index], (0.45, 0.6, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)[index])


def fissure_close_frame(index):
    canvas = Canvas(64, 64)
    if index >= 4:
        clods(canvas, (index - 3) * 0.16, 4, 31, False)
        seam_dust(canvas, 2 + (index - 4) * 4, (2, 2, 1, 1)[index - 4])
    canvas.outline()
    return canvas


def fissure_close_glow(index):
    return seam_glow((0.05, 0.15, 0.4, 0.8, 0.9, 0.6, 0.35, 0.15)[index], (0.7, 0.7, 0.7, 0.6, 0.5, 0.45, 0.4, 0.35)[index])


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
