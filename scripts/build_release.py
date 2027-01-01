"""Build and verify Windows and macOS release exports for itch.io."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import time
from xml.parsers.expat import ExpatError
import zipfile

from license_notices import ENGINE_FILE, engine_notices, project_notices

LFS_POINTER_PREFIX = b"version https://git-lfs.github.com/spec/v1\n"

VERSION_RE = re.compile(
    r"v(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)(?:-(?:alpha|beta|rc)\.[1-9][0-9]*)?"
)


def validate_version(version):
    """Validate SemVer release version (vX.Y.Z or vX.Y.Z-alpha/beta/rc.N)."""
    if not isinstance(version, str) or not VERSION_RE.fullmatch(version):
        raise ValueError("Expected SemVer vX.Y.Z or vX.Y.Z-(alpha|beta|rc).N")
    return version


def with_project_version(text, version):
    """Return project.godot text whose [application] section sets config/version."""
    validate_version(version)
    newline = "\r\n" if "\r\n" in text else "\n"
    text = re.sub(r'^config/version=[^\r\n]*(?:\r?\n|$)', "", text, flags=re.MULTILINE)
    text, count = re.subn(
        r'^(config/name=[^\r\n]*)',
        lambda m: f'{m.group(1)}{newline}config/version="{version}"',
        text,
        count=1,
        flags=re.MULTILINE,
    )
    if not count:
        raise ValueError("project.godot has no application config/name")
    return text


def number_version(version):
    """Return X.Y.Z. Windows and macOS accept only numbers in the version of a program file."""
    return validate_version(version)[1:].partition("-")[0]


def with_preset_versions(text, version):
    """Return export_presets.cfg text whose Windows and macOS presets set the program file version.

    Godot falls back to 1.0.0 without a warning when these are empty and config/version is not numeric.
    """
    number = number_version(version)
    options = {
        "Windows Desktop": {"application/file_version": f"{number}.0", "application/product_version": f"{number}.0"},
        "macOS": {"application/short_version": number, "application/version": number},
    }
    newline = "\r\n" if "\r\n" in text else "\n"
    for name, values in options.items():
        preset = re.search(rf'^\[preset\.([0-9]+)\]\s+name="{re.escape(name)}"', text, flags=re.MULTILINE)
        header = f"[preset.{preset.group(1)}.options]" if preset else ""
        if not header or header not in text:
            raise ValueError(f"export_presets.cfg has no options for {name}")
        start = text.index(header) + len(header)
        following = re.search(r"^\[", text[start:], flags=re.MULTILINE)
        end = start + following.start() if following else len(text)
        keys = "|".join(re.escape(key) for key in values)
        section = re.sub(rf"^(?:{keys})=[^\r\n]*(?:\r?\n|$)", "", text[start:end], flags=re.MULTILINE)
        lines = "".join(f'{newline}{key}="{value}"' for key, value in values.items())
        text = text[:start] + lines + section + text[end:]
    return text


def command(argv, cwd):
    """Run a command and fail on non-zero exit or Godot error diagnostics."""
    result = subprocess.run(argv, cwd=cwd, capture_output=True, text=True, timeout=600, check=False)
    combined = result.stdout + result.stderr
    if result.returncode or re.search(r"(?:ERROR|SCRIPT ERROR):", combined):
        detail = combined.strip()[-500:]
        suffix = f": {detail}" if detail else ""
        raise ValueError(f"Command failed validation: {argv[0]}{suffix}")
    return result.stdout.strip()


def sha256_file(path):
    """Compute SHA-256 hex digest of a file."""
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _write_texts(root, texts):
    """Write every file even when one fails, so a failed restore does not leave the others changed."""
    failure = None
    for name, text in texts.items():
        try:
            with (root / name).open("w", encoding="utf-8", newline="") as handle:
                handle.write(text)
        except OSError as exc:
            failure = failure or exc
    if failure:
        raise failure


def _ship_windows_notices(win_dir, notices):
    """Put the license files next to the game, so every itch.io download has them."""
    folder = win_dir / "licenses"
    folder.mkdir()
    paths = []
    for name, data in notices.items():
        path = folder / name
        path.write_bytes(data)
        paths.append(path)
    return paths


def _ship_macos_notices(mac_zip, notices):
    """Add the license files beside BGLike.app. Files inside the app would break its ad-hoc signature."""
    with zipfile.ZipFile(mac_zip, "a") as archive:
        for name, data in notices.items():
            entry = zipfile.ZipInfo(f"licenses/{name}", time.localtime()[:6])
            entry.compress_type = zipfile.ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data)
    with zipfile.ZipFile(mac_zip) as archive:
        if archive.testzip() is not None:
            raise ValueError("macOS export zip is invalid after adding license notices")


def _verify_windows_export(win_dir, version):
    exe = win_dir / "BGLike.exe"
    pck = win_dir / "BGLike.pck"
    if not exe.is_file() or not exe.stat().st_size:
        raise ValueError("Windows export did not create a non-empty BGLike.exe")
    if not pck.is_file() or not pck.stat().st_size:
        raise ValueError("Windows export did not create a non-empty BGLike.pck")
    # Each version resource entry is a UTF-16 name, padding, and the value.
    data = exe.read_bytes()
    for key in ("FileVersion", "ProductVersion"):
        entry = (key + "\0").encode("utf-16-le") + b"(?:\0\0)?" + re.escape(f"{number_version(version)}.0\0".encode("utf-16-le"))
        if not re.search(entry, data):
            raise ValueError(f"Windows export has the wrong {key}")
    return [exe, pck]


def _verify_macos_export(mac_dir, version):
    mac_zip = mac_dir / "BGLike.zip"
    if not mac_zip.is_file() or not mac_zip.stat().st_size:
        raise ValueError("macOS export did not create a non-empty BGLike.zip")
    try:
        with zipfile.ZipFile(mac_zip) as archive:
            if archive.testzip() is not None or not archive.namelist():
                raise ValueError("macOS export zip is invalid or empty")
            info = plistlib.loads(archive.read("BGLike.app/Contents/Info.plist"))
    except zipfile.BadZipFile as exc:
        raise ValueError("macOS export zip is corrupt") from exc
    except (KeyError, ExpatError) as exc:
        raise ValueError("macOS export has no readable Info.plist") from exc
    if not isinstance(info, dict):
        raise ValueError("macOS export has no readable Info.plist")
    for key in ("CFBundleShortVersionString", "CFBundleVersion"):
        if info.get(key) != number_version(version):
            raise ValueError(f"macOS export has the wrong {key}: {info.get(key)}")
    return [mac_zip]


def build_release(root, output, version, godot):
    """Validate repository state, import assets, and export Windows and macOS release builds."""
    validate_version(version)
    if command(["git", "status", "--porcelain", "--untracked-files=all"], root):
        raise ValueError("Build checkout has uncommitted files")
    source_sha = command(["git", "rev-parse", "HEAD"], root)
    engine = command([godot, "--version"], root)
    if not engine.startswith("4.8.stable.official."):
        raise ValueError("Expected official Godot 4.8")
    lfs_files = command(["git", "lfs", "ls-files", "--long"], root)
    command(["git", "lfs", "fsck"], root)
    for name in command(["git", "ls-files"], root).splitlines():
        path = root / name
        if path.is_file():
            with path.open("rb") as handle:
                if handle.read(len(LFS_POINTER_PREFIX)) == LFS_POINTER_PREFIX:
                    raise ValueError("Unresolved LFS pointer")

    checksums_path = output / "SHA256SUMS"
    metadata_path = output / "metadata.json"
    win_dir = output / "windows"
    mac_dir = output / "mac"
    if (
        checksums_path.exists()
        or metadata_path.exists()
        or (win_dir.exists() and any(win_dir.iterdir()))
        or (mac_dir.exists() and any(mac_dir.iterdir()))
    ):
        raise ValueError("Release output already exists")
    notices = project_notices(root)
    notices[ENGINE_FILE] = engine_notices(godot, command)

    command([godot, "--headless", "--path", str(root), "--import"], root)

    win_dir.mkdir(parents=True, exist_ok=True)
    mac_dir.mkdir(parents=True, exist_ok=True)

    # The title screen shows the project version, and the program files carry the preset versions.
    # Restore both files so the checkout stays clean.
    originals = {}
    updates = {}
    for name, update in (("project.godot", with_project_version), ("export_presets.cfg", with_preset_versions)):
        with (root / name).open("r", encoding="utf-8", newline="") as handle:
            originals[name] = handle.read()
        updates[name] = update(originals[name], version)
    try:
        _write_texts(root, updates)
        command([godot, "--headless", "--path", str(root), "--export-release", "Windows Desktop", str(win_dir / "BGLike.exe")], root)
        command([godot, "--headless", "--path", str(root), "--export-release", "macOS", str(mac_dir / "BGLike.zip")], root)
    finally:
        _write_texts(root, originals)

    windows_files = _verify_windows_export(win_dir, version)
    mac_files = _verify_macos_export(mac_dir, version)
    windows_files += _ship_windows_notices(win_dir, notices)
    _ship_macos_notices(mac_files[0], notices)
    artifacts = windows_files + mac_files
    file_hashes = {path.relative_to(output).as_posix(): sha256_file(path) for path in artifacts}

    metadata = {
        "version": version,
        "source_sha": source_sha,
        "engine": engine,
        "presets": ["Windows Desktop", "macOS"],
        "preset_sha256": sha256_file(root / "export_presets.cfg"),
        "lfs_files": lfs_files.splitlines(),
        "lfs_fsck": "passed",
        "files": file_hashes,
    }
    metadata_path.write_text(json.dumps(metadata, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    checksums_path.write_text(
        "".join(f"{digest}  {rel}\n" for rel, digest in file_hashes.items()),
        encoding="utf-8",
    )
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--version", default=os.environ.get("RELEASE_VERSION", ""))
    parser.add_argument("--godot", default=os.environ.get("GODOT", ""))
    args = parser.parse_args()
    try:
        print(build_release(Path.cwd(), args.output, args.version, args.godot))
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        raise SystemExit(f"Release build failed: {exc}")
