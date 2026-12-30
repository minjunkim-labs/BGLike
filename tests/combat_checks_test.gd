extends SceneTree
## M1 3단계의 판정 수학, 상태 조건과 실제 클릭 경로를 검사한다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

var _checks: int = 0
var _failures: int = 0
var _created_units: Array[CombatUnit] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	# 턴을 바로 넘기는 검사라 턴 종료 확인을 끈다. 확인 창은 pause_test가 본다.
	GameSettings.end_turn_check_enabled = false
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("Combat checks: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _run() -> void:
	_test_scripted_dice_leftovers()
	_test_scripted_dice_shortfall()
	_test_modes()
	_test_unit_definitions()
	_test_ability_dice()
	_test_face_table()
	_test_absolute_failure()
	_test_absolute_success()
	await _test_monster_absolute_attack()
	await _test_absolute_faces_everywhere()
	_test_standard_values()
	_test_hit_chances()
	_test_hit_rolls()
	_test_saving_throws()
	_test_ability_modifier_math()
	_test_ability_modifier_units()
	await _test_ability_modifier_attack()
	_test_party_level_units()
	await _test_party_level_attack()
	await _test_battle_rolls()
	await _test_damage_rolls()
	await _test_spin_saves()
	_test_spin_preview()
	_test_shove_pull_preview()
	_test_strength_validation()
	_test_preview_conditions()
	_test_water_preview()
	_test_distracted_preview()
	_test_preview_roll_range()
	_test_save_factors()
	_test_roll_mode_text()
	await _test_water_actions()
	_test_monster_hit_table()
	_test_damage_table()
	await _test_scene_input()
	await _test_scene_spin()
	for unit: CombatUnit in _created_units:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat checks: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


## 다른 ScriptedDice보다 먼저 실행해야 finish()가 이 검사의 인스턴스만 본다.
func _test_scripted_dice_leftovers() -> void:
	var dice: ScriptedDice = ScriptedDice.new([3, 4], [6, 6], [0.5])
	dice.roll(6)
	_check(dice.unused() == [4, 0.5], "굴리지 않은 정수·확률 준비값을 남은 값으로 보고")
	ScriptedDice.new([7], [6]).roll(6)
	ScriptedDice.new([], [], [1.0]).chance()
	var problems: Array[String] = ScriptedDice.finish()
	_check(problems == ["7는 1~6 밖", "확률 1.0은 0 이상 1 미만 밖", "굴리지 않은 준비값 [4, 0.5]"],
		"finish()가 범위 밖 정수·확률과 남은 준비값을 보고 " + str(problems))
	_check(ScriptedDice.finish().is_empty(), "finish()는 보고한 문제와 인스턴스를 비움")


func _test_scripted_dice_shortfall() -> void:
	var dice: ScriptedDice = ScriptedDice.new([3], [6])
	dice.roll(6)
	dice.roll(8)
	dice.chance()
	var seeded: CombatDice = ScriptedDice.new([3], [6]).then_seeded()
	seeded.roll(6)
	seeded.roll(8)
	seeded.chance()
	var problems: Array[String] = ScriptedDice.finish()
	_check(problems == ["준비값 부족 d8", "확률 준비값 부족"],
		"준비값보다 더 굴리면 보고하고 then_seeded()는 seed 굴림을 허용 " + str(problems))


func _unit(kind: CombatUnit.Kind, ally: bool, cell: Vector2i) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = ally
	unit.cell = cell
	unit.hit_points = unit.get_max_hit_points()
	_created_units.append(unit)
	return unit


func _test_unit_definitions() -> void:
	_check(CombatUnitDefinitions.is_playable_ally(CombatUnit.Kind.WARRIOR)
		and CombatUnitDefinitions.is_playable_ally(CombatUnit.Kind.ARCHER),
		"전사·궁수는 플레이 가능한 아군 직업")
	for monster_kind: CombatUnit.Kind in [
		CombatUnit.Kind.SPIDERLING, CombatUnit.Kind.MOTHER_SPIDER, CombatUnit.Kind.FOG_SPIDER,
		CombatUnit.Kind.SCRAP_ROBOT_1000, CombatUnit.Kind.SCRAP_ROBOT_2000, CombatUnit.Kind.SCRAP_ROBOT_3000,
	]:
		_check(not CombatUnitDefinitions.is_playable_ally(monster_kind),
			"몬스터 전용 종류는 플레이 가능 아군이 아님: %d" % monster_kind)
	var ally_warrior: Dictionary = CombatUnitDefinitions.for_unit(CombatUnit.Kind.WARRIOR, true)
	var ally_archer: Dictionary = CombatUnitDefinitions.for_unit(CombatUnit.Kind.ARCHER, true)
	_check(ally_warrior == CombatUnitDefinitions.ALLY_WARRIOR
		and ally_archer == CombatUnitDefinitions.ALLY_ARCHER,
		"아군 종류 조회는 ALLY_WARRIOR·ALLY_ARCHER 정의를 돌려줌")
	_check(ally_warrior["art_id"] == "warrior"
		and ally_warrior["attack_ability"] == CombatUnit.Ability.STRENGTH
		and not ally_warrior["is_ranged"] and not ally_warrior["direct_fire"]
		and ally_warrior["attack_range"] == 1 and ally_warrior["movement"] == 3
		and ally_warrior["abilities"] == [20, 8, 6, 4, 8, 12],
		"ALLY_WARRIOR 정의 필드 일치")
	_check(ally_archer["art_id"] == "archer"
		and ally_archer["attack_ability"] == CombatUnit.Ability.FINESSE
		and ally_archer["is_ranged"] and ally_archer["direct_fire"]
		and ally_archer["attack_range"] == 4 and ally_archer["movement"] == 4
		and ally_archer["abilities"] == [6, 12, 20, 6, 4, 8],
		"ALLY_ARCHER 정의 필드 일치")
	_check(CombatUnitDefinitions.for_unit(CombatUnit.Kind.WARRIOR, false) == CombatUnitDefinitions.NOVICE_BARBARIAN
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.ARCHER, false) == CombatUnitDefinitions.NOVICE_ARCHER
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.SPIDERLING, false) == CombatUnitDefinitions.SPIDERLING
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.MOTHER_SPIDER, false) == CombatUnitDefinitions.MOTHER_SPIDER
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.FOG_SPIDER, false) == CombatUnitDefinitions.FOG_SPIDER
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false) == CombatUnitDefinitions.SCRAP_ROBOT_1000
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.SCRAP_ROBOT_2000, false) == CombatUnitDefinitions.SCRAP_ROBOT_2000
		and CombatUnitDefinitions.for_unit(CombatUnit.Kind.SCRAP_ROBOT_3000, false) == CombatUnitDefinitions.SCRAP_ROBOT_3000,
		"적 종류 조회는 모든 몬스터 정의를 돌려줌")
	_check(CombatUnitDefinitions.NOVICE_BARBARIAN["direct_fire"] == false
		and CombatUnitDefinitions.NOVICE_ARCHER["direct_fire"] == true
		and CombatUnitDefinitions.NOVICE_ARCHER["attack_ability"] == CombatUnit.Ability.AGILITY,
		"풋내기 야만인·궁수의 직사·공격 능력치 정의 일치")
	var unit_warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO)
	var unit_archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i.ZERO)
	var unit_barbarian: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i.ZERO)
	var unit_novice_archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, false, Vector2i.ZERO)
	var unit_spiderling: CombatUnit = _unit(CombatUnit.Kind.SPIDERLING, false, Vector2i.ZERO)
	var unit_boss: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_2000, false, Vector2i.ZERO)
	_check(unit_warrior.get_display_name() == "아군 전사" and unit_warrior.get_short_name() == "전사"
		and unit_warrior.get_art_id() == "warrior"
		and unit_warrior.get_attack_ability() == CombatUnit.Ability.STRENGTH
		and not unit_warrior.is_ranged_attack() and unit_warrior.get_attack_range() == 1
		and unit_warrior.get_movement() == 3 and not unit_warrior.can_drop_extra_reward(),
		"아군 전사 CombatUnit 조회가 정의와 일치")
	_check(unit_archer.get_display_name() == "아군 궁수" and unit_archer.get_short_name() == "궁수"
		and unit_archer.get_art_id() == "archer"
		and unit_archer.get_attack_ability() == CombatUnit.Ability.FINESSE
		and unit_archer.is_ranged_attack() and unit_archer.get_attack_range() == 4
		and unit_archer.get_movement() == 4 and not unit_archer.can_drop_extra_reward(),
		"아군 궁수 CombatUnit 조회가 정의와 일치")
	_check(unit_barbarian.get_display_name() == "풋내기 야만인" and unit_barbarian.get_art_id() == "novice_barbarian"
		and unit_barbarian.get_attack_ability() == CombatUnit.Ability.STRENGTH
		and not unit_barbarian.is_ranged_attack() and unit_barbarian.get_attack_range() == 1
		and unit_barbarian.can_drop_extra_reward(),
		"풋내기 야만인 CombatUnit 조회가 정의와 일치")
	_check(unit_novice_archer.get_display_name() == "풋내기 궁수" and unit_novice_archer.get_art_id() == "novice_archer"
		and unit_novice_archer.get_attack_ability() == CombatUnit.Ability.AGILITY
		and unit_novice_archer.is_ranged_attack() and unit_novice_archer.get_attack_range() == 8
		and unit_novice_archer.can_drop_extra_reward(),
		"풋내기 궁수 CombatUnit 조회가 정의와 일치")
	_check(unit_spiderling.get_art_id() == "spiderling" and unit_spiderling.is_poison_immune()
		and not unit_spiderling.can_drop_extra_reward() and unit_boss.is_boss()
		and unit_boss.get_art_id() == "scrap_robot_2000" and unit_boss.can_drop_extra_reward(),
		"몬스터 특성(새끼 거미 추가 드랍 제외·독 면역, 보스·아트 id) 조회 일치")


func _test_ability_dice() -> void:
	for profile: Array in [
		[CombatUnit.Kind.WARRIOR, true, [20, 8, 6, 4, 8, 12]],
		[CombatUnit.Kind.ARCHER, true, [6, 12, 20, 6, 4, 8]],
		[CombatUnit.Kind.WARRIOR, false, [10, 6, 4, 4, 4, 4]],
		[CombatUnit.Kind.ARCHER, false, [4, 10, 4, 4, 4, 4]],
		[CombatUnit.Kind.SPIDERLING, false, [4, 8, 4, 4, 4, 4]],
		[CombatUnit.Kind.MOTHER_SPIDER, false, [8, 6, 4, 4, 6, 8]],
		[CombatUnit.Kind.FOG_SPIDER, false, [6, 6, 4, 4, 4, 8]],
		[CombatUnit.Kind.SCRAP_ROBOT_1000, false, [12, 4, 8, 4, 12, 4]],
		[CombatUnit.Kind.SCRAP_ROBOT_2000, false, [12, 4, 8, 4, 12, 4]],
		[CombatUnit.Kind.SCRAP_ROBOT_3000, false, [12, 4, 8, 4, 12, 4]],
	]:
		var unit: CombatUnit = _unit(profile[0], profile[1], Vector2i.ZERO)
		for ability: CombatUnit.Ability in CombatUnit.Ability.values():
			_check(unit.get_ability_sides(ability) == profile[2][ability],
				"기획서의 여섯 능력치 주사위: %s %d" % [unit.get_display_name(), ability])


func _test_modes() -> void:
	_check(CombatChecks.roll_mode(0, 0) == CombatChecks.RollMode.NORMAL, "조건 없으면 일반")
	_check(CombatChecks.roll_mode(3, 0) == CombatChecks.RollMode.ADVANTAGE, "유리 여러 개는 한 번의 유리")
	_check(CombatChecks.roll_mode(0, 3) == CombatChecks.RollMode.DISADVANTAGE, "불리 여러 개는 한 번의 불리")
	_check(CombatChecks.roll_mode(2, 1) == CombatChecks.RollMode.ADVANTAGE, "유리 요인이 더 많으면 유리")
	_check(CombatChecks.roll_mode(1, 2) == CombatChecks.RollMode.DISADVANTAGE, "불리 요인이 더 많으면 불리")
	_check(CombatChecks.roll_mode(2, 2) == CombatChecks.RollMode.NORMAL, "유리와 불리 요인 수가 같으면 일반")


