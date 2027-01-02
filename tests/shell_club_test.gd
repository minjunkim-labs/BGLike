extends SceneTree
## 조개 수집 동아리(#1167): 판·배당·상품·절대성공 칸·저장 검증을 골드와 거점 4장의 표와 대조한다.

const HubItems = preload("res://tests/hub_items.gd")
const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice: GDScript = preload("res://tests/scripted_dice.gd")

var checks: int = 0
var failures: int = 0
var _units: Array[CombatUnit] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	_test_board()
	_test_jackpot_edges()
	_test_normal_values()
	_test_expected_values()
	_test_opening()
	_test_uniques()
	_test_stakes()
	# 두 자릿수 눈까지 나와야 보드의 모든 자리를 본다.
	MonsterBaseline.use_grown_dice()
	_test_rounds()
	MonsterBaseline.use_starting_dice()
	_test_jackpot()
	_test_shop_side()
	_test_state()
	for unit: CombatUnit in _units:
		unit.free()
	for problem: String in ScriptedDice.finish():
		_check(false, "주사위 준비값: " + problem)
	print("Shell club: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _party(kinds: Array[CombatUnit.Kind]) -> Array[CombatUnit]:
	var party: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in kinds:
		party.append(CombatUnit.new_ally(kind))
	_units.append_array(party)
	return party


## 전사(솜씨 d6)와 궁수(솜씨 d20, 절대성공 3면)의 1막 뒤 방문. 상품은 seed 하나로 정하고, 그 뒤의 굴림은 values를 쓴다.
func _club(values: Array[int] = [], sides: Array[int] = [], act: int = 1,
		kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]) -> ShellClubRules:
	var club: ShellClubRules = _visit(CombatLoot.new(), _party(kinds), 7, act)
	for unit: CombatUnit in club.party:
		if unit.kind == CombatUnit.Kind.ARCHER:
			unit.absolute_faces[CombatUnit.Ability.FINESSE] = 3
	club.dice = ScriptedDice.new(values, sides)
	return club


func _visit(loot: CombatLoot, party: Array[CombatUnit], seed_value: int, act: int = 1) -> ShellClubRules:
	var club: ShellClubRules = ShellClubRules.new()
	club.enter(loot, party, _seeded(seed_value), act)
	club.begin()
	return club


func _is_valid(state: Dictionary, act: int = 1) -> bool:
	return ShellClubRules.new().is_valid_state(state, CombatLoot.new(), act, [{}, {}])


func _seeded(seed_value: int) -> CombatDice:
	var dice: CombatDice = CombatDice.new()
	dice.seed = seed_value
	return dice


func _scripted(values: Array[int], sides: Array[int] = []) -> CombatDice:
	return ScriptedDice.new(values, sides)


func _spot(face: int) -> Vector2i:
	return Vector2i((face - 1) % 4, (face - 1) / 4) * 2


## 기획서의 배당 표를 그대로 옮긴 것. 줄마다 네 칸이고 마지막 칸이 절대성공이라 배당이 없다.
const PRINTED: Array[Array] = [[1, 1, 2, 2], [3, 3, 4, 5], [5, 6, 6, 7], [8, 8, 9, 11], [12, 14, 16, 17], [19, 20, 22]]


