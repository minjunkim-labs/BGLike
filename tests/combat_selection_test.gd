extends SceneTree
## CombatSelection 심화 interface 헤드리스 검사(#771): 2클릭 확정, 명령 반환, 미리보기 스냅샷, 엄폐·바닥 아이템 호버.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var selection: CombatSelection = CombatSelection.new()


const ScriptedDice = preload("res://tests/scripted_dice.gd")

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("Combat selection: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _fixture() -> Fixture:
	var f: Fixture = Fixture.new()
	var specs: Array[Array] = [
		[CombatUnit.Kind.WARRIOR, true, Vector2i(3, 4)],
		[CombatUnit.Kind.ARCHER, true, Vector2i(3, 6)],
		[CombatUnit.Kind.WARRIOR, false, Vector2i(4, 4)],
		[CombatUnit.Kind.ARCHER, false, Vector2i(7, 6)]
	]
	for spec: Array in specs:
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = spec[0]
		unit.is_ally = spec[1]
		unit.cell = spec[2]
		unit.hit_points = unit.get_max_hit_points()
		f.units.append(unit)
		_created.append(unit)
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	f.actions.initialize(f.units, f.turns)
	return f


func _run() -> void:
	_test_target_mode_classification()
	_test_self_action_two_click()
	_test_move_and_jump_preview_and_confirm()
	_test_target_unit_and_shove_preview()
	_test_aim_and_facing_commands()
	_test_whistle_hover_and_lock()
	_test_note_view()
	_test_sweep_front_candidates()
	_test_corner_blocked_notes()
	_test_direction_names()
	_test_cover_blocking_and_hover()
	_test_floor_loot_hover_priority()
	_test_prop_preview_and_confirm()
	_test_inspection_and_reset_invariants()
	await _test_stand_up_command()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat selection: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_target_mode_classification() -> void:
	_check(CombatActionRules.target_mode("attack") == CombatActionRules.TargetMode.TARGET_UNIT, "기본 공격은 TARGET_UNIT")
	_check(CombatActionRules.target_mode("shove") == CombatActionRules.TargetMode.TARGET_UNIT, "밀치기는 TARGET_UNIT")
	_check(CombatActionRules.target_mode("oil_throw") == CombatActionRules.TargetMode.AIM_CELL, "기름병 던지기는 AIM_CELL")
	_check(CombatActionRules.target_mode("firework_arrow") == CombatActionRules.TargetMode.AIM_CELL, "폭죽 화살은 AIM_CELL")
	_check(CombatActionRules.target_mode("sweep") == CombatActionRules.TargetMode.FACING, "휩쓸기는 FACING")
	_check(CombatActionRules.target_mode("whistle") == CombatActionRules.TargetMode.FACING, "효시는 FACING")
	_check(CombatActionRules.target_mode("holy_veil") == CombatActionRules.TargetMode.SELF, "성스러운 장막은 SELF")
	_check(CombatActionRules.target_mode("jump") == CombatActionRules.TargetMode.MOVE, "점프는 MOVE")
	_check(CombatActionRules.target_mode("moving_shot") == CombatActionRules.TargetMode.MOVE, "무빙샷은 MOVE")
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	archer.is_ally = true
	_check(not CombatActionRules.belongs_to(archer, "moving_shot"), "장비 없는 궁수는 무빙샷 선택 불가")
	archer.armor = CombatLoot.new().make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	_check(CombatActionRules.belongs_to(archer, "moving_shot"), "유유자적이 무빙샷을 부여")
	archer.free()


func _test_self_action_two_click() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var first: CombatSelection.Command = f.selection.choose_action(warrior, f.actions, "holy_veil")
	_check(first.is_empty() and f.selection.selected_action == "holy_veil", "자기 대상 동작 첫 선택은 대기")
	var second: CombatSelection.Command = f.selection.choose_action(warrior, f.actions, "holy_veil")
	_check(second.kind == CombatSelection.Command.Kind.SELF and second.action == "holy_veil",
		"자기 대상 동작 재선택은 SELF 명령 반환")
	f.selection.finish_execution()
	_check(f.selection.selected_action == "attack", "실행 완료 후 기본 공격으로 복귀")


func _test_move_and_jump_preview_and_confirm() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var dest: Vector2i = Vector2i(2, 4)
	f.actions.grid.water_cells.append(dest)
	var first: CombatSelection.Command = f.selection.choose_move(warrior, f.actions, dest)
	_check(first.is_empty() and f.selection.selected_action == "move" and f.selection.preview_cell == dest,
		"이동 첫 우클릭은 경로 미리보기")
	var preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(not preview.show_move_mode and "물:" in preview.target_note,
		"물 칸 도착 미리보기는 안내 표시를 켜고 물 규칙을 적는다: " + preview.target_note)
	var second: CombatSelection.Command = f.selection.choose_move(warrior, f.actions, dest)
	_check(second.kind == CombatSelection.Command.Kind.MOVE and second.cell == dest
		and f.selection.preview_path.is_empty(), "같은 칸 재우클릭은 MOVE 명령 반환 후 미리보기 해제")

	f.selection.choose_action(warrior, f.actions, "jump")
	var jump_preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(not jump_preview.show_move_mode and "점프" in jump_preview.target_note and not jump_preview.movement_cells.is_empty(),
		"점프 선택 시 착지 후보 칸과 사용 안내가 스냅샷에 담긴다")
	var jump_cell: Vector2i = jump_preview.movement_cells[0]
	_check(f.selection.takes_landing(warrior, f.actions, jump_cell), "점프를 고르면 좌클릭이 착지 칸을 고른다")
	var jump_first: CombatSelection.Command = f.selection.choose_landing(warrior, f.actions, jump_cell)
	_check(jump_first.is_empty() and f.selection.preview_cell == jump_cell, "점프 첫 좌클릭은 착지 미리보기")
	f.selection.choose_landing(warrior, f.actions, warrior.cell)
	_check(f.selection.selected_action == "jump" and f.selection.preview_path.is_empty(), "뛸 수 없는 칸을 누르면 미리보기만 지우고 점프는 고른 채로 둔다")
	f.selection.choose_landing(warrior, f.actions, jump_cell)
	var walk: CombatSelection.Command = f.selection.choose_move(warrior, f.actions, jump_cell)
	_check(walk.is_empty() and f.selection.selected_action == "move", "점프 미리보기 중 같은 칸 우클릭은 뛰거나 걷지 않고 걷기 미리보기로 바꾼다")
	f.selection.choose_action(warrior, f.actions, "jump")
	f.selection.choose_landing(warrior, f.actions, jump_cell)
	var jump_second: CombatSelection.Command = f.selection.choose_landing(warrior, f.actions, jump_cell)
	_check(jump_second.kind == CombatSelection.Command.Kind.JUMP and jump_second.cell == jump_cell,
		"점프 재좌클릭은 JUMP 명령 반환")


func _test_target_unit_and_shove_preview() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var ally: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	var ally_cmd: CombatSelection.Command = f.selection.choose_unit(warrior, f.actions, ally)
	_check(ally_cmd.is_empty() and f.selection.preview_target == null, "기본 공격은 아군을 미리보기 대상으로 삼지 않음")
	var first: CombatSelection.Command = f.selection.choose_unit(warrior, f.actions, enemy)
	_check(first.is_empty() and f.selection.preview_target == enemy, "적 첫 좌클릭은 대상 미리보기")
	var preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(preview.preview_target == enemy and preview.attack_preview != null and enemy in preview.previewed_units,
		"대상 미리보기 스냅샷에 명중 예측과 강조 대상이 담긴다")
	warrior.action_left = 0
	var blocked_confirm: CombatSelection.Command = f.selection.choose_unit(warrior, f.actions, enemy)
	_check(blocked_confirm.is_empty() and f.selection.preview_target == enemy,
		"행동이 없으면 같은 적을 다시 클릭해도 확정하지 않는다")
	warrior.action_left = 1
	var second: CombatSelection.Command = f.selection.choose_unit(warrior, f.actions, enemy)
	_check(second.kind == CombatSelection.Command.Kind.TARGET and second.action == "attack" and second.target == enemy,
		"적 재좌클릭은 TARGET 명령 반환")

	f.selection.choose_action(warrior, f.actions, "shove")
	f.selection.choose_unit(warrior, f.actions, enemy)
	var shove_preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check("밀려나는 쪽: 오른쪽 아래" in shove_preview.target_note and "밀칠 확률" in shove_preview.target_note,
		"밀치기 미리보기 안내에 방향과 확률이 담긴다: " + shove_preview.target_note)
	# 밀려난 결과는 아군이 다칠 때만 경고다.
	var fall_cell: Vector2i = f.actions.grid.push_destination(warrior.cell, enemy.cell)
	f.actions.grid.pits = [fall_cell]
	for friendly: bool in [true, false]:
		enemy.is_ally = friendly
		var landing: CombatActionNote = f.selection._shove_note(warrior, f.actions, enemy)
		_check(("낙사" in landing.warnings) == friendly and ("낙사" in landing.facts) != friendly,
			"밀치기 낙사 안내는 아군이면 경고, 적이면 알림")
	_check("낙사" in f.selection._steel_charge_note(warrior, f.actions, enemy).facts, "강철 돌진도 적의 낙사는 알림")
	f.actions.grid.pits = []
	f.actions.grid.heights = {warrior.cell: 2, enemy.cell: 3}
	for friendly: bool in [true, false]:
		enemy.is_ally = friendly
		var fall_line: String = "낙하 피해 %d" % f.actions.fall_damage(enemy, fall_cell)
		var landing: CombatActionNote = f.selection._shove_note(warrior, f.actions, enemy)
		_check((fall_line in landing.warnings) == friendly and (fall_line in landing.facts) != friendly,
			"밀치기 낙하 피해 안내는 아군이면 경고, 적이면 알림: %s %s" % [landing.warnings, landing.facts])
	f.actions.grid.heights = {}
	# 보스는 밀리지 않으므로 착지 결과 대신 이유를 보인다.
	enemy.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	f.actions.grid.pits = [fall_cell]
	var boss_shove: CombatActionNote = f.selection._shove_note(warrior, f.actions, enemy)
	var boss_charge: CombatActionNote = f.selection._steel_charge_note(warrior, f.actions, enemy)
	_check(boss_shove.warnings == ["보스는 밀리지 않음"] and "보스는 밀리지 않음: 쓰러뜨려야 전진" in boss_charge.warnings
		and "낙사" not in boss_charge.facts, "보스 밀치기·강철 돌진 안내: %s %s" % [boss_shove.warnings, boss_charge.warnings])
	f.actions.grid.pits = []


func _test_aim_and_facing_commands() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	f.selection.choose_action(warrior, f.actions, "sweep")
	var before_face: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(before_face.movement_cells.is_empty() and not before_face.action_range_cells.is_empty()
		and "휩쓸기" in before_face.target_note,
		"휩쓸기 방향 선택 전에는 이동 칸을 걷어내고 주변 칸과 안내를 보인다")
	var face_cell: Vector2i = Vector2i(4, 4)
	var face_first: CombatSelection.Command = f.selection.choose_facing(warrior, f.actions, face_cell)
	_check(face_first.is_empty() and f.selection.preview_cell == face_cell, "휩쓸기 첫 좌클릭은 방향 미리보기")
	var face_preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(f.units[2] in face_preview.previewed_units and face_preview.chances.keys() == f.actions.sweep_targets(warrior, face_cell)
		and "맞을 적 %d명" % face_preview.chances.size() in face_preview.target_note,
		"휩쓸기 방향 미리보기에 맞을 적의 수와 적마다의 명중률이 담긴다: " + face_preview.target_note)
	var face_second: CombatSelection.Command = f.selection.choose_facing(warrior, f.actions, face_cell)
	_check(face_second.kind == CombatSelection.Command.Kind.FACING and face_second.action == "sweep"
		and face_second.cell == face_cell, "휩쓸기 재좌클릭은 FACING 명령 반환")

	f.selection.finish_execution()
	var archer: CombatUnit = f.units[1]
	f.turns.select_unit(archer)
	f.selection.choose_action(archer, f.actions, "trick_arrow")
	var aim_cell: Vector2i = Vector2i(5, 6)
	var aim_first: CombatSelection.Command = f.selection.choose_aim(archer, f.actions, aim_cell)
	_check(aim_first.is_empty() and f.selection.preview_cell == aim_cell, "장난스러운 화살 첫 클릭은 칸 미리보기")
	var aim_preview: CombatSelection.Preview = f.selection.build_preview(archer, f.actions, f.units)
	_check(aim_preview.movement_cells.is_empty() and aim_preview.action_range_cells == [aim_cell]
		and "장난스러운 화살" in aim_preview.target_note,
		"장난스러운 화살 스냅샷에 이동 칸 없이 목표 칸과 확률 안내가 담긴다")
	var aim_second: CombatSelection.Command = f.selection.choose_aim(archer, f.actions, aim_cell)
	_check(aim_second.kind == CombatSelection.Command.Kind.AIM and aim_second.action == "trick_arrow"
		and aim_second.cell == aim_cell, "장난스러운 화살 재클릭은 AIM 명령 반환")
	f.selection.choose_action(archer, f.actions, "firework_arrow")
	var move_after_aim: Vector2i = Vector2i(4, 6)
	f.selection.choose_aim(archer, f.actions, move_after_aim)
	var first_right_click: CombatSelection.Command = f.selection.choose_move(archer, f.actions, move_after_aim)
	_check(first_right_click.is_empty() and f.selection.selected_action == "move"
		and not f.selection.preview_path.is_empty(),
		"칸 조준 미리보기 뒤 같은 칸 첫 우클릭은 즉시 이동하지 않고 이동 경로를 미리 본다")
	var leaked_path: Array[Vector2i] = f.selection.preview_path
	leaked_path.clear()
	_check(not f.selection.preview_path.is_empty(), "preview_path getter는 내부 배열을 노출하지 않는다")


## 효시는 누르기 전에도 마우스가 가리키는 쪽의 띠와 적 수를 보이고, 누르면 방향을 고정한다(대각 이동 문서 2장).
func _test_whistle_hover_and_lock() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[1]
	f.turns.select_unit(archer)
	f.selection.choose_action(archer, f.actions, "whistle")
	var idle: CombatSelection.Preview = f.selection.build_preview(archer, f.actions, f.units)
	var nearest: CombatUnit = null
	for unit: CombatUnit in f.units:
		if not unit.is_ally and (nearest == null or archer.cell.distance_squared_to(unit.cell) < archer.cell.distance_squared_to(nearest.cell)):
			nearest = unit
	_check(idle.aim_line == nearest.cell and idle.action_range_cells == f.actions.grid.band_cells(archer.cell, nearest.cell)
		and f.selection.preview_cell == Vector2i(-1, -1) and "방향만 정함" in idle.target_note,
		"겨누기 전에는 가장 가까운 적 쪽의 띠를 보기로 보이고, 방향은 아직 고르지 않은 채다: " + idle.target_note)
	# 궁수 (3, 6)에서 (9, 6)으로 겨누면 동쪽 세 줄이라 y 5~7, x 4~9의 18칸이다. (7, 6)의 적만 걸리고 (4, 4)의 적은 벗어난다.
	var east: Vector2i = Vector2i(9, 6)
	var east_band: Array[Vector2i] = []
	for y: int in range(5, 8):
		for x: int in range(4, 10):
			east_band.append(Vector2i(x, y))
	_check(f.selection.set_hover_cell(east, f.actions), "효시를 겨누는 중에는 빈 칸 호버도 갱신이 필요하다고 알린다")
	var hover: CombatSelection.Preview = f.selection.build_preview(archer, f.actions, f.units)
	_check(f.selection.preview_cell == Vector2i(-1, -1) and hover.aim_line == east and hover.action_range_cells == east_band,
		"먼 칸에 올리기만 해도 겨눈 선과 띠를 보인다: %s" % str(hover.action_range_cells))
	_check("맞을 적 1명" in hover.target_note and "방향만 정함" in hover.target_note
		and hover.previewed_units == [f.units[3]], "호버 안내에 띠에 걸리는 적 수가 담긴다: " + hover.target_note)
	# (4, 4)는 방향 (1, -2)다. 두 적 가운데 그 칸의 적만 걸린다.
	f.selection.set_hover_cell(Vector2i(4, 4), f.actions)
	hover = f.selection.build_preview(archer, f.actions, f.units)
	_check(hover.aim_line == Vector2i(4, 4) and hover.previewed_units == [f.units[2]] and "맞을 적 1명" in hover.target_note,
		"8방향이 아닌 각도로도 겨눈다: " + hover.target_note)
	f.selection.set_hover_cell(Vector2i(0, 0), f.actions)
	hover = f.selection.build_preview(archer, f.actions, f.units)
	_check("맞을 적 0명" in hover.target_note and not hover.action_range_cells.is_empty(), "적이 없는 쪽은 0명으로 알린다: " + hover.target_note)
	f.selection.set_hover_cell(archer.cell, f.actions)
	hover = f.selection.build_preview(archer, f.actions, f.units)
	_check(hover.aim_line == Vector2i(-1, -1) and hover.action_range_cells.is_empty(), "궁수 자신의 칸은 방향이 되지 않는다")
	f.selection.set_hover_cell(east, f.actions)
	_check(f.selection.choose_facing(archer, f.actions, east).is_empty() and f.selection.preview_cell == east, "첫 좌클릭은 방향만 고정한다")
	_check(not f.selection.set_hover_cell(Vector2i(4, 4), f.actions), "고정한 뒤의 호버는 갱신을 부르지 않는다")
	var locked: CombatSelection.Preview = f.selection.build_preview(archer, f.actions, f.units)
	_check(locked.aim_line == east and locked.action_range_cells == east_band and locked.previewed_units == [f.units[3]],
		"고정한 뒤에는 마우스를 옮겨도 방향이 그대로다")
	var command: CombatSelection.Command = f.selection.choose_facing(archer, f.actions, east)
	_check(command.kind == CombatSelection.Command.Kind.FACING and command.action == "whistle" and command.cell == east,
		"같은 칸을 다시 누르면 FACING 명령을 돌려준다")


## 휩쓸기의 정면 후보는 주변 8칸이고 대각선도 정면이 된다(대각 이동 문서 1-5).
func _test_sweep_front_candidates() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	f.selection.choose_action(warrior, f.actions, "sweep")
	var cells: Array[Vector2i] = f.selection.build_preview(warrior, f.actions, f.units).action_range_cells
	var around: Array[Vector2i] = []
	for y: int in range(3, 6):
		for x: int in range(2, 5):
			if Vector2i(x, y) != warrior.cell:
				around.append(Vector2i(x, y))
	_check(cells.size() == 8 and around.all(func(cell: Vector2i) -> bool: return cell in cells),
		"휩쓸기 정면 후보는 주변 8칸: " + str(cells))
	var front: Vector2i = Vector2i(4, 3)
	_check(f.selection.choose_facing(warrior, f.actions, front).is_empty(), "대각선 정면의 첫 좌클릭은 미리보기")
	var preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	# 북동 정면은 고리에서 좌우 2칸씩 이어 북서, 북, 북동, 동, 남동이다.
	_check(preview.action_range_cells == [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 4), Vector2i(4, 5)]
		and f.units[2] in preview.previewed_units, "대각선 정면의 반달 5칸: " + str(preview.action_range_cells))
	var command: CombatSelection.Command = f.selection.choose_facing(warrior, f.actions, front)
	_check(command.kind == CombatSelection.Command.Kind.FACING and command.action == "sweep" and command.cell == front,
		"대각선 정면을 다시 누르면 FACING 명령을 돌려준다")
	f.selection.choose_facing(warrior, f.actions, Vector2i(5, 4))
	_check(f.selection.preview_cell == Vector2i(-1, -1), "휩쓸기는 주변이 아닌 칸을 정면으로 받지 않는다")


