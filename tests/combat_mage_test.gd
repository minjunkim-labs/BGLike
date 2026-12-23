extends SceneTree
## 마법사 1단계(#946): 수치, 기본 공격 쐐기돌(곡사·사거리·피해식·불리·대상 제한·오브젝트), 피해 유형 필드, 직업 목록.
## 2단계(#947): 바위벽 세우기(칸 조건·동시 2개·막힘·엄폐), 기본 공격으로 부수기(55%), 바위벽 해제(보조 행동·미리보기).
## 마법사 3단계(#949): 마법 슬롯, 개미지옥(조준·범위·이동력 반감·탈출·명중 불리), 집중(막는 것·끝나는 때), 저장.
## 돌갑옷(#951): 보조 행동·전투마다 2회, 아군(본인 포함) AC +2, 중첩 없음, 스스로 이동하면 해제·강제 이동은 유지, 저장.
## 갈라진 대지(#953): 조준·방향, 슬롯, 낭떠러지 칸(오브젝트 제외), 선 위 유닛 밀어내기·선 끊김, 집중 끝 복구, 개미지옥과 배타, 저장.
## 바위 썰매(#954): 행동·마법 슬롯 1, 아군(본인 포함)·거리 제한 없음, 걸어서 5칸 안의 빈 칸, 이동력·기회 공격·장판 이탈 판정 없음,
## 돌갑옷 유지, 본인에게 써도 집중 없음, 대상·목적지 두 단계 조준.
## 돌멩이 요정(#955): 보조 행동·전투마다 1회, 칸 조건, 마법사 바로 뒤 같은 묶음, 고정 수치·근접 공격만, 승패 제외,
## 전투가 끝나거나 쓰러지면 사라짐, 마법사가 쓰러져도 남음, 저장. 기회 공격이 여럿이면 이니셔티브 순서로 하나씩(#1025).
## 바닥 그림: 개미지옥 구덩이의 가운데 되짚기, 갈라진 대지의 구멍·테두리·가림 점선(입력과 타일은 그대로).
## 4단계(#950): 두더지 발(개미지옥·기름 장판의 이동 제약 면제, 명중 불리는 받음).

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


## 아군 마법사(3,4)·전사(3,7), 적 야만인(5,4)·풋내기 궁수(7,4). first 번째 유닛부터 턴을 시작한다(기본 마법사).
func _fixture(first: int = 0) -> Fixture:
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
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[first]])
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(f.logs.append)
	return f


func _dice(values: Array[int], sides: Array[int]) -> ScriptedDice:
	return ScriptedDice.new(values, sides)


func _run() -> void:
	_test_stats()
	_test_playable()
	_test_ownership_and_damage_type()
	_test_range()
	await _test_damage_formula()
	await _test_adjacent_disadvantage()
	_test_preview_note()
	await _test_default_click_attack()
	_test_default_click_limits()
	_test_default_click_props()
	await _test_target_limits()
	await _test_props()
	_test_no_opportunity_attack()
	_test_rock_wall_rules()
	_test_rock_wall_cells()
	_test_rock_wall_limit_and_blocking()
	await _test_rock_wall_break_chance()
	_test_rock_wall_dismiss()
	_test_rock_wall_needs_ground()
	_test_spell_slots()
	_test_antlion_aim()
	_test_antlion_preview_note()
	await _test_antlion_movement()
	await _test_antlion_enemy_detour()
	_test_antlion_attack_disadvantage()
	await _test_mole_feet()
	await _test_concentration_blocks()
	await _test_concentration_ends()
	_test_concentration_blocks_dismiss()
	_test_antlion_save()
	_test_antlion_snapshot_round_trip()
	_test_stone_armor_cast()
	_test_stone_armor_preview_note()
	await _test_stone_armor_movement()
	_test_stone_armor_save()
	_test_fissure_aim()
	_test_fissure_preview()
	_test_fissure_cast()
	_test_fissure_push()
	await _test_fissure_revert()
	_test_fissure_order()
	await _test_fissure_shift()
	_test_fissure_save()
	_test_fissure_snapshot_round_trip()
	_test_antlion_art_center()
	_test_ground_art_markers()
	_test_rock_sled_aim()
	await _test_rock_sled_cast()
	await _test_rock_sled_grounds()
	_test_rock_sled_preview()
	_test_stone_fairy_summon()
	_test_stone_fairy_aim()
	_test_stone_fairy_stats()
	_test_stone_fairy_preview_note()
	await _test_stone_fairy_turns()
	_test_stone_fairy_outcome()
	_test_stone_fairy_save()
	await _test_opportunity_order()
	await _test_opportunity_toward_summon()
	await _test_opportunity_after_stop()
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
	_check(mage.get_armor_class() == 5 and mage.get_movement() == 3 and mage.get_attack_range() == 3,
		"AC 5, 이동력 3, 쐐기돌 사거리 3")
	_check(mage.get_attack_ability() == CombatUnit.Ability.INTELLIGENCE and mage.is_ranged_attack()
		and mage.get_art_id() == "mage", "지능으로 굴리는 원거리 공격, 도트는 mage")
	for art_state: String in ["idle", "move", "attack"]:
		for side: String in ["left", "right"]:
			_check(ResourceLoader.exists("res://scenes/combat/art/units/mage/%s/%s/000.png" % [art_state, side]),
				"마법사 도트 %s/%s" % [art_state, side])


func _test_playable() -> void:
	var mage_kind: CombatUnit.Kind = CombatUnit.Kind.MAGE
	_check(CombatUnitDefinitions.playable_allies() == [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, mage_kind]
		and CombatUnitDefinitions.is_playable_ally(mage_kind), "마법사는 직업 목록 끝에 있음(#952)")
	_check(CombatUnitDefinitions.default_party() == [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]
		and CombatUnitDefinitions.is_valid_party([CombatUnit.Kind.WARRIOR, mage_kind])
		and CombatUnitDefinitions.is_valid_party([CombatUnit.Kind.ARCHER, mage_kind]),
		"기본 파티는 그대로이고 마법사가 든 파티를 받음")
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
		and CombatActionRules.range_text(mage, "keystone") == "사거리: 1~3칸 곡사", "칸 지정 곡사 1~3칸")


func _test_range() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	for distance: int in range(1, 5):
		target.cell = Vector2i(3 + distance, 4)
		_check(f.actions.can_aim(mage, "keystone", target.cell) == (distance <= 3),
			"거리 %d의 적을 겨눌 수 있는지는 사거리 1~3" % distance)
	target.cell = Vector2i(3, 4 - 2)
	_check(f.actions.can_aim(mage, "keystone", target.cell), "위쪽 거리 2도 겨눔")
	target.cell = Vector2i(6, 1)
	_check(f.actions.can_aim(mage, "keystone", target.cell), "대각선 3칸도 체비쇼프 거리 3이라 겨눔")
	_check(not f.actions.can_aim(mage, "keystone", mage.cell), "자기 칸은 겨눌 수 없음")


func _test_damage_formula() -> void:
	# 면 번호, 주사위 레벨, 기대 피해. 장비가 없어 지능 가감과 피해 보정은 0이다.
	# 절대성공면은 눈 20으로 센다. 굴림값 = max(1, 눈 + 레벨), 피해 = ⌈굴림값 ÷ 2⌉이다.
	var cases: Array[Array] = [[1, 0, 1], [2, 0, 1], [7, 0, 4], [8, 0, 4], [20, 0, 10], [7, 1, 4], [8, 1, 5], [19, 2, 11]]
	for case: Array in cases:
		var f: Fixture = _fixture()
		var mage: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		mage.dice_level = case[1]
		f.actions.dice = _dice([15, case[0]], [20, 20])
		_check(await f.actions.keystone(mage, target.cell), "면 번호 %d 레벨 %d 쐐기돌 실행" % [case[0], case[1]])
		_check(target.hit_points == target.get_max_hit_points() - case[2] and f.actions.last_damage == case[2],
			"면 번호 %d 레벨 %d 피해 %d: %d" % [case[0], case[1], case[2], f.actions.last_damage])
		_check(mage.action_left == 0, "쐐기돌은 행동 1을 씀")
	var logged: Fixture = _fixture()
	logged.actions.dice = _dice([15, 7], [20, 20])
	await logged.actions.keystone(logged.units[0], logged.units[2].cell)
	_check(logged.logs.any(func(line: String) -> bool: return "(쐐기돌 ÷2 올림): 지능 d20 [7] → 4 +0 = 4" in line),
		"피해식을 로그에 기록")
	var armed: Fixture = _fixture()
	armed.units[0].dice_level = 2
	armed.units[0].weapon = {"stats": {"intelligence_modifier": 3, "damage_bonus": 2}}
	armed.actions.dice = _dice([15, 8], [20, 20])
	await armed.actions.keystone(armed.units[0], armed.units[2].cell)
	_check(armed.actions.last_damage_rolls == [13] and armed.actions.last_damage == 9,
		"지능 눈 8 + 주사위 레벨 2 + 장비 지능 가감 3 = 13을 절반으로 올린 뒤 피해 보정 +2를 더함: %d" % armed.actions.last_damage)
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
		"주변에 적이 있으면 불리(거리 1은 사거리 안)")
	f.actions.dice = _dice([18, 2], ScriptedDice.attack_sides(mage, 2))
	_check(await f.actions.keystone(mage, target.cell), "주변의 적에게 쐐기돌")
	_check(target.hit_points == target.get_max_hit_points(), "불리 굴림은 낮은 눈 2를 써 빗나감")
	# 다른 적이 주변에 있으면 먼 적을 겨눠도 불리다(원거리 공통 규칙).
	var other: Fixture = _fixture()
	other.units[3].cell = Vector2i(3, 5)
	_check(other.actions.grid.attack_preview(other.units[0], other.units[2], "keystone").mode
		== CombatChecks.RollMode.DISADVANTAGE, "주변의 다른 적도 불리 요인")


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


## 기본 선택(동작을 고르지 않은 상태)에서 적을 두 번 누르면 쐐기돌을 쏜다(#1002).
func _test_default_click_attack() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	var selection: CombatSelection = CombatSelection.new()
	# 기본 선택으로 돌아오는 길마다 같은 기본값을 쓴다: 처음, 초기화, 이동 모드 조사, 필드 입력 취소, 실행 뒤.
	var returns: Dictionary[String, Callable] = {
		"처음": func() -> void: pass,
		"초기화": func() -> void:
			selection.choose_action(mage, f.actions, "rock_wall")
			selection.reset(),
		"이동 모드 조사": func() -> void:
			selection.choose_move(mage, f.actions, Vector2i(2, 4))
			selection.inspect(target),
		"이동 모드 좌클릭": func() -> void:
			selection.choose_move(mage, f.actions, Vector2i(2, 4))
			selection.begin_field_input(true),
		"필드 입력 취소": func() -> void:
			selection.choose_unit(mage, f.actions, target)
			selection.cancel_field_selection(),
		"실행 뒤": func() -> void:
			selection.choose_action(mage, f.actions, "keystone")
			selection.finish_execution(),
	}
	for path: String in returns:
		returns[path].call()
		_check(selection.is_default_mode(), "%s: 기본 선택 상태" % path)
		_check(selection.choose_unit(mage, f.actions, target).is_empty() and selection.preview_target == target
			and selection.is_default_mode(), "%s: 적 첫 클릭은 대상 미리보기" % path)
		var command: CombatSelection.Command = selection.choose_unit(mage, f.actions, target)
		_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "keystone" and command.cell == target.cell,
			"%s: 같은 적 재클릭은 그 칸에 쐐기돌" % path)
	target.cell = Vector2i(4, 4)
	selection.choose_unit(mage, f.actions, target)
	var preview: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(preview.preview_target == target and preview.attack_preview.in_range
		and is_equal_approx(preview.attack_preview.chance, f.actions.grid.attack_preview(mage, target, "keystone").chance)
		and preview.attack_preview.mode == CombatChecks.RollMode.DISADVANTAGE,
		"첫 클릭 미리보기는 쐐기돌의 명중률과 옆에 적 불리를 보임")
	var shot: CombatSelection.Command = selection.choose_unit(mage, f.actions, target)
	f.actions.dice = _dice([15, 12, 9], [20, 20, 20])
	_check(await f.actions.execute_command(mage, shot) and mage.action_left == 0
		and target.hit_points == target.get_max_hit_points() - 5, "명령을 실행하면 ⌈9 ÷ 2⌉ = 5 피해, 행동 1 소비")


func _test_default_click_limits() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var near: CombatUnit = f.units[2]
	var far: CombatUnit = f.units[3]
	var selection: CombatSelection = CombatSelection.new()
	_check(selection.choose_unit(mage, f.actions, f.units[1]).is_empty() and selection.preview_target == null,
		"아군을 누르면 미리보기 대상이 없음")
	far.cell = Vector2i(7, 4)
	selection.choose_unit(mage, f.actions, far)
	_check(selection.choose_unit(mage, f.actions, far).is_empty() and selection.preview_target == far,
		"사거리 3 밖의 적은 다시 눌러도 확정하지 않음")
	selection.choose_unit(mage, f.actions, near)
	mage.action_left = 0
	_check(selection.choose_unit(mage, f.actions, near).is_empty(), "행동이 없으면 다시 눌러도 확정하지 않음")
	mage.action_left = 1
	mage.concentration_turns = 1
	_check(selection.choose_unit(mage, f.actions, near).is_empty(), "집중 중에는 다시 눌러도 확정하지 않음")
	mage.concentration_turns = 0
	# 이동 경로 미리보기는 도착 칸에서 쐐기돌이 닿는 적을 강조한다. (4,4)에서 (7,4)는 3칸이다.
	selection.choose_move(mage, f.actions, Vector2i(4, 4))
	_check(far in selection.build_preview(mage, f.actions, f.units).previewed_units, "도착 칸에서 닿게 되는 적을 강조")
	selection.choose_move(mage, f.actions, Vector2i(3, 5))
	_check(far not in selection.build_preview(mage, f.actions, f.units).previewed_units, "도착 칸에서도 닿지 않는 적은 강조하지 않음")
	mage.concentration_turns = 1
	selection.choose_move(mage, f.actions, Vector2i(4, 4))
	_check(far in selection.build_preview(mage, f.actions, f.units).previewed_units, "집중 중에도 이동하면 집중이 끝나므로 닿게 되는 적을 강조")
	mage.action_left = 0
	_check(far not in selection.build_preview(mage, f.actions, f.units).previewed_units, "행동이 없으면 이동 뒤에도 강조하지 않음")


