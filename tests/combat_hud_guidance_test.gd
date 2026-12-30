extends "res://tests/combat_hud_base.gd"
## 마우스와 포커스로 뜨는 설명, 행동을 고른 뒤의 안내 문구를 검사한다.


func _run_tests() -> void:
	await _open_played_battle()
	await _test_guidance()
	await _test_unit_panel_status_hover()
	_test_high_ground_guidance()
	_test_water_guidance()
	await _close_battle()
	await _test_overload_and_water_guidance()


func _test_high_ground_guidance() -> void:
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
		var lit: StyleBoxTexture = portrait.get_theme_stylebox("hover") as StyleBoxTexture
		var still: StyleBoxTexture = portrait.get_theme_stylebox("normal") as StyleBoxTexture
		_check(lit.texture == still.texture and lit.modulate_color != still.modulate_color, "순서 초상에 마우스를 올리면 같은 테두리가 밝아짐: " + unit.get_display_name())
		_check(portrait.text.is_empty() and portrait.accessibility_name == unit.get_display_name()
			and portrait.tooltip_text.split("\n")[0] == unit.get_display_name() and "순서 굴림" not in portrait.tooltip_text,
			"초상 글자 제거, 호버는 이름으로 시작하고 순서 굴림 계산식은 없음")
	await battle.call("_select_move_cell", Vector2i(2, 1))
	var cells: Array[Vector2i] = battle.get("movement_cells")
	_check(cells.has(Vector2i(2, 1)) and not cells.has(units[2].cell)
		and not cells.has(Vector2i(5, 1)) and not cells.has(units[0].cell),
		"이동 가능 범위는 남은 이동·점유 칸·현재 칸을 반영")
	_check(hud.preview_label.text.is_empty() and not hud.preview_label.visible
		and "%d/%d" % [units[0].movement_left, units[0].get_movement()] in hud.stats_text() and units[2].is_previewed,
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
	var unusable: String = hud.action_details(actions, units[0], "potion")
	_check(unusable.contains("회복량: 최대 HP를 넘지 않음\n지금 사용 불가: HP가 이미 최대\n사거리: 자신")
		and unusable.find("지금 사용 불가") < unusable.find("사거리:"),
		"쓸 수 없는 스킬은 사용 불가 이유가 효과 바로 다음 줄: " + unusable)
	var headed: String = HoverTooltip.headed("이름[줄]\n본문 하나\n본문 [둘]")
	_check(headed == "[b][color=#e5a952]이름[lb]줄[rb][/color][/b]\n[color=#f2e9d8]본문 하나\n본문 [lb]둘[rb][/color]",
		"초상·상태 설명은 첫 줄 강조·나머지 본문 색, 괄호는 이스케이프: " + headed)


# 초상·패시브 호버도 왼쪽 열에 뜬다(#619). 스킬 설명 창은 폭이 248로 늘 같고 높이만 내용에 따라 다르다.
func _test_tooltip_column(buttons: Dictionary) -> void:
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
	_reset_units()
	hud.set_stats_expanded(true)
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var skills_panel: Control = hud.get_node("Skills") as Control
	# 상태가 없을 때의 `없음`은 호버·포커스 대상에서 제외한다.
	hud.show_unit(units[2])
	await process_frame
	_check(hud.status_text().is_empty() and not hud.status_row.visible and hud.status_buttons().is_empty(),
		"상태가 없으면 상태 줄이 없음: " + hud.status_text())
	# 팔랑크스(인접 아군이 있는 전사 본인 / 전사와 인접한 아군)는 기절 전 상태에서 각각 검증한다.
	var ally: CombatUnit = units[0]
	var saved_cells: Array[Vector2i] = [units[0].cell, units[1].cell]
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	hud.show_unit(ally)
	await process_frame
	var warrior_phalanx: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.accessibility_name == "팔랑크스 AC +1")
	_check(warrior_phalanx.size() == 1 and "인접한 동안 AC +1" in warrior_phalanx[0].tooltip_text,
		"#796: 전사 본인 팔랑크스 AC +1 호버 문구 확인")
	hud.show_unit(units[1])
	await process_frame
	var archer_phalanx: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.accessibility_name == "팔랑크스 AC +1")
	_check(archer_phalanx.size() == 1 and "인접한 동안 AC +1" in archer_phalanx[0].tooltip_text,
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
		by_label[button.accessibility_name] = button
	var expected_snippets: Dictionary[String, String] = {
		"기절": "기절시킨 유닛의 다음 턴 시작 시 해제",
		"넘어짐": "민첩 내성 불리",
		"은신": "대상 지정 불가",
		"화상2": "중첩당 피해 1d4\n물 칸이나 물 속성에 닿으면 해제\n\f남은 턴: 2, 1",
		"독2": "건강 내성(DC 4) 성공: 1중첩 해제\n남은 턴: 4, 3",
		"만능팔 대기": "대기 종료 후 만능팔 사용 가능",
		"애기살 2발": "피해 주사위 2번 중 높은 값",
		"기회 공격 면제": "적의 옆을 벗어나도",
		"방어막 7 (3턴)": "HP보다 먼저 피해 흡수",
		"전투의 함성 명중 +3 (2턴)": "모든 명중굴림 +3",
		"산만함 2턴": "명중과 내성 불리"
	}
	_check(by_label.size() == expected_snippets.size(),
		"#796: 화상·독을 분리해 11개 개별 호버 항목이 HFlowContainer에 배치됨: %s" % [by_label.keys()])
	for label: String in expected_snippets:
		var button: Button = by_label.get(label) as Button
		_check(button != null and button.get_parent() == hud.status_row
			and expected_snippets[label] in button.tooltip_text,
			"#796: 상태 항목 %s 문구 확인: %s" % [label, "" if button == null else button.tooltip_text])
	# 상태 칸이 그리는 글: 이름이나 값, 중첩 수, 남은 턴. 특성도 이름을 둔다.
	var drawn: Dictionary[String, String] = {}
	for label: String in by_label:
		drawn[label] = " ".join(by_label[label].find_children("*", "Label", true, false).map(
			func(text: Node) -> String: return (text as Label).text))
	_check(drawn["화상2"].begins_with("화상 ×2") and drawn["방어막 7 (3턴)"] == "방어막 7 3턴" and drawn["전투의 함성 명중 +3 (2턴)"] == "명중 +3 2턴"
		and drawn["넘어짐"] == "넘어짐" and drawn["만능팔 대기"] == "만능팔 대기 1턴", "상태 칸이 그리는 글: %s" % str(drawn))
	_check(by_label.values().all(func(button: Button) -> bool:
		return button.find_children("*", "TextureRect", true, false).any(func(icon: Node) -> bool: return (icon as TextureRect).texture != null)),
		"상태 칸마다 그림이 있음")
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
		and "명중과 내성 불리" in tooltip.shown_text()
		and tooltip.shown_text(true) == HoverTooltip.headed(distracted_button.tooltip_text)
		and hud.get_global_rect().encloses(hover_rect)
		and is_equal_approx(hover_rect.position.y, (hud.get_node("UnitDetails/UnitPanel") as Control).get_global_rect().end.y + 4.0)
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
		boss_buttons[button.accessibility_name] = button
	_check("독1(기간 없음)" in boss_buttons and "과부하 대기(HP 20 이하)" in boss_buttons and "기절·밀림 면역" in boss_buttons,
		"#796: 보스 상태 줄에 독(기간 없음)·과부하 대기·기절·밀림 면역 표시: %s" % [boss_buttons.keys()])
	var overload_wait_btn: Button = boss_buttons["과부하 대기(HP 20 이하)"]
	var overload_brief: String = "\n턴마다 행동 2번\n턴 시작 시 피해 %d, 주변 모두 화상" % CombatActionRules.OVERLOAD_SELF_DAMAGE
	_check(HoverTooltip.brief_of(overload_wait_btn.tooltip_text) == "과부하: HP 20 이하" + overload_brief, "과부하 대기 설명의 핵심: " + overload_wait_btn.tooltip_text)
	_check("기절과 강제 이동 면역" in boss_buttons["기절·밀림 면역"].tooltip_text,
		"#796: 기절 면역 설명 포함")
	var previous_poison_tick: int = CombatActionRules.poison_tick_damage
	_check(("중첩당 피해 %d" % previous_poison_tick) in boss_buttons["독1(기간 없음)"].tooltip_text,
		"#702: 독 상태 툴팁이 현재 poison_tick_damage(%d)를 표시" % previous_poison_tick)
	CombatActionRules.poison_tick_damage = 3
	hud.show_unit(boss)
	await process_frame
	var updated_poison_buttons: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.accessibility_name == "독1(기간 없음)")
	_check(updated_poison_buttons.size() == 1
		and "중첩당 피해 3" in updated_poison_buttons[0].tooltip_text,
		"#702: poison_tick_damage 변경 후 독 상태 툴팁도 새 수치(3)로 갱신됨")
	CombatActionRules.poison_tick_damage = previous_poison_tick
	# 키보드·컨트롤러 포커스로도 같은 위치에 설명을 띄우고, 6개 해상도에서 화면 안·C/로그 비겹침을 확인한다.
	boss.hit_points = boss.overload_threshold()
	hud.show_unit(boss)
	await process_frame
	var active_overload_btn: Button = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.accessibility_name == "과부하")[0]
	_check(HoverTooltip.brief_of(active_overload_btn.tooltip_text) == "과부하" + overload_brief, "과부하 켜짐 설명의 핵심: " + active_overload_btn.tooltip_text)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900),
		Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		active_overload_btn.grab_focus()
		await create_timer(0.6).timeout
		var view: Rect2 = hud.get_global_rect()
		var tip_rect: Rect2 = tooltip.get_global_rect()
		_check(tooltip.visible and tooltip.shown_text().begins_with("과부하  [F] 자세히\n턴마다 행동 2번\n") and "물 칸" not in tooltip.shown_text()
			and view.encloses(tip_rect)
			and is_equal_approx(tip_rect.position.y, (hud.get_node("UnitDetails/UnitPanel") as Control).get_global_rect().end.y + 4.0),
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


## #503: 실제 1-3(고철로봇-1000)에서 과부하 조건·효과를 켜지기 전부터 읽는다.
func _test_overload_and_water_guidance() -> void:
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
	_check("과부하 대기(HP 20 이하)" in hud.status_text(),
		"켜지기 전 로봇 조회의 상태 줄에 과부하 조건")
	robot.hit_points = 20
	hud.show_unit(robot)
	var status: String = hud.status_text()
	_check("과부하, 기절·밀림 면역" in status and "과부하 대기" not in status,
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
	var wrapped_cleanly: bool = robot_status_buttons.size() == 5 and robot_status_buttons.all(
		func(button: Button) -> bool:
			var trait_chip: bool = button.name in [&"Status_overload_wait", &"Status_cooldown", &"Status_immune"]
			var row: Control = hud.enemy_skill_row if trait_chip else hud.status_row
			return button.get_parent() == row and row.get_global_rect().encloses(button.get_global_rect()))
	_check("기절·밀림 면역" in long_status and wrapped_cleanly,
		"가장 긴 상태 줄은 항목 단위로 줄바꿈하고, 적의 특성은 스킬 옆에 둠: " + long_status)
	hud.set_stats_expanded(false)
	robot.status_effects.clear()
	robot.pull_cooldown = 0
	robot.hit_points = 20
	hud.show_unit(units[0])
	_check(hud.status_text().is_empty()
		and hud.status_buttons().is_empty(),
		"아군 상태 줄에는 과부하 글이 없고 없음은 호버 대상에서 제외")
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	battle.call("_update_turn_ui")
	var portraits: Dictionary = hud.get("_portraits")
	var robot_lines: PackedStringArray = (portraits[robot] as Button).tooltip_text.split("\n")
	_check(robot_lines.size() == 7 and robot_lines[0] == "고철로봇-1000"
		and robot_lines[1] == "상태: 기절·밀림 면역"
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
