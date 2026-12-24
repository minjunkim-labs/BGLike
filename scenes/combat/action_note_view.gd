class_name CombatActionNoteView
extends PanelContainer
## 유닛 정보 아래의 동작 안내 칸(CombatActionNote). 맵 위에 떠도 읽히게 바탕을 깔고, 이름·수치·경고·누를 것을 다르게 보인다.

const ICON_SIZE: float = 18.0

## 보이는 안내의 평문. 글을 바로 넣으면 이름과 누를 것이 없는 안내가 된다.
var text: String:
	get:
		return _note.text()
	set(value):
		show_note(CombatActionNote.plain(value))
var _note: CombatActionNote = CombatActionNote.new()
var _shown: String = ""
var _stack: VBoxContainer = UiType.column([], 2)


func _init() -> void:
	theme_type_variation = &"HudPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override("separation", 1)
	add_child(_stack)


func show_note(note: CombatActionNote) -> void:
	_note = note
	# 화면 갱신마다 부르므로 내용이 같으면 다시 만들지 않는다.
	var key: String = note.action + "\n" + note.text()
	if key == _shown:
		return
	_shown = key
	for child: Node in _stack.get_children():
		_stack.remove_child(child)
		child.queue_free()
	if not note.title.is_empty():
		_stack.add_child(_title_row(note))
	for line: String in note.facts:
		_stack.add_child(UiType.wrapped(UiType.note(line)) if line in note.heads else _fact(line))
	for line: String in note.warnings:
		var mark: UiType.Glyph = UiType.Glyph.new("warning", UiType.KEY_FACE_COLOR, Color("ffb454"))
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_stack.add_child(UiType.row([mark, UiType.wrapped(_warning(line))], 4))
	if not note.step.is_empty():
		_stack.add_child(_step_row(note))


func _title_row(note: CombatActionNote) -> HBoxContainer:
	var items: Array[Control] = []
	if not note.action.is_empty():
		items.append(UiType.icon(CombatActionRules.icon_of(note.action), ICON_SIZE))
	var name_label: Label = UiType.value(note.title)
	name_label.add_theme_color_override("font_color", UiType.HEADING_BAR_COLOR)
	items.append(UiType.wrapped(name_label))
	return UiType.row(items, 4)


## 수치 줄. 수와 퍼센트를 굵은 흰색으로 띄운다.
func _fact(line: String) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.language = UiText.PHRASE_BREAKS
	label.add_theme_font_override("bold_font", CombatSkillCard.BOLD_FONT)
	label.text = HoverTooltip.join_words(UiType.bold_numbers(line))
	return label


func _warning(line: String) -> Label:
	var label: Label = UiType.value(line)
	label.theme_type_variation = &"WarningLabel"
	return label


func _step_row(note: CombatActionNote) -> HBoxContainer:
	var items: Array[Control] = []
	if note.button != MOUSE_BUTTON_NONE:
		var mouse: UiType.Glyph = UiType.Glyph.new("mouse_left" if note.button == MOUSE_BUTTON_LEFT else "mouse_right")
		mouse.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		items.append(mouse)
	items.append(UiType.wrapped(UiType.body(note.step_label())))
	return UiType.row(items, 5)