## 4-11: 첫 면은 숫자 없는 절대실패, 나머지는 주사위 단계(d4 1 ~ d20 6)부터 1씩 커진다. 절대실패면을 숫자로 쓰면 가장 낮은 숫자다.
func _test_face_table() -> void:
	var table: Dictionary = {
		4: [1, 1, 2, 3],
		6: [2, 2, 3, 4, 5, 6],
		8: [3, 3, 4, 5, 6, 7, 8, 9],
		10: [4, 4, 5, 6, 7, 8, 9, 10, 11, 12],
		12: [5, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
		20: [6, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24],
	}
	for sides: int in table:
		var values: Array[int] = []
		var texts: Array[String] = []
		var kinds: Array[CombatChecks.Face] = []
		var damages: Array[int] = []
		for face: int in range(1, sides + 1):
			values.append(CombatChecks.face_value(sides, face))
			texts.append(CombatChecks.face_text(sides, face))
			kinds.append(CombatChecks.face_kind(sides, face))
			damages.append(CombatChecks.damage_roll(sides, ScriptedDice.new([face], [sides])))
		_check(values == table[sides] and damages == table[sides], "d%d 면의 숫자와 피해 %s (실제 %s, %s)" % [sides, table[sides], values, damages])
		_check(texts[0] == "×" and texts.slice(1) == table[sides].slice(1).map(str), "d%d 면의 글: 절대실패면만 × %s" % [sides, texts])
		_check(kinds[0] == CombatChecks.Face.ABSOLUTE_FAILURE and kinds.count(CombatChecks.Face.NORMAL) == sides - 1,
			"d%d는 첫 면만 절대실패이고 나머지는 모두 일반면" % sides)


## 절대실패면은 가장 낮은 일반면과 숫자가 같아도 판정은 늘 실패한다. 두 번 굴리면 숫자가 같은 일반면보다 낮다.
func _test_absolute_failure() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var advantage: CombatChecks.RollMode = CombatChecks.RollMode.ADVANTAGE
	var disadvantage: CombatChecks.RollMode = CombatChecks.RollMode.DISADVANTAGE
	for row: Array in [[4, 1], [6, 2], [8, 3], [10, 4], [12, 5], [20, 6]]:
		var sides: int = row[0]
		var lowest: int = row[1]
		var failed: CombatChecks.RollResult = CombatChecks.hit_roll(sides, 0, lowest, normal, ScriptedDice.new([1], [sides]))
		var hit: CombatChecks.RollResult = CombatChecks.hit_roll(sides, 0, lowest, normal, ScriptedDice.new([2], [sides]))
		_check(failed.total == lowest and hit.total == lowest and not failed.success and hit.success
			and failed.face == CombatChecks.Face.ABSOLUTE_FAILURE and hit.face == CombatChecks.Face.NORMAL
			and failed.selected_text() == "×" and hit.selected_text() == str(lowest),
			"d%d 절대실패면과 가장 낮은 일반면은 숫자 %d로 같지만 절대실패만 빗나감" % [sides, lowest])
		var saved: CombatChecks.RollResult = CombatChecks.saving_throw(sides, 30, lowest, normal, ScriptedDice.new([1], [sides]))
		_check(not saved.success and saved.face == CombatChecks.Face.ABSOLUTE_FAILURE, "d%d 절대실패면은 내성 가산이 커도 실패" % sides)
		for faces: Array[int] in [[1, 2] as Array[int], [2, 1] as Array[int]]:
			var best: CombatChecks.RollResult = CombatChecks.hit_roll(sides, 0, lowest, advantage, ScriptedDice.new(faces, [sides, sides]))
			var worst: CombatChecks.RollResult = CombatChecks.hit_roll(sides, 0, lowest, disadvantage, ScriptedDice.new(faces, [sides, sides]))
			_check(best.rolls == [lowest, lowest] and best.faces == faces and best.selected == faces.find(2)
				and best.success and best.face == CombatChecks.Face.NORMAL,
				"d%d 유리는 숫자가 같으면 절대실패면 대신 일반면을 고름 %s" % [sides, faces])
			_check(worst.rolls == [lowest, lowest] and worst.faces == faces and worst.selected == faces.find(1)
				and not worst.success and worst.face == CombatChecks.Face.ABSOLUTE_FAILURE,
				"d%d 불리는 숫자가 같으면 절대실패면을 골라 빗나감 %s" % [sides, faces])
		var miss: float = 1.0 / sides
		_check(is_equal_approx(CombatChecks.hit_chance(sides, 0, lowest, normal), 1.0 - miss)
			and is_equal_approx(CombatChecks.hit_chance(sides, 0, lowest, advantage), 1.0 - miss * miss)
			and is_equal_approx(CombatChecks.hit_chance(sides, 0, lowest, disadvantage), (1.0 - miss) * (1.0 - miss)),
			"d%d 명중률도 가장 낮은 숫자와 같은 AC에서 절대실패면만 뺌" % sides)


## 명중률 표에 그린 주사위 면의 이름을 왼쪽부터 모은다.
func _die_faces(tag: CombatAimTag) -> PackedStringArray:
	var names: PackedStringArray = []
	for node: Node in tag.find_children("*", "Control", true, false):
		if node is UiType.Glyph:
			for face: String in ["die_failure", "die_success"]:
				if (node as UiType.Glyph).rows == UiType.GLYPHS[face]:
					names.append(face)
	return names


func _press_detail_key() -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_F
	event.pressed = true
	root.push_input(event)


## 절대성공면은 강화로만 생긴다. 높은 면부터 그 수만큼 가장 높은 숫자로 세고 AC·DC와 무관하게 성공한다.
func _test_absolute_success() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var strength: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO)
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i.ZERO)
	warrior.armor = {"kind": "armor", "stats": {"defense_bonus": 99}}
	CombatUnitDefinitions.SCRAP_ROBOT_1000["armor_class"] = 99
	_check(warrior.get_ability_sides(strength) == 20 and robot.get_ability_sides(strength) == 12
		and _preview_percent(warrior, robot) == 0.0 and _preview_percent(robot, warrior) == 0.0,
		"기본 d20(아군)과 d12(몬스터)에는 절대성공면이 없어 닿을 수 없는 AC에 0%")
	for sides: int in [12, 20]:
		var top: CombatChecks.RollResult = CombatChecks.hit_roll(sides, 0, 99, normal, ScriptedDice.new([sides], [sides]))
		_check(not top.success and top.face == CombatChecks.Face.NORMAL, "기본 d%d의 가장 높은 면은 일반면" % sides)
	# [주사위, 절대성공면 수, 절대성공이 되는 면에 원래 적힌 숫자, 닿을 수 없는 AC의 명중률]
	for row: Array in [
		[12, 1, [15], 8.3],
		[20, 1, [24], 5.0],
		[20, 2, [23, 24], 10.0],
		[20, 3, [22, 23, 24], 15.0],
	]:
		var sides: int = row[0]
		var absolutes: int = row[1]
		var highest: int = row[2].back()
		var label: String = "d%d 절대성공면 %d개" % [sides, absolutes]
		var numbers: Array[int] = []
		for face: int in range(1, sides + 1):
			var result: CombatChecks.RollResult = CombatChecks.hit_roll(sides, 0, 99, normal, ScriptedDice.new([face], [sides]), 0, absolutes)
			var saved: CombatChecks.RollResult = CombatChecks.saving_throw(sides, 0, 99, normal, ScriptedDice.new([face], [sides]), 0, absolutes)
			_check(result.success == saved.success and result.success == (result.face == CombatChecks.Face.ABSOLUTE_SUCCESS),
				"%s: %d째 면은 절대성공일 때만 AC·DC 99에 성공" % [label, face])
			if result.success:
				numbers.append(CombatChecks.face_value(sides, face))
				_check(result.total == highest and result.selected_text() == str(highest)
					and CombatChecks.damage_roll(sides, ScriptedDice.new([face], [sides]), 0, absolutes) == highest,
					"%s: %d째 면은 가장 높은 숫자 %d로 셈" % [label, face, highest])
		_check(numbers == row[2], "%s: 절대성공이 되는 숫자 %s (실제 %s)" % [label, row[2], numbers])
		_check(CombatChecks.face_value(sides, sides - absolutes, absolutes) == int(row[2][0]) - 1,
			"%s: 바로 아래 일반면은 적힌 숫자 그대로" % label)
		var attacker: CombatUnit = warrior if sides == 20 else robot
		attacker.absolute_faces[strength] = absolutes
		var percents: Array[float] = [CombatChecks.hit_chance(sides, 0, 99, normal, 0, absolutes) * 100.0,
			CombatChecks.save_chance(sides, 0, 99, normal, 0, absolutes) * 100.0,
			_preview_percent(attacker, robot if sides == 20 else warrior)]
		_check(percents.all(func(percent: float) -> bool: return absf(percent - row[3]) < 0.05),
			"%s: 닿을 수 없는 AC·DC와 실제 미리보기에서 %.1f%% (실제 %s)" % [label, row[3], percents])
	MonsterBaseline.apply()


## 절대성공면을 얻은 유닛은 능력치 주사위를 굴리는 모든 곳에서 그 면을 쓴다. 두 면이면 위에서 둘째 면도 가장 높은 숫자다.
func _test_absolute_faces_everywhere() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(8, 8))
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE, true, Vector2i(8, 9))
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [warrior, archer, mage, robot]
	for unit: CombatUnit in units:
		for ability: CombatUnit.Ability in CombatUnit.Ability.values():
			unit.absolute_faces[ability] = 2
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	turns.start(units, ScriptedDice.new([7, 11, 7, 3], [8, 12, 8, 4]))
	_check(units.map(func(unit: CombatUnit) -> int: return unit.initiative_roll) == [9, 15, 9, 3], "이니셔티브")
	ScriptedDice.arrange_turns(turns, units, [warrior, archer, mage, robot])
	for unit: CombatUnit in [archer, robot]:
		var sides: int = unit.get_ability_sides(CombatUnit.Ability.HEALTH)
		actions.dice = ScriptedDice.new([sides - 1, sides - 2], [sides, sides])
		_check(actions.resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, 999).success
			and not actions.resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, 999).success, "장판과 독의 내성: %s" % unit.get_display_name())
	archer.weapon = {"kind": "weapon", "stats": {"attack_bonus": 99}}
	actions.dice = ScriptedDice.new([11, 10], [12, 12])
	_check(actions.resolution.roll_save(robot, "whistle", 999).success and not actions.resolution.roll_save(robot, "whistle", 999).success, "스킬의 내성")
	_check(is_equal_approx(CombatActionRules.save_chance(archer, robot, "whistle"), 2.0 / 12.0), "내성 성공률 미리보기")
	warrior.armor = {"kind": "armor", "stats": {"defense_bonus": 99}}
	_check(is_equal_approx(actions.sweep_preview(robot, warrior).chance, 2.0 / 12.0), "휩쓸기 명중률 미리보기")
	warrior.armor = {}
	actions.dice = ScriptedDice.new([11, 7, 19], [12, 8, 20])
	actions.status_clock.apply_holy_veil(warrior)
	actions.status_clock.apply_battle_cry(warrior)
	mage.armor = actions.loot.make_item(CombatLoot.OBSIDIAN_ROBE, {"defense_bonus": 1, "max_hit_points": 2})
	actions.status_clock.apply_obsidian_robe(mage)
	_check([warrior.shield_points, archer.battle_cry_bonus, mage.shield_points] == [15, 9, 24], "성스러운 장막, 전투의 함성, 흑요석 로브")
	var crate: CombatGrid.Prop = actions.create_prop(Vector2i(4, 5), "crate")
	actions.dice = ScriptedDice.new([19], [20]).then_seeded()
	_check(await actions.attack_prop(warrior, crate) and actions.last_damage_rolls == [24], "물체를 때린 피해")
	robot.cell = Vector2i(8, 5)
	robot.hit_points = 999
	turns.select_unit(archer)
	actions.dice = ScriptedDice.new([2, 19, 19], [4, 20, 20])
	_check(await actions.firework_arrow(archer, robot.cell) and actions.last_damage_rolls == [24, 24], "폭죽 화살의 두 눈")
	archer.action_left = 1
	archer.aegisal_left = 1
	archer.weapon = {}
	actions.dice = ScriptedDice.new([19, 2, 19], [20, 20, 20])
	_check(await actions.attack(archer, robot) and actions.last_damage_rolls == [6, 24], "애기살의 두 번째 눈")
	turns.turn_started.disconnect(actions.status_clock.on_turn_started)


## 절대성공면이 있는 몬스터도 AC와 무관하게 명중하고, 피해는 따로 굴린 눈 그대로다.
func _test_monster_absolute_attack() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [robot, warrior]
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	ScriptedDice.arrange_turns(turns, units, [robot, warrior])
	warrior.armor = {"kind": "armor", "stats": {"defense_bonus": 99}}
	# 빗나간 공격에 반격을 묻지 않게 한다.
	warrior.reaction_left = 0
	var before: int = warrior.hit_points
	actions.dice = ScriptedDice.new([12], ScriptedDice.attack_sides(robot))
	_check(await actions.attack(robot, warrior) and not actions.last_attack.success and warrior.hit_points == before,
		"절대성공면이 없는 몬스터는 가장 높은 면도 AC 105에 빗나감")
	robot.absolute_faces[CombatUnit.Ability.STRENGTH] = 1
	robot.action_left = 1
	actions.dice = ScriptedDice.new([12, 2], ScriptedDice.attack_sides(robot) + ScriptedDice.damage_sides(robot))
	_check(await actions.attack(robot, warrior) and actions.last_attack.success
		and actions.last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS and actions.grid.armor_class(warrior) == 105,
		"몬스터의 절대성공면은 AC 105에도 명중")
	_check(actions.last_damage_rolls == [5] and actions.last_damage == 7 and warrior.hit_points == before - 7,
		"절대성공으로 명중해도 추가 피해 없이 힘 d12 5 + 피해 보정 2")
	turns.turn_started.disconnect(actions.status_clock.on_turn_started)


func _test_standard_values() -> void:
	for expected: Array in [[4, 2], [6, 4], [8, 6], [10, 8], [12, 10], [20, 15]]:
		_check(CombatChecks.standard_value(expected[0]) == expected[1],
			"기획서 4-3 표준값 d%d = %d" % expected)


