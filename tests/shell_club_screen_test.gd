extends SceneTree
## 조개 수집 동아리 화면(#1167): 판의 자리를 마우스·방향키로 고르고, 굴림·교환이 규칙과 같은지, 설명이 칸을 넘지 않는지 확인한다.

const HubItems = preload("res://tests/hub_items.gd")
const MonsterBaseline = preload("res://tests/monster_baseline.gd")

var checks: int = 0
var failures: int = 0
var loot: CombatLoot
var party: Array[CombatUnit] = []
var club: ShellClubRules
var screen: ShellClubScreen
var _heard: Array[AudioStream] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _open([CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER])
	_test_spots()
	await _test_input()
	await _test_actions()
	await _test_first_click()
	await _test_roll()
	await _test_lost_bet()
	_test_die_sounds()
	await _test_collect()
	await _test_without_jackpot()
	await _test_one_standing()
	# 절대성공 면이 있는 아군이 없는 파티는 절대성공 칸에 가장 긴 이유가 뜬다.
	for kinds: Array in [[CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER], [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.MAGE],
			[CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE]]:
		_close()
		await _open(Array(kinds, TYPE_INT, &"", null))
		for locale: String in ["ko", "en"]:
			TranslationServer.set_locale(locale)
			await _test_fit(locale)
			await _test_jackpot_fit(locale)
			await _test_jackpot_result_fit(locale)
	await _test_wear_dice()
	_close()
	await process_frame
	print("Shell club screen: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _open(kinds: Array[CombatUnit.Kind]) -> void:
	# 굴림은 두 자릿수 눈이 나오는 큰 주사위로 본다.
	MonsterBaseline.use_starting_dice()
	loot = CombatLoot.new()
	loot.earn_gold(100)
	for kind: CombatUnit.Kind in kinds:
		party.append(CombatUnit.new_ally(kind))
		# 절대성공 면은 강화로만 생긴다. 절대성공 칸의 여러 상태를 보려고 궁수에게만 준다.
		if kind == CombatUnit.Kind.ARCHER:
			party[-1].absolute_faces = {CombatUnit.Ability.FINESSE: 3}
	var dice: CombatDice = CombatDice.new()
	dice.seed = 11
	club = ShellClubRules.new()
	club.enter(loot, party, dice, 1)
	club.begin()
	MonsterBaseline.use_grown_dice()
	await _show()


func _show() -> void:
	if screen != null:
		root.remove_child(screen)
		screen.free()
	screen = ShellClubScreen.new()
	screen.open(club)
	root.add_child(screen)
	for frame: int in range(3):
		await process_frame


func _close() -> void:
	root.remove_child(screen)
	screen.free()
	screen = null
	for unit: CombatUnit in party:
		unit.free()
	party.clear()


func _button(node_name: String) -> Button:
	return screen.find_child(node_name, true, false) as Button


func _click(spot: Vector2i, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = _point(spot)
	screen.board._gui_input(event)


## 자리의 한가운데. 조개 그림은 칸의 글을 피해 내려가 있어 그 위치를 쓰지 않는다.
func _point(spot: Vector2i) -> Vector2:
	return ShellBoard.CELL_SIZE / 2.0 + Vector2(spot) * ShellBoard.PITCH / 2.0


func _press(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	screen.board._gui_input(event)


func _push(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _test_spots() -> void:
	for y: int in range(ShellClubRules.JACKPOT.y + 1):
		for x: int in range(ShellClubRules.JACKPOT.x + 1):
			if ShellClubRules.is_spot(Vector2i(x, y)):
				_check(screen.board.spot_at(_point(Vector2i(x, y))) == Vector2i(x, y), "가리킨 자리 (%d, %d)" % [x, y])
	# 절대성공 칸과 맞닿은 선과 모서리는 가리키면 그 점이 든 칸이 된다.
	var jackpot: Rect2 = screen.board._cell_rect(ShellClubRules.JACKPOT)
	for inside: Vector2 in [Vector2(1, 1), Vector2(1, 20), Vector2(20, 1)]:
		_check(screen.board.spot_at(jackpot.position + inside) == ShellClubRules.JACKPOT, "절대성공 칸의 가장자리 %s도 절대성공 칸" % inside)
	_check(screen.board.spot_at(jackpot.position + Vector2(-ShellBoard.GAP - 1, 20)) == ShellClubRules.cell_of(23)
		and screen.board.spot_at(jackpot.position + Vector2(20, -ShellBoard.GAP - 1)) == ShellClubRules.cell_of(20), "그 옆과 위는 23과 20의 칸")
	_check(screen.board.spot_at(Vector2(1, 1)) == Vector2i.ZERO, "판의 바깥 모서리는 칸")
	_check(screen.board.spot_at(Vector2(-1, 5)) == ShellBoard.NOWHERE, "판 밖")


func _test_input() -> void:
	_check(screen.board.has_focus() and not screen.board.is_pointing(), "열면 판에 포커스가 있고 설명은 방법 안내")
	_check(screen.roll_button.disabled, "올린 조개가 없으면 굴리지 못함")
	# 안내는 건 조개 1개가 몇 개로 돌아오는지를 판의 배당과 같은 수로 보인다.
	var highest: int = club.reachable_faces()[-1]
	_check(_detail_texts() == [str(highest), "×%d" % ShellClubRules.PAYOUTS[highest - 1], "1", "주사위 %d" % highest, "1",
		str(ShellClubRules.PAYOUTS[highest - 1]), "다른 숫자", "1", "0"], "처음 안내: %s" % [_detail_texts()])
	for index: int in range(club.party.size()):
		var values: String = ["2~6", "6~21"][index]
		_check(_button("Die%d" % index).find_children("*", "Label", true, false).any(func(label: Label) -> bool:
			return label.text == values), "주사위 칸에 나오는 숫자의 범위 %s" % values)
	for prize: int in range(club.prizes.size()):
		var shown: String = ItemCell.format_tooltip(screen.find_child("Prize%d" % prize, true, false))
		_check(club.prizes[prize].all(func(item: Dictionary) -> bool: return loot.name_of(item) in shown), "상품 칸의 설명에 아이템 이름이 모두 있음: " + shown)
	# 두 개짜리 상품의 설명은 아이템마다 제 이름 아래에 제 효과나 견준 값이 온다.
	for ids: Array in [["healing_potion", "oil_bottle"], ["oil_bottle", "healing_potion"], ["trial_weapon", "trial_armor"]]:
		var cell: Button = Button.new()
		var items: Array = ids.map(func(id: String) -> Dictionary: return loot.make_item(id, {"trial_weapon": {"attack_bonus": 5, "damage_bonus": 9},
			"trial_armor": {"defense_bonus": 6, "max_hit_points": 14}}.get(id, {})))
		cell.tooltip_text = loot.describe(items[0])
		ItemCell.compare_pair(cell, loot, items, club.party)
		var tip: String = ItemCell.format_tooltip(cell)
		var second: int = tip.find(loot.name_of(items[1]))
		var expected: Dictionary[String, String] = {"healing_potion": "HP 회복", "oil_bottle": "에 기름", "trial_weapon": "▲5", "trial_armor": "▲6"}
		_check(second > 0 and expected[ids[0]] in tip.left(second) and expected[ids[1]] in tip.substr(second)
			and expected[ids[1]] not in tip.left(second), "두 개짜리 상품의 설명: " + tip)
		cell.free()
	_click(Vector2i(3, 3))
	_check(club.stakes == {Vector2i(3, 3): 1} and club.shells == 1, "왼쪽 클릭으로 모서리에 올림")
	_check(not screen.roll_button.disabled and (screen.find_child("Shells", true, false) as Label).text == "1", "굴리기가 켜지고 손의 조개가 줄어듦")
	_click(Vector2i(3, 3), MOUSE_BUTTON_RIGHT)
	_check(club.stakes.is_empty() and club.shells == 2, "오른쪽 클릭으로 되돌림")
	# 나올 수 없는 숫자에 걸기 전에 그 까닭을 읽는다. 규칙은 막지 않는다.
	var told: Array[bool] = [false, false]
	var archer_hit_points: int = party[1].hit_points
	party[1].hit_points = 0
	for face: int in range(1, ShellClubRules.PAYOUTS.size() + 1):
		var spot: Vector2i = ShellClubRules.cell_of(face)
		for child: Node in screen.detail.get_children():
			child.free()
		screen.call("_fill_spot", spot)
		var warned: bool = screen.detail.find_child("Blocker", true, false) != null
		told[int(warned)] = true
		_check(warned == (club.hit_chance(spot) <= 0.0), "숫자 %d: 나올 수 없을 때만 까닭을 보임" % face)
		_check("주사위 %d" % face in _detail_texts() and "×%d" % ShellClubRules.PAYOUTS[face - 1] in _detail_texts(), "숫자 %d: 나올 수 없어도 배당은 읽을 수 있음" % face)
		screen.board.update()
		_check(screen.board._payouts[face - 1].visible != warned, "숫자 %d: 판의 배당은 나올 수 있는 칸에만" % face)
	# 나오는 숫자여도 모서리 배당이 0이면 나오지 않는 숫자라고 하지 않는다. d4만 남은 때다.
	for child: Node in screen.detail.get_children():
		child.free()
	MonsterBaseline.use_starting_dice()
	screen.call("_fill_spot", Vector2i(1, 1))
	_check(club.hit_chance(Vector2i(1, 1)) == 0.0 and "0%" in _detail_texts() and screen.detail.find_child("Blocker", true, false) == null,
		"1·2·5·6 모서리는 1과 2가 나와도 배당이 0: %s" % [_detail_texts()])
	MonsterBaseline.use_grown_dice()
	party[1].hit_points = archer_hit_points
	_check(told == ([true, true] as Array[bool]), "나올 수 있는 숫자와 없는 숫자를 모두 봄")
	screen.refresh()
	_click(ShellClubRules.JACKPOT)
	_check(club.stakes.is_empty(), "조개가 4개보다 적으면 절대성공 칸에 못 올림")
	screen.board.stop_pointing()
	screen.board._cursor = Vector2i.ZERO
	for action: StringName in [&"ui_right", &"ui_down", &"ui_accept"]:
		_press(action)
	_check(club.stakes == {Vector2i(1, 1): 1} and screen.board.is_pointing(), "방향키는 반 칸씩 옮기고 확인으로 올림")
	_press(&"ui_text_backspace")
	_check(club.stakes.is_empty(), "백스페이스로 되돌림")
	screen.board._cursor = ShellClubRules.cell_of(4)
	for step: int in range(ShellClubRules.JACKPOT.y - 1):
		_press(&"ui_down")
	_check(screen.board.pointed() == ShellClubRules.JACKPOT, "20에서 아래로 가면 걸 수 없는 선을 건너뛰어 절대성공 칸으로")
	_press(&"ui_left")
	_check(screen.board.pointed() == ShellClubRules.cell_of(23), "왼쪽으로도 선을 건너뛰어 23으로")
	_press(&"ui_right")
	_push(KEY_DOWN)
	_check(root.gui_get_focus_owner() == screen.leave_button, "맨 아래에서 아래로 가면 판을 떠남")
	screen.board.grab_focus()
	_push(KEY_RIGHT)
	_check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != screen.board, "오른쪽 끝에서 오른쪽으로 가면 판을 떠남")
	screen.board.grab_focus()
	await process_frame


func _test_actions() -> void:
	screen.choose(ShellClubScreen.BUY)
	_check(not screen.board.is_pointing() and club.shells == 2, "고르기만 해서는 사지 않음")
	_check(_button("Buy").get_meta(&"press_cue", &"") == &"coins", "골드로 사는 버튼은 동전 소리를 냄")
	_button("Buy").pressed.emit()
	_check(club.shells == 3 and loot.gold == 50, "버튼을 눌러야 50G에 삼")
	screen.choose(ShellClubScreen.PRIZE % ShellClubRules.Prize.POTION)
	_check(not _button("Exchange").has_meta(&"press_cue"), "조개로 바꾸는 버튼은 보통 클릭 소리")
	_button("Exchange").pressed.emit()
	_check(club.shells == 2 and loot.bag.size() == 1 and _button("Exchange").disabled, "상품은 한 번만 바꿈")
	screen.choose(ShellClubScreen.DIE % 0)
	var shown: Array = screen.detail.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(screen.detail.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is UiType.Glyph).size() == 1
		and shown == ["전사의 솜씨 주사위", "2", "3", "4", "5", "6"] and screen.detail.find_children("*", "Button", true, false).is_empty(),
		"주사위를 고르면 면만 보이고 누를 것은 없음: %s" % [shown])
	await process_frame


## 포커스가 판에서 설명 칸의 버튼으로 옮겨 갈 때 그 버튼이 사라지지 않아야 첫 클릭이 먹는다.
func _test_first_click() -> void:
	club.shells = 9
	screen.refresh()
	_click(ShellClubRules.cell_of(2))
	for count: int in range(4):
		_click(ShellClubRules.cell_of(2))
	screen.choose(ShellClubScreen.PRIZE % ShellClubRules.Prize.WEAPON)
	_button("TakeBackAll").pressed.emit()
	screen.board.grab_focus()
	await process_frame
	var exchange: Button = _button("Exchange")
	exchange.grab_focus()
	_check(is_instance_valid(exchange) and exchange.is_inside_tree() and exchange.has_focus() and not exchange.disabled, "버튼이 포커스를 받아도 그대로")
	_press(&"ui_right")
	screen.leave_button.grab_focus()
	await process_frame
	_check(not screen.board.is_pointing() and root.gui_get_focus_owner() == screen.leave_button and _button("Exchange") != null,
		"방향키로 가리키다 떠나면 고른 상품의 설명으로 돌아옴")
	club.take_back_all()
	club.shells = 2
	screen.selected = ""
	screen.refresh()


func _test_roll() -> void:
	var saved: Array[Dictionary] = []
	var keep: Callable = func() -> void: saved.append(club.save_state())
	_click(ShellClubRules.cell_of(2))
	screen.board.stop_pointing()
	club.committed.connect(keep)
	screen.roll()
	_check(screen.locked and saved.size() == 1 and saved[0].rounds_left == 4 and saved[0].stakes.is_empty(), "연출 전에 결과를 저장")
	_click(Vector2i(2, 2))
	screen.choose(ShellClubScreen.BUY)
	_check(club.stakes.is_empty() and screen.selected.is_empty(), "굴리는 동안 입력을 받지 않음")
	_check((screen.find_child("Shells", true, false) as Label).text == "1" and screen.board._landed().is_empty(), "주사위가 멈추기 전에는 결과를 감춤")
	var left: Array[bool] = [false]
	screen.left.connect(func() -> void: left[0] = true)
	screen.leave_button.pressed.emit()
	_check(not left[0], "굴리는 동안 나가지 않음")
	await _finish_roll()
	_check(screen.board.result != null and screen.roll_button.disabled, "판에 결과가 남음")
	_check(screen._dice[0].value == screen._result.throws[0].rolled and screen._dice[1].value == screen._result.throws[1].rolled, "주사위가 확정한 눈에서 멈춤")
	club.committed.disconnect(keep)
	screen.leave_button.pressed.emit()
	_check(left[0], "멈춘 뒤에는 나감")
	club.shells = 12
	screen.refresh()
	_check(_button("Step").visible, "조개가 많으면 한 번에 올리는 수를 고름")
	_button("Step").pressed.emit()
	_click(ShellClubRules.cell_of(2))
	_check(club.stakes[ShellClubRules.cell_of(2)] == 5 and screen.board.result == null, "다섯 개씩 올리면 지난 결과가 지워짐")
	_button("Step").pressed.emit()
	_click(ShellClubRules.JACKPOT)
	_check(club.stakes[ShellClubRules.JACKPOT] == 7 and club.shells == 0, "남은 조개를 모두 올림")
	_button("TakeBackAll").pressed.emit()
	_check(club.stakes.is_empty() and club.shells == 12, "모두 거둠")


## 주사위가 멈추고, 딴 조개가 있으면 받을 때까지 기다린다.
func _finish_roll() -> void:
	while screen.locked and screen._due == 0:
		await process_frame
	if screen._due > 0:
		_button("Collect").pressed.emit()
	while screen.locked:
		await process_frame


## 전사와 궁수가 바라는 눈을 내도록 난수 씨앗을 고른다.
func _seed_faces(faces: Array[int]) -> void:
	var dice: CombatDice = club.dice
	for candidate: int in range(20000):
		dice.seed = candidate
		var state: int = dice.state
		var rolled: Array = party.map(func(unit: CombatUnit) -> int:
			var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
			return CombatChecks.face_value(sides, dice.roll(sides), unit.get_absolute_faces(CombatUnit.Ability.FINESSE)))
		dice.state = state
		if rolled == faces:
			return
	_check(false, "눈 %s이 나오는 씨앗이 없음" % [faces])


## 눈이 높아도 걸지 않은 칸이면 실패로 보이고 들린다(#1167). 받을 것이 없으면 받기 단계도 없다.
func _test_lost_bet() -> void:
	club.shells = 5
	club.stakes.clear()
	screen._step = 0
	screen._result = null
	screen.refresh()
	_click(ShellClubRules.cell_of(4))
	screen.board.stop_pointing()
	_seed_faces([5, 14])
	club.rounds_left = 2
	screen.refresh()
	_check(screen.detail.find_children("*", "TextureRect", true, false).any(func(art: TextureRect) -> bool: return art.texture == DiceArt.resting((screen._dice[1] as HubDie).sides, "failure")),
		"고른 것이 없으면 맞힐 때와 빗나갈 때를 주사위 그림으로 보임")
	_listen()
	screen.roll()
	_check(screen.detail.get_child_count() == 0, "구르기 시작하면 안내를 치움")
	screen.board._point_at(Vector2i(2, 2))
	screen.board._point_at(ShellBoard.NOWHERE)
	_check("적중" not in _detail_texts() and "빗나감" not in _detail_texts(), "주사위가 구르는 동안에는 결과도 안내도 없음: %s" % [_detail_texts()])
	await _finish_roll()
	_check(screen._result.throws.map(func(thrown: ShellClubRules.Throw) -> int: return thrown.value) == [5, 14] and club.shells == 4, "걸지 않은 눈만 나와 조개를 잃음: %s, %d" % [screen._result.throws.map(func(thrown: ShellClubRules.Throw) -> int: return thrown.value), club.shells])
	for index: int in range(party.size()):
		_check(_die_reads(index, "failure") and _heard == [CombatDiceRollView.FAILURE_SOUND, CombatDiceRollView.FAILURE_SOUND], "빗나간 주사위는 그림도 소리도 실패: %d번째" % index)
	_check(screen.board._landed().values() == [false, false], "빗나간 눈의 칸은 맞힌 칸으로 표시하지 않음: %s" % [screen.board._landed()])
	_check(_button("Collect") == null and not screen.leave_button.disabled, "받을 조개가 없으면 받기 단계가 없음")
	_check(_detail_texts().has("빗나감") and not _detail_texts().has("적중"), "결과에 빗나감만 뜸: %s" % [_detail_texts()])


## 절대실패 그림이면 소리도 절대실패다. 건 조개를 못 맞힌 것은 보통 실패음이다.
func _test_die_sounds() -> void:
	var die: HubDie = HubDie.new(20)
	_check(die._result_sound(1, HubDie.Outcome.PLAIN) == CombatDiceRollView.ABSOLUTE_FAILURE_SOUND
		and die._result_sound(9, HubDie.Outcome.MISS) == CombatDiceRollView.FAILURE_SOUND, "거점 주사위의 절대실패음과 실패음")
	die.free()


## 땄으면 `받기`를 눌러야 지갑의 수가 오른다. 그동안 다른 입력과 나가기는 막히지만, 저장에는 이미 들어 있다.
func _test_collect() -> void:
	club.rounds_left = ShellClubRules.ROUNDS
	club.shells = 5
	screen._result = null
	screen.refresh()
	_click(ShellClubRules.cell_of(4))
	screen.board.stop_pointing()
	_seed_faces([4, 14])
	_listen()
	var cues: Array[StringName] = []
	var hear_cue: Callable = func(cue: StringName) -> void: cues.append(cue)
	root.get_node("UiSounds").played.connect(hear_cue)
	screen.roll()
	while screen._due == 0:
		await process_frame
	_check(cues == [&"jackpot"], "조개를 따면 조개가 쏟아지는 소리를 한 번 냄: %s" % [cues])
	root.get_node("UiSounds").played.disconnect(hear_cue)
	# 받기 버튼에 포커스가 가는 순간 마우스가 상품 위에 있어도, 떠나면 버튼이 돌아온다.
	screen.point_at(ShellClubScreen.PRIZE % 0)
	_check(_button("Collect") == null and _button(ShellClubScreen.PRIZE % 0) != null, "상품을 가리키는 동안에는 그 상품을 보임")
	await create_timer(ShellClubScreen.RESULT_HOLD * 2.0).timeout
	screen.point_at("")
	_check(_button("Collect") != null and not _button("Collect").disabled, "떠나면 받기 버튼이 돌아옴")
	_check(_button("Collect").has_focus(), "돌아온 받기 버튼에 포커스가 있음: %s" % [root.gui_get_focus_owner()])
	screen.point_at(ShellClubScreen.PRIZE % 0)
	screen.point_at("")
	_check(_button("Collect").has_focus(), "포커스가 있던 버튼도 상품을 보고 오면 포커스를 되찾음: %s" % [root.gui_get_focus_owner()])
	screen.point_at(ShellClubScreen.PRIZE % 0)
	screen.menu_button.grab_focus()
	screen.point_at("")
	_check(screen.menu_button.has_focus(), "다른 버튼에 둔 포커스는 빼앗지 않음")
	_button("Collect").grab_focus()
	_check(club.shells == 6 and club.save_state().shells == 6 and screen._due == 2, "딴 조개는 받기 전에 이미 규칙과 저장에 있음")
	_check((screen.find_child("Shells", true, false) as Label).text == "4", "지갑에는 받기 전의 수가 보임")
	_check(_die_reads(0, "success") and _die_reads(1, "failure") and _heard == [CombatDiceRollView.SUCCESS_SOUND, CombatDiceRollView.FAILURE_SOUND],
		"맞힌 주사위만 그림도 소리도 성공")
	_check(not _prize_is_gold(ShellClubRules.Prize.WEAPON), "받기 전에는 받을 조개로 살 상품을 켜지 않음")
	_check(_detail_texts().has("적중") and _button("Collect") != null, "결과에 적중과 받기 버튼이 뜸: %s" % [_detail_texts()])
	_click(ShellClubRules.cell_of(2))
	screen.choose(ShellClubScreen.BUY)
	screen.board._point_at(Vector2i(2, 2))
	_check(club.stakes.is_empty() and screen.selected.is_empty() and _button("Collect") != null and screen.leave_button.disabled
		and screen.leave_button.tooltip_text == "조개를 먼저 받으세요", "받기 전에는 걸기·고르기·나가기가 막히고 받기 버튼이 남음")
	_button("Collect").pressed.emit()
	screen.collect()
	while screen.locked:
		await process_frame
	_check((screen.find_child("Shells", true, false) as Label).text == "6" and club.shells == 6 and _button("Collect") == null
		and not screen.leave_button.disabled and screen.leave_button.tooltip_text.is_empty(), "두 번 눌러도 한 번만 받고, 받은 뒤 다시 누를 수 있음")
	screen.point_at(ShellClubScreen.PRIZE % 0)
	_check(_detail_texts().has(loot.name_of(club.prizes[0][0])), "받은 뒤 아까 본 상품을 다시 가리켜도 그 상품을 보임: %s" % [_detail_texts()])
	screen.point_at("")
	_check(not _detail_texts().has("회복 물약"), "떠나면 안내로 돌아감: %s" % [_detail_texts()])
	_check(screen._result == null and screen.board._landed().is_empty() and screen.roll_button.disabled, "받은 조개는 판에 남아 보이지 않음")
	_check(screen.leave_note.visible and (screen.leave_note.get_child(1) as Label).text == "떠나면 조개 모두 소멸", "나가면 조개가 사라지는 것을 버튼 옆에 보임")
	club.shells = 0
	screen.refresh()
	_check(not screen.leave_note.visible, "조개가 없으면 사라질 것도 알리지 않음")
	club.shells = 6
	screen.refresh()
	club.rounds_left = ShellClubRules.ROUNDS


## 주사위 그림이 state 그림인지.
func _die_reads(index: int, state: String) -> bool:
	var die: HubDie = screen._dice[index]
	return die.get("_texture") == DiceArt.resting(die.sides, state)


## 장비 두 개짜리 상품과 절대성공 칸은 필요한 주사위와 지금 주사위를 함께 보인다. 마지막 파티는 궁수와 마법사다.
func _test_wear_dice() -> void:
	TranslationServer.set_locale("ko")
	var archer: CombatUnit = party[0]
	var armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 6, "max_hit_points": 9})
	club.prizes[ShellClubRules.Prize.WEAPON_AND_ARMOR] = [loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1}), armor]
	screen.refresh()
	_button(ShellClubScreen.PRIZE % ShellClubRules.Prize.WEAPON_AND_ARMOR).pressed.emit()
	await process_frame
	var texts: Array = _detail_texts()
	_check(texts.count("필요") == 2 and "d4" in texts and "d20" in texts, "두 장비마다 필요한 주사위를 보임: %s" % [texts])
	for unit: CombatUnit in party:
		_check("d%d" % unit.get_ability_sides(CombatUnit.Ability.HEALTH) in texts, "%s의 지금 건강 주사위를 보임: %s" % [unit.get_short_name(), texts])
	# 하나짜리 상품도 필요한 주사위와 지금 주사위를 함께 보인다. 지하수의 인도자는 영어 이름이 길어 이름을 윗줄로 올린다.
	for locale: String in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		for id: String in ["shortbow", "trial_armor", "wanderer_armor", "groundwater_guide"]:
			var single: Dictionary = HubItems.best(loot, id)
			var wearers: Array[CombatUnit] = ItemComparison.wearers(loot, single, party)
			club.prizes[ShellClubRules.Prize.UNIQUE] = [single]
			screen.choose("")
			screen.choose(ShellClubScreen.PRIZE % ShellClubRules.Prize.UNIQUE)
			await process_frame
			texts = _detail_texts()
			_check(not wearers.is_empty() and texts.count(tr("필요")) == 1, "%s: %s의 착용 조건을 한 줄로 보임: %s" % [locale, id, texts])
			var dice: Array = ["d20"]
			for unit: CombatUnit in wearers:
				dice.append("d%d" % loot.wear_check(unit, single).current_sides)
			# 필요한 주사위와 지금 주사위가 같은 면이어도 하나가 빠진 것을 알게 개수를 센다.
			for die: String in dice:
				_check(texts.count(die) == dice.count(die), "%s: %s의 주사위 %s: %s" % [locale, id, dice, texts])
	TranslationServer.set_locale("ko")
	# 유유자적은 민첩을 본다. 시작 주사위의 궁수는 d8이라 +4(d10)가 모자라고 +3은 맞는다.
	MonsterBaseline.use_starting_dice()
	for step: int in [3, 4]:
		club.jackpot = loot.make_item("wanderer_armor", {"defense_bonus": step, "max_hit_points": 6})
		club.jackpot_taken = false
		screen.refresh()
		screen.board._point_at(ShellBoard.NOWHERE)
		screen.board._point_at(ShellClubRules.JACKPOT)
		await process_frame
		texts = _detail_texts()
		var check: CombatLoot.WearCheck = loot.wear_check(archer, club.jackpot)
		_check(check.lacks_die() == (step == 4) and "d%d" % check.needed_sides in texts and "(지금 d8)" in texts,
			"절대성공 칸의 유유자적 +%d: %s" % [step, texts])
		var alerts: Array = screen.detail.find_children("*", "", true, false).filter(func(node: Node) -> bool:
			return node is UiType.Glyph and (node as UiType.Glyph).rows == UiType.GLYPHS["alert"])
		_check(alerts.size() == (1 if step == 4 else 0), "모자랄 때만 !를 붙임(+%d): %d개" % [step, alerts.size()])


