extends SceneTree
## 실제 메인 장면과 결과 버튼에서 막 진행과 자원 유지 규칙을 검사한다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const LargeMapBattle = preload("res://tests/large_map_battle.gd")
## 전사 시작 칸에서 상자 오른쪽 진입 칸까지의 걸음(x: 상자를 돌아갈 때, y: 상자를 부순 뒤). stages/terrain-maps.md의 표와 같다.
const CRATE_STEPS: Dictionary[String, Vector2i] = {
	"1-1": Vector2i(4, 3), "1-2": Vector2i(5, 4), "1-3": Vector2i(4, 3),
	"2-1": Vector2i(5, 5), "2-2": Vector2i(6, 5), "2-3": Vector2i(8, 8),
	"3-1": Vector2i(6, 5), "3-2": Vector2i(5, 4), "3-3": Vector2i(4, 3)
}

var checks: int = 0
var failures: int = 0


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
	_test_north_high_rule()
	_test_act_progress()
	_test_terrain_layouts()
	_test_first_layout_terrain()
	_test_large_map_layout()
	await _test_large_map_battle()
	await _test_spiderling_placement_and_turns()
	await _test_mother_stages()
	await _test_novice_placements()
	await _test_first_turn_enemy_pressure()
	await _test_scrap_robot_stage()
	await _test_scrap_robot_2000_stage()
	await _test_scrap_robot_3000_stage()
	await _test_enemy_turn_speed()
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	await process_frame
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(hud.has_node("Progress"), "현재 막과 스테이지를 화면에 표시")
	if hud.has_node("Progress"):
		_check((hud.get_node("Progress") as Label).text == "1막 · 1스테이지", "첫 전투는1-1")
	for unit: CombatUnit in battle.get("units"):
		_check(unit.potions.size() == 0, "드랍 전 시작 물약은0개")
	_check_enemy_values(battle, 1)
	await _test_stage_transition(battle)
	await _test_act_change(battle)
	await _test_graduation(battle)
	_test_usage_text(battle)
	main.queue_free()
	await process_frame
	await _test_async_transition()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat progression: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _north_high_stage(size: Vector2i, heights: Dictionary[Vector2i, int],
		pits: Array[Vector2i] = []) -> CombatStage:
	var stage: CombatStage = CombatStage.new()
	stage.map_size = size
	stage.heights = heights
	stage.pits = pits
	return stage


func _test_north_high_rule() -> void:
	var taller: Array[Vector2i] = _north_high_violations(_north_high_stage(Vector2i(4, 4), {Vector2i(2, 2): 1}))
	_check(taller == [Vector2i(2, 2)], "앞 칸이 바로 뒤 칸 (x-1, y-1)보다 높으면 그 앞 칸이 위반")
	var equal: Array[Vector2i] = _north_high_violations(
		_north_high_stage(Vector2i(4, 4), {Vector2i(0, 0): 1, Vector2i(1, 1): 1, Vector2i(2, 2): 1, Vector2i(3, 3): 0}))
	_check(equal.is_empty(), "앞 칸과 바로 뒤 칸의 높이가 같거나 뒤 칸이 높으면 위반 아님")
	var sideways: Array[Vector2i] = _north_high_violations(_north_high_stage(Vector2i(4, 4),
		{Vector2i(0, 1): 1, Vector2i(1, 0): 1}))
	_check(sideways.is_empty(), "옆 뒤 칸과 앞 칸 방향의 높이는 이 규칙의 위반이 아님")
	_check(_north_high_violations(_north_high_stage(Vector2i(4, 4), {Vector2i(0, 2): 1, Vector2i(2, 0): 1})).is_empty(),
		"x=0 또는 y=0 가장자리 칸은 뒤 칸이 없어 검사하지 않음")
	var pit: Array[Vector2i] = [Vector2i(1, 1)]
	_check(_north_high_violations(_north_high_stage(Vector2i(4, 4), {Vector2i(2, 2): 1}, pit)).is_empty(),
		"뒤 칸이 구덩이인 쌍은 검사하지 않음")
	var front_pit: Array[Vector2i] = [Vector2i(2, 2)]
	_check(_north_high_violations(_north_high_stage(Vector2i(4, 4), {Vector2i(2, 2): 1}, front_pit)).is_empty(),
		"앞 칸이 구덩이인 쌍은 검사하지 않음")
	var large: Array[Vector2i] = _north_high_violations(_north_high_stage(Vector2i(14, 14), {Vector2i(13, 13): 2}))
	_check(large == [Vector2i(13, 13)], "10×10 밖의 14×14 칸도 검사")


## 바닥인 칸 (x, y)가 바닥인 (x-1, y-1)보다 높은 칸을 돌려준다.
func _north_high_violations(stage: CombatStage) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(1, stage.map_size.y):
		for x: int in range(1, stage.map_size.x):
			var cell: Vector2i = Vector2i(x, y)
			var behind: Vector2i = cell - Vector2i.ONE
			if stage.pits.has(cell) or stage.pits.has(behind):
				continue
			if stage.heights.get(cell, 0) > stage.heights.get(behind, 0):
				result.append(cell)
	return result


func _test_terrain_layouts() -> void:
	var sample: CombatStage = CombatStage.new()
	if sample.has_method("get_blocked_cells"):
		sample.blocked_cells = [Vector2i(1, 1), Vector2i(9, 9)]
		sample.scenery[Vector2i(1, 1)] = "cottage"
		var combined: Array[Vector2i] = sample.call("get_blocked_cells")
		_check(combined.size() == 5 and combined.has(Vector2i(2, 2))
			and sample.blocked_cells.size() == 2, "2×2 집의 footprint를 중복 없이 합치고 원본을 보존한다")
	var layouts: Dictionary[String, bool] = {}
	for act: int in range(1, 4):
		for number: int in range(1, 4):
			var stage: CombatStage = load("res://scenes/combat/stages/act%d_stage%d.tres" % [act, number]) as CombatStage
			var label: String = "%d-%d" % [act, number]
			var violations: Array[Vector2i] = _north_high_violations(stage)
			_check(violations.is_empty(), label + " 북고남저: 바로 뒤 칸보다 높은 칸 " + str(violations))
			_check(stage.map_size == Vector2i(14, 14), label + " 14×14 맵")
			_check_behind_props_clear(stage, label)
			_check_nothing_tall_in_front(stage, label)
			_check(stage.heights.values().any(func(height: int) -> bool: return height >= 2),
				label + " 실제 높이2 이상 고지대")
			var paths: Variant = stage.get("path_cells")
			var stones: Variant = stage.get("stone_cells")
			var scenery: Variant = stage.get("scenery")
			_check(paths is Array and not paths.is_empty() and stones is Array and not stones.is_empty(),
				label + " 실제 길·석재 배치")
			_check(scenery is Dictionary and not scenery.is_empty() and stage.has_method("get_blocked_cells"),
				label + " 실제 장식과 같은 footprint의 이동 차단")
			if not stage.has_method("get_blocked_cells"):
				continue
			var grid: CombatGrid = CombatGrid.new()
			grid.map_size = stage.map_size
			grid.heights = stage.heights.duplicate()
			grid.pits = stage.pits.duplicate()
			grid.blocked_cells = stage.call("get_blocked_cells")
			for anchor: Vector2i in stage.scenery:
				var size: Vector2i = CombatStage.SCENERY_SIZE[stage.scenery[anchor]]
				for y: int in range(size.y):
					for x: int in range(size.x):
						var footprint: Vector2i = anchor + Vector2i(x, y)
						_check(grid.is_floor(footprint) and grid.blocked_cells.has(footprint)
							and grid.height_at(footprint) == grid.height_at(anchor),
							label + " 장식의 바닥·높이·차단 footprint 일치")
			for list: Array[Vector2i] in [stage.path_cells, stage.stone_cells, stage.water_cells,
				stage.crate_cells, stage.rock_cells, stage.ally_cells]:
				for cell: Vector2i in list:
					_check(grid.is_floor(cell), label + " 재질·물체·아군 칸은 유효한 바닥")
			for cell: Vector2i in stage.crate_cells:
				grid.props.append(CombatGrid.Prop.new(cell, "crate"))
			for cell: Vector2i in stage.rock_cells:
				grid.props.append(CombatGrid.Prop.new(cell, "rock"))
			for cell: Vector2i in stage.ally_cells:
				_check(not grid.is_blocked(cell), label + " 아군 스폰을 장식·물체가 막지 않음")
			var actor: CombatUnit = CombatUnit.new()
			actor.cell = stage.ally_cells[0]
			for y: int in range(stage.map_size.y):
				for x: int in range(stage.map_size.x):
					var cell: Vector2i = Vector2i(x, y)
					if grid.is_floor(cell) and not grid.is_blocked(cell) and cell != actor.cell:
						_check(not grid.path_to(actor, cell).is_empty(), label + " 보행 연결: " + str(cell))
			var enemies: Node = stage.enemies.instantiate()
			for unit: CombatUnit in enemies.get_children():
				_check(grid.is_floor(unit.start_cell) and not grid.is_blocked(unit.start_cell)
					and not grid.path_to(actor, unit.start_cell).is_empty(), label + " 적 스폰과 보행 교전 경로")
				if unit.kind == CombatUnit.Kind.MOTHER_SPIDER:
					_check(grid.empty_bordering_cells(unit.start_cell).size() >= 2, label + " 엄마 거미 소환 여유")
			_check_prop_routes(stage, grid, actor, enemies, label)
			enemies.free()
			actor.free()
			var signature: String = var_to_str([stage.heights, paths, stones, scenery])
			_check(not layouts.has(signature), label + " 독립적으로 배치한 지형")
			layouts[signature] = true


