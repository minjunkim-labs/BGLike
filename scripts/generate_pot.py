#!/usr/bin/env python3
"""Regenerate locale/messages.pot with Godot's own template generator, then merge locale/ko.po and en.po.

Godot 4.8 still has no command-line option for Project Settings > Localization > Template Generation,
so a throwaway editor plugin in a temporary copy of the project presses it headless (docs/adr/0001).
Run from anywhere: python3 -I scripts/generate_pot.py
"""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
POT = ROOT / "locale" / "messages.pot"
PO = ROOT / "locale" / "ko.po"
EN = ROOT / "locale" / "en.po"
# Item names and effect texts are translated when shown but live in JSON, which Godot does not parse.
ITEM_DATA = "res://scenes/combat/item_data.json"
PLUGIN = """@tool
extends EditorPlugin

class ItemDataParser extends EditorTranslationParserPlugin:
	func _get_recognized_extensions() -> PackedStringArray:
		return PackedStringArray(["json"])

	func _parse_file(path: String) -> Array[PackedStringArray]:
		var found: Array[PackedStringArray] = []
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for item: Dictionary in data["items"]:
			for key: String in ["name", "effect_description"]:
				if item.has(key):
					found.append(PackedStringArray([item[key]]))
		return found

var parser := ItemDataParser.new()

func _enter_tree() -> void:
	add_translation_parser_plugin(parser)
	get_tree().create_timer(1.0).timeout.connect(_generate)

func _exit_tree() -> void:
	remove_translation_parser_plugin(parser)

func _generate() -> void:
	# The Localization tab's save dialog is the only way into the built-in generator.
	for dialog: Node in EditorInterface.get_base_control().find_children("*", "EditorFileDialog", true, false):
		for connection: Dictionary in dialog.get_signal_connection_list("file_selected"):
			if str(connection.callable) == "LocalizationEditor::_template_generate":
				dialog.file_selected.emit(OS.get_environment("BGLIKE_POT_OUT"))
				get_tree().quit()
				return
	printerr("BGLike POT: Godot's template generator was not found.")
	get_tree().quit(1)
"""


def godot_binary():
    if os.environ.get("GODOT"):
        return os.environ["GODOT"]
    return subprocess.run(["bash", "-c", 'source scripts/godot_environment.sh >/dev/null && printf %s "$GODOT_BINARY"'],
                          cwd=ROOT, check=True, capture_output=True, text=True).stdout