func _test_hit_chances() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	# 기획서 4-13 확률 감각 표: 시작 상태 주사위, 가산 0으로 N 이상.
	var thresholds: Array[int] = [2, 3, 4, 5, 6, 8, 10, 12, 16, 20]
	var table: Dictionary = {
		4: [50.0, 25.0, 0, 0, 0, 0, 0, 0, 0, 0],
		6: [83.3, 66.7, 50.0, 33.3, 16.7, 0, 0, 0, 0, 0],
		8: [87.5, 87.5, 75.0, 62.5, 50.0, 25.0, 0, 0, 0, 0],
		10: [90.0, 90.0, 90.0, 80.0, 70.0, 50.0, 30.0, 10.0, 0, 0],
		12: [91.7, 91.7, 91.7, 91.7, 83.3, 66.7, 50.0, 33.3, 0, 0],
		20: [95.0, 95.0, 95.0, 95.0, 95.0, 85.0, 75.0, 65.0, 45.0, 25.0],
	}
	for sides: int in table:
		for index: int in thresholds.size():
			var percent: float = CombatChecks.hit_chance(sides, 0, thresholds[index], normal) * 100.0
			_check(absf(percent - table[sides][index]) < 0.05,
				"4-13 표 d%d ≥%d = %.1f%% (실제 %.2f%%)" % [sides, thresholds[index], table[sides][index], percent])
	for sides: int in table:
		_check(is_equal_approx(CombatChecks.hit_chance(sides, 0, CombatChecks.standard_value(sides), normal), 0.5),
			"같은 모양 d%d와 가산 0이면 명중률 50%%" % sides)
	_check(is_equal_approx(CombatChecks.hit_chance(10, 3, 6, normal), 0.9)
		and is_equal_approx(CombatChecks.hit_chance(10, 3, 10, normal), 0.6),
		"풋내기 야만인 힘 d10+3은 전사 AC6에 90%, 궁수 AC10에 60%")
	_check(is_equal_approx(CombatChecks.hit_chance(10, 30, 1, normal), 0.9),
		"가산이 아무리 커도 절대실패면은 빗나감")
	_check(is_equal_approx(CombatChecks.hit_chance(20, 0, 99, normal, 0, 3), 0.15)
		and is_equal_approx(CombatChecks.hit_chance(12, -30, 99, normal, 0, 1), 1.0 / 12.0)
		and CombatChecks.hit_chance(10, 0, 99, normal) == 0.0,
		"강화한 절대성공면(d20 3개, d12 1개)은 AC와 무관하게 명중, d10은 없음")
	# 단일 성공률 p에서 유리는 1-(1-p)², 불리는 p²이다.
	_check(is_equal_approx(CombatChecks.hit_chance(20, 0, 8, CombatChecks.RollMode.ADVANTAGE), 0.9775)
		and is_equal_approx(CombatChecks.hit_chance(20, 0, 8, CombatChecks.RollMode.DISADVANTAGE), 0.7225),
		"유리/불리 명중률은 두 번 굴린 면의 열거 (85% → 97.75% / 72.25%)")
	_check(is_equal_approx(CombatChecks.hit_chance(20, 0, 99, CombatChecks.RollMode.DISADVANTAGE, 0, 3), 0.0225),
		"불리에서도 두 면이 모두 절대성공이면 명중")


## 4-1·4-3: 절대면 외에는 대상의 내성 능력치 굴림값 + 방어 가산이 시전자의 DC 이상이면 성공한다.
func _test_saving_throws() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	_check(CombatChecks.save_dc(12, 3) == 13 and CombatChecks.save_dc(12, 3, 2) == 15 and CombatChecks.save_dc(20, 0) == 15,
		"레벨 0·능력치 가감 0인 표본의 DC = 시전 능력치 표준값 + 명중 가산 + 스킬의 DC 보정(기본 0)")
	var result: CombatChecks.RollResult = CombatChecks.saving_throw(20, 1, 10, normal, ScriptedDice.new([5], [20]))
	_check(result.rolls == [9] and result.total == 10 and result.success
		and result.face == CombatChecks.Face.NORMAL, "내성 굴림이 DC와 같으면 성공, 시전자는 굴리지 않음")
	result = CombatChecks.saving_throw(20, 0, 10, normal, ScriptedDice.new([5], [20]))
	_check(not result.success, "내성 굴림이 DC보다 1 낮으면 실패")
	result = CombatChecks.saving_throw(6, 0, 99, normal, ScriptedDice.new([6], [6]))
	_check(not result.success and result.face == CombatChecks.Face.NORMAL, "d6에는 절대성공면이 없어 DC를 넘지 못하면 실패")
	result = CombatChecks.saving_throw(12, 0, 99, normal, ScriptedDice.new([12], [12]), 0, 1)
	_check(result.success and result.face == CombatChecks.Face.ABSOLUTE_SUCCESS, "절대성공면은 DC와 무관하게 성공")
	result = CombatChecks.saving_throw(8, 30, 2, normal, ScriptedDice.new([1], [8]))
	_check(not result.success and result.face == CombatChecks.Face.ABSOLUTE_FAILURE, "절대실패면은 방어 가산이 있어도 실패")
	for mode: CombatChecks.RollMode in [CombatChecks.RollMode.ADVANTAGE, CombatChecks.RollMode.DISADVANTAGE]:
		result = CombatChecks.saving_throw(20, 0, 10, mode, ScriptedDice.new([3, 17], [20, 20]))
		_check(result.rolls == [7, 21] and result.success == (mode == CombatChecks.RollMode.ADVANTAGE)
			and result.mode == mode, "내성굴림의 유리/불리는 굴리는 대상이 두 번 굴림")
	# 8장: 회전회오리 DC 13(고철로봇-3000 힘 d12 표준값 10 + 공격 가산 3), 독 제거 고정 DC 4.
	_check(is_equal_approx(CombatChecks.save_chance(20, 0, 13, normal), 0.6)
		and CombatChecks.save_chance(6, 0, 13, normal) == 0.0,
		"회전회오리 DC 13 민첩 내성 표본: d20 60%, d6 0%")
	_check(is_equal_approx(CombatChecks.save_chance(12, 0, 4, normal), 11.0 / 12.0)
		and is_equal_approx(CombatChecks.save_chance(8, 0, 4, normal), 0.75),
		"독 DC 4: 전사 건강 d12 91.7%, 궁수 건강 d8 75%")
	_check(is_equal_approx(CombatChecks.save_chance(8, 1, 4, normal), 0.875), "방어 가산 +1은 내성 확률에 반영")
	_check(is_equal_approx(CombatChecks.save_chance(20, 0, 13, CombatChecks.RollMode.ADVANTAGE), 1.0 - 0.4 * 0.4),
		"유리 내성 확률은 두 면의 열거")
	_check(CombatChecks.halve_damage(11) == 5 and CombatChecks.halve_damage(10) == 5
		and CombatChecks.halve_damage(1) == 1 and CombatChecks.halve_damage(3) == 1,
		"내성 성공 피해는 절반 내림, 최소 1")


func _test_hit_rolls() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var result: CombatChecks.RollResult = CombatChecks.hit_roll(20, 1, 8, normal, ScriptedDice.new([3], [20]))
	_check(result.rolls == [7] and result.selected_roll == 7 and result.total == 8 and result.success
		and result.face == CombatChecks.Face.NORMAL, "공격 굴림이 AC와 같으면 명중")
	result = CombatChecks.hit_roll(20, 1, 9, normal, ScriptedDice.new([3], [20]))
	_check(not result.success, "공격 굴림이 AC보다 1 낮으면 빗나감")
	result = CombatChecks.hit_roll(20, 0, 99, normal, ScriptedDice.new([18], [20]), 0, 3)
	_check(result.success and result.rolls == [24] and result.total == 24
		and result.face == CombatChecks.Face.ABSOLUTE_SUCCESS, "d20 절대성공면은 숫자 24이며 AC와 무관하게 명중")
	result = CombatChecks.hit_roll(10, 30, 2, normal, ScriptedDice.new([1], [10]))
	_check(not result.success and result.total == 34 and result.face == CombatChecks.Face.ABSOLUTE_FAILURE,
		"절대실패면은 가산이 있어도 빗나감")
	result = CombatChecks.hit_roll(10, 0, 1, normal, ScriptedDice.new([10], [10]))
	_check(result.success and result.face == CombatChecks.Face.NORMAL, "d10의 가장 높은 면은 일반면")
	for mode: CombatChecks.RollMode in [CombatChecks.RollMode.ADVANTAGE, CombatChecks.RollMode.DISADVANTAGE]:
		var advantage: bool = mode == CombatChecks.RollMode.ADVANTAGE
		result = CombatChecks.hit_roll(20, 0, 10, mode, ScriptedDice.new([3, 17], [20, 20]))
		_check(result.rolls == [7, 21] and result.selected_roll == (21 if advantage else 7)
			and result.success == advantage and result.mode == mode, "유리는 높은 값, 불리는 낮은 값을 고름")
		result = CombatChecks.hit_roll(20, 30, 2, mode, ScriptedDice.new([1, 19], [20, 20]), 0, 3)
		_check(result.rolls == [6, 24] and result.success == advantage
			and result.face == (CombatChecks.Face.ABSOLUTE_SUCCESS if advantage else CombatChecks.Face.ABSOLUTE_FAILURE),
			"고른 굴림이 절대면이면 절대면 효과 적용")


## 능력치 가감(#456): 굴림값 = max(1, 눈 + modifier). modifier는 주사위 레벨과 장비의 능력치 가감 합이다.
## 가산은 굴림값에 더한다. 절대면은 눈 기준이다 (item-form.md 3장).
func _test_ability_modifier_math() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var result: CombatChecks.RollResult = CombatChecks.hit_roll(20, 1, 12, normal, ScriptedDice.new([5], [20]), 2)
	_check(result.selected_roll == 9 and result.total == 12 and result.success, "눈 9에 능력치 가감 +2를 더한 굴림값 11에 명중 가산 +1")
	result = CombatChecks.hit_roll(20, 2, 3, normal, ScriptedDice.new([1], [20]), -8)
	_check(result.total == 3 and result.face == CombatChecks.Face.ABSOLUTE_FAILURE and not result.success,
		"굴림값은 가감 뒤에도 최소 1이고 가산은 그 밖에 더함, 절대실패는 눈 기준")
	result = CombatChecks.saving_throw(20, 1, 10, normal, ScriptedDice.new([3], [20]), 2)
	_check(result.total == 10 and result.success, "내성굴림에도 능력치 가감")
	result = CombatChecks.hit_roll(20, 0, 99, normal, ScriptedDice.new([18], [20]), -5, 3)
	_check(result.success and result.face == CombatChecks.Face.ABSOLUTE_SUCCESS, "음수 가감이어도 절대성공은 눈 기준으로 명중")
	_check(is_equal_approx(CombatChecks.hit_chance(10, 1, 9, normal, 2), CombatChecks.hit_chance(10, 3, 9, normal)),
		"명중률은 가감만큼 이동")
	_check(is_equal_approx(CombatChecks.save_chance(8, 0, 4, normal, 1), CombatChecks.save_chance(8, 1, 4, normal)),
		"내성 성공률은 가감만큼 이동")
	_check(is_equal_approx(CombatChecks.hit_chance(6, 0, 3, normal, -10), CombatChecks.hit_chance(6, 0, 3, normal, -99)),
		"굴림값 하한 1이라 아주 낮은 음수 가감은 같은 확률")
	_check(CombatChecks.damage_roll(6, ScriptedDice.new([4], [6]), 2) == 6
		and CombatChecks.damage_roll(6, ScriptedDice.new([2], [6]), -9) == 1, "피해 굴림값도 가감을 더하고 최소 1")
	_check(CombatChecks.save_dc(12, 3, 2, 1) == 16 and CombatChecks.save_dc(4, 0, 0, -9) == 1,
		"DC는 표준값에 가감을 먼저 더해 최소 1을 지킨 뒤 가산을 더함")


