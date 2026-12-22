"""Keep Korean screen text behind tr() and in the POT template sources."""

from pathlib import Path
import subprocess
import tempfile
import unittest

from check_translation_strings import (check, scene_texts, stale_template, translated, translation_problems, unquote,
                                       untranslated)

ROOT = Path(__file__).resolve().parents[1]


class UntranslatedTests(unittest.TestCase):
    def test_direct_tr_arguments_pass(self):
        source = ('label.text = tr("턴 종료")\n'
                  'note = tr("피해 %d") % amount\n'
                  'name = TranslationServer.tr("공격")\n'
                  'line = tr_n("%d칸", "%d칸", count) % count\n')
        self.assertEqual(untranslated(source), [])

    def test_bare_or_nested_literals_fail(self):
        source = ('label.text = "턴 종료"\n'
                  'note = tr("%s 장판") % ["불"]\n'
                  'mode = tr("유리" if better else "불리")\n')
        self.assertEqual(untranslated(source), [(1, '"턴 종료"'), (2, '"불"'), (3, '"유리"'), (3, '"불리"')])

    def test_debug_messages_comments_and_marked_lines_pass(self):
        source = ('# 화면 밖 설명\n'
                  'assert(ok, "데이터가 비어 있습니다: %s"\n'
                  '\t% [path])\n'
                  'push_error("읽을 수 없음")\n'
                  'var id := "내부값"  # NO_TRANSLATE\n'
                  'var plain := "Space"\n')
        self.assertEqual(untranslated(source), [])

    def test_quotes_and_escapes_stay_inside_one_literal(self):
        source = ('a = tr("\\"가\\" (b)")\n'
                  "c = '나'\n"
                  'd = tr("""다 "e" 라""")\n')
        self.assertEqual(untranslated(source), [(2, "'나'")])

    def test_line_numbers_follow_multiline_strings(self):
        source = 'var a := """첫\n둘"""\nvar b := "셋"\n'
        self.assertEqual(untranslated(source), [(1, '"""첫\n둘"""'), (3, '"셋"')])


def write_locale(root, *msgids):
    entries = "".join(f'\nmsgid "{msgid}"\nmsgstr ""\n' for msgid in msgids)
    (root / "locale").mkdir()
    (root / "locale" / "messages.pot").write_text(f'msgid ""\nmsgstr ""\n{entries}', encoding="utf-8")
    (root / "locale" / "ko.po").write_text(f'msgid ""\nmsgstr ""\n{entries}', encoding="utf-8")


