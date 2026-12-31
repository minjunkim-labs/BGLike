extends "res://tests/combat_hud_base.gd"
## 마우스·키보드·컨트롤러 입력과 누르기 전 미리보기를 검사한다.


func _run_tests() -> void:
	await _open_played_battle()
	_dress_archer()
	await _test_mouse_controls_and_inspection()
	await _test_ally_range_and_action_display()
	await _test_reach_from_pointed_cell()
	_test_reach_counts_the_trip()
	await _test_threat_range_input()
	await _test_threat_skipped_while_busy()
	await _test_group_keyboard()
	await _test_skill_bar_keys()
	await _test_rock_preview_guidance()
	await _test_sweep_input()
	await _test_aim_detail_key()
	await _test_whistle_input()
	await _close_battle()


func _test_mouse_controls_and_inspection() -> void:
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(9, 9)
	units[2].reaction_left = 0
	battle.call("_update_turn_ui")
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var destination: Vector2i = Vector2i(3, 4)
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(destination)
	await _click(point)
	await _click(point)
	_check(units[0].cell == Vector2i(4, 4) and ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(),
		"빈 칸 좌클릭은 이동을 준비하거나 실행하지 않음")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == destination and units[0].movement_left == 3
		and not (battle.get("movement_cells") as Array).is_empty(), "첫 우클릭만으로 이동 범위·경로 표시")
	var other: Vector2i = Vector2i(4, 3)
	var other_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(other)
	await _click(other_point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == other and units[0].cell == Vector2i(4, 4),
		"다른 칸 우클릭은 이동하지 않고 목적지 변경")
	await _click(other_point)
	_check(units[0].movement_left == 3 and ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(),
		"이동 미리보기의 좌클릭은 이동 확정으로 처리하지 않음")
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == destination and units[0].movement_left == 2 and units[0].action_left == 1,
		"같은 칸 두 번째 우클릭은 이동력만 소비")
	units[0].cell = Vector2i(4, 4)
	battle.call("_update_turn_ui")
	var enemy_point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	await _click(enemy_point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[2] and units[0].action_left == 1
		and hud.unit_label.text == units[2].get_display_name(), "필드 적 첫 좌클릭은 공격 미리보기와 적 정보")
	await _click(map.get_global_transform_with_canvas() * map.map_to_local(units[2].cell), MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_target == null and units[0].action_left == 1
		and units[2].hit_points == 12, "적 점유 칸 우클릭은 공격하지 않음")
	await _click(enemy_point)
	var portraits: Dictionary = hud.get("_portraits")
	await _click((portraits[units[2]] as Button).get_global_rect().get_center())
	await _click((portraits[units[2]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and units[0].action_left == 1
		and units[2].hit_points == 12 and (battle.get("selection") as CombatSelection).preview_target == null,
		"적 초상을 반복 클릭해도 공격 준비·실행·조작 전환 없음")
	_check(hud.unit_label.text == "풋내기 야만인"
		and "자연" not in hud.stats_text() and "정신" not in hud.stats_text()
		and "명중 +3" in hud.stats_text() and "사거리 1칸" in hud.stats_text(),
		"조회한 유닛의 실제 공격 수치 표시")
	_check_ability_slots(["d10", "d6", "d4", "d4", "d4", "d4"], "풋내기 야만인 능력치 주사위 표시")
	_check("행동" not in hud.stats_text() and "반응" not in hud.stats_text()
		and (hud.get("_titles") as Array)[0].text == "행동 ●"
		and (hud.get("_actions") as Dictionary).has("cross_slash"), "적 정보에도 현재 아군 자원 마크 유지")
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == "풋내기 야만인", "UI 갱신은 초상 정보 조회 유지")
	await _click(enemy_point)
	_check(units[0].action_left == 1 and (battle.get("selection") as CombatSelection).preview_target == units[2],
		"초상 조회 뒤 필드 적 클릭은 새 공격의 첫 미리보기")
	actions.dice = _dice_for_miss(units[0])
	await _click(enemy_point)
	_check(units[0].action_left == 0, "필드 적 두 번째 좌클릭은 공격 확정")
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[1] and units[0].action_left == 0
		and (hud.get("_ability_slots")[0] as CombatUnitCard.AbilitySlot).accessibility_name == "힘 d6"
		and "사거리 4칸" in hud.stats_text(),
		"조작 가능한 아군 초상은 정보와 조작 전환, 기존 자원 유지")
	turns.select_unit(units[0])
	turns.end_turn()
	await _click((portraits[units[0]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and not turns.is_turn_finished(units[0])
		and units[0].action_left == 0 and hud.unit_label.text == "아군 전사",
		"턴을 마친 아군 초상은 종료를 해제하고 남은 자원으로 조작 전환")
	turns.end_turn()
	turns.end_turn()
	var enemy_actor: CombatUnit = turns.current_unit
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == enemy_actor and hud.unit_label.text == "아군 궁수", "적 턴에도 아군 정보만 조회")
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(enemy_point)
	_check(turns.current_unit == enemy_actor and units[0].cell == Vector2i(4, 4),
		"적 턴의 필드 좌·우클릭은 아군 조작으로 통과하지 않음")
	_reset_units()
	units[1].is_stunned = true
	battle.call("_update_turn_ui")
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and "기절" in hud.status_text(),
		"기절한 아군은 정보만 표시하고 조작 전환 거부")
	units[1].is_stunned = false
	actions.busy = true
	battle.call("_update_turn_ui")
	await _click((portraits[units[2]] as Button).get_global_rect().get_center())
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(hud.unit_label.text == "아군 궁수" and ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(),
		"반응 대기 중 초상·우클릭은 기존 잠금을 유지")
	actions.busy = false
	_reset_units()


