extends SceneTree

## 실제 전투 피드백의 이동 경로와 상태 표시 겹침을 매 프레임 검사한다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const CaptureObserver = preload("res://tests/capture_observer.gd")

## 다른 노드들이 이번 프레임을 마친 뒤에 알린다.
class LateFrame extends Node:
	signal passed

	func _process(_delta: float) -> void:
		# 유닛을 옮기는 Tween과 팝업 맞추기가 끝난 뒤, 곧 그릴 모습을 본다.
		create_tween().tween_callback(passed.emit.call_deferred)


var checks: int = 0
var failures: int = 0
var battle: Node2D
var turns: CombatTurns
var observer: CaptureObserver
var collisions: Array[String] = []
var messages: Array[String] = []
var monitoring: bool = true
var popup_samples: int = 0
var popup_styles: Dictionary[String, Array] = {}
var manual: bool = "--manual" in OS.get_cmdline_user_args()
var finished: bool = false


func _initialize() -> void:
	MonsterBaseline.apply()
	# 턴을 바로 넘기는 검사라 턴 종료 확인을 끈다. 확인 창은 pause_test가 본다.
	GameSettings.end_turn_check_enabled = false
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	create_timer(180.0 if manual else 90.0, true, false, true).timeout.connect(func() -> void:
		if not finished:
			push_error("Combat feedback watchdog expired")
			quit(1))
	root.size = Vector2i(1280, 720)
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	battle = main.get_node("Battle") as Node2D
	(battle.get("progress") as CombatActProgress).stage_index = 8
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	_check(units.size() == 3, "반복 공격 전제조건: 3-3 유닛 3개")
	if units.size() != 3:
		await _abort_fixture()
		return
	var boss: CombatUnit = units[2]
	units[0].cell = Vector2i(2, 5)
	units[1].cell = Vector2i(4, 5)
	boss.cell = Vector2i(3, 5)
	boss.hit_points = 25
	# 회전회오리 피해는 가장 낮아도 5 + 2 = 7이라, 두 번 맞고 화상까지 받아도 남도록 최대 HP를 8씩 올린다.
	for ally: CombatUnit in [units[0], units[1]]:
		ally.armor = {"kind": "armor", "stats": {"max_hit_points": 8}}
	turns = battle.get("turns") as CombatTurns
	ScriptedDice.arrange_turns(turns, units, units)
	var actions: CombatActions = battle.get("actions") as CombatActions
	# 내성 실패·성공 피해가 같은 반복 광역에서 발생하는 통제된 재현이다.
	# 회전회오리 두 번. 대상마다 민첩 내성(#528) → 피해: 첫 번째는 둘 다 실패, 두 번째는 궁수만 눈 15로 성공.
	# 회전마다 두 명의 내성을 함께 굴린 뒤 피해를 굴린다(#1224). 전사 민첩 d8은 DC 13에 닿지 못한다. 과부하 고철로봇의 턴 시작 화상(#464)이 전사의 다음 턴 시작에 d4 하나를 굴린다.
	actions.dice = ScriptedDice.new([1, 1, 1, 1, 8, 12, 1, 1, 4], [8, 12, 12, 12, 8, 12, 12, 12, 4])
	for unit: CombatUnit in units:
		if unit.is_ally:
			unit.reaction_left = 0
	actions.logged.connect(func(message: String) -> void: messages.append(message))
	battle.call("_update_turn_ui")
	if not _fixture_ready(units):
		await _abort_fixture()
		return
	print("[FEEDBACK_FIXTURE] 통제된 재현: HP25·배치·주사위 고정, 아군 반응0")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			observer = CaptureObserver.new()
			battle.add_child(observer)
			_check(observer.start(battle, argument.trim_prefix("--capture-dir=")) == OK,
				"독립 캡처 관찰 Node 시작")
	_monitor()
	await create_timer(0.2).timeout
	if manual:
		print("[FEEDBACK_CHECK] READY: 통제된 반복 공격 재현. 아군 두 명의 턴 종료를 누르세요.")
		_check(await _wait_for(func() -> bool:
			return turns.current_unit != null and not turns.current_unit.is_ally, 120.0),
			"직접 입력으로 적 차례 진입")
	else:
		var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
		hud.end_turn_requested.emit()
		hud.end_turn_requested.emit()
	_check(await _wait_for(func() -> bool:
		return (turns.round_number == 2 and turns.current_unit.is_ally
			and not battle.get("_enemy_turn_running")), 10.0), "실제 적 AI 종료와 아군 차례 복귀")
	# 마지막 팝업이 사라지는 구간까지 검사한다.
	await create_timer(1.0).timeout
	_check(popup_samples > 0, "반복 공격에서 실제 팝업을 관찰함")
	_check(collisions.is_empty(), "반복 공격 팝업 겹침 없음: %s" % str(collisions))
	_check(not popup_styles.has("치명타!"), "능력치 판정은 치명타 팝업을 생성하지 않음")
	_check(not popup_styles.has("빗나감") and not popup_styles.has("자동 실패"),
		"내성굴림 광역은 빗나감 없이 피해 팝업만: %s" % str(popup_styles.keys()))
	_check(popup_styles.keys().all(func(text: String) -> bool:
		return not text.begins_with("공격 ") and not text.begins_with("-")),
		"공격자 판정 합계 팝업과 피해 부호 없음: %s" % str(popup_styles.keys()))
	_check(messages.filter(func(line: String) -> bool: return "회전회오리:" in line).size() == 2,
		"과부하 중 회전 공격 두 번 유지")
	_check(units[0].hit_points == 1 and units[1].hit_points == 7 and boss.hit_points == 23
		and messages.any(func(line: String) -> bool: return "(내성 성공으로 절반 · " in line),
		"내성 실패 피해·내성 성공 절반 피해와 과부하 자해 유지")
	_check(_popups().is_empty(), "마지막 피드백 이후 팝업 제거")
	for ally: CombatUnit in [units[0], units[1]]:
		ally.armor = {}
	actions.dice = ScriptedDice.new([], []).then_seeded()
	await _test_stunned_target_feedback()
	await _test_phalanx_popup()
	await _test_crowded_feedback()
	await _test_hit_effects()
	await _test_skill_effects()
	await _test_status_effects()
	await _test_status_flash()
	await _test_icon_popups()
	await _test_popup_looks()
	await _test_down_effect()
	await _test_reaction_icons()
	await _test_last_kill_slowmo()
	await _test_boss_intro()
	await _test_prop_impacted_presentation()
	monitoring = false
	if observer != null:
		_check(observer.last_error == OK and observer.frame_count > 0, "원본 프레임 저장")
		observer.stop()
	var problems: Array[String] = ScriptedDice.finish()
	_check(collisions.is_empty(), "끝까지 팝업 겹침 없음: %s" % str(collisions))
	_check(problems.is_empty(), "준비한 주사위 모두 소비: %s" % str(problems))
	finished = true
	print("Combat feedback: %d checks, %d failures; samples=%d; collisions=%s" % [
		checks, failures, popup_samples, str(collisions)])
	if manual and failures == 0:
		print("[FEEDBACK_CHECK] PASS")
		return
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _fixture_ready(units: Array[CombatUnit]) -> bool:
	var previous_failures: int = failures
	var boss: CombatUnit = units[2]
	var grid: CombatGrid = (battle.get("actions") as CombatActions).grid
	for unit: CombatUnit in units:
		_check(grid.is_floor(unit.cell) and not grid.is_blocked(unit.cell) and grid.unit_at(unit.cell) == unit,
			"반복 공격 전제조건: 장애물·다른 유닛과 겹치지 않는 바닥")
	_check(units[0].is_ally and units[0].kind == CombatUnit.Kind.WARRIOR
		and units[1].is_ally and units[1].kind == CombatUnit.Kind.ARCHER
		and not boss.is_ally and boss.kind == CombatUnit.Kind.SCRAP_ROBOT_3000,
		"반복 공격 전제조건: 전사·궁수·고철로봇 3000")
	var portraits: Dictionary = battle.get_node("UI/TurnHud").get("_portraits")
	_check(portraits.size() == 3 and portraits.has(units[0]) and portraits.has(units[1])
		and portraits.has(boss), "반복 공격 전제조건: 실제 유닛의 초상 3개")
	_check(boss.hit_points == 25 and boss.overloaded and boss.action_left == 1,
		"반복 공격 전제조건: HP25 과부하, 행동2는 보스 턴 시작에 받음")
	for ally: CombatUnit in [units[0], units[1]]:
		_check(CombatGrid.distance(ally.cell, boss.cell) == 1
			and ally.hit_points == ally.get_max_hit_points()
			and ally.movement_left == ally.get_movement()
			and ally.action_left == 1 and ally.bonus_action_left == 1 and ally.reaction_left == 0,
			"반복 공격 전제조건: 인접 아군의 정상 HP·턴 자원과 반응0")
	return failures == previous_failures


func _abort_fixture() -> void:
	finished = true
	monitoring = false
	current_scene.queue_free()
	await process_frame
	quit(1)


## 기절 상태 글자가 떠 있는 대상의 피해 팝업. 충격 화살(#528에서 삭제) 대신 기절을 직접 건다.
func _test_stunned_target_feedback() -> void:
	(battle.get("progress") as CombatActProgress).stage_index = 1
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	var archer: CombatUnit = units[1]
	var target: CombatUnit = units[2]
	units[0].cell = Vector2i(0, 9)
	archer.cell = Vector2i(2, 4)
	target.cell = Vector2i(5, 4)
	target.reaction_left = 0
	ScriptedDice.arrange_turns(turns, units, [archer, units[0], target])
	var actions: CombatActions = battle.get("actions") as CombatActions
	_check(actions.apply_status(archer, target, "stun"), "공격 전 기절 적용")
	# 기절한 대상은 유리라 명중굴림을 두 번 굴린다.
	actions.dice = ScriptedDice.new([15, 15, 2], ScriptedDice.attack_sides(archer, 2) + ScriptedDice.damage_sides(archer))
	battle.call("_update_turn_ui")
	_check(await actions.attack(archer, target), "기절한 대상에게 실제 기본 공격")
	_check(target.is_stunned and target.hit_points == 6, "기절 유지와 피해 6")
	await create_timer(1.0).timeout
	_check(collisions.is_empty(), "피해 팝업·기절 상태 표시 겹침 없음: %s" % str(collisions))
	_check(_popups().is_empty(), "피해 팝업 제거")


## #1024: 팔랑크스가 꺼져 있다가 켜지는 순간 전사와 그 아군 머리 위에 방패 아이콘과 `+1`이 한 번 뜬다.
## 켜져 있는 동안은 다시 띄우지 않고, 떨어졌다 다시 붙거나 전사의 기절이 풀리면 다시 띄운다.
func _test_phalanx_popup() -> void:
	(battle.get("progress") as CombatActProgress).stage_index = 1
	battle.call("_start_stage", true)
	var units: Array[CombatUnit] = battle.get("units")
	var warrior: CombatUnit = units[0]
	var archer: CombatUnit = units[1]
	var enemy: CombatUnit = units[2]
	var actions: CombatActions = battle.get("actions") as CombatActions
	var grid: CombatGrid = actions.grid
	_check(warrior.kind == CombatUnit.Kind.WARRIOR and archer.is_ally and not enemy.is_ally,
		"팔랑크스 팝업 전제조건: 아군 전사·궁수와 적")
	warrior.cell = Vector2i(2, 4)
	enemy.cell = Vector2i(0, 9)
	var far: Vector2i = Vector2i(5, 4)
	var near: Vector2i = Vector2i(-1, -1)
	for offset: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var cell: Vector2i = warrior.cell + offset
		if (grid.is_floor(cell) and not grid.is_blocked(cell) and grid.unit_at(cell) == null
				and grid.are_bordering(warrior.cell, cell)):
			near = cell
			break
	_check(near != Vector2i(-1, -1), "팔랑크스 팝업 전제조건: 전사 옆 빈 바닥")
	_check(grid.is_floor(warrior.cell) and not grid.is_blocked(warrior.cell), "팔랑크스 팝업 전제조건: 전사 칸은 바닥")
	_check(grid.is_floor(far) and not grid.is_blocked(far) and grid.unit_at(far) in [null, archer]
		and not grid.are_bordering(warrior.cell, far), "팔랑크스 팝업 전제조건: 먼 칸은 전사와 떨어진 빈 바닥")
	# 아군 선공으로 고정한다. 적이 먼저면 적 AI가 움직여 배치와 팝업이 달라진다.
	ScriptedDice.arrange_turns(battle.get("turns"), units, [warrior, archer])
	# 시작 전에 붙어 선 전사와 궁수는 이미 켜진 상태라 전투를 시작해도 팝업이 없다.
	# 시작 전 화면 갱신 없이 바로 시작해 start_battle의 기록만으로 막는지 본다.
	archer.cell = near
	battle.call("start_battle")
	_check(grid.phalanx_bonus(warrior) == 3 and _phalanx_popups().is_empty(), "처음부터 붙어 선 전사·아군은 시작할 때 팝업 없음")
	archer.cell = far
	battle.call("_update_turn_ui")
	_check(grid.phalanx_bonus(warrior) == 0 and _phalanx_popups().is_empty(), "떨어지면 꺼지고 팝업 없음")
	archer.cell = near
	battle.call("_update_turn_ui")
	_check(_phalanx_popups_on([warrior, archer]), "아군이 붙어 켜지는 순간 전사와 아군에 한 번씩: %s" % str(_phalanx_texts()))
	battle.call("_update_turn_ui")
	_check(_phalanx_popups().size() == 2, "켜져 있는 동안 갱신해도 다시 띄우지 않음")
	await create_timer(1.0).timeout
	battle.call("_update_turn_ui")
	_check(_phalanx_popups().is_empty(), "팝업이 사라진 뒤에도 켜진 동안은 다시 띄우지 않음")
	archer.cell = far
	battle.call("_update_turn_ui")
	archer.cell = near
	battle.call("_update_turn_ui")
	_check(_phalanx_popups_on([warrior, archer]), "떨어졌다 다시 붙으면 다시 띄움")
	await create_timer(1.0).timeout
	_check(actions.apply_status(enemy, warrior, "stun"), "적이 전사를 기절시킴")
	battle.call("_update_turn_ui")
	_check(grid.phalanx_bonus(archer) == 0 and _phalanx_popups().is_empty(), "전사가 기절하면 꺼지고 팝업 없음")
	actions.status_clock.on_turn_started(enemy)
	battle.call("_update_turn_ui")
	_check(not warrior.is_stunned and _phalanx_popups_on([warrior, archer]), "기절이 풀려 다시 켜지면 다시 띄움")
	await create_timer(1.0).timeout
	# 이어하기 복원: 붙은 상태를 저장하고 떨어뜨린 뒤 복원하면, 복원은 새 전투 배치라 팝업 없이 기준만 다시 잡는다.
	var state: Dictionary = battle.call("combat_state")
	archer.cell = far
	battle.call("_update_turn_ui")
	_check(bool(battle.call("restore_combat", state)), "붙은 상태로 전투 복원")
	var restored: Array[CombatUnit] = battle.get("units")
	_check(grid.phalanx_bonus(restored[0]) == 3 and _phalanx_popups().is_empty(), "복원 직후 이미 켜진 팔랑크스 팝업 없음")
	restored[1].cell = far
	battle.call("_update_turn_ui")
	restored[1].cell = near
	battle.call("_update_turn_ui")
	_check(_phalanx_popups_on([restored[0], restored[1]]), "복원 뒤 떨어졌다 다시 붙으면 띄움: %s" % str(_phalanx_texts()))
	await create_timer(1.0).timeout
	_check(collisions.is_empty(), "팔랑크스 팝업 겹침 없음: %s" % str(collisions))