func _test_board() -> void:
	var face: int = 1
	for row: int in range(PRINTED.size()):
		for column: int in range(PRINTED[row].size()):
			var spot: Vector2i = Vector2i(column, row) * 2
			_check(ShellClubRules.faces_at(spot) == [face] and ShellClubRules.cell_of(face) == spot, "%d째 줄 %d째 칸은 눈 %d" % [row + 1, column + 1, face])
			_check(ShellClubRules.payout(spot, face) == PRINTED[row][column], "칸 배당 %d" % face)
			face += 1
	_check(face == 24 and ShellClubRules.JACKPOT == Vector2i(3, 5) * 2 and ShellClubRules.faces_at(ShellClubRules.JACKPOT).is_empty(),
		"눈은 23까지고 남는 마지막 칸이 절대성공")
	_check(ShellClubRules.faces_at(Vector2i(1, 0)) == [1, 2], "가로 선은 두 눈")
	_check(ShellClubRules.faces_at(Vector2i(0, 1)) == [1, 5], "세로 선은 두 눈")
	_check(ShellClubRules.faces_at(Vector2i(5, 7)) == [15, 16, 19, 20], "모서리는 네 눈")
	_check(not ShellClubRules.is_spot(Vector2i(7, 0)) and not ShellClubRules.is_spot(Vector2i(0, 11)) and not ShellClubRules.is_spot(Vector2i(0, -1)),
		"판 밖은 자리가 아님")
	_check(ShellClubRules.payout(_spot(23), 22) == 0, "닿지 않은 눈은 0")
	_check(ShellClubRules.payout(Vector2i(1, 0), 1) == 1, "선은 배당 1의 절반 0.5를 올려 1")
	_check(ShellClubRules.payout(Vector2i(3, 10), 23) == 11, "선은 배당 22의 절반")
	_check(ShellClubRules.payout(Vector2i(1, 1), 1) == 0 and ShellClubRules.payout(Vector2i(1, 1), 5) == 1, "모서리는 4로 나눠 반올림")
	_check(ShellClubRules.payout(Vector2i(3, 9), 22) == 5 and ShellClubRules.payout(Vector2i(3, 9), 18) == 4, "모서리 배당 14는 3.5를 올려 4")


## 절대성공 칸과 맞닿은 선 둘과 모서리 하나에만 걸 수 없다. 나머지 자리는 모두 눈에만 닿는다.
func _test_jackpot_edges() -> void:
	var closed: Array[Vector2i] = []
	for y: int in range(ShellClubRules.JACKPOT.y + 1):
		for x: int in range(ShellClubRules.JACKPOT.x + 1):
			var spot: Vector2i = Vector2i(x, y)
			if not ShellClubRules.is_spot(spot):
				closed.append(spot)
			else:
				_check(ShellClubRules.faces_at(spot).all(func(face: int) -> bool: return face >= 1 and face <= 23), "자리 %s는 눈에만 닿음" % spot)
	_check(closed == [Vector2i(5, 9), Vector2i(6, 9), Vector2i(5, 10)], "절대성공 칸과 맞닿은 자리: %s" % [closed])
	var club: ShellClubRules = _club()
	club.shells = 9
	for spot: Vector2i in closed:
		_check(not club.stake(spot) and club.stakes.is_empty() and club.shells == 9, "맞닿은 자리 %s에는 못 올림" % spot)
		var state: Dictionary = club.save_state()
		state.stakes = [[spot, 1]]
		_check(not _is_valid(state), "맞닿은 자리 %s에 올린 저장은 거부" % spot)
	_check(club.stake(Vector2i(5, 8)) and club.stake(Vector2i(4, 9)) and club.stake(Vector2i(3, 10)), "한 칸 떨어진 선에는 올림")


## 기획서의 기대값. 칸 하나에 걸었을 때이고, 선과 모서리는 손으로 셌다.
## 주사위 칸에 적는 숫자의 범위. 종류마다 가장 낮은 숫자가 다르고, 절대성공 면이 늘면 높은 숫자부터 빠진다.
func _test_normal_values() -> void:
	var unit: CombatUnit = CombatUnit.new_ally(CombatUnit.Kind.WARRIOR)
	for row: Array in [[0, 1, 3], [1, 1, 2]]:
		unit.absolute_faces[CombatUnit.Ability.FINESSE] = row[0]
		_check(ShellClubRules.normal_values(unit) == Array(range(row[1], row[2] + 1), TYPE_INT, &"", null), "d4, 절대성공 %d면: %s" % [row[0], ShellClubRules.normal_values(unit)])
	unit.free()


