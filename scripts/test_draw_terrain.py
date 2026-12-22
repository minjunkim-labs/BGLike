"""Ground and stone art that draw_terrain.py makes (docs/design/pixel-art.md, 땅과 돌)."""

from pathlib import Path
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
sys.path.insert(0, str(ART / "sources"))
import draw_terrain as terrain  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_normalize_terrain import read_rgba_png  # noqa: E402

FILES = ("terrain/floor_tiles", "terrain/grass_fringe", "terrain/grass_lip", "terrain/wall", "props/rock", "props/ruin_wall")
# Share of texels unlike all four neighbours. The speckled tiles before 2026-12-22 had about 0.2, the units about 0.05.
MAX_LONE_TEXELS = 0.05


def lone_share(picture: terrain.Picture) -> float:
    inner = lone = 0
    for (x, y), colour in picture.items():
        around = [picture.get((x + dx, y + dy)) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        if None not in around:
            inner += 1
            lone += colour not in around
    return lone / inner


class DrawTerrainTest(unittest.TestCase):
    def test_committed_files_match_the_script(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            terrain.main(Path(directory))
            for name in FILES:
                self.assertEqual(read_rgba_png(Path(directory) / f"{name}.png"), read_rgba_png(ART / f"{name}.png"), name)

    def test_every_tile_fills_the_whole_diamond(self) -> None:
        diamond = {(x, y) for x, y, _, _ in terrain._tile_texels()}
        for picture in ([terrain.grass(i) for i in range(16)] + [terrain.path(i) for i in range(4)]
                        + [terrain.stone(i) for i in range(4)]):
            self.assertEqual(set(picture), diamond)

    def test_grass_edges_depend_only_on_their_own_pattern(self) -> None:
        """Tiles that share an edge pattern hold the same value along that edge, so neighbours join without a seam."""
        for bit, distance in enumerate((lambda a, b: a, lambda a, b: b, lambda a, b: 1 - b, lambda a, b: 1 - a)):
            edge = [(x, y) for x, y, a, b in terrain._tile_texels() if distance(a, b) < .02]
            self.assertTrue(edge)
            values = {}
            for tile in range(16):
                values.setdefault(tile >> bit & 1, []).append([terrain._grass_field(x, y, 11, tile) for x, y in edge])
            for kind in (0, 1):
                for row in values[kind][1:]:
                    self.assertLess(max(abs(p - q) for p, q in zip(row, values[kind][0])), .02)
            self.assertGreater(max(abs(p - q) for p, q in zip(values[0][0], values[1][0])), .05)

    def test_laid_grass_changes_no_more_across_an_edge_than_inside_a_tile(self) -> None:
        tiles = [terrain.grass(edges) for edges in range(16)]
        ground = {}
        for x in range(12):
            for y in range(12):
                for (px, py), colour in tiles[terrain.grass_edges(x, y)].items():
                    ground[(x - y) * 32 + px, (x + y) * 16 + py] = colour, (x, y)
        for tone in (terrain.GRASS[0], terrain.GRASS[2]):
            inside, across = [], []
            for (x, y), (colour, cell) in ground.items():
                for beside in (ground.get((x + 1, y)), ground.get((x, y + 1))):
                    if beside:
                        (inside if beside[1] == cell else across).append((colour == tone) != (beside[0] == tone))
            self.assertGreater(len(across), 5000)
            # A seam shows as three times the change inside a tile or more.
            self.assertLess(sum(across) / len(across), 2 * sum(inside) / len(inside), tone)

    def test_neighbouring_cells_agree_on_their_edge(self) -> None:
        for y in range(-20, 20):
            for x in range(-20, 20):
                tile = terrain.grass_edges(x, y)
                self.assertEqual(tile >> 3 & 1, terrain.grass_edges(x + 1, y) & 1)
                self.assertEqual(tile >> 2 & 1, terrain.grass_edges(x, y + 1) >> 1 & 1)

    def test_ground_is_drawn_in_shapes_not_speckle(self) -> None:
        for name, picture in [(f"grass {i}", terrain.grass(i)) for i in range(16)] + [
                (f"path {i}", terrain.path(i)) for i in range(4)] + [(f"stone {i}", terrain.stone(i)) for i in range(4)]:
            self.assertLessEqual(lone_share(picture), MAX_LONE_TEXELS, name)

    def test_props_stand_on_the_pivot_row(self) -> None:
        for picture in (terrain.rock(), terrain.ruin_wall()):
            self.assertEqual(max(y for _, y in picture), 55)
            self.assertTrue(all(0 < x < 63 and y > 0 for x, y in picture))


if __name__ == "__main__":
    unittest.main()
