class_name ForgeRules
extends HubRules
## 재련소의 규칙(#1168, 골드와 거점 5장). 장비의 강화 점수를 힘 주사위로 다시 굴리고, 장비를 재련석으로 분해한다.

## 최종 튜닝 전의 임시 수치다(골드와 거점 「미정」).
const STONE_COST: int = 3
const GOLD_COST: int = 20
const UNIQUE_STONES: int = 8
const ACT_STONES: Array[int] = [2, 3, 4]
## 일반 눈의 총점. 총점 n을 받는 가장 높은 눈이다(1~3은 0점, 4~5는 1점, …). 마지막보다 높은 눈은 모두 6점이다.
const TOTAL_TOP_FACES: Array[int] = [3, 5, 8, 10, 13, 15, 17]


## 확정한 굴림 하나. 장비는 부서졌거나(broken) 새 강화를 받을지 고르기를 기다린다.
class Roll extends RefCounted:
	var sides: int = 0
	var absolutes: int = 0
	## 나온 면(1~sides)과 그 숫자.
	var face: int = 0
	var value: int = 0
	var kind: CombatChecks.Face = CombatChecks.Face.NORMAL
	var broken: bool = false
	## 새 결과를 받으면 갖게 될 강화 점수. 부서졌으면 비어 있다.
	var enhance: Dictionary = {}
	## 수치마다 나뉜 몫. 고정과 +3 한도로 사라진 점수까지 센다. 일반 눈에만 있다.
	var shares: Dictionary[String, int] = {}


## 굴리기 전에 보이는 주사위 하나의 결과.
class Odds extends RefCounted:
	## 1부터 sides까지 면마다의 총점. 절대실패는 -1, 절대성공은 ABSOLUTE다.
	const ABSOLUTE: int = 99
	var faces: Array[int] = []
	var break_chance: float = 0.0
	## 부서지지 않았을 때, 고정하지 않은 수치가 받는 강화의 합마다 확률. break_chance와 더하면 1이다.
	var gains: Dictionary[int, float] = {}

	## 고정하지 않은 수치의 강화가 지금 합 now보다 커질 확률.
	func better_chance(now: int) -> float:
		var chance: float = 0.0
		for gain: int in gains:
			chance += gains[gain] if gain > now else 0.0
		return chance

	func _add_gain(gain: int, chance: float) -> void:
		gains[gain] = gains.get(gain, 0.0) + chance


## 굴림을 마치고 고르기를 기다리는 결과 `{place, index, enhance}`. 비용은 이미 냈다. 저장에 들어가 불러와도 같은 결과가 남는다.
var pending: Dictionary = {}


func save_state() -> Dictionary:
	return {} if pending.is_empty() else {"pending": pending.duplicate(true)}


## 가방은 검사할 때 받지 못하므로, 여기서 지금 장비와 맞지 않는 고르기는 버린다. 장비는 이전 수치 그대로 남는다.
func load_state(data: Dictionary) -> void:
	var saved: Dictionary = data.get("pending", {})
	pending = saved.duplicate(true) if not saved.is_empty() and _fits(item_at(saved.place, saved.index), saved.enhance, loot) else {}


func is_valid_state(data: Dictionary, catalog: CombatLoot, _act_number: int, saved_party: Array) -> bool:
	if data.is_empty():
		return true
	var saved: Variant = data.get("pending")
	if data.size() != 1 or not (saved is Dictionary and saved.size() == 3 and saved.get("place") in ["weapon", "armor", "bag"]
			and saved.get("index") is int and saved.index >= 0 and saved.get("enhance") is Dictionary):
		return false
	if saved.place == "bag":
		return saved.index < catalog.bag_limit()
	return saved.index < saved_party.size() and _fits(saved_party[saved.index].get(saved.place, {}), saved.enhance, catalog)


## 장비가 있는 자리. 캐릭터마다 무기·방어구, 그다음 가방 순서로 `[place, index]`다. 물약은 뺀다.
func gear_slots() -> Array[Array]:
	var slots: Array[Array] = []
	for index: int in range(party.size()):
		for place: String in ["weapon", "armor"]:
			if not item_at(place, index).is_empty():
				slots.append([place, index])
	for index: int in range(loot.bag.size()):
		if is_gear(loot.bag[index]):
			slots.append(["bag", index])
	return slots


