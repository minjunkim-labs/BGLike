extends SceneTree
## 스테이지마다 받는 주사위 강화와 스킬 포인트(#1223)를 실제 시작 주사위로 검사한다.
## 주사위 단계와 절대성공면, 스킬 트리의 순서와 6개 제한, 최대 HP, 장비, 보상, 저장과 이어하기, 새 게임을 본다.

const STRENGTH: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
const HEALTH: CombatUnit.Ability = CombatUnit.Ability.HEALTH

## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다.
var directory: String = "user://tests/growth/%d" % OS.get_process_id()
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	_test_die_steps()
	_test_die_choices_at_twelve()
	_test_trees()
	_test_unique_candidates()
	_test_learning()
	_test_limit()
	_test_upgrades()
	_test_health_upgrade()
	_test_equipment_stays()
	_test_restore()
	await _test_rewards()
	await _test_save_round_trip()
	GameSave.autosave = false
	GameSave.delete()
	DirAccess.remove_absolute(directory)
	print("Growth: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _growth(kind: CombatUnit.Kind, points: int = 0) -> CombatGrowth:
	var growth: CombatGrowth = CombatGrowth.new()
	growth.kind = kind
	growth.earn(points)
	return growth


func _unit(kind: CombatUnit.Kind, points: int = 0) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = true
	unit.hit_points = unit.get_max_hit_points()
	unit.growth.earn(points)
	return unit


## 강화 하나는 한 단계다. 여섯 능력치를 어느 직업이든 d20까지 키운다.
func _test_die_steps() -> void:
	for kind: CombatUnit.Kind in CombatUnitDefinitions.ALLY_DEFINITIONS:
		for ability: CombatUnit.Ability in CombatUnit.Ability.values():
			var growth: CombatGrowth = _growth(kind, 20)
			var place: int = CombatChecks.DIE_SIDES.find(growth.sides(ability))
			var used: int = 0
			while growth.upgrade_die(ability):
				used += 1
			_check(growth.sides(ability) == 20 and growth.absolutes(ability) == 3 and used == CombatChecks.DIE_SIDES.size() - 1 - place + 2,
				"%s %d: d20 절대성공 3면까지 %d번" % [CombatUnit.Kind.keys()[kind], ability, used])
			_check(growth.die_upgrades == 20 - used and growth.die_choices(ability).is_empty(), "끝까지 키우면 강화가 줄지 않음")
	var poor: CombatGrowth = _growth(CombatUnit.Kind.WARRIOR)
	_check(not poor.upgrade_die(STRENGTH) and poor.sides(STRENGTH) == 8, "남은 강화가 없으면 그대로")
	_check(not _growth(CombatUnit.Kind.WARRIOR, 1).upgrade_die(STRENGTH, 1), "없는 갈래는 고를 수 없음")


## d12는 d20과 d12 절대성공 가운데 고른다. 어느 쪽이든 d20이 되면 절대성공면이 하나 늘어난다.
func _test_die_choices_at_twelve() -> void:
	var growth: CombatGrowth = _growth(CombatUnit.Kind.WARRIOR, 8)
	while growth.sides(STRENGTH) < 12:
		_check(growth.die_choices(STRENGTH).size() == 1, "d12 전에는 갈래가 하나")
		growth.upgrade_die(STRENGTH)
	_check(growth.sides(STRENGTH) == 12 and growth.absolutes(STRENGTH) == 0, "기본 d12에는 절대성공면이 없음")
	var pairs: Array = growth.die_choices(STRENGTH).map(func(choice: CombatGrowth.DieChoice) -> Array: return [choice.sides, choice.absolutes])
	_check(pairs == [[20, 1], [12, 1]], "d12의 갈래: %s" % [pairs])
	growth.upgrade_die(STRENGTH, 1)
	_check(growth.sides(STRENGTH) == 12 and growth.absolutes(STRENGTH) == 1 and growth.die_choices(STRENGTH).size() == 1, "절대성공이 있는 d12는 d20만 남음")
	growth.upgrade_die(STRENGTH)
	_check(growth.sides(STRENGTH) == 20 and growth.absolutes(STRENGTH) == 2, "절대성공이 있는 d12는 2면 d20이 됨")
	growth.upgrade_die(STRENGTH)
	_check(growth.absolutes(STRENGTH) == 3 and not growth.can_upgrade_die(STRENGTH) and growth.die_upgrades == 3, "3면에서 멈춤")


func _test_trees() -> void:
	for kind: CombatUnit.Kind in CombatUnitDefinitions.ALLY_DEFINITIONS:
		var growth: CombatGrowth = _growth(kind)
		var skills: Array[String] = growth.tree().skills
		var name: String = CombatUnit.Kind.keys()[kind]
		_check(skills.size() == CombatSkillTree.NEEDS.size() and growth.starting_skills() == skills.slice(0, 2), name + ": 맨 위 둘이 기본 스킬")
		for skill: String in skills:
			_check(growth.is_ready(skill) == growth.tree().coming_skill(skill).is_empty(), "%s: 만들지 않은 스킬에만 준비 중 소개가 있음" % skill)
			_check(not growth.tree().upgrade_text(skill, _unit(kind)).is_empty(), "%s: 강화 설명이 있음" % skill)
			_check(growth.knows(skill) == (skill in growth.starting_skills()), "%s: 기본 스킬만 가지고 시작" % skill)
		for action: String in CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["class_actions"]:
			_check(action in skills or action in growth.tree().companions or action in ["keystone", "mole_feet"], "%s: 배울 자리가 있음" % action)


## 거점의 유니크 후보는 직업으로 정해, 주사위를 키운 뒤에도 다른 직업의 유니크가 섞이지 않는다.
func _test_unique_candidates() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var party: Array[CombatUnit] = [_unit(CombatUnit.Kind.ARCHER), _unit(CombatUnit.Kind.MAGE)]
	var before: Array[String] = loot.unique_candidates(party)
	party[1].growth.earn(3)
	for ability: CombatUnit.Ability in [STRENGTH, STRENGTH, HEALTH]:
		party[1].upgrade_die(ability)
	_check(loot.can_equip(party[1], loot.make_item("bracken_armor", {"defense_bonus": 1, "max_hit_points": 2})) and loot.unique_candidates(party) == before and "bracken_armor" not in before,
		"낄 수 있는 전사 유니크도 후보에는 들지 않음: %s" % [loot.unique_candidates(party)])


## 바로 위를 배워야 아래를 배운다. 아직 만들지 않은 스킬은 배울 수 없고, 그 아래는 그 위를 보고 열린다.
func _test_learning() -> void:
	var growth: CombatGrowth = _growth(CombatUnit.Kind.WARRIOR, 2)
	_check(growth.learn_blocker("counter") == CombatGrowth.Blocker.PARENT and growth.missing_parent("counter") == "cross_slash", "반격은 십자 베기가 먼저")
	_check(not growth.learn("counter") and growth.skill_points == 2, "막힌 스킬은 포인트를 쓰지 않음")
	_check(growth.learn("cross_slash") and growth.learn("counter") and growth.skill_points == 0, "순서대로 배움")
	_check(growth.learn_blocker("phalanx") == CombatGrowth.Blocker.POINT, "포인트가 없으면 배울 수 없음")
	_check(growth.learn_blocker("cross_slash") == CombatGrowth.Blocker.DONE, "배운 스킬은 다시 배우지 않음")
	var mage: CombatGrowth = _growth(CombatUnit.Kind.MAGE, 4)
	_check(mage.knows("rock_wall_dismiss") and mage.knows("mole_feet"), "바위벽 해제와 두더지 발은 배우지 않아도 있음")
	for skill: String in mage.tree().skills:
		if not mage.is_ready(skill):
			_check(mage.learn_blocker(skill) == CombatGrowth.Blocker.COMING and not mage.learn(skill), "%s: 준비 중이라 배울 수 없음" % skill)
	if not mage.is_ready("crust_wave"):
		_check(mage.learn("stone_fairy"), "준비 중인 지각 해일을 건너뛰고 돌멩이 요정을 배움")
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, 1)
	_check(not CombatActionRules.belongs_to(unit, "cross_slash"), "배우지 않은 스킬은 전투에 없음")
	unit.growth.learn("cross_slash")
	_check(CombatActionRules.belongs_to(unit, "cross_slash"), "배운 스킬은 전투에 있음")
	unit.free()


