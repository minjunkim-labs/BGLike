"""Expand one right-facing unit base image into the BGLike unit frames (12, or more with --placed). Requires Pillow.

usage: python3 expand_unit_base.py BASE.png UNIT_ID OUT_DIR [--frame STATE/INDEX=PNG ...] [--keep-x [--drawn-dx N]]
       [--placed STATE/INDEX=PNG ...]
       [--breath N] [--bob N] [--lean N] [--windup N] [--strike N] [--lunge N]

BASE.png is one standing pose that faces right (east or south-east), drawn on a 64x64 pixel grid with the
unit palette (for example a PixelLab output). The script writes
OUT_DIR/UNIT_ID/{idle,move,attack}/{right,left}/{000,001}.png (docs/design/pixel-art.md 「파일과 위치」):

- idle/000   the base.          idle/001   upper body BREATH px lower (breathing).
- move/000   upper body BOB px higher and LEAN px forward.   move/001   upper body BOB px lower.
- attack/000 upper body tilted WINDUP px back (wind-up).    attack/001 upper body tilted STRIKE px forward,
             whole body LUNGE px forward (strike).
- left/*     the horizontal mirror of right/*. The mirror axis is x = 32, the pivot, so the feet stay in place.

The legs never move: walking legs and a real sword swing need new drawings (PixelLab animation or hand work).
Give such drawings with --frame move/0=walk_a.png (right-facing, same pixel grid); they replace the made-up
frame, get the same feet placement and checks, and are mirrored to the left like the rest. With --keep-x a
drawing made on the in-game idle frame keeps its columns, so a step or a lunge stays where it was drawn;
only its lowest row moves to the feet row. If the idle frame has moved N px since the drawing was made, --drawn-dx N
moves every drawn frame by the same amount, so the body does not jump between idle, move and attack.
A drawing made on today's in-game idle frame goes in with --placed instead: it is used exactly where it was drawn.
--placed also takes indexes above 1, for a state with more than two frames (the warrior's six-frame attack).
Spider units (unit_rim.py RIM_UNITS) get the 1px ivory top rim on every frame, as normalize_units.py does.
The base is placed on the ground line y = 56 and the axis x = 32: the lowest opaque row becomes row 55 and the
middle between both feet becomes x = 32. The front foot of a 3/4 figure stands lower than the back foot, so the feet
are read from the lowest FEET_ROWS rows; spiders have legs on every side, so their whole width counts. If a weapon or
a drawn frame would then leave the canvas, every frame is pushed back until it touches the edge. Every frame is checked (64x64, alpha 0 or 255, content size, feet row, at
most 16 colours over the 12 frames, every colour in the unit palette, outline colour present). Nothing is
written if a check fails.
"""
import argparse
import json
import math
from pathlib import Path
import sys

from PIL import Image, ImageOps

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from pixel_rules import outline  # noqa: E402
from unit_rim import RIM_COLOR, RIM_UNITS, rim_pixels  # noqa: E402

CANVAS = 64
PIVOT = (32, 56)
FEET_ROWS = 6  # reaches the back foot, which stands about 4 px above the front foot
HIP = 0.6  # rows in the top 60 % of the content height count as the upper body
RULES = json.loads((HERE / "unit_generation.json").read_text(encoding="utf-8"))["normalization"]
# Widest and tallest frame of each unit's committed frames (#1014, with the six-frame attacks of the mage, novice_barbarian and mother_spider); the rest use RULES["max_content"].
MAX_CONTENT = {"stone_fairy": (32, 44), "mage": (52, 55),
               "spiderling": (34, 26), "mother_spider": (56, 53), "fog_spider": (54, 49),
               "novice_barbarian": (51, 55), "novice_archer": (43, 51),
               "scrap_robot_1000": (49, 40), "scrap_robot_2000": (48, 54), "scrap_robot_3000": (55, 56)}
STATES = ("idle", "move", "attack")


def read_palette(path):
    colours = []
    for line in path.read_text(encoding="utf-8").split():
        value = line.strip().lstrip("#")
        colours.append(tuple(int(value[i:i + 2], 16) for i in (0, 2, 4)))
    return set(colours)


