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
## 절대실패면과 절대성공면 그림의 몸 색. 굴림 연출의 파편·글자와 같다.
const FAILURE_FACE_COLOR: Color = Color("7a4a94")
const SUCCESS_FACE_COLOR: Color = Color("f4cf69")
## 표와 적의 발밑, 머리 위 표시(HP 바·상태 아이콘), 물체 꼭대기 사이 간격(논리 px).
const TAIL: float = 5.0
const FOOT_GAP: float = 7.0
const TOP_GAP: float = 2.0
const SCREEN_MARGIN: float = 6.0
const PANEL_GAP: float = 2.0
## 이유가 많으면 이 폭에서 줄을 바꾼다.
const MAX_TEXT_WIDTH: float = 260.0
const ICON_SIZE: float = 12.0
## 겨눈 유닛의 몸 폭의 반과, 적의 옆에서 빈 자리를 찾을 때 위아래로 옮겨 보는 간격과 횟수.
const BODY_HALF: float = 12.0
const SIDE_STEP: float = 8.0
const SIDE_TRIES: int = 16
const CLEAR_STEPS: int = 12

## 표가 피하는 고정 패널의 자리를 돌려주는 함수.
var obstacles: Callable
## 물체 이름표가 되도록 덮지 않는 유닛 HP 바의 자리를 돌려주는 함수.
var bars: Callable
## 되도록 덮지 않을 줄의 두 끝(화면 자리)을 돌려주는 함수. 공격하는 유닛의 HP 바에서 발밑까지다. 없으면 빈 배열이다.
var keep_clear: Callable
## 겹치지 않고 비켜설 다른 작은 표. 한 줄로 붙어 선 유닛의 표가 서로를 덮지 않게, 먼저 놓은 표 위로 올라간다.
var placed: Array[CombatAimTag] = []
## 대상의 발밑과 머리의 화면 자리를 돌려주는 함수. 대상이 사라졌으면 빈 배열이다.
var _ends: Callable
var _prefer_above: bool = false
## 여러 적에 붙는 작은 표. 위 패널에 걸리면 발밑으로 가지 않고 그 패널 바로 아래로만 내려와, 앞에 선 적을 덮지 않는다.
var _compact: bool = false
var _text: RichTextLabel = RichTextLabel.new()
var _rows: VBoxContainer = VBoxContainer.new()
var _above: bool = false
## 위아래에 자리가 없어 적의 옆에 둔 상태. 꼬리는 그리지 않는다.
var _beside: bool = false
## 지금 보이는 명중률. 다른 글을 보이거나 여러 적에 붙은 작은 표면 없다.
var _preview: CombatChecks.AttackPreview
## F로 계산을 펼쳤는지.
var _detailed: bool = false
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


## 명중률, 그리고 유리·불리의 까닭과 그것이 바꾼 확률. 고르는 데 필요한 것만 늘 보이고, 계산은 F를 누르면 아래에 펼친다.
## 굴릴 수 없으면 detail(쏠 수 없는 까닭)만 보인다.
func show_for(target: CombatUnit, preview: CombatChecks.AttackPreview, detail: String) -> void:
	_ends = _unit_ends.bind(target.get_instance_id())
	_prefer_above = false
	_compact = false
	_preview = null
	if preview.is_blocked():
		_show_rows([_chance_row(0)] + ([_reason(detail)] if not detail.is_empty() else []))
		return
	_preview = preview
	var chance: int = percent(preview.chance)
	var head: HBoxContainer = _chance_row(chance)
	var key: PanelContainer = CombatSkillCard.keycap(CombatSkillCard.TOGGLE_KEY_LABEL)
	key.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	head.add_child(key)
	var rows: Array[Control] = [head]
	rows.append_array(_factor_rows(preview, chance - percent(preview.base_chance)))
	if _detailed:
		rows.append_array(_detail_rows(preview))
	_show_rows(rows)


## 계산을 펼치거나 접는다. 다른 적을 겨눠도 그대로 남는다. 펼칠 명중률이 없으면 false다.
func toggle_detail() -> bool:
	if not can_expand():
		return false
	_detailed = not _detailed
	return true


func can_expand() -> bool:
	return is_visible_in_tree() and _preview != null


## 여러 적을 한꺼번에 겨눌 때 적마다 붙는 작은 표. 확률과 유리·불리 표시만 보인다. 붙어 선 앞쪽 적의 몸을 덮지 않게 HP 바 위에 둔다.
func show_chance(target: CombatUnit, preview: CombatChecks.AttackPreview) -> void:
	_ends = _unit_ends.bind(target.get_instance_id())
	_prefer_above = true
	_compact = true
	_preview = null
	var items: Array[Control] = [_colored_value("%d%%" % percent(preview.chance), CHANCE_COLOR)]
	if preview.mode != CombatChecks.RollMode.NORMAL:
		items.append(_arrow(preview.mode == CombatChecks.RollMode.ADVANTAGE))
	_show_rows([UiType.row(items, 3)])


