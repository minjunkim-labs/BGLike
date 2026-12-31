#!/usr/bin/env python3
"""Draw the dice pictures (docs/design/combat/dice-presentation.md, 도트 디자인 절).

Usage:
    python3 scenes/combat/art/sources/dice/draw_dice.py <output-directory>
    python3 scenes/combat/art/sources/dice/draw_dice.py --sheet <png-path>

The first form writes, for each die d{4,6,8,10,12,20}:
    d{N}.png                                                       48x48, at rest
    d{N}_{success,failure,absolute_success,absolute_failure}.png   48x48, at rest with the result ring
    d{N}_rolling.png, d{N}_rolling_{1,2,3}.png                     48x48, tumbling frames
    d{N}_badge.png                                                 24x24, with the number of faces
and digits.png, the ten numbers that DiceArt writes on the front facet.
The second form writes a 4x comparison sheet (rows: sides, columns: the five resting pictures and one
tumbling frame). The resting bodies and three tumbling d20 come from bodies/, which cut_dice_sheets.py cuts out of the
generated sheets. This script adds the result rings, stars, cracks, speed marks and numbers. The generated sheet shows
only the d20 tumbling, so the other dice tumble as real polyhedra, projected and shaded here in the same colors, with the
same dark seams and lit edges. The badges are laid out by hand on the pixel grid (RESTING_BADGE).
The material goes up with the size: clay, steel, jade, sapphire, amethyst, gold.
The rolled number is not in the die picture: DiceArt draws it on top at run time. The absolute failure face has no
number, so its cross is part of the picture.
Standard library only (zlib, struct, binascii), so the same command writes the same bytes without Pillow.
Settings are recorded in dice_generation.json next to this script.
"""

from itertools import combinations, product
from pathlib import Path
import binascii
import math
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
SIZE = 48
BADGE = 24
SIDES = (4, 6, 8, 10, 12, 20)
RESULTS = ("success", "failure", "absolute_success", "absolute_failure")
ROLLING_FRAMES = 4
SCALE = 4
GOLDEN = (1 + math.sqrt(5)) / 2


def rgb(value):
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


