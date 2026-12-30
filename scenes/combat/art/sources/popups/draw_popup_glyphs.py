#!/usr/bin/env python3
"""Draw the numbers and words that pop up over units as RGBA glyph sheets (docs/design/pixel-art.md, 팝업 숫자와 글자 절).

Usage: python3 scenes/combat/art/sources/popups/draw_popup_glyphs.py <output-directory>
Writes numbers_large.png, numbers.png, numbers_small.png, letters.png (one glyph per column, one colour style per row) and
burst.png (the star behind a big hit, one frame per column), and glyphs.json, the cell sizes, glyph widths and frame count that CombatPopup reads.

Standard library only: strokes are placed by code, no font, no generative model, no input image. Shown at 0.5 scale like
the unit sprites. Settings are recorded in popup_glyph_generation.json.
"""

import argparse
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "icons"))
from draw_stat_icons import encode_png  # noqa: E402

OUTLINE = (9, 11, 14)
CREAM, YELLOW, GOLD, RED = "f2e9d8", "ffe59a", "e5a952", "ef4444"
NUMBERS = "0123456789+-"
LETTERS = "빗나감회피저항낙사ABCDEFGHIJKLMNOPQRSTUVWXYZ"

# Colour bands from the top: (colour, fraction of the height where the band ends). The last item is the lit upper edge.
STYLES = {
    "damage": ([(CREAM, 0.5), (YELLOW, 0.75), (GOLD, 1)], None),
    "big": ([(YELLOW, 0.4), (GOLD, 0.62), (RED, 1)], CREAM),
    "heal": ([("b2f0ae", 0.45), ("70c76d", 1)], CREAM),
    "poison": ([(CREAM, 0.6), ("9a72aa", 1)], None),
    "burn": ([(YELLOW, 0.45), (GOLD, 0.7), ("be5a64", 1)], None),
    "plain": ([(CREAM, 0.6), ("b4bcc8", 1)], None),
    "miss": ([("b4bcc8", 0.55), ("7f8a9c", 1)], CREAM),
    "dodge": ([("9ef0e6", 0.55), ("6fb0a8", 1)], CREAM),
    "resist": ([("e2d0a0", 0.55), ("968c79", 1)], CREAM),
    "fall": ([(YELLOW, 0.4), (RED, 1)], CREAM),
}
# Sheet: digit width, height, vertical stroke, horizontal stroke, rows.
NUMBER_SHEETS = {
    "numbers_large": (14, 21, 4, 4, ["big"]),
    "numbers": (10, 15, 3, 3, ["damage", "heal"]),
    "numbers_small": (8, 11, 2, 2, ["poison", "burn", "plain"]),
}
LETTER_ROWS = ["miss", "dodge", "resist", "fall"]
LETTER_HEIGHT = 15
LETTER_WIDTH = 15
# 1px outline on both sides, 1px shadow below, and an empty 1px gutter so a scaled glyph never picks up its neighbour.
OUTLINE_SIZE, SHADOW, GUTTER = 1, 1, 1

BURST_SIZE = (64, 48)
BURST_FRAMES = [(16, 9), (26, 13), (29, 12), (30, 8), (30, 4)]  # outer and inner radius
BURST_LENGTHS = (0.62, 0.79, 0.94, 0.74, 0.96, 0.66, 0.81)


def rgb(text):
    return tuple(bytes.fromhex(text))


def rect(shape, left, top, right, bottom):
    shape.update((x, y) for y in range(top, bottom) for x in range(left, right))


def slope(shape, x0, y0, x1, y1, width=2):
    """A stroke that is `width` px wide on every row from (x0, y0) to (x1, y1)."""
    for y in range(y0, y1 + 1):
        x = round(x0 + (x1 - x0) * (y - y0) / max(1, y1 - y0))
        rect(shape, x, y, x + width, y + 1)


