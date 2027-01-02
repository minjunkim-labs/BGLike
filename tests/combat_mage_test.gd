extends SceneTree
## 마법사 1단계(#946): 수치, 기본 공격 쐐기돌(곡사·사거리·피해식·불리·대상 제한·오브젝트), 피해 유형 필드, 직업 목록.
## 2단계(#947): 바위벽 세우기(칸 조건·동시 2개·막힘·엄폐), 기본 공격으로 부수기, 같은 스킬로 해제(보조 행동·미리보기).
## #1226: 전투마다 슬롯 1칸 회복, 바위벽 내구도(솜씨 면 수)와 강화(3개), 자기 개미지옥 면역, 물 위 시전.
## 마법사 3단계(#949, #1227): 마법 슬롯, 개미지옥(조준·범위·이동력 반감·탈출·명중 불리·늘리기), 모래폭풍, 두 우물, 집중(끝내는 동작·끝나는 때), 저장.
## 모래갑옷(#951): 보조 행동·전투마다 2회, 아군(본인 포함) AC +1~3(의지), 중첩 없음, 스스로 이동하면 해제·강제 이동은 유지, 저장.
## 바위 썰매(#954): 행동·마법 슬롯 1, 아군(본인 포함)·거리 제한 없음, 걸어서 5칸 안의 빈 칸, 이동력·기회 공격·장판 이탈 판정 없음,
## 모래갑옷 유지, 본인에게 써도 집중 없음, 대상·목적지 두 단계 조준.
## 돌멩이 요정(#955): 보조 행동·전투마다 1회, 칸 조건, 마법사 바로 뒤 같은 묶음, 고정 수치·근접 공격만, 승패 제외,
## 전투가 끝나거나 쓰러지면 사라짐, 마법사가 쓰러져도 남음, 저장. 기회 공격이 여럿이면 이니셔티브 순서로 하나씩(#1025).
## 바닥 그림: 개미지옥 구덩이의 가운데 되짚기.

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
	_test_mana_potion()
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
	await _test_three_walls()
	_test_skills_on_water()
	_test_spell_slots()
	_test_antlion_aim()
	_test_antlion_preview_note()
	await _test_antlion_movement()
	await _test_antlion_enemy_detour()
	_test_antlion_attack_disadvantage()
	await _test_own_antlion()
	await _test_concentration_breaks()
	_test_two_wells()
	_test_extend_antlion()
	_test_sandstorm_damage()
	_test_sandstorm_kill_log()
	await _test_concentration_panel()
	_test_sandstorm_preview_note()
	_test_concentration_ends()
	_test_concentration_and_dismiss()
	_test_antlion_save()
	_test_antlion_snapshot_round_trip()
	_test_stone_armor_cast()
	_test_stone_armor_preview_note()
	await _test_stone_armor_movement()
	_test_stone_armor_save()
	_test_antlion_art_center()
	await _test_crust_wave_rules()
	await _test_crust_wave_push()
	await _test_crust_wave_blockers()
	await _test_crust_wave_falls()
	await _test_crust_wave_restart()
	await _test_crust_wave_selection()
	_test_crust_wave_save()
	_test_rock_sled_aim()
	await _test_rock_sled_cast()
	await _test_rock_sled_grounds()
	_test_rock_sled_preview()
	_test_stone_fairy_summon()
	_test_stone_fairy_aim()
	_test_stone_fairy_stats()
	await _test_stone_fairy_damage()
	await _test_stone_fairy_bonus_shove()
	_test_stone_fairy_upgrade()
	await _test_rock_sled_upgrade()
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
	_check(mage.get_max_hit_points() == 6 + CombatUnitDefinitions.ally_base_hit_points, "최대 HP = 건강 d6 + 기본값: %d" % mage.get_max_hit_points())
	_check(mage.get_armor_class() == 3 and mage.get_movement() == 3 and mage.get_attack_range() == 3,
		"AC 3(민첩 d8의 단계), 이동력 3, 쐐기돌 사거리 3")
	_check(mage.get_attack_ability() == CombatUnit.Ability.INTELLIGENCE and mage.is_ranged_attack()
		and mage.get_art_id() == "mage", "지능으로 굴리는 원거리 공격, 도트는 mage")
	for art_state: String in ["idle", "move", "attack"]:
		for side: String in ["left", "right"]:
			_check(ResourceLoader.exists("res://scenes/combat/art/units/mage/%s/%s/000.png" % [art_state, side]),
				"마법사 도트 %s/%s" % [art_state, side])


## 마나 물약(#1229): 마법사만 마시고 슬롯 1칸을 채운다. 다른 직업도 들고 건넬 수는 있다.
func _test_mana_potion() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	var popups: Array = []
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void: popups.append([unit, icon.get_file(), text]))
	mage.potions.assign(["mana_potion", "mana_potion"])
	mage.spell_slots = CombatActionRules.SPELL_SLOTS
	_check(not f.actions.can_use(mage, "mana_potion") and f.actions.unavailable_reason(mage, "mana_potion") == "마법 슬롯이 이미 최대"
		and not f.actions.use_self(mage, "mana_potion") and mage.potions.size() == 2, "슬롯이 가득 차면 마시지 못함")
	mage.spell_slots = 1
	_check(f.actions.use_self(mage, "mana_potion") and mage.spell_slots == 2 and mage.bonus_action_left == 0 and mage.action_left == 1
		and mage.potions == ["mana_potion"], "보조 행동으로 슬롯 1칸을 회복하고 물약 한 칸을 씀")
	_check(popups == [[mage, "mana_potion.png", "+1"]], "머리 위에 마나 물약 그림과 +1: %s" % [popups])
	_check(not f.actions.can_use(mage, "mana_potion"), "보조 행동을 다 쓰면 마시지 못함")
	warrior.potions.assign(["mana_potion"])
	warrior.spell_slots = 0
	f.turns.current_unit = warrior
	_check(not f.actions.can_use(warrior, "mana_potion") and f.actions.unavailable_reason(warrior, "mana_potion") == "마법사만 사용 가능"
		and not f.actions.use_self(warrior, "mana_potion") and warrior.potions == ["mana_potion"], "마법사가 아니면 마시지 못함")
	_check(f.actions.loot.can_receive(warrior, f.actions.loot.make_item("mana_potion")) and f.actions.loot.transfer_potion(warrior, mage)
		and mage.potions.size() == 2, "다른 직업도 들고 마법사에게 건넴")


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
	# 면 번호, 장비의 지능 가감, 기대 피해. 피해 보정은 0이다.
	# d20의 눈은 면 번호 + 4이고 절대실패면은 6, 절대성공면(여기서는 18~20)은 24로 센다. 굴림값 = max(1, 눈 + 가감), 피해 = ⌈굴림값 ÷ 2⌉이다.
	var cases: Array[Array] = [[1, 0, 3], [2, 0, 3], [3, 0, 4], [4, 0, 4], [18, 0, 12], [20, 0, 12], [3, 1, 4], [4, 1, 5], [15, 2, 11]]
	for case: Array in cases:
		var f: Fixture = _fixture()
		var mage: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		mage.weapon = {"stats": {"intelligence_modifier": case[1]}}
		mage.absolute_faces[CombatUnit.Ability.INTELLIGENCE] = 3
		f.actions.dice = _dice([15, case[0]], [20, 20])
		_check(await f.actions.keystone(mage, target.cell), "면 번호 %d 가감 %d 쐐기돌 실행" % [case[0], case[1]])
		_check(target.hit_points == target.get_max_hit_points() - case[2] and f.actions.last_damage == case[2],
			"면 번호 %d 가감 %d 피해 %d: %d" % [case[0], case[1], case[2], f.actions.last_damage])
		_check(mage.action_left == 0, "쐐기돌은 행동 1을 씀")
	var logged: Fixture = _fixture()
	logged.actions.dice = _dice([15, 3], [20, 20])
	await logged.actions.keystone(logged.units[0], logged.units[2].cell)
	_check(logged.logs.any(func(line: String) -> bool: return "에게 피해 4 (쐐기돌 · 지능 d20 7 ÷ 2 → 4 + 0)" in line),
		"피해식을 로그에 기록")
	var armed: Fixture = _fixture()
	armed.units[0].weapon = {"stats": {"intelligence_modifier": 5, "damage_bonus": 2}}
	armed.actions.dice = _dice([15, 4], [20, 20])
	await armed.actions.keystone(armed.units[0], armed.units[2].cell)
	_check(armed.actions.last_damage_rolls == [13] and armed.actions.last_damage == 9,
		"지능 눈 8 + 장비 지능 가감 5 = 13을 절반으로 올린 뒤 피해 보정 +2를 더함: %d" % armed.actions.last_damage)
	var miss: Fixture = _fixture()
	miss.actions.dice = _dice([1], [20])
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
	_check(near.in_range and near.mode == CombatChecks.RollMode.DISADVANTAGE and Array(near.factors.disadvantages) == ["주변 적"],
		"주변에 적이 있으면 불리(거리 1은 사거리 안)")
	f.actions.dice = _dice([18, 1], ScriptedDice.attack_sides(mage, 2))
	_check(await f.actions.keystone(mage, target.cell), "주변의 적에게 쐐기돌")
	_check(target.hit_points == target.get_max_hit_points(), "불리 굴림은 낮은 면(절대실패)을 써 빗나감")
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
	var shown: CombatChecks.AttackPreview = selection.build_preview(mage, f.actions, f.units).chances.get(target)
	_check(shown != null and is_equal_approx(shown.chance, preview.chance) and Array(shown.factors.disadvantages) == ["주변 적"],
		"겨눈 적의 명중률과 불리 요인을 확정 전에 그 적 옆 표에 보임")
	_check("명중률" not in note and "던지기" in note, "안내에는 명중률을 다시 적지 않음: " + note)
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
		"첫 클릭 미리보기는 쐐기돌의 명중률과 주변 적 불리를 보임")
	var shot: CombatSelection.Command = selection.choose_unit(mage, f.actions, target)
	f.actions.dice = _dice([15, 12, 5], [20, 20, 20])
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
	mage.antlion_turns = 1
	mage.sandstorm_turns = 1
	var held: CombatSelection.Command = selection.choose_unit(mage, f.actions, near)
	_check(f.actions.concentration_breaks(mage, held) == [["antlion"], ["sandstorm"]], "집중 2개를 유지해도 대상을 고르고, 어느 하나를 끝낼지 물음")
	selection.choose_unit(mage, f.actions, near)
	mage.antlion_turns = 0
	mage.sandstorm_turns = 0
	# 이동 경로 미리보기는 도착 칸에서 쐐기돌이 닿는 적을 강조한다. (4,4)에서 (7,4)는 3칸이다.
	selection.choose_move(mage, f.actions, Vector2i(4, 4))
	_check(far in selection.build_preview(mage, f.actions, f.units).previewed_units, "도착 칸에서 닿게 되는 적을 강조")
	selection.choose_move(mage, f.actions, Vector2i(3, 5))
	_check(far not in selection.build_preview(mage, f.actions, f.units).previewed_units, "도착 칸에서도 닿지 않는 적은 강조하지 않음")
	mage.antlion_turns = 1
	selection.choose_move(mage, f.actions, Vector2i(4, 4))
	var walk: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(far in walk.previewed_units and not walk.path.is_empty(), "집중 중에도 갈 칸을 누르면 길을 보임")
	mage.antlion_turns = 0
	selection.choose_move(mage, f.actions, Vector2i(4, 4))
	mage.action_left = 0
	_check(far not in selection.build_preview(mage, f.actions, f.units).previewed_units, "행동이 없으면 이동 뒤에도 강조하지 않음")


func _test_default_click_props() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	var selection: CombatSelection = CombatSelection.new()
	_check(selection.choose_prop(mage, f.actions, crate).is_empty() and selection.preview_prop == crate, "상자 첫 클릭은 미리보기")
	var note: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("피해 3~12" in note, "상자 안내는 쐐기돌 피해 ⌈지능 d20 ÷ 2⌉ 범위: " + note)
	var command: CombatSelection.Command = selection.choose_prop(mage, f.actions, crate)
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "keystone" and command.cell == crate.cell,
		"같은 상자 재클릭은 그 칸에 쐐기돌")
	# 스킬 바에서 쐐기돌을 골라 칸으로 겨눠도 맵은 같은 물체를 겨눈 것으로 그린다.
	selection.choose_action(mage, f.actions, "keystone")
	_check(selection.build_preview(mage, f.actions, f.units).preview_prop == null, "쐐기돌을 고르기만 하면 겨눈 물체가 없음")
	selection.choose_aim(mage, f.actions, crate.cell)
	_check(selection.build_preview(mage, f.actions, f.units).preview_prop == crate, "쐐기돌로 겨눈 칸의 상자가 겨눈 물체")
	var far: CombatGrid.Prop = f.actions.create_prop(Vector2i(8, 4), "crate")
	selection.choose_aim(mage, f.actions, far.cell)
	_check(selection.build_preview(mage, f.actions, f.units).preview_prop == null, "쐐기돌이 닿지 않는 상자는 겨눈 물체가 아님")
	selection.reset()
	selection.choose_prop(mage, f.actions, far)
	_check(selection.choose_prop(mage, f.actions, far).is_empty(), "사거리 밖 상자는 다시 눌러도 확정하지 않음")
	_check("거리나 높이가 닿지 않음" in selection.build_preview(mage, f.actions, f.units).target_note, "사거리 밖 상자는 이유를 안내")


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
	f.actions.dice = _dice([3], [20])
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
	_check(f.actions.move_reactors(enemy, [Vector2i(5, 5)]) == [f.units[1]],
		"적이 마법사(3,4)와 전사(4,3)의 곁을 떠나면 전사만 기회 공격 반응자")
	_check(f.actions.grid.leaves_reach(f.units[0], enemy.cell, Vector2i(5, 5)) and not CombatActionRules.is_ready(f.units[0], "opportunity"),
		"마법사의 곁도 떠났지만 기회 공격은 준비되지 않음")


