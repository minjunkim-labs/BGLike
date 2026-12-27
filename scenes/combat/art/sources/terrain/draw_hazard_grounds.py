#!/usr/bin/env python3
"""Draw the burning, poison fog and oil grounds (docs/design/pixel-art.md, 장판 바닥).

Usage: python3 scenes/combat/art/sources/terrain/draw_hazard_grounds.py <terrain-directory>
Writes <terrain-directory>/hazard_grounds.png (3008x128), a grid of 64x32 cell diamonds.
Row 0 is burn: three looks, then empty. Rows 1 and 2 are fog and oil: one shape for each way a cell can join its
neighbours (LINKED), so touching cells read as one cloud or one puddle. CombatGroundArt.ground_links builds the same list.
Row 3 is the same fog with holes, for a cell that also holds fire, oil or the antlion pit.

Standard library only (reuses write_png and the noise of draw_mage_grounds.py), so the same command writes the
same bytes. Every colour is a master palette colour and every pixel is fully opaque or transparent.
"""

from pathlib import Path
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_mage_grounds import noise, rgb, smooth_noise, write  # noqa: E402

WIDTH, HEIGHT, LOOKS = 64, 32, 3
# 이웃 여덟 칸의 비트. 0~3은 변을 맞댄 위, 오른쪽, 아래, 왼쪽 칸(맵 좌표), 4~7은 그 사이의 모서리 칸이다.
# 모서리 칸은 양옆 두 변이 모두 이어질 때만 모양을 바꾼다. 그래서 모양은 47개다. 독안개는 변만 본다.
CORNERS = ((4, 0, 1), (5, 1, 2), (6, 2, 3), (7, 3, 0))
LINKED = [links for links in range(256)
          if all(not links >> corner & 1 or (links >> a & 1 and links >> b & 1) for corner, a, b in CORNERS)]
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
# 독 효과와 독안개 거미의 보라와 올리브다. 물의 청록과 겹치지 않는다.
FOG_THIN, FOG_SHADE, FOG_BODY, FOG_LIGHT = "20222E", "44478E", "5E4068", "9A72AA"
BUBBLE = ("5E7231", "8F8D42", "E2D0A0")
# 구름 덩이 (가운데 x, y, 반지름 x, y). 이웃과 이어진 변마다 SEAMS의 덩이가 두 칸에 반씩 걸친다.
LOBES = ((32, 9, 12, 6), (18, 14, 10, 5), (47, 14, 10, 5), (32, 17, 13, 7), (21, 21, 10, 5), (43, 22, 10, 5), (32, 26, 9, 4))
SEAMS = ((48, 8, 11, 6), (48, 24, 11, 6), (16, 24, 11, 6), (16, 8, 11, 6))
BUBBLES = (((22, 18),), ((41, 14),), ((30, 9), (38, 22)))
# 기름병의 호박색이다. 어두운 몸통에 아래쪽 가장자리와 비친 빛만 밝다.
OIL_BODY, OIL_TOP, OIL_TOP_SOFT = "533D29", "21150F", "37281D"
OIL_RIM, OIL_RIM_SOFT, OIL_GLOW = "E5A952", "A06A30", "8A5C38"
OIL_SHINE = ("FFE59A", "E5A952", "A06A30")
OIL_ROUND = 0.20
# 비친 빛 (줄, 시작 x, 끝 x, OIL_SHINE 번호)
BIG = ((0, 5, 14, 1), (1, 0, 17, 0), (2, -2, 13, 0), (3, -3, 5, 1))
MIDDLE = ((0, 3, 10, 0), (1, 0, 8, 0), (2, -1, 3, 1))
SMALL = ((0, 0, 5, 0), (1, -3, 1, 1))
BAND = ((0, 6, 16, 2), (1, 0, 11, 2), (3, 14, 20, 2))
# 이어진 변(비트)마다 빛의 자리와 크기가 달라, 십자로 깔린 다섯 칸이 같은 물건 다섯 개로 보이지 않는다.
SHINES = {
    1: ((BIG, 22, 11), (SMALL, 42, 19)),
    2: ((MIDDLE, 34, 9), (SMALL, 24, 15), (BAND, 30, 20)),
    4: ((MIDDLE, 18, 12), (BAND, 32, 9), (SMALL, 40, 21)),
    8: ((BIG, 28, 14), (SMALL, 20, 9), (BAND, 26, 21)),
    15: ((BAND, 12, 14), (MIDDLE, 36, 9), (BAND, 34, 21)),
}
OTHER_SHINES = (((BIG, 24, 9), (BAND, 30, 19)), ((SMALL, 22, 12), (BAND, 26, 20)), ((BAND, 20, 10), (SMALL, 38, 17)))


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


def map_place(x, y):
    """Position inside the cell along the map axes, -0.5 to 0.5 each."""
    across, down = (x + 0.5) / WIDTH - 0.5, (y + 0.5) / HEIGHT - 0.5
    return across + down, down - across


