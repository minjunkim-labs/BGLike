class_name CombatLoot
extends RefCounted
## 독립 아이템의 드랍·장착·물약과 파티 공용 가방.

const NINTH_LIFE: String = "ninth_life"
const NOLBU_GRANARY: String = "nolbu_granary"
const HONOR_RECOVERY: String = "honor_recovery"
const OJI_BOW: String = "oji_bow"
const OBSIDIAN_ROBE: String = "obsidian_robe"
const DATA_PATH: String = "res://scenes/combat/item_data.json"
const ICON_PATH: String = "res://scenes/combat/art/icons/items/%s.png"
const VALID_DIE_SIDES: Array[int] = [4, 6, 8, 10, 12]
## 착용 조건으로 보는 장비 수치. 이 수치가 1이면 d4, 6이면 d20이 필요하다(유니크 아이템 1장 「착용 조건」).
const REQUIREMENT_STATS: Dictionary[String, String] = {"weapon": "attack_bonus", "armor": "defense_bonus"}
## 착용 조건이 기본 공격의 능력치인 일반 무기의 equip_ability. 전사는 힘, 궁수는 솜씨, 마법사는 지능이다.
const ATTACK_ABILITY: String = "attack"
const VALID_RANGE_TYPES: Array[String] = ["melee", "ranged"]
static var STAT_NAMES: Dictionary:
	get:
		return _stat_names.value()
static var _stat_names: LocalizedValue = LocalizedValue.new(func() -> Dictionary:
	return {
	"attack_bonus": TranslationServer.tr("명중"), "damage_bonus": TranslationServer.tr("피해"), "defense_bonus": TranslationServer.tr("방어"),
	"max_hit_points": TranslationServer.tr("최대 HP"), "max_movement": TranslationServer.tr("이동력"),
	"strength_modifier": TranslationServer.tr("힘"), "agility_modifier": TranslationServer.tr("민첩"),
	"finesse_modifier": TranslationServer.tr("솜씨"), "intelligence_modifier": TranslationServer.tr("지능"),
	"will_modifier": TranslationServer.tr("의지"), "health_modifier": TranslationServer.tr("건강")
})
## 음수 범위를 허용하는 장비 수치: 수치 가감 전체 (아이템 기획 폼 3장).
const SIGNED_STATS: Array[String] = ["attack_bonus", "damage_bonus", "defense_bonus",
	"max_hit_points", "max_movement"] + CombatUnit.ABILITY_MODIFIER_KEYS

## 재화의 상한. 한 런에서 닿을 수 없는 값이다. 저장도 이 값까지만 받아들이므로 재화를 더할 때 넘기지 않는다.
const CURRENCY_LIMIT: int = 999999

## 재련소가 올리는 수치(#1168). 종류마다 두 가지이고, 아이템에 있는 것만 올린다.
const ENHANCEABLE_STATS: Dictionary[String, Array] = {
	"weapon": ["attack_bonus", "damage_bonus"], "armor": ["defense_bonus", "max_hit_points"]}
## 강화 점수의 상한. 보통은 +3이고 절대성공이 한 수치만 +4로 올린다(골드와 거점 5-1·5-3).
const ENHANCE_LIMIT: int = 3
const ENHANCE_BONUS_LIMIT: int = 4
## 최대 HP는 강화 1점에 2씩 오른다.
const HIT_POINTS_PER_ENHANCE: int = 2

static var _default_catalog: CombatLoot


## 캐릭터 하나가 장비를 낄 수 있는지와 필요한 주사위, 지금 주사위. wear_check()가 만든다.
class WearCheck extends RefCounted:
	## 직업이 못 쓰는 무기면 그 무기의 거리 유형(melee·ranged). 쓸 수 있으면 빈 글이다.
	var wrong_range: String = ""
	## 조건으로 보는 능력치. needed_sides가 0이면 뜻이 없다.
	var ability: CombatUnit.Ability = CombatUnit.Ability.STRENGTH
	## 필요한 주사위의 면 수. 주사위 조건이 없으면 0이다.
	var needed_sides: int = 0
	var current_sides: int = 0

	func fits() -> bool:
		return wrong_range.is_empty() and not lacks_die()

	func has_die() -> bool:
		return needed_sides > 0

	func lacks_die() -> bool:
		return current_sides < needed_sides

