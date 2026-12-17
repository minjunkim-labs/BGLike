"""Write the BGLike master palette (#981): the 32 unit colours plus dark ground ramps.

Standard library only. `python3 make_master_palette.py` rewrites master_palette.hex and master_palette.gpl
next to this file and prints the terrain subset that world_generation.json uses. Same command, same bytes.

Ground ramps are made in OKLCH (perceptual lightness L, chroma C, hue H in degrees). Each ramp is
dark -> light. Its dark end moves its hue toward blue-violet (275 degrees) and its light end toward
yellow (95 degrees), each by at most `shift` degrees along the shorter way round the colour wheel.
"""

import math
from pathlib import Path

HERE = Path(__file__).resolve().parent
YELLOW_HUE = 95.0
VIOLET_HUE = 275.0
VOID = "#0D0F14"
# Unit-only colours: team colours are tactical meaning colours, skill light is for glows. Terrain never uses them.
UNIT_ONLY = ("#3B82F6", "#EF4444", "#FFE59A", "#9EF0E6")

# The unit palette's own ramps (dark -> light), named by unit_palette.gpl roles. Colours are not changed.
UNIT_RAMPS = {
    "금속": ("#3A4354", "#525E75", "#7F8A9C", "#B4BCC8", "#F2E9D8"),
    "금장": ("#A06A30", "#E5A952", "#FFE59A"),
    "피부": ("#8C5A48", "#C88E6A", "#EDC39C"),
    "가죽": ("#4A2E26", "#8A5C38", "#B07848"),
    "돌·회색 천": ("#685E62", "#968C79"),
    "남색 천": ("#44478E", "#7270C8"),
    "포도주 천": ("#7A3040", "#BE5A64"),
    "녹색 천": ("#5E7231", "#8F8D42"),
    "자주 몸": ("#5E4068", "#9A72AA"),
    "청록": ("#488084", "#6FB0A8", "#9EF0E6"),
}

# Ground ramps: (id, Korean name, L steps, C steps, base hue, hue shift). Lightness stays in the range of the
# dark-toned source textures, so the floor keeps its look and units stay brighter than the ground.
GROUND_SPECS = (
    ("grass", "풀", (0.26, 0.30, 0.345, 0.39), (0.022, 0.027, 0.031, 0.034), 125.0, 10.0),
    ("dirt", "흙·길", (0.31, 0.35, 0.39, 0.43), (0.028, 0.034, 0.037, 0.040), 70.0, 10.0),
    ("stone", "돌·벽", (0.27, 0.34, 0.41, 0.48), (0.014, 0.017, 0.020, 0.022), 85.0, 12.0),
    ("water", "물", (0.28, 0.32, 0.36, 0.40), (0.040, 0.046, 0.050, 0.052), 210.0, 10.0),
    ("wood", "나무", (0.21, 0.29, 0.38, 0.47), (0.022, 0.030, 0.045, 0.055), 60.0, 12.0),
    ("leaf", "잎 그늘", (0.24, 0.33), (0.030, 0.045), 137.0, 6.0),
)
# Act-only ground ramps (#1041): 2막 이끼 풀, 3막 푸른 쇠 돌. Only make_act_terrain.py uses them, so the
# act-1 normalization never maps a source pixel to them and its bytes stay the same.
ACT_GROUND_SPECS = (
    ("moss", "이끼", (0.25, 0.29, 0.335, 0.38), (0.030, 0.036, 0.041, 0.045), 150.0, 10.0),
    ("iron", "쇠", (0.27, 0.34, 0.41, 0.48), (0.016, 0.020, 0.024, 0.026), 255.0, 10.0),
)


def _to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _to_srgb(c: float) -> int:
    c = 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return max(0, min(255, round(c * 255)))


def parse_hex(value: str) -> tuple[int, int, int]:
    value = value.lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16)


def to_hex(rgb: tuple[int, int, int]) -> str:
    return "#%02X%02X%02X" % rgb


def oklch(value: str) -> tuple[float, float, float]:
    """sRGB hex -> (L, C, H degrees) in OKLCH."""
    r, g, b = (_to_linear(c / 255) for c in parse_hex(value))
    lms = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b,
           0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b,
           0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    l_, m_, s_ = (x ** (1 / 3) for x in lms)
    lightness = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
    a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
    b2 = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    return lightness, math.hypot(a, b2), math.degrees(math.atan2(b2, a)) % 360


def from_oklch(lightness: float, chroma: float, hue: float) -> str:
    a = chroma * math.cos(math.radians(hue))
    b = chroma * math.sin(math.radians(hue))
    l_ = (lightness + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m_ = (lightness - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s_ = (lightness - 0.0894841775 * a - 1.2914855480 * b) ** 3
    rgb = (4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
           -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
           -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_)
    return to_hex(tuple(_to_srgb(c) for c in rgb))


def hue_distance(a: float, b: float) -> float:
    return abs((a - b + 180) % 360 - 180)


def _toward(hue: float, target: float, amount: float) -> float:
    delta = (target - hue + 180) % 360 - 180
    return hue + max(-amount, min(amount, delta))


def ground_ramp(lightness, chroma, hue, shift) -> tuple[str, ...]:
    steps = len(lightness)
    out = []
    for i, (l_value, c_value) in enumerate(zip(lightness, chroma)):
        t = -1 + 2 * i / (steps - 1)
        h = _toward(hue, YELLOW_HUE, shift * t) if t > 0 else _toward(hue, VIOLET_HUE, -shift * t)
        out.append(from_oklch(l_value, c_value, h))
    return tuple(out)


GROUND_RAMPS = {name: ground_ramp(*spec) for _, name, *spec in GROUND_SPECS + ACT_GROUND_SPECS}
ACT_ONLY = tuple(colour for _, name, *_ in ACT_GROUND_SPECS for colour in GROUND_RAMPS[name])
RAMPS = {**UNIT_RAMPS, **GROUND_RAMPS}


def unit_palette() -> list[tuple[str, str]]:
    """(hex, name) in unit_palette.gpl order."""
    entries = []
    for line in (HERE / "unit_palette.gpl").read_text(encoding="utf-8").splitlines():
        if "\t" in line:
            rgb, name = line.split("\t", 1)
            entries.append((to_hex(tuple(int(x) for x in rgb.split())), name))
    return entries


def master_palette() -> list[tuple[str, str]]:
    entries = unit_palette() + [(VOID, "공용 맵 바깥·배경")]
    for _, name, *_ in GROUND_SPECS + ACT_GROUND_SPECS:
        ramp = GROUND_RAMPS[name]
        entries += [(colour, f"바닥 {name} {i + 1}/{len(ramp)}") for i, colour in enumerate(ramp)]
    return entries


def terrain_palette() -> list[str]:
    """Colours the act-1 normalization maps to: all but unit-only and act-only colours, outline and void first."""
    rest = [colour for colour, _ in master_palette()
            if colour not in UNIT_ONLY + ACT_ONLY and colour not in ("#090B0E", VOID)]
    return ["#090B0E", VOID] + rest


def main(out: Path = HERE) -> None:
    entries = master_palette()
    (out / "master_palette.hex").write_text("".join(c[1:].lower() + "\n" for c, _ in entries), encoding="utf-8")
    lines = ["GIMP Palette", "Name: BGLike master palette", "Columns: 8", "#"]
    lines += ["%3d %3d %3d\t%s" % (*parse_hex(c), name) for c, name in entries]
    (out / "master_palette.gpl").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(len(entries), "colours;", len(terrain_palette()), "for terrain")


if __name__ == "__main__":
    main()