## 첫 판용 1-1(#900)은 지형을 그대로 쓰고 상자와 적만 바꾼다. 바꾼 자리도 배치 규칙을 지키고 바위 굴림에 닿는 적이 있다.
func _test_first_layout_terrain() -> void:
	var usual: CombatStage = load("res://scenes/combat/stages/act1_stage1.tres") as CombatStage
	var stage: CombatStage = usual.first_layout()
	var label: String = "첫 판용 1-1"
	for property: Dictionary in stage.get_script().get_script_property_list():
		if property.name not in ["crate_cells", "enemies"] and property.usage & PROPERTY_USAGE_STORAGE:
			_check(stage.get(property.name) == usual.get(property.name), "%s: 지금 배치와 같은 값 %s" % [label, property.name])
	_check(usual.crate_cells == [Vector2i(4, 9)] and usual.enemies != stage.enemies, label + ": 지금 배치를 바꾸지 않음")
	_check_behind_props_clear(stage, label)
	_check_nothing_tall_in_front(stage, label)
	var actor: CombatUnit = CombatUnit.new()
	actor.cell = stage.ally_cells[0]
	var actions: CombatActions = CombatActions.new()
	var grid: CombatGrid = actions.grid
	grid.map_size = stage.map_size
	grid.heights = stage.heights.duplicate()
	grid.pits = stage.pits.duplicate()
	grid.blocked_cells = stage.get_blocked_cells()
	grid.props.append(CombatGrid.Prop.new(stage.crate_cells[0], "crate"))
	var rock: CombatGrid.Prop = CombatGrid.Prop.new(stage.rock_cells[0], "rock")
	grid.props.append(rock)
	_check(grid.is_floor(stage.crate_cells[0]) and stage.crate_cells[0] not in grid.blocked_cells, label + ": 상자는 빈 바닥")
	var enemies: Node = stage.enemies.instantiate()
	_check(enemies.get_child_count() == 3, label + ": 적 3마리")
	for unit: CombatUnit in enemies.get_children():
		_check(unit.kind == CombatUnit.Kind.SPIDERLING and not unit.is_ally and not grid.is_blocked(unit.start_cell)
			and not grid.path_to(actor, unit.start_cell).is_empty(), label + ": 새끼 거미의 보행 교전 경로 " + str(unit.start_cell))
		unit.cell = unit.start_cell
		grid.units.append(unit)
	actor.cell = rock.cell + Vector2i.LEFT
	_check(not actions.preview_rock(actor, rock).collisions.is_empty(), label + ": 바위를 굴리면 적에게 닿음")
	enemies.free()
	actor.free()
	for number: int in range(2, 4):
		var other: CombatStage = load("res://scenes/combat/stages/act1_stage%d.tres" % number) as CombatStage
		_check(other.first_layout() == other, "1-%d에는 첫 판용 배치가 없음" % number)


## 바위·상자의 (x-1, y-1) 칸에는 스폰, 다른 바위·상자, 장식을 두지 않는다(#515 5번).
func _check_behind_props_clear(stage: CombatStage, label: String) -> void:
	var spawns: Array[Vector2i] = stage.ally_cells.duplicate()
	var enemies: Node = stage.enemies.instantiate()
	for unit: CombatUnit in enemies.get_children():
		spawns.append(unit.start_cell)
	enemies.free()
	var props: Array[Vector2i] = stage.crate_cells + stage.rock_cells
	var blocked: Array[Vector2i] = stage.get_blocked_cells()
	for prop: Vector2i in props:
		var behind: Vector2i = prop - Vector2i.ONE
		_check(not spawns.has(behind) and not props.has(behind) and not blocked.has(behind),
			label + " 바위·상자 뒤 칸 " + str(behind) + "에 스폰·물체·장식 없음")


## 나무와 집은 화면에서 뒤쪽 칸을 가리므로 시작 칸·상자·바위의 앞쪽 세 칸에 두지 않는다(#1011).
func _check_nothing_tall_in_front(stage: CombatStage, label: String) -> void:
	var tall: Array[Vector2i] = []
	var kinds: Dictionary[Vector2i, String] = stage.scenery_cell_kinds()
	for cell: Vector2i in kinds:
		if kinds[cell] != "ruin_wall":
			tall.append(cell)
	var shown: Array[Vector2i] = stage.ally_cells + stage.crate_cells + stage.rock_cells
	var enemies: Node = stage.enemies.instantiate()
	for unit: CombatUnit in enemies.get_children():
		shown.append(unit.start_cell)
	enemies.free()
	for cell: Vector2i in shown:
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			_check(cell + step not in tall, "%s %s 앞을 나무·집이 가리지 않음: %s" % [label, cell, cell + step])


func _check_prop_routes(stage: CombatStage, grid: CombatGrid, actor: CombatUnit,
		enemies: Node, label: String) -> void:
	_check(stage.crate_cells.size() == 1 and stage.rock_cells.size() == 1, label + " 기존 상자·바위 각1개 유지")
	if stage.crate_cells.size() != 1 or stage.rock_cells.size() != 1:
		return
	for enemy: CombatUnit in enemies.get_children():
		enemy.cell = enemy.start_cell
		grid.units.append(enemy)
		if enemy.kind == CombatUnit.Kind.MOTHER_SPIDER:
			_check(grid.empty_bordering_cells(enemy.cell).size() == 4, label + " 엄마 거미의 상하좌우 칸이 모두 비어 있음(#1011)")
	var crate: CombatGrid.Prop = grid.prop_at(stage.crate_cells[0])
	var gate: Vector2i = crate.cell + Vector2i.RIGHT
	var detour: Array[Vector2i] = grid.path_to(actor, gate)
	grid.props.erase(crate)
	var opened: Array[Vector2i] = grid.path_to(actor, gate)
	_check(not detour.is_empty() and not opened.is_empty() and detour.size() == CRATE_STEPS[label].x
		and opened.size() == CRATE_STEPS[label].y, label + " 상자 옆 진입 칸까지의 걸음: 우회 %d, 부순 뒤 %d" % [detour.size(), opened.size()])
	# 2-1은 강의 마른 건널목, 2-3은 길 밖의 전리품이라 부숴도 걸음이 같다(#1011).
	_check((opened.has(crate.cell) and opened.size() < detour.size()) == (label not in ["2-1", "2-3"]),
		label + " 길목 상자는 부수면 진입로가 짧아지고, 2-1·2-3 상자는 걸음을 바꾸지 않음")
	grid.props.append(crate)
	var rock: CombatGrid.Prop = grid.prop_at(stage.rock_cells[0])
	var stand: Vector2i = rock.cell + Vector2i.LEFT
	_check(not grid.path_to(actor, stand).is_empty() and grid.are_surrounding(stand, rock.cell),
		label + " 바위 공격 위치까지 보행 가능하며 기존 근접 높이 조건 충족")
	var actions: CombatActions = CombatActions.new()
	actions.grid = grid
	actor.cell = stand
	var roll: CombatProps.RockRoll = actions.preview_rock(actor, rock)
	_check(not roll.collisions.is_empty() and not roll.destroyed,
		label + " 실제 적 배치에 닿는 평지·내리막 굴림 각도")
	actor.cell = stage.ally_cells[0]


func _test_spiderling_placement_and_turns() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	_check(units.size() == 8, "1막 1스테이지는 아군2명과 새끼 거미6마리")
	if units.size() != 8:
		main.queue_free()
		await process_frame
		return
	var cells: Array[Vector2i] = [Vector2i(10, 3), Vector2i(11, 5), Vector2i(10, 8), Vector2i(11, 11), Vector2i(9, 6), Vector2i(9, 10)]
	for index: int in range(6):
		_check(units[index + 2].kind == CombatUnit.Kind.SPIDERLING
			and units[index + 2].cell == cells[index] and units[index + 2].hit_points == 1,
			"처음 배치한 새끼 거미의 종류·HP·좌표 순서")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	# 궁수(민첩 d12)는 눈 8, 나머지(민첩 d8)는 모두 눈 9다.
	turns.start(units, ScriptedDice.new([8, 5, 8, 8, 8, 8, 8, 8], [8, 12, 8, 8, 8, 8, 8, 8]))
	_check(turns.ordered_units == [units[0], units[2], units[3], units[4], units[5], units[6], units[7], units[1]],
		"이니셔티브 동점은 민첩을 먼저 비교하고 새끼끼리는 배치 좌표 순서")
	# 궁수의 가장 낮은 눈이 5라 새끼 거미는 모두 6 이상이다. 눈이 같은 마지막 셋은 배치 순서로 행동한다.
	var rolls: Array[int] = [3, 5, 9, 8, 7, 6, 6, 6]
	turns.start(units, ScriptedDice.new([2, 1, 8, 7, 6, 5, 5, 5], [8, 12, 8, 8, 8, 8, 8, 8]))
	for index: int in range(units.size()):
		var unit: CombatUnit = units[index]
		_check(unit.initiative_roll == rolls[index] and unit.get_initiative() == rolls[index],
			"1막 1스테이지는 주사위 레벨과 장비 민첩 가감이 모두 0이라 각 유닛의 원래 눈과 이니셔티브가 지정한 눈과 같다")
	var actions: CombatActions = battle.get("actions") as CombatActions
	for index: int in range(2, 8):
		_check(turns.current_unit == units[index] and units[index].action_left == 1,
			"새끼 거미는 각자 이니셔티브 순서의 자기 턴으로 진입")
		var destination: Vector2i = cells[index - 2] + Vector2i.UP
		_check(actions.grid.is_floor(destination) and not actions.grid.is_blocked(destination),
			"새끼 이동 fixture의 목적지는 장애물이 없는 바닥")
		_check(await actions.move_to(units[index], destination)
			and units[index].movement_left == 5, "새끼 거미는 자기 턴에 자기 이동력으로 이동")
		for waiting: int in range(index + 1, 8):
			_check(units[waiting].cell == cells[waiting - 2] and units[waiting].movement_left == 6,
				"다른 새끼의 이동은 대기 중인 새끼의 위치·이동력을 바꾸지 않음")
		turns.end_turn()
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var spiderling_portraits: int = 0
	for portrait: Node in hud.order_bar.find_children("*", "Button", true, false):
		if "새끼 거미" in (portrait as Button).accessibility_name:
			spiderling_portraits += 1
	_check(spiderling_portraits == 6, "턴 순서 바는 새끼 거미6마리의 초상을 표시")
	main.queue_free()
	await process_frame


