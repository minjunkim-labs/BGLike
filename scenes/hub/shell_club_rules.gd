class_name ShellClubRules
extends HubRules
## 조개 수집 동아리의 규칙(docs/design/growth/gold-hub.md 4장, #1167). 조개, 판과 배당, 상품 교환, 절대성공 칸, 면 저당을 정한다.
## 수치는 최종 튜닝 전의 임시값이다. 바꾸는 함수는 규칙에 맞지 않으면 아무것도 바꾸지 않는다.

const FREE_SHELLS: int = 2
const SHELL_PRICE: int = 50
const SHELLS_FOR_SALE: int = 2
const ROUNDS: int = 5
## 절대성공 칸에 올려야 하는 가장 적은 조개.
const JACKPOT_STAKE: int = 4
const PAWN_GOLD: int = 20
const REDEEM_GOLD: int = 25
const PAWNS_PER_VISIT: int = 2
## 조개의 상한. 저장도 이 값까지만 받아들이므로 딸 때 넘기지 않는다.
const SHELL_LIMIT: int = CombatLoot.CURRENCY_LIMIT

## 칸은 4×4이고 눈 2~17을 행 순서로 놓는다.
const COLUMNS: int = 4
const LOWEST_FACE: int = 2
## 칸에 올린 조개 1개가 그 눈에서 바뀌는 수. 눈 2부터 17까지다.
const PAYOUTS: Array[int] = [1, 1, 2, 2, 3, 4, 5, 6, 7, 9, 11, 13, 16, 18, 20, 22]
## 조개를 올리는 자리는 반 칸 좌표다. 두 좌표가 모두 짝수면 칸 하나, 하나만 홀수면 두 칸 사이의 선, 모두 홀수면 네 칸의 모서리다.
const SPOT_LAST: int = 2 * (COLUMNS - 1)
## 격자 밖의 절대성공 칸.
const JACKPOT: Vector2i = Vector2i(-1, -1)

## 상품의 값(조개). 순서는 화면 순서이고 저장의 순서다.
enum Prize { POTION, TWO_POTIONS, WEAPON, ARMOR, WEAPON_AND_ARMOR, UNIQUE }
const PRICES: Array[int] = [1, 3, 5, 8, 12, 25]
## 상품마다 든 아이템의 종류. 유니크는 후보가 없으면 비어 있다.
const PRIZE_KINDS: Array[Array] = [["potion"], ["potion", "potion"], ["weapon"], ["armor"], ["weapon", "armor"], []]


## 주사위 하나의 결과. value는 레벨을 더하지 않은 눈이고 절대성공은 최댓값, 절대실패는 1이다.
class Throw extends RefCounted:
	var unit: CombatUnit
	var value: int
	var face: CombatChecks.Face


## 확정한 라운드 하나. 상태에는 이미 반영되어 있고 화면은 이 값을 보이기만 한다.
class RoundResult extends RefCounted:
	var throws: Array[Throw] = []
	## 올렸던 조개. 자리마다 개수다.
	var stakes: Dictionary[Vector2i, int] = {}
	## 맞힌 자리마다 돌아온 조개. 절대성공 칸이 맞으면 올린 만큼이다.
	var returned: Dictionary[Vector2i, int] = {}
	## 절대성공 칸으로 받은 유니크. 없으면 비어 있다.
	var unique: Dictionary = {}

	func total_returned() -> int:
		return returned.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)


## 손에 든 조개. 판에 올린 조개는 뺀 수다.
var shells: int = FREE_SHELLS
var shells_bought: int = 0
var rounds_left: int = ROUNDS
var pawns_made: int = 0
## 상품마다 든 아이템과 이미 바꿨는지. Prize 순서다.
var prizes: Array[Array] = []
var prizes_taken: Array[bool] = []
## 절대성공 칸의 유니크. 후보가 모자라면 비어 있다.
var jackpot: Dictionary = {}
var jackpot_taken: bool = false
var stakes: Dictionary[Vector2i, int] = {}


