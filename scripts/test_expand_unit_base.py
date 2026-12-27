"""Seam: the CLI of scenes/combat/art/sources/expand_unit_base.py (one base image -> the unit frames)."""

import importlib.util
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "scenes/combat/art/sources/expand_unit_base.py"
OUTLINE = (0x09, 0x0B, 0x0E, 255)
STEEL = (0x7F, 0x8A, 0x9C, 255)
GOLD = (0xE5, 0xA9, 0x52, 255)
NAMES = [f"{state}/{direction}/{index:03}" for state in ("idle", "move", "attack")
         for direction in ("right", "left") for index in range(2)]


def figure(colour=STEEL):
    """A 20x40 body with a gold 'sword' on the right, outlined, off-pivot on a 70x70 canvas."""
    from PIL import Image, ImageDraw

    image = Image.new("RGBA", (70, 70))
    draw = ImageDraw.Draw(image)
    draw.rectangle((10, 20, 29, 59), fill=OUTLINE)
    draw.rectangle((11, 21, 28, 58), fill=colour)
    draw.rectangle((30, 10, 32, 40), fill=OUTLINE)
    draw.line((31, 11, 31, 39), fill=GOLD)
    return image


def run(*args):
    return subprocess.run([sys.executable, str(SCRIPT), *map(str, args)], capture_output=True, text=True, timeout=60)