func _check_enemy_values(battle: Node2D, act: int) -> void:
	var expected: Dictionary = {
		CombatUnit.Kind.WARRIOR: [12, 3, 0, 1], CombatUnit.Kind.ARCHER: [14, 0, 0, 1],
		CombatUnit.Kind.SPIDERLING: [1, 3, 0, 1],
		CombatUnit.Kind.FOG_SPIDER: [12, 3, 0, 1],
		CombatUnit.Kind.MOTHER_SPIDER: [20, 3, 1, 2],
		CombatUnit.Kind.SCRAP_ROBOT_1000: [40, 3, 2, 2],
		CombatUnit.Kind.SCRAP_ROBOT_2000: [45, 3, 3, 2],
		CombatUnit.Kind.SCRAP_ROBOT_3000: [50, 3, 4, 2]
	}
	for unit: CombatUnit in battle.get("units"):
		if unit.is_ally:
			_check(unit.get_attack_bonus() == 0
				and unit.get_defense_bonus() == 0,
				"막 강화는 아군 기본 공격·방어 가산를 바꾸지 않음")
			continue
		var values: Array = expected[unit.kind]
		_check(unit.get_max_hit_points() == values[0] and unit.hit_points == values[0]
			and unit.get_attack_bonus() == values[1] and unit.get_defense_bonus() == values[2]
			and unit.get_damage_bonus() == values[3], "%d막 실제 적의 HP·공격·방어 가산·피해" % act)


func _test_mother_stages() -> void:
	var placements: Dictionary = {
		3: [Vector2i(12, 3), Vector2i(10, 5), Vector2i(11, 8), Vector2i(9, 11), Vector2i(11, 1), Vector2i(9, 2), Vector2i(12, 10)],
		6: [Vector2i(9, 4), Vector2i(9, 7), Vector2i(9, 10), Vector2i(11, 2), Vector2i(11, 9),
			Vector2i(11, 5), Vector2i(11, 7), Vector2i(10, 12), Vector2i(12, 11)]
	}
	for stage: int in [3, 6]:
		var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
		root.add_child(main)
		var battle: Node2D = main.get_node("Battle") as Node2D
		battle.set_process(false)
		battle.call("start_battle")
		var progress: CombatActProgress = battle.get("progress") as CombatActProgress
		progress.stage_index = stage
		battle.call("_start_stage", true)
		battle.call("start_battle")
		var units: Array[CombatUnit] = battle.get("units")
		_check(units.size() == 2 + placements[stage].size(), "%d막 1스테이지의 처음 배치한 적" % progress.act_number())
		if units.size() != 2 + placements[stage].size():
			main.queue_free()
			await process_frame
			continue
		var mothers: Array[CombatUnit] = []
		var fog_spiders: Array[CombatUnit] = []
		# 2막: 새끼4·엄마·새끼2, 3막: 새끼3·독안개(#463)·엄마·새끼3·독안개(#702).
		var kinds: Dictionary = {
			3: [0, 0, 0, 0, 1, 0, 0],
			6: [0, 0, 0, 2, 1, 0, 0, 0, 2]
		}
		for index: int in range(placements[stage].size()):
			var unit: CombatUnit = units[index + 2]
			var kind_code: int = kinds[stage][index]
			var is_fog: bool = kind_code == 2
			var is_mother: bool = kind_code == 1
			var expected_kind: CombatUnit.Kind = CombatUnit.Kind.SPIDERLING
			if is_fog:
				expected_kind = CombatUnit.Kind.FOG_SPIDER
			elif is_mother:
				expected_kind = CombatUnit.Kind.MOTHER_SPIDER
			_check(unit.cell == placements[stage][index] and unit.kind == expected_kind,
				"엄마·독안개·새끼의 종류·수·시작 좌표를 실제 스테이지에 연결")
			if is_fog:
				fog_spiders.append(unit)
				_check(unit.movement_left == 6 and unit.hit_points == 12, "실제 독안개 거미는 이동력6·HP12에서 시작")
			if is_mother:
				mothers.append(unit)
				_check(unit.movement_left == 6 and unit.hit_points == 20, "실제 엄마는 이동력6·HP20에서 시작")
		var turns: CombatTurns = battle.get("turns") as CombatTurns
		var desired: Array[CombatUnit] = [units[0], units[1]]
		desired.append_array(mothers)
		ScriptedDice.arrange_turns(turns, units, desired)
		turns.end_turn()
		turns.end_turn()
		var actions: CombatActions = battle.get("actions") as CombatActions
		actions.dice = ScriptedDice.new([1], [4]).then_seeded()
		await (battle.get("enemy_ai") as CombatEnemyAi).play_turn(mothers[0], actions)
		var child: CombatUnit = units.back()
		_check(units.size() == 3 + placements[stage].size() and child.kind == CombatUnit.Kind.SPIDERLING
			and child.get_parent() == battle.get_node("Units") and child.is_inside_tree()
			and actions.grid.unit_at(child.cell) == child and turns.is_turn_finished(child),
			"실제 AI가 만든 새끼를 장면·점유 칸·대기 중 턴에 함께 연결")
		var portraits: Dictionary = (battle.get_node("UI/TurnHud") as CombatTurnHud).get("_portraits")
		var tooltip: String = (portraits[child] as Button).tooltip_text
		_check(tooltip.is_empty() and (portraits[child] as Button).accessibility_name == child.get_display_name(), "생성한 새끼의 초상도 이름 상자 없이 접근성 이름만 가진다: " + tooltip)
		var loot: CombatLoot = battle.get("loot") as CombatLoot
		# 검사용으로 드랍 풀을 물약 하나로 좁힌다. 카탈로그 조회는 그대로 둔다.
		loot._data["extra_drop_chance"] = 1.0
		loot._data["items"] = [loot.definition("healing_potion").merged({"weight": 1}, true)]
		for mother: CombatUnit in mothers:
			actions.incapacitate(mother)
		for fog_spider: CombatUnit in fog_spiders:
			actions.incapacitate(fog_spider)
		actions.changed.emit()
		_check(child.hit_points == 1 and child.visible and child in turns.ordered_units
			and not actions.is_victory() and progress.rewards.is_empty(),
			"엄마가 모두 탈락해도 생성한 새끼를 보존하고 전투 지속")
		for unit: CombatUnit in units:
			if not unit.is_ally and unit != child and unit.kind == CombatUnit.Kind.SPIDERLING:
				actions.incapacitate(unit)
		actions.changed.emit()
		_check(not actions.is_victory() and progress.rewards.is_empty(), "생성한 새끼까지 처치해야 승리")
		actions.incapacitate(child)
		actions.changed.emit()
		_check(actions.is_victory() and progress.rewards.size() == (2 if stage == 3 else 4),
			"보장1개에 엄마·독안개 거미 합쳐 1마리·3마리분만 추가 드랍하고 처음·생성 새끼는 모두 제외")
		main.queue_free()
		await process_frame


func _test_novice_placements() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	var expected: Dictionary = {
		1: [[CombatUnit.Kind.WARRIOR, Vector2i(10, 2)]],
		4: [[CombatUnit.Kind.WARRIOR, Vector2i(9, 3)], [CombatUnit.Kind.ARCHER, Vector2i(10, 6)],
			[CombatUnit.Kind.WARRIOR, Vector2i(11, 8)]],
		7: [[CombatUnit.Kind.WARRIOR, Vector2i(10, 5)], [CombatUnit.Kind.WARRIOR, Vector2i(10, 10)],
			[CombatUnit.Kind.ARCHER, Vector2i(13, 4)], [CombatUnit.Kind.WARRIOR, Vector2i(11, 8)],
			[CombatUnit.Kind.ARCHER, Vector2i(13, 9)]]
	}
	for index: int in range(9):
		var party: Array[CombatUnit] = battle.get("party")
		for ally: CombatUnit in party:
			ally.facing_left = true
		progress.stage_index = index
		battle.call("_start_stage", true)
		battle.call("start_battle")
		# 9개 맵 모두 14×14로 재배치했다(#612~#615). 1-1만 아군 시작 칸이 다르다.
		var allies_start: Array[Vector2i] = [Vector2i(2, 7), Vector2i(1, 8)]
		if index == 0:
			allies_start = [Vector2i(2, 8), Vector2i(1, 9)]
		_check(party[0].cell == allies_start[0] and party[1].cell == allies_start[1]
			and not party[0].facing_left and not party[1].facing_left,
			"모든 스테이지에서 아군이 왼쪽 두 칸에서 오른쪽을 보고 시작")
		_check(battle.get("map_size") == Vector2i(14, 14), "9개 맵 모두 14×14 사각 맵")
		_check_enemy_values(battle, progress.act_number())
		if not expected.has(index):
			continue
		var enemies: Array[CombatUnit] = []
		for unit: CombatUnit in battle.get("units"):
			if not unit.is_ally:
				enemies.append(unit)
		_check(enemies.size() == expected[index].size(), "%d막 2스테이지 풋내기 수" % progress.act_number())
		for enemy: int in range(mini(enemies.size(), expected[index].size())):
			_check(enemies[enemy].kind == expected[index][enemy][0]
				and enemies[enemy].cell == expected[index][enemy][1], "2스테이지 풋내기 종류와 좌표")
	main.queue_free()
	await process_frame


