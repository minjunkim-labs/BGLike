extends SceneTree
## 조개 수집 동아리를 게임에 끼운 흐름(#1167): 1막을 깨고 들어가 조개를 올리고 굴리고 바꿀 때마다 저장되고,
## 그 저장을 이어하면 같은 화면·조개·주사위로 돌아오는지, 면을 맡긴 옛 저장을 어떻게 읽는지 본다.

var directory: String = "user://tests/shell_club/%d" % OS.get_process_id()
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
	# 처음 여는 화면의 안내는 screen_guide_test.gd가 본다.
	GameSettings.set_tutorial(false)
	GameSave.autosave = true
	_check(HubFacilities.is_open("shell_club"), "시설 풀에 들어 있음")
	await _test_visit()
	GameSave.autosave = false
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	print("Shell club battle: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _battle() -> Node2D:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	return battle


func _free(battle: Node2D) -> void:
	battle.get_parent().queue_free()
	await process_frame


func _club(battle: Node2D) -> ShellClubScreen:
	return battle.get("hub_screen") as ShellClubScreen


## 지금 파일에 있는 저장을 새 장면에 이어한다.
func _restored(label: String) -> Node2D:
	var restored: Node2D = _battle()
	restored.call("start_battle")
	_check(restored.call("restore_save", GameSave.read().get("sections", {})), label + ": 이어함")
	return restored


## 저장이 그 순간의 전투·동아리와 같고 이어하면 같은 화면이다.
func _check_saved(battle: Node2D, label: String) -> void:
	var state: Dictionary = _club(battle).club.save_state()
	var sections: Dictionary = GameSave.read().get("sections", {})
	_check(sections.get("hub") == state and sections.get("combat") == battle.call("combat_state"), label + ": 바로 저장")
	var restored: Node2D = _restored(label)
	_check(_club(restored) != null and _club(restored).club.save_state() == state
		and restored.call("combat_state") == battle.call("combat_state"), label + ": 이어한 진행이 같음")
	await _free(restored)


func _test_visit() -> void:
	var battle: Node2D = _battle()
	var progress: CombatActProgress = battle.get("progress")
	progress.stage_index = 2
	battle.call("_start_stage", false)
	battle.call("start_battle")
	var actions: CombatActions = battle.get("actions")
	for unit: CombatUnit in actions.units:
		if not unit.is_ally:
			actions.incapacitate(unit)
	actions.changed.emit()
	battle.call("_process", 0.0)
	battle.set("_victory_waiting", false)
	# 전투 주사위로 시설을 뽑으므로 동아리가 나오는 seed를 찾아 둔다.
	var trial: CombatDice = CombatDice.new()
	for seed_value: int in range(100):
		trial.seed = seed_value
		if HubFacilities.pick(progress.facilities, trial) == "shell_club":
			actions.dice.seed = seed_value
			break
	battle.call("_confirm_result")
	battle.preparation.continue_button.pressed.emit()
	battle.preparation.discard_dialog.confirmed.emit()
	var screen: ShellClubScreen = _club(battle)
	_check(screen != null, "1막을 깨면 동아리가 열림")
	if screen == null:
		await _free(battle)
		return
	var club: ShellClubRules = screen.club
	await _check_saved(battle, "도착")
	screen._use_spot(Vector2i(1, 1), true)
	await _check_saved(battle, "조개를 올림")
	# 같은 저장에서 두 번 굴려도 같은 눈이 나온다.
	var again: Node2D = _restored("굴리기 전")
	var replay: ShellClubRules.RoundResult = _club(again).club.roll()
	await _free(again)
	var rolled: ShellClubRules.RoundResult = club.roll()
	_check(rolled.throws.map(_value) == replay.throws.map(_value) and rolled.returned == replay.returned, "불러와 다시 굴려도 같은 결과")
	await _check_saved(battle, "굴림")
	club.shells = 5
	_check(club.exchange(ShellClubRules.Prize.POTION), "물약으로 바꿈")
	await _check_saved(battle, "교환")
	await _test_old_pawn(battle, "동아리")
	screen.leave_button.pressed.emit()
	var preparation: CombatPreparation = battle.get("preparation")
	_check(_club(battle) == null and preparation.visible, "나가면 장착할 정비가 열림")
	_check(not GameSave.read().sections.has("hub"), "나간 뒤에는 동아리로 돌아가지 않음")
	battle.call("_process", 0.0)
	_check(GameSave.read().sections.has("preparation"), "정비를 저장")
	await _test_old_pawn(battle, "정비")
	await _free(battle)


## 면 저당(#1167)이 있던 때의 저장. 두 아군이 면을 맡긴 채였어도 그대로 이어지고, 맡긴 면은 값 없이 원래 눈으로 돌아온다(#1220).
func _test_old_pawn(battle: Node2D, label: String) -> void:
	var saved: Dictionary = GameSave.read()
	var sections: Dictionary = saved.sections.duplicate(true)
	sections.combat.units[0]["pawned_finesse_face"] = 4
	sections.combat.units[1]["pawned_finesse_face"] = 17
	if sections.has("hub"):
		sections.hub["pawns"] = 2
	GameSave.write(saved.act, saved.stage, sections)
	var restored: Node2D = _restored("면을 맡긴 옛 %s 저장" % label)
	_check(restored.call("combat_state") == battle.call("combat_state"), label + ": 맡긴 면만 사라지고 나머지는 그대로")
	_check((_club(restored) != null) == sections.has("hub") and restored.get("preparation").visible == sections.has("preparation"), label + ": 같은 화면으로 이어함")
	await _free(restored)
	GameSave.write(saved.act, saved.stage, saved.sections)


func _value(thrown: ShellClubRules.Throw) -> int:
	return thrown.value