func _phalanx_popups() -> Array[CombatPopup]:
	var popups: Array[CombatPopup] = []
	for popup: CombatPopup in _popups():
		if popup.get_meta("feedback_icon", "") == "phalanx":
			popups.append(popup)
	return popups


func _phalanx_texts() -> Array[String]:
	var texts: Array[String] = []
	for popup: CombatPopup in _phalanx_popups():
		texts.append("%s@%d" % [popup.text, int(popup.get_meta("feedback_unit"))])
	return texts


## 주어진 유닛마다 방패 아이콘과 `+3` 팝업이 정확히 하나씩 있고 다른 유닛에는 없다.
func _phalanx_popups_on(expected: Array[CombatUnit]) -> bool:
	var popups: Array[CombatPopup] = _phalanx_popups()
	if popups.size() != expected.size():
		return false
	for unit: CombatUnit in expected:
		var mine: int = popups.filter(func(popup: CombatPopup) -> bool:
			return int(popup.get_meta("feedback_unit")) == unit.get_instance_id() and popup.text == "+3").size()
		if mine != 1:
			return false
	return true


## #260: 3-1에서 궁수를 여섯 유닛이 둘러싼 밀집 배치. 새끼 거미의 연속 피해 팝업이 대상 가까이에 순서대로 쌓여야 한다.
func _test_crowded_feedback() -> void:
	battle.set_process(false)  # 적 AI 대신 정해진 공격 한 번만 실행한다.
	battle.call("start_battle")
	(battle.get("progress") as CombatActProgress).stage_index = 6
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	_check(units.size() == 11, "밀집 팝업 전제조건: 3-1 유닛 11개(아군 2, 새끼 거미 6, 엄마 거미 1, 독안개 거미 2)")
	if units.size() != 11:
		return
	var archer: CombatUnit = units[1]
	var attacker: CombatUnit = units[2]
	# 위쪽 HUD와 떨어진 자리라 같은 대상의 팝업을 위로 쌓을 공간이 있다.
	var cells: Array[Vector2i] = [Vector2i(8, 9), Vector2i(9, 8), Vector2i(9, 7), Vector2i(10, 8), Vector2i(8, 8),
		Vector2i(9, 9), Vector2i(10, 7)]
	for index: int in range(cells.size()):
		units[index].cell = cells[index]
		units[index].reaction_left = 0
	# 7명 밀집 배치만 보는 검사라 나머지 새끼 거미·독안개 거미는 멀리 비켜 둔다(#702로 3-1이 11유닛이 됨).
	var far_cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	for index: int in range(cells.size(), units.size()):
		units[index].cell = far_cells[index - cells.size()]
		units[index].reaction_left = 0
	ScriptedDice.arrange_turns(turns, units, [attacker])
	# 턴을 맞추면 반응이 다시 찬다. 대각선 칸이 비어 있어 반사신경을 묻지 않게 끈다.
	archer.reaction_left = 0
	var actions: CombatActions = battle.get("actions") as CombatActions
	# 힘 d4의 가장 높은 눈 3 + 3은 궁수 AC 10에 닿지 않아 방어 가산 -4로 AC 6을 만든다.
	archer.armor = {"kind": "armor", "stats": {"defense_bonus": -4}}
	# 새끼 거미 힘 3+3은 궁수 AC 6과 같아 두 번 모두 명중하고, 피해 힘 d4의 1 + 1 = 2다.
	var sides: Array[int] = ScriptedDice.attack_sides(attacker) + ScriptedDice.damage_sides(attacker)
	actions.dice = ScriptedDice.new([4, 1, 4, 1], sides + sides)
	battle.call("_update_turn_ui")
	_check(turns.current_unit == attacker and attacker.kind == CombatUnit.Kind.SPIDERLING
		and archer.kind == CombatUnit.Kind.ARCHER, "밀집 팝업 전제조건: 새끼 거미 차례, 궁수 대상")
	# 2배 화면(#1119)에서도 위쪽 HUD와 떨어지게 화면을 위로 옮겨 유닛을 아래에 둔다.
	(battle.get("camera") as CombatCamera).pan(Vector2(0, -60))
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var placed: Array[Dictionary] = []
	var recorded: Array[int] = []
	var record: Callable = func(unit: CombatUnit, text: String) -> void:
		for child: CombatPopup in presentation.feedback_popups():
			if (child.text == text and child.get_meta("feedback_unit", 0) == unit.get_instance_id()
				and child.get_instance_id() not in recorded):
				recorded.append(child.get_instance_id())
				var canvas: Transform2D = presentation.get_global_transform_with_canvas()
				var scale: float = absf(canvas.get_scale().x)
				placed.append({"unit": unit, "text": text, "rect": canvas * child.get_rect(),
					"origin": canvas * (unit.position + Vector2(-16, unit.floor_offset_y + unit.get_status_label_y() - 5)),
					"padding": 2.0 * scale, "near": 40.0 * scale})
	actions.feedback.connect(record)
	_check(await actions.attack(attacker, archer), "밀집 배치에서 새끼 거미 공격 실행")
	attacker.refill_turn_resources()
	# 때린 자세를 다 거둔 뒤 다시 때리면 첫 팝업이 사라진 뒤라, 자세를 바로 푼다.
	presentation.call("_drop_pose", attacker)
	_check(await actions.attack(attacker, archer), "첫 팝업이 남아 있을 때 같은 대상 연속 공격")
	actions.feedback.disconnect(record)
	var texts: Array = placed.map(func(entry: Dictionary) -> String: return entry["text"])
	_check(texts == ["2", "2"], "밀집 배치의 연속 피해 팝업: %s" % str(texts))
	# 기준 자리: 대상 상태 줄 기준점. 같은 대상의 이전 팝업이 있으면 그 팝업 바로 위가 더 위쪽일 때 그 자리.
	var latest: Dictionary = {}
	for entry: Dictionary in placed:
		var rect: Rect2 = entry["rect"]
		var slot: Vector2 = entry["origin"]
		if latest.has(entry["unit"]):
			var previous: Rect2 = latest[entry["unit"]]
			_check(rect.end.y < previous.position.y, "같은 대상의 다음 팝업은 이전 팝업 위: %s %s / %s" % [
				entry["text"], rect, previous])
			slot.y = minf(slot.y, previous.position.y - 3.0 * entry["padding"] - rect.size.y)
		_check(rect.position.distance_to(slot) <= entry["near"], "밀집 배치 팝업은 기준 자리에서 %.0fpx 안: %s %s / 기준 %s" % [
			entry["near"], entry["text"], rect, slot])
		latest[entry["unit"]] = rect
	await create_timer(1.0).timeout
	_check(collisions.is_empty(), "밀집 배치 팝업 겹침·화면 밖·HUD 침범 없음: %s" % str(collisions))
	_check(_popups().is_empty(), "밀집 배치 팝업 제거")
	archer.armor = {}


## 명중 섬광·히트스톱·빗나감 잔상(#559). actions.struck 신호를 보내 전투 장면의 연결을 본다.
func _test_hit_effects() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var effects: Node = battle.get_node_or_null("HitEffects")
	_check(effects != null, "전투 장면에 HitEffects 노드가 있다")
	if effects == null:
		return
	var attacker: CombatUnit = units[0]
	var target: CombatUnit = units[1]
	var home: Vector2 = target.position
	var shader: Material = load("res://scenes/combat/art/pixel_art.tres")
	actions.struck.emit(attacker, target, target.cell, true)
	await process_frame
	var flash: AnimatedSprite2D
	for child: Node in effects.get_children():
		if child is AnimatedSprite2D:
			flash = child
	_check(flash != null and flash.material == shader and absf(flash.scale.x - 0.5) < 0.001,
		"명중하면 pixel_art 재질의 0.5배 섬광이 생긴다")
	_check_effect_fps(flash, "타격 섬광 속도는 전체 속도 계수를 따른다(#811)")
	_check(flash != null and flash.get_node_or_null("Glow") is AnimatedSprite2D, "타격 섬광은 가산 빛 층을 함께 띄운다(#967)")
	var paused_seen: bool = false
	var recoil_seen: float = 0.0
	var deadline: int = Time.get_ticks_msec() + 2000
	while effects.get_child_count() > 0 and Time.get_ticks_msec() < deadline:
		paused_seen = paused_seen or target.get_node("Sprite").speed_scale == 0.0
		recoil_seen = maxf(recoil_seen, absf(target.recoil_offset.x))
		await process_frame
	var hit_settled: bool = await _wait_for(func() -> bool:
		return (effects.get_child_count() == 0 and target.recoil_offset == Vector2.ZERO
			and target.get_node("Sprite").speed_scale == 1.0), CombatPresentation.duration(0.4) + 0.5)
	_check(paused_seen and recoil_seen > 1.0 and recoil_seen <= 2.001,
		"히트스톱 동안 대상 그림이 멈추고 2 논리px 안으로 밀린다")
	_check(hit_settled and target.position == home,
		"끝나면 섬광이 사라지고 밀림·멈춤이 풀리며 위치는 그대로다")
	var miss_started: int = Time.get_ticks_msec()
	actions.struck.emit(attacker, target, target.cell, false)
	await process_frame
	var afterimage: Sprite2D
	for child: Node in effects.get_children():
		if child is Sprite2D:
			afterimage = child
	_check(afterimage != null and afterimage.material == target.art_material() and target.recoil_offset == Vector2.ZERO,
		"빗나가면 대상은 움직이지 않고 잔상 그림이 생긴다")
	var miss_deadline: int = miss_started + int((CombatPresentation.duration(CombatHitEffects.AFTERIMAGE_TIME) + 0.5) * 1000.0)
	while effects.get_child_count() > 0 and Time.get_ticks_msec() < miss_deadline:
		await process_frame
	var miss_msec: int = Time.get_ticks_msec() - miss_started
	_check(effects.get_child_count() == 0 and miss_msec >= int(CombatPresentation.duration(CombatHitEffects.AFTERIMAGE_TIME) * 1000.0 * 0.8),
		"잔상은 전체 속도 계수에 맞춰 느려진 뒤 사라진다(#811): %dms" % miss_msec)
	Engine.time_scale = 4.0
	var started: int = Time.get_ticks_msec()
	actions.struck.emit(attacker, target, target.cell, true)
	await process_frame
	while effects.get_child_count() > 0 and Time.get_ticks_msec() - started < 2000:
		await process_frame
	var fast_msec: int = Time.get_ticks_msec() - started
	Engine.time_scale = 1.0
	_check(fast_msec < 200, "4배속에서는 1배속 섬광 길이보다 짧은 실제 시간에 끝난다: %dms" % fast_msec)
	await create_timer(0.1).timeout
	var turn_actions: int = battle.get("_turn_actions")
	battle.set("_turn_actions", 0)
	battle.set("_replay_actions", 1)
	actions.struck.emit(attacker, target, target.cell, true)
	actions.struck.emit(attacker, target, target.cell, false)
	await process_frame
	_check(effects.get_child_count() == 0 and target.recoil_offset == Vector2.ZERO,
		"이어하기 재실행 중에는 이펙트를 만들지 않는다")
	battle.set("_replay_actions", 0)
	battle.set("_turn_actions", turn_actions)
	var temporary: CombatUnit = CombatUnit.new()
	battle.get_node("Units").add_child(temporary)
	actions.struck.emit(attacker, temporary, temporary.cell, true)
	await process_frame
	temporary.free()
	var temporary_cleared: bool = await _wait_effects_clear(effects)
	_check(temporary_cleared, "이펙트 도중 대상이 해제되어도 정리된다")


## 상태가 걸리면 글자 대신 머리 위 아이콘이 잠깐 빛난다. `+n` 안에 숨은 상태도 `+n`이 빛난다.
func _test_status_flash() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var unit: CombatUnit = units[0]
	unit.clear_unit_effects()
	unit.status_effects.clear()
	unit.fallen = true
	var before: int = _popups().size()
	actions.status_applied.emit(unit, "fallen")
	_check(_popups().size() == before, "상태 부여는 글자 팝업을 띄우지 않는다")
	await process_frame
	await process_frame
	_check(unit.is_status_flashing("fallen") and not unit.is_status_flashing("burn"), "새로 걸린 상태의 아이콘만 빛난다")
	var slot: Dictionary = unit.get_status_layout(unit.get_status_icons())[0]
	var lifted: float = (unit.call("_slot_draw_rect", slot) as Rect2).position.y
	_check(is_equal_approx(lifted, (slot["rect"] as Rect2).position.y - CombatUnit.STATUS_FLASH_LIFT), "빛나는 아이콘은 제자리보다 떠 있다")
	_check(await _wait_for(func() -> bool: return not unit.is_status_flashing("fallen"), CombatPresentation.duration(1.0) + 0.5)
		and (unit.call("_slot_draw_rect", slot) as Rect2) == slot["rect"], "잠시 뒤 빛이 꺼지고 제자리로 내려온다")
	actions.status_applied.emit(unit, "slip")
	_check(not unit.is_status_flashing("slip"), "아이콘이 없는 이름은 빛나지 않는다")
	unit.fallen = false
	unit.queue_redraw()


