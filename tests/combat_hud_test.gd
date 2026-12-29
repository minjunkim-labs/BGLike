extends "res://tests/combat_hud_base.gd"
## 유닛 정보·스킬 칸·설명·기록·결과 창처럼 HUD 칸에 보이는 것을 검사한다.

## 남은 동작이 없을 때 턴 종료 버튼의 황동색 면(#980).
const PROMPT_FACE: Color = Color("533d29")


func _run_tests() -> void:
	_test_skill_icons()
	_test_ability_icons()
	_test_cost_marks()
	await _open_battle()
	_check("이니셔티브" not in hud.message_label.text, "전투 시작 로그에 이니셔티브 계산식 없음")
	_test_warrior()
	await _test_ability_panel_tooltips()
	await _test_action_tooltip_lazy()
	await _test_cost_slot_and_face()
	await _test_spell_slot_tooltip()
	_test_passive_slot_and_number_colors()
	await _test_resources()
	_test_archer_and_enemy()
	_test_reflex_dialog()
	_test_reaction_closed_by_direct_resolve()
	_return_to_opening()
	await _test_log_and_status()
	await _test_hit_sound_mix()
	await _test_layout()
	await _test_guidance()
	await _test_unit_panel_status_hover()
	_test_high_ground_guidance()
	_test_water_guidance()
	_reset_units()
	actions.dice = CombatDice.new()
	await _test_results()
	await _test_tree_burn_ui()
	await _close_battle()
	await _test_overload_and_water_guidance()


## 앞 검사가 적 턴에서 끝났으므로 처음 배치와 아군 턴으로 되돌린다. 궁수는 유유자적을 입고 이어 간다.
func _return_to_opening() -> void:
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	units[2].cell = Vector2i(4, 8)
	units[3].cell = Vector2i(7, 9)
	_dress_archer()
	_reset_units()
	battle.call("_update_turn_ui")


## 보이는 버튼이 차지하는 줄 수. 넘쳐 접힌 줄은 2 이상이다(#500 2안).
func _button_lines(panel: Control) -> int:
	var ys: Array[float] = []
	for button: Control in panel.get_child(0).get_child(1).get_children():
		if button.visible and button.global_position.y not in ys:
			ys.append(button.global_position.y)
	return ys.size()


## 비용 기호 묶음에 든 기호 글자를 잇는다.
func _cost_text(marks: Control) -> String:
	var text: String = ""
	for mark: Node in marks.get_children():
		text += (mark as Label).text
	return text


## 고정 28×28 스킬 칸(#910)은 이름표의 자원 말고 더 쓰는 비용만 오른쪽 아래에 표시하고, 단축키와 남은 횟수는 도트 숫자다.
func _test_cost_slot_and_face() -> void:
	print("TST _test_cost_slot_and_face %d" % Time.get_ticks_msec())
	var buttons: Dictionary = hud.get("_actions")
	var badges: Dictionary = hud.get("_badges")
	var costs: Dictionary = hud.get("_costs")
	var hotkeys: Dictionary = hud.get("_hotkeys")
	await process_frame
	await process_frame
	for action: String in ["attack", "cross_slash", "battle_cry", "steel_charge", "holy_veil", "opportunity", "counter"]:
		var button: Button = buttons[action]
		var marks: Control = costs[action]
		var slot: Rect2 = button.get_global_rect()
		var expected: Array[int] = CombatActionRules.cost_marks(action)
		expected.erase(CombatActionRules.resource_of(action))
		_check(marks.get_child_count() == expected.size() and marks.visible == not expected.is_empty(),
			"칸 안 비용 기호는 이름표의 자원 말고 더 쓰는 자원만: " + action)
		for index: int in range(mini(marks.get_child_count(), expected.size())):
			_check((marks.get_child(index) as Label).get_theme_color("font_color") == CombatTurnHud.RESOURCE_COLORS[expected[index]],
				"비용 기호 %d는 제 자원 색: %s" % [index, action])
		if marks.visible:
			var box: Rect2 = marks.get_global_rect()
			_check(box.end.x <= slot.end.x and box.end.y <= slot.end.y,
				"더 쓰는 비용 기호는 칸 오른쪽 아래에 표시: %s box=%s slot=%s" % [action, box, slot])
		var badge: Label = badges[action]
		if badge.visible and marks.visible:
			_check(not badge.get_global_rect().intersects(marks.get_global_rect()),
				"횟수 배지와 복합 비용 기호는 겹치지 않음: " + action)
	_check(_cost_text(costs["cross_slash"]) == "▲", "십자 베기는 「행동」 이름표 아래에서 보조 행동 ▲만 더 표시")
	# 단축키와 남은 횟수는 같은 도트 숫자 글꼴이지만 색과 모양(× 표시)이 다르다. 반응 칸에는 단축키가 없다.
	var attack_hotkey: Label = hotkeys["attack"] as Label
	var cry_badge: Label = badges["battle_cry"] as Label
	_check(attack_hotkey.visible and attack_hotkey.text == "1" and cry_badge.visible and cry_badge.text == "×1",
		"단축키는 숫자만, 남은 횟수는 ×와 숫자: %s / %s" % [attack_hotkey.text, cry_badge.text])
	_check(attack_hotkey.get_theme_font("font") == CombatTurnHud.SLOT_DIGITS and cry_badge.get_theme_font("font") == CombatTurnHud.SLOT_DIGITS
		and attack_hotkey.get_theme_color("font_color") != cry_badge.get_theme_color("font_color"),
		"단축키와 남은 횟수는 색이 다른 도트 숫자")
	_check((buttons["battle_cry"] as Button).get_global_rect().encloses(cry_badge.get_global_rect())
		and not cry_badge.get_global_rect().intersects((hotkeys["battle_cry"] as Label).get_global_rect()),
		"남은 횟수는 칸 안에 있고 단축키와 겹치지 않음")
	_check(not (hotkeys["opportunity"] as Label).visible and not (hotkeys["counter"] as Label).visible,
		"반응 칸에는 숫자 단축키 배지 없음")
	var active_face: Color = Color("1f2530")
	var idle_face: Color = Color("1b1e26")
	_check(FramePixels.face((buttons["attack"] as Button).get_theme_stylebox("normal")) == active_face
		and FramePixels.face((buttons["potion"] as Button).get_theme_stylebox("normal")) == idle_face,
		"아군 턴: 쓸 수 있는 칸은 활성 면, 쓸 수 없는 칸은 비활성 면")
	# 이동 한 칸마다 다시 칠한다. 같은 상태면 면을 새로 만들어 바꾸지 않는다(#836 끊김).
	hud.refresh_actions(actions, "attack", units[0])
	var attack_face: StyleBox = (buttons["attack"] as Button).get_theme_stylebox("normal")
	var attack_focus: StyleBox = (buttons["attack"] as Button).get_theme_stylebox("focus")
	hud.refresh_actions(actions, "attack", units[0])
	_check((buttons["attack"] as Button).get_theme_stylebox("normal") == attack_face
		and (buttons["attack"] as Button).get_theme_stylebox("focus") == attack_focus
		and FramePixels.face(attack_focus).a == 0.0 and FramePixels.face(attack_face).a == 1.0,
		"같은 상태로 다시 칠하면 스킬 칸 면을 그대로 둔다")
	var first_portrait: Button = (hud.get("_portraits") as Dictionary).values()[0]
	hud.refresh(turns, true)
	var portrait_face: StyleBox = first_portrait.get_theme_stylebox("normal")
	var end_face: StyleBox = hud.end_button.get_theme_stylebox("normal")
	hud.refresh(turns, true)
	_check(first_portrait.get_theme_stylebox("normal") == portrait_face
		and hud.end_button.get_theme_stylebox("normal") == end_face,
		"같은 상태로 다시 칠하면 초상·턴 종료 면을 그대로 둔다")
	# 숨은 물약 칸만 보면 보이는 비활성 칸의 면을 놓친다. 보조 행동을 다 쓴 상태로 보이는 칸을 본다.
	var bonus_left: int = units[0].bonus_action_left
	units[0].bonus_action_left = 0
	hud.refresh_actions(actions, "attack", units[0])
	var visible_disabled: int = 0
	for action: String in buttons:
		var slot_button: Button = buttons[action]
		if slot_button.visible and slot_button.disabled:
			visible_disabled += 1
			_check(FramePixels.face(slot_button.get_theme_stylebox("normal")) == idle_face,
				"아군 턴: 보이는 비활성 칸은 어두운 면: " + action)
	_check(visible_disabled > 0, "보조 행동을 다 쓰면 보이는 비활성 칸이 있다")
	units[0].bonus_action_left = bonus_left
	hud.refresh_actions(actions, "attack", units[0])
	for action: String in buttons:
		_check((buttons[action] as Button).get_theme_color("icon_disabled_color").a == 1.0,
			"비활성 아이콘 색은 불투명: " + action)
	var ally_turn_unit: CombatUnit = turns.current_unit
	turns.current_unit = units[2]
	hud.refresh_actions(actions, "attack", units[0])
	for action: String in buttons:
		var face: StyleBox = (buttons[action] as Button).get_theme_stylebox("normal")
		if (buttons[action] as Button).visible:
			_check(FramePixels.face(face) == idle_face, "적 턴에는 모든 스킬 칸이 어두운 면: " + action)
	turns.current_unit = ally_turn_unit
	hud.refresh_actions(actions, "attack", units[0])
	await process_frame


## 비용 기호 목록은 묶음의 자원에 복합 비용의 보조 행동만 더한다. 이동력은 기호가 없다(#517).
func _test_cost_marks() -> void:
	print("TST _test_cost_marks %d" % Time.get_ticks_msec())
	_check(CombatActionRules.cost_marks("attack") == [0] and CombatActionRules.cost_marks("cross_slash") == [0, 1]
		and CombatActionRules.cost_marks("steel_charge") == [1] and CombatActionRules.cost_marks("opportunity") == [2]
		and CombatActionRules.cost_marks("reflex") == [2], "비용 기호 목록: 복합 비용은 보조 행동을 더하고 이동력은 기호 없음")


## 윤곽 안쪽 칠, 검 계열의 모양, 공격과 장비 검의 같음을 원본 픽셀로 본다(#517).
func _test_skill_icon_pixels() -> void:
	print("TST _test_skill_icon_pixels %d" % Time.get_ticks_msec())
	var masks: Dictionary[String, Array] = {}
	for action: String in CombatActionRules.NAMES.keys() + ["attack_bow"]:
		var icon: Texture2D = CombatActionRules.icon_of(action)
		if icon == null:
			continue
		var image: Image = icon.get_image()
		var mask: Array[bool] = []
		var fill: int = 0
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				mask.append(pixel.a > 0.5)
				if pixel.a > 0.5 and pixel.to_html(false) != "090b0e":
					fill += 1
		masks[action] = mask
		_check(float(fill) / (image.get_width() * image.get_height()) >= 0.10,
			"스킬 아이콘 윤곽 안쪽 칠이 원본의 10%% 이상: %s %.3f" % [action, float(fill) / (image.get_width() * image.get_height())])
	var sword_image: Image = (load("res://scenes/combat/art/icons/items/sword.png") as Texture2D).get_image()
	_check(CombatActionRules.icon_of("attack").get_image().get_data() == sword_image.get_data(), "공격 아이콘은 장비 검과 같은 그림")
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var warrior: CombatUnit = CombatUnit.new()
	_check(CombatActionRules.icon_of("attack", archer).resource_path.ends_with("/skills/attack_bow.png")
		and CombatActionRules.icon_of("attack", warrior) == CombatActionRules.icon_of("attack"),
		"활을 쓰는 궁수의 기본 공격은 활 그림, 전사는 검 그림")
	archer.free()
	warrior.free()
	_check(_mask_overlap(masks["attack_bow"], masks["bow_bash"]) <= 0.5, "활 공격과 활 후려치기의 실루엣이 갈림")
	var swords: Array[String] = ["attack", "cross_slash", "opportunity", "counter"]
	for first: int in range(swords.size()):
		for second: int in range(first + 1, swords.size()):
			var overlap: float = _mask_overlap(masks[swords[first]], masks[swords[second]])
			_check(overlap <= 0.5, "검 계열 실루엣이 갈림(마스크 IoU 0.5 이하): %s·%s %.2f" % [
				swords[first], swords[second], overlap])


func _mask_overlap(first: Array, second: Array) -> float:
	var both: int = 0
	var either: int = 0
	for index: int in range(first.size()):
		both += int(first[index] and second[index])
		either += int(first[index] or second[index])
	return float(both) / either


func _test_skill_icons() -> void:
	print("TST _test_skill_icons %d" % Time.get_ticks_msec())
	# 새 아군 동작을 NAMES에 추가하면 아이콘도 함께 요구한다.
	for action: String in CombatActionRules.NAMES:
		var icon: Texture2D = CombatActionRules.icon_of(action)
		if action in ["spawn", "pull", "spin", "disengage"]:
			_check(icon == null, "적 전용 스킬은 아이콘 범위 밖: " + action)
		else:
			_check(icon != null and icon.get_size() == Vector2(48, 48), "#362 스킬 아이콘 48px 원본: " + action)
	_test_skill_icon_pixels()
	var oil_icon: Texture2D = CombatActionRules.icon_of("oil_throw")
	_check(oil_icon != null and oil_icon.resource_path.ends_with("/skills/oil_throw.png")
		and oil_icon != CombatActionRules.icon_of("potion"), "기름병 던지기는 물약을 빌리지 않고 전용 아이콘을 쓴다(#560)")


## 패시브 아이콘(#517): 32px 원본이 16 논리px로 칸에 보이고 칸 크기·이름·설명은 그대로다.
func _test_passive_icons(passives: Dictionary) -> void:
	print("TST _test_passive_icons %d" % Time.get_ticks_msec())
	for passive: String in CombatActionRules.PASSIVES:
		var icon: Texture2D = CombatActionRules.passive_icon_of(passive)
		_check(icon != null and icon.get_size() == Vector2(32, 32)
			and icon.resource_path == "res://scenes/combat/art/icons/passives/%s.png" % passive,
			"패시브 아이콘 32×32 원본: " + passive)
		var button: Button = passives[passive]
		_check(button.icon == icon and button.text.is_empty()
			and button.get_theme_constant("icon_max_width") == CombatActionRules.PASSIVE_ICON_SIZE
			and button.get_theme_color("icon_disabled_color") == Color.WHITE
			and button.material == preload("res://scenes/combat/art/pixel_art.tres"),
			"패시브 칸은 첫 글자 대신 16 논리px 아이콘과 도트 셰이더: " + passive)
		_check(button.accessibility_name == CombatActionRules.PASSIVE_NAMES[passive]
			and button.tooltip_text == CombatActionRules.PASSIVE_NAMES[passive] + "\n" + CombatActionRules.PASSIVE_EFFECTS[passive],
			"패시브 칸 이름·설명 그대로: " + passive)
		if button.visible:
			# 숨은 칸은 갱신 때 건너뛰므로 스타일은 보이는 칸만 본다.
			for state: String in ["normal", "hover", "pressed", "disabled"]:
				var style: StyleBoxTexture = button.get_theme_stylebox(state) as StyleBoxTexture
				_check(style != null and style.content_margin_left == 2 and style.content_margin_right == 2,
					"패시브 칸 좌우 여백 2: %s %s" % [passive, state])
			_check(button.size == Vector2(CombatTurnHud.SLOT_SIZE, CombatTurnHud.SLOT_SIZE),
				"#910 패시브 칸 크기 28×28 고정: %s %s" % [passive, button.size])


## 이름표는 보이는 자원 그룹마다 하나이고, 제 그룹 위에 서며, 독 밖으로 나가거나 서로 겹치지 않는다.
func _check_dock_tabs(label: String, dock_rect: Rect2) -> void:
	var header: CombatTurnHud.DockGroupHeader = hud.get("_dock_header")
	var rects: Dictionary[int, Rect2] = header.tab_rects()
	var boxes: Array = hud.get("_containers")
	var end: float = 0.0
	for index: int in rects:
		var rect: Rect2 = rects[index]
		_check(rect.position.x >= end and rect.end.x <= dock_rect.size.x, "%s: 이름표 %d는 독 안에서 겹치지 않음 %s" % [label, index, rect])
		end = rect.end.x
		if index >= 0:
			var box: Rect2 = (boxes[index] as Control).get_global_rect()
			_check(rect.position.x + header.global_position.x < box.end.x and rect.end.x + header.global_position.x > box.position.x,
				"%s: 이름표 %d는 제 그룹 위에 있음" % [label, index])
	for index: int in range(boxes.size()):
		_check(rects.has(index) == (boxes[index] as Control).visible, "%s: 보이는 그룹만 이름표를 가짐 %d" % [label, index])


func _test_spell_slot_tooltip() -> void:
	print("TST _test_spell_slot_tooltip %d" % Time.get_ticks_msec())
	var actor: CombatUnit = units[0]
	var original_kind := actor.kind
	var original_slots: int = actor.spell_slots
	actor.kind = CombatUnit.Kind.MAGE
	actor.spell_slots = 2
	hud.refresh_actions(actions, "keystone", actor)
	var tip: String = hud.spell_slot_label.tooltip_text
	_check(hud.spell_slot_label.visible and "마법 슬롯 2/3" in tip
		and "개미지옥" in tip and "바위 썰매" in tip,
		"마법 슬롯 호버에 남은 칸과 슬롯을 쓰는 두 스킬 표시: " + tip)
	var badges: Dictionary = hud.get("_badges")
	var costs: Dictionary = hud.get("_costs")
	_check(not (badges["antlion"] as Label).visible and _cost_text(costs["antlion"]) == "★",
		"마법 슬롯 스킬은 ★만 표시하고 별과 같은 남은 횟수는 되풀이하지 않음")
	await process_frame
	await process_frame
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		hud.refresh_actions(actions, "keystone", actor)
		await process_frame
		await process_frame
		_check_dock_tabs("마법사 " + language, (hud.get_node("Skills") as Control).get_global_rect())
		var header: CombatTurnHud.DockGroupHeader = hud.get("_dock_header")
		var action_box: Control = (hud.get("_containers") as Array)[0]
		_check(header.tab_rects()[0].position.x == action_box.global_position.x - header.global_position.x - 1.0,
			"마법사 %s: 패시브와 마법 이름표가 넓어도 행동 이름표는 제 칸의 왼쪽에 맞음 %s" % [language, header.tab_rects()])
	TranslationServer.set_locale("ko")
	hud.refresh_actions(actions, "keystone", actor)
	actor.kind = original_kind
	actor.spell_slots = original_slots
	hud.refresh_actions(actions, "attack", actor)


