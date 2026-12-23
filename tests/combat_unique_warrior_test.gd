extends SceneTree
## 전사 유니크 아이템 3종(#845, unique-items.md §4-3 1~20번):
## 착용 조건·드랍 필터, 놀부네 곳간, 명예 회복, 고사리 갑주(덩굴 끌기) 회귀 검사.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var loot: CombatLoot = CombatLoot.new()
	var logs: Array[String] = []


const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const WARRIOR_UNIQUES: Array[String] = ["nolbu_granary", "honor_recovery", "bracken_armor"]

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("Combat unique warrior: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _dice(values: Array[int], sides: Array[int]) -> ScriptedDice:
	return ScriptedDice.new(values, sides)


func _make_unit(kind: CombatUnit.Kind, is_ally: bool, cell: Vector2i) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = is_ally
	unit.cell = cell
	unit.hit_points = unit.get_max_hit_points()
	unit.refill_turn_resources()
	_created.append(unit)
	return unit


## 아군 전사(4,4)·궁수(3,4), 적 야만인(5,4)·궁수(7,4). 순서는 order다.
func _fixture(order: Array[int] = [0, 1, 2, 3]) -> Fixture:
	var f: Fixture = Fixture.new()
	var specs: Array[Array] = [
		[CombatUnit.Kind.WARRIOR, true, Vector2i(4, 4)],
		[CombatUnit.Kind.ARCHER, true, Vector2i(3, 4)],
		[CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4)],
		[CombatUnit.Kind.ARCHER, false, Vector2i(7, 4)],
	]
	for spec: Array in specs:
		f.units.append(_make_unit(spec[0] as CombatUnit.Kind, spec[1] as bool, spec[2] as Vector2i))
	var desired: Array[CombatUnit] = []
	for index: int in order:
		desired.append(f.units[index])
	ScriptedDice.arrange_turns(f.turns, f.units, desired)
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(f.logs.append)
	return f


func _make_nolbu(loot: CombatLoot, defense: int = 2, max_hp: int = 4) -> Dictionary:
	return loot.make_item("nolbu_granary", {"defense_bonus": defense, "max_hit_points": max_hp})


func _make_honor(loot: CombatLoot, attack_bonus: int = 1, damage_bonus: int = 1, heal_die: int = 6) -> Dictionary:
	return loot.make_item("honor_recovery", {
		"attack_bonus": attack_bonus, "damage_bonus": damage_bonus, "heal_die": heal_die
	})


func _make_bracken(loot: CombatLoot, defense: int = 2, max_hp: int = 4, int_mod: int = 3) -> Dictionary:
	return loot.make_item("bracken_armor", {
		"defense_bonus": defense, "max_hit_points": max_hp, "intelligence_modifier": int_mod
	})


func _run() -> void:
	await _test_01_equip_requirements_and_ui()
	_test_02_drop_pool_filter()
	_test_03_nolbu_stacking_and_cap()
	_test_04_16_nolbu_shatter_expiry_and_hud_tooltip()
	_test_05_nolbu_damage_sources()
	await _test_06_nolbu_cross_slash_two_hits()
	await _test_07_honor_recovery_triggers()
	await _test_08_honor_recovery_non_triggers_and_reset()
	await _test_09_honor_recovery_cap_raw_die_and_log()
	_test_10_honor_recovery_act_drops_and_save()
	await _test_17_18_honor_recovery_props_and_incapacitate()
	_test_11_bracken_grant_availability_and_preview()
	await _test_12_bracken_saves_and_overflow()
	await _test_13_bracken_forced_movement_rules()
	await _test_14_bracken_dc_calculation()
	_test_14_bracken_pull_chance()
	await _test_15_bracken_per_combat_use()
	await _test_19_bracken_stunned_incapacitated_and_allies()
	await _test_20_bracken_distance_order_and_occupancy()
	await process_frame
	for unit: CombatUnit in _created:
		if is_instance_valid(unit):
			unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat unique warrior: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


## 1번: 착용 조건(전사 가능·궁수 불가), 정비 UI 버튼/툴팁/드래그 거부, 설명 라벨, 명예 회복 근접 range_type.
func _test_01_equip_requirements_and_ui() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(1, 1))
	var archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(2, 1))
	var nolbu: Dictionary = _make_nolbu(loot)
	var honor: Dictionary = _make_honor(loot, 2, 3, 8)
	var bracken: Dictionary = _make_bracken(loot)
	var items: Array[Dictionary] = [nolbu, honor, bracken]

	for item: Dictionary in items:
		var id: String = str(item["id"])
		_check(loot.can_equip(warrior, item) and loot.equip_requirement_blocker(warrior, item).is_empty(),
			"1번: 전사(힘 d20·건강 d12)는 장착 가능: " + id)
		_check(not loot.can_equip(archer, item)
			and loot.equip_requirement_blocker(archer, item) == "착용 조건: 힘 d20 · 건강 d12",
			"1번: 궁수(솜씨 d20·민첩 d12)는 장착 불가 + 이유 문구: " + id)
		_check(not loot.can_receive(archer, item) and not loot.receive(archer, item),
			"1번: 궁수는 receive로도 장착 불가: " + id)

	# 명예 회복의 근접(melee) range_type 검사
	_check(loot.range_type_of("honor_recovery") == "melee", "1번: 명예 회복 range_type은 melee")
	var ranged_str_unit_def: Dictionary = {"abilities": [20, 8, 8, 4, 8, 12], "is_ranged": true}
	var melee_str_unit_def: Dictionary = {"abilities": [20, 8, 8, 4, 8, 12], "is_ranged": false}
	_check(not loot.can_unit_def_equip(ranged_str_unit_def, honor),
		"1번: 힘 d20·건강 d12여도 원거리 유닛은 근접 무기 명예 회복 장착 불가")
	_check(loot.can_unit_def_equip(melee_str_unit_def, honor),
		"1번: 힘 d20·건강 d12 근접 유닛은 명예 회복 장착 가능")

	# 아이템 설명 라벨: 전사(힘 명중/힘 피해), 궁수(솜씨 명중/솜씨 피해), 소유자 없음(명중/피해)
	var trial_weapon: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 3})
	var warrior_desc: String = loot.describe(honor, warrior)
	var archer_desc: String = loot.describe(trial_weapon, archer)
	var ownerless_desc: String = loot.describe(honor, null)
	_check("힘 명중 +2" in warrior_desc and "힘 피해 +3" in warrior_desc,
		"1번: 전사 소유 설명에 '힘 명중'·'힘 피해' 표시: " + warrior_desc)
	_check("솜씨 명중 +2" in archer_desc and "솜씨 피해 +3" in archer_desc,
		"1번: 궁수 소유 설명에 '솜씨 명중'·'솜씨 피해' 표시: " + archer_desc)
	_check("명중 +2" in ownerless_desc and "피해 +3" in ownerless_desc
		and "힘 명중" not in ownerless_desc and "솜씨 명중" not in ownerless_desc
		and "힘 피해" not in ownerless_desc and "솜씨 피해" not in ownerless_desc,
		"1번: 소유자 없는 보상·가방 설명에 능력치 이름 생략('명중'·'피해'): " + ownerless_desc)

	# CombatPreparation UI: 궁수 장착·교체 버튼 비활성 + 툴팁 + 드래그 거부
	var prep: CombatPreparation = CombatPreparation.new()
	root.add_child(prep)
	await process_frame
	var party: Array[CombatUnit] = [warrior, archer]
	prep.open_rewards(loot, party, items, false, false)
	await process_frame
	for index: int in range(items.size()):
		var item_button: Button = prep.content.find_child("Item%d" % index, true, false) as Button
		_check(item_button != null, "1번: 정비 화면 보상 칸 Item%d 존재" % index)
		item_button.pressed.emit()
		await process_frame
		var warrior_btn: Button = prep.detail.find_child("Ally0", true, false) as Button
		var archer_btn: Button = prep.detail.find_child("Ally1", true, false) as Button
		_check(warrior_btn != null and not warrior_btn.disabled and warrior_btn.tooltip_text.is_empty(),
			"1번: 정비 화면 전사 장착 버튼 활성: %s" % items[index]["id"])
		_check(archer_btn != null and archer_btn.disabled
			and archer_btn.tooltip_text == "착용 조건: 힘 d20 · 건강 d12",
			"1번: 정비 화면 궁수 장착 버튼 비활성 + 툴팁: %s" % items[index]["id"])
		_check(prep.state.can_drop("reward", index, items[index], "ally", 0),
			"1번: 드래그 드롭 전사 허용: %s" % items[index]["id"])
		_check(not prep.state.can_drop("reward", index, items[index], "ally", 1),
			"1번: 드래그 드롭 궁수 거부(can_drop == false): %s" % items[index]["id"])

	# 궁수가 기존 장비를 낀 상태(교체 버튼)에서도 동일하게 비활성·툴팁
	archer.weapon = loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1})
	archer.armor = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	prep.refresh()
	await process_frame
	for index: int in range(items.size()):
		var item_button: Button = prep.content.find_child("Item%d" % index, true, false) as Button
		item_button.pressed.emit()
		await process_frame
		var archer_swap: Button = prep.detail.find_child("Ally1", true, false) as Button
		_check(archer_swap != null and "교체" in archer_swap.text and archer_swap.disabled
			and archer_swap.tooltip_text == "착용 조건: 힘 d20 · 건강 d12",
			"1번: 정비 화면 궁수 교체 버튼도 비활성 + 툴팁: %s" % items[index]["id"])
		_check(not prep.state.can_drop("reward", index, items[index], "ally", 1),
			"1번: 교체 상태에서도 궁수 드래그 드롭 거부: %s" % items[index]["id"])

	# 전사는 실제로 3종 모두 장착 가능
	_check(loot.receive(warrior, nolbu) and warrior.armor["id"] == "nolbu_granary", "1번: 전사 놀부네 곳간 장착")
	_check(loot.receive(warrior, honor) and warrior.weapon["id"] == "honor_recovery", "1번: 전사 명예 회복 장착")
	_check(loot.receive(warrior, bracken) and warrior.armor["id"] == "bracken_armor", "1번: 전사 고사리 갑주 장착")

	prep.queue_free()
	await process_frame
	await process_frame


