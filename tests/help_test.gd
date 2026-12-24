extends SceneTree
## 도움말의 글·숫자·그림이 실제 규칙과 같은지 본다. 규칙을 바꾸면 여기서 먼저 어긋나므로 도움말도 함께 고친다.
## 마우스·키보드 조작은 combat_hud_test, 컨트롤러와 일시정지는 pause_test가 실제 입력으로 본다.

const ScriptedDice = preload("res://tests/scripted_dice.gd")
const HERE: Vector2i = Vector2i(4, 4)

var checks: int = 0
var failures: int = 0
var created: Array[CombatUnit] = []
var texts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


## 도움말에 sentence가 있고, 그 말이 게임에서 참이다.
func _says(sentence: String, holds: bool) -> void:
	_check(sentence in texts, "도움말에 있음: " + sentence)
	_check(holds, "게임과 같음: " + sentence)


func _run() -> void:
	var help: HelpScreen = (load("res://scenes/help.tscn") as PackedScene).instantiate() as HelpScreen
	root.add_child(help)
	help.open()
	await process_frame
	for label: Node in help.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	_check_dice(help)
	_check_odds()
	_check_cells()
	await _check_oil_and_rock()
	await _check_turn()
	await _check_skills(help)
	help.free()
	for unit: CombatUnit in created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Help: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 아군 전사(4,4)와 궁수, 적 야만인과 거미가 있는 전투. 필요한 유닛만 가까이 옮겨 쓴다.
func _fight() -> CombatActions:
	var actions: CombatActions = CombatActions.new()
	var units: Array[CombatUnit] = []
	for entry: Array in [[CombatUnit.Kind.WARRIOR, true, HERE], [CombatUnit.Kind.ARCHER, true, Vector2i(0, 9)],
			[CombatUnit.Kind.SPIDERLING, false, Vector2i(9, 0)], [CombatUnit.Kind.WARRIOR, false, Vector2i(9, 9)]]:
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = entry[0]
		unit.is_ally = entry[1]
		unit.cell = entry[2]
		unit.hit_points = unit.get_max_hit_points()
		units.append(unit)
		created.append(unit)
	var turns: CombatTurns = CombatTurns.new()
	ScriptedDice.arrange_turns(turns, units, [units[0], units[1], units[2], units[3]] as Array[CombatUnit])
	actions.initialize(units, turns)
	return actions


func _check_dice(help: HelpScreen) -> void:
	var hit: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 12, CombatChecks.RollMode.NORMAL, ScriptedDice.new([13], [20]), 2)
	_says("명중: 때리는 쪽이 굴립니다", hit.total == 15 and hit.success)
	var save: CombatChecks.RollResult = CombatChecks.saving_throw(8, 0, 10, CombatChecks.RollMode.NORMAL, ScriptedDice.new([5], [8]), 1)
	_says("내성: 버티는 쪽이 굴립니다", save.total == 6 and not save.success)
	var even: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 15, CombatChecks.RollMode.NORMAL, ScriptedDice.new([13], [20]), 2)
	_says("AC 막는 수치", even.success and "≥" in texts)
	_says("DC 필요한 수치", CombatChecks.saving_throw(8, 0, 6, CombatChecks.RollMode.NORMAL, ScriptedDice.new([5], [8]), 1).success)
	_says("언제나 실패", not CombatChecks.hit_roll(20, 50, 1, CombatChecks.RollMode.NORMAL, ScriptedDice.new([1], [20])).success
		and not CombatChecks.saving_throw(4, 50, 1, CombatChecks.RollMode.NORMAL, ScriptedDice.new([1], [4])).success)
	_says("맨 위 1면은 언제나 성공", CombatChecks.absolute_success_faces(12) == 1
		and CombatChecks.hit_roll(12, 0, 99, CombatChecks.RollMode.NORMAL, ScriptedDice.new([12], [12])).success)
	_says("맨 위 3면은 언제나 성공", CombatChecks.absolute_success_faces(20) == 3
		and CombatChecks.saving_throw(20, 0, 99, CombatChecks.RollMode.NORMAL, ScriptedDice.new([18], [20])).success
		and not CombatChecks.saving_throw(20, 0, 99, CombatChecks.RollMode.NORMAL, ScriptedDice.new([17], [20])).success)
	for sides: int in [4, 6, 8, 10]:
		_check(CombatChecks.absolute_success_faces(sides) == 0, "언제나 성공하는 눈은 d12와 d20뿐: d%d" % sides)
	var warrior: CombatUnit = CombatUnit.new_ally(CombatUnit.Kind.WARRIOR)
	created.append(warrior)
	var plain: int = warrior.get_armor_class()
	_check(plain == CombatChecks.standard_value(warrior.get_ability_sides(CombatUnit.Ability.AGILITY)), "장비와 레벨이 없으면 AC는 민첩 표준값: %d" % plain)
	warrior.dice_level = 2
	_says("AC = 민첩 표준값 + 레벨 + 장비", warrior.get_armor_class() == plain + 2)
	warrior.dice_level = 0
	var shove: int = CombatActionRules.save_dc(warrior, "shove")
	warrior.dice_level = 2
	_says("스킬 DC = 쓰는 능력치 표준값 + 레벨 + 장비", shove == CombatChecks.standard_value(warrior.get_ability_sides(CombatUnit.Ability.STRENGTH))
		and CombatActionRules.save_dc(warrior, "shove") == shove + 2)
	var shown: Array = help.sections[2].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	for pair: Array in [[4, 3], [6, 4], [8, 5], [10, 6], [12, 7], [20, 11]]:
		_check(CombatChecks.standard_value(pair[0]) == pair[1] and str(pair[1]) in shown and "d%d" % pair[0] in shown, "d%d의 표준값 %d" % pair)


