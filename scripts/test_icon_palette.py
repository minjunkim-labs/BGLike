"""Check the committed #1010 icons against the icon_style.py rules (docs/design/pixel-art.md, 아이콘 공통 규칙)."""

import importlib.util
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
ICONS = ROOT / "scenes/combat/art/icons"
FOLDERS = ("skills", "items", "passives", "stats", "abilities")
PALETTE = {tuple(bytes.fromhex(c)) for c in (ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex").read_text().split()}
# Per-icon exceptions (same sets as draw_stat_icons.UI_COLORS): HP green (mid is CombatUnit.HEAL_COLOR) only in hp,
# AC sky only in ac and movement.
HP_GREEN = {tuple(bytes.fromhex(c)) for c in ("38843e", "70c76d", "b2f0ae")}
AC_SKY = {tuple(bytes.fromhex(c)) for c in ("2280c4", "5cc8ff", "baecff")}
UI_COLOURS = {"stats/hp.png": HP_GREEN, "stats/ac.png": AC_SKY, "stats/movement.png": AC_SKY}


def icons():
    return sorted(path for folder in FOLDERS for path in (ICONS / folder).glob("*.png"))


class IconFileTest(unittest.TestCase):
    """File checks that run without Pillow, so CI always runs them."""

    def test_all_folders_have_icons(self):
        for folder in FOLDERS:
            self.assertTrue(list((ICONS / folder).glob("*.png")), folder)

    def test_attack_is_the_item_sword(self):
        self.assertEqual((ICONS / "skills/attack.png").read_bytes(), (ICONS / "items/sword.png").read_bytes())

    def test_canvas_sizes(self):
        for path in icons():
            small = path.parent.name == "passives" or path.stem.endswith("_pip")
            header = path.read_bytes()[:24]  # PNG signature, then the IHDR chunk with width and height
            self.assertEqual(header[12:16], b"IHDR", path.relative_to(ICONS).as_posix())
            size = struct.unpack(">II", header[16:24])
            self.assertEqual(size, (32, 32) if small else (48, 48), path.relative_to(ICONS).as_posix())


@unittest.skipUnless(importlib.util.find_spec("PIL"), "Reading the icons requires Pillow")
class IconPaletteTest(unittest.TestCase):
    def test_pixels_are_palette_colours_at_full_alpha(self):
        from PIL import Image

        for path in icons():
            name = path.relative_to(ICONS).as_posix()
            allowed = PALETTE | UI_COLOURS.get(name, set())
            with Image.open(path) as image:
                self.assertEqual(image.mode, "RGBA", name)
                pixels = image.get_flattened_data() if hasattr(image, "get_flattened_data") else image.getdata()
                bad = {pixel for pixel in pixels if pixel[3] and (pixel[3] != 255 or pixel[:3] not in allowed)}
            self.assertEqual(bad, set(), name)


if __name__ == "__main__":
    unittest.main()
