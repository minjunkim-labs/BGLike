class_name ItemCell
extends RefCounted
## 아이템 하나를 보이는 36×36 칸 버튼과 그 설명 글. 정비와 거점 시설 화면이 같은 모양을 쓴다.

const USED_ICON_TINT: Color = Color("8a939b")
const SIDE: float = 36.0
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
const ICON_COLORS: Array[String] = ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color",
	"icon_hover_pressed_color"]
## 칸의 설명 글 전체(BBCode). 이름, 수치표, 효과 순서다.
const TIP_META: StringName = &"item_tip_text"


## item이 비어 있으면 빈 칸이다. frame은 `slot_inset`이나 받지 않은 보상의 `slot_gold`, 상점 진열의 `slot`이고, 고르면 두꺼운 금색 테두리가 남는다.
static func create(node_name: String, loot: CombatLoot, item: Dictionary, tooltip: HoverTooltip, group: ButtonGroup,
		frame: String = "slot_inset", unit_id: String = "") -> Button:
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
		cell.tooltip_text = loot.describe(item)
		cell.set_meta(TIP_META, tip(loot, item))
		put_detail(cell, loot, [item])
		CombatEnhanceBadge.put(cell, item)
	for state: String in ["normal", "disabled"]:
		cell.add_theme_stylebox_override(state, UiFrames.box(frame))
	cell.add_theme_stylebox_override("hover", UiFrames.box("slot_gold_hover" if frame == "slot_gold" else "slot_hover"))
	for state: String in ["pressed", "hover_pressed"]:
		cell.add_theme_stylebox_override(state, UiFrames.box("slot_selected"))
	cell.add_theme_stylebox_override("focus", UiFrames.box("focus"))
	return cell


## 아직 끼지 않은 장비 칸의 설명에 party의 누가 쓰고 지금 장비보다 나은지를 더한다. goods는 ItemComparison.effect_block()과 같다. 장비가 아니면 아무것도 달라지지 않는다.
static func compare_with(cell: Button, loot: CombatLoot, item: Dictionary, party: Array[CombatUnit], goods: bool = true) -> void:
	cell.set_meta(TIP_META, tip(loot, item, party, goods))


## 두 아이템을 함께 주는 칸은 아이템마다 이름·수치표·효과를 차례로 설명한다.
static func compare_pair(cell: Button, loot: CombatLoot, items: Array, party: Array[CombatUnit]) -> void:
	cell.set_meta(TIP_META, tip(loot, items[0], party) + "\n" + tip(loot, items[1], party))
	put_detail(cell, loot, items)


## 아이템 칸인지. 정비와 거점은 가리킨 아이템의 설명을 아래 칸에 보인다.
static func is_item(target: Control) -> bool:
	return target.has_meta(TIP_META)


## 효과의 조건과 예외를 F로 펼치게 한다.
static func put_detail(cell: Control, loot: CombatLoot, items: Array) -> void:
	var details: PackedStringArray = []
	for item: Dictionary in items:
		var detail: String = loot.effect_detail_of(item)
		if not detail.is_empty():
			# 둘을 함께 설명할 때는 누구의 조건인지 이름을 붙인다.
			if items.size() > 1:
				detail = "%s: %s" % [loot.name_of(item), detail.replace("\n", " · ")]
			details.append(HoverTooltip.paint(detail, UiType.DIM_COLOR))
	cell.set_meta(HoverTooltip.DETAIL_META, "\n".join(details))


## 아이템 하나의 설명(BBCode). party를 주면 쓰는 캐릭터마다 지금 장비와 견주고, 아직 못 끼면 착용 조건을 적는다.
static func tip(loot: CombatLoot, item: Dictionary, party: Array[CombatUnit] = [], goods: bool = true) -> String:
	var units: Array[CombatUnit] = ItemComparison.wearers(loot, item, party)
	var lines: PackedStringArray = [HoverTooltip.headed(loot.name_of(item))]
	var table: String = ItemComparison.table(loot, item, units)
	if not table.is_empty():
		lines.append(table)
	var reasons: PackedStringArray = []
	for unit: CombatUnit in units if not units.is_empty() else party.slice(0, 1):
		var reason: String = loot.equip_requirement_blocker(unit, item, goods)
		if not reason.is_empty() and reason not in reasons:
			reasons.append(reason)
			lines.append("[color=#%s]%s[/color]" % [UiType.BAD_COLOR.to_html(false), reason])
	var effect: String = loot.effect_description_of(item)
	if not effect.is_empty():
		lines.append(_effect(effect))
	return "\n".join(lines)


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
	return target.get_meta(TIP_META) if target.has_meta(TIP_META) else CombatActionRules.escape_bbcode(target.tooltip_text)


## 효과 글의 `4~10`은 장비가 더한 값이 아니라 가감 색(초록·빨강)을 칠하지 않는다.
static func _effect(text: String) -> String:
	return "[color=#%s]%s[/color]" % [HoverTooltip.BODY_COLOR.to_html(false),
		UiType.bold_numbers(CombatUnit.decorate_abilities(CombatActionRules.escape_bbcode(text)))]