func _test_expected_values() -> void:
	var expected: Dictionary[Array, Array] = {[4, 0]: [0.5, 0.5, 0.25], [6, 0]: [0.5, 0.667, 0.333], [8, 0]: [0.625, 0.625, 0.5],
		[10, 0]: [0.7, 0.7, 0.6], [12, 0]: [0.75, 0.75, 0.667], [20, 1]: [1.1, 1.05, 0.95]}
	for die: Array in expected:
		var best: Array[float] = [0.0, 0.0, 0.0]
		for y: int in range(ShellClubRules.JACKPOT.y + 1):
			for x: int in range(ShellClubRules.JACKPOT.x + 1):
				if not ShellClubRules.is_spot(Vector2i(x, y)):
					continue
				var total: int = 0
				for face: int in range(1, die[0] + 1):
					if CombatChecks.face_kind(die[0], face, die[1]) == CombatChecks.Face.NORMAL:
						total += ShellClubRules.payout(Vector2i(x, y), CombatChecks.face_value(die[0], face, die[1]))
				var kind: int = x % 2 + y % 2
				best[kind] = maxf(best[kind], total / float(die[0]))
		for kind: int in range(3):
			_check(absf(best[kind] - expected[die][kind]) < 0.005, "d%d 기대값 %d: %.3f" % [die[0], kind, best[kind]])


func _test_opening() -> void:
	var potions: Dictionary[String, int] = {}
	for act: int in [1, 2]:
		# 다음 막의 범위다(#1201). 방어구는 그 위쪽 절반만 나온다.
		var expected: Dictionary[String, Array] = {"attack_bonus": HubItems.GEAR_VALUES["attack_bonus"][act - 1],
			"damage_bonus": HubItems.GEAR_VALUES["damage_bonus"][act - 1], "defense_bonus": [[4], [6]][act - 1],
			"max_hit_points": [[7, 8], [12, 13, 14]][act - 1]}
		var seen: Dictionary[String, Dictionary] = {}
		for seed_value: int in range(60):
			var club: ShellClubRules = _visit(CombatLoot.new(), _party([CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR]), seed_value, act)
			_check(club.shells == 2 and club.rounds_left == 5, "무료 조개 2개와 5라운드")
			_check(_is_valid(club.save_state(), act) and not _is_valid(club.save_state(), 3 - act), "막 연 방문은 그 막의 올바른 저장")
			for items: Array in club.prizes:
				for item: Dictionary in items:
					if club.loot.kind_of(item) == "potion":
						potions[item.id] = potions.get(item.id, 0) + 1
					elif club.loot.kind_of(item) == "weapon" and not club.loot.is_unique(item):
						_check(item.id == "trial_weapon", "파티가 쓸 수 있는 무기만")
			for prize: ShellClubRules.Prize in [ShellClubRules.Prize.WEAPON, ShellClubRules.Prize.ARMOR, ShellClubRules.Prize.WEAPON_AND_ARMOR]:
				for item: Dictionary in club.prizes[prize]:
					for stat: String in item.stats:
						seen.get_or_add(stat, {})[item.stats[stat]] = true
			for unique: Dictionary in club.prizes[ShellClubRules.Prize.UNIQUE] + [club.jackpot]:
				_check_unique_values(unique, act)
			_check(club.prizes.all(func(items: Array) -> bool: return items.all(func(item: Dictionary) -> bool: return item.act == act))
				and club.jackpot.act == act, "얻은 막은 이 거점의 막")
		for stat: String in expected:
			var values: Array = seen[stat].keys()
			values.sort()
			_check(values == expected[stat], "%d막 뒤 일반 상품의 %s: %s" % [act, stat, values])
	var total: int = potions.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)
	_check(potions.size() == 4 and not potions.has("mana_potion") and absf(potions["healing_potion"] / float(total) - 4.0 / 7.0) < 0.1,
		"물약 상품은 마나 물약을 뺀 네 종류이고 회복 물약이 7분의 4: %s" % potions)


