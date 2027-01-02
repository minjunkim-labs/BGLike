class_name CombatActionRules
extends RefCounted
## 스킬과 공용 동작의 정의. 비용 자원, 직업 제한, 막당 횟수와 설명을 한 곳에 둔다.

## 비용 자원(행동, 보조 행동, 반응) 순서의 묶음. HUD의 배치 순서이기도 하다.
## 복합 비용 스킬은 첫 자원의 묶음에 둔다(십자 베기는 임시로 행동, 9-3).
const GROUPS: Array[Array] = [
	["attack", "arrow_barrage", "sweep", "cross_slash", "battle_cry", "spawn", "pull", "spin", "trick_arrow", "firework_arrow", "whistle", "keystone", "rock_wall", "antlion", "sandstorm", "crust_wave", "rock_sled"],
	["holy_veil", "steel_charge", "vine_pull", "second_wind", "aegisal", "bow_bash", "disengage", "shove", "jump", "potion", "mana_potion", "oil_bottle", "poison_fog_bottle", "water_bottle", "oil_throw", "stealth", "stone_armor", "stone_fairy"],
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
	"shove": TranslationServer.tr("밀치기"), "potion": TranslationServer.tr("회복 물약"), "mana_potion": TranslationServer.tr("마나 물약"), "oil_bottle": TranslationServer.tr("기름병"),
	"poison_fog_bottle": TranslationServer.tr("독안개 병"), "water_bottle": TranslationServer.tr("물병"), "opportunity": TranslationServer.tr("기회 공격"),
	"spawn": TranslationServer.tr("새끼 낳기"), "pull": TranslationServer.tr("만능팔"), "spin": TranslationServer.tr("회전회오리"), "jump": TranslationServer.tr("점프"),
	"counter": TranslationServer.tr("반격"), "oil_throw": TranslationServer.tr("기름병 던지기"),
	"trick_arrow": TranslationServer.tr("장난스러운 화살"), "firework_arrow": TranslationServer.tr("폭죽 화살"),
	"reflex": TranslationServer.tr("반사신경"), "whistle": TranslationServer.tr("효시"), "stealth": TranslationServer.tr("은신"),
	"vine_pull": TranslationServer.tr("덩굴 끌기"),
	"arrow_barrage": TranslationServer.tr("애기살 퍼붓기"), "keystone": TranslationServer.tr("쐐기돌"),
	"rock_wall": TranslationServer.tr("바위벽"),
	"antlion": TranslationServer.tr("개미지옥"),
	"sandstorm": TranslationServer.tr("모래폭풍"),
	"crust_wave": TranslationServer.tr("지각 해일"),
	"rock_sled": TranslationServer.tr("바위 썰매"),
	"stone_armor": TranslationServer.tr("모래갑옷"),
	"stone_fairy": TranslationServer.tr("돌멩이 요정")
})
## 고정한 설명의 조건과 예외. 핵심 효과는 CombatSkillGuide.INTROS에 있다. 조작 방법, 고를 때 맵이 보여 주는 것, 버튼이 이유로 알리는 사용 불가 조건은 적지 않는다.
static var EFFECTS: Dictionary[String, String]:
	get:
		return _effects.value()
