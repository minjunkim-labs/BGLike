extends SceneTree
## 드랍 모델과 실제 보상·정비 입력을 검사한다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

class ScriptedLoot extends CombatLoot:
	var scripted_dice: CombatDice

	func _init(source_data: Variant = null) -> void:
		super(source_data)

	func roll_rewards(monster_count: int, _dice: CombatDice, act_number: int, party: Array[CombatUnit] = []) -> Array[Dictionary]:
		return super.roll_rewards(monster_count, scripted_dice, act_number, party)

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	MonsterBaseline.apply()
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var script: Script = load("res://scenes/combat/loot.gd") as Script
	_check(script != null, "드랍 모델 로드")
	if script != null:
		var loot: CombatLoot = script.new() as CombatLoot
		var dice: CombatDice = CombatDice.new()
		dice.seed = 55
		_test_catalog_and_validation(loot)
		_test_armor_hit_points(loot)
		_test_weapon_hit_points(loot)
		_test_bag_replacement()
		_test_bag_capacity()
		_test_bag_use()
		_test_armor_unequip()
		_test_act_values(loot, dice)
		_test_icons(loot)
		var zero_drop_loot: CombatLoot = _loot_with(loot, {"extra_drop_chance": 0.0})
		_check(zero_drop_loot.roll_rewards(2, dice, 1).size() == 1, "추가 확률0이어도 보장1개")
		var full_drop_loot: CombatLoot = _loot_with(loot, {"extra_drop_chance": 1.0})
		_check(full_drop_loot.roll_rewards(2, dice, 1).size() == 3, "확률1이면 보장1개와 몬스터당1개")
		_check(loot.roll_rewards(1, ScriptedDice.new([], [], [0.349]).then_seeded(), 1).size() == 2,
			"추가 드랍 굴림 0.349는 35% 성공")
		_check(loot.roll_rewards(1, ScriptedDice.new([], [], [0.35]).then_seeded(), 1).size() == 1,
			"추가 드랍 굴림 0.35는 35% 실패")
		_test_items(dice)
		_test_modifier_items(loot)
		_test_signed_stats_and_max_hp_floor(loot)
		_test_floor_loot(loot)
		_test_roll_item(loot)
		_test_victory_pickups(loot)
		_test_potion_kinds()
		_test_potion_slots()
		_test_drop_pool_party_filter(loot)
		_test_drop_roll(loot)
		MonsterBaseline.use_starting_dice()
		_test_earned_uniques()
		_test_wear_check()
		MonsterBaseline.apply()
		_test_unique_effect_hooks(loot)
	# 착용 조건은 시작 주사위로 본다.
	MonsterBaseline.use_starting_dice()
	await _test_archer_unique_preparation_ui()
	await _test_preparation_badge_and_run_track()
	await _test_preparation_detail_fits_catalog()
	await _test_english_preparation_layout()
	await _test_preparation_full_bag_compare()
	MonsterBaseline.apply()
	await _test_reward_flow()
	await _test_crate_loot_flow()
	await _test_full_bag_finish()
	await _test_bag_scene_use()
	await _test_oil_bottle_scene()
	await _test_armor_unequip_scene()
	await _test_finish_preference()
	await _test_accidental_advance()
	await _test_scaled_combat()
	await _test_spiderling_rewards()
	await _test_boss_reward_boundary()
	# 완료된 검사 코루틴의 참조를 해제한 뒤 종료한다.
	await process_frame
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat loot: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _loot_with(base: CombatLoot, overrides: Dictionary) -> CombatLoot:
	var items: Array = []
	for id: String in base.item_ids():
		items.append(base.definition(id))
	var source: Dictionary = {
		"bag_limit": base.bag_limit(),
		"potion_limit": base.potion_limit(),
		"extra_drop_chance": base.extra_drop_chance(),
		"items": items,
	}
	for key: String in overrides:
		source[key] = overrides[key]
	return CombatLoot.new(source)


func _test_catalog_and_validation(loot: CombatLoot) -> void:
	_check(loot.bag_limit() == 12 and loot.potion_limit() == 3
		and is_equal_approx(loot.extra_drop_chance(), 0.35), "카탈로그 한도와 추가 드랍 확률을 메서드로 조회한다")
	_check(loot.item_ids() == ["trial_weapon", "trial_armor", "healing_potion", "mana_potion", "oil_bottle", "poison_fog_bottle", "water_bottle",
			"nolbu_granary", "honor_recovery", "bracken_armor", "shortbow", "wind_bow", "oji_bow", "wanderer_armor",
			"groundwater_guide", "obsidian_robe", "ninth_life"]
		and loot.item_ids("weapon") == ["trial_weapon", "honor_recovery", "shortbow", "wind_bow", "oji_bow", "groundwater_guide"]
		and loot.item_ids("armor") == ["trial_armor", "nolbu_granary", "bracken_armor", "wanderer_armor", "obsidian_robe", "ninth_life"]
		and loot.item_ids("potion") == ["healing_potion", "mana_potion", "oil_bottle", "poison_fog_bottle", "water_bottle"], "종류별 아이템 id 목록을 조회한다")
	var def_copy: Dictionary = loot.definition("trial_weapon")
	def_copy["name"] = "변경됨"
	_check(loot.definition("trial_weapon").get("name") == "철검" and loot.definition("missing").is_empty(),
		"카탈로그 정의 조회는 원본 보호 사본을 반환하고 없는 id는 빈 Dictionary다")
	var weapon: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 2})
	var armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 4})
	var potion: Dictionary = loot.make_item("healing_potion")
	_check(weapon.size() == 3 and weapon.get("id") == "trial_weapon" and weapon.get("act") == 1
		and weapon.get("stats") == {"attack_bonus": 1, "damage_bonus": 2}
		and not weapon.has("name") and not weapon.has("kind") and not weapon.has("icon"),
		"아이템 인스턴스는 경량 {id, stats, act} 형태다")
	_check(loot.make_item("없는_아이템").is_empty(), "모르는 id로 make_item을 부르면 빈 Dictionary다")
	_check(loot.kind_of(weapon) == "weapon" and loot.kind_of(armor) == "armor"
		and loot.kind_of(potion) == "potion" and loot.kind_of({}).is_empty(),
		"아이템 종류는 id로 카탈로그에서 조회한다")
	_check(loot.name_of(weapon) == "철검" and loot.name_of(potion) == "회복 물약"
		and loot.name_of({}).is_empty(), "아이템 이름은 id로 카탈로그에서 조회한다")
	_check(loot.is_valid_item(weapon) and loot.is_valid_item(armor) and loot.is_valid_item(potion),
		"정상 {id, stats, act} 아이템 검증 통과")
	_check(not loot.is_valid_item({}) and not loot.is_valid_item(loot.definition("trial_weapon"))
		and not loot.is_valid_item({"id": "healing_potion", "stats": {}, "act": 1, "icon": "../../project"})
		and not loot.is_valid_item({"id": "trial_weapon", "stats": {"attack_bonus": 1}, "act": 1})
		and not loot.is_valid_item({"id": "trial_weapon", "stats": {"attack_bonus": 1, "damage_bonus": 2, "extra": 1}, "act": 1})
		and not loot.is_valid_item({"id": "trial_weapon", "stats": {"attack_bonus": 99, "damage_bonus": 2}, "act": 1})
		and [null, 0, 4, 1.0, "1"].all(func(act: Variant) -> bool:
			return not loot.is_valid_item({"id": "healing_potion", "stats": {}, "act": act}))
		and not loot.is_valid_item({"id": "healing_potion", "stats": {}}),
		"빈 값·여분 키·누락 수치·범위 밖 수치·잘못된 막은 is_valid_item에서 거부한다")
	_check(loot.is_valid_equipment({}, "weapon") and loot.is_valid_equipment({}, "armor")
		and not loot.is_valid_equipment({}, "potion"), "빈 슬롯 {}은 무기·방어구 칸에만 허용한다")
	_check(loot.is_valid_equipment(weapon, "weapon") and not loot.is_valid_equipment(weapon, "armor")
		and loot.is_valid_equipment(armor, "armor") and not loot.is_valid_equipment(armor, "weapon")
		and not loot.is_valid_equipment(potion, "weapon") and not loot.is_valid_equipment(potion, "armor")
		and not loot.is_valid_equipment(null, "weapon"),
		"장비 칸 검증은 종류 일치와 유효한 아이템만 허용한다")


func _test_floor_loot(loot: CombatLoot) -> void:
	var dice: CombatDice = CombatDice.new()
	dice.seed = 9
	var first: Dictionary = loot.roll_item(dice, 2)
	var second: Dictionary = loot.roll_item(dice, 3)
	_check(first.size() == 3 and first.has("id") and first.has("stats") and first.act == 2 and second.act == 3 and not first.has("name"),
		"roll_item은 얻은 막을 적은 {id, stats, act} 모양만 만든다")
	var floor_loot: CombatFloorLoot = CombatFloorLoot.new()
	floor_loot.drop(Vector2i(3, 4), first)
	floor_loot.drop(Vector2i(5, 6), second)
	_check(floor_loot.item_at(Vector2i(3, 4)) == first and floor_loot.item_at(Vector2i(5, 6)) == second
		and floor_loot.item_at(Vector2i(0, 0)).is_empty() and floor_loot.cells().size() == 2,
		"떨어진 아이템은 칸마다 하나씩 조회된다")
	_check(floor_loot.pick_up(Vector2i(0, 0)).is_empty() and floor_loot.picked.is_empty(),
		"아이템이 없는 칸은 줍지 않는다")
	_check(floor_loot.pick_up(Vector2i(3, 4)) == first and floor_loot.item_at(Vector2i(3, 4)).is_empty()
		and floor_loot.picked == [first] and floor_loot.cells() == [Vector2i(5, 6)],
		"줍으면 칸이 비고 주운 목록에 들어간다")
	var saved: Dictionary = floor_loot.save_state().duplicate(true)
	var restored: CombatFloorLoot = CombatFloorLoot.new()
	restored.load_state(saved)
	_check(restored.save_state() == saved and restored.item_at(Vector2i(5, 6)) == second and restored.picked == [first],
		"저장 왕복은 떨어진 아이템과 주운 아이템을 그대로 돌려준다")
	var size: Vector2i = Vector2i(10, 10)
	var valid: Callable = loot.is_valid_item
	_check(CombatFloorLoot.is_valid_state(saved, size, 4, valid), "정상 저장은 유효하다")
	var bad_cases: Array[Dictionary] = []
	bad_cases.append({"drops": [[Vector2i(10, 0), second]], "picked": []})
	bad_cases.append({"drops": [[Vector2i(1, 1), second], [Vector2i(1, 1), first]], "picked": []})
	bad_cases.append({"drops": [[Vector2i(1, 1), {"id": "fake", "stats": {}, "act": 1}]], "picked": []})
	bad_cases.append({"drops": [[Vector2i(1, 1), {"id": "healing_potion", "name": "가짜", "kind": "potion", "stats": {}, "act": 1}]], "picked": []})
	bad_cases.append({"drops": [], "picked": [{"id": "fake"}]})
	bad_cases.append({"drops": [[Vector2i(1, 1), second], [Vector2i(2, 1), second]], "picked": [first, first, first]})
	bad_cases.append({"drops": [[[1, 1], second]], "picked": []})
	bad_cases.append({"drops": [], "picked": [], "extra": 1})
	bad_cases.append({"drops": 3, "picked": []})
	for index: int in range(bad_cases.size()):
		_check(not CombatFloorLoot.is_valid_state(bad_cases[index], size, 4, valid), "고친 저장 거부 %d" % index)
	_check(not CombatFloorLoot.is_valid_state(null, size, 4, valid), "저장 칸이 없으면 거부")


## #575: 물약류는 다섯 종류이고(#1229) id로 구분한다.
func _test_potion_kinds() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var ids: Array[String] = loot.item_ids()
	var unique: Dictionary = {}
	for id: String in ids:
		unique[id] = true
	_check(ids.size() == unique.size(), "아이템 id는 서로 다르다")
	var oil: Dictionary = loot.potion_definition("oil_bottle")
	_check(oil.get("kind") == "potion" and oil.get("name") == "기름병" and oil.get("weight") == 1 and oil.get("stats") == {},
		"기름병 항목: 물약류, 비중1, 수치 없음")
	_check(loot.potion_definition("healing_potion").get("name") == "회복 물약" and loot.potion_definition("trial_weapon").is_empty()
		and loot.potion_definition("없는 물약").is_empty(), "물약 조회는 물약류 id만 돌려준다")
	# 장비 4(2+2)와 물약 8(4+1+1+1+1)을 반반으로 맞춘 64칸 표: 무기 1~16, 방어구 17~32, 회복 물약 33~48, 나머지 물약은 4칸씩이다.
	for row: Array in [[17, "trial_armor"], [32, "trial_armor"], [33, "healing_potion"], [48, "healing_potion"], [49, "mana_potion"],
			[53, "oil_bottle"], [57, "poison_fog_bottle"], [61, "water_bottle"], [64, "water_bottle"]]:
		_check(loot.roll_item(ScriptedDice.new([row[0]], [64]).then_seeded(), 1)["id"] == row[1], "표 번호 %d은 %s" % row)
	_check(loot.is_valid_item(loot.make_item("oil_bottle")) and not loot.is_valid_item(oil),
		"기름병 {id, stats}는 유효하고 카탈로그 정의 전체는 저장 아이템으로 거부한다")
	_check(loot.is_valid_potions([]) and loot.is_valid_potions(["healing_potion", "oil_bottle", "oil_bottle"])
		and not loot.is_valid_potions(["healing_potion", "healing_potion", "oil_bottle", "oil_bottle"])
		and not loot.is_valid_potions(["없는 물약"]) and not loot.is_valid_potions(["trial_weapon"])
		and not loot.is_valid_potions([1]) and not loot.is_valid_potions("oil_bottle") and not loot.is_valid_potions(null),
		"저장된 물약 칸은 3칸 이하의 물약류 id만 받는다")


## #575: 캐릭터당 물약류 3칸을 두 종류가 공유한다.
func _test_potion_slots() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var heal: Dictionary = loot.make_item("healing_potion")
	var oil: Dictionary = loot.make_item("oil_bottle")
	var a: CombatUnit = CombatUnit.new()
	var b: CombatUnit = CombatUnit.new()
	_check(loot.receive(a, heal) and loot.receive(a, heal) and loot.receive(a, oil)
		and a.potions == ["healing_potion", "healing_potion", "oil_bottle"], "회복 물약 2 + 기름병 1을 받는다")
	_check(not loot.can_receive(a, oil) and not loot.receive(a, heal) and a.potions.size() == 3, "두 종류가 3칸을 공유한다")
	_check(a.potion_count("healing_potion") == 2 and a.potion_count("oil_bottle") == 1, "종류별 칸 수")
	loot.bag.append(oil.duplicate(true))
	_check(not loot.receive_from_bag(a, 0) and loot.bag.size() == 1, "가방의 기름병도 한도를 지킨다")
	_check(loot.transfer_potion(a, b) and a.potions == ["healing_potion", "healing_potion"] and b.potions == ["oil_bottle"],
		"넘기기는 마지막 칸의 종류를 옮긴다")
	_check(loot.receive_from_bag(a, 0) and a.potions == ["healing_potion", "healing_potion", "oil_bottle"] and loot.bag.is_empty(),
		"가방의 물약은 한도 안에서 한 칸을 쓴다")
	b.potions.assign(["oil_bottle", "oil_bottle", "oil_bottle"])
	_check(not loot.transfer_potion(a, b) and a.potions.size() == 3 and b.potions.size() == 3, "가득 찬 대상에게 넘기면 양쪽을 보존한다")
	_check(not loot.transfer_potion(a, a) and not loot.transfer_potion(CombatUnit.new(), a), "자기에게나 빈 칸은 넘기지 않는다")
	# #577: 고른 칸을 넘기면 그 칸만 빠지고 남은 칸 순서를 유지한다.
	a.potions.assign(["healing_potion", "oil_bottle", "healing_potion"])
	b.potions.assign(["healing_potion"])
	_check(loot.transfer_potion(a, b, 1) and a.potions == ["healing_potion", "healing_potion"]
		and b.potions == ["healing_potion", "oil_bottle"], "고른 가운데 칸만 넘기고 남은 순서를 유지한다")
	_check(not loot.transfer_potion(a, b, 2) and not loot.transfer_potion(a, b, -2) and a.potions.size() == 2
		and b.potions.size() == 2, "범위 밖 칸은 거부하고 양쪽을 보존한다")
	b.potions.assign(["oil_bottle", "oil_bottle", "oil_bottle"])
	_check(not loot.transfer_potion(a, b, 0) and a.potions.size() == 2, "칸을 골라도 가득 찬 대상은 거부한다")
	_check(not loot.transfer_potion(a, a, 0), "자기에게는 칸을 골라도 넘기지 않는다")
	# 압축 목록: 회복 물약의 마지막 칸만 빠지고 순서가 유지된다.
	a.potions.assign(["healing_potion", "oil_bottle", "healing_potion"])
	_check(a.take_potion("healing_potion") and a.potions == ["healing_potion", "oil_bottle"], "같은 종류의 마지막 칸을 뺀다")
	_check(a.take_potion("oil_bottle") and a.potions == ["healing_potion"] and not a.take_potion("oil_bottle"), "없는 종류는 빼지 못한다")
	a.free()
	b.free()


func _test_roll_item(loot: CombatLoot) -> void:
	var dice: CombatDice = CombatDice.new()
	dice.seed = 321
	var same: CombatDice = CombatDice.new()
	same.seed = 321
	var rewards: Array[Dictionary] = loot.roll_rewards(0, same, 2)
	var item: Dictionary = loot.roll_item(dice, 2)
	_check(rewards.size() == 1 and rewards[0] == item and loot.is_valid_item(item) and same.state == dice.state,
		"roll_item은 roll_rewards 보장 드랍과 같은 굴림이고 유효한 아이템이다")


func _test_victory_pickups(loot: CombatLoot) -> void:
	var dice: CombatDice = CombatDice.new()
	dice.seed = 77
	var same: CombatDice = CombatDice.new()
	same.seed = 77
	var picked: Array[Dictionary] = [loot.roll_item(CombatDice.new(), 1), loot.roll_item(CombatDice.new(), 2)]
	var plain: CombatActProgress = CombatActProgress.new(9)
	plain.record_victory(loot, 1, same)
	var progress: CombatActProgress = CombatActProgress.new(9)
	progress.record_victory(loot, 1, dice, picked)
	_check(progress.rewards.size() == plain.rewards.size() + 2 and progress.rewards.slice(0, plain.rewards.size()) == plain.rewards
		and progress.rewards.slice(plain.rewards.size()) == picked and dice.state == same.state,
		"주운 아이템은 굴린 드랍 뒤에 붙고 박스와 무관한 굴림은 그대로다")
	progress.record_victory(loot, 1, dice, [picked[0]])
	_check(progress.rewards.size() == plain.rewards.size() + 2, "승리는 한 번만 기록한다")


func _test_spiderling_rewards() -> void:
	for mixed: bool in [false, true]:
		var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
		root.add_child(main)
		var battle: Node2D = main.get_node("Battle") as Node2D
		battle.set_process(false)
		battle.call("start_battle")
		var units: Array[CombatUnit] = battle.get("units")
		var actions: CombatActions = battle.get("actions") as CombatActions
		var progress: CombatActProgress = battle.get("progress") as CombatActProgress
		var base_loot: CombatLoot = battle.get("loot") as CombatLoot
		# 추가 추첨을 모두 성공시켜도 새끼는 보상 수를 늘리지 않아야 한다.
		var loot: CombatLoot = _loot_with(base_loot, {
			"extra_drop_chance": 1.0,
			"items": [base_loot.definition("healing_potion").merged({"weight": 1}, true)],
		})
		battle.set("loot", loot)
		if mixed:
			units[2].kind = CombatUnit.Kind.WARRIOR
			units[2].hit_points = units[2].get_max_hit_points()
		for index: int in range(2, units.size()):
			actions.incapacitate(units[index])
			actions.changed.emit()
			if index < units.size() - 1:
				_check(not actions.is_victory() and progress.rewards.is_empty(),
					"새끼 거미가 한 마리라도 남으면 승리·보상 없음")
		_check(actions.is_victory() and progress.rewards.size() == (2 if mixed else 1),
			"새끼만 처치하면 보장1개이고 혼합 전투는 풋내기1마리분만 추가 드랍")
		if not mixed:
			# 실제 1-1의 사물·풍경과 지형·유닛 패널 능력치 아이콘(#795). 정비 화면은 보상 흐름 검사에서 확인한다.
			_check_pixel_art(main, ["AnimatedSprite2D", "Sprite2D", "Button", "TextureRect"])
		main.queue_free()
		await process_frame