## 상품과 절대성공 칸의 유니크도 다음 막의 범위다. 회복 주사위 모양과 능력치 가감처럼 유니크만 갖는 값도 같다(#1201).
func _check_unique_values(item: Dictionary, act: int) -> void:
	for stat: String in item.stats:
		if stat != "used":
			_check(item.stats[stat] in HubItems.GEAR_VALUES[stat][act - 1], "%d막 뒤 %s의 %s: %d" % [act, item.id, stat, item.stats[stat]])


func _test_uniques() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var party: Array[CombatUnit] = _party([CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR])
	var all: Array[String] = loot.unique_candidates(party)
	_check(all == ["nolbu_granary", "honor_recovery", "bracken_armor", "ninth_life"], "전사만 있으면 전사와 공용 유니크: %s" % [all])
	party[1].hit_points = 0
	_check(loot.unique_candidates(party) == all, "쓰러진 아군의 직업도 후보에 든다")
	# 이번 런에 얻은 유니크는 팔거나 버려 손에 없어도 다시 내놓지 않는다(#1169).
	for id: String in all.slice(0, 2):
		loot.earn_item(loot.roll_unique(id, _seeded(1), 1))
	loot.bag.clear()
	for seed_value: int in range(80):
		var club: ShellClubRules = _visit(loot, party, seed_value)
		var prize: Array = club.prizes[ShellClubRules.Prize.UNIQUE]
		_check(prize.size() == 1 and prize[0].id != club.jackpot.id, "상품과 절대성공 칸의 유니크는 다르다")
		_check([prize[0].id, club.jackpot.id].all(func(id: String) -> bool: return id in all.slice(2)), "얻은 유니크는 빠진다")
	loot.earn_item(loot.roll_unique(all[2], _seeded(1), 1))
	var last: ShellClubRules = _visit(loot, party, 1)
	_check(last.prizes[ShellClubRules.Prize.UNIQUE][0].id == all[3] and last.jackpot.is_empty(), "후보가 하나면 상품에만")
	_check(last.stake_blocker(ShellClubRules.JACKPOT) == "유니크 없음", "유니크가 없으면 절대성공 칸에 올릴 수 없음")
	_check(_is_valid(last.save_state()), "절대성공 칸이 빈 방문도 올바른 저장")
	loot.earn_item(loot.make_item(all[3]))
	last = _visit(loot, party, 1)
	last.shells = 99
	_check(last.prizes[ShellClubRules.Prize.UNIQUE].is_empty() and last.exchange_blocker(ShellClubRules.Prize.UNIQUE) == "유니크 없음",
		"후보가 없으면 상품의 유니크 줄도 빈다")
	_check(_is_valid(last.save_state()), "유니크가 없는 방문도 올바른 저장")


func _test_stakes() -> void:
	var club: ShellClubRules = _club()
	_check(club.stake(_spot(17)) and club.shells == 1 and club.staked() == 1, "조개 하나를 올림")
	_check(club.stake(_spot(17), 5) and club.stakes[_spot(17)] == 2 and club.shells == 0, "가진 만큼만 쌓음")
	_check(not club.stake(_spot(3)) and club.stake_blocker(_spot(3)) == "조개 부족", "조개가 없으면 못 올림")
	_check(not club.stake(Vector2i(9, 19)), "판 밖에는 못 올림")
	_check(club.take_back(_spot(17)) and club.shells == 1 and club.stakes[_spot(17)] == 1, "굴리기 전에 하나를 되돌림")
	_check(not club.take_back(_spot(2)), "없는 자리는 되돌릴 것이 없음")
	club.take_back_all()
	_check(club.shells == 2 and club.stakes.is_empty(), "모두 되돌림")
	_check(not club.ready_to_roll() and club.roll() == null and club.rounds_left == 5, "빈 판은 굴리지 않음")
	var saves: Array[int] = [0]
	club.committed.connect(func() -> void: saves[0] += 1)
	club.stake(_spot(3))
	club.take_back(_spot(3))
	club.take_back(_spot(3))
	club.take_back_all()
	club.stake(Vector2i(9, 19))
	_check(saves[0] == 2, "바뀔 때만 저장을 알림: %d" % saves[0])


