class_name CombatLoot
extends RefCounted
## 독립 아이템의 드랍·장착·물약과 파티 공용 가방.

const DATA_PATH: String = "res://scenes/combat/item_data.json"
const ICON_PATH: String = "res://scenes/combat/art/icons/items/%s.png"
static var STAT_NAMES: Dictionary = {
	"attack_bonus": TranslationServer.tr("공격 가산"), "damage_bonus": TranslationServer.tr("피해"), "defense_bonus": TranslationServer.tr("방어"),
	"max_hit_points": TranslationServer.tr("최대 HP"), "max_movement": TranslationServer.tr("최대 이동"),
	"strength_modifier": TranslationServer.tr("힘 가감"), "agility_modifier": TranslationServer.tr("민첩 가감"),
	"finesse_modifier": TranslationServer.tr("솜씨 가감"), "intelligence_modifier": TranslationServer.tr("지능 가감"),
	"will_modifier": TranslationServer.tr("의지 가감"), "health_modifier": TranslationServer.tr("건강 가감")
}
## 음수 범위를 허용하는 장비 수치: 수치 가감 전체 (아이템 기획 폼 3장).
const SIGNED_STATS: Array[String] = ["attack_bonus", "damage_bonus", "defense_bonus",
	"max_hit_points", "max_movement"] + CombatUnit.ABILITY_MODIFIER_KEYS

var _data: Dictionary = {}
var _items_by_id: Dictionary[String, Dictionary] = {}
var bag: Array[Dictionary] = []


func _init(source_data: Variant = null) -> void:
	var parsed: Variant = (source_data.duplicate(true) if source_data is Dictionary
		else source_data if source_data != null
		else JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)))
	assert(parsed is Dictionary, "아이템 데이터 JSON을 읽을 수 없습니다.")
	_data = parsed
	assert(int(_data.get("bag_limit", 0)) > 0, "가방 한도는 양수여야 합니다.")
	assert(int(_data.get("potion_limit", 0)) > 0, "물약 한도는 양수여야 합니다.")
	assert(float(_data.get("extra_drop_chance", -1)) >= 0.0
		and float(_data["extra_drop_chance"]) <= 1.0, "추가 드랍 확률은0~1이어야 합니다.")
	var definitions: Variant = _data.get("items", null)
	assert(definitions is Array and not definitions.is_empty(),
		"아이템 종류가 필요합니다.")
	var total_weight: int = 0
	for item: Dictionary in _data["items"]:
		var id: String = str(item.get("id", ""))
		assert(not id.is_empty() and not _items_by_id.has(id), "아이템 id가 필요하고 서로 달라야 합니다.")
		assert(item.get("kind", "") in ["weapon", "armor", "potion"], "알 수 없는 아이템 종류")
		assert(not str(item.get("name", "")).is_empty(), "아이템 이름이 필요합니다.")
		assert(int(item.get("weight", 0)) > 0, "아이템 추첨 비중은 양수여야 합니다.")
		assert(item.get("unit_icons", {}) is Dictionary, "unit_icons는 객체여야 합니다.")
		assert(ResourceLoader.exists(_definition_icon_path(item)), "아이템 아이콘이 필요합니다.")
		for unit_id: String in item.get("unit_icons", {}):
			assert(ResourceLoader.exists(_definition_icon_path(item, unit_id)), "직업별 아이콘이 없습니다.")
		total_weight += int(item["weight"])
		assert(item.get("stats", null) is Dictionary, "stats가 필요합니다. 물약은 빈 객체를 둡니다.")
		for stat: String in item["stats"]:
			assert(stat in STAT_NAMES and item["kind"] != "potion", "지원하지 않는 장비 수치")
			assert(stat != "max_hit_points" or item["kind"] == "armor",
				"최대 HP 효과는 방어구 전용입니다.")
			var act_ranges: Array = item["stats"][stat]
			assert(act_ranges.size() == 3, "장비 수치는 막별 범위3개가 필요합니다.")
			for bounds: Array in act_ranges:
				assert(is_valid_stat_bounds(stat, bounds),
					"장비 범위는 최소·최대입니다. 음수를 허용하지 않는 수치는 0 이상입니다.")
		_items_by_id[id] = item
	assert(total_weight > 0)


static func is_valid_stat_bounds(stat: String, bounds: Array) -> bool:
	return (bounds.size() == 2 and (stat in SIGNED_STATS or int(bounds[0]) >= 0)
		and int(bounds[0]) <= int(bounds[1]))


func bag_limit() -> int:
	return int(_data["bag_limit"])


func potion_limit() -> int:
	return int(_data["potion_limit"])


