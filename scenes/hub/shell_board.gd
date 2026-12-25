class_name ShellBoard
extends Control
## 조개를 올리는 판(#1167). 눈 2~17의 칸 16개와 오른쪽의 절대성공 칸을 그리고, 가리킨 자리를 알린다.
## 규칙은 ShellClubRules가 갖고 여기서는 자리를 고르고 보이기만 한다. 자리는 규칙의 반 칸 좌표다.

## 자리에 조개를 올리거나(참) 되돌리려(거짓) 할 때.
signal spot_used(spot: Vector2i, placing: bool)
## 가리킨 자리가 바뀌었을 때. 가리키지 않으면 NOWHERE다.
signal spot_pointed

const NOWHERE: Vector2i = Vector2i(-2, -2)
const CELL: Vector2 = Vector2(50, 39)
const GAP: float = 4.0
## 두 칸 사이의 선과 모서리로 치는 폭. 틈의 가운데에서 이만큼까지다.
const LINE_REACH: float = 8.0
const JACKPOT_WIDTH: float = 68.0
const JACKPOT_GAP: float = 6.0
const CHIP_ICON: float = 12.0
const CHIP_DROP: float = 10.0
## 절대성공 칸의 바닥에서 조개까지의 높이.
const JACKPOT_CHIP_RISE: float = 40.0
const BOLD: Font = preload("res://scenes/ui/fonts/Galmuri11-Bold.ttf")
const TEXT_SIZE: int = 12
const CHIP_FILL: Color = Color("161a22")
const CHIP_EDGE: Color = Color("e5a952")
const LOST_ALPHA: float = 0.4

var rules: ShellClubRules
## 방금 굴린 라운드. 있으면 나온 눈의 칸과 딴 조개를 보인다. 굴리는 동안(locked)에는 올린 조개만 보이고 결과는 감춘다.
var result: ShellClubRules.RoundResult
var locked: bool = false
## 키보드로 옮기는 자리와 마우스가 가리키는 자리. 마우스가 판을 벗어나면 키보드 자리로 돌아간다.
var _cursor: Vector2i = Vector2i.ZERO
var _hovered: Vector2i = NOWHERE
## 방향키로 자리를 옮긴 뒤인지. 옮기기 전에는 포커스만 있고 고른 칸이나 결과의 설명이 먼저다.
var _keyed: bool = false
var _numbers: Array[Label] = []
var _payouts: Array[Label] = []
var _prize_art: TextureRect
var _prize_label: Label
var _chips: Control


func _init(club: ShellClubRules) -> void:
	rules = club
	name = "Board"
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(_grid_size().x + JACKPOT_GAP + JACKPOT_WIDTH, _grid_size().y)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for index: int in range(ShellClubRules.PAYOUTS.size()):
		var cell: Rect2 = _cell_rect(index)
		var number: Label = UiType.subject(str(ShellClubRules.LOWEST_FACE + index))
		number.position = cell.position + Vector2(3, 3)
		var payout: Label = UiType.value("×%d" % ShellClubRules.PAYOUTS[index])
		payout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		payout.size = Vector2(CELL.x - 6, 14)
		payout.position = cell.position + Vector2(3, 6)
		add_child(number)
		add_child(payout)
		_numbers.append(number)
		_payouts.append(payout)
	var area: Rect2 = _jackpot_rect()
	_prize_art = UiType.icon(null, 48)
	_prize_art.position = area.position + Vector2(10, 42)
	_prize_art.size = Vector2(48, 48)
	add_child(_prize_art)
	_prize_label = UiType.value(tr("절대성공"))
	_prize_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prize_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prize_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prize_label.position = area.position + Vector2(2, 4)
	_prize_label.size = Vector2(JACKPOT_WIDTH - 4, 34)
	add_child(_prize_label)
	_chips = Control.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chips.draw.connect(_draw_chips)
	add_child(_chips)
	mouse_exited.connect(func() -> void: _point_at(NOWHERE))
	focus_entered.connect(update)
	focus_exited.connect(_on_focus_exited)


static func _grid_size() -> Vector2:
	return CELL * ShellClubRules.COLUMNS + Vector2.ONE * GAP * (ShellClubRules.COLUMNS - 1)


static func _cell_rect(index: int) -> Rect2:
	return Rect2(Vector2(index % ShellClubRules.COLUMNS, index / ShellClubRules.COLUMNS) * (CELL + Vector2.ONE * GAP), CELL)


static func _jackpot_rect() -> Rect2:
	return Rect2(_grid_size().x + JACKPOT_GAP, 0, JACKPOT_WIDTH, _grid_size().y)


