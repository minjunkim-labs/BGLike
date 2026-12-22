extends SceneTree
## 스킬 설명 창(CombatSkillCard)과 여닫기(HoverTooltip): 접힌 창은 소개와 수치만, 펼친 창은 모든 규칙을 보인다.

const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const ALLIES: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE, CombatUnit.Kind.STONE_FAIRY]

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
	_test_without_actor()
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
	var room: float = HoverTooltip.MAX_HEIGHT - UI_THEME.get_stylebox("panel", "HudPanel").get_minimum_size().y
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
		if skill in CombatActionRules.EXTRA_COSTS:
			_check(CombatActionRules.cost_text(skill) in text, "%s: 복합 비용" % skill)
		for term: String in CombatSkillGuide.terms_in("\n".join(rules)):
			_check("%s: %s" % [term, CombatSkillGuide.TERMS[term]] in text, "%s: 용어 풀이 %s" % [skill, term])
		_check(open.get_combined_minimum_size().y <= room and open.get_combined_minimum_size().x <= open.custom_minimum_size.x,
			"%s: 펼친 창도 최대 폭·높이 안: %s" % [skill, open.get_combined_minimum_size()])
		_check(shut.get_combined_minimum_size().y < open.get_combined_minimum_size().y
			and shut.get_combined_minimum_size().x <= shut.custom_minimum_size.x, "%s: 접힌 창이 더 낮음" % skill)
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


## 캐릭터 선택처럼 유닛이 없으면 수치 없이 소개와 규칙만 보인다.
func _test_without_actor() -> void:
	for skill: String in ["firework_arrow", "antlion", "phalanx", "steel_charge"]:
		var shut: CombatSkillCard = _card(skill, null, false)
		var open: CombatSkillCard = _card(skill, null, true)
		_check(CombatSkillGuide.intro(null, skill) in shut.shown_text() and "%" not in shut.shown_text(), "유닛 없는 접힌 창: " + shut.shown_text())
		for rule: String in CombatSkillGuide.rules(null, skill):
			_check(rule in open.shown_text() and "%" not in rule, "유닛 없는 펼친 창: " + rule)
		shut.free()
		open.free()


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