## 2번: 드랍 풀 필터 — 전사 없는 파티에서 전사 유니크 3종 미출현, 전사 포함 파티에서 출현.
func _test_02_drop_pool_filter() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(1, 1))
	var archer1: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(2, 1))
	var archer2: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(3, 1))
	var archer_only: Array[CombatUnit] = [archer1, archer2]
	var with_warrior: Array[CombatUnit] = [warrior, archer1]

	# 전사 없는 파티: 일반 풀 총 비중 8(2+2+3+1). 모든 ticket 1..8 및 roll_rewards 반복에서 전사 유니크 미출현
	for act: int in range(1, 4):
		for ticket: int in range(1, 9):
			var rolled: Dictionary = loot.roll_item(ScriptedDice.new([ticket], [], [0.5]).then_seeded(), act, archer_only)
			_check(str(rolled.get("id", "")) not in WARRIOR_UNIQUES,
				"2번: 궁수 전용 파티 %d막 ticket %d에서 전사 유니크 제외" % [act, ticket])
		var seeded: CombatDice = CombatDice.new()
		seeded.seed = 100 + act
		var rewards: Array[Dictionary] = loot.roll_rewards(30, seeded, act, archer_only)
		_check(rewards.all(func(item: Dictionary) -> bool: return str(item.get("id", "")) not in WARRIOR_UNIQUES),
			"2번: 궁수 전용 파티 %d막 roll_rewards에서 전사 유니크 제외" % act)

	# 전사 포함 파티 2막: 유니크 당첨(확률 0.0) 뒤 후보 7개. ticket 1, 2, 3이 각각 놀부네 곳간, 명예 회복, 고사리 갑주
	var seen_uniques: Array[String] = []
	for ticket: int in [1, 2, 3]:
		var rolled: Dictionary = loot.roll_item(ScriptedDice.new([ticket], [], [0.0]).then_seeded(), 2, with_warrior)
		seen_uniques.append(str(rolled.get("id", "")))
	_check(seen_uniques == WARRIOR_UNIQUES,
		"2번: 전사 포함 파티에서는 전사 유니크 3종 모두 드랍 풀에 포함: " + str(seen_uniques))
	var reward_with_unique: Array[Dictionary] = loot.roll_rewards(0, ScriptedDice.new([1], [7], [0.0]).then_seeded(), 2, with_warrior)
	_check(reward_with_unique.size() == 1 and reward_with_unique[0]["id"] == "nolbu_granary",
		"2번: 전사 포함 파티 roll_rewards에서 전사 유니크 획득 가능")
	var act_one: Dictionary = loot.roll_item(ScriptedDice.new([1], [1], [0.0]).then_seeded(), 1, with_warrior)
	_check(act_one.get("id") == "ninth_life", "2번: 1막 유니크 후보는 공용 아홉 번째 목숨뿐")


## 3번: 놀부네 곳간 — 성스러운 장막 중첩(더하기), 기간 3 갱신, 최대 HP 상한(방어구 포함), 해제 시 기존 maxi() 복귀.
func _test_03_nolbu_stacking_and_cap() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_nolbu(f.loot, 2, 4)
	warrior.hit_points = warrior.get_max_hit_points()
	_check(warrior.get_max_hit_points() == 15, "3번: 놀부네 곳간(+4 HP) 장착 시 최대 HP 15")

	# 1차 시전: 6 (기존 방어막 없음 → 기본 로그 형식)
	f.actions.dice = _dice([6], [12])
	_check(f.actions.use_self(warrior, "holy_veil"), "3번: 1차 성스러운 장막")
	_check(warrior.shield_points == 6 and warrior.shield_turns == 3, "3번: 1차 방어막 6, 기간 3")
	_check(f.logs.any(func(line: String) -> bool: return "건강 d12 [6] · 방어막 6, 3턴" in line)
		and not f.logs.any(func(line: String) -> bool: return "방어막 +6 → 합계 6" in line),
		"3번: 기존 방어막이 없을 때 1차 시전은 기본 로그 형식")

	# 턴 경과 후 2차 시전: +5 → 합계 11, 기간 3 갱신
	f.turns.turn_started.emit(warrior)
	_check(warrior.shield_turns == 2, "3번: 1턴 경과 후 남은 기간 2")
	warrior.bonus_action_left = 1
	f.logs.clear()
	f.actions.dice = _dice([5], [12])
	_check(f.actions.use_self(warrior, "holy_veil"), "3번: 2차 성스러운 장막")
	_check(warrior.shield_points == 11 and warrior.shield_turns == 3,
		"3번: 방어막 중첩 6+5=11, 기간 3으로 갱신")
	_check(f.logs.any(func(line: String) -> bool: return "방어막 +5 → 합계 11" in line), "3번: 2차 중첩 로그")

	# 3차 시전: +8 → 19이지만 최대 HP 15로 절단
	warrior.bonus_action_left = 1
	f.logs.clear()
	f.actions.dice = _dice([8], [12])
	_check(f.actions.use_self(warrior, "holy_veil"), "3번: 3차 성스러운 장막(최대 HP 상한)")
	_check(warrior.shield_points == 15 and warrior.shield_turns == 3,
		"3번: 합계 19는 장비 포함 최대 HP 15로 제한")
	_check(f.logs.any(func(line: String) -> bool: return "방어막 +8 → 합계 15" in line), "3번: 상한 로그")

	# 해제 시 기존 maxi() 규칙으로 복귀
	warrior.armor = {}
	warrior.shield_points = 8
	warrior.shield_turns = 1
	warrior.bonus_action_left = 1
	f.actions.dice = _dice([5], [12])
	f.actions.use_self(warrior, "holy_veil")
	_check(warrior.shield_points == 8 and warrior.shield_turns == 3,
		"3번: 놀부네 곳간 해제 후 낮은 굴림(5)은 기존 maxi(8, 5)=8 유지")
	warrior.bonus_action_left = 1
	f.actions.dice = _dice([10], [12])
	f.actions.use_self(warrior, "holy_veil")
	_check(warrior.shield_points == 10 and warrior.shield_turns == 3,
		"3번: 놀부네 곳간 해제 후 높은 굴림(10)은 기존 maxi(8, 10)=10 유지")


