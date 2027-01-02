extends "res://tests/combat_hud_base.gd"
## 지형 그림, 이동·위협 표시, 바닥 아이템, 바깥 풍경을 검사한다.


func _run_tests() -> void:
	await _open_battle()
	_test_square_map()
	_test_movement_overlay()
	_test_reach_outline()
	_test_pit_rims()
	_test_cells_behind_props()
	_test_floor_path_geometry()
	_test_act_map_art()
	_test_map_surroundings()
	_test_ground_columns()
	_test_grass_fringes()
	_test_pit_under_obstacles()
	_test_map_motion()
	await _test_turn_tile_map()
	_test_threat_overlay()
	_test_threat_behind_height()
	_test_threat_overlay_pool()
	_test_opportunity_attack_warning()
	await _test_floor_loot_ui()
	_test_height_edges()
	_test_step_depth()
	_test_backdrop()
	await _close_battle()


## 떨어진 아이템의 칸 아이콘, 마우스 오버 수치, 이동·점프 미리보기의 줍기 표시(#529).
func _test_floor_loot_ui() -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var weapon: Dictionary = {"id": "shortbow", "stats": {"attack_bonus": 2, "damage_bonus": 3}}
	var armor: Dictionary = {"id": "trial_armor", "stats": {"defense_bonus": 1, "max_hit_points": 2}}
	var potion: Dictionary = {"id": "healing_potion", "stats": {}}
	actions.floor_loot.drop(Vector2i(2, 9), weapon)
	actions.floor_loot.drop(Vector2i(3, 9), armor)
	actions.floor_loot.drop(Vector2i(2, 8), potion)
	selection.clear_preview()
	battle.call("_update_turn_ui")
	var markers: Array[Node] = _floor_loot_markers(map)
	var icons: Array[String] = []
	for marker: Node in markers:
		icons.append((marker.get_node("Icon") as Sprite2D).texture.resource_path.get_file())
	icons.sort()
	_check(icons == ["armor.png", "bow.png", "potion.png"], "떨어진 아이템 칸마다 종류별 아이콘 하나: " + str(icons))
	# 마우스 오버는 종류와 수치를 안내한다.
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(2, 9))
	battle.call("_hover_floor", point)
	_check("바닥 아이템 · 단궁 · 명중 +2 · 피해 +3" in hud.preview_label.text, "아이템 칸 오버 수치: " + hud.preview_label.text)
	battle.call("_hover_floor", map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(0, 9)))
	_check("바닥 아이템" not in hud.preview_label.text, "아이템이 없는 칸으로 옮기면 안내를 거둔다")
	# 걷기 경로가 아이템 칸을 지나면 줍는다는 표시를 한다. 도착 칸이 아니어도 표시한다.
	var actor: CombatUnit = turns.current_unit
	var saved_cell: Vector2i = actor.cell
	actor.cell = Vector2i(4, 9)
	selection.choose_move(actor, actions, Vector2i(2, 9))
	battle.call("_update_turn_ui")
	_check("줍기: 방어구, 단궁" in hud.preview_label.text, "이동 미리보기의 줍기 표시: " + hud.preview_label.text)
	# 점프는 착지 칸만 본다.
	selection.choose_action(actor, actions, "jump")
	selection.choose_landing(actor, actions, Vector2i(2, 9))
	battle.call("_update_turn_ui")
	_check("줍기: 단궁" in hud.preview_label.text and "방어구" not in hud.preview_label.text,
		"점프 미리보기는 착지 칸의 줍기만 표시: " + hud.preview_label.text)
	# 아이템이 없는 칸의 경로에는 표시하지 않는다.
	selection.reset()
	actor.cell = Vector2i(0, 9)
	selection.choose_move(actor, actions, Vector2i(1, 9))
	_check(not selection.preview_path.is_empty(), "아이템 없는 경로 미리보기가 생성된다")
	battle.call("_update_turn_ui")
	_check("줍기" not in hud.preview_label.text, "아이템이 없는 경로는 줍기 표시가 없다")
	actor.cell = saved_cell
	# 적이 고르는 경로와 밀려난 적은 줍지 않으므로 표시하지 않는다.
	_check(actions.pickup_note(units[2], [Vector2i(2, 9)]).is_empty() and actions.shove_landing(units[2], Vector2i(2, 9)).is_empty(),
		"적에게는 줍기 안내가 없다")
	_check("줍기: 단궁" in actions.shove_landing(units[1], Vector2i(2, 9)), "밀려날 아군의 도착 칸에 줍기 안내")
	selection.reset()
	actions.floor_loot.clear()
	battle.call("_hover_floor", Vector2(-9999, -9999))
	battle.call("_update_turn_ui")
	_check(_floor_loot_markers(map).is_empty(), "아이템을 줍거나 잃으면 아이콘도 사라진다")


func _floor_loot_markers(map: CombatMap) -> Array[Node]:
	return map.get_children().filter(func(node: Node) -> bool: return node.has_meta("item"))


## 경로 띠의 폭과 높이 경사(#1009). 가운데 칸이 한 칸 높고, 네 방향 이웃과 오가는 반 칸 띠를 본다.
func _test_floor_path_geometry() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(3, 3)
	var center: Vector2i = Vector2i(1, 1)
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var flat_up: Dictionary[Vector2i, Array] = {}
	for nb: Vector2i in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2)]:
		var pixels: Dictionary[Vector2i, bool] = {}
		map._add_path_segment(nb, center, Vector2.ZERO, 0.0, pixels)
		flat_up[nb] = pixels.keys()
		var columns: Dictionary[int, int] = {}
		for p: Vector2i in pixels:
			columns[p.x] = columns.get(p.x, 0) + 1
		var widest: int = 0
		for x: int in columns:
			widest = maxi(widest, columns[x])
		_check(widest >= 2 and widest <= 5, "경로 띠는 세로 2~5논리 px 폭(%s): %d" % [nb, widest])
	grid.heights[center] = 1
	var surface: Vector2 = (map.map_to_surface(center) - map.map_to_local(center)).round()
	var ramps: int = 0
	for nb: Vector2i in flat_up:
		var down: Dictionary[Vector2i, bool] = {}
		map._add_path_segment(center, nb, surface, 0.0, down)
		var down_flat: Dictionary[Vector2i, bool] = {}
		map._add_path_segment(center, nb, Vector2.ZERO, 0.0, down_flat)
		_check(down.size() == down_flat.size(), "높은 칸 조각은 경사를 그리지 않음(%s)" % nb)
		var up: Dictionary[Vector2i, bool] = {}
		map._add_path_segment(nb, center, Vector2.ZERO, 0.0, up)
		var top: int = 999
		for p: Vector2i in up:
			top = mini(top, p.y)
		var flat_top: int = 999
		for p: Vector2i in flat_up[nb]:
			flat_top = mini(flat_top, p.y)
		var u: Vector2 = map.map_to_local(nb) - map.map_to_local(center)
		if u.y > 0.0:
			ramps += 1
			_check(top < flat_top - 4, "앞쪽 낮은 칸 조각이 보이는 벽면을 오르는 경사를 그림(%s)" % nb)
			var joined: Dictionary[Vector2i, bool] = up.duplicate()
			var shift: Vector2i = Vector2i(-u)
			for p: Vector2i in down:
				joined[p + shift] = true
			_check(_pixels_connected(joined), "경사 꼭대기가 높은 칸 띠 끝과 끊기지 않고 이어짐(%s)" % nb)
		else:
			_check(up.size() == flat_up[nb].size(), "뒤쪽 낮은 칸으로는 높은 칸이 가리므로 경사를 그리지 않음(%s)" % nb)
	_check(ramps == 2, "아이소 네 방향 중 앞쪽 두 방향에만 경사가 생김: %d" % ramps)
	map.free()


func _pixels_connected(pixels: Dictionary[Vector2i, bool]) -> bool:
	if pixels.is_empty():
		return false
	var seen: Dictionary[Vector2i, bool] = {}
	var stack: Array[Vector2i] = [pixels.keys()[0]]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if seen.has(p) or not pixels.has(p):
			continue
		seen[p] = true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			stack.append(p + d)
	return seen.size() == pixels.size()


## 막마다 지형·소품 색 변형을 쓴다(#1041). 원본 TileSet은 바꾸지 않고, 변형이 없는 소품은 1막 그림을 쓴다.
func _test_act_map_art() -> void:
	var floors: TileSet = load("res://scenes/combat/floor_tiles.tres") as TileSet
	var original: Texture2D = (floors.get_source(0) as TileSetAtlasSource).texture
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(2, 2)
	grid.heights[Vector2i(1, 0)] = 1
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	for act: int in [1, 2, 3]:
		map.build_grid(grid, floors, null, act)
		var floor_texture: Texture2D = (map.tile_set.get_source(0) as TileSetAtlasSource).texture
		var expected: String = "res://scenes/combat/art/terrain/floor_tiles.png" if act == 1 else (
			"res://scenes/combat/art/terrain/act%d/floor_tiles.png" % act)
		_check(floor_texture.resource_path == expected, "막%d 바닥은 그 막의 색 변형을 쓴다" % act)
		_check(map.art_act == act, "막%d 소품도 그 막의 색을 고른다" % act)
		var wall: String = "terrain/wall.png" if act == 1 else "terrain/act%d/wall.png" % act
		var wall_used: bool = false
		for key: String in CombatMap._height_art:
			wall_used = wall_used or (key.contains(floor_texture.resource_path) and key.contains("art/" + wall))
		_check(wall_used, "막%d 높이 옆면은 그 막의 벽 색을 쓴다" % act)
		for id: String in ["tree", "rock", "rock_wall", "ruin_wall", "crate", "cottage"]:
			var path: String = CombatMap.act_art_path("props/%s.png" % id, act)
			_check(ResourceLoader.exists(path) and (act == 1 or id in ["crate", "cottage"]) == not path.contains("/act"),
				"막%d 소품 경로: %s" % [act, id])
	_check((floors.get_source(0) as TileSetAtlasSource).texture == original, "막 변형은 원본 TileSet을 바꾸지 않는다")
	map.free()


