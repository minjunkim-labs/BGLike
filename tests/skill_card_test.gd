extends SceneTree
## 스킬 설명 창(CombatSkillCard)과 여닫기(HoverTooltip): 접힌 창은 핵심 효과와 수치만, 펼친 창은 조건과 예외까지 보인다.

const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const ALLIES: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE, CombatUnit.Kind.STONE_FAIRY]

## 펼친 창에서 빠지면 안 되는 말. 옛 설명(#1115 전)과 캐릭터 기획 문서의 규칙과 수치를 손으로 옮겨, 문장을 다듬다 규칙이 사라지면 걸린다.
const KEY_RULES: Dictionary[String, Array] = {
	"attack": ["사거리", "명중", "피해", "상자: 파괴", "바위: 굴리기"],
	"sweep": ["앞의 적을 모두", "정면 반달 5칸", "방향: 대각선", "명중굴림: 모든 적", "피해: 적마다", "맞는 대상: 적만, 높이 ±1", "적이 없어도: 사용 가능", "절반(올림)"],
	"cross_slash": ["적 하나를 두 번", "주변 1칸", "× 2회", "명중굴림: 2회 모두", "피해: 타격마다", "첫 타격에 쓰러지면: 둘째 타격 취소", "전투마다 1/1", "행동\n보조"],
	"steel_charge": ["1칸 밀치고 그 칸으로 전진", "빗나가면: 밀치기와 전진 없", "쓰러져도: 그 칸으로 전진", "막힌 칸, 보스: 피해만", "기회 공격 받지 않", "전투마다 1/1", "보조\n1\n"],
	"holy_veil": ["방어막\n건강 d8", "방어막이 먼저 흡수", "3턴", "더 큰 값"],
	"battle_cry": ["명중 보너스\n의지 d6", "모든 아군", "지금 서 있는 아군", "2턴", "전사가 쓰러져도: 유지", "전투마다 1/1"],
	"shove": ["대상의 힘", "1칸 밀칩니다", "저항", "기절한 대상, 아군: 판정 없이", "보스: 면역", "주변 1칸", "대각선 가능"],
	"jump": ["1~2칸의 빈 바닥", "오르기\n높이 2까지", "높이 3 이상이면 피해", "칸 수만큼", "칸 수 + 오르는 높이"],
	"opportunity": ["주변을 벗어나는 적", "강제 이동: 공격하지 않", "주변 안에서 이동: 공격하지 않", "피해"],
	"counter": ["주변 적", "나를 노린 명중굴림이 빗나감", "반드시 명중"],
	"potion": ["(건강 주사위의 면 수 + 2)", "최대 HP까지"],
	"second_wind": ["1d10+1", "최대 HP를 넘지"],
	"disengage": ["이번 턴", "기회 공격을 받지 않"],
	"trick_arrow": ["주사위에 따라", "아군이 있는 칸: 조준 가능", "조준 불가: 가려진 칸", "d6, 명중하면 나온 수만큼", "명중 | 칸 (빗나가도)", "1 | 삐끗 | 피해만 | -", "2~3 | 물 | 화상 해제 | 기름, 불 제거", "4~6 | 화염 | 화상 1중첩 | 기름에 점화", "1~4칸"],
	"firework_arrow": ["조준 불가: 가려진 칸", "폭발: 가려진 칸에도", "0~4칸", "3×3", "민첩", "두 번의 합", "절반", "아군과 자신도", "기름: 점화", "막마다 1/1"],
	"whistle": ["한 방향 세 줄", "맞지 않는 적: 가려진 적", "지형, 오브젝트, 적이 사이에 있음", "맵 끝까지", "의지", "산만함 2턴", "피해 없음", "불리", "전투마다 1/1"],
	"aegisal": ["+1발", "1발 소모", "2번 굴려 높은 값", "전투가 끝나면: 소멸"],
	"arrow_barrage": ["애기살", "적 하나에게", "대상이 쓰러지면: 남은 화살은 소멸", "전투마다 1/1"],
	"bow_bash": ["1칸 밀칩니다", "명중하면: 내성굴림 없이 밀림", "막힌 칸, 보스: 피해만", "주변에 적이 있어도: 불리 없"],
	"oil_throw": ["3×3", "조준 불가: 가려진 칸", "화상 2중첩, 최대 6중첩", "3턴", "솜씨 4 이상", "진입, 이탈: 턴마다 한 번", "넘어짐", "기름병 아이템: 소모하지 않"],
	"mana_potion": ["마법 슬롯 1칸을 회복", "사용 가능: 마법사만", "최대 3칸까지"],
	"poison_fog_bottle": ["독을 부여하는 안개", "1~4칸, 범위 3×3", "아군도", "대상의 건강 6 이상", "실패하면 독 1중첩", "내성굴림: 깔릴 때, 들어갈 때, 안에서 턴을 시작할 때", "독: 3턴 지속", "건강 4 이상이면 1중첩 해제", "조준 불가: 가려진 칸", "소모: 독안개 병 1개"],
	"water_bottle": ["물 칸으로 바꾸고 기름, 불, 화상을 지웁니다", "1~4칸, 범위 3×3", "명중굴림 불리", "3턴", "화상 면역", "조준 불가: 가려진 칸", "소모: 물병 1개"],
	"oil_bottle": ["1~4칸, 범위 3×3", "조준 불가: 가려진 칸", "화상 2중첩, 최대 6중첩", "3턴", "솜씨 4 이상", "진입, 이탈: 턴마다 한 번", "넘어짐", "소모: 기름병 1개"],
	"reflex": ["명중한 공격을 피해 1칸 이동", "사용 불가: 명중굴림이 없는 공격, 넘어진 동안", "반응\n1\n"],
	"stealth": ["다음 내 턴 시작까지", "대상으로 지정할 수 없", "범위 공격, 장판: 맞", "해제: 피해를 주는 공격", "기회 공격: 받지 않", "전투마다 1/1"],
	"vine_pull": ["2칸(주변의 적 제외)", "적을 모두 끌어옵니다", "주변의 빈 칸", "힘", "저항", "기절한 적: 판정 없이", "보스: 면역"],
	"keystone": ["1~3칸", "적, 오브젝트만", "엄폐와 막힌 길을 넘", "주변에 적이 있으면: 명중굴림 불리 (기절한 적 제외)", "절반(올림)"],
	"rock_wall": ["1~3칸, 높이 ±1", "유닛, 오브젝트, 장판이 없는 땅", "높이\n2", "내구도\n6 (솜씨 주사위의 면 수)", "이미 내 바위벽이 있는 칸에 쓰면", "해제: 보조 행동, 거리 제한 없", "최대 2개", "오래된 벽부터 소멸", "길과 조준이 모두 막히면 벽 공격"],
	"antlion": ["3×3", "0~3칸", "아군도", "함정 위: 명중굴림 불리", "함정에서 출발: 이동력 절반(올림), 탈출 판정", "힘 12 이상", "탈출 실패: 그 턴의 이동력 0", "집중 1턴", "늘리기: 내 턴마다 마법 슬롯 1로 1턴", "이동 불가. 두 우물이 없거나 2개를 유지하면 행동도 불가", "기절하면 종료", "전투마다 1/1", "피해를 받아도 유지", "지나갈 때: 판정 없", "나: 영향 없"],
	"sandstorm": ["3×3", "1~3칸", "아군도 맞습니다", "안에서 턴을 시작하면", "절반(올림)", "집중 2턴", "지나갈 때: 피해 없", "시야: 막지 않", "나: 영향 없", "전투마다 1/1"],
	"two_wells": ["집중을 2개까지", "집중 1개: 이동 말고 모두 가능", "집중 2개: 이동, 행동 불가", "두 번째 집중: 마법 슬롯 1", "같은 스킬: 2개 불가"],
	"rock_sled": ["본인 포함", "거리 제한 없음", "걸어서 4칸 안의 빈 칸", "대상의 이동력: 소모하지 않", "기회 공격: 받지 않", "개미지옥, 기름: 판정 없이 탈출", "모래갑옷, 집중: 유지", "★ 슬롯 1 (3/3)"],
	"stone_armor": ["아군 0~3칸(본인 포함), 높이 ±1", "AC +1 (의지 d4·d6 +1", "이동력으로 이동: 해제", "강제 이동: 유지", "전투마다 2/2"],
	"stone_fairy": ["1~3칸의 빈 칸, 높이 ±1", "HP 6", "AC 3", "이동력 3", "HP는 솜씨 주사위의 면 수", "힘 d12", "이동과 근접 기본 공격만", "절대성공: 그 턴에 밀치기 1번", "마법사 바로 뒤", "Tab", "전투마다 1/1", "소멸: 쓰러지거나 전투가 끝나면"],
	"crust_wave": ["한 줄 3칸을 공격하고 2칸", "아군도 맞고 밀립니다", "방향: 대각선 불가", "막혀서 2칸을 못 밀리면: 내성굴림", "기절 1턴", "물결이 멈추는 곳: 벽, 오브젝트, 높이 차 2 이상", "보스: 피해만", "전투마다 1/1", "민첩"],
	"phalanx": ["인접한 아군이 있으면", "인접 1칸", "AC +1", "중첩: 없", "전사가 기절하면: 해제"],
	"brawn": ["기회 공격", "명중하면: 대상의 이동력 0"],
	"moving_shot": ["첫 행동 원거리 공격", "주변 빈 칸으로 이동", "이동력: 소모하지 않", "기회 공격: 받지 않", "바로 쓰지 않으면: 소멸"]
}
## 사용 불가 이유 가운데 가장 긴 문구. 붙어도 펼친 창이 잘리지 않아야 한다.
const LONGEST_REASON: String = "지금 동작이 끝날 때까지 쓸 수 없음"