func _test_default_click_props() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	var selection: CombatSelection = CombatSelection.new()
	_check(selection.choose_prop(mage, f.actions, crate).is_empty() and selection.preview_prop == crate, "상자 첫 클릭은 미리보기")
	var note: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("피해 1~10" in note, "상자 안내는 쐐기돌 피해 ⌈지능 d20 ÷ 2⌉ 범위: " + note)
	var command: CombatSelection.Command = selection.choose_prop(mage, f.actions, crate)
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "keystone" and command.cell == crate.cell,
		"같은 상자 재클릭은 그 칸에 쐐기돌")
	# 스킬 바에서 쐐기돌을 골라 칸으로 겨눠도 맵은 같은 물체를 겨눈 것으로 그린다.
	selection.choose_action(mage, f.actions, "keystone")
	_check(selection.build_preview(mage, f.actions, f.units).preview_prop == null, "쐐기돌을 고르기만 하면 겨눈 물체가 없음")
	selection.choose_aim(mage, f.actions, crate.cell)
	_check(selection.build_preview(mage, f.actions, f.units).preview_prop == crate, "쐐기돌로 겨눈 칸의 상자가 겨눈 물체")
	selection.choose_aim(mage, f.actions, Vector2i(4, 6))
	_check(selection.build_preview(mage, f.actions, f.units).preview_prop == null, "겨눌 수 없는 칸으로 옮기면 겨눈 물체가 없음")
	selection.reset()
	var far: CombatGrid.Prop = f.actions.create_prop(Vector2i(8, 4), "crate")
	selection.choose_prop(mage, f.actions, far)
	_check(selection.choose_prop(mage, f.actions, far).is_empty(), "사거리 밖 상자는 다시 눌러도 확정하지 않음")
	_check("사거리 또는 높이 조건을 확인" in selection.build_preview(mage, f.actions, f.units).target_note, "사거리 밖 상자는 이유를 안내")


func _test_target_limits() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var ally: CombatUnit = f.units[1]
	ally.cell = Vector2i(4, 4)
	f.units[3].cell = Vector2i(6, 4)
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "keystone")
	_check(cells == [Vector2i(5, 4), Vector2i(6, 4)], "고를 수 있는 칸은 적이 선 칸뿐: %s" % [cells])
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
	_check(f.actions.grid.is_in_reach(f.units[0], enemy.cell) and not CombatActionRules.is_ready(f.units[0], "opportunity"),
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


## 사거리 1~3, 시전자와 높이 차 1 이하, 유닛·오브젝트·장판·물·낭떠러지·벽이 없는 칸.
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
			Vector2i(5, 4), Vector2i(3, 7), mage.cell, Vector2i(3, 8), Vector2i(7, 5)]:
		_check(blocked not in cells, "바위벽을 세울 수 없는 칸 %s" % [blocked])
	for open: Vector2i in [Vector2i(2, 3), Vector2i(4, 4), Vector2i(5, 5), Vector2i(6, 5), Vector2i(6, 7)]:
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
	mage.cell = Vector2i(9, 9)
	_check(f.actions.can_aim(mage, "rock_wall_dismiss", Vector2i(4, 4)), "거리 제한 없음")
	var aiming: CombatSelection = CombatSelection.new()
	aiming.choose_action(mage, f.actions, "rock_wall_dismiss")
	aiming.choose_aim(mage, f.actions, Vector2i(4, 4))
	_check(aiming.build_preview(mage, f.actions, f.units).preview_prop == f.actions.grid.prop_at(Vector2i(4, 4)), "해제하려고 겨눈 벽이 겨눈 물체")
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
	for action: String in CombatActionRules.GROUNDED_ACTIONS:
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


func _antlions(f: Fixture) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in f.actions.get_grounds():
		if ground.kind == "antlion":
			cells.append(ground.cell)
	return cells


## 마법 슬롯: 막당 3칸, 개미지옥이 1칸, 막 시작(막당 횟수와 같은 때)에 가득 참, 유닛 저장으로 유지.
func _test_spell_slots() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "antlion") and not CombatActionRules.belongs_to(f.units[1], "antlion"),
		"개미지옥은 마법사 스킬")
	_check(mage.spell_slots == 3 and CombatActionRules.uses_left(mage, "antlion") == 3, "마법 슬롯은 3칸에서 시작")
	_check(f.actions.antlion(mage, Vector2i(5, 5)), "개미지옥 시전")
	_check(mage.spell_slots == 2 and mage.action_left == 0 and mage.bonus_action_left == 1,
		"개미지옥은 행동 1과 마법 슬롯 1을 씀")
	_check(CombatActionRules.act_uses_text(mage, "antlion") == "마법 슬롯 1 · 막당 3칸 · 2칸 남음",
		"호버에 슬롯 비용과 남은 칸: " + CombatActionRules.act_uses_text(mage, "antlion"))
	var empty: Fixture = _fixture()
	var tired: CombatUnit = empty.units[0]
	tired.spell_slots = 0
	_check(CombatActionRules.shortfall(tired, "antlion") == CombatActionRules.Shortfall.USES
		and not empty.actions.can_use(tired, "antlion")
		and empty.actions.unavailable_reason(tired, "antlion") == "마법 슬롯을 모두 씀", "슬롯이 없으면 쓸 수 없고 이유를 보임")
	_check(CombatActionRules.is_ready(tired, "keystone"), "슬롯 0인 쐐기돌은 그대로 씀")
	tired.begin_stage(false)
	_check(tired.spell_slots == 0, "같은 막의 다음 전투에서는 회복하지 않음")
	tired.firework_arrow_left = 0
	tired.begin_stage(true)
	_check(tired.spell_slots == 3 and tired.firework_arrow_left == 1, "막 시작(막당 횟수와 같은 때)에 3칸으로 회복")
	tired.spell_slots = 1
	var data: Dictionary = tired.save_state(empty.units)
	_check(data.get("spell_slots") == 1 and CombatUnit.is_valid_state(data, 4, Vector2i(10, 10)), "남은 슬롯을 유닛 저장에 담음")
	var restored: CombatUnit = _fixture().units[0]
	restored.load_state(data, empty.units)
	_check(restored.spell_slots == 1, "이어하기에서 남은 슬롯을 되돌림")
	for bad: Variant in [4, -1, "1"]:
		var broken: Dictionary = data.duplicate(true)
		broken.spell_slots = bad
		_check(not CombatUnit.is_valid_state(broken, 4, Vector2i(10, 10)), "잘못된 슬롯 값 %s 거부" % str(bad))


## 조준: 가운데 칸 사거리 2~3(3×3에 시전자 칸이 들어가지 않음), 시전자 칸과 높이 차 1 이하. 범위는 가운데와 높이 차 1 이하, 막힌 칸 제외.
func _test_antlion_aim() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.target_mode("antlion") == CombatActionRules.TargetMode.AIM_CELL
		and CombatActionRules.range_text(mage, "antlion") == "사거리: 2~3칸 곡사, 범위 3×3", "칸 조준, 사거리 2~3")
	for case: Array in [[Vector2i(3, 5), false], [Vector2i(3, 6), true], [Vector2i(3, 7), true], [Vector2i(3, 8), false],
			[Vector2i(4, 5), false], [Vector2i(5, 5), true], [Vector2i(6, 7), true], [Vector2i(2, 3), false], [mage.cell, false]]:
		_check(f.actions.can_aim(mage, "antlion", case[0]) == case[1], "가운데 칸 %s 지정 가능 %s" % [case[0], case[1]])
	_check(f.actions.antlion_reason(mage, Vector2i(4, 5)) == "사거리 2~3칸 밖",
		"대각선 옆 칸은 거리 1이라 사거리 밖(3×3에 시전자 칸이 드는 칸은 모두 여기 해당)")
	_check(not f.actions.antlion(mage, Vector2i(4, 5)) and mage.action_left == 1 and mage.spell_slots == 3,
		"지정할 수 없는 칸은 자원을 쓰지 않음")
	f.actions.grid.water_cells.append(mage.cell)
	_check(not f.actions.can_aim(mage, "antlion", Vector2i(3, 6))
		and f.actions.antlion_reason(mage, Vector2i(3, 6)) == "물 위에서는 쓸 수 없음"
		and f.actions.unavailable_reason(mage, "antlion") == "물 위에서는 쓸 수 없음", "물 위의 시전자는 개미지옥을 쓸 수 없음")
	_check(not f.actions.antlion(mage, Vector2i(3, 6)) and mage.action_left == 1 and mage.spell_slots == 3,
		"물 위에서는 자원을 쓰지 않음")
	f.actions.grid.water_cells.clear()
	f.actions.grid.heights[Vector2i(3, 6)] = 2
	_check(not f.actions.can_aim(mage, "antlion", Vector2i(3, 6))
		and f.actions.antlion_reason(mage, Vector2i(3, 6)) == "시전자 칸과 높이 차가 1보다 큼", "시전자 칸과 높이 차 2인 가운데 칸 거부")
	f.actions.grid.heights[Vector2i(3, 6)] = 1
	_check(f.actions.can_aim(mage, "antlion", Vector2i(3, 6)), "높이 차 1은 지정 가능")
	f.actions.grid.heights.clear()
	var area: Array[Vector2i] = f.actions.aim_area(mage, "antlion", Vector2i(5, 6))
	_check(area.size() == 9 and Vector2i(4, 5) in area and Vector2i(6, 7) in area, "범위는 3×3 아홉 칸")
	f.actions.grid.heights[Vector2i(6, 7)] = 2
	f.actions.grid.heights[Vector2i(6, 6)] = 1
	f.actions.create_prop(Vector2i(4, 6), "crate")
	f.actions.create_prop(Vector2i(5, 7), "rock")
	f.actions.grid.blocked_cells.append(Vector2i(4, 7))
	f.actions.grid.pits.append(Vector2i(6, 5))
	area = f.actions.aim_area(mage, "antlion", Vector2i(5, 6))
	_check(area.size() == 4 and Vector2i(6, 6) in area and Vector2i(6, 7) not in area and Vector2i(4, 6) not in area
		and Vector2i(5, 7) not in area and Vector2i(4, 7) not in area and Vector2i(6, 5) not in area,
		"가운데와 높이 차 2인 칸·상자·바위·벽·낭떠러지 칸에는 깔리지 않음: %s" % [area])
	f.actions.create_prop(Vector2i(5, 6), "crate")
	_check(f.actions.can_aim(mage, "antlion", Vector2i(5, 6)) and Vector2i(5, 6) not in f.actions.aim_area(mage, "antlion", Vector2i(5, 6)),
		"가운데가 상자 칸이어도 고를 수 있고 그 칸만 빠짐(기름과 같음)")
	var mixed: Fixture = _fixture()
	mixed.actions.create_oil(mixed.units[1], Vector2i(5, 5))
	_check(mixed.actions.antlion(mixed.units[0], Vector2i(5, 5)) and _antlions(mixed).size() == 9
		and mixed.actions.grounds.oil_at(Vector2i(5, 5)) != null, "다른 장판과 같은 칸에 함께 있음")


## 사거리 안인데 막힌 칸을 고르면 그 이유를 안내한다.
func _test_antlion_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "antlion")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("개미지옥" in idle and "마법 슬롯 1" in idle, "고르기 전에는 사용법: " + idle)
	f.actions.grid.heights[Vector2i(4, 6)] = 2
	selection.choose_aim(mage, f.actions, Vector2i(4, 6))
	var blocked: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("시전자 칸과 높이 차가 1보다 큼" in blocked, "높이 때문에 고를 수 없는 칸은 이유를 보임: " + blocked)
	f.actions.grid.heights.clear()
	_check(selection.choose_aim(mage, f.actions, Vector2i(5, 5)).is_empty(), "첫 클릭은 미리보기")
	var preview: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(preview.action_range_cells.size() == 9 and "걸리는 유닛: 풋내기 야만인" in preview.target_note,
		"범위 9칸과 걸리는 유닛: " + preview.target_note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(5, 5))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "antlion", "같은 칸 재클릭은 AIM 명령")


## 개미지옥 칸에서 이동을 시작하면 이동력 절반(올림), 떠나기 직전 힘 내성 DC 10. 실패하면 이동 취소와 그 턴 이동력 소실.
func _test_antlion_movement() -> void:
	var f: Fixture = _fixture(1)
	var warrior: CombatUnit = f.units[1]
	f.actions.grounds.place_antlion(f.units[0], Vector2i(3, 7))
	_check(f.actions.move_budget(warrior) == 2 and f.actions.can_move(warrior, Vector2i(3, 5))
		and not f.actions.can_move(warrior, Vector2i(6, 7)), "이동력 3은 개미지옥에서 2(올림)로 줄어 보임")
	_check("힘 내성 DC 10" in f.actions.leave_note(warrior), "걷기 미리보기에 탈출 판정 안내")
	f.actions.dice = _dice([15], [20])
	_check(await f.actions.move_to(warrior, Vector2i(3, 5)) and warrior.cell == Vector2i(3, 5) and warrior.movement_left == 0,
		"탈출 성공: 절반 이동력으로 개미지옥 안 칸(3,6)을 지나도 다시 굴리지 않음")
	_check(f.logs.any(func(line: String) -> bool: return "개미지옥 탈출(힘 내성): 힘 d20 [15]" in line and "DC 10" in line),
		"탈출 굴림을 로그에 남김")
	var g: Fixture = _fixture(1)
	var stuck: CombatUnit = g.units[1]
	g.units[2].cell = Vector2i(4, 7)
	g.actions.grounds.place_antlion(g.units[0], Vector2i(3, 7))
	g.actions.dice = _dice([2], [20])
	_check(await g.actions.move_to(stuck, Vector2i(3, 5)) and stuck.cell == Vector2i(3, 7) and stuck.movement_left == 0
		and g.units[2].reaction_left == 1, "탈출 실패: 이동 취소, 그 턴 이동력 모두 잃음, 칸을 떠나지 않아 기회 공격 없음")
	_check(not g.actions.can_use(stuck, "move"), "이동력을 잃어 더 걸을 수 없음")
	var h: Fixture = _fixture(1)
	var walker: CombatUnit = h.units[1]
	walker.cell = Vector2i(3, 9)
	h.actions.grounds.place_antlion(h.units[0], Vector2i(3, 7))
	h.actions.dice = _dice([], [])
	_check(await h.actions.move_to(walker, Vector2i(3, 7)) and walker.cell == Vector2i(3, 7) and walker.movement_left == 1,
		"걸어 들어올 때는 이동력이 줄지 않고 판정도 없음")
	_check(h.actions.move_budget(walker) == 1 and h.actions.can_move(walker, Vector2i(2, 6)), "다음 이동은 남은 1의 절반 올림 1")