var _data: Dictionary = {}
var _items_by_id: Dictionary[String, Dictionary] = {}
var bag: Array[Dictionary] = []
## 런 안에서만 있는 재화. 새 게임은 새 CombatLoot라 0이고, 저장에 들어가며 런이 끝나면 사라진다 (#1165).
var gold: int = 0
## 재련소에서만 얻고 쓴다(#1168).
var refining_stones: int = 0
## 이번 런에 얻은 유니크의 id를 얻은 순서로. 팔거나 버려도 남아 같은 유니크를 다시 내놓지 않는다 (#1169).
var earned_uniques: Array[String] = []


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
	var weapon_weight: int = 0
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
		if id == NINTH_LIFE:
			assert(ResourceLoader.exists(ICON_PATH % str(item.get("used_icon", ""))),
				"사용된 방어구 아이콘이 필요합니다.")
		total_weight += int(item["weight"])
		if is_normal_weapon(item):
			assert(weapon_weight in [0, int(item["weight"])], "일반 무기의 추첨 비중은 모두 같아야 합니다.")
			weapon_weight = int(item["weight"])
		assert(item.get("unique", false) is bool, "unique는 불리언이어야 합니다.")
		assert(item.get("effect_id", "") is String, "effect_id는 문자열이어야 합니다.")
		assert(item.get("granted_action", "") is String, "granted_action은 문자열이어야 합니다.")
		var range_type: Variant = item.get("range_type", "")
		assert(range_type is String, "range_type은 문자열이어야 합니다.")
		if not (range_type as String).is_empty():
			assert(range_type in VALID_RANGE_TYPES and item["kind"] == "weapon",
				"range_type은 무기의 melee·ranged만 허용합니다.")
		var equip_ability: Variant = item.get("equip_ability", "")
		assert(equip_ability is String and (equip_ability in ["", ATTACK_ABILITY] or equip_ability in CombatUnit.ABILITY_IDS),
			"착용 조건 능력치 키가 올바르지 않습니다.")
		assert((equip_ability as String).is_empty() or REQUIREMENT_STATS.has(item["kind"]), "착용 조건은 장비에만 둡니다.")
		var classes: Variant = item.get("classes", [])
		assert(classes is Array and (classes as Array).all(func(id: Variant) -> bool:
			return CombatUnitDefinitions.ALLY_DEFINITIONS.values().any(func(ally: Dictionary) -> bool: return ally["art_id"] == id)),
			"classes는 아군 직업 id의 배열이어야 합니다.")
		assert(item.get("effect_description", "") is String, "effect_description은 문자열이어야 합니다.")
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
		var choice_stats: Variant = item.get("choice_stats", {})
		assert(choice_stats is Dictionary, "choice_stats는 객체여야 합니다.")
		for stat: String in choice_stats:
			assert(item["kind"] != "potion" and not item["stats"].has(stat),
				"choice_stats는 stats와 겹치지 않는 장비 수치여야 합니다.")
			var act_choices: Variant = choice_stats[stat]
			assert(act_choices is Array and (act_choices as Array).size() == 3,
				"choice_stats는 막별 후보 3개가 필요합니다.")
			for choices: Variant in act_choices:
				assert(choices is Array and not (choices as Array).is_empty(),
					"choice_stats의 막별 후보는 비어 있지 않은 배열이어야 합니다.")
				for candidate: Variant in choices:
					assert(_is_whole_number(candidate) and (stat != "heal_die" or int(candidate) in VALID_DIE_SIDES),
						"choice_stats 후보 값이 올바르지 않습니다.")
		_items_by_id[id] = item
	assert(total_weight > 0)


static func is_normal_weapon(entry: Dictionary) -> bool:
	return entry.get("kind", "") == "weapon" and not bool(entry.get("unique", false))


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


## 아이템 인스턴스(`{id, stats, act}`)의 종류(`weapon`·`armor`·`potion`). 모르거나 비어 있으면 빈 문자열이다.
func kind_of(item: Dictionary) -> String:
	var entry: Dictionary = _catalog_entry(item)
	return "" if entry.is_empty() else str(entry["kind"])


## 아이템 인스턴스(`{id, stats, act}`)의 번역된 표시 이름. 모르거나 비어 있으면 빈 문자열이다.
func name_of(item: Dictionary) -> String:
	var entry: Dictionary = _catalog_entry(item)
	return "" if entry.is_empty() else TranslationServer.tr(str(entry["name"]))


func is_unique(item_or_id: Variant) -> bool:
	return bool(_entry_from(item_or_id).get("unique", false))


func effect_id_of(item_or_id: Variant) -> String:
	return str(_entry_from(item_or_id).get("effect_id", ""))


func granted_action_of(item_or_id: Variant) -> String:
	return str(_entry_from(item_or_id).get("granted_action", ""))


func range_type_of(item_or_id: Variant) -> String:
	return str(_entry_from(item_or_id).get("range_type", ""))


static func ninth_life_description(unit: CombatUnit) -> String:
	return _shared_catalog().describe(unit.armor, unit)


