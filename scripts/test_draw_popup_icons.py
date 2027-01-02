"""Seam: the public CLI of scenes/combat/art/sources/icons/draw_popup_icons.py (docs/design/pixel-art.md, 팝업 아이콘 절)."""

from pathlib import Path
import json
import re
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/icons/draw_popup_icons.py"
RECORD = ROOT / "scenes/combat/art/sources/icons/popup_icon_generation.json"
COMMITTED = ROOT / "scenes/combat/art/icons/popups"
OUTLINE = (9, 11, 14)
CREAM = (242, 233, 216)
SIZE = 16
UNIT_PALETTE = ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex"
STATUSES = ROOT / "scenes/combat/art/icons/statuses"
# The unit palette has no true green, so these keep the UI green of the hp stat icon.
UI_GREEN = {(56, 132, 62), (112, 199, 109), (178, 240, 174)}
UI_COLORS = {"heal": UI_GREEN, "action": UI_GREEN, "poison_cleared": UI_GREEN}
# Two icons must differ in at least this many shape pixels, so no pair is told apart by color alone.
MIN_SHAPE_DIFFERENCE = 24


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


def record():
    return json.loads(RECORD.read_text())


def ids():
    return [icon["id"] for icon in record()["icons"]]


class DrawPopupIconsTest(unittest.TestCase):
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
        self.assertEqual(sorted(path.name for path in self.output.iterdir()),
                         sorted(f"{name}.png" for name in [*ids(), record()["glow"]["id"]]))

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
        for icon in record()["icons"]:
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
        for icon in record()["icons"]:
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
        """Every popup icon is told apart from the others and from the status icons that popups also use."""
        images = {f"status {path.stem}": read_rgba(path) for path in STATUSES.glob("*.png")}
        self.assertTrue(images)
        images.update(self.images)
        # A cleared icon keeps the silhouette of its status, so compare the outline and slash inside it too.
        shapes = {name: {(x, y, pixel[:3] == OUTLINE, pixel[:3] == CREAM)
                         for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]}
                  for name, (_, _, rows) in images.items()}
        names = list(shapes)
        for index, first in enumerate(names):
            for second in names[index + 1:]:
                self.assertGreaterEqual(len(shapes[first] ^ shapes[second]), MIN_SHAPE_DIFFERENCE, (first, second))

    def test_glow_is_one_color_in_the_recorded_steps(self):
        glow = record()["glow"]
        width, height, rows = read_rgba(self.output / f"{glow['id']}.png")
        self.assertEqual([width, height], glow["canvas"])
        lit = {pixel for row in rows for pixel in row if pixel[3]}
        self.assertEqual({pixel[:3] for pixel in lit}, {tuple(glow["color"])})
        self.assertEqual(sorted(pixel[3] for pixel in lit), glow["alphas"])
        self.assertEqual((COMMITTED / f"{glow['id']}.png").read_bytes(), (self.output / f"{glow['id']}.png").read_bytes())

    def test_record_order_matches_the_game_list(self):
        gd = (ROOT / "scenes/combat/presentation.gd").read_text()
        line = re.search(r"const POPUP_ICONS: Array\[String\] = \[([^\]]*)\]", gd)
        self.assertIsNotNone(line)
        self.assertEqual(re.findall(r'"(\w+)"', line.group(1)), ids())


if __name__ == "__main__":
    unittest.main()
