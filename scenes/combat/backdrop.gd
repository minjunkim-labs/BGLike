class_name CombatBackdrop
extends Node2D
## 맵 바깥 풍경(#1102). 막의 바닥·길·물과 나무·바위·벽 그림을 어둡게 이어 그리고 멀어질수록 바깥 색으로 사라지게 한다.
## 그림만 그린다. 갈 수 있는 칸·가림·클릭 판정에는 쓰지 않는다.

## 맵 끝에서 풍경을 그리는 칸 수. 1배로 줄여 맵 모서리까지 끌어도 끝이 화면에 보이지 않는다.
const MARGIN: int = 20
## 풍경 바닥이 맵보다 낮은 정도(논리 px). 맵 아래 기초면(8px)만큼 낮춰 맵이 한 단 솟아 보이게 한다.
const DROP: float = 8.0
## 풍경이 온전히 보이는 거리와 다 사라지는 거리(맵 마름모 반 크기의 배수).
const FADE_START: float = 0.35
const FADE_END: float = 1.4
## 소품을 두지 않는 맵 옆 칸 수. 앞쪽은 나무(키 48px)가 맵을 덮지 않게 더 띄운다.
const CLEAR_BEHIND: int = 2
const CLEAR_FRONT: int = 3
## 막별 어둡기. 막별 분위기(#1041)를 따른다.
const SHADES: Array[Color] = [Color(0.60, 0.66, 0.70), Color(0.56, 0.66, 0.72), Color(0.64, 0.60, 0.62)]
## 막별 땅. 잡음이 이 값보다 큰 자리가 물·폐허 돌바닥·숲·바위밭이 된다(-1~1, 클수록 드물다). 1막은 빈터가 있는 숲,
## 2막은 물가, 3막은 나무가 거의 없는 폐허다.
const WATER_LEVELS: Array[float] = [0.5, 0.08, 1.0]
const RUIN_LEVELS: Array[float] = [1.0, 1.0, 0.28]
const GROVE_LEVELS: Array[float] = [0.28, 0.28, 0.55]
const ROCK_LEVELS: Array[float] = [0.44, 0.44, 0.28]
## 숲·바위밭·돌바닥 안에서 나무·바위·무너진 벽이 서는 비율과, 그 밖의 빈 땅에 홀로 서는 비율.
const GROVE_RATE: float = 0.42
const ROCK_RATE: float = 0.16
const RUIN_RATE: float = 0.14
## 무너진 벽끼리 비우는 칸 수. 같은 그림이 줄지어 서면 찍어 낸 것처럼 보인다.
const RUIN_GAP: int = 1
const LONE_RATE: float = 0.006
## 돌바닥의 무너진 벽 사이에 바위가 섞이는 비율.
const RUIN_ROCK_RATE: float = 0.048
## 맵 끝에서 이어지는 길과 물길이 옆으로 한 칸 꺾이는 비율.
const BEND_RATE: float = 0.3
const GROUND_SHADER: Shader = preload("res://scenes/combat/art/backdrop_ground.gdshader")
const PROP_SHADER: Shader = preload("res://scenes/combat/art/backdrop_prop.gdshader")

## 지금 그린 땅 모양과 막. 같으면 다시 만들지 않는다.
var _built: Array = []
var _center: Vector2
var _half_size: Vector2


## 스테이지와 막에 맞는 풍경을 그린다. 배치는 스테이지마다 정해져 있어 이어하기에서도 같다. 전투 난수를 쓰지 않는다.
func build(map: CombatMap, stage: CombatStage, act: int) -> void:
	var key: Array = [stage.map_size, stage.path_cells, stage.stone_cells, stage.water_cells, act]
	if _built == key:
		return
	_built = key
	for child: Node in get_children():
		child.free()
	var size: Vector2i = stage.map_size
	position = map.position + Vector2(0, DROP)
	_center = (map.map_to_local(Vector2i.ZERO) + map.map_to_local(size - Vector2i.ONE)) / 2.0
	_half_size = Vector2(map.tile_set.tile_size) / 4.0 * (size.x + size.y)
	var ground: TileMapLayer = TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = _ground_tiles(map.tile_set, act)
	add_child(ground)
	var props: Node2D = Node2D.new()
	props.name = "Props"
	props.y_sort_enabled = true
	add_child(props)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = _seed(stage)
	var floors: Dictionary[Vector2i, int] = _lay_floors(map, stage, act, random)
	for cell: Vector2i in floors:
		ground.set_cell(cell, 0, Vector2i(CombatMap.ground_column(floors[cell], cell), 0))
	_soften_edges(map, ground, floors, act)
	_place_props(map, props, floors, stage, act, random)


