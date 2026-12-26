class_name CombatThreatCounts
extends Node2D
## T로 켜는 위험한 칸. 지금 갈 수 있는 칸마다, 거기 서면 기본 공격으로 때릴 수 있는 적의 수를 붉은 면과 숫자로 보인다. 칸의 파란 테두리는 그대로 둔다.
## 적이 여럿이면 공격 범위를 합친 둘레가 맵을 거의 다 덮어 고를 칸을 가려 주지 못해서, 플레이어가 고를 칸에만 적는다.
## 때릴 적이 없는 칸은 파란 이동 칸 그대로 둔다. 표시만 하고 계산은 CombatActions.threat_cells다.

const FONT: Font = preload("res://scenes/ui/fonts/Galmuri9.ttf")
const FONT_SIZE: int = 10
const NUMBER_COLOR: Color = Color("ffb3ab")
## 적의 수마다 짙어지는 면. 마지막 값은 다섯 이상이다.
const FILL_ALPHAS: Array[float] = [0.0, 0.1, 0.18, 0.27, 0.36, 0.45]

## 칸마다 때릴 수 있는 적의 수. 0인 칸은 들어 있지 않다.
var counts: Dictionary[Vector2i, int] = {}


## covered는 유닛이나 아이템 그림이 가운데를 덮는 칸이다. 숫자를 그림 위, 칸의 아래쪽에 적는다.
## 행동 유닛이 선 칸(standing)은 금색 발밑 칸이 보이게 붉은 면을 깔지 않는다.
func show_counts(map: CombatMap, shown: Dictionary[Vector2i, int], standing: Vector2i, covered: Array[Vector2i]) -> void:
	counts = shown
	y_sort_enabled = true
	for child: Node in get_children():
		child.free()
	var half: Vector2 = Vector2(map.tile_set.tile_size) / 2.0
	for cell: Vector2i in counts:
		var marker: Node2D = Node2D.new()
		marker.position = map.map_to_local(cell)
		var center: Vector2 = map.map_to_surface(cell) - marker.position
		if cell != standing:
			marker.draw.connect(_draw_fill.bind(marker, center, half, counts[cell]))
		var number: Node2D = Node2D.new()
		number.name = "Number"
		number.z_index = 1 if cell in covered else 0
		number.draw.connect(_draw_number.bind(number, center + Vector2(0, half.y if cell in covered else 0.0), counts[cell]))
		marker.add_child(number)
		add_child(marker)


static func _draw_fill(marker: Node2D, center: Vector2, half: Vector2, count: int) -> void:
	marker.draw_colored_polygon([center + Vector2(0, -half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y), center + Vector2(-half.x, 0)],
		Color(CombatUnit.ENEMY_COLOR, FILL_ALPHAS[mini(count, FILL_ALPHAS.size() - 1)]))


static func _draw_number(marker: Node2D, center: Vector2, count: int) -> void:
	var text: String = str(count)
	var size: Vector2 = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var at: Vector2 = (center + Vector2(-size.x / 2.0, FONT.get_ascent(FONT_SIZE) - size.y / 2.0)).round()
	marker.draw_string_outline(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 3, CombatUnit.OUTLINE_COLOR)
	marker.draw_string(FONT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, NUMBER_COLOR)
