extends SceneTree
## #366: 실제 아이템의 보상·정비·가방 부족 화면. 스크립트 입력이며 OS 입력 검증은 아니다.
var output: String
var preflight: bool = "--fixture-precheck" in OS.get_cmdline_user_args()
var records: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# manual_qa 사례 timeout(60초)보다 먼저 끝낸다. 호버 대기 캡처가 늘었고 화면 밖 실행은 여러 세션이 함께 돌면 느려진다(#964).
	create_timer(50).timeout.connect(func() -> void: push_error("preparation QA watchdog"); quit(1))
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	assert(preflight or not output.is_empty())
	if not preflight:
		assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	GameSave.autosave = false
	var directory: String = "user://tests/preparation-qa/%d" % OS.get_process_id()
	GameSave.path = directory.path_join("unused-save.bin")
	GameSettings.path = directory.path_join("unused-settings.cfg")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var battle: Node = game.get_node("Battle")
	battle.set_process(false)
	var prep: CombatPreparation = battle.get("preparation")
	var loot: CombatLoot = battle.get("loot")
	var party: Array[CombatUnit] = battle.get("party")
	assert(party.size() == 2 and not prep.visible and battle.get("waiting_for_start"))
	loot.bag.clear()
	var weapon: Dictionary = loot.make_item(loot.item_ids("weapon")[0], {"attack_bonus": 1, "damage_bonus": 1})
	var potion: Dictionary = loot.make_item(loot.item_ids("potion")[0])
	assert(loot.is_valid_item(weapon) and loot.is_valid_item(potion))
	var rewards: Array[Dictionary] = [weapon, potion]
	# #577: 카드의 물약 칸이 종류별 아이콘(회복 물약·기름병)과 빈 칸을 함께 보이게 한다.
	party[0].potions.assign(["healing_potion", "oil_bottle"])
	party[1].potions.assign(["oil_bottle"])
	prep.open_rewards(loot, party, rewards, false, false)
	assert(prep.visible and not prep.maintaining and prep.rewards.size() == 2)
	await _capture("reward-overview")
	await _button(prep.continue_button)
	assert(prep.maintaining)
	await _button(prep.find_child("Item0", true, false) as Button)
	await _capture("maintenance-selected")
	var honor: Dictionary = loot.make_item("honor_recovery", {"attack_bonus": 6, "damage_bonus": 9, "heal_die": 12})
	assert(loot.is_valid_item(honor))
	rewards.append(honor)
	prep.refresh()
	await _button(prep.find_child("Item2", true, false) as Button)
	await _capture("honor-selected")
	rewards.pop_back()
	prep.hide()
	var bag_limit: int = loot.bag_limit()
	assert(bag_limit > 0)
	for index: int in range(bag_limit):
		loot.bag.append(potion.duplicate(true))
	prep.open_rewards(loot, party, rewards, false, false, true)
	await _button(prep.continue_button)
	assert(prep.discard_dialog.visible and prep.discard_dialog.get_cancel_button().has_focus())
	await _capture("finish-confirmation")
	prep.discard_dialog.confirmed.emit()
	await _settle()
	assert(prep.bag_notice.visible and prep.visible and not prep.discard_dialog.visible
		and loot.bag.size() == bag_limit and rewards.size() == 2)
	await _capture("bag-full-notice")
	await _button(prep.find_child("BagItem0", true, false) as Button)
	await _capture("bag-discard-button")
	await _button(prep.find_child("DiscardItem", true, false) as Button)
	assert(prep.discard_dialog.visible and prep.discard_dialog.get_cancel_button().has_focus())
	await _capture("discard-confirmation")
	prep.discard_dialog.canceled.emit()
	await _settle()
	assert(not prep.discard_dialog.visible and loot.bag.size() == bag_limit and rewards.size() == 2)
	loot.bag[bag_limit - 1] = honor.duplicate(true)
	prep.refresh()
	await _button(prep.find_child("BagItem%d" % (bag_limit - 1), true, false) as Button)
	assert(prep.find_child("DiscardItem", true, false) != null)
	await _capture("bag-honor-selected")
	# #964: 오른쪽 아래 가방 칸의 긴 설명도 최대 폭 안에서 줄을 바꾸고 화면 안에 선다.
	await _hover(prep.find_child("BagItem%d" % (bag_limit - 1), true, false) as Control)
	await _capture("edge-cell-tooltip")
	# #964: 카드에 장착한 긴 장비 이름은 장비 칸 앞에서 "…"로 줄이고, 마우스를 올리면 전체 이름을 보인다.
	assert(loot.kind_of(honor) == "weapon")
	party[0].weapon = honor.duplicate(true)
	prep.refresh()
	var equipment: Label = prep.find_child("Equipment0", true, false) as Label
	assert(HoverTooltip.is_trimmed(equipment))
	await _hover(equipment)
	await _capture("card-trimmed-hover")
	assert(not FileAccess.file_exists(GameSave.path) and not FileAccess.file_exists(GameSettings.path))
	if not preflight:
		var file: FileAccess = FileAccess.open(output.path_join("frames.json"), FileAccess.WRITE)
		assert(file != null)
		file.store_string(JSON.stringify(records, "\t"))
	print("[PREPARATION_PREFLIGHT_PASS]" if preflight else "[PREPARATION_QA_PASS]")
	# 재생 중인 스트림이 남으면 종료 때 누수 오류를 내므로 layout_qa.gd처럼 재생 노드를 멈추고 스트림을 놓는다.
	_release_audio(root)
	game.queue_free()
	await create_timer(0.5).timeout
	quit()

