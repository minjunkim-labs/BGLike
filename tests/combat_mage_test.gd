extends SceneTree
## 마법사 1단계(#946): 수치, 기본 공격 쐐기돌(곡사·사거리·피해식·불리·대상 제한·오브젝트), 피해 유형 필드, 꺼진 진입점.
## 2단계(#947): 바위벽 세우기(칸 조건·동시 2개·막힘·엄폐), 기본 공격으로 부수기(55%), 바위벽 해제(보조 행동·미리보기).

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var logs: Array[String] = []


const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("Combat mage: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


## 아군 마법사(3,4)·전사(3,7), 적 야만인(5,4)·풋내기 궁수(7,4). 마법사부터 턴을 시작한다.
func _fixture() -> Fixture:
	var f: Fixture = Fixture.new()
	var kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.MAGE, CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR,
		CombatUnit.Kind.ARCHER]
	var cells: Array[Vector2i] = [Vector2i(3, 4), Vector2i(3, 7), Vector2i(5, 4), Vector2i(7, 4)]
	for index: int in range(4):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = kinds[index]
		unit.is_ally = index < 2
		unit.cell = cells[index]
		unit.hit_points = unit.get_max_hit_points()
		f.units.append(unit)
		_created.append(unit)
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[0], f.units[1], f.units[2], f.units[3]])
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(f.logs.append)
	return f


func _dice(values: Array[int], sides: Array[int]) -> ScriptedDice:
	return ScriptedDice.new(values, sides)


func _run() -> void:
	_test_stats()
	_test_not_playable()
	_test_ownership_and_damage_type()
	_test_range()
	await _test_damage_formula()
	await _test_adjacent_disadvantage()
	_test_preview_note()
	await _test_target_limits()
	await _test_props()
	_test_no_opportunity_attack()
	_test_rock_wall_rules()
	_test_rock_wall_cells()
	_test_rock_wall_limit_and_blocking()
	await _test_rock_wall_break_chance()
	_test_rock_wall_dismiss()
	_test_rock_wall_needs_ground()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat mage: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_stats() -> void:
	var mage: CombatUnit = _fixture().units[0]
	var sides: Array[int] = []
	for ability: int in CombatUnit.Ability.values():
		sides.append(mage.get_ability_sides(ability as CombatUnit.Ability))
	_check(sides == [4, 8, 10, 20, 8, 6], "능력치 주사위 힘 d4·민첩 d8·솜씨 d10·지능 d20·의지 d8·건강 d6: %s" % [sides])
	var hit_points: Array[int] = []
	for level: int in range(3):
		mage.dice_level = level
		hit_points.append(mage.get_max_hit_points())
	_check(hit_points == [8, 11, 14], "최대 HP 3 × (레벨 + 1) + 5: %s" % [hit_points])
	mage.dice_level = 0
	_check(mage.get_armor_class() == 5 and mage.get_movement() == 4 and mage.get_attack_range() == 4,
		"AC 5, 이동력 4, 쐐기돌 사거리 4")
	_check(mage.get_attack_ability() == CombatUnit.Ability.INTELLIGENCE and mage.is_ranged_attack()
		and mage.get_art_id() == "mage", "지능으로 굴리는 원거리 공격, 도트는 mage")
	for art_state: String in ["idle", "move", "attack"]:
		for side: String in ["left", "right"]:
			_check(ResourceLoader.exists("res://scenes/combat/art/units/mage/%s/%s/000.png" % [art_state, side]),
				"마법사 도트 %s/%s" % [art_state, side])


func _test_not_playable() -> void:
	var mage_kind: CombatUnit.Kind = CombatUnit.Kind.MAGE
	_check(CombatUnitDefinitions.playable_allies() == [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]
		and not CombatUnitDefinitions.is_playable_ally(mage_kind), "마법사는 playable_allies에 아직 없음")
	_check(CombatUnitDefinitions.default_party() == [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]
		and not CombatUnitDefinitions.is_valid_party([CombatUnit.Kind.WARRIOR, mage_kind]),
		"기본 파티는 그대로이고 마법사가 든 파티는 거부")
	_check(CombatUnitDefinitions.for_unit(mage_kind, true) == CombatUnitDefinitions.ALLY_MAGE
		and CombatUnitDefinitions.for_unit(mage_kind, false) != CombatUnitDefinitions.ALLY_MAGE,
		"아군 마법사만 마법사 정의를 씀")