var checks: int = 0
var failures: int = 0
var _screen: Control
var _tooltip: HoverTooltip


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	preload("res://tests/monster_baseline.gd").learn_all_skills()
	root.size = Vector2i(1280, 720)
	_screen = Control.new()
	_screen.theme = UI_THEME
	root.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	for kind: CombatUnit.Kind in ALLIES:
		_test_cards(kind)
	_test_values()
	_test_reach_note()
	_test_near_terms()
	_test_party_select()
	_test_language()
	_test_english_width()
	_test_english_rules()
	_test_type()
	_test_layout()
	_test_shapes()
	await _test_motion()
	await _test_toggle()
	await _test_pinned()
	await _test_lost_target()
	_test_barrage()
	_test_basic_terms()
	_test_concentration()
	_test_ability_uses()
	await _test_scroll()
	_screen.free()
	print("Skill card: %d checks, %d failures;" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _unit(kind: CombatUnit.Kind) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = true
	unit.hit_points = unit.get_max_hit_points()
	return unit


func _card(skill: String, actor: CombatUnit, expanded: bool, reason: String = "") -> CombatSkillCard:
	var padding: float = UI_THEME.get_stylebox("panel", "HudPanel").get_minimum_size().x
	var card: CombatSkillCard = CombatSkillCard.new(skill, actor, expanded, HoverTooltip.CARD_MAX_WIDTH - padding, reason)
	_screen.add_child(card)
	return card


## 전투와 캐릭터 선택에서 고정한 창의 내용.
func _pinned_content(skill: String, actor: CombatUnit, reason: String = "") -> CombatSkillCard:
	var padding: float = UI_THEME.get_stylebox("panel", "HudPanel").get_minimum_size().x
	var card: CombatSkillCard = CombatSkillCard.new(skill, actor, true, HoverTooltip.CARD_MAX_WIDTH - padding, reason)
	card.pinned = true
	card.keyboard = true
	_screen.add_child(card)
	return card


## 아이템이 주는 스킬과 물약까지, 이 아군의 칸에 나올 수 있는 모든 스킬과 패시브.
func _skills_of(unit: CombatUnit) -> Array[String]:
	var skills: Array[String] = []
	for skill: String in CombatActionRules.NAMES.keys() + CombatActionRules.PASSIVES:
		if CombatActionRules.belongs_to(unit, skill):
			skills.append(skill)
	if unit.kind == CombatUnit.Kind.WARRIOR:
		skills.append("vine_pull")
	if unit.kind == CombatUnit.Kind.ARCHER:
		skills.append_array(["arrow_barrage", "moving_shot"])
	return skills


func _test_cards(kind: CombatUnit.Kind) -> void:
	var unit: CombatUnit = _unit(kind)
	var room: float = HoverTooltip.CARD_MAX_HEIGHT - UI_THEME.get_stylebox("panel", "HudPanel").get_minimum_size().y
	for skill: String in _skills_of(unit):
		var passive: bool = skill in CombatActionRules.PASSIVES
		var title: String = CombatActionRules.PASSIVE_NAMES[skill] if passive else CombatActionRules.NAMES[skill]
		var rules: PackedStringArray = CombatSkillGuide.rules(unit, skill)
		var facts: Array[CombatSkillGuide.Fact] = CombatSkillGuide.facts(unit, skill)
		var shut: CombatSkillCard = _card(skill, unit, false)
		var text: String = shut.shown_text()
		var intro: String = CombatSkillGuide.intro(skill)
		_check(text.begins_with(title + "\n") and (intro.is_empty() or intro in text) and "자세히" in text,
			"%s: 접힌 창은 이름·핵심 효과·여는 키를 보임: %s" % [skill, text])
		# 수치만 보면 아는 기본 공격과 회복 물약에만 핵심 효과 줄이 없다.
		_check(intro.is_empty() == (skill in ["attack", "potion"]), "%s: 핵심 효과 한 줄" % skill)
		for rule: String in rules:
			_check(rule not in text or rule == CombatSkillGuide.WARNINGS.get(skill, ""), "%s: 접힌 창에는 규칙 문장이 없음: %s" % [skill, rule])
		for fact: CombatSkillGuide.Fact in facts:
			_check(fact.value.is_empty() or fact.value in text, "%s: 접힌 창의 수치 %s" % [skill, fact.value])
			_check(fact.icon.is_empty() or ResourceLoader.exists(CombatSkillGuide.FACT_ICONS[fact.icon]), "%s: 수치 그림 %s" % [skill, fact.icon])
		var open: CombatSkillCard = _card(skill, unit, true)
		text = open.shown_text()
		_check(text.begins_with(title + "\n") and "접기" in text, "%s: 펼친 창의 이름과 닫는 키" % skill)
		_check(not rules.is_empty(), "%s: 규칙 문장이 있음" % skill)
		for rule: String in rules:
			_check("조작" not in rule and "집중 중" not in rule, "%s: 조작 방법과 집중 중 사용 불가는 규칙으로 적지 않음: %s" % [skill, rule])
		for rule: String in rules:
			_check(rule in text, "%s: 펼친 창에 규칙이 모두 있음: %s" % [skill, rule])
			_check(": " in rule or CombatSkillCard.TABLE_MARK in rule or rule.ends_with("다."),
				"%s: 규칙은 `조건: 결과`, 표의 한 행, 온전한 문장 가운데 하나: %s" % [skill, rule])
		for fact: CombatSkillGuide.Fact in facts:
			_check(fact.full.is_empty() or fact.label in text and fact.full in text, "%s: 펼친 창의 수치 %s" % [skill, fact.full])
		_check(KEY_RULES.has(skill), "%s: 빠지면 안 되는 말 목록이 있음" % skill)
		for words: String in KEY_RULES.get(skill, []):
			_check(words in text, "%s: 펼친 창에 '%s'가 있음: %s" % [skill, words, text])
		if skill in CombatActionRules.EXTRA_COSTS:
			_check("비용:" not in text, "%s: 복합 비용은 이름 아래 그림으로만 보임" % skill)
		for term: String in CombatSkillGuide.terms_in("\n".join(rules)):
			_check("%s %s" % [term, CombatSkillGuide.TERMS[term]] in text, "%s: 용어 풀이 %s" % [skill, term])
		_check(open.get_combined_minimum_size().x <= open.custom_minimum_size.x, "%s: 펼친 창도 최대 폭 안: %s" % [skill, open.get_combined_minimum_size()])
		_check(shut.get_combined_minimum_size().y <= open.get_combined_minimum_size().y
			and shut.get_combined_minimum_size().x <= shut.custom_minimum_size.x, "%s: 접힌 창이 더 낮음" % skill)
		if not passive:
			var blocked: CombatSkillCard = _pinned_content(skill, unit, LONGEST_REASON)
			_check(blocked.get_combined_minimum_size().y <= room,
				"%s: 긴 사용 불가 이유가 붙어도 스크롤 없이 들어감: %s" % [skill, blocked.get_combined_minimum_size()])
			blocked.free()
		shut.free()
		open.free()
	unit.free()


## 남은 횟수, 사용 불가 이유, 장비 보정이 창에 반영된다.
func _test_values() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	warrior.weapon = {"stats": {"attack_bonus": 1, "damage_bonus": 2}}
	warrior.cross_slash_left = 0
	var attack: CombatSkillCard = _card("attack", warrior, false)
	_check("힘 d8 +1\n" in attack.shown_text() and "힘 d8+2" in attack.shown_text(), "명중·피해 보정: " + attack.shown_text())
	_check(attack.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool:
		return "[color=#%s]+2[/color]" % CombatActionRules.GOOD_COLOR.to_html(false) in label.text), "이로운 가감은 초록(#457)")
	var slash: CombatSkillCard = _card("cross_slash", warrior, false, "이번 전투의 횟수를 모두 씀")
	_check("지금 사용 불가: 이번 전투의 횟수를 모두 씀" in slash.shown_text() and "전투마다 0/1" in slash.shown_text(),
		"사용 불가 이유와 남은 횟수: " + slash.shown_text())
	attack.free()
	slash.free()
	warrior.free()
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	mage.spell_slots = 2
	var antlion: CombatSkillCard = _card("antlion", mage, false)
	_check("전투마다 1/1" in antlion.shown_text() and "! 아군도 걸립니다." in antlion.shown_text(), "횟수와 아군 경고: " + antlion.shown_text())
	antlion.free()
	var sled: CombatSkillCard = _card("rock_sled", mage, false)
	_check("★ 슬롯 1 (2/3)" in sled.shown_text(), "슬롯: " + sled.shown_text())
	sled.free()
	mage.free()


