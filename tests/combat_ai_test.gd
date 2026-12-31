extends SceneTree
## AI 선택과 실제 장면 자동 진행·반응 대기·결과까지의 회귀 검사.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var logs: Array[String] = []

var checks: int = 0
var failures: int = 0
var fixtures: Array[Fixture] = []
var ai: CombatEnemyAi = CombatEnemyAi.new()
const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")


func _initialize() -> void:
	MonsterBaseline.apply()
	# 턴을 바로 넘기는 검사라 턴 종료 확인을 끈다. 확인 창은 pause_test가 본다.
	GameSettings.end_turn_check_enabled = false
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("Combat AI: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


## 만능팔은 대상인 아군 궁수가 힘 d6으로 한 번 내성굴림한다. 여기서는 장비 가감·방어 가산이 0이라 DC 13에 못 미친다.
func _pull_sides() -> Array[int]:
	return [6]


## 회전회오리는 시전자가 굴리지 않는다. 전사 민첩 d8 내성·피해 힘 d12, 궁수 민첩 d12 내성·피해 힘 d12 (#389, #528).
func _spin_sides() -> Array[int]:
	return [8, 12, 12, 12]


func _fixture(archer: bool = false) -> Fixture:
	var f: Fixture = Fixture.new()
	fixtures.append(f)
	for index: int in range(4):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = CombatUnit.Kind.WARRIOR if index % 2 == 0 else CombatUnit.Kind.ARCHER
		unit.is_ally = index < 2
		unit.cell = [Vector2i(5, 4), Vector2i(8, 8), Vector2i(4, 4), Vector2i(0, 0)][index]
		unit.hit_points = unit.get_max_hit_points()
		f.units.append(unit)
	var dice: CombatDice = CombatDice.new()
	dice.seed = 33
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(func(message: String) -> void: f.logs.append(message))
	f.turns.end_turn()
	f.turns.end_turn()
	if archer:
		f.turns.end_turn()
	for index: int in range(2):
		f.units[index].reaction_left = 0
	f.actions.dice.seed = 8
	_check(f.turns.current_unit == f.units[3 if archer else 2], "AI fixture 현재 적")
	return f


func _run() -> void:
	await _test_scrap_robot()
	await _test_scrap_robot_pull_priority()
	await _test_scrap_robot_pull_movement_and_combo()
	await _test_scrap_robot_spin_combos()
	await _test_scrap_robot_spin_height()
	await _test_scrap_robot_spin_reevaluation()
	await _test_mother()
	await _test_spiderling()
	await _test_fog_spider_definition()
	await _test_fog_spider_cycle()
	await _test_fog_spider_aim()
	await _test_fog_spider_fallbacks()
	await _test_warrior()
	await _test_ground_paths()
	await _test_poison_immunity()
	await _test_jump_attack()
	await _test_jump_priorities()
	await _test_jump_retreat_and_pull()
	await _test_archer()
	await _test_rock_walls()
	await _test_stealth_targets()
	await _test_stealth_area_skills()
	await _test_water_positions()
	await _test_oil_stand_up()
	await _test_reaction_pause()
	await _test_enemy_reactions()
	await _test_guards()
	await _test_scene()
	await _test_default_scene()
	for f: Fixture in fixtures:
		for connection: Dictionary in f.actions.logged.get_connections():
			f.actions.logged.disconnect(connection["callable"] as Callable)
		for connection: Dictionary in f.actions.reaction_requested.get_connections():
			f.actions.reaction_requested.disconnect(connection["callable"] as Callable)
		for unit: CombatUnit in f.units:
			unit.free()
	fixtures.clear()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat AI: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_ground_paths() -> void:
	for budget: int in [2, 6]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[2]
		actor.cell = Vector2i(0, 1)
		actor.movement_left = budget
		f.units[0].cell = Vector2i(3, 1)
		f.units[1].cell = Vector2i(9, 9)
		f.units[3].cell = Vector2i(9, 8)
		f.actions.grid.map_size = Vector2i(4, 4)
		# (2,1)로 가는 길은 (1,1)을 지나는 2걸음과 (1,3)으로 도는 4걸음뿐이다.
		f.actions.grid.blocked_cells = [Vector2i(1, 0), Vector2i(1, 2), Vector2i(2, 0), Vector2i(3, 2)]
		var destination: Vector2i = ai.approach_cell(actor, f.actions)
		_check(destination == Vector2i(2, 1), "장판 생성 전 기존 접근 목적지")
		_check(f.actions.create_ground(f.units[0], Vector2i(1, 1), "burn")
			and f.actions.create_ground(f.units[0], actor.cell, "burn"), "경로와 시작 칸에 장판 생성")
		# 돌아갈 이동력이 있으면 우회로가 먼저 지나는 공격 자리 (2,2)에서 멈춘다.
		if budget == 6:
			destination = Vector2i(2, 2)
		_check(ai.approach_cell(actor, f.actions) == destination, "장판을 지나면 목적지 그대로, 돌아가면 먼저 닿는 공격 자리")
		var walked: Array[Vector2i] = []
		f.actions.movement_animation = func(_unit: CombatUnit, cell: Vector2i) -> void: walked.append(cell)
		f.actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(actor))
		await ai.play_turn(actor, f.actions)
		var expected: Array[Vector2i] = [Vector2i(1, 1), destination]
		if budget == 6:
			expected = [Vector2i(0, 2), Vector2i(1, 3), destination]
		_check(walked == expected and actor.cell == destination and actor.movement_left == budget - expected.size(),
			"실제 AI는 이동력이 허용하면 우회해 첫 공격 자리에서 멈추고, 불가능하면 장판 통과")
		_check(actor.get_status_count("burn") == (1 if budget == 2 else 0) and actor.action_left == 0,
			"걷기의 장판 적용과 도착 후 공격을 유지하고 시작 장판에서 별도 탈출하지 않음")
	# 2026-12-26 피드백: 장판을 도는 거미가 대상 옆 (5,6)을 지나쳐 장판 위 (6,5)까지 걸어간 뒤 공격했다.
	var around: Fixture = _fixture()
	var spider: CombatUnit = around.units[2]
	spider.kind = CombatUnit.Kind.SPIDERLING
	spider.hit_points = 1
	spider.cell = Vector2i(9, 8)
	around.units[0].cell = Vector2i(5, 5)
	around.units[1].cell = Vector2i(0, 0)
	around.units[3].cell = Vector2i(6, 6)
	for x: int in range(6, 9):
		for y: int in range(4, 7):
			around.actions.create_ground(around.units[0], Vector2i(x, y), "burn")
	around.actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(spider))
	await ai.play_turn(spider, around.actions)
	_check(spider.cell == Vector2i(5, 6) and spider.action_left == 0,
		"장판을 도는 길에서 처음 닿는 공격 자리에 멈춰 공격: %s" % [spider.cell])
	# 개미지옥에서 출발하면 이동력이 절반(6 → 3)이라, 우회로 위의 공격 자리가 이동력 밖이면 고르지 않는다.
	var pit: Fixture = _fixture()
	pit.units[0].cell = Vector2i(2, 3)
	pit.units[1].cell = Vector2i(9, 9)
	pit.units[2].cell = Vector2i(5, 5)
	pit.actions.grid.blocked_cells = [Vector2i(4, 4), Vector2i(3, 5), Vector2i(7, 5)]
	pit.actions.grounds.place_sand(pit.units[0], Vector2i(5, 4), "antlion")
	_check(pit.actions.can_move(pit.units[2], ai.approach_cell(pit.units[2], pit.actions)),
		"개미지옥에서 출발해도 걸어서 닿는 칸을 고름: %s" % [ai.approach_cell(pit.units[2], pit.actions)])
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[2]
	actor.cell = Vector2i.ZERO
	f.units[0].cell = Vector2i(9, 9)
	f.units[1].cell = Vector2i(9, 8)
	f.units[3].cell = Vector2i(9, 7)
	f.actions.grid.map_size = Vector2i(5, 3)
	# (1,1)이 막혀 (1,0)을 피하려면 (0,1)·(1,2)로 한 걸음 더 돌아야 한다.
	f.actions.grid.blocked_cells = [Vector2i(1, 1)]
	var grounds: Array[Vector2i] = [Vector2i(1, 0), Vector2i(4, 0)]
	actor.movement_left = 4
	var hurried: Array[Vector2i] = f.actions.grid.path_to(actor, Vector2i(4, 0), grounds)
	_check(hurried.size() == 4 and Vector2i(1, 0) in hurried,
		"합류점까지 짧지만 위험한 경로도 보존하여 이동력 안에 목적지에 도착")
	actor.movement_left = 6
	var detour: Array[Vector2i] = f.actions.grid.path_to(actor, Vector2i(4, 0), grounds)
	_check(detour.size() == 5 and Vector2i(1, 0) not in detour and detour.back() == Vector2i(4, 0),
		"목적지 장판이 불가피해도 중간 장판을 덜 밟는 경로 선택")
	for obstacle: String in ["낭떠러지", "막힌 칸", "오를 수 없는 높이"]:
		f.actions.grid.pits.assign([Vector2i(0, 1)] if obstacle == "낭떠러지" else [])
		f.actions.grid.blocked_cells.assign([Vector2i(1, 1), Vector2i(0, 1)] if obstacle == "막힌 칸" else [Vector2i(1, 1)])
		f.actions.grid.heights[Vector2i(0, 1)] = 2 if obstacle == "오를 수 없는 높이" else 0
		_check(f.actions.grid.path_to(actor, Vector2i(4, 0), grounds).size() == 4,
			"장판을 피하려고 %s을(를) 통과하지 않음" % obstacle)
	actor.is_ally = true
	_check(f.actions.create_ground(f.units[3], Vector2i(1, 0), "burn"), "아군 이동 검사용 장판")
	var walked: Array[Vector2i] = []
	f.actions.movement_animation = func(_unit: CombatUnit, cell: Vector2i) -> void: walked.append(cell)
	f.actions.grid.blocked_cells.clear()
	f.actions.grid.pits.clear()
	f.actions.grid.heights.clear()
	await f.actions.move_to(actor, Vector2i(4, 0))
	_check(walked.size() == 4 and Vector2i(1, 0) in walked and actor.get_status_count("burn") == 1,
		"아군 이동은 미리보기와 같은 기존 최단 경로와 장판 적용을 유지")
	var stationary: Fixture = _fixture()
	actor = stationary.units[2]
	_check(stationary.actions.create_ground(stationary.units[0], actor.cell, "burn"), "제자리 공격 검사용 장판")
	stationary.actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(actor))
	await ai.play_turn(actor, stationary.actions)
	_check(actor.cell == Vector2i(4, 4) and actor.movement_left == 6 and actor.action_left == 0,
		"장판 위에서도 이미 공격할 수 있으면 별도 이탈 없이 공격")


func _test_poison_immunity() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[2]
	actor.kind = CombatUnit.Kind.MOTHER_SPIDER
	actor.cell = Vector2i.ZERO
	f.units[0].cell = Vector2i(9, 9)
	f.units[1].cell = Vector2i(9, 8)
	f.units[3].cell = Vector2i(9, 7)
	f.actions.grid.map_size = Vector2i(5, 2)
	f.actions.grounds.add(f.units[0], Vector2i(1, 0), "fog", 6)
	var walked: Array[Vector2i] = []
	f.actions.movement_animation = func(_unit: CombatUnit, cell: Vector2i) -> void: walked.append(cell)
	f.logs.clear()
	actor.movement_left = 6
	await f.actions.move_to(actor, Vector2i(4, 0))
	_check(walked.size() == 4 and Vector2i(1, 0) in walked and actor.get_status_count("poison") == 0
		and not f.logs.any(func(line: String) -> bool: return "독" in line),
		"독 면역은 독안개 장판 칸을 비용 0으로 보고 곧게 지나가며 독과 그 로그가 없음")
	actor.cell = Vector2i(1, 0)
	f.logs.clear()
	f.actions.status_clock.on_turn_started(actor)
	_check(actor.get_status_count("poison") == 0 and not f.logs.any(func(line: String) -> bool: return "독" in line),
		"독 면역은 턴 시작에 독안개 장판 위에 있어도 독과 그 로그가 없음")
	_check(f.actions.create_ground(f.units[0], Vector2i(3, 0), "burn"), "독 면역 검사용 불 장판")
	actor.cell = Vector2i.ZERO
	actor.movement_left = 6
	walked.clear()
	await f.actions.move_to(actor, Vector2i(4, 0))
	_check(walked.size() == 4 and Vector2i(3, 0) not in walked and actor.get_status_count("burn") == 0,
		"독 면역도 불 장판은 기존대로 피함(걸음 수가 같은 대각선 길로 비켜 감)")
	_check(f.actions.apply_status(f.units[0], actor, "burn") and not f.actions.apply_status(f.units[0], actor, "poison"),
		"화상은 면역이 아니고 독만 면역")
	actor.kind = CombatUnit.Kind.SPIDERLING
	_check(actor.is_poison_immune() and not f.units[3].is_poison_immune() and not f.units[0].is_poison_immune(),
		"새끼·엄마 거미만 독 면역 속성을 가짐")
	f.actions.grounds.clear()
	f.actions.grounds.add(f.units[0], Vector2i(2, 0), "fog", 6)
	actor.cell = Vector2i.ZERO
	actor.movement_left = 6
	walked.clear()
	f.logs.clear()
	await f.actions.move_to(actor, Vector2i(4, 0))
	_check(walked.size() == 4 and Vector2i(2, 0) in walked, "독 면역은 독안개 칸도 비용 0으로 보고 곧게 지나감")
	actor.cell = Vector2i(2, 0)
	f.actions.grounds.apply_fog(actor, true)
	f.actions.status_clock.on_turn_started(actor)
	_check(actor.get_status_count("poison") == 0 and not f.logs.any(func(line: String) -> bool: return "독" in line),
		"독 면역은 독안개에 들어서거나 그 위에서 턴을 시작해도 내성굴림·독·로그가 없음")


