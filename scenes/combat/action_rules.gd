class_name CombatActionRules
extends RefCounted
## 스킬과 공용 동작의 정의. 비용 자원, 직업 제한, 막당 횟수와 설명을 한 곳에 둔다.

## 비용 자원(행동, 보조 행동, 반응) 순서의 묶음. HUD의 배치 순서이기도 하다.
## 복합 비용 스킬은 첫 자원의 묶음에 둔다(십자 베기는 임시로 행동, 9-3).
const GROUPS: Array[Array] = [
	["attack", "arrow_barrage", "sweep", "cross_slash", "battle_cry", "spawn", "pull", "spin", "trick_arrow", "firework_arrow", "whistle", "keystone", "rock_wall", "antlion", "fissure", "rock_sled"],
	["holy_veil", "steel_charge", "vine_pull", "second_wind", "aegisal", "bow_bash", "disengage", "shove", "jump", "potion", "oil_bottle", "oil_throw", "stealth", "rock_wall_dismiss", "stone_armor", "stone_fairy"],
	["opportunity", "counter", "reflex"]
]
## 묶음의 자원과 함께 모두 소비하는 추가 비용 종류.
enum ExtraCost {
	NONE,
	BONUS_ACTION,
	MOVEMENT,
	JUMP_MOVEMENT
}

## 묶음의 자원과 함께 모두 소비하는 비용. 하나라도 부족하면 쓸 수 없다 (5-3). 점프의 이동력은 칸마다 다르다.
const EXTRA_COSTS: Dictionary[String, ExtraCost] = {
	"cross_slash": ExtraCost.BONUS_ACTION,
	"steel_charge": ExtraCost.MOVEMENT,
	"jump": ExtraCost.JUMP_MOVEMENT,
	"reflex": ExtraCost.MOVEMENT
}
static var NAMES: Dictionary[String, String]:
	get:
		return _names.value()
static var _names: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"attack": TranslationServer.tr("공격"), "second_wind": TranslationServer.tr("숨 고르기"),
	"sweep": TranslationServer.tr("휩쓸기"), "cross_slash": TranslationServer.tr("십자 베기"), "steel_charge": TranslationServer.tr("강철 돌진"),
	"holy_veil": TranslationServer.tr("성스러운 장막"), "battle_cry": TranslationServer.tr("전투의 함성"),
	"aegisal": TranslationServer.tr("애기살 급조"), "bow_bash": TranslationServer.tr("활 후려치기"), "disengage": TranslationServer.tr("물러서며 쏘기"),
	"shove": TranslationServer.tr("밀치기"), "potion": TranslationServer.tr("회복 물약"), "oil_bottle": TranslationServer.tr("기름병"), "opportunity": TranslationServer.tr("기회 공격"),
	"spawn": TranslationServer.tr("새끼 낳기"), "pull": TranslationServer.tr("만능팔"), "spin": TranslationServer.tr("회전회오리"), "jump": TranslationServer.tr("점프"),
	"counter": TranslationServer.tr("반격"), "oil_throw": TranslationServer.tr("기름병 던지기"),
	"trick_arrow": TranslationServer.tr("장난스러운 화살"), "firework_arrow": TranslationServer.tr("폭죽 화살"),
	"reflex": TranslationServer.tr("반사신경"), "whistle": TranslationServer.tr("효시"), "stealth": TranslationServer.tr("은신"),
	"vine_pull": TranslationServer.tr("덩굴 끌기"),
	"arrow_barrage": TranslationServer.tr("애기살 퍼붓기"), "keystone": TranslationServer.tr("쐐기돌"),
	"rock_wall": TranslationServer.tr("바위벽"), "rock_wall_dismiss": TranslationServer.tr("바위벽 해제"),
	"antlion": TranslationServer.tr("개미지옥"), "fissure": TranslationServer.tr("갈라진 대지"),
	"rock_sled": TranslationServer.tr("바위 썰매"),
	"stone_armor": TranslationServer.tr("돌갑옷"),
	"stone_fairy": TranslationServer.tr("돌멩이 요정")
})
static var EFFECTS: Dictionary[String, String]:
	get:
		return _effects.value()
