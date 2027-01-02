class_name ShopRules
extends HubRules
## 상점 규칙(docs/design/growth/gold-hub.md 3장, #1166). 진열, 가격, 방문당 한 번의 흥정이나 감정, 판매를 정한다.
## 가격과 비율은 최종 튜닝 전의 임시 수치다.

## 진열 칸의 순서와 종류. 유니크 칸은 후보가 없으면 빈 Dictionary다.
const UNIQUE: String = "unique"
const STOCK_KINDS: Array[String] = ["weapon", "armor", UNIQUE, "potion"]
const POTION_PRICES: Dictionary[String, int] = {
	"healing_potion": 15, "mana_potion": 25, "oil_bottle": 20, "poison_fog_bottle": 25, "water_bottle": 15
}
## 1막과 2막의 값.
const EQUIPMENT_PRICES: Array[int] = [40, 60]
const UNIQUE_PRICES: Array[int] = [120, 160]
const SELL_PERCENT: int = 50
## 절대실패와 절대성공이 바꾸는 값의 크기(%). 나머지 눈은 (눈 - 1)%다.
const FAILURE_PERCENT: int = 20
const CRITICAL_PERCENT: int = 25
## 아군이 장착하는 자리의 순서.
const WORN_KINDS: Array[String] = ["weapon", "armor"]
## 흥정은 구매가를, 감정은 판매가를 바꾼다. 한 방문에 둘 중 하나만 한 번 한다.
const HAGGLE: String = "haggle"
const APPRAISE: String = "appraise"

var stock: Array[Dictionary] = []
## 진열 칸마다 샀는지. 산 칸은 다시 채우지 않는다.
var sold: Array[bool] = []
## 이번 방문에 한 행동(HAGGLE·APPRAISE)과 굴린 아군, 나온 면(1~n). 아직 굴리지 않았으면 빈 글, -1, 0이다.
var deal: String = ""
var deal_ally: int = -1
var deal_face: int = 0


func begin() -> void:
	for kind: String in STOCK_KINDS:
		stock.append(draw_unique(loot.unique_candidates(party)) if kind == UNIQUE else draw_normal(kind))
		sold.append(false)


func save_state() -> Dictionary:
	return {"stock": stock, "sold": sold, "deal": deal, "deal_ally": deal_ally, "deal_face": deal_face}


func load_state(data: Dictionary) -> void:
	stock.assign(data.stock)
	sold.assign(data.sold)
	deal = data.deal
	deal_ally = data.deal_ally
	deal_face = data.deal_face


func is_valid_state(data: Dictionary, catalog: CombatLoot, act_number: int, saved_party: Array) -> bool:
	if not (data.size() == 5 and data.get("stock") is Array and data.get("sold") is Array
			and data.stock.size() == STOCK_KINDS.size() and data.sold.size() == STOCK_KINDS.size()
			and data.sold.all(func(value: Variant) -> bool: return value is bool)
			and data.get("deal") is String and data.get("deal_ally") is int and data.get("deal_face") is int):
		return false
	for index: int in range(STOCK_KINDS.size()):
		var item: Variant = data.stock[index]
		var is_unique_slot: bool = STOCK_KINDS[index] == UNIQUE
		if is_unique_slot and item is Dictionary and item.is_empty() and not data.sold[index]:
			continue
		if not (catalog.is_valid_item(item) and catalog.is_unique(item) == is_unique_slot
				and (is_unique_slot or catalog.kind_of(item) == STOCK_KINDS[index]) and item.act == act_number):
			return false
	if data.deal.is_empty():
		return data.deal_ally == -1 and data.deal_face == 0
	if not (data.deal in [HAGGLE, APPRAISE] and data.deal_ally >= 0 and data.deal_ally < saved_party.size()):
		return false
	var roller: Dictionary = saved_party[data.deal_ally]
	# 성장은 전투 칸을 검증할 때 이미 확인했다.
	var sides: int = CombatUnit.saved_growth(roller, CombatUnit.SAVED_INT_LIMIT).sides(CombatUnit.Ability.INTELLIGENCE)
	return (roller.hit_points > 0 and data.deal_face >= 1 and data.deal_face <= sides)


func unique_offers(data: Dictionary) -> Dictionary[String, bool]:
	var offers: Dictionary[String, bool] = {}
	var slot: int = STOCK_KINDS.find(UNIQUE)
	if not data.stock[slot].is_empty():
		offers[data.stock[slot].id] = data.sold[slot]
	return offers


func has_dealt() -> bool:
	return not deal.is_empty()