## 패시브 칸(#457): 전사에만 보이고 팔랑크스는 인접 아군이 있을 때만 켜진다. 수치 색은 가감 부호만 칠한다.
func _test_passive_slot_and_number_colors() -> void:
	print("TST _test_passive_slot_and_number_colors %d" % Time.get_ticks_msec())
	var passives: Dictionary = hud.get("_passives")
	var dots: Dictionary = hud.get("_passive_dots")
	hud.refresh_actions(actions, "attack", units[0])
	_check((passives["phalanx"] as Button).visible and (passives["brawn"] as Button).visible,
		"패시브 칸: 전사 선택 시 팔랑크스·괴력의 사내 칸")
	_check((dots["phalanx"] as Label).visible == (actions.grid.phalanx_bonus(units[0]) > 0),
		"패시브 칸: 팔랑크스 강조 점은 실제 적용 중에만")
	# 인접 아군이 없으면 팔랑크스 강조가 꺼진다. 검사 뒤 궁수 위치를 되돌린다.
	var archer_cell: Vector2i = units[1].cell
	units[1].cell = Vector2i(9, 1)
	hud.refresh_actions(actions, "attack", units[0])
	_check(actions.grid.phalanx_bonus(units[0]) == 0 and not (dots["phalanx"] as Label).visible,
		"패시브 칸: 인접 아군이 없으면 팔랑크스 강조 꺼짐")
	units[1].cell = archer_cell
	hud.refresh_actions(actions, "attack", units[0])
	_check(not (dots["brawn"] as Label).visible, "패시브 칸: 괴력의 사내는 상시 강조 없음")
	_check(not CombatActionRules.belongs_to(units[1], "phalanx") and not CombatActionRules.belongs_to(units[1], "brawn"),
		"패시브 칸: 궁수에게는 전사 패시브가 없음")
	_check(not (passives["moving_shot"] as Button).visible, "패시브 칸: 전사에게는 무빙샷 칸이 없음")
	_test_passive_icons(passives)
	var colored: String = CombatActionRules.colorize("힘 d20+2 · 공격 -1 · AC +0 · 공격 +3 · HP 5")
	_check(colored.contains("[color=#70c76d]+2[/color]") and colored.contains("[color=#ff8a80]-1[/color]")
		and colored.contains("[color=#70c76d]+3[/color]") and not colored.contains("+0[/color]")
		and colored.contains("AC +0"), "수치 색: 가감 부호만 칠하고 +0은 칠하지 않음: " + colored)
	_check(CombatActionRules.colorize("HP 5 / 9") == "HP 5 / 9", "수치 색: 가감이 없는 줄은 그대로")
	# 방어막 바(#457): HP 뒤에 이어 그리고, 합이 최대 HP를 넘으면 합에 맞춘다. 검사 뒤 값을 되돌린다.
	var unit: CombatUnit = units[0]
	var saved_hp: int = unit.hit_points
	var saved_shield: int = unit.shield_points
	var max_hp: int = unit.get_max_hit_points()
	unit.hit_points = max_hp
	unit.shield_points = 0
	_check(unit.get_bar_fractions().is_equal_approx(Vector2(1, 0)), "방어막 바: 방어막이 없으면 HP만")
	unit.hit_points = max_hp - 4
	unit.shield_points = 2
	_check(unit.get_bar_fractions().is_equal_approx(Vector2(float(max_hp - 4) / max_hp, 2.0 / max_hp)),
		"방어막 바: 합이 최대 HP 이하면 최대 HP 기준")
	unit.hit_points = max_hp
	unit.shield_points = max_hp
	_check(unit.get_bar_fractions().is_equal_approx(Vector2(0.5, 0.5)), "방어막 바: 합이 넘으면 합 기준")
	unit.shield_points = 0
	_check(unit.get_bar_fractions().y == 0.0, "방어막 바: 방어막이 다 닳으면 사라짐")
	unit.hit_points = saved_hp
	unit.shield_points = saved_shield


func _test_ability_icons() -> void:
	print("TST _test_ability_icons %d" % Time.get_ticks_msec())
	const OUTLINE: Color = Color("090b0e")
	var expected_colors: Array[Color] = [
		Color("be5a64"), Color("8f8d42"), Color("e5a952"),
		Color("6fb0a8"), Color("7270c8"), Color("9a72aa"),
	]
	for index: int in range(CombatUnit.ABILITY_IDS.size()):
		var ability: CombatUnit.Ability = index as CombatUnit.Ability
		var color: Color = CombatUnit.ability_color(ability)
		_check(color == expected_colors[index], "능력치 대표 색 일치: %s" % CombatUnit.ABILITY_IDS[index])
		var texture: Texture2D = CombatUnit.ability_icon(ability)
		_check(texture != null and texture.get_size() == Vector2(48, 48),
			"능력치 아이콘은 48×48 원본이다: %s" % CombatUnit.ABILITY_IDS[index])
		var image: Image = texture.get_image()
		var filled: int = 0
		var has_rep_color: bool = false
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.5 and not pixel.is_equal_approx(OUTLINE):
					filled += 1
					if pixel.is_equal_approx(color):
						has_rep_color = true
		_check(float(filled) / float(48 * 48) >= 0.15 and has_rep_color,
			"능력치 아이콘 칠 비율(15%% 이상)과 대표 색 포함: %s (filled=%d)" % [CombatUnit.ABILITY_IDS[index], filled])


func _test_ability_panel_tooltips() -> void:
	print("TST _test_ability_panel_tooltips %d" % Time.get_ticks_msec())
	hud.set_stats_expanded(true)
	var slots: Array = hud.get("_ability_slots")
	var saved_weapon: Dictionary = units[0].weapon
	units[0].weapon = {"stats": {"strength_modifier": 2}}
	hud.show_unit(units[0])
	await process_frame
	var str_slot: CombatTurnHud.AbilitySlot = slots[CombatUnit.Ability.STRENGTH] as CombatTurnHud.AbilitySlot
	_check(str_slot.die_label.get_parsed_text() == "힘 d20+2"
		and str_slot.die_label.text.contains("[color=#70c76d]+2[/color]")
		and str_slot.tooltip_text == "힘 · d20+2\n공격: 명중과 피해\n스킬: 밀치기\n내성: 만능팔, 개미지옥\n거리: 기름병 던지기",
		"장비 가감이 있는 능력치 칸은 [아이콘] 힘 d20+2(초록)과 호버 '힘 · d20+2'를 표시한다: " + str_slot.tooltip_text)
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	str_slot.grab_focus()
	tooltip.call("_update")
	_check(tooltip.visible and tooltip.shown_text().begins_with("힘 · d20+2")
		and hud.get_viewport_rect().encloses(tooltip.get_global_rect()),
		"능력치 칸 포커스 시 화면 안에 능력치 이름 호버 설명을 띄운다")
	str_slot.release_focus()
	tooltip.hide()
	units[0].pawned_finesse_face = 3
	hud.show_unit(units[0])
	var finesse_slot: CombatTurnHud.AbilitySlot = slots[CombatUnit.Ability.FINESSE] as CombatTurnHud.AbilitySlot
	_check(finesse_slot.die_label.get_parsed_text().ends_with(" ✕3") and finesse_slot.tooltip_text.ends_with("\n맡긴 면 3: 나오면 절대실패")
		and "✕" not in str_slot.die_label.get_parsed_text(), "맡긴 면(#1167)은 솜씨 칸에만 ✕와 눈으로 표시한다: " + finesse_slot.tooltip_text)
	units[0].pawned_finesse_face = 0
	hud.show_unit(units[0])
	var unit_panel: Control = hud.get_node("UnitDetails/UnitPanel") as Control
	var combat_log: Control = hud.get_node("CombatLog") as Control
	_check(not unit_panel.get_global_rect().intersects(combat_log.get_global_rect())
		and unit_panel.size.x <= 204.0,
		"능력치 아이콘 적용 뒤에도 유닛 패널 폭(204 이하)과 로그 비겹침을 유지한다: size=%s" % unit_panel.size)
	units[0].weapon = saved_weapon
	# 내용 폭이 달라져도 왼쪽 끝은 그대로이다. 영어처럼 긴 언어는 넘친 만큼만 왼쪽으로 밀려 오른쪽 여백을 지킨다.
	var details: Control = hud.get_node("UnitDetails") as Control
	var edges: Array[Vector2] = []
	for unit: CombatUnit in units + units:
		hud.show_unit(unit)
		edges.append(Vector2(details.position.x, details.position.x + details.size.x))
	_check(edges.all(func(edge: Vector2) -> bool: return (edge.x == hud.size.x - CombatTurnHud.DETAILS_LEFT
			and edge.y <= hud.size.x - CombatTurnHud.DETAILS_MARGIN)),
		"유닛을 바꿔도 정보 패널의 왼쪽 끝이 움직이지 않고 화면 여백 안에 있음: %s" % [edges])
	var locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var right_edges: Array[float] = []
	for unit: CombatUnit in units:
		hud.show_unit(unit)
		right_edges.append(details.position.x + details.size.x)
	_check("Intelligence" in slots[3].die_label.get_parsed_text() and right_edges.max() <= hud.size.x - CombatTurnHud.DETAILS_MARGIN,
		"영어 정보 패널도 화면 오른쪽 여백을 넘지 않음: %s" % [right_edges])
	var enemy_turn: bool = hud.get("_current_enemy_turn")
	var round_before: int = hud.get("_current_round")
	hud.set("_current_round", 28)
	hud.set("_current_enemy_turn", false)
	hud.call("_refresh_run_track")
	var ally_badge: Rect2 = hud.top_left_badge.get_global_rect()
	_check(hud.end_button.text == "End Turn" and not hud.speed_hint.visible, "아군 턴의 버튼은 턴 종료이고 빨리 보기 안내는 숨김")
	await process_frame
	var ally_button: Rect2 = hud.end_button.get_global_rect()
	hud.set("_current_enemy_turn", true)
	hud.call("_refresh_run_track")
	await process_frame
	_check(hud.end_button.text == "Enemy Turn" and hud.end_button.get_global_rect() == ally_button
		and hud.get_viewport_rect().encloses(ally_button),
		"적 턴에는 턴 종료 버튼이 누구의 턴인지 글로 알림: %s" % hud.end_button.get_global_rect())
	_check(hud.top_left_badge.get_global_rect() == ally_badge, "적 턴에도 왼쪽 위 칸의 크기가 그대로라 머리 위 상태를 더 가리지 않음")
	_check(hud.speed_hint.visible and hud.speed_hint.get_global_rect().end.x == hud.end_button.get_global_rect().end.x
		and not hud.speed_hint.get_global_rect().intersects(hud.end_button.get_global_rect())
		and not hud.speed_hint.get_global_rect().intersects((hud.get_node("Skills") as Control).get_global_rect()),
		"빨리 보기 안내는 턴 종료 버튼 위 빈자리에 있음: %s" % hud.speed_hint.get_global_rect())
	_check(hud.speed_hint.visible and hud.speed_hint.text == "[Space] Faster"
		and hud.top_left_badge.get_global_rect().end.x <= (hud.get_node("OrderScroll") as Control).get_global_rect().position.x,
		"영어 적 턴의 왼쪽 위 칸도 턴 순서 띠와 겹치지 않음: %s" % hud.top_left_badge.get_global_rect())
	hud.set("_current_enemy_turn", enemy_turn)
	hud.set("_current_round", round_before)
	TranslationServer.set_locale(locale)
	hud.call("_refresh_run_track")
	hud.show_unit(units[0])
	hud.set_stats_expanded(false)
	await process_frame


func _track_states(track: CombatRunTrack) -> Array:
	return track.cells().map(func(cell: CombatRunTrack.StageCell) -> int: return cell.state)


func _test_warrior() -> void:
	print("TST _test_warrior %d" % Time.get_ticks_msec())
	var buttons: Dictionary = hud.get("_actions")
	var badges: Dictionary = hud.get("_badges")
	var costs: Dictionary = hud.get("_costs")
	var titles: Array = hud.get("_titles")
	_check(hud.unit_label.text == "아군 전사" and "HP 11/11" in hud.vitals_label.text
		and "AC 6" in hud.vitals_label.text and "팔랑크스 AC +1" in hud.status_text()
		and "3/3" in hud.vitals_label.text and "이동" not in hud.resource_label.get_parsed_text()
		and not hud.actor_label.visible,
		"현재 유닛 정보: HP·AC(민첩 d8 표준값 5 + 주사위 레벨 0 + 장비 민첩 가감 0 + 팔랑크스 1) 표시, 남은 이동 제거")
	_check(hud.health_bar.value == 11, "현재 유닛 HP 바")
	_check_ability_slots(["d20", "d8", "d6", "d4", "d8", "d12"], "현재 전사의 능력치 주사위 표시")
	_check("자연" not in hud.resource_label.get_parsed_text() and "정신" not in hud.resource_label.get_parsed_text(),
		"폐지한 능력치는 유닛 정보에서 제거")
	var warrior_actions: Array[String] = ["attack", "sweep", "cross_slash", "battle_cry", "holy_veil", "steel_charge",
		"shove", "opportunity", "counter"]
	for action: String in warrior_actions:
		_check((buttons[action] as Button).is_visible_in_tree(), "전사 동작 표시: " + action)
	_check(not (buttons["potion"] as Button).is_visible_in_tree() and not (buttons["oil_bottle"] as Button).is_visible_in_tree(),
		"물약 칸이 빈 전사에게 물약류 버튼은 숨김(#576)")
	for action: String in ["aegisal", "bow_bash", "disengage"]:
		_check(not (buttons[action] as Button).visible, "궁수·몬스터 동작 숨김: " + action)
	_check(not buttons.has("mark") and not buttons.has("shock"), "옛 궁수 스킬 버튼 없음(#528)")
	_check(not (buttons["second_wind"] as Button).visible, "아군 전사는 몬스터 전용 숨 고르기 숨김")
	_check(not hud.is_stats_expanded() and hud.stats_toggle_button.text == "능력치 ▾"
		and hud.unit_portrait.texture != null and "3/3" in hud.vitals_label.get_parsed_text(),
		"#910: 유닛 카드는 기본 접힘(초상·이름·HP·AC·이동·능력치 ▾)")
	const CELL := CombatRunTrack.StageCell.State
	_check(hud.round_state_label.text == "1라운드" and (hud.run_track.get_node("ActName") as Label).text == "1막"
		and _track_states(hud.run_track) == [CELL.NOW, CELL.AHEAD, CELL.AHEAD],
		"왼쪽 위는 막 이름, 스테이지 칸 셋, 라운드: %s" % [_track_states(hud.run_track)])
	_check(not hud.gold_badge.visible, "골드가 0이면 전투에 숫자를 보이지 않음(#1165)")
	hud.show_gold(180)
	var gold_rect: Rect2 = hud.gold_badge.get_global_rect()
	_check(hud.gold_badge.visible and hud.gold_amount.number.text == "180" and gold_rect in hud.panel_rects()
		and hud.is_over_panel(gold_rect.get_center())
		and gold_rect.position.y >= hud.top_left_badge.get_global_rect().end.y
		and gold_rect.position.y <= hud.top_left_badge.get_global_rect().end.y + 4.0,
		"가진 골드는 왼쪽 위 칸 바로 아래에 겹치지 않고 보임: %s" % gold_rect)
	var tip: HoverTooltip = hud.get("_tooltip")
	var tip_at: Vector2 = tip.place.call(hud.gold_amount, Vector2(100, 30))
	_check(tip_at.x == gold_rect.position.x and tip_at.y >= gold_rect.end.y and tip_at.y <= gold_rect.end.y + 8.0,
		"골드 설명은 골드 바로 아래에 뜸: %s" % tip_at)
	hud.show_gold(0)
	_check(not hud.gold_badge.visible and gold_rect not in hud.panel_rects(), "골드를 다 쓰면 다시 숨김")
	hud.show_outcome(true)
	_check(hud.round_state_label.text == "승리" and _track_states(hud.run_track) == [CELL.CLEARED, CELL.NOW, CELL.AHEAD],
		"이기면 이번 칸이 체크로 바뀜: %s" % [_track_states(hud.run_track)])
	hud.show_outcome(false)
	_check(hud.round_state_label.text == "패배" and _track_states(hud.run_track) == [CELL.NOW, CELL.AHEAD, CELL.AHEAD],
		"지면 이번 칸이 그대로임: %s" % [_track_states(hud.run_track)])
	hud.call("_refresh_run_track")
	hud.stats_toggle_button.pressed.emit()
	_check(hud.is_stats_expanded() and hud.stats_details_box.visible and hud.stats_toggle_button.text == "능력치 ▴",
		"#910: 능력치 ▾ 클릭 시 6종 능력치·공격·사거리·상태 블록 펼침")
	hud.stats_toggle_button.pressed.emit()
	_check(not hud.is_stats_expanded() and not hud.stats_details_box.visible and hud.stats_toggle_button.text == "능력치 ▾",
		"#910: 능력치 ▴ 재클릭 시 접힘")
	for action: String in warrior_actions:
		var button: Button = buttons[action]
		_check(button.size == Vector2(CombatTurnHud.SLOT_SIZE, CombatTurnHud.SLOT_SIZE), "#910 스킬 버튼 고정 28×28: " + action)
		_check(button.get_theme_constant("icon_max_width") == 24, "#362 스킬 그림 24 논리px: " + action)
	_check((titles[0] as Label).text == "행동 ●" and (titles[1] as Label).text == "보조 행동 ▲"
		and (titles[2] as Label).text == "반응 ◆", "컨테이너 제목이 자원 표시")
	_check(not (badges["attack"] as Label).visible and not (badges["shove"] as Label).visible,
		"횟수 제한이 없는 동작은 배지 숨김")
	_check((badges["battle_cry"] as Label).text == "×1" and _cost_text(costs["battle_cry"]).is_empty(),
		"이름표의 자원만 쓰는 스킬은 칸 안에 횟수만")
	_check(_cost_text(costs["cross_slash"]) == "▲" and _cost_text(costs["steel_charge"]).is_empty()
		and not (badges["opportunity"] as Label).visible and _cost_text(costs["opportunity"]).is_empty(),
		"함께 쓰는 다른 턴 자원만 기호로 잇고 이동력은 기호 없음")
	_check((badges["steel_charge"] as Label).text == "×1" and (badges["potion"] as Label).text == "×0",
		"호버에서 제거한 스킬 횟수·물약 개수는 배지에 유지")
	var badge: Label = badges["battle_cry"] as Label
	var cost: Control = costs["battle_cry"] as Control
	_check(badge.size.y <= 15 and not badge.get_global_rect().intersects(cost.get_global_rect()),
		"횟수 배지는 작고 비용 기호와 겹치지 않음: badge=%s cost=%s min=%s font=%d fontheight=%f" % [
			badge.get_global_rect(), cost.get_global_rect(), badge.get_combined_minimum_size(),
			badge.get_theme_font_size("font_size"), badge.get_theme_font("font").get_height(9)])
	_check((buttons["potion"] as Button).disabled, "효과 없는 동작 비활성화")
	var before: int = units[0].reaction_left
	(buttons["opportunity"] as Button).pressed.emit()
	(buttons["opportunity"] as Button).pressed.emit()
	_check(units[0].reaction_left == before and (battle.get("selection") as CombatSelection).selected_action == "attack",
		"자기 턴의 반응 항목은 아무 동작도 실행하지 않음")


