"""Seam A: the public CLI of scenes/ui/art/sources/draw_ui_frames.py (docs/design/pixel-art.md, #911, #980)."""

from pathlib import Path
import hashlib
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/ui/art/sources/draw_ui_frames.py"
FRAMES = ("panel", "accent_panel", "defeat_panel", "button", "button_hover", "button_pressed", "button_disabled", "slot_inset")
SLOTS = ("slot", "slot_hover", "slot_pressed", "slot_idle", "slot_gold", "slot_gold_hover", "slot_selected", "slot_drop",
         "slot_raised", "slot_raised_hover", "slot_ready", "slot_ready_hover", "slot_ready_selected",
         "button_go", "button_go_hover", "button_go_pressed",
         "dock", "button_danger", "button_danger_hover", "button_danger_pressed",
         "button_prompt", "button_prompt_hover", "button_prompt_pressed")
PORTRAITS = tuple(f"portrait_{name}" for name in (
    "ally", "ally_done", "ally_group", "ally_current", "enemy", "enemy_done", "enemy_group", "enemy_current",
    "done_group", "done_current"))
OUTLINED = FRAMES + SLOTS + PORTRAITS
BARS = ("bar_trough", "bar_fill", "bar_fill_low")
DIGITS = "slot_digits"
ICONS = {"check_on": 12, "check_off": 12, "close": 9}
COMMITTED = ROOT / "scenes/ui/art/frames"
OUTLINE_RGBA = (0x09, 0x0B, 0x0E, 255)
GOLD_RGBA = (0xE5, 0xA9, 0x52, 255)
GOLD_BRIGHT_RGBA = (0xF2, 0xE9, 0xD8, 255)
BEVEL_RGBA = (0x52, 0x5E, 0x75, 255)
SHADOW_RGBA = (0x10, 0x13, 0x1A, 255)


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