static func ninth_life_used(item: Dictionary) -> bool:
	return item.get("id") == NINTH_LIFE and item.get("stats", {}).get("used") == 1


static func is_item_spent(item: Dictionary) -> bool:
	return ninth_life_used(item)


func ninth_life_revival_hp(unit: CombatUnit) -> int:
	if not has_effect(unit, NINTH_LIFE) or ninth_life_used(unit.armor):
		return 0
	return ceili(unit.get_max_hit_points() / 2.0)


func consume_revival_armor(unit: CombatUnit) -> int:
	var restored: int = ninth_life_revival_hp(unit)
	if restored <= 0:
		return 0
	var armor: Dictionary = unit.armor.duplicate(true)
	var stats: Variant = armor.get("stats", {})
	var next_stats: Dictionary = stats if stats is Dictionary else {}
	next_stats["used"] = 1
	armor["stats"] = next_stats
	unit.armor = armor
	return restored


## 이 아이템에서 재련소가 올릴 수 있는 수치. 물약과 네 수치가 없는 장비는 비어 있다.
func enhanceable_stats(item: Dictionary) -> Array[String]:
	var found: Array[String] = []
	var entry: Dictionary = _catalog_entry(item)
	for stat: String in ENHANCEABLE_STATS.get(entry.get("kind", ""), []):
		if (entry["stats"] as Dictionary).has(stat):
			found.append(stat)
	return found


## 강화 점수. 강화하지 않은 수치는 0이다.
static func enhancement(item: Dictionary, stat: String) -> int:
	return int((item.get("enhance", {}) as Dictionary).get(stat, 0))


## 강화 점수가 수치에 더하는 값.
static func enhance_value(stat: String, points: int) -> int:
	return points * HIT_POINTS_PER_ENHANCE if stat == "max_hit_points" else points


## 기본 수치에 강화를 더한 실제 수치. 화면과 전투가 모두 이 값을 쓴다.
static func stat_of(item: Dictionary, stat: String) -> int:
	return int((item.get("stats", {}) as Dictionary).get(stat, 0)) + enhance_value(stat, enhancement(item, stat))


static func total_stats(item: Dictionary) -> Dictionary:
	var totals: Dictionary = (item.get("stats", {}) as Dictionary).duplicate()
	for stat: String in item.get("enhance", {}):
		totals[stat] = stat_of(item, stat)
	return totals


## points의 강화를 가진 사본. 0점은 적지 않고, 모두 0이면 강화 칸 자체를 뺀다.
static func with_enhancement(item: Dictionary, points: Dictionary) -> Dictionary:
	var changed: Dictionary = item.duplicate(true)
	changed.erase("enhance")
	var kept: Dictionary = {}
	for stat: String in points:
		if int(points[stat]) > 0:
			kept[stat] = int(points[stat])
	if not kept.is_empty():
		changed["enhance"] = kept
	return changed


## 한 줄로 줄인 효과. 조건과 예외는 effect_detail_of가 준다.
func effect_description_of(item: Dictionary) -> String:
	return _effect_text(item).get_slice("\n", 0)


## 효과의 조건과 예외. 없으면 빈 글이다. 칸의 설명 창은 F로 펼쳤을 때만 보인다.
func effect_detail_of(item: Dictionary) -> String:
	var lines: PackedStringArray = _effect_text(item).split("\n", true, 1)
	return lines[1] if lines.size() > 1 else ""


## item_data.json의 effect_description. 첫 줄이 핵심이고 다음 줄부터 조건과 예외다.
func _effect_text(item: Dictionary) -> String:
	var entry: Dictionary = _catalog_entry(item)
	if entry.is_empty():
		return ""
	if ninth_life_used(item):
		return TranslationServer.tr("사용됨")
	var template: String = str(entry.get("effect_description", ""))
	if template.is_empty():
		return ""
	var translated: String = TranslationServer.tr(template)
	if effect_id_of(item) == OJI_BOW:
		var cap: int = int(item.get("stats", {}).get("barrage_cap", 0))
		if cap > 0 and "%d" in translated:
			return translated % cap
	if effect_id_of(item) == HONOR_RECOVERY:
		var heal_die: int = int(item.get("stats", {}).get("heal_die", 0))
		if heal_die > 0 and "%d" in translated:
			return translated % heal_die
	return translated


static func _shared_catalog() -> CombatLoot:
	if _default_catalog == null:
		_default_catalog = CombatLoot.new()
	return _default_catalog


static func weapon_property(unit: CombatUnit, key: String, fallback: Variant) -> Variant:
	if not unit.is_ally or unit.weapon.is_empty():
		return fallback
	return _shared_catalog()._catalog_entry(unit.weapon).get(key, fallback)


