"""The title night camp art (docs/design/pixel-art.md, UI 절): regenerated from the script, master palette, hard alpha."""

import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/ui/art/sources/draw_title_scene.py"
ART = ROOT / "scenes/ui/art/title"
SIZES = {"sky": (640, 126), "moon": (30, 30), "clouds": (640, 100), "land": (640, 128), "ground": (640, 222),
         "tent": (100, 72), "log": (52, 22), "pit_back": (48, 30), "pit_front": (48, 30), "flame": (480, 56)}
# The flame and the glowing log ends are the documented exception to the master palette.
EMBER = {tuple(bytes.fromhex(c)) for c in ("a8321f", "e0662a")}

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_normalize_terrain import read_rgba_png  # noqa: E402
from test_master_palette import read_hex  # noqa: E402


@unittest.skipUnless(importlib.util.find_spec("PIL"), "Pillow가 없으면 그림을 다시 만들 수 없음")
class RegenerateTest(unittest.TestCase):
    def test_committed_art_matches_the_script_and_the_floor_tiles(self):
        with tempfile.TemporaryDirectory() as output:
            subprocess.run([sys.executable, str(GENERATOR), output], check=True, capture_output=True)
            self.assertEqual({path.stem for path in Path(output).glob("*.png")}, set(SIZES))
            for name in SIZES:
                self.assertEqual(read_rgba_png(Path(output) / f"{name}.png"), read_rgba_png(ART / f"{name}.png"), name)


class CommittedArtTest(unittest.TestCase):
    """File checks that run without Pillow, so CI always runs them."""

    def test_sizes_alpha_and_palette(self):
        palette = {tuple(bytes.fromhex(value[1:]))
                   for value in read_hex(ROOT / "scenes/combat/art/sources/palettes/master_palette.hex")}
        for name, size in SIZES.items():
            with self.subTest(name):
                width, height, rows = read_rgba_png(ART / f"{name}.png")
                self.assertEqual((width, height), size)
                pixels = {pixel for row in rows for pixel in row}
                self.assertLessEqual({pixel[3] for pixel in pixels}, {0, 255})
                allowed = palette | EMBER if name in ("flame", "pit_front") else palette
                self.assertEqual({pixel[:3] for pixel in pixels if pixel[3]} - allowed, set())


if __name__ == "__main__":
    unittest.main()
