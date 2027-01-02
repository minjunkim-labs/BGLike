extends SceneTree
## 새 게임·이어하기·졸업 흐름 (#284). 실제 타이틀에서 새 게임으로 시작해 행동하고, 게임을 다시 켠 것처럼 타이틀을
## 새로 열어 이어하면 마지막으로 끝난 행동 직후의 전투·보상·정비 화면으로 돌아오는지 본다. 덮어쓰기 확인,
## 읽을 수 없는 저장, 졸업 때의 저장 삭제와 `타이틀로`도 본다.

const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]
## 창별 논리 화면. headless 기본 창이 아니라 이 크기의 실제 창에서 배치를 본다 (#272).
const LOGICAL: Dictionary[Vector2i, Vector2] = {Vector2i(1280, 720): Vector2(640, 360),
	Vector2i(1920, 1080): Vector2(640, 360), Vector2i(1440, 900): Vector2(640, 400)}
## ADR 0002의 레이아웃 자동 검사 창: 16:10 4배, 넓은 비율, 비정수 배율.
const EXTRA_WINDOWS: Array[Vector2i] = [Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]
const UNREADABLE: String = "저장 파일을 읽을 수 없어\n게임을 이어서 할 수 없습니다."
const OUTDATED: String = "이전 버전의 저장이라\n이어할 수 없습니다."
const FROM_NEWER: String = "더 최신 버전의 저장이라\n이어할 수 없습니다."
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const WARRIOR: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
const ARCHER: CombatUnit.Kind = CombatUnit.Kind.ARCHER
const MAGE: CombatUnit.Kind = CombatUnit.Kind.MAGE
## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다. 사용자의 저장을 건드리지 않는다 (docs/adr/0003).
var directory: String = "user://tests/continue/%d" % OS.get_process_id()
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	GameSettings.path = directory + "/settings.cfg"
	root.size = WINDOWS[0]
	await _test_new_game_and_continue()
	await _test_preparation_screens()
	await _test_continue_staging_focus()
	await _test_overwrite()
	await _test_party_save()
	await _test_unreadable()
	await _test_victory_gains()
	await _test_graduation()
	await _test_run_end()
	await _test_party_select()
	_finish()


## 새 게임 → 아군 행동 셋 → 게임을 끄고 다시 켬 → 이어하기. 마지막 행동 직후의 전투로 돌아오고 저장을 덮지 않는다.
func _test_new_game_and_continue() -> void:
	var title: TitleScreen = await _open_title()
	_check(not title.continue_button.visible and not title.notice.visible, "저장이 없으면 이어하기와 안내를 숨김")
	_check(GameMusic.current(self) == GameMusic.CALM, "타이틀은 차분한 곡")
	# 저장이 없으면 덮어쓰기 확인 없이 선택 화면을 연다(_select_party가 확인).
	var battle: Node2D = await _select_party(title, [1, 0])
	_check(battle.get("party_kinds") == [WARRIOR, ARCHER], "전사·궁수를 고르면 전사+궁수로 시작")
	_check(GameMusic.current(self) == GameMusic.BATTLE and GameMusic.player(self).playing, "새 게임의 지도 준비·전투는 전투 곡")
	var saves: Array[int] = [0]
	battle.connect("autosaved", func() -> void: saves[0] += 1)
	await process_frame
	var save: Dictionary = GameSave.read()
	_check(GameSave.autosave and saves[0] == 1 and save.get("act") == 1 and save.get("stage") == 1
		and GameSave.summary_text(save) == "1막 1스테이지 진행 중", "새 게임은 1-1 시작 상태를 저장")
	_check(save.sections.get("party") == [WARRIOR, ARCHER], "저장에 파티 직업 둘을 고정 순서로 담음")
	var actions: CombatActions = battle.get("actions")
	var turns: CombatTurns = battle.get("turns")
	var first: CombatUnit = turns.current_unit
	_check(await _approach(battle, first), "첫 아군 이동")
	battle.call("_end_turn")
	await _settle()
	var second: CombatUnit = turns.current_unit
	_check(second != first and second.is_ally and await _approach(battle, second), "둘째 아군 이동")
	_check(saves[0] >= 4 and not battle.get("_save_pending"), "행동마다 저장: %d" % saves[0])
	var second_index: int = actions.units.find(second)
	var state: Dictionary = battle.call("combat_state")
	_check(GameSave.read().sections.combat == state and not GameSave.read().sections.has("preparation"),
		"마지막으로 끝난 행동 직후의 전투를 저장")
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
	title = await _open_title()
	_check(title.continue_button.visible and not title.notice.visible
		and title.continue_button.has_focus() and "1막" in title.continue_button.text, "다시 켜면 이어하기를 먼저 고른 채로 보임")
	battle = await _continue(title)
	_check(battle != null and battle.call("combat_state") == state, "이어하면 마지막 행동 직후의 전투")
	if battle == null:
		return
	_check((battle.get("turns") as CombatTurns).current_unit == (battle.get("units") as Array)[second_index]
		and (battle.get_node("UI/TurnHud/Progress") as Label).text == "1막 · 1스테이지", "같은 아군의 차례, 같은 스테이지")
	await process_frame
	await process_frame
	_check(GameSave.autosave and FileAccess.get_file_as_bytes(GameSave.path) == bytes,
		"이어한 뒤에도 자동 저장을 켜고, 1-1 시작 상태로 저장을 덮지 않음")
	# 일시정지 메뉴의 `타이틀로`(#286)로 나가도 같은 자리에서 이어한다.
	var menu: PauseMenu = battle.get("pause_menu")
	await _tap(_action("pause"))
	menu.title_button.pressed.emit()
	menu.confirm.get_ok_button().pressed.emit()
	await _settle()
	_check(current_scene is TitleScreen and (current_scene as TitleScreen).continue_button.visible and not paused,
		"일시정지 메뉴의 타이틀로 뒤 타이틀에 이어하기")
	if current_scene is TitleScreen:
		battle = await _continue(current_scene as TitleScreen)
		_check(battle != null and battle.call("combat_state") == state, "일시정지 메뉴의 타이틀로 뒤 이어하면 같은 자리")


