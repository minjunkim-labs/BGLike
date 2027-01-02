extends SceneTree
## 막 사이의 거점과 상점(#1166). 시설 뽑기, 가격과 흥정, 거래, 저장을 규칙만으로 보고, 실제 게임 장면에서
## 정비 → 거점 → 장착 정비의 순서, 거래마다 하는 저장, 이어하기, 키보드 조작을 본다. 글자 크기와 넘침은 readability_test와 ui_theme_test가 본다.

const HubItems = preload("res://tests/hub_items.gd")
const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const WARRIOR: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
const ARCHER: CombatUnit.Kind = CombatUnit.Kind.ARCHER
const MAGE: CombatUnit.Kind = CombatUnit.Kind.MAGE
## 기획 3장의 표. 종류마다 [1막, 2막] 구매가다.
const PRICES: Dictionary[String, Array] = {"trial_weapon": [40, 60], "trial_armor": [40, 60], "healing_potion": [15, 15],
	"mana_potion": [25, 25], "oil_bottle": [20, 20], "poison_fog_bottle": [25, 25], "water_bottle": [15, 15], "ninth_life": [120, 160]}
const HUB_ERROR: String = "저장한 거점 시설이 전투 상태와 맞지 않음"
## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다 (docs/adr/0003).
var directory: String = "user://tests/hub/%d" % OS.get_process_id()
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
	GameSettings.path = directory + "/settings.cfg"
	# 처음 여는 화면의 안내는 screen_guide_test.gd가 본다.
	GameSettings.set_tutorial(false)
	GameSave.autosave = false
	root.size = Vector2i(1280, 720)
	_test_pick()
	_test_deal_table()
	_test_prices()
	_test_stock()
	_test_next_act_gear()
	_test_unique_slot()
	_test_trades()
	_test_deal()
	_test_state_validation()
	await _test_flow()
	await _test_pause_while_rolling()
	await _test_shown_values()
	await _test_item_preview()
	await _test_fallen_ally_and_full_bag()
	await _test_no_hub()
	await _test_receivers()
	await _test_unique_once_a_run()
	await _test_older_stock()
	await _test_bad_saves()
	for file: String in [GameSave.path, GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	print("Hub: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


# --- 규칙 ---


func _test_pick() -> void:
	var dice: CombatDice = CombatDice.new()
	dice.seed = 1
	var open: Array[String] = _open_facilities()
	var none: Array[String] = []
	var picked: Dictionary[String, bool] = {}
	for index: int in range(60):
		picked[HubFacilities.pick(none, dice)] = true
	_check(picked.size() == open.size() and picked.has_all(open), "열린 시설만 뽑고 모두 나올 수 있음: %s" % [picked.keys()])
	for id: String in open:
		var others: Array[String] = open.filter(func(other: String) -> bool: return other != id)
		_check(HubFacilities.pick(others, dice) == id, "이미 나온 시설은 다시 뽑지 않음: %s" % id)
	_check(HubFacilities.pick(open, dice).is_empty(), "남은 시설이 없으면 거점이 없음")
	for id: String in open:
		var screen: HubScreen = HubFacilities.make_screen(id)
		_check(HubFacilities.make_rules(id) != null and screen != null, "켜진 시설에는 규칙과 화면이 있음: %s" % id)
		screen.free()
	_check(open.size() == 3, "상점, 조개 수집 동아리, 재련소가 모두 켜져 있음")
	_check(not HubFacilities.is_open("없음") and not HubFacilities.is_open(null), "모르는 id는 닫혀 있음")


func _open_facilities() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(HubFacilities.FACILITIES.keys().filter(HubFacilities.is_open))
	return ids


## 3-3: 절대실패는 20% 손해, 나머지는 (눈-1)% 이득, 절대성공은 25% 이득.
func _test_deal_table() -> void:
	_check(ShopRules.gain_percent(4, 1) == -20 and ShopRules.gain_percent(20, 1) == -20, "절대실패는 20% 손해")
	for row: Array in [[4, 2], [6, 5], [8, 8], [10, 11]]:
		_check(ShopRules.gain_percent(row[0], row[0]) == row[1], "d%d의 최댓값은 절대성공이 아니라 %d%%" % row)
	_check(ShopRules.gain_percent(12, 11, 1) == 13 and ShopRules.gain_percent(12, 12, 1) == 25, "절대성공 1면인 d12는 면 12만 절대성공")
	for face: int in range(2, 18):
		_check(ShopRules.gain_percent(20, face, 3) == face + 3, "d20의 눈 %d는 %d%%" % [face + 4, face + 3])
	for face: int in [18, 19, 20]:
		_check(ShopRules.gain_percent(20, face, 3) == 25, "절대성공 3면인 d20의 면 %d는 25%%" % face)


func _test_prices() -> void:
	var shop: ShopRules = _shop([WARRIOR, MAGE])
	shop.party[1].absolute_faces[CombatUnit.Ability.INTELLIGENCE] = 3
	for id: String in PRICES:
		for act: int in [1, 2]:
			var price: int = PRICES[id][act - 1]
			shop.stock[0] = _item(shop.loot, id, act)
			_check(shop.buy_price(0) == price and shop.sell_price(shop.stock[0]) == price / 2,
				"%s %d막: 구매 %d, 판매는 절반을 내림한 %d" % [id, act, shop.buy_price(0), shop.sell_price(shop.stock[0])])
	var weak: Dictionary = shop.loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1}, 1)
	var strong: Dictionary = shop.loot.make_item("trial_weapon", {"attack_bonus": 3, "damage_bonus": 3}, 1)
	_check(shop.base_price(weak) == shop.base_price(strong), "값은 굴린 수치와 상관없음")
	# 모든 눈에서 내림한 정수 골드다. 0.5를 부동소수점으로 곱하다 1 어긋나지 않게 정수로 센다.
	for ally: int in [0, 1]:
		var sides: int = shop.die_sides(ally)
		for face: int in range(1, sides + 1):
			var gain: int = ShopRules.gain_percent(sides, face, shop.die_absolutes(ally))
			for id: String in PRICES:
				for act: int in [1, 2]:
					var item: Dictionary = _item(shop.loot, id, act)
					var base: int = PRICES[id][act - 1]
					shop.stock[0] = item
					shop.deal_ally = ally
					shop.deal_face = face
					shop.deal = ShopRules.HAGGLE
					var haggled: Array[int] = [shop.buy_price(0), shop.sell_price(item)]
					shop.deal = ShopRules.APPRAISE
					var appraised: Array[int] = [shop.buy_price(0), shop.sell_price(item)]
					_check(haggled == [_floor(base * (100 - gain), 100), _floor(base, 2)]
						and appraised == [base, _floor(base * (100 + gain), 200)],
						"%s %d막, d%d의 면 %d: 흥정 %s, 감정 %s" % [id, act, sides, face, haggled, appraised])
	_free_party(shop)


## 몫을 나머지에서 거꾸로 구해, 규칙의 셈과 다른 방법으로 내림한다.
func _floor(top: int, bottom: int) -> int:
	return (top - posmod(top, bottom)) / bottom


func _test_stock() -> void:
	var potions: Dictionary[String, int] = {}
	for index: int in range(200):
		var shop: ShopRules = _shop([WARRIOR, ARCHER], index % 2 + 1, index + 1)
		_check(shop.stock.size() == 4 and shop.sold == [false, false, false, false], "진열은 네 칸, 모두 팔기 전")
		for slot: int in range(4):
			var item: Dictionary = shop.stock[slot]
			_check(shop.loot.is_valid_item(item) and item.act == index % 2 + 1 and shop.loot.is_unique(item) == (slot == 2)
				and (slot == 2 or shop.loot.kind_of(item) == ["weapon", "armor", "", "potion"][slot]), "%d번 칸은 정해진 종류의 이번 막 아이템: %s" % [slot, item])
		_check(shop.party.any(func(unit: CombatUnit) -> bool: return shop.loot.suits(unit, shop.stock[0])), "무기는 파티의 직업이 쓰는 것만")
		potions[shop.stock[3].id] = potions.get(shop.stock[3].id, 0) + 1
		_free_party(shop)
	_check(potions.size() == 4 and not potions.has("mana_potion"), "마법사가 없으면 물약 칸에 마나 물약을 뺀 네 종류가 나옴: %s" % potions)
	var with_mage: Dictionary[String, bool] = {}
	for index: int in range(60):
		var shop: ShopRules = _shop([WARRIOR, CombatUnit.Kind.MAGE], 1, index + 1)
		with_mage[shop.stock[3].id] = true
		_free_party(shop)
	_check(with_mage.has("mana_potion"), "마법사가 있으면 물약 칸에 마나 물약도 나옴: %s" % with_mage)
	var first: ShopRules = _shop([WARRIOR, ARCHER], 1, 77)
	var second: ShopRules = _shop([WARRIOR, ARCHER], 1, 77)
	_check(first.stock == second.stock, "같은 주사위면 같은 진열")
	_free_party(first)
	_free_party(second)


