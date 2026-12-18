"""ko.po follows messages.pot the way msgmerge would (docs/adr/0001)."""

import unittest

from generate_pot import merge

POT = """# LANGUAGE translation for BGLike for the following files:
# res://a.gd
#
# FIRST AUTHOR <EMAIL@ADDRESS>, YEAR.
#
#, fuzzy
msgid ""
msgstr ""
"Project-Id-Version: BGLike\\n"

#: a.gd:1
msgid "유지"
msgstr ""

#: a.gd:2
msgid ""
"새\\n"
"문구"
msgstr ""

#: a.gd:3
msgid "%d칸"
msgid_plural "%d칸들"
msgstr[0] ""
msgstr[1] ""
"""
PO = """# LANGUAGE translation for BGLike for the following files:
# res://old.gd
#
# Automatically generated, 2026.
#
msgid ""
msgstr ""
"Language: ko\\n"

#: old.gd:9
msgid "유지"
msgstr "번역 유지"

#: old.gd:10
msgid "사라짐"
msgstr "사라짐"
"""


class MergeTests(unittest.TestCase):
    def test_keeps_translations_adds_source_text_and_drops_obsolete(self):
        self.assertEqual(merge(POT, PO), """# LANGUAGE translation for BGLike for the following files:
# res://a.gd
#
# Automatically generated, 2026.
#
msgid ""
msgstr ""
"Language: ko\\n"

#: a.gd:1
msgid "유지"
msgstr "번역 유지"

#: a.gd:2
msgid ""
"새\\n"
"문구"
msgstr ""
"새\\n"
"문구"

#: a.gd:3
msgid "%d칸"
msgid_plural "%d칸들"
msgstr[0] "%d칸"
""")

    def test_merging_twice_changes_nothing(self):
        once = merge(POT, PO)
        self.assertEqual(merge(POT, once), once)


if __name__ == "__main__":
    unittest.main()
