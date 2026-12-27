#!/usr/bin/env python3
"""Build the app icon files from the dot art in app_icon/ (#901).

Usage: python3 scenes/combat/art/sources/icons/draw_app_icon.py <output-directory>
Writes icon.png (project icon and boot splash), icon.ico (Windows) and icon.icns (macOS).

Standard library only. The picture is drawn separately at 16, 24, 32, 48 and 64 dots, so small icons are not
shrunk copies. Its origin (a Codex draft, then corrected) is in app_icon_generation.json.
"""

import struct
import sys
import zlib
from pathlib import Path

SOURCES = Path(__file__).resolve().parent / "app_icon"
DRAWN = {16: 0, 24: 2, 32: 2, 48: 4, 64: 5}  # drawn size in dots: corner radius in dots
ICO_SIZES = (16, 24, 32, 48, 64, 128, 256)
# icns type: pixel size. ic11-ic14 are the 2x variants of 16, 32, 128 and 256.
ICNS_TYPES = {b"ic11": 32, b"ic12": 64, b"ic07": 128, b"ic13": 256, b"ic08": 256, b"ic14": 512, b"ic09": 512,
              b"ic10": 1024}
MAC_TILES = {1024: 832, 64: 48, 32: 24}  # icon size: tile size, about 10% margin on each side
MAC_CORNER = 185 / 824  # corner radius over tile size in Apple's icon template
CLEAR = (0, 0, 0, 0)