## 낀 무기가 전투마다 더 회복하는 마법 슬롯 칸 수(지하수의 인도자 1).
static func spell_slot_recovery(unit: CombatUnit) -> int:
	return int(weapon_property(unit, "spell_slot_recovery", 0))


## 저장 검사용: 이 방어구가 흑요석 로브인지. id가 문자열이 아닌 깨진 값도 받는다.
static func is_obsidian_robe(armor: Dictionary) -> bool:
	return str(_shared_catalog()._catalog_entry(armor).get("effect_id", "")) == OBSIDIAN_ROBE


static func has_effect_for_unit(unit: CombatUnit, effect_id: String) -> bool:
	return _shared_catalog().has_effect(unit, effect_id)


static func unit_shatters_shield_on_hit(unit: CombatUnit) -> bool:
	return has_effect_for_unit(unit, NOLBU_GRANARY)


static func passive_status_entries(unit: CombatUnit) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if unit == null:
		return entries
	if has_effect_for_unit(unit, NINTH_LIFE):
		var armor_text: String = ninth_life_description(unit)
		var title: String = armor_text.get_slice("\n", 0)
		entries.append({"id": "ninth_life", "group": CombatStatusClock.Group.TRAIT, "label": title, "name": title,
			"tooltip": armor_text, "turns": 0, "icon": "ninth_life", "spent": ninth_life_used(unit.armor)})
	return entries


static func granted_actions_for_unit(unit: CombatUnit) -> Array[String]:
	return _shared_catalog().unit_granted_actions(unit)


static func is_item_granted_action(action: String) -> bool:
	return _shared_catalog().has_granted_action(action)


static func granted_action_icon_path(action: String) -> String:
	return _shared_catalog().icon_path_for_granted_action(action)


func has_granted_action(action: String) -> bool:
	if action.is_empty():
		return false
	for entry: Dictionary in _data["items"]:
		if str(entry.get("granted_action", "")) == action:
			return true
	return false


func icon_path_for_granted_action(action: String) -> String:
	if action.is_empty():
		return ""
	for entry: Dictionary in _data["items"]:
		if str(entry.get("granted_action", "")) == action:
			return _definition_icon_path(entry)
	return ""


func has_effect(unit: CombatUnit, effect_id: String) -> bool:
	if unit == null or effect_id.is_empty():
		return false
	return effect_id_of(unit.weapon) == effect_id or effect_id_of(unit.armor) == effect_id


func stacks_shield_on_reapply(unit: CombatUnit) -> bool:
	return has_effect(unit, NOLBU_GRANARY)


func shatters_shield_on_hit(unit: CombatUnit) -> bool:
	return has_effect(unit, NOLBU_GRANARY)


func honor_recovery_heal_die(unit: CombatUnit) -> int:
	if not has_effect(unit, HONOR_RECOVERY):
		return 0
	var stats: Variant = unit.weapon.get("stats", {})
	if not stats is Dictionary:
		return 0
	var die: int = int((stats as Dictionary).get("heal_die", 0))
	return die if die > 0 else 0


func barrage_cap_for(unit: CombatUnit) -> int:
	if not has_effect(unit, OJI_BOW):
		return 0
	return CombatActionRules.barrage_cap(unit)


func unit_granted_actions(unit: CombatUnit) -> Array[String]:
	var granted: Array[String] = []
	if unit == null:
		return granted
	for equipped: Dictionary in [unit.weapon, unit.armor]:
		var action: String = granted_action_of(equipped)
		if not action.is_empty() and action not in granted:
			granted.append(action)
	return granted


## unit이 item을 낄 수 있는지와 필요한 주사위, 지금 주사위. 화면과 규칙이 모두 이것을 쓴다.
func wear_check(unit: CombatUnit, item: Dictionary) -> WearCheck:
	return _wear_check(unit.growth, item)


## 필요한 주사위는 재련 전 수치로 정하고, 그보다 크면 낄 수 있다.
func _wear_check(growth: CombatGrowth, item: Dictionary) -> WearCheck:
	var check: WearCheck = WearCheck.new()
	var entry: Dictionary = _catalog_entry(item)
	var definition: Dictionary = CombatUnitDefinitions.for_unit(growth.kind, growth.is_ally)
	if not _uses_range(definition, entry):
		check.wrong_range = entry["range_type"]
	var needs: String = str(entry.get("equip_ability", ""))
	var step: int = int((item.get("stats", {}) as Dictionary).get(REQUIREMENT_STATS.get(entry.get("kind", ""), ""), 0))
	if needs.is_empty() or step <= 0:
		return check
	check.ability = (int(definition["attack_ability"]) if needs == ATTACK_ABILITY else CombatUnit.ABILITY_IDS.find(needs)) as CombatUnit.Ability
	check.needed_sides = CombatChecks.DIE_SIDES[mini(step, CombatChecks.DIE_SIDES.size()) - 1]
	check.current_sides = growth.sides(check.ability)
	return check


