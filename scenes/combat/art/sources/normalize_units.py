"""Extract generated unit sheets into pixel-art frames (#959). Requires Pillow; same Pillow, same bytes."""
import argparse
from collections import Counter
import json
from pathlib import Path
from PIL import Image
from unit_rim import RIM_COLOR, RIM_UNITS, rim_pixels

SPECK_UNITS = ("novice_barbarian", "novice_archer")
SPECK_MAX = 4
RESAMPLING = json.loads((Path(__file__).parent / "unit_generation.json").read_text(encoding="utf-8"))[
    "normalization"]["resampling"]
NEIGHBORS = ((1, 0), (-1, 0), (0, 1), (0, -1))


def majority_resample(content, width, height):
    """Each output cell takes the majority colour bin of a grid of samples over the source area it covers."""
    pixels = content.load()
    grid, colour_bin = RESAMPLING["sample_grid"], RESAMPLING["colour_bin"]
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


def unit_palette(frames, pins):
    """Median-cut colours, refined by k-means, fitted on the opaque pixels of every frame, plus the pinned accents."""
    opaque = [pixel[:3] for frame in frames for pixel in frame.getdata() if pixel[3]]
    strip = Image.new("RGB", (len(opaque), 1))
    strip.putdata(opaque)
    fitted = strip.quantize(RESAMPLING["max_colours"] - 1 - len(pins), method=Image.Quantize.MEDIANCUT,
                            kmeans=RESAMPLING["kmeans"], dither=Image.Dither.NONE)
    flat = fitted.getpalette()
    used = sorted(index for _, index in fitted.getcolors())
    return [tuple(flat[3 * index:3 * index + 3]) for index in used] + [tuple(pin) for pin in pins]


def apply_palette(frame, palette):
    nearest = {}
    pixels = frame.load()
    for y in range(frame.height):
        for x in range(frame.width):
            r, g, b, a = pixels[x, y]
            if a:
                if (r, g, b) not in nearest:
                    nearest[r, g, b] = min(palette, key=lambda c: sum((u - v) ** 2 for u, v in zip(c, (r, g, b))))
                pixels[x, y] = (*nearest[r, g, b], 255)


def clean_orphans(frame):
    """An opaque pixel unlike all of its >=3 opaque 4-neighbours takes their most common colour.

    Only if that colour is close: a far one is a feature (eye, glint), not quantization noise.
    """
    pixels = frame.load()
    for _ in range(RESAMPLING["orphan_passes"]):
        for y in range(frame.height):
            for x in range(frame.width):
                if not pixels[x, y][3]:
                    continue
                around = [pixels[x + dx, y + dy] for dx, dy in NEIGHBORS
                          if 0 <= x + dx < frame.width and 0 <= y + dy < frame.height and pixels[x + dx, y + dy][3]]
                if len(around) >= 3 and pixels[x, y] not in around:
                    common = Counter(around).most_common(1)[0][0]
                    if sum((u - v) ** 2 for u, v in zip(common, pixels[x, y])) <= RESAMPLING["orphan_max_distance"] ** 2:
                        pixels[x, y] = common


def outline(frame):
    """Recolour the silhouette edge (transparent 4-neighbour or canvas edge); the silhouette does not grow."""
    pixels = frame.load()
    edge = [(x, y) for y in range(frame.height) for x in range(frame.width) if pixels[x, y][3] and any(
        not (0 <= x + dx < frame.width and 0 <= y + dy < frame.height) or not pixels[x + dx, y + dy][3]
        for dx, dy in NEIGHBORS)]
    for xy in edge:
        pixels[xy] = (*RESAMPLING["outline"], 255)


def drop_specks(frame):
    """Clear opaque 8-connected components of at most SPECK_MAX px (detached JPEG-fringe specks)."""
    pixels = frame.load()
    seen = set()
    for start_y in range(frame.height):
        for start_x in range(frame.width):
            if pixels[start_x, start_y][3] == 0 or (start_x, start_y) in seen:
                continue
            component = [(start_x, start_y)]
            seen.add((start_x, start_y))
            for x, y in component:
                for nx in (x - 1, x, x + 1):
                    for ny in (y - 1, y, y + 1):
                        if (0 <= nx < frame.width and 0 <= ny < frame.height and (nx, ny) not in seen
                                and pixels[nx, ny][3] != 0):
                            seen.add((nx, ny))
                            component.append((nx, ny))
            if len(component) <= SPECK_MAX:
                for x, y in component:
                    pixels[x, y] = (0, 0, 0, 0)


def place_frame(resized, remove_specks):
    frame = Image.new("RGBA", (64, 64))
    frame.alpha_composite(resized, ((64 - resized.width) // 2, 56 - resized.height))
    if remove_specks:
        drop_specks(frame)
    return frame


parser = argparse.ArgumentParser()
parser.add_argument("source", type=Path)
parser.add_argument("unit_id", choices=["warrior", "archer", "mage", "stone_fairy",
                                     "spiderling", "mother_spider", "fog_spider",
                                     "novice_barbarian", "novice_archer", "scrap_robot_1000",
                                     "scrap_robot_2000", "scrap_robot_3000"])
parser.add_argument("destination", type=Path)
args = parser.parse_args()
sheet = Image.open(args.source).convert("RGBA")
contents = []
for row in range(3):
    for column in range(4):
        slot = sheet.crop((round(column * sheet.width / 4), round(row * sheet.height / 3),
                          round((column + 1) * sheet.width / 4), round((row + 1) * sheet.height / 3)))
        alpha = slot.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
        slot.putalpha(alpha)
        bounds = alpha.getbbox()
        if bounds is None:
            raise ValueError(f"Empty frame {row}/{column}")
        contents.append(slot.crop(bounds))
if args.unit_id in ("spiderling", "stone_fairy"):
    width, height = 48, 30
elif args.unit_id == "fog_spider":
    width, height = 60, 50
elif args.unit_id == "mage":
    width, height = 52, 42
else:
    width, height = 60, 56
scale = min(width / max(frame.width for frame in contents),
            height / max(frame.height for frame in contents))
frames = []
remove_specks = args.unit_id in SPECK_UNITS
for index, content in enumerate(contents):
    size = (max(1, round(content.width * scale)), max(1, round(content.height * scale)))
    frame = place_frame(majority_resample(content, *size), remove_specks)
    if frame.getbbox() is None:
        frame = place_frame(content.resize(size, Image.Resampling.NEAREST), remove_specks)
    if frame.getbbox() is None:
        row, column = divmod(index, 4)
        raise ValueError(f"Frame {row}/{column} has no opaque pixels after resampling")
    frames.append(frame)
palette = unit_palette(frames, RESAMPLING["pins"].get(args.unit_id, []))
for index, frame in enumerate(frames):
    row, column = divmod(index, 4)
    state = ["idle", "move", "attack"][row]
    direction = "right" if column < 2 else "left"
    apply_palette(frame, palette)
    clean_orphans(frame)
    outline(frame)
    if args.unit_id in RIM_UNITS:
        alpha = frame.getchannel("A")
        rows = [[alpha.getpixel((x, y)) for x in range(64)] for y in range(64)]
        for x, y in rim_pixels(rows):
            frame.putpixel((x, y), (*RIM_COLOR, frame.getpixel((x, y))[3]))
    path = args.destination / args.unit_id / state / direction / f"{column % 2:03}.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    frame.save(path)
print(json.dumps({"unit_id": args.unit_id, "source_size": sheet.size, "frames": 12,
                  "scale": scale, "palette": len(palette), "canvas": [64, 64], "pivot": [32, 56]}))