## 비네트는 맵 위·HUD 아래에 놓여 클릭을 막지 않고, 맵 바깥 색을 쓰는 곳이 모두 같다(#961, #986).
## 부트 화면 배경은 scripts/test_draw_app_icon.py가 배경색과 맞춘다.
func _test_map_surroundings() -> void:
	var ui: CanvasLayer = battle.get_node("UI") as CanvasLayer
	var vignette: ColorRect = ui.get_node("Vignette") as ColorRect
	_check(vignette.get_index() == 0 and vignette.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and vignette.get_global_rect().is_equal_approx(root.get_visible_rect()),
		"비네트는 HUD보다 먼저 그려지고 화면 전체를 덮으며 마우스를 받지 않음")
	var outer: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	var shade: RegExMatch = RegEx.create_from_string("uniform vec4 shade[^=]*= vec4\\(([^)]*)\\)").search(
		(vignette.material as ShaderMaterial).shader.code)
	var shade_rgb: PackedFloat64Array = shade.get_string(1).split_floats(",")
	var fade: GradientTexture2D = (ui.get_node("TurnHud/OrderScroll") as ScrollContainer).get_theme_icon(
		"scroll_hint_horizontal") as GradientTexture2D
	var colors: Dictionary[String, Color] = {
		"비네트": Color(shade_rgb[0], shade_rgb[1], shade_rgb[2]),
		"턴 순서 끝 흐림": Color(fade.gradient.get_color(0), 1.0),
		"맵 기초면": CombatMap.OUTER_COLOR,
	}
	for place: String in colors:
		_check(colors[place].to_html(false) == outer.to_html(false),
			"%s 색은 맵 바깥 색과 같음: %s != %s" % [place, colors[place].to_html(false), outer.to_html(false)])
	# 기초면은 아래로 갈수록 바깥 색에 가까워지고 마지막 줄에서 같아진다.
	var floors: Texture2D = ((load("res://scenes/combat/floor_tiles.tres") as TileSet).get_source(0) as TileSetAtlasSource).texture
	var wall: Texture2D = load("res://scenes/combat/art/terrain/wall.png") as Texture2D
	var lip: Texture2D = load("res://scenes/combat/art/terrain/grass_lip.png") as Texture2D
	var foundation: int = 16
	var art: Array = CombatMap._height_art_for(floors, wall, lip, Vector2i(128, 64), 0, foundation)
	var image: Image = ((art[0] as ShaderMaterial).get_shader_parameter("detail_texture") as Texture2D).get_image()
	var ends: int = 0
	var fades: int = 0
	for x: int in range(128):
		var bottom: int = image.get_height() - 1
		while bottom > 0 and image.get_pixel(x, bottom).a == 0.0:
			bottom -= 1
		var distances: Array[float] = []
		for y: int in [bottom - foundation + 3, bottom - 1, bottom]:
			var color: Color = image.get_pixel(x, y)
			distances.append(Vector3(color.r - outer.r, color.g - outer.g, color.b - outer.b).length())
		# 8비트로 저장하며 채널마다 1단계까지 어긋난다.
		ends += int(distances[2] < 0.008)
		fades += int(distances[1] < distances[0])
	_check(ends == 128 and fades == 128, "기초면 마지막 줄은 바깥 색이고 위로 갈수록 멀어짐: %d, %d열" % [ends, fades])


## 풀은 맞닿은 두 칸이 같은 변 무늬를 쓰고, 다른 재질은 제 열 안에서만 고른다. 음수 칸(맵 바깥 풍경)도 같다.
func _test_ground_columns() -> void:
	var grass: Dictionary[int, bool] = {}
	for y: int in range(-20, 20):
		for x: int in range(-20, 20):
			var cell: Vector2i = Vector2i(x, y)
			var column: int = CombatMap.ground_column(CombatMap.GRASS_COLUMN, cell)
			grass[column] = true
			var right: int = CombatMap.ground_column(CombatMap.GRASS_COLUMN, cell + Vector2i.RIGHT)
			var down: int = CombatMap.ground_column(CombatMap.GRASS_COLUMN, cell + Vector2i.DOWN)
			_check(column >> 3 & 1 == right & 1 and column >> 2 & 1 == down >> 1 & 1, "이웃한 풀 칸은 맞닿은 변의 무늬가 같다: %s" % cell)
			for span: Vector2i in [Vector2i(CombatMap.PATH_COLUMN, CombatMap.STONE_COLUMN),
					Vector2i(CombatMap.STONE_COLUMN, CombatMap.WATER_COLUMN), Vector2i(CombatMap.WATER_COLUMN, CombatMap.FLOOR_COLUMNS)]:
				var other: int = CombatMap.ground_column(span.x, cell)
				_check(other >= span.x and other < span.y, "재질마다 제 열의 그림을 쓴다: %s" % cell)
	_check(grass.size() == CombatMap.PATH_COLUMN and grass.keys().max() < CombatMap.PATH_COLUMN, "풀 그림 16장을 모두 쓴다")
	var atlas: Texture2D = load("res://scenes/combat/art/terrain/floor_tiles.png") as Texture2D
	_check(atlas.get_width() == CombatMap.FLOOR_COLUMNS * 64, "바닥 아틀라스 폭과 열 수가 같다")


## 가장자리 풀은 높이가 같은 풀 이웃과 맞닿은 변에만 놓이고, 다른 바닥 표시보다 아래에 있다.
func _test_grass_fringes() -> void:
	var stage: CombatStage = CombatStage.new()
	stage.path_cells = [Vector2i(1, 1)]
	stage.stone_cells = [Vector2i(1, 2)]
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(3, 4)
	grid.heights[Vector2i(2, 1)] = 1
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	for act: int in [1, 2, 3]:
		map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet, stage, act)
		var sides: Dictionary[Vector2i, Array] = {}
		for marker: Node2D in map._grass_fringes:
			var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
			_check(marker.get_index() < map._grass_fringes.size(), "가장자리 풀은 바닥의 다른 표시보다 먼저 그린다")
			_check(sprite.texture.resource_path == CombatMap.act_art_path("terrain/grass_fringe.png", act), "막%d 가장자리 풀은 그 막의 색이다" % act)
			sides.get_or_add(map.local_to_map(marker.position), []).append(int(sprite.region_rect.position.x / 64) % 4)
		for cell: Vector2i in sides:
			sides[cell].sort()
		# 길 칸: 오른쪽 아래 이웃은 높이가 달라 빠지고, 왼쪽 아래 이웃은 석재라 빠진다. 석재 칸: 오른쪽 위 이웃이 길이라 빠진다.
		_check(sides == ({Vector2i(1, 1): [0, 1], Vector2i(1, 2): [0, 2, 3]} as Dictionary[Vector2i, Array]), "막%d 풀이 덮는 변: %s" % [act, sides])
	map.show_grounds([CombatGrounds.Ground.new(units[0], Vector2i(1, 1), "antlion")] as Array[CombatGrounds.Ground])
	_check(map._ground_markers.size() == 1 and map._ground_markers[0].get_index() >= map._grass_fringes.size(),
		"개미지옥은 가장자리 풀을 덮는다")
	_test_hazard_grounds(map)
	_test_poured_water(map)
	_test_rock_preview(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(map._grass_fringes.is_empty(), "모두 풀이면 가장자리 풀이 없다")
	map.free()


## 나무·집·상자가 선 칸에도 구덩이가 이어지고 그 위에 물체가 선다. 막은 것이 없어지면 그 칸은 바닥으로 돌아간다.
func _test_pit_under_obstacles() -> void:
	var stage: CombatStage = CombatStage.new()
	stage.scenery[Vector2i(3, 3)] = "tree"
	stage.scenery[Vector2i(0, 0)] = "cottage"
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(5, 5)
	grid.blocked_cells = [Vector2i(3, 3), Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	grid.trees = [Vector2i(3, 3)]
	var crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(3, 1), "crate")
	var rock: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(1, 3), "rock")
	grid.props = [crate, rock]
	# 가운데보다 두 단 높은 칸은 막혀 있어도 구덩이가 아니다.
	grid.heights[Vector2i(1, 3)] = 2
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet, stage)
	map.show_props(grid.props)
	var grounds: Array[CombatGrounds.Ground] = []
	for cell: Vector2i in [Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]:
		grounds.append(CombatGrounds.Ground.new(units[0], cell, "antlion"))
	var pieces: Callable = func() -> Dictionary[Vector2i, float]:
		map.show_grounds(grounds)
		var shown: Dictionary[Vector2i, float] = {}
		for marker: Node2D in map._ground_markers:
			shown[map.local_to_map(marker.position)] = (marker.get_node("Sprite") as Sprite2D).region_rect.position.x / 64.0
		return shown
	_check(pieces.call() == ({Vector2i(2, 1): 1.0, Vector2i(1, 2): 3.0, Vector2i(2, 2): 4.0, Vector2i(3, 2): 5.0, Vector2i(2, 3): 7.0,
		Vector2i(1, 1): 0.0, Vector2i(3, 1): 2.0, Vector2i(3, 3): 8.0} as Dictionary[Vector2i, float]), "집·상자·나무 밑에도 제 조각을 그린다: %s" % [pieces.call()])
	_check(map._ground_markers.all(func(pit: Node2D) -> bool:
		return (map._blocked_markers + map._prop_markers).all(func(over: Node2D) -> bool: return pit.get_index() < over.get_index())),
		"나무와 상자는 구덩이 위에 선다")
	# 독안개는 상자 칸에도 깔린다. 그 밑의 구덩이가 비치게 다른 칸과 같은 성긴 그림을 쓴다.
	var fog: Array[CombatGrounds.Ground] = [CombatGrounds.Ground.new(units[0], crate.cell, "fog", 2)]
	map.show_grounds(grounds + fog)
	var mist: Array[Node2D] = map._ground_markers.filter(func(marker: Node2D) -> bool: return String(marker.name).begins_with("Hazard"))
	_check(mist.size() == 1 and (mist[0].get_node("Sprite") as Sprite2D).region_rect.position.y == CombatGroundArt.THIN_FOG_ROW * 32.0,
		"상자 칸의 독안개도 구덩이가 비친다")
	grid.props = [rock]
	grid.burn_tree(Vector2i(3, 3))
	var opened: Dictionary[Vector2i, float] = pieces.call()
	_check(not opened.has(Vector2i(3, 1)) and not opened.has(Vector2i(3, 3)) and opened.has(Vector2i(1, 1)),
		"상자가 부서지거나 나무가 타면 그 칸은 바닥이다: %s" % [opened])
	map.free()


## 물병의 물 칸: 바닥이 맵의 물과 같은 그림으로 바뀌고, 사라지면 바닥과 가장자리 풀이 처음과 같다.
func _test_poured_water(map: CombatMap) -> void:
	map.show_grounds([] as Array[CombatGrounds.Ground])
	var drawn: Callable = func() -> Array:
		return [map.get_used_cells().map(func(cell: Vector2i) -> Vector2i: return map.get_cell_atlas_coords(cell)),
			map._grass_fringes.map(func(marker: Node2D) -> Array: return [marker.position, (marker.get_node("Sprite") as Sprite2D).region_rect])]
	var before: Array = drawn.call()
	var cells: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, 2)]
	var grounds: Array[CombatGrounds.Ground] = []
	for cell: Vector2i in cells:
		grounds.append(CombatGrounds.Ground.new(units[0], cell, "water"))
	map.show_grounds(grounds)
	for cell: Vector2i in cells:
		_check(map.get_cell_atlas_coords(cell).x == CombatMap.ground_column(CombatMap.WATER_COLUMN, cell), "물을 부은 칸은 물 바닥: %s" % cell)
	_check(map._ground_markers.size() == cells.size(), "물 칸마다 남은 턴을 센다: %d" % map._ground_markers.size())
	map.show_grounds([] as Array[CombatGrounds.Ground])
	_check(drawn.call() == before, "물이 사라지면 원래 바닥으로 돌아온다")