func _test_limit() -> void:
	var growth: CombatGrowth = _growth(CombatUnit.Kind.WARRIOR, 8)
	for skill: String in ["cross_slash", "phalanx", "steel_charge", "counter"]:
		_check(growth.learn(skill), "%s 배움" % skill)
	_check(growth.skill_count() == 6 and growth.learn_blocker("brawn") == CombatGrowth.Blocker.FULL and not growth.learn("brawn"), "일곱 번째 스킬은 배울 수 없음")
	_check(growth.skill_points == 4 and growth.usable_skill_points() == (4 if growth.tree().skills.any(growth.can_spend_on) else 0), "쓸 곳이 없는 포인트는 재촉하지 않음")


## 스킬마다 한 번 강화한다. 효과를 만들지 않은 강화는 포인트를 쓸 수 없다.
func _test_upgrades() -> void:
	var growth: CombatGrowth = _growth(CombatUnit.Kind.WARRIOR, 3)
	var ready: Array[String] = growth.tree().ready_upgrades.duplicate()
	growth.tree().ready_upgrades.clear()
	_check(growth.upgrade_blocker("sweep") == CombatGrowth.Blocker.COMING and not growth.upgrade_skill("sweep") and growth.skill_points == 3, "만들지 않은 강화는 살 수 없음")
	growth.tree().ready_upgrades.append_array(["sweep", "cross_slash"])
	_check(growth.upgrade_blocker("cross_slash") == CombatGrowth.Blocker.PARENT, "배우지 않은 스킬은 강화할 수 없음")
	_check(growth.upgrade_skill("sweep") and growth.is_upgraded("sweep") and not growth.upgrade_skill("sweep") and growth.skill_points == 2, "강화는 한 번만")
	_check(growth.skill_count() == 2, "강화는 6개 제한에 세지 않음")
	var saved: CombatGrowth = CombatGrowth.restore(growth.save_state(), CombatUnit.Kind.WARRIOR, 3)
	_check(saved != null and saved.is_upgraded("sweep") and saved.save_state() == growth.save_state(), "강화도 저장")
	growth.tree().ready_upgrades.assign(ready)


