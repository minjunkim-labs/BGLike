extends SceneTree
## 재련소의 규칙(#1168, 골드와 거점 5장)을 정해진 눈으로 검사한다.

const ScriptedDice = preload("res://tests/scripted_dice.gd")
const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const WEAPON_STATS: Array[String] = ["attack_bonus", "damage_bonus"]

var checks: int = 0
var failures: int = 0
## 재련하는 동안 난 주사위 결과음과 대장간 소리.
var _heard: Array[AudioStream] = []


func _initialize() -> void:
	node_added.connect(_hear)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _hear(node: Node) -> void:
	var player: AudioStreamPlayer = node as AudioStreamPlayer
	if player != null and player.stream in [ForgeScreen.SUCCESS_SOUND, ForgeScreen.BREAK_SOUND,
			CombatDiceRollView.SUCCESS_SOUND, CombatDiceRollView.FAILURE_SOUND,
			CombatDiceRollView.ABSOLUTE_SUCCESS_SOUND, CombatDiceRollView.ABSOLUTE_FAILURE_SOUND]:
		_heard.append(player.stream)


## 지난번 뒤로 난 소리가 sound 하나뿐인지.
func _heard_only(sound: AudioStream) -> bool:
	var only: bool = _heard == [sound]
	_heard.clear()
	return only


func _run() -> void:
	_test_starting_dice()
	# 총점 분배와 확률표는 나오는 총점이 많은 큰 주사위로 본다.
	MonsterBaseline.use_grown_dice()
	await _test_odds()
	_test_totals()
	_test_split_and_cap()
	_test_locks()
	_test_break()
	_test_absolute_success()
	_test_single_stat()
	_test_blockers()
	_test_worn_armor_hit_points()
	_test_dismantle()
	_test_unique_once_a_run()
	_test_item_data()
	_test_pending_state()
	_test_comparison()
	await _test_screen_refine()
	await _test_screen_pause()
	await _test_screen_result()
	await _test_screen_fates()
	await _test_screen_break()
	await _test_screen_dismantle()
	await _test_screen_resume()
	await _test_screen_layout()
	await _test_run()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Forge: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _unit(kind: CombatUnit.Kind) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = true
	unit.hit_points = unit.get_max_hit_points()
	return unit


## 전사(힘 d20)와 마법사(힘 d4), 재련 두 번 값의 재화.
func _forge(values: Array[int], sides: Array[int] = []) -> ForgeRules:
	var party: Array[CombatUnit] = [_unit(CombatUnit.Kind.WARRIOR), _unit(CombatUnit.Kind.MAGE)]
	var loot: CombatLoot = CombatLoot.new()
	loot.gold = 40
	loot.refining_stones = 6
	var forge: ForgeRules = ForgeRules.new()
	forge.enter(loot, party, ScriptedDice.new(values, sides), 1)
	return forge


func _free(forge: ForgeRules) -> void:
	for unit: CombatUnit in forge.party:
		unit.free()


func _sword(forge: ForgeRules, enhance: Dictionary = {}) -> Dictionary:
	return CombatLoot.with_enhancement(forge.loot.make_item("trial_weapon", {"attack_bonus": 5, "damage_bonus": 7}), enhance)


## 고정하지 않은 수치가 받는 강화의 평균. 부서지면 0으로 센다.
func _average(odds: ForgeRules.Odds) -> float:
	var sum: float = 0.0
	for gain: int in odds.gains:
		sum += gain * odds.gains[gain]
	return sum


## 기획 표 5-2의 파손 확률과, 점수표로 손으로 센 평균 강화합.
func _test_odds() -> void:
	for row: Array in [[4, 0.25, 0.0], [6, 1.0 / 6.0, 0.67], [10, 0.1, 2.12], [12, 1.0 / 12.0, 2.65], [20, 0.05, 3.47]]:
		var odds: ForgeRules.Odds = ForgeRules.odds(row[0], 2, 2)
		_check(is_equal_approx(odds.break_chance, row[1]) and absf(_average(odds) - row[2]) < 0.006 and odds.sides == row[0],
			"d%d: 파손 %.3f, 평균 %.3f가 기획 표와 같음" % [row[0], odds.break_chance, _average(odds)])
	# 절대성공면은 두 수치를 +3과 +4로 만들어 합이 7이다. 얻은 만큼 총점 6인 면을 대신한다.
	for row: Array in [[12, 1], [20, 1], [20, 3]]:
		var plain: ForgeRules.Odds = ForgeRules.odds(row[0], 2, 2)
		var odds: ForgeRules.Odds = ForgeRules.odds(row[0], 2, 2, row[1])
		_check(odds.absolutes == row[1] and _average(odds) > _average(plain) and odds.break_chance == plain.break_chance, "d%d 절대성공 %d면의 확률" % row)
	# 보이는 확률은 실제로 굴린 결과의 비율이다. 고정한 때와 절대성공면이 있을 때도 같다.
	for case: Array in [[[] as Array[String], 0], [["damage_bonus"] as Array[String], 0], [[] as Array[String], 3], [["damage_bonus"] as Array[String], 3]]:
		var locked: Array[String] = case[0]
		var forge: ForgeRules = _forge([])
		forge.party[0].absolute_faces = {CombatUnit.Ability.STRENGTH: case[1]}
		(forge.dice as ScriptedDice).then_seeded()
		forge.loot.gold = CombatLoot.CURRENCY_LIMIT
		forge.loot.refining_stones = CombatLoot.CURRENCY_LIMIT
		var odds: ForgeRules.Odds = ForgeRules.odds(20, 2, 2 - locked.size(), case[1])
		var count: int = 20000
		var rolled: Dictionary[int, int] = {}
		var broken: int = 0
		for turn: int in range(count):
			forge.party[0].weapon = _sword(forge)
			var roll: ForgeRules.Roll = forge.refine("weapon", 0, 0, locked)
			if roll.broken:
				broken += 1
			else:
				var gain: int = 0
				for stat: String in roll.enhance:
					gain += roll.enhance[stat]
				rolled[gain] = rolled.get(gain, 0) + 1
			forge.resolve(false)
		var total: float = odds.break_chance
		for gain: int in odds.gains:
			total += odds.gains[gain]
		_check(is_equal_approx(total, 1.0) and absf(broken / float(count) - odds.break_chance) < 0.01
			and range(8).all(func(gain: int) -> bool: return absf(rolled.get(gain, 0) / float(count) - odds.gains.get(gain, 0.0)) < 0.015),
			"고정 %d개, 절대성공 %d면일 때 굴린 비율 %s가 보인 확률 %s와 같음" % [locked.size(), case[1], rolled, odds.gains])
		_free(forge)
	var shown: ForgeRules = _forge([])
	shown.party[0].weapon = _sword(shown, {"attack_bonus": 3, "damage_bonus": 3})
	shown.party[0].absolute_faces = {CombatUnit.Ability.STRENGTH: 3}
	var screen: ForgeScreen = await _open(shown)
	var texts: Array = _button(screen, "Roller_0").find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(texts.slice(-6) == ["파손", "5%", "유지", "80%", "성공", "15%"], "주사위 카드도 절대성공면을 셈: %s" % [texts])
	_close(screen, shown)