## 적은 장판을 피해 돌아 걷지만, 개미지옥에서 줄어든 이동력을 넘는 우회로 고른 칸 앞에서 멈추지 않는다.
func _test_antlion_enemy_detour() -> void:
	var f: Fixture = _fixture(2)
	var enemy: CombatUnit = f.units[2]
	f.units[0].cell = Vector2i(0, 9)
	f.units[1].cell = Vector2i(9, 9)
	enemy.cell = Vector2i(2, 5)
	enemy.movement_left = 6
	# 장판 위쪽 줄을 막아 피해 가는 우회는 5걸음, 장판을 지나는 길은 3걸음이다.
	f.actions.grid.blocked_cells = [Vector2i(3, 4), Vector2i(4, 4)]
	f.actions.grounds.place_antlion(f.units[0], Vector2i(3, 6))
	f.actions.dice = _dice([10], [10])
	_check(f.actions.can_move(enemy, Vector2i(5, 5)) and await f.actions.move_to(enemy, Vector2i(5, 5))
		and enemy.cell == Vector2i(5, 5) and enemy.movement_left == 0,
		"개미지옥 가장자리의 적은 절반 이동력 안의 길로 고른 칸에 닿음: %s, 남은 이동 %d" % [enemy.cell, enemy.movement_left])


## 개미지옥 칸 위의 유닛은 명중굴림 불리. 상태 호버가 효과를 안내한다.
func _test_antlion_attack_disadvantage() -> void:
	var f: Fixture = _fixture(1)
	var warrior: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(4, 7)
	var before: CombatChecks.AttackPreview = f.actions.grid.attack_preview(warrior, enemy)
	f.actions.grounds.place_antlion(f.units[0], Vector2i(2, 7))
	var inside: CombatChecks.AttackPreview = f.actions.grid.attack_preview(warrior, enemy)
	var outside: CombatChecks.AttackPreview = f.actions.grid.attack_preview(enemy, warrior)
	_check(before.mode == CombatChecks.RollMode.NORMAL and inside.mode == CombatChecks.RollMode.DISADVANTAGE
		and Array(inside.factors.disadvantages) == ["개미지옥"] and outside.mode == CombatChecks.RollMode.NORMAL,
		"개미지옥 칸의 공격자만 불리(대상의 칸은 보지 않음)")
	var entries: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 0, warrior.cell in f.actions.grid.antlion_cells)
	var tip: String = entries.filter(func(entry: Dictionary) -> bool: return entry.get("id") == "antlion")[0].tooltip
	_check("명중굴림이 불리" in tip and "절반" in tip and "DC 10" in tip, "위에 선 유닛 호버 안내: " + tip)
	f.actions.grounds.remove_antlion(f.units[0])
	_check(f.actions.grid.antlion_cells.is_empty() and f.actions.grid.attack_preview(warrior, enemy).mode == CombatChecks.RollMode.NORMAL,
		"개미지옥이 사라지면 불리도 사라짐")


## 두더지 발(#950): 마법사는 남의 개미지옥에서 이동력 반감·탈출 판정이 없고, 기름 장판에서 미끌거리지 않는다. 명중 불리는 받는다.
func _test_mole_feet() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	mage.cell = Vector2i(3, 7)
	f.units[1].cell = Vector2i(3, 9)
	enemy.cell = Vector2i(4, 4)
	_check(mage.has_mole_feet() and not f.units[1].has_mole_feet() and not enemy.has_mole_feet(), "두더지 발은 아군 마법사만")
	# #1022: 패시브 칸은 belongs_to로 마법사에게만 두더지 발 아이콘을 보인다.
	_check(CombatActionRules.belongs_to(mage, "mole_feet") and not CombatActionRules.belongs_to(f.units[1], "mole_feet")
		and not CombatActionRules.belongs_to(enemy, "mole_feet") and CombatActionRules.passive_icon_of("mole_feet") != null,
		"두더지 발 패시브 칸: 마법사만, 아이콘 있음")
	f.actions.grounds.place_antlion(f.units[1], Vector2i(3, 7))
	_check(f.actions.move_budget(mage) == 3 and f.actions.leave_note(mage).is_empty(),
		"개미지옥 위 마법사: 이동력 그대로, 탈출 안내 없음")
	var tip: String = CombatStatusClock.status_entries(mage, 0, true).filter(
		func(entry: Dictionary) -> bool: return entry.get("id") == "antlion")[0].tooltip
	_check("명중굴림이 불리" in tip and "두더지 발" in tip and "DC" not in tip, "호버는 불리만 안내: " + tip)
	_check(f.actions.grid.attack_preview(mage, enemy).mode == CombatChecks.RollMode.DISADVANTAGE, "명중굴림 불리는 받음")
	f.actions.dice = _dice([], [])
	_check(await f.actions.move_to(mage, Vector2i(3, 5)) and mage.cell == Vector2i(3, 5) and mage.movement_left == 1
		and not f.logs.any(func(line: String) -> bool: return "개미지옥" in line and "이동력" in line or "탈출" in line),
		"탈출 굴림·이동력 반감 없이 걸어 나감")
	var g: Fixture = _fixture()
	var slider: CombatUnit = g.units[0]
	slider.cell = Vector2i(3, 8)
	g.units[1].cell = Vector2i(2, 9)
	_check(g.actions.create_oil(g.units[1], Vector2i(3, 7)) and g.actions.grounds.oil_at(Vector2i(3, 8)) != null, "기름 장판")
	_check(g.actions.slip_note(slider, [Vector2i(3, 7), Vector2i(3, 6), Vector2i(3, 5)]).is_empty(), "미끌거림 안내 없음")
	g.actions.dice = _dice([], [])
	_check(await g.actions.move_to(slider, Vector2i(3, 5)) and slider.cell == Vector2i(3, 5) and not slider.fallen
		and not g.logs.any(func(line: String) -> bool: return "미끌거림" in line), "기름 칸을 떠나고 지나도 굴림 없이 넘어지지 않음")


## 집중 중에는 행동·보조 행동·반응을 쓸 수 없다. 이동은 남는다. 피해로는 풀리지 않는다.
func _test_concentration_blocks() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.action_capacity = 2
	mage.action_left = 2
	_check(f.actions.antlion(mage, Vector2i(5, 5)) and mage.concentration_turns == 3, "시전하면 집중 3턴")
	for action: String in ["keystone", "antlion", "jump"]:
		_check(CombatActionRules.shortfall(mage, action) == CombatActionRules.Shortfall.CONCENTRATING
			and not f.actions.can_use(mage, action), "집중 중 %s 사용 불가" % action)
	_check(f.actions.unavailable_reason(mage, "keystone") == "집중 중에는 쓸 수 없음", "사용 불가 이유를 보임")
	_check(not await f.actions.keystone(mage, f.units[2].cell) and mage.action_left == 1, "남은 행동이 있어도 쐐기돌을 쓰지 않음")
	_check(f.actions.can_use(mage, "move") and "집중이 끝나" in f.actions.leave_note(mage), "이동은 할 수 있고 미리보기가 집중 끝을 알림")
	var warrior: CombatUnit = f.units[1]
	warrior.concentration_turns = 1
	for reaction: String in ["opportunity", "counter"]:
		_check(not CombatActionRules.is_ready(warrior, reaction), "집중 중인 유닛은 반응 %s 불가" % reaction)
	warrior.concentration_turns = 0
	var entries: Array[Dictionary] = CombatStatusClock.status_entries(mage, 0)
	_check(entries.any(func(entry: Dictionary) -> bool: return entry.get("label") == "집중 3턴"), "초상 상태에 집중 남은 턴")
	f.actions.resolution.damage(mage, 2)
	_check(mage.hit_points > 0 and mage.concentration_turns == 3 and _antlions(f).size() == 9, "피해를 받아도 집중은 풀리지 않음")


## 집중이 끝나는 때: 시전자 턴 시작 세 번, 이동 시도, 전투 불능, 기절. 끝나면 개미지옥이 바로 사라진다.
func _test_concentration_ends() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.antlion(mage, Vector2i(5, 5))
	f.actions.status_clock.on_turn_started(mage)
	f.actions.status_clock.on_turn_started(mage)
	_check(mage.concentration_turns == 1 and _antlions(f).size() == 9, "턴 시작 두 번 뒤에도 남음")
	f.actions.status_clock.on_turn_started(mage)
	_check(mage.concentration_turns == 0 and _antlions(f).is_empty() and f.actions.grid.antlion_cells.is_empty()
		and f.logs.any(func(line: String) -> bool: return "집중 끝: 3턴 지남" in line), "세 번째 턴 시작에 집중이 끝나고 개미지옥이 사라짐")
	_check(CombatActionRules.shortfall(mage, "keystone") != CombatActionRules.Shortfall.CONCENTRATING,
		"집중이 끝나면 집중 때문에 막히지 않음")
	var moved: Fixture = _fixture()
	var walker: CombatUnit = moved.units[0]
	moved.actions.antlion(walker, Vector2i(5, 5))
	moved.actions.dice = _dice([], [])
	_check(await moved.actions.move_to(walker, Vector2i(2, 4)) and walker.cell == Vector2i(2, 4)
		and walker.concentration_turns == 0 and _antlions(moved).is_empty(), "이동을 시도하면 집중이 끝나고 개미지옥이 사라짐")
	var downed: Fixture = _fixture()
	downed.actions.antlion(downed.units[0], Vector2i(5, 5))
	downed.actions.resolution.damage(downed.units[0], downed.units[0].hit_points)
	_check(downed.units[0].hit_points == 0 and downed.units[0].concentration_turns == 0 and _antlions(downed).is_empty(),
		"전투 불능이 되면 집중이 끝나고 개미지옥이 사라짐")
	var stunned: Fixture = _fixture()
	stunned.actions.antlion(stunned.units[0], Vector2i(5, 5))
	_check(stunned.actions.status_clock.apply_status(stunned.units[2], stunned.units[0], "stun")
		and stunned.units[0].concentration_turns == 0 and _antlions(stunned).is_empty(), "기절하면 집중이 끝나고 개미지옥이 사라짐")
	var recast: Fixture = _fixture()
	var caster: CombatUnit = recast.units[0]
	recast.actions.antlion(caster, Vector2i(5, 5))
	recast.actions.grounds.place_antlion(caster, Vector2i(3, 7))
	_check(_antlions(recast).size() == 9 and Vector2i(3, 7) in _antlions(recast) and Vector2i(5, 5) not in _antlions(recast),
		"한 마법사의 개미지옥은 하나")
	var staged: Fixture = _fixture()
	staged.actions.antlion(staged.units[0], Vector2i(5, 5))
	staged.units[0].begin_stage(false)
	_check(staged.units[0].concentration_turns == 0, "새 전투에서는 집중이 없음")


## 집중 중인 마법사는 바위벽 해제(보조 행동)를 쓸 수 없고, 이유는 집중이다.
func _test_concentration_blocks_dismiss() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var wall: CombatGrid.Prop = f.actions.props.place_wall(mage, Vector2i(4, 4))
	_check(f.actions.antlion(mage, Vector2i(5, 5)) and mage.concentration_turns > 0, "개미지옥으로 집중 시작")
	_check(CombatActionRules.shortfall(mage, "rock_wall_dismiss") == CombatActionRules.Shortfall.CONCENTRATING
		and not f.actions.can_use(mage, "rock_wall_dismiss")
		and f.actions.unavailable_reason(mage, "rock_wall_dismiss") == "집중 중에는 쓸 수 없음",
		"집중 중 바위벽 해제 불가, 이유는 집중: " + f.actions.unavailable_reason(mage, "rock_wall_dismiss"))
	_check(not f.actions.dismiss_rock_wall(mage, Vector2i(4, 4)) and mage.bonus_action_left == 1 and wall in f.actions.grid.props,
		"집중 중 해제 실행은 거부되고 벽과 보조 행동이 남음")


## 장판 기록에 개미지옥을, 유닛에 집중을 저장하고 검증한다.
func _test_antlion_save() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.antlion(mage, Vector2i(5, 5))
	var state: Dictionary = f.actions.save_state()
	var unit_data: Dictionary = mage.save_state(f.units)
	_check(CombatActions.is_valid_state(state, 4, Vector2i(10, 10)) and CombatUnit.is_valid_state(unit_data, 4, Vector2i(10, 10))
		and unit_data.get("concentration_turns") == 3, "개미지옥과 집중 저장은 유효")
	var g: Fixture = _fixture()
	g.units[0].load_state(unit_data, g.units)
	g.actions.load_state(state)
	_check(_antlions(g).size() == 9 and g.actions.grid.antlion_cells.size() == 9 and g.units[0].concentration_turns == 3
		and g.units[0].spell_slots == 2, "되돌리면 개미지옥·명중 불리 칸·집중·슬롯이 같음")
	g.actions.status_clock.end_concentration(g.units[0], "test")
	_check(_antlions(g).is_empty(), "되돌린 집중이 끝나면 되돌린 개미지옥도 사라짐")
	for broken_case: Array in [[3, 2, "기간"], [5, 9, "DC"], [4, [1], "진입 기록"]]:
		var broken: Dictionary = state.duplicate(true)
		var entry: Array = broken.grounds.filter(func(saved: Array) -> bool: return saved[2] == "antlion")[0]
		entry[broken_case[0]] = broken_case[1]
		_check(not CombatActions.is_valid_state(broken, 4, Vector2i(10, 10)), "개미지옥의 %s가 틀리면 거부" % broken_case[2])
	for bad: Variant in [4, -1]:
		var broken_unit: Dictionary = unit_data.duplicate(true)
		broken_unit.concentration_turns = bad
		_check(not CombatUnit.is_valid_state(broken_unit, 4, Vector2i(10, 10)), "잘못된 집중 턴 %s 거부" % str(bad))
	var stunned: Dictionary = unit_data.duplicate(true)
	stunned.stunned = true
	stunned.stun_source = 2
	_check(not CombatUnit.is_valid_state(stunned, 4, Vector2i(10, 10)), "기절한 채 집중하는 저장 거부")


## 전투 스냅샷: 개미지옥은 집중 중인 시전자에게만 있고, GameSave 파일 왕복 뒤에도 같다.
func _test_antlion_snapshot_round_trip() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.antlion(mage, Vector2i(5, 5))
	var progress: CombatActProgress = CombatActProgress.new(9)
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = f.units.map(func(unit: CombatUnit) -> Array: return [unit.kind, unit.is_ally])
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta
	var state: Dictionary = CombatSnapshot.capture_combat(progress, false, f.actions, loot, f.units, f.turns, mage)
	_check(CombatSnapshot.is_valid_combat(state, 9, lookup, loot), "개미지옥·집중·슬롯이 든 스냅샷 검증 통과")
	var orphan: Dictionary = state.duplicate(true)
	orphan.units[0].concentration_turns = 0
	_check(not CombatSnapshot.is_valid_combat(orphan, 9, lookup, loot), "집중하지 않는 시전자의 개미지옥은 거부")
	var previous_path: String = GameSave.path
	GameSave.path = "user://test_mage_antlion_save_%d.bin" % OS.get_process_id()
	_check(GameSave.write(1, 1, CombatSnapshot.capture_sections(state, CombatUnitDefinitions.default_party(), false)) == OK,
		"GameSave 쓰기")
	var loaded: Dictionary = GameSave.read()
	GameSave.delete()
	GameSave.path = previous_path
	_check(not loaded.is_empty() and CombatSnapshot.is_valid_combat(loaded.sections.combat, 9, lookup, loot), "GameSave 읽기와 검증")
	var r: Fixture = _fixture()
	CombatSnapshot.apply_combat(loaded.sections.combat, CombatActProgress.new(9), CombatLoot.new(), r.units, r.actions, r.turns,
		func(_saved: Dictionary) -> CombatUnit: return null, func() -> void: pass)
	_check(r.units[0].concentration_turns == 3 and r.units[0].spell_slots == 2 and _antlions(r).size() == 9
		and r.actions.grid.antlion_cells.size() == 9, "이어하기 복원 뒤 집중·슬롯·개미지옥이 같음")


