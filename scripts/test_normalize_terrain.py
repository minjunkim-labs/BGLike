"""Verify normalized dark-dungeon terrain and prop assets (docs/design/pixel-art.md, #912, #959)."""

import importlib.util
import json
import math
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "scenes/combat/art"
MANIFEST = ART / "sources/world_generation.json"
MIN_TERRAIN_MEAN_LUMA = 0.05
# docs/design/pixel-art.md: the master palette (#981) stays at 64 colours or fewer.
MASTER_PALETTE_CAP = 64
SOURCES = ART / "sources"
OUTLINE = (9, 11, 14)
TILE_ASSETS = ("terrain/floor_tiles", "terrain/wall", "terrain/antlion")
# Overlays that code draws: checked for colour and regeneration, but they have open edges on purpose.
OVERLAY_ASSETS = ("terrain/grass_fringe", "terrain/grass_lip")
NEIGHBORS = ((1, 0), (-1, 0), (0, 1), (0, -1))
# One colour on nearly all of a tile reads as a flat field (#959 grass).
MAX_FLOOR_COLOUR_SHARE = 0.70
# Drawn grass keeps a calm base on purpose: its shapes sit on the edges, so a quiet tile lies beside busy ones.
# The 16 tiles are judged together, as the map lays them.
MAX_GRASS_COLOUR_SHARE = 0.75
# Neighbouring tones of one material in the master palette sit about 10-20 RGB apart, so a mean that moved
# more than about one tone step means the palette changed the material's hue, not just its speckle.
MAX_FLOOR_MEAN_SHIFT = 10.0


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def read_rgba_png(
    path: Path, *, expected_size: tuple[int, int] | None = None
) -> tuple[int, int, list[list[tuple[int, int, int, int]]]]:
    """Decode an 8-bit RGB or RGBA PNG using only the Python standard library."""
    if expected_size is None:
        data = path.read_bytes()
    else:
        expected_width, expected_height = expected_size
        file_limit = (4 * expected_width + 1) * expected_height + 64 * 1024
        with path.open("rb") as source:
            data = source.read(file_limit + 1)
        if len(data) > file_limit:
            raise AssertionError(f"PNG exceeds the file size limit: {path}")
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError(f"Missing PNG signature: {path}")
    pos = 8
    header = None
    compressed = bytearray()
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        kind = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            compressed.extend(body)
        elif kind == b"IEND":
            break
        pos += 12 + length
    if header is None:
        raise AssertionError(f"Missing IHDR chunk: {path}")
    width, height, depth, color_type, compression, filter_method, interlace = header
    if expected_size is not None and (width, height) != expected_size:
        raise AssertionError(f"Expected {expected_size}, found {(width, height)}: {path}")
    if depth != 8 or color_type not in (2, 6) or compression != 0 or filter_method != 0 or interlace != 0:
        raise AssertionError(
            f"Unsupported PNG format in {path}: depth={depth}, color_type={color_type}, interlace={interlace}"
        )
    bpp = 4 if color_type == 6 else 3
    stride = width * bpp
    if expected_size is None:
        raw = zlib.decompress(compressed)
    else:
        scanline_bytes = (stride + 1) * height
        inflater = zlib.decompressobj()
        raw = inflater.decompress(compressed, scanline_bytes + 1)
        if len(raw) != scanline_bytes or not inflater.eof or inflater.unused_data:
            raise AssertionError(f"PNG scanlines do not match the declared size: {path}")
    prev = bytearray(stride)
    rows: list[list[tuple[int, int, int, int]]] = []
    offset = 0
    for _ in range(height):
        flt = raw[offset]
        offset += 1
        scan = bytearray(raw[offset:offset + stride])
        offset += stride
        if flt == 0:
            pass
        elif flt == 1:
            for i in range(bpp, stride):
                scan[i] = (scan[i] + scan[i - bpp]) & 0xFF
        elif flt == 2:
            for i in range(stride):
                scan[i] = (scan[i] + prev[i]) & 0xFF
        elif flt == 3:
            for i in range(stride):
                left = scan[i - bpp] if i >= bpp else 0
                scan[i] = (scan[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif flt == 4:
            for i in range(stride):
                left = scan[i - bpp] if i >= bpp else 0
                up = prev[i]
                up_left = prev[i - bpp] if i >= bpp else 0
                scan[i] = (scan[i] + _paeth(left, up, up_left)) & 0xFF
        else:
            raise AssertionError(f"Unknown PNG filter type {flt} in {path}")
        if bpp == 4:
            rows.append([(scan[i], scan[i + 1], scan[i + 2], scan[i + 3]) for i in range(0, stride, 4)])
        else:
            rows.append([(scan[i], scan[i + 1], scan[i + 2], 255) for i in range(0, stride, 3)])
        prev = scan
    return width, height, rows


def rec601_luma(r: int, g: int, b: int) -> float:
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255.0


def opaque_pixels(rows: list[list[tuple[int, int, int, int]]], x0: int = 0, x1: int | None = None):
    pixels = []
    for row in rows:
        for r, g, b, a in row[x0:x1]:
            if a >= 128:
                pixels.append((r, g, b, a))
    return pixels


def first_column(variants: dict[str, int], material: str) -> int:
    """Where a material starts in the floor atlas: the materials stand in manifest order."""
    names = list(variants)
    return sum(variants[name] for name in names[:names.index(material)])


class NormalizeTerrainTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))

    def test_manifest_records_dark_tone_parameters(self) -> None:
        dark_tone = self.manifest["normalization"].get("dark_tone")
        self.assertIsInstance(dark_tone, dict)
        self.assertEqual(dark_tone["luma_model"], "rec601")
        self.assertLessEqual(dark_tone["max_terrain_mean_luma"], 0.35)
        for group in ("terrain", "props"):
            cfg = dark_tone[group]
            for key in ("brightness", "saturation", "tint", "tint_strength"):
                self.assertIn(key, cfg, f"dark_tone.{group}.{key}")
        self.assertGreater(dark_tone["props"]["brightness"], dark_tone["terrain"]["brightness"])

    def test_floor_tiles_dimensions_luma_and_distinctness(self) -> None:
        width, height, rows = read_rgba_png(ART / "terrain/floor_tiles.png")
        self.assertEqual((width, height), (sum(self.manifest["normalization"]["variants"].values()) * 64, 32))
        material_order = self.manifest["normalization"]["material_order"]
        variants = self.manifest["normalization"]["variants"]
        self.assertEqual(material_order, ["grass", "path", "stone", "water"])
        self.assertEqual(list(variants), material_order)
        max_luma = self.manifest["normalization"]["dark_tone"]["max_terrain_mean_luma"]
        mean_rgb_by_kind: dict[str, tuple[float, float, float]] = {}
        for name in material_order:
            kind_pixels = []
            for variant in range(variants[name]):
                x0 = (first_column(variants, name) + variant) * 64
                tile_pixels = opaque_pixels(rows, x0, x0 + 64)
                self.assertGreater(len(tile_pixels), 0, f"{name}[{variant}] has no opaque pixels")
                mean_luma = sum(rec601_luma(r, g, b) for r, g, b, _ in tile_pixels) / len(tile_pixels)
                self.assertLess(
                    mean_luma, max_luma,
                    f"floor {name}[{variant}] mean luma {mean_luma:.4f} >= {max_luma}",
                )
                self.assertGreater(
                    mean_luma, MIN_TERRAIN_MEAN_LUMA,
                    f"floor {name}[{variant}] mean luma {mean_luma:.4f} <= {MIN_TERRAIN_MEAN_LUMA}",
                )
                kind_pixels.extend(tile_pixels)
            count = len(kind_pixels)
            mean_rgb_by_kind[name] = (
                sum(r for r, _, _, _ in kind_pixels) / (count * 255.0),
                sum(g for _, g, _, _ in kind_pixels) / (count * 255.0),
                sum(b for _, _, b, _ in kind_pixels) / (count * 255.0),
            )
        names = list(mean_rgb_by_kind)
        for i, first in enumerate(names):
            for second in names[i + 1:]:
                a = mean_rgb_by_kind[first]
                b = mean_rgb_by_kind[second]
                distance = math.dist(a, b)
                self.assertGreater(
                    distance, 0.03,
                    f"floor materials {first} and {second} are too similar (RGB dist {distance:.4f})",
                )

    def test_wall_dimensions_and_luma(self) -> None:
        width, height, rows = read_rgba_png(ART / "terrain/wall.png")
        self.assertEqual((width, height), (64, 64))
        pixels = opaque_pixels(rows)
        self.assertEqual(len(pixels), 64 * 64)
        max_luma = self.manifest["normalization"]["dark_tone"]["max_terrain_mean_luma"]
        mean_luma = sum(rec601_luma(r, g, b) for r, g, b, _ in pixels) / len(pixels)
        self.assertLess(mean_luma, max_luma, f"wall mean luma {mean_luma:.4f}")
        self.assertGreater(mean_luma, MIN_TERRAIN_MEAN_LUMA, f"wall mean luma {mean_luma:.4f}")

    def test_props_exist_with_expected_dimensions(self) -> None:
        self.assertEqual(len(self.manifest["props"]), 6)
        for item in self.manifest["props"]:
            expected = tuple(int(v) * 2 for v in item["frame_size"].split("x"))
            path = ART / "props" / f"{item['id']}.png"
            self.assertTrue(path.is_file(), f"Missing prop asset: {path}")
            width, height, rows = read_rgba_png(path)
            self.assertEqual((width, height), expected, item["id"])
            pixels = opaque_pixels(rows)
            self.assertGreater(len(pixels), 0, f"Empty prop asset: {item['id']}")

    def test_antlion_overlay_dimensions_luma_and_distinctness(self) -> None:
        path = ART / "terrain/antlion.png"
        self.assertTrue(path.is_file(), f"Missing antlion overlay asset: {path}")
        width, height, rows = read_rgba_png(path)
        self.assertEqual((width, height), (64, 32))
        for cx, cy in ((0, 0), (63, 0), (0, 31), (63, 31)):
            self.assertEqual(rows[cy][cx][3], 0, f"antlion corner ({cx},{cy}) must be transparent")
        pixels = opaque_pixels(rows)
        self.assertGreater(len(pixels), 0, "antlion overlay has no opaque pixels")
        max_luma = self.manifest["normalization"]["dark_tone"]["max_terrain_mean_luma"]
        mean_luma = sum(rec601_luma(r, g, b) for r, g, b, _ in pixels) / len(pixels)
        self.assertLess(mean_luma, max_luma, f"antlion mean luma {mean_luma:.4f} >= {max_luma}")
        self.assertGreater(
            mean_luma, MIN_TERRAIN_MEAN_LUMA,
            f"antlion mean luma {mean_luma:.4f} <= {MIN_TERRAIN_MEAN_LUMA}",
        )
        antlion_rgb = (
            sum(r for r, _, _, _ in pixels) / (len(pixels) * 255.0),
            sum(g for _, g, _, _ in pixels) / (len(pixels) * 255.0),
            sum(b for _, _, b, _ in pixels) / (len(pixels) * 255.0),
        )
        _, _, floor_rows = read_rgba_png(ART / "terrain/floor_tiles.png")
        variants = self.manifest["normalization"]["variants"]
        path_column = first_column(variants, "path")
        path_pixels = opaque_pixels(floor_rows, path_column * 64, (path_column + variants["path"]) * 64)
        path_rgb = (
            sum(r for r, _, _, _ in path_pixels) / (len(path_pixels) * 255.0),
            sum(g for _, g, _, _ in path_pixels) / (len(path_pixels) * 255.0),
            sum(b for _, _, b, _ in path_pixels) / (len(path_pixels) * 255.0),
        )
        distance = math.dist(antlion_rgb, path_rgb)
        self.assertGreater(
            distance, 0.03,
            f"antlion overlay and path floor are too similar (RGB dist {distance:.4f})",
        )


