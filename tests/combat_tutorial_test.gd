extends SceneTree
## 첫 전투 다섯 단계 안내, 처음 만날 때 한 줄 안내, `튜토리얼 다시 보기`를 실제 1-1 배치에서 검사한다(#1095).

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const WARRIOR: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
const ARCHER: CombatUnit.Kind = CombatUnit.Kind.ARCHER
const MAGE: CombatUnit.Kind = CombatUnit.Kind.MAGE

const GOAL: String = TutorialContent.GOAL
## 첫 아군의 턴에 나오는 단계. 목표는 `전투 시작`을 누르기 전에 나온다.
var _turn_steps: Array[String] = TutorialContent.STEPS.slice(1)

var checks: int = 0
var failures: int = 0
var _main: Node
var _battle: Node2D
var _units: Array[CombatUnit] = []
var _turns: CombatTurns
var _actions: CombatActions
var _hud: CombatTurnHud
var _tutorial: CombatTutorial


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


## 두 직업으로 실제 스테이지를 연다. enemies_first면 적이 먼저 턴을 갖는다.
func _open(first: CombatUnit.Kind, second: CombatUnit.Kind, stage_index: int = 0, enemies_first: bool = false) -> void:
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_battle = _main.get_node("Battle") as Node2D
	var kinds: Array[CombatUnit.Kind] = [first, second]
	_battle.set("party_kinds", kinds)
	_battle.call("configure_new_run", stage_index)
	root.add_child(_main)
	current_scene = _main
	_battle.set_process(false)
	await process_frame
	_turns = _battle.get("turns")
	_actions = _battle.get("actions")
	_hud = _battle.get_node("UI/TurnHud") as CombatTurnHud
	_tutorial = _battle.get("tutorial")
	_actions.movement_animation = Callable()
	_actions.attack_animation = Callable()
	_actions.roll_animation = Callable()
	_actions.prop_animation = Callable()
	_units = _battle.get("units")
	_arrange(enemies_first)


func _arrange(enemies_first: bool) -> void:
	var order: Array[CombatUnit] = []
	for wants_ally: bool in [not enemies_first, enemies_first]:
		for unit: CombatUnit in _units:
			if unit.is_ally == wants_ally:
				order.append(unit)
	ScriptedDice.arrange_turns(_turns, _units, order)
	_battle.call("_update_turn_ui")


func _start() -> void:
	_battle.call("start_battle")
	await process_frame


func _close() -> void:
	(_battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.05).timeout
	_main.queue_free()
	await process_frame


func _text() -> String:
	return _tutorial.overlay.message()


func _seen(id: String) -> bool:
	return id in GameSettings.tutorial_seen()


## 밝힌 첫 자리를 실제 마우스 입력으로 누른다. 막이나 창이 입력을 가로채면 아무 일도 일어나지 않는다.
func _press_spot(button: MouseButton) -> void:
	await process_frame
	var spots: Array[TutorialOverlay.Spot] = _tutorial.overlay.spots()
	_check(not spots.is_empty() and spots[0].pressed_here, "누를 곳을 밝힘: " + _tutorial.current_step())
	if spots.is_empty():
		return
	await _click(spots[0].rect.get_center(), button)