## 파란 칸을 가리키거나 고르면 그 칸에 섰을 때 닿는 칸과 맞힐 수 있는 적을 보인다. 엄폐를 반영하고, 스킬 칸 호버는 그 스킬로 바꾼다.
func _test_reach_from_pointed_cell() -> void:
	_reset_units()
	actions.grid.props.clear()
	var archer: CombatUnit = units[1]
	var enemy: CombatUnit = units[2]
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var map: CombatMap = battle.map
	archer.kind = CombatUnit.Kind.ARCHER
	archer.cell = Vector2i(3, 5)
	archer.movement_left = 2
	archer.action_left = 1
	archer.bonus_action_left = 1
	units[0].cell = Vector2i(0, 9)
	enemy.cell = Vector2i(9, 5)
	units[3].cell = Vector2i(9, 9)
	turns.select_unit(archer)
	selection.reset()
	battle.call("_update_turn_ui")
	battle.camera.position = map.to_global(map.map_to_surface(Vector2i(5, 5)))
	await process_frame
	var point: Callable = func(cell: Vector2i) -> Vector2:
		return map.get_global_transform_with_canvas() * map.map_to_surface(cell)
	var tinted: Callable = func() -> Array:
		return map._stand_overlays.map(func(overlay: Node2D) -> Vector2i: return map.local_to_map(overlay.position))
	var near: Vector2i = Vector2i(5, 5)
	_check(near in actions.reachable_cells(archer) and map._stand_overlays.is_empty() and not enemy.is_previewed, "가리키기 전에는 칠하지 않음")
	var overlays: Array = map._overlays.duplicate()
	await _hover_point(point.call(near))
	var cells: Array = tinted.call()
	_check(selection.hover_cell == near and enemy.cell in cells and enemy.is_previewed and near in cells, "가리킨 칸에서 닿는 칸과 맞힐 적: %s" % [cells])
	_check(cells.all(func(cell: Vector2i) -> bool: return CombatGrid.distance(near, cell) <= archer.get_attack_range())
		and Vector2i(4, 5) in cells, "그 칸에서 사거리 안만 칠함")
	_check(map._overlays == overlays, "칸을 옮길 때 이동 칸까지 다시 그리지 않음")
	await _hover_point(point.call(Vector2i(2, 5)))
	_check(enemy.cell not in tinted.call() and not enemy.is_previewed, "먼 칸으로 옮기면 적 강조가 풀림")
	# 엄폐: 바위 뒤의 칸과 적은 빠진다.
	actions.create_prop(Vector2i(7, 5), "rock")
	await _hover_point(point.call(near))
	cells = tinted.call()
	_check(enemy.cell not in cells and Vector2i(8, 5) not in cells and not enemy.is_previewed, "바위에 가리는 칸은 칠하지 않음: %s" % [cells])
	actions.grid.props.clear()
	# 갈 수 없는 칸, 그리고 버튼 위에서는 보이지 않는다.
	await _hover_point(point.call(Vector2i(8, 7)))
	_check(map._stand_overlays.is_empty(), "갈 수 없는 칸은 보이지 않음")
	# 고른 칸은 다른 칸을 가리켜도 남고, 스킬 칸 호버는 그 스킬로 바꾼다.
	await _click(point.call(near), MOUSE_BUTTON_RIGHT)
	_check(selection.preview_cell == near and enemy.is_previewed, "고른 칸에서 맞힐 적")
	await _hover_point(point.call(Vector2i(2, 5)))
	_check(enemy.is_previewed and enemy.cell in tinted.call(), "고른 칸이 있으면 다른 칸을 가리켜도 그대로")
	var dock: Dictionary = hud.get("_actions")
	(dock["bow_bash"] as Button).mouse_entered.emit()
	cells = tinted.call()
	_check(not enemy.is_previewed and not cells.is_empty() and cells.all(func(cell: Vector2i) -> bool: return CombatGrid.distance(near, cell) == 1)
		and (battle.get("attack_reach_cells") as Array).is_empty(), "스킬 칸 호버는 고른 칸에서 그 스킬이 닿는 칸으로 바꿈: %s" % [cells])
	(dock["bow_bash"] as Button).mouse_exited.emit()
	_check(enemy.is_previewed, "호버가 끝나면 기본 공격으로 돌아옴")
	archer.action_left = 0
	battle.call("_update_turn_ui")
	_check(map._stand_overlays.is_empty() and not enemy.is_previewed, "행동이 없으면 칠하지 않음")
	archer.action_left = 1
	selection.reset()
	battle.call("_update_turn_ui")
	# 고정한 설명 위로 가면 풀리고, 마우스를 둔 채 화면만 움직이면 지금 마우스 아래 칸으로 바뀐다.
	await _hover_point(point.call(near))
	_check(enemy.is_previewed, "설명 위로 가기 전")
	battle.call("_leave_field")
	_check(map._stand_overlays.is_empty() and not enemy.is_previewed and selection.hover_cell == Vector2i(-1, -1), "맵을 떠나면 칠과 강조가 풀림")
	await _hover_point(point.call(near))
	battle.camera.pan((point.call(Vector2i(4, 5)) as Vector2) - (point.call(near) as Vector2))
	await process_frame
	await process_frame
	battle.call("_refresh_status_hover")
	_check(selection.hover_cell == Vector2i(4, 5) and Vector2i(4, 5) in tinted.call(), "화면만 움직여도 지금 가리키는 칸: %s" % selection.hover_cell)
	battle.camera.reset()
	# 유닛을 바꾼 뒤 카메라가 따라가도 옛 칸에 남지 않는다.
	await _hover_point(point.call(near))
	battle.call("_drop_unit_hover")
	battle.camera.pan((point.call(Vector2i(4, 5)) as Vector2) - (point.call(near) as Vector2))
	await process_frame
	await process_frame
	battle.call("_refresh_status_hover")
	_check(selection.hover_cell == Vector2i(4, 5), "유닛을 바꾸고 화면이 움직여도 지금 가리키는 칸: %s" % selection.hover_cell)
	battle.camera.reset()
	# 효시의 띠는 설명 위에서도 남고, 효시를 그만두면 그 칸을 비운다.
	archer.whistle_left = 1
	selection.choose_action(archer, actions, "whistle")
	await _hover_point(point.call(near))
	battle.call("_leave_field")
	_check(selection.selected_action == "whistle" and selection.hover_cell != Vector2i(-1, -1), "효시는 마지막 방향을 지킴")
	selection.reset()
	battle.call("_update_turn_ui")
	_check(selection.hover_cell == Vector2i(-1, -1) and map._stand_overlays.is_empty(), "효시를 그만두면 옛 칸을 칠하지 않음")
	selection.choose_action(archer, actions, "whistle")
	var button: Vector2 = (hud.get("_portraits")[archer] as Button).get_global_rect().get_center()
	battle.camera.pan((point.call(Vector2i(2, 2)) as Vector2) - button)
	await process_frame
	await process_frame
	await _hover_point(button)
	var beneath: Vector2i = selection.hover_cell
	selection.reset()
	battle.call("_update_turn_ui")
	_check(beneath != Vector2i(-1, -1) and selection.hover_cell == Vector2i(-1, -1), "턴 순서 초상 위에서 효시가 끝나도 그 밑 칸을 비움: %s" % beneath)
	battle.camera.reset()
	_reset_units()


## 간 칸에서 쓸 수 있는 동작과 맞힐 적만 보인다: 밀치기의 방향, 점프가 쓰는 보조 행동, 개미지옥이 줄이는 이동력, 이동으로 끝나는 집중.
func _test_reach_counts_the_trip() -> void:
	_reset_units()
	actions.grid.props.clear()
	var warrior: CombatUnit = units[0]
	var enemy: CombatUnit = units[2]
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	warrior.kind = CombatUnit.Kind.WARRIOR
	warrior.cell = Vector2i(4, 6)
	warrior.movement_left = 4
	warrior.action_left = 1
	warrior.bonus_action_left = 1
	enemy.cell = Vector2i(7, 6)
	units[1].cell = Vector2i(0, 9)
	units[3].cell = Vector2i(0, 0)
	turns.select_unit(warrior)
	selection.reset()
	var targets: Callable = func(action: String) -> Array[CombatUnit]:
		selection.set_hover_action(action)
		return selection.stand_reach(warrior, actions, units).targets
	selection.choose_move(warrior, actions, Vector2i(6, 6))
	_check(selection.preview_cell == Vector2i(6, 6) and enemy in targets.call("shove"), "고른 칸에서 밀 수 있는 적")
	actions.create_prop(Vector2i(8, 6), "rock")
	_check(enemy not in targets.call("shove"), "그 칸에서 밀 자리가 막힌 적은 빠짐")
	actions.grid.props.clear()
	# 지금 옆에 있어도 반대편으로 돌아가면 떠난 자리로 민다.
	warrior.cell = Vector2i(6, 6)
	_check(actions.grid.can_shove(warrior, enemy, Vector2i(8, 6)) and not actions.grid.can_shove(warrior, enemy, Vector2i(4, 6)), "떠난 자리로 밀기")
	warrior.cell = Vector2i(4, 6)
	_check(not actions.reach_from(warrior, "steel_charge", Vector2i(6, 6), 2).is_empty()
		and actions.reach_from(warrior, "steel_charge", Vector2i(6, 6), 2, "jump").is_empty()
		and not actions.reach_from(warrior, "attack", Vector2i(6, 6), 2, "jump").is_empty(), "점프로 가면 보조 행동이 드는 동작은 빠짐")
	_check(actions.reach_from(warrior, "steel_charge", Vector2i(6, 6), 4).is_empty(), "이동력을 다 쓰면 강철 돌진은 빠짐")
	actions.grounds.place_antlion(units[1], warrior.cell)
	_check(actions.move_budget(warrior) == 2 and actions.reach_from(warrior, "steel_charge", Vector2i(6, 6), 2).is_empty()
		and not actions.reach_from(warrior, "attack", Vector2i(6, 6), 2).is_empty(), "개미지옥에서 떠나면 줄어든 이동력으로 잰다")
	var outline: Array[Vector2i] = actions.attack_reach_cells(warrior, "steel_charge")
	_check(Vector2i(6, 6) in outline and Vector2i(7, 6) not in outline, "스킬 외곽선도 줄어든 이동력으로 잰다")
	actions.grounds.clear()
	warrior.concentration_turns = 1
	_check(not actions.can_target(warrior, enemy, "attack") and actions.can_target(warrior, enemy, "attack", Vector2i(6, 6)), "이동하면 집중이 끝나 맞힐 수 있음")
	warrior.concentration_turns = 0
	# 점프를 고르고 착지 칸을 정하면 점프에 드는 보조 행동까지 센다.
	selection.set_hover_action("")
	selection.reset()
	selection.choose_action(warrior, actions, "jump")
	selection.set("_preview_cell", Vector2i(6, 6))
	selection.set("_preview_path", [Vector2i(5, 6), Vector2i(6, 6)] as Array[Vector2i])
	_check(enemy in targets.call("attack") and enemy not in targets.call("shove"), "점프한 뒤에는 밀칠 수 없음")
	selection.set_hover_action("")
	selection.reset()
	# 넘어졌어도 걸어가면 일어서므로 그 칸에서 때릴 수 있다.
	warrior.fallen = true
	selection.choose_move(warrior, actions, Vector2i(6, 6))
	_check(selection.preview_cell == Vector2i(6, 6) and enemy in targets.call("attack"), "넘어진 유닛도 간 칸에서 맞힐 적이 보임")
	warrior.fallen = false
	selection.set_hover_action("")
	selection.reset()
	_reset_units()