## 이어한 전투를 이겨 정비 화면에서 끄고 다시 켜면 그 화면, 가방, 물약으로 돌아온다.
func _test_preparation_screens() -> void:
	var battle: Node2D = current_scene.get_node("Battle") as Node2D
	var loot: CombatLoot = battle.get("loot")
	var party: Array[CombatUnit] = battle.get("party")
	var actions: CombatActions = battle.get("actions")
	loot.bag.append_array([_item("weapon", {"attack_bonus": 1, "damage_bonus": 2}), _item("potion", {})])
	party[0].potions.assign(["healing_potion", "healing_potion"])
	for unit: CombatUnit in actions.units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	await process_frame
	_check(battle.get("_victory_waiting") and GameMusic.current(self) == GameMusic.BATTLE,
		"마지막 적 사라짐 연출과 승리 대기 중에는 전투 곡을 유지(#728)")
	var deadline: int = Time.get_ticks_msec() + 3000
	while battle.get("_victory_waiting") and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	await process_frame
	_check(GameMusic.current(self) == GameMusic.VICTORY, "이긴 결과 화면은 승리 곡")
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	hud.result_button.pressed.emit()
	await process_frame
	var preparation: CombatPreparation = battle.get("preparation")
	_check(preparation.visible and GameSave.read().sections.get("preparation") == {"maintaining": true},
		"승리 뒤 바로 연 정비 화면을 저장")
	_check(GameMusic.current(self) == GameMusic.CALM, "정비 화면은 차분한 곡")
	var calm_playback: AudioStreamPlayback = GameMusic.player(self).get_stream_playback()
	var state: Dictionary = battle.call("combat_state")
	var rewards: Array[Dictionary] = preparation.rewards.duplicate(true)
	battle = await _continue(await _open_title())
	preparation = battle.get("preparation")
	loot = battle.get("loot")
	_check(preparation.visible and preparation.title_label.text == "정비" and preparation.rewards == rewards
		and battle.call("combat_state") == state and loot.bag.size() == 2
		and (battle.get("party") as Array)[0].potions.size() == 2, "정비 화면에서 같은 가방·물약·보상으로 이어함")
	_check(GameMusic.current(self) == GameMusic.CALM and GameMusic.player(self).get_stream_playback() == calm_playback,
		"타이틀을 거쳐 정비 화면으로 이어해도 차분한 곡이 끊기지 않음")
	_check(not (battle.get_node("UI/TurnHud") as CombatTurnHud).start_button.has_focus(), "정비 화면 이어하기는 전투 시작에 포커스를 두지 않음")


## 지도 준비(전투 시작 전) 저장에서 이어하면 새 스테이지 진입과 같이 `전투 시작`에 포커스가 있다(#823).
func _test_continue_staging_focus() -> void:
	var title: TitleScreen = await _open_title()
	title.start_new_game()
	await process_frame
	var battle: Node2D = current_scene.get_node("Battle") as Node2D
	_check(battle.get("waiting_for_start"), "새 게임은 지도 준비부터")
	var state: Dictionary = battle.call("combat_state")
	GameSave.write(1, 1, {"combat": state, "party": [WARRIOR, ARCHER]})
	battle = await _continue(await _open_title())
	_check(battle != null and battle.get("waiting_for_start") and battle.call("combat_state") == state
		and (battle.get_node("UI/TurnHud") as CombatTurnHud).start_button.has_focus(), "지도 준비 저장에서 이어하면 전투 시작에 포커스")


