class_name CombatMap
extends TileMapLayer
## 바닥 높이의 표시 위치와 필드 입력을 같은 좌표로 변환한다.

var revision: int = 0
## 지형·소품 색을 고르는 막 번호(#1041). 2막·3막은 art/terrain/actN/·art/props/actN/의 색 변형을 쓴다.
var art_act: int = 1
var _animating_prop: CombatGrid.Prop
var _animation_marker: Node2D
var _prop_effects: Array[Node2D] = []
var grid: CombatGrid
var _overlays: Array[Node2D] = []
var _stand_overlays: Array[Node2D] = []
var _threat_overlays: Array[ThreatCell] = []
## 면 없이 둘레만 그리는 범위 밖 칸: 둘러싸인 집·벽·낭떠러지, 범위 앞을 막은 높은 땅.
var _threat_gaps: Array[ThreatCell] = []
## 칸별 위협 면. 다시 만들지 않고 보이기와 둘레만 바꾼다. _threat_overlays에는 그중 보이는 것만 담는다(#840).
var _threat_pool: Dictionary[Vector2i, ThreatCell] = {}
var _blocked_markers: Array[Node2D] = []
## `fade_in_front_of`가 비쳐 보이게 한 장식과 그 전 투명도.
var _faded: Array[Array] = []
## 솟는 중인 바위벽이 아직 땅에 묻힌 깊이(그림 px).
var _prop_sinks: Dictionary[CombatGrid.Prop, float] = {}
var _ground_markers: Array[Node2D] = []
var _prop_markers: Array[Node2D] = []
var _loot_markers: Array[Node2D] = []
var _unit_markers: Array[Node2D] = []
## 유닛별 발밑 표시. 갱신마다 새로 만들지 않고 보이기·위치·색만 바꾼다. _unit_markers에는 그중 보이는 것만 담는다.
## 키는 unit.get_instance_id()다. 해제된 유닛 객체를 키로 쥐지 않는다.
var _unit_marker_pool: Dictionary[int, Line2D] = {}
## reveal_units가 구한 유닛별 몸통 가림(battle이 is_occluded에 쓴다).
var _body_occluded: Dictionary[int, bool] = {}
## 칸 중심 x를 반 칸 폭으로 나눈 열 번호 → 그 열의 칸. occludes가 점 근처 열만 보게 한다. build_grid가 비우고 처음 쓸 때 다시 만든다.
var _occlude_columns: Dictionary[int, Array] = {}
var _occlude_columns_ready: bool = false
var _height_edges: Array[Node2D] = []
var _grass_fringes: Array[Node2D] = []
## 물병이 잠시 물로 바꾼 칸(#1229). 맵을 다시 짓지 않고 이 칸의 바닥 그림만 바꾼다.
var _poured_cells: Array[Vector2i] = []
var _stage: CombatStage
## 막힌 점줄과 머리 위 겹화살표. 하나를 계속 쓴다.
var _aim_view: CombatAimView
## 겨눈 칸의 주황 테두리와, 막는 것이 선 칸의 붉은 테두리.
var _aim_marks: Array[Node2D] = []
## 적 궁수가 노리는 아군의 발밑 칸.
var _enemy_aim_marks: Array[Node2D] = []
var _aim_focus: PackedVector2Array = []
## 낭떠러지 테두리와, T로 켜는 위험한 칸. 맵을 다시 만들어도 노드는 그대로 쓴다.
var pit_rims: CombatPitRims
var threat_counts: CombatThreatCounts
## 기름·불·독안개·모래 장판이 있는 칸.
var _hazard_cells: Array[Vector2i] = []
## 바람결이 도는 모래폭풍 그림과 지난 시간.
var _storm_sprites: Array[Sprite2D] = []
var _storm_time: float = 0.0
## 마우스가 가리킨 칸. 없으면 (-1, -1)이다.
var _pointed_cell: Vector2i = Vector2i(-1, -1)
## 칸을 가려서 비쳐 보이게 한 장식.
var _cell_faded: Array[Node2D] = []
## 행동 유닛 발밑 칸 표시(#623). 하나를 계속 쓰고 숨기기만 해, 나타남 Tween이 갱신마다 끊기지 않게 한다.
var _turn_tile: Polygon2D
var _turn_tile_tween: Tween
static var _edge_textures: Dictionary[String, Texture2D] = {}
## 높이별 벽 그림(재질·축소 텍스처·높이). 바닥 그림과 높이만으로 정해져 장면을 만들 때마다 다시 칠하지 않는다.
static var _height_art: Dictionary[String, Array] = {}
## 가림 판정용 사물 그림 픽셀(#836). get_image()는 부를 때마다 텍스처를 통째로 복사하므로 텍스처마다 한 번만 읽는다.
static var _art_images: Dictionary[Texture2D, Image] = {}
## 바위 굴림·사물 충격 연출의 기본 시간(초). 쓸 때 전체 속도 계수로 늘린다.
const ROCK_MOVE_TIME: float = 0.14
const ROCK_TILT_TIME: float = 0.07
const ROCK_SHAKE_TIME: float = 0.035
## 적의 위협 범위(#556): 칸마다 까는 면의 알파와, 칸 윗면 마름모의 변 순서(위→오른쪽→아래→왼쪽 꼭짓점)에 맞춘 이웃 방향.
const THREAT_FILL_ALPHA: float = 0.07
const THREAT_SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## 유닛이나 눌러야 할 칸을 가리는 장식의 투명도.
const OCCLUDER_ALPHA: float = 0.32
## 바위벽은 칸을 꽉 막는 기둥이라, 뒤 유닛이 비칠 때도 막힌 칸으로 읽히게 덜 흐리게 한다.
const WALL_OCCLUDER_ALPHA: float = 0.6
## 빈 칸만 가리는 장식의 투명도. 뒤가 비었다는 것은 보이고, 지나갈 수 없는 나무와 상자라는 것도 그대로 읽힌다.
const EMPTY_OCCLUDER_ALPHA: float = 0.65
## 바위벽이 땅에서 솟는 시간(초)과 처음에 묻힌 깊이(그림 px).
const WALL_RISE_TIME: float = 0.28
const WALL_RISE_DEPTH: float = 44.0
## 바위벽 연출은 96×96 그림이고 칸 표면 중앙이 (48, 68)이다. 그림은 draw_rock_wall_effects.py가 찍는다.
const WALL_EFFECT_OFFSET: Vector2 = Vector2(48, 48) - Vector2(48, 68)
## 지각 해일의 땅 그림은 136×112이고 칸 표면 중앙이 (68, 76)이다. 그림은 draw_crust_wave_effect.py가 찍는다.
const CRUST_WAVE_OFFSET: Vector2 = Vector2(68, 56) - Vector2(68, 76)
const WALL_RISE_SHADER: Shader = preload("res://scenes/combat/art/rock_wall_rise.gdshader")
## 맵 바깥 색(project.godot default_clear_color, #961).
const OUTER_COLOR: Color = Color("0d0f14")
## 발밑 칸 표시의 색·채움 알파와 나타남의 기본 시간(초). 시간은 쓸 때 전체 속도 계수로 늘린다(#516 1절).
const TURN_TILE_COLOR: Color = Color("f4cf69")
const TURN_TILE_FILL_ALPHA: float = 0.25
const TURN_TILE_FADE_TIME: float = 0.2
const EDGE_FRONT: int = 2
const EDGE_LIGHT: Color = Color(Color("f2e9d8"), 0.55)
const EDGE_DARK: Color = Color(Color("090b0e"), 0.7)
const EDGE_CONTACT_ALPHA: float = 0.55
## 이동 범위 칸 윤곽의 폭(#556, 0.5에서 1px 굵게)과 꼭짓점 꺾쇠가 변을 따라 가는 비율.
const EDGE_WIDTH: float = 1.5
const CORNER_LENGTH: float = 0.25
## 아군 이동 가능(파랑), 이동한 뒤 닿는 범위의 바깥 외곽선(주황·호박색 선), 선택 동작 사거리(주황·호박색 면·윤곽·꺾쇠) 색(#761, #824).
const MOVE_OVERLAY_COLOR: Color = Color(Color("388feb"), 0.1)
const ACTION_RANGE_COLOR: Color = Color(Color("f59e0b"), 0.12)
const REACH_OUTLINE_COLOR: Color = Color(Color("f59e0b"), 0.85)
## 가리킨 이동 칸에서 닿는 칸의 옅은 면과, 거기서 맞힐 수 있는 적 칸의 면. 파란 이동 칸 위에 겹쳐도 보여야 한다.
const STAND_REACH_COLOR: Color = Color(Color("f59e0b"), 0.24)
const STAND_TARGET_COLOR: Color = Color(Color("f59e0b"), 0.42)
## 이동 경로는 바닥 칸에 칠한 띠다(#1009). 유닛과 같은 y 정렬이라 앞에 선 유닛·높은 칸이 가린다.
## 맵 좌표 1px(논리 px)에 한 점씩 찍는다. 바닥·유닛 그림은 0.5배라 1점이 그림 텍셀 2×2다.
const PATH_COLOR: Color = Color("f2e9d8")
const PATH_EDGE_COLOR: Color = Color(Color("20222e"), 0.85)
## 띠 반폭. 이웃 칸으로 가는 벡터 기준 비율이다(세로로 약 3논리 px).
const PATH_HALF_WIDTH: float = 0.1
## 출발 칸에서는 발밑을 비우고 이 비율부터 그린다.
const PATH_START: float = 0.18
## 높이를 오를 때 아래 칸 쪽으로 기울이는 비율. 아래 칸의 띠도 여기서 멈춘다.
const PATH_RAMP: float = 0.22
const PATH_DEST_INSET: float = 4.0
const PATH_GHOST_ALPHA: float = 0.45
## 바위가 굴러갈 길과 바위에 부딪힐 유닛의 칸.
const ROCK_PATH_COLOR: Color = Color("f59e0b")
const ROCK_HIT_COLOR: Color = Color("ef4444")
## 장판의 남은 턴을 세는 점의 색과 간격(논리px).
const GROUND_COLORS: Dictionary[String, Color] = {"burn": Color("ffb454"), "fog": Color("c4b5fd"), "oil": Color("968c79"), "water": Color("5cc8ff"),
	"antlion": Color("c88e6a"), "sandstorm": Color("f2e9d8")}
## 모래폭풍 바람결이 도는 빠르기(초당 그림 수).
const STORM_FPS: float = 7.0
const PIP_STEP: float = 3.0
## 이동 경로의 기회 공격 사전 경고 아이콘 색(#733).
const OPPORTUNITY_WARNING_BG: Color = Color(Color("4a1d24"), 0.92)
const OPPORTUNITY_WARNING_BORDER: Color = Color("ef4444")
const OPPORTUNITY_WARNING_MARK: Color = Color("ffe59a")
## 그래픽 높이·크기별 타일 윗면 중심 기준 발 오프셋(논리 px, #735).
## 아래 끝이 점유 마름모 앞쪽 변을 넘지 않게 잡아 뒤 요소가 앞 요소를 덮지 않게 한다.
const ART_FOOT_OFFSETS: Dictionary[String, float] = {
	"crate": 4.0,
	"rock": 4.0,
	"rock_wall": 8.0,
	"ruin_wall": 4.0,
	"tree": 4.0,
	"cottage": 6.0,
}
const DEFAULT_ART_FOOT: float = 4.0
## 바닥 아틀라스에서 재질마다 그림이 시작하는 열(draw_terrain.py와 같다). 물결 셰이더도 WATER_COLUMN부터 움직인다(#1048).
const GRASS_COLUMN: int = 0
const PATH_COLUMN: int = 16
const STONE_COLUMN: int = 20
const WATER_COLUMN: int = 24
const FLOOR_COLUMNS: int = 26
## 벽 옆면을 어둡게 하는 정도: 빛을 받는 왼쪽 면과 그늘진 오른쪽 면.
const SIDE_SHADE_LEFT: float = 0.20
const SIDE_SHADE_RIGHT: float = 0.42
## 막별 나무 흔들림(#1048): 꼭대기가 움직이는 텍셀 수, 한 번 오가는 시간(초). 3막의 마른 나무는 덜, 더 느리게 흔들린다.
const TREE_SWAY: Dictionary[int, Vector2] = {1: Vector2(2, 5), 2: Vector2(2, 5), 3: Vector2(1, 7)}
static var _tree_materials: Dictionary[int, ShaderMaterial] = {}


