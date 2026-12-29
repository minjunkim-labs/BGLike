class_name CombatAimTag
extends PanelContainer
## 겨눈 것에 붙는 표. 적은 바로 아래에 명중률과 그 까닭을, 상자·바위벽은 바로 위에 남은 내구도를 보인다. 눈이 대상에 가 있을 때 화면 구석을 보지 않아도 된다.
## 대상과 카메라가 움직이면 따라가고, 자리가 없으면 반대쪽으로 간다. 입력은 받지 않는다.

const CHANCE_COLOR: Color = Color("e5a952")
const GOOD_COLOR: Color = Color("4ade80")
const BAD_COLOR: Color = Color("ff8a80")
const REASON_COLOR: Color = Color("9aa3b2")
const EDGE_COLOR: Color = Color("525e75")
const OUTLINE_COLOR: Color = Color("090b0e")
const FACE_COLOR: Color = Color("161a22")
## 표와 적의 발밑, 머리 위 표시(HP 바·상태 아이콘), 물체 꼭대기 사이 간격(논리 px).
const TAIL: float = 5.0
const FOOT_GAP: float = 7.0
const TOP_GAP: float = 2.0
const SCREEN_MARGIN: float = 6.0
const PANEL_GAP: float = 2.0
## 이유가 많으면 이 폭에서 줄을 바꾼다.
const MAX_TEXT_WIDTH: float = 260.0
const ICON_SIZE: float = 12.0

## 표가 피하는 고정 패널의 자리를 돌려주는 함수.
var obstacles: Callable
## 물체 이름표가 되도록 덮지 않는 유닛 HP 바의 자리를 돌려주는 함수.
var bars: Callable
## 대상의 발밑과 머리의 화면 자리를 돌려주는 함수. 대상이 사라졌으면 빈 배열이다.
var _ends: Callable
var _prefer_above: bool = false
## 여러 적에 붙는 작은 표. 위 패널에 걸리면 발밑으로 가지 않고 그 패널 바로 아래로만 내려와, 앞에 선 적을 덮지 않는다.
var _compact: bool = false
var _text: RichTextLabel = RichTextLabel.new()
var _rows: VBoxContainer = VBoxContainer.new()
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
	_rows.add_theme_constant_override("separation", 2)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)
	add_theme_stylebox_override("panel", UiFrames.box("dock", 6, 3))


## 명중률과 그 까닭. 첫 줄은 확률과 유리·불리, 그 아래는 주사위의 면마다 맞는지를 켠 띠, 굴림과 넘겨야 할 AC,
## 유리·불리의 요인이다. 굴릴 수 없으면 detail(쏠 수 없는 까닭)만 보인다.
func show_for(target: CombatUnit, preview: CombatChecks.AttackPreview, detail: String) -> void:
	_ends = _unit_ends.bind(target)
	_prefer_above = false
	_compact = false
	if preview.is_blocked():
		_show_rows([UiType.row([UiType.value(tr("명중 %s") % "0%")])] + ([_reason(detail)] if not detail.is_empty() else []))
		return
	var rows: Array[Control] = [_chance_row(preview)]
	if preview.sides > 0:
		rows.append(CombatFaceStrip.new(preview.faces, 1 if preview.mode == CombatChecks.RollMode.NORMAL else 2))
		rows.append(_roll_row(preview))
	for factor: String in preview.factors.advantages:
		rows.append(_factor(factor, true))
	for factor: String in preview.factors.disadvantages:
		rows.append(_factor(factor, false))
	_show_rows(rows)


## 여러 적을 한꺼번에 겨눌 때 적마다 붙는 작은 표. 확률과 유리·불리 표시만 보인다. 붙어 선 앞쪽 적의 몸을 덮지 않게 HP 바 위에 둔다.
func show_chance(target: CombatUnit, preview: CombatChecks.AttackPreview) -> void:
	_ends = _unit_ends.bind(target)
	_prefer_above = true
	_compact = true
	var items: Array[Control] = [_colored_value("%d%%" % roundi(preview.chance * 100.0), CHANCE_COLOR)]
	if preview.mode != CombatChecks.RollMode.NORMAL:
		items.append(_arrow(preview.mode == CombatChecks.RollMode.ADVANTAGE))
	_show_rows([UiType.row(items, 3)])


