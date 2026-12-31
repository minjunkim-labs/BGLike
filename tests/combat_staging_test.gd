extends SceneTree
## #345·#395: 전투 전 지도 준비·저장과 실제 GUI 드래그 입력. 정비는 승리 뒤에만 연다. 수치·회복·용량은 기존 CombatLoot 규칙을 쓴다.
const ScriptedDice = preload("res://tests/scripted_dice.gd")
var checks: int = 0
var failures: int = 0
var directory: String = "user://tests/staging/%d" % OS.get_process_id()
var capture_dir: String = ""
var fixture_precheck: bool = "--fixture-precheck" in OS.get_cmdline_user_args()
var battle: Node2D
var preparation: CombatPreparation
var loot: CombatLoot
var party: Array[CombatUnit]
var bar: Control
var start: Button

func _initialize() -> void:
	_run.call_deferred()

func ck(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	create_timer(35).timeout.connect(func() -> void: push_error("staging watchdog"); quit(1))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
	var previous_settings_path: String = GameSettings.path
	GameSave.autosave = false
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	GameSettings.path = directory + "/settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	if capture_dir.is_empty():
		root.size = Vector2i(1280, 720)
	var main: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	battle = main.get_node("Battle")
	battle.set_process(false)
	preparation = battle.get("preparation")
	loot = battle.get("loot")
	party = battle.get("party")
	await process_frame
	ck(battle.get("waiting_for_start") and not preparation.visible, "정비를 열지 않고 지도에서 준비")
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud")
	ck((battle.get("tutorial") as CombatTutorial).current_step() != "" and not hud.act_card.visible,
		"첫 전투 안내가 떠 있으면 막 카드를 겹쳐 띄우지 않음")
	await _capture("01-staging")
	var turns: CombatTurns = battle.get("turns")
	var units: Array[CombatUnit] = battle.get("units")
	ScriptedDice.arrange_turns(turns, units, [units[2], party[0], party[1], units[3], units[4], units[5]])
	var before: Dictionary = battle.call("combat_state")
	battle.call("_process", 0.0)
	await process_frame
	ck(not battle.get("_enemy_turn_running") and battle.call("combat_state") == before, "적 선공도 전투 시작 전에는 대기")
	battle.call("_end_turn")
	battle.call("_on_action_selected", "attack")
	ck(battle.call("combat_state") == before, "준비 중 행동·턴 종료 차단")
	bar = (battle.get_node("UI/TurnHud") as CombatTurnHud).staging_bar
	start = bar.get_node("StartBattle")
	_check_staging_bar("1-1 첫 전투")
	GameSave.autosave = true
	battle.call("_autosave", before)
	await _restore_check(before, false)
	# #345 시절 지도 준비의 정비 화면에서 남긴 저장은 같은 지도 준비로 이어한다.
	GameSave.write(1, 1, {"combat": before, "preparation": {"maintaining": true, "before_battle": true}})
	await _restore_check(before, false)
	var contradiction: Dictionary = before.duplicate(true)
	contradiction.waiting_for_start = false
	ck(not battle.call("restore_save", {"combat": contradiction, "preparation": {"maintaining": true, "before_battle": true}})
		and battle.call("combat_state") == before, "전투가 시작된 옛 지도 준비 정비 저장 거부")
	GameSave.autosave = false
	start.grab_focus()
	await _key(KEY_ENTER)
	ck(not battle.get("waiting_for_start") and not bar.visible and turns.current_unit == units[2],
		"Enter로 전투 시작 뒤 원래 적 선공 순서 유지")
	# 승리 뒤 정비 화면에서 정비 UI의 입력을 검사한다.
	var actions: CombatActions = battle.get("actions")
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	battle.call("_confirm_result")
	ck(preparation.visible and preparation.title_label.text == "정비" and preparation.continue_button.text == "다음 스테이지",
		"승리 뒤 바로 정비와 다음 스테이지 버튼")
	preparation.rewards.clear()
	loot.bag.assign([_item("weapon"), _item("armor"), _item("potion")])
	preparation.refresh()
	await _settle()
	await _capture("02-preparation")
	preparation.select_cell("bag", 0)
	var receive: Button = preparation.find_child("Ally0", true, false)
	var discard: Button = preparation.find_child("DiscardItem", true, false)
	ck(receive.text == "전사: 장착" and discard.text == "버리기"
		and discard.get_parent() != receive.get_parent(), "장착과 버리기는 문구·배치 분리")
	for malformed: Variant in [[], {}]:
		ck(not preparation.can_drop_item({"owner": preparation.get_instance_id(), "index": 0,
			"kind": malformed, "item": {}}, "weapon", 0), "타입이 다른 드래그 kind 거부")
	ck(not preparation.can_drop_item({"owner": preparation.get_instance_id(), "index": 0,
		"kind": "bag", "item": []}, "weapon", 0), "타입이 다른 드래그 item 거부")
	var bag_before: Array[Dictionary] = loot.bag.duplicate(true)
	await _drag("BagItem0", "Armor0")
	ck(loot.bag == bag_before and party[0].weapon.is_empty(), "잘못된 장비 칸은 아이템 보존")
	var weapon_slot: Button = preparation.find_child("Weapon0", true, false)
	var armor_slot: Button = preparation.find_child("Armor0", true, false)
	preparation.refresh()
	weapon_slot = preparation.find_child("Weapon0", true, false)
	armor_slot = preparation.find_child("Armor0", true, false)
	await _settle()
	# 끌기 전에 마우스를 올리거나 포커스를 두기만 해도 낄 수 있는 캐릭터의 카드와 칸이 끌 때와 같은 초록 테두리가 된다.
	var cards: Array[Control] = [preparation.cards.get_child(0), preparation.cards.get_child(1)]
	await _motion(_point("BagItem0"), Vector2.ZERO)
	ck(cards[0].get_theme_stylebox("panel") == UiFrames.box("slot_drop") and weapon_slot.get_theme_stylebox("normal") == UiFrames.box("slot_drop")
		and cards[1].get_theme_stylebox("panel") != UiFrames.box("slot_drop"), "철검에 올리면 전사만 밝힘")
	var tip: String = ItemCell.format_tooltip(preparation.find_child("BagItem0", true, false))
	ck("warrior" in tip and "▲" in tip and "archer" not in tip, "올린 무기의 설명에 낄 수 있는 캐릭터의 지금 장비와 견준 수치: " + tip)
	await _motion(_point("BagItem1"), Vector2.ZERO)
	ck(cards.all(func(card: Control) -> bool: return card.get_theme_stylebox("panel") == UiFrames.box("slot_drop"))
		and weapon_slot.get_theme_stylebox("normal") == UiFrames.box("slot_inset"), "방어구에 올리면 둘 다 밝히고 무기 칸은 되돌림")
	await _motion(_point("EmptyBag5"), Vector2.ZERO)
	ck(cards.all(func(card: Control) -> bool: return card.get_theme_stylebox("panel") != UiFrames.box("slot_drop")), "벗어나면 되돌림")
	(preparation.find_child("BagItem0", true, false) as Control).grab_focus()
	ck(cards[0].get_theme_stylebox("panel") == UiFrames.box("slot_drop"), "키보드 포커스로도 밝힘")
	await _motion(_point("BagItem1"), Vector2.ZERO)
	await _motion(_point("EmptyBag5"), Vector2.ZERO)
	ck(cards[0].get_theme_stylebox("panel") == UiFrames.box("slot_drop") and cards[1].get_theme_stylebox("panel") != UiFrames.box("slot_drop"),
		"마우스가 떠나면 포커스가 남은 철검으로 돌아감")
	preparation.continue_button.grab_focus()
	preparation.select_cell("bag", 0)
	ck(cards[0].get_theme_stylebox("panel") == UiFrames.box("slot_drop"), "고른 동안에는 벗어나도 밝힘")
	preparation.refresh()
	weapon_slot = preparation.find_child("Weapon0", true, false)
	armor_slot = preparation.find_child("Armor0", true, false)
	await _settle()
	await _begin_drag("BagItem0")
	ck(weapon_slot.get_theme_stylebox("normal") == UiFrames.box("slot_drop")
		and armor_slot.get_theme_stylebox("normal") == UiFrames.box("slot_inset"), "끄는 동안 놓을 수 있는 칸만 초록 칸")
	await _mouse(_point("Armor0"), false)
	ck(weapon_slot.get_theme_stylebox("normal") == UiFrames.box("slot_inset"), "끌기를 끝내면 칸이 원래 그림으로 돌아옴")
	await _drag("BagItem0", "Weapon0")
	ck(not party[0].weapon.is_empty() and loot.bag.size() == 2, "가방 무기를 드래그해 장착")
	GameSave.autosave = true
	battle.call("_process", 0.0)
	await _restore_check(battle.call("combat_state"), true)
	GameSave.autosave = false
	await _drag("BagItem0", "Armor0")
	ck(not party[0].armor.is_empty() and loot.bag.size() == 1, "가방 방어구 장착")
	var hp: int = party[0].hit_points
	await _drag("Armor0", "EmptyBag1")
	ck(party[0].armor.is_empty() and loot.bag.size() == 2 and party[0].hit_points <= hp, "방어구를 가방으로 해제하며 무료 회복 없음")
	await _drag("BagItem0", "Potions0")
	ck(party[0].potions.size() == 1 and loot.bag.size() == 1, "가방 물약을 캐릭터 물약 칸에 분배")
	await _drag("PotionSlot0_0", "Potions1")
	ck(party[0].potions.size() == 0 and party[1].potions.size() == 1, "캐릭터 물약을 다른 캐릭터에게 한 개 양도")
	# #577: 칸 단위 끌기. 고른 칸 하나만 받는 쪽의 다음 빈 칸으로 간다.
	party[0].potions.assign(["healing_potion", "oil_bottle", "healing_potion"])
	party[1].potions.assign([])
	preparation.refresh()
	await _settle()
	await _drag("PotionSlot0_1", "PotionSlot1_2")
	ck(party[0].potions == ["healing_potion", "healing_potion"] and party[1].potions == ["oil_bottle"],
		"가운데 칸의 기름병만 받는 쪽의 빈 칸에 들어간다")
	await _drag("PotionSlot0_0", "PotionSlot0_1")
	await _drag("PotionSlot0_0", "Card0")
	ck(party[0].potions == ["healing_potion", "healing_potion"] and party[1].potions == ["oil_bottle"],
		"자기 칸·자기 카드에 놓으면 아무것도 바뀌지 않는다")
	await _drag("PotionSlot0_1", "Card1")
	ck(party[0].potions == ["healing_potion"] and party[1].potions == ["oil_bottle", "healing_potion"],
		"상대 카드 본문에 놓아도 양도한다")
	var heal_item: Dictionary = loot.make_item("healing_potion")
	var oil_item: Dictionary = loot.make_item("oil_bottle")
	var slot_drag: Dictionary = {"owner": preparation.get_instance_id(), "kind": "potion", "index": 0, "slot": 0, "item": heal_item}
	ck(preparation.can_drop_item(slot_drag, "potion", 1), "끌기 시작 때와 같은 칸이면 놓을 수 있다")
	slot_drag["item"] = oil_item
	ck(not preparation.can_drop_item(slot_drag, "potion", 1), "끌기 시작 뒤 원본 칸의 물약이 바뀌면 놓지 않는다")
	slot_drag["item"] = heal_item
	slot_drag["slot"] = 5
	ck(not preparation.can_drop_item(slot_drag, "potion", 1), "범위 밖 칸은 놓지 않는다")
	party[1].potions.assign(["oil_bottle", "oil_bottle", "oil_bottle"])
	preparation.refresh()
	await _settle()
	await _drag("PotionSlot0_0", "Potions1")
	ck(party[0].potions == ["healing_potion"] and party[1].potions.size() == 3, "가득 찬 대상에게는 놓지 못한다")
	var empty_slot: Vector2 = _point("PotionSlot0_2")
	await _motion(empty_slot, Vector2.ZERO)
	await _mouse(empty_slot, true)
	await _motion(empty_slot + root.get_final_transform().basis_xform(Vector2(24, 0)), Vector2(24, 0))
	ck(not root.gui_is_dragging(), "빈 물약 칸에서는 끌기가 시작되지 않는다")
	await _mouse(empty_slot, false)
	party[0].potions.assign([])
	party[1].potions.assign(["healing_potion"])
	preparation.refresh()
	await _settle()
	bag_before = loot.bag.duplicate(true)
	await _begin_drag("BagItem0")
	var cancel: InputEventKey = InputEventKey.new()
	cancel.keycode = KEY_ESCAPE
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await _settle()
	cancel.pressed = false
	Input.parse_input_event(cancel)
	ck(not root.gui_is_dragging() and not (battle.get("pause_menu") as Control).visible, "Esc는 드래그만 취소")
	await _mouse(Vector2(1200, 400), false)
	ck(loot.bag == bag_before and party[0].armor.is_empty(), "드래그 취소는 아이템 보존")
	party[1].potions.assign(["healing_potion", "healing_potion", "healing_potion"])
	loot.bag.append(_item("potion"))
	preparation.refresh()
	await _settle()
	bag_before = loot.bag.duplicate(true)
	await _drag("BagItem1", "Potions1")
	ck(loot.bag == bag_before and party[1].potions.size() == loot.potion_limit(), "물약 한도면 드롭 거부")
	await _drag("BagItem1", "Card0")
	ck(party[0].potions.size() == 1 and loot.bag.size() == 1, "캐릭터 카드의 본문에 놓아 물약 분배")
	for point: Vector2 in [Vector2(30, 30), Vector2(90, 38)]:
		party[0].potions.assign([])
		loot.bag.append(_item("potion"))
		preparation.refresh()
		await _settle()
		await _drag("BagItem1", "Card0", point)
		ck(party[0].potions.size() == 1 and loot.bag.size() == 1, "초상화·HP 막대에 놓아 물약 분배")
	# 보상 직접 수령과 꽉 찬 가방의 장착/교환 경계.
	preparation.rewards.assign([_item("weapon")])
	preparation.refresh()
	await _settle()
	await _drag("Item0", "EmptyBag2")
	ck(preparation.rewards.is_empty() and loot.bag.size() == 2, "보상을 빈 가방에 직접 수령")
	var weapon: Dictionary = _item("weapon")
	while loot.bag.size() < loot.bag_limit():
		loot.bag.append(weapon.duplicate(true))
	preparation.rewards.assign([weapon.duplicate(true)])
	preparation.refresh()
	await _settle()
	bag_before = loot.bag.duplicate(true)
	var equipped: Dictionary = party[0].weapon.duplicate(true)
	preparation.select_cell("bag", 2)
	ck((preparation.find_child("Ally0", true, false) as Button).text == "전사: 교체", "장비가 있으면 교체로 표시")
	await _drag("Item0", "Weapon0")
	ck(loot.bag == bag_before and preparation.rewards.size() == 1 and party[0].weapon == equipped,
		"가방이 가득 차면 보상 장비 교체 거부·원본 보존")
	await _drag("BagItem2", "Weapon0")
	ck(loot.bag.size() == loot.bag_limit() and loot.bag[2] == equipped,
		"가방이 가득 차도 가방 장비는 이전 장비와 같은 칸 교환")
	preparation.request_discard(0)
	ck(preparation.discard_dialog.ok_button_text == "버리기"
		and "되돌릴 수 없습니다" in preparation.confirmation_text.text
		and preparation.discard_dialog.get_cancel_button().has_focus(), "버리기는 영구 제거 안내·취소 기본 선택")
	var source: Control = preparation.find_child("Item0", true, false)
	ck(preparation.begin_drag(source, "reward", 0) == null, "확인 창에서 드래그 시작 차단")
	ck(not preparation.can_drop_item({"owner": preparation.get_instance_id(), "kind": "reward", "index": 0,
		"item": weapon}, "weapon", 1), "확인 창 중에는 드롭도 거부")
	preparation.discard_dialog.canceled.emit()
	preparation.rewards.clear()
	preparation.advance()
	ck(not preparation.visible and battle.get("waiting_for_start") and (battle.get("progress") as CombatActProgress).stage_index == 1,
		"정비를 마치면 다음 스테이지 지도 준비")
	_check_staging_bar("다음 스테이지")
	# 준비 flag와 승리 기록이 모순이면 복원 전에 거부한다.
	before = battle.call("combat_state")
	var invalid: Dictionary = before.duplicate(true)
	invalid.rewarded = true
	ck(not battle.call("restore_save", {"combat": invalid, "preparation": {"maintaining": true}})
		and battle.call("combat_state") == before, "모순된 준비·승리 저장 거부·현재 상태 보존")
	# 옛 전투 저장은 준비 상태 필드가 없어도 이미 진행 중인 전투로 복원한다.
	before = battle.call("combat_state")
	before.erase("waiting_for_start")
	ck(battle.call("restore_combat", before) and not battle.get("waiting_for_start"), "기존 전투 저장 호환")
	await _transitions()
	await _test_preparation_state()
	ck(ScriptedDice.finish().is_empty(), "이니셔티브 fixture 소비 일치")
	main.queue_free()
	await process_frame
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	GameSettings.path = previous_settings_path
	print("Combat staging: %d checks, %d failures" % [checks, failures])
	print("[STAGING_FIXTURE_READY]" if fixture_precheck else "[STAGING_DONE]")
	quit(0 if failures == 0 else 1)

func _restore_check(state: Dictionary, screen: bool) -> void:
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	var copy: Node2D = game.get_node("Battle")
	copy.set_process(false)
	ck(copy.call("restore_save", GameSave.read().sections), "준비/정비 저장 복원")
	ck(copy.call("combat_state") == state and (copy.get("preparation") as CombatPreparation).visible == screen,
		"준비 상태와 정비 화면을 같은 단계로 복원")
	game.queue_free()
	await process_frame

func _item(kind: String) -> Dictionary:
	var definition: Dictionary = loot.definition(loot.item_ids(kind)[0])
	var stats: Dictionary = {}
	for stat: String in definition.stats:
		stats[stat] = int(definition.stats[stat][0][0])
	return loot.make_item(definition.id, stats)

func _settle() -> void:
	for step: int in range(3):
		await process_frame

func _point(node_name: String, offset: Vector2 = Vector2.INF) -> Vector2:
	var control: Control = (preparation.cards.get_child(int(node_name.trim_prefix("Card")))
		if node_name.begins_with("Card") else preparation.find_child(node_name, true, false))
	var point: Vector2 = control.get_global_rect().get_center()
	if offset != Vector2.INF:
		point = control.global_position + offset
	if node_name.begins_with("Potions"):
		point = control.global_position + Vector2(8, 8)
	return root.get_final_transform() * point

func _mouse(point: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	await _settle()

func _motion(point: Vector2, relative: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(event)
	await _settle()

func _begin_drag(source: String) -> void:
	var point: Vector2 = _point(source)
	await _motion(point, Vector2.ZERO)
	await _mouse(point, true)
	# 위치와 이동 거리를 같은 창 배율로 보낸다. 2배 창에서도 논리 24px를 움직인다.
	var distance: Vector2 = root.get_final_transform().basis_xform(Vector2(24, 0))
	await _motion(point + distance, distance)
	ck(root.gui_is_dragging(), "실제 GUI 드래그 시작: " + source)
	if source == "BagItem0" and party[0].weapon.is_empty():
		await _capture("03-drag-valid-targets-" + str(checks))

func _drag(source: String, target: String, offset: Vector2 = Vector2.INF) -> void:
	await _begin_drag(source)
	var point: Vector2 = _point(target, offset)
	await _motion(point, Vector2(30, 30))
	if source == "BagItem0" and target == "Armor0" and loot.kind_of(loot.bag[0]) == "weapon":
		ck("놓을 수 없는 위치" in preparation.hint_label.text, "잘못된 칸에 장착 안내를 표시하지 않음")
	await _mouse(point, false)

func _key(code: Key, shift: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	event.pressed = true
	Input.parse_input_event(event)
	await _settle()
	event.pressed = false
	Input.parse_input_event(event)
	await _settle()

## 막 첫 스테이지의 전투 준비에서 저장하고 이어하면 막 카드를 다시 띄우지 않는다.
func _check_act_card_on_continue() -> void:
	GameSave.autosave = true
	battle.call("_autosave", battle.call("combat_state"))
	GameSave.autosave = false
	var game: Node = load("res://scenes/game.tscn").instantiate()
	var copy: Node2D = game.get_node("Battle")
	ck(copy.call("configure_restore", GameSave.read().sections), "막 첫 스테이지의 전투 준비 저장으로 이어하기")
	root.add_child(game)
	await process_frame
	ck((copy.get("progress") as CombatActProgress).stage_index == 3 and copy.get("waiting_for_start")
		and not (copy.get_node("UI/TurnHud") as CombatTurnHud).act_card.visible, "이어하기에서는 막 카드를 다시 띄우지 않음")
	game.queue_free()
	await process_frame

func _capture(label: String) -> void:
	if capture_dir.is_empty() or fixture_precheck:
		return
	await RenderingServer.frame_post_draw
	ck(root.get_texture().get_image().save_png(capture_dir.path_join(label + ".png")) == OK, "원본 PNG 저장")

func _transitions() -> void:
	var progress: CombatActProgress = battle.get("progress")
	var actions: CombatActions = battle.get("actions")
	var card: CombatActCard = (battle.get_node("UI/TurnHud") as CombatTurnHud).act_card
	# 1-2 승리 → 1-3, 1-3 승리 → 2-1(막 전환). 정비를 마치면 지도 준비로만 간다.
	for expected: int in [2, 3]:
		_win()
		ck(progress.stage_index == expected and battle.get("waiting_for_start") and not preparation.visible,
			"승리 후 스테이지 %d도 지도 준비에서 대기" % expected)
		_check_staging_bar("스테이지 %d" % expected)
		ck(card.visible == (expected == 3), "막 카드는 막의 첫 스테이지에서만 뜸: 스테이지 %d" % expected)
	ck(card.mouse_filter == Control.MOUSE_FILTER_IGNORE and card.find_children("*", "Control", true, false).all(
		func(control: Control) -> bool: return control.mouse_filter == Control.MOUSE_FILTER_IGNORE), "막 카드는 맵 입력을 막지 않음")
	ck((card.find_child("RunTrack", true, false) as CombatRunTrack).cells().size() == 3, "막 이름 아래에 그 막의 칸 셋")
	ck(party.all(func(unit: CombatUnit) -> bool: return unit.hit_points == unit.get_max_hit_points()), "막 전환은 부활한 지도 준비")
	await _check_act_card_on_continue()
	battle.call("start_battle")
	ck(not card.visible, "전투를 시작하면 막 카드가 바로 사라짐")
	battle.call("_start_stage", true)
	ck(card.visible, "막의 첫 스테이지를 새로 열면 막 카드가 뜸")
	await create_timer(CombatActCard.FADE_IN + CombatActCard.HOLD + CombatActCard.FADE_OUT + 0.3).timeout
	ck(not card.visible, "막 카드는 잠깐 뒤 스스로 사라짐")
	await _tap(_joypad(JOY_BUTTON_A))
	ck(not battle.get("waiting_for_start") and not bar.visible, "컨트롤러 A로 전투 시작")

## 남은 적을 모두 쓰러뜨리고 정비 → 다음 스테이지를 지난다.
func _win() -> void:
	loot.bag.clear()
	var actions: CombatActions = battle.get("actions")
	if battle.get("waiting_for_start"):
		battle.call("start_battle")
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	battle.call("_confirm_result")
	_finish_preparation()
	if battle.get("hub_screen") != null:
		(battle.get("hub_screen") as HubScreen).leave_button.pressed.emit()
		_finish_preparation()


func _finish_preparation() -> void:
	preparation.advance()
	if preparation.discard_dialog.visible:
		preparation.discard_dialog.confirmed.emit()

## 지도 준비 막대에는 안내와 `전투 시작` 하나만 있고 포커스가 그 버튼에 있다.
func _check_staging_bar(label: String) -> void:
	var buttons: Array[Node] = bar.get_children().filter(func(child: Node) -> bool: return child is Button)
	ck(bar.visible and not battle.get_node("UI/TurnHud/Skills").visible and buttons == [start]
		and start.text == "전투 시작" and start.has_focus(), "지도 준비에는 포커스된 전투 시작 하나: " + label)

func _joypad(button: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	return event

func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await _settle()
	event.set("pressed", false)
	Input.parse_input_event(event)
	await _settle()


## UI 노드 없이 CombatPreparationState의 단계·이동·폐기·드롭·종료 규칙을 직접 검증한다.
func _test_preparation_state() -> void:
	var model: CombatLoot = CombatLoot.new()
	var warrior: CombatUnit = CombatUnit.new()
	warrior.kind = CombatUnit.Kind.WARRIOR
	var archer: CombatUnit = CombatUnit.new()
	archer.kind = CombatUnit.Kind.ARCHER
	var allies: Array[CombatUnit] = [warrior, archer]
	var weapon: Dictionary = _item("weapon")
	var armor: Dictionary = _item("armor")
	var potion: Dictionary = _item("potion")
	var drops: Array[Dictionary] = [weapon.duplicate(true), armor.duplicate(true), potion.duplicate(true)]
	var prep_state: CombatPreparationState = CombatPreparationState.new()
	ck(prep_state.open(model, allies, drops, false, true, 2), "상태 단독 open")
	ck(not prep_state.open(model, allies, drops, false, false), "이미 열린 상태는 중복 open 거부")
	ck(prep_state.active and prep_state.lost_floor_items == 2 and prep_state.last_in_act,
		"open 직후 메타 보존")
	ck(prep_state.item_at("reward", 0) == weapon and prep_state.item_at("reward", 99).is_empty()
		and prep_state.item_at("unknown", 0).is_empty(), "item_at 범위·종류 안전 조회")
	ck(prep_state.apply_drop("reward", 0, drops[0], "empty_bag", 0)
		and model.bag.size() == 1 and prep_state.rewards.size() == 2, "드롭으로 보상을 빈 가방에 보관")
	ck(prep_state.apply_drop("bag", 0, model.bag[0], "weapon", 0)
		and warrior.weapon == weapon and model.bag.is_empty(), "드롭으로 가방 무기 장착")
	ck(prep_state.receive_reward(0, 1) and archer.armor == armor and prep_state.rewards.size() == 1, "보상 방어구 수령")
	ck(prep_state.apply_drop("armor", 1, archer.armor, "empty_bag", 0)
		and archer.armor.is_empty() and model.bag.size() == 1, "드롭으로 방어구 가방 해제")
	ck(prep_state.receive_reward(0, 0) and warrior.potions.size() == 1 and prep_state.rewards.is_empty(), "보상 물약 수령")
	var slot_item: Dictionary = prep_state.slot_potion(warrior, 0)
	ck(not prep_state.can_drop("potion", 0, slot_item, "potion", 0, 0)
		and not prep_state.can_drop("potion", 0, slot_item, "potion", 1, "bad"), "자기 자신·잘못된 슬롯 물약 드롭 거부")
	ck(prep_state.apply_drop("potion", 0, slot_item, "potion", 1, 0)
		and warrior.potions.is_empty() and archer.potions.size() == 1, "드롭으로 물약 전달")
	ck(prep_state.discard_bag_item(0) and model.bag.is_empty() and not prep_state.discard_bag_item(0), "가방 폐기·빈 가방 거부")
	var limit: int = prep_state.bag_limit()
	for _i: int in range(limit):
		model.bag.append(armor.duplicate(true))
	prep_state.rewards.append(potion.duplicate(true))
	ck(prep_state.needs_finish_confirmation(true) and not prep_state.needs_finish_confirmation(false), "남은 보상 종료 확인 판정")
	ck(prep_state.bag_shortage() == 1 and not prep_state.finish() and prep_state.active, "가방 공간 부족 시 종료 거부")
	ck(prep_state.discard_bag_item(0) and prep_state.bag_shortage() == 0, "폐기로 공간 확보")
	ck(prep_state.finish() and not prep_state.active and prep_state.rewards.is_empty() and model.bag.size() == limit,
		"종료 시 남은 보상 가방 보관 및 비활성화")
	ck(prep_state.open(model, allies, [], false, false), "종료 후 상태 재오픈")
	prep_state.close()
	ck(not prep_state.active and prep_state.open(model, allies, [], false, false), "close 후 상태 재오픈")
	# 선택·확인·드래그 payload 상태 규칙 검증(#886).
	ck(prep_state.select_item("weapon", 0) and prep_state.has_selection()
		and prep_state.selected_owner() == warrior, "상태 내 선택 기록 및 소유자 조회")
	prep_state.clear_selection()
	ck(not prep_state.has_selection() and prep_state.selected_item().is_empty(), "선택 초기화")
	model.bag.assign([weapon.duplicate(true)])
	prep_state.rewards.assign([potion.duplicate(true)])
	var payload: Variant = prep_state.create_drag_payload(77, "bag", 0)
	ck(payload is Dictionary and prep_state.can_drop_payload(77, payload, "weapon", 0)
		and not prep_state.can_drop_payload(88, payload, "weapon", 0), "소유자 ID 기반 드래그 payload 검증")
	ck(prep_state.create_drag_payload(77, "weapon", 0) == null, "장착 무기 드래그 payload 차단")
	ck(prep_state.request_discard(0) and prep_state.is_confirming()
		and prep_state.create_drag_payload(77, "bag", 0) == null
		and not prep_state.can_drop_payload(77, payload, "weapon", 0), "폐기 확인 중 드래그·드롭 잠금")
	ck(prep_state.confirm_pending() == CombatPreparationState.ConfirmOutcome.DISCARDED
		and model.bag.is_empty() and not prep_state.is_confirming(), "폐기 확인 확정 처리")
	ck(prep_state.request_continue() == CombatPreparationState.ContinueOutcome.CONFIRM_FINISH
		and prep_state.is_confirming(), "미수령 보상 시 종료 확인 요청")
	ck(prep_state.confirm_pending(true) == CombatPreparationState.ConfirmOutcome.FINISHED
		and not prep_state.active and not prep_state.confirm_finish, "종료 확인 확정 및 다음 생략 반영")
	prep_state.enable_finish_confirmation()
	ck(prep_state.confirm_finish, "종료 확인 다시 켜기")
	var panel: CombatPreparation = CombatPreparation.new()
	root.add_child(panel)
	panel.open_rewards(model, allies, [], false, false)
	panel.hide()
	panel.open_rewards(model, allies, [], false, false)
	ck(panel.visible and panel.state.active, "hide로 닫은 뒤 open_rewards 재오픈 호환")
	# 장비의 가감이 붙으면 능력치 줄이 가장 길고(`d20+2`), 낱말은 영어가 길다. 칸을 넘으면 오른쪽 끝이 잘린다.
	var locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	for ally: CombatUnit in allies:
		var modifiers: Dictionary = {}
		for key: String in CombatUnit.ABILITY_MODIFIER_KEYS:
			modifiers[key] = 2
		ally.armor = {"stats": modifiers}
	panel.refresh()
	await process_frame  # 지운 카드가 트리에서 빠진 뒤 새 카드를 잰다.
	for index: int in range(allies.size()):
		var dice_row: Control = panel.find_child("Abilities%d" % index, true, false)
		var potion_row: Control = panel.find_child("Potions%d" % index, true, false)
		ck(dice_row.get_child_count() == 6 and dice_row.get_children().all(func(slot: Control) -> bool: return slot.size.x <= CombatPreparation.ABILITY_WIDTH),
			"가감 +2가 붙은 능력치 여섯 칸이 모두 제 폭에 들어감: %s" % [dice_row.get_children().map(func(slot: Control) -> float: return slot.size.x)])
		ck(potion_row.position.x + potion_row.get_combined_minimum_size().x <= dice_row.position.x,
			"물약 줄이 능력치 줄을 덮지 않음: %s / %s" % [potion_row.get_combined_minimum_size(), dice_row.position])
		ck(Rect2(Vector2.ZERO, (dice_row.get_parent() as Control).size).encloses(dice_row.get_rect()), "능력치 줄이 카드 안에서 끝남: %s" % dice_row.get_rect())
		ck((dice_row.get_child(0) as Control).tooltip_text.begins_with("Strength"), "영어에서도 올리면 능력치 이름이 보임")
		var health_row: Control = panel.find_child("HealthRow%d" % index, true, false)
		var vitals: Control = panel.find_child("Vitals%d" % index, true, false)
		for stat_row: Control in [health_row, vitals]:
			ck(stat_row.position.x + stat_row.get_combined_minimum_size().x <= CombatPreparation.CARD_SLOT_X, "HP·AC·이동 줄이 장비 칸 앞에서 끝남: %s" % stat_row.name)
		ck((panel.find_child("Health%d" % index, true, false) as Control).size.x >= 40.0, "HP 막대가 수에 밀려 사라지지 않음")
		ck(health_row.position.y + health_row.size.y <= vitals.position.y, "HP 줄이 AC·이동 줄을 덮지 않음: %s" % health_row.get_rect())
		ck(vitals.position.y + vitals.get_combined_minimum_size().y <= dice_row.position.y, "AC·이동 줄이 능력치 줄을 덮지 않음")
		var titles: Array = (health_row.find_children("*", "Label", true, false) + vitals.find_children("*", "Label", true, false)).map(
			func(label: Label) -> String: return label.text)
		ck(titles[0] == "HP" and titles[2] == "AC" and titles[4] == "Move", "HP·AC·이동에 이름이 붙음: %s" % [titles])
		var name_line: Label = panel.find_child("Name%d" % index, true, false)
		ck(name_line.text == ["Warrior", "Archer"][index] and not HoverTooltip.is_trimmed(name_line), "영어 이름 줄이 잘리지 않음: " + name_line.text)
	TranslationServer.set_locale(locale)
	panel.loot.bag.clear()
	panel.refresh()
	ck(not panel.potion_notice.visible, "가방에 물약이 없으면 물약 안내가 없음")
	panel.loot.bag.append(panel.loot.make_item(panel.loot.item_ids("potion")[0]))
	panel.refresh()
	await process_frame
	ck(panel.potion_notice.visible and "물약 1개" in panel.potion_notice.text and not panel.enable_button.visible,
		"가방에 물약이 있으면 진행 버튼 옆에 안내를 보임: " + panel.potion_notice.text)
	# 칸을 가리키면 아래 칸에 효과 한 줄만, F를 누르면 조건과 예외까지 보인다. 다른 칸으로 가면 접힌다.
	panel.loot.bag.append(panel.loot.make_item("bracken_armor"))
	panel.refresh()
	(panel.find_child("BagItem1", true, false) as Control).grab_focus()
	ck("자세히" in _words(panel.detail) and "보스 제외" not in _words(panel.detail), "가리키면 핵심과 F 안내만 보임: " + _words(panel.detail))
	var unfold: InputEventKey = InputEventKey.new()
	unfold.physical_keycode = KEY_F
	unfold.pressed = true
	panel._input(unfold)
	ck("보스 제외" in _words(panel.detail) and "접기" in _words(panel.detail), "F를 누르면 예외가 보임: " + _words(panel.detail))
	(panel.find_child("BagItem0", true, false) as Control).grab_focus()
	ck("보스 제외" not in _words(panel.detail), "다른 칸으로 가면 접힘")
	(panel.find_child("BagItem1", true, false) as Control).grab_focus()
	ck("보스 제외" not in _words(panel.detail), "돌아와도 접혀 있음")
	ck((panel.find_child("Ability_strength", true, false) as Control).get_tooltip(Vector2.ZERO).is_empty(), "능력치 칸은 기본 툴팁을 함께 띄우지 않음")
	panel.queue_free()
	warrior.free()
	archer.free()


## top 아래에 보이는 글을 모두 잇는다.
func _words(top: Node) -> String:
	var words: PackedStringArray = []
	for label: Node in top.find_children("*", "Label", true, false):
		if (label as Label).is_visible_in_tree():
			words.append((label as Label).text)
	return " ".join(words)