## 두 옆 칸이 모두 벽인 대각선은 갈 수도 칠 수도 없고, 눌렀을 때 그 이유를 알린다(대각 이동 문서 1-7).
func _test_corner_blocked_notes() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(9, 0)
	var corner: Vector2i = Vector2i(4, 5)
	warrior.movement_left = 1
	f.actions.grid.blocked_cells = [Vector2i(4, 4)]
	_check(not f.actions.grid.path_to(warrior, corner).is_empty(), "한쪽만 벽이면 대각선으로 지나간다")
	f.actions.grid.blocked_cells.append(Vector2i(3, 5))
	_check(f.selection.choose_move(warrior, f.actions, corner).is_empty() and f.selection.preview_path.is_empty(), "모서리에 막힌 대각선은 경로가 없다")
	var preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(preview.target_note == "벽 모서리가 막힘" and not preview.show_move_mode, "우클릭하면 막힌 이유를 알린다: " + preview.target_note)
	f.selection.choose_move(warrior, f.actions, Vector2i(9, 9))
	preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check("벽 모서리" not in preview.target_note, "그냥 먼 칸에는 모서리 안내를 하지 않는다: " + preview.target_note)
	f.selection.choose_action(warrior, f.actions, "jump")
	_check(f.selection.takes_landing(warrior, f.actions, corner) and f.selection.choose_landing(warrior, f.actions, corner).is_empty(),
		"점프도 모서리에 막힌 대각선으로 뛰지 않는다")
	preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(preview.target_note == "벽 모서리가 막힘" and f.selection.selected_action == "jump", "점프도 막힌 이유를 알린다: " + preview.target_note)
	# 무빙샷은 저절로 골라지므로, 막힌 칸이라도 적이 서 있으면 적을 고르는 클릭으로 본다.
	warrior.moving_shot_ready = true
	f.selection.offer_moving_shot(warrior, warrior)
	_check(f.selection.takes_landing(warrior, f.actions, corner), "무빙샷도 모서리에 막힌 빈 칸은 이유를 알리는 클릭이다")
	enemy.cell = corner
	_check(not f.selection.takes_landing(warrior, f.actions, corner), "막힌 칸에 적이 있으면 무빙샷 도약 클릭으로 받지 않는다")
	warrior.moving_shot_ready = false
	f.selection.reset()
	enemy.cell = corner
	f.selection.choose_unit(warrior, f.actions, enemy)
	preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(preview.attack_preview != null and not preview.attack_preview.in_range and preview.attack_preview.range_reason == "벽 모서리가 막힘",
		"모서리에 막힌 대각선의 적은 공격 미리보기가 같은 이유를 담는다")
	f.actions.grid.blocked_cells.erase(Vector2i(3, 5))
	preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(preview.attack_preview.in_range and preview.attack_preview.range_reason.is_empty(), "한쪽 벽이 없어지면 대각선의 적을 칠 수 있다")


