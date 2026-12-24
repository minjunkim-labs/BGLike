class_name CombatPinnedCard
extends PanelContainer
## 고정한 스킬 설명. 마우스를 떼도 남고, 창 안의 밑줄 친 용어에 올리면 뜻이 옆에 작은 창으로 뜬다.
## HoverTooltip이 F·대상 우클릭·컨트롤러 위쪽 버튼으로 연다. F, Esc(컨트롤러 B), 창의 `닫기`로 닫는다.
## 창 밖은 그대로 눌린다. 창을 보면서 겨누고 움직일 수 있게, 맵을 눌러도 닫지 않는다.
## 키보드와 컨트롤러는 위아래로 용어를 고른다.

signal closed

## 용어 위에서 뜻이 뜨기까지의 시간(초). 스쳐 지나갈 때 번쩍이지 않게 한다.
const TERM_DELAY: float = 0.15
const TERM_MAX_WIDTH: float = 200.0
const TERM_GAP: float = 3.0
## 고정한 창과 옆에 뜨는 다른 설명 사이.
const SIDE_GAP: float = 4.0
const TERM_NAME_COLOR: Color = Color("9ef0e6")

var card: CombatSkillCard
var term_tip: PanelContainer = PanelContainer.new()
var _source: HoverTooltip
var _owner: Control
## 마우스 없이 연 창이면 용어를 고르는 키를 적는다.
var _by_keyboard: bool = false
var _scroll: ScrollContainer = ScrollContainer.new()
var _scroll_rest: float = 0.0
var _shown_text: String = ""
var _shown_room: Vector2 = Vector2.ZERO
## 지금 뜻을 보이거나 보이려는 용어. 없으면 빈 글이다.
var _term: String = ""
var _term_rect: Rect2
var _term_timer: Timer = Timer.new()
## 키보드로 고른 용어의 자리(card.term_order의 순서). 고르지 않았으면 -1이다.
var _picked: int = -1
## 왼쪽 스틱을 민 방향. 가운데로 돌아오면 0이다.
var _stick: int = 0


func _init() -> void:
	name = "PinnedCard"
	z_index = 10
	# 금색 테두리가 고정한 창이라는 표시다.
	add_theme_stylebox_override("panel", UiFrames.box("accent_panel", 4, 3))
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 창 위의 휠이 맵 확대로 넘어가지 않게 한다.
	mouse_force_pass_scroll_events = false
	hide()
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	term_tip.name = "TermTip"
	term_tip.theme_type_variation = &"HudPanel"
	term_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 창 안에 배치하지 않고 창 밖까지 넘어간다.
	term_tip.top_level = true
	term_tip.z_index = 12
	term_tip.hide()
	add_child(term_tip)
	_term_timer.one_shot = true
	_term_timer.wait_time = TERM_DELAY
	_term_timer.timeout.connect(_show_term)
	add_child(_term_timer)


func open(target: Control, source: HoverTooltip) -> void:
	_owner = target
	_source = source
	_by_keyboard = target.has_focus() and not Rect2(Vector2.ZERO, target.size).has_point(target.get_local_mouse_position())
	_scroll_rest = 0.0
	_stick = 0
	_shown_text = ""
	_rebuild()
	if card == null:
		close()
		return
	_scroll.scroll_vertical = 0
	show()


func close() -> void:
	if not visible:
		return
	hide()
	clear_term()
	_owner = null
	closed.emit()


func is_open() -> bool:
	return visible


func is_open_for(target: Control) -> bool:
	return visible and target != null and _owner == target


