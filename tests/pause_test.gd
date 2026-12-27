extends SceneTree
## 실제 게임 장면에서 일시정지 메뉴, 메뉴 중 전투 정지, 전투 포기, 타이틀로·종료 확인 창을 검사한다 (#286).

const ScriptedDice = preload("res://tests/scripted_dice.gd")
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]
## 창별 논리 화면. headless 기본 창이 아니라 이 크기의 실제 창에서 배치를 본다 (#272).
const LOGICAL: Dictionary[Vector2i, Vector2] = {Vector2i(1280, 720): Vector2(640, 360),
	Vector2i(1920, 1080): Vector2(640, 360), Vector2i(1440, 900): Vector2(640, 400)}
## ADR 0002의 레이아웃 자동 검사 창: 16:10 4배, 넓은 비율, 비정수 배율.
const EXTRA_WINDOWS: Array[Vector2i] = [Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768)]
const GIVE_UP_TEXT: String = "전투를 포기하면 이번 런이 끝나고 모든 진행이 사라집니다."
## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다 (docs/adr/0003).
var directory: String = "user://tests/pause/%d" % OS.get_process_id()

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
	GameSave.autosave = true
	GameSettings.end_turn_check_enabled = false
	root.size = WINDOWS[0]
	var battle: Node2D = await _open_game()
	var menu: PauseMenu = battle.get("pause_menu") as PauseMenu
	await _check_menu(battle, menu)
	await _check_layout(menu)
	await _check_screens(menu)
	await _check_confirms(menu)
	await _check_dialog_keys(battle, menu)
	await _check_give_up(battle, menu)
	battle = await _open_game()
	menu = battle.get("pause_menu") as PauseMenu
	await _check_after_combat(battle, menu)
	await _check_to_title(menu)
	await _check_split_groups(await _open_game())
	battle = await _open_game()
	await _check_end_turn(battle, battle.get("pause_menu") as PauseMenu)
	battle = await _open_game()
	await _check_enemy_turn(battle, battle.get("pause_menu") as PauseMenu)
	await _check_fallen(await _open_game())
	await _check_give_up_round(await _open_game())
	_finish()


