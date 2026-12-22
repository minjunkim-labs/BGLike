#!/usr/bin/env python3
"""Draw the 4 reaction icons shown for a moment over a unit's head (#1043, docs/design/pixel-art.md, 반응 아이콘 절).

Usage: python3 scenes/combat/art/sources/icons/draw_reaction_icons.py <output-directory>
Writes <output-directory>/<reaction id>.png for alert, shock, question and sweat, each 20x20 RGBA.

Standard library only. The PNG encoder is the one in draw_stat_icons.py. Each icon is a hand-placed pixel map drawn at
its final size (shown at 0.5 scale, 10 logical px), so nothing is resampled. alert, shock and question sit in a cream
speech bubble with its tail at the lower left; sweat is a bare drop, as drawn beside a nervous face. Every color comes
from the 32-colour unit palette (palettes/unit_palette.hex), the light is from the upper left, and every empty
4-neighbour of the shape becomes the #090B0E outline. Settings are recorded in reaction_icon_generation.json.
"""

import argparse
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_stat_icons import OUTLINE, encode_png  # noqa: E402

SIZE = 20


def hex_color(value):
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


# Unit palette colors (palettes/unit_palette.hex).
BUBBLE_LIGHT = hex_color("f2e9d8")
BUBBLE_SHADE = hex_color("e2d0a0")
ALERT_DARK = hex_color("7a3040")
ALERT_MID = hex_color("be5a64")
QUESTION_DARK = hex_color("44478e")
QUESTION_MID = hex_color("7270c8")
SWEAT_DARK = hex_color("488084")
SWEAT_MID = hex_color("6fb0a8")
SWEAT_LIGHT = hex_color("9ef0e6")

# The bubble: a 16x12 rounded box, lighter at the upper left, with a three-row tail pointing down at the head.
BUBBLE = [
    "..wwwwwwwwwwww..",
    ".wwwwwwwwwwwwwc.",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwwc",
    "wwwwwwwwwwwwwwcc",
    ".wccccccccccccc.",
    "..cccccccccccc..",
    "...ccc..........",
    "...cc...........",
    "...c............",
]

# Symbols are stamped over the bubble; 2 is the lit side, 1 the shaded side.
ALERT = [
    "................",
    "................",
    ".......21.......",
    ".......21.......",
    ".......21.......",
    ".......21.......",
    ".......21.......",
    "................",
    ".......21.......",
    ".......11.......",
]
SHOCK = [
    "................",
    "................",
    ".....21..21.....",
    ".....21..21.....",
    ".....21..21.....",
    ".....21..21.....",
    ".....21..21.....",
    "................",
    ".....21..21.....",
    ".....11..11.....",
]
QUESTION = [
    "................",
    "................",
    "......2221......",
    ".....21..21.....",
    ".........21.....",
    "........21......",
    ".......21.......",
    "................",
    ".......21.......",
    ".......11.......",
]
SWEAT = [
    "...2...",
    "...2...",
    "..322..",
    "..322..",
    ".33221.",
    ".32221.",
    "3322211",
    "3222211",
    "2222111",
    ".22111.",
    "..111..",
]

ICONS = {
    "alert": (ALERT, (ALERT_DARK, ALERT_MID)),
    "shock": (SHOCK, (ALERT_DARK, ALERT_MID)),
    "question": (QUESTION, (QUESTION_DARK, QUESTION_MID)),
    "sweat": (None, None),
}


def outlined(marks):
    """Center the shape on the canvas and put the outline on every empty 4-neighbour of it."""
    xs = [x for x, _ in marks]
    ys = [y for _, y in marks]
    dx = (SIZE - 1 - max(xs) - min(xs)) // 2
    dy = (SIZE - 1 - max(ys) - min(ys)) // 2
    pixels = {(x + dx, y + dy): color for (x, y), color in marks.items()}
    for x, y in list(pixels):
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in pixels:
                assert 0 <= nx < SIZE and 0 <= ny < SIZE, (nx, ny)
                pixels[(nx, ny)] = OUTLINE
    return pixels


def pixels_of(name):
    if name == "sweat":
        shades = {"1": SWEAT_DARK, "2": SWEAT_MID, "3": SWEAT_LIGHT}
        return outlined({(x, y): shades[mark] for y, row in enumerate(SWEAT) for x, mark in enumerate(row)
                         if mark != "."})
    symbol, (dark, mid) = ICONS[name]
    bubble = {"w": BUBBLE_LIGHT, "c": BUBBLE_SHADE}
    marks = {(x, y): bubble[mark] for y, row in enumerate(BUBBLE) for x, mark in enumerate(row) if mark != "."}
    for y, row in enumerate(symbol):
        for x, mark in enumerate(row):
            if mark != ".":
                assert (x, y) in marks, (name, x, y)
                marks[(x, y)] = mid if mark == "2" else dark
    return outlined(marks)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("output", type=Path)
    output = parser.parse_args().output
    output.mkdir(parents=True, exist_ok=True)
    for name in ICONS:
        (output / f"{name}.png").write_bytes(encode_png(pixels_of(name), SIZE, SIZE))


if __name__ == "__main__":
    main()
