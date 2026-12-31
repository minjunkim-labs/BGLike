extends SceneTree
## 세 직업이 함께 쓰는 규칙(#1224): 기본 공격의 절대성공 보너스, 여러 명이 한 번에 하는 내성굴림과 그 창.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var rolls: Array[CombatDiceRoll] = []
	var logs: Array[String] = []


const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []
var _fixtures: Array[Fixture] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("Combat group rolls: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	await _test_basic_attack_bonus()
	await _test_aegisal_bonus()
	await _test_opportunity_bonus()
	await _test_keystone_bonus()
	await _test_other_attacks_have_no_bonus()
	_test_together()
	await _test_saves_are_rolled_before_any_effect()
	_test_fog_is_rolled_together()
	_test_fog_stops_with_the_battle()
	await _test_window()
	for f: Fixture in _fixtures:
		f.actions.roll_animation = Callable()
		for connection: Dictionary in f.actions.logged.get_connections():
			f.actions.logged.disconnect(connection["callable"] as Callable)
	_fixtures.clear()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat group rolls: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


## 아군 둘과 적 둘. 능력치의 절대성공면은 20 하나로 맞춘다.
func _fixture(first: CombatUnit.Kind, second: CombatUnit.Kind = CombatUnit.Kind.ARCHER) -> Fixture:
	var f: Fixture = Fixture.new()
	_fixtures.append(f)
	for index: int in range(4):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = [first, second, CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR][index]
		unit.is_ally = index < 2
		unit.cell = [Vector2i(4, 4), Vector2i(3, 4), Vector2i(5, 4), Vector2i(7, 4)][index]
		unit.hit_points = 60
		for ability: CombatUnit.Ability in CombatUnit.Ability.values():
			unit.absolute_faces[ability] = 1
		f.units.append(unit)
		_created.append(unit)
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(func(message: String) -> void: f.logs.append(message))
	f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
		f.rolls.append(roll)
		await process_frame
	return f


func _dice(faces: Array[int], sides: Array[int]) -> ScriptedDice:
	return ScriptedDice.new(faces, sides)


func _lost(unit: CombatUnit) -> int:
	return 60 - unit.hit_points


## 기본 공격의 절대성공: 피해 주사위를 두 번 굴려 더한다. 무기 피해는 한 번만 더한다.
func _test_basic_attack_bonus() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.WARRIOR)
	var warrior: CombatUnit = f.units[0]
	warrior.weapon = {"stats": {"damage_bonus": 2}}
	f.actions.dice = _dice([20, 6, 3], [20, 20, 20])
	_check(await f.actions.attack(warrior, f.units[2]) and f.actions.last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS
		and f.actions.last_damage_rolls == [10, 7] and _lost(f.units[2]) == 10 + 7 + 2,
		"절대성공한 기본 공격은 피해 눈 10과 7을 더하고 무기 피해 2는 한 번만 더함: %s, 피해 %d" % [f.actions.last_damage_rolls, _lost(f.units[2])])
	_check(f.logs.any(func(line: String) -> bool: return "피해 19 (절대성공 · 힘 d20 10 + 7 + 2)" in line), "로그에 두 눈과 까닭을 적음: " + str(f.logs))
	warrior.action_left = 1
	f.actions.dice = _dice([19, 6], [20, 20])
	await f.actions.attack(warrior, f.units[2])
	_check(f.actions.last_damage_rolls == [10], "보통 명중은 한 번만 굴림")


## 애기살은 두 번 굴려 높은 값을 쓰지만, 절대성공이면 보너스와 겹치지 않고 두 값을 더한다.
func _test_aegisal_bonus() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.ARCHER, CombatUnit.Kind.WARRIOR)
	f.units[0].cell = Vector2i(4, 1)
	f.units[0].aegisal_left = 2
	f.actions.dice = _dice([20, 6, 3], [20, 20, 20])
	await f.actions.attack(f.units[0], f.units[2])
	_check(f.actions.last_damage_rolls == [10, 7] and _lost(f.units[2]) == 17 and f.units[0].aegisal_left == 1,
		"절대성공한 애기살은 주사위 두 개를 더하고 1발을 씀: %s, 피해 %d" % [f.actions.last_damage_rolls, _lost(f.units[2])])
	_check(f.logs.any(func(line: String) -> bool: return "피해 17 (절대성공 · 솜씨 d20 10 + 7" in line), "애기살의 높은 값 대신 합을 적음: " + str(f.logs))
	f.units[0].action_left = 1
	f.actions.dice = _dice([19, 6, 3], [20, 20, 20])
	await f.actions.attack(f.units[0], f.units[2])
	_check(_lost(f.units[2]) == 17 + 10, "보통 명중한 애기살은 그대로 높은 값")


