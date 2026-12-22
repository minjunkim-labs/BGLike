extends SceneTree
## 스킬 설명 창(CombatSkillCard)과 여닫기(HoverTooltip): 접힌 창은 소개와 수치만, 펼친 창은 모든 규칙을 보인다.

const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const ALLIES: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE, CombatUnit.Kind.STONE_FAIRY]

## 펼친 창에서 빠지면 안 되는 말. 옛 설명(#1115 전)과 캐릭터 기획 문서의 규칙과 수치를 손으로 옮겨, 문장을 다듬다 규칙이 사라지면 걸린다.
const KEY_RULES: Dictionary[String, Array] = {
	"attack": ["사거리", "명중", "피해", "대 AC"],
	"sweep": ["정면 반달 5칸", "인접한 칸", "시계방향", "아군은 맞지 않", "÷2"],
	"cross_slash": ["인접한 적 1명", "2번", "둘째 타격은 취소", "전투마다 1/1", "비용: 행동 1 + 보조 행동 1"],
	"steel_charge": ["1칸 밀치고", "1칸 전진", "쓰러지면 그 칸으로 전진", "밀 수 없으면 피해만", "기회 공격을 받지 않", "전투마다 1/1", "비용: 보조 행동 1 + 이동력 1"],
	"holy_veil": ["건강 굴림값", "HP보다 먼저", "3턴", "더 큰 값"],
	"battle_cry": ["의지 굴림값", "모든 아군", "명중굴림에 더", "2턴", "전사가 쓰러져도", "전투마다 1/1"],
	"shove": ["대상의 힘 DC", "1칸 밀려", "버팁니다", "기절한 대상과 아군은 판정 없이", "인접 1칸"],
	"jump": ["1~2칸", "높이 2까지", "높이 3 이상", "피해를 받", "비용: 보조 행동 1 + 이동력"],
	"opportunity": ["인접 칸을 벗어나면", "기본 공격"],
	"counter": ["인접한 적", "빗나가면", "반드시 명중"],
	"potion": ["2d4+2", "최대 HP를 넘지"],
	"second_wind": ["1d10+1", "최대 HP를 넘지"],
	"disengage": ["이번 턴", "기회 공격을 받지 않"],
	"trick_arrow": ["아군이 있는 칸도", "지능 d6", "1이면 삐끗", "2~3이면 물", "4~6이면 화염", "빗나가도", "그 눈만큼 피해", "화상을 1중첩", "화상을 모두 끕", "1~6칸"],
	"firework_arrow": ["발밑도", "반경 1", "민첩", "두 눈의 합", "주사위 레벨과 솜씨 가감을 한 번씩", "절반", "아군과 자신도", "기름은 점화", "막당 1/1"],
	"whistle": ["세 줄 띠", "의지", "산만함 2턴", "피해는 주지 않", "불리", "전투마다 1/1"],
	"aegisal": ["+2발", "1발을 쓰고", "2번 굴려 높은 값", "전투가 끝나면 사라"],
	"arrow_barrage": ["애기살", "한 대상", "남은 발은 사라", "막당 1/1"],
	"bow_bash": ["내성굴림 없이 1칸 밀", "밀 수 없으면 피해만"],
	"oil_throw": ["십자 5칸", "3턴", "솜씨 DC 4", "넘어짐", "아이템을 쓰지 않"],
	"oil_bottle": ["십자 5칸", "3턴", "솜씨 DC 4", "넘어짐", "기름병 1개"],
	"reflex": ["명중이 확정된", "상하좌우 1칸", "명중굴림을 하는 공격에만", "넘어지면 쓸 수 없", "비용: 반응 1 + 이동력 1"],
	"stealth": ["다음 내 턴 시작까지", "대상으로 지정할 수 없", "범위 효과와 장판은 맞", "공격 동작을 쓰면 풀", "전투마다 1/1"],
	"vine_pull": ["반경 2칸", "인접한 빈 칸", "인접한 적은 제외", "힘", "버팁니다"],
	"keystone": ["적이나 오브젝트", "빈 칸과 아군은 겨눌 수 없", "엄폐를 무시", "옆에 적이 있으면", "불리", "÷2"],
	"rock_wall": ["1~4칸, 높이 차 1 이하", "유닛, 오브젝트, 장판이 없는 빈 땅", "높이\n2", "내구도\n10", "2개까지", "가장 오래된 벽"],
	"rock_wall_dismiss": ["거리 제한 없음", "이동 칸과 사선", "집중 중에는 쓸 수 없"],
	"antlion": ["3×3", "2~4칸", "아군도", "명중굴림이 불리", "이동력이 절반", "힘 DC 10", "그 턴의 이동력을 모두 잃", "최대 3턴", "행동, 보조 행동, 반응을 쓸 수 없", "이동하거나 기절하면 끝", "마법 슬롯 3/3", "슬롯을 1칸", "막마다 차는"],
	"fissure": ["일직선 3칸", "2~4칸", "아군도", "밀려날 칸이 없거나", "상자, 바위, 바위벽", "원래 바닥", "최대 3턴", "행동, 보조 행동, 반응을 쓸 수 없", "슬롯을 1칸", "막마다 차는"],
	"rock_sled": ["본인 포함", "거리 제한 없음", "걸어서 5칸", "이동력을 쓰지 않", "기회 공격을 받지 않", "이탈 판정을 하지 않", "돌갑옷은 그대로", "집중 중에는 쓸 수 없", "슬롯을 1칸", "막마다 차는"],
	"stone_armor": ["아군 0~4칸(본인 포함), 높이 차 1 이하", "AC를 2 올", "이미 걸린 대상", "이동력을 써서 이동하면", "강제 이동으로는 사라지지 않", "전투마다 2/2"],
	"stone_fairy": ["1~4칸의 빈 땅, 높이 차 1 이하", "HP 10", "AC 5", "이동력 4", "힘 d4", "이동과 근접 기본 공격만", "마법사 바로 뒤", "Tab", "전투마다 1/1", "전투가 끝나면 사라"],
	"phalanx": ["인접한 아군", "전사와 그 아군의 AC가 1 오릅니다", "중첩되지 않"],
	"brawn": ["기회 공격이 명중하면", "이동력이 바로 0"],
	"moving_shot": ["첫 행동 원거리 공격", "인접한 빈 칸으로 1칸", "이동력을 쓰지 않", "기회 공격을 받지 않", "두 번 우클릭", "다른 일을 하면"],
	"mole_feet": ["이동력 반감", "이탈 판정", "기름 장판", "불리는 받"]
}
## 사용 불가 이유 가운데 가장 긴 문구. 붙어도 펼친 창이 잘리지 않아야 한다.
const LONGEST_REASON: String = "넘어짐: 일어난 뒤에 쓸 수 있음"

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
	root.size = Vector2i(1280, 720)
	_screen = Control.new()
	_screen.theme = UI_THEME
	root.add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	for kind: CombatUnit.Kind in ALLIES:
		_test_cards(kind)
	_test_values()
	_test_party_select()
	_test_language()
	await _test_toggle()
	HoverTooltip.expanded = false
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
	var card: CombatSkillCard = CombatSkillCard.new(skill, actor, expanded, HoverTooltip.MAX_WIDTH - padding, reason)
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
		var intro: String = CombatSkillGuide.intro(unit, skill)
		_check(text.begins_with(title + "\n") and not intro.is_empty() and intro in text and "자세히" in text,
			"%s: 접힌 창은 이름·소개·여는 키를 보임: %s" % [skill, text])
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
			_check(rule in text, "%s: 펼친 창에 규칙이 모두 있음: %s" % [skill, rule])
			_check(rule.ends_with("다."), "%s: 규칙은 온전한 문장: %s" % [skill, rule])
		for fact: CombatSkillGuide.Fact in facts:
			_check(fact.full.is_empty() or fact.label in text and fact.full in text, "%s: 펼친 창의 수치 %s" % [skill, fact.full])
		_check(KEY_RULES.has(skill), "%s: 빠지면 안 되는 말 목록이 있음" % skill)
		for words: String in KEY_RULES.get(skill, []):
			_check(words in text, "%s: 펼친 창에 '%s'가 있음: %s" % [skill, words, text])
		if skill in CombatActionRules.EXTRA_COSTS:
			_check(CombatActionRules.cost_text(skill) in text, "%s: 복합 비용" % skill)
		for term: String in CombatSkillGuide.terms_in("\n".join(rules)):
			_check("%s: %s" % [term, CombatSkillGuide.TERMS[term]] in text, "%s: 용어 풀이 %s" % [skill, term])
		_check(open.get_combined_minimum_size().y <= room and open.get_combined_minimum_size().x <= open.custom_minimum_size.x,
			"%s: 펼친 창도 최대 폭·높이 안: %s" % [skill, open.get_combined_minimum_size()])
		_check(shut.get_combined_minimum_size().y < open.get_combined_minimum_size().y
			and shut.get_combined_minimum_size().x <= shut.custom_minimum_size.x, "%s: 접힌 창이 더 낮음" % skill)
		if not passive:
			var blocked: CombatSkillCard = _card(skill, unit, true, LONGEST_REASON)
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
	_check("힘 d20 +1\n" in attack.shown_text() and "힘 d20+2" in attack.shown_text(), "명중·피해 보정: " + attack.shown_text())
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
	_check("★ 마법 슬롯 2/3" in antlion.shown_text() and "! 아군도 걸립니다." in antlion.shown_text(), "슬롯과 아군 경고: " + antlion.shown_text())
	antlion.free()
	mage.free()