## 맵 바깥 칸마다 바닥 재질. 맵 끝에 닿은 길과 물은 바깥으로 이어 간다.
func _lay_floors(map: CombatMap, stage: CombatStage, act: int, random: RandomNumberGenerator) -> Dictionary[Vector2i, int]:
	var floors: Dictionary[Vector2i, int] = {}
	var size: Vector2i = stage.map_size
	var land: FastNoiseLite = _noise(_seed(stage), 0.08)
	for y: int in range(-MARGIN, size.y + MARGIN):
		for x: int in range(-MARGIN, size.x + MARGIN):
			var cell: Vector2i = Vector2i(x, y)
			# 맵 안의 낭떠러지 칸은 비워 두어 지금처럼 바깥 색이 보인다.
			if Rect2i(Vector2i.ZERO, size).has_point(cell) or _fade(map.map_to_local(cell)) <= 0.0:
				continue
			var level: float = land.get_noise_2d(x, y)
			var clear: bool = _away(cell, size) <= 1
			floors[cell] = CombatMap.GRASS_COLUMN
			if not clear and level > WATER_LEVELS[act - 1]:
				floors[cell] = CombatMap.WATER_COLUMN
			elif not clear and level > RUIN_LEVELS[act - 1]:
				floors[cell] = CombatMap.STONE_COLUMN
	_extend(stage.water_cells, CombatMap.WATER_COLUMN, floors, size, random)
	_extend(stage.path_cells, CombatMap.PATH_COLUMN, floors, size, random)
	return floors


## 맵 끝 칸에서 바깥으로 곧게 나가다 가끔 옆으로 한 칸 꺾인다. 꺾일 때 두 칸을 모두 깔아 끊기지 않게 한다.
func _extend(cells: Array[Vector2i], material: int, floors: Dictionary[Vector2i, int], size: Vector2i,
		random: RandomNumberGenerator) -> void:
	for start: Vector2i in cells:
		for direction: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
			var cell: Vector2i = start + direction
			var side: Vector2i = Vector2i(direction.y, direction.x)
			while floors.has(cell):
				floors[cell] = material
				if _away(cell, size) > 1 and random.randf() < BEND_RATE:
					cell += side * (1 if random.randf() < 0.5 else -1)
					if not floors.has(cell):
						break
					floors[cell] = material
				cell += direction


## 물·길·돌바닥의 가장자리를 맵 안처럼 옆 풀 칸의 풀로 조금 덮는다.
func _soften_edges(map: CombatMap, ground: TileMapLayer, floors: Dictionary[Vector2i, int], act: int) -> void:
	var sheet: Texture2D = load(CombatMap.act_art_path("terrain/grass_fringe.png", act)) as Texture2D
	var material: ShaderMaterial = _ground_material(sheet, act)
	for cell: Vector2i in floors:
		if floors[cell] == CombatMap.GRASS_COLUMN:
			continue
		for direction: Vector2i in CombatGrid.bordering_cells(Vector2i.ZERO):
			if floors.get(cell + direction, -1) != CombatMap.GRASS_COLUMN:
				continue
			var fringe: Sprite2D = CombatMap.make_grass_fringe(sheet, cell, map.map_to_local(cell + direction) - map.map_to_local(cell),
				map.tile_set.tile_size)
			fringe.material = material
			fringe.position = map.map_to_local(cell)
			ground.add_child(fringe)


## 숲·바위밭·폐허마다 소품을 무리 지어 두고 그 사이는 비운다. 무너진 벽끼리는 붙지 않는다. 길과 물에는 두지 않는다.
func _place_props(map: CombatMap, props: Node2D, floors: Dictionary[Vector2i, int], stage: CombatStage, act: int,
		random: RandomNumberGenerator) -> void:
	var material: ShaderMaterial = _shaded(PROP_SHADER, act)
	var groves: FastNoiseLite = _noise(_seed(stage) + 1, 0.08)
	var rocks: FastNoiseLite = _noise(_seed(stage) + 2, 0.12)
	var walls: Array[Vector2i] = []
	for cell: Vector2i in floors:
		var front: bool = cell.x >= stage.map_size.x or cell.y >= stage.map_size.y
		var roll: float = random.randf()
		if floors[cell] in [CombatMap.WATER_COLUMN, CombatMap.PATH_COLUMN] \
				or _away(cell, stage.map_size) < (CLEAR_FRONT if front else CLEAR_BEHIND):
			continue
		var id: String = ""
		if floors[cell] == CombatMap.STONE_COLUMN:
			var crowded: bool = walls.any(func(wall: Vector2i) -> bool:
				return maxi(absi(wall.x - cell.x), absi(wall.y - cell.y)) <= RUIN_GAP)
			if roll < RUIN_RATE and not crowded:
				id = "ruin_wall"
				walls.append(cell)
			elif roll > 1.0 - RUIN_ROCK_RATE:
				id = "rock"
		elif groves.get_noise_2dv(cell) > GROVE_LEVELS[act - 1]:
			id = "tree" if roll < GROVE_RATE else ""
		elif rocks.get_noise_2dv(cell) > ROCK_LEVELS[act - 1]:
			id = "rock" if roll < ROCK_RATE else ""
		elif roll < LONE_RATE:
			id = "tree"
		if not id.is_empty():
			props.add_child(_make_prop(id, act, map.map_to_local(cell), material))