func _test_jump_attack() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[2]
	actor.cell = Vector2i.ZERO
	f.units[0].cell = Vector2i(2, 0)
	f.units[1].cell = Vector2i(6, 0)
	f.units[3].cell = Vector2i(9, 9)
	f.actions.grid.map_size = Vector2i(7, 1)
	f.actions.grid.heights = {Vector2i(1, 0): 2, Vector2i(2, 0): 2}
	f.actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(actor))
	_check(ai.approach_cell(actor, f.actions) == Vector2i(1, 0),
		"걸어서 오를 수 없는 높이2 공격 위치를 점프 접근 후보로 선택")
	await ai.play_turn(actor, f.actions)
	_check(actor.cell == Vector2i(1, 0) and actor.movement_left == 3
		and actor.bonus_action_left == 0 and actor.action_left == 0,
		"적 AI는 공용 점프 비용을 쓰고 착지 후 같은 높이 대상을 공격")
	_check(f.logs.any(func(message: String) -> bool: return "점프:" in message),
		"AI 점프는 실제 CombatActions 실행 경로를 사용")


func _test_jump_priorities() -> void:
	for heal: bool in [false, true]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[2]
		actor.cell = Vector2i.ZERO
		f.units[0].cell = Vector2i(2, 0)
		f.units[1].cell = Vector2i(6, 0)
		f.units[3].cell = Vector2i(9, 9)
		f.actions.grid.map_size = Vector2i(7, 1)
		f.actions.grid.heights = {Vector2i(1, 0): 2, Vector2i(2, 0): 2}
		actor.hit_points = 6 if heal else 12
		actor.bonus_action_left = 1 if heal else 0
		f.actions.dice = ScriptedDice.new([10], [10]) if heal else ScriptedDice.new([], [])
		await ai.play_turn(actor, f.actions)
		_check(actor.cell == Vector2i.ZERO and actor.bonus_action_left == 0
			and actor.action_left == 1 and actor.movement_left == 6 and actor.hit_points == 12,
			"회복을 우선하거나 보조 행동이 이미 소진됐으면 점프하지 않음")
		_check(actor.second_wind_left == (0 if heal else 1)
			and not f.logs.any(func(message: String) -> bool: return "점프:" in message),
			"기존 회복 우선순위와 횟수 소비를 유지하고 점프를 추가 소비하지 않음")
	var walking: Fixture = _fixture()
	var actor: CombatUnit = walking.units[2]
	actor.cell = Vector2i.ZERO
	walking.units[0].cell = Vector2i(2, 0)
	walking.units[1].cell = Vector2i(6, 0)
	walking.units[3].cell = Vector2i(9, 9)
	walking.actions.grid.map_size = Vector2i(7, 2)
	# 대상(높이 3)을 칠 수 있는 칸은 높이 2인 (1,0)뿐이다. 점프하거나 높이 1인 칸을 거쳐 2걸음으로 간다.
	walking.actions.grid.heights = {Vector2i(1, 0): 2, Vector2i(2, 0): 3,
		Vector2i(0, 1): 1, Vector2i(1, 1): 1}
	walking.actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(actor))
	await ai.play_turn(actor, walking.actions)
	_check(actor.cell == Vector2i(1, 0) and actor.movement_left == 4 and actor.bonus_action_left == 1
		and not walking.logs.any(func(message: String) -> bool: return "점프:" in message),
		"같은 목적지로 이번 턴에 걸어서 갈 수 있으면 우회 경로로 걷고 보조 행동 보존")
	var danger: Fixture = _fixture()
	actor = danger.units[2]
	actor.cell = Vector2i.ZERO
	danger.units[0].cell = Vector2i(3, 0)
	danger.units[1].cell = Vector2i(9, 9)
	danger.units[3].cell = Vector2i(9, 8)
	danger.actions.grid.map_size = Vector2i(4, 1)
	danger.actions.grid.heights = {Vector2i.ZERO: 3}
	danger.actions.grid.pits = [Vector2i(1, 0)]
	danger.actions.dice = ScriptedDice.new([], [])
	_check(danger.actions.jump_cells(actor).has(Vector2i(2, 0))
		and ai.approach_cell(actor, danger.actions) == Vector2i.ZERO,
		"규칙상 가능한 낙하 차3 착지도 AI 접근 후보에서는 제외")
	await ai.play_turn(actor, danger.actions)
	_check(actor.cell == Vector2i.ZERO and actor.hit_points == 12 and actor.bonus_action_left == 1,
		"위험한 점프밖에 없으면 원점과 HP·보조 행동 보존")


func _test_jump_retreat_and_pull() -> void:
	var retreat: Fixture = _fixture(true)
	var archer: CombatUnit = retreat.units[3]
	archer.cell = Vector2i(1, 0)
	retreat.units[0].cell = Vector2i.ZERO
	retreat.units[1].cell = Vector2i(9, 9)
	retreat.units[2].cell = Vector2i(9, 8)
	retreat.actions.grid.map_size = Vector2i(4, 1)
	retreat.actions.grid.heights = {Vector2i(2, 0): 2, Vector2i(3, 0): 2}
	retreat.actions.dice = ScriptedDice.new([1, 1], ScriptedDice.attack_sides(archer, 2))
	_check(retreat.actions.jump_cells(archer).has(Vector2i(2, 0)), "걸어서 못 오르는 뒤 칸도 점프로는 갈 수 있음")
	await ai.play_turn(archer, retreat.actions)
	_check(archer.cell == Vector2i(1, 0) and archer.movement_left == 6 and archer.bonus_action_left == 1
		and archer.action_left == 0 and archer.disengage_left == 2 and not archer.disengaged
		and retreat.actions.last_attack.mode == CombatChecks.RollMode.DISADVANTAGE,
		"걸어서 후퇴할 칸이 없으면 뛸 수 있는 칸이 있어도 점프하지 않고 제자리에서 불리로 쏨")
	var pulled: Fixture = _fixture()
	var boss: CombatUnit = pulled.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	ScriptedDice.start_turn(boss)
	boss.cell = Vector2i.ZERO
	pulled.units[0].cell = Vector2i(3, 0)
	pulled.units[1].cell = Vector2i(9, 9)
	pulled.units[3].cell = Vector2i(9, 8)
	pulled.actions.grid.map_size = Vector2i(4, 1)
	pulled.actions.grid.heights = {Vector2i(1, 0): 2, Vector2i(2, 0): 2, Vector2i(3, 0): 2}
	pulled.actions.dice = ScriptedDice.new([1], [20])
	await ai.play_turn(boss, pulled.actions)
	_check(boss.cell == Vector2i(1, 0) and boss.movement_left == 3 and boss.bonus_action_left == 0
		and boss.action_left == 0 and boss.pull_cooldown == 2 and pulled.units[0].cell == Vector2i(2, 0),
		"보스는 점프로 만능팔 위치에 접근한 뒤 기존 끌기 우선순위를 유지")


func _test_scrap_robot() -> void:
	var normal: Fixture = _fixture()
	var boss: CombatUnit = normal.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 40
	ScriptedDice.start_turn(boss)
	normal.actions.dice = ScriptedDice.new([11, 5], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, normal.actions)
	_check(normal.units[0].hit_points == 1 and boss.action_left == 0
		and boss.bonus_action_left == 1 and boss.movement_left == 6,
		"일반 보스는 주변 아군에게 힘 d12+2 기본 공격 한 번")
	var overloaded: Fixture = _fixture()
	boss = overloaded.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 20
	ScriptedDice.start_turn(boss)
	overloaded.units[0].hit_points = 3
	overloaded.units[1].cell = Vector2i(6, 4)
	overloaded.actions.dice = ScriptedDice.new([11, 1, 10, 3], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss) + ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, overloaded.actions)
	_check(overloaded.units[0].hit_points == 0 and overloaded.units[1].hit_points == 1,
		"과부하 첫 행동으로 전투 불능 뒤 두 번째 행동 대상을 다시 선택")
	_check(boss.cell == Vector2i(5, 3) and boss.movement_left == 5
		and boss.action_left == 0 and boss.bonus_action_left == 1,
		"두 번째 행동에 주변 대상이 없으면 남은 이동으로 접근 후 공격")
	var distant: Fixture = _fixture()
	boss = distant.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 40
	boss.cell = Vector2i(9, 4)
	distant.units[0].cell = Vector2i(1, 4)
	distant.units[1].cell = Vector2i(0, 5)
	ScriptedDice.start_turn(boss)
	distant.actions.dice = ScriptedDice.new([], [])
	await ai.play_turn(boss, distant.actions)
	_check(boss.movement_left == 0 and boss.action_left == 1
		and CombatGrid.distance(boss.cell, distant.units[0].cell) == 2,
		"사거리 밖의 보스는 가장 가까운 아군에게 6칸만 접근")


func _test_scrap_robot_pull_priority() -> void:
	for nearby: Vector2i in [Vector2i(3, 4), Vector2i(6, 4)]:
		var f: Fixture = _fixture()
		var boss: CombatUnit = f.units[2]
		boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
		boss.hit_points = 45
		ScriptedDice.start_turn(boss)
		f.units[0].cell = nearby
		f.units[1].cell = Vector2i(7, 4)
		f.actions.dice = ScriptedDice.new([6], _pull_sides())
		await ai.play_turn(boss, f.actions)
		_check(f.units[1].cell == Vector2i(5, 4) and f.units[0].cell == nearby
			and f.units[0].hit_points == 11 and f.units[1].hit_points == 9,
			"2000은 주변 아군 공격과 거리2 대상보다 거리3 대상 만능팔을 우선")
		_check(boss.action_left == 0 and boss.movement_left == 6,
			"사거리 안 만능팔에 이동과 추가 공격을 쓰지 않음")


func _test_scrap_robot_pull_movement_and_combo() -> void:
	var moving: Fixture = _fixture()
	var boss: CombatUnit = moving.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	ScriptedDice.start_turn(boss)
	moving.units[0].cell = Vector2i(3, 4)
	moving.units[0].reaction_left = 1
	moving.units[1].cell = Vector2i(9, 4)
	moving.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		moving.actions.resolve_reaction(true)
	)
	# 기회 공격이 명중하면 괴력의 사내로 멈추므로(#434) 빗나가게 한다.
	moving.actions.dice = ScriptedDice.new([1, 6], ScriptedDice.attack_sides(moving.units[0], 1, "opportunity") + _pull_sides())
	await ai.play_turn(boss, moving.actions)
	_check(boss.cell == Vector2i(6, 4) and boss.movement_left == 4
		and moving.units[1].cell == Vector2i(7, 4), "주변 아군이 있어도 이동해서 사거리 3의 만능팔 실행")
	_check(boss.hit_points == 45 and moving.units[0].reaction_left == 0
		and moving.units[0].hit_points == 11, "만능팔을 위한 로봇 일반 이동은 아군 기회 공격을 받음")
	var stopped: Fixture = _fixture()
	boss = stopped.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	ScriptedDice.start_turn(boss)
	stopped.units[0].cell = Vector2i(3, 4)
	stopped.units[0].reaction_left = 1
	stopped.units[1].cell = Vector2i(9, 4)
	stopped.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		stopped.actions.resolve_reaction(true)
	)
	# 명중하면 괴력의 사내로 멈춘 로봇은 만능팔 대신 주변의 전사를 공격한다(절대실패 1로 빗나감).
	stopped.actions.dice = ScriptedDice.new([12, 5, 1], ScriptedDice.attack_sides(stopped.units[0], 1, "opportunity")
		+ ScriptedDice.damage_sides(stopped.units[0], "opportunity") + ScriptedDice.attack_sides(boss))
	await ai.play_turn(boss, stopped.actions)
	_check(boss.cell == Vector2i(4, 4) and boss.movement_left == 0 and boss.hit_points == 37
		and stopped.units[1].cell == Vector2i(9, 4) and boss.pull_cooldown == 0
		and boss.action_left == 0 and not stopped.actions.busy,
		"괴력의 사내로 멈춘 로봇은 그 칸에서 만능팔 없이 주변 아군을 공격하고 턴을 마침")
	var combo: Fixture = _fixture()
	boss = combo.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 22
	ScriptedDice.start_turn(boss)
	combo.units[0].cell = Vector2i(1, 1)
	combo.units[1].cell = Vector2i(7, 4)
	combo.actions.dice = ScriptedDice.new([6, 10, 3], _pull_sides() + ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, combo.actions)
	_check(combo.units[1].cell == Vector2i(5, 4) and combo.units[1].hit_points == 1
		and boss.action_left == 0, "과부하 첫 행동 만능팔 뒤 두 번째 행동으로 끌려온 아군 기본 공격")
	ScriptedDice.start_turn(boss)
	# 이동 6칸을 다 써도 치지 못하는 거리 8에 둔다.
	combo.units[0].cell = Vector2i(12, 12)
	combo.actions.grid.map_size = Vector2i(13, 13)
	combo.actions.dice = ScriptedDice.new([10, 2], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, combo.actions)
	_check(combo.units[1].hit_points == 0 and combo.units[0].hit_points == 11
		and boss.pull_cooldown == 1 and CombatGrid.distance(boss.cell, combo.units[0].cell) == 2, "만능팔 쉬는 턴에는 기본 공격과 접근을 수행")
	var unreachable: Fixture = _fixture()
	boss = unreachable.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	ScriptedDice.start_turn(boss)
	boss.cell = Vector2i(0, 0)
	unreachable.units[3].cell = Vector2i(9, 0)
	unreachable.units[0].cell = Vector2i(1, 0)
	# 이동 6칸 + 사거리 3칸보다 먼 거리 11에 둔다.
	unreachable.units[1].cell = Vector2i(11, 11)
	unreachable.actions.grid.map_size = Vector2i(12, 12)
	unreachable.actions.dice = ScriptedDice.new([12, 1], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, unreachable.actions)
	_check(boss.cell == Vector2i(0, 0) and boss.movement_left == 6
		and unreachable.units[0].hit_points == 4,
		"이번 턴 이동으로 만능팔 사거리에 못 들면 주변 아군을 기본 공격")


