extends SceneTree
## 1-1 첫 아군 턴 3단계 경량 온보딩과 GameSettings 영속성을 검사한다(#900).

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

const STEP_1: String = "빈 칸 우클릭: 이동 미리보기 · 한 번 더 우클릭: 이동"
const STEP_2: String = "적 좌클릭: 명중률 확인 · 다시 좌클릭: 공격 (스킬 1~9)"
const STEP_3: String = "[T] 적 위협 범위 보기 · 마치면 [턴 종료] (Esc: 메뉴·도움말)"

var checks: int = 0
var failures: int = 0
var _dir: String = ""
var _saved_settings_path: String = ""
var _saved_save_path: String = ""
var _saved_autosave: bool = false


func _initialize() -> void:
	MonsterBaseline.apply()
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _reset_settings() -> void:
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)


func _open_battle(stage_index: int = 0, ally_first: bool = true) -> Dictionary:
	var scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var main: Node = scene.instantiate()
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.call("configure_new_run", stage_index)
	if stage_index == 0:
		battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	battle.set_process(false)
	current_scene = main
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	if stage_index == 0:
		units[0].cell = Vector2i(4, 9)
		units[1].cell = Vector2i(5, 9)
		units[2].cell = Vector2i(8, 8)
		units[3].cell = Vector2i(7, 9)
	actions.movement_animation = Callable()
	actions.attack_animation = Callable()
	actions.roll_animation = Callable()
	var order: Array[CombatUnit] = units.duplicate()
	if not ally_first:
		var enemies: Array[CombatUnit] = []
		var allies: Array[CombatUnit] = []
		for unit: CombatUnit in units:
			if unit.is_ally:
				allies.append(unit)
			else:
				enemies.append(unit)
		order = enemies
		order.append_array(allies)
	ScriptedDice.arrange_turns(turns, units, order)
	battle.call("_update_turn_ui")
	await process_frame
	return {"main": main, "battle": battle, "units": units, "turns": turns, "actions": actions, "hud": hud}


func _close_battle(ctx: Dictionary) -> void:
	var battle: Node2D = ctx.battle as Node2D
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.05).timeout
	(ctx.main as Node).queue_free()
	await process_frame


func _check_hint_layout(hud: CombatTurnHud, label: String) -> void:
	await process_frame
	await process_frame
	var viewport_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(640.0, 360.0))
	var hint_rect: Rect2 = hud.onboarding_hint.get_global_rect()
	var order_rect: Rect2 = (hud.get_node("OrderScroll") as Control).get_global_rect()
	var badge_rect: Rect2 = hud.top_left_badge.get_global_rect()
	var unit_rect: Rect2 = (hud.get_node("UnitDetails/UnitPanel") as Control).get_global_rect()
	_check(viewport_rect.encloses(hint_rect),
		"%s: 온보딩 힌트가 640x360 화면 안에 들어옴 %s" % [label, hint_rect])
	_check(hint_rect.position.y >= order_rect.end.y,
		"%s: 온보딩 힌트가 턴 순서 띠 아래에 위치 %s vs %s" % [label, hint_rect, order_rect])
	_check(not hint_rect.intersects(order_rect),
		"%s: 온보딩 힌트가 턴 순서 띠와 겹치지 않음 %s vs %s" % [label, hint_rect, order_rect])
	_check(not hint_rect.intersects(badge_rect),
		"%s: 온보딩 힌트가 좌상단 런 트랙 배지와 겹치지 않음 %s vs %s" % [label, hint_rect, badge_rect])
	_check(not hint_rect.intersects(unit_rect),
		"%s: 온보딩 힌트가 우상단 유닛 카드와 겹치지 않음 %s vs %s" % [label, hint_rect, unit_rect])


