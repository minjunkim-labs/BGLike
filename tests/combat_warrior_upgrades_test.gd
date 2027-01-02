extends SceneTree
## 전사 스킬의 변화, 강화, 절대성공 보너스(#1224). 스킬의 기본 규칙은 combat_warrior_test.gd가 본다.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var rolls: Array[CombatDiceRoll] = []
	var logs: Array[String] = []
	var feedback: Array[String] = []
	var sweeps: Array[Array] = []
	var prompts: Array[String] = []


const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const HP: int = 60

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []
var _fixtures: Array[Fixture] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("Combat warrior upgrades: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	_test_tree_is_ready()
	_test_sweep_shapes()
	await _test_sweep_rolls_once()
	await _test_sweep_mixed_modes()
	await _test_sweep_upgrade()
	await _test_sweep_absolute()
	await _test_cross_slash_refunds()
	await _test_steel_charge_stun()
	await _test_counter_when_hit()
	_test_veil_hit_bonus()
	await _test_phalanx()
	await _test_brawn()
	await _test_battle_cry()
	_test_texts()
	for f: Fixture in _fixtures:
		f.actions.roll_animation = Callable()
		for signal_name: StringName in [&"logged", &"feedback", &"icon_feedback", &"swept", &"reaction_requested"]:
			for connection: Dictionary in f.actions.get_signal_connection_list(signal_name):
				f.actions.disconnect(signal_name, connection["callable"] as Callable)
	_fixtures.clear()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat warrior upgrades: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


## 아군 전사(4,4)와 궁수, 적은 enemies 칸에 하나씩 둔다. 반응은 answer로 답한다.
func _fixture(upgrades: Array[String] = [], enemies: Array[Vector2i] = [Vector2i(5, 4)], absolutes: int = 0, answer: bool = true) -> Fixture:
	var f: Fixture = Fixture.new()
	_fixtures.append(f)
	var cells: Array[Vector2i] = [Vector2i(4, 4), Vector2i(0, 9)]
	cells.append_array(enemies)
	for index: int in range(cells.size()):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = CombatUnit.Kind.ARCHER if index == 1 else CombatUnit.Kind.WARRIOR
		unit.is_ally = index < 2
		unit.cell = cells[index]
		unit.hit_points = HP
		f.units.append(unit)
		_created.append(unit)
	f.units[0].growth.upgraded.append_array(upgrades)
	for ability: CombatUnit.Ability in CombatUnit.Ability.values():
		f.units[0].absolute_faces[ability] = absolutes
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(func(message: String) -> void: f.logs.append(message))
	f.actions.feedback.connect(func(unit: CombatUnit, text: String) -> void: f.feedback.append("%d %s" % [f.units.find(unit), text]))
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void: f.feedback.append("%d %s %s" % [f.units.find(unit), icon, text]))
	f.actions.swept.connect(func(_actor: CombatUnit, _facing: Vector2i, around: bool, wide: bool) -> void: f.sweeps.append([around, wide]))
	f.actions.reaction_requested.connect(func(_kind: String, prompt: String) -> void:
		f.prompts.append(prompt)
		f.actions.resolve_reaction(answer))
	f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
		f.rolls.append(roll)
		await process_frame
	return f


func _dice(faces: Array[int], sides: Array[int]) -> ScriptedDice:
	return ScriptedDice.new(faces, sides)


func _lost(f: Fixture) -> Array:
	return f.units.slice(2).map(func(unit: CombatUnit) -> int: return HP - unit.hit_points)


## 가장 단단한 적: 고철로봇 AC 7에 모래갑옷 2를 더해 9다.
func _toughen(unit: CombatUnit) -> void:
	unit.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	unit.stone_armor_bonus = 2
	unit.hit_points = HP


func _logged(f: Fixture, text: String) -> bool:
	return f.logs.any(func(line: String) -> bool: return text in line)


func _test_tree_is_ready() -> void:
	var tree: CombatSkillTree = CombatGrowth.tree_of(CombatUnit.Kind.WARRIOR)
	_check(tree.ready_upgrades.size() == 8 and tree.skills.all(func(skill: String) -> bool: return skill in tree.ready_upgrades),
		"전사의 강화 8개를 모두 고를 수 있음: " + str(tree.ready_upgrades))
	var bonuses: Array = tree.skills.filter(func(skill: String) -> bool: return not tree.bonus_text(skill).is_empty())
	bonuses.sort()
	var ready: Array[String] = tree.ready_bonuses.duplicate()
	ready.sort()
	_check(bonuses == ready and str(ready) == str(["battle_cry", "cross_slash", "sweep"]), "보너스 글이 있는 스킬은 모두 효과가 있음: " + str(ready))


