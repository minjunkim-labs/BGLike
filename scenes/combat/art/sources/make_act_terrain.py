"""Write the act 2 and act 3 terrain and prop colour variants (#1041) from the act 1 art.

Standard library only. `python3 make_act_terrain.py` reads the act 1 PNGs, swaps colours by the act maps
below and writes terrain/actN/ and props/actN/. Same command, same bytes. Shapes and pixels stay where they
are: only colours change, and every new colour is a master palette colour (#981).

- 2막 물가: grass becomes 이끼 (moss green), stone takes the olive grass ramp (mossy stone), walls the dirt ramp.
- 3막 잿빛: grass becomes ash (the stone ramp), stone becomes 쇠 (blue-grey iron), trees wither, and the
  path turns to dark rust (the wood ramp) so it stays clearly darker and warmer than the ash ground.
"""

from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
ART = HERE.parent
sys.path.insert(0, str(HERE / "palettes"))
import make_master_palette as master  # noqa: E402

# Act 1 files that get act variants. Water, cottage and crate keep their colours, so they have none.
TERRAIN = ("floor_tiles", "wall", "grass_fringe", "grass_lip")
PROPS = ("tree", "rock", "rock_wall", "rock_wall_cracked", "ruin_wall")
RAMPS = master.GROUND_RAMPS


def _ramp_map(source: str, target: str, steps: tuple[int, ...]) -> dict[str, str]:
    """Map step i of the source ramp to step steps[i] of the target ramp."""
    return {colour: RAMPS[target][step] for colour, step in zip(RAMPS[source], steps)}


ACT_MAPS: dict[int, dict[str, str]] = {
    2: {
        **_ramp_map("풀", "이끼", (0, 1, 2, 3)),
        **_ramp_map("잎 그늘", "이끼", (0, 2)),
        **_ramp_map("돌·벽", "풀", (0, 1, 2, 3)),
    },
    3: {
        **_ramp_map("풀", "돌·벽", (0, 1, 2, 2)),
        **_ramp_map("돌·벽", "쇠", (0, 1, 2, 3)),
        **_ramp_map("흙·길", "나무", (0, 0, 1, 2)),
        **_ramp_map("잎 그늘", "나무", (0, 1)),
        "#5E7231": RAMPS["흙·길"][3],  # 녹색 천·이끼 -> withered brown
        "#8F8D42": "#968C79",  # 녹색 천 밝음 -> dry grey
        "#968C79": "#7F8A9C",  # 돌·회색 천 -> blue-grey stone
        "#685E62": "#525E75",
    },
}
# Files that change the act map. 2막 벽은 흙빛이라 올리브 윗면과 구분된다.
FILE_MAPS: dict[tuple[int, str], dict[str, str]] = {
    (2, "terrain/wall.png"): _ramp_map("돌·벽", "흙·길", (0, 1, 2, 3)),
}


def colours_for(act: int, relative: str) -> dict[str, str]:
    return {**ACT_MAPS[act], **FILE_MAPS.get((act, relative), {})}


def read_png(path: Path) -> tuple[int, int, bytes]:
    """8-bit RGBA PNG -> (width, height, raw RGBA rows without filter bytes)."""
    data = path.read_bytes()
    pos, idat, header = 8, bytearray(), None
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", body)
        elif kind == b"IDAT":
            idat += body
        pos += 12 + length
    width, height, depth, colour_type, _, _, interlace = header
    if (depth, colour_type, interlace) != (8, 6, 0):
        raise ValueError(f"{path}: need 8-bit RGBA, not interlaced")
    raw, stride, out, prev = zlib.decompress(bytes(idat)), width * 4, bytearray(), bytearray(width * 4)
    for y in range(height):
        kind, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        if kind > 4:
            raise ValueError(f"{path}: unknown PNG filter {kind}")
        for i in range(stride):
            a = line[i - 4] if i >= 4 else 0
            b, c = prev[i], prev[i - 4] if i >= 4 else 0
            if kind == 1:
                line[i] = (line[i] + a) & 255
            elif kind == 2:
                line[i] = (line[i] + b) & 255
            elif kind == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif kind == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        out += line
        prev = line
    return width, height, bytes(out)


def write_png(path: Path, width: int, height: int, rgba: bytes) -> None:
    stride = width * 4
    raw = b"".join(b"\x00" + rgba[y * stride:(y + 1) * stride] for y in range(height))

    def chunk(kind: bytes, body: bytes) -> bytes:
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def recolour(rgba: bytes, colours: dict[str, str]) -> bytes:
    lookup = {master.parse_hex(old): master.parse_hex(new) for old, new in colours.items()}
    out = bytearray(rgba)
    for i in range(0, len(out), 4):
        if out[i + 3]:
            out[i:i + 3] = bytes(lookup.get(tuple(out[i:i + 3]), tuple(out[i:i + 3])))
    return bytes(out)


def sources() -> list[str]:
    return [f"terrain/{name}.png" for name in TERRAIN] + [f"props/{name}.png" for name in PROPS]


def act_path(relative: str, act: int) -> str:
    folder, name = relative.split("/")
    return f"{folder}/act{act}/{name}"


def main(out: Path = ART) -> None:
    for act in ACT_MAPS:
        for relative in sources():
            width, height, rgba = read_png(ART / relative)
            write_png(out / act_path(relative, act), width, height, recolour(rgba, colours_for(act, relative)))
    print(len(ACT_MAPS) * len(sources()), "act variants written")


if __name__ == "__main__":
    main()