## 뜻이 분명한 효과는 글자 없이 아이콘과 숫자로 뜬다. 모래갑옷은 돌 조각이 모이고 소환은 먼지가 인다.
func _test_icon_popups() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var effects: Node = battle.get_node("HitEffects")
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var unit: CombatUnit = units[0]
	presentation.clear_feedback()
	await process_frame
	for icon: String in CombatPresentation.POPUP_ICONS + CombatUnit.STATUS_ICON_ORDER:
		_check(CombatPresentation.popup_texture(icon) != null and CombatPresentation.popup_texture(icon).get_size() == Vector2(16, 16),
			"팝업 아이콘 %s는 16×16 그림이 있다" % icon)
	actions.icon_feedback.emit(unit, "stone_armor", "+2")
	await process_frame
	var popup: CombatPopup = _popups()[0] if _popups().size() == 1 else null
	var icon_node: Sprite2D = popup.get_node_or_null("Art/Icon") as Sprite2D if popup != null else null
	_check(popup != null and popup.text == "+2" and icon_node != null
		and icon_node.texture == CombatPresentation.popup_texture("stone_armor") and icon_node.scale == Vector2(0.5, 0.5),
		"모래갑옷 팝업은 모래갑옷 아이콘과 +2다")
	if popup != null and icon_node != null:
		var head: float = unit.position.x
		_check(absf(popup.position.x + popup.size.x / 2.0 - head) <= 1.0, "팝업은 대상 머리 위 가운데에 뜬다")
		_check(icon_node.position.x + 4.0 <= (popup.get_node("Art").get_child(0) as Sprite2D).position.x, "아이콘과 숫자는 겹치지 않는다")
	var stones: Array[Node] = _sprites(effects)
	_check(stones.size() == 1 and "/stone_break/" in stones[0].sprite_frames.get_frame_texture(&"play", 0).resource_path
		and stones[0].get_playing_speed() < 0.0, "모래갑옷은 돌 조각이 몸으로 모이는 효과를 한 번 재생한다")
	_check(await _wait_for(func() -> bool: return effects.get_child_count() == 0, 2.0), "모래갑옷 효과는 끝나면 사라진다")
	presentation.clear_feedback()
	await process_frame
	var item: String = "res://scenes/combat/art/icons/items/potion.png"
	actions.icon_feedback.emit(unit, item, "")
	await process_frame
	popup = _popups()[0] if _popups().size() == 1 else null
	_check(popup != null and popup.text.is_empty() and (popup.get_node("Art/Icon") as Sprite2D).texture.resource_path == item,
		"주운 아이템은 이름 대신 아이템 그림으로 뜬다: %s" % item)
	presentation.clear_feedback()
	await process_frame
	actions.summoned.emit(unit)
	await process_frame
	var dust: Array[Node] = _sprites(effects)
	_check(_popups().is_empty() and dust.size() == 1 and "/land/" in dust[0].sprite_frames.get_frame_texture(&"play", 0).resource_path,
		"소환은 글자 없이 발밑 먼지로 보인다")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 2.0)
	await _test_popup_under_hud(unit)


## 팝업의 종류별 모양과 움직임: 큰 피해만 크고 별빛이 붙는다. 그림은 비워 둔 높이 안에서만 움직이고 0.8초 뒤 사라진다.
func _test_popup_looks() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var unit: CombatUnit = units[0]
	presentation.clear_feedback()
	await process_frame
	var heights: Dictionary[String, float] = {}
	for case: Array in [["9", "", "damage"], ["10", "", "big"], ["3", "poison", "poison"], ["3", "burn", "burn"], ["8", "heal", "heal"],
			["+2", "stone_armor", "plain"], ["빗나감", "", "miss"], ["회피", "", "dodge"], ["저항", "", "resist"], ["낙사", "", "fall"]]:
		var popup: CombatPopup = presentation.show_feedback(unit, case[0], [], case[1])
		_check(popup.text == case[0] and popup.kind == case[2], "%s 팝업의 종류는 %s: %s" % [case[0], case[2], popup.kind])
		_check(not popup.has_node("Art/Fallback") and popup.has_node("Art/Burst") == (case[2] == "big"),
			"%s 팝업은 도트 글자로 그리고 별빛은 큰 피해에만 붙는다" % case[0])
		heights[case[2]] = popup.size.y
		var top: float = 0.0
		var bottom: float = 0.0
		var side: float = 0.0
		for step: int in range(48):
			var art: Node2D = popup.get_node("Art") as Node2D
			top = minf(top, art.position.y)
			bottom = maxf(bottom, art.position.y + popup.size.y * art.scale.y - popup.size.y)
			side = maxf(side, maxf(-popup.art_rect().position.x, popup.art_rect().end.x - popup.size.x))
			popup.call("_process", 1.0 / 60.0)
		_check(top >= -popup.rise - 0.5, "%s 팝업은 비워 둔 높이 안에서만 떠오른다: %.1f" % [case[0], top])
		_check(bottom <= (CombatPopup.FALL_DROP if case[2] == "fall" else 0.5), "%s 팝업은 상태 줄로 내려오지 않는다: %.1f" % [case[0], bottom])
		_check(side <= CombatPopup.PADDING + 0.5, "%s 팝업은 커지거나 비켜나도 비워 둔 여백을 넘지 않는다: %.1f" % [case[0], side])
		_check(popup.is_queued_for_deletion() or popup.modulate.a < 0.1, "%s 팝업은 0.8초에 사라진다" % case[0])
		presentation.clear_feedback()
		await process_frame
	await _test_popups_apart(presentation, units)
	_check(heights["big"] > heights["damage"] and heights["damage"] > heights["poison"],
		"큰 피해 > 피해 > 지속 피해 순서로 크다: %s" % str(heights))
	# 자리가 좁아 떠오르지 못하는 팝업은 커지지도 않는다.
	var tight: CombatPopup = CombatPopup.new()
	tight.rise = 0.0
	root.add_child(tight)
	tight.setup("12", "big")
	tight.pose()
	_check(is_equal_approx((tight.get_node("Art") as Node2D).scale.y, 1.0), "떠오를 자리가 없으면 제자리에서 제 크기로 보인다")
	tight.free()
	# 빗나감은 공격자 반대쪽으로 비켜난다.
	for direction: float in [1.0, -1.0]:
		var attacker: CombatUnit = units[1]
		var saved: Vector2 = attacker.position
		attacker.position = unit.position - Vector2(40.0 * direction, 0)
		actions.struck.emit(attacker, unit, unit.cell, false)
		actions.feedback.emit(unit, "빗나감")
		var missed: CombatPopup = _popups()[0]
		var start: float = (missed.get_node("Art") as Node2D).position.x
		missed.call("_process", 0.3)
		_check(((missed.get_node("Art") as Node2D).position.x - start) * direction > 1.0, "빗나감은 잔상과 같은 쪽으로 비켜난다: %.0f, %s, %.1f" % [direction, missed.text, missed.side])
		attacker.position = saved
		presentation.clear_feedback()
		await process_frame
	# 지금 언어들의 낱말은 모두 도트 글자표로 그릴 수 있다.
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for word: String in ["빗나감", "회피", "저항", "낙사"]:
			var shown: CombatPopup = presentation.show_feedback(unit, tr(word))
			_check(CombatPopup.sheet_of(shown.kind) == "letters" and not shown.has_node("Art/Fallback"),
				"%s의 %s은(는) 도트 글자로 뜬다: %s" % [locale, word, shown.text])
			presentation.clear_feedback()
			await process_frame
	TranslationServer.set_locale("ko")
	# 글자표에 없는 문구는 게임 글꼴로 보인다.
	var other: CombatPopup = presentation.show_feedback(unit, "새 문구")
	var label: Label = other.get_node_or_null("Art/Fallback") as Label
	_check(label != null and label.text == "새 문구" and label.get_theme_font("font") == CombatPopup.FALLBACK_FONT, "글자표에 없는 문구는 게임 글꼴로 뜬다")
	presentation.clear_feedback()
	await _wait_for(func() -> bool: return battle.get_node("HitEffects").get_child_count() == 0, 2.0)


## 같은 순간 뜬 팝업 둘은 찍히고 튀고 사라지는 내내 겹치지 않는다: 바로 옆 유닛 둘, 그리고 한 유닛에 이어 뜬 둘.
func _test_popups_apart(presentation: CombatPresentation, units: Array[CombatUnit]) -> void:
	var saved: Vector2 = units[1].position
	for distance: float in [16.0, 20.0, 24.0, 32.0]:
		units[1].position = units[0].position + Vector2(distance, 0)
		await _check_apart(presentation, [[units[0], "12", ""], [units[1], "14", ""]], "옆 유닛 %.0f" % distance)
		await _check_apart(presentation, [[units[0], "+2", "stone_armor"], [units[1], "9", ""]], "옆 유닛 %.0f 아이콘" % distance)
	units[1].position = saved
	for pair: Array in [["12", "", "12", ""], ["5", "", "낙사", ""], ["8", "heal", "5", ""], ["8", "heal", "낙사", ""], ["12", "", "3", "burn"]]:
		await _check_apart(presentation, [[units[0], pair[0], pair[1]], [units[0], pair[2], pair[3]]], "한 유닛 %s" % str(pair))
	# 위쪽이 막혀 위로 쌓지 못하고 옆이나 아래의 빈자리를 찾을 때도 같다.
	var head: Vector2 = units[0].get_global_transform_with_canvas() * Vector2(0, units[0].floor_offset_y + units[0].get_status_label_y())
	var scale: float = presentation.get_global_transform_with_canvas().get_scale().y
	for room: int in range(34, 58, 2):
		var panel: Array[Rect2] = [Rect2(0, 0, root.get_visible_rect().size.x, head.y - room * scale)]
		for pair: Array in [["5", "", "3", "burn"], ["8", "heal", "12", ""], ["12", "", "5", ""]]:
			await _check_apart(presentation, [[units[0], pair[0], pair[1]], [units[0], pair[2], pair[3]]], "위가 %d만 빈 한 유닛 %s" % [room, str(pair)], panel)


func _check_apart(presentation: CombatPresentation, cases: Array, message: String, obstacles: Array[Rect2] = []) -> void:
	var popups: Array[CombatPopup] = []
	for case: Array in cases:
		popups.append(presentation.show_feedback(case[0], case[1], obstacles, case[2]))
	var worst: float = 0.0
	for step: int in range(47):
		var shared: Rect2 = _drawn_rect(popups[0]).intersection(_drawn_rect(popups[1]))
		worst = maxf(worst, minf(shared.size.x, shared.size.y))
		for popup: CombatPopup in popups:
			popup.call("_process", 1.0 / 60.0)
	_check(worst <= 0.01, "팝업 그림끼리 겹치지 않는다: %s, %.1f" % [message, worst])
	presentation.clear_feedback()
	await process_frame


## 머리 위가 막혀도 몸을 덮지 않는다: 조금 막히면 덜 떠오르고, 다 막히면 머리 바로 옆에 뜬다. 막는 창을 머리 위에서 조금씩 내려 본다.
func _test_popup_under_hud(unit: CombatUnit) -> void:
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	unit.clear_unit_effects()
	unit.status_effects.clear()
	_check(unit.get_status_icons().is_empty(), "HUD 아래 팝업 전제조건: 상태 없음")
	var floor_offset: float = unit.floor_offset_y
	var scale: float = presentation.get_global_transform_with_canvas().get_scale().y
	for icon: String in ["", "phalanx"]:
		# 마지막은 높은 칸에 선 만큼의 높이다.
		for height: float in [0.0, -8.0]:
			unit.floor_offset_y = floor_offset + height
			var head: Vector2 = unit.get_global_transform_with_canvas() * Vector2(0, unit.floor_offset_y + unit.get_status_label_y())
			for room: float in [40.0, 24.0, 18.0, 14.0, 10.0, 4.0, 0.0, -8.0]:
				var panel: Rect2 = Rect2(0, 0, root.get_visible_rect().size.x, head.y - room * scale)
				var popup: CombatPopup = presentation.show_feedback(unit, "5", [panel], icon)
				var rect: Rect2 = popup.get_global_transform_with_canvas() * Rect2(Vector2(0, -popup.rise), popup.size + Vector2(0, popup.rise))
				var message: String = "%s 높이 %.0f, 위가 %.0f 빔: %s" % [icon, height, room, rect]
				_check(not rect.intersects(panel), "팝업은 HUD를 피한다: " + message)
				_check(_covered_units(popup).is_empty(), "팝업은 유닛을 덮지 않는다: " + message)
				var aside: float = absf(rect.get_center().x - head.x) / scale
				if room >= 14.0:
					_check(aside <= 1.0 and (room >= 18.0) == is_equal_approx(popup.rise, CombatPresentation.FEEDBACK_RISE),
						"자리가 좁으면 옆으로 밀지 않고 덜 떠오른다: %.1f, %s" % [popup.rise, message])
				_check(aside <= 30.0 and rect.end.y >= head.y - 30.0 * scale and rect.position.y <= head.y + 40.0 * scale, "팝업은 머리 가까이에 뜬다: " + message)
				presentation.clear_feedback()
				await process_frame
	unit.floor_offset_y = floor_offset
	await _test_popup_spares_units(presentation)
	await _test_popup_makes_room(presentation, unit)
	await _test_popup_spares_movers(presentation)
	await _test_popup_clears_shake(presentation, unit)


