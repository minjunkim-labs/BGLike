class_name CombatEnhanceBadge
extends Control
## 재련한 장비의 칸 오른쪽 아래에 붙는 금색 반짝임(#1168). 강화하지 않은 장비에는 붙이지 않는다.
## 수를 적지 않는다. 두 수치의 강화를 더한 수는 명중이나 피해 어디에도 맞지 않아, 장비 이름의 `+7`처럼 강화 단계로 읽힌다.

## #은 외곽선, L은 빛이다.
const ROWS: Array[String] = ["....#....", "...#L#...", "...#L#...", ".##LLL##.", "#LLLLLLL#", ".##LLL##.", "...#L#...", "...#L#...", "....#...."]


## cell에 item의 배지를 붙인다. 강화가 없으면 아무것도 하지 않는다.
static func put(cell: Control, item: Dictionary) -> void:
	if not (item.get("enhance", {}) as Dictionary).is_empty():
		cell.add_child(CombatEnhanceBadge.new())


func _init() -> void:
	name = "Enhance"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ROWS[0].length(), ROWS.size())
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = -2.0
	offset_right = -2.0
	offset_top = -2.0
	offset_bottom = -2.0


func _draw() -> void:
	for y: int in range(ROWS.size()):
		for x: int in range(ROWS[y].length()):
			if ROWS[y][x] != ".":
				draw_rect(Rect2(x, y, 1.0, 1.0), CombatUnit.OUTLINE_COLOR if ROWS[y][x] == "#" else UiType.LIT_COLOR)