static func art_foot_offset(id: String) -> float:
	return ART_FOOT_OFFSETS.get(id, DEFAULT_ART_FOOT)


## 막의 색 변형이 있으면 그 경로를, 없으면 1막 원본 경로를 돌려준다. relative는 "props/tree.png" 꼴이다(#1041).
static func act_art_path(relative: String, act: int) -> String:
	var base: String = "res://scenes/combat/art/"
	if act > 1:
		var variant: String = base + relative.get_base_dir() + "/act%d/" % act + relative.get_file()
		if ResourceLoader.exists(variant):
			return variant
	return base + relative


func build_grid(combat_grid: CombatGrid, floors: TileSet, stage: CombatStage = null, act: int = 1) -> void:
	revision += 1
	art_act = act
	_body_occluded.clear()
	# Tween의 완료 대기를 끊지 않는다. 이전 호출은 깨어난 뒤 세대가 다르면 정리만 한다.
	if is_instance_valid(_animation_marker):
		_animation_marker.hide()
	_animating_prop = null
	for effect: Node2D in _prop_effects.duplicate():
		effect.free()
	grid = combat_grid
	_stage = stage
	_poured_cells.clear()
	_occlude_columns_ready = false
	reveal_units([])
	show_turn_tile(Vector2i(-1, -1), false)
	clear()
	show_movement([], [], [], Vector2i.ZERO)
	show_stand_reach([], [])
	# 칸 높이가 바뀔 수 있어 위협 면 풀은 비운다.
	_threat_overlays.clear()
	_threat_gaps.clear()
	for pooled: ThreatCell in _threat_pool.values():
		pooled.free()
	_threat_pool.clear()
	show_threat([])
	show_grounds([])
	show_floor_loot({})
	show_props([])
	clear_aim()
	show_enemy_aim(Vector2i(-1, -1))
	for marker: Node2D in _blocked_markers + _height_edges + _grass_fringes:
		marker.free()
	_blocked_markers.clear()
	_height_edges.clear()
	_grass_fringes.clear()
	tile_set = floors.duplicate(true) as TileSet
	if act > 1:
		var floor_source: TileSetAtlasSource = tile_set.get_source(0) as TileSetAtlasSource
		floor_source.texture = load(act_art_path("terrain/floor_tiles.png", act)) as Texture2D
	var sources: Dictionary[int, int] = {}
	for y: int in range(grid.map_size.y):
		for x: int in range(grid.map_size.x):
			var cell: Vector2i = Vector2i(x, y)
			if not grid.is_floor(cell):
				continue
			var height: int = grid.height_at(cell)
			if not sources.has(height):
				sources[height] = _add_height_source(height)
			set_cell(cell, sources[height], Vector2i(ground_column(_material_of(cell, stage), cell), 0))
	_show_height_edges()
	_show_grass_fringes(stage)
	if pit_rims == null:
		pit_rims = CombatPitRims.new()
		add_child(pit_rims)
		threat_counts = CombatThreatCounts.new()
		add_child(threat_counts)
	threat_counts.show_counts(self, {}, Vector2i(-1, -1))
	pit_rims.build(self, grid)
	var occupied: Array[Vector2i] = []
	if stage != null:
		for anchor: Vector2i in stage.scenery:
			var id: String = stage.scenery[anchor]
			var size: Vector2i = CombatStage.SCENERY_SIZE[id]
			var front: Vector2i = anchor + size - Vector2i.ONE
			var marker: Node2D = _art_marker(front, id)
			marker.set_meta("cell", front)
			marker.set_meta("tree", id == "tree")
			if id == "tree":
				(marker.get_node("Sprite") as Sprite2D).material = _tree_material(act)
			add_child(marker)
			_blocked_markers.append(marker)
			for y: int in range(size.y):
				for x: int in range(size.x):
					occupied.append(anchor + Vector2i(x, y))
	for cell: Vector2i in grid.blocked_cells:
		if grid.is_floor(cell) and not occupied.has(cell):
			var marker: Node2D = _art_marker(cell, "ruin_wall")
			marker.name = "BlockedCell"
			marker.set_meta("cell", cell)
			add_child(marker)
			_blocked_markers.append(marker)


## 칸의 바닥 재질(그 재질이 시작하는 열). 겹치면 물 > 석재 > 길 순이다.
func _material_of(cell: Vector2i, stage: CombatStage) -> int:
	if grid.water_cells.has(cell) or _poured_cells.has(cell):
		return WATER_COLUMN
	if stage != null and stage.stone_cells.has(cell):
		return STONE_COLUMN
	if stage != null and stage.path_cells.has(cell):
		return PATH_COLUMN
	return GRASS_COLUMN


## 재질의 여러 그림 가운데 칸 자리로 정해지는 열. 저장하지 않아도 같은 칸은 늘 같은 그림이다.
## 풀은 변마다 무늬가 둘이고(draw_terrain.py의 grass) 맞닿은 두 칸이 같은 변의 값을 읽어 무늬가 이어진다.
static func ground_column(material: int, cell: Vector2i) -> int:
	if material == GRASS_COLUMN:
		return GRASS_COLUMN + _cell_bit(cell, 0) + 2 * _cell_bit(cell, 1) \
			+ 4 * _cell_bit(cell + Vector2i.DOWN, 1) + 8 * _cell_bit(cell + Vector2i.RIGHT, 0)
	var checker: int = posmod(cell.x + cell.y, 2)
	return material + checker + (0 if material == WATER_COLUMN else 2 * _cell_bit(cell, 2))


static func _cell_bit(cell: Vector2i, salt: int) -> int:
	var n: int = (cell.x * 73856093) ^ (cell.y * 19349663) ^ (salt * 83492791)
	n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
	return ((n ^ (n >> 16)) >> 3) & 1


static func _tree_material(act: int) -> ShaderMaterial:
	if not _tree_materials.has(act):
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = preload("res://scenes/combat/art/tree_sway.gdshader")
		var sway: Vector2 = TREE_SWAY.get(act, TREE_SWAY[1])
		material.set_shader_parameter("reach", sway.x)
		material.set_shader_parameter("period", sway.y)
		_tree_materials[act] = material
	return _tree_materials[act]


## 서 있지 않은 나무(탄 나무)의 그림을 지운다. 그 칸의 가림은 일반 바닥과 같아진다(환경요소 5장).
func show_trees(standing: Array[Vector2i]) -> void:
	for marker: Node2D in _blocked_markers.duplicate():
		if marker.get_meta("tree", false) and not standing.has(marker.get_meta("cell") as Vector2i):
			_blocked_markers.erase(marker)
			marker.free()


func map_to_surface(cell: Vector2i) -> Vector2:
	var height: int = grid.height_at(cell) if grid != null else 0
	return map_to_local(cell) - Vector2(0, height * tile_set.tile_size.y / 2.0)


## 칸 윗면 마름모와 높이 측면만으로 입력 좌표를 칸으로 바꾼다(#735). 장식 픽셀은 앞 칸 클릭을 가로채지 않는다.
func surface_to_map(point: Vector2) -> Vector2i:
	var cells: Array[Vector2i] = get_used_cells()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y > b.x + b.y)
	for cell: Vector2i in cells:
		if contains_surface(cell, point):
			return cell
		if _contains_sides(cell, point):
			return Vector2i(-1, -1)
	return Vector2i(-1, -1)


func occludes(unit_cell: Vector2i, point: Vector2) -> bool:
	for marker: Node2D in _blocked_markers + _prop_markers:
		if marker.position.y > map_to_local(unit_cell).y and _art_contains(marker, point):
			return true
	# 윗면과 측면은 모두 칸 중심에서 좌우 반 칸 안에 있다. 그 밖의 열은 모양을 계산하지 않는다(#836, #840).
	if not _occlude_columns_ready:
		_build_occlude_columns()
	var half_width: float = tile_set.tile_size.x / 2.0
	var column: int = floori(point.x / half_width)
	for neighbor: int in range(column - 1, column + 2):
		for cell: Vector2i in _occlude_columns.get(neighbor, []):
			if cell.x + cell.y > unit_cell.x + unit_cell.y and absf(point.x - map_to_local(cell).x) <= half_width:
				if contains_surface(cell, point) or _contains_sides(cell, point):
					return true
	return false


func _build_occlude_columns() -> void:
	_occlude_columns.clear()
	var half_width: float = tile_set.tile_size.x / 2.0
	for cell: Vector2i in get_used_cells():
		var column: int = floori(map_to_local(cell).x / half_width)
		if not _occlude_columns.has(column):
			_occlude_columns[column] = []
		(_occlude_columns[column] as Array).append(cell)
	_occlude_columns_ready = true


## reveal_units가 마지막으로 구한 유닛의 몸통 가림. 구하지 않은 유닛은 바로 계산한다.
func body_occluded(unit: CombatUnit) -> bool:
	var id: int = unit.get_instance_id()
	if _body_occluded.has(id):
		return _body_occluded[id]
	return occludes(unit.cell, _unit_body_point(unit))


func _unit_body_point(unit: CombatUnit) -> Vector2:
	return to_local(unit.to_global(Vector2(0, unit.floor_offset_y - 10)))


## 시각적 가림 윤곽과 반투명화는 원래 스프라이트 픽셀을 쓰고, 클릭 판정은 칸 윗면 마름모를 쓴다(#735).
func reveal_units(units: Array[CombatUnit]) -> void:
	restore_faded()
	_body_occluded.clear()
	_unit_markers.clear()
	var live_ids: Dictionary[int, bool] = {}
	for unit: CombatUnit in units:
		live_ids[unit.get_instance_id()] = true
	for pooled: int in _unit_marker_pool.keys():
		if not live_ids.has(pooled):
			var stale: Line2D = _unit_marker_pool[pooled]
			_unit_marker_pool.erase(pooled)
			if is_instance_valid(stale):
				stale.free()
	for unit: CombatUnit in units:
		var foot: Vector2 = to_local(unit.to_global(Vector2(0, unit.floor_offset_y)))
		var lifted: Vector2 = foot + Vector2(0, -10)
		var body_point: Vector2 = _unit_body_point(unit)
		var body: bool = occludes(unit.cell, body_point)
		_body_occluded[unit.get_instance_id()] = body
		var shown: bool = false
		if unit.visible:
			# 윤곽 판정의 위쪽 점이 몸통 판정 점과 같으면 한 번만 계산한다.
			shown = occludes(unit.cell, foot) or (body if lifted.is_equal_approx(body_point) else occludes(unit.cell, lifted))
		var marker: Line2D = _unit_marker_pool.get(unit.get_instance_id())
		if marker == null:
			if not shown:
				continue
			marker = Line2D.new()
			marker.z_index = 1
			marker.points = CombatUnit.foot_diamond()
			marker.closed = true
			marker.width = 0.7
			add_child(marker)
			_unit_marker_pool[unit.get_instance_id()] = marker
		marker.visible = shown
		if not shown:
			continue
		marker.position = foot
		marker.default_color = unit.get_team_color()
		_unit_markers.append(marker)
	for marker: Node2D in _blocked_markers + _prop_markers:
		marker.modulate.a = 1.0
		for unit: CombatUnit in units:
			if not unit.visible or marker.position.y <= map_to_local(unit.cell).y:
				continue
			var foot: Vector2 = to_local(unit.to_global(Vector2(0, unit.floor_offset_y)))
			if _art_contains(marker, foot) or _art_contains(marker, foot + Vector2(0, -10)):
				marker.modulate.a = _occluder_alpha(marker)
				break
	_cell_faded.clear()
	_reveal_cells()


