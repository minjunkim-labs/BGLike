class_name CombatBackdrop
extends Node2D
## 맵 바깥 풍경(#1102). 막의 바닥·물·나무 그림을 어둡게 이어 그리고 멀어질수록 바깥 색으로 사라지게 한다.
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
## 막별 어둡기, 물이 되는 잡음 값(낮을수록 물이 많다), 나무 비율. 막별 분위기(#1041)를 따른다.
const SHADES: Array[Color] = [Color(0.60, 0.66, 0.70), Color(0.56, 0.66, 0.72), Color(0.64, 0.60, 0.62)]
const WATER_LEVELS: Array[float] = [0.36, 0.0, 0.42]
const TREE_RATES: Array[float] = [0.34, 0.16, 0.13]
const ROCK_RATE: float = 0.015
const GROUND_SHADER: Shader = preload("res://scenes/combat/art/backdrop_ground.gdshader")
const PROP_SHADER: Shader = preload("res://scenes/combat/art/backdrop_prop.gdshader")

## 지금 그린 막과 맵 크기. 같으면 다시 만들지 않는다.
var _built: Vector3i = Vector3i.ZERO
var _center: Vector2
var _half_size: Vector2


## 막과 맵 크기에 맞는 풍경을 그린다. 배치는 막마다 정해져 있어 이어하기에서도 같다. 전투 난수를 쓰지 않는다.
func build(map: CombatMap, size: Vector2i, act: int) -> void:
	var key: Vector3i = Vector3i(size.x, size.y, act)
	if key == _built:
		return
	_built = key
	for child: Node in get_children():
		child.free()
	position = map.position + Vector2(0, DROP)
	_center = (map.map_to_local(Vector2i.ZERO) + map.map_to_local(size - Vector2i.ONE)) / 2.0
	_half_size = Vector2(map.tile_set.tile_size) / 4.0 * (size.x + size.y)
	var ground: TileMapLayer = TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = _ground_tiles(map.tile_set, act)
	add_child(ground)
	var prop_material: ShaderMaterial = _shaded(PROP_SHADER, act)
	var props: Node2D = Node2D.new()
	props.name = "Props"
	props.y_sort_enabled = true
	add_child(props)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = act
	noise.frequency = 0.13
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = act
	for y: int in range(-MARGIN, size.y + MARGIN):
		for x: int in range(-MARGIN, size.x + MARGIN):
			var cell: Vector2i = Vector2i(x, y)
			var roll: float = random.randf()
			# 맵 안의 낭떠러지 칸은 비워 두어 지금처럼 바깥 색이 보인다.
			if Rect2i(Vector2i.ZERO, size).has_point(cell) or _fade(map.map_to_local(cell)) <= 0.0:
				continue
			var outside: Vector2i = Vector2i(maxi(-x, x - size.x + 1), maxi(-y, y - size.y + 1))
			var away: int = maxi(outside.x, outside.y)
			var wet: bool = away > 1 and noise.get_noise_2d(x, y) > WATER_LEVELS[act - 1]
			ground.set_cell(cell, 0, Vector2i(CombatMap.ground_column(CombatMap.WATER_COLUMN if wet else CombatMap.GRASS_COLUMN, cell), 0))
			var front: bool = x >= size.x or y >= size.y
			if wet or away < (CLEAR_FRONT if front else CLEAR_BEHIND):
				continue
			# 같은 잡음의 다른 자리를 읽어 나무가 무리 지어 서게 한다.
			var grove: float = clampf(1.0 + noise.get_noise_2d(x * 2.0 + 90.0, y * 2.0) * 2.5, 0.1, 2.0)
			if roll < TREE_RATES[act - 1] * grove:
				props.add_child(_make_prop("tree", act, map.map_to_local(cell), prop_material))
			elif roll > 1.0 - ROCK_RATE:
				props.add_child(_make_prop("rock", act, map.map_to_local(cell), prop_material))


## 막의 바닥 그림을 맵과 같은 칸 모양으로 그리는 타일. 맵처럼 논리 크기 타일에 두 배 밀도 원본을 셰이더로 입힌다.
func _ground_tiles(map_tiles: TileSet, act: int) -> TileSet:
	var art: Texture2D = load(CombatMap.act_art_path("terrain/floor_tiles.png", act)) as Texture2D
	var proxy: Image = art.get_image()
	proxy.resize(art.get_width() / 2, art.get_height() / 2, Image.INTERPOLATE_NEAREST)
	var material: ShaderMaterial = _shaded(GROUND_SHADER, act)
	material.set_shader_parameter("detail_texture", art)
	material.set_shader_parameter("center", position + _center)
	material.set_shader_parameter("half_size", _half_size)
	material.set_shader_parameter("fade_start", FADE_START)
	material.set_shader_parameter("fade_end", FADE_END)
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