## 휩쓸기의 네 모양: 5칸, 강화 8칸, 절대성공 14칸, 둘 다 17칸 (growth-rework.md 6장의 그림).
func _test_sweep_shapes() -> void:
	# 위가 정면이다. 1은 처음 닿는 칸이거나 늘어난 칸, W는 전사다.
	var pictures: Dictionary[String, Array] = {
		"false false": [".....", ".111.", ".1W1.", ".....", "....."],
		"true false": [".....", ".111.", ".1W1.", ".111.", "....."],
		"false true": ["11111", "11111", "11W11", ".....", "....."],
		"true true": ["11111", "11111", "11W11", ".111.", "....."],
	}
	for key: String in pictures:
		var flags: PackedStringArray = key.split(" ")
		var expected: Array[Vector2i] = []
		for y: int in range(5):
			for x: int in range(5):
				if (pictures[key][y] as String)[x] == "1":
					expected.append(Vector2i(x - 2, y - 2))
		var steps: Array[Vector2i] = CombatGrid.sweep_steps(Vector2i.UP, flags[0] == "true", flags[1] == "true")
		var sorted: Array[Vector2i] = steps.duplicate()
		sorted.sort()
		expected.sort()
		_check(sorted == expected, "휩쓸기 모양(강화 %s, 절대성공 %s): %s" % [flags[0], flags[1], sorted])
	for toward: Vector2i in CombatGrid.surrounding_cells(Vector2i.ZERO):
		var counts: Array[int] = []
		for around: bool in [false, true]:
			for wide: bool in [false, true]:
				var steps: Array[Vector2i] = CombatGrid.sweep_steps(toward, around, wide)
				var unique: Dictionary[Vector2i, bool] = {}
				for step: Vector2i in steps:
					unique[step] = true
				counts.append(unique.size() if unique.size() == steps.size() else -1)
		_check(counts == [5, 14, 8, 17], "정면이 %s일 때도 5, 14, 8, 17칸: %s" % [toward, counts])
	# 늘어난 칸도 높이와 막힌 칸을 똑같이 가린다.
	var f: Fixture = _fixture()
	var origin: Vector2i = Vector2i(4, 4)
	f.actions.grid.heights[Vector2i(6, 4)] = 2
	f.actions.grid.pits = [Vector2i(6, 3)]
	f.actions.grid.blocked_cells = [Vector2i(6, 5)]
	var cells: Array[Vector2i] = f.actions.grid.sweep_cells(origin, Vector2i(5, 4), false, true)
	_check(cells.size() == 11 and Vector2i(6, 6) in cells, "늘어난 칸도 높이 차 2, 낭떠러지, 막힌 칸은 뺌: " + str(cells))


## 명중굴림 1번을 모두의 AC와 견주고, 굴림 창도 하나다. 피해는 맞은 적마다 굴린다.
func _test_sweep_rolls_once() -> void:
	var f: Fixture = _fixture([], [Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5), Vector2i(3, 4)])
	_toughen(f.units[3])
	var needed: Array = f.units.slice(2, 5).map(func(unit: CombatUnit) -> int: return f.actions.grid.armor_class(unit))
	_check(needed[0] == needed[2] and needed[1] == 9, "가운데 적만 AC가 높음: " + str(needed))
	# 면 n의 값은 d20에서 n + 4다.
	f.actions.dice = _dice([3, 3, 6], [20, 20, 20])
	_check(await f.actions.sweep(f.units[0], Vector2i(5, 4)), "휩쓸기 실행")
	_check(_lost(f) == [4, 0, 5, 0], "값 7로 AC %s 가운데 낮은 둘만 맞고, 피해는 7과 10의 절반(올림): %s" % [needed, _lost(f)])
	_check(f.rolls.size() == 1 and f.sweeps == [[false, false]], "굴림 창 하나에 보통 모양: %d, %s" % [f.rolls.size(), f.sweeps])
	_check("2/3" in f.rolls[0].partial_text(), "맞은 적의 수를 결과 자리에 적음: " + f.rolls[0].partial_text())
	_check(f.feedback.count("3 빗나감") == 1 and f.feedback.filter(func(text: String) -> bool: return "빗나감" in text).size() == 1, "빗나간 적에게만 빗나감: " + str(f.feedback))
	# 처음 닿는 칸에 적이 없으면 굴리지 않는다.
	var empty: Fixture = _fixture([], [Vector2i(6, 4)], 20)
	empty.actions.dice = _dice([], [])
	await empty.actions.sweep(empty.units[0], Vector2i(5, 4))
	_check(_lost(empty) == [0] and empty.rolls.is_empty() and empty.sweeps == [[false, false]] and empty.units[0].action_left == 0,
		"거리 2에만 적이 있으면 굴림 없이 행동을 씀")


