"""Draw the damaged look of the breakable props (docs/design/pixel-art.md, 금 간 상자와 바위벽 절).

Standard library only. `python3 draw_prop_cracks.py <output-directory>` reads the committed props/crate.png and
props/rock_wall.png and writes props/crate_cracked.png and props/rock_wall_cracked.png; without an argument it writes the
committed assets. normalize_terrain.py calls main() after it rebuilds the props, and make_act_terrain.py makes the act 2
and act 3 colours of the wall.

A crack is a dark jagged split with a lit lip on its lower right, and a hole is a broken-out chip with the same lip.
Marks only recolour texels inside the silhouette, so the outline, the pivot and the clickable shape stay the same.
Every colour is already in the prop.
"""

from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from make_act_terrain import read_png, write_png  # noqa: E402

VOID = (0x09, 0x0B, 0x0E)  # the outline colour
CENTRE_X = 32  # the vertical edge between the lit left face and the dark right face
TOP_EDGE = 33  # the row where that edge meets the top face, in both props
# Lips: (top and left face, right face). Cracks: (width, polyline in texels). Holes: polygons in texels.
PROPS = {
    "crate": {
        "lips": ((0x96, 0x8C, 0x79), (0x8A, 0x5C, 0x38)),
        "cracks": (
            (2, ((41, 14), (37, 19), (31, 18), (27, 24), (22, 24))),
            (1, ((31, 18), (27, 16))),
            (2, ((45, 27), (41, 32), (45, 36), (41, 43))),
            (1, ((45, 36), (48, 38))),
        ),
        "holes": (((17, 31), (24, 32), (26, 36), (23, 38), (24, 42), (19, 40), (17, 42), (15, 36)),),
    },
    "rock_wall": {
        "lips": ((0x96, 0x8C, 0x79), (0x61, 0x5E, 0x50)),
        "cracks": (
            (3, ((41, 8), (36, 11), (36, 15), (29, 18), (29, 26), (25, 32), (28, 40))),
            (2, ((28, 40), (24, 46), (26, 54))),
            (2, ((29, 18), (23, 15), (19, 17))),
            (2, ((25, 32), (19, 37), (14, 36))),
            (3, ((50, 22), (46, 29), (49, 34), (45, 41))),
            (2, ((45, 41), (47, 47), (44, 54))),
            (2, ((45, 41), (39, 43))),
        ),
        "holes": (((9, 34), (14, 36), (17, 41), (13, 43), (12, 47), (9, 45)),),
    },
}


def _near(x: float, y: float, line: tuple, reach: float) -> bool:
    for (x0, y0), (x1, y1) in zip(line, line[1:]):
        dx, dy = x1 - x0, y1 - y0
        t = max(0.0, min(1.0, ((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy)))
        if (x - x0 - t * dx) ** 2 + (y - y0 - t * dy) ** 2 <= reach * reach:
            return True
    return False


def _inside(x: float, y: float, polygon: tuple) -> bool:
    inside = False
    for (x0, y0), (x1, y1) in zip(polygon, polygon[1:] + polygon[:1]):
        if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
            inside = not inside
    return inside


def _right_face(x: int, y: int) -> bool:
    """The dark face: right of the middle edge and under the top face, whose edge falls 1 texel per 2 to the middle."""
    return x >= CENTRE_X and y > TOP_EDGE - (x - CENTRE_X) // 2


def marks(prop: str, width: int, height: int) -> set[tuple[int, int]]:
    """Every texel of the cracks and holes, before the silhouette cuts them."""
    art = PROPS[prop]
    return {(x, y) for y in range(height) for x in range(width)
            if any(_near(x + 0.5, y + 0.5, line, size / 2) for size, line in art["cracks"])
            or any(_inside(x + 0.5, y + 0.5, hole) for hole in art["holes"])}


def render(prop: str, width: int, height: int, rgba: bytes) -> bytes:
    out = bytearray(rgba)

    def opaque(x: int, y: int) -> bool:
        return 0 <= x < width and 0 <= y < height and rgba[(y * width + x) * 4 + 3] > 0

    # The outline is one texel, so a texel with an empty neighbour keeps its colour.
    body = {(x, y) for y in range(height) for x in range(width) if opaque(x, y)
            and all(opaque(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))}
    dark = marks(prop, width, height) & body
    lit, shade = PROPS[prop]["lips"]
    for x, y in body - dark:
        if (x - 1, y) in dark or (x, y - 1) in dark:
            out[(y * width + x) * 4:(y * width + x) * 4 + 3] = bytes(shade if _right_face(x, y) else lit)
    for x, y in dark:
        out[(y * width + x) * 4:(y * width + x) * 4 + 3] = bytes(VOID)
    return bytes(out)


def main(out: Path = HERE.parent, art: Path = HERE.parent) -> None:
    for prop in PROPS:
        width, height, rgba = read_png(art / f"props/{prop}.png")
        write_png(out / f"props/{prop}_cracked.png", width, height, render(prop, width, height, rgba))


if __name__ == "__main__":
    main(*(Path(argument) for argument in sys.argv[1:2]))
