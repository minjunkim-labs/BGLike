class_name CombatSkillTreeView
extends Control
## 정비 화면의 스킬 트리. 스킬마다 칸 하나이고 줄로 순서를 잇는다. 배운 길은 금색, 지금 포인트를 쓸 수 있는 칸에는 초록 ▲가 붙는다.
## 상태는 셋이다. 배운 스킬은 제 색, 지금 배우거나 강화할 수 있는 스킬은 초록 테두리, 지금 찍지 못하는 스킬은 어둡다(2027-01-02).
## 앞의 둘은 볼록한 칸이라 눌린 버튼이나 꺼진 버튼으로 보이지 않는다.

const SLOT_SIDE: float = 28.0
## NEEDS 순서의 칸 가운데 x와 칸 위 y(논리 px). 세 직업의 모양이 같다.
const COLUMNS: Array[float] = [75.0, 226.0, 75.0, 226.0, 37.0, 113.0, 188.0, 264.0]
const ROWS: Array[float] = [1.0, 1.0, 53.0, 53.0, 105.0, 105.0, 105.0, 105.0]
## 옆에 스크롤 막대가 서도 드는 폭이다.
const TREE_SIZE: Vector2 = Vector2(302.0, 151.0)
## 이름 한 칸의 폭. 맨 아래 칸의 간격보다 3 넓지만 이웃한 두 이름이 함께 이만큼 길지는 않다.
const NAME_WIDTH: float = 79.0
const WIDE_NAME_WIDTH: float = 140.0
const LINE_COLOR: Color = Color("525e75")
const LEARNED_LINE_COLOR: Color = Color("e5a952")
const OPEN_TINT: Color = Color("8a939b")
const LOCKED_TINT: Color = Color("595959")
const LOCKED_NAME_COLOR: Color = Color("6e7787")

## NEEDS 순서의 칸.
var cells: Array[Button] = []
## 이 높이(논리 px) 아래에 걸친 칸은 그리지 않는다. 펼친 설명이 그 위를 덮는다.
var _bottom: float = INF
var _growth: CombatGrowth


func _init(growth: CombatGrowth, tooltip: HoverTooltip, group: ButtonGroup) -> void:
	_growth = growth
	name = "SkillTree"
	custom_minimum_size = TREE_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index: int in range(growth.tree().skills.size()):
		_add_skill(index, tooltip, group)
	_link_focus()


## 좌우는 같은 줄의 이웃, 위아래는 앞 스킬과 다음 스킬로 잇는다. 줄의 끝은 화면이 옆의 칸과 잇는다.
func _link_focus() -> void:
	for index: int in range(cells.size()):
		for side: Array in [[-1, SIDE_LEFT], [1, SIDE_RIGHT]]:
			var next: int = index + int(side[0])
			if next >= 0 and next < cells.size() and ROWS[next] == ROWS[index]:
				cells[index].set_focus_neighbor(side[1], cells[index].get_path_to(cells[next]))
		var parent: int = CombatSkillTree.NEEDS[index]
		if parent < 0:
			continue
		cells[index].focus_neighbor_top = cells[index].get_path_to(cells[parent])
		if cells[parent].focus_neighbor_bottom.is_empty():
			cells[parent].focus_neighbor_bottom = cells[parent].get_path_to(cells[index])