## 유리·불리가 섞이면 두 개를 굴려 유리한 적은 큰 값, 불리한 적은 작은 값, 보통은 첫 번째 값을 쓴다.
func _test_sweep_mixed_modes() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var good: CombatChecks.RollMode = CombatChecks.RollMode.ADVANTAGE
	var bad: CombatChecks.RollMode = CombatChecks.RollMode.DISADVANTAGE
	var modes: Array[CombatChecks.RollMode] = [good, normal, bad]
	var rolls: Array[CombatChecks.RollResult] = CombatChecks.shared_hit_rolls(20, 1, [10, 10, 10], modes, _dice([7, 3], [20, 20]))
	_check(rolls.map(func(roll: CombatChecks.RollResult) -> int: return roll.total) == [12, 12, 8], "첫 주사위가 클 때 유리 12, 보통 12, 불리 8")
	rolls = CombatChecks.shared_hit_rolls(20, 1, [10, 10, 10], modes, _dice([3, 7], [20, 20]))
	_check(rolls.map(func(roll: CombatChecks.RollResult) -> bool: return roll.success) == [true, false, false], "첫 주사위가 작을 때 유리한 적만 맞음")
	_check(CombatChecks.shared_hit_rolls(20, 0, [5, 9], [normal, normal], _dice([3], [20])).size() == 2, "모두 보통이면 주사위 하나")
	# 기절한 적은 유리하다. 전투에서도 창 하나에 두 개를 보인다.
	var f: Fixture = _fixture([], [Vector2i(5, 4), Vector2i(5, 5)])
	f.units[2].is_stunned = true
	f.actions.dice = _dice([2, 12, 1], [20, 20, 20])
	_toughen(f.units[3])
	await f.actions.sweep(f.units[0], Vector2i(5, 4))
	_check(_lost(f) == [3, 0] and f.rolls.size() == 1 and "1/2" in f.rolls[0].partial_text(),
		"기절한 적은 큰 값 16, 보통 적은 첫 값 6으로 AC 4와 9에 견줌: %s %s" % [_lost(f), f.rolls[0].partial_text()])


## 강화하면 등 뒤의 적까지 벤다.
func _test_sweep_upgrade() -> void:
	var f: Fixture = _fixture(["sweep"], [Vector2i(5, 4), Vector2i(3, 4), Vector2i(3, 5)])
	f.actions.dice = _dice([15, 1, 1, 1], [20, 20, 20, 20])
	await f.actions.sweep(f.units[0], Vector2i(5, 4))
	_check(_lost(f) == [3, 3, 3] and f.sweeps == [[true, false]], "주변 8칸의 적이 모두 맞음: %s %s" % [_lost(f), f.sweeps])


## 절대성공하면 거리 2의 적까지 AC와 관계없이 맞는다. 보통 명중이면 닿지 않는다.
func _test_sweep_absolute() -> void:
	var spots: Array[Vector2i] = [Vector2i(5, 4), Vector2i(6, 4), Vector2i(6, 6), Vector2i(2, 4), Vector2i(3, 4)]
	var f: Fixture = _fixture([], spots, 1)
	_toughen(f.units[3])
	f.actions.dice = _dice([20, 1, 1, 1], [20, 20, 20, 20])
	await f.actions.sweep(f.units[0], Vector2i(5, 4))
	_check(_lost(f) == [3, 3, 3, 0, 0] and f.sweeps == [[false, true]], "정면 반달과 거리 2의 적이 맞고 등 뒤는 아님: %s" % str(_lost(f)))
	var plain: Fixture = _fixture([], spots, 1)
	plain.actions.dice = _dice([19, 1], [20, 20])
	await plain.actions.sweep(plain.units[0], Vector2i(5, 4))
	_check(_lost(plain) == [3, 0, 0, 0, 0], "보통 명중은 거리 2에 닿지 않음: %s" % str(_lost(plain)))
	var both: Fixture = _fixture(["sweep"], spots, 1)
	both.actions.dice = _dice([20, 1, 1, 1, 1], [20, 20, 20, 20, 20])
	await both.actions.sweep(both.units[0], Vector2i(5, 4))
	_check(_lost(both) == [3, 3, 3, 0, 3] and both.sweeps == [[true, true]], "강화했으면 바로 뒤도 맞지만 뒤쪽 거리 2는 아님: %s" % str(_lost(both)))


