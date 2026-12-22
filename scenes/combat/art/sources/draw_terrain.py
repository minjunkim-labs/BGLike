"""Draw the ground tiles, the wall side, the rock and the ruin wall (docs/design/pixel-art.md, 땅과 돌 다시 그리기).

Standard library only. `python3 draw_terrain.py <output-directory>` writes terrain/{floor_tiles,wall,grass_fringe,
grass_lip}.png and props/{rock,ruin_wall}.png; without an argument it writes the committed assets. The two water tiles
come from normalize_terrain.py, so a run on its own keeps the committed ones. normalize_terrain.py calls main() too, and
make_act_terrain.py makes the act 2 and act 3 colours from the result.

Flat shapes with clear edges, like the units: no speckle. All colours are in the terrain palette of
world_generation.json, already dark, so no dark tone is applied. Pictures are {(x, y): (r, g, b)}; a missing texel is
transparent. In a floor tile, a runs to the lower right and b to the lower left, both 0..1.
"""

from pathlib import Path
import math
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from make_act_terrain import read_png, write_png  # noqa: E402

Colour = tuple[int, int, int]
Picture = dict[tuple[int, int], Colour]
TILE_WIDTH, TILE_HEIGHT = 64, 32
# Columns of terrain/floor_tiles.png. scenes/combat/map.gd (CombatMap.ground_column) picks from the same ranges.
GRASS_COLUMN, GRASS_COUNT = 0, 16
PATH_COLUMN, PATH_COUNT = 16, 4
STONE_COLUMN, STONE_COUNT = 20, 4
WATER_COLUMN, WATER_COUNT = 24, 2
COLUMNS = WATER_COLUMN + WATER_COUNT
FRINGE_VARIANTS = 2
LIP_DEPTH = 8


def _rgb(*values: str) -> list[Colour]:
    return [tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)) for value in values]


INK = _rgb("090b0e")[0]
# Dark to light. GRASS, DIRT and the first four of STONE are the ground ramps that make_act_terrain.py recolours.
GRASS = _rgb("1f271c", "2a3122", "363c2a", "444732")
DIRT = _rgb("3b2d22", "473727", "51422f", "5b4e37")
STONE = _rgb("2b251f", "3c372e", "4f4a3e", "615e50", "968c79", "e2d0a0")
STONE_WARM = _rgb("685e62")[0]
MOSS = _rgb("2d3a21", "5e7231", "8f8d42")

# Small stamps. Digits index the colour list given to _stamp, a space leaves the ground.
TUFTS = (("3   3 ", " 2 3 2", " 23223", "  222 ", "  00  "), ("  3  ", "3 2 3", "22 22", " 222 ", "  0  "),
         (" 3  ", " 2 3", "2322", " 00 "), ("3  3   3", "2 32 32 ", " 222322 ", "  0000  "), ("3 3", "222", " 0 "))
PEBBLES = (("  443 ", " 43332", " 33221", "  000 "), (" 43 ", "3322", " 00 "), ("43", "32"))
GRASS_PEBBLE = [GRASS[0], *STONE[1:5]]
PATH_PEBBLE = [*DIRT[:3], *_rgb("6e5638", "8a5c38")]
GRASS_TUFT_COUNTS = (1, 2, 0, 1, 2, 1, 3, 1, 0, 2, 1, 1, 2, 0, 1, 2)
GRASS_PEBBLES = {8: ((1, 22, 14),), 13: ((1, 36, 16), (2, 29, 19))}  # tile: (PEBBLES index, x, y)
PATH_PEBBLE_COUNTS = (3, 5, 4, 6)
# Stone tile: slabs as (a0, b0, a1, b1). The tile edge is always a joint, so any two tiles fit.
SLABS = (((0, 0, .5, .62), (.5, 0, 1, .38), (.5, .38, 1, 1), (0, .62, .5, 1)),
         ((0, 0, .36, .5), (.36, 0, 1, .5), (0, .5, .62, 1), (.62, .5, 1, 1)),
         ((0, 0, .62, .36), (.62, 0, 1, .62), (.38, .62, 1, 1), (0, .36, .38, 1), (.38, .36, .62, .62)),
         ((0, 0, 1, .42), (0, .42, .46, 1), (.46, .42, 1, 1)))
