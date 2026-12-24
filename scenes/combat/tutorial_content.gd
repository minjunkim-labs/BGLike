class_name TutorialContent
extends RefCounted
## 첫 전투 따라 하기 안내와 처음 만날 때 한 줄 안내의 순서·문구·조건 값(#1095).
## 기획이 문구나 순서를 바꾸면 이 파일만 고치고 `make translation-template`을 돌린다.

## 단계와 안내의 이름. 설정 파일에 "본 것"으로 남으므로 바꾸면 이미 본 사람에게도 다시 나온다.
const GOAL: String = "goal"
const MOVE: String = "move"
const ATTACK: String = "attack"
const SKILL: String = "skill"
const END_TURN: String = "end_turn"
const SECOND_ALLY: String = "second_ally"
const SKILL_INFO: String = "skill_info"
const THREAT: String = "threat"
const ROLL_MODE: String = "roll_mode"
const REACTION: String = "reaction"
const OPPORTUNITY: String = "opportunity"
const PREPARATION: String = "preparation"

## 1-1에서 차례로 보일 단계. 목표는 `전투 시작`을 누르기 전에, 나머지는 첫 아군의 턴에 나온다.
const STEPS: Array[String] = [GOAL, MOVE, ATTACK, SKILL, END_TURN]
## 이 라운드까지만 단계를 보인다. 못 끝낸 단계는 다음에 1-1을 할 때 다시 보인다.
const LAST_ROUND: int = 3
## 닿는 적이 없을 때 대신 칠 공격 연습 상대. 첫 판용 배치에는 닿는 거미가 있어 쓰지 않는다.
const PRACTICE_PROP: String = "crate"
## 직업마다 스킬 단계에서 밝힐 동작. 적이 가까이 없어도 쓸 수 있는 보조 행동이다.
const PRACTICE_SKILLS: Dictionary[CombatUnit.Kind, String] = {
	CombatUnit.Kind.WARRIOR: "holy_veil",
	CombatUnit.Kind.ARCHER: "aegisal",
	CombatUnit.Kind.MAGE: "stone_armor",
}
## 한 턴에 하나만 보이는 안내를 고르는 순서. 앞의 것이 먼저다. 반응과 정비 안내는 그 화면이 열릴 때 따로 나온다.
const HINT_ORDER: Array[String] = [OPPORTUNITY, ROLL_MODE, SECOND_ALLY, THREAT, SKILL_INFO]
## 스킬 설명 안내를 보이기 시작하는 라운드.
const SKILL_INFO_ROUND: int = 2

static var GOAL_TITLE: String:
	get:
		return TranslationServer.tr("목표")
## 안내 창 위에 늘 보이는 이번 턴의 세 칸과 반응. 이름은 스킬 설명 창과 같다.
static var MOVE_NAME: String:
	get:
		return TranslationServer.tr("이동")
static var ACTION_NAME: String:
	get:
		return TranslationServer.tr("행동")
static var BONUS_NAME: String:
	get:
		return TranslationServer.tr("보조 행동")
static var REACTION_NAME: String:
	get:
		return TranslationServer.tr("반응")
static var SKIP: String:
	get:
		return TranslationServer.tr("건너뛰기")

## 단계 문구. 첫 줄은 할 일, 줄바꿈 뒤 둘째 줄은 까닭이다. FIRST는 처음, AGAIN은 미리보기가 뜬 뒤다.
static var GOAL_TEXT: String:
	get:
		return TranslationServer.tr("적을 모두 쓰러뜨리면 이깁니다.")
## 밝은 칸에서도 칠 상대가 없을 때.
static var MOVE_FIRST: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭합니다.")
static var MOVE_TO_ENEMY: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭합니다.\n거기서 거미에게 공격이 닿습니다.")
static var MOVE_TO_CRATE: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭합니다.\n거기서 나무 상자에 공격이 닿습니다.")
## 밝힌 칸이 없을 때. 권할 칸이 모두 화면 밖이거나 가렸거나, 다른 동작을 고른 때다.
static var MOVE_ANYWHERE: String:
	get:
		return TranslationServer.tr("가고 싶은 칸을 우클릭합니다.")
## %d는 그 유닛의 최대 이동력이다.
static var MOVE_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 우클릭하면 이동합니다.\n한 턴에 %d칸까지 움직입니다.")
## 공격·스킬 단계에서 안내와 다른 동작을 골랐을 때.
static var OTHER_ACTION: String:
	get:
		return TranslationServer.tr("고른 동작을 먼저 써도 됩니다.")
static var ENEMY_FIRST: String:
	get:
		return TranslationServer.tr("거미를 좌클릭합니다.\n공격에는 행동을 씁니다.")
static var ENEMY_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 주사위를 굴립니다.\n거미의 AC(방어 수치) 이상이 나오면 맞습니다.")
static var CRATE_FIRST: String:
	get:
		return TranslationServer.tr("나무 상자를 좌클릭합니다.\n공격에는 행동을 씁니다.")
static var CRATE_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 공격합니다.\n상자는 반드시 맞습니다.")
static var SKILL_FIRST: String:
	get:
		return TranslationServer.tr("밝은 버튼을 누릅니다.\n보조 행동은 행동과 따로 한 번 더 씁니다.")
static var SKILL_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 누르면 씁니다.\n보조 행동은 행동과 따로 한 번 더 씁니다.")
## 자신을 눌러 쓰는 스킬(돌갑옷)의 문구. %s는 유닛 이름이다.
static var SKILL_ON_SELF: String:
	get:
		return TranslationServer.tr("%s 자신을 좌클릭합니다.\n보조 행동은 행동과 따로 한 번 더 씁니다.")
static var SKILL_ON_SELF_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 씁니다.\n보조 행동은 행동과 따로 한 번 더 씁니다.")
static var END_TURN_TEXT: String:
	get:
		return TranslationServer.tr("턴 종료를 누릅니다.\n다음 내 턴에 행동과 보조 행동이 다시 찹니다.")
## 원거리 공격자 옆에 적이 있어 불리할 때. 다른 까닭이면 HINTS의 ROLL_MODE를 보인다.
static var ROLL_NEAR: String:
	get:
		return TranslationServer.tr("적이 바로 옆에 있으면 멀리 쏘는 공격이 불리합니다.\n두 번 굴려 낮은 값을 씁니다.")

## 한 줄 안내. SECOND_ALLY의 %s는 유닛 이름이다.
static var HINTS: Dictionary[String, String]:
	get:
		return _hints.value()
static var _hints: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	SECOND_ALLY: TranslationServer.tr("맨 위 줄의 왼쪽부터 차례가 옵니다. 이번에는 %s입니다."),
	SKILL_INFO: TranslationServer.tr("버튼에 마우스를 올리면 무엇을 하는지 보입니다.\nF를 누르면 고정되고, 밑줄 친 말에 올리면 뜻이 보입니다."),
	THREAT: TranslationServer.tr("T를 누르면 적이 걸어와 때릴 수 있는 칸이 보입니다.\n점프와 스킬은 빨간 선 밖에도 닿을 수 있습니다."),
	ROLL_MODE: TranslationServer.tr("불리하면 두 번 굴려 낮은 값을 씁니다. (유리하면 높은 값)"),
	REACTION: TranslationServer.tr("적의 턴에 한 번 끼어드는 기회입니다."),
	OPPORTUNITY: TranslationServer.tr("빨간 ! 칸에서 움직이면 적의 기회 공격을 받습니다."),
	PREPARATION: TranslationServer.tr("아이템을 캐릭터에게 끌어 놓습니다. HP는 다음 막에서 모두 회복됩니다."),
})
