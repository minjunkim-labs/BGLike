#!/usr/bin/env python3
"""Draw the dark-stone UI 9-slice frames and HP bar pieces as color-baked RGBA PNGs (DESIGN.md, #911, #980).

Usage: python3 scenes/ui/art/sources/draw_ui_frames.py <output-directory>

Standard library only (zlib, struct, binascii), so the same command writes the same bytes
without Pillow. Colors are baked directly into the PNGs so outer outline, stone border,
top-left bevel, bottom-right shadow, and gold corner rivets keep distinct hues at runtime.
Frames are 16x16; the HP bar pieces are 8x5 because the bar is 5 logical px tall.
The slot digits are one 72x8 strip used as an image font.
The checkbox is 12x12 and the close cross is 9x9.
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

DROP = rgb("#4ADE80")
DROP_SHADOW = rgb("#38843E")
TEXT = rgb("#F2E9D8")

# Team rings and faces of the turn order portraits: (face, top-left ring, bottom-right ring).
ALLY = (rgb("#152E56"), rgb("#3B82F6"), rgb("#44478E"))
ENEMY = (rgb("#541818"), rgb("#EF4444"), rgb("#7A3040"))
DONE_FACE = rgb("#4A4A4A")

DANGER_FACE = rgb("#4A1D24")
DANGER_HOVER = rgb("#5E262F")
DANGER = rgb("#EF4444")
DANGER_SHADOW = rgb("#7A3040")
DEFEAT = rgb("#BE5A64")
PROMPT_FACE = rgb("#533D29")
PROMPT_HOVER = rgb("#6E5638")
PROMPT_PRESSED = rgb("#37281D")

# HP bar rows from top to bottom. The trough is a well (dark above, lit below); the fills are lit from above.
TROUGH = (OUTLINE, SHADOW, SHADOW, SHADOW, STONE)
HEAL = (rgb("#B2F0AE"),) + (rgb("#70C76D"),) * 3 + (rgb("#38843E"),)
LOW = (rgb("#C88E6A"),) + (rgb("#EF4444"),) * 3 + (rgb("#7A3040"),)
BAR_SIZE = (8, 5)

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


def thin_frame_pixels(face, top_left, bottom_right):
    """A frame with the outline and one lit ring, for slots whose icon needs the room inside."""
    return stone_frame_pixels(face, top_left, bottom_right, face)


def ring_frame_pixels(face, ring, inner_ring, rivets=False):
    """A frame with a 2px colored ring that marks a state."""
    return stone_frame_pixels(face, ring, ring, inner_ring, accent_rivets=rivets)


def focus_pixels(ring=GOLD):
    """Only the outermost pixels, in gold, so the ring stays visible around an accent frame too."""
    rows = stone_frame_pixels(CLEAR, CLEAR, CLEAR, CLEAR)
    return [[ring if pixel == OUTLINE else CLEAR for pixel in row] for row in rows]


def bar_pixels(rows_of_shades, clear_ends=False):
    """One color per row over the full 5px height; the fill leaves the trough's 1px ends visible."""
    width, _ = BAR_SIZE
    return [[CLEAR if clear_ends and x in (0, width - 1) else OUTLINE if x in (0, width - 1) else shade
             for x in range(width)] for shade in rows_of_shades]


# Slot digits: 4x6 glyphs in 6x8 cells. The outline is part of the picture, so tinting the text keeps it dark.
DIGIT_ROWS = {
    "0": (".##.", "#..#", "#..#", "#..#", "#..#", ".##."),
    "1": (".#..", "##..", ".#..", ".#..", ".#..", "###."),
    "2": ("###.", "...#", ".##.", "#...", "#...", "####"),
    "3": ("###.", "...#", ".##.", "...#", "...#", "###."),
    "4": ("#..#", "#..#", "####", "...#", "...#", "...#"),
    "5": ("####", "#...", "###.", "...#", "...#", "###."),
    "6": (".##.", "#...", "###.", "#..#", "#..#", ".##."),
    "7": ("####", "...#", "..#.", "..#.", ".#..", ".#.."),
    "8": (".##.", "#..#", ".##.", "#..#", "#..#", ".##."),
    "9": (".##.", "#..#", ".###", "...#", "...#", ".##."),
    "×": ("....", "....", "#.#.", ".#..", "#.#.", "...."),
    "+": ("....", ".#..", "###.", ".#..", "....", "...."),
}
DIGIT_CELL = (6, 8)
DIGIT_INK = rgb("#FFFFFF")