## #761: 아군 기본 선택(파랑 이동 + 빨간 기본 공격 도달 윤곽)과 명시적 동작 선택(해당 동작 사거리만 표시).
func _test_ally_range_and_action_display() -> void:
	_reset_units()
	actions.grid.props.clear()
	var warrior: CombatUnit = units[0]
	var archer: CombatUnit = units[1]
	var enemy: CombatUnit = units[2]
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var map: CombatMap = battle.map
	warrior.cell = Vector2i(3, 4)
	warrior.movement_left = 2
	warrior.action_left = 1
	warrior.bonus_action_left = 1
	archer.cell = Vector2i(1, 8)
	enemy.cell = Vector2i(4, 4)
	units[3].cell = Vector2i(8, 8)
	selection.reset()
	battle.call("_update_turn_ui")
	var move_cells: Array[Vector2i] = battle.get("movement_cells")
	var reach_cells: Array[Vector2i] = battle.get("attack_reach_cells")
	var action_cells: Array[Vector2i] = battle.get("action_range_cells")
	_check(selection.is_default_mode() and not move_cells.is_empty()
		and reach_cells.is_empty() and action_cells.is_empty(),
		"#976 기본 선택 상태에서는 파랑 이동 가능 칸만 표시하고 주황 도달 윤곽은 숨김")
	_check(map._overlays.size() == move_cells.size(),
		"#976 기본 선택 오버레이 수는 이동 가능 칸 수와 같음")
	# 스킬 바 칸에 마우스를 올린 동안만 그 동작의 이동 후 도달 윤곽을 보인다(#976).
	var dock: Dictionary = hud.get("_actions")
	(dock["attack"] as Button).mouse_entered.emit()
	_check(selection.is_default_mode()
		and (battle.get("attack_reach_cells") as Array) == actions.attack_reach_cells(warrior)
		and not (battle.get("attack_reach_cells") as Array).is_empty()
		and map._overlays.filter(func(overlay: Node2D) -> bool: return not overlay.has_meta("reach_outline")).size() == move_cells.size(),
		"#976 기본 공격 칸 호버 시 파랑 이동 칸과 주황 기본 공격 도달 외곽선을 함께 표시")
	var hovered: Array = battle.get("attack_reach_cells")
	var edges: Array = _reach_edges(map)
	_check(not edges.is_empty() and edges.all(func(edge: Array) -> bool:
		return edge[0] in hovered and actions.grid.is_inside(edge[0] + edge[1]) and edge[0] + edge[1] not in hovered),
		"도달 외곽선은 범위 안 칸과 범위 밖 맵 칸 사이의 변에만 그림: " + str(edges))
	(dock["attack"] as Button).mouse_exited.emit()
	(dock["cross_slash"] as Button).mouse_entered.emit()
	_check((battle.get("attack_reach_cells") as Array) == actions.attack_reach_cells(warrior, "cross_slash"),
		"#976 십자 베기 칸 호버 시 그 스킬의 도달 윤곽을 표시")
	(dock["cross_slash"] as Button).mouse_exited.emit()
	_check((battle.get("attack_reach_cells") as Array).is_empty() and map._overlays.size() == move_cells.size(),
		"#976 호버가 끝나면 주황 도달 윤곽이 사라짐")
	(dock["jump"] as Button).mouse_entered.emit()
	_check((battle.get("attack_reach_cells") as Array).is_empty(),
		"#976 점프처럼 이동 동작 칸 호버는 도달 윤곽을 그리지 않음")
	(dock["jump"] as Button).mouse_exited.emit()
	# 행동이 없거나 기절이면 호버해도 주황 윤곽을 그리지 않는다.
	(dock["attack"] as Button).mouse_entered.emit()
	warrior.action_left = 0
	battle.call("_update_turn_ui")
	_check(not (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty(),
		"#761 행동이 없으면 기본 공격 도달 윤곽을 표시하지 않고 파랑 이동 가능 칸만 표시")
	warrior.action_left = 1
	warrior.is_stunned = true
	battle.call("_update_turn_ui")
	_check((battle.get("attack_reach_cells") as Array).is_empty(),
		"#761 기절 상태면 기본 공격 도달 윤곽을 표시하지 않음")
	warrior.is_stunned = false
	(dock["attack"] as Button).mouse_exited.emit()
	# 기본 공격을 명시적으로 선택하면 이동 파랑·도달 빨간 윤곽을 걷어내고 현재 위치 기본 공격 사거리만 표시한다.
	battle.call("_on_action_selected", "attack")
	_check(not selection.is_default_mode()
		and (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array) == actions.action_range_cells(warrior, "attack"),
		"#761 기본 공격 명시 선택 시 이동 범위를 걷어내고 현재 위치 기본 공격 사거리만 표시")
	# 스킬(십자 베기)을 선택하면 해당 스킬 사거리만 표시한다.
	battle.call("_on_action_selected", "cross_slash")
	_check((battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array) == actions.action_range_cells(warrior, "cross_slash"),
		"#761 십자 베기 선택 시 이동 범위를 걷어내고 해당 스킬 사거리만 표시")
	# 점프를 선택하면 착지 가능 칸만 표시한다.
	battle.call("_on_action_selected", "jump")
	_check((battle.get("movement_cells") as Array) == actions.jump_cells(warrior).keys()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array).is_empty(),
		"#761 점프 선택 시 착지 가능 칸만 표시")
	# 바닥 우클릭으로 이동 경로를 미리보면 다시 기본 상태(파랑 이동만)로 돌아온다.
	battle.call("_on_action_selected", "attack")
	var step_cell: Vector2i = Vector2i(3, 5)
	var step_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(step_cell)
	await _click(step_point, MOUSE_BUTTON_RIGHT)
	_check(selection.is_default_mode() and selection.preview_cell == step_cell
		and not (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array).is_empty(),
		"#976 바닥 우클릭 이동 미리보기로 돌아오면 다시 파랑 이동 칸만 표시")
	selection.reset()
	battle.call("_update_turn_ui")
	_reset_units()


func _threat_marks() -> Dictionary[Vector2, bool]:
	var marks: Dictionary[Vector2, bool] = {}
	for overlay: Node2D in battle.map._threat_overlays:
		marks[overlay.position] = true
	return marks


## 적이 움직이지 않고 지금 때릴 수 있는 칸. 둘레로 보인다.
func _expected_strike(enemies: Array[CombatUnit]) -> Dictionary[Vector2, bool]:
	var marks: Dictionary[Vector2, bool] = {}
	for enemy: CombatUnit in enemies:
		for cell: Vector2i in actions.strike_cells(enemy):
			marks[battle.map.map_to_local(cell)] = true
	return marks


## 조작하는 아군이 갈 수 있는 칸과 선 칸에서 때릴 수 있는 적의 수. 아군을 실제로 그 칸에 세워 놓고 센다.
func _expected_counts(enemies: Array[CombatUnit]) -> Dictionary[Vector2i, int]:
	var counts: Dictionary[Vector2i, int] = {}
	var actor: CombatUnit = turns.current_unit
	var home: Vector2i = actor.cell
	var cells: Array[Vector2i] = [home]
	cells.append_array(battle.get("movement_cells"))
	for cell: Vector2i in cells:
		actor.cell = cell
		var count: int = enemies.filter(func(enemy: CombatUnit) -> bool: return cell in actions.threat_cells(enemy)).size()
		if count > 0:
			counts[cell] = count
	actor.cell = home
	return counts


## 적 하나에 머물 때: 지금 자리에서 닿는 칸의 둘레와, 아군이 갈 수 있는 칸 가운데 그 적에게 맞는 칸.
func _shows_enemy(enemy: CombatUnit) -> bool:
	return _threat_marks() == _expected_strike([enemy]) and battle.map.threat_counts.counts == _expected_counts([enemy])


## 갈 수 있는 칸 가운데 맞을 수 있는 칸만 붉고, 적의 공격 범위 둘레는 보이지 않는다.
func _shows_counts(expected: Dictionary[Vector2i, int]) -> bool:
	var shown: CombatThreatCounts = battle.map.threat_counts
	return battle.map._threat_overlays.is_empty() and shown.counts == expected and shown.get_child_count() == expected.size()