func _check_odds() -> void:
	var high: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 1, CombatChecks.RollMode.ADVANTAGE, ScriptedDice.new([5, 14], [20, 20]))
	_says("유리 ▲ 높은 값", high.selected_roll == 14)
	var low: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 1, CombatChecks.RollMode.DISADVANTAGE, ScriptedDice.new([5, 14], [20, 20]))
	_says("불리 ▼ 낮은 값", low.selected_roll == 5)
	_says("많은 쪽을 따릅니다.", CombatChecks.roll_mode(2, 1) == CombatChecks.RollMode.ADVANTAGE and CombatChecks.roll_mode(1, 2) == CombatChecks.RollMode.DISADVANTAGE)
	_says("같으면 한 번만 굴립니다.", CombatChecks.roll_mode(1, 1) == CombatChecks.RollMode.NORMAL)
	var actions: CombatActions = _fight()
	var grid: CombatGrid = actions.grid
	var warrior: CombatUnit = actions.units[0]
	var archer: CombatUnit = actions.units[1]
	var spider: CombatUnit = actions.units[2]
	spider.cell = Vector2i(5, 4)
	var mode: Callable = func(attacker: CombatUnit) -> CombatChecks.RollMode: return grid.attack_preview(attacker, spider).mode
	_check(mode.call(warrior) == CombatChecks.RollMode.NORMAL, "까닭이 없으면 한 번 굴림")
	spider.is_stunned = true
	_says("기절한 상대", mode.call(warrior) == CombatChecks.RollMode.ADVANTAGE)
	spider.is_stunned = false
	archer.cell = Vector2i(5, 1)
	grid.heights = {archer.cell: 2}
	_says("높이 2 위에서 원거리", mode.call(archer) == CombatChecks.RollMode.ADVANTAGE)
	grid.heights = {warrior.cell: 2}
	_check(mode.call(warrior) != CombatChecks.RollMode.ADVANTAGE, "높은 곳의 유리는 원거리만")
	grid.heights = {}
	archer.cell = Vector2i(5, 3)
	_says("옆에 적이 있을 때 원거리", mode.call(archer) == CombatChecks.RollMode.DISADVANTAGE)
	grid.water_cells = [warrior.cell]
	_says("물 위에서 공격", mode.call(warrior) == CombatChecks.RollMode.DISADVANTAGE)
	grid.water_cells = [spider.cell]
	_check(mode.call(warrior) == CombatChecks.RollMode.NORMAL, "물 위의 상대를 겨누는 쪽은 불리가 아님")
	grid.water_cells = []
	grid.antlion_cells = [warrior.cell]
	_says("개미지옥에서 공격", mode.call(warrior) == CombatChecks.RollMode.DISADVANTAGE)
	grid.antlion_cells = []
	warrior.distracted_turns = 1
	_says("산만함: 공격과 내성", mode.call(warrior) == CombatChecks.RollMode.DISADVANTAGE
		and CombatActionRules.save_mode(warrior, CombatUnit.Ability.WILL) == CombatChecks.RollMode.DISADVANTAGE)
	warrior.distracted_turns = 0
	warrior.fallen = true
	_says("넘어짐: 민첩 내성", CombatActionRules.save_mode(warrior, CombatUnit.Ability.AGILITY) == CombatChecks.RollMode.DISADVANTAGE
		and CombatActionRules.save_mode(warrior, CombatUnit.Ability.STRENGTH) == CombatChecks.RollMode.NORMAL)
	# 도움말의 그림은 까닭 일곱 가지다. 까닭이 늘면 그림도 늘린다.
	var source: String = FileAccess.get_file_as_string("res://scenes/combat/grid.gd") + FileAccess.get_file_as_string("res://scenes/combat/action_rules.gd")
	_check(source.count(".add_advantage(") == 2 and source.count(".add_disadvantage(") == 6, "유리 까닭 2곳, 불리 까닭 6곳(산만함은 공격과 내성 두 곳)")