func _click(point: Vector2, button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
	for frame: int in range(3):
		await process_frame
	while _actions.busy:
		await process_frame


## 단계를 밝힌 곳만 눌러 끝낸다. 플레이어가 안내만 따라 할 때와 같다.
func _follow_step() -> void:
	match _tutorial.current_step():
		TutorialContent.GOAL:
			await _press_spot(MOUSE_BUTTON_LEFT)
		TutorialContent.MOVE:
			await _press_spot(MOUSE_BUTTON_RIGHT)
			await _press_spot(MOUSE_BUTTON_RIGHT)
		TutorialContent.ATTACK:
			await _press_spot(MOUSE_BUTTON_LEFT)
			_check_hit_chance_lit()
			await _press_spot(MOUSE_BUTTON_LEFT)
		TutorialContent.SKILL:
			await _press_spot(MOUSE_BUTTON_LEFT)
			await _press_spot(MOUSE_BUTTON_LEFT)
			if _tutorial.current_step() == TutorialContent.SKILL:
				await _press_spot(MOUSE_BUTTON_LEFT)
		TutorialContent.END_TURN:
			await _press_spot(MOUSE_BUTTON_LEFT)


## 거미를 고르면 명중률 이름표와 AC가 적힌 유닛 정보도, 상자를 고르면 내구도 이름표도 밝힌다. 이름표는 안내 창과 겹치지 않는다.
func _check_hit_chance_lit() -> void:
	var picked: Object = _tutorial.call("_picked_target", _turns.current_unit)
	var lit: Array = _tutorial.overlay.spots().map(func(spot: TutorialOverlay.Spot) -> Rect2: return spot.rect)
	if picked is CombatGrid.Prop:
		var tag: Rect2 = _hud.prop_tag.get_global_rect()
		var pointer: Control = _tutorial.overlay.get("_pointer") as Control
		_check(_hud.prop_tag.visible and tag.grow(1.0) in lit, "상자를 고르면 내구도 이름표도 밝힘")
		_check(pointer.visible and pointer.position.y <= tag.position.y, "화살표가 내구도 이름표를 가리지 않음 %s vs %s" % [pointer.position, tag])
		_check(not tag.intersects(_tutorial.overlay.panel.get_global_rect()), "내구도 이름표가 안내 창과 겹치지 않음 %s" % tag)
		return
	if not picked is CombatUnit:
		return
	for control: Control in [_hud.aim_tag, _hud.get_node("UnitDetails/UnitPanel") as Control]:
		_check(control.is_visible_in_tree() and control.get_global_rect().grow(1.0) in lit, "공격 대상을 고르면 %s도 밝힘" % control.name)
	_check(not _hud.aim_tag.get_global_rect().intersects(_tutorial.overlay.panel.get_global_rect()), "명중률 이름표가 안내 창과 겹치지 않음 %s vs %s" % [
		_hud.aim_tag.get_global_rect(), _tutorial.overlay.panel.get_global_rect()])


func _check_layout(label: String) -> void:
	await process_frame
	var panel: Rect2 = _tutorial.overlay.panel.get_global_rect()
	_check(Rect2(0.0, 0.0, 640.0, 360.0).encloses(panel), "%s: 안내 창이 화면 안에 있음 %s" % [label, panel])
	for obstacle: Control in [_hud.get_node("OrderScroll"), _hud.top_left_badge, _hud.get_node("UnitDetails/UnitPanel")]:
		_check(not panel.intersects(obstacle.get_global_rect()),
			"%s: 안내 창이 %s와 겹치지 않음 %s vs %s" % [label, obstacle.name, panel, obstacle.get_global_rect()])
	if not _battle.get("waiting_for_start"):
		var camera: CombatCamera = _battle.get_node("Camera") as CombatCamera
		camera.advance(CombatCamera.TURN_FOCUS_TIME + 0.01)
		var body: Rect2 = _tutorial.call("_drawn_rect", _tutorial.call("_cell_spot", _turns.current_unit.cell, false))
		_check(not panel.intersects(body), "%s: 안내 창이 행동 유닛을 가리지 않음 %s vs %s" % [label, panel, body])


func _run() -> void:
	root.size = Vector2i(640, 360)
	var saved: Array = [GameSettings.path, GameSave.path, GameSave.autosave]
	var dir: String = "user://tests/combat_tutorial_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dir)
	GameSettings.path = dir + "/settings.cfg"
	GameSave.path = dir + "/save.bin"
	GameSave.autosave = true

	await _test_follow_every_step(WARRIOR, MAGE)
	await _test_follow_every_step(ARCHER, WARRIOR)
	await _test_follow_every_step(MAGE, ARCHER)
	# `튜토리얼 다시 보기`는 1-1을 이긴 뒤라 지금 배치에서 나온다.
	await _test_follow_every_step(WARRIOR, MAGE, true)
	await _test_follow_every_step(ARCHER, WARRIOR, true)
	await _test_follow_every_step(MAGE, ARCHER, true)
	await _test_first_layout_until_won()
	await _test_first_layout_continue()
	await _test_first_layout_targets_in_reach()
	await _test_first_layout_after_earlier_win()
	await _test_steps_out_of_order()
	await _test_out_of_reach_target_keeps_pointing()
	await _test_guide_while_busy_or_other_action()
	await _test_keystone_from_skill_bar()
	await _test_advice_follows_the_board()
	await _test_advice_stays_in_sight()
	await _test_covered_actor_is_not_lit()
	await _test_attack_text_follows_the_target()
	await _test_summoned_fairy()
	await _test_second_ally_line()
	await _test_second_ally_line_after_enemies()
	await _test_step_that_cannot_be_done_waits()
	await _test_skip()
	await _test_enemy_first()
	await _test_defeat_resumes()
	await _test_win_finishes()
	await _test_continue_resumes()
	await _test_last_round()
	await _test_hidden_when_seen_or_later_stage()
	await _test_autosave_off_does_not_write_settings()
	await _test_hints()
	await _test_dimming_redraws()
	await _test_english_fits()
	await _test_roll_hint_for_keystone()
	await _test_reaction_and_preparation_hints()
	await _test_replay()

	for file: String in [GameSettings.path, GameSettings.path + ".tmp", GameSave.path, GameSave.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(dir)
	GameSettings.path = saved[0]
	GameSave.path = saved[1]
	GameSave.autosave = saved[2]
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat tutorial: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 밝힌 곳만 눌러 다섯 단계를 끝까지 간다. 직업마다 공격 거리와 스킬 조작이 다르다.
func _test_follow_every_step(first: CombatUnit.Kind, second: CombatUnit.Kind, won_before: bool = false) -> void:
	_reset_settings()
	if won_before:
		GameSettings.mark_first_stage_won()
	await _open(first, second)
	var who: String = _units[0].get_short_name() + (" 지금 배치" if won_before else " 첫 판")
	_check(_text() == TutorialContent.GOAL_TEXT and _tutorial.overlay.title.text == TutorialContent.GOAL_TITLE,
		who + ": 전투 시작 전에 이기는 조건을 보임: " + _text())
	var enemies: Array[CombatUnit] = _units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)
	_check(_tutorial.overlay.spots().size() > 1 and _tutorial.overlay.spots().size() <= enemies.size() + 1,
		who + ": 전투 시작 버튼과 적을 밝힘")
	var target: Object = null
	var struck: Array[Object] = []
	_actions.struck.connect(func(_attacker: CombatUnit, victim: CombatUnit, _cell: Vector2i, _hit: bool) -> void: struck.append(victim))
	_actions.damaged.connect(func(victim: Object) -> void: struck.append(victim))
	for step: String in TutorialContent.STEPS:
		_check(_tutorial.current_step() == step, "%s: %s 단계 차례 (실제 %s)" % [who, step, _tutorial.current_step()])
		_check(not _seen(step), "%s: 하기 전에는 %s를 끝낸 것으로 적지 않음" % [who, step])
		await _check_layout("%s %s" % [who, step])
		_check_chips(step, who)
		if step == TutorialContent.SKILL:
			var tab: Rect2 = _hud.dock_tab_rect(1)
			var lit: Array[TutorialOverlay.Spot] = _tutorial.overlay.spots()
			_check(tab.has_area() and lit.any(func(spot: TutorialOverlay.Spot) -> bool: return spot.rect == tab and not spot.pressed_here),
				who + ": 보조 행동 이름표도 밝힘")
			var pointer: Control = _tutorial.overlay.get("_pointer") as Control
			_check(pointer.visible and pointer.position.y <= tab.position.y, who + ": 화살표가 이름표를 가리지 않음 %s vs %s" % [pointer.position, tab])
		if step == TutorialContent.ATTACK:
			target = _tutorial.call("_attack_target", _units[0])
			_check(target is CombatUnit or won_before, who + ": 첫 판에서는 이동한 칸에서 거미를 칠 수 있음: " + _text())
			_check(_text() == (TutorialContent.ENEMY_FIRST if target is CombatUnit else TutorialContent.CRATE_FIRST),
				who + ": 칠 상대를 문구로 말함: " + _text())
			if target is CombatUnit and _units[0].is_ranged_attack():
				_check(CombatGrid.distance(_units[0].cell, (target as CombatUnit).cell) > 1, who + ": 멀리 쏘는 유닛을 적 곁으로 보내지 않음")
		await _follow_step()
		_check(_seen(step), "%s: 따라 하면 %s를 끝낸 것으로 적음" % [who, step])
		if step == TutorialContent.ATTACK:
			_check(target != null and target in struck, who + ": 안내한 상대를 실제로 공격함")
	_check(_turns.current_unit == _units[1] and _text() == TutorialContent.HINTS[TutorialContent.SECOND_ALLY] % _units[1].get_short_name(),
		who + ": 다음 아군 턴에 한 줄 안내: " + _text())
	var marks: Array[TutorialOverlay.Spot] = _tutorial.overlay.spots()
	_check(marks.size() == 1 and marks[0].rect.intersects((_hud.get_node("OrderScroll") as Control).get_global_rect())
		and not _tutorial.overlay.get("_dimmed"), who + ": 한 줄 안내는 어둡게 하지 않고 턴 순서 띠만 두름")
	await _close()


## 안내 창의 세 칸은 그 유닛에게 남은 것과 같고, 지금 단계가 쓰는 칸만 두드러진다.
func _check_chips(step: String, who: String) -> void:
	var chips: Array[TutorialOverlay.Chip] = _tutorial.overlay.chip_row.chips
	if step == GOAL:
		_check(chips.is_empty(), who + ": 목표에는 칸이 없음")
		return
	var actor: CombatUnit = _turns.current_unit
	var left: Array = chips.map(func(chip: TutorialOverlay.Chip) -> bool: return chip.left)
	_check(left == [actor.movement_left > 0, actor.action_left > 0, actor.bonus_action_left > 0], "%s %s: 남은 칸 %s" % [who, step, left])
	var current: Array = chips.map(func(chip: TutorialOverlay.Chip) -> bool: return chip.current)
	_check(current == [step == TutorialContent.MOVE, step == TutorialContent.ATTACK, step == TutorialContent.SKILL],
		"%s %s: 지금 쓰는 칸 %s" % [who, step, current])


const FIRST_CRATE: Vector2i = Vector2i(3, 11)
const USUAL_CRATE: Vector2i = Vector2i(4, 9)


## 열린 1-1이 첫 판용 배치(거미 3마리, 앞쪽 상자)인지 지금 배치(6마리, 길목 상자)인지 유닛과 물체로 본다.
func _check_layout_kind(first: bool, label: String) -> void:
	_units = _battle.get("units")
	var spiders: int = _units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally).size()
	var crates: Array = _actions.get_props().filter(func(prop: CombatGrid.Prop) -> bool: return prop.kind == "crate").map(
		func(prop: CombatGrid.Prop) -> Vector2i: return prop.cell)
	_check(spiders == (3 if first else 6) and crates == [FIRST_CRATE if first else USUAL_CRATE],
		"%s: %s 배치 (거미 %d, 상자 %s)" % [label, "첫 판용" if first else "지금", spiders, crates])


func _win() -> void:
	for unit: CombatUnit in _units:
		if not unit.is_ally:
			_actions.incapacitate(unit)
	_actions.changed.emit()
	await process_frame
	_check(_actions.is_victory(), "승리 준비")


