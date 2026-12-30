#!/usr/bin/env python3
"""Write the colours of the cliff pits (docs/design/pixel-art.md, 맵 바깥 어둠과 비네트).

Usage: python3 scenes/combat/art/sources/terrain/draw_cliff_colors.py <terrain-directory>
Writes <terrain-directory>/cliff_colors.png (6x4). scenes/combat/pit_rims.gd reads it and draws the pit of each cell.
- Rows 0-2: the rock of acts 1-3, from the lit edge to the bottom.
- Row 3: the falling water: foam, light streak, dark streak. The last three dots are transparent.

Standard library only (reuses draw_mage_grounds.py), so the same command writes the same bytes.
Every colour is a master palette colour (palettes/master_palette.hex).
"""

from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from draw_mage_grounds import rgb, write  # noqa: E402

COLOURS = (
    ("968C79", "615E50", "4F4A3E", "3C372E", "2B251F", "0D0F14"),
    ("968C79", "615E50", "4F4A3E", "363C2A", "1F271C", "0D0F14"),
    ("968C79", "615E50", "4F4A3E", "37281D", "21150F", "0D0F14"),
    ("6FB0A8", "488084", "17444A", None, None, None),
)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    write(Path(sys.argv[1]) / "cliff_colors.png",
          [[rgb(colour) + (255,) if colour else (0, 0, 0, 0) for colour in row] for row in COLOURS])


if __name__ == "__main__":
    main()
