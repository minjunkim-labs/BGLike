"""Seam: the public CLI of scenes/combat/art/sources/icons/draw_status_icons.py (docs/design/pixel-art.md, 상태 아이콘 절)."""

from pathlib import Path
import json
import re
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/icons/draw_status_icons.py"
RECORD = ROOT / "scenes/combat/art/sources/icons/status_icon_generation.json"
COMMITTED = ROOT / "scenes/combat/art/icons/statuses"
OUTLINE = (9, 11, 14)
SIZE = 16
UNIT_PALETTE = ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex"
# The unit palette has no true green or sky, so these keep the UI colors of the hp and ac stat icons (#1040).
UI_COLORS = {
    "poison": {(56, 132, 62), (112, 199, 109), (178, 240, 174)},
    "shield": {(34, 128, 196), (92, 200, 255), (186, 236, 255)},
    "water": {(34, 128, 196), (92, 200, 255), (186, 236, 255)},
}
# Two icons must differ in at least this many shape pixels, so no pair is told apart by color alone.
MIN_SHAPE_DIFFERENCE = 24


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


def record():
    return json.loads(RECORD.read_text())


def icons():
    """The icons over units, then the ones only the unit card shows."""
    return record()["icons"] + record()["panel_icons"]


def ids():
    return [icon["id"] for icon in icons()]


class DrawStatusIconsTest(unittest.TestCase):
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

    def test_icons_are_16px_rgba_with_hard_alpha(self):
        for name, (width, height, rows) in self.images.items():
            self.assertEqual((width, height), (SIZE, SIZE), name)
            alphas = {pixel[3] for row in rows for pixel in row}
            self.assertEqual(alphas, {0, 255}, name)

    def test_colors_stay_inside_the_recorded_palette(self):
        for icon in icons():
            palette = {tuple(color) for color in icon["palette"]}
            self.assertIn(OUTLINE, palette, icon["id"])
            self.assertLessEqual(len(palette), 16, icon["id"])
            _, _, rows = self.images[icon["id"]]
            used = {pixel[:3] for row in rows for pixel in row if pixel[3]}
            self.assertEqual(used, palette, icon["id"])

    def test_colors_come_from_the_unit_palette(self):
        lines = UNIT_PALETTE.read_text().split()
        unit = {tuple(bytes.fromhex(line)) for line in lines}
        self.assertEqual(len(unit), 32)
        for icon in icons():
            extra = {tuple(color) for color in icon["palette"]} - unit
            self.assertEqual(extra, UI_COLORS.get(icon["id"], set()), icon["id"])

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

    def test_shapes_differ_without_color(self):
        masks = {name: {(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]}
                 for name, (_, _, rows) in self.images.items()}
        names = list(masks)
        for index, first in enumerate(names):
            for second in names[index + 1:]:
                self.assertGreaterEqual(len(masks[first] ^ masks[second]), MIN_SHAPE_DIFFERENCE, (first, second))

    def test_record_order_matches_the_game_order_harmful_first(self):
        gd = (ROOT / "scenes/combat/unit.gd").read_text()
        line = re.search(r"const STATUS_ICON_ORDER: Array\[String\] = \[([^\]]*)\]", gd)
        self.assertIsNotNone(line)
        self.assertEqual(re.findall(r'"(\w+)"', line.group(1)), [icon["id"] for icon in record()["icons"]])
        harmful = [icon["harmful"] for icon in record()["icons"]]
        self.assertEqual(harmful, sorted(harmful, reverse=True))


if __name__ == "__main__":
    unittest.main()