func extra_drop_chance() -> float:
	return float(_data["extra_drop_chance"])


## 카탈로그에 등록된 아이템 id 목록. kind가 비어 있지 않으면 그 종류만 돌려준다.
func item_ids(kind: String = "") -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in _data["items"]:
		if kind.is_empty() or entry["kind"] == kind:
			ids.append(str(entry["id"]))
	return ids


## id에 해당하는 카탈로그 정의의 사본. 없으면 빈 Dictionary다.
func definition(id: String) -> Dictionary:
	return _items_by_id[id].duplicate(true) if _items_by_id.has(id) else {}


## 물약류 항목(이름·아이콘 조회). 물약류가 아닌 id나 모르는 id는 빈 Dictionary다.
func potion_definition(id: String) -> Dictionary:
	var entry: Dictionary = _items_by_id.get(id, {})
	return entry.duplicate(true) if entry.get("kind") == "potion" else {}


## 아이템 인스턴스(`{id, stats}`)의 종류(`weapon`·`armor`·`potion`). 모르거나 비어 있으면 빈 문자열이다.
func kind_of(item: Dictionary) -> String:
	var entry: Dictionary = _catalog_entry(item)
	return "" if entry.is_empty() else str(entry["kind"])


## 아이템 인스턴스(`{id, stats}`)의 번역된 표시 이름. 모르거나 비어 있으면 빈 문자열이다.
func name_of(item: Dictionary) -> String:
	var entry: Dictionary = _catalog_entry(item)
	return "" if entry.is_empty() else TranslationServer.tr(str(entry["name"]))


## 카탈로그의 id와 수치로 런타임·저장 형식 `{id, stats}` 아이템을 만든다. 모르는 id는 빈 Dictionary다.
func make_item(id: String, stats: Dictionary = {}) -> Dictionary:
	if not _items_by_id.has(id):
		return {}
	return {"id": id, "stats": stats.duplicate(true)}


func roll_rewards(monster_count: int, dice: CombatDice, act_number: int) -> Array[Dictionary]:
	assert(act_number >= 1 and act_number <= 3, "아이템을 얻은 막은1~3입니다.")
	var rewards: Array[Dictionary] = [roll_item(dice, act_number)]
	var chance: float = extra_drop_chance()
	for index: int in range(monster_count):
		if chance >= 1.0 or dice.chance() < chance:
			rewards.append(roll_item(dice, act_number))
	return rewards


## 기존 드랍 풀에서 아이템 하나를 정한다. 상자 드랍과 승리 보상이 같은 추첨을 쓴다.
func roll_item(dice: CombatDice, act_number: int) -> Dictionary:
	var total: int = 0
	for entry: Dictionary in _data["items"]:
		total += int(entry["weight"])
	var ticket: int = dice.roll(total)
	for entry: Dictionary in _data["items"]:
		ticket -= int(entry["weight"])
		if ticket > 0:
			continue
		var stats: Dictionary = {}
		for stat: String in entry["stats"]:
			var bounds: Array = entry["stats"][stat][act_number - 1]
			stats[stat] = dice.roll_between(int(bounds[0]), int(bounds[1]))
		return {"id": str(entry["id"]), "stats": stats}
	return {}


func can_receive(unit: CombatUnit, item: Dictionary) -> bool:
	match kind_of(item):
		"weapon":
			return unit.weapon.is_empty() or bag.size() < bag_limit()
		"armor":
			return unit.armor.is_empty() or bag.size() < bag_limit()
		"potion":
			return unit.potions.size() < potion_limit()
	return false


func receive(unit: CombatUnit, item: Dictionary) -> bool:
	if not can_receive(unit, item):
		return false
	var previous: Dictionary = {}
	match kind_of(item):
		"weapon":
			previous = unit.weapon
			unit.weapon = item.duplicate(true)
		"armor":
			previous = unit.armor
			unit.armor = item.duplicate(true)
		"potion":
			unit.potions.append(str(item.get("id", "")))
		_:
			return false
	if not previous.is_empty():
		bag.append(previous)
	return true


func receive_from_bag(unit: CombatUnit, index: int) -> bool:
	if index < 0 or index >= bag.size():
		return false
	var count: int = bag.size()
	var item: Dictionary = bag[index]
	bag.remove_at(index)
	if not receive(unit, item):
		bag.insert(index, item)
		return false
	if bag.size() == count:
		var previous: Dictionary = bag.pop_back()
		bag.insert(index, previous)
	return true