def binary_alpha(image):
    image = image.convert("RGBA")
    image.putalpha(image.getchannel("A").point(lambda value: 255 if value >= 128 else 0))
    pixels = image.load()
    for y in range(image.height):
        for x in range(image.width):
            if pixels[x, y][3] == 0:
                pixels[x, y] = (0, 0, 0, 0)
    return image


def feet_middle(alpha, whole_width):
    """Middle column of the ground contact of a content-cropped alpha channel."""
    top = 0 if whole_width else max(0, alpha.height - FEET_ROWS)
    box = alpha.crop((0, top, alpha.width, alpha.height)).getbbox()
    return (box[0] + box[2]) / 2


def place_on_pivot(image, keep_x=False, whole_width=False):
    """Crop to the opaque pixels and put the feet on the pivot: bottom row on 55, middle between the feet on x = 32.

    keep_x leaves every column where it is and only moves the bottom row to 55: for drawn frames made on the
    in-game idle frame's 64x64 grid, whose steps and lunges would otherwise be pulled back under the pivot."""
    box = image.getchannel("A").getbbox()
    if box is None:
        raise ValueError("The base image has no opaque pixels")
    if keep_x:
        if image.size != (CANVAS, CANVAS) or box[3] - box[1] > PIVOT[1]:
            raise ValueError(f"A frame that keeps its place must be {CANVAS}x{CANVAS} and fit above the feet row")
        frame = Image.new("RGBA", (CANVAS, CANVAS))
        frame.alpha_composite(image.crop(box), (box[0], PIVOT[1] - (box[3] - box[1])))
        return frame
    content = image.crop(box)
    # odd widths: extra pixel left of x = 32 in right frames, right of it in left frames
    left = math.floor(PIVOT[0] - feet_middle(content.getchannel("A"), whole_width))
    # A weapon wider than the room beside the feet would leave the canvas; push the figure back in so the
    # weapon touches the edge and the feet sit that many px off the pivot (#1014 barbarian, scrap robots 2000 and 3000).
    left = min(max(left, 0), CANVAS - content.width)
    top = PIVOT[1] - content.height
    if top < 0 or content.width > CANVAS:
        raise ValueError(f"The base does not fit the {CANVAS}x{CANVAS} canvas")
    frame = Image.new("RGBA", (CANVAS, CANVAS))
    frame.alpha_composite(content, (left, top))
    return frame


def upper_body(frame):
    box = frame.getchannel("A").getbbox()
    top, bottom = box[1], box[3]
    return top, top + round((bottom - top) * HIP)


def shift_rows(frame, offsets):
    """offsets maps a row to (dx, dy); every other row stays. A row moved onto another row replaces it."""
    result = frame.copy()
    for y in offsets:
        for x in range(CANVAS):
            result.putpixel((x, y), (0, 0, 0, 0))
    order = sorted(offsets, reverse=any(dy > 0 for _, dy in offsets.values()))
    for y in order:
        dx, dy = offsets[y]
        row = frame.crop((0, y, CANVAS, y + 1))
        if row.getbbox() is None:
            continue
        box = row.getbbox()
        if box[0] + dx < 0 or box[2] + dx > CANVAS or not 0 <= y + dy < CANVAS:
            raise ValueError(f"Row {y} leaves the canvas after moving by ({dx}, {dy})")
        clear = Image.new("RGBA", (CANVAS, 1))
        result.paste(clear, (0, y + dy))
        result.alpha_composite(row, (dx, y + dy))
    return result


def raise_upper(frame, amount):
    """Upper body amount px up; the hip row is repeated so the body stays joined."""
    top, hip = upper_body(frame)
    offsets = {y: (0, -amount) for y in range(top, hip)}
    result = shift_rows(frame, offsets)
    row = frame.crop((0, hip - 1, CANVAS, hip))
    for y in range(hip - amount, hip):
        result.paste(Image.new("RGBA", (CANVAS, 1)), (0, y))
        result.alpha_composite(row, (0, y))
    return result