## 저장 검사처럼 유닛이 없을 때는 자란 주사위로 본다. 모르는 아이템은 끼지 못한다.
func can_growth_equip(growth: CombatGrowth, item: Dictionary) -> bool:
	return not _catalog_entry(item).is_empty() and _wear_check(growth, item).fits()


func can_equip(unit: CombatUnit, item: Dictionary) -> bool:
	return unit != null and can_growth_equip(unit.growth, item)


## 직업의 기본 공격과 무기의 거리 유형이 맞는지. 무기가 아니면 늘 맞는다.
static func _uses_range(definition: Dictionary, entry: Dictionary) -> bool:
	var range_type: String = str(entry.get("range_type", ""))
	return range_type.is_empty() or (range_type == "ranged") == bool(definition.get("is_ranged", false))


## 무기의 종류. 방어구처럼 종류를 가리지 않으면 빈 글이다.
func range_type_name(item_or_id: Variant) -> String:
	match range_type_of(item_or_id):
		"melee":
			return TranslationServer.tr("근접 무기")
		"ranged":
			return TranslationServer.tr("원거리 무기")
	return ""


## 주사위와 상관없이 이 직업이 쓰는 아이템인지. 드랍과 거점은 아직 끼지 못하는 장비도 내놓으므로 이것으로 거른다.
## classes를 적은 아이템(유니크, 마나 물약)은 그 직업의 것이고, 적지 않았으면 모두의 것이다.
func suits(unit: CombatUnit, item_or_id: Variant) -> bool:
	var entry: Dictionary = _entry_from(item_or_id)
	return (not entry.is_empty() and _uses_range(CombatUnitDefinitions.for_unit(unit.kind, unit.is_ally), entry)
		and (not entry.has("classes") or unit.get_art_id() in entry["classes"]))


## 낄 수 없는 까닭. 낄 수 있으면 빈 글이다. with_current면 지금 주사위도 적는다(거점의 물건).
func equip_requirement_blocker(unit: CombatUnit, item: Dictionary, with_current: bool = false) -> String:
	if unit == null or kind_of(item).is_empty():
		return ""
	var check: WearCheck = wear_check(unit, item)
	# 종류가 다르면 주사위를 키워도 소용없으므로 먼저 알린다.
	if not check.wrong_range.is_empty():
		return TranslationServer.tr("착용 조건: %s") % range_type_name(item)
	if not check.lacks_die():
		return ""
	var needed: String = TranslationServer.tr("착용 조건: %s") % ("%s d%d" % [CombatUnit.ability_name(check.ability), check.needed_sides])
	return needed if not with_current else "%s %s" % [needed, TranslationServer.tr("(지금 d%d)") % check.current_sides]


## 카탈로그의 id와 수치, 얻은 막으로 런타임·저장 형식 `{id, stats, act}` 아이템을 만든다. 모르는 id는 빈 Dictionary다.
## 얻은 막은 상점 판매가의 기준이다(골드와 거점 3-4). 캐릭터의 물약 칸은 id만 가져 막을 잊지만, 물약 값은 막과 상관없다.
func make_item(id: String, stats: Dictionary = {}, act_number: int = 1) -> Dictionary:
	if not _items_by_id.has(id):
		return {}
	var item_stats: Dictionary = stats.duplicate(true)
	if id == NINTH_LIFE and not item_stats.has("used"):
		item_stats["used"] = 0
	return {"id": id, "stats": item_stats, "act": act_number}


func roll_rewards(monster_count: int, dice: CombatDice, act_number: int, party: Array[CombatUnit] = []) -> Array[Dictionary]:
	assert(act_number >= 1 and act_number <= 3, "아이템을 얻은 막은1~3입니다.")
	var rewards: Array[Dictionary] = [roll_item(dice, act_number, party)]
	var chance: float = extra_drop_chance()
	for index: int in range(monster_count):
		if chance >= 1.0 or dice.chance() < chance:
			rewards.append(roll_item(dice, act_number, party))
	return rewards


## 상한을 넘기지 않고 골드를 더한다. 넘긴 채 저장하면 이어하기가 그 저장을 읽지 못한다.
func earn_gold(amount: int) -> void:
	gold = mini(gold + amount, CURRENCY_LIMIT)


