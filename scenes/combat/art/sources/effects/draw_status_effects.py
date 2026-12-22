#!/usr/bin/env python3
"""Draw the status effects (stun, burn, poison, fallen, ignite) as RGBA PNGs (docs/design/pixel-art.md, 상태 이상 효과 절).

Usage: python3 scenes/combat/art/sources/effects/draw_status_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... for stun, burn, poison, fallen, ignite (64x64, 8 frames each) and the glow layers burn_glow, poison_glow, ignite_glow (64x64, 8 frames each).

Standard library only. The canvas, palette and PNG encoder come from effect_canvas.py, so the same command writes the
same bytes without Pillow. Effect frames have no
anti-aliasing: every pixel is fully opaque or fully transparent. Glow frames are the one exception: one palette colour
with stepped soft alpha, which the game adds on top of the scene. Settings are recorded in status_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from effect_canvas import (FRAMES, GOLD, GOLD_DARK, GOLD_LIGHT, IVORY, Canvas, Rng, glow_ellipse,  # noqa: E402
                           shaded_ball, write_frames)

# The gold star of the stun status icon, 9 px wide in front of the head and a small one behind it.
STAR_FRONT = ("....#....", "...###...", "...###...", "#########", ".#######.", "..#####..", ".#######.", ".###.###.",
              ".#.....#.")
STAR_BACK = ("..#..", "#####", ".###.", "#...#")


def star(canvas, cx, cy, rows, bright):
    height, width = len(rows), len(rows[0])
    for y, row in enumerate(rows):
        for x, cell in enumerate(row):
            if cell == "#":
                lit = (x - width // 2) + (y - height // 2)
                color = GOLD_LIGHT if lit < -1 else (GOLD if lit < 3 else GOLD_DARK)
                canvas.put(cx - width // 2 + x, cy - height // 2 + y, IVORY if bright and lit < 0 else color)


def stun_frame(index):
    canvas = Canvas(64, 64)
    # Three stars circle over the head once (unit frames put the head at about y=14): big in front, small behind.
    turns = sorted(((index / FRAMES + number / 3.0) * 2 * math.pi for number in range(3)), key=math.sin)
    for angle in turns:  # back to front, so the last one is the nearest
        front = math.sin(angle) > -0.3
        star(canvas, 32 + round(math.cos(angle) * 15), 11 + round(math.sin(angle) * 4),
             STAR_FRONT if front else STAR_BACK, angle == turns[-1])
    canvas.outline()
    return canvas


# 2026-12-22 #1045: burn, poison, fallen and ignite are redrawn with the shared 32-colour unit palette
# (scenes/combat/art/sources/palettes/unit_palette.hex) and three-step shading, 8 frames at 24 fps.
# Fire and poison also get a soft glow layer (<effect>_glow) that the game adds on top with additive blending.
FIRE_DEEP = (122, 48, 64)  # #7A3040
FIRE_RED = (190, 90, 100)  # #BE5A64
FIRE_ORANGE = (160, 106, 48)  # #A06A30
FIRE_AMBER = (229, 169, 82)  # #E5A952
FIRE_YELLOW = (255, 229, 154)  # #FFE59A
FIRE_WHITE = (242, 233, 216)  # #F2E9D8
POISON_PURPLE = (94, 64, 104)  # #5E4068
POISON_DARK = (94, 114, 49)  # #5E7231
POISON_MID = (143, 141, 66)  # #8F8D42
POISON_LIGHT = (158, 240, 230)  # #9EF0E6
POISON_SHINE = (226, 208, 160)  # #E2D0A0
DUST_DARK = (104, 94, 98)  # #685E62
DUST_MID = (150, 140, 121)  # #968C79
DUST_LIGHT = (226, 208, 160)  # #E2D0A0
DUST_WHITE = (242, 233, 216)  # #F2E9D8
FIRE_GLOW = FIRE_AMBER
POISON_GLOW = (111, 176, 168)  # #6FB0A8


def flame(canvas, cx, base, height, width, phase, edge, mid, core, tip):
    """A teardrop flame tongue that sways: edge, mid and core bands, darker tip."""
    for row in range(height):
        k = row / height
        half = width * math.sin(math.pi * min(1.0, k + 0.12)) ** 0.9 * (1.0 - k * 0.55)
        x0 = cx + 1.8 * math.sin(phase + row * 0.3) * k * 1.6
        for x in range(round(x0 - half), round(x0 + half) + 1):
            e = abs(x - x0) / max(0.6, half)
            if k > 0.82:
                color = tip if e > 0.3 else edge
            elif e > 0.68:
                color = tip if k > 0.55 else edge
            elif e > 0.36:
                color = mid
            else:
                color = core if k < 0.35 else FIRE_YELLOW
            canvas.put(x, base - row, color)


def burn_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    phase = t * 2 * math.pi
    # Five flame tongues lick up the body and flicker; sparks rise.
    for number, (x, base, height, width, offset) in enumerate(
            ((21, 55, 14, 4.0, 0.0), (32, 52, 22, 5.0, 1.7), (43, 55, 15, 4.0, 3.1), (27, 40, 9, 2.6, 4.4),
             (38, 36, 8, 2.4, 2.2))):
        grown = round(height * (0.75 + 0.35 * (0.5 + 0.5 * math.sin(phase * 2 + offset * 2))))
        flame(canvas, x, base, grown, width, phase * 2 + offset, FIRE_ORANGE, FIRE_AMBER, FIRE_WHITE, FIRE_RED)
    for number in range(4):
        rise = (t + number * 0.25) % 1.0
        canvas.put(round(26 + number * 5 + 3 * math.sin(phase + number)), round(46 - rise * 30),
                   FIRE_YELLOW if rise < 0.5 else FIRE_AMBER)
    canvas.outline()
    return canvas


def poison_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    phase = t * 2 * math.pi
    # A two-tone puddle at the feet and hollow bubbles that rise, sway and pop over the head.
    for dx in range(-15, 16):
        for dy in range(-3, 4):
            value = (dx / 15.0) ** 2 + (dy / 3.5) ** 2
            if value <= 1.0:
                canvas.put(32 + dx, 55 + dy, POISON_PURPLE if value > 0.45 else POISON_DARK)
    rng = Rng(3)
    for number in range(6):
        rise = (t + number / 6.0) % 1.0
        start = round(rng.uniform(20, 44))
        radius = 3 if number % 2 == 0 else 2
        x = round(start + 2 * math.sin(phase + number * 1.7))
        y = round(52 - rise * 40)
        size = radius if rise < 0.7 else max(1, radius - 1)
        if rise >= 0.92:
            continue
        for dy in range(-size - 1, size + 2):
            for dx in range(-size - 1, size + 2):
                distance = math.hypot(dx, dy)
                if size - 0.3 <= distance <= size + 0.7:
                    canvas.put(x + dx, y + dy, POISON_MID if dx + dy > 0 else POISON_LIGHT)
                elif distance < size - 0.3:
                    canvas.put(x + dx, y + dy, POISON_DARK)
        canvas.put(x - max(1, size // 2), y - max(1, size // 2), POISON_SHINE)
    for number in range(2):
        pop = (t * 2 + number * 0.5) % 1.0
        if pop < 0.25:
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                canvas.put(24 + number * 16 + dx, 14 + dy, POISON_LIGHT)
    canvas.outline()
    return canvas


def dust_puff(canvas, x, y, radius):
    shaded_ball(canvas, x, y, radius, DUST_DARK, DUST_MID, DUST_LIGHT, DUST_WHITE)


def fallen_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    # Big dust puffs burst at the feet, roll sideways and shrink.
    spread = round(6 + 18 * (1 - (1 - t) ** 2))
    size = 5 if t < 0.5 else (4 if t < 0.75 else 3)
    for side in (-1, 1):
        for step in range(3):
            dust_puff(canvas, 32 + side * (spread - step * 5), 54 - step - round(4 * t * (step == 1)),
                      max(1, size - (step == 2)))
    if t < 0.25:
        for dx in (-4, 0, 4):
            canvas.put(32 + dx, 49, DUST_WHITE)
    canvas.outline()
    return canvas


def ignite_frame(index):
    canvas = Canvas(64, 64)
    t = index / FRAMES
    base = 56
    phase = t * 14
    # A cluster of red-orange tongues bursts from the oil tile, stands for a moment and breaks into sparks.
    grow = min(1.0, t / 0.3)
    fade = 1.0 if t < 0.7 else max(0.0, (1.0 - t) / 0.3)
    strength = grow * fade
    if strength > 0.05:
        # The tongues share one heat field so they read as one blaze, not stripes.
        heat = {}
        for x0, height, width, offset in ((32, 52, 8.0, 0.0), (23, 34, 5.5, 1.9), (41, 36, 5.5, 3.3),
                                          (27, 44, 4.5, 5.0), (37, 42, 4.5, 2.4)):
            grown = round(height * strength * (0.85 + 0.15 * math.sin(phase + offset)))
            for row in range(max(0, grown)):
                k = row / grown
                half = width * (0.7 + 0.3 * grow) * math.sin(math.pi * min(1.0, k + 0.12)) ** 0.9 * (1.0 - k * 0.55)
                center = x0 + 1.8 * math.sin(phase + offset + row * 0.3) * k * 1.6
                for x in range(round(center - half), round(center + half) + 1):
                    value = (1.0 - abs(x - center) / max(0.6, half)) * (1.0 - 0.5 * k)
                    key = (x, base - row)
                    heat[key] = max(heat.get(key, 0.0), value)
        for (x, y), value in heat.items():
            if value > 0.72:
                color = FIRE_WHITE if y > base - 8 else FIRE_YELLOW
            elif value > 0.5:
                color = FIRE_AMBER
            elif value > 0.22:
                color = FIRE_RED
            else:
                color = FIRE_DEEP
            canvas.put(x, y, color)
    spread = round(8 + 14 * min(1.0, t / 0.5))
    for side in (-1, 1):
        for step in range(2):
            shaded_ball(canvas, 32 + side * (spread - step * 5), base - 1 - step, max(1, 3 - step),
                        FIRE_DEEP, FIRE_RED, FIRE_AMBER, FIRE_YELLOW)
    if t > 0.3:
        rng = Rng(5)
        for number in range(12):
            angle = rng.uniform(-2.6, -0.5)
            speed = rng.uniform(16, 30)
            u = (t - 0.3) / 0.7
            canvas.put(round(32 + math.cos(angle) * speed * u), round(22 + math.sin(angle) * speed * u + 18 * u * u),
                       FIRE_YELLOW if u < 0.5 else FIRE_AMBER)
    canvas.outline()
    return canvas


def burn_glow(index):
    t = index / FRAMES
    return glow_ellipse(32, 46, 20, 18, FIRE_GLOW, 0.55 + 0.15 * math.sin(t * 4 * math.pi))


def poison_glow(index):
    return glow_ellipse(32, 54, 20, 8, POISON_GLOW, 0.5)


def ignite_glow(index):
    t = index / FRAMES
    strength = min(1.0, t / 0.3) * (1.0 if t < 0.7 else max(0.0, (1.0 - t) / 0.3))
    return glow_ellipse(32, 36, 22, 26, FIRE_GLOW, 0.9 * strength)


EFFECTS = (
    ("stun", FRAMES, stun_frame),
    ("burn", FRAMES, burn_frame),
    ("poison", FRAMES, poison_frame),
    ("fallen", FRAMES, fallen_frame),
    ("ignite", FRAMES, ignite_frame),
)
GLOWS = (
    ("burn_glow", FRAMES, burn_glow, (64, 64)),
    ("poison_glow", FRAMES, poison_glow, (64, 64)),
    ("ignite_glow", FRAMES, ignite_glow, (64, 64)),
)


if __name__ == "__main__":
    sys.exit(write_frames(sys.argv, "draw_status_effects.py", EFFECTS, GLOWS))
