#!/usr/bin/env python3
"""Draw the mage's ground art: the antlion pit (docs/design/pixel-art.md, 마법사 바닥).

Usage: python3 scenes/combat/art/sources/terrain/draw_mage_grounds.py <terrain-directory>
Writes into <terrain-directory>:
- antlion_pit.png (576x32): one 3x3 sand funnel with mandibles, cut into nine 64x32 cell diamonds.
  Column = (row of the cell in the 3x3) * 3 + (column of the cell in the 3x3).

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
SAND = (ABYSS, "21150F", "2B251F", "3B2D22", "473727", "51422F", "5B4E37", "6E5638")
SAND_GRAIN = "968C79"
JAW = {"K": OUTLINE, "T": "8A5C38", "U": "B07848"}
JAWS = (
    "    KKKK          KKKK    ",
    "   KUUTKK        KKTUUK   ",
    "  KUTTKK          KKTTUK  ",
    " KUTTK              KTTUK ",
    " KUTK                KTUK ",
    " KUTK KK          KK KTUK ",
    " KUTTKTUK        KUTKTTUK ",
    "  KUTTTKK        KKTTTUK  ",
    "   KUTTTTK      KTTTTUK   ",
    "    KKUTTTKK  KKTTTUKK    ",
    "      KKKTTTK KTTTKKK     ",
    "         KKK   KKK        ",
)
PIT_WIDTH, PIT_HEIGHT = 192, 96
CELL_WIDTH, CELL_HEIGHT = 64, 32
EDGE = 0.10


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
    if margin < EDGE * (0.25 + 0.75 * smooth_noise(x / 5, y / 3, 9)):
        return None
    # 깔때기는 가운데로 갈수록 내려간다. 내려간 만큼 화면에서 아래로 밀린 점을 되짚어 찾는다.
    radius = 0.0
    for _ in range(4):
        lifted = sy - 9 * max(0, 1 - radius / 1.35)
        cell_u, cell_v = sx / 64 + lifted / 32, lifted / 32 - sx / 64
        radius = math.hypot(cell_u, cell_v)
    # 빛은 왼쪽 위에서 온다. 그래서 구멍의 오른쪽 아래 안벽이 밝다.
    lit = math.cos(math.atan2(lifted * 2, sx) - math.radians(50))
    ripple = smooth_noise(x / 7, y / 4, 1) - 0.5
    wave = math.sin((radius * 6.6 - math.atan2(cell_v, cell_u) / math.pi + ripple * 0.9) * math.pi)
    slope = max(0, min(1, (1.42 - radius) / 0.35))
    tone = 5.35 + slope * (lit * 1.7 - 0.75) + wave * (0.85 if radius < 1.42 else 0.3)
    if radius < 0.6:
        tone -= (0.6 - radius) * 7.5
    if radius > 1.42:
        tone += 0.25
    grain = noise(x // 2, y, 3)
    tone += 1 if grain > 0.93 else -1 if grain < 0.06 else 0
    index = max(1, min(7, round(tone)))
    if margin < EDGE + 0.03 and noise(x // 2, y, 6) > 0.45:
        return SAND[3]
    if index == 7 and noise(x // 2, y, 4) > 0.86 and radius > 0.5:
        return SAND_GRAIN
    if radius < 0.17:
        return SAND[0]
    return SAND[1] if radius < 0.25 else SAND[index]


def antlion_pit():
    pit = {(x, y): sand_colour(x, y) for y in range(PIT_HEIGHT) for x in range(PIT_WIDTH)}
    for row, line in enumerate(JAWS):
        for column, letter in enumerate(line):
            if letter != " ":
                pit[(83 + column, 49 + row)] = JAW[letter]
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


def write(path, rows):
    write_png(path, len(rows[0]), len(rows), bytes(value for row in rows for pixel in row for value in pixel))


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    output = Path(sys.argv[1])
    write(output / "antlion_pit.png", antlion_pit())


if __name__ == "__main__":
    main()
