class_name ItemCell
extends RefCounted
## 아이템 하나를 보이는 36×36 칸 버튼과 그 설명 글. 정비와 거점 시설 화면이 같은 모양을 쓴다.

## 설명 글이 아이템(CombatLoot.describe)인 칸의 표시.
const ITEM_META: StringName = &"item_tip"
const USED_ICON_TINT: Color = Color("8a939b")
const SIDE: float = 36.0
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
const ICON_COLORS: Array[String] = ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color",
	"icon_hover_pressed_color"]
## 설명에 덧붙일, 캐릭터마다 지금 장비와 견준 줄(BBCode). compare_with()가 넣는다.
const COMPARE_META: StringName = &"item_compare"
## 견준 줄에 새 수치가 모두 있어 설명의 수치 줄을 되풀이하지 않아도 되는지.
const COMPARE_FULL_META: StringName = &"item_compare_full"
## 두 아이템을 함께 주는 칸에서 둘째 아이템의 설명(BBCode).
const SECOND_META: StringName = &"second_item"


## item이 비어 있으면 빈 칸이다. frame은 `slot_inset`이나 받지 않은 보상의 `slot_gold`, 상점 진열의 `slot`이고, 고르면 두꺼운 금색 테두리가 남는다.
static func create(node_name: String, loot: CombatLoot, item: Dictionary, tooltip: HoverTooltip, group: ButtonGroup,
		frame: String = "slot_inset", unit_id: String = "", owner: CombatUnit = null) -> Button:
	var cell: Button = HoverTooltip.HoverButton.new()
	tooltip.attach(cell)
	cell.name = node_name
	cell.custom_minimum_size = Vector2(SIDE, SIDE)
	cell.toggle_mode = true
	cell.button_group = group
	cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_theme_constant_override("icon_max_width", CombatActionRules.ICON_SIZE)
	cell.icon = icon(loot, item, unit_id)
	if CombatLoot.is_item_spent(item):
		tint(cell, USED_ICON_TINT)
	cell.material = PIXEL_ART
	if not item.is_empty() and loot != null:
		cell.tooltip_text = loot.describe(item, owner)
		cell.set_meta(ITEM_META, true)
		CombatEnhanceBadge.put(cell, item)
	for state: String in ["normal", "disabled"]:
		cell.add_theme_stylebox_override(state, UiFrames.box(frame))
	cell.add_theme_stylebox_override("hover", UiFrames.box("slot_gold_hover" if frame == "slot_gold" else "slot_hover"))
	for state: String in ["pressed", "hover_pressed"]:
		cell.add_theme_stylebox_override(state, UiFrames.box("slot_selected"))
	cell.add_theme_stylebox_override("focus", UiFrames.box("focus"))
	return cell


## 아직 끼지 않은 장비 칸의 설명에 party의 누가 낄 수 있고 지금 장비보다 나은지를 더한다. 장비가 아니면 아무것도 하지 않는다.
static func compare_with(cell: Button, loot: CombatLoot, item: Dictionary, party: Array[CombatUnit]) -> void:
	var lines: PackedStringArray = ItemComparison.party_lines(loot, item, party)
	if not lines.is_empty():
		cell.set_meta(COMPARE_META, lines)
		cell.set_meta(COMPARE_FULL_META, _is_told_by(lines, item))


## 두 아이템을 함께 주는 칸은 아이템마다 이름·비교·효과를 차례로 설명한다.
static func compare_pair(cell: Button, loot: CombatLoot, items: Array, party: Array[CombatUnit]) -> void:
	compare_with(cell, loot, items[0], party)
	var lines: PackedStringArray = ItemComparison.party_lines(loot, items[1], party)
	cell.set_meta(SECOND_META, _described(loot.describe(items[1]), lines, _is_told_by(lines, items[1])))


## 비교 줄만 보여도 아이템의 수치가 모두 드러나는지. 재련한 몫과 효과를 다 쓴 표시는 비교 줄에 없다.
static func _is_told_by(lines: PackedStringArray, item: Dictionary) -> bool:
	return (not lines.is_empty() and not CombatLoot.is_item_spent(item) and not item.has("enhance")
		and Array(lines).all(ItemComparison.shows_values))


static func icon(loot: CombatLoot, item: Dictionary, unit_id: String = "") -> Texture2D:
	if loot == null:
		return null
	var path: String = loot.icon_path(item, unit_id)
	return null if path.is_empty() else load(path) as Texture2D


static func tint(cell: Button, color: Color) -> void:
	for icon_color: String in ICON_COLORS:
		cell.add_theme_color_override(icon_color, color)


## HoverTooltip.format에 넣는다. 아이템은 이름, 수치, 효과를 줄로 나누고 이름만 강조한다. 버튼의 이유 같은 다른 글은 그대로 보인다.
static func format_tooltip(target: Control) -> String:
	if target is GoldAmount:
		return HoverTooltip.headed(target.tooltip_text)
	if not target.has_meta(ITEM_META):
		return CombatActionRules.escape_bbcode(target.tooltip_text)
	var shown: String = _described(target.tooltip_text, target.get_meta(COMPARE_META, PackedStringArray()), target.get_meta(COMPARE_FULL_META, false))
	return shown + "\n" + target.get_meta(SECOND_META) if target.has_meta(SECOND_META) else shown


## 아이템 하나의 설명. compared는 견준 줄이고, 그 줄에 수치가 다 있으면(told) 수치 줄을 뺀다.
static func _described(text: String, compared: PackedStringArray, told: bool) -> String:
	var lines: PackedStringArray = text.split("\n", true, 1)
	var head: PackedStringArray = lines[0].split(" · ", true, 1)
	if told:
		head.resize(1)
	var shown: String = HoverTooltip.headed("\n".join(head))
	if not compared.is_empty():
		shown += "\n" + "\n".join(compared)
	if lines.size() > 1:
		# 효과 글의 `2d4+2`는 장비가 더한 값이 아니라 가감 색(초록·빨강)을 칠하지 않는다.
		shown += "\n[color=#%s]%s[/color]" % [HoverTooltip.BODY_COLOR.to_html(false),
			UiType.bold_numbers(CombatUnit.decorate_abilities(CombatActionRules.escape_bbcode(lines[1])))]
	return shown