## 이길 때까지는 건너뛰기나 런 종료(전투 포기·전멸) 뒤의 새 런도 첫 판용 배치이고, 이긴 뒤에는 안내를 다시 봐도 지금 배치다(#900).
func _test_first_layout_until_won() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	_check_layout_kind(true, "처음 여는 1-1")
	await _start()
	_tutorial.skip()
	_battle.call("_give_up")
	await process_frame
	await _close()
	await _open(WARRIOR, MAGE)
	_check_layout_kind(true, "건너뛰고 포기한 뒤 새 런")
	await _start()
	for unit: CombatUnit in _battle.get("party"):
		unit.hit_points = 0
	_actions.changed.emit()
	await process_frame
	_check(_actions.is_over() and not _actions.is_victory(), "전멸 준비")
	await _close()
	await _open(WARRIOR, MAGE)
	_check_layout_kind(true, "전멸한 뒤 새 런")
	await _start()
	_check(not GameSettings.first_stage_won(), "이기기 전에는 기록 없음")
	await _win()
	_check(GameSettings.first_stage_won(), "1-1을 이기면 기록")
	await _close()
	await _open(WARRIOR, MAGE, 1)
	await _start()
	_battle.call("_give_up")
	await process_frame
	await _close()
	await _open(WARRIOR, MAGE)
	_check_layout_kind(false, "1-2에서 진 뒤 새 런")
	await _close()
	GameSettings.request_tutorial_replay()
	await _open(WARRIOR, MAGE)
	await _start()
	_check(_tutorial.current_step() == TutorialContent.MOVE and GameSettings.first_stage_won(), "다시 보기로 이동 단계부터")
	_check_layout_kind(false, "이긴 뒤 튜토리얼 다시 보기")
	await _close()


## 저장은 어느 배치인지 함께 적는다. 이긴 기록과 관계없이 저장한 배치로 이어하고, 표시가 없는 옛 저장은 지금 배치다.
func _test_first_layout_continue() -> void:
	_reset_settings()
	await _open(WARRIOR, ARCHER)
	await _start()
	await _follow_step()
	var first: Dictionary = _battle.call("combat_state")
	await _win()
	var won: Dictionary = _battle.call("combat_state")
	await _close()
	_check(GameSettings.first_stage_won(), "이긴 기록이 있는 채로 이어하기")
	await _open(WARRIOR, ARCHER)
	_check_layout_kind(false, "이긴 뒤 새 1-1")
	var usual: Dictionary = _battle.call("combat_state")
	_check(_battle.call("restore_combat", first) and _battle.call("combat_state") == first, "첫 판용 저장을 그대로 복원")
	_check_layout_kind(true, "첫 판용 저장 이어하기")
	_check(_battle.call("restore_combat", won) and _battle.call("combat_state") == won, "첫 판용에서 이긴 저장을 그대로 복원")
	var legacy: Dictionary = usual.duplicate(true)
	legacy.erase("first_layout")
	_check(_battle.call("restore_combat", legacy) and _battle.call("combat_state") == usual, "표시가 없는 옛 저장을 복원")
	_check_layout_kind(false, "표시가 없는 옛 저장")
	# 배치 표시와 적의 수가 어긋나거나, 1-1이 아니거나, 타입이 다르면 거부한다.
	for case: Array in [[first, false, 0], [first, 1, 0], [first, true, 1]]:
		var broken: Dictionary = (case[0] as Dictionary).duplicate(true)
		broken.first_layout = case[1]
		broken.stage = case[2]
		_check(not _battle.call("restore_combat", broken), "맞지 않는 배치 표시 거부: %s, 스테이지 %d" % [case[1], case[2]])
	_check(_battle.call("combat_state") == usual, "거부하면 아무것도 바꾸지 않음")
	await _close()


## 어느 두 명을 골라도 두 아군 모두 첫 턴에 이동해서 거미와 상자를 칠 수 있다(튜토리얼 초안 1장).
func _test_first_layout_targets_in_reach() -> void:
	for kinds: Array in [[WARRIOR, ARCHER], [WARRIOR, MAGE], [ARCHER, MAGE]]:
		_reset_settings()
		await _open(kinds[0], kinds[1])
		await _start()
		for ally: CombatUnit in _battle.get("party"):
			_turns.select_unit(ally)
			var crate: CombatGrid.Prop = _actions.grid.prop_at(FIRST_CRATE)
			var from: Array = _actions.reachable_cells(ally).keys().filter(func(cell: Vector2i) -> bool:
				return _tutorial.call("_can_hit_prop", ally, crate, cell))
			_check(_turns.current_unit == ally and not from.is_empty(), "%s: 첫 턴에 상자를 칠 수 있는 칸이 있음" % ally.get_short_name())
			_check(_actions.reachable_cells(ally).keys().any(func(cell: Vector2i) -> bool:
				return _tutorial.call("_practice_enemy", ally, cell) != null), "%s: 첫 턴에 거미를 칠 수 있는 칸이 있음" % ally.get_short_name())
		_check_far_spiders()
		_check(not (_battle.get_node("Map") as CombatMap).occludes(FIRST_CRATE,
			(_battle.get_node("Map") as CombatMap).map_to_surface(FIRST_CRATE)), "앞쪽 상자 칸의 가운데는 장식에 가리지 않음")
		await _close()


## 나머지 두 거미는 제자리의 아군에게 첫 라운드에 닿지 않고, 바위를 오른쪽으로 굴리면 가운데 거미가 맞는다(스테이지 배치 3-4).
func _check_far_spiders() -> void:
	var enemies: Array[CombatUnit] = _units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)
	var far: Array[CombatUnit] = enemies.filter(func(enemy: CombatUnit) -> bool:
		return _units.all(func(unit: CombatUnit) -> bool:
			return not unit.is_ally or CombatGrid.distance(unit.cell, enemy.cell) > enemy.get_movement() + 1))
	_check(far.size() == 2, "멀리 선 거미 둘은 첫 라운드에 닿지 않음: %d" % far.size())
	var rock: CombatGrid.Prop = _actions.get_props().filter(func(prop: CombatGrid.Prop) -> bool: return prop.kind == "rock")[0]
	var start: Vector2i = _units[0].cell
	_units[0].cell = rock.cell + Vector2i.LEFT
	var roll: CombatProps.RockRoll = _actions.preview_rock(_units[0], rock)
	_check(far.any(func(enemy: CombatUnit) -> bool: return enemy in roll.collisions), "바위를 오른쪽으로 굴리면 거미가 맞음")
	_units[0].cell = start


## 기록이 생기기 전에 1-1을 이긴 사람은 첫 정비 안내로 알아본다. 자동 저장을 끈 테스트 진입은 늘 지금 배치다.
func _test_first_layout_after_earlier_win() -> void:
	_reset_settings()
	GameSettings.mark_tutorial_seen(TutorialContent.PREPARATION)
	await _open(WARRIOR, MAGE)
	_check_layout_kind(false, "전에 이긴 사람")
	await _close()
	GameSettings.request_tutorial_replay()
	await _open(WARRIOR, MAGE)
	_check(GameSettings.tutorial_seen().is_empty(), "본 안내를 지움")
	_check_layout_kind(false, "전에 이긴 사람의 튜토리얼 다시 보기")
	await _close()
	# 이긴 기록이 없어도 1-1을 지난 저장을 이어하면 이긴 사람으로 본다. 1-2에서 진 뒤의 새 런도 지금 배치다.
	_reset_settings()
	await _open(WARRIOR, MAGE, 1)
	await _start()
	var later: Dictionary = _battle.call("combat_state")
	later.erase("first_layout")
	_check(not GameSettings.first_stage_won() and _battle.call("restore_combat", later) and GameSettings.first_stage_won(),
		"1-2 저장을 이어하면 이긴 기록을 채움")
	_battle.call("_give_up")
	await process_frame
	await _close()
	await _open(WARRIOR, MAGE)
	_check_layout_kind(false, "기록 없이 이어한 1-2에서 진 뒤 새 런")
	await _close()
	_reset_settings()
	GameSave.autosave = false
	await _open(WARRIOR, MAGE)
	_check_layout_kind(false, "자동 저장을 끈 진입")
	await _start()
	await _win()
	_check(not GameSettings.first_stage_won(), "자동 저장이 꺼지면 이겨도 기록하지 않음")
	GameSave.autosave = true
	await _close()