static var _effects: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"arrow_barrage": TranslationServer.tr("모은 애기살을 한 대상에게 쏩니다. 대상이 쓰러지면 남은 발은 사라집니다."),
	"jump": TranslationServer.tr("1~2칸의 빈 바닥으로 점프.\n상승2까지, 낙하 차3부터 피해."),
	"spawn": TranslationServer.tr("인접한 빈 칸에 새끼 거미1마리를 만듭니다."),
	"spin": TranslationServer.tr("상하좌우1칸·높이 차이1 이하인 모든 아군이 각자 민첩 내성굴림.\n성공하면 피해 절반. 밀어내지 않습니다. 횟수와 쉬는 턴 제한 없음."),
	"second_wind": TranslationServer.tr("HP 1d10+1 회복.\n최대 HP를 넘지 않습니다."),
	"sweep": TranslationServer.tr("인접한 칸을 골라 정면을 정하고\n정면 반달 5칸의 적만 시계방향으로\n각각 공격합니다. 아군은 맞지 않습니다."),
	"cross_slash": TranslationServer.tr("인접한 적 1명을 기본 공격 2회.\n첫 타격으로 쓰러지면 둘째는 취소."),
	"steel_charge": TranslationServer.tr("인접한 적을 공격. 명중하면 피해 후\n1칸 밀치고 빈 칸으로 1칸 전진.\n쓰러지면 그 칸으로 전진, 밀 수 없으면\n피해만. 전진은 기회 공격 없음."),
	"holy_veil": TranslationServer.tr("건강 굴림값만큼 방어막.\nHP보다 먼저 모든 피해를 받습니다.\n3턴. 다시 쓰면 큰 값을 유지합니다."),
	"battle_cry": TranslationServer.tr("의지 굴림값을 모든 아군의\n명중굴림에 더합니다. 2턴.\n전사가 쓰러져도 유지됩니다."),
	"aegisal": TranslationServer.tr("애기살 남은 발수 +2(누적).\n기본 공격마다 1발을 쓰고\n피해 굴림을 2번 해 높은 값을 씁니다.\n전투가 끝나면 사라집니다."),
	"bow_bash": TranslationServer.tr("인접한 적을 활로 후려칩니다.\n명중하면 1칸 밀칩니다(내성 없음).\n밀 수 없으면 피해만."),
	"pull": TranslationServer.tr("%d~%d칸 대상을 끌어옵니다. 대상이 힘 내성굴림에\n성공하면 버팁니다. 피해와 기회 공격 없음.\n다음 턴에는 쓸 수 없습니다.") % [PULL_MIN_RANGE, PULL_RANGE],
	"disengage": TranslationServer.tr("이번 턴의 남은 이동에서\n기회 공격을 받지 않습니다.\n공격을 실행하지 않습니다."),
	"shove": TranslationServer.tr("대상이 힘 내성굴림.\n실패하면 1칸 밀리고, 성공하면 버팁니다.\n기절 대상은 내성 없이 밀림.\n아군은 판정 없이 밀림."),
	"potion": TranslationServer.tr("HP 2d4+2 회복.\n최대 HP를 넘지 않습니다."),
	"opportunity": TranslationServer.tr("적이 내 인접 칸을 벗어나면 기본 공격."),
	"counter": TranslationServer.tr("나를 노린 인접한 적의 명중굴림이\n빗나가면 반드시 명중하는 반격."),
	"oil_throw": TranslationServer.tr("목표 칸 십자 5칸에 기름 장판을 깝니다(3턴).\n기름 칸에 서면 솜씨 내성(DC 4)을 하고, 실패하면 넘어집니다.\n아이템을 쓰지 않습니다."),
	"oil_bottle": TranslationServer.tr("목표 칸 십자 5칸에 기름 장판을 깝니다(3턴).\n기름 칸에 서면 솜씨 내성(DC 4)을 하고, 실패하면 넘어집니다.\n물약 칸의 기름병 1개를 씁니다."),
	"trick_arrow": TranslationServer.tr("칸을 겨눕니다(아군도 가능). 지능 d6: 1 삐끗, 2~3 물, 4~6 화염.\n속성은 그 칸에 닿습니다. 명중하면 지능 주사위 눈만큼 피해.\n화염은 화상 1중첩, 물은 화상을 모두 끕니다."),
	"firework_arrow": TranslationServer.tr("칸을 겨눕니다(발밑도 가능). 반경 1의 모든 유닛이 민첩 내성.\n솜씨 d20 두 눈의 합에 주사위 레벨과 솜씨 가감을 한 번씩 더합니다.\n내성에 성공하면 피해 절반.\n아군과 자신도 맞습니다. 기름은 점화됩니다."),
	"reflex": TranslationServer.tr("명중이 확정된 공격을 회피하고\n상하좌우 1칸으로 이동합니다.\n명중굴림 공격에만 쓰고, 넘어지면 쓸 수 없습니다."),
	"whistle": TranslationServer.tr("상하좌우 한 방향의 세 줄 띠 안의 적이 의지 내성굴림.\n실패하면 산만함 2턴: 내성굴림·명중굴림 불리.\n피해는 없습니다."),
	"stealth": TranslationServer.tr("다음 내 턴 시작까지 적이 공격·스킬의\n대상으로 지정할 수 없습니다. 범위 효과와\n장판은 맞습니다. 피해를 주는 공격 동작을\n쓰면 풀립니다."),
	"vine_pull": TranslationServer.tr("반경 2칸 안의 비인접 적을 힘 내성굴림으로\n인접한 빈 칸에 끌어당깁니다."),
	"keystone": TranslationServer.tr("적이나 오브젝트가 있는 칸을 겨눕니다(곡사, 엄폐 무시).\n옆에 적이 있으면 불리. 빈 칸과 아군은 겨눌 수 없습니다."),
	"rock_wall": TranslationServer.tr("유닛·오브젝트·장판이 없는 빈 땅에 높이 2, 내구도 10의 바위벽을 세웁니다.\n내 바위벽은 동시에 2개까지. 세 번째를 세우면 가장 오래된 벽이 사라집니다."),
	"rock_wall_dismiss": TranslationServer.tr("내 바위벽 하나를 무너뜨립니다. 거리 제한 없음.\n벽을 고르면 열리는 이동 칸과 사선을 보입니다. 집중 중에는 쓸 수 없습니다."),
	"antlion": TranslationServer.tr("3×3 개미지옥을 깔고 집중합니다(아군도 걸림).\n그 칸의 유닛은 명중굴림 불리, 이동을 시작하면 이동력 절반.\n떠나려면 힘 내성 DC 10, 실패하면 그 턴 이동력을 모두 잃습니다.\n집중 중에는 행동·보조 행동·반응을 못 쓰고, 이동하면 끝납니다."),
	"fissure": TranslationServer.tr("가운데 칸과 가로·세로 한 방향의 일직선 3칸을 낭떠러지로 바꾸고 집중합니다.\n그 칸의 유닛(아군 포함)은 선 밖 옆 칸으로 밀려나고, 밀 칸이 없으면 그 칸은 그대로입니다.\n상자·바위·바위벽 칸은 바뀌지 않습니다. 집중이 끝나면 원래 바닥으로 돌아옵니다."),
	"rock_sled": TranslationServer.tr("아군 한 명(본인 포함)을 걸어서 %d칸 안의 빈 칸으로 옮깁니다. 거리 제한 없음.\n대상의 이동력을 쓰지 않고, 기회 공격을 받지 않으며, 개미지옥·기름의 이탈 판정을 건너뜁니다.\n돌갑옷은 그대로 남습니다. 집중 중에는 쓸 수 없습니다.") % ROCK_SLED_DISTANCE,
	"stone_armor": TranslationServer.tr("아군 한 명(본인 포함)의 AC +%d. 이미 걸린 대상에게는 쓸 수 없습니다.\n대상이 이동력을 써서 이동하면 사라집니다. 밀침 같은 강제 이동으로는 사라지지 않습니다.") % STONE_ARMOR_BONUS,
	"stone_fairy": TranslationServer.tr("사거리 1~4의 빈 땅 칸에 돌멩이 요정을 부릅니다. 전투마다 1회.\n이동과 근접 기본 공격만 하는 아군 소환수로, 마법사 바로 뒤 순서에서 Tab으로 조종합니다.\nHP 10, AC 5, 이동력 4, 힘 d4. 전투 불능이 되거나 전투가 끝나면 사라집니다.")
})
## 패시브 칸의 스킬(#457). 자원과 횟수가 없어 NAMES·GROUPS에 넣지 않는다. 아이콘(passive_icon_of)이 없으면 이름 첫 글자를 보인다.
const PASSIVES: Array[String] = ["phalanx", "brawn", "moving_shot", "mole_feet"]
static var PASSIVE_NAMES: Dictionary[String, String]:
	get:
		return _passive_names.value()
static var _passive_names: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"phalanx": TranslationServer.tr("팔랑크스"), "brawn": TranslationServer.tr("괴력의 사내"),
	"moving_shot": TranslationServer.tr("무빙샷"), "mole_feet": TranslationServer.tr("두더지 발")
})
static var PASSIVE_EFFECTS: Dictionary[String, String]:
	get:
		return _passive_effects.value()
static var _passive_effects: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"phalanx": TranslationServer.tr("전사와 인접한 아군이 있으면\n전사와 그 아군의 AC +1. 중첩 없음."),
	"brawn": TranslationServer.tr("기회 공격이 명중하면\n대상의 이동력을 즉시 0으로 만듭니다."),
	"moving_shot": TranslationServer.tr("이번 턴 첫 행동 원거리 공격 뒤 인접한 빈 칸으로 1칸 도약.\n이동력을 쓰지 않고 기회 공격을 받지 않습니다.\n빈 칸을 두 번 우클릭해 뜁니다. 다른 일을 하면 사라집니다."),
	"mole_feet": TranslationServer.tr("개미지옥의 이동력 반감·이탈 판정과\n기름 장판의 미끌거림을 받지 않습니다.\n개미지옥의 명중굴림 불리는 받습니다.")
})
## 과부하 고철로봇의 턴 시작 자기 피해. 실제 처리와 표시(#503)가 같은 값을 쓴다.
const OVERLOAD_SELF_DAMAGE: int = 2
## 독 중첩 하나가 대상 실제 턴 시작에 주는 피해.
static var poison_tick_damage: int = 3
## 맵 전체에서 동시에 살아 있을 수 있는 새끼 거미 수. 시작 배치 수도 포함하고, 가득 차면 엄마 거미는 새끼를 낳지 못한다(2026-11-25 기획자 결정, #702).
const MAX_SPIDERLINGS: int = 10


## 유닛 패널 상태 줄의 과부하 글(#503). 켜진 뒤는 전처럼 `과부하`다.
## 켜지기 전의 조건은 과부하가 켜지는 보스만 보이고, 그 밖의 꺼진 유닛은 빈 문자열이다.
static func overload_status(unit: CombatUnit) -> String:
	if unit.overloaded:
		return TranslationServer.tr("과부하")
	if not unit.is_boss():
		return ""
	return TranslationServer.tr("과부하 대기(HP %d 이하)") % (unit.overload_threshold())