## 지각 해일에 밀리는 유닛의 결과. note는 낙사 같은 한마디이고, 부딪히면 기절 그림 옆에 확률을 적는다.
func show_push(unit: CombatUnit, note: String, stun: float) -> void:
	_ends = _unit_ends.bind(unit.get_instance_id())
	_prefer_above = true
	_compact = true
	_preview = null
	var items: Array[Control] = []
	if not note.is_empty():
		items.append(UiType.body(note))
	if stun > 0.0:
		items.append(UiType.icon(load(CombatUnit.STATUS_ICON_DIR + "stun.png") as Texture2D, ICON_SIZE))
		items.append(_colored_value("%d%%" % percent(stun), CHANCE_COLOR))
	_show_rows([UiType.row(items, 3)])


## 유닛 위에 한마디만 붙이는 작은 표. 쉰 까닭처럼 피해 숫자가 아닌 말에 쓴다.
func show_note(unit: CombatUnit, text: String) -> void:
	_ends = _unit_ends.bind(unit.get_instance_id())
	_prefer_above = true
	_compact = true
	_preview = null
	_show_rows([UiType.body(text)])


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


## 화면에 적는 확률. 정수로 반올림하되, 빗나갈 수 있으면 100%라고, 맞을 수 있으면 0%라고 적지 않는다.
static func percent(chance: float) -> int:
	var rounded: int = roundi(chance * 100.0)
	return rounded if chance <= 0.0 or chance >= 1.0 else clampi(rounded, 1, 99)


func _chance_row(chance: int) -> HBoxContainer:
	return UiType.row([_dim(tr("명중")), UiType.subject("%d%%" % chance)], 5)


## `▼ 주변 적 −5%`. 유리·불리는 까닭이 몇이든 한 번만 적용되므로 까닭을 한 줄에 잇고, 바뀐 확률은 한 번만 적는다.
## 유리와 불리가 비겨 서로 지우면 두 까닭을 한 줄에 두고 ±0%로 적는다.
func _factor_rows(preview: CombatChecks.AttackPreview, change: int) -> Array[Control]:
	var good: Array[Control] = _factor(preview.factors.advantages, true)
	var bad: Array[Control] = _factor(preview.factors.disadvantages, false)
	if preview.mode == CombatChecks.RollMode.NORMAL:
		return [] if good.is_empty() else [UiType.row(good + bad + ([_dim("±0%")] as Array[Control]))]
	var won: bool = preview.mode == CombatChecks.RollMode.ADVANTAGE
	var amount: Label = _colored_value(("+%d%%" if won else "−%d%%") % absi(change), GOOD_COLOR if won else BAD_COLOR)
	var rows: Array[Control] = [UiType.row((good if won else bad) + ([amount] as Array[Control]))]
	if not (bad if won else good).is_empty():
		rows.append(UiType.row(bad if won else good))
	return rows


## 명중률을 직접 셈할 수 있는 수: `내 굴림 6~24`, `(방패) AC 10 이상이면 명중 (20면 중 15면)`, `(× 면) 절대실패(20면 중 1면): 빗나감`, 그리고 두 번 굴리는 규칙.
func _detail_rows(preview: CombatChecks.AttackPreview) -> Array[Control]:
	var line: ColorRect = ColorRect.new()
	line.color = EDGE_COLOR
	line.custom_minimum_size.y = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows: Array[Control] = [line,
		UiType.row([_dim(tr("내 주사위")), UiType.body("%d~%d" % [preview.lowest_roll, preview.highest_roll])]),
		UiType.row([UiType.icon(CombatUnit.stat_icon("ac"), ICON_SIZE), UiType.body(tr("AC %d 이상이면 명중") % preview.armor_class)]),
		_face_row(UiType.Glyph.new("die_failure", FAILURE_FACE_COLOR, UiType.TEXT_COLOR),
			tr("절대실패(%d면 중 1면): 빗나감") % preview.sides)]
	if preview.absolute_faces > 0:
		rows.append(_face_row(UiType.Glyph.new("die_success", SUCCESS_FACE_COLOR, OUTLINE_COLOR),
			", ".join([tr("절대성공(%d면 중 %d면): 명중") % [preview.sides, preview.absolute_faces], preview.absolute_bonus].filter(
				func(part: String) -> bool: return not part.is_empty()))))
	if preview.mode != CombatChecks.RollMode.NORMAL:
		rows.append(_dim(tr("유리: 두 번 굴려 높은 값") if preview.mode == CombatChecks.RollMode.ADVANTAGE else tr("불리: 두 번 굴려 낮은 값")))
	return rows