func _open_game() -> Node2D:
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	var game: Node = (load(TitleScreen.GAME_SCENE) as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var battle: Node2D = game.get_node("Battle") as Node2D
	# 적 턴은 검사가 직접 시작한다. 아군이 먼저인 시드로 턴 순서를 다시 굴린다.
	battle.set_process(false)
	battle.call("start_battle")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var dice: CombatDice = CombatDice.new()
	while turns.current_unit == null or not turns.current_unit.is_ally:
		dice.seed += 1
		turns.start(battle.get("units"), dice)
	await process_frame
	return battle


## 아군 턴에 Esc로 열면 트리가 멈추고 여섯 버튼이 보인다. 방향키·D-pad는 메뉴 안에서만 옮긴다.
func _check_menu(battle: Node2D, menu: PauseMenu) -> void:
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	_check(not menu.visible and turns.current_unit.is_ally, "처음에는 메뉴가 닫힌 아군 턴")
	hud.end_button.grab_focus()
	await _tap(_key(KEY_ESCAPE))
	_check(menu.visible and paused and menu.resume_button.has_focus(), "Esc로 메뉴를 열고 게임을 멈춤, 계속에 포커스")
	_check(GameMusic.player(self).playing and GameMusic.player(self).can_process(), "일시정지 메뉴가 열려 있어도 배경음은 계속 나옴")
	_check(_shown(menu) == ["계속", "설정", "도움말", "전투 포기", "타이틀로", "종료"], "전투 중 메뉴 버튼: %s" % [_shown(menu)])
	_check(not battle.can_process() and menu.can_process() and menu.settings.can_process() and menu.help.can_process(),
		"메뉴·설정·도움말만 멈춘 동안 동작")
	# 숫자 키·Tab·턴 종료 클릭이 전투에 닿지 않는다.
	var actor: CombatUnit = turns.current_unit
	await _tap(_key(KEY_1, KEY_1))
	await _tap(_key(KEY_TAB))
	await _click(hud.end_button.get_global_rect().get_center())
	_check(menu.visible and turns.current_unit == actor and not hud.get_node("Result").visible
		and not hud.end_button.has_focus(), "메뉴가 열린 동안 전투 입력을 받지 않음")
	var path: PackedStringArray = []
	for step: int in range(7):
		await _tap(_action("ui_down") if step % 2 == 0 else _joypad(JOY_BUTTON_DPAD_DOWN))
		path.append(_focus_name())
	_check(menu.quit_button.has_focus(), "아래로 끝까지 가서 종료에서 멈춤: %s" % [path])
	await _tap(_action("ui_left"))
	await _tap(_action("ui_right"))
	_check(menu.quit_button.has_focus(), "좌우 방향키는 메뉴 밖으로 나가지 않음")
	for step: int in range(7):
		await _tap(_action("ui_up"))
	_check(menu.resume_button.has_focus(), "위로 끝까지 가서 계속에서 멈춤")
	await _tap(_action("ui_accept"))
	_check(not menu.visible and not paused and hud.end_button.has_focus(), "계속은 메뉴를 닫고 전의 포커스로 돌아감")
	await _tap(_joypad(JOY_BUTTON_START))
	_check(menu.visible and paused, "컨트롤러 Start로 메뉴를 엶")
	await _tap(_joypad(JOY_BUTTON_START))
	_check(not menu.visible and not paused, "컨트롤러 Start로 메뉴를 닫음")
	await _tap(_key(KEY_ESCAPE))
	await _tap(_key(KEY_ESCAPE))
	_check(not menu.visible and not paused, "Esc로 열고 Esc로 닫음")
	await _click(hud.menu_button.get_global_rect().get_center())
	_check(menu.visible and paused, "전투 화면의 메뉴 버튼을 마우스로 눌러 엶")
	await _click(menu.resume_button.get_global_rect().get_center())
	_check(not menu.visible and not paused and hud.end_button.has_focus(), "마우스만으로 닫고 전의 포커스로 돌아감")
	# 끝난 행동의 저장이 다음 프레임을 기다리는 중에 메뉴를 열면 멈추기 전에 쓴다(메뉴에서 바로 종료해도 남는다).
	GameSave.delete()
	(battle.get("actions") as CombatActions).changed.emit()
	await _tap(_key(KEY_ESCAPE))
	_check(GameSave.has_save() and not battle.get("_save_pending"), "메뉴를 열 때 미뤄 둔 자동 저장을 씀")
	await _tap(_key(KEY_ESCAPE))


## 설정과 도움말은 타이틀과 같은 장면이다. 닫으면 메뉴의 자기 버튼으로 돌아오고 게임은 계속 멈춰 있다.
func _check_screens(menu: PauseMenu) -> void:
	await _tap(_key(KEY_ESCAPE))
	await _tap(_action("ui_down"))
	await _tap(_action("ui_accept"))
	_check(menu.settings.visible and not menu.menu.visible and menu.settings.volume_slider.has_focus() and paused,
		"설정을 열고 음량 슬라이더에 포커스, 게임은 멈춘 채")
	await _check_layout(menu)
	await _tap(_action("ui_left"))
	_check(menu.settings.volume_slider.value == 70 and GameSettings.volume() == 70, "메뉴의 설정에서 음량을 바꾸고 파일에 씀")
	await _tap(_key(KEY_ESCAPE))
	_check(not menu.settings.visible and menu.menu.visible and menu.settings_button.has_focus() and paused,
		"Esc로 설정을 닫고 설정 버튼으로, 메뉴는 열린 채")
	await _tap(_joypad(JOY_BUTTON_DPAD_DOWN))
	await _tap(_joypad(JOY_BUTTON_A))
	_check(menu.help.visible and not menu.menu.visible and menu.help.back_button.has_focus(), "컨트롤러 A로 도움말을 엶")
	var text: String = "\n".join(menu.help.scroll.find_children("*", "Label", true, false).map(
		func(label: Label) -> String: return label.text))
	_check("메뉴 열기" in text and "Start" in text, "도움말에 일시정지 메뉴를 여는 키")
	await _check_layout(menu)
	await _tap(_joypad(JOY_BUTTON_DPAD_RIGHT))
	_check(menu.help.tabs.current_tab == 1, "멈춘 동안 D-pad로 도움말 탭 이동")
	await _tap(_joypad(JOY_BUTTON_A))
	_check(not menu.help.visible and menu.menu.visible and menu.help_button.has_focus() and paused,
		"뒤로로 도움말을 닫고 도움말 버튼으로")
	await _tap(_key(KEY_ESCAPE))
	_check(not menu.visible and not paused, "Esc로 메뉴를 닫고 게임을 이어 감")


## 타이틀로·종료는 확인 창을 거친다. 자동 저장이 있으므로 저장 안내는 없다. 취소가 기본 선택이다.
func _check_confirms(menu: PauseMenu) -> void:
	await _tap(_key(KEY_ESCAPE))
	for button: Button in [menu.title_button, menu.quit_button]:
		button.grab_focus()
		await _tap(_action("ui_accept"))
		var dialog: ConfirmationDialog = menu.confirm
		_check(dialog.visible and dialog.get_cancel_button().has_focus() and dialog.theme == preload("res://scenes/ui_theme.tres"),
			"%s: 확인 창, 취소에 포커스, 공용 테마" % button.text)
		_check(dialog.dialog_text == ("타이틀 화면으로 돌아가시겠습니까?" if button == menu.title_button else "게임을 종료하시겠습니까?")
			and "저장" not in dialog.dialog_text, "%s: 확인 문구에 저장 안내 없음: %s" % [button.text, dialog.dialog_text])
		_check(dialog.get_ok_button().text == button.text and dialog.get_cancel_button().text == "취소",
			"%s: 확인 버튼 이름" % button.text)
		await _check_dialog_layout(dialog)
		await _tap(_key(KEY_ESCAPE))
		_check(not dialog.visible and menu.visible and menu.menu.visible and button.has_focus() and paused,
			"%s: Esc로 확인 창만 닫고 버튼으로 포커스" % button.text)
	_check(menu.get("_on_confirm") == quit, "종료 확인은 SceneTree.quit")
	await _tap(_key(KEY_ESCAPE))


## 반응 확인 창과 정비 확인 창에서 Esc는 지금처럼 그 창을 닫고 메뉴를 열지 않는다.
func _check_dialog_keys(battle: Node2D, menu: PauseMenu) -> void:
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var answers: Array[bool] = []
	var record: Callable = func(answer: bool) -> void: answers.append(answer)
	actions.reaction_decided.connect(record)
	actions.pending_reactor = battle.get("party")[0]
	hud.show_reaction("opportunity", "검사용 기회 공격")
	await process_frame
	await _tap(_joypad(JOY_BUTTON_START))
	_check(hud.reaction_dialog.visible and not menu.visible, "반응 확인 창에서 Start는 메뉴를 열지 않음")
	await _tap(_key(KEY_ESCAPE))
	_check(not hud.reaction_dialog.visible and answers == [false] and not menu.visible and not paused,
		"반응 확인 창에서 Esc는 넘기기, 메뉴를 열지 않음")
	actions.reaction_decided.disconnect(record)
	hud.show_reaction("reflex", "검사용 반사신경")
	await process_frame
	await _click(hud.menu_button.get_global_rect().get_center())
	_check(hud.reflex_banner.visible and not menu.visible, "반사신경을 고르는 동안 메뉴 버튼은 눌리지 않음")
	hud.hide_reaction()
	await process_frame
	await _click(hud.menu_button.get_global_rect().get_center())
	_check(menu.visible, "반사신경 안내가 닫히면 메뉴 버튼이 다시 눌림")
	await _tap(_key(KEY_ESCAPE))
	var preparation: CombatPreparation = battle.get("preparation") as CombatPreparation
	preparation.discard_dialog.popup_centered()
	await process_frame
	await _tap(_joypad(JOY_BUTTON_START))
	_check(preparation.discard_dialog.visible and not menu.visible, "정비 확인 창에서 Start는 메뉴를 열지 않음")
	await _tap(_key(KEY_ESCAPE))
	_check(not preparation.discard_dialog.visible and not menu.visible and not paused, "정비 확인 창에서 Esc는 창만 닫음")


## 2-2에서 포기하면 전멸과 같다: 패배 결과 → 저장 삭제 → 타이틀. 막을 다시 시작하지 않는다 (#1164).
func _check_give_up(battle: Node2D, menu: PauseMenu) -> void:
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var actions: CombatActions = battle.get("actions") as CombatActions
	progress.stage_index = 4
	battle.call("_start_stage", false)
	battle.call("start_battle")
	# 적이 먼저면 결과 버튼이 적 턴 동안 잠긴다. 그 경우는 _check_enemy_turn이 본다.
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	while not turns.current_unit.is_ally:
		turns.start(battle.get("units"), CombatDice.new())
	await process_frame
	_check(hud.progress_label.text == "2막 · 2스테이지", "검사 시작은 2-2")
	var party: Array[CombatUnit] = battle.get("party")
	battle.set_process(true)
	await process_frame
	battle.set_process(false)
	_check(GameSave.read().get("act") == 2 and GameSave.read().get("stage") == 2, "포기 전에는 2-2를 저장")
	actions.incapacitate(party[1])
	actions.changed.emit()
	await _tap(_key(KEY_ESCAPE))
	menu.give_up_button.grab_focus()
	await _tap(_action("ui_accept"))
	var dialog: ConfirmationDialog = menu.confirm
	_check(dialog.visible and dialog.title == "전투 포기" and dialog.dialog_text == GIVE_UP_TEXT
		and dialog.get_ok_button().text == "포기" and dialog.get_cancel_button().has_focus()
		and (dialog.get_ok_button().get_theme_stylebox("normal") as StyleBoxTexture).texture.resource_path.get_file() == "button_danger.png", "전투 포기 확인 창과 문구, 되돌릴 수 없는 버튼")
	await _tap(_action("ui_accept"))
	_check(not dialog.visible and menu.visible and menu.give_up_button.has_focus() and not actions.is_over(),
		"기본 선택(취소)으로 Enter를 눌러도 포기하지 않음")
	await _tap(_action("ui_accept"))
	dialog.get_ok_button().grab_focus()
	await _tap(_action("ui_accept"))
	await process_frame
	_check(not menu.visible and not paused, "포기를 확정하면 메뉴를 닫음")
	_check(actions.is_over() and not actions.is_victory() and party.all(func(unit: CombatUnit) -> bool:
		return unit.hit_points == 0), "포기는 아군 전멸과 같은 패배")
	_check(hud.get_node("Result").visible and hud.result_label.text == "패배"
		and hud.result_button.text == "타이틀로" and not hud.result_button.disabled
		and hud.result_button.has_focus(), "패배 결과 화면")
	_check("전투 포기" in hud.message_label.text, "전투 기록에 전투 포기")
	_check(not (hud.get_node("Result/Panel/Contents/Fallen") as Control).visible, "포기한 결과 화면에는 쓰러진 까닭이 없음")
	_check(GameMusic.current(self) == GameMusic.DEFEAT and GameMusic.player(self).playing, "포기한 결과 화면은 패배 곡")
	_check(not GameSave.has_save(), "포기를 확정한 순간 저장을 지움")
	await _tap(_action("ui_accept"))
	await process_frame
	await process_frame
	_check(current_scene is TitleScreen and not (current_scene as TitleScreen).continue_button.visible
		and not GameSave.has_save(), "결과 버튼은 이어하기가 없는 타이틀로")
	_check(GameMusic.current(self) == GameMusic.CALM, "포기한 뒤 타이틀은 차분한 곡")


## 전투가 끝난 결과 화면과 보상·정비 화면에서는 `전투 포기`가 없다.
func _check_after_combat(battle: Node2D, menu: PauseMenu) -> void:
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	await _tap(_key(KEY_ESCAPE))
	_check(menu.visible and _shown(menu) == ["계속", "설정", "도움말", "타이틀로", "종료"], "결과 화면 메뉴: %s" % [_shown(menu)])
	await _tap(_key(KEY_ESCAPE))
	_check(hud.result_button.has_focus(), "메뉴를 닫으면 결과 버튼으로 포커스 복귀")
	await _click(hud.menu_button.get_global_rect().get_center())
	_check(menu.visible, "결과 화면에서도 같은 자리의 메뉴 버튼을 마우스로 눌러 엶")
	await _tap(_key(KEY_ESCAPE))
	await _tap(_action("ui_accept"))
	var preparation: CombatPreparation = battle.get("preparation") as CombatPreparation
	_check(preparation.visible, "정비 화면")
	await _tap(_key(KEY_ESCAPE))
	_check(menu.visible and "전투 포기" not in _shown(menu) and paused, "정비 화면 메뉴에 전투 포기 없음")
	await _tap(_key(KEY_ESCAPE))
	await _click(preparation.menu_button.get_global_rect().get_center())
	_check(menu.visible and "전투 포기" not in _shown(menu) and paused, "정비 화면의 메뉴 버튼을 마우스로 눌러 엶")
	await _check_layout(menu)


## 타이틀로를 확정하면 멈춤을 풀고 타이틀 화면으로 간다.
func _check_to_title(menu: PauseMenu) -> void:
	menu.title_button.grab_focus()
	await _tap(_action("ui_accept"))
	menu.confirm.get_ok_button().grab_focus()
	await _tap(_action("ui_accept"))
	await process_frame
	await process_frame
	_check(current_scene is TitleScreen and not paused, "타이틀로는 멈춤을 풀고 타이틀 화면으로")
	_check(GameMusic.current(self) == GameMusic.CALM, "타이틀로 간 뒤 차분한 곡")


## 아군이 두 묶음으로 나뉜 순서([아군][적][아군])에서 포기해도 사이의 적 턴 시작 효과가 들지 않는다.
## 과부하로 죽을 마지막 적이 있어도 승리로 바뀌지 않는다.
func _check_split_groups(battle: Node2D) -> void:
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var party: Array[CombatUnit] = battle.get("party")
	var enemy: CombatUnit = null
	for unit: CombatUnit in battle.get("units"):
		if not unit.is_ally:
			if enemy == null:
				enemy = unit
			else:
				actions.incapacitate(unit)
	var living: Array[CombatUnit] = [party[0], party[1], enemy]
	var dice: CombatDice = CombatDice.new()
	while turns.ordered_units != [turns.current_unit, enemy, turns.ordered_units[2]] or not turns.current_unit.is_ally:
		dice.seed += 1
		turns.start(living, dice)
	enemy.overloaded = true
	enemy.hit_points = 2
	battle.call("_give_up")
	await process_frame
	_check(actions.is_over() and not actions.is_victory() and enemy.hit_points == 2 and hud.result_label.text == "패배",
		"아군 묶음 사이의 적 턴 시작 효과 없이 패배: HP %d, %s" % [enemy.hit_points, hud.result_label.text])
	_check(hud.message_label.get_parsed_text().ends_with("전투 포기"), "전투 포기가 전투 기록의 마지막 줄")


## 때릴 수 있는 적을 두고 행동이 남은 채 `턴 종료`를 누르면 한 번 더 묻는다. 확인하면 넘어가고, 다시 묻지 않기는 설정에 남는다.
func _check_end_turn(battle: Node2D, menu: PauseMenu) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var dialog: ConfirmationDialog = hud.end_turn_dialog
	var ally: CombatUnit = turns.current_unit
	var enemies: Array = (battle.get("units") as Array).filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)
	var enemy: CombatUnit = enemies[0]
	GameSettings.end_turn_check_enabled = true
	# 적이 닿지 않는 곳에만 있으면 행동이 남아도 묻지 않는다.
	var reach: Array[Vector2i] = actions.attack_reach_cells(ally, CombatActionRules.basic_attack(ally))
	var near: Vector2i = reach.filter(func(cell: Vector2i) -> bool: return actions.grid.is_floor(cell) and actions.grid.unit_at(cell) == null)[0]
	var far: Array[Vector2i] = []
	for other: CombatUnit in enemies:
		far.append(other.cell)
		other.cell = Vector2i(-9, -9)
	_check(not battle.call("_can_still_attack", ally), "닿는 적이 없으면 묻지 않음")
	for index: int in enemies.size():
		enemies[index].cell = far[index]
	enemy.cell = near
	ally.action_left = 0
	_check(not battle.call("_can_still_attack", ally), "행동을 썼으면 묻지 않음")
	ally.action_left = 1
	# 넘어졌어도 일어서서 칠 수 있으면 묻고, 일어설 이동력이 없으면 묻지 않는다.
	var stood: Vector2i = enemy.cell
	var movement: int = ally.movement_left
	enemy.cell = CombatGrid.surrounding_cells(ally.cell).filter(func(cell: Vector2i) -> bool:
		return actions.grid.is_floor(cell) and actions.grid.unit_at(cell) == null and actions.grid.are_surrounding(ally.cell, cell))[0]
	ally.fallen = true
	_check(battle.call("_can_still_attack", ally), "넘어졌어도 일어서서 칠 수 있으면 물음")
	ally.movement_left = 0
	_check(not battle.call("_can_still_attack", ally), "일어설 수 없으면 묻지 않음")
	ally.movement_left = movement
	ally.fallen = false
	enemy.cell = stood
	hud.end_button.grab_focus()
	await _tap(_action("ui_accept"))
	_check(dialog.visible and turns.current_unit == ally and not turns.is_turn_finished(ally)
		and dialog.get_cancel_button().has_focus() and ally.get_display_name() in _dialog_text(dialog),
		"행동이 남으면 턴을 넘기기 전에 누구의 행동인지 알리고 물음: %s" % _dialog_text(dialog))
	hud.end_turn_requested.emit()
	_check(dialog.visible and turns.current_unit == ally, "묻는 동안 다시 눌러도 넘어가지 않음")
	await _tap(_key(KEY_SPACE, KEY_SPACE))
	_check(dialog.visible, "적 턴 가속 키(Space)는 창을 닫지 않음")
	await _tap(_key(KEY_ESCAPE))
	_check(not dialog.visible and not menu.visible and turns.current_unit == ally and not turns.is_turn_finished(ally),
		"Esc는 창만 닫고 턴을 유지")
	hud.end_turn_requested.emit()
	await _tap(_action("ui_accept"))
	_check(not dialog.visible and not turns.is_turn_finished(ally), "Enter를 한 번 더 눌러도 기본 선택은 취소")
	for window: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = window
		await process_frame
		hud.end_turn_requested.emit()
		await process_frame
		_check(Rect2(Vector2.ZERO, hud.get_viewport_rect().size).encloses(Rect2(dialog.position, dialog.size)), "%s: 확인 창이 화면 안" % window)
		dialog.canceled.emit()
	root.size = WINDOWS[0]
	await process_frame
	hud.end_turn_requested.emit()
	hud.skip_end_turn_check.button_pressed = true
	dialog.get_ok_button().grab_focus()
	await _tap(_action("ui_accept"))
	_check(not dialog.visible and (turns.current_unit != ally or turns.is_turn_finished(ally)), "확인하면 턴이 넘어감")
	_check(not GameSettings.end_turn_check_enabled and not GameSettings.end_turn_check(), "다시 묻지 않기는 설정에 남음")