func _run() -> void:
	root.size = Vector2i(640, 360)
	_saved_settings_path = GameSettings.path
	_saved_save_path = GameSave.path
	_saved_autosave = GameSave.autosave
	_dir = "user://tests/combat_onboarding_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(_dir)
	GameSettings.path = _dir + "/settings.cfg"
	GameSave.path = _dir + "/save.bin"
	GameSave.autosave = true

	await _test_full_three_step_flow()
	await _test_skip_step_one_with_skill()
	await _test_early_end_turn()
	await _test_combat_ends_on_turn_one()
	await _test_seen_stays_hidden()
	await _test_non_first_stage_stays_hidden()
	await _test_enemy_first_then_ally_turn()
	await _test_move_without_remaining_actions_skips_to_step_three()
	await _test_second_move_stays_in_step_two()
	await _test_autosave_off_does_not_write_settings()
	await _test_round_two_stays_hidden()

	GameSave.autosave = _saved_autosave
	for file: String in [GameSettings.path, GameSettings.path + ".tmp", GameSave.path, GameSave.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(_dir)
	GameSettings.path = _saved_settings_path
	GameSave.path = _saved_save_path
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat onboarding: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 1) 1-1 전투 준비 중 숨김 -> 시작 시 1단계 -> 이동 -> 2단계 -> 스킬 -> 3단계 -> 턴 종료 시 저장·숨김.
func _test_full_three_step_flow() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	_check(not hud.onboarding_hint.visible, "전투 시작 전(준비 화면)에는 온보딩 힌트 숨김")
	battle.call("start_battle")
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_1,
		"1-1 첫 아군 턴 시작 시 1단계 문구 표시: " + hud.onboarding_hint_label.text)
	_check(hud.onboarding_hint.focus_mode == Control.FOCUS_NONE
		and hud.onboarding_hint.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"온보딩 힌트는 비차단(FOCUS_NONE, MOUSE_FILTER_IGNORE)")
	await _check_hint_layout(hud, "1단계")

	# 이동 1회 실행 -> 2단계로 전환.
	var move_cell: Vector2i = Vector2i(3, 9)
	await battle.call("_select_move_cell", move_cell)
	await battle.call("_select_move_cell", move_cell)
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_2,
		"이동 1회 후 2단계 문구로 전환: " + hud.onboarding_hint_label.text)
	await _check_hint_layout(hud, "2단계")

	# 스킬 1회 실행(선택 + 확정) -> 3단계로 전환.
	await battle.call("_on_action_selected", "battle_cry")
	await battle.call("_on_action_selected", "battle_cry")
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_3,
		"스킬 1회 후 3단계 문구로 전환: " + hud.onboarding_hint_label.text)
	await _check_hint_layout(hud, "3단계")
	_check(not GameSettings.onboarding_seen(), "턴 종료 전에는 onboarding_seen이 아직 false")

	# 턴 종료 -> 영구 숨김 및 GameSettings 저장.
	battle.call("_end_turn")
	await process_frame
	_check(not hud.onboarding_hint.visible, "첫 아군 턴 종료 후 온보딩 힌트 숨김")
	_check(GameSettings.onboarding_seen(), "첫 아군 턴 종료 후 GameSettings.onboarding_seen 저장됨")
	await _close_battle(ctx)


## 2) 1단계에서 이동 없이 공격·스킬을 바로 실행하면 3단계로 바로 넘어간다.
func _test_skip_step_one_with_skill() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_1,
		"건너뛰기 테스트: 1단계로 시작")
	await battle.call("_on_action_selected", "battle_cry")
	await battle.call("_on_action_selected", "battle_cry")
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_3,
		"이동 없이 스킬 실행 시 1단계를 건너뛰고 3단계로 전환: " + hud.onboarding_hint_label.text)
	battle.call("_end_turn")
	await process_frame
	_check(not hud.onboarding_hint.visible and GameSettings.onboarding_seen(),
		"건너뛰기 후 턴 종료 시 숨김 및 저장")
	await _close_battle(ctx)


## 3) 1단계에서 바로 턴 종료해도 완료로 저장하고 숨긴다.
func _test_early_end_turn() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(hud.onboarding_hint.visible, "조기 턴 종료 전 힌트 표시")
	battle.call("_end_turn")
	await process_frame
	_check(not hud.onboarding_hint.visible and GameSettings.onboarding_seen(),
		"1단계 조기 턴 종료 시 숨김 및 onboarding_seen 저장")
	await _close_battle(ctx)


## 4) 1턴 안에 전투가 끝나면(포기/승패) 숨기고 완료로 저장한다.
func _test_combat_ends_on_turn_one() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(hud.onboarding_hint.visible, "1턴 종료 전 힌트 표시")
	battle.call("_give_up")
	await process_frame
	_check(not hud.onboarding_hint.visible and GameSettings.onboarding_seen(),
		"1턴 중 전투 종료 시 힌트 숨김 및 onboarding_seen 저장")
	await _close_battle(ctx)


## 5) onboarding_seen == true이면 1-1을 새로 시작해도 숨김을 유지한다.
func _test_seen_stays_hidden() -> void:
	_reset_settings()
	GameSettings.set_onboarding_seen(true)
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(not hud.onboarding_hint.visible, "onboarding_seen == true면 1-1에서도 온보딩 힌트 숨김")
	await _close_battle(ctx)


## 6) 1-2 이상 스테이지에서는 onboarding_seen == false여도 숨김을 유지한다.
func _test_non_first_stage_stays_hidden() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(1, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(not hud.onboarding_hint.visible, "1-2 스테이지에서는 onboarding_seen == false여도 숨김")
	_check(not GameSettings.onboarding_seen(), "1-2 진입만으로 onboarding_seen이 바뀌지 않음")
	await _close_battle(ctx)


## 7) 1라운드에 적이 선공이면 적 턴에는 숨겼다가 첫 아군 턴이 열릴 때 1단계를 표시한다.
func _test_enemy_first_then_ally_turn() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, false)
	var battle: Node2D = ctx.battle
	var turns: CombatTurns = ctx.turns
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(not hud.onboarding_hint.visible, "1라운드 적 선공 중에는 온보딩 힌트 숨김")
	while turns.current_unit != null and not turns.current_unit.is_ally:
		turns.end_turn()
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_1,
		"적 선공이 끝나고 첫 아군 턴이 오면 1단계 표시: " + hud.onboarding_hint_label.text)
	await _close_battle(ctx)