## 십자 베기로 쓰러뜨리면 강화는 보조 행동, 절대성공은 행동을 돌려준다. 다른 적이 남아 있어야 전투가 이어진다.
func _test_cross_slash_refunds() -> void:
	for case: Array in [[false, false, 0, 0], [true, false, 0, 1], [false, true, 1, 0], [true, true, 1, 1]]:
		var upgrades: Array[String] = []
		if case[0]:
			upgrades.append("cross_slash")
		var f: Fixture = _fixture(upgrades, [Vector2i(5, 4), Vector2i(9, 9)], 1)
		f.units[2].hit_points = 12
		# 첫 타격 5, 둘째 타격 10으로 쓰러진다.
		f.actions.dice = _dice([20 if case[1] else 19, 1, 6], [20, 20, 20])
		await f.actions.cross_slash(f.units[0], f.units[2])
		_check(f.units[2].hit_points == 0 and f.units[0].action_left == case[2] and f.units[0].bonus_action_left == case[3],
			"둘째 타격으로 처치(강화 %s, 절대성공 %s): 행동 %d, 보조 행동 %d" % [case[0], case[1], f.units[0].action_left, f.units[0].bonus_action_left])
		_check(f.rolls.size() == 1 and ("0 action +1" in f.feedback) == case[1] and ("0 bonus_action +1" in f.feedback) == case[0],
			"굴림 창은 하나이고 돌려받은 만큼 머리 위에 띄움: " + str(f.feedback))
		var spared: Fixture = _fixture(upgrades, [Vector2i(5, 4), Vector2i(9, 9)], 1)
		spared.actions.dice = _dice([20 if case[1] else 19, 1, 6], [20, 20, 20])
		await spared.actions.cross_slash(spared.units[0], spared.units[2])
		_check(_lost(spared)[0] == 6 + 10 and spared.units[0].action_left == 0 and spared.units[0].bonus_action_left == 0,
			"살아남으면 돌려받지 않음: 피해 %s" % str(_lost(spared)))
	var first: Fixture = _fixture(["cross_slash"], [Vector2i(5, 4), Vector2i(9, 9)], 1)
	first.units[2].hit_points = 1
	first.actions.dice = _dice([20, 1], [20, 20])
	await first.actions.cross_slash(first.units[0], first.units[2])
	_check(first.units[0].action_left == 1 and first.units[0].bonus_action_left == 1, "첫 타격으로 쓰러뜨려도 돌려받음")


## 강철 돌진을 강화하면 맞은 적이 1턴 기절한다. 보스는 기절하지 않는다.
func _test_steel_charge_stun() -> void:
	for case: Array in [["plain", [] as Array[String], false], ["upgraded", ["steel_charge"] as Array[String], true], ["boss", ["steel_charge"] as Array[String], false], ["miss", ["steel_charge"] as Array[String], false]]:
		var f: Fixture = _fixture(case[1] as Array[String], [Vector2i(5, 4), Vector2i(9, 9)])
		if case[0] == "boss":
			f.units[2].kind = CombatUnit.Kind.SCRAP_ROBOT_1000
		f.actions.dice = _dice([1], [20]) if case[0] == "miss" else _dice([15, 1], [20, 20])
		await f.actions.steel_charge(f.units[0], f.units[2])
		_check(f.units[2].is_stunned == case[2], "강철 돌진의 기절(%s): %s" % [case[0], f.units[2].is_stunned])
	var f: Fixture = _fixture(["steel_charge"], [Vector2i(5, 4), Vector2i(9, 9)])
	f.actions.dice = _dice([15, 1], [20, 20])
	await f.actions.steel_charge(f.units[0], f.units[2])
	_check(not f.actions.status_clock.can_act(f.units[2]) and f.units[2].cell == Vector2i(6, 4), "기절한 적은 밀려나고 행동하지 못함")
	f.actions.status_clock.on_turn_started(f.units[0])
	_check(not f.units[2].is_stunned, "전사의 다음 턴 시작에 풀림")