func _test_ownership_and_damage_type() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "keystone") and not CombatActionRules.belongs_to(f.units[1], "keystone")
		and not CombatActionRules.belongs_to(f.units[2], "keystone"), "쐐기돌은 아군 마법사만")
	_check(not CombatActionRules.belongs_to(mage, "attack") and not CombatActionRules.belongs_to(mage, "opportunity")
		and CombatActionRules.belongs_to(mage, "jump"), "마법사는 공용 공격·기회 공격 대신 쐐기돌, 점프는 공용")
	_check(CombatActionRules.damage_type("keystone") == CombatActionRules.DamageType.MAGIC
		and CombatActionRules.damage_type("attack") == CombatActionRules.DamageType.PHYSICAL
		and CombatActionRules.damage_type("trick_arrow") == CombatActionRules.DamageType.MAGIC
		and CombatActionRules.damage_type("shove") == CombatActionRules.DamageType.NONE
		and CombatActionRules.damage_type("no_such_action") == CombatActionRules.DamageType.NONE,
		"피해 유형 필드: 쐐기돌 마법, 기본 공격 물리, 피해 없는 동작은 없음")
	_check(CombatActionRules.target_mode("keystone") == CombatActionRules.TargetMode.AIM_CELL
		and CombatActionRules.range_text(mage, "keystone") == "사거리: 1~4칸 곡사", "칸 지정 곡사 1~4칸")


func _test_range() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	for distance: int in range(1, 6):
		target.cell = Vector2i(3 + distance, 4)
		_check(f.actions.can_aim(mage, "keystone", target.cell) == (distance <= 4),
			"거리 %d의 적을 겨눌 수 있는지는 사거리 1~4" % distance)
	target.cell = Vector2i(3, 4 - 2)
	_check(f.actions.can_aim(mage, "keystone", target.cell), "위쪽 거리 2도 겨눔")
	_check(not f.actions.can_aim(mage, "keystone", mage.cell), "자기 칸은 겨눌 수 없음")


func _test_damage_formula() -> void:
	# 눈, 레벨, 기대 피해. 굴림값 = max(1, 눈 + 레벨), 피해 = ⌈굴림값 ÷ 2⌉이고 레벨은 한 번만 더한다.
	var cases: Array[Array] = [[1, 0, 1], [2, 0, 1], [7, 0, 4], [8, 0, 4], [20, 0, 10], [7, 1, 4], [8, 1, 5], [19, 2, 11]]
	for case: Array in cases:
		var f: Fixture = _fixture()
		var mage: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		mage.dice_level = case[1]
		f.actions.dice = _dice([15, case[0]], [20, 20])
		_check(await f.actions.keystone(mage, target.cell), "눈 %d 레벨 %d 쐐기돌 실행" % [case[0], case[1]])
		_check(target.hit_points == target.get_max_hit_points() - case[2] and f.actions.last_damage == case[2],
			"눈 %d 레벨 %d 피해 %d: %d" % [case[0], case[1], case[2], f.actions.last_damage])
		_check(mage.action_left == 0, "쐐기돌은 행동 1을 씀")
	var logged: Fixture = _fixture()
	logged.actions.dice = _dice([15, 7], [20, 20])
	await logged.actions.keystone(logged.units[0], logged.units[2].cell)
	_check(logged.logs.any(func(line: String) -> bool: return "(쐐기돌 ÷2 올림): 지능 d20 [7] → 4 +0 = 4" in line),
		"피해식을 로그에 기록")
	var armed: Fixture = _fixture()
	armed.units[0].weapon = {"stats": {"damage_bonus": 2}}
	armed.actions.dice = _dice([15, 7], [20, 20])
	await armed.actions.keystone(armed.units[0], armed.units[2].cell)
	_check(armed.actions.last_damage == 6, "기타 가산치는 ÷2 올림 뒤에 더함: %d" % armed.actions.last_damage)
	var miss: Fixture = _fixture()
	miss.actions.dice = _dice([2], [20])
	await miss.actions.keystone(miss.units[0], miss.units[2].cell)
	_check(miss.units[2].hit_points == miss.units[2].get_max_hit_points() and miss.units[0].action_left == 0,
		"빗나가면 피해 없이 행동만 씀")


