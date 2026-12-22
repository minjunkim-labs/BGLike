class_name CombatGroundArt
extends RefCounted
## 마법사 바닥 그림(개미지옥 구덩이, 갈라진 대지의 구멍)을 칸에 맞춰 만든다(pixel-art.md 「마법사 바닥」). 규칙·입력·저장에는 쓰지 않는다.
## 좌표는 바닥 원본과 같은 텍셀(칸 64×32, 높이 한 단 16)이다.

const TILE: Vector2i = Vector2i(64, 32)
const STEP: int = 16
## 9칸을 이어 붙인 구덩이. 열 = 3×3 안의 행 × 3 + 열이다. draw_mage_grounds.py가 만든다.
const ANTLION_PIT: Texture2D = preload("res://scenes/combat/art/terrain/antlion_pit.png")
## 구멍 안벽의 깊이. 이보다 깊으면 심연 색이다. fissure_wall.png는 위 절반이 밝은 오른쪽 벽, 아래 절반이 왼쪽 벽이다.
const WALL_DEPTH: int = 24
const ABYSS: Color = Color("0d0f14")
const CRACK: Color = Color("090b0e")
## 가장자리의 금빛. 마법사 지팡이와 스킬 아이콘의 색이라 원래 낭떠러지와 구분된다.
const GLOW_HOT: Color = Color("ffe59a")
const GLOW: Color = Color("e5a952")

static var _walls: Dictionary[int, Image] = {}


## 한 시전자의 개미지옥 칸들이 어느 3×3에서 왔는지 가운데 칸을 되짚는다. 저장에는 칸만 있어, 있어야 하는데 빠진 칸이 가장 적은 자리를 고른다.
## 같으면 장판이 깔린 칸이 먼저다. 벽이나 상자가 선 칸은 가운데로 고를 일이 드물다.
static func antlion_center(cells: Array[Vector2i], grid: CombatGrid) -> Vector2i:
	var low: Vector2i = cells[0]
	var high: Vector2i = cells[0]
	for cell: Vector2i in cells:
		low = low.min(cell)
		high = high.max(cell)
	var best: Vector2i = low + Vector2i.ONE
	var fewest: int = 20
	for y: int in range(high.y - 1, low.y + 2):
		for x: int in range(high.x - 1, low.x + 2):
			var center: Vector2i = Vector2i(x, y)
			if not grid.is_floor(center):
				continue
			# 빠진 칸 하나가 2점, 장판이 없는 가운데가 1점이다.
			var missing: int = 0 if center in cells else 1
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var cell: Vector2i = center + Vector2i(dx, dy)
					if (cell not in cells and grid.is_floor(cell) and not grid.is_blocked(cell)
							and absi(grid.height_at(cell) - grid.height_at(center)) <= 1):
						missing += 2
			if missing < fewest:
				fewest = missing
				best = center
	return best


static func antlion_region(cell: Vector2i, center: Vector2i) -> Rect2:
	var part: Vector2i = cell - center + Vector2i.ONE
	return Rect2(Vector2((part.y * 3 + part.x) * TILE.x, 0), TILE)


## 칸 하나의 구멍 그림. 왼쪽 위가 칸 윗면 마름모를 감싼 사각형의 왼쪽 위와 같다. 윗면 가장자리는 투명하게 두어 원래 바닥이 부서진 테두리로 남는다.
## 앞면이 보이는 칸은 앞면을 그대로 두고 금만 긋는다. 그래서 어느 높이에서나 윗면에 뚫린 구멍으로 보인다.
static func fissure_image(cell: Vector2i, cells: Array[Vector2i], grid: CombatGrid, act: int) -> Image:
	var image: Image = Image.create(TILE.x, TILE.y + maxi(grid.height_at(cell), 0) * STEP + STEP, false, Image.FORMAT_RGBA8)
	var wall: Image = _wall(act)
	for x: int in range(TILE.x):
		var right: bool = x >= TILE.x / 2
		var front: Vector2i = _front(cell, right)
		var joined: bool = front in cells
		var top: int = _back_edge(x)
		var bottom: int = _front_edge(x)
		var rim: int = 0 if joined else _rim(cell, x, cells, 2)
		# 앞 칸도 갈라졌으면 그 칸이 덮는 데까지 안벽을 잇는다. 앞 칸이 낮으면 그만큼 더 내려온다.
		var end: int = bottom + maxi(grid.height_at(cell) - grid.height_at(front), 0) * STEP if joined else bottom - rim
		var column: Vector3i = _wall_column(cell, x, cells, grid)
		for y: int in range(top, mini(end, image.get_height())):
			var depth: int = y - top + column.x
			if depth >= 0:
				image.set_pixel(x, y, _hole_color(cell, x, depth, column, wall))
			elif depth == -1:
				image.set_pixel(x, y, Color(Color.WHITE, 0.3))
			else:
				image.set_pixel(x, y, Color(GLOW, 0.12))
		if joined:
			continue
		for y: int in range(bottom - rim, bottom):
			var edge: bool = y == bottom - rim
			image.set_pixel(x, y, Color(GLOW, 0.7) if edge and _noise(cell, x / 5, 5) > 0.4
				else Color(Color.WHITE, 0.22) if edge else Color(GLOW, 0.1))
		if grid.height_at(cell) >= 0 and (not grid.is_floor(front) or grid.height_at(front) < grid.height_at(cell)):
			_crack_front(image, cell, x, bottom)
	return image