def silhouette_edge(rows: list[list[tuple[int, int, int, int]]], x0: int = 0, x1: int | None = None):
    """Opaque pixels with a transparent 4-neighbour or the canvas edge within columns x0..x1."""
    x1 = len(rows[0]) if x1 is None else x1
    return [(x, y) for y, row in enumerate(rows) for x in range(x0, x1) if row[x][3] and any(
        not (x0 <= x + dx < x1 and 0 <= y + dy < len(rows)) or not rows[y + dy][x + dx][3]
        for dx, dy in NEIGHBORS)]


class TerrainPixelRulesTest(unittest.TestCase):
    """The #959 pixel rules: master palette for every asset, outline on props only."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
        cls.rules = cls.manifest["normalization"]["resampling"]
        cls.palette = {tuple(int(value[i:i + 2], 16) for i in (1, 3, 5)) for value in cls.rules["master_palette"]}
        cls.assets = {name: read_rgba_png(ART / f"{name}.png")[2]
                      for name in TILE_ASSETS + OVERLAY_ASSETS + tuple(f"props/{item['id']}" for item in cls.manifest["props"])}

    def test_master_palette_stays_under_the_cap_with_the_outline(self) -> None:
        self.assertEqual(len(self.rules["master_palette"]), len(self.palette))
        self.assertLessEqual(len(self.palette), MASTER_PALETTE_CAP)
        self.assertEqual(tuple(self.rules["outline"]), OUTLINE)
        self.assertIn(OUTLINE, self.palette)

    def test_every_opaque_pixel_uses_the_master_palette(self) -> None:
        for name, rows in self.assets.items():
            self.assertTrue({pixel[3] for row in rows for pixel in row} <= {0, 255}, name)
            colours = {pixel[:3] for row in rows for pixel in row if pixel[3]}
            self.assertLessEqual(colours, self.palette, f"{name}: {len(colours - self.palette)} colours off palette")

    def test_props_have_the_outline_on_every_silhouette_edge(self) -> None:
        for item in self.manifest["props"]:
            name = f"props/{item['id']}"
            rows = self.assets[name]
            for x, y in silhouette_edge(rows):
                self.assertEqual(rows[y][x][:3], OUTLINE, f"silhouette edge ({x},{y}) of {name}")

    def test_no_floor_material_is_a_flat_field(self) -> None:
        def share(first: int, count: int) -> float:
            pixels = [pixel[:3] for pixel in opaque_pixels(rows, first * 64, (first + count) * 64)]
            return max(pixels.count(colour) for colour in set(pixels)) / len(pixels)

        rows = self.assets["terrain/floor_tiles"]
        variants = self.manifest["normalization"]["variants"]
        self.assertLessEqual(share(0, variants["grass"]), MAX_GRASS_COLOUR_SHARE, "grass")
        for tile in range(variants["grass"], sum(variants.values())):
            self.assertLessEqual(share(tile, 1), MAX_FLOOR_COLOUR_SHARE, f"floor tile {tile}")

    def test_tiles_have_no_outline_on_their_edges(self) -> None:
        width = 64
        for name in TILE_ASSETS:
            rows = self.assets[name]
            for x0 in range(0, len(rows[0]), width):
                edge = silhouette_edge(rows, x0, x0 + width)
                self.assertTrue(edge, name)
                self.assertNotIn(OUTLINE, {rows[y][x][:3] for x, y in edge}, f"{name} tile at x={x0}")


@unittest.skipUnless(importlib.util.find_spec("PIL"), "The asset generator requires Pillow")
class NormalizeTerrainGeneratorTest(unittest.TestCase):
    def test_regeneration_matches_the_committed_assets(self) -> None:
        outputs = [f"{name}.png" for name in TILE_ASSETS + OVERLAY_ASSETS] + [
            f"props/{item['id']}.png" for item in json.loads(MANIFEST.read_text(encoding="utf-8"))["props"]]
        with tempfile.TemporaryDirectory() as directory:
            for run in ("first", "second"):
                command = [sys.executable, str(SOURCES / "normalize_terrain.py"), str(SOURCES), str(Path(directory) / run)]
                result = subprocess.run(command, capture_output=True, text=True, timeout=120)
                self.assertEqual(result.returncode, 0, result.stderr)
            for name in outputs:
                first = (Path(directory) / "first" / name).read_bytes()
                self.assertEqual(first, (Path(directory) / "second" / name).read_bytes(), f"not deterministic: {name}")
                self.assertEqual(first, (ART / name).read_bytes(), f"committed asset differs from regeneration: {name}")

    def test_floor_materials_keep_their_mean_colour(self) -> None:
        """A floor tile from a source picture stays near the plain Nearest shrink and dark tone, without a palette."""
        sys.path.insert(0, str(SOURCES))
        try:
            from normalize_terrain import apply_dark_tone, diamond, resample_texture
        finally:
            sys.path.remove(str(SOURCES))
        manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
        sources = {item["id"]: item["source_path"] for item in manifest["materials"] if "source_path" in item}
        tone = manifest["normalization"]["dark_tone"]["terrain"]
        _, _, rows = read_rgba_png(ART / "terrain/floor_tiles.png")
        variants = manifest["normalization"]["variants"]
        for name in [name for name in variants if name in sources]:
            plain = apply_dark_tone(resample_texture(SOURCES / sources[name]), tone)
            for variant in range(variants[name]):
                x0 = (first_column(variants, name) + variant) * 64
                final = opaque_pixels(rows, x0, x0 + 64)
                reference = [pixel for pixel in diamond(plain, variant * 16).getdata() if pixel[3]]
                means = [[sum(pixel[i] for pixel in group) / len(group) for i in range(3)] for group in (final, reference)]
                shift = math.dist(*means)
                self.assertLessEqual(shift, MAX_FLOOR_MEAN_SHIFT, f"{name}[{variant}] mean moved {shift:.1f}")

    def test_prop_outline_does_not_grow_the_plain_resample(self) -> None:
        from PIL import Image

        sys.path.insert(0, str(SOURCES))
        try:
            from normalize_terrain import resample_prop
        finally:
            sys.path.remove(str(SOURCES))
        manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
        for item in manifest["props"]:
            if "drawn_by" in item:
                continue  # drawn by code at its final size: there is no larger source to shrink
            plain = resample_prop(SOURCES / item["source_path"], item["frame_size"], manifest["normalization"]["resampling"])
            with Image.open(ART / "props" / f"{item['id']}.png") as final:
                alpha = final.getchannel("A")
                self.assertEqual(alpha.getbbox(), plain.getchannel("A").getbbox(), item["id"])
                self.assertEqual(alpha.tobytes(), plain.getchannel("A").tobytes(), item["id"])


if __name__ == "__main__":
    unittest.main()