## 반격은 힘으로 굴린다. 강화하면 맞았을 때도 반격하고 피해는 절반(내림, 최소 1)이다.
func _test_counter_when_hit() -> void:
	for upgraded: bool in [false, true]:
		var upgrades: Array[String] = []
		if upgraded:
			upgrades.append("counter")
		var f: Fixture = _fixture(upgrades)
		f.turns.current_unit = f.units[2]
		ScriptedDice.start_turn(f.units[2])
		var sides: Array[int] = ScriptedDice.attack_sides(f.units[2]) + ScriptedDice.damage_sides(f.units[2])
		var faces: Array[int] = [sides[0], 1]
		if upgraded:
			faces.append(5)
			sides.append_array(ScriptedDice.damage_sides(f.units[0], "counter"))
		f.actions.dice = _dice(faces, sides)
		await f.actions.attack(f.units[2], f.units[0])
		_check(f.units[0].hit_points < HP and _lost(f) == ([4] if upgraded else [0]) and f.units[0].reaction_left == (0 if upgraded else 1),
			"맞았을 때(강화 %s) 힘 굴림 9의 절반 4로 반격: %s" % [upgraded, _lost(f)])
		_check(f.prompts.size() == int(upgraded) and (not upgraded or "피해 힘 d20의 절반" in f.prompts[0]), "묻는 창에 절반이라고 적음: " + str(f.prompts))
	# 가산치까지 더한 값을 절반으로 나눈다: (9 + 함성 3) / 2.
	var loud: Fixture = _fixture(["counter", "battle_cry"])
	loud.units[0].battle_cry_bonus = 1
	loud.units[0].battle_cry_turns = 2
	loud.units[0].battle_cry_source = loud.units[0]
	loud.turns.current_unit = loud.units[2]
	ScriptedDice.start_turn(loud.units[2])
	var loud_sides: Array[int] = ScriptedDice.attack_sides(loud.units[2]) + ScriptedDice.damage_sides(loud.units[2])
	loud.actions.dice = _dice([loud_sides[0], 1, 5], loud_sides + ScriptedDice.damage_sides(loud.units[0], "counter"))
	await loud.actions.attack(loud.units[2], loud.units[0])
	_check(_lost(loud) == [6], "맞고 하는 반격은 함성까지 더한 12의 절반 6: " + str(_lost(loud)))
	# 맞고 쓰러지면 반격하지 않는다. 빗나간 공격에는 강화해도 온전한 피해다.
	var downed: Fixture = _fixture(["counter"])
	downed.units[0].hit_points = 1
	downed.turns.current_unit = downed.units[2]
	ScriptedDice.start_turn(downed.units[2])
	downed.actions.dice = _dice([ScriptedDice.attack_sides(downed.units[2])[0], 1], ScriptedDice.attack_sides(downed.units[2]) + ScriptedDice.damage_sides(downed.units[2]))
	await downed.actions.attack(downed.units[2], downed.units[0])
	_check(downed.prompts.is_empty() and _lost(downed) == [0], "쓰러지면 반격 없음")
	var missed: Fixture = _fixture(["counter"])
	missed.turns.current_unit = missed.units[2]
	ScriptedDice.start_turn(missed.units[2])
	missed.actions.dice = _dice([1, 5], ScriptedDice.attack_sides(missed.units[2]) + ScriptedDice.damage_sides(missed.units[0], "counter"))
	await missed.actions.attack(missed.units[2], missed.units[0])
	_check(_lost(missed) == [9], "빗나가면 온전한 피해: " + str(_lost(missed)))


## 장막을 강화하면 방어막이 남아 있는 동안 명중 +2다.
func _test_veil_hit_bonus() -> void:
	var f: Fixture = _fixture(["holy_veil"])
	var warrior: CombatUnit = f.units[0]
	_toughen(f.units[2])
	var before: float = f.actions.grid.attack_preview(warrior, f.units[2]).chance
	_check(warrior.get_hit_bonus() == 0, "방어막이 없으면 그대로")
	f.actions.dice = _dice([5], [12])
	f.actions.use_self(warrior, "holy_veil")
	_check(warrior.get_hit_bonus() == 2 and warrior.get_attack_bonus() == 0, "방어막이 있으면 명중 +2, DC는 그대로: %d" % warrior.get_hit_bonus())
	var with_veil: float = f.actions.grid.attack_preview(warrior, f.units[2]).chance
	f.actions.resolution.damage(warrior, warrior.shield_points)
	_check(warrior.shield_points == 0 and warrior.get_hit_bonus() == 0 and f.actions.grid.attack_preview(warrior, f.units[2]).chance == before and before < with_veil,
		"방어막이 깨지면 바로 사라지고 명중률에도 반영")
	var plain: Fixture = _fixture()
	plain.actions.dice = _dice([5], [12])
	plain.actions.use_self(plain.units[0], "holy_veil")
	_check(plain.units[0].get_hit_bonus() == 0, "강화하지 않으면 명중은 그대로")