## 퍼붓기는 활마다 다른 최대 발수와 이번에 쏠 발수를 보인다. 남은 애기살이 최대보다 많아도 최대까지만 쏜다.
func _test_barrage() -> void:
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	for cap: int in [2, 4]:
		archer.weapon = {"id": CombatLoot.OJI_BOW, "stats": {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": cap}}
		archer.aegisal_left = 6
		var card: CombatSkillCard = _card("arrow_barrage", archer, true)
		var text: String = card.shown_text()
		_check("발사: 최대 %d발" % cap in text and "%d발, 피해 굴림" % cap in text and "6발" not in text,
			"퍼붓기 %d발 활: 최대 발수와 쏠 발수: %s" % [cap, text])
		card.free()
	archer.aegisal_left = 3
	var few: CombatSkillCard = _card("arrow_barrage", archer, true)
	_check("3발, 피해 굴림" in few.shown_text(), "최대보다 적게 모았으면 모은 만큼: " + few.shown_text())
	few.free()
	var basic: CombatSkillCard = _card("attack", archer, true)
	_check("3발, 피해 굴림" in basic.shown_text(), "기본 공격은 남은 발수: " + basic.shown_text())
	basic.free()
	archer.free()


## 집중은 집중 스킬의 짧은 창과, 집중 때문에 막힌 스킬의 이유 아래에서만 설명한다.
func _test_concentration() -> void:
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var locale: String = TranslationServer.get_locale()
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		var term: String = TranslationServer.translate("집중")
		var meaning: String = "%s %s" % [term, CombatSkillGuide.TERMS[term]]
		for skill: String in _skills_of(mage):
			var free_card: CombatSkillCard = _card(skill, mage, false)
			_check((CombatSkillGuide.concentration_warning(mage, "antlion") in free_card.shown_text()) == (skill in CombatActionRules.CONCENTRATION_TURNS),
				"%s %s: 집중의 대가는 집중 스킬에만 보임" % [language, skill])
			free_card.free()
		for expanded: bool in [false, true]:
			var blocked: CombatSkillCard = _card("rock_wall", mage, expanded, TranslationServer.translate("집중 중에는 쓸 수 없음"))
			_check(meaning in blocked.shown_text(), "%s: 집중으로 막히면 뜻을 보임(펼침 %s): %s" % [language, expanded, blocked.shown_text()])
			_check(blocked.get_combined_minimum_size().x <= blocked.custom_minimum_size.x, "%s: 막힌 이유와 뜻도 창 폭 안" % language)
			blocked.free()
	TranslationServer.set_locale(locale)
	mage.free()


## AC와 내성굴림은 처음 하는 사람을 위해 풀이한다.
func _test_basic_terms() -> void:
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	var bash: CombatSkillCard = _card("bow_bash", archer, true)
	_check("내성굴림 " + CombatSkillGuide.TERMS["내성굴림"] in bash.shown_text(), "활 후려치기의 내성굴림 풀이: " + bash.shown_text())
	bash.free()
	_check(CombatSkillGuide.terms_in("명중: 힘 d20 대 AC") == (["AC"] as Array[String])
		and CombatSkillGuide.terms_in("basic attack").is_empty(), "AC는 다른 영어 낱말 속에서 찾지 않음")
	archer.free()


## 맵에 외곽선이 함께 보일 때만 그 뜻을 접힌 창과 펼친 창에 알린다(대각 이동 문서 1-7).
func _test_reach_note() -> void:
	var note: String = "주황색: 이동하면 닿는 곳"
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	var padding: Vector2 = UI_THEME.get_stylebox("panel", "HudPanel").get_minimum_size()
	for expanded: bool in [false, true]:
		var plain: CombatSkillCard = _card("attack", archer, expanded)
		_check(note not in plain.shown_text(), "외곽선 글을 넘기지 않으면 없음(펼침 %s): %s" % [expanded, plain.shown_text()])
		plain.free()
		var noted: CombatSkillCard = CombatSkillCard.new("attack", archer, expanded, HoverTooltip.CARD_MAX_WIDTH - padding.x, "", [], note)
		_screen.add_child(noted)
		_check(note in noted.shown_text(), "외곽선 글을 넘기면 보임(펼침 %s): %s" % [expanded, noted.shown_text()])
		_check(noted.get_combined_minimum_size().y <= HoverTooltip.CARD_MAX_HEIGHT - padding.y
			and noted.get_combined_minimum_size().x <= noted.custom_minimum_size.x,
			"외곽선 글이 붙어도 최대 폭·높이 안(펼침 %s): %s" % [expanded, noted.get_combined_minimum_size()])
		noted.free()
	archer.free()


## 주변(8칸)과 인접(4칸)은 뜻이 달라, 그 말을 쓰는 스킬의 펼친 창이 각각 풀이한다(대각 이동 문서 1-1).
func _test_near_terms() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	var around: String = "주변 대각선을 포함한 8칸, 높이 ±1. 양쪽 벽 모서리에 막히면 닿지 않음"
	var beside: String = "인접 대각선을 뺀 4칸"
	for skill: String in ["attack", "shove", "opportunity"]:
		var card: CombatSkillCard = _card(skill, warrior, true)
		_check(around in card.shown_text() and beside not in card.shown_text(), "%s: 주변만 풀이함: %s" % [skill, card.shown_text()])
		card.free()
	var phalanx: CombatSkillCard = _card("phalanx", warrior, true)
	_check(beside in phalanx.shown_text() and around not in phalanx.shown_text(), "phalanx: 인접만 풀이함: " + phalanx.shown_text())
	phalanx.free()
	warrior.free()


## 캐릭터 선택은 직업마다 제 새 유닛의 수치를 보인다.
func _test_party_select() -> void:
	var party: PartySelect = PartySelect.new()
	_screen.add_child(party)
	party.open()
	var tooltip: HoverTooltip = party.get("_tooltip")
	# 직업마다 다른 수치. 다른 직업의 유닛을 쓰면 걸린다.
	var own: Dictionary[String, String] = {"sweep": "힘 d8 절반(올림)", "trick_arrow": "명중\n민첩 d8\n", "keystone": "명중\n지능 d8\n"}
	for skill: String in own:
		var icon: Control = party.find_child("Skill_" + skill, true, false)
		icon.mouse_entered.emit()
		_check(icon.call("_get_tooltip", Vector2.ZERO) == "" and not icon.tooltip_text.is_empty(), "캐릭터 선택 %s에 엔진 기본 툴팁이 겹쳐 뜨지 않음" % skill)
		tooltip.call("_pin")
		_check(own[skill] in tooltip.pinned.card.shown_text(), "캐릭터 선택 %s은 제 직업의 수치: %s" % [skill, tooltip.pinned.card.shown_text()])
		icon.mouse_exited.emit()
	for skill: String in ["holy_veil", "battle_cry", "aegisal", "firework_arrow", "oil_throw", "rock_wall", "antlion"]:
		var icon: Control = party.find_child("Skill_" + skill, true, false)
		icon.mouse_entered.emit()
		tooltip.call("_pin")
		# 고정한 창은 용어 풀이를 아래에 적지 않고, 밑줄 친 용어에 올릴 때 보인다.
		var shown: String = tooltip.pinned.card.shown_text()
		var text: String = shown
		for index: int in tooltip.pinned.card.term_order():
			var term: String = CombatSkillCard.term_at(index)
			_check(CombatSkillGuide.TERMS[term] not in shown, "캐릭터 선택 %s: %s 풀이가 창에 없음" % [skill, term])
			for word: String in [term] + CombatSkillGuide.terms_in(CombatSkillGuide.TERMS[term]):
				text += "\n" + CombatSkillGuide.TERMS[word]
		for words: String in KEY_RULES[skill]:
			_check(words in text, "캐릭터 선택 %s에 '%s'가 있음: %s" % [skill, words, text])
		icon.mouse_exited.emit()
	party.open()
	_check(not tooltip.pinned.is_open(), "캐릭터 선택을 다시 열면 고정이 풀림")
	# 스킬 그림은 빠짐없이 두 줄로 보인다.
	for card: Button in party.cards:
		var row: HFlowContainer = card.find_child("Skills", true, false)
		var actions: Array = CombatUnitDefinitions.ALLY_DEFINITIONS[card.get_meta("kind") as CombatUnit.Kind].get("class_actions", [])
		_check(row.get_child_count() == actions.size() and actions.size() > 5 and row.get_child_count() <= 10,
			"캐릭터 선택은 직업의 스킬 그림을 모두 보임: %d/%d" % [row.get_child_count(), actions.size()])
	party.free()


## 언어(#900): 이미 읽은 소개·경고·용어 표도 바꾼 언어로 나오고, 되돌리면 한국어로 돌아온다.
func _test_language() -> void:
	var locale_before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	var korean: Array[String] = _antlion_texts()
	TranslationServer.set_locale("en")
	var shut: CombatSkillCard = _card("antlion", mage, false)
	for words: String in ["Antlion Pit", "Make a sand trap that slows units.", "! Allies are caught too."]:
		_check(words in shut.shown_text(), "영어 접힌 창에 '%s'가 있음: %s" % [words, shut.shown_text()])
	# 칸 수에 맞는 단수·복수.
	_check("Range 2 tiles" in _card("vine_pull", _unit(CombatUnit.Kind.WARRIOR), false).shown_text().replace("\n", " "), "덩굴 끌기의 영어 사거리는 복수형")
	var open: CombatSkillCard = _card("antlion", mage, true)
	_check("Start on it: Movement halved" in open.shown_text() and "Concentration You can't move while holding it" in open.shown_text(),
		"영어 펼친 창의 규칙과 용어 풀이: " + open.shown_text())
	_check(open.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool:
		return "]arcing[/color][/u]" in label.text), "문장 안의 소문자 용어에도 밑줄")
	TranslationServer.set_locale("ko")
	_check(_antlion_texts() == korean and korean[0] == "개미지옥", "다시 한국어")
	TranslationServer.set_locale(locale_before)
	for node: Node in [shut, open, mage, archer]:
		node.free()


## 영어 규칙에서 빠지면 안 되는 말. 번역하며 조건이나 대상이 사라지면 걸린다.
func _test_english_rules() -> void:
	var locale_before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var units: Dictionary[CombatUnit.Kind, Dictionary] = {
		CombatUnit.Kind.WARRIOR: {
			"phalanx": ["With an adjacent ally, you both gain AC.", "AC +1", "Warrior stunned: Turns off"],
			"vine_pull": ["every enemy", "surrounding you", "Stunned: Pulled with no save", "Boss: Immune"],
			"steel_charge": ["Advance: Draws no opportunity attacks", "damage only", "move onto its tile", "take its place"]},
		CombatUnit.Kind.ARCHER: {
			"trick_arrow": ["a hit deals the number rolled", "2–3 | Water", "4–6 | Fire", "ally's tile"],
			"firework_arrow": ["! Allies and you are hit too."]},
		CombatUnit.Kind.MAGE: {
			"antlion": ["! Allies are caught too.", "On the pit: Disadvantage", "Movement halved (rounded up)", "Movement drops to 0 this turn", "Crossing: No roll"],
			"crust_wave": ["! Allies are hit and pushed too.", "Direction: No diagonals", "Save or be stunned for 1 turn", "Boss: Deals damage only"]}}
	for kind: CombatUnit.Kind in units:
		var unit: CombatUnit = _unit(kind)
		for skill: String in units[kind]:
			var card: CombatSkillCard = _card(skill, unit, true)
			for words: String in units[kind][skill]:
				_check(words in card.shown_text(), "영어 %s에 '%s'가 있음: %s" % [skill, words, card.shown_text()])
			card.free()
		unit.free()
	TranslationServer.set_locale(locale_before)


## 영어는 비용 줄이 길다. 그래도 창이 정한 폭을 넘지 않는다.
func _test_english_width() -> void:
	var locale_before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	for kind: CombatUnit.Kind in ALLIES:
		var unit: CombatUnit = _unit(kind)
		for skill: String in _skills_of(unit):
			for expanded: bool in [false, true]:
				var card: CombatSkillCard = _card(skill, unit, expanded)
				_check(card.get_combined_minimum_size().x <= card.custom_minimum_size.x,
					"영어 %s 창의 폭(펼침 %s): %s" % [skill, expanded, card.get_combined_minimum_size()])
				var lines: PackedStringArray = card.shown_text().split("\n")
				_check(CombatSkillCard.TOGGLE_KEY_LABEL in lines, "영어 %s 창에 여닫는 키가 남음" % skill)
				if skill == "cross_slash":
					_check((tr("행동") in lines) == (tr("보조") in lines), "두 자원의 이름은 함께 남거나 함께 빠짐: " + str(lines))
				card.free()
		unit.free()
	TranslationServer.set_locale(locale_before)


## 글자 위계: 이름은 15, 수치와 규칙은 12, 용어 풀이와 `닫기`는 10이다. 값과 문장 속의 수만 굵고, 값 뒤에 덧붙인 조건은 굵지 않다.
func _test_type() -> void:
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var open: CombatSkillCard = _card("antlion", mage, true)
	for node: Node in open.find_children("*", "Label", true, false):
		var label: Label = node
		if label.text != CombatSkillCard.TOGGLE_KEY_LABEL:
			var expected: int = 15 if label.text == CombatActionRules.NAMES["antlion"] else 10 if label.text == "접기" else 12
			_check(label.get_theme_font_size("font_size") == expected, "글자 크기 %d: %s" % [expected, label.text])
	var bold: Array[String] = []
	var plain_tails: Array[String] = []
	for node: Node in open.find_children("*", "RichTextLabel", true, false):
		var text: RichTextLabel = node
		var plain: String = text.get_meta(&"plain_text")
		var is_term: bool = CombatSkillGuide.TERMS.keys().any(func(term: String) -> bool: return plain == "%s %s" % [term, CombatSkillGuide.TERMS[term]])
		_check(text.get_theme_font_size("normal_font_size") == (10 if is_term else 12) and text.get_theme_font_size("bold_font_size") == 12,
			"용어 풀이는 10, 나머지는 12: " + plain)
		if text.text.begins_with("[b]"):
			bold.append(text.get_meta(&"plain_text"))
			plain_tails.append(text.text.replace(HoverTooltip.WORD_JOINER, "").get_slice("[/b]", 1))
	_check(bold.size() == 3 and "0~3칸 곡사, 범위 3×3" in bold and "힘 12 이상" in bold, "굵은 글은 수치의 값뿐: " + str(bold))
	_check(plain_tails == ([", 범위 3×3", "", ""] as Array[String]), "덧붙인 조건은 굵지 않음: " + str(plain_tails))
	open.free()
	var wall: CombatSkillCard = _card("rock_wall", mage, true)
	_check(wall.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool:
		return "[b]2개[/b]" in label.text.replace(HoverTooltip.WORD_JOINER, "")), "문장 속의 수는 굵음")
	wall.free()
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	var trick: CombatSkillCard = _card("trick_arrow", archer, true)
	_check(not trick.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool:
		return "d[color" in label.text or "[b]6[/b]" in label.text), "d6 같은 주사위 이름은 나누지 않음")
	trick.free()
	archer.free()
	mage.free()


