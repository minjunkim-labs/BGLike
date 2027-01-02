extends SceneTree
## 정비 화면의 성장(#1223): 탭과 남은 수, 능력치 강화, 스킬 배우기, 못 끼는 장비 표시, 종료 확인, 영어 배치.

const WARRIOR: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
const ARCHER: CombatUnit.Kind = CombatUnit.Kind.ARCHER
const MAGE: CombatUnit.Kind = CombatUnit.Kind.MAGE

var checks: int = 0
var failures: int = 0
var prep: CombatPreparation
var loot: CombatLoot
var party: Array[CombatUnit] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _test_tabs_and_die()
	await _test_absolute_faces()
	await _test_skills()
	await _test_unwearable()
	await _test_downed()
	await _test_leftovers()
	await _test_reopen()
	await _test_detail_keys()
	await _test_click_to_show()
	await _test_skill_states()
	await _test_auto_pick()
	await _test_opened_skill()
	await _test_double_press()
	await _test_upgrade_preview()
	await _test_nothing_moves()
	await _test_layout()
	print("Growth screen: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _open(kinds: Array[CombatUnit.Kind], earned: int = 1, rewards: Array[Dictionary] = [], final_stage: bool = false) -> void:
	_close()
	loot = CombatLoot.new()
	for kind: CombatUnit.Kind in kinds:
		var unit: CombatUnit = CombatUnit.new_ally(kind)
		unit.growth.earn(earned)
		party.append(unit)
	prep = CombatPreparation.new()
	root.add_child(prep)
	prep.open_rewards(loot, party, rewards, final_stage, final_stage)


func _close() -> void:
	if prep != null:
		prep.free()
		prep = null
	for unit: CombatUnit in party:
		unit.free()
	party.clear()


func _button(node_name: String) -> Button:
	return prep.find_child(node_name, true, false) as Button


## 버튼을 누르고 화면이 자리를 잡을 때까지 기다린다. 포인트를 쓰는 버튼은 연타 막는 시간을 넘긴 뒤에 누른다.
func _press(node_name: String) -> void:
	if node_name.begins_with("UpgradeDie") or node_name == "SpendPoint":
		await create_timer(CombatPreparation.SPEND_GUARD_MSEC / 1000.0 + 0.05).timeout
	_button(node_name).pressed.emit()
	await process_frame
	await process_frame


func _words(top: Node) -> String:
	if top == null:
		return ""
	var words: PackedStringArray = []
	for label: Node in top.find_children("*", "Label", true, false):
		words.append((label as Label).text)
	return " ".join(words)


func _count(node_name: String) -> String:
	var badge: Control = prep.find_child(node_name, true, false) as Control
	return "" if badge == null else _words(badge)


func _test_tabs_and_die() -> void:
	_open([WARRIOR, MAGE])
	await process_frame
	_check(_count("Unspent0") == "2" and _count("Unspent1") == "2" and _count("UnspentPoints") == "1",
		"캐릭터 탭에는 쓰지 않은 강화와 포인트의 합, 스킬 탭에는 포인트: %s %s %s" % [_count("Unspent0"), _count("Unspent1"), _count("UnspentPoints")])
	var before: int = party[0].get_ability_sides(CombatUnit.Ability.STRENGTH)
	await _press("Ability_strength")
	_check(before == 8 and _button("UpgradeDie0").text == "d10으로 강화", "누른 능력치의 다음 주사위를 버튼에 적음: " + _button("UpgradeDie0").text)
	_check("휩쓸기" in _words(prep.detail.find_child("Uses", true, false)), "강화하기 전에 그 능력치를 쓰는 스킬을 보임")
	await _press("UpgradeDie0")
	_check(party[0].get_ability_sides(CombatUnit.Ability.STRENGTH) > before and party[0].growth.die_upgrades == 0, "강화하면 주사위가 커지고 강화를 하나 씀")
	_check(_count("Unspent0") == "1" and _button("Ability_strength").find_child("Upgradable", true, false) == null, "남은 수가 줄고, 강화가 없으면 초록 ▲도 없음")
	_check(_button("UpgradeDie0").disabled, "강화가 없으면 버튼이 꺼짐")
	# 연타: 두 번째 누름이 두 번째 강화를 쓰지 않는다.
	party[0].growth.earn(2)
	prep.refresh()
	await _press("Ability_agility")
	await create_timer(CombatPreparation.SPEND_GUARD_MSEC / 1000.0 + 0.05).timeout
	_button("UpgradeDie0").pressed.emit()
	_button("UpgradeDie0").pressed.emit()
	_check(party[0].growth.die_upgrades == 1, "강화 버튼을 연달아 눌러도 한 번만 씀: %d" % party[0].growth.die_upgrades)
	# 건강은 최대 HP를 올리고 잃은 HP는 그대로 둔다.
	party[0].hit_points -= 3
	prep.refresh()
	await _press("Ability_health")
	await _press("UpgradeDie0")
	_check(party[0].get_max_hit_points() - party[0].hit_points == 3, "건강을 강화해도 잃은 HP는 그대로")
	await _press("Tab1")
	_check(prep.shown_unit() == party[1] and _button("Weapon1") != null and _button("Weapon0") == null, "탭을 누르면 그 캐릭터의 장비와 능력치만 보임")


func _test_absolute_faces() -> void:
	_open([WARRIOR, MAGE], 8)
	var unit: CombatUnit = party[0]
	while unit.get_ability_sides(CombatUnit.Ability.STRENGTH) < 12:
		unit.upgrade_die(CombatUnit.Ability.STRENGTH)
	prep.refresh()
	await _press("Ability_strength")
	_check(_button("UpgradeDie0") != null and _button("UpgradeDie1") != null and _button("UpgradeDie1").text == "절대성공 추가", "d12에서는 두 갈래를 나란히 보임")
	await _press("UpgradeDie1")
	_check(unit.get_ability_sides(CombatUnit.Ability.STRENGTH) == 12 and unit.get_absolute_faces(CombatUnit.Ability.STRENGTH) == 1
		and _button("Ability_strength").find_child("Marks", true, false).find_children("*", "Control", true, false).filter(func(part: Node) -> bool: return part is UiType.Glyph and part.name != "Upgradable").size() == 1,
		"절대성공을 고르면 d12에 별이 하나 붙음")
	_check(_button("UpgradeDie0") != null and _button("UpgradeDie1") == null, "한 갈래를 고른 d12는 d20으로만 감")


func _test_skills() -> void:
	_open([WARRIOR, MAGE], 8)
	await _press("SkillTab")
	var growth: CombatGrowth = party[0].growth
	var tree: CombatSkillTree = growth.tree()
	_check(prep.find_children("Skill?", "Button", true, false).size() == tree.skills.size(), "스킬 탭은 그 직업의 스킬 여덟 칸")
	_check(_words(prep.find_child("SkillCount", true, false)) == "배운 스킬 %d/%d" % [growth.skill_count(), CombatGrowth.SKILL_LIMIT], "배운 수와 한도: " + _words(prep.find_child("SkillCount", true, false)))
	for index: int in range(tree.skills.size()):
		var skill: String = tree.skills[index]
		await _press("Skill%d" % index)
		var button: Button = _button("SpendPoint")
		_check((prep.find_child("Spend%d" % index, true, false) != null) == growth.can_spend_on(skill), "%s: 지금 포인트를 쓸 수 있는 칸에만 초록 ▲" % skill)
		_check((button != null and not button.disabled) == growth.can_spend_on(skill), "%s: 쓸 수 있을 때만 버튼이 켜짐" % skill)
		if button != null and button.disabled:
			_check(_words(prep.detail).contains("! " + button.tooltip_text), "%s: 꺼진 까닭을 버튼 옆에 적음" % skill)
		if not growth.is_ready(skill):
			_check(button == null and "준비 중" in _words(prep.detail), "%s: 준비 중인 스킬은 버튼 없이 알림만" % skill)
	var next: int = tree.skills.find_custom(func(skill: String) -> bool: return not growth.knows(skill) and growth.can_spend_on(skill))
	var points: int = growth.skill_points
	await _press("Skill%d" % next)
	await _press("SpendPoint")
	_check(growth.knows(tree.skills[next]) and growth.skill_points == points - 1, "배우기는 포인트 하나로 스킬을 배움")
	_check(prep.state.selected_kind == "skill", "배운 뒤에도 고른 스킬이 그대로 열려 있음")
	# 스킬 탭인 채로 캐릭터를 바꾸면 그 캐릭터의 트리다.
	await _press("Tab1")
	_check(_words(prep.find_child("SkillTree", true, false)).contains("모래갑옷") and _count("UnspentPoints") == str(party[1].growth.usable_skill_points()), "캐릭터를 바꾸면 그 캐릭터의 트리")


func _test_unwearable() -> void:
	var bow: Dictionary = CombatLoot.new().make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1})
	_open([WARRIOR, ARCHER], 1, [bow] as Array[Dictionary])
	await _press("Item0")
	_check(_button("Item0").find_child("Unwearable", true, false) != null, "보는 캐릭터가 못 끼는 장비 칸에 !")
	_check(_button("Ally0").disabled and not _button("Ally1").disabled, "탭을 바꾸지 않아도 낄 수 있는 캐릭터의 버튼은 켜져 있음")
	await _press("Tab1")
	_check(_button("Item0").find_child("Unwearable", true, false) == null, "낄 수 있는 캐릭터로 바꾸면 !가 사라짐")
	await _press("Tab0")
	await _press("Item0")
	await _press("Ally1")
	_check(party[1].weapon.get("id", "") == "shortbow" and prep.rewards.is_empty() and prep.shown_unit() == party[0], "다른 캐릭터에게 바로 끼우고 보던 탭은 그대로")
	# 전사의 탭에서 활을 골라도 활을 쓰는 궁수에게 필요한 주사위가 보인다. 명중 +4는 솜씨 d10이고 궁수는 d8이다(#1228).
	_open([WARRIOR, ARCHER], 1, [CombatLoot.new().make_item("shortbow", {"attack_bonus": 4, "damage_bonus": 5})] as Array[Dictionary])
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		prep.refresh()
		await _press("Item0")
		var line: Control = prep.detail.find_child("Need", true, false) as Control
		_check("d10" in _words(line) and "d8" in _words(prep.detail.find_child("OwnDie", true, false)), "%s: 못 쓰는 무기에도 쓰는 캐릭터의 주사위: %s" % [locale, _words(line)])
		_check(line.get_combined_minimum_size().x <= CombatPreparationDetail.FACT_WIDTH, "%s: 착용 조건이 옆 칸을 밀지 않음: %s" % [locale, line.get_combined_minimum_size().x])
		await _press("Item0")
	TranslationServer.set_locale("ko")
	# 장비 수치에 맞는 주사위가 모자라면 붉은 칸이고, 필요한 주사위와 캐릭터마다의 지금 주사위를 적는다(#1228).
	for case: Array in [[1, "의지d4", false], [3, "! 의지d8", true]]:
		var bracken: Dictionary = CombatLoot.new().make_item("bracken_armor", {"defense_bonus": case[0], "max_hit_points": 5})
		_open([WARRIOR, ARCHER], 1, [bracken] as Array[Dictionary])
		await _press("Item0")
		_check((_button("Item0").find_child("Unwearable", true, false) != null) == case[2] and _button("Ally0").disabled == case[2],
			"고사리 갑주 +%d: 의지 d6인 전사의 칸과 버튼" % case[0])
		var need: String = "".join(prep.detail.find_child("Need", true, false).find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
		var own: Array = prep.detail.find_children("OwnDie", "", true, false).map(func(die: Node) -> String: return _words(die))
		_check(need == "착용" + (case[1] as String).replace(" ", "") and own.size() == 2 and "d6" in own[0] and "d4" in own[1],
			"고사리 갑주 +%d: 필요한 주사위 %s, 지금 주사위 %s" % [case[0], need, own])


func _test_downed() -> void:
	_open([WARRIOR, MAGE])
	party[0].hit_points = 0
	prep.refresh()
	await process_frame
	_check("전투 불능" in _words(_button("Tab0")), "쓰러진 캐릭터는 탭에 전투 불능")
	await _press("Ability_strength")
	await _press("UpgradeDie0")
	_check(party[0].growth.die_upgrades == 0 and party[0].hit_points == 0, "쓰러진 캐릭터도 강화하고, 강화로 일어나지는 않음")


func _test_leftovers() -> void:
	var potion: Dictionary = CombatLoot.new().make_item("healing_potion")
	_open([WARRIOR, MAGE], 1, [potion] as Array[Dictionary])
	var finished: Array[int] = [0]
	prep.finished.connect(func() -> void: finished[0] += 1)
	prep.advance()
	await process_frame
	var rows: Array = prep.confirmation_rows.get_children().map(_words)
	_check(rows == ["전사 주사위 강화 1 스킬 포인트 1 다음 정비로", "마법사 주사위 강화 1 스킬 포인트 1 다음 정비로", "받지 않은 보상 1 가방으로"], "남은 것과 가는 곳을 한 줄씩: %s" % [rows])
	prep.discard_dialog.canceled.emit()
	_check(prep.visible and finished[0] == 0, "돌아가면 정비를 이어 감")
	prep.advance()
	prep.discard_dialog.confirmed.emit()
	_check(finished[0] == 1 and party.all(func(unit: CombatUnit) -> bool: return unit.growth.die_upgrades == 1 and unit.growth.skill_points == 1)
		and loot.bag.size() == 1, "마치면 강화와 포인트가 남고 보상은 가방으로")
	# 가방에 다 들어가지 않으면 들어간다고 말하지 않고, 부족 안내는 자리를 비우러 탭을 바꿔도 남는다.
	_open([WARRIOR, MAGE], 1, [potion] as Array[Dictionary])
	while loot.bag.size() < loot.bag_limit():
		loot.bag.append(loot.make_item("healing_potion"))
	await _press("SkillTab")
	prep.advance()
	await process_frame
	_check(_words(prep.confirmation_rows.get_child(-1)) == "받지 않은 보상 1 ! 가방 1칸 부족", "모자란 칸 수를 적음: " + _words(prep.confirmation_rows.get_child(-1)))
	prep.discard_dialog.confirmed.emit()
	await _press("BagTab")
	_check(prep.visible and prep.bag_notice.visible, "가방 탭을 열어도 부족 안내가 남음")
	# 런의 끝에는 쓸 곳이 없으므로 묻지 않는다.
	_open([WARRIOR, MAGE], 1, [], true)
	_check(prep.state.units_with_leftovers().is_empty(), "마지막 정비는 남은 강화를 묻지 않음")


## 전투 장면은 정비 화면 하나를 스테이지마다 다시 연다. 지난번에 가리킨 스킬 대신 새 보상을 보인다.
func _test_reopen() -> void:
	_open([WARRIOR, MAGE])
	await _press("SkillTab")
	_button("Skill3").grab_focus()
	await process_frame
	prep.advance()
	prep.discard_dialog.confirmed.emit()
	prep.hide()
	prep.open_rewards(loot, party, [loot.make_item("healing_potion")] as Array[Dictionary], false, false)
	await process_frame
	_check(prep.visible and "회복 물약" in _words(prep.detail), "다시 열면 첫 보상부터 설명함: " + _words(prep.detail))


## F로 펼쳐도 누르던 버튼에 포커스가 남고, 넘친 글은 키로도 넘긴다.
func _test_detail_keys() -> void:
	_open([MAGE, WARRIOR], 3)
	await _press("SkillTab")
	await _press("Skill2")
	_check(prep.detail.find_children("Warning*", "Label", true, false).size() == 2, "개미지옥의 아군 피해와 집중 경고를 버튼과 같은 칸에 모두 보임")
	_button("SpendPoint").grab_focus()
	await _press_f()
	_check(_button("SpendPoint").has_focus(), "F로 펼친 뒤에도 배우기 버튼에 포커스")
	# 위의 칸을 다 덮고도 넘치는 글은 지금 없어서, 빈 칸으로 더 긴 설명을 대신한다.
	var filler: Control = Control.new()
	filler.custom_minimum_size.y = 200.0
	prep.detail.add_child(filler)
	await process_frame
	await process_frame
	var scroll: ScrollContainer = prep.detail.get_parent() as ScrollContainer
	Input.action_press(&"description_down")
	await create_timer(0.4).timeout
	Input.action_release(&"description_down")
	_check(scroll.scroll_vertical > 0, "넘친 설명을 Page Down으로 넘김")
	scroll.scroll_vertical = 0
	var pan: InputEventPanGesture = InputEventPanGesture.new()
	pan.delta = Vector2(0.0, 0.25)
	pan.position = scroll.get_global_rect().get_center()
	for step: int in range(40):
		root.push_input(pan, true)
		await process_frame
	_check(scroll.scroll_vertical >= 4, "트랙패드로 천천히 넘겨도 움직임: %s" % scroll.scroll_vertical)


func _press_f() -> void:
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	prep._input(key)
	for frame: int in range(4):
		await process_frame


## 아래 설명은 마우스를 올리거나 포커스를 옮겨서가 아니라 눌러야 바뀐다(2027-01-02 피드백 6).
func _test_click_to_show() -> void:
	_open([WARRIOR, MAGE], 1, [loot.make_item("trial_armor", {"defense_bonus": 1}), loot.make_item("healing_potion")] as Array[Dictionary])
	party[0].armor = loot.make_item("trial_armor", {"defense_bonus": 1})
	await process_frame
	for node_name: String in ["Item1", "Ability_health"]:
		var before: String = _words(prep.detail)
		_button(node_name).mouse_entered.emit()
		_button(node_name).grab_focus()
		await process_frame
		_check(_words(prep.detail) == before, "%s: 올리거나 포커스를 두기만 하면 설명이 그대로" % node_name)
		await _press(node_name)
		_check(_words(prep.detail) != before and _button(node_name).has_focus(), "%s: 누르면 설명이 바뀌고 포커스는 그 칸에 남음" % node_name)
	await _press("Item1")
	_check(not "방어" in _words(prep.detail.find_child("Stats", true, false)), "물약의 수치에 낀 방어구의 수치가 섞이지 않음")
	await _press("SkillTab")
	var shown: String = _words(prep.detail)
	_button("Skill3").mouse_entered.emit()
	await process_frame
	_check(_words(prep.detail) == shown, "스킬도 올리기만 하면 설명이 그대로")
	await _press("Skill3")
	_check(_words(prep.detail) != shown, "스킬도 누르면 설명이 바뀜")
	_check(prep.find_children("*", "", true, false).all(func(node: Node) -> bool:
		return node is not UiType.Glyph or (node as UiType.Glyph).rows != UiType.GLYPHS["mouse_left"]), "좌클릭 그림이 없음")


## 배운 스킬은 제 색의 볼록한 칸, 찍을 수 있는 스킬은 초록 테두리, 찍지 못하는 스킬은 어두운 칸이다(2027-01-02 피드백 7).
func _test_skill_states() -> void:
	_open([WARRIOR, MAGE], 1)
	await _press("SkillTab")
	_check_skill_frames("포인트 하나", ["slot_ready", "slot_ready", "slot_ready", "slot_ready", "slot_idle", "slot_idle", "slot_idle", "slot_idle"])
	_check(_button("Skill2").get_theme_stylebox("pressed") == UiFrames.box("slot_ready_selected"), "찍을 수 있는 칸을 골라도 초록 테두리가 남음")
	_check(_button("Skill4").get_theme_stylebox("pressed") == UiFrames.box("slot_selected"), "찍지 못하는 칸을 고르면 금색만")
	await _press("Skill0")
	await _press("SpendPoint")
	_check_skill_frames("첫 스킬을 강화해 포인트를 다 씀", ["slot_gold", "slot_raised", "slot_idle", "slot_idle", "slot_idle", "slot_idle", "slot_idle", "slot_idle"])


func _check_skill_frames(when: String, frames: Array[String]) -> void:
	for index: int in range(frames.size()):
		var cell: Button = _button("Skill%d" % index)
		_check(cell.get_theme_stylebox("normal") == UiFrames.box(frames[index]), "%s: %d번 칸의 틀 %s" % [when, index, frames[index]])
		_check((cell.get_theme_color("icon_normal_color") == Color.WHITE) == (index < 2), "%s: 배운 두 스킬만 제 색(%d번)" % [when, index])


## 화면이 먼저 골라 둔 것은 탭을 바꾸면 그 탭의 것으로 다시 고르고, 플레이어가 고른 것은 남긴다.
func _test_auto_pick() -> void:
	_open([WARRIOR, MAGE], 1)
	prep.open_rewards(loot, party, [] as Array[Dictionary], false, false, 0)
	loot.bag.clear()
	for unit: CombatUnit in party:
		unit.weapon = {}
		unit.armor = {}
	prep.state.clear_selection()
	prep.refresh()
	_check(prep.state.selected_kind == "ability" and prep.state.selected_index == CombatUnit.Ability.STRENGTH, "아이템이 없으면 전사의 명중 능력치")
	await _press("Tab1")
	_check(prep.state.selected_index == CombatUnit.Ability.INTELLIGENCE, "캐릭터를 바꾸면 마법사의 명중 능력치")
	await _press("SkillTab")
	_check(prep.state.selected_kind == "skill" and prep.state.selected_index == 0, "스킬 탭을 열면 찍을 수 있는 첫 스킬")
	await _press("BagTab")
	await _press("Ability_will")
	await _press("Tab0")
	_check(prep.state.selected_kind == "ability" and prep.state.selected_index == CombatUnit.Ability.WILL, "플레이어가 고른 능력치는 캐릭터를 바꿔도 남음")


## F로 펼친 스킬은 세 직업, 두 언어 모두 스크롤 없이 한눈에 다 보인다. 위의 칸은 움직이지 않고, 걸친 칸은 잘리지 않게 감춘다(2027-01-02 피드백 15).
func _test_opened_skill() -> void:
	var kept: String = TranslationServer.get_locale()
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for kind: CombatUnit.Kind in [WARRIOR, ARCHER, MAGE]:
			_open([kind, WARRIOR], 2)
			await _press("SkillTab")
			var still: Array = _places()
			var folded: Rect2 = prep.detail_panel.get_global_rect()
			for index: int in range(prep.shown_unit().growth.tree().skills.size()):
				await _press("Skill%d" % index)
				await process_frame
				var skill: String = "%s %s" % [locale, prep.shown_unit().growth.tree().skills[index]]
				_check(prep.detail_panel.get_global_rect() == folded, "%s: 접은 설명은 제자리: %s" % [skill, prep.detail_panel.get_global_rect()])
				await _press_f()
				var scroll: ScrollContainer = prep.detail.get_parent() as ScrollContainer
				_check(prep.detail.size.y <= scroll.size.y and prep.detail.size.x <= scroll.size.x, "%s: 펼친 설명이 스크롤 없이 다 보임: %s / %s" % [skill, prep.detail.size, scroll.size])
				_check(_places() == still and prep.detail_panel.get_global_rect().end == folded.end, "%s: 펼쳐도 위의 칸과 진행 버튼이 그대로" % skill)
				_check_covered(skill)
				await _press_f()
				# 키보드로 고른 칸이 덮이면 포커스가 보이는 곳으로 간다.
				_button("Skill%d" % index).grab_focus()
				await _press_f()
				var focused: Control = root.gui_get_focus_owner()
				_check(focused != null and not prep._is_hidden(focused) and focused.name != "SpendPoint", "%s: 펼쳐도 포커스가 보이고, 포인트를 쓰는 버튼으로 저절로 가지 않음: %s" % [skill, focused])
			# 덮인 칸으로 옮기거나 다른 캐릭터를 고르면 접혀 다시 다 보인다.
			_button("Skill0").grab_focus()
			await process_frame
			await process_frame
			_check(prep.detail_panel.get_global_rect() == folded and _button("Skill7").modulate.a == 1.0, "%s %d: 다른 칸으로 옮기면 접힘" % [locale, kind])
	# 펼친 채 배워도 포커스가 덮인 칸으로 돌아가지 않는다.
	await _press("Skill2")
	await _press_f()
	await _press("SpendPoint")
	await process_frame
	_check(prep.shown_unit().growth.knows(prep.shown_unit().growth.tree().skills[2]) and not prep._is_hidden(root.gui_get_focus_owner()),
		"펼친 채 배운 뒤에도 포커스가 보임: %s" % root.gui_get_focus_owner())
	# 펼친 채 아직 보이는 칸을 마우스로 한 번 누르면 접히면서 그 칸을 바로 고른다.
	await _press("Skill2")
	await _press_f()
	for pressed: bool in [true, false]:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = _button("Skill1").get_global_rect().get_center()
		root.push_input(click, true)
		await process_frame
		await process_frame
	_check(prep.state.selected_index == 1 and _button("Skill1").has_focus() and not prep._is_hidden(_button("Skill7")), "펼친 채 다른 칸을 눌러도 한 번에 골라짐: %d" % prep.state.selected_index)
	await _press_f()
	# 펼친 채 창의 폭이 바뀌면 그 폭에 맞춰 다시 그린다.
	var full: Vector2 = prep.size
	for width: float in [853.0, 640.0]:
		prep.size.x = width
		for frame: int in range(4):
			await process_frame
		_check(prep.continue_button.get_global_rect().end.x <= width and prep.detail.size.y <= (prep.detail.get_parent() as Control).size.y,
			"펼친 채 창의 폭이 %d이 되어도 진행 버튼과 설명이 화면 안" % width)
	prep.size = full
	_close()
	TranslationServer.set_locale(kept)


## 장착과 받기를 두 번 눌러도, 그 사이에 대신 골라진 다음 아이템까지 주지 않는다.
func _test_double_press() -> void:
	_open([WARRIOR, MAGE], 1, [loot.make_item("healing_potion"), loot.make_item("healing_potion"), loot.make_item("healing_potion")] as Array[Dictionary])
	await process_frame
	_button("Ally0").pressed.emit()
	_button("Ally0").pressed.emit()
	_check(party[0].potions.size() == 1, "연달아 누르면 하나만 받음: %d" % party[0].potions.size())
	# 화면을 막 연 프레임은 길어서 create_timer가 먼저 끝날 수 있다. 실제 시각으로 기다린다.
	var until: int = Time.get_ticks_msec() + CombatPreparation.SPEND_GUARD_MSEC + 20
	while Time.get_ticks_msec() < until:
		await process_frame
	_button("Ally0").pressed.emit()
	_check(party[0].potions.size() == 2, "잠깐 뒤에 누르면 다음 것도 받음: %d" % party[0].potions.size())


## 펼친 설명에 걸친 능력치와 스킬은 반만 남지 않고, 안 걸친 것은 그대로 보인다.
func _check_covered(context: String) -> void:
	var top: float = prep.detail_panel.global_position.y
	var cells: Array[Node] = []
	for pattern: String in ["Ability_*", "Skill?", "PotionSlot*", "Weapon?", "Armor?"]:
		cells.append_array(prep.find_children(pattern, "Button", true, false))
	var wrong: Array = cells.filter(func(cell: Control) -> bool:
		var bottom: float = cell.get_global_rect().end.y
		if cell.name.begins_with("Skill"):
			var label: Label = prep.find_child("SkillName" + cell.name.trim_prefix("Skill"), true, false) as Label
			bottom = label.global_position.y + label.get_combined_minimum_size().y
			if prep._is_hidden(label) != prep._is_hidden(cell):
				return true
		return (bottom > top) != (prep._is_hidden(cell) and cell.mouse_filter == Control.MOUSE_FILTER_IGNORE))
	_check(cells.size() >= 15 and wrong.is_empty(), "%s: 걸친 칸만 이름과 함께 통째로 감추고 눌리지 않음: %s" % [context, wrong])


func _places() -> Array:
	return [prep.run_track, prep.tabs, prep.unit_panel, prep.content.get_parent(), prep.continue_button].map(func(area: Control) -> Rect2: return area.get_global_rect())


## 강화한 뒤의 주사위와 값은 버튼에 올리거나 포커스를 두기 전에는 색이 없다(2027-01-02 피드백 8).
func _test_upgrade_preview() -> void:
	_open([WARRIOR, MAGE])
	await _press("Ability_strength")
	var choice: Control = prep.detail.find_child("Choice0", true, false) as Control
	var die: TextureRect = choice.find_children("*", "TextureRect", true, false)[0] as TextureRect
	var value: Label = choice.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return "~" in label.text)[0]
	_check(die.material == CombatPreparationDetail.GRAY and value.get_theme_color("font_color") == UiType.DIM_COLOR, "올리기 전에는 흑백")
	_button("UpgradeDie0").grab_focus()
	_check(die.material == UiType.PIXEL_ART and value.get_theme_color("font_color") == ItemComparison.BETTER_COLOR, "강화 버튼에 닿으면 색이 들어옴")
	prep.continue_button.grab_focus()
	_check(die.material == CombatPreparationDetail.GRAY, "떠나면 다시 흑백")
	_check(_is_go(_button("UpgradeDie0")), "누를 수 있는 강화 버튼은 초록 주 버튼")
	_check("눈 4~12" in _words(choice) and "절대실패" in _words(choice), "강화 뒤의 값마다 무엇인지 적음: " + _words(choice))
	_check("강화 1 사용 (보유 1)" in _words(choice), "강화에 드는 몫과 남은 수를 적음: " + _words(choice))
	await _press("SkillTab")
	await _press("Skill0")
	_check(_is_go(_button("SpendPoint")) and "포인트 1 사용 (보유 1)" in _words(prep.detail),
		"스킬 버튼도 초록이고 드는 포인트를 적음: " + _words(prep.detail))


