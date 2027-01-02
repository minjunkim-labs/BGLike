class_name CombatGroundArt
extends RefCounted
## 바닥 그림(불·독안개·기름, 개미지옥 구덩이)을 칸에 맞춰 만든다(pixel-art.md 「마법사 바닥」·「장판 바닥」). 규칙·입력·저장에는 쓰지 않는다.
## 좌표는 바닥 원본과 같은 텍셀(칸 64×32)이다.

const TILE: Vector2i = Vector2i(64, 32)
## 9칸을 이어 붙인 구덩이. 열 = 3×3 안의 행 × 3 + 열이다. draw_mage_grounds.py가 만든다.
const ANTLION_PIT: Texture2D = preload("res://scenes/combat/art/terrain/antlion_pit.png")
## 모래폭풍. 열은 구덩이와 같다. 줄은 바람결의 그림 STORM_FRAMES장이고, 그다음 줄들은 구덩이 위에 겹칠 때 쓰는 바람결만의 그림이다.
const SANDSTORM: Texture2D = preload("res://scenes/combat/art/terrain/sandstorm.png")
const STORM_FRAMES: int = 4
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
					if cell not in cells and not grid.is_blocked(cell) and _pit_reaches(cell, center, grid):
						missing += 2
			if missing < fewest:
				fewest = missing
				best = center
	return best


## 구덩이를 그릴 칸: 개미지옥 칸과, 같은 3×3에서 나무·집·벽·상자·바위가 막아 규칙에서 빠진 칸. 구덩이가 끊기지 않고 막은 것은 그 위에 선다.
static func antlion_drawn(cells: Array[Vector2i], center: Vector2i, grid: CombatGrid) -> Array[Vector2i]:
	var drawn: Array[Vector2i] = cells.duplicate()
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var cell: Vector2i = center + Vector2i(dx, dy)
			if cell not in cells and grid.is_blocked(cell) and _pit_reaches(cell, center, grid):
				drawn.append(cell)
	return drawn


## 구덩이는 가운데와 한 단까지 차이 나는 바닥으로만 이어진다.
static func _pit_reaches(cell: Vector2i, center: Vector2i, grid: CombatGrid) -> bool:
	return grid.is_floor(cell) and absi(grid.height_at(cell) - grid.height_at(center)) <= 1


static func antlion_region(cell: Vector2i, center: Vector2i) -> Rect2:
	var part: Vector2i = cell - center + Vector2i.ONE
	return Rect2(Vector2((part.y * 3 + part.x) * TILE.x, 0), TILE)


## 구덩이와 같은 조각 자리의 모래폭풍 그림. 첫 바람결의 자리다.
static func storm_region(piece: Rect2, over_pit: bool) -> Rect2:
	return Rect2(Vector2(piece.position.x, STORM_FRAMES * TILE.y if over_pit else 0.0), TILE)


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
