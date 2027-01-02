class_name CombatThreatCounts
extends Node2D
## 적이 때릴 수 있는 칸. 지금 갈 수 있는 칸 가운데, 거기 서면 기본 공격에 맞는 칸을 붉게 칠한다. 때릴 수 있는 적이 많을수록 짙다.
## 적의 공격 범위를 모두 칠하면 맵을 거의 다 덮어 고를 칸을 가려 주지 못해서, 플레이어가 고를 칸에만 보인다.
## 때릴 적이 없는 칸은 파란 이동 칸 그대로다. 표시만 하고 계산은 CombatActions.threat_cells다.

const FILL_COLOR: Color = Color("df6256")
## 짙기의 양 끝. 세 명까지는 수대로 짙어지고, 더 많으면 가장 위험한 칸을 끝에 맞춰 덜 위험한 칸과 가른다.
const FILL_ALPHA_MIN: float = 0.2
const FILL_ALPHA_MAX: float = 0.66
const FULL_COUNT: int = 3
## 칸을 조금 작게 칠해, 파란 이동 칸이 없는 전투 시작 전에도 칸이 하나씩 갈라져 보이게 한다.
const FILL_SCALE: float = 0.93
## 행동 유닛이 선 칸은 금색 발밑 칸이 보이게 칠하지 않고 안쪽에 마름모만 두른다(칸에 견준 비율).
const STANDING_SCALE: float = 0.72

## 칸마다 때릴 수 있는 적의 수. 0인 칸은 들어 있지 않다.
var counts: Dictionary[Vector2i, int] = {}


func show_counts(map: CombatMap, shown: Dictionary[Vector2i, int], standing: Vector2i) -> void:
	counts = shown
	y_sort_enabled = true
	for child: Node in get_children():
		child.free()
	var half: Vector2 = Vector2(map.tile_set.tile_size) / 2.0
	for cell: Vector2i in counts:
		var marker: Node2D = Node2D.new()
		marker.position = map.map_to_local(cell)
		marker.draw.connect(_draw_cell.bind(marker, map.map_to_surface(cell) - marker.position, half, fill_alpha(cell), cell == standing))
		add_child(marker)


## 칸의 짙기.
func fill_alpha(cell: Vector2i) -> float:
	var full: int = maxi(FULL_COUNT, counts.values().max())
	return lerpf(FILL_ALPHA_MIN, FILL_ALPHA_MAX, counts[cell] / float(full))


static func _draw_cell(marker: Node2D, center: Vector2, half: Vector2, alpha: float, standing: bool) -> void:
	if not standing:
		marker.draw_colored_polygon(_diamond(center, half * FILL_SCALE), Color(FILL_COLOR, alpha))
		return
	var mark: PackedVector2Array = _diamond(center, half * STANDING_SCALE)
	mark.append(mark[0])
	marker.draw_polyline(mark, FILL_COLOR, 1.0)


static func _diamond(center: Vector2, half: Vector2) -> PackedVector2Array:
	return [center + Vector2(0, -half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y), center + Vector2(-half.x, 0)]