## #1201: 진열한 장비의 수치는 다음 막의 범위를 모두 쓰고, 사는 값, 판매가, 분해 재련석은 얻은 거점의 막을 따른다.
func _test_next_act_gear() -> void:
	for act: int in [1, 2]:
		var seen: Dictionary[String, Dictionary] = {}
		for index: int in range(400):
			var shop: ShopRules = _shop([WARRIOR, ARCHER, MAGE], act, index + 1)
			for slot: int in range(3):
				var item: Dictionary = shop.stock[slot]
				for stat: String in item.stats:
					if stat != "used":
						seen.get_or_add(stat, {})[item.stats[stat]] = true
				_check(shop.buy_price(slot) == ([120, 160] if slot == 2 else [40, 60])[act - 1], "%d막 뒤 %s의 값은 그대로: %d" % [act, item.id, shop.buy_price(slot)])
			_free_party(shop)
		for stat: String in HubItems.GEAR_VALUES:
			var values: Array = seen.get(stat, {}).keys()
			values.sort()
			_check(values == HubItems.GEAR_VALUES[stat][act - 1], "%d막 뒤 거점의 %s: %s" % [act, stat, values])
		_check(seen.size() == HubItems.GEAR_VALUES.size(), "표에 없는 수치가 없음: %s" % [seen.keys()])
		# 산 무기를 되팔면 반값이고, 분해하면 얻은 거점의 막만큼 재련석이 나온다.
		var shop: ShopRules = _shop([WARRIOR, MAGE], act)
		shop.loot.gold = 1000
		_check(shop.buy(0) and shop.buy(1) and shop.buy(2), "장비 셋을 삼")
		var forge: ForgeRules = ForgeRules.new()
		forge.enter(shop.loot, shop.party, shop.dice, act)
		_check([0, 1, 2].map(func(slot: int) -> int: return shop.sell_price(shop.loot.bag[slot])) == [[20, 20, 60], [30, 30, 80]][act - 1],
			"%d막 뒤에 산 장비는 반값에 팔림" % act)
		_check([forge.dismantle("bag", 0), forge.dismantle("bag", 0), forge.dismantle("bag", 0)] == [[2, 2, 8], [3, 3, 8]][act - 1],
			"%d막 뒤에 산 장비의 재련석" % act)
		_free_party(shop)


## 3-1: 유니크 칸은 파티가 쓸 수 있고 이번 런에 얻은 적 없는 것 하나다. 팔아도 다시 나오지 않고, 후보가 없으면 빈 칸이다(#1169).
func _test_unique_slot() -> void:
	for case: Array in [[[WARRIOR, ARCHER], 7], [[WARRIOR, MAGE], 6], [[ARCHER, MAGE], 6]]:
		var kinds: Array[CombatUnit.Kind] = []
		kinds.assign(case[0])
		var seen: Dictionary[String, bool] = {}
		for index: int in range(150):
			var shop: ShopRules = _shop(kinds, 1, index + 1)
			var item: Dictionary = shop.stock[2]
			seen[item.id] = true
			_check(shop.party.any(func(unit: CombatUnit) -> bool: return shop.loot.suits(unit, item)), "파티의 직업에 맞는 유니크만: %s" % item.id)
			_free_party(shop)
		_check(seen.size() == case[1], "파티 %s의 유니크 %d개가 모두 나옴: %s" % [kinds, case[1], seen.keys()])
	var shop: ShopRules = _shop([WARRIOR, MAGE])
	var id: String = shop.stock[2].id
	shop.loot.gold = 119
	_check(shop.buy_price(2) == 120 and not shop.buy(2) and shop.loot.earned_uniques.is_empty(), "유니크는 120골드이고, 못 사면 기록하지 않음")
	shop.loot.gold = 120
	_check(shop.buy(2) and shop.loot.bag == [shop.stock[2]] and shop.loot.earned_uniques == [id], "사면 가방에 들어가고 이번 런의 기록에 남음")
	_check(shop.sell(0) and shop.loot.gold == 60 and shop.loot.earned_uniques == [id], "반값에 팔아도 기록은 남음")
	for index: int in range(60):
		_check(_restock(shop, index).stock[2].id != id, "판 유니크는 다시 나오지 않음")
	shop.loot.earned_uniques.assign(shop.loot.item_ids().filter(shop.loot.is_unique))
	var empty: ShopRules = _restock(shop, 1)
	empty.loot.gold = 999
	_check(empty.stock[2].is_empty() and empty.stock.size() == 4 and not empty.can_buy(2) and not empty.buy(2) and empty.can_buy(3), "후보가 없으면 유니크 칸만 비고 살 수 없음")
	var party: Array = [{"kind": WARRIOR, "hit_points": 5}, {"kind": MAGE, "hit_points": 5}]
	var saved: Dictionary = empty.save_state().duplicate(true)
	_check(empty.is_valid_state(saved, empty.loot, 1, party) and empty.unique_offers(saved).is_empty(), "빈 유니크 칸의 저장은 정상")
	saved.sold[2] = true
	_check(not empty.is_valid_state(saved, empty.loot, 1, party), "빈 칸을 샀다는 저장 거부")
	saved = empty.save_state().duplicate(true)
	saved.stock[3] = {}
	_check(not empty.is_valid_state(saved, empty.loot, 1, party), "유니크가 아닌 칸은 비어 있을 수 없음")
	_free_party(shop)


## 같은 가방과 기록으로 새로 연 상점.
func _restock(shop: ShopRules, dice_seed: int) -> ShopRules:
	var next: ShopRules = ShopRules.new()
	var dice: CombatDice = CombatDice.new()
	dice.seed = dice_seed
	next.enter(shop.loot, shop.party, dice, shop.act)
	next.begin()
	return next


func _test_trades() -> void:
	var shop: ShopRules = _shop([WARRIOR, MAGE])
	var commits: Array[int] = [0]
	shop.committed.connect(func() -> void: commits[0] += 1)
	shop.loot.gold = 39
	_check(not shop.can_buy(0) and not shop.buy(0) and shop.loot.gold == 39 and shop.loot.bag.is_empty() and commits[0] == 0,
		"골드가 1 모자라면 아무것도 바뀌지 않음")
	shop.loot.gold = 40
	_check(shop.buy(0) and shop.loot.gold == 0 and shop.loot.bag == [shop.stock[0]] and commits[0] == 1, "꼭 맞는 골드로 사면 가방에 들어감")
	shop.loot.gold = 500
	_check(not shop.buy(0) and shop.loot.gold == 500 and commits[0] == 1, "산 칸은 다시 살 수 없음")
	shop.loot.bag[0].stats.attack_bonus = 99
	_check(shop.stock[0].stats.attack_bonus != 99, "가방의 아이템은 진열과 따로인 사본")
	while shop.loot.bag.size() < shop.loot.bag_limit():
		shop.loot.bag.append(shop.loot.make_item("healing_potion"))
	_check(not shop.can_buy(1) and not shop.buy(1) and shop.loot.gold == 500, "가방이 가득 차면 살 수 없음")
	_check(shop.sell(shop.loot.bag.size() - 1) and shop.loot.gold == 507 and shop.can_buy(1), "하나 팔면 15의 절반을 내림한 7골드와 빈 칸이 생김")
	_check(not shop.sell(-1) and not shop.sell(99) and not shop.buy(-1) and not shop.buy(4), "없는 칸은 거래하지 않음")
	_check(commits[0] == 2, "확정한 거래마다 한 번 알림")

	# 장착한 장비는 그 자리만 비우고 판다. 방어구를 팔아 최대 HP가 줄어도 잃은 HP는 그대로다.
	var wearer: CombatUnit = shop.party[0]
	wearer.weapon = shop.loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 3}, 2)
	wearer.armor = shop.loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 5}, 1)
	wearer.hit_points = wearer.get_max_hit_points() - 3
	var bag: Array = shop.loot.bag.duplicate(true)
	var bare: int = wearer.get_max_hit_points() - 5
	_check(shop.sell_worn(0, "armor") and shop.loot.gold == 527 and wearer.armor.is_empty() and not wearer.weapon.is_empty()
		and wearer.get_max_hit_points() == bare and wearer.hit_points == bare - 3, "장착한 방어구를 팔면 그것만 빠지고 잃은 HP는 그대로")
	_check(shop.sell_worn(0, "weapon") and shop.loot.gold == 557 and wearer.weapon.is_empty() and shop.loot.bag == bag, "장착한 2막 무기도 판매가는 같고 가방은 그대로")
	_check(not shop.sell_worn(0, "weapon") and not shop.sell_worn(0, "potion") and not shop.sell_worn(-1, "armor") and not shop.sell_worn(2, "armor")
		and shop.loot.gold == 557 and commits[0] == 4, "빈 자리와 없는 아군은 팔지 않음")
	_free_party(shop)