## 숫자와 관계없이 빗나가거나 맞는 면. 그 면의 그림 바로 옆에 뜻을 적어, 굴림이 AC보다 늘 높은데도 100%가 아닌 까닭을 알린다.
func _face_row(face: UiType.Glyph, meaning: String) -> HBoxContainer:
	return UiType.row([face, UiType.body(meaning)])


func _factor(names: PackedStringArray, good: bool) -> Array[Control]:
	if names.is_empty():
		return []
	return [_arrow(good), UiType.body(", ".join(names))]


func _dim(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", REASON_COLOR)
	return label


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
	_preview = null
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
	_preview = null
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
	elif _covers_bar(rect) or _covers_actor(rect):
		_above = not _above
		var other: Rect2 = _rect_beside(_tip(ends), view)
		if (other.position.y < SCREEN_MARGIN or other.end.y > view.y - SCREEN_MARGIN or _hits(other)
				or _covers_bar(other) or _covers_actor(other)):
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
	rect = _step_aside(rect, view)
	_beside = false
	if not _compact and (rect.intersects(_body(ends)) or _covers_actor(rect)):
		var spot: Rect2 = _rect_at_side(ends, view)
		if spot.has_area():
			rect = spot
			_beside = true
	global_position = rect.position.round()
	var tip_x: float = clampf(roundf(tip.x) - global_position.x, TAIL + 3.0, size.x - TAIL - 3.0)
	if tip_x != _tip_x:
		_tip_x = tip_x
	queue_redraw()


## 먼저 놓은 표와 겹치면 그 위로, 위에 패널이 있으면 그 옆으로 옮긴 자리.
func _step_aside(rect: Rect2, view: Vector2) -> Rect2:
	for tag: CombatAimTag in placed:
		var other: Rect2 = tag.get_global_rect()
		if not other.intersects(rect):
			continue
		var above: Rect2 = Rect2(Vector2(rect.position.x, other.position.y - size.y), size)
		if above.position.y >= SCREEN_MARGIN and not _hits(above):
			rect = above
		else:
			var left: float = other.end.x if rect.get_center().x >= other.get_center().x else other.position.x - size.x
			rect.position.x = clampf(left, SCREEN_MARGIN, maxf(view.x - size.x - SCREEN_MARGIN, SCREEN_MARGIN))
	return rect


## 표가 떠 있는 동안 유닛이 지워질 수 있어 노드 대신 번호로 찾는다.
func _unit_ends(unit_id: int) -> PackedVector2Array:
	var unit: CombatUnit = instance_from_id(unit_id) as CombatUnit
	if unit == null or not unit.is_visible_in_tree():
		return []
	var canvas: Transform2D = unit.get_global_transform_with_canvas()
	var foot: Vector2 = canvas * Vector2(0, unit.floor_offset_y)
	# 하나만 겨누면 머리 위에 겹화살표가 있어 그 위에 붙는다.
	var mark: float = 0.0 if _compact else CombatAimView.mark_height() * canvas.get_scale().y
	return [foot, Vector2(foot.x, unit.overhead_screen_rect().position.y - mark)]


## 겨눈 유닛의 몸이 차지하는 자리.
static func _body(ends: PackedVector2Array) -> Rect2:
	return Rect2(ends[1].x - BODY_HALF, ends[1].y, BODY_HALF * 2.0, ends[0].y - ends[1].y)


## 펼친 표가 위아래 어디에도 들어가지 않아 겨눈 적이나 공격하는 유닛을 덮을 때, 적의 옆에서 빈 자리를 찾는다. 없으면 빈 사각형이다.
func _rect_at_side(ends: PackedVector2Array, view: Vector2) -> Rect2:
	var body: Rect2 = _body(ends)
	var middle: float = body.get_center().y - size.y * 0.5
	for shift: int in range(SIDE_TRIES):
		for way: int in ([1] if shift == 0 else [-1, 1]):
			var top: float = clampf(middle + way * shift * SIDE_STEP, SCREEN_MARGIN, view.y - size.y - SCREEN_MARGIN)
			for left: float in [body.end.x + PANEL_GAP, body.position.x - PANEL_GAP - size.x]:
				var spot: Rect2 = Rect2(Vector2(left, top), size)
				if left >= SCREEN_MARGIN and spot.end.x <= view.x - SCREEN_MARGIN and not _hits(spot) and not _covers_bar(spot) and not _covers_actor(spot):
					return spot
	return Rect2()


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


func _covers_actor(rect: Rect2) -> bool:
	var ends: PackedVector2Array = keep_clear.call() if keep_clear.is_valid() and not _compact else PackedVector2Array()
	if ends.is_empty():
		return false
	for step: int in range(CLEAR_STEPS + 1):
		if rect.has_point(ends[0].lerp(ends[1], float(step) / CLEAR_STEPS)):
			return true
	return false


## 표에서 적 쪽으로 난 꼬리. 판 테두리 1px과 겹쳐 이어진다.
func _draw() -> void:
	if _beside:
		return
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