func is_gear(item: Dictionary) -> bool:
	return loot.kind_of(item) in ["weapon", "armor"]


## place는 "weapon"·"armor"(캐릭터 번호)나 "bag"(가방 번호)다. 없으면 빈 Dictionary다.
func item_at(place: String, index: int) -> Dictionary:
	if index < 0:
		return {}
	match place:
		"weapon":
			return party[index].weapon if index < party.size() else {}
		"armor":
			return party[index].armor if index < party.size() else {}
		"bag":
			return loot.bag[index] if index < loot.bag.size() else {}
	return {}


## 힘 주사위를 굴릴 수 있는 캐릭터의 번호.
func rollers() -> Array[int]:
	var living: Array[int] = []
	living.assign(range(party.size()).filter(can_roll))
	return living


## 재련할 수 없는 이유. 할 수 있으면 빈 글이다.
func refine_blocker(item: Dictionary) -> String:
	if loot.enhanceable_stats(item).is_empty():
		return TranslationServer.tr("올릴 수 있는 수치 없음")
	if loot.refining_stones < STONE_COST:
		return TranslationServer.tr("재련석 부족")
	if loot.gold < GOLD_COST:
		return TranslationServer.tr("골드 부족")
	return ""


## 비용을 내고 ally의 힘 주사위를 한 번 굴린다. 부서지면 그 자리에서 장비가 사라지고, 아니면 pending이 고르기를 기다린다.
## held는 이번에 바꾸지 않을 수치다. 모든 수치를 고정할 수는 없다. 할 수 없는 재련이면 null이다.
func refine(place: String, index: int, ally: int, held: Array[String] = []) -> Roll:
	var item: Dictionary = item_at(place, index)
	var stats: Array[String] = loot.enhanceable_stats(item)
	if (not pending.is_empty() or not refine_blocker(item).is_empty() or not can_roll(ally)
			or stats.all(func(stat: String) -> bool: return stat in held)):
		return null
	var roll: Roll = Roll.new()
	roll.sides = party[ally].get_ability_sides(CombatUnit.Ability.STRENGTH)
	roll.absolutes = party[ally].get_absolute_faces(CombatUnit.Ability.STRENGTH)
	roll.face = dice.roll(roll.sides)
	roll.value = CombatChecks.face_value(roll.sides, roll.face, roll.absolutes)
	roll.kind = CombatChecks.face_kind(roll.sides, roll.face, roll.absolutes)
	roll.broken = roll.kind == CombatChecks.Face.ABSOLUTE_FAILURE
	# 절대성공은 쓴 비용을 그대로 돌려받는다.
	if roll.kind != CombatChecks.Face.ABSOLUTE_SUCCESS:
		loot.refining_stones -= STONE_COST
		loot.spend_gold(GOLD_COST)
	if roll.broken:
		_remove(place, index)
	else:
		roll.enhance = _new_enhancement(item, stats, held, roll)
		pending = {"place": place, "index": index, "enhance": roll.enhance.duplicate()}
	committed.emit()
	return roll


## 기다리던 결과를 받거나(take) 버린다. 버려도 비용은 돌려받지 않는다.
func resolve(take: bool) -> void:
	if pending.is_empty():
		return
	if take:
		_replace(pending.place, pending.index, CombatLoot.with_enhancement(item_at(pending.place, pending.index), pending.enhance))
	pending = {}
	committed.emit()


## 분해하면 얻는 재련석. 장비가 아니면 0이다.
func dismantle_yield(item: Dictionary) -> int:
	if not is_gear(item):
		return 0
	return UNIQUE_STONES if loot.is_unique(item) else ACT_STONES[item.act - 1]


## 장비를 없애고 재련석을 얻는다. 얻은 수를 돌려주고, 분해할 수 없으면 0이다.
func dismantle(place: String, index: int) -> int:
	var stones: int = dismantle_yield(item_at(place, index))
	if stones <= 0 or not pending.is_empty():
		return 0
	_remove(place, index)
	loot.refining_stones = mini(loot.refining_stones + stones, CombatLoot.CURRENCY_LIMIT)
	committed.emit()
	return stones