## 골드가 모자라면 쓰지 않고 false다.
func spend_gold(amount: int) -> bool:
	if amount < 0 or amount > gold:
		return false
	gold -= amount
	return true


## 산 물건이나 받은 상품의 사본을 공용 가방에 넣는다. 유니크면 이번 런의 기록에도 남긴다. 빈 칸은 부르는 쪽이 확인한다.
func earn_item(item: Dictionary) -> void:
	bag.append(item.duplicate(true))
	if is_unique(item) and item.id not in earned_uniques:
		earned_uniques.append(item.id)


## 드랍 아이템 하나를 굴린다. 상자 드랍과 승리 보상이 같은 추첨을 쓰고, 유니크는 나오지 않는다(#1169).
## 장비와 물약은 반반이고, 그 안에서 카테고리(일반 무기·방어구·물약)를 비중으로 뽑는다. 무기는 파티의 직업이 쓰는 일반 무기 중 균등 선택한다.
func roll_item(dice: CombatDice, act_number: int, party: Array[CombatUnit] = []) -> Dictionary:
	var pool: Array[Dictionary] = _drop_pool(party)
	# 카테고리 순서는 파티와 상관없이 거르기 전 카탈로그 순서로 고정한다.
	var weapons: Array[Dictionary] = pool.filter(is_normal_weapon)
	var categories: Array[Dictionary] = []
	var weapon_placed: bool = false
	var gear_weight: int = 0
	var potion_weight: int = 0
	for entry: Dictionary in _data["items"]:
		if is_normal_weapon(entry):
			if weapon_placed or weapons.is_empty():
				continue
			weapon_placed = true
		elif not pool.has(entry):
			continue
		categories.append(entry)
		if entry["kind"] == "potion":
			potion_weight += int(entry["weight"])
		else:
			gear_weight += int(entry["weight"])
	if categories.is_empty():
		return {}
	# 물약의 종류가 늘어도 반반이게, 표를 상대 쪽 비중의 합만큼 곱한다. 한쪽이 비면 다른 쪽만 나온다.
	var gear_share: int = maxi(1, potion_weight)
	var potion_share: int = maxi(1, gear_weight)
	var ticket: int = dice.roll(gear_weight * gear_share + potion_weight * potion_share)
	for entry: Dictionary in categories:
		ticket -= int(entry["weight"]) * (potion_share if entry["kind"] == "potion" else gear_share)
		if ticket > 0:
			continue
		if is_normal_weapon(entry):
			entry = weapons[dice.roll(weapons.size()) - 1]
		return _roll_values(entry, dice, act_number)
	return {}


## 상점 진열처럼 종류를 정해 두고 유니크가 아닌 아이템 하나를 굴린다. 드랍과 같이 파티의 직업이 쓰는 무기만 나오고,
## 같은 종류 안에서는 추첨 비중을 따른다. 후보가 없으면 빈 Dictionary다.
func roll_normal(kind: String, dice: CombatDice, act_number: int, party: Array[CombatUnit],
		upper_half: bool = false) -> Dictionary:
	var pool: Array[Dictionary] = _drop_pool(party).filter(func(entry: Dictionary) -> bool:
		return entry["kind"] == kind)
	var total: int = 0
	for entry: Dictionary in pool:
		total += int(entry["weight"])
	if total <= 0:
		return {}
	var ticket: int = dice.roll(total)
	for entry: Dictionary in pool:
		ticket -= int(entry["weight"])
		if ticket <= 0:
			return _roll_values(entry, dice, act_number, upper_half)
	return {}


## 파티의 직업에 맞고 이번 런에 얻은 적 없는 유니크의 id. 카탈로그 순서다. 쓰러진 아군의 직업도 세고, 주사위가 모자라도 나온다.
func unique_candidates(party: Array[CombatUnit]) -> Array[String]:
	return item_ids().filter(func(id: String) -> bool:
		return is_unique(id) and id not in earned_uniques and _party_suits(party, _items_by_id[id]))


## 유니크 하나를 act_number막의 수치로 굴린다.
func roll_unique(id: String, dice: CombatDice, act_number: int) -> Dictionary:
	return _roll_values(_items_by_id[id], dice, act_number)


## 유니크를 카탈로그 순서로 하나씩 act_number막의 수치로 굴린다. 파티가 못 끼는 것도 넣는다(디버그 테스트 진입).
func roll_uniques(dice: CombatDice, act_number: int) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for entry: Dictionary in _data["items"]:
		if bool(entry.get("unique", false)):
			items.append(_roll_values(entry, dice, act_number))
	return items