static var _effects: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"arrow_barrage": TranslationServer.tr("발사: 최대 %d발\n대상이 쓰러지면: 남은 화살은 소멸"),
	"jump": TranslationServer.tr("내려가기: 높이 3 이상이면 피해\n이동력: 칸 수 + 오르는 높이"),
	"spawn": TranslationServer.tr("인접한 빈 칸에 새끼 거미 1마리를 만듭니다."),
	"spin": TranslationServer.tr("자신을 둘러싼 3×3칸에서 높이 ±1인 모든 아군이 각자 민첩 내성굴림을 합니다.\n성공하면 피해가 절반이 됩니다.\n밀어내지 않습니다.\n횟수와 쉬는 턴의 제한이 없습니다."),
	"second_wind": TranslationServer.tr("HP를 1d10+1 회복합니다.\n최대 HP를 넘지 않습니다."),
	"sweep": TranslationServer.tr("방향: 대각선 가능\n명중굴림: 모든 적에게 적용\n피해: 적마다 굴림\n맞는 대상: 적만, 높이 ±1\n적이 없어도: 사용 가능"),
	"cross_slash": TranslationServer.tr("명중굴림: 2회 모두에 적용\n피해: 타격마다 굴림\n첫 타격에 쓰러지면: 둘째 타격 취소"),
	"steel_charge": TranslationServer.tr("빗나가면: 밀치기와 전진 없음\n대상이 쓰러져도: 그 칸으로 전진\n막힌 칸, 보스: 피해만\n전진 중: 기회 공격 받지 않음"),
	"holy_veil": TranslationServer.tr("피해: HP보다 방어막이 먼저 흡수\n다시 쓰면: 더 큰 값 유지"),
	"battle_cry": TranslationServer.tr("대상: 지금 서 있는 아군만\n전사가 쓰러져도: 유지"),
	"aegisal": TranslationServer.tr("기본 공격마다: 1발 소모, 피해를 2번 굴려 높은 값 적용\n전투가 끝나면: 소멸"),
	"bow_bash": TranslationServer.tr("명중하면: 내성굴림 없이 밀림\n막힌 칸, 보스: 피해만\n주변에 적이 있어도: 불리 없음"),
	"pull": TranslationServer.tr("%d~%d칸 떨어진 대상을 끌어옵니다.\n대상이 힘 내성굴림에 성공하면 버팁니다.\n피해를 주지 않고, 기회 공격이 일어나지 않습니다.\n다음 턴에는 쓸 수 없습니다.") % [PULL_MIN_RANGE, PULL_RANGE],
	"disengage": TranslationServer.tr("이번 턴의 남은 이동에서 기회 공격을 받지 않습니다.\n공격은 하지 않습니다."),
	"shove": TranslationServer.tr("방향: 대각선 가능\n기절한 대상, 아군: 판정 없이 밀림\n보스: 면역"),
	"potion": TranslationServer.tr("회복량: 최대 HP까지"),
	"opportunity": TranslationServer.tr("강제 이동: 공격하지 않음\n주변 안에서 이동: 공격하지 않음"),
	"counter": TranslationServer.tr("조건: 나를 노린 명중굴림이 빗나감"),
	"oil_throw": TranslationServer.tr("조준 불가: 가려진 칸\n진입, 이탈: 턴마다 한 번 내성굴림\n불이 닿으면: 위의 대상에게 화상 %d중첩, 최대 %d중첩\n기름병 아이템: 소모하지 않음") % [OIL_BURN_STACKS, OIL_BURN_LIMIT],
	"oil_bottle": TranslationServer.tr("조준 불가: 가려진 칸\n진입, 이탈: 턴마다 한 번 내성굴림\n불이 닿으면: 위의 대상에게 화상 %d중첩, 최대 %d중첩\n소모: 기름병 1개") % [OIL_BURN_STACKS, OIL_BURN_LIMIT],
	"mana_potion": TranslationServer.tr("사용 가능: 마법사만\n회복량: 최대 %d칸까지") % SPELL_SLOTS,
	"poison_fog_bottle": TranslationServer.tr("아군도 걸립니다.\n조준 불가: 가려진 칸\n내성굴림: 깔릴 때, 들어갈 때, 안에서 턴을 시작할 때\n독: %d턴 지속, 턴 시작 시 건강 %d 이상이면 1중첩 해제\n소모: 독안개 병 1개") % [BOTTLE_POISON_TURNS, CombatStatusClock.POISON_DC],
	"water_bottle": TranslationServer.tr("조준 불가: 가려진 칸\n물 칸: 명중굴림 불리, 화상 면역\n소모: 물병 1개"),
	"trick_arrow": TranslationServer.tr("눈 | 속성 | 명중 | 칸 (빗나가도)\n1 | 삐끗 | 피해만 | -\n2~3 | 물 | 화상 해제 | 기름, 불 제거\n4~6 | 화염 | 화상 1중첩 | 기름에 점화\n아군이 있는 칸: 조준 가능\n조준 불가: 가려진 칸"),
	"firework_arrow": TranslationServer.tr("아군과 자신도 맞습니다.\n조준 불가: 가려진 칸\n폭발: 가려진 칸에도 닿음\n기름: 점화"),
	"reflex": TranslationServer.tr("사용 불가: 명중굴림이 없는 공격, 넘어진 동안"),
	"whistle": TranslationServer.tr("맞지 않는 적: 가려진 적"),
	"stealth": TranslationServer.tr("기회 공격: 받지 않음\n범위 공격, 장판: 맞음\n해제: 피해를 주는 공격을 쓰면"),
	"vine_pull": TranslationServer.tr("도착: 내 주변의 빈 칸\n기절한 적: 판정 없이 끌려옴\n보스: 면역"),
	"keystone": TranslationServer.tr("조준: 적, 오브젝트만\n주변에 적이 있으면: 명중굴림 불리 (기절한 적 제외)"),
	"rock_wall": TranslationServer.tr("위치: 유닛, 오브젝트, 장판이 없는 땅\n개수: 최대 %d개, 넘으면 오래된 벽부터 소멸\n해제: 보조 행동, 거리 제한 없음\n적: 길과 조준이 모두 막히면 벽 공격"),
	"antlion": TranslationServer.tr("아군도 걸립니다.\n함정 위: 명중굴림 불리\n함정에서 출발: 이동력 절반(올림), 탈출 판정\n탈출 실패: 그 턴의 이동력 0\n지나갈 때: 판정 없음\n나: 영향 없음\n늘리기: 내 턴마다 마법 슬롯 1로 1턴"),
	"sandstorm": TranslationServer.tr("아군도 맞습니다.\n피해: 안에 선 유닛의 턴이 시작될 때, 판정 없이\n지나갈 때: 피해 없음\n시야: 막지 않음\n나: 영향 없음"),
	"rock_sled": TranslationServer.tr("대상의 이동력: 소모하지 않음\n기회 공격: 받지 않음\n개미지옥, 기름: 판정 없이 탈출\n모래갑옷: 유지"),
	"crust_wave": TranslationServer.tr("아군도 맞고 밀립니다.\n방향: 대각선 불가\n막혀서 2칸을 못 밀리면: 내성굴림, 실패하면 기절 1턴\n물결이 멈추는 곳: 벽, 오브젝트, 높이 차 2 이상\n보스: 피해만"),
	"stone_armor": TranslationServer.tr("이동력으로 이동: 해제\n강제 이동: 유지"),
	"stone_fairy": TranslationServer.tr("행동: 이동과 근접 기본 공격만\n차례: 마법사 바로 뒤, Tab으로 조종\n소멸: 쓰러지거나 전투가 끝나면")
})
## 패시브 칸의 스킬(#457). 자원과 횟수가 없어 NAMES·GROUPS에 넣지 않는다. 아이콘(passive_icon_of)이 없으면 이름 첫 글자를 보인다.
const PASSIVES: Array[String] = ["phalanx", "brawn", "moving_shot", "two_wells"]
static var PASSIVE_NAMES: Dictionary[String, String]:
	get:
		return _passive_names.value()
static var _passive_names: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"phalanx": TranslationServer.tr("팔랑크스"), "brawn": TranslationServer.tr("괴력의 사내"),
	"moving_shot": TranslationServer.tr("무빙샷"), "two_wells": TranslationServer.tr("두 우물")
})
static var PASSIVE_EFFECTS: Dictionary[String, String]:
	get:
		return _passive_effects.value()
static var _passive_effects: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"phalanx": TranslationServer.tr("AC: 건강 주사위가 클수록 증가\n중첩: 없음\n전사가 기절하면: 해제"),
	"brawn": TranslationServer.tr("기회 공격: 건강으로 굴림\n명중하면: 대상의 이동력 0"),
	"moving_shot": TranslationServer.tr("조건: 턴마다 첫 행동 원거리 공격 뒤\n이동력: 소모하지 않음\n기회 공격: 받지 않음\n바로 쓰지 않으면: 소멸"),
	"two_wells": TranslationServer.tr("집중 1개: 행동해도 유지\n집중 2개: 행동하면 1개 종료\n이동하면: 모두 종료\n같은 스킬: 2개 불가")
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
	return TranslationServer.tr("과부하 (%s)\nHP %d 이하: 발동\n턴마다: 행동 2번\n턴 시작: 자신은 피해 %d, 주변의 모든 유닛은 화상 1중첩 (판정 없음)\n물 칸: 화상 해제, 화상 면역") % [
		TranslationServer.tr("켜짐") if unit.overloaded else TranslationServer.tr("꺼짐"),
		unit.overload_threshold(), OVERLOAD_SELF_DAMAGE]


