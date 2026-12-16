#!/usr/bin/env python3
"""Draw the 8 buff/debuff status icons as 16x16 RGBA PNGs (#963, docs/design/pixel-art.md, 상태 아이콘 절).

Usage: python3 scenes/combat/art/sources/icons/draw_status_icons.py <output-directory>
Writes <output-directory>/<status id>.png for stun, fallen, burn, poison, distracted, stealth, shield, battle_cry.

Standard library only. The PNG encoder is the one in draw_stat_icons.py. Each icon is a hand-placed 16x16 pixel map
drawn at its final size (shown at 0.5 scale, 8 logical px), so nothing is resampled. Shades are light (3), mid (2) and
dark (1) with the light from the upper left; every empty 4-neighbour of the shape becomes the #090B0E outline.
Palettes are reused from draw_skill_effects.py (status effects), draw_stat_icons.py and the former ability icon colors.
Settings are recorded in status_icon_generation.json.
"""

import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_stat_icons import AC_SKY, ATK_AMBER, OUTLINE, encode_png  # noqa: E402

SIZE = 16

# (dark, mid, light) per icon. The effect colors are the values in draw_skill_effects.py, so an icon matches the
# effect that plays when the status lands.
STUN = ((229, 169, 82), (245, 205, 140), (242, 233, 216))       # effect BRASS, LIGHT, WHITE
BURN = ((174, 76, 46), (200, 110, 66), (245, 205, 140))         # effect RED, RED_LIGHT, LIGHT
POISON = ((60, 128, 72), (112, 199, 109), (176, 230, 150))      # effect GREEN_DARK, GREEN, GREEN_LIGHT
FALLEN = ((133, 115, 108), (197, 178, 159), (242, 233, 216))    # effect STEEL_MID, STEEL, WHITE
# The ability icon colors before the shared unit palette; kept so the status icons do not change.
WILL = ((86, 48, 174), (139, 92, 246), (200, 172, 255))          # #8B5CF6
INTELLIGENCE = ((8, 112, 138), (6, 182, 212), (122, 236, 250))   # #06B6D4

# Harmful statuses first, in the order the game shows them (CombatUnit.STATUS_ICON_ORDER).
ICONS = {
    "stun": (STUN, [  # five-point star
        "................",
        ".......3........",
        "......332.......",
        "......322.......",
        ".....33221......",
        "3333332222222...",
        ".33332222221....",
        "..333222221.....",
        "...3322221......",
        "...3222221......",
        "..332221221.....",
        "..3221...121....",
        ".321.......21...",
        ".1...........1..",
        "................",
        "................",
    ]),
    "fallen": (FALLEN, [  # arrow pointing down
        "................",
        ".....3322.......",
        ".....3221.......",
        ".....3221.......",
        ".....3221.......",
        ".....3221.......",
        ".....3221.......",
        ".3333322222221..",
        "..33322222221...",
        "...332222221....",
        "....3222221.....",
        ".....32221......",
        "......321.......",
        ".......1........",
        "................",
        "................",
    ]),
    "burn": (BURN, [  # flame
        "........3.......",
        ".......32.......",
        ".......321......",
        "......3221......",
        "....3.32221.....",
        "...33322221.2...",
        "...3222322211...",
        "..32223332221...",
        "..32233333221...",
        "..32233333221...",
        "..32223332221...",
        "..3222232222....",
        "...32222221.....",
        "....122221......",
        "................",
        "................",
    ]),
    "poison": (POISON, [  # droplet
        ".......3........",
        ".......3........",
        "......332.......",
        "......322.......",
        ".....33221......",
        ".....32221......",
        "....3322221.....",
        "...333222221....",
        "...332222221....",
        "..3332222222....",
        "..3322222221....",
        "..3222222221....",
        "...32222221.....",
        "....122221......",
        "................",
        "................",
    ]),
    "distracted": (WILL, [  # spiral
        "................",
        "....33333.......",
        "...3.....2......",
        "..3.......2.....",
        "..3..3332..2....",
        ".3..3....2..2...",
        ".3..3.32..2.2...",
        ".3..3.3.2.1.1...",
        ".3..3..21.1.1...",
        ".2...2...1..1...",
        "..2...111..1....",
        "..2.......1.....",
        "...2.....1......",
        "....11111.......",
        "................",
        "................",
    ]),
    "stealth": (INTELLIGENCE, [  # eye crossed out
        "................",
        "..............3.",
        ".............3..",
        "............3...",
        ".....33333.3....",
        "...3333333.22...",
        "..3222112.2221..",
        ".3222111.222221.",
        "..22221.122221..",
        "...222.222221...",
        "......11111.....",
        "....3...........",
        "...3............",
        "..3.............",
        ".3..............",
        "................",
    ]),
    "shield": (AC_SKY, [  # heater shield with a ridge
        "................",
        ".33333332222....",
        ".33333332222....",
        ".33333332221....",
        ".33333332221....",
        ".33333332221....",
        ".22222222221....",
        ".33333332221....",
        "..3333332221....",
        "..3333332221....",
        "...333332221....",
        "....33332221....",
        ".....333221.....",
        "......3321......",
        ".......31.......",
        "................",
    ]),
    "battle_cry": (ATK_AMBER, [  # two chevrons pointing up
        "................",
        ".......3........",
        "......3322......",
        ".....332221.....",
        "....33222221....",
        "...3322..2221...",
        "..332......221..",
        ".......3........",
        "......3322......",
        ".....332221.....",
        "....33222221....",
        "...3322..2221...",
        "..332......221..",
        "................",
        "................",
        "................",
    ]),
}


def pixels_of(palette, rows):
    """Paint the map, then put the outline on every empty 4-neighbour of the shape."""
    assert len(rows) == SIZE and all(len(row) == SIZE for row in rows), rows
    shades = {"1": palette[0], "2": palette[1], "3": palette[2]}
    marks = {(x, y): mark for y, row in enumerate(rows) for x, mark in enumerate(row) if mark != "."}
    # Center the shape on the canvas so the maps can be drawn against the top-left corner.
    xs = [x for x, _ in marks]
    ys = [y for _, y in marks]
    dx = (SIZE - 1 - max(xs) - min(xs)) // 2
    dy = (SIZE - 1 - max(ys) - min(ys)) // 2
    pixels = {(x + dx, y + dy): shades[mark] for (x, y), mark in marks.items()}
    for x, y in list(pixels):
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in pixels:
                assert 0 <= nx < SIZE and 0 <= ny < SIZE, (rows, nx, ny)
                pixels[(nx, ny)] = OUTLINE
    return pixels


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.mkdir(parents=True, exist_ok=True)
    for name, (palette, rows) in ICONS.items():
        pixels = pixels_of(palette, rows)
        (args.destination / f"{name}.png").write_bytes(encode_png(pixels, SIZE, SIZE))
        print(json.dumps({"icon": name, "canvas": [SIZE, SIZE], "pixels": len(pixels)}))


if __name__ == "__main__":
    main()