func _test_ability_modifier_units() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO)
	warrior.armor = {"kind": "armor", "stats": {"defense_bonus": 3, "agility_modifier": -1, "max_movement": -1}}
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": 2, "finesse_modifier": -1}}
	_check(warrior.get_ability_modifier(CombatUnit.Ability.STRENGTH) == 2
		and warrior.get_ability_modifier(CombatUnit.Ability.AGILITY) == -1
		and warrior.get_ability_modifier(CombatUnit.Ability.WILL) == 0, "장비의 능력치 가감을 합침")
	_check(warrior.get_armor_class() == CombatChecks.standard_value(8) - 1 + 3, "AC에 민첩 가감과 방어 가산")
	_check(warrior.get_movement() == 2, "최대 이동 가감 −1: 전사 3 → 2")
	warrior.armor["stats"]["max_movement"] = -9
	warrior.armor["stats"]["agility_modifier"] = -20
	_check(warrior.get_movement() == 1, "최대 이동은 최소 1칸")
	_check(warrior.get_armor_class() == 1 + 3, "민첩 가감을 더한 표준값은 최소 1, 그 뒤 방어 가산")
	warrior.initiative_roll = 3
	_check(warrior.get_initiative() == 1, "이니셔티브는 민첩 굴림값이라 가감 뒤 최소 1")
	warrior.armor["stats"]["agility_modifier"] = 4
	_check(warrior.get_initiative() == 7, "이니셔티브에 민첩 가감")
	warrior.armor = {}
	warrior.weapon = {}
	_check(warrior.get_ability_modifier(CombatUnit.Ability.STRENGTH) == 0 and warrior.get_movement() == 3,
		"장비 없으면 가감 0")
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i.ONE)
	_check(robot.get_ability_modifier(CombatUnit.Ability.STRENGTH) == 0, "몬스터는 장비가 없어 가감 0")
	_check(CombatActionRules.save_dc(warrior, "spin") == CombatChecks.save_dc(20, 0, CombatActionRules.DC_BONUSES.get("spin", 0)),
		"가감 없는 DC는 그대로")
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": 2, "attack_bonus": 1}}
	_check(CombatActionRules.damage_value(warrior, "attack") == "힘 d20+2", "호버 피해 수치에 가감: " + CombatActionRules.damage_value(warrior, "attack"))
	_check("힘 d20+2 +1" in CombatActionRules.details(warrior, "attack"), "호버 판정 줄에 가감과 가산을 더해 표기: " + CombatActionRules.details(warrior, "attack"))
	_check(CombatUnit.ability_text(warrior, CombatUnit.Ability.STRENGTH) == "힘 d20+2"
		and CombatUnit.ability_text(warrior, CombatUnit.Ability.AGILITY) == "민첩 d8"
		and CombatUnit.ability_text(_unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO), CombatUnit.Ability.STRENGTH) == "힘 d20",
		"유닛 패널의 능력치 표기는 가감이 0이 아닐 때만 +n")
	var described: String = CombatLoot.new().describe({"id": "trial_weapon", "stats": {"strength_modifier": 2, "agility_modifier": -1, "max_movement": -1}})
	_check(described == "철검 · 힘 +2 · 민첩 -1 · 최대 이동 -1", "설명은 수치에서 자동 생성: " + described)


func _test_ability_modifier_attack() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [warrior, robot]
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	ScriptedDice.arrange_turns(turns, units, [warrior, robot])
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": 3}}
	robot.is_stunned = true
	actions.dice = ScriptedDice.new([3, 9, 5], ScriptedDice.attack_sides(warrior, 2) + ScriptedDice.damage_sides(warrior))
	var before: int = robot.hit_points
	_check(await actions.attack(warrior, robot) and actions.last_attack.total == 16
		and actions.last_damage_rolls == [12] and actions.last_damage == 12 + warrior.get_damage_bonus()
		and robot.hit_points == before - 12 - warrior.get_damage_bonus(),
		"실제 공격: 명중 굴림값 13+3, 피해 굴림값 9+3")


## 파티 주사위 레벨(#477): 레벨과 장비의 능력치 가감을 합한다. 장비 없는 아군의 최대 HP는 (건강 면 수 ÷ 2) × (레벨 + 1) + 5다.
func _test_party_level_units() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO)
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(1, 0))
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i(2, 0))
	var robot_armor: int = robot.get_armor_class()
	var robot_hit_points: int = robot.get_max_hit_points()
	_check(warrior.get_max_hit_points() == 11 and archer.get_max_hit_points() == 9, "레벨 0 최대 HP는 전사 11, 궁수 9")
	for unit: CombatUnit in [warrior, archer, robot]:
		unit.dice_level = 2
	_check(warrior.get_max_hit_points() == 23 and archer.get_max_hit_points() == 17, "레벨 2 최대 HP는 전사 23, 궁수 17")
	warrior.dice_level = 1
	archer.dice_level = 1
	_check(warrior.get_max_hit_points() == 17 and archer.get_max_hit_points() == 13, "레벨 1 최대 HP는 전사 17, 궁수 13")
	for ability: int in range(6):
		_check(warrior.get_ability_modifier(ability) == 1, "레벨 1은 6개 능력치 모두 굴림값에 +1")
	_check(warrior.get_armor_class() == 7, "장비 없는 전사 AC = 민첩 표준값 6 + 레벨 1")
	_check(CombatActionRules.save_dc(warrior, "spin") == 16, "장비 없는 전사 회전회오리 DC = 힘 표준값 15 + 레벨 1")
	warrior.initiative_roll = 5
	_check(warrior.get_initiative() == 6, "장비 없는 전사 이니셔티브 = 눈 5 + 레벨 1")
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": 2}}
	_check(warrior.get_ability_modifier(CombatUnit.Ability.STRENGTH) == 3, "장비 가감과 레벨을 별개로 더함")
	_check(CombatUnit.ability_text(warrior, CombatUnit.Ability.STRENGTH) == "힘 d20+2 +1"
		and CombatUnit.ability_text(warrior, CombatUnit.Ability.AGILITY) == "민첩 d8 +1"
		and CombatUnit.ability_text(archer, CombatUnit.Ability.FINESSE) == "솜씨 d20 +1",
		"패널 표기는 기본 주사위 옆에 레벨: " + CombatUnit.ability_text(warrior, CombatUnit.Ability.STRENGTH))
	warrior.armor = {"kind": "armor", "stats": {"agility_modifier": -2, "defense_bonus": 3}}
	_check(warrior.get_armor_class() == 8, "전사 AC = 민첩 표준값 6 + 레벨 1 − 민첩 가감 2 + 방어 가산 3")
	_check(CombatActionRules.save_dc(warrior, "shove") == 18, "밀치기 DC = 힘 표준값 15 + 레벨 1 + 힘 가감 2")
	_check(robot.dice_level == 2 and robot.get_armor_class() == robot_armor and robot.get_max_hit_points() == robot_hit_points,
		"몬스터 AC와 최대 HP는 정의 값 그대로")
	CombatUnitDefinitions.SCRAP_ROBOT_1000.erase("armor_class")
	_check(robot.get_armor_class() == 6, "정의에 AC가 없는 몬스터의 AC = 민첩 d4 표준값 2 + 레벨 2 + 방어 가산 2")
	MonsterBaseline.apply()
	# 최대 HP가 늘면 잃은 HP는 그대로라 현재 HP도 같은 만큼 는다. 쓰러진 유닛은 0 그대로다.
	var hurt: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(3, 0))
	hurt.hit_points = 5
	var downed: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 0))
	downed.hit_points = 0
	hurt.dice_level = 1
	downed.dice_level = 1
	_check(hurt.hit_points == 11 and downed.hit_points == 0, "레벨업: 잃은 HP 6 유지(5 → 11), 쓰러진 유닛은 0")


func _test_party_level_attack() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [warrior, robot]
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	ScriptedDice.arrange_turns(turns, units, [warrior, robot])
	warrior.dice_level = 2
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": 1, "attack_bonus": 2, "damage_bonus": 1}}
	robot.is_stunned = true
	actions.dice = ScriptedDice.new([3, 9, 5], ScriptedDice.attack_sides(warrior, 2) + ScriptedDice.damage_sides(warrior))
	var before: int = robot.hit_points
	_check(await actions.attack(warrior, robot) and actions.last_attack.selected_roll == 13 and actions.last_attack.total == 18
		and actions.last_damage_rolls == [12] and robot.hit_points == before - 13,
		"레벨 2와 힘 가감 +1을 각각 한 번 반영: 공격 굴림 13+3+명중 가산 2, 피해 9+3+피해 보정 1")
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var failure: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 5, normal, ScriptedDice.new([1], [20]), 2)
	var success: CombatChecks.RollResult = CombatChecks.hit_roll(20, 0, 99, normal, ScriptedDice.new([18], [20]), 2, 3)
	_check(not failure.success and failure.face == CombatChecks.Face.ABSOLUTE_FAILURE and failure.total == 8
		and success.success and success.face == CombatChecks.Face.ABSOLUTE_SUCCESS and success.total == 26,
		"절대실패는 레벨과 무관하게 실패, 절대성공은 성공, 숫자로는 가장 높은 숫자 24와 가장 낮은 숫자 6에 레벨")


func _test_battle_rolls() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(3, 4))
	var barbarian: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4))
	# d20의 일반면은 6부터라, AC와 같은 눈으로 명중하는 경계를 보려고 AC를 8로 둔다.
	CombatUnitDefinitions.NOVICE_BARBARIAN["armor_class"] = 8
	var units: Array[CombatUnit] = [warrior, archer, barbarian]
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	ScriptedDice.arrange_turns(turns, units, [warrior, archer, barbarian])
	var logs: Array[String] = []
	var observe: Callable = func(message: String) -> void: logs.append(message)
	actions.logged.connect(observe)
	var strength: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
	actions.dice = ScriptedDice.new([4, 2], ScriptedDice.attack_sides(warrior) + ScriptedDice.damage_sides(warrior))
	var before: int = barbarian.hit_points
	_check(barbarian.get_armor_class() == 8 and warrior.get_ability_sides(strength) == 20, "풋내기 야만인 AC 8, 전사 힘 d20")
	_check(await actions.attack(warrior, barbarian) and barbarian.hit_points == before - 6 - warrior.get_damage_bonus()
		and actions.last_attack.rolls == [8] and actions.last_attack.total == 8
		and actions.last_damage_rolls == [6], "전사 힘 8이 야만인 AC 8과 같으면 명중, 야만인은 굴리지 않음")
	_check(logs.any(func(message: String) -> bool: return "명중 · 힘 d20 8 + 0 = 8 (필요 AC 8)" in message),
		"로그에 전사의 힘 d20 굴림 하나와 AC " + str(logs))
	barbarian.cell = Vector2i(3, 7)
	barbarian.hit_points = barbarian.get_max_hit_points()
	turns.select_unit(archer)
	actions.dice = ScriptedDice.new([4, 1], ScriptedDice.attack_sides(archer) + ScriptedDice.damage_sides(archer))
	_check(archer.get_attack_ability() == CombatUnit.Ability.FINESSE, "아군 궁수는 솜씨로 공격")
	_check(await actions.attack(archer, barbarian)
		and actions.last_attack.rolls == [8] and actions.last_damage == 6 + archer.get_damage_bonus(),
		"궁수 기본 공격은 솜씨 8이 AC 8과 같으면 명중")
	barbarian.cell = Vector2i(5, 4)
	ScriptedDice.arrange_turns(turns, units, [barbarian, warrior, archer])
	actions.dice = ScriptedDice.new([7, 2], ScriptedDice.attack_sides(barbarian) + ScriptedDice.damage_sides(barbarian))
	before = warrior.hit_points
	_check(await actions.attack(barbarian, warrior) and warrior.hit_points == before - 4 - barbarian.get_damage_bonus()
		and actions.last_attack.total == 12 and actions.last_damage_rolls == [4] and actions.grid.armor_class(warrior) == 7,
		"야만인 힘9+3이 궁수 옆 전사(팔랑크스 AC7)에 명중하면 반응 없이 피해 굴림")
	before = warrior.hit_points
	_check(actions.apply_status(barbarian, warrior, "poison") and warrior.status_effects[0].dc == 4, "DC 4 독 부여")
	# d12의 일반면은 5부터라 건강 가감 -1로 DC 4와 같은 합계를 만든다.
	warrior.armor = {"kind": "armor", "stats": {"health_modifier": -1}}
	actions.dice = ScriptedDice.new([2], [warrior.get_ability_sides(CombatUnit.Ability.HEALTH)])
	turns.end_turn()
	warrior.armor = {}
	_check(warrior.get_status_count("poison") == 0 and warrior.hit_points == before,
		"턴 시작 건강 d12의 5 - 1이 독 DC 4와 같으면 제거하고 독 피해 없음")
	_check(logs.any(func(message: String) -> bool:
			return message == "아군 전사 독 제거 건강 내성굴림: 성공 · 건강 d12 5 - 1 = 4 (필요 DC 4)"),
		"독 제거 로그에 건강 내성 굴림과 DC " + str(logs))
	actions.logged.disconnect(observe)
	logs.clear()
	var boss: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_3000, false, Vector2i(4, 4))
	warrior.cell = Vector2i(4, 3)
	archer.cell = Vector2i(4, 5)
	units = [boss, warrior, archer]
	actions.initialize(units, turns)
	actions.logged.connect(observe)
	ScriptedDice.arrange_turns(turns, units, [boss, warrior, archer])
	warrior.hit_points = warrior.get_max_hit_points()
	# 회전회오리에는 반응을 묻지 않는다. 물으면 준비한 답을 쓴다.
	actions.replay_answers = [true]
	warrior.reaction_left = 1
	_check(CombatActionRules.save_dc(boss, "spin") == 13, "고철로봇-3000 회전회오리 DC = 힘 d12 표준값 10 + 공격 가산 3")
	# 소비 순서: 전사 민첩 내성·피해 → 궁수 민첩 내성·피해(#528). 시전자는 굴리지 않는다.
	archer.dice_level = 1
	archer.armor = {"kind": "armor", "stats": {"agility_modifier": 2}}
	actions.dice = ScriptedDice.new([8, 3, 7, 2], [8, 12, 12, 12])
	var warrior_before: int = warrior.hit_points
	var archer_before: int = archer.hit_points
	_check(await actions.spin(boss) and warrior.hit_points == warrior_before - 8
		and archer.hit_points == archer_before - 3 and actions.last_save.total == 13,
		"회전회오리는 대상마다 민첩 내성: 전사 9는 실패해 피해 6+2, 궁수 눈 10 + 레벨 1 + 민첩 가감 2 = DC 13이면 피해 7의 절반 3")
	_check(actions.replay_answers == [true] and warrior.reaction_left == 1, "내성굴림 피해에는 반응을 묻지 않음")
	actions.replay_answers.clear()
	for expected: String in ["고철로봇-3000 회전회오리: 대상 2명 · DC 13",
			"아군 전사 민첩 내성굴림: 실패 · 민첩 d8 9 + 0 = 9 (필요 DC 13)",
			"아군 전사에게 피해 8 (힘 d12 6 + 2) · 남은 HP %d" % warrior.hit_points,
			"아군 궁수 민첩 내성굴림: 성공 · 민첩 d12 10 + 3 = 13 (필요 DC 13)",
			"아군 궁수에게 피해 3 (내성 성공으로 절반 · 힘 d12 5 + 2) · 남은 HP %d" % archer.hit_points]:
		_check(expected in logs, "회전회오리 로그에 대상마다 내성 굴림과 DC: %s %s" % [expected, logs])
	_check(not logs.any(func(message: String) -> bool: return "공통 공격" in message),
		"개정 전 공통 공격 로그가 남지 않음")
	actions.logged.disconnect(observe)
	MonsterBaseline.apply()
	# 신호가 actions와 turns를 함께 붙잡지 않게 연결을 해제한다.
	turns.turn_started.disconnect(actions.status_clock.on_turn_started)



