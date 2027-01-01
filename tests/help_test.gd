extends SceneTree
## 도움말의 글·숫자·그림이 실제 규칙과 같은지 본다. 적힌 규칙을 바꾸면 여기서 어긋나므로 도움말도 함께 고친다.
## 마우스·키보드 조작은 combat_hud_input_test와 combat_hud_camera_test, 컨트롤러와 일시정지는 pause_test가 실제 입력으로 본다.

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
	preload("res://tests/monster_baseline.gd").learn_all_skills()
	var help: HelpScreen = (load("res://scenes/help.tscn") as PackedScene).instantiate() as HelpScreen
	root.add_child(help)
	help.open()
	await process_frame
	for label: Node in help.find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	_check_controls(help)
	await _check_fit()
	await _check_scroll(help)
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


## 조작 탭의 키와 뜻. 입력 코드(battle.gd, camera.gd, project.godot)의 키를 손으로 옮겼다.
## 키를 누르면 그 일이 되는지는 combat_hud_input_test, combat_hud_camera_test, pause_test가 실제 입력으로 본다.
const KEYS: Dictionary[String, String] = {
	"1~9": "스킬 고르기", "Tab": "다음 아군 (Shift: 이전)", "Space": "누르는 동안 적 턴 4배속", "Z": "이동 취소 (주사위를 굴리기 전)", "T": "적 공격 범위",
	"WASD": "맵 이동", "C": "맵 위치와 크기 되돌리기", "↑↓←→": "버튼 사이 이동", "Enter A": "누르기", "F Y": "자세히 (스킬은 우클릭)",
	"PgUpPgDn RS": "긴 설명 넘기기", "Esc Start": "메뉴 열기 (전투·거점·정비)", "Esc": "창 닫기, 반응 넘기기"
}


func _check_controls(help: HelpScreen) -> void:
	var shown: Dictionary[String, String] = {}
	for node: Node in help.sections[0].find_children("*", "GridContainer", true, false):
		var grid: GridContainer = node as GridContainer
		if grid.get_child(0) is HBoxContainer:
			for index: int in range(0, grid.get_child_count(), 3):
				var keys: String = "".join(_labels(grid.get_child(index)))
				var pad: String = "".join(_labels(grid.get_child(index + 1)))
				shown[(keys + " " + pad).strip_edges()] = (grid.get_child(index + 2) as Label).text
	for keys: String in KEYS:
		_check(shown.get(keys, "") == KEYS[keys], "%s: %s" % [keys, KEYS[keys]])
	var cards: Node = help.sections[0].get_child(0)
	for pair: Array in [[0, "mouse_right"], [1, "mouse_left"]]:
		_check(cards.get_child(pair[0]).find_children("*", "", true, false).any(func(node: Node) -> bool:
			return node is UiType.Glyph and (node as UiType.Glyph).rows == UiType.GLYPHS[pair[1]]), "카드 %d의 마우스 그림: %s" % pair)


func _labels(node: Node) -> Array[String]:
	var found: Array[String] = []
	if node is Label:
		found.append((node as Label).text)
	for child: Node in node.find_children("*", "Label", true, false):
		found.append((child as Label).text)
	return found


## 화면의 식에서 차례대로 읽은 [굴린 눈, 더하는 값, 합, 비교, 목표, 결과]. 식의 라벨은 수와 이름표가 번갈아 온다.
func _equation(help: HelpScreen, index: int) -> Array[String]:
	var card: Node = help.sections[2].get_child(0).get_child(index)
	var found: Array[String] = [(card.find_children("*", "DieFace", true, false)[0] as DieFace).number]
	var labels: Array[Node] = card.find_children("*", "Label", true, false)
	for position: int in [1, 5, 7, 9, 11]:
		found.append((labels[position] as Label).text)
	return found