func _test_rounds() -> void:
	# 전사 d6 5, 궁수 d20의 면 13은 눈 17이다.
	var club: ShellClubRules = _club([5, 13, 6, 2, 1, 18, 2, 2], [6, 20, 6, 20, 6, 20, 6, 20])
	club.shells = 10
	club.stake(_spot(17), 2)
	club.stake(_spot(5))
	club.stake(_spot(9))
	var result: ShellClubRules.RoundResult = club.roll()
	_check(result.returned == {_spot(17): 24, _spot(5): 3}, "맞힌 자리만 배당을 받음: %s" % [result.returned])
	_check(club.shells == 6 + 27 and club.stakes.is_empty() and club.rounds_left == 4, "빗나간 조개는 사라지고 판이 빔")
	club.stake(_spot(6))
	_check(club.roll().returned == {_spot(6): 6}, "두 주사위가 모두 맞히면 두 번 받음")
	club.stake(_spot(2))
	var before: int = club.shells
	var missed: ShellClubRules.RoundResult = club.roll()
	_check(missed.throws[0].face == CombatChecks.Face.ABSOLUTE_FAILURE and missed.throws[1].face == CombatChecks.Face.ABSOLUTE_SUCCESS,
		"절대실패와 절대성공을 구분")
	_check(missed.returned.is_empty() and club.shells == before, "절대면은 일반 칸을 맞히지 못함")
	club.stake(_spot(2))
	club.roll()
	club.party[0].hit_points = 0
	club.dice = _scripted([2], [20])
	club.stake(_spot(2))
	_check(club.roll().throws.size() == 1, "쓰러진 아군은 굴리지 않음")
	_check(club.rounds_left == 0 and club.stake_blocker(_spot(2)) == "남은 굴림 0"
		and not club.ready_to_roll(), "다섯 라운드 뒤에는 못 올림")
	club.stakes[_spot(2)] = 1
	_check(not club.ready_to_roll() and club.roll() == null, "올린 조개가 있어도 남은 굴림이 0이면 못 굴림")
	club.stakes.clear()
	_check(club.exchange(ShellClubRules.Prize.POTION), "라운드가 끝나도 상품은 바꿈")
	var rich: ShellClubRules = _club([1, 13])
	rich.shells = ShellClubRules.SHELL_LIMIT
	rich.stake(_spot(17), ShellClubRules.SHELL_LIMIT)
	rich.roll()
	_check(rich.shells == ShellClubRules.SHELL_LIMIT, "딴 조개는 저장이 받는 상한을 넘지 않음")
	rich.stake(_spot(2), 1)
	rich.loot.gold = ShellClubRules.SHELL_PRICE
	_check(rich.buy_shell() and rich.shells + rich.staked() == ShellClubRules.SHELL_LIMIT, "판에 올린 조개까지 더해 상한을 넘지 않음")