## 칸을 가리는 앞쪽 장식을 비쳐 보이게 한다. 장판·떨어진 아이템·위험한 칸과 마우스가 가리킨 칸은 유닛을 가릴 때처럼,
## 아무것도 없는 칸은 비었다는 것만 보이게 덜 흐리게 비춘다. 유닛 때문에 이미 비친 장식은 건드리지 않는다.
func _reveal_cells() -> void:
	# fade_in_front_of가 비춘 장식은 그대로 두고, 되돌릴 투명도만 고친다.
	var guided: Dictionary[Node2D, Array] = {}
	for entry: Array in _faded:
		if is_instance_valid(entry[0]):
			guided[entry[0]] = entry
	for marker: Node2D in _cell_faded:
		if not is_instance_valid(marker):
			continue
		if guided.has(marker):
			guided[marker][1] = 1.0
		else:
			marker.modulate.a = 1.0
	_cell_faded.clear()
	var cells: Array[Vector2i] = _hazard_cells.duplicate()
	for loot: Node2D in _loot_markers:
		cells.append(loot.get_meta("cell"))
	if threat_counts != null:
		cells.append_array(threat_counts.counts.keys())
	if grid.is_inside(_pointed_cell):
		cells.append(_pointed_cell)
	var open_cells: Array[Vector2i] = _open_cells()
	for marker: Node2D in _blocked_markers + _prop_markers:
		var alpha: float = guided[marker][1] if guided.has(marker) else marker.modulate.a
		if alpha < 1.0:
			continue
		if _covers_any(marker, cells):
			alpha = _occluder_alpha(marker)
		elif _covers_any(marker, open_cells):
			alpha = EMPTY_OCCLUDER_ALPHA
		else:
			continue
		if guided.has(marker):
			guided[marker][1] = alpha
		else:
			marker.modulate.a = alpha
		_cell_faded.append(marker)


## marker의 그림이 cells 가운데 뒤쪽 칸의 윗면 중심을 덮는지. 화면을 갱신할 때마다 불리므로 그림 밖의 칸은 픽셀을 보지 않는다.
func _covers_any(marker: Node2D, cells: Array[Vector2i]) -> bool:
	var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
	var area: Rect2 = (marker.transform * sprite.transform * sprite.get_rect()).grow(1.0)
	for cell: Vector2i in cells:
		var surface: Vector2 = map_to_surface(cell)
		if area.has_point(surface) and marker.position.y > map_to_local(cell).y and _art_contains(marker, surface):
			return true
	return false


## 마우스가 가리킨 칸을 가리는 장식을 더 비춘다. 맵 밖이면 되돌린다.
func point_at(cell: Vector2i) -> void:
	if cell == _pointed_cell:
		return
	_pointed_cell = cell
	_reveal_cells()


