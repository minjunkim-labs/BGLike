extends SceneTree
## 마법사 유니크 지하수의 인도자·흑요석 로브(#1026). 유니크 아이템 검증 기준 43~52번.

const ScriptedDice = preload("res://tests/scripted_dice.gd")
const BattleScene = preload("res://scenes/combat/battle.tscn")
const MAP_SIZE: Vector2i = Vector2i(10, 10)

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("Combat unique mage: timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	preload("res://tests/monster_baseline.gd").learn_all_skills()
	var directory: String = "user://tests/unique-mage/%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	_test_43_48_requirements_and_drops()
	await _test_43_48_preparation_buttons()
	_test_44_equip_swap_slots()
	_test_45_four_casts()
	_test_46_slot_save()
	_test_47_attack_bonus_on_intelligence()
	_test_50_shield_absorbs_and_label()
	_test_51_shield_save_limits()
	_test_robe_stops_on_restart()
	_test_44_49_52_battle_flow()
	GameSave.delete()
	DirAccess.remove_absolute(directory)
	for unit: CombatUnit in _created:
		unit.free()
	await process_frame
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat unique mage: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _unit(kind: CombatUnit.Kind, ally: bool = true, cell: Vector2i = Vector2i(3, 4)) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = ally
	unit.cell = cell
	unit.hit_points = unit.get_max_hit_points()
	_created.append(unit)
	return unit


func _staff(loot: CombatLoot, attack_bonus: int = 2) -> Dictionary:
	return loot.make_item("groundwater_guide", {"attack_bonus": attack_bonus})


func _shortbow(loot: CombatLoot) -> Dictionary:
	return loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 2})


func _robe(loot: CombatLoot) -> Dictionary:
	return loot.make_item(CombatLoot.OBSIDIAN_ROBE, {"defense_bonus": 1, "max_hit_points": 2})


## 마법사(3,4)와 적 전사(5,4)의 전투. 마법사가 먼저 움직인다.
func _actions(mage: CombatUnit, foe: CombatUnit) -> CombatActions:
	var units: Array[CombatUnit] = [mage, foe]
	var turns: CombatTurns = CombatTurns.new()
	ScriptedDice.arrange_turns(turns, units, [mage])
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	return actions


## 전사는 원거리 무기인 지팡이를 주사위와 상관없이 낄 수 없으므로 그것부터 알린다.
func _reason(loot: CombatLoot, unit: CombatUnit, item: Dictionary) -> String:
	var wrong_type: bool = unit.kind == CombatUnit.Kind.WARRIOR and loot.kind_of(item) == "weapon"
	return "착용 조건: " + ("원거리 무기" if wrong_type else "지능 d8 · 건강 d6")


func _test_43_48_requirements_and_drops() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var warrior: CombatUnit = _unit(CombatUnit.Kind.WARRIOR)
	var archer: CombatUnit = _unit(CombatUnit.Kind.ARCHER)
	for item: Dictionary in [_staff(loot), _robe(loot)]:
		var id: String = str(item["id"])
		_check(loot.is_valid_item(item) and loot.is_unique(item) and loot.can_equip(mage, item), "마법사만 장착: " + id)
		for other: CombatUnit in [warrior, archer]:
			_check(not loot.receive(other, item)
				and loot.equip_requirement_blocker(other, item) == _reason(loot, other, item), "다른 직업은 이유와 함께 거부: " + id)
	_check(loot.range_type_of("groundwater_guide") == "ranged"
		and loot.definition("groundwater_guide")["stats"].keys() == ["attack_bonus"], "지하수의 인도자는 원거리이고 피해 보정이 없다")
	_check("마법 슬롯이 막마다 4칸으로 증가" in loot.describe(_staff(loot))
		and "전투 시작 시 지능 주사위를 굴려 나온 수만큼 방어막 획득" in loot.describe(_robe(loot)), "효과 설명 문장")
	var expected: Array = [
		[[warrior, archer] as Array[CombatUnit], []],
		[[warrior, mage] as Array[CombatUnit], ["groundwater_guide", "obsidian_robe"]],
	]
	for case: Array in expected:
		var found: Array = loot.unique_candidates(case[0]).filter(func(id: String) -> bool: return id in ["groundwater_guide", "obsidian_robe"])
		_check(found == case[1], "후보는 마법사가 있는 파티에만: " + str(found))