@unittest.skipUnless(importlib.util.find_spec("PIL"), "The asset tool requires Pillow")
class ExpandUnitBaseTest(unittest.TestCase):
    def test_writes_twelve_frames_on_the_pivot_with_mirrored_left_side(self) -> None:
        from PIL import Image, ImageOps

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            figure().save(base)
            result = run(base, "warrior", output)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual({str(path.relative_to(output / "warrior"))[:-4] for path in output.rglob("*.png")},
                             set(NAMES))
            for name in NAMES:
                with Image.open(output / "warrior" / f"{name}.png") as frame:
                    self.assertEqual((frame.size, frame.mode), ((64, 64), "RGBA"), name)
                    self.assertEqual(frame.getchannel("A").getbbox()[3], 56, name)
                    if "/right/" in name:
                        with Image.open(output / "warrior" / f"{name.replace('/right/', '/left/')}.png") as left:
                            self.assertEqual(ImageOps.mirror(frame).tobytes(), left.tobytes(), name)
            with Image.open(output / "warrior/idle/right/000.png") as idle, \
                    Image.open(output / "warrior/attack/right/001.png") as strike:
                self.assertEqual(idle.getchannel("A").getbbox()[3], 56)
                feet = [x for x in range(64) if idle.getpixel((x, 55))[3]]
                self.assertEqual((min(feet) + max(feet) + 1) / 2, 32)
                self.assertGreater(strike.getchannel("A").getbbox()[2], idle.getchannel("A").getbbox()[2])

    def test_rejects_colours_outside_the_palette_before_writing(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            figure(colour=(1, 2, 3, 255)).save(base)
            result = run(base, "warrior", output)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("colours outside the unit palette ['#010203']", result.stderr)
            self.assertFalse(output.exists())

    def test_a_drawn_frame_replaces_the_made_up_one(self) -> None:
        from PIL import Image, ImageOps

        with tempfile.TemporaryDirectory() as directory:
            base, drawn, output = (Path(directory) / name for name in ("base.png", "slash.png", "out"))
            figure().save(base)
            ImageOps.mirror(figure()).save(drawn)
            result = run(base, "warrior", output, "--frame", f"attack/1={drawn}")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('"drawn": ["attack/1"]', result.stdout)
            with Image.open(output / "warrior/attack/right/001.png") as frame:
                box = frame.getchannel("A").getbbox()
                self.assertEqual(frame.getpixel((box[0] + 1, 30))[:3], GOLD[:3])
            fresh = Path(directory) / "fresh"
            self.assertNotEqual(run(base, "warrior", fresh, "--frame", "jump/0=x.png").returncode, 0)
            self.assertFalse(fresh.exists())

    def test_placed_frames_stay_where_they_were_drawn_and_may_number_more_than_two(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            base, drawn, output = (Path(directory) / name for name in ("base.png", "swing.png", "out"))
            figure().save(base)
            self.assertEqual(run(base, "warrior", output).returncode, 0)
            shutil.copy(output / "warrior/idle/right/000.png", drawn)
            placed = [part for index in range(4) for part in ("--placed", f"attack/{index}={drawn}")]
            # --drawn-dx moves only the --frame drawings.
            result = run(base, "warrior", output, "--keep-x", "--drawn-dx", "2", "--frame", f"move/0={drawn}", *placed)
            self.assertEqual(result.returncode, 0, result.stderr)
            for index in range(4):
                self.assertEqual((output / f"warrior/attack/right/{index:03}.png").read_bytes(), drawn.read_bytes())
                self.assertTrue((output / f"warrior/attack/left/{index:03}.png").exists())
            self.assertNotEqual((output / "warrior/move/right/000.png").read_bytes(), drawn.read_bytes())
            gap = run(base, "warrior", Path(directory) / "gap", "--placed", f"attack/3={drawn}")
            self.assertNotEqual(gap.returncode, 0)
            self.assertIn("without a gap", gap.stderr)
            self.assertFalse((Path(directory) / "gap").exists())

    def test_keep_x_leaves_drawn_columns_and_only_moves_the_feet_row(self) -> None:
        from PIL import Image

        with tempfile.TemporaryDirectory() as directory:
            base, drawn, output = (Path(directory) / name for name in ("base.png", "step.png", "out"))
            figure().save(base)
            step = Image.new("RGBA", (64, 64))
            step.alpha_composite(figure().crop((0, 0, 64, 64)), (14, -10))
            step.save(drawn)
            result = run(base, "warrior", output, "--keep-x", "--frame", f"move/0={drawn}")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('"keep_x": true', result.stdout)
            with Image.open(output / "warrior/move/right/000.png") as frame:
                box = frame.getchannel("A").getbbox()
            self.assertEqual((box[0], box[2], box[3]), (24, 47, 56))
            wrong = Path(directory) / "wrong.png"
            figure().save(wrong)
            self.assertNotEqual(run(base, "warrior", Path(directory) / "w", "--keep-x", "--frame",
                                    f"move/0={wrong}").returncode, 0)

    def test_the_middle_between_both_feet_stands_on_the_axis(self) -> None:
        from PIL import Image, ImageDraw

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            image = Image.new("RGBA", (70, 70))
            draw = ImageDraw.Draw(image)
            for box in ((10, 20, 29, 49), (10, 50, 17, 59), (22, 50, 29, 55)):  # body, front foot, higher back foot
                draw.rectangle(box, fill=OUTLINE)
            draw.rectangle((11, 21, 28, 48), fill=STEEL)
            image.save(base)
            result = run(base, "warrior", output)
            self.assertEqual(result.returncode, 0, result.stderr)
            with Image.open(output / "warrior/idle/right/000.png") as frame:
                box = frame.getchannel("A").getbbox()
                self.assertEqual((box[0], box[2]), (22, 42))

    def test_drawn_dx_moves_drawn_frames_with_the_idle_frame(self) -> None:
        from PIL import Image

        with tempfile.TemporaryDirectory() as directory:
            base, drawn = Path(directory) / "base.png", Path(directory) / "step.png"
            figure().save(base)
            step = Image.new("RGBA", (64, 64))
            step.alpha_composite(figure().crop((0, 0, 64, 64)), (-6, -10))  # columns 4 to 27
            step.save(drawn)
            boxes = {}
            for moved in (-3, -6):  # the second one would leave the canvas by 2 px
                output = Path(directory) / f"out{moved}"
                result = run(base, "warrior", output, "--keep-x", "--drawn-dx", moved, "--frame", f"move/0={drawn}")
                self.assertEqual(result.returncode, 0, result.stderr)
                for name in ("idle", "move"):
                    with Image.open(output / f"warrior/{name}/right/000.png") as frame:
                        boxes[name, moved] = frame.getchannel("A").getbbox()[0]
            self.assertEqual((boxes["move", -3], boxes["move", -6]), (1, 0))
            self.assertEqual(boxes["idle", -6], boxes["idle", -3] + 2, "every frame is pushed back together")
            self.assertNotEqual(run(base, "warrior", Path(directory) / "w", "--drawn-dx", "2").returncode, 0)

    def test_base_without_a_full_outline_gets_one_in_every_frame(self) -> None:
        from PIL import Image, ImageDraw

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            image = figure()
            ImageDraw.Draw(image).point((10, 40), fill=STEEL)  # a body colour on the silhouette edge
            image.save(base)
            result = run(base, "warrior", output)
            self.assertEqual(result.returncode, 0, result.stderr)
            for name in NAMES:
                with Image.open(output / "warrior" / f"{name}.png") as frame:
                    rgba = frame.convert("RGBA")
                    for y in range(64):
                        for x in range(64):
                            if not rgba.getpixel((x, y))[3]:
                                continue
                            edge = any(not (0 <= x + dx < 64 and 0 <= y + dy < 64)
                                       or not rgba.getpixel((x + dx, y + dy))[3]
                                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                            if edge:
                                self.assertEqual(rgba.getpixel((x, y)), OUTLINE, f"({x},{y}) of {name}")

    def test_odd_feet_width_puts_the_extra_pixel_left_of_the_axis(self) -> None:
        from PIL import Image, ImageDraw

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            image = Image.new("RGBA", (70, 70))
            draw = ImageDraw.Draw(image)
            draw.rectangle((10, 20, 30, 59), fill=OUTLINE)
            draw.rectangle((11, 21, 29, 58), fill=STEEL)
            image.save(base)
            self.assertEqual(run(base, "warrior", output).returncode, 0)
            with Image.open(output / "warrior/idle/right/000.png") as frame:
                feet = frame.crop((0, 55, 64, 56)).getchannel("A").getbbox()
                self.assertEqual((feet[0], feet[2]), (21, 42))

    def test_a_drawn_frame_is_used_where_the_made_up_one_would_not_fit(self) -> None:
        from PIL import Image, ImageDraw

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            image = Image.new("RGBA", (70, 70))
            draw = ImageDraw.Draw(image)
            draw.rectangle((10, 4, 29, 59), fill=OUTLINE)
            draw.rectangle((11, 5, 28, 58), fill=STEEL)
            image.save(base)
            self.assertNotEqual(run(base, "warrior", Path(directory) / "none").returncode, 0)
            result = run(base, "warrior", output, "--frame", f"move/0={base}")
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_spider_frames_keep_the_top_rim(self) -> None:
        from PIL import Image

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            figure().crop((0, 25, 70, 70)).save(base)  # 35 px high, inside the mother spider's 46
            result = run(base, "mother_spider", output)
            self.assertEqual(result.returncode, 0, result.stderr)
            for name in NAMES:
                with Image.open(output / f"mother_spider/{name}.png") as frame:
                    box = frame.getchannel("A").getbbox()
                    top = [frame.getpixel((x, box[1])) for x in range(box[0], box[2]) if frame.getpixel((x, box[1]))[3]]
                    self.assertTrue(top and all(pixel[:3] == (226, 208, 160) for pixel in top), name)

    def test_a_weapon_past_the_canvas_edge_pushes_the_figure_back_in(self) -> None:
        from PIL import Image, ImageDraw

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            image = Image.new("RGBA", (70, 70))
            draw = ImageDraw.Draw(image)
            draw.rectangle((4, 20, 23, 59), fill=OUTLINE)  # 20 px body: its feet middle would sit on x = 32
            draw.rectangle((5, 21, 22, 58), fill=STEEL)
            draw.rectangle((24, 20, 59, 22), fill=OUTLINE)  # a 36 px axe: 22 + 56 = 78, 14 px past the edge
            image.save(base)
            result = run(base, "warrior", output, "--strike", "0", "--lunge", "0", "--lean", "0")
            self.assertEqual(result.returncode, 0, result.stderr)
            with Image.open(output / "warrior/idle/right/000.png") as frame:
                self.assertEqual(frame.getchannel("A").getbbox(), (8, 16, 64, 56))
                feet = frame.crop((0, 55, 64, 56)).getchannel("A").getbbox()
                self.assertEqual((feet[0], feet[2]), (8, 28))  # the feet move left by the overflow

    def test_made_up_frames_differ_from_the_base(self) -> None:
        from PIL import Image, ImageChops

        with tempfile.TemporaryDirectory() as directory:
            base, output = Path(directory) / "base.png", Path(directory) / "out"
            figure().save(base)
            self.assertEqual(run(base, "warrior", output).returncode, 0)
            frames = output / "warrior"
            with Image.open(frames / "idle/right/000.png") as idle:
                for name in ("idle/right/001.png", "move/right/000.png", "move/right/001.png", "attack/right/000.png"):
                    with Image.open(frames / name) as other:
                        self.assertIsNotNone(ImageChops.difference(idle, other).getbbox(), name)


if __name__ == "__main__":
    unittest.main()
