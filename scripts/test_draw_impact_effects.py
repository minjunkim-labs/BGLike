"""Seam: the public CLI of scenes/combat/art/sources/effects/draw_impact_effects.py (docs/design/pixel-art.md, 착지 먼지와 파편 절)."""

from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/effects/draw_impact_effects.py"
RECORD = ROOT / "scenes/combat/art/sources/effects/impact_effect_generation.json"
COMMITTED = ROOT / "scenes/combat/art/effects"
PALETTE = ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex"
FRAMES = 8
FOLDERS = ["land", "stone_break", "stone_chip", "wood_break", "wood_chip"]
SIZE = (64, 64)
MARGIN = 2
NAMES = ["%03d.png" % index for index in range(FRAMES)]


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


class DrawImpactEffectsTest(unittest.TestCase):
    def test_writes_the_five_impact_folders_with_eight_frames(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            self.assertEqual(sorted(path.name for path in Path(output).iterdir()), FOLDERS)
            for folder in FOLDERS:
                self.assertEqual(sorted(path.name for path in (Path(output) / folder).iterdir()), NAMES, folder)

    def test_same_command_writes_same_bytes(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            run_generator(Path(first))
            run_generator(Path(second))
            for folder in FOLDERS:
                for name in NAMES:
                    self.assertEqual((Path(first) / folder / name).read_bytes(),
                                     (Path(second) / folder / name).read_bytes(), (folder, name))

    def test_frames_have_the_recorded_size_rgba_hard_alpha_and_margin(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder in FOLDERS:
                for name in NAMES:
                    width, height, rows = read_rgba(Path(output) / folder / name)
                    self.assertEqual((width, height), SIZE, (folder, name))
                    alphas = {pixel[3] for row in rows for pixel in row}
                    self.assertTrue(alphas <= {0, 255}, (folder, name))
                    self.assertIn(255, alphas, (folder, name))
                    for y, row in enumerate(rows):
                        for x, pixel in enumerate(row):
                            if pixel[3] and not (MARGIN <= x < width - MARGIN and MARGIN <= y < height - MARGIN):
                                self.fail("margin: %s/%s (%d, %d)" % (folder, name, x, y))

    def test_colors_stay_inside_the_record_and_the_unit_palette(self):
        record = json.loads(RECORD.read_text())
        unit = {tuple(int(line[i:i + 2], 16) for i in (0, 2, 4))
                for line in PALETTE.read_text().split() if line}
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder in FOLDERS:
                palette = {tuple(color) for color in record["effects"][folder]["palette"]}
                self.assertTrue(palette and palette <= unit, folder)
                for name in NAMES:
                    _, _, rows = read_rgba(Path(output) / folder / name)
                    for row in rows:
                        for red, green, blue, alpha in row:
                            if alpha:
                                self.assertIn((red, green, blue), palette, (folder, name))

    def test_record_matches_folders_and_frame_counts(self):
        record = json.loads(RECORD.read_text())
        self.assertEqual(sorted(record["effects"]), FOLDERS)
        for folder in FOLDERS:
            self.assertEqual(len(record["effects"][folder]["frames"]), FRAMES, folder)
            self.assertEqual(record["effects"][folder]["canvas"], list(SIZE), folder)

    def test_frame_counts_match_the_game_table(self):
        gd = (ROOT / "scenes/combat/hit_effects.gd").read_text()
        start = gd.index("const IMPACT_FRAME_COUNTS")
        line = gd[start:gd.index("\n", start)]
        for folder in FOLDERS:
            self.assertRegex(line, r'"%s": %d\b' % (folder, FRAMES), folder)

    def test_committed_pngs_equal_the_script_output(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder in FOLDERS:
                for name in NAMES:
                    committed = COMMITTED / folder / name
                    self.assertTrue(committed.exists(), (folder, name))
                    self.assertEqual(committed.read_bytes(), (Path(output) / folder / name).read_bytes(), (folder, name))


if __name__ == "__main__":
    unittest.main()
