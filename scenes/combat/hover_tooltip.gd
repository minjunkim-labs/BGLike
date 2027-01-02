class_name HoverTooltip
extends PanelContainer
## 마우스 호버와 키보드·컨트롤러 포커스에 대상의 tooltip_text를 0.5초 뒤 띄운다(#226, #248, #274).
## 스킬 바와 정비 화면이 같은 모양·시점·크기 규칙을 쓴다. 화면을 채우는 부모 Control 안에 두고, 설명은 부모 밖으로 나가지 않는다.
## 설명이 부모보다 크면 먼저 크기를 줄이고(줄바꿈·스크롤) 그다음 부모 안으로 민다(#964).
## 스킬처럼 글 대신 그림이 섞인 내용(card)을 보일 수 있다. 여기서는 요약만 보이고, F·대상 우클릭·컨트롤러 위쪽 버튼을 누르면
## 자세한 설명을 고정한 창(CombatPinnedCard)을 연다.

## 줄 역할별 글자 색(#620). 값은 DESIGN.md의 색 표에 있다.
const TITLE_COLOR: Color = Color("e5a952")
const BODY_COLOR: Color = Color("f2e9d8")
## 설명을 두 층으로 가르는 표시. 앞은 올리면 보이는 핵심, 뒤는 F를 눌러야 보이는 조건과 예외다. layered()로 만들고 brief_of()로 앞만 꺼낸다.
const DETAIL_BREAK: String = "\n\f"
## 설명 패널의 바깥 최대 폭·높이(#619, #964). 부모 영역이 더 작으면 그 영역까지 줄인다.
const MAX_WIDTH: float = 240.0
const MAX_HEIGHT: float = 240.0
## 고정한 스킬 설명 창의 바깥 최대 높이. 규칙과 긴 사용 불가 이유가 함께 들어가, 휠이 없는 키보드·컨트롤러로도 끝까지 읽는다(#1115).
const CARD_MAX_HEIGHT: float = 300.0
## description_up·description_down(Page Up·Page Down, 컨트롤러 오른쪽 스틱)을 누르는 동안 1초에 넘기는 높이.
const SCROLL_SPEED: float = 240.0
## 스킬 설명 창의 바깥 최대 폭. 전투의 왼쪽 열(x 8)에서 시작해 맵 중앙 영역(x 256)에 닿기 직전까지다(#1115).
const CARD_MAX_WIDTH: float = 248.0
## 한글 앞뒤에 끼워 어절 가운데서 줄을 나누지 않게 하는 폭 0 글자(U+2060). 한 어절이 한 줄보다 길 때만 그 안에서 나눈다.
## 줄마다 마지막 두 어절 사이에도 끼워, 마지막 어절 하나만 다음 줄로 넘어가지 않게 한다("…조건을 / 확인" 대신 "… / 조건을 확인").
const WORD_JOINER: String = "\u2060"

## 스킬 설명을 card로 보일 대상에 스킬 이름을 담는 메타.
const SKILL_META: StringName = &"skill"
## 설명 아래에 F로 펼칠 글(BBCode)을 담는 메타. 비어 있으면 펼칠 것이 없다.
const DETAIL_META: StringName = &"detail"

## 기본 툴팁 창 대신 이 설명을 쓰는 버튼.
class HoverButton extends Button:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