## 기회 공격은 반응으로 하는 기본 공격이라 보너스를 받는다. 몬스터의 절대성공은 명중만 한다.
func _test_opportunity_bonus() -> void:
	var hit: CombatChecks.RollResult = CombatChecks.RollResult.new()
	hit.face = CombatChecks.Face.ABSOLUTE_SUCCESS
	var f: Fixture = _fixture(CombatUnit.Kind.WARRIOR)
	for action: String in ["attack", "opportunity", "keystone"]:
		_check(CombatActionRules.sums_two_damage_rolls(f.units[0], action, hit), "%s는 기본 공격" % action)
		_check(not CombatActionRules.sums_two_damage_rolls(f.units[2], action, hit), "몬스터의 %s에는 보너스 없음" % action)
	f.turns.current_unit = f.units[2]
	ScriptedDice.start_turn(f.units[2])
	f.actions.dice = _dice([ScriptedDice.attack_sides(f.units[2])[0], 1],
		ScriptedDice.attack_sides(f.units[2]) + ScriptedDice.damage_sides(f.units[2]))
	await f.actions.attack(f.units[2], f.units[0])
	_check(f.actions.last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS and f.actions.last_damage_rolls.size() == 1,
		"몬스터가 절대성공해도 피해는 한 번 굴림: %s" % str(f.actions.last_damage_rolls))


## 쐐기돌: 두 번 굴린 값을 더한 뒤 절반으로 나누고 한 번만 올림한다.
func _test_keystone_bonus() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.MAGE)
	f.units[2].cell = Vector2i(6, 4)
	f.actions.dice = _dice([20, 6, 3], [20, 20, 20])
	_check(await f.actions.keystone(f.units[0], f.units[2].cell) and _lost(f.units[2]) == 9,
		"쐐기돌의 절대성공은 (10 + 7) ÷ 2를 올림해 9: %d" % _lost(f.units[2]))
	_check(f.logs.any(func(line: String) -> bool: return "지능 d20 10 + 7 ÷ 2 → 9" in line), "로그에 두 눈: " + str(f.logs))


## 스킬의 명중굴림은 절대성공해도 피해를 두 번 굴리지 않는다.
func _test_other_attacks_have_no_bonus() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.WARRIOR)
	var hit: CombatChecks.RollResult = CombatChecks.RollResult.new()
	hit.face = CombatChecks.Face.ABSOLUTE_SUCCESS
	for action: String in ["sweep", "cross_slash", "steel_charge", "trick_arrow", "arrow_barrage", "bow_bash", "counter"]:
		_check(not CombatActionRules.sums_two_damage_rolls(f.units[0], action, hit), "%s에는 기본 공격 보너스가 없음" % action)
	_check(not CombatActionRules.sums_two_damage_rolls(f.units[0], "attack", null), "명중굴림이 없는 공격에는 보너스 없음")


func _save(unit: CombatUnit, total: int, dc: int) -> CombatDiceRoll:
	var result: CombatChecks.RollResult = CombatChecks.RollResult.new()
	result.rolls = [total]
	result.faces = [2]
	result.selected = 0
	result.selected_roll = total
	result.total = total
	result.success = total >= dc
	return CombatDiceRoll.save(unit, 12, result, 0, tr("DC"), dc, CombatUnit.Ability.AGILITY)


func _test_together() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.WARRIOR)
	var ally: CombatDiceRoll = _save(f.units[0], 5, 9)
	var enemy: CombatDiceRoll = _save(f.units[2], 10, 9)
	_check(CombatDiceRoll.together([ally]) == ally and not ally.is_group(), "아군 혼자면 여느 내성굴림")
	_check(CombatDiceRoll.together([enemy]).is_group() and CombatDiceRoll.together([enemy]).is_shown() and not enemy.is_shown(),
		"광역에 몬스터 하나만 걸려도 결과를 보임. 몬스터가 혼자 하는 굴림은 그대로 안 보임")
	var group: CombatDiceRoll = CombatDiceRoll.together([ally, enemy])
	_check(group.members == ([ally, enemy] as Array[CombatDiceRoll]) and group.goal_text() == "9 이상" and group.ability == CombatUnit.Ability.AGILITY
		and group.includes(f.units[0]) and group.includes(f.units[2]) and not group.includes(f.units[1]),
		"묶음은 모두에게 같은 기준값과 능력치, 굴린 유닛을 가짐")


