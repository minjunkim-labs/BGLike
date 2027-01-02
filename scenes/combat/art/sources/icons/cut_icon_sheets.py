"""Cut the generated icon sheets into game icons. Requires Pillow. The same sheet always gives the same files.

A sheet holds eight pictures in 4 columns and 2 rows on flat magenta. Each picture is read dot by dot, loses its
own soft outline, is fitted into 22x22 dots, gets its materials' palette colours and a one dot #090B0E outline, and is
written as a 48px file whose dots are 2x2 (passives: 14x14 dots, 32px). Shown at 0.5 one dot is one logical pixel, the
size of a unit's dot at the 2x zoom that battles start with. icon_sheets.json lists what differs for each picture;
its "again" part cuts a picture a second time for a slot of another size.

    python3 cut_icon_sheets.py <icons-directory>
"""
import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
RECORD = HERE / "icon_sheets.json"
PALETTE = {tuple(bytes.fromhex(c)) for c in (HERE.parent / "palettes/unit_palette.hex").read_text().split()}
OUTLINE = (9, 11, 14)
COLUMNS, ROWS = 4, 2


def lab(color):
    """OKLab, so that near colours are near to the eye too."""
    r, g, b = (v / 255 / 12.92 if v <= 10 else ((v / 255 + 0.055) / 1.055) ** 2.4 for v in color)
    l, m, s = (max(v, 0) ** (1 / 3) for v in (
        0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b,
        0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b,
        0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


# Hue counts double: a grey dot must stay steel and not turn brown.
WEIGHTS = (1.0, 2.0, 2.0)


def far(a, b):
    return sum((w * (p - q)) ** 2 for w, p, q in zip(WEIGHTS, a, b))


def is_background(color):
    r, g, b = color
    return r > 150 and b > 150 and g < 110


def read_dots(sheet, dot, index):
    """The dots of one cell: {(x, y): colour}. The middle of a dot is its colour; its rim is blurred."""
    wide, high = sheet.width / COLUMNS / dot, sheet.height / ROWS / dot
    left, top = round(index % COLUMNS * wide), round(index // COLUMNS * high)
    dots = {}
    for y in range(round(high)):
        for x in range(round(wide)):
            box = [(left + x + 0.25) * dot, (top + y + 0.25) * dot, (left + x + 0.75) * dot, (top + y + 0.75) * dot]
            part = sheet.crop([int(v) for v in box])
            channels = [sorted(part.getchannel(c).tobytes()) for c in "RGB"]
            color = tuple(c[len(c) // 2] for c in channels)
            if not is_background(color):
                dots[(x, y)] = color
    return dots


def around(cells):
    return {(x + dx, y + dy) for x, y in cells for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))} - set(cells)


def peel(dots, limit):
    """Take off the sheet's own outline: dark dots on the rim."""
    rim = {(x, y) for x, y in dots if any(p not in dots for p in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))}
    return {p: c for p, c in dots.items() if p not in rim or lab(c)[0] >= limit}


def biggest(dots, least=3):
    """Drop loose specks that the peeling leaves behind."""
    left, kept = set(dots), {}
    while left:
        group, open_ = set(), [min(left)]
        while open_:
            p = open_.pop()
            if p in left:
                left.discard(p)
                group.add(p)
                open_ += [(p[0] + dx, p[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
        if len(group) >= least:
            kept.update({p: dots[p] for p in group})
    return kept


def squeeze(dots, axis, size):
    """Remove the lines that repeat their neighbour most, until the picture is `size` dots long. No dot is blended."""
    low = min(p[axis] for p in dots)
    lines = {}
    for p, c in dots.items():
        lines.setdefault(p[axis] - low, {})[p[1 - axis]] = lab(c)
    order = [lines.get(i, {}) for i in range(max(lines) + 1)]
    raw = [{p[1 - axis]: c for p, c in dots.items() if p[axis] - low == i} for i in range(len(order))]

    def cost(i):
        a, b = order[i], order[i + 1]
        total = sum(math.sqrt(far(a[k], b[k])) if k in a and k in b else 0.5 for k in set(a) | set(b))
        return total + (1.5 if i < 2 or i > len(order) - 4 else 0)

    while len(order) > size:
        i = min(range(len(order) - 1), key=cost)
        del order[i + 1], raw[i + 1]
    return {((i, k) if axis == 0 else (k, i)): c for i, line in enumerate(raw) for k, c in line.items()}


def line(x0, y0, x1, y1):
    """The dots of a one dot wide line, for a bow string that the squeezing broke."""
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    return [(round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)) for i in range(steps + 1)]


def outlined(icon):
    body = {p for p, c in icon.items() if c != OUTLINE}
    return dict.fromkeys(around(body), OUTLINE) | icon


def cut(sheet, dot, index, options, materials):
    if "drawn" in options:
        icon = {(x, y): tuple(bytes.fromhex(materials["letters"][c]))
                for y, row in enumerate(options["drawn"]) for x, c in enumerate(row) if c != "."}
        return outlined(icon)
    dots = biggest(peel(read_dots(sheet, dot, index), options.get("peel", 0.36)), options.get("least", 3))
    if options.get("flip") == "vertical":
        dots = {(x, -y): c for (x, y), c in dots.items()}
    grid = options.get("grid", 24)
    for axis in (0, 1):
        dots = squeeze(dots, axis, options.get("size", (grid - 2, grid - 2))[axis])
    x0, y0 = min(p[0] for p in dots), min(p[1] for p in dots)
    wide, high = max(p[0] for p in dots) - x0 + 1, max(p[1] for p in dots) - y0 + 1
    left, top = (grid - wide) // 2, (grid - high) // 2
    colors = [tuple(bytes.fromhex(c)) for name in options["materials"] for c in materials[name]]
    assert set(colors) <= PALETTE, options["name"]
    colors = [(c, lab(c)) for c in colors]
    icon = {}
    for (x, y), c in dots.items():
        here = lab(c)
        icon[(x - x0 + left, y - y0 + top)] = min(colors, key=lambda e: far(here, e[1]))[0]
    for *points, c in options.get("touch", []):
        for p in line(*points) if len(points) == 4 else [tuple(points)]:
            if c:
                icon[p] = tuple(bytes.fromhex(c))
            else:
                icon.pop(p, None)
    front = icon
    for dx, dy in options.get("behind", []):
        copy = {(x + dx, y + dy): c for (x, y), c in front.items() if y + dy < grid - 1}
        icon = copy | dict.fromkeys(around(icon) & set(copy), OUTLINE) | icon
    return outlined(icon)


def drained(icon, materials):
    """The used up copy: the same picture in steel greys, with the gold studs gone out."""
    steel = [tuple(bytes.fromhex(c)) for c in materials["steel"]]
    gold = {tuple(bytes.fromhex(c)) for c in materials["gold"]}
    grey = {c: steel[0] if c in gold else min(steel[1:5], key=lambda s: abs(lab(s)[0] - lab(c)[0]))
            for c in set(icon.values()) - {OUTLINE}}
    return {p: grey.get(c, c) for p, c in icon.items()}


def png(icon, grid):
    image = Image.new("RGBA", (grid, grid))
    for (x, y), c in icon.items():
        assert 0 <= x < grid and 0 <= y < grid, (x, y)
        image.putpixel((x, y), c + (255,))
    return image.resize((grid * 2, grid * 2), Image.Resampling.NEAREST)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args(argv)
    record = json.loads(RECORD.read_text())
    for entry in record["sheets"] + record["again"]:
        sheet = Image.open(HERE / "sheets" / entry["file"]).convert("RGB")
        for index, options in enumerate(entry["icons"]):
            if not options["files"]:
                continue
            icon = cut(sheet, entry["dot"], options.get("cell", index), options, record["materials"])
            pictures = dict.fromkeys(options["files"], icon)
            if "used" in options:
                pictures[options["used"]] = drained(icon, record["materials"])
            for name, picture in pictures.items():
                path = args.destination / name
                path.parent.mkdir(parents=True, exist_ok=True)
                png(picture, options.get("grid", 24)).save(path)
                print(path)


if __name__ == "__main__":
    sys.exit(main())