## 펼친 규칙의 배치: 조건은 흐린 글로 왼쪽에 줄을 맞추고, 주사위 눈별 결과는 표로, 아군도 휘말리는 규칙은 경고 색으로 보인다.
func _test_layout() -> void:
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var trick: CombatSkillCard = _card("trick_arrow", archer, true)
	var tables: Array[Node] = trick.find_children("*", "GridContainer", true, false)
	_check(tables.size() == 1 and (tables[0] as GridContainer).columns == 4 and tables[0].get_child_count() == 16, "눈별 결과는 네 칸짜리 표")
	_check(trick.find_children("*", "Control", true, false).filter(func(node: Node) -> bool:
		return node is CombatSkillCard.ElementMark).size() == 2, "물과 화염은 그림으로도 구분")
	# 표의 행은 주사위 눈과 속성을 정하는 trick_attribute와 같다.
	var names: Dictionary[String, String] = {"": "삐끗", "water": "물", "fire": "화염"}
	var rows: Array[PackedStringArray] = []
	for rule: String in CombatSkillGuide.rules(archer, "trick_arrow"):
		if CombatSkillCard.TABLE_MARK in rule:
			rows.append(rule.split(CombatSkillCard.TABLE_MARK))
	for face: int in range(1, archer.get_ability_sides(CombatUnit.Ability.INTELLIGENCE) + 1):
		var found: Array[PackedStringArray] = rows.slice(1).filter(func(row: PackedStringArray) -> bool:
			var ends: PackedStringArray = row[0].split("~")
			return face >= int(ends[0]) and face <= int(ends[-1]))
		_check(found.size() == 1 and found[0][1] == names[CombatActionRules.trick_attribute(archer, face)], "눈 %d의 속성: %s" % [face, found])
	var plain: String = CombatSkillGuide.plain(CombatActionRules.effect(archer, "trick_arrow"))
	_check("|" not in plain and "눈 2~3 · 속성 물 · 명중 화상 해제 · 칸 (빗나가도) 기름, 불 제거" in plain and "눈 1 · 속성 삐끗 · 명중 피해만\n" in plain,
		"설명 창 없이 읽는 평문은 표를 풀어 씀: " + plain)
	trick.free()
	var pit: CombatSkillCard = _card("antlion", mage, true)
	_check("! 아군도 걸립니다." in pit.shown_text(), "펼친 창에도 경고 표시: " + pit.shown_text())
	var conditions: Array[Node] = pit.find_children("*", "RichTextLabel", true, false).filter(func(node: Node) -> bool:
		return node.get_meta(&"plain_text") == "")
	_check(conditions.size() == 6 and conditions.all(func(node: Node) -> bool:
		return (node as Control).custom_minimum_size.x == (conditions[0] as Control).custom_minimum_size.x), "조건 여섯 개의 폭이 같음")
	pit.free()
	archer.free()
	mage.free()