## 8) 이동 후 남은 공격·스킬 행동이 없으면 2단계를 건너뛰고 3단계로 바로 간다.
func _test_move_without_remaining_actions_skips_to_step_three() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var turns: CombatTurns = ctx.turns
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	for unit: CombatUnit in turns.get_current_group():
		if unit.is_ally:
			unit.action_left = 0
			unit.bonus_action_left = 0
	var move_cell: Vector2i = Vector2i(3, 9)
	await battle.call("_select_move_cell", move_cell)
	await battle.call("_select_move_cell", move_cell)
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_3,
		"이동 후 남은 공격·스킬 행동이 없으면 3단계로 바로 전환: " + hud.onboarding_hint_label.text)
	await _close_battle(ctx)


## 8-2) 2단계에서 공격·스킬 없이 한 번 더 이동해도 3단계로 조기 전환되지 않고 2단계를 유지한다.
func _test_second_move_stays_in_step_two() -> void:
	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_1,
		"연속 이동 테스트: 1단계로 시작")

	# 첫 이동 -> 2단계로 전환.
	var first_move: Vector2i = Vector2i(3, 9)
	await battle.call("_select_move_cell", first_move)
	await battle.call("_select_move_cell", first_move)
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_2,
		"연속 이동 테스트: 첫 이동 후 2단계 전환: " + hud.onboarding_hint_label.text)

	# 공격·스킬 없이 두 번째 이동 -> 이동 중 busy 상태에서 3단계로 조기 전환되지 않고 2단계 유지.
	var second_move: Vector2i = Vector2i(4, 9)
	await battle.call("_select_move_cell", second_move)
	await battle.call("_select_move_cell", second_move)
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_2,
		"연속 이동 테스트: 두 번째 이동 후에도 2단계 유지: " + hud.onboarding_hint_label.text)
	await _close_battle(ctx)


## 9) GameSave.autosave == false이면 첫 아군 턴을 마쳐도 onboarding_seen을 저장하지 않고 settings.cfg를 만들지 않는다.
func _test_autosave_off_does_not_write_settings() -> void:
	_reset_settings()
	var previous_autosave: bool = GameSave.autosave
	GameSave.autosave = false
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var hud: CombatTurnHud = ctx.hud
	battle.call("start_battle")
	await process_frame
	_check(hud.onboarding_hint.visible and hud.onboarding_hint_label.text == STEP_1,
		"autosave 꺼짐 상태에서도 1-1 첫 아군 턴 힌트는 표시됨")
	battle.call("_end_turn")
	await process_frame
	_check(not hud.onboarding_hint.visible, "autosave 꺼짐 상태에서도 첫 아군 턴 종료 후 힌트 숨김")
	_check(not GameSettings.onboarding_seen(), "autosave == false이면 onboarding_seen이 false로 유지됨")
	_check(not FileAccess.file_exists(GameSettings.path), "autosave == false이면 settings.cfg를 생성하지 않음")
	await _close_battle(ctx)
	GameSave.autosave = previous_autosave


## 10) onboarding_seen == false여도 1-1을 2라운드 이상 아군 턴으로 불러오면 온보딩 힌트를 숨긴다.
func _test_round_two_stays_hidden() -> void:
	_reset_settings()
	var previous_autosave: bool = GameSave.autosave
	GameSave.autosave = false
	var source_ctx: Dictionary = await _open_battle(0, true)
	var source_battle: Node2D = source_ctx.battle
	var source_turns: CombatTurns = source_ctx.turns
	source_battle.call("start_battle")
	await process_frame
	var guard: int = 0
	while (source_turns.round_number < 2 or source_turns.current_unit == null or not source_turns.current_unit.is_ally) and guard < 32:
		guard += 1
		source_turns.end_turn()
	_check(source_turns.round_number >= 2 and source_turns.current_unit != null and source_turns.current_unit.is_ally,
		"2라운드 아군 턴 저장 상태 준비")
	var round_two_state: Dictionary = source_battle.call("combat_state")
	await _close_battle(source_ctx)
	GameSave.autosave = previous_autosave

	_reset_settings()
	var ctx: Dictionary = await _open_battle(0, true)
	var battle: Node2D = ctx.battle
	var turns: CombatTurns = ctx.turns
	var hud: CombatTurnHud = ctx.hud
	_check(battle.call("restore_combat", round_two_state), "2라운드 아군 턴 상태 복원 성공")
	await process_frame
	_check(turns.round_number >= 2 and turns.current_unit != null and turns.current_unit.is_ally,
		"복원 후 2라운드 아군 턴 유지")
	_check(not GameSettings.onboarding_seen(), "2라운드 진입 테스트 전제: onboarding_seen == false")
	_check(not hud.onboarding_hint.visible, "1-1 2라운드 이상에서는 onboarding_seen == false여도 온보딩 힌트 숨김")
	await _close_battle(ctx)