def read_rgba(path):
    """Return (width, height, rows of RGBA tuples) from a non-interlaced 8-bit RGBA PNG."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("missing PNG signature")
    position, compressed, header = 8, b"", None
    while position < len(data):
        length, kind = struct.unpack(">I4s", data[position:position + 8])
        body = data[position + 8:position + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            compressed += body
        position += 12 + length
    if header is None:
        raise ValueError("missing PNG IHDR chunk")
    width, height, depth, color_type, _, _, interlace = header
    if (depth, color_type, interlace) != (8, 6, 0):
        raise ValueError("8-bit non-interlaced RGBA only")
    raw, stride = zlib.decompress(compressed), width * 4
    rows, previous = [], bytearray(stride)
    for y in range(height):
        start = y * (stride + 1)
        mode, line = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        if mode not in (0, 1, 2, 3, 4):
            raise ValueError(f"unsupported PNG filter mode: {mode}")
        for i in range(stride):
            left = line[i - 4] if i >= 4 else 0
            up = previous[i]
            corner = previous[i - 4] if i >= 4 else 0
            if mode == 1:
                line[i] = (line[i] + left) & 255
            elif mode == 2:
                line[i] = (line[i] + up) & 255
            elif mode == 3:
                line[i] = (line[i] + (left + up) // 2) & 255
            elif mode == 4:
                estimate = left + up - corner
                dist_left = abs(estimate - left)
                dist_up = abs(estimate - up)
                dist_corner = abs(estimate - corner)
                if dist_left <= dist_up and dist_left <= dist_corner:
                    near = left
                elif dist_up <= dist_corner:
                    near = up
                else:
                    near = corner
                line[i] = (line[i] + near) & 255
        rows.append([tuple(line[x * 4:x * 4 + 4]) for x in range(width)])
        previous = line
    return width, height, rows


def drawn_size(size):
    """Return the largest drawn size that fits size a whole number of times."""
    return max(dots for dots in DRAWN if size % dots == 0)


def draw_tile(size):
    """Return the opaque dot art at size x size."""
    dots = drawn_size(size)
    _, _, rows = read_rgba(SOURCES / f"dots_{dots}.png")
    scale = size // dots
    return [[pixel for pixel in row for _ in range(scale)] for row in rows for _ in range(scale)]


def draw_icon(size=256):
    """Return the Windows and project icon: the dot art with corners cut in whole dots."""
    canvas, dots = draw_tile(size), drawn_size(size)
    scale, radius = size // dots, DRAWN[dots]
    for y in range(radius):
        for x in range(radius):
            if (radius - x - 0.5) ** 2 + (radius - y - 0.5) ** 2 > radius * radius:
                for row in (*range(y * scale, (y + 1) * scale), *range(size - (y + 1) * scale, size - y * scale)):
                    canvas[row][x * scale:(x + 1) * scale] = [CLEAR] * scale
                    canvas[row][size - (x + 1) * scale:size - x * scale] = [CLEAR] * scale
    return canvas


def corner_coverage(size):
    """Return rows of 0..1 coverage of a size x size square with smooth macOS corners (4x4 samples per pixel)."""
    radius = size * MAC_CORNER
    rows = [[1.0] * size for _ in range(size)]
    for y in range(int(radius) + 1):
        for x in range(int(radius) + 1):
            inside = 0
            for i in range(16):
                dx, dy = radius - x - (i % 4 + 0.5) / 4, radius - y - (i // 4 + 0.5) / 4
                inside += dx <= 0 or dy <= 0 or dx * dx + dy * dy <= radius * radius
            for row, column in ((y, x), (y, size - 1 - x), (size - 1 - y, x), (size - 1 - y, size - 1 - x)):
                rows[row][column] = inside / 16
    return rows


def average(pixels):
    """Return the mean of RGBA pixels, weighting each color by its alpha."""
    alpha = sum(pixel[3] for pixel in pixels)
    if not alpha:
        return CLEAR
    return (*((sum(pixel[c] * pixel[3] for pixel in pixels) + alpha // 2) // alpha for c in range(3)),
            round(alpha / len(pixels)))


def draw_mac_icon(size):
    """Return the macOS icon: a rounded tile inside an empty margin, like other Dock icons.

    The drawn dots stay whole at 1024, 64 and 32 px. The sizes between are the 1024 px picture averaged down.
    """
    if size in MAC_TILES:
        tile = MAC_TILES[size]
        art, coverage, margin = draw_tile(tile), corner_coverage(tile), (size - tile) // 2
        canvas = [[CLEAR] * size for _ in range(size)]
        for y in range(tile):
            for x in range(tile):
                if coverage[y][x]:
                    canvas[margin + y][margin + x] = (*art[y][x][:3], round(255 * coverage[y][x]))
        return canvas
    master, step = draw_mac_icon(1024), 1024 // size
    canvas = []
    for y in range(size):
        row = []
        for x in range(size):
            block = [master[y * step + j][x * step + i] for j in range(step) for i in range(step)]
            row.append(average(block))
        canvas.append(row)
    return canvas


def png_chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))


def encode_png(canvas):
    size = len(canvas)
    raw = bytearray()
    for row in canvas:
        raw.append(0)  # filter type: none
        for pixel in row:
            raw.extend(pixel)
    header = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))


def encode_ico(images):
    """Pack {size: PNG bytes} into a Windows .ico file."""
    offset = 6 + 16 * len(images)
    entries, body = b"", b""
    for size, data in images.items():
        entries += struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32, len(data), offset + len(body))
        body += data
    return struct.pack("<HHH", 0, 1, len(images)) + entries + body


def encode_icns(images):
    """Pack {icon type: PNG bytes} into a macOS .icns file."""
    body = b"".join(kind + struct.pack(">I", 8 + len(data)) + data for kind, data in images.items())
    return b"icns" + struct.pack(">I", 8 + len(body)) + body


def main(argv):
    if len(argv) != 2:
        print("usage: draw_app_icon.py <output-directory>", file=sys.stderr)
        return 2
    output = Path(argv[1])
    output.mkdir(parents=True, exist_ok=True)
    mac = {size: encode_png(draw_mac_icon(size)) for size in sorted(set(ICNS_TYPES.values()))}
    files = {
        "icon.png": encode_png(draw_icon()),
        "icon.ico": encode_ico({size: encode_png(draw_icon(size)) for size in ICO_SIZES}),
        "icon.icns": encode_icns({kind: mac[size] for kind, size in ICNS_TYPES.items()}),
    }
    for name, data in files.items():
        (output / name).write_bytes(data)
        print(output / name)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