def read_pixels(path):
    """Return (width, height, rows of (r, g, b, a)) from an 8-bit RGBA PNG written by the generator."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError("PNG 서명이 없음")
    position = 8
    header = None
    compressed = b""
    while position < len(data):
        length = struct.unpack(">I", data[position:position + 4])[0]
        kind = data[position + 4:position + 8]
        body = data[position + 8:position + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            compressed += body
        position += 12 + length
    width, height, depth, color, _, _, _ = header
    if (depth, color) != (8, 6):
        raise AssertionError("8비트 RGBA가 아님")
    raw = zlib.decompress(compressed)
    stride = width * 4 + 1
    rows = []
    for y in range(height):
        line = raw[y * stride:(y + 1) * stride]
        if line[0] != 0:
            raise AssertionError("필터 종류가 0이 아님")
        pixels = []
        for x in range(width):
            pixels.append(tuple(line[1 + x * 4:5 + x * 4]))
        rows.append(pixels)
    return width, height, rows


class DrawUiFramesTest(unittest.TestCase):
    def test_same_command_writes_same_bytes(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            run_generator(Path(first))
            run_generator(Path(second))
            for name in (*OUTLINED, "focus", "focus_light", *BARS, DIGITS, *ICONS):
                digest_first = hashlib.sha256((Path(first) / f"{name}.png").read_bytes()).hexdigest()
                digest_second = hashlib.sha256((Path(second) / f"{name}.png").read_bytes()).hexdigest()
                self.assertEqual(digest_first, digest_second, name)

    def test_committed_frames_match_the_generator(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            written = sorted(path.name for path in Path(output).glob("*.png"))
            self.assertEqual(written, sorted(f"{name}.png" for name in (*OUTLINED, "focus", "focus_light", *BARS, DIGITS, *ICONS)))
            for name in written:
                self.assertEqual(read_pixels(COMMITTED / name), read_pixels(Path(output) / name), name)

    def test_frames_are_16_by_16_rgba(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for name in OUTLINED:
                width, height, _ = read_pixels(Path(output) / f"{name}.png")
                self.assertEqual((width, height), (16, 16), name)

    def test_outline_is_unbroken_along_each_side(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for name in OUTLINED:
                _, _, rows = read_pixels(Path(output) / f"{name}.png")
                edges = [rows[0], rows[15], [row[0] for row in rows], [row[15] for row in rows]]
                for side in edges:
                    # 2x2 corner cuts leave middle 12 pixels as opaque #090B0E outline.
                    middle = side[2:14]
                    self.assertTrue(all(pixel == OUTLINE_RGBA for pixel in middle), name)
                for y, x in ((1, 1), (1, 14), (14, 1), (14, 14)):
                    self.assertEqual(rows[y][x], OUTLINE_RGBA, name)

    def test_accent_panel_has_gold_corner_rivets(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            _, _, rows = read_pixels(Path(output) / "accent_panel.png")
            for cy, cx in ((2, 2), (2, 13), (13, 2), (13, 13)):
                self.assertEqual(rows[cy][cx], GOLD_BRIGHT_RGBA)
            for y, x in ((1, 2), (2, 1), (3, 3), (1, 13), (12, 12)):
                self.assertEqual(rows[y][x], GOLD_RGBA)

    def test_slot_inset_reverses_bevel_and_shadow(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            _, _, panel_rows = read_pixels(Path(output) / "panel.png")
            _, _, slot_rows = read_pixels(Path(output) / "slot_inset.png")
            self.assertEqual(panel_rows[1][8], BEVEL_RGBA)
            self.assertEqual(panel_rows[14][8], SHADOW_RGBA)
            self.assertEqual(slot_rows[1][8], SHADOW_RGBA)
            self.assertEqual(slot_rows[14][8], BEVEL_RGBA)

    def test_focus_is_only_the_outer_ring(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            _, _, slot = read_pixels(Path(output) / "slot.png")
            for name, color in (("focus", GOLD_RGBA), ("focus_light", GOLD_BRIGHT_RGBA)):
                _, _, focus = read_pixels(Path(output) / f"{name}.png")
                for focus_row, slot_row in zip(focus, slot):
                    for ring, frame in zip(focus_row, slot_row):
                        self.assertEqual(ring, color if frame == OUTLINE_RGBA else (0, 0, 0, 0), name)

    def test_turn_states_differ_by_ring_and_team_or_done_by_face(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            look = {}
            for name in PORTRAITS:
                _, _, rows = read_pixels(Path(output) / f"{name}.png")
                look[name] = (rows[8][8], rows[1][8])
            self.assertEqual(len(set(look.values())), len(PORTRAITS))
            for state in ("group", "current"):
                self.assertEqual(len({look[f"portrait_{face}_{state}"][1] for face in ("ally", "enemy", "done")}), 1)

    def test_hp_bar_fill_stays_inside_the_trough_ends(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            _, _, trough = read_pixels(Path(output) / "bar_trough.png")
            for name in ("bar_fill", "bar_fill_low"):
                width, height, fill = read_pixels(Path(output) / f"{name}.png")
                self.assertEqual((width, height), (8, 5), name)
                for row, back in zip(fill, trough):
                    self.assertEqual((row[0][3], row[7][3]), (0, 0), name)
                    self.assertEqual((back[0], back[7]), (OUTLINE_RGBA, OUTLINE_RGBA))
                    self.assertTrue(all(pixel[3] == 255 for pixel in row[1:7]), name)

    def test_slot_digits_are_outlined_white_glyphs(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            width, height, rows = read_pixels(Path(output) / f"{DIGITS}.png")
            self.assertEqual((width, height), (12 * 6, 8))
            glyphs = [tuple(tuple(row[x:x + 6]) for row in rows) for x in range(0, width, 6)]
            self.assertEqual(len(set(glyphs)), 12)
            for y, row in enumerate(rows):
                for x, pixel in enumerate(row):
                    self.assertIn(pixel, ((255, 255, 255, 255), OUTLINE_RGBA, (0, 0, 0, 0)))
                    if pixel == (255, 255, 255, 255):
                        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                            self.assertNotEqual(rows[y + dy][x + dx][3], 0, (x, y))

    def test_icons_have_their_size_and_hard_pixels(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for name, size in ICONS.items():
                width, height, rows = read_pixels(Path(output) / f"{name}.png")
                self.assertEqual((width, height), (size, size), name)
                self.assertTrue(all(pixel[3] in (0, 255) for row in rows for pixel in row), name)


if __name__ == "__main__":
    unittest.main()
