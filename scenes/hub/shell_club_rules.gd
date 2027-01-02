class_name ShellClubRules
extends HubRules
## 조개 수집 동아리의 규칙(docs/design/growth/gold-hub.md 4장, #1167). 조개, 판과 배당, 상품 교환, 절대성공 칸을 정한다.
## 수치는 최종 튜닝 전의 임시값이다. 바꾸는 함수는 규칙에 맞지 않으면 아무것도 바꾸지 않는다.

const FREE_SHELLS: int = 2
const SHELL_PRICE: int = 50
const SHELLS_FOR_SALE: int = 2
const ROUNDS: int = 5
## 절대성공 칸에 올려야 하는 가장 적은 조개.
const JACKPOT_STAKE: int = 4
## 조개의 상한. 저장도 이 값까지만 받아들이므로 딸 때 넘기지 않는다.
const SHELL_LIMIT: int = CombatLoot.CURRENCY_LIMIT

## 칸은 4칸 6줄이다. 눈 1~23을 행 순서로 놓고 남는 마지막 칸이 절대성공 칸이다.
const COLUMNS: int = 4
const ROWS: int = 6
## 칸에 올린 조개 1개가 그 눈에서 바뀌는 수. 눈 1부터 23까지다.
const PAYOUTS: Array[int] = [1, 1, 2, 2, 3, 3, 4, 5, 5, 6, 6, 7, 8, 8, 9, 11, 12, 14, 16, 17, 19, 20, 22]
## 조개를 올리는 자리는 반 칸 좌표다. 두 좌표가 모두 짝수면 칸 하나, 하나만 홀수면 두 칸 사이의 선, 모두 홀수면 네 칸의 모서리다.
## 마지막 자리가 절대성공 칸이다.
const JACKPOT: Vector2i = Vector2i(2 * (COLUMNS - 1), 2 * (ROWS - 1))

## 상품의 값(조개). 순서는 화면 순서이고 저장의 순서다.
enum Prize { POTION, TWO_POTIONS, WEAPON, ARMOR, WEAPON_AND_ARMOR, UNIQUE }
const PRICES: Array[int] = [1, 3, 5, 8, 12, 25]
## 상품마다 든 아이템의 종류. 유니크는 후보가 없으면 비어 있다.
const PRIZE_KINDS: Array[Array] = [["potion"], ["potion", "potion"], ["weapon"], ["armor"], ["weapon", "armor"], []]


## 주사위 하나의 결과. rolled는 나온 면이고 value는 그 면의 숫자다.
class Throw extends RefCounted:
	var unit: CombatUnit
	var rolled: int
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

	## 이 주사위가 맞힌 자리마다 돌아온 조개. 하나도 못 맞혔으면 비어 있다. 절대성공 칸은 올린 만큼이다.
	func returned_by(thrown: Throw) -> Dictionary[Vector2i, int]:
		var won: Dictionary[Vector2i, int] = {}
		for spot: Vector2i in stakes:
			var count: int = 0
			if spot == JACKPOT:
				count = stakes[spot] if thrown.face == CombatChecks.Face.ABSOLUTE_SUCCESS else 0
			elif thrown.face == CombatChecks.Face.NORMAL:
				count = stakes[spot] * ShellClubRules.payout(spot, thrown.value)
			if count > 0:
				won[spot] = count
		return won

	## 앞에서부터 dice_count개의 주사위까지 자리마다 돌아온 조개. 절대성공 칸은 주사위가 몇 개 맞혀도 올린 만큼만이다.
	func returned_after(dice_count: int) -> Dictionary[Vector2i, int]:
		var won: Dictionary[Vector2i, int] = {}
		for thrown: Throw in throws.slice(0, dice_count):
			var by_die: Dictionary[Vector2i, int] = returned_by(thrown)
			for spot: Vector2i in by_die:
				won[spot] = by_die[spot] if spot == JACKPOT else won.get(spot, 0) + by_die[spot]
		return won

	func total_staked() -> int:
		return stakes.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)

	func total_returned() -> int:
		return returned.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)


## 손에 든 조개. 판에 올린 조개는 뺀 수다.
var shells: int = FREE_SHELLS
var shells_bought: int = 0
var rounds_left: int = ROUNDS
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
			items.append(draw_normal(kind, kind == "armor"))
		prizes.append(items)
		prizes_taken.append(false)
	# 한 방문에 같은 유니크가 겹치지 않게 상품을 먼저 정하고 그 후보를 뺀다. 하나뿐이면 상품에만 내놓는다 (4-5).
	var candidates: Array[String] = loot.unique_candidates(party)
	var prize: Dictionary = draw_unique(candidates)
	if not prize.is_empty():
		prizes[Prize.UNIQUE].append(prize)
	jackpot = draw_unique(candidates)