## #751: 2-1·3-2 조정 뒤 첫 턴 적 보행 근접 공격은 2-1의 새끼 거미 2마리뿐이고, 3-2 적 궁수만 3보 이동 후 전사를 사격한다.
func _test_first_turn_enemy_pressure() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	progress.stage_index = 3
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var party: Array[CombatUnit] = battle.get("party")
	var units: Array[CombatUnit] = battle.get("units")
	# MonsterBaseline의 새끼 거미 이동력 8은 옛 거리 기준이라 대각 이동 문서 4장의 비율(0.7배)로 6을 쓴다(실제 이동력 8은
	# combat_monster_stats_test가 검사한다). 옛 거리로는 0마리였지만 대각선으로 걸으면 위아래 끝의 두 마리가 닿는다.
	var pressing: Array[Vector2i] = []
	for unit: CombatUnit in units:
		if unit.is_ally:
			continue
		var reach: Dictionary[Vector2i, int] = actions.grid.reachable_cells(unit, 6)
		_check(not reach.is_empty(), "2-1 %s의 첫 턴 이동 범위가 비어 있지 않음" % unit.get_display_name())
		var cells: Array[Vector2i] = [unit.cell]
		cells.append_array(reach.keys())
		var hits_ally: bool = cells.any(func(cell: Vector2i) -> bool:
			return party.any(func(ally: CombatUnit) -> bool:
				return actions.grid.can_target(unit, ally, "attack", cell)))
		if hits_ally:
			pressing.append(unit.cell)
	pressing.sort()
	_check(pressing == ([Vector2i(9, 2), Vector2i(9, 11)] as Array[Vector2i]), "2-1 첫 턴에 걸어서 아군을 치는 적: %s" % [pressing])
	progress.stage_index = 7
	battle.call("_start_stage", true)
	battle.call("start_battle")
	actions = battle.get("actions") as CombatActions
	party = battle.get("party")
	units = battle.get("units")
	var ally_archer_reach: Dictionary[Vector2i, int] = actions.grid.reachable_cells(party[1])
	_check(not ally_archer_reach.is_empty(), "3-2 아군 궁수의 첫 턴 이동 범위가 비어 있지 않음")
	var ally_archer_cells: Array[Vector2i] = [party[1].cell]
	ally_archer_cells.append_array(ally_archer_reach.keys())
	for unit: CombatUnit in units:
		if unit.is_ally:
			continue
		var reach: Dictionary[Vector2i, int] = actions.grid.reachable_cells(unit)
		_check(not reach.is_empty(), "3-2 %s의 첫 턴 이동 범위가 비어 있지 않음" % unit.get_display_name())
		if unit.kind == CombatUnit.Kind.WARRIOR:
			var warrior_cells: Array[Vector2i] = [unit.cell]
			warrior_cells.append_array(reach.keys())
			var melee_hit: bool = warrior_cells.any(func(cell: Vector2i) -> bool:
				return party.any(func(ally: CombatUnit) -> bool:
					return actions.grid.can_target(unit, ally, "attack", cell)))
			_check(not melee_hit, "3-2 야만인 %s는 첫 턴 보행 근접 불가" % unit.cell)
		elif unit.kind == CombatUnit.Kind.ARCHER:
			_check(not party.any(func(ally: CombatUnit) -> bool:
				return actions.grid.can_target(unit, ally, "attack", unit.cell)),
				"3-2 적 궁수는 시작 칸에서 아군을 사격하지 않음")
			# 두 번째 궁수 (13, 9)는 #702로 더했다. 첫 턴 압박 완화(#751)의 보행 기준은 처음부터 있던 궁수 (13, 4)에만 적용한다.
			if unit.cell == Vector2i(13, 9):
				continue
			var warrior_steps: int = unit.get_movement() + 1
			var archer_steps: int = unit.get_movement() + 1
			for cell: Vector2i in reach:
				if actions.grid.can_target(unit, party[0], "attack", cell):
					warrior_steps = mini(warrior_steps, reach[cell])
				if actions.grid.can_target(unit, party[1], "attack", cell):
					archer_steps = mini(archer_steps, reach[cell])
			ScriptedDice.arrange_turns(battle.get("turns") as CombatTurns, units, [unit])
			var ai_cell: Vector2i = (battle.get("enemy_ai") as CombatEnemyAi).approach_cell(unit, actions)
			# 시작 칸 (13, 4)에서 전사 (2, 7)까지 11칸, 궁수 (1, 8)까지 12칸이고 MonsterBaseline 사거리는 8이라 3보와 4보다.
			_check(warrior_steps == 3 and archer_steps == 4 and ai_cell != unit.cell
				and actions.grid.can_target(unit, party[0], "attack", ai_cell)
				and not actions.grid.can_target(unit, party[1], "attack", ai_cell),
				"3-2 적 궁수는 첫 턴 3보 이동 후 전사만 사격 가능 (전사 %d보, 궁수 %d보, AI %s)" % [warrior_steps, archer_steps, ai_cell])
			var counter_shot: bool = ally_archer_cells.any(func(cell: Vector2i) -> bool:
				return actions.grid.can_target(party[1], unit, "attack", cell))
			_check(not counter_shot, "3-2 아군 궁수는 첫 턴 적 궁수를 사격할 수 없음")
	main.queue_free()
	await process_frame


func _test_enemy_turn_speed() -> void:
	var main: Node = _start_three_one()
	var battle: Node2D = main.get_node("Battle") as Node2D
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	for ally: CombatUnit in battle.get("party"):
		turns.end_turn()
	var stuck: CombatUnit = turns.current_unit
	stuck.movement_left = 0
	# 아무것도 하지 못한 적도 누구의 차례였고 왜 쉬었는지 볼 만큼 머문다.
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	await _check_idle_turn(battle, stuck, "이동 불가", func() -> void: battle.call("_play_enemy_turn", stuck))
	_check(not stuck.is_ally and stuck.kind == CombatUnit.Kind.SPIDERLING
		and not battle.get("_enemy_turn_running") and turns.current_unit != stuck, "까닭을 보인 뒤 차례를 넘김")
	# 기절해 건너뛴 턴도 그 유닛을 비추고 까닭을 보인 다음 넘어간다.
	var stunned: CombatUnit = turns.current_unit
	stunned.is_stunned = true
	battle.call("_on_turn_skipped", stunned)
	await _check_idle_turn(battle, stunned, "기절", func() -> void:
		battle.call("_show_skipped_turns")
		_check(battle.call("_acting_unit") == stunned and (battle.get("actions") as CombatActions).busy, "건너뛴 턴을 보이는 동안 다른 유닛은 움직이지 않음"))
	_check(battle.get("_skip_shown") == null and not (battle.get("actions") as CombatActions).busy, "건너뛴 턴을 보인 뒤 입력이 풀림")
	_check(not hud.note_tag.visible and presentation.feedback_popups().is_empty(), "까닭은 다 보인 뒤 사라지고 피해 팝업은 쓰지 않음")
	# 표가 떠 있는 동안 유닛이 지워지면 표도 스스로 사라진다.
	var gone: CombatUnit = (load("res://scenes/combat/unit.tscn") as PackedScene).instantiate() as CombatUnit
	stunned.get_parent().add_child(gone)
	hud.note_tag.show_note(gone, "대기")
	_check(hud.note_tag.visible, "까닭 표를 띄움")
	gone.free()
	await process_frame
	_check(not hud.note_tag.visible, "유닛이 없어지면 까닭 표도 사라짐")
	main.queue_free()
	await process_frame
	var normal: Dictionary = await _play_three_one_rounds(false)
	var fast: Dictionary = await _play_three_one_rounds(true)
	print("3-1 적 턴 1라운드: 보통 %d ms, Space %d ms, 새끼 거미 %d마리" % [
		normal.msec, fast.msec, normal.spiderlings])
	_check(normal.spiderlings > normal.initial_spiderlings and fast.state == normal.state,
		"Space 가속은 새끼 거미가 늘어난 3-1의 적 행동 결과를 바꾸지 않음")
	# 프레임 처리 시간은 배율과 무관해 느린 CI에서 차이가 줄어든다.
	_check(fast.msec * 4 < normal.msec * 3, "Space를 누르고 있으면 3-1 적 턴 시간이 4분의 3 아래로 줄어듦")
	_check(fast.reaction_waits, "반응 확인 창이 열리면 가속을 멈추고 새로 누른 Space로도 선택하지 않음")
	_check(fast.get("released", false), "적 턴 중 Space를 떼면 보통 속도로 돌아옴")