func _test_rock_wall_rules() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "rock_wall") and not CombatActionRules.belongs_to(f.units[1], "rock_wall"), "바위벽은 아군 마법사만")
	_check(CombatActionRules.resource_of("rock_wall") == CombatUnit.TurnResource.ACTION
		and CombatActionRules.uses_left(mage, "rock_wall") == -1, "바위벽은 행동이고 횟수 제한 없음")
	_check(CombatActionRules.target_mode("rock_wall") == CombatActionRules.TargetMode.AIM_CELL,
		"칸을 누르고 같은 칸을 다시 눌러 확정")
	_check(CombatActionRules.GROUPS.all(func(group: Array) -> bool: return "rock_wall_dismiss" not in group), "해제 버튼은 따로 없음")
	_check(CombatCover.object_height("rock_wall") == 2, "바위벽은 높이 2(바위와 같음)")
	for step: int in range(3):
		var sides: int = mage.get_ability_sides(CombatUnit.Ability.FINESSE)
		mage.action_left = 1
		_check(f.actions.rock_wall(mage, Vector2i(4, 4)) and f.actions.grid.prop_at(Vector2i(4, 4)).hit_points == sides
			and f.actions.grid.prop_at(Vector2i(4, 4)).max_hit_points == sides, "내구도는 솜씨 주사위의 면 수 %d" % sides)
		_check(CombatSkillGuide.facts(mage, "rock_wall").any(func(fact: CombatSkillGuide.Fact) -> bool: return fact.value == str(sides)),
			"설명의 내구도도 %d" % sides)
		f.actions.props.remove(f.actions.grid.prop_at(Vector2i(4, 4)))
		mage.growth.die_upgrades = 1
		_check(mage.upgrade_die(CombatUnit.Ability.FINESSE), "솜씨 주사위 강화")
	_check("이미 내 바위벽이 있는 칸에 쓰면 바위벽을 해제합니다." in CombatSkillGuide.summary(mage, "rock_wall"), "설명에 해제 방법")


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
	_check(wall != null and wall.kind == "rock_wall" and wall.caster == mage
		and mage.action_left == 0 and mage.bonus_action_left == 1, "시전자 기록, 행동 1 소비")
	_check(not f.actions.rock_wall(mage, Vector2i(4, 4)), "행동이 없으면 또 세우지 못함")
	_check(f.logs.any(func(line: String) -> bool: return line.ends_with(" 바위벽: 세움")), "세운 것을 로그에 기록")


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


## 상자처럼 기본 공격의 대상이다. 내구도 10인 벽을 전사(힘 d20)·궁수(솜씨 d20)의 한 번 공격으로 부술 확률은 20면 중 15면(75%), 상자는 20면(100%).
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
					_check(prop.hit_points == maxi(0, 10 - maxi(6, face + 4)), "바위벽 내구도는 피해(면 번호 + 4, 가장 낮은 숫자 6)만큼 줄어듦: 면 %d" % face)
		_check(breaks == {"rock_wall": 15, "crate": 20}, "%s 한 번에 부술 확률 바위벽 75%%·상자 100%%: %s" % [
			CombatUnit.Kind.keys()[kind], breaks])


## 해제: 바위벽 스킬로 내 벽을 누른다. 보조 행동, 내 벽만, 거리 제한 없음, 벽 클릭(미리보기) → 다시 클릭. 미리보기는 열리는 이동 칸과 사선.
func _test_rock_wall_dismiss() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(f.actions.rock_wall(mage, Vector2i(4, 4)), "마법사와 야만인 사이에 바위벽")
	var other: CombatGrid.Prop = f.actions.props.place_wall(f.units[1], Vector2i(1, 1))
	_check(f.actions.aim_cells(mage, "rock_wall") == [Vector2i(4, 4)], "행동을 쓴 뒤에는 해제할 내 벽만 고를 수 있음")
	_check(f.actions.can_use(mage, "rock_wall") and f.actions.unavailable_reason(mage, "rock_wall").is_empty(),
		"보조 행동이 남으면 바위벽 스킬이 켜져 있음")
	mage.cell = Vector2i(9, 9)
	_check(f.actions.can_aim(mage, "rock_wall", Vector2i(4, 4)), "해제는 거리 제한 없음")
	mage.cell = Vector2i(3, 4)
	mage.action_left = 1
	var both: Array[Vector2i] = f.actions.aim_cells(mage, "rock_wall")
	_check(Vector2i(4, 4) in both and Vector2i(2, 3) in both and Vector2i(1, 1) not in both, "행동이 남으면 세울 칸과 내 벽을 함께 고름")
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "rock_wall")
	_check("벽을 세울 빈 땅이나 해제할 바위벽" in selection.build_preview(mage, f.actions, f.units).target_note, "벽을 고르기 전 안내")
	mage.action_left = 0
	_check(selection.build_preview(mage, f.actions, f.units).target_note == "바위벽\n좌클릭 해제할 바위벽", "행동이 없으면 해제만 안내")
	_check(selection.choose_aim(mage, f.actions, Vector2i(4, 4)).is_empty(), "첫 클릭은 미리보기")
	var preview: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(preview.preview_prop == f.actions.grid.prop_at(Vector2i(4, 4)) and preview.action_range_cells == [Vector2i(4, 4)], "해제할 벽 칸 강조")
	_check(Vector2i(4, 4) in preview.movement_cells and preview.movement_cells.all(
		func(cell: Vector2i) -> bool: return not f.actions.grid.is_blocked(cell) or cell == Vector2i(4, 4)),
		"벽이 사라지면 열리는 이동 칸: %s" % [preview.movement_cells])
	for cell: Vector2i in [Vector2i(3, 4), Vector2i(5, 4), Vector2i(7, 4)]:
		_check(cell in preview.attack_reach_cells, "사선이 열리는 유닛 칸 %s: %s" % [cell, preview.attack_reach_cells])
	_check(f.actions.grid.prop_at(Vector2i(4, 4)) != null and preview.target_note == "바위벽\n보조 행동 1\n좌클릭 한 번 더: 해제",
		"열리는 칸은 맵에만 칠하고, 미리보기는 벽을 그대로 둠: " + preview.target_note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(4, 4))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "rock_wall", "같은 벽 재클릭은 AIM 명령")
	_check(await f.actions.execute_command(mage, command), "해제 실행")
	_check(f.actions.grid.prop_at(Vector2i(4, 4)) == null and mage.bonus_action_left == 0 and mage.action_left == 0
		and other in f.actions.grid.props, "벽이 사라지고 보조 행동을 씀(바위벽과 한 턴에 함께 씀)")
	_check(not CombatCover.check_unit(f.actions.grid, mage, f.units[2]).blocked, "벽이 사라져 사선이 열림")
	_check(f.logs.any(func(line: String) -> bool: return line.ends_with(" 바위벽: 해제")), "해제를 로그에 기록")
	_check(not f.actions.can_use(mage, "rock_wall") and f.actions.unavailable_reason(mage, "rock_wall") == "행동을 이미 씀",
		"둘 다 쓰면 꺼짐: " + f.actions.unavailable_reason(mage, "rock_wall"))
	var again: Fixture = _fixture()
	again.actions.rock_wall(again.units[0], Vector2i(4, 4))
	again.units[0].bonus_action_left = 0
	_check(not again.actions.rock_wall(again.units[0], Vector2i(4, 4)), "보조 행동이 없으면 해제하지 못함")
	again.units[0].bonus_action_left = 1
	again.turns.end_turn()
	_check(not again.actions.rock_wall(again.units[0], Vector2i(4, 4))
		and again.actions.grid.prop_at(Vector2i(4, 4)) != null, "자기 턴이 아니면 해제하지 못함")


## 강화하면 동시에 3개다. 벽 셋으로 길을 모두 막아도 적은 벽을 부수며 다가온다(#1204).
func _test_three_walls() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.growth.upgraded.append("rock_wall")
	_check("최대 3개" in CombatActionRules.effect(mage, "rock_wall") and "최대 2개" in CombatActionRules.effect(_fixture().units[0], "rock_wall"),
		"설명의 개수도 강화를 따름")
	var selection: CombatSelection = CombatSelection.new()
	for cell: Vector2i in [Vector2i(3, 6), Vector2i(4, 4), Vector2i(2, 4)]:
		mage.action_left = 1
		selection.choose_action(mage, f.actions, "rock_wall")
		selection.choose_aim(mage, f.actions, cell)
		_check("가장 오래된 벽" not in selection.build_preview(mage, f.actions, f.units).target_note, "세 번째까지 경고 없음")
		_check(f.actions.rock_wall(mage, cell), "바위벽 세움 %s" % [cell])
	_check(f.actions.props.walls_of(mage).size() == 3, "강화하면 세 개가 함께 섬")
	mage.action_left = 1
	selection.choose_action(mage, f.actions, "rock_wall")
	selection.choose_aim(mage, f.actions, Vector2i(3, 5))
	var note: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("내 바위벽 3/3" in note and "가장 오래된 벽이 사라짐" in note, "네 번째는 경고: " + note)
	_check(f.actions.rock_wall(mage, Vector2i(3, 5)) and f.actions.props.walls_of(mage).size() == 3
		and f.actions.grid.prop_at(Vector2i(3, 6)) == null, "네 번째를 세우면 가장 오래된 벽이 사라짐")
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.SCRAP_ROBOT_1000]:
		var g: Fixture = _fixture(2)
		var caster: CombatUnit = g.units[0]
		var enemy: CombatUnit = g.units[2]
		enemy.kind = kind
		enemy.hit_points = enemy.get_max_hit_points()
		# 폭 3칸 통로를 벽 셋으로 막는다. 돌아가는 길은 없다.
		g.actions.grid.map_size = Vector2i(9, 3)
		caster.cell = Vector2i(1, 1)
		caster.growth.upgraded.append("rock_wall")
		g.units[1].cell = Vector2i(0, 0)
		enemy.cell = Vector2i(6, 1)
		g.actions.incapacitate(g.units[3])
		for y: int in range(3):
			g.actions.props.place_wall(caster, Vector2i(4, y))
		g.actions.dice = CombatDice.new()
		g.actions.dice.state = 7
		var ai: CombatEnemyAi = CombatEnemyAi.new()
		for turn: int in range(12):
			enemy.refill_turn_resources()
			g.turns.current_unit = enemy
			await ai.play_turn(enemy, g.actions)
			if g.actions.props.walls_of(caster).size() < 3 and enemy.cell.x < 4:
				break
		_check(g.actions.props.walls_of(caster).size() < 3 and enemy.cell.x < 4, "%s: 벽 셋에 막혀도 하나를 부수고 지나옴 (벽 %d, 자리 %s)" % [
			enemy.get_display_name(), g.actions.props.walls_of(caster).size(), enemy.cell])


## 물 칸 위에서도 마법사 스킬을 모두 쓴다(#1226). 명중굴림이 불리한 것만 모든 유닛과 같다.
func _test_skills_on_water() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.grid.water_cells.append(mage.cell)
	for action: String in ["keystone", "rock_wall", "antlion", "sandstorm", "crust_wave", "stone_armor", "rock_sled", "stone_fairy"]:
		_check(f.actions.can_use(mage, action) and f.actions.unavailable_reason(mage, action).is_empty(),
			"물 위에서도 %s를 씀: %s" % [action, f.actions.unavailable_reason(mage, action)])
	_check(f.actions.rock_wall(mage, Vector2i(4, 4)) and f.actions.rock_wall(mage, Vector2i(4, 4)), "물 위에서 세우고 해제")
	_check(f.actions.grid.attack_preview(mage, f.units[2], "keystone").mode == CombatChecks.RollMode.DISADVANTAGE, "물 위 명중굴림은 불리")


func _antlions(f: Fixture) -> Array[Vector2i]:
	return _sand(f, "antlion")


func _sand(f: Fixture, kind: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in f.actions.get_grounds():
		if ground.kind == kind:
			cells.append(ground.cell)
	return cells


## 두 우물이 없는 마법사로 검사한다. 끝나면 true로 되돌린다. 검사용 아군은 모든 스킬을 가진다(MonsterBaseline).
func _know_two_wells(known: bool) -> void:
	var skills: Array = CombatUnitDefinitions.ALLY_MAGE["starting_skills"].duplicate()
	skills.erase("two_wells")
	if known:
		skills.append("two_wells")
	CombatUnitDefinitions.ALLY_MAGE["starting_skills"] = skills


## 마법 슬롯: 3칸으로 시작, 개미지옥은 전투마다 1회라 슬롯을 쓰지 않음, 바위 썰매가 1칸, 전투가 시작될 때 1칸 회복(막과 상관없음), 유닛 저장으로 유지.
func _test_spell_slots() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "antlion") and not CombatActionRules.belongs_to(f.units[1], "antlion"),
		"개미지옥은 마법사 스킬")
	_check(mage.spell_slots == 3 and CombatActionRules.uses_left(mage, "rock_sled") == 3
		and CombatActionRules.uses_left(mage, "antlion") == 1, "마법 슬롯은 3칸에서 시작, 개미지옥은 전투마다 1회")
	_check(f.actions.cast_sand(mage, "antlion", Vector2i(5, 5)), "개미지옥 시전")
	_check(mage.spell_slots == 3 and mage.antlion_left == 0 and mage.action_left == 0 and mage.bonus_action_left == 1,
		"개미지옥은 행동 1과 횟수 1을 쓰고 마법 슬롯은 그대로")
	_check(CombatActionRules.combat_uses_text(mage, "antlion") == "전투마다 1회 · 0회 남음"
		and CombatActionRules.act_uses_text(mage, "rock_sled") == "마법 슬롯 1 · 3/3칸 남음",
		"호버에 횟수와 슬롯: " + CombatActionRules.combat_uses_text(mage, "antlion"))
	var empty: Fixture = _fixture()
	var tired: CombatUnit = empty.units[0]
	tired.spell_slots = 0
	_check(CombatActionRules.shortfall(tired, "rock_sled") == CombatActionRules.Shortfall.USES
		and not empty.actions.can_use(tired, "rock_sled")
		and empty.actions.unavailable_reason(tired, "rock_sled") == "마법 슬롯을 모두 씀", "슬롯이 없으면 쓸 수 없고 이유를 보임")
	_check(CombatActionRules.is_ready(tired, "keystone") and empty.actions.can_use(tired, "antlion"), "슬롯이 없어도 쐐기돌과 개미지옥은 씀")
	tired.begin_stage(false)
	_check(tired.spell_slots == 1, "다음 전투가 시작될 때 1칸 회복")
	tired.firework_arrow_left = 0
	tired.begin_stage(true)
	_check(tired.spell_slots == 2 and tired.firework_arrow_left == 1, "막이 바뀌어도 1칸만 회복")
	tired.begin_stage(false)
	tired.begin_stage(false)
	_check(tired.spell_slots == 3, "3칸을 넘지 않음")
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