func _test_boss_reward_boundary() -> void:
	for stage: int in [2, 5, 8]:
		for extra: bool in [false, true]:
			var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
			root.add_child(main)
			var battle: Node2D = main.get_node("Battle") as Node2D
			battle.set_process(false)
			battle.call("start_battle")
			var progress: CombatActProgress = battle.get("progress") as CombatActProgress
			progress.stage_index = stage
			battle.call("_start_stage", true)
			battle.call("start_battle")
			var units: Array[CombatUnit] = battle.get("units")
			_check(units.size() == 3 and units[2].is_boss(), "각 막의 실제3스테이지는 보스1마리")
			if units.size() != 3 or not units[2].is_boss():
				main.queue_free()
				await process_frame
				continue
			var base_loot: CombatLoot = CombatLoot.new()
			_check(is_equal_approx(base_loot.extra_drop_chance(), 0.35),
				"각 보스의 실제 보상 연결도 제품 데이터의35% 사용")
			var loot: ScriptedLoot = ScriptedLoot.new({
				"bag_limit": base_loot.bag_limit(),
				"potion_limit": base_loot.potion_limit(),
				"extra_drop_chance": base_loot.extra_drop_chance(),
				"items": [base_loot.definition("healing_potion").merged({"weight": 1}, true)],
			})
			# 승리 연결이 만든 주사위만 교체한다. 추첨과 드랍 대상 수는 실제 코드를 실행한다.
			loot.scripted_dice = (ScriptedDice.new([1, 1], [1, 1], [0.349]) if extra
				else ScriptedDice.new([1], [1], [0.35]))
			battle.set("loot", loot)
			var actions: CombatActions = battle.get("actions") as CombatActions
			actions.incapacitate(units[2])
			actions.changed.emit()
			_check(actions.is_victory() and progress.rewards.size() == (2 if extra else 1),
				"%d막 보스 승리는 보장1개와0.349성공·0.35실패 경계를 적용" % progress.act_number())
			main.queue_free()
			await process_frame


func _test_bag_use() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var unit: CombatUnit = CombatUnit.new()
	var old: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	var next: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 5})
	var potion: Dictionary = loot.make_item("healing_potion")
	unit.armor = old
	unit.hit_points = 5
	loot.bag.append(next)
	for index: int in range(11):
		loot.bag.append(potion.duplicate(true))
	_check(loot.receive_from_bag(unit, 0) and unit.armor == next and unit.hit_points == 8
		and loot.bag.size() == 12 and loot.bag[0] == old,
		"가득 찬 가방 장비는 같은 칸에 이전 장비를 교환하고 잃은 HP 유지")
	unit.hit_points = 0
	_check(loot.receive_from_bag(unit, 0) and unit.hit_points == 0 and loot.bag.size() == 12,
		"가방 방어구 교체는 전투 불능 캐릭터를 부활시키지 않음")
	unit.potions.assign(["healing_potion", "healing_potion"])
	_check(loot.receive_from_bag(unit, 1) and unit.potions.size() == 3 and loot.bag.size() == 11,
		"가방 물약은 한 개를 분배하고 캐릭터 한도3 적용")
	var stored: Array[Dictionary] = loot.bag.duplicate(true)
	_check(not loot.receive_from_bag(unit, 1) and unit.potions.size() == 3 and loot.bag == stored,
		"물약 한도에서 가방 수령 실패는 양쪽 소유권 보존")
	_check(not loot.receive_from_bag(unit, -1) and not loot.receive_from_bag(unit, 11)
		and loot.bag == stored, "무효 가방 칸은 소유권을 바꾸지 않음")
	unit.free()


func _test_armor_unequip() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var unit: CombatUnit = CombatUnit.new()
	var armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 5})
	var weapon: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	_check(not loot.armor_unequip_blocker(unit).is_empty() and not loot.unequip_armor(unit)
		and loot.bag.is_empty(), "방어구가 없으면 해제하지 못함")
	unit.weapon = weapon
	unit.armor = armor
	unit.hit_points = 1
	_check(unit.get_max_hit_points() == 16 and loot.armor_unequip_blocker(unit).is_empty(),
		"방어구 해제 가능 상태")
	_check(loot.unequip_armor(unit) and unit.armor.is_empty() and loot.bag == [armor]
		and unit.hit_points == 1 and unit.get_max_hit_points() == 11 and unit.weapon == weapon,
		"HP 1/16에서 최대 HP+5 방어구 해제는 1/11, 가방 보관, 무기 유지")
	_check(loot.receive_from_bag(unit, 0) and unit.armor == armor and loot.bag.is_empty()
		and unit.hit_points == 1 and unit.get_max_hit_points() == 16, "다시 장착하면 1/16")
	unit.hit_points = 10
	for index: int in range(12):
		loot.bag.append(loot.make_item("healing_potion"))
	var stored: Array[Dictionary] = loot.bag.duplicate(true)
	_check("빈 칸" in loot.armor_unequip_blocker(unit) and not loot.unequip_armor(unit)
		and unit.armor == armor and unit.hit_points == 10 and unit.get_max_hit_points() == 16
		and loot.bag == stored, "가방이 가득 차면 해제하지 못하고 방어구·HP·가방 보존")
	loot.bag.remove_at(0)
	unit.hit_points = 0
	_check(loot.unequip_armor(unit) and unit.hit_points == 0 and loot.bag.size() == 12,
		"전투 불능 캐릭터 방어구 해제는 부활시키지 않음")
	unit.free()


func _test_bag_capacity() -> void:
	var loot: CombatLoot = CombatLoot.new()
	_check(loot.bag_limit() == 12, "공용 가방의 제품 데이터 한도12칸")
	var potion: Dictionary = loot.make_item("healing_potion")
	for index: int in range(12):
		loot.bag.append(potion.duplicate(true))
	var stored: Array[Dictionary] = loot.bag.duplicate(true)
	for kind: String in ["weapon", "armor"]:
		var unit: CombatUnit = CombatUnit.new()
		var item_id: String = loot.item_ids(kind)[0]
		var previous: Dictionary = loot.make_item(item_id, {"attack_bonus": 1} if kind == "weapon" else {"defense_bonus": 1})
		var next: Dictionary = loot.make_item(item_id, {"attack_bonus": 2} if kind == "weapon" else {"defense_bonus": 2})
		unit.weapon = previous if kind == "weapon" else {}
		unit.armor = previous if kind == "armor" else {}
		unit.hit_points = 5
		loot.bag.assign(stored)
		_check(not loot.receive(unit, next) and loot.bag == stored and unit.hit_points == 5
			and (unit.weapon if kind == "weapon" else unit.armor) == previous,
			"가방이 가득 차면 이전 장비 공간을 요구하고 교체 전체를 보존: " + kind)
		unit.free()
	loot.bag.assign(stored)
	var empty: CombatUnit = CombatUnit.new()
	_check(loot.receive(empty, loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1}))
		and loot.bag == stored, "빈 장착 칸은 가방이 가득 차도 수령 가능")
	_check(loot.receive(empty, potion) and empty.potions.size() == 1 and loot.bag == stored,
		"물약 캐릭터 분배는 가방이 가득 차도 가능")
	empty.free()


func _test_bag_replacement() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var unit: CombatUnit = CombatUnit.new()
	var first: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	var second: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 2})
	_check(loot.receive(unit, first) and loot.bag.is_empty(), "빈 장착 칸 수령은 가방 공간을 쓰지 않음")
	_check(loot.receive(unit, second) and unit.weapon == second, "새 보상 무기 장착")
	_check(loot.bag == [first], "교체한 이전 무기는 공용 가방에 보존")
	unit.free()


## 능력치 가감과 최대 이동은 음수 범위를 허용하고, 굴린 값이 범위 안인지 저장 검사도 같은 규칙을 쓴다 (#456).
func _test_modifier_items(loot: CombatLoot) -> void:
	var definition: Dictionary = {"id": "modifier_armor", "name": "가감 시험 갑옷", "kind": "armor", "icon": "armor", "weight": 1,
		"stats": {"agility_modifier": [[-2, -1], [-1, 0], [0, 1]], "max_movement": [[-1, -1], [-1, 0], [0, 0]]}}
	var mod_loot: CombatLoot = _loot_with(loot, {"items": [definition]})
	var rolled: Dictionary = mod_loot.make_item("modifier_armor", {"agility_modifier": -1, "max_movement": -1})
	_check(mod_loot.is_valid_item(rolled), "범위 안의 음수 가감은 유효한 아이템")
	rolled["stats"] = {"agility_modifier": -3, "max_movement": -1}
	_check(not mod_loot.is_valid_item(rolled), "범위 밖의 음수 가감은 무효")
	rolled["stats"] = {"agility_modifier": 2, "max_movement": -1}
	_check(not mod_loot.is_valid_item(rolled), "범위 밖의 양수 가감은 무효")
	_check(mod_loot.describe(rolled).contains("민첩 +2") and mod_loot.describe(rolled).contains("이동력 -1"),
		"설명은 수치에서 자동 생성: " + mod_loot.describe(rolled))


## 수치 가감 전체(공격·피해·방어·최대 HP 포함) 음수 범위 검증과 최대 HP 하한 1 보정(#786).
func _test_signed_stats_and_max_hp_floor(loot: CombatLoot) -> void:
	for stat: String in CombatLoot.STAT_NAMES:
		_check(stat in CombatLoot.SIGNED_STATS, "수치 가감은 음수 범위 허용: " + stat)
		_check(CombatLoot.is_valid_stat_bounds(stat, [-5, -1]), "음수 범위 검증 통과: " + stat)
		_check(not CombatLoot.is_valid_stat_bounds(stat, [1, -1]), "역전 범위는 거부: " + stat)
	_check(not CombatLoot.is_valid_stat_bounds("unsigned_stat", [-1, 0]), "미등록 비음수 수치는 음수 거부")
	var penalty_data: Dictionary = {
		"bag_limit": 12,
		"potion_limit": 3,
		"extra_drop_chance": 0.0,
		"items": [
			{
				"id": "penalty_weapon",
				"name": "페널티 무기",
				"kind": "weapon",
				"icon": "sword",
				"weight": 1,
				"stats": {
					"attack_bonus": [[-3, -1], [-2, -1], [-1, 0]],
					"damage_bonus": [[-4, -2], [-3, -1], [-2, 0]]
				}
			},
			{
				"id": "penalty_armor",
				"name": "페널티 방어구",
				"kind": "armor",
				"icon": "armor",
				"weight": 1,
				"stats": {
					"defense_bonus": [[-3, -1], [-2, -1], [-1, 0]],
					"max_hit_points": [[-20, -15], [-14, -10], [-9, -5]]
				}
			}
		]
	}
	var custom_loot: CombatLoot = CombatLoot.new(penalty_data)
	var rolled_weapon: Dictionary = custom_loot.make_item("penalty_weapon", {"attack_bonus": -2, "damage_bonus": -3})
	_check(custom_loot.is_valid_item(rolled_weapon), "음수 공격·피해 가산 무기는 유효")
	var rolled_armor: Dictionary = custom_loot.make_item("penalty_armor", {"defense_bonus": -2, "max_hit_points": -20})
	_check(custom_loot.is_valid_item(rolled_armor), "음수 방어·최대 HP 방어구는 유효")
	var invalid_armor: Dictionary = custom_loot.make_item("penalty_armor", {"defense_bonus": -2, "max_hit_points": -21})
	_check(not custom_loot.is_valid_item(invalid_armor), "범위 밖 음수 최대 HP 방어구는 무효")

	var unit: CombatUnit = CombatUnit.new()
	unit.hit_points = unit.get_max_hit_points()
	var cursed_armor: Dictionary = loot.make_item("trial_armor", {"max_hit_points": -20})
	loot.receive(unit, cursed_armor)
	_check(unit.get_max_hit_points() == 1 and unit.hit_points == 1,
		"음수 최대 HP 방어구 장착 시 계산된 최대 HP 하한 1 및 현재 HP 1 보정")
	unit.armor = {}
	_check(unit.get_max_hit_points() == 11 and unit.hit_points == 11,
		"만피에서 음수 최대 HP 방어구 해제 시 원래 최대·현재 HP 복구")
	unit.hit_points = 6
	loot.receive(unit, cursed_armor)
	_check(unit.get_max_hit_points() == 1 and unit.hit_points == 1,
		"피해 입은 상태에서 음수 최대 HP 방어구 장착 시 1/1로 보정")
	unit.armor = {}
	_check(unit.get_max_hit_points() == 11 and unit.hit_points == 6,
		"음수 최대 HP 방어구 해제 시 기존 잃은 HP 5 유지(무료 회복 방지)")
	unit.hit_points = 0
	loot.receive(unit, cursed_armor)
	_check(unit.get_max_hit_points() == 1 and unit.hit_points == 0,
		"전투 불능 상태에서 음수 최대 HP 방어구 장착 시 최대 HP 1, 부활하지 않음")
	unit.begin_stage(true)
	_check(unit.get_max_hit_points() == 1 and unit.hit_points == 1,
		"막 복구는 하한 1 보정된 최대 HP까지 회복")
	unit.armor = {}
	unit.weapon = loot.make_item("trial_weapon", {"damage_bonus": -9})
	var target: CombatUnit = CombatUnit.new()
	target.is_ally = false
	target.hit_points = target.get_max_hit_points()
	var actions: CombatActions = CombatActions.new()
	actions.grid.units = [unit, target]
	actions.dice = ScriptedDice.new([2, 2], [20, 20])
	actions.last_damage_rolls.clear()
	actions.resolution.deal_damage(unit, target, "attack", false)
	_check(actions.last_damage == 1 and target.hit_points == target.get_max_hit_points() - 1,
		"음수 피해 보정 무기 공격도 대상당 피해 하한 1 유지")
	actions.last_damage_rolls.clear()
	actions.resolution.deal_damage(unit, target, "sweep", false)
	_check(actions.last_damage == 1 and target.hit_points == target.get_max_hit_points() - 2,
		"음수 피해 보정 휩쓸기도 대상당 피해 하한 1 유지")
	target.free()
	unit.free()


func _test_armor_hit_points(loot: CombatLoot) -> void:
	var unit: CombatUnit = CombatUnit.new()
	unit.hit_points = 5
	var armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 5})
	loot.receive(unit, armor)
	_check(unit.hit_points == 10 and unit.get_max_hit_points() == 16,
		"방어구 최대 HP 증가 시 잃은 HP 6 유지")
	var weaker: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	loot.receive(unit, weaker)
	_check(unit.hit_points == 7 and unit.get_max_hit_points() == 13,
		"실제 수령 경로로 더 낮은 방어구 직접 교체 시 잃은 HP 유지")
	loot.receive(unit, armor)
	_check(unit.hit_points == 10 and unit.get_max_hit_points() == 16,
		"실제 수령 경로로 더 높은 방어구 직접 교체 시 잃은 HP 유지")
	unit.hit_points = 1
	loot.receive(unit, weaker)
	loot.receive(unit, armor)
	_check(unit.hit_points == 1 and unit.get_max_hit_points() == 16,
		"실제 방어구 직접 교체도 HP 하한에서 무료 회복 방지")
	unit.armor = {}
	_check(unit.hit_points == 1 and unit.get_max_hit_points() == 11,
		"방어구 해제는 현재 HP 최소1 유지")
	loot.receive(unit, armor)
	_check(unit.hit_points == 1 and unit.get_max_hit_points() == 16,
		"최소1 보정 전 잃은 HP를 기억해 재장착 회복 방지")
	unit.armor = {}
	unit.begin_stage(false)
	loot.receive(unit, armor)
	_check(unit.hit_points == 1, "같은 막 전투 전환도 HP 하한 손실 유지")
	unit.hit_points = 0
	unit.armor = {}
	loot.receive(unit, armor)
	_check(unit.hit_points == 0 and unit.get_max_hit_points() == 16,
		"전투 불능도 최대 HP 효과는 적용하지만 부활하지 않음")
	unit.begin_stage(true)
	_check(unit.hit_points == 16, "막 복구는 장비 포함 최대 HP까지 회복")
	unit.armor = {}
	loot.receive(unit, armor)
	_check(unit.hit_points == 16, "막 복구 뒤 과거 HP 하한 손실 제거")
	_check("최대 HP +5" in loot.describe(armor), "보상에 최대 HP 수치 표시")
	# 물약의 효과 문구는 스킬 설명의 실제 수치와 같다.
	var drinker: CombatUnit = CombatUnit.new()
	drinker.is_ally = true
	var catalog: CombatLoot = CombatLoot.new()
	var healing: String = catalog.describe(catalog.make_item("healing_potion"))
	_check(CombatSkillGuide.facts(drinker, "potion").any(func(fact: CombatSkillGuide.Fact) -> bool: return fact.icon == "hp" and fact.value == str(drinker.get_ability_sides(CombatUnit.Ability.HEALTH) + 2)),
		"회복 물약은 마시는 캐릭터의 회복량을 보인다")
	_check("건강 주사위의 면 수 + 2 (d6이면 8)" in healing, "회복 물약 효과: " + healing)
	# 조건과 예외는 한 줄 핵심에서 빠지고 F로 펼친다.
	for id: String in ["bracken_armor", "ninth_life", "oji_bow"]:
		var rare: Dictionary = catalog.make_item(id, {"barrage_cap": 3} if id == "oji_bow" else {})
		_check("\n" not in catalog.effect_description_of(rare) and not catalog.effect_detail_of(rare).is_empty() and "%d" not in catalog.effect_description_of(rare), "효과는 한 줄이고 예외가 따로 있음: " + id)
	_check("보스 제외" in catalog.effect_detail_of(catalog.make_item("bracken_armor")) and "낙사" in catalog.effect_detail_of(catalog.make_item("ninth_life")), "예외에 보스와 낙사가 남음")
	var oil: String = catalog.describe(catalog.make_item("oil_bottle"))
	_check("3×3칸" in oil and "%d턴" % CombatGrounds.TURNS in oil,
		"기름병 효과: " + oil)
	for potion: String in CombatActionRules.POTION_ITEM:
		_check(CombatActionRules.resource_of(potion) == CombatUnit.TurnResource.BONUS_ACTION, "물약은 보조 행동: " + potion)
	drinker.free()
	unit.free()


func _test_weapon_hit_points(loot: CombatLoot) -> void:
	var unit: CombatUnit = CombatUnit.new()
	unit.hit_points = 5
	var weapon: Dictionary = loot.make_item("trial_weapon", {"damage_bonus": 2, "max_hit_points": 5})
	loot.receive(unit, weapon)
	_check(unit.hit_points == 10 and unit.get_max_hit_points() == 16,
		"무기 최대 HP 증가 시 잃은 HP 6 유지")
	var weaker: Dictionary = loot.make_item("trial_weapon", {"damage_bonus": 1, "max_hit_points": 2})
	loot.receive(unit, weaker)
	_check(unit.hit_points == 7 and unit.get_max_hit_points() == 13,
		"더 낮은 최대 HP 무기로 교체 시 잃은 HP 유지")
	loot.receive(unit, weapon)
	_check(unit.hit_points == 10 and unit.get_max_hit_points() == 16,
		"더 높은 최대 HP 무기로 교체 시 잃은 HP 유지")
	unit.hit_points = 1
	loot.receive(unit, weaker)
	loot.receive(unit, weapon)
	_check(unit.hit_points == 1 and unit.get_max_hit_points() == 16,
		"무기 교체도 HP 하한에서 무료 회복 방지")
	unit.weapon = {}
	_check(unit.hit_points == 1 and unit.get_max_hit_points() == 11,
		"무기 해제는 현재 HP 최소1 유지")
	loot.receive(unit, weapon)
	_check(unit.hit_points == 1 and unit.get_max_hit_points() == 16,
		"최소1 보정 전 잃은 HP를 기억해 무기 재장착 회복 방지")
	unit.hit_points = 0
	unit.weapon = {}
	loot.receive(unit, weapon)
	_check(unit.hit_points == 0 and unit.get_max_hit_points() == 16,
		"전투 불능 상태에서 최대 HP 무기 장착도 부활시키지 않음")
	unit.free()


