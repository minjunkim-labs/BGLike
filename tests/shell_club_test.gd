extends SceneTree
## 조개 수집 동아리(#1167): 판·배당·상품·절대성공 칸·면 저당·저장 검증을 골드와 거점 4장의 표와 대조한다.

const ScriptedDice: GDScript = preload("res://tests/scripted_dice.gd")
const FINESSE: CombatUnit.Ability = CombatUnit.Ability.FINESSE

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
	_test_expected_values()
	_test_opening()
	_test_uniques()
	_test_stakes()
	_test_rounds()
	_test_jackpot()
	_test_shop_side()
	_test_pawn()
	_test_pawned_rolls()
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


## 전사(솜씨 d6)와 궁수(솜씨 d20)의 1막 뒤 방문. 상품은 seed 하나로 정하고, 그 뒤의 굴림은 values를 쓴다.
func _club(values: Array[int] = [], sides: Array[int] = [], act: int = 1,
		kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]) -> ShellClubRules:
	var club: ShellClubRules = _visit(CombatLoot.new(), _party(kinds), 7, act)
	club.dice = ScriptedDice.new(values, sides)
	return club


func _visit(loot: CombatLoot, party: Array[CombatUnit], seed_value: int, act: int = 1) -> ShellClubRules:
	var club: ShellClubRules = ShellClubRules.new()
	club.enter(loot, party, _seeded(seed_value), act)
	club.begin()
	return club


## pawned는 저장한 파티에서 면을 맡긴 아군의 수다.
func _is_valid(state: Dictionary, act: int = 1, pawned: int = 2) -> bool:
	var saved_party: Array = [{}, {}]
	for index: int in range(pawned):
		saved_party[index] = {"pawned_finesse_face": 2}
	return ShellClubRules.new().is_valid_state(state, CombatLoot.new(), act, saved_party)


func _seeded(seed_value: int) -> CombatDice:
	var dice: CombatDice = CombatDice.new()
	dice.seed = seed_value
	return dice


func _scripted(values: Array[int], sides: Array[int] = []) -> CombatDice:
	return ScriptedDice.new(values, sides)


func _spot(face: int) -> Vector2i:
	return Vector2i((face - 2) % 4, (face - 2) / 4) * 2


func _test_board() -> void:
	_check(ShellClubRules.faces_at(_spot(2)) == [2] and ShellClubRules.faces_at(_spot(17)) == [17], "칸 하나는 눈 하나: 2와 17")
	_check(ShellClubRules.faces_at(_spot(6)) == [6], "둘째 행은 6부터")
	_check(ShellClubRules.faces_at(Vector2i(1, 0)) == [2, 3], "가로 선은 두 눈")
	_check(ShellClubRules.faces_at(Vector2i(0, 1)) == [2, 6], "세로 선은 두 눈")
	_check(ShellClubRules.faces_at(Vector2i(5, 5)) == [12, 13, 16, 17], "모서리는 네 눈")
	_check(not ShellClubRules.is_spot(Vector2i(7, 0)) and not ShellClubRules.is_spot(Vector2i(0, -1)), "판 밖은 자리가 아님")
	var printed: Array[int] = [1, 1, 2, 2, 3, 4, 5, 6, 7, 9, 11, 13, 16, 18, 20, 22]
	for face: int in range(2, 18):
		_check(ShellClubRules.payout(_spot(face), face) == printed[face - 2], "칸 배당 %d" % face)
	_check(ShellClubRules.payout(_spot(17), 16) == 0, "닿지 않은 눈은 0")
	_check(ShellClubRules.payout(Vector2i(1, 0), 2) == 1, "선은 배당 1의 절반 0.5를 올려 1")
	_check(ShellClubRules.payout(Vector2i(5, 6), 17) == 11, "선은 배당 22의 절반")
	_check(ShellClubRules.payout(Vector2i(1, 1), 2) == 0 and ShellClubRules.payout(Vector2i(1, 1), 6) == 1, "모서리는 4로 나눠 반올림")
	_check(ShellClubRules.payout(Vector2i(5, 5), 17) == 6, "모서리 배당 22는 5.5를 올려 6")