## 안내와 로그의 방향 이름은 화면에서 본 방향이다. 64×32 아이소메트릭 타일이라 격자 (1, 0)은 화면의 오른쪽 아래다.
func _test_direction_names() -> void:
	for direction: Vector2i in CombatGrid.ALL_DIRECTIONS:
		var on_screen: Vector2 = Vector2((direction.x - direction.y) * 32.0, (direction.x + direction.y) * 16.0)
		var expected: String = " ".join(([
			"" if is_zero_approx(on_screen.x) else "오른쪽" if on_screen.x > 0.0 else "왼쪽",
			"" if is_zero_approx(on_screen.y) else "아래" if on_screen.y > 0.0 else "위",
		] as Array[String]).filter(func(word: String) -> bool: return not word.is_empty()))
		_check(CombatGrid.direction_name(direction) == expected,
			"%s는 화면에서 %s: %s" % [direction, expected, CombatGrid.direction_name(direction)])
	_check(CombatGrid.direction_name(Vector2i(5, 1)) == "오른쪽 아래" and CombatGrid.direction_name(Vector2i(2, 1)) == "오른쪽 아래" and CombatGrid.direction_name(Vector2i.ZERO) == "방향 없음",
		"여덟 방향이 아니면 가장 가까운 방향")


func _test_cover_blocking_and_hover() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[1]
	var far_enemy: CombatUnit = f.units[3]
	f.turns.select_unit(archer)
	# (3,6) 궁수와 (7,6) 적 사이에 높이 2 지형으로 완전 엄폐를 만든다.
	f.actions.grid.heights[Vector2i(5, 6)] = 2
	var hover: CombatSelection.CoverHover = f.selection.evaluate_cover_hover(archer, f.actions, f.units, far_enemy, null)
	_check(hover.active and hover.result != null and hover.result.blocked,
		"직사 기본 공격 호버 시 엄폐 차단 판정을 돌려준다")
	var preview: CombatSelection.Preview = f.selection.build_preview(archer, f.actions, f.units)
	_check(preview.direct_fire and far_enemy in preview.blocked_units,
		"미리보기 스냅샷에 엄폐로 막힌 적이 기록된다")
	var blocked_cmd: CombatSelection.Command = f.selection.choose_unit(archer, f.actions, far_enemy)
	_check(blocked_cmd.is_empty() and f.selection.preview_target == null,
		"엄폐로 막힌 적은 클릭해도 미리보기·실행되지 않는다")