## 조개를 그릴 자리. 선과 모서리는 칸 사이 틈의 가운데고, 칸과 세로선은 눈과 배당 글을 가리지 않게 아래쪽이다.
static func chip_center(spot: Vector2i) -> Vector2:
	if spot == ShellClubRules.JACKPOT:
		return Vector2(_jackpot_rect().get_center().x, _jackpot_rect().end.y - JACKPOT_CHIP_RISE)
	return CELL / 2.0 + Vector2(spot) * (CELL + Vector2.ONE * GAP) / 2.0 + Vector2(0, CHIP_DROP if spot.y % 2 == 0 else 0.0)


## 점이 가리키는 자리. 칸 사이 틈의 가까이는 선이나 모서리다.
static func spot_at(point: Vector2) -> Vector2i:
	if _jackpot_rect().has_point(point):
		return ShellClubRules.JACKPOT
	if not Rect2(Vector2.ZERO, _grid_size()).has_point(point):
		return NOWHERE
	var spot: Vector2i = Vector2i.ZERO
	for axis: int in range(2):
		var pitch: float = CELL[axis] + GAP
		var line: int = roundi((point[axis] + GAP / 2.0) / pitch)
		var near_line: bool = absf(line * pitch - GAP / 2.0 - point[axis]) <= LINE_REACH
		if near_line and line > 0 and line < ShellClubRules.COLUMNS:
			spot[axis] = line * 2 - 1
		else:
			spot[axis] = clampi(int(point[axis] / pitch), 0, ShellClubRules.COLUMNS - 1) * 2
	return spot


## 설명을 보일 자리. 마우스가 먼저고, 없으면 키보드 포커스가 있을 때의 자리다.
func pointed() -> Vector2i:
	if _hovered != NOWHERE:
		return _hovered
	return _cursor if has_focus() else NOWHERE


## 플레이어가 마우스나 방향키로 자리를 가리키고 있는지. 포커스만 있으면 거짓이다.
func is_pointing() -> bool:
	return _hovered != NOWHERE or _keyed and has_focus()


## 다른 칸을 골랐거나 결과를 보일 때 가리킨 것을 잊는다. 마우스를 움직이거나 방향키를 누르면 다시 가리킨다.
func stop_pointing() -> void:
	_keyed = false
	_hovered = NOWHERE
	update()


## 방향키로 가리키던 것은 포커스와 함께 끝난다. 가리킨 것이 그대로면 설명을 다시 그리지 않는다.
## 설명 칸의 버튼이 포커스를 받는 순간에 다시 그리면 누르던 버튼이 사라진다.
func _on_focus_exited() -> void:
	var was_keyed: bool = _keyed and _hovered == NOWHERE
	_keyed = false
	if was_keyed:
		_point_changed()
	else:
		update()


func _point_at(spot: Vector2i) -> void:
	if _hovered == spot:
		return
	_hovered = spot
	if spot != NOWHERE:
		_cursor = spot
	_point_changed()


func _point_changed() -> void:
	update()
	spot_pointed.emit()


## 규칙이나 가리킨 자리가 바뀐 뒤 다시 그린다.
func update() -> void:
	if not is_node_ready():
		return
	for index: int in range(_numbers.size()):
		var open: bool = _is_reachable(index)
		UiType.as_subject(_numbers[index], UiType.VALUE_COLOR if open else UiType.DIM_COLOR)
		_payouts[index].add_theme_color_override("font_color", UiType.LIT_COLOR if open else UiType.DIM_COLOR)
	var jackpot: Dictionary = rules.jackpot
	var usable: bool = _is_jackpot_open()
	_prize_art.texture = ItemCell.icon(rules.loot, jackpot)
	_prize_art.modulate = Color.WHITE if usable else ItemCell.USED_ICON_TINT
	_prize_label.add_theme_color_override("font_color", UiType.LIT_COLOR if usable else UiType.DIM_COLOR)
	queue_redraw()
	_chips.queue_redraw()


func _ready() -> void:
	UiText.keep_words(self)
	update()


## 절대성공 칸을 쓸 수 있는지. 규칙은 굴리는 순간 유니크를 주므로 굴리는 동안에는 아직 열린 것으로 보인다.
func _is_jackpot_open() -> bool:
	return locked or rules.jackpot_blocker().is_empty()


## 살아 있는 아군의 주사위로 나올 수 있는 눈인지.
func _is_reachable(index: int) -> bool:
	return rules.hit_chance(Vector2i(index % ShellClubRules.COLUMNS, index / ShellClubRules.COLUMNS) * 2) > 0.0


func _landed() -> Array[int]:
	var values: Array[int] = []
	if result != null and not locked:
		for thrown: ShellClubRules.Throw in result.throws:
			values.append(thrown.value if thrown.face == CombatChecks.Face.NORMAL else 0)
	return values


func _draw() -> void:
	var covered: Array[int] = []
	if pointed() != NOWHERE:
		covered = ShellClubRules.faces_at(pointed())
	var landed: Array[int] = _landed()
	for index: int in range(ShellClubRules.PAYOUTS.size()):
		var face: int = ShellClubRules.LOWEST_FACE + index
		var frame: String = "button" if _is_reachable(index) else "slot_idle"
		if face in landed:
			frame = "slot_drop"
		elif face in covered:
			frame = "slot_gold"
		draw_style_box(UiFrames.box(frame), _cell_rect(index))
	var usable: bool = _is_jackpot_open()
	var jackpot_hit: bool = result != null and not locked and not result.unique.is_empty()
	draw_style_box(UiFrames.box("slot_drop" if jackpot_hit else "slot_gold" if pointed() == ShellClubRules.JACKPOT
		else "button" if usable else "slot_idle"), _jackpot_rect())


## 올린 조개. 라운드가 끝난 뒤에는 딴 조개를 `+`로, 잃은 조개는 흐리게 남긴다.
func _draw_chips() -> void:
	var shown: Dictionary[Vector2i, int] = rules.stakes if result == null else result.stakes
	for spot: Vector2i in shown:
		var won: int = 0 if result == null or locked else result.returned.get(spot, 0)
		_draw_chip(chip_center(spot), "+%d" % won if won > 0 else str(shown[spot]),
			UiType.GOOD_COLOR if won > 0 else UiType.VALUE_COLOR, 1.0 if result == null or locked or won > 0 else LOST_ALPHA)
	# 비어 있는 절대성공 칸은 몇 개부터 올리는지 흐리게 알린다.
	if not shown.has(ShellClubRules.JACKPOT) and _is_jackpot_open() and pointed() != ShellClubRules.JACKPOT:
		_draw_chip(chip_center(ShellClubRules.JACKPOT), "%d+" % ShellClubRules.JACKPOT_STAKE, UiType.DIM_COLOR, LOST_ALPHA)
	if result == null and pointed() != NOWHERE and not shown.has(pointed()) and rules.stake_blocker(pointed()).is_empty() and not locked:
		_draw_chip(chip_center(pointed()), str(ShellClubRules.JACKPOT_STAKE if pointed() == ShellClubRules.JACKPOT else 1), UiType.VALUE_COLOR, LOST_ALPHA)


func _draw_chip(center: Vector2, text: String, color: Color, alpha: float) -> void:
	var text_width: float = BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x
	var chip: Rect2 = Rect2(Vector2.ZERO, Vector2(CHIP_ICON + text_width + 5.0, 16.0))
	chip.position = (center - chip.size / 2.0).round()
	_chips.draw_rect(chip, Color(CHIP_FILL, alpha))
	_chips.draw_rect(chip.grow(-0.5), Color(CHIP_EDGE, alpha), false, 1.0)
	_chips.draw_texture_rect(CombatUnit.stat_icon("shell"), Rect2(chip.position + Vector2(2, 2), Vector2.ONE * CHIP_ICON), false,
		Color(1, 1, 1, alpha))
	_chips.draw_string(BOLD, chip.position + Vector2(CHIP_ICON + 3.0, 13.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE, Color(color, alpha))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_point_at(spot_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		_point_at(spot_at(event.position))
		if _hovered != NOWHERE:
			_use(_hovered, event.button_index == MOUSE_BUTTON_LEFT)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		_use(_cursor, true)
	elif event.is_action_pressed("ui_text_backspace") or event.is_action_pressed("ui_text_delete"):
		accept_event()
		_use(_cursor, false)
	else:
		for action: String in ["ui_left", "ui_right", "ui_up", "ui_down"]:
			if event.is_action_pressed(action, true):
				_move_cursor(action)
				return


func _use(spot: Vector2i, placing: bool) -> void:
	if not locked:
		spot_used.emit(spot, placing)


## 방향키로 반 칸씩 옮긴다. 판의 끝에서는 받지 않아 포커스가 옆 칸으로 넘어간다.
func _move_cursor(action: String) -> void:
	var step: Vector2i = {"ui_left": Vector2i.LEFT, "ui_right": Vector2i.RIGHT, "ui_up": Vector2i.UP, "ui_down": Vector2i.DOWN}[action]
	var next: Vector2i = _cursor + step
	if _cursor == ShellClubRules.JACKPOT:
		if action != "ui_left":
			return
		next = Vector2i(ShellClubRules.SPOT_LAST, 0)
	elif next.x > ShellClubRules.SPOT_LAST:
		next = ShellClubRules.JACKPOT
	elif not ShellClubRules.is_spot(next):
		return
	accept_event()
	_hovered = NOWHERE
	_keyed = true
	_cursor = next
	_point_changed()
