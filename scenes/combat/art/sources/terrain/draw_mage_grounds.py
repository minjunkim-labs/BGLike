#!/usr/bin/env python3
"""Draw the mage's ground art: the antlion pit and the fissure's soil and rock wall (docs/design/pixel-art.md, 마법사 바닥).

Usage: python3 scenes/combat/art/sources/terrain/draw_mage_grounds.py <terrain-directory>
Writes into <terrain-directory>:
- antlion_pit.png (576x32): one 3x3 sand funnel with mandibles, cut into nine 64x32 cell diamonds.
  Column = (row of the cell in the 3x3) * 3 + (column of the cell in the 3x3).
- fissure_wall.png and act3/fissure_wall.png (128x48): the inside of the hole by depth. Rows 0-23 are the
  lit right wall, rows 24-47 the shaded left wall. It repeats every 128 pixels.

Standard library only (reuses write_png from make_act_terrain.py), so the same command writes the same bytes.
Every colour is a master palette colour (palettes/master_palette.hex) and every pixel is fully opaque or transparent.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from make_act_terrain import write_png  # noqa: E402

ABYSS = "0D0F14"
OUTLINE = "090B0E"
SAND = (ABYSS, "21150F", "37281D", "533D29", "6E5638", "8A5C38", "A06A30", "B07848")
JAW_ROOT, JAW_DARK, JAW_MID, JAW_LIGHT = "4A2E26", "8C5A48", "C88E6A", "EDC39C"
# 오른쪽 큰턱의 곡선(구멍 가운데에서 잰 3차 베지에 점). 구멍 속에서 나와 바깥으로 휘고 끝이 안으로 모인다.
# 가운데 칸에 유닛이 서도 양옆으로 보일 만큼 크다. 왼쪽은 좌우 반전이다.
JAW_CURVE = ((10, 7), (47, 17), (55, -10), (15, -21))
JAW_TEETH = ((0.40, 11), (0.58, 11), (0.74, 8))  # 안쪽 이빨 (곡선 위의 자리, 길이)
JAW_ORIGIN = (96, 52)
PIT_WIDTH, PIT_HEIGHT = 192, 96
CELL_WIDTH, CELL_HEIGHT = 64, 32
RIM = 1.42  # 깔때기의 반지름. 단 네 개가 이 안에서 구멍까지 내려간다.
STEPS = 4

WALL_WIDTH, WALL_DEPTH = 128, 24
# 막별 (흙, 바위) 경사. 바위 끝은 낭떠러지 바닥색으로 이어진다.
WALLS = {
    "": (("5B4E37", "51422F", "473727", "3B2D22"), ("615E50", "4F4A3E", "3C372E", "2B251F", "21150F", ABYSS)),
    "act3": (("533D29", "533D29", "37281D", "21150F"), ("525F6C", "414B57", "323842", "23262E", "23262E", ABYSS)),
}


def rgb(colour):
    return tuple(int(colour[i:i + 2], 16) for i in (0, 2, 4))


def noise(a, b, salt=0):
    """0..1 value that is the same for the same input."""
    n = (a * 73856093) ^ (b * 19349663) ^ (salt * 83492791)
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 1023) / 1023


def smooth_noise(x, y, salt):
    x0, y0 = math.floor(x), math.floor(y)
    fx, fy = x - x0, y - y0

    def mix(a, b, t):
        return a + (b - a) * (t * t * (3 - 2 * t))

    return mix(mix(noise(x0, y0, salt), noise(x0 + 1, y0, salt), fx),
               mix(noise(x0, y0 + 1, salt), noise(x0 + 1, y0 + 1, salt), fx), fy)


def sand_colour(x, y):
    """Colour of one pit pixel, or None outside the ragged 3x3 diamond."""
    sx, sy = x + 0.5 - PIT_WIDTH / 2, y + 0.5 - PIT_HEIGHT / 2
    u, v = sx / 64 + sy / 32, sy / 32 - sx / 64
    margin = 1.5 - max(abs(u), abs(v))
    if margin < 0.05 + 0.09 * smooth_noise(x / 5, y / 3, 9):
        return None
    # 깔때기는 가운데로 갈수록 내려간다. 내려간 만큼 화면에서 아래로 밀린 점을 되짚어 찾는다.
    radius = 0.0
    for _ in range(6):
        lifted = sy - 13 * max(0, 1 - radius / 1.4)
        radius = math.hypot(sx / 46, lifted / 23)
    angle = math.atan2(lifted * 2, sx)
    radius += (smooth_noise(math.cos(angle) * 3 + 9, math.sin(angle) * 3 + 9, 4) - 0.5) * 0.10
    grain = noise(x // 2, y, 3)
    if radius > RIM:
        if margin < 0.17 and noise(x // 2, y, 6) > 0.35:
            return SAND[2]
        return SAND[3] if grain < 0.72 else SAND[4]
    if radius < 0.46:
        return SAND[0] if radius < 0.40 else SAND[1]
    # 빛은 왼쪽 위에서 온다. 그래서 구멍의 오른쪽 아래 안벽이 밝다.
    lit = -math.cos(angle - math.radians(230))
    step = radius / RIM * STEPS
    tone = 1.5 + int(step) + lit * 1.15
    if step % 1 > 0.78:
        tone += 1.6 if lit > -0.2 else 0.8
    elif step % 1 < 0.24:
        tone -= 1.3
    return SAND[max(1, min(7, round(tone + (grain > 0.95))))]


def curve_point(curve, t):
    a, b, c, d = curve
    return tuple((1 - t) ** 3 * a[i] + 3 * (1 - t) ** 2 * t * b[i] + 3 * (1 - t) * t * t * c[i] + t ** 3 * d[i] for i in (0, 1))


def stroke(pixels, curve, width, count):
    """Paint a curve whose thickness changes along it. A pixel keeps (distance / width, outer side, place on the curve)."""
    points = [curve_point(curve, index / count) for index in range(count + 1)]
    for y in range(-40, 40):
        for x in range(-4, 70):
            distance, index = min((math.hypot(x + 0.5 - px, (y + 0.5 - py) * 1.15), i) for i, (px, py) in enumerate(points))
            if distance > width(index / count):
                continue
            ahead = min(index + 2, count)
            behind = max(ahead - 4, 0)
            tx, ty = points[ahead][0] - points[behind][0], points[ahead][1] - points[behind][1]
            side = (x + 0.5 - points[index][0]) * ty - (y + 0.5 - points[index][1]) * tx
            pixels[x, y] = (distance / width(index / count), side, index / count)


def jaw():
    """The right mandible and its teeth, relative to the middle of the hole."""
    pixels = {}
    for place, length in JAW_TEETH:
        (bx, by), (ex, ey) = curve_point(JAW_CURVE, place), curve_point(JAW_CURVE, place + 0.02)
        long = math.hypot(ex - bx, ey - by)
        nx, ny = (ey - by) / long, (bx - ex) / long
        if nx > 0:
            nx, ny = -nx, -ny
        tip = (bx + nx * length, by + ny * length * 0.7 - 1)
        stroke(pixels, ((bx, by), (bx + nx * length * 0.4, by + ny * length * 0.3), tip, tip), lambda t: 2.6 * (1 - t) + 0.45, 30)
    stroke(pixels, JAW_CURVE, lambda t: 5.2 * (1 - t) ** 0.75 * (0.55 + 0.45 * min(1, t * 3)) + 0.7, 100)
    return pixels


def draw_jaws(pit):
    colours = {}
    left, top = JAW_ORIGIN
    for (x, y), (distance, side, place) in jaw().items():
        colour = JAW_MID
        if distance > 0.35 and side:
            colour = JAW_LIGHT if side < 0 else JAW_DARK
        if place < 0.2:
            colour = JAW_ROOT if place < 0.10 else JAW_DARK
        colours[left + x, top + y] = colours[left - 1 - x, top + y] = colour
    for x, y in list(colours):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            colours.setdefault((x + dx, y + dy), OUTLINE)
    pit.update({at: colour for at, colour in colours.items() if pit.get(at)})


def antlion_pit():
    pit = {(x, y): sand_colour(x, y) for y in range(PIT_HEIGHT) for x in range(PIT_WIDTH)}
    draw_jaws(pit)
    rows = [[(0, 0, 0, 0)] * (CELL_WIDTH * 9) for _ in range(CELL_HEIGHT)]
    for cell_y in range(3):
        for cell_x in range(3):
            left = PIT_WIDTH // 2 + (cell_x - cell_y) * 32 - 32
            top = (cell_x + cell_y) * 16
            for y in range(CELL_HEIGHT):
                for x in range(CELL_WIDTH):
                    inside = abs(x + 0.5 - 32) / 32 + abs(y + 0.5 - 16) / 16 <= 1
                    colour = pit.get((left + x, top + y))
                    if inside and colour:
                        rows[y][(cell_y * 3 + cell_x) * CELL_WIDTH + x] = rgb(colour) + (255,)
    return rows


def wall_colour(x, depth, shade, soil, rock):
    """Soil on top, then uneven rocks with dark gaps, five steps darker towards the bottom."""
    if depth < 4 + int(noise(x // 4, 7, 3) * 2.99):
        return soil[min(3, (0 if depth < 2 else 1) + shade)]
    columns = 14
    wide, tall = WALL_WIDTH / columns, 7.0
    px, py = x + 0.5, depth * 1.35
    best = []
    for gy in range(math.floor(py / tall) - 1, math.floor(py / tall) + 2):
        for gx in range(math.floor(px / wide) - 1, math.floor(px / wide) + 2):
            # 가로로 되풀이되게 칸 번호를 감는다.
            key = gx % columns
            cx = (gx + noise(key, gy, 31 + shade)) * wide
            cy = (gy + noise(key, gy, 41 + shade)) * tall
            best.append((math.hypot(px - cx, py - cy), int(noise(key, gy, 33) * 1.99)))
    best.sort()
    tone = 3 if best[1][0] - best[0][0] < 1.1 else best[0][1] + shade
    fade = max(0.0, (depth - 6) / (WALL_DEPTH - 6))
    return rock[min(5, tone + int(fade * 5))] if depth < WALL_DEPTH - 2 else rock[5]


def fissure_wall(soil, rock):
    return [[rgb(wall_colour(x, depth, shade, soil, rock)) + (255,) for x in range(WALL_WIDTH)]
            for shade in (0, 1) for depth in range(WALL_DEPTH)]


def write(path, rows):
    write_png(path, len(rows[0]), len(rows), bytes(value for row in rows for pixel in row for value in pixel))


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    output = Path(sys.argv[1])
    write(output / "antlion_pit.png", antlion_pit())
    for folder, (soil, rock) in WALLS.items():
        write(output / folder / "fissure_wall.png", fissure_wall(soil, rock))


if __name__ == "__main__":
    main()