## 문서 4-3의 기대값 표. 배당과 자리 규칙이 함께 맞아야 나온다.
func _test_expected_values() -> void:
	var expected: Dictionary[int, Array] = {4: [0.5, 0.5, 0.25], 6: [0.5, 0.5, 0.33], 10: [0.7, 0.6, 0.5],
		12: [0.75, 0.75, 0.5], 20: [1.1, 1.05, 0.85]}
	for sides: int in expected:
		var best: Array[float] = [0.0, 0.0, 0.0]
		for y: int in range(ShellClubRules.SPOT_LAST + 1):
			for x: int in range(ShellClubRules.SPOT_LAST + 1):
				var total: int = 0
				for face: int in range(1, sides + 1):
					var value: int = CombatChecks.face_value(sides, face)
					if CombatChecks.face_kind(sides, value) == CombatChecks.Face.NORMAL:
						total += ShellClubRules.payout(Vector2i(x, y), value)
				var kind: int = x % 2 + y % 2
				best[kind] = maxf(best[kind], total / float(sides))
		for kind: int in range(3):
			_check(absf(best[kind] - expected[sides][kind]) < 0.005,
				"d%d 기대값 %d: %.3f" % [sides, kind, best[kind]])


func _test_opening() -> void:
	var potions: Dictionary[String, int] = {}
	for act: int in [1, 2]:
		# 다음 막의 범위다(#1201). 방어구는 그 위쪽 절반만 나온다.
		var expected: Dictionary[String, Array] = {"attack_bonus": [3, 4], "damage_bonus": [4, 5, 6], "defense_bonus": [4], "max_hit_points": [7, 8]}
		if act == 2:
			expected = {"attack_bonus": [5, 6], "damage_bonus": [7, 8, 9], "defense_bonus": [6, 7], "max_hit_points": [12, 13, 14]}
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
	var ratio: float = potions["healing_potion"] / float(potions["healing_potion"] + potions["oil_bottle"])
	_check(potions["oil_bottle"] > 0 and absf(ratio - 0.75) < 0.1, "회복 물약과 기름병은 3:1: %.2f" % ratio)


## 상품과 절대성공 칸의 유니크도 다음 막의 범위다. 회복 주사위 모양과 능력치 가감처럼 유니크만 갖는 값도 같다(#1201).
func _check_unique_values(item: Dictionary, act: int) -> void:
	var bounds: Dictionary[String, Array] = {"attack_bonus": [[3, 4], [5, 6]], "damage_bonus": [[4, 6], [7, 9]], "defense_bonus": [[3, 4], [5, 7]],
		"max_hit_points": [[5, 8], [9, 14]], "intelligence_modifier": [[3, 4], [4, 6]], "heal_die": [[6, 10], [8, 12]]}
	for stat: String in item.stats:
		if stat in bounds:
			_check(item.stats[stat] >= bounds[stat][act - 1][0] and item.stats[stat] <= bounds[stat][act - 1][1],
				"%d막 뒤 %s의 %s: %d" % [act, item.id, stat, item.stats[stat]])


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
	_check(last.stake_blocker(ShellClubRules.JACKPOT) == "걸린 유니크 없음", "유니크가 없으면 절대성공 칸에 올릴 수 없음")
	_check(_is_valid(last.save_state()), "절대성공 칸이 빈 방문도 올바른 저장")
	loot.earn_item(loot.make_item(all[3]))
	last = _visit(loot, party, 1)
	last.shells = 99
	_check(last.prizes[ShellClubRules.Prize.UNIQUE].is_empty() and last.exchange_blocker(ShellClubRules.Prize.UNIQUE) == "걸린 유니크 없음",
		"후보가 없으면 상품의 유니크 줄도 빈다")
	_check(_is_valid(last.save_state()), "유니크가 없는 방문도 올바른 저장")


func _test_stakes() -> void:
	var club: ShellClubRules = _club()
	_check(club.stake(_spot(17)) and club.shells == 1 and club.staked() == 1, "조개 하나를 올림")
	_check(club.stake(_spot(17), 5) and club.stakes[_spot(17)] == 2 and club.shells == 0, "가진 만큼만 쌓음")
	_check(not club.stake(_spot(3)) and club.stake_blocker(_spot(3)) == "조개 부족", "조개가 없으면 못 올림")
	_check(not club.stake(Vector2i(9, 9)), "판 밖에는 못 올림")
	_check(club.take_back(_spot(17)) and club.shells == 1 and club.stakes[_spot(17)] == 1, "굴리기 전에 하나를 되돌림")
	_check(not club.take_back(_spot(2)), "없는 자리는 되돌릴 것이 없음")
	club.take_back_all()
	_check(club.shells == 2 and club.stakes.is_empty(), "모두 되돌림")
	_check(club.roll_blocker() == "판에 올린 조개 없음" and club.roll() == null and club.rounds_left == 5, "빈 판은 굴리지 않음")
	var saves: Array[int] = [0]
	club.committed.connect(func() -> void: saves[0] += 1)
	club.stake(_spot(3))
	club.take_back(_spot(3))
	club.take_back(_spot(3))
	club.take_back_all()
	club.stake(Vector2i(9, 9))
	_check(saves[0] == 2, "바뀔 때만 저장을 알림: %d" % saves[0])


