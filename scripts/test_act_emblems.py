"""The committed act emblems (docs/design/pixel-art.md, 막 문양).

draw_act_emblems.py needs Pillow, so this checks the committed PNGs instead of running it and works without Pillow.
"""

from pathlib import Path
import json
import unittest

from test_normalize_terrain import read_rgba_png

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/ui/art/acts"
RECORD = ROOT / "scenes/ui/art/sources/act_emblem_generation.json"
MASTER_PALETTE = ROOT / "scenes/combat/art/sources/palettes/master_palette.hex"
OUTLINE = (9, 11, 14)
# Any two acts must differ in at least this share of their shape pixels, so no pair is told apart by color alone.
MIN_SHAPE_DIFFERENCE = 0.35


class ActEmblemsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.record = json.loads(RECORD.read_text())
        cls.images = {path.stem: read_rgba_png(path) for path in ART.glob("*.png")}

    def test_files_match_the_record(self):
        self.assertEqual(sorted(f"{name}.png" for name in self.images), sorted(self.record["files"]))
        for name, (width, height, _) in self.images.items():
            key = "small_size" if name.endswith("_small") else "size"
            self.assertEqual([width, height], self.record["spec"][key], name)

    def test_emblems_use_the_master_palette_with_hard_alpha(self):
        palette = {tuple(bytes.fromhex(line)) for line in MASTER_PALETTE.read_text().split()}
        for name, (_, _, rows) in self.images.items():
            pixels = {pixel for row in rows for pixel in row}
            self.assertEqual({pixel[3] for pixel in pixels}, {0, 255}, name)
            self.assertLessEqual({pixel[:3] for pixel in pixels if pixel[3]}, palette, name)

    def test_silhouettes_are_outlined_and_not_cut_by_the_canvas(self):
        for name, (width, height, rows) in self.images.items():
            for y in range(height):
                for x in range(width):
                    edge = any(not (0 <= nx < width and 0 <= ny < height) or not rows[ny][nx][3]
                               for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
                    if rows[y][x][3] and edge:
                        self.assertEqual(rows[y][x][:3], OUTLINE, (name, x, y))

    def test_acts_differ_by_shape(self):
        masks = {name: {(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]}
                 for name, (_, _, rows) in self.images.items()}
        for suffix in ("", "_small"):
            for first, second in (("act1", "act2"), ("act1", "act3"), ("act2", "act3")):
                a, b = masks[first + suffix], masks[second + suffix]
                self.assertGreaterEqual(len(a ^ b) / len(a | b), MIN_SHAPE_DIFFERENCE, (first, second, suffix))


if __name__ == "__main__":
    unittest.main()