func _test_deal() -> void:
	var shop: ShopRules = _shop([WARRIOR, MAGE])
	_check(shop.die_sides(0) == 4 and shop.die_sides(1) == 8, "전사는 지능 d4, 마법사는 d8")
	shop.party[0].armor = {"stats": {"intelligence_modifier": 2}}
	shop.party[1].hit_points = 0
	_check(not shop.can_roll(1) and not shop.make_deal(ShopRules.HAGGLE, 1), "쓰러진 아군은 굴릴 수 없음")
	_check(not shop.make_deal("훔치기", 0) and not shop.make_deal(ShopRules.HAGGLE, 2) and not shop.has_dealt(), "모르는 행동과 없는 아군은 거부")
	var faces: Dictionary[int, bool] = {}
	for roll: int in range(60):
		shop.deal = ""
		_check(shop.make_deal(ShopRules.APPRAISE, 0) and shop.deal_ally == 0 and shop.has_dealt(), "살아 있는 아군은 굴림")
		faces[shop.deal_face] = true
	var rolled: Array = faces.keys()
	rolled.sort()
	_check(rolled == [1, 2, 3, 4], "장비의 지능 가감이 있어도 d4의 면 그대로: %s" % [rolled])
	var face: int = shop.deal_face
	_check(not shop.make_deal(ShopRules.HAGGLE, 0) and not shop.make_deal(ShopRules.APPRAISE, 0) and shop.deal == ShopRules.APPRAISE
		and shop.deal_face == face, "흥정과 감정은 합쳐서 한 번")
	_check(shop.buy_percent() == 0 and shop.sell_percent() == ShopRules.gain_percent(4, face), "감정은 판매가만 바꿈")
	_free_party(shop)


func _saved_member(kind: CombatUnit.Kind, hit_points: int) -> Dictionary:
	return {"kind": kind, "ally": true, "hit_points": hit_points, "growth": CombatGrowth.new().save_state()}


func _test_state_validation() -> void:
	var shop: ShopRules = _shop([WARRIOR, MAGE])
	var party: Array = [_saved_member(WARRIOR, 5), _saved_member(MAGE, 0)]
	var fresh: Dictionary = shop.save_state().duplicate(true)
	_check(shop.is_valid_state(fresh, shop.loot, 1, party), "처음 도착한 상점의 저장은 정상")
	var dealt: Dictionary = fresh.merged({"deal": "haggle", "deal_ally": 0, "deal_face": 4}, true)
	_check(shop.is_valid_state(dealt, shop.loot, 1, party), "흥정한 저장은 정상")
	var unique: Array = fresh.stock.duplicate(true)
	unique[1] = shop.loot.make_item("ninth_life", {}, 1)
	var plain: Array = fresh.stock.duplicate(true)
	plain[2] = fresh.stock[1]
	var swapped: Array = [fresh.stock[1], fresh.stock[0], fresh.stock[2], fresh.stock[3]]
	for change: Dictionary in [{"stock": []}, {"stock": null}, {"stock": fresh.stock.slice(0, 3)}, {"stock": unique}, {"stock": plain}, {"stock": swapped}, {"sold": [false, false, false]}, {"sold": [0, 0, 0, 0]},
			{"deal": "훔치기", "deal_ally": 0, "deal_face": 2}, {"deal": "haggle"}, {"deal": 1}, {"deal_face": 3}, {"deal_ally": 0},
			{"deal": "haggle", "deal_ally": 1, "deal_face": 5}, {"deal": "haggle", "deal_ally": 2, "deal_face": 2}, {"deal": "haggle", "deal_ally": 0, "deal_face": 5},
			{"deal": "haggle", "deal_ally": 0, "deal_face": 0}, {"deal": "haggle", "deal_ally": 0, "deal_face": 2.0}, {"더": 1}]:
		_check(not shop.is_valid_state(fresh.merged(change, true), shop.loot, 1, party), "잘못된 상점 저장 거부: %s" % [change])
	_check(not shop.is_valid_state(fresh, shop.loot, 2, party), "다른 막의 진열 거부")
	party[1].hit_points = 9
	_check(shop.is_valid_state(fresh.merged({"deal": "haggle", "deal_ally": 1, "deal_face": 8}, true), shop.loot, 1, party)
		and not shop.is_valid_state(fresh.merged({"deal": "haggle", "deal_ally": 1, "deal_face": 9}, true), shop.loot, 1, party),
		"d8의 면은 8까지만 저장")
	var again: ShopRules = ShopRules.new()
	again.load_state(dealt)
	_check(again.save_state() == dealt, "저장한 상태로 되돌림")
	_free_party(shop)


# --- 게임 장면 ---


