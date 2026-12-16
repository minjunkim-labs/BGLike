"""Extract generated unit sheets into pixel-art frames (#959). Requires Pillow; same Pillow, same bytes."""
import argparse
import json
from pathlib import Path
from PIL import Image
from pixel_rules import apply_palette, clean_orphans, majority_resample, outline
from unit_rim import RIM_COLOR, RIM_UNITS, rim_pixels

SPECK_UNITS = ("novice_barbarian", "novice_archer")
SPECK_MAX = 4
GENERATION = json.loads((Path(__file__).parent / "unit_generation.json").read_text(encoding="utf-8"))
RESAMPLING = GENERATION["normalization"]["resampling"]
BASE_UNITS = {unit["id"] for unit in GENERATION["units"] if unit.get("frames_from") == "base"}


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
if args.unit_id in BASE_UNITS:
    # The shipped frames come from units/<id>-base.png; the old sheet would overwrite them (#1014).
    parser.error(f"{args.unit_id} frames come from expand_unit_base.py, not from a sheet")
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
if args.unit_id == "spiderling":
    width, height = 48, 30
elif args.unit_id == "stone_fairy":
    width, height = 48, 42
elif args.unit_id == "fog_spider":
    width, height = 60, 50
elif args.unit_id == "mage":
    width, height = 52, 50
else:
    width, height = 60, 56
scale = min(width / max(frame.width for frame in contents),
            height / max(frame.height for frame in contents))
frames = []
remove_specks = args.unit_id in SPECK_UNITS
for index, content in enumerate(contents):
    size = (max(1, round(content.width * scale)), max(1, round(content.height * scale)))
    frame = place_frame(majority_resample(content, *size, RESAMPLING), remove_specks)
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
    clean_orphans(frame, RESAMPLING)
    outline(frame, RESAMPLING)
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