## 조준: 가운데 칸 사거리 0~3(자기 발밑도 됨), 시전자 칸과 높이 차 1 이하. 범위는 가운데와 높이 차 1 이하, 막힌 칸 제외.
func _test_antlion_aim() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.target_mode("antlion") == CombatActionRules.TargetMode.AIM_CELL
		and CombatActionRules.range_text(mage, "antlion") == "사거리: 0~3칸 곡사, 범위 3×3"
		and CombatActionRules.range_text(mage, "sandstorm") == "사거리: 1~3칸 곡사, 범위 3×3", "칸 조준, 개미지옥 0~3칸, 모래폭풍 1~3칸")
	for case: Array in [[Vector2i(3, 5), true], [Vector2i(3, 6), true], [Vector2i(3, 7), true], [Vector2i(3, 8), false],
			[Vector2i(4, 5), true], [Vector2i(5, 5), true], [Vector2i(6, 7), true], [Vector2i(7, 7), false], [mage.cell, true]]:
		_check(f.actions.can_aim(mage, "antlion", case[0]) == case[1], "가운데 칸 %s 지정 가능 %s" % [case[0], case[1]])
	_check(f.actions.can_aim(mage, "sandstorm", Vector2i(4, 5)) and not f.actions.can_aim(mage, "sandstorm", mage.cell)
		and f.actions.sand_reason(mage, "sandstorm", mage.cell) == "사거리 1~3칸 밖", "모래폭풍의 가운데는 옆 칸부터")
	_check(not f.actions.cast_sand(mage, "antlion", Vector2i(3, 8)) and mage.action_left == 1 and mage.antlion_left == 1,
		"지정할 수 없는 칸은 자원을 쓰지 않음")
	f.actions.grid.heights[Vector2i(3, 6)] = 2
	_check(not f.actions.can_aim(mage, "antlion", Vector2i(3, 6))
		and f.actions.sand_reason(mage, "antlion", Vector2i(3, 6)) == "높이가 2 이상 차이 남", "시전자 칸과 높이 차 2인 가운데 칸 거부")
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
	_check(mixed.actions.cast_sand(mixed.units[0], "antlion", Vector2i(5, 5)) and _antlions(mixed).size() == 9
		and mixed.actions.grounds.oil_at(Vector2i(5, 5)) != null, "다른 장판과 같은 칸에 함께 있음")


## 사거리 안인데 막힌 칸을 고르면 그 이유를 안내한다.
func _test_antlion_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "antlion")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check(idle == "개미지옥\n좌클릭 중심 칸", "고르기 전에는 고를 칸만: " + idle)
	f.actions.grid.heights[Vector2i(4, 6)] = 2
	selection.choose_aim(mage, f.actions, Vector2i(4, 6))
	var blocked: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check("높이가 2 이상 차이 남" in blocked, "높이 때문에 고를 수 없는 칸은 이유를 보임: " + blocked)
	f.actions.grid.heights.clear()
	_check(selection.choose_aim(mage, f.actions, Vector2i(5, 5)).is_empty(), "첫 클릭은 미리보기")
	var preview: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(preview.action_range_cells.size() == 9 and "대상: 풋내기 야만인" in preview.target_note,
		"범위 9칸과 걸리는 유닛: " + preview.target_note)
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(5, 5))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "antlion", "같은 칸 재클릭은 AIM 명령")


## 개미지옥 칸에서 이동을 시작하면 이동력 절반(올림), 떠나기 직전 힘 내성(DC 10 + 의지 단계, 여기서는 d8이라 13). 실패하면 이동 취소와 그 턴 이동력 소실.
func _test_antlion_movement() -> void:
	var f: Fixture = _fixture(1)
	var warrior: CombatUnit = f.units[1]
	f.actions.grounds.place_sand(f.units[0], Vector2i(3, 7), "antlion")
	_check(f.actions.move_budget(warrior) == 2 and f.actions.can_move(warrior, Vector2i(3, 5))
		and not f.actions.can_move(warrior, Vector2i(6, 7)), "이동력 3은 개미지옥에서 2(올림)로 줄어 보임")
	_check("힘 내성 13 이상" in f.actions.leave_note(warrior), "걷기 미리보기에 탈출 판정 안내")
	f.actions.dice = _dice([11], [20])
	_check(await f.actions.move_to(warrior, Vector2i(3, 5)) and warrior.cell == Vector2i(3, 5) and warrior.movement_left == 0,
		"탈출 성공: 절반 이동력으로 개미지옥 안 칸(3,6)을 지나도 다시 굴리지 않음")
	_check(f.logs.any(func(line: String) -> bool: return "개미지옥 탈출 힘 내성굴림: 성공 · 힘 d20 15" in line and "13 이상 필요" in line),
		"탈출 굴림을 로그에 남김")
	var g: Fixture = _fixture(1)
	var stuck: CombatUnit = g.units[1]
	g.units[2].cell = Vector2i(4, 7)
	g.actions.grounds.place_sand(g.units[0], Vector2i(3, 7), "antlion")
	g.actions.dice = _dice([2], [20])
	_check(await g.actions.move_to(stuck, Vector2i(3, 5)) and stuck.cell == Vector2i(3, 7) and stuck.movement_left == 0
		and g.units[2].reaction_left == 1, "탈출 실패: 이동 취소, 그 턴 이동력 모두 잃음, 칸을 떠나지 않아 기회 공격 없음")
	_check(not g.actions.can_use(stuck, "move"), "이동력을 잃어 더 걸을 수 없음")
	var h: Fixture = _fixture(1)
	var walker: CombatUnit = h.units[1]
	walker.cell = Vector2i(3, 9)
	h.actions.grounds.place_sand(h.units[0], Vector2i(3, 7), "antlion")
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
	f.actions.grounds.place_sand(f.units[0], Vector2i(3, 6), "antlion")
	# d10 힘으로 넘을 수 있는 DC로 낮춘다.
	for ground: CombatGrounds.Ground in f.actions.get_grounds():
		ground.dc = 11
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
	f.actions.grounds.place_sand(f.units[0], Vector2i(2, 7), "antlion")
	var inside: CombatChecks.AttackPreview = f.actions.grid.attack_preview(warrior, enemy)
	var outside: CombatChecks.AttackPreview = f.actions.grid.attack_preview(enemy, warrior)
	_check(before.mode == CombatChecks.RollMode.NORMAL and inside.mode == CombatChecks.RollMode.DISADVANTAGE
		and Array(inside.factors.disadvantages) == ["개미지옥"] and outside.mode == CombatChecks.RollMode.NORMAL,
		"개미지옥 칸의 공격자만 불리(대상의 칸은 보지 않음)")
	var entries: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 0, f.actions.grounds.effects_on(warrior), 0, f.actions.grounds.sand_entries(warrior))
	var tip: String = entries.filter(func(entry: Dictionary) -> bool: return entry.get("id") == "antlion")[0].tooltip
	_check("명중굴림 불리" in tip and "절반" in tip and "13 이상" in tip, "위에 선 유닛 호버 안내: " + tip)
	f.actions.grounds.remove_sand(f.units[0], "antlion")
	_check(f.actions.grid.antlion_cells.is_empty() and f.actions.grid.attack_preview(warrior, enemy).mode == CombatChecks.RollMode.NORMAL,
		"개미지옥이 사라지면 불리도 사라짐")


## 마법사는 자기 개미지옥에 영향을 받지 않는다: 이동력 반감, 탈출 판정, 명중 불리, 상태 표시가 모두 없다. 남이 깐 것과 기름은 다른 유닛과 같다.
func _test_own_antlion() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(5, 5)
	warrior.cell = Vector2i(2, 5)
	f.actions.grounds.place_sand(mage, Vector2i(3, 4), "antlion")
	_check(f.actions.grounds.sand_entries(mage).is_empty() and f.actions.grounds.sand_entries(warrior)[0].id == "antlion", "상태 표시는 다른 유닛만")
	_check(f.actions.move_budget(mage) == 3 and f.actions.leave_note(mage).is_empty() and f.actions.move_budget(warrior) == 2,
		"이동력 반감도 다른 유닛만")
	_check(f.actions.grid.attack_preview(mage, enemy, "keystone").mode == CombatChecks.RollMode.NORMAL
		and f.actions.grid.attack_preview(warrior, enemy).mode == CombatChecks.RollMode.DISADVANTAGE, "명중 불리도 다른 유닛만")
	f.actions.dice = _dice([], [])
	_check(await f.actions.move_to(mage, Vector2i(3, 1)) and mage.cell == Vector2i(3, 1), "탈출 굴림 없이 걸어 나감")
	mage.cell = Vector2i(3, 4)
	f.actions.grounds.place_sand(warrior, Vector2i(3, 4), "antlion")
	_check(f.actions.grounds.antlion_holds(mage) and f.actions.grid.antlion_hinders(mage) and f.actions.grid.antlion_hinders(warrior),
		"남의 것과 겹친 칸에서는 붙잡힘")
	_check(CombatActionRules.PASSIVES.filter(func(passive: String) -> bool: return CombatActionRules.belongs_to(mage, passive)) == ["two_wells"],
		"두더지 발은 없어지고 패시브는 두 우물뿐")
	_check(not mage.is_slip_immune(), "기름에는 다른 유닛처럼 미끄러짐")


## 두 우물이 없으면 이동이나 다른 동작을 시작할 때 집중이 끝난다. 적의 턴의 반응은 막힌다. 피해와 밀려남으로는 풀리지 않는다.
func _test_concentration_breaks() -> void:
	_know_two_wells(false)
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.action_capacity = 2
	mage.action_left = 2
	_check(f.actions.cast_sand(mage, "sandstorm", Vector2i(5, 5)) and mage.sandstorm_turns == 2, "시전하면 모래폭풍 2턴")
	for action: String in ["keystone", "antlion", "sandstorm", "stone_armor", "rock_sled", "potion", "jump"]:
		_check(CombatActionRules.concentration_breaks(mage, action) == [["sandstorm"]]
			and CombatActionRules.shortfall(mage, action) != CombatActionRules.Shortfall.CONCENTRATING, "%s: 쓰면 집중이 끝남" % action)
	_check(f.actions.can_use(mage, "keystone") and f.actions.can_use(mage, "move"), "집중 중에도 공격과 이동을 고를 수 있음")
	_check(f.actions.unavailable_reason(mage, "opportunity") == "집중 중에는 쓸 수 없음"
		and not CombatActionRules.is_ready(mage, "opportunity"), "반응은 집중 중에 쓰지 못함")
	_check(not f.actions.has_available_action(mage), "집중을 끝내야 하는 일만 남으면 턴 종료를 권함")
	_check(not await f.actions.keystone(mage, Vector2i(9, 9)) and mage.sandstorm_turns == 2, "쓰지 못한 동작은 집중을 끝내지 않음")
	var tip: String = CombatStatusClock.concentration_entry(mage).tooltip
	_check("모래폭풍 · 2턴 남음" in tip and "이동, 행동하면 종료" in tip, "상태 설명에 유지하는 스킬과 끝나는 때: " + tip)
	f.actions.resolution.damage(mage, 2)
	f.actions.resolution.land(mage, Vector2i(2, 4))
	_check(mage.hit_points > 0 and mage.cell == Vector2i(2, 4) and mage.sandstorm_turns == 2 and _sand(f, "sandstorm").size() == 9,
		"피해를 받거나 밀려나도 집중은 풀리지 않음")
	f.units[2].hit_points = 12
	_check(await f.actions.keystone(mage, f.units[2].cell) and mage.action_left == 0 and mage.sandstorm_turns == 0
		and _sand(f, "sandstorm").is_empty(), "쐐기돌을 쓰면 집중과 폭풍이 끝나고 행동을 씀")
	var g: Fixture = _fixture()
	g.actions.cast_sand(g.units[0], "antlion", g.units[0].cell)
	_check(await g.actions.move_to(g.units[0], Vector2i(2, 4)) and g.units[0].cell == Vector2i(2, 4)
		and g.units[0].antlion_turns == 0 and _antlions(g).is_empty(), "걸으면 개미지옥이 사라짐")
	_know_two_wells(true)


