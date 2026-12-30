"""Cut the dice bodies out of the generated sheets. Requires Pillow. The same sheets always give the same files.

    python3 -I scenes/combat/art/sources/dice/cut_dice_sheets.py <bodies-directory>

It writes d{4,6,8,10,12,20}.png (at rest) and d20_rolling_{0,1,2}.png: 48x48 bodies with a one pixel outline and at most
eight colors, without rings, numbers or speed marks. draw_dice.py makes the game pictures from them.

The sheets draw a die on about 33 large, slightly uneven dots. Shrinking them as they are leaves ragged edges and a front
facet too small for two digits. So each die gets a silhouette laid out on the pixel grid (SHAPES), and the sheet is read
along a stretch (ACROSS, DOWN) that moves the drawn facet edges to where the game needs them.
"""

from pathlib import Path
import math
import sys

from PIL import Image

HERE = Path(__file__).resolve().parent
SIZE = 48
OUTLINE = (9, 11, 14)
# The colors of each die, the facet seam first and then dark to light. draw_dice.py uses the same ones.
COLORS = {
    4: ("5E3326", "874C34", "B56F48", "C17B50", "D59263", "E5AA76", "F8CE9B", "FDE8C2"),
    6: ("323D54", "465572", "61738B", "7E8FA5", "9EAABF", "B5C1CF", "D0D9E1", "F5F7F7"),
    8: ("145B5C", "2B8B89", "42A2A1", "6DC9C8", "84DFDB", "9DE9E5", "B8F4F0", "EAFCFB"),
    10: ("162676", "3145AF", "4D66D2", "7EA0F8", "90AFFA", "A1BCFA", "B8CFFB", "F1F6FD"),
    12: ("461F7C", "6C35AE", "9651D7", "B26CEB", "C688F3", "D696FB", "E5B3FB", "F8E3FC"),
    20: ("5E3A18", "996627", "C88F34", "DDA740", "F0C158", "FBD67B", "FCE296", "FDF9E1"),
}
# The tumbling sheet has soft patches between these neighbors, so it uses fewer colors.
ROLLING_COLORS = tuple(COLORS[20][i] for i in (0, 1, 2, 3, 5, 7))
# Corners of the body on the 48 pixel grid, without the outline. All but the cube are the same on the left and on the right.
# The front facet is laid out so that its middle is the middle of the whole die: the number stands there (draw_dice.py, MARKS).
SHAPES = {
    4: ((24, 4), (45.1, 41), (2.9, 41)),
    6: ((5, 8), (8, 5), (43, 5), (43, 40), (40, 43), (5, 43)),
    8: ((24, 3.5), (44.6, 33.5), (24, 45), (3.4, 33.5)),
    10: ((24, 3), (43.6, 23), (43.6, 25), (24, 45), (4.4, 25), (4.4, 23)),
    12: tuple((24 + 20.7 * math.sin(math.tau * i / 10), 24.5 - 20.7 * math.cos(math.tau * i / 10)) for i in range(10)),
    20: ((24, 3), (43, 12.5), (43, 35), (24, 45), (5, 35), (5, 12.5)),
}
# (grid, sheet) pairs. Between two pairs the sheet is read evenly.
ACROSS = {
    4: ((2.5, 102), (24, 284), (45.5, 468)), 6: ((5, 600), (40, 876), (43, 920)), 8: ((3, 1074), (45, 1420)),
    10: ((4, 113), (10, 166), (38, 384), (44, 437)), 12: ((3, 580), (45, 944)), 20: ((5, 1075), (7, 1113), (41, 1385), (43, 1418)),
}
DOWN = {
    4: ((4, 82), (41, 417)), 6: ((5, 86), (8.5, 137), (43, 417)), 8: ((3, 60), (33.5, 266), (36, 298), (45, 444)),
    10: ((3, 546), (24, 742), (37.5, 862), (45, 960)), 12: ((3, 551), (46, 945)), 20: ((3, 552), (4.5, 592), (34.5, 827), (45, 956)),
}
# Cells of the tumbling sheet, 768x512 each. Its first cell is almost the die at rest, so the game does not use it.
ROLLING_CELLS = ((768, 0), (0, 512), (768, 512))
ROLLING_SCALE = 10


def is_background(color):
    r, g, b = color
    return r > 150 and b > 120 and g < 60  # The amethyst of the d12 is close to it, with a green of 70 or more.


def inside(polygon, x, y):
    result = False
    for index, (x1, y1) in enumerate(polygon):
        x2, y2 = polygon[(index + 1) % len(polygon)]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            result = not result
    return result


def at(pairs, value):
    """The place on the sheet for a place on the grid."""
    value = min(max(value, pairs[0][0]), pairs[-1][0])
    for (a, start), (b, end) in zip(pairs, pairs[1:]):
        if value <= b:
            return int(start + (end - start) * (value - a) / (b - a))
    raise AssertionError(value)