## 4-9: 명중하면 피해 능력치 주사위를 새로 굴린다. 유리/불리는 피해에 적용하지 않는다.
func _test_damage_rolls() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	# 궁수 사거리 6(#528, #616) 안에 둔다.
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(5, 8))
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_1000, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [warrior, archer, robot]
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	ScriptedDice.arrange_turns(turns, units, [warrior, archer, robot])
	var logs: Array[String] = []
	var observe: Callable = func(message: String) -> void: logs.append(message)
	actions.logged.connect(observe)
	robot.is_stunned = true
	# 기절 대상은 명중굴림만 유리(두 번)이고 피해는 힘 d20 한 번이다. 절대성공면이 셋이면 18째 면은 24로 센다.
	warrior.absolute_faces[CombatUnit.Ability.STRENGTH] = 3
	actions.dice = ScriptedDice.new([3, 9, 18], ScriptedDice.attack_sides(warrior, 2) + ScriptedDice.damage_sides(warrior))
	var before: int = robot.hit_points
	_check(await actions.attack(warrior, robot) and actions.last_attack.rolls == [7, 13]
		and actions.last_attack.selected_roll == 13 and actions.last_damage_rolls == [24]
		and actions.last_damage == 24 + warrior.get_damage_bonus()
		and robot.hit_points == before - 24 - warrior.get_damage_bonus(),
		"유리 명중굴림 뒤 피해는 힘 d20을 한 번 새로 굴리고 절대성공면은 가장 높은 숫자")
	_check(logs.any(func(message: String) -> bool:
			return message == "고철로봇-1000에게 피해 24 (힘 d20 24 + 0) · 남은 HP %d" % robot.hit_points),
		"피해 로그에 능력치 주사위·굴림·피해 보정 " + str(logs))
	robot.is_stunned = false
	turns.select_unit(archer)
	actions.dice = ScriptedDice.new([15, 1], ScriptedDice.attack_sides(archer) + ScriptedDice.damage_sides(archer))
	before = robot.hit_points
	_check(await actions.attack(archer, robot) and actions.last_damage_rolls == [6]
		and robot.hit_points == before - 6 - archer.get_damage_bonus(),
		"피해 굴림의 절대실패면은 가장 낮은 숫자 6")
	ScriptedDice.arrange_turns(turns, units, [archer, warrior, robot])
	# 동작이 지정한 피해 능력치는 명중 능력치와 따로 굴린다. 기본 공격에 잠시 힘을 지정해 확인한다.
	CombatActionRules.DAMAGE_ABILITIES["attack"] = CombatUnit.Ability.STRENGTH
	actions.dice = ScriptedDice.new([15, 6], ScriptedDice.attack_sides(archer)
		+ ScriptedDice.damage_sides(archer, "attack"))
	before = robot.hit_points
	_check(ScriptedDice.damage_sides(archer, "attack") == [6] and await actions.attack(archer, robot)
		and actions.last_damage_rolls == [6] and robot.hit_points == before - 6 - archer.get_damage_bonus(),
		"스킬이 지정한 피해 능력치(힘 d6)로 피해를 굴림")
	_check(logs.any(func(message: String) -> bool:
			return message == "고철로봇-1000에게 피해 6 (힘 d6 6 + 0) · 남은 HP %d" % robot.hit_points),
		"지정한 피해 능력치가 로그에 보임 " + str(logs))
	CombatActionRules.DAMAGE_ABILITIES.erase("attack")
	actions.logged.disconnect(observe)
	turns.turn_started.disconnect(actions.status_clock.on_turn_started)

## 4-4: 광역은 대상마다 내성굴림 하나. 공통 공격 굴림과 #341의 혼합 유리 합성은 없다.
func _test_spin_saves() -> void:
	for reversed: bool in [false, true]:
		for stunned: int in [0, 1, 3]:
			var boss: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_3000, false, Vector2i(4, 4))
			var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 3))
			var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 5))
			var units: Array[CombatUnit] = [boss, warrior, archer]
			if reversed:
				units = [boss, archer, warrior]
			var turns: CombatTurns = CombatTurns.new()
			var actions: CombatActions = CombatActions.new()
			actions.initialize(units, turns)
			ScriptedDice.arrange_turns(turns, units, [boss])
			# 기절은 명중굴림의 유리 요인이다. 내성굴림을 굴리는 대상에게는 요인이 아니다 (4-7).
			warrior.is_stunned = (stunned & 1) != 0
			archer.is_stunned = (stunned & 2) != 0
			var defenders: Array[CombatUnit] = [warrior, archer]
			if reversed:
				defenders.reverse()
			var values: Array[int] = []
			var sides: Array[int] = []
			# 소비 순서: 대상마다 민첩 내성(한 번) → 피해. 절대실패면은 실패, 피해 5+2 = 7.
			for defender: CombatUnit in defenders:
				values.append_array([1, 1])
				sides.append_array([defender.get_ability_sides(CombatUnit.Ability.AGILITY),
					ScriptedDice.damage_sides(boss, "spin")[0]])
			actions.dice = ScriptedDice.new(values, sides)
			var saves: Array[Dictionary] = []
			var observe: Callable = func(message: String) -> void:
				if " 민첩 내성굴림: " in message:
					saves.append({"rolls": actions.last_save.rolls.duplicate(), "mode": actions.last_save.mode,
						"face": actions.last_save.face})
			actions.logged.connect(observe)
			_check(actions.can_use(boss, "spin") and (actions.dice as ScriptedDice).unused() == values,
				"기절한 대상이 섞여도 사용 가능하고 사용 가능 확인은 난수를 쓰지 않음")
			_check(await actions.spin(boss), "대상별 내성 광역 실행")
			# 절대실패면은 숫자로 전사 민첩 d8의 3, 궁수 민첩 d12의 5다.
			var failed: Array = [3, 5].map(func(lowest: int) -> Dictionary:
				return {"rolls": [lowest], "mode": CombatChecks.RollMode.NORMAL, "face": CombatChecks.Face.ABSOLUTE_FAILURE})
			if reversed:
				failed.reverse()
			_check(saves == failed,
				"정순·역순, 기절 조합과 무관하게 대상마다 일반 내성 한 번")
			_check(warrior.hit_points == warrior.get_max_hit_points() - 7
				and archer.hit_points == archer.get_max_hit_points() - 7,
				"내성에 실패한 대상마다 피해를 따로 굴림")
			_check(boss.action_left == 0 and boss.bonus_action_left == 1 and boss.reaction_left == 1
				and boss.movement_left == 6 and not actions.busy and actions.pending_reactor == null,
				"광역은 행동 하나만 쓰고 반응·이동·연출 잠금을 해제")
			_check((actions.dice as ScriptedDice).unused().is_empty(), "준비한 대상별 내성·피해를 정확히 소비")
			actions.logged.disconnect(observe)
			turns.turn_started.disconnect(actions.status_clock.on_turn_started)
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_3000, false, Vector2i(4, 4))
	_check(CombatActionRules.save_dc(robot, "spin") == 13
		and CombatActionRules.damage_ability(robot, "spin") == CombatUnit.Ability.STRENGTH,
		"회전회오리의 DC와 피해는 시전 능력치(힘)를 씀")
	CombatActionRules.DC_BONUSES["spin"] = 2
	_check(CombatActionRules.save_dc(robot, "spin") == 15, "스킬의 DC 보정을 더함")
	CombatActionRules.DC_BONUSES.erase("spin")


## 회전회오리 호버: 판정과 현재 반대편 대상마다의 내성 성공률을 보인다.
func _test_spin_preview() -> void:
	var boss: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_3000, false, Vector2i(4, 4))
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 3))
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(9, 9))
	var fallen: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(9, 8))
	fallen.hit_points = 0
	var other: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 5))
	var units: Array[CombatUnit] = [boss, warrior, archer, fallen, other]
	_check(CombatActionRules.details(boss, "spin", units) == "\n".join([
			"사거리: 주변 1칸", "피해: 힘 d12+2", "내성: 대상의 민첩 DC 13, 성공하면 피해 절반",
			"내성 성공률: 아군 전사 0.0% · 아군 궁수 25.0%"]),
		"회전회오리 호버의 DC와 장비 없는 전사(민첩 d8) 0%, 궁수(민첩 d12) 25% " + CombatActionRules.details(boss, "spin", units))
	_check(not CombatActionRules.details(boss, "spin").contains("내성 성공률"), "대상 목록이 없으면 성공률 줄 생략")


## 밀치기·만능팔은 대상의 힘 내성굴림이다. 기절한 대상과 아군은 판정 없이 밀린다 (8장).
func _test_shove_pull_preview() -> void:
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_2000, false, Vector2i(4, 4))
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 6))
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 7))
	var barbarian: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 7))
	_check(CombatActionRules.details(robot, "pull") == "\n".join([
			"사거리: 2~3칸", "내성: 대상의 힘 DC 13, 성공하면 저항"]),
		"만능팔 호버는 DC 13(힘 d12 표준값 10 + 공격 가산 3) " + CombatActionRules.details(robot, "pull"))
	_check(is_equal_approx(CombatActionRules.save_chance(robot, warrior, "pull"), 0.6)
		and CombatActionRules.save_chance(robot, archer, "pull") == 0.0,
		"만능팔 내성 성공률: 전사 힘 d20 60%, 궁수 힘 d6 0%")
	_check(CombatActionRules.save_dc(warrior, "shove") == 15 and CombatActionRules.save_dc(archer, "shove") == 4,
		"밀치기 DC = 시전자 힘 표준값 + 공격 가산: 전사 15, 궁수 4")
	_check(CombatActionRules.save_chance(warrior, barbarian, "shove") == 0.0
		and is_equal_approx(CombatActionRules.save_chance(archer, barbarian, "shove"), 0.9),
		"야만인 힘 d10의 밀치기 내성: 전사 DC 15에 0%, 궁수 DC 4에 90%")
	_check(CombatActionRules.shove_saves(archer, barbarian) and not CombatActionRules.shove_saves(archer, warrior),
		"적에게는 내성굴림, 아군은 판정 없이 밀림")
	barbarian.is_stunned = true
	_check(not CombatActionRules.shove_saves(archer, barbarian), "기절한 대상은 내성 없이 밀림")


func _test_strength_validation() -> void:
	var source: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 4))
	var target: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 5))
	var units: Array[CombatUnit] = [source, target]
	target.status_effects.append(CombatUnit.StatusEffect.new("burn", source, 2, 0))
	var saved: Dictionary = target.save_state(units)
	_check(CombatUnit.is_valid_state(saved, 2, Vector2i(10, 10)), "화상 DC 0 저장 허용")
	saved.statuses[0][3] = 5
	_check(not CombatUnit.is_valid_state(saved, 2, Vector2i(10, 10)), "복원 때 사라질 잘못된 화상 DC 거부")
	var actions: CombatActions = CombatActions.new()
	var turns: CombatTurns = CombatTurns.new()
	actions.initialize(units, turns)
	actions.create_ground(source, Vector2i(5, 4), "burn")
	saved = actions.save_state()
	_check(CombatActions.is_valid_state(saved, 2, Vector2i(10, 10)), "불 장판 DC 0 저장 허용")
	saved.grounds[0][5] = 5
	_check(not CombatActions.is_valid_state(saved, 2, Vector2i(10, 10)), "불 장판의 잘못된 DC 거부")
	turns.turn_started.disconnect(actions.status_clock.on_turn_started)