## 고정한 스킬 설명: Esc는 메뉴를 열지 않고 창만 닫고, 창 아래 유닛은 호버하지 않으며, 차례가 바뀌면 닫힌다.
## 부르기 전과 같은 자리(적 위)에 마우스를 되돌린다.
func _test_pinned_card() -> void:
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	var button: Button = hud.action_button("attack")
	var enemy_at: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	button.grab_focus()
	await _key(KEY_F)
	_check(tooltip.pinned.is_open() and not tooltip.visible, "F로 자세한 설명을 고정함")
	button.release_focus()
	var inside: Vector2 = tooltip.pinned.get_global_rect().get_center()
	await _hover_point(inside)
	await _threat_dwell()
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "고정한 창 위에서는 아래 맵의 유닛 정보와 공격 범위를 띄우지 않음")
	var paused_before: bool = paused
	await _key(KEY_ESCAPE)
	_check(not tooltip.pinned.is_open() and paused == paused_before, "Esc는 고정만 풀고 메뉴를 열지 않음")
	button.grab_focus()
	await _key(KEY_F)
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	_check(not tooltip.pinned.is_open(), "다른 아군으로 바꾸면 고정이 풀림")
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	button.release_focus()
	await _hover_point(enemy_at)
	await _threat_dwell()


func _test_threat_range_input() -> void:
	_reset_units()
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	# 야만인은 이동력 6 + 근접 1이라 7칸까지 닿는다. 맵 맨 아랫줄이 남도록 (4, 1)에 둔다. 궁수는 맵 전체에 닿는다.
	units[2].cell = Vector2i(4, 1)
	units[3].cell = Vector2i(8, 2)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	await process_frame
	var enemies: Array[CombatUnit] = [units[2], units[3]]
	_check(not battle.threat_visible and battle.map._threat_overlays.is_empty()
		and hud.threat_button.text == "[T] 적 공격 범위" and not hud.is_threat_active(), "위협 범위는 기본으로 꺼져 있음")
	# #910: 상단 좌측 [T] 적 공격 범위 토글 버튼 클릭으로도 켜고 끌 수 있으며 켜짐 글자와 면 강조를 함께 표시한다.
	hud.threat_button.pressed.emit()
	_check(battle.threat_visible and hud.is_threat_active() and hud.threat_button.text == "[T] 적 범위 켜짐",
		"#910: [T] 적 공격 범위 버튼 클릭으로 켜고 켜짐 글자 표시")
	_check(FramePixels.ring(hud.threat_button.get_theme_stylebox("normal")) == CombatTurnHud.TEAM_ENEMY_COLOR,
		"#980: 켜진 위협 버튼은 빨간 테두리")
	hud.threat_button.pressed.emit()
	_check(not battle.threat_visible and not hud.is_threat_active() and hud.threat_button.text == "[T] 적 공격 범위",
		"#910: [T] 적 공격 범위 버튼 재클릭으로 끔")
	_check(FramePixels.ring(hud.threat_button.get_theme_stylebox("normal")) != CombatTurnHud.TEAM_ENEMY_COLOR,
		"#980: 끈 위협 버튼은 빨간 테두리 없음")
	var action_before: String = (battle.get("selection") as CombatSelection).selected_action
	var current_before: CombatUnit = turns.current_unit
	await _key(KEY_T)
	var both: Dictionary[Vector2i, int] = _expected_counts(enemies)
	_check(battle.threat_visible and hud.is_threat_active() and hud.threat_button.text == "[T] 적 범위 켜짐"
		and not both.is_empty() and _shows_counts(both),
		"T로 켜면 갈 수 있는 칸 가운데 맞을 수 있는 칸이 붉게 보이고 버튼도 ON으로 동기화됨: %s" % [both])
	var reachable: Array[Vector2i] = [units[0].cell]
	reachable.append_array(battle.get("movement_cells"))
	_check(both.keys().all(func(cell: Vector2i) -> bool: return cell in reachable)
		and actions.threat_cells(units[3]).size() > both.size(), "갈 수 없는 칸은 적의 범위 안이어도 칠하지 않음")
	var shades: CombatThreatCounts = battle.map.threat_counts
	for cell: Vector2i in both:
		for other: Vector2i in both:
			_check((both[cell] > both[other]) == (shades.fill_alpha(cell) > shades.fill_alpha(other)), "때릴 수 있는 적이 많은 칸일수록 짙음")
	_check(turns.current_unit == current_before and (battle.get("selection") as CombatSelection).selected_action == action_before,
		"T는 선택 동작과 현재 턴을 바꾸지 않음")
	# 몇 명인지는 갈 칸을 골랐을 때만 안내에 적는다.
	var picker: CombatSelection = battle.get("selection") as CombatSelection
	var danger_cell: Vector2i = both.keys().filter(func(cell: Vector2i) -> bool: return cell != units[0].cell)[0]
	picker.choose_move(units[0], actions, danger_cell)
	battle.call("_update_turn_ui")
	_check("적 %d명의 공격 범위" % both[danger_cell] in hud.preview_label.text and hud.preview_label.visible,
		"T를 켜고 갈 칸을 고르면 때릴 수 있는 적의 수를 안내에 적음: " + hud.preview_label.text)
	picker.reset()
	battle.call("_update_turn_ui")
	await _key(KEY_T)
	_check(not battle.threat_visible and _shows_counts({}), "T를 다시 누르면 꺼짐")
	await _hover_point(units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y))
	_check(battle.map._threat_overlays.is_empty() and hud.unit_label.text == units[0].get_display_name(), "적 위를 스치기만 하면 범위도 정보도 띄우지 않음")
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name() and "AC %d" % units[2].get_armor_class() in hud.stats_text(),
		"적 위에 머물면 누르지 않아도 유닛 정보 칸에 그 적이 보임: " + hud.unit_label.text)
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[2].get_display_name(), "머무는 동안 화면을 갱신해도 그대로임")
	# 조작할 아군이 바뀌면 그 아군이 보이고, 마우스가 가만히 있어도 유닛이 떠나면 호버가 풀린다.
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[1].get_display_name() and battle.map._threat_overlays.is_empty(), "조작할 아군을 바꾸면 그 아군이 보이고 적의 범위도 사라짐: " + hud.unit_label.text)
	await _hover_point(units[2].get_global_transform_with_canvas() * Vector2(1, units[2].floor_offset_y))
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name() and not battle.map._threat_overlays.is_empty(), "같은 적 위에서 마우스를 조금만 움직여도 다시 보임: " + hud.unit_label.text)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var enemy_at: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	await _hover_point(Vector2(-4000, -4000))
	await _hover_point(enemy_at)
	await _threat_dwell()
	units[2].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "마우스 아래에서 유닛이 떠나면 정보와 범위가 돌아감: " + hud.unit_label.text)
	units[2].cell = Vector2i(4, 1)
	battle.call("_update_turn_ui")
	# 패널이 가린 유닛은 마우스가 그 패널 위에 머물러도 잡히지 않는다.
	var panel_at: Vector2 = hud.end_button.global_position
	hud.end_button.global_position = enemy_at - hud.end_button.size / 2.0
	await _hover_point(enemy_at + Vector2.ONE)
	await _threat_dwell()
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "패널 뒤의 적은 잡히지 않음: " + hud.unit_label.text)
	hud.end_button.global_position = panel_at
	await _hover_point(enemy_at)
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name(), "패널을 치우면 다시 잡힘: " + hud.unit_label.text)
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var view_before: Transform2D = battle.get_canvas_transform()
	battle.set_process(true)
	camera.pan(Vector2(0, 120))
	await process_frame
	await process_frame
	_check(battle.get_canvas_transform() != view_before and hud.unit_label.text == units[0].get_display_name(), "화면을 옮겨 적이 마우스에서 벗어나면 정보가 돌아감: " + hud.unit_label.text)
	camera.pan(Vector2(0, -120))
	await process_frame
	await process_frame
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name(), "화면을 되돌리면 다시 보임: " + hud.unit_label.text)
	# 마우스를 둔 채 키보드로 고정한 창이 그 적을 덮으면, 마우스를 움직이지 않아도 정보와 범위를 거둔다.
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	hud.action_button("attack").grab_focus()
	tooltip.call("_pin")
	tooltip.pinned.global_position = root.get_mouse_position() - tooltip.pinned.size / 2.0
	await process_frame
	await process_frame
	_check(tooltip.pinned.is_open() and hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(),
		"고정한 창이 마우스 아래의 적을 덮으면 정보와 범위를 거둠: " + hud.unit_label.text)
	tooltip.unpin()
	hud.action_button("attack").release_focus()
	await _hover_point(enemy_at + Vector2.ONE)
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name(), "고정을 풀고 마우스를 움직이면 다시 보임: " + hud.unit_label.text)
	battle.set_process(false)
	# 반사신경 칸을 고르는 동안에는 이동 입력이 호버까지 오지 않는다. 그사이 마우스가 떠났으면 그 자리를 따른다.
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [units[1].cell + Vector2i(-1, 0)]
	actions.reaction_requested.emit("reflex", "호버 확인")
	await _hover_point(units[1].get_global_transform_with_canvas() * Vector2(0, units[1].floor_offset_y))
	_check(hud.unit_label.text == units[2].get_display_name(), "반사신경 배너가 이동 입력을 받음: " + hud.unit_label.text)
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "반사신경 중에 떠난 적의 정보와 범위는 화면을 갱신할 때 거둠: " + hud.unit_label.text)
	hud.hide_reaction()
	actions.resolve_reaction(false)
	battle.call("_update_turn_ui")
	await _hover_point(enemy_at)
	await _threat_dwell()
	# 행동 중에 움직이는 유닛이 바뀌어도 앞 유닛에서 띄운 범위를 남기지 않는다.
	_check(not battle.map._threat_overlays.is_empty(), "행동 전에는 적의 범위가 보임")
	actions.busy = true
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	_check(battle.map._threat_overlays.is_empty() and hud.unit_label.text == units[1].get_display_name(), "행동 중에 차례가 바뀌어도 범위를 거둠: " + hud.unit_label.text)
	actions.busy = false
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	await _hover_point(enemy_at + Vector2.ONE)
	await _threat_dwell()
	await _test_pinned_card()
	_check(not battle.threat_visible and _shows_enemy(units[2]),
		"꺼진 상태에서도 적 칸에 마우스가 머물면 그 적만 보임")
	await _key(KEY_T)
	_check(_shows_enemy(units[2]), "켠 채로 적에 올리면 그 적만 보임")
	await _hover_point(Vector2(-4000, -4000))
	_check(_shows_counts(both), "마우스가 적에서 떠나면 모든 적의 붉은 칸으로 돌아감")
	hud.unit_hovered.emit(units[3])
	_check(_shows_counts(both), "초상도 스치기만 하면 붉은 칸 그대로")
	await _threat_dwell()
	_check(_shows_enemy(units[3]), "턴 순서 초상 위에 머물면 그 적만 보임")
	hud.unit_hovered.emit(null)
	_check(_shows_counts(both), "초상에서 떠나면 모든 적의 붉은 칸으로 돌아감")
	hud.unit_hovered.emit(units[3])
	await _threat_dwell()
	hud.call("_build_portraits", turns)
	_check(_shows_counts(both), "초상 버튼을 다시 만들면 낡은 초상 호버는 풀림")
	hud.unit_hovered.emit(units[0])
	await _threat_dwell()
	_check(_shows_counts(both), "아군 초상을 올려도 위협 표시는 바뀌지 않음")
	units[3].hit_points = 0
	battle.call("_update_turn_ui")
	_check(_shows_counts(_expected_counts([units[2]])), "쓰러진 적의 위협은 사라짐")
	units[3].hit_points = units[3].get_max_hit_points()
	battle.preparation.visible = true
	await _key(KEY_T)
	_check(battle.threat_visible, "정비 화면에서는 T를 무시")
	battle.preparation.visible = false
	await _key(KEY_T)
	_check(not battle.threat_visible and _shows_counts({}), "정비 화면을 닫고 T로 끔")
	_reset_units()


