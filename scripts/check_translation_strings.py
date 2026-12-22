#!/usr/bin/env python3
"""Fail when game text bypasses tr(), the POT template or a language on offer (docs/adr/0001)."""

from pathlib import Path
import json
import re
import subprocess
import sys

HANGUL = re.compile(r"[가-힣]")
WORD = re.compile(r"\w+")
FOLLOWING = re.compile(r"\s*(.?)")
TRANSLATE = {"tr", "tr_n", "atr", "atr_n"}
# Item names and effect texts live in JSON; scripts/generate_pot.py adds them to the template.
ITEM_DATA = "scenes/combat/item_data.json"
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "a": "\a", "b": "\b", "f": "\f", "v": "\v",
           '"': '"', "'": "'", "\\": "\\"}
ESCAPE = re.compile(r"\\(u[0-9a-fA-F]{4}|U[0-9a-fA-F]{6}|.)", re.DOTALL)
SECTION = re.compile(r"^\[.*?(?=^\[|\Z)", re.MULTILINE | re.DOTALL)
NODE = re.compile(r'\[node name="(?P<name>[^"]+)"(?:[^\]\n]* parent="(?P<parent>[^"]*)")?')
PROPERTY = re.compile(r'^\w+ = ("(?:[^"\\]|\\.)*")', re.MULTILINE | re.DOTALL)
# GDScript's % fills these in order, so a translation must keep the same ones in the same order.
PLACEHOLDER = re.compile(r"%[-+0]*\d*(?:\.\d+)?[a-zA-Z%]")
# The language row names each language in its own words, so its label keeps Hangul in every language.
KEEPS_HANGUL = {"언어 (Language)"}
# Messages for developers only; they never reach the screen.
DEBUG = {"assert", "push_error", "push_warning", "print", "printerr", "prints", "print_debug"}


def untranslated(source):
    """Return (line, literal) for Korean literals outside tr() and debug calls."""
    return scan(source)[0]


def translated(source):
    """Return (line, literal) for Korean literals that are a tr() argument the POT generator reads."""
    return scan(source)[1]


def scan(source):
    found = []
    direct_found = []
    calls = []  # innermost last: function name for "(", "" for "[" and "{"
    previous = ""
    line = 1
    index = 0
    while index < len(source):
        char = source[index]
        if char == "#":
            end = source.find("\n", index)
            index = len(source) if end == -1 else end
            continue
        if char in "\"'":
            quote = source[index:index + 3] if source.startswith(char * 3, index) else char
            end = index + len(quote)
            while end < len(source) and not source.startswith(quote, end):
                end += 2 if source[end] == "\\" else 1
            end += len(quote)
            text = source[index:end]
            # Only a literal that is the call's own argument reaches the POT; tr("a" if b else "c") does not.
            following = FOLLOWING.match(source, end)[1]
            direct = bool(calls) and calls[-1] in TRANSLATE and previous in ("(", ",") and following in (")", ",")
            line_end = source.find("\n", end)
            rest = source[end:len(source) if line_end == -1 else line_end]
            if (HANGUL.search(text) and not direct and not DEBUG.intersection(calls)
                    and "NO_TRANSLATE" not in rest):
                found.append((line, text))
            elif HANGUL.search(text) and direct:
                direct_found.append((line, text))
            line += text.count("\n")
            previous = "string"
            index = end
            continue
        elif char in "([{":
            calls.append(previous if char == "(" and previous.isidentifier() else "")
            previous = char
        elif char in ")]}":
            if calls:
                calls.pop()
            previous = char
        elif char.isalpha() or char == "_":
            word = WORD.match(source, index)[0]
            previous = word
            index += len(word)
            continue
        elif char == "\n":
            line += 1
        elif not char.isspace():
            previous = char
        index += 1
    return found, direct_found


def unquote(literal):
    """Decode a GDScript or .tscn string literal."""
    quote = literal[:3] if literal[:3] in ('"""', "'''") else literal[0]
    return ESCAPE.sub(lambda match: ESCAPES.get(match[1]) or chr(int(match[1][1:], 16)),
                      literal[len(quote):-len(quote)])


def scene_texts(source):
    """Return (line, literal) for Korean string properties of nodes Godot auto-translates."""
    found = []
    off = set()
    for section in SECTION.finditer(source):
        header = NODE.match(section[0])
        if not header:
            continue
        parent = header["parent"]
        path = "." if parent is None else header["name"] if parent == "." else f"{parent}/{header['name']}"
        # Parents come before children, so a disabled ancestor is already in off.
        if parent in off or "auto_translate_mode = 2" in section[0]:
            off.add(path)
            continue
        line = source.count("\n", 0, section.start()) + 1
        for match in PROPERTY.finditer(section[0]):
            if HANGUL.search(match[1]):
                found.append((line + section[0].count("\n", 0, match.start()), match[1]))
    return found


def template_ids(text):
    """Return the msgid and msgid_plural texts of a PO file, keyed with msgctxt."""
    return set(translations(text))