## 상품과 절대성공 칸의 유니크를 함께 정한다.
func begin() -> void:
	for kinds: Array in PRIZE_KINDS:
		var items: Array[Dictionary] = []
		for kind: String in kinds:
			items.append(loot.roll_normal(kind, dice, act, party, kind == "armor"))
		prizes.append(items)
		prizes_taken.append(false)
	# 한 방문에 같은 유니크가 겹치지 않게 상품을 먼저 정하고 그 후보를 뺀다. 하나뿐이면 상품에만 내놓는다 (4-5).
	var candidates: Array[String] = loot.unique_candidates(party, _owned_uniques())
	if not candidates.is_empty():
		prizes[Prize.UNIQUE].append(_draw_unique(candidates))
	if not candidates.is_empty():
		jackpot = _draw_unique(candidates)


## 후보에서 하나를 뽑아 빼고 이 막의 수치로 굴린다.
func _draw_unique(candidates: Array[String]) -> Dictionary:
	return loot.roll_unique(candidates.pop_at(dice.roll(candidates.size()) - 1), dice, act)


## 가방, 착용한 장비, 정비에서 받을 보상에 있는 유니크의 id. 팔거나 분해한 것까지 빼는 기록은 유니크 획득 이동(#1169)이 더한다.
func _owned_uniques() -> Array[String]:
	var items: Array[Dictionary] = loot.bag + rewards
	for unit: CombatUnit in party:
		items.append_array([unit.weapon, unit.armor])
	var ids: Array[String] = []
	for item: Dictionary in items:
		if loot.is_unique(item):
			ids.append(str(item["id"]))
	return ids


## 판의 자리인지. 절대성공 칸도 자리다.
static func is_spot(spot: Vector2i) -> bool:
	return spot == JACKPOT or Rect2i(0, 0, SPOT_LAST + 1, SPOT_LAST + 1).has_point(spot)


## 자리가 닿은 눈. 칸은 하나, 선은 둘, 모서리는 넷이다. 절대성공 칸은 비어 있다.
static func faces_at(spot: Vector2i) -> Array[int]:
	var faces: Array[int] = []
	if spot == JACKPOT:
		return faces
	for y: int in range(spot.y / 2, (spot.y + 1) / 2 + 1):
		for x: int in range(spot.x / 2, (spot.x + 1) / 2 + 1):
			faces.append(LOWEST_FACE + y * COLUMNS + x)
	return faces


## 자리에 올린 조개 1개가 일반 눈 value에서 바뀌는 수. 닿지 않으면 0이다. 선은 2로, 모서리는 4로 나누고 반올림한다.
static func payout(spot: Vector2i, value: int) -> int:
	var faces: Array[int] = faces_at(spot)
	if value not in faces:
		return 0
	return floori(PAYOUTS[value - LOWEST_FACE] / float(faces.size()) + 0.5)


## 살아 있는 아군. 저마다 솜씨 주사위를 하나씩 굴린다.
func players() -> Array[CombatUnit]:
	return party.filter(func(unit: CombatUnit) -> bool: return unit.hit_points > 0)


## 이 유닛의 솜씨 주사위에서 조건에 맞는 면의 수.
static func _count_faces(unit: CombatUnit, matches: Callable) -> int:
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	return range(1, sides + 1).filter(func(face: int) -> bool:
		return matches.call(CombatChecks.face_value(sides, face, unit.pawned_finesse_face), sides)).size()


## 이번 라운드에 자리에서 조개를 한 번이라도 받을 확률. 맡긴 면을 반영하고, 나누어 0개가 되는 눈은 세지 않는다.
func hit_chance(spot: Vector2i) -> float:
	var miss: float = 1.0
	for unit: CombatUnit in players():
		var hits: int = _count_faces(unit, func(value: int, sides: int) -> bool:
			var face: CombatChecks.Face = CombatChecks.face_kind(sides, value)
			return face == CombatChecks.Face.ABSOLUTE_SUCCESS if spot == JACKPOT else (
				face == CombatChecks.Face.NORMAL and payout(spot, value) > 0))
		miss *= 1.0 - hits / float(unit.get_ability_sides(CombatUnit.Ability.FINESSE))
	return 1.0 - miss


