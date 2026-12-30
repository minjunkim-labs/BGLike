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
tumbling frame). At rest every die stands upright: its facets are laid out by hand on the pixel grid (RESTING,
RESTING_BADGE), so both sides match, the edges step evenly and the front facet holds the number in its middle.
The tumbling frames are the real polyhedron, projected and flat shaded.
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
GLINT = rgb("FFFFFF")
TRAIL = rgb("9AA3B2")
RINGS = {"success": rgb("70C76D"), "failure": rgb("DF6256"), "absolute_success": rgb("F4CF69"), "absolute_failure": rgb("7A4A94")}
# Dark to light. The last step is only for facet edges.
MATERIALS = {
    4: ("4A2E26", "8A5C38", "B07848", "C88E6A", "EDC39C"),
    6: ("3A4354", "525E75", "7F8A9C", "B4BCC8", "F2E9D8"),
    8: ("205053", "488084", "6FB0A8", "9EF0E6", "F2E9D8"),
    10: ("2D3168", "44478E", "7270C8", "8FB8FF", "F2E9D8"),
    12: ("42294C", "5E4068", "9A72AA", "C4B5FD", "F2E9D8"),
    20: ("6E4A24", "A06A30", "E5A952", "FFE59A", "F2E9D8"),
}
# The absolute failure drains the material.
DRAINED = ("1A1024", "2B1C38", "4A2A5C", "5E4068", "7A4A94")
RADII = {4: 21.5, 6: 19.5, 8: 20.5, 10: 20.5, 12: 19.5, 20: 19.5}
POSES = {4: (("y", -36), ("x", 9)), 6: (("y", -20), ("x", 22)), 8: (("y", 7), ("x", 13)), 10: (("x", 17),), 12: (), 20: ()}
TUMBLES = ((("z", 35), ("x", 30)), (("y", 50), ("z", -40)), (("x", 65), ("z", 20)), (("y", -70), ("x", 40), ("z", 75)))
# The d4 shows only a few facets. These turns keep its lit color in front, so it rolls in the color it rests in.
D4_TUMBLES = ((("z", 60), ("y", 30), ("x", -75)), (("z", -60), ("y", 90), ("x", 105)), (("z", 45), ("x", 45)), (("z", -120), ("y", -120), ("x", -30)))
# Distance of the camera in body radii. Nearer makes the front facet larger.
EYE = {4: 4.5, 6: 4.5, 8: 3.0, 10: 3.2, 12: 3.4, 20: 2.0}
LIGHT = (-0.633, 0.652, 0.416)
STARS = ((5, 6), (42, 5), (4, 40), (43, 41))
SHARDS = ((7, 44), (8, 44), (8, 45), (24, 46), (25, 46), (40, 44), (39, 44), (39, 45))
CRACK = ((25, 9), (21, 18), (27, 26), (22, 39))
# Center of the numbers of one and of two digits on the front facet, the same place as DiceArt.NUMBER_CENTERS.
# The first is also the center of the cross on the absolute failure.
MARKS = {4: ((24, 30),), 6: ((21, 29),), 8: ((24, 22),), 10: ((24, 23), (24, 24)), 12: ((24, 25), (24, 25)), 20: ((24, 26), (24, 27))}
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
# Middle of the badge number.
BADGE_NUMBERS = {4: (12, 15), 6: (10, 15), 8: (12, 12), 10: (12, 12), 12: (12, 12), 20: (12, 14)}


def twelve(center, outer, inner, tones):
    """Facets of the d12: the front pentagon and the five around it, clockwise from the upper right."""
    ring = lambda count, radius: [(center[0] + radius * math.sin(math.tau * i / count), center[1] - radius * math.cos(math.tau * i / count))
                                  for i in range(count)]
    rim, front = ring(10, outer), ring(5, inner)
    return ((tones[0], front),) + tuple(
        (tone, (front[i], rim[2 * i], rim[2 * i + 1], rim[(2 * i + 2) % 10], front[(i + 1) % 5])) for i, tone in enumerate(tones[1:]))


