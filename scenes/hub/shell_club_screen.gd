class_name ShellClubScreen
extends HubScreen
## 조개 수집 동아리 화면(#1167). 왼쪽 판에 조개를 걸고(1), 주사위를 굴리고(2), 모은 조개를 상품으로 바꾼다(3).
## 오른쪽 아래의 설명 칸은 판을 가리키는 동안 그 자리의 확률과 배당을, 그 밖에는 고른 칸이나 방금 굴린 결과를 보인다.
## 조개를 땄으면 `조개 받기`를 누를 때까지 다른 입력을 받지 않는다. 저장에는 굴린 순간 이미 들어가 있다.

const BUY: String = "BuyShell"
const PRIZE: String = "Prize%d"
const DIE: String = "Die%d"
## 안내의 두 결과에서 조개 수의 세로줄을 맞추는 폭.
const OUTCOME_WIDTH: float = 66.0
## 한 번 누를 때 올리는 조개. 0은 가진 조개 모두다. 조개가 적으면 고를 까닭이 없어 버튼을 숨긴다.
const STEPS: Array[int] = [1, 5, 0]
const STEP_BUTTON_FROM: int = 10
## 아이템 두 개가 든 상품 칸의 폭.
const PAIR_WIDTH: float = 58.0
## 판 옆의 설명 칸은 다른 시설보다 좁은 만큼 높다.
const CLUB_DETAIL_HEIGHT: float = 114.0
## 주사위의 면을 한 줄에 늘어놓는 수. 더 많으면 두 줄로 나눈다.
const FACE_COLUMNS: int = 12
## 주사위가 모두 멈춘 뒤 다시 누를 수 있을 때까지의 시간.
const RESULT_HOLD: float = 0.35
## 딴 조개가 판에서 지갑으로 날아가는 시간과 사이, 한 번에 날리는 가장 많은 수.
const FLIGHT_TIME: float = 0.4
const FLIGHT_GAP: float = 0.05
const FLIGHT_LIMIT: int = 10

var club: ShellClubRules:
	get: return rules as ShellClubRules
var board: ShellBoard
var roll_button: Button
var leave_note: HBoxContainer
## 설명 칸 맨 아래의 줄. 펼치는 키, 할 수 없는 까닭, 동작 버튼의 순서다.
var foot: HBoxContainer
var _result: ShellClubRules.RoundResult
var _step: int = 0
var _dice: Dictionary[int, HubDie] = {}
## 땄지만 아직 받지 않아 지갑에 더해 보이지 않는 조개. 규칙에는 이미 들어 있다.
var _due: int = 0
var _collecting: bool = false
## 받기 버튼에 포커스를 줘도 되는 때. 딴 조개를 보일 틈이 지난 뒤부터 받을 때까지다.
var _can_collect: bool = false
var _step_button: Button
var _clear_button: Button


func _title() -> String:
	return tr("조개 수집 동아리")


func _ready() -> void:
	board = ShellBoard.new(club)
	board.spot_used.connect(_use_spot)
	board.spot_pointed.connect(func() -> void:
		# 받을 조개가 있으면 받기 버튼이 있는 결과를 그대로 둔다.
		if is_node_ready() and _due == 0:
			refresh_detail())
	super()
	# 이 화면에서 가장 중요한 버튼은 `굴리기`다.
	leave_button.theme_type_variation = &""
	# 버튼을 옮기지 않고 그 왼쪽에 붙인다. 트리에서 뺐다 넣으면 버튼 소리가 두 번 이어진다.
	leave_note = UiType.row([UiType.icon(CombatUnit.stat_icon("shell"), 12), _dim("")], 3)
	leave_note.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	leave_note.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leave_note.offset_left = -8.0
	leave_note.offset_right = -8.0
	leave_button.add_child(leave_note)
	_show_leave_note()


func refresh() -> void:
	super()
	_show_leave_note()


## 상품은 가리키는 동안만 보인다. 떠난 뒤에도 남기면 받기 버튼이 돌아오지 않아 화면에서 나가지 못한다.
func shown_cell() -> String:
	return pointed if not pointed.is_empty() else selected