## 건강 강화는 최대 HP를 바로 올린다. 잃은 HP는 그대로이고, 쓰러진 캐릭터는 쓰러진 채다.
func _test_health_upgrade() -> void:
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, 2)
	var most: int = unit.get_max_hit_points()
	unit.hit_points = most - 4
	_check(unit.upgrade_die(HEALTH) and unit.get_max_hit_points() > most and unit.hit_points == unit.get_max_hit_points() - 4, "최대 HP가 늘고 잃은 HP는 그대로: %d/%d" % [unit.hit_points, unit.get_max_hit_points()])
	unit.hit_points = 0
	_check(unit.upgrade_die(HEALTH) and unit.hit_points == 0, "전투 불능은 강화해도 전투 불능")
	unit.free()


## 강화한 주사위로 착용 조건을 채우면 낄 수 있고, 더 키워도 벗겨지지 않는다.
func _test_equipment_stays() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var unit: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, 9)
	var worn: int = 0
	for id: String in loot.item_ids("weapon") + loot.item_ids("armor"):
		var item: Dictionary = loot.make_item(id, {"attack_bonus": 5} if id in loot.item_ids("weapon") else {"defense_bonus": 5})
		var before: bool = loot.can_equip(unit, item)
		var grown: CombatUnit = _unit(CombatUnit.Kind.WARRIOR, 60)
		for ability: CombatUnit.Ability in CombatUnit.Ability.values():
			while grown.upgrade_die(ability):
				pass
		_check(not before or loot.can_equip(grown, item), "%s: 끼던 장비는 다 키워도 낄 수 있음" % id)
		worn += int(not before and loot.can_equip(grown, item))
		grown.free()
	_check(worn > 0, "키워야 낄 수 있는 장비가 있음")
	unit.free()


## 규칙으로 만들 수 없는 저장은 읽지 않는다.
func _test_restore() -> void:
	var growth: CombatGrowth = _growth(CombatUnit.Kind.ARCHER, 5)
	growth.upgrade_die(STRENGTH)
	growth.learn("bow_bash")
	growth.learn("whistle")
	var good: Dictionary = growth.save_state()
	var copy: CombatGrowth = CombatGrowth.restore(good, CombatUnit.Kind.ARCHER, 5)
	_check(copy != null and copy.save_state() == good, "저장한 그대로 되살림")
	_check(CombatGrowth.restore(good, CombatUnit.Kind.ARCHER, 4) == null, "깬 스테이지보다 많이 받은 저장은 거절")
	_check(CombatGrowth.restore(good, CombatUnit.Kind.WARRIOR, 5) == null, "다른 직업의 스킬은 거절")
	var changes: Dictionary[String, Dictionary] = {
		"순서를 어긴 스킬": {"learned": ["whistle", "bow_bash"]}, "겹친 스킬": {"learned": ["bow_bash", "bow_bash"]},
		"없는 스킬": {"learned": ["fly"]}, "글이 아닌 스킬": {"learned": [3]}, "음수 포인트": {"skill_points": -1},
		"만들지 않은 강화": {"upgraded": ["none"]}, "음수 단계": {"die_steps": [-1, 0, 0, 0, 0, 0]},
		"d20을 넘는 주사위": {"die_steps": [9, 0, 0, 0, 0, 0]}, "모자란 칸": {"die_steps": [0, 0]},
		"d12보다 작은 주사위의 절대성공": {"absolutes": [1, 0, 0, 0, 0, 0]}, "실수 강화": {"die_upgrades": 1.0},
		"더하면 넘치는 강화": {"die_upgrades": 9223372036854775807}, "더하면 넘치는 포인트": {"skill_points": 9223372036854775807},
		"더하면 넘치는 단계": {"die_steps": [9223372036854775807, 0, 0, 0, 0, 0]},
	}
	for label: String in changes:
		_check(CombatGrowth.restore(good.merged(changes[label], true), CombatUnit.Kind.ARCHER, 99) == null, label + ": 거절")
	var largest: Dictionary = _growth(CombatUnit.Kind.WARRIOR).save_state()
	largest.die_steps[STRENGTH] = 3
	_check(CombatGrowth.restore(largest, CombatUnit.Kind.WARRIOR, 99) == null, "절대성공면 없이 d20이 된 저장은 거절")
	largest.absolutes[STRENGTH] = 4
	_check(CombatGrowth.restore(largest, CombatUnit.Kind.WARRIOR, 99) == null, "절대성공 4면은 거절")
	_check(CombatGrowth.restore(null, CombatUnit.Kind.WARRIOR, 99) == null, "성장이 없는 저장은 거절")