## 비었는지 보여야 하는 칸: 낭떠러지를 포함해 벽·나무·집·사물이 서 있지 않은 모든 칸.
func _open_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(grid.map_size.y):
		for x: int in range(grid.map_size.x):
			if not grid.is_blocked(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	return cells


## 갈 수 있는 칸 가운데 적이 때릴 수 있는 칸을 붉게 칠한다. 빈 사전이면 지운다. standing은 행동 유닛이 선 칸이다.
func show_threat_counts(counts: Dictionary[Vector2i, int], standing: Vector2i = Vector2i(-1, -1)) -> void:
	if counts.is_empty() and threat_counts.counts.is_empty():
		return
	threat_counts.show_counts(self, counts, standing)
	_reveal_cells()


## 칸에 속한 맵 좌표 point를 앞의 높은 땅이 덮는지.
func is_behind_ground(cell: Vector2i, point: Vector2) -> bool:
	var row: float = map_to_local(cell).y
	return get_used_cells().any(func(front: Vector2i) -> bool:
		return grid.height_at(front) > 0 and map_to_local(front).y > row and (contains_surface(front, point) or _contains_sides(front, point)))


## cell을 가리는 앞쪽 장식을 유닛을 가릴 때처럼 비쳐 보이게 한다(#1095). 다음 `fade_in_front_of`·`restore_faded`·`reveal_units`가 되돌린다.
func fade_in_front_of(cell: Vector2i) -> void:
	restore_faded()
	for marker: Node2D in _blocked_markers + _prop_markers:
		if marker.position.y > map_to_local(cell).y and _art_contains(marker, map_to_surface(cell)):
			_faded.append([marker, marker.modulate.a])
			marker.modulate.a = _occluder_alpha(marker)


func _occluder_alpha(marker: Node2D) -> float:
	# 나무·집 같은 고정 장식에는 prop이 없다.
	var wall: bool = marker.has_meta("prop") and (marker.get_meta("prop") as CombatGrid.Prop).kind == "rock_wall"
	return WALL_OCCLUDER_ALPHA if wall else OCCLUDER_ALPHA


func restore_faded() -> void:
	for entry: Array in _faded:
		if is_instance_valid(entry[0]):
			(entry[0] as Node2D).modulate.a = entry[1]
	_faded.clear()


## 유닛을 cell까지 옮기는 연출을 tween에 더한다. 도착하면 부른 쪽이 place_unit()으로 도착 칸에 맞춘다.
## 옮기는 동안 깊이 정렬 기준점을 앞 칸에 두고 그림만 옮겨서, 앞 칸의 바닥이 발을 가리지 않게 한다.
func slide_unit(tween: Tween, unit: CombatUnit, cell: Vector2i, time: float) -> void:
	var destination: Vector2 = map_to_local(cell)
	var offset: float = map_to_surface(cell).y - destination.y
	var depth: float = destination.y
	if _is_path_open(unit, destination, offset):
		depth = maxf(unit.position.y, destination.y)
		unit.floor_offset_y += unit.position.y - depth
		unit.position.y = depth
	tween.tween_property(unit, "position", Vector2(destination.x, depth), time)
	tween.tween_property(unit, "floor_offset_y", destination.y + offset - depth, time)


func place_unit(unit: CombatUnit, cell: Vector2i) -> void:
	unit.position = map_to_local(cell)
	unit.floor_offset_y = map_to_surface(cell).y - unit.position.y


## 두 칸 가운데 뒤 칸에 선 유닛을 앞에서 가리는 높은 칸이나 사물·장식이 없는지. 있으면 옮기는 동안에도 그것이 유닛을 가려야 한다.
func _is_path_open(unit: CombatUnit, destination: Vector2, offset: float) -> bool:
	var from: Vector2 = unit.position
	var back: Vector2 = destination if destination.y < from.y else from
	var back_offset: float = offset if destination.y < from.y else unit.floor_offset_y
	var front_y: float = maxf(from.y, destination.y)
	# 유닛 그림과 칸은 폭이 같아서, 지나는 길에서 가로로 한 칸 폭 안에 있는 것만 겹친다.
	var reach: Rect2 = Rect2(minf(from.x, destination.x), back.y, absf(from.x - destination.x), front_y - back.y).grow_individual(
		tile_set.tile_size.x - 1.0, -1.0, tile_set.tile_size.x - 1.0, 1.0)
	for marker: Node2D in _blocked_markers + _prop_markers:
		if marker.visible and reach.has_point(marker.position):
			return false
	var near: Rect2i = Rect2i(local_to_map(from), Vector2i.ZERO).expand(local_to_map(destination)).grow(1)
	for y: int in range(near.position.y, near.end.y + 1):
		for x: int in range(near.position.x, near.end.x + 1):
			var beside: Vector2 = map_to_local(Vector2i(x, y))
			if reach.has_point(beside) and map_to_surface(Vector2i(x, y)).y - beside.y < back_offset:
				return false
	return true


## 판정 직전의 경로만 표시한다. 호출자가 입력을 잠그고 끝난 뒤 기존 판정을 실행한다.
func animate_prop(prop: CombatGrid.Prop, roll: CombatProps.RockRoll, can_continue: Callable) -> void:
	var generation: int = revision
	var foot: float = art_foot_offset(prop.kind)
	var marker: Node2D = _art_marker(prop.cell, _prop_art(prop), foot)
	marker.name = "PropAnimation"
	_animating_prop = prop
	_animation_marker = marker
	add_child(marker)
	for original: Node2D in _prop_markers:
		if original.get_meta("prop") == prop:
			original.hide()
	var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
	if roll == null:
		var tween: Tween = create_tween()
		var origin: float = sprite.position.x
		for offset: float in [-1.5, 1.5, -1.0, 0.0]:
			tween.tween_property(sprite, "position:x", origin + offset, CombatPresentation.duration(ROCK_SHAKE_TIME))
		await tween.finished
	else:
		var pushed: Array[CombatUnit] = []
		for step: CombatProps.RockStep in roll.steps:
			if generation != revision or not can_continue.call():
				break
			var destination: Vector2 = map_to_local(step.cell) if step.advance else marker.position
			var tween: Tween = create_tween().set_parallel(true)
			tween.tween_property(marker, "position", destination, CombatPresentation.duration(ROCK_MOVE_TIME))
			tween.tween_property(sprite, "position:y", map_to_surface(step.cell).y - destination.y + foot
				if step.advance else sprite.position.y, CombatPresentation.duration(ROCK_MOVE_TIME))
			tween.tween_property(sprite, "skew", 0.15, CombatPresentation.duration(ROCK_TILT_TIME))
			# 밀리는 유닛은 바위와 같은 트윈으로 옮긴다. 칸·피해 판정은 연출 뒤 attack_prop이 한다.
			if step.push and is_instance_valid(step.target):
				var unit: CombatUnit = step.target
				unit.is_moving = true
				pushed.append(unit)
				slide_unit(tween, unit, step.push_cell, CombatPresentation.duration(ROCK_MOVE_TIME))
			await tween.finished
			if generation != revision or not can_continue.call():
				break
			if step.push and is_instance_valid(step.target):
				place_unit(step.target, step.push_cell)
			sprite.skew = 0.0
			if step.target != null:
				prop_impact(step.cell, false)
			if step.destroyed or not step.advance:
				break
		# 판정 전까지 위치 갱신이 유닛을 옛 칸으로 되돌리지 않게 연출이 끝날 때 푼다.
		var interrupted: bool = generation != revision or not can_continue.call()
		for unit: CombatUnit in pushed:
			if is_instance_valid(unit):
				unit.is_moving = false
				# 판정 없이 끝난 연출은 유닛을 아직 바뀌지 않은 칸으로 되돌린다.
				if interrupted:
					place_unit(unit, unit.cell)
	if _animation_marker == marker:
		_animation_marker = null
		_animating_prop = null
		for original: Node2D in _prop_markers:
			original.show()
	marker.free()


## 바위벽이 땅에서 솟는 연출(표시용). 판정과 입력은 세운 순간부터 완성된 벽을 쓴다.
## 표시는 바뀔 때마다 새로 만들어지므로 묻힌 깊이를 prop에 적어 두고 새 표시에도 입힌다.
func raise_prop(prop: CombatGrid.Prop) -> void:
	_play_prop_effect(prop.cell, "wall_rise", WALL_EFFECT_OFFSET)
	_set_prop_sink(WALL_RISE_DEPTH, prop)
	var tween: Tween = create_tween()
	tween.tween_method(_set_prop_sink.bind(prop), WALL_RISE_DEPTH, 0.0, CombatPresentation.duration(WALL_RISE_TIME)
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_prop_sink(sink: float, prop: CombatGrid.Prop) -> void:
	if sink > 0.0:
		_prop_sinks[prop] = sink
	else:
		_prop_sinks.erase(prop)
	var marker: Node2D = prop_marker(prop)
	if marker != null:
		_apply_prop_sink(marker, prop)


func _apply_prop_sink(marker: Node2D, prop: CombatGrid.Prop) -> void:
	var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
	if not _prop_sinks.has(prop):
		sprite.material = preload("res://scenes/combat/art/pixel_art.tres")
		return
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	if material.shader != WALL_RISE_SHADER:
		material = ShaderMaterial.new()
		material.shader = WALL_RISE_SHADER
		sprite.material = material
	material.set_shader_parameter("sink", roundf(_prop_sinks[prop]))


## 칸의 오브젝트에 난 충격을 그리고 그 종류를 돌려준다.
func prop_impact(cell: Vector2i, broken: bool) -> String:
	# 상자는 나무, 바위·바위벽은 돌 파편(#1047). 부서진 오브젝트도 표시는 아직 남아 있어 종류를 읽는다.
	var kind: String = "rock"
	for marker: Node2D in _prop_markers:
		var prop: CombatGrid.Prop = marker.get_meta("prop", null) as CombatGrid.Prop
		if prop != null and prop.cell == cell:
			kind = prop.kind
	if kind == "rock_wall" and broken:
		_play_prop_effect(cell, "wall_break", WALL_EFFECT_OFFSET)
		return kind
	_play_prop_effect(cell, "%s_%s" % ["wood" if kind == "crate" else "stone", "break" if broken else "chip"],
		CombatHitEffects.UNIT_EFFECT_CENTER - CombatHitEffects.IMPACT_SURFACE_ANCHOR)
	return kind


## 지각 해일: 땅이 굽이쳐 칸마다 이어서 지나간다. origin은 마법사 칸이다. 타일 위, 유닛 뒤에 그려 유닛이 물결을 타고 오른다.
func play_crust_wave(origin: Vector2i, cells: Array[Vector2i]) -> void:
	for cell: Vector2i in cells:
		var way: Vector2 = map_to_local(cell) - map_to_local(origin)
		var toward_viewer: bool = way.y > 0.0
		var effect: Node2D = Node2D.new()
		effect.name = "CrustWave"
		effect.position = map_to_local(cell) - Vector2(0, 0.5)
		var ground: AnimatedSprite2D = AnimatedSprite2D.new()
		ground.sprite_frames = CombatHitEffects.effect_frames("crust_wave" if toward_viewer else "crust_wave_back")
		ground.material = CombatHitEffects.PIXEL_ART
		ground.scale = Vector2.ONE * CombatHitEffects.EFFECT_SCALE
		ground.position = map_to_surface(cell) - effect.position + CRUST_WAVE_OFFSET * CombatHitEffects.EFFECT_SCALE
		ground.flip_h = (way.x < 0.0) == toward_viewer
		effect.add_child(ground)
		effect.hide()
		add_child(effect, true)
		_prop_effects.append(effect)
		effect.tree_exiting.connect(func() -> void: _prop_effects.erase(effect))
		ground.animation_finished.connect(effect.queue_free)
		var tween: Tween = effect.create_tween()
		tween.tween_interval(CombatHitEffects.crust_wave_step_time() * (CombatGrid.distance(origin, cell) - 1))
		tween.tween_callback(effect.show)
		tween.tween_callback(ground.play.bind(&"play"))


## 칸 표면 중앙에서 효과를 한 번 재생한다. offset은 칸 표면 기준점에서 그림 중심까지(그림 px)다.
func _play_prop_effect(cell: Vector2i, folder: String, offset: Vector2) -> void:
	var effect: Node2D = Node2D.new()
	effect.position = map_to_local(cell)
	effect.z_index = 2
	var center: Vector2 = map_to_surface(cell) - effect.position
	var debris: AnimatedSprite2D = AnimatedSprite2D.new()
	debris.sprite_frames = CombatHitEffects.effect_frames(folder)
	debris.material = CombatHitEffects.PIXEL_ART
	debris.scale = Vector2.ONE * CombatHitEffects.EFFECT_SCALE
	debris.position = center + offset * CombatHitEffects.EFFECT_SCALE
	effect.add_child(debris)
	add_child(effect)
	_prop_effects.append(effect)
	effect.tree_exiting.connect(func() -> void: _prop_effects.erase(effect))
	debris.animation_finished.connect(effect.queue_free)
	debris.play(&"play")


## point가 cell 윗면 마름모 안인지. 바닥 타일이 없는 칸(낭떠러지)도 계산한다.
func contains_surface(cell: Vector2i, point: Vector2) -> bool:
	var offset: Vector2 = (point - map_to_surface(cell)).abs() / (Vector2(tile_set.tile_size) / 2.0)
	return offset.x + offset.y <= 1.0


func _contains_sides(cell: Vector2i, point: Vector2) -> bool:
	var surface: Vector2 = map_to_surface(cell)
	var ground: Vector2 = map_to_local(cell) + Vector2(0, 8 if grid.height_at(cell) >= 0 else 0)
	if ground == surface:
		return false
	var half: Vector2 = Vector2(tile_set.tile_size) / 2.0
	return Geometry2D.is_point_in_polygon(point, PackedVector2Array([
		surface + Vector2(-half.x, 0), surface + Vector2(0, half.y),
		surface + Vector2(half.x, 0), ground + Vector2(half.x, 0),
		ground + Vector2(0, half.y), ground + Vector2(-half.x, 0)
	]))


func show_movement(cells: Array[Vector2i], reach_cells: Array[Vector2i],
		path: Array[Vector2i], origin: Vector2i, warning_cells: Array[Vector2i] = [],
		action_cells: Array[Vector2i] = [], ghost: CombatUnit = null) -> void:
	for overlay: Node2D in _overlays:
		overlay.free()
	_overlays.clear()
	if cells.is_empty() and reach_cells.is_empty() and action_cells.is_empty() and path.is_empty() and warning_cells.is_empty():
		return
	var half: Vector2 = Vector2(tile_set.tile_size) / 2.0
	var move_edge: Color = Color(MOVE_OVERLAY_COLOR.r, MOVE_OVERLAY_COLOR.g, MOVE_OVERLAY_COLOR.b, 0.75)
	for cell: Vector2i in cells:
		_add_tile_overlay(cell, half, MOVE_OVERLAY_COLOR, move_edge)
	_add_reach_outline(reach_cells)
	var action_edge: Color = Color(ACTION_RANGE_COLOR.r, ACTION_RANGE_COLOR.g, ACTION_RANGE_COLOR.b, 0.75)
	for cell: Vector2i in action_cells:
		_add_tile_overlay(cell, half, ACTION_RANGE_COLOR, action_edge)
	if not path.is_empty():
		_add_floor_path(origin, path, ghost)
	var warned: Array[Vector2i] = []
	for cell: Vector2i in warning_cells:
		if cell in warned:
			continue
		warned.append(cell)
		var warning: Node2D = Node2D.new()
		warning.name = "OpportunityWarning"
		warning.position = map_to_local(cell)
		warning.z_index = 3
		warning.set_meta("opportunity_warning", true)
		warning.set_meta("cell", cell)
		var center: Vector2 = map_to_surface(cell) - warning.position + Vector2(0, -6.0)
		warning.draw.connect(func() -> void:
			var badge: Rect2 = Rect2(center + Vector2(-4.0, -5.0), Vector2(8.0, 10.0))
			warning.draw_rect(badge, OPPORTUNITY_WARNING_BG)
			warning.draw_rect(badge, OPPORTUNITY_WARNING_BORDER, false, 1.0)
			warning.draw_rect(Rect2(center + Vector2(-1.0, -3.0), Vector2(2.0, 4.0)), OPPORTUNITY_WARNING_MARK)
			warning.draw_rect(Rect2(center + Vector2(-1.0, 2.0), Vector2(2.0, 2.0)), OPPORTUNITY_WARNING_MARK))
		add_child(warning)
		_overlays.append(warning)


## 가리키거나 고른 이동 칸(stand)에 섰을 때 닿는 칸을 옅게 칠하고 맞힐 수 있는 적의 칸(targets)에 테두리를 두른다.
## 고른 칸은 이동 경로가 이미 테두리를 그리므로, 가리키기만 한 칸(pointed)에만 테두리를 더한다.
## 마우스가 칸을 옮길 때마다 바뀌므로 다른 표시와 따로 지운다.
func show_stand_reach(cells: Array[Vector2i], targets: Array[Vector2i], pointed: Vector2i = Vector2i(-1, -1)) -> void:
	for overlay: Node2D in _stand_overlays:
		overlay.free()
	_stand_overlays.clear()
	if tile_set == null:
		return
	var half: Vector2 = Vector2(tile_set.tile_size) / 2.0
	for cell: Vector2i in cells:
		if cell not in targets:
			var overlay: ThreatCell = _new_edge_cell(cell)
			overlay.name = "StandReach"
			overlay.color = STAND_REACH_COLOR
			_stand_overlays.append(overlay)
	for cell: Vector2i in targets:
		_add_tile_overlay(cell, half, STAND_TARGET_COLOR, Color(REACH_OUTLINE_COLOR, 1.0), _stand_overlays)
	if pointed != Vector2i(-1, -1):
		_add_tile_overlay(pointed, half, Color(PATH_COLOR, 0.12), PATH_COLOR, _stand_overlays)


## 스킬 버튼에 마우스를 올렸을 때 이동한 뒤 닿는 범위를 바깥 외곽선 한 줄로 그린다(대각 이동 문서 1-7).
## 범위 안의 벽·낭떠러지·빈 칸 둘레와 맵 가장자리에는 긋지 않는다. 높은 땅에 가리는 변은 위협 범위처럼 높은 칸의 모서리로 옮긴다.
func _add_reach_outline(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		return
	var inside: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		inside[cell] = true
	_fill_reach_holes(inside)
	var ledges: Dictionary[Vector2i, int] = {}
	var borders: Dictionary[Vector2i, int] = {}
	for cell: Vector2i in inside:
		var border: int = _threat_border(cell, inside, ledges, false)
		if border != 0:
			borders[cell] = border
	for cell: Vector2i in ledges:
		borders[cell] = borders.get(cell, 0)
	for cell: Vector2i in borders:
		var overlay: ThreatCell = _new_edge_cell(cell)
		overlay.name = "ReachOutline"
		overlay.color = Color(REACH_OUTLINE_COLOR, 0.0)
		overlay.line_only = true
		overlay.set_border(borders[cell], ledges.get(cell, 0))
		overlay.set_meta("reach_outline", true)
		overlay.set_meta("cell", cell)
		_overlays.append(overlay)


## 맵 가장자리와 이어지지 않은 범위 밖 칸, 그리고 벽·낭떠러지로만 이어진 덩어리를 범위 안으로 친다.
func _fill_reach_holes(inside: Dictionary[Vector2i, bool]) -> void:
	var left: Dictionary[Vector2i, bool] = {}
	for y: int in range(grid.map_size.y):
		for x: int in range(grid.map_size.x):
			if not inside.has(Vector2i(x, y)):
				left[Vector2i(x, y)] = true
	while not left.is_empty():
		var group: Array[Vector2i] = [left.keys()[0]]
		left.erase(group[0])
		var enclosed: bool = true
		var standable: bool = false
		var index: int = 0
		while index < group.size():
			standable = standable or (grid.is_floor(group[index]) and not grid.is_wall(group[index]))
			for step: Vector2i in THREAT_SIDES:
				var near: Vector2i = group[index] + step
				enclosed = enclosed and grid.is_inside(near)
				if left.erase(near):
					group.append(near)
			index += 1
		if enclosed or not standable:
			for cell: Vector2i in group:
				inside[cell] = true


## 현재 표시 중인 기회 공격 사전 경고 아이콘의 칸 목록(#733).
func opportunity_warning_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for overlay: Node2D in _overlays:
		if overlay.get_meta("opportunity_warning", false):
			cells.append(overlay.get_meta("cell") as Vector2i)
	return cells


func _add_tile_overlay(cell: Vector2i, half: Vector2, fill_color: Color,
		edge_color: Color, into: Array[Node2D] = _overlays) -> void:
	var overlay: Polygon2D = Polygon2D.new()
	overlay.position = map_to_local(cell)
	var center: Vector2 = map_to_surface(cell) - overlay.position
	overlay.polygon = PackedVector2Array([
		center + Vector2(0, -half.y), center + Vector2(half.x, 0),
		center + Vector2(0, half.y), center + Vector2(-half.x, 0)
	])
	overlay.color = fill_color
	var edge: Line2D = Line2D.new()
	edge.points = overlay.polygon
	edge.closed = true
	edge.width = EDGE_WIDTH
	edge.default_color = edge_color
	overlay.add_child(edge)
	# 색에만 기대지 않게 네 꼭짓점에 짧은 꺾쇠를 더한다(#556). 바닥 마름모 안쪽에만 그린다.
	var corner_color: Color = edge_color.lightened(0.45)
	corner_color.a = 1.0
	for index: int in range(4):
		var vertex: Vector2 = overlay.polygon[index]
		var mark: Line2D = Line2D.new()
		mark.points = PackedVector2Array([
			vertex.lerp(overlay.polygon[(index + 3) % 4], CORNER_LENGTH), vertex,
			vertex.lerp(overlay.polygon[(index + 1) % 4], CORNER_LENGTH)])
		mark.width = 1.0
		mark.default_color = corner_color
		overlay.add_child(mark)
	add_child(overlay)
	into.append(overlay)


## 행동 유닛이 선 칸의 윗면 마름모에 금색 테두리와 옅은 채움을 그린다(#516 1절).
## `appear`가 참이면 알파 0에서 나타나고, 거짓이면 진행 중인 나타남을 건드리지 않고 칸만 옮긴다. (-1, -1)이면 숨긴다.
func show_turn_tile(cell: Vector2i, appear: bool) -> void:
	if cell == Vector2i(-1, -1) or tile_set == null:
		if _turn_tile != null:
			if _turn_tile_tween != null and _turn_tile_tween.is_valid():
				_turn_tile_tween.kill()
			_turn_tile.modulate.a = 1.0
			_turn_tile.visible = false
		return
	var half: Vector2 = Vector2(tile_set.tile_size) / 2.0
	if _turn_tile == null:
		_turn_tile = Polygon2D.new()
		_turn_tile.color = Color(TURN_TILE_COLOR, TURN_TILE_FILL_ALPHA)
		var edge: Line2D = Line2D.new()
		edge.closed = true
		edge.width = 1.0
		edge.default_color = TURN_TILE_COLOR
		_turn_tile.add_child(edge)
		add_child(_turn_tile)
	_turn_tile.position = map_to_local(cell)
	var center: Vector2 = map_to_surface(cell) - _turn_tile.position
	_turn_tile.polygon = PackedVector2Array([
		center + Vector2(0, -half.y), center + Vector2(half.x, 0),
		center + Vector2(0, half.y), center + Vector2(-half.x, 0)
	])
	(_turn_tile.get_child(0) as Line2D).points = _turn_tile.polygon
	# 같은 칸의 위협·이동 면·장판·바닥 아이템 위, 유닛 아래에 둔다.
	move_child(_turn_tile, -1)
	var was_visible: bool = _turn_tile.visible
	_turn_tile.visible = true
	if appear:
		if _turn_tile_tween != null and _turn_tile_tween.is_valid():
			_turn_tile_tween.kill()
		_turn_tile.modulate.a = 0.0
		_turn_tile_tween = create_tween()
		_turn_tile_tween.tween_property(_turn_tile, "modulate:a", 1.0, CombatPresentation.duration(TURN_TILE_FADE_TIME))
	elif not was_visible:
		_turn_tile.modulate.a = 1.0


## 적의 위협 범위(#556). 이동 범위 아래에 옅은 붉은 면을 깔고, 범위의 바깥 둘레에만 선과 안쪽 톱니를 그린다.
## 칸 사이 선과 꼭짓점 표시가 없어 모양으로도 이동 범위와 구분된다.
func show_threat(cells: Array[Vector2i]) -> void:
	for pooled: ThreatCell in _threat_overlays + _threat_gaps:
		pooled.visible = false
	_threat_overlays.clear()
	_threat_gaps.clear()
	var inside: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		inside[cell] = true
	var gaps: Array[Vector2i] = _fill_threat_gaps(inside)
	var first_movement: int = _overlays[0].get_index() if not _overlays.is_empty() else -1
	var ledges: Dictionary[Vector2i, int] = {}
	var borders: Dictionary[Vector2i, int] = {}
	for cell: Vector2i in inside:
		borders[cell] = _threat_border(cell, inside, ledges)
	# 면 없이 선만 그리는 칸: 안으로 친 벽 칸과, 범위 앞을 막은 높은 땅의 모서리.
	for cell: Vector2i in ledges:
		if cell not in cells:
			gaps.append(cell)
	for cell: Vector2i in cells + gaps:
		var overlay: ThreatCell = _threat_pool.get(cell)
		if overlay == null:
			overlay = _new_threat_cell(cell)
			if first_movement >= 0:
				move_child(overlay, first_movement)
				first_movement += 1
		overlay.visible = true
		var fill: Color = Color(CombatUnit.ENEMY_COLOR, 0.0 if cell in gaps or not inside.has(cell) else THREAT_FILL_ALPHA)
		if overlay.color != fill:
			overlay.color = fill
		overlay.set_border(borders.get(cell, 0), ledges.get(cell, 0))
		(_threat_gaps if cell in gaps else _threat_overlays).append(overlay)
	# 이동 면이 없으면 위협 면이 맨 뒤에 붙으므로 발밑 칸을 다시 위로 올린다.
	if _turn_tile != null:
		move_child(_turn_tile, -1)


func _new_threat_cell(cell: Vector2i) -> ThreatCell:
	var overlay: ThreatCell = _new_edge_cell(cell)
	_threat_pool[cell] = overlay
	return overlay


func _new_edge_cell(cell: Vector2i) -> ThreatCell:
	var half: Vector2 = Vector2(tile_set.tile_size) / 2.0 if tile_set != null else Vector2.ZERO
	var overlay: ThreatCell = ThreatCell.new()
	overlay.position = map_to_local(cell)
	var center: Vector2 = map_to_surface(cell) - overlay.position
	overlay.polygon = PackedVector2Array([
		center + Vector2(0, -half.y), center + Vector2(half.x, 0),
		center + Vector2(0, half.y), center + Vector2(-half.x, 0)
	])
	add_child(overlay)
	return overlay


## 둘레를 따질 범위(inside)에서 설 수 없는 칸(집·벽·낭떠러지)을 정리한다. 맞닿은 덩어리마다, 옆의 바닥이 모두 범위 안이면
## 덩어리도 안으로 치고 아니면 밖으로 친다. 그래서 범위 안의 바위나 맵 가장자리의 나무 둘레에 토막 선이 생기지 않는다.
## 원래 범위에 없었지만 안으로 친 칸을 돌려준다. 그 칸도 바깥 변의 선을 그려야 둘레가 이어진다.
func _fill_threat_gaps(inside: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var added: Array[Vector2i] = []
	var left: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in grid.blocked_cells + grid.pits:
		left[cell] = true
	while not left.is_empty():
		var group: Array[Vector2i] = [left.keys()[0]]
		left.erase(group[0])
		var enclosed: bool = true
		var touches: bool = false
		var index: int = 0
		while index < group.size():
			for step: Vector2i in THREAT_SIDES:
				var near: Vector2i = group[index] + step
				if left.erase(near):
					group.append(near)
				elif grid.is_inside(near) and near not in group:
					touches = touches or inside.has(near)
					enclosed = enclosed and inside.has(near)
			index += 1
		for cell: Vector2i in group:
			if not (enclosed and touches):
				inside.erase(cell)
			elif not inside.has(cell):
				inside[cell] = true
				added.append(cell)
	return added


## cell의 네 변 중 범위의 바깥 둘레인 변의 비트. 비트 순서는 THREAT_SIDES다.
## 북쪽·서쪽 이웃이 이 칸의 높은 윗면에 가려 안 보이면(한 칸 뒤마다 높이 2) 그 너머 칸과 비교해, 높은 땅의 뒤쪽 둘레가 끊기지 않게 한다.
## 남쪽·동쪽에 범위 밖의 더 높은 땅이 있으면 이 칸 높이의 선은 그 땅에 가린다. 그 변은 ledges에 높은 칸의 변으로 옮겨 적는다.
## map_edge가 거짓이면 맵 가장자리 변은 뺀다.
func _threat_border(cell: Vector2i, inside: Dictionary[Vector2i, bool], ledges: Dictionary[Vector2i, int],
		map_edge: bool = true) -> int:
	var border: int = 0
	for side: int in range(THREAT_SIDES.size()):
		var step: Vector2i = THREAT_SIDES[side]
		var distance: int = 1
		while (step.x + step.y < 0 and inside.has(cell + step * distance)
				and grid.height_at(cell) - grid.height_at(cell + step * distance) >= distance * 2):
			distance += 1
		var near: Vector2i = cell + step * distance
		if inside.has(near) or (not map_edge and not grid.is_inside(near)):
			continue
		if step.x + step.y > 0 and grid.is_inside(near) and grid.height_at(near) > grid.height_at(cell):
			ledges[near] = ledges.get(near, 0) | 1 << (side + 2) % 4
		else:
			border |= 1 << side
	return border


## 바위가 굴러갈 길을 이동 경로와 같은 굵기의 띠로 그린다. 멈출 칸에 마름모를 두르고, 부딪힐 유닛의 칸은 빨간 마름모로 둘러싼다.
func show_rock_roll(origin: Vector2i, roll: CombatProps.RockRoll) -> void:
	_add_floor_path(origin, roll.cells, null, ROCK_PATH_COLOR, "RockPath")
	var hit_cells: Array[Vector2i] = []
	for unit: CombatUnit in roll.collisions:
		if unit.cell not in hit_cells:
			hit_cells.append(unit.cell)
	for cell: Vector2i in hit_cells:
		_add_hit_marker(cell, "RockHit")


## 부딪히는 칸을 두르는 빨간 마름모.
func _add_hit_marker(cell: Vector2i, marker_name: String) -> void:
	var marker: Node2D = Node2D.new()
	marker.name = marker_name
	marker.position = map_to_local(cell)
	var pixels: Dictionary[Vector2i, bool] = {}
	var surface: Vector2 = (map_to_surface(cell) - marker.position).round()
	_add_path_destination(surface, pixels)
	_add_path_destination(surface + Vector2.UP, pixels)
	_draw_floor_pixels(marker, pixels, ROCK_HIT_COLOR)
	add_child(marker, true)
	_overlays.append(marker)


## 지각 해일이 유닛마다 미는 길. 도착 칸에 잔상을 세우고, 막혀서 부딪히는 유닛은 멈추는 칸을 빨간 마름모로 두른다.
func show_wave_pushes(pushes: Array[CombatActions.WavePush]) -> void:
	for push: CombatActions.WavePush in pushes:
		if not push.path.is_empty():
			_add_floor_path(push.unit.cell, push.path, push.unit, ROCK_PATH_COLOR, "WavePath")
		if push.collided:
			_add_hit_marker(push.unit.cell if push.path.is_empty() else push.path[-1], "WaveHit")


func show_grounds(grounds: Array[CombatGrounds.Ground]) -> void:
	for marker: Node2D in _ground_markers:
		marker.free()
	_ground_markers.clear()
	_show_poured(grounds)
	_storm_sprites.clear()
	var pits: Array[Dictionary] = _sand_areas(grounds, "antlion")
	var storms: Array[Dictionary] = _sand_areas(grounds, "sandstorm")
	_show_hazards(grounds, pits + storms)
	# 나중에 옮긴 그림이 더 아래로 간다. 그래서 폭풍의 바람결이 구덩이 위에 보인다.
	_show_storms(storms, pits)
	_show_antlions(pits)
	set_process(not _storm_sprites.is_empty())


## 물병이 만든 물 칸은 맵의 물 칸과 같은 바닥으로 바꿔 그리고, 사라지면 원래 바닥으로 되돌린다.
func _show_poured(grounds: Array[CombatGrounds.Ground]) -> void:
	var poured: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in grounds:
		if ground.kind == "water":
			poured.append(ground.cell)
	if poured == _poured_cells:
		return
	var changed: Array[Vector2i] = _poured_cells + poured
	_poured_cells = poured
	for cell: Vector2i in changed:
		set_cell(cell, get_cell_source_id(cell), Vector2i(ground_column(_material_of(cell, _stage), cell), 0))
	# 물가의 풀도 바뀐 바닥에 맞춘다.
	for marker: Node2D in _grass_fringes:
		marker.free()
	_grass_fringes.clear()
	_show_grass_fringes(_stage)


## 불·독안개·기름도 칸 전체를 덮는 바닥 그림이다. 맞닿은 독안개와 기름은 한 덩이로 이어진다. 남은 턴은 칸 앞쪽 모서리에 점으로 센다.
func _show_hazards(grounds: Array[CombatGrounds.Ground], sand: Array[Dictionary]) -> void:
	var turns: Dictionary[Vector2i, Dictionary] = hazard_turns(grounds)
	_hazard_cells.assign(turns.keys())
	for ground: CombatGrounds.Ground in grounds:
		if ground.kind in CombatGrounds.SAND_KINDS and ground.cell not in _hazard_cells:
			_hazard_cells.append(ground.cell)
	for cell: Vector2i in turns:
		# 뒤에 옮긴 그림이 더 아래로 간다. 그래서 기름, 불, 독안개 순서로 쌓인다.
		for kind: String in ["fog", "burn", "oil"]:
			if not turns[cell].has(kind):
				continue
			var sprite: Sprite2D = _add_ground_sprite("Hazard", cell, CombatGroundArt.HAZARDS)
			sprite.set_meta("kind", kind)
			sprite.region_enabled = true
			sprite.region_filter_clip_enabled = true
			# 높이가 달라도 잇는다. 불이 이어진 기름 칸을 높이와 상관없이 함께 태우기 때문이다.
			var joined: Callable = func(near: Vector2i) -> bool: return turns.has(near) and turns[near].has(kind)
			var over_pit: bool = sand.any(func(area: Dictionary) -> bool: return area.has(cell))
			var thin: bool = kind == "fog" and (turns[cell].size() > 1 or over_pit)
			sprite.region_rect = CombatGroundArt.hazard_region(kind, cell, CombatGroundArt.ground_links(cell, joined), thin)
			move_child(sprite.get_parent(), _grass_fringes.size())
	for cell: Vector2i in _pip_turns(grounds, turns):
		_add_turn_pips(cell, turns[cell])


## 불·독안개·기름은 칸마다, 모래 장판은 화면에서 가장 앞쪽 칸 하나에만 남은 턴을 센다. turns에 모래의 몫을 더해 돌려준다.
func _pip_turns(grounds: Array[CombatGrounds.Ground], turns: Dictionary[Vector2i, Dictionary]) -> Dictionary[Vector2i, Dictionary]:
	var fronts: Dictionary[String, CombatGrounds.Ground] = {}
	for ground: CombatGrounds.Ground in grounds:
		if ground.kind not in CombatGrounds.SAND_KINDS or ground.turns() <= 0:
			continue
		var area: String = "%s:%d" % [ground.kind, ground.source.get_instance_id()]
		var front: CombatGrounds.Ground = fronts.get(area)
		if front == null or ground.cell.x + ground.cell.y > front.cell.x + front.cell.y:
			fronts[area] = ground
	for front: CombatGrounds.Ground in fronts.values():
		turns.get_or_add(front.cell, {})[front.kind] = front.turns()
	return turns


## 칸마다 장판 종류와 남은 턴. 겹친 독안개는 하나로 치고 가장 오래 남는 기록을 센다.
static func hazard_turns(grounds: Array[CombatGrounds.Ground]) -> Dictionary[Vector2i, Dictionary]:
	var turns: Dictionary[Vector2i, Dictionary] = {}
	for ground: CombatGrounds.Ground in grounds:
		if ground.kind == "water" or CombatGroundArt.HAZARD_ROWS.has(ground.kind):
			var kinds: Dictionary = turns.get_or_add(ground.cell, {})
			kinds[ground.kind] = maxi(kinds.get(ground.kind, 0), ground.turns_left)
	return turns


## 종류마다 한 줄씩, 남은 턴만큼 점을 찍는다. 바닥 그림 위에서도 보이게 어두운 테두리를 두른다.
func _add_turn_pips(cell: Vector2i, kinds: Dictionary) -> void:
	var marker: Node2D = Node2D.new()
	marker.name = "GroundTurns"
	marker.position = map_to_local(cell)
	var bottom: Vector2 = (map_to_surface(cell) - marker.position).round() + Vector2(0, tile_set.tile_size.y / 2.0 - 5.0)
	marker.draw.connect(func() -> void:
		var row: int = 0
		for kind: String in GROUND_COLORS:
			if not kinds.has(kind):
				continue
			var count: int = kinds[kind]
			var width: float = count * PIP_STEP + 1.0
			var at: Vector2 = Vector2(bottom.x - floorf(width / 2.0), bottom.y - row * PIP_STEP)
			marker.draw_rect(Rect2(at, Vector2(width, PIP_STEP + 1.0)), CombatUnit.OUTLINE_COLOR)
			for index: int in range(count):
				marker.draw_rect(Rect2(at + Vector2(1.0 + index * PIP_STEP, 1.0), Vector2.ONE * (PIP_STEP - 1.0)), GROUND_COLORS[kind])
			row += 1)
	add_child(marker)
	_ground_markers.append(marker)


## 개미지옥이나 모래폭풍마다 그릴 칸과 그 칸에 쓸 조각. 시전자마다 3×3 전체가 하나로 이어지고, 막힌 칸의 나무나 상자는 그 위에 선다.
func _sand_areas(grounds: Array[CombatGrounds.Ground], kind: String) -> Array[Dictionary]:
	var cells_by_source: Dictionary[CombatUnit, Array] = {}
	for ground: CombatGrounds.Ground in grounds:
		if ground.kind == kind:
			if not cells_by_source.has(ground.source):
				cells_by_source[ground.source] = [] as Array[Vector2i]
			cells_by_source[ground.source].append(ground.cell)
	var pits: Array[Dictionary] = []
	for source: CombatUnit in cells_by_source:
		var cells: Array[Vector2i] = cells_by_source[source]
		var center: Vector2i = CombatGroundArt.antlion_center(cells, grid)
		var pieces: Dictionary[Vector2i, Rect2] = {}
		for cell: Vector2i in CombatGroundArt.antlion_drawn(cells, center, grid):
			pieces[cell] = CombatGroundArt.antlion_region(cell, center)
		pits.append(pieces)
	return pits


## 개미지옥은 칸 전체를 덮는 바닥 그림이다.
func _show_antlions(pits: Array[Dictionary]) -> void:
	for pit: Dictionary in pits:
		for cell: Vector2i in pit:
			var sprite: Sprite2D = _add_ground_sprite("Antlion", cell, CombatGroundArt.ANTLION_PIT)
			sprite.region_enabled = true
			sprite.region_filter_clip_enabled = true
			sprite.region_rect = pit[cell]
			# 바닥 그림이므로 같은 칸의 높이 선·이동·사거리·위협 표시가 그 위에 보이게 맨 아래로 보낸다. 가장자리 풀만 덮는다.
			move_child(sprite.get_parent(), _grass_fringes.size())


## 모래폭풍도 바닥 그림이고 바람결이 돈다. 구덩이가 있는 칸은 바닥 모래를 빼고 바람결만 그려 아래가 비친다.
func _show_storms(storms: Array[Dictionary], pits: Array[Dictionary]) -> void:
	for storm: Dictionary in storms:
		for cell: Vector2i in storm:
			var sprite: Sprite2D = _add_ground_sprite("Sandstorm", cell, CombatGroundArt.SANDSTORM)
			var over_pit: bool = pits.any(func(pit: Dictionary) -> bool: return pit.has(cell))
			sprite.region_enabled = true
			sprite.region_filter_clip_enabled = true
			sprite.set_meta("storm_region", CombatGroundArt.storm_region(storm[cell], over_pit))
			_storm_sprites.append(sprite)
			move_child(sprite.get_parent(), _grass_fringes.size())
	_turn_storms()


func _process(delta: float) -> void:
	_storm_time += delta
	_turn_storms()


func _turn_storms() -> void:
	var frame: int = int(_storm_time * STORM_FPS) % CombatGroundArt.STORM_FRAMES
	for sprite: Sprite2D in _storm_sprites:
		var region: Rect2 = sprite.get_meta("storm_region")
		region.position.y += frame * CombatGroundArt.TILE.y
		sprite.region_rect = region


## 원본은 64×32 실제 픽셀 마름모이고 논리 바닥은 32×16이다.
func _add_ground_sprite(marker_name: String, cell: Vector2i, texture: Texture2D) -> Sprite2D:
	var marker: Node2D = Node2D.new()
	marker.name = marker_name
	marker.position = map_to_local(cell)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = texture
	sprite.position = map_to_surface(cell) - marker.position
	sprite.scale = Vector2.ONE * 0.5
	sprite.material = preload("res://scenes/combat/art/pixel_art.tres")
	marker.add_child(sprite)
	add_child(marker)
	_ground_markers.append(marker)
	return sprite


## 상자에서 떨어진 아이템을 칸 위에 종류별 아이콘으로 보인다. 물체가 아니라 판정에 쓰지 않는다 (환경요소 3-4).
func show_floor_loot(drops: Dictionary[Vector2i, Dictionary], loot: CombatLoot = null) -> void:
	for marker: Node2D in _loot_markers:
		marker.free()
	_loot_markers.clear()
	for cell: Vector2i in drops:
		var item: Dictionary = drops[cell]
		var path: String = loot.icon_path(item) if loot != null else ""
		if path.is_empty():
			continue
		var marker: Node2D = Node2D.new()
		marker.name = "FloorLoot"
		marker.position = map_to_local(cell)
		marker.set_meta("cell", cell)
		marker.set_meta("item", item)
		var center: Vector2 = map_to_surface(cell) - marker.position + Vector2(0, -3)
		marker.draw.connect(func() -> void:
			marker.draw_circle(center, 6.5, Color(Color("161a22"), 0.75))
			marker.draw_arc(center, 6.5, 0.0, TAU, 20, Color("e5a952"), 1.0))
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = "Icon"
		sprite.texture = load(path) as Texture2D
		sprite.position = center
		sprite.scale = Vector2.ONE * 0.22
		sprite.material = preload("res://scenes/combat/art/pixel_art.tres")
		marker.add_child(sprite)
		add_child(marker)
		_loot_markers.append(marker)


func prop_at_point(point: Vector2) -> CombatGrid.Prop:
	var cell: Vector2i = surface_to_map(point)
	if cell == Vector2i(-1, -1):
		return null
	for marker: Node2D in _prop_markers:
		var prop: CombatGrid.Prop = marker.get_meta("prop") as CombatGrid.Prop
		if prop.cell == cell:
			return prop
	return null


## 깎인 상자와 바위벽은 금 간 그림(`<종류>_cracked.png`)으로 그린다.
static func _prop_art(prop: CombatGrid.Prop) -> String:
	return prop.kind + "_cracked" if prop.kind in ["crate", "rock_wall"] and prop.hit_points < prop.max_hit_points else prop.kind


## prop이 화면에서 서 있는 발밑과 그림 꼭대기의 자리. 그려져 있지 않으면 비어 있다. 겨눈 물체의 이름표가 따라간다.
func prop_ends(prop: CombatGrid.Prop) -> PackedVector2Array:
	var marker: Node2D = prop_marker(prop)
	if marker == null:
		return []
	var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
	var top: float = sprite.offset.y + art_image(sprite.texture).get_used_rect().position.y
	var canvas: Transform2D = sprite.get_global_transform_with_canvas()
	return [canvas * Vector2.ZERO, canvas * Vector2(0, top)]


## prop을 그린 노드(자식 `Sprite`가 그림). 다시 그릴 때마다 새로 만들어지므로 보관하지 않는다.
func prop_marker(prop: CombatGrid.Prop) -> Node2D:
	for marker: Node2D in _prop_markers:
		if marker.get_meta("prop") == prop:
			return marker
	return null


func _art_marker(cell: Vector2i, id: String, foot: float = INF) -> Node2D:
	var resolved_foot: float = art_foot_offset(id) if is_inf(foot) else foot
	var marker: Node2D = Node2D.new()
	marker.position = map_to_local(cell)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = load(act_art_path("props/%s.png" % id, art_act)) as Texture2D
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() / 2.0, -sprite.texture.get_height() + 8)
	sprite.scale = Vector2.ONE * 0.5
	sprite.material = preload("res://scenes/combat/art/pixel_art.tres")
	sprite.position = map_to_surface(cell) - marker.position + Vector2(0, resolved_foot)
	marker.add_child(sprite)
	return marker


func _art_contains(marker: Node2D, point: Vector2) -> bool:
	var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
	var pixel: Vector2i = Vector2i((sprite.to_local(to_global(point)) - sprite.offset).floor())
	var image: Image = art_image(sprite.texture)
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).a > 0.0


static func art_image(texture: Texture2D) -> Image:
	if not _art_images.has(texture):
		_art_images[texture] = texture.get_image()
	return _art_images[texture]


func clear_aim() -> void:
	if _aim_view != null:
		_aim_view.clear()
	for mark: Node2D in _aim_marks:
		mark.free()
	_aim_marks.clear()
	_aim_focus.clear()


## 쏘아도 막히는 것을 겨눴을 때(#358). start는 쏘는 손, aimed는 겨눈 것의 몸이고 그 사이의 hit(0~1)에서 막힌다. 막는 것이 선 칸을 붉게 두르고 그 앞까지 점줄을 잇는다.
## units는 점줄이 덮지 않을 유닛들이다.
func show_blocked_aim(start: Vector2, aimed: Vector2, hit: float, cells: Array[Vector2i], units: Array) -> void:
	var view: CombatAimView = _ensure_aim_view()
	view.units = units
	var centers: Array[Vector2] = []
	for cell: Vector2i in cells:
		_mark_aim_cell(cell, Color(CombatAimView.DANGER_COLOR, 0.2), Color(CombatAimView.DANGER_COLOR, 0.95))
		centers.append(map_to_surface(cell))
	view.block(start, start.lerp(aimed, clampf(hit, 0.0, 1.0)), centers)
	_aim_focus = [start, aimed]


## 맞힐 수 있는 칸을 겨눴을 때 그 칸을 칠한다. 줄은 긋지 않는다.
func show_clear_aim(cell: Vector2i) -> void:
	_aim_focus = [map_to_surface(cell), map_to_surface(cell) - Vector2(0, tile_set.tile_size.y)]
	_mark_aim_cell(cell, STAND_TARGET_COLOR, Color(REACH_OUTLINE_COLOR, 1.0))


## 겨눈 유닛의 머리 위(top)에 겹화살표를 띄운다.
func mark_target(top: Vector2) -> void:
	_ensure_aim_view().mark_above(top)


## 겨눈 것이 있는 줄(화면 자리): 짚은 칸에서 그 위 몸까지, 막혔으면 쏘는 손에서 겨눈 것의 몸까지다. 없으면 비어 있다.
func aim_focus_on_screen() -> PackedVector2Array:
	return get_global_transform_with_canvas() * _aim_focus


## 적 궁수가 노리는 아군의 발밑 칸. (-1, -1)이면 지운다.
func show_enemy_aim(cell: Vector2i) -> void:
	for mark: Node2D in _enemy_aim_marks:
		mark.free()
	_enemy_aim_marks.clear()
	if cell != Vector2i(-1, -1):
		_add_tile_overlay(cell, Vector2(tile_set.tile_size) / 2.0, Color(CombatAimView.DANGER_COLOR, 0.42), CombatAimView.DANGER_COLOR, _enemy_aim_marks)


func _ensure_aim_view() -> CombatAimView:
	if _aim_view == null:
		_aim_view = CombatAimView.new()
		add_child(_aim_view)
	return _aim_view


func _mark_aim_cell(cell: Vector2i, fill_color: Color, edge_color: Color) -> void:
	_add_tile_overlay(cell, Vector2(tile_set.tile_size) / 2.0, fill_color, edge_color, _aim_marks)


## 환경 오브젝트를 다시 그린다. preview는 겨눈 물체이고 금색 윤곽을 두른다. 남은 내구도 숫자는 HUD의 이름표가 보인다.
func show_props(props: Array[CombatGrid.Prop], preview: CombatGrid.Prop = null,
		blocked_props: Array[CombatGrid.Prop] = []) -> void:
	for marker: Node2D in _prop_markers:
		marker.free()
	_prop_markers.clear()
	for prop: CombatGrid.Prop in props:
		var marker: Node2D = _art_marker(prop.cell, _prop_art(prop), art_foot_offset(prop.kind))
		marker.set_meta("prop", prop)
		var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
		if prop in blocked_props:
			sprite.modulate = Color("8a939b")
		if prop == preview:
			var outline: Sprite2D = sprite.duplicate() as Sprite2D
			outline.name = "Outline"
			outline.z_index = 1
			var material: ShaderMaterial = ShaderMaterial.new()
			material.shader = preload("res://scenes/combat/art/unit_outline.gdshader")
			material.set_shader_parameter("outline_color", Color("f4cf69"))
			outline.material = material
			marker.add_child(outline)
		add_child(marker)
		_prop_markers.append(marker)
		if _prop_sinks.has(prop):
			_apply_prop_sink(marker, prop)
		if prop == _animating_prop:
			marker.hide()


## 이웃과 높이가 다른 윗면 가장자리를 칸마다 표시한다(#392). 판정·좌표에는 쓰지 않는다.
## 뒤쪽 내리막은 높이 단위마다 어두운 선과 밝은 선 한 쌍(차2 이상은 두 쌍), 앞쪽 내리막은 밝은 윗면 끝선,
## 뒤쪽 높은 이웃의 발치는 접지 그림자다. 맵 밖·낭떠러지 이웃은 기존 표시를 그대로 둔다.
func _show_height_edges() -> void:
	for cell: Vector2i in get_used_cells():
		var edges: Array[int] = [0, 0, 0, 0]
		for direction: Vector2i in CombatGrid.bordering_cells(Vector2i.ZERO):
			var neighbor: Vector2i = cell + direction
			if not grid.is_floor(neighbor):
				continue
			var delta: Vector2 = map_to_local(neighbor) - map_to_local(cell)
			var edge: int = (EDGE_FRONT if delta.y > 0 else 0) + (1 if delta.x > 0 else 0)
			var step: int = clampi(grid.height_at(cell) - grid.height_at(neighbor), -2, 2)
			# 앞쪽 이웃이 더 높으면 그 윗면이 이 가장자리를 덮는다.
			edges[edge] = step if step > 0 or edge < EDGE_FRONT else 0
		if edges == [0, 0, 0, 0]:
			continue
		var key: String = str(tile_set.tile_size, edges)
		if not _edge_textures.has(key):
			_edge_textures[key] = _height_edge_texture(edges)
		var marker: Node2D = Node2D.new()
		marker.name = "HeightEdge"
		marker.position = map_to_local(cell)
		marker.set_meta("edges", edges)
		var sprite: Sprite2D = Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture = _edge_textures[key]
		sprite.scale = Vector2.ONE * 0.5
		sprite.material = preload("res://scenes/combat/art/pixel_art.tres")
		sprite.position = map_to_surface(cell) - marker.position
		marker.add_child(sprite)
		add_child(marker)
		_height_edges.append(marker)


## 길·석재·물 칸의 가장자리에 옆 풀 칸의 풀을 조금 덮어 경계를 들쭉날쭉하게 한다. 높이가 같은 이웃만 잇는다.
## 바닥에 붙은 그림이라 다른 표시보다 먼저(아래에) 그린다. 판정·좌표에는 쓰지 않는다.
func _show_grass_fringes(stage: CombatStage) -> void:
	var sheet: Texture2D = load(act_art_path("terrain/grass_fringe.png", art_act)) as Texture2D
	for cell: Vector2i in get_used_cells():
		if _material_of(cell, stage) == GRASS_COLUMN:
			continue
		for direction: Vector2i in CombatGrid.bordering_cells(Vector2i.ZERO):
			var neighbor: Vector2i = cell + direction
			if not grid.is_floor(neighbor) or _material_of(neighbor, stage) != GRASS_COLUMN \
					or grid.height_at(neighbor) != grid.height_at(cell):
				continue
			var delta: Vector2 = map_to_local(neighbor) - map_to_local(cell)
			var marker: Node2D = Node2D.new()
			marker.name = "GrassFringe"
			marker.position = map_to_local(cell)
			var sprite: Sprite2D = make_grass_fringe(sheet, cell, delta, tile_set.tile_size)
			sprite.material = preload("res://scenes/combat/art/pixel_art.tres")
			sprite.position = map_to_surface(cell) - marker.position
			marker.add_child(sprite)
			add_child(marker)
			move_child(marker, 0)
			_grass_fringes.append(marker)


## 칸의 한 변에 덮는 풀 그림. delta는 풀이 있는 옆 칸 쪽이다. 맵 바깥 풍경도 쓴다.
static func make_grass_fringe(sheet: Texture2D, cell: Vector2i, delta: Vector2, tile_size: Vector2i) -> Sprite2D:
	var edge: int = (EDGE_FRONT if delta.y > 0 else 0) + (1 if delta.x > 0 else 0)
	var size: Vector2 = tile_size * 2
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = sheet
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = Rect2(Vector2((_cell_bit(cell, 3) * 4 + edge) * size.x, 0), size)
	sprite.scale = Vector2.ONE * 0.5
	return sprite


## edges는 왼쪽 위·오른쪽 위·왼쪽 아래·오른쪽 아래 가장자리의 높이 차(-2..2)다.
## 바닥 원본과 같은 두 배 밀도 마름모에 그려 정수 배율과 sharp bilinear에서 도트 격자를 따른다.
func _height_edge_texture(edges: Array[int]) -> Texture2D:
	var size: Vector2i = tile_set.tile_size * 2
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var slope: int = size.x / size.y
	for y: int in range(size.y):
		var front: bool = y >= size.y / 2
		var row: int = size.y - 1 - y if front else y
		for x: int in range(size.x):
			var right: bool = x >= size.x / 2
			var inset: int = (size.x / 2 + slope * row - x) if right else (x - (size.x / 2 - 1 - slope * row))
			if inset < 0:
				continue
			# 가장자리에서 안쪽으로 센 도트 줄. 2:1 마름모라 한 줄은 가로 slope 도트다.
			var band: int = inset / slope
			var step: int = edges[(EDGE_FRONT if front else 0) + (1 if right else 0)]
			if step > 0 and front and band == 0:
				image.set_pixel(x, y, EDGE_LIGHT)
			elif step > 0 and not front and band < step * 2:
				image.set_pixel(x, y, EDGE_DARK if band % 2 == 0 else EDGE_LIGHT)
			elif step < 0 and band < 1 - step:
				image.set_pixel(x, y, Color(EDGE_DARK, EDGE_CONTACT_ALPHA * (1.0 - band / (1.0 - step))))
	return ImageTexture.create_from_image(image)


func _add_height_source(height: int) -> int:
	var size: Vector2i = tile_set.tile_size * 2
	var rise: int = height * size.y / 2
	var foundation: int = 16 if height >= 0 else 0
	var floor_texture: Texture2D = (tile_set.get_source(0) as TileSetAtlasSource).texture
	var wall_texture: Texture2D = load(act_art_path("terrain/wall.png", art_act)) as Texture2D
	var key: String = str(floor_texture.resource_path if floor_texture.resource_path else floor_texture.get_instance_id(),
			wall_texture.resource_path, size, height)
	if not _height_art.has(key):
		var lip_texture: Texture2D = load(act_art_path("terrain/grass_lip.png", art_act)) as Texture2D
		_height_art[key] = _height_art_for(floor_texture, wall_texture, lip_texture, size, rise, foundation)
	var art: Array = _height_art[key]
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.use_texture_padding = false
	source.texture_region_size = Vector2i(size.x, art[2]) / 2
	source.texture = art[1]
	for index: int in range(FLOOR_COLUMNS):
		source.create_tile(Vector2i(index, 0))
		source.get_tile_data(Vector2i(index, 0), 0).material = art[0]
		source.get_tile_data(Vector2i(index, 0), 0).texture_origin = Vector2i(0, roundi((rise - foundation) / 4.0))
		source.get_tile_data(Vector2i(index, 0), 0).y_sort_origin = -1
	return tile_set.add_source(source)


## 높이 하나의 벽 옆면을 칠한 그림에서 타일 재질과 축소 텍스처를 만든다. [재질, 텍스처, 그림 높이]를 돌려준다.
static func _height_art_for(floor_texture: Texture2D, wall_texture: Texture2D, lip_texture: Texture2D, size: Vector2i, rise: int,
		foundation: int) -> Array:
	var floor_image: Image = floor_texture.get_image()
	floor_image.convert(Image.FORMAT_RGBA8)
	# 옆면은 재질과 상관없이 같으므로 한 번만 칠해 열마다 옮긴다. 풀 칸만 풀이 옆면 위로 늘어진다.
	var bare: Image = _side_art(wall_texture.get_image(), null, size, rise, foundation)
	var grassy: Image = _side_art(wall_texture.get_image(), lip_texture.get_image(), size, rise, foundation)
	var image: Image = Image.create(size.x * FLOOR_COLUMNS, bare.get_height(), false, Image.FORMAT_RGBA8)
	for index: int in range(FLOOR_COLUMNS):
		image.blit_rect(grassy if index < PATH_COLUMN else bare, Rect2i(Vector2i.ZERO, bare.get_size()), Vector2i(index * size.x, 0))
	image.blend_rect(floor_image, Rect2i(Vector2i.ZERO, Vector2i(size.x * FLOOR_COLUMNS, size.y)), Vector2i(0, maxi(-rise, 0)))
	var detail: ShaderMaterial = ShaderMaterial.new()
	detail.shader = preload("res://scenes/combat/art/terrain_detail.gdshader")
	detail.set_shader_parameter("detail_texture", ImageTexture.create_from_image(image))
	detail.set_shader_parameter("water_column", float(WATER_COLUMN))
	detail.set_shader_parameter("surface_top", float(maxi(-rise, 0)))
	var proxy: Image = image.duplicate()
	proxy.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_NEAREST)
	return [detail, ImageTexture.create_from_image(proxy), image.get_height()]


## 칸 하나의 두 옆면. 벽 그림을 윗변에서 내려온 깊이로 읽어 돌 줄이 기운 윗변과 나란하다.
static func _side_art(wall: Image, lip: Image, size: Vector2i, rise: int, foundation: int) -> Image:
	var image: Image = Image.create(size.x, size.y + absi(rise) + foundation, false, Image.FORMAT_RGBA8)
	var center: Vector2 = Vector2(size.x / 2.0, size.y / 2.0 + maxi(-rise, 0))
	var bottom: Vector2 = center + Vector2(0, rise + foundation)
	for direction: int in [-1, 1]:
		var side: PackedVector2Array = [
			center + Vector2(direction * size.x / 2.0, 0), center + Vector2(0, size.y / 2.0),
			bottom + Vector2(0, size.y / 2.0), bottom + Vector2(direction * size.x / 2.0, 0)]
		for y: int in range(image.get_height()):
			for x: int in range(size.x):
				if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), side):
					continue
				var top: float = center.y + size.y / 2.0 - absf(x + 0.5 - center.x) * 0.5
				var depth: int = maxi(0, int(y + 0.5 - top))
				var color: Color = wall.get_pixel(x % wall.get_width(), depth % wall.get_height())
				color = color.darkened((SIDE_SHADE_RIGHT if direction > 0 else SIDE_SHADE_LEFT) + minf(depth * 0.003, 0.12))
				if lip != null and depth < lip.get_height() and lip.get_pixel(x % lip.get_width(), depth).a > 0.0:
					color = lip.get_pixel(x % lip.get_width(), depth).darkened(SIDE_SHADE_LEFT if direction > 0 else 0.0)
				# 맵 아래 기초면은 바깥 색으로 사라진다(#961). 안쪽 칸의 기초면은 앞 칸이 덮는다.
				if foundation > 0 and depth >= rise:
					color = color.lerp(OUTER_COLOR, float(depth - rise + 1) / foundation)
				image.set_pixel(x, y, color)
	return image


