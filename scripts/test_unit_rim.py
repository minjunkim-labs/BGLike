"""Verify the spider-only top rim (docs/design/pixel-art.md, #912). No Pillow needed."""

import importlib.util
from pathlib import Path
import unittest

SOURCE = Path(__file__).resolve().parents[1] / "scenes/combat/art/sources/unit_rim.py"
spec = importlib.util.spec_from_file_location("unit_rim", SOURCE)
unit_rim = importlib.util.module_from_spec(spec)
spec.loader.exec_module(unit_rim)


class UnitRimTest(unittest.TestCase):
    def test_rim_is_one_pixel_on_top_edge_only(self):
        alpha = [[0, 255, 0], [255, 255, 255], [255, 255, 255]]
        self.assertEqual(sorted(unit_rim.rim_pixels(alpha)), [(0, 1), (1, 0), (2, 1)])
        self.assertEqual(unit_rim.rim_pixels([[255]]), [(0, 0)])

    def test_rim_applies_to_spiders_only(self):
        self.assertEqual(set(unit_rim.RIM_UNITS), {"spiderling", "mother_spider", "fog_spider"})
        self.assertNotIn("warrior", unit_rim.RIM_UNITS)
        self.assertGreater(0.2126 * unit_rim.RIM_COLOR[0] + 0.7152 * unit_rim.RIM_COLOR[1]
                           + 0.0722 * unit_rim.RIM_COLOR[2], 0.6 * 255)


if __name__ == "__main__":
    unittest.main()