## 저장이 있으면 새 게임은 그 저장의 막·스테이지를 보이는 덮어쓰기 확인을 거친다. 확인하면 처음 상태로 시작한다.
func _test_overwrite() -> void:
	var save: Dictionary = GameSave.read()
	GameSave.write(3, 2, save.sections)
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
	var title: TitleScreen = await _open_title()
	_check(title.continue_button.text == "이어하기 (3막 2스테이지)", "이어하기에 저장한 자리를 적음: " + title.continue_button.text)
	title.new_game_button.grab_focus()
	await _tap(_action("ui_accept"))
	var dialog: ConfirmationDialog = title.overwrite
	_check(dialog.visible and "3막 2스테이지 진행 중" in dialog.dialog_text and dialog.get_cancel_button().has_focus()
		and dialog.ok_button_text == "새 게임", "덮어쓰기 확인에 저장 내용, 기본 선택은 취소: %s" % dialog.dialog_text)
	await _check_dialog_layout(dialog)
	await _tap(_key(KEY_ESCAPE))
	_check(not dialog.visible and current_scene == title and title.new_game_button.has_focus()
		and FileAccess.get_file_as_bytes(GameSave.path) == bytes, "Esc로 취소하면 저장을 그대로 두고 타이틀에 남음")
	await _tap(_action("ui_accept"))
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	_check(not dialog.visible and current_scene == title and FileAccess.get_file_as_bytes(GameSave.path) == bytes,
		"취소 버튼도 저장을 그대로 둠")
	await _tap(_action("ui_accept"))
	dialog.get_ok_button().pressed.emit()
	_check(GameSave.has_save() and title.party_select.visible, "확인하면 선택 화면을 열고 저장은 아직 둠")
	title.party_select.cards[0].button_pressed = true
	title.party_select.cards[1].button_pressed = true
	title.party_select.start_button.pressed.emit()
	_check(not GameSave.has_save(), "시작을 확정하면 저장을 지움")
	var battle: Node2D = await _new_battle()
	await process_frame
	var party: Array[CombatUnit] = battle.get("party")
	_check((battle.get("loot") as CombatLoot).bag.is_empty() and (battle.get("progress") as CombatActProgress).stage_index == 0
		and party.all(func(unit: CombatUnit) -> bool:
			return unit.potions.size() == 0 and unit.weapon.is_empty() and unit.armor.is_empty()),
		"새 게임은 1-1, 빈 가방, 물약 0개, 장비 없음")
	save = GameSave.read()
	_check(save.get("act") == 1 and save.get("stage") == 1 and save.sections.combat.bag.is_empty()
		and not save.sections.has("preparation"), "새 게임의 시작 상태로 저장")


## 읽을 수 없는 저장은 없는 것처럼 이어하기를 숨기고 이유를 보인다. 이전 버전의 저장은 이 버전에서 이어할 수 없어 새 게임이 바로 선택 화면을 열고,
## 더 최신 버전의 저장과 깨진 저장은 덮어쓰기를 묻는다. 어느 쪽도 선택 화면에서 그만두면 파일을 그대로 둔다.
func _test_unreadable() -> void:
	var title: TitleScreen
	var broken: PackedByteArray = "XXXX".to_ascii_buffer()
	broken.resize(GameSave.HEADER_SIZE + 4)
	var cases: Array[Array] = [[broken, UNREADABLE, "저장을 읽을 수 없음"]]
	for version: int in range(1, GameSave.FORMAT_VERSION) + [GameSave.FORMAT_VERSION + 1]:
		var data: PackedByteArray = "BGLS".to_ascii_buffer()
		data.resize(GameSave.HEADER_SIZE)
		data.encode_u32(4, version)
		data.append_array(var_to_bytes({"act": 1, "stage": 1, "sections": {}}))
		cases.append([data, OUTDATED, ""] if version < GameSave.FORMAT_VERSION else [data, FROM_NEWER, "더 최신 버전의 저장"])
	for case: Array in cases:
		var data: PackedByteArray = case[0]
		var version: int = data.decode_u32(4)
		GameSave.write_atomic(GameSave.path, data)
		title = await _open_title()
		_check(not title.continue_button.visible and title.notice.visible and title.notice.text == case[1],
			"형식 버전 %d의 저장: 이어하기 대신 안내: %s" % [version, title.notice.text])
		_check(not GameSave.autosave and FileAccess.get_file_as_bytes(GameSave.path) == data,
			"형식 버전 %d의 저장은 안내 뒤에도 그대로 보존" % version)
		title.new_game_button.pressed.emit()
		if case[2].is_empty():
			_check(not title.overwrite.visible and title.party_select.visible, "이전 형식 버전 %d은 묻지 않고 선택 화면" % version)
			title.party_select.canceled.emit()
		else:
			_check(title.overwrite.visible and case[2] in title.overwrite.dialog_text and not title.party_select.visible,
				"형식 버전 %d은 덮어쓰기를 물음: %s" % [version, title.overwrite.dialog_text])
			title.overwrite.get_cancel_button().pressed.emit()
		_check(FileAccess.get_file_as_bytes(GameSave.path) == data, "새 게임을 그만두면 형식 버전 %d도 보존" % version)
	# 선택 화면에서 게임을 껐다 켜도 오류처럼 묻지 않고, 시작하면 지우고 새 저장을 쓴다.
	GameSave.write_atomic(GameSave.path, cases[1][0])
	title = await _open_title()
	title.new_game_button.pressed.emit()
	title = await _open_title()
	_check(title.notice.visible and title.notice.text == OUTDATED, "선택 화면에서 끄고 다시 켜면 같은 안내")
	await _select_party(title, [0, 1])
	await process_frame
	_check(not GameSave.read().is_empty(), "이전 버전의 저장을 두고 시작하면 새 저장을 씀")
	title = await _open_title()
	_check(title.continue_button.visible and not title.notice.visible, "그 뒤에는 이어하기를 보임")
	GameSave.write_atomic(GameSave.path, cases[1][0])
	title = await _open_title()
	await _check_menu_layout(title)
	# 머리는 맞지만 전투 칸이 맞지 않는 저장은 이어하기를 누른 순간 거르고 타이틀에 남는다.
	GameSave.write(2, 1, {"combat": {"stage": 99}})
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
	title = await _open_title()
	_check(title.continue_button.visible, "머리를 읽을 수 있으면 이어하기를 보임")
	title.continue_button.grab_focus()
	await _tap(_action("ui_accept"))
	await process_frame
	_check(current_scene == title and not title.continue_button.visible and title.notice.visible
		and title.new_game_button.has_focus() and root.find_child("Battle", true, false) == null,
		"맞지 않는 저장은 전투를 열지 않고 안내")
	_check(not GameSave.autosave and FileAccess.get_file_as_bytes(GameSave.path) == bytes, "맞지 않는 저장을 덮지 않음")