func _dialog_text(dialog: ConfirmationDialog) -> String:
	return (dialog.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.visible)[0] as Label).text


## 적 턴 중에도 메뉴를 연다. 열린 동안 적 연출·타이머가 멈추고, 포기하면 적 턴이 끝난 뒤 결과 버튼이 풀린다.
func _check_enemy_turn(battle: Node2D, menu: PauseMenu) -> void:
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	for ally: int in range(4):
		if turns.current_unit.is_ally:
			hud.end_button.pressed.emit()
	_check(not turns.current_unit.is_ally, "아군 턴을 모두 마침")
	battle.set_process(true)
	await process_frame
	await process_frame
	_check(battle.get("_enemy_turn_running"), "적 턴 진행 중")
	await create_timer(0.1).timeout
	await _tap(_key(KEY_ESCAPE))
	var before: Array = _snapshot(battle)
	await create_timer(1.0).timeout
	_check(menu.visible and battle.get("_enemy_turn_running") and _snapshot(battle) == before,
		"메뉴가 열린 동안 적 행동이 멈춤")
	menu.give_up_button.grab_focus()
	await _tap(_action("ui_accept"))
	# 확정과 같은 호출 안에서 본다. 다음 프레임이면 멈췄던 적 행동이 끝났을 수 있다.
	menu.confirm.get_ok_button().pressed.emit()
	_check(actions.is_over() and not actions.is_victory() and hud.result_label.text == "패배", "적 턴 중 포기도 패배")
	_check(not GameSave.has_save(), "적 턴 중에도 포기한 순간 바로 저장을 지움")
	_check(battle.get("_enemy_turn_running") and hud.result_button.disabled, "진행 중인 적 행동이 끝날 때까지 결과 버튼 잠금")
	# 아군을 전멸시킨 적 행동도 끝나며 이 저장 자리를 지난다.
	battle.call("_pause_enemy_action")
	_check(not (battle.get("_turn_start") as Dictionary).is_empty() and not GameSave.has_save(), "런을 끝낸 적 행동은 적 턴 시작 상태를 저장하지 않음")
	var waited: float = 0.0
	while battle.get("_enemy_turn_running") and waited < 5.0:
		await create_timer(0.05).timeout
		waited += 0.05
	_check(not battle.get("_enemy_turn_running") and not hud.result_button.disabled
		and hud.get_node("Result").visible, "적 턴이 끝난 뒤 결과 버튼이 풀림")
	_check(not GameSave.has_save(), "남은 적 행동이 끝나도 지운 저장을 다시 만들지 않음")


