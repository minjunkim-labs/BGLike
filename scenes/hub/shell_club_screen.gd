class_name ShellClubScreen
extends HubScreen
## 조개 수집 동아리 화면(#1167). 왼쪽 판에 조개를 올리고, 오른쪽에서 상품·주사위를 고른다.
## 아래 설명 칸은 판을 가리키는 동안 그 자리의 확률과 배당을, 그 밖에는 고른 칸이나 방금 굴린 결과를 보인다.

const BUY: String = "BuyShell"
const PRIZE: String = "Prize%d"
const DIE: String = "Die%d"
## 한 번 누를 때 올리는 조개. 0은 가진 조개 모두다. 조개가 적으면 고를 까닭이 없어 버튼을 숨긴다.
const STEPS: Array[int] = [1, 5, 0]
const STEP_BUTTON_FROM: int = 10
## 아이템 두 개가 든 상품 칸의 폭.
const PAIR_WIDTH: float = 58.0
## 주사위가 모두 멈춘 뒤 다시 누를 수 있을 때까지의 시간.
const RESULT_HOLD: float = 0.35

var club: ShellClubRules:
	get: return rules as ShellClubRules
var board: ShellBoard
var roll_button: Button
var leave_note: Label
var _result: ShellClubRules.RoundResult
var _step: int = 0
var _dice: Dictionary[int, HubDie] = {}
var _rounds: Label
var _step_button: Button
var _clear_button: Button


func _title() -> String:
	return tr("조개 수집 동아리")


func _ready() -> void:
	board = ShellBoard.new(club)
	board.spot_used.connect(_use_spot)
	board.spot_pointed.connect(func() -> void:
		if is_node_ready():
			refresh_detail())
	super()
	# 이 화면에서 가장 중요한 버튼은 `굴리기`다.
	leave_button.theme_type_variation = &""
	# 버튼을 옮기지 않고 그 왼쪽에 붙인다. 트리에서 뺐다 넣으면 버튼 소리가 두 번 이어진다.
	leave_note = _dim("")
	leave_note.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	leave_note.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leave_note.offset_left = -8.0
	leave_note.offset_right = -8.0
	leave_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	leave_button.add_child(leave_note)
	_show_leave_note()


func refresh() -> void:
	super()
	_show_leave_note()


func choose(cell_name: String) -> void:
	if not locked:
		board.stop_pointing()
	super(cell_name)


## 조개는 나갈 때 사라진다. 남은 조개가 있을 때만 알린다.
func _show_leave_note() -> void:
	if leave_note == null:
		return
	var left_over: int = club.shells + club.staked()
	leave_note.text = "" if left_over == 0 else tr_n("나가면 남은 조개 %d개가 사라집니다.", "나가면 남은 조개 %d개가 사라집니다.", left_over) % left_over


func _first_focus() -> Control:
	return board


## 판은 body 왼쪽에 한 번만 놓는다. body처럼 다시 만들면 마우스가 가리킨 자리를 잃는다.
func _place_board() -> void:
	var layout: Node = body.get_parent()
	var area: HBoxContainer = UiType.row([], 4)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(area)
	layout.move_child(area, body.get_index())
	var left: PanelContainer = make_panel()
	area.add_child(left)
	layout.remove_child(body)
	area.add_child(body)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rounds = UiType.body("")
	_rounds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_button = make_button("", "Step")
	_step_button.pressed.connect(func() -> void:
		if not locked:
			_step = (_step + 1) % STEPS.size()
			refresh())
	_clear_button = make_button(tr("모두 거두기"), "TakeBackAll")
	_clear_button.pressed.connect(func() -> void:
		if not locked:
			club.take_back_all()
			refresh())
	left.add_child(UiType.column([UiType.row([_rounds, _step_button, _clear_button], 4), board], 4))