func _test_jackpot() -> void:
	# 판을 연 뒤에 바꾼다.
	var club: ShellClubRules = _club([3, 20], [6, 20])
	MonsterBaseline.use_grown_dice()
	_check(club.stake_blocker(ShellClubRules.JACKPOT) == "조개 부족", "조개 2개로는 절대성공 칸에 못 올림")
	club.shells = 9
	_check(club.stake(ShellClubRules.JACKPOT) and club.stakes[ShellClubRules.JACKPOT] == 4, "처음에는 4개를 올림")
	_check(club.stake(ShellClubRules.JACKPOT) and club.stakes[ShellClubRules.JACKPOT] == 5, "그 뒤에는 하나씩 더함")
	_check(club.take_back(ShellClubRules.JACKPOT) and club.stakes[ShellClubRules.JACKPOT] == 4, "5개에서 하나를 되돌림")
	_check(club.take_back(ShellClubRules.JACKPOT) and club.shells == 9 and club.stakes.is_empty(), "4개 아래로는 남지 않음")
	_check(is_equal_approx(club.hit_chance(ShellClubRules.JACKPOT), 0.15), "d20의 절대성공은 15%")
	var lone: ShellClubRules = _club([], [], 1, [CombatUnit.Kind.WARRIOR])
	_check(is_equal_approx(lone.hit_chance(Vector2i(1, 1)), 1.0 / 3.0), "모서리 1·2·5·6에서 0개인 눈은 맞힐 확률에 세지 않음")
	club.stake(ShellClubRules.JACKPOT, 6)
	var unique: Dictionary = club.jackpot
	var result: ShellClubRules.RoundResult = club.roll()
	_check(result.unique == unique and club.loot.bag == [unique] and club.shells == 9, "유니크를 받고 올린 조개를 돌려받음")
	_check(club.loot.earned_uniques == [unique.id], "절대성공 칸으로 받은 유니크를 기록함")
	_check(club.stake_blocker(ShellClubRules.JACKPOT) == "획득함", "한 방문에 한 번")
	_check(_is_valid(club.save_state()), "유니크를 받은 뒤의 저장")
	MonsterBaseline.use_starting_dice()
	club = _club([3, 17], [6, 20])
	MonsterBaseline.use_grown_dice()
	club.shells = 5
	club.stake(ShellClubRules.JACKPOT)
	_check(club.roll().returned.is_empty() and club.shells == 1 and club.loot.bag.is_empty(), "못 나오면 모두 잃음")
	club.shells = 9
	club.stake(ShellClubRules.JACKPOT)
	while club.loot.bag.size() < club.loot.bag_limit():
		club.loot.bag.append(club.loot.make_item("healing_potion"))
	_check(not club.ready_to_roll() and club.jackpot_blocker() == "가방에 빈 칸 없음" and club.roll() == null, "올린 뒤 가방이 차면 굴리지 않음")
	club.party[1].hit_points = 0
	_check(club.jackpot_blocker() == "절대성공 면이 있는 주사위 없음", "d6만 남으면 맞힐 수 없음")
	MonsterBaseline.use_starting_dice()


func _test_shop_side() -> void:
	var club: ShellClubRules = _club()
	_check(club.buy_blocker() == "골드 부족" and not club.buy_shell(), "골드가 없으면 못 삼")
	club.loot.gold = 175
	_check(club.buy_shell() and club.buy_shell() and club.shells == 4 and club.loot.gold == 75, "50G에 하나씩")
	_check(not club.buy_shell() and club.buy_blocker() == "품절" and club.loot.gold == 75, "한 방문에 2개까지")
	_check(club.exchange_blocker(ShellClubRules.Prize.WEAPON) == "조개 부족", "모자라면 못 바꿈")
	club.stake(_spot(2), 4)
	_check(club.exchange_blocker(ShellClubRules.Prize.POTION) == "조개 부족", "판에 올린 조개로는 못 바꿈")
	club.take_back_all()
	_check(club.exchange(ShellClubRules.Prize.TWO_POTIONS) and club.shells == 1 and club.loot.bag.size() == 2, "물약 2개는 조개 3개")
	club.shells = 60
	_check(not club.exchange(ShellClubRules.Prize.TWO_POTIONS) and club.shells == 60, "한 상품은 한 번만")
	while club.loot.bag.size() < club.loot.bag_limit() - 1:
		club.loot.bag.append(club.loot.make_item("healing_potion"))
	_check(club.exchange_blocker(ShellClubRules.Prize.WEAPON_AND_ARMOR) == "가방에 빈 칸 2개 필요", "두 개짜리는 빈 칸 2개")
	_check(club.exchange(ShellClubRules.Prize.UNIQUE) and club.shells == 35, "유니크는 조개 25개")
	_check(club.loot.earned_uniques == [club.prizes[ShellClubRules.Prize.UNIQUE][0].id], "바꾼 유니크만 기록함")
	_check(club.exchange_blocker(ShellClubRules.Prize.ARMOR) == "가방에 빈 칸 없음" and not club.exchange(ShellClubRules.Prize.ARMOR)
		and club.shells == 35, "가방이 차면 조개를 잃지 않고 거부")