## 상품에서 떠나 받기 버튼이 돌아오면 포커스도 돌려주어 Enter로 받게 한다.
func point_at(cell_name: String) -> void:
	super(cell_name)
	if not _can_collect or not cell_name.is_empty() or not is_inside_tree():
		return
	# 멈춤 메뉴처럼 다른 곳에 있는 포커스는 빼앗지 않는다. 판과 나가기 버튼은 받기 전이라 눌러도 아무 일이 없다.
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or focused == board or focused == leave_button:
		_focus_collect()


func _focus_collect() -> void:
	var button: Button = foot.find_child("Collect", true, false) as Button
	if button != null:
		button.grab_focus()


func choose(cell_name: String) -> void:
	if not locked:
		board.stop_pointing()
	super(cell_name)


## 조개는 나갈 때 사라진다. 남은 조개가 있을 때만 알린다.
func _show_leave_note() -> void:
	if leave_note == null:
		return
	var left_over: int = club.shells + club.staked()
	leave_button.disabled = _due > 0
	leave_button.tooltip_text = tr("조개를 먼저 받으세요") if leave_button.disabled else ""
	leave_note.visible = left_over > 0 and _due == 0
	(leave_note.get_child(1) as Label).text = tr("떠나면 조개 모두 소멸")


func _first_focus() -> Control:
	return board