## 시작 주사위의 힘 d8은 총점 3까지 나오고, d4는 숫자가 3을 넘지 못해 늘 0점이다(#1222).
func _test_starting_dice() -> void:
	var best: Array[int] = []
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE]:
		best.append(ForgeRules.total_of(CombatChecks.highest_value(CombatUnitDefinitions.for_unit(kind, true)["abilities"][CombatUnit.Ability.STRENGTH])))
	_check(best == [3, 0, 0], "시작 힘 주사위로 얻는 가장 높은 총점: %s" % [best])


func _test_totals() -> void:
	var expected: Array[int] = [0, 0, 0, 1, 1, 2, 2, 2, 3, 3, 4, 4, 4, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6]
	for value: int in range(1, 25):
		_check(ForgeRules.total_of(value) == expected[value - 1], "눈 %d의 총점은 %d" % [value, expected[value - 1]])


## d20의 면 9는 눈 13이고 총점 4다. 첫째가 받은 몫의 나머지를 둘째가 받고, 3을 넘은 몫은 사라진다.
func _test_split_and_cap() -> void:
	var forge: ForgeRules = _forge([9, 1, 13, 6], [20, 4, 20, 6])
	forge.loot.bag.append(_sword(forge))
	var saves: Array[int] = [0]
	forge.committed.connect(func() -> void: saves[0] += 1)
	var roll: ForgeRules.Roll = forge.refine("bag", 0, 0)
	_check(roll.face == 9 and roll.value == 13 and roll.sides == 20 and not roll.broken and roll.enhance == {"attack_bonus": 1, "damage_bonus": 3},
		"총점 4를 1과 3으로 나눔")
	_check(forge.loot.gold == 20 and forge.loot.refining_stones == 3 and saves[0] == 1, "굴리는 순간 비용을 내고 저장을 알림")
	_check(not forge.loot.bag[0].has("enhance"), "고르기 전에는 장비가 그대로")
	_check(forge.refine("bag", 0, 0) == null and forge.dismantle("bag", 0) == 0 and forge.loot.gold == 20,
		"고르기를 기다리는 동안 다른 재련과 분해를 하지 않음")
	forge.resolve(true)
	_check(forge.loot.bag[0]["enhance"] == {"attack_bonus": 1, "damage_bonus": 3} and forge.pending.is_empty() and saves[0] == 2,
		"새 결과를 받으면 장비에 붙음")
	roll = forge.refine("bag", 0, 0)
	_check(roll.enhance == {"attack_bonus": 3, "damage_bonus": 0}, "한 수치는 3을 넘지 않고 넘친 몫은 사라짐")
	forge.resolve(false)
	_check(forge.loot.bag[0]["enhance"] == {"attack_bonus": 1, "damage_bonus": 3} and forge.loot.gold == 0
		and forge.loot.refining_stones == 0, "이전 상태를 유지해도 비용은 돌려받지 않음")
	_free(forge)


func _test_locks() -> void:
	var forge: ForgeRules = _forge([6, 3], [20, 3])
	forge.loot.bag.append(_sword(forge, {"attack_bonus": 1, "damage_bonus": 2}))
	_check(forge.refine("bag", 0, 0, WEAPON_STATS) == null and forge.loot.gold == 40, "모든 수치를 고정하면 재련하지 않음")
	var roll: ForgeRules.Roll = forge.refine("bag", 0, 0, ["attack_bonus"] as Array[String])
	_check(roll.enhance == {"attack_bonus": 1, "damage_bonus": 0}, "고정한 수치는 그대로고 그 몫 3점은 버림")
	forge.resolve(true)
	_check(forge.loot.bag[0]["enhance"] == {"attack_bonus": 1}, "새 값이 이전보다 낮아질 수 있음")
	_free(forge)


func _test_break() -> void:
	var forge: ForgeRules = _forge([1, 1], [20, 4])
	forge.party[0].weapon = _sword(forge, {"attack_bonus": 3, "damage_bonus": 3})
	var roll: ForgeRules.Roll = forge.refine("weapon", 0, 0, ["attack_bonus"] as Array[String])
	_check(roll.broken and roll.enhance.is_empty() and forge.party[0].weapon.is_empty() and forge.pending.is_empty(),
		"절대실패면 고정해도 장비가 사라지고 고를 것이 없음")
	_check(forge.loot.gold == 20 and forge.loot.refining_stones == 3, "부서져도 비용은 냄")
	forge.loot.bag.assign([forge.loot.make_item("healing_potion"), _sword(forge), forge.loot.make_item("oil_bottle")])
	forge.refine("bag", 1, 1)
	_check(forge.loot.bag.map(func(item: Dictionary) -> String: return item.id) == ["healing_potion", "oil_bottle"],
		"가방에서는 부서진 장비만 빠짐")
	_free(forge)


## 절대성공면을 3개로 강화한 d20의 면 18~20. 고정하지 않은 수치는 +3, 무작위 하나는 +4가 되고 비용을 돌려받는다.
func _test_absolute_success() -> void:
	var forge: ForgeRules = _forge([18, 2, 20, 1], [20, 2, 20, 2])
	forge.party[0].absolute_faces[CombatUnit.Ability.STRENGTH] = 3
	forge.loot.bag.append(_sword(forge, {"attack_bonus": 1}))
	var roll: ForgeRules.Roll = forge.refine("bag", 0, 0)
	_check(roll.kind == CombatChecks.Face.ABSOLUTE_SUCCESS and roll.enhance == {"attack_bonus": 3, "damage_bonus": 4},
		"절대성공은 모두 +3이고 무작위 하나는 +4")
	_check(forge.loot.gold == 40 and forge.loot.refining_stones == 6, "절대성공은 비용을 돌려받음")
	forge.resolve(false)
	_check(forge.loot.bag[0]["enhance"] == {"attack_bonus": 1} and forge.loot.gold == 40, "유지해도 돌려받은 비용은 그대로")
	roll = forge.refine("bag", 0, 0, ["attack_bonus"] as Array[String])
	_check(roll.enhance == {"attack_bonus": 1, "damage_bonus": 3}, "고정한 수치가 뽑히면 +4는 사라짐")
	_free(forge)