func _prize_is_gold(prize: ShellClubRules.Prize) -> bool:
	return (_button(ShellClubScreen.PRIZE % prize).get_theme_stylebox("normal") as StyleBoxTexture).texture == (UiFrames.box("slot_gold") as StyleBoxTexture).texture


## 이제부터 화면에서 나는 성공·실패 소리를 차례로 적는다.
func _listen() -> void:
	_heard.clear()
	if not node_added.is_connected(_hear):
		node_added.connect(_hear)


func _hear(node: Node) -> void:
	var player: AudioStreamPlayer = node as AudioStreamPlayer
	if player != null and player.stream in [CombatDiceRollView.SUCCESS_SOUND, CombatDiceRollView.FAILURE_SOUND,
			CombatDiceRollView.ABSOLUTE_FAILURE_SOUND]:
		_heard.append(player.stream)


func _detail_texts() -> Array:
	return screen.detail.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


## 절대성공 면이 있는 아군이 없으면 얻을 방법이 없는 절대성공 칸을 보이지 않고 그 자리를 비운다.
func _test_without_jackpot() -> void:
	var kept: Dictionary = party[1].absolute_faces.duplicate()
	party[1].absolute_faces.clear()
	await _show()
	var board: ShellBoard = screen.board
	_check(not board.has_jackpot and not board._prize_art.visible and not board._prize_label.visible, "절대성공 칸을 감춤")
	var hole: Rect2 = board._cell_rect(ShellClubRules.JACKPOT)
	for point: Vector2 in [hole.position + Vector2.ONE, hole.get_center(), hole.end - Vector2.ONE]:
		_check(board.spot_at(point) == ShellBoard.NOWHERE, "빈자리 %s는 가리킬 것이 없음" % point)
	for move: Array in [[23, &"ui_right"], [20, &"ui_down"]]:
		board._cursor = ShellClubRules.cell_of(move[0])
		_press(move[1])
		_check(board._cursor == ShellClubRules.cell_of(move[0]), "%d에서 없는 칸으로 가지 않음" % move[0])
	party[1].absolute_faces.assign(kept)
	await _show()
	_check(screen.board.has_jackpot, "절대성공 면이 생기면 칸이 돌아옴")