## 불·독안개·기름은 칸을 덮는 바닥 그림이고, 겹치면 기름, 불, 독안개 순서로 쌓인다. 겹친 독안개는 하나로 그리고 가장 오래 남는 기록을 센다.
func _test_hazard_grounds(map: CombatMap) -> void:
	var cell: Vector2i = Vector2i(1, 1)
	var grounds: Array[CombatGrounds.Ground] = []
	for kind: String in ["fog", "oil", "burn", "fog"]:
		grounds.append(CombatGrounds.Ground.new(units[0], cell, kind))
	grounds[0].turns_left = 1
	map.show_grounds(grounds)
	var turns: Dictionary[Vector2i, Dictionary] = CombatMap.hazard_turns(grounds)
	_check(turns.keys() == [cell] and turns[cell] == {"fog": 4, "oil": CombatGrounds.TURNS, "burn": 2},
		"점은 종류마다 가장 오래 남는 기록의 남은 턴을 센다: %s" % [turns])
	var kinds: Array = []
	var pips: Array[Node2D] = []
	for marker: Node2D in map._ground_markers:
		if marker.has_node("Sprite"):
			var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
			_check(sprite.texture == CombatGroundArt.HAZARDS and sprite.region_rect.size == Vector2(CombatGroundArt.TILE)
				and sprite.position + marker.position == map.map_to_surface(cell), "장판 그림은 칸 윗면을 그대로 덮는다")
			kinds.append([marker.get_index(), sprite.get_meta("kind")])
		else:
			pips.append(marker)
	kinds.sort()
	_check(kinds.map(func(row: Array) -> String: return row[1]) == ["oil", "burn", "fog"], "겹친 장판은 기름, 불, 독안개 순서로 쌓인다: %s" % [kinds])
	_check(pips.size() == 1 and pips[0].get_index() > (kinds[-1] as Array)[0], "남은 턴 점은 칸마다 하나이고 그림 위에 보인다")
	var looks: Dictionary[Rect2, bool] = {}
	for near: Vector2i in [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN]:
		looks[CombatGroundArt.hazard_region("burn", near)] = true
	_check(looks.size() == 3, "이웃한 칸은 다른 모습이다")
	_test_linked_grounds(map)
	map.show_grounds([])
	_check(map._ground_markers.is_empty(), "장판이 끝나면 그림과 점이 사라진다")


## 맞닿은 독안개와 기름은 높이가 달라도 한 덩이로 이어진다. 다른 종류나 사이가 비어 닿지 않는 모서리 칸과는 잇지 않는다. 다른 장판과 겹친 독안개는 성긴 그림이다.
func _test_linked_grounds(map: CombatMap) -> void:
	_check(CombatGroundArt.HAZARDS.get_size() == Vector2(CombatGroundArt.LINKED.size(), CombatGroundArt.THIN_FOG_ROW + 1) * Vector2(CombatGroundArt.TILE),
		"그림의 열은 이어진 모양의 수와 같다")
	for links: int in range(256):
		var near: Array[Vector2i] = []
		for index: int in range(8):
			if links >> index & 1:
				near.append(CombatGroundArt.NEIGHBORS[index])
		_check(CombatGroundArt.ground_links(Vector2i.ZERO, near.has) in CombatGroundArt.LINKED, "어떤 이웃에도 모양이 있다: %d" % links)
	# 비트: 위 1, 오른쪽 2, 아래 4, 왼쪽 8, 그 사이 모서리 16(위·오른쪽)부터 시계 방향.
	var block: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
	var cross: Array[Vector2i] = ([Vector2i(1, 1)] as Array[Vector2i]) + CombatGrid.bordering_cells(Vector2i(1, 1))
	_check(CombatGroundArt.ground_links(Vector2i(1, 1), cross.has) == 15 and CombatGroundArt.ground_links(Vector2i(1, 0), cross.has) == 4,
		"십자의 가운데는 네 변이, 끝은 한 변만 이어진다")
	_check(CombatGroundArt.ground_links(Vector2i(0, 0), block.has) == 2 + 4 + 32, "네 칸이 모이면 모서리까지 이어진다")
	_check(CombatGroundArt.ground_links(Vector2i(0, 0), [Vector2i(1, 1)].has) == 0, "모서리만 맞댄 칸은 잇지 않는다")
	var shown: Callable = func(kinds: Dictionary[Vector2i, String]) -> Dictionary:
		var grounds: Array[CombatGrounds.Ground] = []
		for cell: Vector2i in kinds:
			grounds.append(CombatGrounds.Ground.new(units[0], cell, kinds[cell]))
		map.show_grounds(grounds)
		var regions: Dictionary = {}
		for marker: Node2D in map._ground_markers:
			if marker.has_node("Sprite"):
				regions[map.local_to_map(marker.position)] = (marker.get_node("Sprite") as Sprite2D).region_rect
		return regions
	var left: Vector2i = Vector2i(0, 1)
	var right: Vector2i = Vector2i(1, 1)
	for kind: String in ["fog", "oil"]:
		var joined: Dictionary = shown.call({left: kind, right: kind} as Dictionary[Vector2i, String])
		_check(joined[left] == CombatGroundArt.hazard_region(kind, left, 2) and joined[right] == CombatGroundArt.hazard_region(kind, right, 8),
			"%s: 맞닿은 두 칸은 서로 이어진 모양이다" % kind)
		var before: int = map.grid.heights.get(right, 0)
		map.grid.heights[right] = before + 1
		_check(shown.call({left: kind, right: kind} as Dictionary[Vector2i, String]) == joined, "%s: 높이가 달라도 잇는다" % kind)
		map.grid.heights[right] = before
	_check((shown.call({left: "fog", right: "oil"} as Dictionary[Vector2i, String]) as Dictionary)[left]
		== CombatGroundArt.hazard_region("fog", left), "다른 종류와는 잇지 않는다")
	for under: String in ["burn", "oil", "antlion"]:
		map.show_grounds([CombatGrounds.Ground.new(units[0], left, "fog"), CombatGrounds.Ground.new(units[0], left, under)] as Array[CombatGrounds.Ground])
		var fogs: Array = map._ground_markers.filter(func(marker: Node2D) -> bool:
			return marker.has_node("Sprite") and marker.get_node("Sprite").get_meta("kind", "") == "fog")
		_check(fogs.size() == 1 and (fogs[0].get_node("Sprite") as Sprite2D).region_rect == CombatGroundArt.hazard_region("fog", left, 0, true),
			"%s 위의 독안개는 아래가 비치는 그림이다" % under)


## 바위가 구를 길은 칸마다 이어진 띠이고, 부딪힐 유닛의 칸마다 붉은 마름모 하나를 둔다. 제자리에서 멈추면 그 칸에만 마름모를 둔다.
func _test_rock_preview(map: CombatMap) -> void:
	var counts: Callable = func() -> Array[int]:
		var names: Array = map._overlays.map(func(node: Node2D) -> String: return node.name)
		return [names.filter(func(name: String) -> bool: return name.begins_with("RockPath")).size(),
			names.filter(func(name: String) -> bool: return name.begins_with("RockHit")).size()] as Array[int]
	var roll: CombatProps.RockRoll = CombatProps.RockRoll.new()
	roll.cells = [Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i]
	roll.stop_cell = Vector2i(2, 1)
	roll.collisions = [units[0], units[1], units[0]] as Array[CombatUnit]
	map.show_movement([], [], [], Vector2i.ZERO)
	map.show_rock_roll(Vector2i(0, 1), roll)
	_check(counts.call() == ([3, 2] as Array[int]), "바위 길: 출발 칸과 두 칸의 띠, 부딪힐 두 유닛: %s" % [counts.call()])
	map.show_movement([], [], [], Vector2i.ZERO)
	map.show_rock_roll(Vector2i(0, 1), CombatProps.RockRoll.new())
	_check(counts.call() == ([1, 0] as Array[int]), "제자리에서 멈추면 그 칸의 마름모만 보임: %s" % [counts.call()])
	map.show_movement([], [], [], Vector2i.ZERO)
	_check(counts.call() == ([0, 0] as Array[int]), "다른 표시로 바꾸면 바위 길이 사라짐")


## 물과 나무만 움직인다(#1048). 나무는 막별 흔들림 재질을, 다른 소품은 멈춘 재질을 쓴다. 물결은 높이마다 다른 윗면 시작 줄을 따른다.
func _test_map_motion() -> void:
	var sway: Shader = load("res://scenes/combat/art/tree_sway.gdshader") as Shader
	var stage: CombatStage = CombatStage.new()
	stage.scenery[Vector2i(0, 0)] = "tree"
	stage.scenery[Vector2i(2, 0)] = "ruin_wall"
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(3, 2)
	grid.water_cells = [Vector2i(0, 1), Vector2i(1, 1)]
	grid.heights[Vector2i(1, 1)] = -1
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	for act: int in [1, 2, 3]:
		map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet, stage, act)
		var trees: int = 0
		for marker: Node2D in map._blocked_markers:
			var material: ShaderMaterial = (marker.get_node("Sprite") as Sprite2D).material as ShaderMaterial
			_check((material.shader == sway) == marker.get_meta("tree"), "막%d 나무만 흔들림 재질을 쓴다" % act)
			if marker.get_meta("tree"):
				trees += 1
				_check(material.get_shader_parameter("reach") == CombatMap.TREE_SWAY[act].x
					and material.get_shader_parameter("period") == CombatMap.TREE_SWAY[act].y, "막%d 나무의 흔들림 폭과 주기" % act)
		_check(trees == 1, "막%d 나무 하나를 검사" % act)
	for cell: Vector2i in grid.water_cells:
		var ground: ShaderMaterial = map.get_cell_tile_data(cell).material as ShaderMaterial
		_check(map.get_cell_atlas_coords(cell).x >= ground.get_shader_parameter("water_column"), "물 칸의 그림은 물결이 움직이는 열에 있다: %s" % cell)
		_check(ground.get_shader_parameter("surface_top") == (16.0 if grid.height_at(cell) < 0 else 0.0), "물결은 윗면 마름모에서 시작한다: %s" % cell)
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]:
		_check(map.get_cell_atlas_coords(cell).x < CombatMap.WATER_COLUMN, "물이 아닌 칸은 멈춰 있다: %s" % cell)
	map.free()