func _test_rounds() -> void:
	# 전사 d6 5, 궁수 d20 17.
	var club: ShellClubRules = _club([5, 17, 5, 5, 1, 18, 2, 2], [6, 20, 6, 20, 6, 20, 6, 20])
	club.shells = 10
	club.stake(_spot(17), 2)
	club.stake(_spot(5))
	club.stake(_spot(9))
	var result: ShellClubRules.RoundResult = club.roll()
	_check(result.returned == {_spot(17): 44, _spot(5): 2}, "맞힌 자리만 배당을 받음: %s" % [result.returned])
	_check(club.shells == 6 + 46 and club.stakes.is_empty() and club.rounds_left == 4, "빗나간 조개는 사라지고 판이 빔")
	club.stake(_spot(5))
	_check(club.roll().returned == {_spot(5): 4}, "두 주사위가 모두 맞히면 두 번 받음")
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
	_check(club.rounds_left == 0 and club.stake_blocker(_spot(2)) == "라운드를 모두 씀"
		and club.roll_blocker() == "라운드를 모두 씀", "다섯 라운드 뒤에는 못 올림")
	_check(club.exchange(ShellClubRules.Prize.POTION), "라운드가 끝나도 상품은 바꿈")
	var rich: ShellClubRules = _club([1, 17])
	rich.shells = ShellClubRules.SHELL_LIMIT
	rich.stake(_spot(17), ShellClubRules.SHELL_LIMIT)
	rich.roll()
	_check(rich.shells == ShellClubRules.SHELL_LIMIT, "딴 조개는 저장이 받는 상한을 넘지 않음")
	rich.stake(_spot(2), 1)
	rich.loot.gold = ShellClubRules.SHELL_PRICE
	_check(rich.buy_shell() and rich.shells + rich.staked() == ShellClubRules.SHELL_LIMIT, "판에 올린 조개까지 더해 상한을 넘지 않음")


func _test_jackpot() -> void:
	var club: ShellClubRules = _club([3, 20], [6, 20])
	_check(club.stake_blocker(ShellClubRules.JACKPOT) == "조개 부족", "조개 2개로는 절대성공 칸에 못 올림")
	club.shells = 9
	_check(club.stake(ShellClubRules.JACKPOT) and club.stakes[ShellClubRules.JACKPOT] == 4, "처음에는 4개를 올림")
	_check(club.stake(ShellClubRules.JACKPOT) and club.stakes[ShellClubRules.JACKPOT] == 5, "그 뒤에는 하나씩 더함")
	_check(club.take_back(ShellClubRules.JACKPOT) and club.stakes[ShellClubRules.JACKPOT] == 4, "5개에서 하나를 되돌림")
	_check(club.take_back(ShellClubRules.JACKPOT) and club.shells == 9 and club.stakes.is_empty(), "4개 아래로는 남지 않음")
	_check(is_equal_approx(club.hit_chance(ShellClubRules.JACKPOT), 0.15), "d20의 절대성공은 15%")
	var lone: ShellClubRules = _club([], [], 1, [CombatUnit.Kind.WARRIOR])
	_check(is_equal_approx(lone.hit_chance(Vector2i(1, 1)), 1.0 / 6.0), "모서리 2·3·6·7에서 0개인 눈은 맞힐 확률에 세지 않음")
	club.stake(ShellClubRules.JACKPOT, 6)
	var unique: Dictionary = club.jackpot
	var result: ShellClubRules.RoundResult = club.roll()
	_check(result.unique == unique and club.loot.bag == [unique] and club.shells == 9, "유니크를 받고 올린 조개를 돌려받음")
	_check(club.loot.earned_uniques == [unique.id], "절대성공 칸으로 받은 유니크를 기록함")
	_check(club.stake_blocker(ShellClubRules.JACKPOT) == "유니크를 이미 받음", "한 방문에 한 번")
	_check(_is_valid(club.save_state()), "유니크를 받은 뒤의 저장")
	club = _club([3, 17], [6, 20])
	club.shells = 5
	club.stake(ShellClubRules.JACKPOT)
	_check(club.roll().returned.is_empty() and club.shells == 1 and club.loot.bag.is_empty(), "못 나오면 모두 잃음")
	club.shells = 9
	club.stake(ShellClubRules.JACKPOT)
	while club.loot.bag.size() < club.loot.bag_limit():
		club.loot.bag.append(club.loot.make_item("healing_potion"))
	_check(club.roll_blocker() == "공용 가방에 빈 칸 없음" and club.roll() == null, "올린 뒤 가방이 차면 굴리지 않음")
	club.party[1].hit_points = 0
	_check(club.jackpot_blocker() == "절대성공 면이 있는 주사위 없음", "d6만 남으면 맞힐 수 없음")