func _test_icons(loot: CombatLoot) -> void:
	var expected: Dictionary = {
		"trial_weapon": "sword", "shortbow": "bow", "wind_bow": "wind_bow",
		"oji_bow": "oji_bow", "wanderer_armor": "wanderer_armor", "trial_armor": "armor", "healing_potion": "potion", "oil_bottle": "oil_bottle",
		"mana_potion": "mana_potion", "poison_fog_bottle": "poison_fog_bottle", "water_bottle": "water_bottle",
		"nolbu_granary": "nolbu_granary", "honor_recovery": "honor_recovery", "bracken_armor": "bracken_armor", "ninth_life": "ninth_life",
		"groundwater_guide": "groundwater_guide", "obsidian_robe": "obsidian_robe",
	}
	for id: String in loot.item_ids():
		var item: Dictionary = loot.make_item(id)
		var texture: Texture2D = load(loot.icon_path(item)) as Texture2D
		_check(texture != null and texture.get_size() == Vector2(48, 48)
			and loot.icon_path(item).get_file() == expected[id] + ".png",
			"#362 실제 아이템 데이터의 48px 아이콘: " + id)
		_check(loot.icon_path(item, "warrior") == loot.icon_path(item),
			"전사는 공용 아이콘: " + id)
		var archer_path: String = loot.icon_path(item, "archer")
		var expected_archer: String = expected[id] + ".png"
		_check(archer_path.get_file() == expected_archer
			and load(archer_path) is Texture2D, "궁수 경로도 각 아이템 정의의 공용 아이콘을 반환: " + id)
	# #577: 물약 칸의 작은 아이콘은 종류마다 32px 원본이다.
	var pips: Dictionary = {"healing_potion": "potion_pip.png", "oil_bottle": "oil_bottle_pip.png", "mana_potion": "mana_potion_pip.png",
		"poison_fog_bottle": "poison_fog_bottle_pip.png", "water_bottle": "water_bottle_pip.png"}
	for id: String in pips:
		var pip_texture: Texture2D = load(loot.pip_icon_path(id)) as Texture2D
		_check(pip_texture != null and pip_texture.get_size() == Vector2(32, 32) and loot.pip_icon_path(id).get_file() == pips[id],
			"#577 물약 칸 작은 아이콘: " + id)
	_check(loot.pip_icon_path("trial_weapon").is_empty() and loot.pip_icon_path("없는 물약").is_empty(),
		"물약류가 아니거나 모르는 id는 작은 아이콘 경로가 비었다")
	var dice: CombatDice = CombatDice.new()
	dice.seed = 224
	var rolled: Array[Dictionary] = loot.roll_rewards(4, dice, 1)
	for item: Dictionary in rolled:
		_check(loot.icon_path(item, "warrior") == CombatLoot.ICON_PATH % expected[item["id"]],
			"추첨한 아이템도 아이콘을 유지")
	_check(loot.icon_path({}).is_empty() and loot.icon_path({"id": "unknown", "stats": {}}).is_empty(),
		"빈 아이템이나 모르는 id는 빈 경로")


func _test_items(dice: CombatDice) -> void:
	var loot: CombatLoot = CombatLoot.new({
		"bag_limit": 12,
		"potion_limit": 3,
		"extra_drop_chance": 0.35,
		"items": [
			{"id": "test_weapon", "kind": "weapon", "name": "검사 무기", "icon": "sword", "weight": 1,
				"stats": {"attack_bonus": [[0, 2], [0, 2], [0, 2]],
					"damage_bonus": [[1, 3], [1, 3], [1, 3]]}},
			{"id": "test_armor", "kind": "armor", "name": "검사 방어구", "icon": "armor", "weight": 1,
				"stats": {"defense_bonus": [[1, 3], [1, 3], [1, 3]]}},
			{"id": "healing_potion", "kind": "potion", "name": "검사 물약", "icon": "potion", "weight": 1, "stats": {}}
		],
	})
	var seen: Dictionary = {}
	var in_bounds: bool = true
	for sample: int in range(100):
		var drops: Array[Dictionary] = loot.roll_rewards(2, dice, 1)
		in_bounds = in_bounds and drops.size() >= 1 and drops.size() <= 3
		for item: Dictionary in drops:
			seen[loot.kind_of(item)] = true
			for stat: String in item["stats"]:
				var value: int = int(item["stats"][stat])
				in_bounds = in_bounds and value >= (0 if stat == "attack_bonus" else 1)
				in_bounds = in_bounds and value <= (2 if stat == "attack_bonus" else 3)
	_check(in_bounds and seen.size() == 3, "고정seed에서 세 종류·보장 수량·임시 수치 범위")
	var changed_loot: CombatLoot = CombatLoot.new({
		"bag_limit": 12,
		"potion_limit": 3,
		"extra_drop_chance": 0.35,
		"items": [{"id": "data_weapon", "kind": "weapon", "name": "데이터 무기", "icon": "sword", "weight": 1,
			"stats": {"attack_bonus": [[9, 9], [9, 9], [9, 9]]}}],
	})
	var changed: Array[Dictionary] = changed_loot.roll_rewards(0, dice, 1)
	_check(changed.size() == 1 and changed_loot.name_of(changed[0]) == "데이터 무기"
		and changed[0]["stats"]["attack_bonus"] == 9, "종류·이름·수치 범위를 데이터 변경으로 적용")
	var warrior: CombatUnit = CombatUnit.new()
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	archer.hit_points = 0
	var weapon: Dictionary = loot.make_item("test_weapon", {"attack_bonus": 2, "damage_bonus": 3})
	var armor: Dictionary = loot.make_item("test_armor", {"defense_bonus": 3})
	_check(loot.receive(warrior, weapon) and loot.receive(warrior, armor), "무기·방어구 각1칸 수령")
	_check(warrior.get_attack_bonus() == 2 and warrior.get_damage_bonus() == 3
		and warrior.get_defense_bonus() == 3, "장비가 기본 전투 수치를 올림")
	weapon["stats"]["attack_bonus"] = 1
	_check(warrior.get_attack_bonus() == 2, "받은 장비 수치는 보상 원본 변경과 독립")
	loot.receive(warrior, weapon)
	_check(warrior.get_attack_bonus() == 1 and warrior.weapon["stats"]["attack_bonus"] == 1,
		"장비 교체는 이전 장비를 대체하고 합산하지 않음")
	_check(loot.receive(archer, armor) and archer.hit_points == 0
		and archer.get_defense_bonus() == 3, "전투 불능 캐릭터도 장비를 받고 전투 불능 유지")
	var potion: Dictionary = loot.make_item("healing_potion")
	for index: int in range(3):
		_check(loot.receive(archer, potion), "전투 불능 캐릭터도 물약 수령")
	_check(not loot.receive(archer, potion) and archer.potions.size() == 3, "물약3개 한도")
	_check(loot.transfer_potion(archer, warrior) and archer.potions.size() == 2
		and warrior.potions.size() == 1, "전투 불능 캐릭터의 물약을 다른 캐릭터에게 양도")
	warrior.potions.assign(["healing_potion", "healing_potion", "healing_potion"])
	_check(not loot.transfer_potion(archer, warrior) and archer.potions.size() == 2,
		"물약 한도에 걸린 양도는 양쪽 개수를 보존")
	var expanded_loot: CombatLoot = _loot_with(loot, {"potion_limit": 4})
	_check(expanded_loot.transfer_potion(archer, warrior) and warrior.potions.size() == 4, "데이터 물약 한도 적용")
	warrior.begin_stage(true)
	archer.begin_stage(true)
	_check(warrior.weapon["stats"]["attack_bonus"] == 1 and archer.get_defense_bonus() == 3
		and warrior.potions.size() == 4 and archer.hit_points == 9, "막 복구는 장비·남은 물약 유지")
	warrior.free()
	archer.free()


func _test_act_values(loot: CombatLoot, dice: CombatDice) -> void:
	var weights: Dictionary = {}
	for id: String in loot.item_ids():
		var definition: Dictionary = loot.definition(id)
		weights[id] = int(definition["weight"])
	_check(weights == {
			"trial_weapon": 2, "shortbow": 2, "wind_bow": 1,
			"oji_bow": 1, "wanderer_armor": 1, "trial_armor": 2, "healing_potion": 4, "mana_potion": 1, "oil_bottle": 1,
			"poison_fog_bottle": 1, "water_bottle": 1,
			"nolbu_granary": 1, "honor_recovery": 1, "bracken_armor": 1, "ninth_life": 1,
			"groundwater_guide": 1, "obsidian_robe": 1,
		}
		and is_equal_approx(loot.extra_drop_chance(), 0.35),
		"실제 데이터 비중과 몬스터당35%")
	var full_loot: CombatLoot = _loot_with(loot, {"extra_drop_chance": 1.0})
	for act: int in range(1, 4):
		var combinations: Dictionary = {"weapon": {}, "armor": {}}
		var valid: bool = true
		var seen: Dictionary = {}
		for sample: int in range(200):
			var drops: Array[Dictionary] = full_loot.roll_rewards(2, dice, act)
			valid = valid and drops.size() == 3
			for item: Dictionary in drops:
				var kind: String = full_loot.kind_of(item)
				var definition: Dictionary = full_loot.definition(str(item["id"]))
				var expected_stats: Dictionary = definition["stats"]
				var expected_choices: Dictionary = definition.get("choice_stats", {})
				seen[kind] = true
				var persisted_stats: int = 1 if item["id"] == "ninth_life" else 0
				valid = valid and full_loot.is_valid_item(item) and (item["stats"].size()
					== expected_stats.size() + expected_choices.size() + persisted_stats)
				for stat: String in expected_stats:
					var bounds: Array = expected_stats[stat][act - 1]
					valid = valid and int(item["stats"][stat]) >= int(bounds[0]) \
						and int(item["stats"][stat]) <= int(bounds[1])
				for stat: String in expected_choices:
					var choices: Array = expected_choices[stat][act - 1].map(func(v: Variant) -> int: return int(v))
					valid = valid and int(item["stats"][stat]) in choices
				if kind != "potion":
					combinations[kind][str(item["stats"].values())] = true
		_check(valid and seen.size() == 3, "%d막 실제 데이터의 보장·추가 수치 범위" % act)
		_check(combinations["weapon"].size() > 3 and combinations["armor"].size() > 3,
			"%d막 두 수치를 독립 추첨" % act)


func _test_bag_scene_use() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var loot: CombatLoot = battle.loot
	var party: Array[CombatUnit] = battle.party
	var old: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	var next: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 5})
	party[0].armor = old
	party[0].hit_points = 5
	party[1].potions.assign(["healing_potion", "healing_potion"])
	battle.actions.incapacitate(party[1])
	loot.bag.append(next)
	for index: int in range(11):
		loot.bag.append(loot.make_item("healing_potion"))
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	battle.progress.rewards.clear()
	await _click(battle.hud.result_button)
	var preparation: CombatPreparation = battle.preparation
	var equip: Button = await _pick(preparation, "BagItem0", "Ally0")
	_check(equip != null, "정비 화면의 공용 가방 칸을 고르면 상세 패널에 장착 버튼")
	if equip != null:
		await _click(equip)
		_check(party[0].armor == next and party[0].hit_points == 8
			and loot.bag.size() == 12 and loot.bag[0] == old,
			"실제 가방 장착 버튼은 같은 칸 교환과 잃은 HP 유지")
		await _click(await _pick(preparation, "BagItem1", "Ally1"))
		_check(party[1].potions.size() == 3 and party[1].hit_points == 0 and loot.bag.size() == 11,
			"실제 가방 물약 버튼은 한도·전투 불능을 유지하며 한 개 분배")
		_check((await _pick(preparation, "BagItem1", "Ally1")).disabled,
			"한도에 도달하면 남은 가방 물약 분배 버튼 잠금")
	main.queue_free()
	await process_frame


## #575: 정비 화면에서 기름병이 회복 물약과 같은 3칸을 공유하고 받기·가방·넘기기가 두 종류에서 동작한다.
func _test_oil_bottle_scene() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var loot: CombatLoot = battle.loot
	var party: Array[CombatUnit] = battle.party
	var oil: Dictionary = loot.make_item("oil_bottle")
	party[1].potions.assign(["healing_potion", "healing_potion"])
	loot.bag.append(oil.duplicate(true))
	loot.bag.append(oil.duplicate(true))
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	battle.progress.rewards.clear()
	battle.progress.rewards.append(oil.duplicate(true))
	await _click(battle.hud.result_button)
	var preparation: CombatPreparation = battle.preparation
	var cell: Button = preparation.find_child("Item0", true, false) as Button
	_check(cell != null and cell.icon != null and cell.icon.resource_path.get_file() == "oil_bottle.png", "보상 칸에 기름병 아이콘")
	await _click(await _pick(preparation, "Item0", "Ally1"))
	_check(party[1].potions == ["healing_potion", "healing_potion", "oil_bottle"], "보상 기름병을 회복 물약 2개와 같은 3칸에 받는다")
	preparation.show_ally(1)
	await process_frame
	var slot_icons: Array[String] = []
	for slot: int in range(3):
		var slot_button: Button = preparation.find_child("PotionSlot1_%d" % slot, true, false) as Button
		_check(slot_button.size == Vector2(20, 20) and slot_button.icon.get_size() == Vector2(32, 32)
			and slot_button.get_theme_constant("icon_max_width") == 16, "#362 물약 칸 입력 20×20, 그림은 0.5배인 32px 원본")
		slot_icons.append(slot_button.icon.resource_path.get_file() + "|" + slot_button.tooltip_text)
	var healing: String = battle.actions.loot.describe({"id": "healing_potion"})
	_check("회복" in healing.get_slice("\n", 1) and slot_icons == ["potion_pip.png|" + healing, "potion_pip.png|" + healing,
		"oil_bottle_pip.png|" + battle.actions.loot.describe({"id": "oil_bottle"})],
		"물약 칸마다 종류 아이콘과 이름·효과를 보인다: " + str(slot_icons))
	var bag_button: Button = await _pick(preparation, "BagItem0", "Ally1")
	_check(bag_button != null and bag_button.disabled and _detail_shows(preparation, "기름병"), "가방의 기름병도 한도 3칸에서 잠기고 종류 이름을 보인다")
	_check(preparation.find_child("Transfer1To0", true, false) == null, "카드의 물약 1개 → 버튼은 없다")
	var transfer: Button = await _pick(preparation, "PotionSlot1_2", "TransferSlot1_2To0")
	_check(transfer != null and preparation.detail.find_children("*", "Label", true, false).any(func(label: Node) -> bool: return "기름병" in (label as Label).text) and "전사에게 건네기" in transfer.text,
		"고른 칸의 상세에 종류와 건네기 버튼: " + (transfer.text if transfer else "-"))
	await _click(transfer)
	_check(party[1].potions == ["healing_potion", "healing_potion"] and party[0].potions == ["oil_bottle"], "넘기기는 고른 칸의 기름병을 옮긴다")
	await _click(await _pick(preparation, "BagItem0", "Ally1"))
	_check(party[1].potions == ["healing_potion", "healing_potion", "oil_bottle"] and loot.bag.size() == 1, "가방의 기름병을 받는다")
	main.queue_free()
	await process_frame


func _test_armor_unequip_scene() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var loot: CombatLoot = battle.loot
	var party: Array[CombatUnit] = battle.party
	var warrior_armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 5})
	var archer_armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 2})
	party[0].armor = warrior_armor
	party[0].hit_points = 7
	party[1].armor = archer_armor
	# 꺼진 주기(궁수 물약 한도)·넘기기(전사 물약 없음)의 포커스 설명 검사에 쓴다(#274).
	party[0].potions.assign([])
	party[1].potions.assign(["healing_potion", "healing_potion", "healing_potion"])
	var archer_hit_points: int = party[1].hit_points
	for index: int in range(11):
		loot.bag.append(loot.make_item("healing_potion"))
	# 1막 마지막 스테이지 승리로 다음 막 전환까지 확인한다.
	battle.progress.stage_index = 2
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	battle.progress.rewards.clear()
	await _click(battle.hud.result_button)
	await _click(battle.preparation.continue_button)
	await _click(battle.hub_screen.leave_button)
	var preparation: CombatPreparation = battle.preparation
	var weapon_cell: Button = preparation.find_child("Weapon0", true, false) as Button
	weapon_cell.grab_focus()
	await _action("ui_accept")
	_check(weapon_cell.button_pressed and preparation.detail.find_children("*", "Button", true, false).is_empty(),
		"빈 무기 칸을 Enter로 고르면 버튼 없음")
	var detail_icon: TextureRect = preparation.detail.find_child("DetailIcon", true, false) as TextureRect
	_check(weapon_cell.size == Vector2(36, 36), "#362 장비 칸 입력 36×36 유지")
	var pip: Button = preparation.find_child("PotionSlot0_0", true, false) as Button
	_check(pip.size == Vector2(20, 20) and pip.get_theme_constant("icon_max_width") == 16 and pip.icon != null
		and pip.icon == CombatPreparation.EMPTY_BOTTLE and not pip.has_theme_color_override("icon_normal_color") and pip.tooltip_text == "빈 물약 칸",
		"#577 물약 칸 입력 20×20, 그림 16(빈 칸은 물약 색이 없는 빈 병과 설명)")
	preparation.show_ally(1)
	var filled: Button = preparation.find_child("PotionSlot1_0", true, false) as Button
	_check(filled.icon != CombatPreparation.EMPTY_BOTTLE and not filled.has_theme_color_override("icon_normal_color"), "찬 칸은 그 물약의 그림")
	preparation.show_ally(0)
	weapon_cell = preparation.find_child("Weapon0", true, false) as Button
	weapon_cell.grab_focus()
	await _action("ui_accept")
	detail_icon = preparation.detail.find_child("DetailIcon", true, false) as TextureRect
	# 고른 채 마우스를 올려도 빈 장비 칸의 흐린 그림이 제 색으로 돌아오지 않는다.
	for icon_color: String in ItemCell.ICON_COLORS:
		_check(weapon_cell.get_theme_color(icon_color) == CombatPreparation.EMPTY_ICON_TINT, "빈 장비 칸은 어느 상태에서도 흐림: " + icon_color)
	_check(weapon_cell.get_theme_constant("icon_max_width") == 24 and detail_icon != null
		and detail_icon.size == Vector2(24, 24), "#362 장비 칸과 선택 상세의 그림 24 논리px")
	await _action("ui_right")
	_check((preparation.find_child("Armor0", true, false) as Control).has_focus(), "방향키로 이웃 칸 이동")
	await _check_preparation_focus(preparation, "Armor0")
	await _check_preparation_focus(preparation, "BagItem0")
	var unequip: Button = await _pick(preparation, "Armor0", "UnequipArmor0")
	_check(unequip != null and not unequip.disabled and unequip.tooltip_text.is_empty(),
		"정비 화면의 장착 방어구 해제 버튼")
	if unequip != null:
		await _click(unequip)
		# 방어구를 벗어 최대 HP가 16에서 11이 된다. 잃은 HP 9는 그대로다.
		_check(party[0].armor.is_empty() and party[0].hit_points == 2
			and party[0].get_max_hit_points() == 11 and loot.bag.size() == 12
			and loot.bag.back() == warrior_armor and preparation.continue_button.has_focus(),
			"실제 해제 버튼은 잃은 HP를 유지하고 방어구를 가방 빈 칸에 보관")
		unequip = await _pick(preparation, "Armor0", "UnequipArmor0")
		_check(unequip == null and preparation.detail.find_children("*", "Button", true, false).is_empty(),
			"방어구가 없으면 해제 버튼도 없음")
		party[0].weapon = loot.make_item("honor_recovery")
		preparation.refresh()
		var fixed: Button = await _pick(preparation, "Weapon0", "UnequipWeapon0")
		_check(fixed != null and fixed.disabled and fixed.tooltip_text == "무기는 해제 불가", "낀 무기의 해제 버튼은 꺼져 있고 까닭은 호버 설명에 표시")
		await _check_preparation_focus(preparation, "Weapon0")
		# 비활성 버튼만 있는 상세 패널도 방향키로 오간다.
		await _check_preparation_focus(preparation, "Armor1")
		var blocked: Button = await _pick(preparation, "Armor1", "UnequipArmor1")
		_check(blocked != null and blocked.disabled and "빈 칸" in blocked.tooltip_text,
			"가방이 가득 차면 해제 버튼 비활성과 호버 설명에 이유 표시")
		if blocked != null:
			await _click(blocked)
		# 비활성 버튼은 pressed를 내지 않으므로 화면 처리기의 거절도 직접 확인한다.
		preparation.unequip_armor(1)
		_check(party[1].armor == archer_armor and party[1].hit_points == archer_hit_points
			and loot.bag.size() == 12, "가득 찬 가방에서 해제 입력은 방어구·HP·가방 보존")
		await _check_preparation_focus_tooltips(preparation)
		party[0].potions = ["healing_potion", "oil_bottle"]
		party[1].potions = ["healing_potion"]
		# 공용 가방에 물약이 남아 있고 캐릭터 물약 칸에 빈 자리가 있으면 미배정 물약 개수가 0보다 크다(#824).
		var potion_item: Dictionary = loot.make_item("healing_potion")
		var saved_bag_head: Dictionary = loot.bag[0]
		loot.bag[0] = potion_item
		_check(preparation.state.unassigned_bag_potion_count() >= 1,
			"빈 물약 칸이 있을 때 공용 가방의 물약 개수를 감지")
		var full_potions: Array[String] = ["healing_potion", "healing_potion", "healing_potion"]
		party[0].potions = full_potions.duplicate()
		party[1].potions = full_potions.duplicate()
		_check(preparation.state.unassigned_bag_potion_count() == 0,
			"모든 캐릭터 물약 칸이 가득 차면 미배정 물약 안내 대상이 아님")
		loot.bag[0] = saved_bag_head
		party[0].potions = ["healing_potion", "oil_bottle"]
		party[1].potions = ["healing_potion"]
		await _click(preparation.continue_button)
		preparation.discard_dialog.confirmed.emit()
		await process_frame
		_check(not preparation.visible and battle.progress.act_number() == 2
			and battle.progress.stage_in_act() == 1 and party[0].armor.is_empty()
			and party[0].hit_points == 11 and party[1].armor == archer_armor
			and party[0].potions == ["healing_potion", "oil_bottle"]
			and party[1].potions == ["healing_potion"]
			and loot.bag.size() == 12 and loot.bag.back() == warrior_armor,
			"막 전환은 해제한 장비·가방·캐릭터 물약 상태 유지")
	main.queue_free()
	await process_frame