## 범위·주변 그림은 펼친 창에도 그대로 있다. 멀리 쏘는 기본 공격에는 주변 그림이 없다.
func _test_shapes() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	for expanded: bool in [false, true]:
		for skill: String in ["attack", "cross_slash", "counter", "opportunity", "oil_bottle", "poison_fog_bottle", "water_bottle", "phalanx"]:
			var card: CombatSkillCard = _card(skill, warrior, expanded)
			_check(_shape_count(card) == 1, "%s: 범위 그림 하나(펼침 %s)" % [skill, expanded])
			card.free()
		var shot: CombatSkillCard = _card("attack", archer, expanded)
		_check(_shape_count(shot) == 0, "궁수 기본 공격에는 주변 그림이 없음(펼침 %s)" % expanded)
		shot.free()
	warrior.free()
	archer.free()


func _shape_count(card: CombatSkillCard) -> int:
	return card.find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node is CombatSkillCard.ShapeView).size()


## 움직이는 그림은 CombatSkillMotion.SKILLS의 접힌 창과 펼친 창에 있고, 사거리 글도 함께 남는다. 한 바퀴를 모두 그려도 오류가 없다.
func _test_motion() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	for skill: String in CombatSkillMotion.SKILLS + ["antlion", "whistle"]:
		var unit: CombatUnit = mage if skill in ["stone_fairy", "antlion", "rock_wall"] else warrior
		var shut: CombatSkillCard = _card(skill, unit, false)
		var found: Array[Node] = shut.find_children("*", "CombatSkillMotion", true, false)
		_check(found.size() == (1 if skill in CombatSkillMotion.SKILLS else 0), "%s 접힌 창의 움직이는 그림 %d개" % [skill, found.size()])
		var reach: CombatSkillGuide.Fact = CombatSkillGuide.range_fact(unit, skill)
		_check(reach == null or reach.value.is_empty() or reach.value in shut.shown_text(), "%s: 그림이 있어도 사거리를 글로 보임" % skill)
		for node: Node in found:
			var motion: CombatSkillMotion = node
			var drawn: Array[int] = [0]
			motion.draw.connect(func() -> void: drawn[0] += 1)
			await create_timer(0.5).timeout
			_check(drawn[0] >= 2, "%s: 켜 두면 스스로 움직임: %d" % [skill, drawn[0]])
			motion.set_process(false)
			await process_frame
			drawn[0] = 0
			for frame: int in range(roundi(CombatSkillMotion.LOOP * CombatSkillMotion.FPS)):
				motion.show_at((frame + 0.5) / CombatSkillMotion.FPS)
				await process_frame
			_check(drawn[0] >= 28, "%s: 한 바퀴를 그림마다 다시 그림: %d" % [skill, drawn[0]])
			drawn[0] = 0
			motion.show_at(CombatSkillMotion.LOOP - 0.5 / CombatSkillMotion.FPS + CombatSkillMotion.LOOP)
			await process_frame
			_check(drawn[0] == 0, "%s: 같은 그림이면 다시 그리지 않음" % skill)
		shut.free()
		var open: CombatSkillCard = _card(skill, unit, true)
		_check(open.find_children("*", "CombatSkillMotion", true, false).size() == found.size(), "%s 펼친 창에도 같은 그림이 있음" % skill)
		open.free()
	_check(CombatSkillGuide.shape("sweep", warrior).cells.size() == 5, "휩쓸기 그림은 정면 반달 5칸")
	warrior.growth.upgraded.append("sweep")
	_check(CombatSkillGuide.shape("sweep", warrior).cells.size() == 8 and CombatSkillGuide.shape("sweep").cells.size() == 5, "강화한 휩쓸기 그림은 주변 8칸")
	warrior.growth.upgraded.erase("sweep")
	warrior.free()
	mage.free()


