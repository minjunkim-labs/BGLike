"""Seam A: the public CLI of scenes/combat/art/sources/terrain/draw_hazard_grounds.py (docs/design/pixel-art.md 「장판 바닥」)."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/terrain/draw_hazard_grounds.py"
PALETTE = ROOT / "scenes/combat/art/sources/palettes/master_palette.hex"
COMMITTED = ROOT / "scenes/combat/art/terrain/hazard_grounds.png"


class DrawHazardGroundsTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        subprocess.run([sys.executable, str(GENERATOR), folder.name], check=True, capture_output=True)
        self.output = Path(folder.name) / "hazard_grounds.png"
        self.width, self.height, self.rows = read_rgba(self.output)

    def test_writes_the_committed_bytes_in_the_master_palette(self):
        self.assertEqual(self.output.read_bytes(), COMMITTED.read_bytes())
        palette = {tuple(int(line.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for line in PALETTE.read_text().split()}
        pixels = {pixel for row in self.rows for pixel in row}
        self.assertLessEqual({pixel[3] for pixel in pixels}, {0, 255})
        self.assertLessEqual({pixel[:3] for pixel in pixels if pixel[3]}, palette)

    def test_three_different_looks_each_fill_most_of_their_cell_diamond(self):
        self.assertEqual((self.width, self.height), (192, 96))
        for top, least in ((0, 0.75), (32, 0.45), (64, 0.75)):
            looks = set()
            for left in (0, 64, 128):
                cell = [row[left:left + 64] for row in self.rows[top:top + 32]]
                looks.add(tuple(pixel for row in cell for pixel in row))
                filled = 0
                for y, row in enumerate(cell):
                    for x, pixel in enumerate(row):
                        if abs(x + 0.5 - 32) / 32 + abs(y + 0.5 - 16) / 16 > 1:
                            self.assertEqual(pixel[3], 0, (left + x, top + y))
                        filled += pixel[3] > 0
                self.assertGreaterEqual(filled / (64 * 32 / 2), least, (left, top))
            self.assertEqual(len(looks), 3, top)


if __name__ == "__main__":
    unittest.main()