def number(char, width, height, stem, bar):
    """One digit, plus or minus in a width x height box, with the corners of the outer strokes cut."""
    shape, cuts = set(), []
    middle, right = (height - bar) // 2, width - stem

    def stroke(*names):
        boxes = {"top": (0, 0, width, bar), "middle": (0, middle, width, middle + bar), "bottom": (0, height - bar, width, height),
                 "upper_left": (0, 0, stem, middle + bar), "upper_right": (right, 0, width, middle + bar),
                 "lower_left": (0, middle, stem, height), "lower_right": (right, middle, width, height)}
        for name in names:
            rect(shape, *boxes[name])

    corner = {"top_left": (0, 0, 1, 1), "top_right": (width - 1, 0, -1, 1),
              "bottom_left": (0, height - 1, 1, -1), "bottom_right": (width - 1, height - 1, -1, -1)}
    if char in "038":
        stroke("top", "bottom", "upper_right", "lower_right")
        cuts = list(corner.values())
        if char != "3":
            stroke("upper_left", "lower_left")
        if char == "3":
            rect(shape, stem - 1, middle, width, middle + bar)
            rect(shape, 0, 0, stem, bar + 1)
            rect(shape, 0, height - bar - 1, stem, height)
        if char == "8":
            stroke("middle")
            shape.discard((0, middle + bar // 2))
        if char != "0":
            shape.discard((width - 1, middle + bar // 2))
    elif char == "1":
        x = (width - stem) // 2 + (1 if width % 2 == 0 else 0)
        rect(shape, x, 0, x + stem, height)
        rect(shape, 1, height - bar, width - 1, height)
        for step in range(stem):
            rect(shape, x - 1 - step, 1 + step, x, 1 + step + bar)
    elif char == "2":
        stroke("top", "upper_right", "bottom")
        rect(shape, 0, 0, stem, bar + max(1, stem // 2) + 1)
        for y in range(middle + bar, height - bar):
            x = round(right * (1 - (y - middle - bar + 1) / (height - 2 * bar - middle + 0.01)))
            rect(shape, x, y, x + stem + 1, y + 1)
        shape.discard((width - 1, middle + bar - 1))
        cuts = [corner["top_left"], corner["top_right"]]
    elif char == "4":
        crossbar = height - height // 3 - bar + 1
        rect(shape, right - 1, 0, width - 1, height)
        rect(shape, 0, crossbar, width, crossbar + bar)
        for y in range(crossbar + 1):
            x = round((right - 2) * (1 - y / crossbar))
            rect(shape, x, y, x + stem, y + 1)
    elif char == "5":
        stroke("top", "upper_left", "middle", "lower_right", "bottom")
        rect(shape, 0, height - bar - 1, stem, height)
        cuts = [(width - 1, middle, -1, 1), corner["bottom_left"], corner["bottom_right"]]
    elif char == "6":
        stroke("top", "upper_left", "lower_left", "middle", "lower_right", "bottom")
        cuts = [*corner.values(), (width - 1, middle, -1, 1)]
    elif char == "7":
        stroke("top")
        rect(shape, 0, 0, stem, bar + 1)
        for y in range(bar, height):
            x = round(right - (right - 1) * 0.62 * (y - bar) / (height - bar - 1))
            rect(shape, x, y, x + stem, y + 1)
    elif char == "9":
        stroke("top", "upper_left", "middle", "upper_right", "lower_right", "bottom")
        cuts = [*corner.values(), (0, middle + bar - 1, 1, -1)]
    else:
        arm = width - 2
        top = height // 2 - bar // 2
        rect(shape, 1, top, 1 + arm, top + bar)
        if char == "+":
            x = 1 + (arm - stem) // 2
            rect(shape, x, height // 2 - arm // 2, x + stem, height // 2 - arm // 2 + arm)
    size = max(1, stem // 2)
    for x, y, step_x, step_y in cuts:
        for i in range(size):
            for j in range(size - i):
                shape.discard((x + step_x * i, y + step_y * j))
    return shape


# Rectangles (left, top, right, bottom) of the Hangul syllables and Latin capitals; "/" entries are slopes.
RECTS = {
    "빗": [(1, 0, 3, 8), (6, 0, 8, 8), (1, 3, 8, 5), (1, 7, 8, 9), (11, 0, 13, 9), (6, 9, 8, 11), "/", (6, 9, 1, 14), (7, 10, 11, 14)],
    "나": [(1, 1, 3, 12), (1, 11, 8, 13), (10, 0, 12, 15), (12, 6, 15, 8)],
    "감": [(1, 0, 8, 2), (6, 0, 8, 4), (10, 0, 12, 9), (12, 3, 15, 5), (2, 10, 12, 12), (2, 13, 12, 15), (2, 10, 4, 15),
          (10, 10, 12, 15), "/", (6, 3, 2, 8)],
    "회": [(4, 0, 7, 2), (1, 3, 10, 5), (2, 6, 9, 8), (2, 9, 9, 11), (2, 6, 4, 11), (7, 6, 9, 11), (5, 10, 7, 13), (0, 13, 11, 15),
          (12, 0, 14, 15)],
    "피": [(0, 2, 10, 4), (2, 4, 4, 11), (6, 4, 8, 11), (0, 11, 10, 13), (12, 0, 14, 15)],
    "저": [(0, 1, 9, 3), (12, 0, 14, 15), (9, 5, 12, 7), "/", (4, 3, 0, 13), (4, 5, 8, 13)],
    "항": [(3, 0, 6, 1), (0, 2, 9, 4), (2, 5, 7, 6), (2, 8, 7, 9), (1, 6, 3, 8), (6, 6, 8, 8), (10, 0, 12, 9), (12, 3, 15, 5),
          (4, 10, 11, 12), (4, 13, 11, 15), (3, 11, 5, 14), (10, 11, 12, 14)],
    "낙": [(1, 0, 3, 8), (1, 7, 8, 9), (10, 0, 12, 9), (12, 3, 15, 5), (2, 10, 12, 12), (10, 10, 12, 15)],
    "사": [(4, 1, 6, 5), (10, 0, 12, 15), (12, 6, 15, 8), "/", (4, 4, 0, 13), (4, 5, 8, 13)],
}
# Capitals are 8 px wide (I, M and W differ) and 13 px tall, standing on the same bottom line as the Hangul syllables.
CAPITALS = {
    "A": [(1, 2, 7, 4), (0, 3, 2, 15), (6, 3, 8, 15), (0, 9, 8, 11)],
    "B": [(0, 2, 7, 4), (0, 2, 2, 15), (0, 13, 7, 15), (0, 7, 7, 9), (6, 3, 8, 7), (6, 9, 8, 14)],
    "C": [(1, 2, 7, 4), (0, 3, 2, 14), (1, 13, 7, 15), (6, 3, 8, 6), (6, 11, 8, 14)],
    "D": [(0, 2, 7, 4), (0, 2, 2, 15), (0, 13, 7, 15), (6, 3, 8, 14)],
    "E": [(0, 2, 8, 4), (0, 2, 2, 15), (0, 7, 7, 9), (0, 13, 8, 15)],
    "F": [(0, 2, 8, 4), (0, 2, 2, 15), (0, 7, 7, 9)],
    "G": [(1, 2, 7, 4), (0, 3, 2, 14), (1, 13, 7, 15), (6, 3, 8, 6), (6, 8, 8, 14), (4, 8, 8, 10)],
    "H": [(0, 2, 2, 15), (6, 2, 8, 15), (0, 7, 8, 9)],
    "I": [(0, 2, 6, 4), (2, 2, 4, 15), (0, 13, 6, 15)],
    "J": [(6, 2, 8, 14), (1, 13, 7, 15), (0, 11, 2, 14)],
    "K": [(0, 2, 2, 15), (2, 7, 4, 9), "/", (6, 2, 3, 8), (3, 8, 6, 14)],
    "L": [(0, 2, 2, 15), (0, 13, 8, 15)],
    "M": [(0, 2, 2, 15), (8, 2, 10, 15), (4, 6, 6, 9), "/", (1, 3, 4, 7), (7, 3, 4, 7)],
    "N": [(0, 2, 2, 15), (6, 2, 8, 15), "/", (1, 4, 5, 12)],
    "O": [(1, 2, 7, 4), (0, 3, 2, 14), (6, 3, 8, 14), (1, 13, 7, 15)],
    "P": [(0, 2, 7, 4), (0, 2, 2, 15), (6, 3, 8, 9), (0, 8, 7, 10)],
    "Q": [(1, 2, 7, 4), (0, 3, 2, 14), (6, 3, 8, 14), (1, 13, 8, 15), (4, 10, 6, 13)],
    "R": [(0, 2, 7, 4), (0, 2, 2, 15), (6, 3, 8, 8), (0, 7, 7, 9), "/", (4, 9, 6, 14)],
    "S": [(1, 2, 7, 4), (0, 3, 2, 8), (1, 7, 7, 9), (6, 8, 8, 14), (1, 13, 7, 15), (6, 3, 8, 5), (0, 12, 2, 14)],
    "T": [(0, 2, 8, 4), (3, 2, 5, 15)],
    "U": [(0, 2, 2, 14), (6, 2, 8, 14), (1, 13, 7, 15)],
    "V": [(0, 2, 2, 8), (6, 2, 8, 8), "/", (0, 8, 3, 14), (6, 8, 3, 14)],
    "W": [(0, 2, 2, 14), (8, 2, 10, 14), (4, 6, 6, 13), (1, 13, 9, 15)],
    "X": ["/", (0, 2, 6, 14), (6, 2, 0, 14)],
    "Y": [(3, 8, 5, 15), "/", (0, 2, 3, 8), (6, 2, 3, 8)],
    "Z": [(0, 2, 8, 4), (0, 13, 8, 15), "/", (6, 4, 0, 13)],
}


def letter(char):
    shape, is_slope = set(), False
    for entry in {**RECTS, **CAPITALS}[char]:
        if entry == "/":
            is_slope = True
        elif is_slope:
            slope(shape, *entry)
        else:
            rect(shape, *entry)
    return shape


def tight(shape):
    """Move the glyph to the left edge and return it with its width."""
    left = min(x for x, _ in shape)
    moved = {(x - left, y) for x, y in shape}
    return moved, max(x for x, _ in moved) + 1


def paint(pixels, shape, height, style, left, top):
    """Outline, shadow and colour bands of one glyph; (left, top) is the corner of its outlined box."""
    bands, lit = STYLES[style]
    outline = {(x + dx, y + dy) for x, y in shape for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    outline |= {(x, y + SHADOW) for x, y in outline}
    for x, y in outline:
        pixels[(left + x + OUTLINE_SIZE, top + y + OUTLINE_SIZE)] = (*OUTLINE, 255)
    for x, y in shape:
        color = next(color for color, end in bands if (y + 0.5) / height <= end)
        if lit and (x, y - 1) not in shape and y < height * 0.5:
            color = lit
        pixels[(left + x + OUTLINE_SIZE, top + y + OUTLINE_SIZE)] = (*rgb(color), 255)


def cell_size(width, height):
    return width + 2 * OUTLINE_SIZE + GUTTER, height + 2 * OUTLINE_SIZE + SHADOW + GUTTER


def sheet(glyphs, width, height, rows):
    """Pixels, size and drawn glyph widths (outline included) of one sheet."""
    cell = cell_size(width, height)
    pixels, widths = {}, []
    for column, shape in enumerate(glyphs):
        moved, glyph_width = tight(shape)
        widths.append(glyph_width + 2 * OUTLINE_SIZE)
        for row, style in enumerate(rows):
            paint(pixels, moved, height, style, column * cell[0], row * cell[1])
    return pixels, (cell[0] * len(glyphs), cell[1] * len(rows)), widths


def polygon(points):
    """Pixels whose centre is inside the polygon (even-odd rule)."""
    inside = set()
    for y in range(BURST_SIZE[1]):
        for x in range(BURST_SIZE[0]):
            crossings = 0
            for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
                if (y0 > y + 0.5) != (y1 > y + 0.5) and x + 0.5 < (x1 - x0) * (y + 0.5 - y0) / (y1 - y0) + x0:
                    crossings += 1
            if crossings % 2:
                inside.add((x, y))
    return inside


def burst(frame):
    """A seven-pointed star that opens, then hollows out from the middle."""
    outer, inner = BURST_FRAMES[frame]
    center = (BURST_SIZE[0] / 2, BURST_SIZE[1] / 2)
    pixels = {}

    def star(outer_scale, inner_scale, color):
        points = []
        for index in range(14):
            angle = 0.2 + index * math.pi / 7
            radius = outer * outer_scale * BURST_LENGTHS[index // 2] * 1.18 if index % 2 == 0 else inner * inner_scale
            points.append((center[0] + math.cos(angle) * radius, center[1] + math.sin(angle) * radius * 0.72))
        pixels.update({at: (*color, 255) for at in polygon(points)})

    if frame < 3:
        star(1.12, 1.2, OUTLINE)
    star(1, 1, rgb("7a3040"))
    if frame < 2:
        star(0.8, 0.8, rgb(RED))
    if frame == 2:
        star(0.7, 0.7, rgb("be5a64"))
    if frame >= 3:
        hole = 17 if frame == 3 else 23
        pixels = {(x, y): color for (x, y), color in pixels.items()
                  if math.hypot(x + 0.5 - center[0], (y + 0.5 - center[1]) / 0.72) >= hole}
    return pixels


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.mkdir(parents=True, exist_ok=True)
    sheets = {name: (NUMBERS, [number(char, width, height, stem, bar) for char in NUMBERS], width, height, rows)
              for name, (width, height, stem, bar, rows) in NUMBER_SHEETS.items()}
    sheets["letters"] = (LETTERS, [letter(char) for char in LETTERS], LETTER_WIDTH, LETTER_HEIGHT, LETTER_ROWS)
    table = {}
    for name, (chars, glyphs, width, height, rows) in sheets.items():
        pixels, size, widths = sheet(glyphs, width, height, rows)
        (args.destination / f"{name}.png").write_bytes(encode_png(pixels, *size))
        table[name] = {"cell": list(cell_size(width, height)), "rows": rows, "chars": chars, "widths": widths}
        print(json.dumps({"sheet": name, "canvas": size}))
    lines = [f"    {json.dumps(name)}: {json.dumps(entry, ensure_ascii=False)}" for name, entry in table.items()]
    star = json.dumps({"cell": list(BURST_SIZE), "frames": len(BURST_FRAMES)})
    (args.destination / "glyphs.json").write_text(
        '{\n  "sheets": {\n' + ",\n".join(lines) + '\n  },\n  "burst": ' + star + "\n}\n", encoding="utf-8")
    pixels = {(x + frame * BURST_SIZE[0], y): color for frame in range(len(BURST_FRAMES)) for (x, y), color in burst(frame).items()}
    size = (BURST_SIZE[0] * len(BURST_FRAMES), BURST_SIZE[1])
    (args.destination / "burst.png").write_bytes(encode_png(pixels, *size))
    print(json.dumps({"sheet": "burst", "canvas": size}))


if __name__ == "__main__":
    main()