func _add_skill(index: int, tooltip: HoverTooltip, group: ButtonGroup) -> void:
	var skill: String = _growth.tree().skills[index]
	var known: bool = _growth.knows(skill)
	var upgraded: bool = _growth.is_upgraded(skill)
	var spendable: bool = _growth.can_spend_on(skill)
	var cell: Button = HoverTooltip.HoverButton.new()
	cell.name = "Skill%d" % index
	cell.position = Vector2(COLUMNS[index] - SLOT_SIDE / 2.0, ROWS[index])
	cell.custom_minimum_size = Vector2.ONE * SLOT_SIDE
	cell.toggle_mode = true
	cell.button_group = group
	cell.icon = CombatActionRules.skill_icon_of(skill, upgraded)
	cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_theme_constant_override("icon_max_width", CombatActionRules.ICON_SIZE)
	cell.material = UiType.PIXEL_ART
	ItemCell.tint(cell, Color.WHITE if known else OPEN_TINT if spendable else LOCKED_TINT)
	var frame: String = "slot_gold" if upgraded else "slot_ready" if spendable else "slot_raised" if known else "slot_idle"
	for state: String in ["normal", "disabled"]:
		cell.add_theme_stylebox_override(state, UiFrames.box(frame))
	cell.add_theme_stylebox_override("hover", UiFrames.box("slot_hover" if frame == "slot_idle" else frame + "_hover"))
	for state: String in ["pressed", "hover_pressed"]:
		cell.add_theme_stylebox_override(state, UiFrames.box("slot_ready_selected" if spendable and not upgraded else "slot_selected"))
	cell.add_theme_stylebox_override("focus", UiFrames.box("focus"))
	tooltip.attach(cell)
	if upgraded:
		cell.add_child(CombatEnhanceBadge.new())
	add_child(cell)
	cells.append(cell)
	var label: Label = UiType.body(CombatActionRules.skill_name(skill, _growth))
	label.name = "SkillName%d" % index
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", UiType.LIT_COLOR if upgraded else UiType.TEXT_COLOR if known
		else UiType.DIM_COLOR if spendable else LOCKED_NAME_COLOR)
	var width: float = NAME_WIDTH if index >= 4 else WIDE_NAME_WIDTH
	if CombatSkillCard.UI_THEME.default_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > width:
		label.theme_type_variation = &"NoteLabel"
	add_child(label)
	label.size.x = width
	label.position = Vector2(COLUMNS[index] - width / 2.0, ROWS[index] + SLOT_SIDE + 3.0).round()
	if spendable:
		var mark: UiType.Glyph = UiType.Glyph.new("up", UiType.GOOD_COLOR)
		mark.name = "Spend%d" % index
		mark.position = cell.position + Vector2(SLOT_SIDE + 5.0, 5.0)
		add_child(mark)


## 높이 아래에 이름까지 걸친 스킬을 칸, 이름, 표시, 잇는 줄까지 함께 감춘다. 이름 없는 그림만 남지 않는다.
func hide_below(bottom: float) -> void:
	_bottom = bottom
	for index: int in range(cells.size()):
		var covered: bool = _is_covered(index)
		cover(cells[index], covered)
		cover(get_node("SkillName%d" % index) as Label, covered)
		var mark: Control = get_node_or_null("Spend%d" % index)
		if mark != null:
			cover(mark, covered)
	queue_redraw()


## 자리와 초점은 그대로 두고 보이지 않고 눌리지 않게만 한다.
static func cover(part: Control, covered: bool) -> void:
	part.modulate.a = 0.0 if covered else 1.0
	for button: Node in ([part] if part is Button else part.find_children("*", "Button", true, false)):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE if covered else Control.MOUSE_FILTER_STOP


func _is_covered(index: int) -> bool:
	var label: Label = get_node("SkillName%d" % index)
	return label.position.y + label.get_combined_minimum_size().y > _bottom


## 배우지 않은 길을 먼저 그려, 갈라지는 곳에서 배운 길이 위에 오게 한다.
func _draw() -> void:
	var needs: Array[int] = CombatSkillTree.NEEDS
	for learned: bool in [false, true]:
		for index: int in range(needs.size()):
			if needs[index] < 0 or _is_covered(index) or _growth.knows(_growth.tree().skills[index]) != learned:
				continue
			var color: Color = LEARNED_LINE_COLOR if learned else LINE_COLOR
			var from: Vector2 = Vector2(COLUMNS[needs[index]], ROWS[needs[index]] + 46.0)
			var to: Vector2 = Vector2(COLUMNS[index], ROWS[index])
			if from.x == to.x:
				draw_rect(Rect2(from.x - 1.0, from.y, 2.0, to.y - from.y), color)
				continue
			var turn: float = from.y + 3.0
			draw_rect(Rect2(from.x - 1.0, from.y, 2.0, 5.0), color)
			draw_rect(Rect2(minf(from.x, to.x) - 1.0, turn, absf(from.x - to.x) + 2.0, 2.0), color)
			draw_rect(Rect2(to.x - 1.0, turn, 2.0, to.y - turn), color)