## 초상 호버의 과부하 조건·효과와 물 칸 규칙(#503). 문구 기준은 고철로봇 문서 과부하 행과 전투 기획서 6-3이다.
## 대상과 켜짐 조건은 unit.gd의 HP setter와 같은 is_boss()·overload_threshold()다. 보스가 아니면 빈 문자열이다.
static func overload_text(unit: CombatUnit) -> String:
	if not unit.is_boss():
		return ""
	return TranslationServer.tr("과부하 (%s): HP %d 이하가 되면 켜짐\n· 턴마다 행동 2\n· 턴 시작에 자기 피해 %d\n· 턴 시작에 반경 1(상하좌우, 높이 차 1 이하)의\n  모든 유닛에게 화상 1, 판정 없음\n물 칸에 선 유닛은 화상이 걸리지 않고 해제됨") % [
		TranslationServer.tr("켜짐") if unit.overloaded else TranslationServer.tr("꺼짐"),
		unit.overload_threshold(), OVERLOAD_SELF_DAMAGE]


## 이로움(초록)·해로움(빨강) 수치 색(#457). 어두운 패널(202b35) 위에서 AA 대비를 넘는다.
const GOOD_COLOR: Color = Color("70c76d")
const BAD_COLOR: Color = Color("ff8a80")
# 앞 글자가 수치 가감일 때만 칠한다. +0은 가감이 아니라 칠하지 않는다.
# `명중`·`공격`은 화면 언어의 말로 찾는다. 영어는 문장 안에서 소문자로 쓰므로 대소문자를 가리지 않는다.
static var _good: LocalizedValue = LocalizedValue.new(_modifier_regex.bind("\\+(?!0(?!\\d))\\d+"))
static var _bad: LocalizedValue = LocalizedValue.new(_modifier_regex.bind("-\\d+"))


static func _modifier_regex(number: String) -> RegEx:
	return RegEx.create_from_string("(?i)(d\\d+ ?|AC |%s |%s )(%s)" % [
		TranslationServer.tr("명중"), TranslationServer.tr("공격"), number])


## 괄호를 태그가 아닌 글자로 쓰는 BBCode. 짝 없는 "]"도 바꿔 HoverTooltip.join_words가 태그의 끝으로 보지 않게 한다(#986).
static func escape_bbcode(text: String) -> String:
	return "[lb]".join(Array(text.split("[")).map(func(part: String) -> String: return part.replace("]", "[rb]")))


## 수치 가감(`힘 d20+2`, `공격 -1`)을 부호는 그대로 두고 색만 입힌 BBCode로 바꾼다.
static func colorize(text: String) -> String:
	var result: String = escape_bbcode(text)
	result = (_good.value() as RegEx).sub(result, "$1[color=#%s]$2[/color]" % GOOD_COLOR.to_html(false), true)
	return (_bad.value() as RegEx).sub(result, "$1[color=#%s]$2[/color]" % BAD_COLOR.to_html(false), true)


## 동작의 조준·입력 방식. 선택 상태와 미리보기 라우팅의 단일 기준이다.
enum TargetMode {
	TARGET_UNIT,
	AIM_CELL,
	FACING,
	SELF,
	MOVE,
	NONE
}

## 동작의 사거리 계산 방식. 격자 대상 판정·사거리 칸 표시·호버 사거리 문구의 단일 기준이다.
enum RangeKind {
	NONE,
	WEAPON,
	ADJACENT,
	FIXED,
	AIM
}

## 유닛을 대상으로 지정하는 동작. CombatActions.can_target과 target_mode의 단일 기준이다.
const UNIT_TARGET_ACTIONS: Array[String] = ["attack", "arrow_barrage", "cross_slash", "steel_charge", "bow_bash", "shove", "pull"]
## 대상 없이 바로 쓰는 동작.
const SELF_TARGET: Array[String] = ["holy_veil", "battle_cry", "second_wind", "aegisal", "disengage", "potion", "stealth", "vine_pull"]
## 칸을 조준하는 동작. 한 번 눌러 칸(과 범위)을 보고, 같은 칸을 다시 누르면 실행한다.
const AIM_ACTIONS: Array[String] = ["oil_throw", "oil_bottle", "trick_arrow", "firework_arrow", "fog", "keystone", "rock_wall", "rock_wall_dismiss", "antlion", "fissure", "stone_armor", "rock_sled", "stone_fairy"]
## 인접한 칸을 눌러 방향(정면)을 고르는 동작. 휩쓸기는 정면 반달, 효시는 세 줄 띠다.
const FACING_ACTIONS: Array[String] = ["sweep", "whistle"]
## 시전자가 땅(발밑이 물 칸이 아닌 칸)에 서 있어야 쓰는 스킬(마법사 문서 땅 디딤). 기본 공격 쐐기돌은 스킬이 아니라 넣지 않는다.
const GROUNDED_ACTIONS: Array[String] = ["rock_wall", "rock_wall_dismiss", "antlion", "fissure", "stone_armor", "rock_sled", "stone_fairy"]
## 우클릭으로 목적지나 착지 칸을 고르는 이동 계열 동작.
const MOVE_ACTIONS: Array[String] = ["move", "jump", "moving_shot"]
## 동작별 사거리 계산 방식. AIM_ACTIONS는 RangeKind.AIM으로 자동 분류한다.
const RANGE_KINDS: Dictionary[String, RangeKind] = {
	"attack": RangeKind.WEAPON,
	"arrow_barrage": RangeKind.WEAPON,
	"opportunity": RangeKind.WEAPON,
	"cross_slash": RangeKind.ADJACENT,
	"steel_charge": RangeKind.ADJACENT,
	"bow_bash": RangeKind.ADJACENT,
	"shove": RangeKind.ADJACENT,
	"counter": RangeKind.ADJACENT,
	"spin": RangeKind.ADJACENT,
	"pull": RangeKind.FIXED
}


## 동작 이름에 대응하는 조준 방식을 돌려준다.
static func target_mode(action: String) -> TargetMode:
	if action in UNIT_TARGET_ACTIONS:
		return TargetMode.TARGET_UNIT
	if action in MOVE_ACTIONS:
		return TargetMode.MOVE
	if action in SELF_TARGET:
		return TargetMode.SELF
	if action in AIM_ACTIONS:
		return TargetMode.AIM_CELL
	if action in FACING_ACTIONS:
		return TargetMode.FACING
	return TargetMode.NONE


## 동작의 사거리 계산 방식을 돌려준다.
static func range_kind(action: String) -> RangeKind:
	if action in RANGE_KINDS:
		return RANGE_KINDS[action]
	if action in AIM_ACTIONS:
		return RangeKind.AIM
	return RangeKind.NONE


## 동작의 최소·최대 맨해튼 사거리(Vector2i(min, max)). 거리 범위가 없는 동작은 Vector2i(-1, -1)이다.
static func range_bounds(actor: CombatUnit, action: String) -> Vector2i:
	match range_kind(action):
		RangeKind.WEAPON:
			return Vector2i(1, actor.get_attack_range())
		RangeKind.ADJACENT:
			return Vector2i(1, 1)
		RangeKind.FIXED:
			return FIXED_RANGES[action]
		RangeKind.AIM:
			return Vector2i(aim_min_range(action), aim_range(actor, action))
	return Vector2i(-1, -1)