## 수치가 하나뿐인 지하수의 인도자는 총점 전부를 받고 +3에서 멈춘다.
func _test_single_stat() -> void:
	var forge: ForgeRules = _forge([12, 4, 19, 1], [20, 4, 20, 1])
	forge.loot.bag.append(forge.loot.make_item("groundwater_guide", {"attack_bonus": 5}))
	_check(forge.loot.enhanceable_stats(forge.loot.bag[0]) == (["attack_bonus"] as Array[String]), "있는 수치만 올림")
	_check(forge.refine("bag", 0, 0).enhance == {"attack_bonus": 3}, "총점 6이 +3에서 멈춤")
	forge.resolve(true)
	var roll: ForgeRules.Roll = forge.refine("bag", 0, 1)
	_check(roll.sides == 4 and roll.enhance == {"attack_bonus": 0}, "고른 캐릭터의 힘 주사위를 굴림. d4는 가장 높은 눈 3도 0점")
	forge.resolve(false)
	forge.loot.gold = 20
	forge.loot.refining_stones = 3
	forge.party[0].absolute_faces[CombatUnit.Ability.STRENGTH] = 3
	_check(forge.refine("bag", 0, 0).enhance == {"attack_bonus": 4}, "하나뿐인 수치도 절대성공이면 +4")
	_free(forge)


func _test_blockers() -> void:
	var forge: ForgeRules = _forge([])
	var loot: CombatLoot = forge.loot
	loot.bag.assign([_sword(forge), loot.make_item("healing_potion"), loot.make_item("ninth_life")])
	forge.party[0].armor = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	_check(forge.gear_slots() == ([["armor", 0], ["bag", 0], ["bag", 2]] as Array[Array]), "착용 장비와 가방 장비만 보이고 물약은 빠짐")
	for index: int in [1, 2]:
		_check(forge.refine("bag", index, 0) == null, "물약과 네 수치가 없는 아홉 번째 목숨은 재련하지 않음")
	_check(forge.refine("bag", 9, 0) == null and forge.refine("weapon", 0, 0) == null, "빈 자리는 재련하지 않음")
	forge.party[0].hit_points = 0
	_check(forge.rollers() == ([1] as Array[int]) and forge.refine("bag", 0, 0) == null,
		"쓰러진 캐릭터의 주사위는 굴리지 않음")
	loot.gold = 19
	_check(forge.refine("bag", 0, 1) == null and loot.refining_stones == 6, "골드가 모자라면 아무것도 쓰지 않음")
	loot.gold = 20
	loot.refining_stones = 2
	_check(forge.refine("bag", 0, 1) == null and loot.gold == 20, "재련석이 모자라면 아무것도 쓰지 않음")
	_free(forge)


## 최대 HP는 1점에 2씩 오른다. 착용 중에 오르거나 부서져도 잃은 HP는 그대로다.
func _test_worn_armor_hit_points() -> void:
	var forge: ForgeRules = _forge([6, 1, 1], [20, 3, 20])
	var warrior: CombatUnit = forge.party[0]
	var bare: int = warrior.get_max_hit_points()
	var bare_defense: int = warrior.get_armor_class()
	warrior.armor = forge.loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 4})
	warrior.hit_points -= 5
	forge.refine("armor", 0, 0)
	forge.resolve(true)
	_check(warrior.get_max_hit_points() == bare + 4 + 4 and warrior.hit_points == bare + 8 - 5 and warrior.get_armor_class() == bare_defense + 2 + 1,
		"방어 +1, 최대 HP 2점은 +4이고 잃은 HP 5는 그대로")
	forge.refine("armor", 0, 0)
	_check(warrior.armor.is_empty() and warrior.get_max_hit_points() == bare and warrior.hit_points == bare - 5,
		"입은 갑옷이 부서지면 최대 HP가 돌아가고 잃은 HP는 그대로")
	warrior.hit_points = 0
	warrior.armor = forge.loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 4})
	_check(forge.dismantle("armor", 0) == 2 and warrior.hit_points == 0, "쓰러진 캐릭터의 장비를 분해해도 되살아나지 않음")
	_free(forge)


func _test_dismantle() -> void:
	var forge: ForgeRules = _forge([])
	var loot: CombatLoot = forge.loot
	loot.refining_stones = 0
	loot.bag.assign([
		loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 3}),
		loot.make_item("shortbow", {"attack_bonus": 3, "damage_bonus": 4}, 2),
		loot.make_item("trial_armor", {"defense_bonus": 5, "max_hit_points": 9}, 3),
		loot.make_item("ninth_life", {"used": 1}),
		loot.make_item("healing_potion"),
	])
	_check(forge.dismantle("bag", 4) == 0 and loot.bag.size() == 5, "물약은 분해하지 않음")
	for stones: int in [2, 3, 4, 8]:
		_check(forge.dismantle("bag", 0) == stones, "1·2·3막 일반 장비와 유니크의 재련석 %d" % stones)
	_check(loot.refining_stones == 17 and loot.bag.size() == 1, "얻은 재련석을 더하고 장비는 사라짐")
	forge.party[1].weapon = loot.make_item("shortbow", {"attack_bonus": 6, "damage_bonus": 9}, 3)
	_check(forge.dismantle("weapon", 1) == 4 and forge.party[1].weapon.is_empty(), "착용 중인 장비도 분해함")
	_free(forge)


## 부서지거나 분해한 유니크도 이번 런에 얻은 것이라 거점이 다시 내놓지 않는다(#1169).
func _test_unique_once_a_run() -> void:
	# 유니크 후보는 직업의 시작 주사위로 고른다.
	MonsterBaseline.use_starting_dice()
	var forge: ForgeRules = _forge([1], [8])
	var loot: CombatLoot = forge.loot
	loot.earn_item(loot.make_item("nolbu_granary", {"defense_bonus": 1, "max_hit_points": 2}))
	loot.earn_item(loot.make_item("ninth_life", {"used": 0}))
	forge.party[0].armor = loot.bag.pop_front()
	_check(forge.refine("armor", 0, 0).broken and forge.party[0].armor.is_empty() and forge.dismantle("bag", 0) == 8
		and loot.bag.is_empty(), "유니크가 하나는 부서지고 하나는 분해됨")
	var left: Array[String] = loot.unique_candidates(forge.party)
	_check(loot.earned_uniques == ["nolbu_granary", "ninth_life"] and not left.is_empty()
		and not left.has("nolbu_granary") and not left.has("ninth_life"), "손에 없어도 기록에 남아 후보에서 빠짐")
	_free(forge)
	MonsterBaseline.use_grown_dice()


