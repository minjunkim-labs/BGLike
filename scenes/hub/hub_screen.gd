class_name HubScreen
extends ColorRect
## 거점 시설 화면의 공용 틀(#1166). 제목, 가진 골드, 본문, 아래 설명 칸, `정비로 이동`을 갖고 본문과 설명은 시설이 채운다.
## 시설마다 이 클래스를 이어받아 _title(), _fill_body(), _fill_detail()을 정한다. 무엇이 바뀌면 refresh()로 다시 그린다.

## `정비로 이동`을 눌렀을 때. 전투가 이 화면을 닫고 장착할 정비를 연다.
signal left
## `[Esc] 메뉴`를 눌렀을 때.
signal menu_requested

const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const VOID_COLOR: Color = Color("0d0f14")
## 화면 가장자리 여백과 설명 칸의 높이(논리 px). 정비 화면과 같다.
const SCREEN_MARGIN: int = 6
const DETAIL_HEIGHT: float = 80.0
## 설명 칸 오른쪽의 동작 버튼과, 그것을 할 수 없는 이유의 폭.
const ACTION_WIDTH: float = 104.0
## 칸과 판의 아래 끝 사이가 이보다 좁으면 그 아래에 설명을 둘 자리가 없다.
const PANEL_EDGE: float = 12.0
## 순서 숫자가 든 네모의 한 변.
const STEP_SIDE: float = 14.0

var rules: HubRules
var title_label: Label
var gold: GoldAmount
var menu_button: Button
var body: HBoxContainer
var detail_panel: PanelContainer
var detail: VBoxContainer
var leave_button: Button
## 칸과 버튼의 설명. 아이템 칸은 정비와 같은 모양으로 보인다.
var tooltip: HoverTooltip = HoverTooltip.new()
## 함께 하나만 고를 수 있는 칸의 묶음. 다시 그릴 때마다 새로 만든다.
var cells: ButtonGroup
## 지금 고른 칸의 이름. 비었으면 고르지 않았다. 다시 그려도 남는다.
var selected: String = ""
## 마우스로 가리킨 아이템 칸의 이름과, 마우스나 포커스로 마지막에 가리킨 칸의 이름. 고르기 전에도 설명 칸이 비지 않게 한다.
var pointed: String = ""
var _last_pointed: String = ""
## 설명 칸을 마지막으로 그릴 때 보인 칸.
var _drawn_cell: String = ""
## 설명 칸에서 효과의 조건을 펼쳤는지.
var fold: ItemComparison.Detail = ItemComparison.Detail.FOLDED
## 굴리는 동안처럼 입력을 받지 않는 때. 버튼을 모두 끄지 않고 눌러도 아무 일이 없게 한다.
var locked: bool = false


func open(facility: HubRules) -> void:
	rules = facility