## 유닛들이 여러 모양으로 붙어 서고, 여러 번 맞고, 화면 끝에 서도 팝업은 떠오르는 내내 살아 있는 유닛의 그림을 덮지 않고 맞은 유닛 가까이에 뜬다.
func _test_popup_spares_units(presentation: CombatPresentation) -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var callbacks: CombatPresentation.HostCallbacks = presentation.get("_callbacks")
	var camera_shift: Callable = callbacks.camera_shift
	callbacks.camera_shift = Callable()
	var camera: CombatCamera = battle.get("camera") as CombatCamera
	var saved: Array[Vector2i] = []
	var hit_points: Array[int] = []
	for unit: CombatUnit in units:
		saved.append(unit.cell)
		hit_points.append(unit.hit_points)
		unit.hit_points = unit.get_max_hit_points()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1231
	var covered: Array[String] = []
	var distant: Array[String] = []
	var gaps: Array[float] = []
	for trial: int in range(60):
		var cells: Array[Vector2i] = []
		for x: int in range(3, 7):
			for y: int in range(4, 8):
				cells.append(Vector2i(x, y))
		for unit: CombatUnit in units:
			_place(unit, cells.pop_at(random.randi_range(0, cells.size() - 1)))
		var target: CombatUnit = units[trial % units.size()]
		# 화면의 가운데와 네 끝. HUD가 머리 위에 걸리는 자리도 있다.
		var spot: Vector2 = root.get_visible_rect().size * Vector2([0.5, 0.06, 0.94, 0.3, 0.7][trial % 5], [0.5, 0.4, 0.6, 0.2, 0.3][trial % 5])
		camera.pan(_head_point(target) - spot)
		await process_frame
		var popups: Array[CombatPopup] = []
		var obstacles: Array[Rect2] = presentation.call("_feedback_obstacles")
		for text: String in ["12", "5"]:
			popups.append(presentation.show_feedback(target, text, obstacles))
		var head: Vector2 = _head_point(target)
		if root.get_visible_rect().has_point(head) and not obstacles.any(func(rect: Rect2) -> bool: return rect.grow(20.0).has_point(head)):
			var scale: float = presentation.get_global_transform_with_canvas().get_scale().y
			var shown: Rect2 = popups[0].get_global_transform_with_canvas() * Rect2(Vector2.ZERO, popups[0].size)
			# 열한 유닛이 열여섯 칸에 붙어 서고 위에 HUD까지 있는 자리가 가장 멀다(약 52).
			if shown.get_center().distance_to(head) > 56.0 * scale:
				distant.append("%d: %s, 머리 %s" % [trial, shown, head])
			# 옆에 뜰 때도 맞은 유닛에 붙는다.
			gaps.append(_gap_to_unit(target, popups[0].get_rect()))
		for popup: CombatPopup in popups:
			for step: int in range(48):
				if not _covered_units(popup).is_empty():
					covered.append("%d %s %d" % [trial, popup.text, step])
					break
				popup.call("_process", 1.0 / 60.0)
		presentation.clear_feedback()
	_check(covered.is_empty(), "팝업은 떠오르는 내내 유닛을 덮지 않는다: %s" % str(covered))
	_check(distant.is_empty(), "보이는 유닛의 팝업은 머리 가까이에 뜬다: %s" % str(distant))
	gaps.sort()
	print("[POPUP_GAP] 맞은 유닛과의 틈(맵 px): 가운데값 %.1f, 90%% %.1f, 가장 큼 %.1f, %d개" % [gaps[gaps.size() / 2], gaps[gaps.size() * 9 / 10], gaps[-1], gaps.size()])
	_check(gaps[gaps.size() / 2] <= 10.0 and gaps[gaps.size() * 9 / 10] <= 24.0, "빽빽이 붙어 서도 맞은 유닛에서 멀리 떨어지지 않는다: %s" % str(gaps))
	for index: int in range(units.size()):
		_place(units[index], saved[index])
		units[index].hit_points = hit_points[index]
	callbacks.camera_shift = camera_shift
	camera.reset()
	await process_frame


## 상태가 없으면 HP 바 바로 위에 뜨고, 같은 공격으로 상태가 걸리면 새 아이콘에 자리를 내준다.
func _test_popup_makes_room(presentation: CombatPresentation, unit: CombatUnit) -> void:
	var popup: CombatPopup = presentation.show_feedback(unit, "5")
	var bar: Rect2 = Rect2(unit.overhead_rect().position + unit.position, unit.overhead_rect().size)
	_check(popup.get_rect().end.y <= bar.position.y and popup.get_rect().end.y >= bar.position.y - 4.0, "상태가 없으면 HP 바 바로 위에 뜬다: %s, %s" % [popup.get_rect(), bar])
	unit.fallen = true
	await process_frame
	await process_frame
	bar = Rect2(unit.overhead_rect().position + unit.position, unit.overhead_rect().size)
	_check(not popup.get_rect().intersects(bar), "새로 걸린 상태 아이콘을 덮지 않게 비킨다: %s, %s" % [popup.get_rect(), bar])
	unit.fallen = false
	presentation.clear_feedback()
	await process_frame
	# 뜨는 순간 머리 위를 막던 창이 같은 프레임에 걷히면 머리 위로 간다.
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var note: Control = hud.note_tag
	var spot: Vector2 = _head_point(unit)
	var held: Array = [note.visible, note.position, note.size]
	note.show()
	note.global_position = spot - Vector2(80, 88)
	note.size = Vector2(160, 88)
	popup = presentation.show_feedback(unit, "12", presentation.call("_feedback_obstacles"))
	var aside: float = absf(popup.get_rect().get_center().x - unit.position.x)
	note.hide()
	await process_frame
	await process_frame
	_check(aside > 3.0 and is_instance_valid(popup) and absf(popup.get_rect().get_center().x - unit.position.x) <= 1.0,
		"막던 창이 바로 걷히면 숫자는 머리 위에 뜬다: 옆으로 %.1f → %s" % [aside, popup.get_rect()])
	note.visible = held[0]
	note.position = held[1]
	note.size = held[2]
	presentation.clear_feedback()
	await process_frame
	# 쌓인 팝업은 순서를 지킨 채 함께 올라간다.
	var stack: Array[CombatPopup] = [presentation.show_feedback(unit, "5"), presentation.show_feedback(unit, "3")]
	unit.fallen = true
	await process_frame
	await process_frame
	bar = Rect2(unit.overhead_rect().position + unit.position, unit.overhead_rect().size)
	_check(stack.all(func(shown: CombatPopup) -> bool: return not shown.get_rect().intersects(bar)) and stack[1].get_rect().end.y <= stack[0].position.y,
		"상태가 걸려도 쌓인 순서와 간격을 지킨다: %s, %s, %s" % [stack[0].get_rect(), stack[1].get_rect(), bar])
	presentation.clear_feedback()
	await process_frame
	# 상태가 이미 있는 유닛이 지나갈 때는 남의 팝업이 튀지 않는다.
	var other: CombatUnit = (battle.get("units") as Array[CombatUnit])[1]
	popup = presentation.show_feedback(other, "7")
	var before: Vector2 = popup.position
	var place: Vector2 = unit.position
	unit.is_moving = true
	for step: int in range(12):
		unit.position = other.position + Vector2(-30.0 + step * 5.0, -30.0)
		await process_frame
	_check(not is_instance_valid(popup) or popup.position.distance_to(before) <= 14.0, "지나가는 유닛의 상태 아이콘 때문에 팝업이 멀리 튀지 않는다")
	unit.is_moving = false
	unit.position = place
	unit.fallen = false
	presentation.clear_feedback()
	await process_frame


## 팝업이 뜬 뒤에 유닛이 밀리거나, 뛰어 피하거나, 휘둘러도 그림을 덮지 않는다.
func _test_popup_spares_movers(presentation: CombatPresentation) -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var saved: Array[Vector2i] = []
	for unit: CombatUnit in units:
		saved.append(unit.cell)
	var mover: CombatUnit = units[0]
	_place(units[1], Vector2i(5, 6))
	_place(units[2], Vector2i(4, 4))
	for goal: Vector2i in [Vector2i(5, 5), Vector2i(6, 6), Vector2i(4, 5), Vector2i(5, 7)]:
		_place(mover, Vector2i(3, 6))
		await process_frame
		var popups: Array[CombatPopup] = [presentation.show_feedback(mover, "12", presentation.call("_feedback_obstacles"))]
		mover.cell = goal
		presentation.call("_on_displaced", mover)
		_check(presentation.is_gliding(mover), "밀림 전제조건: 미끄러지는 중")
		var covered: Array[String] = await _watch_covered(presentation, 0.45)
		_check(covered.is_empty(), "%s로 밀려도 팝업은 유닛을 덮지 않는다: %s" % [goal, covered])
		_check(is_instance_valid(popups[0]) and popups[0].get_rect().get_center().distance_to(mover.head_rect().get_center()) < 45.0, "%s로 밀린 유닛의 팝업은 새 자리의 머리 가까이에 남는다" % goal)
		presentation.clear_feedback()
		await process_frame
	# 회피 글자는 뛰는 유닛을 따라간다.
	_place(mover, Vector2i(3, 6))
	await process_frame
	presentation.show_feedback(mover, tr("회피"), presentation.call("_feedback_obstacles"))
	mover.cell = Vector2i(4, 7)
	presentation.animate_jump(mover, mover.cell)
	var hidden: Array[String] = await _watch_covered(presentation, 0.5)
	_check(hidden.is_empty(), "뛰어 피하는 동안 회피 글자는 유닛을 덮지 않는다: %s" % str(hidden))
	_check(not mover.is_moving and _near_head(mover), "회피 글자는 뛰는 유닛을 따라가 내려앉은 자리의 머리 가까이에 있다")
	presentation.clear_feedback()
	await process_frame
	# 맞고도 계속 걷는 유닛의 숫자는 함께 가며 0.8초 동안 남는다.
	for direction: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, 0)]:
		_place(units[1], Vector2i(7, 8))
		_place(mover, Vector2i(5, 6))
		await process_frame
		var number: CombatPopup = presentation.show_feedback(mover, "12", presentation.call("_feedback_obstacles"))
		_walk(presentation, mover, [mover.cell + direction, mover.cell + direction * 2])
		var trodden: Array[String] = await _watch_covered(presentation, 0.7)
		_check(trodden.is_empty(), "%s로 걸어도 숫자는 유닛을 덮지 않는다: %s" % [direction, trodden])
		_check(is_instance_valid(number) and _near_head(mover), "%s로 걸어도 숫자는 읽을 때까지 머리 가까이에 남는다" % direction)
		presentation.clear_feedback()
		await create_timer(0.3).timeout
	# 막는 것이 없으면 걷는 내내 깜빡이지 않는다. 다른 유닛은 멀리 둔다.
	_place(units[1], Vector2i(1, 8))
	_place(units[2], Vector2i(8, 1))
	_place(mover, Vector2i(5, 7))
	(battle.get("camera") as CombatCamera).pan(_head_point(mover) - root.get_visible_rect().size * Vector2(0.5, 0.6))
	await process_frame
	var steady: CombatPopup = presentation.show_feedback(mover, "7", presentation.call("_feedback_obstacles"))
	_walk(presentation, mover, [Vector2i(4, 6), Vector2i(3, 5)])
	var late: LateFrame = LateFrame.new()
	late.process_priority = 1000
	root.add_child(late)
	var gone: int = 0
	while is_instance_valid(steady):
		if not steady.visible:
			gone += 1
		await late.passed
	late.queue_free()
	_check(gone == 0 and mover.cell == Vector2i(3, 5), "빈 곳에서 걸으면 숫자가 한 프레임도 꺼지지 않는다: %d" % gone)
	(battle.get("camera") as CombatCamera).reset()
	_place(units[1], Vector2i(5, 6))
	_place(units[2], Vector2i(4, 4))
	_place(mover, Vector2i(4, 7))
	await process_frame
	# 맞은 유닛과 이웃이 바로 휘두른다. 숫자는 읽을 만큼 남는다.
	for swinger: CombatUnit in units:
		var popup: CombatPopup = presentation.show_feedback(mover, "12", presentation.call("_feedback_obstacles"))
		await process_frame
		swinger.play_attack()
		var struck: Array[String] = await _watch_covered(presentation, 0.35)
		_check(struck.is_empty(), "%s의 공격 그림도 팝업에 덮이지 않는다: %s" % [swinger.name, struck])
		_check(is_instance_valid(popup), "%s가 휘둘러도 숫자를 읽을 수 있다" % swinger.name)
		await create_timer(0.6).timeout
		presentation.clear_feedback()
		await process_frame
	for index: int in range(units.size()):
		_place(units[index], saved[index])
	await process_frame


## 화면이 흔들리는 어느 순간에 뜨고 어느 순간을 보아도 팝업은 정보 창에 닿지 않고 화면 안에 있다. HUD는 흔들리지 않는다.
## 흔들림과 팝업의 시간을 직접 놓고 보아 프레임 길이에 기대지 않는다.
func _test_popup_clears_shake(presentation: CombatPresentation, unit: CombatUnit) -> void:
	var camera: CombatCamera = battle.get("camera") as CombatCamera
	var panel: Rect2 = (battle.get_node("UI/TurnHud/UnitDetails/UnitPanel") as Control).get_global_rect()
	var view: Rect2 = root.get_visible_rect()
	var spots: Array[Vector2] = [Vector2(view.position.x + 4.0, view.get_center().y), Vector2(view.end.x - 4.0, view.get_center().y)]
	for room: int in range(0, 60, 6):
		spots.append(Vector2(panel.get_center().x, panel.end.y + room))
	# 창 옆에서는 자리를 3px마다 훑으므로 촘촘히 본다.
	for room: int in range(4, 24):
		spots.append(Vector2(panel.position.x - room, panel.get_center().y + 20.0))
	var calm: int = CombatCamera.SHAKE_PATTERN.size() - 1
	var touched: Array[String] = []
	var moved: Array[String] = []
	var shake_before: bool = GameSettings.shake_enabled
	GameSettings.shake_enabled = true
	camera.set_process(false)
	for zoom_steps: int in [0, -2]:
		camera.zoom_at(view.get_center(), zoom_steps)
		camera.finish_zoom()
		for spot: Vector2 in spots:
			_hold_shake(camera, calm)
			camera.pan(_head_point(unit) - spot)
			for text: String in ["5", "12"]:
				var steady: Vector2 = presentation.show_feedback(unit, text, presentation.call("_feedback_obstacles")).position
				presentation.clear_feedback()
				# -1은 흔들기 시작한 바로 그 프레임이다. 화면은 아직 그대로다.
				for placed: int in range(-1, calm + 1):
					_hold_shake(camera, calm if placed < 0 else placed)
					if placed < 0:
						camera._shake_strength = 0
						camera.shake(CombatHitEffects.SHAKE_DOWN)
					var popup: CombatPopup = presentation.show_feedback(unit, text, presentation.call("_feedback_obstacles"))
					if popup.position != steady:
						moved.append("%.1f배 %s %s 칸 %d: %s → %s" % [camera.zoom.x, text, spot, placed, steady, popup.position])
					for time: float in [0.0, 0.05, 0.08, 0.3]:
						popup.call("_process", time - popup._time)
						for seen: int in range(calm + 1):
							_hold_shake(camera, seen)
							# 맵 1px은 떨어져 있다. 2배에서도 숫자가 커지는 순간에는 1px까지 좁아진다.
							var rect: Rect2 = _drawn_rect(popup).grow(camera.zoom.x if time > 0.07 else 1.0)
							if rect.intersects(panel) or not view.encloses(rect):
								touched.append("%.1f배 %s %s 칸 %d→%d %.2f초 %s" % [camera.zoom.x, text, spot, placed, seen, time, rect])
					presentation.clear_feedback()
	_check(touched.is_empty(), "화면이 흔들려도 팝업은 정보 창과 화면 끝에 닿지 않는다: %d개 %s, 창 %s" % [touched.size(), touched.slice(0, 3), panel])
	_check(moved.is_empty(), "흔들리는 중에 떠도 흔들리지 않을 때와 같은 자리에 뜬다: %d개 %s" % [moved.size(), moved.slice(0, 3)])
	GameSettings.shake_enabled = shake_before
	camera._shake_strength = 0
	camera.set_process(true)
	camera.reset()
	await process_frame