func _test_finish_preference() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var preparation: CombatPreparation = battle.preparation
	var loot: CombatLoot = _loot_with(battle.loot, {"extra_drop_chance": 0.0})
	battle.set("loot", loot)
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	await _click(battle.hud.result_button)
	await _click(preparation.continue_button)
	var skip: CheckBox = preparation.discard_dialog.find_child("SkipConfirmation", true, false) as CheckBox
	_check(skip != null, "정비 종료 확인의 다시 띄우지 않음 체크박스")
	if skip != null:
		_check(preparation.discard_dialog.size.y <= root.get_visible_rect().size.y,
			"정비 확인 창과 확인 버튼은 기준 화면 높이 안에 표시")
		var shared: Theme = load("res://scenes/ui_theme.tres")
		_check(preparation.discard_dialog.get_theme_stylebox("embedded_border") == shared.get_stylebox("embedded_border", "Window")
			and preparation.discard_dialog.get_cancel_button().get_theme_stylebox("focus") == shared.get_stylebox("focus", "Button")
			and skip.get_theme_stylebox("normal") == shared.get_stylebox("normal", "CheckBox")
			and skip.get_theme_icon("unchecked") == shared.get_icon("unchecked", "CheckBox")
			and skip.get_theme_icon("unchecked").get_width() > 0,
			"정비 확인 창은 공용 테마의 틀·버튼·체크박스 모양")
		var shade: ColorRect = preparation.get_node("DiscardShade") as ColorRect
		_check(shade.visible and shade.get_global_rect() == root.get_visible_rect()
			and preparation.discard_dialog.get_ok_button().get_theme_stylebox("normal") == UiFrames.box("button", 6, 2),
			"정비 확인 창 뒤는 화면 전체가 어둡고, 마치기는 보통 버튼")
		_check(not skip.button_pressed and skip.text == "더 이상 이 메시지를 띄우지 않음",
			"종료 확인 생략은 기본 해제")
		for choice: String in ["cancel", "close", "escape"]:
			skip.button_pressed = true
			match choice:
				"cancel":
					preparation.discard_dialog.get_cancel_button().pressed.emit()
				"close":
					preparation.discard_dialog.notification(Window.NOTIFICATION_WM_CLOSE_REQUEST)
				"escape":
					var key: InputEventKey = InputEventKey.new()
					key.keycode = KEY_ESCAPE
					key.physical_keycode = KEY_ESCAPE
					key.pressed = true
					Input.parse_input_event(key)
					await process_frame
					key.pressed = false
					Input.parse_input_event(key)
			await process_frame
			_check(not preparation.discard_dialog.visible and not shade.visible and preparation.visible
				and battle.progress.stage_index == 0 and loot.bag.is_empty(),
				"생략 체크 후 취소는 보상·스테이지 보존: " + choice)
			await _click(preparation.continue_button)
			_check(preparation.discard_dialog.visible and not skip.button_pressed,
				"취소한 생략 설정은 적용하지 않음: " + choice)
		for index: int in range(12):
			loot.bag.append(loot.make_item("healing_potion"))
		skip.button_pressed = true
		preparation.discard_dialog.get_ok_button().grab_focus()
		await _enter_dialog(preparation.discard_dialog)
		_check(preparation.visible and battle.progress.stage_index == 0 and loot.bag.size() == 12,
			"생략 체크는 가방 용량 검사를 우회하지 않음")
		loot.bag.remove_at(0)
		await _click(preparation.continue_button)
		_check(preparation.discard_dialog.visible and not skip.button_pressed,
			"용량 부족으로 실패한 종료는 생략 설정을 저장하지 않음")
		skip.button_pressed = true
		preparation.discard_dialog.get_ok_button().grab_focus()
		await _enter_dialog(preparation.discard_dialog)
		_check(not preparation.visible and battle.progress.stage_index == 1 and loot.bag.size() == 12,
			"성공한 명시적 확인에서만 생략 설정 적용")
		battle.call("start_battle")
		for unit: CombatUnit in battle.units:
			if not unit.is_ally:
				battle.actions.incapacitate(unit)
		battle.actions.changed.emit()
		await _click(battle.hud.result_button)
		await _click(preparation.continue_button)
		_check(preparation.visible and not preparation.discard_dialog.visible
			and battle.progress.stage_index == 1 and loot.bag.size() == 12
			and battle.progress.rewards.size() == 1 and preparation.bag_notice.visible,
			"확인 생략 중에도 가득 찬 가방은 정비 종료 차단")
		await _click(await _pick(preparation, "BagItem0", "DiscardItem"))
		_check(preparation.discard_dialog.visible and not skip.visible
			and preparation.discard_dialog.get_cancel_button().has_focus()
			and preparation.discard_dialog.get_ok_button().get_theme_stylebox("normal") == UiFrames.box("button_danger", 6, 2),
			"종료 확인 생략은 아이템 폐기 확인을 생략하지 않음")
		preparation.discard_dialog.get_ok_button().grab_focus()
		await _enter_dialog(preparation.discard_dialog)
		var enable: Button = preparation.find_child("EnableConfirmation", true, false) as Button
		_check(enable != null and not enable.disabled and enable.text == "정비를 마칠 때 다시 묻기",
			"현재 실행의 확인 생략을 복원하는 정비 버튼")
		await _click(preparation.continue_button)
		_check(not preparation.visible and battle.progress.stage_index == 2
			and loot.bag.size() == 12, "설정한 다음 정비는 확인 없이 전부 보관하고 한 번 진행")
		battle.call("start_battle")
		for unit: CombatUnit in battle.units:
			if not unit.is_ally:
				battle.actions.incapacitate(unit)
		battle.actions.changed.emit()
		await _click(battle.hud.result_button)
		enable = preparation.find_child("EnableConfirmation", true, false) as Button
		if enable != null:
			await _click(enable)
			await _click(preparation.continue_button)
			_check(preparation.discard_dialog.visible and not skip.button_pressed,
				"다시 켜기 뒤 정비 종료 확인 복원")
			loot.bag.remove_at(0)
			skip.button_pressed = true
			preparation.discard_dialog.get_ok_button().grab_focus()
			await _enter_dialog(preparation.discard_dialog)
			_check(not preparation.visible and battle.hub_screen != null, "막의 마지막 정비를 마치면 거점")
			await _click(battle.hub_screen.leave_button)
			await _click(preparation.continue_button)
			_check(not preparation.visible and battle.progress.stage_index == 3,
				"확인을 다시 생략한 실행을 끝내고 새 실행 기본값 검사")
	main.queue_free()
	await process_frame
	main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	battle = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	_check(battle.loot.bag.is_empty(), "새 실행은 공용 가방이 비어 있음")
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	await _click(battle.hud.result_button)
	preparation = battle.preparation
	await _click(preparation.continue_button)
	_check(preparation.discard_dialog.visible, "새 실행은 종료 확인을 기본 표시")
	main.queue_free()
	await process_frame


func _test_full_bag_finish() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	var loot: CombatLoot = battle.loot
	var progress: CombatActProgress = battle.progress
	var first_item: Dictionary = loot.make_item("oil_bottle")
	var second_item: Dictionary = loot.make_item("healing_potion")
	var reward_item: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	loot.bag.append(first_item)
	for index: int in range(11):
		loot.bag.append(second_item.duplicate(true))
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	progress.rewards.assign([reward_item.duplicate(true)])
	await _click(battle.hud.result_button)
	var preparation: CombatPreparation = battle.preparation
	await _click(preparation.continue_button)
	_check(preparation.discard_dialog.visible, "가방이 가득 찬 종료 확인 창 표시")
	preparation.discard_dialog.get_ok_button().grab_focus()
	var confirm: InputEventKey = InputEventKey.new()
	confirm.keycode = KEY_ENTER
	confirm.physical_keycode = KEY_ENTER
	confirm.pressed = true
	preparation.discard_dialog.push_input(confirm)
	await process_frame
	confirm.pressed = false
	preparation.discard_dialog.push_input(confirm)
	await process_frame
	_check(preparation.visible and progress.stage_index == 0
		and progress.rewards == [reward_item] and loot.bag.size() == 12,
		"가방이 가득 차면 정비 종료 확인 후에도 보상을 남기고 부분 보관하지 않음")
	var notice: Label = preparation.find_child("BagNotice", true, false) as Label
	_check(notice != null and notice.visible and "1칸" in notice.text and "부족" in notice.text,
		"정비에 남겨 가방 부족 칸 수를 표시")
	var discard: Button = await _pick(preparation, "BagItem0", "DiscardItem")
	_check(discard != null, "가방 아이템별 폐기 버튼")
	if discard != null:
		await _click(discard)
		_check(preparation.discard_dialog.visible and preparation.discard_dialog.get_cancel_button().has_focus()
			and "기름병" in preparation.discard_dialog.dialog_text,
			"선택한 가방 아이템의 폐기 확인은 돌아가기를 기본 선택")
		await _enter_dialog(preparation.discard_dialog)
		_check(loot.bag.size() == 12 and progress.rewards.size() == 1
			and not preparation.discard_dialog.visible, "폐기 확인 기본 Enter는 취소하고 아이템 보존")
		await _click(await _pick(preparation, "BagItem0", "DiscardItem"))
		preparation.discard_dialog.get_ok_button().grab_focus()
		await _enter_dialog(preparation.discard_dialog)
		preparation.discard_dialog.confirmed.emit()
		_check(loot.bag.size() == 11 and loot.bag[0] == second_item
			and progress.stage_index == 0 and preparation.visible,
			"명시적 폐기는 선택한 한 개만 제거하고 중복 확인은 정비를 끝내지 않음")
		await _click(preparation.continue_button)
		preparation.discard_dialog.get_ok_button().grab_focus()
		await _enter_dialog(preparation.discard_dialog)
		_check(not preparation.visible and progress.stage_index == 1 and loot.bag.size() == 12
			and loot.bag.back() == reward_item and progress.rewards.is_empty(),
			"공간 확보 후 종료는 남은 보상을 전부 보관하고 한 번 진행")
	main.queue_free()
	await process_frame


func _test_crate_loot_flow() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	await process_frame
	var actions: CombatActions = battle.get("actions") as CombatActions
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	var loot: CombatLoot = battle.get("loot") as CombatLoot
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	var dice: CombatDice = CombatDice.new()
	dice.seed = 5
	var picked: Dictionary = loot.roll_item(dice, 1)
	var lost: Dictionary = loot.roll_item(dice, 1)
	var other: Dictionary = loot.roll_item(dice, 1)
	actions.floor_loot.drop(Vector2i(0, 0), picked)
	actions.floor_loot.drop(Vector2i(1, 0), lost)
	actions.floor_loot.drop(Vector2i(2, 0), other)
	actions.floor_loot.pick_up(Vector2i(0, 0))
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	_check(progress.rewards.back() == picked and progress.rewards.size() >= 2,
		"승리 보상에 주운 아이템이 합산된다")
	var count: int = progress.rewards.size()
	actions.changed.emit()
	_check(progress.rewards.size() == count, "결과 갱신은 주운 아이템을 다시 합산하지 않는다")
	await _click(hud.result_button)
	var notice: Label = preparation.find_child("LostFloorItems", true, false) as Label
	_check(preparation.visible and notice != null and notice.text == "줍지 않은 아이템 2개가 사라졌습니다",
		"정비 화면에 줍지 않은 아이템 수를 한 줄 알린다")
	# 줍지 않은 아이템이 없으면 안내하지 않는다.
	var clean: CombatPreparation = preparation
	clean.hide()
	clean.open_rewards(loot, battle.get("party"), progress.rewards, false, false, 0)
	_check(not (clean.find_child("LostFloorItems", true, false) as Label).visible, "사라진 아이템이 없으면 안내 줄이 없다")
	clean.hide()
	# 3막은 골드 수입이 없어 받은 골드 줄이 없고 가진 골드만 보인다(#1165).
	for case: Array in [[25, "+25"], [0, ""]]:
		clean.open_rewards(loot, battle.get("party"), progress.rewards, false, false, 0, case[0])
		var earned: GoldAmount = clean.find_child("GoldEarned", true, false) as GoldAmount
		_check((earned.number.text if earned != null else "") == case[1]
			and (clean.find_child("Gold", true, false) as GoldAmount).number.text == str(loot.gold),
			"받은 골드 %d의 보상 줄" % case[0])
		clean.hide()
	# 고르기 전에도 첫 아이템을 보이고, 아이템이 하나도 없으면 그 캐릭터의 명중 능력치를 보인다. 칸은 늘 있어 배치가 바뀌지 않는다.
	for unit: CombatUnit in battle.get("party"):
		unit.weapon = {}
		unit.armor = {}
	var kept: Array[Dictionary] = loot.bag.duplicate()
	loot.bag.clear()
	for rewards: Array in [[] as Array[Dictionary], [loot.make_item("healing_potion")] as Array[Dictionary]]:
		clean.open_rewards(loot, battle.get("party"), rewards, false, false, 0)
		_check(clean.detail_panel.visible and _detail_shows(clean, "쓰는 곳") == rewards.is_empty() and _detail_shows(clean, "회복 물약") != rewards.is_empty(),
			"아이템이 없으면 능력치를, 있으면 첫 아이템을 설명함")
		clean.hide()
	loot.bag.assign(kept)
	main.queue_free()
	await process_frame
	# 패배는 보상을 만들지 않고, 주운 아이템도 가방에 들어가지 않는다.
	var again: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(again)
	current_scene = again
	var retry: Node2D = again.get_node("Battle") as Node2D
	retry.set_process(false)
	retry.call("start_battle")
	await process_frame
	var retry_actions: CombatActions = retry.get("actions") as CombatActions
	retry_actions.floor_loot.drop(Vector2i(0, 0), picked)
	retry_actions.floor_loot.drop(Vector2i(1, 0), lost)
	retry_actions.floor_loot.pick_up(Vector2i(0, 0))
	for unit: CombatUnit in retry.get("party"):
		retry_actions.incapacitate(unit)
	retry_actions.changed.emit()
	_check(retry_actions.is_over() and not retry_actions.is_victory()
		and (retry.get("progress") as CombatActProgress).rewards.is_empty()
		and (retry.get("loot") as CombatLoot).bag.is_empty(), "패배는 보상을 만들지 않는다")
	again.queue_free()
	await process_frame