## 두 우물: 하나를 유지하는 동안 이동과 같은 스킬만 집중을 끝낸다. 두 번째 집중은 마법 슬롯 1을 더 쓰고, 둘을 유지하면 무엇을 해도 하나가 끝난다.
func _test_two_wells() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.action_capacity = 3
	mage.action_left = 3
	f.actions.cast_sand(mage, "antlion", mage.cell)
	mage.antlion_left = 1
	_check(CombatActionRules.concentration_breaks(mage, "antlion") == [["antlion"]], "같은 스킬은 2개 유지할 수 없어 다시 깔면 앞의 것이 끝남")
	for action: String in ["keystone", "sandstorm", "stone_armor", "rock_sled", "stone_fairy", "rock_wall"]:
		_check(f.actions.can_use(mage, action) and CombatActionRules.concentration_breaks(mage, action).is_empty(),
			"하나를 유지한 채 %s를 씀: %s" % [action, f.actions.unavailable_reason(mage, action)])
	_check(CombatActionRules.concentration_breaks(mage, "move") == [["antlion"]], "하나만 유지해도 이동하면 끝남")
	_check(f.actions.stone_armor(mage, mage.cell) and mage.spell_slots == 3, "집중이 아닌 스킬은 슬롯을 더 쓰지 않음")
	_check("두 번째 집중" in CombatSkillGuide.concentration_warning(mage, "sandstorm")
		and "두 번째 집중" not in CombatSkillGuide.concentration_warning(mage, "antlion")
		and "두 번째 집중" not in CombatSkillGuide.concentration_warning(mage, "sandstorm", false), "두 번째 집중의 비용은 전투에서 새로 더하는 집중에만 보임")
	_check("이동, 행동하면 종료" in CombatSkillGuide.concentration_warning(mage, "sandstorm")
		and "행동하면" not in CombatSkillGuide.concentration_warning(mage, "antlion")
		and "행동하면" not in CombatSkillGuide.concentration_warning(mage, "sandstorm", false), "두 번째 집중을 고르면 행동해도 끝난다고 알림")
	_know_two_wells(false)
	_check("두 번째 집중" not in CombatSkillGuide.concentration_warning(mage, "sandstorm"), "두 우물이 없으면 두 번째 집중의 비용을 말하지 않음")
	_know_two_wells(true)
	mage.spell_slots = 0
	_check(CombatActionRules.shortfall(mage, "sandstorm") == CombatActionRules.Shortfall.SPELL_SLOT
		and f.actions.unavailable_reason(mage, "sandstorm") == "두 번째 집중: 마법 슬롯 1 필요", "슬롯이 없으면 두 번째 집중을 못 하고 까닭을 보임")
	mage.spell_slots = 2
	_check(f.actions.cast_sand(mage, "sandstorm", Vector2i(4, 5)) and mage.spell_slots == 1 and mage.concentrations() == ["antlion", "sandstorm"],
		"두 번째 집중은 마법 슬롯 1을 씀")
	_check(Vector2i(4, 5) in _antlions(f) and Vector2i(4, 5) in _sand(f, "sandstorm"), "모래폭풍과 개미지옥은 겹쳐 깔 수 있음")
	for action: String in ["keystone", "stone_fairy", "rock_wall"]:
		_check(CombatActionRules.concentration_breaks(mage, action) == [["antlion"], ["sandstorm"]], "둘을 유지하면 %s에 하나를 골라 끝냄" % action)
	_check(CombatActionRules.concentration_breaks(mage, "move") == [["antlion", "sandstorm"]], "이동하면 둘 다 끝남")
	_check(CombatActionRules.second_concentration_slots(mage, "sandstorm") == 1, "둘을 유지하다 하나를 다시 깔아도 슬롯 1")
	var entry: Dictionary = CombatStatusClock.concentration_entry(mage)
	_check(entry.count == 2 and "개미지옥 · 1턴 남음" in entry.tooltip and "모래폭풍 · 2턴 남음" in entry.tooltip, "상태 칸에 둘 다 보임: " + entry.tooltip)
	_check(f.actions.end_concentration(mage, "antlion") and mage.action_left == 1 and mage.spell_slots == 1
		and _antlions(f).is_empty() and _sand(f, "sandstorm").size() == 9 and f.actions.can_use(mage, "keystone"),
		"고른 하나만 비용 없이 끝나고 다시 행동할 수 있음")
	_check(not f.actions.end_concentration(mage, "antlion"), "유지하지 않는 집중은 끝낼 수 없음")
	_check(f.actions.end_concentration(mage, "sandstorm") and f.actions.can_use(mage, "move"), "모두 끝내면 이동할 수 있음")
	var g: Fixture = _fixture()
	var grown: CombatUnit = g.units[0]
	grown.growth.upgraded.assign(["two_wells", "antlion", "sandstorm", "stone_armor"])
	grown.begin_stage(false)
	_check(grown.antlion_left == 2 and grown.sandstorm_left == 2 and grown.stone_armor_left == 3, "강화하면 전투마다 2회, 2회, 3회")
	grown.action_left = 2
	grown.spell_slots = 0
	_check(g.actions.cast_sand(grown, "antlion", grown.cell) and g.actions.cast_sand(grown, "sandstorm", Vector2i(4, 5)),
		"두 우물을 강화하면 슬롯 없이 두 번째 집중을 시작")


## 개미지옥만 마법 슬롯 1로 1턴 늘린다. 행동을 쓰지 않고, 내 턴마다 한 번이다.
func _test_extend_antlion() -> void:
	_know_two_wells(false)
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(not f.actions.extend_concentration(mage, "antlion"), "유지하지 않으면 늘릴 수 없음")
	f.actions.cast_sand(mage, "antlion", mage.cell)
	_check(f.actions.extend_reason(mage, "antlion").is_empty() and f.actions.extend_concentration(mage, "antlion")
		and mage.antlion_turns == 2 and mage.spell_slots == 2 and mage.bonus_action_left == 1, "마법 슬롯 1로 1턴, 행동은 그대로")
	_check(f.actions.extend_reason(mage, "antlion") == "이번 턴에 이미 늘림" and not f.actions.extend_concentration(mage, "antlion")
		and mage.spell_slots == 2, "한 턴에 두 번 늘릴 수 없음")
	f.actions.status_clock.on_turn_started(mage)
	_check(mage.antlion_turns == 1 and _antlions(f).size() == 9 and f.actions.extend_concentration(mage, "antlion")
		and mage.spell_slots == 1, "다음 턴에도 남아 있고 다시 늘릴 수 있음")
	f.actions.status_clock.on_turn_started(mage)
	mage.spell_slots = 0
	_check(f.actions.extend_reason(mage, "antlion") == "마법 슬롯을 모두 씀", "슬롯이 없으면 늘릴 수 없음")
	_know_two_wells(true)
	var g: Fixture = _fixture()
	g.actions.cast_sand(g.units[0], "sandstorm", Vector2i(5, 5))
	_check(g.actions.extend_reason(g.units[0], "sandstorm") == "늘릴 수 없음" and not g.actions.extend_concentration(g.units[0], "sandstorm"),
		"모래폭풍은 늘릴 수 없음")


## 모래폭풍: 안에서 턴을 시작하면 판정 없이 지능 굴림의 절반(올림). 적, 아군, 보스 모두이고 시전자만 빠진다. 지나갈 때는 피해가 없다.
func _test_sandstorm_damage() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	warrior.cell = Vector2i(4, 5)
	warrior.stealthed = true
	_check(CombatActionRules.sandstorm_damage_range(mage) == Vector2i(3, 12), "지능 d20의 절반: %s" % CombatActionRules.sandstorm_damage_range(mage))
	f.actions.dice = _dice([], [])
	_check(f.actions.cast_sand(mage, "sandstorm", Vector2i(4, 4)) and mage.cell in _sand(f, "sandstorm")
		and enemy.hit_points == 12 and warrior.hit_points == 11, "깔 때는 아무도 다치지 않음")
	f.actions.dice = _dice([4, 2], [20, 20])
	f.actions.status_clock.on_turn_started(enemy)
	f.actions.status_clock.on_turn_started(warrior)
	_check(enemy.hit_points == 12 - 4 and warrior.hit_points == 11 - 3, "안에서 턴을 시작한 적과 아군이 절반(올림)만큼 다침: %d, %d" % [enemy.hit_points, warrior.hit_points])
	_check(f.logs.any(func(line: String) -> bool: return "모래폭풍" in line and "÷ 2" in line), "피해 식을 로그에 남김")
	f.actions.dice = _dice([], [])
	f.actions.status_clock.on_turn_started(mage)
	_check(mage.hit_points == mage.get_max_hit_points() and mage.sandstorm_turns == 1, "시전자는 다치지 않음")
	f.actions.grounds.apply_to_unit(f.units[3], true)
	f.units[3].cell = Vector2i(5, 5)
	f.actions.grounds.apply_to_unit(f.units[3], true)
	_check(f.units[3].hit_points == f.units[3].get_max_hit_points(), "들어가거나 밀려 들어갈 때는 다치지 않음")
	_check(not CombatCover.check_unit(f.actions.grid, mage, enemy).blocked, "시야를 막지 않음")
	var tips: String = "\n".join(f.actions.place_tips(Vector2i(5, 5)))
	_check("모래폭풍 · 1턴 지속" in tips and "피해 3~12" in tips, "칸 설명에 남은 턴과 피해: " + tips)
	f.actions.status_clock.on_turn_started(mage)
	_check(mage.sandstorm_turns == 0 and _sand(f, "sandstorm").is_empty(), "두 번째 내 턴 시작에 끝남")


## 모래폭풍을 깔기 전에 맞을 유닛, 피해, 아군 경고, 두 번째 집중의 비용을 보인다.
func _test_sandstorm_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.units[1].cell = Vector2i(4, 5)
	f.units[3].kind = CombatUnit.Kind.WARRIOR
	f.units[3].cell = Vector2i(5, 5)
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "sandstorm")
	selection.choose_aim(mage, f.actions, Vector2i(4, 4))
	var preview: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(preview.target_note == "모래폭풍\n대상: 아군 전사, 풋내기 야만인 ×2\n각자 턴 시작 시 피해 3~12\n아군도 맞음\n좌클릭 한 번 더: 설치",
		"맞을 유닛과 피해, 아군 경고: " + preview.target_note)
	_check(preview.previewed_units.size() == 3 and mage not in preview.previewed_units, "맞을 유닛을 맵에서도 강조하고 시전자는 뺌")
	mage.antlion_turns = 1
	_check("두 번째 집중: 마법 슬롯 1" in selection.build_preview(mage, f.actions, f.units).target_note, "두 번째 집중의 비용")


## 턴 시작에 쓰러지면 그 자리에서 다음 유닛의 턴이 시작된다. 둘 다 폭풍 안이어도 기록과 팝업은 저마다의 피해를 적는다.
func _test_sandstorm_kill_log() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var first: CombatUnit = f.units[2]
	var second: CombatUnit = f.units[3]
	second.cell = Vector2i(5, 5)
	f.actions.cast_sand(mage, "sandstorm", Vector2i(5, 4))
	first.hit_points = 2
	var popups: Dictionary[CombatUnit, String] = {}
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void:
		if icon == "sandstorm":
			popups[unit] = text)
	f.actions.downed.connect(func(_unit: CombatUnit) -> void: f.actions.status_clock.on_turn_started(second), CONNECT_ONE_SHOT)
	f.actions.dice = _dice([3, 9], [20, 20])
	f.logs.clear()
	f.actions.status_clock.on_turn_started(first)
	var hits: Array[String] = f.logs.filter(func(line: String) -> bool: return "÷ 2" in line)
	_check(hits.size() == 2 and popups.get(first) != popups.get(second)
		and ("피해 %s (" % popups[first]) in hits[1] and ("피해 %s (" % popups[second]) in hits[0],
		"연달아 맞아도 기록과 팝업이 저마다의 피해: %s %s" % [popups.values(), hits])


## 집중 칸: 한 번 누르면 그 집중만 끝내고, 벗어나거나 줄이 바뀌면 맵의 강조를 거둔다.
func _test_concentration_panel() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var panel: CombatConcentrationPanel = CombatConcentrationPanel.new()
	root.add_child(panel)
	var ended: Array[String] = []
	var extended: Array[String] = []
	var hovers: Array[String] = []
	panel.ended.connect(ended.append)
	panel.extended.connect(extended.append)
	panel.hovered.connect(hovers.append)
	panel.show_for(mage, f.actions, true)
	_check(not panel.visible, "유지하는 집중이 없으면 숨음")
	f.actions.cast_sand(mage, "sandstorm", Vector2i(5, 4))
	mage.action_left = 1
	f.actions.cast_sand(mage, "antlion", mage.cell)
	panel.show_for(mage, f.actions, true)
	var end: Button = panel.find_child("end_sandstorm", true, false)
	var extend: Button = panel.find_child("extend_antlion", true, false)
	_check(panel.visible and end != null and extend != null and panel.find_child("extend_sandstorm", true, false) == null,
		"집중마다 끝내기가 있고 늘리기는 개미지옥에만 있음")
	end.pressed.emit()
	_check(ended == (["sandstorm"] as Array[String]) and extended.is_empty(), "한 번 누르면 그 집중만 끝냄")
	extend.pressed.emit()
	_check(extended == (["antlion"] as Array[String]) and ended.size() == 1, "1턴 더도 한 번에 됨")
	var row: Control = end.get_parent().get_parent()
	row.mouse_entered.emit()
	_check(hovers.back() == "sandstorm", "줄에 올리면 그 장판을 짚음")
	row.position = Vector2(-5000, -5000)
	end.mouse_exited.emit()
	_check(hovers.back() == "", "단추에서 바로 나가도 강조를 거둠")
	row.mouse_entered.emit()
	f.actions.end_concentration(mage, "sandstorm")
	panel.show_for(mage, f.actions, true)
	await process_frame
	_check(hovers.back() == "" and panel.find_child("end_sandstorm", true, false) == null, "줄이 바뀌면 강조를 거둠")
	panel.show_for(mage, f.actions, false)
	_check((panel.find_child("end_antlion", true, false) as Button).disabled, "동작 중에는 누를 수 없음")
	panel.free()