## 4번 & 16번: 놀부네 곳간 방어막 흡수 후 잔여 소멸, 초과 피해 HP 감소, 소멸·만료 시 shield_turns == 0, HUD 툴팁.
func _test_04_16_nolbu_shatter_expiry_and_hud_tooltip() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_nolbu(f.loot, 2, 4)
	warrior.hit_points = warrior.get_max_hit_points()

	# 방어막 10, 피해 4 → 4 흡수 후 남은 6 즉시 소멸, shield_turns == 0
	warrior.shield_points = 10
	warrior.shield_turns = 3
	f.logs.clear()
	f.actions.resolution.damage(warrior, 4)
	_check(warrior.hit_points == 15 and warrior.shield_points == 0 and warrior.shield_turns == 0,
		"4·16번: 방어막 10에서 피해 4 → HP 유지, 방어막 0, 남은 기간 0")
	_check(f.logs.any(func(line: String) -> bool: return "방어막 소멸(남은 6)" in line),
		"4번: 로그에 '방어막 소멸(남은 6)' 기록")

	# 방어막 3, 피해 8 → 방어막 0, HP 5 감소, shield_turns == 0
	warrior.shield_points = 3
	warrior.shield_turns = 2
	f.logs.clear()
	f.actions.resolution.damage(warrior, 8)
	_check(warrior.hit_points == 10 and warrior.shield_points == 0 and warrior.shield_turns == 0,
		"4·16번: 방어막 3에서 피해 8 → 방어막 0, HP 5 감소(15→10), 남은 기간 0")
	_check(f.logs.any(func(line: String) -> bool: return "남은 방어막 0" in line)
		and not f.logs.any(func(line: String) -> bool: return "방어막 소멸" in line),
		"4번: 방어막 전량 소진(남은 0) 시 중복 소멸 로그 없이 흡수 로그만 기록")

	# 16번: 기간 만료로 소멸할 때도 shield_points == 0 & shield_turns == 0
	warrior.shield_points = 6
	warrior.shield_turns = 1
	f.turns.turn_started.emit(warrior)
	_check(warrior.shield_points == 0 and warrior.shield_turns == 0,
		"16번: 기간 만료 시 방어막 0·기간 0 동시 종료")

	# 4번: CombatStatusClock 유닛 패널 방어막 툴팁에 소멸 규칙 표시
	warrior.shield_points = 7
	warrior.shield_turns = 3
	var nolbu_entries: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 0)
	var nolbu_shield: Array = nolbu_entries.filter(func(e: Dictionary) -> bool: return "방어막" in str(e.get("label", "")))
	_check(nolbu_shield.size() == 1
		and "피격 소멸" in str(nolbu_shield[0].get("label", ""))
		and "피해를 받으면 방어막이 깎인 뒤 남은 방어막이 전부 사라집니다." in str(nolbu_shield[0].get("tooltip", "")),
		"4번: 놀부네 곳간 장착 시 HUD 방어막 라벨·툴팁에 소멸 규칙 포함")
	warrior.armor = {}
	var plain_entries: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 0)
	var plain_shield: Array = plain_entries.filter(func(e: Dictionary) -> bool: return "방어막" in str(e.get("label", "")))
	_check(plain_shield.size() == 1
		and "피격 소멸" not in str(plain_shield[0].get("label", ""))
		and "남은 방어막이 전부 사라집니다" not in str(plain_shield[0].get("tooltip", "")),
		"4번: 놀부네 곳간 해제 시 HUD 방어막 라벨·툴팁은 기본 문구")


## 5번: 화상 틱, 독 틱, 낙하 피해(낙차 >= 3) 모두 방어막 소멸. 낭떠러지 낙사(pierce=true)는 방어막 규칙 무관.
func _test_05_nolbu_damage_sources() -> void:
	# 화상 틱
	var burn_f: Fixture = _fixture()
	var w_burn: CombatUnit = burn_f.units[0]
	w_burn.armor = _make_nolbu(burn_f.loot, 2, 4)
	w_burn.hit_points = w_burn.get_max_hit_points()
	w_burn.shield_points = 10
	w_burn.shield_turns = 3
	w_burn.status_effects.append(CombatUnit.StatusEffect.new("burn", burn_f.units[2], 2))
	burn_f.actions.dice = _dice([2], [4])
	burn_f.turns.turn_started.emit(w_burn)
	_check(w_burn.hit_points == 15 and w_burn.shield_points == 0 and w_burn.shield_turns == 0
		and burn_f.logs.any(func(line: String) -> bool: return "방어막 소멸(남은 8)" in line),
		"5번: 화상 틱 피해가 놀부네 곳간 방어막을 소멸시킴")

	# 독 틱 (건강 내성 실패 시 2 피해)
	var poison_f: Fixture = _fixture()
	var w_poison: CombatUnit = poison_f.units[0]
	w_poison.armor = _make_nolbu(poison_f.loot, 2, 4)
	w_poison.hit_points = w_poison.get_max_hit_points()
	w_poison.shield_points = 10
	w_poison.shield_turns = 3
	w_poison.status_effects.append(CombatUnit.StatusEffect.new("poison", poison_f.units[2], 4, 20))
	poison_f.actions.dice = _dice([1], [12])
	poison_f.turns.turn_started.emit(w_poison)
	var expected_poison_rem: int = 10 - CombatActionRules.poison_tick_damage
	_check(w_poison.hit_points == 15 and w_poison.shield_points == 0 and w_poison.shield_turns == 0
		and poison_f.logs.any(func(line: String) -> bool: return ("방어막 소멸(남은 %d)" % expected_poison_rem) in line),
		"5번: 독 틱 피해가 놀부네 곳간 방어막을 소멸시킴: %s" % [poison_f.logs])

	# 낙하 피해 (높이 3 → 0, 낙차 3)
	var fall_f: Fixture = _fixture()
	var w_fall: CombatUnit = fall_f.units[0]
	w_fall.armor = _make_nolbu(fall_f.loot, 2, 4)
	w_fall.hit_points = w_fall.get_max_hit_points()
	w_fall.shield_points = 10
	w_fall.shield_turns = 3
	fall_f.actions.grid.heights[w_fall.cell] = 3
	fall_f.actions.grid.heights[Vector2i(4, 5)] = 0
	fall_f.actions.resolution.land(w_fall, Vector2i(4, 5))
	_check(w_fall.hit_points == 15 and w_fall.shield_points == 0 and w_fall.shield_turns == 0
		and fall_f.logs.any(func(line: String) -> bool: return "방어막 소멸" in line),
		"5번: 낙하 피해(낙차 3)가 놀부네 곳간 방어막을 소멸시킴")

	# 낭떠러지 낙사(pierce=true)는 방어막 규칙과 무관하게 즉시 전투 불능
	var pit_f: Fixture = _fixture()
	var w_pit: CombatUnit = pit_f.units[0]
	w_pit.armor = _make_nolbu(pit_f.loot, 2, 4)
	w_pit.hit_points = w_pit.get_max_hit_points()
	w_pit.shield_points = 10
	w_pit.shield_turns = 3
	pit_f.actions.grid.pits.append(Vector2i(4, 5))
	pit_f.actions.resolution.land(w_pit, Vector2i(4, 5))
	_check(w_pit.hit_points == 0 and w_pit.shield_points == 0 and w_pit.shield_turns == 0
		and not pit_f.logs.any(func(line: String) -> bool: return "방어막 소멸" in line),
		"5번: 낭떠러지 낙사는 방어막 흡수·소멸 규칙을 거치지 않고 전투 불능")


## 6번: 십자 베기 2타가 놀부네 곳간 방어막 대상에게 적중 시 1타에서 방어막 소멸, 2타는 HP 직격.
func _test_06_nolbu_cross_slash_two_hits() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var defender: CombatUnit = f.units[2]
	defender.armor = _make_nolbu(f.loot, 0, 0)
	defender.hit_points = 12
	defender.shield_points = 10
	defender.shield_turns = 3
	# 1타: 명중 15, 피해 4(방어막 4 흡수 후 남은 6 소멸) / 2타: 명중 15, 피해 5(HP 직격 12→7)
	f.actions.dice = _dice([15, 4, 15, 5], [20, 20, 20, 20])
	_check(await f.actions.cross_slash(warrior, defender), "6번: 십자 베기 실행")
	_check(defender.shield_points == 0 and defender.shield_turns == 0 and defender.hit_points == 7,
		"6번: 1타에서 방어막 소멸 후 2타 피해 5가 HP에 그대로 들어감(12→7)")
	_check(f.logs.any(func(line: String) -> bool: return "방어막 소멸(남은 6)" in line),
		"6번: 1타 방어막 소멸 로그")