## 흥정이나 감정에 굴리는 지능 주사위의 면 수. 장비 가감은 쓰지 않는다.
func die_sides(ally: int) -> int:
	return party[ally].get_ability_sides(CombatUnit.Ability.INTELLIGENCE)


## 아군 하나의 지능 주사위를 굴려 이번 방문의 구매가나 판매가를 정한다. 이미 했거나 쓰러진 아군이면 false다.
func make_deal(kind: String, ally: int) -> bool:
	if has_dealt() or kind not in [HAGGLE, APPRAISE] or not can_roll(ally):
		return false
	deal = kind
	deal_ally = ally
	deal_face = dice.roll(die_sides(ally))
	committed.emit()
	return true


## 그 지능 주사위에서 절대성공이 되는 면의 수.
func die_absolutes(ally: int) -> int:
	return party[ally].get_absolute_faces(CombatUnit.Ability.INTELLIGENCE)


## 나온 면이 플레이어에게 이로운 쪽으로 바꾸는 비율(%). 절대실패는 음수다.
static func gain_percent(sides: int, face: int, absolutes: int = 0) -> int:
	match CombatChecks.face_kind(sides, face, absolutes):
		CombatChecks.Face.ABSOLUTE_FAILURE:
			return -FAILURE_PERCENT
		CombatChecks.Face.ABSOLUTE_SUCCESS:
			return CRITICAL_PERCENT
	return CombatChecks.face_value(sides, face) - 1


func _deal_gain() -> int:
	return gain_percent(die_sides(deal_ally), deal_face, die_absolutes(deal_ally))


## 이번 방문의 구매가와 판매가에 더하는 비율(%). 흥정은 구매가를 깎고 감정은 판매가를 올린다.
func buy_percent() -> int:
	return -_deal_gain() if deal == HAGGLE else 0


func sell_percent() -> int:
	return _deal_gain() if deal == APPRAISE else 0


## 흥정과 감정 전의 값. 장비는 수치와 상관없이 종류와 얻은 막으로만 정한다. 거점은 2막 뒤까지만 있다.
func base_price(item: Dictionary) -> int:
	if loot.kind_of(item) == "potion":
		return POTION_PRICES[item.id]
	return (UNIQUE_PRICES if loot.is_unique(item) else EQUIPMENT_PRICES)[mini(int(item.act), EQUIPMENT_PRICES.size()) - 1]


## 값은 내림한 정수 골드다.
func buy_price(index: int) -> int:
	return base_price(stock[index]) * (100 + buy_percent()) / 100


## 감정 전의 판매가.
func base_sell_price(item: Dictionary) -> int:
	return base_price(item) * SELL_PERCENT / 100


func sell_price(item: Dictionary) -> int:
	return base_price(item) * SELL_PERCENT * (100 + sell_percent()) / 10000


func has_bag_room() -> bool:
	return loot.bag.size() < loot.bag_limit()


func can_buy(index: int) -> bool:
	return (index >= 0 and index < stock.size() and not sold[index] and not stock[index].is_empty() and has_bag_room()
		and buy_price(index) <= loot.gold)


## 산 아이템은 공용 가방에 넣는다. 골드가 모자라거나 빈 칸이 없으면 아무것도 바꾸지 않고 false다.
func buy(index: int) -> bool:
	if not can_buy(index) or not loot.spend_gold(buy_price(index)):
		return false
	sold[index] = true
	loot.earn_item(stock[index])
	committed.emit()
	return true


## 아군이 장착한 장비. kind는 "weapon"이나 "armor"다. 없으면 빈 Dictionary다.
func worn(ally: int, kind: String) -> Dictionary:
	if ally < 0 or ally >= party.size() or kind not in WORN_KINDS:
		return {}
	return party[ally].weapon if kind == "weapon" else party[ally].armor


## 장착한 장비를 바로 판다. 그 자리는 비고, 유닛의 설정자를 지나 잃은 HP를 지킨다.
func sell_worn(ally: int, kind: String) -> bool:
	var item: Dictionary = worn(ally, kind)
	if item.is_empty():
		return false
	loot.earn_gold(sell_price(item))
	if kind == "weapon":
		party[ally].weapon = {}
	else:
		party[ally].armor = {}
	committed.emit()
	return true


## 가방의 아이템을 판다. 아직 받지 않은 보상은 팔 수 없다.
func sell(index: int) -> bool:
	if index < 0 or index >= loot.bag.size():
		return false
	loot.earn_gold(sell_price(loot.bag[index]))
	loot.bag.remove_at(index)
	committed.emit()
	return true