func _test_43_48_preparation_buttons() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var party: Array[CombatUnit] = [_unit(CombatUnit.Kind.WARRIOR), _unit(CombatUnit.Kind.MAGE)]
	var rewards: Array[Dictionary] = [_staff(loot), _robe(loot)]
	var prep: CombatPreparation = CombatPreparation.new()
	root.add_child(prep)
	await process_frame
	prep.open_rewards(loot, party, rewards, false, false)
	await process_frame
	for index: int in range(2):
		(prep.content.find_child("Item%d" % index, true, false) as Button).pressed.emit()
		await process_frame
		var warrior_button: Button = prep.detail.find_child("Ally0", true, false) as Button
		var mage_button: Button = prep.detail.find_child("Ally1", true, false) as Button
		_check(warrior_button.disabled and warrior_button.tooltip_text == _reason(loot, party[0], rewards[index]),
			"전사의 장착 버튼은 꺼지고 이유를 보인다")
		_check(not mage_button.disabled and prep.state.can_drop("reward", index, rewards[index], "ally", 1)
			and not prep.state.can_drop("reward", index, rewards[index], "ally", 0), "마법사만 버튼과 드래그로 장착한다")
	prep.queue_free()
	await process_frame


## 규칙 3: 장착하면 남은 슬롯도 1 늘고, 바꿔 끼면 3칸까지 깎인다. 되풀이해도 쓴 슬롯이 돌아오지 않는다.
func _test_44_equip_swap_slots() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	_check(CombatActionRules.max_spell_slots(mage) == 3, "맨손은 막당 3칸")
	mage.spell_slots = 1
	mage.weapon = _staff(loot)
	_check(CombatActionRules.max_spell_slots(mage) == 4 and mage.spell_slots == 2, "장착하면 최대 4칸이고 남은 슬롯도 1 는다")
	for _i: int in range(3):
		mage.weapon = _shortbow(loot)
		_check(CombatActionRules.max_spell_slots(mage) == 3 and mage.spell_slots == 2, "바꿔 끼면 최대 3칸, 3칸 이하인 남은 슬롯은 그대로")
		mage.weapon = _staff(loot)
		_check(mage.spell_slots == 2, "같은 막에 다시 끼워도 쓴 슬롯을 되찾지 못한다")
	mage.begin_stage(true)
	_check(mage.spell_slots == 4, "막 시작에 4칸이 가득 찬다")
	for _i: int in range(2):
		mage.weapon = _shortbow(loot)
		_check(mage.spell_slots == 3, "가득 찬 4칸은 3칸으로 깎인다")
		mage.weapon = _staff(loot)
		_check(mage.spell_slots == 4, "깎인 칸은 다시 끼우면 돌아온다")
	mage.weapon = _staff(loot, 1)
	_check(mage.spell_slots == 4, "같은 종류로 바꿔도 그대로")
	mage.begin_stage(false)
	_check(mage.spell_slots == 4, "같은 막의 다음 전투는 남은 슬롯을 유지한다")
	mage.spell_slots = 1
	mage.weapon = _shortbow(loot)
	mage.weapon = _staff(loot)
	_check(mage.spell_slots == 1, "4칸으로 시작한 막에서도 바꿔 끼워 쓴 슬롯을 되찾지 못한다")
	mage.weapon = _shortbow(loot)
	mage.begin_stage(true)
	_check(mage.spell_slots == 3, "다른 무기로 막을 시작하면 3칸")


func _test_45_four_casts() -> void:
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	mage.weapon = _staff(CombatLoot.new())
	mage.begin_stage(true)
	var actions: CombatActions = _actions(mage, _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(9, 9)))
	_check(CombatActionRules.act_uses_text(mage, "antlion") == "마법 슬롯 1 · 막마다 4칸 · 4칸 남음",
		"호버의 최대 칸: " + CombatActionRules.act_uses_text(mage, "antlion"))
	_check(actions.rock_wall(mage, Vector2i(4, 4)) and mage.spell_slots == 4, "소마법은 슬롯을 쓰지 않는다")
	for step: int in range(4):
		mage.action_left = 1
		if mage.concentration_turns > 0:
			actions.status_clock.end_concentration(mage, "")
		var cast: bool = actions.antlion(mage, Vector2i(3, 7))
		_check(cast and mage.spell_slots == 3 - step, "%d번째 시전 뒤 %d칸" % [step + 1, 3 - step])
	mage.action_left = 1
	actions.status_clock.end_concentration(mage, "")
	_check(not actions.can_use(mage, "antlion") and not actions.can_use(mage, "rock_sled"), "4번 쓰면 더 쓸 수 없다")