## 한 명만 서 있으면 그 주사위만 굴리고, 나올 수 없는 눈과 절대성공 칸은 흐리다.
func _test_one_standing() -> void:
	party[1].hit_points = 0
	await _show()
	for face: int in range(1, ShellClubRules.PAYOUTS.size() + 1):
		_check(screen.board._numbers[face - 1].get_theme_color("font_color") == (UiType.VALUE_COLOR if face >= 2 and face <= 6 else UiType.DIM_COLOR),
			"d6으로는 2~6만 밝음: %d" % face)
	_check(screen.board._cursor == ShellClubRules.cell_of(2), "키보드는 나올 수 있는 가장 낮은 눈에서 시작")
	_check(club.jackpot_blocker() == "절대성공 면이 있는 주사위 없음", "전사 혼자는 절대성공이 없음")
	_click(ShellClubRules.cell_of(2))
	screen.roll()
	await _finish_roll()
	_check(screen._result.throws.size() == 1 and screen._dice[1].value == 0, "쓰러진 아군의 주사위는 그대로")
	party[1].hit_points = 10


## 유니크마다 설명이 가장 길 때도 설명 칸이 자라 아래 버튼을 밀지 않는다.
func _test_fit(locale: String) -> void:
	await _show()
	var bottom: float = screen.leave_button.get_global_rect().end.y
	_check(bottom <= root.get_visible_rect().size.y, "%s: 버튼이 화면 안" % locale)
	# 판의 제목과 버튼 둘이 판보다 넓으면 설명 칸이 그만큼 좁아진다.
	var heading: Control = screen._step_button.get_parent() as Control
	for step: int in range(ShellClubScreen.STEPS.size()):
		screen._step = step
		screen.refresh()
		_check((screen._step_button.visible or step == 0) and heading.get_combined_minimum_size().x <= ShellBoard.SIZE.x, "%s: 판의 제목 줄 %s (%s)" % [
			locale, heading.get_combined_minimum_size().x, screen._step_button.text])
	screen._step = 0
	var cases: Array[Callable] = []
	for prize: int in range(ShellClubRules.PRICES.size()):
		cases.append(screen.choose.bind(ShellClubScreen.PRIZE % prize))
	for ally: int in range(party.size()):
		cases.append(screen.choose.bind(ShellClubScreen.DIE % ally))
	cases.append(screen.choose.bind(ShellClubScreen.BUY))
	# 상품은 파티가 쓸 수 있는 유니크만 내놓는다. 세 파티를 거치며 모든 유니크를 본다.
	for id: String in loot.unique_candidates(party):
		cases.append(func() -> void:
			club.prizes[ShellClubRules.Prize.UNIQUE] = [HubItems.best(loot, id)]
			screen.choose(ShellClubScreen.PRIZE % ShellClubRules.Prize.UNIQUE))
	# 폭이 가장 모자란 상품: 두 장비의 수치가 가장 크고, 두 아군의 지금 주사위도 두 자릿수다.
	cases.append(func() -> void:
		for unit: CombatUnit in party:
			while unit.get_ability_sides(CombatUnit.Ability.HEALTH) < 12:
				unit.growth.earn(1)
				unit.upgrade_die(CombatUnit.Ability.HEALTH)
		club.prizes[ShellClubRules.Prize.WEAPON_AND_ARMOR] = [HubItems.best(loot, "shortbow"), HubItems.best(loot, "trial_armor")]
		screen.choose(ShellClubScreen.PRIZE % ShellClubRules.Prize.WEAPON_AND_ARMOR))
	for index: int in range(cases.size()):
		cases[index].call()
		await process_frame
		await process_frame
		_check(screen.detail.size.y <= (screen.detail.get_parent() as Control).size.y, "%s: 설명 칸 높이 %s (%d번째, %s)" % [
			locale, screen.detail.size.y, index, screen.selected])
		_check(is_equal_approx(screen.leave_button.get_global_rect().end.y, bottom), "%s: 정비로 이동 버튼의 자리가 그대로 (%d번째)" % [locale, index])
		_check(screen.body.get_global_rect().end.x <= root.get_visible_rect().size.x, "%s: 오른쪽 여백 안 (%d번째, %s)" % [locale, index, screen.selected])


