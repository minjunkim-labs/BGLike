"""Seam: the public CLI of scenes/combat/art/sources/icons/draw_reaction_icons.py (docs/design/pixel-art.md, 반응 아이콘 절)."""

from pathlib import Path
import json
import re
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/icons/draw_reaction_icons.py"
RECORD = ROOT / "scenes/combat/art/sources/icons/reaction_icon_generation.json"
COMMITTED = ROOT / "scenes/combat/art/icons/reactions"
UNIT_PALETTE = ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex"
OUTLINE = (9, 11, 14)
SIZE = 20
# Two bubbles must differ in at least this many symbol pixels, so "!", "!!" and "?" are told apart by shape.
MIN_SYMBOL_DIFFERENCE = 6


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


def record():
    return json.loads(RECORD.read_text())


def ids():
    return [icon["id"] for icon in record()["icons"]]


def rgb(value):
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


class DrawReactionIconsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._output = tempfile.TemporaryDirectory()
        cls.output = Path(cls._output.name)
        run_generator(cls.output)
        cls.images = {name: read_rgba(cls.output / f"{name}.png") for name in ids()}

    @classmethod
    def tearDownClass(cls):
        cls._output.cleanup()

    def test_writes_exactly_the_recorded_icons(self):
        self.assertEqual(sorted(path.name for path in self.output.iterdir()), sorted(f"{name}.png" for name in ids()))

    def test_same_command_writes_same_bytes(self):
        with tempfile.TemporaryDirectory() as second:
            run_generator(Path(second))
            for name in ids():
                self.assertEqual((self.output / f"{name}.png").read_bytes(),
                                 (Path(second) / f"{name}.png").read_bytes(), name)

    def test_committed_pngs_equal_the_script_output(self):
        for name in ids():
            committed = COMMITTED / f"{name}.png"
            self.assertTrue(committed.exists(), name)
            self.assertEqual(committed.read_bytes(), (self.output / f"{name}.png").read_bytes(), name)

    def test_icons_are_20px_rgba_with_hard_alpha(self):
        for name, (width, height, rows) in self.images.items():
            self.assertEqual((width, height), (SIZE, SIZE), name)
            self.assertEqual({pixel[3] for row in rows for pixel in row}, {0, 255}, name)

    def test_colors_are_the_recorded_unit_palette_colors(self):
        unit_palette = {rgb(value) for value in UNIT_PALETTE.read_text().split()}
        for icon in record()["icons"]:
            palette = {rgb(value) for value in icon["palette"]}
            self.assertLessEqual(palette, unit_palette, icon["id"])
            self.assertIn(OUTLINE, palette, icon["id"])
            _, _, rows = self.images[icon["id"]]
            used = {pixel[:3] for row in rows for pixel in row if pixel[3]}
            self.assertEqual(used, palette, icon["id"])

    def test_every_silhouette_edge_pixel_is_the_outline(self):
        for name, (_, _, rows) in self.images.items():
            for y in range(SIZE):
                for x in range(SIZE):
                    if not rows[y][x][3]:
                        continue
                    edge = any(not (0 <= nx < SIZE and 0 <= ny < SIZE) or not rows[ny][nx][3]
                               for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
                    if edge:
                        self.assertEqual(rows[y][x][:3], OUTLINE, (name, x, y))

    def test_bubble_symbols_differ_by_shape(self):
        bubble = {rgb("f2e9d8"), rgb("e2d0a0"), OUTLINE}
        symbols = {}
        for name, (_, _, rows) in self.images.items():
            if name == "sweat":
                continue
            symbols[name] = {(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row)
                             if pixel[3] and pixel[:3] not in bubble}
        names = list(symbols)
        self.assertEqual(len(names), 3)
        for index, first in enumerate(names):
            for second in names[index + 1:]:
                self.assertGreaterEqual(len(symbols[first] ^ symbols[second]), MIN_SYMBOL_DIFFERENCE, (first, second))

    def test_record_order_matches_the_game_list(self):
        gd = (ROOT / "scenes/combat/presentation.gd").read_text()
        line = re.search(r"const REACTION_ICONS: Array\[String\] = \[([^\]]*)\]", gd)
        self.assertIsNotNone(line)
        self.assertEqual(re.findall(r'"(\w+)"', line.group(1)), ids())


if __name__ == "__main__":
    unittest.main()