## 앞면 반쪽마다 금 하나가 구멍에서 내려와 옆으로 조금씩 꺾이며 사라진다.
static func _crack_front(image: Image, cell: Vector2i, x: int, bottom: int) -> void:
	var half: int = 1 if x >= TILE.x / 2 else 0
	var center: int = 20 + half * STEP + int(_noise(cell, half, 20) * 9)
	for down: int in range(mini(13, image.get_height() - TILE.y - 2)):
		if down > 0 and down % 3 == 0:
			center += 1 if _noise(cell, down + half * 60, 21) > 0.5 else -1
		if x == center or (x == center + 1 and down < 5):
			image.set_pixel(x, bottom + down, CRACK)
		elif x == center - 1 and down < 6:
			image.set_pixel(x, bottom + down, Color(GLOW, 0.55))


static func _hole_color(cell: Vector2i, x: int, depth: int, column: Vector3i, wall: Image) -> Color:
	if depth >= WALL_DEPTH:
		return ABYSS
	var screen: int = posmod(x + (cell.x - cell.y) * TILE.x / 2, wall.get_width())
	var color: Color = wall.get_pixel(screen, depth + column.y * WALL_DEPTH)
	if column.z == TILE.x / 2 - 1 or column.z == TILE.x / 2:
		color = color.lerp(ABYSS, 0.45)
	if depth == 0:
		return GLOW_HOT if _noise(cell, x / 4, 4) > 0.62 else GLOW
	if depth == 1:
		return color.lerp(GLOW, 0.55)
	return color.lerp(GLOW, 0.36 - depth * 0.05) if depth < 6 else color


## 화면 세로줄 x에서 이 칸 윗변의 벽 깊이(부서진 테두리면 음수), 벽의 방향(0 오른쪽, 1 왼쪽), 벽이 시작한 칸 안의 x.
## 뒤 칸도 갈라졌으면 그 칸의 벽이 이어진다.
static func _wall_column(cell: Vector2i, x: int, cells: Array[Vector2i], grid: CombatGrid) -> Vector3i:
	var right: bool = x >= TILE.x / 2
	var back: Vector2i = _back(cell, right)
	if back not in cells:
		return Vector3i(-_rim(cell, x, cells, 1), 0 if right else 1, x)
	var from: int = x + (-TILE.x / 2 if right else TILE.x / 2)
	var column: Vector3i = _wall_column(back, from, cells, grid)
	column.x = maxi(column.x + _front_edge(from) - _back_edge(from)
		+ (grid.height_at(back) - grid.height_at(cell)) * STEP, 0)
	return column


## 부서진 테두리의 두께. 갈라진 줄이 끝나는 옆 꼭짓점은 더 메워 뾰족하게 끝낸다. salt 1은 뒤, 2는 앞 테두리다.
static func _rim(cell: Vector2i, x: int, cells: Array[Vector2i], salt: int) -> int:
	var right: bool = x >= TILE.x / 2
	var rim: int = 2 + int(_noise(cell, x / 3, salt) * (3.99 if salt == 1 else 1.99))
	var side: int = TILE.x - 1 - x if right else x
	if side < 14 and _back(cell, right) not in cells and _front(cell, right) not in cells:
		rim += (14 - side) / (4 if salt == 1 else 5)
	return rim


static func _back_edge(x: int) -> int:
	return absi(x * 2 + 1 - TILE.x) / 4


static func _front_edge(x: int) -> int:
	return TILE.y - _back_edge(x)


static func _back(cell: Vector2i, right: bool) -> Vector2i:
	return cell + (Vector2i.UP if right else Vector2i.LEFT)


static func _front(cell: Vector2i, right: bool) -> Vector2i:
	return cell + (Vector2i.RIGHT if right else Vector2i.DOWN)


static func _wall(act: int) -> Image:
	if not _walls.has(act):
		_walls[act] = (load(CombatMap.act_art_path("terrain/fissure_wall.png", act)) as Texture2D).get_image()
	return _walls[act]


## 칸·자리마다 같은 0..1 값. 갱신해도 그림이 바뀌지 않는다.
static func _noise(cell: Vector2i, at: int, salt: int) -> float:
	var n: int = (cell.x * 73856093) ^ (cell.y * 19349663) ^ (at * 83492791) ^ (salt * 2654435761)
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 1023) / 1023.0
