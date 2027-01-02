class_name CombatStage
extends Resource
## 스테이지별 실제 지형·장식과 기존 아군·적 시작 배치.

const SCENERY_SIZE: Dictionary[String, Vector2i] = {
	"tree": Vector2i.ONE, "ruin_wall": Vector2i.ONE, "cottage": Vector2i(2, 2)
}

@export var map_size: Vector2i = Vector2i(10, 10)
@export var heights: Dictionary[Vector2i, int] = {}
@export var pits: Array[Vector2i] = []
@export var blocked_cells: Array[Vector2i] = []
@export var water_cells: Array[Vector2i] = []
@export var crate_cells: Array[Vector2i] = []
@export var rock_cells: Array[Vector2i] = []
@export var path_cells: Array[Vector2i] = []
@export var stone_cells: Array[Vector2i] = []
@export var scenery: Dictionary[Vector2i, String] = {}
## 전에는 나무가 있었지만 지도에서 뺀 칸. 빼기 전에 그 나무를 태운 저장도 읽으려고 남긴다(ADR 0003). 그림과 규칙에는 쓰지 않는다.
@export var removed_tree_cells: Array[Vector2i] = []
@export var tile_set: TileSet
@export var ally_cells: Array[Vector2i] = [Vector2i(1, 4), Vector2i(0, 5)]
@export var enemies: PackedScene
## 이 스테이지를 처음 이길 때까지만 쓰는 쉬운 배치(#900). 상자 칸과 적만 다르고 지형·장식·아군 칸은 같다.
## 1-1만 채운다. first_enemies가 없으면 늘 지금 배치다.
@export var first_crate_cells: Array[Vector2i] = []
@export var first_enemies: PackedScene


## 첫 판용 배치로 바꾼 스테이지. 없으면 자신이다.
func first_layout() -> CombatStage:
	if first_enemies == null:
		return self
	var stage: CombatStage = duplicate() as CombatStage
	stage.crate_cells = first_crate_cells
	stage.enemies = first_enemies
	return stage


## 서 있는 나무 칸. 나무는 1×1이라 anchor가 그 칸이다. 화염이 닿으면 타서 열린다(환경요소 5장).
func tree_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for anchor: Vector2i in scenery:
		if scenery[anchor] == "tree":
			result.append(anchor)
	return result


func get_blocked_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = blocked_cells.duplicate()
	for anchor: Vector2i in scenery:
		var size: Vector2i = SCENERY_SIZE[scenery[anchor]]
		for y: int in range(size.y):
			for x: int in range(size.x):
				var cell: Vector2i = anchor + Vector2i(x, y)
				if not result.has(cell):
					result.append(cell)
	return result


## 장식이 점유하는 모든 칸의 종류(tree, ruin_wall, cottage)를 돌려준다(#358 엄폐 높이 판정).
func scenery_cell_kinds() -> Dictionary[Vector2i, String]:
	var kinds: Dictionary[Vector2i, String] = {}
	for anchor: Vector2i in scenery:
		var id: String = scenery[anchor]
		var size: Vector2i = SCENERY_SIZE[id]
		for y: int in range(size.y):
			for x: int in range(size.x):
				kinds[anchor + Vector2i(x, y)] = id
	return kinds