def around(mask):
    return {(x + dx, y + dy) for x, y in mask for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - mask


def settle(body, least, times):
    """Give a pixel with fewer than least neighbors of its own color the color most of its neighbors have: no speck stays."""
    def near(p):
        return [body[q] for dx in (-1, 0, 1) for dy in (-1, 0, 1) if (dx or dy) and (q := (p[0] + dx, p[1] + dy)) in body]
    for _ in range(times):
        body = {p: color if near(p).count(color) >= least else max(sorted(set(near(p))), key=near(p).count) for p, color in body.items()}
    return body


def cut(sheet, shape, across, down, colors, inset=0.0, settled=(1, 1)):
    """{(x, y): color} of one body. Pixels closer to the rim than inset are read from further inside the sheet's drawing."""
    colors = [tuple(bytes.fromhex(value)) for value in colors]

    def read(x, y):
        sx, sy = at(across, x), at(down, y)
        color = sorted((sheet.getpixel((sx + dx, sy + dy)) for dx in (-2, 0, 2) for dy in (-2, 0, 2)), key=sum)[4]
        if is_background(color) or sum(color) < 95:  # The sheet's own black outline and seams.
            return None
        return min(colors, key=lambda c: sum((a - b) ** 2 for a, b in zip(c, color)))

    body = {}
    for y in range(SIZE):
        for x in range(SIZE):
            px, py = x + 0.5, y + 0.5
            if not inside(shape, px, py):
                continue
            away = math.hypot(SIZE / 2 - px, SIZE / 2 - py) or 1.0
            step = ((SIZE / 2 - px) / away, (SIZE / 2 - py) / away)
            if inset and not inside(shape, px - step[0] * inset, py - step[1] * inset):
                px, py = px + step[0] * inset, py + step[1] * inset
            color = read(px, py)
            if color is None and not all(inside(shape, x + 0.5 + dx, y + 0.5 + dy) for dx, dy in ((4, 0), (-4, 0), (0, 4), (0, -4))):
                for _ in range(12):
                    px, py = px + step[0] * 0.7, py + step[1] * 0.7
                    color = read(px, py)
                    if color:
                        break
            body[(x, y)] = color or colors[0]
    body = settle(body, *settled)
    body.update({p: OUTLINE for p in around(set(body))})
    return body


def hull(points):
    def half(ordered):
        chain = []
        for p in ordered:
            while len(chain) > 1 and ((chain[-1][0] - chain[-2][0]) * (p[1] - chain[-2][1])
                                      <= (chain[-1][1] - chain[-2][1]) * (p[0] - chain[-2][0])):
                chain.pop()
            chain.append(p)
        return chain[:-1]
    points = sorted(points)
    return half(points) + half(points[::-1])


def cut_rolling(sheet, cell):
    """One tumbling d20. Its silhouette is the hull of the drawing inside the sheet's own outline."""
    left, top = cell
    drawn = []
    for y in range(top, top + 512, 3):
        for x in range(left, left + 768, 3):
            color = sheet.getpixel((x, y))
            if sum(color) > 130 and not is_background(color):
                drawn.append((x, y))
    corners = hull(drawn)
    middle = [(min(p[i] for p in corners) + max(p[i] for p in corners)) / 2 for i in (0, 1)]
    shape = [tuple(24 + (p[i] - middle[i]) / ROLLING_SCALE for i in (0, 1)) for p in corners]
    across, down = (((0, middle[i] - 24 * ROLLING_SCALE), (48, middle[i] + 24 * ROLLING_SCALE)) for i in (0, 1))
    return cut(sheet, shape, across, down, ROLLING_COLORS, 0.7, (2, 3))


def main(argv):
    if len(argv) != 2:
        print("usage: cut_dice_sheets.py <bodies-directory>", file=sys.stderr)
        return 2
    output = Path(argv[1])
    output.mkdir(parents=True, exist_ok=True)
    rest = Image.open(HERE / "sheets/dice_rest.png").convert("RGB")
    roll = Image.open(HERE / "sheets/d20_roll.png").convert("RGB")
    bodies = {f"d{sides}": cut(rest, SHAPES[sides], ACROSS[sides], DOWN[sides], COLORS[sides]) for sides in COLORS}
    bodies |= {f"d20_rolling_{index}": cut_rolling(roll, cell) for index, cell in enumerate(ROLLING_CELLS)}
    for name, body in bodies.items():
        image = Image.new("RGBA", (SIZE, SIZE))
        for p, color in body.items():
            image.putpixel(p, color + (255,))
        image.save(output / f"{name}.png")
        print(output / f"{name}.png")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