## 효시·폭죽 화살: 모두의 내성을 한 번에 굴려 보인 뒤에 결과를 하나씩 적용한다.
func _test_saves_are_rolled_before_any_effect() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.ARCHER, CombatUnit.Kind.WARRIOR)
	var archer: CombatUnit = f.units[0]
	f.units[2].cell = Vector2i(6, 3)
	f.units[3].cell = Vector2i(6, 5)
	var applied: Array[int] = []
	f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
		f.rolls.append(roll)
		applied.append(f.units.filter(func(unit: CombatUnit) -> bool: return unit.hit_points < 60 or unit.distracted_turns > 0).size())
		await process_frame
	var sides: int = f.units[2].get_ability_sides(CombatUnit.Ability.WILL)
	f.actions.dice = _dice([1, 1], [sides, sides])
	_check(await f.actions.whistle(archer, Vector2i(5, 4)) and f.rolls.size() == 1 and f.rolls[0].members.size() == 2 and applied == [0],
		"효시는 두 적의 내성을 한 창에 함께 보이고 산만함은 그 뒤에 줌: %s" % str(applied))
	_check([f.units[2], f.units[3]].all(func(unit: CombatUnit) -> bool: return unit.distracted_turns > 0),
		"실패한 적마다 산만함")
	archer.action_left = 1
	f.rolls.clear()
	applied.clear()
	var agility: int = f.units[2].get_ability_sides(CombatUnit.Ability.AGILITY)
	# 산만함이 남아 있어 저마다 두 번 굴린다(불리).
	f.actions.dice = _dice([1, 1, 1, 1, 5, 5, 5, 5], [agility, agility, agility, agility, 20, 20, 20, 20])
	_check(await f.actions.firework_arrow(archer, Vector2i(6, 4)) and f.rolls.size() == 1 and f.rolls[0].members.size() == 2,
		"폭죽 화살도 한 번에 굴림: %d" % f.rolls.size())
	_check(_lost(f.units[2]) == 18 and _lost(f.units[3]) == 18, "피해는 대상마다 따로 굴림: %d %d" % [_lost(f.units[2]), _lost(f.units[3])])


## 독안개를 깔 때 영역 안 모두가 한 번에 굴린다.
func _test_fog_is_rolled_together() -> void:
	var f: Fixture = _fixture(CombatUnit.Kind.WARRIOR)
	var health: Array[int] = []
	for index: int in [0, 1, 2]:
		health.append(f.units[index].get_ability_sides(CombatUnit.Ability.HEALTH))
	f.actions.dice = _dice([2, 2, 2], health)
	_check(f.actions.cast_fog(f.units[3], Vector2i(4, 4)) and f.rolls.size() == 1 and f.rolls[0].members.size() == 3,
		"독안개는 세 명의 내성을 한 창으로 보냄: %s" % str(f.rolls.map(func(roll: CombatDiceRoll) -> int: return roll.members.size())))


## 시전 로그나 앞 묶음의 굴림 연출이 전투를 새로 시작하면 지난 독안개는 더 굴리지 않는다.
func _test_fog_stops_with_the_battle() -> void:
	for at_log: bool in [true, false]:
		var f: Fixture = _fixture(CombatUnit.Kind.WARRIOR)
		var area: Array[Vector2i] = [Vector2i(4, 4), Vector2i(3, 4)]
		# 먼저 깔린 독안개의 DC로 굴리는 전사와 새 독안개의 DC로 굴리는 궁수가 두 묶음이 된다.
		f.actions.grounds.add(f.units[2], Vector2i(4, 4), "fog", 9)
		var restart: Callable = func() -> void: f.actions.initialize(f.units, f.turns)
		if at_log:
			f.actions.logged.connect(func(_message: String) -> void: restart.call(), CONNECT_ONE_SHOT)
		else:
			f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
				f.rolls.append(roll)
				restart.call()
		var faces: Array[int] = []
		var sides: Array[int] = []
		if not at_log:
			faces.append(2)
			sides.append(f.units[0].get_ability_sides(CombatUnit.Ability.HEALTH))
		f.actions.dice = _dice(faces, sides)
		f.actions.grounds.place_fog(f.units[2], Vector2i(4, 4), area, 5)
		_check(f.rolls.size() == int(not at_log) and f.units[0].get_status_count("poison") == 0 and f.units[1].get_status_count("poison") == 0,
			"새 전투에 지난 독안개의 굴림이 없음(로그에서 %s): %d번 굴림" % [at_log, f.rolls.size()])