## 승리 창은 받은 골드와 아이템만 보인다.
func _test_victory_gains() -> void:
	for stage: int in [0, 2, 5]:
		var title: TitleScreen = await _open_title()
		title.start_new_game()
		var battle: Node2D = await _new_battle()
		battle.set_process(false)
		var progress: CombatActProgress = battle.get("progress")
		progress.stage_index = stage
		battle.call("_start_stage", false)
		battle.call("start_battle")
		var actions: CombatActions = battle.get("actions")
		for unit: CombatUnit in actions.units:
			if not unit.is_ally:
				actions.incapacitate(unit)
		actions.changed.emit()
		var expected: Array[String] = ["+%d" % CombatActProgress.STAGE_GOLD[stage / 3], "주사위 강화", "+1", "스킬 포인트", "+1"]
		var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
		_check(not progress.rewards.is_empty() and _gain_texts(hud) == expected, "%d번째 스테이지의 승리 창: %s" % [stage + 1, _gain_texts(hud)])
		var item_count: int = mini(progress.rewards.size(), CombatTurnHud.RESULT_ITEMS)
		_check(_gain_icons(hud) == item_count, "%d번째 스테이지의 승리 창에 받은 아이템 그림: %d / %d" % [stage + 1, _gain_icons(hud), item_count])
		for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
			root.size = size
			await process_frame
			await process_frame
			var screen: Rect2 = Rect2(Vector2.ZERO, hud.get_viewport_rect().size)
			for part: String in ["Panel", "Emblem"]:
				_check(screen.encloses((hud.get_node("Result/" + part) as Control).get_global_rect()),
					"%d번째 스테이지 %s: 승리 창의 %s가 화면 안" % [stage + 1, size, part])
		root.size = WINDOWS[0]
		await process_frame
		battle.call("_process", 0.0)
		battle = await _continue(await _open_title())
		hud = battle.get_node("UI/TurnHud") as CombatTurnHud
		_check(_gain_texts(hud) == expected and _gain_icons(hud) == item_count, "이어하기로 다시 연 %d번째 스테이지의 승리 창도 같음: %s" % [stage + 1, _gain_texts(hud)])


func _gain_texts(hud: CombatTurnHud) -> Array[String]:
	var found: Array[String] = []
	var box: Control = hud.get_node("Result/Panel/Contents/Gains") as Control
	if box.visible:
		for label: Node in box.find_children("*", "Label", true, false):
			found.append((label as Label).text)
	return found


## 승리 창 첫 줄의 아이템 그림 수. 골드의 동전은 GoldAmount 안에 있어 세지 않는다.
func _gain_icons(hud: CombatTurnHud) -> int:
	return hud.get_node("Result/Panel/Contents/Gains").get_child(0).get_children().filter(
		func(node: Node) -> bool: return node is TextureRect).size()