def digit_pixels():
    """One row of outlined white glyphs, imported as an image font (`font_data_image`)."""
    width, height = DIGIT_CELL
    rows = [[CLEAR] * (width * len(DIGIT_ROWS)) for _ in range(height)]
    for index, glyph in enumerate(DIGIT_ROWS.values()):
        ink = {(y + 1, x + 1) for y, line in enumerate(glyph) for x, mark in enumerate(line) if mark == "#"}
        for y in range(height):
            for x in range(width):
                if (y, x) in ink:
                    rows[y][index * width + x] = DIGIT_INK
                elif any((y + dy, x + dx) in ink for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                    rows[y][index * width + x] = OUTLINE
    return rows


CHECK_SIZE = 12
CHECK_MARK = {(3, 5), (3, 6), (4, 6), (4, 7), (5, 7), (5, 8), (6, 6), (6, 7), (7, 5), (7, 6), (8, 4), (8, 5)}
CLOSE_SIZE = 9


def check_pixels(edge, checked):
    """A checkbox with the outline, one colored ring, and a 2px mark when it is on."""
    last = CHECK_SIZE - 1
    rows = []
    for y in range(CHECK_SIZE):
        row = []
        for x in range(CHECK_SIZE):
            if x in (0, last) and y in (0, last):
                row.append(CLEAR)
            elif x in (0, last) or y in (0, last):
                row.append(OUTLINE)
            elif x in (1, last - 1) or y in (1, last - 1):
                row.append(edge)
            else:
                row.append(TEXT if checked and (x, y) in CHECK_MARK else SLOT_FACE)
        rows.append(row)
    return rows


def close_pixels():
    """The cross of a dialog's close button: two diagonals, 2px wide."""
    last = CLOSE_SIZE - 1
    return [[TEXT if x in (y, y + 1, last - y, last - y - 1) else CLEAR for x in range(CLOSE_SIZE)]
            for y in range(CLOSE_SIZE)]


def portrait_specs():
    """Turn order cells: the face tells the team or a finished turn, the ring tells the turn state."""
    specs = {}
    for name, (face, light, dark) in (("ally", ALLY), ("enemy", ENEMY)):
        specs[f"portrait_{name}"] = lambda f=face, a=light, b=dark: thin_frame_pixels(f, a, b)
        specs[f"portrait_{name}_done"] = lambda a=light, b=dark: thin_frame_pixels(DONE_FACE, a, b)
    for name, face in (("ally", ALLY[0]), ("enemy", ENEMY[0]), ("done", DONE_FACE)):
        specs[f"portrait_{name}_group"] = lambda f=face: thin_frame_pixels(f, TEXT, TEXT)
        specs[f"portrait_{name}_current"] = lambda f=face: ring_frame_pixels(f, GOLD, GOLD, rivets=True)
    return specs


FRAME_SPECS = {
    "panel": lambda: stone_frame_pixels(PANEL_FACE, BEVEL, SHADOW, STONE),
    "accent_panel": lambda: stone_frame_pixels(PANEL_FACE, GOLD, GOLD_SHADOW, STONE, accent_rivets=True),
    "defeat_panel": lambda: stone_frame_pixels(PANEL_FACE, DEFEAT, DANGER_SHADOW, STONE),
    "button": lambda: stone_frame_pixels(BUTTON_NORMAL, BEVEL, SHADOW, STONE),
    "button_hover": lambda: stone_frame_pixels(BUTTON_HOVER, BUTTON_HOVER_BEVEL, SHADOW, BUTTON_HOVER_STONE),
    "button_pressed": lambda: stone_frame_pixels(BUTTON_PRESSED, SHADOW, STONE, BUTTON_PRESSED_STONE),
    "button_disabled": lambda: stone_frame_pixels(BUTTON_DISABLED, BUTTON_DISABLED_BEVEL, SHADOW, BUTTON_DISABLED_STONE),
    "slot_inset": lambda: stone_frame_pixels(SLOT_FACE, SHADOW, BEVEL, SLOT_STONE),
    "slot": lambda: thin_frame_pixels(BUTTON_NORMAL, SHADOW, BEVEL),
    "slot_hover": lambda: thin_frame_pixels(BUTTON_HOVER, SHADOW, BUTTON_HOVER_BEVEL),
    "slot_pressed": lambda: thin_frame_pixels(BUTTON_PRESSED, SHADOW, STONE),
    "slot_raised": lambda: thin_frame_pixels(BUTTON_NORMAL, BEVEL, SHADOW),
    "slot_raised_hover": lambda: thin_frame_pixels(BUTTON_HOVER, BUTTON_HOVER_BEVEL, SHADOW),
    "slot_ready": lambda: ring_frame_pixels(BUTTON_NORMAL, DROP, DROP_SHADOW),
    "slot_ready_hover": lambda: ring_frame_pixels(BUTTON_HOVER, DROP, DROP_SHADOW),
    "slot_ready_selected": lambda: stone_frame_pixels(BUTTON_NORMAL, GOLD, GOLD, DROP),
    "slot_idle": lambda: thin_frame_pixels(BUTTON_DISABLED, SHADOW, BUTTON_DISABLED_BEVEL),
    "slot_gold": lambda: thin_frame_pixels(BUTTON_NORMAL, GOLD, GOLD),
    "slot_gold_hover": lambda: thin_frame_pixels(BUTTON_HOVER, GOLD, GOLD),
    "slot_selected": lambda: ring_frame_pixels(BUTTON_HOVER, GOLD, GOLD_SHADOW),
    "slot_drop": lambda: ring_frame_pixels(BUTTON_HOVER, DROP, DROP_SHADOW),
    "focus": focus_pixels,
    "focus_light": lambda: focus_pixels(TEXT),
    "dock": lambda: thin_frame_pixels(PANEL_FACE, BEVEL, SHADOW),
    "button_go": lambda: thin_frame_pixels(DROP_SHADOW, DROP, SHADOW),
    "button_go_hover": lambda: thin_frame_pixels(DROP_SHADOW, HEAL[0], HEAL[0]),
    "button_go_pressed": lambda: thin_frame_pixels(BUTTON_PRESSED, DROP_SHADOW, DROP),
    "button_danger": lambda: thin_frame_pixels(DANGER_FACE, DANGER, DANGER_SHADOW),
    "button_danger_hover": lambda: thin_frame_pixels(DANGER_HOVER, DANGER, DANGER),
    "button_danger_pressed": lambda: thin_frame_pixels(BUTTON_PRESSED, DANGER_SHADOW, DANGER),
    "button_prompt": lambda: thin_frame_pixels(PROMPT_FACE, GOLD, GOLD_SHADOW),
    "button_prompt_hover": lambda: thin_frame_pixels(PROMPT_HOVER, GOLD, GOLD),
    "button_prompt_pressed": lambda: thin_frame_pixels(PROMPT_PRESSED, GOLD_SHADOW, GOLD),
    **portrait_specs(),
    "bar_trough": lambda: bar_pixels(TROUGH),
    "bar_fill": lambda: bar_pixels(HEAL, clear_ends=True),
    "bar_fill_low": lambda: bar_pixels(LOW, clear_ends=True),
    "slot_digits": digit_pixels,
    "check_on": lambda: check_pixels(GOLD, True),
    "check_off": lambda: check_pixels(BEVEL, False),
    "close": close_pixels,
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
