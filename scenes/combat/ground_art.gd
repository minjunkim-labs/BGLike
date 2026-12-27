class_name CombatGroundArt
extends RefCounted
## 바닥 그림(불·독안개·기름, 개미지옥 구덩이, 갈라진 대지의 구멍)을 칸에 맞춰 만든다(pixel-art.md 「마법사 바닥」·「장판 바닥」). 규칙·입력·저장에는 쓰지 않는다.
## 좌표는 바닥 원본과 같은 텍셀(칸 64×32, 높이 한 단 16)이다.

const TILE: Vector2i = Vector2i(64, 32)
const STEP: int = 16
## 9칸을 이어 붙인 구덩이. 열 = 3×3 안의 행 × 3 + 열이다. draw_mage_grounds.py가 만든다.
const ANTLION_PIT: Texture2D = preload("res://scenes/combat/art/terrain/antlion_pit.png")
## 불·독안개·기름. 줄은 HAZARD_ROWS다. 불의 열은 같은 그림의 다른 모습 셋이고, 독안개와 기름의 열은 이웃과 이어진 모양(LINKED)이다.
## draw_hazard_grounds.py가 만든다.
const HAZARDS: Texture2D = preload("res://scenes/combat/art/terrain/hazard_grounds.png")
const HAZARD_ROWS: Dictionary[String, int] = {"burn": 0, "fog": 1, "oil": 2}
const HAZARD_LOOKS: int = 3
## 다른 장판 위에 겹친 독안개. 성긴 구름이라 아래의 불·기름·개미지옥이 비친다.
const THIN_FOG_ROW: int = 3
## 이웃 여덟 칸. 순서가 이어짐 비트의 번호다. 0~3은 변을 맞댄 칸이고 4~7은 그 사이의 모서리 칸이다.
const NEIGHBORS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT,
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
## 구멍 안벽의 깊이. 이보다 깊으면 심연 색이다. fissure_wall.png는 위 절반이 밝은 오른쪽 벽, 아래 절반이 왼쪽 벽이다.
const WALL_DEPTH: int = 24
const ABYSS: Color = Color("0d0f14")
const CRACK: Color = Color("090b0e")
## 가장자리의 금빛. 마법사 지팡이와 스킬 아이콘의 색이라 원래 낭떠러지와 구분된다.
const GLOW_HOT: Color = Color("ffe59a")
const GLOW: Color = Color("e5a952")

## 열리고 닫힐 때의 단계별 벌어진 정도. 프레임 수와 빠르기는 효과 `fissure_open`·`fissure_close`와 같다.
const OPENING: Array[float] = [0.14, 0.3, 0.5, 0.68, 0.82, 0.92, 0.98, 1.0]
const CLOSING: Array[float] = [0.92, 0.76, 0.56, 0.36, 0.2, 0.12, 0.06, 0.03]
## 가운데에서 끝으로 번지는 몫. 나머지는 균열에서 옆으로 벌어지는 몫이다.
const SPREAD: float = 0.2
const SHIFT: Shader = preload("res://scenes/combat/art/fissure_shift.gdshader")

static var _walls: Dictionary[int, Image] = {}
## 독안개와 기름 그림의 열 순서. draw_hazard_grounds.py의 LINKED와 같다.
static var LINKED: Array[int] = Array(range(256).filter(func(links: int) -> bool: return _seen_links(links) == links), TYPE_INT, "", null)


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


## 불은 이웃한 칸이 같은 모습으로 반복되지 않게 칸 자리로 모습을 고른다. 독안개와 기름은 이웃과 이어진 모양을 고른다.
static func hazard_region(kind: String, cell: Vector2i, links: int = 0, thin: bool = false) -> Rect2:
	var column: int = posmod(cell.x + cell.y * 2, HAZARD_LOOKS) if kind == "burn" else LINKED.find(links)
	var row: int = THIN_FOG_ROW if thin else HAZARD_ROWS[kind]
	return Rect2(Vector2(column * TILE.x, row * TILE.y), TILE)


## 이웃 칸을 받아 한 덩이로 이어지는지 답하는 joined로 이어짐 비트를 만든다.
static func ground_links(cell: Vector2i, joined: Callable) -> int:
	var links: int = 0
	for index: int in range(NEIGHBORS.size()):
		if joined.call(cell + NEIGHBORS[index]):
			links |= 1 << index
	return _seen_links(links)