func _test_reward_flow() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	await process_frame
	_check(battle.has_node("UI/Preparation"), "전투 사이 보상·정비 화면")
	if battle.has_node("UI/Preparation"):
		var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
		var loot: CombatLoot = battle.get("loot") as CombatLoot
		var party: Array[CombatUnit] = battle.get("party")
		await _test_equipped_attack(battle)
		party[1].potions.assign(["healing_potion"])
		(battle.get("actions") as CombatActions).incapacitate(party[1])
		for unit: CombatUnit in battle.get("units"):
			if not unit.is_ally:
				(battle.get("actions") as CombatActions).incapacitate(unit)
		(battle.get("actions") as CombatActions).changed.emit()
		var actual_rewards: Array[Dictionary] = (battle.get("progress") as CombatActProgress).rewards
		_check(actual_rewards.size() >= 1 and actual_rewards.size() <= 3, "실제 승리에서 적2명 기준 드랍")
		(battle.get("actions") as CombatActions).changed.emit()
		_check(actual_rewards == (battle.get("progress") as CombatActProgress).rewards, "결과 갱신은 드랍을 다시 굴리지 않음")
		# 입력 검사를 재현할 고정 보상. 드랍 생성은 위와 모델 검사에서 별도로 확인한다.
		var reward_armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 4})
		var reward_potion: Dictionary = loot.make_item("healing_potion")
		var uncollected_weapon: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
		actual_rewards.clear()
		actual_rewards.append(reward_armor)
		actual_rewards.append(reward_potion)
		actual_rewards.append(uncollected_weapon)
		await _click(hud.result_button)
		var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
		_check(preparation.visible and preparation.title_label.text == "정비"
			and preparation.continue_button.text == "다음 스테이지", "승리 뒤 바로 정비 화면 진입")
		_check((battle.get("progress") as CombatActProgress).stage_index == 0, "정비 진입은 다음 전투를 시작하지 않음")
		await _check_preparation_layout(preparation)
		# 가방이 비면 보상 칸에서 아래로 상세 패널에 간다.
		await _check_preparation_focus(preparation, "Item0")
		var give: Button = await _pick(preparation, "Item0", "Ally1")
		# 칸을 골라 상세 패널에 동작 버튼이 생긴 상태도 검사한다.
		await _check_preparation_layout(preparation)
		await _click(give)
		_check(party[1].get_defense_bonus() == 2 and party[1].hit_points == 0
			and party[1].get_max_hit_points() == 13,
			"실제 분배 버튼은 전투 불능 궁수에게 방어구 장착")
		_check_pixel_art(main, ["AnimatedSprite2D", "Sprite2D", "Button", "TextureRect"])
		_check(preparation.continue_button.has_focus(), "분배 뒤 키보드 포커스 유지")
		await _click(await _pick(preparation, "Item0", "Ally1"))
		_check(party[1].potions.size() == 2 and actual_rewards.size() == 1, "물약 분배와 보상 목록에서 제거")
		actual_rewards.append(loot.make_item("healing_potion"))
		# 다음 정비 조작에서 화면을 갱신한 뒤 한도 수령을 검사한다.
		var transfer: Button = await _pick(preparation, "PotionSlot1_1", "TransferSlot1_1To0")
		await _click(transfer)
		_check(party[1].potions.size() == 1 and party[0].potions.size() == 1, "정비 양도 버튼은 물약1개 이동")
		_check(preparation.continue_button.has_focus(), "양도 뒤 키보드 포커스 유지")
		actual_rewards.append(loot.make_item("healing_potion"))
		actual_rewards.append(loot.make_item("healing_potion"))
		await _click(await _pick(preparation, "Item1", "Ally1"))
		await _click(await _pick(preparation, "Item1", "Ally1"))
		_check((await _pick(preparation, "Item1", "Ally1")).disabled
			and (await _pick(preparation, "PotionSlot0_0", "TransferSlot0_0To1")).disabled,
			"물약3개 캐릭터는 수령·양도 도착 버튼 잠금")
		await _click(await _pick(preparation, "PotionSlot1_2", "TransferSlot1_2To0"))
		await _click(await _pick(preparation, "PotionSlot1_1", "TransferSlot1_1To0"))
		_check(party[1].potions.size() == 1 and party[0].potions.size() == 3, "양도 도착 한도3까지")
		await _click(preparation.continue_button)
		preparation.discard_dialog.confirmed.emit()
		await process_frame
		_check((battle.get("progress") as CombatActProgress).stage_index == 1 and actual_rewards.is_empty()
			and not preparation.visible and loot.bag.size() == 2
			and loot.kind_of(loot.bag[0]) == "weapon" and loot.kind_of(loot.bag[1]) == "potion",
			"미수령 장비와 물약을 공용 가방에 보관한 뒤 다음 전투")
		_check(party[1].hit_points == 0 and party[1].get_defense_bonus() == 2,
			"같은 막 다음 전투는 전투 불능과 장비 유지")
		_check(party[0].weapon != uncollected_weapon, "미수령 장비는 자동 장착하지 않음")
		var actions: CombatActions = battle.get("actions") as CombatActions
		# 실제 보유 물약을 보조 행동으로 소비한다.
		var turns: CombatTurns = battle.get("turns") as CombatTurns
		var dice: CombatDice = CombatDice.new()
		dice.seed = 33
		var living: Array[CombatUnit] = []
		for unit: CombatUnit in battle.get("units"):
			if unit.hit_points > 0:
				living.append(unit)
		turns.start(living, dice)
		party[0].hit_points = 4
		_check(actions.use_self(party[0], "potion") and party[0].potions.size() == 2
			and party[0].bonus_action_left == 0, "드랍 물약은 전투 보조 행동으로1개 소비")
		for unit: CombatUnit in party:
			(battle.get("actions") as CombatActions).incapacitate(unit)
		actions.changed.emit()
		_check((battle.get("progress") as CombatActProgress).rewards.is_empty(), "패배는 드랍을 주지 않음")
	main.queue_free()
	await process_frame


## #265: 16:9와 16:10(논리 640×400) 창에서 정비 화면의 영역이 화면 안에 있고 서로 겹치지 않는다.
func _check_preparation_layout(preparation: CombatPreparation, context: String = "") -> void:
	# 다른 정비 검사의 기존 창 크기를 되돌린다.
	var original: Vector2i = root.size
	for size: Vector2i in [Vector2i(640, 360), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1600)]:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, preparation.get_viewport_rect().size)
		_check(preparation.get_global_rect() == screen, "%s: 정비 화면이 논리 화면 전체를 채움" % size)
		var items: Control = preparation.content.get_parent().get_parent() as Control
		var areas: Array[Control] = [preparation.enable_button, preparation.tabs, preparation.unit_panel, items,
			preparation.detail_panel, preparation.continue_button]
		for index: int in range(areas.size()):
			var rect: Rect2 = areas[index].get_global_rect()
			_check(screen.encloses(rect), "%s %s: 정비 화면 영역이 화면 안: %s %s" % [context, size, areas[index], rect])
			for other: Control in areas.slice(index + 1):
				_check(not rect.intersects(other.get_global_rect()),
					"%s: 정비 화면 영역끼리 겹치지 않음: %s, %s" % [size, areas[index], other])
	root.size = original
	await process_frame


## 영어는 한국어보다 길다. 정비 화면이 넘치면 진행 버튼이 화면 밖으로 밀린다(#900).
## 첫 정비의 끌기 안내와, 카탈로그의 모든 장비를 보상·가방에서 고른 상태를 본다.
func _test_english_preparation_layout() -> void:
	var locale_before: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var window: Vector2i = root.size
	var loot: CombatLoot = CombatLoot.new()
	var party: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.MAGE]:
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = kind
		unit.is_ally = true
		unit.hit_points = unit.get_max_hit_points()
		party.append(unit)
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://scenes/combat/item_data.json"))["items"]:
		var stats: Dictionary = {}
		for table: String in ["stats", "choice_stats"]:
			for stat: String in entry.get(table, {}):
				stats[stat] = entry[table][stat][2][-1]
		for from_bag: bool in [false, true]:
			var item: Dictionary = loot.make_item(entry["id"], stats)
			loot.bag.clear()
			var rewards: Array[Dictionary] = []
			(loot.bag if from_bag else rewards).append(item)
			var prep: CombatPreparation = CombatPreparation.new()
			root.add_child(prep)
			prep.open_rewards(loot, party, rewards, false, false)
			prep.select_cell("bag" if from_bag else "reward", 0)
			await _check_preparation_layout(prep, "영어 %s %s" % ["가방" if from_bag else "보상", entry["id"]])
			if entry["id"] == "bracken_armor":
				party[0].armor = item
			if entry["id"] == "ninth_life" and from_bag:
				# 고사리 갑주와 바꿀 때 수치표의 줄이 가장 많다.
				root.size = Vector2i(1280, 720)
				await process_frame
				await process_frame
				var scroll: ScrollContainer = prep.detail.get_parent() as ScrollContainer
				var discard: Button = prep.find_child("DiscardItem", true, false) as Button
				_check(scroll.scroll_vertical == 0 and scroll.get_global_rect().encloses(discard.get_global_rect()),
					"영어 버리기는 스크롤하지 않아도 다 보임: %s %s" % [scroll.get_global_rect(), discard.get_global_rect()])
				var wrapped: Button = prep.find_child("Ally%d" % (party.size() - 1), true, false) as Button
				_check(scroll.get_global_rect().encloses(wrapped.get_global_rect()),
					"영어로 수치표가 가장 길어도 장착 버튼까지 다 보임: %s %s" % [scroll.get_global_rect(), wrapped.get_global_rect()])
				# 설명이 더 길어져 넘치면 포커스한 버튼을 따라간다. 빈 칸으로 긴 설명을 대신한다.
				var filler: Control = Control.new()
				filler.custom_minimum_size.y = 60
				prep.detail.add_child(filler)
				prep.detail.move_child(filler, 0)
				await process_frame
				await process_frame
				wrapped.grab_focus()
				await process_frame
				_check(scroll.scroll_vertical > 0 and scroll.get_global_rect().encloses(wrapped.get_global_rect()),
					"영어 마지막 장착 버튼에 포커스하면 상세 패널이 따라가 다 보임: %s %s %s" % [scroll.scroll_vertical, scroll.get_global_rect(), wrapped.get_global_rect()])
				prep.select_cell("armor", 0)
				await process_frame
				_check(scroll.scroll_vertical == 0, "다른 칸을 고르면 상세 패널이 처음부터 보임")
				root.size = window
			prep.free()
	for unit: CombatUnit in party:
		unit.free()
	TranslationServer.set_locale(locale_before)


## #272: 실제 창에서 방향키만으로 장비 칸 → 가방 칸 → 상세 패널 → 진행 버튼을 오가고 상세 패널 버튼을 모두 지난다.
## headless 기본 창(논리 640×640)은 상세 패널이 가방 칸 바로 아래에 와서 이 문제를 놓친다. 그래서 창 크기를 직접 정한다.
func _check_preparation_focus(preparation: CombatPreparation, cell_name: String) -> void:
	for guide: Node in preparation.get_children().filter(func(node: Node) -> bool: return node is ScreenGuide and (node as ScreenGuide).is_showing()):
		(guide as ScreenGuide).finish()
	var original: Vector2i = root.size
	var windows: Dictionary[Vector2i, Vector2] = {Vector2i(1280, 720): Vector2(640, 360),
		Vector2i(1920, 1080): Vector2(640, 360), Vector2i(1440, 900): Vector2(640, 400)}
	for size: Vector2i in windows:
		root.size = size
		_show_owner(preparation, cell_name)
		await process_frame
		await process_frame
		_check(root.size == size and preparation.get_viewport_rect().size == windows[size],
			"%s: 창과 논리 화면 %s" % [size, preparation.get_viewport_rect().size])
		var cell: Button = preparation.find_child(cell_name, true, false) as Button
		cell.grab_focus()
		await _action("ui_accept")
		var buttons: Array[Node] = preparation.detail.find_children("*", "Button", true, false)
		# 버리기는 장착 버튼과 떨어져 있지만 방향키 순서는 장착 버튼 다음이다.
		var discard: Node = preparation.detail.find_child("DiscardItem", true, false)
		if discard != null:
			buttons.erase(discard)
			buttons.append(discard)
		_check(cell.button_pressed and not buttons.is_empty(),
			"%s: Enter로 %s을 고르면 상세 패널에 동작 버튼" % [size, cell_name])
		if buttons.is_empty():
			continue
		var first: Button = buttons[0] as Button
		(preparation.find_child("Armor%d" % preparation.party.find(preparation.shown_unit()), true, false) as Control).grab_focus()
		await _action("ui_right")
		var path: PackedStringArray = [root.gui_get_focus_owner().name]
		while path.size() < 8 and not first.has_focus() and not preparation.continue_button.has_focus():
			await _action("ui_down")
			var owner: Control = root.gui_get_focus_owner()
			path.append(owner.name if owner else "-")
		_check(first.has_focus() and "Item" in path[0],
			"%s: 장비 칸 → 보상·가방 칸 → 상세 패널: %s" % [size, path])
		var dpad_right: InputEventJoypadButton = InputEventJoypadButton.new()
		dpad_right.button_index = JOY_BUTTON_DPAD_RIGHT
		for index: int in range(buttons.size()):
			var button: Button = buttons[index] as Button
			if index > 0:
				await _tap(dpad_right)
			_check(button.has_focus() and (not button.disabled or not button.tooltip_text.is_empty()),
				"%s: D-pad로 상세 패널 버튼 %s에 포커스, 비활성이면 이유 설명" % [size, button.name])
		await _action("ui_right")
		_check(buttons.back().has_focus(), "%s: 상세 패널 오른쪽 끝에서 멈춤" % size)
		for index: int in range(buttons.size() - 1):
			await _action("ui_left")
		_check(first.has_focus(), "%s: 왼쪽 방향키로 상세 패널 첫 버튼에 돌아옴" % size)
		await _action("ui_down")
		_check(preparation.continue_button.has_focus(), "%s: 상세 패널 → 진행 버튼" % size)
		await _action("ui_up")
		_check(first.has_focus(), "%s: 진행 버튼 → 상세 패널" % size)
		await _action("ui_up")
		_check(cell.has_focus(), "%s: 상세 패널 → 고른 칸" % size)
		# 갇히는 곳 없이 정비 화면의 모든 포커스 대상이 방향키로 서로 닿는다.
		var targets: Array[Control] = []
		for node: Node in preparation.find_children("*", "Control", true, false):
			if (node as Control).is_visible_in_tree() and (node as Control).focus_mode == Control.FOCUS_ALL:
				targets.append(node as Control)
		for start: Control in targets:
			var reached: Array[Control] = [start]
			var next_index: int = 0
			while next_index < reached.size():
				for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
					var next: Control = reached[next_index].find_valid_focus_neighbor(side)
					if next != null and next not in reached:
						reached.append(next)
				next_index += 1
			_check(reached.size() == targets.size() and targets.all(func(target: Control) -> bool:
				return target in reached), "%s: %s에서 방향키로 모든 포커스 대상에 닿음, 닿지 않은 곳 %s" % [size, start.name,
					targets.filter(func(target: Control) -> bool: return target not in reached).map(func(target: Control) -> String: return target.name)])
	root.size = original
	await process_frame


## #274: 실제 창에서 키보드·D-pad 포커스가 칸과 꺼진 해제·주기·넘기기 버튼에 가면 호버와 같은 설명을
## 스킬 바처럼 0.5초 뒤 화면 안에 띄우고, 포커스가 떠나면 숨긴다. 창 크기 단언은 #272와 같다.
## 전제: 가방이 가득 차 Armor1의 해제가 꺼지고, 가방 첫 칸은 물약, 궁수 물약은 한도, 전사 물약은 0개다.
func _check_preparation_focus_tooltips(preparation: CombatPreparation) -> void:
	var original: Vector2i = root.size
	var windows: Dictionary[Vector2i, Vector2] = {Vector2i(1280, 720): Vector2(640, 360),
		Vector2i(1920, 1080): Vector2(640, 360), Vector2i(1440, 900): Vector2(640, 400)}
	var dpad_right: InputEventJoypadButton = InputEventJoypadButton.new()
	dpad_right.button_index = JOY_BUTTON_DPAD_RIGHT
	# 포인터가 칸 위에 남아 호버 설명이 섞이지 않게 화면 구석으로 옮긴다.
	await _move_mouse(Vector2(1, 1))
	for size: Vector2i in windows:
		root.size = size
		await process_frame
		await process_frame
		_check(root.size == size and preparation.get_viewport_rect().size == windows[size],
			"%s: 창과 논리 화면 %s" % [size, preparation.get_viewport_rect().size])
		var screen: Rect2 = Rect2(Vector2.ZERO, preparation.get_viewport_rect().size)
		# 칸: 포커스된 방어구 칸은 아이템 설명을 띄운다. Enter로 고르면 상세 패널에 설명이 열리고 띄운 설명은 거둔다.
		preparation.show_ally(1)
		await process_frame
		(preparation.find_child("Armor1", true, false) as Control).grab_focus()
		await _action("ui_accept")
		await _check_focus_tooltip(preparation, "Armor1", screen, size, "ui_down", false)
		# 해제: 진행 버튼에서 ↑로 상세 패널의 꺼진 버튼에 간다.
		preparation.continue_button.grab_focus()
		await _action("ui_up")
		await _check_focus_tooltip(preparation, "UnequipArmor1", screen, size, "ui_up", true)
		# 주기: 가방 물약 칸을 고르고 ↑, D-pad →로 궁수에게 주기에 간다.
		(preparation.find_child("BagItem0", true, false) as Control).grab_focus()
		await _action("ui_accept")
		preparation.continue_button.grab_focus()
		await _action("ui_up")
		await _tap(dpad_right)
		await _check_focus_tooltip(preparation, "Ally1", screen, size, "ui_up", true)
		# 넘기기: 전사가 물약 한 칸을 가지면 그 칸을 고르고 ↑로 궁수에게 넘기기(가득 차 꺼짐)에 간다.
		preparation.party[0].potions.assign(["healing_potion"])
		preparation.show_ally(0)
		preparation.refresh()
		await process_frame
		(preparation.find_child("PotionSlot0_0", true, false) as Control).grab_focus()
		await _action("ui_accept")
		preparation.continue_button.grab_focus()
		await _action("ui_up")
		await _check_focus_tooltip(preparation, "TransferSlot0_0To1", screen, size, "ui_up", true)
	# 마우스 호버는 같은 이유를 같은 설명 패널로 띄운다. 확인 창이 열리거나 포인터가 떠나면 숨긴다.
	root.size = Vector2i(1280, 720)
	await process_frame
	var transfer: Button = preparation.find_child("TransferSlot0_0To1", true, false) as Button
	await _move_mouse(transfer.get_global_rect().get_center())
	await create_timer(0.8).timeout
	_check(_tooltip_rect(preparation, transfer.tooltip_text).has_area(), "꺼진 넘기기 버튼의 호버 설명")
	preparation.request_discard(0)
	await process_frame
	await process_frame
	_check(preparation.discard_dialog.visible and not _tooltip_rect(preparation, transfer.tooltip_text).has_area(),
		"확인 창이 열리면 호버 설명 숨김")
	preparation.discard_dialog.canceled.emit()
	await process_frame
	await _move_mouse(Vector2(1, 1))
	await create_timer(0.8).timeout
	_check(not _tooltip_rect(preparation, transfer.tooltip_text).has_area(), "포인터가 떠나면 호버 설명 숨김")
	preparation.party[0].potions.clear()
	root.size = original
	await process_frame


## 포커스된 칸·버튼(disabled면 꺼진 버튼)의 설명을 0.5초 전에는 숨기고, 뒤에는 화면 안에 보인다. leave 방향키로 떠나면 숨긴다.
func _check_focus_tooltip(preparation: CombatPreparation, button_name: String, screen: Rect2,
		size: Vector2i, leave: String, disabled: bool) -> void:
	var button: Button = preparation.find_child(button_name, true, false) as Button
	_check(button != null and button.has_focus(true) and button.disabled == disabled
		and not button.tooltip_text.is_empty(),
		"%s: 키보드·D-pad 포커스가 %s에 있음(꺼짐 %s)" % [size, button_name, disabled])
	if button == null or not button.has_focus():
		return
	var text: String = button.tooltip_text
	_check(not _tooltip_rect(preparation, text).has_area(), "%s: %s 설명은 0.5초 뒤에 뜸" % [size, button_name])
	await create_timer(0.6).timeout
	await process_frame
	var rect: Rect2 = _tooltip_rect(preparation, text)
	if ItemCell.is_item(button):
		_check(not rect.has_area() and preparation.detail.find_child("Stats", true, false) != null, "%s: %s는 아래 칸에만 설명함" % [size, button_name])
		return
	_check(rect.has_area() and screen.encloses(rect) and preparation.get_global_rect().encloses(rect),
		"%s: 포커스된 %s의 설명이 화면 안에 보임: %s" % [size, button_name, rect])
	await _action(leave)
	_check(not button.has_focus() and not _tooltip_rect(preparation, text).has_area(),
		"%s: 포커스가 %s를 떠나면 설명 숨김" % [size, button_name])


## 정비 화면 바로 아래 설명 패널에 보이는 글의 영역. 없으면 빈 Rect2다.
## 상세 패널의 같은 아이템 글과 Godot 기본 툴팁 창의 글은 세지 않는다.
func _tooltip_rect(preparation: CombatPreparation, text: String) -> Rect2:
	for label: Node in root.find_children("*", "Label", true, false):
		var panel: Node = label.get_parent()
		if (label as Label).text == text and (label as Label).is_visible_in_tree() \
			and panel is PanelContainer and panel.get_parent() == preparation:
			return (panel as Control).get_global_rect()
	# 호버 설명은 수치 색을 위해 RichTextLabel이며, 글자는 태그와 어절을 잇는 폭 0 글자를 뺀 원문으로 비교한다.
	for label: Node in root.find_children("*", "RichTextLabel", true, false):
		var panel: Node = label.get_parent()
		# 아이템 설명은 첫 줄이 이름이고, 수치는 그 아래 표로 보인다.
		var shown: String = (label as RichTextLabel).get_parsed_text().replace(HoverTooltip.WORD_JOINER, "")
		if (shown == text or shown.begins_with(text.get_slice(" · ", 0) + "\n")) \
			and (label as RichTextLabel).is_visible_in_tree() and panel is PanelContainer and panel.get_parent() == preparation:
			return (panel as Control).get_global_rect()
	return Rect2()


