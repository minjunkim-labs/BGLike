#!/usr/bin/env python3
"""Draw the icons of the popups over units as 16x16 RGBA PNGs, and the glow behind a new status icon (docs/design/pixel-art.md, 팝업 아이콘 절).

Usage: python3 scenes/combat/art/sources/icons/draw_popup_icons.py <output-directory>
Writes <output-directory>/<icon id>.png for heal, phalanx, aegisal, halt, slowed, action, bonus_action, poison_cleared, burn_cleared and
status_glow.png (32x32).

Standard library only. The icons follow the status icons: the same shades, light and outline, painted with pixels_of() of
draw_status_icons.py, shown at 0.5 scale (8 logical px). The two *_cleared icons are the status icon with a cream slash across it.
Settings are recorded in popup_icon_generation.json.
"""

import argparse
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_stat_icons import OUTLINE, encode_png  # noqa: E402
from draw_status_icons import GOLD, ICONS as STATUS_ICONS, LEATHER, SIZE, STEEL, VENOM, pixels_of  # noqa: E402

CREAM = (242, 233, 216)

# In the order of CombatPresentation.POPUP_ICONS.
ICONS = {
    "heal": (VENOM, [  # heart, the UI green of the hp icon
        "..333....222..",
        ".34433..22222.",
        "34433332222221",
        "33333332222221",
        "33333322222221",
        "33333222222221",
        ".333222222211.",
        "..3322222211..",
        "...32222211...",
        "....322211....",
        ".....3211.....",
        "......21......",
    ]),
    "phalanx": (STEEL, [  # two tall shields side by side, so the outline is not the one of the shield status
        ".44443..33332.",
        "443332.3322221",
        "433332.3222221",
        "433332.3222221",
        "433442.3244221",
        "434432.3444221",
        "433332.3222221",
        "433332.3222221",
        "433332.3222221",
        "433332.3222221",
        "333322.2222211",
        ".33222..22211.",
        "..322....221..",
    ]),
    "aegisal": (STEEL, [  # short arrow pointing up right
        "........444444",
        "........433332",
        ".........33322",
        "........333222",
        ".......33.2.22",
        "......33.....2",
        ".....33.......",
        "....33........",
        ".2.33.........",
        ".223..........",
        "2222..........",
        ".222..........",
        "..22..........",
    ]),
    "halt": (LEATHER, [  # boot crossed out, the same slash as the stealth eye
        "..333333....44",
        "..322221...44.",
        "..322221..44..",
        "..322221.44...",
        "..32222.44....",
        "..3222.44.....",
        "..322.44.222..",
        "..32.44.22222.",
        "..3.44.2222222",
        "...44.22222221",
        "..44.111111111",
        ".44...........",
        "44............",
    ]),
    "slowed": (LEATHER, [  # boot with a cream arrow pointing down
        "333333....44..",
        "322221....44..",
        "322221....44..",
        "322221....44..",
        "322221..444444",
        "322221...4444.",
        "3222221...44..",
        "322222221.....",
        "3222222221....",
        "32222222221...",
        "11111111111...",
    ]),
    "action": (VENOM, [  # filled circle, the action mark of the skill bar
        "....3333....",
        "..33333322..",
        ".3343333222.",
        ".3433333222.",
        "333333332222",
        "333333332222",
        "333333322221",
        "333333222221",
        ".3332222221.",
        ".3222222211.",
        "..22222111..",
        "....1111....",
    ]),
    "bonus_action": (GOLD, [  # filled triangle, the bonus action mark of the skill bar
        "......33......",
        "......33......",
        ".....3332.....",
        ".....3432.....",
        "....334322....",
        "....334322....",
        "...33433222...",
        "...33433222...",
        "..3333332222..",
        "..3333332222..",
        ".333333322222.",
        ".111111111111.",
    ]),
}
CLEARED = ("poison", "burn")

GLOW_SIZE = 32
GLOW_COLOR = (255, 229, 154)  # FFE59A
# (radius, alpha) from the outside in: hard steps, added over the scene.
GLOW_STEPS = ((14.0, 34), (10.5, 72), (7.0, 120))


def cleared(status):
    """The status icon with a two pixel slash and its outline across it."""
    pixels = pixels_of(*STATUS_ICONS[status])
    slash = {(x + offset, SIZE - 1 - x) for x in range(2, SIZE - 2) for offset in (0, 1) if x + offset < SIZE - 1}
    for x, y in slash:
        for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if near not in slash:
                pixels[near] = OUTLINE
    pixels.update({at: CREAM for at in slash})
    return pixels


def glow():
    center = (GLOW_SIZE - 1) / 2
    pixels = {}
    for y in range(GLOW_SIZE):
        for x in range(GLOW_SIZE):
            distance = ((x - center) ** 2 + (y - center) ** 2) ** 0.5
            alphas = [alpha for radius, alpha in GLOW_STEPS if distance <= radius]
            if alphas:
                pixels[(x, y)] = (*GLOW_COLOR, max(alphas))
    return pixels


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    args.destination.mkdir(parents=True, exist_ok=True)
    images = {name: (pixels_of(*icon), SIZE) for name, icon in ICONS.items()}
    images.update({f"{status}_cleared": (cleared(status), SIZE) for status in CLEARED})
    images["status_glow"] = (glow(), GLOW_SIZE)
    for name, (pixels, size) in images.items():
        (args.destination / f"{name}.png").write_bytes(encode_png(pixels, size, size))
        print(json.dumps({"icon": name, "canvas": [size, size], "pixels": len(pixels)}))


if __name__ == "__main__":
    main()
