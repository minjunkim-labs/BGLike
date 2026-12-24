class_name CombatAimTag
extends PanelContainer
## 겨눈 것에 붙는 표. 적은 바로 아래에 명중률을, 상자·바위벽은 바로 위에 남은 내구도를 보인다. 눈이 대상에 가 있을 때 화면 구석을 보지 않아도 된다.
## 대상과 카메라가 움직이면 따라가고, 자리가 없으면 반대쪽으로 간다. 입력은 받지 않는다.

const CHANCE_COLOR: Color = Color("e5a952")
const GOOD_COLOR: Color = Color("4ade80")
const BAD_COLOR: Color = Color("ff8a80")
const REASON_COLOR: Color = Color("9aa3b2")
const EDGE_COLOR: Color = Color("525e75")
const OUTLINE_COLOR: Color = Color("090b0e")
const FACE_COLOR: Color = Color("161a22")
## 표와 적의 발밑, 적의 머리, 물체 꼭대기 사이 간격(논리 px, 적의 머리만 확대 1배의 맵 px).
const TAIL: float = 5.0
const FOOT_GAP: float = 7.0
const TOP_GAP: float = 2.0
const HEAD_GAP: float = 58.0
const SCREEN_MARGIN: float = 6.0
const PANEL_GAP: float = 2.0
## 이유가 많으면 이 폭에서 줄을 바꾼다.
const MAX_TEXT_WIDTH: float = 260.0

## 표가 피하는 고정 패널의 자리를 돌려주는 함수.
var obstacles: Callable
## 물체 이름표가 되도록 덮지 않는 유닛 HP 바의 자리를 돌려주는 함수.
var bars: Callable
## 대상의 발밑과 머리의 화면 자리를 돌려주는 함수. 대상이 사라졌으면 빈 배열이다.
var _ends: Callable
var _prefer_above: bool = false
var _text: RichTextLabel = RichTextLabel.new()
var _above: bool = false
var _tip_x: float = 0.0


func _init() -> void:
	name = "AimTag"
	theme_type_variation = &"HudPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiText.keep_words(_text)
	add_child(_text)
	add_theme_stylebox_override("panel", UiFrames.box("dock", 6, 3))


## 첫 줄은 명중률과 유리·불리, 둘째 줄은 그 이유나 쏠 수 없는 까닭이다.
func show_for(target: CombatUnit, preview: CombatChecks.AttackPreview, detail: String) -> void:
	_ends = _unit_ends.bind(target)
	_prefer_above = false
	var blocked: bool = not preview.valid_target or not preview.blocked_reason.is_empty() or not preview.in_range
	var line: String = tr("명중 %s") % _colored("%d%%" % roundi(preview.chance * 100.0), REASON_COLOR if blocked else CHANCE_COLOR)
	if preview.mode == CombatChecks.RollMode.ADVANTAGE:
		line += "  " + _colored(tr("유리"), GOOD_COLOR)
	elif preview.mode == CombatChecks.RollMode.DISADVANTAGE:
		line += "  " + _colored(tr("불리"), BAD_COLOR)
	elif preview.reasons.size() >= 2:
		line += "  " + _colored(tr("유리/불리 상쇄"), REASON_COLOR)
	if not detail.is_empty():
		line += "\n" + _colored(detail, BAD_COLOR if blocked else REASON_COLOR)
	_show_line(line)


## 상자·바위벽의 남은 내구도. ends는 물체의 발밑과 꼭대기의 화면 자리를 돌려준다. 표시는 바뀔 때마다 새로 만들어져 노드를 붙잡지 않는다.
func show_durability(hit_points: int, max_hit_points: int, ends: Callable) -> void:
	_ends = ends
	_prefer_above = true
	_show_line(tr("내구도 %s") % _colored("%d/%d" % [hit_points, max_hit_points], CHANCE_COLOR))


func _show_line(line: String) -> void:
	if _text.text != line:
		_text.autowrap_mode = TextServer.AUTOWRAP_OFF
		_text.custom_minimum_size.x = 0.0
		_text.text = line
		if _text.get_content_width() > MAX_TEXT_WIDTH:
			_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_text.custom_minimum_size.x = MAX_TEXT_WIDTH
	show()
	_place()


func clear() -> void:
	_ends = Callable()
	hide()


func _colored(text: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), text]


func _process(_delta: float) -> void:
	if visible:
		_place()