## 표에 보이는 글. 줄마다 한 줄이다.
func shown_text() -> String:
	if _text.visible:
		return _text.get_parsed_text()
	var lines: PackedStringArray = []
	for line: Node in _rows.get_children():
		var words: PackedStringArray = []
		for label: Node in ([line] if line is Label else line.find_children("*", "Label", true, false)):
			words.append((label as Label).text)
		if not words.is_empty():
			lines.append(" ".join(words))
	return "\n".join(lines)


func _chance_row(preview: CombatChecks.AttackPreview) -> HBoxContainer:
	var chance: Label = UiType.subject("%d%%" % roundi(preview.chance * 100.0))
	var name_label: Label = UiType.body(tr("명중"))
	name_label.add_theme_color_override("font_color", REASON_COLOR)
	var items: Array[Control] = [name_label, chance]
	if preview.mode == CombatChecks.RollMode.ADVANTAGE:
		items.append(_colored_value(tr("유리 ▲ 높은 값"), GOOD_COLOR))
	elif preview.mode == CombatChecks.RollMode.DISADVANTAGE:
		items.append(_colored_value(tr("불리 ▼ 낮은 값"), BAD_COLOR))
	return UiType.row(items, 5)


## `(능력치 그림) 굴림 6~24  (방패 그림) AC 7 이상`. 더하는 수까지 넣어 실제로 나올 수 있는 값을 적어, 넘겨야 할 AC와 바로 견준다.
func _roll_row(preview: CombatChecks.AttackPreview) -> HBoxContainer:
	var need: HBoxContainer = UiType.row([UiType.icon(CombatUnit.stat_icon("ac"), ICON_SIZE),
		UiType.body(tr("AC %d 이상") % preview.armor_class)], 3)
	return UiType.row([UiType.row([UiType.icon(CombatUnit.ability_icon(preview.ability), ICON_SIZE), UiType.body(tr("굴림")),
		UiType.value("%d~%d" % [preview.lowest, preview.highest])], 3), need], 7)


func _factor(factor: String, good: bool) -> HBoxContainer:
	var label: Label = UiType.body(factor)
	label.add_theme_color_override("font_color", GOOD_COLOR if good else BAD_COLOR)
	return UiType.row([_arrow(good), label], 3)


static func _arrow(good: bool) -> UiType.Glyph:
	return UiType.Glyph.new("up" if good else "down", GOOD_COLOR if good else BAD_COLOR)


static func _colored_value(text: String, color: Color) -> Label:
	var label: Label = UiType.value(text)
	label.add_theme_color_override("font_color", color)
	return label


func _reason(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", BAD_COLOR)
	if label.get_combined_minimum_size().x > MAX_TEXT_WIDTH:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = MAX_TEXT_WIDTH
	return label


func _show_rows(rows: Array) -> void:
	for child: Node in _rows.get_children():
		child.free()
	for line: Control in rows:
		_rows.add_child(line)
	_text.hide()
	_rows.show()
	show()
	_place()


## 상자·바위벽의 남은 내구도. ends는 물체의 발밑과 꼭대기의 화면 자리를 돌려준다. 표시는 바뀔 때마다 새로 만들어져 노드를 붙잡지 않는다.
func show_durability(hit_points: int, max_hit_points: int, ends: Callable) -> void:
	_ends = ends
	_prefer_above = true
	_compact = false
	_show_line(tr("내구도 %s") % _colored("%d/%d" % [hit_points, max_hit_points], CHANCE_COLOR))


func _show_line(line: String) -> void:
	_rows.hide()
	_text.show()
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
	if not _compact and ((rect.position.y < SCREEN_MARGIN if _above else rect.end.y > view.y - SCREEN_MARGIN) or _hits(rect)):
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
	# 적이 화면 위쪽 끝에 있으면 위아래 모두 패널에 걸린다. 그때와 작은 표는 위 패널 바로 아래로 내린다.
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
	var foot: Vector2 = canvas * Vector2(0, unit.floor_offset_y)
	return [foot, Vector2(foot.x, unit.overhead_screen_rect().position.y)]


## 꼬리 끝.
func _tip(ends: PackedVector2Array) -> Vector2:
	return ends[0] + Vector2(0, FOOT_GAP) if not _above else ends[1] - Vector2(0, TOP_GAP)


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