func staked() -> int:
	return stakes.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)


## 절대성공 칸을 이번 방문에 쓸 수 없는 이유. 쓸 수 있으면 빈 문자열이다.
func jackpot_blocker() -> String:
	if jackpot_taken:
		return TranslationServer.tr("유니크를 이미 받음")
	if jackpot.is_empty():
		return TranslationServer.tr("걸린 유니크 없음")
	if hit_chance(JACKPOT) <= 0.0:
		return TranslationServer.tr("절대성공 면이 있는 주사위 없음")
	if loot.bag.size() >= loot.bag_limit():
		return TranslationServer.tr("공용 가방에 빈 칸 없음")
	return ""


## 자리에 조개를 올릴 수 없는 이유. 올릴 수 있으면 빈 문자열이다.
func stake_blocker(spot: Vector2i) -> String:
	if rounds_left <= 0:
		return TranslationServer.tr("라운드를 모두 씀")
	if spot == JACKPOT and not jackpot_blocker().is_empty():
		return jackpot_blocker()
	if shells < _smallest_stake(spot):
		return TranslationServer.tr("조개 부족")
	return ""


## 절대성공 칸은 4개부터 올리므로 처음에는 4개를 한꺼번에 올린다.
func _smallest_stake(spot: Vector2i) -> int:
	return JACKPOT_STAKE if spot == JACKPOT and not stakes.has(JACKPOT) else 1


## 자리에 조개를 올린다. 손에 든 조개보다 많으면 가진 만큼만 올린다.
func stake(spot: Vector2i, count: int = 1) -> bool:
	if not is_spot(spot) or count <= 0 or not stake_blocker(spot).is_empty():
		return false
	var added: int = clampi(count, _smallest_stake(spot), shells)
	stakes[spot] = stakes.get(spot, 0) + added
	shells -= added
	committed.emit()
	return true


## 굴리기 전에 올린 조개를 손으로 되돌린다. 절대성공 칸은 4개 아래로 남길 수 없어 모두 되돌린다.
func take_back(spot: Vector2i, count: int = 1) -> bool:
	if not stakes.has(spot) or count <= 0:
		return false
	var removed: int = mini(count, stakes[spot])
	if spot == JACKPOT and stakes[spot] - removed < JACKPOT_STAKE:
		removed = stakes[spot]
	stakes[spot] -= removed
	shells += removed
	if stakes[spot] == 0:
		stakes.erase(spot)
	committed.emit()
	return true


func take_back_all() -> void:
	if stakes.is_empty():
		return
	shells += staked()
	stakes.clear()
	committed.emit()


## 굴릴 수 없는 이유. 굴릴 수 있으면 빈 문자열이다.
func roll_blocker() -> String:
	if rounds_left <= 0:
		return TranslationServer.tr("라운드를 모두 씀")
	if stakes.is_empty():
		return TranslationServer.tr("판에 올린 조개 없음")
	# 올린 뒤 상품을 바꾸면 가방이 찰 수 있다.
	if stakes.has(JACKPOT) and not jackpot_blocker().is_empty():
		return jackpot_blocker()
	return ""


## 살아 있는 아군이 솜씨 주사위를 하나씩 굴리고 판을 정산한다. 굴릴 수 없으면 null이다.
func roll() -> RoundResult:
	if not roll_blocker().is_empty():
		return null
	var result: RoundResult = RoundResult.new()
	result.stakes = stakes.duplicate()
	for unit: CombatUnit in players():
		var thrown: Throw = Throw.new()
		var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
		thrown.unit = unit
		thrown.value = CombatChecks.face_value(sides, dice.roll(sides), unit.pawned_finesse_face)
		thrown.face = CombatChecks.face_kind(sides, thrown.value)
		result.throws.append(thrown)
	for spot: Vector2i in stakes:
		var won: int = 0
		for thrown: Throw in result.throws:
			if spot == JACKPOT:
				won = maxi(won, stakes[spot] if thrown.face == CombatChecks.Face.ABSOLUTE_SUCCESS else 0)
			elif thrown.face == CombatChecks.Face.NORMAL:
				won += stakes[spot] * payout(spot, thrown.value)
		if won > 0:
			result.returned[spot] = won
	if result.returned.has(JACKPOT):
		result.unique = jackpot
		loot.bag.append(jackpot.duplicate(true))
		jackpot_taken = true
	shells = mini(shells + result.total_returned(), SHELL_LIMIT)
	stakes.clear()
	rounds_left -= 1
	committed.emit()
	return result