func _check_dice(help: HelpScreen) -> void:
	# 식의 수를 화면에서 읽어 같은 눈으로 굴린다. d20의 눈은 면 번호보다 4, d8의 눈은 1 크다.
	var line: Array[String] = _equation(help, 0)
	var hit: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, line[4].to_int(), CombatChecks.RollMode.NORMAL, ScriptedDice.new([line[0].to_int() - 4], [20]), line[1].to_int())
	_says("명중굴림: 공격하는 쪽이 굴림", str(hit.total) == line[2] and hit.success and line[3] == "≥" and line[5] == "명중")
	line = _equation(help, 1)
	var save: CombatChecks.RollResult = CombatChecks.saving_throw(8, 0, line[4].to_int(), CombatChecks.RollMode.NORMAL, ScriptedDice.new([line[0].to_int() - 1], [8]), line[1].to_int())
	_says("내성굴림: 대상이 굴림", str(save.total) == line[2] and not save.success and line[3] == "<" and line[5] == "실패")
	var even: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 15, CombatChecks.RollMode.NORMAL, ScriptedDice.new([9], [20]), 2)
	_says("대상의 AC", even.success and "≥" in texts)
	_says("성공 기준", CombatChecks.saving_throw(8, 0, 6, CombatChecks.RollMode.NORMAL, ScriptedDice.new([4], [8]), 1).success)
	_says("능력치 주사위마다 1면", range(1, 21).filter(func(face: int) -> bool: return CombatChecks.face_kind(20, face) == CombatChecks.Face.ABSOLUTE_FAILURE).size() == 1)
	_says("명중·내성굴림: 무조건 실패", not CombatChecks.hit_roll(20, 50, 1, CombatChecks.RollMode.NORMAL, ScriptedDice.new([1], [20])).success
		and not CombatChecks.saving_throw(4, 50, 1, CombatChecks.RollMode.NORMAL, ScriptedDice.new([1], [4])).success)
	_says("피해 굴림: 가장 낮은 수", CombatChecks.damage_roll(20, ScriptedDice.new([1], [20])) == 6)
	# 강화하면 절대성공면이 느는 주사위는 d12부터다. 전사의 민첩은 d4에서 시작한다.
	var growing: Array = CombatChecks.DIE_SIDES.filter(func(sides: int) -> bool:
		var growth: CombatGrowth = CombatGrowth.new()
		growth.die_steps[CombatUnit.Ability.AGILITY] = CombatChecks.DIE_SIDES.find(sides)
		return growth.die_choices(CombatUnit.Ability.AGILITY).any(func(choice: CombatGrowth.DieChoice) -> bool: return choice.absolutes > 0))
	_says("d12부터 주사위 강화로 추가", growing == [12, 20])
	_says("명중·내성굴림: 무조건 성공", CombatChecks.hit_roll(20, 0, 99, CombatChecks.RollMode.NORMAL, ScriptedDice.new([20], [20]), 0, 1).success
		and CombatChecks.saving_throw(12, 0, 99, CombatChecks.RollMode.NORMAL, ScriptedDice.new([12], [12]), 0, 1).success)
	_says("피해 굴림: 가장 높은 수", CombatChecks.damage_roll(20, ScriptedDice.new([18], [20]), 0, 3) == 24)
	var warrior: CombatUnit = CombatUnit.new_ally(CombatUnit.Kind.WARRIOR)
	created.append(warrior)
	_check(CombatActionRules.save_dc(warrior, "shove") == CombatChecks.standard_value(warrior.get_ability_sides(CombatUnit.Ability.STRENGTH)),
		"장비가 없으면 DC는 시전 능력치의 표준값")
	var shown: Array = help.sections[2].find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_says("주사위마다 나오는 수", true)
	for pair: Array in [[4, 2, 1, 3], [6, 4, 2, 6], [8, 6, 3, 9], [10, 8, 4, 12], [12, 10, 5, 15], [20, 15, 6, 24]]:
		_check(CombatChecks.standard_value(pair[0]) == pair[1] and "d%d" % pair[0] in shown, "d%d의 표준값 %d" % pair.slice(0, 2))
		_check("%d~%d" % pair.slice(2) in shown and CombatChecks.damage_roll(pair[0], ScriptedDice.new([2], [pair[0]])) == pair[2]
			and CombatChecks.damage_roll(pair[0], ScriptedDice.new([pair[0]], [pair[0]])) == pair[3], "d%d의 %d~%d" % [pair[0], pair[2], pair[3]])


