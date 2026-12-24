#!/usr/bin/env python3
"""Draw the burning, poison fog and oil grounds (docs/design/pixel-art.md, 장판 바닥).

Usage: python3 scenes/combat/art/sources/terrain/draw_hazard_grounds.py <terrain-directory>
Writes <terrain-directory>/hazard_grounds.png (192x96): three looks of a 64x32 cell diamond in a row.
Rows from the top: burn, fog, oil.

Standard library only (reuses write_png and the noise of draw_mage_grounds.py), so the same command writes the
same bytes. Every colour is a master palette colour and every pixel is fully opaque or transparent.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_mage_grounds import noise, rgb, smooth_noise, write  # noqa: E402

WIDTH, HEIGHT, LOOKS = 64, 32, 3
CLEAR = (0, 0, 0, 0)

CHAR = ("0D0F14", "21150F", "2B251F", "3B2D22")
EMBER, GLOW = "7A3040", "A06A30"
FLAME = {"r": "7A3040", "o": "BE5A64", "y": "E5A952", "w": "FFE59A"}
FLAMES = (
    ("...r....", "...rr...", "..ror...", "..royr..", ".rooyr..", ".royyor.", "royywyor", "roywwyor", ".royyor.", "..rrrr.."),
    ("..r...", "..rr..", ".roor.", ".royr.", "royyor", "roywyr", ".ryyr.", "..rr.."),
    (".r..", ".rr.", "royr", "ryyr", ".rr."),
)
# 모습마다 (불꽃 번호, 가운데 x, 밑 y). 뒤에서 앞 순서로 겹친다.
FIRES = (
    ((1, 32, 10), (2, 43, 12), (0, 22, 17), (1, 40, 19), (2, 12, 18), (0, 51, 20), (1, 30, 25), (2, 40, 27)),
    ((2, 27, 9), (1, 38, 12), (1, 17, 16), (0, 30, 19), (2, 47, 17), (1, 44, 23), (2, 22, 23), (0, 34, 29)),
    ((1, 27, 11), (0, 37, 15), (2, 20, 14), (1, 13, 19), (2, 50, 17), (0, 25, 24), (1, 45, 22), (2, 35, 28)),
)
FOG = ("205053", "488084", "6FB0A8", "9EF0E6")
OIL = ("0D0F14", "21150F", "2B251F", "3B2D22")
SHEEN, GLINT = ("51422F", "6E5638"), "968C79"


def depth(x, y):
    """1 in the middle of the diamond, 0 on its edge, negative outside."""
    return 1 - abs(x + 0.5 - WIDTH / 2) / (WIDTH / 2) - abs(y + 0.5 - HEIGHT / 2) / (HEIGHT / 2)


def burn(look):
    """Charred soil with embers, and separate flames standing on it."""
    cell = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            inside = depth(x, y)
            if inside < 0.03 + 0.16 * smooth_noise(x / 4, y / 2, 50 + look):
                continue
            heat = smooth_noise(x / 5, y / 3, 60 + look)
            cell[x, y] = CHAR[min(3, int(heat * 2.6) + (noise(x // 2, y, 61 + look) > 0.86))]
            if abs(heat - 0.52) < 0.025 and noise(x // 3, y // 2, 62) > 0.25:
                cell[x, y] = GLOW if noise(x // 2, y, 63) > 0.7 else EMBER
    for kind, middle, bottom in FIRES[look]:
        shape = FLAMES[kind]
        flip = (middle + look) % 2
        for row, line in enumerate(shape):
            for column, letter in enumerate(line[::-1] if flip else line):
                at = (middle - len(line) // 2 + column, bottom - len(shape) + 1 + row)
                if letter != "." and depth(*at) >= 0:
                    cell[at] = FLAME[letter]
    return cell


def fog(look):
    """Rolling banks of fog. The thin parts are a checkerboard, so the ground and other grounds show through."""
    cell = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            inside = depth(x, y)
            if inside < 0:
                continue
            roll = smooth_noise(x / 11, y / 4, 70 + look) * 0.7 + smooth_noise(x / 5, y / 2, 80 + look) * 0.3
            thick = roll + min(0.0, (inside - 0.22) * 0.9)
            lower = smooth_noise(x / 11, (y + 2) / 4, 70 + look) * 0.7 + smooth_noise(x / 5, (y + 2) / 2, 80 + look) * 0.3
            if thick < 0.30 or (thick < 0.46 and (x // 2 + y) % 2):
                continue
            # 뭉치마다 위쪽 가장자리가 밝다. 빛은 위에서 온다.
            lit = roll - lower
            tone = 0 if thick < 0.42 else 1 if thick < 0.58 else 2
            if thick > 0.5 and lit < -0.045:
                tone += 1
            cell[x, y] = FOG[min(3, tone)]
    return cell


def oil(look):
    """One dark, wet puddle with brown sheen bands and a few glints."""
    cell = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            inside = depth(x, y) - 0.03 - 0.14 * smooth_noise(x / 7, y / 3, 90 + look)
            if inside < 0:
                continue
            if inside < 0.035:
                cell[x, y] = OIL[3] if y > HEIGHT / 2 else OIL[0]
                continue
            wave = math.sin((x / 9 + y / 2.2 + smooth_noise(x / 9, y / 4, 91 + look) * 7))
            tone = OIL[1] if wave < 0.1 else OIL[2]
            if inside > 0.12 and wave > 0.86:
                tone = SHEEN[1] if wave > 0.965 else SHEEN[0]
                if wave > 0.99 and noise(x // 5, y, 92 + look) > 0.45:
                    tone = GLINT
            cell[x, y] = tone
    return cell


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    rows = [[CLEAR] * (WIDTH * LOOKS) for _ in range(HEIGHT * 3)]
    for row, draw in enumerate((burn, fog, oil)):
        for look in range(LOOKS):
            for (x, y), colour in draw(look).items():
                rows[row * HEIGHT + y][look * WIDTH + x] = rgb(colour) + (255,)
    write(Path(sys.argv[1]) / "hazard_grounds.png", rows)


if __name__ == "__main__":
    main()