func _test_floor_loot_hover_priority() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var loot_cell: Vector2i = Vector2i(2, 5)
	f.actions.floor_loot.drop(loot_cell, {"id": "healing_potion", "stats": {}})
	var changed: bool = f.selection.set_hover_cell(loot_cell, f.actions)
	_check(changed, "바닥 아이템 칸에 마우스가 올라가면 갱신 필요를 알린다")
	var preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check("바닥 아이템 ·" in preview.target_note and not preview.show_move_mode,
		"다른 미리보기가 없을 때 바닥 아이템 안내를 보인다: " + preview.target_note)
	f.selection.choose_action(warrior, f.actions, "jump")
	var jump_preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check("점프" in jump_preview.target_note and "바닥 아이템" not in jump_preview.target_note,
		"점프 모드에서는 바닥 아이템 안내가 점프 안내를 덮어쓰지 않는다")


func _test_prop_preview_and_confirm() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(3, 5), "crate")
	f.actions.grid.props.append(crate)
	var first: CombatSelection.Command = f.selection.choose_prop(warrior, f.actions, crate)
	_check(first.is_empty() and f.selection.preview_prop == crate, "상자 첫 좌클릭은 미리보기")
	var preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(preview.preview_prop == crate and "나무 상자" in preview.target_note and "자동 명중" in preview.target_note,
		"상자 미리보기 스냅샷에 내구도와 피해 범위 안내가 담긴다")
	var second: CombatSelection.Command = f.selection.choose_prop(warrior, f.actions, crate)
	_check(second.kind == CombatSelection.Command.Kind.PROP and second.prop == crate,
		"상자 재좌클릭은 PROP 명령 반환")