func _is_go(button: Button) -> bool:
	return (button.get_theme_stylebox("normal") as StyleBoxTexture).texture == UiFrames.box("button_go").texture


## 아이템을 끄는 동안, 놓은 뒤, 무엇을 골라도 화면의 칸이 움직이지 않는다(2027-01-02 피드백 1).
func _test_nothing_moves() -> void:
	var kept: String = TranslationServer.get_locale()
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		_open([ARCHER, MAGE], 1, [loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 5}), loot.make_item("healing_potion")] as Array[Dictionary])
		party[0].armor = loot.make_item("trial_armor", {"defense_bonus": 1})
		prep.refresh()
		await process_frame
		await process_frame
		var places: Callable = func() -> Array: return _places() + [prep.detail_panel.get_global_rect()]
		var still: Array = places.call()
		prep.force_drag(prep.state.create_drag_payload(prep.get_instance_id(), "reward", 0), null)
		await process_frame
		await process_frame
		_check(not prep.hint_label.text.is_empty() and places.call() == still, "%s: 끄는 동안 그대로: %s %s" % [locale, still, places.call()])
		root.gui_cancel_drag()
		await process_frame
		_check(prep.hint_label.text.is_empty() and places.call() == still, "%s: 놓은 뒤에도 그대로" % locale)
		for node_name: String in ["Item0", "Item1", "Weapon0", "Armor0", "Ability_agility"]:
			await _press(node_name)
			_check(places.call() == still, "%s: %s을 골라도 그대로" % [locale, node_name])
	TranslationServer.set_locale(kept)