## upper_half면 범위의 위쪽 절반만 쓴다. 값이 홀수 개면 가운데 값도 넣는다(골드와 거점 4-4).
func _roll_values(entry: Dictionary, dice: CombatDice, act_number: int, upper_half: bool = false) -> Dictionary:
	var stats: Dictionary = {}
	for stat: String in entry["stats"]:
		var bounds: Array = entry["stats"][stat][act_number - 1]
		var low: int = int(bounds[0])
		var high: int = int(bounds[1])
		stats[stat] = dice.roll_between(ceili((low + high) / 2.0) if upper_half else low, high)
	var choice_stats: Dictionary = entry.get("choice_stats", {})
	for stat: String in choice_stats:
		var act_choices: Array = choice_stats[stat][act_number - 1]
		stats[stat] = int(act_choices[dice.roll(act_choices.size()) - 1])
	return make_item(str(entry["id"]), stats, act_number)


func can_receive(unit: CombatUnit, item: Dictionary) -> bool:
	if not can_equip(unit, item):
		return false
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
		return tr("장착한 방어구 없음")
	if bag.size() >= bag_limit():
		return tr("가방에 빈 칸 없음")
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


## 저장 파일의 아이템이 `{id, stats, act}`(강화했으면 `enhance`까지) 형태이고 카탈로그에 있으며 수치만 정수로 굴린 값인지.
func is_valid_item(item: Variant) -> bool:
	if not item is Dictionary:
		return false
	var dict: Dictionary = item
	if dict.size() != 3 + int(dict.has("enhance")) or not dict.has("id") or not dict.has("stats"):
		return false
	if not (dict.get("act") is int and dict["act"] >= 1 and dict["act"] <= 3):
		return false
	var entry: Dictionary = _catalog_entry(dict)
	if entry.is_empty() or dict.has("enhance") and not _is_valid_enhancement(dict):
		return false
	var stats: Variant = dict["stats"]
	var expected_stats: Dictionary = entry["stats"]
	var expected_choice_stats: Dictionary = entry.get("choice_stats", {})
	if entry["id"] == NINTH_LIFE:
		return (stats is Dictionary and stats.size() == 1 and stats.get("used") is int
			and stats["used"] in [0, 1])
	if not (stats is Dictionary and (stats as Dictionary).size() == expected_stats.size() + expected_choice_stats.size()):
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
	for stat: String in expected_choice_stats:
		if not (stats.has(stat) and stats[stat] is int):
			return false
		var value: int = stats[stat]
		if stat == "heal_die" and value not in VALID_DIE_SIDES:
			return false
		var allowed: bool = false
		for act_choices: Array in expected_choice_stats[stat]:
			for candidate: Variant in act_choices:
				if int(candidate) == value:
					allowed = true
					break
			if allowed:
				break
		if not allowed:
			return false
	return true


## 저장 파일의 보상이나 바닥 드랍인지. 드랍에는 유니크가 없다(#1169).
func is_valid_drop(item: Variant) -> bool:
	return is_valid_item(item) and not is_unique(item)


## 강화 칸은 비어 있지 않고, 올릴 수 있는 수치에 1점부터 절대성공의 상한까지만 있다.
func _is_valid_enhancement(item: Dictionary) -> bool:
	var points: Variant = item["enhance"]
	if not points is Dictionary or (points as Dictionary).is_empty():
		return false
	var allowed: Array[String] = enhanceable_stats(item)
	for stat: Variant in points:
		if not (stat is String and stat in allowed and points[stat] is int
				and points[stat] >= 1 and points[stat] <= ENHANCE_BONUS_LIMIT):
			return false
	return true


## 저장 파일의 장비 칸이 비어 있거나(`{}`) 지정한 종류(`weapon`·`armor`)의 유효한 아이템인지.
func is_valid_equipment(item: Variant, expected_kind: String) -> bool:
	if expected_kind not in ["weapon", "armor"] or not item is Dictionary:
		return false
	var dict: Dictionary = item
	return dict.is_empty() or (is_valid_item(dict) and kind_of(dict) == expected_kind)


## 저장 파일의 장비 칸이 해당 유닛의 착용 조건까지 만족하는지.
func is_valid_equipment_for_unit(item: Variant, expected_kind: String, growth: CombatGrowth) -> bool:
	if not is_valid_equipment(item, expected_kind):
		return false
	var dict: Dictionary = item
	if dict.is_empty():
		return true
	return can_growth_equip(growth, dict)


## 아이템 아이콘 경로. 장착한 직업의 `unit_icons`가 있으면 그 아이콘을 쓴다.
func icon_path(item: Dictionary, unit_id: String = "") -> String:
	var entry: Dictionary = _catalog_entry(item)
	if entry.is_empty():
		return ""
	if ninth_life_used(item):
		return ICON_PATH % str(entry["used_icon"])
	return _definition_icon_path(entry, unit_id)