func _test_46_slot_save() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var foe: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4))
	var units: Array[CombatUnit] = [mage, foe]
	mage.weapon = _staff(loot)
	var data: Dictionary = mage.save_state(units)
	_check(data["spell_slots"] == 4 and CombatUnit.is_valid_state(data, 2, MAP_SIZE), "4칸 저장은 유효하다")
	var restored: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	restored.load_state(data, units)
	_check(restored.spell_slots == 4 and CombatActionRules.max_spell_slots(restored) == 4, "4칸을 되돌린다")
	mage.spell_slots = 0
	restored.load_state(mage.save_state(units), units)
	restored.weapon = _shortbow(loot)
	restored.weapon = _staff(loot)
	_check(restored.spell_slots == 0, "이어하기 뒤에도 바꿔 끼워 슬롯을 되찾지 못한다")
	var over: Dictionary = data.duplicate(true)
	over["spell_slots"] = 5
	_check(not CombatUnit.is_valid_state(over, 2, MAP_SIZE), "최대치를 넘는 슬롯 거부")
	for weapon: Dictionary in [_shortbow(loot), {}, {"id": "없는 무기", "stats": {}}]:
		var plain: Dictionary = data.duplicate(true)
		plain["weapon"] = weapon
		_check(not CombatUnit.is_valid_state(plain, 2, MAP_SIZE), "지팡이 없는 4칸 거부: " + str(weapon))
	var broken: Dictionary = data.duplicate(true)
	broken["spell_slot_gain_ready"] = 1
	_check(not CombatUnit.is_valid_state(broken, 2, MAP_SIZE), "잘못된 형식 거부")


func _test_47_attack_bonus_on_intelligence() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var base: int = mage.get_attack_bonus()
	_check(mage.get_attack_ability() == CombatUnit.Ability.INTELLIGENCE, "마법사의 명중 능력치는 지능")
	for item: Dictionary in [_staff(loot, 2), _shortbow(loot)]:
		mage.weapon = item
		_check(mage.get_attack_bonus() == base + int(item["stats"]["attack_bonus"]), "명중 가산을 지능 명중굴림에 더한다: " + str(item["id"]))
	_check(loot.describe(_staff(loot, 2), mage).contains("지능 명중 +2") and not loot.describe(_staff(loot, 2), mage).contains("피해 +"),
		"설명 라벨: " + loot.describe(_staff(loot, 2), mage))


func _test_50_shield_absorbs_and_label() -> void:
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	mage.armor = _robe(CombatLoot.new())
	var actions: CombatActions = _actions(mage, _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4)))
	var logs: Array[String] = []
	actions.logged.connect(logs.append)
	mage.hit_points = mage.get_max_hit_points()
	actions.dice = ScriptedDice.new([1], [8])
	actions.apply_battle_start_effects()
	_check(mage.shield_points == 3, "절대실패면도 가감 없이 가장 낮은 숫자 3")
	actions.dice = ScriptedDice.new([6], [8])
	actions.apply_battle_start_effects()
	_check(mage.shield_points == 7 and mage.shield_turns == 0, "눈 7이면 방어막 7")
	_check(logs.has("흑요석 로브: 방어막 d8 [7] → +7"), "로그에 눈과 방어막: " + str(logs))
	for _i: int in range(5):
		actions.status_clock.on_turn_started(mage)
	_check(mage.shield_points == 7, "턴이 지나도 줄지 않는다")
	var shown: Array = CombatStatusClock.status_entries(mage, 0).filter(func(entry: Dictionary) -> bool: return entry["id"] == "shield")
	_check(shown.size() == 1 and shown[0]["label"] == "방어막 7" and "전투 종료 시 소멸" in shown[0]["tooltip"],
		"상태 표시에 턴 수가 없다: " + str(shown))
	var full: int = mage.hit_points
	actions.resolution.damage(mage, 5)
	_check(mage.shield_points == 2 and mage.hit_points == full, "방어막이 먼저 흡수한다")
	actions.resolution.damage(mage, 5)
	_check(mage.shield_points == 0 and mage.hit_points == full - 3, "남은 피해만 HP에 들어간다")


func _test_51_shield_save_limits() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var mage: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var units: Array[CombatUnit] = [mage]
	mage.armor = _robe(loot)
	mage.shield_points = 9
	var data: Dictionary = mage.save_state(units)
	_check(CombatUnit.is_valid_state(data, 1, MAP_SIZE), "로브의 기간 없는 방어막 9는 유효하다")
	data["shield_points"] = 10
	_check(not CombatUnit.is_valid_state(data, 1, MAP_SIZE), "지능 d8 눈을 넘는 방어막 거부")
	data["shield_points"] = 5
	data["armor"] = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	_check(not CombatUnit.is_valid_state(data, 1, MAP_SIZE), "로브 없는 기간 없는 방어막 거부")
	for armor: Dictionary in [{}, {"id": 3, "stats": {}}, {"id": ["obsidian_robe"], "stats": {}}]:
		data["armor"] = armor
		_check(not CombatUnit.is_valid_state(data, 1, MAP_SIZE), "맨몸이나 깨진 방어구의 기간 없는 방어막 거부: " + str(armor))