## 상품을 바꿀 수 없는 이유. 바꿀 수 있으면 빈 문자열이다.
func exchange_blocker(prize: Prize) -> String:
	if prizes_taken[prize]:
		return TranslationServer.tr("이미 바꿈")
	if prizes[prize].is_empty():
		return TranslationServer.tr("걸린 유니크 없음")
	if shells < PRICES[prize]:
		return TranslationServer.tr("조개 부족")
	if loot.bag.size() + prizes[prize].size() > loot.bag_limit():
		return TranslationServer.tr("공용 가방에 빈 칸 없음") if prizes[prize].size() == 1 else TranslationServer.tr("공용 가방에 빈 칸 2개 필요")
	return ""


func exchange(prize: Prize) -> bool:
	if not exchange_blocker(prize).is_empty():
		return false
	shells -= PRICES[prize]
	for item: Dictionary in prizes[prize]:
		loot.bag.append(item.duplicate(true))
	prizes_taken[prize] = true
	committed.emit()
	return true


## 조개를 살 수 없는 이유. 살 수 있으면 빈 문자열이다.
func buy_blocker() -> String:
	if shells_bought >= SHELLS_FOR_SALE:
		return TranslationServer.tr("모두 삼")
	if loot.gold < SHELL_PRICE:
		return TranslationServer.tr("골드 부족")
	return ""


func buy_shell() -> bool:
	if not buy_blocker().is_empty() or not loot.spend_gold(SHELL_PRICE):
		return false
	shells_bought += 1
	shells = mini(shells + 1, SHELL_LIMIT - staked())
	committed.emit()
	return true


## 솜씨 주사위의 면을 맡길 수 없는 이유. 맡길 수 있으면 빈 문자열이다.
func pawn_blocker(unit: CombatUnit) -> String:
	if unit.hit_points <= 0:
		return TranslationServer.tr("전투 불능")
	if unit.pawned_finesse_face != 0:
		return TranslationServer.tr("이미 맡긴 면이 있음")
	if pawns_made >= PAWNS_PER_VISIT:
		return TranslationServer.tr("한 방문에 두 면까지")
	return ""


## 주사위를 굴려 맡길 면을 정하고 골드를 받는다. 절대면이 나오면 다시 굴린다. 맡긴 면을 돌려주며, 맡길 수 없으면 0이다.
func pawn(unit: CombatUnit) -> int:
	if not pawn_blocker(unit).is_empty():
		return 0
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var face: int = dice.roll(sides)
	while CombatChecks.face_kind(sides, CombatChecks.face_value(sides, face)) != CombatChecks.Face.NORMAL:
		face = dice.roll(sides)
	unit.pawned_finesse_face = face
	loot.earn_gold(PAWN_GOLD)
	pawns_made += 1
	committed.emit()
	return face


## 정비에서 맡긴 면을 되찾을 수 없는 이유. 되찾을 수 있으면 빈 문자열이다.
static func redeem_blocker(model: CombatLoot, unit: CombatUnit) -> String:
	if unit.pawned_finesse_face == 0:
		return TranslationServer.tr("맡긴 면 없음")
	return TranslationServer.tr("골드 부족") if model.gold < REDEEM_GOLD else ""


static func redeem(model: CombatLoot, unit: CombatUnit) -> bool:
	if not redeem_blocker(model, unit).is_empty():
		return false
	model.spend_gold(REDEEM_GOLD)
	unit.pawned_finesse_face = 0
	return true


