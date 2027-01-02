"""Seam A: the public CLI of scenes/combat/art/sources/terrain/draw_cliff_colors.py."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/terrain/draw_cliff_colors.py"
PALETTE = ROOT / "scenes/combat/art/sources/palettes/master_palette.hex"
COMMITTED = ROOT / "scenes/combat/art/terrain/cliff_colors.png"


class DrawCliffColorsTest(unittest.TestCase):
    def test_writes_the_committed_bytes_in_master_palette_colours(self):
        with tempfile.TemporaryDirectory() as folder:
            subprocess.run([sys.executable, str(GENERATOR), folder], check=True, capture_output=True)
            made = Path(folder) / COMMITTED.name
            self.assertEqual(made.read_bytes(), COMMITTED.read_bytes())
            width, height, rows = read_rgba(made)
        self.assertEqual((width, height), (6, 4))
        palette = {tuple(bytes.fromhex(line.lstrip("#"))) for line in PALETTE.read_text().split()}
        self.assertLessEqual({pixel[:3] for row in rows for pixel in row if pixel[3]}, palette)


if __name__ == "__main__":
    unittest.main()