## 팔랑크스는 전사의 건강 주사위를 따라가고, 강화하면 내성굴림에도 더한다.
func _test_phalanx() -> void:
	var f: Fixture = _fixture()
	f.units[1].cell = Vector2i(3, 4)
	var grid: CombatGrid = f.actions.grid
	var values: Array[int] = []
	MonsterBaseline.use_starting_dice()
	for steps: int in range(4):
		f.units[0].growth.die_steps[CombatUnit.Ability.HEALTH] = steps
		values.append(grid.phalanx_bonus(f.units[1]))
	f.units[0].growth.die_steps[CombatUnit.Ability.HEALTH] = 0
	MonsterBaseline.apply()
	_check(values == [1, 2, 3, 4], "건강 d8, d10, d12, d20에서 +1, +2, +3, +4: " + str(values))
	_check(grid.phalanx_save_bonus(f.units[0]) == 0 and grid.phalanx_save_bonus(f.units[1]) == 0, "강화하지 않으면 내성굴림은 그대로")
	f.units[0].growth.upgraded.append("phalanx")
	_check(grid.phalanx_save_bonus(f.units[0]) == 3 and grid.phalanx_save_bonus(f.units[1]) == 3 and grid.phalanx_save_bonus(f.units[2]) == 0,
		"강화하면 전사와 인접한 아군의 내성굴림에 같은 값")
	for ally: CombatUnit in [f.units[0], f.units[1]]:
		var sides: int = ally.get_ability_sides(CombatUnit.Ability.STRENGTH)
		var saves: Array[CombatChecks.RollResult] = []
		f.actions.dice = _dice([2, 2], [sides, sides])
		for near: bool in [true, false]:
			f.units[1].cell = Vector2i(3, 4) if near else Vector2i(0, 9)
			saves.append((await f.actions.resolution.save_together([ally] as Array[CombatUnit], "pull", 5))[ally])
		f.units[1].cell = Vector2i(3, 4)
		_check(saves[0].total == saves[1].total + 3, "내성굴림에 실제로 +3: %d, %d" % [saves[0].total, saves[1].total])


