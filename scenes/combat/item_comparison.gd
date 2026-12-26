class_name ItemComparison
extends RefCounted
## 캐릭터 한 명의 지금 장비와 새 장비의 수치 비교. 정비와 상점이 함께 쓴다.

const BETTER_COLOR: Color = Color("4ade80")
const WORSE_COLOR: Color = Color("ef4444")
const SAME_COLOR: Color = Color("9aa3b2")


## 의미 색(+ 초록 / - 빨강)으로 칠한 BBCode 한 줄(#911).
static func text(loot: CombatLoot, unit: CombatUnit, current: Dictionary, next: Dictionary) -> String:
	# 강화까지 더한 실제 수치끼리 견준다(#1168).
	var current_stats: Dictionary = CombatLoot.total_stats(current)
	var next_stats: Dictionary = CombatLoot.total_stats(next)
	var parts: PackedStringArray = []
	var stats_changed: bool = false
	for stat: String in _compared_stats(current_stats, next_stats):
		var is_cap: bool = stat == "barrage_cap"
		var label_text: String = CombatLoot.stat_label(stat, unit)
		var before: int = int(current_stats.get(stat, 0))
		var after: int = int(next_stats.get(stat, 0))
		stats_changed = stats_changed or after != before
		var entry: String
		if stat == "heal_die":
			entry = "%s %s→%s" % [label_text, "d%d" % before if before > 0 else "0", "d%d" % after if after > 0 else "0"]
		elif is_cap:
			entry = TranslationServer.tr("애기살 최대 %d발→%d발") % [before, after]
		else:
			entry = "%s %s→%s" % [label_text, _signed(before), _signed(after)]
		var tone: Color = BETTER_COLOR if after > before else WORSE_COLOR if after < before else SAME_COLOR
		parts.append("[color=#%s]%s[/color]" % [tone.to_html(false), entry])
	if stats_changed:
		return " · ".join(parts)
	# 효과만 다른 장비를 "변화 없음"이라 하면 쓸모없어 보인다.
	return (TranslationServer.tr("변화 없음") if _live_effect(loot, current) == _live_effect(loot, next)
		else TranslationServer.tr("수치는 그대로, 효과만 바뀜"))


## 설명에 넣을, 낄 수 있는 캐릭터마다 한 줄인 비교(BBCode). 아무도 못 끼면 착용 조건 한 줄이고, 장비가 아니면 비어 있다.
static func party_lines(loot: CombatLoot, item: Dictionary, party: Array[CombatUnit]) -> PackedStringArray:
	var lines: PackedStringArray = []
	if loot == null or party.is_empty() or loot.kind_of(item) not in ["weapon", "armor"]:
		return lines
	for unit: CombatUnit in party:
		if loot.can_equip(unit, item):
			# 줄이 넘치면 수치 이름과 값이 갈리지 않게 수치 사이에서만 바꾼다.
			var changes_text: String = text(loot, unit, worn(loot, unit, item), item).replace(" ", "\u00a0").replace("·\u00a0", "· ")
			lines.append("[color=#%s]%s[/color]  %s" % [SAME_COLOR.to_html(false), unit.get_short_name(), changes_text])
	if lines.is_empty():
		lines.append("[color=#%s]%s[/color]" % [UiType.BAD_COLOR.to_html(false), loot.equip_requirement_blocker(party[0], item)])
	return lines


## 비교 글에 `+1→+3`처럼 새 수치가 들어 있는지. `변화 없음`과 착용 조건에는 없다.
static func shows_values(line: String) -> bool:
	return "→" in line


## item을 끼면 바뀌는, 지금 낀 장비.
static func worn(loot: CombatLoot, unit: CombatUnit, item: Dictionary) -> Dictionary:
	return unit.weapon if loot.kind_of(item) == "weapon" else unit.armor


## 견줄 수치. 발수 상한은 각궁끼리 바꿀 때만 견준다. 다른 활에서 바꾸면 효과 설명이 발수를 알려 준다.
static func _compared_stats(current_stats: Dictionary, next_stats: Dictionary) -> Array:
	return current_stats.merged(next_stats).keys().filter(func(stat: String) -> bool:
		return (stat in CombatLoot.STAT_NAMES or stat == "heal_die"
			or stat == "barrage_cap" and current_stats.has(stat) and next_stats.has(stat)))


## item을 끼면 unit의 수치 가운데 오르는 것(x)과 내리는 것(y)의 개수. stat을 주면 그 수치만 센다.
static func changes(loot: CombatLoot, unit: CombatUnit, item: Dictionary, stat: String = "") -> Vector2i:
	var before: Dictionary = CombatLoot.total_stats(worn(loot, unit, item))
	var after: Dictionary = CombatLoot.total_stats(item)
	var count: Vector2i = Vector2i.ZERO
	for each: String in _compared_stats(before, after):
		if stat.is_empty() or each == stat:
			var step: int = signi(int(after.get(each, 0)) - int(before.get(each, 0)))
			count += Vector2i(int(step > 0), int(step < 0))
	return count


## 물건에 적힌 수치 하나의 색. 낄 수 있는 캐릭터 모두에게 지금보다 낫거나 같으면 초록, 못하거나 같으면 빨강이다.
## 캐릭터마다 다르거나 모두 같거나 아무도 못 끼면 값의 색 그대로다.
static func stat_color(loot: CombatLoot, party: Array[CombatUnit], item: Dictionary, stat: String) -> Color:
	var total: Vector2i = Vector2i.ZERO
	for unit: CombatUnit in party:
		if loot.can_equip(unit, item):
			total += changes(loot, unit, item, stat)
	if (total.x > 0) == (total.y > 0):
		return UiType.VALUE_COLOR
	return BETTER_COLOR if total.x > 0 else WORSE_COLOR


## 0에는 부호를 붙이지 않는다. 한쪽 장비에 없는 수치가 `+4→0`으로 보인다.
static func _signed(value: int) -> String:
	return "0" if value == 0 else "%+d" % value


static func badge(loot: CombatLoot, unit: CombatUnit, current: Dictionary, next: Dictionary) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text(loot, unit, current, next)
	return label


## 이미 써 버린 효과는 없는 것과 같다.
static func _live_effect(loot: CombatLoot, item: Dictionary) -> String:
	return "" if CombatLoot.is_item_spent(item) else loot.effect_description_of(item)