## 맡긴 면은 유닛의 저장에 있다.
func save_state() -> Dictionary:
	var placed: Array = []
	for spot: Vector2i in stakes:
		placed.append([spot, stakes[spot]])
	return {"shells": shells, "bought": shells_bought, "rounds_left": rounds_left, "pawns": pawns_made,
		"prizes": prizes.duplicate(true), "taken": prizes_taken.duplicate(),
		"jackpot": jackpot.duplicate(true), "jackpot_taken": jackpot_taken, "stakes": placed}


func load_state(data: Dictionary) -> void:
	shells = data.shells
	shells_bought = data.bought
	rounds_left = data.rounds_left
	pawns_made = data.pawns
	prizes.assign(data.prizes.duplicate(true))
	prizes_taken.assign(data.taken)
	jackpot = data.jackpot.duplicate(true)
	jackpot_taken = data.jackpot_taken
	stakes.clear()
	for placed: Array in data.stakes:
		stakes[placed[0]] = placed[1]


func is_valid_state(data: Dictionary, catalog: CombatLoot, act_number: int, saved_party: Array) -> bool:
	if not (data.size() == 9 and _in_range(data.get("shells"), 0, SHELL_LIMIT)
			and _in_range(data.get("bought"), 0, SHELLS_FOR_SALE) and _in_range(data.get("rounds_left"), 0, ROUNDS)
			and _in_range(data.get("pawns"), 0, PAWNS_PER_VISIT) and data.get("jackpot_taken") is bool
			and data.get("taken") is Array and data.taken.size() == PRICES.size()
			and data.taken.all(func(taken: Variant) -> bool: return taken is bool)
			and data.get("prizes") is Array and data.prizes.size() == PRICES.size()
			and data.get("jackpot") is Dictionary and data.get("stakes") is Array):
		return false
	# 이 방문에 맡긴 면은 나가기 전에 되찾을 수 없다.
	if saved_party.filter(func(unit: Dictionary) -> bool: return unit.get("pawned_finesse_face", 0) != 0).size() < data.pawns:
		return false
	for prize: int in range(PRICES.size()):
		if not _is_valid_prize(data.prizes[prize], prize, catalog, act_number) or data.taken[prize] and data.prizes[prize].is_empty():
			return false
	# 두 유니크는 서로 다르고, 후보가 하나뿐이면 상품에만 있다.
	if data.jackpot.is_empty():
		if data.jackpot_taken:
			return false
	elif (not _is_valid_offer(data.jackpot, catalog, act_number) or not catalog.is_unique(data.jackpot) or data.prizes[Prize.UNIQUE].is_empty()
			or data.prizes[Prize.UNIQUE][0].id == data.jackpot.id):
		return false
	var seen: Array[Vector2i] = []
	var total: int = data.shells
	for placed: Variant in data.stakes:
		if not (placed is Array and placed.size() == 2 and placed[0] is Vector2i and is_spot(placed[0]) and placed[0] not in seen
				and _in_range(placed[1], JACKPOT_STAKE if placed[0] == JACKPOT else 1, SHELL_LIMIT)):
			return false
		seen.append(placed[0])
		total += placed[1]
	return (total <= SHELL_LIMIT and (seen.is_empty() or data.rounds_left > 0)
		and (JACKPOT not in seen or not data.jackpot.is_empty() and not data.jackpot_taken))


static func _is_valid_offer(item: Variant, catalog: CombatLoot, act_number: int) -> bool:
	return catalog.is_valid_item(item) and item.act == act_number


static func _is_valid_prize(items: Variant, prize: Prize, catalog: CombatLoot, act_number: int) -> bool:
	if not (items is Array and (items as Array).all(_is_valid_offer.bind(catalog, act_number))):
		return false
	if prize == Prize.UNIQUE:
		return items.is_empty() or items.size() == 1 and catalog.is_unique(items[0])
	return (items.map(catalog.kind_of) == PRIZE_KINDS[prize]
		and not items.any(func(item: Dictionary) -> bool: return catalog.is_unique(item)))


static func _in_range(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high