## 고정한 창과 겹치는 설명을 창 옆으로 민 위치. 두 스킬을 나란히 견줄 수 있다.
func beside(rect: Rect2, bounds: Rect2) -> Vector2:
	var own: Rect2 = get_global_rect()
	if not is_visible_in_tree() or not own.intersects(rect):
		return rect.position
	var x: float = own.end.x + SIDE_GAP
	if x + rect.size.x > bounds.end.x:
		x = maxf(own.position.x - SIDE_GAP - rect.size.x, bounds.position.x)
	return Vector2(x, rect.position.y)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	# 스틱은 기울이는 동안 이벤트가 여러 번 오므로 한 번 밀 때 한 칸만 움직인다.
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_Y:
		var pushed: int = int(event.is_action_pressed("ui_down", true)) - int(event.is_action_pressed("ui_up", true))
		if pushed != _stick:
			_stick = pushed
			if pushed != 0:
				_pick_term(pushed)
		if not card.term_order().is_empty():
			get_viewport().set_input_as_handled()
		return
	for direction: int in [-1, 1]:
		if event.is_action_pressed("ui_up" if direction < 0 else "ui_down", true) and _pick_term(direction):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventPanGesture and _is_over(event):
		_scroll_by(event.delta.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMagnifyGesture and _is_over(event):
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and _is_over(event) and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_scroll_by((-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * event.factor * _scroll.get_v_scroll_bar().page / 4.0)
		get_viewport().set_input_as_handled()


# event는 마우스나 제스처 이벤트다. 둘 다 position이 있지만 공통 부모에는 없다.
func _is_over(event: InputEvent) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(make_input_local(event).position)


func _process(delta: float) -> void:
	if not visible:
		return
	# 해제된 대상은 타입이 있는 인자로 넘길 수 없으므로 먼저 본다.
	if not is_instance_valid(_owner) or _source.text_of(_owner).is_empty() or _source.hidden_when.call():
		close()
		return
	_rebuild()
	# 설명할 유닛이 사라져 내용을 만들지 못했다.
	if card == null:
		close()
		return
	# 적 턴 가속(Engine.time_scale)과 관계없이 같은 속도로 움직인다.
	_scroll_by(Input.get_axis(&"description_up", &"description_down") * HoverTooltip.SCROLL_SPEED * delta / Engine.time_scale)


func _scroll_by(distance: float) -> void:
	if _scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		return
	_scroll_rest += distance
	var step: int = int(_scroll_rest)
	_scroll_rest -= step
	if step != 0:
		_scroll.get_v_scroll_bar().value += step
		clear_term()


# 남은 횟수나 사용 불가 이유가 바뀌면 다시 만든다. 남는 높이를 넘으면 막대 폭만큼 좁혀 다시 만들고 스크롤한다.
func _rebuild() -> void:
	var text: String = _source.text_of(_owner)
	var bounds: Rect2 = _source.room()
	if text == _shown_text and bounds.size == _shown_room:
		return
	_shown_text = text
	_shown_room = bounds.size
	clear_term()
	var available: Vector2 = Vector2(minf(HoverTooltip.CARD_MAX_WIDTH, bounds.size.x), minf(HoverTooltip.CARD_MAX_HEIGHT, bounds.size.y)) \
		- get_theme_stylebox("panel").get_minimum_size()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(available.x, 0.0)
	_make_card(available.x)
	if card != null and card.get_combined_minimum_size().y > available.y:
		_make_card(available.x - _scroll.get_v_scroll_bar().get_combined_minimum_size().x)
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		_scroll.custom_minimum_size.y = available.y
	size = get_combined_minimum_size()
	global_position = _source.place_for(_owner, size)


func _make_card(width: float) -> void:
	if card != null:
		card.free()
	card = _source.card.call(_owner.get_meta(HoverTooltip.SKILL_META), true, width)
	if card == null:
		return
	card.pinned = true
	card.keyboard = _by_keyboard
	card.close_pressed.connect(close, CONNECT_DEFERRED)
	card.term_entered.connect(_on_term_entered)
	card.term_exited.connect(clear_term)
	_scroll.add_child(card)


func _on_term_entered(term: String, rect: Rect2) -> void:
	if _picked >= 0:
		_picked = -1
		# 글을 바꾸면 지금 처리 중인 마우스 신호가 다시 불리므로 미룬다.
		card.mark_term.call_deferred(-1)
	_term = term
	_term_rect = rect
	_term_timer.start()


## 위아래로 용어를 고른다. 용어가 없으면 false를 돌려주고 입력을 넘긴다.
func _pick_term(direction: int) -> bool:
	var order: Array[int] = card.term_order()
	if order.is_empty():
		return false
	_picked = 0 if _picked < 0 and direction > 0 else order.size() - 1 if _picked < 0 else wrapi(_picked + direction, 0, order.size())
	var index: int = order[_picked]
	_term_rect = card.mark_term(index)
	# 스크롤한 창에서는 고른 용어가 보이게 옮긴다.
	var view: Rect2 = _scroll.get_global_rect()
	var shift: float = minf(_term_rect.position.y - view.position.y, 0.0) + maxf(_term_rect.end.y - view.end.y, 0.0)
	if shift != 0.0:
		_scroll.scroll_vertical += int(shift)
		_term_rect.position.y -= int(shift)
	_term = CombatSkillCard.term_at(index)
	_show_term()
	return true


## 뜻 창을 닫고 고른 용어의 표시를 지운다.
func clear_term() -> void:
	_term_timer.stop()
	_term = ""
	term_tip.hide()
	if _picked >= 0:
		_picked = -1
		if card != null:
			card.mark_term(-1)


# 용어의 뜻. 뜻에 나온 다른 용어는 그 아래에 작게 풀이해, 창을 또 겹치지 않는다.
func _show_term() -> void:
	if _term.is_empty() or not visible:
		return
	for child: Node in term_tip.get_children():
		child.free()
	var column: VBoxContainer = UiType.column([], 1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: Label = UiType.value(_term)
	title.add_theme_color_override("font_color", TERM_NAME_COLOR)
	column.add_child(title)
	column.add_child(_line(UiType.body(CombatSkillGuide.TERMS[_term])))
	for other: String in CombatSkillGuide.terms_in(CombatSkillGuide.TERMS[_term]):
		if other != _term:
			column.add_child(_line(UiType.note("%s: %s" % [other, CombatSkillGuide.TERMS[other]])))
	term_tip.add_child(column)
	term_tip.size = term_tip.get_combined_minimum_size()
	var bounds: Rect2 = _source.room()
	# 읽던 줄을 가리지 않게 창 밖 옆에 용어와 높이를 맞춘다. 양옆이 모두 좁으면 용어 위에 겹친다.
	var own: Rect2 = get_global_rect()
	var at: Vector2 = Vector2(own.end.x + SIDE_GAP, _term_rect.position.y - TERM_GAP)
	if at.x + term_tip.size.x > bounds.end.x:
		at.x = own.position.x - SIDE_GAP - term_tip.size.x
	if at.x < bounds.position.x:
		at = Vector2(_term_rect.position.x - 4.0, _term_rect.position.y - TERM_GAP - term_tip.size.y)
		if at.y < bounds.position.y:
			at.y = _term_rect.end.y + TERM_GAP
	term_tip.global_position = at.clamp(bounds.position, bounds.end - term_tip.size).round()
	term_tip.show()


# 글이 짧으면 글 폭만큼, 길면 TERM_MAX_WIDTH에서 낱말 사이로 줄을 바꾼다.
func _line(label: Label) -> Label:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme = CombatSkillCard.UI_THEME
	if label.get_minimum_size().x > TERM_MAX_WIDTH:
		label.text = HoverTooltip.join_words(label.text)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = TERM_MAX_WIDTH
		label.size.x = TERM_MAX_WIDTH
	return label