func _test_inspection_and_reset_invariants() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	f.selection.choose_move(warrior, f.actions, Vector2i(2, 4))
	f.selection.choose_move(warrior, f.actions, Vector2i(9, 9))
	_check(f.selection.selected_action == "move" and f.selection.preview_path.is_empty(),
		"유효하지 않은 목적지 우클릭은 이동 경로만 취소")
	f.selection.begin_field_input(true)
	_check(f.selection.selected_action == "attack", "좌클릭 시작 시 이동 모드에서 기본 공격으로 복귀")
	f.selection.choose_move(warrior, f.actions, Vector2i(2, 4))
	f.selection.inspect(enemy)
	_check(f.selection.selected_action == "attack" and f.selection.preview_path.is_empty()
		and f.selection.inspected_unit == enemy, "초상 조회는 이동·대상 미리보기를 취소")
	enemy.hit_points = 0
	var after_down: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(f.selection.inspected_unit == null and after_down.inspected_unit == null,
		"전투 불능 유닛 조회는 스냅샷 계산 시 자동 해제")
	f.selection.choose_action(warrior, f.actions, "shove")
	f.selection.preview_unit(f.units[3])
	f.selection.reset()
	_check(f.selection.selected_action == "attack" and not f.selection.action_explicit and f.selection.is_default_mode()
		and f.selection.preview_target == null
		and f.selection.preview_path.is_empty() and f.selection.inspected_unit == null,
		"reset은 선택·미리보기·조회 전체를 초기화하고 기본 모드로 복귀")
	var default_preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(not default_preview.movement_cells.is_empty() and default_preview.attack_reach_cells.is_empty()
		and default_preview.action_range_cells.is_empty(),
		"기본 모드 스냅샷은 이동 가능 칸만 담는다(#976)")
	f.selection.set_hover_action("attack")
	_check(f.selection.build_preview(warrior, f.actions, f.units).attack_reach_cells
		== f.actions.attack_reach_cells(warrior), "스킬 바 호버 중에는 그 동작의 도달 윤곽을 담는다(#976)")
	f.selection.set_hover_action("")
	enemy.hit_points = enemy.get_max_hit_points()
	f.selection.choose_action(warrior, f.actions, "attack")
	_check(f.selection.selected_action == "attack" and f.selection.action_explicit and not f.selection.is_default_mode(),
		"기본 공격 명시 선택 시 기본 모드에서 벗어난다")
	var explicit_preview: CombatSelection.Preview = f.selection.build_preview(warrior, f.actions, f.units)
	_check(explicit_preview.movement_cells.is_empty() and explicit_preview.attack_reach_cells.is_empty()
		and explicit_preview.action_range_cells == f.actions.action_range_cells(warrior, "attack"),
		"기본 공격 명시 선택 스냅샷은 이동·도달 윤곽을 숨기고 현재 위치 사거리만 담는다")
	f.selection.cancel_field_selection()
	_check(f.selection.is_default_mode(), "빈 바닥 클릭 취소는 명시적 기본 공격을 기본 모드로 되돌린다")