## 집중이 끝나는 때: 지속이 지난 시전자 턴 시작, 전투 불능, 기절, 새 전투. 끝나면 그 장판이 바로 사라진다.
func _test_concentration_ends() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.cast_sand(mage, "antlion", Vector2i(5, 5))
	_check(mage.antlion_turns == 1 and _antlions(f).size() == 9, "개미지옥은 다음 내 턴 시작까지")
	f.actions.status_clock.on_turn_started(mage)
	_check(mage.antlion_turns == 0 and _antlions(f).is_empty() and f.actions.grid.antlion_cells.is_empty()
		and f.logs.any(func(line: String) -> bool: return "집중 종료: 개미지옥 · 지속 시간 끝" in line), "다음 턴 시작에 집중이 끝나고 개미지옥이 사라짐")
	_check(f.actions.can_use(mage, "move"), "집중이 끝나면 이동할 수 있음")
	for reason: String in ["downed", "stun"]:
		var g: Fixture = _fixture()
		var caster: CombatUnit = g.units[0]
		caster.action_left = 2
		g.actions.cast_sand(caster, "antlion", Vector2i(5, 5))
		g.actions.cast_sand(caster, "sandstorm", Vector2i(5, 5))
		if reason == "stun":
			g.actions.status_clock.apply_status(g.units[2], caster, "stun")
		else:
			g.actions.resolution.damage(caster, caster.hit_points)
		_check(caster.concentrations().is_empty() and g.actions.get_grounds().is_empty(), "%s: 둘 다 끝나고 장판이 사라짐" % reason)
	var recast: Fixture = _fixture()
	var again: CombatUnit = recast.units[0]
	recast.actions.cast_sand(again, "antlion", Vector2i(5, 5))
	recast.actions.grounds.place_sand(again, Vector2i(3, 7), "antlion")
	_check(_antlions(recast).size() == 9 and Vector2i(3, 7) in _antlions(recast) and Vector2i(5, 5) not in _antlions(recast),
		"한 마법사의 개미지옥은 하나")
	var staged: Fixture = _fixture()
	staged.actions.cast_sand(staged.units[0], "antlion", Vector2i(5, 5))
	staged.units[0].begin_stage(false)
	_check(staged.units[0].concentrations().is_empty(), "새 전투에서는 집중이 없음")


## 두 우물이 없으면 바위벽 해제(보조 행동)도 집중을 끝낸다.
func _test_concentration_and_dismiss() -> void:
	_know_two_wells(false)
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var wall: CombatGrid.Prop = f.actions.props.place_wall(mage, Vector2i(4, 4))
	_check(f.actions.cast_sand(mage, "antlion", Vector2i(5, 5)) and f.actions.can_use(mage, "rock_wall"), "집중 중에도 해제를 고를 수 있음")
	_check(f.actions.rock_wall(mage, Vector2i(4, 4)) and wall not in f.actions.grid.props and mage.bonus_action_left == 0
		and mage.antlion_turns == 0 and _antlions(f).is_empty(), "해제하면 집중과 개미지옥이 끝남")
	f = _fixture()
	mage = f.units[0]
	f.actions.props.place_wall(mage, Vector2i(4, 4))
	f.actions.cast_sand(mage, "antlion", Vector2i(5, 5))
	_know_two_wells(true)
	_check(f.actions.can_use(mage, "rock_wall") and f.actions.rock_wall(mage, Vector2i(4, 4)), "두 우물이 있으면 하나를 유지하면서 해제")


## 장판 기록에 개미지옥을, 유닛에 집중을 저장하고 검증한다.
func _test_antlion_save() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.cast_sand(mage, "antlion", Vector2i(5, 5))
	var state: Dictionary = f.actions.save_state()
	var unit_data: Dictionary = mage.save_state(f.units)
	_check(CombatActions.is_valid_state(state, 4, Vector2i(10, 10)) and CombatUnit.is_valid_state(unit_data, 4, Vector2i(10, 10))
		and unit_data.get("antlion_turns") == 1, "개미지옥과 집중 저장은 유효")
	var g: Fixture = _fixture()
	g.units[0].load_state(unit_data, g.units)
	g.actions.load_state(state)
	_check(_antlions(g).size() == 9 and g.actions.grid.antlion_cells.size() == 9 and g.units[0].antlion_turns == 1
		and g.units[0].antlion_left == 0, "되돌리면 개미지옥·명중 불리 칸·집중·횟수가 같음")
	g.actions.status_clock.end_concentration(g.units[0], "antlion", "test")
	_check(_antlions(g).is_empty(), "되돌린 집중이 끝나면 되돌린 개미지옥도 사라짐")
	for broken_case: Array in [[3, 2, "기간"], [5, 10, "낮은 DC"], [5, 17, "높은 DC"], [4, [1], "진입 기록"], [2, "fissure", "종류(없앤 갈라진 대지)"]]:
		var broken: Dictionary = state.duplicate(true)
		var entry: Array = broken.grounds.filter(func(saved: Array) -> bool: return saved[2] == "antlion")[0]
		entry[broken_case[0]] = broken_case[1]
		_check(not CombatActions.is_valid_state(broken, 4, Vector2i(10, 10)), "개미지옥의 %s가 틀리면 거부" % broken_case[2])
	for bad: Variant in [3, -1]:
		var broken_unit: Dictionary = unit_data.duplicate(true)
		broken_unit.antlion_turns = bad
		_check(not CombatUnit.is_valid_state(broken_unit, 4, Vector2i(10, 10)), "잘못된 집중 턴 %s 거부" % str(bad))
	var stunned: Dictionary = unit_data.duplicate(true)
	stunned.stunned = true
	stunned.stun_source = 2
	_check(not CombatUnit.is_valid_state(stunned, 4, Vector2i(10, 10)), "기절한 채 집중하는 저장 거부")
	_know_two_wells(false)
	var both: Dictionary = unit_data.duplicate(true)
	both.sandstorm_turns = 2
	_check(not CombatUnit.is_valid_state(both, 4, Vector2i(10, 10)), "두 우물 없이 둘을 유지하는 저장 거부")
	_know_two_wells(true)
	_check(CombatUnit.is_valid_state(both, 4, Vector2i(10, 10)), "두 우물이 있으면 둘을 유지하는 저장은 유효")
	var warrior: Dictionary = f.units[1].save_state(f.units)
	warrior.antlion_turns = 1
	_check(not CombatUnit.is_valid_state(warrior, 4, Vector2i(10, 10)), "마법사가 아닌 유닛의 집중 거부")


## 전투 스냅샷: 개미지옥은 집중 중인 시전자에게만 있고, GameSave 파일 왕복 뒤에도 같다.
func _test_antlion_snapshot_round_trip() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.action_left = 2
	f.actions.cast_sand(mage, "antlion", Vector2i(5, 5))
	f.actions.cast_sand(mage, "sandstorm", Vector2i(5, 5))
	var progress: CombatActProgress = CombatActProgress.new(9)
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = f.units.map(func(unit: CombatUnit) -> Array: return [unit.kind, unit.is_ally])
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta
	var state: Dictionary = CombatSnapshot.capture_combat(progress, false, f.actions, loot, f.units, f.turns, mage)
	_check(CombatSnapshot.is_valid_combat(state, 9, lookup, loot), "개미지옥·집중·슬롯이 든 스냅샷 검증 통과")
	var orphan: Dictionary = state.duplicate(true)
	orphan.units[0].antlion_turns = 0
	_check(not CombatSnapshot.is_valid_combat(orphan, 9, lookup, loot), "집중하지 않는 시전자의 개미지옥은 거부")
	orphan = state.duplicate(true)
	orphan.units[0].sandstorm_turns = 0
	_check(not CombatSnapshot.is_valid_combat(orphan, 9, lookup, loot), "집중하지 않는 시전자의 모래폭풍은 거부")
	for kind: String in CombatGrounds.SAND_KINDS:
		var saved_ground: Array = state.grounds.filter(func(saved: Array) -> bool: return saved[2] == kind)[0]
		var stacked: Dictionary = state.duplicate(true)
		stacked.grounds.append(saved_ground.duplicate(true))
		_check(not CombatSnapshot.is_valid_combat(stacked, 9, lookup, loot), "%s: 한 칸에 겹친 저장은 거부" % kind)
		var far: Dictionary = state.duplicate(true)
		var corner: Array = saved_ground.duplicate(true)
		corner[1] = Vector2i(9, 9) if saved_ground[1].x < 5 else Vector2i.ZERO
		far.grounds.append(corner)
		_check(not CombatSnapshot.is_valid_combat(far, 9, lookup, loot), "%s: 3×3 밖에 흩어진 저장은 거부" % kind)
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
		func(_saved: Dictionary) -> CombatUnit: return null)
	_check(r.units[0].antlion_turns == 1 and r.units[0].sandstorm_turns == 2 and r.units[0].spell_slots == 2
		and _antlions(r).size() == 9 and _sand(r, "sandstorm").size() == 9
		and r.actions.grid.antlion_cells.size() == 9, "이어하기 복원 뒤 집중·슬롯·개미지옥이 같음")


## 모래갑옷: 보조 행동·슬롯 0·전투마다 2회, 사거리 0~3의 아군(본인 포함), AC +2, 이미 걸린 대상에게는 못 씀.
func _test_stone_armor_cast() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	_check(CombatActionRules.belongs_to(mage, "stone_armor") and not CombatActionRules.belongs_to(warrior, "stone_armor"),
		"모래갑옷은 마법사 스킬")
	_check(CombatActionRules.resource_of("stone_armor") == CombatUnit.TurnResource.BONUS_ACTION
		and CombatActionRules.uses_left(mage, "stone_armor") == 2, "보조 행동, 전투마다 2회")
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "stone_armor")
	_check(cells.size() == 2 and Vector2i(3, 4) in cells and Vector2i(3, 7) in cells, "고를 수 있는 칸은 본인과 아군뿐: " + str(cells))
	_check(f.actions.stone_armor_reason(mage, Vector2i(5, 4)) == "3칸 안의 아군만 고를 수 있음", "적은 고를 수 없음")
	var before: int = f.actions.grid.armor_class(warrior)
	_check(f.actions.stone_armor(mage, Vector2i(3, 7)), "아군에게 모래갑옷")
	_check(warrior.stone_armor_bonus == 2 and f.actions.grid.armor_class(warrior) == before + 2, "대상 AC +2")
	_check(mage.bonus_action_left == 0 and mage.action_left == 1 and mage.spell_slots == 3 and mage.stone_armor_left == 1,
		"보조 행동 1과 횟수 1을 쓰고 행동·마법 슬롯은 그대로")
	mage.bonus_action_left = 1
	_check(f.actions.stone_armor_reason(mage, Vector2i(3, 7)) == "이미 모래갑옷이 걸려 있음"
		and not f.actions.stone_armor(mage, Vector2i(3, 7)) and f.actions.grid.armor_class(warrior) == before + 2,
		"이미 걸린 대상에게 다시 쓸 수 없고 AC가 쌓이지 않음")
	_check(f.actions.stone_armor(mage, Vector2i(3, 4)) and mage.stone_armor_bonus == 2 and mage.stone_armor_left == 0, "본인에게도 걸 수 있음")
	mage.bonus_action_left = 1
	_check(not f.actions.can_use(mage, "stone_armor")
		and f.actions.unavailable_reason(mage, "stone_armor") == "이번 전투의 횟수를 모두 씀", "두 번 쓰면 이번 전투에는 못 씀")
	mage.begin_stage(false)
	_check(mage.stone_armor_left == 2 and mage.stone_armor_bonus == 0, "다음 전투에 2회로 회복하고 모래갑옷은 사라짐")
	var g: Fixture = _fixture()
	for case: Array in [[4, 1], [6, 1], [8, 2], [10, 2], [12, 3], [20, 3]]:
		g.units[0].growth.die_steps[CombatUnit.Ability.WILL] = 0
		CombatUnitDefinitions.ALLY_MAGE["abilities"][CombatUnit.Ability.WILL] = case[0]
		_check(CombatActionRules.stone_armor_bonus(g.units[0]) == case[1] and CombatActionRules.antlion_dc(case[0]) == 11 + CombatChecks.DIE_SIDES.find(case[0]),
			"의지 d%d: AC +%d, 개미지옥 DC는 10 + 단계" % case)
	CombatUnitDefinitions.ALLY_MAGE["abilities"][CombatUnit.Ability.WILL] = 8
	var status: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 0)
	_check(status.any(func(entry: Dictionary) -> bool: return entry.get("id") == "stone_armor"), "상태 줄에 모래갑옷 표시")


func _test_stone_armor_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "stone_armor")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check(idle == "모래갑옷\n좌클릭 아군 (본인 포함)", "고르기 전에는 고를 대상만: " + idle)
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
	warrior.stone_armor_bonus = 2
	f.actions.resolution.land(warrior, Vector2i(2, 7))
	_check(warrior.cell == Vector2i(2, 7) and warrior.stone_armor_bonus == 2, "강제 이동으로는 모래갑옷이 유지됨")
	f.actions.dice = _dice([], [])
	_check(await f.actions.move_to(warrior, Vector2i(2, 8)) and warrior.stone_armor_bonus == 0, "스스로 걸으면 모래갑옷이 사라짐")
	_check(f.logs.any(func(line: String) -> bool: return "모래갑옷 해제" in line), "해제를 로그에 남김")
	var g: Fixture = _fixture(1)
	var jumper: CombatUnit = g.units[1]
	jumper.stone_armor_bonus = 2
	g.actions.dice = _dice([], [])
	_check(await g.actions.jump_to(jumper, Vector2i(3, 9)) and jumper.cell == Vector2i(3, 9) and jumper.stone_armor_bonus == 0,
		"점프해도 모래갑옷이 사라짐")
	# 강철 돌진: 밀린 대상은 강제 이동이라 유지되고, 전진한 시전자는 스스로 움직여 풀린다.
	var c: Fixture = _fixture(1)
	var charger: CombatUnit = c.units[1]
	var pushed: CombatUnit = c.units[2]
	pushed.cell = Vector2i(3, 8)
	charger.stone_armor_bonus = 2
	pushed.stone_armor_bonus = 2
	c.actions.dice = _dice([19, 1], [20, 20])
	_check(await c.actions.steel_charge(charger, pushed) and charger.cell == Vector2i(3, 8)
		and pushed.cell == Vector2i(3, 9) and charger.stone_armor_bonus == 0 and pushed.stone_armor_bonus == 2,
		"강철 돌진: 전진한 시전자는 풀리고 밀린 대상은 유지")
	var h: Fixture = _fixture(1)
	h.units[1].stone_armor_bonus = 2
	h.actions.status_clock.on_incapacitated(h.units[1])
	_check(h.units[1].stone_armor_bonus == 0, "전투 불능이 되면 사라짐")