## 경로를 칸마다 조각 하나로 바닥에 그린다. 조각은 그 칸 위치에 두어 유닛과 함께 y 정렬된다.
## 도착 칸 조각은 이름이 MovementPath이고 칸 테두리와 유닛 잔상을 함께 그린다.
func _add_floor_path(origin: Vector2i, path: Array[Vector2i], ghost: CombatUnit,
		color: Color = PATH_COLOR, piece_name: String = "MovementPath") -> void:
	var cells: Array[Vector2i] = [origin]
	cells.append_array(path)
	var last: int = cells.size() - 1
	for k: int in range(cells.size()):
		var cell: Vector2i = cells[k]
		var piece: Node2D = Node2D.new()
		piece.name = piece_name if k == last else "%sStep%d" % [piece_name, k]
		piece.position = map_to_local(cell)
		var surface: Vector2 = (map_to_surface(cell) - piece.position).round()
		var pixels: Dictionary[Vector2i, bool] = {}
		var neighbours: Array[Vector2i] = []
		if k > 0:
			neighbours.append(cells[k - 1])
		if k < last:
			neighbours.append(cells[k + 1])
		for nb: Vector2i in neighbours:
			_add_path_segment(cell, nb, surface, PATH_START if k == 0 else 0.0, pixels)
		if k == last:
			_add_path_destination(surface, pixels)
			if ghost != null:
				piece.add_child(_path_ghost(ghost, surface))
		_draw_floor_pixels(piece, pixels, color)
		add_child(piece)
		_overlays.append(piece)


