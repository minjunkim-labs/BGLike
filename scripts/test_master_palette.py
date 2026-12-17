"""Master palette rules (#981): ramps, hue shift, colour cap and the unit-over-ground contrast."""

import json
from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
PALETTES = ART / "sources/palettes"
MANIFEST = ART / "sources/world_generation.json"

sys.path.insert(0, str(PALETTES))
import make_master_palette as master  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_normalize_terrain import read_rgba_png  # noqa: E402

CAP = 64
OUTLINE = "#090B0E"
TACTICAL = ("#F59E0B", "#38BDF8", "#EF4444", "#3B82F6")
# A hue under this chroma is too grey to see, so the hue-shift rule skips it.
MIN_CHROMA_FOR_HUE = 0.02
# Hue-shift slack in degrees: a nearly flat pair can step back by one degree after hex rounding.
HUE_SLACK = 2.0
# Each ground ramp end moves 6-12 degrees from the base hue, so dark to light spans at least this.
MIN_GROUND_HUE_SPAN = 8.0
MAX_GROUND_CHROMA = 0.06
MIN_UNIT_OVER_FLOOR_LIGHTNESS = 0.08


def read_hex(path: Path) -> list[str]:
    return ["#" + line.strip().upper() for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]


def mean_lightness(pixels: list[tuple[int, int, int]]) -> float:
    return sum(master.oklch("#%02X%02X%02X" % pixel)[0] for pixel in pixels) / len(pixels)


class MasterPaletteTest(unittest.TestCase):
    def test_committed_files_match_the_generator(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            master.main(Path(directory))
            for name in ("master_palette.hex", "master_palette.gpl"):
                self.assertEqual((Path(directory) / name).read_bytes(), (PALETTES / name).read_bytes(), name)

    def test_master_palette_is_the_unit_palette_plus_ground_under_the_cap(self) -> None:
        colours = read_hex(PALETTES / "master_palette.hex")
        self.assertEqual(len(colours), len(set(colours)))
        self.assertLessEqual(len(colours), CAP)
        self.assertEqual(colours[:32], read_hex(PALETTES / "unit_palette.hex"))
        self.assertIn(master.VOID, colours)

    def test_terrain_list_is_the_master_palette_without_unit_only_colours(self) -> None:
        terrain = json.loads(MANIFEST.read_text(encoding="utf-8"))["normalization"]["resampling"]["master_palette"]
        self.assertEqual([colour.upper() for colour in terrain], master.terrain_palette())
        self.assertLessEqual(set(master.terrain_palette()), set(read_hex(PALETTES / "master_palette.hex")))
        self.assertEqual(master.terrain_palette()[0], OUTLINE)
        for colour in TACTICAL:
            self.assertNotIn(colour, master.terrain_palette())

    def test_every_ramp_gets_lighter_and_shifts_hue(self) -> None:
        palette = set(read_hex(PALETTES / "master_palette.hex"))
        for name, ramp in master.RAMPS.items():
            self.assertLessEqual(set(ramp), palette, name)
            values = [master.oklch(colour) for colour in ramp]
            for (dark, dark_c, dark_h), (light, light_c, light_h) in zip(values, values[1:]):
                self.assertLess(dark, light, f"{name}: lightness must rise")
                if min(dark_c, light_c) < MIN_CHROMA_FOR_HUE:
                    continue
                # Yellow and violet are opposite hues, so moving toward one is moving away from the other.
                self.assertLessEqual(master.hue_distance(light_h, master.YELLOW_HUE),
                                     master.hue_distance(dark_h, master.YELLOW_HUE) + HUE_SLACK, f"{name}: hue shift direction")

    def test_ground_ramps_shift_hue_far_enough(self) -> None:
        for name, ramp in master.GROUND_RAMPS.items():
            dark, light = master.oklch(ramp[0]), master.oklch(ramp[-1])
            span = master.hue_distance(dark[2], light[2])
            self.assertGreaterEqual(span, MIN_GROUND_HUE_SPAN, name)
            self.assertLess(master.hue_distance(light[2], master.YELLOW_HUE),
                            master.hue_distance(dark[2], master.YELLOW_HUE), f"{name}: light end toward yellow")

    def test_ground_ramps_have_four_steps_and_stay_grey(self) -> None:
        for name, ramp in master.GROUND_RAMPS.items():
            self.assertEqual(len(ramp), 2 if name == "잎 그늘" else 4, name)
            for colour in ramp:
                self.assertLessEqual(master.oklch(colour)[1], MAX_GROUND_CHROMA, f"{name} {colour}")

    def test_every_unit_is_brighter_than_every_floor(self) -> None:
        outline = tuple(int(OUTLINE[i:i + 2], 16) for i in (1, 3, 5))
        floor = read_rgba_png(ART / "terrain/floor_tiles.png")[2]
        brightest = max(
            mean_lightness([pixel[:3] for row in floor for pixel in row[x0:x0 + 64] if pixel[3]])
            for x0 in range(0, len(floor[0]), 64))
        units = sorted((ART / "units").rglob("*.png"))
        self.assertTrue(units)
        for path in units:
            rows = read_rgba_png(path)[2]
            pixels = [pixel[:3] for row in rows for pixel in row if pixel[3] and pixel[:3] != outline]
            self.assertGreaterEqual(mean_lightness(pixels) - brightest, MIN_UNIT_OVER_FLOOR_LIGHTNESS,
                                    str(path.relative_to(ART)))

    def test_unit_frames_use_only_the_unit_palette(self) -> None:
        unit = {tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5)) for colour in read_hex(PALETTES / "unit_palette.hex")}
        for path in sorted((ART / "units").rglob("*.png")):
            rows = read_rgba_png(path)[2]
            colours = {pixel[:3] for row in rows for pixel in row if pixel[3]}
            self.assertLessEqual(colours, unit, str(path.relative_to(ART)))


if __name__ == "__main__":
    unittest.main()
