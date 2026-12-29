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
	await _test_press_through_refining()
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
		_check(guide.overlay.next_button.has_focus() and guide.overlay.progress.text == "%d/%d" % [index + 1, steps.size()],
			"%s %d: 키보드로 넘길 수 있고 몇 번째인지 보임" % [label, index + 1])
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
	var game: Node = await _open(TutorialContent.SHOP)
	var guide: ScreenGuide = _guide(game)
	await _click(guide.target_rect(0).position + Vector2(20, 20))
	_check(guide.is_showing() and guide.step() == TutorialContent.GUIDES[TutorialContent.SHOP][1], "짚은 물건을 누르면 다음 걸음")
	await _click(Vector2(320, 340))
	_check(guide.step() == TutorialContent.GUIDES[TutorialContent.SHOP][1], "다른 곳을 눌러도 그 걸음이 남음: %s" % ("닫힘" if not guide.is_showing() else guide.step().text))
	guide.overlay.guide_skip_button.pressed.emit()
	await _settle()
	_check(not guide.is_showing() and TutorialContent.SHOP in GameSettings.tutorial_seen(), "건너뛰면 닫고 기억함")
	await _close(game)


## 짚은 `재련`을 바로 눌러 굴리는 동안 버튼이 사라져도, 돌아온 뒤 남은 걸음을 보인다.
func _test_press_through_refining() -> void:
	GameSettings.set_tutorial(true)
	var game: Node = await _open(TutorialContent.FORGE)
	var guide: ScreenGuide = _guide(game)
	var steps: Array = TutorialContent.GUIDES[TutorialContent.FORGE]
	# 장비를 누르면 화면이 칸을 새로 만들어 한두 프레임은 다음 걸음의 칸에 넓이가 없다.
	await _click((guide.get_parent().find_children("Gear_*", "Button", true, false)[1] as Button).get_global_rect().get_center())
	_check(guide.is_showing() and guide.overlay.panel.visible and guide.step() == steps[1], "장비를 누르면 굴릴 캐릭터 걸음")
	while guide.is_showing() and guide.step() != steps[2]:
		guide.next()
		await _settle()
	await _click(guide.target_rect(2).get_center())
	for frame: int in range(20):
		await process_frame
	var hub: HubScreen = guide.get_parent() as HubScreen
	_check(hub.locked and guide.is_showing() and not guide.overlay.panel.visible and TutorialContent.FORGE not in GameSettings.tutorial_seen(),
		"굴리는 동안에는 안내 창을 감추고 기다림")
	for frame: int in range(1200):
		if not hub.locked:
			break
		await process_frame
	await _settle()
	var take: Button = hub.find_child("Take", true, false) as Button
	if take != null:
		take.pressed.emit()
	await _settle()
	await _settle()
	# 파손되면 장비를 다시 골라야 분해 단추가 나온다.
	if hub.find_child("Dismantle", true, false) == null:
		(hub.find_children("Gear_*", "Button", true, false)[0] as Button).pressed.emit()
		await _settle()
	_check(guide.is_showing() and guide.overlay.panel.visible and guide.step() == steps[3], "버튼이 돌아오면 남은 걸음을 보임")
	guide.finish()
	await _close(game)


## 안내대로 아이템을 옮겨 짚던 칸이 없어지면 다음 걸음으로 간다.
func _test_target_used_up() -> void:
	GameSettings.set_tutorial(true)
	var game: Node = await _open(TutorialContent.PREPARATION)
	var guide: ScreenGuide = _guide(game)
	var prep: CombatPreparation = guide.get_parent() as CombatPreparation
	(game.get_node("Battle").get("loot") as CombatLoot).bag.clear()
	prep.refresh()
	for frame: int in range(12):
		await process_frame
	_check(guide.is_showing() and guide.overlay.panel.visible and guide.step() == TutorialContent.GUIDES[TutorialContent.PREPARATION][1],
		"아이템이 없어지면 HP 걸음으로 감")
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


func _click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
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
