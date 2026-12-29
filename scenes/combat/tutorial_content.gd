class_name TutorialContent
extends RefCounted
## 첫 전투 따라 하기 안내, 처음 만날 때 한 줄 안내, 정비와 거점 화면을 처음 열 때의 안내의 순서·문구·조건 값(#1095).
## 시키는 말은 `~하세요`, 알려 주는 말은 `~합니다`로 적는다(docs/design/text-style.md).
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
const PIT: String = "pit"
const ROCK: String = "rock"
const DOWNED: String = "downed"
const SWITCH: String = "switch"
## 정비와 거점 화면의 안내(GUIDES). 거점 시설은 `HubFacilities.FACILITIES`의 id와 같다.
const PREPARATION: String = "preparation"
const SHOP: String = "shop"
const SHELL_CLUB: String = "shell_club"
const FORGE: String = "forge"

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
## 한 턴에 하나만 보이는 안내를 고르는 순서. 앞의 것이 먼저다. 반응 안내는 반응 창에서, SWITCH는 `건너뛰기`를 누른 턴에 나온다.
const HINT_ORDER: Array[String] = [OPPORTUNITY, ROLL_MODE, SECOND_ALLY, DOWNED, THREAT, SKILL_INFO, PIT, ROCK]
## 턴이 시작할 때 뜨는 안내. 카메라가 안내 창이 덮을 자리를 비운다. 겨누는 도중에 뜨는 안내는 화면을 움직이면 누르려던 칸이 달아나므로 뺀다.
const TURN_START_HINTS: Array[String] = [DOWNED, THREAT, SKILL_INFO, PIT, ROCK, SWITCH]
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
static var SKIP: String:
	get:
		return TranslationServer.tr("건너뛰기")
static var NEXT: String:
	get:
		return TranslationServer.tr("다음")
static var DONE: String:
	get:
		return TranslationServer.tr("확인")

## 단계 문구. 첫 줄은 할 일, 줄바꿈 뒤 둘째 줄은 까닭이다. FIRST는 처음, AGAIN은 미리보기가 뜬 뒤다.
static var GOAL_TEXT: String:
	get:
		return TranslationServer.tr("적을 모두 쓰러뜨리면 이깁니다.")
## 밝은 칸에서도 칠 상대가 없을 때.
static var MOVE_FIRST: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭하세요.")
static var MOVE_TO_ENEMY: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭하세요.\n거기서 거미를 공격할 수 있습니다.")
static var MOVE_TO_CRATE: String:
	get:
		return TranslationServer.tr("밝은 칸을 우클릭하세요.\n거기서 나무 상자를 공격할 수 있습니다.")
## 밝힌 칸이 없을 때. 권할 칸이 모두 화면 밖이거나 가렸거나, 다른 동작을 고른 때다.
static var MOVE_ANYWHERE: String:
	get:
		return TranslationServer.tr("가고 싶은 칸을 우클릭하세요.")
## %d는 그 유닛의 최대 이동력이다.
static var MOVE_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 우클릭하면 이동합니다.\n한 턴에 %d칸까지 갈 수 있습니다.")
## 공격·스킬 단계에서 안내와 다른 동작을 골랐을 때.
static var OTHER_ACTION: String:
	get:
		return TranslationServer.tr("고른 동작을 먼저 써도 됩니다.")
static var ENEMY_FIRST: String:
	get:
		return TranslationServer.tr("거미를 좌클릭하세요.\n공격하면 이번 턴의 행동을 씁니다.")
static var ENEMY_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 주사위를 굴립니다.\n거미의 AC(방어력) 이상이 나오면 맞습니다.")
static var CRATE_FIRST: String:
	get:
		return TranslationServer.tr("나무 상자를 좌클릭하세요.\n공격하면 이번 턴의 행동을 씁니다.")
static var CRATE_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 공격합니다.\n상자는 빗나가지 않습니다.")
static var SKILL_FIRST: String:
	get:
		return TranslationServer.tr("밝은 버튼을 누르세요.\n보조 행동은 행동과 별개로 한 번 쓸 수 있습니다.")
static var SKILL_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 누르면 씁니다.\n보조 행동은 행동과 별개로 한 번 쓸 수 있습니다.")
## 자신을 눌러 쓰는 스킬(돌갑옷)의 문구. %s는 유닛 이름이다.
static var SKILL_ON_SELF: String:
	get:
		return TranslationServer.tr("%s를 좌클릭하세요.\n보조 행동은 행동과 별개로 한 번 쓸 수 있습니다.")
static var SKILL_ON_SELF_AGAIN: String:
	get:
		return TranslationServer.tr("한 번 더 좌클릭하면 씁니다.\n보조 행동은 행동과 별개로 한 번 쓸 수 있습니다.")
static var END_TURN_TEXT: String:
	get:
		return TranslationServer.tr("턴 종료를 누르세요.\n다음 턴이 오면 행동과 보조 행동이 다시 찹니다.")
## 원거리 공격자 옆에 적이 있어 불리할 때. 다른 까닭이면 HINTS의 ROLL_MODE를 보인다.
static var ROLL_NEAR: String:
	get:
		return TranslationServer.tr("적이 바로 옆에 있으면 활과 마법이 불리합니다.\n주사위를 두 번 굴려 낮은 쪽을 씁니다.")

