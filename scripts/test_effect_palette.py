"""Every combat effect follows one art rule (docs/design/pixel-art.md, 효과 빛과 빠른 프레임 절).

Reads the committed PNGs of all effect folders and the tables in scenes/combat/hit_effects.gd: unit palette only,
hard alpha, one palette colour per glow layer, and frame counts that match the game.
"""

from pathlib import Path
import re
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
EFFECTS = ROOT / "scenes/combat/art/effects"
GAME = ROOT / "scenes/combat/hit_effects.gd"
UNIT_PALETTE = ROOT / "scenes/combat/art/sources/palettes/unit_palette.hex"
# The arrow is a single hand-placed picture, not an animated effect.
STILLS = {"arrow"}
OUTLINE = (9, 11, 14)
MARGIN = 2
# Debris and dust of #1045 and #1047 fly out of the canvas in their last frame.
LEAVES_CANVAS = {("down", "007.png"), ("stone_break", "007.png"), ("wood_break", "007.png")}

# The game draws the crack of the fissure itself, so frames without debris hold no pixels (mage_effect_generation.json).
EMPTY = {("fissure_open", "000.png"), ("fissure_open", "006.png"), ("fissure_open", "007.png"),
         *(("fissure_close", "%03d.png" % index) for index in range(4))}


def unit_palette():
    return {tuple(bytes.fromhex(line.strip().lstrip("#"))) for line in UNIT_PALETTE.read_text().splitlines() if line.strip()}


def folders():
    return sorted(path.name for path in EFFECTS.iterdir() if path.is_dir() and path.name not in STILLS)


def frames(folder):
    return sorted((EFFECTS / folder).glob("*.png"))


def constant(name):
    source = GAME.read_text()
    match = re.search(r"^const %s: [^=]+= (\{.*?\}|\[.*?\])$" % name, source, re.DOTALL | re.MULTILINE)
    return match.group(1)


def frame_counts():
    tables = ("SKILL_FRAME_COUNTS", "STATUS_FRAME_COUNTS", "DOWN_FRAME_COUNTS", "IMPACT_FRAME_COUNTS")
    return {folder: int(count) for table in tables for folder, count in re.findall(r'"(\w+)": (\d+)', constant(table))}


class EffectPaletteTest(unittest.TestCase):
    def test_effect_frames_use_only_the_unit_palette_with_hard_alpha(self):
        palette = unit_palette()
        self.assertEqual(len(palette), 32)
        for folder in folders():
            if folder.endswith("_glow"):
                continue
            for path in frames(folder):
                _, _, rows = read_rgba(path)
                pixels = {pixel for row in rows for pixel in row if pixel[3]}
                self.assertEqual({pixel[3] for pixel in pixels}, set() if (folder, path.name) in EMPTY else {255}, path)
                self.assertEqual({pixel[:3] for pixel in pixels} - palette, set(), path)

    def test_shapes_and_their_outline_fit_inside_the_canvas_margin(self):
        # Canvas.put drops pixels outside the 2 px margin. A cut shape shows as a coloured pixel on the last kept line.
        for folder in folders():
            if folder.endswith("_glow"):
                continue
            for path in frames(folder):
                if (folder, path.name) in LEAVES_CANVAS:
                    continue
                width, height, rows = read_rgba(path)
                cut = [(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row)
                       if pixel[3] and pixel[:3] != OUTLINE
                       and (x in (MARGIN, width - 1 - MARGIN) or y in (MARGIN, height - 1 - MARGIN))]
                self.assertEqual(cut, [], path)

    def test_glow_layers_use_one_palette_colour_and_the_canvas_of_their_effect(self):
        palette = unit_palette()
        for folder in folders():
            if not folder.endswith("_glow"):
                continue
            colours = set()
            for path in frames(folder):
                width, height, rows = read_rgba(path)
                colours |= {pixel[:3] for row in rows for pixel in row if pixel[3]}
                effect = read_rgba(EFFECTS / folder.removesuffix("_glow") / path.name)
                self.assertEqual((width, height), effect[:2], path)
            self.assertEqual(len(colours), 1, folder)
            self.assertLessEqual(colours, palette, folder)

    def test_folders_and_frame_counts_match_the_game_tables(self):
        counts = frame_counts()
        glows = {effect + "_glow" for effect in re.findall(r'"(\w+)"', constant("GLOW_EFFECTS"))}
        self.assertEqual(set(folders()), set(counts) | glows)
        for folder in folders():
            self.assertEqual(len(frames(folder)), counts[folder.removesuffix("_glow")], folder)


if __name__ == "__main__":
    unittest.main()
