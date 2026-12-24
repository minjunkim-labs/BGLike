#!/usr/bin/env python3
"""Draw the emblem of each act: a leaf, a water drop and a bare tree (docs/design/pixel-art.md, 막 문양 절).

Usage: python3 scenes/ui/art/sources/draw_act_emblems.py <output-directory>
Writes <output-directory>/act{1,2,3}.png (48x48) and act{1,2,3}_small.png (28x28).

Requires Pillow. No generative model and no input image. Each shape is described once on a 48-unit square, turned into a
hard mask at both sizes and shaded in flat steps with the light from the upper left. The small size drops the thin inner
lines and thickens the rest, so it is not a scaled copy. Every color comes from the master palette
(scenes/combat/art/sources/palettes/master_palette.hex) and every empty 4-neighbour of a shape becomes the #090B0E outline.
The three acts differ by silhouette, not only by color.
"""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

UNIT = 48
OVERSAMPLE = 8
SIZES = {"": 48, "_small": 28}
# A pixel belongs to the shape when a bit less than half of it is covered, which keeps thin tips.
COVERAGE = 120


def rgba(value):
    return tuple(bytes.fromhex(value)) + (255,)


OUTLINE = rgba("090b0e")
LEAF = [rgba("444732"), rgba("5e7231"), rgba("8f8d42")]
LEAF_VEIN = rgba("e2d0a0")
STEM = rgba("8a5c38")
WATER = [rgba("205053"), rgba("488084"), rgba("6fb0a8")]
WATER_SHINE = rgba("9ef0e6")
WATER_GLINT = rgba("f2e9d8")
BARK = [rgba("685e62"), rgba("968c79"), rgba("b4bcc8")]


