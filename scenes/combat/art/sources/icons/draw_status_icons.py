#!/usr/bin/env python3
"""Draw the buff/debuff status icons as 16x16 RGBA PNGs (#963, docs/design/pixel-art.md, 상태 아이콘 절).

Usage: python3 scenes/combat/art/sources/icons/draw_status_icons.py <output-directory>
Writes <output-directory>/<status id>.png for every id in ICONS (shown over units) and PANEL_ICONS (only in the unit card).

Standard library only. The PNG encoder is the one in draw_stat_icons.py. Each icon is a hand-placed 16x16 pixel map
drawn at its final size (8 logical px over units, 16 in the unit card), so nothing is resampled. Shades are glint (4), light (3), mid (2) and
dark (1) with the light from the upper left; every empty 4-neighbour of the shape becomes the #090B0E outline.
Colours are 32-colour unit palette ramps; poison and shield keep the UI green and sky of the hp and ac icons (#1040).
Settings are recorded in status_icon_generation.json.
"""

import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_stat_icons import AC_SKY, HEAL_GREEN, OUTLINE, encode_png  # noqa: E402

SIZE = 16

# (dark, mid, light, glint) per icon. The ramps are unit palette colours (palettes/unit_palette.hex), the same ones
# the skill and stat icons use for that material. Poison keeps the UI
# green of the hp stat icon and the shield the UI sky of the ac stat icon, as the water does.
GOLD = ((160, 106, 48), (229, 169, 82), (255, 229, 154), (242, 233, 216))      # A06A30 E5A952 FFE59A F2E9D8
STEEL = ((82, 94, 117), (127, 138, 156), (180, 188, 200), (242, 233, 216))     # 525E75 7F8A9C B4BCC8 F2E9D8
FLAME = ((122, 48, 64), (190, 90, 100), (229, 169, 82), (255, 229, 154))       # 7A3040 BE5A64 E5A952 FFE59A
VENOM = (*HEAL_GREEN, (242, 233, 216))                                         # the hp stat icon
VIOLET = ((68, 71, 142), (114, 112, 200), (180, 188, 200), (242, 233, 216))    # 44478E 7270C8 B4BCC8 F2E9D8
TEAL = ((72, 128, 132), (111, 176, 168), (158, 240, 230), (242, 233, 216))     # 488084 6FB0A8 9EF0E6 F2E9D8
SHIELD = (*AC_SKY, (180, 188, 200))                                            # the ac stat icon, steel rim

STONE = ((104, 94, 98), (150, 140, 121), (226, 208, 160), (242, 233, 216))     # 685E62 968C79 E2D0A0 F2E9D8
SAND = ((138, 92, 56), (200, 142, 106), (226, 208, 160), (242, 233, 216))      # 8A5C38 C88E6A E2D0A0 F2E9D8
LEATHER = ((74, 46, 38), (138, 92, 56), (176, 120, 72), (242, 233, 216))       # 4A2E26 8A5C38 B07848 F2E9D8

# Harmful statuses first, in the order the game shows them (CombatUnit.STATUS_ICON_ORDER).
ICONS = {
    "stun": (GOLD, [  # five-point star
        "......3.......",
        "......32......",
        ".....3322.....",
        ".....3222.....",
        "33333422222221",
        ".334422222211.",
        "..3422222211..",
        "...32222221...",
        "...32222221...",
        "..3222222221..",
        "..32221122221.",
        ".3221....1221.",
        ".21........11.",
    ]),
    "fallen": (STEEL, [  # heavy arrow pointing down
        "....333332....",
        "....342221....",
        "....342221....",
        "....342221....",
        "....342221....",
        "....342221....",
        "33333422221111",
        ".334222222211.",
        "..3422222211..",
        "...34222211...",
        "....342211....",
        ".....3211.....",
        "......21......",
    ]),
    "concentration": (STONE, [  # focus frame around a lit point
        "4444......3333",
        "4333......2222",
        "43..........22",
        "43..........22",
        "......44......",
        ".....4433.....",
        "....443332....",
        "....433322....",
        ".....3322.....",
        "......22......",
        "33..........21",
        "33..........21",
        "3222......2221",
        "2222......1111",
    ]),
    "overload": (GOLD, [  # lightning bolt
        "......3333....",
        ".....3332.....",
        "....3332......",
        "...3332.......",
        "..33333333....",
        "..3332222.....",
        ".....322......",
        "....322.......",
        "....32........",
        "...32.........",
        "...2..........",
    ]),
    "burn": (FLAME, [  # flame with a hot core
        "......2.......",
        "......22......",
        ".....222......",
        ".....2222..2..",
        ".2..22222..2..",
        ".22.222222221.",
        "12222333222221",
        "12223333322221",
        "12233444332221",
        "12233444433221",
        ".1233444433211",
        "..12234443211.",
        "...112222111..",
    ]),
    "poison": (VENOM, [  # droplet with a glint
        "......3.......",
        "......33......",
        ".....332......",
        ".....3322.....",
        "....33222.....",
        "...3322222....",
        "...3322222....",
        "..342222221...",
        "..342222221...",
        "..342222211...",
        "..332222211...",
        "...3222211....",
        "....21111.....",
    ]),
    "distracted": (VIOLET, [  # bold swirl
        "....33333.....",
        "...33333333...",
        "..333....333..",
        ".333......22..",
        ".33..333...22.",
        ".33.33333..22.",
        ".33.33.332.22.",
        ".33.33..22.22.",
        ".22.222222.22.",
        ".222.2222..11.",
        "..222.....111.",
        "...2221111111.",
        "....2221111...",
    ]),
    "stealth": (TEAL, [  # eye crossed out
        "............44",
        "...........44.",
        ".....3333.44..",
        "...33333.44...",
        ".333111.44.33.",
        "333311.44.3333",
        ".2221.44.1222.",
        "...2.44.222...",
        "....44.22.....",
        "...44.........",
        "..44..........",
        ".44...........",
    ]),
    "shield": (SHIELD, [  # steel-rimmed heater shield with a lit sky face
        "44444444444444",
        "43333332222224",
        "43333332222224",
        "43333332222224",
        "43333332222224",
        "42222221111114",
        "43333332222224",
        "43333332222224",
        ".433333222224.",
        ".433333222224.",
        "..4333322224..",
        "...43332224...",
        "....443244....",
        "......44......",
    ]),
    "stone_armor": (SAND, [  # sand tunic crumbling at the hem, as in the skill icon
        "..33......32..",
        ".3333....3222.",
        "33333344222221",
        "33343333222221",
        "33.33333222.21",
        "...33333222...",
        "...33332222...",
        "...11111111...",
        "...33332221...",
        "..3332.3222...",
        "..33.....222..",
        "......3.......",
        "...3.....2....",
    ]),
    "battle_cry": (GOLD, [  # two chevrons pointing up
        "......33......",
        ".....3322.....",
        "....332222....",
        "...33222221...",
        "..3322..2221..",
        ".3322....2221.",
        ".322..33..221.",
        ".....3322.....",
        "....332222....",
        "...33222221...",
        "..3322..2221..",
        ".3322....2221.",
        ".322......221.",
    ]),
}