## 판이 세로로 길어 왼쪽을 화면 끝까지 쓴다. 나머지는 그 오른쪽에 차례로 놓는다.
## 판은 body처럼 다시 만들지 않는다. 다시 만들면 마우스가 가리킨 자리를 잃는다.
func _place(layout: VBoxContainer, parts: Array[Control]) -> void:
	var right: VBoxContainer = UiType.column(parts, 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var area: HBoxContainer = UiType.row([_board_panel(), right], 4)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(area)
	(detail_panel.get_parent() as Control).custom_minimum_size.y = CLUB_DETAIL_HEIGHT
	# 동작 버튼은 스크롤 밖에 두어 F로 설명을 펼쳐도 그대로 보인다.
	var scroll: Control = detail.get_parent() as Control
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.remove_child(scroll)
	foot = UiType.row([], 6)
	foot.alignment = BoxContainer.ALIGNMENT_END
	detail_panel.add_child(UiType.column([scroll, foot], 0))


func _board_panel() -> PanelContainer:
	var step: HBoxContainer = make_step(1, tr("나올 숫자 베팅"))
	step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_button = make_button("", "Step")
	_step_button.pressed.connect(func() -> void:
		if not locked:
			_step = (_step + 1) % STEPS.size()
			refresh())
	_clear_button = make_button(tr("베팅 취소"), "TakeBackAll")
	_clear_button.pressed.connect(func() -> void:
		if not locked:
			club.take_back_all()
			refresh())
	var panel: PanelContainer = make_panel()
	panel.add_child(UiType.column([UiType.row([step, _step_button, _clear_button], 4), board], 4))
	return panel


func _refresh_board() -> void:
	_step_button.text = tr("전부") if STEPS[_step] == 0 else tr("%d개씩") % STEPS[_step]
	_step_button.visible = club.shells + club.staked() >= STEP_BUTTON_FROM or _step > 0
	_clear_button.disabled = club.stakes.is_empty()
	board.show_result(_result, 0 if _result == null else _result.throws.size())


func _fill_body() -> void:
	_refresh_board()
	_dice.clear()
	var right: VBoxContainer = UiType.column([], 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var table: PanelContainer = make_panel()
	table.add_child(UiType.column([_roll_heading(), _dice_row()], 3))
	right.add_child(table)
	var prize_panel: PanelContainer = make_panel()
	prize_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prize_panel.add_child(UiType.column([_wallet(), _prize_row()], 6))
	right.add_child(prize_panel)


## 굴릴 차례의 이름과 이번 방문에 남은 굴림. 쓴 만큼 칸이 꺼진다.
func _roll_heading() -> Control:
	var step: HBoxContainer = make_step(2, tr("솜씨 주사위"))
	step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chances: Chances = Chances.new(club.rounds_left)
	chances.name = "Chances"
	return UiType.row([step, _dim(tr("남은 굴림")), chances], 6)


## 상품 위의 지갑. 가진 조개와 조개를 사는 버튼이다. 딴 조개는 받을 때까지 더해 보이지 않는다.
func _wallet() -> Control:
	var step: HBoxContainer = make_step(3, tr("상품 교환"))
	step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var purse: TextureRect = UiType.icon(CombatUnit.stat_icon("shell"), GoldAmount.ICON_SIDE)
	purse.name = "Purse"
	var count: Label = UiType.value(str(club.shells - _due))
	count.name = "Shells"
	var buy: Button = make_button(tr("조개 구매"), BUY)
	buy.toggle_mode = true
	buy.button_group = cells
	buy.set_pressed_no_signal(selected == BUY)
	buy.disabled = club.shells_bought >= ShellClubRules.SHELLS_FOR_SALE
	buy.tooltip_text = club.buy_blocker() if buy.disabled else ""
	buy.pressed.connect(choose.bind(BUY))
	return UiType.row([step, UiType.row([purse, count], 3), buy], 8)


func _prize_row() -> Control:
	var row: HBoxContainer = UiType.row([], 8)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	for prize: int in range(ShellClubRules.PRICES.size()):
		var affordable: bool = club.shells - _due >= ShellClubRules.PRICES[prize]
		var items: Array = club.prizes[prize]
		var taken: bool = club.prizes_taken[prize]
		var cell: Button = item_cell(PRIZE % prize, {} if items.is_empty() else items[0],
			"slot_gold" if affordable and club.exchange_blocker(prize).is_empty() else "slot_inset")
		if items.size() > 1:
			_show_pair(cell, items)
			ItemCell.compare_pair(cell, club.loot, items, club.party)
		elif not items.is_empty():
			ItemCell.compare_with(cell, club.loot, items[0], club.party)
		if taken or items.is_empty():
			cell.modulate = ItemCell.USED_ICON_TINT
		var tag: HBoxContainer
		if taken or items.is_empty():
			tag = UiType.row([_dim(tr("교환함") if taken else tr("없음"))])
		else:
			tag = _shell_count(str(ShellClubRules.PRICES[prize]),
				UiType.LIT_COLOR if affordable else UiType.DIM_COLOR)
		tag.name = "PrizeTag_%d" % prize
		tag.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(UiType.column([cell, tag], 2))
	return row


## 두 아이템의 그림을 나란히 보인다. 설명 글은 두 아이템을 이어 적는다.
func _show_pair(cell: Button, items: Array) -> void:
	cell.custom_minimum_size.x = PAIR_WIDTH
	cell.icon = null
	var art: HBoxContainer = UiType.row([], 2)
	art.alignment = BoxContainer.ALIGNMENT_CENTER
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Dictionary in items:
		art.add_child(UiType.icon(ItemCell.icon(club.loot, item), CombatActionRules.ICON_SIZE))
	cell.add_child(art)


func _dim(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", UiType.DIM_COLOR)
	return label


## 아군마다 초상과 솜씨 주사위, 나올 수 있는 숫자의 범위. 고르면 그 주사위의 면을 보인다.
func _dice_row() -> Control:
	var row: HBoxContainer = UiType.row([], 6)
	for index: int in range(club.party.size()):
		row.add_child(_die_cell(index))
	roll_button = make_button(tr("모두 굴리기"), "Roll")
	roll_button.theme_type_variation = &"AccentButton"
	roll_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll_button.disabled = not club.ready_to_roll()
	roll_button.tooltip_text = club.jackpot_blocker() if club.stakes.has(ShellClubRules.JACKPOT) else ""
	roll_button.pressed.connect(roll)
	row.add_child(roll_button)
	return row


func _die_cell(index: int) -> Button:
	var unit: CombatUnit = club.party[index]
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var cell: Button = item_cell(DIE % index, {}, "slot_inset")
	cell.custom_minimum_size = Vector2(110, 50)
	var die: HubDie = HubDie.new(sides, unit.get_absolute_faces(CombatUnit.Ability.FINESSE))
	_dice[index] = die
	# 주사위마다 가장 낮은 숫자가 달라 종류만으로는 어느 칸에 걸지 알 수 없다.
	var values: Vector2i = ShellClubRules.value_range(sides, die.absolutes)
	var kind: HBoxContainer = UiType.row([_dim("d%d" % sides), UiType.body("%d~%d" % [values.x, values.y])], 4)
	kind.alignment = BoxContainer.ALIGNMENT_CENTER
	var left: VBoxContainer = UiType.column([UiType.icon(CombatUnit.portrait_texture(unit.get_art_id()), 32), kind], 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	var row: HBoxContainer = UiType.row([left, die], 0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cell.add_child(row)
	if not club.can_roll(index):
		cell.modulate = ItemCell.USED_ICON_TINT
	elif _result != null:
		for thrown: ShellClubRules.Throw in _result.throws:
			if thrown.unit == unit:
				die.settle(thrown.rolled, _outcome(_result, thrown))
	return cell


## 주사위는 건 조개를 맞혔을 때만 성공이다. 눈이 높아도 걸지 않은 칸이면 빗나간 것이다.
static func _outcome(rolled: ShellClubRules.RoundResult, thrown: ShellClubRules.Throw) -> HubDie.Outcome:
	return HubDie.Outcome.MISS if rolled.returned_by(thrown).is_empty() else HubDie.Outcome.HIT


func _use_spot(spot: Vector2i, placing: bool) -> void:
	if locked:
		return
	_result = null
	var changed: bool = (club.stake(spot, club.shells if STEPS[_step] == 0 else STEPS[_step]) if placing
		else club.take_back(spot, club.staked() if STEPS[_step] == 0 else STEPS[_step]))
	_play_cue(&"ui_click" if changed else &"ui_disabled")
	selected = ""
	refresh()


## 결과를 먼저 정하고 저장한 뒤 주사위를 차례로 굴려 보인다.
func roll() -> void:
	if locked or not club.ready_to_roll():
		return
	# 굴린 뒤의 조개 수가 먼저 보이지 않게, 화면을 정리한 다음 굴리고 주사위가 멈추면 다시 그린다.
	selected = ""
	_result = null
	board.stop_pointing()
	locked = true
	board.locked = true
	refresh()
	var before: int = club.shells
	var rolled: ShellClubRules.RoundResult = club.roll()
	board.show_result(rolled, 0)
	for thrown: ShellClubRules.Throw in rolled.throws:
		await _dice[club.party.find(thrown.unit)].roll_to(thrown.rolled, _outcome(rolled, thrown))
		if not is_inside_tree():
			return
		board.reveal_next()
		await get_tree().create_timer(RESULT_HOLD, false).timeout
		if not is_inside_tree():
			return
	_result = rolled
	_due = club.shells - before
	board.locked = false
	board.stop_pointing()
	refresh()
	if _due > 0:
		_play_cue(&"jackpot")
		# 받을 때까지 잠가 둔다. 연달아 누르던 손이 딴 조개를 보지도 않고 받지 않게 버튼은 조금 뒤에 고른다.
		await get_tree().create_timer(RESULT_HOLD, false).timeout
		if is_inside_tree() and _due > 0 and not _collecting:
			_can_collect = true
			_focus_collect()
	else:
		locked = false


## 딴 조개를 받는다. 맞힌 자리에서 지갑으로 조개가 날아가고, 닿을 때마다 가진 수가 오른다.
func collect() -> void:
	if _due <= 0 or _collecting:
		return
	_collecting = true
	_can_collect = false
	(foot.find_child("Collect", true, false) as Button).disabled = true
	var purse: Control = body.find_child("Purse", true, false) as Control
	var count: Label = body.find_child("Shells", true, false) as Label
	var goal: Vector2 = purse.get_global_rect().get_center() - Vector2.ONE * GoldAmount.ICON_SIDE / 2.0
	var starts: Array[Vector2] = []
	for spot: Vector2i in _result.returned:
		starts.append(board.get_global_transform() * board.chip_center(spot) - Vector2.ONE * GoldAmount.ICON_SIDE / 2.0)
	var flights: int = mini(_due, FLIGHT_LIMIT)
	var before: int = club.shells - _due
	for index: int in range(flights):
		var shell: TextureRect = UiType.icon(CombatUnit.stat_icon("shell"), GoldAmount.ICON_SIDE)
		add_child(shell)
		shell.size = Vector2.ONE * GoldAmount.ICON_SIDE
		shell.global_position = starts[index % starts.size()]
		var shown: int = before + roundi(_due * (index + 1) / float(flights))
		var flight: Tween = shell.create_tween()
		flight.tween_interval(index * FLIGHT_GAP)
		flight.tween_property(shell, "global_position", goal, FLIGHT_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		flight.tween_callback(func() -> void:
			shell.hide()
			count.text = str(shown)
			_play_cue(&"ui_click"))
		flight.tween_callback(shell.queue_free)
	await get_tree().create_timer(FLIGHT_TIME + flights * FLIGHT_GAP, false).timeout
	if not is_inside_tree():
		return
	_collecting = false
	_due = 0
	# 받은 조개가 판에 아직 있는 것처럼 보이지 않게 결과를 치운다.
	_result = null
	locked = false
	refresh()
	focus_first()


## 판은 버튼이 아니라 소리를 직접 낸다. 자동 로드를 이름으로 쓰면 --script 검사가 이 스크립트를 읽지 못한다.
func _play_cue(cue: StringName) -> void:
	var sounds: Node = get_node_or_null("/root/UiSounds")
	if sounds != null:
		sounds.call("play", cue)


## 판을 가리키면 그 자리, 아니면 고른 칸, 방금 굴린 결과 순으로 보인다.
func _fill_detail() -> void:
	_empty(foot)
	var peeked: bool = pointed.begins_with("Prize") and pointed != selected
	paint_panel(detail_panel, not selected.is_empty() and not board.is_pointing() and not peeked)
	if peeked:
		# 가리키는 동안만 보이고, 떠나면 받을 조개나 고른 것으로 돌아간다.
		paint_panel(detail_panel, false)
		_show_items(club.prizes[int(pointed.trim_prefix("Prize"))])
		foot.add_child(make_pick_hint())
	elif _due > 0:
		_fill_result()
	elif board.is_pointing():
		_fill_spot(board.pointed())
	elif selected == BUY:
		_fill_buy()
	elif selected.begins_with("Prize"):
		_fill_prize(int(selected.trim_prefix("Prize")) as ShellClubRules.Prize)
	elif selected.begins_with("Die"):
		_fill_die(club.party[int(selected.trim_prefix("Die"))])
	elif _result != null:
		_fill_result()
	elif not board.locked:
		# 구르는 동안에는 안내가 결과로 읽히지 않게 비워 둔다.
		_fill_guide()


## 아무것도 고르지 않았을 때의 안내. 지금 파티가 낼 수 있는 눈 하나에 조개 1개를 걸면, 그 숫자가 나올 때와 다른 숫자가 나올 때 몇 개가 되는지 보인다.
## 배당은 건 조개를 포함해 돌아오는 수라서, 늘고 준 수(+5, -1)가 아니라 결과 창처럼 건 조개 ▶ 돌아온 조개로 적는다.
func _fill_guide() -> void:
	var faces: Array[int] = club.reachable_faces()
	if club.rounds_left <= 0 or faces.is_empty():
		return
	var face: int = faces[-1]
	var sides: int = club.players().reduce(func(most: int, unit: CombatUnit) -> int: return maxi(most, unit.get_ability_sides(CombatUnit.Ability.FINESSE)), 0)
	var spot: PanelContainer = PanelContainer.new()
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spot.add_theme_stylebox_override("panel", UiFrames.box("slot_gold", 8, 6))
	var payout: Label = UiType.value("×%d" % ShellClubRules.PAYOUTS[face - 1])
	payout.add_theme_color_override("font_color", UiType.LIT_COLOR)
	spot.add_child(UiType.row([UiType.as_subject(UiType.body(str(face)), UiType.VALUE_COLOR), payout, _shell_count("1")], 6))
	var outcomes: VBoxContainer = UiType.column([
		_guide_outcome(sides, "success", tr("주사위 %d") % face, ShellClubRules.PAYOUTS[face - 1]),
		_guide_outcome(sides, "failure", tr("다른 숫자"), 0)], 0)
	outcomes.alignment = BoxContainer.ALIGNMENT_CENTER
	var row: HBoxContainer = UiType.row([UiType.Glyph.new("mouse_left"), spot, UiType.Glyph.new("then", UiType.DIM_COLOR), outcomes], 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(row)


func _guide_outcome(sides: int, state: String, outcome: String, returned: int) -> HBoxContainer:
	var words: Label = UiType.body(outcome)
	words.custom_minimum_size.x = OUTCOME_WIDTH
	return UiType.row([UiType.icon(DiceArt.resting(sides, state), CombatActionRules.ICON_SIZE),
		words, _shell_change(1, returned)], 6)


## 맨 아래 줄의 동작 버튼. reason이 있으면 버튼을 끄고 까닭을 그 왼쪽에 보인다. 골드를 내는 버튼에는 골드 그림을 붙인다.
func _show_action(text: String, node_name: String, reason: String, act: Callable, icon: String = "gold") -> void:
	var button: Button = make_button(text, node_name)
	button.icon = CombatUnit.stat_icon(icon)
	button.add_theme_constant_override("icon_max_width", int(GoldAmount.ICON_SIDE))
	button.custom_minimum_size = Vector2(ACTION_WIDTH, 24)
	button.disabled = not reason.is_empty()
	if icon == "gold":
		button.set_meta(&"press_cue", &"coins")
	button.pressed.connect(func() -> void:
		if not locked and act.call():
			refresh())
	if not reason.is_empty():
		foot.add_child(_reason(reason))
	foot.add_child(button)


## 동작 왼쪽의 남는 폭에 오른쪽으로 붙여 적는 까닭.
func _reason(text: String) -> Label:
	var why: Label = make_blocker(text)
	why.custom_minimum_size.x = 0.0
	why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return why


func _shell_count(count: String, color: Color = UiType.VALUE_COLOR) -> HBoxContainer:
	var label: Label = UiType.value(count)
	label.add_theme_color_override("font_color", color)
	return UiType.row([UiType.icon(CombatUnit.stat_icon("shell"), 12), label], 2)


## 건 조개 ▶ 돌아온 조개. 늘면 초록, 줄면 빨강이다.
func _shell_change(staked: int, returned: int) -> HBoxContainer:
	var tone: Color = UiType.GOOD_COLOR if returned > staked else UiType.BAD_COLOR if returned < staked else UiType.VALUE_COLOR
	return UiType.row([_shell_count(str(staked)), UiType.Glyph.new("then", UiType.DIM_COLOR), _shell_count(str(returned), tone)], 5)


func _fill_buy() -> void:
	var left_over: int = ShellClubRules.SHELLS_FOR_SALE - club.shells_bought
	detail.add_child(UiType.column([UiType.subject(tr("조개 1개")), UiType.body(tr("남은 수량 %d") % left_over)], 2))
	_show_action(tr("구매 %d") % ShellClubRules.SHELL_PRICE, "Buy", club.buy_blocker(), club.buy_shell)


func _fill_prize(prize: ShellClubRules.Prize) -> void:
	_show_items(club.prizes[prize])
	_show_action(tr("교환 %d") % ShellClubRules.PRICES[prize], "Exchange", club.exchange_blocker(prize), club.exchange.bind(prize), "shell")


## 상품에 든 아이템. 폭이 좁아 착용 조건은 수치표에 넣고, 둘이면 효과도 그 아래에 둔다. 조건을 펼치는 키는 맨 아래 줄로 옮긴다.
func _show_items(items: Array) -> void:
	var shown: BoxContainer
	if items.is_empty():
		shown = UiType.row([_dim(tr("유니크 없음"))])
	elif items.size() == 1:
		shown = ItemComparison.summary(club.loot, items[0], club.party, fold, true)
	else:
		shown = UiType.row([], 10)
		for item: Dictionary in items:
			var block: VBoxContainer = UiType.column([ItemComparison.stat_panel(club.loot, item, ItemComparison.wearers(club.loot, item, club.party), true, true),
				ItemComparison.effect_block(club.loot, item, [], fold)], 0)
			block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			shown.add_child(block)
	detail.add_child(shown)
	for key: Node in shown.find_children(ItemComparison.FOLD + "*", "", true, false):
		if foot.get_child_count() == 0:
			key.reparent(foot)
		else:
			key.queue_free()


## 고른 아군의 솜씨 주사위. 나올 수 있는 면을 모두 늘어놓는다.
func _fill_die(unit: CombatUnit) -> void:
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var faces: GridContainer = GridContainer.new()
	faces.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faces.columns = sides if sides <= FACE_COLUMNS else sides / 2
	faces.add_theme_constant_override("h_separation", 1)
	faces.add_theme_constant_override("v_separation", 1)
	for face: int in range(1, sides + 1):
		faces.add_child(_face_box(sides, face, unit.get_absolute_faces(CombatUnit.Ability.FINESSE)))
	detail.add_child(UiType.column([UiType.subject(tr("%s의 솜씨 주사위") % unit.get_short_name()), faces], 3))


## 면 하나. 절대성공은 노랑이다. 절대실패는 배당의 ×와 헷갈리지 않게 글자 대신 ×가 그려진 주사위로 보인다.
func _face_box(sides: int, face: int, absolutes: int) -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(17, 17)
	box.add_theme_stylebox_override("panel", UiFrames.box("button"))
	var kind: CombatChecks.Face = CombatChecks.face_kind(sides, face, absolutes)
	if kind == CombatChecks.Face.ABSOLUTE_FAILURE:
		var mark: UiType.Glyph = UiType.Glyph.new("die_failure", CombatAimTag.FAILURE_FACE_COLOR, UiType.TEXT_COLOR)
		mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(mark)
		return box
	var label: Label = UiType.value(CombatChecks.face_text(sides, face, absolutes))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if kind == CombatChecks.Face.ABSOLUTE_SUCCESS:
		label.add_theme_color_override("font_color", UiType.LIT_COLOR)
	box.add_child(label)
	return box


## 판의 자리. 윗줄에 이번 라운드에 맞힐 확률과 할 수 있는 일을, 그 아래에 닿은 눈마다의 배당을 판에 놓인 모양대로 보인다.
func _fill_spot(spot: Vector2i) -> void:
	var chance: Label = UiType.subject("%d%%" % roundi(club.hit_chance(spot) * 100.0))
	var info: BoxContainer
	if spot != ShellClubRules.JACKPOT:
		var pays: GridContainer = GridContainer.new()
		pays.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pays.columns = 1 + spot.x % 2
		pays.add_theme_constant_override("h_separation", 20)
		var faces: Array[int] = ShellClubRules.faces_at(spot)
		for face: int in faces:
			var number: Label = UiType.value(tr("주사위 %d") % face)
			# 모서리의 배당은 반올림해 0이 되기도 한다. 나오는 숫자여도 받을 것이 없으면 흐리다.
			var open: bool = board.is_reachable(face) and ShellClubRules.payout(spot, face) > 0
			number.add_theme_color_override("font_color", UiType.VALUE_COLOR if open else UiType.DIM_COLOR)
			pays.add_child(UiType.row([number, UiType.Glyph.new("then", UiType.DIM_COLOR),
				_shell_count("×%d" % ShellClubRules.payout(spot, face), UiType.LIT_COLOR if open else UiType.DIM_COLOR)], 4))
		info = UiType.column([pays])
		if club.hit_chance(spot) <= 0.0:
			chance.add_theme_color_override("font_color", UiType.BAD_COLOR)
		if not faces.any(board.is_reachable):
			# 규칙은 걸기를 막지 않는다. 맞힐 수 없다는 것만 알린다.
			info.add_child(make_blocker(tr("지금 주사위로는 나오지 않는 숫자")))
	elif club.jackpot.is_empty():
		info = UiType.column([_dim(tr("유니크 없음"))])
	else:
		# 판의 그림에는 F로 펼칠 설명 창이 없어 조건과 예외를 함께 적는다.
		info = ItemComparison.summary(club.loot, club.jackpot, club.party, ItemComparison.Detail.ALWAYS)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var acts: HBoxContainer = UiType.row([], 8)
	acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.alignment = BoxContainer.ALIGNMENT_END
	var reason: String = club.stake_blocker(spot)
	if reason.is_empty() and not locked:
		acts.add_child(UiType.row([UiType.Glyph.new("mouse_left"), UiType.body(
			tr("베팅 최소 %d개") % ShellClubRules.JACKPOT_STAKE if spot == ShellClubRules.JACKPOT and not club.stakes.has(spot) else tr("베팅"))], 5))
	elif not locked:
		acts.add_child(_reason(reason))
	if club.stakes.has(spot):
		acts.add_child(UiType.row([UiType.Glyph.new("mouse_right"), UiType.body(tr("취소"))], 5))
	detail.add_child(UiType.column([UiType.row([chance, _dim(tr("적중률")), acts], 6), info],
		0 if spot == ShellClubRules.JACKPOT else 4))


## 방금 굴린 라운드의 결과. 건 조개와 돌아온 조개를 나란히 보여, 일부만 돌아온 판을 딴 것으로 읽지 않게 한다.
func _fill_result() -> void:
	var staked: int = _result.total_staked()
	var won: int = _result.total_returned()
	paint_panel(detail_panel, _due > 0)
	var verdict: Label = UiType.outcome(tr("적중") if won > 0 else tr("빗나감"), UiType.LIT_COLOR if won > 0 else UiType.BAD_COLOR)
	var info: VBoxContainer = UiType.column([verdict, _shell_change(staked, won)], 3)
	var line: HBoxContainer = UiType.row([info], 20)
	var hits: VBoxContainer = _hit_lines()
	hits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(hits)
	detail.add_child(line)
	if _due > 0:
		var button: Button = make_button(tr("조개 %d개 받기") % _due, "Collect")
		button.theme_type_variation = &"AccentButton"
		button.icon = CombatUnit.stat_icon("shell")
		button.add_theme_constant_override("icon_max_width", int(GoldAmount.ICON_SIDE))
		button.custom_minimum_size = Vector2(132, 30)
		button.pressed.connect(collect)
		foot.add_child(button)


## 맞힌 주사위마다 어느 눈이 조개를 얼마나 불렸는지. 절대성공 칸은 받은 유니크를 보인다.
func _hit_lines() -> VBoxContainer:
	var lines: VBoxContainer = UiType.column([], 1)
	for thrown: ShellClubRules.Throw in _result.throws:
		var won: Dictionary[Vector2i, int] = _result.returned_by(thrown)
		won.erase(ShellClubRules.JACKPOT)
		if not won.is_empty():
			lines.add_child(UiType.row([_dim(thrown.unit.get_short_name()), UiType.value(tr("주사위 %d") % thrown.value),
				_shell_count("+%d" % won.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0), UiType.GOOD_COLOR)], 6))
	if not _result.unique.is_empty():
		var prize: HBoxContainer = UiType.row([UiType.icon(ItemCell.icon(club.loot, _result.unique), CombatActionRules.ICON_SIZE),
			UiType.subject(club.loot.name_of(_result.unique)), UiType.body(tr("획득"))], 6)
		lines.add_child(prize)
	return lines


## 남은 굴림. 쓸 수 있는 칸은 밝고, 쓴 칸은 비어 있다.
class Chances extends Control:
	const SIDE: float = 8.0
	const GAP: float = 3.0
	var left: int

	func _init(count: int) -> void:
		left = count
		custom_minimum_size = Vector2((SIDE + GAP) * ShellClubRules.ROUNDS - GAP, SIDE)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for index: int in range(ShellClubRules.ROUNDS):
			var cell: Rect2 = Rect2(index * (SIDE + GAP), 0.0, SIDE, SIDE)
			draw_rect(cell, UiType.LIT_COLOR if index < left else UiType.LINE_COLOR)
			if index >= left:
				draw_rect(cell.grow(-1.0), HubScreen.VOID_COLOR)
