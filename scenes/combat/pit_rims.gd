class_name CombatPitRims
extends Node2D
## 낭떠러지 그림. 깨진 바위 턱, 빛을 받는 윗모서리, 아래로 갈수록 어두워지는 벽을 칸마다 도트로 찍어 떨어지는 곳임을 알린다.
## 뒤쪽 이웃이 물이면 물이 벽을 타고 떨어진다. 맵의 도트 좌표로 찍으므로 이어진 구멍은 벽과 턱이 끊기지 않는다.
## 높은 땅 뒤에 가린 낭떠러지는 평소에는 보이지 않는다. 뛰거나 미는 동작을 고른 동안에만 가린 둘레를 점선으로 비춘다.
## 표시만 하고 판정에는 쓰지 않는다. 빼려면 이 파일과 CombatMap의 pit_rims를 지운다.

const HIDDEN_COLOR: Color = Color(Color("f2e9d8"), 0.8)
## 점선의 점 하나와 빈칸의 가로 도트 수.
const DASH: int = 4
## 칸 윗면의 도트 수와, 벽이 바깥 색으로 사라지는 깊이(도트).
const TILE: Vector2i = Vector2i(64, 32)
const DEPTH: int = 15
## 바위 턱 하나의 폭과, 턱이 구멍 안으로 나온 도트 수의 최소와 최대.
const LEDGE_WIDTH: float = 6.0
const LEDGE_MIN: int = 1
const LEDGE_MAX: int = 4
## 막마다 한 줄씩 빛을 받는 모서리부터 바닥까지의 바위 색, 마지막 줄은 물의 거품·밝은 줄기·어두운 줄기다. draw_cliff_colors.py가 만든다.
const COLORS: Texture2D = preload("res://scenes/combat/art/terrain/cliff_colors.png")
const ROCK_SHADES: int = 6
const WATER_ROW: int = 3
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
## 떨어지는 물의 그림 수와 초당 그림 수(물 칸의 잔물결과 같다). 물줄기 무늬는 FALL_PERIOD 도트마다 되풀이된다.
const FALL_FRAMES: int = 4
const FALL_SPEED: float = 5.0
const FALL_PERIOD: int = 12
## 낭떠러지가 중요한 동작. 이 동작을 고른 동안에만 가린 둘레를 비춘다.
const ACTIONS: Array[String] = ["jump", "shove", "steel_charge", "bow_bash"]
## 변마다 바깥 이웃. 그림 좌표의 왼쪽 위, 오른쪽 위, 오른쪽 아래, 왼쪽 아래 변 순서다.
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]

## 높은 땅에 가린 둘레의 점(맵 좌표).
var hidden_dots: PackedVector2Array = []
var _hidden: Node2D
## 칠하는 동안 읽는 그림. get_image()는 텍스처를 통째로 복사하므로 build()에서 한 번만 읽는다.
var _colors: Image
var _floors: Image
var _bricks: Image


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
	if grid.pits.is_empty():
		return
	_colors = COLORS.get_image()
	_floors = (load(CombatMap.act_art_path("terrain/floor_tiles.png", map.art_act)) as Texture2D).get_image()
	_bricks = (load(CombatMap.act_art_path("terrain/wall.png", map.art_act)) as Texture2D).get_image()
	for pit: Vector2i in grid.pits:
		for side: int in range(SIDES.size()):
			var beyond: Vector2i = pit + SIDES[side]
			if not grid.pits.has(beyond) and (side >= 2 or not grid.is_inside(beyond) or grid.height_at(beyond) <= 0):
				_find_hidden(map, pit, side)
		_add_pit(map, grid, pit)
	_hidden.draw.connect(func() -> void:
		for dot: Vector2 in hidden_dots:
			_hidden.draw_rect(Rect2(dot, Vector2(1.0, 0.5)), HIDDEN_COLOR))


func show_hidden(shown: bool) -> void:
	if _hidden != null:
		_hidden.visible = shown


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


