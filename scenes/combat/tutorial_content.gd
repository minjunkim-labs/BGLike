class_name TutorialContent
extends RefCounted
## 첫 전투 따라 하기 안내, 처음 만날 때 한 줄 안내, 정비와 거점 화면을 처음 열 때의 안내의 순서·문구·조건 값(#1095).
## 한 단계에는 한 가지를 한 줄로만 적는다. 화면이나 마우스를 올린 설명이 이미 알려 주는 것은 안내하지 않는다(docs/design/text-style.md).
## 시키는 말은 `~하세요`, 알려 주는 말은 `~합니다`로 적는다.
## 기획이 문구나 순서를 바꾸면 이 파일만 고치고 `make translation-template`을 돌린다.

## 단계와 안내의 이름. 설정 파일에 "본 것"으로 남으므로 바꾸면 이미 본 사람에게도 다시 나온다.
const GOAL: String = "goal"
const MOVE: String = "move"
const ATTACK: String = "attack"
const SKILL: String = "skill"
const END_TURN: String = "end_turn"
const ROLL_MODE: String = "roll_mode"
const REACTION: String = "reaction"
const OPPORTUNITY: String = "opportunity"
const PIT: String = "pit"
const ROCK: String = "rock"
const DOWNED: String = "downed"
const SWITCH: String = "switch"
const FREE: String = "free"
## 정비와 거점 화면의 안내(GUIDES). 거점 시설은 `HubFacilities.FACILITIES`의 id와 같다.
const PREPARATION: String = "preparation"
const SHOP: String = "shop"
const SHELL_CLUB: String = "shell_club"
const FORGE: String = "forge"

## 1-1에서 차례로 보일 단계. 목표는 `전투 시작`을 누르기 전에, 나머지는 첫 아군의 턴에 나온다.
const STEPS: Array[String] = [GOAL, MOVE, ATTACK, SKILL, END_TURN]
## 이 라운드까지만 화면을 어둡게 하고 단계를 짚는다. 그 뒤와 다음 전투에서는 해 보지 않은 단계만 HINTS의 한 줄로 알린다.
const LAST_ROUND: int = 3
## 닿는 적이 없을 때 대신 칠 공격 연습 상대. 첫 판용 배치에는 닿는 거미가 있어 쓰지 않는다.
const PRACTICE_PROP: String = "crate"
## 직업마다 스킬 단계에서 밝힐 동작. 적이 가까이 없어도 쓸 수 있는 보조 행동이다.
const PRACTICE_SKILLS: Dictionary[CombatUnit.Kind, String] = {
	CombatUnit.Kind.WARRIOR: "holy_veil",
	CombatUnit.Kind.ARCHER: "aegisal",
	CombatUnit.Kind.MAGE: "stone_armor",
}
## 한 턴에 하나만 보이는 안내를 고르는 순서. 앞의 것이 먼저다. SWITCH는 `건너뛰기`를 누른 뒤에만, 반응 안내는 반응 창에서 나온다.
const HINT_ORDER: Array[String] = [SWITCH, FREE, ATTACK, MOVE, SKILL, OPPORTUNITY, ROLL_MODE, DOWNED, PIT, ROCK]
## 턴이 시작할 때 뜨는 안내. 카메라가 안내 창이 덮을 자리를 비운다. 겨누는 도중에 뜨는 안내는 화면을 움직이면 누르려던 칸이 달아나므로 뺀다.
const TURN_START_HINTS: Array[String] = [DOWNED, PIT, ROCK, SWITCH, FREE, MOVE, ATTACK, SKILL]
## 1-1에서 맵의 낭떠러지와 바위를 알리기 시작하는 라운드. 첫 라운드는 이동과 공격을 익히는 데 쓴다.
const MAP_HINT_ROUND: int = 2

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
static var SKIP: String:
	get:
		return TranslationServer.tr("건너뛰기")
static var DONE: String:
	get:
		return TranslationServer.tr("확인")

## 단계 문구. FIRST는 처음, AGAIN은 미리보기가 뜬 뒤다.
static var GOAL_TEXT: String:
	get:
		return TranslationServer.tr("적을 모두 쓰러뜨리면 승리합니다.")
static var MOVE_FIRST: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭하세요.")
## 밝힌 칸이 없을 때. 권할 칸이 모두 화면 밖이거나 가렸거나, 다른 동작을 고른 때다.
static var MOVE_ANYWHERE: String:
	get:
		return TranslationServer.tr("가고 싶은 칸을 우클릭하세요.")
static var MOVE_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 우클릭하면 이동합니다.")
## 안내와 다른 동작을 골랐을 때. 고른 동작을 쓰는 법을 이어서 알린다. 처음에는 겨눌 것을, 겨눈 뒤에는 SKILL_ON_SELF_AGAIN을 보인다.
static var AIM_UNIT: String:
	get:
		return TranslationServer.tr("대상을 좌클릭하세요.")
## 고른 스킬이 닿는 대상이 하나도 없을 때.
static var NO_TARGET: String:
	get:
		return TranslationServer.tr("닿는 대상이 없습니다. 다른 스킬을 누르세요.")
static var AIM_CELL: String:
	get:
		return TranslationServer.tr("쓸 칸을 좌클릭하세요.")
static var ENEMY_FIRST: String:
	get:
		return TranslationServer.tr("거미를 좌클릭하세요.")
static var CRATE_FIRST: String:
	get:
		return TranslationServer.tr("나무 상자를 좌클릭하세요.")
