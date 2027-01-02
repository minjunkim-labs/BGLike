#!/usr/bin/env python3
"""Draw the rolling ground of the mage's crust wave as RGBA PNGs (docs/design/pixel-art.md, 지각 해일 절).

Usage: python3 scenes/combat/art/sources/effects/draw_crust_wave_effect.py <output-directory>
Writes <output-directory>/<effect>/000.png ... 007.png (136x112, 8 frames each) for crust_wave and crust_wave_back.

Each picture covers one map cell (a 128x64 diamond). The crest crosses exactly one cell in four frames, so neighbouring
cells that start four frames apart join into one wave. crust_wave rolls toward the lower right of the screen and
crust_wave_back toward the upper left; the game mirrors both for the other two directions.

Standard library only: canvas, PNG encoder and random numbers come from effect_canvas.py and the earth clods from
draw_impact_effects.py. Colours come from the shared 32-colour unit palette. No anti-aliasing: every pixel is fully
opaque or fully transparent. Settings are recorded in crust_wave_effect_generation.json.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_impact_effects import WOOD, chunk  # noqa: E402
from effect_canvas import FRAMES, OUTLINE, Canvas, Rng  # noqa: E402

WIDTH, HEIGHT = 136, 112
# The cell surface centre in the picture. The crest stands 26 px above it.
SURFACE_X, SURFACE_Y = 68, 76
HALF_W, HALF_H = 64, 32
CREST = 26
SPREAD = 0.5  # half the length of the wave, in cells
STEPS = 192  # samples along each side of the cell; more than one per pixel
PLATE_ROWS, PLATE_COLUMNS = 6, 4  # broken plates across the wave and along its path
SOIL_DARK, SOIL, SOIL_LIGHT, SOIL_EDGE = WOOD  # #4A2E26 #8A5C38 #B07848 #E5A952
STONE_DARK, STONE, STONE_LIGHT = (104, 94, 98), (150, 140, 121), (226, 208, 160)  # #685E62 #968C79 #E2D0A0


def scatter_plates():
    """Centres of the broken plates: (u, v, lift in px, is stone). The pattern repeats every cell along the path."""
    rng = Rng(41)
    plates = []
    for row in range(PLATE_ROWS):
        for column in range(PLATE_COLUMNS):
            u = (column + (0.5 if row % 2 else 0.0) + rng.uniform(-0.3, 0.3)) / PLATE_COLUMNS
            v = (row + 0.5 + rng.uniform(-0.3, 0.3)) / PLATE_ROWS - 0.5
            plates.append((u % 1.0, v, rng.uniform(-3, 3), (row * 3 + column * 2) % 7 in (0, 3, 5)))
    return plates


PLATES = scatter_plates()


def plate_at(u, v):
    """The plate a place belongs to and whether the place is in a crack between two plates."""
    nearest, second, found = 9.0, 9.0, None
    for plate in PLATES:
        across = abs((u - plate[0] + 0.5) % 1.0 - 0.5)
        gap = math.hypot(across * 1.1, v - plate[1])
        if gap < nearest:
            nearest, second, found = gap, nearest, plate
        elif gap < second:
            second = gap
    return found, second - nearest < 0.026


def height(along, crest):
    """Height of the ground at a place along the wave's path. Steeper in front of the crest than behind it."""
    gap = (along - crest) / SPREAD
    if abs(gap) >= 1:
        return 0.0
    return CREST * math.cos(gap * math.pi / 2) ** (2.2 if gap > 0 else 1.5)


def ground_color(plate, slope, grain):
    """Light on the side of the wave that faces up, darker on the side that falls away. grain (0 to 1) roughens the plate."""
    ramp = (SOIL_DARK, STONE_DARK, STONE, STONE_LIGHT) if plate[3] else (SOIL_DARK, SOIL, SOIL_LIGHT, SOIL_EDGE)
    level = 2 if slope > 0.12 else 1
    if grain > 0.94 and level < 3:
        level += 1
    elif grain < 0.05:
        level -= 1
    return ramp[level]