func _test_adjacent_disadvantage() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	var far: CombatChecks.AttackPreview = f.actions.grid.attack_preview(mage, target, "keystone")
	_check(far.in_range and far.mode == CombatChecks.RollMode.NORMAL, "떨어진 적은 일반 굴림")
	target.cell = Vector2i(4, 4)
	var near: CombatChecks.AttackPreview = f.actions.grid.attack_preview(mage, target, "keystone")
	_check(near.in_range and near.mode == CombatChecks.RollMode.DISADVANTAGE and Array(near.factors.disadvantages) == ["옆에 적"],
		"인접한 적이 있으면 불리(거리 1은 사거리 안)")
	f.actions.dice = _dice([18, 2], ScriptedDice.attack_sides(mage, 2))
	_check(await f.actions.keystone(mage, target.cell), "인접한 적에게 쐐기돌")
	_check(target.hit_points == target.get_max_hit_points(), "불리 굴림은 낮은 눈 2를 써 빗나감")
	# 다른 적이 옆에 있으면 먼 적을 겨눠도 불리다(원거리 공통 규칙).
	var other: Fixture = _fixture()
	other.units[3].cell = Vector2i(3, 5)
	_check(other.actions.grid.attack_preview(other.units[0], other.units[2], "keystone").mode
		== CombatChecks.RollMode.DISADVANTAGE, "옆의 다른 적도 불리 요인")


## 확정 전 미리보기에 기본 공격처럼 명중률과 유리·불리 요인이 보인다(전투 기획서 4-2).
func _test_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(4, 4)
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "keystone")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("쐐기돌" in idle and "명중률" not in idle, "칸을 고르기 전에는 사용법 안내: " + idle)
	_check(selection.choose_aim(mage, f.actions, target.cell).is_empty(), "첫 클릭은 칸 미리보기")
	var note: String = selection.build_preview(mage, f.actions, f.units).target_note
	var preview: CombatChecks.AttackPreview = f.actions.grid.attack_preview(mage, target, "keystone")
	_check(("명중률 %.1f%%" % (preview.chance * 100.0)) in note and "불리: 옆에 적" in note,
		"겨눈 적의 명중률과 불리 요인을 확정 전에 보임: " + note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, target.cell)
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "keystone", "같은 칸 재클릭은 AIM 명령")


func _test_target_limits() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var ally: CombatUnit = f.units[1]
	ally.cell = Vector2i(4, 4)
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "keystone")
	_check(cells == [Vector2i(5, 4), Vector2i(7, 4)], "고를 수 있는 칸은 적이 선 칸뿐: %s" % [cells])
	_check(not await f.actions.keystone(mage, Vector2i(4, 5)) and mage.action_left == 1, "빈 칸은 지정할 수 없고 행동을 쓰지 않음")
	_check(not await f.actions.keystone(mage, ally.cell) and mage.action_left == 1 and ally.hit_points == ally.get_max_hit_points(),
		"아군 칸은 지정할 수 없고 행동을 쓰지 않음")
	_check(not await f.actions.keystone(mage, mage.cell), "자기 칸은 지정할 수 없음")
	var stealthed: CombatUnit = f.units[2]
	stealthed.stealthed = true
	_check(not f.actions.can_aim(mage, "keystone", stealthed.cell), "은신한 적은 지정할 수 없음")
	stealthed.stealthed = false
	f.units[3].hit_points = 0
	_check(not f.actions.can_aim(mage, "keystone", f.units[3].cell), "쓰러진 적의 칸은 지정할 수 없음")
	f.turns.end_turn()
	_check(not await f.actions.keystone(mage, stealthed.cell), "자기 턴이 아니면 쓸 수 없음")
	var shielded: Fixture = _fixture()
	shielded.actions.create_prop(Vector2i(4, 4), "rock")
	_check(shielded.actions.can_aim(shielded.units[0], "keystone", shielded.units[2].cell)
		and not shielded.actions.cover_for_unit(shielded.units[0], shielded.units[2], "keystone").blocked,
		"곡사라 사이의 바위 엄폐를 무시함")