## 위협 범위 갱신은 행동 중(busy)에는 건너뛰고 행동이 끝나면 한 번 반영한다(#840).
func _test_threat_skipped_while_busy() -> void:
	_reset_units()
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	# 야만인은 이동력 6 + 근접 1이라 7칸까지 닿는다. 맵 맨 아랫줄이 남도록 (4, 1)에 둔다. 궁수는 맵 전체에 닿는다.
	units[2].cell = Vector2i(4, 1)
	units[3].cell = Vector2i(8, 2)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	await _key(KEY_T)
	var before: Dictionary[Vector2i, int] = battle.map.threat_counts.counts
	_check(not before.is_empty() and _shows_counts(_expected_counts([units[2], units[3]])), "위협 켬: 붉은 칸 표시")
	actions.busy = true
	units[3].hit_points = 0
	battle.call("_update_turn_ui")
	_check(_shows_counts({}), "행동 중에는 붉은 칸을 지우고 다시 계산하지 않음")
	await _key(KEY_T)
	await _key(KEY_T)
	_check(battle.threat_visible and _shows_counts({}), "행동 중에 T를 껐다 켜도 붉은 칸이 나타나지 않음")
	actions.busy = false
	battle.call("_update_turn_ui")
	_check(_shows_counts(_expected_counts([units[2]])) and battle.map.threat_counts.counts != before,
		"행동이 끝나면 위협 범위를 갱신")
	# 바위 썰매의 이동 칸은 옮겨질 아군의 칸이므로, 시전자가 선 칸의 수만 센다.
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	# 야만인은 (4, 8)까지 닿고 전사가 선 (4, 9)에는 닿지 않는다.
	battle.set("movement_cells", [Vector2i(4, 8)] as Array[Vector2i])
	_check((battle.call("_threat_counts", battle.call("_threat_enemies")) as Dictionary).keys() == [Vector2i(4, 8)], "걸어갈 칸은 셈: " + str(battle.call("_threat_counts", battle.call("_threat_enemies"))))
	selection.set("_selected_action", "rock_sled")
	_check((battle.call("_threat_counts", battle.call("_threat_enemies")) as Dictionary).is_empty(), "다른 유닛을 옮길 칸은 세지 않음: " + str(battle.call("_threat_counts", battle.call("_threat_enemies"))))
	selection.reset()
	battle.call("_update_turn_ui")
	# 낭떠러지의 가린 둘레는 뛰거나 미는 동작을 고른 동안에만 비춘다.
	var hidden: Node2D = battle.map.pit_rims.get_node("Hidden") as Node2D
	_check(not hidden.visible, "평소에는 가린 낭떠러지 둘레를 비추지 않음")
	battle.call("_on_action_selected", "jump")
	_check(hidden.visible, "점프를 고르면 가린 낭떠러지 둘레를 비춤")
	selection.reset()
	battle.call("_update_turn_ui")
	_check(not hidden.visible, "점프를 그만두면 다시 감춤")
	# 전투 시작 전에는 아군들이 첫 턴에 갈 수 있는 칸에서 같은 뜻으로 보인다.
	battle.waiting_for_start = true
	battle.call("_update_turn_ui")
	var opening: Dictionary[Vector2i, int] = {}
	for ally: CombatUnit in [units[0], units[1]]:
		var stands: Array[Vector2i] = [ally.cell]
		stands.append_array(actions.grid.reachable_cells(ally, ally.get_movement()).keys())
		for cell: Vector2i in stands:
			if cell in actions.threat_cells(units[2], ally.cell):
				opening[cell] = 1
	_check(_shows_counts(opening), "전투 시작 전의 T는 아군이 첫 턴에 갈 수 있는 칸 가운데 맞을 수 있는 칸을 보임: %s" % [opening])
	battle.waiting_for_start = false
	battle.call("_update_turn_ui")
	units[3].hit_points = units[3].get_max_hit_points()
	await _key(KEY_T)
	_reset_units()