## 절대성공 칸의 설명은 가리키는 동안만 떠서 스크롤할 수 없다. 어느 유니크든, 오른쪽에 걸기 안내가 뜨든 올릴 수 없는 이유가 뜨든 끝까지 보인다.
func _test_jackpot_fit(locale: String) -> void:
	var shells: int = club.shells
	club.shells = 12
	var seen: Array[String] = []
	for state: String in ["", "가방 가득", "절대성공 없음"]:
		var downed: Dictionary[CombatUnit, int] = {}
		if state == "절대성공 없음":
			for unit: CombatUnit in party:
				if unit.get_absolute_faces(CombatUnit.Ability.FINESSE) > 0:
					downed[unit] = unit.hit_points
					unit.hit_points = 0
		while state == "가방 가득" and loot.bag.size() < loot.bag_limit():
			loot.bag.append(loot.make_item("oil_bottle"))
		var reason: String = club.stake_blocker(ShellClubRules.JACKPOT)
		# 절대성공 면이 없는 파티는 무엇을 바꿔도 이유가 같다.
		if reason not in seen:
			seen.append(reason)
			for id: String in loot.item_ids().filter(loot.is_unique):
				# 올린 조개가 없으면 `베팅 최소 4개`가, 있으면 `취소`가 뜬다.
				for staked: int in [0, ShellClubRules.JACKPOT_STAKE]:
					await _check_jackpot_fit(id, staked, "%s, %s와 %s, 이유 '%s', 올린 조개 %d개, %s" % [
						locale, party[0].get_short_name(), party[1].get_short_name(), reason, staked, id])
		loot.bag.clear()
		for unit: CombatUnit in downed:
			unit.hit_points = downed[unit]
	club.shells = shells
	_check(seen.size() == (3 if party.any(func(unit: CombatUnit) -> bool: return unit.kind == CombatUnit.Kind.ARCHER) else 1),
		"%s: 절대성공 칸의 이유를 모두 봄: %s" % [locale, seen])