## 이로움(초록)·해로움(빨강) 수치 색(#457). 어두운 패널(#161A22) 위에서 AA 대비를 넘는다.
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
const SELF_TARGET: Array[String] = ["holy_veil", "battle_cry", "second_wind", "aegisal", "disengage", "potion", "mana_potion", "stealth", "vine_pull"]
## 칸을 조준하는 동작. 한 번 눌러 칸(과 범위)을 보고, 같은 칸을 다시 누르면 실행한다.
const AIM_ACTIONS: Array[String] = ["oil_throw", "oil_bottle", "poison_fog_bottle", "water_bottle", "trick_arrow", "firework_arrow", "fog", "keystone", "rock_wall", "antlion", "sandstorm", "stone_armor", "rock_sled", "stone_fairy"]
## 칸을 눌러 방향을 고르는 동작. 휩쓸기는 주변 칸으로 정면 반달을, 효시는 아무 칸으로 세 줄 폭의 띠를, 지각 해일은 아무 칸으로 상하좌우 한 줄을 정한다.
const FACING_ACTIONS: Array[String] = ["sweep", "whistle", "crust_wave"]
## 아무 칸이나 가리켜 방향만 정하는 동작. 누르기 전에도 마우스가 가리키는 쪽을 미리 보인다.
const FREE_FACING_ACTIONS: Array[String] = ["whistle", "crust_wave"]
## 지각 해일이 지나는 칸 수와 유닛을 미는 칸 수 (마법사 문서).
const CRUST_WAVE_LENGTH: int = 3
const CRUST_WAVE_PUSH: int = 2
## 목적지나 착지 칸을 고르는 이동 계열 동작. 걷기는 우클릭, 점프와 무빙샷은 좌클릭이다.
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


## 동작의 최소·최대 사거리(체비쇼프 거리)(Vector2i(min, max)). 거리 범위가 없는 동작은 Vector2i(-1, -1)이다.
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
## 칸 조준 동작의 사거리와 반경 (skill-types.md 5-2). 최소 사거리는 기본 0, 던지는 병은 1(궁수 문서). 기준점(목표 칸)은 기본값이라 필드가 없다. 엄폐에 막히는 동작은 CombatCover.DIRECT_ACTIONS다.
## 화염 속성 동작. 나무 칸을 목표로 고를 수 있고 닿으면 나무가 탄다(환경요소 5장).
const FIRE_ACTIONS: Array[String] = ["trick_arrow", "firework_arrow"]
const AIM_RANGES: Dictionary[String, int] = {"fog": 4, "oil_bottle": 4, "poison_fog_bottle": 4, "water_bottle": 4, "trick_arrow": 4, "firework_arrow": 4, "keystone": 3, "rock_wall": 3, "antlion": 3, "sandstorm": 3, "stone_armor": 3, "stone_fairy": 3}
## 만능팔의 사거리 (몬스터 문서). 주변의 대상은 끌어올 필요가 없어 최소 2다.
const PULL_MIN_RANGE: int = 2
const PULL_RANGE: int = 3
## 고정 사거리(Vector2i(최소, 최대)).
const FIXED_RANGES: Dictionary[String, Vector2i] = {
	"pull": Vector2i(PULL_MIN_RANGE, PULL_RANGE)
}
const AIM_MIN_RANGES: Dictionary[String, int] = {"oil_throw": 1, "oil_bottle": 1, "poison_fog_bottle": 1, "water_bottle": 1, "trick_arrow": 1, "keystone": 1, "rock_wall": 1, "sandstorm": 1, "stone_fairy": 1}
const AIM_RADII: Dictionary[String, int] = {"fog": 1, "oil_throw": 1, "oil_bottle": 1, "poison_fog_bottle": 1, "water_bottle": 1, "firework_arrow": 1}
## 사거리가 시전자의 능력치 주사위 면 수 ÷ 2인 칸 조준 동작과 그 능력치 (궁수 문서, 기름병 던지기). 던지는 병 아이템은 누가 던지든 AIM_RANGES다(#1229).
const AIM_ABILITIES: Dictionary[String, CombatUnit.Ability] = {"oil_throw": CombatUnit.Ability.AGILITY}
## 기름 장판을 3×3으로 까는 동작. 궁수의 스킬과 기름병 아이템이고, 깔 수 있는 칸의 규칙은 같다(#576).
const OIL_ACTIONS: Array[String] = ["oil_throw", "oil_bottle"]
## 바닥에 붓는 동작. 깔릴 칸을 기름과 같은 규칙(CombatGrounds.oil_sites)으로 고른다.
const POURED_ACTIONS: Array[String] = ["oil_throw", "oil_bottle", "water_bottle"]
## 던지는 병 아이템. 물약 칸 하나를 쓰고 3×3칸에 장판을 3턴 깐다(#1229).
const THROWN_BOTTLES: Array[String] = ["oil_bottle", "poison_fog_bottle", "water_bottle"]
## 독안개 병이 까는 독안개의 건강 내성 DC와, 그 독이 저절로 사라지기까지의 턴.
const BOTTLE_FOG_DC: int = 6
const BOTTLE_POISON_TURNS: int = 3
## 회복 물약이 건강 주사위의 면 수에 더하는 양.
const POTION_HEAL_BONUS: int = 2


## 칸 조준 동작의 최소 사거리. 정하지 않은 동작은 0이다.
static func aim_min_range(action: String) -> int:
	return AIM_MIN_RANGES.get(action, 0)


## 칸 조준 동작의 사거리. 칸 조준이 아니면 -1이다.
static func aim_range(actor: CombatUnit, action: String) -> int:
	if action in AIM_ABILITIES:
		return actor.get_ability_sides(AIM_ABILITIES[action]) / 2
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
	"trick_arrow": DamageType.MAGIC, "firework_arrow": DamageType.MAGIC, "keystone": DamageType.MAGIC, "crust_wave": DamageType.MAGIC,
	"sandstorm": DamageType.MAGIC
}
## 장난스러운 화살의 속성과 피해를 정하는 주사위. 능력치 주사위가 아니라 강화해도 커지지 않는다 (궁수 문서).
const TRICK_ARROW_SIDES: int = 6
## 피해 굴림값을 2로 나눠 올리는 동작. 굴림값 = max(1, 눈 + 장비의 피해 능력치 가감). 휩쓸기, 쐐기돌, 모래폭풍이 쓴다.
const HALVED_DAMAGE_ACTIONS: Array[String] = ["sweep", "keystone", "sandstorm"]


## 피해 굴림값을 2로 나눠 올리는지. 돌멩이 요정은 모든 공격이 마법사 지능 굴림의 절반이다 (마법사 문서).
static func is_halved(actor: CombatUnit, action: String) -> bool:
	return action in HALVED_DAMAGE_ACTIONS or actor.is_summon()


## 피해 주사위의 주인. 돌멩이 요정은 부른 마법사의 주사위로 피해를 굴린다.
static func damage_roller(actor: CombatUnit) -> CombatUnit:
	return actor.summoner if actor.is_summon() and is_instance_valid(actor.summoner) else actor


## 기본 공격으로 치는 동작. 기회 공격은 반응으로 하는 기본 공격이다. 애기살로 쏜 기본 공격도 attack이다.
const BASIC_ATTACKS: Array[String] = ["attack", "keystone", "opportunity"]