func _test_group_keyboard() -> void:
	_reset_units()
	var portraits: Dictionary = hud.get("_portraits")
	hud.end_button.grab_focus()
	await _tab()
	_check(turns.current_unit == units[1] and hud.end_button.has_focus(),
		"Tab은 묶음의 다음 아군을 고르고 UI 포커스를 옮기지 않음")
	await _tab(true)
	_check(turns.current_unit == units[0], "Shift+Tab은 묶음의 이전 아군으로 순환")
	units[0].spend_movement(2)
	units[0].spend_resource(CombatUnit.TurnResource.ACTION)
	hud.end_button.pressed.emit()
	var ended: Color = FramePixels.face((portraits[units[0]] as Button).get_theme_stylebox("normal"))
	_check(is_equal_approx(ended.r, ended.g) and is_equal_approx(ended.g, ended.b), "턴 종료한 초상은 회색")
	await _tab()
	_check(turns.current_unit == units[0] and not turns.is_turn_finished(units[0])
		and units[0].movement_left == 1 and units[0].action_left == 0,
		"Tab은 종료한 아군도 포함하며 자원 회복 없이 종료를 해제")
	var selected: StyleBox = (portraits[units[0]] as Button).get_theme_stylebox("normal")
	var grouped: StyleBox = (portraits[units[1]] as Button).get_theme_stylebox("normal")
	var outside: StyleBox = (portraits[units[2]] as Button).get_theme_stylebox("normal")
	_check(FramePixels.ring(selected) == CombatTurnHud.FOCUS_COLOR and FramePixels.ring(grouped) == CombatTurnHud.TEXT_PRIMARY,
		"조작 중 초상은 금색, 현재 묶음의 다른 초상은 밝은 테두리")
	_check(FramePixels.ring(outside) == CombatTurnHud.TEAM_ENEMY_COLOR
		and FramePixels.face(outside).r > FramePixels.face(outside).b, "묶음 밖 초상도 팀색 유지")
	units[1].is_stunned = true
	await _tab()
	_check(turns.current_unit == units[0], "Tab은 기절한 아군을 건너뜀")
	units[1].is_stunned = false
	actions.busy = true
	await _tab()
	_check(turns.current_unit == units[0], "이동·행동 연출 중 Tab 전환 잠금")
	actions.busy = false
	hud.reaction_dialog.popup_centered()
	await _tab()
	_check(turns.current_unit == units[0], "반응 확인 창 중 Tab 전환 잠금")
	hud.reaction_dialog.hide()
	hud.get_node("Result").show()
	await _tab()
	_check(turns.current_unit == units[0], "결과 창 중 Tab 전환 잠금")
	hud.get_node("Result").hide()
	turns.end_turn()
	turns.end_turn()
	var enemy: CombatUnit = turns.current_unit
	await _tab()
	_check(turns.current_unit == enemy and not enemy.is_ally, "적 턴 중 Tab 전환 잠금")
	_reset_units()


func _test_skill_bar_keys() -> void:
	_reset_units()
	units[0].potions.assign(["healing_potion"])
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	root.gui_release_focus()
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var timer: Timer = hud.get("_tooltip").get("_timer") as Timer
	var slots: Array[Button] = hud.get("_action_slots")
	var hotkey_slots: Array[Button] = hud.get("_hotkey_slots")
	var by_button: Dictionary[Button, String] = {}
	var expected: Array[Button] = []
	for action: String in CombatActionRules.NAMES:
		by_button[hud.get("_actions")[action]] = action
	for group: Array in CombatActionRules.GROUPS:
		for action: String in group:
			var button: Button = hud.get("_actions")[action]
			if button.is_visible_in_tree():
				expected.append(button)
	_check(slots == expected, "방향키 순서는 보이는 스킬 버튼의 왼쪽부터")
	_check(slots.map(func(button: Button) -> String: return by_button[button]) == ["attack", "sweep", "cross_slash", "battle_cry",
		"holy_veil", "steel_charge", "shove", "jump", "potion", "opportunity", "counter"], "전사 방향키 순서는 행동·보조 행동·반응 묶음 순")
	_check(hotkey_slots.map(func(button: Button) -> String: return by_button[button]) == ["attack", "sweep", "cross_slash", "battle_cry",
		"holy_veil", "steel_charge", "shove", "jump", "potion"], "#910: 숫자 키 1~9는 패시브·반응을 제외한 행동·보조 앞 9칸")
	# 패시브는 숫자 키와 방향키 목록 모두에서 제외된다.
	for passive_btn: Button in (hud.get("_passives") as Dictionary).values():
		_check(passive_btn not in hotkey_slots and passive_btn not in slots, "#910: 패시브 칸은 숫자 키 1~9에서 제외")
	var disabled_seen: int = 0
	var pressed_seen: int = 0
	# 숫자 키는 1~9뿐이다. 10번째 이후 보조 행동과 반응(기회 공격, 반격)은 방향키·D-pad로만 간다.
	for slot: int in range(mini(hotkey_slots.size(), 9)):
		var button: Button = hotkey_slots[slot]
		var action: String = by_button[button]
		var before: String = selection.selected_action
		await _key(KEY_1 + slot)
		# 포커스가 옮겨지지 않으면 설명 타이머가 돌지 않아 기다리지 않는다.
		if button.has_focus():
			await timer.timeout
			await process_frame
		_check(button.has_focus(true) and _shows_card(hud.get("_tooltip") as HoverTooltip, action),
			"숫자 키 %d는 %s에 보이는 포커스와 상세 설명을 줌" % [slot + 1, action])
		var reaction: bool = action in CombatActionRules.GROUPS[2]
		if button.disabled:
			disabled_seen += 1
			_check("지금 사용 불가" in hud.action_tooltip_text(action) and selection.selected_action == before,
				"비활성 버튼은 이유만 보이고 선택하지 않음: " + action)
		elif not reaction:
			pressed_seen += 1
			_check(selection.selected_action == action, "숫자 키는 활성 버튼을 선택: " + action)
		selection.finish_execution()
		battle.call("_update_turn_ui")
	_check(disabled_seen > 0 and pressed_seen > 1, "숫자 키 검사는 활성·비활성 버튼을 모두 포함")
	# AZERTY의 숫자 1 자리는 &를 보낸다. 자리로 고른다.
	await _key(KEY_AMPERSAND, KEY_1)
	_check(slots[0].has_focus(true), "숫자 키는 자판 배열과 관계없이 윗줄 자리로 고름")
	if slots.size() < 9:
		await _key(KEY_1 + slots.size())
		_check(slots[0].has_focus(), "빈 숫자 키는 포커스를 옮기지 않음")
	var jump: Button = hud.get("_actions")["jump"]
	var potion: Button = hud.get("_actions")["potion"]
	_check(potion in slots and potion.disabled and jump in slots and not jump.disabled,
		"입력 fixture: 물약은 비활성, 점프는 활성")
	slots[0].grab_focus()
	await _key(KEY_RIGHT)
	_check(slots[1].has_focus(), "오른쪽 방향키는 다음 스킬 버튼으로 이동")
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	_check(slots[0].has_focus(), "왼쪽 방향키는 첫 버튼에서 멈춤")
	slots.back().grab_focus()
	await _joypad(JOY_BUTTON_DPAD_RIGHT)
	_check(slots.back().has_focus(), "D-pad 오른쪽은 마지막 버튼에서 멈춤")
	await _joypad(JOY_BUTTON_DPAD_LEFT)
	_check(slots[slots.size() - 2].has_focus(), "D-pad 왼쪽도 스킬 바 안에서 이동")
	jump.grab_focus()
	await _key(KEY_ENTER)
	_check(selection.selected_action == "jump", "Enter는 포커스된 스킬을 선택")
	selection.finish_execution()
	await _joypad(JOY_BUTTON_A)
	_check(selection.selected_action == "jump", "컨트롤러 확인 버튼은 포커스된 스킬을 선택")
	selection.finish_execution()
	potion.grab_focus()
	await _key(KEY_ENTER)
	await _joypad(JOY_BUTTON_A)
	_check(selection.selected_action == "attack", "비활성 버튼은 Enter·확인 버튼으로 선택되지 않음")
	jump.grab_focus()
	await _key(KEY_SPACE)
	_check(selection.selected_action == "attack", "Space는 포커스된 스킬을 누르지 않음")
	# Esc는 일시정지 메뉴를 연다(#286). 다시 누르면 닫는다.
	await _key(KEY_ESCAPE)
	var pause_menu: PauseMenu = battle.get("pause_menu") as PauseMenu
	_check(pause_menu.visible and paused, "Esc는 일시정지 메뉴를 엶")
	await _key(KEY_ESCAPE)
	_check(not pause_menu.visible and not paused and selection.selected_action == "attack"
		and turns.current_unit == units[0], "Esc는 스킬 선택과 조작 유닛을 바꾸지 않음")
	await _tab()
	_check(turns.current_unit == units[1], "스킬 버튼 포커스 중에도 Tab은 아군 전환")
	await _tab()
	root.gui_release_focus()
	await _key(KEY_RIGHT)
	_check(slots[0].has_focus(true) and selection.selected_action == "attack",
		"포커스가 없으면 방향키는 첫 스킬 버튼에 포커스만 줌")
	root.gui_release_focus()
	await _joypad(JOY_BUTTON_DPAD_LEFT)
	_check(slots[0].has_focus(true), "포커스가 없으면 D-pad도 스킬 바로 진입")
	var lock: Callable = func(state: String, locked: bool) -> void:
		match state:
			"reaction":
				if locked:
					hud.reaction_dialog.popup_centered()
				else:
					hud.reaction_dialog.hide()
			"result":
				hud.get_node("Result").visible = locked
			"preparation":
				(battle.get("preparation") as Control).visible = locked
			"busy":
				actions.busy = locked
	for state: String in ["reaction", "result", "preparation", "busy"]:
		root.gui_release_focus()
		lock.call(state, true)
		# 반응 창은 키를 먼저 가져갈 수 있어 잠금 조건도 직접 확인한다.
		_check(not battle.call("_ally_input_open"), "아군 키 입력 잠금: " + state)
		await _key(KEY_3)
		await _key(KEY_RIGHT)
		_check(root.gui_get_focus_owner() == null and selection.selected_action == "attack",
			"잠긴 화면에서 숫자 키·방향키는 스킬을 고르지 않음: " + state)
		lock.call(state, false)
	turns.end_turn()
	turns.end_turn()
	_check(not turns.current_unit.is_ally, "입력 fixture: 적 턴")
	battle.call("_update_turn_ui")
	root.gui_release_focus()
	await _key(KEY_1)
	await _key(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == null and selection.selected_action == "attack",
		"적 턴에 숫자 키·방향키는 스킬을 고르지 않음")
	units[0].potions.clear()
	_reset_units()
	battle.call("_update_turn_ui")