func _test_shop_side() -> void:
	var club: ShellClubRules = _club()
	_check(club.buy_blocker() == "골드 부족" and not club.buy_shell(), "골드가 없으면 못 삼")
	club.loot.gold = 175
	_check(club.buy_shell() and club.buy_shell() and club.shells == 4 and club.loot.gold == 75, "50G에 하나씩")
	_check(not club.buy_shell() and club.buy_blocker() == "모두 삼" and club.loot.gold == 75, "한 방문에 2개까지")
	_check(club.exchange_blocker(ShellClubRules.Prize.WEAPON) == "조개 부족", "모자라면 못 바꿈")
	club.stake(_spot(2), 4)
	_check(club.exchange_blocker(ShellClubRules.Prize.POTION) == "조개 부족", "판에 올린 조개로는 못 바꿈")
	club.take_back_all()
	_check(club.exchange(ShellClubRules.Prize.TWO_POTIONS) and club.shells == 1 and club.loot.bag.size() == 2, "물약 2개는 조개 3개")
	club.shells = 60
	_check(not club.exchange(ShellClubRules.Prize.TWO_POTIONS) and club.shells == 60, "한 상품은 한 번만")
	while club.loot.bag.size() < club.loot.bag_limit() - 1:
		club.loot.bag.append(club.loot.make_item("healing_potion"))
	_check(club.exchange_blocker(ShellClubRules.Prize.WEAPON_AND_ARMOR) == "공용 가방에 빈 칸 2개 필요", "두 개짜리는 빈 칸 2개")
	_check(club.exchange(ShellClubRules.Prize.UNIQUE) and club.shells == 35, "유니크는 조개 25개")
	_check(club.loot.earned_uniques == [club.prizes[ShellClubRules.Prize.UNIQUE][0].id], "바꾼 유니크만 기록함")
	_check(club.exchange_blocker(ShellClubRules.Prize.ARMOR) == "공용 가방에 빈 칸 없음" and not club.exchange(ShellClubRules.Prize.ARMOR)
		and club.shells == 35, "가방이 차면 조개를 잃지 않고 거부")


func _test_pawn() -> void:
	# 전사 d6: 1은 다시 굴림. 궁수 d20: 1과 18~20은 다시 굴림.
	var club: ShellClubRules = _club([1, 4, 1, 18, 20, 17], [6, 6, 20, 20, 20, 20])
	_check(club.pawn(club.party[0]) == 4 and club.loot.gold == 20, "절대실패면은 다시 굴리고 20G를 받음")
	_check(club.pawn_blocker(club.party[0]) == "이미 맡긴 면이 있음" and club.pawn(club.party[0]) == 0 and club.loot.gold == 20,
		"주사위당 한 면")
	_check(club.pawn(club.party[1]) == 17 and club.pawns_made == 2, "절대성공면도 다시 굴림")
	club.party[1].pawned_finesse_face = 0
	_check(club.pawn_blocker(club.party[1]) == "한 방문에 두 면까지", "방문당 두 면")
	club.party[1].pawned_finesse_face = 17
	_check(ShellClubRules.redeem_blocker(club.loot, club.party[0]).is_empty() and ShellClubRules.redeem(club.loot, club.party[0])
		and club.loot.gold == 15 and club.party[0].pawned_finesse_face == 0, "25G에 되찾음")
	_check(not ShellClubRules.redeem(club.loot, club.party[0]) and club.loot.gold == 15, "맡긴 면이 없으면 받지 않음")
	_check(ShellClubRules.redeem_blocker(club.loot, club.party[1]) == "골드 부족" and not ShellClubRules.redeem(club.loot, club.party[1])
		and club.party[1].pawned_finesse_face == 17, "골드가 모자라면 그대로")
	var down: ShellClubRules = _club()
	down.party[0].hit_points = 0
	_check(down.pawn(down.party[0]) == 0 and down.pawn_blocker(down.party[0]) == "전투 불능", "쓰러진 아군의 주사위는 못 맡김")
	# 맡긴 면은 동아리의 굴림에서도 빗나간다.
	var rolled: ShellClubRules = _club([4, 17], [6, 20])
	rolled.party[1].pawned_finesse_face = 17
	_check(is_zero_approx(rolled.hit_chance(_spot(17))), "맡긴 면의 칸은 맞힐 수 없음")
	rolled.stake(_spot(17))
	var result: ShellClubRules.RoundResult = rolled.roll()
	_check(result.returned.is_empty() and result.throws[1].face == CombatChecks.Face.ABSOLUTE_FAILURE, "맡긴 면은 절대실패")


