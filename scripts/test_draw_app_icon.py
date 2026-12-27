"""Seam: the public CLI of scenes/combat/art/sources/icons/draw_app_icon.py and the icon settings in project.godot (#901)."""

from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[1]
GENERATOR = ROOT / "scenes/combat/art/sources/icons/draw_app_icon.py"
PROJECT = (ROOT / "project.godot").read_text(encoding="utf-8")
sys.path.insert(0, str(GENERATOR.parent))
import draw_app_icon  # noqa: E402


def run_generator(output):
    subprocess.run([sys.executable, str(GENERATOR), str(output)], check=True, capture_output=True)


def ico_images(data):
    """Return {pixel size: PNG bytes} of an .ico file."""
    count = struct.unpack("<HHH", data[:6])[2]
    entries = [struct.unpack("<BBBBHHII", data[6 + 16 * i:22 + 16 * i]) for i in range(count)]
    return {entry[0] or 256: data[entry[7]:entry[7] + entry[6]] for entry in entries}


def icns_images(data):
    """Return {icon type: PNG bytes} of an .icns file."""
    images, position = {}, 8
    while position < len(data):
        kind, length = struct.unpack(">4sI", data[position:position + 8])
        images[kind] = data[position + 8:position + length]
        position += length
    return images


def unpacked(png):
    """Return the header and unpacked pixel rows. zlib builds pack the same pixels into different bytes."""
    end = png.index(b"IDAT") + 4
    length = struct.unpack(">I", png[end - 8:end - 4])[0]
    return png[:end - 8], zlib.decompress(png[end:end + length])


def pixels(png):
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / "image.png"
        path.write_bytes(png)
        return draw_app_icon.read_rgba(path)


class AppIconTest(unittest.TestCase):
    def test_committed_icons_match_the_generator(self):
        with tempfile.TemporaryDirectory() as output:
            run_generator(output)
            made = {name: (Path(output) / name).read_bytes() for name in ("icon.png", "icon.ico", "icon.icns")}
        committed = {name: (ROOT / name).read_bytes() for name in made}
        self.assertEqual(unpacked(made["icon.png"]), unpacked(committed["icon.png"]))
        for name, unpack in (("icon.ico", ico_images), ("icon.icns", icns_images)):
            new, old = unpack(made[name]), unpack(committed[name])
            self.assertEqual(list(new), list(old), name)
            for key in new:
                self.assertTrue(unpacked(new[key]) == unpacked(old[key]), f"{name} {key}")

    def test_windows_icon_has_every_size_and_uses_the_drawn_small_ones(self):
        images = ico_images((ROOT / "icon.ico").read_bytes())
        # Godot keeps its own icon for a missing size of 16, 32, 48, 64, 128 or 256.
        self.assertEqual(list(images), [16, 24, 32, 48, 64, 128, 256])
        for size, png in images.items():
            width, height, rows = pixels(png)
            self.assertEqual((width, height), (size, size))
            corner = 0 if size > 16 else 255
            self.assertEqual({rows[y][x][3] for y in (0, -1) for x in (0, -1)}, {corner}, f"{size} px corners")
            if size <= 64:
                _, _, dots = draw_app_icon.read_rgba(draw_app_icon.SOURCES / f"dots_{size}.png")
                self.assertTrue(all(pixel in (dot, (0, 0, 0, 0)) for row, source in zip(rows, dots)
                                    for pixel, dot in zip(row, source)))
        self.assertEqual(pixels(images[256]), pixels((ROOT / "icon.png").read_bytes()))

    def test_mac_icon_has_a_margin_and_every_size(self):
        images = icns_images((ROOT / "icon.icns").read_bytes())
        self.assertEqual({kind: pixels(png)[0] for kind, png in images.items()}, draw_app_icon.ICNS_TYPES)
        for kind, png in images.items():
            size, _, rows = pixels(png)
            opaque = [x for x, pixel in enumerate(rows[size // 2]) if pixel[3] == 255]
            self.assertTrue(0.09 * size <= opaque[0] <= 0.13 * size, kind)
            self.assertEqual(opaque[-1], size - 1 - opaque[0], kind)

    def test_read_rgba_follows_rfc2083_paeth_tie_breaking(self):
        # Row 0 (filter=0): (20, 20, 0, 255), (10, 40, 0, 255)
        # Row 1 (filter=4, Paeth):
        #   x=0: (40, 10, 0, 255) encoded from a=0, b=(20,20,0,255), c=0
        #   x=1: r has a=40, b=10, c=20 -> pa=10 == pc=10, RFC 2083 picks left (40), not corner (20)
        #        g has a=10, b=40, c=20 -> pb=10 == pc=10, RFC 2083 picks up (40), not corner (20)
        row0 = bytes([0, 20, 20, 0, 255, 10, 40, 0, 255])
        row1 = bytes([4, 20, 246, 0, 0, 5, 6, 0, 0])
        header = struct.pack(">IIBBBBB", 2, 2, 8, 6, 0, 0, 0)
        png = (
            b"\x89PNG\r\n\x1a\n"
            + draw_app_icon.png_chunk(b"IHDR", header)
            + draw_app_icon.png_chunk(b"IDAT", zlib.compress(row0 + row1))
            + draw_app_icon.png_chunk(b"IEND", b"")
        )
        with tempfile.TemporaryDirectory() as directory:
            sample = Path(directory) / "paeth.png"
            sample.write_bytes(png)
            width, height, rows = draw_app_icon.read_rgba(sample)
        self.assertEqual((width, height), (2, 2))
        self.assertEqual(rows[1][0], (40, 10, 0, 255))
        self.assertEqual(rows[1][1], (45, 46, 0, 255))

    def test_project_and_presets_use_the_icons_and_clear_color_splash(self):
        self.assertIn('config/icon="res://icon.png"', PROJECT)
        self.assertIn('config/windows_native_icon="res://icon.ico"', PROJECT)
        self.assertIn('boot_splash/image="res://icon.png"', PROJECT)
        self.assertIn("boot_splash/stretch_mode=0", PROJECT)
        self.assertIn("boot_splash/use_filter=false", PROJECT)
        clear = re.search(r"default_clear_color=(Color\([^)]*\))", PROJECT).group(1)
        self.assertIn(f"boot_splash/bg_color={clear}", PROJECT)
        presets = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
        for name, icon in (("Windows Desktop", "icon.ico"), ("macOS", "icon.icns")):
            preset = presets.split(f'name="{name}"', 1)[1].split("\nname=", 1)[0]
            self.assertIn(f'\napplication/icon="res://{icon}"\n', preset)


if __name__ == "__main__":
    unittest.main()