static func stat_label(stat: String, owner: CombatUnit = null) -> String:
	if stat == "heal_die":
		return TranslationServer.tr("회복")
	if stat == "barrage_cap":
		return TranslationServer.tr("애기살")
	var base: String = str(STAT_NAMES.get(stat, stat))
	if owner != null and stat in ["attack_bonus", "damage_bonus"]:
		return "%s %s" % [CombatUnit.ability_name(owner.get_attack_ability()), base]
	return base


## 수치 이름 앞에 붙는 그림. 능력치 가감은 그 능력치의 그림이다.
static func stat_icon_path(stat: String) -> String:
	if stat.ends_with("_modifier"):
		return CombatUnit.ability_icon_path(CombatUnit.ABILITY_MODIFIER_KEYS.find(stat) as CombatUnit.Ability)
	if stat == "barrage_cap":
		return "res://scenes/combat/art/icons/skills/aegisal.png"
	if stat == "heal_die":
		return "res://scenes/combat/art/icons/skills/potion.png"
	return CombatUnit.stat_icon_path({"attack_bonus": "attack", "damage_bonus": "damage", "defense_bonus": "ac",
		"max_hit_points": "hp", "max_movement": "movement"}.get(stat, "attack"))


## 화면에 보일 수치. 발수 상한처럼 효과 설명에 든 수치와 내부 상태는 뺀다.
static func shown_stats(item: Dictionary) -> Array[String]:
	var shown: Array[String] = []
	for stat: String in item.get("stats", {}):
		if STAT_NAMES.has(stat) or stat == "heal_die":
			shown.append(stat)
	return shown


## shown_stats()의 수치마다 [이름, 값].
func stat_lines(item: Dictionary, owner: CombatUnit = null) -> Array[PackedStringArray]:
	var lines: Array[PackedStringArray] = []
	for stat: String in shown_stats(item):
		if STAT_NAMES.has(stat):
			var value: String = "%+d" % stat_of(item, stat)
			if enhancement(item, stat) > 0:
				value += TranslationServer.tr("(강화 +%d)") % enhance_value(stat, enhancement(item, stat))
			lines.append(PackedStringArray([stat_label(stat, owner), value]))
		else:
			lines.append(PackedStringArray([stat_label(stat, owner), "d%d" % int(item["stats"][stat])]))
	return lines


func describe(item: Dictionary, owner: CombatUnit = null) -> String:
	if item.is_empty():
		return TranslationServer.tr("없음")
	var text: String = name_of(item)
	if text.is_empty():
		return TranslationServer.tr("없음")
	for line: PackedStringArray in stat_lines(item, owner):
		text += " · " + " ".join(line)
	var effect_text: String = effect_description_of(item)
	if ninth_life_used(item):
		text += " · " + effect_text
	elif not effect_text.is_empty():
		text += "\n" + effect_text
		# F로 펼칠 수 없는 전투 화면에서도 예외를 잃지 않는다.
		var detail: String = effect_detail_of(item)
		if not detail.is_empty():
			text += "\n" + detail
	return text


## 드랍과 일반 진열에 나올 수 있는 아이템. 유니크와 파티의 어느 직업도 못 쓰는 무기를 뺀다. 주사위가 모자란 장비는 나온다. 파티가 비면 장비를 거르지 않는다.
func _drop_pool(party: Array[CombatUnit]) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for entry: Dictionary in _data["items"]:
		if not bool(entry.get("unique", false)) and (party.is_empty() or _party_suits(party, entry)):
			pool.append(entry)
	return pool


func _party_suits(party: Array[CombatUnit], entry: Dictionary) -> bool:
	for member: CombatUnit in party:
		if suits(member, entry):
			return true
	return false


func _entry_from(item_or_id: Variant) -> Dictionary:
	if item_or_id is String:
		return _items_by_id.get(item_or_id, {})
	if item_or_id is Dictionary:
		return _catalog_entry(item_or_id)
	return {}


func _catalog_entry(item: Dictionary) -> Dictionary:
	var id: Variant = item.get("id", "")
	if not id is String or not _items_by_id.has(id):
		return {}
	return _items_by_id[id]


static func _is_whole_number(value: Variant) -> bool:
	return value is int or (value is float and is_equal_approx(value, roundf(value)))


static func _definition_icon_path(entry: Dictionary, unit_id: String = "") -> String:
	var icon: String = str(entry.get("unit_icons", {}).get(unit_id, entry.get("icon", "")))
	return "" if icon.is_empty() else ICON_PATH % icon
