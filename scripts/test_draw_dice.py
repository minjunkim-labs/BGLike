"""Seam: the public CLIs of cut_dice_sheets.py and draw_dice.py in scenes/combat/art/sources/dice (docs/design/combat/dice-presentation.md, 도트 디자인 절)."""

from pathlib import Path
import hashlib
import importlib.util
import itertools
import math
import re
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "scenes/combat/art/sources/dice"
GENERATOR = SOURCES / "draw_dice.py"
CUTTER = SOURCES / "cut_dice_sheets.py"
SHEET = ROOT / "docs/design/combat/images/dice_states.png"
SIDES = (4, 6, 8, 10, 12, 20)
RESULTS = ("success", "failure", "absolute_success", "absolute_failure")
SUCCESS = (0x70, 0xC7, 0x6D)
FAILURE = (0xDF, 0x62, 0x56)
GOLD = (0xF4, 0xCF, 0x69)
PURPLE = (0x7A, 0x4A, 0x94)
OUTLINE = (0x09, 0x0B, 0x0E)
TRAIL = (0x9A, 0xA3, 0xB2)
CROSS = ((0xF2, 0xE9, 0xD8), (0xB4, 0xBC, 0xC8))


def run_generator(*args):
    subprocess.run([sys.executable, str(GENERATOR), *map(str, args)], check=True, capture_output=True)


def load(script):
    spec = importlib.util.spec_from_file_location(script.stem, script)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def read_pixels(path):
    """Return (width, height, rows of (r, g, b, a)) from an 8-bit RGBA PNG written by the generator."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError("PNG 서명이 없음")
    position = 8
    header = None
    compressed = b""
    while position < len(data):
        length = struct.unpack(">I", data[position:position + 4])[0]
        kind = data[position + 4:position + 8]
        body = data[position + 8:position + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            compressed += body
        position += 12 + length
    width, height, depth, color, _, _, _ = header
    if (depth, color) != (8, 6):
        raise AssertionError("8비트 RGBA가 아님")
    raw = zlib.decompress(compressed)
    stride = width * 4 + 1
    rows = []
    for y in range(height):
        line = raw[y * stride:(y + 1) * stride]
        if line[0] != 0:
            raise AssertionError("필터 종류가 0이 아님")
        rows.append([tuple(line[1 + x * 4:5 + x * 4]) for x in range(width)])
    return width, height, rows


def opaque(rows):
    return {(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3] > 0}


def colors(rows):
    return {pixel[:3] for row in rows for pixel in row if pixel[3] > 0}


ROLLING_FRAMES = ("rolling", "rolling_1", "rolling_2", "rolling_3")
ART = ROOT / "scenes/combat/art/dice"


def middle(cells):
    """Middle of the box around the cells, in pixels."""
    return tuple((min(p[i] for p in cells) + max(p[i] for p in cells) + 1) / 2 for i in (0, 1))


def number_spot(body, sides):
    """Where a number looks centered: the middle of the outline, on the d4 the point equally far from its three sides."""
    x, y = middle(body)
    if sides == 4:
        wide, high = (max(p[i] for p in body) - min(p[i] for p in body) + 1 for i in (0, 1))
        y = max(p[1] for p in body) + 1 - wide * high / (wide + 2 * math.hypot(wide / 2, high))
    return x, y


def badge_ink(generator, canvas):
    """The number's pixels: outline colored cells that are not on the rim."""
    rim = generator.around({(x, y) for x in range(-1, 25) for y in range(-1, 25)} - set(canvas))
    return {p for p, color in canvas.items() if color == OUTLINE and p not in rim}


def names():
    return ([f"d{sides}.png" for sides in SIDES]
            + [f"d{sides}_{state}.png" for sides in SIDES for state in RESULTS + ROLLING_FRAMES + ("badge",)] + ["digits.png"])


