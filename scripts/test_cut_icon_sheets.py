"""Check the icons cut from the generated sheets: same input, same files, one dot size and one outline."""

import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "scenes/combat/art/sources/icons"
ICONS = ROOT / "scenes/combat/art/icons"
OUTLINE = (9, 11, 14, 255)
RECORD = json.loads((SOURCES / "icon_sheets.json").read_text(encoding="utf-8"))
FILES = [name for sheet in RECORD["sheets"] + RECORD["again"] for icon in sheet["icons"] for name in [*icon["files"], icon.get("used")] if name]


class SheetRecordTest(unittest.TestCase):
    def test_colours_are_palette_colours(self):
        palette = set((SOURCES.parent / "palettes/unit_palette.hex").read_text(encoding="utf-8").upper().split())
        used = set()
        for name, colors in RECORD["materials"].items():
            used.update(colors.values() if name == "letters" else colors)
        for sheet in RECORD["sheets"] + RECORD["again"]:
            for icon in sheet["icons"]:
                used.update(dot[-1] for dot in icon.get("touch", []) if dot[-1])
        self.assertEqual(used - palette, set())

    def test_every_sheet_names_eight_pictures_and_each_file_once(self):
        for sheet in RECORD["sheets"]:
            self.assertTrue((SOURCES / "sheets" / sheet["file"]).is_file(), sheet["file"])
            self.assertEqual(len(sheet["icons"]), 8, sheet["file"])
        self.assertEqual(len(FILES), len(set(FILES)))

    def test_no_drawing_script_makes_the_same_file(self):
        for script, folder in (("skill", "skills"), ("item", "items")):
            record = json.loads((SOURCES / f"{script}_icon_generation.json").read_text(encoding="utf-8"))
            for icon in record["icons"]:
                self.assertNotIn(f"{folder}/{icon['id']}.png", FILES)


@unittest.skipUnless(importlib.util.find_spec("PIL"), "Cutting the sheets requires Pillow")
class CutIconTest(unittest.TestCase):
    def test_the_script_gives_the_committed_pictures(self):
        from PIL import Image

        with tempfile.TemporaryDirectory() as output:
            subprocess.run([sys.executable, "-I", str(SOURCES / "cut_icon_sheets.py"), output], check=True, capture_output=True)
            for name in FILES:
                with Image.open(Path(output) / name) as made, Image.open(ICONS / name) as kept:
                    self.assertEqual((made.size, made.tobytes()), (kept.size, kept.tobytes()), name)

    def test_dots_are_two_pixels_wide_and_the_outline_is_closed(self):
        from PIL import Image

        for name in FILES:
            with Image.open(ICONS / name) as image:
                small = image.resize((image.width // 2, image.height // 2), Image.Resampling.NEAREST)
                self.assertEqual(small.resize(image.size, Image.Resampling.NEAREST).tobytes(), image.tobytes(), name)
                for y in range(small.height):
                    for x in range(small.width):
                        color = small.getpixel((x, y))
                        if color[3] and color != OUTLINE:
                            for p in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                                inside = 0 <= p[0] < small.width and 0 <= p[1] < small.height
                                self.assertTrue(inside and small.getpixel(p)[3], (name, x, y))


if __name__ == "__main__":
    unittest.main()
