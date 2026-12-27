"""Seam A: the public CLI of scenes/combat/art/sources/terrain/draw_hazard_grounds.py (docs/design/pixel-art.md 「장판 바닥」)."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from test_draw_hit_effects import read_rgba

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/terrain/draw_hazard_grounds.py"
PALETTE = ROOT / "scenes/combat/art/sources/palettes/master_palette.hex"
COMMITTED = ROOT / "scenes/combat/art/terrain/hazard_grounds.png"
# 이웃 비트(0~3 변, 4~7 모서리) 가운데 양옆 변이 모두 이어진 모서리만 남긴 조합. CombatGroundArt.LINKED와 순서가 같다.
LINKED = [links for links in range(256) if all(
    not links >> corner + 4 & 1 or links >> corner & links >> (corner + 1) % 4 & 1 for corner in range(4))]


class DrawHazardGroundsTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        subprocess.run([sys.executable, str(GENERATOR), folder.name], check=True, capture_output=True)
        self.output = Path(folder.name) / "hazard_grounds.png"
        self.width, self.height, self.rows = read_rgba(self.output)

    def test_writes_the_committed_bytes_in_the_master_palette(self):
        self.assertEqual(self.output.read_bytes(), COMMITTED.read_bytes())
        palette = {tuple(int(line.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for line in PALETTE.read_text().split()}
        pixels = {pixel for row in self.rows for pixel in row}
        self.assertLessEqual({pixel[3] for pixel in pixels}, {0, 255})
        self.assertLessEqual({pixel[:3] for pixel in pixels if pixel[3]}, palette)

    def cell(self, row, column):
        return [line[column * 64:column * 64 + 64] for line in self.rows[row * 32:row * 32 + 32]]

    def test_shapes_differ_and_fill_most_of_its_cell_diamond(self):
        self.assertEqual((self.width, self.height), (len(LINKED) * 64, 96))
        # 구름은 변만 보고 이어지므로 모서리만 다른 열은 같은 그림이다.
        for row, count, different, least in ((0, 3, 3, 0.75), (1, len(LINKED), 16, 0.85), (2, len(LINKED), len(LINKED), 0.75)):
            looks = set()
            for column in range(count):
                cell = self.cell(row, column)
                looks.add(tuple(pixel for line in cell for pixel in line))
                filled = 0
                for y, line in enumerate(cell):
                    for x, pixel in enumerate(line):
                        if abs(x + 0.5 - 32) / 32 + abs(y + 0.5 - 16) / 16 > 1:
                            self.assertEqual(pixel[3], 0, (row, column, x, y))
                        filled += pixel[3] > 0
                self.assertGreaterEqual(filled / (64 * 32 / 2), least, (row, column))
            self.assertEqual(len(looks), different, row)

    def test_joined_cells_meet_without_a_gap(self):
        # 위-오른쪽 변의 안쪽 화소. 그 변의 이웃(비트 0)이 있으면 다 차고, 없으면 기름은 물러난다.
        edge = [(x, (x - 32) // 2 + 1) for x in range(36, 60)]
        for links in LINKED:
            for row in (1, 2):
                cell = self.cell(row, LINKED.index(links))
                filled = sum(1 for x, y in edge if cell[y][x][3])
                if links & 1:
                    self.assertGreaterEqual(filled, 20, (row, links))
                elif row == 2:
                    self.assertLessEqual(filled, 12, (row, links))

    def test_fog_is_not_the_colour_of_water(self):
        # 초록과 파랑이 빨강보다 뚜렷이 크면(청록) 물이나 얼음으로 읽힌다.
        fog = {pixel for column in range(len(LINKED)) for line in self.cell(1, column) for pixel in line if pixel[3]}
        self.assertEqual({pixel for pixel in fog if min(pixel[1], pixel[2]) > pixel[0] + 16}, set())


if __name__ == "__main__":
    unittest.main()