## 바닥 표시의 점들을 color로 찍고 아래에 어두운 줄을 받친다.
func _draw_floor_pixels(piece: Node2D, pixels: Dictionary[Vector2i, bool], color: Color) -> void:
	piece.draw.connect(func() -> void:
		for p: Vector2i in pixels:
			var below: Vector2i = p + Vector2i.DOWN
			if not pixels.has(below):
				piece.draw_rect(Rect2(Vector2(below), Vector2.ONE), PATH_EDGE_COLOR)
		for p: Vector2i in pixels:
			piece.draw_rect(Rect2(Vector2(p), Vector2.ONE), color))


## cell에서 이웃 칸 경계까지의 반 칸 띠. 이웃이 낮고 벽면이 보이면(이웃이 화면 앞쪽) 벽을 비스듬히
## 내려가는 경사를 이 칸 조각에 그리고, 이웃이 높으면 그쪽 경사가 닿는 곳에서 띠를 멈춘다.
func _add_path_segment(cell: Vector2i, nb: Vector2i, surface: Vector2, start: float,
		pixels: Dictionary[Vector2i, bool]) -> void:
	var u: Vector2 = map_to_local(nb) - map_to_local(cell)
	# 격자에서 걷는 방향과 직각인 벡터를 화면으로 옮긴 것. 대각선 걸음도 띠의 굵기가 같게 길이를 1칸으로 맞춘다.
	var side: Vector2i = Vector2i(cell.y - nb.y, nb.x - cell.x)
	var v: Vector2 = (map_to_local(cell + side) - map_to_local(cell)) / Vector2(side).length()
	var w: float = PATH_HALF_WIDTH
	var here_h: int = _height_of(cell)
	var there_h: int = _height_of(nb)
	var end: float = 0.5
	if there_h > here_h and u.y <= 0.0:
		end = 0.5 - PATH_RAMP
	_raster_polygon(PackedVector2Array([
		surface + u * start + v * w, surface + u * end + v * w,
		surface + u * end - v * w, surface + u * start - v * w]), pixels)
	if there_h > here_h and u.y <= 0.0:
		# 경사는 앞쪽 낮은 칸 조각이 그린다. 뒤쪽 높은 칸 조각은 앞 칸 바닥보다 먼저 그려져 경사 끝이 가려진다.
		var top: Vector2 = (map_to_surface(nb) - map_to_local(cell)).round() - u * 0.5
		var bottom: Vector2 = surface + u * end
		_raster_polygon(PackedVector2Array([
			top + v * w, bottom + v * w, bottom - v * w, top - v * w]), pixels)


