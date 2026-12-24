#!/usr/bin/env python3
"""Fail when screen colors, fonts or font sizes differ from the tables in DESIGN.md.

A color form that cannot be compared with the table fails. What this script and tests/readability_test.gd cannot
see is listed in DESIGN.md.
"""

from pathlib import Path
import re
import sys

DOCUMENT = "DESIGN.md"
PALETTE = "scenes/combat/art/sources/palettes/master_palette.hex"
# Screen pictures whose colors are written in a script. Other art has its own palette tests.
FRAME_SCRIPTS = ("scenes/ui/art/sources/draw_ui_frames.py", "scenes/ui/art/sources/draw_menu_art.py")
# pixel-art.md lists art palettes that are not screen colors.
ART_DOCUMENT = "docs/design/pixel-art.md"

COLOR_ROW = re.compile(r"^\|[^|]+\|\s*`#([0-9A-Fa-f]{6})`\s*\|")
TINT_ROW = re.compile(r"^\|[^|]+\|\s*`(\d[\d., ]*)`\s*\|")
SIZE_ROW = re.compile(r"^\|\s*`(\d+)`\s*\|")
FONT_ROW = re.compile(r"^\|\s*`([\w-]+\.(?:ttf|otf|png))`\s*\|")
NUMBER = re.compile(r"-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?")
STRING = re.compile(r"&?([\"'])(.*)\1", re.DOTALL)
HEX_TEXT = re.compile(r"#?([0-9A-Fa-f]{6})(?:[0-9A-Fa-f]{2})?")
# Strings are matched first, so that "#" inside them does not start a comment.
COMMENT = re.compile(r"(\"\"\".*?\"\"\"|\'\'\'.*?\'\'\'|\"(?:\\.|[^\"\\\n])*\"|'(?:\\.|[^'\\\n])*')|#[^\n]*", re.DOTALL)
COLOR_CALL = re.compile(r"\bColor(?:\.html|\.from_string)?\(")
PACKED_CALL = re.compile(r"\bPackedColorArray\((?=\s*[-.\d])")
# BBCode with a fixed color. "%s" and "{name}" are filled in at runtime.
BBCODE = re.compile(r"\[(?:bg|fg)?color=([^\]%{]+)\]")
BBCODE_SIZE = re.compile(r"\[font_size=(\d+)\]")
# Forms the checker cannot compare with the table. The table names every color, so none of these is needed.
OTHER = re.compile(r"\bColor(?:8\(|\.(?!WHITE\b|TRANSPARENT\b|html\(|html_is_valid\(|from_string\()[A-Za-z_0-9]+)"
                   r"|:\s*Color\s*=\s*[\"'][^\"'\n]*[\"']")
SCRIPT_HEX = re.compile(r"\"#([0-9A-Fa-f]{6})\"")
DOC_HEX = re.compile(r"(?<!\w)#([0-9A-Fa-f]{6})\b")
SCENE_SIZE = re.compile(r"(?:^|[/_])font_size\s*=\s*(\d+)", re.MULTILINE)
# Calls that take a font size, and the place of that argument.
SIZE_CALL = re.compile(r"\b(add_theme_font_size_override|set_font_size|set_default_font_size|push_font_size|push_font|draw_char(?:_outline)?|draw_(?:multiline_)?string(?:_outline)?)\(")
SIZE_PLACE = {"add_theme_font_size_override": 1, "set_font_size": 2, "set_default_font_size": 0, "push_font_size": 0, "push_font": 1, "draw_char": 3, "draw_char_outline": 3}
DRAWN_SIZE_PLACE = 5
SIZE_VALUE = re.compile(r"\.(?:\w+_)?font_size\s*=(?!=)\s*([^\n]+)")
CONSTANT = re.compile(r"^\s*const (\w+)(?:\s*:\s*\w+)?\s*:?=\s*(\d+)\s*$", re.MULTILINE)
CHOICE = re.compile(r"(.+?)\s+if\s+.+?\s+else\s+(.+)", re.DOTALL)
FONT = re.compile(r"[\w-]+\.(?:ttf|otf|ttc|woff2?|fnt)\b", re.IGNORECASE)
SYSTEM_FONT = re.compile(r"\bSystemFont\b")