func _joypad(button: JoyButton) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	await _press(event)


func _test_rock_preview_guidance() -> void:
	_reset_units()
	var actor: CombatUnit = units[0]
	var origin: Vector2i = Vector2i(5, 5)
	var directions: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	var labels: Array[String] = ["오른쪽 아래", "왼쪽 아래", "왼쪽 위", "오른쪽 위"]
	for index: int in range(directions.size()):
		actions.grid.props.clear()
		var direction: Vector2i = directions[index]
		actor.cell = origin - direction
		units[1].cell = Vector2i.ZERO
		units[2].cell = origin + direction * 2
		units[3].cell = Vector2i(9, 9)
		var rock: CombatGrid.Prop = actions.create_prop(origin, "rock")
		battle.call("_on_action_selected", "attack")
		await _click(battle.map.get_global_transform_with_canvas() * (battle.map.map_to_surface(origin) + Vector2(0, -8)))
		_check(labels[index] in hud.preview_label.text and "방향 " not in hud.preview_label.text,
			"바위 미리보기는 화면 방향을 표시: " + labels[index])
		_check("3칸 · 끝까지 굴러가 멈춤" in hud.preview_label.text and "적 피해 4: " + units[2].get_display_name() in hud.preview_label.text
			and "좌클릭 한 번 더: 굴리기" in hud.preview_label.text,
			"네 방향에서 거리·충돌 대상·피해와 다시 누르는 까닭을 보임")
		_check(actor.action_left == 1 and rock.cell == origin and units[2].hit_points == units[2].get_max_hit_points(),
			"첫 클릭은 바위·HP·행동을 변경하지 않음")
		actions.grid.blocked_cells.append(origin + direction)
		battle.call("_update_turn_ui")
		_check(labels[index] in hud.preview_label.text and "0칸 · 벽에 막혀 멈춤" in hud.preview_label.text and "피해 4" not in hud.preview_label.text, "즉시 정지해도 방향·거리·정지 원인 보존")
		actions.grid.blocked_cells.erase(origin + direction)
	actions.grid.props.clear()
	_reset_units()


## F는 겨눈 적의 명중률 계산을 펼치고 접는다. 단축키로 고른 스킬의 설명이 뒤늦게 떠서 가로채지 않고, 떠 있는 설명은 그대로 고정한다.
func _test_aim_detail_key() -> void:
	_reset_units()
	actions.grid.props.clear()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(2, 6)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(4, 3)
	battle.call("_update_turn_ui")
	var tip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	var shown: Callable = func() -> bool: return "내 주사위" in hud.aim_tag.shown_text()
	await _key(KEY_1)
	battle.call("preview_enemy", units[2])
	await process_frame
	_check(hud.aim_tag.visible and not shown.call(), "겨누면 확률과 까닭만 보임: " + hud.aim_tag.shown_text())
	await _key(KEY_F)
	_check(shown.call() and not tip.pinned.is_open(), "단축키로 고른 스킬로 겨눈 채 F를 누르면 계산을 펼침: " + hud.aim_tag.shown_text())
	await create_timer(0.7, true, false, true).timeout
	_check(not tip.visible, "펼친 뒤 스킬 설명이 뒤늦게 뜨지 않음")
	battle.call("preview_enemy", units[3])
	await process_frame
	_check(shown.call(), "다른 적을 겨눠도 펼친 채임: " + hud.aim_tag.shown_text())
	await _key(KEY_F)
	_check(not shown.call() and not tip.pinned.is_open(), "F를 한 번 더 누르면 접음: " + hud.aim_tag.shown_text())
	var pad: InputEventJoypadButton = InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_Y
	await _press(pad)
	_check(shown.call(), "컨트롤러 위쪽 버튼도 펼침")
	# 설명이 떠 있으면 F는 그 설명을 고정하고, 고정한 창이 있으면 먼저 그 창을 닫는다.
	var button: Button = hud.action_button("attack")
	button.mouse_entered.emit()
	await create_timer(0.7, true, false, true).timeout
	if tip.visible:
		await _key(KEY_F)
		_check(tip.pinned.is_open() and shown.call(), "스킬 설명이 떠 있으면 F는 그 설명을 고정함")
		await _key(KEY_F)
		_check(not tip.pinned.is_open() and shown.call(), "고정한 창은 F로 먼저 닫힘")
	else:
		_check(false, "스킬 버튼에 올리면 설명이 뜸")
	button.mouse_exited.emit()
	hud.aim_tag.toggle_detail()
	(battle.get("selection") as CombatSelection).reset()
	battle.call("_update_turn_ui")