## 3-3 정비를 마쳐 졸업 화면이 뜨는 순간 저장을 지운다. 졸업 화면의 버튼은 `타이틀로` 하나다.
func _test_graduation() -> void:
	var title: TitleScreen = await _open_title()
	title.start_new_game()
	var battle: Node2D = await _new_battle()
	battle.set_process(false)
	var progress: CombatActProgress = battle.get("progress")
	progress.stage_index = 8
	battle.call("_start_stage", false)
	battle.call("start_battle")
	var actions: CombatActions = battle.get("actions")
	for unit: CombatUnit in actions.units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check((hud.get_node("Result/Panel/Contents/Gains") as Control).is_visible_in_tree() and _gain_texts(hud).is_empty(), "마지막 스테이지는 골드도 성장도 없이 아이템만 보임: %s" % [_gain_texts(hud)])
	hud.result_button.pressed.emit()
	battle.call("_process", 0.0)
	var preparation: CombatPreparation = battle.get("preparation")
	_check(GameSave.read().get("act") == 3 and GameSave.read().get("stage") == 3
		and GameSave.read().sections.has("preparation"), "3-3 보상 화면까지 저장")
	preparation.continue_button.pressed.emit()
	preparation.continue_button.pressed.emit()
	if preparation.discard_dialog.visible:
		preparation.discard_dialog.confirmed.emit()
	_check(progress.graduated and hud.result_label.text == "3막 졸업" and not GameSave.has_save()
		and not FileAccess.file_exists(GameSave.path + ".tmp"), "졸업 화면이 뜨는 순간 저장을 지움")
	_check(not (hud.get_node("Result/Panel/Contents/Note") as Label).visible and _gain_texts(hud).is_empty(),
		"졸업 화면은 얻은 것을 되풀이하지 않음")
	await process_frame
	_check(GameMusic.current(self) == GameMusic.VICTORY, "졸업 화면은 승리 곡")
	var buttons: Array = hud.get_node("Result").find_children("*", "Button", true, false).filter(
		func(button: Button) -> bool: return button.is_visible_in_tree()).map(
		func(button: Button) -> String: return button.text)
	_check(buttons == ["타이틀로"] and hud.result_button.has_focus(), "졸업 화면의 버튼은 타이틀로 하나: %s" % [buttons])
	battle.set_process(true)
	await process_frame
	await process_frame
	_check(not GameSave.has_save(), "졸업 뒤 다시 저장하지 않음")
	await _tap(_action("pause"))
	_check(not (battle.get("pause_menu") as PauseMenu).visible and not paused, "졸업 화면에서는 일시정지 메뉴를 열지 않음")
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, hud.get_viewport_rect().size)
		_check(screen.encloses((hud.get_node("Result/Panel") as Control).get_global_rect()),
			"%s: 졸업 화면이 화면 안" % size)
	root.size = WINDOWS[0]
	await process_frame
	await _tap(_action("ui_accept"))
	await process_frame
	_check(current_scene is TitleScreen and not (current_scene as TitleScreen).continue_button.visible
		and not (current_scene as TitleScreen).notice.visible, "타이틀로 가면 이어할 저장이 없음")
	_check(GameMusic.current(self) == GameMusic.CALM, "졸업 뒤 타이틀은 차분한 곡")


## 전멸하거나 전투를 포기하면 런이 끝난다(#1164). 결과 화면이 뜨는 순간 저장을 지우고, 버튼은 타이틀로 간다.
func _test_run_end() -> void:
	for give_up: bool in [false, true]:
		var way: String = "전투 포기" if give_up else "전멸"
		var battle: Node2D = await _select_party(await _open_title(), [0, 2])
		var progress: CombatActProgress = battle.get("progress")
		# 2-2에서 장비·가방·물약을 가진 채 진다. 막 재시작이면 2-1로 돌아갈 자리다.
		progress.stage_index = 4
		(battle.get("loot") as CombatLoot).gold = 110
		battle.call("_start_stage", true)
		battle.call("start_battle")
		# 적이 먼저면 결과 버튼이 적 턴 동안 잠긴다. 그 경우는 pause_test가 본다.
		var turns: CombatTurns = battle.get("turns") as CombatTurns
		ScriptedDice.arrange_turns(turns, battle.get("units"), battle.get("party"))
		await _settle()
		var loot: CombatLoot = battle.get("loot")
		var party: Array[CombatUnit] = battle.get("party")
		var actions: CombatActions = battle.get("actions")
		var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
		loot.bag.append_array([_item("weapon", {"attack_bonus": 1, "damage_bonus": 2})])
		loot.earn_item(loot.make_item(CombatLoot.NINTH_LIFE))
		party[0].potions.assign(["healing_potion", "healing_potion"])
		party[1].spell_slots = 0
		battle.set("_save_pending", true)
		await _settle()
		_check(GameSave.read().get("act") == 2 and GameSave.read().get("stage") == 2, way + ": 지기 전에는 2-2를 저장")
		battle.set_process(false)
		if give_up:
			battle.call("_give_up")
		else:
			for unit: CombatUnit in party:
				actions.incapacitate(unit)
			actions.changed.emit()
		_check(not GameSave.has_save() and not FileAccess.file_exists(GameSave.path + ".tmp"), way + ": 결과 화면이 뜨는 순간 저장을 지움")
		_check(hud.get_node("Result").visible and hud.result_label.text == "패배" and hud.result_button.text == "타이틀로"
			and (hud.get_node("Result/Panel/Contents/Note") as Label).is_visible_in_tree()
			and (hud.get_node("Result/Panel/Contents/Note") as Label).text == "1막부터 다시 시작합니다."
			and not (hud.get_node("Result/Panel/Contents/Gains") as Control).visible, way + ": 결과 화면의 문구")
		battle.set_process(true)
		await _settle()
		_check(not GameSave.has_save() and hud.result_button.has_focus(), way + ": 진 뒤의 프레임이 다시 저장하지 않음")
		_check(GameMusic.current(self) == GameMusic.DEFEAT, way + ": 결과 화면은 패배 곡")
		await _tap(_action("pause"))
		_check((battle.get("pause_menu") as PauseMenu).visible and not GameSave.has_save(), way + ": 결과 화면에서 메뉴를 열어도 저장하지 않음")
		await _tap(_action("pause"))
		for lock: String in ["busy", "_enemy_turn_running"]:
			var owner: Object = actions if lock == "busy" else battle
			owner.set(lock, true)
			hud.result_button.pressed.emit()
			owner.set(lock, false)
			await process_frame
			_check(current_scene.has_node("Battle"), way + ": 행동이 끝나기 전에는 결과 버튼을 받지 않음 " + lock)
		for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
			root.size = size
			await process_frame
			await process_frame
			_check(Rect2(Vector2.ZERO, hud.get_viewport_rect().size).encloses((hud.get_node("Result/Panel") as Control).get_global_rect()),
				"%s %s: 결과 화면이 화면 안" % [way, size])
		root.size = WINDOWS[0]
		await process_frame
		# 결과 화면을 열 때 지우지 못해 남은 저장은 버튼이 한 번 더 지운다.
		var ended: Dictionary = {"combat": battle.call("combat_state"), "party": battle.get("party_kinds")}
		GameSave.write(2, 2, ended)
		await _tap(_action("ui_accept"))
		await _settle()
		_check(current_scene is TitleScreen, way + ": 버튼은 타이틀로")
		if current_scene is not TitleScreen:
			return
		var title: TitleScreen = current_scene as TitleScreen
		_check(not title.continue_button.visible and not title.notice.visible and title.new_game_button.has_focus(),
			way + ": 타이틀에 이어하기와 안내가 없고 새 게임에 포커스")
		# 막 재시작이 있던 판이 남긴 전멸 저장을 이어하면 패배 결과를 보이고 지운다.
		GameSave.write(2, 2, ended)
		battle = await _continue(await _open_title())
		await _settle()
		hud = battle.get_node("UI/TurnHud") as CombatTurnHud
		_check(hud.is_result_open() and hud.result_label.text == "패배" and not GameSave.has_save(), way + ": 이미 진 저장을 이어하면 패배 결과와 저장 삭제")
		hud.result_button.pressed.emit()
		await _settle()
		_check(current_scene is TitleScreen and not GameSave.has_save(), way + ": 이어한 패배 결과의 버튼도 타이틀로")
		if current_scene is not TitleScreen:
			return
		title = current_scene as TitleScreen
		battle = await _select_party(title, [0, 2])
		party = battle.get("party")
		progress = battle.get("progress")
		_check(progress.stage_index == 0 and (battle.get("loot") as CombatLoot).bag.is_empty()
			and (battle.get("loot") as CombatLoot).gold == 0 and (battle.get("loot") as CombatLoot).earned_uniques.is_empty()
			and party.all(func(unit: CombatUnit) -> bool:
				return (unit.weapon.is_empty() and unit.armor.is_empty() and unit.potions.is_empty()
					and unit.hit_points == unit.get_max_hit_points() and unit.spell_slots == CombatActionRules.SPELL_SLOTS)),
			way + ": 새 게임은 장비·가방·물약·골드·마법 슬롯이 처음 상태")
	# 스위치가 꺼진 전투(테스트 진입·장면 직접 실행)는 져도 사용자의 저장을 건드리지 않는다.
	await _settle()
	GameSave.autosave = false
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
	(current_scene.get_node("Battle") as Node2D).call("_give_up")
	await _settle()
	_check(not bytes.is_empty() and FileAccess.get_file_as_bytes(GameSave.path) == bytes, "자동 저장이 꺼진 전투는 져도 저장을 지우지 않음")