## 돌갑옷: 보조 행동·슬롯 0·전투마다 2회, 사거리 0~3의 아군(본인 포함), AC +2, 이미 걸린 대상에게는 못 씀.
func _test_stone_armor_cast() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	_check(CombatActionRules.belongs_to(mage, "stone_armor") and not CombatActionRules.belongs_to(warrior, "stone_armor"),
		"돌갑옷은 마법사 스킬")
	_check(CombatActionRules.resource_of("stone_armor") == CombatUnit.TurnResource.BONUS_ACTION
		and CombatActionRules.uses_left(mage, "stone_armor") == 2, "보조 행동, 전투마다 2회")
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "stone_armor")
	_check(cells.size() == 2 and Vector2i(3, 4) in cells and Vector2i(3, 7) in cells, "고를 수 있는 칸은 본인과 아군뿐: " + str(cells))
	_check(f.actions.stone_armor_reason(mage, Vector2i(5, 4)) == "사거리 0~3칸 안의 아군이 아님", "적은 고를 수 없음")
	var before: int = f.actions.grid.armor_class(warrior)
	_check(f.actions.stone_armor(mage, Vector2i(3, 7)), "아군에게 돌갑옷")
	_check(warrior.stone_armored and f.actions.grid.armor_class(warrior) == before + 2, "대상 AC +2")
	_check(mage.bonus_action_left == 0 and mage.action_left == 1 and mage.spell_slots == 3 and mage.stone_armor_left == 1,
		"보조 행동 1과 횟수 1을 쓰고 행동·마법 슬롯은 그대로")
	mage.bonus_action_left = 1
	_check(f.actions.stone_armor_reason(mage, Vector2i(3, 7)) == "이미 돌갑옷이 걸려 있음"
		and not f.actions.stone_armor(mage, Vector2i(3, 7)) and f.actions.grid.armor_class(warrior) == before + 2,
		"이미 걸린 대상에게 다시 쓸 수 없고 AC가 쌓이지 않음")
	_check(f.actions.stone_armor(mage, Vector2i(3, 4)) and mage.stone_armored and mage.stone_armor_left == 0, "본인에게도 걸 수 있음")
	mage.bonus_action_left = 1
	_check(not f.actions.can_use(mage, "stone_armor")
		and f.actions.unavailable_reason(mage, "stone_armor") == "이번 전투의 횟수를 모두 씀", "두 번 쓰면 이번 전투에는 못 씀")
	mage.begin_stage(false)
	_check(mage.stone_armor_left == 2 and not mage.stone_armored, "다음 전투에 2회로 회복하고 돌갑옷은 사라짐")
	var g: Fixture = _fixture()
	g.units[0].concentration_turns = 1
	_check(not g.actions.can_use(g.units[0], "stone_armor"), "집중 중에는 쓸 수 없음")
	var h: Fixture = _fixture()
	h.actions.grid.water_cells.append(h.units[0].cell)
	_check(h.actions.aim_cells(h.units[0], "stone_armor").is_empty()
		and h.actions.stone_armor_reason(h.units[0], Vector2i(3, 7)) == "물 위에서는 쓸 수 없음", "물 위에서는 쓸 수 없음")
	var status: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 0)
	_check(status.any(func(entry: Dictionary) -> bool: return entry.get("id") == "stone_armor"), "상태 줄에 돌갑옷 표시")


func _test_stone_armor_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "stone_armor")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("돌갑옷 · 보조 행동 1" in idle, "고르기 전에는 사용법: " + idle)
	_check(selection.choose_aim(mage, f.actions, Vector2i(3, 7)).is_empty(), "첫 클릭은 미리보기")
	var preview: String = selection.build_preview(mage, f.actions, f.units).target_note
	var ac: int = f.actions.grid.armor_class(f.units[1])
	_check(("AC %d → %d" % [ac, ac + 2]) in preview, "대상 AC 변화를 보임: " + preview)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(3, 7))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "stone_armor", "같은 칸 재클릭은 AIM 명령")


## 대상이 이동력을 써서 이동(걷기·점프)하면 풀리고, 강제 이동(밀침 등 land)으로는 유지된다.
func _test_stone_armor_movement() -> void:
	var f: Fixture = _fixture(1)
	var warrior: CombatUnit = f.units[1]
	warrior.stone_armored = true
	f.actions.resolution.land(warrior, Vector2i(2, 7))
	_check(warrior.cell == Vector2i(2, 7) and warrior.stone_armored, "강제 이동으로는 돌갑옷이 유지됨")
	f.actions.dice = _dice([], [])
	_check(await f.actions.move_to(warrior, Vector2i(2, 8)) and not warrior.stone_armored, "스스로 걸으면 돌갑옷이 사라짐")
	_check(f.logs.any(func(line: String) -> bool: return "돌갑옷 해제" in line), "해제를 로그에 남김")
	var g: Fixture = _fixture(1)
	var jumper: CombatUnit = g.units[1]
	jumper.stone_armored = true
	g.actions.dice = _dice([], [])
	_check(await g.actions.jump_to(jumper, Vector2i(3, 9)) and jumper.cell == Vector2i(3, 9) and not jumper.stone_armored,
		"점프해도 돌갑옷이 사라짐")
	# 강철 돌진: 밀린 대상은 강제 이동이라 유지되고, 전진한 시전자는 스스로 움직여 풀린다.
	var c: Fixture = _fixture(1)
	var charger: CombatUnit = c.units[1]
	var pushed: CombatUnit = c.units[2]
	pushed.cell = Vector2i(3, 8)
	charger.stone_armored = true
	pushed.stone_armored = true
	c.actions.dice = _dice([19, 1], [20, 20])
	_check(await c.actions.steel_charge(charger, pushed) and charger.cell == Vector2i(3, 8)
		and pushed.cell == Vector2i(3, 9) and not charger.stone_armored and pushed.stone_armored,
		"강철 돌진: 전진한 시전자는 풀리고 밀린 대상은 유지")
	var h: Fixture = _fixture(1)
	h.units[1].stone_armored = true
	h.actions.status_clock.on_incapacitated(h.units[1])
	_check(not h.units[1].stone_armored, "전투 불능이 되면 사라짐")


## 저장: 돌갑옷 상태와 남은 횟수를 유닛 저장에 담고 되돌린다. 잘못된 값은 거부한다.
func _test_stone_armor_save() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.stone_armor(mage, Vector2i(3, 7))
	var data: Dictionary = f.units[1].save_state(f.units)
	var mage_data: Dictionary = mage.save_state(f.units)
	_check(data.get("stone_armored") == true and mage_data.get("stone_armor_left") == 1
		and CombatUnit.is_valid_state(data, 4, Vector2i(10, 10)) and CombatUnit.is_valid_state(mage_data, 4, Vector2i(10, 10)),
		"돌갑옷과 남은 횟수 저장은 유효")
	var g: Fixture = _fixture()
	g.units[1].load_state(data, g.units)
	g.units[0].load_state(mage_data, g.units)
	_check(g.units[1].stone_armored and g.units[0].stone_armor_left == 1
		and g.actions.grid.armor_class(g.units[1]) == f.actions.grid.armor_class(f.units[1]), "되돌리면 돌갑옷·AC·남은 횟수가 같음")
	var too_many: Dictionary = mage_data.duplicate(true)
	too_many.stone_armor_left = 3
	_check(not CombatUnit.is_valid_state(too_many, 4, Vector2i(10, 10)), "남은 횟수 3 거부")
	var downed: Dictionary = data.duplicate(true)
	downed.hit_points = 0
	_check(not CombatUnit.is_valid_state(downed, 4, Vector2i(10, 10)), "전투 불능 유닛의 돌갑옷 거부")
	var wrong: Dictionary = data.duplicate(true)
	wrong.stone_armored = 1
	_check(not CombatUnit.is_valid_state(wrong, 4, Vector2i(10, 10)), "돌갑옷 값의 타입이 틀리면 거부")


func _fissures(f: Fixture) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in f.actions.get_grounds():
		if ground.kind == "fissure":
			cells.append(ground.cell)
	return cells


## 조준: 가운데 칸 사거리 2~3, 시전자 칸과 높이 차 1 이하, 물 위 불가, 방향은 상하좌우, 선에 시전자 칸이 들어가는 조합 없음.
func _test_fissure_aim() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "fissure") and not CombatActionRules.belongs_to(f.units[1], "fissure"),
		"갈라진 대지는 마법사 스킬")
	_check(CombatActionRules.target_mode("fissure") == CombatActionRules.TargetMode.AIM_CELL
		and CombatActionRules.range_text(mage, "fissure") == "사거리: 2~3칸 곡사, 일직선 3칸", "칸 조준, 사거리 2~3")
	for case: Array in [[Vector2i(3, 5), false], [Vector2i(3, 6), true], [Vector2i(3, 7), true], [Vector2i(3, 8), false],
			[Vector2i(4, 5), false], [Vector2i(5, 5), true], [Vector2i(6, 7), true], [mage.cell, false]]:
		_check(f.actions.can_aim(mage, "fissure", case[0]) == case[1], "가운데 칸 %s 지정 가능 %s" % [case[0], case[1]])
	_check(f.actions.fissure_reason(mage, Vector2i(3, 5)) == "사거리 2~3칸 밖", "옆 칸은 사거리 밖")
	var lines: int = 0
	for center: Vector2i in f.actions.aim_cells(mage, "fissure"):
		for direction: Vector2i in CombatGrid.DIRECTIONS:
			if f.actions.fissure_reason(mage, center, direction).is_empty():
				lines += 1
				_check(mage.cell not in CombatGrounds.fissure_line(center, direction), "선 %s %s에 시전자 칸이 없음" % [center, direction])
	_check(lines > 0, "고를 수 있는 선이 있음")
	_check(f.actions.fissure_reason(mage, Vector2i(3, 6), Vector2i(2, 0)) == "방향을 고르지 않음"
		and not f.actions.fissure(mage, Vector2i(3, 6), Vector2i.ZERO) and mage.action_left == 1 and mage.spell_slots == 3,
		"상하좌우가 아닌 방향은 거부하고 자원을 쓰지 않음")
	f.actions.grid.heights[Vector2i(3, 6)] = 2
	_check(not f.actions.can_aim(mage, "fissure", Vector2i(3, 6))
		and f.actions.fissure_reason(mage, Vector2i(3, 6)) == "시전자 칸과 높이 차가 1보다 큼", "높이 차 2인 가운데 칸 거부")
	f.actions.grid.heights[Vector2i(3, 6)] = 1
	_check(f.actions.can_aim(mage, "fissure", Vector2i(3, 6)), "높이 차 1은 지정 가능")
	f.actions.grid.heights.clear()
	f.actions.grid.water_cells.append(mage.cell)
	_check(not f.actions.can_aim(mage, "fissure", Vector2i(3, 6)) and f.actions.unavailable_reason(mage, "fissure") == "물 위에서는 쓸 수 없음",
		"물 위의 시전자는 쓸 수 없음")
	f.actions.grid.water_cells.clear()
	for cell: Vector2i in [Vector2i(5, 6), Vector2i(4, 6), Vector2i(6, 6), Vector2i(5, 5), Vector2i(5, 7)]:
		f.actions.create_prop(cell, "crate")
	_check(f.actions.fissure_reason(mage, Vector2i(5, 6), Vector2i.RIGHT) == "낭떠러지가 될 칸이 없음"
		and not f.actions.can_aim(mage, "fissure", Vector2i(5, 6)), "모든 선이 막힌 가운데 칸은 이유를 보이고 고를 수 없음")


## 첫 클릭은 가운데 칸, 옆 칸 클릭은 방향, 같은 옆 칸 재클릭은 실행 명령이다. 막힌 칸은 이유를 보인다.
func _test_fissure_preview() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "fissure")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("갈라진 대지" in idle and "마법 슬롯 1" in idle, "고르기 전에는 사용법: " + idle)
	f.actions.grid.heights[Vector2i(3, 6)] = 2
	selection.choose_aim(mage, f.actions, Vector2i(3, 6))
	var blocked: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("시전자 칸과 높이 차가 1보다 큼" in blocked, "첫 클릭 미리보기에 이유를 보임: " + blocked)
	f.actions.grid.heights.clear()
	_check(selection.choose_aim(mage, f.actions, Vector2i(5, 6)).is_empty(), "가운데 칸 클릭은 미리보기")
	var centered: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(centered.action_range_cells.size() == 4 and Vector2i(6, 6) in centered.action_range_cells,
		"가운데 칸을 고르면 방향 칸 넷을 보임: %s" % [centered.action_range_cells])
	_check(selection.choose_aim(mage, f.actions, Vector2i(6, 6)).is_empty(), "옆 칸 클릭은 방향 미리보기")
	var lined: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(lined.action_range_cells.size() == 3 and Vector2i(4, 6) in lined.action_range_cells and "낭떠러지 3칸" in lined.target_note,
		"방향을 고르면 일직선 3칸: " + lined.target_note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(6, 6))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "fissure" and command.cell == Vector2i(5, 6)
		and command.direction == Vector2i.RIGHT, "같은 옆 칸 재클릭은 가운데 칸과 방향을 담은 AIM 명령")


