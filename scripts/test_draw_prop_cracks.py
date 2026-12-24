"""The cracked crate and rock wall (docs/design/pixel-art.md, 금 간 상자와 바위벽 절)."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from test_normalize_terrain import read_rgba_png as read_rgba

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
SCRIPT = ART / "sources/draw_prop_cracks.py"
OUTLINE = (9, 11, 14)
# Every picture of a damaged prop, with the whole prop it is drawn over.
PAIRS = {f"props/{act}{prop}_cracked.png": f"props/{act}{prop}.png"
         for act, prop in (("", "crate"), ("", "rock_wall"), ("act2/", "rock_wall"), ("act3/", "rock_wall"))}


class PropCracksTest(unittest.TestCase):
    def test_committed_art_equals_the_script_output(self) -> None:
        with tempfile.TemporaryDirectory() as output:
            subprocess.run([sys.executable, "-B", str(SCRIPT), output], check=True, capture_output=True)
            for name in ("props/crate_cracked.png", "props/rock_wall_cracked.png"):
                # Compressed bytes may differ between zlib builds, so compare the decoded pixels.
                self.assertEqual(read_rgba(Path(output) / name), read_rgba(ART / name), name)

    def test_cracks_keep_the_silhouette_and_the_colours_of_the_prop(self) -> None:
        for cracked, whole in PAIRS.items():
            width, height, rows = read_rgba(ART / cracked)
            whole_width, whole_height, whole_rows = read_rgba(ART / whole)
            self.assertEqual((width, height), (whole_width, whole_height), cracked)
            self.assertEqual([[p[3] for p in row] for row in rows], [[p[3] for p in row] for row in whole_rows], cracked)
            colours = {p[:3] for row in rows for p in row if p[3]}
            self.assertLessEqual(colours, {p[:3] for row in whole_rows for p in row if p[3]}, cracked)

    def test_cracks_are_wide_enough_to_read_in_the_game(self) -> None:
        for cracked, whole in PAIRS.items():
            rows, whole_rows = read_rgba(ART / cracked)[2], read_rgba(ART / whole)[2]
            dark = {(x, y) for y, row in enumerate(rows) for x, p in enumerate(row)
                    if p[3] and p[:3] == OUTLINE and whole_rows[y][x][:3] != OUTLINE}
            body = sum(1 for row in rows for p in row if p[3])
            self.assertGreater(len(dark) / body, 0.06, cracked)
            blocks = sum(1 for x, y in dark if {(x + 1, y), (x, y + 1), (x + 1, y + 1)} <= dark)
            self.assertGreater(blocks / len(dark), 0.3, f"{cracked}: cracks are hairlines")


if __name__ == "__main__":
    unittest.main()
