"""The mage's crust wave effect (docs/design/pixel-art.md, 지각 해일 절)."""

from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
SCRIPT = ART / "sources/effects/draw_crust_wave_effect.py"
RECORD = ART / "sources/effects/crust_wave_effect_generation.json"
UNIT_PALETTE = ART / "sources/palettes/unit_palette.hex"
FRAMES = 8
MARGIN = 2


class CrustWaveEffectTest(unittest.TestCase):
    def test_committed_frames_match_the_script_the_record_and_the_effect_rules(self):
        record = json.loads(RECORD.read_text())["effects"]
        unit = {tuple(bytes.fromhex(line)) for line in UNIT_PALETTE.read_text().split()}
        with tempfile.TemporaryDirectory() as output:
            subprocess.run([sys.executable, "-B", str(SCRIPT), output], check=True, capture_output=True)
            self.assertEqual(sorted(path.name for path in Path(output).iterdir()), sorted(record))
            for folder, entry in record.items():
                names = ["%s/%03d.png" % (folder, index) for index in range(FRAMES)]
                self.assertEqual([frame["file"] for frame in entry["frames"]], names)
                palette = {tuple(colour) for colour in entry["palette"]}
                self.assertLessEqual(palette, unit, folder)
                for name in names:
                    width, height, rows = read_rgba(ART / "effects" / name)
                    # Compressed bytes may differ between zlib builds, so compare the decoded pixels.
                    self.assertEqual((width, height, rows), read_rgba(Path(output) / name), name)
                    self.assertEqual([width, height], entry["canvas"], name)
                    drawn = {(x, y): pixel for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]}
                    self.assertTrue(drawn, name)
                    self.assertEqual({pixel[3] for pixel in drawn.values()}, {255}, name)
                    self.assertLessEqual({pixel[:3] for pixel in drawn.values()}, palette, name)
                    self.assertTrue(all(MARGIN <= x < width - MARGIN and MARGIN <= y < height - MARGIN for x, y in drawn), name)


if __name__ == "__main__":
    unittest.main()