## 저장: 모래갑옷 상태와 남은 횟수를 유닛 저장에 담고 되돌린다. 잘못된 값은 거부한다.
func _test_stone_armor_save() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	f.actions.stone_armor(mage, Vector2i(3, 7))
	var data: Dictionary = f.units[1].save_state(f.units)
	var mage_data: Dictionary = mage.save_state(f.units)
	_check(data.get("stone_armor_bonus") == 2 and mage_data.get("stone_armor_left") == 1
		and CombatUnit.is_valid_state(data, 4, Vector2i(10, 10)) and CombatUnit.is_valid_state(mage_data, 4, Vector2i(10, 10)),
		"모래갑옷과 남은 횟수 저장은 유효")
	var g: Fixture = _fixture()
	g.units[1].load_state(data, g.units)
	g.units[0].load_state(mage_data, g.units)
	_check(g.units[1].stone_armor_bonus == 2 and g.units[0].stone_armor_left == 1
		and g.actions.grid.armor_class(g.units[1]) == f.actions.grid.armor_class(f.units[1]), "되돌리면 모래갑옷·AC·남은 횟수가 같음")
	var too_many: Dictionary = mage_data.duplicate(true)
	too_many.stone_armor_left = 3
	_check(not CombatUnit.is_valid_state(too_many, 4, Vector2i(10, 10)), "남은 횟수 3 거부")
	var downed: Dictionary = data.duplicate(true)
	downed.hit_points = 0
	_check(not CombatUnit.is_valid_state(downed, 4, Vector2i(10, 10)), "전투 불능 유닛의 모래갑옷 거부")
	var wrong: Dictionary = data.duplicate(true)
	wrong.stone_armor_bonus = true
	_check(not CombatUnit.is_valid_state(wrong, 4, Vector2i(10, 10)), "모래갑옷 값의 타입이 틀리면 거부")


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
			var sites: Array[Vector2i] = f.actions.grounds.sand_sites(center) if grid.is_aimable(center) else ([] as Array[Vector2i])
			if not sites.is_empty() and CombatGroundArt.antlion_center(sites, grid) != center:
				wrong.append(center)
	_check(wrong.is_empty(), "칸에서 되짚은 개미지옥 가운데가 다름: %s" % [wrong])
	_check(CombatGroundArt.antlion_region(Vector2i(4, 4), Vector2i(5, 5)) == Rect2(0, 0, 64, 32)
		and CombatGroundArt.antlion_region(Vector2i(6, 5), Vector2i(5, 5)) == Rect2(5 * 64, 0, 64, 32), "칸마다 구덩이의 제 조각을 씀")


## 마법사(3,4) 오른쪽에 적 셋을 한 줄로 세우고 (8,4)를 벽으로 막은 fixture. 적은 (4,4), (5,4), (6,4)이고 (7,4)가 비어 있다.
func _wave_fixture() -> Fixture:
	var f: Fixture = _fixture()
	var third: CombatUnit = CombatUnit.new()
	third.kind = CombatUnit.Kind.WARRIOR
	third.is_ally = false
	_created.append(third)
	f.units.append(third)
	for index: int in range(3):
		var enemy: CombatUnit = f.units[2 + index]
		enemy.kind = CombatUnit.Kind.WARRIOR
		enemy.cell = Vector2i(4 + index, 4)
		enemy.hit_points = enemy.get_max_hit_points()
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[0]])
	f.actions.initialize(f.units, f.turns)
	f.actions.grid.blocked_cells.append(Vector2i(8, 4))
	return f


func _cells_of(units: Array[CombatUnit]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(units.map(func(unit: CombatUnit) -> Vector2i: return unit.cell))
	return cells


## 지각 해일: 행동, 전투마다 1회(강화 2회), 상하좌우 한 줄 3칸, DC는 솜씨, 피해는 지능.
func _test_crust_wave_rules() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	_check(CombatActionRules.belongs_to(mage, "crust_wave") and not CombatActionRules.belongs_to(f.units[1], "crust_wave"), "마법사 스킬")
	_check(CombatActionRules.resource_of("crust_wave") == CombatUnit.TurnResource.ACTION
		and CombatActionRules.uses_left(mage, "crust_wave") == 1, "행동, 전투마다 1회")
	_check(CombatActionRules.save_dc(mage, "crust_wave") == CombatChecks.save_dc(mage.get_ability_sides(CombatUnit.Ability.FINESSE), 0, 0, 0)
		and CombatActionRules.damage_ability(mage, "crust_wave") == CombatUnit.Ability.INTELLIGENCE
		and CombatActionRules.SAVE_ABILITIES["crust_wave"] == CombatUnit.Ability.AGILITY, "DC는 솜씨, 피해는 지능, 내성은 민첩")
	_check(not f.actions.can_crust_wave(mage, mage.cell) and not f.actions.can_crust_wave(mage, Vector2i(-1, 4))
		and f.actions.can_crust_wave(mage, Vector2i(0, 9)), "자기 칸과 맵 밖을 뺀 아무 칸이 방향")
	for case: Array in [[Vector2i(9, 6), Vector2i(1, 0)], [Vector2i(0, 5), Vector2i(-1, 0)], [Vector2i(4, 9), Vector2i(0, 1)],
			[Vector2i(4, 5), Vector2i(1, 0)], [Vector2i(2, 0), Vector2i(0, -1)]]:
		_check(CombatGrid.straight_direction(mage.cell, case[0]) == case[1], "%s 쪽은 %s 방향" % case)
	# 맞을 유닛이 없어도 쓴다.
	_check(await f.actions.execute_command(mage, _wave_command(Vector2i(3, 0))), "대상 없이 사용")
	_check(mage.action_left == 0 and mage.bonus_action_left == 1 and mage.spell_slots == 3 and mage.crust_wave_left == 0,
		"행동 1과 횟수 1을 쓰고 마법 슬롯은 그대로")
	mage.action_left = 1
	_check(not f.actions.can_use(mage, "crust_wave") and f.actions.unavailable_reason(mage, "crust_wave") == "이번 전투의 횟수를 모두 씀",
		"전투마다 1회")
	mage.begin_stage(false)
	_check(mage.crust_wave_left == 1, "다음 전투에 회복")
	mage.growth.upgraded.append("crust_wave")
	mage.begin_stage(false)
	_check(mage.crust_wave_left == 2, "강화하면 전투마다 2회")


func _wave_command(facing: Vector2i) -> CombatActions.Command:
	var command: CombatActions.Command = CombatActions.Command.new()
	command.kind = CombatActions.Command.Kind.FACING
	command.action = "crust_wave"
	command.cell = facing
	return command


## 기획서의 두 그림(#1226): 모두 버티면 셋 다 1칸 밀려 부딪히고, 맨 뒤가 쓰러지면 둘이 2칸씩 밀려 부딪히지 않는다.
func _test_crust_wave_push() -> void:
	var f: Fixture = _wave_fixture()
	var mage: CombatUnit = f.units[0]
	var enemies: Array[CombatUnit] = f.units.slice(2)
	var full: int = enemies[0].hit_points
	var pushes: Array[CombatActions.WavePush] = f.actions.crust_wave_pushes(mage, Vector2i(9, 4))
	_check(pushes.map(func(push: CombatActions.WavePush) -> Vector2i: return push.path[-1]) == [Vector2i(7, 4), Vector2i(6, 4), Vector2i(5, 4)]
		and pushes.all(func(push: CombatActions.WavePush) -> bool: return push.collided), "미리보기: 먼 쪽부터 1칸씩, 셋 다 부딪힘")
	# 피해는 대상마다 따로(가까운 쪽부터), 내성은 부딪힌 유닛이 함께. 민첩 주사위로 1은 절대실패, 끝 면은 가장 높은 눈이다.
	var agility: int = enemies[0].get_ability_sides(CombatUnit.Ability.AGILITY)
	f.actions.dice = _dice([2, 3, 4, 1, agility, 1], [20, 20, 20, agility, agility, agility])
	_check(await f.actions.crust_wave(mage, Vector2i(9, 4)), "지각 해일 실행")
	_check(enemies.map(func(unit: CombatUnit) -> int: return full - unit.hit_points) == [6, 7, 8], "지능 피해를 대상마다 따로 굴림: %s" % [
		enemies.map(func(unit: CombatUnit) -> int: return full - unit.hit_points)])
	_check(_cells_of(enemies) == [Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4)], "세 적이 1칸씩 밀림: %s" % [_cells_of(enemies)])
	var saved: bool = CombatChecks.highest_value(agility) >= CombatActionRules.save_dc(mage, "crust_wave")
	_check(enemies[0].is_stunned and enemies[1].is_stunned != saved and enemies[2].is_stunned, "내성굴림에 실패한 유닛만 기절")
	_check(not f.actions.busy and f.units[1].cell == Vector2i(3, 7), "줄 밖의 유닛은 그대로")
	var g: Fixture = _wave_fixture()
	g.units[4].hit_points = 1
	g.actions.dice = _dice([2, 2, 2], [20, 20, 20])
	_check(await g.actions.crust_wave(g.units[0], Vector2i(4, 4)), "맨 뒤가 쓰러지는 지각 해일")
	_check(g.units[4].hit_points == 0 and g.units[2].cell == Vector2i(6, 4) and g.units[3].cell == Vector2i(7, 4)
		and not g.units[2].is_stunned and not g.units[3].is_stunned, "빈자리로 2칸씩 밀리고 부딪히지 않음")
	# 무기의 피해 보정은 다른 스킬처럼 더한다(능력치 기획서 4-9).
	var armed: Fixture = _fixture()
	armed.units[0].weapon = {"stats": {"damage_bonus": 2}}
	armed.actions.dice = _dice([2, 1], [20])
	await armed.actions.crust_wave(armed.units[0], Vector2i(4, 4))
	_check(armed.actions.last_damage == 8 and armed.units[2].cell == Vector2i(6, 4), "피해 6 + 보정 2, 뒤의 적 앞에서 멈추면 부딪힘")
	_check(armed.actions.last_save != null, "1칸만 밀려 내성굴림")


## 벽·바위벽·상자에서 줄이 멈추고, 보스는 피해만 받고 벽이 된다. 아군도 맞고 밀린다. 오르막은 막는다.
func _test_crust_wave_blockers() -> void:
	var f: Fixture = _wave_fixture()
	f.actions.grid.blocked_cells.clear()
	f.units[3].cell = Vector2i(5, 7)
	f.actions.props.create(Vector2i(5, 4), "crate")
	f.actions.dice = _dice([2, 1], [20])
	await f.actions.crust_wave(f.units[0], Vector2i(4, 4))
	_check(f.units[2].cell == Vector2i(4, 4) and f.units[2].is_stunned and f.units[4].hit_points == f.units[4].get_max_hit_points()
		and f.actions.grid.prop_at(Vector2i(5, 4)).hit_points > 0, "상자 앞에서 멈추고 너머에는 닿지 않음, 밀릴 칸이 없으면 부딪힘")
	var b: Fixture = _wave_fixture()
	var boss: CombatUnit = b.units[3]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = boss.get_max_hit_points()
	_check(boss.is_boss(), "가운데는 보스")
	var pushes: Array[CombatActions.WavePush] = b.actions.crust_wave_pushes(b.units[0], Vector2i(4, 4))
	_check(not pushes[1].collided and pushes[1].path.is_empty() and pushes[2].collided and pushes[2].path.is_empty(), "보스는 밀리지 않고 뒤의 유닛에게 벽")
	b.actions.dice = _dice([2, 2, 2, 1, 1], [20, 20, 20])
	await b.actions.crust_wave(b.units[0], Vector2i(4, 4))
	_check(boss.cell == Vector2i(5, 4) and not boss.is_stunned and boss.hit_points == boss.get_max_hit_points() - 6
		and b.units[2].cell == Vector2i(4, 4) and b.units[2].is_stunned and b.units[4].cell == Vector2i(7, 4), "보스는 피해만, 앞의 적은 보스에 부딪힘")
	var a: Fixture = _fixture()
	a.units[1].cell = Vector2i(3, 5)
	a.actions.grid.heights[Vector2i(3, 7)] = 1
	a.actions.dice = _dice([2, 1], [20])
	await a.actions.crust_wave(a.units[0], Vector2i(3, 8))
	_check(a.units[1].hit_points == a.units[1].get_max_hit_points() - 6 and a.units[1].cell == Vector2i(3, 6) and a.units[1].is_stunned,
		"아군도 맞고 밀리며, 오르막은 막음")
	var h: Fixture = _fixture()
	h.actions.grid.heights[Vector2i(4, 4)] = 1
	h.actions.grid.heights[Vector2i(5, 4)] = 2
	_check(h.actions.grid.crust_wave_cells(Vector2i(3, 4), Vector2i(1, 0)) == [Vector2i(4, 4)], "마법사와 높이 차가 2인 칸 앞에서 멈춤")
	_check(h.actions.grid.crust_wave_cells(Vector2i(1, 4), Vector2i(-1, 0)) == [Vector2i(0, 4)], "맵 끝에서 멈춤")