def draw_ground(canvas, crest, way, reach):
    """Raised ground from u = -reach to reach, back to front, so the near side hides the far side."""
    for a in range(round(STEPS * reach * 2)):
        u = (a + 0.5) / STEPS - reach
        base = height(u * way, crest)
        if base < 2.0:
            continue
        # Where the ground climbs toward the viewer's far side it catches the light.
        slope = (height((u + 0.02) * way, crest) - base) / (0.02 * 2 * HALF_W)
        for b in range(STEPS):
            v = (b + 0.5) / STEPS - 0.5
            plate, crack = plate_at(u, v)
            rise = base + plate[2] * min(1.0, base / CREST * 1.4) - (2 if crack else 0)
            if rise < 1.0:
                continue
            x = round(SURFACE_X + (u - v) * HALF_W - 0.5)
            ground = round(SURFACE_Y + (u + v) * HALF_H)
            top = round(ground - rise)
            # Two-pixel grains stay on the plate while it moves.
            spot = (math.floor(u * HALF_W * 0.7) * 7919 + math.floor(v * HALF_W * 0.7) * 104729) & 0xFFFF
            grain = ((spot * 40503) & 0xFFFF) / 0xFFFF
            color = SOIL_DARK if crack else ground_color(plate, slope + plate[2] * 0.03, grain)
            # The upper rim of every plate catches the light.
            if not crack and slope > -0.4 and plate_at(u - 0.03, v)[1]:
                color = STONE_LIGHT if plate[3] else SOIL_EDGE
            for y in (top, top + 1, top + 2):
                canvas.put(x, min(y, ground), color)
            # The open near sides of the cell show the soil under the plates.
            if b == STEPS - 1 or a == round(STEPS * reach * 2) - 1:
                for y in range(top + 3, ground + 1):
                    depth = y - top
                    pebble = (x * 7 + depth * 3) % 23 < 3
                    canvas.put(x, y, SOIL_LIGHT if depth < 6 else ((STONE_DARK if pebble else SOIL) if depth < 15 else SOIL_DARK))


def draw_clods(canvas, crest, way, index):
    """Clods jump off the crest and fall behind it."""
    rng = Rng(29)
    for number in range(9):
        side = rng.uniform(-0.45, 0.45)
        start = rng.uniform(-0.4, 0.4)
        speed = rng.uniform(16, 30)
        size = (5, 4, 3)[number % 3]
        age = crest - start + 0.1
        if not 0.0 < age < 0.85:
            continue
        drift = (start + 0.35 * age) * way
        x = SURFACE_X + (drift - side) * HALF_W
        y = SURFACE_Y + (drift + side) * HALF_H - CREST * 0.8 - speed * age * 2.2 + 95 * age * age
        chunk(canvas, round(x) - size // 2, round(y) - size // 2, size, WOOD, number + index)


def wave_frame(index, way):
    """way is 1 when the wave rolls toward the viewer (lower right) and -1 when it rolls away."""
    crest = -0.5 - SPREAD + (index + 0.5) / FRAMES * (1 + 2 * SPREAD)
    canvas = Canvas(WIDTH, HEIGHT)
    draw_ground(canvas, crest, way, 0.5)
    draw_clods(canvas, crest, way, index)
    filled = set(canvas.pixels)
    canvas.outline()
    # No outline where the wave goes on into the next cell.
    whole = Canvas(WIDTH, HEIGHT)
    draw_ground(whole, crest, way, 1.0)
    for place in whole.pixels:
        if place in canvas.pixels and place not in filled:
            del canvas.pixels[place]
    return canvas


EFFECTS = (
    ("crust_wave", lambda index: wave_frame(index, 1)),
    ("crust_wave_back", lambda index: wave_frame(index, -1)),
)


def main(argv):
    if len(argv) != 2:
        print("usage: draw_crust_wave_effect.py <output-directory>", file=sys.stderr)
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
