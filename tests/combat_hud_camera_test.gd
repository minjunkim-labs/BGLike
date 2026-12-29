extends "res://tests/combat_hud_base.gd"
## 카메라 확대·이동·따라가기·흔들림과 화면 밖 표시를 검사한다.


func _run_tests() -> void:
	await _open_battle()
	_finish_tutorial()
	_dress_archer()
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
	await _test_camera_follow_enemy_turn(false)
	await _test_camera_follow_enemy_turn(true)
	await _test_camera_centers_after_end_turn()
	await _open_second_stage()
	await _test_camera_follow_restore()
	await _close_battle()
	await _test_skills_panel_clear_of_units()


## 이어하기 검사는 다음 스테이지(1-2)로 넘어간 전투에서 본다.
func _open_second_stage() -> void:
	battle.progress.stage_index = 1
	battle.call("_start_stage", true)
	battle.call("start_battle")
	units = battle.get("units")
	turns = battle.get("turns") as CombatTurns
	actions = battle.get("actions") as CombatActions
	hud = battle.get_node("UI/TurnHud") as CombatTurnHud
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
