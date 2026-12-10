"""1px top rim for dark enemy units (docs/design/pixel-art.md, #912). Pure Python, no Pillow."""

RIM_UNITS = ("spiderling", "mother_spider")
RIM_COLOR = (226, 208, 160)  # warm ivory, luminance about 0.82


def rim_pixels(alpha, min_run=1):
    """Return (x, y) of opaque pixels with a transparent pixel (or the top edge) directly above.

    alpha is a list of rows of 0..255 values. min_run keeps only pixels with at least that many opaque pixels below.
    """
    found = []
    for y, row in enumerate(alpha):
        for x, value in enumerate(row):
            if value == 0 or (y > 0 and alpha[y - 1][x] != 0):
                continue
            run = 0
            while y + run < len(alpha) and alpha[y + run][x] != 0:
                run += 1
            if run >= min_run:
                found.append((x, y))
    return found