## 맵 끝에서 떨어진 칸 수. 맵에 붙은 칸이 1이다.
func _away(cell: Vector2i, size: Vector2i) -> int:
	return maxi(maxi(-cell.x, cell.x - size.x + 1), maxi(-cell.y, cell.y - size.y + 1))


## 스테이지의 땅 모양으로 정하는 씨앗. 같은 지형을 쓰는 첫 판용 1-1은 1-1과 풍경이 같다.
func _seed(stage: CombatStage) -> int:
	return [stage.path_cells, stage.stone_cells].hash() % 10000


func _noise(noise_seed: int, frequency: float) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = frequency
	# 잔무늬를 줄여 한 칸짜리 웅덩이나 돌바닥이 흩어지지 않게 한다.
	noise.fractal_octaves = 2
	return noise


## 막의 바닥 그림을 맵과 같은 칸 모양으로 그리는 타일. 맵처럼 논리 크기 타일에 두 배 밀도 원본을 셰이더로 입힌다.
func _ground_tiles(map_tiles: TileSet, act: int) -> TileSet:
	var art: Texture2D = load(CombatMap.act_art_path("terrain/floor_tiles.png", act)) as Texture2D
	# 화면 없이 돌리면 get_image()가 텍스처의 원본을 그대로 돌려주므로 복사한 뒤 줄인다.
	var proxy: Image = art.get_image().duplicate()
	proxy.resize(art.get_width() / 2, art.get_height() / 2, Image.INTERPOLATE_NEAREST)
	var material: ShaderMaterial = _ground_material(art, act)
	var tiles: TileSet = TileSet.new()
	tiles.tile_shape = map_tiles.tile_shape
	tiles.tile_layout = map_tiles.tile_layout
	tiles.tile_offset_axis = map_tiles.tile_offset_axis
	tiles.tile_size = map_tiles.tile_size
	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.use_texture_padding = false
	source.texture = ImageTexture.create_from_image(proxy)
	source.texture_region_size = map_tiles.tile_size
	for column: int in range(proxy.get_width() / map_tiles.tile_size.x):
		source.create_tile(Vector2i(column, 0))
		source.get_tile_data(Vector2i(column, 0), 0).material = material
	tiles.add_source(source, 0)
	return tiles


func _ground_material(art: Texture2D, act: int) -> ShaderMaterial:
	var material: ShaderMaterial = _shaded(GROUND_SHADER, act)
	material.set_shader_parameter("detail_texture", art)
	material.set_shader_parameter("center", position + _center)
	material.set_shader_parameter("half_size", _half_size)
	material.set_shader_parameter("fade_start", FADE_START)
	material.set_shader_parameter("fade_end", FADE_END)
	return material


func _shaded(shader: Shader, act: int) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("shade", SHADES[act - 1])
	material.set_shader_parameter("outer", CombatMap.OUTER_COLOR)
	return material


## 맵 마름모 끝에서 멀어질수록 1에서 0으로 줄어드는 진하기. 셰이더의 바닥과 같은 식이다.
func _fade(point: Vector2) -> float:
	var away: Vector2 = (point - _center).abs() / _half_size
	return 1.0 - smoothstep(FADE_START, FADE_END, away.x + away.y - 1.0)


func _make_prop(id: String, act: int, point: Vector2, material: ShaderMaterial) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = load(CombatMap.act_art_path("props/%s.png" % id, act)) as Texture2D
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() / 2.0, 16.0 - sprite.texture.get_height())
	sprite.scale = Vector2.ONE * 0.5
	sprite.position = point
	sprite.material = material
	# 소품은 밑동의 진하기 하나로 통째로 어두워진다. 셰이더가 알파를 진하기로 읽는다.
	sprite.self_modulate.a = _fade(point)
	return sprite