## 모서리 칸은 양옆 두 변이 모두 이어질 때만 모양을 바꾸므로, 아니면 그 비트를 지운다.
static func _seen_links(links: int) -> int:
	for corner: int in range(4):
		var sides: int = 1 << corner | 1 << (corner + 1) % 4
		if links & sides != sides:
			links &= ~(1 << corner + 4)
	return links


static func fissure_size(cell: Vector2i, grid: CombatGrid) -> Vector2i:
	return Vector2i(TILE.x, TILE.y + maxi(grid.height_at(cell), 0) * STEP + STEP)


## 칸 하나의 구멍 그림. 왼쪽 위가 칸 윗면 마름모를 감싼 사각형의 왼쪽 위와 같다. 윗면 가장자리는 투명하게 두어 원래 바닥이 부서진 테두리로 남는다.
## 앞면이 보이는 칸은 앞면을 그대로 두고 금만 긋는다. 그래서 어느 높이에서나 윗면에 뚫린 구멍으로 보인다.
static func fissure_image(cell: Vector2i, cells: Array[Vector2i], grid: CombatGrid, act: int) -> Image:
	var size: Vector2i = fissure_size(cell, grid)
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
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


## 갈라진 줄의 방향. 한 칸뿐이면 오른쪽 아래로 본다.
static func fissure_axis(cells: Array[Vector2i]) -> Vector2i:
	return Vector2i.DOWN if cells.any(func(cell: Vector2i) -> bool: return cell.y != cells[0].y) else Vector2i.RIGHT


## 구멍 그림과 크기가 같은, 텍셀이 열리는 차례(r)와 윗면 마름모(g). 이어진 칸들은 가운데에서 갈라지는 틈 하나로 이어진다.
static func fissure_order(cell: Vector2i, cells: Array[Vector2i], grid: CombatGrid) -> Image:
	var size: Vector2i = fissure_size(cell, grid)
	var axis: Vector2i = fissure_axis(cells)
	var before: int = 0
	while cell - axis * (before + 1) in cells:
		before += 1
	var count: int = before + 1
	while cell + axis * (count - before) in cells:
		count += 1
	var middle: float = (count - 1) / 2.0 - before
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(size.x * size.y * 2)
	for x: int in range(size.x):
		var top: int = _back_edge(x)
		var bottom: int = _front_edge(x)
		var turn: int = 0
		# 끝 칸의 부서진 테두리는 마름모 위로도 조금 나오므로 맨 윗줄부터 정한다.
		for y: int in range(size.y):
			# 앞면의 금과 낮은 앞 칸으로 내려온 안벽은 그 위의 앞 가장자리와 함께 열린다.
			if y < bottom:
				var right: float = (x + 0.5) / TILE.x + (y + 0.5) / TILE.y - 1.0
				var down: float = (y + 0.5) / TILE.y - (x + 0.5) / TILE.x
				var along: float = right if axis == Vector2i.RIGHT else down
				var across: float = down if axis == Vector2i.RIGHT else right
				var end: float = absf(along - middle) / (count / 2.0)
				var side: float = absf(across + _seam(cell, axis, along)) / 0.6
				turn = int(clampf(end * SPREAD + side * (1.0 - SPREAD), 0.0, 1.0) * 255.0)
			var at: int = (y * size.x + x) * 2
			bytes[at] = turn
			bytes[at + 1] = 255 if y >= top and y < bottom else 0
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RG8, bytes)


## 구멍 그림에 씌우면 progress만큼 벌어진 모습이 되는 재질.
static func fissure_shift(cell: Vector2i, cells: Array[Vector2i], grid: CombatGrid) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHIFT
	material.set_shader_parameter("order", ImageTexture.create_from_image(fissure_order(cell, cells, grid)))
	material.set_shader_parameter("hot", GLOW_HOT)
	material.set_shader_parameter("glow", GLOW)
	return material


## 균열이 줄 한가운데에서 비껴난 정도(칸). 칸 경계에서도 이어지게 두 꺾임 사이를 잇는다.
static func _seam(cell: Vector2i, axis: Vector2i, along: float) -> float:
	var at: float = ((cell.x * axis.x + cell.y * axis.y) + along + 0.5) * 7.0
	var lane: Vector2i = cell * (Vector2i.ONE - axis)
	return lerpf(_noise(lane, floori(at), 30), _noise(lane, floori(at) + 1, 30), at - floorf(at)) * 0.2 - 0.1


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
