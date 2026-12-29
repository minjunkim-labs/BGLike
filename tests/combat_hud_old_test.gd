extends SceneTree
## 실제 장면의 화면 상태, 입력 연결, 전투 종료를 검사한다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const FramePixels = preload("res://tests/frame_pixels.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

## 남은 동작이 없을 때 턴 종료 버튼의 황동색 면(#980).
const PROMPT_FACE: Color = Color("533d29")

var checks: int = 0
var failures: int = 0
var battle: Node2D
var units: Array[CombatUnit]
var turns: CombatTurns
var actions: CombatActions
var hud: CombatTurnHud


func _initialize() -> void:
	MonsterBaseline.apply()
	# 턴을 바로 넘기는 검사라 턴 종료 확인을 끈다. 확인 창은 pause_test가 본다.
	GameSettings.end_turn_check_enabled = false
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	print("CHK %d %s" % [int(condition), message.replace("\n", "⏎")])
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var saved_settings_path: String = GameSettings.path
	var settings_dir: String = "user://tests/combat_hud_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(settings_dir)
	GameSettings.path = settings_dir + "/settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	# 화면 좌표로 누르는 검사가 흔들림(#982)에 밀리지 않게 끈다. 흔들림 검사만 켠다.
	GameSettings.shake_enabled = false
	_test_skill_icons()
	_test_ability_icons()
	_test_cost_marks()
	var scene: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var main: Node = scene.instantiate()
	# 전사·궁수 UI 회귀는 기존 풋내기 배치를 fixture로 유지한다.
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	# 화면 fixture는 턴을 직접 고정한다. 자동 실행은 AI 장면 검사에서 확인한다.
	root.add_child(main)
	main.get_node("Battle").set_process(false)
	main.get_node("Battle").call("start_battle")
	current_scene = main
	await process_frame
	battle = current_scene.get_node("Battle") as Node2D
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	# HUD fixture의 사거리와 입력 조건을 고정한다.
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	ScriptedDice.arrange_turns(turns, units, units)
	units[2].cell = Vector2i(4, 8)
	units[3].cell = Vector2i(7, 9)
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame
	_check("이니셔티브" not in hud.message_label.text, "전투 시작 로그에 이니셔티브 계산식 없음")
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
	_test_map_motion()
	await _test_turn_tile_map()
	_test_threat_overlay()
	_test_threat_behind_height()
	_test_threat_overlay_pool()
	_test_opportunity_attack_warning()
	await _test_floor_loot_ui()
	_test_height_edges()
	_test_unit_art()
	_test_step_depth()
	_test_warrior()
	await _test_ability_panel_tooltips()
	await _test_action_tooltip_lazy()
	await _test_cost_slot_and_face()
	await _test_spell_slot_tooltip()
	_test_passive_slot_and_number_colors()
	await _test_resources()
	_test_archer_and_enemy()
	_test_reflex_dialog()
	_test_reaction_closed_by_direct_resolve()
	await _test_archer_moving_shot_input()
	await _test_log_and_status()
	await _test_hit_sound_mix()
	await _test_layout()
	await _test_portrait_card_names()
	await _test_guidance()
	await _test_unit_panel_status_hover()
	_test_high_ground_guidance()
	_test_water_guidance()
	await _test_mouse_controls_and_inspection()
	await _test_ally_range_and_action_display()
	await _test_threat_range_input()
	await _test_threat_skipped_while_busy()
	await _test_group_keyboard()
	await _test_skill_bar_keys()
	await _test_joined_group_hud()
	await _test_incapacitated_portrait_join()
	await _test_portrait_stage_reset()
	await _test_portrait_join_interrupted_by_order_change(true)
	await _test_portrait_join_interrupted_by_order_change(false)
	await _test_portrait_join_interrupted_by_order_change(false, true)
	await _test_boundary_incapacitated_portrait_join()
	await _test_order_bar_input()
	await _test_transparent_order_input()
	await _test_camera()
	await _test_zoomed_occlusion()
	await _test_camera_during_enemy_turn()
	await _test_enemy_turn_single_ui_update()
	await _test_camera_shake()
	await _test_camera_follow_turn()
	await _test_camera_follow_switch()
	await _test_camera_follow_hand()
	await _test_camera_follow_walk()
	await _test_camera_follow_takeover()
	await _test_camera_follow_zoomed()
	await _test_camera_follow_idle()
	await _test_camera_follow_rivals()
	await _test_camera_fractional_origin()
	await _test_popups_clear_of_overlays()
	await _test_edge_marks()
	_test_backdrop()
	await _test_camera_follow_enemy_turn(false)
	await _test_camera_follow_enemy_turn(true)
	await _test_camera_centers_after_end_turn()
	await _test_bow_bash_swing()
	await _test_warrior_swing()
	await _test_reaction_flow()
	await _test_reaction_focus()
	_test_presentation_speed()
	_test_idle_offbeat()
	await _test_presentation_move_time()
	await _test_turn_tile_battle()
	await _test_turn_tile_steps()
	await _test_action_animations()
	var previous_fps: int = Engine.max_fps
	var previous_scale: float = Engine.time_scale
	# 긴 프레임에서는 짧은 Tween이 프레임 관찰 사이에 끝날 수 있다.
	Engine.max_fps = 5
	Engine.time_scale = 3.0
	await _test_action_animations()
	Engine.max_fps = previous_fps
	Engine.time_scale = previous_scale
	await _test_rock_preview_guidance()
	await _test_sweep_input()
	await _test_whistle_input()
	await _test_rock_presentation()
	await _test_results()
	await _test_tree_burn_ui()
	await _test_camera_follow_restore()
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.08).timeout
	current_scene.queue_free()
	await process_frame
	await _test_spawned_portrait_input()
	await _test_overload_and_water_guidance()
	await _test_skills_panel_clear_of_units()
	await _test_ranged_release()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(settings_dir)
	GameSettings.path = saved_settings_path
	print("Combat HUD: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 보이는 버튼이 차지하는 줄 수. 넘쳐 접힌 줄은 2 이상이다(#500 2안).
func _button_lines(panel: Control) -> int:
	var ys: Array[float] = []
	for button: Control in panel.get_child(0).get_child(1).get_children():
		if button.visible and button.global_position.y not in ys:
			ys.append(button.global_position.y)
	return ys.size()


## 떨어진 아이템의 칸 아이콘, 마우스 오버 수치, 이동·점프 미리보기의 줍기 표시(#529).
func _test_floor_loot_ui() -> void:
	print("TST _test_floor_loot_ui %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_floor_path_geometry %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_act_map_art %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_map_surroundings %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_ground_columns %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_grass_fringes %d %s" % [Time.get_ticks_msec(), _digest()])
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
	_test_rock_preview(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	_check(map._grass_fringes.is_empty(), "모두 풀이면 가장자리 풀이 없다")
	map.free()


## 불·독안개·기름은 칸을 덮는 바닥 그림이고, 겹치면 기름, 불, 독안개 순서로 쌓인다. 겹친 독안개는 하나로 그리고 가장 오래 남는 기록을 센다.
func _test_hazard_grounds(map: CombatMap) -> void:
	print("TST _test_hazard_grounds %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_linked_grounds %d %s" % [Time.get_ticks_msec(), _digest()])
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
	var cross: Array[Vector2i] = CombatGrounds.cross_cells(Vector2i(1, 1))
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
	print("TST _test_rock_preview %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_map_motion %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_movement_overlay %d %s" % [Time.get_ticks_msec(), _digest()])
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


## 맵이 그린 도달 외곽선의 변 [칸, 바깥 방향] 목록. 칸은 위에서 아래, 왼쪽에서 오른쪽 순서다.
func _reach_edges(map: CombatMap) -> Array:
	var edges: Array = []
	for overlay: Node2D in map._overlays:
		if overlay.has_meta("reach_outline"):
			for side: int in range(CombatMap.THREAT_SIDES.size()):
				if (overlay as CombatMap.ThreatCell).border & (1 << side):
					edges.append([overlay.get_meta("cell"), CombatMap.THREAT_SIDES[side]])
	edges.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0].y < b[0].y or (a[0].y == b[0].y and a[0].x < b[0].x)
		return CombatMap.THREAT_SIDES.find(a[1]) < CombatMap.THREAT_SIDES.find(b[1]))
	return edges


## 도달 외곽선은 범위의 바깥 둘레 한 줄이다. 안쪽 칸·벽·낭떠러지 둘레와 맵 가장자리에는 긋지 않는다(대각 이동 문서 1-7).
func _test_reach_outline() -> void:
	print("TST _test_reach_outline %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_threat_overlay_pool %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_opportunity_attack_warning %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_turn_tile_map %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_threat_behind_height %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_pit_rims %d %s" % [Time.get_ticks_msec(), _digest()])
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(4, 4)
	grid.pits = [Vector2i(1, 1), Vector2i(2, 1)]
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	var floors: TileSet = load("res://scenes/combat/floor_tiles.tres") as TileSet
	map.build_grid(grid, floors)
	var rims: Array = map.pit_rims.get_children().filter(func(node: Node) -> bool: return node.name != &"Hidden")
	_check(rims.size() == 2 and rims[0].position == map.map_to_local(Vector2i(1, 1)), "낭떠러지 칸마다 테두리 하나")
	_check(map.pit_rims.hidden_dots.is_empty(), "평지의 낭떠러지에는 가린 둘레가 없음")
	grid.heights = {Vector2i(1, 2): 2, Vector2i(2, 2): 2, Vector2i(3, 2): 2, Vector2i(2, 3): 2, Vector2i(3, 3): 2}
	map.build_grid(grid, floors)
	_check(not map.pit_rims.hidden_dots.is_empty() and not (map.pit_rims.get_node("Hidden") as Node2D).visible,
		"높은 땅 뒤에 가린 둘레가 있어도 평소에는 비추지 않음")
	map.free()
	for action: String in ["jump", "shove", "steel_charge", "bow_bash"]:
		_check(CombatPitRims.hints_for(action), "%s: 낭떠러지가 중요한 동작" % action)
	_check(not CombatPitRims.hints_for("move") and not CombatPitRims.hints_for("attack"), "걷기와 공격에는 비추지 않음")


## 기름이나 위험한 칸을 앞의 사물이 가리면 비쳐 보이고, 상태가 사라지면 되돌아온다.
func _test_cells_behind_props() -> void:
	print("TST _test_cells_behind_props %d %s" % [Time.get_ticks_msec(), _digest()])
	var grid: CombatGrid = CombatGrid.new()
	grid.map_size = Vector2i(4, 4)
	var map: CombatMap = CombatMap.new()
	root.add_child(map)
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var crate: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(2, 2), "crate")
	map.show_props([crate])
	var marker: Node2D = map.prop_marker(crate)
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, 1.0), "가린 것이 없으면 상자는 그대로")
	map.show_grounds([CombatGrounds.Ground.new(null, Vector2i(1, 1), "oil")])
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "뒤 칸의 기름을 가린 상자는 비침")
	map.show_grounds([])
	map.reveal_units([])
	_check(is_equal_approx(marker.modulate.a, 1.0), "기름이 사라지면 되돌아옴")
	map.show_threat_counts({Vector2i(1, 1): 2})
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA) and map.threat_counts.get_child_count() == 1, "숫자를 가린 상자도 비침")
	map.show_threat_counts({})
	_check(is_equal_approx(marker.modulate.a, 1.0) and map.threat_counts.get_child_count() == 0, "숫자를 끄면 되돌아옴")
	# 튜토리얼이 같은 장식을 비추는 동안 숫자를 꺼도 비친 채로 있고, 튜토리얼이 끝나면 되돌아온다.
	map.show_threat_counts({Vector2i(1, 1): 2})
	map.fade_in_front_of(Vector2i(1, 1))
	map.show_threat_counts({})
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "숫자를 꺼도 튜토리얼이 비춘 상자는 비친 채로 남음")
	map.show_threat_counts({Vector2i(1, 1): 2})
	map.restore_faded()
	_check(is_equal_approx(marker.modulate.a, CombatMap.OCCLUDER_ALPHA), "튜토리얼이 끝나도 숫자를 가린 상자는 비친 채로 남음")
	map.show_threat_counts({})
	_check(is_equal_approx(marker.modulate.a, 1.0), "둘 다 끝나면 되돌아옴")
	map.free()


func _test_threat_overlay() -> void:
	print("TST _test_threat_overlay %d %s" % [Time.get_ticks_msec(), _digest()])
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
	print("TST _test_height_edges %d %s" % [Time.get_ticks_msec(), _digest()])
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


## 비용 기호 묶음에 든 기호 글자를 잇는다.
func _cost_text(marks: Control) -> String:
	var text: String = ""
	for mark: Node in marks.get_children():
		text += (mark as Label).text
	return text


## 고정 28×28 스킬 칸(#910)은 이름표의 자원 말고 더 쓰는 비용만 오른쪽 아래에 표시하고, 단축키와 남은 횟수는 도트 숫자다.
func _test_cost_slot_and_face() -> void:
	print("TST _test_cost_slot_and_face %d %s" % [Time.get_ticks_msec(), _digest()])
	var buttons: Dictionary = hud.get("_actions")
	var badges: Dictionary = hud.get("_badges")
	var costs: Dictionary = hud.get("_costs")
	var hotkeys: Dictionary = hud.get("_hotkeys")
	await process_frame
	await process_frame
	for action: String in ["attack", "cross_slash", "battle_cry", "steel_charge", "holy_veil", "opportunity", "counter"]:
		var button: Button = buttons[action]
		var marks: Control = costs[action]
		var slot: Rect2 = button.get_global_rect()
		var expected: Array[int] = CombatActionRules.cost_marks(action)
		expected.erase(CombatActionRules.resource_of(action))
		_check(marks.get_child_count() == expected.size() and marks.visible == not expected.is_empty(),
			"칸 안 비용 기호는 이름표의 자원 말고 더 쓰는 자원만: " + action)
		for index: int in range(mini(marks.get_child_count(), expected.size())):
			_check((marks.get_child(index) as Label).get_theme_color("font_color") == CombatTurnHud.RESOURCE_COLORS[expected[index]],
				"비용 기호 %d는 제 자원 색: %s" % [index, action])
		if marks.visible:
			var box: Rect2 = marks.get_global_rect()
			_check(box.end.x <= slot.end.x and box.end.y <= slot.end.y,
				"더 쓰는 비용 기호는 칸 오른쪽 아래에 표시: %s box=%s slot=%s" % [action, box, slot])
		var badge: Label = badges[action]
		if badge.visible and marks.visible:
			_check(not badge.get_global_rect().intersects(marks.get_global_rect()),
				"횟수 배지와 복합 비용 기호는 겹치지 않음: " + action)
	_check(_cost_text(costs["cross_slash"]) == "▲", "십자 베기는 「행동」 이름표 아래에서 보조 행동 ▲만 더 표시")
	# 단축키와 남은 횟수는 같은 도트 숫자 글꼴이지만 색과 모양(× 표시)이 다르다. 반응 칸에는 단축키가 없다.
	var attack_hotkey: Label = hotkeys["attack"] as Label
	var cry_badge: Label = badges["battle_cry"] as Label
	_check(attack_hotkey.visible and attack_hotkey.text == "1" and cry_badge.visible and cry_badge.text == "×1",
		"단축키는 숫자만, 남은 횟수는 ×와 숫자: %s / %s" % [attack_hotkey.text, cry_badge.text])
	_check(attack_hotkey.get_theme_font("font") == CombatTurnHud.SLOT_DIGITS and cry_badge.get_theme_font("font") == CombatTurnHud.SLOT_DIGITS
		and attack_hotkey.get_theme_color("font_color") != cry_badge.get_theme_color("font_color"),
		"단축키와 남은 횟수는 색이 다른 도트 숫자")
	_check((buttons["battle_cry"] as Button).get_global_rect().encloses(cry_badge.get_global_rect())
		and not cry_badge.get_global_rect().intersects((hotkeys["battle_cry"] as Label).get_global_rect()),
		"남은 횟수는 칸 안에 있고 단축키와 겹치지 않음")
	_check(not (hotkeys["opportunity"] as Label).visible and not (hotkeys["counter"] as Label).visible,
		"반응 칸에는 숫자 단축키 배지 없음")
	var active_face: Color = Color("1f2530")
	var idle_face: Color = Color("1b1e26")
	_check(FramePixels.face((buttons["attack"] as Button).get_theme_stylebox("normal")) == active_face
		and FramePixels.face((buttons["potion"] as Button).get_theme_stylebox("normal")) == idle_face,
		"아군 턴: 쓸 수 있는 칸은 활성 면, 쓸 수 없는 칸은 비활성 면")
	# 이동 한 칸마다 다시 칠한다. 같은 상태면 면을 새로 만들어 바꾸지 않는다(#836 끊김).
	hud.refresh_actions(actions, "attack", units[0])
	var attack_face: StyleBox = (buttons["attack"] as Button).get_theme_stylebox("normal")
	var attack_focus: StyleBox = (buttons["attack"] as Button).get_theme_stylebox("focus")
	hud.refresh_actions(actions, "attack", units[0])
	_check((buttons["attack"] as Button).get_theme_stylebox("normal") == attack_face
		and (buttons["attack"] as Button).get_theme_stylebox("focus") == attack_focus
		and FramePixels.face(attack_focus).a == 0.0 and FramePixels.face(attack_face).a == 1.0,
		"같은 상태로 다시 칠하면 스킬 칸 면을 그대로 둔다")
	var first_portrait: Button = (hud.get("_portraits") as Dictionary).values()[0]
	hud.refresh(turns, true)
	var portrait_face: StyleBox = first_portrait.get_theme_stylebox("normal")
	var end_face: StyleBox = hud.end_button.get_theme_stylebox("normal")
	hud.refresh(turns, true)
	_check(first_portrait.get_theme_stylebox("normal") == portrait_face
		and hud.end_button.get_theme_stylebox("normal") == end_face,
		"같은 상태로 다시 칠하면 초상·턴 종료 면을 그대로 둔다")
	# 숨은 물약 칸만 보면 보이는 비활성 칸의 면을 놓친다. 보조 행동을 다 쓴 상태로 보이는 칸을 본다.
	var bonus_left: int = units[0].bonus_action_left
	units[0].bonus_action_left = 0
	hud.refresh_actions(actions, "attack", units[0])
	var visible_disabled: int = 0
	for action: String in buttons:
		var slot_button: Button = buttons[action]
		if slot_button.visible and slot_button.disabled:
			visible_disabled += 1
			_check(FramePixels.face(slot_button.get_theme_stylebox("normal")) == idle_face,
				"아군 턴: 보이는 비활성 칸은 어두운 면: " + action)
	_check(visible_disabled > 0, "보조 행동을 다 쓰면 보이는 비활성 칸이 있다")
	units[0].bonus_action_left = bonus_left
	hud.refresh_actions(actions, "attack", units[0])
	for action: String in buttons:
		_check((buttons[action] as Button).get_theme_color("icon_disabled_color").a == 1.0,
			"비활성 아이콘 색은 불투명: " + action)
	var ally_turn_unit: CombatUnit = turns.current_unit
	turns.current_unit = units[2]
	hud.refresh_actions(actions, "attack", units[0])
	for action: String in buttons:
		var face: StyleBox = (buttons[action] as Button).get_theme_stylebox("normal")
		if (buttons[action] as Button).visible:
			_check(FramePixels.face(face) == idle_face, "적 턴에는 모든 스킬 칸이 어두운 면: " + action)
	turns.current_unit = ally_turn_unit
	hud.refresh_actions(actions, "attack", units[0])
	await process_frame


## 비용 기호 목록은 묶음의 자원에 복합 비용의 보조 행동만 더한다. 이동력은 기호가 없다(#517).
func _test_cost_marks() -> void:
	print("TST _test_cost_marks %d %s" % [Time.get_ticks_msec(), _digest()])
	_check(CombatActionRules.cost_marks("attack") == [0] and CombatActionRules.cost_marks("cross_slash") == [0, 1]
		and CombatActionRules.cost_marks("steel_charge") == [1] and CombatActionRules.cost_marks("opportunity") == [2]
		and CombatActionRules.cost_marks("reflex") == [2], "비용 기호 목록: 복합 비용은 보조 행동을 더하고 이동력은 기호 없음")


## 윤곽 안쪽 칠, 검 계열의 모양, 공격과 장비 검의 같음을 원본 픽셀로 본다(#517).
func _test_skill_icon_pixels() -> void:
	print("TST _test_skill_icon_pixels %d %s" % [Time.get_ticks_msec(), _digest()])
	var masks: Dictionary[String, Array] = {}
	for action: String in CombatActionRules.NAMES.keys() + ["attack_bow"]:
		var icon: Texture2D = CombatActionRules.icon_of(action)
		if icon == null:
			continue
		var image: Image = icon.get_image()
		var mask: Array[bool] = []
		var fill: int = 0
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				mask.append(pixel.a > 0.5)
				if pixel.a > 0.5 and pixel.to_html(false) != "090b0e":
					fill += 1
		masks[action] = mask
		_check(float(fill) / (image.get_width() * image.get_height()) >= 0.10,
			"스킬 아이콘 윤곽 안쪽 칠이 원본의 10%% 이상: %s %.3f" % [action, float(fill) / (image.get_width() * image.get_height())])
	var sword_image: Image = (load("res://scenes/combat/art/icons/items/sword.png") as Texture2D).get_image()
	_check(CombatActionRules.icon_of("attack").get_image().get_data() == sword_image.get_data(), "공격 아이콘은 장비 검과 같은 그림")
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var warrior: CombatUnit = CombatUnit.new()
	_check(CombatActionRules.icon_of("attack", archer).resource_path.ends_with("/skills/attack_bow.png")
		and CombatActionRules.icon_of("attack", warrior) == CombatActionRules.icon_of("attack"),
		"활을 쓰는 궁수의 기본 공격은 활 그림, 전사는 검 그림")
	archer.free()
	warrior.free()
	_check(_mask_overlap(masks["attack_bow"], masks["bow_bash"]) <= 0.5, "활 공격과 활 후려치기의 실루엣이 갈림")
	var swords: Array[String] = ["attack", "cross_slash", "opportunity", "counter"]
	for first: int in range(swords.size()):
		for second: int in range(first + 1, swords.size()):
			var overlap: float = _mask_overlap(masks[swords[first]], masks[swords[second]])
			_check(overlap <= 0.5, "검 계열 실루엣이 갈림(마스크 IoU 0.5 이하): %s·%s %.2f" % [
				swords[first], swords[second], overlap])


func _mask_overlap(first: Array, second: Array) -> float:
	var both: int = 0
	var either: int = 0
	for index: int in range(first.size()):
		both += int(first[index] and second[index])
		either += int(first[index] or second[index])
	return float(both) / either


func _test_skill_icons() -> void:
	print("TST _test_skill_icons %d %s" % [Time.get_ticks_msec(), _digest()])
	# 새 아군 동작을 NAMES에 추가하면 아이콘도 함께 요구한다.
	for action: String in CombatActionRules.NAMES:
		var icon: Texture2D = CombatActionRules.icon_of(action)
		if action in ["spawn", "pull", "spin", "disengage"]:
			_check(icon == null, "적 전용 스킬은 아이콘 범위 밖: " + action)
		else:
			_check(icon != null and icon.get_size() == Vector2(48, 48), "#362 스킬 아이콘 48px 원본: " + action)
	_test_skill_icon_pixels()
	var oil_icon: Texture2D = CombatActionRules.icon_of("oil_throw")
	_check(oil_icon != null and oil_icon.resource_path.ends_with("/skills/oil_throw.png")
		and oil_icon != CombatActionRules.icon_of("potion"), "기름병 던지기는 물약을 빌리지 않고 전용 아이콘을 쓴다(#560)")


func _test_square_map() -> void:
	print("TST _test_square_map %d %s" % [Time.get_ticks_msec(), _digest()])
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


func _test_unit_art() -> void:
	print("TST _test_unit_art %d %s" % [Time.get_ticks_msec(), _digest()])
	for definitions: Dictionary in [CombatUnitDefinitions.ALLY_DEFINITIONS, CombatUnitDefinitions.ENEMY_DEFINITIONS,
		CombatUnitDefinitions.SUMMON_DEFINITIONS]:
		for definition: Dictionary in definitions.values():
			_check(CombatUnit.FACES.has(definition["art_id"]), "유닛마다 초상에 보일 얼굴 자리가 있음(CombatUnit.FACES): %s" % definition["art_id"])
	for unit_id: String in ["warrior", "archer", "mage", "stone_fairy", "spiderling", "mother_spider", "fog_spider",
		"novice_barbarian", "novice_archer", "scrap_robot_1000", "scrap_robot_2000", "scrap_robot_3000"]:
		_check_portrait_center(unit_id)
		_check_face(unit_id)
		for state: String in ["idle", "move", "attack"]:
			for direction: String in ["left", "right"]:
				var images: Array[Image] = []
				for frame: int in range(2):
					var path: String = "res://scenes/combat/art/units/%s/%s/%s/%03d.png" % [
						unit_id, state, direction, frame]
					_check(ResourceLoader.exists(path), "실제 유닛 프레임 납품: " + path)
					if not ResourceLoader.exists(path):
						continue
					var texture: Texture2D = load(path) as Texture2D
					var image: Image = texture.get_image()
					_check(image.get_size() == Vector2i(64, 64) and image.is_invisible() == false
						and image.get_pixel(0, 0).a == 0.0, "64×64 투명 프레임: " + path)
					_check(image.get_used_rect().end.y <= 56,
						"발밑 피벗56 아래는 투명 여백: " + path)
					var enlarged: Image = image.duplicate()
					enlarged.resize(32, 32, Image.INTERPOLATE_NEAREST)
					enlarged.resize(64, 64, Image.INTERPOLATE_NEAREST)
					_check(enlarged.get_data() != image.get_data(), "32px 단순 확대가 아닌 고밀도 원본: " + path)
					images.append(image)
				if images.size() == 2:
					_check(images[0].get_data() != images[1].get_data(),
						"상태마다 실제로 다른 애니메이션 프레임: %s/%s/%s" % [unit_id, state, direction])
	for unit: CombatUnit in units:
		var visible_sprites: int = 0
		for child: Node in unit.get_children():
			if child is AnimatedSprite2D and child.visible and child.sprite_frames != null:
				visible_sprites += 1
				var current: Texture2D = child.sprite_frames.get_frame_texture(child.animation, child.frame)
				_check(current.get_size() * child.scale == Vector2(32, 32)
					and child.offset * child.scale == Vector2(-16, -24),
					"고밀도 프레임도 기존 표시 크기를 유지하고 발끝을 칸 중심 4 논리px 앞에 둔다")
		_check(visible_sprites == 1, "실제 전투 유닛은 도트 애니메이션1개로 표시: " + unit.get_display_name())
		var resting_status_y: float = unit.get_status_label_y()
		unit.body_offset_y = -16.0
		_check(unit.get_status_label_y() == resting_status_y - 16.0,
			"점프 정점에서도 HP·상태·팝업 기준이 실제 그림을 따라간다")
		unit.body_offset_y = 0.0
		var portrait: Button = (hud.get("_portraits") as Dictionary)[unit] as Button
		var ring: float = 3.0
		_check(portrait.icon == CombatUnit.face_texture(unit.get_art_id(), not unit.is_ally)
			and portrait.get_theme_constant("icon_max_width") == 0 and not portrait.expand_icon
			and portrait.size - Vector2.ONE * ring * 2.0 == portrait.icon.get_size(),
			"순서 초상의 얼굴은 줄이지 않고 조작 중 테두리의 안쪽을 채움: %s %s" % [unit.get_display_name(), portrait.size])
		hud.show_unit(unit)
		_check(hud.unit_portrait.texture.get_size() == hud.unit_portrait.size, "유닛 정보 칸의 얼굴도 줄이거나 늘리지 않음")
		var tile: Control = hud.unit_portrait.get_parent() as Control
		_check(FramePixels.ring(tile.get_theme_stylebox("panel")) == (CombatUnit.TEAM_ALLY_COLOR if unit.is_ally else CombatUnit.TEAM_ENEMY_COLOR),
			"유닛 정보 칸의 얼굴 틀은 편 색: " + unit.get_display_name())
	hud.show_unit(units[0])


## 초상은 그림의 가운데를 칸 중심에 둔다. 발 기준인 전투 그림을 그대로 넣으면 유닛이 옆과 위아래로 치우쳐 보인다.
func _check_portrait_center(unit_id: String) -> void:
	for to_left: bool in [false, true]:
		var portrait: AtlasTexture = CombatUnit.portrait_texture(unit_id, to_left) as AtlasTexture
		var drawn: Rect2 = Rect2(portrait.margin.position, portrait.region.size)
		var off: Vector2 = drawn.get_center() - Vector2(32, 32)
		_check(portrait.get_size() == Vector2(64, 64) and Rect2(0, 0, 64, 64).encloses(drawn),
			"초상은 64px 칸 안에 잘리지 않음: %s" % unit_id)
		_check(absf(off.y) <= 1.0 and absf(off.x) <= 4.0, "초상 칸의 가운데: %s %s" % [unit_id, off])


## 얼굴 칸은 그림 안에 있고 절반 넘게 그림으로 차며, 왼쪽을 볼 때는 오른쪽을 볼 때의 거울상이다.
func _check_face(unit_id: String) -> void:
	for side: int in [CombatUnit.FACE_SIDE, CombatTurnHud.UNIT_CARD_FACE]:
		var faces: Array[Image] = []
		for to_left: bool in [false, true]:
			var face: AtlasTexture = CombatUnit.face_texture(unit_id, to_left, side) as AtlasTexture
			_check(face.get_size() == Vector2.ONE * side and Rect2(0, 0, 64, 64).encloses(face.region),
				"얼굴 칸은 64px 그림 안에 있음: %s %s" % [unit_id, face.region])
			faces.append(face.atlas.get_image().get_region(Rect2i(face.region)))
		# 보이지 않는 픽셀의 색은 가져오기가 이웃 색으로 채워 좌우가 다르므로 비교하지 않는다.
		var filled: int = 0
		var differing: int = 0
		for y: int in range(side):
			for x: int in range(side):
				var right: Color = faces[0].get_pixel(x, y)
				var left: Color = faces[1].get_pixel(side - 1 - x, y)
				filled += int(right.a > 0.0)
				differing += int(right.a != left.a or right.a > 0.0 and right != left)
		_check(filled * 2 > side * side, "얼굴 칸의 절반 넘게 그림이 있음: %s %d/%d" % [unit_id, filled, side * side])
		_check(differing == 0, "왼쪽을 보는 얼굴은 오른쪽을 보는 얼굴의 거울상: %s %d" % [unit_id, side])


## 옮기는 동안 앞 칸의 바닥이 발을 가리지 않게 깊이 기준점은 앞 칸에 있고, 그림은 두 칸 사이를 지난다(CombatMap.slide_unit).
## 앞쪽에 뒤 칸보다 높은 칸이나 사물이 있으면 그것이 유닛을 가려야 하므로 기준점도 함께 옮긴다.
func _test_step_depth() -> void:
	print("TST _test_step_depth %d %s" % [Time.get_ticks_msec(), _digest()])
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


## 패시브 아이콘(#517): 32px 원본이 16 논리px로 칸에 보이고 칸 크기·이름·설명은 그대로다.
func _test_passive_icons(passives: Dictionary) -> void:
	print("TST _test_passive_icons %d %s" % [Time.get_ticks_msec(), _digest()])
	for passive: String in CombatActionRules.PASSIVES:
		var icon: Texture2D = CombatActionRules.passive_icon_of(passive)
		_check(icon != null and icon.get_size() == Vector2(32, 32)
			and icon.resource_path == "res://scenes/combat/art/icons/passives/%s.png" % passive,
			"패시브 아이콘 32×32 원본: " + passive)
		var button: Button = passives[passive]
		_check(button.icon == icon and button.text.is_empty()
			and button.get_theme_constant("icon_max_width") == CombatActionRules.PASSIVE_ICON_SIZE
			and button.get_theme_color("icon_disabled_color") == Color.WHITE
			and button.material == preload("res://scenes/combat/art/pixel_art.tres"),
			"패시브 칸은 첫 글자 대신 16 논리px 아이콘과 도트 셰이더: " + passive)
		_check(button.accessibility_name == CombatActionRules.PASSIVE_NAMES[passive]
			and button.tooltip_text == CombatActionRules.PASSIVE_NAMES[passive] + "\n" + CombatActionRules.PASSIVE_EFFECTS[passive],
			"패시브 칸 이름·설명 그대로: " + passive)
		if button.visible:
			# 숨은 칸은 갱신 때 건너뛰므로 스타일은 보이는 칸만 본다.
			for state: String in ["normal", "hover", "pressed", "disabled"]:
				var style: StyleBoxTexture = button.get_theme_stylebox(state) as StyleBoxTexture
				_check(style != null and style.content_margin_left == 2 and style.content_margin_right == 2,
					"패시브 칸 좌우 여백 2: %s %s" % [passive, state])
			_check(button.size == Vector2(CombatTurnHud.SLOT_SIZE, CombatTurnHud.SLOT_SIZE),
				"#910 패시브 칸 크기 28×28 고정: %s %s" % [passive, button.size])


## 이름표는 보이는 자원 그룹마다 하나이고, 제 그룹 위에 서며, 독 밖으로 나가거나 서로 겹치지 않는다.
func _check_dock_tabs(label: String, dock_rect: Rect2) -> void:
	var header: CombatTurnHud.DockGroupHeader = hud.get("_dock_header")
	var rects: Dictionary[int, Rect2] = header.tab_rects()
	var boxes: Array = hud.get("_containers")
	var end: float = 0.0
	for index: int in rects:
		var rect: Rect2 = rects[index]
		_check(rect.position.x >= end and rect.end.x <= dock_rect.size.x, "%s: 이름표 %d는 독 안에서 겹치지 않음 %s" % [label, index, rect])
		end = rect.end.x
		if index >= 0:
			var box: Rect2 = (boxes[index] as Control).get_global_rect()
			_check(rect.position.x + header.global_position.x < box.end.x and rect.end.x + header.global_position.x > box.position.x,
				"%s: 이름표 %d는 제 그룹 위에 있음" % [label, index])
	for index: int in range(boxes.size()):
		_check(rects.has(index) == (boxes[index] as Control).visible, "%s: 보이는 그룹만 이름표를 가짐 %d" % [label, index])


func _test_spell_slot_tooltip() -> void:
	print("TST _test_spell_slot_tooltip %d %s" % [Time.get_ticks_msec(), _digest()])
	var actor: CombatUnit = units[0]
	var original_kind := actor.kind
	var original_slots: int = actor.spell_slots
	actor.kind = CombatUnit.Kind.MAGE
	actor.spell_slots = 2
	hud.refresh_actions(actions, "keystone", actor)
	var tip: String = hud.spell_slot_label.tooltip_text
	_check(hud.spell_slot_label.visible and "마법 슬롯 2/3" in tip
		and "개미지옥" in tip and "바위 썰매" in tip,
		"마법 슬롯 호버에 남은 칸과 슬롯을 쓰는 두 스킬 표시: " + tip)
	var badges: Dictionary = hud.get("_badges")
	var costs: Dictionary = hud.get("_costs")
	_check(not (badges["antlion"] as Label).visible and _cost_text(costs["antlion"]) == "★",
		"마법 슬롯 스킬은 ★만 표시하고 별과 같은 남은 횟수는 되풀이하지 않음")
	await process_frame
	await process_frame
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		hud.refresh_actions(actions, "keystone", actor)
		await process_frame
		await process_frame
		_check_dock_tabs("마법사 " + language, (hud.get_node("Skills") as Control).get_global_rect())
		var header: CombatTurnHud.DockGroupHeader = hud.get("_dock_header")
		var action_box: Control = (hud.get("_containers") as Array)[0]
		_check(header.tab_rects()[0].position.x == action_box.global_position.x - header.global_position.x - 1.0,
			"마법사 %s: 패시브와 마법 이름표가 넓어도 행동 이름표는 제 칸의 왼쪽에 맞음 %s" % [language, header.tab_rects()])
	TranslationServer.set_locale("ko")
	hud.refresh_actions(actions, "keystone", actor)
	actor.kind = original_kind
	actor.spell_slots = original_slots
	hud.refresh_actions(actions, "attack", actor)


## 패시브 칸(#457): 전사에만 보이고 팔랑크스는 인접 아군이 있을 때만 켜진다. 수치 색은 가감 부호만 칠한다.
func _test_passive_slot_and_number_colors() -> void:
	print("TST _test_passive_slot_and_number_colors %d %s" % [Time.get_ticks_msec(), _digest()])
	var passives: Dictionary = hud.get("_passives")
	var dots: Dictionary = hud.get("_passive_dots")
	hud.refresh_actions(actions, "attack", units[0])
	_check((passives["phalanx"] as Button).visible and (passives["brawn"] as Button).visible,
		"패시브 칸: 전사 선택 시 팔랑크스·괴력의 사내 칸")
	_check((dots["phalanx"] as Label).visible == (actions.grid.phalanx_bonus(units[0]) > 0),
		"패시브 칸: 팔랑크스 강조 점은 실제 적용 중에만")
	# 인접 아군이 없으면 팔랑크스 강조가 꺼진다. 검사 뒤 궁수 위치를 되돌린다.
	var archer_cell: Vector2i = units[1].cell
	units[1].cell = Vector2i(9, 1)
	hud.refresh_actions(actions, "attack", units[0])
	_check(actions.grid.phalanx_bonus(units[0]) == 0 and not (dots["phalanx"] as Label).visible,
		"패시브 칸: 인접 아군이 없으면 팔랑크스 강조 꺼짐")
	units[1].cell = archer_cell
	hud.refresh_actions(actions, "attack", units[0])
	_check(not (dots["brawn"] as Label).visible, "패시브 칸: 괴력의 사내는 상시 강조 없음")
	_check(not CombatActionRules.belongs_to(units[1], "phalanx") and not CombatActionRules.belongs_to(units[1], "brawn"),
		"패시브 칸: 궁수에게는 전사 패시브가 없음")
	_check(not (passives["moving_shot"] as Button).visible, "패시브 칸: 전사에게는 무빙샷 칸이 없음")
	_test_passive_icons(passives)
	var colored: String = CombatActionRules.colorize("힘 d20+2 · 공격 -1 · AC +0 · 공격 +3 · HP 5")
	_check(colored.contains("[color=#70c76d]+2[/color]") and colored.contains("[color=#ff8a80]-1[/color]")
		and colored.contains("[color=#70c76d]+3[/color]") and not colored.contains("+0[/color]")
		and colored.contains("AC +0"), "수치 색: 가감 부호만 칠하고 +0은 칠하지 않음: " + colored)
	_check(CombatActionRules.colorize("HP 5 / 9") == "HP 5 / 9", "수치 색: 가감이 없는 줄은 그대로")
	# 방어막 바(#457): HP 뒤에 이어 그리고, 합이 최대 HP를 넘으면 합에 맞춘다. 검사 뒤 값을 되돌린다.
	var unit: CombatUnit = units[0]
	var saved_hp: int = unit.hit_points
	var saved_shield: int = unit.shield_points
	var max_hp: int = unit.get_max_hit_points()
	unit.hit_points = max_hp
	unit.shield_points = 0
	_check(unit.get_bar_fractions().is_equal_approx(Vector2(1, 0)), "방어막 바: 방어막이 없으면 HP만")
	unit.hit_points = max_hp - 4
	unit.shield_points = 2
	_check(unit.get_bar_fractions().is_equal_approx(Vector2(float(max_hp - 4) / max_hp, 2.0 / max_hp)),
		"방어막 바: 합이 최대 HP 이하면 최대 HP 기준")
	unit.hit_points = max_hp
	unit.shield_points = max_hp
	_check(unit.get_bar_fractions().is_equal_approx(Vector2(0.5, 0.5)), "방어막 바: 합이 넘으면 합 기준")
	unit.shield_points = 0
	_check(unit.get_bar_fractions().y == 0.0, "방어막 바: 방어막이 다 닳으면 사라짐")
	unit.hit_points = saved_hp
	unit.shield_points = saved_shield


func _test_ability_icons() -> void:
	print("TST _test_ability_icons %d %s" % [Time.get_ticks_msec(), _digest()])
	const OUTLINE: Color = Color("090b0e")
	var expected_colors: Array[Color] = [
		Color("be5a64"), Color("8f8d42"), Color("e5a952"),
		Color("6fb0a8"), Color("7270c8"), Color("9a72aa"),
	]
	for index: int in range(CombatUnit.ABILITY_IDS.size()):
		var ability: CombatUnit.Ability = index as CombatUnit.Ability
		var color: Color = CombatUnit.ability_color(ability)
		_check(color == expected_colors[index], "능력치 대표 색 일치: %s" % CombatUnit.ABILITY_IDS[index])
		var texture: Texture2D = CombatUnit.ability_icon(ability)
		_check(texture != null and texture.get_size() == Vector2(48, 48),
			"능력치 아이콘은 48×48 원본이다: %s" % CombatUnit.ABILITY_IDS[index])
		var image: Image = texture.get_image()
		var filled: int = 0
		var has_rep_color: bool = false
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.5 and not pixel.is_equal_approx(OUTLINE):
					filled += 1
					if pixel.is_equal_approx(color):
						has_rep_color = true
		_check(float(filled) / float(48 * 48) >= 0.15 and has_rep_color,
			"능력치 아이콘 칠 비율(15%% 이상)과 대표 색 포함: %s (filled=%d)" % [CombatUnit.ABILITY_IDS[index], filled])


func _check_ability_slots(expected_dice: Array[String], label: String) -> void:
	var slots: Array = hud.get("_ability_slots")
	_check(slots.size() == 6 and hud.ability_grid.columns == 2, "%s: 2열 3줄 능력치 칸 6개" % label)
	for index: int in range(expected_dice.size()):
		var slot: CombatTurnHud.AbilitySlot = slots[index] as CombatTurnHud.AbilitySlot
		var ability: CombatUnit.Ability = index as CombatUnit.Ability
		var expected_text: String = "%s %s" % [CombatUnit.ability_name(ability), expected_dice[index]]
		_check(slot.die_label.get_parsed_text() == expected_text,
			"%s [%s]: %s != %s" % [label, CombatUnit.ABILITY_IDS[index], slot.die_label.get_parsed_text(), expected_text])
		_check(slot.icon_rect.texture == CombatUnit.ability_icon(ability)
			and slot.icon_rect.custom_minimum_size == Vector2(12, 12)
			and slot.icon_rect.material == preload("res://scenes/combat/art/pixel_art.tres"),
			"%s [%s]: 12 논리px 아이콘과 sharp bilinear 셰이더" % [label, CombatUnit.ABILITY_IDS[index]])
		_check(slot.tooltip_text.begins_with("%s · %s\n" % [CombatUnit.ability_name(ability), expected_dice[index]]) and "나오는 주사위" not in slot.tooltip_text,
			"%s [%s]: 호버 문구에 능력치 이름과 주사위, 쓰는 곳: %s" % [label, CombatUnit.ABILITY_IDS[index], slot.tooltip_text])


func _test_ability_panel_tooltips() -> void:
	print("TST _test_ability_panel_tooltips %d %s" % [Time.get_ticks_msec(), _digest()])
	hud.set_stats_expanded(true)
	var slots: Array = hud.get("_ability_slots")
	var saved_weapon: Dictionary = units[0].weapon
	units[0].weapon = {"stats": {"strength_modifier": 2}}
	hud.show_unit(units[0])
	await process_frame
	var str_slot: CombatTurnHud.AbilitySlot = slots[CombatUnit.Ability.STRENGTH] as CombatTurnHud.AbilitySlot
	_check(str_slot.die_label.get_parsed_text() == "힘 d20+2"
		and str_slot.die_label.text.contains("[color=#70c76d]+2[/color]")
		and str_slot.tooltip_text == "힘 · d20+2\n공격: 명중과 피해\n스킬: 밀치기\n내성: 만능팔, 개미지옥\n거리: 기름병 던지기",
		"장비 가감이 있는 능력치 칸은 [아이콘] 힘 d20+2(초록)과 호버 '힘 · d20+2'를 표시한다: " + str_slot.tooltip_text)
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	str_slot.grab_focus()
	tooltip.call("_update")
	_check(tooltip.visible and tooltip.shown_text().begins_with("힘 · d20+2")
		and hud.get_viewport_rect().encloses(tooltip.get_global_rect()),
		"능력치 칸 포커스 시 화면 안에 능력치 이름 호버 설명을 띄운다")
	str_slot.release_focus()
	tooltip.hide()
	units[0].pawned_finesse_face = 3
	hud.show_unit(units[0])
	var finesse_slot: CombatTurnHud.AbilitySlot = slots[CombatUnit.Ability.FINESSE] as CombatTurnHud.AbilitySlot
	_check(finesse_slot.die_label.get_parsed_text().ends_with(" ✕3") and finesse_slot.tooltip_text.ends_with("\n맡긴 면 3: 나오면 절대실패")
		and "✕" not in str_slot.die_label.get_parsed_text(), "맡긴 면(#1167)은 솜씨 칸에만 ✕와 눈으로 표시한다: " + finesse_slot.tooltip_text)
	units[0].pawned_finesse_face = 0
	hud.show_unit(units[0])
	var unit_panel: Control = hud.get_node("UnitDetails/UnitPanel") as Control
	var combat_log: Control = hud.get_node("CombatLog") as Control
	_check(not unit_panel.get_global_rect().intersects(combat_log.get_global_rect())
		and unit_panel.size.x <= 204.0,
		"능력치 아이콘 적용 뒤에도 유닛 패널 폭(204 이하)과 로그 비겹침을 유지한다: size=%s" % unit_panel.size)
	units[0].weapon = saved_weapon
	# 내용 폭이 달라져도 왼쪽 끝은 그대로이다. 영어처럼 긴 언어는 넘친 만큼만 왼쪽으로 밀려 오른쪽 여백을 지킨다.
	var details: Control = hud.get_node("UnitDetails") as Control
	var edges: Array[Vector2] = []
	for unit: CombatUnit in units + units:
		hud.show_unit(unit)
		edges.append(Vector2(details.position.x, details.position.x + details.size.x))
	_check(edges.all(func(edge: Vector2) -> bool: return (edge.x == hud.size.x - CombatTurnHud.DETAILS_LEFT
			and edge.y <= hud.size.x - CombatTurnHud.DETAILS_MARGIN)),
		"유닛을 바꿔도 정보 패널의 왼쪽 끝이 움직이지 않고 화면 여백 안에 있음: %s" % [edges])
	var locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var right_edges: Array[float] = []
	for unit: CombatUnit in units:
		hud.show_unit(unit)
		right_edges.append(details.position.x + details.size.x)
	_check("Intelligence" in slots[3].die_label.get_parsed_text() and right_edges.max() <= hud.size.x - CombatTurnHud.DETAILS_MARGIN,
		"영어 정보 패널도 화면 오른쪽 여백을 넘지 않음: %s" % [right_edges])
	var enemy_turn: bool = hud.get("_current_enemy_turn")
	var round_before: int = hud.get("_current_round")
	hud.set("_current_round", 28)
	hud.set("_current_enemy_turn", false)
	hud.call("_refresh_run_track")
	var ally_badge: Rect2 = hud.top_left_badge.get_global_rect()
	_check(hud.end_button.text == "End Turn" and not hud.speed_hint.visible, "아군 턴의 버튼은 턴 종료이고 빨리 보기 안내는 숨김")
	await process_frame
	var ally_button: Rect2 = hud.end_button.get_global_rect()
	hud.set("_current_enemy_turn", true)
	hud.call("_refresh_run_track")
	await process_frame
	_check(hud.end_button.text == "Enemy Turn" and hud.end_button.get_global_rect() == ally_button
		and hud.get_viewport_rect().encloses(ally_button),
		"적 턴에는 턴 종료 버튼이 누구의 턴인지 글로 알림: %s" % hud.end_button.get_global_rect())
	_check(hud.top_left_badge.get_global_rect() == ally_badge, "적 턴에도 왼쪽 위 칸의 크기가 그대로라 머리 위 상태를 더 가리지 않음")
	_check(hud.speed_hint.visible and hud.speed_hint.get_global_rect().end.x == hud.end_button.get_global_rect().end.x
		and not hud.speed_hint.get_global_rect().intersects(hud.end_button.get_global_rect())
		and not hud.speed_hint.get_global_rect().intersects((hud.get_node("Skills") as Control).get_global_rect()),
		"빨리 보기 안내는 턴 종료 버튼 위 빈자리에 있음: %s" % hud.speed_hint.get_global_rect())
	_check(hud.speed_hint.visible and hud.speed_hint.text == "[Space] Faster"
		and hud.top_left_badge.get_global_rect().end.x <= (hud.get_node("OrderScroll") as Control).get_global_rect().position.x,
		"영어 적 턴의 왼쪽 위 칸도 턴 순서 띠와 겹치지 않음: %s" % hud.top_left_badge.get_global_rect())
	hud.set("_current_enemy_turn", enemy_turn)
	hud.set("_current_round", round_before)
	TranslationServer.set_locale(locale)
	hud.call("_refresh_run_track")
	hud.show_unit(units[0])
	hud.set_stats_expanded(false)
	await process_frame


func _track_states(track: CombatRunTrack) -> Array:
	return track.cells().map(func(cell: CombatRunTrack.StageCell) -> int: return cell.state)


func _test_warrior() -> void:
	print("TST _test_warrior %d %s" % [Time.get_ticks_msec(), _digest()])
	var buttons: Dictionary = hud.get("_actions")
	var badges: Dictionary = hud.get("_badges")
	var costs: Dictionary = hud.get("_costs")
	var titles: Array = hud.get("_titles")
	_check(hud.unit_label.text == "아군 전사" and "HP 11/11" in hud.vitals_label.text
		and "AC 6" in hud.vitals_label.text and "팔랑크스 AC +1" in hud.status_text()
		and "3/3" in hud.vitals_label.text and "이동" not in hud.resource_label.get_parsed_text()
		and not hud.actor_label.visible,
		"현재 유닛 정보: HP·AC(민첩 d8 표준값 5 + 주사위 레벨 0 + 장비 민첩 가감 0 + 팔랑크스 1) 표시, 남은 이동 제거")
	_check(hud.health_bar.value == 11, "현재 유닛 HP 바")
	_check_ability_slots(["d20", "d8", "d6", "d4", "d8", "d12"], "현재 전사의 능력치 주사위 표시")
	_check("자연" not in hud.resource_label.get_parsed_text() and "정신" not in hud.resource_label.get_parsed_text(),
		"폐지한 능력치는 유닛 정보에서 제거")
	var warrior_actions: Array[String] = ["attack", "sweep", "cross_slash", "battle_cry", "holy_veil", "steel_charge",
		"shove", "opportunity", "counter"]
	for action: String in warrior_actions:
		_check((buttons[action] as Button).is_visible_in_tree(), "전사 동작 표시: " + action)
	_check(not (buttons["potion"] as Button).is_visible_in_tree() and not (buttons["oil_bottle"] as Button).is_visible_in_tree(),
		"물약 칸이 빈 전사에게 물약류 버튼은 숨김(#576)")
	for action: String in ["aegisal", "bow_bash", "disengage"]:
		_check(not (buttons[action] as Button).visible, "궁수·몬스터 동작 숨김: " + action)
	_check(not buttons.has("mark") and not buttons.has("shock"), "옛 궁수 스킬 버튼 없음(#528)")
	_check(not (buttons["second_wind"] as Button).visible, "아군 전사는 몬스터 전용 숨 고르기 숨김")
	_check(not hud.is_stats_expanded() and hud.stats_toggle_button.text == "능력치 ▾"
		and hud.unit_portrait.texture != null and "3/3" in hud.vitals_label.get_parsed_text(),
		"#910: 유닛 카드는 기본 접힘(초상·이름·HP·AC·이동·능력치 ▾)")
	const CELL := CombatRunTrack.StageCell.State
	_check(hud.round_state_label.text == "1라운드" and (hud.run_track.get_node("ActName") as Label).text == "1막"
		and _track_states(hud.run_track) == [CELL.NOW, CELL.AHEAD, CELL.AHEAD],
		"왼쪽 위는 막 이름, 스테이지 칸 셋, 라운드: %s" % [_track_states(hud.run_track)])
	_check(not hud.gold_badge.visible, "골드가 0이면 전투에 숫자를 보이지 않음(#1165)")
	hud.show_gold(180)
	var gold_rect: Rect2 = hud.gold_badge.get_global_rect()
	_check(hud.gold_badge.visible and hud.gold_amount.number.text == "180" and gold_rect in hud.panel_rects()
		and hud.is_over_panel(gold_rect.get_center())
		and gold_rect.position.y >= hud.top_left_badge.get_global_rect().end.y
		and gold_rect.position.y <= hud.top_left_badge.get_global_rect().end.y + 4.0,
		"가진 골드는 왼쪽 위 칸 바로 아래에 겹치지 않고 보임: %s" % gold_rect)
	var tip: HoverTooltip = hud.get("_tooltip")
	var tip_at: Vector2 = tip.place.call(hud.gold_amount, Vector2(100, 30))
	_check(tip_at.x == gold_rect.position.x and tip_at.y >= gold_rect.end.y and tip_at.y <= gold_rect.end.y + 8.0,
		"골드 설명은 골드 바로 아래에 뜸: %s" % tip_at)
	hud.show_gold(0)
	_check(not hud.gold_badge.visible and gold_rect not in hud.panel_rects(), "골드를 다 쓰면 다시 숨김")
	hud.show_outcome(true)
	_check(hud.round_state_label.text == "승리" and _track_states(hud.run_track) == [CELL.CLEARED, CELL.NOW, CELL.AHEAD],
		"이기면 이번 칸이 체크로 바뀜: %s" % [_track_states(hud.run_track)])
	hud.show_outcome(false)
	_check(hud.round_state_label.text == "패배" and _track_states(hud.run_track) == [CELL.NOW, CELL.AHEAD, CELL.AHEAD],
		"지면 이번 칸이 그대로임: %s" % [_track_states(hud.run_track)])
	hud.call("_refresh_run_track")
	hud.stats_toggle_button.pressed.emit()
	_check(hud.is_stats_expanded() and hud.stats_details_box.visible and hud.stats_toggle_button.text == "능력치 ▴",
		"#910: 능력치 ▾ 클릭 시 6종 능력치·공격·사거리·상태 블록 펼침")
	hud.stats_toggle_button.pressed.emit()
	_check(not hud.is_stats_expanded() and not hud.stats_details_box.visible and hud.stats_toggle_button.text == "능력치 ▾",
		"#910: 능력치 ▴ 재클릭 시 접힘")
	for action: String in warrior_actions:
		var button: Button = buttons[action]
		_check(button.size == Vector2(CombatTurnHud.SLOT_SIZE, CombatTurnHud.SLOT_SIZE), "#910 스킬 버튼 고정 28×28: " + action)
		_check(button.get_theme_constant("icon_max_width") == 24, "#362 스킬 그림 24 논리px: " + action)
	_check((titles[0] as Label).text == "행동 ●" and (titles[1] as Label).text == "보조 행동 ▲"
		and (titles[2] as Label).text == "반응 ◆", "컨테이너 제목이 자원 표시")
	_check(not (badges["attack"] as Label).visible and not (badges["shove"] as Label).visible,
		"횟수 제한이 없는 동작은 배지 숨김")
	_check((badges["battle_cry"] as Label).text == "×1" and _cost_text(costs["battle_cry"]).is_empty(),
		"이름표의 자원만 쓰는 스킬은 칸 안에 횟수만")
	_check(_cost_text(costs["cross_slash"]) == "▲" and _cost_text(costs["steel_charge"]).is_empty()
		and not (badges["opportunity"] as Label).visible and _cost_text(costs["opportunity"]).is_empty(),
		"함께 쓰는 다른 턴 자원만 기호로 잇고 이동력은 기호 없음")
	_check((badges["steel_charge"] as Label).text == "×1" and (badges["potion"] as Label).text == "×0",
		"호버에서 제거한 스킬 횟수·물약 개수는 배지에 유지")
	var badge: Label = badges["battle_cry"] as Label
	var cost: Control = costs["battle_cry"] as Control
	_check(badge.size.y <= 15 and not badge.get_global_rect().intersects(cost.get_global_rect()),
		"횟수 배지는 작고 비용 기호와 겹치지 않음: badge=%s cost=%s min=%s font=%d fontheight=%f" % [
			badge.get_global_rect(), cost.get_global_rect(), badge.get_combined_minimum_size(),
			badge.get_theme_font_size("font_size"), badge.get_theme_font("font").get_height(9)])
	_check((buttons["potion"] as Button).disabled, "효과 없는 동작 비활성화")
	var before: int = units[0].reaction_left
	(buttons["opportunity"] as Button).pressed.emit()
	(buttons["opportunity"] as Button).pressed.emit()
	_check(units[0].reaction_left == before and (battle.get("selection") as CombatSelection).selected_action == "attack",
		"자기 턴의 반응 항목은 아무 동작도 실행하지 않음")


func _test_resources() -> void:
	print("TST _test_resources %d %s" % [Time.get_ticks_msec(), _digest()])
	var buttons: Dictionary = hud.get("_actions")
	var titles: Array = hud.get("_titles")
	units[0].action_left = 0
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	_check((titles[0] as Label).text == "행동 ○" and (titles[2] as Label).text == "반응 ◇",
		"소비 자원은 빈 기호")
	_check(not (buttons["holy_veil"] as Button).disabled and (buttons["cross_slash"] as Button).disabled
		and (buttons["battle_cry"] as Button).disabled, "행동을 쓰면 행동 스킬만 비활성화하고 보조 행동 장막은 활성화")
	_check((buttons["opportunity"] as Button).disabled and (buttons["counter"] as Button).disabled, "반응을 쓰면 반응 칸도 꺼진 표시")
	units[0].reaction_left = 1
	battle.call("_update_turn_ui")
	_check(not (buttons["opportunity"] as Button).disabled, "반응이 남으면 자기 턴에도 켜진 표시")
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	(buttons["holy_veil"] as Button).pressed.emit()
	_check(units[0].bonus_action_left == 1 and units[0].shield_points == 0, "자기 대상 첫 클릭은 미리보기")
	actions.dice = ScriptedDice.new([7], [12])
	(buttons["holy_veil"] as Button).pressed.emit()
	_check((titles[0] as Label).text == "행동 ○" and (titles[1] as Label).text == "보조 행동 △"
		and units[0].shield_points == 7 and units[0].shield_turns == CombatActionRules.SHIELD_TURNS,
		"성스러운 장막은 보조 행동 기호 한 개만 쓰고 건강 굴림값만큼 방어막")
	_check("방어막 7 (3턴)" in hud.status_text(), "유닛 정보에 방어막 값과 남은 턴 표시")
	_check((buttons["holy_veil"] as Button).disabled, "보조 행동 소진 비활성화")
	units[0].clear_unit_effects()
	units[0].movement_left = 0
	units[0].action_left = 0
	battle.call("_update_turn_ui")
	_check(FramePixels.face(hud.end_button.get_theme_stylebox("normal")) == PROMPT_FACE and turns.current_unit == units[0],
		"할 일이 없으면 색만 변경하고 턴 유지")
	await process_frame


## 반사신경 비모달 안내 배너(#824): 맵 클릭을 막지 않고 배너와 넘기기 버튼만 표시한다. 호버 미리보기·맵 좌클릭 확정·Esc 넘기기를 검증한다.
func _test_reflex_dialog() -> void:
	print("TST _test_reflex_dialog %d %s" % [Time.get_ticks_msec(), _digest()])
	var cells: Array[Vector2i] = [Vector2i(3, 9), Vector2i(5, 9)]
	var skipped: Array[bool] = []
	hud.reaction_selected.connect(func(use_reaction: bool) -> void: skipped.append(use_reaction))
	hud.show_reaction("reflex", "적의 공격이 명중했습니다.", cells)
	var dialog: ConfirmationDialog = hud.reaction_dialog
	_check(hud.reflex_banner.visible and not dialog.visible and hud.is_reaction_open()
		and hud.reflex_skip_button.text == "넘기기", "반사신경: 중앙 모달 대신 비모달 배너와 넘기기 버튼 표시")
	_check("이동력 1" in (hud.reflex_banner.find_child("Hint", true, false) as Label).text, "반사신경 배너의 조작 줄에 비용")
	hud.reflex_skip_button.pressed.emit()
	_check(not hud.reflex_banner.visible and not hud.is_reaction_open() and skipped == [false],
		"넘기기 버튼을 누르면 배너를 닫고 반응을 넘김")
	hud.show_reaction("opportunity", "벗어납니다.")
	_check(dialog.visible and not hud.reflex_banner.visible and dialog.get_ok_button().visible
		and dialog.get_ok_button().text == "공격" and dialog.title == "기회 공격하시겠습니까?", "기회 공격은 기존 중앙 확인 창 유지, 물음은 제목")
	hud.hide_reaction()
	hud.show_reaction("counter", "빗나갔습니다.")
	_check(dialog.title == "반격하시겠습니까?" and dialog.get_ok_button().text == "반격", "반격의 물음은 제목")
	hud.hide_reaction()
	# battle 배선: 반사신경 대기 중 호버 미리보기, Esc(ui_cancel) 넘기기(일시정지 창 열지 않음), 맵 좌클릭 확정.
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var at: Vector2i = units[1].cell
	var candidate: Vector2i = at + Vector2i(1, 0)
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [at + Vector2i(-1, 0), candidate]
	actions.reaction_requested.emit("reflex", "배선 확인")
	_check(hud.reflex_banner.visible and not dialog.visible, "battle 배선에서도 반사신경은 비모달 배너 표시")
	var screen_pos: Vector2 = battle.get_canvas_transform() * map.to_global(map.map_to_surface(candidate))
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = screen_pos
	battle._input(motion)
	_check(map.get_node_or_null("MovementPath") != null, "반사신경 후보 칸 호버 시 1칸 경로 미리보기 표시")
	var esc: InputEventKey = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	battle._input(esc)
	_check(actions.pending_reactor == null and not hud.reflex_banner.visible
		and not (battle.get("pause_menu") as Control).visible,
		"반사신경 대기 중 Esc(ui_cancel)는 일시정지 창을 열지 않고 반응을 넘김")
	# 맵 좌클릭으로 후보 칸 즉시 확정.
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [at + Vector2i(-1, 0), candidate]
	(battle.get("camera") as CombatCamera).set("_pressed", InputEventMouseButton.new())
	actions.reaction_requested.emit("reflex", "맵 클릭 확인")
	_check((battle.get("camera") as CombatCamera).get("_pressed") == null, "반응을 묻기 전에 누른 맵 클릭은 버려 답이 되지 않음")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen_pos
	battle._unhandled_input(click)
	_check(actions.pending_reactor == null and not hud.reflex_banner.visible,
		"반사신경 후보 칸 좌클릭으로 배너를 닫고 대기를 확정함")
	# 키보드·컨트롤러 방향키로 후보 칸을 순회하고 Enter(ui_accept)로 확정한다.
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [at + Vector2i(-1, 0), candidate]
	actions.reaction_requested.emit("reflex", "키보드 선택 확인")
	var right_key: InputEventKey = InputEventKey.new()
	right_key.keycode = KEY_RIGHT
	right_key.pressed = true
	battle._input(right_key)
	_check(map.get_node_or_null("MovementPath") != null, "반사신경 방향키 입력 시 후보 칸 경로 미리보기 표시")
	var enter_key: InputEventKey = InputEventKey.new()
	enter_key.keycode = KEY_ENTER
	enter_key.pressed = true
	battle._input(enter_key)
	_check(actions.pending_reactor == null and not hud.reflex_banner.visible,
		"반사신경 방향키 선택 뒤 Enter로 대기를 확정함")
	actions.pending_kind = ""
	actions.pending_cells = []


func _test_archer_and_enemy() -> void:
	print("TST _test_archer_and_enemy %d %s" % [Time.get_ticks_msec(), _digest()])
	var buttons: Dictionary = hud.get("_actions")
	var containers: Array = hud.get("_containers")
	var before: int = units[0].movement_left
	hud.unit_selected.emit(units[1])
	_check(turns.current_unit == units[1] and units[0].movement_left == before, "초상 전환 자원 유지")
	_check_ability_slots(["d6", "d12", "d20", "d6", "d4", "d8"], "궁수로 전환하면 능력치 주사위 갱신")
	# 궁수의 반응 칸에는 반사신경만 있다. 기회 공격·반격은 없다.
	_check((containers[2] as Control).visible and (buttons["reflex"] as Button).visible
		and not (buttons["opportunity"] as Button).visible and not (buttons["counter"] as Button).visible,
		"궁수 반응 컨테이너는 반사신경 버튼만 표시")
	_check((buttons["reflex"] as Button).text.is_empty() and (buttons["reflex"] as Button).icon == CombatActionRules.icon_of("reflex")
		and (buttons["reflex"] as Button).icon != null and "반응 1 + 이동력 1" in hud.action_tooltip_text("reflex"),
		"반사신경은 아이콘을 보이고 호버에 비용: " + hud.action_tooltip_text("reflex"))
	for action: String in ["attack", "aegisal", "bow_bash", "jump", "stealth"]:
		_check((buttons[action] as Button).visible, "궁수 스킬 표시: " + action)
	_check((buttons["stealth"] as Button).text.is_empty() and (buttons["stealth"] as Button).icon == CombatActionRules.icon_of("stealth")
		and (buttons["stealth"] as Button).icon != null and "전투마다 1회 · 1회 남음" in hud.action_tooltip_text("stealth")
		and hud.action_tooltip_text("stealth").begins_with("은신\n"),
		"은신은 아이콘을 보이고 호버에 횟수: " + hud.action_tooltip_text("stealth"))
	_check(not (buttons["cross_slash"] as Button).visible and not (buttons["disengage"] as Button).visible,
		"궁수 스킬만 표시")
	_check(battle.call("preview_enemy", units[2]), "적 미리보기 연결")
	_check(hud.unit_label.text == "풋내기 야만인" and "AC 4" in hud.vitals_label.text,
		"미리보기는 유닛 정보 자리를 사용하고 대상 AC를 표시")
	_check((buttons["aegisal"] as Button).visible, "미리보기에도 현재 아군의 스킬 유지")
	hud.unit_selected.emit(units[0])
	hud.end_button.pressed.emit()
	hud.end_button.pressed.emit()
	_check(not turns.current_unit.is_ally and hud.unit_label.text == turns.current_unit.get_display_name(),
		"적 턴에는 행동 중인 적 정보")
	_check(not hud.has_node("Move") and not hud.has_node("InputHint"), "이동 버튼과 상시 입력 안내 없음")
	_check(hud.end_button.disabled and hud.end_button.text == "적 턴", "적 턴 종료는 AI가 처리하며 버튼은 잠기고 적 턴이라고 적음")
	_check((buttons["aegisal"] as Button).visible and (buttons["aegisal"] as Button).disabled
		and (containers[2] as Control).visible, "적 턴에는 마지막 궁수 패널 회색 유지")
	for button: Button in buttons.values():
		if button.is_visible_in_tree():
			_check(button.disabled, "적 턴 입력 잠금: " + button.text)
	actions.busy = true
	battle.call("_update_turn_ui")
	_check(hud.end_button.disabled, "반응 대기 중 턴 종료 잠금")
	actions.busy = false


## 나무 불타기 안내와 그림(#529): 화살 안내 줄과, 탄 나무의 그림이 사라짐.
func _test_tree_burn_ui() -> void:
	print("TST _test_tree_burn_ui %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var archer: CombatUnit = units[1]
	var grid: CombatGrid = actions.grid
	var original: CombatStage = battle.stages[0]
	var staged: CombatStage = original.duplicate() as CombatStage
	staged.scenery = {Vector2i(2, 5): "tree", Vector2i(6, 5): "tree"}
	grid.blocked_cells = staged.get_blocked_cells()
	grid.trees = staged.tree_cells()
	(battle.get_node("Map") as CombatMap).build_grid(grid, staged.tile_set, staged)
	var tree: Vector2i = grid.trees[0]
	var corners: Array[Vector2i] = [Vector2i(0, 9), Vector2i(9, 9), Vector2i(9, 0), Vector2i(0, 0)]
	var corner: int = 0
	for unit: CombatUnit in units:
		if unit != archer and corner < corners.size():
			unit.cell = corners[corner]
			corner += 1
	var stand: Vector2i = Vector2i(-1, -1)
	for neighbor: Vector2i in CombatGrid.bordering_cells(tree):
		if grid.is_floor(neighbor) and not grid.is_blocked(neighbor) and grid.unit_at(neighbor) == null:
			stand = neighbor
	archer.cell = stand
	turns.select_unit(archer)
	battle.call("_update_turn_ui")
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	selection.choose_action(archer, actions, "trick_arrow")
	selection.choose_aim(archer, actions, tree)
	var trick_note: String = selection.build_preview(archer, actions, units).target_note
	_check(tr("화염이 나오면 나무가 타서 길이 열림") in trick_note, "장난스러운 화살이 나무를 겨누면 안내: " + trick_note)
	var plain: Vector2i = Vector2i(-1, -1)
	for cell: Vector2i in actions.aim_cells(archer, "firework_arrow"):
		if actions.aim_area(archer, "firework_arrow", cell).all(func(area_cell: Vector2i) -> bool: return not grid.is_tree(area_cell)):
			plain = cell
			break
	selection.choose_action(archer, actions, "firework_arrow")
	selection.choose_aim(archer, actions, plain)
	var plain_firework: String = selection.build_preview(archer, actions, units).target_note
	selection.choose_action(archer, actions, "trick_arrow")
	selection.choose_aim(archer, actions, plain)
	var plain_trick: String = selection.build_preview(archer, actions, units).target_note
	_check(plain != Vector2i(-1, -1) and tr("나무가 타서 길이 열림") not in plain_firework
		and tr("나무가 타서 길이 열림") not in plain_trick, "나무가 없으면 안내 줄 없음")
	selection.choose_action(archer, actions, "firework_arrow")
	selection.choose_aim(archer, actions, tree)
	var firework_note: String = selection.build_preview(archer, actions, units).target_note
	_check(tr("나무가 타서 길이 열림") in firework_note, "폭죽 영역에 나무가 있으면 안내: " + firework_note)
	selection.reset()
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var markers: Array = (map.get("_blocked_markers") as Array).filter(func(marker: Node2D) -> bool: return marker.get_meta("tree", false))
	actions.touch_attribute(tree, "fire", archer)
	battle.call("_update_turn_ui")
	var left: Array = (map.get("_blocked_markers") as Array).filter(func(marker: Node2D) -> bool: return marker.get_meta("tree", false))
	_check(left.size() == markers.size() - 1 and left.all(func(marker: Node2D) -> bool: return marker.get_meta("cell") != tree),
		"탄 나무의 그림만 사라짐: %d → %d" % [markers.size(), left.size()])
	grid.blocked_cells = original.get_blocked_cells()
	grid.trees = original.tree_cells()
	map.build_grid(grid, original.tile_set, original)
	actions.burned_trees.clear()


## 궁수 스킬 패널과 무빙샷 입력(#528): 공격 뒤 선택이 무빙샷으로 바뀌고, 같은 빈 칸을 두 번 좌클릭하면 도약한다.
func _test_archer_moving_shot_input() -> void:
	print("TST _test_archer_moving_shot_input %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var archer: CombatUnit = units[1]
	archer.armor = actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	var target: CombatUnit = units[3]
	units[0].cell = Vector2i(0, 9)
	archer.cell = Vector2i(4, 4)
	units[2].cell = Vector2i(9, 9)
	target.cell = Vector2i(4, 7)
	target.reaction_left = 0
	turns.select_unit(archer)
	battle.call("_update_turn_ui")
	await process_frame
	var buttons: Dictionary = hud.get("_actions")
	var passives: Dictionary = hud.get("_passives")
	var dots: Dictionary = hud.get("_passive_dots")
	var shown: Array[String] = []
	for action: String in buttons:
		if (buttons[action] as Button).is_visible_in_tree():
			shown.append(action)
	_check(shown == ["attack", "trick_arrow", "firework_arrow", "whistle", "aegisal", "bow_bash", "shove", "jump", "oil_throw", "stealth", "reflex"], "궁수 스킬 패널의 버튼(공용 밀치기 포함, 물약 칸이 비면 물약류 버튼은 숨김): " + str(shown))
	# 기름병 던지기: 버튼을 고르고 칸을 한 번 누르면 십자 범위를 보이고, 같은 칸을 다시 누르면 던진다(#500 2a).
	var oil_cells: Array[Vector2i] = []
	oil_cells.assign(actions.aim_cells(archer, "oil_throw").filter(func(cell: Vector2i) -> bool:
		return cell != archer.cell and actions.grounds.oil_site_ok(cell, cell)))
	_check(not oil_cells.is_empty(), "기름병 검사 전제: 던질 수 있는 칸이 있음")
	if not oil_cells.is_empty():
		battle.call("_on_action_selected", "oil_throw")
		var oil_selection: CombatSelection = battle.get("selection") as CombatSelection
		_check(oil_selection.selected_action == "oil_throw", "기름병 던지기 버튼은 칸 조준 모드로 들어감")
		battle.call("_select_aim_cell", oil_cells[0])
		_check(actions.get_grounds().all(func(ground: CombatGrounds.Ground) -> bool: return ground.kind != "oil")
			and oil_selection.preview_cell == oil_cells[0], "첫 클릭은 칸만 고르고 던지지 않음")
		battle.call("_select_aim_cell", oil_cells[0])
		_check(actions.get_grounds().any(func(ground: CombatGrounds.Ground) -> bool:
			return ground.kind == "oil" and ground.cell == oil_cells[0]) and archer.oil_throw_left == 0,
			"같은 칸을 다시 누르면 그 칸에 기름을 던짐")
		actions.grounds.remove_kind("oil")
		archer.oil_throw_left = 1
		archer.bonus_action_left = 1
		battle.call("_update_turn_ui")
	# 물약류 버튼(#576): 가진 종류만 보이고 개수를 배지로 보이며 기름병 던지기 앞에 놓인다.
	var potion_button: Button = buttons["potion"]
	var bottle_button: Button = buttons["oil_bottle"]
	_check(not potion_button.is_visible_in_tree() and not bottle_button.is_visible_in_tree(), "물약 칸이 비면 두 종류 버튼 모두 숨김")
	archer.potions.assign(["healing_potion", "oil_bottle", "oil_bottle"])
	battle.call("_update_turn_ui")
	var badges: Dictionary = hud.get("_badges")
	_check(potion_button.is_visible_in_tree() and bottle_button.is_visible_in_tree()
		and (badges["potion"] as Label).text == "×1" and (badges["oil_bottle"] as Label).text == "×2",
		"가진 종류마다 버튼과 남은 개수 배지")
	_check(potion_button.get_index() < bottle_button.get_index() and bottle_button.get_index() < (buttons["oil_throw"] as Button).get_index(),
		"버튼 순서는 회복 물약, 기름병, 기름병 던지기")
	var bottle_icon: Texture2D = bottle_button.icon
	_check(bottle_icon != null and bottle_icon != (buttons["oil_throw"] as Button).icon and bottle_icon != potion_button.icon,
		"기름병 버튼은 던지기·회복 물약과 다른 그림")
	archer.potions.assign(["oil_bottle"])
	battle.call("_update_turn_ui")
	_check(not potion_button.is_visible_in_tree() and bottle_button.is_visible_in_tree(), "회복 물약이 없으면 그 버튼만 숨김")
	var bottle_cells: Array[Vector2i] = []
	bottle_cells.assign(actions.aim_cells(archer, "oil_bottle").filter(func(cell: Vector2i) -> bool:
		return cell != archer.cell and actions.grounds.oil_site_ok(cell, cell)))
	_check(not bottle_cells.is_empty(), "기름병 검사 전제: 던질 수 있는 칸이 있음")
	if not bottle_cells.is_empty():
		battle.call("_on_action_selected", "oil_bottle")
		var bottle_selection: CombatSelection = battle.get("selection") as CombatSelection
		_check(bottle_selection.selected_action == "oil_bottle", "기름병 버튼은 칸 조준 모드로 들어감")
		battle.call("_select_aim_cell", bottle_cells[0])
		_check(archer.potions == ["oil_bottle"] and bottle_selection.preview_cell == bottle_cells[0], "첫 클릭은 칸만 고름")
		battle.call("_select_aim_cell", bottle_cells[0])
		_check(actions.get_grounds().any(func(ground: CombatGrounds.Ground) -> bool:
			return ground.kind == "oil" and ground.cell == bottle_cells[0]) and archer.potions.is_empty() and archer.oil_throw_left == 1
			and not bottle_button.is_visible_in_tree(), "같은 칸을 다시 누르면 던지고 마지막 기름병이면 버튼이 사라짐")
		actions.grounds.remove_kind("oil")
		archer.bonus_action_left = 1
		battle.call("_update_turn_ui")
	# 장난스러운 화살·폭죽 화살(#500 2b): 첫 클릭은 칸만 고르고 같은 칸을 다시 누르면 쏜다.
	var free_cells: Array[Vector2i] = []
	free_cells.assign(actions.aim_cells(archer, "trick_arrow").filter(func(cell: Vector2i) -> bool:
		return actions.grid.unit_at(cell) == null and actions.grid.prop_at(cell) == null))
	_check(not free_cells.is_empty(), "화살 검사 전제: 빈 칸이 있음")
	if not free_cells.is_empty():
		var arrow_selection: CombatSelection = battle.get("selection") as CombatSelection
		for arrow: String in ["trick_arrow", "firework_arrow"]:
			archer.action_left = 1
			archer.firework_arrow_left = 1
			actions.dice = ScriptedDice.new([], []).then_seeded()
			battle.call("_on_action_selected", arrow)
			_check(arrow_selection.selected_action == arrow, "%s 버튼은 칸 조준 모드로 들어감" % arrow)
			await battle.call("_select_aim_cell", free_cells[0])
			_check(archer.action_left == 1 and arrow_selection.preview_cell == free_cells[0], "%s 첫 클릭은 칸만 고름" % arrow)
			await battle.call("_select_aim_cell", free_cells[0])
			_check(archer.action_left == 0 and (arrow != "firework_arrow" or archer.firework_arrow_left == 0),
				"%s 같은 칸을 다시 누르면 쏨" % arrow)
		archer.action_left = 1
		archer.firework_arrow_left = 1
		archer.moving_shot_ready = false
		archer.moving_shot_spent = false
		arrow_selection.finish_execution()
		battle.call("_update_turn_ui")
	_check((passives["moving_shot"] as Button).visible and not (passives["phalanx"] as Button).visible
		and not (dots["moving_shot"] as Label).visible and (passives["moving_shot"] as Button).disabled,
		"궁수 패시브 칸의 무빙샷은 도약할 수 없는 동안 꺼짐")
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	# 활 후려치기를 고르고 주변의 적을 처음 누르면, 필드 미리보기가 힘 d6 근접 판정(원거리 불리 없음)을 보인다.
	target.cell = Vector2i(4, 5)
	battle.call("_update_turn_ui")
	await process_frame
	(buttons["bow_bash"] as Button).pressed.emit()
	await _click(target.get_global_transform_with_canvas() * Vector2(0, target.floor_offset_y))
	var bash: CombatChecks.AttackPreview = actions.grid.attack_preview(archer, target, "bow_bash")
	_check(selection.selected_action == "bow_bash" and selection.preview_target == target and archer.bonus_action_left == 1
		and actions.grid.attack_preview(archer, target).mode == CombatChecks.RollMode.DISADVANTAGE
		and hud.preview_label.text == tr("명중률 %.1f%% · %s") % [bash.chance * 100.0, tr("일반")],
		"활 후려치기 필드 미리보기는 그 동작의 명중률과 일반 판정: " + hud.preview_label.text)
	(buttons["attack"] as Button).pressed.emit()
	target.cell = Vector2i(4, 7)
	battle.call("_update_turn_ui")
	await process_frame
	actions.dice = ScriptedDice.new([15, 2], [20, 20])
	var point: Vector2 = target.get_global_transform_with_canvas() * Vector2(0, target.floor_offset_y)
	await _click(point)
	await _click(point)
	_check(archer.action_left == 0 and archer.moving_shot_ready and selection.selected_action == "moving_shot",
		"공격 뒤 선택이 무빙샷으로 바뀜")
	var cells: Array[Vector2i] = battle.get("movement_cells")
	_check(cells.size() == 8 and CombatGrid.surrounding_cells(archer.cell).all(func(cell: Vector2i) -> bool: return cell in cells),
		"도약할 주변 빈 칸 8개를 표시: " + str(cells))
	_check((dots["moving_shot"] as Label).visible and not (passives["moving_shot"] as Button).disabled,
		"도약할 수 있는 동안 무빙샷 켜짐 점")
	(buttons["aegisal"] as Button).pressed.emit()
	_check(selection.selected_action == "aegisal" and archer.moving_shot_ready and archer.bonus_action_left == 1,
		"다른 버튼을 고르기만 하면 도약 기회가 남음")
	(passives["moving_shot"] as Button).pressed.emit()
	_check(selection.selected_action == "moving_shot", "무빙샷 패시브 버튼으로 다시 도약 선택")
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var leap: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(5, 4))
	# 도약 미리보기의 미끌거림 안내(#600): 기름 칸에 착지하면 보이고, 기름이 없으면 보이지 않는다.
	var slip_note: String = "미끌거림: 솜씨 내성 DC %d" % CombatGrounds.SLIP_DC
	var dry: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(4, 3))
	await _click(dry)
	_check(selection.preview_cell == Vector2i(4, 3) and slip_note not in hud.preview_label.text,
		"기름이 없는 도약 미리보기에는 미끌거림 안내가 없음: " + hud.preview_label.text)
	actions.grounds.add(archer, Vector2i(5, 4), "oil")
	await _click(leap)
	_check(archer.cell == Vector2i(4, 4) and selection.preview_cell == Vector2i(5, 4), "첫 좌클릭은 착지 칸 미리보기")
	_check(slip_note in hud.preview_label.text, "기름 칸으로 도약하는 미리보기에 미끌거림 안내: " + hud.preview_label.text)
	actions.grounds.clear()
	await _click(leap)
	_check(archer.cell == Vector2i(5, 4) and archer.movement_left == archer.get_movement() and not archer.moving_shot_ready
		and selection.selected_action == "attack" and not (dots["moving_shot"] as Label).visible,
		"같은 칸 두 번째 좌클릭으로 이동력 없이 도약하고 선택을 되돌림")
	# 걷기 미리보기의 미끌거림 안내는 그대로다(#600 회귀).
	actions.grounds.add(archer, Vector2i(5, 5), "oil")
	var walk: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(5, 6))
	await _click(walk, MOUSE_BUTTON_RIGHT)
	_check(selection.selected_action == "move" and not selection.preview_path.is_empty() and slip_note in hud.preview_label.text,
		"걷기 미리보기는 기름 칸 경로에 미끌거림 안내: " + hud.preview_label.text)
	actions.grounds.clear()
	selection.clear_preview()
	# 뒤 검사가 쓰는 처음 배치로 되돌린다.
	units[0].cell = Vector2i(4, 9)
	archer.cell = Vector2i(5, 9)
	units[2].cell = Vector2i(4, 8)
	target.cell = Vector2i(7, 9)
	_reset_units()
	battle.call("_update_turn_ui")


# WCAG 2 상대 휘도의 명암비. Color는 sRGB 값을 담는다.
func _contrast_ratio(a: Color, b: Color) -> float:
	var la: float = a.srgb_to_linear().get_luminance()
	var lb: float = b.srgb_to_linear().get_luminance()
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## 기록은 결과를 밝게, 굴림식을 흐리게 보이고 접힌 칸에서는 굴림식을 뺀다.
func _test_log_style() -> void:
	print("TST _test_log_style %d %s" % [Time.get_ticks_msec(), _digest()])
	hud._log_names = {"아군 궁수": CombatLogStyle.ALLY_COLOR, "새끼 거미": CombatLogStyle.ENEMY_COLOR}
	hud.set_log_expanded(false)
	hud.add_log("아군 궁수 공격: 명중 · 불리: 산만함 · 솜씨 d20 3, 14 중 3 + 1 = 4 (필요 AC 4)")
	hud.add_log("새끼 거미에게 피해 12 (애기살 · 솜씨 d20 3, 12 중 12 + 0) · 남은 HP 0")
	hud.add_log("아군 궁수 이동: 3칸, 남은 이동 1")
	_check(hud.message_label.get_parsed_text() == "새끼 거미에게 피해 12 · 남은 HP 0\n아군 궁수 이동: 3칸, 남은 이동 1",
		"접힌 기록은 최근 두 기록의 결과만 보임: " + hud.message_label.get_parsed_text().right(80))
	var text: String = "\n".join(hud._log_results)
	_check("[color=#%s]아군 궁수[/color]" % CombatLogStyle.ALLY_COLOR.to_html(false) in text
		and "[color=#%s]새끼 거미[/color]에게" % CombatLogStyle.ENEMY_COLOR.to_html(false) in text
		and "[color=#%s][b]명중[/b][/color]" % UiType.GOOD_COLOR.to_html(false) in text and "[b]12[/b]" in text, "편 색 이름, 굵은 결과와 피해")
	hud.set_log_expanded(true)
	_check("명중 · 불리: 산만함 · 솜씨 d20 3, 14 중 3 + 1 = 4 (필요 AC 4)" in hud.message_label.get_parsed_text()
		and "피해 12 (애기살 · 솜씨 d20 3, 12 중 12 + 0) · 남은 HP 0" in hud.message_label.get_parsed_text()
		and "[color=#%s] · 불리: 산만함" % CombatLogStyle.DIM_COLOR.to_html(false) in hud.message_label.text, "펼치면 흐린 굴림식까지 모두 보임")
	hud.set_log_expanded(false)


func _test_log_and_status() -> void:
	print("TST _test_log_and_status %d %s" % [Time.get_ticks_msec(), _digest()])
	# 라운드는 이 검사 안에서 직접 정한다.
	hud._log_lines.clear()
	hud._log_details.clear()
	hud._log_results.clear()
	hud._log_rounds.clear()
	hud._turns = null
	hud._current_round = 1
	hud.set_log_expanded(false)
	hud.add_log("첫째")
	hud.add_log("둘째")
	_check(not hud.is_log_expanded() and hud.log_toggle_button.text == "≡"
		and hud.message_label.get_parsed_text() == "첫째\n둘째",
		"접힌 기록은 라운드 머리줄 없이 최근 두 기록: " + hud.message_label.get_parsed_text())
	hud._current_round = 2
	hud.add_log("셋째")
	hud._current_round = 3
	hud.add_log("넷째")
	_check(hud.message_label.get_parsed_text() == "셋째\n넷째",
		"접힌 기록은 라운드와 관계없이 최근 두 기록만 보임: " + hud.message_label.get_parsed_text())
	hud.log_toggle_button.pressed.emit()
	_check(hud.is_log_expanded() and hud.message_label.get_parsed_text() == "1라운드\n첫째\n둘째\n2라운드\n셋째\n3라운드\n넷째",
		"#962: ≡ 클릭 시 그 전투의 전체 기록을 보임: " + hud.message_label.get_parsed_text())
	var oldest: Color = CombatTurnHud.TEXT_PRIMARY
	oldest.a = 0.6
	_check(hud.message_label.text.contains("[color=#%s]첫째" % oldest.to_html())
		and hud.message_label.text.contains("[color=#%s]셋째" % Color(CombatTurnHud.TEXT_PRIMARY, 0.75).to_html())
		and hud.message_label.text.contains("[color=#%s]넷째" % CombatTurnHud.TEXT_PRIMARY.to_html()),
		"#962: 오래된 라운드의 줄일수록 흐림")
	var log_panel: PanelContainer = hud.get_node("CombatLog") as PanelContainer
	var expanded_height: float = log_panel.size.y
	_check(expanded_height >= hud._log_line_height * 5.0, "#962: 펼친 기록 높이 %.1f" % expanded_height)
	hud.log_toggle_button.pressed.emit()
	var collapsed_height: float = hud._log_line_height * 2.0 + CombatTurnHud.LOG_PADDING.y * 2.0
	_check(not hud.is_log_expanded() and hud.message_label.get_parsed_text() == "셋째\n넷째"
		and is_equal_approx(log_panel.size.y, collapsed_height),
		"≡ 재클릭 시 최근 두 줄로 접힘: %.1f" % log_panel.size.y)
	log_panel.mouse_entered.emit()
	_check(hud.message_label.get_parsed_text().begins_with("1라운드\n첫째")
		and is_equal_approx(log_panel.size.y, expanded_height),
		"#962: 마우스를 올리면 전체 기록을 펼침")
	log_panel.mouse_exited.emit()
	_check(hud.message_label.get_parsed_text() == "셋째\n넷째", "#962: 마우스가 떠나면 다시 접힘")
	for index: int in range(CombatTurnHud.LOG_MAX_LINES + 5):
		hud.add_log("줄%d" % index)
	_check(hud.log_lines().size() == CombatTurnHud.LOG_MAX_LINES and hud.log_lines()[0] == "줄5",
		"#962: 기록은 200줄 상한에서 오래된 줄부터 버림: %d" % hud.log_lines().size())
	_check(is_equal_approx(log_panel.size.y, collapsed_height), "기록이 많아도 접힌 칸은 두 줄: %.1f" % log_panel.size.y)
	# 굵은 글자가 든 실제 기록도 두 개가 모두 보인다.
	hud.add_log("새끼 거미 공격: 명중 · 힘 d4 3 + 5 = 8 (필요 AC 5)")
	hud.add_log("아군 전사에게 피해 4 (힘 d4 1 + 3) · 남은 HP 7")
	_check(hud.message_label.get_parsed_text() == "새끼 거미 공격: 명중\n아군 전사에게 피해 4 · 남은 HP 7"
		and hud.message_label.size.y >= hud.message_label.get_content_height() and log_panel.size.y <= collapsed_height + 4.0,
		"굵은 글자가 든 두 기록: %s %.1f" % [hud.message_label.get_parsed_text(), log_panel.size.y])
	# 긴 기록은 줄을 바꿔 세 줄까지 쓰고, 그래도 넘치면 앞 기록을 통째로 뺀다.
	hud.add_log("아군 궁수 공격 대상이 없어 다음 차례까지 주변에서 기다림")
	_check(hud.message_label.get_line_count() == 3 and hud.message_label.get_parsed_text().begins_with("아군 전사에게 피해 4")
		and log_panel.size.y <= collapsed_height + hud._log_line_height + 4.0, "짧은 기록과 두 줄 기록: " + hud.message_label.get_parsed_text())
	hud.add_log("아군 궁수 공격 대상이 없어 다음 차례까지 사방에서 기다림")
	_check(hud.message_label.get_line_count() == 2 and "사방" in hud.message_label.get_parsed_text() and "주변" not in hud.message_label.get_parsed_text(),
		"두 줄 기록이 이어지면 마지막 하나만: " + hud.message_label.get_parsed_text())
	var bar: VScrollBar = hud.message_label.get_v_scroll_bar()
	_check(bar.modulate.a == 0.0 and bar.get_combined_minimum_size().x == 0.0, "#986: 접힌 기록의 숨긴 막대는 폭이 0임")
	hud.set_log_expanded(true)
	await process_frame
	_check(bar.modulate.a == 1.0 and bar.get_combined_minimum_size().x > 0.0, "#986: 펼치면 스크롤 막대가 다시 보임")
	hud.set_log_expanded(false)
	# 틀 없이 어두운 판과 글자, 1px 어두운 그림자만 보인다.
	var log_face: StyleBoxFlat = log_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(log_face.draw_center and log_face.bg_color == CombatTurnHud.LOG_FACE_COLOR and log_face.get_border_width_min() == 0
		and hud.message_label.get_theme_color("font_shadow_color").a > 0.5
		and hud.message_label.get_theme_constant("shadow_offset_x") == 1
		and hud.message_label.get_theme_constant("shadow_offset_y") == 1,
		"#962: 전투 기록은 테두리 없이 어두운 판과 1px 그림자")
	hud.add_log("아군 전사 공격: 힘 d20 [11] +0 = 11")
	_check(hud.message_label.text.contains("[img=12x12]") and hud.message_label.text.contains("strength.png")
		and "힘 d20 [11]" in hud.message_label.get_parsed_text(),
		"전투 로그의 능력치 표기에 12px 아이콘과 색을 인라인 적용한다")
	_test_log_style()
	units[2].is_stunned = true
	units[2].hit_points = 5
	battle.call("_update_turn_ui")
	hud.show_unit(units[2])
	_check("기절" in hud.status_text() and "◎" not in hud.status_text(),
		"기절은 유닛 정보에 반영하고 표식(#528 삭제)은 없음")
	_check(hud.health_bar.value == 5, "대상 HP 갱신")
	units[2].fallen = true
	hud.show_unit(units[2])
	_check("넘어짐" in hud.status_text(), "넘어짐은 유닛 정보 상태 줄에 보임(#500 2a)")
	units[2].fallen = false
	units[2].stealthed = true
	hud.show_unit(units[2])
	_check("은신" in hud.status_text()
		and units[2].get_status_icons().any(func(entry: Dictionary) -> bool: return entry["id"] == "stealth"),
		"은신은 유닛 정보 상태 줄과 유닛 위 상태 아이콘에 보임")
	# 상태 아이콘에 마우스를 올리면 그 상태 설명이 뜨고, 벗어나면 사라진다(#963).
	var stealth_rect: Rect2 = Rect2()
	for slot: Dictionary in units[2].get_status_layout(units[2].get_status_icons()):
		if slot["entries"][0]["id"] == "stealth":
			stealth_rect = slot["rect"]
	var stealth_point: Vector2 = units[2].get_global_transform_with_canvas() * stealth_rect.get_center()
	# 실제 마우스 이동 입력으로 _input의 HUD 가림 검사까지 지난다. 가림 검사는 직전 이동의 호버 대상을 보므로 두 번 보낸다.
	await _hover_point(stealth_point)
	await _hover_point(stealth_point)
	var stealth_tip: String = hud.status_tip_text()
	await create_timer(0.6).timeout
	var tip_shown: bool = (hud.get_node("StatusTooltip") as Control).visible
	await _hover_point(units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y + 6))
	_check(stealth_tip.begins_with("은신") and tip_shown and hud.status_tip_text().is_empty()
		and not (hud.get_node("StatusTooltip") as Control).visible,
		"상태 아이콘 호버 설명은 아이콘 위에서만 보임: %s" % stealth_tip)
	units[2].stealthed = false
	await _test_status_hover_refresh()
	# 개미지옥에 선 유닛의 칸에 마우스를 올리면 능력치를 펼치지 않아도 제약을 안내한다(마법사 문서 「개미지옥」 표시).
	var antlion_point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y + 6)
	actions.grid.antlion_cells.assign([units[2].cell])
	await _hover_point(antlion_point)
	await create_timer(0.6).timeout
	var hud_tooltip: HoverTooltip = hud._tooltip
	_check(hud_tooltip.visible and "이동력이 절반(올림)" in hud_tooltip.shown_text() and "힘 내성(DC 10)" in hud_tooltip.shown_text()
		and "명중굴림이 불리" in hud_tooltip.shown_text(),
		"개미지옥 위 유닛 호버에 이동력 반감·명중 불리·탈출 판정을 안내함: %s" % hud_tooltip.shown_text())
	# 반응 안내에 가렸다가 닫히면 마우스가 그대로여도 다음 화면 갱신에서 다시 뜬다.
	hud.reflex_banner.show()
	await create_timer(0.1).timeout
	var tip_covered: bool = not hud_tooltip.visible
	hud.reflex_banner.hide()
	battle.call("_update_turn_ui")
	await create_timer(0.6).timeout
	_check(tip_covered and hud_tooltip.visible, "창에 가렸던 개미지옥 안내는 창이 닫히면 다시 뜸")
	# 키보드로 연 버튼 설명은 빼앗지 않고, 포커스가 떠나면 다시 뜬다.
	hud.focus_action_slot(0, false)
	battle.call("_update_turn_ui")
	await create_timer(0.6).timeout
	var button_tip_kept: bool = hud_tooltip.visible and not hud_tooltip.is_active(hud._unit_tip_anchor)
	var toggle: InputEventKey = InputEventKey.new()
	toggle.physical_keycode = KEY_F
	toggle.pressed = true
	root.push_input(toggle, true)
	var card_opened: bool = hud_tooltip.pinned.is_open() and "닫기" in hud_tooltip.pinned.card.shown_text()
	hud._action_slots[0].release_focus()
	battle.call("_update_turn_ui")
	await create_timer(0.6).timeout
	_check(button_tip_kept and hud_tooltip.is_active(hud._unit_tip_anchor), "버튼 설명을 닫으면 개미지옥 안내가 다시 뜸")
	# 스킬 설명 창(#1115)을 고정한 채로도 유닛 안내는 글로 보이고, F는 고정만 푼다.
	root.push_input(toggle, true)
	_check(card_opened and not hud_tooltip.pinned.is_open() and hud_tooltip.shown_text().begins_with("개미지옥\n명중굴림이 불리"),
		"스킬 설명 창 다음의 개미지옥 안내는 글만 보임: " + hud_tooltip.shown_text())
	# 마우스를 멈춘 채 카메라만 움직여도 지금 마우스 아래와 맞춘다. 흔들리는 동안에는 그대로 둔다.
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var saved_camera: Vector2 = camera.position
	GameSettings.shake_enabled = true
	camera.shake(2)
	GameSettings.shake_enabled = false
	camera.position += Vector2(200, 0)
	camera.force_update_scroll()
	battle._process(0.0)
	_check(not hud.unit_tip_text().is_empty(), "흔들리는 동안 개미지옥 안내가 사라지지 않음")
	camera._shake_strength = 0
	battle._process(0.0)
	_check(hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "카메라가 움직여 유닛이 마우스 밑을 떠나면 안내가 사라짐")
	camera.position = saved_camera
	camera.force_update_scroll()
	battle._process(0.0)
	_check(not hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "유닛이 마우스 밑으로 돌아오면 안내를 새로 기다림")
	await create_timer(0.6).timeout
	_check(hud_tooltip.visible, "돌아온 유닛의 안내가 다시 뜸")
	# 유닛을 벗어나면 사라진다.
	await _hover_point(antlion_point + Vector2(0, 40))
	_check(hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "개미지옥 유닛을 벗어나면 안내가 사라짐")
	# 상태 아이콘 설명이 있으면 그것만 보인다.
	units[2].stealthed = true
	battle.call("_update_turn_ui")
	await _hover_point(stealth_point)
	await _hover_point(stealth_point)
	_check(hud.status_tip_text().begins_with("은신") and hud.unit_tip_text().is_empty(), "상태 아이콘 위에서는 아이콘 설명만 보임")
	units[2].stealthed = false
	await _hover_point(antlion_point)
	# 마우스를 멈춘 채 장판이 사라지면 안내도 사라진다.
	actions.grid.antlion_cells.clear()
	battle.call("_update_turn_ui")
	_check(hud.unit_tip_text().is_empty() and not hud_tooltip.visible, "개미지옥이 사라지면 유닛 호버 안내도 사라짐")
	# 넘어진 아군은 턴 종료 위의 일어나기 버튼으로 이동력 절반을 내고 일어난다(#500 2a 설계 결정 5).
	var standing: CombatUnit = actions.turns.current_unit
	_check(standing != null and standing.is_ally, "일어나기 검사 전제: 지금 턴은 아군")
	standing.fallen = true
	var stand_cost: int = CombatActionRules.standing_cost(standing.get_movement())
	standing.movement_left = stand_cost
	battle.call("_update_turn_ui")
	_check(hud.stand_button.visible and not hud.stand_button.disabled
		and hud.stand_button.text == "일어나기 · 이동력 %d" % stand_cost
		and not hud.stand_button.get_global_rect().intersects(hud.end_button.get_global_rect()),
		"넘어진 아군의 턴에는 비용을 적은 일어나기 버튼이 턴 종료 위에 보임")
	_check(FramePixels.face(hud.end_button.get_theme_stylebox("normal")) != PROMPT_FACE,
		"넘어진 아군의 이동력이 일어서기 비용 이상이면 턴 종료를 강조하지 않음(#560)")
	standing.movement_left = stand_cost - 1
	battle.call("_update_turn_ui")
	_check(FramePixels.face(hud.end_button.get_theme_stylebox("normal")) == PROMPT_FACE,
		"이동력이 비용보다 적으면 턴 종료를 강조함(#560)")
	standing.movement_left = stand_cost
	battle.call("_update_turn_ui")
	hud.stand_button.pressed.emit()
	_check(not standing.fallen and standing.movement_left == 0 and not hud.stand_button.visible,
		"남은 이동력이 비용과 같아도 버튼으로 일어나고 버튼이 사라짐")
	standing.movement_left = standing.get_movement()
	actions.apply_status(units[1], units[2], "burn")
	actions.apply_status(units[1], units[2], "burn")
	actions.apply_status(units[0], units[2], "poison")
	hud.show_unit(units[2])
	_check("화상2" in hud.status_text() and "독1" in hud.status_text()
		and "기절" in hud.status_text(),
		"기존 상태 정보에 화상/독 중첩 수를 함께 표시")
	hud.set_stats_expanded(true)
	await process_frame
	_check(hud.get_viewport_rect().encloses(hud.resource_label.get_global_rect())
		and hud.get_viewport_rect().encloses(hud.status_row.get_global_rect()),
		"기절/화상/독의 상태 정보를 함께 표시해도 화면 안에 배치")
	hud.set_stats_expanded(false)
	units[2].begin_stage(false)
	units[1].aegisal_left = 2
	hud.show_unit(units[1])
	_check("애기살 2발" in hud.status_text(), "애기살 남은 발수를 상태 줄에 표시")
	units[1].aegisal_left = 0
	battle.call("_update_turn_ui")
	# 실제 동작의 판정 로그와 숫자 팝업 연결. 마지막 적이 아닌 대상에 확정 명중.
	var hit_sound: AudioStreamPlayer = (battle.get("sounds") as CombatSounds).player(&"hit_flesh")
	var hit_randomizer: AudioStreamRandomizer = hit_sound.stream as AudioStreamRandomizer
	_check(hit_randomizer != null, "타격음은 갈래 스트림")
	var hit_variants_ok: bool = hit_randomizer != null
	for index: int in range(hit_randomizer.streams_count if hit_randomizer != null else 0):
		var variant: AudioStreamOggVorbis = hit_randomizer.get_stream(index) as AudioStreamOggVorbis
		hit_variants_ok = hit_variants_ok and variant != null and variant.get_length() > 0.0 \
			and variant.get_length() < 0.5 and not variant.loop
	_check(hit_variants_ok, "타격음 갈래는 모두 0.5초 미만의 반복 없는 OGG")
	_check(not hit_sound.autoplay and hit_sound.max_polyphony == 4, "타격음 자동 재생 없음·동시4개 제한")
	_check(hit_sound.bus == GameSettings.BUS_SFX, "타격음은 SFX 버스로 나감")
	hit_sound.stop()
	# 짧은 타격음이 다음 프레임 전에 끝날 수 있어 피해 신호 시점의 재생을 관찰한다.
	var hit_played: Array[bool] = []
	var record_hit: Callable = func(_target: Object) -> void: hit_played.append(hit_sound.playing)
	actions.damaged.connect(record_hit)
	units[2].is_stunned = false
	units[2].reaction_left = 0
	units[2].hit_points = 12
	ScriptedDice.arrange_turns(turns, units, units)
	turns.select_unit(units[1])
	units[2].cell = Vector2i(5, 8)
	# 불리는 낮은 값 2를 골라 야만인 AC 4에 빗나간다.
	actions.dice = ScriptedDice.new([3, 2], ScriptedDice.attack_sides(units[1], 2))
	await actions.attack(units[1], units[2])
	_check(not hit_sound.playing and hit_played.is_empty(), "실제 장면의 빗나감은 타격음 무음")
	_check(_has_two_dice_log("불리"),
		"불리 판정은 로그에 주사위 두 값을 모두 표시")
	var has_popup: bool = false
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.text == "빗나감":
			has_popup = true
	_check(has_popup, "실제 빗나감 결과 팝업 연결")
	_check(not _has_feedback(units[1], "공격 %d" % actions.last_attack.total),
		"불리 공격도 공격자 판정 합계 팝업 없음")
	units[1].action_left = 1
	units[2].is_stunned = true
	var advantage_sides: Array[int] = ScriptedDice.attack_sides(units[1], 2) + ScriptedDice.damage_sides(units[1])
	actions.dice = ScriptedDice.new([17, 19, 3], advantage_sides)
	await actions.attack(units[1], units[2])
	_check(hit_played == [true], "실제 피해 신호가 장면의 타격음 재생으로 연결됨")
	actions.damaged.disconnect(record_hit)
	_check(_has_two_dice_log("유리"),
		"유리 판정은 로그에 주사위 두 값을 모두 표시")
	_check(not _has_feedback(units[1], "공격 %d" % actions.last_attack.total),
		"유리 공격도 공격자 판정 합계 팝업 없음")
	_check(_has_feedback(units[2], str(actions.last_damage)), "명중 팝업은 부호 없는 피해 합계")
	await _test_roll_popups()


func _test_hit_sound_mix() -> void:
	print("TST _test_hit_sound_mix %d %s" % [Time.get_ticks_msec(), _digest()])
	var sound: AudioStreamPlayer = (battle.get("sounds") as CombatSounds).player(&"hit_flesh")
	sound.stop()
	# 반복 재생 중인 환경음이 믹서 출력을 채우지 않게 끈다. 타격음만 잰다.
	(battle.get("sounds") as CombatSounds).stop_ambient()
	var capture: AudioEffectCapture = AudioEffectCapture.new()
	capture.buffer_length = 2.0
	var effect_index: int = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	await create_timer(0.08).timeout
	capture.clear_buffer()
	for index: int in range(6):
		actions.damaged.emit(units[2])
	await create_timer(SoundVariants.longest(sound.stream) * (sound.stream as AudioStreamRandomizer).random_pitch + 0.2).timeout
	var samples: PackedVector2Array = capture.get_buffer(capture.get_frames_available())
	var peak: float = 0.0
	for sample: Vector2 in samples:
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	_check(samples.size() > 1000 and peak > 0.001 and peak < 1.0,
		"연속 타격의 실제 믹서 출력은 무음·클리핑이 없음")
	_check(not sound.playing, "연속 타격음은 반복 없이 종료")
	AudioServer.remove_bus_effect(0, effect_index)


func _has_feedback(unit: CombatUnit, text: String) -> bool:
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.text == text and child.get_meta("feedback_unit", 0) == unit.get_instance_id():
			return true
	return false


func _test_roll_popups() -> void:
	print("TST _test_roll_popups %d %s" % [Time.get_ticks_msec(), _digest()])
	var warrior: CombatUnit = units[0]
	var target: CombatUnit = units[2]
	turns.select_unit(warrior)
	warrior.cell = Vector2i(4, 4)
	target.cell = Vector2i(5, 4)
	target.hit_points = target.get_max_hit_points()
	target.is_stunned = false
	warrior.bonus_action_left = 1
	actions.dice = ScriptedDice.new([5], [10])
	var emitted: Array[String] = []
	var capture: Callable = func(_unit: CombatUnit, text: String) -> void: emitted.append(text)
	actions.feedback.connect(capture)
	actions.shove(warrior, target)
	_check(target.cell != Vector2i(5, 4) and emitted.is_empty(), "밀치기에 성공하면 밀려난 자리로 알 수 있어 팝업이 없음: %s" % str(emitted))
	warrior.bonus_action_left = 1
	target.cell = Vector2i(5, 4)
	target.is_stunned = true
	actions.shove(warrior, target)
	_check(emitted.is_empty() and "밀치기: 성공" in "\n".join(hud.log_lines()),
		"기절 대상의 자동 밀치기도 팝업 없이 로그에만 남음: %s" % str(emitted))
	# 버틴 대상은 제자리라 결과가 안 보이므로 `버팀`을 띄운다. 전사의 DC 11은 d10으로 못 넘어 궁수가 민다.
	var archer: CombatUnit = units[1]
	var archer_cell: Vector2i = archer.cell
	turns.select_unit(archer)
	archer.cell = Vector2i(5, 5)
	archer.bonus_action_left = 1
	target.cell = Vector2i(5, 4)
	target.is_stunned = false
	# 뒤의 두 값은 아래 회복 물약이 쓴다.
	actions.dice = ScriptedDice.new([10, 2, 3], [target.get_ability_sides(CombatUnit.Ability.STRENGTH), 4, 4])
	_check(actions.shove(archer, target) and target.cell == Vector2i(5, 4) and emitted == ["버팀"],
		"버틴 대상 위에는 `버팀`만 표시: %s" % str(emitted))
	archer.cell = archer_cell
	turns.select_unit(warrior)
	var potions: Array[String] = warrior.potions.duplicate()
	var hit_points: int = warrior.hit_points
	warrior.bonus_action_left = 1
	warrior.potions.assign(["healing_potion"])
	warrior.hit_points = 1
	_check(actions.use_self(warrior, "potion"), "물약 실행")
	var healed: String = str(warrior.hit_points - 1)
	var heal_popup: CombatPopup = null
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.text == healed and child.get_meta("feedback_unit", 0) == warrior.get_instance_id():
			heal_popup = child
	_check(heal_popup != null and heal_popup.kind == "heal"
		and heal_popup.get_meta("feedback_icon", "") == "heal" and heal_popup.has_node("Art/Icon"),
		"회복 팝업은 하트 아이콘과 + 없는 수치를 초록색으로 표시")
	warrior.potions.assign(potions)
	warrior.hit_points = hit_points
	# 아군 전사의 방어막은 피해를 HP보다 먼저 받고 흡수량을 로그에 남긴다.
	target = warrior
	target.cell = Vector2i(4, 4)
	units[3].cell = Vector2i(1, 4)
	units[2].cell = Vector2i(9, 9)
	while turns.current_unit != units[3]:
		turns.end_turn()
	target.is_stunned = false
	target.hit_points = target.get_max_hit_points()
	target.reaction_left = 1
	target.shield_points = 20
	target.shield_turns = CombatActionRules.SHIELD_TURNS
	# 풋내기 궁수 공격 7은 전사 AC 5에 명중하고, 피해는 모두 방어막이 받는다.
	actions.dice = ScriptedDice.new([7, 2], ScriptedDice.attack_sides(units[3]) + ScriptedDice.damage_sides(units[3]))
	await actions.attack(units[3], target)
	var absorbed: int = actions.last_damage
	_check(absorbed > 0 and target.hit_points == target.get_max_hit_points() and target.shield_points == 20 - absorbed
		and "아군 전사 방어막: %d 흡수 · 남은 방어막 %d" % [absorbed, 20 - absorbed] in "\n".join(hud.log_lines()),
		"방어막은 HP보다 먼저 피해를 받고 흡수량을 로그에 표시")
	_check(str(absorbed) in emitted, "방어막이 받은 피해도 피해 팝업 표시: %s" % str(emitted))
	target.clear_unit_effects()
	var popup_rects: Array[Rect2] = []
	await process_frame
	for child: CombatPopup in (battle.get("presentation") as CombatPresentation).feedback_popups():
		if child.get_meta("feedback_unit", 0) == target.get_instance_id():
			for rect: Rect2 in popup_rects:
				_check(not rect.intersects(child.get_rect()), "같은 유닛의 숫자 팝업은 겹치지 않음")
			popup_rects.append(child.get_rect())
	actions.feedback.disconnect(capture)


func _has_two_dice_log(mode: String) -> bool:
	var marker: String = " · 솜씨 d20 "
	var probe: RichTextLabel = RichTextLabel.new()
	probe.bbcode_enabled = true
	probe.text = "\n".join(hud.log_lines())
	var plain: String = _plain_rich_text(probe)
	probe.free()
	for line: String in plain.split("\n"):
		if " · %s: " % mode not in line or marker not in line:
			continue
		var values: PackedStringArray = line.get_slice(marker, 1).get_slice(" 중 ", 0).split(", ")
		return values.size() == 2 and values[0].is_valid_int() and values[1].is_valid_int()
	return false


## 공격자의 절대실패면 1이라 AC와 가산에 관계없이 빗나간다.
func _dice_for_miss(attacker: CombatUnit) -> CombatDice:
	return ScriptedDice.new([1], ScriptedDice.attack_sides(attacker))


func _test_layout() -> void:
	print("TST _test_layout %d %s" % [Time.get_ticks_msec(), _digest()])
	# 측정한 가장 긴 로그 줄로 접힘·펼침 모두에서 겹치지 않아야 한다.
	hud.set_log_expanded(false)
	hud.set_stats_expanded(false)
	for index: int in range(3):
		hud.add_log("아군 궁수 공격(불리): 솜씨 d20 [16, 1] +0 = 1 / AC 5 · 빗나감(절대실패)")
	# 해상도 ADR(docs/adr/0002-resolution.md)의 검증 창, 넓은 비율 창, 비정수 배율 창.
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900),
		Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]:
			var actor: CombatUnit = units[0] if kind == CombatUnit.Kind.WARRIOR else units[1]
			actor.hit_points = actor.get_max_hit_points()
			hud.refresh_actions(actions, "attack", actor)
			if turns.current_unit.is_ally:
				turns.select_unit(actor)
			await process_frame
			await process_frame
			var area: Rect2 = hud.get_global_rect()
			for control: Control in [hud.top_left_badge, hud.order_bar, hud.action_bar, hud.message_label,
				hud.end_button, hud.preview_label]:
				_check(area.encloses(control.get_global_rect()), "%s: 화면 안 %s" % [size, control.name])
			var top_left: Rect2 = hud.top_left_badge.get_global_rect()
			var order_scroll: Rect2 = (hud.get_node("OrderScroll") as Control).get_global_rect()
			var details: Rect2 = (hud.get_node("UnitDetails") as Control).get_global_rect()
			_check(not top_left.intersects(order_scroll) and not order_scroll.intersects(details)
				and not top_left.intersects(details),
				"%s: 상단 좌측 런 트랙·중앙 턴 순서·우측 유닛 카드가 서로 겹치지 않음" % size)
			_check(order_scroll.position.x > top_left.end.x and order_scroll.end.x < details.position.x,
				"%s: 턴 순서 띠는 상단 중앙에 배치됨 %s / %s / %s" % [size, top_left, order_scroll, details])
			# 숨은 예측은 배치되지 않아 옛 자리에 남는다.
			_check(not hud.preview_label.visible or not (hud.get_node("UnitDetails/UnitPanel") as Control).get_global_rect().intersects(
				hud.preview_label.get_global_rect()), "유닛 정보와 공격 예측은 겹치지 않음")
			var skills: Rect2 = (hud.get_node("Skills") as Control).get_global_rect()
			var end_turn: Rect2 = hud.end_button.get_global_rect()
			var combat_log: Rect2 = (hud.get_node("CombatLog") as Control).get_global_rect()
			_check(not skills.intersects(end_turn) and not skills.intersects(details)
				and end_turn.position.x - skills.end.x >= float(CombatTurnHud.DOCK_SAFETY_GAP),
				"%s: 스킬 독과 턴 종료는 12px 이상 떨어지고 유닛 정보와 겹치지 않음 (gap=%.1f)" % [
					size, end_turn.position.x - skills.end.x])
			_check(not combat_log.intersects(skills) and not combat_log.intersects(details)
				and not combat_log.intersects(end_turn) and not end_turn.intersects(details),
				"%s: 전투 로그·턴 종료·스킬 독·유닛 정보는 서로 겹치지 않음" % size)
			# #618: 맵 중앙 영역 C(#555)는 F(화면 가운데에서 위로 20)를 가운데로 한 128×64다. 어떤 HUD도 C와 겹치지 않는다.
			var center_area: Rect2 = Rect2(area.get_center() - Vector2(0, 20) - Vector2(64, 32), Vector2(128, 64))
			if size == Vector2i(1280, 720):
				_check(center_area == Rect2(256, 128, 128, 64), "640×360의 맵 중앙 영역 C는 (256, 128, 128, 64): %s" % center_area)
			_check(hud.stand_button.get_global_rect().size.y > 0 and hud.stand_button.get_global_rect().end.x > area.size.x * 0.5,
				"%s: 숨긴 일어나기 버튼도 오른쪽 아래 자리를 가짐 %s" % [size, hud.stand_button.get_global_rect()])
			var center_hud: Array[Rect2] = [top_left, order_scroll, details, combat_log, skills, end_turn,
				hud.preview_label.get_global_rect(), hud.stand_button.get_global_rect()]
			for rect: Rect2 in center_hud:
				_check(not rect.intersects(center_area), "%s %s: HUD가 맵 중앙 영역 C와 겹치지 않음 %s / %s" % [size, kind, rect, center_area])
			# 아래 HUD는 화면 아래 절반 안에 두어 지도 가운데를 가리지 않는다.
			for bottom: Rect2 in [skills, combat_log, end_turn]:
				_check(bottom.position.y >= area.size.y * 0.5, "%s %s: 아래 HUD 높이 제한 %s" % [size, kind, bottom])
			# 1줄 스킬 독: 행동·보조 행동·반응 그룹이 모두 같은 가로 줄(같은 y)에 왼쪽부터 배치된다.
			var groups: Array = (hud.get("_containers") as Array).filter(func(box: Control) -> bool: return box.visible)
			_check(groups.size() == 3, "%s: 보이는 자원 그룹 수 3개" % kind)
			for index: int in range(1, groups.size()):
				var prev_box: Rect2 = (groups[index - 1] as Control).get_global_rect()
				var curr_box: Rect2 = (groups[index] as Control).get_global_rect()
				_check(is_equal_approx(curr_box.position.y, prev_box.position.y)
					and curr_box.position.x >= prev_box.end.x + float(CombatTurnHud.GROUP_GAP) - 0.5,
					"%s %s: 그룹 %d는 앞 그룹 오른쪽(%dpx 간격), 같은 가로 줄" % [size, kind, index, CombatTurnHud.GROUP_GAP])
			var badges: Dictionary = hud.get("_badges")
			var costs: Dictionary = hud.get("_costs")
			for action: String in badges:
				var badge: Label = badges[action] as Label
				var cost_box: Control = costs[action] as Control
				if badge.is_visible_in_tree() and cost_box.is_visible_in_tree():
					_check(badge.size.y <= 15 and not badge.get_global_rect().intersects(cost_box.get_global_rect()),
						"크기 변경 후 배지와 복합 비용 기호 분리: " + action)
	# 펼친 유닛 카드와 펼친 전투 로그도 겹치지 않는다.
	root.size = Vector2i(1280, 720)
	await process_frame
	_reset_units()
	hud.set_stats_expanded(true)
	hud.set_log_expanded(true)
	units[2].aegisal_left = 12
	units[2].is_stunned = true
	units[2].overloaded = true
	actions.apply_status(units[1], units[2], "burn")
	actions.apply_status(units[0], units[2], "poison")
	_check(battle.call("preview_enemy", units[2]), "긴 유닛 정보 fixture: 아군 턴의 적 미리보기")
	hud.preview_label.text = "명중률 37.5% · 유리\n고지대, 기절한 대상, 애기살, 옆에 적"
	await process_frame
	await process_frame
	_check(hud.unit_label.text == units[2].get_display_name() and "기절" in hud.status_text()
		and "화상1" in hud.status_text() and "독1" in hud.status_text()
		and "과부하" in hud.status_text() and "애기살 12발" in hud.status_text(),
		"긴 유닛 정보 fixture: 대상의 상태 줄 표시: " + hud.status_text())
	_check(not (hud.get_node("UnitDetails") as Control).get_global_rect().intersects(
		(hud.get_node("CombatLog") as Control).get_global_rect()),
		"펼친 유닛 정보와 펼친 전투 로그는 겹치지 않음: %s / %s" % [
			(hud.get_node("UnitDetails") as Control).get_global_rect(), (hud.get_node("CombatLog") as Control).get_global_rect()])
	hud.set_stats_expanded(false)
	hud.set_log_expanded(false)
	units[2].status_effects.clear()
	units[2].overloaded = false
	_reset_units()
	await _test_skill_panel_fixed()


# 640×360 하단 1줄 스킬 독 픽셀 예산 계산(#910).
func _test_dock_budget() -> void:
	print("TST _test_dock_budget %d %s" % [Time.get_ticks_msec(), _digest()])
	_check(CombatTurnHud.dock_body_width([1, 5, 8, 1]) == 468, "최악 15칸(1+5+8+1) 독 본체 폭은 정확히 468px")
	_check(CombatTurnHud.dock_body_width([1, 6, 8, 1]) == 498, "상한 16칸(1+6+8+1) 독 본체 폭은 정확히 498px")
	for who: CombatUnit in [units[0], units[1]]:
		var total_slots: int = 0
		for passive: String in CombatActionRules.PASSIVES:
			if CombatActionRules.belongs_to(who, passive):
				total_slots += 1
		for group: Array in CombatActionRules.GROUPS:
			for action: String in group:
				if CombatActionRules.belongs_to(who, action):
					total_slots += 1
		_check(total_slots <= CombatTurnHud.DOCK_MAX_SLOTS, "%s 전체 슬롯 %d개 <= 상한 %d개" % [
			who.get_display_name(), total_slots, CombatTurnHud.DOCK_MAX_SLOTS])


# 하단 1줄 스킬 독은 최악 구성(궁수 물약+기름병+유유자적)에서도 28×28 고정, 전체 높이 49px, 턴 종료와 12px 이상 떨어진다(#910).
func _test_skill_panel_fixed() -> void:
	print("TST _test_skill_panel_fixed %d %s" % [Time.get_ticks_msec(), _digest()])
	_test_dock_budget()
	_reset_units()
	var skills: Control = hud.get_node("Skills") as Control
	var dock_body: Control = hud.get("_dock_body") as Control
	var archer: CombatUnit = units[1]
	var warrior: CombatUnit = units[0]
	archer.potions.assign(["healing_potion", "oil_bottle"])
	archer.armor = actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		await process_frame
		await process_frame
		for who: CombatUnit in [warrior, archer]:
			turns.select_unit(who)
			battle.call("_update_turn_ui")
			await process_frame
			await process_frame
			var dock_rect: Rect2 = skills.get_global_rect()
			var body_rect: Rect2 = dock_body.get_global_rect()
			var end_rect: Rect2 = hud.end_button.get_global_rect()
			_check(is_equal_approx(body_rect.size.y, float(CombatTurnHud.DOCK_BODY_HEIGHT))
				and is_equal_approx(dock_rect.size.y, float(CombatTurnHud.DOCK_TOTAL_HEIGHT)),
				"%s %s: 독 본체 높이 32px·전체 높이 49px (%s / %s)" % [size, who.get_display_name(), body_rect, dock_rect])
			_check(skills.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.action_bar.mouse_filter == Control.MOUSE_FILTER_IGNORE
				and dock_body.mouse_filter == Control.MOUSE_FILTER_STOP, "이름표 사이의 빈 자리는 전장 클릭을 막지 않고 독 본체는 막음")
			_check_dock_tabs("%s %s" % [size, who.get_display_name()], dock_rect)
			_check(end_rect.position.x - dock_rect.end.x >= float(CombatTurnHud.DOCK_SAFETY_GAP),
				"%s %s: 독 오른쪽 끝과 턴 종료 간격 12px 이상 (%.1f)" % [size, who.get_display_name(), end_rect.position.x - dock_rect.end.x])
			_check(hud.get_global_rect().encloses(dock_rect)
				and not dock_rect.intersects((hud.get_node("CombatLog") as Control).get_global_rect())
				and not dock_rect.intersects(end_rect),
				"%s %s: 1줄 스킬 독은 화면 안이며 로그·턴 종료와 겹치지 않음" % [size, who.get_display_name()])
		# 궁수 최악 구성: 모든 보이는 버튼이 같은 y, 고정 28×28, 아이콘 24 유지.
		turns.select_unit(archer)
		battle.call("_update_turn_ui")
		await process_frame
		await process_frame
		var action_slots: Array[Button] = hud.get("_action_slots")
		var fits: bool = action_slots.size() >= 13
		for button: Button in action_slots:
			fits = (fits and is_equal_approx(button.global_position.y, action_slots[0].global_position.y)
				and button.size == Vector2(CombatTurnHud.SLOT_SIZE, CombatTurnHud.SLOT_SIZE)
				and button.get_theme_constant("icon_max_width") == CombatActionRules.ICON_SIZE)
		_check(fits, "%s: 최악 궁수 스킬 독은 단일 가로 줄, 28×28 고정, 아이콘 24 유지 (count=%d)" % [size, action_slots.size()])
	archer.potions.clear()
	archer.armor = {}
	root.size = Vector2i(1280, 720)
	await process_frame
	_reset_units()
	turns.select_unit(warrior)
	battle.call("_update_turn_ui")
	await process_frame


## #910: 상단 중앙 턴 순서 초상은 아군/적 글자를 빼고 팀색 테두리와 적 오른쪽 위의 작은 칼로 구분한다.
func _test_portrait_card_names() -> void:
	print("TST _test_portrait_card_names %d %s" % [Time.get_ticks_msec(), _digest()])
	var original_kind: CombatUnit.Kind = units[2].kind
	var enemy_kinds: Array[CombatUnit.Kind] = [
		CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.SPIDERLING,
		CombatUnit.Kind.MOTHER_SPIDER, CombatUnit.Kind.FOG_SPIDER,
		CombatUnit.Kind.SCRAP_ROBOT_1000, CombatUnit.Kind.SCRAP_ROBOT_2000, CombatUnit.Kind.SCRAP_ROBOT_3000
	]
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		for enemy_kind: CombatUnit.Kind in enemy_kinds:
			units[2].kind = enemy_kind
			hud.begin_stage(1, 1)
			ScriptedDice.arrange_turns(turns, units, [units[0], units[1], units[2], units[3]])
			battle.call("_update_turn_ui")
			await process_frame
			await process_frame
			var scroll_rect: Rect2 = (hud.get_node("OrderScroll") as Control).get_global_rect()
			var portraits: Dictionary = hud.get("_portraits")
			for index: int in range(2):
				var ally_button: Button = portraits[units[index]] as Button
				var ally_notch: UiType.Glyph = ally_button.get_node("EnemyNotch") as UiType.Glyph
				_check(ally_button.text.is_empty() and ally_button.accessibility_name == units[index].get_display_name()
					and not ally_notch.visible and scroll_rect.encloses(ally_button.get_global_rect()),
					"%s: 아군 초상은 글자 없이 아이콘·접근성 이름·노치 숨김: %s" % [size, units[index].get_display_name()])
			var enemy_button: Button = portraits[units[2]] as Button
			var enemy_notch: UiType.Glyph = enemy_button.get_node("EnemyNotch") as UiType.Glyph
			_check(enemy_button.text.is_empty() and enemy_button.accessibility_name == units[2].get_display_name()
				and enemy_notch.visible and enemy_notch.rows == UiType.GLYPHS["sword"]
				and scroll_rect.encloses(enemy_button.get_global_rect()),
				"%s: 적 초상 '%s'는 오른쪽 위의 작은 칼과 바 안 배치" % [size, units[2].get_display_name()])
			# #960: 칼은 앞 카드 쪽 바깥이 아니라 적 카드 안쪽 오른쪽 위에 있다.
			var card: Rect2 = enemy_button.get_global_rect()
			var notch: Rect2 = enemy_notch.get_global_rect()
			_check(card.encloses(notch) and notch.get_center().x > card.get_center().x
				and notch.get_center().y < card.get_center().y,
				"%s: 적 칼 %s가 카드 %s 안쪽 오른쪽 위" % [size, notch, card])
	units[2].kind = original_kind
	root.size = Vector2i(1280, 720)
	hud.begin_stage(1, 1)
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame


func _test_high_ground_guidance() -> void:
	print("TST _test_high_ground_guidance %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	turns.select_unit(units[1])
	units[1].cell = Vector2i(4, 4)
	units[2].cell = Vector2i(7, 4)
	units[2].is_stunned = true
	units[3].cell = Vector2i(4, 5)
	actions.grid.heights = {units[1].cell: 2, units[3].cell: 1}
	battle.call("preview_enemy", units[2])
	_check(" · 유리\n" in hud.preview_label.text and "기절한 대상" in hud.preview_label.text
		and "고지대" in hud.preview_label.text and "옆에 적" in hud.preview_label.text,
		"고지대·기절 유리 둘이 주변 적 불리 하나보다 많아 실제 HUD에서 유리와 세 원인을 표시")
	units[3].is_stunned = true
	battle.call("preview_enemy", units[2])
	_check(" · 유리\n" in hud.preview_label.text and "상쇄" not in hud.preview_label.text,
		"고지대·기절 두 유리만 있을 때는 상쇄로 잘못 표시하지 않음")
	actions.grid.heights.clear()


## 환경요소 6장: 물 위 공격자의 명중률 미리보기에 불리와 `물 위: 불리`를 보이고, 고지대와 겹치면 상쇄로 보인다.
func _test_water_guidance() -> void:
	print("TST _test_water_guidance %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	turns.select_unit(units[1])
	units[1].cell = Vector2i(4, 4)
	units[2].cell = Vector2i(7, 4)
	units[3].cell = Vector2i(9, 9)
	var saved_water: Array[Vector2i] = actions.grid.water_cells.duplicate()
	actions.grid.water_cells.assign([units[1].cell])
	battle.call("preview_enemy", units[2])
	_check(" · 불리\n" in hud.preview_label.text and "물 위: 불리" in hud.preview_label.text,
		"물 위 궁수의 명중률 미리보기에 불리와 요인 표시: " + hud.preview_label.text)
	actions.grid.heights = {units[1].cell: 2}
	battle.call("preview_enemy", units[2])
	_check("유리/불리 상쇄" in hud.preview_label.text and "고지대" in hud.preview_label.text
		and "물 위: 불리" in hud.preview_label.text, "고지대와 물 위가 겹치면 상쇄와 두 요인: " + hud.preview_label.text)
	actions.grid.heights.clear()
	actions.grid.water_cells.assign(saved_water)


func _test_guidance() -> void:
	print("TST _test_guidance %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(1, 1)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(3, 1)
	units[3].cell = Vector2i(9, 9)
	units[2].reaction_left = 0
	units[0].movement_left = 2
	battle.call("_update_turn_ui")
	var buttons: Dictionary = hud.get("_actions")
	_check(not hud.has_node("ActionHelp") and not hud.has_node("InputHint"),
		"좌측 고정 설명과 우측 조작 안내 제거")
	_check("상자: 부술 수 있음" in hud.action_tooltip_text("attack")
		and "지금 사용 불가" in hud.action_tooltip_text("attack"),
		"공격 버튼 호버에 효과와 사용 불가 이유 유지")
	_check("아군: 판정 없이 밀려남" in hud.action_tooltip_text("shove"),
		"밀치기 호버에 아군 무판정 안내")
	units[0].potions.assign(["healing_potion"])
	battle.call("_update_turn_ui")
	await _hover((buttons["potion"] as Button))
	_check(hud.action_tooltip_text("potion") ==
		"회복 물약\n회복량: 최대 HP를 넘지 않음\n지금 사용 불가: HP가 이미 최대\n사거리: 자신\n회복: 2d4+2",
		"비활성 물약은 이름·효과·사거리·회복·이유를 표시")
	_test_hover_order_and_colors()
	var potion_tip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	_check(_shows_card(potion_tip, "potion") and "지금 사용 불가: HP가 이미 최대" in potion_tip.shown_text(),
		"실제 호버 설명은 이름·소개와 사용 불가 이유를 보인다: " + potion_tip.shown_text())
	units[0].potions.assign([])
	for action: String in buttons:
		var icon_button: Button = buttons[action] as Button
		var ally_action: bool = CombatActionRules.belongs_to(units[0], action) or CombatActionRules.belongs_to(units[1], action)
		_check(icon_button.text.is_empty() and (icon_button.icon != null or not ally_action)
			and icon_button.icon == CombatActionRules.icon_of(action, units[0])
			and icon_button.accessibility_name == CombatActionRules.NAMES[action],
			"스킬 버튼은 이름 대신 아이콘 표시: " + action)
	_check("사거리: 주변 1칸\n명중: 힘 d20\n피해: 힘 d20" in hud.action_tooltip_text("attack"),
		"전사 공격 호버에 사거리·힘 d20 피해·명중굴림 표시")
	units[0].weapon = {"stats": {"attack_bonus": 1, "damage_bonus": 2}}
	battle.call("_update_turn_ui")
	_check("명중: 힘 d20 +1\n피해: 힘 d20+2" in hud.action_tooltip_text("attack")
		and "명중: 힘 d20 +1\n피해: 힘 d20+2" in hud.action_tooltip_text("opportunity"),
		"현재 장비의 피해·공격 가산을 호버에 반영")
	units[0].weapon = {}
	battle.call("_update_turn_ui")
	for title: Label in hud.get("_titles"):
		_check(title.tooltip_text.is_empty(), "자원 제목에 호버 설명 없음: " + title.text)
	var header: Control = hud.get("_dock_header") as Control
	var tabs: Array[Rect2] = []
	tabs.assign((header.call("tab_rects") as Dictionary).values())
	_check(header.mouse_filter == Control.MOUSE_FILTER_STOP and tabs.size() >= 3
		and tabs.all(func(tab: Rect2) -> bool: return header.call("_has_point", tab.get_center())),
		"스킬 독 위 이름표를 눌러도 가려진 전장 칸이 눌리지 않음")
	var gap: Vector2 = Vector2((tabs[0].end.x + tabs[1].position.x) * 0.5, tabs[0].get_center().y)
	_check(tabs[1].position.x - tabs[0].end.x > 4.0 and not header.call("_has_point", gap),
		"이름표 사이의 빈 자리는 포인터 입력을 전장에 넘김: %s" % [tabs])
	units[0].action_capacity = 3
	units[0].bonus_action_capacity = 2
	units[0].reaction_capacity = 2
	units[0].action_left = 3
	units[0].bonus_action_left = 2
	units[0].reaction_left = 2
	battle.call("_update_turn_ui")
	var titles: Array = hud.get("_titles")
	_check(titles[0].text == "행동 ●●●" and titles[1].text == "보조 행동 ▲▲"
		and titles[2].text == "반응 ◆◆", "여러 자원은 개수만큼 마크 표시")
	for resource: CombatUnit.TurnResource in CombatUnit.TurnResource.values():
		units[0].spend_resource(resource)
	battle.call("_update_turn_ui")
	_check(titles[0].text == "행동 ●●○" and titles[1].text == "보조 행동 ▲△"
		and titles[2].text == "반응 ◆◇", "일부 자원을 써도 전체 마크 수 유지")
	units[0].action_left = 0
	units[0].bonus_action_left = 0
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	_check(titles[0].text == "행동 ○○○" and titles[1].text == "보조 행동 △△"
		and titles[2].text == "반응 ◇◇", "전부 소비하면 가진 개수만큼 빈 마크 유지")
	units[0].refill_turn_resources()
	battle.call("_update_turn_ui")
	_check(titles[0].text == "행동 ●●●" and titles[0].tooltip_text.is_empty(),
		"자원 회복은 같은 개수의 마크를 다시 채움")
	units[0].action_capacity = 1
	units[0].bonus_action_capacity = 1
	units[0].reaction_capacity = 1
	units[0].refill_turn_resources()
	units[0].movement_left = 2
	battle.call("_update_turn_ui")
	var portraits: Dictionary = hud.get("_portraits")
	for unit: CombatUnit in portraits:
		var portrait: Button = portraits[unit] as Button
		_check(portrait.text.is_empty() and portrait.accessibility_name == unit.get_display_name()
			and portrait.tooltip_text.split("\n")[0] == unit.get_display_name() and "순서 굴림" not in portrait.tooltip_text,
			"초상 글자 제거, 호버는 이름으로 시작하고 순서 굴림 계산식은 없음")
	await battle.call("_select_move_cell", Vector2i(2, 1))
	var cells: Array[Vector2i] = battle.get("movement_cells")
	_check(cells.has(Vector2i(2, 1)) and not cells.has(units[2].cell)
		and not cells.has(Vector2i(5, 1)) and not cells.has(units[0].cell),
		"이동 가능 범위는 남은 이동·점유 칸·현재 칸을 반영")
	_check(hud.preview_label.text.is_empty() and not hud.preview_label.visible
		and "%d/%d" % [units[0].movement_left, units[0].get_movement()] in hud.vitals_label.text and units[2].is_previewed,
		"이동 설명·남은 이동은 제거하고 도착 시 공격 대상 테두리 유지")
	_check(units[0].cell == Vector2i(1, 1) and units[0].movement_left == 2 and units[0].action_left == 1
		and not actions.can_target(units[0], units[2], "attack")
		and actions.can_target(units[0], units[2], "attack", Vector2i(2, 1)),
		"미리보기는 유닛·자원을 바꾸지 않고 이동 위치에서 같은 공격 판정을 사용")
	units[0].action_left = 0
	battle.call("_update_turn_ui")
	_check(hud.preview_label.text.is_empty() and not units[2].is_previewed
		and not (battle.get("movement_cells") as Array).is_empty(),
		"행동을 써도 이동 범위는 유지, 도착 시 공격 대상은 제거")
	units[0].action_left = 1
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var move_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(2, 1))
	await _click(move_point)
	await _click(move_point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == Vector2i(2, 1) and units[0].cell == Vector2i(1, 1),
		"실제 첫 우클릭은 이동 모드와 경로 확인만 실행")
	await _click(move_point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == Vector2i(2, 1) and units[0].movement_left == 1
		and units[0].action_left == 1 and not (buttons["attack"] as Button).disabled
		and (battle.get("selection") as CombatSelection).selected_action == "attack",
		"실제 이동 후 행동과 공격 버튼 유지")
	_check(not (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty(),
		"이동 후 남은 이동력이 있으면 기본 상태에서 파랑 이동 칸만 유지(#976)")
	var point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	await _click(point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[2] and units[0].action_left == 1,
		"이동 후 적 클릭으로 공격 미리보기")
	actions.dice = _dice_for_miss(units[0])
	await _click(point)
	_check(units[0].action_left == 0 and units[0].movement_left == 1 and units[2].hit_points == 12,
		"같은 적 재클릭은 공격만 소비하고 남은 이동 유지")
	battle.call("_update_turn_ui")
	(buttons["holy_veil"] as Button).pressed.emit()
	var details: String = hud.action_tooltip_text("holy_veil")
	_check("성스러운 장막" in details and "방어막: 건강 d12" in details
		and units[0].bonus_action_left == 1 and units[0].shield_points == 0,
		"자기 대상 스킬 첫 클릭은 실행하지 않고 이름·효과 유지")
	for unit: CombatUnit in [units[0], units[1]]:
		turns.select_unit(unit)
		battle.call("_update_turn_ui")
		for action: String in CombatActionRules.NAMES:
			var button: Button = buttons[action] as Button
			if not button.visible:
				continue
			var hp: int = unit.hit_points
			var uses: Array[int] = [unit.action_left, unit.bonus_action_left, unit.shield_points]
			await _hover(button)
			_check(_shows_card(hud.get("_tooltip") as HoverTooltip, action),
				"활성·비활성 버튼의 실제 호버 설명: " + action)
			var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
			_check(hud.get_global_rect().encloses(tooltip.get_global_rect())
				and not tooltip.get_global_rect().intersects((hud.get_node("Skills") as Control).get_global_rect())
				and not tooltip.get_global_rect().intersects((hud.get_node("CombatLog") as Control).get_global_rect())
				and tooltip.z_index > (hud.get_node("Skills") as Control).z_index,
				"호버 전체 설명은 화면 안에서 스킬 패널·전투 로그를 가리지 않음: " + action)
			_check(_in_left_column(tooltip.get_global_rect(), hud.get_global_rect().size),
				"마우스 호버 설명도 왼쪽 열(최대 폭 248)이고 중앙 영역과 겹치지 않음: %s %s" % [action, tooltip.get_global_rect()])
			_check(hud.action_tooltip_text(action).begins_with(CombatActionRules.NAMES[action] + "\n"),
				"호버에 동작 이름 유지: " + action)
			var removed_hints: Array[String] = ["비용", "막당 ", "횟수 제한", "\n보유 물약", "오른쪽 기호",
				"위 숫자", "좌클릭", "같은 버튼", "버튼으로 실행", "확인 창", "묻습니다"]
			# 복합 비용 스킬만 함께 소비하는 자원을 호버에 보인다.
			if action in CombatActionRules.EXTRA_COSTS:
				removed_hints.erase("비용")
				_check("\n" + CombatActionRules.cost_text(action) in hud.action_tooltip_text(action),
					"복합 비용 스킬 호버에 비용 표시: " + action)
			if action in CombatActionRules.USES_PER_COMBAT:
				_check("\n전투마다 %d회 · %d회 남음" % [CombatActionRules.USES_PER_COMBAT[action], CombatActionRules.uses_left(unit, action)] in hud.action_tooltip_text(action),
					"전투마다 횟수 스킬 호버에 남은 횟수 표시: " + action)
			if action == "firework_arrow":
				removed_hints.erase("막당 ")
				_check("\n막당 1회 · %d회 남음" % CombatActionRules.uses_left(unit, action) in hud.action_tooltip_text(action),
					"막당 횟수 스킬 호버에 남은 횟수 표시: " + action)
			for removed: String in removed_hints:
				_check(removed not in hud.action_tooltip_text(action), "호버에서 안내 제거: %s / %s" % [action, removed])
			_check(unit.hit_points == hp and [unit.action_left, unit.bonus_action_left, unit.shield_points] == uses,
				"호버는 동작 실행·자원 소비 없음: " + action)
	_check("사거리: 주변 1칸\n명중: 힘 d6\n피해: 힘 d6" in hud.action_tooltip_text("bow_bash")
		and "사거리: 1~4칸\n명중: 솜씨 d20\n피해: 솜씨 d20" in hud.action_tooltip_text("attack")
		and "내성: 대상의 힘 DC 4, 성공하면 버팀" in hud.action_tooltip_text("shove"),
		"궁수 활 후려치기 호버에 힘 d6과 밀침, 기본 공격 사거리 1~4, 밀치기 호버에 대상의 힘 내성과 DC 표시")
	await _test_focus_tooltips(buttons)
	await _test_tooltip_column(buttons)
	# 비활성 버튼은 비용 소진·횟수 소진·효과 없음의 이유를 호버에 유지한다.
	turns.select_unit(units[0])
	units[0].action_left = 0
	units[0].cross_slash_left = 0
	units[0].potions.assign(["healing_potion"])
	battle.call("_update_turn_ui")
	_check("행동을 이미 씀" in hud.action_tooltip_text("attack")
		and "이번 전투의 횟수를 모두 씀" in hud.action_tooltip_text("cross_slash")
		and "HP가 이미 최대" in hud.action_tooltip_text("potion"),
		"사용 불가 이유는 비활성 버튼 호버에 유지")
	units[0].cross_slash_left = 1
	units[0].potions.assign([])
	units[0].reaction_left = 0
	battle.call("_update_turn_ui")
	_check("반응을 이미 씀" in hud.action_tooltip_text("opportunity"),
		"반응을 이미 썼으면 이유 표시")
	units[0].reaction_left = 1
	turns.select_unit(units[1])
	turns.end_turn()
	turns.end_turn()
	battle.call("_update_turn_ui")
	_check(not turns.current_unit.is_ally and (buttons["opportunity"] as Button).is_visible_in_tree()
		and "지금 사용 불가" not in hud.action_tooltip_text("opportunity"),
		"적 턴에도 남은 반응에 아군 자기 턴 제한을 안내하지 않음")
	actions.busy = true
	battle.call("_update_turn_ui")
	_check("지금 사용 불가" not in hud.action_tooltip_text("opportunity"),
		"적 행동 중의 입력 잠금은 반응 사용을 막지 않음")
	units[0].is_stunned = true
	battle.call("_update_turn_ui")
	_check("기절 상태" in hud.action_tooltip_text("opportunity"),
		"기절한 전사는 반응을 사용할 수 없는 이유 표시")
	units[0].is_stunned = false
	units[0].hit_points = 0
	battle.call("_update_turn_ui")
	_check("전투 불능" in hud.action_tooltip_text("opportunity"),
		"전투 불능 전사의 반응에는 사용 불가 이유 표시")
	units[0].hit_points = units[0].get_max_hit_points()
	actions.busy = false
	await _hover(hud.end_button)


# 키보드·컨트롤러 포커스로도 같은 설명이 화면과 HUD 안, 스킬 패널 위에 뜬다.
func _test_focus_tooltips(buttons: Dictionary) -> void:
	print("TST _test_focus_tooltips %d %s" % [Time.get_ticks_msec(), _digest()])
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var timer: Timer = hud.get("_tooltip").get("_timer") as Timer
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	units[0].potions.assign(["healing_potion"])
	battle.call("_update_turn_ui")
	var hovered: Button = buttons["potion"] as Button
	await _hover(hovered)
	hovered.grab_focus()
	_check(tooltip.visible and timer.is_stopped(), "호버 중 같은 버튼이 포커스를 받아도 설명을 다시 기다리지 않음")
	hovered.release_focus()
	await _click(hovered.get_global_rect().get_center())
	_check(hovered.has_focus() and not hovered.has_focus(true),
		"클릭 포커스는 숨긴 포커스라 흰 테두리가 선택 금색 테두리를 덮지 않음")
	hovered.release_focus()
	units[0].potions.clear()
	battle.call("_update_turn_ui")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(2560, 1600),
			Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, hud.get_viewport_rect().size)
		for unit: CombatUnit in [units[0], units[1]]:
			turns.select_unit(unit)
			battle.call("_update_turn_ui")
			for action: String in CombatActionRules.NAMES:
				var button: Button = buttons[action] as Button
				if not button.is_visible_in_tree():
					continue
				button.grab_focus()
				await timer.timeout
				await process_frame
				var rect: Rect2 = tooltip.get_global_rect()
				_check(tooltip.visible and _shows_card(hud.get("_tooltip") as HoverTooltip, action)
					and screen.encloses(rect) and hud.get_global_rect().encloses(rect)
					and not rect.intersects((hud.get_node("Skills") as Control).get_global_rect())
					and not rect.intersects((hud.get_node("CombatLog") as Control).get_global_rect()),
					"%s 포커스 호버는 화면·HUD 안, 스킬 패널·전투 로그를 가리지 않음: %s" % [size, action])
				_check(_in_left_column(rect, screen.size) and is_equal_approx(rect.end.y,
					(hud.get_node("Skills") as Control).get_global_rect().position.y - 4.0),
					"%s 포커스 호버는 중앙 영역과 겹치지 않는 왼쪽 열, 아래 끝은 스킬 패널 위 -4: %s %s" % [size, action, rect])
				tooltip.call("_pin")
				var pinned: CombatPinnedCard = tooltip.get("pinned")
				rect = pinned.get_global_rect()
				_check(screen.encloses(rect) and _in_left_column(rect, screen.size)
					and is_equal_approx(rect.end.y, (hud.get_node("Skills") as Control).get_global_rect().position.y - 4.0)
					and (pinned.get("_scroll") as ScrollContainer).vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
					"%s 고정한 설명도 왼쪽 열 안이고 스크롤이 없음: %s %s" % [size, action, rect])
				pinned.close()
				button.release_focus()
				_check(not tooltip.visible, "포커스를 잃으면 설명 숨김: " + action)
	root.size = Vector2i(1280, 720)
	await process_frame


# 평문 설명의 줄 순서(#620)와 초상·상태 설명의 색. 쓸 수 없을 때의 이유는 효과 바로 뒤이고 세부(사거리~횟수)는 그 뒤다.
func _test_hover_order_and_colors() -> void:
	print("TST _test_hover_order_and_colors %d %s" % [Time.get_ticks_msec(), _digest()])
	var unusable: String = hud.action_details(actions, units[0], "potion")
	_check(unusable.contains("회복량: 최대 HP를 넘지 않음\n지금 사용 불가: HP가 이미 최대\n사거리: 자신")
		and unusable.find("지금 사용 불가") < unusable.find("사거리:"),
		"쓸 수 없는 스킬은 사용 불가 이유가 효과 바로 다음 줄: " + unusable)
	var headed: String = HoverTooltip.headed("이름[줄]\n본문 하나\n본문 [둘]")
	_check(headed == "[b][color=#e5a952]이름[lb]줄[rb][/color][/b]\n[color=#f2e9d8]본문 하나\n본문 [lb]둘[rb][/color]",
		"초상·상태 설명은 첫 줄 강조·나머지 본문 색, 괄호는 이스케이프: " + headed)


func _hover(control: Control) -> void:
	await process_frame
	await process_frame
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * control.get_global_rect().get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await create_timer(0.8).timeout


# 초상·패시브 호버도 왼쪽 열에 뜬다(#619). 스킬 설명 창은 폭이 248로 늘 같고 높이만 내용에 따라 다르다.
func _test_tooltip_column(buttons: Dictionary) -> void:
	print("TST _test_tooltip_column %d %s" % [Time.get_ticks_msec(), _digest()])
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var screen: Vector2 = hud.get_global_rect().size
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var order_bottom: float = maxf(
		(hud.get_node("OrderScroll") as Control).get_global_rect().end.y,
		hud.top_left_badge.get_global_rect().end.y)
	var portraits: Dictionary = hud.get("_portraits")
	for unit: CombatUnit in [units[0], units[2]]:
		var portrait: Button = portraits[unit] as Button
		await _hover(portrait)
		var rect: Rect2 = tooltip.get_global_rect()
		_check(tooltip.visible and _has_tooltip(root, portrait.tooltip_text) and _in_left_column(rect, screen)
			and is_equal_approx(rect.position.y, order_bottom + 4.0),
			"초상 호버 설명은 왼쪽 열에서 위 끝이 턴 순서 바 아래 끝 +4: %s %s" % [unit.get_display_name(), rect])
		_check(tooltip.shown_text(true) == HoverTooltip.headed(portrait.tooltip_text),
			"초상 호버는 첫 줄 강조·나머지 본문 색: " + unit.get_display_name())
	# 유유자적을 장착한 궁수의 무빙샷 설명을 확인한다.
	units[1].armor = actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	var passive: Button = (hud.get("_passives") as Dictionary)["moving_shot"] as Button
	_check(passive.is_visible_in_tree(), "궁수를 고르면 moving_shot 패시브 칸이 보임")
	await _hover(passive)
	var passive_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and _shows_card(hud.get("_tooltip") as HoverTooltip, "moving_shot") and _in_left_column(passive_rect, screen)
		and is_equal_approx(passive_rect.end.y, (hud.get_node("Skills") as Control).get_global_rect().position.y - 4.0),
		"패시브 호버 설명도 왼쪽 열에서 아래 끝이 스킬 패널 위 -4: " + str(passive_rect))
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var longest: Button = null
	var shortest: Button = null
	var longest_text: String = ""
	var shortest_text: String = ""
	for action: String in CombatActionRules.NAMES:
		var button: Button = buttons[action] as Button
		if not button.is_visible_in_tree():
			continue
		var text: String = hud.action_tooltip_text(action)
		if longest == null or text.length() > longest_text.length():
			longest = button
			longest_text = text
		if shortest == null or text.length() < shortest_text.length():
			shortest = button
			shortest_text = text
	await _hover(longest)
	var long_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and long_rect.size.x == HoverTooltip.CARD_MAX_WIDTH, "긴 스킬 설명 창의 폭은 248: " + str(long_rect))
	await _hover(shortest)
	var short_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and short_rect.size.x == HoverTooltip.CARD_MAX_WIDTH, "짧은 스킬 설명 창도 폭은 248: " + str(short_rect))
	await _hover(hud.end_button)


# 유닛 패널 상태 줄 14종 개별 호버·포커스 설명, 없음 제외, 클릭 무동작, 왼쪽 열 배치·비겹침(#796).
func _test_unit_panel_status_hover() -> void:
	print("TST _test_unit_panel_status_hover %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	hud.set_stats_expanded(true)
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var skills_panel: Control = hud.get_node("Skills") as Control
	# 상태가 없을 때의 `없음`은 호버·포커스 대상에서 제외한다.
	hud.show_unit(units[2])
	await process_frame
	_check(hud.status_text() == "상태: 없음" and hud.status_buttons().is_empty(),
		"#796: 상태가 없으면 `상태: 없음`이고 호버 버튼이 없음: " + hud.status_text())
	# 팔랑크스(인접 아군이 있는 전사 본인 / 전사와 인접한 아군)는 기절 전 상태에서 각각 검증한다.
	var ally: CombatUnit = units[0]
	var saved_cells: Array[Vector2i] = [units[0].cell, units[1].cell]
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	hud.show_unit(ally)
	await process_frame
	var warrior_phalanx: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "팔랑크스 AC +1")
	_check(warrior_phalanx.size() == 1 and "인접한 아군이 있어 AC가 1 오릅니다." in warrior_phalanx[0].tooltip_text,
		"#796: 전사 본인 팔랑크스 AC +1 호버 문구 확인")
	hud.show_unit(units[1])
	await process_frame
	var archer_phalanx: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "팔랑크스 AC +1")
	_check(archer_phalanx.size() == 1 and "인접한 전사 덕분에 AC가 1 오릅니다." in archer_phalanx[0].tooltip_text,
		"#796: 인접 아군 팔랑크스 AC +1 호버 문구 확인")
	# 나머지 아군·적 상태 11종(기절·넘어짐·은신·화상·독·만능팔 대기·애기살·기회 공격 면제·방어막·전투의 함성·산만함)을 검사한다.
	ally.is_stunned = true
	ally.fallen = true
	ally.stealthed = true
	ally.status_effects.append(CombatUnit.StatusEffect.new("burn", units[2], 2))
	ally.status_effects.append(CombatUnit.StatusEffect.new("burn", units[2], 1))
	ally.status_effects.append(CombatUnit.StatusEffect.new("poison", units[2], 4, 4))
	ally.status_effects.append(CombatUnit.StatusEffect.new("poison", units[2], 3, 4))
	ally.pull_cooldown = 1
	ally.aegisal_left = 2
	ally.disengaged = true
	ally.shield_points = 7
	ally.shield_turns = 3
	ally.battle_cry_bonus = 3
	ally.battle_cry_turns = 2
	ally.distracted_turns = 2
	hud.show_unit(ally)
	await process_frame
	var by_label: Dictionary[String, Button] = {}
	for button: Button in hud.status_buttons():
		by_label[button.text] = button
	var expected_snippets: Dictionary[String, String] = {
		"기절": "시전자의 다음 턴 시작에 풀립니다",
		"넘어짐": "민첩 내성굴림이 불리",
		"은신": "대상으로 지정할 수 없습니다",
		"화상2": "중첩마다 피해를 1d4",
		"독2": "건강 내성굴림(DC 4)에 성공하면 첫 독 중첩 1개가 풀립니다",
		"만능팔 대기": "만능팔을 쓸 수 없습니다",
		"애기살 2발": "피해 주사위를 2번",
		"기회 공격 면제": "이번 턴 묶음이 끝나면 풀립니다",
		"방어막 7 (3턴)": "최대 7까지 대신 받습니다",
		"전투의 함성 명중 +3 (2턴)": "모든 명중굴림에 +3",
		"산만함 2턴": "내성굴림과 명중굴림이 불리"
	}
	_check(by_label.size() == expected_snippets.size(),
		"#796: 화상·독을 분리해 11개 개별 호버 항목이 HFlowContainer에 배치됨: %s" % [by_label.keys()])
	for label: String in expected_snippets:
		var button: Button = by_label.get(label) as Button
		_check(button != null and button.get_parent() == hud.status_row
			and expected_snippets[label] in button.tooltip_text,
			"#796: 상태 항목 %s 문구 확인: %s" % [label, "" if button == null else button.tooltip_text])
	# 산만함 2턴 마우스 호버: 상태 줄 바로 아래, HoverTooltip.headed() 형식, 클릭 무동작.
	var distracted_button: Button = by_label["산만함 2턴"]
	var before_action: int = ally.action_left
	var before_bonus: int = ally.bonus_action_left
	var before_selected: String = selection.selected_action
	distracted_button.pressed.emit()
	_check(ally.action_left == before_action and ally.bonus_action_left == before_bonus
		and selection.selected_action == before_selected,
		"#796: 상태 항목을 클릭해도 전투 동작을 실행하지 않음")
	await _hover(distracted_button)
	var hover_rect: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and _has_tooltip(root, distracted_button.tooltip_text)
		and "내성굴림과 명중굴림이 불리" in tooltip.shown_text()
		and tooltip.shown_text(true) == HoverTooltip.headed(distracted_button.tooltip_text)
		and hud.get_global_rect().encloses(hover_rect)
		and is_equal_approx(hover_rect.position.y, hud.status_row.get_global_rect().end.y + 4.0)
		and hover_rect.end.x > distracted_button.get_global_rect().position.x
		and not hover_rect.intersects(skills_panel.get_global_rect()),
		"#796: 산만함 2턴 마우스 호버는 상태 줄 바로 아래에 headed 형식으로 표시: %s" % hover_rect)
	await _hover(hud.end_button)
	# 독(기간 없음)과 보스 전용 3종(과부하 대기/켜짐·기절 면역·밀림 면역)도 검증한다.
	var boss: CombatUnit = CombatUnit.new()
	boss.is_ally = false
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	boss.status_effects.append(CombatUnit.StatusEffect.new("poison", ally, 0, CombatGrounds.POISON_DC))
	hud.show_unit(boss)
	await process_frame
	var boss_buttons: Dictionary[String, Button] = {}
	for button: Button in hud.status_buttons():
		boss_buttons[button.text] = button
	_check("독1(기간 없음)" in boss_buttons and "과부하 대기(HP 20 이하)" in boss_buttons and "기절 면역" in boss_buttons
		and "밀림 면역" in boss_buttons,
		"#796: 보스 상태 줄에 독(기간 없음)·과부하 대기·기절 면역·밀림 면역 표시: %s" % [boss_buttons.keys()])
	var overload_wait_btn: Button = boss_buttons["과부하 대기(HP 20 이하)"]
	_check(overload_wait_btn.tooltip_text == CombatActionRules.overload_text(boss),
		"#796: 과부하 대기 설명은 CombatActionRules.overload_text()를 재사용")
	_check("기절 상태에 걸리지 않습니다" in boss_buttons["기절 면역"].tooltip_text,
		"#796: 기절 면역 설명 포함")
	var previous_poison_tick: int = CombatActionRules.poison_tick_damage
	_check(("중첩마다 피해를 %d" % previous_poison_tick) in boss_buttons["독1(기간 없음)"].tooltip_text,
		"#702: 독 상태 툴팁이 현재 poison_tick_damage(%d)를 표시" % previous_poison_tick)
	CombatActionRules.poison_tick_damage = 3
	hud.show_unit(boss)
	await process_frame
	var updated_poison_buttons: Array[Button] = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "독1(기간 없음)")
	_check(updated_poison_buttons.size() == 1
		and "중첩마다 피해를 3" in updated_poison_buttons[0].tooltip_text,
		"#702: poison_tick_damage 변경 후 독 상태 툴팁도 새 수치(3)로 갱신됨")
	CombatActionRules.poison_tick_damage = previous_poison_tick
	# 키보드·컨트롤러 포커스로도 같은 위치에 설명을 띄우고, 6개 해상도에서 화면 안·C/로그 비겹침을 확인한다.
	boss.hit_points = boss.overload_threshold()
	hud.show_unit(boss)
	await process_frame
	var active_overload_btn: Button = hud.status_buttons().filter(
		func(button: Button) -> bool: return button.text == "과부하")[0]
	_check(active_overload_btn.tooltip_text == CombatActionRules.overload_text(boss),
		"#796: 과부하 켜짐 설명도 CombatActionRules.overload_text()를 재사용")
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900),
		Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]:
		root.size = size
		await process_frame
		await process_frame
		active_overload_btn.grab_focus()
		await create_timer(0.6).timeout
		var view: Rect2 = hud.get_global_rect()
		var tip_rect: Rect2 = tooltip.get_global_rect()
		_check(tooltip.visible and tooltip.shown_text(true) == HoverTooltip.headed(active_overload_btn.tooltip_text)
			and view.encloses(tip_rect)
			and is_equal_approx(tip_rect.position.y, hud.status_row.get_global_rect().end.y + 4.0),
			"#796 %s: 과부하 포커스 툴팁이 화면 안, 상태 줄 바로 아래: %s" % [size, tip_rect])
		hud.end_button.grab_focus()
		await process_frame
	root.size = Vector2i(1280, 720)
	await process_frame
	boss.free()
	ally.status_effects.clear()
	ally.fallen = false
	ally.stealthed = false
	ally.pull_cooldown = 0
	ally.disengaged = false
	units[0].cell = saved_cells[0]
	units[1].cell = saved_cells[1]
	hud.set_stats_expanded(false)
	_reset_units()


# 맵 중앙 영역 C(#555): 맵 기준점 F(화면 가운데에서 위로 20)를 가운데로 한 128×64.
func _center_area(screen: Vector2) -> Rect2:
	return Rect2(Vector2(screen.x / 2.0 - 64.0, screen.y / 2.0 - 20.0 - 32.0), Vector2(128, 64))


# 호버 설명이 왼쪽 열(x 8, 폭 248 이하)에 있고 중앙 영역과 겹치지 않는지.
func _in_left_column(rect: Rect2, screen: Vector2) -> bool:
	return is_equal_approx(rect.position.x, 8.0) and rect.size.x <= HoverTooltip.CARD_MAX_WIDTH \
		and not rect.intersects(_center_area(screen))


# 호버 설명이 어절을 잇는 폭 0 글자(HoverTooltip.WORD_JOINER)는 원문에 없으므로 뺀다.
func _plain_rich_text(rtl: RichTextLabel) -> String:
	if not rtl.text.contains("[img"):
		return rtl.get_parsed_text().replace(HoverTooltip.WORD_JOINER, "")
	var stripped: RichTextLabel = RichTextLabel.new()
	stripped.bbcode_enabled = true
	var re: RegEx = RegEx.new()
	re.compile("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")
	stripped.text = re.sub(rtl.text, "", true)
	var plain: String = stripped.get_parsed_text().replace(HoverTooltip.WORD_JOINER, "")
	stripped.free()
	return plain


# 스킬 설명 창이 그 스킬의 이름과 소개를 보이는지.
func _shows_card(tooltip: HoverTooltip, skill: String) -> bool:
	var title: String = CombatActionRules.PASSIVE_NAMES[skill] if skill in CombatActionRules.PASSIVES else CombatActionRules.NAMES[skill]
	return tooltip.visible and tooltip.shown_text().begins_with(title + "\n") \
		and CombatSkillGuide.intro(hud.get("_tip_actor") as CombatUnit, skill) in tooltip.shown_text()


func _has_tooltip(node: Node, text: String) -> bool:
	if node is Label and node.text == text and node.is_visible_in_tree():
		return true
	# 호버 설명은 수치 색·인라인 능력치 아이콘을 위해 RichTextLabel이며, 태그와 [img]를 뺀 원문으로 비교한다.
	if node is RichTextLabel and _plain_rich_text(node as RichTextLabel) == text and node.is_visible_in_tree():
		return true
	for child: Node in node.get_children(true):
		if _has_tooltip(child, text):
			return true
	return false


func _test_results() -> void:
	print("TST _test_results %d %s" % [Time.get_ticks_msec(), _digest()])
	for unit: CombatUnit in units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	_check(hud.get_node("Result").visible and hud.result_label.text == "승리", "전멸시 승리 창")
	_check(not battle.progress.rewards.is_empty(), "실제 승리 신호에서 드랍 생성")
	var before: int = turns.round_number
	var ally_hp: Array[int] = [units[0].hit_points, units[1].hit_points]
	hud.end_button.pressed.emit()
	hud.unit_selected.emit(units[1])
	_check(turns.round_number == before and hud.end_button.disabled, "전투 종료 입력 잠금")
	hud.result_button.pressed.emit()
	var preparation: CombatPreparation = battle.get_node("UI/Preparation") as CombatPreparation
	preparation.continue_button.pressed.emit()
	preparation.discard_dialog.confirmed.emit()
	await process_frame
	await process_frame
	battle = current_scene.get_node("Battle") as Node2D
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(units.size() == 3 and turns.ordered_units.size() == 3
		and not hud.get_node("Result").visible and hud.progress_label.text == "1막 · 2스테이지",
		"승리 뒤 보상·정비 종료로 다음 스테이지 진입")
	for index: int in range(2):
		_check(units[index].hit_points == ally_hp[index] and units[index].potions.size() == 0,
			"같은 막은 HP를 유지하고 물약을 지급하지 않음")
	for unit: CombatUnit in units:
		if unit.is_ally:
			actions.incapacitate(unit)
	battle.call("_update_turn_ui")
	_check(hud.get_node("Result").visible and hud.result_label.text == "패배", "아군 전멸시 패배 창")


func _reset_units() -> void:
	for unit: CombatUnit in units:
		unit.hit_points = unit.get_max_hit_points()
		unit.is_stunned = false
		unit.aegisal_left = 0
		unit.clear_unit_effects()
		CombatActionRules.restore_combat_uses(unit)
	ScriptedDice.arrange_turns(turns, units, units)
	# #624: 카메라가 턴마다 따라가므로 fixture는 카메라를 가운데에 세워 두고 시작한다. 행동 유닛만 따라간 것으로 알린다.
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	camera.follow_turn(turns.current_unit, turns.round_number)
	camera.reset()


func _test_mouse_controls_and_inspection() -> void:
	print("TST _test_mouse_controls_and_inspection %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(9, 9)
	units[2].reaction_left = 0
	battle.call("_update_turn_ui")
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var destination: Vector2i = Vector2i(3, 4)
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(destination)
	await _click(point)
	await _click(point)
	_check(units[0].cell == Vector2i(4, 4) and ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(),
		"빈 칸 좌클릭은 이동을 준비하거나 실행하지 않음")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == destination and units[0].movement_left == 3
		and not (battle.get("movement_cells") as Array).is_empty(), "첫 우클릭만으로 이동 범위·경로 표시")
	var other: Vector2i = Vector2i(4, 3)
	var other_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(other)
	await _click(other_point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == other and units[0].cell == Vector2i(4, 4),
		"다른 칸 우클릭은 이동하지 않고 목적지 변경")
	await _click(other_point)
	_check(units[0].movement_left == 3 and ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(),
		"이동 미리보기의 좌클릭은 이동 확정으로 처리하지 않음")
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == destination and units[0].movement_left == 2 and units[0].action_left == 1,
		"같은 칸 두 번째 우클릭은 이동력만 소비")
	units[0].cell = Vector2i(4, 4)
	battle.call("_update_turn_ui")
	var enemy_point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	await _click(enemy_point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[2] and units[0].action_left == 1
		and hud.unit_label.text == units[2].get_display_name(), "필드 적 첫 좌클릭은 공격 미리보기와 적 정보")
	await _click(map.get_global_transform_with_canvas() * map.map_to_local(units[2].cell), MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_target == null and units[0].action_left == 1
		and units[2].hit_points == 12, "적 점유 칸 우클릭은 공격하지 않음")
	await _click(enemy_point)
	var portraits: Dictionary = hud.get("_portraits")
	await _click((portraits[units[2]] as Button).get_global_rect().get_center())
	await _click((portraits[units[2]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and units[0].action_left == 1
		and units[2].hit_points == 12 and (battle.get("selection") as CombatSelection).preview_target == null,
		"적 초상을 반복 클릭해도 공격 준비·실행·조작 전환 없음")
	_check(hud.unit_label.text == "풋내기 야만인" and hud.actor_label.text == "조작: 아군 전사" and hud.actor_label.visible
		and "자연" not in hud.resource_label.get_parsed_text() and "정신" not in hud.resource_label.get_parsed_text()
		and "명중 +3" in hud.resource_label.get_parsed_text() and "사거리 1칸" in hud.resource_label.get_parsed_text(),
		"정보 대상·조작 유닛을 구분하고 실제 능력치·공격 수치 표시")
	_check_ability_slots(["d10", "d6", "d4", "d4", "d4", "d4"], "풋내기 야만인 능력치 주사위 표시")
	_check("행동" not in hud.resource_label.get_parsed_text() and "반응" not in hud.resource_label.get_parsed_text()
		and (hud.get("_titles") as Array)[0].text == "행동 ●"
		and (hud.get("_actions") as Dictionary).has("cross_slash"), "적 정보에도 현재 아군 자원 마크 유지")
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == "풋내기 야만인", "UI 갱신은 초상 정보 조회 유지")
	await _click(enemy_point)
	_check(units[0].action_left == 1 and (battle.get("selection") as CombatSelection).preview_target == units[2],
		"초상 조회 뒤 필드 적 클릭은 새 공격의 첫 미리보기")
	actions.dice = _dice_for_miss(units[0])
	await _click(enemy_point)
	_check(units[0].action_left == 0, "필드 적 두 번째 좌클릭은 공격 확정")
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[1] and units[0].action_left == 0
		and (hud.get("_ability_slots")[0] as CombatTurnHud.AbilitySlot).die_label.get_parsed_text() == "힘 d6"
		and "사거리 4칸" in hud.resource_label.get_parsed_text(),
		"조작 가능한 아군 초상은 정보와 조작 전환, 기존 자원 유지")
	turns.select_unit(units[0])
	turns.end_turn()
	await _click((portraits[units[0]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and not turns.is_turn_finished(units[0])
		and units[0].action_left == 0 and hud.unit_label.text == "아군 전사",
		"턴을 마친 아군 초상은 종료를 해제하고 남은 자원으로 조작 전환")
	turns.end_turn()
	turns.end_turn()
	var enemy_actor: CombatUnit = turns.current_unit
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == enemy_actor and hud.unit_label.text == "아군 궁수"
		and hud.actor_label.text == "진행: " + enemy_actor.get_display_name(), "적 턴에도 아군 정보만 조회")
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(enemy_point)
	_check(turns.current_unit == enemy_actor and units[0].cell == Vector2i(4, 4),
		"적 턴의 필드 좌·우클릭은 아군 조작으로 통과하지 않음")
	_reset_units()
	units[1].is_stunned = true
	battle.call("_update_turn_ui")
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and "기절" in hud.status_text(),
		"기절한 아군은 정보만 표시하고 조작 전환 거부")
	units[1].is_stunned = false
	actions.busy = true
	battle.call("_update_turn_ui")
	await _click((portraits[units[2]] as Button).get_global_rect().get_center())
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(hud.unit_label.text == "아군 궁수" and ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(),
		"반응 대기 중 초상·우클릭은 기존 잠금을 유지")
	actions.busy = false
	_reset_units()


## #761: 아군 기본 선택(파랑 이동 + 빨간 기본 공격 도달 윤곽)과 명시적 동작 선택(해당 동작 사거리만 표시).
func _test_ally_range_and_action_display() -> void:
	print("TST _test_ally_range_and_action_display %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	actions.grid.props.clear()
	var warrior: CombatUnit = units[0]
	var archer: CombatUnit = units[1]
	var enemy: CombatUnit = units[2]
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var map: CombatMap = battle.map
	warrior.cell = Vector2i(3, 4)
	warrior.movement_left = 2
	warrior.action_left = 1
	warrior.bonus_action_left = 1
	archer.cell = Vector2i(1, 8)
	enemy.cell = Vector2i(4, 4)
	units[3].cell = Vector2i(8, 8)
	selection.reset()
	battle.call("_update_turn_ui")
	var move_cells: Array[Vector2i] = battle.get("movement_cells")
	var reach_cells: Array[Vector2i] = battle.get("attack_reach_cells")
	var action_cells: Array[Vector2i] = battle.get("action_range_cells")
	_check(selection.is_default_mode() and not move_cells.is_empty()
		and reach_cells.is_empty() and action_cells.is_empty(),
		"#976 기본 선택 상태에서는 파랑 이동 가능 칸만 표시하고 주황 도달 윤곽은 숨김")
	_check(map._overlays.size() == move_cells.size(),
		"#976 기본 선택 오버레이 수는 이동 가능 칸 수와 같음")
	# 스킬 바 칸에 마우스를 올린 동안만 그 동작의 이동 후 도달 윤곽을 보인다(#976).
	var dock: Dictionary = hud.get("_actions")
	(dock["attack"] as Button).mouse_entered.emit()
	_check(selection.is_default_mode()
		and (battle.get("attack_reach_cells") as Array) == actions.attack_reach_cells(warrior)
		and not (battle.get("attack_reach_cells") as Array).is_empty()
		and map._overlays.filter(func(overlay: Node2D) -> bool: return not overlay.has_meta("reach_outline")).size() == move_cells.size(),
		"#976 기본 공격 칸 호버 시 파랑 이동 칸과 주황 기본 공격 도달 외곽선을 함께 표시")
	var hovered: Array = battle.get("attack_reach_cells")
	var edges: Array = _reach_edges(map)
	_check(not edges.is_empty() and edges.all(func(edge: Array) -> bool:
		return edge[0] in hovered and actions.grid.is_inside(edge[0] + edge[1]) and edge[0] + edge[1] not in hovered),
		"도달 외곽선은 범위 안 칸과 범위 밖 맵 칸 사이의 변에만 그림: " + str(edges))
	(dock["attack"] as Button).mouse_exited.emit()
	(dock["cross_slash"] as Button).mouse_entered.emit()
	_check((battle.get("attack_reach_cells") as Array) == actions.attack_reach_cells(warrior, "cross_slash"),
		"#976 십자 베기 칸 호버 시 그 스킬의 도달 윤곽을 표시")
	(dock["cross_slash"] as Button).mouse_exited.emit()
	_check((battle.get("attack_reach_cells") as Array).is_empty() and map._overlays.size() == move_cells.size(),
		"#976 호버가 끝나면 주황 도달 윤곽이 사라짐")
	(dock["jump"] as Button).mouse_entered.emit()
	_check((battle.get("attack_reach_cells") as Array).is_empty(),
		"#976 점프처럼 이동 동작 칸 호버는 도달 윤곽을 그리지 않음")
	(dock["jump"] as Button).mouse_exited.emit()
	# 행동이 없거나 기절이면 호버해도 주황 윤곽을 그리지 않는다.
	(dock["attack"] as Button).mouse_entered.emit()
	warrior.action_left = 0
	battle.call("_update_turn_ui")
	_check(not (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty(),
		"#761 행동이 없으면 기본 공격 도달 윤곽을 표시하지 않고 파랑 이동 가능 칸만 표시")
	warrior.action_left = 1
	warrior.is_stunned = true
	battle.call("_update_turn_ui")
	_check((battle.get("attack_reach_cells") as Array).is_empty(),
		"#761 기절 상태면 기본 공격 도달 윤곽을 표시하지 않음")
	warrior.is_stunned = false
	(dock["attack"] as Button).mouse_exited.emit()
	# 기본 공격을 명시적으로 선택하면 이동 파랑·도달 빨간 윤곽을 걷어내고 현재 위치 기본 공격 사거리만 표시한다.
	battle.call("_on_action_selected", "attack")
	_check(not selection.is_default_mode()
		and (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array) == actions.action_range_cells(warrior, "attack"),
		"#761 기본 공격 명시 선택 시 이동 범위를 걷어내고 현재 위치 기본 공격 사거리만 표시")
	# 스킬(십자 베기)을 선택하면 해당 스킬 사거리만 표시한다.
	battle.call("_on_action_selected", "cross_slash")
	_check((battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array) == actions.action_range_cells(warrior, "cross_slash"),
		"#761 십자 베기 선택 시 이동 범위를 걷어내고 해당 스킬 사거리만 표시")
	# 점프를 선택하면 착지 가능 칸만 표시한다.
	battle.call("_on_action_selected", "jump")
	_check((battle.get("movement_cells") as Array) == actions.jump_cells(warrior).keys()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array).is_empty(),
		"#761 점프 선택 시 착지 가능 칸만 표시")
	# 바닥 우클릭으로 이동 경로를 미리보면 다시 기본 상태(파랑 이동만)로 돌아온다.
	battle.call("_on_action_selected", "attack")
	var step_cell: Vector2i = Vector2i(3, 5)
	var step_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(step_cell)
	await _click(step_point, MOUSE_BUTTON_RIGHT)
	_check(selection.is_default_mode() and selection.preview_cell == step_cell
		and not (battle.get("movement_cells") as Array).is_empty()
		and (battle.get("attack_reach_cells") as Array).is_empty()
		and (battle.get("action_range_cells") as Array).is_empty(),
		"#976 바닥 우클릭 이동 미리보기로 돌아오면 다시 파랑 이동 칸만 표시")
	selection.reset()
	battle.call("_update_turn_ui")
	_reset_units()


func _threat_marks() -> Dictionary[Vector2, bool]:
	var marks: Dictionary[Vector2, bool] = {}
	for overlay: Node2D in battle.map._threat_overlays:
		marks[overlay.position] = true
	return marks


func _expected_threat(enemies: Array[CombatUnit]) -> Dictionary[Vector2, bool]:
	var marks: Dictionary[Vector2, bool] = {}
	for enemy: CombatUnit in enemies:
		for cell: Vector2i in actions.threat_cells(enemy):
			marks[battle.map.map_to_local(cell)] = true
	return marks


## 조작하는 아군이 갈 수 있는 칸과 선 칸에서 때릴 수 있는 적의 수. 아군을 실제로 그 칸에 세워 놓고 센다.
func _expected_counts(enemies: Array[CombatUnit]) -> Dictionary[Vector2i, int]:
	var counts: Dictionary[Vector2i, int] = {}
	var actor: CombatUnit = turns.current_unit
	var home: Vector2i = actor.cell
	var cells: Array[Vector2i] = [home]
	cells.append_array(battle.get("movement_cells"))
	for cell: Vector2i in cells:
		actor.cell = cell
		var count: int = enemies.filter(func(enemy: CombatUnit) -> bool: return cell in actions.threat_cells(enemy)).size()
		if count > 0:
			counts[cell] = count
	actor.cell = home
	return counts


## 칸마다의 수만 보이고, 적의 공격 범위 둘레는 보이지 않는다.
func _shows_counts(expected: Dictionary[Vector2i, int]) -> bool:
	var shown: CombatThreatCounts = battle.map.threat_counts
	return battle.map._threat_overlays.is_empty() and shown.counts == expected and shown.get_child_count() == expected.size()


## 마우스를 멈춘 채 상태·카메라·유닛이 바뀌면 상태 아이콘 설명도 따라 바뀐다. 겹치면 앞에 그려진 유닛의 것이다(#986).
func _test_status_hover_refresh() -> void:
	print("TST _test_status_hover_refresh %d %s" % [Time.get_ticks_msec(), _digest()])
	var tip: Control = hud.get_node("StatusTooltip") as Control
	var unit: CombatUnit = units[2]
	var was_stunned: bool = unit.is_stunned
	unit.is_stunned = false
	unit.shield_points = 4
	unit.shield_turns = 3
	_check(unit.get_status_icons().size() == 1 and unit.get_status_icons()[0]["id"] == "shield", "전제: 방어막 아이콘 하나")
	var icon: Rect2 = unit.get_status_layout(unit.get_status_icons())[0]["rect"]
	var point: Vector2 = unit.get_global_transform_with_canvas() * icon.get_center()
	await _hover_point(point)
	await _hover_point(point)
	await create_timer(0.6).timeout
	var before: String = hud.status_tip_text()
	_check(tip.visible and before.begins_with("방어막"), "전제: 방어막 설명이 뜸: %s" % before)
	unit.shield_points = 2
	battle._process(0.0)
	_check(tip.visible and hud.status_tip_text() != before
		and hud.status_tip_text() == unit.get_status_icons()[0]["tooltip"],
		"마우스를 멈춰도 바뀐 상태를 다시 기다리지 않고 보임: %s" % hud.status_tip_text())
	# 같은 자리에 겹친 두 유닛은 units 순서와 상관없이 나중에 그려진 유닛을 고른다.
	var other: CombatUnit = units[3]
	var saved_position: Vector2 = other.position
	var saved_offset: float = other.floor_offset_y
	other.stealthed = true
	for offset: int in [-1, 1]:
		other.position = unit.position + Vector2(0, offset)
		other.floor_offset_y = unit.floor_offset_y + unit.get_status_label_y() - other.get_status_label_y() - offset
		battle._process(0.0)
		_check(hud.status_tip_text().begins_with("은신" if offset > 0 else "방어막"),
			"겹친 아이콘은 앞에 그려진 유닛의 설명(%d): %s" % [offset, hud.status_tip_text()])
	other.stealthed = false
	other.position = saved_position
	other.floor_offset_y = saved_offset
	battle._process(0.0)
	_check(hud.status_tip_text().begins_with("방어막"), "겹친 유닛이 비키면 남은 유닛의 설명")
	unit.position.x += 64.0
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty() and not tip.visible, "아이콘이 마우스 밑을 떠나면 설명이 사라짐")
	unit.position.x -= 64.0
	battle._process(0.0)
	_check(hud.status_tip_text().begins_with("방어막") and not tip.visible, "아이콘이 돌아오면 설명을 새로 기다림")
	await create_timer(0.6).timeout
	_check(tip.visible, "돌아온 아이콘의 설명이 다시 뜸")
	# 화면이 흔들려 아이콘이 잠깐 밀려도 설명은 그대로다(#982).
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	GameSettings.shake_enabled = true
	camera.shake(2)
	GameSettings.shake_enabled = false
	unit.position.x += 64.0
	_check(camera.shake_offset() != Vector2i.ZERO, "전제: 화면이 흔들리는 중")
	battle._process(0.0)
	_check(tip.visible and hud.status_tip_text().begins_with("방어막"), "흔들리는 동안 설명이 사라지지 않음")
	unit.position.x -= 64.0
	camera._shake_strength = 0
	# HUD나 정비 화면이 마우스를 가리면 설명을 숨긴다.
	var cover: Control = Control.new()
	hud.add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _hover_point(point + Vector2.ONE)
	await _hover_point(point)
	_check(hud.status_tip_text().is_empty(), "HUD가 가린 아이콘은 설명을 띄우지 않음")
	cover.free()
	await _hover_point(point + Vector2.ONE)
	await _hover_point(point)
	_check(hud.status_tip_text().begins_with("방어막"), "전제: 정비 화면을 열기 전 설명")
	var preparation: CanvasItem = battle.get("preparation") as CanvasItem
	preparation.visible = true
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty(), "정비 화면이 열리면 설명이 사라짐")
	preparation.visible = false
	battle._process(0.0)
	_check(hud.status_tip_text().begins_with("방어막"), "마우스가 그대로면 정비 화면이 닫힌 뒤 설명이 돌아옴")
	# 전투가 마우스 이동을 받지 못하는 창에서 마우스를 옮기면, 창이 닫힌 뒤 옛 자리의 설명을 띄우지 않는다.
	var away: Vector2 = point + Vector2(0, 60)
	var saved_kind: String = actions.pending_kind
	var pause: InputEventAction = InputEventAction.new()
	pause.action = "pause"
	pause.pressed = true
	var windows: Dictionary[String, Array] = {
		"정비 화면": [func() -> void: preparation.visible = true, func() -> void: preparation.visible = false],
		"반응 창": [func() -> void: hud.show_reaction("counter", "반격?"), func() -> void: hud.hide_reaction()],
		"반사신경 안내": [
			func() -> void:
				actions.pending_kind = "reflex"
				hud.show_reaction("reflex", "칸 선택"),
			func() -> void:
				actions.pending_kind = saved_kind
				hud.hide_reaction()],
		"일시정지": [func() -> void: battle._input(pause), func() -> void: battle.pause_menu.close()],
	}
	for window: String in windows:
		await _hover_point(point + Vector2.ONE)
		await _hover_point(point)
		_check(hud.status_tip_text().begins_with("방어막"), "전제: %s 전 설명" % window)
		windows[window][0].call()
		battle._process(0.0)
		await _hover_point(away)
		windows[window][1].call()
		await process_frame
		battle._process(0.0)
		_check(hud.status_tip_text().is_empty() and not paused, "%s에서 옮긴 마우스의 옛 자리에 설명이 뜨지 않음: %s" % [
			window, hud.status_tip_text()])
	# 창이 떠 있는 동안 상태가 바뀌고 마우스를 움직이지 않은 채 닫혀도 지금 상태의 설명이 새로 뜬다.
	await _hover_point(point + Vector2.ONE)
	await _hover_point(point)
	hud.show_reaction("counter", "반격?")
	await process_frame
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty(), "반응 창이 가리면 설명을 비움")
	unit.shield_points = 1
	hud.hide_reaction()
	await process_frame
	battle._process(0.0)
	await create_timer(0.6).timeout
	_check(tip.visible and hud.status_tip_text() == unit.get_status_icons()[0]["tooltip"],
		"창이 닫히면 마우스를 움직이지 않아도 지금 상태의 설명이 뜸: %s" % hud.status_tip_text())
	unit.shield_points = 0
	battle._process(0.0)
	_check(hud.status_tip_text().is_empty(), "상태가 풀리면 설명이 사라짐")
	unit.shield_turns = 0
	unit.is_stunned = was_stunned


func _hover_point(point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * point
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await process_frame
	await process_frame


## 적 위에 마우스가 머무는 시간을 채운다.
func _threat_dwell() -> void:
	await create_timer(battle.THREAT_HOVER_DELAY + 0.1, true, false, true).timeout


## 고정한 스킬 설명: Esc는 메뉴를 열지 않고 창만 닫고, 창 아래 유닛은 호버하지 않으며, 차례가 바뀌면 닫힌다.
## 부르기 전과 같은 자리(적 위)에 마우스를 되돌린다.
func _test_pinned_card() -> void:
	print("TST _test_pinned_card %d %s" % [Time.get_ticks_msec(), _digest()])
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	var button: Button = hud.action_button("attack")
	var enemy_at: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	button.grab_focus()
	await _key(KEY_F)
	_check(tooltip.pinned.is_open() and not tooltip.visible, "F로 자세한 설명을 고정함")
	button.release_focus()
	var inside: Vector2 = tooltip.pinned.get_global_rect().get_center()
	await _hover_point(inside)
	await _threat_dwell()
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "고정한 창 위에서는 아래 맵의 유닛 정보와 공격 범위를 띄우지 않음")
	var paused_before: bool = paused
	await _key(KEY_ESCAPE)
	_check(not tooltip.pinned.is_open() and paused == paused_before, "Esc는 고정만 풀고 메뉴를 열지 않음")
	button.grab_focus()
	await _key(KEY_F)
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	_check(not tooltip.pinned.is_open(), "다른 아군으로 바꾸면 고정이 풀림")
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	button.release_focus()
	await _hover_point(enemy_at)
	await _threat_dwell()


func _test_threat_range_input() -> void:
	print("TST _test_threat_range_input %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	# 야만인은 이동력 6 + 근접 1이라 7칸까지 닿는다. 맵 맨 아랫줄이 남도록 (4, 1)에 둔다. 궁수는 맵 전체에 닿는다.
	units[2].cell = Vector2i(4, 1)
	units[3].cell = Vector2i(8, 2)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	await process_frame
	var enemies: Array[CombatUnit] = [units[2], units[3]]
	_check(not battle.threat_visible and battle.map._threat_overlays.is_empty()
		and hud.threat_button.text == "[T] 적 공격 범위" and not hud.is_threat_active(), "위협 범위는 기본으로 꺼져 있음")
	# #910: 상단 좌측 [T] 적 공격 범위 토글 버튼 클릭으로도 켜고 끌 수 있으며 켜짐 글자와 면 강조를 함께 표시한다.
	hud.threat_button.pressed.emit()
	_check(battle.threat_visible and hud.is_threat_active() and hud.threat_button.text == "[T] 적 범위 켜짐",
		"#910: [T] 적 공격 범위 버튼 클릭으로 켜고 켜짐 글자 표시")
	_check(FramePixels.ring(hud.threat_button.get_theme_stylebox("normal")) == CombatTurnHud.TEAM_ENEMY_COLOR,
		"#980: 켜진 위협 버튼은 빨간 테두리")
	hud.threat_button.pressed.emit()
	_check(not battle.threat_visible and not hud.is_threat_active() and hud.threat_button.text == "[T] 적 공격 범위",
		"#910: [T] 적 공격 범위 버튼 재클릭으로 끔")
	_check(FramePixels.ring(hud.threat_button.get_theme_stylebox("normal")) != CombatTurnHud.TEAM_ENEMY_COLOR,
		"#980: 끈 위협 버튼은 빨간 테두리 없음")
	var action_before: String = (battle.get("selection") as CombatSelection).selected_action
	var current_before: CombatUnit = turns.current_unit
	await _key(KEY_T)
	var both: Dictionary[Vector2i, int] = _expected_counts(enemies)
	_check(battle.threat_visible and hud.is_threat_active() and hud.threat_button.text == "[T] 적 범위 켜짐"
		and not both.is_empty() and _shows_counts(both),
		"T로 켜면 갈 수 있는 칸마다 때릴 수 있는 적의 수가 보이고 버튼도 ON으로 동기화됨: %s" % [both])
	_check(turns.current_unit == current_before and (battle.get("selection") as CombatSelection).selected_action == action_before,
		"T는 선택 동작과 현재 턴을 바꾸지 않음")
	await _key(KEY_T)
	_check(not battle.threat_visible and _shows_counts({}), "T를 다시 누르면 꺼짐")
	await _hover_point(units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y))
	var only_first: Dictionary[Vector2, bool] = _expected_threat([units[2]])
	_check(battle.map._threat_overlays.is_empty() and hud.unit_label.text == units[0].get_display_name(), "적 위를 스치기만 하면 범위도 정보도 띄우지 않음")
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name() and "AC %d" % units[2].get_armor_class() in hud.vitals_label.get_parsed_text(),
		"적 위에 머물면 누르지 않아도 유닛 정보 칸에 그 적이 보임: " + hud.unit_label.text)
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[2].get_display_name(), "머무는 동안 화면을 갱신해도 그대로임")
	# 조작할 아군이 바뀌면 그 아군이 보이고, 마우스가 가만히 있어도 유닛이 떠나면 호버가 풀린다.
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[1].get_display_name() and battle.map._threat_overlays.is_empty(), "조작할 아군을 바꾸면 그 아군이 보이고 적의 범위도 사라짐: " + hud.unit_label.text)
	await _hover_point(units[2].get_global_transform_with_canvas() * Vector2(1, units[2].floor_offset_y))
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name() and not battle.map._threat_overlays.is_empty(), "같은 적 위에서 마우스를 조금만 움직여도 다시 보임: " + hud.unit_label.text)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var enemy_at: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	await _hover_point(Vector2(-4000, -4000))
	await _hover_point(enemy_at)
	await _threat_dwell()
	units[2].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "마우스 아래에서 유닛이 떠나면 정보와 범위가 돌아감: " + hud.unit_label.text)
	units[2].cell = Vector2i(4, 1)
	battle.call("_update_turn_ui")
	# 패널이 가린 유닛은 마우스가 그 패널 위에 머물러도 잡히지 않는다.
	var panel_at: Vector2 = hud.end_button.global_position
	hud.end_button.global_position = enemy_at - hud.end_button.size / 2.0
	await _hover_point(enemy_at + Vector2.ONE)
	await _threat_dwell()
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "패널 뒤의 적은 잡히지 않음: " + hud.unit_label.text)
	hud.end_button.global_position = panel_at
	await _hover_point(enemy_at)
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name(), "패널을 치우면 다시 잡힘: " + hud.unit_label.text)
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var view_before: Transform2D = battle.get_canvas_transform()
	battle.set_process(true)
	camera.pan(Vector2(0, 120))
	await process_frame
	await process_frame
	_check(battle.get_canvas_transform() != view_before and hud.unit_label.text == units[0].get_display_name(), "화면을 옮겨 적이 마우스에서 벗어나면 정보가 돌아감: " + hud.unit_label.text)
	camera.pan(Vector2(0, -120))
	await process_frame
	await process_frame
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name(), "화면을 되돌리면 다시 보임: " + hud.unit_label.text)
	# 마우스를 둔 채 키보드로 고정한 창이 그 적을 덮으면, 마우스를 움직이지 않아도 정보와 범위를 거둔다.
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	hud.action_button("attack").grab_focus()
	tooltip.call("_pin")
	tooltip.pinned.global_position = root.get_mouse_position() - tooltip.pinned.size / 2.0
	await process_frame
	await process_frame
	_check(tooltip.pinned.is_open() and hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(),
		"고정한 창이 마우스 아래의 적을 덮으면 정보와 범위를 거둠: " + hud.unit_label.text)
	tooltip.unpin()
	hud.action_button("attack").release_focus()
	await _hover_point(enemy_at + Vector2.ONE)
	await _threat_dwell()
	_check(hud.unit_label.text == units[2].get_display_name(), "고정을 풀고 마우스를 움직이면 다시 보임: " + hud.unit_label.text)
	battle.set_process(false)
	# 반사신경 칸을 고르는 동안에는 이동 입력이 호버까지 오지 않는다. 그사이 마우스가 떠났으면 그 자리를 따른다.
	actions.pending_reactor = units[1]
	actions.pending_kind = "reflex"
	actions.pending_cells = [units[1].cell + Vector2i(-1, 0)]
	actions.reaction_requested.emit("reflex", "호버 확인")
	await _hover_point(units[1].get_global_transform_with_canvas() * Vector2(0, units[1].floor_offset_y))
	_check(hud.unit_label.text == units[2].get_display_name(), "반사신경 배너가 이동 입력을 받음: " + hud.unit_label.text)
	battle.call("_update_turn_ui")
	_check(hud.unit_label.text == units[0].get_display_name() and battle.map._threat_overlays.is_empty(), "반사신경 중에 떠난 적의 정보와 범위는 화면을 갱신할 때 거둠: " + hud.unit_label.text)
	hud.hide_reaction()
	actions.resolve_reaction(false)
	battle.call("_update_turn_ui")
	await _hover_point(enemy_at)
	await _threat_dwell()
	# 행동 중에 움직이는 유닛이 바뀌어도 앞 유닛에서 띄운 범위를 남기지 않는다.
	_check(not battle.map._threat_overlays.is_empty(), "행동 전에는 적의 범위가 보임")
	actions.busy = true
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	_check(battle.map._threat_overlays.is_empty() and hud.unit_label.text == units[1].get_display_name(), "행동 중에 차례가 바뀌어도 범위를 거둠: " + hud.unit_label.text)
	actions.busy = false
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	await _hover_point(enemy_at + Vector2.ONE)
	await _threat_dwell()
	await _test_pinned_card()
	_check(not battle.threat_visible and _threat_marks() == only_first and battle.map.threat_counts.counts.is_empty(),
		"꺼진 상태에서도 적 칸에 마우스가 머물면 그 적의 범위만 보임")
	await _key(KEY_T)
	_check(_threat_marks() == only_first and battle.map.threat_counts.counts.is_empty(), "켠 채로 적에 올리면 그 적의 범위만 보임")
	await _hover_point(Vector2(-4000, -4000))
	_check(_shows_counts(both), "마우스가 적에서 떠나면 칸마다의 수로 돌아감")
	hud.unit_hovered.emit(units[3])
	_check(_shows_counts(both), "초상도 스치기만 하면 칸마다의 수 그대로")
	await _threat_dwell()
	_check(_threat_marks() == _expected_threat([units[3]]), "턴 순서 초상 위에 머물면 그 적의 범위만 보임")
	hud.unit_hovered.emit(null)
	_check(_shows_counts(both), "초상에서 떠나면 칸마다의 수로 돌아감")
	hud.unit_hovered.emit(units[3])
	await _threat_dwell()
	hud.call("_build_portraits", turns)
	_check(_shows_counts(both), "초상 버튼을 다시 만들면 낡은 초상 호버는 풀림")
	hud.unit_hovered.emit(units[0])
	await _threat_dwell()
	_check(_shows_counts(both), "아군 초상을 올려도 위협 표시는 바뀌지 않음")
	units[3].hit_points = 0
	battle.call("_update_turn_ui")
	_check(_shows_counts(_expected_counts([units[2]])), "쓰러진 적의 위협은 사라짐")
	units[3].hit_points = units[3].get_max_hit_points()
	battle.preparation.visible = true
	await _key(KEY_T)
	_check(battle.threat_visible, "정비 화면에서는 T를 무시")
	battle.preparation.visible = false
	await _key(KEY_T)
	_check(not battle.threat_visible and _shows_counts({}), "정비 화면을 닫고 T로 끔")
	_reset_units()


## 위협 범위 갱신은 행동 중(busy)에는 건너뛰고 행동이 끝나면 한 번 반영한다(#840).
func _test_threat_skipped_while_busy() -> void:
	print("TST _test_threat_skipped_while_busy %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	# 야만인은 이동력 6 + 근접 1이라 7칸까지 닿는다. 맵 맨 아랫줄이 남도록 (4, 1)에 둔다. 궁수는 맵 전체에 닿는다.
	units[2].cell = Vector2i(4, 1)
	units[3].cell = Vector2i(8, 2)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	await _key(KEY_T)
	var before: Dictionary[Vector2i, int] = battle.map.threat_counts.counts
	_check(not before.is_empty() and _shows_counts(_expected_counts([units[2], units[3]])), "위협 켬: 칸마다의 수 표시")
	actions.busy = true
	units[3].hit_points = 0
	battle.call("_update_turn_ui")
	_check(_shows_counts({}), "행동 중에는 칸마다의 수를 지우고 다시 계산하지 않음")
	await _key(KEY_T)
	await _key(KEY_T)
	_check(battle.threat_visible and _shows_counts({}), "행동 중에 T를 껐다 켜도 수가 나타나지 않음")
	actions.busy = false
	battle.call("_update_turn_ui")
	_check(_shows_counts(_expected_counts([units[2]])) and battle.map.threat_counts.counts != before,
		"행동이 끝나면 위협 범위를 갱신")
	# 바위 썰매의 이동 칸은 옮겨질 아군의 칸이므로, 시전자가 선 칸의 수만 센다.
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	# 야만인은 (4, 8)까지 닿고 전사가 선 (4, 9)에는 닿지 않는다.
	battle.set("movement_cells", [Vector2i(4, 8)] as Array[Vector2i])
	_check((battle.call("_threat_counts") as Dictionary).keys() == [Vector2i(4, 8)], "걸어갈 칸은 셈: " + str(battle.call("_threat_counts")))
	selection.set("_selected_action", "rock_sled")
	_check((battle.call("_threat_counts") as Dictionary).is_empty(), "다른 유닛을 옮길 칸은 세지 않음: " + str(battle.call("_threat_counts")))
	selection.reset()
	battle.call("_update_turn_ui")
	# 낭떠러지의 가린 둘레는 뛰거나 미는 동작을 고른 동안에만 비춘다.
	var hidden: Node2D = battle.map.pit_rims.get_node("Hidden") as Node2D
	_check(not hidden.visible, "평소에는 가린 낭떠러지 둘레를 비추지 않음")
	battle.call("_on_action_selected", "jump")
	_check(hidden.visible, "점프를 고르면 가린 낭떠러지 둘레를 비춤")
	selection.reset()
	battle.call("_update_turn_ui")
	_check(not hidden.visible, "점프를 그만두면 다시 감춤")
	# 전투 시작 전에는 갈 칸이 없으므로 적 전체의 공격 범위를 겹쳐 보인다.
	battle.waiting_for_start = true
	battle.call("_update_turn_ui")
	_check(battle.map.threat_counts.counts.is_empty() and _threat_marks() == _expected_threat([units[2]]),
		"전투 시작 전의 T는 적의 공격 범위를 보임")
	battle.waiting_for_start = false
	battle.call("_update_turn_ui")
	units[3].hit_points = units[3].get_max_hit_points()
	await _key(KEY_T)
	_reset_units()


## 반응을 UI 밖에서 직접 결정해도 열린 반응 창이 닫힌다(#840).
func _test_reaction_closed_by_direct_resolve() -> void:
	print("TST _test_reaction_closed_by_direct_resolve %d %s" % [Time.get_ticks_msec(), _digest()])
	actions.pending_reactor = units[1]
	actions.pending_kind = "opportunity"
	actions.reaction_requested.emit("opportunity", "직접 결정 확인")
	_check(hud.is_reaction_open(), "반응 창이 열림")
	_check(actions.resolve_reaction(false) and not hud.is_reaction_open(),
		"UI 밖에서 반응을 직접 결정하면 반응 창도 닫힘")
	actions.pending_kind = ""


func _test_group_keyboard() -> void:
	print("TST _test_group_keyboard %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var portraits: Dictionary = hud.get("_portraits")
	hud.end_button.grab_focus()
	await _tab()
	_check(turns.current_unit == units[1] and hud.end_button.has_focus(),
		"Tab은 묶음의 다음 아군을 고르고 UI 포커스를 옮기지 않음")
	await _tab(true)
	_check(turns.current_unit == units[0], "Shift+Tab은 묶음의 이전 아군으로 순환")
	units[0].spend_movement(2)
	units[0].spend_resource(CombatUnit.TurnResource.ACTION)
	hud.end_button.pressed.emit()
	var ended: Color = FramePixels.face((portraits[units[0]] as Button).get_theme_stylebox("normal"))
	_check(is_equal_approx(ended.r, ended.g) and is_equal_approx(ended.g, ended.b), "턴 종료한 초상은 회색")
	await _tab()
	_check(turns.current_unit == units[0] and not turns.is_turn_finished(units[0])
		and units[0].movement_left == 1 and units[0].action_left == 0,
		"Tab은 종료한 아군도 포함하며 자원 회복 없이 종료를 해제")
	var selected: StyleBox = (portraits[units[0]] as Button).get_theme_stylebox("normal")
	var grouped: StyleBox = (portraits[units[1]] as Button).get_theme_stylebox("normal")
	var outside: StyleBox = (portraits[units[2]] as Button).get_theme_stylebox("normal")
	_check(FramePixels.ring(selected) == CombatTurnHud.FOCUS_COLOR and FramePixels.ring(grouped) == CombatTurnHud.TEXT_PRIMARY,
		"조작 중 초상은 금색, 현재 묶음의 다른 초상은 밝은 테두리")
	_check(FramePixels.ring(outside) == CombatTurnHud.TEAM_ENEMY_COLOR
		and FramePixels.face(outside).r > FramePixels.face(outside).b, "묶음 밖 초상도 팀색 유지")
	units[1].is_stunned = true
	await _tab()
	_check(turns.current_unit == units[0], "Tab은 기절한 아군을 건너뜀")
	units[1].is_stunned = false
	actions.busy = true
	await _tab()
	_check(turns.current_unit == units[0], "이동·행동 연출 중 Tab 전환 잠금")
	actions.busy = false
	hud.reaction_dialog.popup_centered()
	await _tab()
	_check(turns.current_unit == units[0], "반응 확인 창 중 Tab 전환 잠금")
	hud.reaction_dialog.hide()
	hud.get_node("Result").show()
	await _tab()
	_check(turns.current_unit == units[0], "결과 창 중 Tab 전환 잠금")
	hud.get_node("Result").hide()
	turns.end_turn()
	turns.end_turn()
	var enemy: CombatUnit = turns.current_unit
	await _tab()
	_check(turns.current_unit == enemy and not enemy.is_ally, "적 턴 중 Tab 전환 잠금")
	_reset_units()


func _test_joined_group_hud() -> void:
	print("TST _test_joined_group_hud %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var desired: Array[CombatUnit] = [units[0], units[2], units[3], units[1]]
	ScriptedDice.arrange_turns(turns, units, desired)
	units[0].spend_movement(2)
	units[0].spend_resource(CombatUnit.TurnResource.ACTION)
	turns.end_turn()
	turns.end_turn()
	turns.end_turn()
	var portraits: Dictionary = hud.get("_portraits")
	var warrior: Button = portraits[units[0]]
	var archer: Button = portraits[units[1]]
	var pending: Control = warrior.get_node_or_null("PendingTurn") as Control
	_check(pending != null and pending.is_visible_in_tree()
		and turns.current_unit == units[1] and units[0].action_left == 1,
		"경계 묶음의 미시작 유닛은 직전 확정 때 채운 자원을 유지하고 모래시계 표시")
	await process_frame
	_check(warrior.global_position.x < archer.global_position.x,
		"경계의 앞 초상은 기존 위치에서 합쳐지는 중간 위치를 표시")
	await create_timer(0.4).timeout
	_check(warrior.global_position.x > archer.global_position.x
		and not warrior.get_global_rect().intersects(archer.get_global_rect()),
		"1초 미만에 경계 초상이 묶음 뒤로 이동하고 겹침 없이 종료")
	await _tab()
	_check(turns.current_unit == units[0] and units[0].movement_left == 3
		and units[0].action_left == 1 and pending != null and not pending.visible,
		"Tab 첫 조작에서 턴을 시작하고 모래시계 제거")
	units[0].spend_resource(CombatUnit.TurnResource.ACTION)
	turns.end_turn()
	await _tab()
	_check(turns.current_unit == units[0] and units[0].action_left == 0
		and pending != null and not pending.visible, "결합 묶음의 종료 취소는 턴을 다시 시작하지 않음")
	_reset_units()


func _test_incapacitated_portrait_join() -> void:
	print("TST _test_incapacitated_portrait_join %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var desired: Array[CombatUnit] = [units[0], units[2], units[1], units[3]]
	ScriptedDice.arrange_turns(turns, units, desired)
	await process_frame
	await process_frame
	var before: float = ((hud.get("_portraits") as Dictionary)[units[1]] as Button).global_position.x
	units[0].spend_movement(2)
	units[0].spend_resource(CombatUnit.TurnResource.ACTION)
	# 긴 프레임이 0.25초 이동을 관찰 사이에 끝내지 않도록 시계를 멈추고 Tween을 직접 진행한다.
	var time_scale: float = Engine.time_scale
	Engine.time_scale = 0.0
	actions.incapacitate(units[2])
	var portraits: Dictionary = hud.get("_portraits")
	_check(portraits.size() == 3 and not portraits.has(units[2])
		and turns.get_current_group() == [units[0], units[1]]
		and not turns.is_turn_started(units[1]), "전투 불능 초상은 즉시 빠지고 동료는 미시작 묶음에 합류")
	await process_frame
	await process_frame
	var archer: Button = portraits[units[1]]
	var tween: Tween = hud.get("_order_tween")
	var start: float = archer.global_position.x
	if tween != null and tween.is_valid():
		tween.custom_step(0.1)
	var middle: float = archer.global_position.x
	var first_panel: Control = hud.order_bar.get_child(0) as Control
	var next_panel: Control = hud.order_bar.get_child(1) as Control
	var point: Vector2 = Vector2((first_panel.get_global_rect().end.x
		+ next_panel.global_position.x) / 2.0, archer.get_global_rect().get_center().y)
	_check(archer.get_global_rect().has_point(point)
		and not first_panel.get_global_rect().has_point(point)
		and not next_panel.get_global_rect().has_point(point), "이동 중 초상은 묶음 사이의 빈틈을 지나감")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * point
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await process_frame
	_check(root.gui_get_hovered_control() == archer, "묶음 사이를 지나는 초상의 표시 영역이 포인터 입력을 받음")
	await _click(point)
	_check(turns.current_unit == units[1] and turns.is_turn_started(units[1])
		and units[0].movement_left == 1 and units[0].action_left == 0,
		"합류 이동 중 초상을 선택해도 첫 턴만 시작하고 동료 자원을 회복하지 않음")
	if tween != null and tween.is_valid():
		tween.custom_step(0.2)
	Engine.time_scale = time_scale
	_check(start <= before + 1.0 and start > middle and middle > archer.global_position.x
		and archer.get_parent() == (portraits[units[0]] as Button).get_parent()
		and not archer.get_global_rect().intersects((portraits[units[0]] as Button).get_global_rect()),
		"남은 초상은 즉시 새 위치로 뛰지 않고 0.25초 동안 합쳐져 겹침 없이 종료")
	units[2].show()
	_reset_units()


func _test_portrait_stage_reset() -> void:
	print("TST _test_portrait_stage_reset %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	await process_frame
	await process_frame
	actions.incapacitate(units[2])
	hud.begin_stage(2, 1)
	hud.refresh(turns, actions.has_available_action(turns.current_unit))
	await process_frame
	await process_frame
	var survivor: Button = (hud.get("_portraits") as Dictionary)[units[3]]
	var initial: Vector2 = survivor.global_position
	await create_timer(0.35).timeout
	_check(initial.is_equal_approx(survivor.global_position),
		"스테이지 초기화는 같은 유닛 순서여도 이전 장면에서 예약한 초상 이동을 재생하지 않음")
	units[2].show()
	hud.begin_stage(1, 1)
	_reset_units()


func _test_portrait_join_interrupted_by_order_change(wait_for_start: bool, remove_another: bool = false) -> void:
	print("TST _test_portrait_join_interrupted_by_order_change %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var desired: Array[CombatUnit] = [units[0], units[2], units[1], units[3]]
	ScriptedDice.arrange_turns(turns, units, desired)
	await process_frame
	await process_frame
	var previous: Vector2 = ((hud.get("_portraits") as Dictionary)[units[1]] as Button).global_position
	# 긴 프레임이 0.25초 이동을 관찰 사이에 끝내지 않도록 시계를 멈추고 Tween을 직접 진행한다.
	var time_scale: float = Engine.time_scale
	Engine.time_scale = 0.0
	actions.incapacitate(units[2])
	if wait_for_start:
		await process_frame
		await process_frame
		(hud.get("_order_tween") as Tween).custom_step(0.1)
		previous = ((hud.get("_portraits") as Dictionary)[units[1]] as Button).global_position
	var inserted: CombatUnit
	if remove_another:
		actions.incapacitate(units[3])
	else:
		inserted = CombatUnit.new()
		inserted.is_ally = true
		inserted.hit_points = inserted.get_max_hit_points()
		battle.get_node("Units").add_child(inserted)
		units.append(inserted)
		_check(turns.insert_before(inserted, units[0]), "초상 이동 중 새 유닛의 순서 삽입을 즉시 반영")
	await process_frame
	await process_frame
	var archer: Button = (hud.get("_portraits") as Dictionary)[units[1]]
	var tween: Tween = hud.get("_order_tween")
	var start: Vector2 = archer.global_position
	tween.custom_step(0.1)
	var middle: Vector2 = archer.global_position
	tween.custom_step(0.2)
	var destination: Vector2 = archer.global_position
	Engine.time_scale = time_scale
	_check(start.distance_to(destination) > middle.distance_to(destination)
		and middle.distance_to(destination) > 0.0
		and start.distance_to(previous) <= destination.distance_to(previous),
		"실행 중이거나 예약된 이동은 순서가 바뀌어도 마지막 표시 위치에서 이어 감: %s/%s" % [wait_for_start, remove_another])
	if inserted != null:
		turns.remove_unit(inserted)
		units.erase(inserted)
	hud.begin_stage(1, 1)
	if inserted != null:
		inserted.free()
	units[2].show()
	units[3].show()
	_reset_units()


func _test_boundary_incapacitated_portrait_join() -> void:
	print("TST _test_boundary_incapacitated_portrait_join %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var desired: Array[CombatUnit] = [units[0], units[2], units[1], units[3]]
	ScriptedDice.arrange_turns(turns, units, desired)
	turns.end_turn()
	turns.end_turn()
	await process_frame
	await process_frame
	actions.incapacitate(units[3])
	_check(turns.current_unit == units[1] and turns.get_current_group() == [units[1], units[0]],
		"마지막 적의 전투 불능은 라운드 경계의 앞 아군을 현재 묶음 뒤에 즉시 합류시킴")
	await process_frame
	await process_frame
	var archer: Button = (hud.get("_portraits") as Dictionary)[units[1]]
	var start: float = archer.global_position.x
	await create_timer(0.1).timeout
	var middle: float = archer.global_position.x
	await create_timer(0.2).timeout
	_check(start > middle and middle > archer.global_position.x,
		"경계의 앞 아군 위치가 먼저 예약돼도 다른 생존 초상도 기존 표시 위치에서 이동함")
	units[3].show()
	_reset_units()


func _test_skill_bar_keys() -> void:
	print("TST _test_skill_bar_keys %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].potions.assign(["healing_potion"])
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	root.gui_release_focus()
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var tooltip: PanelContainer = hud.get("_tooltip") as PanelContainer
	var timer: Timer = hud.get("_tooltip").get("_timer") as Timer
	var slots: Array[Button] = hud.get("_action_slots")
	var hotkey_slots: Array[Button] = hud.get("_hotkey_slots")
	var by_button: Dictionary[Button, String] = {}
	var expected: Array[Button] = []
	for action: String in CombatActionRules.NAMES:
		by_button[hud.get("_actions")[action]] = action
	for group: Array in CombatActionRules.GROUPS:
		for action: String in group:
			var button: Button = hud.get("_actions")[action]
			if button.is_visible_in_tree():
				expected.append(button)
	_check(slots == expected, "방향키 순서는 보이는 스킬 버튼의 왼쪽부터")
	_check(slots.map(func(button: Button) -> String: return by_button[button]) == ["attack", "sweep", "cross_slash", "battle_cry",
		"holy_veil", "steel_charge", "shove", "jump", "potion", "opportunity", "counter"], "전사 방향키 순서는 행동·보조 행동·반응 묶음 순")
	_check(hotkey_slots.map(func(button: Button) -> String: return by_button[button]) == ["attack", "sweep", "cross_slash", "battle_cry",
		"holy_veil", "steel_charge", "shove", "jump", "potion"], "#910: 숫자 키 1~9는 패시브·반응을 제외한 행동·보조 앞 9칸")
	# 패시브는 숫자 키와 방향키 목록 모두에서 제외된다.
	for passive_btn: Button in (hud.get("_passives") as Dictionary).values():
		_check(passive_btn not in hotkey_slots and passive_btn not in slots, "#910: 패시브 칸은 숫자 키 1~9에서 제외")
	var disabled_seen: int = 0
	var pressed_seen: int = 0
	# 숫자 키는 1~9뿐이다. 10번째 이후 보조 행동과 반응(기회 공격, 반격)은 방향키·D-pad로만 간다.
	for slot: int in range(mini(hotkey_slots.size(), 9)):
		var button: Button = hotkey_slots[slot]
		var action: String = by_button[button]
		var before: String = selection.selected_action
		await _key(KEY_1 + slot)
		# 포커스가 옮겨지지 않으면 설명 타이머가 돌지 않아 기다리지 않는다.
		if button.has_focus():
			await timer.timeout
			await process_frame
		_check(button.has_focus(true) and _shows_card(hud.get("_tooltip") as HoverTooltip, action),
			"숫자 키 %d는 %s에 보이는 포커스와 상세 설명을 줌" % [slot + 1, action])
		var reaction: bool = action in CombatActionRules.GROUPS[2]
		if button.disabled:
			disabled_seen += 1
			_check("지금 사용 불가" in hud.action_tooltip_text(action) and selection.selected_action == before,
				"비활성 버튼은 이유만 보이고 선택하지 않음: " + action)
		elif not reaction:
			pressed_seen += 1
			_check(selection.selected_action == action, "숫자 키는 활성 버튼을 선택: " + action)
		selection.finish_execution()
		battle.call("_update_turn_ui")
	_check(disabled_seen > 0 and pressed_seen > 1, "숫자 키 검사는 활성·비활성 버튼을 모두 포함")
	# AZERTY의 숫자 1 자리는 &를 보낸다. 자리로 고른다.
	await _key(KEY_AMPERSAND, KEY_1)
	_check(slots[0].has_focus(true), "숫자 키는 자판 배열과 관계없이 윗줄 자리로 고름")
	if slots.size() < 9:
		await _key(KEY_1 + slots.size())
		_check(slots[0].has_focus(), "빈 숫자 키는 포커스를 옮기지 않음")
	var jump: Button = hud.get("_actions")["jump"]
	var potion: Button = hud.get("_actions")["potion"]
	_check(potion in slots and potion.disabled and jump in slots and not jump.disabled,
		"입력 fixture: 물약은 비활성, 점프는 활성")
	slots[0].grab_focus()
	await _key(KEY_RIGHT)
	_check(slots[1].has_focus(), "오른쪽 방향키는 다음 스킬 버튼으로 이동")
	await _key(KEY_LEFT)
	await _key(KEY_LEFT)
	_check(slots[0].has_focus(), "왼쪽 방향키는 첫 버튼에서 멈춤")
	slots.back().grab_focus()
	await _joypad(JOY_BUTTON_DPAD_RIGHT)
	_check(slots.back().has_focus(), "D-pad 오른쪽은 마지막 버튼에서 멈춤")
	await _joypad(JOY_BUTTON_DPAD_LEFT)
	_check(slots[slots.size() - 2].has_focus(), "D-pad 왼쪽도 스킬 바 안에서 이동")
	jump.grab_focus()
	await _key(KEY_ENTER)
	_check(selection.selected_action == "jump", "Enter는 포커스된 스킬을 선택")
	selection.finish_execution()
	await _joypad(JOY_BUTTON_A)
	_check(selection.selected_action == "jump", "컨트롤러 확인 버튼은 포커스된 스킬을 선택")
	selection.finish_execution()
	potion.grab_focus()
	await _key(KEY_ENTER)
	await _joypad(JOY_BUTTON_A)
	_check(selection.selected_action == "attack", "비활성 버튼은 Enter·확인 버튼으로 선택되지 않음")
	jump.grab_focus()
	await _key(KEY_SPACE)
	_check(selection.selected_action == "attack", "Space는 포커스된 스킬을 누르지 않음")
	# Esc는 일시정지 메뉴를 연다(#286). 다시 누르면 닫는다.
	await _key(KEY_ESCAPE)
	var pause_menu: PauseMenu = battle.get("pause_menu") as PauseMenu
	_check(pause_menu.visible and paused, "Esc는 일시정지 메뉴를 엶")
	await _key(KEY_ESCAPE)
	_check(not pause_menu.visible and not paused and selection.selected_action == "attack"
		and turns.current_unit == units[0], "Esc는 스킬 선택과 조작 유닛을 바꾸지 않음")
	await _tab()
	_check(turns.current_unit == units[1], "스킬 버튼 포커스 중에도 Tab은 아군 전환")
	await _tab()
	root.gui_release_focus()
	await _key(KEY_RIGHT)
	_check(slots[0].has_focus(true) and selection.selected_action == "attack",
		"포커스가 없으면 방향키는 첫 스킬 버튼에 포커스만 줌")
	root.gui_release_focus()
	await _joypad(JOY_BUTTON_DPAD_LEFT)
	_check(slots[0].has_focus(true), "포커스가 없으면 D-pad도 스킬 바로 진입")
	var lock: Callable = func(state: String, locked: bool) -> void:
		match state:
			"reaction":
				if locked:
					hud.reaction_dialog.popup_centered()
				else:
					hud.reaction_dialog.hide()
			"result":
				hud.get_node("Result").visible = locked
			"preparation":
				(battle.get("preparation") as Control).visible = locked
			"busy":
				actions.busy = locked
	for state: String in ["reaction", "result", "preparation", "busy"]:
		root.gui_release_focus()
		lock.call(state, true)
		# 반응 창은 키를 먼저 가져갈 수 있어 잠금 조건도 직접 확인한다.
		_check(not battle.call("_ally_input_open"), "아군 키 입력 잠금: " + state)
		await _key(KEY_3)
		await _key(KEY_RIGHT)
		_check(root.gui_get_focus_owner() == null and selection.selected_action == "attack",
			"잠긴 화면에서 숫자 키·방향키는 스킬을 고르지 않음: " + state)
		lock.call(state, false)
	turns.end_turn()
	turns.end_turn()
	_check(not turns.current_unit.is_ally, "입력 fixture: 적 턴")
	battle.call("_update_turn_ui")
	root.gui_release_focus()
	await _key(KEY_1)
	await _key(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == null and selection.selected_action == "attack",
		"적 턴에 숫자 키·방향키는 스킬을 고르지 않음")
	units[0].potions.clear()
	_reset_units()
	battle.call("_update_turn_ui")


func _key(keycode: Key, physical: Key = keycode) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = physical
	await _press(event)


func _joypad(button: JoyButton) -> void:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	await _press(event)


func _press(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate() as InputEvent
	event.set("pressed", false)
	Input.parse_input_event(event)
	await process_frame


func _tab(backwards: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_TAB
	event.shift_pressed = backwards
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate() as InputEventKey
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame


func _test_order_bar_input() -> void:
	print("TST _test_order_bar_input %d %s" % [Time.get_ticks_msec(), _digest()])
	# #618: 바가 F.x − 65에서 끝나 640 폭에서는 초상 4개가 바를 채운다. 빈 영역이 생기는 넓은 창(논리 폭 1147)에서 검사한다.
	root.size = Vector2i(3440, 1080)
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame
	var scroll: ScrollContainer = hud.get_node("OrderScroll") as ScrollContainer
	var last_panel: Control = hud.order_bar.get_child(-1) as Control
	var panel_end: float = last_panel.get_global_rect().end.x
	var camera: Camera2D = battle.get_node("Camera") as Camera2D
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var original: Vector2 = camera.position
	var destination: Vector2i = Vector2i(4, 3)
	# 플랫폼 글꼴에 따라 초상 너비가 달라지므로 실제 빈 영역을 사용한다.
	var point: Vector2 = Vector2((panel_end + scroll.get_global_rect().end.x) / 2.0,
		hud.order_bar.get_global_rect().get_center().y)
	camera.position = map.map_to_local(destination) + (root.get_visible_rect().size / 2.0 - point) / camera.zoom - camera.offset
	camera.force_update_scroll()
	point = map.get_global_transform_with_canvas() * map.map_to_local(destination)
	_check(hud.order_bar.get_global_rect().has_point(point) and point.x > panel_end,
		"클릭 통과 재현 조건: 실제 초상 영역 밖의 턴 순서 바 아래 빈 칸")
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == Vector2i(-1, -1) and units[0].cell == destination,
		"턴 순서 바의 빈 영역 우클릭은 이동 미리보기·확정으로 통과")
	var portraits: Dictionary = hud.get("_portraits")
	await _click((portraits[units[1]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[1] and units[0].movement_left == 2,
		"빈 영역을 통과시켜도 자식 초상 클릭은 조작 전환만 수행")
	destination = Vector2i(1, 0)
	point = Vector2(80, 140)
	# #624: 초상으로 바뀐 행동 유닛을 카메라가 따라가는 중이라, 손 조작으로 멈춘 뒤 화면 원점을 직접 놓는다.
	camera.pan(Vector2.ZERO)
	camera.position = map.map_to_local(destination) + (root.get_visible_rect().size / 2.0 - point) / camera.zoom - camera.offset
	camera.force_update_scroll()
	point = map.get_global_transform_with_canvas() * map.map_to_local(destination)
	_check(not hud.has_node("ActionHelp") and Rect2(8, 88, 152, 158).has_point(point)
		and actions.can_move(units[1], destination), "설명 패널 입력 검사: 아래에 이동 가능한 칸을 배치")
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == Vector2i(-1, -1) and units[1].cell == destination,
		"제거한 설명 패널 자리는 월드 입력을 가로막지 않음")
	camera.position = original
	camera.force_update_scroll()
	root.size = Vector2i(1280, 720)
	await process_frame


func _test_transparent_order_input() -> void:
	print("TST _test_transparent_order_input %d %s" % [Time.get_ticks_msec(), _digest()])
	for window_size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		root.size = window_size
		_reset_units()
		units[0].cell = Vector2i(0, 0)
		units[1].cell = Vector2i(8, 9)
		units[2].cell = Vector2i(1, 0)
		units[3].cell = Vector2i(9, 9)
		units[2].reaction_left = 0
		battle.call("_update_turn_ui")
		# 처음 배율 2배(#1119)에서는 맵 위 끝이 화면 밖이라, 유닛이 투명한 턴 순서 바 옆 자리에 오게 화면을 올린다.
		(battle.get_node("Camera") as CombatCamera).pan(Vector2(0, -60))
		await process_frame
		await process_frame
		var enemy_point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
		await _hover_point(enemy_point)
		await _threat_dwell()
		_check(hud.unit_label.text == units[2].get_display_name(), "턴 순서 초상 옆의 빈 자리에서도 유닛이 잡힘: %s" % window_size)
		await _click(enemy_point)
		_check((battle.get("selection") as CombatSelection).preview_target == units[2]
			and units[0].action_left == 1, "상단 유닛 몸통 클릭은 공격 미리보기: %s" % window_size)
		await _click(enemy_point + Vector2(40, 0))
		_check((battle.get("selection") as CombatSelection).preview_target == null,
			"빈 영역 좌클릭은 공격 선택 취소: %s" % window_size)
		await _click(enemy_point)
		actions.dice = ScriptedDice.new([15, 2], ScriptedDice.attack_sides(units[0]) + ScriptedDice.damage_sides(units[0]))
		await _click(enemy_point)
		_check(units[0].action_left == 0 and units[2].hit_points == 10,
			"상단 유닛 몸통 두 번째 클릭은 공격 확정: %s" % window_size)
	root.size = Vector2i(1280, 720)
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame


## #393: 확대·이동 뒤에도 클릭·미리보기·피해 팝업이 같은 맵 위치에 맞고, 화면 원점은 정수 논리 px에 남는다.
func _test_camera() -> void:
	print("TST _test_camera %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	for window_size: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
		root.size = window_size
		_reset_units()
		units[0].cell = Vector2i(4, 4)
		units[1].cell = Vector2i(0, 0)
		units[2].cell = Vector2i(6, 3)
		units[3].cell = Vector2i(9, 9)
		units[2].reaction_left = 0
		battle.call("_update_turn_ui")
		camera.reset()
		await process_frame
		var home: Vector2 = camera.position
		var cell_point: Callable = func(cell: Vector2i) -> Vector2:
			return map.get_global_transform_with_canvas() * map.map_to_local(cell)
		# #618: 처음 화면과 C 되돌리기는 맵 가운데를 기준점 F(화면 가운데에서 위로 20)에 둔다.
		var map_center: Callable = func() -> Vector2:
			var last: Vector2 = Vector2(map.get_used_rect().size - Vector2i.ONE)
			var origin: Vector2 = map.map_to_local(Vector2i.ZERO)
			var point: Vector2 = origin + (map.map_to_local(Vector2i.RIGHT) - origin) * last.x / 2.0 \
				+ (map.map_to_local(Vector2i.DOWN) - origin) * last.y / 2.0
			return map.get_global_transform_with_canvas() * point
		var focus: Vector2 = root.get_visible_rect().size / 2.0 - Vector2(0, 20)
		_check((map_center.call() as Vector2).distance_to(focus) <= 1.0,
			"처음 화면은 맵 가운데를 기준점 F(화면 가운데에서 위로 20)에 둠: %s / %s" % [map_center.call(), focus])
		var anchor: Vector2 = cell_point.call(Vector2i(5, 4))
		var portraits: Dictionary = hud.get("_portraits")
		await _wheel((portraits[units[0]] as Button).get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_UP)
		await _wheel((hud.get_node("CombatLog") as Control).get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_UP)
		_check(camera.zoom == Vector2(2, 2), "턴 순서 바 초상·전투 로그 위의 휠은 맵을 확대하지 않음: %s" % window_size)
		# 전투 로그는 마우스를 올리면 펼쳐지므로(#962) 포인터를 맵으로 옮긴 뒤 자리를 잰다.
		await _hover_point(anchor)
		var hud_rects: Array = ["TopLeftBadge", "OrderScroll", "UnitDetails/UnitPanel", "CombatLog", "Skills", "EndTurn"].map(
			func(path: String) -> Rect2: return (hud.get_node(path) as Control).get_global_rect())
		_check(_camera_snapped(camera), "처음 화면의 원점은 정수 논리 px: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_UP)
		_check(camera.zoom == Vector2(3, 3) and (cell_point.call(Vector2i(5, 4)) as Vector2).distance_to(anchor) <= 1.0
			and _camera_snapped(camera), "휠 위는 포인터 아래 칸을 그대로 둔 채 3배: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_UP)
		_check(camera.zoom == Vector2(4, 4) and (cell_point.call(Vector2i(5, 4)) as Vector2).distance_to(anchor) <= 1.0
			and _camera_snapped(camera), "휠 위 두 번째는 포인터 아래 칸을 그대로 둔 채 4배: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_UP)
		_check(camera.zoom == Vector2(4, 4), "4배보다 더 확대하지 않음: %s" % window_size)
		var delta: Vector2 = Vector2(13.5, -7.25)
		await _drag(anchor, delta)
		_check((cell_point.call(Vector2i(5, 4)) as Vector2).distance_to(anchor + delta) <= 1.0 and _camera_snapped(camera),
			"가운데 버튼 드래그는 맵을 포인터와 함께 옮기고 원점을 정수 px에 맞춤: %s" % window_size)
		var destination: Vector2i = Vector2i(4, 5)
		await _click(cell_point.call(destination), MOUSE_BUTTON_RIGHT)
		_check(selection.preview_cell == destination and units[0].cell == Vector2i(4, 4),
			"4배 확대·이동 뒤 우클릭은 포인터 아래 칸의 이동 미리보기: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_DOWN)
		_check(camera.zoom == Vector2(3, 3) and _camera_snapped(camera),
			"휠 아래로 4배에서 3배로 한 단계 축소: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_DOWN)
		_check(camera.zoom == Vector2(2, 2) and _camera_snapped(camera),
			"휠 아래로 3배에서 2배로 한 단계 축소: %s" % window_size)
		selection.clear_preview()
		await _click(cell_point.call(destination), MOUSE_BUTTON_RIGHT)
		_check(selection.preview_cell == destination and units[0].cell == Vector2i(4, 4),
			"확대·이동 뒤 우클릭은 포인터 아래 칸의 이동 미리보기: %s" % window_size)
		var enemy_point: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
		await _click(enemy_point)
		_check(selection.preview_target == units[2] and units[2].is_previewed,
			"확대·이동 뒤 적 칸 좌클릭은 공격 미리보기: %s" % window_size)
		var saved_props: Array[CombatGrid.Prop] = actions.grid.props.duplicate()
		actions.grid.props.clear()
		var crate: CombatGrid.Prop = actions.create_prop(Vector2i(3, 5), "crate")
		battle.call("_on_action_selected", "attack")
		await _click(map.get_global_transform_with_canvas() * map.map_to_surface(crate.cell))
		_check(selection.preview_prop == crate and crate.hit_points == 6,
			"확대·이동 뒤 상자 칸 좌클릭은 상자 미리보기: %s" % window_size)
		actions.grid.props.clear()
		var rock: CombatGrid.Prop = actions.create_prop(Vector2i(3, 5), "rock")
		battle.call("_update_turn_ui")
		await _click(map.get_global_transform_with_canvas() * map.map_to_surface(rock.cell))
		_check(selection.preview_prop == rock and rock.cell == Vector2i(3, 5),
			"확대·이동 뒤 바위 칸 좌클릭은 바위 미리보기: %s" % window_size)
		_check(["TopLeftBadge", "OrderScroll", "UnitDetails/UnitPanel", "CombatLog", "Skills", "EndTurn"].map(
			func(path: String) -> Rect2: return (hud.get_node(path) as Control).get_global_rect()) == hud_rects,
			"확대·이동해도 HUD는 같은 화면 자리: %s" % window_size)
		actions.grid.props.assign(saved_props)
		selection.clear_preview()
		await _click(enemy_point)
		var popup: CombatPopup = (battle.get("presentation") as CombatPresentation).show_feedback(units[2], "-3", hud.feedback_obstacles())
		var popup_rect: Rect2 = popup.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, popup.size)
		var popup_anchor: Vector2 = units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y + units[2].get_status_label_y())
		_check(popup_rect.size.y >= 2.0 * popup.size.y - 1.0 and popup_rect.get_center().distance_to(popup_anchor) <= 64.0,
			"피해 팝업은 확대한 맵의 대상 위에 2배로 뜸: %s" % window_size)
		popup.free()
		var before: Vector2 = cell_point.call(Vector2i(5, 4))
		var panel: Vector2 = (hud.get_node("UnitDetails") as Control).get_global_rect().get_center()
		await _drag(anchor, panel - anchor)
		_check((cell_point.call(Vector2i(5, 4)) as Vector2).distance_to(before) > 100.0,
			"HUD 위로 끌어 놓아도 드래그가 이어짐: %s" % window_size)
		await _drag(anchor, Vector2(4000, 3000))
		var visible: Rect2 = root.get_visible_rect()
		_check(_camera_snapped(camera) and map.get_used_cells().any(func(cell: Vector2i) -> bool:
			return visible.has_point(cell_point.call(cell))), "맵을 멀리 끌어도 칸이 화면에 남음: %s" % window_size)
		await _key(KEY_C)
		_check(camera.zoom == Vector2(2, 2) and camera.position == home, "C는 처음 배율(2배) 가운데로 되돌림: %s" % window_size)
		_check((map_center.call() as Vector2).distance_to(focus) <= 1.0,
			"C로 되돌린 맵 가운데는 기준점 F에 옴: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_DOWN)
		_check(camera.zoom == Vector2(1.5, 1.5) and _camera_snapped(camera), "휠 아래로 2배에서 1.5배로 축소: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_DOWN)
		_check(camera.zoom == Vector2.ONE and _camera_snapped(camera), "휠 아래로 1.5배에서 1배로 축소: %s" % window_size)
		await _wheel(anchor, MOUSE_BUTTON_WHEEL_DOWN)
		_check(camera.zoom == Vector2.ONE, "1배보다 축소하지 않음: %s" % window_size)
		await _key(KEY_C)
		# 실제 기기처럼 창 입력(Input.parse_input_event)으로 넣는다. 엔진이 두 번 보내도 한 번만 움직인다.
		var points: Vector2 = root.get_final_transform().get_scale()
		var travelled: Vector2 = Vector2.ZERO
		# 두 손가락으로 민 뒤 관성이 잦아든다. 1포인트보다 작은 이동도 잃지 않는다.
		for amount: float in [3.0, 11.0, 24.0, 24.0, 24.0, 17.0, 9.0, 4.0, 2.0, 1.0, 0.5, 0.5]:
			await _pan_gesture(anchor, Vector2(amount, 0.0))
			travelled.x += amount / points.x
		_check(((camera.position - home) * camera.zoom.x).distance_to(travelled) <= 1.0 and _camera_snapped(camera),
			"트랙패드 두 손가락은 맵을 손가락과 같은 거리만큼 옮김: %s / %s, %s" % [
				(camera.position - home) * camera.zoom.x, travelled, window_size])
		var panned: Vector2 = camera.position
		await _hover_point((hud.get_node("CombatLog") as Control).get_global_rect().get_center())
		await _pan_gesture((hud.get_node("CombatLog") as Control).get_global_rect().get_center(), Vector2(40.0, 0.0))
		_check(camera.position == panned, "전투 로그 위의 트랙패드 이동은 맵을 옮기지 않음: %s" % window_size)
		await _hover_point(anchor)
		await _key(KEY_C)
	await _test_camera_zoom_input(camera)
	await _test_map_left_drag(camera, map, selection)
	var start: Vector2 = camera.position
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	# 짧은 프레임에서도 반 논리 px 이상 움직이도록 0.1초를 기다린다.
	var pressed_at: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - pressed_at < 100:
		await process_frame
	key = key.duplicate() as InputEventKey
	key.pressed = false
	Input.parse_input_event(key)
	await process_frame
	_check(camera.position.x > start.x and camera.position.y == start.y and _camera_snapped(camera),
		"D를 누르고 있으면 맵이 오른쪽을 보도록 이동")
	# 2560×1080은 논리 폭이 홀수라 화면 가운데가 0.5 논리 px다.
	root.size = Vector2i(2560, 1080)
	await process_frame
	await process_frame
	_check(_camera_snapped(camera), "창 크기가 바뀌면 화면 원점을 다시 정수 px에 맞춤")
	root.size = Vector2i(1280, 720)
	camera.reset()
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## #393: 3배로 확대·이동해도 가린 유닛의 윤곽은 유닛 그림과 같은 맵 자리에 3배로 그리고, 윤곽 클릭은 앞 바위가 아닌 그 유닛을 고른다.
## HP 막대는 유닛 _draw가 유닛 캔버스에 그리므로 유닛 캔버스가 3배인지로 확인한다(headless에서는 픽셀을 읽지 않는다).
func _test_zoomed_occlusion() -> void:
	print("TST _test_zoomed_occlusion %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var enemy: CombatUnit = units[2]
	_reset_units()
	units[0].cell = Vector2i(2, 3)
	units[1].cell = Vector2i(0, 0)
	enemy.cell = Vector2i(5, 3)
	units[3].cell = Vector2i(9, 9)
	root.size = Vector2i(1280, 720)
	var saved_props: Array[CombatGrid.Prop] = actions.grid.props.duplicate()
	var saved_heights: Dictionary = actions.grid.heights.duplicate()
	actions.grid.props.clear()
	# 지형 가림 검사(combat_actions_test)의 바위 배치: 한 칸 높은 앞 칸 위의 바위.
	actions.grid.heights[Vector2i(6, 4)] = 1
	map.build_grid(actions.grid, battle.stages[0].tile_set, battle.stages[0])
	var rock: CombatGrid.Prop = actions.create_prop(Vector2i(6, 4), "rock")
	battle.call("_update_turn_ui")
	camera.reset()
	await process_frame
	var hidden_local: Vector2 = map.map_to_surface(enemy.cell) + Vector2(0, 4)
	var silhouette: Sprite2D = enemy.get("_silhouette") as Sprite2D
	var sprite: AnimatedSprite2D = enemy.get("_sprite") as AnimatedSprite2D
	_check(enemy.is_occluded and silhouette.visible
		and map.contains_surface(enemy.cell, hidden_local) and map.prop_at_point(hidden_local) == rock,
		"확대 검사 fixture: 바위 뒤 적은 윤곽 표시, 바위 칸과 겹치는 적 칸 마름모 지점이 있음")
	var anchor: Vector2 = map.get_global_transform_with_canvas() * hidden_local
	await _wheel(anchor, MOUSE_BUTTON_WHEEL_UP)
	await _drag(anchor, Vector2(-37, 21))
	battle.call("_update_turn_ui")
	await process_frame
	var body: Vector2 = map.get_global_transform_with_canvas() * hidden_local
	_check(camera.zoom == Vector2(3, 3) and enemy.is_occluded and silhouette.visible
		and silhouette.get_global_transform_with_canvas().is_equal_approx(sprite.get_global_transform_with_canvas())
		and silhouette.get_global_transform_with_canvas().get_scale().is_equal_approx(sprite.scale * 3.0),
		"3배 확대·이동 뒤에도 가린 유닛 윤곽은 유닛 그림과 같은 자리·같은 3배 크기")
	_check(enemy.get_global_transform_with_canvas().get_scale().is_equal_approx(Vector2(3, 3)),
		"HP 막대를 그리는 유닛 캔버스도 맵과 함께 3배")
	await _click(body)
	_check(selection.preview_target == enemy and selection.preview_prop == null,
		"3배 확대·이동 뒤 가린 유닛 칸 좌클릭은 바위가 아닌 유닛의 공격 미리보기")
	selection.clear_preview()
	actions.grid.props.assign(saved_props)
	actions.grid.heights = saved_heights
	map.build_grid(actions.grid, battle.stages[0].tile_set, battle.stages[0])
	camera.reset()
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## #393: 적 턴에도 드래그·WASD로 맵을 옮기고 적 턴은 끝까지 진행한다. Space 가속 중에도 WASD는 실제 시간 기준 속도다.
func _test_camera_during_enemy_turn() -> void:
	print("TST _test_camera_during_enemy_turn %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var saved_dice: CombatDice = actions.dice
	var saved_cells: Array = units.map(func(unit: CombatUnit) -> Vector2i: return unit.cell)
	actions.dice = CombatDice.new()
	actions.dice.seed = 393
	_reset_units()
	# 적이 닿지 못하는 거리라 공격·반응 확인 창 없이 이동만 한다.
	units[0].cell = Vector2i(0, 0)
	units[1].cell = Vector2i(1, 0)
	units[2].cell = Vector2i(8, 9)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	camera.reset()
	turns.end_turn()
	turns.end_turn()
	battle.set_process(true)
	await process_frame
	await process_frame
	_check(battle.get("_enemy_turn_running") and turns.current_unit == units[2], "카메라 검사 fixture: 첫 적의 턴 진행 중")
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	Input.parse_input_event(space)
	# 첫 적의 턴은 4배 가속에서 실제 약 0.26초라 다른 조작보다 먼저 잰다.
	# 가속이 걸린 다음 프레임부터 D를 눌러 time_scale이 바뀌는 프레임을 재지 않는다.
	await process_frame
	await process_frame
	# #624: 이 검사는 WASD 속도만 잰다. 적 턴이 시작하며 돈 따라가기는 손 조작(C 키)으로 멈추고 가운데에서 잰다.
	camera.reset()
	var start: Vector2 = camera.position
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	var pressed_at: int = Time.get_ticks_usec()
	var slowest: float = INF
	# 다음 적으로 넘어가는 프레임은 time_scale이 1이라 첫 적의 턴 안에서만 잰다.
	while Time.get_ticks_usec() - pressed_at < 100000:
		await process_frame
		if turns.current_unit != units[2]:
			break
		slowest = minf(slowest, Engine.time_scale)
	# 뗀 키는 다음 프레임에 반영되어 그 프레임은 움직이지 않으므로 떼기 전까지의 시간으로 잰다.
	var expected: float = CombatCamera.PAN_SPEED * (Time.get_ticks_usec() - pressed_at) / 1000000.0 / camera.zoom.x
	key = key.duplicate() as InputEventKey
	key.pressed = false
	Input.parse_input_event(key)
	await process_frame
	space = space.duplicate() as InputEventKey
	space.pressed = false
	Input.parse_input_event(space)
	await process_frame
	var moved: float = camera.position.x - start.x
	_check(slowest != INF and slowest > 1.0, "Space를 누르는 동안 첫 적의 턴 가속: 최소 time_scale %s" % slowest)
	# time_scale에 끌려가면 4배(ENEMY_FAST_SPEED)로 움직인다.
	_check(camera.position.y == start.y and moved >= expected * 0.5 and moved <= expected * 1.5,
		"Space 가속 중에도 WASD는 실제 시간 기준 속도: %.1f px, 기대 %.1f px" % [moved, expected])
	_check(not turns.current_unit.is_ally, "드래그 검사 fixture: 아직 적 차례")
	var anchor: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(5, 4))
	var delta: Vector2 = Vector2(31, -17)
	await _drag(anchor, delta)
	_check((map.get_global_transform_with_canvas() * map.map_to_local(Vector2i(5, 4))).distance_to(anchor + delta) <= 1.0,
		"적 턴에도 가운데 버튼 드래그로 맵을 옮김")
	var waited: float = 0.0
	while (battle.get("_enemy_turn_running") or not turns.current_unit.is_ally) and waited < 10.0:
		await create_timer(0.05).timeout
		waited += 0.05
	_check(turns.current_unit.is_ally and not battle.get("_enemy_turn_running")
		and units[2].cell != Vector2i(8, 9) and units[3].cell != Vector2i(9, 9)
		and units[0].cell == Vector2i(0, 0) and selection.preview_cell == Vector2i(-1, -1),
		"카메라를 옮겨도 적 턴은 끝까지 진행하고 아군 차례로 돌아옴")
	battle.set_process(false)
	Engine.time_scale = 1.0
	actions.dice = saved_dice
	for index: int in range(units.size()):
		units[index].cell = saved_cells[index]
	camera.reset()
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## #840: 적 턴이 끝나 다음 차례로 넘어가는 프레임에 화면 갱신(_update_turn_ui)은 한 번만 돈다.
func _test_enemy_turn_single_ui_update() -> void:
	print("TST _test_enemy_turn_single_ui_update %d %s" % [Time.get_ticks_msec(), _digest()])
	_check(battle.has_signal("turn_ui_updated"), "battle은 화면 갱신마다 turn_ui_updated를 알림")
	if not battle.has_signal("turn_ui_updated"):
		return
	var saved_dice: CombatDice = actions.dice
	var saved_cells: Array = units.map(func(unit: CombatUnit) -> Vector2i: return unit.cell)
	actions.dice = CombatDice.new()
	actions.dice.seed = 840
	_reset_units()
	units[0].cell = Vector2i(0, 0)
	units[1].cell = Vector2i(1, 0)
	units[2].cell = Vector2i(8, 9)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	turns.end_turn()
	turns.end_turn()
	var in_frame: Array[int] = [0]
	var most: Array[int] = [0]
	var total: Array[int] = [0]
	var count_update: Callable = func() -> void:
		in_frame[0] += 1
		total[0] += 1
		most[0] = maxi(most[0], in_frame[0])
	var reset_frame: Callable = func() -> void: in_frame[0] = 0
	battle.connect("turn_ui_updated", count_update)
	process_frame.connect(reset_frame)
	battle.set_process(true)
	var waited: float = 0.0
	await process_frame
	while (battle.get("_enemy_turn_running") or not turns.current_unit.is_ally) and waited < 10.0:
		await create_timer(0.05).timeout
		waited += 0.05
	await process_frame
	battle.set_process(false)
	battle.disconnect("turn_ui_updated", count_update)
	process_frame.disconnect(reset_frame)
	_check(turns.current_unit.is_ally and total[0] > 0, "적 턴이 끝나 아군 차례로 돌아옴: 갱신 %d회" % total[0])
	_check(most[0] == 1, "한 프레임의 화면 갱신은 한 번이다: 최대 %d회" % most[0])
	_check(turns.current_unit.is_selected and battle.get("_turn_tile_unit") == turns.current_unit
		and hud.round_label.text.begins_with(tr("라운드 %d") % turns.round_number),
		"갱신을 묶어도 마지막 상태는 같다: 선택·발밑 표시·라운드 문구")
	Engine.time_scale = 1.0
	actions.dice = saved_dice
	for index: int in range(units.size()):
		units[index].cell = saved_cells[index]
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## #840: 스킬 바 설명 본문은 갱신 때 만들지 않고 호버·포커스·action_tooltip_text 때 만든다. 낡으면 한 번만 다시 만든다.
func _test_action_tooltip_lazy() -> void:
	print("TST _test_action_tooltip_lazy %d %s" % [Time.get_ticks_msec(), _digest()])
	var saved_cells: Array = units.map(func(unit: CombatUnit) -> Vector2i: return unit.cell)
	_reset_units()
	units[0].cell = Vector2i(1, 1)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(2, 1)
	units[3].cell = Vector2i(9, 9)
	turns.select_unit(units[0])
	battle.call("_update_turn_ui")
	var buttons: Dictionary = hud.get("_actions")
	var attack: Button = buttons["attack"] as Button
	_check(attack.visible and attack.tooltip_text == CombatActionRules.NAMES["attack"],
		"갱신 직후 스킬 버튼 설명은 이름만 두고 본문을 만들지 않음: " + attack.tooltip_text)
	# 고른 동작이 없을 때는 호버가 맵에 외곽선을 그리므로 그 뜻을 끝에 덧붙인다(대각 이동 문서 1-7).
	var expected: String = (CombatActionRules.NAMES["attack"] + "\n" + hud.action_details(actions, units[0], "attack")
		+ "\n맵의 주황 선은 이동한 뒤에 닿는 거리입니다.")
	_check(hud.action_tooltip_text("attack") == expected and attack.tooltip_text == expected,
		"action_tooltip_text는 이름 + action_details + 외곽선 안내를 만들어 둠: " + hud.action_tooltip_text("attack"))
	_check(hud.action_tooltip_text("attack") == expected and (buttons["shove"] as Button).tooltip_text == CombatActionRules.NAMES["shove"],
		"한 번 만든 설명은 그대로 쓰고 읽지 않은 버튼은 만들지 않음")
	await _hover(attack)
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	_check(tooltip.visible and _shows_card(tooltip, "attack"), "호버 0.5초 뒤 설명 창이 뜸: " + tooltip.shown_text())
	# 떠 있는 동안 자원을 쓰고 갱신하면 다음 프레임 설명이 새 이유로 바뀐다.
	_check("지금 사용 불가" not in tooltip.shown_text(), "자원이 있을 때 설명에 사용 불가 이유가 없음")
	units[0].action_left = 0
	battle.call("_update_turn_ui")
	_check(attack.tooltip_text == CombatActionRules.NAMES["attack"], "갱신하면 설명이 낡은 표시로 돌아옴")
	await process_frame
	await process_frame
	_check(tooltip.visible and "지금 사용 불가: 행동을 이미 씀" in tooltip.shown_text(),
		"떠 있는 설명은 갱신 뒤 새 이유로 바뀜")
	await _hover(hud.end_button)
	for index: int in range(units.size()):
		units[index].cell = saved_cells[index]
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## 집기는 손가락을 따라 부드럽게 확대하고, 멈추면 확대 단계에 맞춘다. 휠은 기기가 값을 어떻게 나눠 주든 한 칸에 한 단계다.
func _test_camera_zoom_input(camera: CombatCamera) -> void:
	print("TST _test_camera_zoom_input %d %s" % [Time.get_ticks_msec(), _digest()])
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	camera.set_process(false)
	camera.reset()
	await process_frame
	var cell: Vector2i = Vector2i(5, 4)
	var anchor: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(cell)
	await _hover_point(anchor)
	for step: int in range(10):
		await _magnify_gesture(anchor, 1.03)
	var pinched: float = pow(1.03, 10)
	_check(is_equal_approx(camera.zoom.x, 2.0 * pinched), "집는 동안 손가락 배율 그대로 확대: %s / %s" % [camera.zoom.x, 2.0 * pinched])
	_check((map.get_global_transform_with_canvas() * map.map_to_local(cell)).distance_to(anchor) <= 1.5,
		"집는 동안 포인터 아래 칸을 그대로 둠")
	camera.call("_advance_zoom", CombatCamera.PINCH_END / 2.0)
	_check(is_equal_approx(camera.zoom.x, 2.0 * pinched), "손을 떼기 전에는 단계로 끌려가지 않음")
	var last: float = camera.zoom.x
	var steady: bool = true
	for frame: int in range(60):
		camera.call("_advance_zoom", 1.0 / 60.0)
		steady = steady and camera.zoom.x >= last
		last = camera.zoom.x
	_check(steady and camera.zoom == Vector2(3, 3) and _camera_snapped(camera), "손을 떼면 3배로 이어서 맞춤: %s" % camera.zoom)
	_check((map.get_global_transform_with_canvas() * map.map_to_local(cell)).distance_to(anchor) <= 1.5,
		"단계에 맞춘 뒤에도 포인터 아래 칸을 그대로 둠")
	for sample: Array in [[1.03, 3.0, "살짝 집은 것은 제자리"], [1.12, 4.0, "짧게 벌려도 한 단계 확대"], [1.0 / 1.12, 3.0, "짧게 오므려도 한 단계 축소"],
			[3.0, 4.0, "4배를 넘지 않음"], [0.05, 1.0, "1배보다 줄지 않음"]]:
		await _magnify_gesture(anchor, sample[0])
		for frame: int in range(60):
			camera.call("_advance_zoom", 1.0 / 60.0)
		_check(camera.zoom == Vector2.ONE * sample[1], "%s: %s" % [sample[2], camera.zoom])
	camera.reset()
	# 집기가 없는 매직 마우스: Cmd나 Ctrl을 누르고 쓸면 확대한다.
	await _pan_gesture(anchor, Vector2(0.0, -30.0) * root.get_final_transform().get_scale(), KEY_META)
	_check(camera.zoom.x > 2.0, "Cmd를 누른 두 손가락 위로 확대: %s" % camera.zoom)
	camera.finish_zoom()
	_check(camera.zoom == Vector2(3, 3), "Cmd 스크롤도 멈추면 단계에 맞춤: %s" % camera.zoom)
	# 쓸기의 관성이 남은 채 Cmd를 떼도 이동으로 바뀌지 않는다. 쓸기가 끝난 뒤의 쓸기는 이동이다.
	camera.reset()
	await _pan_gesture(anchor, Vector2(0.0, -10.0), KEY_META)
	var swiped: float = camera.zoom.x
	await _pan_gesture(anchor, Vector2(0.0, -10.0))
	_check(camera.zoom.x > swiped, "관성 중에 Cmd를 떼도 계속 확대")
	for frame: int in range(60):
		camera.call("_advance_zoom", 1.0 / 60.0)
	swiped = camera.zoom.x
	await _pan_gesture(anchor, Vector2(0.0, -10.0))
	_check(camera.zoom.x == swiped, "쓸기가 끝난 뒤에는 이동")
	# [첫 집기, 멈춘 뒤 이어 집기, 맞춰질 배율]. 단계로 다가가던 중에 이어 집는다.
	for sample: Array in [[1.235, 1.01, 3.0], [1.15, 1.01, 3.0], [1.15, 0.9, 2.0], [0.88, 0.99, 1.5]]:
		camera.reset()
		await _magnify_gesture(anchor, sample[0])
		camera.call("_advance_zoom", CombatCamera.PINCH_END)
		await _magnify_gesture(anchor, sample[1])
		camera.finish_zoom()
		_check(camera.zoom == Vector2.ONE * sample[2], "집다가 멈춘 뒤 이어 집기 %s: %s" % [sample, camera.zoom])
	# 휠: [macOS인지, 이벤트마다의 factor, 확대 뒤 배율]. macOS의 느린 한 칸은 0.1줄이고, 부드러운 휠은 작은 값이 잇달아 온다.
	# Windows의 고해상도 휠과 트랙패드는 한 칸을 잘게 나눠 준다.
	var eighth: Array = _repeat_value(0.125, 8)
	for sample: Array in [[true, [0.1], 3.0, "macOS 느리게 돌린 한 칸"], [true, [1.0], 3.0, "macOS 보통 한 칸"],
			[true, [1.0, 1.0], 4.0, "macOS 빠르게 돌린 두 칸"],
			[true, [0.05, 0.1, 0.2, 0.3, 0.3, 0.2, 0.1, 0.1, 0.05, 0.05], 3.0, "macOS 부드러운 스크롤 한 번"],
			[false, [1.0], 3.0, "Windows 한 칸"], [false, eighth, 3.0, "Windows 여덟로 나눈 한 칸"],
			[false, eighth + eighth, 4.0, "Windows 여덟로 나눈 두 칸"], [false, [0.125, 0.125], 2.0, "Windows 한 칸이 안 되는 움직임"]]:
		root.get_node("PointerInput").set("macos", sample[0])
		camera.reset()
		OS.delay_msec(60)
		await process_frame
		for factor: float in sample[1]:
			var wheel: InputEventMouseButton = InputEventMouseButton.new()
			wheel.position = root.get_final_transform() * anchor
			wheel.global_position = wheel.position
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP
			wheel.factor = factor
			wheel.pressed = true
			Input.parse_input_event(wheel)
			# 느린 프레임: 이벤트 사이가 벌어져도 잇단 프레임이면 한 번 굴린 것이다.
			if (sample[1] as Array).size() > 2:
				await process_frame
				OS.delay_msec(50)
		await process_frame
		_check(camera.zoom == Vector2(2, 2), "휠은 한 번에 튀지 않고 다가감: " + sample[3])
		camera.finish_zoom()
		_check(camera.zoom == Vector2.ONE * sample[2], "%s: %s" % [sample[3], camera.zoom])
	root.get_node("PointerInput").set("macos", OS.has_feature("macos"))
	camera.reset()
	await _magnify_gesture(anchor, 1.2)
	paused = true
	_check(camera.zoom == Vector2(3, 3), "집는 도중에 일시정지하면 단계에 맞춤: %s" % camera.zoom)
	paused = false
	camera.reset()
	# 확대하는 도중에 턴이 넘어가면 단계에 맞춘 뒤 따라간다.
	camera.zoom_at(anchor, 1)
	turns.round_number += 1
	camera.follow_turn(units[0], turns.round_number, units)
	_check(camera.zoom == Vector2(3, 3), "턴이 넘어가면 확대 단계부터 맞춤")
	turns.round_number -= 1
	camera.follow_turn(null, turns.round_number)
	camera.reset()
	camera.set_process(true)


## 맵 위에서 왼쪽 버튼을 누른 채 끌면 맵이 움직이고 아무것도 고르지 않는다. 조금 흔들린 누름은 클릭이다.
func _test_map_left_drag(camera: CombatCamera, map: TileMapLayer, selection: CombatSelection) -> void:
	print("TST _test_map_left_drag %d %s" % [Time.get_ticks_msec(), _digest()])
	selection.clear_preview()
	battle.call("_on_action_selected", "attack")
	var enemy_point: Callable = func() -> Vector2:
		return units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y)
	var from: Vector2 = enemy_point.call()
	var delta: Vector2 = Vector2(37.5, -22.0)
	await _drag(from, delta, MOUSE_BUTTON_LEFT)
	# 끌기 전과 뒤에 화면 원점을 한 번씩 반올림한다.
	_check((enemy_point.call() as Vector2).distance_to(from + delta) <= 1.5 and _camera_snapped(camera),
		"왼쪽 버튼으로 끌면 맵이 포인터와 함께 움직임: %s / %s" % [enemy_point.call(), from + delta])
	_check(selection.preview_target == null and units[0].action_left == 1, "적 위에서 끌기 시작해도 고르거나 공격하지 않음")
	from = enemy_point.call()
	await _drag(from, Vector2(2.0, 1.5), MOUSE_BUTTON_LEFT)
	_check(selection.preview_target == units[2] and enemy_point.call() == from, "누르다 조금 흔들려도 클릭으로 받아 공격 미리보기")
	selection.clear_preview()
	battle.call("_on_action_selected", "attack")
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = root.get_final_transform() * from
	press.global_position = press.position
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	_check(selection.preview_target == null, "누르기만 해서는 고르지 않음")
	# 일시정지 중이나 창 밖에서 뗀 버튼은 오지 않는다. 버튼 없이 움직이면 누름을 버린다.
	await _hover_point(from + Vector2(1, 0))
	press = press.duplicate() as InputEventMouseButton
	press.pressed = false
	Input.parse_input_event(press)
	await process_frame
	_check(selection.preview_target == null, "떼는 것을 놓친 누름은 클릭으로 남지 않음")
	# 턴 이동이나 WASD로 화면이 움직이는 사이에 눌렀다 떼도 누를 때 본 적을 고른다.
	await _hover_point(from)
	press = press.duplicate() as InputEventMouseButton
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	camera.pan(Vector2(60, 24))
	press = press.duplicate() as InputEventMouseButton
	press.pressed = false
	Input.parse_input_event(press)
	await process_frame
	_check(selection.preview_target == units[2], "누른 뒤 카메라가 움직여도 누른 적을 고름")
	selection.clear_preview()
	battle.call("_on_action_selected", "attack")
	# 누른 사이에 반응을 묻기 시작하면 떼는 것이 답이 되지 않는다.
	from = enemy_point.call()
	press.position = root.get_final_transform() * from
	press.global_position = press.position
	press.pressed = true
	Input.parse_input_event(press)
	await process_frame
	camera.drop_press()
	press = press.duplicate() as InputEventMouseButton
	press.pressed = false
	Input.parse_input_event(press)
	await process_frame
	_check(selection.preview_target == null, "버린 누름은 클릭이 되지 않음")
	var log_point: Vector2 = (hud.get_node("CombatLog") as Control).get_global_rect().get_center()
	var before: Vector2 = camera.position
	await _hover_point(log_point)
	await _drag(log_point, Vector2(60, -60), MOUSE_BUTTON_LEFT)
	_check(camera.position == before, "전투 로그에서 시작한 왼쪽 끌기는 맵을 옮기지 않음")
	selection.clear_preview()
	battle.call("_update_turn_ui")
	camera.reset()
	await process_frame


func _camera_snapped(camera: Camera2D) -> bool:
	var origin: Vector2 = camera.get_canvas_transform().origin
	return origin.is_equal_approx(origin.round())


func _wheel(point: Vector2, button_index: MouseButton) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_index = button_index
	await _press(event)
	# 확대는 약 0.2초에 걸쳐 다가간다. 검사는 다 확대한 화면을 본다.
	(battle.get_node("Camera") as CombatCamera).finish_zoom()


func _repeat_value(value: float, count: int) -> Array:
	var values: Array = []
	values.resize(count)
	values.fill(value)
	return values


## 트랙패드 두 손가락 이동. delta는 기기가 주는 포인트다.
func _pan_gesture(point: Vector2, delta: Vector2, modifier: Key = KEY_NONE) -> void:
	var gesture: InputEventPanGesture = InputEventPanGesture.new()
	gesture.position = root.get_final_transform() * point
	gesture.delta = delta
	gesture.meta_pressed = modifier == KEY_META
	Input.parse_input_event(gesture)
	await process_frame


func _magnify_gesture(point: Vector2, factor: float) -> void:
	var gesture: InputEventMagnifyGesture = InputEventMagnifyGesture.new()
	gesture.position = root.get_final_transform() * point
	gesture.factor = factor
	Input.parse_input_event(gesture)
	await process_frame


func _drag(point: Vector2, delta: Vector2, button_index: MouseButton = MOUSE_BUTTON_MIDDLE) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_index = button_index
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * (point + delta)
	motion.global_position = motion.position
	motion.relative = root.get_final_transform().basis_xform(delta)
	motion.button_mask = 1 << (button_index - 1)
	Input.parse_input_event(motion)
	await process_frame
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	event.position = motion.position
	event.global_position = motion.position
	Input.parse_input_event(event)
	await process_frame


## #982: 치명타·휩쓸기 신호에 카메라가 정수 논리 px로 짧게 흔들리고 제자리로 돌아온다.
## 시간은 게임 시간과 전체 속도 계수를 따르고, 겹쳐 와도 늘어나지 않는다. 설정에서 끄면 흔들리지 않는다.
func _test_camera_shake() -> void:
	print("TST _test_camera_shake %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	camera.set_process(false)
	camera.reset()
	GameSettings.shake_enabled = true
	await process_frame
	var home: Vector2 = camera.position
	var step: float = CombatPresentation.duration(CombatCamera.SHAKE_STEP_TIME)
	var total: float = step * CombatCamera.SHAKE_PATTERN.size()
	_check(root.get_camera_2d() == camera, "흔들림 fixture: 전투 카메라가 현재 카메라")
	actions.critical_hit.emit(units[2])
	camera.advance(0.001)
	_check(camera.shake_offset() == Vector2i(2, 0) and camera.position.is_equal_approx(home + Vector2(-2, 0) / camera.zoom)
		and _camera_snapped(camera), "치명타에 정수 2 논리 px로 흔들림")
	camera.advance(step * 2.0)
	# 4배속에서 다음 치명타가 겹쳐도 처음 흔들림의 끝에서 멈춘다.
	actions.critical_hit.emit(units[2])
	camera.advance(total - step * 2.0)
	_check(camera.shake_offset() == Vector2i.ZERO and camera.position.is_equal_approx(home),
		"겹친 흔들림은 늘어나지 않고 원래 자리로 돌아옴")
	actions.swept.emit(units[0], units[0].cell + Vector2i.RIGHT)
	camera.advance(0.001)
	_check(camera.shake_offset() == Vector2i(1, 0), "휩쓸기에 1 논리 px 흔들림")
	# 약한 흔들림 중에 강한 타격(전투 불능)이 오면 세기만 올린다.
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	presentation.call("_on_downed", units[2])
	_check(camera.shake_offset() == Vector2i(2, 0), "흔들림 중 전투 불능은 세기를 2로 올림")
	camera.advance(total)
	_check(camera.position.is_equal_approx(home), "흔들림 뒤 제자리")
	_reset_units()
	GameSettings.shake_enabled = false
	actions.critical_hit.emit(units[2])
	camera.advance(0.001)
	_check(camera.shake_offset() == Vector2i.ZERO and camera.position.is_equal_approx(home), "설정에서 끄면 흔들리지 않음")
	camera.set_process(true)
	await process_frame


## 행동 유닛의 칸 윗면 가운데 점이 화면(논리 px)에서 어디인지.
func _unit_screen_point(unit: CombatUnit) -> Vector2:
	return unit.get_global_transform_with_canvas() * Vector2(0, unit.floor_offset_y)


func _camera_focus_screen() -> Vector2:
	return root.get_visible_rect().size / 2.0 - Vector2(0, 20)


## #1119: 어느 유닛의 차례가 되어도 행동 유닛은 화면 안에 있고 HUD에 가리지 않는다. 상대편은 가까운 순서로 함께 담고,
## 다 담지 못해 가려진 적은 가장자리 표시가 빠짐없이 센다. 가려진 상대편 수를 돌려준다.
## 플레이어가 능력치를 펼친 패널(stats_expanded)은 행동 유닛을 가릴 수 있고, 표시만 그 패널을 비킨다.
func _hidden_rivals(stage_battle: Node2D, label: String, stats_expanded: bool = false) -> int:
	var stage_hud: CombatTurnHud = stage_battle.get_node("UI/TurnHud") as CombatTurnHud
	var edge_marks: CombatEdgeMarks = stage_battle.get_node("UI/EdgeMarks") as CombatEdgeMarks
	var camera: CombatCamera = stage_battle.get_node("Camera") as CombatCamera
	var stage_units: Array[CombatUnit] = stage_battle.get("units")
	var stage_turns: CombatTurns = stage_battle.get("turns") as CombatTurns
	# 앞 검사의 전투 화면이 아직 살아 있어 이 전투의 카메라를 현재 카메라로 바꾼다.
	camera.make_current()
	camera.set_process(false)
	stage_hud.set_stats_expanded(stats_expanded)
	# 왼쪽 위 칸 아래의 골드도 행동 유닛과 가장자리 표시를 가리지 않아야 한다(#1165).
	(stage_battle.get("loot") as CombatLoot).gold = 180
	var total: int = 0
	for acting: CombatUnit in stage_units:
		ScriptedDice.arrange_turns(stage_turns, stage_units, [acting])
		camera.follow_turn(null, 0)
		stage_battle.call("_update_turn_ui")
		camera.advance(CombatCamera.TURN_FOCUS_TIME + 0.01)
		await process_frame
		await process_frame
		var panels: Array[Rect2] = stage_hud.dock_rects()
		for path: String in ["TopLeftBadge", "GoldBadge", "OrderScroll", "UnitDetails/UnitPanel", "CombatLog", "EndTurn"]:
			var panel: Control = stage_hud.get_node(path) as Control
			if panel.is_visible_in_tree():
				panels.append(panel.get_global_rect())
		var hidden: Array[CombatUnit] = stage_units.filter(func(unit: CombatUnit) -> bool:
			var foot: Vector2 = _unit_screen_point(unit)
			return (not root.get_visible_rect().has_point(foot)
				or panels.any(func(panel: Rect2) -> bool: return panel.has_point(foot))))
		_check(stats_expanded or acting not in hidden, "%s: 행동 유닛 %s %s이 HUD 밖에 보임" % [label, acting.get_display_name(), acting.cell])
		total += hidden.filter(func(unit: CombatUnit) -> bool: return unit.is_ally != acting.is_ally).size()
		var marked: int = 0
		for mark: Dictionary in edge_marks.marks:
			marked += mark["count"]
		# 발밑이 가렸어도 몸이 반 넘게 보이는 적은 세지 않는다. 어림으로 재므로 반에 가까운 몫은 어느 쪽이든 된다.
		var shares: Array = hidden.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally).map(
			func(unit: CombatUnit) -> float: return _body_share(unit, panels))
		_check(marked >= shares.filter(func(share: float) -> bool: return share < 0.4).size()
			and marked <= shares.filter(func(share: float) -> bool: return share < 0.6).size(),
			"%s: %s 차례에 가려진 적을 가장자리 표시가 모두 셈: %d" % [label, acting.cell, marked])
		_check(edge_marks.marks.all(func(mark: Dictionary) -> bool:
			var box: Rect2 = Rect2(mark["at"], Vector2.ZERO).grow(CombatEdgeMarks.BOX / 2.0)
			return not panels.any(func(panel: Rect2) -> bool: return panel.intersects(box))),
			"%s: %s 차례의 가장자리 표시가 HUD와 겹치지 않음: %s" % [label, acting.cell, str(edge_marks.marks)])
	camera.set_process(true)
	stage_hud.set_stats_expanded(false)
	return total


## 행동 유닛의 칸이 안전 영역(#1102)을 벗어난 화면 거리. 위는 턴 순서 바와 유닛 키, 아래는 스킬 패널을 비운 자리다.
func _outside_safe(unit: CombatUnit) -> float:
	var zoom: float = (battle.get_node("Camera") as CombatCamera).zoom.x
	var view: Vector2 = root.get_visible_rect().size
	var side: float = CombatCamera.SAFE_SIDE_ZOOMED * zoom
	var top: float = CombatCamera.SAFE_TOP + CombatCamera.SAFE_TOP_ZOOMED * zoom
	var bottom: float = view.y - CombatCamera.SAFE_BOTTOM - CombatCamera.SAFE_BOTTOM_ZOOMED * zoom
	var point: Vector2 = _unit_screen_point(unit)
	return point.distance_to(point.clamp(Vector2(side, top), Vector2(view.x - side, bottom)))


## 전투 시작 전 상태로 돌린 뒤 카메라를 처음 배율의 가운데에 두고, 유닛을 놓고, 전투를 시작해 첫 턴의 따라가기를 새로 시작한다.
func _begin_follow_fixture(cells: Array[Vector2i]) -> CombatCamera:
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	_reset_units()
	battle.set("waiting_for_start", true)
	battle.call("_update_turn_ui")
	camera.reset()
	for index: int in range(cells.size()):
		units[index].cell = cells[index]
	# 직접 진행시켜 프레임 시간에 기대지 않는다.
	camera.set_process(false)
	return camera


func _end_follow_fixture() -> void:
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	battle.set("waiting_for_start", false)
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	camera.set_process(true)
	camera.reset()


## #624·#1102: 턴이 시작될 때 행동 유닛이 안전 영역 밖이면 카메라가 0.4초 동안 그만큼만 옮긴다. 안이면 맵 가운데에 머문다.
func _test_camera_follow_turn() -> void:
	print("TST _test_camera_follow_turn %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(0, 0), Vector2i(2, 7), Vector2i(5, 4), Vector2i(4, 5)])
	var home: Vector2 = camera.position
	battle.set("waiting_for_start", false)
	battle.call("_update_turn_ui")
	var start: float = _outside_safe(units[0])
	_check(start > 32.0 and camera.is_turning(), "첫 행동 유닛이 위쪽 HUD에 가리면 따라가기가 시작됨: %s" % start)
	camera.advance(0.2)
	var middle: float = _outside_safe(units[0])
	_check(middle > 1.0 and middle < start * 0.5, "0.2초에는 ease-out이라 절반보다 많이 옴: %s / %s" % [middle, start])
	camera.advance(0.2)
	_check(_outside_safe(units[0]) <= 1.0 and not camera.is_turning(),
		"0.4초 뒤 행동 유닛 칸이 안전 영역에 들어옴: %s" % _unit_screen_point(units[0]))
	_check(absf((home.y - camera.position.y) * camera.zoom.y - start) <= 1.0 and camera.position.x == home.x,
		"벗어난 만큼만 옮겨 맵을 되도록 가운데 둠: %s" % ((home - camera.position) * camera.zoom))
	_check(camera.zoom == Vector2(2, 2) and _camera_snapped(camera), "배율은 그대로이고 화면 원점은 정수 논리 px")
	# 맵 왼쪽의 유닛은 맵이 가운데 있는 화면에서 보이므로 카메라가 가운데로 돌아가 머문다.
	_check(turns.select_unit(units[1]), "같은 묶음의 다른 아군을 고를 수 있음")
	battle.call("_update_turn_ui")
	camera.advance(0.4)
	_check(units[1].cell == Vector2i(2, 7) and camera.position.is_equal_approx(home) and not camera.is_turning(),
		"가운데 화면에서 보이는 유닛의 턴에는 맵 가운데로 돌아옴")
	camera.pan(Vector2(0, 12))
	var nudged: Vector2 = camera.position
	turns.round_number += 1
	battle.call("_update_turn_ui")
	camera.advance(0.4)
	_check(nudged != home and camera.position == nudged, "유닛이 잘 보이고 옮길 거리가 짧으면 턴이 바뀌어도 화면을 흔들지 않음")
	turns.round_number -= 1
	_end_follow_fixture()
	await process_frame


## 따라가기 검사 fixture를 놓고 전투를 시작해 첫 행동 유닛의 따라가기를 돌린다.
func _start_follow(camera: CombatCamera) -> void:
	battle.set("waiting_for_start", false)
	battle.call("_update_turn_ui")


## 이동 연출이 한 칸 도착한 것처럼 유닛을 그 칸에 둔다(Tween 없이 같은 값을 직접 쓴다).
func _walk_to(unit: CombatUnit, cell: Vector2i, body_offset: float = 0.0) -> void:
	var map: CombatMap = battle.map
	unit.is_moving = true
	unit.cell = cell
	unit.position = map.map_to_local(cell)
	unit.floor_offset_y = map.map_to_surface(cell).y - unit.position.y
	unit.body_offset_y = body_offset


func _stop_walking(unit: CombatUnit) -> void:
	unit.is_moving = false
	unit.body_offset_y = 0.0
	battle.call("_update_turn_ui")


## #624: 같은 아군 묶음에서 Tab·초상으로 유닛을 바꾸면 턴 이동이 돈다. 손으로 옮긴 화면에서도 돈다.
func _test_camera_follow_switch() -> void:
	print("TST _test_camera_follow_switch %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(4, 4), Vector2i(0, 0), Vector2i(5, 4), Vector2i(4, 5)])
	var home: Vector2 = camera.position
	_start_follow(camera)
	camera.advance(0.5)
	_check(camera.position == home and not camera.is_turning(), "첫 행동 유닛이 안전 영역 안이면 카메라가 가만히 있음")
	hud.unit_selected.emit(units[1])
	_check(turns.current_unit == units[1] and camera.is_turning(), "초상으로 안전 영역 밖 유닛을 고르면 턴 이동이 시작됨")
	camera.advance(0.4)
	var framed: Vector2 = camera.position
	_check(_outside_safe(units[1]) <= 1.0 and framed != home, "고른 유닛 칸이 안전 영역에 들어옴")
	camera.pan(Vector2(40, -30))
	_check(camera.position.distance_to(framed) > 5.0, "화면을 손으로 옮김")
	hud.unit_selected.emit(units[0])
	_check(turns.current_unit == units[0] and camera.is_turning(), "손으로 옮긴 화면에서도 유닛을 바꾸면 턴 이동이 돎")
	camera.advance(0.4)
	_check(camera.position.is_equal_approx(home), "다시 고른 유닛은 맵 가운데 화면으로 돌아옴")
	_end_follow_fixture()
	await process_frame


## #624: 드래그·휠·C 키는 진행 중인 턴 이동을 멈추고 그 유닛의 턴 동안 따라잡기를 끈다. 다음 유닛에서는 다시 돈다.
func _test_camera_follow_hand() -> void:
	print("TST _test_camera_follow_hand %d %s" % [Time.get_ticks_msec(), _digest()])
	var focus: Vector2 = _camera_focus_screen()
	for kind: String in ["drag", "wheel", "key"]:
		var camera: CombatCamera = _begin_follow_fixture([Vector2i(0, 0), Vector2i(1, 0), Vector2i(5, 4), Vector2i(4, 5)])
		_start_follow(camera)
		camera.advance(0.1)
		_check(camera.is_turning(), "손 조작 전에는 턴 이동이 진행 중: " + kind)
		match kind:
			"drag":
				await _drag(focus, Vector2(10, 0))
			"wheel":
				await _wheel(focus, MOUSE_BUTTON_WHEEL_UP)
			"key":
				await _key(KEY_C)
		_check(not camera.is_turning(), "손 조작이 진행 중인 턴 이동을 멈춤: " + kind)
		var stopped: Vector2 = camera.position
		camera.advance(0.5)
		_check(camera.position == stopped, "손 조작 뒤 가만히 있음(안전 영역 밖이어도 끌려가지 않음): " + kind)
		_walk_to(units[0], Vector2i(0, 3))
		camera.advance(0.3)
		_walk_to(units[0], Vector2i(0, 4))
		camera.advance(0.3)
		_check(camera.position == stopped, "손 조작 뒤 그 유닛이 걸어도 따라잡지 않음: " + kind)
		_stop_walking(units[0])
		# 혼자인 유닛은 다음 순환에도 같은 유닛으로 턴을 받는다. 새 턴이라 따라잡기가 다시 켜진다.
		turns.round_number += 1
		battle.call("_update_turn_ui")
		camera.advance(0.4)
		_walk_to(units[0], Vector2i(0, 9))
		for step: int in range(3):
			camera.advance(0.5)
		_check(_seen(units[0]) and camera.position != stopped,
			"같은 유닛이 다음 순환에 턴을 받으면 걸을 때 다시 따라잡음: " + kind)
		_stop_walking(units[0])
		turns.round_number -= 1
		hud.unit_selected.emit(units[1])
		_check(turns.current_unit == units[1] and camera.is_turning(), "다음 유닛에서는 다시 턴 이동이 돎: " + kind)
		camera.advance(0.4)
		_check(_outside_safe(units[1]) <= 1.0 and not camera.is_turning(), "다음 유닛이 안전 영역에 들어옴: " + kind)
		_end_follow_fixture()
		await process_frame


## #624: 걸어서 안전 영역 밖으로 나가면 카메라가 따라잡고, 이동이 끝난 뒤 곧 안전 영역에 들어온다. 점프 높이는 목표에 넣지 않는다.
func _test_camera_follow_walk() -> void:
	print("TST _test_camera_follow_walk %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(4, 4), Vector2i(0, 9), Vector2i(7, 0), Vector2i(8, 0)])
	_start_follow(camera)
	var home: Vector2 = camera.position
	# 점프 높이처럼 그림만 뜬 채 걷는다. 카메라 목표는 칸 윗면 가운데 점이다.
	for cell: Vector2i in [Vector2i(5, 5), Vector2i(4, 4)]:
		_walk_to(units[0], cell, -6.0)
		camera.advance(0.129)
		_check(camera.position == home, "안전 영역 안을 걷는 동안 카메라가 가만히 있음: %s" % cell)
	_walk_to(units[0], Vector2i(2, 2), -6.0)
	camera.advance(0.129)
	_check(camera.position != home and not camera.is_turning(), "안전 영역 밖으로 나가면 카메라가 따라잡기 시작함")
	_walk_to(units[0], Vector2i(1, 1), -6.0)
	camera.advance(0.129)
	_walk_to(units[0], Vector2i(0, 0), -6.0)
	camera.advance(0.129)
	_check(_outside_safe(units[0]) > 1.0, "걸음은 카메라를 기다리지 않아 카메라가 조금 뒤에서 따라옴")
	units[0].is_moving = false
	var steps: int = 0
	while steps < 5 and _outside_safe(units[0]) > 1.0:
		camera.advance(0.1)
		steps += 1
	_check(_outside_safe(units[0]) <= 1.0 and steps < 5,
		"이동이 끝난 뒤 0.5초 안에 칸 윗면 가운데가 안전 영역에 들어옴(점프 높이는 목표에 넣지 않음): %d" % steps)
	_check(camera.zoom == Vector2(2, 2) and _camera_snapped(camera), "따라가는 동안 배율은 그대로이고 화면 원점은 정수 논리 px")
	camera.advance(0.5)
	var settled: Vector2 = camera.position
	camera.advance(0.5)
	_check(camera.position == settled, "안전 영역에 들어오면 멈춤")
	_stop_walking(units[0])
	_end_follow_fixture()
	await process_frame


## #624: 턴 이동 도중 행동 유닛이 움직이기 시작하면 턴 이동을 그 자리에서 멈추고 지금 위치에서 유닛을 따라간다.
func _test_camera_follow_takeover() -> void:
	print("TST _test_camera_follow_takeover %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(0, 0), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5)])
	var home: Vector2 = camera.position
	_start_follow(camera)
	camera.advance(0.1)
	_check(camera.is_turning(), "턴 이동이 진행 중")
	_walk_to(units[0], Vector2i(0, 1))
	camera.advance(0.016)
	_check(not camera.is_turning(), "턴 이동 중 유닛이 움직이기 시작하면 턴 이동이 멈춤")
	units[0].is_moving = false
	camera.advance(0.6)
	# 턴 이동이 처음 목표(옛 칸)로 계속 갔다면 반 칸 높이(12 화면 px)만큼 더 옮겨졌다.
	var moved: float = (home.y - camera.position.y) * camera.zoom.y
	camera.reset()
	_check(absf(moved - _outside_safe(units[0])) <= 1.0, "넘겨받은 따라잡기가 유닛이 있는 새 칸에서 끝남")
	_stop_walking(units[0])
	_end_follow_fixture()
	await process_frame


## #624: 3배 확대에서도 배율은 그대로이고 유닛이 안전 영역에 들어온다.
func _test_camera_follow_zoomed() -> void:
	print("TST _test_camera_follow_zoomed %d %s" % [Time.get_ticks_msec(), _digest()])
	root.size = Vector2i(1920, 1080)
	await process_frame
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(0, 0), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5)])
	camera.zoom_at(_camera_focus_screen(), 1)
	camera.finish_zoom()
	_check(camera.zoom == Vector2(3, 3), "검사 fixture: 3배 확대")
	_start_follow(camera)
	_check(camera.is_turning(), "3배에서도 안전 영역 밖 유닛이면 턴 이동이 시작됨")
	camera.advance(0.4)
	_check(camera.zoom == Vector2(3, 3) and _outside_safe(units[0]) <= 1.0
		and _camera_snapped(camera), "3배 확대 그대로 유닛이 안전 영역에 들어옴")
	# 안전 영역 안의 유닛도 맵이 화면보다 커진 만큼 F 쪽으로 데려온다. 3배에서 화면 반 너비는 맵 320/3 논리 px이고
	# 10×10 맵의 첫 칸~마지막 칸 반 너비는 144라 37⅓만큼이다. 가운데에서 48 떨어진 칸 (6, 3)은 10⅔, 화면에서 32 px 옆에 온다.
	camera.reset()
	camera.zoom_at(_camera_focus_screen(), 1)
	camera.finish_zoom()
	units[0].cell = Vector2i(6, 3)
	turns.round_number += 1
	battle.call("_update_turn_ui")
	_check(battle.get("map_size") == Vector2i(10, 10) and camera.zoom == Vector2(3, 3) and _outside_safe(units[0]) == 0.0,
		"검사 fixture: 3배에서 안전 영역 안의 유닛")
	camera.advance(0.4)
	var aside: float = _unit_screen_point(units[0]).x - _camera_focus_screen().x
	_check(absf(aside - 32.0) <= 1.0, "맵이 화면보다 커진 만큼만 유닛을 가운데로 데려옴: %s" % aside)
	# 크게 확대해 맵이 화면보다 크면 둘레가 고르게 보이도록 유닛을 기준점 F에 둔다.
	camera.zoom_at(Vector2.ZERO, 2)
	camera.finish_zoom()
	units[0].cell = Vector2i(3, 3)
	turns.round_number += 1
	battle.call("_update_turn_ui")
	camera.advance(0.4)
	_check(camera.zoom == Vector2(4, 4) and _unit_screen_point(units[0]).distance_to(_camera_focus_screen()) <= 1.0,
		"4배에서는 맵 끝이 아닌 유닛이 기준점 F에 옴: %s" % _unit_screen_point(units[0]))
	turns.round_number -= 2
	_end_follow_fixture()
	root.size = Vector2i(1280, 720)
	await process_frame


## #1119: 턴이 시작될 때 상대편도 함께 담는다. 행동 유닛은 보이는 영역에 남기고, 함께 못 담는 먼 상대는 건너뛴다.
## 턴 도중에 상대가 움직여도 화면은 그대로다.
func _test_camera_follow_rivals() -> void:
	print("TST _test_camera_follow_rivals %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(4, 4), Vector2i(3, 4), Vector2i(9, 9), Vector2i(5, 4)])
	camera.pan(Vector2(0, -40))
	var panned: Vector2 = camera.position
	_check(not _seen(units[2]) and _outside_safe(units[0]) == 0.0,
		"검사 fixture: 행동 유닛은 안전 영역 안이고 아래 끝의 적은 보이는 영역 밖")
	_start_follow(camera)
	_check(camera.is_turning(), "행동 유닛이 잘 보여도 가려진 적이 있으면 화면을 옮김")
	camera.advance(0.4)
	_check(_seen(units[2]) and _seen(units[3]) and _seen(units[0]) and camera.position.y > panned.y
		and camera.position.x == panned.x, "적이 모두 보일 만큼만 아래로 옮김: %s" % _unit_screen_point(units[2]))
	var framed: Vector2 = camera.position
	units[2].cell = Vector2i(0, 9)
	battle.call("_update_turn_ui")
	camera.advance(0.4)
	_check(camera.position == framed, "그 턴 동안 적이 옮겨 가도 화면은 그대로")
	_end_follow_fixture()
	# 위 끝의 유닛과 아래 끝의 적은 한 화면에 들지 않는다. 가까운 적만 담고 먼 적은 건너뛴다.
	camera = _begin_follow_fixture([Vector2i(0, 0), Vector2i(1, 0), Vector2i(9, 9), Vector2i(5, 5)])
	_start_follow(camera)
	camera.advance(0.4)
	_check(_seen(units[0]) and _seen(units[3]) and not _seen(units[2]), "함께 못 담는 먼 적은 건너뛰고 가까운 적을 담음")
	_end_follow_fixture()
	await process_frame


## 유닛 칸이 상대편을 담는 보이는 영역(#1119) 안인지. 반올림 1 논리 px까지 받는다.
func _seen(unit: CombatUnit) -> bool:
	var zoom: float = (battle.get_node("Camera") as CombatCamera).zoom.x
	var view: Vector2 = root.get_visible_rect().size
	var top: float = CombatCamera.SEEN_TOP + CombatCamera.SEEN_TOP_ZOOMED * zoom
	var bottom: float = view.y - CombatCamera.SEEN_BOTTOM - CombatCamera.SEEN_BOTTOM_ZOOMED * zoom
	var side: float = CombatCamera.SEEN_SIDE_ZOOMED * zoom
	return Rect2(side, top, view.x - side * 2.0, bottom - top).grow(1.0).has_point(_unit_screen_point(unit))


## #1119: 꽉 채우기의 소수 창 배율에서는 화면 원점을 실제 화면 픽셀에 맞춘다. 맵을 옮겨도 도트 경계가 떨리지 않는다.
func _test_camera_fractional_origin() -> void:
	print("TST _test_camera_fractional_origin %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var saved_stretch: Window.ContentScaleStretch = root.content_scale_stretch
	GameSettings.apply_screen_fit(root, true)
	for window_size: Vector2i in [Vector2i(1440, 900), Vector2i(1512, 982), Vector2i(1366, 768)]:
		root.size = window_size
		await process_frame
		await process_frame
		var window_scale: Vector2 = root.get_final_transform().get_scale()
		_check(not is_equal_approx(window_scale.x, roundf(window_scale.x)), "검사 fixture: 소수 창 배율 %s" % window_scale)
		camera.reset()
		for delta: Vector2 in [Vector2.ZERO, Vector2(0.3, 0), Vector2(7.7, -5.2), Vector2(-11, 2), Vector2(0, 37.3)]:
			camera.pan(delta)
			var pixel: Vector2 = root.get_final_transform() * camera.get_canvas_transform().origin
			_check(pixel.distance_to(pixel.round()) < 0.02, "%s: 화면 원점이 화면 픽셀에 맞음: %s" % [window_size, pixel])
	root.content_scale_stretch = saved_stretch
	root.size = Vector2i(1280, 720)
	camera.reset()
	await process_frame


## 지금 그린 그림의 영역이 화면과 패널 사이로 보이는 몫. 1px 간격으로 잰다.
func _body_share(unit: CombatUnit, panels: Array[Rect2]) -> float:
	var body: Rect2 = _body_rect(unit)
	var seen: int = 0
	var count: int = 0
	for y: int in range(ceili(body.size.y)):
		for x: int in range(ceili(body.size.x)):
			var point: Vector2 = body.position + Vector2(x + 0.5, y + 0.5)
			count += 1
			if root.get_visible_rect().has_point(point) and not panels.any(func(panel: Rect2) -> bool: return panel.has_point(point)):
				seen += 1
	return seen / float(count)


func _body_rect(unit: CombatUnit) -> Rect2:
	var sprite: AnimatedSprite2D = unit.get("_sprite") as AnimatedSprite2D
	var frame: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	return sprite.get_global_transform_with_canvas() * Rect2(Vector2(frame.get_image().get_used_rect().position) + sprite.offset,
		Vector2(frame.get_image().get_used_rect().size))


## #1119: 화면 밖이나 HUD 뒤의 적만 가장자리에 알린다. 가까운 표시는 하나로 묶고 수를 센다.
func _test_edge_marks() -> void:
	print("TST _test_edge_marks %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(4, 4), Vector2i(0, 0), Vector2i(0, 9), Vector2i(1, 9)])
	var edge_marks: CombatEdgeMarks = battle.get_node("UI/EdgeMarks") as CombatEdgeMarks
	_start_follow(camera)
	camera.reset()
	await process_frame
	await process_frame
	_check(edge_marks.mouse_filter == Control.MOUSE_FILTER_IGNORE and edge_marks.marks.is_empty(),
		"적이 모두 보이면 표시가 없고, 화면 밖 아군(0, 0)은 표시하지 않음: %s" % str(edge_marks.marks))
	camera.pan(Vector2(100, 0))
	await process_frame
	await process_frame
	var marks: Array[Dictionary] = edge_marks.marks
	_check(marks.size() == 1 and marks[0]["count"] == 2 and marks[0]["side"] == Vector2.LEFT
		and marks[0]["art"] == units[2].get_art_id(), "왼쪽 화면 밖의 두 적은 왼쪽 가장자리의 표시 하나로 묶음: %s" % str(marks))
	units[3].hit_points = 0
	await process_frame
	await process_frame
	_check(edge_marks.marks.size() == 1 and edge_marks.marks[0]["count"] == 1, "쓰러진 적은 세지 않음")
	units[3].hit_points = units[3].get_max_hit_points()
	# 스킬 패널 아래로 나간 적은 아래로 알린다.
	units[2].cell = Vector2i(6, 8)
	battle.call("_update_turn_ui")
	camera.reset()
	var skills: Rect2 = (hud.get_node("Skills") as Control).get_global_rect()
	var below: float = root.get_visible_rect().end.y + 60.0
	camera.pan(_unit_screen_point(units[2]) - Vector2(skills.get_center().x, below))
	await process_frame
	await process_frame
	_check(edge_marks.marks.any(func(mark: Dictionary) -> bool: return mark["side"] == Vector2.DOWN)
		and edge_marks.marks.all(func(mark: Dictionary) -> bool:
			return not skills.has_point(mark["at"]) and root.get_visible_rect().has_point(mark["at"])),
		"스킬 패널 아래로 나간 적은 패널 위에 아래 화살표로 알림: %s" % str(edge_marks.marks))
	# 발밑만 패널에 걸리고 몸이 보이는 적은 초상으로 가리지 않는다.
	camera.reset()
	camera.pan(_unit_screen_point(units[2]) - Vector2(skills.get_center().x, skills.position.y + 3.0))
	await process_frame
	await process_frame
	_check(skills.has_point(_unit_screen_point(units[2])) and _body_share(units[2], [skills] as Array[Rect2]) > 0.5
		and edge_marks.marks.is_empty(), "몸이 반 넘게 보이는 적은 가장자리 표시로 덮지 않음: %s" % str(edge_marks.marks))
	# 머리만 보이는 적은 알린다. 키가 작은 새끼 거미도 제 그림의 크기로 잰다.
	var small: CombatUnit = CombatUnit.new()
	small.kind = CombatUnit.Kind.SPIDERLING
	small.is_ally = false
	units[2].get_parent().add_child(small)
	small.hit_points = small.get_max_hit_points()
	small.position = units[2].position
	small.floor_offset_y = units[2].floor_offset_y
	# 이름표 줄은 이름표 사이로 맵이 보이므로 독 본체를 기준으로 가린다.
	var dock: Rect2 = hud.dock_rects().reduce(func(widest: Rect2, area: Rect2) -> Rect2: return area if area.size.x > widest.size.x else widest)
	for enemy: CombatUnit in [units[2], small]:
		camera.reset()
		var body: Rect2 = _body_rect(enemy)
		camera.pan(Vector2(body.get_center().x - dock.get_center().x, body.position.y + body.size.y * 0.3 - dock.position.y))
		await process_frame
		edge_marks.units = [enemy] as Array[CombatUnit]
		await process_frame
		await process_frame
		var share: float = _body_share(enemy, hud.dock_rects())
		_check(share > 0.0 and share < 0.4 and edge_marks.marks.size() == 1,
			"%s: 몸이 %.2f만 보이면 가장자리에 알림: %s" % [enemy.get_art_id(), share, str(edge_marks.marks)])
	small.free()
	battle.call("_update_turn_ui")
	# 전투 로그 아래로 나간 적. 표시는 로그를 덮지 않고 그 위로 비킨다.
	camera.reset()
	var log_rect: Rect2 = (hud.get_node("CombatLog") as Control).get_global_rect()
	units[2].cell = Vector2i(12, 10)
	battle.call("_update_turn_ui")
	camera.pan(_unit_screen_point(units[2]) - Vector2(log_rect.get_center().x, below))
	await process_frame
	await process_frame
	_check(edge_marks.marks.any(func(mark: Dictionary) -> bool:
		return mark["art"] == units[2].get_art_id() and mark["at"].y < log_rect.position.y - CombatEdgeMarks.BOX / 2.0),
		"전투 로그 아래로 나간 적은 로그 위에 알림: %s %s" % [_unit_screen_point(units[2]), str(edge_marks.marks)])
	await _test_marks_beside_pinned(camera, edge_marks)
	units[2].hit_points = 0
	units[3].hit_points = 0
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame
	_check(actions.is_over() and edge_marks.marks.is_empty(), "전투가 끝나면 표시를 지움")
	_end_follow_fixture()
	await process_frame


## 고정한 스킬 설명 뒤의 적도 알리고, 표시는 창을 비킨다. 창이 화면 높이를 거의 채우면 옆으로 비킨다.
func _test_marks_beside_pinned(camera: CombatCamera, edge_marks: CombatEdgeMarks) -> void:
	print("TST _test_marks_beside_pinned %d %s" % [Time.get_ticks_msec(), _digest()])
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	var button: Button = hud.action_button("attack")
	button.grab_focus()
	await create_timer(0.7).timeout
	for tall: bool in [false, true]:
		tooltip.pinned.custom_minimum_size.y = 270.0 if tall else 0.0
		# 창은 열 때 자리를 잡으므로 바뀐 높이로 다시 고정한다.
		tooltip.call("_pin")
		await process_frame
		await process_frame
		var card: Rect2 = tooltip.pinned.get_global_rect()
		# 첫 자리는 몸이 창 뒤에 가려지는 창 아래쪽, 둘째 자리는 화면 왼쪽 밖이다.
		for spot: Vector2 in [Vector2(card.get_center().x, card.end.y - 6.0), Vector2(-60.0, card.get_center().y)]:
			camera.reset()
			camera.pan(_unit_screen_point(units[2]) - spot)
			await process_frame
			edge_marks.units = [units[2]] as Array[CombatUnit]
			await process_frame
			await process_frame
			card = tooltip.pinned.get_global_rect()
			var rects: Array[Rect2] = edge_marks.mark_rects()
			_check(tooltip.pinned.is_open() and (not tall or card.size.y >= 270.0 and root.get_visible_rect().encloses(card)) and rects.size() == 1
				and not rects[0].intersects(card) and root.get_visible_rect().encloses(rects[0])
				and not hud.dock_rects().any(func(rect: Rect2) -> bool: return rect.intersects(rects[0])),
				"고정한 창 뒤나 너머의 적을 창 밖에 알림(적 %s): 창 %s, 표시 %s" % [spot, card, rects])
	tooltip.pinned.custom_minimum_size.y = 0.0
	tooltip.unpin()
	button.release_focus()
	battle.call("_update_turn_ui")


## 팝업은 맵 위에 그려진 화면 끝 초상과 호버 설명 뒤에 숨지 않는다. 화면이 옮겨 가는 중이면 도착한 뒤의 초상 자리도 피한다.
func _test_popups_clear_of_overlays() -> void:
	print("TST _test_popups_clear_of_overlays %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(4, 4), Vector2i(0, 0), Vector2i(0, 9), Vector2i(1, 9)])
	var edge_marks: CombatEdgeMarks = battle.get_node("UI/EdgeMarks") as CombatEdgeMarks
	var callbacks: CombatPresentation.HostCallbacks = (battle.get("presentation") as CombatPresentation).get("_callbacks")
	var camera_shift: Callable = callbacks.camera_shift
	_start_follow(camera)
	camera.reset()
	camera.pan(Vector2(100, 0))
	await process_frame
	await process_frame
	# 앞 검사가 남긴 팝업은 자리 찾기를 바꾸므로 지운다.
	(battle.get("presentation") as CombatPresentation).clear_feedback()
	# 두 번째는 화면이 왼쪽으로 60 옮겨 가는 중이다. 지금 초상과 도착한 뒤의 초상은 팝업이 볼 때 서로 떨어진 자리다.
	for shift: Vector2 in [Vector2.ZERO, Vector2(-60, 0)]:
		var spot: Vector2 = edge_marks.mark_rects(shift)[0].get_center() - shift
		callbacks.camera_shift = func() -> Vector2: return shift
		# 머리 위 자리의 팝업이 (도착한 뒤의) 초상과 겹치게 유닛 그림을 옮긴다.
		var rect: Rect2 = _popup_rect_near(units[0], spot)
		var predicted: Rect2 = edge_marks.mark_rects(shift)[0]
		# 화면을 실제로 옮긴 뒤 그려진 칸과 화살표 끝을 잰다.
		camera.pan(-shift)
		await process_frame
		await process_frame
		_check(edge_marks.marks.size() == 1, "초상 팝업 전제조건: 표시 하나: %s" % str(edge_marks.marks))
		var at: Vector2 = edge_marks.marks[0]["at"]
		var drawn: Rect2 = Rect2(at, Vector2.ZERO).grow(CombatEdgeMarks.BOX / 2.0).expand(
			at + (edge_marks.marks[0]["side"] as Vector2) * (CombatEdgeMarks.BOX / 2.0 + CombatEdgeMarks.ARROW_GAP + CombatEdgeMarks.ARROW))
		_check(predicted.encloses(drawn) and drawn.grow(2.0).encloses(predicted), "팝업이 피하는 자리는 그려진 초상과 화살표의 자리(이동 %s): %s, %s" % [shift, predicted, drawn])
		_check(not Rect2(rect.position + shift, rect.size).intersects(drawn) and rect.get_center().distance_to(spot) < 100.0,
			"팝업이 화면 끝 초상을 비켜 가까이에 뜸(이동 %s): %s, 초상 %s" % [shift, rect, drawn])
		camera.pan(shift)
	callbacks.camera_shift = camera_shift
	battle.call("_update_turn_ui")
	# 스킬 설명 창 한가운데의 유닛.
	var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
	var button: Button = hud.action_button("attack")
	button.grab_focus()
	await create_timer(0.7).timeout
	await process_frame
	var tip: Rect2 = tooltip.get_global_rect()
	_check(tooltip.visible and tip in hud.feedback_obstacles() and tip not in hud.panel_rects(),
		"떠 있는 설명은 팝업만 피하고 고정 패널로 세지 않음")
	var beside: Rect2 = _popup_rect_near(units[0], tip.get_center())
	_check(not beside.intersects(tip) and root.get_visible_rect().encloses(beside), "팝업이 스킬 설명 창 밖에 뜸: %s, 창 %s" % [beside, tip])
	# 고정한 창은 닫을 때까지 남으므로 고정 패널처럼 팝업과 조준 표가 모두 피한다.
	tooltip.call("_pin")
	await process_frame
	tip = tooltip.pinned.get_global_rect()
	_check(not tooltip.visible and tip in hud.panel_rects() and hud.is_over_pinned(tip.get_center()) and not hud.is_over_pinned(tip.end + Vector2.ONE),
		"고정한 설명은 고정 패널로 셈")
	beside = _popup_rect_near(units[0], tip.get_center())
	_check(not beside.intersects(tip) and root.get_visible_rect().encloses(beside), "팝업이 고정한 창 밖에 뜸: %s, 창 %s" % [beside, tip])
	tooltip.unpin()
	button.release_focus()
	for path: String in ["_status_tooltip", "_cover_tooltip"]:
		var small: Control = hud.get(path) as Control
		small.show()
		_check(small.get_global_rect() in hud.feedback_obstacles(), "팝업은 다른 호버 설명도 피함: %s" % path)
		small.hide()
	_end_follow_fixture()
	await process_frame


## 머리 위 팝업 자리가 spot(화면 좌표)에 오게 유닛 그림을 옮기고, 띄운 팝업의 화면 자리를 돌려준다.
func _popup_rect_near(unit: CombatUnit, spot: Vector2) -> Rect2:
	var to_screen: Transform2D = unit.get_global_transform_with_canvas()
	var above: Vector2 = Vector2(0, unit.floor_offset_y + unit.get_status_label_y() - CombatPresentation.FEEDBACK_STATUS_GAP - 7.0)
	unit.position += (spot - to_screen * above) / to_screen.get_scale()
	var popup: CombatPopup = (battle.get("presentation") as CombatPresentation).show_feedback(unit, "5", hud.feedback_obstacles())
	var rect: Rect2 = popup.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, popup.size)
	popup.free()
	return rect


## #1102: 맵 바깥 풍경은 맵 칸을 비우고, 막이 바뀌면 옛 그림을 지우고 다시 그린다.
func _test_backdrop() -> void:
	print("TST _test_backdrop %d %s" % [Time.get_ticks_msec(), _digest()])
	var backdrop: CombatBackdrop = battle.get_node("Backdrop") as CombatBackdrop
	var map: CombatMap = battle.get("map")
	var size: Vector2i = battle.get("map_size")
	var act: int = (battle.get("progress") as CombatActProgress).act_number()
	var first: Node = backdrop.get_child(0)
	backdrop.build(map, size, act)
	_check(backdrop.get_child(0) == first, "같은 막과 맵 크기면 풍경을 다시 만들지 않음")
	var arts: Array[Texture2D] = []
	for other: int in [act % 3 + 1, act]:
		backdrop.build(map, size, other)
		_check(backdrop.get_child_count() == 2 and not is_instance_valid(first), "막이 바뀌면 옛 풍경을 지우고 다시 그림")
		var ground: TileMapLayer = backdrop.get_node("Ground") as TileMapLayer
		var cells: Array[Vector2i] = ground.get_used_cells()
		_check(not cells.is_empty() and cells.all(func(cell: Vector2i) -> bool:
			return not Rect2i(Vector2i.ZERO, size).has_point(cell)), "풍경은 맵 바깥 칸에만 그림")
		_check(backdrop.get_node("Props").get_child_count() > 0, "풍경에 나무·바위가 있음")
		arts.append((backdrop.get_node("Props").get_child(0) as Sprite2D).texture)
	_check(arts[0] != arts[1], "막마다 다른 그림을 씀")


## #624: 전투 시작 전, 전투가 끝난 뒤, 행동 유닛이 전투 불능일 때는 따라가지 않고 진행 중인 따라가기도 멈춘다.
func _test_camera_follow_idle() -> void:
	print("TST _test_camera_follow_idle %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(0, 0), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5)])
	var home: Vector2 = camera.position
	battle.call("_update_turn_ui")
	camera.advance(0.5)
	_check(camera.position == home and not camera.is_turning(), "전투 시작 전에는 안전 영역 밖 유닛이 있어도 따라가지 않음")
	_start_follow(camera)
	camera.advance(0.1)
	_check(camera.is_turning(), "전투가 시작되면 첫 행동 유닛으로 턴 이동이 돎")
	units[0].hit_points = 0
	battle.call("_update_turn_ui")
	var stopped: Vector2 = camera.position
	_check(not camera.is_turning(), "행동 유닛이 전투 불능이 되면 따라가기가 멈춤")
	camera.advance(0.5)
	_check(camera.position == stopped, "전투 불능 유닛은 따라가지 않음")
	units[0].hit_points = units[0].get_max_hit_points()
	battle.call("_update_turn_ui")
	_check(camera.is_turning(), "다시 살아난 행동 유닛으로 턴 이동이 새로 돎")
	camera.advance(0.4)
	_check(_outside_safe(units[0]) <= 1.0, "다시 살아난 행동 유닛 칸이 안전 영역에 들어옴")
	units[2].hit_points = 0
	units[3].hit_points = 0
	_check(actions.is_over(), "적이 모두 쓰러지면 전투가 끝남")
	# 결과 화면 같은 다른 갱신을 건드리지 않게 따라가기 갱신만 부른다.
	battle.call("_refresh_camera_follow")
	var over: Vector2 = camera.position
	_check(not camera.is_turning(), "전투가 끝나면 따라가기가 멈춤")
	camera.advance(0.5)
	_check(camera.position == over, "전투가 끝나면 따라가지 않음")
	_end_follow_fixture()
	await process_frame


## #624: 실제 적 턴. 적의 첫 이동 전에 카메라가 목표 자리에 닿아 있다(4배속도 같다). 적 턴은 끝까지 진행한다.
func _test_camera_follow_enemy_turn(fast: bool) -> void:
	print("TST _test_camera_follow_enemy_turn %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	var saved_dice: CombatDice = actions.dice
	var saved_cells: Array = units.map(func(unit: CombatUnit) -> Vector2i: return unit.cell)
	actions.dice = CombatDice.new()
	actions.dice.seed = 624
	_reset_units()
	# 적이 닿지 못하는 거리라 공격·반응 확인 창 없이 이동만 한다. 첫 적은 위쪽 HUD에 가리는 북쪽 끝이다.
	units[0].cell = Vector2i(9, 9)
	units[1].cell = Vector2i(8, 9)
	units[2].cell = Vector2i(1, 0)
	units[3].cell = Vector2i(0, 0)
	battle.call("_update_turn_ui")
	camera.reset()
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	if fast:
		Input.parse_input_event(space)
	turns.end_turn()
	turns.end_turn()
	battle.set_process(true)
	_check(_outside_safe(units[2]) > 32.0, "검사 fixture: 첫 적이 가운데 화면에서 가려짐")
	var gap: float = INF
	var last_gap: float = INF
	var began: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 10000 and gap == INF:
		await process_frame
		if turns.current_unit != units[2]:
			continue
		if units[2].is_moving:
			# 움직임을 처음 본 프레임은 한 걸음이 더해져 있어, 그 직전 프레임에서 잰다.
			gap = last_gap
		else:
			last_gap = _outside_safe(units[2])
	_check(gap <= 1.5, "적이 첫 이동을 시작할 때 카메라가 이미 적을 담고 있음(%s): %s" % ["4배속" if fast else "보통", gap])
	if fast:
		_check(Engine.time_scale > 1.0, "4배속 검사 fixture: 가속 중")
	began = Time.get_ticks_msec()
	while (battle.get("_enemy_turn_running") or not turns.current_unit.is_ally) and Time.get_ticks_msec() - began < 15000:
		await process_frame
	_check(turns.current_unit.is_ally and not battle.get("_enemy_turn_running") and units[2].cell != Vector2i(1, 0),
		"카메라를 따라 움직여도 적 턴은 끝까지 진행해 아군 차례로 돌아옴")
	if fast:
		space = space.duplicate() as InputEventKey
		space.pressed = false
		Input.parse_input_event(space)
		await process_frame
	battle.set_process(false)
	Engine.time_scale = 1.0
	actions.dice = saved_dice
	for index: int in range(units.size()):
		units[index].cell = saved_cells[index]
	camera.reset()
	_reset_units()
	battle.call("_update_turn_ui")
	await process_frame


## 턴 종료를 누르면 화면을 손으로 옮겨 두었어도 맵 가운데로 돌아간다. 배율은 그대로다.
func _test_camera_centers_after_end_turn() -> void:
	print("TST _test_camera_centers_after_end_turn %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = _begin_follow_fixture([Vector2i(8, 7), Vector2i(7, 8), Vector2i(5, 6), Vector2i(6, 5)])
	var center: Vector2 = camera.position
	_start_follow(camera)
	camera.advance(0.4)
	camera.pan(Vector2(0, -24))
	_check(turns.current_unit.is_ally and camera.position != center, "검사 fixture: 아군 차례의 화면을 가운데에서 옮겨 둠")
	battle.call("_end_turn")
	camera.advance(0.4)
	if turns.current_unit.is_ally:
		battle.call("_end_turn")
		camera.advance(0.4)
	_check(not turns.current_unit.is_ally and camera.position.is_equal_approx(center) and camera.zoom == Vector2(2, 2),
		"턴 종료 뒤 적 차례에는 배율 그대로 맵 가운데로 옴: %s / %s" % [camera.position, center])
	_end_follow_fixture()
	await process_frame


## 활 후려치기는 화살을 쏘지 않고 활을 휘두르는 그림을 쓴다. 굴림 없이 칸을 쏘는 공격은 공격 그림으로 화살을 쏜다.
func _test_bow_bash_swing() -> void:
	print("TST _test_bow_bash_swing %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var archer: CombatUnit = null
	for unit: CombatUnit in units:
		if unit.is_ally and unit.kind == CombatUnit.Kind.ARCHER:
			archer = unit
	var target: CombatUnit = units[2]
	for index: int in range(units.size()):
		units[index].cell = Vector2i(index, 0)
	archer.cell = Vector2i(5, 5)
	target.cell = Vector2i(6, 5)
	turns.select_unit(archer)
	battle.call("_update_turn_ui")
	for bash: bool in [true, false]:
		var seen: Dictionary = _watch_arrow(target)
		var states: Array[String] = []
		var watch: Callable = func() -> void:
			states.append(String((archer.get("_sprite") as AnimatedSprite2D).animation).get_slice("_", 0))
		process_frame.connect(watch)
		if bash:
			await actions.bash_animation.call(archer, target)
		else:
			await actions.cell_attack_animation.call(archer, target.cell)
		process_frame.disconnect(watch)
		battle.child_entered_tree.disconnect(seen["_callable"])
		_check(seen.has("origin") != bash and ("bash" in states) == bash,
			"%s: 화살 %s, 자세 %s" % ["활 후려치기" if bash else "칸 쏘기", seen.has("origin"), states])
	_reset_units()
	battle.call("_update_turn_ui")


## 전사는 칼을 치켜들고 굴림을 기다렸다가, 칼이 닿는 그림이 나오는 순간에 피해를 준다. 굴림이 없는 반격과 상자는 멈추지 않는다.
func _test_warrior_swing() -> void:
	print("TST _test_warrior_swing %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	actions.grid.props.clear()
	var warrior: CombatUnit = units[0]
	var target: CombatUnit = units[2]
	var sprite: AnimatedSprite2D = warrior.get_node("Sprite")
	var frames: SpriteFrames = sprite.sprite_frames
	_check(frames.get_frame_count("attack_right") == 6 and frames.get_frame_count("attack_left") == 6, "전사 공격은 좌우 6장")
	for unit: CombatUnit in units:
		_check((unit.get_node("Sprite") as AnimatedSprite2D).sprite_frames.get_frame_count("attack_right") == (6 if unit.is_ally else 2)
			and unit.has_swing() == unit.is_ally, "전사와 궁수의 공격만 6장이고 적은 그대로 2장: %s" % unit.get_display_name())
	var seconds: float = 0.0
	for frame: int in range(6):
		seconds += frames.get_frame_duration("attack_right", frame) / frames.get_animation_speed("attack_right")
	_check(absf(seconds - 0.41) < 0.001, "전사 공격 전체 길이 0.41초: %s" % seconds)
	var strikes: Array[Array] = []
	var on_struck: Callable = func(_attacker: CombatUnit, _target: CombatUnit, _cell: Vector2i, hit: bool) -> void:
		strikes.append([String(sprite.animation), sprite.frame, hit])
	actions.struck.connect(on_struck)
	var sweeps: Array[int] = []
	var on_effect: Callable = func(node: Node) -> void:
		var effect: AnimatedSprite2D = node as AnimatedSprite2D
		if effect != null and "/sweep_" in effect.sprite_frames.get_frame_texture(&"play", 0).resource_path and strikes.is_empty():
			sweeps.append(sprite.frame if sprite.animation == &"attack_right" else -1)
	var on_reaction: Callable = func(_kind: String, _prompt: String) -> void:
		hud.reaction_dialog.get_ok_button().pressed.emit()
	actions.reaction_requested.connect(on_reaction)
	for case: String in ["attack", "miss", "cross_slash", "sweep", "background", "counter", "crate", "move_away", "abort", "over", "sweep_over"]:
		_reset_units()
		for index: int in range(units.size()):
			units[index].cell = Vector2i(index, 0)
		warrior.cell = Vector2i(5, 5)
		# 화면 왼쪽 위의 대상이라 왼쪽을 보고 휘두른다. 휩쓸기는 오른쪽을 본다.
		target.cell = Vector2i(6, 5) if case == "sweep" else Vector2i(4, 5)
		target.hit_points = 1000
		target.reaction_left = 0
		if case == "sweep":
			units[3].cell = Vector2i(5, 4)
			units[3].hit_points = 1000
		turns.select_unit(warrior)
		battle.call("_update_turn_ui")
		strikes.clear()
		# 명중굴림은 가장 큰 눈(맞음)이나 1(빗나감)이다. 대상이 둘이거나 두 번 베면 명중·피해를 한 벌 더 굴린다.
		var rolls: Array[int] = [ScriptedDice.attack_sides(warrior)[0], 3]
		if case == "miss":
			rolls = [1]
		elif case in ["cross_slash", "sweep"]:
			rolls.append_array(rolls.duplicate())
		elif case in ["counter", "crate"]:
			rolls = [3]
		elif case in ["abort", "over", "sweep_over"]:
			rolls = []
		var scripted: ScriptedDice = ScriptedDice.new(rolls)
		# 이긴 전투는 전리품을 굴린다. 이 검사가 볼 값이 아니다.
		actions.dice = scripted.then_seeded() if case == "sweep_over" else scripted
		# 굴림이 도는 동안의 자세와 그때까지의 타격 수.
		var waiting: Array[int] = []
		var watch: Callable = func() -> void:
			if battle.dice_view.visible and strikes.is_empty() and sprite.animation.begins_with("attack") and not sprite.is_playing():
				waiting.append(sprite.frame)
		process_frame.connect(watch)
		var side: String = "attack_right" if case == "sweep" else "attack_left"
		var other_result: CombatChecks.RollResult = CombatChecks.RollResult.new()
		other_result.rolls = [5]
		other_result.selected_roll = 5
		other_result.total = 5
		var other_roll: CombatDiceRoll = CombatDiceRoll.save(warrior, 20, other_result, 0, "DC", 9)
		match case:
			"attack", "miss":
				await actions.attack(warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), case == "attack"]], "%s: 칼이 닿는 그림에서 판정: %s" % [case, strikes])
			"cross_slash":
				await actions.cross_slash(warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), true], [side, warrior.swing_strike_frame(), true]],
					"십자 베기는 두 번 모두 칼이 닿는 그림에서 판정: %s" % [strikes])
			"sweep":
				var effects: Node = battle.get("presentation").get("_hit_effects")
				effects.child_entered_tree.connect(on_effect)
				await actions.sweep(warrior, target.cell)
				effects.child_entered_tree.disconnect(on_effect)
				_check(strikes.size() == 2 and not sweeps.is_empty()
					and sweeps.all(func(frame: int) -> bool: return frame == warrior.swing_strike_frame()),
					"휩쓸기의 베기 효과는 처음 내려칠 때 보인다: %s %s" % [strikes, sweeps])
			"background":
				# 먼저 시작한 배경 굴림이 끝나도 자기 명중굴림을 마저 기다린다.
				actions.resolution.show_roll_in_background(other_roll)
				await actions.attack(warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), true]], "배경 굴림이 아니라 명중굴림이 끝난 뒤 내려친다: %s" % [strikes])
			"counter":
				await actions.call("_counter", warrior, target)
				_check(strikes == [[side, warrior.swing_strike_frame(), true]], "반격은 굴림을 기다리지 않고 칼이 닿는 그림에서 맞는다: %s" % [strikes])
			"crate":
				target.cell = Vector2i(0, 9)
				var touched: Array[int] = []
				var on_touch: Callable = func(node: Node) -> void:
					if node.name == &"PropAnimation":
						touched.append(sprite.frame)
				battle.map.child_entered_tree.connect(on_touch)
				await actions.attack_prop(warrior, actions.create_prop(Vector2i(4, 5), "crate"))
				battle.map.child_entered_tree.disconnect(on_touch)
				_check(touched == [warrior.swing_strike_frame()], "상자는 멈추지 않고 휘둘러 칼이 닿는 그림에서 흔들린다: %s" % [touched])
				actions.grid.props.clear()
			"move_away":
				await actions.attack(warrior, target)
				actions.move_to(warrior, Vector2i(6, 5))
				_check(sprite.animation == &"move_right", "칼을 거두는 중에 움직이면 바로 걷는다: %s" % sprite.animation)
				while actions.busy:
					await process_frame
			"over":
				await actions.attack_animation.call(warrior, target)
				for unit: CombatUnit in units:
					if not unit.is_ally:
						unit.hit_points = 0
				await actions.roll_animation.call(other_roll)
				_check(actions.is_over() and sprite.animation == &"idle_left", "전투가 끝났으면 내려치지 않고 자세를 푼다")
			"sweep_over":
				# 칼을 치켜드는 동안 전투가 끝난다. 굴리지 않고 끝나므로 베기 효과도 나지 않는다.
				var over_effects: Node = battle.get("presentation").get("_hit_effects")
				sweeps.clear()
				over_effects.child_entered_tree.connect(on_effect)
				actions.sweep(warrior, target.cell)
				for unit: CombatUnit in units:
					if not unit.is_ally:
						unit.hit_points = 0
				while actions.busy:
					await process_frame
				over_effects.child_entered_tree.disconnect(on_effect)
				_check(strikes.is_empty() and sweeps.is_empty() and sprite.animation.begins_with("idle"),
					"치켜드는 중에 끝난 휩쓸기는 효과 없이 자세를 푼다: %s" % [sweeps])
			"abort":
				await actions.attack_animation.call(warrior, target)
				_check(sprite.frame == CombatUnit.SWING_RAISED_FRAME and not sprite.is_playing(), "굴림 전에는 칼을 치켜들고 멈춘다")
				actions.changed.emit()
				_check(sprite.animation == &"idle_left", "굴림 없이 끝난 동작은 치켜든 자세를 푼다")
		process_frame.disconnect(watch)
		if case in ["attack", "miss", "cross_slash", "sweep"]:
			_check(not waiting.is_empty() and waiting.all(func(frame: int) -> bool: return frame == CombatUnit.SWING_RAISED_FRAME),
				"%s: 굴림이 도는 동안 칼을 치켜든 자세로 기다린다" % case)
		await create_timer(CombatPresentation.duration(warrior.swing_time_left()) + 0.1).timeout
		_check(sprite.animation.begins_with("idle") and warrior.swing_time_left() == 0.0, "%s: 휘두른 뒤 대기로 돌아온다" % case)
	actions.struck.disconnect(on_struck)
	actions.reaction_requested.disconnect(on_reaction)
	_reset_units()
	battle.call("_update_turn_ui")


## 궁수와 마법사는 시위를 당기거나 지팡이를 치켜든 채 굴림을 기다린다. 굴림이 끝나 화살·쐐기돌이 떠나는 그림이 나오는 순간에
## 그림 속 그 자리에서 투사체가 날아가고, 닿을 때 피해가 난다. 상자와 빈 칸은 굴림이 없어 멈추지 않는다.
func _test_ranged_release() -> void:
	print("TST _test_ranged_release %d %s" % [Time.get_ticks_msec(), _digest()])
	battle = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	battle.set("party_kinds", [CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE] as Array[CombatUnit.Kind])
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	await process_frame
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	actions.initialize(units, turns)
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var effects: Node = battle.get("presentation").get("_hit_effects")
	var target: CombatUnit = units[2]
	for actor: CombatUnit in units.slice(0, 2):
		var archer: bool = actor.kind == CombatUnit.Kind.ARCHER
		var action: String = "attack" if archer else "keystone"
		# 오른쪽을 볼 때 그림에서 투사체가 떠나는 자리(칸 표면 기준 논리 px). 궁수는 화살의 가운데, 마법사는 지팡이 위의 쐐기돌이다.
		var point: Vector2 = Vector2(8.5, -11.5) if archer else Vector2(13, -20)
		var sprite: AnimatedSprite2D = actor.get_node("Sprite")
		_check(sprite.sprite_frames.get_frame_count("attack_right") == 6 and sprite.sprite_frames.get_frame_count("attack_left") == 6,
			"궁수·마법사 공격은 좌우 6장: %s" % actor.get_display_name())
		# [방향, 장, 떠난 자리, 떠날 때 대상 HP]와 판정이 난 순간 남아 있던 투사체 수.
		var shots: Array[Array] = []
		var flying: Array[Node] = []
		var strikes: Array[Array] = []
		var on_shot: Callable = func(node: Node) -> void:
			var lob: AnimatedSprite2D = node as AnimatedSprite2D
			if node.name == &"Arrow" or lob != null and "/keystone/" in lob.sprite_frames.get_frame_texture(&"play", 0).resource_path:
				shots.append([String(sprite.animation), sprite.frame, (node as Node2D).position - actor.position - Vector2(0, actor.floor_offset_y), target.hit_points])
				flying.append(node)
		var on_struck: Callable = func(_attacker: CombatUnit, _target: CombatUnit, _cell: Vector2i, hit: bool) -> void:
			strikes.append([hit, flying.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not (node as Node).is_queued_for_deletion()).size()])
		battle.child_entered_tree.connect(on_shot)
		effects.child_entered_tree.connect(on_shot)
		actions.struck.connect(on_struck)
		var cases: Array[String] = ["right", "left", "miss", "crate", "abort"]
		if archer:
			cases.append_array(["empty_cell", "barrage", "bash_after"])
		cases.append("over")
		for case: String in cases:
			for index: int in range(units.size()):
				units[index].cell = Vector2i(index, 0)
				units[index].hit_points = units[index].get_max_hit_points()
				units[index].clear_unit_effects()
				CombatActionRules.restore_combat_uses(units[index])
			actions.grid.props.clear()
			actions.grid.water_cells.clear()
			actor.cell = Vector2i(5, 5)
			var to_left: bool = case != "right"
			target.cell = Vector2i(3, 5) if to_left else Vector2i(7, 5)
			if case == "bash_after":
				target.cell = Vector2i(4, 5)
			target.hit_points = 1000
			target.reaction_left = 0
			ScriptedDice.arrange_turns(turns, units, [actor])
			battle.call("_update_turn_ui")
			shots.clear()
			flying.clear()
			strikes.clear()
			var best: int = ScriptedDice.attack_sides(actor)[0]
			var rolls: Array[int] = [best, 3]
			match case:
				"miss":
					rolls = [1]
				"crate":
					rolls = [3]
				"abort", "over", "bash_after":
					rolls = []
				"empty_cell":
					rolls = [1]
				"barrage":
					actor.aegisal_left = 2
					actor.weapon = actions.loot.make_item("oji_bow", {"attack_bonus": 0, "damage_bonus": 0, "barrage_cap": 2})
					rolls = [best, 3, 3, best, 3, 3]
			actions.dice = ScriptedDice.new(rolls)
			var waiting: Array[Array] = []
			var watch: Callable = func() -> void:
				if battle.dice_view.visible and strikes.is_empty() and not sprite.is_playing():
					waiting.append([String(sprite.animation), sprite.frame])
			process_frame.connect(watch)
			var side: String = "attack_left" if to_left else "attack_right"
			var shot: Array = [side, 2 if archer else 3, point * Vector2(-1, 1) if to_left else point, 1000]
			var place: String = "%s %s" % [actor.get_display_name(), case]
			match case:
				"right", "left", "miss":
					if archer:
						await actions.attack(actor, target)
					else:
						await actions.keystone(actor, target.cell)
					_check(shots == [shot], "%s: 떠나는 그림이 나오는 순간 그림 속 자리에서 한 번 날아간다: %s" % [place, shots])
					_check(strikes == [[case != "miss", 0]], "%s: 투사체가 닿은 뒤에 판정이 난다: %s" % [place, strikes])
					_check(not waiting.is_empty() and waiting.all(func(seen: Array) -> bool: return seen == [side, CombatUnit.SWING_RAISED_FRAME]),
						"%s: 굴림이 도는 동안 겨눈 자세로 기다린다: %s" % [place, waiting])
				"crate":
					target.cell = Vector2i(0, 9)
					var crate: CombatGrid.Prop = actions.create_prop(Vector2i(3, 5), "crate")
					if archer:
						await actions.attack_prop(actor, crate)
					else:
						await actions.keystone(actor, crate.cell)
					_check(shots == [shot] and waiting.is_empty() and strikes == [[true, 0]], "%s: 굴림 없이 바로 쏜다: %s %s" % [place, shots, strikes])
				"empty_cell":
					target.cell = Vector2i(0, 9)
					await actions.trick_arrow(actor, Vector2i(3, 5))
					_check(shots == [shot] and waiting.is_empty(), "%s: 굴림 없이 바로 쏜다: %s" % [place, shots])
				"barrage":
					await actions.arrow_barrage(actor, target)
					_check(shots.size() == 2 and shots.all(func(seen: Array) -> bool: return seen.slice(0, 3) == shot.slice(0, 3))
						and strikes == [[true, 0], [true, 0]], "%s: 발마다 다시 당겨 쏜다: %s %s" % [place, shots, strikes])
					actor.weapon = {}
				"bash_after":
					# 쏜 자세를 거두는 중에 이어서 후려쳐도 활 후려치기 그림으로 바뀌고, 남은 시간은 세지 않는다.
					actor.play_attack()
					await actions.bash_animation.call(actor, target)
					_check(shots.is_empty() and actor.swing_time_left() == 0.0, "%s: 후려치기는 쏘지 않는다: %s" % [place, shots])
				"abort":
					await actions.attack_animation.call(actor, target)
					_check(sprite.frame == CombatUnit.SWING_RAISED_FRAME and not sprite.is_playing() and shots.is_empty(), "%s: 굴림 전에는 쏘지 않는다" % place)
					actions.changed.emit()
					_check(sprite.animation == &"idle_left", "%s: 굴림 없이 끝난 동작은 자세를 푼다" % place)
				"over":
					await actions.attack_animation.call(actor, target)
					for unit: CombatUnit in units:
						if not unit.is_ally:
							unit.hit_points = 0
					var result: CombatChecks.RollResult = CombatChecks.RollResult.new()
					result.rolls = [5]
					result.selected_roll = 5
					result.total = 5
					await actions.roll_animation.call(CombatDiceRoll.save(actor, 20, result, 0, "DC", 9))
					_check(actions.is_over() and shots.is_empty() and sprite.animation == &"idle_left", "%s: 전투가 끝났으면 쏘지 않고 자세를 푼다" % place)
			process_frame.disconnect(watch)
			await create_timer(CombatPresentation.duration(actor.swing_time_left()) + 0.15).timeout
			_check(sprite.animation.begins_with("idle") and actor.swing_time_left() == 0.0, "%s: 쏜 뒤 대기로 돌아온다: %s" % [place, sprite.animation])
		battle.child_entered_tree.disconnect(on_shot)
		effects.child_entered_tree.disconnect(on_shot)
		actions.struck.disconnect(on_struck)
	(battle.get("sounds") as CombatSounds).stop_all()
	battle.queue_free()
	await process_frame


## #624: 이어하기로 연 전투는 처음 배율의 맵 가운데에서 출발해 행동 유닛으로 턴 이동이 돈다.
func _test_camera_follow_restore() -> void:
	print("TST _test_camera_follow_restore %d %s" % [Time.get_ticks_msec(), _digest()])
	var camera: CombatCamera = battle.get_node("Camera") as CombatCamera
	_reset_units()
	battle.set("waiting_for_start", false)
	units[0].cell = Vector2i(0, 0)
	units[1].cell = Vector2i(1, 0)
	# 앞 검사가 입힌 유유자적은 거점에서 얻은 기록이 없어 저장으로 읽히지 않는다(#1169).
	units[1].armor = {}
	battle.call("_update_turn_ui")
	var state: Dictionary = battle.call("combat_state")
	_check(battle.call("restore_combat", state), "저장한 전투 상태를 다시 읽음")
	battle = current_scene.get_node("Battle") as Node2D
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	camera = battle.get_node("Camera") as CombatCamera
	camera.set_process(false)
	_check(camera.is_turning() and _outside_safe(turns.current_unit) > 32.0,
		"이어하기로 연 전투는 맵 가운데에서 출발해 행동 유닛으로 턴 이동을 시작함")
	camera.advance(0.4)
	_check(_outside_safe(turns.current_unit) <= 1.0, "이어하기 뒤 행동 유닛이 안전 영역에 들어옴")
	camera.set_process(true)
	await process_frame


## #503: 실제 1-3(고철로봇-1000)에서 과부하 조건·효과를 켜지기 전부터 읽는다.
func _test_overload_and_water_guidance() -> void:
	print("TST _test_overload_and_water_guidance %d %s" % [Time.get_ticks_msec(), _digest()])
	root.size = Vector2i(1280, 720)
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	battle = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get("progress") as CombatActProgress).stage_index = 2
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var robot: CombatUnit = units[2] if units.size() == 3 else null
	_check(robot != null and robot.kind == CombatUnit.Kind.SCRAP_ROBOT_1000 and units[0].kind == CombatUnit.Kind.WARRIOR,
		"#503 전제조건: 1-3은 아군 전사·궁수와 고철로봇-1000")
	if robot == null or robot.kind != CombatUnit.Kind.SCRAP_ROBOT_1000:
		main.queue_free()
		await process_frame
		return
	var order: Array[CombatUnit] = [units[0], units[1], robot]
	ScriptedDice.arrange_turns(turns, units, order)
	battle.call("_update_turn_ui")
	await process_frame
	hud.show_unit(robot)
	_check("상태: 과부하 대기(HP 20 이하)" in hud.status_text(),
		"켜지기 전 로봇 조회의 상태 줄에 과부하 조건")
	robot.hit_points = 20
	hud.show_unit(robot)
	var status: String = hud.status_text()
	_check("상태: 기절 면역" not in status and "과부하, 기절 면역" in status and "과부하 대기" not in status,
		"켜진 뒤 로봇 상태 줄은 지금처럼 과부하")
	# 가장 긴 상태 줄도 HFlowContainer에서 상태 항목 사이에서만 줄을 바꾼다(단어 중간을 끊지 않음).
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	for kind_name: String in ["burn", "poison"]:
		robot.status_effects.append(CombatUnit.StatusEffect.new(kind_name, units[0], 2))
	robot.pull_cooldown = 1
	hud.set_stats_expanded(true)
	hud.show_unit(robot)
	await process_frame
	var long_status: String = hud.status_text()
	var robot_status_buttons: Array[Button] = hud.status_buttons()
	var status_row_rect: Rect2 = hud.status_row.get_global_rect()
	var wrapped_cleanly: bool = robot_status_buttons.size() == 6 and robot_status_buttons.all(
		func(button: Button) -> bool: return status_row_rect.encloses(button.get_global_rect()))
	_check("기절 면역" in long_status and wrapped_cleanly,
		"가장 긴 상태 줄은 HFlowContainer 항목 단위로 줄바꿈: " + long_status)
	hud.set_stats_expanded(false)
	robot.status_effects.clear()
	robot.pull_cooldown = 0
	robot.hit_points = 20
	hud.show_unit(units[0])
	_check("상태: 없음" in hud.status_text() and "과부하" not in hud.status_text()
		and hud.status_buttons().is_empty(),
		"아군 상태 줄에는 과부하 글이 없고 없음은 호버 대상에서 제외")
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	battle.call("_update_turn_ui")
	var portraits: Dictionary = hud.get("_portraits")
	var robot_lines: PackedStringArray = (portraits[robot] as Button).tooltip_text.split("\n")
	_check(robot_lines.size() == 7 and robot_lines[0] == "고철로봇-1000"
		and robot_lines[1] == "상태: 기절 면역, 밀림 면역"
		and robot_lines[2] == "과부하 (꺼짐)" and robot_lines[3] == "HP 20 이하에서 켜짐"
		and robot_lines[4] == "턴마다: 행동 2번"
		and robot_lines[5] == "턴 시작: 자신은 피해 2, 주변의 모든 유닛은 화상 1중첩 (판정 없음)"
		and robot_lines[6] == "물 칸: 화상이 걸리지 않고 풀림",
		"로봇 초상 호버는 이름과 상태 아래 과부하 조건·효과·물 칸 규칙: " + " | ".join(robot_lines))
	for ally: CombatUnit in [units[0], units[1]]:
		var text: String = (portraits[ally] as Button).tooltip_text
		_check(text == ally.get_display_name(), "상태가 없는 아군 초상 호버는 이름만: " + text)
	units[0].fallen = true
	battle.call("_update_turn_ui")
	_check((portraits[units[0]] as Button).tooltip_text == units[0].get_display_name() + "\n상태: 넘어짐", "초상 호버에 걸린 상태: " + (portraits[units[0]] as Button).tooltip_text)
	units[0].fallen = false
	robot.hit_points = 20
	battle.call("_update_turn_ui")
	_check("\n과부하 (켜짐)\nHP 20 이하에서 켜짐\n" in (portraits[robot] as Button).tooltip_text,
		"켜진 뒤 로봇 초상 호버는 켜짐 표시")
	robot.hit_points = robot.get_max_hit_points()
	robot.overloaded = false
	# 물 칸 규칙은 그 칸에 서기 전, 걷기의 첫 우클릭과 점프의 첫 좌클릭 미리보기에서 읽는다. 1-3의 물은 (4,9)·(4,10)이다.
	units[0].cell = Vector2i(2, 10)
	units[1].cell = Vector2i(1, 8)
	robot.cell = Vector2i(8, 1)
	battle.call("_update_turn_ui")
	await process_frame
	# #624: 이 검사는 화면 좌표로 칸을 누른다. 따라가기를 손 조작(C 키)으로 멈추고 가운데에 세운다.
	(battle.get_node("Camera") as CombatCamera).reset()
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var water: Vector2i = Vector2i(4, 10)
	var dry: Vector2i = Vector2i(2, 9)
	var water_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(water)
	var dry_point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(dry)
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var note: String = "물 칸: 화상 해제 · 새 화상 걸리지 않음\n물: 명중굴림 불리"
	_check(water in actions.grid.water_cells and dry not in actions.grid.water_cells, "#503 전제조건: 1-3 물 칸 배치")
	await _click(water_point, MOUSE_BUTTON_RIGHT)
	_check(selection.preview_cell == water and units[0].cell == Vector2i(2, 10)
		and hud.preview_label.visible and hud.preview_label.text == note,
		"물 칸 걷기 첫 우클릭은 이동하지 않고 물 칸 화상 규칙을 보임: " + hud.preview_label.text)
	await _click(dry_point, MOUSE_BUTTON_RIGHT)
	_check(selection.preview_cell == dry and units[0].cell == Vector2i(2, 10) and not hud.preview_label.visible,
		"물이 아닌 칸 걷기 미리보기는 지금처럼 안내를 숨김")
	hud.action_selected.emit("jump")
	await _click(water_point)
	_check(selection.preview_cell == water and units[0].cell == Vector2i(2, 10) and hud.preview_label.visible
		and hud.preview_label.text.begins_with("점프\n이동력 2\n")
		and "\n" + note + "\n" in hud.preview_label.text,
		"물 칸 점프 첫 좌클릭은 점프 안내에 물 칸 화상 규칙: " + hud.preview_label.text)
	await _click(dry_point)
	_check(selection.preview_cell == dry and hud.preview_label.text.begins_with("점프\n")
		and "물 칸" not in hud.preview_label.text, "물이 아닌 칸 점프 안내는 그대로: " + hud.preview_label.text)
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.08).timeout
	main.queue_free()
	await process_frame


func _test_spawned_portrait_input() -> void:
	print("TST _test_spawned_portrait_input %d %s" % [Time.get_ticks_msec(), _digest()])
	root.size = Vector2i(1280, 720)
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	battle = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get("progress") as CombatActProgress).stage_index = 6
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var initial_units: Array[CombatUnit] = units.duplicate()
	var initial_allies: int = units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally).size()
	var initial_spiderlings: int = units.filter(func(unit: CombatUnit) -> bool:
		return not unit.is_ally and unit.kind == CombatUnit.Kind.SPIDERLING).size()
	var initial_mothers: int = units.filter(func(unit: CombatUnit) -> bool:
		return not unit.is_ally and unit.kind == CombatUnit.Kind.MOTHER_SPIDER).size()
	var initial_fogs: int = units.filter(func(unit: CombatUnit) -> bool:
		return not unit.is_ally and unit.kind == CombatUnit.Kind.FOG_SPIDER).size()
	var initial_ready: bool = (units.size() == 11 and initial_allies == 2
		and initial_spiderlings == 6 and initial_mothers == 1 and initial_fogs == 2
		and units[0].is_ally and units[0].kind == CombatUnit.Kind.WARRIOR
		and units[1].is_ally and units[1].kind == CombatUnit.Kind.ARCHER)
	_check(initial_ready,
		"소환 전제조건: 3-1 아군2·새끼6·엄마거미1·독안개 거미2")
	if not initial_ready:
		main.queue_free()
		await process_frame
		return
	var scroll: ScrollContainer = hud.get_node("OrderScroll") as ScrollContainer
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1280, 720)]:
		root.size = size
		await process_frame
		await process_frame
		var visible_bar: Rect2 = scroll.get_global_rect().intersection(hud.order_bar.get_global_rect())
		_check((hud.get("_portraits") as Dictionary).size() == 11 and hud.order_bar.size.x > scroll.size.x
			and scroll.get_h_scroll_bar().is_visible_in_tree() and visible_bar.has_area()
			and not visible_bar.intersects((hud.get_node("UnitDetails") as Control).get_global_rect()),
			"%s: 3-1 시작 초상11개가 넘쳐도 보이는 턴 순서 바는 정보 패널과 겹치지 않고 가로 스크롤" % size)
		# #960: 얇은 테마 스크롤바로 바 높이 44를 지키고, 바에 걸친 초상은 반쯤 잘리지 않고 다 보인다.
		var scroll_rect: Rect2 = scroll.get_global_rect()
		var cut: Array[Rect2] = []
		for portrait: Button in (hud.get("_portraits") as Dictionary).values():
			var portrait_rect: Rect2 = portrait.get_global_rect()
			if scroll_rect.intersects(portrait_rect) and not scroll_rect.encloses(portrait_rect):
				cut.append(portrait_rect)
		_check(scroll.scroll_horizontal == 0 and scroll_rect.size.y == 44.0 and scroll_rect.size.x <= 252.0
			and scroll.get_h_scroll_bar().theme_type_variation == &"OrderScrollBar" and cut.is_empty(),
			"%s: 턴 순서 바 %s의 스크롤바는 얇고 반쯤 잘린 초상이 없음 %s" % [size, scroll_rect, cut])
		# #255/#910: 상단 중앙 턴 순서 바의 오른쪽 끝 흐림과 우측 유닛 카드 비겹침.
		_check(scroll.scroll_hint_mode == ScrollContainer.SCROLL_HINT_MODE_BOTTOM_AND_RIGHT
			and scroll.get_global_rect().end.x <= (hud.get_node("UnitDetails") as Control).get_global_rect().position.x,
			"%s: 턴 순서 바 오른쪽 끝 흐림과 우측 유닛 카드 비겹침" % size)
	# 방향키로 가려진 초상에 가면 띠가 따라가고, 차례가 바뀌면 현재 차례로 돌아온다.
	var order_portraits: Dictionary = hud.get("_portraits")
	var ordered: Array[CombatUnit] = turns.ordered_units
	var last_portrait: Button = order_portraits[ordered.back()]
	var current_portrait: Button = order_portraits[turns.current_unit]
	var in_strip: Callable = func(portrait: Button) -> bool:
		var strip: Rect2 = scroll.get_global_rect()
		var shown: Rect2 = portrait.get_global_rect()
		return shown.position.x >= strip.position.x and shown.end.x <= strip.end.x
	_check(not in_strip.call(last_portrait), "순서 띠 재현 조건: 마지막 초상이 가려짐")
	last_portrait.grab_focus()
	await process_frame
	await process_frame
	_check(in_strip.call(last_portrait) and not in_strip.call(current_portrait), "가려진 초상에 포커스가 가면 띠가 따라감")
	hud.set("_shown_current", null)
	hud.refresh(turns, true)
	await process_frame
	await process_frame
	_check(in_strip.call(last_portrait), "초상을 고르는 중에는 차례가 바뀌어도 띠를 옮기지 않음")
	last_portrait.release_focus()
	hud.set("_shown_current", null)
	hud.refresh(turns, true)
	await process_frame
	await process_frame
	_check(in_strip.call(current_portrait), "차례가 바뀌면 가려졌던 현재 차례 초상을 다시 보임")
	scroll.scroll_horizontal = 0
	# #960: 고정 순서로 같은 묶음 안·묶음 경계에서 끊는 폭과, 넘침이 풀리면 폭 252로 돌아오는지 본다.
	var shown_order: Array[CombatUnit] = turns.ordered_units.duplicate()
	var allies: Array[CombatUnit] = []
	allies.assign(units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally))
	var enemies: Array[CombatUnit] = []
	enemies.assign(units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally))
	var in_group: Array[CombatUnit] = []
	in_group.assign(allies + enemies)
	var across_groups: Array[CombatUnit] = []
	across_groups.assign(enemies.slice(0, 6) + allies.slice(0, 1) + enemies.slice(6) + allies.slice(1))
	var few: Array[CombatUnit] = []
	few.assign(allies + enemies.slice(0, 2))
	var fixtures: Array[Array] = [
		[in_group, 242.0, "같은 묶음 안에서 끊으면 초상 사이 틈까지"],
		[across_groups, 234.0, "묶음 경계에서 끊으면 앞 묶음 테두리 끝까지"],
	]
	for fixture: Array in fixtures:
		ScriptedDice.arrange_turns(turns, units, fixture[0] as Array[CombatUnit])
		battle.call("_update_turn_ui")
		await process_frame
		await process_frame
		_check(is_equal_approx(scroll.size.x, fixture[1] as float), "%s: 폭 %s" % [fixture[2], scroll.size.x])
	var saved_hit_points: Array[int] = []
	for enemy: CombatUnit in enemies:
		saved_hit_points.append(enemy.hit_points)
	for enemy: CombatUnit in enemies.slice(2):
		enemy.hit_points = 0
	ScriptedDice.arrange_turns(turns, units, few)
	battle.call("_update_turn_ui")
	await process_frame
	await process_frame
	_check(hud.order_bar.get_child_count() > 0 and scroll.size.x == 252.0 and hud.order_bar.size.x <= 252.0,
		"넘침이 풀리면 턴 순서 바 폭 252로 돌아옴: %s" % scroll.size.x)
	for index: int in enemies.size():
		enemies[index].hit_points = saved_hit_points[index]
	ScriptedDice.arrange_turns(turns, units, shown_order)
	battle.call("_update_turn_ui")
	await process_frame
	# 고철로봇의 긴 상태 줄도 정보 패널을 왼쪽으로 넓히지 않고 줄을 바꾼다.
	var status_unit: CombatUnit = units[2]
	var status_kind: CombatUnit.Kind = status_unit.kind
	status_unit.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	status_unit.overloaded = true
	status_unit.pull_cooldown = 1
	status_unit.aegisal_left = 12
	for stack: int in range(3):
		status_unit.status_effects.append(CombatUnit.StatusEffect.new("burn", status_unit, 2))
		status_unit.status_effects.append(CombatUnit.StatusEffect.new("poison", status_unit, 2))
	hud.show_unit(status_unit)
	await process_frame
	await process_frame
	_check(not scroll.get_global_rect().intersects((hud.get_node("UnitDetails") as Control).get_global_rect())
		and not (hud.preview_label.visible and (hud.get_node("UnitDetails/UnitPanel") as Control).get_global_rect().intersects(
			hud.preview_label.get_global_rect())), "긴 상태 줄도 정보 패널이 턴 순서 바를 가리지 않음")
	status_unit.kind = status_kind
	status_unit.overloaded = false
	status_unit.pull_cooldown = 0
	status_unit.aegisal_left = 0
	status_unit.status_effects.clear()
	var spawn_events: Array[int] = [0]
	actions.logged.connect(func(message: String) -> void:
		if " 1마리를 낳음" in message:
			spawn_events[0] += 1)
	actions.movement_animation = Callable()
	actions.attack_animation = Callable()
	actions.dice.seed = 109
	units[0].hit_points = 1000
	units[1].hit_points = 1000
	print("[HUD_FIXTURE] 통제된 소환 검사: 아군HP1000·직접AI호출, native 입력·전투_process 검증 제외")
	var spawn_order: Array[CombatUnit] = units.slice(2)
	spawn_order.append_array([units[1], units[0]])
	ScriptedDice.arrange_turns(turns, units, spawn_order)
	var ai: CombatEnemyAi = battle.get("enemy_ai") as CombatEnemyAi
	for step: int in range(200):
		var actor: CombatUnit = turns.current_unit
		if actor.is_ally and units.size() >= 15:
			break
		if not actor.is_ally:
			units[0].reaction_left = 0
			units[1].reaction_left = 0
			await ai.play_turn(actor, actions)
		if turns.current_unit == actor:
			turns.end_turn()
	for frame: int in range(4):
		await process_frame
	var fixture_failures: int = failures
	_check(units.size() == 15 and turns.current_unit == units[1],
		"실제3-1 AI가 새끼 4마리(상한 10마리까지)를 생성한 뒤 궁수 턴에서 누적 초상 입력 검사")
	var portraits: Dictionary = hud.get("_portraits")
	var spawned: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if unit not in initial_units:
			spawned.append(unit)
	_check(spawn_events[0] == 4 and spawned.size() == 4
		and spawned.all(func(unit: CombatUnit) -> bool:
			return not unit.is_ally and unit.kind == CombatUnit.Kind.SPIDERLING),
		"소환 전제조건: 소환 로그4건과 실제 새 개체4개 일치(새끼 거미 상한 10)")
	_check(portraits.size() == 15 and units.all(func(unit: CombatUnit) -> bool: return portraits.has(unit)),
		"소환 전제조건: 살아 있는 각 유닛과 초상15개 일치")
	if failures != fixture_failures:
		main.queue_free()
		await process_frame
		return
	var resources: Array[int] = [units[0].movement_left, units[0].action_left,
		units[0].bonus_action_left, units[0].reaction_left, units[1].movement_left,
		units[1].action_left, units[1].bonus_action_left, units[1].reaction_left]
	_check(resources == [int(CombatUnitDefinitions.ALLY_WARRIOR["movement"]), 1, 1, 0,
		int(CombatUnitDefinitions.ALLY_ARCHER["movement"]), 1, 1, 0],
		"소환 전제조건: 새 라운드의 두 아군 자원은 가득, 적 턴에 쓴 반응은 자기 묶음 확정까지 비어 있음")
	if failures != fixture_failures:
		main.queue_free()
		await process_frame
		return
	# 포인터로 오른쪽 끝까지 이동한 뒤 가려졌던 아군 초상을 선택한다.
	for step: int in range(40):
		await _click(scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_RIGHT)
	await _click((portraits[units[0]] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and hud.unit_label.text == "아군 전사",
		"새끼가 누적되어도 오른쪽 아군 초상을 스크롤하고 실제 클릭으로 조작 전환")
	_check(resources == [units[0].movement_left, units[0].action_left, units[0].bonus_action_left,
		units[0].reaction_left, units[1].movement_left, units[1].action_left,
		units[1].bonus_action_left, units[1].reaction_left], "소환 후 아군 초상 전환은 두 아군 턴 자원 보존")
	for step: int in range(40):
		await _click(scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_LEFT)
	var enemy: CombatUnit = turns.ordered_units.front()
	await _click((portraits[enemy] as Button).get_global_rect().get_center())
	_check(turns.current_unit == units[0] and hud.unit_label.text == enemy.get_display_name(),
		"반대쪽 끝의 적 초상도 스크롤하고 조회하며 아군 조작 유지")
	_check(resources == [units[0].movement_left, units[0].action_left, units[0].bonus_action_left,
		units[0].reaction_left, units[1].movement_left, units[1].action_left,
		units[1].bonus_action_left, units[1].reaction_left], "소환 후 스크롤·적 조회는 두 아군 턴 자원 보존")
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.08).timeout
	main.queue_free()
	await process_frame


func _click(point: Vector2, button_index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var already_busy: bool = actions.busy
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_index = button_index
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
	for frame: int in range(600):
		var moving: bool = false
		for unit: CombatUnit in units:
			moving = moving or unit.is_moving
		if not moving and not battle.has_node("Arrow") and (not actions.busy or already_busy or hud.reaction_dialog.visible):
			return
		await process_frame
	_check(false, "포인터 입력 후 연출이 제한 시간 안에 끝나지 않음")


func _test_action_animations() -> void:
	print("TST _test_action_animations %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	var origin: Vector2 = units[0].position
	var finished: Array[bool] = [false]
	_animated_move(units[0], Vector2i(4, 2), finished)
	_check(actions.busy and units[0].is_moving and units[0].cell == Vector2i(4, 4)
		and units[0].movement_left == 3, "이동 연출 시작은 입력 잠금, 논리 칸·이동력 유지")
	hud.end_button.pressed.emit()
	hud.unit_selected.emit(units[1])
	hud.result_button.pressed.emit()
	_check(turns.current_unit == units[0] and battle.progress.stage_index == 0,
		"이동 중 턴 종료·유닛 전환·스테이지 전환 거부")
	await process_frame
	await process_frame
	await process_frame
	var intermediate: Vector2 = units[0].position
	battle.call("_update_turn_ui")
	_check(units[0].position == intermediate and units[0].position != origin,
		"이동 중 UI 갱신은 실제 중간 위치를 되돌리지 않음")
	while not finished[0]:
		await process_frame
	_check(units[0].cell == Vector2i(4, 2) and units[0].movement_left == 1
		and units[0].position == (battle.get_node("Map") as TileMapLayer).map_to_local(units[0].cell)
		and not units[0].is_moving and units[0].body_offset_y == 0.0 and not actions.busy,
		"두 사각 칸 이동은 도착 후 자원 갱신과 몸통·입력 복구")
	for side: bool in [true, false]:
		_reset_units()
		var actor: CombatUnit = units[1] if side else units[3]
		var target: CombatUnit = units[2] if side else units[0]
		actor.cell = Vector2i(1, 4) if side else Vector2i(4, 4)
		target.cell = Vector2i(4, 4) if side else Vector2i(1, 4)
		(units[0] if side else units[2]).cell = Vector2i(9, 9)
		(units[3] if side else units[1]).cell = Vector2i(0, 0)
		target.reaction_left = 0
		if side:
			turns.select_unit(actor)
		else:
			while turns.current_unit != actor:
				turns.end_turn()
		battle.call("_update_turn_ui")
		actions.dice = ScriptedDice.new([20 if side else 10, 2], ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
		var hp: int = target.hit_points
		finished[0] = false
		var seen: Dictionary = _watch_arrow(target)
		_animated_attack(actor, target, finished)
		_check(actions.busy and not battle.has_node("Arrow"),
			"시위를 당긴 첫 공격 프레임에는 날아가는 화살이 아직 없음: %s" % side)
		_check(not actions.can_move(actor, Vector2i(2, 4)) and not actions.can_use(actor, "attack")
			and not await actions.attack(actor, target), "공격 연출 중 중복 입력 거부")
		_check(await _arrow_released(seen, finished) and seen["busy"] and seen["hp"] == hp,
			"아군·적 궁수 기본 공격은 비행 중 피해 적용 전: %s" % side)
		# 두 궁수 모두 공격 그림에서 시위에 건 화살의 자리(아군 64px 그림 (49, 25), 풋내기 왼쪽 그림 (20, 22))에서 쏜다.
		var muzzle: Vector2 = Vector2(8.5, -11.5) if side else Vector2(-6, -13)
		_check(seen.get("origin") == actor.position + Vector2(
			0, actor.floor_offset_y) + muzzle,
			"실제 도트 활의 손잡이 높이 출발점과 좌우를 화살에 적용: %s" % side)
		while not finished[0]:
			await process_frame
		await process_frame
		_check(target.hit_points < hp and actor.action_left == 0
			and not battle.has_node("Arrow")
			and not actions.busy, "화살 도착 후 피해·비용 처리와 투사체 정리")
	_reset_units()
	units[1].cell = Vector2i(1, 4)
	units[2].cell = Vector2i(4, 4)
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	actions.dice = _dice_for_miss(units[1])
	finished[0] = false
	var missed_arrow: Dictionary = _watch_arrow(units[2])
	_animated_attack(units[1], units[2], finished)
	_check(await _arrow_released(missed_arrow, finished), "확정 빗나감에도 화살 비행 표시")
	while not finished[0]:
		await process_frame
	_check(units[2].hit_points == units[2].get_max_hit_points() and units[1].action_left == 0,
		"빗나감은 비행 후 행동만 소비하고 피해 없음")
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(9, 9)
	units[3].cell = Vector2i(1, 4)
	while turns.current_unit != units[3]:
		turns.end_turn()
	battle.call("_update_turn_ui")
	actions.dice = ScriptedDice.new([10, 2], ScriptedDice.attack_sides(units[3]) + ScriptedDice.damage_sides(units[3]))
	var reactions: Array[int] = [0]
	var on_reaction: Callable = func(_kind: String, _prompt: String) -> void:
		reactions[0] += 1
		hud.reaction_dialog.get_cancel_button().pressed.emit()
	actions.reaction_requested.connect(on_reaction)
	await actions.attack(units[3], units[0])
	await process_frame
	# 흘려내기를 제거해 맞는 아군 전사에게 묻는 반응이 없다.
	_check(reactions[0] == 0 and units[0].hit_points < units[0].get_max_hit_points()
		and not actions.busy and not hud.reaction_dialog.visible,
		"적 화살 명중은 반응 확인 없이 피해를 주고 전투를 정상 재개")
	actions.reaction_requested.disconnect(on_reaction)
	_reset_units()
	actions.dice = CombatDice.new()
	actions.dice.seed = 100
	for actor: CombatUnit in [units[0], units[1]]:
		_reset_units()
		actions.grid.props.clear()
		actions.floor_loot.clear()
		actor.cell = Vector2i(5, 5)
		(units[1] if actor == units[0] else units[0]).cell = Vector2i(0, 0)
		units[2].cell = Vector2i(8, 8)
		units[3].cell = Vector2i(9, 9)
		turns.select_unit(actor)
		actor.facing_left = false
		var crate: CombatGrid.Prop = actions.create_prop(Vector2i(4, 5), "crate")
		battle.call("_update_turn_ui")
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = battle.map.get_global_transform_with_canvas() * (
			battle.map.map_to_surface(crate.cell) + Vector2(0, -8))
		var saw_impact: Array[bool] = [false]
		var on_impact: Callable = func(node: Node) -> void:
			if node.name == &"PropAnimation":
				saw_impact[0] = true
				_check(crate.hit_points == 6 and actor.action_left == 1, "상자 연출 생성은 피해·비용 확정 전")
		battle.map.child_entered_tree.connect(on_impact)
		var crate_arrow: Dictionary = _watch_arrow(null)
		battle.call("_unhandled_input", event)
		battle.call("_unhandled_input", event)
		var sprite: AnimatedSprite2D = actor.get_node("Sprite") as AnimatedSprite2D
		_check(actions.busy and actor.facing_left and sprite.animation == &"attack_left"
			and crate.hit_points == 6, "상자 공격은 방향·공격 자세를 먼저 표시하고 입력을 잠근다")
		if actor.kind == CombatUnit.Kind.ARCHER:
			_check(await _arrow_released(crate_arrow, [false]), "궁수의 상자 공격에도 실제 화살이 비행한다")
		else:
			battle.child_entered_tree.disconnect(crate_arrow["_callable"])
		while actions.busy:
			if battle.map.has_node("PropAnimation"):
				_check(crate.hit_points == 6 and actor.action_left == 1, "상자 연출 중 판정·비용은 아직 적용하지 않음")
				battle.call("_unhandled_input", event)
			await process_frame
		await process_frame
		battle.map.child_entered_tree.disconnect(on_impact)
		_check(saw_impact[0] and not battle.map.has_node("PropAnimation"), "물체 피격 연출을 보이고 임시 노드를 정리")
		_check(actor.action_left == 0 and crate.hit_points < 6 and not battle.has_node("Arrow"),
			"상자 공격 연출 뒤 기존 피해·행동 비용과 화살 정리를 유지한다")
	actions.grid.props.clear()
	_reset_units()


func _test_rock_preview_guidance() -> void:
	print("TST _test_rock_preview_guidance %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	var actor: CombatUnit = units[0]
	var origin: Vector2i = Vector2i(5, 5)
	var directions: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	var labels: Array[String] = ["오른쪽 아래", "왼쪽 아래", "왼쪽 위", "오른쪽 위"]
	for index: int in range(directions.size()):
		actions.grid.props.clear()
		var direction: Vector2i = directions[index]
		actor.cell = origin - direction
		units[1].cell = Vector2i.ZERO
		units[2].cell = origin + direction * 2
		units[3].cell = Vector2i(9, 9)
		var rock: CombatGrid.Prop = actions.create_prop(origin, "rock")
		battle.call("_on_action_selected", "attack")
		await _click(battle.map.get_global_transform_with_canvas() * (battle.map.map_to_surface(origin) + Vector2(0, -8)))
		_check(labels[index] in hud.preview_label.text and "방향 " not in hud.preview_label.text,
			"바위 미리보기는 화면 방향을 표시: " + labels[index])
		_check("3칸 · 끝까지 굴러가 멈춤" in hud.preview_label.text and "적 피해 4: " + units[2].get_display_name() in hud.preview_label.text
			and "좌클릭 한 번 더: 굴리기" in hud.preview_label.text,
			"네 방향에서 거리·충돌 대상·피해와 다시 누르는 까닭을 보임")
		_check(actor.action_left == 1 and rock.cell == origin and units[2].hit_points == units[2].get_max_hit_points(),
			"첫 클릭은 바위·HP·행동을 변경하지 않음")
		actions.grid.blocked_cells.append(origin + direction)
		battle.call("_update_turn_ui")
		_check(labels[index] in hud.preview_label.text and "0칸 · 벽에 막혀 멈춤" in hud.preview_label.text and "피해 4" not in hud.preview_label.text, "즉시 정지해도 방향·거리·정지 원인 보존")
		actions.grid.blocked_cells.erase(origin + direction)
	actions.grid.props.clear()
	_reset_units()


## 휩쓸기(#426): 주변 칸을 좌클릭하면 영향 칸과 대상별 명중률을 보이고, 같은 칸을 다시 좌클릭하면 실행한다.
func _test_sweep_input() -> void:
	print("TST _test_sweep_input %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	actions.grid.props.clear()
	var actor: CombatUnit = units[0]
	var map: TileMapLayer = battle.map
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	actor.cell = Vector2i(4, 4)
	units[1].cell = Vector2i(3, 5)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(4, 3)
	battle.call("_update_turn_ui")
	battle.call("_on_action_selected", "sweep")
	var overlays: Array = map.get("_overlays")
	_check(selection.selected_action == "sweep" and "정면으로 삼을 주변 칸" in hud.preview_label.text
		and overlays.size() == 8, "휩쓸기를 고르면 안내와 고를 수 있는 주변 8칸을 보임")
	_check(overlays.all(func(overlay: Polygon2D) -> bool: return overlay.color == (overlays[0] as Polygon2D).color),
		"고를 수 있는 주변 칸은 기본 공격 대상과 관계없이 같은 색")
	await _click(units[2].get_global_transform_with_canvas() * Vector2(0, units[2].floor_offset_y))
	_check(selection.preview_cell == units[2].cell and units[2].is_previewed and units[3].is_previewed
		and actor.action_left == 1, "적 칸을 눌러도 그 칸을 정면으로 미리보기")
	# 전사 자신의 스프라이트가 주변 칸 바닥에 걸쳐도 마름모 칸 위치로 그 칸을 고른다(#735).
	var covered_cell: Vector2i = actor.cell - Vector2i(1, 0)
	var covered: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(covered_cell)
	await _click(covered)
	_check(selection.preview_cell == covered_cell, "자기 스프라이트가 걸친 주변 칸도 마름모 클릭으로 정면 미리보기")
	# 빈 칸 (4, 5)를 정면으로 두면 왼쪽 옆 (5, 4)의 적만 맞고 앞오른쪽 (3, 5)의 아군은 맞지 않는다.
	var facing: Vector2i = Vector2i(4, 5)
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(facing)
	await _click(point)
	var chance: String = "%s %.1f%%" % [units[2].get_display_name(), actions.sweep_chance(actor, units[2]) * 100.0]
	overlays = map.get("_overlays")
	_check(selection.preview_cell == facing and chance in hud.preview_label.text and "시계방향 명중률" in hud.preview_label.text
		and overlays.size() == actions.grid.sweep_cells(actor.cell, facing).size() and units[2].is_previewed
		and not units[1].is_previewed and not units[3].is_previewed and actor.action_left == 1,
		"빈 칸 첫 좌클릭은 영향 칸과 대상별 명중률 미리보기: " + hud.preview_label.text)
	var saved_dice: CombatDice = actions.dice
	actions.dice = ScriptedDice.new([15, 8], [20, 20])
	await _click(point)
	_check(units[2].hit_points == units[2].get_max_hit_points() - 4 and actor.action_left == 0
		and units[1].hit_points == units[1].get_max_hit_points() and selection.selected_action == "attack",
		"같은 칸을 다시 좌클릭하면 실행: ⌈8 ÷ 2⌉ 피해, 아군 제외")
	actions.dice = saved_dice
	# #407 답 5a: 반달에 적이 없어도 같은 칸을 다시 좌클릭하면 실행하고 행동을 소비한다.
	# 정면은 바닥 타일이 없는 낭떠러지 칸으로 둔다. 칠한 칸이면 눌러서 고를 수 있어야 한다.
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	actor.action_left = 1
	facing = Vector2i(3, 4)
	var tile_source: int = map.get_cell_source_id(facing)
	var tile_atlas: Vector2i = map.get_cell_atlas_coords(facing)
	map.erase_cell(facing)
	actions.grid.pits = [facing]
	battle.call("_on_action_selected", "sweep")
	point = map.get_global_transform_with_canvas() * map.map_to_surface(facing)
	await _click(point)
	_check(selection.preview_cell == facing and "맞을 적이 없음" in hud.preview_label.text
		and "좌클릭 한 번 더: 베기" in hud.preview_label.text and actor.action_left == 1,
		"타일 없는 낭떠러지 정면도 첫 좌클릭에 빈 반달 실행 안내와 함께 미리보기: " + hud.preview_label.text)
	await _click(point)
	_check(actor.action_left == 0 and selection.selected_action == "attack", "빈 반달도 같은 칸을 다시 좌클릭하면 실행")
	actions.grid.pits.clear()
	map.set_cell(facing, tile_source, tile_atlas)
	_reset_units()


## 효시(#500): 아무 칸이나 좌클릭해 방향을 고르면 겨눈 선과 띠, 대상별 의지 내성 성공률을 보이고, 같은 칸을 다시 좌클릭하면 실행한다.
func _test_whistle_input() -> void:
	print("TST _test_whistle_input %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	actions.grid.props.clear()
	var actor: CombatUnit = units[1]
	var map: TileMapLayer = battle.map
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	turns.select_unit(actor)
	actor.cell = Vector2i(4, 4)
	units[0].cell = Vector2i(6, 5)
	units[2].cell = Vector2i(6, 4)
	units[3].cell = Vector2i(6, 8)
	battle.call("_update_turn_ui")
	var button: Button = (hud.get("_actions") as Dictionary)["whistle"] as Button
	_check(button.icon != null and "DC 11" in hud.action_tooltip_text("whistle") and "전투마다 1회 · 1회 남음" in hud.action_tooltip_text("whistle")
		and "산만함 2턴" in hud.action_tooltip_text("whistle")
		and "산만함: 명중과 내성이 불리" in hud.action_tooltip_text("whistle"),
		"효시 버튼은 아이콘과 호버(DC·횟수·산만함 효과)를 가짐: " + hud.action_tooltip_text("whistle").replace("\n", " | "))
	await _hover_point(Vector2(-4000, -4000))
	battle.call("_on_action_selected", "whistle")
	var overlays: Array = map.get("_overlays")
	_check(selection.selected_action == "whistle" and "방향만 정함" in hud.preview_label.text and "띠 안의 적 1명" in hud.preview_label.text
		and selection.preview_cell == Vector2i(-1, -1)
		and overlays.size() == actions.grid.band_cells(actor.cell, units[2].cell).size() + 1,
		"효시를 고르면 마우스를 올리기 전에도 가장 가까운 적 쪽으로 닿는 띠를 보기로 보임: " + hud.preview_label.text)
	# 누르기 전에도 마우스가 올라간 먼 칸 쪽으로 겨눈 선과 띠, 적 수를 보인다. 동쪽 세 줄에는 (6, 4)의 적만 있다.
	await _hover_point(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(7, 4)))
	_check(selection.preview_cell == Vector2i(-1, -1) and "띠 안의 적 1명" in hud.preview_label.text and map.has_node("AimLine")
		and overlays.size() == actions.grid.band_cells(actor.cell, Vector2i(7, 4)).size() + 1,
		"마우스만 올려도 겨눈 선과 띠, 적 수를 표시: " + hud.preview_label.text)
	var facing: Vector2i = Vector2i(5, 4)
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(facing)
	await _click(point)
	overlays = map.get("_overlays")
	var chance: String = CombatActionRules.save_chance_text(actor, units[2], "whistle")
	_check(selection.preview_cell == facing and chance in hud.preview_label.text and "의지 내성 성공률" in hud.preview_label.text
		and overlays.size() == actions.grid.band_cells(actor.cell, facing).size() + 1 and units[2].is_previewed
		and not units[0].is_previewed and not units[3].is_previewed and actor.action_left == 1,
		"첫 좌클릭은 띠와 대상별 의지 내성 성공률 미리보기: " + hud.preview_label.text)
	var aim_line: Line2D = map.get_node_or_null("AimLine") as Line2D
	var toward: Vector2 = map.map_to_local(facing) - map.map_to_local(actor.cell)
	_check(aim_line != null and aim_line in overlays and aim_line.points.size() >= 2
		and (aim_line.points[-1] - aim_line.points[0]).normalized().is_equal_approx(toward.normalized()),
		"고정한 방향으로 겨눈 선을 그림")
	var aim_line_points: PackedVector2Array = aim_line.points if aim_line != null else PackedVector2Array()
	await _hover_point(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(4, 2)))
	_check(selection.preview_cell == facing and chance in hud.preview_label.text and map.has_node("AimLine")
		and (map.get_node("AimLine") as Line2D).points == aim_line_points, "고정한 뒤에는 마우스를 옮겨도 겨눈 선이 그대로임")
	var saved_dice: CombatDice = actions.dice
	actions.dice = ScriptedDice.new([2], [units[2].get_ability_sides(CombatUnit.Ability.WILL)])
	await _click(point)
	_check(units[2].distracted_turns == 2 and actor.action_left == 0 and actor.whistle_left == 0 and units[0].distracted_turns == 0
		and selection.selected_action == "attack", "같은 칸을 다시 좌클릭하면 실행: 띠 안의 적만 산만함, 아군 제외")
	hud.show_unit(units[2])
	_check("산만함 2턴" in hud.status_text(), "유닛 패널 상태 줄에 산만함 2턴: " + hud.status_text())
	actions.dice = saved_dice
	# 먼 칸도 방향이 된다. 궁수 자신의 칸을 누르면 미리보기만 지운다. 적이 없는 방향도 안내와 함께 고를 수 있다.
	actor.action_left = 1
	actor.whistle_left = 1
	units[2].distracted_turns = 0
	units[2].distracted_source = null
	battle.call("_on_action_selected", "whistle")
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(7, 4)))
	_check(selection.preview_cell == Vector2i(7, 4) and chance in hud.preview_label.text and actor.action_left == 1,
		"주변이 아닌 먼 칸도 방향이 됨: " + hud.preview_label.text)
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(actor.cell))
	_check(selection.preview_cell == Vector2i(-1, -1) and actor.action_left == 1, "궁수 자신의 칸은 방향이 될 수 없음")
	units[2].cell = Vector2i(8, 8)
	units[0].cell = Vector2i(0, 0)
	battle.call("_update_turn_ui")
	var empty_facing: Vector2i = Vector2i(4, 3)
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(empty_facing))
	_check(selection.preview_cell == empty_facing and "맞을 적이 없음" in hud.preview_label.text, "적이 없는 방향도 안내와 함께 미리보기")
	_reset_units()


func _test_rock_presentation() -> void:
	print("TST _test_rock_presentation %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	actions.grid.props.clear()
	var actor: CombatUnit = units[0]
	actor.cell = Vector2i(5, 5)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 5)
	units[3].cell = Vector2i(9, 9)
	turns.select_unit(actor)
	var rock: CombatGrid.Prop = actions.create_prop(Vector2i(6, 5), "rock")
	var preview: CombatProps.RockRoll = actions.preview_rock(actor, rock)
	var hp: int = units[2].hit_points
	var landing: Vector2i = units[2].cell
	for step: CombatProps.RockStep in preview.steps:
		if step.push and step.target == units[2]:
			landing = step.push_cell
	_check(landing != units[2].cell, "바위 연출 검수는 유닛을 미는 경로를 쓴다")
	battle.call("_update_turn_ui")
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = battle.map.get_global_transform_with_canvas() * (battle.map.map_to_surface(rock.cell) + Vector2(0, -6))
	# 바위 연출 노드가 사라지는 순간 = 판정 직전. 밀린 유닛은 이미 착지 칸에 그려져 있어야 한다.
	var at_rock_end: Array = []
	var on_rock_end: Callable = func(node: Node) -> void:
		if node.name == &"PropAnimation":
			at_rock_end.append([units[2].position, units[2].cell])
	battle.map.child_exiting_tree.connect(on_rock_end)
	battle.call("_unhandled_input", event)
	battle.call("_unhandled_input", event)
	var seen: bool = false
	var moved_during_roll: bool = false
	while actions.busy:
		if battle.map.has_node("PropAnimation"):
			seen = true
			_check(rock.cell == Vector2i(6, 5) and units[2].hit_points == hp and actor.action_left == 1,
				"바위 연출 중 위치·피해·비용은 확정 전 상태")
			moved_during_roll = moved_during_roll or units[2].position != battle.map.map_to_local(Vector2i(8, 5))
			battle.call("_unhandled_input", event)
		await process_frame
	battle.map.child_exiting_tree.disconnect(on_rock_end)
	_check(seen and rock.cell == preview.cells[-1] and units[2].hit_points == hp - 4
		and actor.action_left == 0 and not battle.map.has_node("PropAnimation"),
		"바위 연출 후 미리보기와 같은 위치·충돌4피해·비용1, 중복 입력 차단")
	_check(moved_during_roll and at_rock_end.size() == 1
		and at_rock_end[0][0] == battle.map.map_to_local(landing) and at_rock_end[0][1] == Vector2i(8, 5)
		and units[2].cell == landing and units[2].position == battle.map.map_to_local(landing)
		and not units[2].is_moving,
		"밀린 유닛은 바위와 함께 트윈으로 움직이고 바위 연출 안에서 착지 칸에 도착한다: %s" % [at_rock_end])
	for cancel: String in ["giveup", "rebuild"]:
		_reset_units()
		actions.grid.props.clear()
		actor.cell = Vector2i(5, 5)
		units[2].cell = Vector2i(8, 5)
		turns.select_unit(actor)
		rock = actions.create_prop(Vector2i(6, 5), "rock")
		hp = units[2].hit_points
		battle.call("_update_turn_ui")
		battle.call("_on_action_selected", "attack")
		battle.call("_unhandled_input", event)
		battle.call("_unhandled_input", event)
		for frame: int in range(120):
			if battle.map.has_node("PropAnimation"):
				break
			await process_frame
		_check(battle.map.has_node("PropAnimation"), "중단 검수는 바위 연출 도중 시작")
		if cancel == "giveup":
			actions.give_up()
			for marker: Node2D in battle.map.get("_prop_markers"):
				_check(not marker.visible, "포기 후 UI를 다시 그려도 애니메이션과 원본을 중복 표시하지 않음")
		else:
			battle.map.prop_impact(rock.cell, false)
			var effect: Node2D = battle.map.get_child(battle.map.get_child_count() - 1)
			battle.map.build_grid(actions.grid, battle.stages[0].tile_set, battle.stages[0])
			_check(not is_instance_valid(effect), "맵 재구축은 이전 충돌 효과를 즉시 제거")
			(battle.get("selection") as CombatSelection).choose_move(turns.current_unit, actions, Vector2i(-1, -1))
		for frame: int in range(30):
			await process_frame
		_check(not battle.map.has_node("PropAnimation") and rock.cell == Vector2i(6, 5)
			and units[2].hit_points == hp, "중단한 연출은 이후 바위 이동·피해 없이 정리")
		_check(actions.busy == (cancel == "rebuild"), "포기하면 잠금 해제, 새 세대의 잠금은 이전 호출이 변경하지 않음")
		if cancel == "rebuild":
			_check((battle.get("selection") as CombatSelection).selected_action == "move", "이전 호출은 새 세대의 선택을 변경하지 않음")
		actions.busy = false
	actions.grid.props.clear()
	_reset_units()


func _animated_move(actor: CombatUnit, cell: Vector2i, finished: Array[bool]) -> void:
	await actions.move_to(actor, cell)
	finished[0] = true


## 날아가는 화살(Arrow)이 전투 장면에 들어오는 순간을 기록한다. 느린 프레임에서는 화살이 프레임 사이에 생겼다 사라질 수 있다.
func _watch_arrow(target: CombatUnit) -> Dictionary:
	var seen: Dictionary = {}
	var on_arrow: Callable = func(node: Node) -> void:
		if node.name == &"Arrow" and not seen.has("origin"):
			seen["origin"] = node.get_meta("origin")
			seen["busy"] = actions.busy
			seen["hp"] = target.hit_points if target != null else 0
	battle.child_entered_tree.connect(on_arrow)
	seen["_callable"] = on_arrow
	return seen


## 화살이 생기거나 공격이 끝날 때까지(최대 2초) 기다리고 감시를 끝낸다. 화살을 봤으면 true다.
func _arrow_released(seen: Dictionary, finished: Array) -> bool:
	var deadline: int = Time.get_ticks_msec() + 2000
	while seen.size() <= 1 and not finished[0] and actions.busy and Time.get_ticks_msec() < deadline:
		await process_frame
	battle.child_entered_tree.disconnect(seen["_callable"])
	return seen.size() > 1


func _animated_attack(actor: CombatUnit, target: CombatUnit, finished: Array[bool]) -> void:
	await actions.attack(actor, target)
	finished[0] = true


func _test_reaction_flow() -> void:
	print("TST _test_reaction_flow %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(5, 4)
	turns.end_turn()
	turns.end_turn()
	turns.end_turn()
	_check(turns.current_unit == units[3] and actions.can_move(units[3], Vector2i(6, 4)),
		"반응 재현 조건: 적 궁수의 이동. current=%s group=%s" % [
			turns.current_unit.get_display_name(), turns.get_current_group()])
	var messages: Array[String] = []
	var choices: Array[int] = [0]
	var on_log: Callable = func(message: String) -> void: messages.append(message)
	var on_reaction: Callable = func(kind: String, _prompt: String) -> void:
		_check(kind == "opportunity" and hud.reaction_dialog.visible, "실제 기회 공격 확인 창")
		_check(not units[3].is_moving and units[3].cell == Vector2i(5, 4)
			and units[3].position == (battle.get_node("Map") as TileMapLayer).map_to_local(Vector2i(5, 4)),
			"기회 공격을 기다리는 동안 이동 연출 전의 칸·위치 유지")
		_check(hud.reaction_dialog.get_ok_button().text == "공격"
			and hud.reaction_dialog.get_cancel_button().text == "넘기기", "기회 공격 선택 문구")
		var shared: Theme = load("res://scenes/ui_theme.tres")
		_check(hud.reaction_dialog.get_theme_stylebox("embedded_border") == shared.get_stylebox("embedded_border", "Window")
			and hud.reaction_dialog.get_ok_button().get_theme_stylebox("normal") == shared.get_stylebox("normal", "Button"),
			"반응 확인 창은 공용 테마의 틀·버튼 모양")
		var before: CombatUnit = turns.current_unit
		hud.end_button.pressed.emit()
		hud.unit_selected.emit(units[0])
		_check(hud.end_button.disabled and turns.current_unit == before, "확인 창 대기 중 턴·초상 잠금")
		var use_reaction: bool = choices[0] > 0
		choices[0] += 1
		if not use_reaction:
			hud.reaction_dialog.get_cancel_button().pressed.emit()
		else:
			hud.reaction_dialog.get_ok_button().pressed.emit()
		_check(not actions.resolve_reaction(true), "같은 반응의 중복 결정 거부")
	actions.logged.connect(on_log)
	actions.reaction_requested.connect(on_reaction)
	# 첫째 넘기기, 둘째 사용. 사용한 기회 공격은 확정 빗나감.
	await actions.move_to(units[3], Vector2i(6, 4))
	await process_frame
	_check(units[0].reaction_left == 1 and units[3].cell == Vector2i(6, 4)
		and not hud.reaction_dialog.visible and not actions.busy, "넘기기는 반응 유지와 이동 재개")
	units[3].cell = Vector2i(5, 4)
	actions.dice = _dice_for_miss(units[0])
	messages.clear()
	await actions.move_to(units[3], Vector2i(6, 4))
	await process_frame
	var use_count: int = 0
	for message: String in messages:
		if "기회 공격:" in message and "사용" in message:
			use_count += 1
	_check(use_count == 1 and units[0].reaction_left == 0, "아군 반응 사용 로그·비용은 정확히 한 번")
	var opp_probe: RichTextLabel = RichTextLabel.new()
	opp_probe.bbcode_enabled = true
	opp_probe.text = "\n".join(hud.log_lines())
	_check("힘 d20 1 + 0 = 1" in opp_probe.get_parsed_text(), "최근 로그에 기회 공격 판정이 남음")
	opp_probe.free()
	_check(choices[0] == 2 and not hud.reaction_dialog.visible and not actions.busy, "두 선택의 연결과 입력 잠금 해제")
	actions.logged.disconnect(on_log)
	actions.reaction_requested.disconnect(on_reaction)
	hud.show_reaction("counter", "반격 문구")
	_check(hud.reaction_dialog.get_ok_button().text == "반격"
		and hud.reaction_dialog.get_cancel_button().text == "넘기기", "반격 선택 문구")
	hud.reaction_dialog.get_cancel_button().pressed.emit()
	await process_frame


func _test_reaction_focus() -> void:
	print("TST _test_reaction_focus %d %s" % [Time.get_ticks_msec(), _digest()])
	var choices: Array[bool] = []
	var stale_focus_requests: Array[int] = [0]
	var on_choice: Callable = func(use_reaction: bool) -> void: choices.append(use_reaction)
	# Headless는 접근성을 지원하지 않는다. 엔진의 부모→exclusive child 포커스 전달을 모형화한다.
	var on_parent_focus: Callable = func() -> void:
		if hud.reaction_dialog.exclusive:
			stale_focus_requests[0] += 1
			hud.reaction_dialog.grab_focus()
	root.focus_entered.connect(on_parent_focus)
	hud.reaction_selected.connect(on_choice)
	for choice: String in ["cancel", "ok", "close", "escape", "stage", "result"]:
		hud.show_reaction("opportunity", "접근성 포커스 회귀")
		await process_frame
		_check(hud.reaction_dialog.visible and hud.reaction_dialog.exclusive,
			"반응 선택 중 모달 입력 유지: " + choice)
		var before: int = choices.size()
		match choice:
			"cancel":
				hud.reaction_dialog.get_cancel_button().pressed.emit()
			"ok":
				hud.reaction_dialog.get_ok_button().pressed.emit()
			"close":
				hud.reaction_dialog.notification(Window.NOTIFICATION_WM_CLOSE_REQUEST)
			"escape":
				var key: InputEventKey = InputEventKey.new()
				key.keycode = KEY_ESCAPE
				key.pressed = true
				Input.parse_input_event(key)
			"stage":
				hud.begin_stage(1, 1)
			"result":
				hud.show_result(true)
		await process_frame
		await process_frame
		_check(not hud.reaction_dialog.visible, "반응 창 닫힘: " + choice)
		var is_choice: bool = choice in ["cancel", "ok", "close", "escape"]
		_check(choices.size() == before + int(is_choice), "반응 결정 정확히 한 번 또는 화면 전환 시 미결정: " + choice)
		if is_choice:
			_check(choices.back() == (choice == "ok"), "확인만 반응 사용: " + choice)
	_check(stale_focus_requests[0] == 0, "제거된 반응 창에 접근성 포커스를 전달하지 않음")
	hud.reaction_selected.disconnect(on_choice)
	root.focus_entered.disconnect(on_parent_focus)
	hud.begin_stage(1, 1)


## #622: 전체 속도 계수의 환산과 적용 범위.
func _test_presentation_speed() -> void:
	print("TST _test_presentation_speed %d %s" % [Time.get_ticks_msec(), _digest()])
	var speed: float = CombatPresentation.PRESENTATION_SPEED
	_check(speed >= 0.5 and speed <= 0.75, "전체 속도 계수는 Issue가 정한 0.5~0.75 안: %s" % speed)
	_check(is_equal_approx(CombatPresentation.duration(0.09), 0.09 / speed), "시간은 계수로 나눠 늘어남")
	_check(is_equal_approx(CombatPresentation.fps(24.0), 24.0 * speed), "fps는 계수를 곱해 느려짐")
	var frames: SpriteFrames = units[0].get_node("Sprite").sprite_frames
	for direction: String in ["left", "right"]:
		_check(is_equal_approx(frames.get_animation_speed("move_" + direction), CombatPresentation.fps(24.0)),
			"move 애니메이션 fps에 계수 적용: " + direction)
		_check(is_equal_approx(frames.get_animation_speed("attack_" + direction), CombatPresentation.fps(12.0)),
			"attack 애니메이션 fps에 계수 적용: " + direction)
		_check(absf(frames.get_animation_speed("idle_" + direction) / CombatUnit.IDLE_FPS - 1.0) <= CombatUnit.IDLE_FPS_SPREAD + 0.001,
			"idle 애니메이션은 계수와 무관하게 기본 fps의 ±10%% 안: %s" % direction)


## 대기 동작은 유닛마다 박자가 다르다(#1042). 같은 순간에 대기로 돌아와도 그림이 함께 바뀌지 않고, 방향만 바꾸면 이어진다.
func _test_idle_offbeat() -> void:
	print("TST _test_idle_offbeat %d %s" % [Time.get_ticks_msec(), _digest()])
	var group: Array[CombatUnit] = []
	for index: int in range(9):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = CombatUnit.Kind.SPIDERLING
		unit.is_ally = false
		root.add_child(unit)
		group.append(unit)
		unit.is_moving = true
	var beats: Array[float] = []
	var speeds: Dictionary[float, bool] = {}
	for unit: CombatUnit in group:
		unit.is_moving = false
		var sprite: AnimatedSprite2D = unit.get_node("Sprite")
		beats.append(sprite.frame + sprite.frame_progress)
		speeds[sprite.sprite_frames.get_animation_speed(sprite.animation)] = true
	var closest: float = 1.0
	for i: int in range(beats.size()):
		for j: int in range(i):
			# 그림이 바뀌는 순간의 차이다. 한 장만큼 어긋난 두 유닛은 같은 순간에 바뀐다.
			var gap: float = fposmod(beats[i] - beats[j], 1.0)
			closest = minf(closest, minf(gap, 1.0 - gap))
	_check(closest > 0.05, "동시에 대기로 돌아온 유닛의 그림이 서로 다른 순간에 바뀜: %.3f %s" % [closest, beats])
	_check(speeds.size() == group.size(), "대기 속도도 유닛마다 다름")
	for index: int in range(group.size()):
		var sprite: AnimatedSprite2D = group[index].get_node("Sprite")
		group[index].facing_left = false
		_check(is_equal_approx(sprite.frame + sprite.frame_progress, beats[index]) and sprite.animation == "idle_right",
			"방향만 바꾸면 대기 박자를 이음")
		group[index].free()


func _turn_tile_center(map: CombatMap) -> Vector2:
	var center: Vector2 = Vector2.ZERO
	for point: Vector2 in map._turn_tile.polygon:
		center += point / map._turn_tile.polygon.size()
	return map._turn_tile.position + center


func _turn_tile_on(unit: CombatUnit) -> bool:
	var map: CombatMap = battle.map
	return (map._turn_tile != null and map._turn_tile.visible
		and _turn_tile_center(map).is_equal_approx(map.map_to_surface(unit.cell)))


## #623: 전투 장면에서 발밑 칸 표시가 행동 유닛을 따라간다.
func _test_turn_tile_battle() -> void:
	print("TST _test_turn_tile_battle %d %s" % [Time.get_ticks_msec(), _digest()])
	var map: CombatMap = battle.map
	_reset_units()
	units[0].cell = Vector2i(4, 9)
	units[1].cell = Vector2i(5, 9)
	units[2].cell = Vector2i(4, 2)
	units[3].cell = Vector2i(8, 2)
	battle.call("_update_turn_ui")
	_check(turns.current_unit == units[0] and _turn_tile_on(units[0]), "아군 행동 유닛의 칸에 발밑 표시")
	_check(units[0].is_selected and not units[1].is_selected, "금색 몸 윤곽은 행동 유닛에만 켜져 있음")
	# 같은 아군 턴 묶음 안의 유닛 전환(Tab·초상)은 나타남을 다시 돌린다.
	_check(turns.select_unit(units[1]), "같은 묶음의 다른 아군을 고를 수 있음")
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[1]) and is_zero_approx(map._turn_tile.modulate.a), "유닛 전환 때 새 칸에서 알파 0으로 나타남을 다시 시작")
	# 같은 유닛으로 다시 갱신하면 나타남을 다시 돌리지 않는다.
	var running: Tween = map._turn_tile_tween
	running.pause()
	running.custom_step(0.05)
	var halfway: float = map._turn_tile.modulate.a
	units[1].cell = Vector2i(6, 9)
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[1]) and map._turn_tile_tween == running and is_equal_approx(map._turn_tile.modulate.a, halfway) and halfway > 0.0,
		"같은 유닛의 갱신은 칸만 옮기고 나타남을 다시 돌리지 않음")
	# 턴이 적으로 넘어오면 적도 같다.
	ScriptedDice.arrange_turns(turns, units, [units[2], units[3], units[0], units[1]])
	battle.call("_update_turn_ui")
	_check(turns.current_unit == units[2] and _turn_tile_on(units[2]) and is_zero_approx(map._turn_tile.modulate.a),
		"적 행동 유닛의 칸에도 같은 표시가 새로 나타남")
	_check(units[2].is_selected and not units[0].is_selected, "금색 몸 윤곽은 적 행동 유닛에도 지금처럼 켜짐")
	# 행동 유닛이 전투 불능이면 숨긴다.
	units[2].hit_points = 0
	battle.call("_update_turn_ui")
	_check(not map._turn_tile.visible, "행동 유닛이 전투 불능이면 숨김")
	_reset_units()
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[0]), "다시 살아난 행동 유닛의 칸에 표시")
	# 전투 시작 전 지도 준비 중에는 아무의 턴도 아니라 그리지 않는다.
	battle.set("waiting_for_start", true)
	battle.call("_update_turn_ui")
	_check(not map._turn_tile.visible, "전투 시작 전에는 숨김")
	battle.set("waiting_for_start", false)
	battle.call("_update_turn_ui")
	_check(_turn_tile_on(units[0]) and is_zero_approx(map._turn_tile.modulate.a), "전투가 시작되면 첫 행동 유닛에서 나타남")
	# 전투가 끝나면 숨긴다.
	units[2].hit_points = 0
	units[3].hit_points = 0
	_check(actions.is_over(), "적이 모두 쓰러지면 전투가 끝남")
	# 결과 화면 같은 다른 갱신을 건드리지 않게 표시 갱신만 부른다.
	battle.call("_refresh_turn_tile")
	_check(not map._turn_tile.visible, "전투가 끝나면 숨김")
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	await process_frame


## #623: 이동·점프 연출이 칸마다 도착한 칸으로 표시를 옮긴다.
func _test_turn_tile_steps() -> void:
	print("TST _test_turn_tile_steps %d %s" % [Time.get_ticks_msec(), _digest()])
	var map: CombatMap = battle.map
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	for jump: bool in [false, true]:
		var destination: Vector2i = Vector2i(4, 3) if not jump else Vector2i(4, 2)
		var mover: CombatUnit = units[0]
		var before: Array[Tween] = get_processed_tweens()
		var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
		if jump:
			presentation.animate_jump(mover, destination)
		else:
			presentation.animate_movement(mover, destination)
		var tween: Tween = null
		for candidate: Tween in get_processed_tweens():
			if candidate not in before:
				tween = candidate
		_check(tween != null, "이동 연출 Tween이 생김: " + ("점프" if jump else "걸음"))
		if tween == null:
			continue
		var fade: Tween = map._turn_tile_tween
		tween.pause()
		tween.custom_step(0.01)
		_check(_turn_tile_on(mover) and map._turn_tile.visible and _turn_tile_center(map).is_equal_approx(map.map_to_surface(mover.cell)),
			"도착하기 전에는 출발 칸에 있음")
		tween.custom_step(1.0)
		await process_frame
		_check(_turn_tile_center(map).is_equal_approx(map.map_to_surface(destination)), "도착하면 도착한 칸으로 옮겨 감")
		_check(map._turn_tile_tween == fade, "칸을 옮겨도 나타남을 다시 돌리지 않음")
		mover.cell = destination
		battle.call("_update_turn_ui")
		_check(_turn_tile_on(mover), "행동이 끝난 갱신도 같은 칸")
	# 행동 유닛이 아닌 유닛의 이동은 표시를 옮기지 않는다.
	var other: CombatUnit = units[1]
	var stay: Vector2 = _turn_tile_center(map)
	var before_other: Array[Tween] = get_processed_tweens()
	(battle.get("presentation") as CombatPresentation).animate_movement(other, Vector2i(0, 1))
	for candidate: Tween in get_processed_tweens():
		if candidate not in before_other:
			candidate.pause()
			candidate.custom_step(1.0)
	await process_frame
	_check(_turn_tile_center(map).is_equal_approx(stay), "행동 유닛이 아닌 유닛의 이동은 표시를 옮기지 않음")
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	await process_frame


func _test_presentation_move_time() -> void:
	print("TST _test_presentation_move_time %d %s" % [Time.get_ticks_msec(), _digest()])
	_reset_units()
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(8, 8)
	units[3].cell = Vector2i(9, 9)
	battle.call("_update_turn_ui")
	# 프레임 시간에 기대지 않고 이동 Tween을 멈춘 뒤 직접 진행시켜 길이를 잰다. 시간 재기는 CI의 긴 프레임에서 흔들린다.
	var before: Array[Tween] = get_processed_tweens()
	var finished: Array[bool] = [false]
	(battle.get("presentation") as CombatPresentation).animate_movement(units[0], Vector2i(4, 3))
	var tween: Tween = null
	for candidate: Tween in get_processed_tweens():
		if candidate not in before:
			tween = candidate
	var base: float = CombatPresentation.MOVE_STEP_TIME
	var expected: float = CombatPresentation.duration(base)
	_check(tween != null, "한 칸 이동은 Tween으로 움직임")
	if tween != null:
		tween.pause()
		tween.finished.connect(func() -> void: finished[0] = true)
		# 기대 길이 바로 앞까지 진행하면 아직 움직이고, 조금 더 가면 끝나야 한다.
		var first: float = expected - 0.002
		tween.custom_step(first)
		_check(not finished[0], "한 칸 이동은 계수 적용 시간 %s초 직전까지 끝나지 않는다(기본 %s초)" % [expected, base])
		# custom_step은 더하는 시간이라 남은 시간만 진행한다.
		tween.custom_step(expected - first + 0.002)
		_check(finished[0], "한 칸 이동은 계수 적용 시간 %s초 안에 끝난다" % expected)
	await process_frame
	await process_frame
	_check(Engine.time_scale == 1.0, "전체 속도는 Engine.time_scale을 바꾸지 않음")


## #744·#1119: 9개 전투에서 어느 유닛의 차례에도 스킬 패널 같은 HUD가 상대편을 가리지 않게 카메라가 옮긴다.
## 못 담은 적은 가장자리 표시로 알린다. 세로가 짧은 16:9 창에서 더 많다.
func _test_skills_panel_clear_of_units() -> void:
	print("TST _test_skills_panel_clear_of_units %d %s" % [Time.get_ticks_msec(), _digest()])
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var stage_battle: Node2D = main.get_node("Battle") as Node2D
	stage_battle.set_process(false)
	_check(not stage_battle.is_processing(), "스킬 패널 검사 중 Battle._process 비활성")
	stage_battle.call("start_battle")
	await process_frame
	var saved_stretch: Window.ContentScaleStretch = root.content_scale_stretch
	GameSettings.apply_screen_fit(root, true)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1512, 982)]:
		root.size = size
		await process_frame
		await process_frame
		var hidden: int = 0
		for stage_index: int in range(9):
			(stage_battle.get("progress") as CombatActProgress).stage_index = stage_index
			stage_battle.call("_start_stage", true)
			# 단계 안내와 위협 범위 안내는 행동 유닛을 아래로 내려 적이 더 가린다. 여기서는 안내를 끝낸 화면을 잰다. 안내 창과 유닛은 튜토리얼 검사가 본다.
			var guide: CombatTutorial = stage_battle.get("tutorial") as CombatTutorial
			guide.skip()
			guide.threat_used()
			stage_battle.call("start_battle")
			hidden += await _hidden_rivals(stage_battle, "%s 스테이지 %d" % [size, stage_index])
			await _hidden_rivals(stage_battle, "%s 스테이지 %d, 능력치 펼침" % [size, stage_index], true)
		# 9개 전투의 모든 차례에서 상대편은 모두 136번 센다. 남는 수는 적이 맵 아래 끝에 선 아군 차례다.
		_check(hidden <= (13 if size.x * 9 == size.y * 16 else 2), "%s: 처음 배치에서 가려진 상대편 수: %d" % [size, hidden])
	root.content_scale_stretch = saved_stretch
	root.size = Vector2i(1280, 720)
	(stage_battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.08).timeout
	main.queue_free()
	await process_frame


func _digest() -> String:
	if not is_instance_valid(battle) or units.is_empty() or not is_instance_valid(units[0]):
		return "-"
	var cam: CombatCamera = battle.get_node("Camera") as CombatCamera
	var sel: CombatSelection = battle.get("selection") as CombatSelection
	var guide: CombatTutorial = battle.get("tutorial") as CombatTutorial
	var seen: Array = guide.get("_seen").keys()
	seen.sort()
	var who: Array = units.map(func(u: CombatUnit) -> Array: return [u.kind, u.cell, u.hit_points, u.movement_left, u.action_left, u.bonus_action_left, u.reaction_left, u.armor.get("id", ""), u.weapon.get("id", ""), u.potions, u.status_effects.size(), u.stealthed, u.fallen, u.is_stunned, u.moving_shot_ready])
	return JSON.stringify({"units": str(who), "cur": units.find(turns.current_unit), "round": turns.round_number, "wait": battle.get("waiting_for_start"), "busy": actions.busy, "dice": str(actions.dice.get_script().resource_path) + str(actions.dice.get("_seeded")), "props": actions.grid.props.size(), "heights": actions.grid.heights.size(), "blocked": actions.grid.blocked_cells.size(), "water": actions.grid.water_cells.size(), "cam": str(cam.position), "zoom": str(cam.zoom), "covered": cam.top_covered, "size": str(root.size), "locale": TranslationServer.get_locale(), "log": hud.is_log_expanded(), "stats": hud.is_stats_expanded(), "sel": sel.selected_action, "preview": hud.preview_label.visible, "prect": str(hud.preview_label.get_global_rect()), "seen": str(seen), "threat": battle.get("threat_visible"), "stage": battle.progress.stage_index, "logs": hud._log_lines.size(), "fx": battle.get_child_count(), "scale": Engine.time_scale, "grounds": actions.grounds._entries.size(), "loot": actions.floor_loot.drops.size()})
