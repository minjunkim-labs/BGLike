#!/usr/bin/env python3
"""Draw the title screen night camp (docs/design/pixel-art.md, UI 절).

Usage: python3 scenes/ui/art/sources/draw_title_scene.py <output-directory>

Writes sky.png, moon.png, clouds.png, land.png, ground.png, tent.png, log.png, pit_back.png, pit_front.png and flame.png.
Heroes and trees are not drawn here: the title screen uses the combat sprites.
The scene is 640x340 texels. A 16:9 screen shows 320x180 of it; the rest is for wider and taller windows.
Every color is in the master palette except the two ember reds of the flame and log ends. Alpha is 0 or 255.
Needs Pillow. The same command writes the same pixels.
"""

from pathlib import Path
import math
import random
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / "scenes/combat/art/sources"))
import draw_terrain  # noqa: E402

WIDTH, HEIGHT = 640, 340
NEAR = 216  # rows below this are only seen in windows taller than 16:10
HORIZON = 118  # first ground row behind the camp
FIRE = (372, 158)  # middle of the camp fire on the ground


def rgb(value):
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


CLEAR = (0, 0, 0, 0)
OUTLINE = rgb("090b0e")
VOID = rgb("0d0f14")
IRON = [rgb(c) for c in ("23262e", "323842", "414b57", "525f6c")]
INK = rgb("20222e")
STEEL = [rgb(c) for c in ("3a4354", "525e75", "7f8a9c", "b4bcc8")]
IVORY = rgb("f2e9d8")
BONE = rgb("e2d0a0")
CLOTH = [rgb(c) for c in ("4a2e26", "685e62", "968c79", "e2d0a0")]
WOOD = [rgb(c) for c in ("21150f", "37281d", "533d29", "6e5638")]
BARK = [rgb(c) for c in ("4a2e26", "8a5c38", "b07848")]
STONE = [rgb(c) for c in ("2b251f", "3c372e", "4f4a3e", "615e50")]
LEAF = [rgb("172316"), rgb("2d3a21")]
MOSS = [rgb(c) for c in ("14261d", "1d3123", "283c2a", "364831")]
GRASS = [rgb(c) for c in ("1f271c", "2a3122", "363c2a", "444732")]
# Fire has no master-palette token, like the burn effect. Two ember reds go under the shared golds.
FLAME = [rgb(c) for c in ("a8321f", "e0662a", "e5a952", "ffe59a", "f2e9d8")]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


class Noise:
    """Smooth value noise, optionally periodic in y."""

    def __init__(self, seed):
        self.seed = seed
        self.cache = {}

    def at(self, ix, iy):
        if (ix, iy) not in self.cache:
            key = (self.seed * 73856093) ^ (ix * 19349663) ^ (iy * 83492791)
            self.cache[ix, iy] = random.Random(key).random()
        return self.cache[ix, iy]

    def get(self, x, y, wrap=0):
        ix, iy = math.floor(x), math.floor(y)
        fx, fy = x - ix, y - iy
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        row = []
        for dy in (0, 1):
            y0 = (iy + dy) % wrap if wrap else iy + dy
            a, b = self.at(ix, y0), self.at(ix + 1, y0)
            row.append(a + (b - a) * fx)
        return row[0] + (row[1] - row[0]) * fy