## 가장 센 흔들림의 index번째 칸에 화면을 세운다.
func _hold_shake(camera: CombatCamera, index: int) -> void:
	camera._shake_strength = CombatHitEffects.SHAKE_DOWN
	camera._shake_elapsed = (index + 0.5) * CombatPresentation.duration(CombatCamera.SHAKE_STEP_TIME)
	camera._apply()


func _walk(presentation: CombatPresentation, unit: CombatUnit, path: Array[Vector2i]) -> void:
	for cell: Vector2i in path:
		await presentation.animate_movement(unit, cell)
		unit.cell = cell


func _near_head(unit: CombatUnit) -> bool:
	return _popups().size() == 1 and _popups()[0].visible and _popups()[0].get_rect().get_center().distance_to(unit.head_rect().get_center()) < 45.0


func _place(unit: CombatUnit, cell: Vector2i) -> void:
	unit.cell = cell
	battle.get("map").call("place_unit", unit, cell)


## seconds초 동안 그려지는 모습마다 팝업이 덮은 유닛을 모은다.
func _watch_covered(presentation: CombatPresentation, seconds: float) -> Array[String]:
	var covered: Array[String] = []
	var late: LateFrame = LateFrame.new()
	late.process_priority = 1000
	root.add_child(late)
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await late.passed
		for popup: CombatPopup in presentation.feedback_popups():
			for unit: CombatUnit in _covered_units(popup):
				var line: String = "%s / %s" % [popup.text, unit.name]
				if popup.visible and popup.modulate.a >= 0.1 and line not in covered:
					covered.append(line)
	late.queue_free()
	return covered


## 팝업과 유닛(HP 바와 그려진 그림)의 빈틈(맵 px). 닿으면 0이다.
func _gap_to_unit(unit: CombatUnit, rect: Rect2) -> float:
	var body: Rect2 = unit.head_rect().expand(unit.position + Vector2(-9, unit.floor_offset_y)).expand(unit.position + Vector2(9, unit.floor_offset_y))
	return Vector2(maxf(0.0, maxf(body.position.x - rect.end.x, rect.position.x - body.end.x)),
		maxf(0.0, maxf(body.position.y - rect.end.y, rect.position.y - body.end.y))).length()


func _head_point(unit: CombatUnit) -> Vector2:
	return unit.get_global_transform_with_canvas() * Vector2(0, unit.floor_offset_y + unit.get_status_label_y() + 12.0)


## 팝업의 지금 그림(별빛까지)이 덮은 살아 있는 유닛들. 게임의 자리 찾기를 거치지 않고 그림의 픽셀을 센다.
func _covered_units(popup: CombatPopup) -> Array[CombatUnit]:
	var drawn: Array[Rect2] = [Rect2(popup.position + popup.art_rect().position, popup.art_rect().size)]
	var burst: Sprite2D = popup.get_node_or_null("Art/Burst") as Sprite2D
	if burst != null and burst.visible:
		var place: Transform2D = Transform2D(0.0, popup.position) * (popup.get_node("Art") as Node2D).transform * burst.transform
		drawn.append(place * burst.get_rect())
	var units: Array[CombatUnit] = battle.get("units")
	return units.filter(func(unit: CombatUnit) -> bool:
		return unit.hit_points > 0 and unit.visible and drawn.any(func(rect: Rect2) -> bool: return _has_ink(unit, rect)))


func _has_ink(unit: CombatUnit, rect: Rect2) -> bool:
	var sprite: AnimatedSprite2D = unit.get_node("Sprite") as AnimatedSprite2D
	var image: Image = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_image()
	# 곧 그릴 자리. 그림 노드의 자리는 그릴 때 바뀐다.
	var place: Transform2D = Transform2D(0.0, sprite.scale, 0.0, Vector2(0, unit.floor_offset_y + unit.body_offset_y) + unit.recoil_offset + unit.pose_offset)
	var area: Rect2 = (unit.transform * place).affine_inverse() * rect
	area.position -= sprite.offset
	var pixels: Rect2i = Rect2i(area.position.floor(), Vector2i.ZERO).expand(area.end.ceil()).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	return pixels.has_area() and not image.get_region(pixels).is_invisible()