func _test_stand_up_command() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	_check(f.selection.choose_action(warrior, f.actions, "stand_up").is_empty(),
		"서 있는 아군은 일어나기 명령을 반환하지 않는다")
	warrior.fallen = true
	warrior.movement_left = 0
	_check(f.selection.choose_action(warrior, f.actions, "stand_up").is_empty(),
		"이동력이 모자란 넘어진 아군은 일어나기 명령을 반환하지 않는다")
	warrior.movement_left = warrior.get_movement()
	f.selection.inspect(enemy)
	var cmd: CombatSelection.Command = f.selection.choose_action(warrior, f.actions, "stand_up")
	_check(not cmd.is_empty() and cmd.kind == CombatSelection.Command.Kind.STAND_UP and cmd.action == "stand_up"
		and f.selection.is_default_mode() and f.selection.inspected_unit == null,
		"넘어진 아군의 1클릭 일어나기는 STAND_UP 명령을 돌려주고 기본 선택 상태를 유지한다")
	var ok: bool = await f.actions.execute_command(warrior, cmd)
	var expected_movement: int = warrior.get_movement() - CombatActionRules.standing_cost(warrior.get_movement())
	_check(ok and not warrior.fallen and warrior.movement_left == expected_movement,
		"일어나기 명령 실행 후 넘어짐이 풀리고 이동력 절반을 소비한다")
	_check(f.selection.choose_action(warrior, f.actions, "stand_up").is_empty(),
		"일어난 뒤에는 일어나기 재호출이 빈 명령을 돌려준다")
	enemy.fallen = true
	f.turns.current_unit = enemy
	_check(f.selection.choose_action(enemy, f.actions, "stand_up").is_empty(),
		"적 유닛은 선택 일어나기 명령을 만들지 않는다")