func _test_resources() -> void:
	print("TST _test_resources %d" % Time.get_ticks_msec())
	var buttons: Dictionary = hud.get("_actions")
	var titles: Array = hud.get("_titles")
	units[0].action_left = 0
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	_check((titles[0] as Label).text == "행동 ○" and (titles[2] as Label).text == "반응 ◇",
		"소비 자원은 빈 기호")
	_check(not (buttons["holy_veil"] as Button).disabled and (buttons["cross_slash"] as Button).disabled
		and (buttons["battle_cry"] as Button).disabled, "행동을 쓰면 행동 스킬만 비활성화하고 보조 행동 장막은 활성화")
	_check((buttons["opportunity"] as Button).disabled and (buttons["counter"] as Button).disabled, "반응을 쓰면 반응 칸도 꺼진 표시")
	units[0].reaction_left = 1
	battle.call("_update_turn_ui")
	_check(not (buttons["opportunity"] as Button).disabled, "반응이 남으면 자기 턴에도 켜진 표시")
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	(buttons["holy_veil"] as Button).pressed.emit()
	_check(units[0].bonus_action_left == 1 and units[0].shield_points == 0, "자기 대상 첫 클릭은 미리보기")
	actions.dice = ScriptedDice.new([7], [12])
	(buttons["holy_veil"] as Button).pressed.emit()
	_check((titles[0] as Label).text == "행동 ○" and (titles[1] as Label).text == "보조 행동 △"
		and units[0].shield_points == 7 and units[0].shield_turns == CombatActionRules.SHIELD_TURNS,
		"성스러운 장막은 보조 행동 기호 한 개만 쓰고 건강 굴림값만큼 방어막")
	_check("방어막 7 (3턴)" in hud.status_text(), "유닛 정보에 방어막 값과 남은 턴 표시")
	_check((buttons["holy_veil"] as Button).disabled, "보조 행동 소진 비활성화")
	units[0].clear_unit_effects()
	units[0].movement_left = 0
	units[0].action_left = 0
	battle.call("_update_turn_ui")
	_check(FramePixels.face(hud.end_button.get_theme_stylebox("normal")) == PROMPT_FACE and turns.current_unit == units[0],
		"할 일이 없으면 색만 변경하고 턴 유지")
	await process_frame


## 반사신경 비모달 안내 배너(#824): 맵 클릭을 막지 않고 배너와 넘기기 버튼만 표시한다. 호버 미리보기·맵 좌클릭 확정·Esc 넘기기를 검증한다.
func _test_reflex_dialog() -> void:
	print("TST _test_reflex_dialog %d" % Time.get_ticks_msec())
	var cells: Array[Vector2i] = [Vector2i(3, 9), Vector2i(5, 9)]
	var skipped: Array[bool] = []
	hud.reaction_selected.connect(func(use_reaction: bool) -> void: skipped.append(use_reaction))
	hud.show_reaction("reflex", "적의 공격이 명중했습니다.", cells)
	var dialog: ConfirmationDialog = hud.reaction_dialog
	_check(hud.reflex_banner.visible and not dialog.visible and hud.is_reaction_open()
		and hud.reflex_skip_button.text == "넘기기", "반사신경: 중앙 모달 대신 비모달 배너와 넘기기 버튼 표시")
	_check("이동력 1" in (hud.reflex_banner.find_child("Hint", true, false) as Label).text, "반사신경 배너의 조작 줄에 비용")
	hud.reflex_skip_button.pressed.emit()
	_check(not hud.reflex_banner.visible and not hud.is_reaction_open() and skipped == [false],
		"넘기기 버튼을 누르면 배너를 닫고 반응을 넘김")
	hud.show_reaction("opportunity", "벗어납니다.")
	_check(dialog.visible and not hud.reflex_banner.visible and dialog.get_ok_button().visible
		and dialog.get_ok_button().text == "공격" and dialog.title == "기회 공격하시겠습니까?", "기회 공격은 기존 중앙 확인 창 유지, 물음은 제목")
	hud.hide_reaction()
	hud.show_reaction("counter", "빗나갔습니다.")
	_check(dialog.title == "반격하시겠습니까?" and dialog.get_ok_button().text == "반격", "반격의 물음은 제목")
	hud.hide_reaction()
	# battle 배선: 반사신경 대기 중 호버 미리보기, Esc(ui_cancel) 넘기기(일시정지 창 열지 않음), 맵 좌클릭 확정.
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var at: Vector2i = units[1].cell
	var candidate: Vector2i = at + Vector2i(1, 0)
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [at + Vector2i(-1, 0), candidate]
	actions.reaction_requested.emit("reflex", "배선 확인")
	_check(hud.reflex_banner.visible and not dialog.visible, "battle 배선에서도 반사신경은 비모달 배너 표시")
	var screen_pos: Vector2 = battle.get_canvas_transform() * map.to_global(map.map_to_surface(candidate))
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = screen_pos
	battle._input(motion)
	_check(map.get_node_or_null("MovementPath") != null, "반사신경 후보 칸 호버 시 1칸 경로 미리보기 표시")
	var esc: InputEventKey = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	battle._input(esc)
	_check(actions.pending_reactor == null and not hud.reflex_banner.visible
		and not (battle.get("pause_menu") as Control).visible,
		"반사신경 대기 중 Esc(ui_cancel)는 일시정지 창을 열지 않고 반응을 넘김")
	# 맵 좌클릭으로 후보 칸 즉시 확정.
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [at + Vector2i(-1, 0), candidate]
	(battle.get("camera") as CombatCamera).set("_pressed", InputEventMouseButton.new())
	actions.reaction_requested.emit("reflex", "맵 클릭 확인")
	_check((battle.get("camera") as CombatCamera).get("_pressed") == null, "반응을 묻기 전에 누른 맵 클릭은 버려 답이 되지 않음")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen_pos
	battle._unhandled_input(click)
	_check(actions.pending_reactor == null and not hud.reflex_banner.visible,
		"반사신경 후보 칸 좌클릭으로 배너를 닫고 대기를 확정함")
	# 키보드·컨트롤러 방향키로 후보 칸을 순회하고 Enter(ui_accept)로 확정한다.
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [at + Vector2i(-1, 0), candidate]
	actions.reaction_requested.emit("reflex", "키보드 선택 확인")
	var right_key: InputEventKey = InputEventKey.new()
	right_key.keycode = KEY_RIGHT
	right_key.pressed = true
	battle._input(right_key)
	_check(map.get_node_or_null("MovementPath") != null, "반사신경 방향키 입력 시 후보 칸 경로 미리보기 표시")
	var enter_key: InputEventKey = InputEventKey.new()
	enter_key.keycode = KEY_ENTER
	enter_key.pressed = true
	battle._input(enter_key)
	_check(actions.pending_reactor == null and not hud.reflex_banner.visible,
		"반사신경 방향키 선택 뒤 Enter로 대기를 확정함")
	actions.pending_kind = ""
	actions.pending_cells = []


func _test_archer_and_enemy() -> void:
	print("TST _test_archer_and_enemy %d" % Time.get_ticks_msec())
	var buttons: Dictionary = hud.get("_actions")
	var containers: Array = hud.get("_containers")
	var before: int = units[0].movement_left
	hud.unit_selected.emit(units[1])
	_check(turns.current_unit == units[1] and units[0].movement_left == before, "초상 전환 자원 유지")
	_check_ability_slots(["d6", "d12", "d20", "d6", "d4", "d8"], "궁수로 전환하면 능력치 주사위 갱신")
	# 궁수의 반응 칸에는 반사신경만 있다. 기회 공격·반격은 없다.
	_check((containers[2] as Control).visible and (buttons["reflex"] as Button).visible
		and not (buttons["opportunity"] as Button).visible and not (buttons["counter"] as Button).visible,
		"궁수 반응 컨테이너는 반사신경 버튼만 표시")
	_check((buttons["reflex"] as Button).text.is_empty() and (buttons["reflex"] as Button).icon == CombatActionRules.icon_of("reflex")
		and (buttons["reflex"] as Button).icon != null and "반응 1 + 이동력 1" in hud.action_tooltip_text("reflex"),
		"반사신경은 아이콘을 보이고 호버에 비용: " + hud.action_tooltip_text("reflex"))
	for action: String in ["attack", "aegisal", "bow_bash", "jump", "stealth"]:
		_check((buttons[action] as Button).visible, "궁수 스킬 표시: " + action)
	_check((buttons["stealth"] as Button).text.is_empty() and (buttons["stealth"] as Button).icon == CombatActionRules.icon_of("stealth")
		and (buttons["stealth"] as Button).icon != null and "전투마다 1회 · 1회 남음" in hud.action_tooltip_text("stealth")
		and hud.action_tooltip_text("stealth").begins_with("은신\n"),
		"은신은 아이콘을 보이고 호버에 횟수: " + hud.action_tooltip_text("stealth"))
	_check(not (buttons["cross_slash"] as Button).visible and not (buttons["disengage"] as Button).visible,
		"궁수 스킬만 표시")
	_check(battle.call("preview_enemy", units[2]), "적 미리보기 연결")
	_check(hud.unit_label.text == "풋내기 야만인" and "AC 4" in hud.vitals_label.text,
		"미리보기는 유닛 정보 자리를 사용하고 대상 AC를 표시")
	_check((buttons["aegisal"] as Button).visible, "미리보기에도 현재 아군의 스킬 유지")
	hud.unit_selected.emit(units[0])
	hud.end_button.pressed.emit()
	hud.end_button.pressed.emit()
	_check(not turns.current_unit.is_ally and hud.unit_label.text == turns.current_unit.get_display_name(),
		"적 턴에는 행동 중인 적 정보")
	_check(not hud.has_node("Move") and not hud.has_node("InputHint"), "이동 버튼과 상시 입력 안내 없음")
	_check(hud.end_button.disabled and hud.end_button.text == "적 턴", "적 턴 종료는 AI가 처리하며 버튼은 잠기고 적 턴이라고 적음")
	_check((buttons["aegisal"] as Button).visible and (buttons["aegisal"] as Button).disabled
		and (containers[2] as Control).visible, "적 턴에는 마지막 궁수 패널 회색 유지")
	for button: Button in buttons.values():
		if button.is_visible_in_tree():
			_check(button.disabled, "적 턴 입력 잠금: " + button.text)
	actions.busy = true
	battle.call("_update_turn_ui")
	_check(hud.end_button.disabled, "반응 대기 중 턴 종료 잠금")
	actions.busy = false


## 나무 불타기 안내와 그림(#529): 화살 안내 줄과, 탄 나무의 그림이 사라짐.
func _test_tree_burn_ui() -> void:
	print("TST _test_tree_burn_ui %d" % Time.get_ticks_msec())
	_reset_units()
	var archer: CombatUnit = units[1]
	var grid: CombatGrid = actions.grid
	var original: CombatStage = battle.stages[0]
	var staged: CombatStage = original.duplicate() as CombatStage
	staged.scenery = {Vector2i(2, 5): "tree", Vector2i(6, 5): "tree"}
	grid.blocked_cells = staged.get_blocked_cells()
	grid.trees = staged.tree_cells()
	(battle.get_node("Map") as CombatMap).build_grid(grid, staged.tile_set, staged)
	var tree: Vector2i = grid.trees[0]
	var corners: Array[Vector2i] = [Vector2i(0, 9), Vector2i(9, 9), Vector2i(9, 0), Vector2i(0, 0)]
	var corner: int = 0
	for unit: CombatUnit in units:
		if unit != archer and corner < corners.size():
			unit.cell = corners[corner]
			corner += 1
	var stand: Vector2i = Vector2i(-1, -1)
	for neighbor: Vector2i in CombatGrid.bordering_cells(tree):
		if grid.is_floor(neighbor) and not grid.is_blocked(neighbor) and grid.unit_at(neighbor) == null:
			stand = neighbor
	archer.cell = stand
	turns.select_unit(archer)
	battle.call("_update_turn_ui")
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	selection.choose_action(archer, actions, "trick_arrow")
	selection.choose_aim(archer, actions, tree)
	var trick_note: String = selection.build_preview(archer, actions, units).target_note
	_check(tr("화염이 나오면 나무가 타서 길이 열림") in trick_note, "장난스러운 화살이 나무를 겨누면 안내: " + trick_note)
	var plain: Vector2i = Vector2i(-1, -1)
	for cell: Vector2i in actions.aim_cells(archer, "firework_arrow"):
		if actions.aim_area(archer, "firework_arrow", cell).all(func(area_cell: Vector2i) -> bool: return not grid.is_tree(area_cell)):
			plain = cell
			break
	selection.choose_action(archer, actions, "firework_arrow")
	selection.choose_aim(archer, actions, plain)
	var plain_firework: String = selection.build_preview(archer, actions, units).target_note
	selection.choose_action(archer, actions, "trick_arrow")
	selection.choose_aim(archer, actions, plain)
	var plain_trick: String = selection.build_preview(archer, actions, units).target_note
	_check(plain != Vector2i(-1, -1) and tr("나무가 타서 길이 열림") not in plain_firework
		and tr("나무가 타서 길이 열림") not in plain_trick, "나무가 없으면 안내 줄 없음")
	selection.choose_action(archer, actions, "firework_arrow")
	selection.choose_aim(archer, actions, tree)
	var firework_note: String = selection.build_preview(archer, actions, units).target_note
	_check(tr("나무가 타서 길이 열림") in firework_note, "폭죽 영역에 나무가 있으면 안내: " + firework_note)
	selection.reset()
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var markers: Array = (map.get("_blocked_markers") as Array).filter(func(marker: Node2D) -> bool: return marker.get_meta("tree", false))
	actions.touch_attribute(tree, "fire", archer)
	battle.call("_update_turn_ui")
	var left: Array = (map.get("_blocked_markers") as Array).filter(func(marker: Node2D) -> bool: return marker.get_meta("tree", false))
	_check(left.size() == markers.size() - 1 and left.all(func(marker: Node2D) -> bool: return marker.get_meta("cell") != tree),
		"탄 나무의 그림만 사라짐: %d → %d" % [markers.size(), left.size()])
	grid.blocked_cells = original.get_blocked_cells()
	grid.trees = original.tree_cells()
	map.build_grid(grid, original.tile_set, original)
	actions.burned_trees.clear()


# WCAG 2 상대 휘도의 명암비. Color는 sRGB 값을 담는다.
func _contrast_ratio(a: Color, b: Color) -> float:
	var la: float = a.srgb_to_linear().get_luminance()
	var lb: float = b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## 기록은 결과를 밝게, 굴림식을 흐리게 보이고 접힌 칸에서는 굴림식을 뺀다.
func _test_log_style() -> void:
	print("TST _test_log_style %d" % Time.get_ticks_msec())
	hud._log_names = {"아군 궁수": CombatLogStyle.ALLY_COLOR, "새끼 거미": CombatLogStyle.ENEMY_COLOR}
	hud.set_log_expanded(false)
	hud.add_log("아군 궁수 공격: 명중 · 불리: 산만함 · 솜씨 d20 3, 14 중 3 + 1 = 4 (필요 AC 4)")
	hud.add_log("새끼 거미에게 피해 12 (애기살 · 솜씨 d20 3, 12 중 12 + 0) · 남은 HP 0")
	hud.add_log("아군 궁수 이동: 3칸, 남은 이동 1")
	_check(hud.message_label.get_parsed_text() == "새끼 거미에게 피해 12 · 남은 HP 0\n아군 궁수 이동: 3칸, 남은 이동 1",
		"접힌 기록은 최근 두 기록의 결과만 보임: " + hud.message_label.get_parsed_text().right(80))
	var text: String = "\n".join(hud._log_results)
	_check("[color=#%s]아군 궁수[/color]" % CombatLogStyle.ALLY_COLOR.to_html(false) in text
		and "[color=#%s]새끼 거미[/color]에게" % CombatLogStyle.ENEMY_COLOR.to_html(false) in text
		and "[color=#%s][b]명중[/b][/color]" % UiType.GOOD_COLOR.to_html(false) in text and "[b]12[/b]" in text, "편 색 이름, 굵은 결과와 피해")
	hud.set_log_expanded(true)
	_check("명중 · 불리: 산만함 · 솜씨 d20 3, 14 중 3 + 1 = 4 (필요 AC 4)" in hud.message_label.get_parsed_text()
		and "피해 12 (애기살 · 솜씨 d20 3, 12 중 12 + 0) · 남은 HP 0" in hud.message_label.get_parsed_text()
		and "[color=#%s] · 불리: 산만함" % CombatLogStyle.DIM_COLOR.to_html(false) in hud.message_label.text, "펼치면 흐린 굴림식까지 모두 보임")
	hud.set_log_expanded(false)


