"""Galmuri11-Bold에서 한글을 뺀 굵은 글꼴을 만든다. 표준 라이브러리만 쓴다.

12px의 굵은 한글은 획이 서로 붙어 뭉개진다(#1115). `value_font.tres`는 이 글꼴로 숫자와 로마자만 굵게 그리고,
여기에 없는 한글은 보통 굵기의 Galmuri11로 그린다. 글리프의 모양은 고치지 않는다.

python3 scenes/ui/fonts/make_bold_digits.py
"""

import pathlib
import struct

FOLDER = pathlib.Path(__file__).parent
SOURCE = FOLDER / "Galmuri11-Bold.ttf"
RESULT = FOLDER / "Galmuri11-BoldDigits.ttf"
LAST_KEPT = 0x2FFF  # 한글 자모·음절(U+3130~, U+AC00~)과 한자, 전각 글자는 그 뒤다.
JAMO = range(0x1100, 0x1200)
# 화면에 그리는 데 쓰지 않는 표: 서명, 글자 바꾸기, 세로쓰기. 글자 사이를 맞추는 GPOS와 kern은 남긴다.
DROPPED = {"DSIG", "GSUB", "vhea", "vmtx", "VORG"}


def tables(data: bytes) -> dict[str, bytes]:
    count = struct.unpack(">H", data[4:6])[0]
    rows = [struct.unpack(">4sLLL", data[12 + 16 * i : 28 + 16 * i]) for i in range(count)]
    return {tag.decode(): data[start : start + size] for tag, _, start, size in rows}


def codepoints(cmap: bytes) -> dict[int, int]:
    """{문자: 글리프 번호}. 가장 넓은 유니코드 표를 읽는다."""
    found: dict[int, int] = {}
    for index in range(struct.unpack(">H", cmap[2:4])[0]):
        start = struct.unpack(">HHL", cmap[4 + 8 * index : 12 + 8 * index])[2]
        form = struct.unpack(">H", cmap[start : start + 2])[0]
        if form == 12:
            groups = struct.unpack(">L", cmap[start + 12 : start + 16])[0]
            for group in range(groups):
                first, last, glyph = struct.unpack(">LLL", cmap[start + 16 + 12 * group : start + 28 + 12 * group])
                found.update({code: glyph + code - first for code in range(first, last + 1)})
        elif form == 4:
            half = struct.unpack(">H", cmap[start + 6 : start + 8])[0] // 2
            ends, starts, deltas, offsets = (start + 14, start + 16 + 2 * half, start + 16 + 4 * half, start + 16 + 6 * half)
            for segment in range(half):
                last, first, delta, offset = (struct.unpack(">H", cmap[at + 2 * segment : at + 2 * segment + 2])[0]
                    for at in (ends, starts, deltas, offsets))
                for code in range(first, last + 1):
                    glyph = code
                    if offset:
                        at = offsets + 2 * segment + offset + 2 * (code - first)
                        glyph = struct.unpack(">H", cmap[at : at + 2])[0]
                        if glyph == 0:
                            continue
                    if code != 0xFFFF:
                        found.setdefault(code, (glyph + delta) & 0xFFFF)
    return {code: glyph for code, glyph in found.items() if glyph}


def parts(glyph: bytes) -> set[int]:
    """겹쳐 만든 글리프가 빌려 쓰는 글리프."""
    used: set[int] = set()
    if len(glyph) < 10 or struct.unpack(">h", glyph[:2])[0] >= 0:
        return used
    at = 10
    while True:
        flags, index = struct.unpack(">HH", glyph[at : at + 4])
        used.add(index)
        at += 4 + (4 if flags & 1 else 2) + (2 if flags & 8 else 4 if flags & 0x40 else 8 if flags & 0x80 else 0)
        if not flags & 0x20:
            return used


def main() -> None:
    font = tables(SOURCE.read_bytes())
    kept = {code: glyph for code, glyph in codepoints(font["cmap"]).items() if code <= LAST_KEPT and code not in JAMO}
    long_offsets = struct.unpack(">h", font["head"][50:52])[0]
    count = struct.unpack(">H", font["maxp"][4:6])[0]
    places = struct.unpack(f">{count + 1}{'L' if long_offsets else 'H'}", font["loca"][: (count + 1) * (4 if long_offsets else 2)])
    outlines = [font["glyf"][(first if long_offsets else first * 2) : (last if long_offsets else last * 2)] for first, last in zip(places, places[1:])]
    wanted = {0, *kept.values()}
    waiting = list(wanted)
    while waiting:
        for index in parts(outlines[waiting.pop()]) - wanted:
            wanted.add(index)
            waiting.append(index)
    glyf, loca = b"", [0]
    for index, outline in enumerate(outlines):
        if index in wanted:
            glyf += outline + b"\0" * (-len(outline) % 4)
        loca.append(len(glyf))
    groups = b"".join(struct.pack(">LLL", code, code, glyph) for code, glyph in sorted(kept.items()))
    font["cmap"] = struct.pack(">HHHHLHHLLL", 0, 1, 3, 10, 12, 12, 0, 16 + len(groups), 0, len(kept)) + groups
    font["glyf"] = glyf
    font["loca"] = struct.pack(f">{count + 1}L", *loca)
    font["head"] = font["head"][:8] + b"\0\0\0\0" + font["head"][12:50] + struct.pack(">h", 1) + font["head"][52:]
    font = {tag: body for tag, body in sorted(font.items()) if tag not in DROPPED}
    power = 1
    while power * 2 <= len(font):
        power *= 2
    header = struct.pack(">LHHHH", 0x00010000, len(font), power * 16, power.bit_length() - 1, (len(font) - power) * 16)
    start = len(header) + 16 * len(font)
    rows, bodies = b"", b""
    for tag, body in font.items():
        padded = body + b"\0" * (-len(body) % 4)
        total = sum(struct.unpack(f">{len(padded) // 4}L", padded)) & 0xFFFFFFFF
        rows += struct.pack(">4sLLL", tag.encode(), total, start + len(bodies), len(body))
        bodies += padded
    data = header + rows + bodies
    total = (0xB1B0AFBA - sum(struct.unpack(f">{len(data) // 4}L", data))) & 0xFFFFFFFF
    at = data.index(rows[rows.index(b"head") : rows.index(b"head") + 16]) + 8
    at = struct.unpack(">L", data[at : at + 4])[0] + 8
    RESULT.write_bytes(data[:at] + struct.pack(">L", total) + data[at + 4 :])
    print(f"{RESULT.name}: 글자 {len(kept)}개, {len(data)}바이트")


if __name__ == "__main__":
    main()
