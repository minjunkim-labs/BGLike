"""The mage's rock wall art: the pillar prop and its rise and break effects (docs/design/pixel-art.md, 바위벽 기둥 절)."""

from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
PROP_SCRIPT = ART / "sources/draw_rock_wall.py"
EFFECT_SCRIPT = ART / "sources/effects/draw_rock_wall_effects.py"
EFFECT_RECORD = ART / "sources/effects/rock_wall_effect_generation.json"
UNIT_PALETTE = ART / "sources/palettes/unit_palette.hex"
OUTLINE = (9, 11, 14)
FRAMES = 8
MARGIN = 2
# The cell is 64x32 with its front corner on the pivot, 8 px above the bottom of the 64x80 canvas.
CENTRE_X, CENTRE_Y = 32, 56


def run(script, output):
    subprocess.run([sys.executable, "-B", str(script), str(output)], check=True, capture_output=True)


def luma(pixel):
    return 0.299 * pixel[0] + 0.587 * pixel[1] + 0.114 * pixel[2]


class RockWallPropTest(unittest.TestCase):
    def setUp(self):
        self.width, self.height, self.rows = read_rgba(ART / "props/rock_wall.png")

    def test_committed_prop_equals_the_script_output(self):
        with tempfile.TemporaryDirectory() as output:
            run(PROP_SCRIPT, output)
            # Compressed bytes may differ between zlib builds, so compare the decoded pixels.
            self.assertEqual(read_rgba(Path(output) / "props/rock_wall.png"), (self.width, self.height, self.rows))

    def test_base_stays_inside_the_cell_and_is_centred_on_it(self):
        solid = [(x, y) for y, row in enumerate(self.rows) for x, pixel in enumerate(row) if pixel[3]]
        for x, y in solid:
            if y >= CENTRE_Y:
                reach = abs(x + 0.5 - CENTRE_X) / 32 + (y + 0.5 - CENTRE_Y) / 16
                self.assertLessEqual(reach, 1, (x, y))
        # Above the soil only the pillar is left: it fills most of the cell and leans to neither side.
        pillar = [x for x, y in solid if 24 <= y < 44]
        self.assertGreaterEqual(max(pillar) - min(pillar) + 1, 46)
        self.assertEqual(min(pillar), self.width - 1 - max(pillar))

    def test_left_face_is_clearly_brighter_than_the_right_face(self):
        def mean(columns):
            values = [luma(row[x]) for row in self.rows[40:56] for x in columns if row[x][:3] != OUTLINE]
            return sum(values) / len(values)

        self.assertGreater(mean(range(12, 30)), mean(range(35, 53)) * 1.4)


class RockWallEffectsTest(unittest.TestCase):
    def test_committed_frames_match_the_script_the_record_and_the_effect_rules(self):
        record = json.loads(EFFECT_RECORD.read_text())["effects"]
        unit = {tuple(bytes.fromhex(line)) for line in UNIT_PALETTE.read_text().split()}
        with tempfile.TemporaryDirectory() as output:
            run(EFFECT_SCRIPT, output)
            self.assertEqual(sorted(path.name for path in Path(output).iterdir()), sorted(record))
            for folder, entry in record.items():
                names = ["%s/%03d.png" % (folder, index) for index in range(FRAMES)]
                self.assertEqual([frame["file"] for frame in entry["frames"]], names)
                palette = {tuple(colour) for colour in entry["palette"]}
                self.assertLessEqual(palette, unit, folder)
                for name in names:
                    width, height, rows = read_rgba(ART / "effects" / name)
                    self.assertEqual((width, height, rows), read_rgba(Path(output) / name), name)
                    self.assertEqual([width, height], entry["canvas"], name)
                    drawn = {(x, y): pixel for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]}
                    self.assertTrue(drawn, name)
                    self.assertEqual({pixel[3] for pixel in drawn.values()}, {255}, name)
                    self.assertLessEqual({pixel[:3] for pixel in drawn.values()}, palette, name)
                    # Canvas.put drops what leaves the margin, so a cut shape shows as colour on the last kept line.
                    cut = [xy for xy, pixel in drawn.items() if pixel[:3] != OUTLINE
                           and (xy[0] in (MARGIN, width - 1 - MARGIN) or xy[1] in (MARGIN, height - 1 - MARGIN))]
                    self.assertEqual(cut, [], name)


if __name__ == "__main__":
    unittest.main()
