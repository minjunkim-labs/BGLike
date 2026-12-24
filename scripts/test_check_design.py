"""Seam: check() of scripts/check_design.py, on small made-up projects and on this repository (DESIGN.md)."""

import tempfile
import unittest
from pathlib import Path

from check_design import check

ROOT = Path(__file__).resolve().parents[1]
DOCUMENT = """# 기준

## 색

| 이름 | 색 | 쓰는 곳 |
| --- | --- | --- |
| 강조 | `#E5A952` | 제목 |
| 바깥 | `#0D0F14` | 배경 |
| 밤하늘 | `0.72, 0.88, 1.26` | 곱함 |

## 글자

| 크기 | 쓰는 곳 |
| --- | --- |
| `12` | 글 |

| 글꼴 | 쓰는 곳 |
| --- | --- |
| `Galmuri11.ttf` | 글 |

## 읽기 기준

| `99` | 다른 절의 표는 읽지 않는다 |
"""
# Uses every row of DOCUMENT once.
GOOD = """const GOLD: Color = Color("e5a952")
const OUTER: Color = Color(Color("0D0F14"), 0.5)
const NIGHT: Color = Color(0.72, 0.88, 1.26)
const LETTERS: Font = preload("res://Galmuri11.ttf")
label.add_theme_font_size_override("font_size", 12)
"""


class DesignTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.write("DESIGN.md", DOCUMENT)
        self.write("scenes/good.gd", GOOD)

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def assert_one(self, start, *parts):
        problems = check(self.root)
        self.assertEqual(len(problems), 1, problems)
        self.assertTrue(problems[0].startswith(start), problems)
        for part in parts:
            self.assertIn(part, problems[0])

    def test_this_repository_matches_its_document(self):
        self.assertEqual(check(ROOT), [])

    def test_listed_values_pass(self):
        self.write("scenes/a.gd", 'var a := Color("#E5A952FF")\nvar b := "[color=#e5a952]x[/color]"\n'
                   'label.add_theme_font_size_override("font_size", 12)\n')
        self.write("scenes/a.tscn", "color = Color(0.05098039, 0.05882353, 0.07843137, 0.8)\n"
                   "theme_override_font_sizes/font_size = 12\n"
                   'path="res://scenes/ui/fonts/Galmuri11.ttf"\n')
        self.assertEqual(check(self.root), [])

    def test_values_without_a_hue_pass(self):
        self.write("scenes/a.gd", "var a := Color.WHITE\nvar b := Color(1, 1, 1, 0.5)\nvar c := Color(0.0, 0.0, 0.0, 0.0)\n"
                   "var d := Color(1.1, 1.1, 1.1) * Color(0.72, 0.88, 1.26)\nvar e := Color.TRANSPARENT\nvar f := Color(other, 0.5)\n")
        self.assertEqual(check(self.root), [])

    def test_comments_are_not_read_but_hashes_in_strings_are(self):
        self.write("scenes/a.gd", '# Color("123456")\nvar a := 1 # Color("123456")\n')
        self.assertEqual(check(self.root), [])
        self.write("scenes/a.gd", 'var a := "[color=#123456]x[/color]"\n')
        self.assert_one("scenes/a.gd:1", "#123456")

    def test_unlisted_colors_fail_in_every_form(self):
        for name, line in (("a.gd", 'var a := Color("123456")'), ("a.gd", "var a := Color('#123456ff')"),
                           ("a.gd", "var a := Color(.0706, 0.2039, 0.3373, ALPHA)"), ("a.gd", "var a := Color(0.0706,\n\t0.2039, 0.3373)"),
                           ("a.gd", 'var a := """x\n# [color=#123456]"""'.replace("\n", " ")), ("a.gd", 'var a := Color.html("#123456")'),
                           ("a.gd", "var a := Color(0.0706, 0.2039, 0.3373, 0.5)"),
                           ("a.tscn", "color = Color(0.0706, 0.2039, 0.3373, 1)"),
                           ("a.tres", "colors = PackedColorArray(1, 1, 1, 1, 0.0706, 0.2039, 0.3373, 1)")):
            with self.subTest(line=line):
                self.write("scenes/" + name, line + "\n")
                self.assert_one(f"scenes/{name}:1", "#123456")
                (self.root / "scenes" / name).unlink()

    def test_project_settings_and_frame_scripts_are_read(self):
        self.write("project.godot", "boot_splash/bg_color=Color(0.0706, 0.2039, 0.3373, 1)\n")
        self.assert_one("project.godot:1", "#123456")
        (self.root / "project.godot").unlink()
        self.write("scenes/ui/art/sources/draw_ui_frames.py", 'GOLD = rgb("#123456")\n')
        self.assert_one("scenes/ui/art/sources/draw_ui_frames.py:1", "#123456")

    def test_color_forms_that_cannot_be_compared_fail(self):
        for form in ("Color.RED", "Color8(18, 52, 86)", "Color.from_hsv(0.1, 0.2, 0.3)", 'Color("red")', 'Color("123")',
                     "Color(0x123456ff)", "Color(18 / 255.0, 0.2, 0.3)", "Color(1.1, 0.2, 0.3)", '"[color=red]x[/color]"',
                     '"[bgcolor=#123]x[/bgcolor]"'):
            with self.subTest(form=form):
                self.write("scenes/a.gd", f"var a := {form}\n")
                self.assert_one("scenes/a.gd:1", 'Color("rrggbb")')
        self.write("scenes/a.gd", 'var a: Color = "e5a952"\n')
        self.assert_one("scenes/a.gd:1", 'Color("rrggbb")')

    def test_colors_filled_in_at_runtime_pass(self):
        self.write("scenes/a.gd", 'var a := "[color=#%s]x[/color]" % GOLD.to_html(false)\nvar b := Color(GOLD, 0.5)\n'
                   "var c := Color.html_is_valid(text)\nvar d := Color(row[0], 0.5)\n"
                   'var e := PackedColorArray(\n\t[Color("e5a952")])\nvar f := PackedColorArray( colors )\n')
        self.assertEqual(check(self.root), [])

    def test_changing_the_document_or_the_code_alone_fails(self):
        self.write("DESIGN.md", DOCUMENT.replace("#E5A952", "#E5A953"))
        problems = check(self.root)
        self.assertEqual(len(problems), 2, problems)
        self.assertIn("scenes/good.gd:1: #E5A952", problems[0])
        self.assertIn("DESIGN.md:7: #E5A953: 쓰는 곳이 없음", problems[1])

    def test_unused_rows_of_every_table_fail(self):
        for row, extra in (("| 밤하늘 |", "| 물 | `0.1, 0.2, 1.3` | 곱함 |"), ("| `12` |", "| `10` | 글 |"), ("| `Galmuri11.ttf` |", "| `Other.png` | 글 |")):
            with self.subTest(row=extra):
                self.write("DESIGN.md", DOCUMENT.replace(row, extra + "\n" + row))
                self.assert_one("DESIGN.md:", extra.split("`")[1], "쓰는 곳이 없음")

    def test_a_color_is_listed_once(self):
        self.write("DESIGN.md", DOCUMENT.replace("| 바깥 |", "| 제목 | `#e5a952` | 제목 |\n| 바깥 |"))
        self.assert_one("DESIGN.md:8", "7번 줄")

    def test_unlisted_font_sizes_fail(self):
        for name, text in (("a.gd", 'label.add_theme_font_size_override("font_size", 99)\n'),
                           ("a.gd", 'const BIG: int = 99\nlabel.add_theme_font_size_override("font_size", BIG if wide else 12)\n'),
                           ("a.gd", 'const BIG := 99 # px\nlabel.add_theme_font_size_override(\n\t&"font_size", BIG)\n'),
                           ("a.gd", "label.label_settings.font_size = 99\n"), ("a.gd", 'var a := "[font_size=99]x[/font_size]"\n'),
                           ("a.gd", "draw_string(font, Vector2(1, 2), text, LEFT, -1, 99, GOLD)\n"),
                           ("a.gd", "layer.draw_string_outline(font, at, text, LEFT, -1, 99, 2, GOLD)\n"),
                           ("a.gd", "text.push_font_size(99)\n"), ("a.gd", "text.push_font(LETTERS, 99)\n"),
                           ("a.gd", 'theme.set_font_size("font_size", "Label", 99)\n'), ("a.gd", "draw_char(font, at, letter, 99)\n"),
                           ("a.gd", "label_settings.set_font_size(99)\n"), ("a.gd", "theme.set_default_font_size(99)\n"),
                           ("a.tscn", 'text = "[font_size=99]x[/font_size]"\n'),
                           ("a.tscn", "theme_override_font_sizes/font_size = 99\n"), ("a.tres", "default_font_size = 99\n"),
                           ("a.tres", "Window/font_sizes/title_font_size = 99\n")):
            with self.subTest(text=text):
                self.write("scenes/" + name, text)
                self.assert_one(f"scenes/{name}:", "글자 크기 99")
                (self.root / "scenes" / name).unlink()

    def test_numbers_that_are_not_the_size_pass(self):
        for value in ("12 if count > 9 else 12", "SIZES[0]", "base * 2", "OTHER"):
            with self.subTest(value=value):
                self.write("scenes/a.gd", f'label.add_theme_font_size_override("font_size", {value})\n')
                self.assertEqual(check(self.root), [])

    def test_unlisted_fonts_fail(self):
        self.write("scenes/a.gd", 'const F: Font = preload("res://Other-Bold.ttf")\n')
        self.assert_one("scenes/a.gd:1", "Other-Bold.ttf")
        self.write("scenes/a.gd", 'var f := load("res://Other.TTF")\n')
        self.assert_one("scenes/a.gd:1", "Other.TTF")
        self.write("scenes/a.gd", "var f := SystemFont.new()\n")
        self.assert_one("scenes/a.gd:1", "SystemFont")

    def test_other_design_documents_use_listed_or_palette_colors(self):
        self.write("scenes/combat/art/sources/palettes/master_palette.hex", "abcdef\n")
        self.write("docs/design/pixel-art.md", "그림 색 `#123456`\n")
        self.write("docs/design/a.md", "`#e5a952` `#ABCDEF` [x](https://example.com/1#123456) godot#126378\n")
        self.assertEqual(check(self.root), [])
        self.write("docs/design/a.md", "면 `#123456`\n")
        self.assert_one("docs/design/a.md:1", "#123456")

    def test_a_missing_table_fails(self):
        self.write("DESIGN.md", "# 빈 문서\n")
        problems = check(self.root)
        self.assertEqual([p for p in problems if "표를 찾지 못함" in p], [
            "DESIGN.md: 색 표를 찾지 못함", "DESIGN.md: 글자 크기 표를 찾지 못함", "DESIGN.md: 글꼴 표를 찾지 못함"])


if __name__ == "__main__":
    unittest.main()