func _antlion_texts() -> Array[String]:
	return [CombatActionRules.NAMES["antlion"], CombatSkillGuide.INTROS["antlion"], CombatSkillGuide.WARNINGS["antlion"], CombatSkillGuide.TERMS["집중"]]


## F·대상 우클릭·컨트롤러 위쪽 버튼으로 여닫고, 접을 때까지 다른 스킬에도 이어진다.
func _test_toggle() -> void:
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	_tooltip = HoverTooltip.new()
	_screen.add_child(_tooltip)
	_tooltip.card = func(target: Control, expanded: bool, room: float) -> CombatSkillCard:
		return CombatSkillCard.new(target.get_meta(HoverTooltip.SKILL_META), unit, expanded, room)
	var pinned: CombatPinnedCard = _tooltip.pinned
	var targets: Array[Button] = []
	for skill: String in ["attack", "shove", ""]:
		var target: Button = HoverTooltip.HoverButton.new()
		target.size = Vector2(36, 36)
		target.position = Vector2(20 + 50 * targets.size(), 310)
		target.tooltip_text = "설명 " + skill
		if not skill.is_empty():
			target.set_meta(HoverTooltip.SKILL_META, skill)
		_screen.add_child(target)
		_tooltip.attach(target)
		targets.append(target)
	await process_frame
	_press_key(KEY_F)
	_check(not pinned.is_open(), "설명이 없을 때 F는 아무 일도 하지 않음")
	targets[0].mouse_entered.emit()
	_check(not _tooltip.visible, "설명은 0.5초 뒤에 뜸")
	_press_key(KEY_F)
	_check(pinned.is_open_for(targets[0]) and not _tooltip.visible and "닫기" in pinned.card.shown_text() and "상자: 파괴" in pinned.card.shown_text(),
		"기다리는 중에 F를 누르면 바로 자세한 설명을 고정함")
	targets[0].mouse_exited.emit()
	await process_frame
	_check(pinned.is_open(), "마우스가 떠나도 고정한 설명은 남음")
	# 고정한 채 다른 스킬에 올리면 요약이 옆에 뜨고, F를 누르면 그 스킬로 바꾼다.
	targets[1].grab_focus()
	_tooltip.call("_update")
	_check("밀치기" in _tooltip.shown_text() and "자세히" in _tooltip.shown_text() and _tooltip.visible
		and not _tooltip.get_global_rect().intersects(pinned.get_global_rect()), "다른 스킬은 요약으로 고정한 창 옆에 보임: %s %s" % [
			_tooltip.get_global_rect(), pinned.get_global_rect()])
	_press_key(KEY_F)
	_check(pinned.is_open_for(targets[1]) and "판정 없이 밀림" in pinned.card.shown_text() and not _tooltip.visible, "다른 스킬에서 F를 누르면 그 스킬을 고정함")
	# 마우스 없이 연 창은 위아래로 용어를 고른다.
	_check("용어 뜻 보기" in pinned.card.shown_text(), "키보드로 연 창에는 용어를 고르는 키가 보임")
	var order: Array[int] = pinned.card.term_order()
	_press_key(KEY_DOWN)
	_check(pinned.term_tip.visible and _tip_text(pinned).begins_with(CombatSkillCard.term_at(order[0]) + "\n" + CombatSkillGuide.TERMS[CombatSkillCard.term_at(order[0])])
		and targets[1].has_focus(), "아래 키로 첫 용어의 뜻이 뜨고 포커스는 그대로임: " + _tip_text(pinned))
	_press_key(KEY_UP)
	_check(_tip_text(pinned).begins_with(CombatSkillCard.term_at(order[-1])), "위 키는 끝 용어로 돌아감: " + _tip_text(pinned))
	# 스틱은 한 번 기울이는 동안 값이 여러 번 온다. 가운데로 돌아올 때까지 한 칸만 움직인다.
	pinned.clear_term()
	for push: int in 2:
		for value: float in [0.3, 0.55, 0.7, 0.85, 1.0, 0.6, 0.1]:
			var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_Y
			stick.axis_value = value
			root.push_input(stick, true)
		var expected: int = order[push % order.size()]
		_check(_tip_text(pinned).begins_with(CombatSkillCard.term_at(expected)), "스틱을 %d번 밀면 %d번째 용어: %s" % [push + 1, push + 1, _tip_text(pinned)])
	targets[0].grab_focus()
	_tooltip.call("_update")
	_check(_tooltip.visible and pinned.is_open() and not pinned.term_tip.visible, "다른 스킬의 요약이 옆에 뜨면 용어의 뜻은 거둠")
	targets[1].grab_focus()
	_press_key(KEY_DOWN)
	_press_key(KEY_ESCAPE)
	_check(not pinned.is_open() and not pinned.term_tip.visible and _tooltip.visible and "자세히" in _tooltip.shown_text(), "Esc로 풀면 요약으로 돌아감")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = Vector2(500, 100)
	root.push_input(click, true)
	_check(not pinned.is_open(), "포커스로 띄운 설명은 대상 밖 우클릭(이동)을 받지 않음")
	click.position = targets[1].get_global_transform_with_canvas() * (targets[1].size / 2.0)
	root.push_input(click, true)
	_check(pinned.is_open(), "대상 우클릭으로 고정함")
	root.push_input(click, true)
	_check(not pinned.is_open(), "고정한 대상을 다시 우클릭하면 풀림")
	click = click.duplicate()
	click.pressed = false
	root.push_input(click, true)
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	root.push_input(pad, true)
	_check(pinned.is_open(), "컨트롤러 위쪽 버튼으로 고정함")
	# 창 안의 용어에 올리면 뜻이 뜨고, 뜻에 나온 다른 용어도 함께 풀이한다.
	pinned.card.term_entered.emit("산만함", Rect2(60, 200, 30, 12))
	_check(not pinned.term_tip.visible, "용어의 뜻은 잠깐 머물러야 뜸")
	await create_timer(CombatPinnedCard.TERM_DELAY + 0.1).timeout
	_check(pinned.term_tip.visible and _tip_text(pinned) == "산만함\n명중굴림과 내성굴림 불리\n불리: 두 번 굴려 낮은 값 적용\n내성굴림: 대상이 피하려고 굴림"
		and not pinned.term_tip.get_global_rect().intersects(pinned.get_global_rect()) and _screen.get_global_rect().encloses(pinned.term_tip.get_global_rect()),
		"용어의 뜻은 읽던 줄을 가리지 않게 창 옆에 뜨고 뜻 속의 용어도 풀이함: %s %s" % [_tip_text(pinned), pinned.term_tip.get_global_rect()])
	pinned.card.term_exited.emit()
	_check(not pinned.term_tip.visible, "용어를 떠나면 뜻이 사라짐")
	# 실제 마우스 이동으로도 밑줄 친 용어를 찾는다.
	var first: int = pinned.card.term_order()[0]
	var term_rect: Rect2 = pinned.card.mark_term(first)
	pinned.card.mark_term(-1)
	# 표시를 지운 글이 다시 배치된 뒤에야 마우스가 용어를 찾는다.
	await process_frame
	await process_frame
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * term_rect.get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await create_timer(CombatPinnedCard.TERM_DELAY + 0.1).timeout
	_check(pinned.term_tip.visible and _tip_text(pinned).begins_with(CombatSkillCard.term_at(first)), "용어 위로 마우스를 옮기면 그 뜻이 뜸: " + _tip_text(pinned))
	motion = motion.duplicate()
	motion.position = Vector2.ZERO
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await process_frame
	await process_frame
	_check(not pinned.term_tip.visible, "마우스를 옮기면 뜻이 사라짐")
	# 창 위의 입력은 맵으로 넘어가지 않고, 창 밖의 입력은 창을 닫지 않는다.
	var passed: Array[InputEvent] = []
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spy: InputSpy = InputSpy.new()
	spy.seen = passed
	root.add_child(spy)
	for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP]:
		for inside: bool in [true, false]:
			var press: InputEventMouseButton = InputEventMouseButton.new()
			press.button_index = button
			press.pressed = true
			press.position = pinned.get_global_transform_with_canvas() * (pinned.size - Vector2(20, 6)) if inside else root.get_final_transform().affine_inverse() * Vector2(1200, 300)
			passed.clear()
			root.push_input(press, true)
			_check(passed.is_empty() == inside and pinned.is_open(), "%s %s: 창 %s 입력" % [button, press.position, "안" if inside else "밖"])
			press = press.duplicate()
			press.pressed = false
			root.push_input(press, true)
	spy.free()
	(pinned.card.find_child("Close", true, false) as Control).gui_input.emit(_left_press())
	await process_frame
	_check(not pinned.is_open(), "창의 `닫기`를 누르면 풀림")
	_tooltip.hidden_when = func() -> bool: return true
	_press_key(KEY_F)
	_check(not pinned.is_open(), "앞을 가리는 창이 열리면 고정하지 않음")
	_tooltip.hidden_when = func() -> bool: return false
	_press_key(KEY_F)
	_tooltip.hidden_when = func() -> bool: return true
	pinned.call("_process", 0.0)
	_check(not pinned.is_open(), "고정한 뒤 앞을 가리는 창이 열리면 풀림")
	_tooltip.hidden_when = func() -> bool: return false
	targets[1].release_focus()
	targets[2].mouse_entered.emit()
	_tooltip.call("_update")
	_press_key(KEY_F)
	_check(not pinned.is_open() and _tooltip.shown_text() == "설명 ", "스킬이 아닌 설명은 글 그대로이고 F를 받지 않음")
	targets[2].mouse_exited.emit()
	unit.free()


