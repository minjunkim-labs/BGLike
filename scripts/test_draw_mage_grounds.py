"""Seam A: the public CLI of scenes/combat/art/sources/terrain/draw_mage_grounds.py (docs/design/pixel-art.md 「마법사 바닥」)."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/terrain/draw_mage_grounds.py"
PALETTE = ROOT / "scenes/combat/art/sources/palettes/master_palette.hex"
COMMITTED = ROOT / "scenes/combat/art/terrain"
SIZES = {"antlion_pit.png": (576, 32), "fissure_wall.png": (128, 48), "act3/fissure_wall.png": (128, 48)}


class DrawMageGroundsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.folder = tempfile.TemporaryDirectory()
        cls.output = Path(cls.folder.name)
        subprocess.run([sys.executable, str(GENERATOR), str(cls.output)], check=True, capture_output=True)

    @classmethod
    def tearDownClass(cls):
        cls.folder.cleanup()

    def test_writes_the_committed_bytes(self):
        found = sorted(str(path.relative_to(self.output)) for path in self.output.rglob("*.png"))
        self.assertEqual(found, sorted(SIZES))
        for name in SIZES:
            self.assertEqual((self.output / name).read_bytes(), (COMMITTED / name).read_bytes(), name)

    def test_sizes_hard_alpha_and_master_palette(self):
        lines = PALETTE.read_text().split()
        palette = {tuple(int(line.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for line in lines}
        for name, size in SIZES.items():
            width, height, rows = read_rgba(self.output / name)
            self.assertEqual((width, height), size, name)
            pixels = {pixel for row in rows for pixel in row}
            self.assertLessEqual({pixel[3] for pixel in pixels}, {0, 255}, name)
            self.assertLessEqual({pixel[:3] for pixel in pixels if pixel[3]}, palette, name)

    def test_pit_stays_inside_the_cell_diamonds_and_walls_are_opaque(self):
        _, _, rows = read_rgba(self.output / "antlion_pit.png")
        for y, row in enumerate(rows):
            for x, pixel in enumerate(row):
                if abs(x % 64 + 0.5 - 32) / 32 + abs(y + 0.5 - 16) / 16 > 1:
                    self.assertEqual(pixel[3], 0, (x, y))
        # 가운데 칸(네 번째)은 가장자리가 흩어지지 않고 마름모를 다 채운다.
        middle = sum(1 for row in rows for pixel in row[4 * 64:5 * 64] if pixel[3])
        self.assertEqual(middle, 64 * 32 // 2)
        for name in ("fissure_wall.png", "act3/fissure_wall.png"):
            _, _, wall = read_rgba(self.output / name)
            self.assertTrue(all(pixel[3] == 255 for row in wall for pixel in row), name)
            self.assertEqual({pixel[:3] for y in (22, 23, 46, 47) for pixel in wall[y]}, {(13, 15, 20)}, name)


if __name__ == "__main__":
    unittest.main()