## 시전: 행동 1·마법 슬롯 1, 집중 시작, 선의 칸이 낭떠러지. 상자·바위·바위벽·벽 칸과 원래 낭떠러지는 빠진다.
func _test_fissure_cast() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.cost_text("fissure") == CombatActionRules.cost_text("antlion")
		and CombatActionRules.act_uses_text(mage, "fissure") == "마법 슬롯 1 · 막당 3칸 · 3칸 남음", "비용은 개미지옥과 같음")
	_check(f.actions.fissure(mage, Vector2i(5, 6), Vector2i.RIGHT), "갈라진 대지 시전")
	_check(mage.action_left == 0 and mage.bonus_action_left == 1 and mage.spell_slots == 2 and mage.concentration_turns == 3,
		"행동 1과 마법 슬롯 1을 쓰고 집중 3턴")
	for cell: Vector2i in [Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6)]:
		_check(cell in f.actions.grid.pits and not f.actions.grid.is_floor(cell), "%s는 낭떠러지" % cell)
	_check(not f.actions.grid.reachable_cells(f.units[1], 9).has(Vector2i(5, 6)), "낭떠러지 칸으로는 걸어갈 수 없음")
	var g: Fixture = _fixture()
	var caster: CombatUnit = g.units[0]
	g.actions.create_prop(Vector2i(5, 5), "crate")
	g.actions.props.place_wall(caster, Vector2i(5, 7))
	g.actions.create_prop(Vector2i(4, 6), "rock")
	g.actions.grid.blocked_cells.append(Vector2i(6, 6))
	_check(g.actions.grounds.fissure_sites(Vector2i(5, 6), Vector2i.DOWN) == [Vector2i(5, 6)]
		and g.actions.grounds.fissure_sites(Vector2i(5, 6), Vector2i.RIGHT) == [Vector2i(5, 6)], "상자·바위벽·바위·벽 칸은 빠짐")
	_check(g.actions.fissure(caster, Vector2i(5, 6), Vector2i.DOWN) and _fissures(g) == [Vector2i(5, 6)]
		and g.actions.grid.prop_at(Vector2i(5, 7)) != null and g.actions.grid.prop_at(Vector2i(5, 5)) != null,
		"상자·바위벽 칸은 그대로이고 가운데 칸만 낭떠러지")