class TemplateTests(unittest.TestCase):
    def test_translated_returns_only_direct_arguments(self):
        source = 'a = tr("가")\nb = tr_n("%d칸", "%d칸들", n)\nc = "다"  # NO_TRANSLATE\n'
        self.assertEqual(translated(source), [(1, '"가"'), (2, '"%d칸"'), (2, '"%d칸들"')])

    def test_unquote_reads_escapes(self):
        self.assertEqual(unquote(r'"줄\n\"인용\" \\ \u00e9"'), '줄\n"인용" \\ é')
        self.assertEqual(unquote('"""a"b"""'), 'a"b')

    def test_scene_texts_skip_nodes_without_auto_translation(self):
        scene = ('[gd_scene format=3]\n\n[ext_resource path="x" id="1"]\n\n'
                 '[node name="Root" type="Control"]\n\n'
                 '[node name="Label" type="Label" parent="."]\ntext = "보임\\n둘"\ntooltip_text = "도움"\n\n'
                 '[node name="Legal" type="Label" parent="."]\nauto_translate_mode = 2\ntext = "원문"\n\n'
                 '[node name="Inner" type="Label" parent="Legal"]\ntext = "원문 안"\n\n'
                 '[node name="Plain" type="Label" parent="."]\ntext = "Space"\n')
        self.assertEqual(scene_texts(scene), [(8, '"보임\\n둘"'), (9, '"도움"')])

    def test_missing_msgid_and_ko_mismatch_fail(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write_locale(root, "가")
            (root / "a.gd").write_text('var a := tr("가")\nvar b := tr("새 문구")\n', encoding="utf-8")
            self.assertEqual(stale_template(root, ["a.gd"]), ['a.gd:2: locale/messages.pot에 없음: "새 문구"'])
            (root / "locale" / "ko.po").write_text('msgid ""\nmsgstr ""\n', encoding="utf-8")
            self.assertEqual(stale_template(root, ["a.gd"])[-1], "locale/ko.po: 항목이 locale/messages.pot과 다름")

    def test_item_text_missing_from_template_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write_locale(root, "가")
            data = root / "scenes" / "combat" / "item_data.json"
            data.parent.mkdir(parents=True)
            data.write_text('{"items": [{"id": "sword", "name": "가", "effect_description": "새 효과"}]}',
                            encoding="utf-8")
            self.assertEqual(stale_template(root, []),
                             ["scenes/combat/item_data.json: sword.effect_description: "
                              "locale/messages.pot에 없음: 새 효과"])


class OtherLanguageTests(unittest.TestCase):
    def problems(self, english, settings=""):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write_locale(root, "%s 피해 %d", "언어 (Language)")
            (root / "locale" / "en.po").write_text(f'msgid ""\nmsgstr ""\n{english}', encoding="utf-8")
            return translation_problems(root, settings)

    def test_matching_placeholders_pass(self):
        self.assertEqual(self.problems('\nmsgid "%s 피해 %d"\nmsgstr "%s takes %d"\n'
                                       '\nmsgid "언어 (Language)"\nmsgstr "Language (언어)"\n'), [])

    def test_reordered_placeholders_and_hangul_fail(self):
        language = '\nmsgid "언어 (Language)"\nmsgstr "Language"\n'
        self.assertEqual(self.problems('\nmsgid "%s 피해 %d"\nmsgstr "%d to %s"\n' + language),
                         ["locale/en.po: % 자리의 종류나 순서가 원문과 다름: %s 피해 %d"])
        self.assertEqual(self.problems('\nmsgid "%s 피해 %d"\nmsgstr "%s 피해 %d"\n' + language),
                         ["locale/en.po: 번역문에 한글이 있음: %s 피해 %d"])

    def test_bare_percent_in_a_format_string_fails(self):
        self.assertEqual(self.problems('\nmsgid "%s 피해 %d"\nmsgstr "%s takes %d, 50% done"\n'
                                       '\nmsgid "언어 (Language)"\nmsgstr "Language"\n'),
                         ["locale/en.po: % 자리의 종류나 순서가 원문과 다름: %s 피해 %d"])

    def test_empty_text_fails_only_for_a_language_on_offer(self):
        english = ('\nmsgid "%s 피해 %d"\nmsgstr ""\n'
                   '\nmsgid "언어 (Language)"\nmsgstr "Language"\n')
        self.assertEqual(self.problems(english), [])
        self.assertEqual(self.problems(english, 'locale/translations=PackedStringArray("res://locale/en.po")\n'),
                         ["locale/en.po: 번역 없음: %s 피해 %d"])

    def test_literal_percent_and_missing_plural(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            write_locale(root, "확률 50%")
            plural = '\nmsgid "%d칸"\nmsgid_plural "%d칸"\nmsgstr[0] "{}"\n'
            pot = root / "locale" / "messages.pot"
            pot.write_text(pot.read_text(encoding="utf-8") + plural.format(""), encoding="utf-8")
            (root / "locale" / "en.po").write_text(
                'msgid ""\nmsgstr ""\n"Plural-Forms: nplurals=2; plural=(n != 1);\\n"\n'
                '\nmsgid "확률 50%"\nmsgstr "50% chance"\n' + plural.format("%d tile"), encoding="utf-8")
            self.assertEqual(translation_problems(root, ""), ["locale/en.po: 복수형 개수가 nplurals와 다름: %d칸"])

    def test_missing_entry_fails(self):
        self.assertEqual(self.problems(""), ["locale/en.po: 항목이 locale/messages.pot과 다름"])


class RepositoryTests(unittest.TestCase):
    def test_unlisted_game_file_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            (root / "project.godot").write_text(
                'locale/translations_pot_files=PackedStringArray("res://listed.gd")\n', encoding="utf-8")
            (root / "listed.gd").write_text('var a := tr("가")\n', encoding="utf-8")
            write_locale(root, "가")
            (root / "new.tscn").write_text("[gd_scene]\n", encoding="utf-8")
            (root / "tests").mkdir()
            (root / "tests" / "case_test.gd").write_text('var a := "검사용"\n', encoding="utf-8")
            subprocess.run(["git", "add", "."], cwd=root, check=True)
            self.assertEqual(check(root), ["new.tscn: project.godot의 템플릿 생성 대상(translations_pot_files)에 없음"])

    def test_untracked_game_file_is_checked_before_staging(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            (root / "project.godot").write_text(
                'locale/translations_pot_files=PackedStringArray("res://listed.gd")\n', encoding="utf-8")
            (root / "listed.gd").write_text('var a := tr("가")\n', encoding="utf-8")
            write_locale(root, "가")
            subprocess.run(["git", "add", "project.godot", "listed.gd"], cwd=root, check=True)
            (root / "draft.gd").write_text('var b := "미번역"\n', encoding="utf-8")
            self.assertEqual(check(root), [
                "draft.gd: project.godot의 템플릿 생성 대상(translations_pot_files)에 없음",
                'draft.gd:1: "미번역"',
            ])

    def test_repository_screen_text_is_translatable(self):
        self.assertEqual(check(ROOT), [])


if __name__ == "__main__":
    unittest.main()