## 상태 이상 효과(#635): 신호마다 맞는 폴더의 효과가 한 번 재생되고, 4배속에서 줄며, 이어하기 재실행에서는 없다.
func _test_status_effects() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var effects: Node = battle.get_node_or_null("HitEffects")
	_check(effects != null, "상태 효과 시험: HitEffects 노드가 있다")
	if effects == null:
		return
	var shader: Material = load("res://scenes/combat/art/pixel_art.tres")
	var unit: CombatUnit = units[0]
	var cases: Array = [
		["stun", func() -> void: actions.status_applied.emit(unit, "stun")],
		["burn", func() -> void: actions.status_applied.emit(unit, "burn")],
		["poison", func() -> void: actions.status_applied.emit(unit, "poison")],
		["fallen", func() -> void: actions.status_applied.emit(unit, "fallen")],
		["burn", func() -> void: actions.status_ticked.emit(unit, "burn", 3)],
		["poison", func() -> void: actions.status_ticked.emit(unit, "poison", 1)],
	]
	for entry: Array in cases:
		(entry[1] as Callable).call()
		await process_frame
		var found: Array[Node] = _sprites(effects)
		var path: String = found[0].sprite_frames.get_frame_texture(&"play", 0).resource_path if found.size() == 1 else ""
		_check(found.size() == 1 and ("/%s/" % entry[0]) in path and found[0].material == shader and absf(found[0].scale.x - 0.5) < 0.001,
			"상태 효과 %s는 pixel_art 재질의 0.5배 효과 하나: %s" % [entry[0], path])
		_check_effect_fps(found[0] as AnimatedSprite2D if found.size() == 1 else null,
			"상태 효과 %s 속도는 전체 속도 계수를 따른다(#811)" % entry[0])
		if entry[0] in CombatHitEffects.GLOW_EFFECTS:
			var glow: AnimatedSprite2D = found[0].get_node_or_null("Glow") as AnimatedSprite2D if found.size() == 1 else null
			_check(glow != null and glow.material is CanvasItemMaterial
				and (glow.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
				and ("/%s_glow/" % entry[0]) in glow.sprite_frames.get_frame_texture(&"play", 0).resource_path
				and glow.sprite_frames.get_frame_count(&"play") == found[0].sprite_frames.get_frame_count(&"play"),
				"상태 효과 %s 위에 같은 길이의 가산 빛 층이 하나 붙는다(#1045)" % entry[0])
		var finished: bool = await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
		_check(finished, "상태 효과 %s는 한 번 재생하고 사라진다" % entry[0])
	var map: TileMapLayer = battle.get("map")
	var cells: Array[Vector2i] = [unit.cell, unit.cell + Vector2i(1, 0), unit.cell + Vector2i(0, 1)]
	actions.oil_ignited.emit(cells)
	await process_frame
	var fires: Array[Node] = _sprites(effects)
	var fire_path: String = fires[0].sprite_frames.get_frame_texture(&"play", 0).resource_path if fires.size() > 0 else ""
	_check(fires.size() == cells.size() and "/ignite/" in fire_path and fires[0].material == shader,
		"점화는 탄 칸마다 ignite 효과를 만든다: %d/%d" % [fires.size(), cells.size()])
	_check(fires.size() > 0 and fires[0].get_node_or_null("Glow") is AnimatedSprite2D,
		"점화 효과에도 가산 빛 층이 붙는다(#1045)")
	_check(fires.size() > 0 and fires[0].position.distance_to(map.map_to_surface(cells[0])) < 20.0,
		"점화 효과는 칸 표면 근처에 놓인다")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	# 밀려나 기름에 미끄러진 순간처럼 칸만 바뀌고 그림 위치는 아직 떠난 칸이다.
	var departure: Vector2i = unit.cell
	unit.cell = departure + Vector2i(1, 0)
	actions.status_applied.emit(unit, "fallen")
	await process_frame
	var dust: Array[Node] = _sprites(effects)
	_check(dust.size() == 1 and dust[0].position.distance_to(map.map_to_surface(unit.cell)) < dust[0].position.distance_to(map.map_to_surface(departure)),
		"상태 효과는 떠난 칸이 아니라 대상이 지금 선 칸에 놓인다")
	unit.cell = departure
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	# 점프 착지 먼지(#1047): 착지한 칸에 land 효과 하나가 생기고 후반에 옅어진다.
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	await presentation.animate_jump(unit, unit.cell)
	var lands: Array[Node] = _sprites(effects)
	var land_path: String = lands[0].sprite_frames.get_frame_texture(&"play", 0).resource_path if lands.size() == 1 else ""
	_check(lands.size() == 1 and "/land/" in land_path and lands[0].position.distance_to(map.map_to_surface(unit.cell)) < 20.0,
		"점프 착지는 착지 칸에 land 먼지 하나를 만든다(#1047): %s" % land_path)
	var faded: bool = await _wait_for(func() -> bool:
		return lands.size() == 1 and is_instance_valid(lands[0]) and lands[0].modulate.a < 0.9, 1.0)
	_check(faded, "착지 먼지는 재생 후반에 옅어진다(#1045 먼지 규칙)")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	Engine.time_scale = 4.0
	var started: int = Time.get_ticks_msec()
	actions.status_applied.emit(unit, "stun")
	await process_frame
	var fast_spawned: bool = _sprites(effects).size() == 1
	while effects.get_child_count() > 0 and Time.get_ticks_msec() - started < 2000:
		await process_frame
	var fast_msec: int = Time.get_ticks_msec() - started
	Engine.time_scale = 1.0
	_check(fast_spawned and fast_msec < 200, "4배속에서는 1배속 기절 길이보다 짧은 실제 시간에 끝난다: %dms" % fast_msec)
	await create_timer(0.1).timeout
	var turn_actions: int = battle.get("_turn_actions")
	battle.set("_turn_actions", 0)
	battle.set("_replay_actions", 1)
	actions.status_applied.emit(unit, "burn")
	actions.status_ticked.emit(unit, "poison", 1)
	actions.oil_ignited.emit(cells)
	await process_frame
	_check(effects.get_child_count() == 0, "이어하기 재실행 중에는 상태 효과를 만들지 않는다")
	battle.set("_replay_actions", 0)
	battle.set("_turn_actions", turn_actions)


## 반응 아이콘(#1043): HP가 낮아지면 땀방울, 옆 같은 편이 쓰러지면 "!!". 명중과 빗나감에는 띄우지 않는다.
## 상태 아이콘 줄 위에 1초 안에 사라지고, 빠르게 보기·이어하기 재실행에서는 띄우지 않는다.
func _test_reaction_icons() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var ally: CombatUnit = units[0]
	var neighbour: CombatUnit = units[1]
	var enemy: CombatUnit = units[2]
	presentation.clear_feedback()
	var kind_of: Callable = presentation.reaction_kind
	var hit_points: Array[int] = [ally.hit_points, neighbour.hit_points, enemy.hit_points]
	enemy.hit_points = enemy.get_max_hit_points()
	actions.struck.emit(ally, enemy, enemy.cell, true)
	await process_frame
	_check(presentation.reaction_icons().is_empty(), "적이 처음 맞아도 머리 위 반응 아이콘은 뜨지 않는다")
	presentation.show_reaction(enemy, "shock")
	var icon: Sprite2D = presentation.reaction_icons()[0] if presentation.reaction_icons().size() == 1 else null
	_check(icon != null and icon.texture.get_size() == Vector2(20, 20) and icon.z_index < 10
		and icon.material == CombatHitEffects.PIXEL_ART,
		"반응 아이콘은 pixel_art 재질의 20px 그림 하나이고 피해 팝업 아래에 그린다")
	await create_timer(CombatPresentation.duration(CombatPresentation.REACTION_POP_TIME) + 0.05).timeout
	if icon != null and is_instance_valid(icon):
		var bar_top: float = presentation.to_local(enemy.to_global(
			Vector2(0, enemy.floor_offset_y + enemy.get_status_label_y() + 4))).y
		var head: Vector2 = presentation.to_local(enemy.to_global(Vector2.ZERO))
		_check(absf(icon.scale.x - 0.5) < 0.001 and icon.position.y + 10.0 <= bar_top - 0.5
			and icon.position.x >= head.x,
			"반응 아이콘은 0.5배로 HP 막대 위, 유닛 오른쪽에 선다: %s" % icon.position)
	# 실제 시간 측정은 느린 환경에서 흔들리므로, 아이콘 자신의 tween을 1초만큼 돌려서 끝났는지 본다.
	var one_second_done: bool = false
	if icon != null and is_instance_valid(icon):
		var tween: Tween = icon.get_meta("reaction_tween") as Tween
		tween.custom_step(1.0)
		one_second_done = icon.is_queued_for_deletion()
	elif icon != null:
		# 느린 환경에서 이미 스스로 끝나 해제됐으면 그것도 1초 안에 사라진 것이다.
		one_second_done = true
	_check(one_second_done, "반응 아이콘은 1초 안에 사라진다")
	var gone: bool = await _wait_for(func() -> bool: return presentation.reaction_icons().is_empty(), 3.0)
	_check(gone, "사라진 반응 아이콘은 노드에서 빠진다")
	actions.struck.emit(ally, enemy, enemy.cell, false)
	await process_frame
	_check(presentation.reaction_icons().is_empty(), "빗나가도 머리 위 반응 아이콘은 뜨지 않는다")
	neighbour.hit_points = floori(neighbour.get_max_hit_points() * CombatPresentation.LOW_HIT_POINT_RATIO)
	actions.damaged.emit(neighbour)
	await process_frame
	_check(kind_of.call(neighbour) == "sweat", "HP가 최대의 30%% 이하로 내려가면 땀방울이 뜬다: %d/%d" % [neighbour.hit_points, neighbour.get_max_hit_points()])
	for old: Sprite2D in presentation.reaction_icons():
		old.free()
	actions.damaged.emit(neighbour)
	await process_frame
	_check(kind_of.call(neighbour) == "", "낮은 HP에서 또 맞아도 땀방울은 한 번만 뜬다")
	neighbour.hit_points = neighbour.get_max_hit_points()
	actions.healed.emit(neighbour, 1)
	neighbour.hit_points = 1
	actions.damaged.emit(neighbour)
	await process_frame
	_check(kind_of.call(neighbour) == "sweat", "회복으로 올라갔다가 다시 낮아지면 땀방울이 다시 뜬다")
	for old: Sprite2D in presentation.reaction_icons():
		old.free()
	# HP를 낮춘 일격의 struck은 damaged가 띄운 땀방울을 지우지 않는다(damaged가 struck보다 먼저 온다).
	presentation.clear_feedback()
	enemy.hit_points = 1
	var fresh: CombatUnit = neighbour
	fresh.is_ally = false
	fresh.hit_points = 1
	actions.damaged.emit(fresh)
	actions.struck.emit(ally, fresh, fresh.cell, true)
	await process_frame
	_check(kind_of.call(fresh) == "sweat", "HP를 낮춘 일격 뒤에도 땀방울이 남는다: %s" % kind_of.call(fresh))
	fresh.is_ally = true
	presentation.clear_feedback()
	# 상태 아이콘이 있으면 그 줄 위로 올린다.
	# 아이콘은 꼬리 모서리(corner)에서 세로 절반 위(position = corner - (0, 5))에서 커지기 시작한다.
	presentation.show_reaction(ally, "shock")
	var plain_corner: float = presentation.reaction_icons()[0].position.y + 5.0
	ally.burn_stacks = 1
	presentation.show_reaction(ally, "shock")
	var raised: Sprite2D = presentation.reaction_icons()[0]
	var raised_corner: Vector2 = presentation.get_global_transform_with_canvas() * (raised.position + Vector2(0, 5))
	var status_top: float = ally.get_status_area().position.y
	ally.clear_burn()
	_check(presentation.reaction_icons().size() == 1 and raised.position.y + 5.0 < plain_corner
		and raised_corner.y <= status_top,
		"상태 아이콘이 있으면 반응 아이콘을 그 줄 위로 올린다: %s / %s" % [raised_corner.y, status_top])
	presentation.clear_feedback()
	# 마지막 일격 슬로모션 중에도 실제 1초 안에 사라진다.
	Engine.time_scale = 0.2
	var slow_at: int = Time.get_ticks_msec()
	presentation.show_reaction(ally, "shock")
	var slow_gone: bool = await _wait_for(func() -> bool: return presentation.reaction_icons().is_empty(), 4.0)
	var slow_msec: int = Time.get_ticks_msec() - slow_at
	Engine.time_scale = 1.0
	# 게임 시간으로 흐르면 0.2배속에서 4초 넘게 걸린다. 실제 시간이면 1초 남짓이라 넉넉한 2.5초로 둘을 가른다.
	_check(slow_gone and slow_msec < 2500, "슬로모션 중에도 반응 아이콘은 실제 시간으로 사라진다: %dms" % slow_msec)
	var cells: Array[Vector2i] = [ally.cell, neighbour.cell]
	neighbour.cell = ally.cell + Vector2i(1, 1)
	actions.downed.emit(ally)
	await process_frame
	_check(kind_of.call(neighbour) == "shock" and kind_of.call(enemy) == "",
		"옆(대각선 포함) 같은 편이 쓰러지면 느낌표 두 개가 뜨고 다른 편에는 뜨지 않는다")
	for old: Sprite2D in presentation.reaction_icons():
		old.free()
	neighbour.cell = ally.cell + Vector2i(2, 0)
	actions.downed.emit(ally)
	await process_frame
	_check(kind_of.call(neighbour) == "", "두 칸 떨어진 같은 편에는 뜨지 않는다")
	# 빠르게 보기와 이어하기 재실행에서는 띄우지 않는다.
	presentation.clear_feedback()
	neighbour.cell = ally.cell + Vector2i(1, 1)
	Engine.time_scale = 4.0
	actions.downed.emit(ally)
	await process_frame
	Engine.time_scale = 1.0
	_check(presentation.reaction_icons().is_empty(), "적 턴 빠르게 보기에서는 반응 아이콘을 띄우지 않는다")
	var turn_actions: int = battle.get("_turn_actions")
	battle.set("_turn_actions", 0)
	battle.set("_replay_actions", 1)
	actions.downed.emit(ally)
	ally.hit_points = 1
	actions.damaged.emit(ally)
	await process_frame
	battle.set("_replay_actions", 0)
	battle.set("_turn_actions", turn_actions)
	_check(presentation.reaction_icons().is_empty(), "이어하기 재실행에서는 반응 아이콘을 띄우지 않는다")
	actions.damaged.emit(ally)
	await process_frame
	_check(kind_of.call(ally) == "", "재실행에서 HP가 낮아진 유닛은 재실행 뒤에 땀방울을 다시 띄우지 않는다")
	actions.downed.emit(ally)
	await process_frame
	_check(kind_of.call(neighbour) == "shock", "보통 속도로 돌아오면 같은 상황에 다시 뜬다")
	presentation.clear_feedback()
	_check(presentation.reaction_icons().is_empty(), "스테이지를 정리하면 반응 아이콘도 지운다")
	ally.cell = cells[0]
	neighbour.cell = cells[1]
	ally.hit_points = hit_points[0]
	neighbour.hit_points = hit_points[1]
	enemy.hit_points = hit_points[2]
	await create_timer(0.3).timeout


## 전투 불능 효과(#636): downed 신호에 유닛 그림 복제 잔상과 down 폭발이 한 번 생기고, 전체 속도 계수를 따르며, 4배속에서 줄고, 이어하기 재실행에서는 없다.
func _test_down_effect() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var effects: Node = battle.get_node_or_null("HitEffects")
	_check(effects != null, "전투 불능 효과 시험: HitEffects 노드가 있다")
	if effects == null:
		return
	var shader: Material = load("res://scenes/combat/art/pixel_art.tres")
	var unit: CombatUnit = units[0]
	var foot: Vector2 = unit.position + Vector2(0, unit.floor_offset_y + unit.body_offset_y)
	var frame: Texture2D = unit.current_frame_texture()
	var down_started: int = Time.get_ticks_msec()
	actions.downed.emit(unit)
	await process_frame
	var bursts: Array[Node] = _sprites(effects)
	var ghosts: Array[Node] = _ghosts(effects)
	var path: String = bursts[0].sprite_frames.get_frame_texture(&"play", 0).resource_path if bursts.size() == 1 else ""
	_check(bursts.size() == 1 and "/down/" in path and bursts[0].material == shader and absf(bursts[0].scale.x - 0.5) < 0.001,
		"전투 불능은 pixel_art 재질의 0.5배 down 폭발 하나: %s" % path)
	_check(bursts.size() == 1 and absf(bursts[0].sprite_frames.get_animation_speed(&"play") - CombatPresentation.fps(24.0)) < 0.001
		and not bursts[0].sprite_frames.get_animation_loop(&"play"),
		"down 폭발 속도는 전체 속도 계수를 따르고 반복하지 않는다")
	_check(ghosts.size() == 1 and (ghosts[0] as Sprite2D).texture == frame and (ghosts[0] as Sprite2D).material == unit.art_material()
		and ghosts[0].position.distance_to(foot) < 2.0,
		"유닛 그림을 복제한 쓰러짐 잔상이 유닛 발 기준 자리에 하나 생긴다")
	# 잔상은 번쩍인 뒤에야 가라앉기 시작한다(둘이 동시에 시작하면 안 된다).
	var sink_msec: int = -1
	while ghosts.size() == 1 and is_instance_valid(ghosts[0]) and Time.get_ticks_msec() - down_started < 1000:
		if absf(ghosts[0].position.y - foot.y) > 0.001:
			sink_msec = Time.get_ticks_msec() - down_started
			break
		await process_frame
	_check(sink_msec >= 40, "잔상은 섬광(60ms)이 끝난 뒤에 가라앉기 시작한다: %dms" % sink_msec)
	var finished: bool = await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.5)
	_check(finished, "쓰러짐 폭발과 잔상은 한 번 재생하고 사라진다")
	Engine.time_scale = 4.0
	var started: int = Time.get_ticks_msec()
	actions.downed.emit(unit)
	await process_frame
	var fast_spawned: bool = _sprites(effects).size() == 1 and _ghosts(effects).size() == 1
	while effects.get_child_count() > 0 and Time.get_ticks_msec() - started < 2000:
		await process_frame
	var fast_msec: int = Time.get_ticks_msec() - started
	Engine.time_scale = 1.0
	_check(fast_spawned and fast_msec < 350, "4배속에서는 1배속 길이(약 0.5초)보다 짧은 실제 시간에 끝난다: %dms" % fast_msec)
	await create_timer(0.1).timeout
	var turn_actions: int = battle.get("_turn_actions")
	battle.set("_turn_actions", 0)
	battle.set("_replay_actions", 1)
	actions.downed.emit(unit)
	await process_frame
	_check(effects.get_child_count() == 0, "이어하기 재실행 중에는 전투 불능 효과를 만들지 않는다")
	battle.set("_replay_actions", 0)
	battle.set("_turn_actions", turn_actions)
	var temporary: CombatUnit = CombatUnit.new()
	battle.get_node("Units").add_child(temporary)
	actions.downed.emit(temporary)
	await process_frame
	temporary.free()
	await create_timer(0.7).timeout
	_check(effects.get_child_count() == 0, "쓰러짐 효과 도중 유닛이 해제되어도 정리된다")
	# #717: 밀림·낙하·낙사는 _land가 cell만 바꾸고 downed를 낸다. 표시 좌표는 아직 출발 칸이므로 효과는 착지 칸 표면에 떠야 한다.
	var land_map: TileMapLayer = battle.get("map")
	var origin_cell: Vector2i = unit.cell
	var landing_cell: Vector2i = origin_cell + Vector2i(1, 0)
	var origin_foot: Vector2 = unit.position + Vector2(0, unit.floor_offset_y + unit.body_offset_y)
	var landing_surface: Vector2 = land_map.map_to_surface(landing_cell)
	unit.cell = landing_cell
	actions.downed.emit(unit)
	await process_frame
	var landed_bursts: Array[Node] = _sprites(effects)
	var landed_ghosts: Array[Node] = _ghosts(effects)
	_check(landed_ghosts.size() == 1 and landed_ghosts[0].position.distance_to(landing_surface) < 0.01
		and landed_ghosts[0].position.distance_to(origin_foot) > 4.0,
		"밀려 쓰러지면 잔상이 착지 칸 표면에 뜬다(출발 칸이 아니다)")
	_check(landed_bursts.size() == 1 and landed_bursts[0].position.distance_to(landing_surface + Vector2(0, -12)) < 0.01
		and landed_bursts[0].position.distance_to(origin_foot + Vector2(0, -12)) > 4.0,
		"밀려 쓰러지면 down 폭발이 착지 칸 표면에 뜬다(출발 칸이 아니다)")
	unit.cell = origin_cell
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.5)
	# 실제 전투 불능 전환이 유닛을 숨기기 전에 그림을 잡는다. 전투 상태를 바꾸므로 맨 끝에 둔다.
	for enemy_unit: CombatUnit in units:
		if not enemy_unit.is_ally and enemy_unit != units[units.size() - 1]:
			enemy_unit.hit_points = 0
	var saved_dice: CombatDice = actions.dice
	actions.dice = CombatDice.new()
	actions.dice.seed = 728
	battle.set_process(true)
	var last: CombatUnit = units[units.size() - 1]
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var seen: Array[bool] = [false]
	actions.downed.connect(func(_unit: CombatUnit) -> void: seen[0] = true, CONNECT_ONE_SHOT)
	actions.incapacitate(last)
	actions.changed.emit()
	await process_frame
	_check(seen[0] and not last.visible and _sprites(effects).size() == 1 and _ghosts(effects).size() == 1,
		"incapacitate 한 번으로 효과가 생기고 유닛은 숨겨진다")
	_check(actions.is_over() and actions.is_victory() and battle.get("_victory_waiting")
		and battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 0.2) < 0.001
		and not hud.get_node("Result").visible and hud.end_button.disabled,
		"마지막 적 처치 직후에는 슬로우모션(0.2배속)과 사라짐 애니메이션·여운 동안 승리 결과 창을 열지 않고 입력을 잠근다(#728, #799)")
	var victory_camera: CombatCamera = battle.get("camera") as CombatCamera
	_check(victory_camera.is_glancing() == GameSettings.shake_enabled,
		"마지막 일격은 화면 흔들림 설정이 켜져 있을 때만 카메라가 잠깐 비춘다(#1044)")
	var hopped: bool = await _wait_for(func() -> bool:
		return units.any(func(u: CombatUnit) -> bool: return u.is_ally and u.hit_points > 0 and u.body_offset_y < -1.0), 2.5)
	_check(hopped, "승리 대기 중 남은 아군이 제자리에서 작게 뛴다(#1044)")
	var down_finished: bool = await _wait_for(func() -> bool: return effects.get_child_count() == 0, 2.5)
	_check(down_finished and battle.get("_victory_waiting") and not battle.get("_last_kill_slowmo")
		and absf(Engine.time_scale - 1.0) < 0.001 and not hud.get_node("Result").visible,
		"사라짐 애니메이션이 끝난 직후에도 추가 여운(0.4초) 동안은 평소 속도로 돌아온 채 아직 승리 창을 열지 않는다(#728, #799)")
	var victory_shown: bool = await _wait_for(func() -> bool:
		return not battle.get("_victory_waiting") and hud.get_node("Result").visible, 1.5)
	_check(victory_shown and hud.result_label.text == "승리" and not (battle.get("progress") as CombatActProgress).rewards.is_empty(),
		"사라짐 애니메이션과 승리 여운이 끝난 뒤 승리 결과 창이 열리고 보상은 한 번만 기록된다(#728)")
	battle.set_process(false)
	actions.dice = saved_dice