## 쓰면 은신이 풀리는 피해를 주는 공격 동작 (궁수 문서 「은신」). 이동·기름병 던지기·효시·애기살 급조는 풀지 않는다.
const STEALTH_BREAKERS: Array[String] = ["attack", "arrow_barrage", "trick_arrow", "firework_arrow", "bow_bash"]
## 칸 조준 동작의 사거리와 반경 (skill-types.md 5-2). 최소 사거리는 기본 0, 기름병 던지기는 1(궁수 문서). 곡사·기준점(목표 칸)은 기본값이라 필드가 없다.
## 화염 속성 동작. 나무 칸을 목표로 고를 수 있고 닿으면 나무가 탄다(환경요소 5장).
const FIRE_ACTIONS: Array[String] = ["trick_arrow", "firework_arrow"]
const AIM_RANGES: Dictionary[String, int] = {"fog": 6, "trick_arrow": 6, "firework_arrow": 6, "keystone": 4, "rock_wall": 4, "antlion": 4, "fissure": 4, "stone_armor": 4, "stone_fairy": 4}
## 만능팔의 사거리 (몬스터 문서). 인접한 대상은 끌어올 필요가 없어 최소 2다.
const PULL_MIN_RANGE: int = 2
const PULL_RANGE: int = 4
## 고정 맨해튼 사거리(Vector2i(최소, 최대)).
const FIXED_RANGES: Dictionary[String, Vector2i] = {
	"pull": Vector2i(PULL_MIN_RANGE, PULL_RANGE)
}
const AIM_MIN_RANGES: Dictionary[String, int] = {"oil_throw": 1, "oil_bottle": 1, "trick_arrow": 1, "keystone": 1, "rock_wall": 1, "antlion": 2, "fissure": 2, "stone_fairy": 1}
const AIM_RADII: Dictionary[String, int] = {"fog": 1, "oil_throw": 1, "oil_bottle": 1, "firework_arrow": 1}
## 사거리가 시전자의 힘 주사위 면 수 × 0.7 반올림인 칸 조준 동작 (궁수 문서, 기름병 던지기. #616에서 ÷ 2의 1.4배로 바꿈).
const AIM_BY_STRENGTH: Array[String] = ["oil_throw", "oil_bottle"]
## 기름 장판을 까는 동작. 기름병 던지기(스킬)와 기름병 아이템은 칸 규칙이 같다(#576).
const OIL_ACTIONS: Array[String] = ["oil_throw", "oil_bottle"]


## 칸 조준 동작의 최소 사거리. 정하지 않은 동작은 0이다.
static func aim_min_range(action: String) -> int:
	return AIM_MIN_RANGES.get(action, 0)


## 칸 조준 동작의 사거리. 칸 조준이 아니면 -1이다.
static func aim_range(actor: CombatUnit, action: String) -> int:
	if action in AIM_BY_STRENGTH:
		return (actor.get_ability_sides(CombatUnit.Ability.STRENGTH) * 7 + 5) / 10
	return AIM_RANGES.get(action, -1)


## 동작의 피해 유형(동작 유형 기획서 3장 ⑧). 분류 태그일 뿐 지금은 규칙에 쓰이지 않는다(#357). 선언하지 않은 동작은 NONE이다.
enum DamageType {
	NONE,
	PHYSICAL,
	MAGIC
}
const DAMAGE_TYPES: Dictionary[String, DamageType] = {
	"attack": DamageType.PHYSICAL, "opportunity": DamageType.PHYSICAL, "arrow_barrage": DamageType.PHYSICAL,
	"sweep": DamageType.PHYSICAL, "cross_slash": DamageType.PHYSICAL, "steel_charge": DamageType.PHYSICAL,
	"bow_bash": DamageType.PHYSICAL, "counter": DamageType.PHYSICAL,
	"trick_arrow": DamageType.MAGIC, "firework_arrow": DamageType.MAGIC, "keystone": DamageType.MAGIC
}
## 피해 굴림값을 2로 나눠 올리는 동작. 굴림값 = max(1, 눈 + 주사위 레벨 + 장비의 피해 능력치 가감). 레벨은 한 번만 더한다(휩쓸기·쐐기돌).
const HALVED_DAMAGE_ACTIONS: Array[String] = ["sweep", "keystone"]


static func damage_type(action: String) -> DamageType:
	return DAMAGE_TYPES.get(action, DamageType.NONE)


## ÷2 올림 동작의 피해: ⌈굴림값 ÷ 2⌉ + 기타 가산치(최소 1).
static func halved_damage(actor: CombatUnit, action: String, roll: int) -> int:
	return maxi(1, ceili(roll / 2.0) + damage_bonus(actor, action))


## 환경 오브젝트를 기본 공격으로 한 번 때린 피해: ÷2 동작(쐐기돌)은 halved_damage, 그 밖은 굴림값 + 피해 보정(최소 1).
static func prop_damage(actor: CombatUnit, action: String, roll: int) -> int:
	return halved_damage(actor, action, roll) if action in HALVED_DAMAGE_ACTIONS else maxi(1, roll + actor.get_damage_bonus())


## 아군 직업의 고유 동작과 패시브는 CombatUnitDefinitions의 class_actions가 정하고, 몬스터는 actions가 정한다.
## 공용 동작(점프·기회 공격)은 belongs_to가 정한다.
## 아군이 쓰지 않는 몬스터 동작. 풋내기 야만인의 숨 고르기와 풋내기 궁수의 물러서며 쏘기도 여기 있다.
const MONSTER_ONLY: Array[String] = ["second_wind", "disengage", "spawn", "pull", "spin", "fog"]
const USE_COUNTERS: Dictionary[String, StringName] = {
	"second_wind": &"second_wind_left", "disengage": &"disengage_left",
	"cross_slash": &"cross_slash_left", "steel_charge": &"steel_charge_left", "battle_cry": &"battle_cry_left",
	"oil_throw": &"oil_throw_left", "firework_arrow": &"firework_arrow_left", "whistle": &"whistle_left", "stealth": &"stealth_left",
	"vine_pull": &"vine_pull_uses", "arrow_barrage": &"arrow_barrage_left", "antlion": &"spell_slots", "fissure": &"spell_slots",
	"rock_sled": &"spell_slots", "stone_armor": &"stone_armor_left", "stone_fairy": &"stone_fairy_left"
}
## 마법 슬롯(마법사 문서). 슬롯을 쓰는 스킬은 스킬별 횟수 없이 마법사의 막당 슬롯 하나를 나눠 쓴다(USE_COUNTERS가 spell_slots를 가리킨다).
## 장비가 없는 기본 칸 수다. 장비를 더한 최대치는 max_spell_slots()다.
const SPELL_SLOTS: int = 3
const SPELL_SLOT_ACTIONS: Array[String] = ["antlion", "fissure", "rock_sled"]
## 바위 썰매로 옮기는 걸음 수(마법사 문서). 일반 이동 규칙으로 이만큼 걸어 닿는 빈 칸이 목적지다.
const ROCK_SLED_DISTANCE: int = 5
## 집중의 최대 시전자 턴. 시전한 턴 뒤 자기 턴 시작이 세 번 지나면 끝난다(기름 장판과 같은 시계).
const CONCENTRATION_TURNS: int = 3
## 사용 뒤 쉬는 턴 수와 유닛 필드 이름. 만능팔은 다음 턴에 쓸 수 없어 2를 두고 턴 시작마다 1 줄인다.
const COOLDOWNS: Dictionary[String, int] = {"pull": 2}
const COOLDOWN_COUNTERS: Dictionary[String, StringName] = {"pull": &"pull_cooldown"}
## 물약 동작이 쓰는 아이템 종류(id). 이 동작의 남은 횟수는 그 종류의 물약 칸 수다(#575).
const POTION_ITEM: Dictionary[String, String] = {"potion": "healing_potion", "oil_bottle": "oil_bottle"}
## 막 시작에 회복하는 횟수. 물약은 보유 개수라서 회복하지 않는다.
const USES_PER_ACT: Dictionary[String, int] = {
	"second_wind": 1, "disengage": 2, "firework_arrow": 1, "arrow_barrage": 1
}
## 새 전투(스테이지)가 시작될 때 회복하는 횟수 (5-3).
const USES_PER_COMBAT: Dictionary[String, int] = {
	"cross_slash": 1, "steel_charge": 1, "battle_cry": 1, "oil_throw": 1, "whistle": 1, "stealth": 1, "vine_pull": 1, "stone_armor": 2, "stone_fairy": 1
}
## 돌갑옷의 AC 보너스(마법사 문서). 중첩하지 않는다.
const STONE_ARMOR_BONUS: int = 2
## 성스러운 장막과 전투의 함성의 기간. 시전자 턴 시작마다 1씩 준다.
const SHIELD_TURNS: int = 3
const BATTLE_CRY_TURNS: int = 2
## 산만함(효시)의 기간. 시전자(궁수) 턴 시작마다 1씩 준다.
const DISTRACTION_TURNS: int = 2
## 피해 능력치를 명중 능력치와 다르게 지정한 동작 (능력치 기획서 4-9). 반격은 명중굴림 없이 민첩으로 피해를 준다.
## 동작 이름으로 찾으므로 기회 공격("opportunity")은 "attack"과 따로 지정한다.
static var DAMAGE_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"counter": CombatUnit.Ability.AGILITY, "bow_bash": CombatUnit.Ability.STRENGTH,
	"firework_arrow": CombatUnit.Ability.FINESSE
}
## 명중 능력치를 공격 능력치와 다르게 지정한 동작. 활 후려치기는 힘 d6이다 (궁수 문서).
const HIT_ABILITIES: Dictionary[String, CombatUnit.Ability] = {"bow_bash": CombatUnit.Ability.STRENGTH}
## 원거리 요인(옆에 적 불리, 고지대 유리)을 받지 않는 근접 동작. 원거리 공격자가 써도 근접이다.
const MELEE_ACTIONS: Array[String] = ["bow_bash"]
## 내성굴림 동작의 시전 능력치(DC)와 대상의 내성 능력치 (4-3, 8장). 기존 동작은 현행(힘)을 유지한다.
const CAST_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"spin": CombatUnit.Ability.STRENGTH, "shove": CombatUnit.Ability.STRENGTH, "pull": CombatUnit.Ability.STRENGTH,
	"fog": CombatUnit.Ability.HEALTH, "firework_arrow": CombatUnit.Ability.INTELLIGENCE, "whistle": CombatUnit.Ability.FINESSE,
	"vine_pull": CombatUnit.Ability.INTELLIGENCE
}
## 회전회오리는 대상이 민첩으로 막는다(#500 결정). DC는 시전 능력치(힘)라 그대로다.
const SAVE_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"spin": CombatUnit.Ability.AGILITY, "shove": CombatUnit.Ability.STRENGTH, "pull": CombatUnit.Ability.STRENGTH,
	"fog": CombatUnit.Ability.HEALTH, "firework_arrow": CombatUnit.Ability.AGILITY, "whistle": CombatUnit.Ability.WILL,
	"vine_pull": CombatUnit.Ability.STRENGTH
}
## 스킬의 DC 보정. 지정이 없으면 0이다. 지금 있는 스킬은 모두 0이라 비어 있다.
static var DC_BONUSES: Dictionary[String, int] = {}
## 아군 스킬과 공용 동작의 아이콘. 48px 원본(64px 설계 격자)이다.
const ICON_PATH: String = "res://scenes/combat/art/icons/skills/%s.png"
const ITEM_ICON_PATH: String = "res://scenes/combat/art/icons/items/%s.png"
## #362: 스킬과 정비 아이템 그림의 표시 크기(논리 px). 버튼·칸의 입력 영역은 각 화면이 따로 유지한다.
const ICON_SIZE: int = 24
## 패시브 칸의 아이콘은 32px 원본을 0.5배로 써 16 논리px다(#517). 칸 크기는 #910부터 28×28이다.
const PASSIVE_ICON_SIZE: int = 16
const PASSIVE_ICON_PATH: String = "res://scenes/combat/art/icons/passives/%s.png"