## 캐릭터 선택은 직업마다 제 새 유닛의 수치를 보인다.
func _test_party_select() -> void:
	var party: PartySelect = PartySelect.new()
	_screen.add_child(party)
	party.open()
	var tooltip: HoverTooltip = party.get("_tooltip")
	HoverTooltip.expanded = true
	# 직업마다 다른 수치. 다른 직업의 유닛을 쓰면 걸린다.
	var own: Dictionary[String, String] = {"sweep": "힘 d20 ", "trick_arrow": "솜씨 d20 ", "keystone": "지능 d20 "}
	for skill: String in own:
		var icon: Control = party.find_child("Skill_" + skill, true, false)
		icon.mouse_entered.emit()
		tooltip.call("_update")
		_check(own[skill] in tooltip.shown_text(), "캐릭터 선택 %s은 제 직업의 수치: %s" % [skill, tooltip.shown_text()])
		icon.mouse_exited.emit()
	for skill: String in ["holy_veil", "battle_cry", "aegisal", "firework_arrow", "oil_throw", "rock_wall", "antlion"]:
		var icon: Control = party.find_child("Skill_" + skill, true, false)
		icon.mouse_entered.emit()
		tooltip.call("_update")
		for words: String in KEY_RULES[skill]:
			_check(words in tooltip.shown_text(), "캐릭터 선택 %s에 '%s'가 있음: %s" % [skill, words, tooltip.shown_text()])
		icon.mouse_exited.emit()
	HoverTooltip.expanded = false
	party.free()