func _test_item_data() -> void:
	var forge: ForgeRules = _forge([])
	var loot: CombatLoot = forge.loot
	var item: Dictionary = _sword(forge, {"attack_bonus": 3, "damage_bonus": 0})
	_check(item["enhance"] == {"attack_bonus": 3} and loot.is_valid_item(item) and loot.is_valid_equipment(item, "weapon"), "강화한 장비를 저장으로 받아들임")
	_check(loot.describe(item) == "철검 · 명중 +8(강화 +3) · 피해 +7", "설명은 합계와 강화분을 보임: " + loot.describe(item))
	_check(CombatLoot.total_stats(item) == {"attack_bonus": 8, "damage_bonus": 7} and item["stats"]["attack_bonus"] == 5, "기본 수치는 그대로 둠")
	forge.party[0].weapon = item
	_check(forge.party[0].get_attack_bonus() == 8 and forge.party[0].get_damage_bonus() == 7, "강화가 전투 수치에 더해짐")
	# 유니크의 고유 효과와 선택형 설정값은 그대로다.
	var honor: Dictionary = loot.make_item("honor_recovery", {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 6})
	_check(loot.enhanceable_stats(honor) == WEAPON_STATS
		and loot.effect_description_of(CombatLoot.with_enhancement(honor, {"attack_bonus": 3})) == loot.effect_description_of(honor),
		"유니크는 네 수치만 올리고 효과 설명은 그대로")
	# 지금은 능력치 가감이 있는 장비가 없어 방어구에 하나 넣은 데이터로 본다.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CombatLoot.DATA_PATH))
	for entry: Dictionary in data["items"]:
		if entry["id"] == "trial_armor":
			entry["stats"]["will_modifier"] = [[1, 1], [1, 1], [1, 1]]
	var modified: CombatLoot = CombatLoot.new(data)
	var willful: Dictionary = modified.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2, "will_modifier": 1})
	_check(modified.enhanceable_stats(willful) == (["defense_bonus", "max_hit_points"] as Array[String]), "능력치 가감은 올리지 않음")
	for broken: Variant in [{}, {"attack_bonus": 0}, {"attack_bonus": 5}, {"attack_bonus": 1.0}, {"defense_bonus": 1}, {1: 1}, "x"]:
		var bad: Dictionary = _sword(forge)
		bad["enhance"] = broken
		_check(not loot.is_valid_item(bad), "맞지 않는 강화 칸을 거부함: %s" % [broken])
	var potion: Dictionary = loot.make_item("healing_potion")
	potion["enhance"] = {"attack_bonus": 1}
	var life: Dictionary = loot.make_item("ninth_life")
	life["enhance"] = {"max_hit_points": 1}
	_check(not loot.is_valid_item(potion) and not loot.is_valid_item(life), "올릴 수 없는 아이템의 강화를 거부함")
	_free(forge)


## 값을 치르고 고르기를 기다리는 결과는 저장을 지나도 그대로 남는다.
func _test_pending_state() -> void:
	var forge: ForgeRules = _forge([6, 1], [20, 3])
	var loot: CombatLoot = forge.loot
	loot.bag.assign([_sword(forge), loot.make_item("healing_potion")])
	forge.party[0].weapon = _sword(forge)
	_check(forge.save_state().is_empty() and forge.is_valid_state({}, loot, 1, []), "굴리지 않은 방문은 저장할 것이 없음")
	forge.refine("bag", 0, 0)
	var saved: Dictionary = forge.save_state()
	_check(saved == {"pending": {"place": "bag", "index": 0, "enhance": {"attack_bonus": 1, "damage_bonus": 2}}}, "고르기를 저장함")
	var units: Array = forge.party.map(func(unit: CombatUnit) -> Dictionary: return {"weapon": unit.weapon, "armor": unit.armor})
	var resumed: ForgeRules = ForgeRules.new()
	_check(resumed.is_valid_state(saved, loot, 1, units), "저장한 고르기를 받아들임")
	resumed.enter(loot, forge.party, ScriptedDice.new([]), 1)
	resumed.load_state(saved)
	resumed.resolve(true)
	_check(loot.bag[0]["enhance"] == {"attack_bonus": 1, "damage_bonus": 2} and loot.gold == 20, "이어서 받으면 같은 결과이고 값을 다시 내지 않음")
	var worn: Dictionary = {"place": "weapon", "index": 0, "enhance": {"attack_bonus": 0, "damage_bonus": 0}}
	_check(forge.is_valid_state({"pending": worn}, loot, 1, units), "0점뿐인 결과도 받아들임")
	for change: Dictionary in [{"index": 1}, {"index": 2}, {"index": -1}, {"index": 0.0}, {"place": "armor"}, {"place": "belt"}, {"place": 3},
			{"place": "bag", "index": 12}, {"enhance": {}}, {"enhance": null}, {"enhance": {"attack_bonus": 5, "damage_bonus": 0}},
			{"enhance": {"attack_bonus": -1, "damage_bonus": 0}}, {"enhance": {"attack_bonus": 1.0, "damage_bonus": 0}},
			{"enhance": {"attack_bonus": 1, "defense_bonus": 0}}, {"more": 1}]:
		_check(not forge.is_valid_state({"pending": worn.merged(change, true)}, loot, 1, units), "맞지 않는 고르기 저장을 거부함: %s" % [change])
	for broken: Dictionary in [{"pending": null}, {"pending": {}}, {"other": worn}, {"pending": worn, "other": 1}]:
		_check(not forge.is_valid_state(broken, loot, 1, units), "모양이 다른 저장을 거부함: %s" % [broken])
	resumed.load_state({"pending": {"place": "bag", "index": 1, "enhance": {"attack_bonus": 1, "damage_bonus": 0}}})
	_check(resumed.pending.is_empty(), "가방의 다른 물건을 가리키는 고르기는 버림")
	_free(forge)


## 수치표는 강화를 더한 실제 수치끼리 견주고, 강화의 몫을 따로 적는다.
func _test_comparison() -> void:
	var forge: ForgeRules = _forge([])
	var unit: CombatUnit = forge.party[0]
	var plain: Dictionary = _sword(forge)
	var refined: Dictionary = _sword(forge, {"attack_bonus": 3})
	unit.weapon = plain
	_check(_shown(forge.loot, unit, refined) == ["+8 ▲3 강화 3", "+7 = 강화 0"], "강화한 무기로 바꾸면 오른 수치와 강화의 몫이 보임: %s" % [_shown(forge.loot, unit, refined)])
	unit.weapon = refined
	_check(_shown(forge.loot, unit, plain) == ["+5 ▼3 강화 0", "+7 = 강화 0"], "강화하지 않은 무기로 바꾸면 내린 수치가 보임: %s" % [_shown(forge.loot, unit, plain)])
	_check(_shown(forge.loot, unit, refined.duplicate(true)) == ["+8 = 강화 3", "+7 = 강화 0"], "같은 강화끼리는 변화 없음")
	unit.armor = forge.loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	_check(_shown(forge.loot, unit, CombatLoot.with_enhancement(unit.armor, {"max_hit_points": 2})) == ["+1 = 강화 0", "+6 ▲4 강화 4"], "최대 HP는 강화 1점에 2씩 견줌")
	unit.weapon = {}
	unit.armor = {}
	_free(forge)


func _shown(loot: CombatLoot, unit: CombatUnit, item: Dictionary) -> Array:
	var units: Array[CombatUnit] = [unit]
	return ItemComparison.rows(loot, item, units).map(func(row: ItemComparison.Row) -> String:
		return "%s %s 강화 %d" % [row.value, row.changes[0], row.bonus])


## 화면을 열고 두 프레임 기다린다.
func _open(forge: ForgeRules, window: Vector2i = Vector2i(1280, 720)) -> ForgeScreen:
	root.size = window
	var screen: ForgeScreen = ForgeScreen.new()
	screen.open(forge)
	root.add_child(screen)
	await process_frame
	await process_frame
	return screen