func _check_odds() -> void:
	var high: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 1, CombatChecks.RollMode.ADVANTAGE, ScriptedDice.new([3, 10], [20, 20]))
	_says("유리 ▲ 높은 값", high.selected_roll == 14)
	var low: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 1, CombatChecks.RollMode.DISADVANTAGE, ScriptedDice.new([3, 10], [20, 20]))
	_says("불리 ▼ 낮은 값", low.selected_roll == 7)
	_says("겹치면 많은 쪽 적용", CombatChecks.roll_mode(2, 1) == CombatChecks.RollMode.ADVANTAGE and CombatChecks.roll_mode(1, 2) == CombatChecks.RollMode.DISADVANTAGE)
	_says("수가 같으면 한 번만 굴림", CombatChecks.roll_mode(1, 1) == CombatChecks.RollMode.NORMAL)
	var actions: CombatActions = _fight()
	var grid: CombatGrid = actions.grid
	var warrior: CombatUnit = actions.units[0]
	var archer: CombatUnit = actions.units[1]
	var spider: CombatUnit = actions.units[2]
	spider.cell = Vector2i(5, 4)
	var mode: Callable = func(attacker: CombatUnit) -> CombatChecks.RollMode: return grid.attack_preview(attacker, spider).mode
	_check(mode.call(warrior) == CombatChecks.RollMode.NORMAL, "까닭이 없으면 한 번 굴림")
	spider.is_stunned = true
	_says("기절한 상대:\n모든 공격", mode.call(warrior) == CombatChecks.RollMode.ADVANTAGE)
	spider.is_stunned = false
	archer.cell = Vector2i(5, 1)
	grid.heights = {archer.cell: 2}
	_says("높이 2 위:\n원거리 공격", mode.call(archer) == CombatChecks.RollMode.ADVANTAGE)
	grid.heights = {warrior.cell: 2}
	_check(mode.call(warrior) != CombatChecks.RollMode.ADVANTAGE, "높은 곳의 유리는 원거리만")
	grid.heights = {}
	archer.cell = Vector2i(5, 3)
	var far: CombatUnit = actions.units[3]
	far.cell = Vector2i(5, 0)
	_check(grid.attack_preview(archer, far).mode == CombatChecks.RollMode.DISADVANTAGE, "옆에 적이 있으면 멀리 쏘아도 불리")
	spider.is_stunned = true
	_says("주변 적:\n원거리 공격", grid.attack_preview(archer, far).mode == CombatChecks.RollMode.NORMAL)
	spider.is_stunned = false
	grid.water_cells = [warrior.cell]
	_says("물 위:\n모든 공격", mode.call(warrior) == CombatChecks.RollMode.DISADVANTAGE)
	grid.water_cells = [spider.cell]
	_check(mode.call(warrior) == CombatChecks.RollMode.NORMAL, "물 위의 상대를 겨누는 쪽은 불리가 아님")
	grid.water_cells = []
	grid.antlion_cells = [warrior.cell]
	_says("개미지옥 위:\n모든 공격", mode.call(warrior) == CombatChecks.RollMode.DISADVANTAGE)
	grid.antlion_cells = []
	warrior.distracted_turns = 1
	_says("산만함:\n공격과 내성", mode.call(warrior) == CombatChecks.RollMode.DISADVANTAGE
		and CombatActionRules.save_mode(warrior, CombatUnit.Ability.WILL) == CombatChecks.RollMode.DISADVANTAGE)
	warrior.distracted_turns = 0
	warrior.fallen = true
	_says("넘어짐:\n민첩 내성", CombatActionRules.save_mode(warrior, CombatUnit.Ability.AGILITY) == CombatChecks.RollMode.DISADVANTAGE
		and CombatActionRules.save_mode(warrior, CombatUnit.Ability.STRENGTH) == CombatChecks.RollMode.NORMAL)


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
	_says("한쪽만 막힘: 통과 가능", actions.reachable_cells(warrior).get(corner) == 1)
	var rock: CombatGrid.Prop = actions.create_prop(HERE + Vector2i(1, 0), "rock")
	_says("양쪽이 막힘: 통과 불가", grid.is_corner_blocked(HERE, corner) and actions.reachable_cells(warrior).get(corner, 9) > 1)
	_says("길을 막음\n기본 공격으로 파괴 가능", grid.is_blocked(HERE + Vector2i(0, -1)) and CombatProps.max_hit_points("crate") > 0
		and CombatProps.max_hit_points("rock_wall") > 0 and grid.is_blocked(rock.cell))
	grid.water_cells = [HERE]
	warrior.cell = HERE
	archer.cell = HERE + Vector2i(1, 1)
	spider.cell = HERE + Vector2i(-1, 0)
	warrior.burn_stacks = 1
	warrior.burn_turns = CombatActionRules.BURN_TURNS
	_check(warrior.get_status_count("burn") == 1, "물 칸에서 끌 화상")
	actions.status_clock.clear_burn_in_water(warrior)
	_says("명중굴림 불리\n화상 해제", grid.attack_preview(warrior, spider).mode == CombatChecks.RollMode.DISADVANTAGE
		and warrior.get_status_count("burn") == 0)