## 방어구를 해제할 수 없는 이유. 해제할 수 있으면 빈 문자열이다. 무기 해제는 지원하지 않는다.
func armor_unequip_blocker(unit: CombatUnit) -> String:
	if unit.armor.is_empty():
		return tr("장착한 방어구가 없습니다.")
	if bag.size() >= bag_limit():
		return tr("공용 가방에 빈 칸이 없어 해제할 수 없습니다.")
	return ""


func unequip_armor(unit: CombatUnit) -> bool:
	if not armor_unequip_blocker(unit).is_empty():
		return false
	bag.append(unit.armor)
	unit.armor = {}
	return true


## 원본의 `slot`번 칸 물약 하나를 대상의 끝 칸으로 옮긴다. 남은 칸은 순서를 유지한다(압축 목록).
## `slot`을 생략(-1)하면 마지막 칸이다. 범위 밖 칸·자기 자신·가득 찬 대상은 거부하고 양쪽을 보존한다.
func transfer_potion(source: CombatUnit, target: CombatUnit, slot: int = -1) -> bool:
	if slot == -1:
		slot = source.potions.size() - 1
	if source == target or slot < 0 or slot >= source.potions.size() or target.potions.size() >= potion_limit():
		return false
	target.potions.append(source.potions.pop_at(slot))
	return true


## 물약류 작은 아이콘(정비 카드의 물약 칸) 경로. 모르는 id나 아이콘이 없는 데이터는 빈 문자열이다.
func pip_icon_path(id: String) -> String:
	var icon: String = str(potion_definition(id).get("icon", ""))
	return "" if icon.is_empty() else ICON_PATH % (icon + "_pip")


## 저장 파일의 물약 칸이 한도 이하이고 모두 물약류 id인지.
func is_valid_potions(value: Variant) -> bool:
	return (value is Array and value.size() <= potion_limit()
		and value.all(func(id: Variant) -> bool: return id is String and not potion_definition(id).is_empty()))


## 저장 파일의 아이템이 `{id, stats}` 형태이고 카탈로그에 있으며 수치만 정수로 굴린 값인지.
func is_valid_item(item: Variant) -> bool:
	if not item is Dictionary:
		return false
	var dict: Dictionary = item
	if dict.size() != 2 or not dict.has("id") or not dict.has("stats"):
		return false
	var entry: Dictionary = _catalog_entry(dict)
	if entry.is_empty():
		return false
	var stats: Variant = dict["stats"]
	var expected_stats: Dictionary = entry["stats"]
	if not (stats is Dictionary and (stats as Dictionary).size() == expected_stats.size()):
		return false
	# 수치는 그 종류가 어느 막에서든 굴릴 수 있는 범위 안이다.
	for stat: String in expected_stats:
		if not (stats.has(stat) and stats[stat] is int):
			return false
		var bounds: Array = expected_stats[stat]
		var min_value: int = bounds.map(func(act: Array) -> int: return int(act[0])).min()
		var max_value: int = bounds.map(func(act: Array) -> int: return int(act[1])).max()
		if stats[stat] < min_value or stats[stat] > max_value:
			return false
	return true


## 저장 파일의 장비 칸이 비어 있거나(`{}`) 지정한 종류(`weapon`·`armor`)의 유효한 아이템인지.
func is_valid_equipment(item: Variant, expected_kind: String) -> bool:
	if expected_kind not in ["weapon", "armor"] or not item is Dictionary:
		return false
	var dict: Dictionary = item
	return dict.is_empty() or (is_valid_item(dict) and kind_of(dict) == expected_kind)


## 아이템 아이콘 경로. 장착한 직업의 `unit_icons`가 있으면 그 아이콘을 쓴다.
func icon_path(item: Dictionary, unit_id: String = "") -> String:
	var entry: Dictionary = _catalog_entry(item)
	return "" if entry.is_empty() else _definition_icon_path(entry, unit_id)


func describe(item: Dictionary) -> String:
	if item.is_empty():
		return TranslationServer.tr("없음")
	var text: String = name_of(item)
	if text.is_empty():
		return TranslationServer.tr("없음")
	var stats: Variant = item.get("stats", {})
	if stats is Dictionary:
		for stat: String in stats:
			if STAT_NAMES.has(stat):
				text += " · %s%+d" % [STAT_NAMES[stat], int(stats[stat])]
	return text


func _catalog_entry(item: Dictionary) -> Dictionary:
	var id: Variant = item.get("id", "")
	if not id is String or not _items_by_id.has(id):
		return {}
	return _items_by_id[id]


static func _definition_icon_path(entry: Dictionary, unit_id: String = "") -> String:
	var icon: String = str(entry.get("unit_icons", {}).get(unit_id, entry.get("icon", "")))
	return "" if icon.is_empty() else ICON_PATH % icon