## 선 위 유닛(아군·적)은 선 밖 인접 4칸 중 높이 차 1 이하의 빈 바닥으로 무작위로 밀려나고 피해가 없다. 후보가 없으면 선이 끊어진다.
func _test_fissure_push() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	warrior.cell = Vector2i(4, 6)
	enemy.cell = Vector2i(5, 6)
	var hp: Array[int] = [warrior.hit_points, enemy.hit_points]
	# (4,6)의 후보는 (4,7)·(3,6)·(4,5), (5,6)의 후보는 (5,7)·(5,5) 순서다(상하좌우 이웃 순서).
	f.actions.dice = _dice([1, 2], [3, 2])
	_check(f.actions.fissure(mage, Vector2i(5, 6), Vector2i.RIGHT) and _fissures(f).size() == 3, "유닛이 있던 칸도 낭떠러지")
	_check(warrior.cell == Vector2i(4, 7) and enemy.cell == Vector2i(5, 5) and warrior.hit_points == hp[0] and enemy.hit_points == hp[1],
		"아군·적이 고른 후보 칸으로 밀려나고 피해가 없음")
	var g: Fixture = _fixture()
	var blocked: CombatUnit = g.units[2]
	blocked.cell = Vector2i(5, 6)
	g.actions.grid.heights[Vector2i(5, 5)] = 2
	g.actions.create_prop(Vector2i(5, 7), "crate")
	g.actions.dice = _dice([], [])
	_check(g.actions.grounds.fissure_push_cells(Vector2i(5, 6), CombatGrounds.fissure_line(Vector2i(5, 6), Vector2i.RIGHT)).is_empty(),
		"높이 차 2와 상자 칸은 후보가 아님")
	_check(g.actions.fissure(g.units[0], Vector2i(5, 6), Vector2i.RIGHT) and _fissures(g) == [Vector2i(4, 6), Vector2i(6, 6)]
		and blocked.cell == Vector2i(5, 6) and Vector2i(5, 6) not in g.actions.grid.pits, "후보가 없으면 그 칸은 그대로라 선이 끊어짐")
	var h: Fixture = _fixture()
	h.units[2].cell = Vector2i(5, 6)
	h.actions.grid.heights[Vector2i(5, 5)] = 1
	h.actions.create_prop(Vector2i(5, 7), "crate")
	h.actions.dice = _dice([], [])
	_check(h.actions.fissure(h.units[0], Vector2i(5, 6), Vector2i.RIGHT) and h.units[2].cell == Vector2i(5, 5),
		"높이 차 1 칸은 후보이고 후보가 하나면 굴리지 않음")
	h.actions.resolution.land(h.units[3], Vector2i(4, 6))
	_check(h.units[3].hit_points == 0, "나중에 낭떠러지 칸으로 밀리면 기존 규칙대로 즉시 전투 불능")
	# 밀어내기 로그 콜백이 전투를 다시 열면 남은 칸을 밀거나 낭떠러지·집중을 새 전투에 남기지 않는다(REVIEW.md 세대 검사).
	var r: Fixture = _fixture()
	var restarted: CombatUnit = r.units[2]
	restarted.cell = Vector2i(4, 6)
	r.units[3].cell = Vector2i(6, 6)
	r.actions.dice = _dice([1], [3])
	var restart_on_push: Callable = func(line: String) -> void:
		if "밀려남" in line:
			r.actions.initialize([r.units[0], r.units[3]], CombatTurns.new())
	r.actions.logged.connect(restart_on_push)
	var start_cells: Array[Vector2i] = [restarted.cell, r.units[3].cell]
	r.actions.fissure(r.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	r.actions.logged.disconnect(restart_on_push)
	_check(_fissures(r).is_empty() and r.actions.grid.pits.is_empty() and r.units[0].concentration_turns == 0
		and [restarted.cell, r.units[3].cell] == start_cells, "밀어내기 중 전투가 다시 열리면 즉시 중단")


## 집중이 끝나면(턴·이동 시도·전투 불능·기절) 칸이 원래 높이의 바닥으로 돌아온다. 개미지옥과 집중을 나눠 쓴다.
func _test_fissure_revert() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.grid.heights[Vector2i(4, 6)] = 1
	f.actions.grid.pits.append(Vector2i(5, 9))
	f.actions.fissure(mage, Vector2i(5, 6), Vector2i.RIGHT)
	_check(CombatActionRules.shortfall(mage, "antlion") == CombatActionRules.Shortfall.CONCENTRATING
		and not f.actions.antlion(mage, Vector2i(3, 7)) and mage.spell_slots == 2, "집중 중에는 개미지옥을 쓸 수 없음")
	_check("갈라진 대지가 닫힘" in f.actions.leave_note(mage), "이동 미리보기가 닫힘을 알림: " + f.actions.leave_note(mage))
	for index: int in range(3):
		f.actions.status_clock.on_turn_started(mage)
	_check(mage.concentration_turns == 0 and _fissures(f).is_empty() and f.actions.grid.pits == [Vector2i(5, 9)]
		and f.actions.grid.height_at(Vector2i(4, 6)) == 1 and f.logs.any(func(line: String) -> bool: return "갈라진 대지 닫힘" in line),
		"세 번째 턴 시작에 칸이 원래 높이의 바닥으로 돌아오고 원래 낭떠러지는 남음")
	var moved: Fixture = _fixture()
	moved.actions.fissure(moved.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	moved.actions.dice = _dice([], [])
	_check(await moved.actions.move_to(moved.units[0], Vector2i(2, 4)) and moved.actions.grid.pits.is_empty(), "이동을 시도하면 닫힘")
	var downed: Fixture = _fixture()
	downed.actions.fissure(downed.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	downed.actions.resolution.damage(downed.units[0], downed.units[0].hit_points)
	_check(downed.actions.grid.pits.is_empty(), "전투 불능이면 닫힘")
	var stunned: Fixture = _fixture()
	stunned.actions.fissure(stunned.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	stunned.actions.status_clock.apply_status(stunned.units[2], stunned.units[0], "stun")
	_check(stunned.actions.grid.pits.is_empty(), "기절하면 닫힘")
	var other: Fixture = _fixture()
	other.actions.antlion(other.units[0], Vector2i(5, 5))
	_check(not other.actions.fissure(other.units[0], Vector2i(5, 6), Vector2i.RIGHT) and other.actions.grid.pits.is_empty()
		and other.actions.unavailable_reason(other.units[0], "fissure") == "집중 중에는 쓸 수 없음", "개미지옥 집중 중에는 갈라진 대지를 쓸 수 없음")


## 개미지옥 그림: 저장에는 칸만 있으므로 칸에서 가운데를 되짚는다. 모서리·낭떠러지·벽·높이 차로 칸이 빠져도 원래 가운데여야 한 구덩이로 이어진다.
func _test_antlion_art_center() -> void:
	var f: Fixture = _fixture()
	var grid: CombatGrid = f.actions.grid
	grid.pits.append(Vector2i(6, 6))
	grid.blocked_cells.append(Vector2i(2, 2))
	# 맵 모서리에서 옆 두 칸이 막혀 두 칸만 깔린 곳. 막힌 칸을 가운데로 잘못 고르면 안 된다.
	grid.blocked_cells.append_array([Vector2i(7, 0), Vector2i(7, 1), Vector2i(7, 2), Vector2i(8, 0), Vector2i(8, 1)])
	grid.heights[Vector2i(8, 3)] = 2
	var wrong: Array[Vector2i] = []
	for y: int in range(grid.map_size.y):
		for x: int in range(grid.map_size.x):
			var center: Vector2i = Vector2i(x, y)
			var sites: Array[Vector2i] = f.actions.grounds.antlion_sites(center) if grid.is_aimable(center) else ([] as Array[Vector2i])
			if not sites.is_empty() and CombatGroundArt.antlion_center(sites, grid) != center:
				wrong.append(center)
	_check(wrong.is_empty(), "칸에서 되짚은 개미지옥 가운데가 다름: %s" % [wrong])
	_check(CombatGroundArt.antlion_region(Vector2i(4, 4), Vector2i(5, 5)) == Rect2(0, 0, 64, 32)
		and CombatGroundArt.antlion_region(Vector2i(6, 5), Vector2i(5, 5)) == Rect2(5 * 64, 0, 64, 32), "칸마다 구덩이의 제 조각을 씀")


func _alpha(image: Image, x: int, y: int) -> float:
	return image.get_pixel(x, y).a


## 갈라진 대지 그림: 윗면에 구멍을 내고 부서진 테두리로 바닥을 남긴다. 이어진 칸 사이에는 테두리가 없고, 앞 칸이 높으면 가려진 가장자리를 비춘다.
func _test_ground_art_markers() -> void:
	var f: Fixture = _fixture()
	var grid: CombatGrid = f.actions.grid
	var line: Array[Vector2i] = [Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6)]
	grid.heights[Vector2i(5, 7)] = 2
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var before: Array[Vector2i] = map.get_used_cells()
	f.actions.fissure(f.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	map.show_grounds(f.actions.get_grounds())
	var holes: Array[Node] = map.find_children("*", "Sprite2D", true, false).filter(
		func(sprite: Sprite2D) -> bool: return sprite.texture in map._fissure_art.values())
	_check(holes.size() == 3 and map.has_node("FissureOutline"), "구멍 3칸과 높은 앞 칸의 점선: %d" % holes.size())
	var dots: Dictionary[Vector2i, Array] = map._hidden_fissure_dots(Vector2i(5, 6), line)
	var shared: Vector2 = map.map_to_surface(Vector2i(5, 6)) + Vector2(-8, -4)
	_check(dots.keys() == [Vector2i(5, 7)] and dots[Vector2i(5, 7)].all(func(dot: Vector2) -> bool: return dot.distance_to(shared) > 1.0),
		"점선은 가린 칸에만 있고 갈라진 칸끼리 맞닿은 변에는 없음: %s" % [dots.keys()])
	grid.heights[Vector2i(7, 8)] = 3
	grid.heights[Vector2i(6, 7)] = 1
	var far: Dictionary[Vector2i, Array] = map._hidden_fissure_dots(Vector2i(6, 6), line)
	_check(far.keys() == [Vector2i(7, 8)], "두 칸 앞의 높은 땅이 가려도 비추고, 점은 맨 앞에서 가리는 칸에만 있음: %s" % [far.keys()])
	grid.heights.erase(Vector2i(6, 7))
	grid.heights.erase(Vector2i(7, 8))
	_check(map.get_used_cells() == before and map.surface_to_map(map.map_to_surface(Vector2i(6, 6))) == Vector2i(6, 6),
		"바닥 타일과 입력 판정은 그대로")
	var art: Dictionary[Vector2i, Texture2D] = map._fissure_art.duplicate()
	map.show_grounds(f.actions.get_grounds())
	_check(art.size() == 3 and map._fissure_art == art, "갈라진 칸이 그대로면 그림을 다시 만들지 않음")
	var middle: Image = CombatGroundArt.fissure_image(Vector2i(5, 6), line, grid, 1)
	var last: Image = CombatGroundArt.fissure_image(Vector2i(6, 6), line, grid, 1)
	_check(middle.get_pixel(32, 30) == CombatGroundArt.ABYSS and _alpha(middle, 32, 15) == 1.0, "가운데는 불투명한 구멍")
	# 줄은 (1, 0) 방향이라 오른쪽 아래 변이 다음 칸과 맞닿는다. x 48의 앞 변은 y 23에서 끝난다.
	_check(_alpha(middle, 48, 22) == 1.0 and _alpha(last, 48, 22) < 1.0, "이어진 변은 구멍이 이어지고 끝 칸의 변은 부서진 테두리")
	_check(_alpha(middle, 0, 0) == 0.0 and _alpha(middle, 63, 0) == 0.0, "마름모 밖은 투명")
	grid.heights[Vector2i(6, 6)] = 2
	var raised: Image = CombatGroundArt.fissure_image(Vector2i(6, 6), [Vector2i(6, 6)] as Array[Vector2i], grid, 3)
	var cracks: int = 0
	for y: int in range(CombatGroundArt.TILE.y, raised.get_height()):
		for x: int in range(CombatGroundArt.TILE.x):
			cracks += 1 if raised.get_pixel(x, y) == CombatGroundArt.CRACK else 0
	_check(raised.get_height() == 32 + 3 * CombatGroundArt.STEP and cracks > 8 and cracks < 64, "높은 칸은 앞면을 남기고 금만 그음: %d" % cracks)
	# 맵 끝 칸이라 앞이 바닥이 아니다.
	grid.heights[Vector2i(9, 9)] = -1
	var sunken: Image = CombatGroundArt.fissure_image(Vector2i(9, 9), [Vector2i(9, 9)] as Array[Vector2i], grid, 1)
	var bare: bool = true
	for y: int in range(sunken.get_height()):
		for x: int in range(CombatGroundArt.TILE.x):
			bare = bare and sunken.get_pixel(x, y) != CombatGroundArt.CRACK
	_check(bare, "바닥보다 낮은 칸은 앞면이 없어 금도 없음")
	f.actions.status_clock.end_concentration(f.units[0], "test")
	map.show_grounds(f.actions.get_grounds())
	_check(map._fissure_art.is_empty() and not map.has_node("Fissure") and not map.has_node("FissureOutline"), "집중이 끝나면 구멍 표식이 사라짐")
	map.free()


## 칸 윗면 한 점(칸 단위, 가운데가 0)이 열리는 차례 0..255.
func _turn_at(order: Image, right: float, down: float) -> int:
	return order.get_pixel(clampi(int(32 + (right - down) * 32), 0, 63), clampi(int(16 + (right + down) * 16), 0, 31)).r8


## 이어진 칸들은 가운데에서 끝으로 갈라지는 틈 하나다. 방향과 높이가 달라도 칸 경계에서 끊기지 않는다.
func _test_fissure_order() -> void:
	var f: Fixture = _fixture()
	var grid: CombatGrid = f.actions.grid
	grid.heights[Vector2i(6, 6)] = 2
	for axis: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
		var center: Vector2i = Vector2i(5, 6)
		var line: Array[Vector2i] = CombatGrounds.fissure_line(center, axis)
		var orders: Array[Image] = []
		for cell: Vector2i in line:
			orders.append(CombatGroundArt.fissure_order(cell, line, grid))
			_check(orders[-1].get_size() == CombatGroundArt.fissure_image(cell, line, grid, 1).get_size(), "차례 그림은 구멍 그림과 크기가 같음")
			var hole: Image = CombatGroundArt.fissure_image(cell, line, grid, 1)
			var early: int = 0
			for y: int in range(hole.get_height()):
				for x: int in range(hole.get_width()):
					# 균열에서 먼 옆 꼭짓점의 테두리가 처음부터 떠 있으면 안 된다.
					if hole.get_pixel(x, y).a > 0.0 and (x < 8 or x > 55) and orders[-1].get_pixel(x, y).r8 < CombatGroundArt.OPENING[0] * 255 - 1:
						var end: Vector2 = Vector2((x + 0.5) / 64.0 + (y + 0.5) / 32.0 - 1.0, (y + 0.5) / 32.0 - (x + 0.5) / 64.0)
						early += 1 if absf(end.dot(Vector2(axis.y, axis.x))) > 0.2 else 0
			_check(early == 0, "%s 방향의 %s 칸에서 끝 테두리가 먼저 보이는 텍셀: %d" % [axis, cell, early])
		var gap: int = 0
		var outward: bool = true
		for step: int in range(-4, 5):
			var across: float = step / 10.0
			var near: Vector2 = Vector2(axis) * 0.47 + Vector2(axis.y, axis.x) * across
			var far: Vector2 = -Vector2(axis) * 0.47 + Vector2(axis.y, axis.x) * across
			for index: int in range(2):
				gap = maxi(gap, absi(_turn_at(orders[index], near.x, near.y) - _turn_at(orders[index + 1], far.x, far.y)))
			outward = (outward and _turn_at(orders[0], far.x, far.y) > _turn_at(orders[0], near.x, near.y) - 26
				and _turn_at(orders[2], near.x, near.y) > _turn_at(orders[2], far.x, far.y) - 26)
		_check(gap <= 30, "%s 방향의 틈이 칸 경계에서 이어짐: %d" % [axis, gap])
		var middle: int = 255
		var ends: int = 255
		for step: int in range(-20, 21):
			var side: Vector2 = Vector2(axis.y, axis.x) * step / 50.0
			middle = mini(middle, _turn_at(orders[1], side.x, side.y))
			var tip: Vector2 = Vector2(axis) * 0.45 + side
			ends = mini(ends, _turn_at(orders[2], tip.x, tip.y))
		_check(outward and middle < CombatGroundArt.OPENING[0] * 255 and ends > middle + 30, "%s 방향은 가운데가 먼저 열림: %d, %d" % [axis, middle, ends])
	# 가운데 칸이 막혀 끊어진 줄은 칸마다 따로 갈라진다.
	var broken: Array[Vector2i] = [Vector2i(4, 6), Vector2i(6, 6)]
	_check(CombatGroundArt.fissure_order(broken[0], broken, grid).get_data()
		== CombatGroundArt.fissure_order(broken[0], [broken[0]] as Array[Vector2i], grid).get_data(), "끊어진 줄은 이어진 칸끼리만 틈 하나")
	_check(CombatGroundArt.OPENING[-1] == 1.0 and CombatGroundArt.OPENING.size() == CombatHitEffects.SKILL_FRAME_COUNTS["fissure_open"]
		and CombatGroundArt.CLOSING.size() == CombatHitEffects.SKILL_FRAME_COUNTS["fissure_close"], "다 열리면 바닥 그림과 같고, 단계 수는 효과 프레임 수와 같음")


func _fissure_materials(nodes: Array[Node2D]) -> Array:
	return nodes.filter(func(node: Node2D) -> bool: return node.has_node("Sprite")).map(
		func(node: Node2D) -> Material: return (node.get_node("Sprite") as Sprite2D).material)


## 열리는 동안 표식이 다시 만들어져도 이어지고, 닫힐 때는 규칙이 먼저 끝나고 그림이 잠깐 남았다가 사라진다.
func _test_fissure_shift() -> void:
	var f: Fixture = _fixture()
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(f.actions.grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	f.actions.fissure_shifted.connect(map.shift_fissure)
	f.actions.fissure(f.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	map.show_grounds(f.actions.get_grounds())
	var opening: Array = _fissure_materials(map._ground_markers)
	map.show_grounds(f.actions.get_grounds())
	_check(opening.size() == 3 and _fissure_materials(map._ground_markers) == opening
		and opening.all(func(material: ShaderMaterial) -> bool: return material.get_shader_parameter("progress") == CombatGroundArt.OPENING[0]),
		"열리는 칸은 표식을 다시 만들어도 같은 재질로 이어짐")
	var length: float = CombatGroundArt.OPENING.size() / CombatPresentation.fps(CombatHitEffects.EFFECT_FPS)
	await create_timer(length + 0.1).timeout
	_check(map._fissure_opening.is_empty() and opening.all(func(material: ShaderMaterial) -> bool:
		return material.get_shader_parameter("progress") == 1.0), "다 열리면 구멍 그림 그대로")
	map.show_grounds(f.actions.get_grounds())
	_check(_fissure_materials(map._ground_markers).all(func(material: ShaderMaterial) -> bool:
		return material.shader != CombatGroundArt.SHIFT), "다 열린 뒤의 표식은 보통 재질")
	f.actions.status_clock.end_concentration(f.units[0], "test")
	map.show_grounds(f.actions.get_grounds())
	_check(f.actions.grid.pits.is_empty() and _fissure_materials(map._ground_markers).is_empty()
		and _fissure_materials(map._fissure_closing).size() == 3, "규칙은 바로 닫히고 닫히는 그림만 남음")
	await create_timer(length + 0.1).timeout
	_check(map._fissure_closing.is_empty(), "닫히는 그림도 사라짐")
	map.shift_fissure([Vector2i(5, 6)] as Array[Vector2i], true)
	map._fissure_art[Vector2i(5, 6)] = CombatGroundArt.ANTLION_PIT
	map.shift_fissure([Vector2i(5, 6)] as Array[Vector2i], false)
	map.build_grid(f.actions.grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(map._fissure_opening.is_empty() and map._fissure_closing.is_empty(), "맵을 새로 만들면 움직이던 그림을 치움")
	map.free()


## 장판 기록에 갈라진 대지 칸을 저장하고, 되돌리면 낭떠러지가 같다. 잘못된 기록은 거부한다.
func _test_fissure_save() -> void:
	var f: Fixture = _fixture()
	f.actions.fissure(f.units[0], Vector2i(5, 6), Vector2i.RIGHT)
	var state: Dictionary = f.actions.save_state()
	var unit_data: Dictionary = f.units[0].save_state(f.units)
	_check(CombatActions.is_valid_state(state, 4, Vector2i(10, 10)), "갈라진 대지 저장은 유효")
	var g: Fixture = _fixture()
	g.actions.grid.pits.append(Vector2i(0, 0))
	g.units[0].load_state(unit_data, g.units)
	g.actions.load_state(state)
	_check(_fissures(g).size() == 3 and Vector2i(5, 6) in g.actions.grid.pits and g.actions.grid.pits.size() == 4,
		"되돌리면 낭떠러지 칸이 같음")
	g.actions.status_clock.end_concentration(g.units[0], "test")
	_check(g.actions.grid.pits == [Vector2i(0, 0)], "되돌린 집중이 끝나면 되돌린 칸만 바닥으로 돌아옴")
	for broken_case: Array in [[3, 2, "기간"], [5, 1, "강도"], [4, [1], "진입 기록"]]:
		var broken: Dictionary = state.duplicate(true)
		var entry: Array = broken.grounds.filter(func(saved: Array) -> bool: return saved[2] == "fissure")[0]
		entry[broken_case[0]] = broken_case[1]
		_check(not CombatActions.is_valid_state(broken, 4, Vector2i(10, 10)), "갈라진 대지의 %s가 틀리면 거부" % broken_case[2])


## 전투 스냅샷: 갈라진 대지는 집중 중인 시전자에게만, 개미지옥과 함께 없고, 칸에 살아 있는 유닛이 없다. GameSave 왕복 뒤에도 같다.
func _test_fissure_snapshot_round_trip() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.fissure(mage, Vector2i(5, 6), Vector2i.RIGHT)
	var progress: CombatActProgress = CombatActProgress.new(9)
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = f.units.map(func(unit: CombatUnit) -> Array: return [unit.kind, unit.is_ally])
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta
	var state: Dictionary = CombatSnapshot.capture_combat(progress, false, f.actions, loot, f.units, f.turns, mage)
	_check(CombatSnapshot.is_valid_combat(state, 9, lookup, loot), "갈라진 대지가 든 스냅샷 검증 통과")
	var orphan: Dictionary = state.duplicate(true)
	orphan.units[0].concentration_turns = 0
	_check(not CombatSnapshot.is_valid_combat(orphan, 9, lookup, loot), "집중하지 않는 시전자의 갈라진 대지는 거부")
	var both: Dictionary = state.duplicate(true)
	both.grounds.append([0, Vector2i(8, 8), "antlion", 1, [], CombatGrounds.ESCAPE_DC])
	_check(not CombatSnapshot.is_valid_combat(both, 9, lookup, loot), "한 시전자의 개미지옥과 갈라진 대지가 함께 있으면 거부")
	var standing: Dictionary = state.duplicate(true)
	standing.units[2].cell = Vector2i(5, 6)
	_check(not CombatSnapshot.is_valid_combat(standing, 9, lookup, loot), "낭떠러지 칸에 살아 있는 유닛이 서 있으면 거부")
	_check(GameSave.FORMAT_VERSION >= 24, "갈라진 대지 저장은 형식 24부터")
	var previous_path: String = GameSave.path
	GameSave.path = "user://test_mage_fissure_save_%d.bin" % OS.get_process_id()
	_check(GameSave.write(1, 1, CombatSnapshot.capture_sections(state, CombatUnitDefinitions.default_party(), false)) == OK,
		"GameSave 쓰기")
	var loaded: Dictionary = GameSave.read()
	GameSave.delete()
	GameSave.path = previous_path
	_check(not loaded.is_empty() and CombatSnapshot.is_valid_combat(loaded.sections.combat, 9, lookup, loot), "GameSave 읽기와 검증")
	var r: Fixture = _fixture()
	CombatSnapshot.apply_combat(loaded.sections.combat, CombatActProgress.new(9), CombatLoot.new(), r.units, r.actions, r.turns,
		func(_saved: Dictionary) -> CombatUnit: return null, func() -> void: pass)
	_check(r.units[0].concentration_turns == 3 and r.units[0].spell_slots == 2 and _fissures(r).size() == 3
		and r.actions.grid.pits.size() == 3, "이어하기 복원 뒤 집중·슬롯·낭떠러지가 같음")


## 바위 썰매 조준: 행동·마법 슬롯 1, 고를 수 있는 칸은 살아 있는 아군(본인 포함)뿐, 목적지는 걸어서 4칸 안의 빈 칸.
func _test_rock_sled_aim() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	_check(CombatActionRules.belongs_to(mage, "rock_sled") and not CombatActionRules.belongs_to(warrior, "rock_sled"),
		"바위 썰매는 마법사 스킬")
	_check(CombatActionRules.resource_of("rock_sled") == CombatUnit.TurnResource.ACTION
		and CombatActionRules.uses_left(mage, "rock_sled") == CombatActionRules.SPELL_SLOTS, "행동, 마법 슬롯을 씀")
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "rock_sled")
	_check(cells.size() == 2 and Vector2i(3, 4) in cells and Vector2i(3, 7) in cells, "고를 수 있는 칸은 본인과 아군뿐: " + str(cells))
	var far: Array[Vector2i] = f.actions.rock_sled_destinations(warrior)
	_check(Vector2i(7, 7) in far and Vector2i(8, 7) not in far and Vector2i(3, 7) not in far, "걸어서 4칸까지, 제자리는 빠짐")
	# 마법사(3,4)가 선 칸만 남기고 그 줄을 막으면, 지나갈 수 없어 너머의 (3,3)에 닿지 못한다.
	for x: int in range(10):
		if x != 3:
			f.actions.grid.blocked_cells.append(Vector2i(x, 4))
	var behind: Array[Vector2i] = f.actions.rock_sled_destinations(warrior)
	_check(Vector2i(3, 4) not in behind and Vector2i(3, 3) not in behind and Vector2i(3, 5) in behind,
		"다른 유닛 칸은 지나가거나 멈출 수 없음")
	mage.cell = Vector2i(0, 9)
	_check(Vector2i(3, 3) in f.actions.rock_sled_destinations(warrior), "유닛이 비키면 그 칸을 지나 4칸째에 닿음")
	mage.cell = Vector2i(3, 4)
	f.actions.grid.blocked_cells.clear()
	for ridge: Vector2i in [Vector2i(4, 6), Vector2i(4, 7), Vector2i(4, 8)]:
		f.actions.grid.heights[ridge] = 2
	var walled: Array[Vector2i] = f.actions.rock_sled_destinations(warrior)
	_check(Vector2i(4, 7) not in walled and Vector2i(7, 7) not in walled and Vector2i(6, 7) in walled,
		"높이 차 2인 칸은 오르지 못하고 돌아가는 길로 4칸을 셈")
	for side: Vector2i in CombatGrid.surrounding_cells(warrior.cell):
		f.actions.grid.heights[side] = 2
	_check(f.actions.rock_sled_destinations(warrior).is_empty()
		and Vector2i(3, 7) not in f.actions.aim_cells(mage, "rock_sled")
		and Vector2i(3, 4) in f.actions.aim_cells(mage, "rock_sled"), "갈 칸이 없는 아군은 고를 수 없음")
	f.actions.grid.heights.clear()
	var g: Fixture = _fixture()
	g.units[0].concentration_turns = 1
	_check(not g.actions.can_use(g.units[0], "rock_sled")
		and g.actions.unavailable_reason(g.units[0], "rock_sled") == "집중 중에는 쓸 수 없음", "집중 중에는 쓸 수 없음")
	var h: Fixture = _fixture()
	h.units[0].spell_slots = 0
	_check(not h.actions.can_use(h.units[0], "rock_sled")
		and h.actions.unavailable_reason(h.units[0], "rock_sled") == "마법 슬롯을 모두 씀", "슬롯이 없으면 쓸 수 없음")
	var w: Fixture = _fixture()
	w.actions.grid.water_cells.append(w.units[0].cell)
	_check(w.actions.aim_cells(w.units[0], "rock_sled").is_empty() and not w.actions.can_use(w.units[0], "rock_sled"),
		"마법사가 물 위에 있으면 쓸 수 없음")
	_check("거리 제한 없음" in CombatActionRules.range_text(mage, "rock_sled"), "호버 사거리 줄")


## 바위 썰매 실행: 대상의 이동력을 쓰지 않고, 기회 공격·개미지옥 탈출 판정 없이 옮기며, 돌갑옷은 남는다.
## 마법사 본인에게 써도 집중을 시작하지 않는다.
func _test_rock_sled_cast() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(2, 7)
	warrior.stone_armored = true
	f.actions.grounds.place_antlion(mage, Vector2i(3, 7))
	var steps: int = warrior.movement_left
	f.actions.dice = _dice([], [])
	var command: CombatActions.Command = CombatActions.Command.new()
	command.kind = CombatActions.Command.Kind.AIM
	command.action = "rock_sled"
	command.cell = Vector2i(3, 7)
	command.destination = Vector2i(6, 8)
	_check(await f.actions.execute_command(mage, command) and warrior.cell == Vector2i(6, 8), "아군을 목적지로 옮김")
	_check(warrior.movement_left == steps and warrior.stone_armored, "대상의 이동력은 그대로이고 돌갑옷도 남음")
	_check(enemy.reaction_left == 1 and warrior.hit_points == warrior.get_max_hit_points(), "주변 적의 기회 공격 없음")
	_check(not f.logs.any(func(line: String) -> bool: return "탈출" in line), "개미지옥 탈출 판정 없음")
	_check(mage.action_left == 0 and mage.spell_slots == CombatActionRules.SPELL_SLOTS - 1 and mage.concentration_turns == 0,
		"행동 1과 마법 슬롯 1을 쓰고 집중은 시작하지 않음")
	_check(f.logs.any(func(line: String) -> bool: return "바위 썰매" in line and "마법 슬롯 2칸 남음" in line), "로그에 남은 슬롯")
	_check(not f.actions.can_use(mage, "rock_sled"), "행동을 써서 이번 턴에는 다시 못 씀")
	_check(not await f.actions.rock_sled(mage, Vector2i(6, 8), Vector2i(6, 9)), "행동이 없으면 실행하지 않음")
	var g: Fixture = _fixture()
	var self_mage: CombatUnit = g.units[0]
	var walk: int = self_mage.movement_left
	g.actions.dice = _dice([], [])
	_check(not await g.actions.rock_sled(self_mage, Vector2i(3, 4), Vector2i(9, 9)), "4칸 밖 목적지는 거부")
	_check(not await g.actions.rock_sled(self_mage, Vector2i(5, 4), Vector2i(5, 5)), "적은 옮길 수 없음")
	_check(await g.actions.rock_sled(self_mage, Vector2i(3, 4), Vector2i(1, 3)) and self_mage.cell == Vector2i(1, 3)
		and self_mage.movement_left == walk and self_mage.concentration_turns == 0,
		"본인에게 쓰면 이동력 소모·집중 없이 옮겨짐")


## 바위 썰매와 기름: 출발 칸·지나는 칸·도착 칸 모두 미끌거림을 굴리지 않는다.
func _test_rock_sled_grounds() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	_check(f.actions.create_oil(mage, Vector2i(3, 8)) and f.actions.grounds.oil_at(Vector2i(3, 7)) != null
		and f.actions.grounds.oil_at(Vector2i(3, 9)) != null, "출발 칸과 도착 칸에 기름")
	f.actions.dice = _dice([], [])
	_check(await f.actions.rock_sled(mage, Vector2i(3, 7), Vector2i(3, 9)) and warrior.cell == Vector2i(3, 9)
		and not warrior.fallen and not warrior.oil_slipped, "기름 칸을 떠나고 들어가도 미끌거림 없음")
	_check(not f.logs.any(func(line: String) -> bool: return "미끌거림" in line), "미끌거림 굴림 로그 없음")
	# 개발 결정(#954): 도착 칸의 불 장판은 다른 이동처럼 적용하고, 넘어진 대상은 넘어진 채로 옮긴다.
	f = _fixture()
	mage = f.units[0]
	warrior = f.units[1]
	f.actions.status_clock.apply_fallen(warrior)
	_check(f.actions.create_ground(mage, Vector2i(3, 9), "burn"), "도착 칸에 불 장판")
	f.actions.dice = _dice([], []).then_seeded()
	_check(await f.actions.rock_sled(mage, Vector2i(3, 7), Vector2i(3, 9)) and warrior.cell == Vector2i(3, 9)
		and warrior.get_status_count("burn") > 0 and warrior.fallen, "불 칸 도착은 화상, 넘어짐은 그대로")
	# 시전 알림을 받은 쪽이 전투를 다시 시작하면 옛 경로로 대상을 옮기지 않는다.
	f = _fixture()
	mage = f.units[0]
	warrior = f.units[1]
	var reset: Array[bool] = [false]
	var callback: Callable = func() -> void:
		if reset[0]:
			return
		reset[0] = true
		f.actions.initialize(f.units, f.turns)
		warrior.cell = Vector2i(8, 8)
	f.actions.changed.connect(callback)
	f.actions.dice = _dice([], [])
	await f.actions.rock_sled(mage, Vector2i(3, 7), Vector2i(3, 9))
	f.actions.changed.disconnect(callback)
	_check(reset[0] and warrior.cell == Vector2i(8, 8), "새 전투가 시작되면 옛 경로로 옮기지 않음: %s" % warrior.cell)


## 바위 썰매 조준 흐름: 아군 칸 → 목적지 칸(길 미리보기) → 같은 목적지를 다시 누르면 명령.
func _test_rock_sled_preview() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "rock_sled")
	var idle: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check("옮길 아군" in idle.target_note and Vector2i(3, 7) in idle.action_range_cells, "고르기 전에는 사용법과 아군 칸: " + idle.target_note)
	_check(selection.choose_aim(mage, f.actions, Vector2i(5, 4)).is_empty(), "적 칸은 미리보기만")
	_check("옮길 아군" in selection.build_preview(mage, f.actions, f.units).target_note, "적 칸을 눌러도 사용법 그대로")
	_check(selection.choose_aim(mage, f.actions, Vector2i(3, 7)).is_empty(), "아군 클릭은 대상 고르기")
	var picked: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(Vector2i(6, 8) in picked.movement_cells and Vector2i(8, 7) not in picked.movement_cells
		and "대상: " in picked.target_note, "갈 수 있는 칸을 이동 색으로 보임: " + picked.target_note)
	_check(selection.choose_aim(mage, f.actions, Vector2i(6, 8)).is_empty(), "목적지 첫 클릭은 미리보기")
	var routed: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(routed.origin == Vector2i(3, 7) and routed.path.size() == 3 and routed.path[-1] == Vector2i(6, 8)
		and "3칸 이동" in routed.target_note, "대상 칸에서 목적지까지 길을 보임: " + routed.target_note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(6, 8))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "rock_sled"
		and command.cell == Vector2i(3, 7) and command.destination == Vector2i(6, 8), "같은 목적지 재클릭은 AIM 명령")
	_check(selection.choose_aim(mage, f.actions, Vector2i(3, 7)).is_empty()
		and selection.choose_aim(mage, f.actions, Vector2i(3, 4)).is_empty()
		and selection.build_preview(mage, f.actions, f.units).path.is_empty(), "목적지가 아닌 아군 칸을 누르면 대상을 바꿈")


## 마법사가 (4, 6)에 돌멩이 요정을 부른 fixture. 부른 요정을 돌려준다.
func _summon(f: Fixture, cell: Vector2i = Vector2i(4, 6)) -> CombatUnit:
	var before: int = f.units.size()
	_check(f.actions.summon_stone_fairy(f.units[0], cell), "돌멩이 요정 소환: %s" % cell)
	_check(f.units.size() == before + 1, "소환하면 전투 유닛이 하나 늘어남")
	var fairy: CombatUnit = f.units.back()
	_created.append(fairy)
	return fairy


## 돌멩이 요정: 보조 행동·슬롯 0·전투마다 1회, 마법사 스킬, 같은 턴에 행동과 함께 쓸 수 있음, 동시에 1마리.
func _test_stone_fairy_summon() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	_check(CombatActionRules.belongs_to(mage, "stone_fairy") and not CombatActionRules.belongs_to(warrior, "stone_fairy"),
		"돌멩이 요정은 마법사 스킬")
	_check(CombatActionRules.resource_of("stone_fairy") == CombatUnit.TurnResource.BONUS_ACTION
		and CombatActionRules.uses_left(mage, "stone_fairy") == 1, "보조 행동, 전투마다 1회")
	var fairy: CombatUnit = _summon(f)
	_check(fairy.kind == CombatUnit.Kind.STONE_FAIRY and fairy.is_ally and fairy.is_summon() and fairy.cell == Vector2i(4, 6)
		and fairy.hit_points == 10, "빈 땅 칸에 HP 10의 아군 소환수")
	_check(mage.bonus_action_left == 0 and mage.action_left == 1 and mage.spell_slots == 3 and mage.stone_fairy_left == 0,
		"보조 행동 1과 횟수 1을 쓰고 행동·마법 슬롯은 그대로")
	mage.bonus_action_left = 1
	_check(not f.actions.can_use(mage, "stone_fairy")
		and f.actions.unavailable_reason(mage, "stone_fairy") == "이번 전투의 횟수를 모두 씀", "전투마다 1회")
	mage.stone_fairy_left = 1
	_check(f.actions.stone_fairy_reason(mage, Vector2i(2, 4)) == "돌멩이 요정은 동시에 1마리"
		and f.actions.aim_cells(mage, "stone_fairy").is_empty(), "살아 있는 요정이 있으면 더 부를 수 없음")
	mage.begin_stage(false)
	_check(mage.stone_fairy_left == 1, "다음 전투에 1회로 회복")
	var g: Fixture = _fixture()
	g.units[0].concentration_turns = 1
	_check(not g.actions.can_use(g.units[0], "stone_fairy"), "집중 중에는 쓸 수 없음")
	var h: Fixture = _fixture()
	h.actions.grid.water_cells.append(h.units[0].cell)
	_check(h.actions.aim_cells(h.units[0], "stone_fairy").is_empty()
		and h.actions.stone_fairy_reason(h.units[0], Vector2i(4, 6)) == "물 위에서는 쓸 수 없음", "물 위에서는 쓸 수 없음")
	var w: Fixture = _fixture()
	_summon(w, Vector2i(2, 6))
	_check(w.actions.antlion(w.units[0], Vector2i(5, 5)) and w.units[0].concentration_turns > 0,
		"같은 턴에 부른 뒤 집중 스킬(행동)을 쓸 수 있음")


## 칸: 사거리 1~3, 시전자와 높이 차 1 이하, 빈 땅(유닛·벽·오브젝트·낭떠러지·물 칸 불가).
func _test_stone_fairy_aim() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "stone_fairy")
	_check(Vector2i(3, 5) in cells and Vector2i(6, 7) in cells and Vector2i(3, 4) not in cells and Vector2i(3, 8) not in cells,
		"사거리 1~3(대각선 포함): 발밑과 4칸은 제외")
	_check(Vector2i(5, 4) not in cells and f.actions.stone_fairy_reason(mage, Vector2i(5, 4)) == "빈 땅 칸이 아님",
		"유닛이 있는 칸은 불가")
	f.actions.grid.heights[Vector2i(3, 6)] = 2
	f.actions.grid.pits.append(Vector2i(2, 5))
	f.actions.grid.water_cells.append(Vector2i(4, 5))
	f.actions.create_prop(Vector2i(2, 4), "crate")
	_check(f.actions.stone_fairy_reason(mage, Vector2i(3, 6)) == "시전자 칸과 높이 차가 1보다 큼", "높이 차 2는 불가")
	for cell: Vector2i in [Vector2i(2, 5), Vector2i(4, 5), Vector2i(2, 4)]:
		_check(cell not in f.actions.aim_cells(mage, "stone_fairy"), "낭떠러지·물·오브젝트 칸은 불가: %s" % cell)
	_check(not f.actions.summon_stone_fairy(mage, Vector2i(3, 6)) and mage.stone_fairy_left == 1, "고를 수 없는 칸이면 쓰지 않음")


## 수치: HP 10, AC 5, 이동력 3, 근접 힘 d4, 기회 공격 가능. 레벨·장비와 무관하고 동작은 이동·기본 공격·기회 공격뿐이다.
func _test_stone_fairy_stats() -> void:
	var f: Fixture = _fixture()
	var fairy: CombatUnit = _summon(f)
	fairy.dice_level = 3
	_check(fairy.get_max_hit_points() == 10 and fairy.get_armor_class() == 5 and fairy.get_movement() == 3
		and fairy.get_attack_range() == 1 and fairy.get_ability_sides(CombatUnit.Ability.STRENGTH) == 4
		and fairy.get_attack_ability() == CombatUnit.Ability.STRENGTH and fairy.get_attack_bonus() == 0
		and fairy.get_damage_bonus() == 0 and fairy.hit_points == 10, "HP 10·AC 5·이동력 3·근접 힘 d4, 레벨 무관")
	fairy.dice_level = 0
	_check(fairy.get_display_name() == "돌멩이 요정" and fairy.get_art_id() == "stone_fairy", "이름과 그림")
	for action: String in ["attack", "opportunity"]:
		_check(CombatActionRules.belongs_to(fairy, action), "요정의 동작: %s" % action)
	for action: String in ["jump", "shove", "potion", "oil_bottle", "counter", "stone_fairy", "keystone", "sweep"]:
		_check(not CombatActionRules.belongs_to(fairy, action), "요정에게 없는 동작: %s" % action)
	_check(f.actions.can_target(fairy, f.units[2], "attack") == false, "주변이 아닌 적은 공격할 수 없음")
	f.units[2].cell = Vector2i(5, 6)
	_check(f.actions.can_target(fairy, f.units[2], "attack"), "주변의 적을 근접 공격")
	f.units[2].cell = Vector2i(5, 7)
	_check(f.actions.can_target(fairy, f.units[2], "attack"), "대각선 적도 근접 공격(주변 8칸)")


func _test_stone_fairy_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "stone_fairy")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("돌멩이 요정 · 보조 행동 1" in idle, "고르기 전에는 사용법: " + idle)
	_check(selection.choose_aim(mage, f.actions, Vector2i(4, 6)).is_empty(), "첫 클릭은 미리보기")
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(4, 6))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "stone_fairy", "같은 칸 재클릭은 AIM 명령")
	var details: String = CombatActionRules.details(mage, "stone_fairy")
	_check("사거리: 1~3칸의 빈 땅" in details and "HP 10" in details, "호버 설명: " + details)


