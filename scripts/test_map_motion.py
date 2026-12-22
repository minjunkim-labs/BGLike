"""Water and tree motion (#1048): shader colours stay in the master palette and the sway never clips the tree art."""

from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_master_palette import read_hex  # noqa: E402
from test_normalize_terrain import read_rgba_png  # noqa: E402

TREES = ("props/tree.png", "props/act2/tree.png", "props/act3/tree.png")


class MapMotionTest(unittest.TestCase):
    def test_water_colours_are_master_palette_colours(self) -> None:
        shader = (ART / "terrain_detail.gdshader").read_text(encoding="utf-8")
        colours = re.findall(r"uniform vec4 (water_\w+) : source_color = vec4\(([\d., ]+)\);", shader)
        self.assertEqual(len(colours), 4)
        palette = set(read_hex(ART / "sources/palettes/master_palette.hex"))
        for name, value in colours:
            channels = [round(float(part) * 255) for part in value.split(",")]
            self.assertIn("#%02X%02X%02X" % tuple(channels[:3]), palette, name)

    def test_tree_sway_stays_inside_the_canvas_and_above_the_trunk_base(self) -> None:
        shader = (ART / "tree_sway.gdshader").read_text(encoding="utf-8")
        rows = {name: float(value) for name, value in re.findall(r"const float (\w+_ROW) = ([\d.]+);", shader)}
        sway = re.search(r"const TREE_SWAY[^\n]*", (ART.parent / "map.gd").read_text(encoding="utf-8"))
        reach = max(int(value) for value in re.findall(r"Vector2\((\d+),", sway.group()))
        for relative in TREES:
            width, _, pixels = read_rgba_png(ART / relative)
            opaque = [(x, y) for y, row in enumerate(pixels) for x, pixel in enumerate(row) if pixel[3]]
            self.assertGreaterEqual(min(x for x, _ in opaque), reach, relative)
            self.assertLess(max(x for x, _ in opaque) + reach, width, relative)
            self.assertEqual(min(y for _, y in opaque), rows["TOP_ROW"], relative)
            # The lowest trunk rows and the roots never move, so the tree stays planted on its tile.
            self.assertGreaterEqual(max(y for _, y in opaque) - rows["ROOT_ROW"], 12, relative)


if __name__ == "__main__":
    unittest.main()