func _button(screen: ForgeScreen, node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _close(screen: ForgeScreen, forge: ForgeRules) -> void:
	screen.free()
	_free(forge)


func _wait_roll(screen: ForgeScreen) -> void:
	var limit: int = Time.get_ticks_msec() + 5000
	while screen.locked and Time.get_ticks_msec() < limit:
		await process_frame
	_check(not screen.locked, "주사위가 멈춤")


func _test_screen_refine() -> void:
	var forge: ForgeRules = _forge([6, 1], [20, 3])
	forge.party[0].weapon = _sword(forge, {"attack_bonus": 2})
	forge.party[0].armor = forge.loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	var screen: ForgeScreen = await _open(forge)
	var lefts: Array[int] = [0]
	screen.left.connect(func() -> void: lefts[0] += 1)
	_check(screen.selected == "Gear_weapon_0" and root.gui_get_focus_owner() == _button(screen, "Gear_weapon_0"),
		"열자마자 재련할 수 있는 첫 장비를 고르고 포커스는 나가기가 아님")
	_check(screen.roller == 0 and _button(screen, "Roller_0").button_pressed, "가장 큰 힘 주사위를 먼저 고름")
	_button(screen, "Hold_attack_bonus").button_pressed = true
	_check(screen.held == (["attack_bonus"] as Array[String]) and _button(screen, "Hold_attack_bonus").button_pressed, "수치를 고정함")
	_button(screen, "Hold_damage_bonus").button_pressed = true
	_check(screen.held == (["damage_bonus"] as Array[String]) and not _button(screen, "Hold_attack_bonus").button_pressed,
		"다른 수치를 고정하면 앞의 고정이 풀림")
	_button(screen, "Refine").pressed.emit()
	_check(screen.locked and forge.loot.gold == 20 and forge.pending.enhance == {"attack_bonus": 1, "damage_bonus": 0},
		"누른 순간 결과가 정해지고 주사위가 구름")
	screen.leave_button.pressed.emit()
	screen.resolve(true)
	screen.request_dismantle()
	_button(screen, "Gear_armor_0").button_pressed = true
	_button(screen, "Gear_armor_0").pressed.emit()
	_check(lefts[0] == 0 and not forge.pending.is_empty() and not screen.dismantle_dialog.visible and _button(screen, "Take") == null
		and _button(screen, "Gear_weapon_0").button_pressed and not _button(screen, "Gear_armor_0").button_pressed,
		"구르는 동안에는 고르기도 나가기도 분해도 하지 않음")
	_check(screen.leave_button.disabled and screen.leave_button.tooltip_text.is_empty(), "구르는 동안에는 결과를 고르라고 하지 않음")
	await _wait_roll(screen)
	_check(screen.leave_button.disabled and root.gui_get_focus_owner() == _button(screen, "Gear_weapon_0"),
		"결과를 고르기 전에는 나갈 수 없고, 연속 Enter로 결과를 받지 않게 포커스는 장비 칸에 둠")
	_button(screen, "Take").pressed.emit()
	_check(forge.party[0].weapon["enhance"] == {"attack_bonus": 1} and not screen.leave_button.disabled and _button(screen, "Refine") != null,
		"새 수치를 받으면 다시 재련할 수 있음")
	screen.leave_button.pressed.emit()
	_check(lefts[0] == 1, "나가기")
	_close(screen, forge)


## 구르는 동안 연 일시정지 메뉴의 포커스를 뺏지 않고, 닫으면 장비 칸으로 돌아온다.
func _test_screen_pause() -> void:
	var forge: ForgeRules = _forge([2, 1], [20, 2])
	forge.party[0].weapon = _sword(forge)
	var screen: ForgeScreen = await _open(forge)
	var menu: Button = Button.new()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(menu)
	screen.refine()
	paused = true
	menu.grab_focus()
	var limit: int = Time.get_ticks_msec() + int(CombatDiceRollView.TUMBLE_TIME * 1000.0) + 500
	while Time.get_ticks_msec() < limit:
		await process_frame
	_check(screen.locked and root.gui_get_focus_owner() == menu, "메뉴를 연 동안 주사위도 멈추고 포커스는 메뉴에 남음")
	menu.free()
	paused = false
	await _wait_roll(screen)
	_check(root.gui_get_focus_owner() == _button(screen, "Gear_weapon_0"), "메뉴를 닫으면 장비 칸에 포커스가 돌아옴")
	_check(screen.work.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "d%d" % screen.last_roll.sides),
		"굴린 주사위의 면 수가 결과에 남음")
	_close(screen, forge)