## 창에 막히지 않고 맵까지 내려온 입력.
class InputSpy extends Node:
	var seen: Array[InputEvent]

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			seen.append(event)


func _left_press() -> InputEventMouseButton:
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	return press


func _tip_text(pinned: CombatPinnedCard) -> String:
	var lines: PackedStringArray = []
	for label: Node in pinned.term_tip.find_children("*", "Label", true, false):
		lines.append((label as Label).text.replace(HoverTooltip.WORD_JOINER, ""))
	return "\n".join(lines)


## 어느 아군의 어느 스킬이든 고정한 창은 스크롤 없이 들어가고, 창에 뜻이 없는 용어에는 모두 올려 볼 수 있다.
func _test_pinned() -> void:
	var locale_before: String = TranslationServer.get_locale()
	var padding: Vector2 = UiFrames.box("accent_panel", 4, 3).get_minimum_size()
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for kind: CombatUnit.Kind in ALLIES:
			var unit: CombatUnit = _unit(kind)
			for skill: String in _skills_of(unit):
				var card: CombatSkillCard = CombatSkillCard.new(skill, unit, true, HoverTooltip.CARD_MAX_WIDTH - padding.x, "이유")
				card.pinned = true
				card.keyboard = true
				_screen.add_child(card)
				card.reset_size()
				await process_frame
				# 영어는 규칙이 길면 스크롤한다.
				_check((locale == "en" or card.get_combined_minimum_size().y <= HoverTooltip.CARD_MAX_HEIGHT - padding.y)
					and card.get_combined_minimum_size().x <= card.custom_minimum_size.x,
					"%s %s: 고정한 창의 크기: %s" % [locale, skill, card.get_combined_minimum_size()])
				var seen: String = "\n".join(CombatSkillGuide.rules(unit, skill))
				for index: int in card.term_order():
					var rect: Rect2 = card.mark_term(index)
					_check(rect.has_area() and card.get_global_rect().grow(2.0).encloses(rect), "%s %s: 용어 %s의 자리 %s" % [
						locale, skill, CombatSkillCard.term_at(index), rect])
				card.mark_term(-1)
				for index: int in range(CombatSkillGuide.TERMS.size()):
					var term: String = CombatSkillCard.term_at(index)
					var warned: bool = term in CombatSkillGuide.WARNINGS.get(skill, "")
					_check(warned or CombatSkillGuide.term_pattern(term).search(seen) == null or index in card.term_order(),
						"%s %s: 규칙 속의 %s에 올려 볼 수 있음" % [locale, skill, term])
				card.free()
			unit.free()
	TranslationServer.set_locale(locale_before)


## 설명이 뜨기를 기다리거나 떠 있거나 고정된 채 대상이 사라지면, 오류 없이 설명을 거둔다. 상태 줄과 캐릭터 카드는 대상을 다시 만든다.
func _test_lost_target() -> void:
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	var tooltip: HoverTooltip = HoverTooltip.new()
	_screen.add_child(tooltip)
	# 붙잡는 유닛이 사라지면 내용도 만들 수 없다. 배열에 담아 아래에서 바꾼다.
	var available: Array[bool] = [true]
	tooltip.card = func(target: Control, expanded: bool, room: float) -> CombatSkillCard:
		return CombatSkillCard.new(target.get_meta(HoverTooltip.SKILL_META), unit, expanded, room) if available[0] else null
	for state: String in ["기다림", "떠 있음", "고정"]:
		var target: Button = _tooltip_target(tooltip)
		target.mouse_entered.emit()
		if state == "떠 있음":
			tooltip.call("_update")
		elif state == "고정":
			_press_key(KEY_F)
		_check(tooltip.visible == (state == "떠 있음") and tooltip.pinned.is_open() == (state == "고정"), "대상이 사라지기 전: " + state)
		target.free()
		if state == "기다림":
			(tooltip.get("_timer") as Timer).timeout.emit()
		await process_frame
		await process_frame
		_check(not tooltip.visible and not tooltip.pinned.is_open(), "대상이 사라지면 설명도 사라짐: " + state)
		_press_key(KEY_F)
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = true
		root.push_input(click, true)
		_check(not tooltip.pinned.is_open(), "사라진 대상은 고정할 수 없음: " + state)
	# 고정한 사이 내용을 만들 수 없게 되면 빈 창을 남기지 않는다.
	var last: Button = _tooltip_target(tooltip)
	last.mouse_entered.emit()
	_press_key(KEY_F)
	_check(tooltip.pinned.is_open(), "내용이 있으면 고정됨")
	available[0] = false
	last.tooltip_text = "바뀐 설명"
	await process_frame
	await process_frame
	_check(not tooltip.pinned.is_open(), "내용을 만들 수 없으면 고정한 창을 닫음")
	available[0] = true
	last.mouse_exited.emit()
	last.mouse_entered.emit()
	_press_key(KEY_F)
	var other: Button = _tooltip_target(tooltip)
	other.mouse_entered.emit()
	available[0] = false
	_check(tooltip.pinned.is_open_for(last), "다른 대상에 올려도 고정한 창은 그대로임")
	_press_key(KEY_F)
	_check(not tooltip.pinned.is_open(), "내용을 만들 수 없는 대상으로 바꾸면 빈 창을 남기지 않음")
	other.free()
	_press_key(KEY_DOWN)
	last.free()
	tooltip.free()
	unit.free()