static func resource_of(action: String) -> CombatUnit.TurnResource:
	for index: int in range(GROUPS.size()):
		if action in GROUPS[index]:
			return index as CombatUnit.TurnResource
	return CombatUnit.TurnResource.ACTION


## 칸에 그릴 비용 기호의 자원 번호(0 행동, 1 보조 행동, 2 반응). 묶음의 자원에 함께 쓰는 보조 행동을 잇고 이동력은 기호가 없다(#517).
static func cost_marks(action: String) -> Array[int]:
	var marks: Array[int] = [GROUPS.find_custom(func(group: Array) -> bool: return action in group)]
	if EXTRA_COSTS.get(action, ExtraCost.NONE) == ExtraCost.BONUS_ACTION:
		marks.append(1)
	return marks


## 동작의 명중굴림 능력치. 지정이 없으면 유닛의 공격 능력치다.
static func hit_ability(actor: CombatUnit, action: String) -> CombatUnit.Ability:
	return HIT_ABILITIES.get(action, actor.get_attack_ability())


## 동작의 피해 굴림 능력치. 지정이 없으면 명중 능력치, 내성굴림 동작은 시전 능력치다.
static func damage_ability(actor: CombatUnit, action: String) -> CombatUnit.Ability:
	return DAMAGE_ABILITIES.get(action, CAST_ABILITIES.get(action, hit_ability(actor, action)))


## 시전 때 정하는 내성굴림 동작의 DC. 대상이 어떤 능력치로 막든 같다 (4-3).
static func save_dc(actor: CombatUnit, action: String) -> int:
	return CombatChecks.save_dc(actor.get_ability_sides(CAST_ABILITIES[action]), actor.get_attack_bonus(),
		DC_BONUSES.get(action, 0), actor.get_ability_modifier(CAST_ABILITIES[action]))


## 유닛의 기본 공격 동작. 공용 공격을 대신하는 직업(마법사 쐐기돌)은 그 동작이다(#1002).
static func basic_attack(actor: CombatUnit) -> String:
	if actor == null:
		return "attack"
	return CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally).get("basic_attack", "attack")


static func belongs_to(actor: CombatUnit, action: String) -> bool:
	if action == "jump":
		return not actor.is_summon()
	# 기회 공격은 근접 기본 공격을 가진 모든 유닛의 공용 동작이다 (5-2).
	if action == "opportunity":
		return actor.get_attack_range() == 1
	var definition: Dictionary = CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally)
	# 아군 소환수는 몬스터처럼 정의의 동작(근접 기본 공격)만 쓴다. 점프·밀치기·물약 같은 공용 동작도 없다(마법사 문서).
	if actor.is_summon():
		return action in definition.get("actions", [])
	if not actor.is_ally:
		return action in definition.get("actions", [])
	# 기본 공격을 자기 동작으로 대신하는 직업(마법사 쐐기돌)은 공용 공격을 갖지 않는다.
	if action == "attack" and definition.has("basic_attack"):
		return false
	# 정의에 없는 동작(지운 옛 스킬 등)은 누구의 것도 아니다.
	if (action not in NAMES and action not in PASSIVES) or action in MONSTER_ONLY:
		return false
	if CombatLoot.is_item_granted_action(action):
		return action in CombatLoot.granted_actions_for_unit(actor)
	if CombatUnitDefinitions.is_class_action(action):
		return action in definition.get("class_actions", [])
	return true


## 남은 횟수. 횟수 제한이 없는 동작은 -1이다.
static func uses_left(actor: CombatUnit, action: String) -> int:
	if action in POTION_ITEM:
		return actor.potion_count(POTION_ITEM[action])
	return int(actor.get(USE_COUNTERS[action])) if action in USE_COUNTERS else -1


## 동작을 지금 쓰지 못하게 하는 비용 쪽 이유(#841). 대상·조준·기절·넘어짐·자기 턴은 보지 않는다.
## 순서는 사용 불가 이유 문구의 우선순위다(집중 → 횟수 → 턴 자원 → 이동력 → 직업 → 쉬는 턴).
## 집중 중인 유닛은 행동·보조 행동·반응을 모두 쓸 수 없다(마법사 문서 「개미지옥」). 이동은 동작이 아니라 여기서 막지 않는다.
enum Shortfall {
	NONE,
	CONCENTRATING,
	USES,
	RESOURCE,
	MOVEMENT,
	NOT_OWNED,
	COOLDOWN
}