## 한국어와 영어 모두 어느 능력치나 스킬을 골라도 화면이 밀리지 않고 버튼이 다 보인다.
func _test_layout() -> void:
	var kept: String = TranslationServer.get_locale()
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for kind: CombatUnit.Kind in [WARRIOR, ARCHER, MAGE]:
			_open([kind, MAGE], 8)
			party[0].growth.earn(20)
			# 값이 가장 많은 d12에서 강화가 남아 있을 때가 가장 길다.
			for ability: int in range(CombatUnit.ABILITY_IDS.size()):
				while party[0].get_ability_sides(ability) < 12:
					party[0].upgrade_die(ability)
			prep.refresh()
			await process_frame
			var slot: Rect2 = prep.detail_slot.get_global_rect()
			var screen: Rect2 = Rect2(Vector2.ZERO, prep.get_viewport_rect().size)
			for id: String in CombatUnit.ABILITY_IDS:
				await _press("Ability_" + id)
				_check_fits("%s %d %s" % [locale, kind, id], screen)
				_check(party[0].growth.die_upgrades > 0 and prep.detail_panel.get_global_rect() == slot and not prep._is_hidden(_button("Ability_" + id)),
					"%s %d %s: d12의 값도 제자리에 다 들고 능력치 칸이 보임: %s" % [locale, kind, id, prep.detail_panel.get_global_rect()])
			await _press("SkillTab")
			for index: int in range(party[0].growth.tree().skills.size()):
				await _press("Skill%d" % index)
				_check_fits("%s %d %s" % [locale, kind, party[0].growth.tree().skills[index]], screen)
				var label: Label = prep.find_child("SkillName%d" % index, true, false) as Label
				var tree: ScrollContainer = prep.content.get_parent() as ScrollContainer
				_check(tree.get_global_rect().encloses(Rect2(label.global_position, Vector2(label.size.x, label.get_combined_minimum_size().y))), "%s: 스킬 트리가 이름까지 스크롤 없이 다 보임: %s %s" % [locale,
					tree.get_global_rect(), [label.global_position, label.get_combined_minimum_size()]])
				_check(not HoverTooltip.is_trimmed(label), "%s: 스킬 이름이 잘리지 않음: %s" % [locale, label.text])
	_close()
	TranslationServer.set_locale(kept)


func _check_fits(context: String, screen: Rect2) -> void:
	for area: Control in [prep.tabs, prep.unit_panel, prep.detail_panel, prep.continue_button]:
		_check(screen.encloses(area.get_global_rect()), "%s: 화면 안: %s %s" % [context, area.name, area.get_global_rect()])
	var scroll: Rect2 = (prep.detail.get_parent() as Control).get_global_rect()
	for button: Node in prep.detail.find_children("*", "Button", true, false):
		_check(scroll.encloses((button as Control).get_global_rect()), "%s: 스크롤하지 않아도 버튼이 다 보임: %s %s" % [context, button.name, (button as Control).get_global_rect()])