func _check_cells() -> void:
	var actions: CombatActions = _fight()
	var grid: CombatGrid = actions.grid
	var warrior: CombatUnit = actions.units[0]
	var archer: CombatUnit = actions.units[1]
	var spider: CombatUnit = actions.units[2]
	var reached: int = 0
	for cell: Vector2i in CombatGrid.surrounding_cells(HERE):
		spider.cell = cell
		reached += int(actions.can_target(warrior, spider, "attack"))
	spider.cell = HERE + Vector2i(2, 0)
	_says("주변 8칸", CombatGrid.surrounding_cells(HERE).size() == 8)
	_says("근접 공격이 닿는 칸", reached == 8 and not actions.can_target(warrior, spider, "attack"))
	var helped: Array[Vector2i] = []
	for cell: Vector2i in CombatGrid.surrounding_cells(HERE):
		archer.cell = cell
		if grid.phalanx_bonus(archer) == 1:
			helped.append(cell)
	helped.sort()
	var beside: Array[Vector2i] = CombatGrid.bordering_cells(HERE)
	beside.sort()
	_says("인접 4칸", beside.size() == 4)
	_says("팔랑크스가 통하는 칸", helped == beside)
	archer.cell = Vector2i(0, 9)
	var corner: Vector2i = HERE + Vector2i(1, -1)
	_says("한 칸에 1, 대각선도 1", actions.reachable_cells(warrior).get(HERE + Vector2i(1, 0)) == 1 and actions.reachable_cells(warrior).get(corner) == 1)
	actions.create_prop(HERE + Vector2i(0, -1), "crate")
	_says("한쪽만 막히면 대각선으로 지나갑니다.", actions.reachable_cells(warrior).get(corner) == 1)
	var rock: CombatGrid.Prop = actions.create_prop(HERE + Vector2i(1, 0), "rock")
	_says("양쪽이 막히면 못 지나갑니다.", grid.is_corner_blocked(HERE, corner) and actions.reachable_cells(warrior).get(corner, 9) > 1)
	_says("길을 막고, 기본 공격으로 부숩니다.", grid.is_blocked(HERE + Vector2i(0, -1)) and CombatProps.max_hit_points("crate") > 0
		and CombatProps.max_hit_points("rock_wall") > 0 and grid.is_blocked(rock.cell))
	grid.water_cells = [HERE]
	var mage: CombatUnit = CombatUnit.new_ally(CombatUnit.Kind.MAGE)
	created.append(mage)
	mage.cell = HERE
	warrior.cell = Vector2i(0, 0)
	mage.refill_turn_resources()
	var usable: Array = (CombatUnitDefinitions.for_unit(CombatUnit.Kind.MAGE, true)["class_actions"] as Array).filter(func(action: String) -> bool:
		return action not in CombatActionRules.PASSIVES and action not in CombatActionRules.GROUNDED_ACTIONS)
	_says("공격이 불리합니다. 마법사 고유 스킬은 쐐기돌만 됩니다.", usable == ["keystone"])


func _check_oil_and_rock() -> void:
	var actions: CombatActions = _fight()
	var warrior: CombatUnit = actions.units[0]
	warrior.refill_turn_resources()
	_check(actions.create_oil(actions.units[1], HERE + Vector2i(2, 0)) and actions.get_grounds().size() == 5, "기름 그림은 십자 5칸")
	var sides: int = warrior.get_ability_sides(CombatUnit.Ability.FINESSE)
	actions.dice = ScriptedDice.new([3], [sides])
	await actions.move_to(warrior, HERE + Vector2i(1, 0))
	_says("드나들 때 솜씨 굴림이 4보다 낮으면 넘어집니다.", warrior.fallen)
	actions = _fight()
	warrior = actions.units[0]
	warrior.refill_turn_resources()
	actions.create_oil(actions.units[1], HERE + Vector2i(2, 0))
	actions.dice = ScriptedDice.new([4], [sides])
	await actions.move_to(warrior, HERE + Vector2i(1, 0))
	_check(not warrior.fallen and warrior.cell == HERE + Vector2i(1, 0), "솜씨 굴림이 4면 넘어지지 않음")
	for rolled: int in [9, 10]:
		actions = _fight()
		warrior = actions.units[0]
		warrior.refill_turn_resources()
		var victim: CombatUnit = actions.units[1]
		victim.hit_points = 40
		victim.cell = HERE + Vector2i(3, 0)
		var rock: CombatGrid.Prop = actions.create_prop(HERE + Vector2i(1, 0), "rock")
		actions.dice = ScriptedDice.new([rolled], [victim.get_ability_sides(CombatUnit.Ability.AGILITY)])
		await actions.attack_prop(warrior, rock)
		_check(victim.is_stunned == (rolled < 10), "3칸 앞까지 구른 바위에 맞고 민첩 굴림 %d" % rolled)
	_says("치면 구릅니다. 맞고 민첩 굴림이 10보다 낮으면 기절합니다.", CombatProps.ROCK_STUN_DC == 10)


