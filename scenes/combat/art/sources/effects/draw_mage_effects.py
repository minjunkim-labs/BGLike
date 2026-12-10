#!/usr/bin/env python3
"""Draw mage combat effects (keystone projectile, fissure open/close) as RGBA PNGs.

Usage: python3 scenes/combat/art/sources/effects/draw_mage_effects.py <output-directory>
Writes <output-directory>/<effect>/000.png ... for:
- keystone (32x32, 4 frames): lobbed earthen stone projectile tumbling in flight
- fissure_open (64x64, 4 frames): ground splitting open into a chasm
- fissure_close (64x64, 4 frames): chasm sealing shut with settling dust

Standard library only (reuses encode_png from draw_hit_effects.py), so the same
command writes the exact same bytes without Pillow. No anti-aliasing: every pixel
is fully opaque or fully transparent. Settings are recorded in
mage_effect_generation.json.
"""

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_hit_effects import encode_png  # noqa: E402

MARGIN = 2
OUTLINE = (9, 11, 14)  # #090B0E
CHASM = (13, 15, 20)  # #0D0F14 background token
STONE_DARK = (104, 94, 98)
STONE_MID = (133, 115, 108)
STONE_LIGHT = (197, 178, 159)
EARTH_DARK = (138, 92, 56)
EARTH_MID = (155, 99, 51)
DUST_LIGHT = (245, 205, 140)
BRASS = (229, 169, 82)  # #E5A952
WHITE = (242, 233, 216)  # #F2E9D8


class Canvas:
    def __init__(self, width, height):
        self.width = width
        self.height = height
        self.pixels = {}

    def put(self, x, y, color):
        if MARGIN <= x < self.width - MARGIN and MARGIN <= y < self.height - MARGIN:
            self.pixels[(x, y)] = color

    def rect(self, x0, y0, w, h, color):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.put(x, y, color)

    def disc(self, cx, cy, radius, color):
        r2 = radius * radius
        for y in range(-radius, radius + 1):
            for x in range(-radius, radius + 1):
                if x * x + y * y <= r2:
                    self.put(cx + x, cy + y, color)

    def ellipse(self, cx, cy, rx, ry, color):
        if rx <= 0 or ry <= 0:
            return
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                dx = (x - cx) / rx
                dy = (y - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.put(x, y, color)

    def outline(self):
        edge = set()
        for x, y in self.pixels:
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) not in self.pixels:
                    edge.add((nx, ny))
        for x, y in edge:
            self.put(x, y, OUTLINE)

    def png(self):
        return encode_png(self.pixels, self.width, self.height)


def _rotate_point(x, y, turns):
    """Rotate integer coordinate around (15.5, 15.5) by turns * 90 degrees."""
    rx, ry = x, y
    for _ in range(turns % 4):
        rx, ry = 31 - ry, rx
    return rx, ry


def keystone_frame(index):
    """Draw a 32x32 tumbling angular stone projectile with brass resonance glint."""
    canvas = Canvas(32, 32)
    # Chiseled wedge-stone (쐐기돌) silhouette in base orientation (before 90-degree tumble).
    # Asymmetric width vs height makes the 90-degree tumbling animation read clearly.
    base_pixels = []
    for y in range(11, 21):
        for x in range(8, 24):
            dx = x - 15.5
            dy = y - 15.5
            # Tapered wedge-stone shape: wider horizontally, tapered slightly on one end
            max_dy = 4.2 if dx < 2.0 else 3.2
            if abs(dx) <= 7.0 and abs(dy) <= max_dy and abs(dx) * 0.65 + abs(dy) <= 7.2:
                base_pixels.append((x, y))

    for x, y in base_pixels:
        rx, ry = _rotate_point(x, y, index)
        # Light from upper-left in final orientation
        light_score = (15.5 - rx) + (15.5 - ry)
        if light_score >= 4.0:
            color = STONE_LIGHT
        elif light_score >= -1.5:
            color = STONE_MID
        else:
            color = STONE_DARK
        canvas.put(rx, ry, color)

    # Earth/brass resonance vein that tumbles with the stone
    vein_base = ((14, 15), (15, 15), (16, 16), (17, 16))
    for vx, vy in vein_base:
        rx, ry = _rotate_point(vx, vy, index)
        canvas.put(rx, ry, BRASS if (vx + vy) % 2 == 0 else DUST_LIGHT)

    # Small trailing dust speck
    trails = ((6, 17), (7, 19), (6, 15), (7, 17))
    tx, ty = trails[index]
    canvas.put(tx, ty, DUST_LIGHT)
    canvas.put(tx + 1, ty, EARTH_MID)

    canvas.outline()
    return canvas