func _test_movement_overlay() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(4, 2)
	grid.heights[Vector2i(1, 0)] = 1
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var ghost: CombatUnit = CombatUnit.new()
	ghost.is_ally = true
	root.add_child(ghost)
	map.show_movement([Vector2i.ZERO, Vector2i(1, 0)], [Vector2i(2, 0)], [Vector2i(1, 0)], Vector2i.ZERO, [], [], ghost)
	_check(map._overlays.size() == 5, "이동 파랑 면2개·기본 공격 도달 주황 윤곽1개·경로 조각 2개(출발·도착 칸)를 표시")
	var start_piece: Node2D = map._overlays[3] as Node2D
	var path_root: Node2D = map._overlays[4] as Node2D
	_check(path_root.name == "MovementPath" and path_root.z_index == 0 and start_piece.z_index == 0
		and path_root.position == map.map_to_local(Vector2i(1, 0)) and start_piece.position == map.map_to_local(Vector2i.ZERO),
		"이동 경로는 칸마다 바닥 조각으로 유닛과 같이 y 정렬된다(유닛 위를 덮지 않음, #1009)")
	var ghost_sprite: Sprite2D = path_root.get_node_or_null("Ghost") as Sprite2D
	_check(ghost_sprite != null and ghost_sprite.texture == ghost.current_frame_texture()
		and ghost_sprite.material == ghost.art_material() and ghost_sprite.modulate.a < 1.0,
		"도착 칸에 움직일 유닛의 반투명 잔상을 같은 프레임·재질로 세움")
	_check(path_root.get_children().all(func(node: Node) -> bool: return not node is Line2D),
		"경로는 Line2D가 아니라 논리 px 단위로 찍은 바닥 띠")
	ghost.free()
	for index: int in range(2):
		var overlay: Polygon2D = map._overlays[index] as Polygon2D
		_check(overlay.color.a > 0.0 and overlay.color.a <= 0.16, "이동 면 채움이 바닥 재질을 가리지 않음")
		_check(overlay.color.b > overlay.color.g and overlay.color.b > overlay.color.r,
			"이동 가능 칸은 파랑 면 채움을 유지")
		_check(overlay.get_child_count() == 5 and overlay.get_children().all(func(node: Node) -> bool: return node is Line2D),
			"약한 면에 칸 윤곽과 네 꼭짓점 표시를 함께 표시")
		if overlay.get_child_count() == 5:
			var edge: Line2D = overlay.get_child(0) as Line2D
			_check(edge.closed and edge.points == overlay.polygon and is_equal_approx(edge.width, 1.5),
				"윤곽은 기존 바닥 마름모를 닫고 이전보다 1px 굵음(0.5→1.5)")
			var corners: Dictionary[Vector2, bool] = {}
			var inside: bool = true
			var middle: Vector2 = (overlay.polygon[0] + overlay.polygon[2]) / 2.0
			var half: Vector2 = Vector2(absf(overlay.polygon[1].x - overlay.polygon[3].x), absf(overlay.polygon[2].y - overlay.polygon[0].y)) / 2.0
			for corner_index: int in range(1, 5):
				var mark: Line2D = overlay.get_child(corner_index) as Line2D
				corners[mark.points[1]] = true
				inside = inside and mark.points.size() == 3 and not mark.closed and mark.width >= 1.0
				for point: Vector2 in mark.points:
					var offset: Vector2 = (point - middle).abs()
					inside = inside and offset.x / half.x + offset.y / half.y <= 1.0001
			var at_vertices: bool = true
			for vertex: Vector2 in overlay.polygon:
				at_vertices = at_vertices and corners.has(vertex)
			_check(inside and corners.size() == 4 and at_vertices,
				"꼭짓점 표시 4개는 마름모 네 꼭짓점에서 시작하고 바닥 안쪽에만 그려 측면을 칠하지 않음")
			_check(edge.default_color.a > 0.0 and (overlay.get_child(1) as Line2D).default_color.a >= edge.default_color.a,
				"꼭짓점 표시는 윤곽보다 옅지 않음")
		var center: Vector2 = Vector2.ZERO
		for point: Vector2 in overlay.polygon:
			center += point / overlay.polygon.size()
		_check((overlay.position + center).is_equal_approx(map.map_to_surface(Vector2i(index, 0))),
			"높이 있는 바닥 위에도 같은 좌표로 표시")
	var reach_overlay: Polygon2D = map._overlays[2] as Polygon2D
	_check(reach_overlay.has_meta("reach_outline") and is_zero_approx(reach_overlay.color.a) and reach_overlay.get_child_count() == 0
		and (reach_overlay as CombatMap.ThreatCell).line_only and reach_overlay.color.r > reach_overlay.color.b,
		"이동한 뒤 닿는 범위는 면 채움·꺾쇠 없는 주황 외곽선으로 표시")
	# 북쪽은 맵 가장자리라 긋지 않고, 범위 밖 바닥과 닿는 동·남·서 세 변만 긋는다.
	_check(_reach_edges(map) == [[Vector2i(2, 0), Vector2i.RIGHT], [Vector2i(2, 0), Vector2i.DOWN], [Vector2i(2, 0), Vector2i.LEFT]],
		"외곽선은 맵 가장자리 변을 뺀 바깥 변: " + str(_reach_edges(map)))
	# 이동 가능 칸이 없어도 기본 공격 도달 윤곽만 표시할 수 있다.
	map.show_movement([], [Vector2i(2, 0)], [], Vector2i.ZERO)
	_check(map._overlays.size() == 1, "이동 가능 칸 없이 기본 공격 도달 윤곽만 표시")
	# 선택한 동작의 사거리 칸 표시
	map.show_movement([], [], [], Vector2i.ZERO, [], [Vector2i(1, 0), Vector2i(2, 0)])
	_check(map._overlays.size() == 2, "선택한 동작 사거리 칸 수만큼 오버레이 표시")
	var action_overlay: Polygon2D = map._overlays[0] as Polygon2D
	_check(action_overlay.color.a > 0.0 and action_overlay.color.r > action_overlay.color.b and action_overlay.get_child_count() == 5,
		"선택한 동작 사거리 칸은 붉은 계열 면·윤곽·꼭짓점 꺾쇠로 표시")
	map.show_movement([], [], [], Vector2i.ZERO)
	_check(map._overlays.is_empty(), "이동 표시를 닫으면 면·윤곽·경로를 함께 제거")
	map.free()


## 도달 외곽선은 범위의 바깥 둘레 한 줄이다. 안쪽 칸·벽·낭떠러지 둘레와 맵 가장자리에는 긋지 않는다(대각 이동 문서 1-7).
func _test_reach_outline() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(6, 6)
	grid.pits = [Vector2i(1, 1)]
	grid.blocked_cells = [Vector2i(2, 2)]
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	# 왼쪽 위 4×4칸에서 낭떠러지와 벽을 뺀 근접 도달 범위. 왼쪽과 위쪽은 맵 가장자리다.
	var region: Array[Vector2i] = []
	for y: int in range(4):
		for x: int in range(4):
			if Vector2i(x, y) not in [Vector2i(1, 1), Vector2i(2, 2)]:
				region.append(Vector2i(x, y))
	map.show_movement([], region, [], Vector2i.ZERO)
	var expected: Array = [[Vector2i(3, 0), Vector2i.RIGHT], [Vector2i(3, 1), Vector2i.RIGHT], [Vector2i(3, 2), Vector2i.RIGHT],
		[Vector2i(0, 3), Vector2i.DOWN], [Vector2i(1, 3), Vector2i.DOWN], [Vector2i(2, 3), Vector2i.DOWN],
		[Vector2i(3, 3), Vector2i.RIGHT], [Vector2i(3, 3), Vector2i.DOWN]]
	_check(_reach_edges(map) == expected, "도달 외곽선은 오른쪽과 아래쪽 바깥 변 8개뿐: " + str(_reach_edges(map)))
	_check(map._overlays.size() == 7, "바깥 변이 없는 안쪽 칸에는 노드를 만들지 않음: %d" % map._overlays.size())
	map.show_movement([], [], [], Vector2i.ZERO)
	_check(map._overlays.is_empty(), "범위가 비면 외곽선도 사라짐")
	map.free()


## #762: 이동 경로의 기회 공격 사전 경고 아이콘 및 안내 문구(#733).
## 위협 칸 노드는 칸별로 재사용하고, _threat_overlays에는 보이는 노드만 담는다(#840).
func _test_threat_overlay_pool() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(3, 2)
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	map.show_movement([Vector2i(0, 0)], [], [], Vector2i(2, 1))
	map.show_threat([Vector2i(0, 0), Vector2i(1, 0)])
	var first: Array[CombatMap.ThreatCell] = map._threat_overlays.duplicate()
	map.show_threat([Vector2i(1, 0), Vector2i(2, 1)])
	_check(map._threat_overlays.size() == 2 and map._threat_overlays[0] == first[1],
		"같은 칸의 위협 노드를 다시 만들지 않고 재사용")
	_check(not first[0].visible and map._threat_overlays.all(func(o: Node2D) -> bool: return o.visible),
		"빠진 칸의 노드는 숨기고 보이는 칸만 목록에 담음")
	var movement_index: int = map._overlays[0].get_index()
	_check(map._threat_overlays.all(func(o: Node2D) -> bool: return o.get_index() < movement_index),
		"재사용·새 노드 모두 이동 표시 아래에 있음")
	map.show_threat([Vector2i(0, 0)])
	_check(map._threat_overlays.size() == 1 and map._threat_overlays[0] == first[0] and first[0].visible,
		"숨겼던 노드를 다시 보임")
	map.show_threat([])
	_check(map._threat_overlays.is_empty() and not first[0].visible, "빈 목록은 모두 숨김")
	map.free()