func _check_oil_and_rock() -> void:
	var actions: CombatActions = _fight()
	var warrior: CombatUnit = actions.units[0]
	warrior.refill_turn_resources()
	_check(actions.create_oil(actions.units[1], HERE + Vector2i(2, 0)) and actions.get_grounds().size() == 9, "기름 그림은 3×3 9칸")
	var sides: int = warrior.get_ability_sides(CombatUnit.Ability.FINESSE)
	actions.dice = ScriptedDice.new([4], [sides])
	await actions.move_to(warrior, HERE + Vector2i(1, 0))
	_says("진입, 이탈: 내성굴림\n솜씨 4 이상\n실패 시 넘어짐", warrior.fallen)
	actions = _fight()
	warrior = actions.units[0]
	warrior.refill_turn_resources()
	actions.create_oil(actions.units[1], HERE + Vector2i(2, 0))
	# 솜씨 d4는 3까지 나온다.
	warrior.weapon = {"stats": {"finesse_modifier": 1}}
	actions.dice = ScriptedDice.new([4], [sides])
	await actions.move_to(warrior, HERE + Vector2i(1, 0))
	_check(not warrior.fallen and warrior.cell == HERE + Vector2i(1, 0), "솜씨 굴림이 4면 넘어지지 않음")
	for rolled: int in [9, 10]:
		actions = _fight()
		warrior = actions.units[0]
		warrior.refill_turn_resources()
		var victim: CombatUnit = actions.units[1]
		victim.hit_points = 40
		# 궁수의 민첩 d8은 9까지 나온다.
		victim.weapon = {"stats": {"agility_modifier": 1}}
		victim.cell = HERE + Vector2i(3, 0)
		var rock: CombatGrid.Prop = actions.create_prop(HERE + Vector2i(1, 0), "rock")
		var agility: int = victim.get_ability_sides(CombatUnit.Ability.AGILITY)
		actions.dice = ScriptedDice.new([rolled - 1 - CombatChecks.step(agility) + 2], [agility])
		await actions.attack_prop(warrior, rock)
		_check(victim.is_stunned == (rolled < 10), "3칸 앞까지 구른 바위에 맞고 민첩 굴림 %d" % rolled)
	_says("공격하면 굴러감\n충돌: 민첩 내성 10 이상\n실패 시 기절", CombatProps.ROCK_STUN_DC == 10)