## 순서와 다르게 해도 막지 않고, 한 일은 다시 시키지 않는다.
func _test_steps_out_of_order() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	await _battle.call("_on_action_selected", "holy_veil")
	_check(_tutorial.overlay.spots().is_empty() and _tutorial.current_step() == TutorialContent.MOVE,
		"다른 동작을 고르면 어두운 막을 걷음")
	await _battle.call("_on_action_selected", "holy_veil")
	_check(_seen(TutorialContent.SKILL) and _tutorial.current_step() == TutorialContent.MOVE,
		"스킬을 먼저 써도 이동 단계가 그대로 남음")
	await _follow_step()
	await _follow_step()
	_check(_tutorial.current_step() == TutorialContent.END_TURN, "먼저 쓴 스킬 단계는 건너뜀: " + _tutorial.current_step())
	# 안내대로 누를 때는 행동이 남아 있어도 턴 종료를 다시 묻지 않는다.
	var hud: CombatTurnHud = _battle.get_node("UI/TurnHud") as CombatTurnHud
	var actor: CombatUnit = _turns.current_unit
	actor.action_left = 1
	var enemy: CombatUnit = _units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally and unit.hit_points > 0)[0]
	enemy.cell = _actions.attack_reach_cells(actor, CombatActionRules.basic_attack(actor)).filter(func(cell: Vector2i) -> bool:
		return _actions.grid.is_floor(cell) and _actions.grid.unit_at(cell) == null)[0]
	_check(GameSettings.end_turn_check_enabled and _battle.call("_can_still_attack", actor), "튜토리얼이 아니면 물을 상황")
	hud.end_turn_requested.emit()
	_check(not hud.is_end_turn_open() and _turns.current_unit != actor, "튜토리얼이 턴 종료를 짚으면 묻지 않고 넘어감")
	await _close()


## 닿지 않는 적을 눌러도 "한 번 더"라고 하지 않고 칠 수 있는 거미를 계속 가리킨다.
func _test_out_of_reach_target_keeps_pointing() -> void:
	for first: CombatUnit.Kind in [WARRIOR, MAGE]:
		_reset_settings()
		await _open(first, ARCHER)
		await _start()
		await _follow_step()
		var near: Vector2 = _tutorial.overlay.spots()[0].rect.get_center()
		var far: Array[CombatUnit] = _units.filter(func(unit: CombatUnit) -> bool:
			return not unit.is_ally and not _tutorial.call("_can_hit_unit", _units[0], unit, _units[0].cell))
		_check(not far.is_empty(), "닿지 않는 적이 있음")
		for unit: CombatUnit in far:
			_battle.call("preview_enemy", unit)
			_check((_battle.get("selection") as CombatSelection).preview_target == unit, "닿지 않는 적을 미리보기로 고름")
			_check(_text() == TutorialContent.ENEMY_FIRST and _tutorial.overlay.spots()[0].rect.get_center() == near,
				"닿지 않는 적을 골라도 닿는 거미를 가리킴: " + _text())
		await _follow_step()
		_check(_seen(TutorialContent.ATTACK), "그 뒤에도 안내대로 거미를 공격할 수 있음")
		await _close()


## 명령을 실행하는 동안에는 안내를 감추고, 다른 동작을 고르면 화면에 없는 것을 말하지 않는다.
func _test_guide_while_busy_or_other_action() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	_battle.call("_on_action_selected", "sweep")
	await process_frame
	_check(_text() == TutorialContent.MOVE_ANYWHERE and _tutorial.overlay.spots().is_empty(),
		"이동 단계에서 다른 동작을 고르면 밝은 칸을 말하지 않음: " + _text())
	# 점프는 좌클릭으로 정하므로 걷기의 "한 번 더 우클릭"을 말하지 않는다.
	var actor: CombatUnit = (_battle.get("turns") as CombatTurns).current_unit
	var actions: CombatActions = _battle.get("actions") as CombatActions
	_battle.call("_on_action_selected", "jump")
	await process_frame
	_check(_text() == TutorialContent.OTHER_ACTION, "이동 단계에서 점프를 고르면 우클릭하라고 하지 않음: " + _text())
	(_battle.get("selection") as CombatSelection).choose_landing(actor, actions, actions.jump_cells(actor).keys()[0])
	_battle.call("_update_turn_ui")
	await process_frame
	_check(not (_battle.get("selection") as CombatSelection).preview_path.is_empty() and _text() == TutorialContent.OTHER_ACTION,
		"이동 단계에서 점프할 칸을 골라도 우클릭하라고 하지 않음: " + _text())
	(_battle.get("selection") as CombatSelection).reset()
	_battle.call("_update_turn_ui")
	await _follow_step()
	_battle.call("_on_action_selected", "sweep")
	await process_frame
	_check(_text() == TutorialContent.OTHER_ACTION and _tutorial.overlay.spots().is_empty(),
		"공격 단계에서 다른 동작을 고르면 거미를 말하지 않음: " + _text())
	(_battle.get("selection") as CombatSelection).reset()
	_battle.call("_update_turn_ui")
	_actions.busy = true
	await process_frame
	await process_frame
	_check(_text().is_empty() and _tutorial.overlay.spots().is_empty(), "명령을 실행하는 동안 안내를 감춤: " + _text())
	_actions.busy = false
	await process_frame
	await process_frame
	_check(_text() == TutorialContent.ENEMY_FIRST and _tutorial.overlay.spots()[0].pressed_here, "실행이 끝나면 다시 안내함: " + _text())
	await _close()


## 마법사가 스킬 바에서 쐐기돌을 골라 거미를 겨눠도 같은 안내가 이어진다.
func _test_keystone_from_skill_bar() -> void:
	_reset_settings()
	await _open(MAGE, WARRIOR)
	await _start()
	await _follow_step()
	await _battle.call("_on_action_selected", "keystone")
	_check(_text() == TutorialContent.ENEMY_FIRST and not _tutorial.overlay.spots().is_empty(), "쐐기돌을 골라도 거미를 밝힘")
	await _press_spot(MOUSE_BUTTON_LEFT)
	_check(_text() == TutorialContent.ENEMY_AGAIN, "거미를 한 번 겨누면 한 번 더 안내: " + _text())
	await _press_spot(MOUSE_BUTTON_LEFT)
	_check(_seen(TutorialContent.ATTACK), "쐐기돌로 공격 단계를 끝냄")
	await _close()


## 권하던 칸에 다른 유닛이 서면 갈 수 있는 다른 칸을 권한다.
func _test_advice_follows_the_board() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	var before: Vector2i = _tutorial.call("_advised_cell", _units[0])
	_units[2].cell = before
	_battle.call("_update_turn_ui")
	var after: Vector2i = _tutorial.call("_advised_cell", _units[0])
	_check(after != before and after in _actions.reachable_cells(_units[0]), "막힌 칸 대신 갈 수 있는 칸을 권함 %s → %s" % [before, after])
	# 적 곁에서는 곁을 벗어나는 길이 기회 공격을 받아 곁에 머무는 칸만 권한다. 재빠른 후퇴를 쓰면 다른 칸도 권한다.
	_units[2].cell = _units[0].cell + Vector2i(1, 0)
	var leaves: Callable = func(cell: Vector2i) -> bool: return not _actions.grid.are_surrounding(_units[2].cell, cell)
	_check(not (_tutorial.call("_advised_cells", _units[0]) as Array).any(leaves), "기회 공격을 받는 길은 권하지 않음")
	_units[0].disengaged = true
	_check((_tutorial.call("_advised_cells", _units[0]) as Array).any(leaves), "재빠른 후퇴를 쓰면 곁을 벗어나는 칸도 권함")
	await _close()