OUTLINE = rgb("090B0E")
SHEET_BACKGROUND = rgb("161A22")
TRAIL = rgb("9AA3B2")
RINGS = {"success": rgb("70C76D"), "failure": rgb("DF6256"), "absolute_success": rgb("F4CF69"), "absolute_failure": rgb("7A4A94")}
# The colors of each die, the facet seam first and then dark to light. cut_dice_sheets.py uses the same ones.
MATERIALS = {
    4: ("5E3326", "874C34", "B56F48", "C17B50", "D59263", "E5AA76", "F8CE9B", "FDE8C2"),
    6: ("323D54", "465572", "61738B", "7E8FA5", "9EAABF", "B5C1CF", "D0D9E1", "F5F7F7"),
    8: ("145B5C", "2B8B89", "42A2A1", "6DC9C8", "84DFDB", "9DE9E5", "B8F4F0", "EAFCFB"),
    10: ("162676", "3145AF", "4D66D2", "7EA0F8", "90AFFA", "A1BCFA", "B8CFFB", "F1F6FD"),
    12: ("461F7C", "6C35AE", "9651D7", "B26CEB", "C688F3", "D696FB", "E5B3FB", "F8E3FC"),
    20: ("5E3A18", "996627", "C88F34", "DDA740", "F0C158", "FBD67B", "FCE296", "FDF9E1"),
}
# The absolute failure drains the material: each color becomes the one at the same place here.
DRAINED = ("1A1024", "2B1C38", "2B1C38", "4A2A5C", "4A2A5C", "5E4068", "5E4068", "7A4A94")
RADII = {4: 26, 6: 22, 8: 22, 10: 22, 12: 21}
POSES = {4: (("y", -36), ("x", 9)), 6: (("y", -20), ("x", 22)), 8: (("y", 7), ("x", 13)), 10: (("x", 17),), 12: ()}
# Turns around y, x and z for each tumbling frame. Each shows at least two facets and a lit one.
TUMBLES = {
    4: ((105, -15, 45), (135, -15, 15), (90, 15, 195), (315, -30, 30)),
    6: ((90, -45, 135), (345, 15, 225), (135, 60, 90), (330, -30, 120)),
    8: ((165, -60, 285), (315, -45, 285), (30, -15, 345), (105, 30, 120)),
    10: ((330, -15, 240), (30, -15, 345), (150, -60, 15), (285, -15, 195)),
    12: ((240, 45, 165), (135, 75, 345), (330, -15, 240), (255, 75, 225)),
}
# The d20 frames: the three cut from the sheet, and the first one flipped over the diagonal, which keeps the light upper left.
D20_ROLLING = ((0, False), (1, False), (0, True), (2, False))
# Distance of the camera in body radii. Nearer makes the front facet larger.
EYE = {4: 4.5, 6: 4.5, 8: 3.0, 10: 3.2, 12: 3.4}
LIGHT = (-0.551, 0.652, 0.521)
# Stars in the corners of the canvas. One that would touch the ring, also at a corner, is left out: the d6 fills its corners and has none.
STARS = ((3, 3), (44, 3), (3, 44), (44, 44))
# Splinters below the absolute failure. One that would touch the ring is left out.
SHARDS = (((7, 44), (8, 44), (8, 45)), ((24, 46), (25, 46)), ((40, 44), (39, 44), (39, 45)))
CRACK = ((25, 9), (21, 18), (27, 26), (22, 39))
# Center of the number and of the cross: the middle of the die's outline. The d4 has it in the middle of the circle that
# touches all three sides, because the middle of its height looks too high. The same place as DiceArt.NUMBER_CENTERS.
MARKS = {4: (24, 29), 6: (24, 24), 8: (24, 24), 10: (24, 24), 12: (24, 24), 20: (24, 24)}
# Rolled numbers: two pixel strokes, 9 pixels tall, with a one pixel outline around them.
NUMBERS = (
    (".####.", "##..##", "##..##", "##..##", "##..##", "##..##", "##..##", "##..##", ".####."),
    (".##", "###", ".##", ".##", ".##", ".##", ".##", ".##", ".##"),
    (".####.", "##..##", "....##", "....##", "...##.", "..##..", ".##...", "##....", "######"),
    (".####.", "##..##", "....##", "....##", "..###.", "....##", "....##", "##..##", ".####."),
    ("...##.", "..###.", ".####.", "##.##.", "##.##.", "######", "...##.", "...##.", "...##."),
    ("######", "##....", "##....", "#####.", "....##", "....##", "....##", "##..##", ".####."),
    (".####.", "##..##", "##....", "#####.", "##..##", "##..##", "##..##", "##..##", ".####."),
    ("######", "....##", "....##", "...##.", "...##.", "..##..", "..##..", "..##..", "..##.."),
    (".####.", "##..##", "##..##", "##..##", ".####.", "##..##", "##..##", "##..##", ".####."),
    (".####.", "##..##", "##..##", "##..##", "##..##", ".#####", "....##", "##..##", ".####."),
)
NUMBER_CELL = (8, 11)
# Digits of the badge, 7 pixels tall, cut into the front facet in the outline color.
DIGITS = {
    "0": (".##.", "#..#", "#..#", "#..#", "#..#", "#..#", ".##."), "1": (".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###"),
    "2": (".##.", "#..#", "...#", "..#.", ".#..", "#...", "####"), "4": ("#..#", "#..#", "#..#", "####", "...#", "...#", "...#"),
    "6": (".##.", "#...", "#...", "###.", "#..#", "#..#", ".##."), "8": (".##.", "#..#", "#..#", ".##.", "#..#", "#..#", ".##."),
}
# Middle of the badge number, placed like MARKS.
BADGE_NUMBERS = {4: (12, 15), 6: (12, 12), 8: (12, 12), 10: (12, 12), 12: (12, 12), 20: (12, 12)}


def twelve(center, outer, inner, tones):
    """Facets of the d12: the front pentagon and the five around it, clockwise from the upper right."""
    ring = lambda count, radius: [(center[0] + radius * math.sin(math.tau * i / count), center[1] - radius * math.cos(math.tau * i / count))
                                  for i in range(count)]
    rim, front = ring(10, outer), ring(5, inner)
    return ((tones[0], front),) + tuple(
        (tone, (front[i], rim[2 * i], rim[2 * i + 1], rim[(2 * i + 2) % 10], front[(i + 1) % 5])) for i, tone in enumerate(tones[1:]))


