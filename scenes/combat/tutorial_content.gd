class_name TutorialContent
extends RefCounted
## 첫 전투 따라 하기 안내의 순서·문구·조건 값(#1095).
## 기획이 문구나 순서를 바꾸면 이 파일만 고치고 `make translation-template`을 돌린다.

## 단계와 안내의 이름. 설정 파일에 "본 것"으로 남으므로 바꾸면 이미 본 사람에게도 다시 나온다.
const MOVE: String = "move"
const ATTACK: String = "attack"
const SKILL: String = "skill"
const END_TURN: String = "end_turn"
const SECOND_ALLY: String = "second_ally"

## 1-1에서 차례로 보일 단계.
const STEPS: Array[String] = [MOVE, ATTACK, SKILL, END_TURN]
## 이 라운드까지만 단계를 보인다. 못 끝낸 단계는 다음에 1-1을 할 때 다시 보인다.
const LAST_ROUND: int = 3
## 공격 연습 상대로 먼저 고르는 오브젝트. 없거나 닿지 않으면 칠 수 있는 적을 고른다.
const PRACTICE_PROP: String = "crate"
## 직업마다 스킬 단계에서 밝힐 동작. 적이 가까이 없어도 쓸 수 있는 보조 행동이다.
const PRACTICE_SKILLS: Dictionary[CombatUnit.Kind, String] = {
	CombatUnit.Kind.WARRIOR: "holy_veil",
	CombatUnit.Kind.ARCHER: "aegisal",
	CombatUnit.Kind.MAGE: "stone_armor",
}
## 한 턴에 하나만 보이는 한 줄 안내를 고르는 순서. 앞의 것이 먼저다.
const HINT_ORDER: Array[String] = [SECOND_ALLY]

static var STEP_TITLES: Dictionary[String, String] = {
	MOVE: TranslationServer.tr("이동"),
	ATTACK: TranslationServer.tr("공격"),
	SKILL: TranslationServer.tr("스킬"),
	END_TURN: TranslationServer.tr("턴 종료"),
}
static var SKIP: String = TranslationServer.tr("건너뛰기")

## 단계 문구. first는 처음, again은 미리보기가 뜬 뒤다.
static var MOVE_FIRST: String = TranslationServer.tr("밝은 칸을 우클릭합니다.")
## 권할 칸이 모두 화면 밖이거나 가렸을 때(화면을 크게 확대하거나 옮긴 때). 파란 칸은 갈 수 있는 칸 표시다.
static var MOVE_ANYWHERE: String = TranslationServer.tr("파란 칸을 우클릭합니다.")
static var MOVE_AGAIN: String = TranslationServer.tr("한 번 더 우클릭하면 이동합니다.")
static var CRATE_FIRST: String = TranslationServer.tr("나무 상자를 좌클릭합니다.")
static var ENEMY_FIRST: String = TranslationServer.tr("밝은 적을 좌클릭합니다.")
static var ATTACK_AGAIN: String = TranslationServer.tr("한 번 더 좌클릭하면 공격합니다.")
static var SKILL_FIRST: String = TranslationServer.tr("밝은 버튼을 누릅니다.")
static var SKILL_AGAIN: String = TranslationServer.tr("한 번 더 누르면 씁니다.")
## 자신을 눌러 쓰는 스킬(돌갑옷)의 문구. %s는 유닛 이름이다.
static var SKILL_ON_SELF: String = TranslationServer.tr("%s 자신을 좌클릭합니다.")
static var SKILL_ON_SELF_AGAIN: String = TranslationServer.tr("한 번 더 좌클릭하면 씁니다.")
static var END_TURN_TEXT: String = TranslationServer.tr("할 일을 마쳤으면 턴을 끝냅니다.")

## 한 줄 안내. SECOND_ALLY의 %s는 유닛 이름이다.
static var HINTS: Dictionary[String, String] = {
	SECOND_ALLY: TranslationServer.tr("이번에는 %s 차례입니다. 같은 방법으로 움직입니다."),
}
