"""License files that must ship with every build that contains the game or the engine."""
from pathlib import Path
import tempfile

# Name inside the build -> path in the repository.
PROJECT_FILES = {
    "COPYRIGHT.md": "COPYRIGHT.md",
    "THIRD_PARTY_NOTICES.md": "THIRD_PARTY_NOTICES.md",
    "LICENSE-Galmuri.txt": "scenes/ui/fonts/LICENSE-Galmuri.txt",
    "LICENSE-Pretendard.txt": "scenes/ui/fonts/LICENSE-Pretendard.txt",
    "kenney_license.txt": "scenes/combat/audio/kenney_license.txt",
}
ENGINE_FILE = "GODOT_LICENSES.txt"
END_MARKER = "End of Godot Engine license notices."

# The engine carries its own COPYRIGHT.txt, so the notices always match the pinned version.
ENGINE_SCRIPT = '''extends SceneTree
func _initialize() -> void:
    var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
    if out == null:
        quit(1)
        return
    out.store_line("This game uses Godot Engine %%s, available under the following license:\\n" %% Engine.get_version_info().string)
    out.store_line(Engine.get_license_text().strip_edges())
    out.store_line("\\nSource code: https://github.com/godotengine/godot")
    out.store_line("\\n\\nTHIRD-PARTY COMPONENTS OF GODOT ENGINE")
    for component: Dictionary in Engine.get_copyright_info():
        out.store_line("\\n" + str(component["name"]))
        for part: Dictionary in component["parts"]:
            out.store_line("  Files: " + ", ".join(PackedStringArray(part["files"])))
            for owner: String in part["copyright"]:
                out.store_line("  Copyright (c) " + owner)
            out.store_line("  License: " + str(part["license"]))
    out.store_line("\\n\\nLICENSE TEXTS")
    var texts: Dictionary = Engine.get_license_info()
    for name: String in texts:
        out.store_line("\\n[License text: %%s]\\n" %% name)
        out.store_line(str(texts[name]).strip_edges())
    out.store_line("\\n%s")
    out.close()
    quit()
''' % END_MARKER


def project_notices(root):
    """Read the notices kept in the repository. A missing or empty one fails the build."""
    notices = {}
    for name, source in PROJECT_FILES.items():
        path = root / source
        data = path.read_bytes() if path.is_file() else b""
        if not data.strip():
            raise ValueError(f"Missing license notice: {source}")
        notices[name] = data
    return notices


def engine_notices(godot, command):
    """Ask the pinned engine for its license, its third-party components and their license texts."""
    # The engine runs in a temporary folder, so a relative path must be resolved first.
    engine = godot if Path(godot).name == godot else str(Path(godot).resolve())
    with tempfile.TemporaryDirectory(prefix="bglike-licenses-") as folder:
        temporary = Path(folder)
        script = temporary / "licenses.gd"
        script.write_text(ENGINE_SCRIPT, encoding="utf-8")
        output = temporary / ENGINE_FILE
        command([engine, "--headless", "--script", str(script), "--", str(output)], temporary)
        text = output.read_text(encoding="utf-8") if output.is_file() else ""
    if not text.endswith(END_MARKER + "\n"):
        raise ValueError("Incomplete Godot license notices")
    used = {
        name.strip()
        for line in text.splitlines() if line.startswith("  License: ")
        for part in line.removeprefix("  License: ").split(" and ")
        for name in part.split(" or ")
    }
    missing = sorted(name for name in used if f"\n[License text: {name}]\n" not in text)
    if not used or missing:
        raise ValueError(f"Godot license texts missing: {', '.join(missing) or 'all'}")
    return text.encode("utf-8")