# Facets of the badge as (place in MATERIALS, corners), the front facet first. The tenths keep the slanted edges off the
# pixel centers, so that both sides match.
RESTING_BADGE = {
    4: ((5, ((12, 2), (22.5, 21), (1.5, 21))),),
    6: ((5, ((2, 4), (20, 4), (20, 22), (2, 22))), (3, ((2, 4), (4, 2), (22, 2), (20, 4))), (2, ((20, 4), (22, 2), (22, 20), (20, 22)))),
    8: ((5, ((12, 1.1), (23, 18.1), (1, 18.1))), (2, ((1, 18.1), (23, 18.1), (12, 23.1)))),
    10: ((5, ((12, 1.1), (20, 12.1), (15, 19.1), (9, 19.1), (4, 12.1))), (3, ((12, 1.1), (4, 12.1), (1, 12.1))),
         (2, ((12, 1.1), (23, 12.1), (20, 12.1))), (2, ((1, 12.1), (4, 12.1), (9, 19.1), (12, 23.1))),
         (1, ((23, 12.1), (12, 23.1), (15, 19.1), (20, 12.1))), (1, ((9, 19.1), (15, 19.1), (12, 23.1)))),
    12: twelve((12, 12.25), 11.2, 8, (5, 2, 2, 1, 2, 3)),
    20: ((5, ((12, 1), (22, 18), (2, 18))), (3, ((12, 1), (2, 18), (2, 6))), (2, ((12, 1), (22, 6), (22, 18))), (1, ((2, 18), (22, 18), (12, 23)))),
}


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def minus(a, b):
    return tuple(x - y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(a):
    length = math.sqrt(dot(a, a))
    return tuple(x / length for x in a)


def middle(points):
    return tuple(sum(p[axis] for p in points) / len(points) for axis in range(3))


def turn(points, axis, degrees):
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    rows = {"x": ((1, 0, 0), (0, c, -s), (0, s, c)), "y": ((c, 0, s), (0, 1, 0), (-s, 0, c)), "z": ((c, -s, 0), (s, c, 0), (0, 0, 1))}[axis]
    return [tuple(dot(row, p) for row in rows) for p in points]


def face_viewer(points, normal, up):
    """Turn the points so that normal points at the viewer (+z) and up points up (+y)."""
    z = unit(normal)
    y = unit(minus(up, tuple(dot(up, z) * v for v in z)))
    x = cross(y, z)
    return [(dot(x, p), dot(y, p), dot(z, p)) for p in points]


def facets(points):
    """Every flat face of the convex body as (vertex indexes, outward normal)."""
    found = {}
    for a, b, c in combinations(range(len(points)), 3):
        normal = cross(minus(points[b], points[a]), minus(points[c], points[a]))
        if dot(normal, normal) < 1e-6:
            continue
        normal = unit(normal)
        reach = dot(normal, points[a])
        if reach < 0:
            normal, reach = tuple(-v for v in normal), -reach
        if all(dot(normal, p) <= reach + 0.02 for p in points):
            on = tuple(i for i, p in enumerate(points) if dot(normal, p) > reach - 0.02)
            found.setdefault(on, normal)
    return sorted(found.items())


def body(sides):
    """Vertices of the die in the pose it tumbles from, scaled to radius 1. The d20 has none: its frames come from the sheet."""
    assert sides in RADII, sides
    if sides == 4:
        points = [(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)]
    elif sides == 6:
        points = list(product((-1, 1), repeat=3))
    elif sides == 8:
        points = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
    elif sides == 10:
        points = [(math.cos(math.radians(36 * i)), 0.105 if i % 2 else -0.105, math.sin(math.radians(36 * i))) for i in range(10)]
        points += [(0, 1, 0), (0, -1, 0)]
    else:
        points = list(product((-1, 1), repeat=3))
        points += [p for a in (-1 / GOLDEN, 1 / GOLDEN) for b in (-GOLDEN, GOLDEN) for p in ((0, a, b), (a, b, 0), (b, 0, a))]
    longest = max(math.sqrt(dot(p, p)) for p in points)
    points = [tuple(v / longest for v in p) for p in points]
    if sides == 4:
        points = turn(face_viewer(points, points[0], points[1]), "x", -90)
        points = turn(points, "y", -azimuth(points, lambda normal: abs(normal[1]) < 0.9))
    elif sides == 8:
        points = turn(points, "y", 45)
    elif sides == 10:
        points = turn(points, "y", -azimuth(points, lambda normal: normal[1] > 0))
    elif sides == 12:
        on, normal = facets(points)[0]
        corners = [points[i] for i in on]
        points = face_viewer(points, normal, minus(corners[0], middle(corners)))
    for axis, degrees in POSES[sides]:
        points = turn(points, axis, degrees)
    return points


def azimuth(points, wanted):
    normal = next(normal for _, normal in facets(points) if wanted(normal))
    return math.degrees(math.atan2(normal[0], normal[2]))


def inside(polygon, x, y):
    result = False
    for index, (x1, y1) in enumerate(polygon):
        x2, y2 = polygon[(index + 1) % len(polygon)]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            result = not result
    return result


def corners_in_order(points, on, normal):
    corners = [points[i] for i in on]
    center = middle(corners)
    u = unit(minus(corners[0], center))
    w = cross(normal, u)
    return sorted(corners, key=lambda p: math.atan2(dot(minus(p, center), w), dot(minus(p, center), u)))


def shade(polygons, colors, size):
    """Flat facets, given in polygons as (place in colors, corners), with dark seams, lit upper left edges and a one pixel outline."""
    owner = {}
    for y in range(size):
        for x in range(size):
            for index, (_, polygon) in enumerate(polygons):
                if inside(polygon, x + 0.5, y + 0.5):
                    owner[(x, y)] = index
                    break
    canvas = {}
    for (x, y), index in owner.items():
        tone = polygons[index][0]
        if any(owner.get(p, index) != index for p in ((x + 1, y), (x, y + 1))):
            tone = 0
        elif any(owner.get(p) != index for p in ((x - 1, y), (x, y - 1))):
            tone = 7 if tone >= 4 else tone + 1
        canvas[(x, y)] = rgb(colors[tone])
    canvas.update({p: OUTLINE for p in around(set(canvas))})
    return canvas


def tumbled(sides, turns):
    """The real polyhedron, turned, projected to the middle of the canvas and shaded: {(x, y): color}."""
    points = body(sides)
    for axis, degrees in zip("yxz", turns):
        points = turn(points, axis, degrees)
    radius, eye = RADII[sides], EYE[sides]
    see = lambda p: (p[0] * radius * (eye - 0.2) / (eye - p[2]), -p[1] * radius * (eye - 0.2) / (eye - p[2]))
    flat = [see(p) for p in points]
    shift = [SIZE / 2 - (min(p[i] for p in flat) + max(p[i] for p in flat)) / 2 for i in (0, 1)]
    shown = []
    for on, normal in facets(points):
        if dot(normal, minus((0, 0, eye), points[on[0]])) > 0.03:
            tone = max(1, min(5, 1 + round((dot(normal, LIGHT) + 0.3) / 1.3 * 4)))
            shown.append((tone, [(see(p)[0] + shift[0], see(p)[1] + shift[1]) for p in corners_in_order(points, on, normal)]))
    return shade(shown, MATERIALS[sides], SIZE)


def cut_body(name):
    """A body that cut_dice_sheets.py cut out of a generated sheet: {(x, y): color}."""
    width, _, rows = read_png(HERE / f"bodies/{name}.png")
    return {(i % width, i // width): pixel[:3] for i, pixel in enumerate(pixel for row in rows for pixel in row) if pixel[3]}


def around(mask):
    return {(x + dx, y + dy) for x, y in mask for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - mask


def put(canvas, pixels, color):
    for x, y in pixels:
        if 0 <= x < SIZE and 0 <= y < SIZE:
            canvas[(x, y)] = color


def star(x, y, arm):
    return {(x + d, y) for d in range(-arm, arm + 1)} | {(x, y + d) for d in range(-arm, arm + 1)}


def line(start, end):
    (x1, y1), (x2, y2) = start, end
    count = max(abs(x2 - x1), abs(y2 - y1), 1)
    return [(round(x1 + (x2 - x1) * i / count), round(y1 + (y2 - y1) * i / count)) for i in range(count + 1)]


def resting(sides, result=""):
    """The die at rest. A result adds a two pixel ring in its color; the material stays, so the size stays readable."""
    canvas = cut_body(f"d{sides}")
    if not result:
        return canvas
    whole = set(canvas)
    if result == "absolute_failure":
        drained = {rgb(color): rgb(gone) for color, gone in zip(MATERIALS[sides], DRAINED)}
        canvas = {p: drained.get(color, color) for p, color in canvas.items()}
        crack = {p for a, b in zip(CRACK, CRACK[1:]) for p in line(a, b)}
        put(canvas, {(x + 1, y) for x, y in crack} & whole, rgb(DRAINED[7]))
        put(canvas, crack & whole, OUTLINE)
        x0, y0 = MARKS[sides]
        ink = {(x0 + d + dx, y0 + side * d) for d in range(-4, 5) for side in (1, -1) for dx in (-1, 0, 1)}
        put(canvas, {(x + dx, y + dy) for x, y in ink for dx in (-1, 0, 1) for dy in (-1, 0, 1)}, OUTLINE)
        put(canvas, ink, rgb("F2E9D8"))
        put(canvas, {p for p in ink if p[1] > y0 + 1}, rgb("B4BCC8"))
    ring = around(whole)
    ring |= around(whole | ring)
    put(canvas, ring, RINGS[result])
    if result == "absolute_failure":
        for shard in SHARDS:
            if not (set(shard) | around(set(shard))) & (whole | ring):
                put(canvas, shard, RINGS[result])
    if result == "absolute_success":
        for x, y in STARS:
            shape = star(x, y, 2)
            if not {(px + dx, py + dy) for px, py in shape for dx in (-1, 0, 1) for dy in (-1, 0, 1)} & (whole | ring):
                put(canvas, shape, RINGS[result])
    return canvas


def rolling(sides, frame):
    """One tumbling frame with speed marks behind it."""
    if sides == 20:
        source, flipped = D20_ROLLING[frame]
        canvas = {(y, x) if flipped else (x, y): color for (x, y), color in cut_body(f"d20_rolling_{source}").items()}
    else:
        canvas = tumbled(sides, TUMBLES[sides][frame])
    marks = set()
    for index in range(6):
        angle = math.radians(index * 60 + 15 + frame * 15)
        x, y = round(24 + 21.5 * math.cos(angle)), round(24 + 21.5 * math.sin(angle))
        marks |= {(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)}
    put(canvas, marks - set(canvas), TRAIL)
    return canvas


def badge(sides):
    """Small die with its number of faces, for the forge's character cards."""
    canvas = shade(RESTING_BADGE[sides], MATERIALS[sides], BADGE)
    x0, y0 = BADGE_NUMBERS[sides]
    text = str(sides)
    width = sum(len(DIGITS[c][0]) for c in text) + len(text) - 1
    left, top = x0 - width // 2, y0 - 3
    ink = set()
    for c in text:
        ink |= {(left + x, top + y) for y, row in enumerate(DIGITS[c]) for x, dot_ in enumerate(row) if dot_ == "#"}
        left += len(DIGITS[c][0]) + 1
    # Facet edges and the lit edge stop one pixel before the number.
    halo = {(x + dx, y + dy) for x, y in ink for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    put(canvas, {p for p in halo if canvas.get(p, OUTLINE) != OUTLINE}, rgb(MATERIALS[sides][RESTING_BADGE[sides][0][0]]))
    put(canvas, ink, OUTLINE)
    return canvas


def digits():
    """The ten rolled digits side by side, each in its own cell from the left: {(x, y): color}."""
    canvas = {}
    for index, rows in enumerate(NUMBERS):
        ink = {(index * NUMBER_CELL[0] + 1 + x, 1 + y) for y, row in enumerate(rows) for x, dot_ in enumerate(row) if dot_ == "#"}
        canvas.update({(x + dx, y + dy): OUTLINE for x, y in ink for dx in (-1, 0, 1) for dy in (-1, 0, 1)})
        canvas.update({(x, y): rgb("F2E9D8") if y < 7 else rgb("B4BCC8") for x, y in ink})
    return canvas


def read_png(path):
    """(width, height, rows of (r, g, b, a)) of an 8 bit RGBA picture that is not interlaced."""
    data = path.read_bytes()
    position, packed = 8, b""
    while position < len(data):
        length, kind = struct.unpack(">I4s", data[position:position + 8])
        chunk = data[position + 8:position + 8 + length]
        if kind == b"IHDR":
            width, height, *form = struct.unpack(">IIBBBBB", chunk)
            assert form == [8, 6, 0, 0, 0], path
        elif kind == b"IDAT":
            packed += chunk
        position += 12 + length
    raw, stride = zlib.decompress(packed), width * 4
    rows, above = [], bytes(stride)
    for y in range(height):
        kind, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            left, up, corner = line[i - 4] if i > 3 else 0, above[i], above[i - 4] if i > 3 else 0
            line[i] = line[i] + (0, left, up, (left + up) // 2, paeth(left, up, corner))[kind] & 255
        rows.append([tuple(line[i:i + 4]) for i in range(0, stride, 4)])
        above = line
    return width, height, rows


def paeth(left, up, corner):
    guess = left + up - corner
    return min((left, up, corner), key=lambda value: abs(guess - value))


def png_chunk(kind, data):
    payload = kind + data
    return struct.pack(">I", len(data)) + payload + struct.pack(">I", binascii.crc32(payload) & 0xFFFFFFFF)


def encode_png(width, height, pixel_at):
    """pixel_at(x, y) returns (r, g, b, a)."""
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type: none
        for x in range(width):
            raw.extend(pixel_at(x, y))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))


def canvas_png(canvas, width=SIZE, height=0):
    return encode_png(width, height or width, lambda x, y: (*canvas[(x, y)], 255) if (x, y) in canvas else (0, 0, 0, 0))


def pictures(sides):
    """Every file of one die: {name: (canvas, size)}."""
    found = {f"d{sides}.png": (resting(sides), SIZE)}
    for result in RESULTS:
        found[f"d{sides}_{result}.png"] = (resting(sides, result), SIZE)
    for frame in range(ROLLING_FRAMES):
        found[f"d{sides}_rolling{'_%d' % frame if frame else ''}.png"] = (rolling(sides, frame), SIZE)
    found[f"d{sides}_badge.png"] = (badge(sides), BADGE)
    return found


def sheet_png():
    columns = [lambda sides, result=result: resting(sides, result) for result in ("",) + RESULTS] + [lambda sides: rolling(sides, 0)]
    cells = {(row, column): draw(sides) for row, sides in enumerate(SIDES) for column, draw in enumerate(columns)}

    def pixel_at(x, y):
        cell = cells[(y // (SIZE * SCALE), x // (SIZE * SCALE))]
        local = ((x % (SIZE * SCALE)) // SCALE, (y % (SIZE * SCALE)) // SCALE)
        return (*cell.get(local, SHEET_BACKGROUND), 255)
    return encode_png(SIZE * SCALE * len(columns), SIZE * SCALE * len(SIDES), pixel_at)


def main(argv):
    if len(argv) == 3 and argv[1] == "--sheet":
        Path(argv[2]).parent.mkdir(parents=True, exist_ok=True)
        Path(argv[2]).write_bytes(sheet_png())
        print(argv[2])
        return 0
    if len(argv) != 2 or argv[1].startswith("--"):
        print("usage: draw_dice.py <output-directory> | --sheet <png-path>", file=sys.stderr)
        return 2
    output = Path(argv[1])
    output.mkdir(parents=True, exist_ok=True)
    for sides in SIDES:
        for name, (canvas, size) in pictures(sides).items():
            (output / name).write_bytes(canvas_png(canvas, size))
            print(output / name)
    (output / "digits.png").write_bytes(canvas_png(digits(), NUMBER_CELL[0] * 10, NUMBER_CELL[1]))
    print(output / "digits.png")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