func _move_mouse(point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * point
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await process_frame
	await process_frame


## #264: 도트 아트(유닛·지형·사물·아이콘)를 그리는 노드는 모두 sharp bilinear 셰이더를 쓴다.
func _check_pixel_art(scene: Node, classes: Array[String]) -> void:
	const INCLUDE: String = '#include "res://scenes/combat/art/pixel_art.gdshaderinc"'
	var allowed: Array[Shader] = [preload("res://scenes/combat/art/pixel_art.gdshader"),
		preload("res://scenes/combat/art/unit_outline.gdshader"),
		preload("res://scenes/combat/art/tree_sway.gdshader"),
		preload("res://scenes/combat/art/backdrop_prop.gdshader"),
		# 맵 바깥 물·길 가장자리의 풀은 바깥 바닥과 같은 셰이더로 그린다.
		preload("res://scenes/combat/art/backdrop_ground.gdshader")]
	var terrain: Array[Shader] = [preload("res://scenes/combat/art/terrain_detail.gdshader"),
		preload("res://scenes/combat/art/backdrop_ground.gdshader")]
	for shader: Shader in allowed + terrain:
		_check(INCLUDE in shader.code and ("SHARP_TEXTURE(" in shader.code or "sharp_mix(" in shader.code),
			"공용 sharp bilinear 샘플 사용: " + shader.resource_path)
	var counts: Dictionary[String, int] = {}
	for item: CanvasItem in scene.find_children("*", "CanvasItem", true, false):
		var texture: Texture2D = null
		if item is Sprite2D:
			texture = (item as Sprite2D).texture
		elif item is AnimatedSprite2D:
			var sprite: AnimatedSprite2D = item as AnimatedSprite2D
			texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		elif item is TextureRect:
			texture = (item as TextureRect).texture
		elif item is Button:
			texture = (item as Button).icon
		if texture == null or not texture.resource_path.begins_with("res://scenes/combat/art/"):
			continue
		counts[item.get_class()] = counts.get(item.get_class(), 0) + 1
		var material: ShaderMaterial = item.material as ShaderMaterial
		_check(material != null and material.shader in allowed, "도트 아트 셰이더 적용: %s" % item.get_path())
	_check(counts.keys().all(func(name: String) -> bool: return name in classes)
		and classes.all(func(name: String) -> bool: return counts.get(name, 0) > 0),
		"도트 아트 노드 종류를 모두 검사: %s" % counts)
	var tiles: int = 0
	for map: TileMapLayer in scene.find_children("*", "TileMapLayer", true, false):
		for cell: Vector2i in map.get_used_cells():
			var material: ShaderMaterial = map.get_cell_tile_data(cell).material as ShaderMaterial
			_check(material != null and material.shader in terrain, "지형 칸 셰이더 적용: %s" % cell)
			tiles += 1
	_check(tiles > 0, "지형 칸을 검사")


func _test_scaled_combat() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[6] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get("progress") as CombatActProgress).stage_index = 6
	battle.call("_start_stage", true)
	battle.call("start_battle")
	var units: Array[CombatUnit] = battle.get("units")
	var actor: CombatUnit = units[2]
	var target: CombatUnit = units[0]
	actor.cell = Vector2i(4, 3)
	target.cell = Vector2i(4, 4)
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	ScriptedDice.arrange_turns(turns, units, [actor, target])
	_check(turns.current_unit == actor, "장비 전투 fixture는 검사 대상 적이 먼저 행동")
	var preview: CombatChecks.AttackPreview = (battle.get("actions") as CombatActions).grid.attack_preview(actor, target)
	_check(target.get_armor_class() == 3 and is_equal_approx(preview.chance, 0.9),
		"3막 야만인 힘d10+3 대 장비 없는 전사 AC 3 미리보기 90%% (AC %d, %.4f)" % [target.get_armor_class(), preview.chance])
	var actions: CombatActions = battle.get("actions") as CombatActions
	target.reaction_left = 0
	actions.dice = ScriptedDice.new([10, 2], ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
	var used: bool = await actions.attack(actor, target)
	_check(used and actions.last_attack.success
		and actions.last_attack.total == actions.last_attack.selected_roll + 3,
		"3막 야만인 공격 가산+3 고정")
	var rolled_damage: int = 0
	for rolled: int in actions.last_damage_rolls:
		rolled_damage += rolled
	_check(actions.last_damage == rolled_damage + 1, "3막 풋내기 피해도 고정값1 적용")
	# 물약·보상 RNG는 명중·피해 fixture 밖이다.
	actions.dice = CombatDice.new()
	actions.dice.seed = 321
	# 방어구 최대 HP를 실제 물약 회복 상한에 적용한다.
	var base_loot: CombatLoot = battle.get("loot") as CombatLoot
	base_loot.receive(units[1], base_loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 14}))
	units[1].hit_points = 21
	units[1].potions.assign(["healing_potion"])
	var dice: CombatDice = CombatDice.new()
	dice.seed = 33
	ScriptedDice.arrange_turns(turns, units, [units[0], units[1]])
	turns.current_unit = units[1]
	_check(actions.use_self(units[1], "potion") and units[1].hit_points == 23,
		"실제 물약 회복은 방어구 포함 최대 HP에서 제한")
	# 다음 승리의 보상 RNG는 공격 굴림 fixture와 분리한다.
	actions.dice = CombatDice.new()
	actions.dice.seed = 321
	var loot: CombatLoot = _loot_with(base_loot, {
		"extra_drop_chance": 0.0,
		"items": [base_loot.definition("trial_armor")],
	})
	battle.set("loot", loot)
	for unit: CombatUnit in units:
		if not unit.is_ally:
			(battle.get("actions") as CombatActions).incapacitate(unit)
	actions.changed.emit()
	var rewards: Array[Dictionary] = (battle.get("progress") as CombatActProgress).rewards
	_check(rewards.size() == 1 and rewards[0]["stats"]["max_hit_points"] >= 9
		and rewards[0]["stats"]["max_hit_points"] <= 14
		and rewards[0]["stats"]["defense_bonus"] >= 5,
		"실제3막 승리는 얻은3막의 방어구 수치로 보상 생성")
	# 오디오 믹서가 재생 참조를 정리한 뒤 장면을 해제한다.
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.4).timeout
	main.queue_free()
	await process_frame


func _test_equipped_attack(battle: Node2D) -> void:
	var party: Array[CombatUnit] = battle.get("party")
	var units: Array[CombatUnit] = battle.get("units")
	var loot: CombatLoot = battle.get("loot") as CombatLoot
	loot.receive(party[0], loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 3}))
	var target: CombatUnit = units[2]
	party[0].cell = Vector2i(4, 4)
	target.cell = Vector2i(4, 3)
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var dice: CombatDice = CombatDice.new()
	dice.seed = 33
	ScriptedDice.arrange_turns(turns, units, [units[0], units[1]])
	turns.select_unit(party[0])
	var actions: CombatActions = battle.get("actions") as CombatActions
	target.reaction_left = 0
	# d20의 일반면은 6부터라, 무기 공격 가산이 결과를 가르도록 야만인 AC 8, 궁수 AC 10으로 둔다.
	CombatUnitDefinitions.NOVICE_BARBARIAN["armor_class"] = 8
	CombatUnitDefinitions.NOVICE_ARCHER["armor_class"] = 10
	# 힘 6은 AC 8에 모자라지만 무기 공격 가산 +2로 같아져 명중한다.
	actions.dice = ScriptedDice.new([2, 2], ScriptedDice.attack_sides(party[0]) + ScriptedDice.damage_sides(party[0]))
	await actions.attack(party[0], target)
	_check(target.get_armor_class() == 8 and actions.last_attack.success and actions.last_attack.total == 8,
		"실제 명중굴림은 무기 공격 가산 +2를 공격 굴림에 더함 (AC %d)" % target.get_armor_class())
	var damage_dice: int = 0
	for value: int in actions.last_damage_rolls:
		damage_dice += value
	_check(actions.last_damage == damage_dice + 3, "실제 피해 판정은 무기 피해 보정+3을 한 번 포함")
	# 이후 보상·다음 전투의 RNG는 엄격한 공격 fixture 밖이다.
	actions.dice = CombatDice.new()
	actions.dice.seed = 321
	party[0].cell = Vector2i(4, 1)
	units[3].cell = Vector2i(4, 0)
	var preview: CombatChecks.AttackPreview = actions.grid.attack_preview(party[0], units[3])
	_check(units[3].get_armor_class() == 10 and is_equal_approx(preview.chance, 0.85),
		"명중 미리보기도 힘d20+2 대 풋내기 궁수 AC 10은 85%% (%.4f)" % preview.chance)
	MonsterBaseline.apply()


func _enter_dialog(dialog: ConfirmationDialog) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	key.pressed = true
	dialog.push_input(key)
	await process_frame
	key.pressed = false
	dialog.push_input(key)
	await process_frame


## 캐릭터의 칸은 그 캐릭터의 탭이 열려 있어야 있다(#1223).
func _show_owner(preparation: CombatPreparation, cell: String) -> void:
	for kind: String in ["Weapon", "Armor", "PotionSlot"]:
		if cell.begins_with(kind):
			preparation.show_ally(int(cell.trim_prefix(kind).left(1)))


## 정비 칸을 클릭해 고르고 상세 패널의 동작 버튼을 돌려준다.
func _pick(preparation: CombatPreparation, cell: String, action: String) -> Button:
	_show_owner(preparation, cell)
	var button: Button = preparation.find_child(cell, true, false) as Button
	if button == null:
		return null
	await _click(button)
	return preparation.detail.find_child(action, true, false) as Button


func _action(action: String) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	await _tap(event)


## 누름과 뗌을 한 프레임씩 보낸다. 컨트롤러 D-pad는 InputEventJoypadButton을 넘긴다.
func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	event.set("pressed", false)
	Input.parse_input_event(event)
	await process_frame


func _click(button: Button) -> void:
	await process_frame
	var ancestor: Node = button.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			(ancestor as ScrollContainer).ensure_control_visible(button)
			await process_frame
		ancestor = ancestor.get_parent()
	var point: Vector2 = root.get_final_transform() * button.get_global_rect().get_center()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.global_position = point
	click.pressed = true
	Input.parse_input_event(click)
	await process_frame
	click.pressed = false
	Input.parse_input_event(click)
	await process_frame
	await process_frame


func _test_accidental_advance() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	current_scene = main
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			(battle.get("actions") as CombatActions).incapacitate(unit)
	(battle.get("actions") as CombatActions).changed.emit()
	await _click((battle.get_node("UI/TurnHud") as CombatTurnHud).result_button)
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	var count: int = preparation.rewards.size()
	await _click(preparation.continue_button)
	await _click(preparation.continue_button)
	_check((battle.get("progress") as CombatActProgress).stage_index == 0 and preparation.rewards.size() == count,
		"정비 종료 버튼 연속 클릭은 미수령 보상을 바로 폐기하지 않음")
	if preparation.has_node("Discard"):
		var dialog: ConfirmationDialog = preparation.get_node("Discard") as ConfirmationDialog
		var stale_focus_requests: Array[int] = [0]
		var finishes: Array[int] = [0]
		# Headless 접근성 분기 모형. 제거된 exclusive child에 보내는 포커스를 검출한다.
		var on_parent_focus: Callable = func() -> void:
			if dialog.exclusive:
				stale_focus_requests[0] += 1
				dialog.grab_focus()
		var on_finished: Callable = func() -> void: finishes[0] += 1
		root.focus_entered.connect(on_parent_focus)
		preparation.finished.connect(on_finished)
		_check(dialog.visible and dialog.get_cancel_button().has_focus(), "폐기 확인 기본 포커스는 돌아가기")
		var key: InputEventKey = InputEventKey.new()
		key.keycode = KEY_ENTER
		key.physical_keycode = KEY_ENTER
		key.pressed = true
		dialog.push_input(key)
		await process_frame
		key.pressed = false
		dialog.push_input(key)
		await process_frame
		_check(not dialog.visible and preparation.visible and preparation.rewards.size() == count,
			"확인 창의 Enter 입력은 돌아가기와 보상 유지")
		for choice: String in ["cancel", "close", "escape"]:
			preparation.continue_button.pressed.emit()
			await process_frame
			await process_frame
			_check(dialog.visible and dialog.exclusive and dialog.get_cancel_button().has_focus(),
				"폐기 재확인은 모달과 돌아가기 포커스를 복원: " + choice)
			match choice:
				"cancel":
					dialog.get_cancel_button().pressed.emit()
				"close":
					dialog.notification(Window.NOTIFICATION_WM_CLOSE_REQUEST)
				"escape":
					var escape_event: InputEventKey = InputEventKey.new()
					escape_event.keycode = KEY_ESCAPE
					escape_event.physical_keycode = KEY_ESCAPE
					escape_event.pressed = true
					Input.parse_input_event(escape_event)
					await process_frame
					escape_event.pressed = false
					Input.parse_input_event(escape_event)
			await process_frame
			await process_frame
			_check(not dialog.visible and preparation.visible and preparation.rewards.size() == count
				and finishes[0] == 0 and (battle.get("progress") as CombatActProgress).stage_index == 0,
				"폐기 취소는 보상과 스테이지를 유지: " + choice)
		preparation.continue_button.pressed.emit()
		await process_frame
		await process_frame
		dialog.get_ok_button().grab_focus()
		key.pressed = true
		dialog.push_input(key)
		await process_frame
		key.pressed = false
		dialog.push_input(key)
		await process_frame
		_check((battle.get("progress") as CombatActProgress).stage_index == 1
			and preparation.rewards.is_empty() and finishes[0] == 1, "명시적 폐기 확인 후 한 번 진행")
		_check(stale_focus_requests[0] == 0, "제거된 폐기 확인 창에 접근성 포커스를 전달하지 않음")
		root.focus_entered.disconnect(on_parent_focus)
		preparation.finished.disconnect(on_finished)
	main.queue_free()
	await process_frame


## 파티 직업별 드랍 풀: 유니크는 어느 파티에도 없고, 무기는 파티가 낄 수 있는 일반 무기만(#1169), 마나 물약은 마법사가 있을 때만 나온다(#1229).
func _test_drop_pool_party_filter(loot: CombatLoot) -> void:
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var mage: CombatUnit = CombatUnit.new()
	mage.kind = CombatUnit.Kind.MAGE
	var others: Array[String] = ["trial_armor", "healing_potion", "oil_bottle", "poison_fog_bottle", "water_bottle"]
	for case: Array in [[[warrior, archer], ["trial_weapon", "shortbow"]], [[warrior, mage], ["trial_weapon", "shortbow"]],
			[[archer, mage], ["shortbow"]], [[warrior, warrior], ["trial_weapon"]], [[], ["trial_weapon", "shortbow"]]]:
		var party: Array[CombatUnit] = []
		party.assign(case[0])
		var expected: Array[String] = others.duplicate()
		expected.append_array(case[1])
		if party.is_empty() or mage in party:
			expected.append("mana_potion")
		expected.sort()
		for act: int in range(1, 4):
			var dice: CombatDice = CombatDice.new()
			dice.seed = 846 + act
			var seen: Dictionary[String, bool] = {}
			for reward: Dictionary in loot.roll_rewards(400, dice, act, party):
				seen[reward.id] = true
			var ids: Array[String] = seen.keys()
			ids.sort()
			var shelf: Dictionary[String, bool] = {}
			for _draw: int in range(200):
				shelf[loot.roll_normal("potion", dice, act, party).id] = true
			_check(shelf.has("mana_potion") == expected.has("mana_potion"), "종류를 정한 물약 추첨(상점, 조개 동아리)도 같은 조건")
			_check(ids == expected, "%d막 파티 %s의 드랍: %s" % [act, party.map(func(unit: CombatUnit) -> int: return unit.kind), ids])
	for unit: CombatUnit in [warrior, archer, mage]:
		unit.free()


## 드랍 추첨: 카테고리 표는 파티와 상관없이 같고, 무기는 허용된 일반 무기 중 균등하다.
func _test_drop_roll(loot: CombatLoot) -> void:
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var both: Array[CombatUnit] = [warrior, archer]
	var warriors: Array[CombatUnit] = [warrior, warrior]
	var archers: Array[CombatUnit] = [archer, archer]
	var empty: Array[CombatUnit] = []
	# 유니크 관문이 없으므로 첫 굴림이 곧 카테고리 표다. 확률 준비값을 주지 않아 chance()를 부르면 부족으로 보고된다.
	_check(loot.roll_item(ScriptedDice.new([1, 1, 1, 2], [56, 2, 2, 3]), 1, both).get("id") == "trial_weapon", "첫 굴림은 카테고리")
	_check(loot.roll_item(ScriptedDice.new([45], [56]), 2, both).get("id") == "oil_bottle", "표 번호 45는 기름병")
	_check(loot.roll_item(ScriptedDice.new([1, 2], [64, 2]).then_seeded(), 2, empty).get("id") == "shortbow", "빈 파티의 일반 무기는 두 무기 중 균등")
	_check(loot.roll_item(ScriptedDice.new([1, 1], [56, 2]).then_seeded(), 2, both).get("id") == "trial_weapon", "전사+궁수 무기 1번은 철검")
	_check(loot.roll_item(ScriptedDice.new([1, 2], [56, 2]).then_seeded(), 2, both).get("id") == "shortbow", "전사+궁수 무기 2번은 단궁")
	_check(loot.roll_item(ScriptedDice.new([1, 1], [56, 1]).then_seeded(), 2, warriors).get("id") == "trial_weapon", "전사만 있으면 철검")
	_check(loot.roll_item(ScriptedDice.new([1, 1], [56, 1]).then_seeded(), 2, archers).get("id") == "shortbow", "궁수만 있어도 표 번호 1이 무기")
	var only_unique: CombatLoot = CombatLoot.new({"bag_limit": 12, "potion_limit": 3, "extra_drop_chance": 0.0,
		"items": [loot.definition("oji_bow")]})
	_check(only_unique.roll_item(ScriptedDice.new([]), 2, archers).is_empty(), "유니크뿐인 카탈로그는 아무것도 떨구지 않음")
	_test_drop_distribution(loot, both, 4.0 / 7.0)
	var mage: CombatUnit = CombatUnit.new()
	mage.kind = CombatUnit.Kind.MAGE
	_test_drop_distribution(loot, [warrior, mage], 4.0 / 8.0)
	mage.free()
	warrior.free()
	archer.free()


## 장비와 물약은 물약의 종류 수와 상관없이 반반이고, 물약끼리는 4:1:1:1(:1)이다. healing은 물약 가운데 회복 물약의 몫이다.
func _test_drop_distribution(loot: CombatLoot, party: Array[CombatUnit], healing: float) -> void:
	const ROLLS: int = 20000
	var dice: CombatDice = CombatDice.new()
	dice.seed = 703
	var counts: Dictionary = {}
	for _i: int in range(ROLLS):
		var id: String = str(loot.roll_item(dice, 2, party)["id"])
		counts[id] = int(counts.get(id, 0)) + 1
	var weapons: int = int(counts.get("trial_weapon", 0)) + int(counts.get("shortbow", 0))
	for pair: Array in [["무기", weapons, 0.25], ["방어구", int(counts.get("trial_armor", 0)), 0.25],
			["회복 물약", int(counts.get("healing_potion", 0)), healing / 2.0]]\
			+ CombatActionRules.THROWN_BOTTLES.map(func(id: String) -> Array: return [id, int(counts.get(id, 0)), healing / 8.0]):
		_check(absf(float(pair[1]) / ROLLS - float(pair[2])) < 0.02, "카테고리 비율 %s: %d/%d" % [pair[0], pair[1], ROLLS])
	_check(absf(float(counts.get("trial_weapon", 0)) / weapons - 0.5) < 0.05, "철검 대 단궁은 약 1:1")