func _test_log_and_status() -> void:
	print("TST _test_log_and_status %d" % Time.get_ticks_msec())
	# 라운드는 이 검사 안에서 직접 정한다.
	hud._log_lines.clear()
	hud._log_details.clear()
	hud._log_results.clear()
	hud._log_rounds.clear()
	hud._turns = null
	hud._current_round = 1
	hud.set_log_expanded(false)
	hud.add_log("첫째")
	hud.add_log("둘째")
	_check(not hud.is_log_expanded() and hud.log_toggle_button.text == "≡"
		and hud.message_label.get_parsed_text() == "첫째\n둘째",
		"접힌 기록은 라운드 머리줄 없이 최근 두 기록: " + hud.message_label.get_parsed_text())
	hud._current_round = 2
	hud.add_log("셋째")
	hud._current_round = 3
	hud.add_log("넷째")
	_check(hud.message_label.get_parsed_text() == "셋째\n넷째",
		"접힌 기록은 라운드와 관계없이 최근 두 기록만 보임: " + hud.message_label.get_parsed_text())
	hud.log_toggle_button.pressed.emit()
	_check(hud.is_log_expanded() and hud.message_label.get_parsed_text() == "1라운드\n첫째\n둘째\n2라운드\n셋째\n3라운드\n넷째",
		"#962: ≡ 클릭 시 그 전투의 전체 기록을 보임: " + hud.message_label.get_parsed_text())
	var oldest: Color = CombatTurnHud.TEXT_PRIMARY
	oldest.a = 0.6
	_check(hud.message_label.text.contains("[color=#%s]첫째" % oldest.to_html())
		and hud.message_label.text.contains("[color=#%s]셋째" % Color(CombatTurnHud.TEXT_PRIMARY, 0.75).to_html())
		and hud.message_label.text.contains("[color=#%s]넷째" % CombatTurnHud.TEXT_PRIMARY.to_html()),
		"#962: 오래된 라운드의 줄일수록 흐림")
	var log_panel: PanelContainer = hud.get_node("CombatLog") as PanelContainer
	var expanded_height: float = log_panel.size.y
	_check(expanded_height >= hud._log_line_height * 5.0, "#962: 펼친 기록 높이 %.1f" % expanded_height)
	hud.log_toggle_button.pressed.emit()
	var collapsed_height: float = hud._log_line_height * 2.0 + CombatTurnHud.LOG_PADDING.y * 2.0
	_check(not hud.is_log_expanded() and hud.message_label.get_parsed_text() == "셋째\n넷째"
		and is_equal_approx(log_panel.size.y, collapsed_height),
		"≡ 재클릭 시 최근 두 줄로 접힘: %.1f" % log_panel.size.y)
	log_panel.mouse_entered.emit()
	_check(hud.message_label.get_parsed_text().begins_with("1라운드\n첫째")
		and is_equal_approx(log_panel.size.y, expanded_height),
		"#962: 마우스를 올리면 전체 기록을 펼침")
	log_panel.mouse_exited.emit()
	_check(hud.message_label.get_parsed_text() == "셋째\n넷째", "#962: 마우스가 떠나면 다시 접힘")
	for index: int in range(CombatTurnHud.LOG_MAX_LINES + 5):
		hud.add_log("줄%d" % index)
	_check(hud.log_lines().size() == CombatTurnHud.LOG_MAX_LINES and hud.log_lines()[0] == "줄5",
		"#962: 기록은 200줄 상한에서 오래된 줄부터 버림: %d" % hud.log_lines().size())
	_check(is_equal_approx(log_panel.size.y, collapsed_height), "기록이 많아도 접힌 칸은 두 줄: %.1f" % log_panel.size.y)
	# 굵은 글자가 든 실제 기록도 두 개가 모두 보인다.
	hud.add_log("새끼 거미 공격: 명중 · 힘 d4 3 + 5 = 8 (필요 AC 5)")
	hud.add_log("아군 전사에게 피해 4 (힘 d4 1 + 3) · 남은 HP 7")
	_check(hud.message_label.get_parsed_text() == "새끼 거미 공격: 명중\n아군 전사에게 피해 4 · 남은 HP 7"
		and hud.message_label.size.y >= hud.message_label.get_content_height() and log_panel.size.y <= collapsed_height + 4.0,
		"굵은 글자가 든 두 기록: %s %.1f" % [hud.message_label.get_parsed_text(), log_panel.size.y])
	# 긴 기록은 줄을 바꿔 세 줄까지 쓰고, 그래도 넘치면 앞 기록을 통째로 뺀다.
	hud.add_log("아군 궁수 공격 대상이 없어 다음 차례까지 주변에서 기다림")
	_check(hud.message_label.get_line_count() == 3 and hud.message_label.get_parsed_text().begins_with("아군 전사에게 피해 4")
		and log_panel.size.y <= collapsed_height + hud._log_line_height + 4.0, "짧은 기록과 두 줄 기록: " + hud.message_label.get_parsed_text())
	hud.add_log("아군 궁수 공격 대상이 없어 다음 차례까지 사방에서 기다림")
	_check(hud.message_label.get_line_count() == 2 and "사방" in hud.message_label.get_parsed_text() and "주변" not in hud.message_label.get_parsed_text(),
		"두 줄 기록이 이어지면 마지막 하나만: " + hud.message_label.get_parsed_text())
	var bar: VScrollBar = hud.message_label.get_v_scroll_bar()
	_check(bar.modulate.a == 0.0 and bar.get_combined_minimum_size().x == 0.0, "#986: 접힌 기록의 숨긴 막대는 폭이 0임")
	hud.set_log_expanded(true)
	await process_frame
	_check(bar.modulate.a == 1.0 and bar.get_combined_minimum_size().x > 0.0, "#986: 펼치면 스크롤 막대가 다시 보임")
	hud.set_log_expanded(false)
	# 틀 없이 어두운 판과 글자, 1px 어두운 그림자만 보인다.
	var log_face: StyleBoxFlat = log_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(log_face.draw_center and log_face.bg_color == CombatTurnHud.LOG_FACE_COLOR and log_face.get_border_width_min() == 0
		and hud.message_label.get_theme_color("font_shadow_color").a > 0.5
		and hud.message_label.get_theme_constant("shadow_offset_x") == 1
		and hud.message_label.get_theme_constant("shadow_offset_y") == 1,
		"#962: 전투 기록은 테두리 없이 어두운 판과 1px 그림자")
	hud.add_log("아군 전사 공격: 힘 d20 [11] +0 = 11")
	_check(hud.message_label.text.contains("[img=12x12]") and hud.message_label.text.contains("strength.png")
		and "힘 d20 [11]" in hud.message_label.get_parsed_text(),
		"전투 로그의 능력치 표기에 12px 아이콘과 색을 인라인 적용한다")
	_test_log_style()
	units[2].is_stunned = true
	units[2].hit_points = 5
	battle.call("_update_turn_ui")
	hud.show_unit(units[2])
	_check("기절" in hud.status_text() and "◎" not in hud.status_text(),
		"기절은 유닛 정보에 반영하고 표식(#528 삭제)은 없음")
	_check(hud.health_bar.value == 5, "대상 HP 갱신")
	units[2].fallen = true
	hud.show_unit(units[2])
	_check("넘어짐" in hud.status_text(), "넘어짐은 유닛 정보 상태 줄에 보임(#500 2a)")
	units[2].fallen = false
	units[2].stealthed = true
	hud.show_unit(units[2])
	_check("은신" in hud.status_text()
		and units[2].get_status_icons().any(func(entry: Dictionary) -> bool: return entry["id"] == "stealth"),
		"은신은 유닛 정보 상태 줄과 유닛 위 상태 아이콘에 보임")
	# 상태 아이콘에 마우스를 올리면 그 상태 설명이 뜨고, 벗어나면 사라진다(#963).
	var stealth_rect: Rect2 = Rect2()
	for slot: Dictionary in units[2].get_status_layout(units[2].get_status_icons()):
		if slot["entries"][0]["id"] == "stealth":
			stealth_rect = slot["rect"]
	var stealth_point: Vector2 = units[2].get_global_transform_with_canvas() * stealth_rect.get_center()
	# 실제 마우스 이동 입력으로 _input의 HUD 가림 검사까지 지난다. 가림 검사는 직전 이동의 호버 대상을 보므로 두 번 보낸다.
	await _hover_point(stealth_point)
	await _hover_point(stealth_point)
	var stealth_tip: String = hud.status_tip_text()
	await create_timer(0.6).timeout
	var tip_shown: bool = (hud.get_node("StatusTooltip") as Control).visible
	await _hover_point(units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y + 6))
	_check(stealth_tip.begins_with("은신") and tip_shown and hud.status_tip_text().is_empty()
		and not (hud.get_node("StatusTooltip") as Control).visible,
		"상태 아이콘 호버 설명은 아이콘 위에서만 보임: %s" % stealth_tip)
	units[2].stealthed = false
	await _test_status_hover_refresh()
	# 개미지옥에 선 유닛의 칸에 마우스를 올리면 능력치를 펼치지 않아도 제약을 안내한다(마법사 문서 「개미지옥」 표시).
	var antlion_point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y + 6)
	actions.grid.antlion_cells.assign([units[2].cell])
	await _hover_point(antlion_point)
	await create_timer(0.6).timeout
	var hud_tooltip: HoverTooltip = hud._tooltip
	_check(hud_tooltip.visible and "이동력이 절반(올림)" in hud_tooltip.shown_text() and "힘 내성(DC 10)" in hud_tooltip.shown_text()
		and "명중굴림이 불리" in hud_tooltip.shown_text(),
		"개미지옥 위 유닛 호버에 이동력 반감·명중 불리·탈출 판정을 안내함: %s" % hud_tooltip.shown_text())
	# 반응 안내에 가렸다가 닫히면 마우스가 그대로여도 다음 화면 갱신에서 다시 뜬다.
	hud.reflex_banner.show()
	await create_timer(0.1).timeout
	var tip_covered: bool = not hud_tooltip.visible
	hud.reflex_banner.hide()
	battle.call("_update_turn_ui")
	await create_timer(0.6).timeout
	_check(tip_covered and hud_tooltip.visible, "창에 가렸던 개미지옥 안내는 창이 닫히면 다시 뜸")
	# 키보드로 연 버튼 설명은 빼앗지 않고, 포커스가 떠나면 다시 뜬다.
	hud.focus_action_slot(0, false)
	battle.call("_update_turn_ui")
	await create_timer(0.6).timeout
	var button_tip_kept: bool = hud_tooltip.visible and not hud_tooltip.is_active(hud._unit_tip_anchor)
	var toggle: InputEventKey = InputEventKey.new()
	toggle.physical_keycode = KEY_F
	toggle.pressed = true
	root.push_input(toggle, true)
	var card_opened: bool = hud_tooltip.pinned.is_open() and "닫기" in hud_tooltip.pinned.card.shown_text()
	hud._action_slots[0].release_focus()
	battle.call("_update_turn_ui")
	await create_timer(0.6).timeout
	_check(button_tip_kept and hud_tooltip.is_active(hud._unit_tip_anchor), "버튼 설명을 닫으면 개미지옥 안내가 다시 뜸")
	# 스킬 설명 창(#1115)을 고정한 채로도 유닛 안내는 글로 보이고, F는 고정만 푼다.
	root.push_input(toggle, true)
	_check(card_opened and not hud_tooltip.pinned.is_open() and hud_tooltip.shown_text().begins_with("개미지옥\n명중굴림이 불리"),
		"스킬 설명 창 다음의 개미지옥 안내는 글만 보임: " + hud_tooltip.shown_text())
	# 마우스를 멈춘 채 카메라만 움직여도 지금 마우스 아래와 맞춘다. 흔들리는 동안에는 그대로 둔다.
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var saved_camera: Vector2 = camera.position
	GameSettings.shake_enabled = true
	camera.shake(2)
	GameSettings.shake_enabled = false
	camera.position += Vector2(200, 0)
	camera.force_update_scroll()
	battle._process(0.0)
	_check(not hud.unit_tip_text().is_empty(), "흔들리는 동안 개미지옥 안내가 사라지지 않음")
	camera._shake_strength = 0
	battle._process(0.0)
	_check(hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "카메라가 움직여 유닛이 마우스 밑을 떠나면 안내가 사라짐")
	camera.position = saved_camera
	camera.force_update_scroll()
	battle._process(0.0)
	_check(not hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "유닛이 마우스 밑으로 돌아오면 안내를 새로 기다림")
	await create_timer(0.6).timeout
	_check(hud_tooltip.visible, "돌아온 유닛의 안내가 다시 뜸")
	# 유닛을 벗어나면 사라진다.
	await _hover_point(antlion_point + Vector2(0, 40))
	_check(hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "개미지옥 유닛을 벗어나면 안내가 사라짐")
	# 상태 아이콘 설명이 있으면 그것만 보인다.
	units[2].stealthed = true
	battle.call("_update_turn_ui")
	await _hover_point(stealth_point)
	await _hover_point(stealth_point)
	_check(hud.status_tip_text().begins_with("은신") and hud.unit_tip_text().is_empty(), "상태 아이콘 위에서는 아이콘 설명만 보임")
	units[2].stealthed = false
	await _hover_point(antlion_point)
	# 마우스를 멈춘 채 장판이 사라지면 안내도 사라진다.
	actions.grid.antlion_cells.clear()
	battle.call("_update_turn_ui")
	_check(hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "개미지옥이 사라지면 유닛 호버 안내도 사라짐")
	# 넘어진 아군은 턴 종료 위의 일어나기 버튼으로 이동력 절반을 내고 일어난다(#500 2a 설계 결정 5).
	var standing: CombatUnit = actions.turns.current_unit
	_check(standing != null and standing.is_ally, "일어나기 검사 전제: 지금 턴은 아군")
	standing.fallen = true
	var stand_cost: int = CombatActionRules.standing_cost(standing.get_movement())
	standing.movement_left = stand_cost
	battle.call("_update_turn_ui")
	_check(hud.stand_button.visible and not hud.stand_button.disabled
		and hud.stand_button.text == "일어나기 · 이동력 %d" % stand_cost
		and not hud.stand_button.get_global_rect().intersects(hud.end_button.get_global_rect()),
		"넘어진 아군의 턴에는 비용을 적은 일어나기 버튼이 턴 종료 위에 보임")
	_check(FramePixels.face(hud.end_button.get_theme_stylebox("normal")) != PROMPT_FACE,
		"넘어진 아군의 이동력이 일어서기 비용 이상이면 턴 종료를 강조하지 않음(#560)")
	standing.movement_left = stand_cost - 1
	battle.call("_update_turn_ui")
	_check(FramePixels.face(hud.end_button.get_theme_stylebox("normal")) == PROMPT_FACE,
		"이동력이 비용보다 적으면 턴 종료를 강조함(#560)")
	standing.movement_left = stand_cost
	battle.call("_update_turn_ui")
	hud.stand_button.pressed.emit()
	_check(not standing.fallen and standing.movement_left == 0 and not hud.stand_button.visible,
		"남은 이동력이 비용과 같아도 버튼으로 일어나고 버튼이 사라짐")
	standing.movement_left = standing.get_movement()
	actions.apply_status(units[1], units[2], "burn")
	actions.apply_status(units[1], units[2], "burn")
	actions.apply_status(units[0], units[2], "poison")
	hud.show_unit(units[2])
	_check("화상2" in hud.status_text() and "독1" in hud.status_text()
		and "기절" in hud.status_text(),
		"기존 상태 정보에 화상/독 중첩 수를 함께 표시")
	hud.set_stats_expanded(true)
	await process_frame
	_check(hud.get_viewport_rect().encloses(hud.resource_label.get_global_rect())
		and hud.get_viewport_rect().encloses(hud.status_row.get_global_rect()),
		"기절/화상/독의 상태 정보를 함께 표시해도 화면 안에 배치")
	hud.set_stats_expanded(false)
	units[2].begin_stage(false)
	units[1].aegisal_left = 2
	hud.show_unit(units[1])
	_check("애기살 2발" in hud.status_text(), "애기살 남은 발수를 상태 줄에 표시")
	units[1].aegisal_left = 0
	battle.call("_update_turn_ui")
	# 실제 동작의 판정 로그와 숫자 팝업 연결. 마지막 적이 아닌 대상에 확정 명중.
	var hit_sound: AudioStreamPlayer = (battle.get("sounds") as CombatSounds).player(&"hit_flesh")
	var hit_randomizer: AudioStreamRandomizer = hit_sound.stream as AudioStreamRandomizer
	_check(hit_randomizer != null, "타격음은 갈래 스트림")
	var hit_variants_ok: bool = hit_randomizer != null
	for index: int in range(hit_randomizer.streams_count if hit_randomizer != null else 0):
		var variant: AudioStreamOggVorbis = hit_randomizer.get_stream(index) as AudioStreamOggVorbis
		hit_variants_ok = hit_variants_ok and variant != null and variant.get_length() > 0.0 \
			and variant.get_length() < 0.5 and not variant.loop
	_check(hit_variants_ok, "타격음 갈래는 모두 0.5초 미만의 반복 없는 OGG")
	_check(not hit_sound.autoplay and hit_sound.max_polyphony == 4, "타격음 자동 재생 없음·동시4개 제한")
	_check(hit_sound.bus == GameSettings.BUS_SFX, "타격음은 SFX 버스로 나감")
	hit_sound.stop()
	# 짧은 타격음이 다음 프레임 전에 끝날 수 있어 피해 신호 시점의 재생을 관찰한다.
	var hit_played: Array[bool] = []
	var record_hit: Callable = func(_target: Object) -> void: hit_played.append(hit_sound.playing)
	actions.damaged.connect(record_hit)
	units[2].is_stunned = false
	units[2].reaction_left = 0
	units[2].hit_points = 12
	ScriptedDice.arrange_turns(turns, units, units)
	turns.select_unit(units[1])
	units[2].cell = Vector2i(5, 8)
	# 불리는 낮은 값 2를 골라 야만인 AC 4에 빗나간다.
	actions.dice = ScriptedDice.new([3, 2], ScriptedDice.attack_sides(units[1], 2))
	await actions.attack(units[1], units[2])
	_check(not hit_sound.playing and hit_played.is_empty(), "실제 장면의 빗나감은 타격음 무음")
	_check(_has_two_dice_log("불리"),
		"불리 판정은 로그에 주사위 두 값을 모두 표시")
	var has_popup: bool = false
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.text == "빗나감":
			has_popup = true
	_check(has_popup, "실제 빗나감 결과 팝업 연결")
	_check(not _has_feedback(units[1], "공격 %d" % actions.last_attack.total),
		"불리 공격도 공격자 판정 합계 팝업 없음")
	units[1].action_left = 1
	units[2].is_stunned = true
	var advantage_sides: Array[int] = ScriptedDice.attack_sides(units[1], 2) + ScriptedDice.damage_sides(units[1])
	actions.dice = ScriptedDice.new([17, 19, 3], advantage_sides)
	await actions.attack(units[1], units[2])
	_check(hit_played == [true], "실제 피해 신호가 장면의 타격음 재생으로 연결됨")
	actions.damaged.disconnect(record_hit)
	_check(_has_two_dice_log("유리"),
		"유리 판정은 로그에 주사위 두 값을 모두 표시")
	_check(not _has_feedback(units[1], "공격 %d" % actions.last_attack.total),
		"유리 공격도 공격자 판정 합계 팝업 없음")
	_check(_has_feedback(units[2], str(actions.last_damage)), "명중 팝업은 부호 없는 피해 합계")
	await _test_roll_popups()


