"""The committed result window art (docs/design/pixel-art.md UI, #1083).

draw_result_art.py needs Pillow, which CI does not install, so this checks the committed PNGs instead of running it.
"""

from pathlib import Path
import json
import unittest

from test_normalize_terrain import read_rgba_png

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/ui/art/result"
RECORD = ROOT / "scenes/ui/art/sources/result_art_generation.json"
UNIT_PALETTE = ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex"
OUTLINE = (9, 11, 14)
OUTCOMES = ("victory", "defeat", "graduated")
# Two emblems must differ in at least this many shape pixels, so no pair is told apart by color alone.
MIN_SHAPE_DIFFERENCE = 300


class ResultArtTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.record = json.loads(RECORD.read_text())
        cls.emblems = {name: read_rgba_png(ART / f"{name}.png") for name in OUTCOMES}
        cls.glows = {name: read_rgba_png(ART / f"{name}_glow.png") for name in OUTCOMES}

    def test_files_match_the_record(self):
        self.assertEqual(sorted(path.name for path in ART.glob("*.png")), sorted(self.record["files"]))
        for images, key in ((self.emblems, "emblem_size"), (self.glows, "glow_size")):
            for name, (width, height, _) in images.items():
                self.assertEqual([width, height], self.record["spec"][key], name)

    def test_emblems_use_the_unit_palette_with_hard_alpha(self):
        palette = {tuple(bytes.fromhex(line)) for line in UNIT_PALETTE.read_text().split()}
        for name, (_, _, rows) in self.emblems.items():
            pixels = {pixel for row in rows for pixel in row}
            self.assertEqual({pixel[3] for pixel in pixels}, {0, 255}, name)
            self.assertLessEqual({pixel[:3] for pixel in pixels if pixel[3]}, palette, name)

    def test_emblem_silhouettes_are_outlined(self):
        for name, (width, height, rows) in self.emblems.items():
            for y in range(1, height - 1):
                for x in range(1, width - 1):
                    if rows[y][x][3] and not all(rows[ny][nx][3] for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                        self.assertEqual(rows[y][x][:3], OUTLINE, (name, x, y))

    def test_outcomes_differ_by_shape(self):
        masks = {name: {(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]}
                 for name, (_, _, rows) in self.emblems.items()}
        for first, second in (("victory", "defeat"), ("victory", "graduated"), ("defeat", "graduated")):
            self.assertGreaterEqual(len(masks[first] ^ masks[second]), MIN_SHAPE_DIFFERENCE, (first, second))

    def test_glow_is_one_color_in_flat_steps(self):
        for name, (width, height, rows) in self.glows.items():
            seen = {pixel for row in rows for pixel in row if pixel[3]}
            self.assertEqual(len({pixel[:3] for pixel in seen}), 1, name)
            self.assertEqual(len({pixel[3] for pixel in seen}), self.record["spec"]["glow_steps"], name)
            self.assertTrue(all(row[0][3] == 0 and row[width - 1][3] == 0 for row in rows), name)
            self.assertGreater(rows[height // 2][width // 2][3], 0, name)


if __name__ == "__main__":
    unittest.main()
