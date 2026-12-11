"""1px top rim for dark enemy units (docs/design/pixel-art.md, #912). Pure Python, no Pillow."""

RIM_UNITS = ("spiderling", "mother_spider", "fog_spider")
RIM_COLOR = (226, 208, 160)  # warm ivory, luminance about 0.82


def rim_pixels(alpha):
    """Return (x, y) of opaque pixels with a transparent pixel (or the top edge) directly above.

    alpha is a list of rows of 0..255 values.
    """
    return [(x, y) for y, row in enumerate(alpha) for x, value in enumerate(row)
            if value != 0 and (y == 0 or alpha[y - 1][x] == 0)]