## 1막 마지막 승리 → 상점 → 정비 → 2막. 거래마다 저장하고, 어디서 꺼도 거래를 되돌릴 수 없다.
func _test_flow() -> void:
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	var loot: CombatLoot = battle.loot
	loot.gold = 100
	GameSave.autosave = true
	await _win(battle)
	# 결과 창이나 정비에서 껐다 켜도 진열을 새로 뽑지 못한다.
	await process_frame
	var before: Dictionary = GameSave.read().sections
	var bag_before: Array = battle.loot.bag.duplicate(true)
	_to_hub(battle)
	var expected: Array = battle.hub_screen.rules.stock.duplicate(true)
	GameSave.write(1, 3, before)
	battle = await _resume(battle)
	loot = battle.loot
	_check(battle.hub_screen == null and battle.hud.is_result_open() and loot.bag == bag_before, "결과 창의 저장은 결과 창으로 이어짐")
	_to_hub(battle)
	_check(battle.hub_screen.rules.stock == expected, "결과 창으로 돌아가도 같은 진열")
	GameSave.write(1, 3, before)
	battle = await _resume(battle)
	GameSave.autosave = true
	# 정비가 먼저다. 보상은 정비를 마칠 때 가방에 들어가고, 정비에서 이어해도 거점을 건너뛰지 않는다.
	battle.call("_confirm_result")
	var preparation: CombatPreparation = battle.preparation
	_check(battle.hub_screen == null and preparation.visible and preparation.continue_button.text == "거점으로"
		and battle.progress.facilities.is_empty(), "1막을 깨고 보상을 확인하면 정비가 먼저 열림")
	battle.call("_save_now")
	battle = await _resume(battle)
	GameSave.autosave = true
	preparation = battle.preparation
	_check(preparation.visible and preparation.continue_button.text == "거점으로", "이어한 정비에서도 거점이 남아 있음")
	loot = battle.loot
	var bag: Array = loot.bag.duplicate(true)
	bag.append_array(battle.progress.rewards)
	var gold: int = loot.gold
	# 정비를 마치는 버튼을 키보드로 잇달아 눌러도 상점을 지나치거나 무엇을 사지 않는다.
	preparation.continue_button.grab_focus()
	await _press(KEY_ENTER)
	if preparation.discard_dialog.visible:
		preparation.discard_dialog.get_ok_button().grab_focus()
	for index: int in range(4):
		await _press(KEY_ENTER)
	var shop: ShopScreen = battle.hub_screen as ShopScreen
	_check(shop != null and not battle.preparation.visible, "정비를 마치면 상점이 열림")
	_check(loot.gold == gold and loot.bag == bag and not shop.shop.has_dealt(), "정비에서 받은 보상을 상점에서 팔 수 있고, Enter를 잇달아 눌러도 사거나 굴리지 않음")
	_check(battle.progress.facilities == ["shop"] and shop.rules.act == 1, "나온 시설을 기록하고 막 깬 막으로 값을 정함")
	_check(not (battle.hud as Control).visible and GameMusic.current(self) == GameMusic.CALM, "상점에서는 전투 화면을 숨기고 차분한 곡")
	await _check_saved(battle, "도착")
	var stock: Array = shop.shop.stock.duplicate(true)

	# 키보드만으로 물건을 고르고 산다.
	(shop.find_child("Stock3", true, false) as Control).grab_focus()
	await _press(KEY_ENTER)
	_check(shop.selected == "Stock3" and shop.find_child("Buy", true, false) != null and loot.gold == gold, "Enter 한 번은 고르기만 함")
	(shop.find_child("Buy", true, false) as Control).grab_focus()
	await _press(KEY_ENTER)
	_check(shop.shop.sold[3] and loot.gold == gold - shop.shop.base_price(stock[3]) and loot.bag.back() == stock[3], "구매 버튼으로 사면 가방에 들어감")
	_check(root.gui_get_focus_owner() != null and shop.is_ancestor_of(root.gui_get_focus_owner()), "사고 난 뒤에도 포커스가 상점 안에 남음")
	for index: int in range(3):
		await _press(KEY_ENTER)
	_check(loot.gold == gold - shop.shop.base_price(stock[3]), "잇달아 눌러도 하나만 삼")
	await _check_saved(battle, "구매")

	# 굴림은 연출이 끝나기 전에 이미 저장돼 있다.
	shop.choose("Haggle1")
	(shop.find_child("Roll", true, false) as Button).pressed.emit()
	var face: int = shop.shop.deal_face
	_check(shop.locked and face > 0 and GameSave.read().sections.hub.deal_face == face, "굴리는 동안 꺼도 같은 눈")
	shop.leave_button.pressed.emit()
	var card: Button = shop.find_child("Stock0", true, false) as Button
	card.button_pressed = true
	card.pressed.emit()
	_check(battle.hub_screen == shop and shop.selected.is_empty() and not card.button_pressed, "굴리는 동안에는 나가거나 고를 수 없음")
	_check((shop.find_child("Price0", true, false) as Label).text == "40", "연출이 끝나기 전에는 바뀐 값을 보이지 않음")
	await _until_rolled(shop)
	_check(not shop.locked and (shop.find_child("Price0", true, false) as Label).text == str(shop.shop.buy_price(0))
		and shop.find_child("DealResult", true, false) != null and shop.find_child("Haggle0", true, false) == null, "굴린 뒤에는 결과와 바뀐 값만 보임")
	_check(shop.find_child("DealResult", true, false).get_parent().find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.text.ends_with(" d%d" % shop.shop.die_sides(shop.shop.deal_ally))), "굴린 주사위의 면 수가 결과에 남음")

	# 이어하면 같은 진열, 산 칸, 흥정이 남고 다시 굴릴 수 없다.
	battle = await _check_saved(battle, "흥정")
	shop = battle.hub_screen
	loot = battle.loot
	_check(shop.shop.stock == stock and shop.shop.sold == [false, false, false, true] and shop.shop.deal_face == face
		and not shop.shop.make_deal(ShopRules.HAGGLE, 0), "이어해도 흥정을 되돌리거나 다시 할 수 없음")

	# 팔기
	gold = loot.gold
	var price: int = shop.shop.sell_price(loot.bag[0])
	var count: int = loot.bag.size()
	shop.choose("Bag0")
	_check((shop.find_child("Sell", true, false) as Button).get_meta(&"press_cue", &"") == &"coins", "판매 버튼은 동전 소리를 냄")
	(shop.find_child("Sell", true, false) as Button).pressed.emit()
	_check(loot.gold == gold + price and loot.bag.size() == count - 1 and shop.selected.is_empty(), "판매하면 골드를 받고 고른 칸이 풀림")
	battle = await _check_saved(battle, "판매")

	# 장착한 장비는 누가 무엇을 잃는지 보이고, 확인 창을 거쳐 판다.
	shop = battle.hub_screen
	loot = battle.loot
	battle.party[1].armor = loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 5})
	battle.party[1].weapon = {}
	shop.refresh()
	_check(shop.find_child("Worn_weapon_1", true, false) == null, "빈 장비 자리는 고를 수 없음")
	gold = loot.gold
	price = shop.shop.sell_price(battle.party[1].armor)
	shop.choose("Worn_armor_1")
	var losses: Array[String] = _texts(shop.detail.find_child("Losses", true, false))
	_check("▼2" in losses and "▼5" in losses and "장착 중" in _texts(shop.detail), "팔면 잃는 방어와 최대 HP: %s" % [losses])
	(shop.find_child("Sell", true, false) as Button).pressed.emit()
	_check(shop.sell_dialog.visible and shop.sell_dialog.get_cancel_button().has_focus() and loot.gold == gold
		and (shop.sell_dialog.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
			return label.text.begins_with("%s: " % battle.party[1].get_short_name()))), "누구의 장비인지 되묻고 돌아가기를 먼저 고름")
	shop.sell_dialog.canceled.emit()
	_check(not shop.sell_dialog.visible and loot.gold == gold and not battle.party[1].armor.is_empty(), "돌아가면 그대로임")
	(shop.find_child("Sell", true, false) as Button).pressed.emit()
	shop.sell_dialog.confirmed.emit()
	_check(loot.gold == gold + price and battle.party[1].armor.is_empty() and shop.find_child("Worn_armor_1", true, false) == null
		and shop.selected.is_empty() and shop.is_ancestor_of(root.gui_get_focus_owner()), "확인하면 골드를 받고 자리가 비며 포커스가 상점 안에 남음")
	battle = await _check_saved(battle, "장착 장비 판매")
	_check(battle.party[1].armor.is_empty() and battle.loot.gold == gold + price, "이어해도 판 장비가 돌아오지 않음")

	# 산 무기를 다음 막 전에 낄 수 있게, 나가면 정비가 한 번 더 열린다. 그 저장에서 이어하면 상점으로 돌아가지 않는다.
	var bought: Dictionary = battle.loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 3})
	battle.loot.bag.assign([bought])
	battle.party[0].weapon = {}
	battle.hub_screen.leave_button.pressed.emit()
	await process_frame
	_check(battle.hub_screen == null and battle.preparation.visible and battle.hud.visible
		and battle.preparation.rewards.is_empty() and battle.preparation.continue_button.text == "다음 막 시작", "나가면 장착할 정비가 열리고 보상을 다시 주지 않음")
	_check((battle.preparation.find_child("BagItem0", true, false) as Control).has_focus(), "Enter를 잇달아 눌러 장착을 지나치지 않게 산 것부터 가리킴")
	var saved: Dictionary = GameSave.read().sections
	_check(not saved.has("hub") and saved.has("preparation"), "정비를 저장하고 상점 진행은 지움")
	battle = await _resume(battle)
	_check(battle.hub_screen == null and battle.preparation.visible and battle.progress.facilities == ["shop"], "이어하면 정비부터")
	battle.preparation.receive_from_bag(0, 0)
	_check(battle.party[0].weapon == bought and battle.loot.bag.is_empty(), "상점에서 산 무기를 다음 막 전에 낌")
	battle.preparation.continue_button.pressed.emit()
	battle.preparation.discard_dialog.confirmed.emit()
	await process_frame
	_check(battle.progress.stage_index == 3 and battle.hub_screen == null, "두 번째 정비를 마치면 거점을 다시 열지 않고 2막")
	GameSave.autosave = false
	await _close(battle)