## 고정 이동력 비용. 점프(JUMP_MOVEMENT)는 칸 수와 오르는 높이로 정해져 CombatActions.jump_cells가 따로 본다.
static func movement_cost(action: String) -> int:
	return 1 if EXTRA_COSTS.get(action, ExtraCost.NONE) == ExtraCost.MOVEMENT else 0


## 직업·횟수·턴 자원·고정 추가 비용·쉬는 턴 가운데 처음으로 모자란 것. 모두 갖췄으면 NONE이다.
## check_ownership이 false면 직업 소속은 보지 않고 비용·횟수·쉬는 턴만 본다(AI가 직접 시전하는 독안개 등).
## after_move가 true면 이동한 뒤를 본다. 이동하면 집중이 끝나므로 집중은 막지 않는다.
static func shortfall(actor: CombatUnit, action: String, check_ownership: bool = true, after_move: bool = false) -> Shortfall:
	if actor.concentration_turns > 0 and not after_move:
		return Shortfall.CONCENTRATING
	if uses_left(actor, action) == 0:
		return Shortfall.USES
	if (_resource_left(actor, resource_of(action)) == 0
			or EXTRA_COSTS.get(action, ExtraCost.NONE) == ExtraCost.BONUS_ACTION and actor.bonus_action_left == 0):
		return Shortfall.RESOURCE
	if actor.movement_left < movement_cost(action):
		return Shortfall.MOVEMENT
	if check_ownership and not belongs_to(actor, action):
		return Shortfall.NOT_OWNED
	if action in COOLDOWN_COUNTERS and int(actor.get(COOLDOWN_COUNTERS[action])) > 0:
		return Shortfall.COOLDOWN
	return Shortfall.NONE


## 비용 쪽으로 지금 쓸 수 있는지. 대상과 조준은 CombatActions가 따로 본다.
static func is_ready(actor: CombatUnit, action: String, check_ownership: bool = true, after_move: bool = false) -> bool:
	return shortfall(actor, action, check_ownership, after_move) == Shortfall.NONE


## 동작의 비용을 낸다: 묶음의 턴 자원, 함께 쓰는 보조 행동·고정 이동력, 횟수(물약은 아이템), 쉬는 턴. 점프의 이동력은 부른 쪽이 낸다.
static func pay(actor: CombatUnit, action: String) -> void:
	actor.spend_resource(resource_of(action))
	if EXTRA_COSTS.get(action, ExtraCost.NONE) == ExtraCost.BONUS_ACTION:
		actor.spend_resource(CombatUnit.TurnResource.BONUS_ACTION)
	var movement: int = movement_cost(action)
	if movement > 0:
		actor.spend_movement(movement)
	spend_use(actor, action)
	if action in COOLDOWNS:
		actor.set(COOLDOWN_COUNTERS[action], COOLDOWNS[action])


static func _resource_left(actor: CombatUnit, resource: CombatUnit.TurnResource) -> int:
	match resource:
		CombatUnit.TurnResource.BONUS_ACTION:
			return actor.bonus_action_left
		CombatUnit.TurnResource.REACTION:
			return actor.reaction_left
	return actor.action_left


static func spend_use(actor: CombatUnit, action: String) -> void:
	if action in POTION_ITEM:
		actor.take_potion(POTION_ITEM[action])
	elif action in USE_COUNTERS:
		actor.set(USE_COUNTERS[action], uses_left(actor, action) - 1)


## 막당 마법 슬롯 최대치. 지하수의 인도자를 끼면 한 칸 는다(유니크 아이템 3-5).
static func max_spell_slots(unit: CombatUnit) -> int:
	return SPELL_SLOTS + (CombatLoot.spell_slot_bonus(unit.weapon) if unit.is_ally else 0)


static func restore_uses(unit: CombatUnit) -> void:
	for action: String in USES_PER_ACT:
		unit.set(USE_COUNTERS[action], USES_PER_ACT[action])
	unit.refill_spell_slots()


static func restore_combat_uses(unit: CombatUnit) -> void:
	for action: String in USES_PER_COMBAT:
		unit.set(USE_COUNTERS[action], USES_PER_COMBAT[action])


## 복합 비용의 호버 문구. 자원 하나만 쓰는 동작은 빈 문자열이다 (5-3).
static func cost_text(action: String) -> String:
	if action not in EXTRA_COSTS:
		return ""
	var names: Array[String] = [TranslationServer.tr("행동 1"), TranslationServer.tr("보조 행동 1"), TranslationServer.tr("반응 1")]
	var extra: String = {
		ExtraCost.BONUS_ACTION: TranslationServer.tr("보조 행동 1"),
		ExtraCost.MOVEMENT: TranslationServer.tr("이동력 1"),
		ExtraCost.JUMP_MOVEMENT: TranslationServer.tr("이동력(칸 수와 오르는 높이)")
	}[EXTRA_COSTS[action]]
	return TranslationServer.tr("비용: %s + %s") % [names[resource_of(action)], extra]


## 막당 횟수의 호버 문구. 전투 중에는 남은 횟수를 함께 보인다.
static func act_uses_text(actor: CombatUnit, action: String) -> String:
	if action in SPELL_SLOT_ACTIONS:
		return TranslationServer.tr("마법 슬롯 1 · 막당 %d칸 · %d칸 남음") % [max_spell_slots(actor), actor.spell_slots]
	if action not in ["firework_arrow", "arrow_barrage"]:
		return ""
	return TranslationServer.tr("막당 %d회 · %d회 남음") % [USES_PER_ACT[action], uses_left(actor, action)]


## 전투마다 횟수의 호버 문구. 전투 중에는 남은 횟수를 함께 보인다 (5-3).
static func combat_uses_text(actor: CombatUnit, action: String) -> String:
	if action not in USES_PER_COMBAT:
		return ""
	return TranslationServer.tr("전투마다 %d회 · %d회 남음") % [USES_PER_COMBAT[action], uses_left(actor, action)]


## 장난스러운 화살의 지능 d6 눈 → 속성 (궁수 문서). 1은 삐끗(빈 문자열), 2~3 물, 4~6 화염.
static func trick_attribute(face: int) -> String:
	if face <= 1:
		return ""
	return "water" if face <= 3 else "fire"


## 일어서기 비용: 최대 이동력의 절반을 올림 (궁수 3, 전사 2).
static func standing_cost(max_movement: int) -> int:
	return ceili(max_movement / 2.0)


## 동작의 피해 보정. 강철 돌진은 기타 가산치를 더하지 않는다 (전사 문서).
static func damage_bonus(actor: CombatUnit, action: String) -> int:
	return 0 if action in ["steel_charge", "firework_arrow", "trick_arrow"] else actor.get_damage_bonus()


## 적 전용 스킬처럼 아이콘이 없으면 null이다.
static func icon_of(action: String) -> Texture2D:
	var path: String = ICON_PATH % ("aegisal" if action == "arrow_barrage" else action)
	if not ResourceLoader.exists(path) and action in POTION_ITEM:
		# 스킬 아이콘이 없는 물약류는 정비 화면의 아이템 아이콘을 쓴다(#576).
		path = ITEM_ICON_PATH % action
	elif not ResourceLoader.exists(path) and CombatLoot.is_item_granted_action(action):
		# 전용 스킬 아이콘이 나오기 전에는 부여 아이템의 아이콘을 임시로 쓴다.
		path = CombatLoot.granted_action_icon_path(action)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## 패시브 칸의 아이콘. 없으면 null이라 칸이 이름 첫 글자로 되돌아간다.
