class_name TutorialOverlay
extends Control
## 튜토리얼이 화면에 그리는 것(#1095): 어두운 막, 누를 곳의 밝은 구멍, 이번 턴의 칸이 붙은 안내 창과 `건너뛰기`.
## `건너뛰기` 버튼 말고는 입력을 받지 않아 막 아래의 맵과 버튼을 그대로 누를 수 있다.

signal skip_requested
## 화면 안내의 `다음`이나 `확인`을 눌렀다.
signal next_requested

const DIM_COLOR: Color = Color(Color("090b0e"), 0.5)
const GOLD_COLOR: Color = Color("e5a952")
const TEXT_COLOR: Color = Color("f2e9d8")
## 까닭을 적은 둘째 줄.
const REASON_COLOR: Color = Color("9aa3b2")
const FRAME_WIDTH: float = 2.0
## 화면 가운데에서 잰 안내 창의 가운데와 오른쪽 끝 한계(논리 px). 턴 순서 띠와 같은 축이고 유닛 카드 앞에서 멈춘다.
const PANEL_CENTER: float = -12.0
const PANEL_RIGHT_LIMIT: float = 114.0
const PANEL_TOP: float = 54.0
const STEP_PANEL_WIDTH: float = 216.0
## 화면 안내 창의 가장 좁은 폭, 짚은 곳과의 간격, 화살표가 들 자리, 화면 가장자리 여백(논리 px).
const GUIDE_WIDTH: float = 176.0
const GUIDE_GAP: float = 6.0
const POINTER_ROOM: float = 12.0
const GUIDE_MARGIN: float = 6.0
## 화살표가 1px 오르내리는 간격(초).
const POINTER_STEP_TIME: float = 0.4


## 밝힐 곳 하나. 화면 논리 px 좌표다.
class Spot extends RefCounted:
	var rect: Rect2
	## 참이면 rect에 꽉 차는 칸 마름모, 거짓이면 사각형이다.
	var diamond: bool = false
	## 금색 테두리와 화살표를 붙일 눌러야 할 곳인지.
	var pressed_here: bool = false
	## 누를 곳 위에 화살표를 띄울지. 읽기만 할 곳은 테두리만 두른다.
	var arrow: bool = true
	## 화살표를 rect보다 더 올릴 높이. 스킬 버튼 위의 자원 이름표를 가리지 않는다.
	var arrow_rise: float = 0.0
	## 막 위에 다시 그릴 그림(유닛·오브젝트의 `Sprite`). 앞 건물에 가린 상자도 온전히 보인다.
	var art: Node2D

	func same_as(other: Spot) -> bool:
		return rect == other.rect and diamond == other.diamond and pressed_here == other.pressed_here \
			and arrow == other.arrow and arrow_rise == other.arrow_rise and art == other.art

	## 화면 가로줄 y에서 밝힐 x 구간. 없으면 길이가 0이다.
	func span_at(y: int) -> Vector2i:
		if y < rect.position.y or y >= rect.end.y:
			return Vector2i.ZERO
		if not diamond:
			return Vector2i(int(rect.position.x), int(rect.end.x))
		var half: Vector2 = rect.size / 2.0
		var reach: float = half.x * (1.0 - absf(y + 0.5 - rect.get_center().y) / half.y)
		return Vector2i(roundi(rect.get_center().x - reach), roundi(rect.get_center().x + reach))


## 이번 턴에 쓸 수 있는 것 하나. 자원 기호와 색은 스킬 바의 것을 그대로 쓴다.
class Chip extends RefCounted:
	var label: String
	## CombatTurnHud.RESOURCE_COLORS의 순서. 이동은 자원 기호가 없어 MOVE_CHIP이다.
	var resource: int
	var left: bool
	## 지금 단계가 쓰는 칸인지.
	var current: bool

	func _init(chip_label: String, chip_resource: int, has_left: bool, is_current: bool) -> void:
		label = chip_label
		resource = chip_resource
		left = has_left
		current = is_current


## 안내 창 위의 칸들. 다 쓴 칸은 기호 속이 비고 글자가 흐려진다.
class ChipRow extends Control:
	const HEIGHT: float = 15.0
	const PAD: float = 3.0
	const GAP: float = 6.0
	const SYMBOL_SPACE: float = 12.0
	const ICON_SPACE: float = 14.0
	const MOVE_COLOR: Color = Color("5cc8ff")
	const IDLE_COLOR: Color = Color("9aa3b2")
	const SPENT_COLOR: Color = Color("6e7787")
	var chips: Array[Chip] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func show_chips(next: Array[Chip]) -> void:
		chips = next
		visible = not chips.is_empty()
		var width: float = 0.0
		for chip: Chip in chips:
			width += _chip_width(chip) + GAP
		custom_minimum_size = Vector2(width, HEIGHT)
		queue_redraw()

	func _chip_width(chip: Chip) -> float:
		return (PAD * 2.0 + (ICON_SPACE if chip.resource == MOVE_CHIP else SYMBOL_SPACE)
			+ ceilf(get_theme_font("font", "Label").get_string_size(chip.label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x))

	func _font_size() -> int:
		return get_theme_font_size("font_size", "Label")

	func _draw() -> void:
		var font: Font = get_theme_font("font", "Label")
		var x: float = 0.0
		for chip: Chip in chips:
			var width: float = _chip_width(chip)
			var color: Color = MOVE_COLOR if chip.resource == MOVE_CHIP else CombatTurnHud.RESOURCE_COLORS[chip.resource]
			if chip.current:
				draw_rect(Rect2(x, 0.0, width, HEIGHT), Color(color, 0.22))
				draw_rect(Rect2(x + 0.5, 0.5, width - 1.0, HEIGHT - 1.0), color, false, 1.0)
			var text_x: float = x + PAD
			if chip.resource == MOVE_CHIP:
				draw_texture_rect(CombatUnit.stat_icon("movement"), Rect2(text_x, 1.0, 12.0, 12.0), false,
					Color.WHITE if chip.left else Color(1.0, 1.0, 1.0, 0.4))
				text_x += ICON_SPACE
			else:
				CombatTurnHud.DockGroupHeader.draw_symbol(self, chip.resource, chip.left, Vector2(text_x, 3.0), color if chip.left else CombatTurnHud.DockGroupHeader.SPENT_COLOR)
				text_x += SYMBOL_SPACE
			draw_string(font, Vector2(text_x, 12.0), chip.label, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(),
				TEXT_COLOR if chip.current else (IDLE_COLOR if chip.left else SPENT_COLOR))
			x += width + GAP


const MOVE_CHIP: int = -1

var panel: PanelContainer = PanelContainer.new()
var title: Label = Label.new()
var chip_row: ChipRow = ChipRow.new()
## 할 일 한 줄과 그 까닭 한 줄.
var text: Label = Label.new()
var reason: Label = Label.new()
var skip_button: Button = Button.new()
## 화면 안내의 아랫줄: 몇 번째인지, `건너뛰기`, `다음`.
var footer: HBoxContainer = HBoxContainer.new()
var progress: Label
var guide_skip_button: Button = Button.new()
var next_button: Button = Button.new()
var _header: HBoxContainer = HBoxContainer.new()
var _spots: Array[Spot] = []
var _ghosts: Array[Sprite2D] = []
var _pointer: Control = Control.new()
var _pointer_time: float = 0.0
var _panel_top: float = PANEL_TOP
var _dimmed: bool = true


func _init() -> void:
	name = "Tutorial"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.visible = false
	_pointer.draw.connect(_draw_pointer)
	add_child(_pointer)
	panel.name = "Panel"
	panel.theme_type_variation = &"HudPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 1)
	panel.add_child(margin)
	margin.add_child(box)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_header)
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiType.as_subject(title)
	_header.add_child(title)
	chip_row.name = "Chips"
	chip_row.visible = false
	_header.add_child(chip_row)
	skip_button.name = "Skip"
	skip_button.text = TutorialContent.SKIP
	# 스킬 바의 방향키 이동에 끼어들지 않게 마우스로만 누른다. 맵 조작에도 마우스가 필요하다.
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.pressed.connect(func() -> void: skip_requested.emit())
	_header.add_child(skip_button)
	text.name = "Text"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text)
	reason.name = "Reason"
	reason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reason.add_theme_color_override("font_color", REASON_COLOR)
	box.add_child(reason)
	_build_footer(box)


func _build_footer(box: VBoxContainer) -> void:
	footer.name = "Footer"
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.visible = false
	footer.add_theme_constant_override("separation", 6)
	progress = UiType.note("")
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(progress)
	guide_skip_button.name = "GuideSkip"
	guide_skip_button.text = TutorialContent.SKIP
	guide_skip_button.pressed.connect(func() -> void: skip_requested.emit())
	footer.add_child(guide_skip_button)
	next_button.name = "GuideNext"
	next_button.custom_minimum_size.x = 48.0
	next_button.pressed.connect(func() -> void: next_requested.emit())
	footer.add_child(next_button)
	box.add_child(footer)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for button: Button in [skip_button, guide_skip_button, next_button]:
		UiFrames.paint_button(button, "button", 6, 2)
	resized.connect(_place_panel)


## 단계 안내. 윗줄에 제목이나 이번 턴의 칸들과 `건너뛰기`가 붙고, 밝힐 곳을 뺀 화면을 어둡게 한다.
func show_step(heading: String, chips: Array[Chip], message: String) -> void:
	title.text = heading
	title.visible = not heading.is_empty()
	chip_row.show_chips(chips)
	skip_button.visible = true
	_header.visible = true
	_set_dimmed(true)
	_show_panel(message, STEP_PANEL_WIDTH, PANEL_TOP)


## 화면을 어둡게 하지 않는 안내. top은 창의 위 끝이고, marks는 테두리만 두를 곳이다.
func show_hint(message: String, top: float = PANEL_TOP, marks: Array[Spot] = []) -> void:
	title.visible = false
	skip_button.visible = false
	_header.visible = false
	_set_dimmed(false)
	set_spots(marks)
	_show_panel(message, 0.0, top)


## 화면 안내. 짚은 곳만 밝히고 그 바로 아래(모자라면 위)에 창을 둔다. 창 안의 버튼은 키보드와 컨트롤러로도 누른다.
func show_guide(message: String, step: int, count: int, spot: Spot) -> void:
	title.visible = false
	_header.visible = false
	footer.visible = true
	progress.text = "%d/%d" % [step, count]
	var last: bool = step == count
	guide_skip_button.visible = not last
	next_button.text = TutorialContent.DONE if last else TutorialContent.NEXT
	# 창에 가린 버튼이 창을 뚫고 눌리지 않게 한다.
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_dimmed(true)
	set_spots([spot])
	_show_panel(message, GUIDE_WIDTH, PANEL_TOP)


## 밝힌 자리가 그대로여도 막을 다시 그린다.
func _set_dimmed(dimmed: bool) -> void:
	if _dimmed != dimmed:
		_dimmed = dimmed
		queue_redraw()


func hide_all() -> void:
	panel.visible = false
	set_spots([])


func _show_panel(message: String, width: float, top: float) -> void:
	set_message(message)
	panel.custom_minimum_size.x = width
	panel.visible = true
	panel.reset_size()
	_panel_top = top
	_place_panel()


## 줄바꿈 앞은 할 일, 뒤는 까닭이다.
func set_message(message: String) -> void:
	text.text = message.get_slice("\n", 0)
	reason.text = message.get_slice("\n", 1) if "\n" in message else ""
	reason.visible = not reason.text.is_empty()


## 지금 보이는 문구. 안내가 없으면 빈 문자열이다.
func message() -> String:
	if not panel.visible:
		return ""
	return text.text + "\n" + reason.text if reason.visible else text.text


## 창 크기가 바뀌면 화면 가운데를 따라 옮긴다.
func _place_panel() -> void:
	if footer.visible:
		if not _spots.is_empty():
			_place_beside(_spots[0].rect)
		return
	var right: float = minf(PANEL_CENTER + panel.size.x / 2.0, PANEL_RIGHT_LIMIT)
	panel.position = Vector2(size.x / 2.0 + right - panel.size.x, _panel_top).round()


## 짚은 곳의 아래에 두고, 자리가 없으면 화살표 위, 그래도 없으면 짚은 곳 안의 아래쪽에 겹쳐 둔다. 화면 밖으로 나가지 않는다.
func _place_beside(target: Rect2) -> void:
	var limit: Vector2 = size - panel.size - Vector2.ONE * GUIDE_MARGIN
	var at: Vector2 = Vector2(target.get_center().x - panel.size.x / 2.0, target.end.y + GUIDE_GAP)
	if at.y > limit.y:
		at.y = target.position.y - POINTER_ROOM - GUIDE_GAP - panel.size.y
	if at.y < GUIDE_MARGIN:
		at.y = limit.y
	panel.position = at.clamp(Vector2.ONE * GUIDE_MARGIN, limit.max(Vector2.ONE * GUIDE_MARGIN)).round()


func spots() -> Array[Spot]:
	return _spots


## 밝힐 곳을 바꾼다. 비면 막을 걷는다. 매 프레임 불러도 바뀐 때만 다시 그린다.
func set_spots(next: Array[Spot]) -> void:
	var changed: bool = next.size() != _spots.size()
	for index: int in range(next.size()):
		changed = changed or not next[index].same_as(_spots[index])
	_spots = next
	_sync_ghosts()
	if not changed:
		return
	queue_redraw()
	if footer.visible:
		_place_panel()
	_pointer.visible = false
	for spot: Spot in _spots:
		if spot.pressed_here and spot.arrow:
			var top: float = spot.rect.position.y
			if spot.art != null:
				# 칸보다 키 큰 그림은 그림 위에 화살표를 둔다.
				top = minf(top, spot.rect.end.y - spot.rect.size.x)
			_pointer.position = Vector2(spot.rect.get_center().x, top - spot.arrow_rise - 3.0).round()
			_pointer.visible = true


func _process(delta: float) -> void:
	if not _pointer.visible:
		return
	_pointer_time = fmod(_pointer_time + delta / maxf(Engine.time_scale, 0.01), POINTER_STEP_TIME * 2.0)
	_pointer.pivot_offset = Vector2.ZERO
	var lifted: bool = _pointer_time >= POINTER_STEP_TIME
	if _pointer.get_meta(&"lifted", false) != lifted:
		_pointer.set_meta(&"lifted", lifted)
		_pointer.queue_redraw()


func _sync_ghosts() -> void:
	var count: int = 0
	for spot: Spot in _spots:
		if not is_instance_valid(spot.art):
			continue
		if count == _ghosts.size():
			var created: Sprite2D = Sprite2D.new()
			add_child(created)
			move_child(created, _pointer.get_index())
			_ghosts.append(created)
		var ghost: Sprite2D = _ghosts[count]
		count += 1
		var animated: AnimatedSprite2D = spot.art as AnimatedSprite2D
		var still: Sprite2D = spot.art as Sprite2D
		if animated != null:
			ghost.texture = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)
			ghost.offset = animated.offset
			ghost.centered = animated.centered
		else:
			ghost.texture = still.texture
			ghost.offset = still.offset
			ghost.centered = still.centered
		ghost.material = spot.art.material
		ghost.transform = get_global_transform_with_canvas().affine_inverse() * spot.art.get_global_transform_with_canvas()
		ghost.visible = true
	for index: int in range(count, _ghosts.size()):
		_ghosts[index].visible = false


func _draw() -> void:
	if _spots.is_empty():
		return
	var area: Vector2i = Vector2i(size.ceil())
	if not _dimmed:
		_draw_frames()
		return
	var from_y: int = 0
	var gaps: Array[Vector2i] = _gaps_at(0)
	# 같은 구간이 이어지는 줄은 한 사각형으로 그린다. 마름모 가장자리는 1 논리 px 계단이다.
	for y: int in range(1, area.y + 1):
		# 마지막 줄 다음(y == area.y)은 어느 구멍에도 들지 않으므로 남은 줄을 그리고 끝난다.
		var next: Array[Vector2i] = _gaps_at(y)
		if y < area.y and next == gaps:
			continue
		var x: int = 0
		for gap: Vector2i in gaps:
			if gap.x > x:
				draw_rect(Rect2(x, from_y, gap.x - x, y - from_y), DIM_COLOR)
			x = maxi(x, gap.y)
		if x < area.x:
			draw_rect(Rect2(x, from_y, area.x - x, y - from_y), DIM_COLOR)
		from_y = y
		gaps = next
	_draw_frames()


## 눌러야 할 곳과 봐야 할 곳의 금색 테두리.
func _draw_frames() -> void:
	for spot: Spot in _spots:
		if not spot.pressed_here:
			continue
		if spot.diamond:
			var center: Vector2 = spot.rect.get_center()
			draw_polyline(PackedVector2Array([
				Vector2(center.x, spot.rect.position.y), Vector2(spot.rect.end.x, center.y),
				Vector2(center.x, spot.rect.end.y), Vector2(spot.rect.position.x, center.y),
				Vector2(center.x, spot.rect.position.y), Vector2(spot.rect.end.x, center.y)]), GOLD_COLOR, FRAME_WIDTH)
		else:
			draw_rect(spot.rect, GOLD_COLOR, false, FRAME_WIDTH)


## 가로줄 y에서 어둡게 하지 않을 구간. 왼쪽부터 정렬한다.
func _gaps_at(y: int) -> Array[Vector2i]:
	var gaps: Array[Vector2i] = []
	for spot: Spot in _spots:
		var span: Vector2i = spot.span_at(y)
		if span.y > span.x:
			gaps.append(span)
	gaps.sort()
	return gaps


## 아래를 가리키는 도트 화살표. 끝이 원점이다.
func _draw_pointer() -> void:
	var lift: float = -1.0 if _pointer.get_meta(&"lifted", false) else 0.0
	for row: int in range(6):
		_pointer.draw_rect(Rect2(-row - 2, lift - row - 2, row * 2 + 4, 3), Color("090b0e"))
	for row: int in range(6):
		_pointer.draw_rect(Rect2(-row - 1, lift - row - 1, row * 2 + 2, 1), GOLD_COLOR)