func _check_turn() -> void:
	var actions: CombatActions = _fight()
	var warrior: CombatUnit = actions.units[0]
	var archer: CombatUnit = actions.units[1]
	warrior.action_left = 0
	warrior.bonus_action_left = 0
	warrior.reaction_left = 0
	warrior.movement_left = 0
	warrior.refill_turn_resources()
	_says("한 턴에 쓸 수 있는 것", warrior.action_left == 1 and warrior.bonus_action_left == 1 and warrior.reaction_left == 1
		and warrior.movement_left == warrior.get_movement())
	for pair: Array in [["attack", 0], ["cross_slash", 0], ["jump", 1], ["potion", 1], ["shove", 1], ["opportunity", 2], ["counter", 2], ["reflex", 2]]:
		_check(CombatActionRules.cost_marks(pair[0])[0] == pair[1], "%s의 자원" % [pair])
	_says("반응: 1회, 내 턴이 끝나면 회복", warrior.reaction_left == 1)
	_says("차례가 이어진 아군끼리는 바꿔 가며 조종 가능", actions.turns.select_unit(archer) and actions.turns.current_unit == archer)
	# 기회 공격: 상대의 주변을 벗어날 때만 맞고, 주변 안에서 옮기면 맞지 않는다. 원거리 기본 공격을 가진 상대는 하지 않는다.
	var foe: CombatUnit = actions.units[3]
	foe.cell = HERE + Vector2i(1, 1)
	foe.refill_turn_resources()
	_says("근접 유닛의 주변을 스스로 벗어나면 공격받음", actions.move_opportunity_cells(warrior, [HERE + Vector2i(-1, 0)] as Array[Vector2i]) == [HERE]
		and actions.move_opportunity_cells(warrior, [HERE + Vector2i(1, 0)] as Array[Vector2i]).is_empty()
		and actions.jump_reactors(warrior, HERE + Vector2i(-1, 0)).size() == 1)
	foe.kind = CombatUnit.Kind.ARCHER
	_check(actions.move_opportunity_cells(warrior, [HERE + Vector2i(-1, 0)] as Array[Vector2i]).is_empty(), "원거리 상대는 기회 공격을 하지 않음")
	_says("전사를 노린 주변 적의 공격이 빗나가면 반격", CombatActionRules.belongs_to(warrior, "counter") and not CombatActionRules.belongs_to(archer, "counter"))
	_says("이동력 1로 명중한 공격을 피해 주변 칸으로 이동", CombatActionRules.belongs_to(archer, "reflex") and not CombatActionRules.belongs_to(warrior, "reflex")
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
		if index == 1:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_RIGHT
			click.pressed = true
			for expanded: bool in [true, false]:
				help.skills.buttons[index].gui_input.emit(click)
				_check(help.skills.expanded == expanded and help.skills.selected == index, "스킬 아이콘 우클릭으로 자세한 설명을 여닫음: %s" % expanded)
			help.skills.expanded = true
			help.skills.buttons[2].gui_input.emit(click)
			_check(help.skills.expanded and help.skills.selected == 2, "펼친 채 다른 스킬을 우클릭하면 그 스킬도 펼침")
			help.skills.toggle()
		if skill in ["firework_arrow", "whistle", "shove"]:
			var owner: CombatUnit = CombatUnit.new_ally(help.skills.buttons[index].get_meta(&"owner_kind"))
			created.append(owner)
			_check("%d 이상" % CombatActionRules.save_dc(owner, skill) in help.skills.card.shown_text(), "%s의 DC는 규칙이 셈한 값" % skill)


## 가장 작은 논리 화면에서 탭마다 내용이 스크롤 없이 모두 보인다. 글자가 커지거나 번역이 길어지면 여기서 걸린다.
func _check_fit() -> void:
	var locale: String = TranslationServer.get_locale()
	var window: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		var help: HelpScreen = (load("res://scenes/help.tscn") as PackedScene).instantiate() as HelpScreen
		root.add_child(help)
		help.open()
		for index: int in range(help.section_count()):
			help.show_section(index)
			await process_frame
			await process_frame
			await process_frame
			var needed: Vector2 = (help.scroll.get_child(0) as Control).get_combined_minimum_size()
			_check(needed.y <= help.scroll.size.y and needed.x <= help.scroll.size.x,
				"%s 도움말 %d번 탭이 한 화면에 들어감: %s / %s" % [language, index, needed, help.scroll.size])
		help.free()
	TranslationServer.set_locale(locale)
	root.size = window


## 글이 넘치는 화면에서는 위아래 입력이 본문을 굴린다. 지금 크기에서는 넘치지 않아 본문만 낮춰 본다.
func _check_scroll(help: HelpScreen) -> void:
	help.show_section(0)
	help.scroll.custom_minimum_size.y = 0.0
	help.scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	await process_frame
	await process_frame
	for step: Array in [["ui_down", true], ["ui_up", false]]:
		var event: InputEventAction = InputEventAction.new()
		event.action = step[0]
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		_check((help.scroll.scroll_vertical > 0) == step[1], "넘치는 본문을 위아래 입력으로 굴림: " + step[0])
	help.scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	await process_frame