## 턴 순서: 마법사 바로 뒤에 들어가 같은 묶음이 되고, 부른 라운드에도 조종한다. 마법사가 집중 중이어도 움직인다.
func _test_stone_fairy_turns() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var fairy: CombatUnit = _summon(f)
	_check(f.turns.ordered_units.find(fairy) == f.turns.ordered_units.find(mage) + 1
		and fairy in f.turns.get_current_group(), "마법사 바로 뒤, 같은 턴 묶음")
	_check(not f.turns.is_turn_finished(fairy) and f.turns.select_unit(fairy) and f.turns.current_unit == fairy,
		"부른 라운드에 Tab으로 고를 수 있음")
	_check(fairy.movement_left == 3 and fairy.action_left == 1 and fairy.reaction_left == 1, "부른 라운드의 턴 자원")
	mage.concentration_turns = 2
	f.actions.dice = _dice([], [])
	_check(await f.actions.move_to(fairy, Vector2i(4, 8)) and fairy.cell == Vector2i(4, 8) and fairy.movement_left == 1,
		"마법사가 집중 중이어도 요정은 움직임")
	var g: Fixture = _fixture()
	g.units[0].action_left = 0
	var second: CombatUnit = _summon(g)
	g.turns.end_turn()
	_check(g.turns.current_unit in [g.units[1], second] and not g.turns.is_turn_finished(second), "마법사가 턴을 끝내도 요정 차례가 남음")