func _test_opportunity_attack_warning() -> void:
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var ally: CombatUnit = units[0]
	var enemy: CombatUnit = units[2]
	var ranged_enemy: CombatUnit = units[3]
	var saved_cells: Array[Vector2i] = []
	for unit: CombatUnit in units:
		saved_cells.append(unit.cell)
	var saved_threat: bool = battle.get("threat_visible") as bool
	# 맵 단독 검사: warning_cells 표시와 갱신/초기화 정리.
	var test_grid: CombatGrid = CombatGrid.new()
	test_grid.map_size = Vector2i(4, 3)
	var test_map: CombatMap = CombatMap.new()
	root.add_child(test_map)
	test_map.build_grid(test_grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	test_map.show_movement([Vector2i(1, 0), Vector2i(2, 0)], [], [Vector2i(1, 0), Vector2i(2, 0)],
		Vector2i.ZERO, [Vector2i.ZERO, Vector2i(2, 0)])
	_check(test_map.opportunity_warning_cells() == [Vector2i.ZERO, Vector2i(2, 0)],
		"경고 아이콘이 넘긴 경고 칸마다 표시됨: " + str(test_map.opportunity_warning_cells()))
	test_map.show_movement([Vector2i(1, 0)], [], [], Vector2i.ZERO)
	_check(test_map.opportunity_warning_cells().is_empty(), "show_movement 갱신 시 이전 경고 아이콘이 정리됨")
	test_map.show_movement([], [], [], Vector2i.ZERO)
	_check(test_map._overlays.is_empty(), "show_movement 초기화 시 경고 아이콘 포함 오버레이 전체 정리")
	test_map.free()

	# CombatActions 순수 조회 검사: 실제 move_to와 동일한 유발 조건.
	ally.cell = Vector2i(4, 9)
	units[1].cell = Vector2i(0, 9)
	enemy.cell = Vector2i(4, 8)
	ranged_enemy.cell = Vector2i(3, 8)
	ally.disengaged = false
	ally.stealthed = false
	enemy.reaction_left = 1
	enemy.is_stunned = false
	enemy.fallen = false
	ranged_enemy.reaction_left = 1
	var walk_path: Array[Vector2i] = [Vector2i(3, 9), Vector2i(2, 9)]
	var reactors: Array[CombatUnit] = actions.move_reactors(ally, walk_path)
	var depart_cells: Array[Vector2i] = actions.move_opportunity_cells(ally, walk_path)
	_check(reactors == [enemy] and depart_cells == [Vector2i(3, 9)],
		"근접 적의 주변을 벗어나면 반응 적과 벗어난 걸음의 출발 칸 반환 (원거리 적은 제외): " + str(reactors) + " " + str(depart_cells))
	_check(actions.opportunity_note(reactors) == "기회 공격 1명",
		"기회 공격 안내 문구는 기존 점프 표기와 일관: " + actions.opportunity_note(reactors))
	# 같은 적의 반응은 경로 중 한 번만 소모된다(나갔다 돌아와 다시 나가도 중복 계산하지 않음).
	var loop_path: Array[Vector2i] = [Vector2i(3, 9), Vector2i(2, 9), Vector2i(3, 9), Vector2i(2, 9)]
	_check(actions.move_reactors(ally, loop_path) == [enemy]
		and actions.move_opportunity_cells(ally, loop_path) == [Vector2i(3, 9)],
		"한 경로에서 같은 적의 반응이 소모되면 중복 계산하지 않음")
	# 도착 칸이 여전히 그 적의 주변이면 발동하지 않는다(대각 이동 문서 1-2).
	var around_path: Array[Vector2i] = [Vector2i(3, 9)]
	_check(CombatGrid.distance(around_path[0], enemy.cell) == 1 and actions.move_reactors(ally, around_path).is_empty()
		and actions.move_opportunity_cells(ally, around_path).is_empty(),
		"적 둘레를 돌아 주변 칸에 남는 걸음은 기회 공격을 부르지 않음")
	# 주변이 아닌 칸에서 들어오는 걸음은 발동하지 않고, 주변을 지나 (5, 9)에서 나갈 때 발동한다.
	ally.cell = Vector2i(2, 9)
	var pass_path: Array[Vector2i] = [Vector2i(3, 9), Vector2i(4, 9), Vector2i(5, 9), Vector2i(6, 9)]
	_check(actions.move_reactors(ally, pass_path) == [enemy]
		and actions.move_opportunity_cells(ally, pass_path) == [Vector2i(5, 9)],
		"주변을 지나가는 길은 주변을 벗어나는 걸음의 출발 칸만 계산")
	var enter_path: Array[Vector2i] = [Vector2i(3, 9)]
	_check(actions.move_reactors(ally, enter_path).is_empty() and actions.move_opportunity_cells(ally, enter_path).is_empty(),
		"주변 칸으로 들어오기만 하는 걸음은 기회 공격을 부르지 않음")
	# 괴력의 사내(전사)가 반응하면 이동 정지 안내를 함께 표시한다.
	_check(actions.opportunity_note([ally]) == "기회 공격 1명 · 이동 정지",
		"이동 정지 패시브 보유 반응자는 안내에 이동 정지 포함: " + actions.opportunity_note([ally]))
	# 면제·은신·반응 소진·기절·넘어짐·전투 불능이면 포함하지 않는다.
	ally.cell = Vector2i(4, 9)
	ally.disengaged = true
	_check(actions.move_reactors(ally, walk_path).is_empty(), "기회 공격 면제 시 반응 없음")
	ally.disengaged = false
	ally.stealthed = true
	_check(actions.move_reactors(ally, walk_path).is_empty(), "은신 시 반응 없음")
	ally.stealthed = false
	enemy.reaction_left = 0
	_check(actions.move_reactors(ally, walk_path).is_empty(), "적 반응 소진 시 반응 없음")
	enemy.reaction_left = 1
	enemy.is_stunned = true
	_check(actions.move_reactors(ally, walk_path).is_empty(), "적 기절 시 반응 없음")
	enemy.is_stunned = false
	enemy.fallen = true
	_check(actions.move_reactors(ally, walk_path).is_empty(), "적 넘어짐 시 반응 없음")
	enemy.fallen = false
	var saved_enemy_hp: int = enemy.hit_points
	enemy.hit_points = 0
	_check(actions.move_reactors(ally, walk_path).is_empty(), "적 전투 불능 시 반응 없음")
	enemy.hit_points = saved_enemy_hp

	# 전투 화면 통합: 적 위협 범위(T)가 꺼져 있어도 걷기·점프 미리보기에서 경고 아이콘과 안내가 표시된다.
	battle.set("threat_visible", false)
	selection.reset()
	selection.choose_move(ally, actions, Vector2i(2, 9))
	battle.call("_update_turn_ui")
	_check(map.opportunity_warning_cells() == [Vector2i(3, 9)],
		"걷기 미리보기에서 실제 기회 공격이 발생하는 출발 칸에만 경고 아이콘 표시: " + str(map.opportunity_warning_cells()))
	_check(hud.preview_label.visible and "기회 공격 1명" in hud.preview_label.text,
		"걷기 미리보기 우측 안내에 기회 공격 N명 표시: " + hud.preview_label.text)
	# 면제 상태면 아이콘과 문구 모두 표시하지 않는다.
	ally.disengaged = true
	battle.call("_update_turn_ui")
	_check(map.opportunity_warning_cells().is_empty() and "기회 공격" not in hud.preview_label.text,
		"면제 상태에서는 경고 아이콘과 안내 문구를 표시하지 않음")
	ally.disengaged = false
	# 점프 미리보기: 출발 칸 이탈로 기회 공격 유발 시 출발 칸 위에 경고 아이콘 표시.
	selection.reset()
	selection.choose_action(ally, actions, "jump")
	selection.choose_landing(ally, actions, Vector2i(2, 9))
	battle.call("_update_turn_ui")
	_check(selection.selected_action == "jump" and map.opportunity_warning_cells() == [Vector2i(4, 9)] and "기회 공격 1명" in hud.preview_label.text,
		"점프 미리보기에서 기회 공격 유발 시 출발 칸에 경고 아이콘과 안내 표시: " + str(map.opportunity_warning_cells()))
	enemy.reaction_left = 0
	battle.call("_update_turn_ui")
	_check(map.opportunity_warning_cells().is_empty() and "기회 공격" not in hud.preview_label.text,
		"적 반응이 없으면 점프 경고 아이콘과 안내를 표시하지 않음")
	enemy.reaction_left = 1
	# 무빙샷 도약 미리보기는 기회 공격을 유발하지 않으므로 경고 아이콘과 안내 없음.
	selection.reset()
	ally.moving_shot_ready = true
	selection.offer_moving_shot(ally, ally)
	selection.choose_landing(ally, actions, Vector2i(3, 9))
	battle.call("_update_turn_ui")
	_check(map.opportunity_warning_cells().is_empty() and "기회 공격" not in hud.preview_label.text,
		"무빙샷 도약 미리보기에는 기회 공격 경고 없음")
	ally.moving_shot_ready = false
	# 미리보기 취소 시 경고 아이콘 정리.
	selection.reset()
	battle.call("_update_turn_ui")
	_check(map.opportunity_warning_cells().is_empty(), "미리보기 해제 시 경고 아이콘 정리")
	for index: int in range(units.size()):
		units[index].cell = saved_cells[index]
	battle.set("threat_visible", saved_threat)
	battle.call("_update_turn_ui")


## #623: 행동 유닛 발밑 칸 표시(#516 1절). 맵 함수 단독 검사.
func _test_turn_tile_map() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(3, 2)
	grid.heights[Vector2i(1, 0)] = 1
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(is_equal_approx(CombatMap.TURN_TILE_FADE_TIME, 0.2), "발밑 칸 나타남의 기본 시간은 0.2초")
	map.show_movement([Vector2i(1, 0)], [], [], Vector2i.ZERO)
	map.show_turn_tile(Vector2i(1, 0), true)
	var tile: Polygon2D = map._turn_tile
	_check(tile != null and tile.visible, "발밑 칸 표시가 그려짐")
	if tile == null:
		map.free()
		return
	var center: Vector2 = Vector2.ZERO
	for point: Vector2 in tile.polygon:
		center += point / tile.polygon.size()
	_check(tile.polygon.size() == 4 and (tile.position + center).is_equal_approx(map.map_to_surface(Vector2i(1, 0))),
		"높이 있는 바닥에서도 칸 윗면 가운데에 마름모를 그림")
	_check(tile.color.is_equal_approx(Color(Color("f4cf69"), 0.25)), "채움은 금색 #f4cf69 알파 0.25")
	var border: Line2D = tile.get_child(0) as Line2D
	_check(tile.get_child_count() == 1 and border != null and border.closed and border.points == tile.polygon
		and is_equal_approx(border.width, 1.0) and border.default_color.is_equal_approx(Color("f4cf69")),
		"테두리는 닫힌 금색 1px 선 하나이고 꺾쇠는 없음")
	_check(tile.z_index <= 0, "유닛 가림 마커보다 아래")
	_check(tile.get_index() == map.get_child_count() - 1, "같은 칸의 이동 범위 면보다 위(맵 자식의 맨 뒤)")
	_check(is_zero_approx(tile.modulate.a), "나타남은 알파 0에서 시작")
	var tween: Tween = map._turn_tile_tween
	_check(tween != null and tween.is_valid(), "나타남은 Tween으로 진행")
	if tween != null:
		tween.pause()
		var expected: float = CombatPresentation.duration(CombatMap.TURN_TILE_FADE_TIME)
		tween.custom_step(expected - 0.002)
		_check(tile.modulate.a > 0.0 and tile.modulate.a < 1.0, "나타남이 끝나기 직전에는 알파가 1 미만")
		tween.custom_step(0.004)
		_check(is_equal_approx(tile.modulate.a, 1.0), "계수 적용 시간 %s초 뒤 알파 1" % expected)
		# 위치만 옮기는 갱신은 나타남을 다시 돌리지 않는다.
		map.show_turn_tile(Vector2i(2, 1), false)
		_check(is_equal_approx(tile.modulate.a, 1.0), "위치만 옮기면 알파를 건드리지 않음")
	var moved: Vector2 = Vector2.ZERO
	for point: Vector2 in tile.polygon:
		moved += point / tile.polygon.size()
	_check((tile.position + moved).is_equal_approx(map.map_to_surface(Vector2i(2, 1))), "칸을 옮기면 새 칸 윗면으로 이동")
	# 나타남 도중의 위치 갱신은 진행 중인 알파를 그대로 둔다.
	map.show_turn_tile(Vector2i(0, 0), true)
	var running: Tween = map._turn_tile_tween
	running.pause()
	running.custom_step(0.05)
	var halfway: float = tile.modulate.a
	map.show_turn_tile(Vector2i(1, 1), false)
	_check(is_equal_approx(tile.modulate.a, halfway) and map._turn_tile_tween == running and running.is_valid(),
		"나타남 도중에 위치만 옮겨도 알파와 Tween을 건드리지 않음")
	map.show_turn_tile(Vector2i(-1, -1), false)
	_check(not tile.visible, "(-1, -1)이면 숨김")
	map.show_turn_tile(Vector2i(0, 0), false)
	_check(tile.visible, "다시 부르면 보임")
	map.show_movement([], [], [], Vector2i.ZERO)
	map.show_threat([Vector2i(0, 0)])
	_check(map._overlays.is_empty() and tile.get_index() == map.get_child_count() - 1,
		"이동 면 없이 위협 면을 그려도 발밑 칸이 맵 자식의 맨 뒤")
	map.show_threat([])
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(not map._turn_tile.visible, "격자를 다시 만들면 숨겨짐")
	map.show_turn_tile(Vector2i(0, 1), false)
	var rebuilt: Vector2 = Vector2.ZERO
	for point: Vector2 in map._turn_tile.polygon:
		rebuilt += point / map._turn_tile.polygon.size()
	_check(map._turn_tile.visible and (map._turn_tile.position + rebuilt).is_equal_approx(map.map_to_surface(Vector2i(0, 1))),
		"격자를 다시 만든 뒤에도 새 격자에 맞게 그려짐")
	map.free()
	await process_frame


func _edge_count(border: int) -> int:
	var count: int = 0
	for bit: int in range(4):
		count += border >> bit & 1
	return count


## 높은 땅 뒤: 한 단 낮은 뒤 칸은 보이므로 그 칸이 둘레를 긋고, 두 단 낮은 뒤 칸은 가리므로 높은 칸의 모서리에도 긋는다.
func _test_threat_behind_height() -> void:
	for drop: int in [1, 2]:
		var grid: CombatGrid = CombatGrid.new()
		grid.map_size = Vector2i(1, 3)
		grid.heights = {Vector2i(0, 2): drop}
		var map: CombatMap = CombatMap.new()
		root.add_child(map)
		map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
		map.show_threat([Vector2i(0, 1), Vector2i(0, 2)])
		_check((map._threat_overlays[0].border & 1) == 1 and (map._threat_overlays[1].border & 1) == drop - 1,
			"뒤 칸이 %d단 낮을 때 뒤쪽 선" % drop)
		# 범위 밖의 높은 땅이 앞을 막으면 낮은 칸의 선이 가리므로 높은 땅의 모서리에 긋는다.
		map.show_threat([Vector2i(0, 0), Vector2i(0, 1)])
		_check((map._threat_overlays[1].border & 4) == 0 and map._threat_gaps.size() == 1
			and map._threat_gaps[0].position == map.map_to_local(Vector2i(0, 2)) and map._threat_gaps[0].ledge == 1
			and map._threat_gaps[0].border == 0 and is_zero_approx(map._threat_gaps[0].color.a),
			"앞을 막은 %d단 높은 땅의 모서리에 선" % drop)
		map.show_threat([Vector2i(0, 1), Vector2i(0, 2)])
		_check(map._threat_gaps.is_empty() and map._threat_overlays[1].ledge == 0, "높은 땅이 범위에 들면 옮긴 선은 지워짐")
		map.free()
	# 동쪽을 막은 높은 땅은 그 땅의 서쪽 모서리에 긋는다.
	var side_grid: CombatGrid = CombatGrid.new()
	side_grid.map_size = Vector2i(2, 1)
	side_grid.heights = {Vector2i(1, 0): 1}
	var side_map: CombatMap = CombatMap.new()
	root.add_child(side_map)
	side_map.build_grid(side_grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	side_map.show_threat([Vector2i(0, 0)])
	_check((side_map._threat_overlays[0].border & 2) == 0 and side_map._threat_gaps.size() == 1 and side_map._threat_gaps[0].ledge == 8,
		"동쪽을 막은 높은 땅의 서쪽 모서리에 선")
	side_map.free()


## 낭떠러지마다 테두리를 하나 두고, 높은 땅에 가린 둘레는 뛰거나 미는 동작을 고를 때만 비춘다.
func _test_pit_rims() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(4, 4)
	grid.pits = [Vector2i(1, 1), Vector2i(2, 1)]
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	var floors: TileSet = load("res://scenes/combat/floor_tiles.tres") as TileSet
	map.build_grid(grid, floors)
	var rims: Array = map.pit_rims.get_children().filter(func(node: Node) -> bool: return node.name != &"Hidden")
	_check(rims.size() == 2 and rims[0].position == map.map_to_local(Vector2i(1, 1)), "낭떠러지 칸마다 테두리 하나")
	var hole: Image = _rim_image(rims[0])
	_check(hole.get_pixel(32, 24).is_equal_approx(CombatMap.OUTER_COLOR) and hole.get_pixel(48, 12).get_luminance() > hole.get_pixel(48, 20).get_luminance(),
		"낭떠러지 벽은 아래로 갈수록 어두워져 바닥이 보이지 않음")
	_check(hole.get_pixel(63, 0).a == 0.0, "낭떠러지 그림은 제 칸 밖을 칠하지 않음")
	_check(rims[0].material == CombatPitRims.PIXEL_ART, "낭떠러지 도트도 땅과 같은 셰이더로 그림")
	_check(rims[0].sprite_frames.get_frame_count(&"default") == 1, "물이 닿지 않는 낭떠러지는 움직이지 않음")
	grid.water_cells = [Vector2i(0, 1)]
	map.build_grid(grid, floors)
	var falls: AnimatedSprite2D = map.pit_rims.get_child(1) as AnimatedSprite2D
	_check(falls.is_playing() and falls.sprite_frames.get_frame_count(&"default") == CombatPitRims.FALL_FRAMES, "물이 닿은 낭떠러지에는 물이 떨어짐")
	grid.water_cells = []
	map.build_grid(grid, floors)
	_check(map.pit_rims.hidden_dots.is_empty(), "평지의 낭떠러지에는 가린 둘레가 없음")
	grid.heights = {Vector2i(0, 1): 1, Vector2i(1, 0): 2}
	map.build_grid(grid, floors)
	var walled: Image = _rim_image(map.pit_rims.get_child(1))
	var lip: Color = CombatPitRims.COLORS.get_image().get_pixel(0, 0)
	_check(range(20, 44).all(func(x: int) -> bool: return range(0, 12).all(func(y: int) -> bool: return not walled.get_pixel(x, y).is_equal_approx(lip))),
		"뒤쪽 땅이 모두 높으면 그 벽이 턱 없이 아래로 이어짐")
	# 구멍의 x=40은 뒤쪽 칸 (1, 0) 그림의 x=8이고, 높이 2의 벽 32도트 바로 아래다.
	var bricks: Image = (load("res://scenes/combat/art/terrain/wall.png") as Texture2D).get_image()
	_check(walled.get_pixel(40, 4).to_html() == bricks.get_pixel(8, 32).darkened(CombatMap.SIDE_SHADE_LEFT + 32 * 0.003).to_html(), "구멍 속 벽돌은 위쪽 벽의 줄과 밝기를 이어 감")
	grid.heights = {Vector2i(1, 2): 2, Vector2i(2, 2): 2, Vector2i(3, 2): 2, Vector2i(2, 3): 2, Vector2i(3, 3): 2}
	map.build_grid(grid, floors)
	_check(not map.pit_rims.hidden_dots.is_empty() and not (map.pit_rims.get_node("Hidden") as Node2D).visible,
		"높은 땅 뒤에 가린 둘레가 있어도 평소에는 비추지 않음")
	map.free()
	for action: String in ["jump", "shove", "steel_charge", "bow_bash"]:
		_check(CombatPitRims.hints_for(action), "%s: 낭떠러지가 중요한 동작" % action)
	_check(not CombatPitRims.hints_for("move") and not CombatPitRims.hints_for("attack"), "걷기와 공격에는 비추지 않음")


func _rim_image(rim: AnimatedSprite2D) -> Image:
	return rim.sprite_frames.get_frame_texture(&"default", 0).get_image()


## 빈 칸을 앞의 사물이 가리면 조금 비치고, 기름이나 위험한 칸이나 가리킨 칸이면 더 비친다. 상태가 사라지면 되돌아온다.
func _test_cells_behind_props() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(4, 4)
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(2, 2), "crate")
	map.show_props([crate])
	var marker: Node2D = map.prop_marker(crate)
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, CombatMap.EMPTY_OCCLUDER_ALPHA), "뒤가 빈 칸이면 조금 비침")
	map.point_at(Vector2i(1, 1))
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "가린 칸을 가리키면 더 비침")
	map.point_at(Vector2i(3, 3))
	_check(is_equal_approx(marker.modulate.a, CombatMap.EMPTY_OCCLUDER_ALPHA), "다른 칸을 가리키면 되돌아옴")
	grid.blocked_cells = [Vector2i(1, 1)]
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, 1.0), "뒤가 벽이면 보일 빈 칸이 없어 그대로")
	grid.blocked_cells = []
	map.reveal_units([])
	map.show_grounds([CombatGrounds.Ground.new(null, Vector2i(1, 1), "oil")])
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "뒤 칸의 기름을 가린 상자는 비침")
	map.show_grounds([])
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, CombatMap.EMPTY_OCCLUDER_ALPHA), "기름이 사라지면 되돌아옴")
	var caster: CombatUnit = CombatUnit.new()
	for sand: String in CombatGrounds.SAND_KINDS:
		map.show_grounds([CombatGrounds.Ground.new(caster, Vector2i(1, 1), sand)])
		map.reveal_units([])
		_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "뒤 칸의 %s을 가린 상자도 비침" % sand)
	map.show_grounds([])
	map.reveal_units([])
	caster.free()
	map.show_threat_counts({Vector2i(1, 1): 2})
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA) and map.threat_counts.get_child_count() == 1, "붉은 칸을 가린 상자도 비침")
	map.show_threat_counts({})
	_check(is_equal_approx(marker.modulate.a, CombatMap.EMPTY_OCCLUDER_ALPHA) and map.threat_counts.get_child_count() == 0, "붉은 칸을 끄면 되돌아옴")
	# 튜토리얼이 같은 장식을 비추는 동안 붉은 칸을 꺼도 비친 채로 있고, 튜토리얼이 끝나면 되돌아온다.
	map.show_threat_counts({Vector2i(1, 1): 2})
	map.fade_in_front_of(Vector2i(1, 1))
	map.show_threat_counts({})
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "붉은 칸을 꺼도 튜토리얼이 비춘 상자는 비친 채로 남음")
	map.show_threat_counts({Vector2i(1, 1): 2})
	map.restore_faded()
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "튜토리얼이 끝나도 붉은 칸을 가린 상자는 비친 채로 남음")
	map.show_threat_counts({})
	_check(is_equal_approx(marker.modulate.a, CombatMap.EMPTY_OCCLUDER_ALPHA), "둘 다 끝나면 되돌아옴")
	map.free()


