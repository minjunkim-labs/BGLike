"""Seam A: the public CLI of scenes/ui/art/sources/draw_ui_frames.py (docs/design/pixel-art.md, #911)."""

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
FRAMES = ("panel", "accent_panel", "button", "button_hover", "button_pressed", "button_disabled", "slot_inset")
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
            for name in FRAMES:
                digest_first = hashlib.sha256((Path(first) / f"{name}.png").read_bytes()).hexdigest()
                digest_second = hashlib.sha256((Path(second) / f"{name}.png").read_bytes()).hexdigest()
                self.assertEqual(digest_first, digest_second, name)

    def test_frames_are_16_by_16_rgba(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for name in FRAMES:
                width, height, _ = read_pixels(Path(output) / f"{name}.png")
                self.assertEqual((width, height), (16, 16), name)

    def test_outline_is_unbroken_along_each_side(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for name in FRAMES:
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


if __name__ == "__main__":
    unittest.main()