def outlined(image):
    """Paint the 4-neighbour outside edge with the shared outline."""
    source = image.copy()
    pixels, out = source.load(), image.load()
    for y in range(image.height):
        for x in range(image.width):
            if pixels[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < image.width and 0 <= y + dy < image.height and pixels[x + dx, y + dy][3]:
                    out[x, y] = OUTLINE
                    break
    return image


def sky():
    """Night sky in flat bands with a short ordered-dither edge."""
    image = Image.new("RGBA", (WIDTH, HORIZON + 8), VOID)
    put = image.load()
    bands = [VOID, INK, IRON[1], STEEL[0], STEEL[1]]
    edges = [32, 58, 84, 108]
    wave = Noise(4)
    for y in range(image.height):
        for x in range(WIDTH):
            level = y + (wave.get(x / 80, y / 40) - 0.5) * 26 + (BAYER[y % 4][x % 4] / 16 - 0.5) * 9
            put[x, y] = bands[sum(level > edge for edge in edges)]
    return image


def moon():
    """The moon alone, so the night tint of the sky does not turn it green."""
    image = Image.new("RGBA", (30, 30), CLEAR)
    put = image.load()
    mx = my = 15
    for y in range(-14, 15):
        for x in range(-14, 15):
            if x * x + y * y <= 184:
                put[mx + x, my + y] = IVORY if (x + 5) ** 2 + (y + 5) ** 2 < 230 else BONE
    for cx, cy, rx, ry in ((-5, 2, 4, 3), (-1, 5, 3, 2), (3, -5, 3, 2), (6, 1, 1, 1), (-3, -8, 1, 1)):
        for y in range(-ry, ry + 1):
            for x in range(-rx, rx + 1):
                if (x / (rx + 0.3)) ** 2 + (y / (ry + 0.3)) ** 2 <= 1:
                    put[mx + cx + x, my + cy + y] = BONE
    return image


def clouds():
    """Long flat night clouds. They wrap around so the title screen can drift them."""
    image = Image.new("RGBA", (WIDTH, 100), CLEAR)
    put = image.load()
    rng = random.Random(8)
    for cx, cy, half in ((60, 44, 52), (215, 26, 40), (322, 62, 46), (500, 30, 42), (600, 46, 44), (150, 72, 50),
                         (520, 78, 56), (400, 84, 40)):
        puffs = [(rng.randint(-half + 12, half - 12), rng.randint(5, 11)) for _ in range(6)]
        for x in range(-half, half + 1):
            top = max(max(0, math.sqrt(max(0, r * r - ((x - px) / 1.7) ** 2)) - 2) for px, r in puffs)
            top = round(top * min(1, (half - abs(x)) / 14))
            for y in range(-top, 3):
                if abs(x) > half - 2 - max(0, y) * 9:
                    continue
                far = cy > 50
                shade = (STEEL[1] if far else STEEL[0]) if y <= -top + 1 and top > 1 else (STEEL[0] if far else IRON[1])
                put[(cx + x) % WIDTH, cy + y] = shade
    return image


def mountain(put, peak, base, light, dark, snow, seed, jag):
    """One peak in front of the ones drawn before it. The side toward the moon is lit."""
    px, py, left, right = peak
    edge, spine_noise = Noise(seed), Noise(seed + 50)
    for x in range(WIDTH):
        rough = (edge.get(x / 8, 1) - 0.5) * jag + (edge.get(x / 2.5, 9) - 0.5) * jag * 0.5
        top = py + abs(x - px) * (left if x < px else right) + rough * min(1, abs(x - px) / 6)
        for y in range(max(0, round(top)), base):
            depth = y - py
            spine = px - depth * 0.3 + (spine_noise.get(y / 5, 3) - 0.5) * 24 * min(1, depth / 12)
            gully = (spine_noise.get(x / 10 + depth / 13, y / 16) - 0.5) * 14
            lit = x + gully > spine
            color = light if lit else dark
            if depth < snow + (edge.get(x / 3.5, 77) - 0.5) * 16:
                color = STEEL[3] if lit else STEEL[2]
            put[x, y] = color


def pine(put, x, base, height, color, rim, rng):
    """A pine silhouette from stacked, ragged tiers. The right edge catches the moon."""
    half = 0
    for row in range(height):
        y = base - height + row
        tier = row % 6
        half = max(0, (row / height) * height * 0.24 + tier * 0.55 - 1.2)
        w = round(half + rng.random() * 0.8)
        for dx in range(-w, w + 1):
            if 0 <= x + dx < WIDTH and 0 <= y < HEIGHT:
                put[x + dx, y] = rim if rim and dx >= w - 1 and tier >= 3 and row > 2 else color


def land():
    """Mountains and two rows of forest. Transparent above the ridges."""
    image = Image.new("RGBA", (WIDTH, HORIZON + 10), CLEAR)
    put = image.load()
    for index, peak in enumerate(((120, 74, .6, .7), (292, 68, .6, .8), (425, 66, .7, .6), (600, 64, .6, .7), (30, 58, .7, .6),
                                  (205, 56, .75, .62), (505, 52, .7, .8), (352, 42, .72, .7))):
        mountain(put, peak, HORIZON + 10, STEEL[1], STEEL[0], 13, 20 + index, 6)
    for index, peak in enumerate(((165, 92, .4, .4), (330, 96, .35, .35), (560, 84, .4, .4), (70, 86, .4, .45), (262, 84, .42, .38),
                                  (455, 86, .38, .42))):
        mountain(put, peak, HORIZON + 10, IRON[1], INK, -20, 40 + index, 5)
    rng = random.Random(3)
    for x in range(-4, WIDTH + 8, 5):
        pine(put, x + rng.randint(-1, 1), HORIZON + 6, rng.randint(16, 26), IRON[0], None, rng)
    for x in range(-4, WIDTH + 8, 8):
        distance = abs(x - FIRE[0]) / 200
        pine(put, x + rng.randint(-2, 2), HORIZON + 10, rng.randint(20, 27) + round(16 * min(1, distance) ** 1.5), LEAF[0], MOSS[1], rng)
    return image


def ground():
    """The game's own grass and path tiles laid as an isometric field, with a worn round camp site."""
    tiles = Image.open(ROOT / "scenes/combat/art/terrain/floor_tiles.png").convert("RGBA")
    height = HEIGHT - HORIZON
    fields = []
    for kind in ("grass", "path"):
        field = Image.new("RGBA", (WIDTH, height + 40), CLEAR)
        rng = random.Random(2)
        for row in range(-1, (height + 40) // 16 + 1):
            for column in range(-1, WIDTH // 64 + 1):
                # Row and column on screen to the map cell, so that neighbouring grass tiles share their edges.
                across = 2 * column + row % 2
                cell = (row + across) // 2, (row - across) // 2
                source = (draw_terrain.grass_edges(*cell) if kind == "grass"
                          else draw_terrain.PATH_COLUMN + rng.randrange(draw_terrain.PATH_COUNT))
                tile = tiles.crop((source * 64, 0, source * 64 + 64, 32))
                field.paste(tile, (column * 64 + (32 if row % 2 else 0), row * 16), tile)
        fields.append(field.load())
    image = Image.new("RGBA", (WIDTH, height), CLEAR)
    put = image.load()
    edge = Noise(11)
    rng = random.Random(9)
    for y in range(height):
        for x in range(WIDTH):
            dx, dy = (x - FIRE[0]) / 92, (y + HORIZON - FIRE[1]) / 33
            worn = math.hypot(dx, dy) + (edge.get(x / 13, y / 7) - 0.5) * 0.40 + (edge.get(x / 4, y / 3 + 50) - 0.5) * 0.10
            color = fields[1 if worn < 0.86 else 0][x, y + 20]
            if 0.86 <= worn < 0.93:
                color = GRASS[0]
            put[x, y] = color if color[3] else GRASS[1]
    # Grass tufts and pebbles, thinner on the worn ground.
    near = NEAR - HORIZON
    for index in range(980):
        low, high = (3, near - 2) if index < 420 else (near, height - 2)
        x, y = rng.randrange(3, WIDTH - 3), rng.randrange(low, high)
        worn = math.hypot((x - FIRE[0]) / 92, (y + HORIZON - FIRE[1]) / 33)
        if worn < 0.95:
            if rng.random() < 0.35:
                put[x, y], put[x + 1, y], put[x, y + 1], put[x + 1, y + 1] = STONE[3], STONE[2], STONE[1], STONE[0]
        else:
            tall = rng.randint(2, 4)
            for step in range(tall):
                put[x, y - step] = MOSS[3] if step < tall - 1 else GRASS[3]
            put[x - 1, y - 1] = put[x + 2, y - 1] = GRASS[3]
            put[x + 1, y] = MOSS[2]
    # Ragged back edge so the field does not end in a straight line.
    for x in range(WIDTH):
        for y in range(round(edge.get(x / 4, 40) * 5)):
            put[x, y] = CLEAR
    return image


def polygon_rows(points):
    low, high = min(p[1] for p in points), max(p[1] for p in points)
    for y in range(math.floor(low), math.ceil(high) + 1):
        crossings = []
        for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
            if (y0 <= y < y1) or (y1 <= y < y0):
                crossings.append(x0 + (y - y0) * (x1 - x0) / (y1 - y0))
        crossings.sort()
        for a, b in zip(crossings[::2], crossings[1::2]):
            yield y, round(a), round(b)


def tent():
    """A canvas tent that opens to the lower left, toward the fire."""
    image = Image.new("RGBA", (100, 72), CLEAR)
    put = image.load()
    apex, left, right = (30, 8), (4, 58), (46, 66)
    back, far = (76, 4), (95, 50)
    for y, a, b in polygon_rows([apex, back, far, right]):
        for x in range(a, b + 1):
            fold = (x * 1.0 - (y - 6) * 0.42 - 30) % 15
            put[x, y] = CLOTH[1] if fold < 2 else CLOTH[2]
            if y < 10 + (x - 30) * -0.08:
                put[x, y] = CLOTH[3]
    for y, a, b in polygon_rows([apex, right, left]):
        for x in range(a, b + 1):
            put[x, y] = CLOTH[3] if x < a + 7 or (x > b - 5) else CLOTH[2]
    # Opening with one flap folded back.
    for y, a, b in polygon_rows([(30, 18), (39, 64), (13, 60)]):
        for x in range(a, b + 1):
            put[x, y] = CLOTH[0] if x < b - 8 else INK
    for y, a, b in polygon_rows([(30, 18), (41, 65), (34, 63)]):
        for x in range(a, b + 1):
            put[x, y] = CLOTH[3]
    for y, a, b in polygon_rows([(30, 18), (13, 60), (19, 61)]):
        for x in range(a, b + 1):
            put[x, y] = CLOTH[1]
    # Seams and poles.
    for step in range(47):
        put[30 + step, 8 - round(step * 4 / 46)] = IVORY
    for y in range(2, 9):
        put[30 + (8 - y) // 3, y] = put[29 - (8 - y) // 3, y] = BARK[1]
    return outlined(image)


def log():
    """A fallen log to sit on, cut end to the left."""
    image = Image.new("RGBA", (52, 22), CLEAR)
    put = image.load()
    for x in range(7, 48):
        top = 4 + round((x - 7) * 0.12)
        end = max(0, x - 45)
        for y in range(top + end, top + 12 - end):
            part = (y - top) / 12
            put[x, y] = BARK[2] if part < 0.2 else BARK[1] if part < 0.6 else BARK[0] if part < 0.85 else WOOD[0]
            if part > 0.2 and (x * 7 + y * 13) % 17 == 0:
                put[x, y] = BARK[0]
                if x + 1 < 48:
                    put[x + 1, y] = BARK[0]
    for y in range(-6, 7):
        for x in range(-4, 5):
            d = (x / 4.4) ** 2 + (y / 6.4) ** 2
            if d <= 1:
                put[7 + x, 10 + y] = BARK[1] if d > 0.72 else BONE if d > 0.4 else FLAME[2] if d > 0.12 else BARK[2]
    return outlined(image)


def fire_pit(front):
    """Ring of stones and crossed logs, split so the flame stands between the two halves."""
    image = Image.new("RGBA", (48, 30), CLEAR)
    put = image.load()
    cx, cy = 24, 15
    if not front:
        for y in range(30):
            for x in range(48):
                d = ((x - cx) / 17) ** 2 + ((y - cy) / 8) ** 2
                if d < 1:
                    put[x, y] = WOOD[0] if d > 0.4 else BARK[0]
    ring = [(cx + round(19 * math.cos(a)), cy + round(9 * math.sin(a))) for a in [math.tau * i / 11 + 0.2 for i in range(11)]]
    logs = ((13, 21, 31, 12), (35, 21, 17, 12)) if front else ()
    for x0, y0, x1, y1 in logs:
        steps = abs(x1 - x0) * 2
        for s in range(steps + 1):
            x, y = round(x0 + (x1 - x0) * s / steps), round(y0 + (y1 - y0) * s / steps)
            for w, color in ((-3, OUTLINE), (-2, BARK[2]), (-1, BARK[1]), (0, BARK[1]), (1, BARK[0]), (2, OUTLINE)):
                put[x, y + w] = color
        for w in (-1, 0):
            put[x1, y1 + w] = FLAME[2]
            put[x1 + (1 if x1 < x0 else -1), y1 + w] = FLAME[1]
    for i, (sx, sy) in sorted(enumerate(ring), key=lambda item: item[1][1]):
        if (sy > cy) != front:
            continue
        w, h = 4 + i % 2, 3
        for y in range(-h, h + 1):
            for x in range(-w, w + 1):
                d = (x / (w + .4)) ** 2 + (y / (h + .4)) ** 2
                if d <= 1 and 0 <= sx + x < 48:
                    toward = (cx - sx) * x + (cy - sy) * y * 2
                    put[sx + x, sy + y] = OUTLINE if d > 0.62 and y > 0 else CLOTH[2] if toward > 0 else CLOTH[1]
    return outlined(image)


FLAME_SIZE = (40, 56)
FLAME_FRAMES = 12


def flame():
    """12 looping frames. Tongues rise through scrolling noise; colors step from the core outward."""
    width, height = FLAME_SIZE
    strip = Image.new("RGBA", (width * FLAME_FRAMES, height), CLEAR)
    noise = Noise(31)
    for frame in range(FLAME_FRAMES):
        put = strip.load()
        t = frame / FLAME_FRAMES
        for y in range(height):
            k = min(1, (height - 4 - y) / (height - 8))  # 0 at the base, 1 at the tip
            if k < 0:
                continue
            for x in range(width):
                heat, tip = -1.0, 0.0
                # A tall middle tongue and two shorter ones that take turns.
                for center, tall, wide, phase in ((0, 1.0, 11.0, 0.0), (-8.5, 0.62, 7.5, 0.37), (8.5, 0.70, 7.5, 0.71)):
                    reach = tall * (0.90 + 0.10 * math.sin(math.tau * (t * 2 + phase)))
                    up = k / reach
                    if up >= 1:
                        continue
                    sway = (math.sin(math.tau * (t + phase) + up * 4) * 3.0 + math.sin(math.tau * (2 * t + phase) + up * 7)) * up
                    half = wide * (1 - up) ** 0.75 * (0.70 + 0.55 * math.sin(math.pi * min(1, up + 0.25)))
                    inside = 1 - abs(x - (width - 1) / 2 - center * (1 - 0.35 * up) - sway) / max(half, 0.1)
                    if half > 0.8 and inside > heat:
                        heat, tip = inside, up
                heat += (noise.get(x / 7, y / 11 + t * 8, 8) - 0.5) * (0.26 + 0.45 * k)
                heat -= max(0, 0.09 - k) * abs(x - (width - 1) / 2) * 0.55
                if heat > 0.02:
                    level = heat * (1.12 - max(k, tip * 0.8) * 0.85)
                    index = 4 if level > 0.88 else 3 if level > 0.62 else 2 if level > 0.36 else 1 if level > 0.12 else 0
                    put[frame * width + x, y] = FLAME[index]
    return strip


def main(argv):
    if len(argv) != 2:
        print("usage: draw_title_scene.py <output-directory>", file=sys.stderr)
        return 2
    target = Path(argv[1])
    target.mkdir(parents=True, exist_ok=True)
    for name, draw in (("sky", sky), ("moon", moon), ("clouds", clouds), ("land", land), ("ground", ground), ("tent", tent), ("log", log),
                       ("pit_back", lambda: fire_pit(False)), ("pit_front", lambda: fire_pit(True)), ("flame", flame)):
        draw().save(target / f"{name}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