func _test_preview_conditions() -> void:
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 4))
	var target: CombatUnit = _unit(CombatUnit.Kind.ARCHER, false, Vector2i(7, 4))
	var nearby: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 5))
	var units: Array[CombatUnit] = [archer, target, nearby]
	var grid: CombatGrid = CombatGrid.new()
	grid.units = units
	var preview: CombatChecks.AttackPreview = grid.attack_preview(archer, target)
	_check(preview.in_range and preview.mode == CombatChecks.RollMode.DISADVANTAGE
		and is_equal_approx(preview.chance, 0.9025) and "주변 적" in preview.reasons, "주변의 적은 원거리 불리 (95% → 90.25%)")
	nearby.cell = Vector2i(5, 5)
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE and "주변 적" in preview.reasons, "대각선에 선 주변 적도 원거리 불리")
	nearby.cell = Vector2i(5, 6)
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL, "체비쇼프 거리 2인 적은 불리를 주지 않음")
	# 모서리 규칙: 두 옆 칸 중 하나만 막히면 주변이고, 벽과 물체로 둘 다 막히면 주변이 아니다.
	nearby.cell = Vector2i(3, 5)
	grid.blocked_cells = [Vector2i(3, 4)]
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE, "옆 칸 하나만 막힌 대각선 적은 원거리 불리")
	grid.props = [CombatGrid.Prop.new(Vector2i(4, 5), "crate")]
	preview = grid.attack_preview(archer, target)
	_check(preview.in_range and preview.mode == CombatChecks.RollMode.NORMAL, "벽 모서리에 막힌 대각선 적은 불리를 주지 않음")
	grid.blocked_cells = []
	grid.props = []
	nearby.cell = Vector2i(4, 5)
	nearby.is_stunned = true
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL, "기절한 주변 적은 불리를 주지 않음")
	nearby.is_stunned = false
	nearby.hit_points = 0
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL, "전투 불능인 주변 적도 제외")
	nearby.hit_points = 12
	nearby.is_ally = true
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL, "주변의 아군은 불리 아님")
	target.is_stunned = true
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.ADVANTAGE and is_equal_approx(preview.chance, 0.9975), "기절 대상은 유리 (95% → 99.75%)")
	nearby.is_ally = false
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL and is_equal_approx(preview.chance, 0.95)
		and preview.reasons.size() == 2, "솜씨 d20 대 풋내기 궁수 AC6은 95%, 기절 대상과 주변 적 하나씩이면 상쇄")
	archer.is_stunned = true
	preview = grid.attack_preview(archer, target)
	_check(preview.chance == 0.0 and not preview.blocked_reason.is_empty(), "기절한 공격자는 공격 불가")
	archer.is_stunned = false
	target.is_stunned = false
	nearby.cell = Vector2i(0, 0)
	target.cell = Vector2i(4, 8)
	preview = grid.attack_preview(archer, target)
	_check(preview.in_range, "아군 궁수 사거리 4 경계 포함")
	target.cell = Vector2i(4, 9)
	preview = grid.attack_preview(archer, target)
	_check(not preview.in_range and preview.chance == 0.0, "아군 궁수 사거리 밖(5칸)이면 0%")
	archer.kind = CombatUnit.Kind.WARRIOR
	target.cell = Vector2i(4, 5)
	preview = grid.attack_preview(archer, target)
	_check(preview.in_range and preview.mode == CombatChecks.RollMode.NORMAL, "근접은 주변 1칸 가능, 옆 적 때문에 불리 없음")
	target.cell = Vector2i(5, 5)
	_check(grid.attack_preview(archer, target).in_range, "근접은 대각선 1칸도 공격 가능")
	grid.blocked_cells = [Vector2i(5, 4), Vector2i(4, 5)]
	preview = grid.attack_preview(archer, target)
	_check(not preview.in_range and preview.range_reason == "벽 모서리가 막힘", "벽 모서리에 막힌 대각선은 근접 공격 불가, 이유 안내")
	grid.blocked_cells = []
	target.cell = Vector2i(6, 5)
	_check(not grid.attack_preview(archer, target).in_range, "근접은 체비쇼프 거리 2 공격 불가")
	target.cell = archer.cell
	_check(not grid.attack_preview(archer, target).in_range, "같은 칸은 공격 사거리가 아님")
	target.is_ally = true
	_check(not grid.attack_preview(archer, target).valid_target, "아군 공격 대상 거부")
	target.is_ally = false
	target.hit_points = 0
	_check(not grid.attack_preview(archer, target).valid_target, "전투 불능 대상 거부")
	_check(archer.get_ability_sides(CombatUnit.Ability.WILL) == 8, "전사 의지 d8")
	_check(target.get_ability_sides(CombatUnit.Ability.WILL) == 4, "풋내기 궁수 의지 d4")


## 환경요소 6장: 물 칸에 선 공격자의 명중굴림에 불리 요인 1개. 물 위의 대상을 겨누는 쪽은 받지 않는다.
func _test_water_preview() -> void:
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 4))
	var target: CombatUnit = _unit(CombatUnit.Kind.ARCHER, false, Vector2i(7, 4))
	var units: Array[CombatUnit] = [archer, target]
	var grid: CombatGrid = CombatGrid.new()
	grid.units = units
	grid.water_cells = [Vector2i(4, 4)]
	var preview: CombatChecks.AttackPreview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE and is_equal_approx(preview.chance, 0.9025)
		and "물 위: 불리" in preview.reasons, "물 위 아군 궁수의 원거리 공격은 불리 (95% → 90.25%) " + str(preview.reasons))
	grid.water_cells = [Vector2i(7, 4)]
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL and preview.reasons.is_empty(), "물 위의 대상을 겨누는 쪽은 불리 아님")
	grid.water_cells = [Vector2i(4, 4)]
	grid.heights = {Vector2i(4, 4): 2}
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL and preview.reasons.size() == 2,
		"고지대 유리와 물 위 불리가 겹치면 일반 " + str(preview.reasons))
	grid.heights = {}
	target.cell = Vector2i(5, 4)
	preview = grid.attack_preview(archer, target, "bow_bash")
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE and preview.reasons == PackedStringArray(["물 위: 불리"]),
		"근접 동작(활 후려치기)도 물 위면 불리 " + str(preview.reasons))
	grid.water_cells = [Vector2i(5, 4)]
	preview = grid.attack_preview(target, archer)
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE and "물 위: 불리" in preview.reasons,
		"물 위의 적도 같은 불리 " + str(preview.reasons))


## 명중률 표의 `내 굴림`과 무조건 빗나가거나 맞는 면. 플레이어가 이 수로 셈한 맞는 면의 수가 표의 확률과 같아야 한다.
func _test_preview_roll_range() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO)
	warrior.dice_level = 1
	warrior.battle_cry_bonus = 2
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": 2, "attack_bonus": 1}}
	var preview: CombatChecks.AttackPreview = CombatChecks.AttackPreview.new()
	var fill: Callable = func(armor_class: int) -> String:
		preview.armor_class = armor_class
		CombatGrid.new().fill_chances(preview, warrior, CombatUnit.Ability.STRENGTH)
		return "%d~%d %d/%d" % [preview.lowest_roll, preview.highest_roll, roundi(preview.base_chance * preview.sides), preview.sides]
	# d20의 눈 6~24에 레벨 1 + 힘 가감 2 + 명중 가산 1 + 전투의 함성 2.
	_check(fill.call(15) == "12~30 16/20" and is_equal_approx(preview.base_chance, 0.8), "굴림의 범위에 레벨·장비·명중 가산을 모두 더함: " + fill.call(15))
	_check(fill.call(1) == "12~30 19/20", "절대실패면은 AC가 낮아도 맞는 면이 아님: " + fill.call(1))
	_check(fill.call(31) == "12~30 0/20" and is_zero_approx(preview.chance), "AC를 넘길 수 없으면 맞는 면이 없음: " + fill.call(31))
	warrior.absolute_faces = {CombatUnit.Ability.STRENGTH: 2}
	_check(fill.call(31) == "12~30 2/20", "절대성공면은 AC를 못 넘어도 맞는 면: " + fill.call(31))
	warrior.absolute_faces = {}
	warrior.dice_level = 0
	warrior.battle_cry_bonus = 0
	warrior.weapon = {"kind": "weapon", "stats": {"strength_modifier": -9}}
	_check(fill.call(10) == "1~15 6/20", "가감을 더한 눈은 최소 1: " + fill.call(10))


## 산만함(효시, 능력치 기획서 4-7): 걸린 유닛이 하는 명중굴림에 불리 요인 1개. 공격 받는 쪽의 산만함은 공격자의 요인이 아니다.
func _test_distracted_preview() -> void:
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 4))
	var target: CombatUnit = _unit(CombatUnit.Kind.ARCHER, false, Vector2i(7, 4))
	var grid: CombatGrid = CombatGrid.new()
	grid.units = [archer, target] as Array[CombatUnit]
	archer.distracted_turns = 2
	archer.distracted_source = target
	var preview: CombatChecks.AttackPreview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE and is_equal_approx(preview.chance, 0.9025)
		and preview.reasons == PackedStringArray(["산만함"]) and preview.factors.disadvantages == PackedStringArray(["산만함"]),
		"산만함 공격자는 불리 (95% → 90.25%)와 이유 `산만함` " + str(preview.reasons))
	target.cell = Vector2i(5, 4)
	preview = grid.attack_preview(archer, target, "bow_bash")
	_check(preview.mode == CombatChecks.RollMode.DISADVANTAGE and "산만함" in preview.reasons, "근접 동작도 산만함이면 불리")
	target.cell = Vector2i(7, 4)
	grid.heights = {Vector2i(4, 4): 2}
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL and preview.factors.advantages == PackedStringArray(["고지대"])
		and preview.factors.disadvantages == PackedStringArray(["산만함"]), "고지대 유리와 산만함 불리는 상쇄되어 일반")
	grid.heights = {}
	archer.distracted_turns = 0
	archer.distracted_source = null
	target.distracted_turns = 2
	target.distracted_source = archer
	preview = grid.attack_preview(archer, target)
	_check(preview.mode == CombatChecks.RollMode.NORMAL and preview.reasons.is_empty() and preview.factors.disadvantages.is_empty(),
		"대상이 산만함인 것은 공격자의 요인이 아님")
	archer.is_stunned = false
	var barbarian: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 5))
	grid.units = [archer, target, barbarian] as Array[CombatUnit]
	preview = grid.attack_preview(archer, target)
	_check(preview.reasons == PackedStringArray(["주변 적"]) and preview.factors.disadvantages == PackedStringArray(["주변 적"]),
		"기존 요인의 이유 문구는 그대로")


## 내성굴림 요인: 산만함은 모든 능력치, 넘어짐은 민첩만 (능력치 기획서 4-7, 전투 시스템 기획서 6-7).
func _test_save_factors() -> void:
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(4, 4))
	var source: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(3, 4))
	var will: CombatUnit.Ability = CombatUnit.Ability.WILL
	var agility: CombatUnit.Ability = CombatUnit.Ability.AGILITY
	_check(CombatActionRules.save_mode(unit, will) == CombatChecks.RollMode.NORMAL
		and CombatActionRules.save_factors(unit, will).disadvantages.is_empty(), "요인이 없으면 일반")
	unit.distracted_turns = 2
	unit.distracted_source = source
	for ability: CombatUnit.Ability in CombatUnit.Ability.values():
		_check(CombatActionRules.save_mode(unit, ability) == CombatChecks.RollMode.DISADVANTAGE
			and CombatActionRules.save_factors(unit, ability).disadvantages == PackedStringArray(["산만함"]),
			"산만함은 모든 내성 능력치에서 불리: " + CombatUnit.ability_name(ability))
	unit.distracted_turns = 0
	unit.distracted_source = null
	unit.fallen = true
	_check(CombatActionRules.save_factors(unit, agility).disadvantages == PackedStringArray(["넘어짐"])
		and CombatActionRules.save_factors(unit, CombatUnit.Ability.FINESSE).disadvantages.is_empty(), "넘어짐은 민첩 내성만 불리")
	unit.distracted_turns = 2
	unit.distracted_source = source
	_check(CombatActionRules.save_factors(unit, agility).disadvantages == PackedStringArray(["넘어짐", "산만함"])
		and CombatActionRules.save_mode(unit, agility) == CombatChecks.RollMode.DISADVANTAGE, "넘어짐과 산만함은 요인 둘이어도 결과는 불리 하나")
	var chance: float = CombatActionRules.save_chance(source, unit, "firework_arrow")
	_check(is_equal_approx(chance, CombatChecks.save_chance(unit.get_ability_sides(agility), unit.get_defense_bonus(),
		CombatActionRules.save_dc(source, "firework_arrow"), CombatChecks.RollMode.DISADVANTAGE, unit.get_ability_modifier(agility))),
		"내성 성공률은 불리 열거값")
	_check(CombatActionRules.save_chance_text(source, unit, "firework_arrow").ends_with("% (불리: 넘어짐, 산만함)"),
		"요인이 있는 대상의 성공률 글 뒤에 이유 괄호: " + CombatActionRules.save_chance_text(source, unit, "firework_arrow"))
	unit.fallen = false
	unit.distracted_turns = 0
	unit.distracted_source = null
	var plain: String = CombatActionRules.save_chance_text(source, unit, "firework_arrow")
	_check("(" not in plain and plain.begins_with(unit.get_display_name() + " "), "요인이 없는 대상은 괄호 없음: " + plain)


