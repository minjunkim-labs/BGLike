"""Act terrain colour variants (#1041): generated from the act 1 art, master palette only, path stays readable."""

from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
SOURCES = ART / "sources"

sys.path.insert(0, str(SOURCES))
sys.path.insert(0, str(SOURCES / "palettes"))
import draw_terrain  # noqa: E402
import make_act_terrain as act_terrain  # noqa: E402
import make_master_palette as master  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_normalize_terrain import read_rgba_png  # noqa: E402
from test_master_palette import MIN_UNIT_OVER_FLOOR_LIGHTNESS, mean_lightness, read_hex  # noqa: E402

ACTS = (1, 2, 3)
TILE = 64
GRASS = range(draw_terrain.GRASS_COLUMN, draw_terrain.GRASS_COLUMN + draw_terrain.GRASS_COUNT)
PATH = range(draw_terrain.PATH_COLUMN, draw_terrain.PATH_COLUMN + draw_terrain.PATH_COUNT)
# Act 1 path is 0.068 lighter than grass. Every act keeps at least this lightness gap, either way round.
MIN_PATH_CONTRAST = 0.05


def floor_path(act: int) -> Path:
    return ART / ("terrain/floor_tiles.png" if act == 1 else f"terrain/act{act}/floor_tiles.png")


def tile_lightness(act: int, tile: int) -> float:
    rows = read_rgba_png(floor_path(act))[2]
    return mean_lightness([pixel[:3] for row in rows for pixel in row[tile * TILE:(tile + 1) * TILE] if pixel[3]])


def mean_tile_lightness(act: int, tiles: range) -> float:
    return sum(tile_lightness(act, tile) for tile in tiles) / len(tiles)


class ActTerrainTest(unittest.TestCase):
    def test_committed_variants_match_the_generator(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            act_terrain.main(Path(directory))
            for act in act_terrain.ACT_MAPS:
                for relative in act_terrain.sources():
                    name = act_terrain.act_path(relative, act)
                    # 압축 바이트는 zlib 구현마다 다를 수 있어 풀어 낸 점을 비교한다.
                    self.assertEqual(act_terrain.read_png(Path(directory) / name), act_terrain.read_png(ART / name), name)

    def test_variants_keep_shapes_and_only_swap_colours(self) -> None:
        for act in act_terrain.ACT_MAPS:
            for relative in act_terrain.sources():
                colours = act_terrain.colours_for(act, relative)
                _, _, original = read_rgba_png(ART / relative)
                _, _, variant = read_rgba_png(ART / act_terrain.act_path(relative, act))
                for row, new_row in zip(original, variant):
                    for pixel, new in zip(row, new_row):
                        self.assertEqual(pixel[3], new[3], relative)
                        if pixel[3]:
                            old = "#%02X%02X%02X" % pixel[:3]
                            self.assertEqual("#%02X%02X%02X" % new[:3], colours.get(old, old), relative)

    def test_act_colours_stay_in_the_master_palette_and_out_of_act_one(self) -> None:
        palette = set(read_hex(SOURCES / "palettes/master_palette.hex"))
        for colours in [*act_terrain.ACT_MAPS.values(), *act_terrain.FILE_MAPS.values()]:
            self.assertLessEqual(set(colours.values()), palette)
            self.assertFalse(set(colours.values()) & set(master.UNIT_ONLY))
        self.assertFalse(set(master.ACT_ONLY) & set(master.terrain_palette()))

    def test_every_act_floor_stays_darker_than_units(self) -> None:
        units = sorted((ART / "units").rglob("*.png"))
        self.assertTrue(units)
        outline = (9, 11, 14)
        darkest_unit = min(
            mean_lightness([p[:3] for row in read_rgba_png(path)[2] for p in row if p[3] and p[:3] != outline])
            for path in units)
        for act in ACTS:
            for tile in range(draw_terrain.COLUMNS):
                self.assertGreaterEqual(darkest_unit - tile_lightness(act, tile), MIN_UNIT_OVER_FLOOR_LIGHTNESS,
                                        f"act {act} tile {tile}")

    def test_path_reads_against_the_ground_in_every_act(self) -> None:
        for act in ACTS:
            gap = abs(mean_tile_lightness(act, PATH) - mean_tile_lightness(act, GRASS))
            self.assertGreaterEqual(gap, MIN_PATH_CONTRAST, f"act {act}: path to ground gap {gap:.3f}")


if __name__ == "__main__":
    unittest.main()