## 괴력의 사내: 기회 공격을 건강으로 굴린다. 강화하면 빗나가도 이동력이 절반(올림)이 된다.
func _test_brawn() -> void:
	for upgraded: bool in [false, true]:
		var upgrades: Array[String] = []
		if upgraded:
			upgrades.append("brawn")
		var f: Fixture = _fixture(upgrades)
		var enemy: CombatUnit = f.units[2]
		f.turns.current_unit = enemy
		ScriptedDice.start_turn(enemy)
		enemy.movement_left = 5
		f.actions.dice = _dice([1], [12])
		# (6,4)를 거쳐 가는 길: 떠날 때 5칸이 남아 있고, 빗나가면 3칸이 된다.
		await f.actions.move_to(enemy, Vector2i(6, 4))
		_check(enemy.cell == Vector2i(6, 4) and enemy.movement_left == (2 if upgraded else 4),
			"빗나간 기회 공격(강화 %s) 뒤 남은 이동력: %d" % [upgraded, enemy.movement_left])
		_check(("2 slowed " in f.feedback) == upgraded and ("빗나가도" in f.prompts[0]) == upgraded, "머리 위와 확인 창: %s %s" % [f.feedback, f.prompts])
	# 갈 길이 모자라면 닿는 데까지만 간다.
	var far: Fixture = _fixture(["brawn"])
	var runner: CombatUnit = far.units[2]
	far.turns.current_unit = runner
	ScriptedDice.start_turn(runner)
	runner.movement_left = 4
	far.actions.dice = _dice([1], [12])
	await far.actions.move_to(runner, Vector2i(9, 4))
	# 줄어든 이동력을 다 쓴 칸이 다른 아군의 주변이어도, 떠나지 못하므로 그 아군에게는 묻지 않는다.
	var stopped: Fixture = _fixture(["brawn"])
	stopped.units[1].kind = CombatUnit.Kind.WARRIOR
	stopped.units[1].cell = Vector2i(6, 5)
	stopped.turns.current_unit = stopped.units[2]
	ScriptedDice.start_turn(stopped.units[2])
	stopped.units[2].movement_left = 4
	stopped.actions.dice = _dice([1], [12])
	await stopped.actions.move_to(stopped.units[2], Vector2i(9, 4))
	_check(stopped.units[2].cell == Vector2i(7, 4) and stopped.prompts.size() == 1 and stopped.units[1].reaction_left == 1,
		"멈춘 칸에서는 기회 공격을 묻지 않음: %s %s" % [stopped.units[2].cell, stopped.prompts])
	# 1칸 남았으면 올림한 절반도 1칸이라 알리지 않는다.
	var last: Fixture = _fixture(["brawn"])
	last.turns.current_unit = last.units[2]
	ScriptedDice.start_turn(last.units[2])
	last.units[2].movement_left = 1
	last.actions.dice = _dice([1], [12])
	await last.actions.move_to(last.units[2], Vector2i(6, 4))
	_check(last.units[2].cell == Vector2i(6, 4) and "2 slowed " not in last.feedback and not _logged(last, "이동력 절반"), "남은 1칸은 그대로: " + str(last.feedback))
	# 점프 비용이 모자라면 뛰지 못한다.
	for movement: int in [2, 4]:
		var jumped: Fixture = _fixture(["brawn"])
		var jumper: CombatUnit = jumped.units[2]
		jumped.turns.current_unit = jumper
		ScriptedDice.start_turn(jumper)
		jumper.movement_left = movement
		var cost: int = jumped.actions.jump_cells(jumper)[Vector2i(7, 4)]
		jumped.actions.dice = _dice([1], [12])
		await jumped.actions.jump_to(jumper, Vector2i(7, 4))
		_check(cost == 2 and jumper.bonus_action_left == 0 and jumper.cell == (Vector2i(5, 4) if movement == 2 else Vector2i(7, 4))
			and jumper.movement_left == (1 if movement == 2 else 0) and not jumped.actions.busy, "이동력 %d로 뛴 점프: %s, 남은 이동력 %d" % [movement, jumper.cell, jumper.movement_left])
	# 첫 기회 공격으로 비용이 모자라졌으면 뛰지 못하므로 다음 아군에게는 묻지 않는다.
	var grounded: Fixture = _fixture(["brawn"])
	grounded.units[1].kind = CombatUnit.Kind.WARRIOR
	grounded.units[1].cell = Vector2i(4, 5)
	grounded.turns.current_unit = grounded.units[2]
	ScriptedDice.start_turn(grounded.units[2])
	grounded.units[2].movement_left = 2
	grounded.actions.dice = _dice([1], [12])
	await grounded.actions.jump_to(grounded.units[2], Vector2i(7, 4))
	_check(grounded.prompts.size() == 1 and grounded.units[1].reaction_left == 1 and grounded.units[2].cell == Vector2i(5, 4),
		"취소된 점프는 남은 아군에게 묻지 않음: %d번" % grounded.prompts.size())
	_check(runner.cell == Vector2i(7, 4) and runner.movement_left == 0 and not far.actions.busy, "이동력 4가 2로 줄어 2칸만 감: %s" % runner.cell)