func _test_scrap_robot_spin_combos() -> void:
	var pull_basic: Fixture = _fixture()
	var boss: CombatUnit = pull_basic.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 25
	ScriptedDice.start_turn(boss)
	pull_basic.units[0].cell = Vector2i(1, 1)
	pull_basic.units[1].cell = Vector2i(7, 4)
	pull_basic.actions.dice = ScriptedDice.new([6, 10, 3], _pull_sides() + ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, pull_basic.actions)
	_check(pull_basic.units[1].cell == Vector2i(5, 4) and pull_basic.units[1].hit_points == 1
		and boss.action_left == 0, "3000 주변에 아무도 없는 과부하는 만능팔 뒤 끌려온 대상 기본 공격")
	var pull_spin: Fixture = _fixture()
	boss = pull_spin.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 25
	ScriptedDice.start_turn(boss)
	pull_spin.units[0].cell = Vector2i(3, 4)
	pull_spin.units[1].cell = Vector2i(7, 4)
	pull_spin.actions.dice = ScriptedDice.new([6, 1, 1, 1, 3], _pull_sides() + _spin_sides())
	await ai.play_turn(boss, pull_spin.actions)
	_check(pull_spin.units[0].hit_points == 4 and pull_spin.units[1].hit_points == 1
		and pull_spin.units[1].cell == Vector2i(5, 4) and boss.action_left == 0,
		"3000 한 명이 주변에 있는 과부하는 만능팔 뒤 두 명에게 회전회오리")
	var spin_twice: Fixture = _fixture()
	boss = spin_twice.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 25
	ScriptedDice.start_turn(boss)
	spin_twice.units[0].cell = Vector2i(3, 4)
	spin_twice.units[1].cell = Vector2i(5, 4)
	# 한 번에 5+2 피해라 두 번을 버티게 HP를 올린다.
	spin_twice.units[0].hit_points = 19
	spin_twice.units[1].hit_points = 17
	spin_twice.actions.dice = ScriptedDice.new([1, 1, 1, 1, 1, 1, 1, 1], _spin_sides() + _spin_sides())
	await ai.play_turn(boss, spin_twice.actions)
	_check(spin_twice.units[0].hit_points == 5 and spin_twice.units[1].hit_points == 3
		and boss.action_left == 0 and boss.pull_cooldown == 0,
		"3000 두 명이 주변에 있는 과부하는 만능팔 대신 회전회오리 두 번")
	_check(spin_twice.logs.filter(func(line: String) -> bool: return "회전회오리:" in line).size() == 2
		and boss.cell == Vector2i(4, 4) and boss.movement_left == 6,
		"회전회오리 두 번에 이동과 만능팔 쉬는 턴을 쓰지 않음")


func _test_scrap_robot_spin_height() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	f.units[0].cell = Vector2i(3, 4)
	f.units[1].cell = Vector2i(5, 4)
	f.actions.grid.heights[f.units[1].cell] = 2
	f.actions.dice = ScriptedDice.new([11, 1], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, f.actions)
	_check(f.units[0].hit_points == 4 and f.units[1].hit_points == 9
		and boss.action_left == 0 and boss.movement_left == 6,
		"높이2 대상을 제외한 로봇AI는 유효 대상 하나를 기본 공격하고 이동·제외 대상HP를 보존")
	_check(f.logs.filter(func(line: String) -> bool: return "회전회오리:" in line).is_empty(),
		"평면 주변 2명이어도 높이 제한 뒤 대상1명이면 AI는 회전회오리를 고르지 않음")


func _test_scrap_robot_spin_reevaluation() -> void:
	for survivors: int in [1, 0]:
		var f: Fixture = _fixture()
		var boss: CombatUnit = f.units[2]
		boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
		boss.hit_points = 25
		ScriptedDice.start_turn(boss)
		f.units[0].cell = Vector2i(3, 4)
		f.units[0].hit_points = 3
		f.units[1].cell = Vector2i(5, 4)
		f.units[1].hit_points = 22 if survivors == 1 else 3
		if survivors == 1:
			f.actions.dice = ScriptedDice.new([1, 1, 1, 1, 10, 1], _spin_sides() + ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
		else:
			f.actions.dice = ScriptedDice.new([1, 1, 1, 1], _spin_sides())
		await ai.play_turn(boss, f.actions)
		_check(f.units[0].hit_points == 0 and f.units[1].hit_points == (8 if survivors == 1 else 0),
			"첫 회전회오리 전투 불능 후 살아 있는 대상을 기준으로 다음 행동 선택")
		_check(f.logs.filter(func(line: String) -> bool: return "회전회오리:" in line).size() == 1
			and boss.action_left == (0 if survivors == 1 else 1),
			"주변에 한 명이면 기본 공격, 아군이 없으면 두 번째 행동을 중단")
		_check(f.actions.is_over() == (survivors == 0) and not f.actions.busy,
			"다중 대상 처리 후 전투 종료와 대기 상태를 갱신")


func _test_mother() -> void:
	var spawning: Fixture = _fixture()
	var mother: CombatUnit = spawning.units[2]
	mother.kind = CombatUnit.Kind.MOTHER_SPIDER
	mother.hit_points = 20
	ScriptedDice.start_turn(mother)
	spawning.actions.dice = ScriptedDice.new([1], [3])
	await ai.play_turn(mother, spawning.actions)
	_check(spawning.units.size() == 5 and mother.cell == Vector2i(4, 4)
		and mother.movement_left == 6 and mother.action_left == 0
		and mother.bonus_action_left == 1 and spawning.units[0].hit_points == 11,
		"아군이 주변에 있어도 빈 칸이 있는 엄마는 이동·공격 없이 새끼 낳기 우선")
	_check(spawning.turns.current_unit == mother
		and spawning.turns.is_turn_finished(spawning.units.back()), "새끼를 낳은 엄마 턴에 새끼가 끼어들지 않음")
	var blocked: Fixture = _fixture()
	mother = blocked.units[2]
	mother.kind = CombatUnit.Kind.MOTHER_SPIDER
	mother.hit_points = 20
	mother.cell = Vector2i.ZERO
	ScriptedDice.start_turn(mother)
	blocked.actions.grid.map_size = Vector2i(2, 2)
	blocked.units[0].cell = Vector2i(1, 0)
	blocked.units[1].cell = Vector2i(0, 1)
	blocked.units[1].hit_points = 7
	blocked.units[3].cell = Vector2i(9, 9)
	blocked.actions.dice = ScriptedDice.new([8, 1], ScriptedDice.attack_sides(mother) + ScriptedDice.damage_sides(mother))
	await ai.play_turn(mother, blocked.actions)
	_check(blocked.units.size() == 4 and blocked.units[1].hit_points == 2
		and blocked.units[0].hit_points == 11 and mother.action_left == 0,
		"빈 칸이 없는 엄마는 가장 가까운 대상 중 HP가 낮은 아군을 기본 공격")
	blocked.turns.end_turn()
	while blocked.turns.current_unit != mother:
		blocked.turns.end_turn()
	blocked.units[1].cell = Vector2i(1, 1)
	blocked.actions.dice = ScriptedDice.new([1], [1])
	await ai.play_turn(mother, blocked.actions)
	_check(blocked.units.size() == 5 and mother.movement_left == 6
		and blocked.units[0].hit_points == 11 and blocked.units[1].hit_points == 2,
		"다음 턴에 빈 칸이 생긴 엄마는 공격 대신 새끼 낳기로 복귀")
	var stunned: Fixture = _fixture()
	mother = stunned.units[2]
	mother.kind = CombatUnit.Kind.MOTHER_SPIDER
	ScriptedDice.start_turn(mother)
	mother.is_stunned = true
	stunned.actions.dice = ScriptedDice.new([])
	await ai.play_turn(mother, stunned.actions)
	_check(stunned.units.size() == 4 and mother.action_left == 1 and stunned.logs.is_empty(),
		"기절한 엄마의 AI는 새끼 낳기·이동·공격을 실행하지 않음")


func _fog_fixture(spider_cell: Vector2i, warrior_cell: Vector2i, archer_cell: Vector2i) -> Fixture:
	var f: Fixture = _fixture()
	var spider: CombatUnit = f.units[2]
	spider.kind = CombatUnit.Kind.FOG_SPIDER
	spider.hit_points = 12
	spider.cell = spider_cell
	f.units[0].cell = warrior_cell
	f.units[1].cell = archer_cell
	f.units[3].cell = Vector2i(9, 0)
	f.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void: f.actions.resolve_reaction(false))
	ScriptedDice.start_turn(spider)
	return f


func _next_turn(f: Fixture, unit: CombatUnit) -> void:
	f.turns.end_turn()
	while f.turns.current_unit != unit:
		f.turns.end_turn()


## 이번 턴에 깐 독안개(남은 4턴)가 center를 겨눈 영역인지. 로그에는 좌표가 없다.
func _fog_cast_at(f: Fixture, center: Vector2i) -> bool:
	var cells: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in f.actions.get_grounds():
		if ground.kind == "fog" and ground.turns_left == 4:
			cells.append(ground.cell)
	return cells == f.actions.grid.area_cells(center, CombatActionRules.AIM_RADII["fog"], false, false)


func _fog_logs(f: Fixture) -> Array[String]:
	var lines: Array[String] = []
	for line: String in f.logs:
		if "독안개 시전" in line:
			lines.append(line)
	return lines


func _test_fog_spider_definition() -> void:
	var f: Fixture = _fog_fixture(Vector2i(4, 4), Vector2i(5, 4), Vector2i(8, 8))
	var spider: CombatUnit = f.units[2]
	_check(spider.get_max_hit_points() == 12 and spider.get_armor_class() == 4 and spider.get_movement() == 6
		and spider.get_attack_bonus() == 3 and spider.get_damage_bonus() == 1 and spider.get_attack_range() == 1
		and spider.is_poison_immune() and not spider.is_boss() and spider.get_art_id() == "fog_spider",
		"독안개 거미의 HP·AC·이동력·공격·독 면역")
	_check(_ability_sides(spider) == [6, 6, 4, 4, 4, 8]
		and CombatActionRules.belongs_to(spider, "fog") and CombatActionRules.belongs_to(spider, "opportunity")
		and not CombatActionRules.belongs_to(f.units[0], "fog"), "독안개 거미의 능력치 주사위·스킬·기회 공격")
	_check(CombatUnit.with_subject_particle(spider.get_display_name()) == "독안개 거미가", "독안개 거미 이름 주격 조사")


func _ability_sides(unit: CombatUnit) -> Array[int]:
	var sides: Array[int] = []
	for ability: CombatUnit.Ability in CombatUnit.Ability.values():
		sides.append(unit.get_ability_sides(ability))
	return sides


## 두 곳 엇갈려 유지: 시전, 시전, 기본 공격, 기본 공격, 다시 시전 (지속 4 시전자 턴).
func _test_fog_spider_cycle() -> void:
	var f: Fixture = _fog_fixture(Vector2i(4, 4), Vector2i(5, 4), Vector2i(9, 9))
	var spider: CombatUnit = f.units[2]
	await ai.play_turn(spider, f.actions)
	_check(f.actions.fog_cast_count(spider) == 1 and f.actions.fog_cells(spider).size() == 9
		and spider.cell == Vector2i(4, 4) and spider.movement_left == 6 and spider.action_left == 0
		and _fog_logs(f).size() == 1 and _fog_cast_at(f, Vector2i(5, 4)),
		"첫 턴: 가장 가까운 아군 칸에 이동 없이 시전하고 시전 후 이동하지 않음, 전투 기록에 시전 줄")
	_next_turn(f, spider)
	await ai.play_turn(spider, f.actions)
	var casts: Array[String] = _fog_logs(f)
	_check(f.actions.fog_cast_count(spider) == 2 and casts.size() == 2 and _fog_cast_at(f, Vector2i(9, 9))
		and spider.cell == Vector2i(5, 5) and spider.movement_left == 5 and spider.action_left == 0,
		"둘째 턴: 장판 없는 아군(궁수)에게 사거리(4칸)까지 대각선으로 1칸 이동한 뒤 시전하고 정지")
	for hold: int in range(2):
		_next_turn(f, spider)
		var seen: int = f.logs.size()
		await ai.play_turn(spider, f.actions)
		_check(_fog_logs(f).size() == 2 and f.actions.fog_cast_count(spider) == 2
			and f.logs.slice(seen).any(func(line: String) -> bool: return "독안개 거미 공격" in line) and spider.action_left == 0,
			"유지 중인 턴(%d): 독안개를 쓰지 않고 가장 가까운 아군에게 기본 공격" % (hold + 1))
	_next_turn(f, spider)
	await ai.play_turn(spider, f.actions)
	_check(_fog_logs(f).size() == 3 and f.actions.fog_cast_count(spider) == 2,
		"첫 장판이 만료되면 다시 시전해 두 곳을 유지")