func _add_path_destination(surface: Vector2, pixels: Dictionary[Vector2i, bool]) -> void:
	var half: Vector2 = Vector2(tile_set.tile_size) / 2.0
	var ring: Array[Vector2i] = [
		Vector2i(surface + Vector2(0, -half.y + PATH_DEST_INSET / 2.0)),
		Vector2i(surface + Vector2(half.x - PATH_DEST_INSET, 0)),
		Vector2i(surface + Vector2(0, half.y - PATH_DEST_INSET / 2.0)),
		Vector2i(surface + Vector2(-half.x + PATH_DEST_INSET, 0))]
	for i: int in range(ring.size()):
		_raster_line(ring[i], ring[(i + 1) % ring.size()], pixels)


## 도착 칸에 선 모습. 유닛 스프라이트와 같은 프레임·재질·기준점·배율로 반투명하게 세운다.
func _path_ghost(unit: CombatUnit, surface: Vector2) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.name = "Ghost"
	sprite.texture = unit.current_frame_texture()
	sprite.material = unit.art_material()
	sprite.centered = false
	sprite.offset = -CombatUnit.SPRITE_PIVOT
	sprite.scale = Vector2.ONE * CombatUnit.SPRITE_SCALE
	sprite.position = surface
	sprite.modulate = Color(1, 1, 1, PATH_GHOST_ALPHA)
	return sprite