func _test_state() -> void:
	var club: ShellClubRules = _club([], [], 2)
	club.shells = 12
	club.loot.gold = 50
	club.buy_shell()
	club.exchange(ShellClubRules.Prize.POTION)
	club.stake(ShellClubRules.JACKPOT)
	club.stake(Vector2i(3, 5), 2)
	var saved: Dictionary = bytes_to_var(var_to_bytes(club.save_state()))
	_check(_is_valid(saved, 2), "파일을 거친 상태를 받아들임")
	var other: ShellClubRules = ShellClubRules.new()
	other.enter(club.loot, club.party, CombatDice.new(), 2)
	other.load_state(saved)
	_check(other.save_state() == club.save_state() and other.staked() == 6 and other.shells == 6, "올린 조개까지 그대로 이어함")
	# 같은 난수 상태에서 이어하면 같은 눈이 나온다. 불러오기로 결과를 바꿀 수 없다.
	club.dice = _seeded(99)
	other.dice = _seeded(1)
	other.dice.state = club.dice.state
	var first: Array = club.roll().throws.map(func(thrown: ShellClubRules.Throw) -> int: return thrown.value)
	_check(first == other.roll().throws.map(func(thrown: ShellClubRules.Throw) -> int: return thrown.value), "이어해도 같은 눈")
	_check(club.save_state() == other.save_state(), "정산도 같음")
	var broken: Array[Array] = [["shells", -1], ["shells", 1.5], ["shells", ShellClubRules.SHELL_LIMIT], ["bought", 3], ["rounds_left", 6],
		["taken", [true]], ["prizes", []], ["jackpot", {"id": "healing_potion", "stats": {}, "act": 2}], ["jackpot", {}],
		["jackpot_taken", true], ["jackpot", saved.prizes[ShellClubRules.Prize.UNIQUE][0]], ["stakes", [[Vector2i(9, 19), 1]]],
		["stakes", [[ShellClubRules.JACKPOT, 3]]], ["stakes", [[Vector2i.ZERO, 1], [Vector2i.ZERO, 1]]], ["stakes", [[Vector2i.ZERO, 0]]],
		["stakes", 3], ["rounds_left", 0]]
	for change: Array in broken:
		var state: Dictionary = saved.duplicate(true)
		state[change[0]] = change[1]
		_check(not _is_valid(state, 2), "깨진 저장을 거부: %s" % [change])
	var swapped: Dictionary = saved.duplicate(true)
	swapped.prizes[ShellClubRules.Prize.WEAPON] = swapped.prizes[ShellClubRules.Prize.ARMOR]
	_check(not _is_valid(swapped, 2), "다른 종류가 든 상품을 거부")
	_check(not _is_valid({}, 2), "빈 값을 거부")
	var pawned: Dictionary = saved.duplicate(true)
	pawned.pawns = 2
	_check(_is_valid(pawned, 2), "면 저당이 있던 때의 저장도 받아들임")
	other.load_state(pawned)
	_check(other.save_state() == saved, "맡긴 수는 이어한 뒤 저장에 남지 않음")
	_check(not _is_valid(saved.merged({"unknown": 1}), 2), "모르는 칸이 있는 저장은 거부")