## 전멸한 결과 화면은 파티마다 무엇에 쓰러졌는지 알린다. 공격은 누구의 무슨 동작인지, 턴 시작 피해는 상태 이름, 낭떠러지는 낙사다.
func _check_fallen(battle: Node2D) -> void:
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var party: Array[CombatUnit] = battle.get("party")
	var enemy: CombatUnit = (battle.get("units") as Array[CombatUnit]).filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	var causes: Dictionary[CombatUnit, String] = actions.resolution.fallen_causes
	var pit: Vector2i = Vector2i(0, 0)
	party[0].hit_points = 1
	actions.grid.pits.append(pit)
	actions.resolution.land(party[0], pit)
	_check(causes == {party[0]: "낙사"}, "낭떠러지에 떨어진 까닭: %s" % causes)
	_check(not hud.get_node("Result").visible, "한 명이 남아 있으면 결과 화면이 없음")
	# 앞 스테이지에서 쓰러졌거나 이어하기 전에 쓰러지면 까닭이 남아 있지 않다.
	causes.clear()
	party[1].hit_points = 1
	party[1].status_effects.assign([])
	actions.status_clock.apply_status(enemy, party[1], "burn")
	actions.status_clock.on_turn_started(party[1])
	actions.changed.emit()
	await process_frame
	_check(_fallen_rows(hud) == ["아군 전사", "앞서 쓰러짐", "아군 궁수", "화상"], "턴 시작 피해로 쓰러진 까닭: %s" % [_fallen_rows(hud)])
	_check((hud.get_node("Result/Panel/Contents/Stage") as Label).text == "1막 · 1스테이지 · 1라운드", "진 라운드까지 보임")
	# 마지막 아군이 순서의 끝이면 빠지면서 라운드가 넘어가지만 쓰러진 라운드를 보인다.
	(battle.get("turns") as CombatTurns).round_number += 1
	actions.changed.emit()
	await process_frame
	_check((hud.get_node("Result/Panel/Contents/Stage") as Label).text.ends_with("1라운드"), "쓰러진 뒤 넘어간 라운드는 보이지 않음")
	causes.clear()
	party[1].hit_points = 1
	actions.resolution.deal_damage(enemy, party[1], "attack", false)
	actions.changed.emit()
	await process_frame
	_check(_fallen_rows(hud)[3] == enemy.get_display_name() + " · 공격", "공격한 적과 동작: %s" % [_fallen_rows(hud)])
	for window: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = window
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, hud.get_viewport_rect().size)
		for part: String in ["Panel", "Emblem"]:
			var shown: Rect2 = (hud.get_node("Result/" + part) as Control).get_global_rect()
			_check(screen.encloses(shown) and absf(shown.get_center().x - screen.get_center().x) <= 1.0,
				"%s: 쓰러진 까닭을 보인 결과 화면의 %s가 화면 가운데" % [window, part])
	root.size = WINDOWS[0]