## 이번 런에 얻은 유니크의 기록(#1169): 가방에 넣을 때 남고, 가방에서 사라져도 후보로 돌아오지 않는다.
func _test_earned_uniques() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE]
	var units: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in kinds:
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = kind
		units.append(unit)
	var warrior_uniques: Array[String] = ["nolbu_granary", "honor_recovery", "bracken_armor"]
	var archer_uniques: Array[String] = ["wind_bow", "oji_bow", "wanderer_armor"]
	var mage_uniques: Array[String] = ["groundwater_guide", "obsidian_robe"]
	for case: Array in [[[0, 1], warrior_uniques + archer_uniques], [[0, 2], warrior_uniques + mage_uniques], [[1, 2], archer_uniques + mage_uniques]]:
		var party: Array[CombatUnit] = [units[case[0][0]], units[case[0][1]]]
		_check(loot.unique_candidates(party) == case[1] + ["ninth_life"], "파티 %s의 유니크 후보: %s" % [case[0], loot.unique_candidates(party)])
	var pair: Array[CombatUnit] = [units[0], units[1]]
	var item: Dictionary = loot.make_item("nolbu_granary", {"defense_bonus": 1, "max_hit_points": 2})
	loot.earn_item(item)
	_check(loot.bag == [item] and not is_same(loot.bag[0], item) and loot.earned_uniques == ["nolbu_granary"], "얻은 유니크는 사본으로 가방에 들어가고 기록됨")
	loot.earn_item(loot.make_item("healing_potion"))
	_check(loot.bag.size() == 2 and loot.earned_uniques == ["nolbu_granary"], "일반 아이템은 기록하지 않음")
	loot.bag.clear()
	_check("nolbu_granary" not in loot.unique_candidates(pair) and loot.unique_candidates(pair).size() == 6, "가방에서 사라져도 후보에서 빠짐")
	_check(CombatLoot.new().earned_uniques.is_empty(), "새 런의 기록은 비어 있음")
	_check(not loot.is_valid_drop(item) and loot.is_valid_drop(loot.make_item("healing_potion")) and not loot.is_valid_drop(null), "유니크는 올바른 드랍이 아님")
	for unit: CombatUnit in units:
		unit.free()


## 착용 조건(성장 개편 7장): 장비 수치 +1~+6에 d4~d20이 필요하고, 재련은 세지 않는다. 능력치는 장비마다 정해져 있다.
func _test_wear_check() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var units: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE]:
		units.append(CombatUnit.new_ally(kind))
	var warrior: CombatUnit = units[0]
	var archer: CombatUnit = units[1]
	var mage: CombatUnit = units[2]
	# 문서의 표: 장비마다 보는 능력치. 아홉 번째 목숨은 조건이 없다.
	for case: Array in [["trial_weapon", warrior, CombatUnit.Ability.STRENGTH], ["shortbow", archer, CombatUnit.Ability.FINESSE],
			["shortbow", mage, CombatUnit.Ability.FINESSE], ["trial_armor", mage, CombatUnit.Ability.HEALTH],
			["honor_recovery", warrior, CombatUnit.Ability.STRENGTH], ["oji_bow", archer, CombatUnit.Ability.FINESSE],
			["wind_bow", archer, CombatUnit.Ability.FINESSE], ["groundwater_guide", mage, CombatUnit.Ability.INTELLIGENCE],
			["obsidian_robe", mage, CombatUnit.Ability.INTELLIGENCE], ["nolbu_granary", warrior, CombatUnit.Ability.HEALTH],
			["bracken_armor", warrior, CombatUnit.Ability.WILL], ["wanderer_armor", archer, CombatUnit.Ability.AGILITY]]:
		var unit: CombatUnit = case[1]
		var stat: String = "attack_bonus" if loot.kind_of({"id": case[0]}) == "weapon" else "defense_bonus"
		for value: int in range(1, 7):
			var item: Dictionary = loot.make_item(case[0], {stat: value})
			var needed: int = [4, 6, 8, 10, 12, 20][value - 1]
			var check: CombatLoot.WearCheck = loot.wear_check(unit, item)
			var current: int = unit.get_ability_sides(case[2])
			_check(check.wrong_range.is_empty() and check.ability == case[2] and check.needed_sides == needed and check.current_sides == current,
				"%s +%d: %s d%d 필요, 지금 d%d" % [case[0], value, CombatUnit.ability_name(check.ability), check.needed_sides, check.current_sides])
			_check(loot.can_equip(unit, item) == (current >= needed) and check.fits() == (current >= needed), "%s +%d: 필요한 주사위 이상이면 장착" % [case[0], value])
			var refined: Dictionary = CombatLoot.with_enhancement(item, {stat: 4})
			_check(CombatLoot.stat_of(refined, stat) == value + 4 and loot.wear_check(unit, refined).needed_sides == needed, "%s +%d: 재련 수치는 세지 않음" % [case[0], value])
	var life: CombatLoot.WearCheck = loot.wear_check(mage, loot.make_item("ninth_life"))
	_check(life.fits() and not life.has_die() and loot.can_equip(archer, loot.make_item("healing_potion")), "아홉 번째 목숨과 물약은 조건이 없음")
	_check(not loot.can_equip(warrior, {}) and not loot.can_equip(warrior, {"id": "없는 장비", "stats": {}}), "모르는 아이템은 낄 수 없음")
	# 카탈로그에서 나올 수 있는 가장 큰 수치까지 표에 있다.
	for id: String in loot.item_ids("weapon") + loot.item_ids("armor"):
		for stat: String in ["attack_bonus", "defense_bonus"]:
			_check(loot.definition(id)["stats"].get(stat, [[0, 0]]).back()[1] <= 6, "%s의 3막 %s는 +6까지" % [id, stat])
	# 능력치는 직업의 것이 아니다. 다른 직업도 주사위를 키우면 유니크 방어구를 끼지만, 무기는 거리 유형이 맞아야 한다.
	var bracken: Dictionary = loot.make_item("bracken_armor", {"defense_bonus": 3, "max_hit_points": 5})
	_check(not loot.can_equip(mage, bracken) and loot.equip_requirement_blocker(mage, bracken) == "착용 조건: 의지 d8"
		and loot.equip_requirement_blocker(mage, bracken, true) == "착용 조건: 의지 d8 (지금 d6)", "까닭은 필요한 주사위, 거점은 지금 주사위도")
	mage.growth.earn()
	_check(mage.upgrade_die(CombatUnit.Ability.WILL) and loot.can_equip(mage, bracken) and not loot.suits(mage, bracken)
		and loot.equip_requirement_blocker(mage, bracken).is_empty(), "의지 d8인 마법사는 고사리 갑주를 끼지만, 거점은 전사가 있어야 내놓음")
	var honor: Dictionary = loot.make_item("honor_recovery", {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 4})
	_check(loot.wear_check(archer, honor).wrong_range == "melee" and loot.equip_requirement_blocker(archer, honor, true) == "착용 조건: 근접 무기", "거리 유형이 먼저")
	# 단궁은 마법사의 지능이 아니라 솜씨를 본다. 지능 d8이어도 솜씨가 d6이면 +3을 끼지 못한다.
	var bow: Dictionary = loot.make_item("shortbow", {"attack_bonus": 3, "damage_bonus": 4}, 2)
	_check(mage.get_ability_sides(CombatUnit.Ability.INTELLIGENCE) == 8 and not loot.can_equip(mage, bow) and loot.suits(mage, bow)
		and loot.equip_requirement_blocker(mage, bow, true) == "착용 조건: 솜씨 d8 (지금 d6)", "마법사의 단궁은 지능이 커도 솜씨가 모자라면 못 낌")
	mage.growth.earn()
	_check(mage.upgrade_die(CombatUnit.Ability.FINESSE) and loot.can_equip(mage, bow), "솜씨를 d8로 키운 마법사는 2막 단궁을 낌")
	# 아무도 아직 끼지 못하는 장비도 드랍과 거점에 나온다.
	var pair: Array[CombatUnit] = [archer, mage]
	var seen: Array[Dictionary] = loot.roll_rewards(60, ScriptedDice.new([]).then_seeded(), 3, pair)
	_check(seen.any(func(item: Dictionary) -> bool: return loot.kind_of(item) == "armor" and not pair.any(func(unit: CombatUnit) -> bool: return loot.can_equip(unit, item))),
		"3막 방어구는 아직 못 껴도 드랍")
	for unit: CombatUnit in units:
		unit.free()


## CombatPreparation UI: 오죽 통아 각궁 비교 문구, 무기 거리 유형·능력치 착용 조건 버튼/툴팁/드래그 거부.
func _test_archer_unique_preparation_ui() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	warrior.hit_points = warrior.get_max_hit_points()
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	archer.hit_points = archer.get_max_hit_points()
	var sword: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	var shortbow: Dictionary = loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1})
	var wind: Dictionary = loot.make_item("wind_bow", {"attack_bonus": 1, "damage_bonus": 2})
	var oji: Dictionary = loot.make_item("oji_bow", {"attack_bonus": 1, "damage_bonus": 2, "barrage_cap": 4})
	var wanderer: Dictionary = loot.make_item("wanderer_armor", {"defense_bonus": 3, "max_hit_points": 5})
	var items: Array[Dictionary] = [sword, shortbow, wind, oji, wanderer]
	warrior.weapon = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	archer.weapon = loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1})
	var prep: CombatPreparation = CombatPreparation.new()
	root.add_child(prep)
	await process_frame
	var party: Array[CombatUnit] = [warrior, archer]
	prep.open_rewards(loot, party, items, false, false)
	await process_frame

	var expected_blockers: Array[Dictionary] = [
		{"index": 0, "blocked_ally": 1, "allowed_ally": 0, "reason": "착용 조건: 근접 무기"},
		{"index": 1, "blocked_ally": 0, "allowed_ally": 1, "reason": "착용 조건: 원거리 무기"},
		{"index": 2, "blocked_ally": 0, "allowed_ally": 1, "reason": "착용 조건: 원거리 무기"},
		{"index": 3, "blocked_ally": 0, "allowed_ally": 1, "reason": "착용 조건: 원거리 무기"},
		{"index": 4, "blocked_ally": 0, "allowed_ally": 1, "reason": "착용 조건: 민첩 d8"},
	]
	for spec: Dictionary in expected_blockers:
		var idx: int = int(spec["index"])
		var item_button: Button = prep.content.find_child("Item%d" % idx, true, false) as Button
		_check(item_button != null, "정비 화면 보상 칸 Item%d 존재" % idx)
		item_button.pressed.emit()
		await process_frame
		var blocked_ally: int = int(spec["blocked_ally"])
		var allowed_ally: int = int(spec["allowed_ally"])
		var blocked_btn: Button = prep.detail.find_child("Ally%d" % blocked_ally, true, false) as Button
		var allowed_btn: Button = prep.detail.find_child("Ally%d" % allowed_ally, true, false) as Button
		_check(blocked_btn != null and blocked_btn.disabled
			and blocked_btn.tooltip_text == str(spec["reason"]),
			"정비 버튼 비활성 + 사유 툴팁(%s): %s" % [spec["reason"], items[idx]["id"]])
		_check(allowed_btn != null and not allowed_btn.disabled and allowed_btn.tooltip_text.is_empty(),
			"정비 허용 캐릭터 버튼 활성: %s" % items[idx]["id"])
		_check(not prep.state.can_drop("reward", idx, items[idx], "ally", blocked_ally),
			"드래그 드롭 불가 캐릭터 거부: %s" % items[idx]["id"])
		_check(prep.state.can_drop("reward", idx, items[idx], "ally", allowed_ally),
			"드래그 드롭 허용 캐릭터 승인: %s" % items[idx]["id"])
		if idx == 3:
			_check(_detail_compares(prep) == ["= ▲1"] and _compare_color(prep, 1, "▲1") == ItemComparison.BETTER_COLOR,
				"낄 수 있는 궁수의 비교만 서고 상승 수치는 초록: %s" % [_detail_compares(prep)])
			_check(not _detail_shows(prep, "barrage_cap") and _detail_shows(prep, "+2"), "오죽 통아 각궁의 수치표에 raw barrage_cap 없이 새 수치 표시")
			await _check_preparation_layout(prep)

	# 기존 오죽 통아 각궁(2발) 장착 중 새 오죽 통아 각궁(4발) 비교 시에도 raw barrage_cap 미노출
	archer.weapon = loot.make_item("oji_bow", {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 2})
	prep.refresh()
	await process_frame
	(prep.content.find_child("Item3", true, false) as Button).pressed.emit()
	await process_frame
	_check(not _detail_shows(prep, "barrage_cap") and _detail_compares(prep) == ["= ▲1 ▲2"],
		"각궁끼리 비교 시에도 raw barrage_cap 없이 수치와 발수 비교 표시: %s" % [_detail_compares(prep)])

	prep.queue_free()
	await process_frame
	await process_frame
	warrior.free()
	archer.free()


class _RunTrackHost extends Node:
	var progress: CombatActProgress


## #911: 수치표의 오르내림(▲▼)과 진행 트랙을 검사한다.
func _test_preparation_badge_and_run_track() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	warrior.weapon = loot.make_item("honor_recovery", {"attack_bonus": 3, "damage_bonus": 2, "heal_die": 4})
	var party: Array[CombatUnit] = [warrior]
	var rewards: Array[Dictionary] = [
		loot.make_item("honor_recovery", {"attack_bonus": 1, "damage_bonus": 5, "heal_die": 6}),
		loot.make_item("trial_weapon", {"attack_bonus": 3, "damage_bonus": 2}),
	]
	var host: _RunTrackHost = _RunTrackHost.new()
	host.progress = CombatActProgress.new(9)
	root.add_child(host)
	var prep: CombatPreparation = CombatPreparation.new()
	host.add_child(prep)
	await process_frame
	prep.open_rewards(loot, party, rewards, false, false)
	await process_frame

	# #980: 보상 칸은 금색, 고른 칸은 선택 그림, 체력 막대는 30% 이하에서만 빨강이다.
	var reward_cell: Button = prep.content.find_child("Item0", true, false) as Button
	var armor_cell: Button = prep.find_child("Armor0", true, false) as Button
	_check(reward_cell.get_theme_stylebox("normal") == UiFrames.box("slot_gold")
		and armor_cell.get_theme_stylebox("normal") == UiFrames.box("slot_inset"), "보상 칸만 금색 칸")
	_check(reward_cell.get_theme_stylebox("pressed") == UiFrames.box("slot_selected"), "고른 칸은 선택 그림")
	var full_hp: int = warrior.get_max_hit_points()
	for hit_points: int in range(1, full_hp + 1):
		warrior.hit_points = hit_points
		prep.refresh()
		var health: ProgressBar = prep.find_child("Health0", true, false) as ProgressBar
		var piece: String = "bar_fill_low" if hit_points * 10 <= full_hp * 3 else "bar_fill"
		_check(health.get_theme_stylebox("fill") == UiFrames.bar(piece), "체력 %d/%d 막대 그림 %s" % [hit_points, full_hp, piece])
	# 쓰러졌거나 막을 깨서 곧 회복하는 캐릭터에는 언제 회복하는지 보인다.
	for case: Array in [[0, 0, false, "2막에 회복"], [5, 0, false, ""], [5, 2, true, "2막에 회복"], [full_hp, 2, true, ""], [0, 5, true, "3막에 회복"], [0, 6, false, ""]]:
		warrior.hit_points = case[0]
		host.progress.stage_index = case[1]
		prep.last_in_act = case[2]
		prep.refresh()
		var band: Control = prep.find_child("Recovery0", true, false) as Control
		_check((band == null and case[3] == "") or (band != null and (band.get_child(0) as Label).text == case[3]
			and band.size.x <= 64.0), "HP %d, %d번째 스테이지의 회복 안내: %s" % [case[0], case[1] + 1, "없음" if band == null else str(band.size)])
	host.progress.stage_index = 0
	prep.last_in_act = false
	warrior.hit_points = full_hp
	prep.refresh()
	await process_frame
	# 고르기 전에도 가리킨 아이템이 아래 칸에 나오고, 옆 칸을 덮는 설명은 뜨지 않으며, 고르기 전과 뒤에 배치가 그대로다.
	reward_cell = prep.content.find_child("Item0", true, false) as Button
	var reward_name: String = loot.name_of(rewards[0])
	var hint: Callable = func() -> bool: return "선택" in _shown_texts(prep.detail)
	var layout: Rect2 = prep.content.get_global_rect()
	_check(prep.detail_panel.visible and reward_name in _shown_texts(prep.detail) and hint.call(), "정비를 열면 첫 보상을 아래 칸에 보임: %s" % [_shown_texts(prep.detail)])
	reward_cell.grab_focus()
	await create_timer(0.7).timeout
	_check(not prep._tooltip.visible, "아이템 칸은 떠 있는 설명을 띄우지 않음")
	reward_cell.pressed.emit()
	await process_frame
	await process_frame
	_check(prep.state.selected_kind == "reward" and reward_name in _shown_texts(prep.detail) and not hint.call(), "고르면 같은 자리에 버튼이 나옴")
	_check(prep.content.get_global_rect() == layout, "고르기 전과 뒤에 배치가 그대로: %s, %s" % [layout, prep.content.get_global_rect()])
	prep.state.clear_selection()
	prep.refresh()
	await process_frame
	await process_frame
	var placed: Rect2 = (prep.find_child("Health0", true, false) as Control).get_global_rect()
	_check(placed == Rect2(placed.position.round(), placed.size.round()) and placed.size.y == 5.0, "체력 막대는 정수 px 자리와 크기: %s" % placed)

	# 1. 하락(3→1)·상승(2→5)·heal_die 상승(d4→d6). 주사위는 차이를 수로 적지 않는다.
	(prep.content.find_child("Item0", true, false) as Button).pressed.emit()
	await process_frame
	_check(_detail_compares(prep) == ["▼2 ▲3 ▲"], "수치마다 얼마나 오르내리는지 표시: %s" % [_detail_compares(prep)])
	_check(_compare_color(prep, 0, "▼2") == ItemComparison.WORSE_COLOR and _compare_color(prep, 0, "▲3") == ItemComparison.BETTER_COLOR,
		"하락은 빨강, 상승은 초록")
	_check(_detail_shows(prep, "+1") and _detail_shows(prep, "+5") and _detail_shows(prep, "d6"), "바꾼 뒤의 값도 함께 보임")

	# 2. 변화 없음 + 새 장비에는 없는 heal_die를 잃음
	(prep.content.find_child("Item1", true, false) as Button).pressed.emit()
	await process_frame
	_check(_detail_compares(prep) == ["= = ▼"] and _compare_color(prep, 0, "▼") == ItemComparison.WORSE_COLOR and _detail_shows(prep, "회복"),
		"변화 없는 수치와, 바꾸면 잃는 회복 표시: %s" % [_detail_compares(prep)])

	# 3. 수치가 같으면 `=`이고, 수치가 없는 장비끼리는 낄 수 있는 캐릭터의 얼굴만 남는다.
	var trial: Dictionary = {"id": "trial_armor", "kind": "armor", "rarity": "common", "stats": {"defense_bonus": 1, "max_hit_points": 2}}
	var granary: Dictionary = {"id": "nolbu_granary", "kind": "armor", "rarity": "unique", "stats": {"defense_bonus": 1, "max_hit_points": 2}}
	warrior.armor = trial
	for armor: Dictionary in [trial, granary]:
		_check(_changes(loot, armor, warrior) == ["=", "="], "수치가 같은 방어구는 같음으로 표시: %s" % [_changes(loot, armor, warrior)])
	warrior.armor = {}
	_check(ItemComparison.table(loot, {"id": "ninth_life", "kind": "armor", "rarity": "unique", "stats": {"used": 1}}, party).count("[img=18x18") == 1
		and ItemComparison.rows(loot, {"id": "ninth_life", "kind": "armor", "rarity": "unique", "stats": {"used": 1}}, party).is_empty(), "수치가 없으면 낄 수 있는 캐릭터의 얼굴만 보임")
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var better_bow: Dictionary = {"id": "oji_bow", "kind": "weapon", "stats": {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 4}}
	var worse_bow: Dictionary = {"id": "oji_bow", "kind": "weapon", "stats": {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 2}}
	archer.weapon = better_bow
	_check(_changes(loot, worse_bow, archer) == ["=", "=", "▼2"], "각궁끼리는 발수 상한의 변화를 수치로 보인다: %s" % [_changes(loot, worse_bow, archer)])
	archer.free()

	await _check_run_track(host, prep)

	host.queue_free()
	await process_frame
	await process_frame
	warrior.free()


