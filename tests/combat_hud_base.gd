extends SceneTree
## combat_hud_*_test.gd가 함께 쓰는 전투 장면과 입력 도우미. 이 파일은 검사가 아니라 바탕이라 혼자 실행하지 않는다.
## 파일마다 프로세스와 전투 장면이 따로라서, 검사는 같은 파일의 앞 검사가 남긴 상태에만 기댈 수 있다.

const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const FramePixels = preload("res://tests/frame_pixels.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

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
	await _run_tests()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(settings_dir)
	GameSettings.path = saved_settings_path
	print("%s: %d checks, %d failures" % [(get_script() as Script).resource_path.get_file().get_basename(), checks, failures])
	quit(0 if failures == 0 else 1)


## 파일마다 이 함수에서 제 검사를 차례로 부른다.
func _run_tests() -> void:
	push_error("_run_tests()를 덮어써야 합니다.")
	failures += 1


## 풋내기 배치의 1-1을 열고 유닛 칸과 턴 순서를 고정한다.
func _open_battle() -> void:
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


## 1280×720 창에서 튜토리얼과 처음 만날 때의 안내를 모두 본 전투를 연다. 화면 밖 실행의 처음 창은 64×64다.
## 안내 창이 떠 있으면 카메라가 유닛을 더 아래에 두어 화면 자리를 재는 검사가 달라진다.
func _open_played_battle() -> void:
	root.size = Vector2i(1280, 720)
	await _open_battle()
	var tutorial: CombatTutorial = battle.get("tutorial") as CombatTutorial
	for hint: String in TutorialContent.HINTS:
		tutorial.call("_mark", hint)
	tutorial.skip()


## 궁수에게 유유자적을 입힌다. 사격 뒤 무빙샷이 켜지고 방어력과 최대 HP가 오른다.
func _dress_archer() -> void:
	units[1].armor = actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})


func _close_battle() -> void:
	(battle.get("sounds") as CombatSounds).stop_all()
	await create_timer(0.08).timeout
	current_scene.queue_free()
	await process_frame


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


## 공격자의 절대실패면 1이라 AC와 가산에 관계없이 빗나간다.
func _dice_for_miss(attacker: CombatUnit) -> CombatDice:
	return ScriptedDice.new([1], ScriptedDice.attack_sides(attacker))


func _hover(control: Control) -> void:
	await process_frame
	await process_frame
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * control.get_global_rect().get_center()
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await create_timer(0.8).timeout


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


func _key(keycode: Key, physical: Key = keycode) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = physical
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