## 언어(#900): 이미 읽은 소개·경고·용어 표도 바꾼 언어로 나오고, 되돌리면 한국어로 돌아온다.
func _test_language() -> void:
	var locale_before: String = TranslationServer.get_locale()
	# 실행 환경의 언어가 이미 en이면 번역을 더하기 전에 만든 표가 남으므로 한국어에서 시작한다.
	TranslationServer.set_locale("ko")
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	var korean: Array[String] = _antlion_texts()
	var english: Translation = Translation.new()
	english.locale = "en"
	for pair: Array in [[korean[0], "Antlion Pit"], [korean[1], "Digs a sand trap."], [korean[2], "Allies are caught too."],
			["집중", "Concentration"], [korean[3], "No other actions."], [CombatActionRules.EFFECTS["antlion"], "Starts Concentration."],
			[CombatSkillGuide.RANGED_ATTACK_INTRO, "Shoots an arrow."]]:
		english.add_message(pair[0], pair[1])
	TranslationServer.add_translation(english)
	TranslationServer.set_locale("en")
	var shut: CombatSkillCard = _card("antlion", mage, false)
	for words: String in ["Antlion Pit", "Digs a sand trap.", "! Allies are caught too."]:
		_check(words in shut.shown_text(), "영어 접힌 창에 '%s'가 있음: %s" % [words, shut.shown_text()])
	var open: CombatSkillCard = _card("antlion", mage, true)
	_check("Starts Concentration." in open.shown_text() and "Concentration: No other actions." in open.shown_text(),
		"영어 펼친 창의 규칙과 용어 풀이: " + open.shown_text())
	_check(CombatSkillGuide.intro(archer, "attack") == "Shoots an arrow.", "원거리 기본 공격 소개도 영어")
	TranslationServer.set_locale("ko")
	_check(_antlion_texts() == korean and korean[0] == "개미지옥", "다시 한국어")
	TranslationServer.remove_translation(english)
	TranslationServer.set_locale(locale_before)
	for node: Node in [shut, open, mage, archer]:
		node.free()