## 기본 공격의 절대성공 보너스: 피해 주사위를 두 번 굴려 더하는지 (능력치 기획서 4-11).
## 몬스터의 절대성공은 명중만 하고, 소환수는 제 보너스를 따로 가진다.
static func sums_two_damage_rolls(actor: CombatUnit, action: String, hit: CombatChecks.RollResult) -> bool:
	return (hit != null and hit.face == CombatChecks.Face.ABSOLUTE_SUCCESS
		and action in BASIC_ATTACKS and actor.is_ally and not actor.is_summon())


## 이 동작의 명중굴림이 절대성공이면 얻는 보너스 한 줄. 없으면 빈 글이다. 보스는 활 후려치기에 넘어지지 않는다.
static func absolute_bonus_text(actor: CombatUnit, action: String, target: CombatUnit = null) -> String:
	if action == "bow_bash" and target != null and target.is_boss():
		return ""
	if actor.is_summon():
		return CombatGrowth.tree_of(CombatUnit.Kind.MAGE).bonus_text("stone_fairy") if action == "attack" else ""
	var tree: CombatSkillTree = actor.growth.tree()
	if tree == null:
		return ""
	if action in BASIC_ATTACKS:
		return TranslationServer.tr("피해 주사위 2번 합산")
	if action == "sweep" and actor.has_upgrade(action):
		return TranslationServer.tr("거리 2배, 17칸 공격")
	return tree.bonus_text(action) if action in tree.ready_bonuses else ""


static func damage_type(action: String) -> DamageType:
	return DAMAGE_TYPES.get(action, DamageType.NONE)


## ÷2 올림 동작의 피해: ⌈굴림값 ÷ 2⌉ + 기타 가산치(최소 1).
static func halved_damage(actor: CombatUnit, action: String, roll: int) -> int:
	return maxi(1, ceili(roll / 2.0) + damage_bonus(actor, action))


## 환경 오브젝트를 기본 공격으로 한 번 때린 피해: ÷2 동작(쐐기돌)은 halved_damage, 그 밖은 굴림값 + 피해 보정(최소 1).
static func prop_damage(actor: CombatUnit, action: String, roll: int) -> int:
	return halved_damage(actor, action, roll) if is_halved(actor, action) else maxi(1, roll + damage_bonus(actor, action))


