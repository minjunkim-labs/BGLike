"""Seam: the public CLI of scenes/combat/art/sources/icons/draw_app_icon.py and the icon settings in project.godot (#901)."""

from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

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

    def test_project_uses_icon_and_clear_color_splash(self):
        self.assertIn('config/icon="res://icon.png"', PROJECT)
        self.assertIn('boot_splash/image="res://icon.png"', PROJECT)
        clear = re.search(r"default_clear_color=(Color\([^)]*\))", PROJECT).group(1)
        self.assertIn(f"boot_splash/bg_color={clear}", PROJECT)
        red, green, blue = (round(float(v) * 255) for v in clear[6:-1].split(",")[:3])
        self.assertEqual((red, green, blue, 255), draw_app_icon.BACKGROUND)


if __name__ == "__main__":
    unittest.main()