## 낭떠러지로 밀리면 떨어지고, 비운 자리로 뒤의 유닛이 이어서 밀린다. 높은 곳에서 밀리면 낙하 피해를 받는다.
func _test_crust_wave_falls() -> void:
	var f: Fixture = _wave_fixture()
	f.actions.grid.pits.append(Vector2i(7, 4))
	var pushes: Array[CombatActions.WavePush] = f.actions.crust_wave_pushes(f.units[0], Vector2i(4, 4))
	_check(pushes.map(func(push: CombatActions.WavePush) -> int: return push.path.size()) == [1, 2, 2]
		and pushes.all(func(push: CombatActions.WavePush) -> bool: return not push.collided), "미리보기: 떨어진 자리는 비므로 뒤도 끝까지 밀림")
	f.actions.dice = _dice([2, 2, 2], [20, 20, 20])
	await f.actions.crust_wave(f.units[0], Vector2i(4, 4))
	_check(f.units[4].hit_points == 0 and f.units[3].hit_points == 0 and f.units[2].cell == Vector2i(6, 4) and not f.units[2].is_stunned,
		"두 적이 차례로 떨어지고 맨 앞은 2칸 밀림")
	var h: Fixture = _fixture()
	h.units[3].cell = Vector2i(0, 0)
	for cell: Vector2i in [Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4)]:
		h.actions.grid.heights[cell] = 3
	var full: int = h.units[2].hit_points
	var fall: int = h.actions.resolution.fall_damage_from(h.units[2], Vector2i(5, 4), Vector2i(6, 4))
	h.actions.dice = _dice([2], [20])
	await h.actions.crust_wave(h.units[0], Vector2i(4, 4))
	_check(fall > 0 and h.units[2].cell == Vector2i(7, 4) and h.units[2].hit_points == maxi(0, full - 6 - fall), "높은 곳에서 밀리면 낙하 피해")


## 조준: 마우스가 가리키는 쪽을 미리 보이고, 한 번 누르면 방향을 고정하고 같은 쪽을 다시 누르면 쓴다.
func _test_crust_wave_selection() -> void:
	var f: Fixture = _wave_fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "crust_wave")
	var idle: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check("밀어낼 방향" in idle.target_note and idle.wave_pushes.is_empty() and Vector2i(6, 4) in idle.action_range_cells
		and Vector2i(3, 1) in idle.action_range_cells and Vector2i(7, 4) not in idle.action_range_cells, "고르기 전에는 네 방향의 칸을 보임: " + idle.target_note)
	_check(selection.set_hover_cell(Vector2i(8, 5), f.actions), "가리키는 칸이 바뀌면 다시 그림")
	var hovered: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(hovered.wave_pushes.size() == 3 and hovered.action_range_cells == [Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4)], "가리킨 쪽의 줄과 밀리는 길")
	_check(hovered.stun_chances.size() == 3 and hovered.unit_notes.is_empty()
		and is_equal_approx(hovered.stun_chances[f.units[2]], 1.0 - CombatActionRules.save_chance(mage, f.units[2], "crust_wave")), "부딪히는 유닛마다 기절 확률")
	_check(selection.choose_facing(mage, f.actions, Vector2i(8, 5)).is_empty(), "첫 클릭은 방향만 고정")
	selection.set_hover_cell(Vector2i(3, 9), f.actions)
	var locked: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(locked.wave_pushes.size() == 3 and "밀어내기" in locked.target_note, "고정하면 마우스를 옮겨도 그대로: " + locked.target_note)
	_check(selection.choose_facing(mage, f.actions, Vector2i(3, 9)).is_empty(), "다른 쪽을 누르면 방향을 바꿈")
	var ally: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check("아군도 맞음: 아군 전사" in ally.target_note and ally.wave_pushes.size() == 1 and ally.stun_chances.is_empty(), "아군이 맞으면 경고: " + ally.target_note)
	_check(selection.choose_facing(mage, f.actions, Vector2i(3, 2)).is_empty()
		and "대상 없음" in selection.build_preview(mage, f.actions, f.units).target_note, "맞을 유닛이 없으면 알림")
	selection.choose_facing(mage, f.actions, Vector2i(9, 4))
	var command: CombatSelection.Command = selection.choose_facing(mage, f.actions, Vector2i(5, 4))
	_check(command.kind == CombatSelection.Command.Kind.FACING and command.action == "crust_wave" and command.cell == Vector2i(4, 4), "같은 쪽을 다시 누르면 실행 명령")
	f.actions.grid.pits.append(Vector2i(7, 4))
	selection.choose_action(mage, f.actions, "crust_wave")
	selection.choose_facing(mage, f.actions, Vector2i(9, 4))
	var fall: CombatSelection.Preview = selection.build_preview(mage, f.actions, f.units)
	_check(fall.unit_notes[f.units[4]] == "낙사" and fall.stun_chances.is_empty(), "낭떠러지로 밀리면 낙사, 기절은 없음")
	_test_crust_wave_phalanx_preview()
	var warrior: CombatUnit = f.units[1]
	_check("지각 해일" in "\n".join(CombatSkillGuide.ability_uses(warrior, CombatUnit.Ability.AGILITY)), "아군의 민첩 내성에도 적음")


## 밀린 결과를 알리는 사이에 전투를 새로 시작하면 옛 대상의 내성굴림을 하지 않는다.
func _test_crust_wave_restart() -> void:
	var f: Fixture = _fixture()
	f.units[2].cell = Vector2i(4, 4)
	f.actions.grid.blocked_cells.append(Vector2i(6, 4))
	f.actions.dice = _dice([2], [20])
	var started: int = f.actions.resolution.revision
	var restart: Callable = func() -> void:
		if f.units[2].cell == Vector2i(5, 4) and f.actions.resolution.revision == started:
			f.actions.initialize(f.units, f.turns)
	f.actions.changed.connect(restart)
	_check(await f.actions.crust_wave(f.units[0], Vector2i(9, 4)) and f.actions.last_save == null and not f.units[2].is_stunned,
		"새 전투에는 앞 전투의 내성굴림이 없음")


## 강화한 팔랑크스는 밀린 뒤의 자리에서 내성굴림에 더하므로 기절 확률도 그 자리로 센다.
func _test_crust_wave_phalanx_preview() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var archer: CombatUnit = f.units[3]
	f.units[1].growth.upgraded.append("phalanx")
	f.units[1].cell = Vector2i(5, 3)
	f.units[2].cell = Vector2i(8, 8)
	archer.is_ally = true
	archer.cell = Vector2i(4, 4)
	f.actions.grid.blocked_cells.append(Vector2i(6, 4))
	_check(f.actions.grid.phalanx_save_bonus(archer) == 0, "밀리기 전에는 전사와 떨어져 있음")
	var pushes: Array[CombatActions.WavePush] = f.actions.crust_wave_pushes(mage, Vector2i(9, 4))
	_check(pushes.size() == 1 and pushes[0].collided and pushes[0].save_bonus > 0, "부딪힌 자리가 전사 옆이면 내성굴림에 더함")
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "crust_wave")
	selection.choose_facing(mage, f.actions, Vector2i(9, 4))
	var shown: float = selection.build_preview(mage, f.actions, f.units).stun_chances[archer]
	archer.cell = pushes[0].path[-1]
	_check(f.actions.grid.phalanx_save_bonus(archer) == pushes[0].save_bonus and is_equal_approx(shown,
		1.0 - CombatActionRules.save_chance(mage, archer, "crust_wave", pushes[0].save_bonus)), "미리 보인 확률이 밀린 뒤의 굴림과 같음")
	f.actions.grid.pits.append(f.units[1].cell)
	_check(f.actions.grid.phalanx_save_bonus(archer, {f.units[1]: f.units[1].cell}) == 0, "전사가 낭떠러지로 떨어지면 더하지 않음")


## 남은 횟수를 저장하고, 강화하지 않은 마법사의 2회는 거부한다.
func _test_crust_wave_save() -> void:
	var f: Fixture = _fixture()
	f.units[0].crust_wave_left = 0
	var data: Dictionary = f.units[0].save_state(f.units)
	_check(data.crust_wave_left == 0 and CombatUnit.is_valid_state(data, 4, Vector2i(10, 10)), "남은 횟수를 저장")
	var restored: CombatUnit = _fixture().units[0]
	restored.load_state(data, f.units)
	_check(restored.crust_wave_left == 0, "이어하기에서 되돌림")
	data.crust_wave_left = 2
	_check(not CombatUnit.is_valid_state(data, 4, Vector2i(10, 10)), "강화 없이 2회는 거부")
	f.units[0].growth.upgraded.append("crust_wave")
	f.units[0].crust_wave_left = 2
	_check(CombatUnit.is_valid_state(f.units[0].save_state(f.units), 4, Vector2i(10, 10)), "강화했으면 2회 허용")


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
	g.units[0].antlion_turns = 1
	g.units[0].sandstorm_turns = 1
	_check(g.actions.can_use(g.units[0], "rock_sled") and CombatActionRules.concentration_breaks(g.units[0], "rock_sled").size() == 2,
		"집중 2개면 하나를 끝내고 씀")
	var h: Fixture = _fixture()
	h.units[0].spell_slots = 0
	_check(not h.actions.can_use(h.units[0], "rock_sled")
		and h.actions.unavailable_reason(h.units[0], "rock_sled") == "마법 슬롯을 모두 씀", "슬롯이 없으면 쓸 수 없음")
	_check("거리 제한 없음" in CombatActionRules.range_text(mage, "rock_sled"), "호버 사거리 줄")


## 바위 썰매 실행: 대상의 이동력을 쓰지 않고, 기회 공격·개미지옥 탈출 판정 없이 옮기며, 모래갑옷은 남는다.
## 마법사 본인에게 써도 집중을 시작하지 않는다.
func _test_rock_sled_cast() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(2, 7)
	warrior.stone_armor_bonus = 2
	f.actions.grounds.place_sand(mage, Vector2i(3, 7), "antlion")
	var steps: int = warrior.movement_left
	f.actions.dice = _dice([], [])
	var command: CombatActions.Command = CombatActions.Command.new()
	command.kind = CombatActions.Command.Kind.AIM
	command.action = "rock_sled"
	command.cell = Vector2i(3, 7)
	command.destination = Vector2i(6, 8)
	_check(await f.actions.execute_command(mage, command) and warrior.cell == Vector2i(6, 8), "아군을 목적지로 옮김")
	_check(warrior.movement_left == steps and warrior.stone_armor_bonus == 2, "대상의 이동력은 그대로이고 모래갑옷도 남음")
	_check(enemy.reaction_left == 1 and warrior.hit_points == warrior.get_max_hit_points(), "주변 적의 기회 공격 없음")
	_check(not f.logs.any(func(line: String) -> bool: return "탈출" in line), "개미지옥 탈출 판정 없음")
	_check(mage.action_left == 0 and mage.spell_slots == CombatActionRules.SPELL_SLOTS - 1 and mage.antlion_turns == 0,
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
		and self_mage.movement_left == walk and self_mage.antlion_turns == 0,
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
		and fairy.hit_points == 10, "빈 땅 칸에 솜씨 d10의 면 수만큼 HP를 가진 아군 소환수")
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
	g.units[0].antlion_turns = 1
	g.units[0].sandstorm_turns = 1
	_check(g.actions.can_use(g.units[0], "stone_fairy") and CombatActionRules.concentration_breaks(g.units[0], "stone_fairy").size() == 2,
		"집중 2개면 하나를 끝내고 부름")
	var w: Fixture = _fixture()
	_summon(w, Vector2i(2, 6))
	_check(w.actions.cast_sand(w.units[0], "antlion", Vector2i(5, 5)) and w.units[0].antlion_turns > 0,
		"같은 턴에 부른 뒤 집중 스킬(행동)을 쓸 수 있음")


## 칸: 사거리 1~3, 시전자와 높이 차 1 이하, 빈 칸(유닛·벽·오브젝트·낭떠러지 불가, 물 칸은 가능).
func _test_stone_fairy_aim() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var cells: Array[Vector2i] = f.actions.aim_cells(mage, "stone_fairy")
	_check(Vector2i(3, 5) in cells and Vector2i(6, 7) in cells and Vector2i(3, 4) not in cells and Vector2i(3, 8) not in cells,
		"사거리 1~3(대각선 포함): 발밑과 4칸은 제외")
	_check(Vector2i(5, 4) not in cells and f.actions.stone_fairy_reason(mage, Vector2i(5, 4)) == "빈 칸이 아님",
		"유닛이 있는 칸은 불가")
	f.actions.grid.heights[Vector2i(3, 6)] = 2
	f.actions.grid.pits.append(Vector2i(2, 5))
	f.actions.grid.water_cells.append(Vector2i(4, 5))
	f.actions.create_prop(Vector2i(2, 4), "crate")
	_check(f.actions.stone_fairy_reason(mage, Vector2i(3, 6)) == "높이가 2 이상 차이 남", "높이 차 2는 불가")
	for cell: Vector2i in [Vector2i(2, 5), Vector2i(2, 4)]:
		_check(cell not in f.actions.aim_cells(mage, "stone_fairy"), "낭떠러지·오브젝트 칸은 불가: %s" % cell)
	_check(Vector2i(4, 5) in f.actions.aim_cells(mage, "stone_fairy"), "물 칸에도 부름")
	_check(not f.actions.summon_stone_fairy(mage, Vector2i(3, 6)) and mage.stone_fairy_left == 1, "고를 수 없는 칸이면 쓰지 않음")


## 수치: HP는 마법사 솜씨 주사위의 면 수, AC 3, 이동력 3, 근접 힘 d12(절대성공 1면), 기회 공격 가능. 동작은 이동·기본 공격·기회 공격뿐이다.
func _test_stone_fairy_stats() -> void:
	var f: Fixture = _fixture()
	var fairy: CombatUnit = _summon(f)
	_check(fairy.get_max_hit_points() == 10 and fairy.get_armor_class() == 3 and fairy.get_movement() == 3
		and fairy.get_attack_range() == 1 and fairy.get_ability_sides(CombatUnit.Ability.STRENGTH) == 12 and fairy.get_absolute_faces(CombatUnit.Ability.STRENGTH) == 1
		and fairy.get_attack_ability() == CombatUnit.Ability.STRENGTH and fairy.get_attack_bonus() == 0
		and fairy.get_damage_bonus() == 0 and fairy.hit_points == 10, "HP 솜씨 d10 면 수·AC 3·이동력 3·근접 힘 d12 절대성공 1면")
	_check(fairy.get_display_name() == "돌멩이 요정" and fairy.get_art_id() == "stone_fairy", "이름과 그림")
	for action: String in ["attack", "opportunity"]:
		_check(CombatActionRules.belongs_to(fairy, action), "요정의 동작: %s" % action)
	for action: String in ["jump", "shove", "potion", "mana_potion", "oil_bottle", "counter", "stone_fairy", "keystone", "sweep"]:
		_check(not CombatActionRules.belongs_to(fairy, action), "요정에게 없는 동작: %s" % action)
	_check(f.actions.can_target(fairy, f.units[2], "attack") == false, "주변이 아닌 적은 공격할 수 없음")
	f.units[2].cell = Vector2i(5, 6)
	_check(f.actions.can_target(fairy, f.units[2], "attack"), "주변의 적을 근접 공격")
	f.units[2].cell = Vector2i(5, 7)
	_check(f.actions.can_target(fairy, f.units[2], "attack"), "대각선 적도 근접 공격(주변 8칸)")