## 승패 판정에서 빠지고, 전투가 끝나면 사라진다. 요정이 쓰러지면 사라지고, 마법사가 쓰러져도 요정은 남는다.
func _test_stone_fairy_outcome() -> void:
	var f: Fixture = _fixture()
	var fairy: CombatUnit = _summon(f)
	f.actions.incapacitate(f.units[0])
	_check(fairy.hit_points == 10 and fairy in f.turns.ordered_units, "마법사가 쓰러져도 요정은 남음")
	f.actions.incapacitate(f.units[1])
	_check(f.actions.is_over() and not f.actions.is_victory(), "파티가 모두 쓰러지면 요정이 남아도 패배")
	_check(fairy.hit_points == 0 and not fairy.visible and fairy not in f.turns.ordered_units, "전투가 끝나면 요정이 사라짐")
	var g: Fixture = _fixture()
	var won: CombatUnit = _summon(g)
	g.actions.incapacitate(g.units[2])
	g.actions.incapacitate(g.units[3])
	_check(g.actions.is_over() and g.actions.is_victory() and won.hit_points == 0 and not won.visible, "승리해도 요정은 사라짐")
	var q: Fixture = _fixture()
	var quitter: CombatUnit = _summon(q)
	var knocked: Array[CombatUnit] = []
	q.actions.resolution.downed.connect(knocked.append)
	q.actions.give_up()
	_check(q.actions.is_over() and quitter.hit_points == 0 and not quitter.visible and quitter not in knocked,
		"전투 포기: 요정은 전투 불능 연출 없이 사라짐")
	var h: Fixture = _fixture()
	var downed: CombatUnit = _summon(h)
	h.actions.incapacitate(downed)
	_check(not h.actions.is_over() and downed not in h.turns.ordered_units, "요정이 쓰러지면 판에서 빠지고 전투는 이어짐")
	h.units[0].bonus_action_left = 1
	_check(not h.actions.can_use(h.units[0], "stone_fairy"), "사라진 뒤에도 그 전투에서 다시 부를 수 없음")
	var item: Dictionary = {"id": "healing_potion"}
	h.actions.floor_loot.drop(Vector2i(5, 6), item)
	var picker: CombatUnit = _summon(_fixture())
	picker.cell = Vector2i(5, 6)
	h.actions.resolution.pick_up(picker)
	_check(not h.actions.floor_loot.item_at(Vector2i(5, 6)).is_empty(), "요정은 바닥 아이템을 줍지 않음")


## 저장: 요정은 파티 뒤의 유닛으로 저장되고 마법사의 남은 횟수와 함께 되돌린다. 잘못된 저장은 거부한다.
func _test_stone_fairy_save() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var fairy: CombatUnit = _summon(f)
	fairy.hit_points = 7
	var progress: CombatActProgress = CombatActProgress.new(9)
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = f.units.slice(0, 4).map(func(unit: CombatUnit) -> Array: return [unit.kind, unit.is_ally])
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta
	var state: Dictionary = CombatSnapshot.capture_combat(progress, false, f.actions, loot, f.units, f.turns, mage)
	_check(CombatSnapshot.is_valid_combat(state, 9, lookup, loot), "요정이 든 스냅샷 검증 통과")
	var r: Fixture = _fixture()
	var spawned: Array[CombatUnit] = []
	CombatSnapshot.apply_combat(state, CombatActProgress.new(9), CombatLoot.new(), r.units, r.actions, r.turns,
		func(saved: Dictionary) -> CombatUnit:
			var unit: CombatUnit = CombatUnit.new()
			unit.kind = saved.kind
			unit.is_ally = saved.ally
			spawned.append(unit)
			_created.append(unit)
			return unit,
		func() -> void: pass)
	var restored: CombatUnit = r.units.back()
	_check(spawned.size() == 1 and restored.is_summon() and restored.hit_points == 7 and restored.cell == Vector2i(4, 6)
		and r.units[0].stone_fairy_left == 0 and r.turns.ordered_units.find(restored) == r.turns.ordered_units.find(r.units[0]) + 1,
		"이어하기 복원 뒤 요정·HP·순서·남은 횟수가 같음")
	var no_mage: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	no_mage.map_size = meta.map_size
	no_mage.identities = [[CombatUnit.Kind.WARRIOR, true], [CombatUnit.Kind.WARRIOR, true]] + meta.identities.slice(2)
	var swapped: Dictionary = state.duplicate(true)
	swapped.units[0].kind = CombatUnit.Kind.WARRIOR
	_check(not CombatSnapshot.is_valid_combat(swapped, 9, func(_index: int) -> CombatSnapshot.StageMeta: return no_mage, loot),
		"마법사가 없는 파티의 요정은 거부")
	var refunded: Dictionary = state.duplicate(true)
	refunded.units[0].stone_fairy_left = 1
	_check(not CombatSnapshot.is_valid_combat(refunded, 9, lookup, loot), "요정이 있는데 마법사의 남은 횟수가 1이면 거부")
	var two: Dictionary = state.duplicate(true)
	var copy: Dictionary = two.units[4].duplicate(true)
	copy.cell = Vector2i(6, 6)
	copy.start_cell = Vector2i(6, 6)
	two.units.append(copy)
	two.turns.order.append(5)
	_check(not CombatSnapshot.is_valid_combat(two, 9, lookup, loot), "요정 두 마리는 거부")
	var armed: Dictionary = state.duplicate(true)
	armed.units[4].potions = ["healing_potion"]
	_check(not CombatSnapshot.is_valid_combat(armed, 9, lookup, loot), "요정의 물약 칸은 거부")
	var enemy: Dictionary = state.duplicate(true)
	enemy.units[4].ally = false
	_check(not CombatSnapshot.is_valid_combat(enemy, 9, lookup, loot), "적 편 요정은 거부")
	var shown: Dictionary = state.duplicate(true)
	shown.last_ally = 4
	_check(not CombatSnapshot.is_valid_combat(shown, 9, lookup, loot), "마지막 아군이 요정이면 거부")
	var too_many: Dictionary = mage.save_state(f.units)
	too_many.stone_fairy_left = 2
	_check(not CombatUnit.is_valid_state(too_many, 5, Vector2i(10, 10)), "남은 횟수 2는 거부")


## 기회 공격 순서 fixture: 전사(3,7)와 요정(4,6) 사이 (4,7)의 적 야만인이 (5,8)로 한 칸 걸어 둘의 주변에서 함께 출발한다.
## 한 걸음이라 넘긴 유닛에게 다음 걸음에서 다시 묻지 않는다.
func _opportunity_fixture(mage_initiative: int, warrior_initiative: int) -> Fixture:
	var f: Fixture = _fixture()
	f.units[0].initiative_roll = mage_initiative
	f.units[1].initiative_roll = warrior_initiative
	_summon(f)
	f.units[2].cell = Vector2i(4, 7)
	f.turns.current_unit = f.units[2]
	return f


func _opportunity_logs(f: Fixture) -> Array[String]:
	var lines: Array[String] = []
	for line: String in f.logs:
		if "기회 공격: " in line:
			lines.append(line)
	return lines


## #1025: 한 이동에서 둘이 함께 조건을 맞으면 이니셔티브 순서로 하나씩 묻고 각자 1번씩 기회 공격한다. 요정은 마법사 자리를 따른다.
func _test_opportunity_order() -> void:
	var f: Fixture = _opportunity_fixture(6, 3)
	var fairy: CombatUnit = f.units[4]
	var enemy: CombatUnit = f.units[2]
	f.actions.replay_answers = [true, true]
	# 요정(마법사 이니셔티브 6) 먼저: 힘 d4 명중 4·피해 2, 다음 전사: 힘 d20 빗나감 1.
	f.actions.dice = _dice([4, 2, 1], [4, 4, 20])
	_check(await f.actions.move_to(enemy, Vector2i(5, 8)) and enemy.cell == Vector2i(5, 8), "기회 공격을 버티고 이동을 마침")
	_check(_opportunity_logs(f) == ["돌멩이 요정 기회 공격: 사용", "아군 전사 기회 공격: 사용"],
		"마법사가 빠르면 요정이 먼저: " + str(_opportunity_logs(f)))
	_check(fairy.reaction_left == 0 and f.units[1].reaction_left == 0, "둘 다 각자의 반응을 씀")
	var g: Fixture = _opportunity_fixture(2, 7)
	g.actions.replay_answers = [false, true]
	# 전사(7)가 먼저 묻고 넘김, 요정은 명중 4·피해 3.
	g.actions.dice = _dice([4, 3], [4, 4])
	_check(await g.actions.move_to(g.units[2], Vector2i(5, 8)), "이동")
	_check(_opportunity_logs(g) == ["아군 전사 기회 공격: 넘기기", "돌멩이 요정 기회 공격: 사용"],
		"전사가 빠르면 전사부터 묻고, 넘겨도 다음 유닛에게 묻는다: " + str(_opportunity_logs(g)))
	_check(g.units[1].reaction_left == 1 and g.units[4].reaction_left == 0, "넘긴 유닛의 반응은 남음")
	_check(g.units[2].hit_points == g.units[2].get_max_hit_points() - 3, "요정의 피해는 힘 d4 눈")
	var tie: Fixture = _opportunity_fixture(5, 5)
	var trio: Array[CombatUnit] = [tie.units[1], tie.units[4], tie.units[0]]
	_check(tie.actions.initiative_order(trio) == [tie.units[0], tie.units[4], tie.units[1]],
		"이니셔티브가 같으면 요정은 마법사 바로 뒤")
	var prompts: Array[String] = []
	var h: Fixture = _opportunity_fixture(6, 3)
	var answer: Callable = func(_kind: String, prompt: String) -> void:
		prompts.append(prompt)
		h.actions.resolve_reaction.call_deferred(false)
	h.actions.reaction_requested.connect(answer)
	h.actions.dice = _dice([], [])
	_check(await h.actions.move_to(h.units[2], Vector2i(5, 8)) and prompts.size() == 2, "확인 창이 유닛마다 하나씩 뜸")
	h.actions.reaction_requested.disconnect(answer)
	_check(prompts.size() == 2 and prompts[0].begins_with("돌멩이 요정의 기회 공격") and prompts[1].begins_with("아군 전사의 기회 공격"),
		"창마다 누구의 기회 공격인지 적음: " + str(prompts))


## #1025: 적이 소환수를 향해 이동하면 요정은 반응하지 않고, 떠나는 전사만 기회 공격한다. 요정 곁을 떠날 때 요정이 공격한다.
func _test_opportunity_toward_summon() -> void:
	var f: Fixture = _fixture()
	var fairy: CombatUnit = _summon(f, Vector2i(5, 6))
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(3, 6)
	f.turns.current_unit = enemy
	f.actions.replay_answers = [true]
	f.actions.dice = _dice([1], [20])
	_check(await f.actions.move_to(enemy, Vector2i(4, 6)) and enemy.cell == Vector2i(4, 6), "적이 요정 쪽으로 이동")
	_check(_opportunity_logs(f) == ["아군 전사 기회 공격: 사용"] and fairy.reaction_left == 1,
		"다가오는 적에게 요정은 반응하지 않음: " + str(_opportunity_logs(f)))
	enemy.movement_left = 4
	f.actions.replay_answers = [true]
	f.actions.dice = _dice([4, 1], [4, 4])
	_check(await f.actions.move_to(enemy, Vector2i(6, 5)), "적이 요정 곁을 떠남")
	_check(_opportunity_logs(f).size() == 2 and _opportunity_logs(f)[1] == "돌멩이 요정 기회 공격: 사용"
		and fairy.reaction_left == 0, "떠날 때 요정이 기회 공격")


## #1025: 앞선 기회 공격이 명중해 이동 정지(괴력의 사내)로 멈추면 남은 유닛은 묻지 않고 반응도 쓰지 않는다.
func _test_opportunity_after_stop() -> void:
	var f: Fixture = _opportunity_fixture(2, 7)
	f.actions.replay_answers = [true]
	# 전사 명중 19·피해 1 → 괴력의 사내로 이동 정지.
	f.actions.dice = _dice([19, 1], [20, 20])
	_check(await f.actions.move_to(f.units[2], Vector2i(5, 8)), "이동 시도")
	_check(f.units[2].cell == Vector2i(4, 7) and f.units[2].movement_left == 0, "명중하면 이동 정지")
	_check(_opportunity_logs(f) == ["아군 전사 기회 공격: 사용"] and f.units[4].reaction_left == 1
		and f.actions.replay_answers.is_empty(), "요정은 묻지 않고 반응을 쓰지 않음: " + str(_opportunity_logs(f)))