## 전투의 함성: 강화하면 의지 단계만큼 모든 아군의 공격 피해가 늘고, 절대성공이면 3턴 간다.
func _test_battle_cry() -> void:
	var f: Fixture = _fixture(["battle_cry"], [Vector2i(5, 4)], 1)
	var warrior: CombatUnit = f.units[0]
	var archer: CombatUnit = f.units[1]
	var damage: int = CombatChecks.step(warrior.get_ability_sides(CombatUnit.Ability.WILL))
	f.actions.dice = _dice([4], [8])
	f.actions.use_self(warrior, "battle_cry")
	_check(damage == 3 and warrior.battle_cry_turns == 2 and archer.get_battle_cry_damage() == 3 and f.units[2].get_battle_cry_damage() == 0,
		"의지 d8이면 모든 아군의 피해 +3, 2턴")
	_check(_logged(f, "아군 명중 +5, 피해 +3, 2턴"), "로그에 명중과 피해: " + str(f.logs))
	warrior.action_left = 1
	f.actions.dice = _dice([15, 1], [20, 20])
	await f.actions.attack(warrior, f.units[2])
	_check(_lost(f) == [6 + 3], "기본 공격 피해 6 + 3: " + str(_lost(f)))
	warrior.action_left = 1
	f.actions.dice = _dice([15, 1], [20, 20])
	await f.actions.sweep(warrior, Vector2i(5, 4))
	_check(_lost(f) == [9 + 3 + 3], "휩쓸기는 절반으로 나눈 뒤 +3: " + str(_lost(f)))
	# 폭죽 화살도 내성에 성공해 절반이 된 뒤에 함성의 피해를 더한다.
	var finesse: int = archer.get_ability_sides(CombatUnit.Ability.FINESSE)
	var burst: int = 2 * CombatChecks.face_value(finesse, 3)
	for saved: bool in [false, true]:
		var before: int = f.units[2].hit_points
		f.actions.dice = _dice([3, 3], [finesse, finesse])
		f.actions.call("_firework_hit", archer, f.units[2], saved)
		_check(before - f.units[2].hit_points == (CombatChecks.halve_damage(burst) if saved else burst) + 3, "폭죽 화살(내성 성공 %s)의 피해: %d" % [saved, before - f.units[2].hit_points])
	_check(f.logs[-1].contains("→ %d + 3" % CombatChecks.halve_damage(burst)), "로그의 식도 절반 뒤에 +3: " + f.logs[-1])
	for turn: int in range(2):
		f.turns.turn_started.emit(warrior)
	_check(archer.get_battle_cry_damage() == 0, "함성이 끝나면 피해도 돌아옴")
	var loud: Fixture = _fixture([], [Vector2i(5, 4)], 1)
	loud.actions.dice = _dice([8], [8])
	loud.actions.use_self(loud.units[0], "battle_cry")
	_check(loud.units[1].battle_cry_turns == 3 and loud.units[1].battle_cry_bonus == 9 and loud.units[1].get_battle_cry_damage() == 0,
		"의지의 절대성공이면 3턴, 강화하지 않으면 피해는 그대로")
	for unit: CombatUnit in loud.units:
		unit.hit_points = unit.get_max_hit_points()
		unit.absolute_faces.clear()
	var saved: Array = loud.units.map(func(unit: CombatUnit) -> Dictionary: return unit.save_state(loud.units))
	_check(saved.all(func(data: Dictionary) -> bool: return CombatUnit.is_valid_state(data, loud.units.size(), Vector2i(10, 10))), "3턴이 남은 전투도 저장하고 이어 함")


## 설명은 강화 전과 후를 가려 적는다. 절대성공 보너스는 절대성공면이 있을 때만 보인다.
func _test_texts() -> void:
	var tree: CombatSkillTree = CombatGrowth.tree_of(CombatUnit.Kind.WARRIOR)
	var plain: CombatUnit = _fixture().units[0]
	var upgraded: CombatUnit = _fixture(tree.skills, [Vector2i(5, 4)], 1).units[0]
	for skill: String in tree.skills:
		var line: String = "강화: " + tree.upgrade_text(skill, upgraded)
		_check(line not in CombatSkillGuide.rules(plain, skill)
			and (line in CombatSkillGuide.rules(upgraded, skill)) == (skill not in CombatSkillGuide.UPGRADES_IN_FACTS), "%s: 강화한 뒤에만 강화 줄. 수치 줄이 말하면 되풀이하지 않음" % skill)
		var titles: Array[String] = []
		for unit: CombatUnit in [plain, upgraded]:
			var card: CombatSkillCard = CombatSkillCard.new(skill, unit, true, 248.0)
			root.add_child(card)
			titles.append(card.shown_text().get_slice("\n", 0))
			card.free()
		_check(titles[1] == titles[0] + "+", "강화한 스킬의 이름 뒤에 +: " + str(titles))
	for skill: String in tree.ready_bonuses:
		var line: String = "절대성공: " + ("거리 2배, 17칸 공격" if skill == "sweep" else tree.bonus_text(skill))
		_check(line not in CombatSkillGuide.rules(plain, skill) and line in CombatSkillGuide.rules(upgraded, skill), "%s: 절대성공면이 있을 때만 보너스 줄" % skill)
	_check("정면 반달 5칸" in CombatActionRules.details(plain, "sweep") and "주변 8칸" in CombatActionRules.details(upgraded, "sweep"), "휩쓸기 사거리 글")
	_check("AC +3" in CombatActionRules.details(plain, "phalanx") and "AC·내성굴림 +3" in CombatActionRules.details(upgraded, "phalanx"), "팔랑크스 수치 글")
	_check("피해 보너스" not in CombatActionRules.details(plain, "battle_cry") and "피해 보너스: +3" in CombatActionRules.details(upgraded, "battle_cry"), "전투의 함성 수치 글")