## 절대성공이 absolutes면인 sides 주사위로 수치 stat_count개 가운데 open_count개를 굴릴 때의 결과.
static func odds(sides: int, stat_count: int, open_count: int, absolutes: int = 0) -> Odds:
	var result: Odds = Odds.new()
	for face: int in range(1, sides + 1):
		var kind: CombatChecks.Face = CombatChecks.face_kind(sides, face, absolutes)
		if kind == CombatChecks.Face.ABSOLUTE_FAILURE:
			result.faces.append(-1)
			result.break_chance += 1.0 / sides
		elif kind == CombatChecks.Face.ABSOLUTE_SUCCESS:
			result.faces.append(Odds.ABSOLUTE)
			# 모두 +3이고, 무작위 한 수치의 +1은 고정한 수치가 뽑히면 사라진다.
			var bonus: float = float(open_count) / stat_count
			result._add_gain(open_count * CombatLoot.ENHANCE_LIMIT + 1, bonus / sides)
			if bonus < 1.0:
				result._add_gain(open_count * CombatLoot.ENHANCE_LIMIT, (1.0 - bonus) / sides)
		else:
			var total: int = total_of(CombatChecks.face_value(sides, face))
			result.faces.append(total)
			# 첫째가 0~총점을 고르게 받고 둘째가 나머지를 받는다. 수치가 하나면 모두 첫째의 몫이다.
			var splits: int = 1 if stat_count == 1 else total + 1
			for rest: int in range(splits):
				var kept: int = mini(total - rest, CombatLoot.ENHANCE_LIMIT) + (mini(rest, CombatLoot.ENHANCE_LIMIT) if open_count > 1 else 0)
				result._add_gain(kept, 1.0 / sides / splits)
	return result


## 일반 눈의 총점.
static func total_of(value: int) -> int:
	for total: int in range(TOTAL_TOP_FACES.size()):
		if value <= TOTAL_TOP_FACES[total]:
			return total
	return TOTAL_TOP_FACES.size() - 1


func _new_enhancement(item: Dictionary, stats: Array[String], held: Array[String], roll: Roll) -> Dictionary:
	var shares: Array[int] = []
	if roll.kind == CombatChecks.Face.ABSOLUTE_SUCCESS:
		shares.resize(stats.size())
		shares.fill(CombatLoot.ENHANCE_LIMIT)
		shares[dice.roll(stats.size()) - 1] = CombatLoot.ENHANCE_BONUS_LIMIT
	else:
		var total: int = total_of(roll.value)
		shares.append(total if stats.size() == 1 else dice.roll_between(0, total))
		if stats.size() > 1:
			shares.append(total - shares[0])
		for index: int in range(stats.size()):
			roll.shares[stats[index]] = shares[index]
		for index: int in range(shares.size()):
			shares[index] = mini(shares[index], CombatLoot.ENHANCE_LIMIT)
	# 고정한 수치의 몫은 버린다. 나머지 수치로 옮기지 않는다.
	var enhance: Dictionary = {}
	for index: int in range(stats.size()):
		enhance[stats[index]] = CombatLoot.enhancement(item, stats[index]) if stats[index] in held else shares[index]
	return enhance


## 저장한 강화 결과를 이 장비가 받을 수 있는지. 0점뿐인 결과는 강화 칸이 없는 장비와 같다.
static func _fits(item: Dictionary, enhance: Dictionary, catalog: CombatLoot) -> bool:
	var stats: Array[String] = catalog.enhanceable_stats(item)
	if enhance.size() != stats.size() or stats.is_empty():
		return false
	for stat: String in stats:
		if not (enhance.get(stat) is int and enhance[stat] >= 0 and enhance[stat] <= CombatLoot.ENHANCE_BONUS_LIMIT):
			return false
	return true


func _remove(place: String, index: int) -> void:
	if place == "bag":
		loot.bag.remove_at(index)
	else:
		_replace(place, index, {})


## 착용 중인 장비는 유닛의 설정자를 지나 잃은 HP와 마법 슬롯을 지킨다.
func _replace(place: String, index: int, item: Dictionary) -> void:
	match place:
		"weapon":
			party[index].weapon = item
		"armor":
			party[index].armor = item
		"bag":
			loot.bag[index] = item