## 판의 자리인지. 절대성공 칸도 자리지만, 그 칸과 맞닿은 선과 모서리는 자리가 아니다.
static func is_spot(spot: Vector2i) -> bool:
	var touches_jackpot: bool = JACKPOT.x - spot.x <= 1 and JACKPOT.y - spot.y <= 1
	return Rect2i(Vector2i.ZERO, JACKPOT + Vector2i.ONE).has_point(spot) and (spot == JACKPOT or not touches_jackpot)


## 눈 하나의 칸.
static func cell_of(face: int) -> Vector2i:
	return Vector2i((face - 1) % COLUMNS, (face - 1) / COLUMNS) * 2


## 자리가 닿은 눈. 칸은 하나, 선은 둘, 모서리는 넷이다. 절대성공 칸은 비어 있다.
static func faces_at(spot: Vector2i) -> Array[int]:
	var faces: Array[int] = []
	if spot == JACKPOT:
		return faces
	for y: int in range(spot.y / 2, (spot.y + 1) / 2 + 1):
		for x: int in range(spot.x / 2, (spot.x + 1) / 2 + 1):
			faces.append(1 + y * COLUMNS + x)
	return faces


## 자리에 올린 조개 1개가 일반 눈 value에서 바뀌는 수. 닿지 않으면 0이다. 선은 2로, 모서리는 4로 나누고 반올림한다.
static func payout(spot: Vector2i, value: int) -> int:
	var faces: Array[int] = faces_at(spot)
	if value not in faces:
		return 0
	return floori(PAYOUTS[value - 1] / float(faces.size()) + 0.5)


## 살아 있는 아군. 저마다 솜씨 주사위를 하나씩 굴린다.
func players() -> Array[CombatUnit]:
	return party.filter(func(unit: CombatUnit) -> bool: return unit.hit_points > 0)


## 이 유닛의 솜씨 주사위에서 자리를 맞히는 면의 수.
static func _count_faces(unit: CombatUnit, spot: Vector2i) -> int:
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var absolutes: int = unit.get_absolute_faces(CombatUnit.Ability.FINESSE)
	return range(1, sides + 1).filter(func(face: int) -> bool:
		var kind: CombatChecks.Face = CombatChecks.face_kind(sides, face, absolutes)
		return kind == CombatChecks.Face.ABSOLUTE_SUCCESS if spot == JACKPOT else (
			kind == CombatChecks.Face.NORMAL and payout(spot, CombatChecks.face_value(sides, face)) > 0)).size()


## 이번 라운드에 자리에서 조개를 한 번이라도 받을 확률. 나누어 0개가 되는 눈은 세지 않는다.
func hit_chance(spot: Vector2i) -> float:
	var miss: float = 1.0
	for unit: CombatUnit in players():
		miss *= 1.0 - _count_faces(unit, spot) / float(unit.get_ability_sides(CombatUnit.Ability.FINESSE))
	return 1.0 - miss


## 이 유닛의 솜씨 주사위에서 나오는 숫자. 낮은 것부터고, 절대실패와 절대성공 면은 뺀다.
static func normal_values(unit: CombatUnit) -> Array[int]:
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var absolutes: int = unit.get_absolute_faces(CombatUnit.Ability.FINESSE)
	var values: Array[int] = []
	for face: int in range(1, sides + 1):
		if CombatChecks.face_kind(sides, face, absolutes) == CombatChecks.Face.NORMAL:
			values.append(CombatChecks.face_value(sides, face, absolutes))
	return values


## 살아 있는 아군의 주사위로 나올 수 있는 판의 눈. 낮은 것부터다.
func reachable_faces() -> Array[int]:
	var faces: Array[int] = []
	faces.assign(range(1, PAYOUTS.size() + 1).filter(func(face: int) -> bool: return hit_chance(cell_of(face)) > 0.0))
	return faces


func staked() -> int:
	return stakes.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)


## 절대성공 칸을 보일지. 절대성공 면은 주사위 강화로만 생기므로(#1223), 그 면이 있는 아군이 없으면 칸을 비워 둔다.
func offers_jackpot() -> bool:
	return stakes.has(JACKPOT) or party.any(func(unit: CombatUnit) -> bool: return unit.get_absolute_faces(CombatUnit.Ability.FINESSE) > 0)


## 절대성공 칸을 이번 방문에 쓸 수 없는 이유. 쓸 수 있으면 빈 문자열이다.
func jackpot_blocker() -> String:
	if jackpot_taken:
		return TranslationServer.tr("획득함")
	if jackpot.is_empty():
		return TranslationServer.tr("유니크 없음")
	if hit_chance(JACKPOT) <= 0.0:
		return TranslationServer.tr("절대성공 면이 있는 주사위 없음")
	if loot.bag.size() >= loot.bag_limit():
		return TranslationServer.tr("가방에 빈 칸 없음")
	return ""


## 자리에 조개를 올릴 수 없는 이유. 올릴 수 있으면 빈 문자열이다.
func stake_blocker(spot: Vector2i) -> String:
	if rounds_left <= 0:
		return TranslationServer.tr("남은 굴림 0")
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