def _draw_chasm(canvas, half_w, half_h, cy=46):
    """Draw a jagged isometric ground crack/chasm centered at (32, cy)."""
    # Outer upturned earth rim
    canvas.ellipse(32, cy, half_w + 4, half_h + 3, EARTH_DARK)
    canvas.ellipse(31, cy - 1, half_w + 3, half_h + 2, EARTH_MID)
    # Inner dark chasm void
    for y in range(cy - half_h, cy + half_h + 1):
        for x in range(32 - half_w, 32 + half_w + 1):
            dx = (x - 32) / max(1, half_w)
            dy = (y - cy) / max(1, half_h)
            jag = 0.14 if ((x // 3 + y // 2) % 2 == 0) else -0.10
            if dx * dx + dy * dy <= 1.0 + jag:
                if y < cy - half_h // 2:
                    canvas.put(x, y, STONE_DARK)
                else:
                    canvas.put(x, y, CHASM)


def _draw_clod(canvas, x, y, size, color, highlight):
    canvas.rect(x, y, size, size, color)
    canvas.put(x, y, highlight)


def fissure_open_frame(index):
    """Draw 64x64 chasm splitting open on an isometric tile surface."""
    canvas = Canvas(64, 64)
    if index == 0:
        # Initial fault crack zig-zagging across the tile with bright impact spark
        for step in range(-12, 13):
            x = 32 + step
            y = 46 + (step // 4) % 2 - ((step + 2) // 5) % 2
            canvas.put(x, y, CHASM)
            canvas.put(x, y + 1, CHASM)
            canvas.put(x, y - 1, EARTH_MID)
        for sx, sy in ((26, 43), (32, 42), (38, 44)):
            canvas.put(sx, sy, WHITE)
            canvas.put(sx + 1, sy, DUST_LIGHT)
    elif index == 1:
        # Crack widens rapidly and launches stone/earth clods upward
        _draw_chasm(canvas, 14, 6)
        clods = ((22, 34, 3, STONE_MID, STONE_LIGHT),
                 (38, 32, 3, EARTH_MID, DUST_LIGHT),
                 (30, 26, 4, STONE_DARK, STONE_MID),
                 (16, 40, 2, EARTH_DARK, EARTH_MID),
                 (45, 39, 2, STONE_MID, STONE_LIGHT))
        for x, y, size, color, hi in clods:
            _draw_clod(canvas, x, y, size, color, hi)
        canvas.disc(20, 42, 2, DUST_LIGHT)
        canvas.disc(44, 42, 2, DUST_LIGHT)
    elif index == 2:
        # Full chasm mouth with peak airborne debris and rising dust clouds
        _draw_chasm(canvas, 20, 9)
        clods = ((18, 22, 3, STONE_MID, STONE_LIGHT),
                 (42, 20, 3, STONE_DARK, STONE_MID),
                 (31, 15, 3, EARTH_MID, DUST_LIGHT),
                 (12, 32, 2, EARTH_MID, DUST_LIGHT),
                 (49, 30, 2, STONE_MID, STONE_LIGHT))
        for x, y, size, color, hi in clods:
            _draw_clod(canvas, x, y, size, color, hi)
        for dx, dy in ((14, 44), (50, 44), (24, 36), (40, 36)):
            canvas.disc(dx, dy, 3, DUST_LIGHT)
            canvas.put(dx - 1, dy - 1, WHITE)
    else:
        # Settled jagged chasm rim with dissipating dust specks
        _draw_chasm(canvas, 21, 9)
        for dx, dy in ((12, 38), (51, 39), (22, 32), (42, 31), (32, 28)):
            canvas.rect(dx, dy, 2, 2, DUST_LIGHT)
    canvas.outline()
    return canvas


def fissure_close_frame(index):
    """Draw 64x64 chasm sealing shut back into solid ground."""
    canvas = Canvas(64, 64)
    if index == 0:
        # Wide chasm rim with earth chunks surging inward from both sides
        _draw_chasm(canvas, 19, 8)
        for x, y in ((14, 38), (47, 38), (20, 34), (42, 34)):
            _draw_clod(canvas, x, y, 3, EARTH_MID, DUST_LIGHT)
    elif index == 1:
        # Narrowing fault with colliding stone ridges and central dust burst
        _draw_chasm(canvas, 11, 5)
        canvas.disc(32, 41, 4, DUST_LIGHT)
        canvas.disc(32, 40, 2, WHITE)
        for x, y in ((24, 36), (38, 36)):
            _draw_clod(canvas, x, y, 3, STONE_MID, STONE_LIGHT)
    elif index == 2:
        # Thin sealing crack with settling earth clods and drifting dust
        for step in range(-10, 11):
            x = 32 + step
            y = 46 + (step // 5) % 2
            canvas.put(x, y, EARTH_DARK)
            canvas.put(x, y - 1, EARTH_MID)
        for dx, dy in ((22, 40), (32, 36), (42, 40)):
            canvas.disc(dx, dy, 2, DUST_LIGHT)
    else:
        # Faint dust wisps over restored ground
        for dx, dy in ((20, 44), (29, 41), (36, 42), (44, 44)):
            canvas.rect(dx, dy, 2, 2, DUST_LIGHT)
            canvas.put(dx, dy, WHITE)
    canvas.outline()
    return canvas


EFFECTS = (
    ("keystone", 4, keystone_frame),
    ("fissure_open", 4, fissure_open_frame),
    ("fissure_close", 4, fissure_close_frame),
)


def main(argv):
    if len(argv) != 2:
        print("usage: draw_mage_effects.py <output-directory>", file=sys.stderr)
        return 2
    for folder, count, draw in EFFECTS:
        output = Path(argv[1]) / folder
        output.mkdir(parents=True, exist_ok=True)
        for index in range(count):
            path = output / ("%03d.png" % index)
            path.write_bytes(draw(index).png())
            print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