func _add_pit(map: CombatMap, grid: CombatGrid, pit: Vector2i) -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	frames.set_animation_speed(&"default", FALL_SPEED)
	var falls: bool = [Vector2i.LEFT, Vector2i.UP].any(func(side: Vector2i) -> bool: return grid.water_cells.has(pit + side))
	for frame: int in range(FALL_FRAMES if falls else 1):
		frames.add_frame(&"default", ImageTexture.create_from_image(_paint(map, grid, pit, frame * FALL_PERIOD / FALL_FRAMES)))
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.name = "Rim"
	sprite.position = map.map_to_local(pit)
	sprite.scale = Vector2.ONE * 0.5
	sprite.sprite_frames = frames
	sprite.material = PIXEL_ART
	add_child(sprite)
	if falls:
		sprite.play()


## 구멍 한 칸의 그림. 세로줄마다 뒤쪽 땅부터 내려오며, 마지막 땅에서 몇 도트 떨어졌는지로 벽의 색을 정한다.
func _paint(map: CombatMap, grid: CombatGrid, pit: Vector2i, flow: int) -> Image:
	var image: Image = Image.create(TILE.x, TILE.y, false, Image.FORMAT_RGBA8)
	var corner: Vector2i = _corner(pit)
	for x: int in range(TILE.x):
		var fall: int = -1
		var ground: Vector2i = pit
		var lit: bool = x >= TILE.x / 2
		for y: int in range(-DEPTH - LEDGE_MAX, TILE.y):
			var at: Vector2i = corner + Vector2i(x, y)
			var spot: Vector2 = Vector2((at.x + 0.5) / TILE.x + (at.y + 0.5) / TILE.y, (at.y + 0.5) / TILE.y - (at.x + 0.5) / TILE.x)
			var cell: Vector2i = Vector2i(spot.round())
			var side: int = -1
			if grid.pits.has(cell):
				side = _ledge_side(grid, cell, spot)
				if side < 0:
					fall += 1
					# 뒤쪽 꼭짓점에서 내려온 줄은 대각선 칸이 아니라 벽을 이루는 옆 칸을 따른다.
					var behind: Vector2i = cell + (Vector2i.LEFT if x < TILE.x / 2 else Vector2i.UP)
					if fall == 0 and ground == cell - Vector2i.ONE and not grid.pits.has(behind):
						ground = behind
						lit = x >= TILE.x / 2
					if cell == pit:
						image.set_pixel(x, y, _wall_color(map, grid, ground, lit, at.x, fall, flow))
					continue
				ground = cell + SIDES[side]
				lit = side == 1
			else:
				ground = cell
				# 땅 칸의 왼쪽 절반에서 내려오면 왼쪽 아래를 보는 벽을 만난다.
				lit = spot.y - cell.y > spot.x - cell.x
			if cell == pit:
				var front: bool = fall >= 0 and side >= 2
				var color: Color = _ground_color(map, grid, ground, at, side)
				if front:
					color = _colors.get_pixel(0, WATER_ROW) if grid.water_cells.has(ground) else _rock(map, 0 if _noise(floori(at.x / LEDGE_WIDTH), 5) > 0.3 else 1)
				image.set_pixel(x, y, color)
			fall = -1
	return image


## 칸 윗면을 담는 64×32 그림의 왼쪽 위 도트. 칸 (0, 0)의 가운데가 원점이다.
static func _corner(cell: Vector2i) -> Vector2i:
	return Vector2i((cell.x - cell.y) * TILE.x / 2 - TILE.x / 2, (cell.x + cell.y) * TILE.y / 2 - TILE.y / 2)


## 점이 구멍 안으로 나온 바위 턱 위이면 그 변의 번호, 아니면 -1. 뒤쪽 땅이 높으면 그 벽이 그대로 이어져 턱이 없다.
static func _ledge_side(grid: CombatGrid, cell: Vector2i, spot: Vector2) -> int:
	for side: int in range(SIDES.size()):
		var beyond: Vector2i = cell + SIDES[side]
		if grid.pits.has(beyond) or (side < 2 and _is_high(grid, beyond)):
			continue
		var inward: Vector2 = Vector2(0.5, 0.5) + (spot - Vector2(cell)) * (1.0 if side < 2 else -1.0)
		var across: bool = side % 2 == 0
		var gap: float = (inward.x if across else inward.y) * TILE.y
		if gap >= LEDGE_MAX:
			continue
		# 변을 따라 맵 전체에서 잰 자리로 턱의 크기를 정해 이웃한 구멍과 이어진다.
		var along: float = (spot.y if across else spot.x) * TILE.y
		var line: int = (cell.x if across else cell.y) * SIDES.size() + side
		if gap < LEDGE_MIN + floori(_noise(floori(along / LEDGE_WIDTH), line) * (LEDGE_MAX - LEDGE_MIN)):
			return side
	return -1