def lower_upper(frame, amount):
    """Upper body amount px down, over the top rows of the legs (the body squashes)."""
    top, hip = upper_body(frame)
    return shift_rows(frame, {y: (0, amount) for y in range(top, hip)})


def tilt_upper(frame, amount):
    """Shear the upper body: the top row moves amount px along x, the hip row stays."""
    top, hip = upper_body(frame)
    span = max(1, hip - top)
    return shift_rows(frame, {y: (round(amount * (hip - y) / span), 0) for y in range(top, hip)})


def translate(frame, dx):
    result = Image.new("RGBA", (CANVAS, CANVAS))
    box = frame.getchannel("A").getbbox()
    if box[0] + dx < 0 or box[2] + dx > CANVAS:
        raise ValueError(f"The frame leaves the canvas after moving by {dx}")
    result.alpha_composite(frame, (dx, 0))
    return result


def add_rim(frame):
    """Paint the 1px top rim that dark spider units need (unit_rim.py), as normalize_units.py does."""
    alpha = frame.getchannel("A")
    rows = [[alpha.getpixel((x, y)) for x in range(CANVAS)] for y in range(CANVAS)]
    for x, y in rim_pixels(rows):
        frame.putpixel((x, y), (*RIM_COLOR, 255))


def right_frames(base, args):
    made_up = {
        ("idle", 1): lambda: lower_upper(base, args.breath),
        ("move", 0): lambda: tilt_upper(raise_upper(base, args.bob), args.lean),
        ("move", 1): lambda: lower_upper(base, args.bob),
        ("attack", 0): lambda: tilt_upper(base, -args.windup),
        ("attack", 1): lambda: translate(tilt_upper(base, args.strike), args.lunge),
    }
    frames = {("idle", 0): base}
    for key, path in args.frame.items():
        frames[key] = place_on_pivot(binary_alpha(Image.open(path)), args.keep_x, args.unit_id in RIM_UNITS)
    if args.drawn_dx:
        # A drawn frame that would leave the canvas pushes every frame back, the base too, so all keep one place.
        boxes = [frames[key].getchannel("A").getbbox() for key in args.frame]
        push = max(0, -args.drawn_dx - min(box[0] for box in boxes))
        push -= max(0, args.drawn_dx + max(box[2] for box in boxes) - CANVAS)
        base = frames["idle", 0] = translate(base, push)
        for key in args.frame:
            frames[key] = translate(frames[key], args.drawn_dx + push)
    for key, path in args.placed.items():
        frames[key] = binary_alpha(Image.open(path))
    for key, make in made_up.items():
        if key not in frames:  # a drawn frame skips the transform, which may not fit the canvas
            frames[key] = make()
    for frame in frames.values():  # the base and drawn frames too, so idle/000 and idle/001 share one edge
        outline(frame, RULES["resampling"])
        if args.unit_id in RIM_UNITS:
            add_rim(frame)
    return frames


def frame_override(text, last_index=1):
    """STATE/INDEX=PATH, for example attack/1=slash.png."""
    name, separator, path = text.partition("=")
    state, _, index = name.partition("/")
    if not separator or state not in STATES or index not in [str(number) for number in range(last_index + 1)]:
        raise argparse.ArgumentTypeError(
            f"expected STATE/INDEX=PNG with STATE in {STATES} and INDEX 0 to {last_index}: {text!r}")
    return (state, int(index)), Path(path)


def placed_frame(text):
    return frame_override(text, last_index=7)