## 결과 화면은 결과의 이름과, 이전 수치와 새 수치의 차이를 보인다. 강화가 줄면 주사위도 실패로 보인다.
func _test_screen_result() -> void:
	var forge: ForgeRules = _forge([9, 3, 9, 4], [20, 4, 20, 4])
	forge.party[0].weapon = _sword(forge, {"attack_bonus": 3, "damage_bonus": 3})
	var screen: ForgeScreen = await _open(forge)
	_check(not _words(screen.detail).any(func(text: String) -> bool: return "+6" in text), "두 수치의 강화를 더한 수를 적지 않음")
	_button(screen, "Hold_attack_bonus").button_pressed = true
	_heard.clear()
	screen.refine()
	_check(_words(screen.work).has("이전 수치") and not _words(screen.work).has("새 수치"), "구르는 동안에는 이전 수치만 보임")
	await _wait_roll(screen)
	var shown: Array = _words(screen.work)
	_check(shown.has("유지") and shown.count("잠금") == 1, "더 낫지 않으면 유지로 알리고 고정한 수치를 표시: %s" % [shown])
	_check(_accented(screen) == ["Keep"], "더 낫지 않으면 유지 버튼이 두드러짐")
	_check(_words(_button(screen, "Keep").get_parent()) == ["이전 수치", "명중", "+8", "피해", "+10"]
		and _words(_button(screen, "Take").get_parent()) == ["새 수치", "명중", "+8", "잠금", "피해", "+8", "▼2"],
		"이전 수치와 새 수치를 나란히 견줌: %s" % [shown])
	_check(_die_picture(screen) == DiceArt.resting(20, "failure"), "강화가 줄면 주사위도 실패 그림")
	_check(_heard_only(CombatDiceRollView.FAILURE_SOUND), "유지는 주사위의 실패음")
	_button(screen, "Take").pressed.emit()
	screen.held.clear()
	screen.refresh()
	screen.refine()
	await _wait_roll(screen)
	shown = _words(screen.work)
	_check(shown.has("유지") and not shown.has("잠금"), "고정하지 않은 수치에는 표시가 없음: %s" % [shown])
	_close(screen, forge)
	# 강화가 없던 장비는 +1만 받아도 성공이다.
	forge = _forge([9, 2], [20, 4])
	forge.party[0].weapon = _sword(forge)
	screen = await _open(forge)
	_heard.clear()
	screen.refine()
	await _wait_roll(screen)
	_check(_heard_only(ForgeScreen.SUCCESS_SOUND), "성공은 주사위 소리와 겹치지 않는 대장간 소리")
	_check(screen.get_children().any(func(node: Node) -> bool: return node is AudioStreamPlayer and (node as AudioStreamPlayer).playing),
		"결과를 다시 그린 뒤에도 소리가 이어지고, 화면과 함께 지워짐")
	_check(_die_picture(screen) == DiceArt.resting(20, "success"), "강화가 늘면 주사위도 성공 그림")
	_check(_words(screen.work).has("성공"), "굴리기 전에 본 이름으로 결과를 알림: %s" % [_words(screen.work)])
	_check(_accented(screen) == ["Take"], "더 나으면 받기 버튼이 두드러짐")
	_close(screen, forge)
	# 합은 같고 받는 수치만 바뀌면 유지로 센다.
	forge = _forge([2, 1], [20, 2])
	forge.party[0].weapon = _sword(forge, {"attack_bonus": 2})
	screen = await _open(forge)
	screen.refine()
	await _wait_roll(screen)
	_check(_words(screen.work).has("유지") and _words(_button(screen, "Take").get_parent()) == ["새 수치", "명중", "+6", "▼1", "피해", "+8", "▲1"],
		"하나는 오르고 하나는 내린 결과: %s" % [_words(screen.work)])
	_close(screen, forge)
	# 똑같은 두 벌 가운데 고르게 하지 않는다.
	forge = _forge([2, 1], [20, 2])
	forge.party[0].weapon = _sword(forge, {"attack_bonus": 1, "damage_bonus": 1})
	screen = await _open(forge)
	screen.refine()
	await _wait_roll(screen)
	_check(_button(screen, "Take") == null and _words(_button(screen, "Keep").get_parent()).has("변화 없음") and (_button(screen, "Keep") as Button).text == "확인",
		"수치가 그대로면 확인 하나만: %s" % [_words(screen.work)])
	_button(screen, "Keep").pressed.emit()
	_check(forge.pending.is_empty() and not screen.leave_button.disabled, "확인하면 다시 재련하거나 나갈 수 있음")
	_close(screen, forge)
	# 최대 HP는 1점에 2씩 오른다. 두 칸의 수치는 실제 값으로 적는다.
	forge = _forge([13, 1], [20, 6])
	forge.party[0].armor = forge.loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	screen = await _open(forge)
	screen.refine()
	await _wait_roll(screen)
	_check(_words(_button(screen, "Take").get_parent()) == ["새 수치", "방어", "+2", "▲1", "최대 HP", "+8", "▲6"], "최대 HP는 1점에 2씩 오른 실제 값")
	_close(screen, forge)
	# 절대성공은 합이 그대로여도 성공이다.
	forge = _forge([20, 2], [20, 2])
	forge.party[0].absolute_faces = {CombatUnit.Ability.STRENGTH: 1}
	forge.party[0].weapon = _sword(forge, {"attack_bonus": 3, "damage_bonus": 4})
	screen = await _open(forge)
	_heard.clear()
	screen.refine()
	await _wait_roll(screen)
	_check(_heard_only(ForgeScreen.SUCCESS_SOUND), "절대성공도 재련에서는 대장간 소리 하나")
	_check(_die_picture(screen) == DiceArt.resting(20, "absolute_success"), "절대성공은 늘 성공 그림")
	_check(_words(screen.work).slice(2, 7) == ["d20", "절대성공", "비용 환급", "+3", "+20"], "돌려받은 비용을 그림과 수로 보임: %s" % [_words(screen.work)])
	_close(screen, forge)


## 주사위 카드는 파손, 유지, 성공의 확률을 적는다. 고정한 수치의 강화는 견주지 않는다. 셋을 더하면 100이다.
func _test_screen_fates() -> void:
	for case: Array in [[{}, false, ["5%", "0%", "95%"]], [{"attack_bonus": 1, "damage_bonus": 1}, false, ["5%", "15%", "80%"]],
			[{"attack_bonus": 3, "damage_bonus": 3}, false, ["5%", "95%", "0%"]], [{"attack_bonus": 4}, true, ["5%", "19%", "76%"]]]:
		var forge: ForgeRules = _forge([])
		forge.party[0].weapon = _sword(forge, case[0])
		var screen: ForgeScreen = await _open(forge)
		_button(screen, "Hold_attack_bonus").button_pressed = case[1]
		var shown: Array = _words(_button(screen, "Roller_0")).slice(-6)
		var pips: Array = screen.work.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is ForgeMarks.Pips)
		_check(pips.map(func(pip: ForgeMarks.Pips) -> int: return pip.points) == ([] if case[0].is_empty() else [case[0].get("attack_bonus", 0), case[0].get("damage_bonus", 0)]), "강화만큼 칸을 채우고, 강화한 적이 없으면 칸도 없음: %s" % [case[0]])
		_check([shown[1], shown[3], shown[5]] == case[2], "지금 강화와 견준 확률: %s %s" % [case, shown])
		_close(screen, forge)
	# 수치 하나, 하나를 고정한 때, 절대성공면이 있을 때도 셋을 더하면 100이고 띠의 칸을 더하면 띠의 폭이다.
	for sides: int in [4, 6, 8, 10, 12, 20]:
		for stats: Array in [[1, 1], [2, 1], [2, 2]]:
			for absolutes: int in range(3):
				for now: int in range(8):
					var percents: Array[int] = ForgeScreen._fate_percents(ForgeRules.odds(sides, stats[0], stats[1], absolutes), now)
					var parts: Array[float] = ForgeMarks.FateBar.widths(percents, 109.0)
					var filled: int = parts.size() - parts.count(0.0)
					_check(percents.min() >= 0 and percents[0] + percents[1] + percents[2] == 100
						and range(3).all(func(fate: int) -> bool: return parts[fate] >= ForgeMarks.FateBar.NARROWEST if percents[fate] > 0 else parts[fate] == 0.0)
						and parts[0] + parts[1] + parts[2] + filled - 1 == 109.0,
						"d%d, 수치 %s, 절대성공 %d면, 지금 강화 %d의 확률과 띠: %s %s" % [sides, stats, absolutes, now, percents, parts])
	# 작은 주사위의 설명은 두 수치가 나눠 받는 것을 알린다.
	var small: ForgeRules = _forge([])
	small.party[1].free()
	small.party[1] = _unit(CombatUnit.Kind.ARCHER)
	small.party[0].weapon = _sword(small)
	var opened: ForgeScreen = await _open(small)
	var tip: String = _button(opened, "Roller_1").tooltip_text
	_check("명중 +2, 피해 +2" in tip and "무작위" in tip, "d6의 가장 높은 강화: %s" % tip)
	# 떠 있는 설명은 분해 버튼이나 경고를 가리므로, 고른 주사위의 설명을 아래 칸에 둔다.
	var limits: Callable = func() -> String: return (opened.detail.find_child("Limits", true, false) as Label).text
	var first: String = limits.call()
	(_button(opened, "Roller_1") as Button).button_pressed = true
	(_button(opened, "Roller_1") as Button).pressed.emit()
	_check(first != limits.call() and limits.call() == tip.trim_prefix(tip.get_slice("\n", 0) + "\n"), "고른 주사위의 최대 강화가 아래 칸에 보임: %s" % limits.call())
	_check(opened.tooltip.shown_elsewhere.call(_button(opened, "Roller_1")), "주사위 카드는 떠 있는 설명을 띄우지 않음")
	_button(opened, "Hold_attack_bonus").button_pressed = true
	tip = _button(opened, "Roller_1").tooltip_text
	_check("명중" not in tip and "피해 +2" in tip and "잠근 수치에 나온 강화는 버림" in tip, "고정했을 때의 설명: %s" % tip)
	_check(limits.call() in tip, "고정하면 아래 칸의 설명도 바뀜: %s" % limits.call())
	small.party[0].free()
	small.party[0] = _unit(CombatUnit.Kind.MAGE)
	small.party[0].weapon = _sword(small)
	opened.refresh()
	_check(_button(opened, "Roller_0").tooltip_text == "마법사의 힘 d4\n강화 없음", "d4는 강화가 없다고만 알림: %s" % _button(opened, "Roller_0").tooltip_text)
	small.party[0].absolute_faces = {CombatUnit.Ability.STRENGTH: 1}
	opened.refresh()
	_check(_button(opened, "Roller_0").tooltip_text.ends_with("절대성공 면 1개: 피해 +3 이상, 비용 환급"), "고정하지 않은 수치의 절대성공 값: %s" % _button(opened, "Roller_0").tooltip_text)
	_check((_button(opened, "Hold_attack_bonus") as Button).text == "잠금 중", "고정한 버튼은 글도 바뀜")
	_close(opened, small)


