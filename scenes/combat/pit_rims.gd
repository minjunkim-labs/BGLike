class_name CombatPitRims
extends Node2D
## 낭떠러지의 테두리. 가장자리 선에서 구멍 안쪽으로 짧은 빗금을 내려, 그늘이 아니라 떨어지는 곳임을 알린다.
## 높은 땅 뒤에 가린 낭떠러지는 평소에는 보이지 않는다. 뛰거나 미는 동작을 고른 동안에만 가린 둘레를 점선으로 비춘다.
## 표시만 하고 판정에는 쓰지 않는다. 빼려면 이 파일과 CombatMap의 pit_rims를 지운다.

const COLOR: Color = Color(Color("f2e9d8"), 0.85)
const HIDDEN_COLOR: Color = Color(Color("f2e9d8"), 0.8)
## 빗금 사이의 가로 도트 수와 빗금 길이(도트).
const TICK_STEP: int = 8
const TICK_LENGTH: int = 4
## 점선의 점 하나와 빈칸의 가로 도트 수.
const DASH: int = 4
## 낭떠러지가 중요한 동작. 이 동작을 고른 동안에만 가린 둘레를 비춘다.
const ACTIONS: Array[String] = ["jump", "shove", "steel_charge", "bow_bash"]
## 변마다 바깥 이웃. 그림 좌표의 왼쪽 위, 오른쪽 위, 오른쪽 아래, 왼쪽 아래 변 순서다.
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]

## 높은 땅에 가린 둘레의 점(맵 좌표).
var hidden_dots: PackedVector2Array = []
var _hidden: Node2D


static func hints_for(action: String) -> bool:
	return action in ACTIONS


func build(map: CombatMap, grid: CombatGrid) -> void:
	for child: Node in get_children():
		child.free()
	_hidden = Node2D.new()
	_hidden.name = "Hidden"
	_hidden.z_index = 1
	_hidden.visible = false
	add_child(_hidden)
	y_sort_enabled = true
	hidden_dots.clear()
	for pit: Vector2i in grid.pits:
		var pixels: Dictionary[Vector2i, bool] = {}
		for side: int in range(SIDES.size()):
			var beyond: Vector2i = pit + SIDES[side]
			if grid.pits.has(beyond):
				continue
			# 뒤쪽 이웃이 높으면 그 땅의 윗모서리에 긋는다. 앞쪽 이웃이 높으면 앞 칸이 저절로 덮는다.
			var lift: int = maxi(grid.height_at(beyond), 0) if side < 2 and grid.is_inside(beyond) else 0
			_add_side(side, lift * map.tile_set.tile_size.y, map.tile_set.tile_size * 2, pixels)
			if side >= 2 or lift == 0:
				_find_hidden(map, pit, side)
		_add_rim(map, pit, pixels)
	_hidden.draw.connect(func() -> void:
		for dot: Vector2 in hidden_dots:
			_hidden.draw_rect(Rect2(dot, Vector2(1.0, 0.5)), HIDDEN_COLOR))


func show_hidden(shown: bool) -> void:
	if _hidden != null:
		_hidden.visible = shown


## 한 변의 선과 빗금을 도트로 찍는다. 원점은 칸 윗면 가운데다.
static func _add_side(side: int, lift: int, size: Vector2i, pixels: Dictionary[Vector2i, bool]) -> void:
	for step: int in range(size.x / 2):
		var at: Vector2i = _edge_pixel(side, step, size) - Vector2i(0, lift)
		pixels[at] = true
		if step % TICK_STEP == TICK_STEP / 2:
			for depth: int in range(1, TICK_LENGTH + 1):
				# 뒤쪽 변은 아래로, 앞쪽 변은 위로 구멍 안을 가리킨다.
				pixels[at + Vector2i(0, depth if side < 2 else -depth)] = true


## 변 위의 step번째 도트. 2:1 마름모라 가로 두 도트마다 한 줄이 바뀐다.
static func _edge_pixel(side: int, step: int, size: Vector2i) -> Vector2i:
	var row: int = size.y / 2 - 1 - step / 2
	match side:
		0:
			return Vector2i(-1 - step, -1 - row)
		1:
			return Vector2i(step, -1 - row)
		2:
			return Vector2i(step, row)
	return Vector2i(-1 - step, row)


func _add_rim(map: CombatMap, pit: Vector2i, pixels: Dictionary[Vector2i, bool]) -> void:
	var marker: Node2D = Node2D.new()
	marker.name = "Rim"
	marker.position = map.map_to_local(pit)
	var center: Vector2 = map.map_to_surface(pit) - marker.position
	marker.draw.connect(func() -> void:
		for pixel: Vector2i in pixels:
			marker.draw_rect(Rect2(center + Vector2(pixel) * 0.5, Vector2.ONE * 0.5), COLOR))
	add_child(marker)


## 앞의 높은 땅이 덮은 변의 점을 모은다.
func _find_hidden(map: CombatMap, pit: Vector2i, side: int) -> void:
	var size: Vector2i = map.tile_set.tile_size * 2
	var center: Vector2 = map.map_to_surface(pit)
	for step: int in range(0, size.x / 2, 2):
		if step / DASH % 2 == 0 and map.is_behind_ground(pit, center + Vector2(_edge_pixel(side, step, size)) * 0.5):
			hidden_dots.append(center + Vector2(_edge_pixel(side, step, size)) * 0.5)