func _test_hit_sound_mix() -> void:
	print("TST _test_hit_sound_mix %d" % Time.get_ticks_msec())
	var sound: AudioStreamPlayer = (battle.get("sounds") as CombatSounds).player(&"hit_flesh")
	sound.stop()
	# 반복 재생 중인 환경음이 믹서 출력을 채우지 않게 끈다. 타격음만 잰다.
	(battle.get("sounds") as CombatSounds).stop_ambient()
	var capture: AudioEffectCapture = AudioEffectCapture.new()
	capture.buffer_length = 2.0
	var effect_index: int = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	await create_timer(0.08).timeout
	capture.clear_buffer()
	for index: int in range(6):
		actions.damaged.emit(units[2])
	await create_timer(SoundVariants.longest(sound.stream) * (sound.stream as AudioStreamRandomizer).random_pitch + 0.2).timeout
	var samples: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var peak: float = 0.0
	for sample: Vector2 in samples:
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	_check(samples.size() > 1000 and peak > 0.001 and peak < 1.0,
		"연속 타격의 실제 믹서 출력은 무음·클리핑이 없음")
	_check(not sound.playing, "연속 타격음은 반복 없이 종료")
	AudioServer.remove_bus_effect(0, effect_index)


func _has_feedback(unit: CombatUnit, text: String) -> bool:
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.text == text and child.get_meta("feedback_unit", 0) == unit.get_instance_id():
			return true
	return false


func _test_roll_popups() -> void:
	print("TST _test_roll_popups %d" % Time.get_ticks_msec())
	var warrior: CombatUnit = units[0]
	var target: CombatUnit = units[2]
	turns.select_unit(warrior)
	warrior.cell = Vector2i(4, 4)
	target.cell = Vector2i(5, 4)
	target.hit_points = target.get_max_hit_points()
	target.is_stunned = false
	warrior.bonus_action_left = 1
	actions.dice = ScriptedDice.new([5], [10])
	var emitted: Array[String] = []
	var capture: Callable = func(_unit: CombatUnit, text: String) -> void: emitted.append(text)
	actions.feedback.connect(capture)
	actions.shove(warrior, target)
	_check(target.cell != Vector2i(5, 4) and emitted.is_empty(), "밀치기에 성공하면 밀려난 자리로 알 수 있어 팝업이 없음: %s" % str(emitted))
	warrior.bonus_action_left = 1
	target.cell = Vector2i(5, 4)
	target.is_stunned = true
	actions.shove(warrior, target)
	_check(emitted.is_empty() and "밀치기: 성공" in "\n".join(hud.log_lines()),
		"기절 대상의 자동 밀치기도 팝업 없이 로그에만 남음: %s" % str(emitted))
	# 버틴 대상은 제자리라 결과가 안 보이므로 `버팀`을 띄운다. 전사의 DC 11은 d10으로 못 넘어 궁수가 민다.
	var archer: CombatUnit = units[1]
	var archer_cell: Vector2i = archer.cell
	turns.select_unit(archer)
	archer.cell = Vector2i(5, 5)
	archer.bonus_action_left = 1
	target.cell = Vector2i(5, 4)
	target.is_stunned = false
	# 뒤의 두 값은 아래 회복 물약이 쓴다.
	actions.dice = ScriptedDice.new([10, 2, 3], [target.get_ability_sides(CombatUnit.Ability.STRENGTH), 4, 4])
	_check(actions.shove(archer, target) and target.cell == Vector2i(5, 4) and emitted == ["버팀"],
		"버틴 대상 위에는 `버팀`만 표시: %s" % str(emitted))
	archer.cell = archer_cell
	turns.select_unit(warrior)
	var potions: Array[String] = warrior.potions.duplicate()
	var hit_points: int = warrior.hit_points
	warrior.bonus_action_left = 1
	warrior.potions.assign(["healing_potion"])
	warrior.hit_points = 1
	_check(actions.use_self(warrior, "potion"), "물약 실행")
	var healed: String = str(warrior.hit_points - 1)
	var heal_popup: CombatPopup = null
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.text == healed and child.get_meta("feedback_unit", 0) == warrior.get_instance_id():
			heal_popup = child
	_check(heal_popup != null and heal_popup.kind == "heal"
		and heal_popup.get_meta("feedback_icon", "") == "heal" and heal_popup.has_node("Art/Icon"),
		"회복 팝업은 하트 아이콘과 + 없는 수치를 초록색으로 표시")
	warrior.potions.assign(potions)
	warrior.hit_points = hit_points
	# 아군 전사의 방어막은 피해를 HP보다 먼저 받고 흡수량을 로그에 남긴다.
	target = warrior
	target.cell = Vector2i(4, 4)
	units[3].cell = Vector2i(1, 4)
	units[2].cell = Vector2i(9, 9)
	while turns.current_unit != units[3]:
		turns.end_turn()
	target.is_stunned = false
	target.hit_points = target.get_max_hit_points()
	target.reaction_left = 1
	target.shield_points = 20
	target.shield_turns = CombatActionRules.SHIELD_TURNS
	# 풋내기 궁수 공격 7은 전사 AC 5에 명중하고, 피해는 모두 방어막이 받는다.
	actions.dice = ScriptedDice.new([7, 2], ScriptedDice.attack_sides(units[3]) + ScriptedDice.damage_sides(units[3]))
	await actions.attack(units[3], target)
	var absorbed: int = actions.last_damage
	_check(absorbed > 0 and target.hit_points == target.get_max_hit_points() and target.shield_points == 20 - absorbed
		and "아군 전사 방어막: %d 흡수 · 남은 방어막 %d" % [absorbed, 20 - absorbed] in "\n".join(hud.log_lines()),
		"방어막은 HP보다 먼저 피해를 받고 흡수량을 로그에 표시")
	_check(str(absorbed) in emitted, "방어막이 받은 피해도 피해 팝업 표시: %s" % str(emitted))
	target.clear_unit_effects()
	var popup_rects: Array[Rect2] = []
	await process_frame
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.get_meta("feedback_unit", 0) == target.get_instance_id():
			for rect: Rect2 in popup_rects:
				_check(not rect.intersects(child.get_rect()), "같은 유닛의 숫자 팝업은 겹치지 않음")
			popup_rects.append(child.get_rect())
	actions.feedback.disconnect(capture)


func _has_two_dice_log(mode: String) -> bool:
	var marker: String = " · 솜씨 d20 "
	var probe: RichTextLabel = RichTextLabel.new()
	probe.bbcode_enabled = true
	probe.text = "\n".join(hud.log_lines())
	var plain: String = _plain_rich_text(probe)
	probe.free()
	for line: String in plain.split("\n"):
		if " · %s: " % mode not in line or marker not in line:
			continue
		var values: PackedStringArray = line.get_slice(marker, 1).get_slice(" 중 ", 0).split(", ")
		return values.size() == 2 and values[0].is_valid_int() and values[1].is_valid_int()
	return false


func _test_layout() -> void:
	print("TST _test_layout %d" % Time.get_ticks_msec())
	# 측정한 가장 긴 로그 줄로 접힘·펼침 모두에서 겹치지 않아야 한다.
	hud.set_log_expanded(false)
	hud.set_stats_expanded(false)
	for index: int in range(3):
		hud.add_log("아군 궁수 공격(불리): 솜씨 d20 [16, 1] +0 = 1 / AC 5 · 빗나감(절대실패)")
	# 해상도 ADR(docs/adr/0002-resolution.md)의 검증 창, 넓은 비율 창, 비정수 배율 창.
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900),
		Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]:
			var actor: CombatUnit = units[0] if kind == CombatUnit.Kind.WARRIOR else units[1]
			actor.hit_points = actor.get_max_hit_points()
			hud.refresh_actions(actions, "attack", actor)
			if turns.current_unit.is_ally:
				turns.select_unit(actor)
			await process_frame
			await process_frame
			var area: Rect2 = hud.get_global_rect()
			for control: Control in [hud.top_left_badge, hud.order_bar, hud.action_bar, hud.message_label,
				hud.end_button, hud.preview_label]:
				_check(area.encloses(control.get_global_rect()), "%s: 화면 안 %s" % [size, control.name])
			var top_left: Rect2 = hud.top_left_badge.get_global_rect()
			var order_scroll: Rect2 = (hud.get_node("OrderScroll") as Control).get_global_rect()
			var details: Rect2 = (hud.get_node("UnitDetails") as Control).get_global_rect()
			_check(not top_left.intersects(order_scroll) and not order_scroll.intersects(details)
				and not top_left.intersects(details),
				"%s: 상단 좌측 런 트랙·중앙 턴 순서·우측 유닛 카드가 서로 겹치지 않음" % size)
			_check(order_scroll.position.x > top_left.end.x and order_scroll.end.x < details.position.x,
				"%s: 턴 순서 띠는 상단 중앙에 배치됨 %s / %s / %s" % [size, top_left, order_scroll, details])
			# 숨은 예측은 배치되지 않아 옛 자리에 남는다.
			_check(not hud.preview_label.visible or not (hud.get_node("UnitDetails/UnitPanel") as Control).get_global_rect().intersects(
				hud.preview_label.get_global_rect()), "유닛 정보와 공격 예측은 겹치지 않음")
			var skills: Rect2 = (hud.get_node("Skills") as Control).get_global_rect()
			var end_turn: Rect2 = hud.end_button.get_global_rect()
			var combat_log: Rect2 = (hud.get_node("CombatLog") as Control).get_global_rect()
			_check(not skills.intersects(end_turn) and not skills.intersects(details)
				and end_turn.position.x - skills.end.x >= float(CombatTurnHud.DOCK_SAFETY_GAP),
				"%s: 스킬 독과 턴 종료는 12px 이상 떨어지고 유닛 정보와 겹치지 않음 (gap=%.1f)" % [
					size, end_turn.position.x - skills.end.x])
			_check(not combat_log.intersects(skills) and not combat_log.intersects(details)
				and not combat_log.intersects(end_turn) and not end_turn.intersects(details),
				"%s: 전투 로그·턴 종료·스킬 독·유닛 정보는 서로 겹치지 않음" % size)
			# #618: 맵 중앙 영역 C(#555)는 F(화면 가운데에서 위로 20)를 가운데로 한 128×64다. 어떤 HUD도 C와 겹치지 않는다.
			var center_area: Rect2 = Rect2(area.get_center() - Vector2(0, 20) - Vector2(64, 32), Vector2(128, 64))
			if size == Vector2i(1280, 720):
				_check(center_area == Rect2(256, 128, 128, 64), "640×360의 맵 중앙 영역 C는 (256, 128, 128, 64): %s" % center_area)
			_check(hud.stand_button.get_global_rect().size.y > 0 and hud.stand_button.get_global_rect().end.x > area.size.x * 0.5,
				"%s: 숨긴 일어나기 버튼도 오른쪽 아래 자리를 가짐 %s" % [size, hud.stand_button.get_global_rect()])
			var center_hud: Array[Rect2] = [top_left, order_scroll, details, combat_log, skills, end_turn,
				hud.preview_label.get_global_rect(), hud.stand_button.get_global_rect()]
			for rect: Rect2 in center_hud:
				_check(not rect.intersects(center_area), "%s %s: HUD가 맵 중앙 영역 C와 겹치지 않음 %s / %s" % [size, kind, rect, center_area])
			# 아래 HUD는 화면 아래 절반 안에 두어 지도 가운데를 가리지 않는다.
			for bottom: Rect2 in [skills, combat_log, end_turn]:
				_check(bottom.position.y >= area.size.y * 0.5, "%s %s: 아래 HUD 높이 제한 %s" % [size, kind, bottom])
			# 1줄 스킬 독: 행동·보조 행동·반응 그룹이 모두 같은 가로 줄(같은 y)에 왼쪽부터 배치된다.
			var groups: Array = (hud.get("_containers") as Array).filter(func(box: Control) -> bool: return box.visible)
			_check(groups.size() == 3, "%s: 보이는 자원 그룹 수 3개" % kind)
			for index: int in range(1, groups.size()):
				var prev_box: Rect2 = (groups[index - 1] as Control).get_global_rect()
				var curr_box: Rect2 = (groups[index] as Control).get_global_rect()
				_check(is_equal_approx(curr_box.position.y, prev_box.position.y)
					and curr_box.position.x >= prev_box.end.x + float(CombatTurnHud.GROUP_GAP) - 0.5,
					"%s %s: 그룹 %d는 앞 그룹 오른쪽(%dpx 간격), 같은 가로 줄" % [size, kind, index, CombatTurnHud.GROUP_GAP])
			var badges: Dictionary = hud.get("_badges")
			var costs: Dictionary = hud.get("_costs")
			for action: String in badges:
				var badge: Label = badges[action] as Label
				var cost_box: Control = costs[action] as Control
				if badge.is_visible_in_tree() and cost_box.is_visible_in_tree():
					_check(badge.size.y <= 15 and not badge.get_global_rect().intersects(cost_box.get_global_rect()),
						"크기 변경 후 배지와 복합 비용 기호 분리: " + action)
	# 펼친 유닛 카드와 펼친 전투 로그도 겹치지 않는다.
	root.size = Vector2i(1280, 720)
	await process_frame
	_reset_units()
	hud.set_stats_expanded(true)
	hud.set_log_expanded(true)
	units[2].aegisal_left = 12
	units[2].is_stunned = true
	units[2].overloaded = true
	actions.apply_status(units[1], units[2], "burn")
	actions.apply_status(units[0], units[2], "poison")
	_check(battle.call("preview_enemy", units[2]), "긴 유닛 정보 fixture: 아군 턴의 적 미리보기")
	hud.preview_label.text = "명중률 37.5% · 유리\n고지대, 기절한 대상, 애기살, 옆에 적"
	await process_frame
	await process_frame
	_check(hud.unit_label.text == units[2].get_display_name() and "기절" in hud.status_text()
		and "화상1" in hud.status_text() and "독1" in hud.status_text()
		and "과부하" in hud.status_text() and "애기살 12발" in hud.status_text(),
		"긴 유닛 정보 fixture: 대상의 상태 줄 표시: " + hud.status_text())
	_check(not (hud.get_node("UnitDetails") as Control).get_global_rect().intersects(
		(hud.get_node("CombatLog") as Control).get_global_rect()),
		"펼친 유닛 정보와 펼친 전투 로그는 겹치지 않음: %s / %s" % [
			(hud.get_node("UnitDetails") as Control).get_global_rect(), (hud.get_node("CombatLog") as Control).get_global_rect()])
	hud.set_stats_expanded(false)
	hud.set_log_expanded(false)
	units[2].status_effects.clear()
	units[2].overloaded = false
	_reset_units()
	await _test_skill_panel_fixed()


# 640×360 하단 1줄 스킬 독 픽셀 예산 계산(#910).
func _test_dock_budget() -> void:
	print("TST _test_dock_budget %d" % Time.get_ticks_msec())
	_check(CombatTurnHud.dock_body_width([1, 5, 8, 1]) == 468, "최악 15칸(1+5+8+1) 독 본체 폭은 정확히 468px")
	_check(CombatTurnHud.dock_body_width([1, 6, 8, 1]) == 498, "상한 16칸(1+6+8+1) 독 본체 폭은 정확히 498px")
	for who: CombatUnit in [units[0], units[1]]:
		var total_slots: int = 0
		for passive: String in CombatActionRules.PASSIVES:
			if CombatActionRules.belongs_to(who, passive):
				total_slots += 1
		for group: Array in CombatActionRules.GROUPS:
			for action: String in group:
				if CombatActionRules.belongs_to(who, action):
					total_slots += 1
		_check(total_slots <= CombatTurnHud.DOCK_MAX_SLOTS, "%s 전체 슬롯 %d개 <= 상한 %d개" % [
			who.get_display_name(), total_slots, CombatTurnHud.DOCK_MAX_SLOTS])


# 하단 1줄 스킬 독은 최악 구성(궁수 물약+기름병+유유자적)에서도 28×28 고정, 전체 높이 49px, 턴 종료와 12px 이상 떨어진다(#910).
func _test_skill_panel_fixed() -> void:
	print("TST _test_skill_panel_fixed %d" % Time.get_ticks_msec())
	_test_dock_budget()
	_reset_units()
	var skills: Control = hud.get_node("Skills") as Control
	var dock_body: Control = hud.get("_dock_body") as Control
	var archer: CombatUnit = units[1]
	var warrior: CombatUnit = units[0]
	archer.potions.assign(["healing_potion", "oil_bottle"])
	archer.armor = actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await process_frame
		await process_frame
		for who: CombatUnit in [warrior, archer]:
			turns.select_unit(who)
			battle.call("_update_turn_ui")
			await process_frame
			await process_frame
			var dock_rect: Rect2 = skills.get_global_rect()
			var body_rect: Rect2 = dock_body.get_global_rect()
			var end_rect: Rect2 = hud.end_button.get_global_rect()
			_check(is_equal_approx(body_rect.size.y, float(CombatTurnHud.DOCK_BODY_HEIGHT))
				and is_equal_approx(dock_rect.size.y, float(CombatTurnHud.DOCK_TOTAL_HEIGHT)),
				"%s %s: 독 본체 높이 32px·전체 높이 49px (%s / %s)" % [size, who.get_display_name(), body_rect, dock_rect])
			_check(skills.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.action_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE
				and dock_body.mouse_filter == Control.MOUSE_FILTER_STOP, "이름표 사이의 빈 자리는 전장 클릭을 막지 않고 독 본체는 막음")
			_check_dock_tabs("%s %s" % [size, who.get_display_name()], dock_rect)
			_check(end_rect.position.x - dock_rect.end.x >= float(CombatTurnHud.DOCK_SAFETY_GAP),
				"%s %s: 독 오른쪽 끝과 턴 종료 간격 12px 이상 (%.1f)" % [size, who.get_display_name(), end_rect.position.x - dock_rect.end.x])
			_check(hud.get_global_rect().encloses(dock_rect)
				and not dock_rect.intersects((hud.get_node("CombatLog") as Control).get_global_rect())
				and not dock_rect.intersects(end_rect),
				"%s %s: 1줄 스킬 독은 화면 안이며 로그·턴 종료와 겹치지 않음" % [size, who.get_display_name()])
		# 궁수 최악 구성: 모든 보이는 버튼이 같은 y, 고정 28×28, 아이콘 24 유지.
		turns.select_unit(archer)
		battle.call("_update_turn_ui")
		await process_frame
		await process_frame
		var action_slots: Array[Button] = hud.get("_action_slots")
		var fits: bool = action_slots.size() >= 13
		for button: Button in action_slots:
			fits = (fits and is_equal_approx(button.global_position.y, action_slots[0].global_position.y)
				and button.size == Vector2(CombatTurnHud.SLOT_SIZE, CombatTurnHud.SLOT_SIZE)
				and button.get_theme_constant("icon_max_width") == CombatActionRules.ICON_SIZE)
		_check(fits, "%s: 최악 궁수 스킬 독은 단일 가로 줄, 28×28 고정, 아이콘 24 유지 (count=%d)" % [size, action_slots.size()])
	archer.potions.clear()
	archer.armor = {}
	root.size = Vector2i(1280, 720)
	await process_frame
	_reset_units()
	turns.select_unit(warrior)
	battle.call("_update_turn_ui")
	await process_frame