## 7번: 명예 회복 발동 — 십자 베기 2타, 휩쓸기 2명, 휩쓸기 4명(1회만), 기본 공격+강철 돌진 2타.
func _test_07_honor_recovery_triggers() -> void:
	# (A) 십자 베기 2타 → 1회 회복
	var cs_f: Fixture = _fixture()
	var cs_w: CombatUnit = cs_f.units[0]
	cs_w.weapon = _make_honor(cs_f.loot, 1, 1, 6)
	cs_w.hit_points = 5
	# 1타(명중 15, 피해 2), 2타(명중 15, 피해 2), 명예 회복(d6=4)
	cs_f.actions.dice = _dice([15, 2, 15, 2, 4], [20, 20, 20, 20, 6])
	_check(await cs_f.actions.cross_slash(cs_w, cs_f.units[2]), "7번(A): 십자 베기 2타")
	_check(cs_w.hit_points == 9 and cs_w.honor_recovery_hits == 2,
		"7번(A): 십자 베기 2타 명중 시 1회 회복(5+4=9)")

	# (B) 휩쓸기 2명 → 1회 회복
	var sw2_f: Fixture = _fixture()
	var sw2_w: CombatUnit = sw2_f.units[0]
	sw2_w.weapon = _make_honor(sw2_f.loot, 1, 1, 6)
	sw2_w.hit_points = 5
	sw2_f.units[2].cell = Vector2i(5, 4)
	sw2_f.units[3].cell = Vector2i(5, 3)
	sw2_f.actions.dice = _dice([15, 2, 15, 2, 3], [20, 20, 20, 20, 6])
	_check(await sw2_f.actions.sweep(sw2_w, Vector2i(5, 4)), "7번(B): 휩쓸기 2명")
	_check(sw2_w.hit_points == 8 and sw2_w.honor_recovery_hits == 2,
		"7번(B): 휩쓸기 2명 명중 시 1회 회복(5+3=8)")

	# (C) 휩쓸기 4명 → 여전히 1회만 회복 (3·4번째 명중에서는 회복 굴림 없음)
	var sw4_f: Fixture = _fixture()
	var sw4_w: CombatUnit = sw4_f.units[0]
	sw4_w.weapon = _make_honor(sw4_f.loot, 1, 1, 6)
	sw4_w.hit_points = 3
	sw4_f.units[2].cell = Vector2i(4, 3)
	sw4_f.units[3].cell = Vector2i(5, 3)
	var extra1: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 4))
	var extra2: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 5))
	sw4_f.units.append(extra1)
	sw4_f.units.append(extra2)
	sw4_f.actions.initialize(sw4_f.units, sw4_f.turns)
	# 1·2번째 명중 직후 d6=4 한 번만 굴리고, 3·4번째 명중에는 회복 굴림이 없다.
	sw4_f.actions.dice = _dice([15, 2, 15, 2, 4, 15, 2, 15, 2], [20, 20, 20, 20, 6, 20, 20, 20, 20])
	_check(await sw4_f.actions.sweep(sw4_w, Vector2i(5, 4)), "7번(C): 휩쓸기 4명")
	_check(sw4_w.hit_points == 7 and sw4_w.honor_recovery_hits == 4,
		"7번(C): 휩쓸기 4명 명중해도 턴당 1회만 회복(3+4=7)")

	# (D) 기본 공격 + 강철 돌진 2타 → 1회 회복
	var ac_f: Fixture = _fixture()
	var ac_w: CombatUnit = ac_f.units[0]
	ac_w.weapon = _make_honor(ac_f.loot, 1, 1, 6)
	ac_w.hit_points = 5
	ac_f.actions.dice = _dice([15, 2], [20, 20])
	_check(await ac_f.actions.attack(ac_w, ac_f.units[2]), "7번(D): 기본 공격 1타")
	_check(ac_w.hit_points == 5 and ac_w.honor_recovery_hits == 1, "7번(D): 1타 뒤에는 아직 미회복")
	ac_f.actions.dice = _dice([15, 2, 5], [20, 20, 6])
	_check(await ac_f.actions.steel_charge(ac_w, ac_f.units[2]), "7번(D): 강철 돌진 2타")
	_check(ac_w.hit_points == 10 and ac_w.honor_recovery_hits == 2,
		"7번(D): 기본 공격 + 강철 돌진 2타 명중 시 1회 회복(5+5=10)")


## 8번: 1회 명중은 미회복, 기회 공격·반격 명중 제외, 턴 묶음 확정 시 카운터 0 초기화 후 다음 턴 재발동.
func _test_08_honor_recovery_non_triggers_and_reset() -> void:
	# 1회 명중 → 미회복 + 다음 턴 초기화 후 재발동
	var f: Fixture = _fixture([0, 1, 2, 3])
	var warrior: CombatUnit = f.units[0]
	warrior.weapon = _make_honor(f.loot, 1, 1, 6)
	warrior.hit_points = 5
	f.actions.dice = _dice([15, 1], [20, 20])
	_check(await f.actions.attack(warrior, f.units[2]), "8번: 1회 기본 공격")
	_check(warrior.hit_points == 5 and warrior.honor_recovery_hits == 1, "8번: 1회 명중은 회복하지 않음")
	# 아군 턴 묶음(전사·궁수) 확정 → honor_recovery_hits 0 초기화
	f.turns.end_turn()
	f.turns.end_turn()
	_check(warrior.honor_recovery_hits == 0, "8번: 턴 묶음 확정 시 명예 회복 횟수 0으로 초기화")
	# 적 턴 경과 후 다음 전사 턴에 2회 명중 → 회복 발동
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == warrior, "8번: 다음 라운드 전사 턴 복귀")
	f.actions.dice = _dice([15, 1, 15, 1, 4], [20, 20, 20, 20, 6])
	_check(await f.actions.cross_slash(warrior, f.units[2]), "8번: 다음 턴 십자 베기 2타")
	_check(warrior.hit_points == 9 and warrior.honor_recovery_hits == 2, "8번: 다음 턴에는 0에서 시작해 다시 발동")

	# 기회 공격 명중은 세지 않음 (전사 턴에 이미 1회 명중한 뒤 적 턴 기회 공격으로 명중해도 미발동)
	var opp_f: Fixture = _fixture([2, 0, 1, 3])
	var opp_w: CombatUnit = opp_f.units[0]
	opp_w.weapon = _make_honor(opp_f.loot, 1, 1, 6)
	opp_w.hit_points = 5
	opp_w.honor_recovery_hits = 1
	opp_w.reaction_left = 1
	opp_f.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		opp_f.actions.resolve_reaction(true))
	opp_f.actions.dice = _dice([20, 1], ScriptedDice.attack_sides(opp_w) + ScriptedDice.damage_sides(opp_w))
	_check(await opp_f.actions.move_to(opp_f.units[2], Vector2i(5, 6)), "8번: 적 이탈 시 전사 기회 공격 명중")
	_check(opp_w.hit_points == 5 and opp_w.honor_recovery_hits == 1,
		"8번: 기회 공격 명중은 명예 회복 횟수에 들지 않음")

	# 반격 명중도 세지 않음
	var ctr_f: Fixture = _fixture([2, 0, 1, 3])
	var ctr_w: CombatUnit = ctr_f.units[0]
	ctr_w.weapon = _make_honor(ctr_f.loot, 1, 1, 6)
	ctr_w.hit_points = 5
	ctr_w.honor_recovery_hits = 1
	ctr_w.reaction_left = 1
	ctr_f.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		ctr_f.actions.resolve_reaction(true))
	ctr_f.actions.dice = _dice([1, 3], ScriptedDice.attack_sides(ctr_f.units[2]) + ScriptedDice.damage_sides(ctr_w, "counter"))
	_check(await ctr_f.actions.attack(ctr_f.units[2], ctr_w), "8번: 적 빗나감에 전사 반격 명중")
	_check(ctr_w.hit_points == 5 and ctr_w.honor_recovery_hits == 1,
		"8번: 반격 명중은 명예 회복 횟수에 들지 않음")