func _check_turn() -> void:
	var actions: CombatActions = _fight()
	var warrior: CombatUnit = actions.units[0]
	var archer: CombatUnit = actions.units[1]
	warrior.action_left = 0
	warrior.bonus_action_left = 0
	warrior.reaction_left = 0
	warrior.movement_left = 0
	warrior.refill_turn_resources()
	_says("턴마다 다시 차는 것", warrior.action_left == 1 and warrior.bonus_action_left == 1 and warrior.reaction_left == 1
		and warrior.movement_left == warrior.get_movement())
	for pair: Array in [["attack", 0], ["cross_slash", 0], ["jump", 1], ["potion", 1], ["shove", 1], ["opportunity", 2], ["counter", 2], ["reflex", 2]]:
		_check(CombatActionRules.cost_marks(pair[0])[0] == pair[1], "%s의 자원" % [pair])
	_says("반응: 턴마다 하나만", warrior.reaction_left == 1)
	_says("순서가 이어진 아군은 마음대로 번갈아 움직입니다. 초상을 눌러도 바뀝니다.", actions.turns.select_unit(archer) and actions.turns.current_unit == archer)
	# 기회 공격: 떠나지 않고 상대의 주변 안에서 옮겨도 맞는다. 원거리 기본 공격을 가진 상대는 하지 않는다.
	var foe: CombatUnit = actions.units[3]
	foe.cell = HERE + Vector2i(1, 1)
	foe.refill_turn_resources()
	_says("근접 상대의 주변에서 스스로 움직이면 공격받습니다.", actions.move_opportunity_cells(warrior, [HERE + Vector2i(1, 0)] as Array[Vector2i]) == [HERE]
		and actions.jump_reactors(warrior).size() == 1)
	foe.kind = CombatUnit.Kind.ARCHER
	_check(actions.move_opportunity_cells(warrior, [HERE + Vector2i(1, 0)] as Array[Vector2i]).is_empty(), "원거리 상대는 기회 공격을 하지 않음")
	_says("주변 적이 전사를 노리다 빗나가면 되받아칩니다.", CombatActionRules.belongs_to(warrior, "counter") and not CombatActionRules.belongs_to(archer, "counter"))
	_says("맞기 직전에 이동력 1로 옆 칸에 피합니다.", CombatActionRules.belongs_to(archer, "reflex") and not CombatActionRules.belongs_to(warrior, "reflex")
		and CombatActionRules.EXTRA_COSTS["reflex"] == CombatActionRules.ExtraCost.MOVEMENT)


## 스킬 탭: 직업의 스킬이 모두 있고, 창의 DC와 피해는 규칙이 셈한 값이다(#600).
func _check_skills(help: HelpScreen) -> void:
	var listed: Dictionary[CombatUnit.Kind, Array] = {}
	for button: Button in help.skills.buttons:
		listed.get_or_add(button.get_meta(&"owner_kind"), []).append(button.get_meta(HoverTooltip.SKILL_META))
		_check((button.get_child(0) as TextureRect).texture != null, "%s 아이콘" % button.name)
	for kind: CombatUnit.Kind in CombatUnitDefinitions.playable_allies():
		for skill: String in CombatUnitDefinitions.for_unit(kind, true)["class_actions"]:
			_check(skill in listed[kind], "도움말에 스킬이 있음: " + skill)
	help.show_section(help.section_count() - 1)
	for index: int in range(help.skills.buttons.size()):
		help.skills.select(index)
		await process_frame
		var skill: String = help.skills.buttons[index].get_meta(HoverTooltip.SKILL_META)
		var title: String = CombatActionRules.PASSIVE_NAMES[skill] if skill in CombatActionRules.PASSIVES else CombatActionRules.NAMES[skill]
		_check(help.skills.card.shown_text().begins_with(title), "%s을 고르면 그 설명" % skill)
		if skill in ["firework_arrow", "whistle", "shove"]:
			var owner: CombatUnit = CombatUnit.new_ally(help.skills.buttons[index].get_meta(&"owner_kind"))
			created.append(owner)
			_check("DC %d" % CombatActionRules.save_dc(owner, skill) in help.skills.card.shown_text(), "%s의 DC는 규칙이 셈한 값" % skill)
