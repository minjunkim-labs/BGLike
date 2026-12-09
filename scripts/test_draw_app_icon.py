"""Seam: the public CLI of scenes/combat/art/sources/icons/draw_app_icon.py and the icon settings in project.godot (#901)."""

from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/icons/draw_app_icon.py"
PROJECT = (ROOT / "project.godot").read_text(encoding="utf-8")
sys.path.insert(0, str(GENERATOR.parent))
import draw_app_icon  # noqa: E402


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


class AppIconTest(unittest.TestCase):
    def test_generator_is_deterministic_and_matches_committed_icon(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            run_generator(first)
            run_generator(second)
            icon = (Path(first) / "icon.png").read_bytes()
            self.assertEqual(icon, (Path(second) / "icon.png").read_bytes())
            self.assertEqual(icon, (ROOT / "icon.png").read_bytes())

    def test_icon_is_square_with_sprite_on_background(self):
        canvas = draw_app_icon.draw_icon()
        self.assertEqual((len(canvas), len(canvas[0])), (256, 256))
        self.assertEqual(canvas[0][0], draw_app_icon.BACKGROUND)
        self.assertTrue(any(pixel != draw_app_icon.BACKGROUND for row in canvas for pixel in row))

    def test_read_rgba_follows_rfc2083_paeth_tie_breaking(self):
        # Row 0 (filter=0): (20, 20, 0, 255), (10, 40, 0, 255)
        # Row 1 (filter=4, Paeth):
        #   x=0: (40, 10, 0, 255) encoded from a=0, b=(20,20,0,255), c=0
        #   x=1: r has a=40, b=10, c=20 -> pa=10 == pc=10, RFC 2083 picks left (40), not corner (20)
        #        g has a=10, b=40, c=20 -> pb=10 == pc=10, RFC 2083 picks up (40), not corner (20)
        row0 = bytes([0, 20, 20, 0, 255, 10, 40, 0, 255])
        row1 = bytes([4, 20, 246, 0, 0, 5, 6, 0, 0])
        header = struct.pack(">IIBBBBB", 2, 2, 8, 6, 0, 0, 0)
        png = (
            b"\x89PNG\r\n\x1a\n"
            + draw_app_icon.png_chunk(b"IHDR", header)
            + draw_app_icon.png_chunk(b"IDAT", zlib.compress(row0 + row1))
            + draw_app_icon.png_chunk(b"IEND", b"")
        )
        with tempfile.TemporaryDirectory() as directory:
            sample = Path(directory) / "paeth.png"
            sample.write_bytes(png)
            width, height, rows = draw_app_icon.read_rgba(sample)
        self.assertEqual((width, height), (2, 2))
        self.assertEqual(rows[1][0], (40, 10, 0, 255))
        self.assertEqual(rows[1][1], (45, 46, 0, 255))
        _, _, warrior = draw_app_icon.read_rgba(draw_app_icon.SOURCE)
        self.assertEqual(warrior[23][39], (161, 179, 191, 255))

    def test_project_uses_icon_and_clear_color_splash(self):
        self.assertIn('config/icon="res://icon.png"', PROJECT)
        self.assertIn('boot_splash/image="res://icon.png"', PROJECT)
        self.assertIn("boot_splash/use_filter=false", PROJECT)
        clear = re.search(r"default_clear_color=(Color\([^)]*\))", PROJECT).group(1)
        self.assertIn(f"boot_splash/bg_color={clear}", PROJECT)
        red, green, blue = (round(float(v) * 255) for v in clear[6:-1].split(",")[:3])
        self.assertEqual((red, green, blue, 255), draw_app_icon.BACKGROUND)


if __name__ == "__main__":
    unittest.main()