def section(text, title):
    """Lines of one "## title" section with their line numbers."""
    lines, inside = [], False
    for number, line in enumerate(text.splitlines(), 1):
        if line.startswith("## "):
            inside = line[3:].strip() == title
        elif inside:
            lines.append((number, line))
    return lines


def tables(text):
    """Return ({hex: line}, {tint: line}, {size: line}, {font: line}, problems) from DESIGN.md."""
    colors, tints, problems = {}, {}, []
    for number, line in section(text, "색"):
        if match := TINT_ROW.match(line):
            tints[tuple(float(part) for part in match[1].split(","))] = number
        match = COLOR_ROW.match(line)
        if match:
            value = match[1].lower()
            if value in colors:
                problems.append(f"{DOCUMENT}:{number}: #{value.upper()}이 {colors[value]}번 줄에도 있음. 한 색은 한 줄에만 적는다")
            colors.setdefault(value, number)
    letters = section(text, "글자")
    sizes = {int(match[1]): number for number, line in letters if (match := SIZE_ROW.match(line))}
    fonts = {match[1]: number for number, line in letters if (match := FONT_ROW.match(line))}
    for name, found in (("색", colors), ("글자 크기", sizes), ("글꼴", fonts)):
        if not found:
            problems.append(f"{DOCUMENT}: {name} 표를 찾지 못함")
    return colors, tints, sizes, fonts, problems


def arguments(text, start):
    """Split the call whose "(" ends at `start` into its arguments. Strings and inner brackets stay whole."""
    parts, begin, depth, index = [], start, 0, start
    while index < len(text):
        letter = text[index]
        if letter in "\"'":
            index += 1
            while index < len(text) and text[index] != letter:
                index += 2 if text[index] == "\\" else 1
        elif letter in "([{":
            depth += 1
        elif letter in ")]}":
            if depth == 0:
                parts.append(text[begin:index].strip())
                break
            depth -= 1
        elif letter == "," and depth == 0:
            parts.append(text[begin:index].strip())
            begin = index + 1
        index += 1
    return [part for part in parts if part]


def from_numbers(values, tints):
    """A hex color, a tint listed in the document as numbers, or None for a fully transparent color, white, or a brightness."""
    rgb = tuple(values[:3])
    if len(values) > 3 and values[3] == 0 or min(rgb) >= 1:
        return None
    if rgb in tints:
        return rgb
    if max(rgb) > 1:
        return ""
    return "".join(f"{round(value * 255):02x}" for value in rgb)


def colors_in(text, tints):
    """Yield (position, hex or listed tint). The hex is "" when the color is fixed but written in a form that cannot be compared."""
    for match in COLOR_CALL.finditer(text):
        parts = arguments(text, match.end())
        first = parts[0] if parts else ""
        string = STRING.fullmatch(first)
        if string:
            value = HEX_TEXT.fullmatch(string[2])
            yield match.start(), value[1].lower() if value else ""
        elif re.match(r"-?\.?\d", first):
            if len(parts) < 3 or not all(NUMBER.fullmatch(part) for part in parts[:3]):
                yield match.start(), ""
            else:
                # An alpha that is not a plain number is not zero.
                value = from_numbers([float(part) if NUMBER.fullmatch(part) else 1.0 for part in parts[:4]], tints)
                if value is not None:
                    yield match.start(), value
    for match in PACKED_CALL.finditer(text):
        parts = arguments(text, match.end())
        if not all(NUMBER.fullmatch(part) for part in parts):
            yield match.start(), ""
            continue
        numbers = [float(part) for part in parts]
        for start in range(0, len(numbers), 4):
            value = from_numbers(numbers[start:start + 4], tints)
            if value is not None:
                yield match.start(), value
    for match in BBCODE.finditer(text):
        value = HEX_TEXT.fullmatch(match[1]) if match[1].startswith("#") else None
        yield match.start(), value[1].lower() if value else ""