func _test_high_ground_guidance() -> void:
	print("TST _test_high_ground_guidance %d" % Time.get_ticks_msec())
	_reset_units()
	turns.select_unit(units[1])
	units[1].cell = Vector2i(4, 4)
	units[2].cell = Vector2i(7, 4)
	units[2].is_stunned = true
	units[3].cell = Vector2i(4, 5)
	actions.grid.heights = {units[1].cell: 2, units[3].cell: 1}
	battle.call("preview_enemy", units[2])
	_check(" · 유리\n" in hud.preview_label.text and "기절한 대상" in hud.preview_label.text
		and "고지대" in hud.preview_label.text and "옆에 적" in hud.preview_label.text,
		"고지대·기절 유리 둘이 주변 적 불리 하나보다 많아 실제 HUD에서 유리와 세 원인을 표시")
	units[3].is_stunned = true
	battle.call("preview_enemy", units[2])
	_check(" · 유리\n" in hud.preview_label.text and "상쇄" not in hud.preview_label.text,
		"고지대·기절 두 유리만 있을 때는 상쇄로 잘못 표시하지 않음")
	actions.grid.heights.clear()


## 환경요소 6장: 물 위 공격자의 명중률 미리보기에 불리와 `물 위: 불리`를 보이고, 고지대와 겹치면 상쇄로 보인다.
func _test_water_guidance() -> void:
	print("TST _test_water_guidance %d" % Time.get_ticks_msec())
	_reset_units()
	turns.select_unit(units[1])
	units[1].cell = Vector2i(4, 4)
	units[2].cell = Vector2i(7, 4)
	units[3].cell = Vector2i(9, 9)
	var saved_water: Array[Vector2i] = actions.grid.water_cells.duplicate()
	actions.grid.water_cells.assign([units[1].cell])
	battle.call("preview_enemy", units[2])
	_check(" · 불리\n" in hud.preview_label.text and "물 위: 불리" in hud.preview_label.text,
		"물 위 궁수의 명중률 미리보기에 불리와 요인 표시: " + hud.preview_label.text)
	actions.grid.heights = {units[1].cell: 2}
	battle.call("preview_enemy", units[2])
	_check("유리/불리 상쇄" in hud.preview_label.text and "고지대" in hud.preview_label.text
		and "물 위: 불리" in hud.preview_label.text, "고지대와 물 위가 겹치면 상쇄와 두 요인: " + hud.preview_label.text)
	actions.grid.heights.clear()
	actions.grid.water_cells.assign(saved_water)


func _test_guidance() -> void:
	print("TST _test_guidance %d" % Time.get_ticks_msec())
	_reset_units()
	units[0].cell = Vector2i(1, 1)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(3, 1)
	units[3].cell = Vector2i(9, 9)
	units[2].reaction_left = 0
	units[0].movement_left = 2
	battle.call("_update_turn_ui")
	var buttons: Dictionary = hud.get("_actions")
	_check(not hud.has_node("ActionHelp") and not hud.has_node("InputHint"),
		"좌측 고정 설명과 우측 조작 안내 제거")
	_check("상자: 부술 수 있음" in hud.action_tooltip_text("attack")
		and "지금 사용 불가" in hud.action_tooltip_text("attack"),
		"공격 버튼 호버에 효과와 사용 불가 이유 유지")
	_check("아군: 판정 없이 밀려남" in hud.action_tooltip_text("shove"),
		"밀치기 호버에 아군 무판정 안내")
	units[0].potions.assign(["healing_potion"])
	battle.call("_update_turn_ui")
	await _hover((buttons["potion"] as Button))
	_check(hud.action_tooltip_text("potion") ==
		"회복 물약\n회복량: 최대 HP를 넘지 않음\n지금 사용 불가: HP가 이미 최대\n사거리: 자신\n회복: 2d4+2",
		"비활성 물약은 이름·효과·사거리·회복·이유를 표시")
	_test_hover_order_and_colors()
	var potion_tip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	_check(_shows_card(potion_tip, "potion") and "지금 사용 불가: HP가 이미 최대" in potion_tip.shown_text(),
		"실제 호버 설명은 이름·소개와 사용 불가 이유를 보인다: " + potion_tip.shown_text())
	units[0].potions.assign([])
	for action: String in buttons:
		var icon_button: Button = buttons[action] as Button
		var ally_action: bool = CombatActionRules.belongs_to(units[0], action) or CombatActionRules.belongs_to(units[1], action)
		_check(icon_button.text.is_empty() and (icon_button.icon != null or not ally_action)
			and icon_button.icon == CombatActionRules.icon_of(action, units[0])
			and icon_button.accessibility_name == CombatActionRules.NAMES[action],
			"스킬 버튼은 이름 대신 아이콘 표시: " + action)
	_check("사거리: 주변 1칸\n명중: 힘 d20\n피해: 힘 d20" in hud.action_tooltip_text("attack"),
		"전사 공격 호버에 사거리·힘 d20 피해·명중굴림 표시")
	units[0].weapon = {"stats": {"attack_bonus": 1, "damage_bonus": 2}}
	battle.call("_update_turn_ui")
	_check("명중: 힘 d20 +1\n피해: 힘 d20+2" in hud.action_tooltip_text("attack")
		and "명중: 힘 d20 +1\n피해: 힘 d20+2" in hud.action_tooltip_text("opportunity"),
		"현재 장비의 피해·공격 가산을 호버에 반영")
	units[0].weapon = {}
	battle.call("_update_turn_ui")
	for title: Label in hud.get("_titles"):
		_check(title.tooltip_text.is_empty(), "자원 제목에 호버 설명 없음: " + title.text)
	var header: Control = hud.get("_dock_header") as Control
	var tabs: Array[Rect2] = []
	tabs.assign((header.call("tab_rects") as Dictionary).values())
	_check(header.mouse_filter == Control.MOUSE_FILTER_STOP and tabs.size() >= 3
		and tabs.all(func(tab: Rect2) -> bool: return header.call("_has_point", tab.get_center())),
		"스킬 독 위 이름표를 눌러도 가려진 전장 칸이 눌리지 않음")
	var gap: Vector2 = Vector2((tabs[0].end.x + tabs[1].position.x) * 0.5, tabs[0].get_center().y)
	_check(tabs[1].position.x - tabs[0].end.x > 4.0 and not header.call("_has_point", gap),
		"이름표 사이의 빈 자리는 포인터 입력을 전장에 넘김: %s" % [tabs])
	units[0].action_capacity = 3
	units[0].bonus_action_capacity = 2
	units[0].reaction_capacity = 2
	units[0].action_left = 3
	units[0].bonus_action_left = 2
	units[0].reaction_left = 2
	battle.call("_update_turn_ui")
	var titles: Array = hud.get("_titles")
	_check(titles[0].text == "행동 ●●●" and titles[1].text == "보조 행동 ▲▲"
		and titles[2].text == "반응 ◆◆", "여러 자원은 개수만큼 마크 표시")
	for resource: CombatUnit.TurnResource in CombatUnit.TurnResource.values():
		units[0].spend_resource(resource)
	battle.call("_update_turn_ui")
	_check(titles[0].text == "행동 ●●○" and titles[1].text == "보조 행동 ▲△"
		and titles[2].text == "반응 ◆◇", "일부 자원을 써도 전체 마크 수 유지")
	units[0].action_left = 0
	units[0].bonus_action_left = 0
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	_check(titles[0].text == "행동 ○○○" and titles[1].text == "보조 행동 △△"
		and titles[2].text == "반응 ◇◇", "전부 소비하면 가진 개수만큼 빈 마크 유지")
	units[0].refill_turn_resources()
	battle.call("_update_turn_ui")
	_check(titles[0].text == "행동 ●●●" and titles[0].tooltip_text.is_empty(),
		"자원 회복은 같은 개수의 마크를 다시 채움")
	units[0].action_capacity = 1
	units[0].bonus_action_capacity = 1
	units[0].reaction_capacity = 1
	units[0].refill_turn_resources()
	units[0].movement_left = 2
	battle.call("_update_turn_ui")
	var portraits: Dictionary = hud.get("_portraits")
	for unit: CombatUnit in portraits:
		var portrait: Button = portraits[unit] as Button
		_check(portrait.text.is_empty() and portrait.accessibility_name == unit.get_display_name()
			and portrait.tooltip_text.split("\n")[0] == unit.get_display_name() and "순서 굴림" not in portrait.tooltip_text,
			"초상 글자 제거, 호버는 이름으로 시작하고 순서 굴림 계산식은 없음")
	await battle.call("_select_move_cell", Vector2i(2, 1))
	var cells: Array[Vector2i] = battle.get("movement_cells")
	_check(cells.has(Vector2i(2, 1)) and not cells.has(units[2].cell)
		and not cells.has(Vector2i(5, 1)) and not cells.has(units[0].cell),
		"이동 가능 범위는 남은 이동·점유 칸·현재 칸을 반영")
	_check(hud.preview_label.text.is_empty() and not hud.preview_label.visible
		and "%d/%d" % [units[0].movement_left, units[0].get_movement()] in hud.vitals_label.text and units[2].is_previewed,
		"이동 설명·남은 이동은 제거하고 도착 시 공격 대상 테두리 유지")
	_check(units[0].cell == Vector2i(1, 1) and units[0].movement_left == 2 and units[0].action_left == 1
		and not actions.can_target(units[0], units[2], "attack")
		and actions.can_target(units[0], units[2], "attack", Vector2i(2, 1)),
		"미리보기는 유닛·자원을 바꾸지 않고 이동 위치에서 같은 공격 판정을 사용")
	units[0].action_left = 0
	battle.call("_update_turn_ui")
	_check(hud.preview_label.text.is_empty() and not units[2].is_previewed
		and not (battle.get("movement_cells") as Array).is_empty(),
		"행동을 써도 이동 범위는 유지, 도착 시 공격 대상은 제거")
	units[0].action_left = 1
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var move_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(2, 1))
	await _click(move_point)
	await _click(move_point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == Vector2i(2, 1) and units[0].cell == Vector2i(1, 1),
		"실제 첫 우클릭은 이동 모드와 경로 확인만 실행")
	await _click(move_point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == Vector2i(2, 1) and units[0].movement_left == 1
		and units[0].action_left == 1 and not (buttons["attack"] as Button).disabled
		and (battle.get("selection") as CombatSelection).selected_action == "attack",
		"실제 이동 후 행동과 공격 버튼 유지")
	_check(not (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty(),
		"이동 후 남은 이동력이 있으면 기본 상태에서 파랑 이동 칸만 유지(#976)")
	var point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	await _click(point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[2] and units[0].action_left == 1,
		"이동 후 적 클릭으로 공격 미리보기")
	actions.dice = _dice_for_miss(units[0])
	await _click(point)
	_check(units[0].action_left == 0 and units[0].movement_left == 1 and units[2].hit_points == 12,
		"같은 적 재클릭은 공격만 소비하고 남은 이동 유지")
	battle.call("_update_turn_ui")
	(buttons["holy_veil"] as Button).pressed.emit()
	var details: String = hud.action_tooltip_text("holy_veil")
	_check("성스러운 장막" in details and "방어막: 건강 d12" in details
		and units[0].bonus_action_left == 1 and units[0].shield_points == 0,
		"자기 대상 스킬 첫 클릭은 실행하지 않고 이름·효과 유지")
	for unit: CombatUnit in [units[0], units[1]]:
		turns.select_unit(unit)
		battle.call("_update_turn_ui")
		for action: String in CombatActionRules.NAMES:
			var button: Button = buttons[action] as Button
			if not button.visible:
				continue
			var hp: int = unit.hit_points
			var uses: Array[int] = [unit.action_left, unit.bonus_action_left, unit.shield_points]
			await _hover(button)
			_check(_shows_card(hud.get("_tooltip") as HoverTooltip, action),
				"활성·비활성 버튼의 실제 호버 설명: " + action)
			var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
			_check(hud.get_global_rect().encloses(tooltip.get_global_rect())
				and not tooltip.get_global_rect().intersects((hud.get_node("Skills") as Control).get_global_rect())
				and not tooltip.get_global_rect().intersects((hud.get_node("CombatLog") as Control).get_global_rect())
				and tooltip.z_index > (hud.get_node("Skills") as Control).z_index,
				"호버 전체 설명은 화면 안에서 스킬 패널·전투 로그를 가리지 않음: " + action)
			_check(_in_left_column(tooltip.get_global_rect(), hud.get_global_rect().size),
				"마우스 호버 설명도 왼쪽 열(최대 폭 248)이고 중앙 영역과 겹치지 않음: %s %s" % [action, tooltip.get_global_rect()])
			_check(hud.action_tooltip_text(action).begins_with(CombatActionRules.NAMES[action] + "\n"),
				"호버에 동작 이름 유지: " + action)
			var removed_hints: Array[String] = ["비용", "막당 ", "횟수 제한", "\n보유 물약", "오른쪽 기호",
				"위 숫자", "좌클릭", "같은 버튼", "버튼으로 실행", "확인 창", "묻습니다"]
			# 복합 비용 스킬만 함께 소비하는 자원을 호버에 보인다.
			if action in CombatActionRules.EXTRA_COSTS:
				removed_hints.erase("비용")
				_check("\n" + CombatActionRules.cost_text(action) in hud.action_tooltip_text(action),
					"복합 비용 스킬 호버에 비용 표시: " + action)
			if action in CombatActionRules.USES_PER_COMBAT:
				_check("\n전투마다 %d회 · %d회 남음" % [CombatActionRules.USES_PER_COMBAT[action], CombatActionRules.uses_left(unit, action)] in hud.action_tooltip_text(action),
					"전투마다 횟수 스킬 호버에 남은 횟수 표시: " + action)
			if action == "firework_arrow":
				removed_hints.erase("막당 ")
				_check("\n막당 1회 · %d회 남음" % CombatActionRules.uses_left(unit, action) in hud.action_tooltip_text(action),
					"막당 횟수 스킬 호버에 남은 횟수 표시: " + action)
			for removed: String in removed_hints:
				_check(removed not in hud.action_tooltip_text(action), "호버에서 안내 제거: %s / %s" % [action, removed])
			_check(unit.hit_points == hp and [unit.action_left, unit.bonus_action_left, unit.shield_points] == uses,
				"호버는 동작 실행·자원 소비 없음: " + action)
	_check("사거리: 주변 1칸\n명중: 힘 d6\n피해: 힘 d6" in hud.action_tooltip_text("bow_bash")
		and "사거리: 1~4칸\n명중: 솜씨 d20\n피해: 솜씨 d20" in hud.action_tooltip_text("attack")
		and "내성: 대상의 힘 DC 4, 성공하면 버팀" in hud.action_tooltip_text("shove"),
		"궁수 활 후려치기 호버에 힘 d6과 밀침, 기본 공격 사거리 1~4, 밀치기 호버에 대상의 힘 내성과 DC 표시")
	await _test_focus_tooltips(buttons)
	await _test_tooltip_column(buttons)
	# 비활성 버튼은 비용 소진·횟수 소진·효과 없음의 이유를 호버에 유지한다.
	turns.select_unit(units[0])
	units[0].action_left = 0
	units[0].cross_slash_left = 0
	units[0].potions.assign(["healing_potion"])
	battle.call("_update_turn_ui")
	_check("행동을 이미 씀" in hud.action_tooltip_text("attack")
		and "이번 전투의 횟수를 모두 씀" in hud.action_tooltip_text("cross_slash")
		and "HP가 이미 최대" in hud.action_tooltip_text("potion"),
		"사용 불가 이유는 비활성 버튼 호버에 유지")
	units[0].cross_slash_left = 1
	units[0].potions.assign([])
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	_check("반응을 이미 씀" in hud.action_tooltip_text("opportunity"),
		"반응을 이미 썼으면 이유 표시")
	units[0].reaction_left = 1
	turns.select_unit(units[1])
	turns.end_turn()
	turns.end_turn()
	battle.call("_update_turn_ui")
	_check(not turns.current_unit.is_ally and (buttons["opportunity"] as Button).is_visible_in_tree()
		and "지금 사용 불가" not in hud.action_tooltip_text("opportunity"),
		"적 턴에도 남은 반응에 아군 자기 턴 제한을 안내하지 않음")
	actions.busy = true
	battle.call("_update_turn_ui")
	_check("지금 사용 불가" not in hud.action_tooltip_text("opportunity"),
		"적 행동 중의 입력 잠금은 반응 사용을 막지 않음")
	units[0].is_stunned = true
	battle.call("_update_turn_ui")
	_check("기절 상태" in hud.action_tooltip_text("opportunity"),
		"기절한 전사는 반응을 사용할 수 없는 이유 표시")
	units[0].is_stunned = false
	units[0].hit_points = 0
	battle.call("_update_turn_ui")
	_check("전투 불능" in hud.action_tooltip_text("opportunity"),
		"전투 불능 전사의 반응에는 사용 불가 이유 표시")
	units[0].hit_points = units[0].get_max_hit_points()
	actions.busy = false
	await _hover(hud.end_button)


# 키보드·컨트롤러 포커스로도 같은 설명이 화면과 HUD 안, 스킬 패널 위에 뜬다.
func _test_focus_tooltips(buttons: Dictionary) -> void:
	print("TST _test_focus_tooltips %d" % Time.get_ticks_msec())
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var timer: Timer = hud.get("_tooltip").get("_timer") as Timer
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	units[0].potions.assign(["healing_potion"])
	battle.call("_update_turn_ui")
	var hovered: Button = buttons["potion"] as Button
	await _hover(hovered)
	hovered.grab_focus()
	_check(tooltip.visible and timer.is_stopped(), "호버 중 같은 버튼이 포커스를 받아도 설명을 다시 기다리지 않음")
	hovered.release_focus()
	await _click(hovered.get_global_rect().get_center())
	_check(hovered.has_focus() and not hovered.has_focus(true),
		"클릭 포커스는 숨긴 포커스라 흰 테두리가 선택 금색 테두리를 덮지 않음")
	hovered.release_focus()
	units[0].potions.clear()
	battle.call("_update_turn_ui")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(2560, 1600),
			Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, hud.get_viewport_rect().size)
		for unit: CombatUnit in [units[0], units[1]]:
			turns.select_unit(unit)
			battle.call("_update_turn_ui")
			for action: String in CombatActionRules.NAMES:
				var button: Button = buttons[action] as Button
				if not button.is_visible_in_tree():
					continue
				button.grab_focus()
				await timer.timeout
				await process_frame
				var rect: Rect2 = tooltip.get_global_rect()
				_check(tooltip.visible and _shows_card(hud.get("_tooltip") as HoverTooltip, action)
					and screen.encloses(rect) and hud.get_global_rect().encloses(rect)
					and not rect.intersects((hud.get_node("Skills") as Control).get_global_rect())
					and not rect.intersects((hud.get_node("CombatLog") as Control).get_global_rect()),
					"%s 포커스 호버는 화면·HUD 안, 스킬 패널·전투 로그를 가리지 않음: %s" % [size, action])
				_check(_in_left_column(rect, screen.size) and is_equal_approx(rect.end.y,
					(hud.get_node("Skills") as Control).get_global_rect().position.y - 4.0),
					"%s 포커스 호버는 중앙 영역과 겹치지 않는 왼쪽 열, 아래 끝은 스킬 패널 위 -4: %s %s" % [size, action, rect])
				tooltip.call("_pin")
				var pinned: CombatPinnedCard = tooltip.get("pinned")
				rect = pinned.get_global_rect()
				_check(screen.encloses(rect) and _in_left_column(rect, screen.size)
					and is_equal_approx(rect.end.y, (hud.get_node("Skills") as Control).get_global_rect().position.y - 4.0)
					and (pinned.get("_scroll") as ScrollContainer).vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
					"%s 고정한 설명도 왼쪽 열 안이고 스크롤이 없음: %s %s" % [size, action, rect])
				pinned.close()
				button.release_focus()
				_check(not tooltip.visible, "포커스를 잃으면 설명 숨김: " + action)
	root.size = Vector2i(1280, 720)
	await process_frame