func _place() -> void:
	var ends: PackedVector2Array = _ends.call() if _ends.is_valid() else PackedVector2Array()
	if ends.is_empty():
		clear()
		return
	reset_size()
	var view: Vector2 = get_viewport_rect().size
	_above = _prefer_above
	var tip: Vector2 = _tip(ends)
	var rect: Rect2 = _rect_beside(tip, view)
	if (rect.position.y < SCREEN_MARGIN if _above else rect.end.y > view.y - SCREEN_MARGIN) or _hits(rect):
		_above = not _above
		tip = _tip(ends)
		rect = _rect_beside(tip, view)
	elif _covers_bar(rect):
		_above = not _above
		var other: Rect2 = _rect_beside(_tip(ends), view)
		if other.end.y > view.y - SCREEN_MARGIN or _hits(other) or _covers_bar(other):
			_above = not _above
		else:
			tip = _tip(ends)
			rect = other
	rect.position.y = clampf(rect.position.y, SCREEN_MARGIN, view.y - size.y - SCREEN_MARGIN)
	# 적이 화면 위쪽 끝에 있으면 위아래 모두 패널에 걸린다. 그때는 위 패널 바로 아래로 내린다.
	if _hits(rect):
		for panel: Rect2 in obstacles.call() as Array[Rect2]:
			if panel.get_center().y < view.y * 0.5 and panel.intersects(rect):
				rect.position.y = panel.end.y + PANEL_GAP
		# 적보다 아래로 내려갔으면 꼬리는 다시 위를 가리킨다.
		_above = rect.position.y < tip.y
	global_position = rect.position.round()
	var tip_x: float = clampf(roundf(tip.x) - global_position.x, TAIL + 3.0, size.x - TAIL - 3.0)
	if tip_x != _tip_x:
		_tip_x = tip_x
	queue_redraw()


func _unit_ends(unit: CombatUnit) -> PackedVector2Array:
	if not is_instance_valid(unit) or not unit.is_visible_in_tree():
		return []
	var canvas: Transform2D = unit.get_global_transform_with_canvas()
	return [canvas * Vector2(0, unit.floor_offset_y), canvas * Vector2(0, unit.floor_offset_y - HEAD_GAP)]


## 꼬리 끝. 적의 머리 자리에는 간격이 이미 들어 있다.
func _tip(ends: PackedVector2Array) -> Vector2:
	return ends[0] + Vector2(0, FOOT_GAP) if not _above else ends[1] - Vector2(0, TOP_GAP if _prefer_above else 0.0)


func _rect_beside(tip: Vector2, view: Vector2) -> Rect2:
	return _rect_at(tip.x, tip.y - TAIL - size.y if _above else tip.y + TAIL, view)


func _rect_at(center_x: float, top: float, view: Vector2) -> Rect2:
	var x: float = clampf(center_x - size.x * 0.5, SCREEN_MARGIN, maxf(view.x - size.x - SCREEN_MARGIN, SCREEN_MARGIN))
	return Rect2(Vector2(x, top), size)


func _hits(rect: Rect2) -> bool:
	return obstacles.is_valid() and (obstacles.call() as Array[Rect2]).any(
		func(panel: Rect2) -> bool: return panel.intersects(rect))


func _covers_bar(rect: Rect2) -> bool:
	return bars.is_valid() and (bars.call() as Array[Rect2]).any(
		func(bar: Rect2) -> bool: return bar.intersects(rect))


## 표에서 적 쪽으로 난 꼬리. 판 테두리 1px과 겹쳐 이어진다.
func _draw() -> void:
	var edge: float = size.y if _above else 0.0
	var way: float = 1.0 if _above else -1.0
	for step: int in range(int(TAIL) + 2):
		var half: float = TAIL - float(step) + 1.0
		var y: float = edge + way * (float(step) - 2.0) - (1.0 if _above else 0.0)
		draw_rect(Rect2(_tip_x - half, y, half * 2.0 + 1.0, 1.0), OUTLINE_COLOR)
		if half >= 1.0:
			draw_rect(Rect2(_tip_x - half + 1.0, y, half * 2.0 - 1.0, 1.0), EDGE_COLOR)
		if half >= 2.0:
			draw_rect(Rect2(_tip_x - half + 2.0, y, half * 2.0 - 3.0, 1.0), FACE_COLOR)