def curve(start, first, second, end, steps=40):
    points = []
    for step in range(steps + 1):
        t = step / steps
        weights = ((1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t * t, t ** 3)
        points.append(tuple(sum(w * p[axis] for w, p in zip(weights, (start, first, second, end))) for axis in (0, 1)))
    return points


def mask(size, polygons=(), strokes=(), ellipses=()):
    """strokes are (points, width at the start, width at the end)."""
    scale = size * OVERSAMPLE / UNIT
    image = Image.new("L", (size * OVERSAMPLE,) * 2)
    draw = ImageDraw.Draw(image)
    for points in polygons:
        draw.polygon([(x * scale, y * scale) for x, y in points], fill=255)
    for points, start, end in strokes:
        for index, (x, y) in enumerate(points):
            radius = (start + (end - start) * index / (len(points) - 1)) / 2
            draw.ellipse([value * scale for value in (x - radius, y - radius, x + radius, y + radius)], fill=255)
    for box in ellipses:
        draw.ellipse([value * scale for value in box], fill=255)
    return image.resize((size, size), Image.Resampling.BOX).point(lambda value: 255 if value >= COVERAGE else 0)


def shade(shape, ramp, softness, bias=0.0):
    """Color the shape with the ramp (dark to light) by how far its edge slopes toward the upper left."""
    size = shape.size[0]
    blurred = shape.filter(ImageFilter.GaussianBlur(softness)).load()
    inside = shape.load()
    image = Image.new("RGBA", shape.size)
    last = size - 1
    for y in range(size):
        for x in range(size):
            if inside[x, y]:
                across = blurred[min(x + 1, last), y] - blurred[max(x - 1, 0), y]
                down = blurred[x, min(y + 1, last)] - blurred[x, max(y - 1, 0)]
                light = 0.5 + (across * 0.8 + down) / 255 * softness * 0.55 + bias
                image.putpixel((x, y), ramp[min(max(int(light * len(ramp)), 0), len(ramp) - 1)])
    return image


def paint(image, shape, color):
    """Recolor the opaque pixels of image that the shape covers."""
    for y in range(image.size[1]):
        for x in range(image.size[0]):
            if shape.getpixel((x, y)) and image.getpixel((x, y))[3]:
                image.putpixel((x, y), color)


def outlined(image):
    result = image.copy()
    size = image.size[0]
    for y in range(size):
        for x in range(size):
            if not image.getpixel((x, y))[3] and any(
                    0 <= nx < size and 0 <= ny < size and image.getpixel((nx, ny))[3]
                    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                result.putpixel((x, y), OUTLINE)
    return result


def leaf(size, fine):
    body = curve((8, 41), (0, 19), (17, 7), (45, 3)) + curve((45, 3), (43, 30), (31, 47), (8, 41))
    image = shade(mask(size, [body]), LEAF, 3.2 * size / UNIT, 0.05)
    if fine:
        ribs = [((16, 31), (14, 20)), ((22, 25), (21, 13)), ((29, 18), (29, 10)),
                ((17, 32), (28, 34)), ((23, 25), (34, 26)), ((30, 18), (38, 18))]
        paint(image, mask(size, strokes=[(curve(a, a, b, b), 1.3, 1.0) for a, b in ribs]), LEAF[0])
    vein = curve((9, 40), (17, 30), (27, 20), (38, 10))
    paint(image, mask(size, strokes=[(vein, 2.6, 1.4) if fine else (vein, 3.4, 2.4)]), LEAF_VEIN)
    image.alpha_composite(shade(mask(size, strokes=[(curve((11, 38), (8, 40), (6, 42), (5, 43.5)), 3.2, 3.0)]), [STEM], 1.0))
    return outlined(image)


def drop(size, fine):
    body = (curve((24, 2), (25, 12), (40, 20), (40, 31)) + curve((40, 31), (40, 40), (33, 45.5), (24, 45.5))
            + curve((24, 45.5), (15, 45.5), (8, 40), (8, 31)) + curve((8, 31), (8, 20), (23, 12), (24, 2)))
    image = shade(mask(size, [body]), WATER, 3.6 * size / UNIT)
    paint(image, mask(size, strokes=[(curve((14.5, 33), (14, 27), (17, 22), (20, 18)), 3.4, 2.4)]), WATER_SHINE)
    if fine:
        paint(image, mask(size, ellipses=[(14, 35, 17.5, 38.5)]), WATER_GLINT)
        paint(image, mask(size, strokes=[(curve((27, 41), (33, 40), (36, 36), (36, 31)), 1.8, 1.6)]), WATER[2])
    return outlined(image)


def tree(size, fine):
    thick = 1.0 if fine else 1.12
    limbs = [
        (curve((24, 41), (25, 35), (22, 28), (24, 16)), 9 * thick, 4.6 * thick),
        (curve((24, 44), (20, 43), (17, 44), (14, 44)), 5, 2.4),
        (curve((24, 44), (28, 43), (32, 44), (35, 44)), 5, 2.4),
        (curve((23.5, 30), (18, 27), (12, 24), (9, 14)), 4.6 * thick, 2.8 * thick),
        (curve((24, 22), (31, 19), (36, 14), (38, 7)), 4.4 * thick, 2.8 * thick),
        (curve((24, 17), (23, 11), (20, 8), (19, 3)), 4 * thick, 2.6 * thick),
    ]
    if fine:
        limbs += [
            (curve((13, 23), (9, 22), (6, 22), (4, 20)), 2.8, 2),
            (curve((34, 15), (39, 16), (42, 16), (44, 14)), 2.8, 2),
            (curve((23.5, 12), (26, 9), (27, 6), (28, 4)), 2.4, 1.8),
            (curve((24.5, 33), (31, 31), (35, 28), (38, 24)), 3.6, 2),
        ]
    else:
        limbs.append((curve((24.5, 33), (31, 31), (35, 28), (40, 23)), 4, 3))
    return outlined(shade(mask(size, strokes=limbs), BARK, 1.6 * size / UNIT))


EMBLEMS = {"act1": leaf, "act2": drop, "act3": tree}


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("output", type=Path)
    output = parser.parse_args().output
    output.mkdir(parents=True, exist_ok=True)
    for name, draw in EMBLEMS.items():
        for suffix, size in SIZES.items():
            draw(size, size == UNIT).save(output / f"{name}{suffix}.png")


if __name__ == "__main__":
    main()