func _refresh_board() -> void:
	_rounds.text = tr("남은 라운드 %d") % club.rounds_left
	_step_button.text = tr("한 번에 모두") if STEPS[_step] == 0 else tr("한 번에 %d개") % STEPS[_step]
	_step_button.visible = club.shells + club.staked() >= STEP_BUTTON_FROM or _step > 0
	_clear_button.disabled = club.stakes.is_empty()
	board.result = _result
	board.update()


func _fill_body() -> void:
	if not board.is_inside_tree():
		_place_board()
	_refresh_board()
	_dice.clear()
	var right: VBoxContainer = UiType.column([], 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var prize_panel: PanelContainer = make_panel()
	prize_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prize_panel.add_child(UiType.column([_wallet(), _prize_row()], 6))
	right.add_child(prize_panel)
	var table: PanelContainer = make_panel()
	table.add_child(_dice_row())
	right.add_child(table)


## 가진 조개와 조개를 사는 칸.
func _wallet() -> Control:
	var count: Label = UiType.number(str(club.shells))
	count.name = "Shells"
	var unit: Label = UiType.body(tr("가진 조개"))
	unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var buy: Button = make_button(tr("조개 구매"), BUY)
	buy.toggle_mode = true
	buy.button_group = cells
	buy.set_pressed_no_signal(selected == BUY)
	buy.disabled = club.shells_bought >= ShellClubRules.SHELLS_FOR_SALE
	buy.tooltip_text = club.buy_blocker() if buy.disabled else ""
	buy.pressed.connect(choose.bind(BUY))
	return UiType.row([UiType.icon(CombatUnit.stat_icon("shell"), 24), count, unit, buy], 6)


func _prize_row() -> Control:
	var row: HBoxContainer = UiType.row([], 8)
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	for prize: int in range(ShellClubRules.PRICES.size()):
		var items: Array = club.prizes[prize]
		var taken: bool = club.prizes_taken[prize]
		var cell: Button = item_cell(PRIZE % prize, {} if items.is_empty() else items[0],
			"slot_gold" if club.exchange_blocker(prize).is_empty() else "slot_inset")
		if items.size() > 1:
			_show_pair(cell, items)
			ItemCell.compare_pair(cell, club.loot, items, club.party)
		elif not items.is_empty():
			ItemCell.compare_with(cell, club.loot, items[0], club.party)
		if taken or items.is_empty():
			cell.modulate = ItemCell.USED_ICON_TINT
		var tag: HBoxContainer
		if taken or items.is_empty():
			tag = UiType.row([_dim(tr("바꿈") if taken else tr("없음"))])
		else:
			tag = _shell_count(str(ShellClubRules.PRICES[prize]),
				UiType.LIT_COLOR if club.shells >= ShellClubRules.PRICES[prize] else UiType.DIM_COLOR)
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


## 아군마다 초상과 솜씨 주사위. 고르면 면을 맡길 수 있다.
func _dice_row() -> Control:
	var row: HBoxContainer = UiType.row([], 6)
	for index: int in range(club.party.size()):
		row.add_child(_die_cell(index))
	roll_button = make_button(tr("모두 굴리기"), "Roll")
	roll_button.theme_type_variation = &"AccentButton"
	roll_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roll_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll_button.tooltip_text = club.roll_blocker()
	roll_button.disabled = not roll_button.tooltip_text.is_empty()
	roll_button.pressed.connect(roll)
	row.add_child(roll_button)
	return row


func _die_cell(index: int) -> Button:
	var unit: CombatUnit = club.party[index]
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var cell: Button = item_cell(DIE % index, {}, "slot_inset")
	cell.custom_minimum_size = Vector2(110, 66)
	var die: HubDie = HubDie.new(sides, unit.get_absolute_faces(CombatUnit.Ability.FINESSE))
	# 주사위 그림의 빈 가장자리만큼 눈을 당겨 칸을 좁힌다.
	die.add_theme_constant_override("separation", -4)
	_dice[index] = die
	var kind: Label = UiType.body("d%d" % sides)
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var left: VBoxContainer = UiType.column([UiType.icon(CombatUnit.portrait_texture(unit.get_art_id()), 32), kind], 0)
	if unit.pawned_finesse_face != 0:
		var pawned: Label = UiType.value("✕%d" % unit.pawned_finesse_face)
		pawned.add_theme_color_override("font_color", UiType.BAD_COLOR)
		pawned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		left.add_child(pawned)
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
				die.settle(thrown.rolled)
	return cell


func _use_spot(spot: Vector2i, placing: bool) -> void:
	if locked:
		return
	_result = null
	var changed: bool = (club.stake(spot, club.shells if STEPS[_step] == 0 else STEPS[_step]) if placing
		else club.take_back(spot, club.staked() if STEPS[_step] == 0 else STEPS[_step]))
	# 판은 버튼이 아니라 소리를 직접 낸다. 자동 로드를 이름으로 쓰면 --script 검사가 이 스크립트를 읽지 못한다.
	var sounds: Node = get_node_or_null("/root/UiSounds")
	if sounds != null:
		sounds.call("play", &"ui_click" if changed else &"ui_disabled")
	selected = ""
	refresh()


## 결과를 먼저 정하고 저장한 뒤 주사위를 차례로 굴려 보인다.
func roll() -> void:
	if locked or not club.roll_blocker().is_empty():
		return
	# 굴린 뒤의 조개 수가 먼저 보이지 않게, 화면을 정리한 다음 굴리고 주사위가 멈추면 다시 그린다.
	selected = ""
	_result = null
	board.stop_pointing()
	refresh()
	locked = true
	board.locked = true
	var rolled: ShellClubRules.RoundResult = club.roll()
	board.result = rolled
	board.update()
	for thrown: ShellClubRules.Throw in rolled.throws:
		await _dice[club.party.find(thrown.unit)].roll_to(thrown.rolled)
		if not is_inside_tree():
			return
	_result = rolled
	board.locked = false
	board.stop_pointing()
	refresh()
	# 연달아 누르던 손이 결과를 지나쳐 다음 것을 누르지 않게 잠깐 더 받지 않는다.
	await get_tree().create_timer(RESULT_HOLD).timeout
	if is_inside_tree():
		locked = false


## 판을 가리키면 그 자리, 아니면 고른 칸, 방금 굴린 결과 순으로 보인다.
func _fill_detail() -> void:
	paint_panel(detail_panel, not selected.is_empty() and not board.is_pointing())
	if board.is_pointing():
		_fill_spot(board.pointed())
	elif selected == BUY:
		_fill_buy()
	elif selected.begins_with("Prize"):
		_fill_prize(int(selected.trim_prefix("Prize")) as ShellClubRules.Prize)
	elif selected.begins_with("Die"):
		_fill_die(club.party[int(selected.trim_prefix("Die"))])
	elif _result != null:
		_fill_result()
	else:
		detail.add_child(UiType.subject(tr("주사위에 나올 눈에 조개를 올립니다")))
		detail.add_child(_dim(tr("맞힌 조개 1개는 ×에 적힌 수만큼 돌아오고, 빗나간 조개는 사라집니다.")))
		detail.add_child(_dim(tr("칸 사이의 선에 올리면 두 눈을, 모서리에 올리면 네 눈을 함께 노립니다.")))


## 설명과 오른쪽의 동작 버튼. reason이 있으면 버튼을 끄고 까닭을 그 아래에 보인다. 골드를 주고받는 버튼에는 골드 그림을 붙인다.
func _show_action(info: Control, text: String, node_name: String, reason: String, act: Callable, icon: String = "gold") -> void:
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button: Button = make_button(text, node_name)
	button.icon = CombatUnit.stat_icon(icon)
	button.add_theme_constant_override("icon_max_width", int(GoldAmount.ICON_SIDE))
	button.custom_minimum_size = Vector2(ACTION_WIDTH, 24)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.disabled = not reason.is_empty()
	button.pressed.connect(func() -> void:
		if not locked and act.call():
			refresh())
	var side: VBoxContainer = UiType.column([button], 4)
	if not reason.is_empty():
		side.add_child(make_blocker(reason))
	detail.add_child(UiType.row([info, side], 8))


func _shell_count(count: String, color: Color = UiType.VALUE_COLOR) -> HBoxContainer:
	var label: Label = UiType.value(count)
	label.add_theme_color_override("font_color", color)
	return UiType.row([UiType.icon(CombatUnit.stat_icon("shell"), 12), label], 2)


func _fill_buy() -> void:
	var left_over: int = ShellClubRules.SHELLS_FOR_SALE - club.shells_bought
	_show_action(UiType.column([UiType.subject(tr("조개 1개")),
		UiType.body(tr_n("이번 방문에 %d개 더 살 수 있습니다.", "이번 방문에 %d개 더 살 수 있습니다.", left_over) % left_over)], 2),
		tr("구매 %d") % ShellClubRules.SHELL_PRICE, "Buy", club.buy_blocker(), club.buy_shell)


func _fill_prize(prize: ShellClubRules.Prize) -> void:
	var items: Array = club.prizes[prize]
	var info: HBoxContainer = UiType.row([], 12)
	if items.is_empty():
		info.add_child(_dim(tr("내놓을 유니크가 없습니다.")))
	for item: Dictionary in items:
		info.add_child(_item_info(item))
	_show_action(info, tr("바꾸기 %d") % ShellClubRules.PRICES[prize], "Exchange", club.exchange_blocker(prize),
		club.exchange.bind(prize), "shell")


## 아이템의 이름과 수치, 효과. 수치는 상점처럼 지금 장비보다 나으면 초록, 못하면 빨강이다. 효과가 긴 유니크도 설명 칸에 들어가게 수치를 이름 옆에 둔다.
func _item_info(item: Dictionary) -> VBoxContainer:
	var lines: PackedStringArray = club.loot.describe(item).split("\n", true, 1)
	var head: PackedStringArray = lines[0].split(" · ", true, 1)
	var title: HBoxContainer = UiType.row([UiType.subject(head[0])], 8)
	if head.size() > 1:
		var stats: HFlowContainer = HFlowContainer.new()
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_theme_constant_override("h_separation", 8)
		stats.add_theme_constant_override("v_separation", 0)
		title.add_child(stats)
		var keys: Array[String] = CombatLoot.shown_stats(item)
		var amounts: Array[PackedStringArray] = club.loot.stat_lines(item)
		for index: int in range(amounts.size()):
			var amount: Label = UiType.value(" ".join(amounts[index]))
			amount.add_theme_color_override("font_color", ItemComparison.stat_color(club.loot, club.party, item, keys[index]))
			stats.add_child(amount)
	var info: VBoxContainer = UiType.column([title], 1)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if lines.size() > 1:
		info.add_child(UiType.wrapped(UiType.body(lines[1])))
	return info


## 고른 아군의 솜씨 주사위. 면을 모두 늘어놓아 어느 면을 맡겼는지 보인다.
func _fill_die(unit: CombatUnit) -> void:
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.FINESSE)
	var faces: HBoxContainer = UiType.row([], 1)
	for face: int in range(1, sides + 1):
		faces.add_child(_face_box(sides, face, face == unit.pawned_finesse_face))
	var note: Label = _dim(tr("맡긴 면은 전투에서도 절대실패가 됩니다. 정비에서 %dG로 되찾습니다.") % ShellClubRules.REDEEM_GOLD)
	_show_action(UiType.column([UiType.subject(tr("%s의 솜씨 주사위") % unit.get_short_name()), faces, UiType.wrapped(note)], 3),
		tr("면 맡기기 +%d") % ShellClubRules.PAWN_GOLD, "Pawn", club.pawn_blocker(unit), _pawn.bind(unit))