# Facets at rest as (tone, corners), the front facet first. The outline is the same on the left and on the right, except
# for the cube, which shows its right side. Slopes of 1:1 and 2:1 step evenly.
RESTING = {
    4: ((2, ((24, 4), (43, 42), (5, 42))),),
    6: ((2, ((6, 14), (35, 14), (35, 43), (6, 43))), (3, ((6, 14), (14, 6), (43, 6), (35, 14))), (0, ((35, 14), (43, 6), (43, 35), (35, 43)))),
    8: ((2, ((24, 3), (44, 31), (4, 31))), (0, ((4, 31), (44, 31), (24, 45)))),
    10: ((2, ((24, 3), (38, 30), (24, 37), (10, 30))), (3, ((24, 3), (10, 30), (3, 25))), (1, ((24, 3), (38, 30), (45, 25))),
         (1, ((3, 25), (10, 30), (24, 37), (24, 45))), (0, ((45, 25), (38, 30), (24, 37), (24, 45)))),
    12: twelve((24, 24.5), 21, 14.5, (2, 2, 1, 0, 1, 3)),
    20: ((2, ((24, 5), (41, 36), (7, 36))), (3, ((24, 5), (7, 36), (4, 36), (4, 13), (24, 3))),
         (1, ((24, 5), (24, 3), (44, 13), (44, 36), (41, 36))), (0, ((4, 36), (44, 36), (24, 46)))),
}
RESTING_BADGE = {
    4: ((3, ((12, 1), (22, 21), (2, 21))),),
    6: ((3, ((2, 7), (17, 7), (17, 22), (2, 22))), (2, ((2, 7), (7, 2), (22, 2), (17, 7))), (1, ((17, 7), (22, 2), (22, 17), (17, 22)))),
    8: ((3, ((12, 1), (23, 17), (1, 17))), (1, ((1, 17), (23, 17), (12, 23)))),
    10: ((3, ((12, 1), (20, 15), (12, 19), (4, 15))), (2, ((12, 1), (4, 15), (1, 13))), (1, ((12, 1), (20, 15), (23, 13))),
         (0, ((1, 13), (4, 15), (12, 19), (20, 15), (23, 13), (12, 23)))),
    12: twelve((12, 12.25), 11.2, 8, (3, 1, 1, 0, 1, 2)),
    20: ((3, ((12, 2), (21, 18), (3, 18))), (2, ((12, 2), (3, 18), (2, 18), (2, 6), (12, 1))),
         (1, ((12, 2), (12, 1), (22, 6), (22, 18), (21, 18))), (0, ((2, 18), (22, 18), (12, 23)))),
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
    """Vertices of the die, turned to its resting pose and scaled to radius 1."""
    if sides == 4:
        points = [(1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1)]
    elif sides == 6:
        points = list(product((-1, 1), repeat=3))
    elif sides == 8:
        points = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]
    elif sides == 10:
        points = [(math.cos(math.radians(36 * i)), 0.105 if i % 2 else -0.105, math.sin(math.radians(36 * i))) for i in range(10)]
        points += [(0, 1, 0), (0, -1, 0)]
    elif sides == 12:
        points = list(product((-1, 1), repeat=3))
        points += [p for a in (-1 / GOLDEN, 1 / GOLDEN) for b in (-GOLDEN, GOLDEN) for p in ((0, a, b), (a, b, 0), (b, 0, a))]
    else:
        points = [p for a in (-1, 1) for b in (-GOLDEN, GOLDEN) for p in ((0, a, b), (a, b, 0), (b, 0, a))]
    longest = max(math.sqrt(dot(p, p)) for p in points)
    points = [tuple(v / longest for v in p) for p in points]
    if sides == 4:
        points = turn(face_viewer(points, points[0], points[1]), "x", -90)
        points = turn(points, "y", -azimuth(points, lambda normal: abs(normal[1]) < 0.9))
    elif sides == 8:
        points = turn(points, "y", 45)
    elif sides == 10:
        points = turn(points, "y", -azimuth(points, lambda normal: normal[1] > 0))
    elif sides in (12, 20):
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


def paint(sides, tumble):
    """Flat shaded tumbling body with bright facet edges and a one pixel outline: {(x, y): color}."""
    points = body(sides)
    for axis, degrees in tumble:
        points = turn(points, axis, degrees)
    cx = cy = SIZE / 2
    radius = RADII[sides]
    eye = EYE[sides]
    see = lambda p: (cx + p[0] * radius * (eye - 0.2) / (eye - p[2]), cy - p[1] * radius * (eye - 0.2) / (eye - p[2]))
    colors = [rgb(value) for value in MATERIALS[sides]]
    shown = []
    for on, normal in facets(points):
        if dot(normal, minus((0, 0, eye), points[on[0]])) > 0.03:
            polygon = [see(p) for p in corners_in_order(points, on, normal)]
            tone = int((dot(normal, LIGHT) + 0.35) / 1.3 * (len(colors) - 1))
            shown.append((polygon, max(0, min(len(colors) - 2, tone)), normal[2]))
    front = max(range(len(shown)), key=lambda i: shown[i][2])
    shown = [(p, min(t, 2) if i == front else t) for i, (p, t, _) in enumerate(shown)]
    owner = {}
    for y in range(SIZE):
        for x in range(SIZE):
            for index, (polygon, _) in enumerate(shown):
                if inside(polygon, x + 0.5, y + 0.5):
                    owner[(x, y)] = index
                    break
    canvas = {}
    for (x, y), index in owner.items():
        tone = shown[index][1]
        beside = [owner[p] for p in ((x + 1, y), (x, y + 1)) if owner.get(p, index) != index]
        if beside:
            tone = max([tone] + [shown[i][1] for i in beside]) + 1
        canvas[(x, y)] = colors[tone]
    for p in around(set(canvas)):
        if 0 <= p[0] < SIZE and 0 <= p[1] < SIZE:
            canvas[p] = OUTLINE
    return canvas