def generate(godot, output):
    listed = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                            cwd=ROOT, check=True, capture_output=True, text=True).stdout.split("\0")
    with tempfile.TemporaryDirectory() as folder:
        project = Path(folder) / "project"
        for name in listed:
            if name and (ROOT / name).is_file():
                (project / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(ROOT / name, project / name)
        plugin = project / "addons" / "bglike_pot"
        plugin.mkdir(parents=True)
        (plugin / "plugin.cfg").write_text('[plugin]\nname="BGLike POT"\ndescription=""\nauthor=""\n'
                                           'version="1"\nscript="plugin.gd"\n', encoding="utf-8")
        (plugin / "plugin.gd").write_text(PLUGIN, encoding="utf-8")
        settings = (project / "project.godot").read_text(encoding="utf-8")
        settings, count = re.subn(r'^(locale/translations_pot_files=PackedStringArray\(.*)\)$',
                                  lambda match: f'{match[1]}, "{ITEM_DATA}")', settings, flags=re.MULTILINE)
        if count != 1 or "[editor_plugins]" in settings:
            sys.exit("project.godot changed shape: update scripts/generate_pot.py.")
        settings += '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/bglike_pot/plugin.cfg")\n'
        (project / "project.godot").write_text(settings, encoding="utf-8")
        result = subprocess.run([godot, "--headless", "--editor", "--path", str(project)], text=True,
                                capture_output=True, errors="replace", timeout=600,
                                env=dict(os.environ, BGLIKE_POT_OUT=str(output)))
    if result.returncode or not output.is_file():
        sys.exit(f"{result.stdout}{result.stderr}\nGodot did not write the template (exit {result.returncode}).")


def entries(text):
    """Split a PO file into its header block and {(msgctxt, msgid, msgid_plural): entry lines}."""
    blocks = text.strip("\n").split("\n\n")
    found = {}
    for block in blocks[1:]:
        lines = block.split("\n")
        fields = {}
        for line in lines:
            if line.startswith(("msgctxt", "msgid", "msgstr")):
                name, _, line = line.partition(" ")
            elif not line.startswith('"'):
                continue
            # PO escapes are the JSON ones for the text Godot writes.
            fields[name] = fields.get(name, "") + json.loads(line)
        found[(fields.get("msgctxt"), fields["msgid"], fields.get("msgid_plural"))] = lines
    return blocks[0], found


def drop_line_numbers(pot):
    """Keep the file in each "#: file:line" comment but not the line, once per entry.

    Line numbers move with every code edit, so branches that share no text conflicted in the PO files.
    """
    blocks = []
    for block in pot.split("\n\n"):
        lines = []
        for line in block.split("\n"):
            if line.startswith("#: "):
                line = re.sub(r":\d+$", "", line)
                if line in lines:
                    continue
            lines.append(line)
        blocks.append("\n".join(lines))
    return "\n\n".join(blocks)


def merge(pot, po, source_language=True):
    """Rebuild a PO file from the template like msgmerge: keep translations, drop entries the template lost.

    New entries get the Korean source text, or stay empty for the translator when it is another language.
    """
    pot_header, pot_entries = entries(pot)
    po_header, po_entries = entries(po)
    if "\n#\n" not in po_header:
        sys.exit("A PO file header has no '#' line; restore it from git before regenerating.")
    plural_forms = re.search(r"nplurals=(\d+)", po_header)
    plurals = int(plural_forms[1]) if plural_forms else 1
    blocks = [pot_header.split("\n#\n")[0] + "\n#\n" + po_header.split("\n#\n", 1)[1]]
    for key, lines in pot_entries.items():
        start = next(index for index, line in enumerate(lines) if line.startswith("msgstr"))
        old = messages(po_entries.get(key, []))
        names = [f"msgstr[{index}]" for index in range(plurals)] if key[2] is not None else ["msgstr"]
        new = key[1] if source_language else ""
        blocks.append("\n".join(lines[:start] + [f"{name} {quote(old.get(name, new))}" for name in names]))
    return "\n\n".join(blocks) + "\n"


def messages(lines):
    """Return {"msgstr" or "msgstr[n]": text} of one PO entry."""
    found = {}
    name = None
    for line in lines:
        if line.startswith("msgstr"):
            name, _, line = line.partition(" ")
        elif name is None or not line.startswith('"'):
            continue
        found[name] = found.get(name, "") + json.loads(line)
    return found


def quote(text):
    """Write a PO string the way Godot does: one line, or a line per \\n after an empty first line."""
    parts = re.findall(r"[^\n]*\n|[^\n]+$", text)
    escaped = [json.dumps(part, ensure_ascii=False) for part in parts] or ['""']
    return escaped[0] if len(escaped) == 1 else "\n".join(['""', *escaped])


def main():
    with tempfile.TemporaryDirectory() as folder:
        output = Path(folder) / "messages.pot"
        generate(godot_binary(), output)
        pot = drop_line_numbers(output.read_text(encoding="utf-8"))
    POT.write_text(pot, encoding="utf-8")
    PO.write_text(merge(pot, PO.read_text(encoding="utf-8")), encoding="utf-8")
    EN.write_text(merge(pot, EN.read_text(encoding="utf-8"), source_language=False), encoding="utf-8")
    print(f"Wrote {', '.join(str(path.relative_to(ROOT)) for path in (POT, PO, EN))}.")


if __name__ == "__main__":
    main()