## 돌갑옷 대신 돌멩이 요정을 불러도 스킬 단계가 끝나고, 요정 차례에는 요정 이름으로 안내한다.
func _test_summoned_fairy() -> void:
	_reset_settings()
	await _open(MAGE, WARRIOR)
	await _start()
	await _follow_step()
	await _follow_step()
	_check(_tutorial.current_step() == TutorialContent.SKILL, "마법사의 스킬 단계: " + _tutorial.current_step())
	_battle.call("_on_action_selected", "stone_fairy")
	await process_frame
	_check(_tutorial.overlay.spots().is_empty(), "다른 스킬을 고르면 막을 걷음")
	var cell: Vector2i = _actions.aim_cells(_units[0], "stone_fairy")[0]
	_battle.call("_select_aim_cell", cell)
	_battle.call("_select_aim_cell", cell)
	while _actions.busy:
		await process_frame
	_check(_seen(TutorialContent.SKILL) and _tutorial.current_step() == TutorialContent.END_TURN,
		"요정 소환으로 스킬 단계를 끝냄: " + _tutorial.current_step())
	await _follow_step()
	var fairy: CombatUnit = _turns.current_unit
	_check(fairy.is_summon() and _text() == TutorialContent.HINTS[TutorialContent.SECOND_ALLY] % fairy.get_short_name(),
		"요정 차례 안내: " + _text())
	await _close()


## 화면을 옮겨 차례인 유닛이 HUD 뒤로 가면 그 유닛을 HUD 위에 덧그리지 않는다.
func _test_covered_actor_is_not_lit() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	var camera: CombatCamera = _battle.get_node("Camera") as CombatCamera
	camera.advance(CombatCamera.TURN_FOCUS_TIME + 0.01)
	await process_frame
	await process_frame
	_check(_tutorial.overlay.spots().size() == 2, "이동할 칸과 유닛을 함께 밝힘")
	var covered: int = 0
	for step: int in range(16):
		camera.pan(Vector2(0, 10))
		await process_frame
		for spot: TutorialOverlay.Spot in _tutorial.overlay.spots():
			if spot.art != null:
				for panel: Rect2 in _hud.panel_rects():
					_check(not panel.has_point(spot.rect.get_center()), "HUD 뒤의 유닛을 밝히지 않음 %s" % spot.rect)
		var actor_rect: Rect2 = _tutorial.call("_cell_rect", _units[0].cell)
		covered += int(_tutorial.call("_is_covered", Rect2(actor_rect.get_center(), Vector2.ONE)))
	_check(covered > 0, "유닛이 HUD 뒤로 가는 자리까지 화면을 옮김")
	await _close()


## 화면을 옮겨 거미가 가리면 상자를 밝힌다. 문구도 밝힌 상대와 같아야 한다.
func _test_attack_text_follows_the_target() -> void:
	_reset_settings()
	await _open(ARCHER, WARRIOR)
	await _start()
	await _follow_step()
	_check(_tutorial.current_step() == TutorialContent.ATTACK and _text() == TutorialContent.ENEMY_FIRST, "공격 단계에서 거미를 가리킴")
	var spider: CombatUnit = _tutorial.call("_attack_target", _units[0]) as CombatUnit
	_units[0].cell = _cell_reaching_both(spider)
	_actions.changed.emit()
	var camera: CombatCamera = _battle.get_node("Camera") as CombatCamera
	var named: Dictionary[String, bool] = {}
	for way: Vector2 in [Vector2(0, 10), Vector2(0, -10), Vector2(10, 0), Vector2(-10, 0)]:
		for step: int in range(24):
			camera.pan(way)
			await process_frame
			await process_frame
			var target: Object = _tutorial.call("_attack_target", _units[0])
			var expected: String = TutorialContent.ENEMY_FIRST if target is CombatUnit else TutorialContent.CRATE_FIRST
			_check(_text() == expected, "문구와 밝힌 상대가 같음: " + _text())
			named[_text()] = true
	_check(named.size() == 2, "거미와 상자를 모두 가리키는 자리까지 화면을 옮김")
	await _close()


## 거미와 상자가 모두 닿는 칸.
func _cell_reaching_both(spider: CombatUnit) -> Vector2i:
	for x: int in range(14):
		for y: int in range(14):
			var cell: Vector2i = Vector2i(x, y)
			if (not _actions.grid.is_blocked(cell) and _actions.grid.unit_at(cell) == null and CombatGrid.distance(cell, spider.cell) > 1
					and _tutorial.call("_practice_enemy", _units[0], cell) != null and _tutorial.call("_practice_prop", _units[0], cell) != null):
				return cell
	_check(false, "거미와 상자가 모두 닿는 칸이 있음")
	return _units[0].cell


## 안내 창·HUD에 가린 칸은 권하지 않는다. 화면을 키우면 권하던 칸이 창 뒤로 갈 수 있다.
func _test_advice_stays_in_sight() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	_units[0].action_left = 0
	_battle.call("_update_turn_ui")
	await process_frame
	var before: Vector2i = _tutorial.call("_advised_cell", _units[0])
	_tutorial.overlay.panel.position = (_tutorial.call("_cell_rect", before) as Rect2).position
	var after: Vector2i = _tutorial.call("_advised_cell", _units[0])
	_check(after != before and not _tutorial.call("_is_covered", _tutorial.call("_cell_rect", after)),
		"안내 창에 가린 칸 대신 보이는 칸을 권함 %s → %s" % [before, after])
	_tutorial.call("_light_spots", _units[0])
	_check(_tutorial.overlay.spots()[0].rect == _tutorial.call("_cell_rect", after), "새로 권한 칸으로 밝은 곳을 옮김")
	_tutorial.overlay.panel.position = Vector2.ZERO
	_tutorial.overlay.panel.size = Vector2(640, 360)
	_tutorial.call("_light_spots", _units[0])
	_check(_tutorial.overlay.spots().is_empty() and _text() == TutorialContent.MOVE_ANYWHERE,
		"보이는 칸이 없으면 밝은 칸을 말하지 않음: " + _text())
	await _close()


## 다음 아군 안내는 단계가 남지 않은 아군의 턴이 시작될 때만 나오고, 이어하기에서도 나온다.
func _test_second_ally_line() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	_battle.call("_end_turn")
	await process_frame
	for step: String in [TutorialContent.MOVE, TutorialContent.ATTACK, TutorialContent.SKILL]:
		_check(_tutorial.current_step() == step, "먼저 턴을 끝내면 다음 아군이 남은 단계를 함: " + _tutorial.current_step())
		await _follow_step()
	_check(_text().is_empty(), "단계를 직접 한 아군에게는 뒤늦게 차례 안내를 하지 않음: " + _text())
	await _close()

	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	for step: String in _turn_steps:
		await _follow_step()
	var state: Dictionary = _battle.call("combat_state")
	await _close()
	_reset_settings()
	for step: String in TutorialContent.STEPS:
		GameSettings.mark_tutorial_seen(step)
	await _open(WARRIOR, MAGE)
	_battle.call("restore_combat", state)
	await process_frame
	_check(_text() == TutorialContent.HINTS[TutorialContent.SECOND_ALLY] % _units[1].get_short_name(),
		"다음 아군 턴의 저장을 이어하면 차례 안내가 나옴: " + _text())
	await _close()