ROCK_FACETS, ROCK_RADIUS, ROCK_SEED = 30, 22.5, 2
# Tall enough that a rock one level up covers the waist of a unit behind it: that is when a click picks the unit.
ROCK_FLATTEN = .98
ROCK_CRACKS = (((40, 22), (41, 26), (39, 29), (42, 33)), ((21, 36), (23, 39), (22, 43)), ((39, 29), (36, 31)))
RUIN_TOPS = ((-.36, 28), (-.22, 35), (-.02, 28), (.12, 21), (.27, 14), (.40, 21), (1, 14))  # (up to a, height)


def _hash(a: int, b: int, seed: int = 0) -> float:
    n = (a * 73856093) ^ (b * 19349663) ^ (seed * 83492791)
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 1023) / 1023


def _noise(a: float, b: float, cells: int, seed: int) -> float:
    """Smooth noise that repeats every 1 in a and b on a cells x cells lattice."""
    x, y = a * cells, b * cells
    x0, y0 = math.floor(x), math.floor(y)

    def ease(t: float) -> float:
        return t * t * (3 - 2 * t)

    def corner(i: int, j: int) -> float:
        return _hash((x0 + i) % cells, (y0 + j) % cells, seed)

    u, v = ease(x - x0), ease(y - y0)
    return (corner(0, 0) * (1 - u) + corner(1, 0) * u) * (1 - v) + (corner(0, 1) * (1 - u) + corner(1, 1) * u) * v


def _pick(options, value: float):
    return options[int(value * (len(options) - .01))]


def _in_tile(x: int, y: int) -> bool:
    return abs(x + .5 - 32) / 32 + abs(y + .5 - 16) / 16 <= 1


def _tile_texels() -> list[tuple[int, int, float, float]]:
    texels = []
    for y in range(TILE_HEIGHT):
        for x in range(TILE_WIDTH):
            if _in_tile(x, y):
                texels.append((x, y, *_ground(x, y)))
    return texels


def _ground(x: int, y: int) -> tuple[float, float]:
    across, down = (x + .5 - 32) / 64, (y + .5 - 16) / 32
    return down + across + .5, down - across + .5


def _edge_weight(a: float, b: float, margin: float, width: float) -> float:
    """0 on the tile edge, 1 inside: how much of a tile's own pattern shows."""
    t = max(0, min(1, (min(a, b, 1 - a, 1 - b) - margin) / width))
    return t * t * (3 - 2 * t)


def _stamp(put: Picture, art: tuple[str, ...], left: int, top: int, colours: list[Colour]) -> bool:
    """Place a stamp if all of it is inside the tile."""
    texels = [(left + i, top + j, int(mark)) for j, row in enumerate(art) for i, mark in enumerate(row) if mark != " "]
    if not all(_in_tile(x, y) for x, y, _ in texels):
        return False
    for x, y, index in texels:
        put[x, y] = colours[index]
    return True


def _grass_field(x: int, y: int, seed: int, edges: int) -> float:
    """A Wang tile: each of the four edges has one of two patterns (bits of edges: upper left, upper right, lower left,
    lower right) that the neighbour across it shares. Corners always hold the middle value."""
    a, b = _ground(x, y)
    weight = _edge_weight(a, b, .01, .2)
    _, along, axis, kind = min((a, b, 0, edges & 1), (b, a, 1, edges >> 1 & 1), (1 - b, a, 1, edges >> 2 & 1),
                               (1 - a, b, 0, edges >> 3 & 1))
    along = max(0, min(.999, along))
    fade = max(0, min(1, min(along, 1 - along) / .18))
    edge = .5 + (_noise(along, .37, 4, seed + axis * 31 + kind * 57) - .5) * fade * 1.25
    own = _noise(max(0, min(.999, a)), max(0, min(.999, b)), 3, seed + 97 * (edges + 1))
    return edge * (1 - weight) + own * weight