## 9번: 최대 HP 상한, 순수 주사위 눈만 사용(레벨·가감·가산 미가산), 로그·아이템 설명 검증.
func _test_09_honor_recovery_cap_raw_die_and_log() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.dice_level = 3
	var honor: Dictionary = _make_honor(f.loot, 2, 3, 8)
	warrior.weapon = honor
	warrior.armor = f.loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 4, "health_modifier": 2})
	# 레벨 3 전사 최대 HP = (12/2)*(3+1)+5 + 방어구 4 = 33
	var max_hp: int = warrior.get_max_hit_points()
	_check(max_hp == 33, "9번: 레벨 3 + 방어구 최대 HP 33")
	warrior.hit_points = 10
	f.units[2].hit_points = 40
	f.actions.dice = _dice([15, 2, 15, 2, 5], [20, 20, 20, 20, 8])
	_check(await f.actions.cross_slash(warrior, f.units[2]), "9번: 레벨·보너스 보유 상태에서 십자 베기")
	_check(warrior.hit_points == 15,
		"9번: 회복은 주사위 눈(5)만 사용(레벨 3·장비 건강 가감 2·피해 보정 3 제외, 10→15)")
	_check(f.logs.any(func(line: String) -> bool: return "명예 회복: 회복 d8 [5] → HP +5" in line),
		"9번: 로그에 '명예 회복: 회복 d8 [5] → HP +5' 기록")

	# 최대 HP 상한 절단
	warrior.honor_recovery_hits = 0
	warrior.cross_slash_left = 1
	warrior.action_left = 1
	warrior.bonus_action_left = 1
	warrior.hit_points = max_hp - 2
	f.logs.clear()
	f.actions.dice = _dice([15, 2, 15, 2, 7], [20, 20, 20, 20, 8])
	_check(await f.actions.cross_slash(warrior, f.units[2]), "9번: 최대 HP 근처에서 십자 베기")
	_check(warrior.hit_points == max_hp, "9번: 회복이 최대 HP를 넘지 않음")
	_check(f.logs.any(func(line: String) -> bool: return "명예 회복: 회복 d8 [7] → HP +2" in line),
		"9번: 상한 절단 로그에 눈 [7]과 실제 회복량 +2 기록")

	# 아이템 설명에 '회복 d8' 포함
	var desc: String = f.loot.describe(honor, warrior)
	_check("회복 d8" in desc and "HP를 d8만큼 회복합니다." in desc,
		"9번: 명예 회복 아이템 설명에 '회복 d8' 표시: " + desc)


## 10번: 막별 회복 주사위 범위(1막엔 직업 전용 유니크가 드랍되지 않는다. 2막 d6/d8/d10, 3막 d8/d10/d12), 저장·복원 왕복, 잘못된 heal_die 거부.
func _test_10_honor_recovery_act_drops_and_save() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(1, 2))
	var archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(1, 3))
	var party: Array[CombatUnit] = [warrior, archer]
	var expected_by_act: Dictionary = {2: [6, 8, 10], 3: [8, 10, 12]}

	# 전사 포함 풀에서 ticket 10은 명예 회복이다. 각 막의 모든 후보와 무작위 반복이 범위 안인지 확인.
	var min_atk_by_act: Array[int] = [1, 3, 5]
	var min_dmg_by_act: Array[int] = [1, 4, 7]
	for act: int in [2, 3]:
		var expected: Array = expected_by_act[act]
		var seen: Array[int] = []
		for choice_roll: int in range(1, expected.size() + 1):
			# 유니크 후보 2번째(명예 회복), attack_bonus, damage_bonus, heal_die choice_roll
			var item: Dictionary = loot.roll_item(
				ScriptedDice.new([2, min_atk_by_act[act - 1], min_dmg_by_act[act - 1], choice_roll], [], [0.0]).then_seeded(),
				act, party)
			_check(item.get("id") == "honor_recovery", "10번: %d막 유니크 후보 2번째는 명예 회복" % act)
			var die: int = int(item.get("stats", {}).get("heal_die", 0))
			_check(die in expected, "10번: %d막 heal_die d%d는 허용 범위 안" % [act, die])
			seen.append(die)
		seen.sort()
		_check(seen == expected, "10번: %d막 heal_die 후보 전체 일치: %s" % [act, str(seen)])

	# 잘못된 heal_die 거부 (is_valid_item)
	for bad_die: int in [0, 3, 5, 7, 9, 14, 20]:
		var bad_item: Dictionary = _make_honor(loot, 1, 1, bad_die)
		_check(not loot.is_valid_item(bad_item), "10번: 유효하지 않은 heal_die(%d)는 is_valid_item에서 거부" % bad_die)

	# CombatSnapshot + GameSave 저장·복원 왕복에서 heal_die 보존 + 잘못된 heal_die/착용자 거부
	var enemy: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 2))
	var units: Array[CombatUnit] = [warrior, archer, enemy]
	var turns: CombatTurns = CombatTurns.new()
	ScriptedDice.arrange_turns(turns, units, units)
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	actions.grid.map_size = Vector2i(10, 10)
	var progress: CombatActProgress = CombatActProgress.new(9)
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = [[warrior.kind, true], [archer.kind, true], [enemy.kind, false]]
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta

	warrior.weapon = _make_honor(loot, 3, 4, 10)
	loot.bag.append(_make_honor(loot, 1, 2, 6))
	var state: Dictionary = CombatSnapshot.capture_combat(progress, false, actions, loot, units, turns, warrior)
	_check(CombatSnapshot.is_valid_combat(state, 9, lookup, loot), "10번: 명예 회복 포함 전투 스냅샷 검증 통과")

	# 잘못된 heal_die 변조 시 is_valid_combat 거부
	var bad_die_state: Dictionary = state.duplicate(true)
	bad_die_state.units[0].weapon.stats.heal_die = 5
	_check(not CombatSnapshot.is_valid_combat(bad_die_state, 9, lookup, loot),
		"10번: 잘못된 heal_die(5) 스냅샷은 CombatSnapshot.is_valid_combat 거부")
	var bad_bag_state: Dictionary = state.duplicate(true)
	bad_bag_state.bag[0].stats.heal_die = 7
	_check(not CombatSnapshot.is_valid_combat(bad_bag_state, 9, lookup, loot),
		"10번: 가방 속 잘못된 heal_die(7) 스냅샷 거부")
	var wrong_owner_state: Dictionary = state.duplicate(true)
	wrong_owner_state.units[1].weapon = _make_honor(loot, 1, 1, 6)
	_check(not CombatSnapshot.is_valid_combat(wrong_owner_state, 9, lookup, loot),
		"10번: 궁수가 명예 회복을 장착한 스냅샷 거부")

	# GameSave 파일 왕복
	var prev_path: String = GameSave.path
	GameSave.path = "user://test_unique_warrior_save.bin"
	var sections: Dictionary = CombatSnapshot.capture_sections(state, CombatUnitDefinitions.default_party(), false)
	var write_err: Error = GameSave.write(1, 1, sections)
	_check(write_err == OK, "10번: GameSave 쓰기 성공")
	var loaded: Dictionary = GameSave.read()
	GameSave.delete()
	GameSave.path = prev_path
	_check(not loaded.is_empty() and CombatSnapshot.is_valid_combat(loaded.sections.combat, 9, lookup, loot),
		"10번: GameSave 읽기 및 검증 통과")

	var r_warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(0, 0))
	var r_archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(0, 1))
	var r_enemy: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 5))
	var r_units: Array[CombatUnit] = [r_warrior, r_archer, r_enemy]
	var r_turns: CombatTurns = CombatTurns.new()
	var r_actions: CombatActions = CombatActions.new()
	r_actions.initialize(r_units, r_turns)
	var r_progress: CombatActProgress = CombatActProgress.new(9)
	var r_loot: CombatLoot = CombatLoot.new()
	CombatSnapshot.apply_combat(loaded.sections.combat, r_progress, r_loot, r_units, r_actions, r_turns,
		func(saved: Dictionary) -> CombatUnit: return _make_unit(saved.kind, false, saved.cell),
		func() -> void: pass)
	_check(r_warrior.weapon.get("id") == "honor_recovery"
		and int(r_warrior.weapon.get("stats", {}).get("heal_die", 0)) == 10,
		"10번: 저장·복원 후 장착 명예 회복 heal_die(10) 보존")
	_check(r_loot.bag.size() == 1 and r_loot.bag[0].get("id") == "honor_recovery"
		and int(r_loot.bag[0].get("stats", {}).get("heal_die", 0)) == 6,
		"10번: 저장·복원 후 가방 명예 회복 heal_die(6) 보존")