## 두 아군 사이에 적 턴이 끼어도 다음 아군에게 차례 안내가 나온다. 그사이 먼저 한 아군이 쓰러지거나 이어해도 같다.
func _test_second_ally_line_after_enemies() -> void:
	for between: String in ["", "쓰러짐", "이어하기"]:
		_reset_settings()
		await _open(WARRIOR, MAGE)
		var order: Array[CombatUnit] = _units.duplicate()
		order.erase(_units[1])
		order.append(_units[1])
		ScriptedDice.arrange_turns(_turns, _units, order)
		_battle.call("_update_turn_ui")
		await _start()
		for step: String in _turn_steps:
			await _follow_step()
		_check(not _turns.current_unit.is_ally and _text().is_empty(), "사이의 적 턴에는 안내 없음")
		if between == "쓰러짐":
			_units[0].hit_points = 0
			_actions.incapacitate(_units[0])
		elif between == "이어하기":
			_check(_battle.call("restore_combat", _battle.call("combat_state")), "적 턴의 저장을 복원")
			_units = _battle.get("units")
		while not _turns.current_unit.is_ally:
			_turns.end_turn()
		await process_frame
		_check(_turns.round_number == 1 and _turns.current_unit == _units[1]
			and _text() == TutorialContent.HINTS[TutorialContent.SECOND_ALLY] % _units[1].get_short_name(),
			"적 턴 뒤 다음 아군에게 차례 안내(%s): %s" % [between, _text()])
		await _close()


## 지금 할 수 없는 단계는 건너뛰고, 할 수 있는 턴에 다시 보인다.
func _test_step_that_cannot_be_done_waits() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	_units[0].action_left = 0
	await _follow_step()
	_check(_tutorial.current_step() == TutorialContent.SKILL, "행동이 없으면 공격 단계를 건너뜀: " + _tutorial.current_step())
	await _follow_step()
	await _follow_step()
	_check(_turns.current_unit == _units[1] and not _seen(TutorialContent.ATTACK), "안 한 공격은 끝낸 것으로 적지 않음")
	# 마법사를 상자 곁에 두면 못 한 공격 단계가 돌아온다.
	for prop: CombatGrid.Prop in _actions.get_props():
		if prop.kind == "crate":
			for offset: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT]:
				if not _actions.grid.is_blocked(prop.cell + offset) and _tutorial.current_step().is_empty():
					_units[1].cell = prop.cell + offset
					_battle.call("_update_turn_ui")
	_check(_tutorial.current_step() == TutorialContent.ATTACK, "할 수 있는 턴에 공격 단계가 다시 나옴: " + _tutorial.current_step())
	await _close()


