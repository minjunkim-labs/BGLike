#!/usr/bin/env python3
"""Draw the 256x256 app icon from the existing warrior idle sprite (#901).

Usage: python3 scenes/combat/art/sources/icons/draw_app_icon.py <output-directory>
Writes <output-directory>/icon.png.

Standard library only. Crops the warrior's opaque pixels, scales them up by an integer
factor (nearest neighbor), and centers them on the project clear color. No external image
and no generative model.
"""

import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[5]
SOURCE = ROOT / "scenes/combat/art/units/warrior/idle/right/000.png"
SIZE = 256
FILL = 224  # the sprite fits in FILL x FILL, leaving a margin inside the icon
BACKGROUND = (20, 28, 38, 255)  # project.godot default_clear_color (0.08, 0.11, 0.15)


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


def draw_icon():
    _, _, rows = read_rgba(SOURCE)
    covered = [(x, y) for y, row in enumerate(rows) for x, pixel in enumerate(row) if pixel[3] == 255]
    if not covered:
        raise ValueError("source sprite has no opaque pixels")
    left, right = min(x for x, _ in covered), max(x for x, _ in covered)
    top, bottom = min(y for _, y in covered), max(y for _, y in covered)
    sprite_width, sprite_height = right - left + 1, bottom - top + 1
    scale = FILL // max(sprite_width, sprite_height)
    if scale < 1:
        raise ValueError(f"source sprite {sprite_width}x{sprite_height} exceeds {FILL}px icon area")
    offset_x = (SIZE - sprite_width * scale) // 2
    offset_y = (SIZE - sprite_height * scale) // 2
    canvas = [[BACKGROUND] * SIZE for _ in range(SIZE)]
    for y in range(sprite_height * scale):
        for x in range(sprite_width * scale):
            pixel = rows[top + y // scale][left + x // scale]
            if pixel[3] == 255:
                canvas[offset_y + y][offset_x + x] = pixel
    return canvas


def png_chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))


def encode_png(canvas):
    raw = bytearray()
    for row in canvas:
        raw.append(0)  # filter type: none
        for pixel in row:
            raw.extend(pixel)
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + png_chunk(b"IEND", b""))


def main(argv):
    if len(argv) != 2:
        print("usage: draw_app_icon.py <output-directory>", file=sys.stderr)
        return 2
    output = Path(argv[1])
    output.mkdir(parents=True, exist_ok=True)
    (output / "icon.png").write_bytes(encode_png(draw_icon()))
    print(output / "icon.png")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
