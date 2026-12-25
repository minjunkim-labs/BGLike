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
	for stat: String in current_stats.merged(next_stats):
		# 발수 상한은 각궁끼리 바꿀 때만 견준다. 다른 활에서 바꾸면 효과 설명이 발수를 알려 준다.
		var is_cap: bool = stat == "barrage_cap" and current_stats.has(stat) and next_stats.has(stat)
		if stat not in CombatLoot.STAT_NAMES and stat != "heal_die" and not is_cap:
			continue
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