func _test_fog_spider_aim() -> void:
	# 아군 칸 기준 영역이 자기 장판과 겹치면, 겹침이 가장 적은 주변 칸을 고른다. 후보에는 대각선 칸도 든다.
	# 아군 칸 (6,4)의 3×3은 3칸, 상하좌우 칸은 1칸 이상 겹치고 대각선 (7,3)만 0칸이다.
	var overlap: Fixture = _fog_fixture(Vector2i(0, 2), Vector2i(6, 4), Vector2i(9, 9))
	var spider: CombatUnit = overlap.units[2]
	for cell: Vector2i in [Vector2i(5, 5), Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]:
		overlap.actions.grounds.add(spider, cell, "fog", 6).turns_left = 2
	await ai.play_turn(spider, overlap.actions)
	_check(overlap.actions.fog_cast_count(spider) == 2 and _fog_cast_at(overlap, Vector2i(7, 3))
		and spider.cell == Vector2i(3, 0) and spider.movement_left == 3,
		"아군 칸(겹침 3)보다 겹침 0인 대각선 칸(7, 3)을 고르고, 사거리 밖이라 가장 짧은 3칸 이동(같으면 아군에게서 먼 칸) 뒤 시전")
	# 겹침을 피할 수 없으면 최소 겹침으로 시전한다.
	var forced: Fixture = _fog_fixture(Vector2i(4, 4), Vector2i(5, 4), Vector2i(9, 9))
	spider = forced.units[2]
	forced.actions.grid.map_size = Vector2i(6, 6)
	for cell: Vector2i in [Vector2i(3, 4), Vector2i(4, 3), Vector2i(3, 3), Vector2i(2, 4)]:
		forced.actions.grounds.add(spider, cell, "fog", 6).turns_left = 2
	forced.units[1].cell = Vector2i(5, 5)
	await ai.play_turn(spider, forced.actions)
	_check(forced.actions.fog_cast_count(spider) == 2 and _fog_logs(forced).size() == 1, "겹침이 있어도 시전")
	# 걷기 경로 거리: 벽 너머의 직선 거리가 짧은 전사보다 걸어서 가까운 궁수를 고른다.
	var walled: Fixture = _fog_fixture(Vector2i(0, 2), Vector2i(2, 2), Vector2i(0, 6))
	spider = walled.units[2]
	for y: int in range(9):
		walled.actions.grid.blocked_cells.append(Vector2i(1, y))
	await ai.play_turn(spider, walled.actions)
	_check(_fog_cast_at(walled, Vector2i(0, 6)) and spider.cell == Vector2i(0, 2), "가장 가까운 아군은 걷기 경로 거리로 정함")
	# 모든 아군가 장판 위: 경로 위 장판 없는 가장 먼 칸.
	var covered: Fixture = _fog_fixture(Vector2i(0, 4), Vector2i(5, 4), Vector2i(8, 8))
	spider = covered.units[2]
	for center: Vector2i in [Vector2i(5, 4), Vector2i(8, 8)]:
		for cell: Vector2i in [center] + CombatGrid.surrounding_cells(center):
			covered.actions.grounds.add(spider, cell, "fog", 6).turns_left = 3
	await ai.play_turn(spider, covered.actions)
	_check(_fog_cast_at(covered, Vector2i(2, 4)) and spider.cell == Vector2i(0, 4),
		"모든 아군이 장판 위면 경로 위 장판 없는 칸 중 겹침이 가장 적은(같으면 가장 먼) 칸에 시전")

	# 경로 위 칸의 영역이 자기 장판과 겹치면 겹침이 적은 칸을 고른다.
	var path_overlap: Fixture = _fog_fixture(Vector2i(0, 0), Vector2i(6, 0), Vector2i(9, 9))
	spider = path_overlap.units[2]
	for cell: Vector2i in [Vector2i(6, 0), Vector2i(5, 0), Vector2i(7, 0), Vector2i(6, 1), Vector2i(9, 9), Vector2i(8, 9), Vector2i(9, 8)]:
		path_overlap.actions.grounds.add(spider, cell, "fog", 6).turns_left = 3
	await ai.play_turn(spider, path_overlap.actions)
	_check(_fog_cast_at(path_overlap, Vector2i(3, 0)), "경로 위 시전 칸도 자기 장판과 겹침이 적은 칸을 먼저 고름")


func _test_fog_spider_fallbacks() -> void:
	var far: Fixture = _fog_fixture(Vector2i(0, 0), Vector2i(12, 12), Vector2i(12, 11))
	var spider: CombatUnit = far.units[2]
	# 이동 6칸 + 사거리 4칸으로도 아군을 덮는 가장 가까운 칸(거리 11)에 닿지 않는다.
	far.actions.grid.map_size = Vector2i(13, 13)
	await ai.play_turn(spider, far.actions)
	_check(far.actions.fog_cast_count(spider) == 0 and _fog_logs(far).is_empty() and spider.cell != Vector2i(0, 0),
		"지정할 칸이 없으면 시전하지 않고 기본 공격 쪽으로 이동")
	var held: Fixture = _fog_fixture(Vector2i(4, 4), Vector2i(5, 4), Vector2i(8, 8))
	spider = held.units[2]
	for turns_left: int in [2, 3]:
		held.actions.grounds.add(spider, Vector2i(5 + turns_left, 8), "fog", 6).turns_left = turns_left
	held.actions.dice = ScriptedDice.new([4, 1], ScriptedDice.attack_sides(spider) + ScriptedDice.damage_sides(spider))
	await ai.play_turn(spider, held.actions)
	_check(held.actions.fog_cast_count(spider) == 2 and _fog_logs(held).is_empty() and held.units[0].hit_points < 12
		and spider.cell == Vector2i(4, 4), "유효한 시전이 2건이면 독안개 대신 주변의 아군을 기본 공격")
	# 기본 공격으로 접근할 때도 걷기 거리로 가장 가까운 아군을 향한다.
	var detour: Fixture = _fog_fixture(Vector2i(0, 2), Vector2i(2, 2), Vector2i(0, 6))
	spider = detour.units[2]
	for y: int in range(9):
		detour.actions.grid.blocked_cells.append(Vector2i(1, y))
	for turns_left: int in [2, 3]:
		detour.actions.grounds.add(spider, Vector2i(9, turns_left), "fog", 6).turns_left = turns_left
	await ai.play_turn(spider, detour.actions)
	_check(spider.cell.x == 0 and spider.cell.y > 2, "유지 중에는 벽 너머 전사가 아니라 걸어서 가까운 궁수 쪽으로 접근")
	# 벽 때문에 이번 턴의 모든 이동이 평면 거리를 늘려도 걷는 경로를 따라 나아간다.
	var wall: Fixture = _fog_fixture(Vector2i(0, 2), Vector2i(2, 2), Vector2i(9, 9))
	spider = wall.units[2]
	wall.units[1].hit_points = 0
	for y: int in range(9):
		wall.actions.grid.blocked_cells.append(Vector2i(1, y))
	for turns_left: int in [2, 3]:
		wall.actions.grounds.add(spider, Vector2i(9, turns_left), "fog", 6).turns_left = turns_left
	await ai.play_turn(spider, wall.actions)
	_check(spider.cell.y > 2 and spider.cell.x == 0, "벽 너머 아군에게는 걷는 경로를 따라 이동")
	# 높이 차가 2인 이웃은 주변이 아니므로 접근 칸 선택에서 가까운 칸으로 세지 않는다.
	var cliff: Fixture = _fog_fixture(Vector2i(0, 1), Vector2i(1, 0), Vector2i(9, 9))
	spider = cliff.units[2]
	cliff.units[1].hit_points = 0
	cliff.actions.grid.heights[Vector2i(1, 0)] = 2
	_check(ai.approach_cell(spider, cliff.actions, cliff.units[0]) == spider.cell, "높이 차 2 이웃은 주변으로 세지 않음")
	var stunned: Fixture = _fog_fixture(Vector2i(4, 4), Vector2i(5, 4), Vector2i(8, 8))
	spider = stunned.units[2]
	spider.is_stunned = true
	await ai.play_turn(spider, stunned.actions)
	_check(_fog_logs(stunned).is_empty() and spider.action_left == 1, "기절한 독안개 거미는 시전하지 못함")


func _test_spiderling() -> void:
	var close: Fixture = _fixture()
	var spiderling: CombatUnit = close.units[2]
	spiderling.kind = CombatUnit.Kind.SPIDERLING
	spiderling.hit_points = 1
	close.actions.dice = ScriptedDice.new([4, 1], ScriptedDice.attack_sides(spiderling) + ScriptedDice.damage_sides(spiderling))
	await ai.play_turn(spiderling, close.actions)
	_check(spiderling.cell == Vector2i(4, 4) and spiderling.movement_left == 6
		and spiderling.action_left == 0 and close.units[0].hit_points == 9,
		"아군 주변의 새끼 거미는 후퇴 없이 기본 공격만 실행")
	var approach: Fixture = _fixture()
	spiderling = approach.units[2]
	spiderling.kind = CombatUnit.Kind.SPIDERLING
	spiderling.hit_points = 1
	spiderling.cell = Vector2i(0, 0)
	approach.units[0].cell = Vector2i(3, 3)
	approach.units[1].cell = Vector2i(9, 9)
	approach.units[1].hit_points = 1
	approach.actions.dice = ScriptedDice.new([4, 1], ScriptedDice.attack_sides(spiderling) + ScriptedDice.damage_sides(spiderling))
	await ai.play_turn(spiderling, approach.actions)
	_check(CombatGrid.distance(spiderling.cell, approach.units[0].cell) == 1
		and spiderling.movement_left == 4 and approach.units[0].hit_points == 9,
		"새끼 거미는 낮은 HP의 먼 아군보다 가장 가까운 아군에 접근해 공격")
	var opportunity: Fixture = _fixture()
	spiderling = opportunity.units[2]
	spiderling.kind = CombatUnit.Kind.SPIDERLING
	spiderling.hit_points = 1
	opportunity.units[0].reaction_left = 1
	opportunity.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		opportunity.actions.resolve_reaction(true)
	)
	opportunity.actions.dice = ScriptedDice.new([12, 1], ScriptedDice.attack_sides(opportunity.units[0], 1, "opportunity") + ScriptedDice.damage_sides(opportunity.units[0], "opportunity"))
	_check(await opportunity.actions.move_to(spiderling, Vector2i(3, 4))
		and spiderling.hit_points == 0 and spiderling.cell == Vector2i(4, 4)
		and spiderling.movement_left == 6 and opportunity.units[0].reaction_left == 0,
		"이동하는 새끼 거미는 아군 기회 공격을 받고 벗어나기 전에 전투 불능")
	var reacting: Fixture = _fixture()
	reacting.units[2].kind = CombatUnit.Kind.SPIDERLING
	reacting.turns.end_turn()
	reacting.turns.end_turn()
	# 근접 기본 공격은 예외 없이 기회 공격을 한다 (#434). 힘 d4 3+3은 전사 AC 6과 같아 명중, 피해 1+1.
	reacting.actions.dice = ScriptedDice.new([4, 1], ScriptedDice.attack_sides(reacting.units[2])
		+ ScriptedDice.damage_sides(reacting.units[2]))
	_check(await reacting.actions.move_to(reacting.units[0], Vector2i(6, 4))
		and reacting.units[0].hit_points == 9 and reacting.units[0].cell == Vector2i(6, 4)
		and reacting.units[2].reaction_left == 0, "새끼 거미도 아군 이동에 기회 공격을 하고, 이동은 멈추지 않음")


func _test_warrior() -> void:
	var hurt: Fixture = _fixture()
	hurt.units[2].hit_points = 6
	await ai.play_turn(hurt.units[2], hurt.actions)
	_check(hurt.units[2].hit_points > 6 and hurt.units[2].second_wind_left == 0,
		"HP 절반에서 숨 고르기를 먼저 사용")
	_check("숨 고르기" in hurt.logs[0], "회복은 공격보다 먼저")
	_check(hurt.units[2].action_left == 0 and hurt.units[2].bonus_action_left == 0,
		"회복과 공격은 각 자원 하나씩 소비")
	var healthy: Fixture = _fixture()
	healthy.units[2].hit_points = 7
	healthy.units[0].hit_points = 100
	await ai.play_turn(healthy.units[2], healthy.actions)
	_check(healthy.units[2].second_wind_left == 1, "절반 초과는 회복하지 않음")
	_check(healthy.units[2].action_left == 0 and healthy.units[2].bonus_action_left == 1,
		"기본 공격 한 번은 행동만 소비")
	var approach: Fixture = _fixture()
	approach.units[2].cell = Vector2i(0, 0)
	approach.units[3].cell = Vector2i(9, 0)
	approach.units[0].cell = Vector2i(3, 3)
	approach.units[1].cell = Vector2i(9, 9)
	approach.units[1].hit_points = 1
	var walked: Array[Vector2i] = []
	approach.actions.movement_animation = func(_unit: CombatUnit, cell: Vector2i) -> void: walked.append(cell)
	await ai.play_turn(approach.units[2], approach.actions)
	_check(CombatGrid.distance(approach.units[2].cell, approach.units[0].cell) == 1,
		"사거리 밖에서는 낮은 HP의 먼 대상보다 가장 가까운 대상에게 접근")
	_check(approach.units[2].movement_left == 4 and approach.units[2].action_left == 0,
		"체비쇼프 거리 3에서 2칸 접근 후 공격, 이동과 행동 별도 소비")
	_check(walked == [Vector2i(1, 1), Vector2i(2, 2)] and approach.actions.last_attack != null,
		"근접 적은 대각선으로 걸어 대각선 자리에서 공격: " + str(walked))
	var diagonal: Fixture = _fixture()
	diagonal.units[0].cell = Vector2i(5, 5)
	diagonal.actions.dice = ScriptedDice.new([10, 1], ScriptedDice.attack_sides(diagonal.units[2]) + ScriptedDice.damage_sides(diagonal.units[2]))
	await ai.play_turn(diagonal.units[2], diagonal.actions)
	_check(diagonal.units[2].cell == Vector2i(4, 4) and diagonal.units[2].movement_left == 6
		and diagonal.units[2].action_left == 0 and diagonal.units[0].hit_points < 11,
		"대각선에 선 아군은 움직이지 않고 공격")
	# 벽 모서리에 막힌 대각선에서는 칠 수 없어 돌아가서 친다. 가장 짧은 자리는 2걸음인 (4,6)·(6,4)이고 맵 순서로 (4,6)이다.
	var corner: Fixture = _fixture()
	corner.units[0].cell = Vector2i(5, 5)
	corner.actions.create_prop(Vector2i(5, 4), "crate")
	corner.actions.create_prop(Vector2i(4, 5), "crate")
	corner.actions.dice = ScriptedDice.new([10, 1], ScriptedDice.attack_sides(corner.units[2]) + ScriptedDice.damage_sides(corner.units[2]))
	_check(not corner.actions.can_target(corner.units[2], corner.units[0], "attack"), "벽 모서리에 막힌 대각선은 공격 불가")
	await ai.play_turn(corner.units[2], corner.actions)
	_check(corner.units[2].cell == Vector2i(4, 6) and corner.units[2].movement_left == 4
		and corner.units[2].action_left == 0 and corner.units[0].hit_points < 11,
		"벽 모서리에 막힌 대각선의 아군은 돌아가서 공격: " + str(corner.units[2].cell))
	var retarget: Fixture = _fixture()
	retarget.units[1].cell = Vector2i(4, 5)
	retarget.units[1].hit_points = 1
	retarget.actions.dice = ScriptedDice.new([10, 1], ScriptedDice.attack_sides(retarget.units[2]) + ScriptedDice.damage_sides(retarget.units[2]))
	await ai.play_turn(retarget.units[2], retarget.actions)
	_check(retarget.units[1].hit_points == 0, "주변의 대상 중 낮은 HP부터 공격")
	_check(retarget.units[2].action_left == 0 and retarget.units[0].hit_points == 11,
		"첫 대상 탈락 뒤 두 번째 대상을 추가 공격하지 않음")
	var last: Fixture = _fixture()
	last.units[0].hit_points = 1
	last.actions.incapacitate(last.units[1])
	last.actions.dice = ScriptedDice.new([10, 1], ScriptedDice.attack_sides(last.units[2]) + ScriptedDice.damage_sides(last.units[2]))
	await ai.play_turn(last.units[2], last.actions)
	_check(last.actions.is_over() and last.units[2].bonus_action_left == 1,
		"마지막 아군 탈락 후 추가 스킬과 공격 중단")
	# 아군 전사의 반격으로 자기 턴에 쓰러진 적은 그대로 턴을 넘긴다.
	var countered: Fixture = _fixture()
	countered.units[0].reaction_left = 1
	countered.units[2].hit_points = 1
	countered.units[2].second_wind_left = 0
	countered.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		_check(kind == "counter", "AI 공격이 빗나가면 반격 확인 창")
		countered.actions.resolve_reaction(true)
	)
	countered.actions.dice = ScriptedDice.new([1, 1], ScriptedDice.attack_sides(countered.units[2])
		+ ScriptedDice.damage_sides(countered.units[0], "counter"))
	await ai.play_turn(countered.units[2], countered.actions)
	_check(countered.units[2].hit_points == 0 and countered.units[0].reaction_left == 0 and not countered.actions.busy
		and countered.turns.current_unit != countered.units[2], "반격으로 쓰러진 AI는 턴을 넘김")


