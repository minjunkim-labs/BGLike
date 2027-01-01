class_name CombatConcentrationPanel
extends PanelContainer
## 마법사가 유지하는 집중(마법사 문서 「집중」). 유닛 정보 아래에서 무엇을 몇 턴 유지하는지, 지금 못 하는 것, 끝내기와 1턴 더 단추를 보인다.
## 두 단추는 되돌릴 수 없어 두 번 눌러야 실행한다. 다른 곳을 누르거나 상태가 바뀌면 처음으로 돌아간다.

signal ended(skill: String)
signal extended(skill: String)
## 마우스를 올린 집중. 벗어나면 빈 글이다. 맵이 그 장판을 짚어 보인다.
signal hovered(skill: String)

const ICON_SIZE: float = 18.0

## 설명 창을 붙이는 함수(HoverTooltip.attach).
var attach_tooltip: Callable
var _stack: VBoxContainer = UiType.column([], 2)
## 한 번 눌러 확인을 기다리는 단추("end:antlion" 꼴). 없으면 비어 있다.
var _armed: String = ""
var _shown: Array = []


func _init() -> void:
	name = "Concentration"
	theme_type_variation = &"HudPanel"
	visible = false
	add_child(_stack)


## actor가 자기 턴에 유지하는 집중을 보인다. 유지하는 것이 없으면 숨는다. open이 거짓이면(동작 중) 단추를 누를 수 없다.
func show_for(actor: CombatUnit, actions: CombatActions, open: bool) -> void:
	var held: Array[String] = []
	if actor != null and actor.is_ally:
		held = actor.concentrations()
	visible = not held.is_empty()
	var state: Array = [actor, open, TranslationServer.get_locale()]
	for skill: String in held:
		state.append([skill, actor.concentration_left(skill), actions.extend_reason(actor, skill)])
	if state == _shown:
		return
	_shown = state
	_armed = ""
	# 줄을 새로 만들면 마우스가 벗어난 알림이 오지 않는다. 화면 갱신이 겹치지 않게 이번 갱신이 끝난 뒤 거둔다.
	hovered.emit.call_deferred("")
	for child: Node in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	if held.is_empty():
		return
	var blocked: String = (tr("이동 불가") if CombatActionRules.can_act_while_concentrating(actor) else tr("이동, 행동 불가"))
	# 영어는 제목과 못 하는 것이 한 줄에 안 들어가 다음 줄로 내린다. 카드 폭은 넓히지 않는다.
	var head: HFlowContainer = HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 4)
	head.add_theme_constant_override("v_separation", 0)
	head.add_child(UiType.row([UiType.icon(CombatUnit.status_icon("concentration"), 14.0), UiType.subject(tr("집중"))], 4))
	head.add_child(_blocked_label(blocked))
	_stack.add_child(head)
	for skill: String in held:
		_stack.add_child(_skill_row(actor, actions, skill, open))


func _blocked_label(text: String) -> Label:
	var label: Label = UiType.value(text)
	label.theme_type_variation = &"WarningLabel"
	return label


func _skill_row(actor: CombatUnit, actions: CombatActions, skill: String, open: bool) -> VBoxContainer:
	var title: Label = UiType.value(CombatActionRules.NAMES[skill])
	var turns: int = actor.concentration_left(skill)
	var left: Label = UiType.body(tr_n("%d턴", "%d턴", turns) % turns)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var end: Button = _button("end:" + skill, tr("끝내기"), tr("집중 끝내기\n장판이 바로 사라짐 · 행동 소모 없음"), ended.emit.bind(skill))
	end.disabled = not open
	var box: VBoxContainer = UiType.column([UiType.row([UiType.icon(CombatActionRules.icon_of(skill), ICON_SIZE), title, left, end], 4)], 1)
	if skill in CombatActionRules.EXTENDABLE_CONCENTRATIONS:
		var reason: String = actions.extend_reason(actor, skill)
		var extend: Button = _button("extend:" + skill, tr("%s1 · 1턴 더") % CombatTurnHud.SPELL_SLOT_SYMBOL,
			tr("1턴 늘리기\n마법 슬롯 1 소모 · 내 턴마다 1회") + ("" if reason.is_empty() else "\n" + tr("지금 사용 불가: %s") % reason), extended.emit.bind(skill))
		extend.disabled = not open or not reason.is_empty()
		extend.size_flags_horizontal = Control.SIZE_SHRINK_END
		box.add_child(extend)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.mouse_entered.connect(hovered.emit.bind(skill))
	# 단추로 옮기면 줄이, 단추에서 맵으로 나가면 단추가 벗어난 알림을 받는다.
	for part: Control in [box] + box.find_children("*", "Button", true, false):
		part.mouse_exited.connect(func() -> void:
			if not box.get_global_rect().has_point(box.get_global_mouse_position()):
				hovered.emit(""))
	return box


func _button(id: String, text: String, tooltip: String, run: Callable) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	button.name = id.replace(":", "_")
	button.text = text
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 16.0
	UiFrames.paint_button(button, "button", 5)
	button.set_meta(&"label", text)
	button.pressed.connect(func() -> void:
		if _armed == id:
			_armed = ""
			run.call()
			return
		disarm()
		_armed = id
		button.text = tr("한 번 더")
		UiFrames.paint_button(button, "button_prompt", 5))
	if attach_tooltip.is_valid():
		attach_tooltip.call(button)
	return button


func _armed_button() -> Button:
	return null if _armed.is_empty() else find_child(_armed.replace(":", "_"), true, false) as Button


## 확인을 기다리던 단추를 처음으로 되돌린다.
func disarm() -> void:
	var button: Button = _armed_button()
	_armed = ""
	if button != null:
		button.text = button.get_meta(&"label")
		UiFrames.paint_button(button, "button", 5)


func _input(event: InputEvent) -> void:
	var button: Button = _armed_button()
	if button != null and event is InputEventMouseButton and event.pressed and not button.get_global_rect().has_point(event.position):
		disarm()
