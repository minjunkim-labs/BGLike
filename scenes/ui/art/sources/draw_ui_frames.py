#!/usr/bin/env python3
"""Draw the 16x16 dark-stone UI 9-slice frames as color-baked RGBA PNGs (docs/design/pixel-art.md, #911).

Usage: python3 scenes/ui/art/sources/draw_ui_frames.py <output-directory>

Standard library only (zlib, struct, binascii), so the same command writes the same bytes
without Pillow. Colors are baked directly into the PNGs so outer outline, stone border,
top-left bevel, bottom-right shadow, and gold corner rivets keep distinct hues at runtime.
Settings are recorded in ui_frame_generation.json next to this script.
"""

from pathlib import Path
import binascii
import struct
import sys
import zlib

SIZE = 16
CLEAR = (0, 0, 0, 0)


def rgb(value):
    return tuple(int(value[i:i + 2], 16) for i in (1, 3, 5)) + (255,)


OUTLINE = rgb("#090B0E")
STONE = rgb("#3A4354")
BEVEL = rgb("#525E75")
SHADOW = rgb("#10131A")

PANEL_FACE = rgb("#161A22")
SLOT_FACE = rgb("#171B24")
BUTTON_NORMAL = rgb("#1F2530")
BUTTON_HOVER = rgb("#2B3444")
BUTTON_HOVER_BEVEL = rgb("#687791")
BUTTON_HOVER_STONE = rgb("#4A566B")
BUTTON_PRESSED = rgb("#12161D")
BUTTON_PRESSED_STONE = rgb("#262D3A")
BUTTON_DISABLED = rgb("#1B1E26")
BUTTON_DISABLED_BEVEL = rgb("#2D3340")
BUTTON_DISABLED_STONE = rgb("#242934")
SLOT_STONE = rgb("#252C38")

GOLD = rgb("#E5A952")
GOLD_BRIGHT = rgb("#F2E9D8")
GOLD_SHADOW = rgb("#8C6226")

# 2x2 corner cuts, as (y, x) pixels that become transparent.
CORNER_CUTS = {
    (0, 0), (0, 1), (1, 0),
    (0, 14), (0, 15), (1, 15),
    (14, 0), (15, 0), (15, 1),
    (14, 15), (15, 14), (15, 15),
}
CHAMFER_OUTLINE = {(1, 1), (1, 14), (14, 1), (14, 14)}
RIVET_CENTERS = {(2, 2), (2, 13), (13, 2), (13, 13)}


def _is_rivet_block(y, x):
    return (y <= 3 or y >= SIZE - 4) and (x <= 3 or x >= SIZE - 4)


def stone_frame_pixels(face, top_left, bottom_right, stone, accent_rivets=False):
    """Return 16x16 RGBA rows for a chamfered dark-stone 9-slice frame."""
    rows = []
    for y in range(SIZE):
        row = []
        for x in range(SIZE):
            if (y, x) in CORNER_CUTS:
                row.append(CLEAR)
            elif y in (0, SIZE - 1) or x in (0, SIZE - 1) or (y, x) in CHAMFER_OUTLINE:
                row.append(OUTLINE)
            elif accent_rivets and _is_rivet_block(y, x):
                row.append(GOLD_BRIGHT if (y, x) in RIVET_CENTERS else GOLD)
            elif y == 1 or x == 1:
                if (y == 1 and x == SIZE - 2) or (x == 1 and y == SIZE - 2):
                    row.append(stone)
                else:
                    row.append(top_left)
            elif y == SIZE - 2 or x == SIZE - 2:
                row.append(bottom_right)
            elif y in (2, SIZE - 3) or x in (2, SIZE - 3):
                row.append(stone)
            else:
                row.append(face)
        rows.append(row)
    return rows


FRAME_SPECS = {
    "panel": lambda: stone_frame_pixels(PANEL_FACE, BEVEL, SHADOW, STONE),
    "accent_panel": lambda: stone_frame_pixels(PANEL_FACE, GOLD, GOLD_SHADOW, STONE, accent_rivets=True),
    "button": lambda: stone_frame_pixels(BUTTON_NORMAL, BEVEL, SHADOW, STONE),
    "button_hover": lambda: stone_frame_pixels(BUTTON_HOVER, BUTTON_HOVER_BEVEL, SHADOW, BUTTON_HOVER_STONE),
    "button_pressed": lambda: stone_frame_pixels(BUTTON_PRESSED, SHADOW, STONE, BUTTON_PRESSED_STONE),
    "button_disabled": lambda: stone_frame_pixels(BUTTON_DISABLED, BUTTON_DISABLED_BEVEL, SHADOW, BUTTON_DISABLED_STONE),
    "slot_inset": lambda: stone_frame_pixels(SLOT_FACE, SHADOW, BEVEL, SLOT_STONE),
}
FRAMES = tuple(FRAME_SPECS.keys())


def png_chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", binascii.crc32(body) & 0xFFFFFFFF)


def encode_png(rows):
    raw = bytearray()
    for row in rows:
        raw.append(0)  # filter type: none
        for pixel in row:
            raw.extend(pixel)
    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))


def main(argv):
    if len(argv) != 2:
        print("usage: draw_ui_frames.py <output-directory>", file=sys.stderr)
        return 2
    output = Path(argv[1])
    output.mkdir(parents=True, exist_ok=True)
    for name, builder in FRAME_SPECS.items():
        path = output / f"{name}.png"
        path.write_bytes(encode_png(builder()))
        print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
