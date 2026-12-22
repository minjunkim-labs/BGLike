"""Draw the mage's rock wall prop: a square stone pillar that fills its cell (docs/design/pixel-art.md, 바위벽 기둥 절).

Standard library only. `python3 draw_rock_wall.py <output-directory>` writes props/rock_wall.png; without an argument it
writes the committed asset. normalize_terrain.py calls main() too, so one command still rebuilds every prop, and
make_act_terrain.py makes the act 2 and act 3 colours from the result.

The pillar is a small height field: every texel looks down the 2:1 isometric view and takes the first stone it meets.
Cell coordinates a (to the lower right) and b (to the lower left) run from -0.5 to 0.5; heights are texels.
All colours are in the terrain palette of world_generation.json, already dark, so no dark tone is applied.
"""

from pathlib import Path
import math
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from make_act_terrain import write_png  # noqa: E402

WIDTH, HEIGHT = 64, 80  # pivot: bottom centre at height - 8, like every prop
CENTRE_X, CENTRE_Y = 32, 56.0  # the cell centre; the front corner of the cell is the pivot
HALF = 0.375  # half side of the pillar in cells, 48 texels wide on screen
TOP = 41.0
STEP = 0.25
SEED = 3


def _rgb(*values: str) -> list[tuple[int, int, int]]:
    return [tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) for value in values]


# Outline, deep shadow, then stone from dark to the lit edge.
STONE = _rgb("090b0e", "20222e", "2b251f", "3c372e", "4f4a3e", "615e50", "968c79", "e2d0a0")
STONE_WARM = _rgb("685e62")[0]
SOIL = _rgb("21150f", "3b2d22", "473727", "51422f", "6e5638", "8a5c38")
# Loose stones on the soil: STONE indices, space is empty.
BIG_STONE = ("  000 ", " 06650", "066530", "055330", " 0000 ")
SMALL_STONE = (" 000 ", "06650", "05530", " 000 ")
LOOSE_STONES = ((12, 58, BIG_STONE), (44, 59, BIG_STONE), (51, 57, SMALL_STONE))  # inside the front edges of the cell
# Cracks as polylines: (a, b) in 1/32 cells on the top, (texel from the left edge, height) on the two faces.
CRACKS = {
    "top": (((-13, 5), (-6, 2), (-3, -4), (5, -7)), ((-6, 2), (-4, 8))),
    "left": (((12, 41), (14, 33), (10, 27), (13, 20), (11, 14)), ((13, 20), (18, 16), (19, 12))),
    "right": (((14, 30), (11, 23), (14, 17), (12, 9)), ((14, 17), (19, 14))),
}


def _hash(a: int, b: int, seed: int) -> float:
    n = (a * 73856093) ^ (b * 19349663) ^ (seed * 83492791)
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 1023) / 1023


def _noise(x: float, y: float, seed: int) -> float:
    x0, y0 = math.floor(x), math.floor(y)

    def blend(p: float, q: float, t: float) -> float:
        return p + (q - p) * (t * t * (3 - 2 * t))

    return blend(blend(_hash(x0, y0, seed), _hash(x0 + 1, y0, seed), x - x0),
                 blend(_hash(x0, y0 + 1, seed), _hash(x0 + 1, y0 + 1, seed), x - x0), y - y0)


def _distance(x: float, y: float, line: tuple) -> float:
    best = math.inf
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        dx, dy = x1 - x0, y1 - y0
        t = max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.sqrt((x - x0 - t * dx) ** 2 + (y - y0 - t * dy) ** 2))
    return best


def _top(a: float, b: float) -> float:
    """Height of the stone at a point of the footprint: flat, with three broken corners."""
    if a > 0.13 and b > 0.02 + a * 0.2:
        return 32.0  # the front corner has broken off
    if (a > 0.27 and b < -0.22) or (b > 0.29 and a < -0.23):
        return 35.0
    return TOP


def _solid(a: float, b: float, z: float) -> bool:
    return max(abs(a), abs(b)) <= HALF and _top(a, b) >= z


def _cell(x: int, y: int, z: float) -> tuple[float, float]:
    """Cell coordinates of the point at height z that shows at texel (x, y)."""
    across, down = (x + 0.5 - CENTRE_X) / 32, (y + 0.5 - CENTRE_Y + z) / 16
    return (across + down) / 2, (down - across) / 2


def _faces() -> dict:
    """(x, y) -> (face, a, b, z) for every texel that shows stone."""
    faces = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            z = TOP + 5
            while z > 0:
                a, b = _cell(x, y, z)
                if _solid(a, b, z):
                    if not _solid(a, b, z + 0.8):
                        face = "top"
                    elif not _solid(a, b + 0.02, z):
                        face = "left"
                    elif not _solid(a + 0.02, b, z):
                        face = "right"
                    else:
                        face = "top"
                    faces[x, y] = (face, a, b, z)
                    break
                z -= STEP
    return faces