## 17번 & 18번: 상자·바위 타격 미카운트, 2타로 대상 쓰러짐 직후 회복 발동.
func _test_17_18_honor_recovery_props_and_incapacitate() -> void:
	# 17번: 나무 상자·바위 타격은 세지 않음. 상자 1타 + 유닛 1타는 미회복.
	var prop_f: Fixture = _fixture()
	var pw: CombatUnit = prop_f.units[0]
	pw.weapon = _make_honor(prop_f.loot, 1, 1, 6)
	pw.hit_points = 5
	var crate: CombatGrid.Prop = prop_f.actions.create_prop(Vector2i(4, 3), "crate")
	var rock: CombatGrid.Prop = prop_f.actions.create_prop(Vector2i(4, 5), "rock")
	prop_f.actions.dice = _dice([1], [20])
	_check(await prop_f.actions.attack_prop(pw, crate), "17번: 나무 상자 타격")
	_check(pw.honor_recovery_hits == 0 and pw.hit_points == 5, "17번: 상자 타격은 명예 회복 횟수에 들지 않음")
	pw.action_left = 1
	prop_f.actions.dice = _dice([], [])
	_check(await prop_f.actions.attack_prop(pw, rock), "17번: 바위 타격")
	_check(pw.honor_recovery_hits == 0 and pw.hit_points == 5, "17번: 바위 타격은 명예 회복 횟수에 들지 않음")
	pw.action_left = 1
	prop_f.actions.dice = _dice([15, 2], [20, 20])
	_check(await prop_f.actions.attack(pw, prop_f.units[2]), "17번: 같은 턴 유닛 1타")
	_check(pw.honor_recovery_hits == 1 and pw.hit_points == 5,
		"17번: 상자·바위 + 유닛 1타는 횟수 1이므로 회복하지 않음")

	# 18번: 2타 피해 처리 직후 회복(대상이 2타로 쓰러져도 회복하며 downed 이후 healed 발생)
	var kill_f: Fixture = _fixture()
	var kw: CombatUnit = kill_f.units[0]
	var target: CombatUnit = kill_f.units[2]
	kw.weapon = _make_honor(kill_f.loot, 1, 1, 6)
	kw.hit_points = 5
	target.hit_points = 4
	var events: Array[String] = []
	kill_f.actions.downed.connect(func(u: CombatUnit) -> void:
		if u == target:
			events.append("downed"))
	kill_f.actions.healed.connect(func(u: CombatUnit, _amt: int) -> void:
		if u == kw:
			events.append("healed"))
	# 1타: 명중 15, 피해 1(대상 HP 4→2, damage_bonus 1 포함) / 2타: 명중 15, 피해 5(대상 HP 0, 전투 불능) → 회복 d6=4
	kill_f.actions.dice = _dice([15, 1, 15, 5, 4], [20, 20, 20, 20, 6])
	_check(await kill_f.actions.cross_slash(kw, target), "18번: 2타로 대상을 쓰러뜨리는 십자 베기")
	_check(target.hit_points == 0 and kw.hit_points == 9,
		"18번: 2타로 대상이 전투 불능이 되어도 전사 회복(5+4=9)")
	_check(events == ["downed", "healed"],
		"18번: 2타 피해·전투 불능 처리 직후에 회복 발생: " + str(events))


## 11번: 고사리 갑주 장착·해제 시 vine_pull 부여/제거, 사용 불가 조건·이유, 범위·미리보기.
func _test_11_bracken_grant_availability_and_preview() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	_check(not CombatActionRules.belongs_to(warrior, "vine_pull"), "11번: 미장착 시 덩굴 끌기 없음")
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	_check(CombatActionRules.belongs_to(warrior, "vine_pull"), "11번: 고사리 갑주 장착 시 덩굴 끌기 부여")
	warrior.armor = {}
	_check(not CombatActionRules.belongs_to(warrior, "vine_pull"), "11번: 고사리 갑주 해제 시 덩굴 끌기 제거")
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)

	# 거리 2인 적이 없음 (units[2]는 주변(5,4), units[3]은 거리 3(7,4))
	_check(not f.actions.can_use(warrior, "vine_pull")
		and f.actions.unavailable_reason(warrior, "vine_pull") == "2칸 떨어진 곳에 끌려올 적이 없음",
		"11번: 거리 2인 적이 없으면 비활성 + 이유 문구")

	# 적을 거리 2(6,4)에 배치하되 전사 주변 8칸을 모두 막음
	f.units[3].cell = Vector2i(6, 4)
	f.units[1].cell = Vector2i(3, 4)
	f.units[2].cell = Vector2i(5, 4)
	f.actions.create_prop(Vector2i(4, 3), "crate")
	f.actions.grid.blocked_cells.append_array([Vector2i(4, 5), Vector2i(3, 3), Vector2i(5, 3), Vector2i(3, 5), Vector2i(5, 5)])
	_check(not f.actions.can_use(warrior, "vine_pull")
		and f.actions.unavailable_reason(warrior, "vine_pull") == "주변에 빈 칸이 없음",
		"11번: 전사 주변 8칸이 모두 막히면 비활성 + 이유 문구")

	# 주변 칸 하나 열면 사용 가능 + action_range_cells + CombatSelection 미리보기
	f.actions.grid.blocked_cells.erase(Vector2i(4, 5))
	_check(f.actions.can_use(warrior, "vine_pull")
		and f.actions.unavailable_reason(warrior, "vine_pull").is_empty(),
		"11번: 거리 2인 적과 주변 빈 칸이 있으면 사용 가능")
	var range_cells: Array[Vector2i] = f.actions.action_range_cells(warrior, "vine_pull")
	_check(range_cells.size() == 25 and Vector2i(6, 4) in range_cells and Vector2i(6, 6) in range_cells
		and Vector2i(7, 4) not in range_cells,
		"11번: action_range_cells는 체비쇼프 거리 2 이하 5×5 25칸")
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(warrior, f.actions, "vine_pull")
	var preview: CombatSelection.Preview = selection.build_preview(warrior, f.actions, f.units)
	_check(f.units[3] in preview.previewed_units and f.units[2] not in preview.previewed_units
		and f.units[1] not in preview.previewed_units,
		"11번: build_preview의 previewed_units에 거리 2인 적만 포함")
	_check("덩굴 끌기" in preview.target_note and "대상 1명" in preview.target_note,
		"11번: 미리보기 안내 문구에 대상 수·DC 포함: " + preview.target_note)