class DrawDiceTest(unittest.TestCase):
    def test_same_command_writes_same_bytes(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            run_generator(first)
            run_generator(second)
            for name in names():
                digest_first = hashlib.sha256((Path(first) / name).read_bytes()).hexdigest()
                digest_second = hashlib.sha256((Path(second) / name).read_bytes()).hexdigest()
                self.assertEqual(digest_first, digest_second, name)

    def test_every_picture_fits_its_canvas(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(output)
            self.assertEqual(sorted(path.name for path in Path(output).iterdir()), sorted(names()))
            for name in names():
                size = (80, 11) if name == "digits.png" else (24, 24) if name.endswith("_badge.png") else (48, 48)
                width, height, rows = read_pixels(Path(output) / name)
                self.assertEqual((width, height), size, name)
                self.assertTrue(opaque(rows), name)

    def test_every_size_has_its_own_outline_and_material(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(output)
            bodies = {sides: read_pixels(Path(output) / f"d{sides}.png")[2] for sides in SIDES}
            for first, second in itertools.combinations(SIDES, 2):
                apart = len(opaque(bodies[first]) ^ opaque(bodies[second]))
                self.assertGreater(apart, 80, f"d{first}, d{second} 윤곽")
                self.assertEqual(colors(bodies[first]) & colors(bodies[second]), {OUTLINE}, f"d{first}, d{second} 색")

    def test_upright_dice_mirror_and_keep_the_whole_ring(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(output)
            for sides in SIDES:
                body = opaque(read_pixels(Path(output) / f"d{sides}.png")[2])
                if sides != 6:  # 정육면체는 오른쪽 옆면이 보인다.
                    self.assertEqual(body, {(47 - x, y) for x, y in body}, f"d{sides}은 좌우가 같다")
                ring = {(x, y) for y, row in enumerate(read_pixels(Path(output) / f"d{sides}_success.png")[2])
                        for x, pixel in enumerate(row) if pixel[:3] == SUCCESS and pixel[3]}
                near = {(x + dx, y + dy) for x, y in body for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - body
                far = {(x + dx, y + dy) for x, y in near for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - body
                self.assertEqual(ring, near | far, f"d{sides}의 테 두 줄이 캔버스 안에 있다")

    def test_the_cross_sits_where_the_game_draws_the_number(self):
        block = re.search(r"const NUMBER_CENTERS[^{]*\{(.*?)\}", (ROOT / "scenes/ui/dice_art.gd").read_text(encoding="utf-8"), re.S).group(1)
        centers = {int(sides): (int(x), int(y)) for sides, x, y in re.findall(r"(\d+): Vector2i\((\d+), (\d+)\)", block)}
        self.assertEqual(load(GENERATOR).MARKS, centers)

    def test_crosses_stand_in_the_middle(self):
        for sides in SIDES:
            rows = read_pixels(ART / f"d{sides}_absolute_failure.png")[2]
            ink = {(x, y) for x, y in opaque(rows) if rows[y][x][:3] in CROSS}
            for cross, die in zip(middle(ink), number_spot(opaque(read_pixels(ART / f"d{sides}.png")[2]), sides)):
                self.assertLessEqual(abs(cross - die), 1.0, f"d{sides}")

    def test_badge_numbers_stand_in_the_middle(self):
        generator = load(GENERATOR)
        for sides in SIDES:
            canvas = generator.badge(sides)
            if sides != 6:
                self.assertEqual(set(canvas), {(23 - x, y) for x, y in canvas}, f"d{sides}은 좌우가 같다")
            ink = badge_ink(generator, canvas)
            for number, die in zip(middle(ink), number_spot(set(canvas), sides)):
                self.assertLessEqual(abs(number - die), 1.0, f"d{sides}")

    def test_the_game_reads_the_digits_at_their_drawn_width(self):
        widths = re.search(r"DIGIT_WIDTHS: Array\[int\] = \[(.*?)\]", (ROOT / "scenes/ui/dice_art.gd").read_text(encoding="utf-8")).group(1)
        ink = opaque(read_pixels(ART / "digits.png")[2])
        drawn = [max(x for x, _ in ink if x // 8 == digit) - digit * 8 + 1 for digit in range(10)]
        self.assertEqual([int(width) for width in widths.split(",")], drawn)

    def test_results_put_a_ring_around_the_same_body(self):
        rings = dict(zip(RESULTS, (SUCCESS, FAILURE, GOLD, PURPLE)))
        with tempfile.TemporaryDirectory() as output:
            run_generator(output)
            for sides in SIDES:
                resting = read_pixels(Path(output) / f"d{sides}.png")[2]
                body = opaque(resting)
                for result, ring in rings.items():
                    rows = read_pixels(Path(output) / f"d{sides}_{result}.png")[2]
                    around = {(x + dx, y + dy) for x, y in body for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - body
                    self.assertTrue(all(rows[y][x][:3] == ring for x, y in around if 0 <= x < 48 and 0 <= y < 48), f"d{sides} {result}")
                    if result != "absolute_failure":
                        self.assertTrue(all(rows[y][x] == resting[y][x] for x, y in body), f"d{sides} {result} 재질")

    def test_rolling_frames_differ_and_all_outputs_match_the_repository(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(output)
            for sides in SIDES:
                digests = {hashlib.sha256((Path(output) / f"d{sides}_{frame}.png").read_bytes()).hexdigest()
                           for frame in ROLLING_FRAMES}
                self.assertEqual(len(digests), 4, sides)
            for name in names():
                self.assertEqual((Path(output) / name).read_bytes(), (ART / name).read_bytes(), name)

    def test_a_rolling_die_keeps_the_colors_it_rests_in(self):
        for sides in SIDES:
            rest = colors(read_pixels(ART / f"d{sides}.png")[2])
            for frame in ROLLING_FRAMES:
                shown = colors(read_pixels(ART / f"d{sides}_{frame}.png")[2])
                self.assertTrue(shown <= rest | {TRAIL}, f"d{sides} {frame} {shown - rest}")

    def test_all_dice_look_equally_large(self):
        for sides in SIDES:
            for name in ("", *(f"_{frame}" for frame in ROLLING_FRAMES)):
                rows = read_pixels(ART / f"d{sides}{name}.png")[2]
                # 구르는 그림의 속도 표시는 빼고 잰다.
                body = {(x, y) for x, y in opaque(rows) if rows[y][x][:3] != TRAIL}
                wide, high = (max(p[i] for p in body) - min(p[i] for p in body) + 1 for i in (0, 1))
                self.assertGreaterEqual(min(wide, high), 35, f"d{sides}{name} {wide}×{high}")
                self.assertLessEqual(max(wide, high), 45, f"d{sides}{name} {wide}×{high}")

    @unittest.skipUnless(importlib.util.find_spec("PIL"), "Cutting the sheets requires Pillow")
    def test_the_bodies_are_cut_from_the_kept_sheets(self):
        from PIL import Image

        with tempfile.TemporaryDirectory() as output:
            subprocess.run([sys.executable, "-I", str(CUTTER), output], check=True, capture_output=True)
            made = sorted(path.name for path in Path(output).iterdir())
            self.assertEqual(made, sorted(path.name for path in (SOURCES / "bodies").iterdir()))
            for name in made:
                with Image.open(Path(output) / name) as cut, Image.open(SOURCES / "bodies" / name) as kept:
                    self.assertEqual((cut.size, cut.tobytes()), (kept.size, kept.tobytes()), name)

    @unittest.skipUnless(importlib.util.find_spec("PIL"), "Cutting the sheets requires Pillow")
    def test_both_scripts_use_the_same_colors(self):
        self.assertEqual(load(CUTTER).COLORS, load(GENERATOR).MATERIALS)

    @unittest.skipUnless(importlib.util.find_spec("PIL"), "Cutting the sheets requires Pillow")
    def test_no_die_is_taken_for_the_sheets_background(self):
        from PIL import Image

        cutter = load(CUTTER)
        with Image.open(SOURCES / "sheets/dice_rest.png") as image:
            sheet = image.convert("RGB")
        for sides, shape in cutter.SHAPES.items():
            # 윤곽에서 네 칸 안쪽만 본다. 시트의 테두리는 도트 칸에 맞춘 모양과 조금 다르다.
            for y, x in itertools.product(range(48), repeat=2):
                if all(cutter.inside(shape, x + 0.5 + dx, y + 0.5 + dy) for dx, dy in ((4, 0), (-4, 0), (0, 4), (0, -4))):
                    color = sheet.getpixel((cutter.at(cutter.ACROSS[sides], x + 0.5), cutter.at(cutter.DOWN[sides], y + 0.5)))
                    self.assertFalse(cutter.is_background(color), f"d{sides} ({x}, {y}) {color}")

    def test_sheet_is_6_rows_by_6_columns_and_matches_the_repository_copy(self):
        with tempfile.TemporaryDirectory() as output:
            first = Path(output) / "first.png"
            second = Path(output) / "second.png"
            run_generator("--sheet", first)
            run_generator("--sheet", second)
            width, height, _ = read_pixels(first)
            self.assertEqual((width, height), (4 * 48 * 6, 4 * 48 * 6))
            self.assertEqual(first.read_bytes(), second.read_bytes())
            self.assertEqual(first.read_bytes(), SHEET.read_bytes(), "docs/design/combat/images/dice_states.png를 다시 만든다")


if __name__ == "__main__":
    unittest.main()