func _antlion_texts() -> Array[String]:
	return [CombatActionRules.NAMES["antlion"], CombatSkillGuide.INTROS["antlion"], CombatSkillGuide.WARNINGS["antlion"], CombatSkillGuide.TERMS["집중"]]


## F·대상 우클릭·컨트롤러 위쪽 버튼으로 여닫고, 접을 때까지 다른 스킬에도 이어진다.
func _test_toggle() -> void:
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	_tooltip = HoverTooltip.new()
	_screen.add_child(_tooltip)
	_tooltip.card = func(skill: String, expanded: bool, room: float) -> CombatSkillCard:
		return CombatSkillCard.new(skill, unit, expanded, room)
	var targets: Array[Button] = []
	for skill: String in ["attack", "sweep", ""]:
		var target: Button = HoverTooltip.HoverButton.new()
		target.size = Vector2(36, 36)
		target.position = Vector2(300 + 50 * targets.size(), 250)
		target.tooltip_text = "설명 " + skill
		if not skill.is_empty():
			target.set_meta(HoverTooltip.SKILL_META, skill)
		_screen.add_child(target)
		_tooltip.attach(target)
		targets.append(target)
	await process_frame
	HoverTooltip.expanded = false
	_press_key(KEY_F)
	_check(not HoverTooltip.expanded, "설명이 없을 때 F는 아무 일도 하지 않음")
	targets[0].mouse_entered.emit()
	_check(not _tooltip.visible, "설명은 0.5초 뒤에 뜸")
	_press_key(KEY_F)
	_check(_tooltip.visible and HoverTooltip.expanded and "접기" in _tooltip.shown_text(), "기다리는 중에 F를 누르면 바로 펼쳐서 뜸")
	targets[0].mouse_exited.emit()
	targets[1].grab_focus()
	_tooltip.call("_update")
	_check("휩쓸기" in _tooltip.shown_text() and "접기" in _tooltip.shown_text(), "다른 스킬도 펼친 채로 보임")
	var height: float = _tooltip.size.y
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = Vector2(100, 100)
	root.push_input(click, true)
	_check(HoverTooltip.expanded, "포커스로 띄운 설명은 대상 밖 우클릭(이동)을 받지 않음")
	click.position = targets[1].get_global_transform_with_canvas() * (targets[1].size / 2.0)
	root.push_input(click, true)
	_check(not HoverTooltip.expanded and "자세히" in _tooltip.shown_text() and _tooltip.size.y < height, "대상 우클릭으로 접음")
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	pad.pressed = true
	root.push_input(pad, true)
	_check(HoverTooltip.expanded, "컨트롤러 위쪽 버튼으로 펼침")
	_tooltip.hidden_when = func() -> bool: return true
	_press_key(KEY_F)
	_check(HoverTooltip.expanded, "앞을 가리는 창이 열리면 여닫지 않음")
	_tooltip.hidden_when = func() -> bool: return false
	targets[1].release_focus()
	targets[2].mouse_entered.emit()
	_tooltip.call("_update")
	_press_key(KEY_F)
	_check(HoverTooltip.expanded and _tooltip.shown_text() == "설명 ", "스킬이 아닌 설명은 글 그대로이고 F를 받지 않음")
	targets[2].mouse_exited.emit()
	unit.free()


func _press_key(key: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