## 아군이 순서의 끝일 때 포기하면 아군이 빠지면서 라운드가 넘어가지만 포기한 라운드를 보인다.
func _check_give_up_round(battle: Node2D) -> void:
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var order: Array[CombatUnit] = []
	order.assign(battle.get("units"))
	order.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool: return not a.is_ally and b.is_ally)
	ScriptedDice.arrange_turns(turns, order, order)
	for index: int in order.size():
		if not turns.current_unit.is_ally:
			turns.end_turn()
	_check(turns.current_unit.is_ally and turns.round_number == 1, "적이 모두 끝난 1라운드의 아군 턴")
	battle.call("_give_up")
	await process_frame
	_check(turns.round_number == 2 and ((battle.get_node("UI/TurnHud/Result/Panel/Contents/Stage") as Label).text.ends_with(" 1라운드")),
		"포기한 라운드를 보임: %s" % (battle.get_node("UI/TurnHud/Result/Panel/Contents/Stage") as Label).text)


func _fallen_rows(hud: CombatTurnHud) -> Array[String]:
	var rows: Array[String] = []
	for label: Node in hud.get_node("Result/Panel/Contents/Fallen").find_children("*", "Label", true, false).slice(1):
		rows.append((label as Label).text)
	return rows


func _snapshot(battle: Node2D) -> Array:
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var state: Array = [turns.current_unit, (battle.get_node("UI/TurnHud") as CombatTurnHud).message_label.text]
	for unit: CombatUnit in battle.get("units"):
		state.append([unit.cell, unit.position, unit.is_moving, unit.facing_left, unit.hit_points,
			unit.movement_left, unit.action_left])
	return state