## 12번: 힘 내성굴림(동점 포함 버팀, 미만 끌림), 가까운 적 우선, 빈 칸 부족 시 제자리 + '끌려올 칸 없음'.
func _test_12_bracken_saves_and_overflow() -> void:
	# 동점 버팀 vs 실패 끌림 (DC = max(1, 3+3) = 6)
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	var enemy_near: CombatUnit = f.units[2]
	var enemy_far: CombatUnit = f.units[3]
	enemy_near.kind = CombatUnit.Kind.WARRIOR
	enemy_far.kind = CombatUnit.Kind.WARRIOR
	enemy_near.cell = Vector2i(6, 4) # dist^2 = 4, 1번째 처리
	enemy_far.cell = Vector2i(6, 6)  # dist^2 = 8, 2번째 처리
	# enemy_near는 힘 d10 눈 6(동점 ≥ DC 6 → 버팀), enemy_far는 힘 d10 눈 5(< DC 6 → (5,5)로 끌림)
	f.actions.dice = _dice([6, 5], [10, 10])
	_check(await f.actions.vine_pull(warrior), "12번: 덩굴 끌기 실행")
	_check(enemy_near.cell == Vector2i(6, 4) and enemy_far.cell == Vector2i(5, 5),
		"12번: 동점(6==6)은 버티고 미만(5<6)은 가장 가까운 주변 빈 칸(5,5)으로 끌림")
	_check(f.logs.any(func(line: String) -> bool: return "버팀" in line)
		and f.logs.any(func(line: String) -> bool: return "끌려옴" in line),
		"12번: 버팀·끌려옴 로그 기록")

	# 빈 칸 부족: 주변 빈 칸 1개((5,4))만 남기고 2명 모두 실패 → 가까운 적이 차지, 먼 적은 제자리 + '끌려올 칸 없음'
	var ov_f: Fixture = _fixture()
	var ov_w: CombatUnit = ov_f.units[0]
	ov_w.armor = _make_bracken(ov_f.loot, 2, 4, 3)
	ov_f.units[1].cell = Vector2i(3, 4) # 서쪽 점유
	ov_f.actions.create_prop(Vector2i(4, 3), "crate") # 북쪽 막힘
	ov_f.actions.create_prop(Vector2i(4, 5), "crate") # 남쪽 막힘
	for diagonal: Vector2i in [Vector2i(3, 3), Vector2i(5, 3), Vector2i(3, 5), Vector2i(5, 5)]:
		ov_f.actions.create_prop(diagonal, "crate") # 대각선 4칸도 막힘 → 빈 칸은 (5,4) 하나뿐
	var closer: CombatUnit = ov_f.units[2]
	var farther: CombatUnit = ov_f.units[3]
	closer.kind = CombatUnit.Kind.WARRIOR
	farther.kind = CombatUnit.Kind.WARRIOR
	closer.cell = Vector2i(6, 4)  # dist^2 = 4
	farther.cell = Vector2i(6, 6) # dist^2 = 8
	ov_f.actions.dice = _dice([2, 2], [10, 10])
	_check(await ov_f.actions.vine_pull(ov_w), "12번: 빈 칸 부족 상황 덩굴 끌기")
	_check(closer.cell == Vector2i(5, 4) and farther.cell == Vector2i(6, 6),
		"12번: 가까운 적이 유일한 빈 칸(5,4)을 차지하고 먼 적은 제자리에 남음")
	_check(ov_f.logs.any(func(line: String) -> bool: return "끌려올 칸 없음" in line),
		"12번: 로그에 '끌려올 칸 없음' 기록")


## 13번: 기회 공격 미유발, 더 높은 칸·막힌 칸·낭떠러지·점유 칸 제외, 장판 진입 효과 처리.
func _test_13_bracken_forced_movement_rules() -> void:
	# 기회 공격 미유발 + 장판 진입 효과
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	# 아군 근접 감시자를 적(6,4) 주변 칸(6,3)에 배치해도 끌려올 때 기회 공격 없음
	var watcher: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(6, 3))
	watcher.reaction_left = 1
	f.units.append(watcher)
	f.units[2].cell = Vector2i(6, 4)
	f.units[3].cell = Vector2i(9, 9)
	f.actions.initialize(f.units, f.turns)
	f.actions.create_ground(warrior, Vector2i(5, 4), "burn")
	var reactions_asked: Array[String] = []
	f.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		reactions_asked.append(kind)
		f.actions.resolve_reaction(true))
	f.actions.dice = _dice([1], [10])
	_check(await f.actions.vine_pull(warrior), "13번: 불 장판 위 주변 칸으로 덩굴 끌기")
	_check(f.units[2].cell == Vector2i(5, 4), "13번: 적이 불 장판 칸(5,4)으로 끌려옴")
	_check(reactions_asked.is_empty() and watcher.reaction_left == 1,
		"13번: 끌려오는 이동은 기회 공격을 일으키지 않음")
	_check(f.units[2].get_status_count("burn") > 0,
		"13번: 불 장판에 도착하면 진입 효과(화상) 처리")

	# 더 높은 칸·막힌 칸·낭떠러지·점유 칸 모두 제외
	var ex_f: Fixture = _fixture()
	var ex_w: CombatUnit = ex_f.units[0]
	ex_w.armor = _make_bracken(ex_f.loot, 2, 4, 3)
	var target: CombatUnit = ex_f.units[2]
	target.cell = Vector2i(6, 4) # 높이 0
	ex_f.units[3].cell = Vector2i(9, 9)
	ex_f.units[1].cell = Vector2i(3, 4)              # 점유 칸
	ex_f.actions.grid.heights[Vector2i(5, 4)] = 1    # 더 높은 칸 (가장 가깝지만 제외)
	ex_f.actions.grid.heights[Vector2i(5, 3)] = 1
	ex_f.actions.grid.blocked_cells.append_array([Vector2i(4, 3), Vector2i(3, 3), Vector2i(3, 5)]) # 막힌 칸
	ex_f.actions.grid.pits.append_array([Vector2i(4, 5), Vector2i(5, 5)])    # 낭떠러지
	_check(ex_f.actions.vine_pull_destinations(ex_w, target).is_empty(),
		"13번: 더 높은 칸·막힌 칸·낭떠러지·점유 칸은 모두 끌림 목적지에서 제외")
	# (4,3) 막힘 해제 → 더 높은 (5,4) 대신 같은 높이의 (4,3)으로 끌림
	ex_f.actions.grid.blocked_cells.erase(Vector2i(4, 3))
	_check(ex_f.actions.vine_pull_destinations(ex_w, target) == [Vector2i(4, 3)],
		"13번: 유일한 유효 주변 칸 (4,3)만 목적지로 선택")
	ex_f.actions.dice = _dice([1], [10])
	_check(await ex_f.actions.vine_pull(ex_w) and target.cell == Vector2i(4, 3),
		"13번: 더 높은 칸·낭떠러지·점유 칸을 피하고 (4,3)으로 끌림")

	# 모서리 규칙: 두 옆 칸이 모두 막힌 대각선 칸으로는 끌려오지 않는다. 하나만 막혔으면 끌려온다.
	var corner: Fixture = _fixture()
	var corner_w: CombatUnit = corner.units[0]
	var corner_target: CombatUnit = corner.units[2]
	corner_target.cell = Vector2i(6, 6)
	corner.units[3].cell = Vector2i(9, 9)
	corner.actions.create_prop(Vector2i(5, 4), "crate")
	_check(corner.actions.vine_pull_destinations(corner_w, corner_target) == [Vector2i(5, 5)],
		"13번: 옆 칸 하나만 막힌 대각선 칸(5,5)은 끌림 목적지")
	corner.actions.create_prop(Vector2i(4, 5), "crate")
	_check(Vector2i(5, 5) not in corner.actions.vine_pull_destinations(corner_w, corner_target),
		"13번: 벽 모서리에 막힌 대각선 칸(5,5)은 끌림 목적지에서 제외")


## 14번: 덩굴 끌기 DC = max(1, max(1, 지능 표준값 3 + 주사위 레벨 + 장비의 지능 가감) + 무기 명중 가산).
## 레벨 0에서 무기 없음·일반 무기·명예 회복·음수 하한을 확인한다.
func _test_14_bracken_dc_calculation() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	_check(CombatActionRules.save_dc(warrior, "vine_pull") == 6,
		"14번: 무기 없음 + 지능 가감 +3 → DC 6")

	warrior.weapon = f.loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 1})
	_check(CombatActionRules.save_dc(warrior, "vine_pull") == 8,
		"14번: 일반 무기(명중 +2) + 지능 가감 +3 → DC 8")

	warrior.armor = _make_bracken(f.loot, 3, 6, 4)
	warrior.weapon = _make_honor(f.loot, 3, 4, 8)
	_check(CombatActionRules.save_dc(warrior, "vine_pull") == 10,
		"14번: 명예 회복(명중 +3) + 지능 가감 +4 → DC 10")

	# 실제 시전 로그에도 계산된 DC 10 표시
	f.units[2].cell = Vector2i(6, 4)
	f.units[3].cell = Vector2i(9, 9)
	f.actions.dice = _dice([1], [10])
	_check(await f.actions.vine_pull(warrior), "14번: DC 10으로 덩굴 끌기 시전")
	_check(f.logs.any(func(line: String) -> bool: return "힘 내성 DC 10" in line),
		"14번: 시전 로그에 '힘 내성 DC 10' 표시")

	warrior.dice_level = 2
	_check(CombatActionRules.save_dc(warrior, "vine_pull") == 12,
		"14번: 지능 표준값 3 + 주사위 레벨 2 + 장비 지능 가감 4 + 명중 가산 3 = DC 12")

	# 음수 지능 가감 하한 1 확인
	warrior.dice_level = 0
	warrior.weapon = {}
	warrior.armor = {"stats": {"intelligence_modifier": -5}}
	_check(CombatActionRules.save_dc(warrior, "vine_pull") == 1,
		"14번: 음수 지능 가감이어도 DC 하한 1 유지")