## 로그의 굴림 방식 글: 요인이 없으면 지금 문구, 한쪽만이면 `불리: 이름`, 양쪽이면 결과 · 유리 · 불리.
func _test_roll_mode_text() -> void:
	var factors: CombatChecks.RollFactors = CombatChecks.RollFactors.new()
	_check(CombatActionRules.roll_mode_text(CombatChecks.RollMode.NORMAL, factors) == "일반", "요인 없음은 일반")
	factors.add_disadvantage("주변 적")
	factors.add_disadvantage("산만함")
	factors.add_disadvantage("산만함")
	_check(factors.disadvantages == PackedStringArray(["주변 적", "산만함"]) and factors.mode() == CombatChecks.RollMode.DISADVANTAGE,
		"같은 요인은 한 번만 센다")
	_check(CombatActionRules.roll_mode_text(factors.mode(), factors) == "불리: 주변 적, 산만함", "불리만")
	var good: CombatChecks.RollFactors = CombatChecks.RollFactors.new()
	good.add_advantage("고지대")
	_check(CombatActionRules.roll_mode_text(good.mode(), good) == "유리: 고지대", "유리만")
	good.add_disadvantage("산만함")
	_check(good.mode() == CombatChecks.RollMode.NORMAL
		and CombatActionRules.roll_mode_text(good.mode(), good) == "일반 · 유리: 고지대 · 불리: 산만함", "양쪽이면 결과 방식을 앞에 둔다")
	good.add_advantage("기절한 대상")
	_check(CombatActionRules.roll_mode_text(good.mode(), good) == "유리 · 유리: 고지대, 기절한 대상 · 불리: 산만함", "유리 둘 불리 하나는 유리")


## 환경요소 6장: 실제 명중굴림(기본 공격·휩쓸기·기회 공격)의 물 위 불리, 범위 불 장판, 독·독안개, 이동 안내.
func _test_water_actions() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4))
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i(4, 7))
	var barbarian: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [warrior, archer, barbarian]
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	actions.grid.water_cells = [Vector2i(4, 4)]
	ScriptedDice.arrange_turns(turns, units, [warrior, archer, barbarian])
	actions.dice = ScriptedDice.new([9, 5, 2], ScriptedDice.attack_sides(warrior, 2) + ScriptedDice.damage_sides(warrior))
	_check(await actions.attack(warrior, barbarian) and actions.last_attack.mode == CombatChecks.RollMode.DISADVANTAGE
		and actions.last_attack.rolls == [13, 9] and actions.last_attack.selected_roll == 9,
		"물 위 전사의 기본 공격은 두 번 굴려 낮은 값")
	# 휩쓸기도 _perform_attack를 지난다. 같은 물 칸에서 행동과 대상의 HP를 다시 주고 낮은 눈을 고르는지 본다.
	warrior.action_left = 1
	barbarian.hit_points = barbarian.get_max_hit_points()
	actions.dice = ScriptedDice.new([9, 5, 4], ScriptedDice.attack_sides(warrior, 2) + ScriptedDice.damage_sides(warrior, "sweep"))
	_check(await actions.sweep(warrior, Vector2i(5, 4)) and actions.last_attack.mode == CombatChecks.RollMode.DISADVANTAGE
		and actions.last_attack.rolls == [13, 9] and actions.last_attack.selected_roll == 9,
		"물 위 전사의 휩쓸기도 두 번 굴려 낮은 값")
	# 물 위의 야만인이 물러나는 궁수에게 기회 공격한다. 절대실패 두 면이라 빗나가고, 궁수는 반격이 없다.
	warrior.cell = Vector2i(0, 0)
	archer.cell = Vector2i(4, 5)
	barbarian.cell = Vector2i(5, 5)
	actions.grid.water_cells = [Vector2i(5, 5)]
	turns.select_unit(archer)
	actions.dice = ScriptedDice.new([1, 1], ScriptedDice.attack_sides(barbarian, 2))
	_check(await actions.move_to(archer, Vector2i(3, 5)) and actions.last_attack != null
		and actions.last_attack.mode == CombatChecks.RollMode.DISADVANTAGE and actions.last_attack.rolls == [4, 4],
		"물 위 반응자의 기회 공격도 불리")
	actions.grid.water_cells = [Vector2i(7, 7), Vector2i(2, 3)]
	_check(not actions.create_ground(barbarian, Vector2i(7, 7), "burn") and actions.get_grounds().is_empty(),
		"물 칸에는 불 장판이 생기지 않음")
	_check(not actions.create_ground(barbarian, Vector2i(8, 8), "poison"), "삭제된 독 장판은 거부")
	_check(actions.create_ground(barbarian, Vector2i(8, 8), "burn"), "물이 아닌 칸의 불 장판은 그대로")
	_check(actions.water_note(Vector2i(7, 7)).contains("물: 명중굴림 불리")
		and actions.water_note(Vector2i(7, 7)).contains("화상 해제") and actions.water_note(Vector2i(8, 8)).is_empty(),
		"이동 도착 칸이 물이면 명중굴림 불리와 화상 규칙을 함께 안내: " + actions.water_note(Vector2i(7, 7)))
	# 십자 영역에 물 칸과 마른 칸이 함께 있으면 불 장판은 물 칸만 빠진다.
	var center: Vector2i = Vector2i(6, 6)
	actions.grid.water_cells = [center, Vector2i(7, 6)]
	var area: Array[Vector2i] = actions.grid.area_cells(center, 1)
	for cell: Vector2i in area:
		actions.create_ground(barbarian, cell, "burn")
	var burn_cells: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in actions.get_grounds():
		if ground.kind == "burn":
			burn_cells.append(ground.cell)
	_check(center in area and Vector2i(7, 6) in area and Vector2i(6, 5) in area
		and center not in burn_cells and Vector2i(7, 6) not in burn_cells
		and Vector2i(5, 6) in burn_cells and Vector2i(6, 5) in burn_cells and Vector2i(6, 7) in burn_cells,
		"반경 영역의 불 장판은 물 칸만 빠지고 나머지 칸에는 생긴다 " + str(burn_cells))
	turns.turn_started.disconnect(actions.status_clock.on_turn_started)
	var spider: CombatUnit = _unit(CombatUnit.Kind.FOG_SPIDER, false, Vector2i(2, 2))
	var fog_units: Array[CombatUnit] = [spider, _unit(CombatUnit.Kind.WARRIOR, true, Vector2i(9, 9))]
	var fog_turns: CombatTurns = CombatTurns.new()
	var fog_actions: CombatActions = CombatActions.new()
	fog_actions.initialize(fog_units, fog_turns)
	fog_actions.grid.water_cells = [Vector2i(2, 3)]
	ScriptedDice.arrange_turns(fog_turns, fog_units, [spider])
	fog_actions.dice = ScriptedDice.new([], []).then_seeded()
	_check(fog_actions.cast_fog(spider, Vector2i(2, 3)) and Vector2i(2, 3) in fog_actions.fog_cells(),
		"독안개 영역은 물 칸을 그대로 포함")
	fog_turns.turn_started.disconnect(fog_actions.status_clock.on_turn_started)


## 기획서 7장: 몬스터 AC와 장비 없는 전사·궁수와의 명중률을 실제 미리보기로 확인한다.
func _test_monster_hit_table() -> void:
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, true, Vector2i.ZERO)
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i.ZERO)
	_check(warrior.get_armor_class() == 6 and archer.get_armor_class() == 10, "장비 없는 전사 AC 6, 궁수 AC 10")
	for row: Array in [
		[CombatUnit.Kind.WARRIOR, 4, 95.0, 90.0, 60.0],
		[CombatUnit.Kind.ARCHER, 6, 95.0, 70.0, 30.0],
		[CombatUnit.Kind.SCRAP_ROBOT_1000, 5, 95.0, 91.7, 75.0],
		[CombatUnit.Kind.SCRAP_ROBOT_2000, 6, 95.0, 91.7, 75.0],
		[CombatUnit.Kind.SCRAP_ROBOT_3000, 7, 90.0, 91.7, 75.0],
		[CombatUnit.Kind.SPIDERLING, 5, 95.0, 25.0, 0.0],
		[CombatUnit.Kind.MOTHER_SPIDER, 5, 95.0, 87.5, 37.5],
		[CombatUnit.Kind.FOG_SPIDER, 4, 95.0, 66.7, 0.0],
	]:
		var monster: CombatUnit = _unit(row[0], false, Vector2i.ZERO)
		_check(monster.get_armor_class() == row[1], "%s AC %d" % [monster.get_display_name(), row[1]])
		for pair: Array in [[warrior, monster, row[2]], [archer, monster, row[2]],
				[monster, warrior, row[3]], [monster, archer, row[4]]]:
			var percent: float = _preview_percent(pair[0], pair[1])
			_check(absf(percent - pair[2]) < 0.05, "7장 명중률 %s → %s %.1f%% (실제 %.2f%%)" % [
				pair[0].get_display_name(), pair[1].get_display_name(), pair[2], percent])
	var robot: CombatUnit = _unit(CombatUnit.Kind.SCRAP_ROBOT_3000, false, Vector2i.ZERO)
	var novice_archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, false, Vector2i.ZERO)
	warrior.weapon = {"kind": "weapon", "stats": {"attack_bonus": 1}}
	warrior.armor = {"kind": "armor", "stats": {"defense_bonus": 1}}
	_check(warrior.get_armor_class() == 7 and is_equal_approx(_preview_percent(warrior, robot), 95.0)
		and is_equal_approx(_preview_percent(novice_archer, warrior), 60.0),
		"장비 공격 가산 +1은 공격 굴림(90% → 95%), 방어 가산 +1은 AC(6 → 7, 70% → 60%)에 더함")
	warrior.weapon = {}
	warrior.armor = {}
	CombatUnitDefinitions.NOVICE_BARBARIAN["armor_class"] = 9
	var overridden: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i.ZERO)
	_check(overridden.get_armor_class() == 9 and is_equal_approx(_preview_percent(warrior, overridden), 80.0),
		"몬스터 정의에 직접 지정한 AC가 민첩 표준값 + 방어 가산을 덮어씀")
	MonsterBaseline.apply()



## 4-9·7장: 일반 피해 = max(1, 피해 굴림값 + 피해 보정). 굴림값은 주사위 레벨과 장비의 피해 능력치 가감을 반영한다.
## 기본 공격은 공격 능력치 주사위를 쓴다. 별도 피해 주사위 데이터는 없다.
func _test_damage_table() -> void:
	var strength: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
	for row: Array in [
		[CombatUnit.Kind.WARRIOR, true, strength, 20, 0],
		[CombatUnit.Kind.ARCHER, true, CombatUnit.Ability.FINESSE, 20, 0],
		[CombatUnit.Kind.WARRIOR, false, strength, 10, 1],
		[CombatUnit.Kind.ARCHER, false, CombatUnit.Ability.AGILITY, 10, 1],
		[CombatUnit.Kind.SCRAP_ROBOT_1000, false, strength, 12, 2],
		[CombatUnit.Kind.SCRAP_ROBOT_2000, false, strength, 12, 2],
		[CombatUnit.Kind.SCRAP_ROBOT_3000, false, strength, 12, 2],
		[CombatUnit.Kind.SPIDERLING, false, strength, 4, 1],
		[CombatUnit.Kind.MOTHER_SPIDER, false, strength, 8, 2],
	]:
		var unit: CombatUnit = _unit(row[0], row[1], Vector2i.ZERO)
		var ability: CombatUnit.Ability = row[2]
		_check(["attack", "opportunity"].all(func(action: String) -> bool:
				return CombatActionRules.damage_ability(unit, action) == unit.get_attack_ability())
			and unit.get_attack_ability() == ability and unit.get_ability_sides(ability) == row[3]
			and unit.get_damage_bonus() == row[4],
			"%s 피해 %s d%d%+d (7장 환산, 피해 능력치 = 명중 능력치)" % [
				unit.get_display_name(), CombatUnit.ability_name(ability), row[3], row[4]])
	_check([CombatUnitDefinitions.NOVICE_BARBARIAN, CombatUnitDefinitions.NOVICE_ARCHER,
			CombatUnitDefinitions.SCRAP_ROBOT_1000, CombatUnitDefinitions.SCRAP_ROBOT_2000,
			CombatUnitDefinitions.SCRAP_ROBOT_3000, CombatUnitDefinitions.SPIDERLING,
			CombatUnitDefinitions.MOTHER_SPIDER].all(func(definition: Dictionary) -> bool:
				return not definition.has("damage_sides"))
		and not _created_units[0].has_method("get_damage_sides"), "별도 피해 주사위 데이터 없음")
	var dice: CombatDice = ScriptedDice.new([18, 1, 17, 12, 11, 4], [20, 20, 20, 12, 12, 4])
	var values: Array[int] = []
	# d20은 절대성공면 3개, d12는 1개로 강화한 주사위다.
	for pair: Array in [[20, 3], [20, 3], [20, 3], [12, 1], [12, 1], [4, 0]]:
		values.append(CombatChecks.damage_roll(pair[0], dice, 0, pair[1]))
	_check(values == [24, 6, 21, 15, 14, 3], "피해 굴림은 절대성공면을 가장 높은 숫자, 절대실패면을 가장 낮은 숫자, 일반면은 적힌 숫자로 센다 " + str(values))
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER, true, Vector2i.ZERO)
	_check(CombatActionRules.details(archer, "attack").ends_with("\n피해: 솜씨 d20")
		and "→" not in CombatActionRules.details(archer, "attack"),
		"같은 능력치면 호버에 피해 능력치 주사위 하나만 보임")
	# 정적 지정은 확인 전에 되돌려 다른 검사에 남기지 않는다. 기본 공격에 잠시 힘을 지정하고 기회 공격과 비교한다.
	CombatActionRules.DAMAGE_ABILITIES["attack"] = CombatUnit.Ability.STRENGTH
	var override_ability: CombatUnit.Ability = CombatActionRules.damage_ability(archer, "attack")
	var plain_ability: CombatUnit.Ability = CombatActionRules.damage_ability(archer, "opportunity")
	archer.dice_level = 2
	archer.weapon = {"stats": {"finesse_modifier": -1, "strength_modifier": 3}}
	var override_details: String = CombatActionRules.details(archer, "attack")
	var plain_details: String = CombatActionRules.details(archer, "opportunity")
	CombatActionRules.DAMAGE_ABILITIES.erase("attack")
	_check(override_ability == CombatUnit.Ability.STRENGTH and plain_ability == CombatUnit.Ability.FINESSE
		and "\n명중: 솜씨 d20-1 " in override_details and override_details.ends_with("\n피해: 힘 d6+3 +2") and plain_details.ends_with("\n피해: 솜씨 d20-1 +2"),
		"스킬이 피해 능력치를 따로 지정하면 호버의 명중 줄과 피해 줄이 각자 제 능력치를 보임 " + override_details)