## play로 연 쉰 턴이 까닭을 머리 위와 기록에 보이고, 읽을 시간(기본 초를 전체 속도로 바꾼 값)이 지난 뒤 끝나는지 본다.
func _check_idle_turn(battle: Node2D, unit: CombatUnit, reason: String, play: Callable) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	# 기본 1.05초를 전체 속도 0.7로 나눈 1.5초.
	var least: float = 1.5
	# 장면을 연 긴 첫 프레임이 대기 시간에서 빠지지 않게 화면이 고르게 돌기 시작한 뒤 잰다.
	for _frame: int in 5:
		await process_frame
	var started: int = Time.get_ticks_msec()
	play.call()
	var shown: bool = false
	while battle.get("_enemy_turn_running") or battle.get("_skip_shown") != null:
		shown = shown or (hud.note_tag.visible and hud.note_tag.shown_text() == reason)
		if Time.get_ticks_msec() - started > 10000:
			break
		await process_frame
	var seconds: float = (Time.get_ticks_msec() - started) / 1000.0
	_check(shown, "쉰 까닭을 유닛 위에 띄움: " + reason)
	_check(seconds >= least - 0.05 and seconds < 10.0, "쉰 턴도 읽을 시간만큼 머묾: %s %.2f초" % [reason, seconds])
	_check("%s 턴 넘김: %s" % [unit.get_display_name(), reason] in "\n".join(PackedStringArray(hud.log_lines())), "쉰 까닭을 기록에 남김: " + reason)


## 아군이 먼저, 적은 배치 순서로 행동하는 3-1을 준비한다.
func _start_three_one() -> Node:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get("progress") as CombatActProgress).stage_index = 6
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	ScriptedDice.arrange_turns(battle.get("turns") as CombatTurns, units, units)
	(battle.get("actions") as CombatActions).dice.seed = 221
	return main


## 아군은 바로 턴을 넘기고 적 두 라운드의 실제 진행 시간을 잰다.
func _play_three_one_rounds(fast: bool) -> Dictionary:
	var main: Node = _start_three_one()
	var battle: Node2D = main.get_node("Battle") as Node2D
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	space.pressed = fast
	Input.parse_input_event(space)
	var initial_spiderlings: int = 0
	for unit: CombatUnit in battle.get("units"):
		if unit.kind == CombatUnit.Kind.SPIDERLING and unit.hit_points > 0:
			initial_spiderlings += 1
	var result: Dictionary = {"initial_spiderlings": initial_spiderlings, "spiderlings": 0, "reaction_waits": false}
	battle.set_process(true)
	var started: int = Time.get_ticks_msec()
	while turns.round_number < 2 and not actions.is_over() and Time.get_ticks_msec() - started < 90000:
		var actor: CombatUnit = turns.current_unit
		if actor != null and actor.is_ally and not battle.get("_enemy_turn_running"):
			# 반응 선택 창 대기 없이 같은 적 행동을 비교한다.
			turns.end_turn()
			# 묶음을 넘길 때 되찾는 반응까지 없앤다. 대각선도 주변이라 기회 공격 창이 자주 열린다.
			for ally: CombatUnit in battle.get("party"):
				ally.reaction_left = 0
		elif fast and not result.reaction_waits and battle.get("_enemy_turn_running"):
			# 배율은 다음 프레임의 battle._process에서 적용된다.
			await process_frame
		if fast and not result.reaction_waits and battle.get("_enemy_turn_running") and Engine.time_scale > 1.0:
			_check(Engine.time_scale == 4.0 and "Space: 빠르게" in hud.round_label.text,
				"적 턴에 Space를 누르고 있으면 빨라지고 안내를 표시")
			var chosen: Array[bool] = []
			var choose: Callable = func(use_reaction: bool) -> void: chosen.append(use_reaction)
			hud.reaction_selected.connect(choose)
			hud.show_reaction("opportunity", "검사")
			await process_frame
			await process_frame
			# 창이 열린 뒤 다시 눌렀다 뗀 Space도 포커스된 선택 버튼을 누르지 않는다.
			for pressed: bool in [false, true, false]:
				space.pressed = pressed
				Input.parse_input_event(space)
				await process_frame
			result.reaction_waits = Engine.time_scale == 1.0 and hud.reaction_dialog.visible and chosen.is_empty()
			hud.call("_hide_reaction")
			hud.reaction_selected.disconnect(choose)
			# 창을 닫은 뒤 손을 뗀 상태의 battle._process가 배율을 되돌린다.
			await process_frame
			result.released = Engine.time_scale == 1.0 and battle.get("_enemy_turn_running")
			space.pressed = true
			Input.parse_input_event(space)
		await process_frame
	result.msec = Time.get_ticks_msec() - started
	# #702로 3-1이 11유닛이 되어 한 라운드에 약 16초(보통 속도)가 걸려 한 라운드만 잰다.
	_check(turns.round_number == 2, "3-1 적 턴 한 라운드를 제한 시간 안에 마침")
	_check(turns.current_unit.is_ally and not "Space: 빠르게" in hud.round_label.text, "아군 턴에는 Space 안내를 숨김")
	space.pressed = false
	Input.parse_input_event(space)
	await process_frame
	var state: Array[String] = []
	for unit: CombatUnit in battle.get("units"):
		state.append("%s %s %d" % [unit.get_display_name(), unit.cell, unit.hit_points])
		if unit.kind == CombatUnit.Kind.SPIDERLING and unit.hit_points > 0:
			result.spiderlings += 1
	result.state = state
	main.queue_free()
	await process_frame
	return result


func _test_scrap_robot_stage() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	progress.stage_index = 2
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	_check(units.size() == 3 and units[2].kind == CombatUnit.Kind.SCRAP_ROBOT_1000
		and units[2].cell == Vector2i(9, 4), "1막 3스테이지에 고철로봇-1000 한 마리 배치")
	var boss: CombatUnit = units[2]
	boss.hit_points = 2
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	ScriptedDice.arrange_turns(turns, units, units)
	turns.end_turn()
	turns.end_turn()
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(boss.hit_points == 0 and boss not in turns.ordered_units
		and hud.result_label.text == "승리", "실제 보스 자기 피해 전투 불능이 승리 UI로 연결")
	_check(progress.rewards.size() >= 1 and progress.rewards.size() <= 2,
		"보스 승리도 보장 아이템 1개와 한 마리분 추가 드랍 적용")
	hud.result_button.pressed.emit()
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	_check(battle.hub_screen == null and preparation.visible, "보스 자기 피해 승리 뒤 정비 단계 진입")
	_finish_preparation(battle)
	_check(battle.hub_screen != null and not preparation.visible, "막의 마지막 정비를 마치면 거점 시설이 열림")
	battle.hub_screen.leave_button.pressed.emit()
	_check(preparation.visible and preparation.rewards.is_empty(), "거점을 나가면 장착할 정비가 한 번 더 열림")
	_finish_preparation(battle)
	_check(progress.stage_index == 3 and hud.progress_label.text == "2막 · 1스테이지",
		"보스 정비를 마치면 다음 막으로 진행")
	main.queue_free()
	await process_frame


func _test_scrap_robot_2000_stage() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	progress.stage_index = 5
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	_check(units.size() == 3 and units[2].kind == CombatUnit.Kind.SCRAP_ROBOT_2000
		and units[2].cell == Vector2i(12, 3) and units[2].hit_points == 45,
		"2막 3스테이지에 HP45 고철로봇-2000 한 마리 배치")
	if units.size() != 3 or units[2].kind != CombatUnit.Kind.SCRAP_ROBOT_2000:
		main.queue_free()
		await process_frame
		return
	var boss: CombatUnit = units[2]
	boss.cell = Vector2i(4, 4)
	units[0].cell = Vector2i(1, 1)
	units[1].cell = Vector2i(7, 4)
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	ScriptedDice.arrange_turns(turns, units, [units[2], units[0], units[1]])
	var actions: CombatActions = battle.get("actions") as CombatActions
	actions.dice = ScriptedDice.new([6], [6])
	_check(actions.pull(boss, units[1]) and units[1].cell == Vector2i(5, 4),
		"실제 2000 보스 전투의 만능팔이 대상 위치와 화면 상태를 갱신")
	# 이후 승리 보상은 판정 fixture와 별도 RNG로 생성한다.
	actions.dice = CombatDice.new()
	actions.dice.seed = 321
	boss.hit_points = 2
	for turn: int in range(3):
		turns.end_turn()
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(boss.hit_points == 0 and hud.result_label.text == "승리"
		and progress.rewards.size() >= 1 and progress.rewards.size() <= 2,
		"2000도 자기 피해 승리와 보장1개·일반 추가 드랍을 계승")
	hud.result_button.pressed.emit()
	_finish_rewards(battle)
	_check(progress.stage_index == 6 and hud.progress_label.text == "3막 · 1스테이지",
		"2000 보스 정비 뒤 3막 진행")
	main.queue_free()
	await process_frame