## 주사위가 구르는 동안 메뉴를 열면 굴림도 멈추고, 닫으면 이어져 포커스가 남는다. 타이틀로 나가도 오류가 없다.
func _test_pause_while_rolling() -> void:
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	await _win(battle)
	_to_hub(battle)
	var shop: ShopScreen = battle.hub_screen
	var menu: PauseMenu = battle.pause_menu
	shop.choose("Haggle1")
	(shop.find_child("Roll", true, false) as Control).grab_focus()
	await _press(KEY_ENTER)
	await _press(KEY_ESCAPE)
	_check(menu.visible and shop.locked, "굴리는 동안에도 Esc로 메뉴가 열림")
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.3).timeout
	_check(shop.locked, "메뉴가 열려 있는 동안 주사위도 멈춤")
	await _press(KEY_ESCAPE)
	await _until_rolled(shop)
	var focused: Control = root.gui_get_focus_owner()
	_check(not menu.visible and not shop.locked and focused != null and shop.is_ancestor_of(focused), "메뉴를 닫으면 굴림이 끝나고 포커스가 상점에 남음")
	await _close(battle)

	battle = await _battle([WARRIOR, MAGE], 2)
	await _win(battle)
	_to_hub(battle)
	shop = battle.hub_screen
	shop.choose("Appraise0")
	(shop.find_child("Roll", true, false) as Button).pressed.emit()
	await process_frame
	current_scene.get_parent().remove_child(current_scene)
	await process_frame
	await process_frame
	_check(shop.locked, "굴리는 동안 화면을 떠나면 다시 그리지 않음")
	battle.get_parent().free()


## 눈마다의 결과, 굴린 결과, 장비 비교처럼 플레이어가 믿고 고르는 글이 규칙과 같다.
func _test_shown_values() -> void:
	# 눈마다의 결과가 갈리게 큰 주사위로 본다.
	MonsterBaseline.use_grown_dice()
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	battle.party[1].absolute_faces[CombatUnit.Ability.INTELLIGENCE] = 3
	battle.party[0].weapon = battle.loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 3})
	await _win(battle)
	var same: Dictionary = battle.loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2})
	battle.party[0].armor = same.duplicate(true)
	_to_hub(battle)
	var shop: ShopScreen = battle.hub_screen
	for case: Array in [["Haggle0", ["25%", "+20%", "75%", "0 ~ -2%"]], ["Haggle1", ["5%", "+20%", "80%", "-5 ~ -20%", "15%", "-25%"]],
			["Appraise1", ["5%", "-20%", "80%", "+5 ~ +20%", "15%", "+25%"]]]:
		shop.choose(case[0])
		var shown: Array[String] = _texts(shop.detail)
		_check(case[1].all(func(text: String) -> bool: return text in shown), "%s의 눈마다의 결과: %s" % [case[0], shown])
	for case: Array in [["haggle", 1, "구매가 +20%", UiType.BAD_COLOR], ["haggle", 5, "구매가 -8%", UiType.GOOD_COLOR],
			["appraise", 1, "판매가 -20%", UiType.BAD_COLOR], ["appraise", 20, "판매가 +25%", UiType.GOOD_COLOR]]:
		shop.shop.deal = case[0]
		shop.shop.deal_ally = 1
		shop.shop.deal_face = case[1]
		shop.refresh()
		var result: Label = shop.find_child("DealResult", true, false) as Label
		_check(result.text == case[2] and result.get_theme_color("font_color") == case[3], "굴린 결과: %s" % result.text)
	shop.shop.stock[0] = battle.loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 1})
	shop.refresh()
	shop.choose("Stock0")
	_check(shop.detail.find_child("Compare1", true, false) == null and _texts(shop.detail.find_child("Compare0", true, false)) == ["▲1", "▼2"],
		"살 무기는 낄 수 있는 아군의 지금 무기와 견줌")
	# 고르지 않아도 진열대의 수치 색과 얼굴 옆 화살표로 낫고 못함이 보인다.
	var sword: Control = shop.find_child("Stock0", true, false) as Control
	_check(_color_of(sword, "+2") == ItemComparison.BETTER_COLOR and _color_of(sword, "+1") == ItemComparison.WORSE_COLOR, "오르는 명중은 초록, 내리는 피해는 빨강")
	_check(sword.find_child("Wearers", true, false).get_child_count() == 1 and _arrows(sword) == 2, "낄 수 있는 전사만 세우고 얼굴 아래에 ▲와 ▼가 하나씩")
	# 회복을 주는 무기를 끼고 있으면 물건의 두 수치가 모두 올라도 잃는 회복이 얼굴 아래 ▼로 남는다.
	battle.party[0].weapon = battle.loot.make_item("honor_recovery", {"attack_bonus": 1, "damage_bonus": 0, "heal_die": 6})
	shop.refresh()
	sword = shop.find_child("Stock0", true, false) as Control
	_check(_color_of(sword, "+1") == ItemComparison.BETTER_COLOR and _arrows(sword) == 2, "바꾸면 잃는 수치를 진열대에서도 알림")
	shop.shop.sold[0] = true
	shop.refresh()
	sword = shop.find_child("Stock0", true, false) as Control
	_check(sword.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is UiType.Glyph).size() == _arrows(sword),
		"산 물건은 수치 옆에 화살표가 없음")
	shop.shop.sold[0] = false
	for kind: CombatUnit.Kind in CombatUnitDefinitions.playable_allies():
		_check(ItemComparison.FACES.has(CombatUnitDefinitions.for_unit(kind, true)["art_id"]), "고를 수 있는 직업마다 진열대에 세울 얼굴이 있음")
	shop.shop.stock[1] = same.duplicate(true)
	shop.refresh()
	var armor: Control = shop.find_child("Stock1", true, false) as Control
	_check(armor.find_child("Wearers", true, false).get_child_count() == 2 and _arrows(armor) == 1
		and _color_of(armor, "+2") == ItemComparison.BETTER_COLOR, "같은 방어구를 낀 전사는 화살표가 없고 맨몸인 마법사는 오름")
	battle.party[1].armor = battle.loot.make_item("trial_armor", {"defense_bonus": 2, "max_hit_points": 3})
	battle.party[0].armor = {}
	shop.refresh()
	_check(_color_of(shop.find_child("Stock1", true, false), "+2") == UiType.VALUE_COLOR, "한 명은 오르고 한 명은 내리면 색을 칠하지 않음")
	# 뒤에 숨은 전투는 상점에서 누른 전투 단축키를 받지 않는다.
	var threat: bool = battle.get("threat_visible")
	await _press(KEY_T)
	_check(battle.get("threat_visible") == threat, "상점에서 T는 적 공격 범위를 켜지 않음")
	await _close(battle)
	MonsterBaseline.use_starting_dice()