def check(frames, unit_id, palette):
    problems = []
    max_width, max_height = MAX_CONTENT.get(unit_id, tuple(RULES["max_content"]))
    outline_colour = tuple(RULES["resampling"]["outline"])
    colours = set()
    for name, frame in frames.items():
        if frame.size != (CANVAS, CANVAS) or frame.mode != "RGBA":
            problems.append(f"{name}: not a {CANVAS}x{CANVAS} RGBA image")
            continue
        alpha = frame.getchannel("A")
        if any(count for value, count in enumerate(alpha.histogram()) if value not in (0, 255)):
            problems.append(f"{name}: alpha other than 0 and 255")
        box = alpha.getbbox()
        if box[3] != PIVOT[1]:
            problems.append(f"{name}: lowest opaque row is {box[3] - 1}, not {PIVOT[1] - 1}")
        if box[2] - box[0] > max_width or box[3] - box[1] > max_height:
            problems.append(f"{name}: content {box[2] - box[0]}x{box[3] - box[1]} exceeds {max_width}x{max_height}")
        used = {pixel[:3] for _, pixel in frame.getcolors(CANVAS * CANVAS) if pixel[3]}
        outside = sorted("#%02x%02x%02x" % colour for colour in used - palette)
        if outside:
            problems.append(f"{name}: colours outside the unit palette {outside}")
        if outline_colour not in used:
            problems.append(f"{name}: no outline colour")
        colours |= used
    if len(colours) > RULES["resampling"]["max_colours"]:
        problems.append(f"{len(colours)} colours over the {len(frames)} frames, more than {RULES['resampling']['max_colours']}")
    return problems, len(colours)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("base", type=Path)
    parser.add_argument("unit_id")
    parser.add_argument("destination", type=Path)
    parser.add_argument("--palette", type=Path, default=HERE / "palettes/unit_palette.hex")
    parser.add_argument("--frame", type=frame_override, action="append", default=[],
                        help="a drawn right-facing frame that replaces a made-up one, as STATE/INDEX=PNG")
    parser.add_argument("--placed", type=placed_frame, action="append", default=[],
                        help="a drawn right-facing frame made on today's in-game idle frame; --keep-x and --drawn-dx leave it alone")
    parser.add_argument("--keep-x", action="store_true",
                        help="drawn frames keep their columns (drawn on the in-game idle frame); only the feet row moves")
    parser.add_argument("--drawn-dx", type=int, default=0,
                        help="with --keep-x: px the in-game idle frame has moved along x since the frames were drawn on it")
    parser.add_argument("--breath", type=int, default=1, help="breathing drop of the idle frame in px")
    parser.add_argument("--bob", type=int, default=2, help="step height of the move frames in px")
    parser.add_argument("--lean", type=int, default=1, help="forward lean of the step frame in px")
    parser.add_argument("--windup", type=int, default=3, help="backward tilt of the wind-up frame in px")
    parser.add_argument("--strike", type=int, default=6, help="forward tilt of the strike frame in px")
    parser.add_argument("--lunge", type=int, default=3, help="forward move of the whole body in the strike in px")
    args = parser.parse_args()
    args.frame = dict(args.frame)
    args.placed = dict(args.placed)
    if not args.unit_id.replace("_", "").isalnum() or not args.unit_id.islower():
        parser.error(f"invalid unit id {args.unit_id!r}")
    if args.drawn_dx and not (args.keep_x and args.frame):
        parser.error("--drawn-dx needs --keep-x and at least one --frame")
    base = place_on_pivot(binary_alpha(Image.open(args.base)), whole_width=args.unit_id in RIM_UNITS)
    frames = {}
    for (state, index), frame in right_frames(base, args).items():
        frames[f"{state}/right/{index:03}"] = frame
        frames[f"{state}/left/{index:03}"] = ImageOps.mirror(frame)
    for state in STATES:
        indexes = sorted(index for name, index in args.placed if name == state)
        if any(index > 1 and ("%s/right/%03d" % (state, index - 1)) not in frames for index in indexes):
            parser.error(f"{state} frames must be numbered without a gap: {indexes}")
    problems, colour_count = check(frames, args.unit_id, read_palette(args.palette))
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    for name, frame in frames.items():
        path = args.destination / args.unit_id / f"{name}.png"
        path.parent.mkdir(parents=True, exist_ok=True)
        frame.save(path)
    print(json.dumps({"unit_id": args.unit_id, "frames": len(frames), "colours": colour_count,
                      "canvas": [CANVAS, CANVAS], "pivot": list(PIVOT),
                      "drawn": sorted(f"{state}/{index}" for state, index in (*args.frame, *args.placed)), "keep_x": args.keep_x, "drawn_dx": args.drawn_dx,
                      "moves": {key: getattr(args, key) for key in ("breath", "bob", "lean", "windup", "strike", "lunge")}}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