func _shown(menu: PauseMenu) -> Array:
	return menu.menu.get_children().filter(func(node: Node) -> bool:
		return node is Button and (node as Button).visible).map(func(button: Button) -> String:
			return button.text)


## ADR 0002의 여섯 창에서 메뉴와 열린 화면이 논리 화면 안에 겹치지 않고 들어간다.
func _check_layout(menu: PauseMenu) -> void:
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, menu.get_viewport_rect().size)
		_check(screen.size == LOGICAL.get(size, screen.size), "%s: 논리 화면 %s" % [size, screen.size])
		_check(menu.get_global_rect() == screen, "%s: 메뉴가 논리 화면 전체를 덮음" % size)
		var areas: Array[Control] = []
		if menu.settings.visible:
			_check(menu.settings.get_global_rect() == screen, "%s: 설정이 화면 전체" % size)
			areas = [menu.settings.find_child("Heading") as Control, menu.settings.back_button]
			# 언어 칸은 고를 언어가 둘 이상일 때만 보인다 (#900).
			areas.append_array(menu.settings.find_child("Grid").get_children().filter(
				func(cell: Control) -> bool: return cell.visible))
		elif menu.help.visible:
			_check(menu.help.get_global_rect() == screen, "%s: 도움말이 화면 전체" % size)
			areas = [menu.help.find_child("Heading") as Control, menu.help.tabs, menu.help.scroll, menu.help.back_button]
			_check(not menu.help.tabs.get_offset_buttons_visible(), "%s: 도움말 탭이 모두 보임" % size)
		else:
			for node: Node in menu.menu.get_children():
				if (node as Control).visible:
					areas.append(node as Control)
		for index: int in range(areas.size()):
			var rect: Rect2 = areas[index].get_global_rect()
			_check(screen.encloses(rect), "%s: 화면 안: %s" % [size, areas[index].name])
			for other: Control in areas.slice(index + 1):
				_check(not rect.intersects(other.get_global_rect()),
					"%s: 겹치지 않음: %s, %s" % [size, areas[index].name, other.name])
	root.size = WINDOWS[0]
	await process_frame
	await process_frame