def grass(edges: int) -> Picture:
    put: Picture = {}
    for x, y, _, _ in _tile_texels():
        blade = int(_hash(x % 32, 1, 5) * 3.2)  # light patches end in blades at the top
        light, dark = _grass_field(x, y + blade, 11, edges), _grass_field(x, y, 23, edges)
        put[x, y] = GRASS[2 if light > .62 else 0 if dark > .74 else 1]
    placed: list[tuple[int, int]] = []
    for attempt in range(80):
        if len(placed) == GRASS_TUFT_COUNTS[edges]:
            break
        x, y = 6 + int(_hash(attempt, edges, 42) * 48), 2 + int(_hash(attempt, edges, 43) * 24)
        if any(abs(x - px) / 2 + abs(y - py) < 8 for px, py in placed):
            continue
        if _stamp(put, _pick(TUFTS, _hash(attempt, edges, 41)), x, y, GRASS):
            placed.append((x, y))
    for index, x, y in GRASS_PEBBLES.get(edges, ()):
        _stamp(put, PEBBLES[index], x, y, GRASS_PEBBLE)
    return put


def grass_edges(x: int, y: int) -> int:
    """The grass column for a map cell. Two neighbours read the same bit for their shared edge (CombatMap.ground_column)."""
    return (_cell_bit(x, y, 0) + 2 * _cell_bit(x, y, 1) + 4 * _cell_bit(x, y + 1, 1) + 8 * _cell_bit(x + 1, y, 0))


def _cell_bit(x: int, y: int, salt: int) -> int:
    n = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) >> 3) & 1


def path(variant: int) -> Picture:
    put: Picture = {}
    for x, y, a, b in _tile_texels():
        weight = _edge_weight(a, b, .02, .22)  # every variant has the same edge

        def field(cells: int, seed: int) -> float:
            return (_noise(a, b, cells, seed) * (1 - weight)
                    + _noise(a, b, cells, seed + 97 * (variant + 1)) * weight)

        light, dent = field(3, 31), field(4, 37) > .76
        step = 3 if light > .73 else 2 if light > .33 else 1
        put[x, y] = DIRT[(0 if step == 1 else 1) if dent else step]
    for index in range(PATH_PEBBLE_COUNTS[variant]):
        _stamp(put, _pick(PEBBLES, _hash(index, variant, 51)), 6 + int(_hash(index, variant, 52) * 48),
               3 + int(_hash(index, variant, 53) * 24), PATH_PEBBLE)
    return put