static func _is_high(grid: CombatGrid, cell: Vector2i) -> bool:
	return grid.is_inside(cell) and not grid.pits.has(cell) and grid.height_at(cell) > 0


## 턱 위의 땅 색. 이웃 칸 바닥 그림에서 가장 가까운 줄을 읽어 땅이 그대로 이어진다.
func _ground_color(map: CombatMap, grid: CombatGrid, ground: Vector2i, at: Vector2i, side: int) -> Color:
	var column: int = map.get_cell_atlas_coords(ground).x if grid.is_inside(ground) else CombatMap.GRASS_COLUMN
	var inside: Vector2i = at - _corner(ground)
	for step: int in range(TILE.y):
		var from: Vector2i = Vector2i(inside.x, inside.y + (-step if side < 2 else step))
		if Rect2i(Vector2i.ZERO, TILE).has_point(from):
			var color: Color = _floors.get_pixel(column * TILE.x + from.x, from.y)
			if color.a > 0.0:
				return color
	return _floors.get_pixel(column * TILE.x + TILE.x / 2, TILE.y / 2)


## 뒤쪽 땅의 끝에서 fall 도트 아래의 벽. lit은 빛을 받는 왼쪽 아래를 보는 벽이다.
func _wall_color(map: CombatMap, grid: CombatGrid, ground: Vector2i, lit: bool, x: int, fall: int, flow: int) -> Color:
	var deep: float = float(fall) / DEPTH
	if deep >= 1.0:
		return CombatMap.OUTER_COLOR
	if grid.water_cells.has(ground):
		var streak: int = posmod(fall - flow + int(_noise(x, 7) * FALL_PERIOD), FALL_PERIOD)
		return _colors.get_pixel(0 if fall == 0 else 1 if streak < 4 else 2, WATER_ROW).lerp(CombatMap.OUTER_COLOR, deep)
	if _is_high(grid, ground):
		# CombatMap._side_art와 같은 자리와 밝기로 읽어 위쪽 벽과 이어진다.
		var depth: int = grid.height_at(ground) * TILE.y / 2 + fall
		var brick: Color = _bricks.get_pixel(x - _corner(ground).x, depth % _bricks.get_height())
		return brick.darkened((CombatMap.SIDE_SHADE_LEFT if lit else CombatMap.SIDE_SHADE_RIGHT) + minf(depth * 0.003, 0.12)).lerp(CombatMap.OUTER_COLOR, deep)
	if fall == 0:
		return _rock(map, 0)
	# 세로로 갈라진 바위 면마다 밝기가 다르고, 면 사이의 금은 한 단계 어둡다.
	var facet: int = floori(x / 5.0)
	var rough: float = _noise(facet, floori((fall + 4.0 * _noise(facet, 11)) / 6.0))
	var shade: int = 1 + floori(deep * 5.0 + (0.0 if lit else 0.7) + (rough - 0.4) * 1.4 + (0.8 if posmod(x, 5) == 0 else 0.0))
	return _rock(map, clampi(shade, 1, ROCK_SHADES - 1))


func _rock(map: CombatMap, shade: int) -> Color:
	return _colors.get_pixel(shade, clampi(map.art_act, 1, WATER_ROW) - 1)


static func _noise(a: int, b: int) -> float:
	var n: int = (a * 73856093) ^ (b * 19349663)
	n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65536.0


## 앞의 높은 땅이 덮은 변의 점을 모은다.
func _find_hidden(map: CombatMap, pit: Vector2i, side: int) -> void:
	var size: Vector2i = map.tile_set.tile_size * 2
	var center: Vector2 = map.map_to_surface(pit)
	for step: int in range(0, size.x / 2, 2):
		if step / DASH % 2 == 0 and map.is_behind_ground(pit, center + Vector2(_edge_pixel(side, step, size)) * 0.5):
			hidden_dots.append(center + Vector2(_edge_pixel(side, step, size)) * 0.5)