func _test_archer() -> void:
	var ranged: Fixture = _fixture(true)
	ranged.units[3].cell = Vector2i(2, 2)
	ranged.units[0].cell = Vector2i(6, 2)
	ranged.units[1].cell = Vector2i(7, 2)
	ranged.units[1].hit_points = 5
	await ai.play_turn(ranged.units[3], ranged.actions)
	_check(ranged.units[3].bonus_action_left == 1, "풋내기 궁수는 보조 행동 스킬 없이 공격")
	_check("공격" in ranged.logs[0] and not ranged.units[1].is_stunned, "풋내기 궁수는 기절 없이 기본 공격")
	_check(ranged.units[3].movement_left == 6 and ranged.units[3].disengage_left == 2,
		"주변 위협이 없으면 불필요한 후퇴 없음")
	var separated: Fixture = _fixture(true)
	var archer: CombatUnit = separated.units[3]
	archer.cell = Vector2i(4, 4)
	separated.units[2].cell = Vector2i(9, 0)
	separated.actions.grid.heights[separated.units[0].cell] = 2
	await ai.play_turn(archer, separated.actions)
	_check(archer.cell == Vector2i(4, 4) and archer.movement_left == 6
		and archer.bonus_action_left == 1 and archer.disengage_left == 2,
		"평면 옆 칸이어도 높이 차2면 주변 위협이 없어 후퇴 자원을 보존")
	_check(archer.action_left == 0
		and separated.actions.last_attack.mode == CombatChecks.RollMode.NORMAL,
		"높이 차2인 옆 칸에 주변 적 불리 없이 원거리 기본 공격")
	var retreat: Fixture = _fixture(true)
	retreat.units[3].cell = Vector2i(4, 4)
	retreat.units[2].cell = Vector2i(9, 0)
	retreat.units[0].reaction_left = 1
	var prompts: Array[int] = [0]
	retreat.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		if kind == "opportunity":
			prompts[0] += 1
		retreat.actions.resolve_reaction(false)
	)
	await ai.play_turn(retreat.units[3], retreat.actions)
	_check(retreat.units[3].disengage_left == 1 and retreat.units[3].disengaged,
		"주변 적이 있으면 물러서며 쏘기를 먼저 사용")
	_check(CombatGrid.distance(retreat.units[3].cell, retreat.units[0].cell) > 1
		and retreat.units[3].movement_left == 5, "주변 위협에서 벗어나는 최단 후퇴")
	_check(prompts[0] == 0 and retreat.units[0].reaction_left == 1,
		"물러서며 쏘기 이동은 아군 기회 공격을 일으키지 않음")
	_check(retreat.units[3].action_left == 0 and retreat.logs.any(func(line: String) -> bool: return " 공격: " in line),
		"후퇴 뒤 기본 공격")
	_check(retreat.actions.last_attack.mode == CombatChecks.RollMode.NORMAL,
		"후퇴 후 공격의 주변 적 불리 제거")
	var approach: Fixture = _fixture(true)
	approach.units[3].cell = Vector2i(0, 0)
	approach.units[2].cell = Vector2i(9, 0)
	approach.units[0].cell = Vector2i(12, 12)
	approach.units[1].cell = Vector2i(13, 13)
	approach.actions.grid.map_size = Vector2i(14, 14)
	await ai.play_turn(approach.units[3], approach.actions)
	_check(approach.units[3].cell == Vector2i(4, 4) and approach.units[3].movement_left == 2 and approach.units[3].action_left == 0,
		"체비쇼프 거리 12에서 사거리 8까지 대각선으로 4칸 이동 후 공격")
	# 대각선 주변 적도 위협이라 걸어서 물러난다.
	var diagonal: Fixture = _fixture(true)
	diagonal.units[3].cell = Vector2i(4, 4)
	diagonal.units[2].cell = Vector2i(9, 0)
	diagonal.units[0].cell = Vector2i(5, 5)
	await ai.play_turn(diagonal.units[3], diagonal.actions)
	_check(diagonal.units[3].disengaged and diagonal.units[3].disengage_left == 1 and diagonal.units[3].movement_left == 5
		and not diagonal.actions.grid.are_surrounding(diagonal.units[3].cell, Vector2i(5, 5)) and diagonal.units[3].action_left == 0,
		"대각선 주변의 적에게서도 물러서며 쏘기로 걸어서 물러남")
	# 이탈을 쓸 수 없으면(횟수 소진, 보조 행동 소진) 걷지도 뛰지도 않고 제자리에서 쏜다.
	for spent: String in ["횟수", "보조 행동"]:
		var pinned: Fixture = _fixture(true)
		var shooter: CombatUnit = pinned.units[3]
		shooter.cell = Vector2i(4, 4)
		pinned.units[2].cell = Vector2i(9, 0)
		pinned.units[0].reaction_left = 1
		if spent == "횟수":
			shooter.disengage_left = 0
		else:
			shooter.bonus_action_left = 0
		var bonus: int = shooter.bonus_action_left
		pinned.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
			_check(kind != "opportunity", "제자리에서 쏘면 기회 공격 창이 뜨지 않음")
			pinned.actions.resolve_reaction(false))
		await ai.play_turn(shooter, pinned.actions)
		_check(shooter.cell == Vector2i(4, 4) and shooter.movement_left == 6 and shooter.bonus_action_left == bonus
			and not shooter.disengaged and shooter.action_left == 0
			and pinned.actions.last_attack.mode == CombatChecks.RollMode.DISADVANTAGE
			and not pinned.logs.any(func(line: String) -> bool: return "점프:" in line),
			"이탈의 %s이(가) 없으면 물러나거나 점프하지 않고 제자리에서 불리로 쏨" % spent)
	var exhausted: Fixture = _fixture(true)
	exhausted.units[3].cell = Vector2i(2, 2)
	exhausted.units[3].disengage_left = 0
	await ai.play_turn(exhausted.units[3], exhausted.actions)
	_check(exhausted.units[3].action_left == 0 and exhausted.units[3].bonus_action_left == 1
		and exhausted.units[3].disengage_left == 0, "횟수 소진 후 기본 공격만 실행하며 횟수 회복 없음")
	var edge: Fixture = _fixture(true)
	edge.actions.grid.map_size = Vector2i(2, 1)
	edge.units[3].cell = Vector2i(0, 0)
	edge.units[0].cell = Vector2i(1, 0)
	await ai.play_turn(edge.units[3], edge.actions)
	_check(edge.units[3].movement_left == 6 and edge.units[3].disengage_left == 2
		and edge.units[3].action_left == 0, "후퇴 칸이 없으면 헛이동·후퇴 스킬 없이 공격")
	_check(edge.actions.last_attack.mode == CombatChecks.RollMode.DISADVANTAGE,
		"후퇴할 수 없는 풋내기 궁수는 주변 위협의 불리 유지")


func _rock_wall_fixture(archer: bool, size: Vector2i, target_cell: Vector2i) -> Fixture:
	var f: Fixture = _fixture(archer)
	f.units[3 if archer else 2].cell = Vector2i.ZERO
	f.units[2 if archer else 3].cell = Vector2i(9, 9)
	f.units[0].cell = target_cell
	f.actions.incapacitate(f.units[1])
	f.actions.grid.map_size = size
	f.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void: f.actions.resolve_reaction(false))
	return f


## 돌아갈 길이 있으면 평면 거리가 멀어지더라도 바위벽 앞에 멈춰 서지 않는다.
func _test_rock_wall_detours() -> void:
	# 1-3 실제 맵: 칸 (5, 6)이 아군과 평면 거리로 가장 가까워 보스가 거기 멈춰 섰다.
	var stage: CombatStage = load("res://scenes/combat/stages/act1_stage3.tres")
	var real: Fixture = _rock_wall_fixture(false, stage.map_size, Vector2i(3, 7))
	var grid: CombatGrid = real.actions.grid
	grid.heights = stage.heights
	grid.blocked_cells = stage.get_blocked_cells()
	grid.water_cells = stage.water_cells
	for cell: Vector2i in stage.crate_cells:
		real.actions.create_prop(cell, "crate")
	for cell: Vector2i in stage.rock_cells:
		real.actions.create_prop(cell, "rock")
	real.actions.create_prop(Vector2i(4, 5), "rock_wall")
	real.actions.create_prop(Vector2i(5, 8), "rock_wall")
	real.units[3].cell = Vector2i(13, 13)
	real.units[1].hit_points = real.units[1].get_max_hit_points()
	real.units[1].cell = Vector2i(3, 6)
	var boss: CombatUnit = real.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	boss.cell = Vector2i(5, 6)
	ScriptedDice.start_turn(boss)
	# 시험용 수치의 이동력은 6이라 한 턴에 돌아온다. 실제 로봇의 이동력 4로 첫 턴에 멈추지 않는지 본다.
	boss.movement_left = 4
	await ai.play_turn(boss, real.actions)
	_check(boss.cell != Vector2i(5, 6), "1-3에서 바위벽 두 개가 있어도 보스가 멈춰 서지 않음")
	_next_turn(real, boss)
	var turns_used: int = await _turns_to_act(real, boss)
	_check(turns_used == 1, "돌아온 보스는 다음 턴에 공격: %d턴, %s" % [turns_used, boss.cell])
	# 가까운 아군은 벽에 갇히고 먼 아군에게는 길이 있다.
	var sealed: Fixture = _rock_wall_fixture(false, Vector2i(12, 2), Vector2i(0, 0))
	var actor: CombatUnit = sealed.units[2]
	actor.cell = Vector2i(3, 0)
	sealed.actions.grid.blocked_cells = [Vector2i(1, 1)]
	sealed.units[1].hit_points = sealed.units[1].get_max_hit_points()
	sealed.units[1].cell = Vector2i(11, 1)
	sealed.actions.create_prop(Vector2i(1, 0), "rock_wall")
	turns_used = await _turns_to_act(sealed, actor)
	_check(turns_used in [1, 2, 3] and CombatGrid.distance(actor.cell, sealed.units[1].cell) == 1,
		"가까운 아군이 벽에 갇혔으면 걸어서 닿는 아군에게 감: %d턴, %s" % [turns_used, actor.cell])

	# 돌아가는 도중에 다른 아군이 평면 거리로 더 가까워져도 왕복하지 않는다.
	# A는 위쪽 길, B는 아래쪽 길 끝에 있고 두 길은 오른쪽과 왼쪽에서만 이어진다.
	var rows: Array[String] = [
		"########################",
		"#...A.................#.",
		"#####################.#.",
		"#........E............#.",
		"#.####################..",
		"#.................B...#.",
		"########################",
	]
	var loop: Fixture = _rock_wall_fixture(false, Vector2i(24, 7), Vector2i(4, 1))
	actor = loop.units[2]
	for y: int in range(rows.size()):
		for x: int in range(rows[y].length()):
			if rows[y][x] == "#":
				loop.actions.grid.blocked_cells.append(Vector2i(x, y))
	actor.cell = Vector2i(9, 3)
	loop.units[3].cell = Vector2i(23, 1)
	loop.units[1].hit_points = loop.units[1].get_max_hit_points()
	loop.units[1].cell = Vector2i(18, 5)
	loop.actions.create_prop(Vector2i(23, 3), "rock_wall")
	turns_used = await _turns_to_act(loop, actor)
	_check(turns_used > 0, "가까운 아군이 바뀌어도 왕복하지 않고 공격: %d턴, %s" % [turns_used, actor.cell])
	# 상관없는 바위벽이 있어도 점프로 칠 수 있는 가까운 아군을 버리지 않는다.
	var ledge: Fixture = _rock_wall_fixture(false, Vector2i(16, 5), Vector2i(4, 1))
	actor = ledge.units[2]
	actor.cell = Vector2i(2, 1)
	ledge.actions.grid.heights = {Vector2i(4, 0): 2, Vector2i(4, 1): 2}
	ledge.units[1].hit_points = ledge.units[1].get_max_hit_points()
	ledge.units[1].cell = Vector2i(15, 3)
	ledge.actions.create_prop(Vector2i(0, 4), "rock_wall")
	await ai.play_turn(actor, ledge.actions)
	_check(actor.cell == Vector2i(4, 0) and actor.action_left == 0, "점프로 칠 수 있는 가까운 아군이 먼저: " + str(actor.cell))