## 정비의 런 트랙: 깬 칸은 체크, 다음 칸은 금색, 마지막 칸은 보스 얼굴이다. 자리가 모자라면 다음에 갈 막만 보인다.
func _check_run_track(host: _RunTrackHost, prep: CombatPreparation) -> void:
	const CELL := CombatRunTrack.StageCell.State
	for stage_index: int in range(9):
		host.progress.stage_index = stage_index
		prep.refresh()
		await process_frame
		var cells: Array[CombatRunTrack.StageCell] = prep.run_track.cells()
		_check(cells.size() == 9, "정비는 3막 전체를 보임: %d칸" % cells.size())
		for index: int in range(cells.size()):
			var expected: int = CELL.CLEARED if index <= stage_index else CELL.NOW if index == stage_index + 1 else CELL.AHEAD
			_check(cells[index].state == expected and (cells[index].face != null) == (index % 3 == 2),
				"스테이지 %d를 이긴 뒤 %d번째 칸: 상태 %d, 보스 얼굴은 막의 마지막 칸만" % [stage_index + 1, index + 1, cells[index].state])
		var act: int = mini((stage_index + 1) / 3 + 1, 3)
		_check((prep.run_track.get_node("ActName") as Label).text == "%d막" % act, "스테이지 %d를 이긴 뒤 막 이름은 다음에 갈 막" % (stage_index + 1))
		var names: Array = prep.run_track.find_children("*", "Label", true, false)
		_check(names.map(func(label: Label) -> String: return label.text) == ["1막", "2막", "3막"]
			and names.filter(func(label: Label) -> bool: return label.get_theme_color("font_color") == CombatRunTrack.GOLD_COLOR).size() == 1,
			"막마다 이름을 적고 지금 막만 금색: %s" % [names.map(func(label: Label) -> String: return label.text)])
	_check(not prep.run_track.find_children("*", "TextureRect", true, false).any(func(art: TextureRect) -> bool: return art.texture.resource_path.contains("/ui/art/acts/")),
		"막 문양은 쓰지 않음")
	host.progress.stage_index = 3
	prep.before_battle = true
	prep.refresh()
	_check(prep.run_track.cells()[3].state == CELL.NOW, "첫 전투 전에 연 정비에서는 이 스테이지가 아직 깨지지 않음")
	prep.before_battle = false
	var kept: String = TranslationServer.get_locale()
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for case: Array in [["", true], [_long_drag_hint(), true], ["", false], [_long_drag_hint(), false]]:
			prep.state.confirm_finish = case[1]
			prep.refresh()
			_show_drag_hint(prep, case[0])
			await process_frame
			await process_frame
			var header: Control = prep.run_track.get_parent() as Control
			_check(header.get_global_rect().end.x <= prep.size.x and prep.menu_button.get_global_rect().end.x <= prep.size.x
				and prep.run_track.cells().size() in [3, 9] and prep.run_track.cells().any(
					func(cell: CombatRunTrack.StageCell) -> bool: return cell.state == CELL.NOW),
				"%s: 안내와 버튼이 함께 보여도 정비 위 줄이 화면 안이고 다음 칸이 보임: %s %s" % [locale, case, header.get_global_rect()])
		_show_drag_hint(prep, "")
		_check(prep.run_track.cells().size() == (9 if locale == "ko" else 3), "%s: 종료 확인을 꺼도 한국어는 3막이 모두 들어감" % locale)
		_show_drag_hint(prep, _long_drag_hint())
		_check(prep.run_track.cells().size() == 3, "%s: 안내와 버튼이 모두 보이면 다음에 갈 막만 보임" % locale)
	TranslationServer.set_locale(kept)
	prep.enable_button.pressed.emit()
	prep.refresh()
	_check(prep.run_track.cells().size() == 9, "자리가 나면 3막 전체로 돌아옴")
	await _check_run_track_fit(prep)
	# 칸의 얼굴이 실제로 그 막의 마지막 스테이지에 나오는 보스인지 본다.
	for act: int in range(1, CombatRunTrack.ACT_COUNT + 1):
		var enemies: Node = (load("res://scenes/combat/stages/act%d_stage3.tres" % act) as CombatStage).enemies.instantiate()
		var bosses: Array = enemies.get_children().filter(func(unit: CombatUnit) -> bool: return unit.is_boss()).map(
			func(unit: CombatUnit) -> String: return unit.get_art_id())
		_check(bosses == [CombatRunTrack.BOSSES[act - 1]["art"]], "%d막 보스 얼굴: %s" % [act, bosses])
		enemies.free()


## 안내가 바뀌는 끌기와 창 크기 변화에도 정비 위 줄이 화면 안에 든다.
func _check_run_track_fit(prep: CombatPreparation) -> void:
	var kept: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	prep.refresh()
	await process_frame
	_check(prep.run_track.cells().size() == 9, "en: 안내가 없으면 3막 전체")
	prep.force_drag({"owner": prep.get_instance_id()}, null)
	await process_frame
	await process_frame
	_check(not prep.hint_label.text.is_empty() and prep.run_track.cells().size() == 3, "en: 끄는 동안 안내가 두 줄에 들지 않으면 다음에 갈 막만 보임")
	_check(prep.menu_button.get_global_rect().end.x <= prep.size.x, "en: 끄는 동안에도 메뉴 버튼이 화면 안")
	root.gui_cancel_drag()
	await process_frame
	_check(prep.hint_label.text.is_empty() and prep.run_track.cells().size() == 9, "en: 놓으면 3막 전체로 돌아옴")
	_show_drag_hint(prep, _long_drag_hint())
	var before: int = prep.run_track.cells().size()
	var full: Vector2 = prep.size
	prep.size = full * Vector2(1.5 if before == 3 else 0.7, 1.0)
	await process_frame
	_check(prep.run_track.cells().size() != before, "en: 창 너비가 바뀌면 보일 칸을 다시 정함: %d칸에서 그대로" % before)
	# 폭 하나만 어긋나도 안내가 세로로 길어져 화면을 밀어낸다. 논리 폭을 1px씩 훑는다.
	prep.state.confirm_finish = false
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		prep.refresh()
		_show_drag_hint(prep, _long_drag_hint())
		var wrong: Array[int] = []
		for width: int in range(640, 901):
			prep.size.x = width
			await process_frame
			if prep.run_track.cells().size() == 9 and prep.hint_label.get_line_count() > 2:
				wrong.append(width)
		_check(wrong.is_empty(), "%s: 3막 전체를 보이는 폭에서는 안내가 두 줄 안: %s" % [locale, wrong])
	prep.state.confirm_finish = true
	prep.size = full
	await process_frame
	prep.refresh()
	TranslationServer.set_locale(kept)


## 끄는 동안 위 줄에 뜨는 문구 가운데 가장 긴 꼴.
func _long_drag_hint() -> String:
	return tr("%s에게 %s 건네기") % [tr("돌멩이 요정"), tr("고사리 갑주")] + tr(" · 기존 장비는 가방으로")


func _show_drag_hint(prep: CombatPreparation, text: String) -> void:
	prep.hint_label.text = text
	prep.call("_refresh_run_track")


## 정비 상세에서 캐릭터마다 선 비교 칸. 위에서부터 이어 적는다. 무기 종류가 달라 까닭만 적은 칸은 뺀다.
func _detail_compares(prep: CombatPreparation) -> Array[String]:
	var result: Array[String] = []
	for column: Node in prep.detail.find_children("Compare*", "", true, false):
		var shown: String = " ".join(column.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))
		if not shown.contains("착용 조건"):
			result.append(shown)
	return result


func _compare_color(prep: CombatPreparation, column: int, text: String) -> Color:
	for label: Node in prep.detail.find_child("Compare%d" % column, true, false).find_children("*", "Label", true, false):
		if (label as Label).text == text:
			return (label as Label).get_theme_color("font_color")
	return Color.TRANSPARENT


func _detail_shows(prep: CombatPreparation, text: String) -> bool:
	return prep.detail.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return text in label.text)


## item으로 바꿀 때 unit의 수치마다 오르내림.
func _changes(loot: CombatLoot, item: Dictionary, unit: CombatUnit) -> Array:
	var units: Array[CombatUnit] = [unit]
	return ItemComparison.rows(loot, item, units).map(func(row: ItemComparison.Row) -> String: return row.changes[0])


## 정비 상세의 Ally 버튼 상태를 검사하고, 서야 할 비교 칸의 개수를 돌려준다.
func _check_receive_buttons(prep: CombatPreparation, loot: CombatLoot, party: Array[CombatUnit],
		item: Dictionary) -> int:
	var expected: int = 0
	for ally: int in range(party.size()):
		var button: Button = prep.detail.find_child("Ally%d" % ally, true, false) as Button
		var blocked: bool = not loot.equip_requirement_blocker(party[ally], item).is_empty()
		_check(button != null and button.disabled == blocked,
			"%s: 착용 조건 버튼 상태 Ally%d" % [item["id"], ally])
		# 주사위가 모자라기만 하면 강화한 뒤에 얼마나 나아지는지 보이게 비교는 남는다.
		if loot.wear_check(party[ally], item).wrong_range.is_empty():
			expected += 1
	return expected


## #878: 가방이 가득 차 버튼이 꺼져도 무기 종류가 맞으면 비교 칸이 남고, 맞지 않으면 없다.
func _test_preparation_full_bag_compare() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var party: Array[CombatUnit] = [warrior, archer]
	warrior.weapon = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	while loot.bag.size() < loot.bag_limit():
		loot.bag.append(loot.make_item("trial_armor", {}))
	var item: Dictionary = loot.make_item("honor_recovery", {"attack_bonus": 2})
	var rewards: Array[Dictionary] = [item]
	var prep: CombatPreparation = CombatPreparation.new()
	root.add_child(prep)
	await process_frame
	prep.open_rewards(loot, party, rewards, false, false)
	await process_frame
	(prep.find_child("Item0", true, false) as Button).pressed.emit()
	await process_frame
	var ally0: Button = prep.detail.find_child("Ally0", true, false) as Button
	var ally1: Button = prep.detail.find_child("Ally1", true, false) as Button
	var compares: Array[String] = _detail_compares(prep)
	_check(ally0 != null and ally0.disabled and loot.equip_requirement_blocker(warrior, item).is_empty(),
		"가방이 가득 차면 전사 버튼은 조건 충족이어도 꺼진다")
	_check(ally1 != null and ally1.disabled and not loot.equip_requirement_blocker(archer, item).is_empty(),
		"궁수 버튼은 착용 조건 때문에 꺼진다")
	_check(compares.size() == 1 and compares[0].begins_with("▲1"), "가방이 가득 찬 전사에게만 비교 칸 1개: %s" % [compares])
	await _check_preparation_layout(prep)
	prep.queue_free()
	await process_frame
	await process_frame
	warrior.free()
	archer.free()


## #878: 모든 무기·방어구를 최대 수치로 골라도 상세 패널이 화면 안에 들어오고, 비교 칸은 무기 종류가 맞는 캐릭터에게만 선다.
func _test_preparation_detail_fits_catalog() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scenes/combat/item_data.json"))
	var loot: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	warrior.hit_points = warrior.get_max_hit_points()
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	archer.hit_points = archer.get_max_hit_points()
	var party: Array[CombatUnit] = [warrior, archer]
	for entry: Dictionary in data["items"]:
		if entry["kind"] not in ["weapon", "armor"]:
			continue
		var stats: Dictionary = {}
		for stat: String in entry["stats"]:
			stats[stat] = entry["stats"][stat][2][-1]
		for stat: String in entry.get("choice_stats", {}):
			stats[stat] = entry["choice_stats"][stat][2][-1]
		for from_bag: bool in [false, true]:
			var item: Dictionary = loot.make_item(entry["id"], stats)
			loot.bag.clear()
			var rewards: Array[Dictionary] = []
			if from_bag:
				loot.bag.append(item)
			else:
				rewards.append(item)
			var prep: CombatPreparation = CombatPreparation.new()
			root.add_child(prep)
			await process_frame
			prep.open_rewards(loot, party, rewards, false, false)
			await process_frame
			var cell_name: String = "BagItem0" if from_bag else "Item0"
			var cell: Button = prep.find_child(cell_name, true, false) as Button
			_check(cell != null, "%s: 정비 칸 %s 존재" % [entry["id"], cell_name])
			if cell == null:
				prep.queue_free()
				continue
			cell.pressed.emit()
			await process_frame
			var compares: Array[String] = _detail_compares(prep)
			var expected: int = _check_receive_buttons(prep, loot, party, item)
			_check(compares.size() == expected,
				"%s(%s): 비교 칸은 무기 종류가 맞는 캐릭터에게만, 주사위가 모자라도 %d개, 실제 %d: %s" % [entry["id"], cell_name, expected, compares.size(), compares])
			await _check_preparation_layout(prep)
			var window: Vector2i = root.size
			root.size = Vector2i(1280, 720)
			await process_frame
			await process_frame
			_check(prep.detail.size.y <= (prep.detail.get_parent() as Control).size.y,
				"%s(%s): 한국어 상세 패널은 스크롤 없이 다 보임" % [entry["id"], cell_name])
			root.size = window
			if entry["id"] == "honor_recovery" and from_bag:
				await _check_preparation_focus(prep, "BagItem0")
			prep.queue_free()
			await process_frame
			await process_frame
	warrior.free()
	archer.free()


func _test_unique_effect_hooks(loot: CombatLoot) -> void:
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER

	# 1. 놀부네 곳간 방어막 훅
	_check(not loot.stacks_shield_on_reapply(null) and not loot.shatters_shield_on_hit(null)
		and not CombatLoot.unit_shatters_shield_on_hit(null),
		"null 유닛은 놀부네 곳간 방어막 훅이 false")
	_check(not loot.stacks_shield_on_reapply(warrior) and not loot.shatters_shield_on_hit(warrior)
		and not CombatLoot.unit_shatters_shield_on_hit(warrior),
		"방어구가 없으면 놀부네 곳간 방어막 훅이 false")
	warrior.armor = loot.make_item("trial_armor", {"defense_bonus": 1})
	_check(not loot.stacks_shield_on_reapply(warrior) and not loot.shatters_shield_on_hit(warrior)
		and not CombatLoot.unit_shatters_shield_on_hit(warrior),
		"일반 방어구는 놀부네 곳간 방어막 훅이 false")
	warrior.armor = loot.make_item(CombatLoot.NOLBU_GRANARY, {"defense_bonus": 2, "max_hit_points": 4})
	_check(loot.stacks_shield_on_reapply(warrior) and loot.shatters_shield_on_hit(warrior)
		and CombatLoot.unit_shatters_shield_on_hit(warrior),
		"놀부네 곳간 장착 시 방어막 중첩·피격 소멸 훅이 true")

	# 2. 명예 회복 회복 주사위 훅
	_check(loot.honor_recovery_heal_die(null) == 0 and loot.honor_recovery_heal_die(warrior) == 0,
		"null·미착용 유닛의 honor_recovery_heal_die는 0")
	warrior.weapon = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 8})
	_check(loot.honor_recovery_heal_die(warrior) == 0,
		"다른 무기에 위장된 heal_die가 있어도 honor_recovery_heal_die는 0")
	warrior.weapon = loot.make_item(CombatLoot.HONOR_RECOVERY, {"attack_bonus": 1, "damage_bonus": 1})
	_check(loot.honor_recovery_heal_die(warrior) == 0,
		"heal_die가 없는 명예 회복의 honor_recovery_heal_die는 0")
	warrior.weapon = loot.make_item(CombatLoot.HONOR_RECOVERY, {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 0})
	_check(loot.honor_recovery_heal_die(warrior) == 0,
		"heal_die가 0 이하인 명예 회복의 honor_recovery_heal_die는 0")
	warrior.weapon = loot.make_item(CombatLoot.HONOR_RECOVERY, {"attack_bonus": 1, "damage_bonus": 1, "heal_die": -4})
	_check(loot.honor_recovery_heal_die(warrior) == 0,
		"heal_die가 음수인 명예 회복의 honor_recovery_heal_die는 0")
	warrior.weapon = loot.make_item(CombatLoot.HONOR_RECOVERY, {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 10})
	_check(loot.honor_recovery_heal_die(warrior) == 10,
		"명예 회복 장착 시 양수 heal_die 반환")

	# 3. 오죽 통아 각궁 퍼붓기 상한 훅
	_check(loot.barrage_cap_for(null) == 0 and loot.barrage_cap_for(archer) == 0,
		"null·미착용 유닛의 barrage_cap_for는 0")
	archer.weapon = loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 4})
	_check(loot.barrage_cap_for(archer) == 0,
		"다른 무기에 위장된 barrage_cap이 있어도 barrage_cap_for는 0")
	archer.weapon = loot.make_item(CombatLoot.OJI_BOW, {"attack_bonus": 1, "damage_bonus": 1})
	_check(loot.barrage_cap_for(archer) == 0,
		"barrage_cap이 없는 각궁의 barrage_cap_for는 0")
	archer.weapon = loot.make_item(CombatLoot.OJI_BOW, {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 0})
	_check(loot.barrage_cap_for(archer) == 0,
		"barrage_cap이 0 이하인 각궁의 barrage_cap_for는 0")
	archer.weapon = loot.make_item(CombatLoot.OJI_BOW, {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 3})
	_check(loot.barrage_cap_for(archer) == 3,
		"오죽 통아 각궁 장착 시 양수 barrage_cap 반환")

	# 4. 아홉 번째 목숨 소모·상태 훅
	warrior.armor = loot.make_item("trial_armor", {"defense_bonus": 1})
	_check(loot.consume_revival_armor(null) == 0 and loot.consume_revival_armor(warrior) == 0,
		"null·일반 방어구에서는 consume_revival_armor가 0")
	var external_ref: Dictionary = loot.make_item(CombatLoot.NINTH_LIFE)
	warrior.armor = external_ref
	var expected_revive_hp: int = ceili(warrior.get_max_hit_points() / 2.0)
	_check(not CombatLoot.is_item_spent(external_ref), "사용 전 아홉 번째 목숨은 미소모")
	var restored: int = loot.consume_revival_armor(warrior)
	_check(restored == expected_revive_hp and CombatLoot.is_item_spent(warrior.armor)
		and not CombatLoot.is_item_spent(external_ref) and external_ref["stats"]["used"] == 0,
		"consume_revival_armor는 부활 HP를 돌려주고 외부 참조를 변조하지 않은 사본에 used=1을 기록")
	_check(loot.consume_revival_armor(warrior) == 0,
		"이미 사용한 아홉 번째 목숨은 두 번째 호출에서 0 반환")

	# 5. 패시브 상태 항목 조회
	_check(CombatLoot.passive_status_entries(null).is_empty(), "null 유닛의 passive_status_entries는 빈 배열")
	archer.armor = {}
	_check(CombatLoot.passive_status_entries(archer).is_empty(), "패시브 유니크가 없으면 빈 배열")
	archer.armor = loot.make_item(CombatLoot.NINTH_LIFE)
	var active_entries: Array[Dictionary] = CombatLoot.passive_status_entries(archer)
	var expected_active: String = CombatLoot.ninth_life_description(archer)
	_check(active_entries.size() == 1 and active_entries[0]["label"] == expected_active.get_slice("\n", 0)
		and active_entries[0]["tooltip"] == expected_active,
		"미사용 아홉 번째 목숨의 패시브 상태 항목은 이름 라벨과 전체 설명 툴팁을 돌려준다")
	_check("낙사 시 발동하지 않음" in expected_active, "전투의 상태 설명에는 낙사 예외가 남음")
	loot.consume_revival_armor(archer)
	var spent_entries: Array[Dictionary] = CombatLoot.passive_status_entries(archer)
	var expected_spent: String = CombatLoot.ninth_life_description(archer)
	_check(spent_entries.size() == 1 and spent_entries[0]["label"] == expected_spent.get_slice("\n", 0)
		and spent_entries[0]["tooltip"] == expected_spent,
		"사용된 아홉 번째 목숨의 패시브 상태 항목은 사용됨 표시를 돌려준다")

	warrior.free()
	archer.free()


## top 아래에 보이는 글.
func _shown_texts(top: Node) -> PackedStringArray:
	var texts: PackedStringArray = []
	for label: Node in top.find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree():
			texts.append((label as Label).text)
	return texts