## 참이면 설명을 숨긴다. 앞을 가리는 창이 열렸을 때 쓴다.
var hidden_when: Callable = func() -> bool: return false
## 참이면 마우스를 쓰는 동안 설명을 거둔다. 대상은 그대로라 F로 고정할 수 있다. 맵에서 겨눌 때 스킬 설명이 대상을 가리지 않게 한다.
var yields_when: Callable = func() -> bool: return false
## (대상 Control)을 받아, 그 설명을 화면의 정해진 칸이 대신 보이면 참이다. 정비와 거점의 아이템은 아래 설명 칸에 보여, 뜬 창이 옆 칸의 이름이나 제목을 덮지 않는다.
var shown_elsewhere: Callable = func(_target: Control) -> bool: return false
## 참이면 설명이 떠 있지 않은 동안 F를 가로채지 않는다. 겨눈 적의 명중률 표가 그 키로 계산을 펼친다.
var key_taken: Callable = func() -> bool: return false
## 마지막 입력이 마우스인가. 포커스에만 띄우는 설명은 마우스를 쓰는 동안 숨긴다.
var _mouse_used: bool = false
## 포커스에만 띄우는 대상과 그 설명을 숨기는 함수, 띄우는 함수.
var _keyboard_stops: Dictionary[Control, Callable] = {}
var _keyboard_starts: Dictionary[Control, Callable] = {}
## 비어 있으면 설명을 대상 위(모자라면 아래)의 대상 x에 둔다. 있으면 (대상 Control, 설명 크기)를 받아 설명의 global 위치를 돌려준다.
## 어느 쪽이든 부모 영역 안으로 민다.
var place: Callable = Callable()
## 대상 Control을 받아 그 설명의 BBCode 글을 돌려준다. 전투 HUD만 쓴다(줄 역할별 색 #620, 수치 가감 색 #457).
## 비어 있으면 tooltip_text를 원문 그대로 보인다(정비 화면). "…"로 줄인 Label은 이 값과 상관없이 전체 글을 그대로 보인다.
var format: Callable = Callable()
## 대상을 호버·포커스하는 순간 한 번 부른다. 대상의 설명을 이때까지 미뤄 만드는 쪽(전투 HUD)이 쓴다(#840).
var prepare: Callable = Callable()
## 설명 패널의 바깥 최대 폭. prepare에서 대상마다 바꿀 수 있다. 캐릭터 선택의 카드 설명만 넓힌다(#1082).
var max_width: float = MAX_WIDTH
## SKILL_META가 있는 대상에 글 대신 보일 내용을 만든다. (대상 Control, 고정한 자세한 설명인지, 내용 폭)을 받아 CombatSkillCard를 돌려준다.
## 글(tooltip_text·format)이 바뀌면 내용도 다시 만들므로, 내용에만 있고 글에는 없는 값을 넣지 않는다.
var card: Callable = Callable()
## 고정한 자세한 설명. 처음 고정할 때 부모에 붙인다.
var pinned: CombatPinnedCard = CombatPinnedCard.new()

var _owner: Control
## 지금 대상의 둘째 층(조건과 예외)을 펼쳤는지. 대상을 떠나면 접힌다.
var _detailed: bool = false
var _card: CombatSkillCard
var _label: RichTextLabel = RichTextLabel.new()
var _timer: Timer = Timer.new()
var _shown_text: String = ""
## DETAIL_META의 글을 펼쳤는지. 대상이 바뀌면 접는다.
var _unfolded: bool = false
var _shown_room: Vector2 = Vector2.ZERO
## 스크롤 막대는 1px 단위라, 움직일 때마다 남는 소수를 모아 둔다.
var _scroll_rest: float = 0.0
# BBCode 태그 안과 [img] 경로 안에는 끼우지 않는다. 다음 괄호가 "]"이거나 다음 "["가 "[/img]"이면 그 안이다.
const _OUTSIDE_TAGS: String = "(?![^\\[\\]]*\\])(?![^\\[]*\\[/img\\])"
# 줄의 마지막 공백. 뒤에 남은 글자는 공백 아닌 글자나 태그 전체다(태그 안의 공백은 세지 않는다).
static var _last_space: RegEx = RegEx.create_from_string("(?m) " + _OUTSIDE_TAGS + "(?=(?:[^ \\n\\[]|\\[[^\\]\\n]*\\])*$)")
static var _word_edges: RegEx = RegEx.create_from_string(
	"(?:(?<=[\\x{AC00}-\\x{D7A3}])(?=\\S)|(?<=\\S)(?=[\\x{AC00}-\\x{D7A3}]))" + _OUTSIDE_TAGS)


