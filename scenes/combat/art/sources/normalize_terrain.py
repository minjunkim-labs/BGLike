"""Normalize generated terrain art with Pillow; no replacement art is drawn."""
import argparse
import json
from pathlib import Path
from PIL import Image


def parse_hex_rgb(value: str) -> tuple[int, int, int]:
    hex_value = value.lstrip("#")
    if len(hex_value) != 6:
        raise ValueError(f"Expected 6-digit hex color, got {value!r}")
    return (int(hex_value[0:2], 16), int(hex_value[2:4], 16), int(hex_value[4:6], 16))


def apply_dark_tone(image: Image.Image, config: dict) -> Image.Image:
    brightness = float(config["brightness"])
    saturation = float(config["saturation"])
    tint_strength = float(config["tint_strength"])
    tr, tg, tb = (c / 255.0 for c in parse_hex_rgb(config["tint"]))
    rgba = image.convert("RGBA")
    src = rgba.tobytes()
    out = bytearray(len(src))
    for i in range(0, len(src), 4):
        a = src[i + 3]
        if a == 0:
            continue
        rf = src[i] / 255.0
        gf = src[i + 1] / 255.0
        bf = src[i + 2] / 255.0
        luma = 0.299 * rf + 0.587 * gf + 0.114 * bf
        rf = (luma + (rf - luma) * saturation) * brightness
        gf = (luma + (gf - luma) * saturation) * brightness
        bf = (luma + (bf - luma) * saturation) * brightness
        rf = rf * (1.0 - tint_strength) + tr * tint_strength
        gf = gf * (1.0 - tint_strength) + tg * tint_strength
        bf = bf * (1.0 - tint_strength) + tb * tint_strength
        out[i] = max(0, min(255, round(rf * 255)))
        out[i + 1] = max(0, min(255, round(gf * 255)))
        out[i + 2] = max(0, min(255, round(bf * 255)))
        out[i + 3] = a
    return Image.frombytes("RGBA", rgba.size, bytes(out))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    manifest = json.loads((args.source / "world_generation.json").read_text())
    dark_tone = manifest["normalization"]["dark_tone"]
    materials = {}
    for item in manifest["materials"]:
        resized = Image.open(args.source / item["source_path"]).convert("RGBA").resize(
            (64, 64), Image.Resampling.NEAREST)
        materials[item["id"]] = apply_dark_tone(resized, dark_tone["terrain"])
    atlas = Image.new("RGBA", (64 * 8, 32))
    for kind, name in enumerate(["grass", "path", "stone", "water"]):
        texture = materials[name]
        for variant in range(2):
            for y in range(32):
                ny = (y + 0.5 - 16) / 16
                for x in range(64):
                    nx = (x + 0.5 - 32) / 32
                    if abs(nx) + abs(ny) > 1:
                        continue
                    u = min(63, max(0, int((nx + ny + 1) * 32)))
                    v = min(63, max(0, int((ny - nx + 1) * 32)))
                    color = texture.getpixel(((u + variant * 16) % 64, (v + variant * 16) % 64))
                    atlas.putpixel(((kind * 2 + variant) * 64 + x, y), (*color[:3], 255))
    terrain = args.destination / "terrain"
    terrain.mkdir(parents=True, exist_ok=True)
    atlas.save(terrain / "floor_tiles.png")
    materials["wall"].save(terrain / "wall.png")
    if "antlion" in materials:
        antlion = Image.new("RGBA", (64, 32))
        texture = materials["antlion"]
        for y in range(32):
            ny = (y + 0.5 - 16) / 16
            for x in range(64):
                nx = (x + 0.5 - 32) / 32
                if abs(nx) + abs(ny) > 1:
                    continue
                u = min(63, max(0, int((nx + ny + 1) * 32)))
                v = min(63, max(0, int((ny - nx + 1) * 32)))
                color = texture.getpixel((u, v))
                antlion.putpixel((x, y), (*color[:3], 255))
        antlion.save(terrain / "antlion.png")
    props = args.destination / "props"
    props.mkdir(parents=True, exist_ok=True)
    for item in manifest["props"]:
        image = Image.open(args.source / item["source_path"]).convert("RGBA")
        alpha = image.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
        bounds = alpha.getbbox()
        if bounds is None:
            raise ValueError("Empty prop: " + item["id"])
        image.putalpha(alpha)
        content = image.crop(bounds)
        width, height = [int(value) * 2 for value in item["frame_size"].split("x")]
        scale = min((width - 8) / content.width, (height - 16) / content.height)
        content = content.resize((max(1, round(content.width * scale)),
                                  max(1, round(content.height * scale))), Image.Resampling.NEAREST)
        frame = Image.new("RGBA", (width, height))
        frame.alpha_composite(content, ((width - content.width) // 2, height - 8 - content.height))
        frame = apply_dark_tone(frame, dark_tone["props"])
        frame.save(props / (item["id"] + ".png"))
        assert frame.getbbox() and frame.getbbox()[3] <= height - 8
    print(json.dumps({"atlas": [512, 32], "logical_tile": [32, 16], "props": len(manifest["props"]),
                      "resampling": "nearest", "alpha_threshold": 128, "dark_tone": dark_tone}))


if __name__ == "__main__":
    main()