## 14번: 지능 가감 +3에서 주사위 레벨과 철검 장착 여부를 조합한다.
func _test_14_bracken_pull_chance() -> void:
	var f: Fixture = _fixture()
	f.units[0].armor = _make_bracken(f.loot)
	var sword: Dictionary = f.loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	_check_bracken_pull(f, 0, {}, 6, 0.5)
	_check_bracken_pull(f, 0, sword, 7, 0.6)
	_check_bracken_pull(f, 1, {}, 7, 0.6)
	_check_bracken_pull(f, 1, sword, 8, 0.7)


func _check_bracken_pull(f: Fixture, level: int, weapon: Dictionary, expected_dc: int, expected_chance: float) -> void:
	var warrior: CombatUnit = f.units[0]
	var barbarian: CombatUnit = f.units[2]
	warrior.dice_level = level
	warrior.weapon = weapon
	var label: String = "14번: 레벨 %d, %s" % [level, "무기 없음" if weapon.is_empty() else "철검"]
	var dc: int = CombatActionRules.save_dc(warrior, "vine_pull")
	_check(dc == expected_dc, "%s → DC %d" % [label, expected_dc])
	var chance: float = 1.0 - CombatActionRules.save_chance(warrior, barbarian, "vine_pull")
	_check(is_equal_approx(chance, expected_chance),
		"%s → 풋내기 야만인이 끌려올 확률 %.0f%%" % [label, expected_chance * 100.0])
	for face: int in range(1, 11):
		f.actions.dice = _dice([face], [10])
		var save: CombatChecks.RollResult = f.actions.resolution.roll_save(barbarian, "vine_pull", dc)
		_check(save.success == (face >= expected_dc),
			"%s → 풋내기 야만인 힘 내성 d10 눈 %d, DC %d" % [label, face, expected_dc])


## 15번: 전투마다 1회 — 사용 후 비활성, begin_stage() 후 1회 복구.
func _test_15_bracken_per_combat_use() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	f.units[2].cell = Vector2i(6, 4)
	f.units[3].cell = Vector2i(9, 9)
	f.actions.dice = _dice([1], [10])
	_check(await f.actions.vine_pull(warrior), "15번: 첫 덩굴 끌기 사용")
	_check(warrior.vine_pull_uses == 0, "15번: 사용 후 남은 횟수 0")
	# 보조 행동이 다시 있어도 같은 전투에서 재사용 불가
	warrior.bonus_action_left = 1
	f.units[2].cell = Vector2i(6, 4)
	_check(not f.actions.can_use(warrior, "vine_pull")
		and f.actions.unavailable_reason(warrior, "vine_pull") == "이번 전투의 횟수를 모두 씀",
		"15번: 같은 전투에서 두 번째 사용 불가 + 이유 문구")
	# 다음 전투(begin_stage)에서 횟수 1 복구
	warrior.begin_stage(false)
	warrior.bonus_action_left = 1
	_check(warrior.vine_pull_uses == 1 and f.actions.can_use(warrior, "vine_pull"),
		"15번: begin_stage() 후 횟수 1 복구되어 다시 사용 가능")


## 19번: 기절한 적은 내성 판정 없이 끌림, 전투 불능 유닛·아군은 대상 제외.
func _test_19_bracken_stunned_incapacitated_and_allies() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	var ally: CombatUnit = f.units[1]
	var stunned_enemy: CombatUnit = f.units[2]
	var dead_enemy: CombatUnit = f.units[3]
	ally.cell = Vector2i(4, 6)          # 거리 2 아군 → 제외
	stunned_enemy.cell = Vector2i(6, 4) # 거리 2 기절 적 → 판정 없이 끌림
	stunned_enemy.is_stunned = true
	dead_enemy.cell = Vector2i(2, 4)    # 거리 2 전투 불능 적 → 제외
	dead_enemy.hit_points = 0
	_check(f.actions.vine_pull_targets(warrior) == [stunned_enemy],
		"19번: 전투 불능 유닛과 아군은 대상 제외, 기절 적은 대상 포함")
	# 주사위 0개: 기절한 적은 내성 굴림을 전혀 하지 않음을 ScriptedDice로 보장
	f.actions.dice = _dice([], [])
	_check(await f.actions.vine_pull(warrior), "19번: 기절 적 대상 덩굴 끌기")
	_check(stunned_enemy.cell == Vector2i(5, 4) and ally.cell == Vector2i(4, 6) and dead_enemy.cell == Vector2i(2, 4),
		"19번: 기절 적은 판정 없이 (5,4)로 끌리고 아군·전투 불능 적은 제자리")
	_check(f.logs.any(func(line: String) -> bool: return "기절 — 내성 판정 없음" in line),
		"19번: 기절 무판정 로그 기록")


## 20번: 체비쇼프 거리 <= 2 영향 칸, 직선 거리가 가까운 일직선(2,0)이 대각선(2,2)보다 먼저 처리, 먼저 차지한 칸은 점유 칸으로 취급.
func _test_20_bracken_distance_order_and_occupancy() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.armor = _make_bracken(f.loot, 2, 4, 3)
	var area: Array[Vector2i] = f.actions.vine_pull_area_cells(warrior)
	_check(Vector2i(5, 5) in area and Vector2i(6, 4) in area and Vector2i(6, 5) in area and Vector2i(6, 6) in area
		and Vector2i(4, 4) in area and Vector2i(7, 4) not in area and Vector2i(7, 5) not in area,
		"20번: 영향 칸은 체비쇼프 거리 2 이하(직선 (2,0)·대각선 (2,2) 포함, 거리 3+ 제외)")

	# 주변(대각선 (5,5))과 거리 3(7,5) 적은 대상 아님
	f.units[2].cell = Vector2i(5, 5)
	f.units[3].cell = Vector2i(7, 5)
	_check(f.actions.vine_pull_targets(warrior).is_empty(),
		"20번: 주변(거리 1, 대각선 포함)과 거리 3 적은 대상 제외")

	# 대각선 (6,6)(유클리드 sqrt(8))과 일직선 (6,4)(유클리드 2) 배치.
	# 나머지를 막아 빈 주변 칸을 (5,4)와 (3,4) 두 개만 남긴다.
	# 일직선 적이 먼저 처리되어 (5,4)를 차지하므로 대각선 적은 (5,4) 대신 (3,4)로 끌린다.
	f.units[1].cell = Vector2i(0, 0)
	f.actions.create_prop(Vector2i(4, 3), "crate")
	f.actions.create_prop(Vector2i(4, 5), "crate")
	var diag_enemy: CombatUnit = f.units[2]
	var ortho_enemy: CombatUnit = f.units[3]
	diag_enemy.kind = CombatUnit.Kind.WARRIOR
	ortho_enemy.kind = CombatUnit.Kind.ARCHER
	diag_enemy.cell = Vector2i(6, 6)
	ortho_enemy.cell = Vector2i(6, 4)
	for diagonal: Vector2i in [Vector2i(3, 3), Vector2i(5, 3), Vector2i(3, 5), Vector2i(5, 5)]:
		f.actions.create_prop(diagonal, "crate")
	# 일직선(힘 d4=1) 먼저, 대각선(힘 d10=1) 나중 → 주사위 면 수 [4, 10]으로 처리 순서까지 엄격 검증
	f.actions.dice = _dice([1, 1], [4, 10])
	_check(await f.actions.vine_pull(warrior), "20번: 대각선·일직선 동시 덩굴 끌기")
	_check(ortho_enemy.cell == Vector2i(5, 4) and diag_enemy.cell == Vector2i(3, 4),
		"20번: 일직선(6,4)이 먼저 (5,4)를 차지하고, 점유된 (5,4) 대신 대각선(6,6)이 (3,4)로 끌림")