def translations(text):
    """Return {(msgctxt, msgid, msgid_plural): [msgstr, ...]} of a PO file without its header."""
    found = {}
    for block in text.split("\n\n"):
        fields = {}
        for line in block.split("\n"):
            if line.startswith(("msgctxt", "msgid", "msgstr")):
                name, _, line = line.partition(" ")
            elif not line.startswith('"'):
                continue
            fields[name] = fields.get(name, "") + json.loads(line)
        if fields.get("msgid"):
            found[(fields.get("msgctxt"), fields["msgid"], fields.get("msgid_plural"))] = [
                value for name, value in fields.items() if name.startswith("msgstr")]
    return found


def translation_problems(root, settings):
    """Name entries of the other languages that would break or show Korean on screen.

    An empty msgstr falls back to Korean, so it is only allowed until project.godot offers the language.
    """
    pot = template_ids((root / "locale" / "messages.pot").read_text(encoding="utf-8"))
    registered = re.search(r"^locale/translations=(.*)$", settings, re.MULTILINE)
    problems = []
    for path in sorted((root / "locale").glob("*.po")):
        if path.name == "ko.po":
            continue
        name = f"locale/{path.name}"
        found = translations(path.read_text(encoding="utf-8"))
        if set(found) != pot:
            problems.append(f"{name}: 항목이 locale/messages.pot과 다름")
        offered = bool(registered) and f'"res://{name}"' in registered[1]
        plural_forms = re.search(r"nplurals=(\d+)", path.read_text(encoding="utf-8"))
        for (_, msgid, plural), texts in found.items():
            if plural is not None and plural_forms and len(texts) != int(plural_forms[1]):
                problems.append(f"{name}: 복수형 개수가 nplurals와 다름: {msgid}")
            for text in texts:
                if not text:
                    if offered:
                        problems.append(f"{name}: 번역 없음: {msgid}")
                elif (PLACEHOLDER.findall(text) != PLACEHOLDER.findall(msgid)
                      or PLACEHOLDER.search(msgid) and "%" in PLACEHOLDER.sub("", text)):
                    problems.append(f"{name}: % 자리의 종류나 순서가 원문과 다름: {msgid}")
                elif HANGUL.search(text) and msgid not in KEEPS_HANGUL:
                    problems.append(f"{name}: 번역문에 한글이 있음: {msgid}")
    return problems


def stale_template(root, files):
    """Name screen text missing from locale/messages.pot and ko.po entries that differ from it."""
    pot = template_ids((root / "locale" / "messages.pot").read_text(encoding="utf-8"))
    known = {text for _, msgid, plural in pot for text in (msgid, plural) if text is not None}
    problems = []
    for name in files:
        source = (root / name).read_text(encoding="utf-8")
        for line, literal in translated(source) if name.endswith(".gd") else scene_texts(source):
            if unquote(literal) not in known:
                problems.append(f"{name}:{line}: locale/messages.pot에 없음: {literal}")
    data = root / ITEM_DATA
    items = json.loads(data.read_text(encoding="utf-8")).get("items", []) if data.is_file() else []
    for item in items:
        for key in ("name", "effect_description"):
            text = item.get(key)
            if isinstance(text, str) and HANGUL.search(text) and text not in known:
                problems.append(f"{ITEM_DATA}: {item.get('id', '?')}.{key}: locale/messages.pot에 없음: {text}")
    if template_ids((root / "locale" / "ko.po").read_text(encoding="utf-8")) != pot:
        problems.append("locale/ko.po: 항목이 locale/messages.pot과 다름")
    return problems


def game_files(root):
    root = Path(root)
    listed = subprocess.run(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*.gd", "*.tscn"],
        cwd=root, check=True, capture_output=True, text=True).stdout.split("\0")
    return sorted({name for name in listed if name and not name.startswith("tests/") and (root / name).is_file()})


def check(root):
    files = game_files(root)
    settings = (root / "project.godot").read_text(encoding="utf-8")
    sources = re.search(r"^locale/translations_pot_files=(.*)$", settings, re.MULTILINE)
    listed = set(re.findall(r'"res://([^"]+)"', sources[1])) if sources else set()
    problems = [f"{name}: project.godot의 템플릿 생성 대상(translations_pot_files)에 없음"
                for name in files if name not in listed]
    return problems + [f"{name}:{line}: {text}" for name in files if name.endswith(".gd")
                       for line, text in untranslated((root / name).read_text(encoding="utf-8"))] + \
        stale_template(root, [name for name in files if name in listed]) + translation_problems(root, settings)


def main():
    problems = check(Path(__file__).resolve().parents[1])
    for problem in problems:
        print(problem, file=sys.stderr)
    if problems:
        print("화면 문자열은 tr()/tr_n()으로 감싸고 새 장면·스크립트는 템플릿 생성 대상에 넣습니다."
              " 로그·디버그 전용이면 assert/push_error를 쓰거나 같은 줄에 # NO_TRANSLATE를 붙입니다."
              " 문구를 바꿨으면 python3 -I scripts/generate_pot.py로 템플릿과 ko.po·en.po를 다시 만들고 en.po의 빈 칸을 번역합니다"
              " (docs/adr/0001-gettext-localization.md).", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