func _test_scrap_robot_3000_stage() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	progress.stage_index = 8
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	_check(units.size() == 3 and units[2].kind == CombatUnit.Kind.SCRAP_ROBOT_3000
		and units[2].cell == Vector2i(12, 5) and units[2].hit_points == 50,
		"3막 3스테이지에 HP50 고철로봇-3000 한 마리 배치")
	if units.size() != 3 or units[2].kind != CombatUnit.Kind.SCRAP_ROBOT_3000:
		main.queue_free()
		await process_frame
		return
	var boss: CombatUnit = units[2]
	boss.hit_points = 25
	units[0].cell = Vector2i(12, 4)
	units[1].cell = Vector2i(12, 6)
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	ScriptedDice.arrange_turns(turns, units, [units[2], units[0], units[1]])
	var actions: CombatActions = battle.get("actions") as CombatActions
	_check(not actions.grid.is_blocked(units[0].cell) and not actions.grid.is_blocked(units[1].cell)
		and actions.grid.are_surrounding(boss.cell, units[0].cell) and actions.grid.are_surrounding(boss.cell, units[1].cell),
		"3000 회전 fixture의 두 아군은 장애물 없는 주변 바닥에 배치")
	actions.dice = ScriptedDice.new([1, 2, 1, 2], [8, 12, 12, 12])
	_check(await actions.spin(boss) and units[0].hit_points == 4 and units[1].hit_points == 2
		and boss.action_left == 1 and boss.hit_points == 23,
		"실제 3000 과부하 턴 시작 자기 피해 뒤 회전회오리가 두 아군과 화면을 갱신")
	# 이후 승리 보상은 판정 fixture와 별도 RNG로 생성한다.
	actions.dice = CombatDice.new()
	actions.dice.seed = 321
	boss.hit_points = 2
	for turn: int in range(3):
		turns.end_turn()
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(boss.hit_points == 0 and hud.result_label.text == "승리"
		and progress.rewards.size() >= 1 and progress.rewards.size() <= 2,
		"최종 보스 자기 피해 전투 불능도 승리·보장1개·일반 추가 드랍으로 연결")
	hud.result_button.pressed.emit()
	_check((battle.get_node("UI/Preparation") as CombatPreparation).visible,
		"최종 보스 승리 뒤 정비 단계 진입")
	_finish_rewards(battle)
	_check(progress.graduated and hud.result_label.text == "3막 졸업",
		"최종 보스 정비를 마치면 3막 졸업")
	main.queue_free()
	await process_frame


func _test_async_transition() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var dice: CombatDice = CombatDice.new()
	dice.seed = 33
	turns.start(battle.get("units"), dice)
	hud.end_button.pressed.emit()
	hud.end_button.pressed.emit()
	battle.set_process(true)
	await process_frame
	await process_frame
	_check(battle.get("_enemy_turn_running"), "실제 적 턴 타이머가 실행 중")
	_win(battle)
	_check(battle.get("_victory_waiting") and not hud.get_node("Result").visible,
		"적 턴 중 마지막 적 처치 직후에는 사라짐 연출과 승리 여운 동안 결과 창을 숨김(#728)")
	hud.result_button.pressed.emit()
	_check(hud.progress_label.text == "1막 · 1스테이지", "실제 AI await 및 승리 대기 중 전환 신호 거부")
	var deadline: int = Time.get_ticks_msec() + 3000
	while (battle.get("_enemy_turn_running") or battle.get("_victory_waiting")) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	battle.set_process(false)
	battle.call("start_battle")
	_check(not battle.get("_enemy_turn_running") and not battle.get("_victory_waiting")
		and hud.get_node("Result").visible and not hud.result_button.disabled,
		"적 턴 await와 승리 대기 완료 뒤 결과 창 표시 및 버튼 잠금 해제")
	hud.result_button.pressed.emit()
	_finish_rewards(battle)
	await process_frame
	_check_enemy_values(battle, int((battle.get("progress") as CombatActProgress).stage_index) / 3 + 1)
	_check(hud.progress_label.text == "1막 · 2스테이지"
		and not hud.get_node("Result").visible, "이전 적 턴 처리 종료 뒤 다음 전투로 진입")
	main.queue_free()
	await process_frame


func _test_act_progress() -> void:
	var progress: CombatActProgress = CombatActProgress.new(9)
	_check(progress.act_number() == 1 and progress.stage_in_act() == 1 and progress.starts_act(),
		"장면 없이 1막 1스테이지에서 시작")
	progress.stage_index = 2
	_check(progress.is_last_in_act() and not progress.is_final_stage(), "1막 마지막 스테이지")
	progress.advance()
	_check(progress.stage_index == 3 and progress.starts_act() and not progress.graduated,
		"정비 뒤 다음 막 첫 스테이지")
	progress.stage_index = 8
	progress.advance()
	_check(progress.graduated and progress.stage_index == 8, "마지막 스테이지 정비 뒤 3막 졸업")
	var loot: CombatLoot = CombatLoot.new()
	var dice: CombatDice = CombatDice.new()
	dice.seed = 7
	progress.begin_stage()
	progress.record_victory(loot, 2, dice)
	var first: Array[Dictionary] = progress.rewards
	progress.record_victory(loot, 2, dice)
	_check(not first.is_empty() and is_same(progress.rewards, first),
		"승리 기록은 스테이지마다 드랍을 한 번만 굴림")
	progress.begin_stage()
	_check(progress.rewards.is_empty(), "다음 스테이지 시작에서 드랍 비움")
	_test_party_level_rules()
	_test_stage_gold()


## 스테이지를 깰 때마다 막의 골드를 한 번 받는다(#1165). 1막 25, 2막 35, 3막 0이라 거점 앞의 합은 75와 180이다.
func _test_stage_gold() -> void:
	var progress: CombatActProgress = CombatActProgress.new(9)
	var loot: CombatLoot = CombatLoot.new()
	var dice: CombatDice = CombatDice.new()
	dice.seed = 7
	_check(loot.gold == 0 and loot.refining_stones == 0, "새 런은 골드와 재련석이 0")
	var totals: Array[int] = []
	for stage: int in range(9):
		progress.stage_index = stage
		progress.begin_stage()
		progress.record_victory(loot, 0, dice)
		progress.record_victory(loot, 0, dice)
		totals.append(loot.gold)
	_check(totals == [25, 50, 75, 110, 145, 180, 180, 180, 180] and loot.bag.is_empty() and loot.refining_stones == 0,
		"승리마다 골드를 한 번만 더하고 가방 칸을 쓰지 않음: %s" % [totals])
	loot.gold = CombatLoot.CURRENCY_LIMIT - 1
	progress.stage_index = 0
	progress.begin_stage()
	progress.record_victory(loot, 0, dice)
	_check(loot.gold == CombatLoot.CURRENCY_LIMIT, "저장이 받아들이는 상한을 넘겨 받지 않음")


## 파티 주사위 레벨(#477): 막의 마지막 스테이지를 이길 때만 +1.
func _test_party_level_rules() -> void:
	var progress: CombatActProgress = CombatActProgress.new(9)
	var loot: CombatLoot = CombatLoot.new()
	var dice: CombatDice = CombatDice.new()
	dice.seed = 11
	_check(progress.level == 0, "새 게임은 레벨 0")
	progress.begin_stage()
	progress.record_victory(loot, 1, dice)
	_check(progress.level == 0, "막의 첫 스테이지 승리는 레벨을 올리지 않음")
	progress.stage_index = 2
	progress.begin_stage()
	progress.record_victory(loot, 1, dice)
	progress.record_victory(loot, 1, dice)
	_check(progress.level == 1, "1막 마지막 스테이지 승리로 +1, 같은 승리를 다시 기록해도 한 번")
	progress.stage_index = 5
	progress.begin_stage()
	progress.record_victory(loot, 1, dice)
	_check(progress.level == 2, "2막 마지막 스테이지 승리로 2")
	var saved: Dictionary = progress.save_state()
	_check(saved.level == 2, "저장 본문에 파티 레벨")
	var loaded: CombatActProgress = CombatActProgress.new(9)
	loaded.load_state(saved)
	_check(loaded.level == 2, "저장한 레벨을 복원")


func _win(battle: Node2D) -> void:
	battle.call("start_battle")
	var actions: CombatActions = battle.get("actions") as CombatActions
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()


func _test_stage_transition(battle: Node2D) -> void:
	var loot: CombatLoot = battle.loot
	var stored: Dictionary = {"id": "healing_potion", "stats": {}}
	loot.bag.append(stored)
	var party: Array[CombatUnit] = []
	for unit: CombatUnit in battle.get("units"):
		if unit.is_ally:
			party.append(unit)
	var warrior: CombatUnit = party[0]
	var archer: CombatUnit = party[1]
	warrior.hit_points = 5
	warrior.second_wind_left = 0
	warrior.cross_slash_left = 0
	warrior.steel_charge_left = 0
	warrior.battle_cry_left = 0
	warrior.potions.assign(["healing_potion", "healing_potion", "healing_potion"])
	warrior.is_stunned = true
	warrior.stun_source = (battle.get("units") as Array)[2] as CombatUnit
	warrior.disengaged = true
	warrior.aegisal_left = 3
	warrior.moving_shot_ready = true
	warrior.moving_shot_spent = true
	(battle.get("actions") as CombatActions).incapacitate(archer)
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var stages: Array[CombatStage] = battle.get("stages")
	var second: CombatStage = stages[1].duplicate() as CombatStage
	second.map_size = Vector2i(14, 13)
	second.ally_cells = [Vector2i(1, 8), Vector2i(2, 8)]
	stages[1] = second
	_win(battle)
	_check(not warrior.is_stunned or (battle.get("actions") as CombatActions).save_state().clock_slots.any(
		func(slot: Array) -> bool: return slot[0] == 2),
		"승리 뒤 기절이 남았으면 시계 슬롯도 함께 유지됨")
	_check(hud.result_label.text == "승리" and hud.result_button.text == "보상 확인",
		"스테이지 승리 결과에서 보상 확인 안내")
	hud.result_button.pressed.emit()
	_finish_rewards(battle)
	await process_frame
	await process_frame
	_check((hud.get_node("Progress") as Label).text == "1막 · 2스테이지", "승리 뒤1-2 진행")
	_check(loot.bag[0] == stored, "같은 막 다음 전투는 공용 가방 보존")
	_check((battle.get_node("Map") as TileMapLayer).get_used_cells().size() == 182
		and (battle.get("actions") as CombatActions).grid.map_size == Vector2i(14, 13)
		and warrior.cell == Vector2i(1, 8), "다음 스테이지 맵과 배치 데이터를 실제 전투에 적용")
	_check(warrior.hit_points == 5 and warrior.second_wind_left == 0, "같은 막의 HP와 막당 스킬 횟수 유지")
	_check(warrior.cross_slash_left == 1 and warrior.steel_charge_left == 1 and warrior.battle_cry_left == 1,
		"다음 전투는 전투마다 스킬 횟수 회복")
	_check(archer.hit_points == 0 and not archer.visible
		and archer not in (battle.get("turns") as CombatTurns).ordered_units,
		"전투 불능 아군은 같은 막 다음 전투에 나오지 않음")
	_check(warrior.potions.size() == 3, "스테이지 전환에서 가진 물약 유지")
	_check(not warrior.is_stunned and warrior.stun_source == null and not warrior.disengaged
		and warrior.aegisal_left == 0 and not warrior.moving_shot_ready and not warrior.moving_shot_spent,
		"기절·애기살·이번 턴 효과(무빙샷)는 전투 전환에서 해제")
	_check(not hud.get_node("Result").visible, "다음 전투에서 이전 승리 창 숨김")