## actor가 기본 공격을 쓸 때까지의 턴 수. 6턴 안에 못 쓰면 0이다.
func _turns_to_act(f: Fixture, actor: CombatUnit) -> int:
	for turn_index: int in range(6):
		await ai.play_turn(actor, f.actions)
		if actor.action_left == 0:
			return turn_index + 1
		_next_turn(f, actor)
	return 0


## 바위벽 때문에만 길·사선이 완전히 막힌 적은 가장 가까운 막는 벽을 친다(마법사 문서 「적 AI의 바위벽 공격」, #948).
func _test_rock_walls() -> void:
	var corridor: Fixture = _rock_wall_fixture(false, Vector2i(7, 1), Vector2i(6, 0))
	var actor: CombatUnit = corridor.units[2]
	var wall: CombatGrid.Prop = corridor.actions.create_prop(Vector2i(3, 0), "rock_wall")
	await ai.play_turn(actor, corridor.actions)
	_check(actor.cell == Vector2i(2, 0) and actor.action_left == 0 and wall.hit_points < wall.max_hit_points
		and corridor.logs.any(func(line: String) -> bool: return "바위벽 공격" in line),
		"길이 바위벽에 완전히 막힌 근접 적은 벽 주변에서 기본 공격")
	var detour: Fixture = _rock_wall_fixture(false, Vector2i(7, 3), Vector2i(6, 1))
	actor = detour.units[2]
	actor.cell = Vector2i(0, 1)
	wall = detour.actions.create_prop(Vector2i(3, 1), "rock_wall")
	await ai.play_turn(actor, detour.actions)
	_check(wall.hit_points == wall.max_hit_points and CombatGrid.distance(actor.cell, detour.units[0].cell) == 1
		and actor.action_left == 0, "우회로가 있으면 바위벽을 치지 않고 돌아가 대상을 공격")
	var crate: Fixture = _rock_wall_fixture(false, Vector2i(7, 1), Vector2i(6, 0))
	actor = crate.units[2]
	var box: CombatGrid.Prop = crate.actions.create_prop(Vector2i(3, 0), "crate")
	await ai.play_turn(actor, crate.actions)
	_check(box.hit_points == 6 and actor.action_left == 1, "상자로 막힌 길은 이 규칙의 대상이 아님")
	var ranged: Fixture = _rock_wall_fixture(true, Vector2i(9, 1), Vector2i(8, 0))
	actor = ranged.units[3]
	wall = ranged.actions.create_prop(Vector2i(4, 0), "rock_wall")
	await ai.play_turn(actor, ranged.actions)
	_check(actor.cell == Vector2i.ZERO and actor.action_left == 0 and wall.hit_points < wall.max_hit_points,
		"사선이 바위벽에 완전히 막힌 원거리 적은 제자리에서 벽을 사격")
	var nearest: Fixture = _rock_wall_fixture(false, Vector2i(7, 2), Vector2i(6, 0))
	actor = nearest.units[2]
	nearest.actions.grid.blocked_cells = [Vector2i(3, 1)]
	var aside: CombatGrid.Prop = nearest.actions.create_prop(Vector2i(1, 1), "rock_wall")
	wall = nearest.actions.create_prop(Vector2i(3, 0), "rock_wall")
	await ai.play_turn(actor, nearest.actions)
	_check(aside.hit_points == aside.max_hit_points and wall.hit_points < wall.max_hit_points and actor.cell == Vector2i(2, 0),
		"길을 막지 않는 더 가까운 바위벽보다 길을 막는 벽을 침")
	# 벽을 칠 자리는 둘레 8곳이다. 높은 길에서 내려오면 대각선 자리 (2,0)이 2걸음, 옆자리 (2,1)이 3걸음이다.
	var slanted: Fixture = _rock_wall_fixture(false, Vector2i(7, 2), Vector2i(6, 1))
	actor = slanted.units[2]
	slanted.actions.grid.heights = {Vector2i(0, 0): 2, Vector2i(1, 0): 2, Vector2i(2, 0): 1}
	slanted.actions.grid.blocked_cells = [Vector2i(3, 0)]
	wall = slanted.actions.create_prop(Vector2i(3, 1), "rock_wall")
	var slanted_costs: Dictionary[Vector2i, int] = slanted.actions.grid.walk_costs(actor.cell)
	_check(slanted_costs.get(Vector2i(2, 0)) == 2 and slanted_costs.get(Vector2i(2, 1)) == 3, "대각선 자리가 옆자리보다 가까운 지형")
	await ai.play_turn(actor, slanted.actions)
	_check(actor.cell == Vector2i(2, 0) and actor.action_left == 0 and wall.hit_points < wall.max_hit_points,
		"벽 둘레 8곳 중 대각선 자리가 가장 가까우면 거기서 벽을 침: " + str(actor.cell))
	var far: Fixture = _rock_wall_fixture(false, Vector2i(15, 1), Vector2i(14, 0))
	actor = far.units[2]
	wall = far.actions.create_prop(Vector2i(12, 0), "rock_wall")
	await ai.play_turn(actor, far.actions)
	_check(actor.cell == Vector2i(actor.get_movement(), 0) and wall.hit_points == wall.max_hit_points and actor.action_left == 1,
		"이번 턴에 칠 자리까지 못 가면 벽 쪽으로 다가가기만 함")
	var joint: Fixture = _rock_wall_fixture(false, Vector2i(7, 2), Vector2i(6, 0))
	actor = joint.units[2]
	var upper: CombatGrid.Prop = joint.actions.create_prop(Vector2i(3, 0), "rock_wall")
	var lower: CombatGrid.Prop = joint.actions.create_prop(Vector2i(3, 1), "rock_wall")
	await ai.play_turn(actor, joint.actions)
	_check(upper.hit_points < upper.max_hit_points and lower.hit_points == lower.max_hit_points and actor.cell == Vector2i(2, 0),
		"두 벽이 함께 막으면 가장 가까운 벽을 침(같으면 먼저 세운 벽)")
	var boss_fixture: Fixture = _rock_wall_fixture(false, Vector2i(7, 1), Vector2i(6, 0))
	var boss: CombatUnit = boss_fixture.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 20
	ScriptedDice.start_turn(boss)
	boss_fixture.actions.create_prop(Vector2i(3, 0), "rock_wall")
	await ai.play_turn(boss, boss_fixture.actions)
	_check(boss.action_left == 0 and boss_fixture.logs.filter(func(line: String) -> bool:
		return "바위벽 공격" in line or " 공격: " in line).size() == 2,
		"과부하 보스는 벽을 친 뒤 남은 행동도 씀")
	await _test_rock_wall_detours()
	var stalemate: Fixture = _rock_wall_fixture(false, Vector2i(7, 1), Vector2i(6, 0))
	actor = stalemate.units[2]
	stalemate.units[0].hit_points = 1
	stalemate.actions.create_prop(Vector2i(3, 0), "rock_wall")
	for turn_index: int in range(20):
		if stalemate.actions.is_over():
			break
		await ai.play_turn(actor, stalemate.actions)
		_next_turn(stalemate, actor)
	_check(stalemate.actions.is_over() and stalemate.actions.grid.props.is_empty(),
		"바위벽으로 막힌 전투도 벽을 부수고 교착 없이 끝남")


## 은신 유닛은 적 AI의 대상 후보에서 빠진다. 후보가 은신뿐이면 이동만 한다 (궁수 문서 「은신」, 전투 기획서 7장).
func _test_stealth_targets() -> void:
	# HP가 더 낮은 은신 궁수 대신 전사를 공격한다.
	var other: Fixture = _fixture()
	var enemy: CombatUnit = other.units[2]
	other.units[1].cell = Vector2i(4, 5)
	other.units[1].stealthed = true
	other.actions.dice = ScriptedDice.new([10, 1], ScriptedDice.attack_sides(enemy) + ScriptedDice.damage_sides(enemy))
	await ai.play_turn(enemy, other.actions)
	_check(other.units[1].hit_points == other.units[1].get_max_hit_points() and other.units[0].hit_points < 11
		and enemy.action_left == 0, "은신하지 않은 대상을 공격하고 은신 유닛은 건드리지 않음")
	# 후보가 은신 유닛뿐이면 공격하지 않고 다가가기만 한다.
	var only: Fixture = _fixture()
	enemy = only.units[2]
	only.actions.incapacitate(only.units[0])
	only.units[1].cell = Vector2i(4, 8)
	only.units[1].stealthed = true
	var before: int = CombatGrid.distance(enemy.cell, only.units[1].cell)
	await ai.play_turn(enemy, only.actions)
	_check(only.units[1].hit_points == only.units[1].get_max_hit_points() and enemy.action_left == 1
		and CombatGrid.distance(enemy.cell, only.units[1].cell) < before, "후보가 은신뿐이면 이동만 하고 은신 쪽으로 다가감")
	# 주변에 있어도 공격하지 않는다.
	var adjacent: Fixture = _fixture()
	enemy = adjacent.units[2]
	adjacent.actions.incapacitate(adjacent.units[0])
	adjacent.units[1].cell = Vector2i(4, 5)
	adjacent.units[1].stealthed = true
	await ai.play_turn(enemy, adjacent.actions)
	_check(adjacent.units[1].hit_points == adjacent.units[1].get_max_hit_points() and enemy.action_left == 1,
		"주변의 은신 유닛도 공격하지 않음")
	# 풋내기 궁수는 주변의 은신 유닛을 위협으로 세지 않아 물러나지 않는다.
	var ranged: Fixture = _fixture(true)
	ranged.units[3].cell = Vector2i(4, 4)
	ranged.units[2].cell = Vector2i(9, 0)
	ranged.units[0].cell = Vector2i(9, 9)
	ranged.actions.incapacitate(ranged.units[0])
	ranged.units[1].cell = Vector2i(4, 5)
	ranged.units[1].stealthed = true
	await ai.play_turn(ranged.units[3], ranged.actions)
	_check(ranged.units[3].disengage_left == 2 and ranged.units[3].cell == Vector2i(4, 4)
		and ranged.units[1].hit_points == ranged.units[1].get_max_hit_points(), "은신 유닛은 후퇴 판단의 위협도 아님")


## 범위 스킬을 고를 때도 은신 유닛은 후보가 아니다. 쓰면 범위 안의 은신 유닛도 맞는다.
func _test_stealth_area_skills() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	f.units[0].cell = Vector2i(3, 4)
	f.units[1].cell = Vector2i(5, 4)
	f.units[1].stealthed = true
	f.actions.dice = ScriptedDice.new([11, 1], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, f.actions)
	_check(f.logs.filter(func(line: String) -> bool: return "회전회오리:" in line).is_empty()
		and f.units[1].hit_points == f.units[1].get_max_hit_points() and f.units[0].hit_points < 11 and boss.action_left == 0,
		"주변 상대가 은신 한 명 포함 둘이어도 회전회오리 대신 보이는 대상 기본 공격")
	var fog: Fixture = _fog_fixture(Vector2i(4, 4), Vector2i(5, 4), Vector2i(8, 8))
	fog.actions.incapacitate(fog.units[0])
	fog.units[1].stealthed = true
	var spider: CombatUnit = fog.units[2]
	await ai.play_turn(spider, fog.actions)
	_check(_fog_logs(fog).is_empty() and fog.actions.fog_cast_count(spider) == 0 and spider.action_left == 1
		and spider.cell != Vector2i(4, 4), "후보가 은신뿐이면 독안개를 쓰지 않고 다가감")


## 환경요소 6장: 공격 위치를 고를 때 다른 조건이 같으면 물이 아닌 칸. 화상을 끄려고 물을 찾아가지는 않는다.
func _test_water_positions() -> void:
	for case: Array in [[[], Vector2i(0, 0), Vector2i(2, 0), "물이 없으면 지금처럼 맵 순서상 앞 칸"],
			[[Vector2i(2, 0)], Vector2i(0, 0), Vector2i(2, 1), "같은 이동 비용이면 물이 아닌 공격 칸"],
			[[Vector2i(2, 1)], Vector2i(0, 0), Vector2i(2, 0), "뒤 칸이 물이어도 앞의 뭍 칸 그대로"],
			[[Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)], Vector2i(0, 1), Vector2i(2, 0), "물 칸이 더 가까우면 이동 비용이 먼저"]]:
		for burning: bool in [false, true]:
			var f: Fixture = _fixture()
			var actor: CombatUnit = f.units[2]
			actor.cell = case[1]
			actor.movement_left = 6
			f.units[0].cell = Vector2i(3, 1)
			f.units[1].cell = Vector2i(9, 9)
			f.units[3].cell = Vector2i(9, 8)
			f.actions.grid.map_size = Vector2i(4, 3)
			f.actions.grid.water_cells.assign(case[0])
			if burning:
				actor.status_effects.append(CombatUnit.StatusEffect.new("burn", f.units[0], 2, 0))
			_check(ai.approach_cell(actor, f.actions) == case[2],
				"%s%s: %s" % [case[3], " (화상이어도 같음)" if burning else "", ai.approach_cell(actor, f.actions)])
	# 비용이 같고 물도 없으면 지금 자리에서 가까운 칸이 맵 순서보다 먼저다(diagonal.md 1-6). 물이 아닌 칸은 그보다 먼저다.
	# (5,3)은 높이 2라 높이 1인 (5,2)·(6,3)으로만 내려온다. 3걸음으로 닿는 공격 자리는 (3,2)(거리 2)와 (4,4)(거리 1)다.
	for water: Array in [[], [Vector2i(4, 4)]]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[2]
		actor.cell = Vector2i(5, 3)
		f.units[0].cell = Vector2i(3, 3)
		f.units[1].cell = Vector2i(9, 9)
		f.units[3].cell = Vector2i(9, 8)
		f.actions.grid.heights = {Vector2i(5, 3): 2, Vector2i(5, 2): 1, Vector2i(6, 3): 1}
		f.actions.grid.blocked_cells = [Vector2i(4, 2), Vector2i(4, 3)]
		f.actions.grid.water_cells.assign(water)
		var costs: Dictionary[Vector2i, int] = f.actions.reachable_cells(actor)
		_check(costs.get(Vector2i(3, 2)) == 3 and costs.get(Vector2i(4, 4)) == 3, "두 공격 자리의 이동 비용이 같음")
		var chosen: Vector2i = ai.approach_cell(actor, f.actions)
		_check(chosen == (Vector2i(4, 4) if water.is_empty() else Vector2i(3, 2)),
			"같은 비용이면 %s: %s" % ["맵 순서보다 지금 자리에서 가까운 칸" if water.is_empty() else "가까운 물 칸보다 먼 뭍 칸", chosen])
	for water: Array in [[], [Vector2i(3, 3)]]:
		var f: Fixture = _fixture(true)
		var archer: CombatUnit = f.units[3]
		archer.cell = Vector2i(4, 4)
		f.units[2].cell = Vector2i(9, 0)
		f.actions.grid.water_cells.assign(water)
		await ai.play_turn(archer, f.actions)
		var expected: Vector2i = Vector2i(3, 4) if not water.is_empty() else Vector2i(3, 3)
		_check(archer.cell == expected and archer.action_left == 0
			and f.actions.last_attack.mode == CombatChecks.RollMode.NORMAL,
			"풋내기 궁수는 같은 비용의 후퇴 칸 중 %s 칸에서 쏨: %s" % ["물이 아닌" if not water.is_empty() else "맵 순서상 앞", archer.cell])