func _test_props() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	_check(Vector2i(4, 5) in f.actions.aim_cells(mage, "keystone"), "나무 상자 칸은 대상")
	f.actions.dice = _dice([7], [20])
	_check(await f.actions.keystone(mage, crate.cell), "나무 상자에 쐐기돌")
	_check(crate.hit_points == 2 and f.actions.last_damage == 4 and mage.action_left == 0,
		"상자는 명중굴림 없이 ⌈7 ÷ 2⌉ = 4 피해, 행동 1 소비: 내구도 %d" % crate.hit_points)
	var rocky: Fixture = _fixture()
	var rock: CombatGrid.Prop = rocky.actions.create_prop(Vector2i(4, 5), "rock")
	_check(Vector2i(4, 5) in rocky.actions.aim_cells(rocky.units[0], "keystone"), "바위 칸은 대상")
	_check(await rocky.actions.keystone(rocky.units[0], rock.cell) and rocky.units[0].action_left == 0,
		"바위에 쐐기돌을 쓰면 기본 공격처럼 굴러감")
	var far: Fixture = _fixture()
	far.actions.create_prop(Vector2i(8, 4), "crate")
	_check(not far.actions.can_aim(far.units[0], "keystone", Vector2i(8, 4)), "사거리 밖 오브젝트는 지정할 수 없음")


func _test_no_opportunity_attack() -> void:
	var f: Fixture = _fixture()
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(4, 4)
	f.units[1].cell = Vector2i(4, 3)
	_check(f.actions.move_reactors(enemy, [Vector2i(5, 4)]) == [f.units[1]],
		"적이 마법사(3,4)와 전사(4,3)의 곁을 떠나면 전사만 기회 공격 반응자")
	_check(f.actions.grid.leaves_reach(f.units[0], enemy.cell, Vector2i(5, 4)) and not CombatActionRules.is_ready(f.units[0], "opportunity"),
		"마법사의 곁도 떠났지만 기회 공격은 준비되지 않음")


func _test_rock_wall_rules() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "rock_wall") and CombatActionRules.belongs_to(mage, "rock_wall_dismiss")
		and not CombatActionRules.belongs_to(f.units[1], "rock_wall")
		and not CombatActionRules.belongs_to(f.units[1], "rock_wall_dismiss"), "바위벽·해제는 아군 마법사만")
	_check(CombatActionRules.resource_of("rock_wall") == CombatUnit.TurnResource.ACTION
		and CombatActionRules.resource_of("rock_wall_dismiss") == CombatUnit.TurnResource.BONUS_ACTION
		and CombatActionRules.uses_left(mage, "rock_wall") == -1 and CombatActionRules.uses_left(mage, "rock_wall_dismiss") == -1,
		"바위벽은 행동, 해제는 보조 행동이고 횟수 제한 없음")
	_check(CombatActionRules.target_mode("rock_wall") == CombatActionRules.TargetMode.AIM_CELL
		and CombatActionRules.target_mode("rock_wall_dismiss") == CombatActionRules.TargetMode.AIM_CELL,
		"둘 다 칸을 누르고 같은 칸을 다시 눌러 확정")
	_check(CombatCover.object_height("rock_wall") == 2 and CombatProps.max_hit_points("rock_wall") == 10,
		"바위벽은 높이 2(바위와 같음), 내구도 10")


