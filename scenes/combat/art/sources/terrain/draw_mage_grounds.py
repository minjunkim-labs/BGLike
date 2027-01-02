#!/usr/bin/env python3
"""Draw the mage's ground art: the antlion pit and the sandstorm (docs/design/pixel-art.md, 마법사 바닥).

Usage: python3 scenes/combat/art/sources/terrain/draw_mage_grounds.py <terrain-directory>
Writes into <terrain-directory>:
- antlion_pit.png (576x32): one 3x3 sand funnel with mandibles, cut into nine 64x32 cell diamonds.
  Column = (row of the cell in the 3x3) * 3 + (column of the cell in the 3x3).
- sandstorm.png (576x256): sand streaks blowing round the same 3x3. Same columns; four rows are the frames of one loop.
  Rows 0-3 also cover the ground with loose sand. Rows 4-7 are only the streaks and the rim, for cells that already hold a pit.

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
GUSTS = ("533D29", "B07848", "C88E6A", "EDC39C", "F2E9D8")  # 그림자, 꼬리에서 머리까지
DUST = ("6E5638", "8A5C38", "C88E6A")
GUST_FRAMES = 4
GUST_RINGS = 9
RIM = 1.42  # 깔때기의 반지름. 단 네 개가 이 안에서 구멍까지 내려간다.
STEPS = 4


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


def gust_place(x, y):
    """(ring, place inside the ring 0..1, turn 0..1, margin to the 3x3 edge) of one pixel. The rings are rounded squares on the ground."""
    sx, sy = x + 0.5 - PIT_WIDTH / 2, y + 0.5 - PIT_HEIGHT / 2
    u, v = sx / 64 + sy / 32, sy / 32 - sx / 64
    reach = max(abs(u), abs(v))
    radius = (0.62 * reach + 0.38 * math.hypot(u, v) / 1.15) / 1.5 * GUST_RINGS
    return int(radius), radius % 1, math.atan2(v, u) / math.tau % 1, 1.5 - reach


def loose_sand(x, y):
    """Colour of the sand lying on the ground, or None where the ground shows through. The edge of the 3x3 is a denser rim."""
    margin = gust_place(x, y)[3]
    if margin < 0.04:
        return None
    drift = smooth_noise(x / 9, y / 5, 14)
    if margin < 0.12:
        return DUST[2] if noise(x // 2, y, 15) < 0.8 else DUST[1]
    if (x // 2 + y) % 2 and drift < 0.62:
        return None
    return DUST[0] if drift < 0.36 else DUST[1]


def sandstorm(frame, over_pit):
    """One frame: every ring carries a few arcs, brighter toward the head, and they move on by a quarter of their spacing."""
    storm = {}
    for y in range(PIT_HEIGHT):
        for x in range(PIT_WIDTH):
            ring, inside, turn, margin = gust_place(x, y)
            if margin < 0.04 or ring == 0 or inside > 0.42:
                continue
            arcs = 2 + ring // 3
            place = (turn * arcs + noise(ring, 5, 11) - frame / GUST_FRAMES) % 1
            long = 0.40 + 0.22 * noise(ring, 8, 12)
            if place < long:
                along = place / long
                if along < 0.25 and noise(x // 2, y, 21) < 0.45:
                    continue
                storm[x, y] = GUSTS[1 + min(3, int(along * 4))]
            elif noise(x, y, 31 + frame) > 0.985:
                storm[x, y] = GUSTS[2]
    for x, y in list(storm):
        below = (x, y + 1)
        if below not in storm and y + 1 < PIT_HEIGHT and gust_place(*below)[3] >= 0.04:
            storm[below] = GUSTS[0]
    ground = {(x, y): loose_sand(x, y) for y in range(PIT_HEIGHT) for x in range(PIT_WIDTH)
              if not over_pit or gust_place(x, y)[3] < 0.12}
    return {**{at: colour for at, colour in ground.items() if colour}, **storm}


def antlion_pit():
    pit = {(x, y): sand_colour(x, y) for y in range(PIT_HEIGHT) for x in range(PIT_WIDTH)}
    draw_jaws(pit)
    return cut_cells(pit)


def cut_cells(picture):
    """The 3x3 picture cut into nine cell diamonds side by side."""
    rows = [[(0, 0, 0, 0)] * (CELL_WIDTH * 9) for _ in range(CELL_HEIGHT)]
    for cell_y in range(3):
        for cell_x in range(3):
            left = PIT_WIDTH // 2 + (cell_x - cell_y) * 32 - 32
            top = (cell_x + cell_y) * 16
            for y in range(CELL_HEIGHT):
                for x in range(CELL_WIDTH):
                    inside = abs(x + 0.5 - 32) / 32 + abs(y + 0.5 - 16) / 16 <= 1
                    colour = picture.get((left + x, top + y))
                    if inside and colour:
                        rows[y][(cell_y * 3 + cell_x) * CELL_WIDTH + x] = rgb(colour) + (255,)
    return rows


def write(path, rows):
    write_png(path, len(rows[0]), len(rows), bytes(value for row in rows for pixel in row for value in pixel))


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    output = Path(sys.argv[1])
    write(output / "antlion_pit.png", antlion_pit())
    write(output / "sandstorm.png", [row for over_pit in (False, True) for frame in range(GUST_FRAMES)
                                       for row in cut_cells(sandstorm(frame, over_pit))])


if __name__ == "__main__":
    main()