def _stone_colour(x: int, y: int, face: str, a: float, b: float, z: float) -> tuple[int, int, int]:
    patch, speck = _noise(x / 5, y / 4, SEED), _hash(x // 2, y // 2, SEED + 1)
    if face == "top":
        tone = 5 if patch < 0.33 or speck > 0.9 else 6
        if any(_distance(a * 32, b * 32, line) < 0.75 for line in CRACKS["top"]):
            tone = 3
        return STONE[tone]
    if face == "left":
        t = x - 5
        tone = 6 if speck > 0.965 else (4 if patch < 0.36 else 5)
    else:
        t = x - 32
        tone = 4 if speck > 0.95 else (3 if patch > 0.52 else 2)
    for line in CRACKS[face]:
        near = _distance(t, z, line)
        if near < 0.75:
            tone = 2 if face == "left" else 0
        elif near < 1.6 and face == "left" and _distance(t - 1, z, line) < 0.8:
            tone = 6  # lit lip on the right of a crack
    if z < 5:
        tone -= 1
    if face == "left" and tone == 5 and _noise(x / 6 + 9, y / 5 + 9, SEED + 3) > 0.7:
        return STONE_WARM
    return STONE[tone] if tone > 0 else SOIL[0]


def _draw_edges(pixels: dict, faces: dict) -> None:
    """Lit rims and the lit front corner, and dark lines where one block hides another."""
    for (x, y), (face, a, b, z) in faces.items():
        above, below = faces.get((x, y - 1)), faces.get((x, y + 1))
        left, right = faces.get((x - 1, y)), faces.get((x + 1, y))
        if face == "top" and below and below[0] != "top":
            pixels[x, y] = STONE[7] if below[0] == "left" and _hash(x // 3, 7, SEED) > 0.25 else STONE[6]
        if face == "left" and right and right[0] == "right" and abs(right[3] - z) < 3 and _hash(y // 3, 3, SEED) > 0.3:
            pixels[x, y] = STONE[6]
        if face == "top" and any(other and other[1] + other[2] < a + b - 0.12 for other in (above, left, right)):
            pixels[x, y] = STONE[6]
        if below and below[1] + below[2] > a + b + 0.10:
            pixels[x, y] = STONE[2]
        if face == "top" and above and above[0] != "top":
            pixels[x, y] = STONE[3]


def _soil() -> dict:
    """(x, y) -> (a, b) for the broken earth in front of the pillar."""
    soil = {}
    for y in range(HEIGHT):
        for x in range(WIDTH):
            for step in range(20, -1, -1):
                z = step * 0.35
                a, b = _cell(x, y, z)
                reach = max(abs(a), abs(b))
                if reach > 0.5 - 0.085 * _noise(a * 9 + 30, b * 9 + 30, SEED + 7):
                    continue
                clod = _hash(int((a + 1) * 11), int((b + 1) * 11), SEED + 5)
                top = (2.0 + 5.5 * clod * clod) * min(1, (0.5 - reach) / 0.07) - 0.5
                front = (a > 0 or b > 0) and (a > -0.42 or b > HALF - 0.02) and (b > -0.42 or a > HALF - 0.02)
                if reach > HALF - 0.03 and top >= z and front:
                    soil[x, y] = (a, b)
                    break
    return soil


def render() -> dict:
    """(x, y) -> (r, g, b) of every opaque texel."""
    faces = _faces()
    pixels = {xy: _stone_colour(*xy, *hit) for xy, hit in faces.items()}
    _draw_edges(pixels, faces)
    soil = _soil()
    for (x, y), (a, b) in soil.items():
        if (x, y) in faces and faces[x, y][3] > 4.5:
            continue
        lit = b > a
        grain = _hash(x // 3 + y // 2, y // 2, SEED + 9)
        tone = (3 if lit else 2) + (grain > 0.8) - (grain < 0.2)
        if (x, y - 1) not in soil:
            tone = 5 if lit else 4
        pixels[x, y] = SOIL[tone]
    for left, top, stamp in LOOSE_STONES:
        for dy, row in enumerate(stamp):
            for dx, tone in enumerate(row):
                if tone != " ":
                    pixels[left + dx, top + dy] = STONE[int(tone)]
    # The silhouette edge becomes the outline colour and does not grow, like pixel_rules.outline.
    edge = [(x, y) for x, y in pixels
            if any(near not in pixels for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))]
    pixels.update(dict.fromkeys(edge, STONE[0]))
    return pixels


def main(out: Path = HERE.parent) -> None:
    pixels = render()
    rgba = b"".join(bytes((*pixels[x, y], 255)) if (x, y) in pixels else b"\0\0\0\0"
                    for y in range(HEIGHT) for x in range(WIDTH))
    write_png(out / "props/rock_wall.png", WIDTH, HEIGHT, rgba)


if __name__ == "__main__":
    main(*(Path(argument) for argument in sys.argv[1:2]))
