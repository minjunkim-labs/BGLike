import hashlib
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from build_release import build_release, command, validate_version, with_preset_versions, with_project_version
from license_notices import END_MARKER


PRESETS = (
    '[preset.0]\n\nname="Windows Desktop"\n\n[preset.0.options]\n\napplication/icon="res://icon.ico"\n\n'
    '[preset.1]\n\nname="macOS"\n\n[preset.1.options]\n\napplication/bundle_identifier="game.dice.tactics"\n'
)


def windows_exe(file_version, product_version):
    """Return bytes laid out like the version resource that Godot writes into BGLike.exe."""
    entries = b"".join((key + "\0").encode("utf-16-le") + padding + (version + "\0").encode("utf-16-le")
                       for key, padding, version in (("FileVersion", b"\0\0", file_version), ("ProductVersion", b"", product_version)))
    return b"MZ-windows-exe" + entries


class BuildReleaseValidationTests(unittest.TestCase):
    def test_validate_version_accepts_semver_and_prereleases(self):
        for valid in ["v0.1.0", "v1.2.3", "v0.1.0-alpha.1", "v0.1.0-beta.2", "v0.1.0-rc.1"]:
            with self.subTest(version=valid):
                self.assertEqual(validate_version(valid), valid)

    def test_validate_version_rejects_invalid_strings(self):
        for invalid in ["", "0.1.0", "v01.0.0", "v0.1.0-alpha.0", "v0.1.0-foo.1", "v0.1", "v0.1.0+build"]:
            with self.subTest(version=invalid), self.assertRaises(ValueError):
                validate_version(invalid)

    def test_with_project_version_sets_one_version_line(self):
        text = '[application]\n\nconfig/name="BGLike"\nconfig/version="old"\nrun/main_scene="x"\n'
        self.assertEqual(
            with_project_version(text, "v0.1.0"),
            '[application]\n\nconfig/name="BGLike"\nconfig/version="v0.1.0"\nrun/main_scene="x"\n',
        )
        crlf = '[application]\r\n\r\nconfig/name="BGLike"\r\nconfig/version="old"\r\nrun/main_scene="x"\r\n'
        self.assertEqual(
            with_project_version(crlf, "v0.1.0"),
            '[application]\r\n\r\nconfig/name="BGLike"\r\nconfig/version="v0.1.0"\r\nrun/main_scene="x"\r\n',
        )
        with self.assertRaises(ValueError):
            with_project_version("[application]\n", "v0.1.0")
        with self.assertRaises(ValueError):
            with_project_version(text, 'v0.1.0"\nbad=1')

    def test_with_preset_versions_sets_numeric_versions_in_each_preset(self):
        windows = 'application/file_version="0.1.0.0"\napplication/product_version="0.1.0.0"\n'
        macos = 'application/short_version="0.1.0"\napplication/version="0.1.0"\n'
        expected = PRESETS.replace("[preset.0.options]\n", "[preset.0.options]\n" + windows).replace(
            "[preset.1.options]\n", "[preset.1.options]\n" + macos)
        for version in ["v0.1.0", "v0.1.0-rc.1"]:
            with self.subTest(version=version):
                self.assertEqual(with_preset_versions(PRESETS, version), expected)
        # A version already in the file is replaced, not repeated, and CRLF stays CRLF.
        self.assertEqual(with_preset_versions(with_preset_versions(PRESETS, "v9.9.9"), "v0.1.0"), expected)
        crlf = PRESETS.replace("\n", "\r\n")
        self.assertEqual(with_preset_versions(crlf, "v0.1.0"), expected.replace("\n", "\r\n"))
        for broken in ["", PRESETS.replace("[preset.1.options]", "[other]"), PRESETS.replace('name="macOS"', 'name="Mac"')]:
            with self.subTest(broken=broken), self.assertRaisesRegex(ValueError, "no options for"):
                with_preset_versions(broken, "v0.1.0")

    def test_command_rejects_failure_and_godot_errors(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for code in ["raise SystemExit(1)", "print('ERROR: export failed')", "print('SCRIPT ERROR: bad')"]:
                with self.subTest(code=code), self.assertRaises(ValueError):
                    command(["python3", "-c", code], root)
            self.assertEqual(command(["python3", "-c", "print('ok')"], root), "ok")

    def test_real_git_checkout_rejects_dirty_tree_before_export(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            subprocess.run(["git", "init", "--quiet", str(root)], check=True)
            (root / "main.tscn").write_text('[gd_scene format=3]\n[node name="Main" type="Node"]\n', encoding="utf-8")
            subprocess.run(["git", "add", "."], cwd=root, check=True)
            subprocess.run(
                ["git", "-c", "user.name=fixture", "-c", "user.email=fixture@example.invalid",
                 "commit", "--quiet", "-m", "fixture"],
                cwd=root, check=True,
            )
            (root / "extra.txt").write_text("untracked", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "uncommitted"):
                build_release(root, root / "output", "v0.1.0", "must-not-run")


class BuildReleaseIntegrationTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name) / "source"
        self.output = Path(temporary.name) / "output"
        self.version = "v0.1.0"
        self.source_sha = "a" * 40
        self.engine = "4.8.stable.official.test"
        self.lfs_files = "c" * 64 + " * scenes/combat/audio/hit_wood.ogg"
        self.exe_bytes = windows_exe("0.1.0.0", "0.1.0.0")
        self.mac_info = plistlib.dumps({"CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "0.1.0"})
        self.pck_bytes = b"GDPC-windows-pck"
        self.mac_zip_valid = True
        self.files = {
            "export_presets.cfg": PRESETS.encode("utf-8"),
            "scenes/combat/item_data.json": b'{"items": []}\n',
            "project.godot": b'[application]\n\nconfig/name="BGLike"\n',
            "COPYRIGHT.md": b"copyright",
            "THIRD_PARTY_NOTICES.md": b"notices",
            "scenes/combat/audio/kenney_license.txt": b"CC0",
            "scenes/ui/fonts/LICENSE-Galmuri.txt": b"OFL",
        }
        self.engine_licenses = f"FreeType\n  License: FTL\n\n[License text: FTL]\n\ntext\n\n{END_MARKER}\n"
        self.licenses = {
            "COPYRIGHT.md": b"copyright",
            "THIRD_PARTY_NOTICES.md": b"notices",
            "LICENSE-Galmuri.txt": b"OFL",
            "kenney_license.txt": b"CC0",
            "GODOT_LICENSES.txt": self.engine_licenses.encode("utf-8"),
        }
        self.exported_projects = []
        self.exported_presets = []
        for name, data in self.files.items():
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)

    def fake_command(self, argv, cwd):
        responses = {
            ("git", "rev-parse", "HEAD"): self.source_sha,
            ("git", "status", "--porcelain", "--untracked-files=all"): "",
            ("godot", "--version"): self.engine,
            ("git", "lfs", "ls-files", "--long"): self.lfs_files,
            ("git", "lfs", "fsck"): "",
            ("git", "ls-files"): "\n".join(self.files),
            ("godot", "--headless", "--path", str(self.root), "--import"): "",
        }
        if tuple(argv) in responses:
            return responses[tuple(argv)]
        if "--script" in argv:
            self.assertNotEqual(cwd, self.root)
            Path(argv[-1]).write_text(self.engine_licenses, encoding="utf-8")
            return ""
        if "--export-release" in argv:
            self.exported_projects.append((self.root / "project.godot").read_text(encoding="utf-8"))
            self.exported_presets.append((self.root / "export_presets.cfg").read_text(encoding="utf-8"))
            preset = argv[argv.index("--export-release") + 1]
            target = Path(argv[-1])
            target.parent.mkdir(parents=True, exist_ok=True)
            if preset == "Windows Desktop":
                if self.exe_bytes is not None:
                    target.write_bytes(self.exe_bytes)
                if self.pck_bytes is not None:
                    target.with_suffix(".pck").write_bytes(self.pck_bytes)
                return ""
            if preset == "macOS":
                if self.mac_zip_valid is True:
                    with zipfile.ZipFile(target, "w") as archive:
                        archive.writestr("BGLike.app/Contents/Info.plist", self.mac_info)
                elif self.mac_zip_valid == "empty":
                    target.write_bytes(b"")
                elif self.mac_zip_valid == "corrupt":
                    target.write_bytes(b"not-a-zip")
                return ""
        self.fail(f"Unexpected command: {argv}")

    def test_release_build_round_trip(self):
        with patch("build_release.command", side_effect=self.fake_command):
            result = build_release(self.root, self.output, self.version, "godot")

        self.assertEqual(len(self.exported_projects), 2)
        for project in self.exported_projects:
            self.assertIn(f'config/version="{self.version}"', project)
        self.assertEqual(self.exported_presets, [with_preset_versions(PRESETS, self.version)] * 2)
        for name in ["project.godot", "export_presets.cfg"]:
            self.assertEqual((self.root / name).read_bytes(), self.files[name])

        exe = self.output / "windows" / "BGLike.exe"
        pck = self.output / "windows" / "BGLike.pck"
        mac_zip = self.output / "mac" / "BGLike.zip"
        checksums = self.output / "SHA256SUMS"
        metadata_path = self.output / "metadata.json"

        self.assertEqual(result, self.output)
        self.assertEqual(exe.read_bytes(), self.exe_bytes)
        self.assertEqual(pck.read_bytes(), self.pck_bytes)
        self.assertTrue(mac_zip.is_file())
        with zipfile.ZipFile(mac_zip) as archive:
            self.assertIsNone(archive.testzip())
            self.assertCountEqual(archive.namelist(), [
                "BGLike.app/Contents/Info.plist", *(f"licenses/{name}" for name in self.licenses)])
            for name, data in self.licenses.items():
                self.assertEqual(archive.read(f"licenses/{name}"), data)
                self.assertEqual(archive.getinfo(f"licenses/{name}").external_attr >> 16, 0o100644)
        windows_licenses = self.output / "windows" / "licenses"
        self.assertEqual({path.name: path.read_bytes() for path in windows_licenses.iterdir()}, self.licenses)

        expected_files = {
            "windows/BGLike.exe": hashlib.sha256(self.exe_bytes).hexdigest(),
            "windows/BGLike.pck": hashlib.sha256(self.pck_bytes).hexdigest(),
            **{f"windows/licenses/{name}": hashlib.sha256(data).hexdigest() for name, data in self.licenses.items()},
            "mac/BGLike.zip": hashlib.sha256(mac_zip.read_bytes()).hexdigest(),
        }
        metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
        self.assertEqual(metadata["version"], self.version)
        self.assertEqual(metadata["source_sha"], self.source_sha)
        self.assertEqual(metadata["engine"], self.engine)
        self.assertEqual(metadata["presets"], ["Windows Desktop", "macOS"])
        self.assertEqual(metadata["lfs_fsck"], "passed")
        self.assertEqual(metadata["files"], expected_files)

        expected_sums = "".join(f"{digest}  {name}\n" for name, digest in expected_files.items())
        self.assertEqual(checksums.read_text(encoding="utf-8"), expected_sums)

    def test_rejects_missing_or_empty_windows_export(self):
        for exe, pck in [(None, b"pck"), (b"", b"pck"), (b"exe", None), (b"exe", b"")]:
            shutil.rmtree(self.output, ignore_errors=True)
            with self.subTest(exe=exe, pck=pck), patch("build_release.command", side_effect=self.fake_command):
                self.exe_bytes = exe
                self.pck_bytes = pck
                with self.assertRaises(ValueError):
                    build_release(self.root, self.output, self.version, "godot")
                self.assertFalse((self.output / "SHA256SUMS").exists())

    def test_rejects_program_files_with_the_wrong_version(self):
        right_exe, right_mac = self.exe_bytes, self.mac_info
        for exe, mac, message in [
            (windows_exe("1.0.0.0", "0.1.0.0"), right_mac, "wrong FileVersion"),
            (windows_exe("0.1.0.0", "1.0.0.0"), right_mac, "wrong ProductVersion"),
            (right_exe, plistlib.dumps({"CFBundleShortVersionString": "1.0.0", "CFBundleVersion": "0.1.0"}),
             "wrong CFBundleShortVersionString"),
            (right_exe, plistlib.dumps({"CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "1.0.0"}),
             "wrong CFBundleVersion"),
            (right_exe, b"<plist>", "Info.plist"),
            (right_exe, b"<plist/>", "Info.plist"),
        ]:
            shutil.rmtree(self.output, ignore_errors=True)
            with self.subTest(message=message, mac=mac), patch("build_release.command", side_effect=self.fake_command):
                self.exe_bytes, self.mac_info = exe, mac
                with self.assertRaisesRegex(ValueError, message):
                    build_release(self.root, self.output, self.version, "godot")
                self.assertFalse((self.output / "SHA256SUMS").exists())

    def test_failed_restore_still_restores_the_other_file(self):
        def break_project(argv, cwd):
            if "--export-release" in argv:
                (self.root / "project.godot").unlink()
                (self.root / "project.godot").mkdir()
                raise ValueError("export failed")
            return self.fake_command(argv, cwd)

        with patch("build_release.command", side_effect=break_project), self.assertRaises(OSError):
            build_release(self.root, self.output, self.version, "godot")
        self.assertEqual((self.root / "export_presets.cfg").read_bytes(), self.files["export_presets.cfg"])

    def test_rejects_missing_or_invalid_macos_export(self):
        for state in [False, "empty", "corrupt"]:
            shutil.rmtree(self.output, ignore_errors=True)
            with self.subTest(state=state), patch("build_release.command", side_effect=self.fake_command):
                self.mac_zip_valid = state
                with self.assertRaises(ValueError):
                    build_release(self.root, self.output, self.version, "godot")
                self.assertFalse((self.output / "SHA256SUMS").exists())

    def test_missing_license_notices_stop_the_build_before_export(self):
        font_license = self.root / "scenes/ui/fonts/LICENSE-Galmuri.txt"
        for case in ["font", "engine"]:
            with self.subTest(case=case), patch("build_release.command", side_effect=self.fake_command):
                font_license.write_bytes(b"" if case == "font" else b"OFL")
                self.engine_licenses = "" if case == "engine" else self.engine_licenses
                with self.assertRaisesRegex(ValueError, "license notice"):
                    build_release(self.root, self.output, self.version, "godot")
                self.assertEqual(self.exported_projects, [])
                self.assertFalse(self.output.exists())

    def test_rejects_wrong_godot_version(self):
        self.engine = "4.6.0.stable.official.old"
        with patch("build_release.command", side_effect=self.fake_command):
            with self.assertRaisesRegex(ValueError, "4.8"):
                build_release(self.root, self.output, self.version, "godot")

    def test_restores_project_godot_bytes_when_export_fails(self):
        crlf_project = b'[application]\r\n\r\nconfig/name="BGLike"\r\n'
        self.files["project.godot"] = crlf_project
        (self.root / "project.godot").write_bytes(crlf_project)

        def fail_on_export(argv, cwd):
            if "--export-release" in argv:
                self.exported_projects.append((self.root / "project.godot").read_bytes())
                raise ValueError("export failed")
            return self.fake_command(argv, cwd)

        with patch("build_release.command", side_effect=fail_on_export):
            with self.assertRaisesRegex(ValueError, "export failed"):
                build_release(self.root, self.output, self.version, "godot")

        self.assertEqual(
            self.exported_projects,
            [b'[application]\r\n\r\nconfig/name="BGLike"\r\nconfig/version="v0.1.0"\r\n'],
        )
        self.assertEqual((self.root / "project.godot").read_bytes(), crlf_project)
        self.assertEqual((self.root / "export_presets.cfg").read_bytes(), self.files["export_presets.cfg"])

    def test_rejects_unresolved_lfs_pointer(self):
        self.files["assets/sprite.png"] = b"version https://git-lfs.github.com/spec/v1\noid sha256:1234\nsize 10\n"
        (self.root / "assets").mkdir(parents=True, exist_ok=True)
        (self.root / "assets" / "sprite.png").write_bytes(self.files["assets/sprite.png"])
        with patch("build_release.command", side_effect=self.fake_command):
            with self.assertRaisesRegex(ValueError, "LFS"):
                build_release(self.root, self.output, self.version, "godot")


if __name__ == "__main__":
    unittest.main()