func _oil_dice(unit: CombatUnit, values: Array[int], include_attack: bool = false,
	attack_count: int = 1) -> ScriptedDice:
	var sides: Array[int] = [unit.get_ability_sides(CombatUnit.Ability.FINESSE)]
	if include_attack:
		sides.append_array(ScriptedDice.attack_sides(unit, attack_count))
		sides.append_array(ScriptedDice.damage_sides(unit))
	return ScriptedDice.new(values, sides)


func _test_oil_stand_up() -> void:
	# 전사: 기름 칸 진입 시 넘어지면 남은 이동력이 절반(3) 이상일 때 일어나서 사거리 안 대상을 공격한다.
	var stand_warrior: Fixture = _fixture()
	var warrior: CombatUnit = stand_warrior.units[2]
	warrior.cell = Vector2i.ZERO
	stand_warrior.units[0].cell = Vector2i(2, 0)
	stand_warrior.units[1].cell = Vector2i(3, 0)
	stand_warrior.units[3].cell = Vector2i(4, 0)
	stand_warrior.actions.grid.map_size = Vector2i(5, 1)
	stand_warrior.actions.grounds.add(stand_warrior.units[0], Vector2i(1, 0), "oil")
	stand_warrior.actions.dice = _oil_dice(warrior, [1, 10, 1], true)
	await ai.play_turn(warrior, stand_warrior.actions)
	_check(warrior.cell == Vector2i(1, 0) and not warrior.fallen and warrior.movement_left == 2
		and warrior.action_left == 0 and stand_warrior.units[0].hit_points < stand_warrior.units[0].get_max_hit_points()
		and stand_warrior.logs.any(func(line: String) -> bool: return "일어남: 이동력 3" in line),
		"기름에서 넘어진 전사는 남은 이동력이 충분하면 일어나서 사거리 안 대상을 공격")

	# 기름 칸 이탈 실패로 제자리에서 넘어져도 남은 이동력이 충분하면 일어나서 사거리 안 대상을 공격한다.
	var leave_oil: Fixture = _fixture(true)
	var leaver: CombatUnit = leave_oil.units[3]
	leaver.cell = Vector2i.ZERO
	leave_oil.units[0].cell = Vector2i(0, 1)
	leave_oil.units[0].hit_points = 5
	leave_oil.units[1].cell = Vector2i(4, 0)
	leave_oil.units[2].cell = Vector2i(4, 1)
	leave_oil.actions.grid.map_size = Vector2i(5, 2)
	leave_oil.actions.grounds.add(leave_oil.units[0], Vector2i.ZERO, "oil")
	leave_oil.actions.dice = _oil_dice(leaver, [1, 10, 10, 1], true, 2)
	await ai.play_turn(leaver, leave_oil.actions)
	_check(leaver.cell == Vector2i.ZERO and not leaver.fallen and leaver.movement_left == 3
		and leaver.action_left == 0 and leave_oil.units[0].hit_points < 5,
		"기름 칸을 떠나다 넘어진 적도 남은 이동력이 충분하면 일어나서 사거리 안 대상을 공격")

	# 전사: 남은 이동력이 일어서기 비용(3)과 정확히 같아도 일어나서 사거리 안 대상을 공격한다.
	var exact_move: Fixture = _fixture()
	var exact_warrior: CombatUnit = exact_move.units[2]
	exact_warrior.cell = Vector2i.ZERO
	exact_warrior.movement_left = 4
	exact_move.units[0].cell = Vector2i(2, 0)
	exact_move.units[1].cell = Vector2i(3, 0)
	exact_move.units[3].cell = Vector2i(4, 0)
	exact_move.actions.grid.map_size = Vector2i(5, 1)
	exact_move.actions.grounds.add(exact_move.units[0], Vector2i(1, 0), "oil")
	exact_move.actions.dice = _oil_dice(exact_warrior, [1, 10, 1], true)
	await ai.play_turn(exact_warrior, exact_move.actions)
	_check(exact_warrior.cell == Vector2i(1, 0) and not exact_warrior.fallen and exact_warrior.movement_left == 0
		and exact_warrior.action_left == 0 and exact_move.units[0].hit_points < exact_move.units[0].get_max_hit_points()
		and exact_move.logs.any(func(line: String) -> bool: return "일어남: 이동력 3" in line),
		"남은 이동력이 일어서기 비용과 정확히 같으면 일어나서 사거리 안 대상을 공격")

	# 전사: 남은 이동력이 일어서기 비용(3)보다 적으면 일어나지 못하고 턴을 끝낸다.
	var low_move: Fixture = _fixture()
	var slow: CombatUnit = low_move.units[2]
	slow.cell = Vector2i.ZERO
	slow.movement_left = 3
	low_move.units[0].cell = Vector2i(2, 0)
	low_move.units[1].cell = Vector2i(3, 0)
	low_move.units[3].cell = Vector2i(4, 0)
	low_move.actions.grid.map_size = Vector2i(5, 1)
	low_move.actions.grounds.add(low_move.units[0], Vector2i(1, 0), "oil")
	low_move.actions.dice = _oil_dice(slow, [1])
	await ai.play_turn(slow, low_move.actions)
	_check(slow.cell == Vector2i(1, 0) and slow.fallen and slow.movement_left == 2
		and slow.action_left == 1 and low_move.units[0].hit_points == low_move.units[0].get_max_hit_points()
		and not low_move.logs.any(func(line: String) -> bool: return "일어남" in line),
		"남은 이동력이 일어서기 비용보다 적으면 일어나지 못하고 공격 없이 턴 종료")

	# 궁수: 접근 중 기름에서 넘어져도 이동력이 충분하면 일어나서 사거리 안 대상을 공격한다.
	var stand_archer: Fixture = _fixture(true)
	var archer: CombatUnit = stand_archer.units[3]
	archer.cell = Vector2i.ZERO
	stand_archer.units[0].cell = Vector2i(10, 0)
	stand_archer.units[1].cell = Vector2i(11, 0)
	stand_archer.units[2].cell = Vector2i(11, 1)
	stand_archer.actions.grid.map_size = Vector2i(12, 2)
	stand_archer.actions.grounds.add(stand_archer.units[0], Vector2i(2, 0), "oil")
	stand_archer.actions.dice = _oil_dice(archer, [1, 10, 1], true)
	await ai.play_turn(archer, stand_archer.actions)
	_check(archer.cell == Vector2i(2, 0) and not archer.fallen and archer.movement_left == 1
		and archer.action_left == 0 and stand_archer.units[0].hit_points < stand_archer.units[0].get_max_hit_points(),
		"기름에서 넘어진 궁수는 남은 이동력이 충분하면 일어나서 사거리 안 대상을 공격")

	# 궁수: 사거리 안이어도 일어서기 비용이 모자라면 공격하지 못하고 턴을 끝낸다.
	var low_archer: Fixture = _fixture(true)
	var fallen_archer: CombatUnit = low_archer.units[3]
	fallen_archer.cell = Vector2i.ZERO
	fallen_archer.movement_left = 3
	low_archer.units[0].cell = Vector2i(9, 0)
	low_archer.units[1].cell = Vector2i(10, 0)
	low_archer.units[2].cell = Vector2i(10, 1)
	low_archer.actions.grid.map_size = Vector2i(11, 2)
	low_archer.actions.grounds.add(low_archer.units[0], Vector2i(1, 0), "oil")
	low_archer.actions.dice = _oil_dice(fallen_archer, [1])
	await ai.play_turn(fallen_archer, low_archer.actions)
	_check(fallen_archer.cell == Vector2i(1, 0) and fallen_archer.fallen and fallen_archer.movement_left == 2
		and fallen_archer.action_left == 1 and low_archer.units[0].hit_points == low_archer.units[0].get_max_hit_points(),
		"일어서기 비용이 모자란 궁수는 사거리 안에 적이 있어도 공격 없이 턴 종료")

	# 보스: 기름 장판 미끌거림에 면역이라 굴림 없이 통과하고 이동력을 잃지 않은 채 공격한다(#702).
	var stand_boss: Fixture = _fixture()
	var boss: CombatUnit = stand_boss.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 40
	ScriptedDice.start_turn(boss)
	boss.cell = Vector2i.ZERO
	stand_boss.units[0].cell = Vector2i(2, 0)
	stand_boss.units[1].cell = Vector2i(3, 0)
	stand_boss.units[3].cell = Vector2i(4, 0)
	stand_boss.actions.grid.map_size = Vector2i(5, 1)
	stand_boss.actions.grounds.add(stand_boss.units[0], Vector2i(1, 0), "oil")
	stand_boss.actions.dice = ScriptedDice.new([11, 1], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	await ai.play_turn(boss, stand_boss.actions)
	_check(boss.cell == Vector2i(1, 0) and not boss.fallen and not boss.oil_slipped and boss.movement_left == 5
		and boss.action_left == 0 and stand_boss.units[0].hit_points < stand_boss.units[0].get_max_hit_points(),
		"기름 장판 위를 지난 보스는 굴림 없이 넘어지지 않고 공격")

	# 보스: 남은 이동력이 절반(3) 이하 여도 기름 장판에 넘어지지 않고 공격한다.
	var low_boss: Fixture = _fixture()
	var slow_boss: CombatUnit = low_boss.units[2]
	slow_boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	slow_boss.hit_points = 40
	ScriptedDice.start_turn(slow_boss)
	slow_boss.cell = Vector2i.ZERO
	slow_boss.movement_left = 3
	low_boss.units[0].cell = Vector2i(2, 0)
	low_boss.units[1].cell = Vector2i(3, 0)
	low_boss.units[3].cell = Vector2i(4, 0)
	low_boss.actions.grid.map_size = Vector2i(5, 1)
	low_boss.actions.grounds.add(low_boss.units[0], Vector2i(1, 0), "oil")
	low_boss.actions.dice = ScriptedDice.new([11, 1], ScriptedDice.attack_sides(slow_boss) + ScriptedDice.damage_sides(slow_boss))
	await ai.play_turn(slow_boss, low_boss.actions)
	_check(slow_boss.cell == Vector2i(1, 0) and not slow_boss.fallen and not slow_boss.oil_slipped
		and slow_boss.movement_left == 2 and slow_boss.action_left == 0
		and low_boss.units[0].hit_points < low_boss.units[0].get_max_hit_points(),
		"이동력이 적은 보스도 기름 장판에 넘어지지 않고 공격")

	# seam 2: 일어난 뒤 다시 이동하지 않는다 (궁수 후퇴, 독안개 거미).
	var retreat_archer: Fixture = _fixture(true)
	var retreater: CombatUnit = retreat_archer.units[3]
	# (1,1)의 궁수가 (0,0)의 전사에게서 (2,0)으로 물러나다 넘어진다. 그 사이의 벽 (1,0)이 사선을 막는다.
	retreater.cell = Vector2i(1, 1)
	retreat_archer.units[0].cell = Vector2i(0, 0)
	retreat_archer.actions.incapacitate(retreat_archer.units[1])
	retreat_archer.units[2].cell = Vector2i(3, 1)
	retreat_archer.actions.grid.map_size = Vector2i(4, 2)
	retreat_archer.actions.grid.blocked_cells = [Vector2i(1, 0)]
	retreat_archer.actions.grounds.add(retreat_archer.units[0], Vector2i(2, 0), "oil")
	retreat_archer.actions.dice = _oil_dice(retreater, [1])
	await ai.play_turn(retreater, retreat_archer.actions)
	_check(retreater.cell == Vector2i(2, 0) and not retreater.fallen and retreater.movement_left == 2
		and retreater.action_left == 1, "후퇴 중 넘어져 일어난 궁수는 사격 대상을 못 봐도 다시 이동하지 않음")

	var fog_fall: Fixture = _fog_fixture(Vector2i.ZERO, Vector2i(10, 0), Vector2i(11, 0))
	var spider: CombatUnit = fog_fall.units[2]
	fog_fall.units[3].cell = Vector2i(11, 1)
	fog_fall.actions.grid.map_size = Vector2i(12, 2)
	fog_fall.actions.grid.blocked_cells = [Vector2i(2, 1)]
	fog_fall.actions.grounds.add(fog_fall.units[0], Vector2i(2, 0), "oil")
	fog_fall.actions.dice = _oil_dice(spider, [1])
	await ai.play_turn(spider, fog_fall.actions)
	_check(spider.cell == Vector2i(2, 0) and not spider.fallen and spider.movement_left == 1
		and spider.action_left == 1 and _fog_logs(fog_fall).is_empty(),
		"독안개 이동 중 넘어져 일어난 거미는 사거리 밖이어도 접근 이동으로 다시 걷지 않음")

	var pull_fall: Fixture = _fixture()
	var pull_boss: CombatUnit = pull_fall.units[2]
	pull_boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	pull_boss.hit_points = 45
	ScriptedDice.start_turn(pull_boss)
	pull_boss.cell = Vector2i.ZERO
	pull_fall.units[0].cell = Vector2i(6, 0)
	pull_fall.units[1].cell = Vector2i(7, 0)
	pull_fall.units[3].cell = Vector2i(7, 1)
	pull_fall.actions.grid.map_size = Vector2i(8, 2)
	pull_fall.actions.grid.blocked_cells = [Vector2i(1, 1)]
	pull_fall.actions.grounds.add(pull_fall.units[0], Vector2i(1, 0), "oil")
	# 사거리 3이라 (3,0)에서 끌고, 대상은 정면 칸 (4,0)에 놓인다.
	pull_fall.actions.dice = ScriptedDice.new([1], [20])
	await ai.play_turn(pull_boss, pull_fall.actions)
	_check(pull_boss.cell == Vector2i(3, 0) and not pull_boss.fallen and not pull_boss.oil_slipped
		and pull_boss.action_left == 0 and pull_fall.units[0].cell == Vector2i(4, 0),
		"기름을 지난 보스는 미끌거리지 않고 사거리까지 이동해 만능팔을 사용")

	var overload_fall: Fixture = _fixture()
	var over_boss: CombatUnit = overload_fall.units[2]
	over_boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	over_boss.hit_points = 20
	ScriptedDice.start_turn(over_boss)
	over_boss.cell = Vector2i.ZERO
	overload_fall.units[0].cell = Vector2i(2, 0)
	overload_fall.units[0].hit_points = 1
	overload_fall.units[1].cell = Vector2i(5, 0)
	overload_fall.units[3].cell = Vector2i(6, 1)
	overload_fall.actions.grid.map_size = Vector2i(7, 2)
	overload_fall.actions.grid.blocked_cells = [Vector2i(1, 1)]
	overload_fall.actions.grounds.add(overload_fall.units[0], Vector2i(1, 0), "oil")
	overload_fall.actions.dice = ScriptedDice.new([11, 1, 11, 1],
		ScriptedDice.attack_sides(over_boss) + ScriptedDice.damage_sides(over_boss)
		+ ScriptedDice.attack_sides(over_boss) + ScriptedDice.damage_sides(over_boss))
	await ai.play_turn(over_boss, overload_fall.actions)
	_check(over_boss.cell == Vector2i(4, 0) and not over_boss.fallen and not over_boss.oil_slipped
		and over_boss.movement_left == 2 and overload_fall.units[0].hit_points == 0
		and overload_fall.units[1].hit_points < overload_fall.units[1].get_max_hit_points()
		and over_boss.action_left == 0,
		"과부하 보스는 기름 위에서 넘어지지 않고 첫 대상을 처치한 뒤 두 번째 행동으로 이동해 공격")


## 반응 창이 뜨면 AI가 멈춰 기다린다. 원거리 적은 이탈 없이 물러나지 않으므로(diagonal.md 1-6),
## 주변의 전사를 떠나 만능팔을 쓰러 가는 로봇으로 확인한다.
func _reaction_pause_fixture() -> Fixture:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	ScriptedDice.start_turn(boss)
	f.units[0].cell = Vector2i(3, 4)
	f.units[0].reaction_left = 1
	f.units[1].cell = Vector2i(9, 4)
	return f


func _test_reaction_pause() -> void:
	var f: Fixture = _reaction_pause_fixture()
	var prompts: Array[int] = [0]
	f.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		if kind != "opportunity":
			f.actions.resolve_reaction(false)
			return
		prompts[0] += 1
		_check(f.actions.busy and f.units[2].action_left == 1 and f.units[2].cell == Vector2i(4, 4),
			"아군 기회 공격 창에서 이동과 행동 전에 대기")
		_resolve_later.call_deferred(f.actions)
	)
	f.actions.dice = ScriptedDice.new([6], _pull_sides())
	await ai.play_turn(f.units[2], f.actions)
	_check(prompts[0] == 1 and not f.actions.busy and f.units[2].action_left == 0
		and f.units[2].cell == Vector2i(6, 4) and f.units[1].cell == Vector2i(7, 4),
		"반응 결정 후 AI 이동과 행동 재개")
	_check(f.units[0].reaction_left == 1, "기회 공격 넘기기는 반응 유지")
	var lethal: Fixture = _reaction_pause_fixture()
	lethal.units[2].hit_points = 1
	lethal.actions.dice = ScriptedDice.new([12, 1], ScriptedDice.attack_sides(lethal.units[0], 1, "opportunity") + ScriptedDice.damage_sides(lethal.units[0], "opportunity"))
	lethal.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		lethal.actions.resolve_reaction(true)
	)
	await ai.play_turn(lethal.units[2], lethal.actions)
	_check(lethal.units[2].hit_points == 0 and lethal.units[2].action_left == 1 and lethal.units[1].cell == Vector2i(9, 4),
		"기회 공격으로 탈락한 AI는 후속 행동을 실행하지 않음")