func _check_dialog_layout(dialog: ConfirmationDialog) -> void:
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		dialog.popup_centered(Vector2i(360, 110))
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, dialog.get_parent().get_viewport().get_visible_rect().size)
		_check(screen.encloses(Rect2(dialog.position, dialog.size)) and dialog.get_label().get_line_count() <= 2,
			"%s: 확인 창이 화면 안: %s / %s" % [size, Rect2(dialog.position, dialog.size), screen])
	root.size = WINDOWS[0]
	await process_frame
	dialog.get_cancel_button().grab_focus()


func _focus_name() -> String:
	var owner: Control = root.gui_get_focus_owner()
	return owner.name if owner else "-"


func _key(keycode: Key, physical: Key = KEY_NONE) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = physical
	return event


func _action(action: String) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	return event


func _joypad(button: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	return event


func _click(position: Vector2) -> void:
	var point: Vector2 = root.get_final_transform() * position
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.global_position = point
	await _tap(click)


## 누름과 뗌을 한 프레임씩 보낸다.
func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	event.set("pressed", false)
	Input.parse_input_event(event)
	await process_frame


func _finish() -> void:
	print("Pause: %d checks, %d failures;" % [checks, failures])
	paused = false
	GameSave.autosave = false
	if current_scene:
		current_scene.queue_free()
	await process_frame
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	quit(0 if failures == 0 else 1)