## 전투의 판정·확률·피해도 맡긴 면을 절대실패로 센다.
func _test_pawned_rolls() -> void:
	var normal: CombatChecks.RollMode = CombatChecks.RollMode.NORMAL
	var hit: CombatChecks.RollResult = CombatChecks.hit_roll(20, 5, 1, normal, _scripted([17]), 3, 17)
	_check(not hit.success and hit.selected_roll == 1 and hit.face == CombatChecks.Face.ABSOLUTE_FAILURE, "맡긴 면의 명중굴림은 절대실패")
	_check(not CombatChecks.saving_throw(6, 9, 2, normal, _scripted([6]), 0, 6).success, "내성굴림도 같다")
	_check(CombatChecks.damage_roll(20, _scripted([17]), 2, 17) == 3, "피해는 1로 센 눈에 가감을 더함")
	_check(CombatChecks.hit_roll(20, 0, 5, CombatChecks.RollMode.ADVANTAGE, _scripted([17, 9]), 0, 17).selected_roll == 9,
		"유리하면 다른 눈을 고름")
	_check(is_equal_approx(CombatChecks.hit_chance(20, 0, 10, normal), 0.55)
		and is_equal_approx(CombatChecks.hit_chance(20, 0, 10, normal, 0, 17), 0.5), "명중률에서 면 하나가 빠짐")
	_check(is_equal_approx(CombatChecks.save_chance(6, 0, 4, normal, 0, 5), 2.0 / 6.0), "내성 성공률도 같다")
	_check(CombatChecks.standard_value(20) == 11, "AC와 DC의 표준값은 그대로")
	var archer: CombatUnit = _party([CombatUnit.Kind.ARCHER])[0]
	archer.pawned_finesse_face = 9
	_check(archer.get_pawned_face(FINESSE) == 9 and archer.get_pawned_face(CombatUnit.Ability.AGILITY) == 0, "솜씨 주사위에만 있음")
	var units: Array[CombatUnit] = [archer]
	var saved: Dictionary = archer.save_state(units)
	_check(CombatUnit.is_valid_state(saved, 1, Vector2i(8, 8)), "맡긴 면이 있는 유닛의 저장")
	var restored: CombatUnit = _party([CombatUnit.Kind.ARCHER])[0]
	restored.load_state(saved, [restored])
	_check(restored.pawned_finesse_face == 9, "이어해도 맡긴 면이 남음")
	restored.begin_stage(true)
	_check(restored.pawned_finesse_face == 9, "막이 바뀌어도 남음")
	for face: Variant in [1, 18, 20, 21, "9", -1]:
		var broken: Dictionary = saved.duplicate(true)
		broken["pawned_finesse_face"] = face
		_check(not CombatUnit.is_valid_state(broken, 1, Vector2i(8, 8)), "맡길 수 없는 면의 저장은 거부: %s" % [face])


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
		["pawns", 3], ["taken", [true]], ["prizes", []], ["jackpot", {"id": "healing_potion", "stats": {}, "act": 2}], ["jackpot", {}],
		["jackpot_taken", true], ["jackpot", saved.prizes[ShellClubRules.Prize.UNIQUE][0]], ["stakes", [[Vector2i(9, 9), 1]]],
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
	pawned.pawns = 1
	_check(_is_valid(pawned, 2, 1) and not _is_valid(pawned, 2, 0), "맡긴 수와 파티의 맡긴 면이 맞아야 함")
