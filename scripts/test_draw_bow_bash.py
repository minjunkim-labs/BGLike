"""Seam: the public CLI of scenes/combat/art/sources/draw_bow_bash.py (docs/design/pixel-art.md, 파일과 위치)."""

from pathlib import Path
import importlib.util
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/draw_bow_bash.py"
UNITS = ROOT / "scenes/combat/art/units"
FRAMES = [f"bash/{direction}/{index:03}.png" for direction in ("right", "left") for index in (0, 1)]


@unittest.skipUnless(importlib.util.find_spec("PIL"), "The asset generator requires Pillow")
class DrawBowBashTest(unittest.TestCase):
    def test_committed_frames_come_from_the_attack_frame(self):
        from PIL import Image

        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder) / "archer/attack/right"
            source.mkdir(parents=True)
            shutil.copy(UNITS / "archer/attack/right/001.png", source)
            subprocess.run([sys.executable, str(GENERATOR), folder], check=True, capture_output=True)
            for name in FRAMES:
                made = Image.open(Path(folder) / "archer" / name)
                self.assertEqual(made.tobytes(), Image.open(UNITS / "archer" / name).tobytes(), f"{name}: 도구로 다시 그리지 않음")

    def test_frames_follow_the_unit_rules(self):
        from PIL import Image, ImageOps

        attack = Image.open(UNITS / "archer/attack/right/001.png").convert("RGBA")
        colours = {attack.getpixel((x, y)) for x in range(64) for y in range(64)}
        for name in FRAMES:
            frame = Image.open(UNITS / "archer" / name)
            self.assertEqual((frame.size, frame.mode), ((64, 64), "RGBA"), name)
            pixels = {frame.getpixel((x, y)) for x in range(64) for y in range(64)}
            self.assertLessEqual({pixel[3] for pixel in pixels}, {0, 255}, name)
            self.assertLessEqual({pixel for pixel in pixels if pixel[3]}, colours, f"{name}: 공격 그림에 없는 색")
            self.assertEqual(frame.getbbox()[3], 56, f"{name}: 발끝 줄")
        for index in (0, 1):
            right = Image.open(UNITS / f"archer/bash/right/{index:03}.png")
            left = Image.open(UNITS / f"archer/bash/left/{index:03}.png")
            self.assertEqual(ImageOps.mirror(right).tobytes(), left.tobytes(), f"{index:03}: 왼쪽은 오른쪽의 반전")


if __name__ == "__main__":
    unittest.main()