## 원거리 공격자는 주변 적 불리가 없게 세 칸 떨어뜨린다.
func _preview_percent(attacker: CombatUnit, target: CombatUnit) -> float:
	var grid: CombatGrid = CombatGrid.new()
	grid.units = [attacker, target]
	attacker.cell = Vector2i(4, 4)
	target.cell = Vector2i(4, 7 if attacker.is_ranged_attack() else 5)
	var preview: CombatChecks.AttackPreview = grid.attack_preview(attacker, target)
	return preview.chance * 100.0 if preview.in_range else -1.0


func _test_scene_input() -> void:
	var scene: PackedScene = load("res://scenes/combat/battle.tscn") as PackedScene
	var battle: Node2D = scene.instantiate() as Node2D
	battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	# #624: 화면 좌표로 누르는 검사라 카메라가 행동 유닛을 따라 움직이지 않게 한다(따라가기는 combat_hud_camera_test가 본다).
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var units: Array[CombatUnit] = battle.get("units")
	# 확률·입력 fixture는 이전과 같은 거리에서 비교한다. AC 10이면 솜씨 d20의 명중률이 75%라 유리·불리의 차이가 화면에 드러난다.
	CombatUnitDefinitions.NOVICE_ARCHER["armor_class"] = 10
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, [units[0], units[1], units[2], units[3]])
	var hp_before: int = units[2].hit_points
	var movement_before: int = units[0].movement_left
	var action_before: int = units[0].action_left
	await _click_unit(units[2])
	_check((battle.get("selection") as CombatSelection).preview_target == units[2], "실제 입력 경로로 적 도형 선택")
	_check(hud.unit_label.text == "풋내기 야만인" and "AC 4" in hud.stats_text(), "클릭하면 적 HP/AC/상태 표시")
	_check("사거리 밖" in hud.preview_label.text and "0.0%" in hud.preview_label.text, "기본 배치의 사거리 밖 안내")
	await _click_unit(units[2])
	_check(units[2].hit_points == hp_before and units[0].movement_left == movement_before
		and units[0].action_left == action_before, "사거리 밖이면 두 번 눌러도 공격하거나 자원을 쓰지 않음")
	_check(units[0].is_selected and units[2].is_previewed, "조작 유닛과 미리보기 대상 표시 구분")
	# 왼쪽 설명 패널 밖의 실제 빈 영역을 누른다.
	await _click_point(Vector2(4, 120))
	_check((battle.get("selection") as CombatSelection).preview_target == null and hud.unit_label.text == "아군 전사",
		"빈 곳 클릭은 미리보기를 해제하고 현재 유닛을 표시")
	_check(not hud.aim_tag.visible and not hud.preview_label.visible and hud.preview_label.text.is_empty(), "미리보기를 해제하면 명중률 표도 사라지고 빈 안내 칸을 남기지 않음")
	await _click_unit(units[2])
	turns.select_unit(units[1])
	_check((battle.get("selection") as CombatSelection).preview_target == null and hud.preview_label.text.is_empty()
		and hud.unit_label.text == "아군 궁수", "초상 전환 후 미리보기 해제")
	_check(battle.call("preview_enemy", units[3]), "새 조작 유닛으로 미리보기")
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	units[3].cell = Vector2i(5, 5)
	units[3].position = map.map_to_local(units[3].cell)
	(battle.get("selection") as CombatSelection).clear_preview()
	await _click_unit(units[3])
	_check("75.0%" in hud.preview_label.text and "AC 10" in hud.stats_text()
		and "HP 14/14" in hud.stats_text(), "사거리 안 대상의 명중률과 능력치 표시")
	units[3].is_stunned = true
	(battle.get("selection") as CombatSelection).clear_preview()
	await _click_unit(units[3])
	await process_frame
	var tag: Rect2 = hud.aim_tag.get_global_rect()
	var tag_text: String = hud.aim_tag.shown_text()
	var foot: Vector2 = units[3].get_global_transform_with_canvas() * Vector2(0, units[3].floor_offset_y)
	_check(hud.aim_tag.visible and not hud.preview_label.visible, "적을 겨누면 명중률은 적 옆 표에만 보임")
	_check(tag_text == "명중 94% F\n기절한 대상 +19%", "표에 명중률과 까닭, 바뀐 확률만: " + tag_text)
	# F를 누르면 계산이 아래에 펼쳐지고 한 번 더 누르면 접힌다.
	_press_detail_key()
	await process_frame
	_check(hud.aim_tag.shown_text() == tag_text + "\n내 굴림 6~24\nAC 10 이상이면 명중\n20면 중 1면은 무조건 빗나감\n유리: 두 번 굴려 높은 값", "F로 펼친 명중률 계산: " + hud.aim_tag.shown_text())
	_check(hud.get_viewport_rect().encloses(hud.aim_tag.get_global_rect()), "펼친 표도 화면 안에 있음")
	# 굴림이 AC보다 늘 높아도 100%로 여기지 않게, 절대실패면의 그림 옆에 뜻을 적는다. 절대성공면은 있을 때만 둔다.
	_check(_die_faces(hud.aim_tag) == PackedStringArray(["die_failure"]), "무조건 빗나가는 줄에 × 주사위 면: " + str(_die_faces(hud.aim_tag)))
	units[1].absolute_faces = {CombatUnit.Ability.AGILITY: 1, CombatUnit.Ability.FINESSE: 1, CombatUnit.Ability.STRENGTH: 1}
	battle.call("_update_turn_ui")
	await process_frame
	_check(_die_faces(hud.aim_tag) == PackedStringArray(["die_failure", "die_success"])
		and "\n20면 중 1면은 무조건 명중" in hud.aim_tag.shown_text(), "절대성공면이 있으면 그 면도: " + str(_die_faces(hud.aim_tag)))
	units[1].absolute_faces = {}
	battle.call("_update_turn_ui")
	await process_frame
	_press_detail_key()
	await process_frame
	_check(hud.aim_tag.shown_text() == tag_text, "F를 한 번 더 누르면 계산을 접음: " + hud.aim_tag.shown_text())
	_check(absf(tag.get_center().x - foot.x) < tag.size.x and absf(tag.get_center().y - foot.y) < 80.0
		and hud.get_viewport_rect().encloses(tag), "표는 화면 안에서 겨눈 적 가까이에 있음: %s / %s" % [tag, foot])
	_check(hud.panel_rects().all(func(panel: Rect2) -> bool: return not panel.intersects(tag)), "표는 고정 패널과 겹치지 않음: %s" % tag)
	# 이유가 길거나 적이 화면 위쪽 끝에 있어도 표가 화면과 패널 밖에 온전히 남는다.
	var long_preview: CombatChecks.AttackPreview = CombatChecks.AttackPreview.new()
	hud.aim_tag.show_for(units[3], long_preview, ", ".join(PackedStringArray(range(9).map(func(_index: int) -> String: return "Target is stunned"))))
	await process_frame
	await process_frame
	_check(hud.get_viewport_rect().encloses(hud.aim_tag.get_global_rect()), "이유가 길면 표 안에서 줄을 바꿈: %s" % hud.aim_tag.get_global_rect())
	var unit_position: Vector2 = units[3].position
	for x: float in [320.0, 560.0]:
		var edge: Vector2 = Vector2(x, 4.0) - units[3].get_global_transform_with_canvas() * Vector2(0, units[3].floor_offset_y)
		units[3].position += edge / units[3].get_global_transform_with_canvas().get_scale()
		hud.aim_tag.show_for(units[3], long_preview, "")
		var at: Rect2 = hud.aim_tag.get_global_rect()
		_check(hud.get_viewport_rect().encloses(at) and hud.panel_rects().all(func(panel: Rect2) -> bool: return not panel.intersects(at)),
			"화면 위쪽 끝의 적을 겨눠도 표가 패널과 겹치지 않음: %s" % at)
		_check(at.position.y > 4.0 and not hud.aim_tag.get("_above"), "적보다 아래로 내린 표의 꼬리는 위의 적을 가리킴: %s" % at)
	units[3].position = unit_position
	_check("93.8% · 유리" in hud.preview_label.text and "기절한 대상" in hud.preview_label.text,
		"기절 대상의 유리 확률과 이유 표시")
	units[2].cell = Vector2i(6, 9)
	units[2].position = map.map_to_local(units[2].cell)
	(battle.get("selection") as CombatSelection).clear_preview()
	await _click_unit(units[3])
	_check("75.0% · 유리/불리 상쇄" in hud.preview_label.text
		and "기절한 대상, 주변 적" in hud.preview_label.text, "상쇄 확률과 양쪽 이유 표시")
	units[3].is_stunned = false
	(battle.get("selection") as CombatSelection).clear_preview()
	await _click_unit(units[3])
	_check("56.2% · 불리" in hud.preview_label.text and "주변 적" in hud.preview_label.text,
		"주변 적에 따른 불리 확률과 이유 표시")
	hud.end_button.pressed.emit()
	_check((battle.get("selection") as CombatSelection).preview_target == null and hud.unit_label.text == "아군 전사", "턴 종료 후 미리보기 해제")
	await _click_unit(units[0])
	_check((battle.get("selection") as CombatSelection).preview_target == null, "아군 도형 클릭은 공격 미리보기 대상 아님")
	turns.end_turn()
	_check(not battle.call("preview_enemy", units[0]), "적 턴에는 아군 조작 미리보기 불가")
	MonsterBaseline.apply()
	battle.queue_free()
	await process_frame


func _test_scene_spin() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate()
	battle.stages[0] = load("res://scenes/combat/stage.tres")
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions")
	var turns: CombatTurns = battle.get("turns")
	_check(units.size() == 4, "장면 fixture의 아군2·적2 구성")
	if units.size() != 4:
		battle.queue_free()
		await process_frame
		return
	var boss: CombatUnit = units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = boss.get_max_hit_points()
	boss.cell = Vector2i(4, 4)
	units[0].cell = Vector2i(4, 3)
	units[1].cell = Vector2i(4, 5)
	units[3].cell = Vector2i(9, 9)
	ScriptedDice.arrange_turns(turns, units, [boss])
	units[0].is_stunned = true
	units[0].reaction_left = 0
	units[1].reaction_left = 0
	var damage_sides: int = ScriptedDice.damage_sides(boss, "spin")[0]
	# 힘 d12의 절대실패면은 피해에서 5로 센다.
	var damage: int = 5 + boss.get_damage_bonus()
	var ready: bool = (boss.action_left == 1 and actions.grid.opponents_in_area(boss, 1).size() == 2
		and damage_sides >= 1 and units[0].hit_points > damage and units[1].hit_points > damage)
	_check(ready, "행동 1개·주변 아군2명, 실제 능력치·가산값에서 생존하는 통제 장면")
	if not ready:
		battle.queue_free()
		await process_frame
		return
	# 소비 순서: 전사 민첩 내성·피해 → 궁수 민첩 내성·피해(#528). 절대실패면은 실패.
	actions.dice = ScriptedDice.new([1, 1, 1, 1], [units[0].get_ability_sides(CombatUnit.Ability.AGILITY), damage_sides,
		units[1].get_ability_sides(CombatUnit.Ability.AGILITY), damage_sides])
	var logs: Array[String] = []
	var observe: Callable = func(message: String) -> void: logs.append(message)
	actions.logged.connect(observe)
	await CombatEnemyAi.new().play_turn(boss, actions)
	_check(logs.filter(func(message: String) -> bool: return "회전회오리:" in message).size() == 1
		and logs.filter(func(message: String) -> bool: return " 민첩 내성굴림: 실패" in message and "(필요 DC 13)" in message).size() == 2
		and not logs.any(func(message: String) -> bool: return "공통 공격" in message),
		"실제 장면의 직접 AI 호출이 회전회오리를 한 번 실행하고 대상마다 내성 " + str(logs))
	_check(units[0].hit_points == units[0].get_max_hit_points() - damage
		and units[1].hit_points == units[1].get_max_hit_points() - damage,
		"실제 장면·연출에서도 대상마다 피해")
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud")
	_check(boss.action_left == 0 and not actions.busy and not hud.reaction_dialog.visible
		and actions.pending_reactor == null and not battle.has_node("Arrow"), "AI 실행 후 행동 소비·입력 잠금 해제")
	_check((actions.dice as ScriptedDice).unused().is_empty(), "실제 장면에서도 준비 난수를 정확히 소비")
	actions.logged.disconnect(observe)
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.15).timeout
	battle.queue_free()
	await process_frame


func _click_unit(unit: CombatUnit) -> void:
	await _click_point(unit.get_global_transform_with_canvas() * Vector2(0, unit.floor_offset_y))


func _click_point(point: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = point
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
