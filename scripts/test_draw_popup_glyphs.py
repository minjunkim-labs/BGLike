"""Seam: the public CLI of scenes/combat/art/sources/popups/draw_popup_glyphs.py (docs/design/pixel-art.md, 팝업 숫자와 글자 절)."""

from pathlib import Path
import json
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/popups/draw_popup_glyphs.py"
RECORD = ROOT / "scenes/combat/art/sources/popups/popup_glyph_generation.json"
COMMITTED = ROOT / "scenes/combat/art/popups"
GAME = ROOT / "scenes/combat/popup.gd"
OUTLINE = (9, 11, 14)
PALETTE = {tuple(bytes.fromhex(line)) for line in (ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex").read_text().split()}
# The unit palette has no true green, so healing keeps the UI green of the hp stat icon.
UI_GREEN = {(112, 199, 109), (178, 240, 174)}


class DrawPopupGlyphsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls._output = tempfile.TemporaryDirectory()
        cls.output = Path(cls._output.name)
        subprocess.run([sys.executable, str(GENERATOR), str(cls.output)], check=True, capture_output=True)
        cls.table = json.loads((cls.output / "glyphs.json").read_text(encoding="utf-8"))
        cls.sheets = json.loads(RECORD.read_text(encoding="utf-8"))["sheets"]
        cls.images = {name: read_rgba(cls.output / f"{name}.png") for name in cls.sheets}

    @classmethod
    def tearDownClass(cls):
        cls._output.cleanup()

    def cells(self, name):
        """(row, column, drawn pixels) of every cell of a glyph sheet."""
        _, _, rows = self.images[name]
        width, height = self.sheets[name]["cell"]
        for row in range(len(self.sheets[name]["rows"])):
            for column in range(len(self.sheets[name]["chars"])):
                yield row, column, {(x, y): rows[row * height + y][column * width + x][:3]
                                    for y in range(height) for x in range(width) if rows[row * height + y][column * width + x][3]}

    def glyph_sheets(self):
        return [name for name in self.sheets if name != "burst"]

    def test_committed_files_equal_the_script_output(self):
        self.assertEqual(sorted(path.name for path in self.output.iterdir()), sorted(["glyphs.json", *(f"{name}.png" for name in self.sheets)]))
        for path in self.output.iterdir():
            self.assertEqual((COMMITTED / path.name).read_bytes(), path.read_bytes(), path.name)

    def test_record_matches_the_script(self):
        for name, sheet in self.sheets.items():
            width, height, _ = self.images[name]
            self.assertEqual([width, height], sheet["canvas"], name)
        self.assertEqual(list(self.table), self.glyph_sheets())
        for name, entry in self.table.items():
            for key in ("cell", "rows", "chars"):
                self.assertEqual(entry[key], self.sheets[name][key], (name, key))

    def test_colors_are_hard_and_from_the_palette(self):
        for name, (_, _, rows) in self.images.items():
            pixels = {pixel for row in rows for pixel in row}
            self.assertEqual({pixel[3] for pixel in pixels}, {0, 255}, name)
            extra = {pixel[:3] for pixel in pixels if pixel[3]} - PALETTE
            self.assertEqual(extra, UI_GREEN if name == "numbers" else set(), name)

    def test_every_glyph_is_outlined_and_inside_its_cell(self):
        for name in self.glyph_sheets():
            width, height = self.sheets[name]["cell"]
            for row, column, pixels in self.cells(name):
                glyph_width = self.table[name]["widths"][column]
                self.assertEqual(max(x for x, _ in pixels) + 1, glyph_width, (name, row, column))
                self.assertLess(glyph_width, width, (name, row, column))
                self.assertLess(max(y for _, y in pixels), height - 1, (name, row, column))
                for (x, y), color in pixels.items():
                    if any(near not in pixels for near in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                        self.assertEqual(color, OUTLINE, (name, row, column, x, y))

    def test_glyphs_of_a_row_all_differ(self):
        for name in self.glyph_sheets():
            shapes = [frozenset(at for at, color in pixels.items() if color != OUTLINE)
                      for row, _, pixels in self.cells(name) if row == 0]
            self.assertEqual(len(set(shapes)), len(shapes), name)

    def test_game_plays_every_burst_frame(self):
        source = GAME.read_text(encoding="utf-8")
        cell = self.sheets["burst"]["cell"]
        self.assertIn(f"const BURST_CELL: Vector2i = Vector2i({cell[0]}, {cell[1]})", source)
        self.assertIn(f"const BURST_FRAMES: int = {self.sheets['burst']['frames']}", source)


if __name__ == "__main__":
    unittest.main()