func _release_audio(node: Node) -> void:
	for child: Node in node.get_children():
		_release_audio(child)
	if node is AudioStreamPlayer:
		(node as AudioStreamPlayer).stop()
		(node as AudioStreamPlayer).stream = null

func _settle() -> void:
	for frame: int in range(4):
		await process_frame

func _button(button: Button) -> void:
	assert(button != null and button.is_visible_in_tree() and not button.disabled)
	await _settle()
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_final_transform() * button.get_global_rect().get_center()
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	await _settle()
	event.pressed = false
	Input.parse_input_event(event)
	await _settle()

func _hover(control: Control) -> void:
	assert(control != null and control.is_visible_in_tree())
	await _settle()
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = root.get_final_transform() * control.get_global_rect().get_center()
	event.global_position = event.position
	Input.parse_input_event(event)
	var tooltip: HoverTooltip = current_scene.get_node("Battle").get("preparation").get("_tooltip") as HoverTooltip
	# 설명은 0.5초 뒤에 뜬다. 화면 밖 실행은 프레임이 느려 같은 프레임의 타이머 순서에 기대지 않고 뜰 때까지 기다린다.
	var waited: int = Time.get_ticks_msec()
	while not tooltip.visible and Time.get_ticks_msec() - waited < 3000:
		await process_frame
	await _settle()
	assert(tooltip.visible and root.get_visible_rect().encloses(tooltip.get_global_rect())
		and tooltip.size.x <= HoverTooltip.MAX_WIDTH and tooltip.size.y <= HoverTooltip.MAX_HEIGHT,
		"tooltip %s outside %s" % [tooltip.get_global_rect(), root.get_visible_rect()])

func _capture(label: String) -> void:
	await _settle()
	var prep: CombatPreparation = current_scene.get_node("Battle").get("preparation")
	var viewport: Rect2 = root.get_visible_rect()
	assert(viewport.encloses(prep.continue_button.get_global_rect()),
		"%s: footer %s outside %s" % [label, prep.continue_button.get_global_rect(), viewport])
	assert(viewport.encloses(prep.enable_button.get_global_rect()),
		"%s: enable %s outside %s" % [label, prep.enable_button.get_global_rect(), viewport])
	assert(not prep.bag_notice.visible or viewport.encloses(prep.bag_notice.get_global_rect()),
		"%s: notice %s outside %s" % [label, prep.bag_notice.get_global_rect(), viewport])
	var labels: Array[Dictionary] = []
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree():
			labels.append({"path": str(node.get_path()), "text": node.text,
				"rect": str(node.get_global_rect()), "lines": node.get_line_count()})
	records.append({"id": label, "window": str(root.size), "viewport": str(viewport),
		"footer": str(prep.continue_button.get_global_rect()), "labels": labels})
	if preflight:
		return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK)