## 휩쓸기(#426): 주변 칸을 좌클릭하면 영향 칸과 대상별 명중률을 보이고, 같은 칸을 다시 좌클릭하면 실행한다.
func _test_sweep_input() -> void:
	_reset_units()
	actions.grid.props.clear()
	var actor: CombatUnit = units[0]
	var map: TileMapLayer = battle.map
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	actor.cell = Vector2i(4, 4)
	units[1].cell = Vector2i(3, 5)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(4, 3)
	battle.call("_update_turn_ui")
	battle.call("_on_action_selected", "sweep")
	var overlays: Array = map.get("_overlays")
	_check(selection.selected_action == "sweep" and "공격할 방향" in hud.preview_label.text
		and overlays.size() == 8, "휩쓸기를 고르면 안내와 고를 수 있는 주변 8칸을 보임")
	_check(overlays.all(func(overlay: Polygon2D) -> bool: return overlay.color == (overlays[0] as Polygon2D).color),
		"고를 수 있는 주변 칸은 기본 공격 대상과 관계없이 같은 색")
	await _click(units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y))
	_check(selection.preview_cell == units[2].cell and units[2].is_previewed and units[3].is_previewed
		and actor.action_left == 1, "적 칸을 눌러도 그 칸을 정면으로 미리보기")
	await process_frame
	var chance_tags: Array[CombatAimTag] = hud.get("_chance_tags")
	_check(chance_tags.size() == 2 and not hud.aim_tag.visible and chance_tags.all(func(tag: CombatAimTag) -> bool:
		return tag.visible and tag.shown_text().ends_with("%")), "여러 적을 겨누면 적마다 작은 명중률 표가 붙음")
	# 전사 자신의 스프라이트가 주변 칸 바닥에 걸쳐도 마름모 칸 위치로 그 칸을 고른다(#735).
	var covered_cell: Vector2i = actor.cell - Vector2i(1, 0)
	var covered: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(covered_cell)
	await _click(covered)
	_check(selection.preview_cell == covered_cell, "자기 스프라이트가 걸친 주변 칸도 마름모 클릭으로 정면 미리보기")
	# 빈 칸 (4, 5)를 정면으로 두면 왼쪽 옆 (5, 4)의 적만 맞고 앞오른쪽 (3, 5)의 아군은 맞지 않는다.
	var facing: Vector2i = Vector2i(4, 5)
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(facing)
	await _click(point)
	var chance: String = "명중 %d%%" % roundi(actions.sweep_preview(actor, units[2]).chance * 100.0)
	overlays = map.get("_overlays")
	_check(selection.preview_cell == facing and hud.aim_tag.visible and chance in hud.aim_tag.shown_text() and "대상 1명" in hud.preview_label.text
		and overlays.size() == actions.grid.sweep_cells(actor.cell, facing).size() and units[2].is_previewed
		and not units[1].is_previewed and not units[3].is_previewed and actor.action_left == 1,
		"빈 칸 첫 좌클릭은 영향 칸과 맞을 적 옆의 명중률 미리보기: " + hud.preview_label.text)
	var saved_dice: CombatDice = actions.dice
	actions.dice = ScriptedDice.new([15, 4], [20, 20])
	await _click(point)
	_check(units[2].hit_points == units[2].get_max_hit_points() - 4 and actor.action_left == 0
		and units[1].hit_points == units[1].get_max_hit_points() and selection.selected_action == "attack",
		"같은 칸을 다시 좌클릭하면 실행: ⌈8 ÷ 2⌉ 피해, 아군 제외")
	actions.dice = saved_dice
	# #407 답 5a: 반달에 적이 없어도 같은 칸을 다시 좌클릭하면 실행하고 행동을 소비한다.
	# 정면은 바닥 타일이 없는 낭떠러지 칸으로 둔다. 칠한 칸이면 눌러서 고를 수 있어야 한다.
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	actor.action_left = 1
	facing = Vector2i(3, 4)
	var tile_source: int = map.get_cell_source_id(facing)
	var tile_atlas: Vector2i = map.get_cell_atlas_coords(facing)
	map.erase_cell(facing)
	actions.grid.pits = [facing]
	battle.call("_on_action_selected", "sweep")
	point = map.get_global_transform_with_canvas() * map.map_to_surface(facing)
	await _click(point)
	_check(selection.preview_cell == facing and "대상 없음" in hud.preview_label.text
		and "좌클릭 한 번 더: 베기" in hud.preview_label.text and actor.action_left == 1,
		"타일 없는 낭떠러지 정면도 첫 좌클릭에 빈 반달 실행 안내와 함께 미리보기: " + hud.preview_label.text)
	await _click(point)
	_check(actor.action_left == 0 and selection.selected_action == "attack", "빈 반달도 같은 칸을 다시 좌클릭하면 실행")
	actions.grid.pits.clear()
	map.set_cell(facing, tile_source, tile_atlas)
	_reset_units()


## 효시(#500): 아무 칸이나 좌클릭해 방향을 고르면 겨눈 선과 띠, 대상별 의지 내성 성공률을 보이고, 같은 칸을 다시 좌클릭하면 실행한다.
func _test_whistle_input() -> void:
	_reset_units()
	actions.grid.props.clear()
	var actor: CombatUnit = units[1]
	var map: TileMapLayer = battle.map
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	turns.select_unit(actor)
	actor.cell = Vector2i(4, 4)
	units[0].cell = Vector2i(6, 5)
	units[2].cell = Vector2i(6, 4)
	units[3].cell = Vector2i(6, 8)
	battle.call("_update_turn_ui")
	var button: Button = (hud.get("_actions") as Dictionary)["whistle"] as Button
	_check(button.icon != null and "15 이상" in hud.action_tooltip_text("whistle") and "전투마다 1회 · 1회 남음" in hud.action_tooltip_text("whistle")
		and "산만함 2턴" in hud.action_tooltip_text("whistle")
		and "산만함: 명중굴림과 내성굴림 불리" in hud.action_tooltip_text("whistle"),
		"효시 버튼은 아이콘과 호버(DC·횟수·산만함 효과)를 가짐: " + hud.action_tooltip_text("whistle").replace("\n", " | "))
	await _hover_point(Vector2(-4000, -4000))
	battle.call("_on_action_selected", "whistle")
	var overlays: Array = map.get("_overlays")
	_check(selection.selected_action == "whistle" and "쏠 방향" in hud.preview_label.text and "대상 1명" in hud.preview_label.text
		and selection.preview_cell == Vector2i(-1, -1)
		and overlays.size() == actions.grid.band_cells(actor.cell, units[2].cell).size() + 1,
		"효시를 고르면 마우스를 올리기 전에도 가장 가까운 적 쪽으로 닿는 띠를 보기로 보임: " + hud.preview_label.text)
	# 누르기 전에도 마우스가 올라간 먼 칸 쪽으로 겨눈 선과 띠, 적 수를 보인다. 동쪽 세 줄에는 (6, 4)의 적만 있다.
	await _hover_point(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(7, 4)))
	_check(selection.preview_cell == Vector2i(-1, -1) and "대상 1명" in hud.preview_label.text and map.has_node("AimLine")
		and overlays.size() == actions.grid.band_cells(actor.cell, Vector2i(7, 4)).size() + 1,
		"마우스만 올려도 겨눈 선과 띠, 적 수를 표시: " + hud.preview_label.text)
	var facing: Vector2i = Vector2i(5, 4)
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(facing)
	await _click(point)
	overlays = map.get("_overlays")
	var chance: String = CombatActionRules.save_chance_text(actor, units[2], "whistle")
	_check(selection.preview_cell == facing and chance in hud.preview_label.text and "의지 내성 성공률" in hud.preview_label.text
		and overlays.size() == actions.grid.band_cells(actor.cell, facing).size() + 1 and units[2].is_previewed
		and not units[0].is_previewed and not units[3].is_previewed and actor.action_left == 1,
		"첫 좌클릭은 띠와 대상별 의지 내성 성공률 미리보기: " + hud.preview_label.text)
	var aim_line: CombatAimView = map.get_node_or_null("AimLine") as CombatAimView
	var toward: Vector2 = map.map_to_local(facing) - map.map_to_local(actor.cell)
	_check(aim_line != null and aim_line in overlays and aim_line.has_beam()
		and (aim_line.to - aim_line.from).normalized().is_equal_approx(toward.normalized()),
		"고정한 방향으로 겨눈 선을 그림")
	var aim_line_ends: Array[Vector2] = [aim_line.from, aim_line.to]
	await _hover_point(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(4, 2)))
	_check(selection.preview_cell == facing and chance in hud.preview_label.text and map.has_node("AimLine")
		and [(map.get_node("AimLine") as CombatAimView).from, (map.get_node("AimLine") as CombatAimView).to] == aim_line_ends, "고정한 뒤에는 마우스를 옮겨도 겨눈 선이 그대로임")
	var saved_dice: CombatDice = actions.dice
	actions.dice = ScriptedDice.new([2], [units[2].get_ability_sides(CombatUnit.Ability.WILL)])
	await _click(point)
	_check(units[2].distracted_turns == 2 and actor.action_left == 0 and actor.whistle_left == 0 and units[0].distracted_turns == 0
		and selection.selected_action == "attack", "같은 칸을 다시 좌클릭하면 실행: 띠 안의 적만 산만함, 아군 제외")
	hud.peek_unit(null)  # 마우스가 머문 유닛 대신 고른 유닛을 본다.
	hud.show_unit(units[2])
	_check("산만함 2턴" in hud.status_text(), "유닛 패널 상태 줄에 산만함 2턴: " + hud.status_text())
	actions.dice = saved_dice
	# 먼 칸도 방향이 된다. 궁수 자신의 칸을 누르면 미리보기만 지운다. 적이 없는 방향도 안내와 함께 고를 수 있다.
	actor.action_left = 1
	actor.whistle_left = 1
	units[2].distracted_turns = 0
	units[2].distracted_source = null
	battle.call("_on_action_selected", "whistle")
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(7, 4)))
	_check(selection.preview_cell == Vector2i(7, 4) and chance in hud.preview_label.text and actor.action_left == 1,
		"주변이 아닌 먼 칸도 방향이 됨: " + hud.preview_label.text)
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(actor.cell))
	_check(selection.preview_cell == Vector2i(-1, -1) and actor.action_left == 1, "궁수 자신의 칸은 방향이 될 수 없음")
	units[2].cell = Vector2i(8, 8)
	units[0].cell = Vector2i(0, 0)
	battle.call("_update_turn_ui")
	var empty_facing: Vector2i = Vector2i(4, 3)
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(empty_facing))
	_check(selection.preview_cell == empty_facing and "대상 없음" in hud.preview_label.text, "적이 없는 방향도 안내와 함께 미리보기")
	_reset_units()