## 저장의 파티가 없거나 어긋나면 이어하기를 누를 때 거르고 안내한다. 파일은 그대로 둔다(#704).
func _test_party_save() -> void:
	var save: Dictionary = GameSave.read()
	var cases: Dictionary = {"없음": null, "1개": [WARRIOR], "같은 직업 둘": [WARRIOR, WARRIOR],
		"적 직업": [WARRIOR, CombatUnit.Kind.SPIDERLING], "고정 순서와 다름": [ARCHER, WARRIOR],
		"3개": [WARRIOR, ARCHER, ARCHER], "정수가 아님": [0.0, 1.0], "배열이 아님": {"kinds": [WARRIOR, ARCHER]}}
	for name: String in cases:
		var sections: Dictionary = save.sections.duplicate(true)
		if cases[name] == null:
			sections.erase("party")
		else:
			sections["party"] = cases[name]
		GameSave.write(save.act, save.stage, sections)
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
		var title: TitleScreen = await _open_title()
		title.continue_button.pressed.emit()
		await process_frame
		_check(current_scene == title and not title.continue_button.visible and title.notice.visible
			and title.notice.text == UNREADABLE and root.find_child("Battle", true, false) == null,
			"파티 %s: 이어하기를 거르고 안내" % name)
		_check(not GameSave.autosave and FileAccess.get_file_as_bytes(GameSave.path) == bytes, "파티 %s: 저장을 덮지 않음" % name)
	GameSave.write(save.act, save.stage, save.sections)
	var battle: Node2D = await _continue(await _open_title())
	_check(battle != null and battle.get("party_kinds") == [WARRIOR, ARCHER], "맞는 파티 저장은 이어함")


