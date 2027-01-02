extends SceneTree
## 이동 취소(CombatMoveUndo). 실제 전투 장면에서 이동을 되돌린 상태가 이동 전의 저장 값과 같은지, 주사위를 굴린 뒤에는 막히는지 본다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const WARRIOR: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
const ARCHER: CombatUnit.Kind = CombatUnit.Kind.ARCHER
const MAGE: CombatUnit.Kind = CombatUnit.Kind.MAGE
const NONE: Vector2i = Vector2i(-1, -1)
## 되는대로 걷고 뛰는 검사에서 스테이지마다 이동하는 횟수.
const WANDER_MOVES: int = 14

var directory: String = "user://tests/combat_undo/%d" % OS.get_process_id()
var checks: int = 0
var failures: int = 0
var _main: Node
var _battle: Node2D
var _units: Array[CombatUnit] = []
var _turns: CombatTurns
var _actions: CombatActions
var _hud: CombatTurnHud
var _undo: CombatMoveUndo


func _initialize() -> void:
	MonsterBaseline.apply()
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	GameSettings.path = directory + "/settings.cfg"
	GameSettings.shake_enabled = false
	GameSettings.end_turn_check_enabled = false
	root.size = Vector2i(1280, 720)
	TranslationServer.set_locale("ko")
	await _test_walks()
	await _test_restores_everything()
	await _test_rolled_moves()
	await _test_other_actions()
	await _test_aiming_keeps_undo()
	await _test_switching_units()
	await _test_jumps()
	await _test_concentration()
	await _test_input()
	await _test_layout()
	await _test_save()
	await _test_tutorial()
	await _test_wandering()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	for file: String in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory + "/" + file)
	DirAccess.remove_absolute(directory)
	print("Combat undo: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 스테이지를 열어 전투를 시작하고 first부터 차례를 준다. 연출은 기다리지 않는다.
func _open(first: CombatUnit.Kind, second: CombatUnit.Kind, stage_index: int = 0, with_tutorial: bool = false) -> void:
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_battle = _main.get_node("Battle") as Node2D
	var kinds: Array[CombatUnit.Kind] = [first, second]
	_battle.set("party_kinds", kinds)
	_battle.call("configure_new_run", stage_index)
	root.add_child(_main)
	current_scene = _main
	_battle.set_process(false)
	_bind()
	if not with_tutorial:
		(_battle.get("tutorial") as CombatTutorial).skip()
	_battle.call("start_battle")
	ScriptedDice.arrange_turns(_turns, _units, _units)
	_battle.call("_update_turn_ui")
	await process_frame


func _bind() -> void:
	_units = _battle.get("units")
	_turns = _battle.get("turns")
	_actions = _battle.get("actions")
	_hud = _battle.get_node("UI/TurnHud") as CombatTurnHud
	_undo = _battle.get("move_undo")
	for animation: String in ["movement_animation", "jump_animation", "attack_animation", "roll_animation", "bash_animation",
			"cell_attack_animation", "prop_animation", "counter_animation"]:
		_actions.set(animation, Callable())


func _close() -> void:
	(_battle.get("sounds") as CombatSounds).stop_all()
	current_scene.queue_free()
	await process_frame


func _state() -> Dictionary:
	return _battle.call("combat_state")


func _command(kind: CombatSelection.Command.Kind, cell: Vector2i, action: String = "") -> void:
	var command: CombatSelection.Command = CombatSelection.Command.new()
	command.kind = kind
	command.cell = cell
	command.action = action
	await _battle.call("_execute_command", _turns.current_unit, command)


func _walk(cell: Vector2i) -> void:
	await _command(CombatSelection.Command.Kind.MOVE, cell, "move")


func _press(key: Key, ctrl: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		root.push_input(event)
	await process_frame


## 집중하는 마법사가 걸으면 한 번 묻는다. 취소하면 그대로이고, 확인하면 집중을 끝내고 걷는다. 이동을 취소하면 집중도 돌아온다.
## 둘을 유지하면 어느 것을 끝낼지 고르고, 끝내기 단추는 묻지 않는다.
func _test_concentration() -> void:
	await _open(MAGE, WARRIOR)
	var mage: CombatUnit = _units[0]
	mage.begin_stage(false)
	mage.action_left = 2
	_check(_actions.cast_sand(mage, "antlion", mage.cell), "개미지옥으로 집중")
	_battle.call("_update_turn_ui")
	var before: Dictionary = _state()
	var goal: Vector2i = _calm_cell(1)
	await _walk(goal)
	var dialog: ConfirmationDialog = _hud.concentration_dialog
	_check(dialog.visible and not (_hud.get("_second_choice") as Button).visible and dialog.get_ok_button().text == "끝내고 이동" and _state() == before,
		"집중이 끝나는 이동은 실행하기 전에 물음")
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	_check(not dialog.visible and _state() == before, "취소하면 집중도 자리도 그대로")
	await _walk(goal)
	dialog.get_ok_button().pressed.emit()
	await process_frame
	_check(not dialog.visible and mage.cell == goal and mage.concentrations().is_empty() and _actions.grounds.sand_cells(mage, "antlion").is_empty(),
		"한 번 확인하면 집중을 끝내고 걸음")
	_battle.call("_undo_move")
	_check(_state() == before and mage.antlion_turns == 1 and _actions.grounds.sand_cells(mage, "antlion").size() > 0, "이동을 취소하면 집중과 개미지옥이 돌아옴")
	await _command(CombatSelection.Command.Kind.AIM, mage.cell, "stone_armor")
	_check(not dialog.visible and mage.stone_armor_bonus > 0 and mage.antlion_turns == 1, "두 우물이 있으면 하나를 유지한 채 묻지 않고 씀")
	for unit: CombatUnit in _units:
		if not unit.is_ally:
			unit.cell = Vector2i(12, 2 + _units.find(unit))
	mage.action_left = 1
	var foe: CombatUnit = _units[-1]
	foe.cell = mage.cell + Vector2i(0, -4) if mage.cell.y >= 4 else mage.cell + Vector2i(0, 4)
	_check(not _battle.call("_can_still_attack", mage), "걸어야 닿는 적은 집중을 깨야 하므로 턴 종료를 묻지 않음")
	_actions.end_concentration(mage, "antlion")
	_check(_battle.call("_can_still_attack", mage), "집중이 없으면 걸어서 닿는 적도 셈")
	mage.antlion_left = 1
	mage.action_left = 2
	_check(_actions.cast_sand(mage, "antlion", mage.cell), "다시 개미지옥으로 집중")
	_actions.cast_sand(mage, "sandstorm", _actions.aim_cells(mage, "sandstorm")[0])
	mage.bonus_action_left = 1
	await _command(CombatSelection.Command.Kind.AIM, _units[1].cell, "stone_armor")
	_check(dialog.visible and (_hud.get("_second_choice") as Button).visible and dialog.get_ok_button().text == "개미지옥 끝내기", "둘을 유지하면 어느 것을 끝낼지 고름")
	(_hud.get("_second_choice") as Button).pressed.emit()
	await process_frame
	_check(mage.concentrations() == ["antlion"] and _units[1].stone_armor_bonus > 0, "고른 모래폭풍만 끝내고 씀")
	(_hud.concentration_panel.find_child("end_antlion", true, false) as Button).pressed.emit()
	await process_frame
	_check(not dialog.visible and mage.concentrations().is_empty(), "끝내기 단추는 한 번에 끝냄")
	await _close()


## 걸어서 cost만큼 떨어진 칸 가운데 굴림도 적의 반응도 없이 갈 수 있는 첫 칸.
func _calm_cell(cost: int) -> Vector2i:
	var actor: CombatUnit = _turns.current_unit
	var cells: Dictionary[Vector2i, int] = _actions.reachable_cells(actor)
	for cell: Vector2i in cells:
		if cells[cell] == cost and _actions.move_reactors(actor, _actions.grid.path_to(actor, cell)).is_empty():
			return cell
	return NONE


func _shows(visible: bool, locked: bool, message: String) -> void:
	_check(_hud.undo_button.visible == visible and (not visible or _hud.undo_button.disabled == locked
		and _hud.undo_button.text == ("취소 불가" if locked else "[Z] 이동 취소")), message)


## 몇 번 나눠 걸은 길은 마지막 걸음부터 하나씩 되돌린다.
func _test_walks() -> void:
	await _open(WARRIOR, ARCHER)
	var actor: CombatUnit = _turns.current_unit
	_shows(false, false, "이동하기 전에는 취소 버튼이 없음")
	_battle.call("_undo_move")
	var states: Array[Dictionary] = [_state()]
	for step: int in range(2):
		await _walk(_calm_cell(1))
		states.append(_state())
		_shows(true, false, "걸으면 취소 버튼이 보임")
	_check(actor.movement_left == actor.get_movement() - 2, "두 칸 걸음")
	var rolls: int = _actions.dice.rolls
	for step: int in [1, 0]:
		_battle.call("_undo_move")
		_check(_state() == states[step], "취소하면 %d번째 이동을 마친 때와 저장 값이 같음" % step)
		_check(_battle.get("map").map_to_local(actor.cell) == actor.position, "그림도 돌아온 칸에 있음")
	_check(_actions.dice.rolls == rolls, "취소는 주사위를 굴리지 않음")
	_shows(false, false, "모두 취소하면 버튼이 사라짐")
	_battle.call("_undo_move")
	_check(_state() == states[0], "취소할 것이 없으면 아무 일도 없음")
	await _close()


## 걸으며 바뀐 것을 모두 함께 되돌린다: 모래갑옷, 일어서기, 화상, 불 장판의 진입 기록, 주운 아이템, 무빙샷 준비.
func _test_restores_everything() -> void:
	await _open(MAGE, WARRIOR)
	var actor: CombatUnit = _turns.current_unit
	var cell: Vector2i = _calm_cell(1)
	var far: Vector2i = _calm_cell(_actions.move_budget(actor))
	actor.stone_armor_bonus = 2
	actor.moving_shot_ready = true
	actor.overloaded = false
	actor.burn_stacks = 1
	actor.burn_turns = 2
	_actions.grid.water_cells.append(cell)
	_actions.grounds.add(_units[2], cell, "burn")
	_actions.grounds.load_entries(_actions.save_state().grounds, _units)
	_actions.floor_loot.drop(cell, _actions.loot.make_item("healing_potion"))
	var before: Dictionary = _state()
	await _walk(cell)
	_check(actor.stone_armor_bonus == 0 and _actions.floor_loot.picked.size() == 1 and actor.get_status_count("burn") == 0 and not actor.moving_shot_ready
		and _state() != before, "걸으며 여러 가지가 바뀜")
	_battle.call("_undo_move")
	_check(_state() == before, "걸으며 바뀐 것을 모두 되돌림")
	_check(_actions.floor_loot.picked.is_empty(), "아이템이 돌아옴")
	_battle.get("selection").reset()

	actor.fallen = true
	before = _state()
	await _walk(cell)
	_check(not actor.fallen, "넘어진 유닛은 일어나 걸음")
	_battle.call("_undo_move")
	_check(actor.fallen and _state() == before, "취소하면 일어서기도 되돌림")
	await _walk(cell)
	_hud.undo_button.pressed.emit()
	_check(_hud.stand_button.visible, "넘어진 상태로 돌아가면 같은 자리에 일어나기가 나옴")
	_hud.stand_button.pressed.emit()
	_check(actor.fallen and _state() == before, "취소를 두 번 눌러도 일어서지 않음")
	# 고정 프레임으로 돌면 타이머가 실제 시간보다 먼저 끝난다.
	var waited_until: int = Time.get_ticks_msec() + CombatTurnHud.UNDO_CLICK_GUARD
	while Time.get_ticks_msec() < waited_until:
		await process_frame
	_hud.stand_button.pressed.emit()
	_check(not actor.fallen, "잠시 뒤에는 일어나기를 누를 수 있음")
	_undo.clear()
	actor.movement_left = actor.get_movement()
	actor.fallen = false

	# 나무가 탄 기록은 이동이 바꾸지 않으므로 취소 뒤에도 남아야 한다.
	_actions.burned_trees.append(Vector2i(0, 0))
	before = _state()
	await _walk(cell if far == NONE else far)
	_battle.call("_undo_move")
	_check(_state() == before and _actions.burned_trees == ([Vector2i(0, 0)] as Array[Vector2i]), "탄 나무의 기록이 남음")

	# 낙하 피해로 쓰러졌다가 부활하면 쓰러진 시전자의 시계까지 정리된다. 굴림이 없으므로 취소할 수 있어야 한다.
	var enemy: CombatUnit = _units[4]
	_actions.status_clock.apply_status(enemy, actor, "poison")
	enemy.hit_points = 0
	_actions.status_clock.keep_clock_slot(enemy)
	_turns.remove_unit(enemy)
	before = _state()
	_check(not _actions.save_state().clock_slots.is_empty(), "쓰러진 시전자의 시계가 있음")
	_undo.begin()
	actor.cell = cell
	_actions.status_clock.on_revived(actor)
	_undo.finish(actor)
	_check(_actions.save_state().clock_slots.is_empty() and _undo.can_undo(actor), "부활하며 시계가 정리됨")
	_undo.undo()
	_check(_state() == before, "취소하면 시계도 돌아옴")

	# 이동하다 누군가 쓰러지면 턴 순서가 바뀌므로 취소할 수 없다.
	_undo.begin()
	actor.cell = cell
	_turns.remove_unit(_units[5])
	_undo.finish(actor)
	_check(_undo.is_locked(actor) and not _undo.can_undo(actor), "누군가 쓰러진 이동은 막힘")
	await _close()


## 주사위를 굴린 이동과 그 앞의 이동은 취소할 수 없다.
func _test_rolled_moves() -> void:
	await _open(ARCHER, WARRIOR)
	var actor: CombatUnit = _turns.current_unit
	await _walk(_calm_cell(1))
	var oil: Vector2i = _calm_cell(1)
	_actions.grounds.add(_units[2], oil, "oil")
	_battle.call("_update_turn_ui")
	_shows(false, false, "이동 뒤에 장판이 생기면 그 이동은 취소할 수 없음")
	_actions.dice = ScriptedDice.new([6])
	await _walk(oil)
	_check(not actor.fallen and _undo.is_locked(actor), "기름에서 버틴 이동도 주사위를 굴렸으므로 막힘")
	_shows(true, true, "취소할 수 없는 까닭을 보임")
	_check(_hud.undo_button.icon == DiceArt.badge(20) and "주사위" in _hud.undo_button.tooltip_text, "주사위 그림과 글로 알림")
	var rolled: Dictionary = _state()
	_battle.call("_undo_move")
	_check(_state() == rolled, "굴린 뒤에는 되돌아가지 않음")
	_actions.grounds.remove_kind("oil")
	_battle.call("_update_turn_ui")
	# 굴린 이동 뒤에 굴림 없이 더 걸었으면 그 걸음만 취소한다.
	await _walk(_calm_cell(1))
	_shows(true, false, "굴림 없는 다음 걸음은 취소할 수 있음")
	_battle.call("_undo_move")
	_battle.call("_undo_move")
	_check(actor.cell == oil and not _undo.can_undo(actor), "굴린 이동보다 앞으로는 가지 않음")
	await _close()

	# 기름에서 미끄러져 넘어졌으면 같은 자리에 일어나기 버튼이 나온다.
	await _open(ARCHER, WARRIOR)
	actor = _turns.current_unit
	oil = _calm_cell(1)
	_actions.grounds.add(_units[2], oil, "oil")
	_actions.dice = ScriptedDice.new([1])
	await _walk(oil)
	_check(actor.fallen and _undo.is_locked(actor) and _hud.stand_button.visible and not _hud.undo_button.visible, "넘어지면 일어나기만 보임")
	await _close()

	# 적의 기회 공격은 빗나가도 명중굴림을 한 것이다.
	await _open(WARRIOR, ARCHER)
	actor = _turns.current_unit
	var enemy: CombatUnit = _units[2]
	var beside: Array[Vector2i] = _actions.grid.empty_surrounding_cells(actor.cell)
	enemy.cell = beside[0]
	enemy.reaction_left = 1
	# 빗나간 뒤 반격할지 묻는 창을 띄우지 않는다.
	actor.reaction_left = 0
	_battle.call("_update_turn_ui")
	var away: Vector2i = NONE
	var cells: Dictionary[Vector2i, int] = _actions.reachable_cells(actor)
	for cell: Vector2i in cells:
		if away == NONE and not _actions.move_reactors(actor, _actions.grid.path_to(actor, cell)).is_empty():
			away = cell
	_check(away != NONE, "기회 공격을 받는 길이 있음")
	_actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(enemy))
	await _walk(away)
	_check(actor.cell == away and _undo.is_locked(actor), "기회 공격을 받은 이동은 막힘")
	await _close()


## 공격, 스킬, 턴 종료처럼 다른 일을 하면 앞의 이동은 취소할 수 없고 버튼도 사라진다.
func _test_other_actions() -> void:
	await _open(WARRIOR, ARCHER)
	var actor: CombatUnit = _turns.current_unit
	await _walk(_calm_cell(1))
	await _command(CombatSelection.Command.Kind.SELF, NONE, "holy_veil")
	_check(actor.bonus_action_left == 0, "성스러운 장막을 씀")
	_shows(false, false, "스킬을 쓰면 버튼이 사라짐")
	await _walk(_calm_cell(1))
	_battle.call("_undo_move")
	_check(actor.bonus_action_left == 0 and not _undo.can_undo(actor) and actor.movement_left == actor.get_movement() - 1,
		"스킬 뒤의 걸음만 취소하고 스킬 앞의 걸음은 남음")
	# 두 아군이 모두 턴을 마치면 적의 차례다.
	await _walk(_calm_cell(1))
	_battle.call("_end_turn")
	_shows(false, false, "턴을 마치면 다른 아군에게는 보이지 않음")
	_battle.call("_on_unit_selected", actor)
	_check(_turns.current_unit == actor and not _undo.can_undo(actor), "턴 종료를 눌렀으면 다시 골라도 취소할 수 없음")
	_battle.call("_end_turn")
	_battle.call("_end_turn")
	_check(not _turns.current_unit.is_ally, "적의 차례")
	_shows(false, false, "적의 차례에는 보이지 않음")
	var enemy_turn: Dictionary = _state()
	await _press(KEY_Z)
	_check(_state() == enemy_turn, "적의 차례에는 Z가 듣지 않음")
	while not _turns.current_unit.is_ally:
		_turns.end_turn()
	_turns.select_unit(actor)
	_check(not _undo.can_undo(actor) and not _undo.is_locked(actor), "다음 라운드에는 지난 이동을 취소할 수 없음")
	await _close()


## 겨누기는 확정 전 입력이라 상태를 바꾸지 않는다.
func _test_aiming_keeps_undo() -> void:
	await _open(ARCHER, WARRIOR)
	var actor: CombatUnit = _turns.current_unit
	_actions.grid.props.clear()
	await _walk(_calm_cell(1))
	var enemy: CombatUnit = _units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	var before: Vector2i = enemy.cell
	var away: Vector2i = Vector2i(1, -1) if actor.facing_left else Vector2i(-1, 1)
	enemy.cell = actor.cell + away * 2
	_battle.call("_update_turn_ui")
	_battle.call("preview_enemy", enemy)
	_check(actor.looks_left() != actor.facing_left, "등진 적을 고르면 그림만 그쪽으로 돈다")
	enemy.cell = before
	_battle.call("_update_turn_ui")
	_shows(true, false, "등진 적을 한 번 눌러 겨눠도 방금 한 이동을 취소할 수 있음")
	await _close()


## 조작하는 아군을 바꾸기만 하면 돌아와서 취소할 수 있다. 다른 아군이 움직였으면 그 이동부터 취소한다.
func _test_switching_units() -> void:
	await _open(WARRIOR, ARCHER)
	var first: CombatUnit = _units[0]
	var second: CombatUnit = _units[1]
	var start: Dictionary = _state()
	await _walk(_calm_cell(1))
	_battle.call("_on_unit_selected", second)
	_shows(false, false, "다른 아군을 고르면 앞 아군의 취소 버튼은 없음")
	await _walk(_calm_cell(1))
	_shows(true, false, "그 아군이 걸으면 다시 보임")
	_battle.call("_on_unit_selected", first)
	_shows(false, false, "나중에 한 이동이 먼저라 앞 아군의 이동은 아직 취소할 수 없음")
	_battle.call("_on_unit_selected", second)
	_battle.call("_undo_move")
	_battle.call("_on_unit_selected", first)
	_shows(true, false, "나중 이동을 취소하면 앞 아군의 이동도 취소할 수 있음")
	_battle.call("_undo_move")
	_check(_state().units == start.units, "두 이동을 모두 되돌림")
	await _close()

	# 바꾼 아군의 턴 시작 효과가 주사위를 굴렸으면 그 앞의 이동도 취소할 수 없다.
	await _open(WARRIOR, ARCHER)
	await _walk(_calm_cell(1))
	_units[1].status_effects.append(CombatUnit.StatusEffect.new("poison", _units[2], 2, 4))
	_undo.clear()
	await _walk(_calm_cell(1))
	_check(_undo.can_undo(_units[0]), "바꾸기 전에는 취소할 수 있음")
	_battle.call("_on_unit_selected", _units[1])
	_battle.call("_on_unit_selected", _units[0])
	_check(not _undo.can_undo(_units[0]), "턴 시작 굴림이 있었으면 취소할 수 없음")
	await _close()


## 점프와 무빙샷도 굴림이 없으면 쓴 자원까지 되돌린다.
func _test_jumps() -> void:
	await _open(ARCHER, WARRIOR)
	var actor: CombatUnit = _turns.current_unit
	var before: Dictionary = _state()
	var landing: Vector2i = NONE
	for cell: Vector2i in _actions.jump_cells(actor):
		if landing == NONE and _actions.jump_reactors(actor, cell).is_empty():
			landing = cell
	await _command(CombatSelection.Command.Kind.JUMP, landing, "jump")
	_check(actor.cell == landing and actor.bonus_action_left == 0, "점프는 보조 행동을 씀")
	_battle.call("_undo_move")
	_check(_state() == before and actor.bonus_action_left == 1, "점프를 취소하면 보조 행동도 돌아옴")

	actor.action_left = 0
	actor.moving_shot_ready = true
	actor.moving_shot_spent = true
	before = _state()
	await _command(CombatSelection.Command.Kind.MOVING_SHOT, _actions.moving_shot_cells(actor)[0], "moving_shot")
	_check(not actor.moving_shot_ready, "무빙샷으로 도약")
	_battle.call("_undo_move")
	_check(_state() == before and (_battle.get("selection") as CombatSelection).selected_action == "moving_shot",
		"무빙샷을 취소하면 공격은 그대로이고 도약할 칸을 다시 고름")
	await _close()


func _test_input() -> void:
	await _open(WARRIOR, ARCHER)
	var actor: CombatUnit = _turns.current_unit
	actor.potions.assign(["healing_potion", "oil_bottle"])
	var before: Dictionary = _state()
	var cues: Array[StringName] = []
	var sounds: Node = root.get_node("UiSounds")
	var heard: Callable = func(cue: StringName) -> void: cues.append(cue)
	sounds.connect("played", heard)
	for way: String in ["Z", "Ctrl+Z", "버튼"]:
		await _walk(_calm_cell(2))
		_battle.call("_select_move_cell", _calm_cell(1))
		cues.clear()
		if way == "버튼":
			var button: Rect2 = _hud.undo_button.get_global_rect()
			_check(_hud.is_over_panel(button.get_center()) and button in _hud.panel_rects(), "버튼 위에서는 맵을 가리키지 않음")
			for pressed: bool in [true, false]:
				var click: InputEventMouseButton = InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				click.position = root.get_final_transform() * button.get_center()
				root.push_input(click)
			await process_frame
		else:
			await _press(KEY_Z, way == "Ctrl+Z")
		_check(_state() == before, "%s: 이동을 취소함" % way)
		_check(cues == ([&"ui_cancel"] as Array[StringName]), "%s: 취소 소리 하나 %s" % [way, cues])
		_check((_battle.get("selection") as CombatSelection).preview_path.is_empty(), "%s: 고르던 길을 걷음" % way)
	sounds.disconnect("played", heard)
	await _walk(_calm_cell(1))
	var moved: Dictionary = _state()
	_actions.busy = true
	_battle.call("_update_turn_ui")
	_check(_hud.undo_button.visible and _hud.undo_button.disabled, "연출 중에는 보이지만 누를 수 없음")
	await _press(KEY_Z)
	_actions.busy = false
	_check(_state() == moved, "연출 중에는 Z가 듣지 않음")
	_battle.call("_update_turn_ui")
	for screen: CanvasItem in [_battle.get("preparation"), _hud.get_node("Result")]:
		screen.visible = true
		await _press(KEY_Z)
		_check(_state() == moved, "%s 화면이 열려 있으면 Z가 듣지 않음" % screen.name)
		screen.visible = false
	for dialog: Window in [_hud.reaction_dialog, _hud.end_turn_dialog]:
		dialog.visible = true
		_battle.call("_undo_move")
		_check(_state() == moved, "%s 창이 열려 있으면 취소하지 않음" % dialog.name)
		dialog.visible = false
	_battle.set("_victory_waiting", true)
	_battle.call("_undo_move")
	_check(_state() == moved, "이긴 뒤 결과를 기다리는 동안에는 취소하지 않음")
	_battle.set("_victory_waiting", false)
	await _press(KEY_Z)
	_check(_state() == before, "창이 모두 닫히면 다시 들음")
	await _close()


## 스킬 독이 가장 길어지는 장비와 물약을 들려도 버튼이 다른 HUD와 겹치지 않는다. 영어는 글자가 더 길다.
func _test_layout() -> void:
	var gears: Array[Array] = [["weapon", "oji_bow", ARCHER], ["armor", "wanderer_armor", ARCHER], ["armor", "bracken_armor", WARRIOR]]
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for kind: CombatUnit.Kind in [WARRIOR, ARCHER, MAGE]:
			await _open(kind, ARCHER if kind != ARCHER else WARRIOR)
			var actor: CombatUnit = _turns.current_unit
			actor.potions.assign(["healing_potion", "oil_bottle"])
			for gear: Array in gears:
				if gear[2] == kind:
					actor.set(gear[0], _actions.loot.make_item(gear[1]))
			await _walk(_calm_cell(1))
			for locked: bool in [false, true]:
				_hud.show_undo(not locked, locked)
				await process_frame
				var button: Rect2 = _hud.undo_button.get_global_rect()
				var others: Array[Rect2] = _hud.dock_rects()
				others.append_array([_hud.end_button.get_global_rect(), (_hud.get_node("CombatLog") as Control).get_global_rect()])
				_check(_hud.undo_button.is_visible_in_tree() and others.all(func(other: Rect2) -> bool: return not button.intersects(other))
					and _hud.get_global_rect().encloses(button), "%s %s 막힘 %s: 버튼 %s, 다른 자리 %s" % [locale, kind, locked, button, others])
			await _close()
	TranslationServer.set_locale("ko")


## 취소한 상태가 자동 저장되고, 이어하면 이동 전 상태에서 시작하며 그전 이동은 취소할 수 없다.
func _test_save() -> void:
	await _open(WARRIOR, ARCHER)
	GameSave.autosave = true
	var before: Dictionary = _state()
	await _walk(_calm_cell(1))
	_battle.call("_process", 0.0)
	_check((GameSave.read().sections as Dictionary).combat == _state(), "이동이 저장됨")
	_battle.call("_undo_move")
	_battle.call("_process", 0.0)
	var saved: Dictionary = GameSave.read().sections
	_check(saved.combat == before, "취소한 상태가 저장을 대신함")
	await _walk(_calm_cell(1))
	_check(_battle.call("restore_save", saved), "취소한 저장으로 이어함")
	_check(_state() == before and not _undo.can_undo(_turns.current_unit), "이어한 상태는 이동 전과 같고 취소할 이동이 없음")
	await _walk(_calm_cell(1))
	_battle.call("_process", 0.0)
	saved = GameSave.read().sections
	_check(_battle.call("restore_save", saved), "이동한 뒤의 저장으로 이어함")
	_check(_state() == saved.combat and not _undo.can_undo(_turns.current_unit), "이어하기 전의 이동은 취소할 수 없음")
	GameSave.autosave = false
	await _close()


## 이동 단계를 끝낸 이동을 취소하면 그 단계부터 다시 안내한다. 건너뛰었으면 다시 나오지 않는다.
func _test_tutorial() -> void:
	DirAccess.remove_absolute(GameSettings.path)
	await _open(WARRIOR, ARCHER, 0, true)
	var tutorial: CombatTutorial = _battle.get("tutorial")
	_check(tutorial.current_step() == TutorialContent.MOVE, "이동 단계부터 시작")
	await _walk(_calm_cell(1))
	_check(tutorial.current_step() != TutorialContent.MOVE, "걸으면 다음 단계")
	await _walk(_calm_cell(1))
	_battle.call("_undo_move")
	_check(tutorial.current_step() != TutorialContent.MOVE, "첫 이동이 남아 있으면 이동 단계로 돌아가지 않음")
	_battle.call("_undo_move")
	_check(tutorial.current_step() == TutorialContent.MOVE, "모두 취소하면 이동 단계로 돌아감")
	await _walk(_calm_cell(1))
	_check(tutorial.current_step() != TutorialContent.MOVE, "다시 걸으면 다음 단계")
	# 다른 아군의 이동을 취소해도 이동 단계를 끝낸 이동은 남아 있다.
	_battle.call("_on_unit_selected", _units[1])
	await _walk(_calm_cell(1))
	_battle.call("_undo_move")
	_check(tutorial.current_step() != TutorialContent.MOVE, "다른 아군의 이동만 취소하면 돌아가지 않음")
	_battle.call("_on_unit_selected", _units[0])
	tutorial.skip()
	_battle.call("_undo_move")
	_check(tutorial.current_step().is_empty(), "건너뛴 뒤에는 취소해도 안내가 나오지 않음")
	await _close()
	# 단계가 끝난 라운드에 한 줄로 다시 알린 이동은, 걸었다가 취소해도 또 알리지 않는다.
	DirAccess.remove_absolute(GameSettings.path)
	await _open(WARRIOR, ARCHER, 0, true)
	tutorial = _battle.get("tutorial")
	_turns.round_number = TutorialContent.LAST_ROUND + 1
	_battle.call("_update_turn_ui")
	_check(tutorial.overlay.message() == TutorialContent.HINTS[TutorialContent.MOVE], "놓친 이동을 한 줄로 알림: " + tutorial.overlay.message())
	await _walk(_calm_cell(1))
	_battle.call("_undo_move")
	_check(tutorial.current_step().is_empty() and tutorial.overlay.spots().is_empty(), "취소해도 화면을 어둡게 하는 단계는 돌아오지 않음")
	_battle.call("_on_unit_selected", _units[1])
	_check(tutorial.overlay.message() != TutorialContent.HINTS[TutorialContent.MOVE], "이동은 한 번만 다시 알림: " + tutorial.overlay.message())
	await _close()


## 9개 스테이지에서 되는대로 걷고 뛴 뒤 모두 취소하면 처음 상태와 같다. 굴린 이동에서는 막힌다.
func _test_wandering() -> void:
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = 1230
	var undone: int = 0
	var locked: int = 0
	for stage_index: int in range(9):
		await _open(MAGE if stage_index % 2 == 1 else WARRIOR, ARCHER, stage_index)
		_actions.dice.seed = stage_index
		for unit: CombatUnit in _units.slice(0, 2):
			unit.movement_left = 9
			# 반격과 반사신경을 묻는 창을 띄우지 않는다.
			unit.reaction_left = 0
		_actions.grounds.add(_units[2], _calm_cell(2), "burn")
		_actions.grounds.add(_units[2], _calm_cell(3), "oil")
		_battle.call("_update_turn_ui")
		var states: Array[Dictionary] = [_state()]
		for step: int in range(WANDER_MOVES):
			var actor: CombatUnit = _turns.current_unit
			if actor == null or not actor.is_ally or _actions.is_over():
				break
			var jumps: bool = pick.randf() < 0.3
			var cells: Array = (_actions.jump_cells(actor) if jumps else _actions.reachable_cells(actor)).keys()
			if cells.is_empty():
				continue
			var rolls: int = _actions.dice.rolls
			var cell: Vector2i = cells[pick.randi_range(0, cells.size() - 1)]
			await _command(CombatSelection.Command.Kind.JUMP if jumps else CombatSelection.Command.Kind.MOVE, cell, "jump" if jumps else "move")
			if actor.hit_points <= 0:
				break
			if _actions.dice.rolls != rolls:
				locked += 1
				_check(_undo.is_locked(actor) and not _undo.can_undo(actor), "%d스테이지 %d번째: 굴린 이동은 막힘" % [stage_index + 1, step + 1])
				states = [_state()]
			else:
				_check(_undo.can_undo(actor), "%d스테이지 %d번째: 굴리지 않은 이동은 취소할 수 있음" % [stage_index + 1, step + 1])
				states.append(_state())
		while states.size() > 1:
			states.pop_back()
			_battle.call("_undo_move")
			undone += 1
			_check(_state() == states.back(), "%d스테이지: 취소하면 바로 앞 상태와 같음(%d번 남음)" % [stage_index + 1, states.size() - 1])
		await _close()
	_check(undone >= 9 and locked >= 1, "취소한 이동 %d번, 막힌 이동 %d번" % [undone, locked])