## 안내 칸: 이름은 그림과 함께, 경고는 세모와 함께, 누를 것은 마우스 그림과 함께 보인다. 내용이 없으면 빈 글이다.
func _test_note_view() -> void:
	var view: CombatActionNoteView = CombatActionNoteView.new()
	root.add_child(view)
	_check(view.text.is_empty() and view.get_child(0).get_child_count() == 0, "처음에는 빈 안내")
	var note: CombatActionNote = CombatActionNote.of("firework_arrow").head("민첩 내성 성공률").fact("새끼 거미 25.0%").warn("아군도 맞음").confirm("쏘기")
	view.show_note(note)
	_check(view.text == "폭죽 화살\n민첩 내성 성공률\n새끼 거미 25.0%\n아군도 맞음\n좌클릭 한 번 더: 쏘기", "평문은 한 줄에 하나: " + view.text)
	var rows: Array[Node] = view.get_child(0).get_children()
	_check(rows.size() == 5 and rows[0].get_child(0) is TextureRect and (rows[1] as Label).theme_type_variation == &"NoteLabel"
		and "[b]25.0%[/b]" in (rows[2] as RichTextLabel).text.replace(HoverTooltip.WORD_JOINER, "")
		and rows[3].get_child(0) is UiType.Glyph and rows[4].get_child(0) is UiType.Glyph, "이름·수치 이름·수치·경고·누를 것을 다르게 보임")
	view.show_note(note)
	_check(view.get_child(0).get_children() == rows, "같은 안내는 다시 만들지 않음")
	view.text = ""
	_check(view.text.is_empty(), "비우면 보일 글이 없음")
	view.show_note(note)
	_check(view.get_child(0).get_children() == rows and not view.text.is_empty(), "HUD가 비웠다가 다시 넣은 같은 안내도 다시 만들지 않음")
	view.show_note(CombatActionNote.of("jump").pick("착지할 칸"))
	_check(view.text == "점프\n좌클릭 착지할 칸" and view.get_child(0).get_child_count() == 2, "다른 안내로 바뀜: " + view.text)
	view.text = ""
	_check(view.text.is_empty(), "글을 비우면 HUD가 칸을 숨길 수 있음")
	view.free()