## 여덟 번 받는다. 쓰러진 캐릭터도 받고, 마지막 스테이지 뒤에는 쓸 곳이 없어 받지 않는다.
func _test_rewards() -> void:
	var battle: Node2D = await _battle()
	var progress: CombatActProgress = battle.get("progress")
	var party: Array[CombatUnit] = battle.get("party")
	_check(party.all(func(unit: CombatUnit) -> bool: return unit.growth.die_upgrades == 0 and unit.growth.skill_points == 0 and unit.growth.learned.is_empty()), "새 게임은 기본 스킬만 가지고 시작")
	party[1].hit_points = 0
	for stage: int in range(9):
		progress.stage_index = stage
		progress.begin_stage()
		progress.record_victory(battle.get("loot"), 1, CombatDice.new(), [], party)
		progress.record_victory(battle.get("loot"), 1, CombatDice.new(), [], party)
	_check(party.all(func(unit: CombatUnit) -> bool: return unit.growth.die_upgrades == 8 and unit.growth.skill_points == 8), "둘 다 여덟 번씩 받음: %s" % [party.map(func(unit: CombatUnit) -> int: return unit.growth.die_upgrades)])
	await _free(battle)
	battle = await _battle()
	_check((battle.get("party") as Array[CombatUnit]).all(func(unit: CombatUnit) -> bool: return unit.growth.save_state() == _growth(unit.kind).save_state()), "다음 새 게임에는 남지 않음")
	await _free(battle)


## 쓴 것과 남은 것을 저장하고 이어한다. 고친 저장은 읽지 않는다.
func _test_save_round_trip() -> void:
	GameSave.autosave = true
	var battle: Node2D = await _battle()
	var actions: CombatActions = battle.get("actions")
	var party: Array[CombatUnit] = battle.get("party")
	for unit: CombatUnit in actions.units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	battle.call("_process", 0.0)
	battle.call("_confirm_result")
	_check(party.all(func(unit: CombatUnit) -> bool: return unit.growth.die_upgrades == 1 and unit.growth.skill_points == 1), "승리하면 하나씩")
	party[0].upgrade_die(HEALTH)
	party[0].growth.learn("cross_slash")
	var state: Dictionary = battle.call("combat_state")
	var restored: Node2D = await _battle()
	_check(restored.call("restore_save", {"combat": state, "preparation": {"maintaining": true}}), "성장한 저장을 이어함")
	var copies: Array[CombatUnit] = restored.get("party")
	for index: int in range(party.size()):
		var copy: CombatUnit = copies[index]
		_check(copy.growth.save_state() == party[index].growth.save_state() and copy.get_max_hit_points() == party[index].get_max_hit_points()
			and copy.hit_points == party[index].hit_points, "쓴 강화와 남은 포인트, HP가 같음: %d" % index)
	_check(restored.call("combat_state") == state, "다시 저장해도 같음")
	await _free(restored)
	for field: String in ["die_upgrades", "skill_points", ""]:
		var broken: Dictionary = state.duplicate(true)
		if field.is_empty():
			broken.units[0].erase("growth")
		else:
			broken.units[0].growth[field] += 1
		var fresh: Node2D = await _battle()
		_check(not fresh.call("restore_save", {"combat": broken, "preparation": {"maintaining": true}}), "받은 것보다 많거나 성장이 없는 저장은 거절")
		await _free(fresh)
	await _free(battle)


func _battle() -> Node2D:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	return battle


func _free(battle: Node2D) -> void:
	battle.get_parent().queue_free()
	await process_frame