func _test_skip() -> void:
	_reset_settings()
	await _open(ARCHER, MAGE)
	await _start()
	await process_frame
	var centered: float = _tutorial.overlay.panel.position.x
	root.size = Vector2i(700, 360)
	await process_frame
	_check(_tutorial.overlay.panel.position.x == centered + 30.0, "창 폭이 바뀌면 안내 창이 화면 가운데를 따라감")
	root.size = Vector2i(640, 360)
	await process_frame
	await _click(_tutorial.overlay.skip_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_check(_text().is_empty() and _tutorial.overlay.spots().is_empty(), "건너뛰기를 누르면 안내와 막이 사라짐")
	for id: String in TutorialContent.STEPS + [TutorialContent.SECOND_ALLY]:
		_check(_seen(id), "건너뛰면 다시 나오지 않음: " + id)
	_check(not _seen(TutorialContent.SKILL_INFO), "건너뛰어도 처음 만날 때 한 줄 안내는 남음")
	_battle.call("_end_turn")
	await process_frame
	_check(_turns.current_unit == _units[1] and _text().is_empty(), "건너뛴 뒤 다음 아군 턴에도 안내 없음")
	await _close()
	# 전투를 시작하기 전의 목표 안내에서도 건너뛸 수 있다.
	_reset_settings()
	await _open(ARCHER, MAGE)
	await process_frame
	await _click(_tutorial.overlay.skip_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	_check(_text().is_empty() and _tutorial.overlay.spots().is_empty(), "목표 안내에서 건너뛰기")
	await _start()
	_check(_text().is_empty() and _tutorial.current_step().is_empty(), "목표에서 건너뛰면 첫 턴에도 안내 없음: " + _text())
	await _close()


func _test_enemy_first() -> void:
	_reset_settings()
	await _open(WARRIOR, ARCHER, 0, true)
	await _start()
	_check(not _turns.current_unit.is_ally and _text().is_empty(), "적이 먼저면 적 턴에는 안내 숨김")
	while not _turns.current_unit.is_ally:
		_turns.end_turn()
	await process_frame
	_check(_tutorial.current_step() == TutorialContent.MOVE and not _tutorial.overlay.spots().is_empty(),
		"첫 아군 턴에 이동 단계부터 시작")
	await _close()


## 지면 끝낸 단계는 그대로 두고 못 끝낸 단계부터 다시 보인다.
func _test_defeat_resumes() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	await _follow_step()
	_battle.call("_give_up")
	await process_frame
	_check(_text().is_empty() and not _seen(TutorialContent.ATTACK), "포기하면 안내를 숨기고 남은 단계는 그대로 둠")
	await _close()
	await _open(ARCHER, MAGE)
	await _start()
	_check(_tutorial.current_step() not in ["", TutorialContent.MOVE], "다시 하면 이동 다음 단계부터: " + _tutorial.current_step())
	await _close()


func _test_win_finishes() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	for unit: CombatUnit in _units:
		if not unit.is_ally:
			unit.hit_points = 0
	_actions.changed.emit()
	await process_frame
	_check(_actions.is_victory(), "1-1 승리 준비")
	for step: String in TutorialContent.STEPS:
		_check(_seen(step), "1-1을 이기면 남은 단계도 끝남: " + step)
	await _close()


func _test_continue_resumes() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	await _follow_step()
	var state: Dictionary = _battle.call("combat_state")
	await _close()
	await _open(WARRIOR, MAGE)
	_check(_battle.call("restore_combat", state), "이동한 뒤의 저장을 복원")
	await process_frame
	_check(_tutorial.current_step() == TutorialContent.ATTACK, "이어하면 다음 단계부터: " + _tutorial.current_step())
	await _close()


func _test_last_round() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE)
	await _start()
	_turns.round_number = TutorialContent.LAST_ROUND
	_battle.call("_update_turn_ui")
	_check(_tutorial.current_step() == TutorialContent.MOVE, "%d라운드까지는 못 끝낸 단계를 보임" % TutorialContent.LAST_ROUND)
	_turns.round_number = TutorialContent.LAST_ROUND + 1
	_battle.call("_update_turn_ui")
	_check(_tutorial.current_step().is_empty(), "그 뒤 라운드에는 단계를 보이지 않음")
	await _close()


func _test_hidden_when_seen_or_later_stage() -> void:
	_reset_settings()
	await _open(WARRIOR, MAGE, 1)
	await _start()
	_check(_tutorial.current_step().is_empty() and _text() == TutorialContent.HINTS[TutorialContent.THREAT],
		"1-2에서는 단계 대신 위협 범위 안내: " + _text())
	_battle.call("_end_turn")
	await process_frame
	_check(_text().is_empty() and Array(GameSettings.tutorial_seen()) == [TutorialContent.THREAT], "1-2에서 턴을 끝내도 단계를 끝낸 것으로 적지 않음")
	await _close()
	for id: String in TutorialContent.STEPS + [TutorialContent.SECOND_ALLY]:
		GameSettings.mark_tutorial_seen(id)
	await _open(WARRIOR, MAGE)
	await _start()
	_check(_text().is_empty(), "이미 본 사람에게는 1-1에서도 보이지 않음")
	await _close()


func _test_autosave_off_does_not_write_settings() -> void:
	_reset_settings()
	GameSave.autosave = false
	await _open(WARRIOR, MAGE)
	await _start()
	await _follow_step()
	_check(_tutorial.current_step() == TutorialContent.ATTACK, "자동 저장이 꺼져도 안내는 진행됨")
	_check(not FileAccess.file_exists(GameSettings.path), "자동 저장이 꺼지면 설정 파일을 만들지 않음")
	await _close()
	GameSave.autosave = true


## 이동·공격 미리보기와 라운드로 뜨는 한 줄 안내. 한 턴에 하나만, 한 번만 보인다.
func _test_hints() -> void:
	_reset_settings()
	for id: String in TutorialContent.STEPS + [TutorialContent.SECOND_ALLY]:
		GameSettings.mark_tutorial_seen(id)
	await _open(ARCHER, WARRIOR)
	await _start()
	_check(_text().is_empty(), "조건이 없으면 한 줄 안내 없음")
	var enemy: CombatUnit = _units[2]
	enemy.cell = _units[0].cell + Vector2i.RIGHT
	_battle.call("_update_turn_ui")
	_battle.call("_select_move_cell", Vector2i(0, 9))
	_check(_text() == TutorialContent.HINTS[TutorialContent.OPPORTUNITY], "기회 공격을 받는 길을 고르면 안내: " + _text())
	await _check_layout("기회 공격 안내")
	(_battle.get("selection") as CombatSelection).clear_preview()
	_battle.call("preview_enemy", enemy)
	_check(_text() == TutorialContent.HINTS[TutorialContent.OPPORTUNITY] and not _seen(TutorialContent.ROLL_MODE),
		"한 턴에는 안내 하나만 보이고 다음 안내를 본 것으로 적지 않음")
	_battle.call("_end_turn")
	await process_frame
	_check(_text().is_empty(), "턴이 끝나면 안내가 사라짐: " + _text())
	# 다음 라운드의 궁수 턴.
	while _turns.current_unit != _units[0]:
		_turns.end_turn()
	enemy.cell = _units[0].cell + Vector2i.RIGHT
	_battle.call("_update_turn_ui")
	_check(_turns.round_number == TutorialContent.SKILL_INFO_ROUND and _text() == TutorialContent.HINTS[TutorialContent.SKILL_INFO],
		"%d라운드에 스킬 설명 안내: %s" % [_turns.round_number, _text()])
	_check(_tutorial.overlay.spots().size() == 1 and _tutorial.overlay.spots()[0].rect.intersects(
		_hud.action_button("aegisal").get_global_rect()), "설명을 볼 스킬 버튼을 가리킴")
	await _check_layout("스킬 설명 안내")
	var stood: Vector2i = _units[0].cell
	var camera: CombatCamera = _battle.get_node("Camera") as CombatCamera
	for cell: Vector2i in [Vector2i(1, 8), Vector2i(3, 6), Vector2i(4, 5), Vector2i(5, 4)]:
		_units[0].cell = cell
		camera.follow_turn(null, 0)
		_battle.call("_update_turn_ui")
		await _check_layout("맵 위쪽 %s의 스킬 설명 안내" % cell)
	_units[0].cell = stood
	_turns.round_number += 1
	_battle.call("preview_enemy", enemy)
	_check(_text() == TutorialContent.ROLL_NEAR, "붙은 적에게 활을 겨누면 불리 안내: " + _text())
	# 같은 턴에 불리하지 않은 공격을 겨누면, 눈앞의 명중률과 어긋나는 불리 안내를 감춘다.
	var near: Vector2i = enemy.cell
	enemy.cell = _plain_shot_cell(enemy)
	for action: String in ["attack", "trick_arrow"]:
		_battle.get("selection").reset()
		_battle.call("_update_turn_ui")
		_check(_text() == TutorialContent.ROLL_NEAR, "겨누기 전에는 앞서 띄운 안내가 남아 있음: " + _text())
		if action == "attack":
			_battle.call("preview_enemy", enemy)
		else:
			_battle.call("_on_action_selected", action)
			_battle.get("selection").choose_aim(_units[0], _actions, enemy.cell)
			_battle.call("_update_turn_ui")
		_check("AC" in _hud.aim_tag.shown_text() and "옆에 적" not in _hud.aim_tag.shown_text() and _text().is_empty(),
			"유리도 불리도 없는 공격을 겨누면 불리 안내를 감춤: %s %s / %s" % [action, _hud.aim_tag.shown_text(), _text()])
	_battle.get("selection").reset()
	enemy.cell = near
	_battle.get("selection").clear_preview()
	_turns.round_number += 1
	_battle.call("_update_turn_ui")
	_check(_text().is_empty() and not _seen(TutorialContent.THREAT), "본 안내는 다시 나오지 않고 1-1에는 위협 범위 안내가 없음: " + _text())
	await _close()
	# 위협 범위는 적이 멀리서 오는 1-2에서 알려 준다.
	await _open(ARCHER, WARRIOR, 1)
	await _start()
	_check(_text() == TutorialContent.HINTS[TutorialContent.THREAT] and _tutorial.overlay.spots().size() == 1,
		"1-2의 첫 턴에 위협 범위 안내: " + _text())
	await _check_layout("위협 범위 안내")
	_battle.call("_update_turn_ui")
	_check(_tutorial.covered_top() == CombatTutorial.HINT_COVERED_TOP, "안내가 떠 있는 동안 유닛을 안내 창 아래에 둠")
	# 굴림이 떠 있는 동안 한 줄 안내를 숨겨, 판정 창이 페이드까지 한자리에 있고 끝나면 안내가 돌아온다.
	var dice: CombatDiceRollView = _battle.get("dice_view") as CombatDiceRollView
	var result: CombatChecks.RollResult = CombatChecks.RollResult.new()
	result.rolls = [14] as Array[int]
	result.faces = [10] as Array[int]
	result.selected_roll = 14
	result.total = 17
	result.success = true
	dice.play(CombatDiceRoll.hit(_units[0], 20, result, 3, 12))
	await process_frame
	var spots: Dictionary[Vector2, bool] = {}
	var hidden: bool = true
	while dice.visible:
		_battle.call("_update_turn_ui")
		hidden = hidden and _text().is_empty()
		spots[dice.get("_origin")] = true
		await process_frame
	await process_frame
	_check(hidden and spots.size() == 1, "주사위가 떠 있는 동안 한 줄 안내를 숨기고 판정 창은 한자리에 있음: %s" % [spots.keys()])
	_check(_text() == TutorialContent.HINTS[TutorialContent.THREAT], "주사위가 사라지면 안내가 돌아옴: " + _text())
	_battle.call("_toggle_threat")
	_check(_tutorial.covered_top() == 0.0, "안내가 사라지면 화면 위치를 되돌림")
	_check(_text().is_empty() and _seen(TutorialContent.THREAT), "위협 범위를 켜면 안내가 사라짐")
	await _close()


## 단계와 한 줄 안내가 같은 곳을 밝혀도 어두운 막을 새로 그리거나 걷는다.
func _test_dimming_redraws() -> void:
	_reset_settings()
	await _open(ARCHER, WARRIOR)
	var overlay: TutorialOverlay = _tutorial.overlay
	_tutorial.set_process(false)
	var drawn: Array[int] = [0]
	overlay.draw.connect(func() -> void: drawn[0] += 1)
	for dimmed: bool in [false, true]:
		await process_frame
		await process_frame
		drawn[0] = 0
		if dimmed:
			overlay.show_step("", [], "문구")
		else:
			overlay.show_hint("문구", TutorialOverlay.PANEL_TOP, overlay.spots())
		await process_frame
		await process_frame
		_check(drawn[0] > 0, "밝힌 곳이 같아도 다시 그림 (어둡게 %s)" % dimmed)
	await _close()


## 한 줄 안내는 영어에서도 화면 안에 들어온다.
func _test_english_fits() -> void:
	_reset_settings()
	var locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	await _open(ARCHER, WARRIOR)
	for hint: String in TutorialContent.HINTS.values() + [TutorialContent.ROLL_NEAR]:
		var message: String = tr(hint) % "Archer" if "%s" in hint else tr(hint)
		_tutorial.overlay.show_hint(message, TutorialOverlay.PANEL_TOP, [])
		await process_frame
		var panel: Rect2 = _tutorial.overlay.panel.get_global_rect()
		_check(Rect2(0.0, 0.0, 640.0, 360.0).encloses(panel), "영어 안내가 화면 안에 있음 %s: %s" % [panel, message])
	TranslationServer.set_locale(locale)
	await _close()


## 궁수의 기본 공격과 재주 화살이 유리도 불리도 없이 닿는 칸.
func _plain_shot_cell(enemy: CombatUnit) -> Vector2i:
	var home: Vector2i = enemy.cell
	for y: int in 14:
		for x: int in 14:
			var cell: Vector2i = Vector2i(x, y)
			if not _actions.grid.is_floor(cell) or _actions.grid.unit_at(cell) != null:
				continue
			enemy.cell = cell
			var plain: bool = _actions.can_aim(_units[0], "trick_arrow", cell) and ["attack", "trick_arrow"].all(func(action: String) -> bool:
				var preview: CombatChecks.AttackPreview = _actions.grid.attack_preview(_units[0], enemy, action)
				return not preview.is_blocked() and preview.mode == CombatChecks.RollMode.NORMAL)
			enemy.cell = home
			if plain:
				return cell
	_check(false, "유리도 불리도 없이 닿는 칸을 찾음")
	return home


## 칸을 겨누는 쐐기돌도 미리보기에 불리가 보이면 안내한다.
func _test_roll_hint_for_keystone() -> void:
	_reset_settings()
	for id: String in TutorialContent.STEPS + [TutorialContent.SECOND_ALLY]:
		GameSettings.mark_tutorial_seen(id)
	await _open(MAGE, WARRIOR)
	await _start()
	_units[2].cell = _units[0].cell + Vector2i.RIGHT
	_battle.call("_update_turn_ui")
	await _battle.call("_on_action_selected", "keystone")
	_check(_text().is_empty(), "겨누기 전에는 안내 없음: " + _text())
	await process_frame
	var spot: TutorialOverlay.Spot = _tutorial.call("_cell_spot", _units[2].cell, true)
	await _click(spot.rect.get_center(), MOUSE_BUTTON_LEFT)
	_check(_text() == TutorialContent.ROLL_NEAR, "쐐기돌로 붙은 적을 겨누면 불리 안내: " + _text())
	await _close()


func _test_reaction_and_preparation_hints() -> void:
	_reset_settings()
	for id: String in TutorialContent.STEPS + [TutorialContent.SECOND_ALLY]:
		GameSettings.mark_tutorial_seen(id)
	await _open(WARRIOR, MAGE)
	await _start()
	var hint: String = TutorialContent.HINTS[TutorialContent.REACTION]
	_battle.call("_on_reaction_requested", "opportunity", "기회 공격을 사용하시겠습니까?")
	await process_frame
	_check(_hud.reaction_dialog.dialog_text == "기회 공격을 사용하시겠습니까?\n" + hint and _text().is_empty() and _seen(TutorialContent.REACTION),
		"첫 반응 창의 질문 아래에 설명을 더하고 안내 창은 따로 띄우지 않음: " + _hud.reaction_dialog.dialog_text)
	_check(root.get_visible_rect().encloses(Rect2(_hud.reaction_dialog.position, _hud.reaction_dialog.size)), "설명을 더한 반응 창이 화면 안")
	_actions.reaction_decided.emit(false)
	await process_frame
	_battle.call("_on_reaction_requested", "opportunity", "기회 공격을 사용하시겠습니까?")
	_check(_hud.reaction_dialog.dialog_text == "기회 공격을 사용하시겠습니까?", "두 번째 반응 창에는 설명 없음")
	_actions.reaction_decided.emit(false)
	_tutorial.set("_seen", {} as Dictionary[String, bool])
	for first: bool in [true, false]:
		_battle.call("_on_reaction_requested", "reflex", "피하시겠습니까?")
		await process_frame
		var lesson: Label = _hud.reflex_banner.find_child("Lesson", true, false) as Label
		_check(_hud.reflex_banner.visible and lesson.visible == first and (not first or lesson.text == hint)
			and not _tutorial.overlay.panel.visible, "반사신경 설명도 첫 배너 안에만 한 줄로 보임")
		_actions.reaction_decided.emit(false)
		await process_frame
	var preparation: CombatPreparation = _battle.get("preparation")
	var rewards: Array[Dictionary] = []
	for expected: bool in [true, false]:
		preparation.first_hint = _tutorial.take_preparation_hint()
		preparation.open_rewards(_battle.get("loot"), _battle.get("party"), rewards, false, false)
		_check((preparation.hint_label.text == TutorialContent.HINTS[TutorialContent.PREPARATION]) == expected,
			"정비 안내는 첫 정비 화면에만: " + preparation.hint_label.text)
		preparation.hide()
	await _close()


func _test_replay() -> void:
	_reset_settings()
	var help: HelpScreen = (load("res://scenes/help.tscn") as PackedScene).instantiate() as HelpScreen
	root.add_child(help)
	help.open()
	_check(help.replay_button.disabled, "본 안내가 없으면 다시 보기를 누를 수 없음")
	for id: String in TutorialContent.STEPS + [TutorialContent.THREAT]:
		GameSettings.mark_tutorial_seen(id)
	help.open()
	_check(not help.replay_button.disabled, "본 안내가 있으면 다시 보기를 누를 수 있음")
	help.replay_button.pressed.emit()
	_check(GameSettings.tutorial_replay() and help.replay_button.disabled, "다시 보기를 누르면 예약하고 잠김")
	await _open(WARRIOR, MAGE)
	await _start()
	_check(_tutorial.current_step() == TutorialContent.MOVE and Array(GameSettings.tutorial_seen()) == [GOAL]
		and not GameSettings.tutorial_replay(), "다음 1-1은 이동 단계부터이고 예약이 풀림")
	# 1-1 도중에 누르면 이번 판은 이어지고 그다음 1-1이 처음부터 다시 나온다.
	await _follow_step()
	help.open()
	help.replay_button.pressed.emit()
	for step: int in range(3):
		await _follow_step()
	_check(_seen(TutorialContent.END_TURN), "눌러 둔 뒤에도 이번 판의 단계는 이어짐")
	var state: Dictionary = _battle.call("combat_state")
	_battle.call("restore_combat", state)
	_check(GameSettings.tutorial_replay() and _seen(TutorialContent.END_TURN), "이어하기는 예약을 쓰지 않음")
	await _close()
	# 1-2에서는 예약을 쓰지 않고, 그사이 본 안내도 다음 1-1에서 함께 지운다.
	await _open(WARRIOR, MAGE, 1)
	await _start()
	_battle.call("_toggle_threat")
	_check(_seen(TutorialContent.THREAT) and GameSettings.tutorial_replay(), "1-2에서는 예약이 남음")
	await _close()
	await _open(WARRIOR, MAGE)
	await _start()
	_check(_tutorial.current_step() == TutorialContent.MOVE and Array(GameSettings.tutorial_seen()) == [GOAL],
		"그다음 1-1은 모든 안내가 다시 나옴")
	await _close()
	help.queue_free()