## 가리킨 아이템은 아래 칸에 나온다. 떠 있는 설명이 다른 글자를 가리지 않고, 고르기 전과 뒤에 배치가 그대로다. F는 조건을 펼치고 접는다.
func _test_item_preview() -> void:
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	var loot: CombatLoot = battle.loot
	await _win(battle)
	_to_hub(battle)
	var unique: Dictionary = loot.make_item("bracken_armor", {"defense_bonus": 3, "max_hit_points": 6})
	loot.bag.clear()
	for index: int in range(ShopScreen.BAG_COLUMNS + 1):
		loot.bag.append(unique)
	var shop: ShopScreen = battle.hub_screen
	shop.shop.stock[2] = unique
	for locale: String in ["en", "ko"]:
		TranslationServer.set_locale(locale)
		shop.choose("")
		shop.refresh()
		await process_frame
		await process_frame
		var body: Rect2 = shop.body.get_global_rect()
		var panel: Rect2 = shop.detail_panel.get_global_rect()
		_check(shop.detail_panel.visible and shop.detail.find_child("Buy", true, false) == null, "%s: 고르기 전에도 아래 칸이 비지 않고, 살 수는 없음" % locale)
		for cell_name: String in ["Stock0", "Stock2", "Stock3", "Bag0", "Bag6"]:
			var cell: Control = shop.find_child(cell_name, true, false) as Control
			var item: Dictionary = shop.shop.stock[int(cell_name[5])] if cell_name.begins_with("Stock") else unique
			cell.mouse_entered.emit()
			await create_timer(0.6).timeout
			_check(loot.name_of(item) in _texts(shop.detail) and not shop.tooltip.visible, "%s: %s을 가리키면 아래 칸에만 나옴: %s" % [locale, cell_name, _texts(shop.detail)])
			cell.mouse_exited.emit()
			_check(loot.name_of(item) in _texts(shop.detail), "%s: 떠나도 마지막에 본 것이 남음" % locale)
			shop.choose(cell_name)
			await process_frame
			await process_frame
			_check(shop.body.get_global_rect() == body and shop.detail_panel.get_global_rect() == panel, "%s: %s을 골라도 배치가 그대로" % [locale, cell_name])
			_check(shop.detail.get_combined_minimum_size().y <= panel.size.y - 12.0, "%s: %s의 설명이 칸에서 넘치지 않음" % [locale, cell_name])
			shop.choose("")
	# 고른 뒤 다른 것을 가리키면 그것을 보였다가, 떠나면 고른 것으로 돌아온다.
	shop.choose("Stock0")
	var chosen: String = loot.name_of(shop.shop.stock[0])
	(shop.find_child("Stock2", true, false) as Control).mouse_entered.emit()
	var folded: int = _texts(shop.detail).size()
	_check(loot.name_of(unique) in _texts(shop.detail) and shop.detail.find_child("Buy", true, false) == null and "자세히" in _texts(shop.detail), "고른 뒤에도 가리킨 것을 보임")
	await _press(KEY_F)
	_check(_texts(shop.detail).size() == folded + 1 and "접기" in _texts(shop.detail), "F로 조건을 펼침: %s" % [_texts(shop.detail)])
	await _press(KEY_F)
	_check(_texts(shop.detail).size() == folded and "자세히" in _texts(shop.detail), "F로 다시 접음")
	(shop.find_child("Stock2", true, false) as Control).mouse_exited.emit()
	# 아무도 못 끼는 장비는 착용 조건을 적는다.
	var bow: Dictionary = loot.make_item("oji_bow", {"attack_bonus": 6, "damage_bonus": 7, "barrage_cap": 2})
	loot.bag[0] = bow
	(shop.find_child("Bag0", true, false) as Control).mouse_entered.emit()
	_check(loot.equip_requirement_blocker(battle.party[0], bow) in _texts(shop.detail), "아무도 못 끼는 장비의 착용 조건: %s" % [_texts(shop.detail)])
	(shop.find_child("Bag0", true, false) as Control).mouse_exited.emit()
	# 거점의 물건은 필요한 주사위와 지금 주사위를 함께 적고, 모자란 캐릭터에만 `!`가 붙는다. 같은 물건의 비교는 그대로 선다.
	for case: Array in [[2, "건강 d6 필요", 0], [4, "건강 d10 필요", 2]]:
		shop.shop.stock[1] = loot.make_item("trial_armor", {"defense_bonus": case[0], "max_hit_points": 5})
		shop.refresh()
		(shop.find_child("Stock1", true, false) as Control).mouse_entered.emit()
		var found: Array[String] = _texts(shop.detail)
		_check(found.count(case[1]) == 2 and "(지금 d8)" in found and "(지금 d6)" in found, "두 캐릭터의 필요한 주사위와 지금 주사위: %s" % [found])
		_check(_alerts(shop.detail.find_child("Conditions", true, false)) == case[2] and _alerts(shop.find_child("Stock1", true, false)) == case[2]
			and shop.detail.find_child("Compare1", true, false) != null, "방어 +%d: 모자란 캐릭터 %d명에 !" % [case[0], case[2]])
		(shop.find_child("Stock1", true, false) as Control).mouse_exited.emit()
	_check(chosen in _texts(shop.detail) and shop.detail.find_child("Buy", true, false) != null, "떠나면 고른 것과 구매 버튼으로 돌아옴")
	await _close(battle)


func _alerts(top: Node) -> int:
	return top.find_children("*", "Control", true, false).filter(func(node: Node) -> bool:
		return node is UiType.Glyph and (node as UiType.Glyph).rows == UiType.GLYPHS["alert"]).size()


func _texts(top: Node) -> Array[String]:
	var texts: Array[String] = []
	for node: Node in top.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts


func _color_of(top: Node, text: String) -> Color:
	for node: Node in top.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return (node as Label).get_theme_color("font_color")
	return Color.TRANSPARENT


func _arrows(card: Node) -> int:
	return card.find_child("Wearers", true, false).find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node is UiType.Glyph).size()


func _until_rolled(shop: ShopScreen) -> void:
	var deadline: int = Time.get_ticks_msec() + 5000
	while shop.locked and Time.get_ticks_msec() < deadline:
		await process_frame


func _test_fallen_ally_and_full_bag() -> void:
	var battle: Node2D = await _battle([WARRIOR, ARCHER], 2)
	battle.party[1].hit_points = 0
	var loot: CombatLoot = battle.loot
	while loot.bag.size() < loot.bag_limit():
		loot.bag.append(loot.make_item("healing_potion"))
	loot.gold = 500
	await _win(battle)
	# 가방이 가득 차면 받지 않은 보상을 두고 정비를 마칠 수 없다.
	battle.progress.rewards.clear()
	_to_hub(battle)
	var shop: ShopScreen = battle.hub_screen
	_check(not (shop.find_child("Haggle0", true, false) as Button).disabled and (shop.find_child("Haggle1", true, false) as Button).disabled
		and (shop.find_child("Appraise1", true, false) as Button).disabled, "쓰러진 아군의 주사위는 고를 수 없음")
	shop.choose("Stock0")
	_check((shop.find_child("Buy", true, false) as Button).disabled and (shop.find_child("Blocker", true, false) as Label).text == "가방에 빈 칸 없음",
		"가방이 가득 차면 구매 버튼을 끄고 이유를 보임")
	loot.gold = 0
	loot.bag.remove_at(0)
	shop.refresh()
	_check((shop.find_child("Buy", true, false) as Button).disabled and (shop.find_child("Blocker", true, false) as Label).text == "골드 40 부족",
		"골드가 모자라면 구매 버튼을 끄고 모자란 만큼 보임")
	# 고른 칸의 버튼만 다시 그려도 본문의 칸과 포커스는 그대로다.
	var card: Control = shop.find_child("Stock0", true, false) as Control
	card.grab_focus()
	shop.refresh_detail()
	_check(shop.find_child("Stock0", true, false) == card and card.has_focus(), "설명 칸만 다시 그림")
	await _press(KEY_ESCAPE)
	_check((battle.pause_menu as PauseMenu).visible, "Esc는 상점에서도 메뉴를 엶")
	await _press(KEY_ESCAPE)
	_check(not (battle.pause_menu as PauseMenu).visible and battle.hub_screen == shop, "메뉴를 닫으면 상점 그대로")
	await _close(battle)


## 재련해도 견주는 수치는 강화까지 더한 값이다. 가방이 가득 차도 보상을 낄 수 있는 캐릭터는 보인다.
func _test_receivers() -> void:
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	var loot: CombatLoot = battle.loot
	battle.party[0].weapon = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 1})
	while loot.bag.size() < loot.bag_limit():
		loot.bag.append(loot.make_item("healing_potion"))
	loot.bag[0] = CombatLoot.with_enhancement(loot.make_item("trial_weapon", {"attack_bonus": 2, "damage_bonus": 1}), {"attack_bonus": 2})
	await _win(battle)
	battle.progress.rewards.assign([loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 3})])
	battle.call("_confirm_result")
	var preparation: CombatPreparation = battle.preparation
	_check("강화 +" in ItemCell.format_tooltip(preparation.find_child("BagItem0", true, false)), "재련한 무기의 설명에 강화의 몫이 남음")
	(preparation.find_child("Item0", true, false) as Control).grab_focus()
	var green: StyleBox = UiFrames.box("slot_drop")
	_check((preparation.find_child("Tab0", true, false) as Control).get_theme_stylebox("normal") == green
		and (preparation.find_child("Tab1", true, false) as Control).get_theme_stylebox("normal") != green,
		"가방이 가득 차도 낄 수 있는 전사를 밝힘")
	await _close(battle)