## 새 게임은 덮어쓰기 확인 뒤 전사·궁수·마법사 중 2명을 고르는 화면을 거친다(#704, #952).
## 어느 순서로 골라도 파티는 직업 목록 순서이고, 저장·이어하기를 거쳐도 같다.
func _test_party_select() -> void:
	GameSave.write(2, 1, {"combat": {}, "party": [WARRIOR, ARCHER]})
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
	var title: TitleScreen = await _open_title()
	var select: PartySelect = title.party_select
	title.new_game_button.pressed.emit()
	_check(title.overwrite.visible and not select.visible, "저장이 있으면 덮어쓰기 확인이 먼저")
	title.overwrite.get_ok_button().pressed.emit()
	await process_frame
	_check(select.visible and not title.menu.visible and FileAccess.get_file_as_bytes(GameSave.path) == bytes,
		"덮어쓰기를 확인하면 선택 화면을 열고 저장은 아직 지우지 않음")
	var names: Array = select.cards.map(func(card: Button) -> String: return (card.find_child("Name", true, false) as Label).text)
	_check(names == ["전사", "궁수", "마법사"] and select.start_button.disabled and select.cards[0].has_focus(),
		"직업 목록 순서의 카드, 시작은 꺼짐, 첫 카드에 포커스: %s" % [names])
	for card: Button in select.cards:
		_check((card.find_child("Portrait", true, false) as TextureRect).texture != null
			and not (card.find_child("Role", true, false) as Label).text.is_empty(), "%s 카드에 도트·이름·역할" % card.name)
	_check((select.cards[2].find_child("Role", true, false) as Label).text == "서포터 · 지형 조작", "마법사 카드의 역할과 싸우는 방식")
	await _tap(_action("ui_accept"))
	_check(select.cards[0].button_pressed and select.start_button.disabled, "키보드로 카드를 고름, 한 명이면 시작 불가")
	select.cards[2].button_pressed = true
	_check(not select.start_button.disabled, "두 명을 고르면 시작")
	var hint: String = select.hint.text
	select.cards[1].button_pressed = true
	_check(not select.cards[1].button_pressed and select.cards[0].button_pressed and select.cards[2].button_pressed
		and select.hint.text != hint and not select.start_button.disabled, "세 번째는 고르지 않고 이유를 안내: %s" % select.hint.text)
	await _check_party_select_layout(select)
	await _tap(_action("ui_cancel"))
	_check(not select.visible and title.menu.visible and current_scene == title and title.new_game_button.has_focus()
		and FileAccess.get_file_as_bytes(GameSave.path) == bytes, "취소는 저장을 지우지 않고 타이틀로")
	var battle: Node2D = await _select_party(title, [2, 0])
	_check(battle.get("party_kinds") == [WARRIOR, MAGE], "마법사를 먼저 골라도 파티는 직업 목록 순서")
	var party: Array[CombatUnit] = battle.get("party")
	var stage: CombatStage = (battle.get("stages") as Array)[0]
	_check(party.map(func(unit: CombatUnit) -> CombatUnit.Kind: return unit.kind) == [WARRIOR, MAGE]
		and party[0].cell == stage.ally_cells[0] and party[1].cell == stage.ally_cells[1],
		"아군 노드와 시작 칸이 파티 순서")
	await _settle()
	_check(GameSave.read().sections.get("party") == [WARRIOR, MAGE], "고른 파티를 저장")
	var state: Dictionary = GameSave.read().sections.combat
	battle = await _continue(await _open_title())
	_check(battle != null and battle.get("party_kinds") == [WARRIOR, MAGE] and battle.call("combat_state") == state,
		"고른 파티의 저장을 이어하면 같은 파티(복원 검사 전에 파티를 정함)")
	title = await _open_title()
	battle = await _select_party(title, [2, 1])
	party = battle.get("party")
	var loot: CombatLoot = battle.get("loot")
	var pool: Array[Dictionary] = loot._drop_pool(party)
	_check(battle.get("party_kinds") == [ARCHER, MAGE] and not pool.is_empty()
		and not pool.any(func(entry: Dictionary) -> bool: return entry.get("range_type", "") == "melee"),
		"전사가 없는 파티의 드랍에는 근접 무기가 없음")
	var candidates: Array[String] = loot.unique_candidates(party)
	_check(not candidates.is_empty() and not candidates.any(func(id: String) -> bool: return id in ["nolbu_granary", "honor_recovery", "bracken_armor"]),
		"전사가 없는 파티의 거점에는 전사 유니크가 나오지 않음")


## 덮어쓰기를 확인하고 카드 번호 순서대로 골라 시작한다. 시작을 확정한 순간 저장을 지운다.
func _select_party(title: TitleScreen, picks: Array[int]) -> Node2D:
	title.new_game_button.pressed.emit()
	if title.overwrite.visible:
		title.overwrite.get_ok_button().pressed.emit()
	var select: PartySelect = title.party_select
	_check(select.visible and select.cards.all(func(card: Button) -> bool: return not card.button_pressed),
		"선택 화면은 아무것도 고르지 않은 채 열림")
	for pick: int in picks:
		select.cards[pick].button_pressed = true
	select.start_button.pressed.emit()
	_check(not GameSave.has_save(), "시작을 확정하면 저장을 지움")
	return await _new_battle()


## ADR 0002의 여섯 창에서 선택 화면의 카드와 버튼이 화면 안에 들어간다.
func _check_party_select_layout(select: PartySelect) -> void:
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, select.get_viewport_rect().size)
		for control: Control in select.cards + [select.hint, select.start_button, select.cancel_button]:
			_check(screen.encloses(control.get_global_rect()), "%s: 선택 화면 %s가 화면 안" % [size, control.name])
	root.size = WINDOWS[0]
	await process_frame
	await process_frame