static var ATTACK_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 공격합니다.")
## 적을 겨눴을 때. d20, AC, 명중을 여기서 처음 만나므로 무엇을 굴려 무엇을 넘겨야 하는지 함께 알린다. 주사위의 면 수와 적의 AC가 들어간다.
static var ATTACK_ROLL: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 %d면 주사위를 굴립니다.\n적의 AC인 %d 이상이면 명중합니다.")
static var SKILL_FIRST: String:
	get:
		return TranslationServer.tr("밝은 스킬을 누르세요.")
static var SKILL_AGAIN: String:
	get:
		return TranslationServer.tr("고른 스킬을 한 번 더 누르면 사용합니다.")
## 자신을 눌러 쓰는 스킬(모래갑옷)의 문구. %s는 유닛 이름이다.
static var SKILL_ON_SELF: String:
	get:
		return TranslationServer.tr("%s를 좌클릭하세요.")
static var SKILL_ON_SELF_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 사용합니다.")
static var END_TURN_TEXT: String:
	get:
		return TranslationServer.tr("턴 종료를 누르세요.")
## 원거리 공격자 주변에 적이 있어 불리할 때. 다른 까닭이면 HINTS의 ROLL_MODE를 보인다.
static var ROLL_NEAR: String:
	get:
		return TranslationServer.tr("주변에 적이 있으면 원거리 공격이 불리합니다.")

## 처음 만날 때 보이는 한 줄 안내.
static var HINTS: Dictionary[String, String]:
	get:
		return _hints.value()
static var _hints: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	MOVE: TranslationServer.tr("파란 칸을 두 번 우클릭하면 이동합니다."),
	ATTACK: TranslationServer.tr("적을 두 번 좌클릭하면 공격합니다."),
	SKILL: TranslationServer.tr("아래에서 스킬을 골라 써 보세요."),
	ROLL_MODE: TranslationServer.tr("▼ 불리: 두 번 굴려 낮은 값. ▲ 유리: 높은 값."),
	REACTION: TranslationServer.tr("반응: 1회, 내 턴이 끝나면 회복"),
	OPPORTUNITY: TranslationServer.tr("빨간 ! 칸을 벗어나면 기회 공격을 받습니다."),
	PIT: TranslationServer.tr("적을 낭떠러지로 밀면 바로 쓰러집니다."),
	ROCK: TranslationServer.tr("바위는 공격하면 굴러갑니다. 아군도 맞습니다."),
	DOWNED: TranslationServer.tr("쓰러진 아군은 이번 막 동안 싸울 수 없습니다."),
	FREE: TranslationServer.tr("이제 남은 적을 직접 쓰러뜨려 보세요."),
	SWITCH: TranslationServer.tr("안내는 [Esc] 메뉴의 설정에서 끄고 켤 수 있습니다."),
})


## 정비와 거점 화면 안내의 한 걸음. 화면이 바뀌어도 살아남게 누를 것을 노드 이름으로 찾는다.
class GuideStep extends RefCounted:
	## 짚을 버튼이나 칸의 이름. 끝에 `*`를 붙이면 그 이름으로 시작하는 것을 모두 감싼다. 여럿이면 함께 감싸고, 화면에 하나도 없으면 짚을 수 있는 다음 걸음으로 간다.
	var targets: PackedStringArray
	var text: String
	## 첫 이름의 칸만 짚고 그 오른쪽에 자리가 있으면 창을 그 옆에 둔다. 아래에 두면 다음 줄의 제목이나 짚은 칸을 가리는 곳에 쓴다.
	var beside: bool

	func _init(step_targets: Array[String], step_text: String, step_beside: bool = false) -> void:
		targets = PackedStringArray(step_targets)
		text = step_text
		beside = step_beside


## 화면을 처음 열 때 차례로 보일 안내. 맨 먼저 할 일이나 화면만 봐서는 모를 것 하나만 짚고, 그다음은 화면의 설명이 이끈다. 새 화면은 여기에 id와 걸음을 더하고, 그 화면에 `ScreenGuide`를 붙인다.
static var GUIDES: Dictionary[String, Array]:
	get:
		return _guides.value()
static var _guides: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, Array]:
	return {
	PREPARATION: [
		GuideStep.new(["Ability_*"], TranslationServer.tr("스테이지마다 능력치 주사위 하나를 강화할 수 있습니다.")),
		GuideStep.new(["Item*", "BagItem*"], TranslationServer.tr("아이템을 캐릭터에게 끌어다 놓으세요."), true),
		# 이 탭을 누르면 아이템 칸이 없어지므로 아이템 걸음 뒤에 둔다.
		GuideStep.new(["SkillTab"], TranslationServer.tr("스킬 포인트로 스킬을 배우거나 강화합니다.")),
		GuideStep.new(["Health0"], TranslationServer.tr("막이 바뀌면 HP가 가득 찹니다.")),
	],
	SHOP: [
		GuideStep.new(["Haggle*", "Appraise*"], TranslationServer.tr("사고팔기 전에 흥정이나 감정을 할 수 있습니다.")),
	],
	SHELL_CLUB: [
		GuideStep.new(["Board"], TranslationServer.tr("주사위에서 나올 숫자에 조개를 베팅하세요.\n맞히면 배수만큼 받습니다."), true),
		GuideStep.new(["Prize*"], TranslationServer.tr("조개를 모아 상품과 바꾸세요.")),
	],
	FORGE: [
		GuideStep.new(["Gear_*"], TranslationServer.tr("강화할 장비를 고르세요.")),
	],
})