func _test_window() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	main.get_node("Battle").set_process(false)
	main.get_node("Battle").call("start_battle")
	current_scene = main
	await process_frame
	var battle: Node2D = main.get_node("Battle") as Node2D
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var view: CombatDiceRollView = battle.get("dice_view") as CombatDiceRollView
	var tray: CombatDiceGroupTray = view.get_node("Group") as CombatDiceGroupTray
	# 적만 있는 묶음도 보인다. 화면에서 왼쪽에 선 유닛부터 놓는다.
	var allies: Array = units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally)
	var enemies: Array = units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)
	var saves: Array[CombatDiceRoll] = [_save(enemies[0], 5, 9), _save(enemies[1], 12, 9), _save(allies[0], 9, 9)]
	saves[0].result.total = 7
	saves[2].result.face = CombatChecks.Face.ABSOLUTE_SUCCESS
	var finished: Array[bool] = [false]
	var play: Callable = func() -> void:
		await actions.roll_animation.call(CombatDiceRoll.together(saves))
		finished[0] = true
	play.call()
	await process_frame
	var order: Array = (tray.get("_rolls") as Array).map(func(roll: CombatDiceRoll) -> float:
		return (roll.roller.get_global_transform_with_canvas() * Vector2(0.0, roll.roller.floor_offset_y)).x)
	var sorted: Array = order.duplicate()
	sorted.sort()
	_check(view.visible and tray.visible and order.size() == 3 and order == sorted, "묶음 창은 화면 왼쪽 유닛부터 셋을 나란히 둠: %s" % str(order))
	_check((tray.get_node("Goal") as Label).text == "9 이상" and range(3).all(func(index: int) -> bool: return (tray.get_node("Word%d" % index) as Label).text.is_empty())
		and not (view.get_node("Target") as Label).visible,
		"구르는 동안 기준값만 보이고 결과는 아직 없음")
	_check(get_root().get_visible_rect().encloses(tray.rect()), "창이 화면 안에 다 들어감: %s" % tray.rect())
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	var words: Dictionary = {}
	for index: int in range(3):
		var roll: CombatDiceRoll = (tray.get("_rolls") as Array)[index]
		words[saves.find(roll)] = [(tray.get_node("Word%d" % index) as Label).text, (tray.get_node("Sum%d" % index) as Label).text]
	_check(words == {0: ["실패", "+2 = 7"], 1: ["저항", ""], 2: ["절대성공", ""]}, "멈추면 유닛마다 저항·실패와 짧은 식: %s" % str(words))
	_check(not finished[0], "결과를 읽을 때까지 기다림")
	await create_timer(CombatDiceRollView.GROUP_RELEASE_TIME).timeout
	_check(finished[0] and tray.visible and view.modulate.a == 1.0, "결과를 적용하는 동안에도 창이 남아 있음")
	# 긴 결과 말이 옆 사람의 결과와 겹치지 않고 창 안에 들어간다. 두 언어, 식이 있을 때와 없을 때, 모두 절대실패일 때를 본다.
	var began: String = TranslationServer.get_locale()
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for added: int in [0, 2]:
			for face: CombatChecks.Face in [CombatChecks.Face.ABSOLUTE_FAILURE, CombatChecks.Face.ABSOLUTE_SUCCESS]:
				for alike: int in [1, 3]:
					var group: Array[CombatDiceRoll] = [_save(enemies[0], 5, 9), _save(enemies[1], 5, 9), _save(allies[0], 5, 9)]
					for index: int in range(3):
						group[index].result.total += added
						if index < alike:
							group[index].result.face = face
							group[index].result.success = face == CombatChecks.Face.ABSOLUTE_SUCCESS
					tray.begin(CombatDiceRoll.together(group), Callable())
					var opened: Rect2 = tray.rect()
					tray.settle()
					var boxes: Array = range(3).map(func(index: int) -> Rect2: return (tray.get_node("Word%d" % index) as Label).get_rect())
					_check(not (boxes[0] as Rect2).intersects(boxes[1]) and not (boxes[1] as Rect2).intersects(boxes[2])
						and boxes.all(func(box: Rect2) -> bool: return box.position.x >= opened.position.x and box.end.x <= opened.end.x and box.end.y <= opened.end.y + 4.0)
						and tray.rect() == opened, "결과 말이 겹치지 않음(%s, 더할 값 %d, 같은 면 %d명): %s" % [locale, added, alike, boxes])
	TranslationServer.set_locale(began)
	# 다음 굴림이 오면 묶음 창을 거두고 여느 창을 쓴다.
	play = func() -> void: await actions.roll_animation.call(_save(allies[0], 9, 9))
	play.call()
	await create_timer(CombatDiceRollView.GROUP_HOLD_TIME).timeout
	_check(not tray.visible and (view.get_node("Target") as Label).visible, "다음 굴림은 여느 창으로 보임")
	current_scene.queue_free()
	await process_frame