func _next(battle: Node2D) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_win(battle)
	await process_frame
	# 결과 버튼의 실제 포인터 입력을 사용한다.
	var point: Vector2 = root.get_final_transform() * hud.result_button.get_global_rect().get_center()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.global_position = point
	click.pressed = true
	Input.parse_input_event(click)
	await process_frame
	click.pressed = false
	Input.parse_input_event(click)
	await process_frame
	await process_frame
	_finish_rewards(battle)
	await process_frame
	_check_enemy_values(battle, int((battle.get("progress") as CombatActProgress).stage_index) / 3 + 1)


## 정비를 마친다. 막 사이의 거점 시설이 열리면 아무것도 하지 않고 나가 장착 정비까지 마친다. 거점 자체는 tests/hub_test.gd가 본다.
func _finish_rewards(battle: Node2D) -> void:
	_finish_preparation(battle)
	if battle.hub_screen != null:
		battle.hub_screen.leave_button.pressed.emit()
		_finish_preparation(battle)


func _finish_preparation(battle: Node2D) -> void:
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	var missing: int = battle.loot.bag.size() + preparation.rewards.size() - battle.loot.bag_limit()
	# 9전투 진행 검사는 가방이 차면 실제 폐기 버튼과 확인을 거쳐 공간을 확보한다.
	for index: int in range(maxi(0, missing)):
		(preparation.find_child("BagItem0", true, false) as Button).pressed.emit()
		(preparation.detail.find_child("DiscardItem", true, false) as Button).pressed.emit()
		preparation.discard_dialog.confirmed.emit()
	preparation.continue_button.pressed.emit()
	preparation.discard_dialog.confirmed.emit()


func _test_act_change(battle: Node2D) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	await _next(battle)
	_check(hud.progress_label.text == "1막 · 3스테이지", "1-2에서1-3 진행")
	_check((battle.get_node("Map") as TileMapLayer).get_used_cells().size() == 196,
		"다음 스테이지 데이터가 이전 맵 크기를 덮어씀")
	var level_party: Array[CombatUnit] = battle.get("party")
	_check(battle.progress.level == 0 and level_party[0].dice_level == 0 and level_party[0].get_max_hit_points() == 11,
		"1막 클리어 전 파티 레벨 0, 전사 최대 HP 11")
	level_party[0].hit_points = 7
	_win(battle)
	_check(battle.progress.level == 1 and level_party.all(func(unit: CombatUnit) -> bool: return unit.dice_level == 1),
		"1막 마지막 스테이지 승리 직후 파티 레벨 1이 모든 아군에 적용")
	_check(level_party[0].get_max_hit_points() == 17 and level_party[1].get_max_hit_points() == 13
		and level_party[0].hit_points == 13 and level_party[0].get_ability_modifier(CombatUnit.Ability.STRENGTH) == 1
		and CombatUnit.ability_text(level_party[0], CombatUnit.Ability.STRENGTH) == "힘 d20 +1",
		"정비 화면의 최대 HP 17·13, 잃은 HP 유지(7 → 13), 패널 표기 힘 d20 +1")
	var expected_bag: Array[Dictionary] = battle.loot.bag.duplicate(true)
	expected_bag.append_array(battle.progress.rewards)
	_check(hud.result_button.text == "보상 확인", "막 마지막 전투도 보상 확인 안내")
	hud.result_button.pressed.emit()
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	_check(preparation.continue_button.text == "거점으로", "정비 화면의 거점 안내")
	preparation.continue_button.pressed.emit()
	await process_frame
	preparation.discard_dialog.confirmed.emit()
	await process_frame
	battle.hub_screen.leave_button.pressed.emit()
	_check(preparation.continue_button.text == "다음 막 시작", "거점 뒤 정비의 다음 막 안내")
	preparation.continue_button.pressed.emit()
	await process_frame
	_check(hud.progress_label.text == "2막 · 1스테이지", "1-3 승리 뒤2-1 진행")
	_check(battle.loot.bag == expected_bag, "다음 막 시작은 미수령 보상을 더한 공용 가방 보존")
	_check_enemy_values(battle, 2)
	_check(battle.progress.level == 1 and level_party[0].hit_points == 17, "2막 시작에도 레벨 1 유지, 막 시작 회복은 새 최대 HP")
	_check((battle.get("turns") as CombatTurns).ordered_units.size() == 9,
		"새 막에서 전투 불능 아군 부활과 적 재배치")
	var party: Array[CombatUnit] = battle.get("party")
	for unit: CombatUnit in party:
		_check(unit.hit_points == unit.get_max_hit_points() and unit.second_wind_left == 1
			and unit.cross_slash_left == 1 and unit.steel_charge_left == 1 and unit.battle_cry_left == 1,
			"막 시작에 전원 HP와 기존 스킬 횟수 회복")
	_check(party[0].potions.size() == 3 and party[1].potions.size() == 0,
		"막 시작은 물약을 지급하거나 제거하지 않음")
	party[1].hit_points = 8
	party[1].aegisal_left = 4
	await _next(battle)
	_check(hud.progress_label.text == "2막 · 2스테이지" and party[1].hit_points == 8 and party[1].aegisal_left == 0,
		"같은 막에서 궁수 HP는 유지하고 애기살은 다음 전투에서 사라짐")
	# 전투 중 결과 버튼 신호를 보내도 스테이지가 바뀌지 않는다.
	hud.result_button.pressed.emit()
	_check(hud.progress_label.text == "2막 · 2스테이지", "전투 중 임의 진행 거부")


func _test_graduation(battle: Node2D) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	for label: String in ["2막 · 3스테이지", "3막 · 1스테이지",
			"3막 · 2스테이지", "3막 · 3스테이지"]:
		await _next(battle)
		_check(hud.progress_label.text == label, "정해진 순서: " + label)
	_win(battle)
	_check(hud.result_label.text == "승리" and hud.result_button.visible,
		"3-3도 졸업 전에 보상과 정비 제공")
	hud.result_button.pressed.emit()
	_finish_rewards(battle)
	_check(hud.result_label.text == "3막 졸업" and hud.result_button.text == "타이틀로",
		"3-3 승리 뒤 졸업 화면과 추가 스테이지 없음, 버튼은 타이틀로")
	# 타이틀로 전환은 tests/continue_test.gd가 본다. 여기서는 다시 온 진행 신호를 무시하는지 본다.
	battle.call("_finish_preparation")
	battle.call("start_battle")
	_check(hud.progress_label.text == "3막 · 3스테이지"
		and hud.result_label.text == "3막 졸업", "졸업 뒤 진행 신호 무시")


func _test_usage_text(battle: Node2D) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var actions: CombatActions = battle.get("actions") as CombatActions
	var party: Array[CombatUnit] = battle.get("party")
	_check("HP를 1d10+1 회복" in hud.action_details(actions, party[0], "second_wind")
		and "막마다" not in hud.action_details(actions, party[0], "second_wind"),
		"스킬 호버에는 효과만 남기고 막마다 횟수 줄 제거")
	_check("회복: 4~10" in hud.action_details(actions, party[0], "potion")
		and "\n보유 물약" not in hud.action_details(actions, party[0], "potion"),
		"물약 호버에는 효과만 남기고 보유 개수 줄 제거")