def sizes_in(text, code):
    """Yield (position, size) for sizes written as a number or as a constant of the same file."""
    if not code:
        for pattern in (SCENE_SIZE, BBCODE_SIZE):
            for match in pattern.finditer(text):
                yield match.start(), int(match[1])
        return
    constants = {match[1]: int(match[2]) for match in CONSTANT.finditer(text)}
    written = [(match.start(), match[1]) for match in SIZE_VALUE.finditer(text)]
    for match in SIZE_CALL.finditer(text):
        parts = arguments(text, match.end())
        # LabelSettings.set_font_size takes only the size.
        place = 0 if match[1] == "set_font_size" and len(parts) == 1 else SIZE_PLACE.get(match[1], DRAWN_SIZE_PLACE)
        if len(parts) > place:
            written.append((match.start(), parts[place]))
    for position, value in written:
        choice = CHOICE.fullmatch(value.strip())
        for part in choice.groups() if choice else (value.strip(),):
            if part.isdigit() or part in constants:
                yield position, int(part) if part.isdigit() else constants[part]
    for match in BBCODE_SIZE.finditer(text):
        yield match.start(), int(match[1])


def check(root):
    root = Path(root)
    colors, tints, sizes, fonts, problems = tables((root / DOCUMENT).read_text(encoding="utf-8"))
    used = set()

    def see(value, place):
        used.add(value)
        if value not in colors and value not in tints:
            problems.append(f"{place}: #{value.upper()}이 {DOCUMENT} 색 표에 없음")

    files = [path for path in sorted((root / "scenes").rglob("*")) if path.suffix in (".gd", ".tscn", ".tres")]
    if (root / "project.godot").exists():
        files.append(root / "project.godot")
    for path in files:
        name = path.relative_to(root).as_posix()
        text = path.read_text(encoding="utf-8")
        code = path.suffix == ".gd"
        if code:
            text = COMMENT.sub(lambda match: match[1] or "", text)

        def place(position):
            return f"{name}:{text.count(chr(10), 0, position) + 1}"

        for position, value in colors_in(text, tints):
            if value:
                see(value, place(position))
            else:
                problems.append(f"{place(position)}: 색을 표와 비교할 수 없음. {DOCUMENT} 색 표의 값을 Color(\"rrggbb\")로 적는다")
        for match in OTHER.finditer(text):
            problems.append(f"{place(match.start())}: {match[0]} 대신 {DOCUMENT} 색 표의 값을 Color(\"rrggbb\")로 적는다")
        used.update(font for font in fonts if font in text)
        for position, size in sizes_in(text, code):
            used.add(size)
            if size not in sizes:
                problems.append(f"{place(position)}: 글자 크기 {size}가 {DOCUMENT} 글자 표에 없음")
        for match in FONT.finditer(text):
            if match[0] not in fonts:
                problems.append(f"{place(match.start())}: 글꼴 {match[0]}이 {DOCUMENT} 글자 표에 없음")
        for match in SYSTEM_FONT.finditer(text):
            problems.append(f"{place(match.start())}: 운영체제 글꼴(SystemFont)은 쓰지 않는다")
    for name in FRAME_SCRIPTS:
        path = root / name
        if path.exists():
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                for match in SCRIPT_HEX.finditer(line):
                    see(match[1].lower(), f"{name}:{number}")
    # White is only a multiplier in code (Color.WHITE), except for the bold values of the skill card.
    rows = [(value, f"#{value.upper()}", number) for value, number in colors.items() if value != "ffffff"]
    rows += [(value, ", ".join(map(str, value)), number) for value, number in tints.items()]
    rows += [(value, f"글자 크기 {value}", number) for value, number in sizes.items()]
    rows += [(value, f"글꼴 {value}", number) for value, number in fonts.items()]
    for value, name, number in rows:
        if value not in used:
            problems.append(f"{DOCUMENT}:{number}: {name}: 쓰는 곳이 없음. 줄을 지우거나 값을 맞춘다")
    palette = root / PALETTE
    known = set(colors) | ({line.strip().lstrip("#").lower() for line in palette.read_text(encoding="utf-8").splitlines()} if palette.exists() else set())
    for path in sorted((root / "docs/design").rglob("*.md")):
        name = path.relative_to(root).as_posix()
        if name == ART_DOCUMENT:
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            # Issue comment links also have "#" followed by digits; a color is never part of a URL.
            for match in DOC_HEX.finditer(re.sub(r"https?://[^\s)]+", "", line)):
                if match[1].lower() not in known:
                    problems.append(f"{name}:{number}: {match[0]}이 {DOCUMENT} 색 표와 마스터 팔레트에 없음")
    return problems


def main():
    problems = check(Path(__file__).resolve().parents[1])
    for problem in problems:
        print(problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