func _pawn(unit: CombatUnit) -> bool:
	_result = null
	return club.pawn(unit) != 0


## 면 하나. 맡긴 면은 빨간 ✕, 절대성공은 노랑, 절대실패는 어두운 글자다.
func _face_box(sides: int, face: int, pawned: bool) -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(17, 17)
	box.add_theme_stylebox_override("panel", UiFrames.box("slot_idle" if pawned else "button"))
	var label: Label = UiType.value("✕" if pawned else CombatChecks.face_text(sides, face))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kind: CombatChecks.Face = CombatChecks.face_kind(sides, face)
	label.add_theme_color_override("font_color", UiType.BAD_COLOR if pawned else UiType.LIT_COLOR if kind == CombatChecks.Face.ABSOLUTE_SUCCESS
		else UiType.DIM_COLOR if kind == CombatChecks.Face.ABSOLUTE_FAILURE else UiType.VALUE_COLOR)
	box.add_child(label)
	return box


## 판의 자리. 닿은 눈마다 배당과, 이번 라운드에 맞힐 확률을 보인다.
func _fill_spot(spot: Vector2i) -> void:
	var chance: Label = UiType.number("%d%%" % roundi(club.hit_chance(spot) * 100.0))
	var odds: VBoxContainer = UiType.column([chance, _dim(tr("맞힐 확률"))], 0)
	odds.custom_minimum_size.x = 64
	var info: VBoxContainer
	if spot != ShellClubRules.JACKPOT:
		var pays: HBoxContainer = UiType.row([], 12)
		for face: int in ShellClubRules.faces_at(spot):
			pays.add_child(UiType.row([_dim(tr("%d이면") % face), _shell_count("×%d" % ShellClubRules.payout(spot, face), UiType.LIT_COLOR)], 4))
		info = UiType.column([UiType.subject(tr("눈 %s") % " · ".join(ShellClubRules.faces_at(spot).map(str))), pays], 3)
	elif club.jackpot.is_empty():
		info = UiType.column([_dim(tr("내놓을 유니크가 없습니다."))])
	else:
		info = _item_info(club.jackpot)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hints: VBoxContainer = UiType.column([], 4)
	var reason: String = club.stake_blocker(spot)
	if reason.is_empty() and not locked:
		hints.add_child(UiType.row([UiType.Glyph.new("mouse_left"), UiType.body(
			tr("%d개부터 올리기") % ShellClubRules.JACKPOT_STAKE if spot == ShellClubRules.JACKPOT and not club.stakes.has(spot) else tr("올리기"))], 5))
	elif not locked:
		hints.add_child(make_blocker(reason))
	if club.stakes.has(spot):
		hints.add_child(UiType.row([UiType.Glyph.new("mouse_right"), UiType.body(tr("되돌리기"))], 5))
	var line: HBoxContainer = UiType.row([odds, info, hints], 12)
	detail.add_child(line)


## 방금 굴린 라운드의 결과.
func _fill_result() -> void:
	var staked: int = _result.stakes.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)
	var won: int = _result.total_returned()
	var amount: Label = UiType.number("+%d" % won if won > 0 else "0")
	amount.add_theme_color_override("font_color", UiType.GOOD_COLOR if won > 0 else UiType.DIM_COLOR)
	var info: VBoxContainer = UiType.column([UiType.row([UiType.icon(CombatUnit.stat_icon("shell"), 24), amount], 6),
		UiType.body(tr("올린 조개 %d개 중 돌아온 조개 %d개") % [staked, won] if won < staked else tr("조개 %d개를 올려 %d개를 받았습니다.") % [staked, won])], 2)
	var line: HBoxContainer = UiType.row([info], 24)
	if not _result.unique.is_empty():
		line.add_child(UiType.icon(ItemCell.icon(club.loot, _result.unique), 32))
		line.add_child(UiType.column([UiType.subject(club.loot.name_of(_result.unique)), UiType.body(tr("절대성공으로 받아 가방에 넣었습니다."))], 2))
	detail.add_child(line)