## 사거리 1~4, 시전자와 높이 차 1 이하, 유닛·오브젝트·장판·물·낭떠러지·벽이 없는 칸.
func _test_rock_wall_cells() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var grid: CombatGrid = f.actions.grid
	grid.heights[Vector2i(3, 2)] = 2
	grid.heights[Vector2i(2, 3)] = 1
	grid.water_cells.append(Vector2i(4, 3))
	grid.pits.append(Vector2i(2, 4))
	grid.blocked_cells.append(Vector2i(3, 3))
	f.actions.create_prop(Vector2i(4, 5), "crate")
	f.actions.grounds.add(mage, Vector2i(3, 5), "oil")
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "rock_wall")
	for blocked: Vector2i in [Vector2i(3, 2), Vector2i(4, 3), Vector2i(2, 4), Vector2i(3, 3), Vector2i(4, 5), Vector2i(3, 5),
			Vector2i(5, 4), Vector2i(3, 7), mage.cell, Vector2i(8, 4)]:
		_check(blocked not in cells, "바위벽을 세울 수 없는 칸 %s" % [blocked])
	for open: Vector2i in [Vector2i(2, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(3, 8)]:
		_check(open in cells, "바위벽을 세울 수 있는 칸 %s" % [open])
	_check(not f.actions.rock_wall(mage, Vector2i(5, 4)) and mage.action_left == 1, "유닛 칸에는 세우지 못하고 행동을 쓰지 않음")
	_check(f.actions.rock_wall(mage, Vector2i(2, 3)), "높이 차 1 칸에 바위벽")
	var wall: CombatGrid.Prop = grid.prop_at(Vector2i(2, 3))
	_check(wall != null and wall.kind == "rock_wall" and wall.hit_points == 10 and wall.caster == mage
		and mage.action_left == 0 and mage.bonus_action_left == 1, "바위벽은 내구도 10, 시전자 기록, 행동 1 소비")
	_check(not f.actions.rock_wall(mage, Vector2i(4, 4)), "행동이 없으면 또 세우지 못함")
	_check(f.logs.any(func(line: String) -> bool: return "바위벽: 2, 3" in line), "세운 칸을 로그에 기록")


## 동시에 2개, 세 번째는 가장 오래된 벽을 없앤다. 벽은 이동을 막고 엄폐가 된다.
func _test_rock_wall_limit_and_blocking() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var grid: CombatGrid = f.actions.grid
	var other: CombatGrid.Prop = f.actions.props.place_wall(f.units[1], Vector2i(1, 1))
	var placed: Array[Vector2i] = [Vector2i(3, 6), Vector2i(4, 4), Vector2i(2, 4)]
	for cell: Vector2i in placed:
		mage.action_left = 1
		_check(f.actions.rock_wall(mage, cell), "바위벽 세움 %s" % [cell])
	var walls: Array[Vector2i] = []
	for wall: CombatGrid.Prop in f.actions.props.walls_of(mage):
		walls.append(wall.cell)
	_check(walls == [Vector2i(4, 4), Vector2i(2, 4)] and grid.prop_at(Vector2i(3, 6)) == null,
		"세 번째 벽을 세우면 가장 오래된 벽(3,6)이 사라짐: %s" % [walls])
	_check(other in grid.props, "다른 시전자의 벽은 세는 데 들지 않음")
	_check(grid.is_blocked(Vector2i(4, 4)) and not f.actions.grid.reachable_cells(mage, 1).has(Vector2i(4, 4)),
		"바위벽 칸은 막힌 칸")
	var cover: CombatCover.Result = CombatCover.check_unit(grid, mage, f.units[2])
	_check(cover.blocked and cover.reason == "바위벽에 가려짐", "평지 유닛 사이의 바위벽은 전엄폐: " + cover.reason)


## 상자처럼 기본 공격의 대상이다. 전사(힘 d20)·궁수(솜씨 d20)의 한 번 공격으로 부술 확률은 20면 중 11면(55%), 상자는 15면(75%).
func _test_rock_wall_break_chance() -> void:
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]:
		var breaks: Dictionary[String, int] = {"rock_wall": 0, "crate": 0}
		for prop_kind: String in breaks:
			for face: int in range(1, 21):
				var f: Fixture = _fixture()
				var attacker: CombatUnit = f.units[1]
				attacker.kind = kind
				attacker.cell = Vector2i(3, 7)
				f.turns.current_unit = attacker
				var prop: CombatGrid.Prop = (f.actions.props.place_wall(f.units[0], Vector2i(3, 6)) if prop_kind == "rock_wall"
					else f.actions.create_prop(Vector2i(3, 6), "crate"))
				# 부서진 상자의 드랍 굴림은 고정 seed로 넘긴다.
				f.actions.dice = _dice([face], [20]).then_seeded()
				_check(await f.actions.attack_prop(attacker, prop), "%s 기본 공격으로 %s 공격" % [attacker.get_display_name(), prop_kind])
				if prop.hit_points == 0:
					breaks[prop_kind] += 1
					_check(prop not in f.actions.grid.props, "부서진 오브젝트는 판에서 빠짐")
				if prop_kind == "rock_wall":
					_check(f.actions.floor_loot.drops.is_empty(), "바위벽은 드랍이 없음")
					_check(prop.hit_points == maxi(0, 10 - face), "바위벽 내구도는 피해만큼 줄어듦: 눈 %d" % face)
		_check(breaks == {"rock_wall": 11, "crate": 15}, "%s 한 번에 부술 확률 바위벽 55%%·상자 75%%: %s" % [
			CombatUnit.Kind.keys()[kind], breaks])


