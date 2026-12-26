extends SceneTree
## 조개 수집 동아리를 게임에 끼운 흐름(#1167): 1막을 깨고 들어가 조개를 올리고 굴리고 면을 맡길 때마다 저장되고,
## 그 저장을 이어하면 같은 화면·조개·주사위로 돌아오며, 맡긴 면을 정비에서 되찾는지 본다.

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
	var loot: CombatLoot = battle.get("loot")
	var party: Array[CombatUnit] = battle.get("party")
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
	var gold: int = loot.gold
	var face: int = club.pawn(party[1])
	_check(face != 0 and loot.gold == gold + ShellClubRules.PAWN_GOLD, "면을 맡김")
	await _check_saved(battle, "면 저당")
	screen.leave_button.pressed.emit()
	var preparation: CombatPreparation = battle.get("preparation")
	_check(_club(battle) == null and preparation.visible, "나가면 장착할 정비가 열림")
	_check(not GameSave.read().sections.has("hub"), "나간 뒤에는 동아리로 돌아가지 않음")
	await _test_redeem(battle, face)
	await _free(battle)


## 정비의 `되찾기`는 25G를 내고 면을 돌려받고 저장한다. 골드가 모자라면 꺼진다.
func _test_redeem(battle: Node2D, face: int) -> void:
	var preparation: CombatPreparation = battle.get("preparation")
	var loot: CombatLoot = battle.get("loot")
	var party: Array[CombatUnit] = battle.get("party")
	_check(preparation.find_child("RedeemFace0", true, false) == null, "맡기지 않은 아군에는 버튼이 없음")
	var gold: int = loot.gold
	loot.gold = ShellClubRules.REDEEM_GOLD - 1
	preparation.refresh()
	var button: Button = preparation.find_child("RedeemFace1", true, false) as Button
	_check(button.disabled and button.tooltip_text.begins_with("골드 부족"), "골드가 모자라면 꺼지고 이유를 보임")
	preparation.redeem_face(1)
	_check(party[1].pawned_finesse_face == face and loot.gold == ShellClubRules.REDEEM_GOLD - 1, "모자라면 되찾지 못함")
	loot.gold = gold
	preparation.refresh()
	preparation.select_cell("weapon", 0)
	_check((preparation.find_child("RedeemFace1", true, false) as Button) != null, "다른 칸을 골라도 되찾기가 남음")
	battle.call("_process", 0.0)
	var restored: Node2D = _restored("맡긴 채 정비")
	var restored_party: Array[CombatUnit] = restored.get("party")
	_check(restored_party[1].pawned_finesse_face == face, "맡긴 면은 저장에 남음")
	await _free(restored)
	await _test_two_faces(preparation, loot, party)
	loot.gold = gold
	preparation.refresh()
	(preparation.find_child("RedeemFace1", true, false) as Button).pressed.emit()
	_check(party[1].pawned_finesse_face == 0 and loot.gold == gold - ShellClubRules.REDEEM_GOLD, "25G에 되찾음")
	_check(preparation.find_child("RedeemFace1", true, false) == null, "되찾으면 줄이 사라짐")
	battle.call("_process", 0.0)
	_check(GameSave.read().sections.combat == battle.call("combat_state"), "되찾은 상태를 저장")


## 둘 다 맡기고 받지 않은 보상이 한 줄 차 있어도 두 버튼이 보이는 자리에 있고, 하나를 되찾으면 남은 버튼으로 간다.
func _test_two_faces(preparation: CombatPreparation, loot: CombatLoot, party: Array[CombatUnit]) -> void:
	var kept: Array[Dictionary] = preparation.rewards.duplicate()
	# 글이 가장 긴 때. 전사의 주사위에 없는 눈이라도 폭만 본다.
	party[0].pawned_finesse_face = 17
	while preparation.rewards.size() < 7:
		preparation.rewards.append(loot.make_item("healing_potion"))
	loot.gold = ShellClubRules.REDEEM_GOLD + 5
	for locale: String in ["en", "ko"]:
		TranslationServer.set_locale(locale)
		preparation.refresh()
		await process_frame
		await process_frame
		_check(preparation.continue_button.get_global_rect().end.x <= root.get_visible_rect().size.x, locale + ": 화면이 옆으로 넘치지 않음")
		var shown: Rect2 = (preparation.content.get_parent() as Control).get_global_rect()
		for ally: int in range(2):
			var button: Button = preparation.find_child("RedeemFace%d" % ally, true, false) as Button
			_check(shown.encloses(button.get_global_rect()), "%s: 되찾기 %d이 스크롤 없이 보임" % [locale, ally])
	(preparation.find_child("RedeemFace0", true, false) as Button).pressed.emit()
	var left: Button = preparation.find_child("RedeemFace1", true, false) as Button
	_check(party[0].pawned_finesse_face == 0 and left.disabled and left.has_focus(), "골드가 모자라도 진행 버튼이 아니라 남은 되찾기로 감")
	preparation.rewards.assign(kept)


func _value(thrown: ShellClubRules.Throw) -> int:
	return thrown.value
