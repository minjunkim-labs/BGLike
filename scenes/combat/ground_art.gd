class_name CombatGroundArt
extends RefCounted
## 바닥 그림(불·독안개·기름, 개미지옥 구덩이)을 칸에 맞춰 만든다(pixel-art.md 「마법사 바닥」·「장판 바닥」). 규칙·입력·저장에는 쓰지 않는다.
## 좌표는 바닥 원본과 같은 텍셀(칸 64×32)이다.

const TILE: Vector2i = Vector2i(64, 32)
## 9칸을 이어 붙인 구덩이. 열 = 3×3 안의 행 × 3 + 열이다. draw_mage_grounds.py가 만든다.
const ANTLION_PIT: Texture2D = preload("res://scenes/combat/art/terrain/antlion_pit.png")
## 불·독안개·기름. 줄은 HAZARD_ROWS, 열은 같은 그림의 다른 모습이다. draw_hazard_grounds.py가 만든다.
const HAZARDS: Texture2D = preload("res://scenes/combat/art/terrain/hazard_grounds.png")
const HAZARD_ROWS: Dictionary[String, int] = {"burn": 0, "fog": 1, "oil": 2}
const HAZARD_LOOKS: int = 3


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


## 이웃한 칸이 같은 모습으로 반복되지 않게 칸 자리로 모습을 고른다.
static func hazard_region(kind: String, cell: Vector2i) -> Rect2:
	return Rect2(Vector2(posmod(cell.x + cell.y * 2, HAZARD_LOOKS) * TILE.x, HAZARD_ROWS[kind] * TILE.y), TILE)