## #1044: 보스가 있는 전투를 시작하면 카메라가 보스를 비추고 표시 이름 이름표가 잠깐 뜬다. 보스가 없으면 없다.
func _test_boss_intro() -> void:
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	var camera: CombatCamera = battle.get("camera") as CombatCamera
	battle.set_process(false)
	(battle.get("progress") as CombatActProgress).stage_index = 0
	battle.call("_start_stage", true)
	battle.call("start_battle")
	await process_frame
	_check(presentation.get_node_or_null("Nameplate") == null, "보스가 없는 전투는 이름표를 띄우지 않는다(#1044)")
	var sounds: CombatSounds = battle.get("sounds") as CombatSounds
	var heard: Array[StringName] = []
	var hear: Callable = func(cue: StringName) -> void: heard.append(cue)
	(battle.get("progress") as CombatActProgress).stage_index = 2
	battle.call("_start_stage", true)
	sounds.played.connect(hear)
	var bosses: Array[CombatUnit] = (battle.get("units") as Array[CombatUnit]).filter(func(u: CombatUnit) -> bool: return u.is_boss())
	battle.call("start_battle")
	await process_frame
	var plate: Label = presentation.get_node_or_null("Nameplate") as Label
	_check(bosses.size() == 1 and plate != null and plate.text == bosses[0].get_display_name() and camera.is_glancing(),
		"보스 전투를 시작하면 카메라가 보스를 비추고 보스 표시 이름 이름표가 뜬다(#1044): %s" % (plate.text if plate != null else ""))
	sounds.played.disconnect(hear)
	_check(heard.has(&"boss_intro") and not heard.has(&"turn_ally") and not heard.has(&"turn_enemy"),
		"보스 이름표가 뜨면 첫 턴 신호 대신 보스 등장 소리가 난다: %s" % [heard])
	_check(plate != null and plate.get_theme_font("font").resource_path.ends_with("value_font.tres"), "보스 이름표는 값과 같은 도트 글꼴이다")
	# 이름표와 비추기는 따로 끝나므로 둘 다 끝날 때까지 기다린다.
	var gone: bool = await _wait_for(func() -> bool:
		return presentation.get_node_or_null("Nameplate") == null and not camera.is_glancing(), 3.0)
	_check(gone, "보스 이름표와 비추기는 잠깐 뒤 끝난다(#1044): 이름표 %s, 비추기 %s"
		% [presentation.get_node_or_null("Nameplate") != null, camera.is_glancing()])
	# 느린 프레임(한 프레임 0.3초)에서도 비추기는 실제로 흐른 시간만큼 줄어, 함께 뜬 이름표보다 늦게 끝나지 않는다.
	camera.set_process(false)
	camera.glance_at(bosses[0], 1.0)
	var slow_steps: int = 0
	while camera.is_glancing() and slow_steps < 100:
		camera.advance(0.3)
		slow_steps += 1
	# 비추기 중에 턴이 넘어가면 비추기를 멈춘다. 행동 유닛이 없어지는 것(전투 끝)으로는 멈추지 않는다.
	var home_focus: Vector2 = camera.get("_focus")
	camera.glance_at(bosses[0], 1.0)
	camera.advance(0.2)
	camera.follow_turn(null, 0)
	var kept_on_null: bool = camera.is_glancing() and camera.get("_focus") != home_focus
	var next_ally: CombatUnit = (battle.get("units") as Array[CombatUnit]).filter(func(u: CombatUnit) -> bool: return u.is_ally)[0]
	camera.follow_turn(next_ally, 99)
	_check(kept_on_null and not camera.is_glancing() and camera.get("_focus") == home_focus,
		"보스 비추기 중에 턴이 넘어가면 비추기를 멈추고 비추기 전 자리로 바로 돌아가며, 전투가 끝나 행동 유닛이 없어질 때는 그대로 둔다(#1044)")
	camera.set_process(true)
	_check(slow_steps == ceili((CombatCamera.TURN_FOCUS_TIME + 1.0) / 0.3),
		"느린 프레임에서도 비추기는 정한 시간에 끝난다(#1044): %d프레임" % slow_steps)
	# 화면 흔들림을 끄면 카메라는 옮기지 않고 이름표만 띄운다. 스테이지를 다시 만들면 이름표가 바로 지워진다.
	var shake_before: bool = GameSettings.shake_enabled
	GameSettings.shake_enabled = false
	battle.call("_start_stage", true)
	battle.call("start_battle")
	await process_frame
	_check(presentation.get_node_or_null("Nameplate") != null and not camera.is_glancing(),
		"화면 흔들림을 끄면 보스 비추기 없이 이름표만 뜬다(#1044)")
	GameSettings.shake_enabled = shake_before
	battle.call("_start_stage", true)
	_check(presentation.get_node_or_null("Nameplate") == null, "스테이지를 다시 만들면 남은 보스 이름표를 지운다(#1044)")
	(battle.get("progress") as CombatActProgress).stage_index = 0


## #799: 마지막 적 처치 슬로우모션. 나오는 경우(화상 틱·절대성공 공격·동시 처치·적 턴 4배속 우선)와 나오지 않는 경우를 검증한다.
func _test_last_kill_slowmo() -> void:
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var saved_dice: CombatDice = actions.dice
	actions.dice = CombatDice.new()
	actions.dice.seed = 799
	# 1. 나오지 않는 경우: 마지막이 아닌 적 처치, 아군 전투 불능(일부·전멸), 이어하기 재실행 중 처치.
	(battle.get("progress") as CombatActProgress).stage_index = 0
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	var allies: Array[CombatUnit] = units.filter(func(u: CombatUnit) -> bool: return u.is_ally)
	var enemies: Array[CombatUnit] = units.filter(func(u: CombatUnit) -> bool: return not u.is_ally)
	ScriptedDice.arrange_turns(turns, units, allies)
	battle.set_process(true)
	_check(enemies.size() >= 2 and allies.size() >= 2, "슬로우모션 시험 전제조건: 아군 2명 이상, 적 2명 이상")
	actions.incapacitate(enemies[0])
	await process_frame
	_check(not battle.get("_last_kill_slowmo") and not battle.get("_victory_waiting")
		and absf(Engine.time_scale - 1.0) < 0.001,
		"마지막이 아닌 적 처치에는 슬로우모션이 나오지 않는다(#799)")
	actions.incapacitate(allies[0])
	await process_frame
	_check(not battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 1.0) < 0.001,
		"아군 한 명의 전투 불능에는 슬로우모션이 나오지 않는다(#799)")
	for ally: CombatUnit in allies:
		if ally.hit_points > 0:
			actions.incapacitate(ally)
	await process_frame
	_check(actions.is_over() and not actions.is_victory() and not battle.get("_last_kill_slowmo")
		and absf(Engine.time_scale - 1.0) < 0.001,
		"아군 전멸(패배)에는 슬로우모션이 나오지 않는다(#799)")

	# 이어하기 재실행 중에는 슬로우모션이 나오지 않는다.
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	ScriptedDice.arrange_turns(turns, units, units.filter(func(u: CombatUnit) -> bool: return u.is_ally))
	battle.set_process(true)
	battle.set("_replay_actions", 1)
	battle.set("_turn_actions", 0)
	for unit: CombatUnit in units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	await process_frame
	_check(actions.is_over() and actions.is_victory() and not battle.get("_last_kill_slowmo")
		and absf(Engine.time_scale - 1.0) < 0.001,
		"이어하기 재실행 중 마지막 적 처치에는 슬로우모션이 나오지 않는다(#799)")
	battle.set("_replay_actions", 0)

	# 2. 동시 처치: 둘 이상이 같은 순간에 쓰러져도 슬로우모션은 한 번만 시작한다.
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	ScriptedDice.arrange_turns(turns, units, units.filter(func(u: CombatUnit) -> bool: return u.is_ally))
	battle.set_process(true)
	enemies = units.filter(func(u: CombatUnit) -> bool: return not u.is_ally)
	var before_rev: int = int(battle.get("_victory_revision"))
	for enemy: CombatUnit in enemies:
		enemy.hit_points = 0
	for enemy: CombatUnit in enemies:
		actions.incapacitate(enemy)
	await process_frame
	_check(battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 0.2) < 0.001
		and int(battle.get("_victory_revision")) == before_rev + 1,
		"같은 순간에 마지막 적이 둘 이상 쓰러져도 슬로우모션은 한 번만 시작한다(#799)")
	battle.call("_cancel_victory_wait")
	_check(not battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 1.0) < 0.001,
		"승리 대기 취소 시 슬로우모션과 배속을 즉시 복구한다(#799)")

	# 밀쳐서 낙사시키면 승리는 바로 정해져 입력을 막고, 슬로우모션은 몸이 닿아 떨어지기 시작할 때 나온다.
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	allies = units.filter(func(u: CombatUnit) -> bool: return u.is_ally)
	enemies = units.filter(func(u: CombatUnit) -> bool: return not u.is_ally)
	ScriptedDice.arrange_turns(turns, units, allies)
	turns.select_unit(allies[0])
	for index: int in range(1, enemies.size()):
		enemies[index].hit_points = 0
	allies[0].cell = Vector2i(5, 5)
	enemies[0].cell = Vector2i(6, 5)
	enemies[0].is_stunned = true
	actions.grid.pits.append(Vector2i(7, 5))
	battle.call("_update_turn_ui")
	battle.set_process(true)
	_check(actions.shove(allies[0], enemies[0]) and actions.is_victory() and battle.get("_victory_waiting")
		and not battle.get("_last_kill_slowmo"), "낙사로 이기면 떨어지기 전까지 승리 대기만 잡고 슬로우모션은 아직 시작하지 않는다")
	await process_frame
	_check(not hud.get_node("Result").visible, "떨어지기를 기다리는 동안 결과 창을 열지 않는다")
	var fall_slowed: bool = await _wait_for(func() -> bool: return battle.get("_last_kill_slowmo"), 1.0)
	_check(fall_slowed and battle.get("_victory_waiting"), "떨어지기 시작하면 슬로우모션이 나온다: %s, 잔상 %d" % [fall_slowed, _ghosts(battle.hit_effects).size()])
	battle.call("_cancel_victory_wait")
	actions.grid.pits.erase(Vector2i(7, 5))

	# 3. 공격이 아닌 처치(적 턴 시작 화상 틱) + 적 턴 4배속 충돌 처리 및 1.0초 후 복귀.
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	allies = units.filter(func(u: CombatUnit) -> bool: return u.is_ally)
	enemies = units.filter(func(u: CombatUnit) -> bool: return not u.is_ally)
	ScriptedDice.arrange_turns(turns, units, allies)
	for index: int in range(1, enemies.size()):
		enemies[index].hit_points = 0
	var burn_enemy: CombatUnit = enemies[0]
	burn_enemy.hit_points = 1
	actions.apply_status(allies[0], burn_enemy, "burn")
	actions.dice = ScriptedDice.new([1], [4]).then_seeded()
	battle.set("_enemy_turn_running", true)
	await process_frame
	battle.set_process(true)
	turns.turn_started.emit(burn_enemy)
	await process_frame
	_check(actions.is_over() and actions.is_victory() and battle.get("_last_kill_slowmo")
		and absf(Engine.time_scale - 0.2) < 0.001
		and absf(float(battle.call("_desired_time_scale")) - 0.2) < 0.001
		and not hud.get_node("Result").visible,
		"적 턴 화상 틱으로 마지막 적이 쓰러져도 4배속 대신 0.2배속 슬로우모션이 나오고 결과 창을 숨긴다(#799)")
	await create_timer(0.5, false, false, true).timeout
	_check(battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 0.2) < 0.001,
		"슬로우모션 중간(0.5초)에는 0.2배속을 유지한다(#799)")
	var slowmo_ended: bool = await _wait_for(func() -> bool: return not battle.get("_last_kill_slowmo"), 2.0)
	_check(slowmo_ended and absf(Engine.time_scale - 1.0) < 0.001,
		"슬로우모션은 1.0초 뒤 끝나고 1.0배속으로 돌아온다(#799)")
	battle.set("_enemy_turn_running", false)
	var burn_victory: bool = await _wait_for(func() -> bool:
		return not battle.get("_victory_waiting") and hud.get_node("Result").visible, 2.0)
	_check(burn_victory and hud.result_label.text == "승리" and absf(Engine.time_scale - 1.0) < 0.001,
		"화상 처치 슬로우모션 종료 뒤 평소 속도와 승리 결과 화면으로 돌아온다(#799)")

	# 4. 절대성공 공격으로 마지막 적 처치: 굴림 연출(#488)은 1.0배속 그대로이고, 처치 뒤에 슬로우모션이 나온다.
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	allies = units.filter(func(u: CombatUnit) -> bool: return u.is_ally)
	enemies = units.filter(func(u: CombatUnit) -> bool: return not u.is_ally)
	var warrior: CombatUnit = allies[0]
	var target: CombatUnit = enemies[0]
	for index: int in range(1, enemies.size()):
		enemies[index].hit_points = 0
	warrior.cell = Vector2i(4, 4)
	target.cell = Vector2i(5, 4)
	target.hit_points = 1
	target.reaction_left = 0
	ScriptedDice.arrange_turns(turns, units, [warrior, allies[1], target])
	battle.set_process(true)
	warrior.absolute_faces[CombatUnit.Ability.STRENGTH] = 3
	actions.dice = ScriptedDice.new([20, 1], ScriptedDice.attack_sides(warrior) + ScriptedDice.damage_sides(warrior)).then_seeded()
	battle.call("_update_turn_ui")
	var dice_view: CombatDiceRollView = battle.get_node("UI/DiceRollView") as CombatDiceRollView
	var roll_scale_seen: Array[float] = []
	var attack_done: Array[bool] = [false]
	var run_attack: Callable = func() -> void:
		await actions.attack(warrior, target)
		attack_done[0] = true
	run_attack.call()
	await _wait_for(func() -> bool:
		if dice_view.visible and target.hit_points > 0:
			roll_scale_seen.append(Engine.time_scale)
		return attack_done[0], 4.0)
	_check(not roll_scale_seen.is_empty() and roll_scale_seen.all(func(s: float) -> bool: return absf(s - 1.0) < 0.001),
		"절대성공 굴림 연출 중에는 평소 속도(1.0배속)를 유지한다(#488, #799)")
	_check(target.hit_points == 0 and battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 0.2) < 0.001,
		"절대성공 굴림과 피해가 끝나 마지막 적이 쓰러진 뒤에 0.2배속 슬로우모션이 나온다(#799)")
	var abs_victory: bool = await _wait_for(func() -> bool:
		return not battle.get("_victory_waiting") and hud.get_node("Result").visible, 3.0)
	_check(abs_victory and not battle.get("_last_kill_slowmo") and absf(Engine.time_scale - 1.0) < 0.001,
		"절대성공 마지막 처치 슬로우모션 뒤 평소 속도와 승리 결과 화면으로 돌아온다(#799)")
	battle.set_process(false)
	actions.dice = saved_dice