# 평문 설명의 줄 순서(#620)와 초상·상태 설명의 색. 쓸 수 없을 때의 이유는 효과 바로 뒤이고 세부(사거리~횟수)는 그 뒤다.
func _test_hover_order_and_colors() -> void:
	print("TST _test_hover_order_and_colors %d" % Time.get_ticks_msec())
	var unusable: String = hud.action_details(actions, units[0], "potion")
	_check(unusable.contains("회복량: 최대 HP를 넘지 않음\n지금 사용 불가: HP가 이미 최대\n사거리: 자신")
		and unusable.find("지금 사용 불가") < unusable.find("사거리:"),
		"쓸 수 없는 스킬은 사용 불가 이유가 효과 바로 다음 줄: " + unusable)
	var headed: String = HoverTooltip.headed("이름[줄]\n본문 하나\n본문 [둘]")
	_check(headed == "[b][color=#e5a952]이름[lb]줄[rb][/color][/b]\n[color=#f2e9d8]본문 하나\n본문 [lb]둘[rb][/color]",
		"초상·상태 설명은 첫 줄 강조·나머지 본문 색, 괄호는 이스케이프: " + headed)


func _hover(control: Control) -> void:
	await process_frame
	await process_frame
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * control.get_global_rect().get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await create_timer(0.8).timeout


# 초상·패시브 호버도 왼쪽 열에 뜬다(#619). 스킬 설명 창은 폭이 248로 늘 같고 높이만 내용에 따라 다르다.
func _test_tooltip_column(buttons: Dictionary) -> void:
	print("TST _test_tooltip_column %d" % Time.get_ticks_msec())
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var screen: Vector2 = hud.get_global_rect().size
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var order_bottom: float = maxf(
		(hud.get_node("OrderScroll") as Control).get_global_rect().end.y,
		hud.top_left_badge.get_global_rect().end.y)
	var portraits: Dictionary = hud.get("_portraits")
	for unit: CombatUnit in [units[0], units[2]]:
		var portrait: Button = portraits[unit] as Button
		await _hover(portrait)
		var rect: Rect2 = tooltip.get_global_rect()
		_check(tooltip.visible and _has_tooltip(root, portrait.tooltip_text) and _in_left_column(rect, screen)
			and is_equal_approx(rect.position.y, order_bottom + 4.0),
			"초상 호버 설명은 왼쪽 열에서 위 끝이 턴 순서 바 아래 끝 +4: %s %s" % [unit.get_display_name(), rect])
		_check(tooltip.shown_text(true) == HoverTooltip.headed(portrait.tooltip_text),
			"초상 호버는 첫 줄 강조·나머지 본문 색: " + unit.get_display_name())
	# 유유자적을 장착한 궁수의 무빙샷 설명을 확인한다.
	units[1].armor = actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	var passive: Button = (hud.get("_passives") as Dictionary)["moving_shot"] as Button
	_check(passive.is_visible_in_tree(), "궁수를 고르면 moving_shot 패시브 칸이 보임")
	await _hover(passive)
	var passive_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and _shows_card(hud.get("_tooltip") as HoverTooltip, "moving_shot") and _in_left_column(passive_rect, screen)
		and is_equal_approx(passive_rect.end.y, (hud.get_node("Skills") as Control).get_global_rect().position.y - 4.0),
		"패시브 호버 설명도 왼쪽 열에서 아래 끝이 스킬 패널 위 -4: " + str(passive_rect))
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var longest: Button = null
	var shortest: Button = null
	var longest_text: String = ""
	var shortest_text: String = ""
	for action: String in CombatActionRules.NAMES:
		var button: Button = buttons[action] as Button
		if not button.is_visible_in_tree():
			continue
		var text: String = hud.action_tooltip_text(action)
		if longest == null or text.length() > longest_text.length():
			longest = button
			longest_text = text
		if shortest == null or text.length() < shortest_text.length():
			shortest = button
			shortest_text = text
	await _hover(longest)
	var long_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and long_rect.size.x == HoverTooltip.CARD_MAX_WIDTH, "긴 스킬 설명 창의 폭은 248: " + str(long_rect))
	await _hover(shortest)
	var short_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and short_rect.size.x == HoverTooltip.CARD_MAX_WIDTH, "짧은 스킬 설명 창도 폭은 248: " + str(short_rect))
	await _hover(hud.end_button)


# 유닛 패널 상태 줄 14종 개별 호버·포커스 설명, 없음 제외, 클릭 무동작, 왼쪽 열 배치·비겹침(#796).
func _test_unit_panel_status_hover() -> void:
	print("TST _test_unit_panel_status_hover %d" % Time.get_ticks_msec())
	_reset_units()
	hud.set_stats_expanded(true)
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var skills_panel: Control = hud.get_node("Skills") as Control
	# 상태가 없을 때의 `없음`은 호버·포커스 대상에서 제외한다.
	hud.show_unit(units[2])
	await process_frame
	_check(hud.status_text() == "상태: 없음" and hud.status_buttons().is_empty(),
		"#796: 상태가 없으면 `상태: 없음`이고 호버 버튼이 없음: " + hud.status_text())
	# 팔랑크스(인접 아군이 있는 전사 본인 / 전사와 인접한 아군)는 기절 전 상태에서 각각 검증한다.
	var ally: CombatUnit = units[0]
	var saved_cells: Array[Vector2i] = [units[0].cell, units[1].cell]
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	hud.show_unit(ally)
	await process_frame
	var warrior_phalanx: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "팔랑크스 AC +1")
	_check(warrior_phalanx.size() == 1 and "인접한 아군이 있어 AC가 1 오릅니다." in warrior_phalanx[0].tooltip_text,
		"#796: 전사 본인 팔랑크스 AC +1 호버 문구 확인")
	hud.show_unit(units[1])
	await process_frame
	var archer_phalanx: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "팔랑크스 AC +1")
	_check(archer_phalanx.size() == 1 and "인접한 전사 덕분에 AC가 1 오릅니다." in archer_phalanx[0].tooltip_text,
		"#796: 인접 아군 팔랑크스 AC +1 호버 문구 확인")
	# 나머지 아군·적 상태 11종(기절·넘어짐·은신·화상·독·만능팔 대기·애기살·기회 공격 면제·방어막·전투의 함성·산만함)을 검사한다.
	ally.is_stunned = true
	ally.fallen = true
	ally.stealthed = true
	ally.status_effects.append(CombatUnit.StatusEffect.new("burn", units[2], 2))
	ally.status_effects.append(CombatUnit.StatusEffect.new("burn", units[2], 1))
	ally.status_effects.append(CombatUnit.StatusEffect.new("poison", units[2], 4, 4))
	ally.status_effects.append(CombatUnit.StatusEffect.new("poison", units[2], 3, 4))
	ally.pull_cooldown = 1
	ally.aegisal_left = 2
	ally.disengaged = true
	ally.shield_points = 7
	ally.shield_turns = 3
	ally.battle_cry_bonus = 3
	ally.battle_cry_turns = 2
	ally.distracted_turns = 2
	hud.show_unit(ally)
	await process_frame
	var by_label: Dictionary[String, Button] = {}
	for button: Button in hud.status_buttons():
		by_label[button.text] = button
	var expected_snippets: Dictionary[String, String] = {
		"기절": "시전자의 다음 턴 시작에 풀립니다",
		"넘어짐": "민첩 내성굴림이 불리",
		"은신": "대상으로 지정할 수 없습니다",
		"화상2": "중첩마다 피해를 1d4",
		"독2": "건강 내성굴림(DC 4)에 성공하면 첫 독 중첩 1개가 풀립니다",
		"만능팔 대기": "만능팔을 쓸 수 없습니다",
		"애기살 2발": "피해 주사위를 2번",
		"기회 공격 면제": "이번 턴 묶음이 끝나면 풀립니다",
		"방어막 7 (3턴)": "최대 7까지 대신 받습니다",
		"전투의 함성 명중 +3 (2턴)": "모든 명중굴림에 +3",
		"산만함 2턴": "내성굴림과 명중굴림이 불리"
	}
	_check(by_label.size() == expected_snippets.size(),
		"#796: 화상·독을 분리해 11개 개별 호버 항목이 HFlowContainer에 배치됨: %s" % [by_label.keys()])
	for label: String in expected_snippets:
		var button: Button = by_label.get(label) as Button
		_check(button != null and button.get_parent() == hud.status_row
			and expected_snippets[label] in button.tooltip_text,
			"#796: 상태 항목 %s 문구 확인: %s" % [label, "" if button == null else button.tooltip_text])
	# 산만함 2턴 마우스 호버: 상태 줄 바로 아래, HoverTooltip.headed() 형식, 클릭 무동작.
	var distracted_button: Button = by_label["산만함 2턴"]
	var before_action: int = ally.action_left
	var before_bonus: int = ally.bonus_action_left
	var before_selected: String = selection.selected_action
	distracted_button.pressed.emit()
	_check(ally.action_left == before_action and ally.bonus_action_left == before_bonus
		and selection.selected_action == before_selected,
		"#796: 상태 항목을 클릭해도 전투 동작을 실행하지 않음")
	await _hover(distracted_button)
	var hover_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and _has_tooltip(root, distracted_button.tooltip_text)
		and "내성굴림과 명중굴림이 불리" in tooltip.shown_text()
		and tooltip.shown_text(true) == HoverTooltip.headed(distracted_button.tooltip_text)
		and hud.get_global_rect().encloses(hover_rect)
		and is_equal_approx(hover_rect.position.y, hud.status_row.get_global_rect().end.y + 4.0)
		and hover_rect.end.x > distracted_button.get_global_rect().position.x
		and not hover_rect.intersects(skills_panel.get_global_rect()),
		"#796: 산만함 2턴 마우스 호버는 상태 줄 바로 아래에 headed 형식으로 표시: %s" % hover_rect)
	await _hover(hud.end_button)
	# 독(기간 없음)과 보스 전용 3종(과부하 대기/켜짐·기절 면역·밀림 면역)도 검증한다.
	var boss: CombatUnit = CombatUnit.new()
	boss.is_ally = false
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	boss.status_effects.append(CombatUnit.StatusEffect.new("poison", ally, 0, CombatGrounds.POISON_DC))
	hud.show_unit(boss)
	await process_frame
	var boss_buttons: Dictionary[String, Button] = {}
	for button: Button in hud.status_buttons():
		boss_buttons[button.text] = button
	_check("독1(기간 없음)" in boss_buttons and "과부하 대기(HP 20 이하)" in boss_buttons and "기절 면역" in boss_buttons
		and "밀림 면역" in boss_buttons,
		"#796: 보스 상태 줄에 독(기간 없음)·과부하 대기·기절 면역·밀림 면역 표시: %s" % [boss_buttons.keys()])
	var overload_wait_btn: Button = boss_buttons["과부하 대기(HP 20 이하)"]
	_check(overload_wait_btn.tooltip_text == CombatActionRules.overload_text(boss),
		"#796: 과부하 대기 설명은 CombatActionRules.overload_text()를 재사용")
	_check("기절 상태에 걸리지 않습니다" in boss_buttons["기절 면역"].tooltip_text,
		"#796: 기절 면역 설명 포함")
	var previous_poison_tick: int = CombatActionRules.poison_tick_damage
	_check(("중첩마다 피해를 %d" % previous_poison_tick) in boss_buttons["독1(기간 없음)"].tooltip_text,
		"#702: 독 상태 툴팁이 현재 poison_tick_damage(%d)를 표시" % previous_poison_tick)
	CombatActionRules.poison_tick_damage = 3
	hud.show_unit(boss)
	await process_frame
	var updated_poison_buttons: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "독1(기간 없음)")
	_check(updated_poison_buttons.size() == 1
		and "중첩마다 피해를 3" in updated_poison_buttons[0].tooltip_text,
		"#702: poison_tick_damage 변경 후 독 상태 툴팁도 새 수치(3)로 갱신됨")
	CombatActionRules.poison_tick_damage = previous_poison_tick
	# 키보드·컨트롤러 포커스로도 같은 위치에 설명을 띄우고, 6개 해상도에서 화면 안·C/로그 비겹침을 확인한다.
	boss.hit_points = boss.overload_threshold()
	hud.show_unit(boss)
	await process_frame
	var active_overload_btn: Button = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "과부하")[0]
	_check(active_overload_btn.tooltip_text == CombatActionRules.overload_text(boss),
		"#796: 과부하 켜짐 설명도 CombatActionRules.overload_text()를 재사용")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900),
		Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		active_overload_btn.grab_focus()
		await create_timer(0.6).timeout
		var view: Rect2 = hud.get_global_rect()
		var tip_rect: Rect2 = tooltip.get_global_rect()
		_check(tooltip.visible and tooltip.shown_text(true) == HoverTooltip.headed(active_overload_btn.tooltip_text)
			and view.encloses(tip_rect)
			and is_equal_approx(tip_rect.position.y, hud.status_row.get_global_rect().end.y + 4.0),
			"#796 %s: 과부하 포커스 툴팁이 화면 안, 상태 줄 바로 아래: %s" % [size, tip_rect])
		hud.end_button.grab_focus()
		await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	boss.free()
	ally.status_effects.clear()
	ally.fallen = false
	ally.stealthed = false
	ally.pull_cooldown = 0
	ally.disengaged = false
	units[0].cell = saved_cells[0]
	units[1].cell = saved_cells[1]
	hud.set_stats_expanded(false)
	_reset_units()


# 맵 중앙 영역 C(#555): 맵 기준점 F(화면 가운데에서 위로 20)를 가운데로 한 128×64.
func _center_area(screen: Vector2) -> Rect2:
	return Rect2(Vector2(screen.x / 2.0 - 64.0, screen.y / 2.0 - 20.0 - 32.0), Vector2(128, 64))


# 호버 설명이 왼쪽 열(x 8, 폭 248 이하)에 있고 중앙 영역과 겹치지 않는지.
func _in_left_column(rect: Rect2, screen: Vector2) -> bool:
	return is_equal_approx(rect.position.x, 8.0) and rect.size.x <= HoverTooltip.CARD_MAX_WIDTH \
		and not rect.intersects(_center_area(screen))


# 호버 설명이 어절을 잇는 폭 0 글자(HoverTooltip.WORD_JOINER)는 원문에 없으므로 뺀다.
func _plain_rich_text(rtl: RichTextLabel) -> String:
	if not rtl.text.contains("[img"):
		return rtl.get_parsed_text().replace(HoverTooltip.WORD_JOINER, "")
	var stripped: RichTextLabel = RichTextLabel.new()
	stripped.bbcode_enabled = true
	var re: RegEx = RegEx.new()
	re.compile("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")
	stripped.text = re.sub(rtl.text, "", true)
	var plain: String = stripped.get_parsed_text().replace(HoverTooltip.WORD_JOINER, "")
	stripped.free()
	return plain


func _has_tooltip(node: Node, text: String) -> bool:
	if node is Label and node.text == text and node.is_visible_in_tree():
		return true
	# 호버 설명은 수치 색·인라인 능력치 아이콘을 위해 RichTextLabel이며, 태그와 [img]를 뺀 원문으로 비교한다.
	if node is RichTextLabel and _plain_rich_text(node as RichTextLabel) == text and node.is_visible_in_tree():
		return true
	for child: Node in node.get_children(true):
		if _has_tooltip(child, text):
			return true
	return false