# States that never sit over a unit: ground under it, traits and cooldowns. Only the unit card shows them.
PANEL_ICONS = {
    "antlion": (LEATHER, [  # sand pit with a dark mouth and two jaws
        "....333333....",
        "..3322222233..",
        ".322222222223.",
        "32221111112223",
        "32211111111222",
        "22114111141122",
        "22114411441122",
        ".222144441222.",
        ".122211112221.",
        "..1222222221..",
        "....111111....",
    ]),
    "sandstorm": (SAND, [  # one fat tornado of sand, as in the skill icon
        "..3344333322..",
        "33311111111222",
        "33311111111221",
        ".333333222221.",
        "..3443333221..",
        "...11111111...",
        "..3333322221..",
        "...344332221..",
        "....111111....",
        "....3333221...",
        ".....33221....",
        "......3221....",
        ".......21.....",
    ]),
    "water": (SHIELD, [  # two waves
        "...333.....33.",
        "..33333...333.",
        ".333.3333333..",
        "333...33333...",
        "22.....222....",
        "..............",
        "...222.....22.",
        "..22222...222.",
        ".222.2222222..",
        "222...22222...",
        "11.....111....",
    ]),
    "disengaged": (TEAL, [  # two chevrons pointing right
        "33.....33.....",
        "332....332....",
        ".332....332...",
        "..332....332..",
        "...332....332.",
        "....332....332",
        "....321....321",
        "...321....321.",
        "..321....321..",
        ".321....321...",
        "321....321....",
        "21.....21.....",
    ]),
    "cooldown": (GOLD, [  # hourglass
        "33333333333332",
        "22222222222221",
        ".34........21.",
        ".344444444421.",
        "..3444444421..",
        "...34.44.21...",
        ".....3421.....",
        ".....3421.....",
        "...34.44.21...",
        "..34...4..21..",
        ".344444444421.",
        "33333333333332",
        "22222222222221",
    ]),
    "immune": (STEEL, [  # anchor: cannot be moved or dazed
        ".....3333.....",
        "....33..22....",
        "....32..21....",
        ".....3221.....",
        "...33332222...",
        "...22222221...",
        "......32......",
        "3.....32.....2",
        "33....32....22",
        "332...32...221",
        ".332..32..221.",
        "..3333222221..",
        "...33222211...",
        "......21......",
    ]),
    "ninth_life": (GOLD, [  # cat face
        "33..........22",
        "333........222",
        "3333......2222",
        "33333333222222",
        "33333332222222",
        "33113322211222",
        "33143322214122",
        "33333332222222",
        "33333311222221",
        ".333312212221.",
        "..3333222221..",
        "....332221....",
    ]),
}


def pixels_of(palette, rows):
    """Paint the map, then put the outline on every empty 4-neighbour of the shape."""
    assert len(rows) <= SIZE - 2 and all(len(row) <= SIZE - 2 for row in rows), rows
    shades = dict(zip("1234", palette))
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
    for name, (palette, rows) in {**ICONS, **PANEL_ICONS}.items():
        pixels = pixels_of(palette, rows)
        (args.destination / f"{name}.png").write_bytes(encode_png(pixels, SIZE, SIZE))
        print(json.dumps({"icon": name, "canvas": [SIZE, SIZE], "pixels": len(pixels)}))


if __name__ == "__main__":
    main()