## 해제: 보조 행동, 내 벽만, 거리 제한 없음, 버튼 → 벽 클릭(미리보기) → 다시 클릭. 미리보기는 열리는 이동 칸과 사선.
func _test_rock_wall_dismiss() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(not f.actions.can_use(mage, "rock_wall_dismiss"), "내 벽이 없으면 해제를 못 씀")
	_check(f.actions.rock_wall(mage, Vector2i(4, 4)), "마법사와 야만인 사이에 바위벽")
	var other: CombatGrid.Prop = f.actions.props.place_wall(f.units[1], Vector2i(1, 1))
	_check(f.actions.aim_cells(mage, "rock_wall_dismiss") == [Vector2i(4, 4)], "해제 대상은 내 벽뿐")
	_check(not f.actions.is_concentrating(mage), "집중(#949) 전에는 집중 상태가 없음")
	mage.cell = Vector2i(9, 9)
	_check(f.actions.can_aim(mage, "rock_wall_dismiss", Vector2i(4, 4)), "거리 제한 없음")
	mage.cell = Vector2i(3, 4)
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "rock_wall_dismiss")
	_check("무너뜨릴 내 바위벽" in selection.build_preview(mage, f.actions, f.units).target_note, "벽을 고르기 전 안내")
	_check(selection.choose_aim(mage, f.actions, Vector2i(4, 4)).is_empty(), "첫 클릭은 미리보기")
	var preview: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(preview.action_range_cells == [Vector2i(4, 4)], "해제할 벽 칸 강조")
	_check(Vector2i(4, 4) in preview.movement_cells and preview.movement_cells.all(
		func(cell: Vector2i) -> bool: return not f.actions.grid.is_blocked(cell) or cell == Vector2i(4, 4)),
		"벽이 사라지면 열리는 이동 칸: %s" % [preview.movement_cells])
	for cell: Vector2i in [Vector2i(3, 4), Vector2i(5, 4), Vector2i(7, 4)]:
		_check(cell in preview.attack_reach_cells, "사선이 열리는 유닛 칸 %s: %s" % [cell, preview.attack_reach_cells])
	_check(f.actions.grid.prop_at(Vector2i(4, 4)) != null and "열리는 이동 칸" in preview.target_note,
		"미리보기는 벽을 그대로 둠: " + preview.target_note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(4, 4))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "rock_wall_dismiss", "같은 벽 재클릭은 AIM 명령")
	_check(await f.actions.execute_command(mage, command), "해제 실행")
	_check(f.actions.grid.prop_at(Vector2i(4, 4)) == null and mage.bonus_action_left == 0 and mage.action_left == 0
		and other in f.actions.grid.props, "벽이 사라지고 보조 행동을 씀(바위벽과 한 턴에 함께 씀)")
	_check(not CombatCover.check_unit(f.actions.grid, mage, f.units[2]).blocked, "벽이 사라져 사선이 열림")
	var again: Fixture = _fixture()
	again.actions.rock_wall(again.units[0], Vector2i(4, 4))
	again.turns.end_turn()
	_check(not again.actions.dismiss_rock_wall(again.units[0], Vector2i(4, 4))
		and again.actions.grid.prop_at(Vector2i(4, 4)) != null, "자기 턴이 아니면 해제하지 못함")


## 땅 디딤(마법사 문서 스킬 스케치): 시전자 발밑이 물 칸이면 바위벽·해제를 쓸 수 없다. 기본 공격 쐐기돌은 스킬이 아니라 그대로다.
func _test_rock_wall_needs_ground() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var grid: CombatGrid = f.actions.grid
	f.actions.props.place_wall(mage, Vector2i(4, 4))
	grid.water_cells.append(mage.cell)
	for action: String in ["rock_wall", "rock_wall_dismiss"]:
		_check(f.actions.aim_cells(mage, action).is_empty() and not f.actions.can_use(mage, action),
			"물 위에서는 %s를 쓸 수 없음" % action)
		_check(f.actions.unavailable_reason(mage, action) == "물 위에서는 쓸 수 없음",
			"물 위 사용 불가 이유(%s): %s" % [action, f.actions.unavailable_reason(mage, action)])
	_check(not f.actions.rock_wall(mage, Vector2i(2, 3)) and mage.action_left == 1, "물 위에서 바위벽 실행 거부")
	_check(not f.actions.dismiss_rock_wall(mage, Vector2i(4, 4)) and mage.bonus_action_left == 1
		and grid.prop_at(Vector2i(4, 4)) != null, "물 위에서 해제 실행 거부")
	_check(f.actions.can_use(mage, "keystone"), "쐐기돌은 물 위에서도 씀")
	grid.water_cells.erase(mage.cell)
	_check(f.actions.unavailable_reason(mage, "rock_wall") == "" and f.actions.dismiss_rock_wall(mage, Vector2i(4, 4)),
		"땅으로 돌아오면 다시 씀")