## 게임을 다시 켠 것처럼 지금 장면을 닫고 타이틀을 새로 연다.
func _open_title() -> TitleScreen:
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	GameSave.autosave = false
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	current_scene = title
	await process_frame
	return title


## 새 게임이 바꾼 장면이 첫 프레임을 돌기 전에 입력 fixture의 아군 둘 순서만 고정한다.
func _new_battle() -> Node2D:
	await process_frame
	var battle: Node2D = current_scene.get_node("Battle") as Node2D
	_check(not battle.get("_enemy_turn_running"), "새 게임 장면의 첫 프레임 전")
	var turns: CombatTurns = battle.get("turns")
	ScriptedDice.arrange_turns(turns, battle.get("units"), battle.get("party"))
	battle.call("start_battle")
	return battle


## 타이틀의 이어하기를 누른다. 장면은 바로 바뀐다.
## 이어하기는 1-1을 미리 만들지 않으므로 트리에 들어온 유닛은 복원한 전투의 유닛뿐이다(#823).
func _continue(title: TitleScreen) -> Node2D:
	var added: Array[Node] = []
	var count_unit: Callable = func(node: Node) -> void:
		# 적 묶음에서 Units로 옮길 때 한 번 더 들어오므로 같은 노드는 한 번만 센다.
		if node is CombatUnit and node not in added:
			added.append(node)
	node_added.connect(count_unit)
	title.continue_button.pressed.emit()
	node_added.disconnect(count_unit)
	_check(current_scene != title and current_scene.has_node("Battle"), "이어하기는 게임 장면으로 바꿈")
	var battle: Node2D = current_scene.get_node_or_null("Battle") as Node2D
	if battle != null:
		_check(added.size() == (battle.get("units") as Array).size(),
			"이어하기는 첫 스테이지를 미리 만들지 않음: 유닛 %d개 추가, 전투 유닛 %d개" % [
				added.size(), (battle.get("units") as Array).size()])
	return battle


## 적에게 다가가는 이동 하나. 실제 연출을 기다리고 저장할 프레임을 지난다.
func _approach(battle: Node2D, actor: CombatUnit) -> bool:
	var actions: CombatActions = battle.get("actions")
	var cell: Vector2i = CombatEnemyAi.new().approach_cell(actor, actions)
	# 제자리에서 쏠 수 있으면 다가가지 않으므로 기회 공격을 받지 않는 아무 칸으로나 한 번 걷는다.
	if cell == actor.cell:
		for next: Vector2i in actions.reachable_cells(actor):
			if next != actor.cell and actions.move_reactors(actor, actions.grid.path_to(actor, next)).is_empty():
				cell = next
				break
	if cell == actor.cell or not actions.can_move(actor, cell) or not await actions.move_to(actor, cell):
		return false
	await _settle()
	return actions.pending_reactor == null


func _item(kind: String, stats: Dictionary) -> Dictionary:
	var loot: CombatLoot = CombatLoot.new()
	return loot.make_item(loot.item_ids(kind)[0], stats)


## ADR 0002의 여섯 창에서 덮어쓰기 확인 창이 화면 안에 들어가고 글이 잘리지 않는다.
func _check_dialog_layout(dialog: ConfirmationDialog) -> void:
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		dialog.popup_centered(Vector2i(360, 110))
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, dialog.get_parent().get_viewport().get_visible_rect().size)
		_check(screen.encloses(Rect2(dialog.position, dialog.size)) and dialog.get_label().get_line_count() <= 3,
			"%s: 확인 창이 화면 안: %s / %s" % [size, Rect2(dialog.position, dialog.size), screen])
	root.size = WINDOWS[0]
	await process_frame
	dialog.get_cancel_button().grab_focus()


## ADR 0002의 여섯 창에서 안내를 포함한 타이틀 메뉴가 논리 화면 안에 겹치지 않고 들어간다.
func _check_menu_layout(title: TitleScreen) -> void:
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, title.get_viewport_rect().size)
		_check(screen.size == LOGICAL.get(size, screen.size), "%s: 논리 화면 %s" % [size, screen.size])
		var areas: Array = title.menu.get_children().filter(func(node: Control) -> bool: return node.visible)
		for index: int in range(areas.size()):
			var rect: Rect2 = (areas[index] as Control).get_global_rect()
			_check(screen.encloses(rect), "%s: 화면 안: %s" % [size, areas[index].name])
			for other: Control in areas.slice(index + 1):
				_check(not rect.intersects(other.get_global_rect()),
					"%s: 겹치지 않음: %s, %s" % [size, areas[index].name, other.name])
	root.size = WINDOWS[0]
	await process_frame
	await process_frame


## 기다리기 시작한 프레임은 전투의 _process 전에 깨어나므로 저장할 프레임을 하나 더 지난다.
func _settle() -> void:
	await process_frame
	await process_frame


func _key(keycode: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	return event


func _action(action: String) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	return event


## 누름과 뗌을 한 프레임씩 보낸다.
func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	event.set("pressed", false)
	Input.parse_input_event(event)
	await process_frame


func _finish() -> void:
	print("Continue: %d checks, %d failures;" % [checks, failures])
	GameSave.autosave = false
	if current_scene:
		current_scene.queue_free()
	await process_frame
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	quit(0 if failures == 0 else 1)
