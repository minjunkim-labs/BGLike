# 0001. 화면 텍스트는 gettext PO로 번역하고 한국어 원문을 msgid로 쓴다

- 상태: 채택 (2026-10-22)
- 구분: 개발 결정. 기획자가 나중에 바꿀 수 있다.
- 관련: [Issue #217](https://github.com/minjunkim-labs/BGLike/issues/217)

## 맥락

한국어만 출시하지만 화면 텍스트를 코드에서 분리해 다른 언어를 나중에 추가할 수 있어야 한다. 화면 문구는 약 220개이고 대부분 GDScript에 있다.

## 결정

[Godot 4.8 gettext 문서](https://docs.godotengine.org/en/4.8/tutorials/i18n/localization_using_gettext.html)의 PO 방식을 쓴다. 한국어 원문을 그대로 msgid로 쓴다.

- `locale/messages.pot`: Godot 편집기의 Template Generation(Project Settings > Localization)이 만든 템플릿이다. 대상은 `project.godot`의 `internationalization/locale/translations_pot_files`에 적은 게임 장면과 스크립트 전부와 `scenes/combat/item_data.json`의 아이템 `name`·`effect_description`이다.
- 템플릿은 `make translation-template`(`python3 -I scripts/generate_pot.py`)으로 만든다. Godot 4.8에도 템플릿 생성 명령줄 옵션이나 스크립트 API가 없다. 그래서 이 스크립트가 프로젝트를 임시 폴더에 복사하고, 그 복사본에서만 켜는 편집기 플러그인으로 Localization 탭의 생성기를 headless로 부른다. 같은 플러그인이 JSON 파서를 등록해 아이템 문구도 넣는다. 편집기 화면에서 직접 생성하면 아이템 문구가 빠지므로 쓰지 않는다.
- `locale/ko.po`: 템플릿에서 만든 한국어 메시지 파일이다. msgstr은 msgid와 같다. `internationalization/locale/translations`에 등록한다. 같은 스크립트가 msgmerge처럼 맞춘다. 있는 번역은 두고, 새 항목의 msgstr은 msgid로 채우고, 템플릿에 없는 항목은 지운다.
- `locale/en.po`: 영어 메시지 파일이다. `ko.po`와 함께 `internationalization/locale/translations`에 등록한다. 같은 스크립트가 맞춘다. 있는 번역은 두고, 새 항목의 msgstr은 비워 둔다. 한국어 문구를 더하거나 고치면 msgid가 바뀌어 그 번역이 비므로 같은 PR에서 영어를 채운다. 빈 항목이 있으면 검사가 실패한다. 말투와 용어는 [화면 문구 말투와 영어 용어](../design/text-style.md)를 따른다.
- 세 파일의 `#:` 위치에는 파일 경로만 남긴다. Godot이 붙이는 줄 번호는 같은 스크립트가 뺀다. 줄 번호는 코드를 고칠 때마다 바뀌어, 문구가 겹치지 않는 PR끼리도 충돌하기 때문이다.
- 스크립트의 화면 문자열은 `tr()`로 감싼다. 개수에 따라 말이 바뀌는 문장은 `tr_n()`을 쓴다. 형식 문자열은 `tr("...") % 값`으로 쓴다. 템플릿 생성기는 상수 문자열 인자만 읽기 때문이다.
- 정적 함수와 이름·설명 표는 인스턴스가 없으므로 `TranslationServer.tr()`을 쓴다. 템플릿 생성기는 `const` 초기값을 읽지 않는다. 그래서 화면 문자열이 든 표(`CombatActionRules.NAMES`·`EFFECTS`, `CombatLoot.STAT_NAMES`, `CombatUnitDefinitions`의 이름·소개, `TutorialContent`, `CombatSkillGuide`의 핵심 효과·경고·용어)는 `static var`로 두고 `LocalizedValue`로 감싼다. 언어가 바뀐 뒤 처음 읽을 때 새 언어로 다시 만든다. 정의의 수치는 언어와 무관하므로 이름·소개만 따로 둔다.
- 장면의 Control 문구(`text`, `tooltip_text`, 대화상자 제목·버튼)는 Godot가 자동 번역한다. 장면은 `auto_translate_mode` 기본값(상속)을 쓴다. 예외: 타이틀 `출처` 화면의 법적 고지 원문(SRD 5.1 표기, Godot 라이선스 전문)은 어느 언어에서도 원문 그대로 보이도록 `auto_translate_mode`를 끈다(#283).

### 언어 바꾸기 (#900)

- 고를 수 있는 언어는 `GameSettings.LANGUAGE_NAMES` 가운데 번역 파일이 등록된 언어다. 하나뿐이면 설정 화면이 언어 칸을 숨긴다. 그래서 번역이 덜 된 언어는 `internationalization/locale/translations`에 등록하지 않으면 플레이어에게 보이지 않는다.
- 처음 실행할 때는 OS 언어를 따른다. 그 번역이 없으면 영어, 영어도 없으면 한국어다. 고른 언어는 `settings.cfg`의 `language`에 남고 게임 저장과 무관하다.
- 언어는 타이틀의 설정에서만 바꾼다. 전투 화면과 지난 전투 로그는 이미 만든 문구라서 일시정지 메뉴에서는 칸을 끈다.
- 코드로 넣은 문구가 언어를 바꿀 때 떠 있으면 `NOTIFICATION_TRANSLATION_CHANGED`에서 다시 넣는다. 장면에 적은 문구는 Godot가 바꾼다.
- 회귀 검사와 캡처는 한국어 문구를 읽는다. 언어를 정하지 않은 headless 실행은 영어로 뜨므로 `scripts/check_godot.sh`와 `scripts/manual_qa.py`가 `--language ko`를 붙인다. Godot을 직접 불러 검사할 때도 붙인다.
- 게임 저장에는 번역한 문구를 넣지 않는다. 아이템·동작·유닛은 id로 저장하므로 한국어로 한 저장을 영어로 이어할 수 있다.

### 화면 문자열과 로그·디버그 전용 문자열

| 구분 | 기준 | 처리 |
| --- | --- | --- |
| 화면 | 라벨·버튼·툴팁·대화상자, 전투 기록 패널에 쌓이는 `logged`, 유닛 위 팝업 `feedback`, 사용 불가 이유처럼 플레이어에게 보이는 문자열 | `tr()`·`tr_n()` |
| 로그·디버그 전용 | `assert`·`push_error`·`push_warning`·`print` 계열 메시지. 데이터 오류를 개발자에게 알린다 | 감싸지 않음 |
| 검사 | `tests/`의 문자열 | 감싸지 않음 |

전투 기록(`logged`)은 화면 패널에 보이므로 화면 문자열이다.

### 검사

`scripts/check_translation_strings.py`가 다음을 실패로 처리한다. `scripts/test_translation_strings.py`가 이 검사를 실행하므로 `make check`와 CI policy의 Python 회귀 검사에 포함된다.

- `tests/` 밖의 GDScript에서 `tr()`·`tr_n()`의 직접 인자가 아닌 한글 문자열 리터럴. 위 디버그 호출 안의 문자열은 제외한다. 화면에 보이지 않는 한글 값이 꼭 필요하면 같은 줄에 Godot 규약인 `# NO_TRANSLATE`를 붙인다.
- 템플릿 생성 대상에 없는 게임 장면·스크립트.
- 템플릿이 코드보다 뒤처진 경우. 생성 대상 스크립트의 `tr()`·`tr_n()`·`TranslationServer.tr()` 직접 인자 중 한글 문자열과, 생성 대상 장면에서 자동 번역을 끄지 않은 노드의 한글 문자열 속성, `item_data.json`의 한글 아이템 `name`·`effect_description`이 `messages.pot`에 없으면 실패한다. `ko.po`의 항목이 `messages.pot`과 다르면 실패한다. 실패하면 `make translation-template`을 돌린다.
- 다른 언어 파일(`en.po`)의 항목이 `messages.pot`과 다르거나, 번역문의 `%` 자리 종류나 순서가 원문과 다르거나, 번역문에 한글이 있는 경우. 언어 칸의 이름 `언어 (Language)`만 한글을 함께 쓴다.
- `internationalization/locale/translations`에 등록한 언어에 빈 번역이 있는 경우. 등록하기 전에는 빈 번역을 허용한다.

## 한계와 후속

- 검사는 한글이 든 리터럴만 찾는다. `"HP %d/%d"`처럼 영문만 있는 화면 문자열은 리뷰로 확인한다.
- 예외: 이름 뒤 주격 조사 이/가는 화면에 보이지만 한국어 문법 규칙이라 `CombatUnit.with_subject_particle`이 `# NO_TRANSLATE`로 붙인다. 해당 msgid에는 조사를 넣지 않는다([#415](https://github.com/minjunkim-labs/BGLike/issues/415)). 한국어가 아닌 화면에서는 이름만 돌려준다.
- GDScript의 `%` 형식은 값의 순서를 바꿀 수 없다. 번역문은 `%s`·`%d`를 원문과 같은 순서로 쓴다.
- 최신 검사는 Godot 없이 Python으로 돈다. `make check`의 Python 검사와 CI policy에 들어가고, 실제 생성은 개발자가 돌린다. 생성까지 CI에서 비교하면 Godot 편집기를 한 번 더 띄워야 하기 때문이다. 그래서 검사는 빠진 문구만 본다. 코드에서 지운 문구가 템플릿에 남거나 `#:` 위치가 낡은 것은 막지 않는다. 화면에는 영향이 없고 다음 생성 때 정리된다.
- 최신 검사는 한글이 든 문자열만 본다. 장면은 문자열 속성 전부를 보지만 Godot 생성기의 속성 제외 규칙은 따라 하지 않는다.
- 생성 스크립트는 Godot 내부의 Localization 탭 구성(`LocalizationEditor::_template_generate`에 연결된 파일 대화상자)에 기댄다. Godot 판을 올려 생성기를 찾지 못하면 스크립트가 실패하므로 그때 스크립트를 고친다.

## 대안

- CSV와 문자열 키: 약 220개 키를 손으로 관리해야 하고 코드에서 원문을 읽기 어렵다. 택하지 않았다.
- 영어 msgid: 지금 출시 언어가 한국어뿐이라 원문을 두 번 관리하게 된다. 택하지 않았다.