## #394 기능 테스트용 큰 맵. 실제9개 맵보다 크고 높이0~3·계단·물·낭떠러지·물체·장식과 보행 연결을 갖는다.
func _test_large_map_layout() -> void:
	var label: String = "큰 테스트 맵"
	var stage: CombatStage = load(LargeMapBattle.STAGE_PATH) as CombatStage
	_check(stage != null, label + " 자원을 읽음")
	if stage == null:
		return
	_check(stage.map_size == Vector2i(28, 20), label + " 개발 결정 크기28×20")
	for act: int in range(1, 4):
		for number: int in range(1, 4):
			var real: CombatStage = load("res://scenes/combat/stages/act%d_stage%d.tres" % [act, number]) as CombatStage
			_check(stage.map_size.x > real.map_size.x and stage.map_size.y > real.map_size.y,
				label + " 가로·세로가 실제 맵보다 큼: %d-%d" % [act, number])
	_check(not stage.water_cells.is_empty() and not stage.pits.is_empty(), label + " 물과 낭떠러지")
	_check(not stage.crate_cells.is_empty() and not stage.rock_cells.is_empty(), label + " 상자와 바위")
	_check(not stage.path_cells.is_empty() and not stage.stone_cells.is_empty(), label + " 길·석재 재질")
	var kinds: Array = stage.scenery.values()
	_check(kinds.has("tree") and kinds.has("ruin_wall") and kinds.has("cottage"), label + " 나무·무너진 벽·집 장식")
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = stage.map_size
	grid.heights = stage.heights.duplicate()
	grid.pits = stage.pits.duplicate()
	grid.blocked_cells = stage.get_blocked_cells()
	for anchor: Vector2i in stage.scenery:
		var size: Vector2i = CombatStage.SCENERY_SIZE[stage.scenery[anchor]]
		for y: int in range(size.y):
			for x: int in range(size.x):
				var footprint: Vector2i = anchor + Vector2i(x, y)
				_check(grid.is_floor(footprint) and grid.height_at(footprint) == grid.height_at(anchor),
					label + " 장식 footprint는 같은 높이의 바닥: " + str(footprint))
	for list: Array[Vector2i] in [stage.path_cells, stage.stone_cells, stage.water_cells,
		stage.crate_cells, stage.rock_cells, stage.ally_cells]:
		for cell: Vector2i in list:
			_check(grid.is_floor(cell), label + " 재질·물체·아군 칸은 유효한 바닥: " + str(cell))
	for cell: Vector2i in stage.crate_cells:
		grid.props.append(CombatGrid.Prop.new(cell, "crate"))
	for cell: Vector2i in stage.rock_cells:
		grid.props.append(CombatGrid.Prop.new(cell, "rock"))
	_check(stage.ally_cells.size() == 2 and stage.ally_cells.all(func(cell: Vector2i) -> bool:
		return not grid.is_blocked(cell)), label + " 아군 두 명의 시작 칸")
	var levels: Array[int] = []
	var cliff: bool = false
	var actor: CombatUnit = CombatUnit.new()
	actor.cell = stage.ally_cells[0]
	var unreachable: Array[Vector2i] = []
	for y: int in range(stage.map_size.y):
		for x: int in range(stage.map_size.x):
			var cell: Vector2i = Vector2i(x, y)
			if not grid.is_floor(cell):
				continue
			if not levels.has(grid.height_at(cell)):
				levels.append(grid.height_at(cell))
			for next: Vector2i in [cell + Vector2i.RIGHT, cell + Vector2i.DOWN]:
				cliff = cliff or grid.is_floor(next) and absi(grid.height_at(next) - grid.height_at(cell)) >= 2
			if not grid.is_blocked(cell) and cell != actor.cell and grid.path_to(actor, cell).is_empty():
				unreachable.append(cell)
	levels.sort()
	_check(levels == [0, 1, 2, 3], label + " 높이0~3 " + str(levels))
	_check(cliff, label + " 걸어서 넘을 수 없는 높이 차2 이상의 면")
	# 높이3까지 걸어서 닿으므로 높이1 계단이 이어져 있다.
	_check(unreachable.is_empty(), label + " 모든 열린 바닥의 보행 연결 " + str(unreachable))
	var enemies: Node = stage.enemies.instantiate()
	_check(enemies.get_child_count() >= 10, label + " 많은 유닛을 위한 적10명 이상")
	var spawns: Array[Vector2i] = []
	for unit: CombatUnit in enemies.get_children():
		_check(grid.is_floor(unit.start_cell) and not grid.is_blocked(unit.start_cell)
			and not spawns.has(unit.start_cell) and not stage.ally_cells.has(unit.start_cell)
			and not grid.path_to(actor, unit.start_cell).is_empty(), label + " 적 스폰과 보행 교전 경로: " + unit.name)
		spawns.append(unit.start_cell)
		unit.cell = unit.start_cell
		grid.units.append(unit)
	for unit: CombatUnit in enemies.get_children():
		if unit.kind == CombatUnit.Kind.MOTHER_SPIDER:
			_check(grid.empty_bordering_cells(unit.cell).size() >= 2, label + " 엄마 거미 소환 여유: " + unit.name)
	enemies.free()
	actor.free()


## 개발자 진입점과 같은 장면으로 큰 맵 전투를 열고 한 라운드를 진행한다. 저장과 실제 진행에는 남지 않는다.
func _test_large_map_battle() -> void:
	var label: String = "큰 테스트 맵 전투"
	var stage: CombatStage = load(LargeMapBattle.STAGE_PATH) as CombatStage
	# 진입점이 자동 저장을 끄는지 보려고 켠다. 회귀해도 실제 저장을 덮지 않게 경로를 옮긴다.
	var save_path: String = GameSave.path
	var previous_settings_path: String = GameSettings.path
	var large_map_dir: String = "user://tests/large_map/%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(large_map_dir)
	GameSave.path = large_map_dir + "/save.bin"
	GameSettings.path = large_map_dir + "/settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSave.autosave = true
	var game: Node = LargeMapBattle.instantiate_game()
	root.add_child(game)
	var battle: Node2D = game.get_node("Battle") as Node2D
	battle.set_process(false)
	var saves: Array[int] = [0]
	battle.connect("autosaved", func() -> void: saves[0] += 1)
	var units: Array[CombatUnit] = battle.get("units")
	var party: Array[CombatUnit] = battle.get("party")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var map: CombatMap = battle.get("map") as CombatMap
	var enemies: Node = stage.enemies.instantiate()
	var enemy_count: int = enemies.get_child_count()
	enemies.free()
	_check(battle.get("map_size") == stage.map_size and actions.grid.map_size == stage.map_size
		and party[0].cell == stage.ally_cells[0] and party[1].cell == stage.ally_cells[1], label + " 큰 맵과 아군 시작 칸")
	_check(map.get_used_cells().size() == stage.map_size.x * stage.map_size.y - stage.pits.size(),
		label + " 낭떠러지를 뺀 모든 바닥 표시")
	_check(units.size() == party.size() + enemy_count, label + " 아군2명과 적 전원 배치")
	_check(actions.grid.props.size() == stage.crate_cells.size() + stage.rock_cells.size(), label + " 상자·바위 배치")
	_check(battle.get("waiting_for_start"), label + " 전투 준비 단계로 시작")
	battle.call("start_battle")
	actions.movement_animation = Callable()
	actions.jump_animation = Callable()
	actions.attack_animation = Callable()
	actions.dice.seed = 394
	ScriptedDice.arrange_turns(turns, units, party)
	var warrior: CombatUnit = party[0]
	# 전사 이동력4 중 3을 쓰는 상자 옆 칸이다.
	var destination: Vector2i = stage.crate_cells[0] + Vector2i(-1, 0)
	_check(await actions.move_to(warrior, destination) and warrior.cell == destination and warrior.movement_left == 1,
		label + " 아군이 상자 앞까지 걸어서 이동")
	# 묶음 확정이 아군 반응을 다시 채우므로, 적 궁수가 아군 궁수를 맞히면 반사신경 창이 뜬다(#500). 이 검사는 이동을 보므로 넘긴다.
	actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void: actions.resolve_reaction(false))
	var starts: Dictionary[CombatUnit, Vector2i] = {}
	for unit: CombatUnit in units:
		unit.reaction_left = 0
		if not unit.is_ally:
			starts[unit] = unit.cell
	var enemy_ai: CombatEnemyAi = battle.get("enemy_ai") as CombatEnemyAi
	var guard: int = 0
	while not actions.is_over() and turns.round_number == 1 and guard < 64:
		guard += 1
		var actor: CombatUnit = turns.current_unit
		if actor == null:
			break
		if not actor.is_ally:
			await enemy_ai.play_turn(actor, actions)
		if not actions.is_over() and turns.current_unit == actor:
			turns.end_turn()
	_check(turns.round_number == 2 and not actions.is_over(), label + " 첫 라운드의 모든 차례를 진행")
	_check(starts.keys().any(func(unit: CombatUnit) -> bool: return unit.cell != starts[unit]),
		label + " 먼 적이 큰 맵에서 경로를 찾아 이동")
	_check(saves[0] == 0 and not GameSave.autosave, label + " 자동 저장 없음")
	GameSave.autosave = false
	game.queue_free()
	await process_frame
	for file: String in [GameSettings.path, GameSettings.path + ".tmp", GameSave.path, GameSave.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(large_map_dir)
	GameSettings.path = previous_settings_path
	GameSave.path = save_path
	# 새 게임·이어하기가 여는 전투 장면 데이터를 진입점을 연 뒤에 읽는다.
	var state: SceneState = (load("res://scenes/combat/battle.tscn") as PackedScene).get_state()
	var real: Array = []
	for index: int in range(state.get_node_property_count(0)):
		if state.get_node_property_name(0, index) == "stages":
			real = state.get_node_property_value(0, index)
	_check(real.size() == 9 and real.all(func(item: CombatStage) -> bool:
		return item.resource_path.begins_with("res://scenes/combat/stages/act")),
		label + " 새 게임의 실제9개 진행에 큰 맵이 없음")
