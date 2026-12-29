"""Builds must carry the license files the font, the sounds and the engine ask for."""
from pathlib import Path
import tempfile
import unittest

from license_notices import END_MARKER, engine_notices, project_notices

ROOT = Path(__file__).resolve().parents[1]


class ProjectNoticesTests(unittest.TestCase):
    def test_repository_files_hold_the_required_texts(self):
        notices = {name: data.decode("utf-8") for name, data in project_notices(ROOT).items()}
        for name, phrases in {
            "COPYRIGHT.md": ["All rights reserved"],
            "THIRD_PARTY_NOTICES.md": ["System Reference Document 5.1", "Galmuri11", "Pretendard", "GODOT_LICENSES.txt"],
            "LICENSE-Galmuri.txt": ["Lee Minseo", "SIL OPEN FONT LICENSE Version 1.1", "PERMISSION & CONDITIONS"],
            "LICENSE-Pretendard.txt": ["Kil Hyung-jin", "SIL OPEN FONT LICENSE Version 1.1", "PERMISSION & CONDITIONS"],
            "kenney_license.txt": ["Kenney", "CC0"],
        }.items():
            for phrase in phrases:
                with self.subTest(name=name, phrase=phrase):
                    self.assertIn(phrase, notices[name])

    def test_missing_or_empty_file_is_rejected(self):
        for name, content in [(name, content) for name in ("Galmuri", "Pretendard") for content in (None, b"", b" \n")]:
            with self.subTest(name=name, content=content), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                for source in ["COPYRIGHT.md", "THIRD_PARTY_NOTICES.md", "scenes/combat/audio/kenney_license.txt"]:
                    (root / source).parent.mkdir(parents=True, exist_ok=True)
                    (root / source).write_text("text", encoding="utf-8")
                fonts = root / "scenes/ui/fonts"
                fonts.mkdir(parents=True)
                for font in ("Galmuri", "Pretendard"):
                    (fonts / f"LICENSE-{font}.txt").write_text("text", encoding="utf-8")
                if content is None:
                    (fonts / f"LICENSE-{name}.txt").unlink()
                else:
                    (fonts / f"LICENSE-{name}.txt").write_bytes(content)
                with self.assertRaisesRegex(ValueError, f"LICENSE-{name}"):
                    project_notices(root)


class EngineNoticesTests(unittest.TestCase):
    def notices(self, text):
        def engine(argv, _cwd):
            if text is not None:
                Path(argv[-1]).write_text(text, encoding="utf-8")
            return ""
        return engine_notices("godot", engine)

    def test_complete_output_is_kept(self):
        text = ("FreeType\n  License: FTL\nBrotli\n  License: Expat and Zlib\n  License: Unlicense or Expat\n"
                "\n[License text: FTL]\n\na\n\n[License text: Expat]\n\nb\n\n[License text: Zlib]\n\nc\n"
                f"\n[License text: Unlicense]\n\nd\n\n{END_MARKER}\n")
        self.assertEqual(self.notices(text), text.encode("utf-8"))

    def test_relative_engine_path_is_resolved_before_changing_folder(self):
        for godot, expected in [("godot", "godot"), ("./bin/godot", str(Path("bin/godot").resolve()))]:
            used = []

            def engine(argv, _cwd):
                used.append(argv[0])
                return ""
            with self.subTest(godot=godot), self.assertRaisesRegex(ValueError, "Incomplete"):
                engine_notices(godot, engine)
            self.assertEqual(used, [expected])

    def test_missing_truncated_or_incomplete_output_is_rejected(self):
        component = "Brotli\n  License: Expat and Zlib\n"
        for text, message in [
            (None, "Incomplete"),
            (component, "Incomplete"),
            (f"no components\n{END_MARKER}\n", "missing: all"),
            (f"{component}\n[License text: Expat]\n\nb\n{END_MARKER}\n", "missing: Zlib"),
        ]:
            with self.subTest(text=text), self.assertRaisesRegex(ValueError, message):
                self.notices(text)


if __name__ == "__main__":
    unittest.main()