## 금색으로 두드러진 고르기 버튼.
func _accented(screen: ForgeScreen) -> Array:
	return ["Keep", "Take"].filter(func(button: String) -> bool: return _button(screen, button).theme_type_variation == &"AccentButton")


func _words(top: Node) -> Array:
	return top.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _die_picture(screen: ForgeScreen) -> Texture2D:
	return screen.die.get("_texture") as Texture2D


func _test_screen_break() -> void:
	var forge: ForgeRules = _forge([1], [20])
	forge.party[0].weapon = _sword(forge)
	forge.loot.bag.append(_sword(forge))
	var screen: ForgeScreen = await _open(forge)
	_heard.clear()
	_button(screen, "Refine").pressed.emit()
	_check(forge.party[0].weapon.is_empty() and _button(screen, "Gear_weapon_0") != null, "주사위가 멈출 때까지는 부서진 것을 알리지 않음")
	await _wait_roll(screen)
	_check(_heard_only(ForgeScreen.BREAK_SOUND), "파손은 부러지는 소리 하나")
	_check(_button(screen, "Gear_weapon_0") == null and _button(screen, "Take") == null and _button(screen, "Refine") == null
		and not screen.leave_button.disabled and root.gui_get_focus_owner() == _button(screen, "Gear_bag_0"),
		"부서지면 칸이 비고 고를 것이 없으며 포커스는 다음 장비에 감")
	_check(_words(screen.work).slice(-2) == ["파손", forge.loot.name_of(forge.loot.bag[0])], "무엇이 부서졌는지 보임: %s" % [_words(screen.work)])
	_button(screen, "Gear_bag_0").pressed.emit()
	_check(_button(screen, "Refine") != null and screen.last_roll == null, "다음 장비를 고르면 다시 재련할 수 있음")
	_close(screen, forge)


func _test_screen_dismantle() -> void:
	var forge: ForgeRules = _forge([])
	var loot: CombatLoot = forge.loot
	loot.refining_stones = 0
	forge.party[0].weapon = _sword(forge)
	loot.bag.assign([loot.make_item("healing_potion"), _sword(forge), loot.make_item("ninth_life")])
	var screen: ForgeScreen = await _open(forge)
	_check(screen.selected == "Gear_bag_1" and _button(screen, "Refine").disabled, "재련석이 없으면 착용 장비보다 가방 장비를 먼저 고름")
	_check(_words(_button(screen, "Refine")) == ["재련", "0/%d" % ForgeRules.STONE_COST, str(ForgeRules.GOLD_COST)]
		and "분해" in _button(screen, "Refine").tooltip_text, "모자란 값은 재련 버튼 안에 가진 수와 함께 보이고 얻는 법은 호버 설명에 있음")
	_button(screen, "Dismantle").pressed.emit()
	_check(screen.dismantle_dialog.visible and loot.bag.size() == 3 and screen.dismantle_dialog.get_cancel_button().has_focus(),
		"분해는 되묻고 돌아가기를 먼저 고름")
	screen.dismantle_dialog.canceled.emit()
	_check(loot.bag.size() == 3 and not screen.dismantle_dialog.visible, "돌아가면 그대로임")
	_button(screen, "Dismantle").pressed.emit()
	screen.dismantle_dialog.confirmed.emit()
	_check(loot.bag.size() == 2 and loot.refining_stones == 2 and screen.selected == "Gear_bag_1", "분해하고 당겨진 다음 장비를 고름")
	_check(_button(screen, "Refine") == null and _button(screen, "Dismantle") != null, "네 수치가 없는 유니크는 분해만 할 수 있음")
	_check(_words(screen.work) == ["재련 불가"], "재련할 수 없는 장비는 그렇다고만 적음")
	_button(screen, "Dismantle").pressed.emit()
	screen.dismantle_dialog.confirmed.emit()
	_check(loot.refining_stones == 10 and screen.selected == "Gear_weapon_0", "가방 장비가 없으면 착용 장비를 고름")
	_check(_words(_button(screen, "Refine")) == ["재련", str(ForgeRules.STONE_COST), str(ForgeRules.GOLD_COST)]
		and "강화를 새로" in _button(screen, "Refine").tooltip_text and "파손되면 장비가 소멸합니다." in _words(screen.work),
		"값은 재련 버튼 안에, 하는 일은 호버 설명에, 파손의 결과는 주사위 아래에 있음")
	_button(screen, "Dismantle").pressed.emit()
	screen.dismantle_dialog.confirmed.emit()
	_check(forge.gear_slots().is_empty() and screen.selected.is_empty() and root.gui_get_focus_owner() == screen.leave_button, "장비가 하나도 없어도 화면이 열려 있음")
	_close(screen, forge)


## 값을 치르고 끈 뒤 이어하면 같은 고르기가 남는다.
func _test_screen_resume() -> void:
	var forge: ForgeRules = _forge([])
	forge.loot.bag.append(_sword(forge))
	forge.load_state({"pending": {"place": "bag", "index": 0, "enhance": {"attack_bonus": 3, "damage_bonus": 1}}})
	var screen: ForgeScreen = await _open(forge)
	_check(screen.selected == "Gear_bag_0" and screen.leave_button.disabled and screen.leave_button.tooltip_text == "결과를 먼저 고르세요" and root.gui_get_focus_owner() == _button(screen, "Gear_bag_0"),
		"이어하면 고르기부터 보임")
	_button(screen, "Keep").pressed.emit()
	_check(not forge.loot.bag[0].has("enhance") and forge.pending.is_empty(), "이전 수치 유지")
	_close(screen, forge)