def fog(links):
    """Billowing purple fog with olive bubbles. A lobe sits across every joined edge, so touching cells make one cloud."""
    cell = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            u, v = map_place(x, y)
            if max(abs(u), abs(v)) < 0.47 and (x // 2 + y) % 2:
                cell[x, y] = FOG_THIN
    lobes = [(lobe, True) for lobe in LOBES] + [(SEAMS[side], False) for side in range(4) if links >> side & 1]
    lobes.sort(key=lambda entry: entry[0][1] + entry[0][3])
    for (middle, level, wide, tall), own in lobes:
        for y in range(HEIGHT):
            for x in range(WIDTH):
                dx, dy = (x + 0.5 - middle) / wide, (y + 0.5 - level) / tall
                # 이음매의 덩이는 두 칸에서 같은 모양이어야 하므로 울퉁불퉁하게 하지 않는다.
                bump = 1 + (0.07 * math.sin(math.atan2(dy, dx) * 5 + middle) if own else 0)
                dx, dy = dx / bump, dy / bump
                distance, lit = math.hypot(dx, dy), -dx * 0.3 - dy
                dotted = (x + y) % 2
                if distance > 1 or (distance > (0.84 if own else 0.92) and (x // 2 + y) % 2 and lit < 0.8):
                    continue
                if (distance > 0.70 and lit > 0.55) or (distance > 0.5 and lit > 0.35 and dotted):
                    cell[x, y] = FOG_LIGHT
                elif lit > -0.05 or (lit > -0.5 and dotted):
                    cell[x, y] = FOG_BODY
                else:
                    cell[x, y] = FOG_SHADE
    dark, green, shine = BUBBLE
    for left, top in BUBBLES[(links & 15) % 3]:
        for dx, dy, colour in ((0, -1, shine), (1, -1, green), (-1, 0, shine), (0, 0, green), (1, 0, green), (2, 0, green),
                               (-1, 1, green), (0, 1, dark), (1, 1, dark), (2, 1, dark), (0, 2, dark), (1, 2, dark)):
            cell[left + dx, top + dy] = colour
    return cell


def thin_fog(links):
    """The same cloud with whole lit edges, a checkerboard body and no shade, so the ground under it shows."""
    return {(x, y): colour for (x, y), colour in fog(links).items()
            if colour in (FOG_LIGHT, *BUBBLE) or (colour == FOG_BODY and (x // 2 + y) % 2)}


def oil_depth(links, x, y):
    """How far inside the puddle a pixel is, in cells. Only edges without a neighbour draw back, with rounded corners."""
    u, v = map_place(x, y)
    along, down = math.pi * (u + 0.5), math.pi * (v + 0.5)
    # 칸의 경계에서는 0이 되는 흔들림이라 이어진 칸끼리 어긋나지 않는다.
    wave = 0.05 * (math.sin(along) * math.sin(3 * along) + math.sin(down) * math.sin(3 * down))
    wave += 0.045 * math.sin(along) * math.sin(down) * math.sin(5 * u + 4 * v + (links & 15))
    inset = 0.035 + max(-0.03, wave * 0.9 + 0.01)
    sides = (v + 0.5, 0.5 - u, 0.5 - v, u + 0.5)
    inside = min([9.0] + [sides[side] - inset for side in range(4) if not links >> side & 1])
    for corner, a, b in CORNERS:
        if links >> a & 1 and links >> b & 1:
            if not links >> corner & 1:
                inside = min(inside, math.hypot(sides[a], sides[b]) - inset)
        elif not links >> a & 1 and not links >> b & 1:
            near, far = OIL_ROUND - sides[a] + inset, OIL_ROUND - sides[b] + inset
            if near > 0 and far > 0:
                inside = min(inside, OIL_ROUND - math.hypot(near, far))
    return inside


def oil(links):
    """A dark amber puddle, the colour of the oil bottle, with a bright lower rim and glints."""
    def wet(x, y):
        return oil_depth(links, x, y) > 0

    cell = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            if not wet(x, y):
                continue
            if not wet(x, y + 1):
                cell[x, y] = OIL_RIM
            elif not wet(x, y + 3):
                cell[x, y] = OIL_RIM_SOFT
            elif not wet(x, y + 6):
                cell[x, y] = OIL_GLOW
            elif not wet(x, y - 1) or not wet(x, y - 2):
                cell[x, y] = OIL_TOP
            elif not wet(x, y - 4):
                cell[x, y] = OIL_TOP_SOFT
            else:
                cell[x, y] = OIL_GLOW if not wet(x, y + 8) and (x + y) % 2 else OIL_BODY
    for marks, left, top in SHINES.get(links & 15, OTHER_SHINES[(links & 15) % 3]):
        for row, start, end, colour in marks:
            for x in range(left + start, left + end):
                if (x, top + row) in cell and wet(x, top + row + 2) and wet(x, top + row - 2):
                    cell[x, top + row] = OIL_SHINE[colour]
    return cell


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    rows = [[CLEAR] * (WIDTH * len(LINKED)) for _ in range(HEIGHT * 4)]
    for row, cells in enumerate(([burn(look) for look in range(LOOKS)], map(fog, LINKED), map(oil, LINKED), map(thin_fog, LINKED))):
        for column, cell in enumerate(cells):
            for (x, y), colour in cell.items():
                # 구름 덩이는 마름모 밖으로 나가므로 여기서 자른다.
                if depth(x, y) >= 0:
                    rows[row * HEIGHT + y][column * WIDTH + x] = rgb(colour) + (255,)
    write(Path(sys.argv[1]) / "hazard_grounds.png", rows)


if __name__ == "__main__":
    main()