## 아군 직업의 고유 동작과 패시브는 CombatUnitDefinitions의 class_actions가 정하고, 몬스터는 actions가 정한다.
## 공용 동작(점프·기회 공격)은 belongs_to가 정한다.
## 아군이 쓰지 않는 몬스터 동작. 풋내기 야만인의 숨 고르기와 풋내기 궁수의 물러서며 쏘기도 여기 있다.
const MONSTER_ONLY: Array[String] = ["second_wind", "disengage", "spawn", "pull", "spin", "fog"]
const USE_COUNTERS: Dictionary[String, StringName] = {
	"second_wind": &"second_wind_left", "disengage": &"disengage_left",
	"cross_slash": &"cross_slash_left", "steel_charge": &"steel_charge_left", "battle_cry": &"battle_cry_left",
	"oil_throw": &"oil_throw_left", "firework_arrow": &"firework_arrow_left", "whistle": &"whistle_left", "stealth": &"stealth_left", "reflex": &"reflex_left",
	"vine_pull": &"vine_pull_uses", "arrow_barrage": &"arrow_barrage_left", "antlion": &"antlion_left", "sandstorm": &"sandstorm_left",
	"rock_sled": &"spell_slots", "stone_armor": &"stone_armor_left", "stone_fairy": &"stone_fairy_left",
	"crust_wave": &"crust_wave_left"
}
## 마법 슬롯(마법사 문서). 슬롯을 쓰는 스킬은 스킬별 횟수 없이 마법사의 슬롯 하나를 나눠 쓴다(USE_COUNTERS가 spell_slots를 가리킨다).
## 가득 찬 채로 시작하고, 최대 칸 수는 늘지 않는다. 막이 바뀌어도 채우지 않는다(#1226).
const SPELL_SLOTS: int = 3
## 전투가 시작될 때 회복하는 칸 수.
const SPELL_SLOT_RECOVERY: int = 1
const SPELL_SLOT_ACTIONS: Array[String] = ["rock_sled"]
## 바위 썰매로 옮기는 걸음 수(마법사 문서). 일반 이동 규칙으로 이만큼 걸어 닿는 빈 칸이 목적지다.
const ROCK_SLED_DISTANCE: int = 4
## 집중으로 유지하는 동작과 지속(마법사 문서 「집중」). 시전한 턴 뒤 자기 턴 시작이 이만큼 지나면 끝난다(기름 장판과 같은 시계).
const CONCENTRATION_TURNS: Dictionary[String, int] = {"antlion": 1, "sandstorm": 2}
## 집중마다 남은 턴을 두는 유닛 필드.
const CONCENTRATION_COUNTERS: Dictionary[String, StringName] = {"antlion": &"antlion_turns", "sandstorm": &"sandstorm_turns"}
## 마법 슬롯 1로 1턴 늘릴 수 있는 집중. 내 턴마다 한 번이라 남은 턴은 처음 지속보다 하나까지만 많다.
const EXTENDABLE_CONCENTRATIONS: Array[String] = ["antlion"]
## 두 우물이 있을 때 함께 유지할 수 있는 집중의 수.
const MAX_CONCENTRATIONS: int = 2
## 개미지옥 탈출 DC의 기본값. 의지 단계(1~6)를 더한다.
const ANTLION_BASE_DC: int = 10
## 사용 뒤 쉬는 턴 수와 유닛 필드 이름. 만능팔은 다음 턴에 쓸 수 없어 2를 두고 턴 시작마다 1 줄인다.
const COOLDOWNS: Dictionary[String, int] = {"pull": 2}
const COOLDOWN_COUNTERS: Dictionary[String, StringName] = {"pull": &"pull_cooldown"}
## 물약 동작이 쓰는 아이템 종류(id). 이 동작의 남은 횟수는 그 종류의 물약 칸 수다(#575).
const POTION_ITEM: Dictionary[String, String] = {
	"potion": "healing_potion", "mana_potion": "mana_potion", "oil_bottle": "oil_bottle",
	"poison_fog_bottle": "poison_fog_bottle", "water_bottle": "water_bottle"
}
## 막 시작에 회복하는 횟수. 물약은 보유 개수라서 회복하지 않는다.
const USES_PER_ACT: Dictionary[String, int] = {
	"second_wind": 1, "disengage": 2, "firework_arrow": 1
}
## 새 전투(스테이지)가 시작될 때 회복하는 횟수 (5-3).
const USES_PER_COMBAT: Dictionary[String, int] = {
	"cross_slash": 1, "steel_charge": 1, "battle_cry": 1, "oil_throw": 1, "whistle": 1, "stealth": 1, "reflex": 1, "vine_pull": 1,
	"arrow_barrage": 1, "stone_armor": 2, "stone_fairy": 1, "antlion": 1, "sandstorm": 1, "crust_wave": 1
}
## 모래갑옷의 가장 큰 AC 보너스(마법사 문서). 중첩하지 않는다.
const MAX_STONE_ARMOR_BONUS: int = 3
## 성스러운 장막과 전투의 함성의 기간. 시전자 턴 시작마다 1씩 준다.
const SHIELD_TURNS: int = 3
const BATTLE_CRY_TURNS: int = 2
## 의지 굴림이 절대성공이면 전투의 함성이 이만큼 간다.
const BATTLE_CRY_ABSOLUTE_TURNS: int = 3
## 강화한 성스러운 장막: 방어막이 있는 동안의 명중 보너스.
const HOLY_VEIL_HIT_BONUS: int = 2
## 산만함(효시)의 기간. 시전자(궁수) 턴 시작마다 1씩 준다.
const DISTRACTION_TURNS: int = 2
## 화상(전투 시스템 기획서 6-3). 걸린 유닛의 턴 시작마다 중첩마다 이 주사위만큼 피해를 주고, 이 턴이 지나면 한 번에 꺼진다.
## 능력치 주사위가 아니라 면은 1부터 면 수까지다.
const BURN_SIDES: int = 4
const BURN_TURNS: int = 3
const BURN_LIMIT: int = 3
## 기름이 탈 때 그 위에 있던 유닛이 받는 화상. 불이 꺼질 때까지 상한도 이만큼 높다.
const OIL_BURN_STACKS: int = 2
const OIL_BURN_LIMIT: int = 6
## 피해 능력치를 명중 능력치와 다르게 지정한 동작 (능력치 기획서 4-9).
## 동작 이름으로 찾으므로 기회 공격("opportunity")은 "attack"과 따로 지정한다.
static var DAMAGE_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"crust_wave": CombatUnit.Ability.INTELLIGENCE, "stone_fairy": CombatUnit.Ability.INTELLIGENCE
}
## 명중 능력치를 공격 능력치와 다르게 지정한 동작 (궁수 문서).
const HIT_ABILITIES: Dictionary[String, CombatUnit.Ability] = {"trick_arrow": CombatUnit.Ability.AGILITY}
## 원거리 요인(옆에 적 불리, 고지대 유리)을 받지 않는 근접 동작. 원거리 공격자가 써도 근접이다.
const MELEE_ACTIONS: Array[String] = ["bow_bash"]
## 내성굴림 동작의 시전 능력치(DC)와 대상의 내성 능력치 (4-3, 8장). 기존 동작은 현행(힘)을 유지한다.
const CAST_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"spin": CombatUnit.Ability.STRENGTH, "shove": CombatUnit.Ability.STRENGTH, "pull": CombatUnit.Ability.STRENGTH,
	"fog": CombatUnit.Ability.HEALTH, "firework_arrow": CombatUnit.Ability.FINESSE, "whistle": CombatUnit.Ability.FINESSE,
	"vine_pull": CombatUnit.Ability.WILL, "crust_wave": CombatUnit.Ability.FINESSE
}
## 회전회오리는 대상이 민첩으로 막는다(#500 결정). DC는 시전 능력치(힘)라 그대로다.
const SAVE_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"spin": CombatUnit.Ability.AGILITY, "shove": CombatUnit.Ability.STRENGTH, "pull": CombatUnit.Ability.STRENGTH,
	"fog": CombatUnit.Ability.HEALTH, "firework_arrow": CombatUnit.Ability.AGILITY, "whistle": CombatUnit.Ability.WILL,
	"vine_pull": CombatUnit.Ability.STRENGTH, "crust_wave": CombatUnit.Ability.AGILITY
}
## 스킬의 DC 보정. 지정이 없으면 0이다. 몬스터 스킬의 2는 낮춘 몬스터의 명중 가산을 메워 DC를 그대로 둔다 (능력치 기획서 7장, #1222).
static var DC_BONUSES: Dictionary[String, int] = {"spin": 2, "pull": 2, "fog": 2}
## 아군 스킬과 공용 동작의 아이콘. 48px 원본(64px 설계 격자)이다.
const ICON_PATH: String = "res://scenes/combat/art/icons/skills/%s.png"
const ITEM_ICON_PATH: String = "res://scenes/combat/art/icons/items/%s.png"
## #362: 스킬과 정비 아이템 그림의 표시 크기(논리 px). 버튼·칸의 입력 영역은 각 화면이 따로 유지한다.
const ICON_SIZE: int = 24
const PASSIVE_ICON_PATH: String = "res://scenes/combat/art/icons/passives/%s.png"


static func resource_of(action: String) -> CombatUnit.TurnResource:
	for index: int in range(GROUPS.size()):
		if action in GROUPS[index]:
			return index as CombatUnit.TurnResource
	return CombatUnit.TurnResource.ACTION


## 동작 하나가 쓰는 보조 행동의 수. 이동과 무빙샷처럼 묶음에 없는 것은 0이다.
static func bonus_cost(action: String) -> int:
	return cost_marks(action).count(CombatUnit.TurnResource.BONUS_ACTION)


## 칸에 그릴 비용 기호의 자원 번호(0 행동, 1 보조 행동, 2 반응). 묶음의 자원에 함께 쓰는 보조 행동을 잇고 이동력은 기호가 없다(#517).
static func cost_marks(action: String) -> Array[int]:
	var marks: Array[int] = [GROUPS.find_custom(func(group: Array) -> bool: return action in group)]
	if EXTRA_COSTS.get(action, ExtraCost.NONE) == ExtraCost.BONUS_ACTION:
		marks.append(1)
	return marks


## 동작의 명중굴림 능력치. 지정이 없으면 유닛의 공격 능력치다. 괴력의 사내는 기회 공격을 건강으로 굴린다 (전사 문서).
static func hit_ability(actor: CombatUnit, action: String) -> CombatUnit.Ability:
	if action == "opportunity" and belongs_to(actor, "brawn"):
		return CombatUnit.Ability.HEALTH
	return HIT_ABILITIES.get(action, actor.get_attack_ability())


## 동작의 피해 굴림 능력치. 지정이 없으면 명중 능력치, 내성굴림 동작은 시전 능력치다.
static func damage_ability(actor: CombatUnit, action: String) -> CombatUnit.Ability:
	if actor.is_summon():
		return CombatUnit.Ability.INTELLIGENCE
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
	# 아군 소환수는 몬스터처럼 정의의 동작(근접 기본 공격)만 쓴다. 점프·밀치기·물약 같은 공용 동작도 없다. 공격이 절대성공이면 그 턴에만 밀치기를 얻는다(마법사 문서).
	if actor.is_summon():
		return action in definition.get("actions", []) or action == "shove" and actor.bonus_shove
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
		return action in definition.get("class_actions", []) and actor.growth.knows(action)
	return true