def stone(variant: int) -> Picture:
    put: Picture = {}
    for x, y, a, b in _tile_texels():
        slab, (a0, b0, a1, b1) = next((i, slab) for i, slab in enumerate(SLABS[variant])
                                      if slab[0] <= a < slab[2] and slab[1] <= b < slab[3])
        tone = _pick((2, 2, 1, 2, 2), _hash(slab, variant, 121))
        colour = STONE[tone - 1 if _noise(x / 64, y / 32, 9, 123 + variant) > .72 else tone]
        if min(a1 - a, b1 - b) * 32 < 1.15:
            colour = STONE[0]
        elif min(a - a0, b - b0) * 32 < 1.1 and _hash(x // 3, y, 125) > .2:
            colour = STONE[tone + 1]
        put[x, y] = colour
    for index in range(3):  # cracks
        if _hash(index, variant, 133) > .45:
            left, top = 14 + int(_hash(index, variant, 131) * 36), 7 + int(_hash(index, variant, 132) * 16)
            for i in range(5):
                if _in_tile(left + i, top + (i + 1) // 2):
                    put[left + i, top + (i + 1) // 2] = STONE[0]
    return put


def fringe(edge: int, variant: int) -> Picture:
    """Grass that grows over one edge of a path, stone or water tile: 0 upper left, 1 upper right, 2 lower left, 3 lower right."""
    put: Picture = {}
    for x, y, a, b in _tile_texels():
        inward, along = ((a, b), (b, a), (1 - b, a), (1 - a, b))[edge]
        reach = .035 + .11 * _noise(along, .3, 5, 61 + variant * 7 + edge) * min(1, min(along, 1 - along) * 9 + .25)
        if edge < 2:
            reach += .02 * int(_hash(x, 3, 71 + variant) * 3)  # the far grass hangs down
        if inward < reach:
            put[x, y] = GRASS[1 if inward < reach - .05 or _hash(int(along * 32), 9, variant) < .45 else 2]
        elif inward < reach + .032:
            put[x, y] = DIRT[0]
    if edge >= 2:
        for index in range(4):
            if _hash(index, variant, 83 + edge) < .35:
                continue
            along = .16 + .22 * index + .08 * _hash(index, edge, 81 + variant)
            a, b = (along, .97) if edge == 2 else (.97, along)
            _stamp(put, _pick((TUFTS[2], TUFTS[4], TUFTS[1]), _hash(index, variant, 85)),
                   int((a - b) * 32 + 32) - 2, int((a + b - 1) * 16 + 16) - 4, GRASS)
    return put


def lip() -> Picture:
    """Grass that hangs over the wall side below a grass tile. y is the depth under the tile edge."""
    put: Picture = {}
    for x in range(TILE_WIDTH):
        hang = 1 + int(abs(math.sin(x * 1.7) + math.sin(x * .63 + 1)) * 1.8)
        for depth in range(hang + 1):
            put[x, depth] = GRASS[2 if depth < hang else 0]
    return put


def wall() -> Picture:
    """64x64 masonry. y is the depth under the tile edge, so courses follow the slanted side (map.gd _side_art).
    One height level (16 texels) is a tall and a low course; each side face (32 texels) ends in whole stones."""
    put: Picture = {}
    top = 0
    for row in range(8):
        height = 7 if row % 2 else 9
        for face in (0, 32):
            left = face
            while left < face + 32:
                width = 5 + int(_hash(left, row, 92) * 6) if row % 2 else 7 + int(_hash(left, row, 91) * 8)
                if face + 32 - left - width < 5:
                    width = face + 32 - left
                _wall_stone(put, left, top, width, height, row)
                left += width
        top += height
    return put


def _wall_stone(put: Picture, left: int, top: int, width: int, height: int, row: int) -> None:
    tone = _pick((2, 2, 3, 2, 1), _hash(left, row, 93))
    for j in range(height):
        for i in range(width):
            step = tone
            if j == height - 1 or i == width - 1:
                step = 0  # joint
            elif j == 0 and 0 < i < width - 2:
                step = tone + 1 if _hash(left + i, row, 94) > .12 else tone
            elif j == height - 2:
                step = tone - 1
            elif j == 0:
                step = 0 if _hash(left, row, i) < .5 else 1  # chipped corner
            elif i == width - 2:
                step = max(1, tone - 1)
            put[left + i, top + j] = STONE[step]
    if _hash(left, row, 95) > .72 and width > 8:
        crack = left + 3 + int(_hash(left, row, 96) * (width - 7))
        for j in range(1, height - 2):
            put[crack + j // 2 % 2, top + j] = STONE[0]
    if _hash(left, row, 97) > .8:
        for i in range(1, min(5, width - 2)):
            put[left + i, top + height - 1] = MOSS[0]
            if i % 2:
                put[left + i, top + height - 2] = MOSS[0]


def outlined(put: Picture) -> Picture:
    """The silhouette edge becomes the outline colour; the silhouette does not grow (pixel_rules.outline)."""
    return {(x, y): colour if all((x + dx, y + dy) in put for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) else INK
            for (x, y), colour in put.items()}


def rock() -> Picture:
    """A ball cut by flat planes, one tone per facet, lit from the upper left. The pivot is 8 texels above the bottom."""
    planes, tones = [], []
    for i in range(ROCK_FACETS):
        turn = i * 2.39996 + (_hash(i, 1, ROCK_SEED) - .5) * 1.1
        up = max(-1, min(1, 1 - 2 * (i + .5) / ROCK_FACETS + (_hash(i, 2, ROCK_SEED) - .5) * .22))
        side = math.sqrt(1 - up * up)
        normal = (side * math.cos(turn), side * math.sin(turn), up)
        planes.append((normal, ROCK_RADIUS * (.86 + .13 * _hash(i, 3, ROCK_SEED))))
        light = _dot(normal, (-.35, .42, .84))
        tones.append(4 if light > .80 else 3 if light > .42 else 2 if light > .02 else 1 if light > -.45 else 0)
    facets = _rock_facets(planes)
    put: Picture = {}
    for (x, y), facet in facets.items():
        tone, grain = tones[facet], _noise(x / 64, y / 64, 12, 7 + facet)
        put[x, y] = STONE[tone]
        if grain > .76:
            put[x, y] = STONE_WARM if tone == 3 else STONE[max(0, tone - 1)]
        elif grain < .16 and tone < 4:
            put[x, y] = STONE[tone + 1]
    for (x, y), facet in facets.items():  # facet edges: a light line on the lit side, a dark one between equal tones
        for neighbour in (facets.get((x, y + 1)), facets.get((x + 1, y))):
            if neighbour is None or neighbour == facet:
                continue
            tone, other = tones[facet], tones[neighbour]
            if tone > other and tone >= 2 and _hash(x // 3, y // 2, 17) > .2:
                put[x, y] = STONE[min(5 if y < 26 and other <= 2 else 4, tone + 1)]
            elif tone == other and _hash(x // 3, y // 2, 18) > .3:
                put[x, y] = STONE[max(0, tone - 1)]
    for crack in ROCK_CRACKS:
        for (x0, y0), (x1, y1) in zip(crack, crack[1:]):
            steps = max(abs(x1 - x0), abs(y1 - y0))
            for step in range(steps + 1):
                x, y = round(x0 + (x1 - x0) * step / steps), round(y0 + (y1 - y0) * step / steps)
                put[x, y] = STONE[0]
                if put[x + 1, y] != STONE[0] and tones[facets[x, y]] >= 3:
                    put[x + 1, y] = STONE[4]
    return outlined(put)


def _dot(p, q) -> float:
    return sum(i * j for i, j in zip(p, q))


def _rock_facets(planes) -> dict[tuple[int, int], int]:
    """Which plane each texel sees, moved so that the rock is centred and its bottom row is 55."""
    view, right, down = (-.6124, -.6124, -.5), (.7071, -.7071, 0), (.3536, .3536, -.866)
    hits = {}
    for y in range(64):
        for x in range(64):
            across, below = x + .5 - 32, (y + .5 - 32) * ROCK_FLATTEN
            origin = [right[i] * across + down[i] * below for i in range(3)]
            near, far = (-math.inf, -1), math.inf
            for index, (normal, distance) in enumerate(planes):
                facing = _dot(normal, view)
                reach = (distance - _dot(normal, origin)) / facing
                if facing < 0:
                    near = max(near, (reach, index))
                else:
                    far = min(far, reach)
            if near[0] < far:
                hits[x, y] = near[1]
    columns = [x for x, _ in hits]
    move_x, move_y = 31 - (min(columns) + max(columns)) // 2, 55 - max(y for _, y in hits)
    return {(x + move_x, y + move_y): facet for (x, y), facet in hits.items()}


def ruin_wall() -> Picture:
    """A broken wall of big stones along the a axis: a height field like the rock wall pillar (draw_rock_wall.py)."""
    centre, half, thick, course = 45.0, .47, .15, 7.0

    def height(a: float) -> int:
        return next(top for limit, top in RUIN_TOPS if a < limit)

    seen = {}
    for y in range(64):
        for x in range(64):
            for step in range(160):
                z = 40 - step / 4
                across, down = (x + .5 - 32) / 32, (y + .5 - centre + z) / 16
                a, b = (across + down) / 2, (down - across) / 2
                if abs(a) <= half and abs(b) <= thick and height(a) >= z:
                    face = "top" if height(a) < z + .5 else "left" if b + .03 > thick else "right"
                    seen[x, y] = (face, a, b, z)
                    break
    put: Picture = {}
    for (x, y), (face, a, b, z) in seen.items():
        if face == "top":
            put[x, y] = STONE[4 if _noise(x / 64, y / 64, 13, 3) < .62 else 3]
            continue
        row = int(z / course)
        above_joint = z - row * course
        along = (a + half) * 32 if face == "left" else (b + thick) * 32
        index, start, end = 0, 0, 0
        while end <= along:
            start, index = end, index + 1
            end = start + 6 + int(_hash(index - 1, row, 103 if face == "left" else 105) * 5)
        index -= 1
        tone = _pick((3, 3, 2, 3, 4), _hash(index, row, 107)) if face == "left" else _pick((1, 2, 1), _hash(index, row, 108))
        warm = face == "left" and _hash(index, row, 109) > .82
        tone = 3 if warm else tone
        put[x, y] = STONE_WARM if warm else STONE[tone]
        if above_joint < 1.1 or along - start < 1:
            put[x, y] = STONE[0]
        elif above_joint > course - 1.2:
            put[x, y] = STONE[min(4, tone + 1)]
        elif above_joint < 2.1:
            put[x, y] = STONE[tone - 1]
    for (x, y), (face, a, b, _) in seen.items():  # lit edges, and a dark line where a nearer stone starts
        below, right = seen.get((x, y + 1)), seen.get((x + 1, y))
        if face == "top" and below and below[0] == "left":
            put[x, y] = STONE[5 if _hash(x // 3, 5, 3) > .3 else 4]
        if face == "top" and below and below[0] == "right":
            put[x, y] = STONE[3]
        if face == "left" and right and right[0] == "right" and _hash(y // 2, 1, 4) > .35:
            put[x, y] = STONE[4]
        if below and below[1] + below[2] > a + b + .1:
            put[x, y] = STONE[1]
    _hang_moss(put, seen)
    drop = 55 - max(y for _, y in put)
    return outlined({(x, y + drop): colour for (x, y), colour in put.items()})


def _hang_moss(put: Picture, seen) -> None:
    def top_rows(x: int) -> list[int]:
        return [y for y in range(64) if (x, y) in seen and seen[x, y][0] == "top"]

    for middle in (12, 17, 31, 48):
        if not top_rows(middle):
            continue
        front = top_rows(middle)[-1]
        for i in range(-3, 4):
            rows = [y for y in top_rows(middle + i) if abs(y - front) < 6]
            if not rows:
                continue
            for j in range(-1, 1 + int(_hash(middle + i, 2, 5) * 4)):
                if (middle + i, rows[-1] + j) in seen:
                    put[middle + i, rows[-1] + j] = (MOSS[1 if j < 1 else 0] if (i + j) % 3 else MOSS[2 if j < 0 else 1])


def _row(pictures: list[Picture], width: int) -> Picture:
    return {(index * width + x, y): colour for index, picture in enumerate(pictures) for (x, y), colour in picture.items()}


def _save(path_: Path, width: int, height: int, put: Picture) -> None:
    write_png(path_, width, height, b"".join(bytes((*put[x, y], 255)) if (x, y) in put else b"\0\0\0\0"
                                            for y in range(height) for x in range(width)))


def committed_water() -> list[Picture]:
    width, _, rgba = read_png(HERE.parent / "terrain/floor_tiles.png")
    tiles = []
    for left in range(WATER_COLUMN * TILE_WIDTH, COLUMNS * TILE_WIDTH, TILE_WIDTH):
        tiles.append({(x, y): tuple(rgba[(y * width + left + x) * 4:(y * width + left + x) * 4 + 3]) for y in range(TILE_HEIGHT)
                      for x in range(TILE_WIDTH) if rgba[(y * width + left + x) * 4 + 3]})
    return tiles


def main(out: Path = HERE.parent, water: list[Picture] | None = None) -> None:
    floor = ([grass(edges) for edges in range(GRASS_COUNT)] + [path(variant) for variant in range(PATH_COUNT)]
             + [stone(variant) for variant in range(STONE_COUNT)] + (water or committed_water()))
    fringes = [fringe(edge, variant) for variant in range(FRINGE_VARIANTS) for edge in range(4)]
    _save(out / "terrain/floor_tiles.png", COLUMNS * TILE_WIDTH, TILE_HEIGHT, _row(floor, TILE_WIDTH))
    _save(out / "terrain/grass_fringe.png", len(fringes) * TILE_WIDTH, TILE_HEIGHT, _row(fringes, TILE_WIDTH))
    _save(out / "terrain/grass_lip.png", TILE_WIDTH, LIP_DEPTH, lip())
    _save(out / "terrain/wall.png", 64, 64, wall())
    _save(out / "props/rock.png", 64, 64, rock())
    _save(out / "props/ruin_wall.png", 64, 64, ruin_wall())


if __name__ == "__main__":
    main(*(Path(argument) for argument in sys.argv[1:2]))