func _test_threat_overlay() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(3, 2)
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	map.show_threat([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 1)])
	_check(map._threat_overlays.size() == 3, "위협 칸 수만큼 표시를 그림")
	var reddish: bool = true
	for overlay: Polygon2D in map._threat_overlays:
		reddish = reddish and overlay.color.r > overlay.color.b and overlay.color.r > overlay.color.g and overlay.color.a <= 0.1
	_check(reddish, "위협 면은 붉은 계열이고 아주 옅어 바닥 재질을 가리지 않음")
	# 선은 범위의 바깥 가장자리에만 긋는다. (0, 0)·(1, 0)은 맞닿은 변이 없고, (2, 1)은 둘과 변을 맞대지 않아 네 변이 모두 바깥이다.
	_check(map._threat_overlays.map(func(overlay: CombatMap.ThreatCell) -> int: return _edge_count(overlay.border)) == [3, 3, 4],
		"위협 선은 안쪽 변을 빼고 바깥 변에만 긋는다")
	map.show_threat([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)])
	_check(map._threat_overlays.map(func(overlay: CombatMap.ThreatCell) -> int: return _edge_count(overlay.border)) == [2, 1, 2, 2, 1, 2],
		"맵을 다 덮는 범위는 맵 둘레에만 선이 남는다")
	# 설 수 없는 칸: 옆 바닥이 모두 범위 안이면 안으로 쳐 둘레를 잇고, 아니면 그 앞에서 선을 긋는다.
	grid.blocked_cells = [Vector2i(1, 0)]
	map.show_threat([Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)])
	_check(map._threat_overlays.size() == 5 and map._threat_gaps.size() == 1 and is_zero_approx(map._threat_gaps[0].color.a)
		and (map._threat_overlays + map._threat_gaps).map(func(overlay: CombatMap.ThreatCell) -> int: return _edge_count(overlay.border)) == [2, 2, 2, 1, 2, 1],
		"범위에 둘러싸인 바위 칸은 면 없이 둘레 선만 이어 준다")
	map.show_threat([Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)])
	_check(map._threat_gaps.is_empty()
		and map._threat_overlays.map(func(overlay: CombatMap.ThreatCell) -> int: return _edge_count(overlay.border)) == [3, 2, 3],
		"일부만 닿은 바위 칸은 범위 밖으로 친다")
	map.show_threat([Vector2i(1, 0), Vector2i(1, 1)])
	_check(is_zero_approx(map._threat_overlays[0].color.a) and map._threat_overlays[0].border == 0,
		"범위에 들어온 벽 칸도 밖으로 치면 면과 선이 없다")
	grid.blocked_cells = []
	map.show_threat([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 1)])
	map.show_movement([Vector2i(0, 0)], [], [], Vector2i(2, 1))
	_check(map._threat_overlays.size() == 3 and map._overlays.size() == 1, "이동 표시를 바꿔도 위협 표시는 그대로")
	var movement_index: int = map._overlays[0].get_index()
	_check(map._threat_overlays.all(func(overlay: Node2D) -> bool: return overlay.get_index() < movement_index),
		"이동 표시가 나중에 와도 위협 표시 위에 그림")
	map.show_threat([Vector2i(1, 1)])
	_check(map._threat_overlays.size() == 1 and map._overlays.size() == 1
		and map._threat_overlays[0].get_index() < map._overlays[0].get_index(),
		"위협 표시를 다시 그려도 이동 표시 아래에 있음")
	map.show_movement([], [], [], Vector2i.ZERO)
	_check(map._threat_overlays.size() == 1, "이동 표시를 지워도 위협 표시는 그대로")
	map.show_threat([])
	_check(map._threat_overlays.is_empty(), "빈 목록으로 위협 표시를 지움")
	map.show_threat([Vector2i(0, 0)])
	map.build_grid(CombatGrid.new(), load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(map._threat_overlays.is_empty(), "맵을 다시 만들면 위협 표시도 지움")
	map.free()


## #392: 높이가 다른 이웃 칸의 윗면 경계. 실제로 그린 두 배 밀도 텍스처의 가장자리 도트를 읽는다.
func _test_height_edges() -> void:
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(4, 4)
	grid.heights[Vector2i(1, 1)] = 1
	grid.heights[Vector2i(2, 2)] = 2
	grid.heights[Vector2i(3, 1)] = 1
	grid.pits.append(Vector2i(3, 0))
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var markers: Dictionary[Vector2i, Node2D] = {}
	for marker: Node2D in map._height_edges:
		markers[map.local_to_map(marker.position)] = marker
	_check(not markers.has(Vector2i(0, 3)) and not markers.has(Vector2i.ZERO),
		"같은 높이와 맵 밖 가장자리에는 경계를 더하지 않음")
	for cell: Vector2i in markers:
		var sprite: Sprite2D = markers[cell].get_node("Sprite") as Sprite2D
		_check((markers[cell].position + sprite.position).is_equal_approx(map.map_to_surface(cell))
			and sprite.texture.get_size() == Vector2(map.tile_set.tile_size * 2) and sprite.scale == Vector2.ONE * 0.5
			and sprite.material == preload("res://scenes/combat/art/pixel_art.tres"),
			"경계는 바닥 원본과 같은 두 배 밀도로 윗면에 맞춤: %s" % cell)
	var up: Vector2i = Vector2i(0, -1)
	var dark: Callable = func(color: Color) -> bool: return color.a > 0.0 and color.get_luminance() < 0.2
	var light: Callable = func(color: Color) -> bool: return color.a > 0.0 and color.get_luminance() > 0.8
	var one: Array[Color] = _edge_bands(map, markers, Vector2i(1, 1), up)
	_check(dark.call(one[0]) and light.call(one[1]) and one[2].a == 0.0,
		"뒤쪽 높이 차1은 어두운 선과 밝은 선 한 쌍")
	var two: Array[Color] = _edge_bands(map, markers, Vector2i(2, 2), up)
	_check(dark.call(two[0]) and light.call(two[1]) and dark.call(two[2]) and light.call(two[3]) and two[4].a == 0.0,
		"뒤쪽 높이 차2 이상은 두 쌍으로 차1과 구분")
	var front: Array[Color] = _edge_bands(map, markers, Vector2i(1, 1), Vector2i(1, 0))
	_check(light.call(front[0]) and front[1].a == 0.0, "앞쪽 내리막은 옆면 위에 밝은 윗면 끝선")
	var foot: Array[Color] = _edge_bands(map, markers, Vector2i(1, 2), up)
	var tall: Array[Color] = _edge_bands(map, markers, Vector2i(2, 3), up)
	_check(dark.call(foot[0]) and foot[1].a < foot[0].a and foot[2].a == 0.0 and tall[2].a > 0.0 and tall[3].a == 0.0,
		"뒤쪽 높은 이웃의 발치에 접지 그림자, 차2 이상은 더 넓음")
	_check(_edge_bands(map, markers, Vector2i(2, 1), Vector2i(0, 1))[0].a == 0.0,
		"앞쪽 높은 이웃이 덮는 가장자리는 그리지 않음")
	_check(_edge_bands(map, markers, Vector2i(3, 1), up)[0].a == 0.0
		and dark.call(_edge_bands(map, markers, Vector2i(3, 1), Vector2i(-1, 0))[0]),
		"낭떠러지 쪽은 기존 표시를 유지하고 바닥 이웃만 경계 표시")
	map.show_movement([Vector2i(1, 1)], [], [], Vector2i(1, 1))
	_check(map._overlays[0].get_index() > markers[Vector2i(1, 1)].get_index(),
		"같은 칸의 이동 범위 면·윤곽은 높이 경계 위에 그림")
	var old: Node2D = markers[Vector2i(1, 1)]
	map.build_grid(CombatGrid.new(), load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(map._height_edges.is_empty() and not is_instance_valid(old), "맵을 다시 만들면 이전 높이 경계를 제거")
	map.free()


## cell에서 direction 이웃 쪽 윗면 가장자리의 도트를 바깥 줄부터 다섯 줄 읽는다. 마름모 가로 기울기는 2도트/줄이다.
func _edge_bands(map: CombatMap, markers: Dictionary[Vector2i, Node2D], cell: Vector2i,
		direction: Vector2i) -> Array[Color]:
	var bands: Array[Color] = []
	bands.resize(5)
	bands.fill(Color.TRANSPARENT)
	if not markers.has(cell):
		return bands
	var image: Image = (markers[cell].get_node("Sprite") as Sprite2D).texture.get_image()
	var delta: Vector2 = map.map_to_local(cell + direction) - map.map_to_local(cell)
	var half: Vector2i = image.get_size() / 2
	var row: int = half.y / 2
	var y: int = image.get_height() - 1 - row if delta.y > 0 else row
	for band: int in range(5):
		var x: int = half.x + row * 2 - band * 2 if delta.x > 0 else half.x - 1 - row * 2 + band * 2
		bands[band] = image.get_pixel(x, y)
	return bands


func _test_square_map() -> void:
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	_check(map.get_used_cells().size() == 100, "사각 맵은100칸")
	var source: TileSetAtlasSource = map.tile_set.get_source(map.get_cell_source_id(Vector2i.ZERO)) as TileSetAtlasSource
	var material: ShaderMaterial = source.get_tile_data(map.get_cell_atlas_coords(Vector2i.ZERO), 0).material as ShaderMaterial
	_check(material != null, "지형 타일에 실제 고밀도 원본 렌더를 연결한다")
	if material == null:
		return
	var detail: Texture2D = material.get_shader_parameter("detail_texture") as Texture2D
	_check(detail.get_width() == source.texture.get_width() * 2,
		"지형도 논리 크기 두 배의 실제 도트 디테일을 보존한다")
	_check(source.get_runtime_texture().get_size() == source.texture.get_size(),
		"실제 타일 UV와 고밀도 원본 UV의 전체 크기가 일치한다")
	for index: int in range(8):
		var region: Rect2i = source.get_runtime_tile_texture_region(Vector2i(index, 0), 0)
		_check(region == Rect2i(Vector2i(index * source.texture_region_size.x, 0), source.texture_region_size),
			"실제 타일 UV가 원본의 테두리까지 보존한다: %d" % index)
	var colors: Dictionary[int, bool] = {}
	var floor_image: Image = detail.get_image()
	for y: int in range(floor_image.get_height()):
		for x: int in range(floor_image.get_width()):
			var color: Color = floor_image.get_pixel(x, y)
			if color.a > 0.0:
				colors[color.to_rgba32()] = true
	_check(colors.size() > 16, "평면 색 도형 대신 실제 바닥·벽 도트 텍스처를 사용한다")
	for id: String in ["crate", "rock", "tree", "ruin_wall", "cottage"]:
		var path: String = "res://scenes/combat/art/props/%s.png" % id
		_check(ResourceLoader.exists(path), "실제 지형 오브젝트 PNG: " + id)
		if ResourceLoader.exists(path):
			var image: Image = (load(path) as Texture2D).get_image()
			var size: Vector2i = Vector2i(128, 128) if id == "cottage" else (
				Vector2i(64, 96) if id == "tree" else Vector2i(64, 64))
			_check(image.get_size() == size and image.get_pixel(0, 0).a == 0.0,
				"지형 오브젝트의 고밀도 캔버스와 투명 배경: " + id)
	_check(map.tile_set.tile_shape == TileSet.TILE_SHAPE_ISOMETRIC
		and map.tile_set.tile_size == Vector2i(32, 16), "사각 논리 칸을32×16 마름모로 표시")
	for cell: Vector2i in map.get_used_cells():
		_check(map.local_to_map(map.map_to_local(cell)) == cell, "사각 중심 클릭의 좌표 왕복")
		var visual_neighbors: Array[Vector2i] = map.get_surrounding_cells(cell)
		var neighbors: Array[Vector2i] = CombatGrid.bordering_cells(cell)
		_check(visual_neighbors.size() == 4 and neighbors.size() == 4,
			"표시와 전투 판정 모두 인접4칸")
		for neighbor: Vector2i in visual_neighbors:
			_check(neighbors.has(neighbor) and CombatGrid.distance(cell, neighbor) == 1,
				"Godot 타일 이웃과 전투 인접 판정 일치")


## 옮기는 동안 앞 칸의 바닥이 발을 가리지 않게 깊이 기준점은 앞 칸에 있고, 그림은 두 칸 사이를 지난다(CombatMap.slide_unit).
## 앞쪽에 뒤 칸보다 높은 칸이나 사물이 있으면 그것이 유닛을 가려야 하므로 기준점도 함께 옮긴다.
func _test_step_depth() -> void:
	var map: CombatMap = battle.map
	var grid: CombatGrid = actions.grid
	var unit: CombatUnit = units[0]
	var heights: Dictionary[Vector2i, int] = grid.heights.duplicate()
	var from: Vector2i = Vector2i(4, 4)
	var none: Array[CombatGrid.Prop] = []
	# [도착 칸, 바꿀 칸, 그 칸의 높이(-1이면 상자를 놓음), 기준점을 앞 칸에 두는지]
	for step: Array in [
		[Vector2i(4, 3), from, 0, true], [Vector2i(4, 5), from, 0, true],
		[Vector2i(4, 3), Vector2i(4, 3), 1, true], [Vector2i(4, 3), from, 1, false],
		[Vector2i(4, 5), from, 1, true], [Vector2i(4, 5), Vector2i(4, 5), 1, false],
		[Vector2i(4, 3), Vector2i(5, 3), 1, false], [Vector2i(4, 5), Vector2i(5, 4), 1, false],
		[Vector2i(4, 3), Vector2i(5, 3), -1, false], [Vector2i(4, 5), Vector2i(5, 4), -1, false],
		[Vector2i(4, 3), Vector2i(3, 3), -1, true],
	]:
		for y: int in range(2, 7):
			for x: int in range(2, 7):
				grid.heights[Vector2i(x, y)] = 0
		grid.heights[step[1]] = maxi(0, step[2])
		var crate: Array[CombatGrid.Prop] = [CombatGrid.Prop.new(step[1], "crate")]
		map.show_props(crate if step[2] == -1 else none)
		map.place_unit(unit, from)
		var start: Vector2 = map.map_to_surface(from)
		var end: Vector2 = map.map_to_surface(step[0])
		var tween: Tween = create_tween().set_parallel()
		tween.pause()
		map.slide_unit(tween, unit, step[0], 1.0)
		_check(is_equal_approx(unit.position.y + unit.floor_offset_y, start.y), "옮기기 시작할 때 그림이 튀지 않음: %s" % [step])
		tween.custom_step(0.5)
		var ground: Vector2 = map.map_to_local(from)
		var goal: Vector2 = map.map_to_local(step[0])
		_check(is_equal_approx(unit.position.y, maxf(ground.y, goal.y) if step[3] else (ground.y + goal.y) / 2.0)
			and (unit.position + Vector2(0, unit.floor_offset_y)).is_equal_approx((start + end) / 2.0),
			"옮기는 중 깊이 기준점과 그림 자리: %s %s" % [step, unit.position])
		tween.kill()
	grid.heights.assign(heights)
	map.show_props(actions.get_props())
	map.place_unit(unit, unit.cell)


## #1102: 맵 바깥 풍경은 맵 칸을 비우고, 스테이지나 막이 바뀌면 옛 그림을 지우고 다시 그린다.
func _test_backdrop() -> void:
	var backdrop: CombatBackdrop = battle.get_node("Backdrop") as CombatBackdrop
	var map: CombatMap = battle.get("map")
	var stage: CombatStage = battle.get("_stage")
	var act: int = (battle.get("progress") as CombatActProgress).act_number()
	var first: Node = backdrop.get_child(0)
	backdrop.build(map, stage, act)
	backdrop.build(map, stage.duplicate() as CombatStage, act)
	_check(backdrop.get_child(0) == first, "같은 땅 모양과 막이면 풍경을 다시 만들지 않음")
	var arts: Array[Texture2D] = []
	for other: int in [act % 3 + 1, act]:
		backdrop.build(map, stage, other)
		_check(backdrop.get_child_count() == 2 and not is_instance_valid(first), "막이 바뀌면 옛 풍경을 지우고 다시 그림")
		var ground: TileMapLayer = backdrop.get_node("Ground") as TileMapLayer
		var cells: Array[Vector2i] = ground.get_used_cells()
		_check(not cells.is_empty() and cells.all(func(cell: Vector2i) -> bool:
			return not Rect2i(Vector2i.ZERO, stage.map_size).has_point(cell)), "풍경은 맵 바깥 칸에만 그림")
		_check(backdrop.get_node("Props").get_child_count() > 0, "풍경에 나무·바위가 있음")
		arts.append((backdrop.get_node("Props").get_child(0) as Sprite2D).texture)
	_check(arts[0] != arts[1], "막마다 다른 그림을 씀")
	_test_backdrop_lands(backdrop, map)
	backdrop.build(map, stage, act)


## 막마다 땅이 다르고, 맵 끝에 닿은 길과 물길은 바깥으로 이어지며, 나무가 바깥을 뒤덮지 않는다.
func _test_backdrop_lands(backdrop: CombatBackdrop, map: CombatMap) -> void:
	for act: int in range(1, 4):
		for number: int in range(1, 4):
			var stage: CombatStage = load("res://scenes/combat/stages/act%d_stage%d.tres" % [act, number]) as CombatStage
			backdrop.build(map, stage, act)
			var name: String = "%d-%d" % [act, number]
			var drawn: Array = _backdrop_layout(backdrop)
			backdrop.build(map, load("res://scenes/combat/stages/act%d_stage%d.tres" % [act, number % 3 + 1]) as CombatStage, act)
			_check(_backdrop_layout(backdrop) != drawn, "스테이지마다 다른 풍경: " + name)
			backdrop.build(map, stage, act)
			_check(_backdrop_layout(backdrop) == drawn, "같은 스테이지는 늘 같은 풍경: " + name)
			var ground: TileMapLayer = backdrop.get_node("Ground") as TileMapLayer
			var counts: Dictionary[int, int] = {}
			for cell: Vector2i in ground.get_used_cells():
				var material: int = _backdrop_material(ground, cell)
				counts[material] = counts.get(material, 0) + 1
			var total: int = ground.get_used_cells().size()
			_check((counts.get(CombatMap.WATER_COLUMN, 0) * 10 > total) == (act == 2), "2막만 물가: %s %s" % [name, counts])
			_check((counts.get(CombatMap.STONE_COLUMN, 0) > 0) == (act == 3), "3막만 폐허 돌바닥: %s %s" % [name, counts])
			var trees: int = 0
			var walls: Array = backdrop.get_node("Props").get_children().filter(func(prop: Sprite2D) -> bool:
				return prop.texture.resource_path.ends_with("/ruin_wall.png")).map(func(prop: Sprite2D) -> Vector2i:
					return ground.local_to_map(prop.position))
			_check(walls.all(func(wall: Vector2i) -> bool: return walls.all(func(other: Vector2i) -> bool:
				return wall == other or maxi(absi(wall.x - other.x), absi(wall.y - other.y)) > 1)), "무너진 벽은 붙어 서지 않음: " + name)
			for prop: Sprite2D in backdrop.get_node("Props").get_children():
				trees += int(prop.texture.resource_path.ends_with("/tree.png"))
			_check(trees * 100 < total * 15, "나무는 바깥 칸의 15%% 아래: %s %d/%d" % [name, trees, total])
			for kind: Array in [[stage.path_cells, CombatMap.PATH_COLUMN], [stage.water_cells, CombatMap.WATER_COLUMN]]:
				for cell: Vector2i in kind[0]:
					for step: Vector2i in CombatGrid.bordering_cells(Vector2i.ZERO):
						if ground.get_cell_source_id(cell + step) >= 0:
							_check(_backdrop_reaches(ground, cell + step, kind[1], stage.map_size),
								"맵 끝의 길과 물길은 끊기지 않고 멀리 이어짐: %s %s" % [name, cell])


func _backdrop_layout(backdrop: CombatBackdrop) -> Array:
	var ground: TileMapLayer = backdrop.get_node("Ground") as TileMapLayer
	return [ground.tile_map_data, backdrop.get_node("Props").get_children().map(func(prop: Sprite2D) -> Array:
		return [prop.position, prop.texture])]


## 같은 재질로 이어진 칸을 따라가 맵에서 8칸 넘게 떨어진 곳에 닿는지 본다. 길이 강을 건너도 물길은 이어진 것으로 본다.
func _backdrop_reaches(ground: TileMapLayer, start: Vector2i, material: int, size: Vector2i) -> bool:
	var open: Array[Vector2i] = [start]
	var seen: Dictionary[Vector2i, bool] = {start: true}
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		if _backdrop_material(ground, cell) not in [material, CombatMap.PATH_COLUMN]:
			continue
		if maxi(maxi(-cell.x, cell.x - size.x + 1), maxi(-cell.y, cell.y - size.y + 1)) > 8:
			return true
		for step: Vector2i in CombatGrid.bordering_cells(cell):
			if ground.get_cell_source_id(step) >= 0 and not seen.has(step):
				seen[step] = true
				open.append(step)
	return false


func _backdrop_material(ground: TileMapLayer, cell: Vector2i) -> int:
	var column: int = ground.get_cell_atlas_coords(cell).x
	for material: int in [CombatMap.WATER_COLUMN, CombatMap.STONE_COLUMN, CombatMap.PATH_COLUMN]:
		if column >= material:
			return material
	return CombatMap.GRASS_COLUMN