## 남은 횟수. 횟수 제한이 없는 동작은 -1이다.
static func uses_left(actor: CombatUnit, action: String) -> int:
	if action in POTION_ITEM:
		return actor.potion_count(POTION_ITEM[action])
	if action in SPELL_SLOT_ACTIONS and not spends_slot(actor, action):
		return actor.spell_slots + 1
	return int(actor.get(USE_COUNTERS[action])) if action in USE_COUNTERS else -1


## 지금 쓰면 마법 슬롯을 쓰는지. 강화한 바위 썰매는 전투마다 첫 번째가 공짜다 (마법사 문서).
static func spends_slot(actor: CombatUnit, action: String) -> bool:
	return action in SPELL_SLOT_ACTIONS and not (action == "rock_sled" and actor.has_upgrade("rock_sled") and actor.free_sled_left > 0)


## 동작을 지금 쓰지 못하게 하는 비용 쪽 이유(#841). 대상·조준·기절·넘어짐·자기 턴은 보지 않는다.
## 순서는 사용 불가 이유 문구의 우선순위다(집중 → 횟수 → 마법 슬롯 → 턴 자원 → 이동력 → 직업 → 쉬는 턴).
enum Shortfall {
	NONE,
	CONCENTRATING,
	USES,
	SPELL_SLOT,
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
static func shortfall(actor: CombatUnit, action: String, check_ownership: bool = true) -> Shortfall:
	if not concentration_block(actor, action).is_empty():
		return Shortfall.CONCENTRATING
	if uses_left(actor, action) == 0:
		return Shortfall.USES
	if actor.spell_slots < second_concentration_slots(actor, action):
		return Shortfall.SPELL_SLOT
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
static func is_ready(actor: CombatUnit, action: String, check_ownership: bool = true) -> bool:
	return shortfall(actor, action, check_ownership) == Shortfall.NONE


## 이 동작을 하려면 끝내야 하는 집중. 끝내는 방법마다 스킬 목록 하나이고, 유지한 채 할 수 있으면 비어 있다(마법사 문서 「집중」).
## 두 우물이 없으면 무엇을 해도 끝난다. 있으면 이동은 모두 끝내고, 다른 동작은 하나까지 유지하므로 둘 가운데 하나를 고른다.
static func concentration_breaks(actor: CombatUnit, action: String) -> Array[Array]:
	var held: Array[String] = actor.concentrations()
	if held.is_empty():
		return []
	if action in MOVE_ACTIONS or not belongs_to(actor, "two_wells"):
		return [held]
	if action in held:
		return [[action]]
	if held.size() < MAX_CONCENTRATIONS:
		return []
	var choices: Array[Array] = []
	for skill: String in held:
		choices.append([skill])
	return choices


## 집중 때문에 지금 쓰지 못하는 까닭. 내 턴의 동작은 집중을 끝내고 할 수 있어 막지 않고, 적의 턴에 쓰는 반응만 막는다.
## 지금 마법사에게는 반응이 없어 화면에 나오지 않는다.
static func concentration_block(actor: CombatUnit, action: String) -> String:
	if resource_of(action) != CombatUnit.TurnResource.REACTION or concentration_breaks(actor, action).is_empty():
		return ""
	if actor.concentrations().size() >= MAX_CONCENTRATIONS:
		return TranslationServer.tr("집중을 2개 유지하는 동안 쓸 수 없음")
	return TranslationServer.tr("집중 중에는 쓸 수 없음")


## 집중하는 유닛이 집중을 끝내지 않고 이동 말고 다른 동작을 할 수 있는지. 두 우물이 있고 하나만 유지할 때다.
static func can_act_while_concentrating(actor: CombatUnit) -> bool:
	return belongs_to(actor, "two_wells") and actor.concentrations().size() < MAX_CONCENTRATIONS


## 다른 집중을 유지한 채 이 집중을 시작할 때 더 쓰는 마법 슬롯. 두 우물을 강화하면 쓰지 않는다.
static func second_concentration_slots(actor: CombatUnit, action: String) -> int:
	if action not in CONCENTRATION_TURNS or not belongs_to(actor, "two_wells") or actor.has_upgrade("two_wells"):
		return 0
	return 1 if actor.concentrations().any(func(held: String) -> bool: return held != action) else 0


## 이 집중에 남을 수 있는 가장 많은 턴. 늘릴 수 있는 집중은 1턴 더 남을 수 있다.
static func max_concentration_turns(skill: String) -> int:
	return CONCENTRATION_TURNS[skill] + (1 if skill in EXTENDABLE_CONCENTRATIONS else 0)


## 개미지옥에서 나가는 힘 내성굴림의 DC.
static func antlion_dc(will_sides: int) -> int:
	return ANTLION_BASE_DC + CombatChecks.step(will_sides)


## 모래갑옷이 올리는 AC: 의지 d4·d6 1, d8·d10 2, d12·d20 3.
static func stone_armor_bonus(actor: CombatUnit) -> int:
	return ceili(CombatChecks.step(actor.get_ability_sides(CombatUnit.Ability.WILL)) / 2.0)


## 모래폭풍 안에서 턴을 시작할 때 받는 피해의 범위(Vector2i(최소, 최대)).
static func sandstorm_damage_range(caster: CombatUnit) -> Vector2i:
	var ability: CombatUnit.Ability = damage_ability(caster, "sandstorm")
	var sides: int = caster.get_ability_sides(ability)
	var modifier: int = caster.get_ability_modifier(ability)
	return Vector2i(halved_damage(caster, "sandstorm", maxi(1, CombatChecks.step(sides) + modifier)),
		halved_damage(caster, "sandstorm", maxi(1, CombatChecks.highest_value(sides) + modifier)))


## 마법 슬롯을 쓰는 스킬이나 집중을 가진 유닛인지.
static func uses_spell_slots(unit: CombatUnit) -> bool:
	return (SPELL_SLOT_ACTIONS + EXTENDABLE_CONCENTRATIONS).any(func(action: String) -> bool: return belongs_to(unit, action))


## 동작의 비용을 낸다: 묶음의 턴 자원, 함께 쓰는 보조 행동·고정 이동력, 횟수(물약은 아이템), 쉬는 턴. 점프의 이동력은 부른 쪽이 낸다.
static func pay(actor: CombatUnit, action: String) -> void:
	actor.spend_resource(resource_of(action))
	if EXTRA_COSTS.get(action, ExtraCost.NONE) == ExtraCost.BONUS_ACTION:
		actor.spend_resource(CombatUnit.TurnResource.BONUS_ACTION)
	var movement: int = movement_cost(action)
	if movement > 0:
		actor.spend_movement(movement)
	actor.spell_slots -= second_concentration_slots(actor, action)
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
	elif action in SPELL_SLOT_ACTIONS and not spends_slot(actor, action):
		actor.free_sled_left -= 1
	elif action in USE_COUNTERS:
		actor.set(USE_COUNTERS[action], uses_left(actor, action) - 1)


## 막이나 전투를 시작할 때 채우는 횟수. 강화가 횟수를 늘리는 스킬(CombatSkillTree.upgraded_uses)은 강화했으면 그 수다. 횟수가 없는 동작은 -1이다.
static func full_uses(growth: CombatGrowth, action: String) -> int:
	if growth.is_upgraded(action) and growth.tree().upgraded_uses.has(action):
		return growth.tree().upgraded_uses[action]
	return USES_PER_COMBAT.get(action, USES_PER_ACT.get(action, -1))


static func restore_uses(unit: CombatUnit) -> void:
	for action: String in USES_PER_ACT:
		unit.set(USE_COUNTERS[action], full_uses(unit.growth, action))


## 회복 물약이 채우는 HP. 굴리지 않고 마신 캐릭터의 건강 주사위로 정한다(#1229). 장비의 건강 가감은 더하지 않는다.
static func potion_heal(actor: CombatUnit) -> int:
	return actor.get_ability_sides(CombatUnit.Ability.HEALTH) + POTION_HEAL_BONUS


## 마법 슬롯을 쓰는 직업인지. 다른 직업도 마나 물약을 들고 건넬 수 있지만 마시지는 못한다(#1229).
static func has_spell_slots(actor: CombatUnit) -> bool:
	return actor.is_ally and actor.kind == CombatUnit.Kind.MAGE


## 전투가 시작될 때 이 유닛이 회복하는 마법 슬롯 칸 수. 장비의 몫을 더한다.
static func spell_slot_recovery(unit: CombatUnit) -> int:
	return SPELL_SLOT_RECOVERY + CombatLoot.spell_slot_recovery(unit)


static func restore_combat_uses(unit: CombatUnit) -> void:
	for action: String in USES_PER_COMBAT:
		unit.set(USE_COUNTERS[action], full_uses(unit.growth, action))
	unit.spell_slots = mini(SPELL_SLOTS, unit.spell_slots + spell_slot_recovery(unit))
	unit.free_sled_left = 1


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
	if action in SPELL_SLOT_ACTIONS and not spends_slot(actor, action):
		return TranslationServer.tr("이번에는 마법 슬롯 소모 없음")
	if action in SPELL_SLOT_ACTIONS:
		return TranslationServer.tr("마법 슬롯 1 · %d/%d칸 남음") % [actor.spell_slots, SPELL_SLOTS]
	if action != "firework_arrow":
		return ""
	return TranslationServer.tr("막마다 %d회 · %d회 남음") % [full_uses(actor.growth, action), uses_left(actor, action)]


## 전투마다 횟수의 호버 문구. 전투 중에는 남은 횟수를 함께 보인다 (5-3).
static func combat_uses_text(actor: CombatUnit, action: String) -> String:
	if action not in USES_PER_COMBAT:
		return ""
	return TranslationServer.tr("전투마다 %d회 · %d회 남음") % [full_uses(actor.growth, action), uses_left(actor, action)]


## 애기살 급조 한 번에 더하는 발수.
static func aegisal_shots(actor: CombatUnit) -> int:
	return 2 if actor.has_upgrade("aegisal") else 1


## 활 후려치기가 명중한 적을 미는 칸 수.
static func bash_distance(actor: CombatUnit) -> int:
	return 2 if actor.has_upgrade("bow_bash") else 1


## 장난스러운 화살의 d6 눈 → 속성 (궁수 문서). 1은 삐끗(빈 문자열), 2~3 물, 4~6 화염. 강화하면 늘 화염이고 눈은 피해만 정한다.
static func trick_attribute(actor: CombatUnit, face: int) -> String:
	if actor.has_upgrade("trick_arrow"):
		return "fire"
	if face <= 1:
		return ""
	return "water" if face <= 3 else "fire"


## 일어서기 비용: 최대 이동력의 절반을 올림 (궁수 3, 전사 2).
static func standing_cost(max_movement: int) -> int:
	return ceili(max_movement / 2.0)


## 동작의 피해 보정. 강철 돌진, 폭죽 화살, 장난스러운 화살은 장비의 피해 보정을 더하지 않는다 (전사, 궁수 문서).
## 강화한 전투의 함성은 어느 공격에나 더한다.
static func damage_bonus(actor: CombatUnit, action: String) -> int:
	return actor.get_battle_cry_damage() + (0 if action in ["steel_charge", "firework_arrow", "trick_arrow"] else actor.get_damage_bonus())


## 팔랑크스의 AC 보너스. 전사의 건강 주사위가 d8이면 +1이고 한 단계마다 1씩 커진다.
static func phalanx_value(warrior: CombatUnit) -> int:
	return maxi(1, CombatChecks.step(warrior.get_ability_sides(CombatUnit.Ability.HEALTH)) - 2)


## 화면에 적는 동작 이름. actor가 강화한 스킬이면 강화한 이름이다.
static func name_of(action: String, actor: CombatUnit = null) -> String:
	if actor != null:
		return skill_name(action, actor.growth)
	return NAMES[action] if action in NAMES else PASSIVE_NAMES[action]


## 적 전용 스킬처럼 아이콘이 없으면 null이다. 기본 공격은 actor가 활을 쓰면 활 그림이고, 강화한 스킬은 `_plus` 그림이 있으면 그것이다.
static func icon_of(action: String, actor: CombatUnit = null) -> Texture2D:
	var icon_id: String = "aegisal" if action == "arrow_barrage" else action
	if action == "attack" and actor != null and actor.is_ranged_attack():
		icon_id = "attack_bow"
	var path: String = ICON_PATH % icon_id
	if actor != null and actor.has_upgrade(action) and ResourceLoader.exists(ICON_PATH % (action + "_plus")):
		path = ICON_PATH % (action + "_plus")
	if not ResourceLoader.exists(path) and action in POTION_ITEM:
		# 스킬 아이콘이 없는 물약류는 정비 화면의 아이템 아이콘을 쓴다(#576).
		path = ITEM_ICON_PATH % action
	elif not ResourceLoader.exists(path) and CombatLoot.is_item_granted_action(action):
		# 전용 스킬 아이콘이 나오기 전에는 부여 아이템의 아이콘을 임시로 쓴다.
		path = CombatLoot.granted_action_icon_path(action)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## 배우는 스킬 하나의 24px 그림. 패시브도 여기서는 같은 크기의 그림을 쓴다. 강화한 그림이 따로 있으면 그것이다.
static func skill_icon_of(skill: String, upgraded: bool = false) -> Texture2D:
	var path: String = ICON_PATH % (skill + "_plus")
	if not upgraded or not ResourceLoader.exists(path):
		path = ICON_PATH % skill
	return load(path) as Texture2D if ResourceLoader.exists(path) else passive_icon_of(skill)


## 화면에 적는 스킬 이름. 강화했으면 `이름+`나 강화한 이름이고, 아직 만들지 않은 스킬은 트리의 이름이다.
static func skill_name(skill: String, growth: CombatGrowth) -> String:
	var tree: CombatSkillTree = growth.tree()
	var title: String = NAMES.get(skill, PASSIVE_NAMES.get(skill, ""))
	if tree == null:
		return title
	if title.is_empty() and not tree.coming_skill(skill).is_empty():
		title = tree.coming_skill(skill)[0]
	if not growth.is_upgraded(skill):
		return title
	var renamed: String = tree.upgraded_name(skill)
	return title + "+" if renamed.is_empty() else renamed


## 패시브의 그림. 액티브 스킬처럼 `skills/`의 48px 원본을 먼저 찾고, 없으면 `passives/`의 32px 원본이다. 둘 다 없으면 null이라 칸이 이름 첫 글자로 되돌아간다.
static func passive_icon_of(passive: String) -> Texture2D:
	var path: String = ICON_PATH % passive
	if not ResourceLoader.exists(path):
		path = PASSIVE_ICON_PATH % passive
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## 평문 설명의 사거리(또는 대상) 줄. 없으면 빈 글이다.
static func range_text(actor: CombatUnit, action: String) -> String:
	var fact: CombatSkillGuide.Fact = CombatSkillGuide.range_fact(actor, action)
	return "" if fact == null else fact.text()


## 평문 설명의 수치 줄(CombatSkillGuide.facts)과 복합 비용·횟수 줄.
static func details(actor: CombatUnit, action: String, units: Array[CombatUnit] = []) -> String:
	var lines: Array[String] = []
	for fact: CombatSkillGuide.Fact in CombatSkillGuide.facts(actor, action, units):
		if not fact.full.is_empty():
			lines.append(fact.text())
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


## 내성 성공률 글. 요인이 붙은 대상은 이유를 괄호로 덧붙인다(개발 결정, #500). 예: `풋내기 야만인 35% (불리: 산만함)`.
## bonus는 대상이 선 자리에서 받는 보너스(CombatGrid.phalanx_save_bonus)다.
static func save_chance_text(actor: CombatUnit, target: CombatUnit, action: String, bonus: int = 0) -> String:
	var text: String = "%s %d%%" % [target.get_display_name(), CombatAimTag.percent(save_chance(actor, target, action, bonus))]
	var factors: CombatChecks.RollFactors = save_factors(target, SAVE_ABILITIES[action], action)
	if factors.advantages.is_empty() and factors.disadvantages.is_empty():
		return text
	return text + " (%s)" % roll_mode_text(factors.mode(), factors)


## 밀치기에 내성굴림이 있는지. 기절한 대상과 아군은 판정 없이 밀린다 (8장).
static func shove_saves(actor: CombatUnit, target: CombatUnit) -> bool:
	return not target.is_stunned and actor.is_ally != target.is_ally


## 대상의 실제 내성 성공률. 내성 능력치 주사위, 장비의 해당 능력치 가감, 방어 가산, 유리/불리와 절대면을 반영한다.
static func save_chance(actor: CombatUnit, target: CombatUnit, action: String, bonus: int = 0) -> float:
	return CombatChecks.save_chance(target.get_ability_sides(SAVE_ABILITIES[action]), target.get_defense_bonus() + bonus,
		save_dc(actor, action), save_mode(target, SAVE_ABILITIES[action], action), target.get_ability_modifier(SAVE_ABILITIES[action]),
		target.get_absolute_faces(SAVE_ABILITIES[action]))


## 피해 수치. 명중 능력치는 명중 수치가 따로 보인다 (4-9).
static func damage_value(actor: CombatUnit, action: String) -> String:
	var bonus: int = damage_bonus(actor, action)
	return CombatUnit.ability_text(damage_roller(actor), damage_ability(actor, action)) + ("" if bonus == 0 else "%+d" % bonus)


## 반격의 피해. 맞고 반격하면(강화) 절반이다.
static func counter_damage_text(actor: CombatUnit, halved: bool = false) -> String:
	var value: String = damage_value(actor, "counter")
	return TranslationServer.tr("%s의 절반") % value if halved else value


static func firework_damage_text(actor: CombatUnit) -> String:
	var ability: CombatUnit.Ability = damage_ability(actor, "firework_arrow")
	var modifier: int = actor.get_ability_modifier(ability) + damage_bonus(actor, "firework_arrow")
	return TranslationServer.tr("솜씨 d%d 두 번의 합%s") % [
		actor.get_ability_sides(ability), "" if modifier == 0 else " %+d" % modifier]


static func effect(actor: CombatUnit, action: String) -> String:
	if action == "attack":
		return TranslationServer.tr("상자: 파괴 가능\n바위: 굴리기 가능") if actor.get_attack_range() == 1 else TranslationServer.tr("주변에 적이 있으면: 명중굴림 불리 (기절한 적 제외)\n상자: 파괴 가능\n바위: 굴리기 가능")
	# 패시브 칸이 정해지기 전까지 괴력의 사내는 기회 공격 호버로 안내한다 (#434).
	if action == "opportunity" and belongs_to(actor, "brawn"):
		return EFFECTS[action] + "\n" + TranslationServer.tr("괴력의 사내: 명중 시 이동력 0") + (
			"\n" + TranslationServer.tr("괴력의 사내: 빗나가도 이동력 절반") if actor.has_upgrade("brawn") else "")
	if action == "arrow_barrage":
		return EFFECTS[action] % barrage_cap(actor)
	if action == "rock_wall":
		return EFFECTS[action] % CombatProps.wall_limit(actor)
	if action == "trick_arrow" and actor.has_upgrade(action):
		return TranslationServer.tr("명중하면: 화상 1중첩\n기름이 있는 칸: 빗나가도 점화\n아군이 있는 칸: 조준 가능\n조준 불가: 가려진 칸")
	return EFFECTS.get(action, "")


## 애기살 퍼붓기 한 번에 쏘는 최대 발수. 무기마다 다르고(각궁 2~4), 그런 무기가 아니면 0이다.
static func barrage_cap(actor: CombatUnit) -> int:
	var stats: Variant = actor.weapon.get("stats", {})
	return maxi(0, int((stats as Dictionary).get("barrage_cap", 0))) if stats is Dictionary else 0