func _tooltip_target(tooltip: HoverTooltip) -> Button:
	var target: Button = HoverTooltip.HoverButton.new()
	target.size = Vector2(36, 36)
	target.position = Vector2(20, 310)
	target.tooltip_text = "설명"
	target.set_meta(HoverTooltip.SKILL_META, "attack")
	_screen.add_child(target)
	tooltip.attach(target)
	return target


## 창보다 긴 설명은 Page Up·Page Down과 컨트롤러 오른쪽 스틱을 누르는 동안 끝까지 움직인다.
func _test_scroll() -> void:
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var small: Control = Control.new()
	small.size = Vector2(320, 120)
	_screen.add_child(small)
	var tooltip: HoverTooltip = HoverTooltip.new()
	small.add_child(tooltip)
	tooltip.card = func(target: Control, expanded: bool, room: float) -> CombatSkillCard:
		return CombatSkillCard.new(target.get_meta(HoverTooltip.SKILL_META), mage, expanded, room)
	var target: Button = HoverTooltip.HoverButton.new()
	target.size = Vector2(36, 36)
	target.tooltip_text = "antlion"
	target.set_meta(HoverTooltip.SKILL_META, "antlion")
	small.add_child(target)
	tooltip.attach(target)
	target.grab_focus()
	tooltip.call("_pin")
	await process_frame
	var pinned: CombatPinnedCard = tooltip.pinned
	var bar: VScrollBar = (pinned.get("_scroll") as ScrollContainer).get_v_scroll_bar()
	var bottom: float = bar.max_value - bar.page
	_check(bottom > 0.0 and bar.value == 0.0 and small.get_global_rect().encloses(pinned.get_global_rect()), "긴 설명은 맨 위에서 시작함: %s" % bottom)
	var keys: Array[InputEvent] = []
	for code: Key in [KEY_PAGEDOWN, KEY_PAGEUP]:
		var key: InputEventKey = InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		keys.append(key)
	for direction: float in [1.0, -1.0]:
		var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_Y
		stick.axis_value = direction
		keys.append(stick)
	for index: int in range(keys.size()):
		var event: InputEvent = keys[index]
		var goal: float = bottom if index % 2 == 0 else 0.0
		if event is InputEventKey:
			event.pressed = true
		Input.parse_input_event(event)
		var deadline: int = Time.get_ticks_msec() + 5000
		while bar.value != goal and Time.get_ticks_msec() < deadline:
			await process_frame
		_check(bar.value == goal, "%s: 설명 끝까지 움직임 %s / %s" % [event.as_text(), bar.value, goal])
		_check(target.has_focus() and pinned.is_open(), "스크롤해도 포커스와 설명이 그대로임")
		var release: InputEvent = event.duplicate()
		if release is InputEventKey:
			release.pressed = false
		else:
			release.axis_value = 0.0
		Input.parse_input_event(release)
		await process_frame
		await process_frame
	# 적 턴 4배속에서도 같은 시간에 같은 거리만 움직인다. _process의 delta에는 배속이 이미 곱해져 있다.
	bar.value = 0.0
	Input.action_press(&"description_down")
	Engine.time_scale = 4.0
	pinned.call("_process", 0.4)
	Engine.time_scale = 1.0
	Input.action_release(&"description_down")
	_check(absf(bar.value - minf(HoverTooltip.SCROLL_SPEED * 0.1, bottom)) <= 1.0, "4배속에서도 같은 속도: %s" % bar.value)
	# 가려진 용어를 고르면 그 줄까지 움직인다.
	bar.value = 0.0
	for step: int in range(pinned.card.term_order().size()):
		_press_key(KEY_DOWN)
		_check((pinned.get("_scroll") as Control).get_global_rect().grow(1.0).encloses(pinned.get("_term_rect") as Rect2), "고른 용어 %d가 보임: %s" % [step, pinned.get("_term_rect")])
	small.free()
	mage.free()


## 능력치 설명은 실제로 쓰는 곳만 적는다. 고정 수치를 쓰는 몬스터와 면역인 유닛은 그 줄이 없다.
func _test_ability_uses() -> void:
	var expected: Dictionary = {
		CombatUnit.Kind.WARRIOR: ["공격: 명중과 피해|스킬: 밀치기|내성: 만능팔, 개미지옥",
			"수치: AC, 차례 순서|내성: 회전회오리, 폭죽 화살, 지각 해일, 바위 충돌", "내성: 기름 장판", "이 유닛은 쓰지 않음",
			"스킬: 전투의 함성", "수치: 최대 HP, 회복 물약|스킬: 성스러운 장막, 기회 공격, 팔랑크스|내성: 독"],
		CombatUnit.Kind.ARCHER: ["스킬: 밀치기|내성: 만능팔, 개미지옥",
			"수치: AC, 차례 순서|스킬: 장난스러운 화살|내성: 회전회오리, 폭죽 화살, 지각 해일, 바위 충돌|거리: 기름병 던지기",
			"공격: 명중과 피해|스킬: 폭죽 화살, 효시|내성: 기름 장판", "이 유닛은 쓰지 않음", "이 유닛은 쓰지 않음", "수치: 최대 HP, 회복 물약|내성: 독"],
		CombatUnit.Kind.MAGE: ["스킬: 밀치기|내성: 만능팔",
			"수치: AC, 차례 순서|내성: 회전회오리, 폭죽 화살, 지각 해일, 바위 충돌", "스킬: 바위벽, 지각 해일, 돌멩이 요정|내성: 기름 장판", "공격: 명중과 피해|스킬: 지각 해일, 돌멩이 요정",
			"스킬: 개미지옥, 모래갑옷", "수치: 최대 HP, 회복 물약|내성: 독"],
	}
	for kind: CombatUnit.Kind in expected:
		var unit: CombatUnit = _unit(kind)
		unit.initiative_roll = 1
		for ability: int in range(CombatUnit.ABILITY_IDS.size()):
			var uses: String = "|".join(CombatSkillGuide.ability_uses(unit, ability as CombatUnit.Ability))
			_check(uses == expected[kind][ability], "%s %s: %s" % [unit.get_display_name(), CombatUnit.ABILITY_IDS[ability], uses])
		unit.free()
	var boss: CombatUnit = CombatUnit.new()
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.is_ally = false
	boss.initiative_roll = 1
	var strength: String = "|".join(CombatSkillGuide.ability_uses(boss, CombatUnit.Ability.STRENGTH))
	_check(strength == "공격: 명중과 피해|스킬: 만능팔, 회전회오리|내성: 개미지옥", "보스 힘: " + strength)
	_check("|".join(CombatSkillGuide.ability_uses(boss, CombatUnit.Ability.AGILITY)).ends_with("내성: 폭죽 화살"), "보스는 바위 기절에 면역: "
		+ "|".join(CombatSkillGuide.ability_uses(boss, CombatUnit.Ability.AGILITY)))
	boss.free()


func _press_key(key: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