func _init() -> void:
	z_index = 10
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme_type_variation = &"HudPanel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 수치 가감은 색과 부호로 구분한다(#457). 자동 줄바꿈은 끄고, 글이 남는 폭을 넘을 때만 _fit이 켠다.
	_label.bbcode_enabled = true
	_label.add_theme_font_override("bold_font", CombatSkillCard.BOLD_FONT)
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(_label)
	hide()
	_timer.one_shot = true
	_timer.wait_time = 0.5
	_timer.timeout.connect(_update)
	add_child(_timer)


## 글을 color로 칠한 BBCode. 수치 가감 색(#457)과 능력치 아이콘·색(#824)은 그 안에서 그대로 남는다. 빈 글은 빈 글이다.
static func paint(text: String, color: Color) -> String:
	if text.is_empty():
		return ""
	return "[color=#%s]%s[/color]" % [color.to_html(false), CombatUnit.decorate_abilities(CombatActionRules.colorize(text))]


## 첫 줄은 굵은 강조 글자, 나머지 줄은 본문 글자로 칠한 BBCode. 본문의 수와 단위는 굵은 흰색이다. 초상·패시브 설명이 쓴다.
static func headed(text: String) -> String:
	var lines: PackedStringArray = text.split("\n")
	var rest: String = "\n".join(lines.slice(1))
	var result: String = "[b]%s[/b]" % paint(lines[0], TITLE_COLOR)
	if not rest.is_empty():
		result += "\n" + UiType.bold_numbers(paint(rest, BODY_COLOR))
	return result


## 올리면 보일 brief와 F를 눌러야 보일 detail을 한 글로 잇는다. detail이 비면 brief만이다.
static func layered(brief: String, detail: String) -> String:
	return brief if detail.is_empty() else brief + DETAIL_BREAK + detail


## 두 층의 글에서 올리면 보이는 앞부분.
static func brief_of(text: String) -> String:
	return text.get_slice(DETAIL_BREAK, 0)


## headed와 같되 두 층의 글은 앞만 보이고, 제목 옆에 F를 적는다. F를 누르면 뒤도 흐린 글자로 보인다.
func headed_layers(text: String) -> String:
	if DETAIL_BREAK not in text:
		return headed(text)
	var result: String = _with_hint(headed(brief_of(text)), tr("접기") if _detailed else tr("자세히"))
	return result + ("\n" + paint(text.get_slice(DETAIL_BREAK, 1), UiType.DIM_COLOR) if _detailed else "")


## "…"로 줄인 글자인가. 글자 칸보다 넓은 줄이 하나라도 있으면 참이다.
static func is_trimmed(label: Label) -> bool:
	if label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
		return false
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var room: float = label.size.x - label.get_theme_stylebox("normal").get_minimum_size().x
	for line: String in label.text.split("\n"):
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
			return true
	return false


## control을 호버·포커스하면 설명을 띄운다. Label은 "…"로 줄였을 때만 전체 글을 띄우고, 마우스를 받도록 PASS로 바꾼다.
## Label의 tooltip_text는 비워 둔다. 있으면 엔진 기본 툴팁도 함께 뜬다.
## by_mouse가 거짓이면 키보드·컨트롤러 포커스에만 띄운다. 마우스로는 안쪽 그림마다 설명이 있는 카드에 쓴다.
func attach(control: Control, by_mouse: bool = true) -> void:
	if control is Label:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	var start: Callable = func() -> void:
		# 호버 중 클릭으로 포커스를 받아도 떠 있는 설명을 다시 기다리게 하지 않는다.
		if _owner == control and (visible or not _timer.is_stopped()):
			return
		if not by_mouse and _mouse_used:
			return
		_owner = control
		_unfolded = false
		_detailed = false
		_scroll_bar().value = 0.0
		if prepare.is_valid():
			prepare.call(control)
		hide()
		_timer.start()
	var stop: Callable = func() -> void:
		if _owner == control:
			_owner = null
			_timer.stop()
			hide()
	if by_mouse:
		control.mouse_entered.connect(start)
		control.mouse_exited.connect(stop)
	else:
		_keyboard_stops[control] = stop
		_keyboard_starts[control] = start
	# 키보드·컨트롤러 포커스도 같은 설명을 띄운다. 클릭으로 받은 포커스는 마우스가 떠나면 숨긴다.
	control.focus_entered.connect(start)
	control.focus_exited.connect(stop)