## 절대성공 칸으로 유니크를 받으면 이름이 가장 길어도 받기 버튼이 화면 안에 온전히 보인다.
func _test_jackpot_result_fit(locale: String) -> void:
	# 빈 아이템은 조개만 딴 결과다.
	var items: Array[Dictionary] = [{}]
	for id: String in loot.item_ids().filter(loot.is_unique):
		items.append(HubItems.best(loot, id))
	for item: Dictionary in items:
		var result: ShellClubRules.RoundResult = ShellClubRules.RoundResult.new()
		for unit: CombatUnit in party:
			var thrown: ShellClubRules.Throw = ShellClubRules.Throw.new()
			thrown.unit = unit
			thrown.value = ShellClubRules.faces_at(Vector2i.ZERO)[0]
			thrown.face = CombatChecks.Face.NORMAL
			result.throws.append(thrown)
		result.stakes = {Vector2i.ZERO: 3}
		if not item.is_empty():
			result.throws[-1].face = CombatChecks.Face.ABSOLUTE_SUCCESS
			result.stakes[ShellClubRules.JACKPOT] = 12
			result.unique = item
		result.returned = result.returned_after(result.throws.size())
		screen._result = result
		screen._due = result.total_returned()
		screen.refresh()
		await process_frame
		await process_frame
		var button: Control = screen.find_child("Collect", true, false) as Control
		_check(button != null and button.get_global_rect().end.x <= root.get_visible_rect().size.x,
			"%s: %s를 받은 결과의 받기 버튼이 화면 안에 있음 %s" % [locale, item.get("id", "조개만"), button.get_global_rect() if button != null else Rect2()])
		_check(screen.detail.size.y <= (screen.detail.get_parent() as Control).size.y, "%s: %s를 받은 결과가 스크롤 없이 보임" % [locale, item.get("id", "조개만")])
	screen._result = null
	screen._due = 0
	screen.refresh()


func _check_jackpot_fit(id: String, staked: int, when: String) -> void:
	club.jackpot = HubItems.best(loot, id)
	club.jackpot_taken = false
	club.stakes.clear()
	if staked > 0:
		club.stakes[ShellClubRules.JACKPOT] = staked
	screen.refresh()
	screen.board._point_at(ShellBoard.NOWHERE)
	screen.board._point_at(ShellClubRules.JACKPOT)
	await process_frame
	await process_frame
	var room: float = (screen.detail.get_parent() as Control).size.y
	_check(screen.detail.size.y <= room, "%s: 절대성공 칸의 설명이 스크롤 없이 보임: %s/%s" % [when, screen.detail.size.y, room])
	_check(Rect2(Vector2.ZERO, screen.size).encloses(screen.leave_button.get_global_rect()), "%s: 나가기가 화면 안" % when)
	club.stakes.clear()