func _height_of(cell: Vector2i) -> int:
	return grid.height_at(cell) if grid != null else 0


## 안티앨리어싱 없이 텍셀 단위로 선을 찍는다(브레젠험).
static func _raster_line(a: Vector2i, b: Vector2i, pixels: Dictionary[Vector2i, bool]) -> void:
	var dx: int = absi(b.x - a.x)
	var dy: int = -absi(b.y - a.y)
	var sx: int = 1 if a.x < b.x else -1
	var sy: int = 1 if a.y < b.y else -1
	var err: int = dx + dy
	var p: Vector2i = a
	while true:
		pixels[p] = true
		if p == b:
			break
		var e2: int = 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy


## 텍셀 중심이 다각형 안에 있는 칸만 찍는다.
static func _raster_polygon(poly: PackedVector2Array, pixels: Dictionary[Vector2i, bool]) -> void:
	var r: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for pt: Vector2 in poly:
		r = r.expand(pt)
	for y: int in range(floori(r.position.y), ceili(r.end.y) + 1):
		for x: int in range(floori(r.position.x), ceili(r.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				pixels[Vector2i(x, y)] = true


## 위협 범위 한 칸(#556): 옅은 면과, 범위의 바깥 둘레인 변의 선·안쪽 띠·톱니.
class ThreatCell extends Polygon2D:
	const LINE_WIDTH: float = 1.5
	const LINE_ALPHA: float = 0.95
	const BAND_ALPHA: float = 0.22
	const BAND_DEPTH: float = 0.2
	const TOOTH_DEPTH: float = 0.34
	const TOOTH_HALF_WIDTH: float = 2.0
	var border: int = 0
	## 이 칸은 범위 밖이고, 뒤의 낮은 칸이 범위 안인 변. 선만 긋는다.
	var ledge: int = 0
	## 참이면 바깥 변에 선만 긋고 안쪽 띠와 톱니는 그리지 않는다(이동한 뒤 닿는 범위의 외곽선).
	var line_only: bool = false

	func set_border(sides: int, ledge_sides: int) -> void:
		if sides != border or ledge_sides != ledge:
			border = sides
			ledge = ledge_sides
			queue_redraw()

	func _draw() -> void:
		var center: Vector2 = (polygon[0] + polygon[2]) / 2.0
		var line_color: Color = Color(color, LINE_ALPHA)
		for side: int in range(4):
			var from: Vector2 = polygon[side]
			var to: Vector2 = polygon[(side + 1) % 4]
			if ledge & (1 << side) or (line_only and border & (1 << side)):
				draw_line(from, to, line_color, LINE_WIDTH)
			if line_only or not border & (1 << side):
				continue
			draw_colored_polygon(PackedVector2Array([from, to, to.lerp(center, BAND_DEPTH), from.lerp(center, BAND_DEPTH)]),
				Color(color, BAND_ALPHA))
			draw_line(from, to, line_color, LINE_WIDTH)
			# 색에만 기대지 않게 변마다 범위 안쪽을 가리키는 톱니를 하나 둔다.
			var middle: Vector2 = from.lerp(to, 0.5)
			var along: Vector2 = (to - from).normalized() * TOOTH_HALF_WIDTH
			draw_colored_polygon(PackedVector2Array([middle - along, middle + along, middle.lerp(center, TOOTH_DEPTH)]), line_color)