## 설명이 떠 있거나 뜨기를 기다리는지. 창에 가려 숨은 설명은 아니다. control을 주면 그 대상의 설명일 때만 참이다.
func is_active(control: Control = null) -> bool:
	return is_instance_valid(_owner) and (visible or not _timer.is_stopped()) and (control == null or _owner == control)


## 최대 높이를 넘어 스크롤하는 설명은 대상 위의 휠과 트랙패드 두 손가락으로 움직인다. 설명은 마우스를 받지 않으므로 여기서 받는다.
## 포커스로 띄운 설명이라도 포인터가 대상 밖이면 지도 확대·전투 로그 등에 넘긴다.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_used = true
		# 해제된 대상은 키로 찾을 수 없다.
		if is_instance_valid(_owner) and _keyboard_stops.has(_owner):
			_keyboard_stops[_owner].call()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var returned: bool = _mouse_used
		_mouse_used = false
		# 마우스를 움직여 숨긴 설명은 키보드로 돌아오면 포커스가 그대로여도 다시 띄운다. 마우스로 띄우거나 고정한 다른 설명은 빼앗지 않는다.
		var focused: Control = get_viewport().gui_get_focus_owner()
		if returned and not is_active() and not pinned.is_open() and _keyboard_starts.has(focused):
			_keyboard_starts[focused].call()
	if _is_toggle(event) and _toggle_pin(event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		return
	if not visible or not _label.scroll_active:
		return
	if event is InputEventPanGesture and _is_over_owner(event):
		_scroll_by(event.delta.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and _is_over_owner(event):
		var direction: float = {MOUSE_BUTTON_WHEEL_UP: -1.0, MOUSE_BUTTON_WHEEL_DOWN: 1.0}.get(event.button_index, 0.0)
		if direction != 0.0:
			_scroll_by(direction * event.factor * _scroll_bar().page / 4.0)
			get_viewport().set_input_as_handled()


func _scroll_by(distance: float) -> void:
	_scroll_rest += distance
	_scroll_bar().value += int(_scroll_rest)
	_scroll_rest -= int(_scroll_rest)


# event는 마우스나 제스처 이벤트다. 둘 다 position이 있지만 공통 부모에는 없다.
func _is_over_owner(event: InputEvent) -> bool:
	return is_instance_valid(_owner) and Rect2(Vector2.ZERO, _owner.size).has_point(_owner.make_input_local(event).position)


## 자세히 보는 키: F와 컨트롤러 위쪽 버튼.
static func is_detail_key(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	if event is InputEventKey:
		return event.physical_keycode == KEY_F
	return event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y


func _is_toggle(event: InputEvent) -> bool:
	return is_detail_key(event) or event.is_pressed() and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and _is_over_owner(event)


## 지금 대상의 자세한 설명을 고정한다. 두 층의 글이면 고정하지 않고 그 자리에서 펼치거나 접는다. 이미 고정한 대상이거나 대상이 스킬이 아니면 고정을 푼다. 할 일이 없으면 false다.
## on_owner는 대상을 눌렀다는 뜻이다. 펼칠 것도 고정할 것도 없는 대상의 우클릭은 가로채지 않는다.
func _toggle_pin(on_owner: bool) -> bool:
	if hidden_when.call() or is_instance_valid(_owner) and shown_elsewhere.call(_owner):
		return false
	if not on_owner and not visible and not pinned.is_open() and key_taken.call():
		# 단축키로 고른 스킬의 설명이 뒤늦게 떠서 다음 F를 가로채지 않게, 기다리던 것도 거둔다.
		_timer.stop()
		return false
	# 고정한 창이 있으면 F는 먼저 그 창을 닫는다. 대상을 직접 우클릭하면 창을 둔 채 펼친다.
	if is_instance_valid(_owner) and DETAIL_BREAK in _owner.tooltip_text and not _has_card() and (on_owner or not pinned.is_open()):
		# 맵 위 유닛의 우클릭은 이동과 취소의 것이라 빼앗지 않는다. 그런 대상은 마우스를 받지 않는다.
		if on_owner and _owner.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			return false
		_detailed = not _detailed
		_timer.stop()
		_update()
		return true
	if _has_card() and not pinned.is_open_for(_owner):
		_pin()
		return true
	if not pinned.is_open() and not on_owner and is_instance_valid(_owner) and _has_detail(_owner):
		_unfolded = not _unfolded
		_timer.stop()
		_update()
		return true
	if not pinned.is_open() or on_owner and not _has_card():
		return false
	unpin()
	return true


func _has_detail(target: Control) -> bool:
	return not (target.get_meta(DETAIL_META, "") as String).is_empty()


func _has_card() -> bool:
	return is_instance_valid(_owner) and _owner.has_meta(SKILL_META) and card.is_valid()


## 아직 0.5초를 기다리는 중이어도 바로 고정한다. 다른 설명이 고정되어 있으면 바꾼다.
func _pin() -> void:
	_timer.stop()
	hide()
	if pinned.get_parent() == null:
		get_parent().add_child(pinned)
		pinned.closed.connect(_show_after_pin)
	pinned.open(_owner, self)


func unpin() -> void:
	pinned.close()


# 고정을 풀었을 때 마우스나 포커스가 아직 대상에 있으면 요약으로 돌아간다.
func _show_after_pin() -> void:
	if is_inside_tree() and is_instance_valid(_owner):
		_timer.stop()
		_update()


## 대상 control의 설명을 둘 global 위치. 부모 영역 안으로 민다.
func place_for(control: Control, tooltip_size: Vector2) -> Vector2:
	var bounds: Rect2 = room()
	var rect: Rect2 = control.get_global_rect()
	var at: Vector2
	if place.is_valid():
		at = place.call(control, tooltip_size)
	else:
		var y: float = rect.position.y - tooltip_size.y - 4
		if y < bounds.position.y:
			y = rect.end.y + 4
		at = Vector2(rect.position.x, y)
	return Vector2(
		clampf(at.x, bounds.position.x, bounds.end.x - tooltip_size.x),
		clampf(at.y, bounds.position.y, bounds.end.y - tooltip_size.y))


## 설명이 나가지 않는 영역.
func room() -> Rect2:
	return get_parent_control().get_global_rect().grow(-4)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(pinned) and pinned.get_parent() == null:
		pinned.free()


func _scroll_bar() -> VScrollBar:
	return _label.get_v_scroll_bar()


## 어절을 잇는 폭 0 글자를 끼운 BBCode. 태그 안은 그대로 둔다. keep_tail이면 끝 두 어절도 붙인다.
static func join_words(text: String, keep_tail: bool = true) -> String:
	var joined: String = _word_edges.sub(text, WORD_JOINER, true)
	return _last_space.sub(joined, " " + WORD_JOINER, true) if keep_tail else joined


## 지금 보이는 설명 글. 어절을 잇는 폭 0 글자는 뺀다. bbcode가 참이면 태그를 남긴 글이다.
func shown_text(bbcode: bool = false) -> String:
	if _card != null:
		return _card.shown_text()
	return (_label.text if bbcode else _label.get_parsed_text()).replace(WORD_JOINER, "")


func _process(delta: float) -> void:
	if visible:
		_update()
	if visible and _label.scroll_active and _card == null:
		# 적 턴 가속(Engine.time_scale)과 관계없이 같은 속도로 움직인다.
		_scroll_by(Input.get_axis(&"description_up", &"description_down") * SCROLL_SPEED * delta / Engine.time_scale)


func _update() -> void:
	# 해제된 대상은 타입이 있는 인자로 넘길 수 없다. 상태 줄이나 캐릭터 카드를 다시 만들면 떠 있는 동안 대상이 사라진다.
	if not is_instance_valid(_owner):
		_owner = null
		hide()
		return
	var text: String = text_of(_owner)
	if text.is_empty() or hidden_when.call() or pinned.is_open_for(_owner) or (_mouse_used and yields_when.call()) \
			or shown_elsewhere.call(_owner):
		hide()
		return
	var bounds: Rect2 = room()
	if text != _shown_text or bounds.size != _shown_room:
		_shown_text = text
		_shown_room = bounds.size
		if not _fit_card(bounds.size):
			_label.text = join_words(text)
			_fit(bounds.size)
	size = get_combined_minimum_size()
	global_position = pinned.beside(Rect2(place_for(_owner, size), size), bounds)
	if not visible:
		# 옆에 다른 설명이 뜨면 용어의 뜻은 거두어, 창이 셋 겹치지 않게 한다.
		pinned.clear_term()
	show()


## 대상의 설명 글(BBCode). 대상이 없거나 보이지 않으면 빈 글이다. 꺼진 경우도 괄호를 태그가 아닌 글자로 쓴다.
func text_of(target: Control) -> String:
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		return ""
	if target is Label:
		var label: Label = target
		return CombatActionRules.escape_bbcode(label.text) if is_trimmed(label) else ""
	if target.tooltip_text.is_empty():
		return ""
	var text: String = format.call(target) if format.is_valid() else CombatActionRules.escape_bbcode(target.tooltip_text)
	if _has_detail(target) and _unfolded:
		return _with_hint(text, tr("접기")) + "\n" + target.get_meta(DETAIL_META)
	# 고정한 창이 있으면 F는 그 창을 먼저 닫는다.
	return _with_hint(text, tr("자세히")) if _has_detail(target) and not pinned.is_open() else text


## 첫 줄(이름) 옆에 F가 하는 일을 흐리게 적는다.
static func _with_hint(text: String, act: String) -> String:
	var lines: PackedStringArray = text.split("\n", true, 1)
	lines[0] += "  " + paint("[F] " + act, UiType.DIM_COLOR)
	return "\n".join(lines)


# 대상에 내용(card)이 있으면 글 대신 요약을 보이고 true를 돌려준다. 요약은 늘 부모 영역보다 작아 스크롤하지 않는다.
func _fit_card(available: Vector2) -> bool:
	if _card != null:
		_card.free()
		_card = null
	if _has_card():
		_card = card.call(_owner, false, minf(CARD_MAX_WIDTH, available.x) - get_theme_stylebox("panel").get_minimum_size().x)
	_label.visible = _card == null
	if _card == null:
		return false
	add_child(_card)
	return true


# 줄바꿈 없는 글 폭이 남는 폭을 넘을 때만 그 폭에서 줄바꿈하고, 그래도 남는 높이를 넘으면 그 높이에서 스크롤한다.
# 남는 폭·높이는 최대 폭·높이와 부모 영역 중 작은 쪽이다. 글이나 부모 크기가 바뀔 때만 다시 잰다.
func _fit(area: Vector2) -> void:
	var padding: Vector2 = get_theme_stylebox("panel").get_minimum_size()
	var available: Vector2 = Vector2(minf(max_width, area.x), minf(MAX_HEIGHT, area.y)) - padding
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.fit_content = true
	_label.scroll_active = false
	_label.custom_minimum_size = Vector2.ZERO
	if float(_label.get_content_width()) > available.x:
		_wrap(available.x)
	if float(_label.get_content_height()) > available.y:
		_wrap(available.x)
		_label.fit_content = false
		_label.scroll_active = true
		_label.custom_minimum_size.y = available.y


func _wrap(width: float) -> void:
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = width
	# 컨테이너가 다시 배치하기 전에 이 폭에서 높이를 잰다.
	_label.size.x = width