func _test_results() -> void:
	print("TST _test_results %d" % Time.get_ticks_msec())
	for unit: CombatUnit in units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	_check(hud.get_node("Result").visible and hud.result_label.text == "승리", "전멸시 승리 창")
	_check(not battle.progress.rewards.is_empty(), "실제 승리 신호에서 드랍 생성")
	var before: int = turns.round_number
	var ally_hp: Array[int] = [units[0].hit_points, units[1].hit_points]
	hud.end_button.pressed.emit()
	hud.unit_selected.emit(units[1])
	_check(turns.round_number == before and hud.end_button.disabled, "전투 종료 입력 잠금")
	hud.result_button.pressed.emit()
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	preparation.continue_button.pressed.emit()
	preparation.discard_dialog.confirmed.emit()
	await process_frame
	await process_frame
	battle = current_scene.get_node("Battle") as Node2D
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(units.size() == 3 and turns.ordered_units.size() == 3
		and not hud.get_node("Result").visible and hud.progress_label.text == "1막 · 2스테이지",
		"승리 뒤 보상·정비 종료로 다음 스테이지 진입")
	for index: int in range(2):
		_check(units[index].hit_points == ally_hp[index] and units[index].potions.size() == 0,
			"같은 막은 HP를 유지하고 물약을 지급하지 않음")
	for unit: CombatUnit in units:
		if unit.is_ally:
			actions.incapacitate(unit)
	battle.call("_update_turn_ui")
	_check(hud.get_node("Result").visible and hud.result_label.text == "패배", "아군 전멸시 패배 창")


## 마우스를 멈춘 채 상태·카메라·유닛이 바뀌면 상태 아이콘 설명도 따라 바뀐다. 겹치면 앞에 그려진 유닛의 것이다(#986).
func _test_status_hover_refresh() -> void:
	print("TST _test_status_hover_refresh %d" % Time.get_ticks_msec())
	var tip: Control = hud.get_node("StatusTooltip") as Control
	var unit: CombatUnit = units[2]
	var was_stunned: bool = unit.is_stunned
	unit.is_stunned = false
	unit.shield_points = 4
	unit.shield_turns = 3
	_check(unit.get_status_icons().size() == 1 and unit.get_status_icons()[0]["id"] == "shield", "전제: 방어막 아이콘 하나")
	var icon: Rect2 = unit.get_status_layout(unit.get_status_icons())[0]["rect"]
	var point: Vector2 = unit.get_global_transform_with_canvas() * icon.get_center()
	await _hover_point(point)
	await _hover_point(point)
	await create_timer(0.6).timeout
	var before: String = hud.status_tip_text()
	_check(tip.visible and before.begins_with("방어막"), "전제: 방어막 설명이 뜸: %s" % before)
	unit.shield_points = 2
	battle._process(0.0)
	_check(tip.visible and hud.status_tip_text() != before
		and hud.status_tip_text() == unit.get_status_icons()[0]["tooltip"],
		"마우스를 멈춰도 바뀐 상태를 다시 기다리지 않고 보임: %s" % hud.status_tip_text())
	# 같은 자리에 겹친 두 유닛은 units 순서와 상관없이 나중에 그려진 유닛을 고른다.
	var other: CombatUnit = units[3]
	var saved_position: Vector2 = other.position
	var saved_offset: float = other.floor_offset_y
	other.stealthed = true
	for offset: int in [-1, 1]:
		other.position = unit.position + Vector2(0, offset)
		other.floor_offset_y = unit.floor_offset_y + unit.get_status_label_y() - other.get_status_label_y() - offset
		battle._process(0.0)
		_check(hud.status_tip_text().begins_with("은신" if offset > 0 else "방어막"),
			"겹친 아이콘은 앞에 그려진 유닛의 설명(%d): %s" % [offset, hud.status_tip_text()])
	other.stealthed = false
	other.position = saved_position
	other.floor_offset_y = saved_offset
	battle._process(0.0)
	_check(hud.status_tip_text().begins_with("방어막"), "겹친 유닛이 비키면 남은 유닛의 설명")
	unit.position.x += 64.0
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty() and not tip.visible, "아이콘이 마우스 밑을 떠나면 설명이 사라짐")
	unit.position.x -= 64.0
	battle._process(0.0)
	_check(hud.status_tip_text().begins_with("방어막") and not tip.visible, "아이콘이 돌아오면 설명을 새로 기다림")
	await create_timer(0.6).timeout
	_check(tip.visible, "돌아온 아이콘의 설명이 다시 뜸")
	# 화면이 흔들려 아이콘이 잠깐 밀려도 설명은 그대로다(#982).
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	GameSettings.shake_enabled = true
	camera.shake(2)
	GameSettings.shake_enabled = false
	unit.position.x += 64.0
	_check(camera.shake_offset() != Vector2i.ZERO, "전제: 화면이 흔들리는 중")
	battle._process(0.0)
	_check(tip.visible and hud.status_tip_text().begins_with("방어막"), "흔들리는 동안 설명이 사라지지 않음")
	unit.position.x -= 64.0
	camera._shake_strength = 0
	# HUD나 정비 화면이 마우스를 가리면 설명을 숨긴다.
	var cover: Control = Control.new()
	hud.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _hover_point(point + Vector2.ONE)
	await _hover_point(point)
	_check(hud.status_tip_text().is_empty(), "HUD가 가린 아이콘은 설명을 띄우지 않음")
	cover.free()
	await _hover_point(point + Vector2.ONE)
	await _hover_point(point)
	_check(hud.status_tip_text().begins_with("방어막"), "전제: 정비 화면을 열기 전 설명")
	var preparation: CanvasItem = battle.get("preparation") as CanvasItem
	preparation.visible = true
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty(), "정비 화면이 열리면 설명이 사라짐")
	preparation.visible = false
	battle._process(0.0)
	_check(hud.status_tip_text().begins_with("방어막"), "마우스가 그대로면 정비 화면이 닫힌 뒤 설명이 돌아옴")
	# 전투가 마우스 이동을 받지 못하는 창에서 마우스를 옮기면, 창이 닫힌 뒤 옛 자리의 설명을 띄우지 않는다.
	var away: Vector2 = point + Vector2(0, 60)
	var saved_kind: String = actions.pending_kind
	var pause: InputEventAction = InputEventAction.new()
	pause.action = "pause"
	pause.pressed = true
	var windows: Dictionary[String, Array] = {
		"정비 화면": [func() -> void: preparation.visible = true, func() -> void: preparation.visible = false],
		"반응 창": [func() -> void: hud.show_reaction("counter", "반격?"), func() -> void: hud.hide_reaction()],
		"반사신경 안내": [
			func() -> void:
				actions.pending_kind = "reflex"
				hud.show_reaction("reflex", "칸 선택"),
			func() -> void:
				actions.pending_kind = saved_kind
				hud.hide_reaction()],
		"일시정지": [func() -> void: battle._input(pause), func() -> void: battle.pause_menu.close()],
	}
	for window: String in windows:
		await _hover_point(point + Vector2.ONE)
		await _hover_point(point)
		_check(hud.status_tip_text().begins_with("방어막"), "전제: %s 전 설명" % window)
		windows[window][0].call()
		battle._process(0.0)
		await _hover_point(away)
		windows[window][1].call()
		await process_frame
		battle._process(0.0)
		_check(hud.status_tip_text().is_empty() and not paused, "%s에서 옮긴 마우스의 옛 자리에 설명이 뜨지 않음: %s" % [
			window, hud.status_tip_text()])
	# 창이 떠 있는 동안 상태가 바뀌고 마우스를 움직이지 않은 채 닫혀도 지금 상태의 설명이 새로 뜬다.
	await _hover_point(point + Vector2.ONE)
	await _hover_point(point)
	hud.show_reaction("counter", "반격?")
	await process_frame
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty(), "반응 창이 가리면 설명을 비움")
	unit.shield_points = 1
	hud.hide_reaction()
	await process_frame
	battle._process(0.0)
	await create_timer(0.6).timeout
	_check(tip.visible and hud.status_tip_text() == unit.get_status_icons()[0]["tooltip"],
		"창이 닫히면 마우스를 움직이지 않아도 지금 상태의 설명이 뜸: %s" % hud.status_tip_text())
	unit.shield_points = 0
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty(), "상태가 풀리면 설명이 사라짐")
	unit.shield_turns = 0
	unit.is_stunned = was_stunned


## 반응을 UI 밖에서 직접 결정해도 열린 반응 창이 닫힌다(#840).
func _test_reaction_closed_by_direct_resolve() -> void:
	print("TST _test_reaction_closed_by_direct_resolve %d" % Time.get_ticks_msec())
	actions.pending_reactor = units[1]
	actions.pending_kind = "opportunity"
	actions.reaction_requested.emit("opportunity", "직접 결정 확인")
	_check(hud.is_reaction_open(), "반응 창이 열림")
	_check(actions.resolve_reaction(false) and not hud.is_reaction_open(),
		"UI 밖에서 반응을 직접 결정하면 반응 창도 닫힘")
	actions.pending_kind = ""


## #840: 스킬 바 설명 본문은 갱신 때 만들지 않고 호버·포커스·action_tooltip_text 때 만든다. 낡으면 한 번만 다시 만든다.
func _test_action_tooltip_lazy() -> void:
	print("TST _test_action_tooltip_lazy %d" % Time.get_ticks_msec())
	var saved_cells: Array = units.map(func(unit: CombatUnit) -> Vector2i: return unit.cell)
	_reset_units()
	units[0].cell = Vector2i(1, 1)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(2, 1)
	units[3].cell = Vector2i(9, 9)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var buttons: Dictionary = hud.get("_actions")
	var attack: Button = buttons["attack"] as Button
	_check(attack.visible and attack.tooltip_text == CombatActionRules.NAMES["attack"],
		"갱신 직후 스킬 버튼 설명은 이름만 두고 본문을 만들지 않음: " + attack.tooltip_text)
	# 고른 동작이 없을 때는 호버가 맵에 외곽선을 그리므로 그 뜻을 끝에 덧붙인다(대각 이동 문서 1-7).
	var expected: String = (CombatActionRules.NAMES["attack"] + "\n" + hud.action_details(actions, units[0], "attack")
		+ "\n맵의 주황 선은 이동한 뒤에 닿는 거리입니다.")
	_check(hud.action_tooltip_text("attack") == expected and attack.tooltip_text == expected,
		"action_tooltip_text는 이름 + action_details + 외곽선 안내를 만들어 둠: " + hud.action_tooltip_text("attack"))
	_check(hud.action_tooltip_text("attack") == expected and (buttons["shove"] as Button).tooltip_text == CombatActionRules.NAMES["shove"],
		"한 번 만든 설명은 그대로 쓰고 읽지 않은 버튼은 만들지 않음")
	await _hover(attack)
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	_check(tooltip.visible and _shows_card(tooltip, "attack"), "호버 0.5초 뒤 설명 창이 뜸: " + tooltip.shown_text())
	# 떠 있는 동안 자원을 쓰고 갱신하면 다음 프레임 설명이 새 이유로 바뀐다.
	_check("지금 사용 불가" not in tooltip.shown_text(), "자원이 있을 때 설명에 사용 불가 이유가 없음")
	units[0].action_left = 0
	battle.call("_update_turn_ui")
	_check(attack.tooltip_text == CombatActionRules.NAMES["attack"], "갱신하면 설명이 낡은 표시로 돌아옴")
	await process_frame
	await process_frame
	_check(tooltip.visible and "지금 사용 불가: 행동을 이미 씀" in tooltip.shown_text(),
		"떠 있는 설명은 갱신 뒤 새 이유로 바뀜")
	await _hover(hud.end_button)
	for index: int in range(units.size()):
		units[index].cell = saved_cells[index]
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## #503: 실제 1-3(고철로봇-1000)에서 과부하 조건·효과를 켜지기 전부터 읽는다.
func _test_overload_and_water_guidance() -> void:
	print("TST _test_overload_and_water_guidance %d" % Time.get_ticks_msec())
	root.size = Vector2i(1280, 720)
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	battle = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get("progress") as CombatActProgress).stage_index = 2
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var robot: CombatUnit = units[2] if units.size() == 3 else null
	_check(robot != null and robot.kind == CombatUnit.Kind.SCRAP_ROBOT_1000 and units[0].kind == CombatUnit.Kind.WARRIOR,
		"#503 전제조건: 1-3은 아군 전사·궁수와 고철로봇-1000")
	if robot == null or robot.kind != CombatUnit.Kind.SCRAP_ROBOT_1000:
		main.queue_free()
		await process_frame
		return
	var order: Array[CombatUnit] = [units[0], units[1], robot]
	ScriptedDice.arrange_turns(turns, units, order)
	battle.call("_update_turn_ui")
	await process_frame
	hud.show_unit(robot)
	_check("상태: 과부하 대기(HP 20 이하)" in hud.status_text(),
		"켜지기 전 로봇 조회의 상태 줄에 과부하 조건")
	robot.hit_points = 20
	hud.show_unit(robot)
	var status: String = hud.status_text()
	_check("상태: 기절 면역" not in status and "과부하, 기절 면역" in status and "과부하 대기" not in status,
		"켜진 뒤 로봇 상태 줄은 지금처럼 과부하")
	# 가장 긴 상태 줄도 HFlowContainer에서 상태 항목 사이에서만 줄을 바꾼다(단어 중간을 끊지 않음).
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	for kind_name: String in ["burn", "poison"]:
		robot.status_effects.append(CombatUnit.StatusEffect.new(kind_name, units[0], 2))
	robot.pull_cooldown = 1
	hud.set_stats_expanded(true)
	hud.show_unit(robot)
	await process_frame
	var long_status: String = hud.status_text()
	var robot_status_buttons: Array[Button] = hud.status_buttons()
	var status_row_rect: Rect2 = hud.status_row.get_global_rect()
	var wrapped_cleanly: bool = robot_status_buttons.size() == 6 and robot_status_buttons.all(
		func(button: Button) -> bool: return status_row_rect.encloses(button.get_global_rect()))
	_check("기절 면역" in long_status and wrapped_cleanly,
		"가장 긴 상태 줄은 HFlowContainer 항목 단위로 줄바꿈: " + long_status)
	hud.set_stats_expanded(false)
	robot.status_effects.clear()
	robot.pull_cooldown = 0
	robot.hit_points = 20
	hud.show_unit(units[0])
	_check("상태: 없음" in hud.status_text() and "과부하" not in hud.status_text()
		and hud.status_buttons().is_empty(),
		"아군 상태 줄에는 과부하 글이 없고 없음은 호버 대상에서 제외")
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	battle.call("_update_turn_ui")
	var portraits: Dictionary = hud.get("_portraits")
	var robot_lines: PackedStringArray = (portraits[robot] as Button).tooltip_text.split("\n")
	_check(robot_lines.size() == 7 and robot_lines[0] == "고철로봇-1000"
		and robot_lines[1] == "상태: 기절 면역, 밀림 면역"
		and robot_lines[2] == "과부하 (꺼짐)" and robot_lines[3] == "HP 20 이하에서 켜짐"
		and robot_lines[4] == "턴마다: 행동 2번"
		and robot_lines[5] == "턴 시작: 자신은 피해 2, 주변의 모든 유닛은 화상 1중첩 (판정 없음)"
		and robot_lines[6] == "물 칸: 화상이 걸리지 않고 풀림",
		"로봇 초상 호버는 이름과 상태 아래 과부하 조건·효과·물 칸 규칙: " + " | ".join(robot_lines))
	for ally: CombatUnit in [units[0], units[1]]:
		var text: String = (portraits[ally] as Button).tooltip_text
		_check(text == ally.get_display_name(), "상태가 없는 아군 초상 호버는 이름만: " + text)
	units[0].fallen = true
	battle.call("_update_turn_ui")
	_check((portraits[units[0]] as Button).tooltip_text == units[0].get_display_name() + "\n상태: 넘어짐", "초상 호버에 걸린 상태: " + (portraits[units[0]] as Button).tooltip_text)
	units[0].fallen = false
	robot.hit_points = 20
	battle.call("_update_turn_ui")
	_check("\n과부하 (켜짐)\nHP 20 이하에서 켜짐\n" in (portraits[robot] as Button).tooltip_text,
		"켜진 뒤 로봇 초상 호버는 켜짐 표시")
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	# 물 칸 규칙은 그 칸에 서기 전, 걷기의 첫 우클릭과 점프의 첫 좌클릭 미리보기에서 읽는다. 1-3의 물은 (4,9)·(4,10)이다.
	units[0].cell = Vector2i(2, 10)
	units[1].cell = Vector2i(1, 8)
	robot.cell = Vector2i(8, 1)
	battle.call("_update_turn_ui")
	await process_frame
	# #624: 이 검사는 화면 좌표로 칸을 누른다. 따라가기를 손 조작(C 키)으로 멈추고 가운데에 세운다.
	(battle.get_node("Camera") as CombatCamera).reset()
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var water: Vector2i = Vector2i(4, 10)
	var dry: Vector2i = Vector2i(2, 9)
	var water_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(water)
	var dry_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(dry)
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var note: String = "물 칸: 화상 해제 · 새 화상 걸리지 않음\n물: 명중굴림 불리"
	_check(water in actions.grid.water_cells and dry not in actions.grid.water_cells, "#503 전제조건: 1-3 물 칸 배치")
	await _click(water_point, MOUSE_BUTTON_RIGHT)
	_check(selection.preview_cell == water and units[0].cell == Vector2i(2, 10)
		and hud.preview_label.visible and hud.preview_label.text == note,
		"물 칸 걷기 첫 우클릭은 이동하지 않고 물 칸 화상 규칙을 보임: " + hud.preview_label.text)
	await _click(dry_point, MOUSE_BUTTON_RIGHT)
	_check(selection.preview_cell == dry and units[0].cell == Vector2i(2, 10) and not hud.preview_label.visible,
		"물이 아닌 칸 걷기 미리보기는 지금처럼 안내를 숨김")
	hud.action_selected.emit("jump")
	await _click(water_point)
	_check(selection.preview_cell == water and units[0].cell == Vector2i(2, 10) and hud.preview_label.visible
		and hud.preview_label.text.begins_with("점프\n이동력 2\n")
		and "\n" + note + "\n" in hud.preview_label.text,
		"물 칸 점프 첫 좌클릭은 점프 안내에 물 칸 화상 규칙: " + hud.preview_label.text)
	await _click(dry_point)
	_check(selection.preview_cell == dry and hud.preview_label.text.begins_with("점프\n")
		and "물 칸" not in hud.preview_label.text, "물이 아닌 칸 점프 안내는 그대로: " + hud.preview_label.text)
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.08).timeout
	main.queue_free()
	await process_frame
