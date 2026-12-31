extends SceneTree
## 정비와 거점 화면을 처음 열 때의 안내: 짚는 곳이 실제 화면에 있는지, 끄고 켜기, 본 것 기억, 영어 폭.
const TIMEOUT_SECONDS: float = 120.0
const TEST_DIR: String = "user://tests/screen-guide"
## 거점을 여는 스테이지(2-1). 테스트 진입이 막 사이의 거점부터 연다.
const HUB_STAGE: int = 3
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	create_timer(TIMEOUT_SECONDS).timeout.connect(func() -> void:
		push_error("화면 안내 검사 시간 초과")
		quit(1))
	var directory: String = TEST_DIR.path_join(str(OS.get_process_id()))
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory.path_join("save.bin")
	GameSettings.path = directory.path_join("settings.cfg")
	GameSave.autosave = true
	# 화면 없이 돌면 창이 64×64로 시작한다.
	root.size = Vector2i(1280, 720)
	await process_frame
	_check(HubFacilities.FACILITIES.keys().all(func(id: String) -> bool: return TutorialContent.GUIDES.has(id)), "거점 시설마다 안내가 있음")
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		GameSettings.set_tutorial(true)
		for id: String in TutorialContent.GUIDES:
			await _test_steps(id, locale)
	TranslationServer.set_locale("ko")
	await _test_press_and_skip()
	await _test_nothing_to_point_at()
	await _test_target_used_up()
	await _test_switch()
	GameSave.delete()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	print("Screen guide: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


## 걸음마다 짚은 곳이 화면에 있고, 안내 창이 화면 안에 들며 짚은 곳을 다 덮지 않는다. 다 보면 다시 나오지 않는다.
func _test_steps(id: String, locale: String) -> void:
	var game: Node = await _open(id)
	var guide: ScreenGuide = _guide(game)
	var label: String = "%s %s" % [locale, id]
	if guide == null:
		_check(false, label + ": 안내가 붙음")
		return
	var steps: Array = TutorialContent.GUIDES[id]
	for index: int in range(steps.size()):
		_check(guide.is_showing() and guide.step() == steps[index], "%s: 건너뛴 걸음 없이 %d번째" % [label, index + 1])
		if not guide.is_showing():
			break
		var panel: Rect2 = guide.overlay.panel.get_rect()
		var target: Rect2 = guide.target_rect(index)
		_check(Rect2(Vector2.ZERO, guide.size).encloses(panel), "%s %d: 안내 창이 화면 안 %s" % [label, index + 1, panel])
		_check(panel.size.y < 90.0 and panel.size.x < 330.0, "%s %d: 안내 창이 작음 %s" % [label, index + 1, panel.size])
		_check(not panel.encloses(target) and target.has_area(), "%s %d: 짚은 곳이 보임 %s" % [label, index + 1, target])
		_check(guide.overlay.next_button.has_focus() and guide.overlay.progress.visible == (steps.size() > 1)
			and guide.overlay.progress.text == "%d/%d" % [index + 1, steps.size()],
			"%s %d: 키보드로 넘길 수 있고, 둘 이상이면 몇 번째인지 보임" % [label, index + 1])
		guide.overlay.next_button.pressed.emit()
		await _settle()
	_check(not guide.is_showing() and not guide.overlay.panel.visible and id in GameSettings.tutorial_seen(), label + ": 끝까지 보면 닫고 기억함")
	var focused: Control = root.gui_get_focus_owner()
	_check(focused != null and focused.is_visible_in_tree() and not guide.is_ancestor_of(focused), label + ": 화면으로 포커스가 돌아감")
	await _close(game)
	game = await _open(id)
	_check(not _guide(game).is_showing(), label + ": 다시 열면 나오지 않음")
	await _close(game)


## 짚은 곳을 직접 눌러도 넘어가고, 건너뛰면 남은 걸음을 보이지 않는다.
func _test_press_and_skip() -> void:
	GameSettings.set_tutorial(true)
	var game: Node = await _open(TutorialContent.FORGE)
	var guide: ScreenGuide = _guide(game)
	await _click((guide.get_parent().find_children("Gear_*", "Button", true, false)[1] as Button).get_global_rect().get_center())
	_check(not guide.is_showing() and TutorialContent.FORGE in GameSettings.tutorial_seen(), "짚은 장비를 누르면 하나뿐인 걸음을 끝냄")
	await _close(game)
	game = await _open(TutorialContent.SHOP)
	guide = _guide(game)
	await _click((guide.get_parent().find_child("Stock0", true, false) as Control).get_global_rect().get_center())
	_check(not guide.is_showing() and TutorialContent.SHOP in GameSettings.tutorial_seen(), "마지막 걸음에서 다른 물건을 고르면 안내가 그 설명을 가리지 않게 끝남")
	await _close(game)
	game = await _open(TutorialContent.PREPARATION)
	guide = _guide(game)
	await _click(Vector2(320, 340))
	_check(guide.is_showing() and guide.overlay.panel.visible, "걸음이 남았으면 다른 곳을 눌러도 그대로 있음")
	var next_at: Vector2 = guide.overlay.next_button.get_global_rect().get_center()
	await _click(next_at)
	await _click(next_at, true)
	_check(guide.is_showing() and guide.overlay.progress.text == "2/4", "다음을 더블클릭해도 둘째 걸음이 남음")
	await _click(guide.overlay.panel.get_global_rect().position + Vector2(4, 4))
	_check(guide.is_showing(), "안내 창 안을 누르면 닫히지 않음")
	guide.overlay.guide_skip_button.pressed.emit()
	await _settle()
	_check(not guide.is_showing() and TutorialContent.PREPARATION in GameSettings.tutorial_seen(), "건너뛰면 닫고 기억함")
	await _close(game)


## 짚을 것이 하나도 없는 화면에서는 본 것으로 치지 않는다.
func _test_nothing_to_point_at() -> void:
	GameSettings.set_tutorial(true)
	var game: Node = await _open(TutorialContent.FORGE)
	var guide: ScreenGuide = _guide(game)
	var gear: Array[Node] = guide.get_parent().find_children("Gear_*", "Button", true, false)
	for button: Button in gear:
		button.visible = false
	guide.open()
	await _settle()
	_check(not guide.is_showing() and TutorialContent.FORGE not in GameSettings.tutorial_seen(), "장비가 없으면 안내를 미룸")
	for button: Button in gear:
		button.visible = true
	guide.open()
	await _settle()
	_check(guide.is_showing() and guide.overlay.panel.visible, "장비가 생기면 안내함")
	guide.finish()
	await _close(game)


## 안내대로 아이템을 옮겨 짚던 칸이 없어지면 다음 걸음으로 간다.
func _test_target_used_up() -> void:
	GameSettings.set_tutorial(true)
	var game: Node = await _open(TutorialContent.PREPARATION)
	var guide: ScreenGuide = _guide(game)
	var prep: CombatPreparation = guide.get_parent() as CombatPreparation
	await create_timer(0.6).timeout
	guide.overlay.next_button.pressed.emit()
	await _settle()
	_check(guide.step() == TutorialContent.GUIDES[TutorialContent.PREPARATION][1], "주사위 강화 다음이 아이템 걸음")
	(game.get_node("Battle").get("loot") as CombatLoot).bag.clear()
	prep.refresh()
	for frame: int in range(12):
		await process_frame
	_check(guide.is_showing() and guide.overlay.panel.visible and guide.step() == TutorialContent.GUIDES[TutorialContent.PREPARATION][2],
		"아이템이 없어지면 스킬 걸음으로 감")
	await _click((prep.find_child("SkillTab", true, false) as Control).get_global_rect().get_center())
	for frame: int in range(12):
		await process_frame
	_check(guide.is_showing() and guide.step() == TutorialContent.GUIDES[TutorialContent.PREPARATION][3], "짚은 스킬 탭을 직접 눌러도 다음 걸음이 남음")
	var health: Control = prep.find_child("Health0", true, false) as Control
	health.visible = false
	for frame: int in range(12):
		await process_frame
	_check(guide.is_showing() and not guide.overlay.panel.visible and TutorialContent.PREPARATION not in GameSettings.tutorial_seen(),
		"짚을 곳이 없는 동안에는 안내 창을 감추고 기다림")
	health.visible = true
	await _settle()
	_check(guide.overlay.panel.visible, "짚을 곳이 돌아오면 다시 보임")
	guide.finish()
	await _close(game)


## 끄면 열려 있는 안내가 사라지고, 켜면 처음부터 나온다.
func _test_switch() -> void:
	GameSettings.set_tutorial(true)
	GameSettings.set_tutorial(false)
	var game: Node = await _open(TutorialContent.FORGE)
	var guide: ScreenGuide = _guide(game)
	_check(not guide.is_showing() and GameSettings.tutorial_seen().is_empty(), "끄면 나오지 않고 본 것으로 적지도 않음")
	GameSettings.set_tutorial(true)
	await _settle()
	_check(guide.is_showing() and guide.step() == TutorialContent.GUIDES[TutorialContent.FORGE][0], "화면을 연 채로 켜면 바로 처음부터")
	GameSettings.set_tutorial(false)
	await _settle()
	_check(not guide.is_showing() and not guide.overlay.panel.visible, "보던 안내도 끄면 사라짐")
	var focused: Control = root.gui_get_focus_owner()
	_check(focused != null and focused.is_visible_in_tree() and not guide.is_ancestor_of(focused), "끄면 포커스가 화면으로 돌아감: %s" % focused)
	await _close(game)
	GameSettings.set_tutorial(true)


func _open(id: String) -> Node:
	var game: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle: Node2D = game.get_node("Battle") as Node2D
	if id == TutorialContent.PREPARATION:
		battle.call("configure_new_run", 0, true)
	else:
		battle.call("configure_new_run", HUB_STAGE, false, id)
	root.add_child(game)
	await _settle()
	return game


func _guide(game: Node) -> ScreenGuide:
	return game.find_child("ScreenGuide", true, false) as ScreenGuide


func _click(at: Vector2, double_click: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.double_click = double_click and pressed
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		root.push_input(event)
	await _settle()


func _settle() -> void:
	for frame: int in range(4):
		await process_frame


func _close(game: Node) -> void:
	game.queue_free()
	await _settle()