func _ready() -> void:
	# CanvasLayer 아래라 테마를 상속받지 못한다.
	theme = UI_THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = VOID_COLOR
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(margin)
	var layout: VBoxContainer = UiType.column([], 4)
	margin.add_child(layout)
	title_label = UiType.title(_title())
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold = GoldAmount.new()
	gold.name = "Gold"
	tooltip.attach(gold)
	menu_button = make_button(tr("[Esc] 메뉴"), "MenuButton")
	menu_button.pressed.connect(menu_requested.emit)
	layout.add_child(UiType.row([title_label, gold, menu_button], 12))
	body = UiType.row([], 4)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel = make_panel()
	detail = UiType.column([], 2)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 긴 설명이 본문을 밀어 올리지 않게 자리의 높이를 고정하고, 넘치면 스크롤한다. 적을 것이 없으면 자리만 남기고 칸을 숨긴다.
	var slot: MarginContainer = MarginContainer.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.custom_minimum_size.y = DETAIL_HEIGHT
	slot.add_child(detail_panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(detail)
	detail_panel.add_child(scroll)
	leave_button = make_button(tr("정비로 이동"), "Leave")
	leave_button.theme_type_variation = &"AccentButton"
	leave_button.custom_minimum_size = Vector2(132, 26)
	leave_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	leave_button.pressed.connect(func() -> void:
		if not locked:
			left.emit())
	_place(layout, [body, slot, leave_button])
	tooltip.format = ItemCell.format_tooltip
	tooltip.shown_elsewhere = ItemCell.is_item
	tooltip.place = _tooltip_spot
	add_child(tooltip)
	refresh()
	focus_first()


## 화면을 다시 그린다. 포커스는 같은 이름의 칸이나 버튼에 돌려주고, 없으면 처음 자리로 간다.
func refresh() -> void:
	var focused_name: String = _focused_name()
	# 칸을 새로 만드는 동안 사라지는 칸이 포커스를 잃으며 설명 칸을 또 그리지 않게 한다.
	pointed = ""
	cells = ButtonGroup.new()
	_empty(body)
	gold.show_amount(rules.loot.gold)
	_fill_body()
	_redraw_detail()
	_restore_focus(focused_name)


## 아래 설명 칸만 다시 그린다. 본문의 칸과 포커스는 그대로다.
func refresh_detail() -> void:
	var focused_name: String = _focused_name()
	_redraw_detail()
	_restore_focus(focused_name)


func _redraw_detail() -> void:
	_drawn_cell = shown_cell()
	_empty(detail)
	_fill_detail()
	(detail.get_parent() as ScrollContainer).scroll_vertical = 0
	detail_panel.visible = detail.get_child_count() > 0


func _empty(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _focused_name() -> String:
	var focused: Control = get_viewport().gui_get_focus_owner()
	return String(focused.name) if focused != null and is_ancestor_of(focused) else ""


func _restore_focus(focused_name: String) -> void:
	if focused_name.is_empty():
		return
	var same: Control = find_child(focused_name, true, false) as Control
	if same != null and same.focus_mode == Control.FOCUS_ALL and not (same is Button and (same as Button).disabled):
		same.grab_focus()
	else:
		focus_first()


## 화면을 열 때의 포커스. `보상 확인`을 연달아 누르다 시설을 지나치지 않게 `정비로 이동`에는 두지 않는다.
func focus_first() -> void:
	var first: Control = _first_focus()
	(first if first != null else leave_button).grab_focus()


## 칸 하나를 고르거나 고르지 않은 상태로 돌린다.
func choose(cell_name: String) -> void:
	if locked:
		# 눌린 칸은 ButtonGroup이 고른 모양으로 바꿔 두므로 되돌린다.
		if cells.get_pressed_button() != null:
			cells.get_pressed_button().set_pressed_no_signal(false)
		return
	selected = cell_name
	# 마우스가 다른 아이템 위에 놓여 있어도 방금 고른 것을 보인다.
	pointed = ""
	# 누른 칸은 ButtonGroup이 이미 고른 모양으로 바꿨다. 코드에서 부른 때도 같게 한다.
	var cell: Button = body.find_child(cell_name, true, false) as Button if not cell_name.is_empty() else null
	if cell != null:
		cell.button_pressed = true
	elif cells.get_pressed_button() != null:
		cells.get_pressed_button().set_pressed_no_signal(false)
	refresh_detail()


## 설명을 둘 자리. 위에 자리가 없으면 아래에 둔다. 판의 아래 끝에 닿은 칸은 옆에 두어, 그 아래 판과 설명 칸의 제목을 가리지 않는다.
func _tooltip_spot(target: Control, tooltip_size: Vector2) -> Vector2:
	var bounds: Rect2 = tooltip.room()
	var rect: Rect2 = target.get_global_rect()
	var above: float = rect.position.y - tooltip_size.y - 4
	if above >= bounds.position.y:
		return Vector2(rect.position.x, above)
	var panel: Node = target.get_parent()
	while panel != null and panel != body and not panel is PanelContainer:
		panel = panel.get_parent()
	if not panel is PanelContainer or (panel as Control).get_global_rect().end.y - rect.end.y > PANEL_EDGE:
		return Vector2(rect.position.x, rect.end.y + 4)
	var beside: float = rect.end.x + 4
	if beside + tooltip_size.x > bounds.end.x:
		beside = rect.position.x - tooltip_size.x - 4
	return Vector2(beside, minf(rect.position.y, detail_panel.global_position.y - tooltip_size.y - 4))


## 제목 줄 아래에 본문, 설명 칸, `정비로 이동`을 차례로 놓는다. 본문을 더 길게 쓰는 시설은 자리를 바꾼다.
func _place(layout: VBoxContainer, parts: Array[Control]) -> void:
	for part: Control in parts:
		layout.add_child(part)


## 시설의 이름.
func _title() -> String:
	return ""


## body에 이 시설의 본문을 채운다.
func _fill_body() -> void:
	pass


## detail에 고른 것의 설명과 그 동작 버튼을 채운다.
func _fill_detail() -> void:
	pass


## 처음 포커스를 둘 칸. 없으면 null이다.
func _first_focus() -> Control:
	return null


func make_button(text: String, node_name: String) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	button.name = node_name
	button.text = text
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tooltip.attach(button)
	return button


## 처음 온 사람도 어디부터 볼지 알게, 판마다 할 일의 순서를 금색 숫자와 짧은 이름으로 단다.
func make_step(order: int, text: String) -> HBoxContainer:
	return UiType.row([make_step_mark(order), UiType.subject(text)], 5)


## 할 일의 순서만. 소제목이 버튼의 말과 겹치는 자리에 쓴다.
func make_step_mark(order: int) -> PanelContainer:
	var mark: PanelContainer = PanelContainer.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.custom_minimum_size = Vector2(STEP_SIDE, STEP_SIDE)
	var face: StyleBoxFlat = StyleBoxFlat.new()
	face.bg_color = UiType.HEADING_BAR_COLOR
	mark.add_theme_stylebox_override("panel", face)
	var number: Label = UiType.value(str(order))
	number.add_theme_color_override("font_color", VOID_COLOR)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_child(number)
	return mark


## 설명 칸 오른쪽에 적는, 할 수 없는 이유. 한 줄로 두면 영어에서 설명이 좁아져 잘리거나 화면 폭을 넘어 `정비로 이동`을 밀어내므로 버튼 폭 안에서 줄을 바꾼다(#1183).
func make_blocker(reason: String) -> Label:
	var why: Label = UiType.wrapped(UiType.body(reason))
	why.name = "Blocker"
	why.custom_minimum_size.x = ACTION_WIDTH
	why.add_theme_color_override("font_color", UiType.BAD_COLOR)
	return why


## 정비 화면과 같은 판. 고른 판은 금색 테두리다.
func make_panel(accent: bool = false, padding: int = 6) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	paint_panel(panel, accent, padding)
	return panel


func paint_panel(panel: PanelContainer, accent: bool, padding: int = 6) -> void:
	var style: StyleBoxTexture = UI_THEME.get_stylebox("panel", "HudAccentFrame" if accent else "HudPanel").duplicate() as StyleBoxTexture
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", style)


## 누르면 고르는 아이템 칸. 이름이 selected와 같으면 고른 모양이다.
func item_cell(node_name: String, item: Dictionary, frame: String = "slot_inset") -> Button:
	var cell: Button = ItemCell.create(node_name, rules.loot, item, tooltip, cells, frame)
	cell.set_pressed_no_signal(node_name == selected)
	cell.pressed.connect(choose.bind(node_name))
	watch(cell)
	return cell


## 아이템 칸을 가리키는 동안 설명 칸에 그 아이템을 보인다. 키보드로 옮기는 동안에는 고른 것의 버튼이 사라지지 않게 고른 것을 그대로 둔다.
func watch(cell: Button) -> void:
	if not ItemCell.is_item(cell):
		return
	var cell_name: String = cell.name
	cell.mouse_entered.connect(point_at.bind(cell_name))
	cell.focus_entered.connect(func() -> void:
		_last_pointed = cell_name
		_follow_pointer())
	cell.mouse_exited.connect(func() -> void:
		if pointed == cell_name:
			point_at(""))


func point_at(cell_name: String) -> void:
	pointed = cell_name
	if not cell_name.is_empty():
		_last_pointed = cell_name
	_follow_pointer()


## 보일 아이템이 바뀌었으면 설명 칸을 다시 그린다.
func _follow_pointer() -> void:
	if not is_inside_tree() or shown_cell() == _drawn_cell:
		return
	fold = ItemComparison.Detail.FOLDED
	var focused: Control = get_viewport().gui_get_focus_owner()
	var acting: bool = focused != null and detail_panel.is_ancestor_of(focused)
	_redraw_detail()
	if acting:
		# 설명 칸의 버튼이 사라지므로 포커스는 고른 칸에 둔다.
		_restore_focus(selected)


## 설명 칸에 보일 칸의 이름. 가리킨 것, 고른 것, 마지막으로 가리킨 것, 처음 칸의 순서다.
func shown_cell() -> String:
	var default_cell: Control = _first_focus()
	for cell_name: String in [pointed, selected, _last_pointed, String(default_cell.name) if default_cell != null else ""]:
		if not cell_name.is_empty() and body.find_child(cell_name, true, false) != null:
			return cell_name
	return ""


## 고르면 무엇이 되는지 알리는 줄. 아직 고르지 않은 아이템의 동작 버튼 자리에 둔다.
func make_pick_hint() -> HBoxContainer:
	return UiType.row([UiType.Glyph.new("mouse_left"), _dim_note(tr("선택"))], 5)


func _dim_note(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", UiType.DIM_COLOR)
	return label


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not HoverTooltip.is_detail_key(event) or detail_panel.find_child(ItemComparison.FOLD, true, false) == null:
		return
	fold = ItemComparison.Detail.OPEN if fold == ItemComparison.Detail.FOLDED else ItemComparison.Detail.FOLDED
	refresh_detail()
	get_viewport().set_input_as_handled()