static func passive_icon_of(passive: String) -> Texture2D:
	var path: String = PASSIVE_ICON_PATH % passive
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## 호버의 사거리 줄. range_kind·range_bounds·target_mode에서 만든다.
static func range_text(actor: CombatUnit, action: String) -> String:
	match action:
		"sweep":
			return TranslationServer.tr("사거리: 정면 반달 5칸")
		"whistle":
			return TranslationServer.tr("사거리: 상하좌우 한 방향의 세 줄 띠")
		"jump":
			return TranslationServer.tr("사거리: 1~2칸")
		"reflex":
			return TranslationServer.tr("사거리: 자신, 이동 상하좌우 1칸")
		"battle_cry":
			return TranslationServer.tr("사거리: 모든 아군")
		"vine_pull":
			return TranslationServer.tr("사거리: 반경 2칸(비인접 적)")
		"rock_wall":
			return TranslationServer.tr("사거리: 1~4칸, 높이 차 1 이하")
		"rock_wall_dismiss":
			return TranslationServer.tr("사거리: 내 바위벽, 거리 제한 없음")
		"rock_sled":
			return TranslationServer.tr("사거리: 아군(본인 포함), 거리 제한 없음")
		"stone_armor":
			return TranslationServer.tr("사거리: 아군 0~4칸(본인 포함), 높이 차 1 이하")
		"stone_fairy":
			return TranslationServer.tr("사거리: 1~4칸의 빈 땅, 높이 차 1 이하")
		"antlion":
			return TranslationServer.tr("사거리: %d~%d칸 곡사, 범위 3×3") % [aim_min_range(action), aim_range(actor, action)]
		"fissure":
			return TranslationServer.tr("사거리: %d~%d칸 곡사, 일직선 3칸") % [aim_min_range(action), aim_range(actor, action)]
	match range_kind(action):
		RangeKind.WEAPON:
			var attack_range: int = range_bounds(actor, action).y
			return TranslationServer.tr("사거리: 인접1칸") if attack_range == 1 else TranslationServer.tr("사거리: 1~%d칸") % attack_range
		RangeKind.ADJACENT:
			return TranslationServer.tr("사거리: 인접1칸")
		RangeKind.FIXED:
			var bounds: Vector2i = range_bounds(actor, action)
			return TranslationServer.tr("사거리: %d~%d칸") % [bounds.x, bounds.y]
		RangeKind.AIM:
			var bounds: Vector2i = range_bounds(actor, action)
			if bounds.x == 0 and AIM_RADII.get(action, 0) == 1:
				return TranslationServer.tr("사거리: 0~%d칸 곡사, 반경 1") % bounds.y
			return TranslationServer.tr("사거리: 1~%d칸 곡사") % bounds.y
	if target_mode(action) == TargetMode.SELF:
		return TranslationServer.tr("사거리: 자신")
	return ""


## 호버의 사거리·피해 또는 회복·판정 줄. 현재 장비의 명중·피해 보정을 반영한다.
## 회전회오리는 units 가운데 살아 있는 반대편 유닛마다 내성 성공률을 더한다.
static func details(actor: CombatUnit, action: String, units: Array[CombatUnit] = []) -> String:
	var range_line: String = range_text(actor, action)
	var weapon: String = damage_text(actor, action)
	var hit: String = TranslationServer.tr("%s %+d 대 AC") % [CombatUnit.ability_text(actor, actor.get_attack_ability()),
		actor.get_hit_bonus()]
	var lines: Array[String] = []
	match action:
		"attack", "opportunity", "cross_slash", "steel_charge":
			lines = [range_line, weapon, TranslationServer.tr("판정: %s") % hit]
		"arrow_barrage":
			lines = [range_line, weapon, TranslationServer.tr("판정: 발마다 %s") % hit]
		"sweep":
			var bonus: int = damage_bonus(actor, action)
			lines = [range_line, TranslationServer.tr("피해: %s ÷2 올림%s") % [
				CombatUnit.ability_text(actor, damage_ability(actor, action)),
				"" if bonus == 0 else " %+d" % bonus], TranslationServer.tr("판정: 대상마다 %s") % hit]
		"keystone":
			var keystone_bonus: int = damage_bonus(actor, action)
			lines = [range_line, TranslationServer.tr("피해: %s ÷2 올림%s") % [
				CombatUnit.ability_text(actor, damage_ability(actor, action)),
				"" if keystone_bonus == 0 else " %+d" % keystone_bonus], TranslationServer.tr("판정: %s") % hit]
		"counter":
			lines = [range_line, TranslationServer.tr("피해: %s") % counter_damage_text(actor),
				TranslationServer.tr("판정: 없음(반드시 명중)")]
		"bow_bash":
			var bash_hit: String = TranslationServer.tr("%s %+d 대 AC") % [
				CombatUnit.ability_text(actor, hit_ability(actor, action)), actor.get_hit_bonus()]
			lines = [range_line, weapon, TranslationServer.tr("판정: %s, 명중하면 1칸 밀침") % bash_hit]
		"aegisal":
			lines = [range_line, TranslationServer.tr("애기살 %d발 남음") % actor.aegisal_left,
				TranslationServer.tr("판정: 없음")]
		"shove", "pull", "vine_pull":
			lines = [range_line, TranslationServer.tr("판정: 대상의 %s 내성 대 DC %d, 성공하면 버팀") % [
				CombatUnit.ability_name(SAVE_ABILITIES[action]), save_dc(actor, action)]]
		"jump", "disengage", "rock_wall_dismiss":
			lines = [range_line, TranslationServer.tr("판정: 없음")]
		"stone_armor":
			lines = [range_line, TranslationServer.tr("효과: AC +%d, 대상이 이동하기 전까지") % STONE_ARMOR_BONUS,
				TranslationServer.tr("판정: 없음")]
		"stone_fairy":
			lines = [range_line, TranslationServer.tr("효과: 소환수 1마리(HP 10, AC 5, 이동력 4, 근접 힘 d4)"),
				TranslationServer.tr("판정: 없음")]
		"rock_wall":
			lines = [range_line, TranslationServer.tr("효과: 높이 2, 내구도 10, 동시에 2개"), TranslationServer.tr("판정: 없음")]
		"reflex":
			lines = [range_line, TranslationServer.tr("판정: 없음(명중이 확정된 공격)")]
		"stealth":
			lines = [range_line, TranslationServer.tr("효과: 다음 내 턴 시작까지 지정 불가"),
				TranslationServer.tr("판정: 없음")]
		"oil_throw", "oil_bottle":
			lines = [range_line, TranslationServer.tr("효과: 기름 장판 십자 5칸, 3턴"), TranslationServer.tr("판정: 없음")]
		"antlion":
			lines = [range_line, TranslationServer.tr("효과: 개미지옥 3×3, 집중 최대 %d턴") % CONCENTRATION_TURNS,
				TranslationServer.tr("판정: 떠나는 유닛의 힘 내성 대 DC %d") % CombatGrounds.ESCAPE_DC]
		"rock_sled":
			lines = [range_line, TranslationServer.tr("효과: 걸어서 %d칸 안의 빈 칸으로 이동, 이동력 소모 없음") % ROCK_SLED_DISTANCE,
				TranslationServer.tr("판정: 없음")]
		"fissure":
			lines = [range_line, TranslationServer.tr("효과: 일직선 3칸 낭떠러지, 집중 최대 %d턴") % CONCENTRATION_TURNS,
				TranslationServer.tr("판정: 없음")]
		"trick_arrow":
			lines = [range_line,
				TranslationServer.tr("피해: 지능 d%d 눈(명중하면)") % actor.get_ability_sides(CombatUnit.Ability.INTELLIGENCE),
				TranslationServer.tr("판정: %s, 속성은 명중과 무관") % hit]
		"firework_arrow":
			lines = [range_line, TranslationServer.tr("피해: %s") % _firework_damage_text(actor),
				TranslationServer.tr("판정: 대상의 민첩 내성 대 DC %d, 성공하면 피해 절반") % save_dc(actor, action)]
		"whistle":
			lines = [range_line,
				TranslationServer.tr("효과: 실패하면 산만함 %d턴, 피해 없음") % DISTRACTION_TURNS,
				TranslationServer.tr("판정: 대상의 의지 내성 대 DC %d") % save_dc(actor, action)]
		"second_wind":
			lines = [range_line, TranslationServer.tr("회복: 1d10+1"), TranslationServer.tr("판정: 없음")]
		"potion":
			lines = [range_line, TranslationServer.tr("회복: 2d4+2"), TranslationServer.tr("판정: 없음")]
		"holy_veil":
			lines = [range_line, TranslationServer.tr("방어막: %s") % CombatUnit.ability_text(actor, CombatUnit.Ability.HEALTH),
				TranslationServer.tr("판정: 없음")]
		"battle_cry":
			lines = [range_line, TranslationServer.tr("명중 보너스: %s") % CombatUnit.ability_text(actor, CombatUnit.Ability.WILL),
				TranslationServer.tr("판정: 없음")]
		"spin":
			lines = [range_line, weapon, TranslationServer.tr("판정: 대상의 %s 내성 대 DC %d, 성공하면 피해 절반") % [
				CombatUnit.ability_name(SAVE_ABILITIES[action]), save_dc(actor, action)]]
			var chances: Array[String] = []
			for unit: CombatUnit in units:
				if unit.hit_points > 0 and unit.is_ally != actor.is_ally:
					chances.append(save_chance_text(actor, unit, action))
			if not chances.is_empty():
				lines.append(TranslationServer.tr("내성 성공률: %s") % " · ".join(chances))
	if action in ["attack", "arrow_barrage"] and actor.aegisal_left > 0:
		lines.append(TranslationServer.tr("애기살 %d발: 피해 굴림 2번 중 높은 값") % actor.aegisal_left)
	for line: String in [cost_text(action), combat_uses_text(actor, action), act_uses_text(actor, action)]:
		if not line.is_empty():
			lines.append(line)
	return "\n".join(lines)


