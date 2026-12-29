extends "res://tests/combat_hud_base.gd"
## 턴 순서 바의 초상과 유닛 그림을 검사한다.


func _run_tests() -> void:
	await _open_battle()
	_test_unit_art()
	await _test_portrait_card_names()
	_finish_tutorial()
	_dress_archer()
	await _test_joined_group_hud()
	await _test_incapacitated_portrait_join()
	await _test_portrait_stage_reset()
	await _test_portrait_join_interrupted_by_order_change(true)
	await _test_portrait_join_interrupted_by_order_change(false)
	await _test_portrait_join_interrupted_by_order_change(false, true)
	await _test_boundary_incapacitated_portrait_join()
	await _test_order_bar_input()
	await _test_transparent_order_input()
	await _close_battle()
	await _test_spawned_portrait_input()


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
