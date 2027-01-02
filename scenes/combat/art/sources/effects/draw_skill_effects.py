#!/usr/bin/env python3
"""Draw the skill effects (shield, heal, buff, sweep trail) as RGBA PNGs (docs/design/pixel-art.md, 스킬 효과 절).

Usage: python3 scenes/combat/art/sources/effects/draw_skill_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... for shield, heal, buff (64x64, 8 frames each) and
sweep_front, sweep_back (128x64, 6 frames each), sweep_wide_front, sweep_wide_back (288x144, 6 frames each), and a glow layer <effect>_glow with as many frames for each.

Standard library only. The canvas, palette and PNG encoder come from effect_canvas.py, so the same command writes the
same bytes without Pillow. Effect frames have no anti-aliasing: every pixel is fully opaque or fully transparent.
Colours follow the skill and status icons: gold for the holy veil and the battle cry, a mint and ivory cross for
healing, an ivory and gold blade trail for the sweep. Settings are recorded in skill_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from effect_canvas import (FRAMES, GOLD, GOLD_DARK, GOLD_LIGHT, IVORY, MINT, MINT_DARK, MINT_LIGHT, RED,  # noqa: E402
                           RED_DARK, Canvas, glow_around, glow_ellipse, ring_value, spark, write_frames)

DOME_X, DOME_Y, DOME_RADIUS = 32, 33, 26
FEET_X, FEET_Y = 32, 54
SWEEP_FRAMES = 6


def dome_color(x, y, distance):
    """Three-step gold rim lit from the top left."""
    lit = -((x - DOME_X) + (y - DOME_Y)) / DOME_RADIUS
    if distance > 24.4:
        return GOLD if lit > -0.6 else GOLD_DARK
    if distance > 23.0:
        return IVORY if lit > 0.9 else GOLD_LIGHT
    return GOLD if lit > 0.2 else GOLD_DARK


def shield_frame(index):
    canvas = Canvas(64, 64)
    # The rim rises from the ground in three frames, holds with a glint, then breaks into eight drifting shards.
    top = (40, 20, 0)[index] if index < 3 else 0
    breaking = max(0, index - 4)
    for y in range(64):
        for x in range(64):
            dx, dy = x + 0.5 - DOME_X, y + 0.5 - DOME_Y
            distance = math.hypot(dx, dy)
            if y < top or not 21.8 <= distance <= 26.0:
                continue
            if breaking:
                share = (math.atan2(dy, dx) / (2 * math.pi) * 8) % 1.0
                if abs(share - 0.5) > 0.40 - breaking * 0.09 or distance < 21.8 + breaking * 0.7:
                    continue
                push = breaking * 0.8
                canvas.put(round(x + dx / distance * push), round(y + dy / distance * push), dome_color(x, y, distance))
            else:
                canvas.put(x, y, dome_color(x, y, distance))
    if index in (2, 3, 4):
        # The glint runs along the upper left of the finished dome.
        angle = math.radians((200, 225, 250)[index - 2])
        spark(canvas, round(DOME_X + math.cos(angle) * 24), round(DOME_Y + math.sin(angle) * 24),
              (5, 7, 5)[index - 2], (IVORY, IVORY, GOLD_LIGHT))
    canvas.outline()
    return canvas


def shield_glow(index):
    """A film of light over the caster: faint in the middle, brighter toward the rim."""
    strength = (0.15, 0.35, 0.55, 0.6, 0.5, 0.32, 0.18, 0.08)[index]
    pixels = {}
    for y in range(2, 62):
        for x in range(2, 62):
            distance = math.hypot(x + 0.5 - DOME_X, y + 0.5 - DOME_Y) / DOME_RADIUS
            if distance < 1.0:
                level = math.ceil((0.25 + 0.75 * distance ** 3) * 6) / 6
                pixels[(x, y)] = (*GOLD, round(255 * strength * level))
    return pixels


def cross(canvas, cx, cy, arm):
    """Thick healing cross: ivory lit from the top left, mint in the shade."""
    wide = 1 if arm > 2 else 0
    for dy in range(-arm, arm + 1):
        for dx in range(-arm, arm + 1):
            if abs(dx) <= wide or abs(dy) <= wide:
                lit = dx + dy
                canvas.put(cx + dx, cy + dy, IVORY if lit <= 0 else (MINT_LIGHT if lit <= arm - 1 else MINT))


def heal_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    # A mint ring opens at the feet and thins out while crosses and motes rise past the body.
    radius = 8 + 14 * (1 - (1 - t) ** 2)
    inner = 0.55 + 0.35 * t
    for y in range(44, 62):
        for x in range(4, 60):
            d = ring_value(x + 0.5, y + 0.5, FEET_X, FEET_Y, radius, radius / 3.0)
            if inner <= d <= 1.0:
                canvas.put(x, y, MINT_DARK if d > 0.92 or t > 0.8 else (MINT_LIGHT if x + y < 84 else MINT))
    for x, start, delay, arm, speed in ((20, 50, 0.0, 3, 40), (43, 48, 0.1, 3, 32), (32, 44, 0.25, 4, 46),
                                        (12, 42, 0.3, 2, 28), (51, 38, 0.2, 2, 38)):
        rise = t - delay
        if rise < 0:
            continue
        size = arm if rise < 0.5 else max(1, arm - 1)
        cross(canvas, x + round(math.sin(rise * 6 + x) * 1.2), round(start - rise * speed), size)
    for number in range(5):
        rise = (t + number * 0.2) % 1.0
        canvas.put(16 + number * 8, round(50 - rise * 40), MINT_LIGHT if rise < 0.6 else MINT)
    canvas.outline()
    return canvas


def heal_glow(index):
    strength = (0.25, 0.45, 0.6, 0.6, 0.5, 0.38, 0.24, 0.1)[index]
    return glow_ellipse(32, 38, 23, 23, MINT, strength)


def chevron(canvas, top, bright):
    """Thick gold chevron, the same mark as the battle cry status icon."""
    for step in range(-9, 10):
        for thick in range(5):
            if thick == 0:
                color = IVORY if bright or step < 0 else GOLD_LIGHT
            elif thick < 3:
                color = GOLD_LIGHT if step < 0 or bright else GOLD
            else:
                color = GOLD if step < 0 else GOLD_DARK
            canvas.put(32 + step, top + abs(step) + thick, color)


def buff_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    # The shout: a red ring bursts from the feet. Two gold chevrons climb from the body to above the head.
    if index < 5:
        radius = 9 + index * 4
        for y in range(40, 62):
            for x in range(2, 62):
                d = ring_value(x + 0.5, y + 0.5, FEET_X, FEET_Y, radius, radius / 3.6)
                if 0.62 + index * 0.06 <= d <= 1.0:
                    canvas.put(x, y, RED if x + y < 86 and d < 0.93 else RED_DARK)
    lift = round(26 * (1 - (1 - t) ** 2))
    if index < 7:
        chevron(canvas, 40 - lift, False)
    if index >= 1:
        chevron(canvas, 30 - lift, index in (3, 4))
    canvas.outline()
    return canvas


def buff_glow(index):
    t = index / FRAMES
    lift = round(26 * (1 - (1 - t) ** 2))
    strength = (0.3, 0.5, 0.65, 0.7, 0.6, 0.45, 0.28, 0.12)[index]
    return glow_ellipse(32, 42 - lift, 22, 20, GOLD, strength)


def sweep_front_frame(index):
    return sweep_trail(index, (128, 64), 57, 29, 26, 11, 7)


def sweep_back_frame(index):
    return sweep_front_frame(index).flipped_vertically()


def sweep_wide_front_frame(index):
    """The same trail for an absolute success: it reaches the cells two steps away."""
    return sweep_trail(index, (288, 144), 128, 65, 58, 17, 13)


def sweep_wide_back_frame(index):
    return sweep_wide_front_frame(index).flipped_vertically()


def sweep_trail(index, size, rx, ry, outer_cy, blade, sparks):
    """A crescent of radii rx and ry whose thickest part is blade pixels, with sparks along its outer edge."""
    canvas = Canvas(*size)
    cx = size[0] // 2
    inner_cy = outer_cy - blade
    # The blade runs from left to right in three frames; the tail catches up and the trail thins from the inside.
    head = (0.42, 0.82, 1.0, 1.0, 1.0, 1.0)[index]
    tail = (0.0, 0.0, 0.05, 0.28, 0.52, 0.74)[index]
    thin = (1.0, 1.0, 1.0, 0.75, 0.5, 0.3)[index]
    for x in range(cx - rx, cx + rx):
        u = (x + 0.5 - (cx - rx)) / (2.0 * rx)
        if not tail <= u <= head:
            continue
        bow = math.sqrt(max(0.0, 1.0 - ((x + 0.5 - cx) / rx) ** 2))
        outer = outer_cy + ry * bow
        # Pointed at the head, long taper toward the tail.
        width = min(1.0, (u - tail) / 0.45) ** 0.8 * min(1.0, (head - u) / 0.10 + 0.1)
        thick = max(1.0, (outer - max(outer_cy, inner_cy + ry * bow)) * width * thin)
        for y in range(round(outer - thick), round(outer)):
            depth = (outer - y) / thick
            canvas.put(x, y, IVORY if depth < 0.45 else (GOLD_LIGHT if depth < 0.7 else (
                GOLD if depth < 0.9 else GOLD_DARK)))
    # Sparks fly off the outer edge once the blade has passed.
    if index >= 2:
        for number in range(sparks):
            u = 0.2 + number * 0.12 * 7 / sparks
            bow = math.sqrt(1.0 - (2 * u - 1) ** 2)
            drift = 2 + (index - 2) * 2 + number % 3
            canvas.put(round(cx - rx + 2 * rx * u + drift), round(outer_cy + ry * bow + drift * 0.4),
                       GOLD_LIGHT if index < 4 else GOLD)
    canvas.outline()
    return canvas


def sweep_glow(draw):
    return lambda index: glow_around(draw(index), GOLD, 5, (0.7, 0.8, 0.8, 0.6, 0.4, 0.2)[index])


EFFECTS = (
    ("shield", FRAMES, shield_frame),
    ("heal", FRAMES, heal_frame),
    ("buff", FRAMES, buff_frame),
    ("sweep_front", SWEEP_FRAMES, sweep_front_frame),
    ("sweep_back", SWEEP_FRAMES, sweep_back_frame),
    ("sweep_wide_front", SWEEP_FRAMES, sweep_wide_front_frame),
    ("sweep_wide_back", SWEEP_FRAMES, sweep_wide_back_frame),
)
GLOWS = (
    ("shield_glow", FRAMES, shield_glow, (64, 64)),
    ("heal_glow", FRAMES, heal_glow, (64, 64)),
    ("buff_glow", FRAMES, buff_glow, (64, 64)),
    ("sweep_front_glow", SWEEP_FRAMES, sweep_glow(sweep_front_frame), (128, 64)),
    ("sweep_back_glow", SWEEP_FRAMES, sweep_glow(sweep_back_frame), (128, 64)),
    ("sweep_wide_front_glow", SWEEP_FRAMES, sweep_glow(sweep_wide_front_frame), (288, 144)),
    ("sweep_wide_back_glow", SWEEP_FRAMES, sweep_glow(sweep_wide_back_frame), (288, 144)),
)


if __name__ == "__main__":
    sys.exit(write_frames(sys.argv, "draw_skill_effects.py", EFFECTS, GLOWS))
