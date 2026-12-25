class_name CombatEnhanceBadge
extends Label
## 아이템 칸 오른쪽 아래의 강화 합계 `+n`(#1168). 강화하지 않은 장비에는 붙이지 않는다.

const DIGITS: Font = preload("res://scenes/ui/art/frames/slot_digits.png")


## cell에 item의 배지를 붙인다. 강화가 없으면 아무것도 하지 않는다.
static func put(cell: Control, item: Dictionary) -> void:
	var points: int = 0
	for stat: String in item.get("enhance", {}):
		points += CombatLoot.enhancement(item, stat)
	if points > 0:
		cell.add_child(CombatEnhanceBadge.new(points))


func _init(points: int) -> void:
	name = "Enhance"
	text = "+%d" % points
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_override("font", DIGITS)
	add_theme_font_size_override("font_size", 12)
	add_theme_color_override("font_color", UiType.LIT_COLOR)
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -3.0
	offset_right = -3.0
	offset_top = -2.0
	offset_bottom = -2.0