## 막 중간, 3막 뒤, 남은 시설이 없는 때에는 정비를 마쳐도 거점이 없다.
func _test_no_hub() -> void:
	for case: Array in [[0, []], [1, []], [3, []], [5, _open_facilities()], [8, []]]:
		var battle: Node2D = await _battle([WARRIOR, ARCHER], case[0])
		battle.progress.facilities.assign(case[1])
		await _win(battle)
		_to_hub(battle)
		_check(battle.hub_screen == null and not battle.preparation.visible
			and (battle.progress.graduated if case[0] == 8 else battle.progress.stage_index == case[0] + 1), "거점 없이 다음으로: 스테이지 %d, 나온 시설 %s" % case)
		await _close(battle)
	var second: Node2D = await _battle([WARRIOR, ARCHER], 5)
	second.progress.facilities.assign(["forge"])
	await _win(second)
	_to_hub(second)
	var shop: ShopScreen = second.hub_screen
	_check(shop != null and shop.shop.buy_price(0) == 60 and shop.shop.stock[0].act == 2, "2막 뒤의 상점은 2막 값")
	# 거점이 정비보다 앞이던 때의 저장은 받지 않은 보상을 두고 상점에 있다. 나간 뒤의 정비에서 그대로 받는다.
	second.progress.rewards.assign([second.loot.make_item("healing_potion")])
	second = await _resume_with(second)
	second.hub_screen.leave_button.pressed.emit()
	_check(second.preparation.visible and second.preparation.rewards.size() == 1 and second.preparation.continue_button.text == "다음 막 시작",
		"옛 저장의 받지 않은 보상도 나간 뒤 받을 수 있음")
	second.preparation.continue_button.pressed.emit()
	second.preparation.discard_dialog.confirmed.emit()
	_check(second.hub_screen == null and second.progress.stage_index == 6, "옛 저장도 거점을 한 번만 거쳐 3막")
	await _close(second)


## 1막 뒤 상점에서 산 유니크를 바로 팔아도, 이어한 뒤 2막 거점의 조개 수집 동아리에 다시 나오지 않는다(#1169).
func _test_unique_once_a_run() -> void:
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	battle.loot.gold = 1000
	GameSave.autosave = true
	await _win(battle)
	_to_hub(battle)
	var shop: ShopScreen = battle.hub_screen
	var id: String = shop.shop.stock[2].id
	shop.choose("Stock2")
	(shop.find_child("Buy", true, false) as Button).pressed.emit()
	var bag: Array = battle.loot.bag
	_check(bag.back().id == id and shop.shop.sold[2] and (shop.find_child("Stock2", true, false) as Button).disabled, "상점에서 유니크를 삼")
	battle.call("_save_now")
	battle = await _resume(battle)
	shop = battle.hub_screen
	_check(battle.loot.earned_uniques == [id] and shop.shop.sold[2], "이어해도 산 유니크의 기록이 남음")
	shop.choose("Bag%d" % (battle.loot.bag.size() - 1))
	(shop.find_child("Sell", true, false) as Button).pressed.emit()
	battle.call("_save_now")
	battle = await _resume(battle)
	_check(not battle.loot.bag.any(battle.loot.is_unique) and battle.loot.earned_uniques == [id], "판 뒤 이어해도 기록이 남음")
	for index: int in range(40):
		battle.actions.dice.seed = index
		var club: ShellClubRules = ShellClubRules.new()
		club.enter(battle.loot, battle.party, battle.actions.dice, 2)
		club.begin()
		_check(club.prizes[ShellClubRules.Prize.UNIQUE][0].id != id and club.jackpot.id != id, "판 유니크는 조개 수집 동아리에도 나오지 않음")
	# 내놓을 유니크가 없으면 빈 진열대를 보이고, 키보드 포커스는 다른 물건으로 간다.
	battle.loot.earned_uniques.assign(battle.loot.item_ids().filter(battle.loot.is_unique))
	shop = battle.hub_screen
	shop.shop.stock[2] = {}
	shop.shop.sold.assign([true, true, false, false])
	shop.refresh()
	shop.focus_first()
	_check((shop.find_child("Stock2", true, false) as Button).disabled and "유니크 없음" in _texts(shop.find_child("Stock2", true, false))
		and (shop.find_child("Stock3", true, false) as Control).has_focus(), "빈 유니크 칸은 고를 수 없음")
	GameSave.autosave = false
	await _close(battle)


## #1201 전에 연 상점의 저장은 진열이 1막 수치다. 모양이 같아 그대로 이어지고, 다시 굴리지 않으며, 산 물건도 그 수치다.
func _test_older_stock() -> void:
	var battle: Node2D = await _battle([WARRIOR, MAGE], 2)
	battle.loot.gold = 100
	GameSave.autosave = true
	await _win(battle)
	_to_hub(battle)
	var sections: Dictionary = GameSave.read().sections
	var older: Dictionary = {"id": "trial_weapon", "stats": {"attack_bonus": 1, "damage_bonus": 2}, "act": 1}
	sections.hub.stock[0] = older
	GameSave.write(1, 3, sections)
	battle = await _resume(battle)
	var shop: ShopRules = battle.hub_screen.rules
	_check(shop.stock == sections.hub.stock and shop.buy(0) and battle.loot.bag.back() == older and shop.sell_price(older) == 20,
		"다음 막 수치로 바꾸기 전에 연 상점도 그대로 이어지고 삼: %s" % shop.stock[0])
	GameSave.autosave = false
	await _close(battle)