def upright(facets, colors, size):
    """The die at rest: flat facets with bright inner edges and a one pixel outline: {(x, y): color}."""
    owner = {}
    for y in range(size):
        for x in range(size):
            for index, (_, polygon) in enumerate(facets):
                if inside(polygon, x + 0.5, y + 0.5):
                    owner[(x, y)] = index
                    break
    canvas = {}
    for (x, y), index in owner.items():
        tone = facets[index][0]
        # The edge pixel lies on the outer side of each half, so the edges mirror each other.
        beside = [owner[p] for p in ((x + (1 if x < size / 2 else -1), y), (x, y + 1)) if owner.get(p, index) != index]
        if beside:
            tone = min(len(colors) - 1, max([tone] + [facets[i][0] for i in beside]) + 1)
        elif len(facets) == 1 and (x - 1, y) not in owner:
            tone += 1
        elif len(facets) == 1 and ((x + size // BADGE, y) not in owner or (x, y + size // BADGE) not in owner):
            tone -= 1
        canvas[(x, y)] = colors[tone]
    canvas.update({p: OUTLINE for p in around(set(canvas))})
    return canvas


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
    canvas = upright(RESTING[sides], [rgb(value) for value in (DRAINED if result == "absolute_failure" else MATERIALS[sides])], SIZE)
    if not result:
        return canvas
    whole = set(canvas)
    if result == "absolute_failure":
        crack = {p for a, b in zip(CRACK, CRACK[1:]) for p in line(a, b)}
        put(canvas, {(x + 1, y) for x, y in crack} & whole, rgb(DRAINED[4]))
        put(canvas, crack & whole, OUTLINE)
        put(canvas, set(SHARDS) - whole, RINGS[result])
        x0, y0 = MARKS[sides][0]
        ink = {(x0 + d + dx, y0 + side * d) for d in range(-4, 5) for side in (1, -1) for dx in (-1, 0, 1)}
        put(canvas, {(x + dx, y + dy) for x, y in ink for dx in (-1, 0, 1) for dy in (-1, 0, 1)}, OUTLINE)
        put(canvas, ink, rgb("F2E9D8"))
        put(canvas, {p for p in ink if p[1] > y0 + 1}, rgb("B4BCC8"))
    ring = around(whole)
    ring |= around(whole | ring)
    put(canvas, ring, RINGS[result])
    if result == "absolute_success":
        for x, y in STARS:
            put(canvas, star(x, y, 2) - whole - ring, RINGS[result])
    return canvas


def rolling(sides, frame):
    """One tumbling frame with speed marks behind it."""
    canvas = paint(sides, (D4_TUMBLES if sides == 4 else TUMBLES)[frame])
    marks = set()
    for index in range(6):
        angle = math.radians(index * 60 + 15 + frame * 15)
        x, y = round(24 + 21.5 * math.cos(angle)), round(24 + 21.5 * math.sin(angle))
        marks |= {(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)}
    put(canvas, marks - set(canvas), TRAIL)
    return canvas


def badge(sides):
    """Small die with its number of faces, for stat rows and cards."""
    colors = [rgb(value) for value in MATERIALS[sides]]
    canvas = upright(RESTING_BADGE[sides], colors, BADGE)
    x0, y0 = BADGE_NUMBERS[sides]
    text = str(sides)
    width = sum(len(DIGITS[c][0]) for c in text) + len(text) - 1
    left, top = x0 - width // 2, y0 - 3
    ink = set()
    for c in text:
        ink |= {(left + x, top + y) for y, row in enumerate(DIGITS[c]) for x, dot_ in enumerate(row) if dot_ == "#"}
        left += len(DIGITS[c][0]) + 1
    # Facet edges stop one pixel before the number.
    halo = {(x + dx, y + dy) for x, y in ink for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    put(canvas, {p for p in halo if canvas.get(p, OUTLINE) != OUTLINE}, colors[RESTING_BADGE[sides][0][0]])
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
