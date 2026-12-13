"""Check the committed unit frames against the pixel rules of normalize_units.py (docs/design/pixel-art.md, #959)."""

import importlib.util
import json
from pathlib import Path
import unittest

from test_normalize_terrain import read_rgba_png

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "scenes/combat/art/sources"
UNITS = ROOT / "scenes/combat/art/units"
spec = importlib.util.spec_from_file_location("unit_rim", SOURCES / "unit_rim.py")
unit_rim = importlib.util.module_from_spec(spec)
spec.loader.exec_module(unit_rim)


class NormalizeUnitsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        manifest = json.loads((SOURCES / "unit_generation.json").read_text(encoding="utf-8"))
        cls.resampling = manifest["normalization"]["resampling"]
        cls.unit_ids = [unit["id"] for unit in manifest["units"]]

    def test_every_unit_has_twelve_frames(self) -> None:
        self.assertEqual(len(self.unit_ids), 12)
        for unit_id in self.unit_ids:
            self.assertEqual(len(list((UNITS / unit_id).rglob("*.png"))), 12, unit_id)

    def test_frames_follow_canvas_palette_and_outline_rules(self) -> None:
        outline = tuple(self.resampling["outline"])
        for unit_id in self.unit_ids:
            colours = set()
            for path in sorted((UNITS / unit_id).rglob("*.png")):
                name = str(path.relative_to(UNITS))
                width, height, rows = read_rgba_png(path)
                self.assertEqual((width, height), (64, 64), name)
                self.assertEqual(rows[0][0][3], 0, name)
                self.assertTrue({pixel[3] for row in rows for pixel in row} <= {0, 255}, name)
                opaque_rows = [y for y, row in enumerate(rows) if any(pixel[3] for pixel in row)]
                self.assertTrue(opaque_rows, name)
                self.assertLessEqual(opaque_rows[-1], 55, f"pivot row 56 and below stay transparent: {name}")
                for y, row in enumerate(rows):
                    for x, (r, g, b, a) in enumerate(row):
                        if not a:
                            continue
                        colours.add((r, g, b))
                        edge = any(not (0 <= x + dx < 64 and 0 <= y + dy < 64) or not rows[y + dy][x + dx][3]
                                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                        if edge:
                            expected = {outline, unit_rim.RIM_COLOR} if unit_id in unit_rim.RIM_UNITS else {outline}
                            self.assertIn((r, g, b), expected, f"silhouette edge ({x},{y}) of {name}")
            self.assertIn(outline, colours, unit_id)
            colours.discard(unit_rim.RIM_COLOR if unit_id in unit_rim.RIM_UNITS else None)
            self.assertLessEqual(len(colours), self.resampling["max_colours"], unit_id)
            for pin in self.resampling["pins"].get(unit_id, []):
                self.assertIn(tuple(pin), colours, f"pinned accent survives in {unit_id}")


if __name__ == "__main__":
    unittest.main()