## 가방이 가득 차도 두 언어 모두 화면 안에 들고, 수치·주사위·결과가 판 밖으로 나가지 않는다.
func _test_screen_layout() -> void:
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for window: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
			var forge: ForgeRules = _forge([17, 6], [20, 6])
			forge.party[0].weapon = _sword(forge, {"attack_bonus": 3, "damage_bonus": 4})
			for slot: int in range(forge.loot.bag_limit()):
				forge.loot.bag.append(_sword(forge, {"attack_bonus": 1}))
			var screen: ForgeScreen = await _open(forge, window)
			_check_inside(screen, "%s %s 고르기" % [locale, window])
			# 둘 다 모자라면 가진 수까지 적어 버튼의 글이 가장 길다.
			var owned: Array[int] = [forge.loot.refining_stones, forge.loot.gold]
			forge.loot.refining_stones = 2
			forge.loot.gold = 19
			screen.refresh()
			await process_frame
			await process_frame
			_check_inside(screen, "%s %s 비용이 모자람" % [locale, window])
			forge.loot.refining_stones = owned[0]
			forge.loot.gold = owned[1]
			screen.refresh()
			await process_frame
			_button(screen, "Refine").pressed.emit()
			await _wait_roll(screen)
			await process_frame
			_check_inside(screen, "%s %s 결과" % [locale, window])
			_close(screen, forge)
	TranslationServer.set_locale("ko")


func _check_inside(screen: ForgeScreen, where: String) -> void:
	var area: Rect2 = screen.get_global_rect()
	_check(area.encloses(screen.leave_button.get_global_rect()) and area.encloses(screen.gold.get_parent_control().get_global_rect()),
		"%s: 맨 위와 맨 아래 줄이 화면 안에 있음 %s" % [where, screen.leave_button.get_global_rect()])
	for node: Node in screen.work.find_children("*", "Control", true, false) + screen.detail.find_children("*", "Control", true, false):
		var control: Control = node as Control
		var panel: Control = screen.work.get_parent_control() if screen.work.is_ancestor_of(control) else screen.detail_panel
		if control.is_visible_in_tree():
			_check(panel.get_global_rect().grow(0.5).encloses(control.get_global_rect()), "%s: %s가 판 안에 있음" % [where, control.name])
	var refine: Button = _button(screen, "Refine")
	if refine != null:
		_check((refine.get_child(0) as Control).get_combined_minimum_size().x + 12.0 <= refine.size.x, "%s: 값이 재련 버튼 안에 있음" % where)


## 1막을 깨고 재련소에 들른 전투를 처음부터 끝까지 이어 본다. 저장은 실제 파일로 주고받는다.
func _test_run() -> void:
	GameSave.path = "user://forge_test_%d.bin" % OS.get_process_id()
	GameSave.autosave = true
	var battle: Node = await _start_battle(null)
	var loot: CombatLoot = battle.loot
	var sword: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 3})
	battle.party[0].weapon = sword.duplicate(true)
	loot.refining_stones = 5
	for unit: CombatUnit in battle.units.duplicate():
		if not unit.is_ally:
			unit.hit_points = 0
			battle.turns.remove_unit(unit)
	battle.actions.changed.emit()
	var limit: int = Time.get_ticks_msec() + 10000
	while battle.hub_screen == null and Time.get_ticks_msec() < limit:
		await process_frame
		_seed_dice(battle.actions.dice, func(dice: CombatDice) -> bool: return HubFacilities.pick([], dice) == "forge")
		battle._confirm_result()
		battle.preparation.continue_button.pressed.emit()
		battle.preparation.discard_dialog.confirmed.emit()
	_check(battle.hub_screen is ForgeScreen and battle.progress.facilities == (["forge"] as Array[String]), "1막을 깨면 재련소가 열릴 수 있음")
	var screen: ForgeScreen = battle.hub_screen as ForgeScreen
	if screen == null:
		quit(1)
		return
	var gold: int = loot.gold
	screen.select("weapon", 0)
	# d20의 면 7~9(눈 11~13)는 4점이고, 두 수치로 나누므로 강화가 반드시 생긴다.
	_seed_dice(battle.actions.dice, func(dice: CombatDice) -> bool: return dice.roll(20) == 8)
	screen.refine()
	var pending: Dictionary = screen.forge.pending.duplicate(true)
	var saved: Dictionary = GameSave.read()
	_check(saved.sections.hub == {"pending": pending} and saved.sections.combat.gold == gold - ForgeRules.GOLD_COST,
		"주사위가 구르는 동안 이미 결과와 치른 값을 저장함")
	battle = await _start_battle(saved.sections)
	screen = battle.hub_screen as ForgeScreen
	_check(screen != null and screen.forge.pending == pending and battle.party[0].weapon == sword and battle.loot.refining_stones == 2,
		"굴리는 중에 꺼도 같은 결과를 고르는 데서 이어짐")
	screen.resolve(true)
	var refined: Dictionary = CombatLoot.with_enhancement(sword, pending.enhance)
	saved = GameSave.read()
	_check(battle.party[0].weapon == refined and saved.sections.hub == {} and saved.sections.combat.units[0].weapon == refined, "받은 강화를 바로 저장함")
	screen.leave_button.pressed.emit()
	await process_frame
	saved = GameSave.read()
	_check(battle.hub_screen == null and battle.preparation.visible and not saved.sections.has("hub"), "나가면 정비로 감")
	battle = await _start_battle(saved.sections)
	_check(battle.preparation.visible and battle.party[0].weapon == refined and battle.loot.refining_stones == 2,
		"정비에서 이어해도 강화와 재련석이 남음")
	current_scene.free()
	GameSave.delete()
	GameSave.autosave = false


func _start_battle(sections: Variant) -> Node:
	if current_scene != null:
		current_scene.free()
	var game: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle: Node = game.get_node("Battle")
	battle.party_kinds.assign([CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER])
	if sections == null:
		battle.configure_new_run(CombatActProgress.STAGES_PER_ACT - 1)
	else:
		_check(battle.configure_restore(sections), "저장을 받아들임")
	root.add_child(game)
	current_scene = game
	for frame: int in range(3):
		await process_frame
	if sections == null:
		battle.start_battle()
	return battle


## 다음 굴림이 원하는 결과가 되는 seed로 맞춘다.
func _seed_dice(dice: CombatDice, wanted: Callable) -> void:
	for seed_value: int in range(1000):
		dice.seed = seed_value
		var before: int = dice.state
		var found: bool = wanted.call(dice)
		dice.state = before
		if found:
			return
