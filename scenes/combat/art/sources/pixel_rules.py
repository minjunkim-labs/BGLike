"""Shared pixel rules for unit, terrain and prop art (docs/design/pixel-art.md, #959). Requires Pillow.

rules is a dict with sample_grid, colour_bin, orphan_passes, orphan_max_distance and outline
(unit_generation.json or world_generation.json "normalization.resampling").
"""
from collections import Counter
from PIL import Image

NEIGHBORS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def majority_resample(content, width, height, rules):
    """Each output cell takes the majority colour bin of a grid of samples over the source area it covers."""
    pixels = content.load()
    grid, colour_bin = rules["sample_grid"], rules["colour_bin"]
    cell_w, cell_h = content.width / width, content.height / height
    small = Image.new("RGBA", (width, height))
    for gy in range(height):
        for gx in range(width):
            samples = [pixels[int(cell_w * (gx + (i + 0.5) / grid)), int(cell_h * (gy + (j + 0.5) / grid))]
                       for j in range(grid) for i in range(grid)]
            opaque = [sample[:3] for sample in samples if sample[3]]
            if len(opaque) * 2 <= len(samples):
                continue
            mode = Counter(tuple(v // colour_bin for v in rgb) for rgb in opaque).most_common(1)[0][0]
            chosen = [rgb for rgb in opaque if tuple(v // colour_bin for v in rgb) == mode]
            small.putpixel((gx, gy), (*(sum(rgb[i] for rgb in chosen) // len(chosen) for i in range(3)), 255))
    return small


def apply_palette(frame, palette):
    """Map every opaque pixel to the nearest palette colour (squared RGB distance, ties by index); alpha becomes 255."""
    nearest = {}
    pixels = frame.load()
    for y in range(frame.height):
        for x in range(frame.width):
            r, g, b, a = pixels[x, y]
            if a:
                if (r, g, b) not in nearest:
                    nearest[r, g, b] = min(palette, key=lambda c: sum((u - v) ** 2 for u, v in zip(c, (r, g, b))))
                pixels[x, y] = (*nearest[r, g, b], 255)


def clean_orphans(frame, rules):
    """An opaque pixel unlike all of its >=3 opaque 4-neighbours takes their most common colour.

    Only if that colour is close: a far one is a feature (eye, glint), not quantization noise.
    """
    pixels = frame.load()
    for _ in range(rules["orphan_passes"]):
        for y in range(frame.height):
            for x in range(frame.width):
                if not pixels[x, y][3]:
                    continue
                around = [pixels[x + dx, y + dy] for dx, dy in NEIGHBORS
                          if 0 <= x + dx < frame.width and 0 <= y + dy < frame.height and pixels[x + dx, y + dy][3]]
                if len(around) >= 3 and pixels[x, y] not in around:
                    common = Counter(around).most_common(1)[0][0]
                    if sum((u - v) ** 2 for u, v in zip(common, pixels[x, y])) <= rules["orphan_max_distance"] ** 2:
                        pixels[x, y] = common


def outline(frame, rules):
    """Recolour the silhouette edge (transparent 4-neighbour or canvas edge); the silhouette does not grow."""
    pixels = frame.load()
    edge = [(x, y) for y in range(frame.height) for x in range(frame.width) if pixels[x, y][3] and any(
        not (0 <= x + dx < frame.width and 0 <= y + dy < frame.height) or not pixels[x + dx, y + dy][3]
        for dx, dy in NEIGHBORS)]
    for xy in edge:
        pixels[xy] = (*rules["outline"], 255)