## 남은 굴림과 올린 조개는 화면이 수로 보이므로 이유를 따로 주지 않는다. 올린 뒤 상품을 바꾸면 가방이 차서 절대성공 칸이 막힐 수 있다.
func ready_to_roll() -> bool:
	return rounds_left > 0 and not stakes.is_empty() and not (stakes.has(JACKPOT) and not jackpot_blocker().is_empty())


## 살아 있는 아군이 솜씨 주사위를 하나씩 굴리고 판을 정산한다. 굴릴 수 없으면 null이다.
func roll() -> RoundResult:
	if not ready_to_roll():
		return null
	var result: RoundResult = RoundResult.new()
	result.stakes = stakes.duplicate()
	for unit: CombatUnit in players():
		var thrown: Throw = Throw.new()
		var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
		thrown.unit = unit
		thrown.rolled = dice.roll(sides)
		var absolutes: int = unit.get_absolute_faces(CombatUnit.Ability.FINESSE)
		thrown.value = CombatChecks.face_value(sides, thrown.rolled, absolutes)
		thrown.face = CombatChecks.face_kind(sides, thrown.rolled, absolutes)
		result.throws.append(thrown)
	result.returned = result.returned_after(result.throws.size())
	if result.returned.has(JACKPOT):
		result.unique = jackpot
		loot.earn_item(jackpot)
		jackpot_taken = true
	shells = mini(shells + result.total_returned(), SHELL_LIMIT)
	stakes.clear()
	rounds_left -= 1
	committed.emit()
	return result


## 상품을 바꿀 수 없는 이유. 바꿀 수 있으면 빈 문자열이다.
func exchange_blocker(prize: Prize) -> String:
	if prizes_taken[prize]:
		return TranslationServer.tr("교환함")
	if prizes[prize].is_empty():
		return TranslationServer.tr("유니크 없음")
	if shells < PRICES[prize]:
		return TranslationServer.tr("조개 부족")
	if loot.bag.size() + prizes[prize].size() > loot.bag_limit():
		return TranslationServer.tr("가방에 빈 칸 없음") if prizes[prize].size() == 1 else TranslationServer.tr("가방에 빈 칸 2개 필요")
	return ""


func exchange(prize: Prize) -> bool:
	if not exchange_blocker(prize).is_empty():
		return false
	shells -= PRICES[prize]
	for item: Dictionary in prizes[prize]:
		loot.earn_item(item)
	prizes_taken[prize] = true
	committed.emit()
	return true


## 조개를 살 수 없는 이유. 살 수 있으면 빈 문자열이다.
func buy_blocker() -> String:
	if shells_bought >= SHELLS_FOR_SALE:
		return TranslationServer.tr("품절")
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


func save_state() -> Dictionary:
	var placed: Array = []
	for spot: Vector2i in stakes:
		placed.append([spot, stakes[spot]])
	return {"shells": shells, "bought": shells_bought, "rounds_left": rounds_left,
		"prizes": prizes.duplicate(true), "taken": prizes_taken.duplicate(),
		"jackpot": jackpot.duplicate(true), "jackpot_taken": jackpot_taken, "stakes": placed}


func load_state(data: Dictionary) -> void:
	shells = data.shells
	shells_bought = data.bought
	rounds_left = data.rounds_left
	prizes.assign(data.prizes.duplicate(true))
	prizes_taken.assign(data.taken)
	jackpot = data.jackpot.duplicate(true)
	jackpot_taken = data.jackpot_taken
	stakes.clear()
	for placed: Array in data.stakes:
		stakes[placed[0]] = placed[1]


func is_valid_state(data: Dictionary, catalog: CombatLoot, act_number: int, _saved_party: Array) -> bool:
	# 면 저당이 있던 때의 저장에는 맡긴 수 `pawns`가 더 있다. 읽고 버린다(#1220, ADR 0003).
	if not (data.size() == (9 if data.has("pawns") else 8) and _in_range(data.get("shells"), 0, SHELL_LIMIT)
			and _in_range(data.get("bought"), 0, SHELLS_FOR_SALE) and _in_range(data.get("rounds_left"), 0, ROUNDS)
			and data.get("jackpot_taken") is bool
			and data.get("taken") is Array and data.taken.size() == PRICES.size()
			and data.taken.all(func(taken: Variant) -> bool: return taken is bool)
			and data.get("prizes") is Array and data.prizes.size() == PRICES.size()
			and data.get("jackpot") is Dictionary and data.get("stakes") is Array):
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


func unique_offers(data: Dictionary) -> Dictionary[String, bool]:
	var offers: Dictionary[String, bool] = {}
	for item: Dictionary in data.prizes[Prize.UNIQUE]:
		offers[item.id] = data.taken[Prize.UNIQUE]
	if not data.jackpot.is_empty():
		offers[data.jackpot.id] = data.jackpot_taken
	return offers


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