## 깨지거나 고친 거점 저장은 게임을 시작하지 않고 거부한다.
func _test_bad_saves() -> void:
	var battle: Node2D = await _battle([WARRIOR, ARCHER], 2)
	await _win(battle)
	_to_hub(battle)
	var sections: Dictionary = {"combat": battle.combat_state(), "party": [WARRIOR, ARCHER], "hub": battle.hub_screen.rules.save_state()}
	sections = bytes_to_var(var_to_bytes(sections))
	_check(_loads(battle, sections), "거점 저장은 정상")
	for case: Array in [["hub", {}], ["hub", null, true], ["hub", 1], ["hub", sections.hub.merged({"deal_face": 3}, true)], ["preparation", {"maintaining": true}]]:
		var bad: Dictionary = sections.duplicate(true)
		bad[case[0]] = case[1]
		_check(_loads(battle, bad) == (case.size() > 2), "거점 저장 검사: %s" % [case])
	var empty: Dictionary = sections.duplicate(true)
	empty.combat.facilities = []
	_check(_error(battle, empty) == HUB_ERROR, "나온 시설이 없는 거점 저장 거부")
	# 유니크의 기록(#1169): 내놓은 유니크는 기록에 없고 산 유니크는 있다. 손에 든 유니크는 기록에 하나씩만 있다.
	var offered: String = sections.hub.stock[2].id
	var other_unique: String = battle.loot.unique_candidates(battle.party).filter(func(id: String) -> bool: return id != offered)[0]
	var in_hand: Dictionary = battle.loot.roll_unique(other_unique, battle.actions.dice, 1)
	for case: Array in [["얻은 유니크를 손에 듦", [other_unique], [in_hand], [], false, true], ["얻은 유니크를 이미 버림", [other_unique], [], [], false, true],
			["판 칸의 유니크가 기록에 있음", [offered], [], [], true, true],
			["기록에 없는 유니크를 손에 듦", [], [in_hand], [], false, false], ["같은 유니크가 둘", [other_unique], [in_hand, in_hand], [], false, false],
			["이미 얻은 유니크를 내놓음", [offered], [], [], false, false], ["판 칸의 유니크가 기록에 없음", [], [], [], true, false],
			["보상에 든 유니크", [other_unique], [], [in_hand], false, false], ["기록이 겹침", [other_unique, other_unique], [], [], false, false],
			["유니크가 아닌 기록", ["trial_weapon"], [], [], false, false], ["글이 아닌 기록", [1], [], [], false, false], ["목록이 아닌 기록", null, [], [], false, false]]:
		var changed: Dictionary = sections.duplicate(true)
		changed.combat.earned_uniques = case[1]
		changed.combat.bag.append_array(case[2])
		changed.combat.rewards.append_array(case[3])
		changed.hub.sold[2] = case[4]
		_check(_loads(battle, changed) == case[5], "유니크 기록 검사: %s: %s" % [case[0], _error(battle, changed)])
	# 고친 저장의 빈 가방에 다른 원소 타입이 붙어 있어도 장비의 유니크를 센다.
	var typed: Dictionary = sections.duplicate(true)
	typed.combat.bag = [] as Array[int]
	typed.combat.units[0].armor = battle.loot.make_item("ninth_life", {"used": 0})
	_check(not _loads(battle, typed), "기록에 없는 유니크를 착용한 저장 거부")
	typed.combat.earned_uniques = ["ninth_life"]
	_check(_loads(battle, typed) == (offered != "ninth_life"), "기록에 있으면 착용한 유니크를 받아들임")
	# 상자에서 떨어지거나 주운 아이템도 유니크일 수 없다.
	for item: Dictionary in [battle.loot.make_item("healing_potion"), in_hand]:
		for pile: String in ["drops", "picked"]:
			var fallen: Dictionary = sections.duplicate(true)
			fallen.combat.props = fallen.combat.props.filter(func(prop: Array) -> bool: return prop[0] != "crate")
			fallen.combat.floor_loot = {"drops": [], "picked": []}
			fallen.combat.floor_loot[pile] = [[Vector2i(4, 7), item]] if pile == "drops" else [item]
			_check(_loads(battle, fallen) == not battle.loot.is_unique(item), "바닥 아이템 검사: %s %s" % [pile, item.id])
	# 조개 수집 동아리가 내놓은 유니크도 기록과 맞아야 한다.
	var club: ShellClubRules = ShellClubRules.new()
	club.enter(battle.loot, battle.party, battle.actions.dice, 1)
	club.begin()
	var visit: Dictionary = sections.duplicate(true)
	visit.combat.facilities = ["shell_club"]
	visit.hub = bytes_to_var(var_to_bytes(club.save_state()))
	_check(_loads(battle, visit), "동아리 저장은 정상: %s" % _error(battle, visit))
	for id: String in [club.prizes[ShellClubRules.Prize.UNIQUE][0].id, club.jackpot.id]:
		visit.combat.earned_uniques = [id]
		_check(_error(battle, visit) == HUB_ERROR, "이미 얻은 유니크를 내놓은 동아리 저장 거부: %s" % id)
	visit.combat.earned_uniques = []
	visit.hub.taken[ShellClubRules.Prize.UNIQUE] = true
	_check(_error(battle, visit) == HUB_ERROR, "바꿨다는 유니크가 기록에 없는 동아리 저장 거부")
	await _close(battle)
	# 실제로 이긴 다른 스테이지의 저장에 거점 칸만 더한다. 거점 칸이 없으면 읽히므로 거부한 까닭은 거점이다.
	for stage: int in [3, 8]:
		battle = await _battle([WARRIOR, ARCHER], stage)
		battle.progress.facilities.assign(["shop"])
		await _win(battle)
		var other: Dictionary = {"combat": battle.combat_state(), "party": [WARRIOR, ARCHER]}
		_check(_loads(battle, other), "거점 칸이 없는 스테이지 %d의 저장은 정상" % stage)
		# 3막 뒤에는 거점이 없어 그 진열을 굴릴 수 없다. 얻은 막만 맞춰, 거부한 까닭이 막이 아니라 거점이 열리지 않는 스테이지이게 한다.
		var act: int = stage / 3 + 1
		var shop: ShopRules = _shop([WARRIOR, ARCHER], mini(act, 2))
		for item: Dictionary in shop.stock:
			item.act = act
		other.hub = shop.save_state()
		_check(_error(battle, other) == HUB_ERROR, "거점이 열리지 않는 스테이지 %d의 거점 저장 거부" % stage)
		_free_party(shop)
		await _close(battle)


func _loads(battle: Node2D, sections: Dictionary) -> bool:
	return _error(battle, sections).is_empty()


func _error(battle: Node2D, sections: Dictionary) -> String:
	return CombatSnapshot.parse_save(sections, battle.stages.size(), Callable(battle, "_stage_meta"), battle.loot).error_message


# --- 도구 ---


func _shop(kinds: Array[CombatUnit.Kind], act: int = 1, dice_seed: int = 3) -> ShopRules:
	var party: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in kinds:
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = kind
		unit.hit_points = 5
		party.append(unit)
	var dice: CombatDice = CombatDice.new()
	dice.seed = dice_seed
	var shop: ShopRules = ShopRules.new()
	shop.enter(CombatLoot.new(), party, dice, act)
	shop.begin()
	return shop


func _free_party(shop: ShopRules) -> void:
	for unit: CombatUnit in shop.party:
		unit.free()


func _item(loot: CombatLoot, id: String, act: int) -> Dictionary:
	return loot.make_item(id, {"trial_weapon": {"attack_bonus": 1, "damage_bonus": 1},
		"trial_armor": {"defense_bonus": 1, "max_hit_points": 2}}.get(id, {}), act)


func _battle(kinds: Array[CombatUnit.Kind], stage: int) -> Node2D:
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var game: Node = (load(TitleScreen.GAME_SCENE) as PackedScene).instantiate()
	var battle: Node2D = game.get_node("Battle") as Node2D
	(battle.get("party_kinds") as Array[CombatUnit.Kind]).assign(kinds)
	battle.set("start_stage", stage)
	root.add_child(game)
	current_scene = game
	await process_frame
	(battle.get("tutorial") as CombatTutorial).skip()
	battle.call("start_battle")
	battle.actions.dice.seed = 11
	return battle


## 결과 창을 닫고 정비를 마쳐 거점으로 간다. 받지 않은 보상은 가방에 들어간다.
func _to_hub(battle: Node2D) -> void:
	battle.call("_confirm_result")
	battle.preparation.continue_button.pressed.emit()
	battle.preparation.discard_dialog.confirmed.emit()


func _win(battle: Node2D) -> void:
	for unit: CombatUnit in battle.units:
		if not unit.is_ally:
			battle.actions.incapacitate(unit)
	battle.actions.changed.emit()
	var deadline: int = Time.get_ticks_msec() + 5000
	while (battle.get("_victory_waiting") or not battle.hud.is_result_open()) and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	_check(battle.hud.is_result_open(), "이기면 결과 창이 열림")
	# 다음에 뽑히는 시설이 상점이 되게 맞춘다. 상점이 이미 나왔으면 그대로 둔다.
	var dice: CombatDice = battle.actions.dice
	for seed_value: int in range(100):
		dice.seed = seed_value
		var before: int = dice.state
		var next: String = HubFacilities.pick(battle.progress.facilities, dice)
		dice.state = before
		if next == "shop":
			break
	# 맞춘 주사위로 다시 저장하게 한다.
	battle.actions.changed.emit()
	await process_frame
	await process_frame


## 지금 저장 파일이 화면과 같은지 보고, 실제로 이어한 전투를 돌려준다.
func _check_saved(battle: Node2D, when: String) -> Node2D:
	var state: Dictionary = battle.combat_state()
	var hub: Dictionary = battle.hub_screen.rules.save_state().duplicate(true)
	var sections: Dictionary = GameSave.read().sections
	_check(sections.combat == state and sections.hub == hub and not sections.has("preparation"), when + " 직후에 그대로 저장됨")
	if when in ["도착", "구매"]:
		return battle
	var next: Node2D = await _resume(battle)
	_check(next.hub_screen != null and next.combat_state() == state and next.hub_screen.rules.save_state() == hub, when + " 뒤 이어하면 같은 상점")
	return next


func _resume_with(battle: Node2D) -> Node2D:
	GameSave.autosave = true
	battle.call("_save_now")
	return await _resume(battle)


func _resume(_battle_node: Node2D) -> Node2D:
	GameSave.autosave = false
	current_scene.queue_free()
	await process_frame
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	current_scene = title
	await process_frame
	title.continue_button.pressed.emit()
	await process_frame
	await process_frame
	return current_scene.get_node("Battle") as Node2D


func _close(_battle_node: Node2D) -> void:
	current_scene.queue_free()
	current_scene = null
	await process_frame


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame
