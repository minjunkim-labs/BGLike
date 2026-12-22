class_name TutorialOverlay
extends Control
## 튜토리얼이 화면에 그리는 것(#1095): 어두운 막, 누를 곳의 밝은 구멍, 안내 창과 `건너뛰기`.
## `건너뛰기` 버튼 말고는 입력을 받지 않아 막 아래의 맵과 버튼을 그대로 누를 수 있다.

signal skip_requested

const DIM_COLOR: Color = Color(0.02, 0.025, 0.035, 0.5)
const GOLD_COLOR: Color = Color("e5a952")
const TEXT_COLOR: Color = Color("f2e9d8")
const FRAME_WIDTH: float = 2.0
## 화면 가운데에서 잰 안내 창의 가운데와 오른쪽 끝 한계(논리 px). 턴 순서 띠와 같은 축이고 유닛 카드 앞에서 멈춘다.
const PANEL_CENTER: float = -12.0
const PANEL_RIGHT_LIMIT: float = 114.0
const PANEL_TOP: float = 54.0
const STEP_PANEL_WIDTH: float = 216.0
## 화살표가 1px 오르내리는 간격(초).
const POINTER_STEP_TIME: float = 0.4


## 밝힐 곳 하나. 화면 논리 px 좌표다.
class Spot extends RefCounted:
	var rect: Rect2
	## 참이면 rect에 꽉 차는 칸 마름모, 거짓이면 사각형이다.
	var diamond: bool = false
	## 금색 테두리와 화살표를 붙일 눌러야 할 곳인지.
	var pressed_here: bool = false
	## 막 위에 다시 그릴 그림(유닛·오브젝트의 `Sprite`). 앞 건물에 가린 상자도 온전히 보인다.
	var art: Node2D

	func same_as(other: Spot) -> bool:
		return rect == other.rect and diamond == other.diamond and pressed_here == other.pressed_here and art == other.art

	## 화면 가로줄 y에서 밝힐 x 구간. 없으면 길이가 0이다.
	func span_at(y: int) -> Vector2i:
		if y < rect.position.y or y >= rect.end.y:
			return Vector2i.ZERO
		if not diamond:
			return Vector2i(int(rect.position.x), int(rect.end.x))
		var half: Vector2 = rect.size / 2.0
		var reach: float = half.x * (1.0 - absf(y + 0.5 - rect.get_center().y) / half.y)
		return Vector2i(roundi(rect.get_center().x - reach), roundi(rect.get_center().x + reach))


var panel: PanelContainer = PanelContainer.new()
var title: Label = Label.new()
var text: Label = Label.new()
var skip_button: Button = Button.new()
var _header: HBoxContainer = HBoxContainer.new()
var _spots: Array[Spot] = []
var _ghosts: Array[Sprite2D] = []
var _pointer: Control = Control.new()
var _pointer_time: float = 0.0
var _panel_top: float = PANEL_TOP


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
	title.add_theme_color_override("font_color", GOLD_COLOR)
	_header.add_child(title)
	skip_button.name = "Skip"
	skip_button.text = TutorialContent.SKIP
	# 스킬 바의 방향키 이동에 끼어들지 않게 마우스로만 누른다. 맵 조작에도 마우스가 필요하다.
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.pressed.connect(func() -> void: skip_requested.emit())
	_header.add_child(skip_button)
	text.name = "Text"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiFrames.paint_button(skip_button, "button", 6, 2)
	resized.connect(_place_panel)


## 단계 안내. 제목 줄에 진행 번호와 `건너뛰기`가 붙는다.
func show_step(heading: String, message: String) -> void:
	title.text = heading
	_header.visible = true
	_show_panel(message, STEP_PANEL_WIDTH, PANEL_TOP, TEXT_COLOR)


## 화면을 어둡게 하지 않는 한 줄 안내. top은 창의 위 끝이다.
func show_hint(message: String, top: float = PANEL_TOP) -> void:
	_header.visible = false
	set_spots([])
	_show_panel(message, 0.0, top, GOLD_COLOR)


func hide_all() -> void:
	panel.visible = false
	set_spots([])


func _show_panel(message: String, width: float, top: float, color: Color) -> void:
	text.text = message
	text.add_theme_color_override("font_color", color)
	panel.custom_minimum_size.x = width
	panel.visible = true
	panel.reset_size()
	_panel_top = top
	_place_panel()


## 창 크기가 바뀌면 화면 가운데를 따라 옮긴다.
func _place_panel() -> void:
	var right: float = minf(PANEL_CENTER + panel.size.x / 2.0, PANEL_RIGHT_LIMIT)
	panel.position = Vector2(size.x / 2.0 + right - panel.size.x, _panel_top).round()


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
	_pointer.visible = false
	for spot: Spot in _spots:
		if spot.pressed_here:
			var top: float = spot.rect.position.y
			if spot.art != null:
				# 칸보다 키 큰 그림은 그림 위에 화살표를 둔다.
				top = minf(top, spot.rect.end.y - spot.rect.size.x)
			_pointer.position = Vector2(spot.rect.get_center().x, top - 3.0).round()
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