## 피해는 마법사 지능 굴림의 절반(올림)이다. 지능 장비는 따르고 무기의 피해 보정은 더하지 않는다. 오브젝트도 같다.
func _test_stone_fairy_damage() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.weapon = {"stats": {"intelligence_modifier": 1, "damage_bonus": 5}}
	var fairy: CombatUnit = _summon(f)
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(5, 6)
	f.turns.select_unit(fairy)
	# 명중은 힘 d12, 피해는 마법사의 지능 d20: 면 3의 눈 7에 장비 +1, 절반은 4다.
	f.actions.dice = _dice([11, 3], [12, 20])
	_check(await f.actions.attack(fairy, target) and target.hit_points == target.get_max_hit_points() - 4, "지능 굴림 8의 절반: %d" % f.actions.last_damage)
	_check(f.logs.any(func(line: String) -> bool: return "지능 d20+1 → 8 ÷ 2 → 4" in line), "로그에 마법사의 주사위: " + "\n".join(f.logs))
	_check(not fairy.bonus_shove, "보통 명중에는 밀치기를 얻지 않음")
	var details: String = CombatActionRules.details(fairy, "attack")
	_check("힘 d12" in details and "지능 d20+1 절반" in details, "요정의 공격 설명: " + details)
	_check("공격: 명중" in CombatSkillGuide.ability_uses(fairy, CombatUnit.Ability.STRENGTH), "힘은 명중에만 씀")
	fairy.action_left = 1
	var crate: CombatGrid.Prop = f.actions.props.create(Vector2i(3, 6), "crate")
	var durability: int = crate.hit_points
	f.actions.dice = _dice([3], [20])
	_check(await f.actions.attack_prop(fairy, crate) and crate.hit_points == maxi(0, durability - 4), "상자에도 같은 피해")


## 공격이 절대성공이면 그 턴에만 밀치기를 한 번 쓴다.
func _test_stone_fairy_bonus_shove() -> void:
	var f: Fixture = _fixture()
	var fairy: CombatUnit = _summon(f)
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(5, 6)
	f.turns.select_unit(fairy)
	_check(f.actions.grid.attack_preview(fairy, target).absolute_bonus == "그 턴에 밀치기 1번"
		and f.actions.grid.attack_preview(fairy, target).absolute_faces == 1, "조준 계산에 보너스를 적음")
	_check(not f.actions.can_target(fairy, target, "shove"), "절대성공 전에는 밀치기가 없음")
	f.actions.dice = _dice([12, 2], [12, 20])
	await f.actions.attack(fairy, target)
	_check(fairy.bonus_shove and CombatActionRules.belongs_to(fairy, "shove") and f.actions.can_target(fairy, target, "shove"), "절대성공이면 밀치기를 얻음")
	_check(f.logs.any(func(line: String) -> bool: return "절대성공: 이번 턴에 밀치기 1번" in line), "로그로 알림")
	var data: Dictionary = fairy.save_state(f.units)
	_check(data.bonus_shove and CombatUnit.is_valid_state(data, 5, Vector2i(10, 10)), "얻은 밀치기를 저장")
	var forged: Dictionary = f.units[1].save_state(f.units)
	forged.bonus_shove = true
	_check(not CombatUnit.is_valid_state(forged, 5, Vector2i(10, 10)), "요정이 아닌 유닛의 보너스는 거부")
	f.actions.dice = _dice([1], [target.get_ability_sides(CombatUnit.Ability.STRENGTH)])
	_check(f.actions.shove(fairy, target) and target.cell == Vector2i(6, 6) and not fairy.bonus_shove, "한 번 밀치면 사라짐")
	_check(not CombatActionRules.belongs_to(fairy, "shove"), "두 번은 못 씀")
	fairy.bonus_shove = true
	ScriptedDice.start_turn(fairy)
	_check(not fairy.bonus_shove, "다음 턴으로 넘어가지 않음")


## 강화하면 전투마다 두 번 부른다. 동시에 한 마리라 첫 요정이 쓰러진 뒤에 다시 부른다.
func _test_stone_fairy_upgrade() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.growth.upgraded.append("stone_fairy")
	mage.begin_stage(false)
	_check(mage.stone_fairy_left == 2, "강화하면 전투마다 2회")
	var first: CombatUnit = _summon(f)
	mage.bonus_action_left = 1
	_check(mage.stone_fairy_left == 1 and not f.actions.can_use(mage, "stone_fairy"), "살아 있으면 횟수가 남아도 못 부름")
	f.actions.incapacitate(first)
	_check(f.actions.can_use(mage, "stone_fairy"), "쓰러지면 다시 부를 수 있음")
	var second: CombatUnit = _summon(f)
	_check(second.hit_points == 10 and mage.stone_fairy_left == 0, "두 번째 요정")
	# 쓰러진 첫 요정은 HP 0으로 함께 저장된다.
	var loot: CombatLoot = CombatLoot.new()
	var progress: CombatActProgress = CombatActProgress.new(9)
	progress.stage_index = 4
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = f.units.slice(0, 4).map(func(unit: CombatUnit) -> Array: return [unit.kind, unit.is_ally])
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta
	var state: Dictionary = CombatSnapshot.capture_combat(progress, false, f.actions, loot, f.units, f.turns, mage)
	_check(state.units.size() == 6 and CombatSnapshot.is_valid_combat(state, 9, lookup, loot), "두 번째 요정을 부른 전투도 이어하기 가능")
	var hardy: Dictionary = state.duplicate(true)
	hardy.units[5].hit_points = 11
	_check(not CombatSnapshot.is_valid_combat(hardy, 9, lookup, loot), "두 번째 요정의 HP도 솜씨 면 수까지")
	var both: Dictionary = state.duplicate(true)
	both.units[4].hit_points = 5
	both.turns.order.append(4)
	_check(not CombatSnapshot.is_valid_combat(both, 9, lookup, loot), "살아 있는 요정이 둘이면 거부")
	var unused: Dictionary = state.duplicate(true)
	unused.units[0].stone_fairy_left = 1
	_check(not CombatSnapshot.is_valid_combat(unused, 9, lookup, loot), "요정이 쓴 횟수보다 많으면 거부")


## 강화한 바위 썰매는 전투마다 첫 번째가 마법 슬롯을 쓰지 않는다.
func _test_rock_sled_upgrade() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	mage.growth.upgraded.append("rock_sled")
	mage.spell_slots = 0
	_check(f.actions.can_use(mage, "rock_sled") and f.actions.can_use(mage, "antlion"), "슬롯이 없어도 첫 썰매는 씀. 개미지옥은 슬롯을 쓰지 않음")
	_check(CombatActionRules.act_uses_text(mage, "rock_sled") == "이번에는 마법 슬롯 소모 없음", "설명에 알림")
	f.actions.dice = _dice([], [])
	_check(await f.actions.rock_sled(mage, Vector2i(3, 7), Vector2i(3, 9)) and mage.spell_slots == 0 and mage.free_sled_left == 0, "슬롯을 쓰지 않음")
	mage.action_left = 1
	_check(not f.actions.can_use(mage, "rock_sled"), "두 번째는 슬롯이 있어야 함")
	mage.spell_slots = 2
	_check(await f.actions.rock_sled(mage, Vector2i(3, 9), Vector2i(3, 7)) and mage.spell_slots == 1, "두 번째는 1칸 소모")
	mage.begin_stage(false)
	_check(mage.free_sled_left == 1 and mage.spell_slots == 2, "다음 전투에 다시 공짜")
	var data: Dictionary = mage.save_state(f.units)
	data.free_sled_left = 2
	_check(not CombatUnit.is_valid_state(data, 4, Vector2i(10, 10)), "2회는 거부")


func _test_stone_fairy_preview_note() -> void:
	var f: Fixture = _fixture()
	var mage: CombatUnit = f.units[0]
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(mage, f.actions, "stone_fairy")
	var idle: String = selection.build_preview(mage, f.actions, f.units).target_note
	_check(idle == "돌멩이 요정\n좌클릭 빈 칸", "고르기 전에는 고를 칸만: " + idle)
	_check(selection.choose_aim(mage, f.actions, Vector2i(4, 6)).is_empty(), "첫 클릭은 미리보기")
	var command: CombatSelection.Command = selection.choose_aim(mage, f.actions, Vector2i(4, 6))
	_check(command.kind == CombatSelection.Command.Kind.AIM and command.action == "stone_fairy", "같은 칸 재클릭은 AIM 명령")
	var details: String = CombatActionRules.details(mage, "stone_fairy")
	_check("사거리: 1~3칸의 빈 칸" in details and "HP 10 · AC 3" in details and "힘 d12" in details and "지능 d20 절반(올림)" in details, "호버 설명: " + details)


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
	mage.antlion_turns = 2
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
			return unit)
	var restored: CombatUnit = r.units.back()
	_check(restored.summoner == r.units[0] and restored.get_max_hit_points() == 10, "이어하기에서도 마법사와 이어짐")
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
	var hardy: Dictionary = state.duplicate(true)
	hardy.units[4].hit_points = 11
	_check(not CombatSnapshot.is_valid_combat(hardy, 9, lookup, loot), "요정의 HP가 솜씨 면 수보다 크면 거부")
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
	# 요정(마법사 이니셔티브 6) 먼저: 힘 d12 명중·지능 d20 피해, 다음 전사: 건강 d12 빗나감(절대실패).
	f.actions.dice = _dice([11, 1, 1], [12, 20, 12])
	_check(await f.actions.move_to(enemy, Vector2i(5, 8)) and enemy.cell == Vector2i(5, 8), "기회 공격을 버티고 이동을 마침")
	_check(_opportunity_logs(f) == ["돌멩이 요정 기회 공격: 사용", "아군 전사 기회 공격: 사용"],
		"마법사가 빠르면 요정이 먼저: " + str(_opportunity_logs(f)))
	_check(fairy.reaction_left == 0 and f.units[1].reaction_left == 0, "둘 다 각자의 반응을 씀")
	var g: Fixture = _opportunity_fixture(2, 7)
	g.actions.replay_answers = [false, true]
	# 전사(7)가 먼저 묻고 넘김, 요정은 명중하고 피해 3(지능 6의 절반).
	g.actions.dice = _dice([11, 1], [12, 20])
	_check(await g.actions.move_to(g.units[2], Vector2i(5, 8)), "이동")
	_check(_opportunity_logs(g) == ["아군 전사 기회 공격: 넘기기", "돌멩이 요정 기회 공격: 사용"],
		"전사가 빠르면 전사부터 묻고, 넘겨도 다음 유닛에게 묻는다: " + str(_opportunity_logs(g)))
	_check(g.units[1].reaction_left == 1 and g.units[4].reaction_left == 0, "넘긴 유닛의 반응은 남음")
	_check(g.units[2].hit_points == g.units[2].get_max_hit_points() - 3, "요정의 기회 공격도 마법사 지능의 절반")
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
	_check(prompts.size() == 2 and prompts[0].begins_with("돌멩이 요정 → ") and prompts[1].begins_with("전사 → "),
		"창마다 누구의 기회 공격인지 적음: " + str(prompts))


## #1025: 적이 소환수를 향해 이동하면 요정은 반응하지 않고, 떠나는 전사만 기회 공격한다. 요정 곁을 떠날 때 요정이 공격한다.
func _test_opportunity_toward_summon() -> void:
	var f: Fixture = _fixture()
	var fairy: CombatUnit = _summon(f, Vector2i(5, 6))
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(3, 6)
	f.turns.current_unit = enemy
	f.actions.replay_answers = [true]
	f.actions.dice = _dice([1], [12])
	_check(await f.actions.move_to(enemy, Vector2i(4, 5)) and enemy.cell == Vector2i(4, 5), "적이 요정 쪽으로 이동")
	_check(_opportunity_logs(f) == ["아군 전사 기회 공격: 사용"] and fairy.reaction_left == 1,
		"다가오는 적에게 요정은 반응하지 않음: " + str(_opportunity_logs(f)))
	enemy.movement_left = 4
	f.actions.replay_answers = [true]
	f.actions.dice = _dice([11, 1], [12, 20])
	_check(await f.actions.move_to(enemy, Vector2i(4, 4)), "적이 요정 곁을 떠남")
	_check(_opportunity_logs(f).size() == 2 and _opportunity_logs(f)[1] == "돌멩이 요정 기회 공격: 사용"
		and fairy.reaction_left == 0, "떠날 때 요정이 기회 공격")


## #1025: 앞선 기회 공격이 명중해 이동 정지(괴력의 사내)로 멈추면 남은 유닛은 묻지 않고 반응도 쓰지 않는다.
func _test_opportunity_after_stop() -> void:
	var f: Fixture = _opportunity_fixture(2, 7)
	f.actions.replay_answers = [true]
	# 전사 명중 23·피해 6 → 괴력의 사내로 이동 정지.
	f.actions.dice = _dice([12, 1], [12, 12])
	_check(await f.actions.move_to(f.units[2], Vector2i(5, 8)), "이동 시도")
	_check(f.units[2].cell == Vector2i(4, 7) and f.units[2].movement_left == 0, "명중하면 이동 정지")
	_check(_opportunity_logs(f) == ["아군 전사 기회 공격: 사용"] and f.units[4].reaction_left == 1
		and f.actions.replay_answers.is_empty(), "요정은 묻지 않고 반응을 쓰지 않음: " + str(_opportunity_logs(f)))