func _resolve_later(actions: CombatActions) -> void:
	actions.resolve_reaction(false)


func _test_enemy_reactions() -> void:
	var f: Fixture = _fixture()
	f.turns.end_turn()
	f.turns.end_turn()
	var actor: CombatUnit = f.units[0]
	var reactor: CombatUnit = f.units[2]
	var prompts: Array[int] = [0]
	# 적 기회 공격이 빗나가면 아군 전사의 반격 창이 뜰 수 있다. 여기서는 적 반응의 확인 창만 센다.
	f.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		if kind != "counter":
			prompts[0] += 1
		f.actions.resolve_reaction(false)
	)
	f.actions.dice.seed = 2
	_check(await f.actions.move_to(actor, Vector2i(6, 4)), "적 전사 옆에서 아군 이동 실행")
	_check(reactor.reaction_left == 0 and prompts[0] == 0,
		"적 기회 공격은 확인 창 없이 반응을 자동 소비")
	actor.cell = Vector2i(5, 4)
	reactor.reaction_left = 1
	f.actions.dice.seed = 2
	_check(await f.actions.attack(actor, reactor), "적 전사에게 아군 공격 실행")
	_check(reactor.reaction_left == 1 and prompts[0] == 0, "공격받은 야만인은 반응을 쓰지 않음")


func _test_guards() -> void:
	var f: Fixture = _fixture()
	f.units[2].is_stunned = true
	await ai.play_turn(f.units[2], f.actions)
	_check(f.logs.is_empty() and f.units[2].action_left == 1, "기절 AI 실행 거부")
	f.units[2].is_stunned = false
	f.actions.busy = true
	await ai.play_turn(f.units[2], f.actions)
	_check(f.logs.is_empty(), "진행 중 동작이 있으면 중복 AI 실행 거부")
	f.actions.busy = false
	await ai.play_turn(f.units[0], f.actions)
	_check(f.logs.is_empty(), "아군은 AI가 조작하지 않음")
	f.turns.end_turn()
	await ai.play_turn(f.units[2], f.actions)
	_check(f.logs.is_empty(), "이전 현재 유닛은 다시 실행하지 않음")


func _test_scene() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	var battle: Node2D = main.get_node("Battle") as Node2D
	root.add_child(main)
	battle.set_process(false)
	battle.call("start_battle")
	current_scene = main
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var dice: CombatDice = CombatDice.new()
	dice.seed = 33
	ScriptedDice.arrange_turns(turns, units, units)
	var prompts: Array[int] = [0]
	actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		prompts[0] += 1
		_check(hud.reaction_dialog.visible and hud.end_button.disabled, "실제 AI 반응 창과 종료 잠금")
		hud.reaction_dialog.get_cancel_button().pressed.emit()
	)
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(7, 4)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(3, 4)
	units[3].disengage_left = 0
	# 야만인의 첫 공격은 절대실패 1로 고정해 전사의 반격 확인 창을 연다. 이후 굴림은 seed다.
	actions.dice = ScriptedDice.new([1], ScriptedDice.attack_sides(units[2])).then_seeded()
	hud.end_button.pressed.emit()
	hud.end_button.pressed.emit()
	var first_enemy: CombatUnit = turns.current_unit
	_check(not first_enemy.is_ally and hud.end_button.disabled, "실제 적 묶음 자동 진입과 입력 잠금")
	hud.end_button.pressed.emit()
	_check(turns.current_unit == first_enemy, "신호를 직접 보내도 적 턴 종료 우회 불가")
	battle.set_process(true)
	var started: Array[CombatUnit] = []
	turns.changed.connect(func() -> void:
		if turns.current_unit != null and not turns.current_unit.is_ally and turns.current_unit not in started:
			started.append(turns.current_unit)
	)
	started.append(first_enemy)
	for frame: int in range(2400):
		if actions.is_over() or (turns.current_unit != null and turns.current_unit.is_ally):
			break
		await create_timer(0.01).timeout
	_check(started.size() == 2 and started[0] == units[2] and started[1] == units[3],
		"적 묶음은 이니셔티브 전사→궁수 순서로 실행")
	_check(actions.is_over() or turns.current_unit.is_ally, "AI 완료 후 사용자 턴으로 복귀")
	_check(prompts[0] > 0, "실제 AI 공격에서 아군 반응 확인 창 연결")
	# 아군 입력은 합법 동작 API로 자동화하고 적은 실제 프레임 루프로 진행한다.
	for step: int in range(10000):
		if actions.is_over() and not battle.get("_victory_waiting"):
			break
		var actor: CombatUnit = turns.current_unit
		if actor != null and actor.is_ally and not actions.busy:
			var target: CombatUnit = null
			for unit: CombatUnit in units:
				if actions.can_target(actor, unit, "attack"):
					target = unit
					break
			if target == null:
				var destination: Vector2i = ai.approach_cell(actor, actions)
				if destination != actor.cell:
					await actions.move_to(actor, destination)
				for unit: CombatUnit in units:
					if actions.can_target(actor, unit, "attack"):
						target = unit
						break
			if target != null:
				await actions.attack(actor, target)
			if not actions.is_over():
				hud.end_button.pressed.emit()
		await create_timer(0.01).timeout
	_check(actions.is_over() and hud.get_node("Result").visible, "실제 장면 처음부터 결과 화면까지 완료")
	_check(not battle.get("_enemy_turn_running") and not hud.result_button.disabled,
		"전투 종료 후 추가 대기 없이 결과 버튼 활성")
	_check(turns.round_number < 50, "유한 라운드 안에 전투 종료")
	while battle.get("_enemy_turn_running"):
		await create_timer(0.01).timeout
	var hp: Array[int] = []
	for unit: CombatUnit in units:
		hp.append(unit.hit_points)
	await create_timer(0.4).timeout
	for index: int in range(units.size()):
		_check(units[index].hit_points == hp[index], "결과 이후 AI 추가 동작 없음")
	# signal에 자신을 캡처한 fixture 람다가 남지 않게 해제한다.
	for connection: Dictionary in turns.changed.get_connections():
		turns.changed.disconnect(connection["callable"] as Callable)
	main.queue_free()
	await process_frame


func _test_default_scene() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle: Node2D = main.get_node("Battle") as Node2D
	root.add_child(main)
	battle.set_process(false)
	battle.call("start_battle")
	current_scene = main
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var ally_starts: Array[Vector2i] = (battle.get("stages") as Array[CombatStage])[0].ally_cells
	for unit: CombatUnit in units:
		# 아군의 시작 칸은 스테이지 자원의 ally_cells가 정한다(1-1은 14×14 재배치).
		var start: Vector2i = ally_starts[units.find(unit)] if unit.is_ally else unit.start_cell
		_check(unit.cell == start and unit.hit_points == unit.get_max_hit_points(),
			"기본 배치와 최대 HP에서 전투 시작")
	var dice: CombatDice = CombatDice.new()
	dice.seed = 33
	ScriptedDice.arrange_turns(turns, units, units)
	actions.dice.seed = 33
	actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		hud.reaction_dialog.get_cancel_button().pressed.emit()
	)
	battle.set_process(true)
	for step: int in range(10000):
		if actions.is_over() and not battle.get("_victory_waiting"):
			break
		var actor: CombatUnit = turns.current_unit
		if actor != null and actor.is_ally and not actions.busy:
			var target: CombatUnit = null
			for unit: CombatUnit in units:
				if actions.can_target(actor, unit, "attack"):
					target = unit
					break
			if target == null:
				var destination: Vector2i = ai.approach_cell(actor, actions)
				if destination != actor.cell:
					await actions.move_to(actor, destination)
				for unit: CombatUnit in units:
					if actions.can_target(actor, unit, "attack"):
						target = unit
						break
			if target != null:
				await actions.attack(actor, target)
			if not actions.is_over():
				hud.end_button.pressed.emit()
		await create_timer(0.01).timeout
	_check(actions.is_over() and hud.get_node("Result").visible,
		"기본 10×10 배치에서 결과 화면까지 실제 자동 적 턴 진행")
	_check(not battle.get("_enemy_turn_running") and not hud.result_button.disabled,
		"기본 배치 전투 종료 후 AI 대기와 결과 버튼 잠금 해제")
	while battle.get("_enemy_turn_running"):
		await create_timer(0.01).timeout
	var sounds: CombatSounds = battle.get("sounds") as CombatSounds
	for cue: StringName in CombatSounds.CUES:
		while sounds.player(cue).playing:
			await process_frame
	main.queue_free()
	await process_frame