## 첫 로그를 받은 쪽이 전투를 다시 시작하면 남은 착용자는 굴리지 않는다. 실제 파티에는 마법사가 하나뿐이라 fixture로만 만든다.
func _test_robe_stops_on_restart() -> void:
	var first: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	var second: CombatUnit = _unit(CombatUnit.Kind.MAGE, true, Vector2i(3, 6))
	for unit: CombatUnit in [first, second]:
		unit.armor = _robe(CombatLoot.new())
	var units: Array[CombatUnit] = [first, second, _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4))]
	var turns: CombatTurns = CombatTurns.new()
	ScriptedDice.arrange_turns(turns, units, [first])
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	actions.logged.connect(func(_line: String) -> void:
		first.shield_points = 0
		actions.initialize(units, turns))
	var feedbacks: Array[String] = []
	actions.feedback.connect(func(_unit_shown: CombatUnit, text: String) -> void: feedbacks.append(text))
	actions.icon_feedback.connect(func(_unit_shown: CombatUnit, icon: String, text: String) -> void: feedbacks.append(icon + text))
	actions.dice = ScriptedDice.new([5], [8])
	actions.apply_battle_start_effects()
	_check(first.shield_points == 0 and second.shield_points == 0, "다시 시작한 전투에 이전 방어막이 남지 않는다")
	_check(feedbacks.is_empty(), "다시 시작한 전투에 이전 방어막 표시를 띄우지 않는다: " + str(feedbacks))


## 실제 전투 장면: 전투 시작, 저장·이어하기, 승리, 다음 막 시작, 전투 불능.
func _test_44_49_52_battle_flow() -> void:
	var battle = BattleScene.instantiate()
	battle.party_kinds = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.MAGE] as Array[CombatUnit.Kind]
	root.add_child(battle)
	var actions: CombatActions = battle.actions
	var mage: CombatUnit = battle.party[1]
	mage.weapon = _staff(battle.loot)
	mage.armor = _robe(battle.loot)
	battle.loot.earned_uniques.assign([mage.weapon.id, mage.armor.id])
	_check(mage.shield_points == 0, "전투 시작 전에는 방어막이 없다")
	ScriptedDice.arrange_turns(battle.turns, battle.units, [mage])
	actions.dice = ScriptedDice.new([8], [8])
	battle.start_battle()
	battle.start_battle()
	_check(mage.shield_points == 9 and mage.shield_turns == 0, "전투 시작에 한 번 굴려 방어막 9")
	var hud: CombatTurnHud = battle.hud
	hud.refresh_actions(actions, "attack", mage)
	_check("마법 슬롯 4/4" in hud.spell_slot_label.tooltip_text and hud.spell_slot_label.text.count("★") == 4,
		"HUD에 4칸: " + hud.spell_slot_label.text)
	actions.resolution.damage(mage, 4)
	mage.spell_slots = 2
	hud.refresh_actions(actions, "attack", mage)
	_check(hud.spell_slot_label.text.count("★") == 2 and hud.spell_slot_label.text.count("☆") == 2, "쓴 칸은 ☆")
	_check(GameSave.write(1, 1, {"combat": battle.combat_state()}) == OK, "전투 상태를 저장한다")
	mage.shield_points = 0
	mage.spell_slots = 0
	actions.dice = ScriptedDice.new([])
	_check(battle.restore_save(GameSave.read().get("sections", {})) and battle.party[1].shield_points == 5
		and battle.party[1].spell_slots == 2, "이어하면 남은 방어막 5와 슬롯 2이고 다시 굴리지 않는다")
	mage = battle.party[1]
	battle._start_stage(true)
	_check(mage.shield_points == 0 and battle.waiting_for_start, "막을 새로 시작한 직후에는 방어막이 없다")
	# 막 시작은 턴 순서를 새로 굴린다. 마지막에 쓰러지는 적이 첫 턴 묶음에 있으면 턴이 넘어가며
	# 승리 보상까지 굴려 준비한 주사위가 모자란다.
	ScriptedDice.arrange_turns(battle.turns, battle.units, [mage])
	battle.actions.dice = ScriptedDice.new([5], [8])
	battle.start_battle()
	_check(mage.shield_points == 6, "새로 시작한 전투는 다시 굴린다")
	for unit: CombatUnit in battle.units.duplicate():
		if not unit.is_ally:
			battle.actions.resolution.damage(unit, 999)
	_check(battle.actions.is_victory() and mage.shield_points == 0, "승리하면 방어막이 사라진다")
	battle.free()
	var fallen: CombatUnit = _unit(CombatUnit.Kind.MAGE)
	fallen.armor = _robe(CombatLoot.new())
	var still: CombatActions = _actions(fallen, _unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4)))
	fallen.hit_points = 0
	still.dice = ScriptedDice.new([])
	still.apply_battle_start_effects()
	_check(fallen.shield_points == 0, "전투 불능인 착용자는 굴리지 않는다")
