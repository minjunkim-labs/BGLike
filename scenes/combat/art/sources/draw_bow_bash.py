"""Draw the archer's bow-bash frames from units/archer-bash-source.png. Requires Pillow.

usage: python3 draw_bow_bash.py UNITS_DIR

Bow Bash used the shooting frames, so it looked like a shot. This script takes units/archer-bash-source.png
(the second frame of the old two-frame shot: the arm held out, no arrow), lifts the bow off it and draws the same bow
turned around the hand: raised for the wind-up, then swung down in front like a club. It writes
UNITS_DIR/archer/bash/{right,left}/{000,001}.png with the frame rules of docs/design/pixel-art.md: 64x64, alpha 0 or 255,
feet on row 55, colours of the source frame only, left mirrored.
"""
import argparse
import math
from pathlib import Path
import sys

from PIL import Image, ImageOps

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "units/archer-bash-source.png"
sys.path.insert(0, str(HERE))
from pixel_rules import NEIGHBORS  # noqa: E402

CANVAS = 64
CLEAR = (0, 0, 0, 0)
OUTLINE = (0x09, 0x0B, 0x0E, 255)
LIGHT = (0xB0, 0x78, 0x48, 255)
DARK = (0x8A, 0x5C, 0x38, 255)
TIP = (0xE5, 0xA9, 0x52, 255)
# The hand that holds the bow, and the rows and columns that hold the bow and nothing else in the source frame.
GRIP = (48, 26)
UPPER_LIMB = (range(5, 23), 41)
LOWER_LIMB = (range(29, 47), 39)
HAND_ROWS = (range(23, 29), 48)
TIP_SHARE = 0.06
# Per frame: how far the head leans, how far the whole figure moves back, and the bow's clockwise turn in degrees.
WINDUP = {"lean": -4, "shift": 0, "turn": -20}
STRIKE = {"lean": 0, "shift": -5, "turn": 130}
KNEE_ROW = 52
LEAN_ROWS = 33


def opaque(frame, x, y):
    return 0 <= x < CANVAS and 0 <= y < CANVAS and frame.getpixel((x, y))[3] > 0


def close_outline(frame):
    """Put the outline colour on every empty pixel that touches a coloured one."""
    closed = frame.copy()
    for y in range(CANVAS):
        for x in range(CANVAS):
            if not opaque(frame, x, y) and any(opaque(frame, x + dx, y + dy) and frame.getpixel((x + dx, y + dy)) != OUTLINE
                                               for dx, dy in NEIGHBORS):
                closed.putpixel((x, y), OUTLINE)
    return closed


def split_bow(frame):
    """Return the figure without the bow and the bow's centre line as offsets from the grip, top to bottom."""
    body = frame.copy()
    line = [(0.0, float(row)) for row in range(-2, 3)]
    for rows, first in (UPPER_LIMB, LOWER_LIMB):
        for y in rows:
            wood = [x for x in range(first, CANVAS) if opaque(frame, x, y) and frame.getpixel((x, y)) != OUTLINE]
            if wood:
                line.append((sum(wood) / len(wood) - GRIP[0], float(y - GRIP[1])))
    for rows, first in (UPPER_LIMB, LOWER_LIMB, HAND_ROWS):
        for y in rows:
            for x in range(first, CANVAS):
                body.putpixel((x, y), CLEAR)
    return close_outline(body), sorted(line, key=lambda point: point[1])


def draw_bow(line, grip, turn):
    """The bow turned clockwise around the grip: two pixels thick, light on top, bright tips, one outline."""
    cos, sin = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    core = {}
    for index in range(len(line) - 1):
        for part in range(6):
            share = part / 6
            x, y = (line[index][axis] * (1 - share) + line[index + 1][axis] * share for axis in (0, 1))
            along = (index + share) / (len(line) - 1)
            at = (round(grip[0] + x * cos - y * sin), round(grip[1] + x * sin + y * cos))
            core[at] = TIP if along < TIP_SHARE or along > 1 - TIP_SHARE else LIGHT
    layer = Image.new("RGBA", (CANVAS, CANVAS))
    side = (0, 1) if abs(sin) > 0.6 else (1, 0)
    shaded = {(x + side[0], y + side[1]): colour for (x, y), colour in core.items()}
    for (x, y), colour in shaded.items():
        if (x, y) not in core:
            layer.putpixel((x, y), DARK if colour == LIGHT else colour)
    for at, colour in core.items():
        layer.putpixel(at, colour)
    return close_outline(layer)


def pose(body, line, lean, shift, turn):
    """The figure leaning from the knees up, over the turned bow."""
    moved = Image.new("RGBA", (CANVAS, CANVAS))
    for y in range(CANVAS):
        step = shift + round(lean * min(1.0, max(0.0, (KNEE_ROW - y) / LEAN_ROWS)))
        for x in range(CANVAS):
            if opaque(body, x, y):
                moved.putpixel((x + step, y), body.getpixel((x, y)))
    hand = GRIP[0] + shift + round(lean * min(1.0, (KNEE_ROW - GRIP[1]) / LEAN_ROWS))
    frame = draw_bow(line, (hand, GRIP[1]), turn)
    frame.alpha_composite(moved)
    # Shifting the rows apart for the lean can open the outline.
    return close_outline(frame)


def bash_frames(source):
    body, line = split_bow(source)
    return [pose(body, line, **WINDUP), pose(body, line, **STRIKE)]


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("units", type=Path)
    archer = parser.parse_args().units / "archer"
    source = Image.open(SOURCE).convert("RGBA")
    for index, frame in enumerate(bash_frames(source)):
        for direction, image in (("right", frame), ("left", ImageOps.mirror(frame))):
            path = archer / "bash" / direction / f"{index:03}.png"
            path.parent.mkdir(parents=True, exist_ok=True)
            image.save(path)


if __name__ == "__main__":
    main()
