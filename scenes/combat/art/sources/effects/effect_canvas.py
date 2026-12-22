"""Shared drawing helpers for the combat effect scripts (docs/design/pixel-art.md, 효과 빛과 빠른 프레임 절).

Standard library only (zlib, struct, binascii), so the same command writes the same bytes without Pillow. Every
colour is one of the 32 colours of the unit palette (scenes/combat/art/sources/palettes/unit_palette.hex).
"""

from pathlib import Path
import binascii
import math
import struct
import sys
import zlib

MARGIN = 2
FRAMES = 8
GLOW_LEVELS = 6
OUTLINE = (9, 11, 14)  # #090B0E
IVORY = (242, 233, 216)  # #F2E9D8
BONE = (226, 208, 160)  # #E2D0A0
STONE_MID = (150, 140, 121)  # #968C79
STONE_DARK = (104, 94, 98)  # #685E62
GOLD_LIGHT = (255, 229, 154)  # #FFE59A
GOLD = (229, 169, 82)  # #E5A952
GOLD_DARK = (160, 106, 48)  # #A06A30
EARTH_LIGHT = (176, 120, 72)  # #B07848
EARTH = (138, 92, 56)  # #8A5C38
EARTH_DARK = (74, 46, 38)  # #4A2E26
RED = (190, 90, 100)  # #BE5A64
RED_DARK = (122, 48, 64)  # #7A3040
MINT_LIGHT = (158, 240, 230)  # #9EF0E6
MINT = (111, 176, 168)  # #6FB0A8
MINT_DARK = (72, 128, 132)  # #488084


def png_chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", binascii.crc32(body) & 0xFFFFFFFF)


def encode_png(canvas, width, height):
    raw = bytearray()
    for y in range(height):
        raw.append(0)  # filter type: none
        for x in range(width):
            color = canvas.get((x, y))
            raw.extend((*color, 255) if color else (0, 0, 0, 0))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))


def encode_glow_png(pixels, width=64, height=64):
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for x in range(width):
            raw.extend(pixels.get((x, y), (0, 0, 0, 0)))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))


class Canvas:
    def __init__(self, width, height):
        self.width = width
        self.height = height
        self.pixels = {}

    def put(self, x, y, color):
        if MARGIN <= x < self.width - MARGIN and MARGIN <= y < self.height - MARGIN:
            self.pixels[(x, y)] = color

    def outline(self):
        """Dark outline on every empty 4-neighbour of a filled pixel."""
        edge = set()
        for x, y in self.pixels:
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) not in self.pixels:
                    edge.add((nx, ny))
        for x, y in edge:
            self.put(x, y, OUTLINE)

    def flipped_vertically(self):
        flipped = Canvas(self.width, self.height)
        for (x, y), color in self.pixels.items():
            flipped.put(x, self.height - 1 - y, color)
        return flipped

    def png(self):
        return encode_png(self.pixels, self.width, self.height)


def ring_value(x, y, cx, cy, rx, ry):
    return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2


class Rng:
    """Small LCG so frames do not depend on Python's random module version."""

    def __init__(self, seed):
        self.state = seed

    def uniform(self, low, high):
        self.state = (self.state * 1103515245 + 12345) & 0x7FFFFFFF
        return low + (high - low) * self.state / 0x7FFFFFFF


def shaded_ball(canvas, cx, cy, radius, dark, mid, light, shine):
    """Ball lit from the top left: shadow, base, light and one shine pixel."""
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy <= radius * radius + radius * 0.6:
                side = -(dx + dy) / max(1, radius)
                canvas.put(cx + dx, cy + dy, light if side > 0.35 else (mid if side > -0.45 else dark))
    if radius >= 2:
        canvas.put(cx - radius // 2, cy - radius // 2, shine)


def spark(canvas, cx, cy, radius, colors, turned=False):
    """Four-pointed sparkle with thin tips. colors go from the core to the tips; turned draws it as an x."""
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            a, b = ((dx + dy) * 0.7071, (dx - dy) * 0.7071) if turned else (dx, dy)
            reach = (math.sqrt(abs(a)) + math.sqrt(abs(b))) / math.sqrt(max(1, radius))
            if reach <= 1.02:
                canvas.put(cx + dx, cy + dy, colors[min(len(colors) - 1, int(reach * len(colors)))])


def glow_ellipse(cx, cy, rx, ry, color, strength, width=64, height=64):
    """Soft glow as {(x, y): (r, g, b, a)}, alpha stepped in GLOW_LEVELS bands so it stays pixel-like."""
    pixels = {}
    if strength <= 0:
        return pixels
    for y in range(MARGIN, height - MARGIN):
        for x in range(MARGIN, width - MARGIN):
            d = math.sqrt(((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2)
            if d < 1.0:
                level = math.ceil((1.0 - d) ** 1.5 * GLOW_LEVELS) / GLOW_LEVELS
                alpha = round(255 * strength * level)
                if alpha:
                    pixels[(x, y)] = (*color, alpha)
    return pixels


def glow_around(canvas, color, radius, strength):
    """Soft glow that follows the drawn shape: alpha is the share of drawn pixels within radius, in GLOW_LEVELS bands."""
    pixels = {}
    disc = [(dx, dy) for dy in range(-radius, radius + 1) for dx in range(-radius, radius + 1)
            if dx * dx + dy * dy <= radius * radius]
    for y in range(MARGIN, canvas.height - MARGIN):
        for x in range(MARGIN, canvas.width - MARGIN):
            near = sum((x + dx, y + dy) in canvas.pixels for dx, dy in disc)
            alpha = round(255 * strength * math.ceil(near / len(disc) * GLOW_LEVELS) / GLOW_LEVELS)
            if alpha:
                pixels[(x, y)] = (*color, alpha)
    return pixels


def write_frames(argv, script, effects, glows=()):
    """Command line of every effect script: write <output-directory>/<folder>/000.png ... and print the paths.

    effects are (folder, frame count, draw) with draw(index) -> Canvas; glows are
    (folder, frame count, draw, (width, height)) with draw(index) -> soft-alpha pixels.
    """
    if len(argv) != 2:
        print("usage: %s <output-directory>" % script, file=sys.stderr)
        return 2
    images = [(folder, index, draw(index).png()) for folder, count, draw in effects for index in range(count)]
    images += [(folder, index, encode_glow_png(draw(index), *size))
               for folder, count, draw, size in glows for index in range(count)]
    for folder, index, data in images:
        path = Path(argv[1]) / folder / ("%03d.png" % index)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        print(path)
    return 0