## 스킬 효과(#634). 신호를 직접 보내 전투 장면의 연결을 본다.
func _test_skill_effects() -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var effects: Node = battle.get_node_or_null("HitEffects")
	_check(effects != null, "스킬 효과 시험: HitEffects 노드가 있다")
	if effects == null:
		return
	var shader: Material = load("res://scenes/combat/art/pixel_art.tres")
	var caster: CombatUnit = units[0]
	actions.self_used.emit(caster, "holy_veil")
	await process_frame
	var shield: Array[Node] = _sprites(effects)
	_check(shield.size() == 1 and shield[0].material == shader and absf(shield[0].scale.x - 0.5) < 0.001,
		"성스러운 장막은 pixel_art 재질의 0.5배 효과 하나를 만든다")
	_check_effect_fps(shield[0] as AnimatedSprite2D if shield.size() == 1 else null,
		"스킬 효과 속도는 전체 속도 계수를 따른다(#811)")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	_check(effects.get_child_count() == 0, "방어막 효과는 한 번 재생하고 사라진다")
	actions.healed.emit(caster, 3)
	await process_frame
	var heal: Array[Node] = _sprites(effects)
	_check(heal.size() == 1 and heal[0].material == shader and absf(heal[0].scale.x - 0.5) < 0.001,
		"회복(숨 고르기·물약)은 pixel_art 재질의 0.5배 효과 하나를 만든다")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	var buffed: int = 0
	for unit: CombatUnit in units:
		if unit.is_ally and unit.hit_points > 0:
			unit.battle_cry_source = caster
			buffed += 1
	actions.self_used.emit(caster, "battle_cry")
	await process_frame
	_check(buffed >= 2 and _sprites(effects).size() == buffed,
		"전투의 함성은 시전자의 함성을 받은 아군마다 효과를 만든다: %d/%d" % [_sprites(effects).size(), buffed])
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	for unit: CombatUnit in units:
		unit.battle_cry_source = null
	var map: TileMapLayer = battle.get("map")
	var neighbors: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var leftmost: Vector2i = neighbors[0]
	var rightmost: Vector2i = neighbors[0]
	for step: Vector2i in neighbors:
		var screen_x: float = map.map_to_local(caster.cell + step).x
		if screen_x < map.map_to_local(caster.cell + leftmost).x:
			leftmost = step
		if screen_x > map.map_to_local(caster.cell + rightmost).x:
			rightmost = step
	actions.swept.emit(caster, caster.cell + leftmost, false, false)
	await process_frame
	var left_trail: Array[Node] = _sprites(effects)
	_check(left_trail.size() == 1 and left_trail[0].material == shader and left_trail[0].flip_h,
		"왼쪽 정면의 휩쓸기 궤적은 pixel_art 재질로 좌우를 뒤집는다")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	actions.swept.emit(caster, caster.cell + rightmost, false, false)
	await process_frame
	var right_trail: Array[Node] = _sprites(effects)
	_check(right_trail.size() == 1 and not right_trail[0].flip_h, "오른쪽 정면의 궤적은 뒤집지 않는다")
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	var below: Vector2i = neighbors[0]
	var above: Vector2i = neighbors[0]
	for step: Vector2i in neighbors:
		if map.map_to_local(caster.cell + step).y > map.map_to_local(caster.cell + below).y:
			below = step
		if map.map_to_local(caster.cell + step).y < map.map_to_local(caster.cell + above).y:
			above = step
	actions.swept.emit(caster, caster.cell + below, false, false)
	await process_frame
	var front: Array[Node] = _sprites(effects)
	var front_path: String = front[0].sprite_frames.get_frame_texture(&"play", 0).resource_path if front.size() == 1 else ""
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	actions.swept.emit(caster, caster.cell + above, false, false)
	await process_frame
	var back: Array[Node] = _sprites(effects)
	var back_path: String = back[0].sprite_frames.get_frame_texture(&"play", 0).resource_path if back.size() == 1 else ""
	await _wait_for(func() -> bool: return effects.get_child_count() == 0, 1.0)
	_check("sweep_front" in front_path and "sweep_back" in back_path, "화면 아래쪽 정면은 앞 궤적, 위쪽 정면은 뒤 궤적: %s / %s" % [front_path, back_path])
	Engine.time_scale = 4.0
	var started: int = Time.get_ticks_msec()
	actions.self_used.emit(caster, "holy_veil")
	await process_frame
	while effects.get_child_count() > 0 and Time.get_ticks_msec() - started < 2000:
		await process_frame
	var fast_msec: int = Time.get_ticks_msec() - started
	Engine.time_scale = 1.0
	_check(fast_msec < 200, "4배속에서는 1배속 방어막 길이보다 짧은 실제 시간에 끝난다: %dms" % fast_msec)
	await create_timer(0.1).timeout
	var turn_actions: int = battle.get("_turn_actions")
	battle.set("_turn_actions", 0)
	battle.set("_replay_actions", 1)
	actions.self_used.emit(caster, "holy_veil")
	actions.self_used.emit(caster, "battle_cry")
	actions.healed.emit(caster, 2)
	actions.swept.emit(caster, caster.cell + rightmost, false, false)
	await process_frame
	_check(effects.get_child_count() == 0, "이어하기 재실행 중에는 스킬 효과를 만들지 않는다")
	battle.set("_replay_actions", 0)
	battle.set("_turn_actions", turn_actions)
	var temporary: CombatUnit = CombatUnit.new()
	battle.get_node("Units").add_child(temporary)
	actions.healed.emit(temporary, 2)
	await process_frame
	temporary.free()
	var skill_cleared: bool = await _wait_effects_clear(effects)
	_check(skill_cleared, "효과 도중 유닛이 해제되어도 정리된다")


## 바위벽은 땅에서 솟고, 무너지면 기둥 색의 큰 돌 조각이 흩어진다. 판정은 세운 순간부터 완성된 벽을 쓴다.
func _check_wall_rise_and_break(actions: CombatActions, actor: CombatUnit, cell: Vector2i, map: CombatMap) -> void:
	var pixel_art: Material = load("res://scenes/combat/art/pixel_art.tres")
	var wall: CombatGrid.Prop = actions.props.place_wall(actor, cell)
	var sprite: Sprite2D = map.prop_marker(wall).get_node("Sprite") as Sprite2D
	var buried: float = map._prop_sinks.get(wall, 0.0)
	_check(buried > 0.0 and sprite.material != pixel_art and actions.grid.is_blocked(cell), "세운 바위벽은 땅에 묻힌 채 시작하고 칸은 바로 막힌다")
	_check(map._prop_effects.size() == 1 and "/wall_rise/" in _effect_path(map._prop_effects[0]), "바위벽이 솟을 때 흙이 튄다")
	actions.changed.emit()
	sprite = map.prop_marker(wall).get_node("Sprite") as Sprite2D
	_check(sprite.material != pixel_art, "솟는 중에 표시를 다시 그려도 이어서 솟는다")
	await _wait_for(func() -> bool: return not map._prop_sinks.has(wall) and map._prop_effects.is_empty(), 2.0)
	sprite = map.prop_marker(wall).get_node("Sprite") as Sprite2D
	_check(map._prop_sinks.is_empty() and sprite.material == pixel_art, "다 솟으면 다른 소품과 같은 재질로 돌아온다")
	_check(sprite.texture.resource_path.ends_with("/props/rock_wall.png"), "온전한 바위벽에는 새 금이 없다")
	wall.hit_points -= 1
	actions.changed.emit()
	for act: int in [1, 2, 3]:
		map.art_act = act
		map.show_props(actions.get_props())
		sprite = map.prop_marker(wall).get_node("Sprite") as Sprite2D
		_check(sprite.texture.resource_path.ends_with("/props/%srock_wall_cracked.png" % ("" if act == 1 else "act%d/" % act)),
			"%d막의 깎인 바위벽은 그 막의 금 간 그림이다: %s" % [act, sprite.texture.resource_path])
	map.art_act = 1
	map.animate_prop(wall, null, func() -> bool: return true)
	_check("rock_wall_cracked" in (map.get_node("PropAnimation/Sprite") as Sprite2D).texture.resource_path, "깎인 바위벽은 맞아 흔들리는 동안에도 금이 가 있다")
	await _wait_for(func() -> bool: return not map.has_node("PropAnimation"), 2.0)
	actions.changed.emit()
	map.fade_in_front_of(cell - Vector2i.ONE)
	var faded: float = map.prop_marker(wall).modulate.a
	map.restore_faded()
	_check(faded > CombatMap.OCCLUDER_ALPHA and faded < 1.0, "뒤 칸을 가린 바위벽은 다른 장식보다 덜 흐려져 막힌 칸으로 읽힌다")
	actions.props.remove(wall)
	_check(map._prop_effects.size() == 1 and "/wall_break/" in _effect_path(map._prop_effects[0]) and map.prop_marker(wall) == null,
		"무너진 바위벽은 사라지고 큰 돌 조각이 흩어진다")
	await _wait_for(func() -> bool: return map._prop_effects.is_empty(), 2.0)
	_check(map._prop_effects.is_empty(), "바위벽 파편은 한 번 재생하고 사라진다")


func _effect_path(effect: Node) -> String:
	return (effect.get_child(0) as AnimatedSprite2D).sprite_frames.get_frame_texture(&"play", 0).resource_path


func _test_prop_impacted_presentation() -> void:
	battle.set_process(false)
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var stage_units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	ScriptedDice.arrange_turns(turns, stage_units, stage_units.filter(func(u: CombatUnit) -> bool: return u.is_ally))
	var actor: CombatUnit = turns.current_unit
	var prop_map: CombatMap = battle.get("map") as CombatMap
	var prop_effects: Array = prop_map.get("_prop_effects")
	var prop_cells: Array[Vector2i] = actions.grid.empty_bordering_cells(actor.cell)
	_check(not prop_cells.is_empty(), "상자 충돌 테스트용 인접 빈 칸이 있다")
	if prop_cells.is_empty():
		return
	var prop_cell: Vector2i = prop_cells[0]
	var crate: CombatGrid.Prop = actions.create_prop(prop_cell, "crate")
	actions.dice = CombatDice.new()
	actions.dice.seed = 42
	var ok: bool = await actions.attack_prop(actor, crate)
	_check(ok and prop_effects.size() == 1, "평소 상자 타격은 prop_impacted를 통해 맵 충돌 효과를 만든다")
	var debris: AnimatedSprite2D = prop_effects[0].get_child(0) as AnimatedSprite2D if prop_effects.size() == 1 else null
	var debris_path: String = debris.sprite_frames.get_frame_texture(&"play", 0).resource_path if debris != null else ""
	_check("/wood_" in debris_path and debris.material == load("res://scenes/combat/art/pixel_art.tres"),
		"상자 타격 파편은 나무 파편 그림이다(#1047): %s" % debris_path)
	await _wait_for(func() -> bool: return prop_effects.is_empty(), CombatPresentation.duration(0.4) + 0.5)
	if crate.hit_points == 0:
		actions.floor_loot.clear()
		crate = actions.create_prop(prop_cell, "crate")
	var turn_actions: int = battle.get("_turn_actions")
	battle.set("_turn_actions", 0)
	battle.set("_replay_actions", 1)
	actor.action_left = 1
	var replayed: bool = await actions.attack_prop(actor, crate)
	await process_frame
	_check(replayed and prop_effects.is_empty(), "이어하기 재실행 중에는 prop_impacted 충돌 효과를 만들지 않는다")
	var wall_cell: Vector2i = actions.grid.empty_bordering_cells(actor.cell)[0]
	var replayed_wall: CombatGrid.Prop = actions.props.place_wall(actor, wall_cell)
	_check(prop_effects.is_empty() and prop_map._prop_sinks.is_empty(), "이어하기 재실행 중에 세운 바위벽은 솟는 연출 없이 바로 선다")
	actions.grid.props.erase(replayed_wall)
	battle.set("_replay_actions", 0)
	battle.set("_turn_actions", turn_actions)
	await _check_wall_rise_and_break(actions, actor, wall_cell, prop_map)
	actions.grid.props.clear()
	actions.floor_loot.clear()


func _check_effect_fps(sprite: AnimatedSprite2D, message: String) -> void:
	_check(sprite != null and absf(sprite.sprite_frames.get_animation_speed(&"play") - CombatPresentation.fps(24.0)) < 0.001,
		message)


func _wait_effects_clear(effects: Node) -> bool:
	return await _wait_for(func() -> bool: return effects.get_child_count() == 0, CombatPresentation.duration(0.4) + 0.5)


func _sprites(effects: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in effects.get_children():
		if child is AnimatedSprite2D:
			found.append(child)
	return found


func _ghosts(effects: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in effects.get_children():
		if child is Sprite2D:
			found.append(child)
	return found


func _wait_for(predicate: Callable, seconds: float) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await create_timer(0.02, true, false, true).timeout
	return false


func _popups() -> Array[CombatPopup]:
	return (battle.get("presentation") as CombatPresentation).feedback_popups()


## 지금 그림이 실제로 차지하는 화면 자리(움직임과 커짐 포함, 별빛 제외).
func _drawn_rect(popup: CombatPopup) -> Rect2:
	return popup.get_global_transform_with_canvas() * popup.art_rect()


func _monitor() -> void:
	# 화면에 그려지는 모습을 본다. process_frame은 팝업과 유닛이 이번 프레임의 자리를 정하기 전이다.
	var late: LateFrame = LateFrame.new()
	late.process_priority = 1000
	root.add_child(late)
	while monitoring:
		await late.passed
		if not monitoring:
			return
		var popups: Array[CombatPopup] = _popups()
		popup_samples += popups.size()
		for index: int in range(popups.size()):
			var popup: CombatPopup = popups[index]
			popup_styles[popup.text] = [popup.kind]
			if not popup.visible or popup.modulate.a < 0.1:
				continue
			var rect: Rect2 = _drawn_rect(popup)
			var outside: String = "화면 밖: %s" % popup.text
			if not root.get_visible_rect().encloses(rect.grow(2)) and outside not in collisions:
				collisions.append(outside)
			var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
			for unit: CombatUnit in battle.get("units"):
				if unit.get_status_icons().is_empty():
					continue
				var status_rect: Rect2 = unit.get_status_area()
				var status_pair: String = "%s / %s 상태 아이콘" % [popup.text, unit.get_display_name()]
				if rect.grow(2).intersects(status_rect) and status_pair not in collisions:
					collisions.append(status_pair)
			for unit: CombatUnit in _covered_units(popup):
				var body: String = "%s / %s의 몸" % [popup.text, unit.get_display_name()]
				if body not in collisions:
					collisions.append(body)
			for panel: String in ["Round", "Progress", "OrderScroll", "UnitDetails/UnitPanel", "UnitDetails/AttackPreview", "Skills", "CombatLog", "EndTurn"]:
				var control: Control = hud.get_node(panel) as Control
				if control is Label and (not control.is_visible_in_tree() or (control as Label).text.is_empty()):
					continue
				var blocked: String = "%s / HUD %s" % [popup.text, panel]
				if rect.grow(2).intersects(control.get_global_rect()) and blocked not in collisions:
					collisions.append(blocked)
			for other_index: int in range(index):
				var other: CombatPopup = popups[other_index]
				var other_rect: Rect2 = _drawn_rect(other)
				var pair: String = "%s / %s" % [other.text, popup.text]
				if (other.modulate.a >= 0.1 and rect.intersects(other_rect)
					and pair not in collisions):
					collisions.append(pair)
