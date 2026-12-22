"""Seam A: the public CLI of scenes/combat/art/sources/effects/draw_mage_effects.py (docs/planning/dev-request-mage-sprite.md 3-5)."""

from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/effects/draw_mage_effects.py"
RECORD = ROOT / "scenes/combat/art/sources/effects/mage_effect_generation.json"
COMMITTED = ROOT / "scenes/combat/art/effects"
EFFECTS = {
    "keystone": (8, (32, 32)),
    "fissure_open": (8, (64, 64)),
    "fissure_close": (8, (64, 64)),
}
# glow folder -> frame count (#967): one colour, soft alpha, drawn with additive blending
GLOWS = {"fissure_open_glow": 8, "fissure_close_glow": 8}
MARGIN = 2


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


def names(count):
    return ["%03d.png" % index for index in range(count)]


class DrawMageEffectsTest(unittest.TestCase):
    def test_writes_exactly_the_effect_and_glow_folders_with_their_frames(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            self.assertEqual(sorted(path.name for path in Path(output).iterdir()), sorted([*EFFECTS, *GLOWS]))
            for folder, count in [*((folder, count) for folder, (count, _) in EFFECTS.items()), *GLOWS.items()]:
                found = sorted(path.name for path in (Path(output) / folder).iterdir())
                self.assertEqual(found, names(count), folder)

    def test_same_command_writes_same_bytes(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            run_generator(Path(first))
            run_generator(Path(second))
            for folder, (count, _) in EFFECTS.items():
                for name in names(count):
                    self.assertEqual((Path(first) / folder / name).read_bytes(),
                                     (Path(second) / folder / name).read_bytes(), (folder, name))

    def test_frames_have_the_recorded_size_rgba_hard_alpha_and_margin(self):
        record = json.loads(RECORD.read_text())
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder, (count, size) in EFFECTS.items():
                for index, name in enumerate(names(count)):
                    # The crack itself is drawn by the game, so a fissure frame without debris is empty.
                    empty = record["effects"][folder]["frames"][index]["brief"].startswith("Empty")
                    width, height, rows = read_rgba(Path(output) / folder / name)
                    self.assertEqual((width, height), size, (folder, name))
                    alphas = {pixel[3] for row in rows for pixel in row}
                    self.assertTrue(alphas <= {0, 255}, (folder, name))
                    self.assertEqual(255 in alphas, not empty, (folder, name))
                    for y, row in enumerate(rows):
                        for x, pixel in enumerate(row):
                            if pixel[3] and not (MARGIN <= x < width - MARGIN and MARGIN <= y < height - MARGIN):
                                self.fail("margin: %s/%s (%d, %d)" % (folder, name, x, y))

    def test_colors_stay_inside_the_recorded_palette(self):
        record = json.loads(RECORD.read_text())
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder, (count, _) in EFFECTS.items():
                palette = {tuple(color) for color in record["effects"][folder]["palette"]}
                self.assertTrue(palette, folder)
                for name in names(count):
                    _, _, rows = read_rgba(Path(output) / folder / name)
                    for row in rows:
                        for red, green, blue, alpha in row:
                            if alpha:
                                self.assertIn((red, green, blue), palette, (folder, name))

    def test_glows_of_neighbouring_cells_add_up_to_one_even_beam(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder, count in GLOWS.items():
                for name in names(count):
                    _, _, rows = read_rgba(Path(output) / folder / name)
                    # The next cell of the crack is 32 pixels right and 16 down. Follow the seam from one middle to the next.
                    beam = [rows[44 + step][32 + step * 2][3] + rows[28 + step][step * 2][3] for step in range(1, 16)]
                    self.assertGreater(min(beam), 0, (folder, name))
                    self.assertLessEqual(max(beam) - min(beam), 2, (folder, name))

    def test_record_matches_folders_and_frame_counts(self):
        record = json.loads(RECORD.read_text())
        self.assertEqual(sorted(record["effects"]), sorted(EFFECTS))
        for folder, (count, size) in EFFECTS.items():
            entry = record["effects"][folder]
            self.assertEqual(len(entry["frames"]), count, folder)
            self.assertEqual(entry["canvas"], list(size), folder)

    def test_committed_pngs_equal_the_script_output(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(Path(output))
            for folder, count in [*((folder, count) for folder, (count, _) in EFFECTS.items()), *GLOWS.items()]:
                for name in names(count):
                    committed = COMMITTED / folder / name
                    self.assertTrue(committed.exists(), (folder, name))
                    self.assertEqual(committed.read_bytes(), (Path(output) / folder / name).read_bytes(), (folder, name))


if __name__ == "__main__":
    unittest.main()