## 한 줄 안내. SECOND_ALLY의 %s는 유닛 이름이다.
static var HINTS: Dictionary[String, String]:
	get:
		return _hints.value()
static var _hints: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	SECOND_ALLY: TranslationServer.tr("맨 위 줄이 차례입니다.\n왼쪽부터 움직이고, 지금은 %s입니다."),
	SKILL_INFO: TranslationServer.tr("스킬에 마우스를 올리면 설명이 나옵니다.\nF를 누르면 설명이 고정되고, 밑줄 친 말의 뜻도 볼 수 있습니다."),
	THREAT: TranslationServer.tr("T를 누르면 갈 수 있는 칸마다 때릴 수 있는 적의 수가 보입니다.\n적의 점프와 스킬은 세지 않습니다."),
	ROLL_MODE: TranslationServer.tr("불리하면 주사위를 두 번 굴려 낮은 쪽을 씁니다.\n유리하면 높은 쪽을 씁니다."),
	REACTION: TranslationServer.tr("적의 턴에 한 번 끼어들 수 있습니다."),
	OPPORTUNITY: TranslationServer.tr("빨간 ! 칸을 떠나면 옆의 적에게 한 번 맞을 수 있습니다."),
	PIT: TranslationServer.tr("적을 낭떠러지로 밀면 바로 쓰러집니다.\n보스는 밀리지 않습니다."),
	ROCK: TranslationServer.tr("바위를 공격하면 굴러가서 부딪힌 유닛을 다치게 합니다.\n아군도 다칩니다."),
	DOWNED: TranslationServer.tr("쓰러진 아군은 이번 막이 끝날 때까지 싸울 수 없습니다.\n다음 막에서 HP가 가득 찬 채 돌아옵니다."),
	SWITCH: TranslationServer.tr("안내는 [Esc] 메뉴의 설정에서 언제든 끄고 켤 수 있습니다."),
})


## 정비와 거점 화면 안내의 한 걸음. 화면이 바뀌어도 살아남게 누를 것을 노드 이름으로 찾는다.
class GuideStep extends RefCounted:
	## 짚을 버튼이나 칸의 이름. 끝에 `*`를 붙이면 그 이름으로 시작하는 것을 모두 감싼다. 여럿이면 함께 감싸고, 화면에 하나도 없으면 이 걸음을 건너뛴다.
	var targets: PackedStringArray
	## 첫 줄은 할 일, 줄바꿈 뒤 둘째 줄은 까닭이다. 창이 글에 맞춰 넓어지므로 한 줄을 짧게 적는다.
	var text: String

	func _init(step_targets: Array[String], step_text: String) -> void:
		targets = PackedStringArray(step_targets)
		text = step_text


## 화면을 처음 열 때 차례로 보일 안내. 새 화면은 여기에 id와 걸음을 더하고, 그 화면에 `ScreenGuide`를 붙인다.
static var GUIDES: Dictionary[String, Array]:
	get:
		return _guides.value()
static var _guides: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, Array]:
	return {
	PREPARATION: [
		GuideStep.new(["Item*", "BagItem*"], TranslationServer.tr("아이템을 캐릭터에게 끌어다 놓으세요.\n받을 수 있는 캐릭터는 초록 테두리로 보입니다.")),
		GuideStep.new(["Health0"], TranslationServer.tr("다친 HP는 다음 전투로 이어집니다.\n막이 끝나면 가득 찹니다.")),
		GuideStep.new(["Gold"], TranslationServer.tr("모은 골드는 거점에서 씁니다.\n거점은 막이 끝나면 들릅니다.")),
	],
	SHOP: [
		GuideStep.new(["Stock*"], TranslationServer.tr("사고 싶은 물건을 누르세요.\n산 장비는 상점을 나간 뒤에 낄 수 있습니다.")),
		GuideStep.new(["Haggle*", "Appraise*"], TranslationServer.tr("주사위를 굴려 물건값을 바꿀 수 있습니다.\n기회는 한 번이고, 실패하면 손해를 봅니다.")),
		GuideStep.new(["Bag*"], TranslationServer.tr("안 쓰는 아이템은 눌러서 파세요.")),
	],
	SHELL_CLUB: [
		GuideStep.new(["Board"], TranslationServer.tr("주사위에서 나올 것 같은 숫자에 조개를 놓으세요.\n맞히면 ×에 적힌 만큼 돌려받습니다.")),
		GuideStep.new(["Roll"], TranslationServer.tr("다 놓았으면 주사위를 굴리세요.\n빗나간 조개는 사라집니다.")),
		GuideStep.new(["Prize*"], TranslationServer.tr("모은 조개는 상품과 바꾸세요.\n쓰지 않은 조개는 나갈 때 사라집니다.")),
	],
	FORGE: [
		GuideStep.new(["Gear_*"], TranslationServer.tr("더 강하게 만들 장비를 고르세요.")),
		GuideStep.new(["Roller_*"], TranslationServer.tr("힘 주사위를 굴릴 캐릭터를 고르세요.\n파손이 나오면 장비가 사라집니다.")),
		GuideStep.new(["Refine"], TranslationServer.tr("재련석과 골드를 내고 굴립니다.\n결과가 마음에 안 들면 원래 수치로 둘 수 있습니다.")),
		GuideStep.new(["Dismantle"], TranslationServer.tr("안 쓰는 장비는 분해하세요.\n재련석이 나옵니다.")),
	],
})