## 대상의 내성굴림 요인. 굴리는 쪽(대상)의 요인만 센다 (4-7).
## 넘어진 대상은 민첩 내성에, 산만함인 대상은 효시를 뺀 모든 내성에 불리 요인 하나를 받는다
## (궁수 문서 「효시」: 효시의 내성굴림 자체에는 산만함이 적용되지 않는다. 전투 시스템 기획서 6-7).
static func save_factors(target: CombatUnit, ability: CombatUnit.Ability, action: String = "") -> CombatChecks.RollFactors:
	var factors: CombatChecks.RollFactors = CombatChecks.RollFactors.new()
	if target.fallen and ability == CombatUnit.Ability.AGILITY:
		factors.add_disadvantage(TranslationServer.tr("넘어짐"))
	if target.distracted_turns > 0 and action != "whistle":
		factors.add_disadvantage(TranslationServer.tr("산만함"))
	return factors


## 대상의 내성굴림 유리/불리.
static func save_mode(target: CombatUnit, ability: CombatUnit.Ability, action: String = "") -> CombatChecks.RollMode:
	return save_factors(target, ability, action).mode()


## 로그의 굴림 방식 글(개발 결정, #500). 요인이 없으면 `일반`이고, 한쪽만 있으면 `불리: 산만함`,
## 양쪽이 있으면 결과 방식을 앞에 두고 `일반 · 유리: 고지대 · 불리: 산만함`으로 적는다.
static func roll_mode_text(mode: CombatChecks.RollMode, factors: CombatChecks.RollFactors) -> String:
	var name: String = TranslationServer.tr("유리") if mode == CombatChecks.RollMode.ADVANTAGE else (
		TranslationServer.tr("불리") if mode == CombatChecks.RollMode.DISADVANTAGE else TranslationServer.tr("일반"))
	var good: String = ", ".join(factors.advantages)
	var bad: String = ", ".join(factors.disadvantages)
	if good.is_empty() and bad.is_empty():
		return name
	if bad.is_empty():
		return TranslationServer.tr("%s: %s") % [name, good]
	if good.is_empty():
		return TranslationServer.tr("%s: %s") % [name, bad]
	return TranslationServer.tr("%s · 유리: %s · 불리: %s") % [name, good, bad]


## 내성 성공률 글. 요인이 붙은 대상은 이유를 괄호로 덧붙인다(개발 결정, #500). 예: `풋내기 야만인 0.0% (불리: 산만함)`.
static func save_chance_text(actor: CombatUnit, target: CombatUnit, action: String) -> String:
	var text: String = "%s %.1f%%" % [target.get_display_name(), save_chance(actor, target, action) * 100.0]
	var factors: CombatChecks.RollFactors = save_factors(target, SAVE_ABILITIES[action], action)
	if factors.advantages.is_empty() and factors.disadvantages.is_empty():
		return text
	return text + " (%s)" % roll_mode_text(factors.mode(), factors)


## 밀치기에 내성굴림이 있는지. 기절한 대상과 아군은 판정 없이 밀린다 (8장).
static func shove_saves(actor: CombatUnit, target: CombatUnit) -> bool:
	return not target.is_stunned and actor.is_ally != target.is_ally


## 대상의 실제 내성 성공률. 내성 능력치 주사위, 주사위 레벨, 장비의 해당 능력치 가감, 방어 가산, 유리/불리와 절대면을 반영한다.
static func save_chance(actor: CombatUnit, target: CombatUnit, action: String) -> float:
	return CombatChecks.save_chance(target.get_ability_sides(SAVE_ABILITIES[action]), target.get_defense_bonus(),
		save_dc(actor, action), save_mode(target, SAVE_ABILITIES[action], action), target.get_ability_modifier(SAVE_ABILITIES[action]))


## 호버의 피해 줄. 피해 능력치가 명중 능력치와 다르면 둘을 함께 보인다 (4-9).
static func damage_text(actor: CombatUnit, action: String) -> String:
	var hit: CombatUnit.Ability = hit_ability(actor, action)
	var ability: CombatUnit.Ability = damage_ability(actor, action)
	var bonus: String = "" if damage_bonus(actor, action) == 0 else "%+d" % damage_bonus(actor, action)
	if ability == hit:
		return TranslationServer.tr("피해: %s%s") % [CombatUnit.ability_text(actor, ability), bonus]
	return TranslationServer.tr("피해: 명중 %s → 피해 %s%s") % [CombatUnit.ability_text(actor, hit),
		CombatUnit.ability_text(actor, ability), bonus]


static func counter_damage_text(actor: CombatUnit) -> String:
	var bonus: int = damage_bonus(actor, "counter")
	return CombatUnit.ability_text(actor, damage_ability(actor, "counter")) + ("" if bonus == 0 else "%+d" % bonus)


static func _firework_damage_text(actor: CombatUnit) -> String:
	var ability: CombatUnit.Ability = damage_ability(actor, "firework_arrow")
	var modifier: int = actor.get_ability_modifier(ability)
	return TranslationServer.tr("솜씨 d%d 두 번의 합%s") % [
		actor.get_ability_sides(ability), "" if modifier == 0 else " %+d" % modifier]


static func effect(actor: CombatUnit, action: String) -> String:
	if action == "attack":
		return TranslationServer.tr("인접한 적을 기본 공격합니다.") if actor.get_attack_range() == 1 else TranslationServer.tr("1~%d칸 원거리 공격.\n옆에 적이 있으면 불리.") % actor.get_attack_range()
	# 패시브 칸이 정해지기 전까지 괴력의 사내는 기회 공격 호버로 안내한다 (#434).
	if action == "opportunity" and belongs_to(actor, "brawn"):
		return EFFECTS[action] + "\n" + TranslationServer.tr("괴력의 사내: 명중하면 대상의 이동을 멈춥니다.")
	if action == "firework_arrow":
		return TranslationServer.tr("칸을 겨눕니다(발밑도 가능). 반경 1의 모든 유닛이 민첩 내성(DC %d).\n피해 %s, 성공하면 절반.\n아군과 자신도 맞습니다. 기름은 점화됩니다.") % [
			save_dc(actor, action), _firework_damage_text(actor)]
	return EFFECTS.get(action, "")
