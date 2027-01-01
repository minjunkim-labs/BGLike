"""Check the committed unit frames against the pixel rules of normalize_units.py (docs/design/pixel-art.md, #959)."""

import importlib.util
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

from test_normalize_terrain import read_rgba_png

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "scenes/combat/art/sources"
UNITS = ROOT / "scenes/combat/art/units"
CANVAS = (64, 64)
PIVOT = (32, 56)
MAX_CONTENT = (60, 56)
UNIT_MAX_CONTENT = {
    "spiderling": (34, 26),
    "stone_fairy": (32, 44),
    "fog_spider": (54, 49),
    "mage": (52, 55),
    "mother_spider": (56, 53),
    "novice_barbarian": (51, 55),
    "novice_archer": (43, 51),
    "scrap_robot_1000": (49, 40),
    "scrap_robot_2000": (48, 54),
    "scrap_robot_3000": (55, 56),
}
OUTLINE = (9, 11, 14)
FEET_ROWS = 6  # expand_unit_base.FEET_ROWS
EDGE_PUSH = {"fog_spider": 1}  # its attack leg would leave the canvas (expand_unit_base.right_frames)
MAX_BODY_SHIFT = {"idle": 1, "move": 2, "attack": 6}  # px the mass centre may leave idle/000: breath, step, lunge
# The warrior's raised sword lies behind its head, so the mass centre leaves the planted feet further than a lunge does.
# The mother spider stabs with both front legs, which carry the mass centre 6.3 px ahead while its other legs stay planted.
SWING_BODY_SHIFT = {"warrior": 8, "archer": 6, "mage": 6, "novice_barbarian": 6, "mother_spider": 7}
RIM_COLOR = (226, 208, 160)
RIM_UNITS = {"spiderling", "mother_spider", "fog_spider"}
FRAME_PATHS = {
    Path(state, direction, f"{index:03}.png")
    for state in ("idle", "move", "attack")
    for direction in ("left", "right")
    for index in range(2)
}
# Units whose attack has more than two frames. They are drawn on the current idle frame and used where they were drawn
# (expand_unit_base.py --placed), so --drawn-dx does not move them.
ATTACK_FRAMES = {"warrior": 6, "archer": 6, "mage": 6, "novice_barbarian": 6, "mother_spider": 6}
# The archer also swings its bow (draw_bow_bash.py). The figure steps back in the strike frame to keep the bow on the canvas.
EXTRA_PATHS = {
    "archer": {Path("bash", direction, f"{index:03}.png") for direction in ("left", "right") for index in range(2)}
}
for unit_id, count in ATTACK_FRAMES.items():
    EXTRA_PATHS.setdefault(unit_id, set()).update(
        Path("attack", direction, f"{index:03}.png") for direction in ("left", "right") for index in range(count))
BASH_STEP_BACK = 5


class NormalizeUnitsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        manifest_path = SOURCES / "unit_generation.json"
        if manifest_path.resolve(strict=True) != manifest_path:
            raise AssertionError(f"Expected a local manifest: {manifest_path}")
        limit = 128 * 1024
        with manifest_path.open("rb") as source:
            data = source.read(limit + 1)
        if len(data) > limit:
            raise AssertionError(f"Unit manifest exceeds the file size limit: {manifest_path}")
        manifest = json.loads(data)
        cls.normalization = manifest["normalization"]
        cls.unit_ids = [unit["id"] for unit in manifest["units"]]
        cls.base_units = {unit["id"] for unit in manifest["units"] if unit.get("frames_from") == "base"}
        # Drawn move/attack frames placed with --keep-x keep their columns, so the feet follow the drawing.
        cls.keep_x_units = {}
        for unit in manifest["units"]:
            command = unit.get("base", {}).get("frames", "")
            if "--keep-x" in command:
                moved = re.search(r"--drawn-dx (-?\d+)", command)
                cls.keep_x_units[unit["id"]] = int(moved.group(1)) if moved else 0
        cls.frames = {}
        for unit_id in cls.unit_ids:
            if not re.fullmatch(r"[a-z0-9_]+", unit_id):
                raise AssertionError(f"Invalid unit ID: {unit_id!r}")
            directory = UNITS / unit_id
            if directory.resolve(strict=True) != directory:
                raise AssertionError(f"Expected a local unit directory: {directory}")
            cls.frames[unit_id] = sorted(directory.rglob("*.png"))

    def test_every_unit_has_its_frames(self) -> None:
        self.assertEqual(len(self.unit_ids), 12)
        self.assertEqual(len(self.frames), 12)
        for unit_id, paths in self.frames.items():
            self.assertEqual({path.relative_to(UNITS / unit_id) for path in paths},
                             FRAME_PATHS | EXTRA_PATHS.get(unit_id, set()), unit_id)

    def test_body_keeps_its_place_in_every_frame(self) -> None:
        """Frames placed one by one on their own lowest foot made the walking warrior and archer sway up to 8 px."""
        def middle(path: Path) -> float:
            _, _, rows = read_rgba_png(path, expected_size=CANVAS)
            xs = [x + 0.5 for row in rows for x, pixel in enumerate(row) if pixel[3]]
            return sum(xs) / len(xs)

        for unit_id in self.unit_ids:
            for direction in ("left", "right"):
                idle = middle(UNITS / unit_id / "idle" / direction / "000.png")
                for state, limit in MAX_BODY_SHIFT.items():
                    count = 2
                    if state == "attack" and unit_id in ATTACK_FRAMES:
                        count, limit = ATTACK_FRAMES[unit_id], SWING_BODY_SHIFT[unit_id]
                    for index in range(count):
                        path = UNITS / unit_id / state / direction / f"{index:03}.png"
                        self.assertLessEqual(abs(middle(path) - idle), limit, str(path.relative_to(UNITS)))

    def test_frames_follow_canvas_palette_and_outline_rules(self) -> None:
        self.assertEqual(tuple(self.normalization["canvas"]), CANVAS)
        self.assertEqual(tuple(self.normalization["pivot"]), PIVOT)
        self.assertEqual(tuple(self.normalization["max_content"]), MAX_CONTENT)
        for unit_id, limit in UNIT_MAX_CONTENT.items():
            self.assertEqual(tuple(self.normalization[f"{unit_id}_max_content"]), limit, unit_id)
        resampling = self.normalization["resampling"]
        self.assertEqual(tuple(resampling["outline"]), OUTLINE)
        self.assertEqual(resampling["max_colours"], 16)
        for unit_id, paths in self.frames.items():
            max_width, max_height = UNIT_MAX_CONTENT.get(unit_id, MAX_CONTENT)
            colours = set()
            for path in paths:
                name = str(path.relative_to(UNITS))
                self.assertEqual(path.resolve(strict=True), path, f"expected a local frame: {name}")
                width, height, rows = read_rgba_png(path, expected_size=CANVAS)
                self.assertTrue({pixel[3] for row in rows for pixel in row} <= {0, 255}, name)
                opaque = [(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3]]
                self.assertTrue(opaque, name)
                xs = [x for x, _ in opaque]
                ys = [y for _, y in opaque]
                self.assertEqual(max(ys) + 1, PIVOT[1], f"foot row: {name}")
                self.assertLessEqual(max(xs) - min(xs) + 1, max_width, f"content width: {name}")
                self.assertLessEqual(max(ys) - min(ys) + 1, max_height, f"content height: {name}")
                state = path.parent.parent.name
                if unit_id in self.keep_x_units and state in ("move", "attack"):
                    index = int(path.stem)
                    drawn_dx = self.keep_x_units[unit_id] + EDGE_PUSH.get(unit_id, 0)
                    if state == "attack" and unit_id in ATTACK_FRAMES:
                        drawn_dx = 0
                    source = SOURCES / "units" / f"{unit_id}-{state}{index}.png"
                    _, _, source_rows = read_rgba_png(source, expected_size=CANVAS)
                    source_xs = [x for row in source_rows for x, pixel in enumerate(row) if pixel[3] >= 128]
                    left, right = min(source_xs) + drawn_dx, max(source_xs) + drawn_dx
                    if path.parent.name == "left":
                        left, right = CANVAS[0] - 1 - right, CANVAS[0] - 1 - left
                    self.assertEqual((min(xs), max(xs)), (left, right), f"drawn columns kept: {name}")
                elif unit_id in self.base_units:
                    # expand_unit_base.py puts the feet, not the bounds, on the pivot (#1016); capes and weapons
                    # stick out to one side. The strike frame moves the whole body forward by its lunge.
                    # Both feet count, not only the lower front foot. Spiders have legs on every side.
                    feet = xs if unit_id in RIM_UNITS else [x for x, y in opaque if y >= PIVOT[1] - FEET_ROWS]
                    center = (min(feet) + max(feet) + 1) / 2
                    slack = 1 + (BASH_STEP_BACK if name.startswith("archer/bash/") and path.stem == "001" else 0)
                    self.assertLessEqual(abs(center - PIVOT[0]), slack, f"feet center: {name}")
                else:
                    center = (min(xs) + max(xs) + 1) / 2
                    # Odd widths and asymmetric edge cleanup can shift the opaque bounds by one pixel.
                    self.assertLessEqual(abs(center - PIVOT[0]), 1, f"horizontal center: {name}")
                for y, row in enumerate(rows):
                    for x, (r, g, b, a) in enumerate(row):
                        if not a:
                            continue
                        colours.add((r, g, b))
                        edge = any(not (0 <= x + dx < width and 0 <= y + dy < height) or not rows[y + dy][x + dx][3]
                                   for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                        if edge:
                            top_edge = y == 0 or not rows[y - 1][x][3]
                            expected = RIM_COLOR if unit_id in RIM_UNITS and top_edge else OUTLINE
                            self.assertEqual((r, g, b), expected, f"silhouette edge ({x},{y}) of {name}")
            self.assertIn(OUTLINE, colours, unit_id)
            if unit_id in RIM_UNITS:
                colours.discard(RIM_COLOR)
            self.assertLessEqual(len(colours), 16, unit_id)
            # Pins are accents of the old sheet normalization; base images keep their own colours.
            for pin in [] if unit_id in self.base_units else resampling["pins"].get(unit_id, []):
                self.assertIn(tuple(pin), colours, f"pinned accent survives in {unit_id}")


@unittest.skipUnless(importlib.util.find_spec("PIL"), "The asset generator requires Pillow")
class NormalizeUnitSheetTest(unittest.TestCase):
    def test_thin_frames_keep_the_old_fallback_and_reject_before_writing(self) -> None:
        from PIL import Image, ImageDraw

        cell = 128
        colour = (60, 80, 100, 255)
        sheet = Image.new("RGBA", (4 * cell, 3 * cell), colour)
        diagonal = Image.new("RGBA", (cell, cell))
        ImageDraw.Draw(diagonal).line((0, 0, cell - 1, cell - 1), fill=colour)
        sheet.paste(diagonal, (0, 0))
        half = Image.new("RGBA", (cell, cell))
        ImageDraw.Draw(half).rectangle((32, 32, 95, 95), fill=colour)
        sheet.paste(half, (cell, 0))
        with tempfile.TemporaryDirectory() as directory:
            source = Path(directory) / "sheet.png"
            output = Path(directory) / "frames"
            # Every unit now ships frames from a base image, so the sheet path runs on a copy whose manifest
            # treats warrior as a sheet unit again.
            tools = Path(directory) / "tools"
            tools.mkdir()
            for name in ("normalize_units.py", "expand_unit_base.py", "pixel_rules.py", "unit_rim.py"):
                shutil.copy(SOURCES / name, tools / name)
            manifest = json.loads((SOURCES / "unit_generation.json").read_text(encoding="utf-8"))
            for unit in manifest["units"]:
                if unit["id"] == "warrior":
                    del unit["frames_from"]
            (tools / "unit_generation.json").write_text(json.dumps(manifest), encoding="utf-8")
            command = [sys.executable, str(tools / "normalize_units.py"), str(source), "warrior", str(output)]
            sheet.save(source)
            result = subprocess.run(command, capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stderr)
            written = {path: path.read_bytes() for path in output.rglob("*.png")}
            self.assertEqual(len(written), 12)
            with Image.open(output / "warrior/idle/right/000.png") as frame:
                self.assertEqual(frame.getchannel("A").getbbox(), (4, 0, 60, 56))
            with Image.open(output / "warrior/idle/right/001.png") as frame:
                self.assertEqual(frame.getchannel("A").getbbox(), (18, 28, 46, 56))
                self.assertEqual(frame.getpixel((18, 28)), (*OUTLINE, 255))
                self.assertEqual(frame.getpixel((17, 28))[3], 0)

            missing = Image.new("RGBA", (cell, cell))
            painter = ImageDraw.Draw(missing)
            painter.line((0, 1, cell - 2, cell - 1), fill=colour)
            painter.point((cell - 1, 0), fill=colour)
            sheet.paste(missing, (3 * cell, 2 * cell))
            sheet.paste(Image.new("RGBA", (cell, cell), colour), (0, 0))
            sheet.save(source)
            result = subprocess.run(command, capture_output=True, text=True, timeout=30)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Frame 2/3 has no opaque pixels after resampling", result.stderr)
            self.assertEqual({path: path.read_bytes() for path in output.rglob("*.png")}, written)

    def test_units_made_from_a_base_refuse_the_old_sheet(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            manifest = json.loads((SOURCES / "unit_generation.json").read_text(encoding="utf-8"))
            base_units = sorted(unit["id"] for unit in manifest["units"] if unit.get("frames_from") == "base")
            self.assertEqual(base_units, sorted(unit["id"] for unit in manifest["units"]))
            for unit_id in base_units:
                command = [sys.executable, str(SOURCES / "normalize_units.py"),
                           str(SOURCES / "units" / f"{unit_id}.png"), unit_id, directory]
                result = subprocess.run(command, capture_output=True, text=True, timeout=30)
                self.assertNotEqual(result.returncode, 0, unit_id)
                self.assertIn("expand_unit_base.py", result.stderr)
            self.assertEqual(list(Path(directory).iterdir()), [])


if __name__ == "__main__":
    unittest.main()
