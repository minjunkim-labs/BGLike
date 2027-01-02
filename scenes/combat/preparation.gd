class_name CombatPreparation
extends ColorRect
## 승리 뒤 정비. 드래그로 옮기거나 칸 선택·상세 버튼으로 같은 동작을 실행한다 (#345).
## 왼쪽 탭으로 캐릭터를, 오른쪽 탭으로 가방과 스킬을 바꿔 본다. 능력치 주사위 강화와 스킬 포인트도 여기서 쓴다(#1223).

signal finished
## `[Esc] 메뉴`를 눌렀을 때.
signal menu_requested
## 화면 단계·보상·가방·장비·물약이 바뀌어 다시 그린 뒤. 전투가 자동 저장한다(#282). 칸 선택과 확인 창은 바꾸지 않는다.
signal changed

## 확인 창 모양은 프로젝트 공용 테마에서 가져온다(#262).
const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
## 빈 물약 칸에 보이는 빈 병(16 논리 px 그림의 32px 원본).
const EMPTY_BOTTLE: Texture2D = preload("res://scenes/combat/art/icons/items/bottle_empty_pip.png")
## 빈 장비 칸에 흐리게 비치는 그림.
const EMPTY_ICON_TINT: Color = Color(Color("596680"), 0.45)
## 캐릭터 패널의 폭과, 그 안에서 글자 줄과 장비 칸이 시작하는 x(논리 px).
const UNIT_WIDTH: float = 297.0
## 위 두 패널의 높이. 스킬 트리 세 줄이 이름까지 다 보이는 만큼이고, 나머지는 아래 설명 칸이 쓴다.
const MAIN_HEIGHT: float = CombatSkillTreeView.TREE_SIZE.y + 6.0
const LAYOUT_GAP: float = 4.0
const CARD_TEXT_X: float = 80.0
const CARD_SLOT_X: float = 211.0
## 여섯 능력치가 한 줄에 선다.
const ABILITY_SIZE: Vector2 = Vector2(46.0, 70.0)
const ABILITY_STEP: float = 47.0
const HEALTH_BAR_WIDTH: float = 120.0
const PANEL_PADDING: int = 6
## 설명 칸의 위아래 여백. 접은 설명은 영어에서도 위로 자라지 않고 제자리에 든다.
const DETAIL_PADDING: int = 5
## 되돌릴 수 없는 강화를 두 번 누르지 않게, 쓴 뒤 이만큼은 다시 쓰지 않는다(ms).
const SPEND_GUARD_MSEC: int = 350
## 회복할 막을 알리는 띠의 바탕.
const RECOVERY_GROUND: Color = Color(Color("090b0e"), 0.85)
const TEXT_COLOR: Color = Color("f2e9d8")
const DIM_COLOR: Color = Color("9aa3b2")
## 강조 단일 색(DESIGN.md의 「글자와 강조」, #911).
const GOLD_COLOR: Color = Color("e5a952")
const LINE_COLOR: Color = Color("3a4354")
## 못 끼는 장비를 고른 칸의 면.
const UNFIT_COLOR: Color = Color("4a1d24")
const POSITIVE_COLOR: Color = Color("4ade80")
const DOWN_COLOR: Color = Color("ef4444")
const VOID_COLOR: Color = Color("0d0f14")
## 확인 창 글의 폭(논리 px). 640 화면 안에 들고, 가장 긴 유니크 설명도 몇 줄로 접힌다.
const CONFIRMATION_TEXT_WIDTH: float = 336.0
## 화면 가장자리 여백(논리 px).
const SCREEN_MARGIN: int = 7
const TOP_MARGIN: int = 5


## 쓸 수 있는 강화와 포인트의 수. 장비 비교의 `▲1`과 헷갈리지 않게 초록 네모에 적는다.
class CountBadge extends PanelContainer:
	func _init(count: int) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		custom_minimum_size = Vector2(14, 14)
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = UiType.GOOD_COLOR
		style.border_color = Color("090b0e")
		style.set_border_width_all(1)
		style.content_margin_left = 2.0
		style.content_margin_right = 1.0
		style.content_margin_top = -1.0
		style.content_margin_bottom = -1.0
		add_theme_stylebox_override("panel", style)
		var number: Label = UiType.value(str(count))
		number.add_theme_color_override("font_color", VOID_COLOR)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(number)


var state: CombatPreparationState = CombatPreparationState.new()
var loot: CombatLoot:
	get: return state.loot
	set(value): state.loot = value
var party: Array[CombatUnit]:
	get: return state.party
	set(value): state.party = value
var rewards: Array[Dictionary]:
	get: return state.rewards
	set(value): state.rewards = value
## 승리 때 줍지 않아 사라진 상자 아이템 수. 정비 화면에서 알린다.
var lost_floor_items: int:
	get: return state.lost_floor_items
	set(value): state.lost_floor_items = value
var final_stage: bool:
	get: return state.final_stage
	set(value): state.final_stage = value
var last_in_act: bool:
	get: return state.last_in_act
	set(value): state.last_in_act = value
## 첫 전투 전에 연 정비인지(디버그 테스트 진입). 마치면 다음 스테이지가 아니라 이 스테이지의 전투 준비로 간다.
var before_battle: bool = false
## 마치면 거점 시설이 열리는지. 어느 시설인지는 도착해야 안다.
var hub_next: bool:
	get: return state.hub_next
	set(value): state.hub_next = value
var title_label: Label
var run_track: CombatRunTrack = CombatRunTrack.new(true)
var hint_label: Label
var enable_button: Button
## 캐릭터 탭 줄과 지금 보는 캐릭터의 패널.
var tabs: HBoxContainer
var unit_panel: PanelContainer
## 스킬 탭을 열면 배운 스킬 수가 보이는 줄.
var skill_count: HBoxContainer
var menu_button: Button
## 받지 않은 보상과 공용 가방 칸, 또는 지금 보는 캐릭터의 스킬 트리.
var content: VBoxContainer
## 설명 칸의 자리. 패널은 글이 길면 이보다 위로 자란다.
var detail_slot: Control
var detail_panel: PanelContainer
var detail: VBoxContainer
var continue_button: Button
var discard_dialog: ConfirmationDialog
var potion_notice: Label
var bag_notice: Label
var lost_notice: Label
var skip_confirmation: CheckBox
var confirmation_text: Label
## 정비를 마치면 남은 것이 어디로 가는지 한 줄씩 적는 곳.
var confirmation_rows: VBoxContainer
var _cells: ButtonGroup
## 이번 승리로 받은 골드. 이미 가진 골드에 더해져 있고, 0이면 보이지 않는다(3막, #1165).
var gold_earned: int = 0
## 두 열의 맨 아래 줄 칸(가방 칸, 가방이 비면 보상 칸, 마지막 캐릭터의 물약 칸). 방향키 아래로 상세 패널의 동작 버튼에 간다(#272).
var _exits: Array[Button] = []
## 버튼의 설명. 호버와 키보드·컨트롤러 포커스에 스킬 바와 같은 모양·시점으로 띄운다(#274). 아이템, 능력치, 스킬은 눌러야 아래 칸에 나온다.
var _tooltip: HoverTooltip = HoverTooltip.new()
var _drag_targets: Array[Control] = []
## 마우스나 포커스가 놓인 칸. 비었으면 고른 칸을 대신 쓴다. 이 아이템을 받을 수 있는 캐릭터의 카드와 칸을 초록 테두리로 알린다. 설명 칸은 바꾸지 않는다.
var _pointed: Control
## 지금 고른 칸이 플레이어가 누른 것이 아니라 화면이 먼저 골라 둔 것인지. 이때는 받을 수 있는 곳을 밝히지 않는다.
var _auto_picked: bool = false
## 설명 칸에서 효과의 조건을 펼쳤는지.
var _fold: ItemComparison.Detail = ItemComparison.Detail.FOLDED
## 지금 보는 캐릭터의 번호와, 오른쪽에 스킬 트리를 보이는지.
var _shown_ally: int = 0
var _skills_open: bool = false
## 한 픽셀이 되지 못해 다음 프레임으로 넘긴 스크롤.
var _scroll_rest: float = 0.0
var _last_spent: int = -SPEND_GUARD_MSEC
var _last_received: int = -SPEND_GUARD_MSEC


func _ready() -> void:
	# 이 노드는 CanvasLayer 아래라 테마를 상속받지 못한다. 정비 화면 전체가 공용 테마를 쓴다.
	theme = UI_THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = VOID_COLOR
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	margin.add_theme_constant_override("margin_top", TOP_MARGIN)
	add_child(margin)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", int(LAYOUT_GAP))
	margin.add_child(layout)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	layout.add_child(top)
	title_label = Label.new()
	title_label.theme_type_variation = &"TitleLabel"
	top.add_child(title_label)
	run_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(run_track)
	var top_gap: Control = Control.new()
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_gap)
	enable_button = add_button(top, tr("정비를 마칠 때 다시 묻기"), "EnableConfirmation")
	enable_button.pressed.connect(func() -> void:
		state.enable_finish_confirmation()
		enable_button.hide()
		_refresh_run_track()
		continue_button.grab_focus())
	menu_button = add_button(top, tr("[Esc] 메뉴"), "MenuButton")
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(menu_requested.emit)
	# 탭과 그 아래 패널은 한 덩어리로 보이게 붙인다.
	var middle: VBoxContainer = VBoxContainer.new()
	middle.add_theme_constant_override("separation", 0)
	layout.add_child(middle)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	middle.add_child(tabs)
	var main: HBoxContainer = HBoxContainer.new()
	main.custom_minimum_size.y = MAIN_HEIGHT
	main.add_theme_constant_override("separation", 7)
	middle.add_child(main)
	unit_panel = _panel(main, LINE_COLOR, 0)
	unit_panel.name = "UnitPanel"
	unit_panel.custom_minimum_size.x = UNIT_WIDTH
	var items: PanelContainer = _panel(main, LINE_COLOR)
	# 가장 낮은 창에서도 보상 한 줄과 가방 두 줄이 스크롤 없이 들게 위아래 여백을 줄인다.
	var items_style: StyleBox = items.get_theme_stylebox("panel")
	items_style.content_margin_top = 3.0
	items_style.content_margin_bottom = 3.0
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	items.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 2)
	scroll.add_child(content)
	# 자리의 높이는 창만 정한다. 무엇을 고르거나 끌어도 위의 칸이 밀리지 않고, 넘치는 글은 위의 칸을 덮으며 위로 자란다.
	detail_slot = Control.new()
	detail_slot.name = "DetailSlot"
	detail_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(detail_slot)
	detail_panel = _panel(detail_slot, LINE_COLOR)
	detail_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 2)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 위의 칸을 다 덮고도 넘치면 스크롤한다(#900).
	var detail_scroll: ScrollContainer = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.follow_focus = true
	detail_scroll.add_child(detail)
	detail_panel.add_child(detail_scroll)
	detail.minimum_size_changed.connect(_fit_detail)
	detail_slot.resized.connect(_fit_detail)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(bottom)
	lost_notice = _label(bottom, "", DIM_COLOR)
	lost_notice.name = "LostFloorItems"
	lost_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lost_notice.hide()
	bag_notice = _label(bottom, "", TEXT_COLOR)
	bag_notice.name = "BagNotice"
	bag_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bag_notice.hide()
	# 진행 버튼을 누르기 전에 눈에 띄도록 목록 끝이 아니라 버튼 옆에 둔다.
	potion_notice = _label(bottom, "", GOLD_COLOR)
	potion_notice.name = "UnassignedPotionNotice"
	potion_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	potion_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	potion_notice.hide()
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.theme_type_variation = &"AccentButton"
	continue_button.custom_minimum_size = Vector2(132, 26)
	continue_button.pressed.connect(advance)
	bottom.add_child(continue_button)
	resized.connect(_refresh_run_track)
	# 펼친 스킬의 규칙은 창 폭에 맞춰 줄을 나눠 두므로, 창이 바뀌면 다시 나눈다.
	resized.connect(func() -> void:
		if is_visible_in_tree() and _fold == ItemComparison.Detail.OPEN and state.selected_kind == "skill":
			_redraw_detail())
	# 끄는 동안의 안내. 위 줄에 두면 줄이 늘어 화면 전체가 밀리므로(2027-01-02), 아래 줄의 안내 자리에 겹쳐 한 줄로 띄운다.
	hint_label = _label(self, "", TEXT_COLOR, false)
	hint_label.name = "DragHint"
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.offset_left = SCREEN_MARGIN
	hint_label.offset_right = -SCREEN_MARGIN - continue_button.custom_minimum_size.x - 8.0
	hint_label.offset_top = -SCREEN_MARGIN - continue_button.custom_minimum_size.y
	hint_label.offset_bottom = -SCREEN_MARGIN
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	discard_dialog = ConfirmationDialog.new()
	discard_dialog.name = "Discard"
	discard_dialog.theme = UI_THEME
	discard_dialog.title = tr("정비 종료 확인")
	discard_dialog.ok_button_text = tr("마치기")
	discard_dialog.cancel_button_text = tr("돌아가기")
	discard_dialog.dialog_hide_on_ok = false
	discard_dialog.confirmed.connect(confirm_action)
	discard_dialog.canceled.connect(_hide_discard)
	# 숨긴 기본 글도 창 폭을 정하므로 긴 장비 설명이 창을 화면 밖으로 밀지 않게 줄바꿈한다.
	discard_dialog.dialog_autowrap = true
	discard_dialog.get_label().hide()
	var confirmation_content: VBoxContainer = VBoxContainer.new()
	discard_dialog.add_child(confirmation_content)
	confirmation_rows = VBoxContainer.new()
	confirmation_rows.name = "Leftovers"
	confirmation_content.add_child(confirmation_rows)
	confirmation_text = _label(confirmation_content, "")
	confirmation_text.custom_minimum_size.x = CONFIRMATION_TEXT_WIDTH
	skip_confirmation = CheckBox.new()
	skip_confirmation.name = "SkipConfirmation"
	skip_confirmation.text = tr("더 이상 이 메시지를 띄우지 않음")
	confirmation_content.add_child(skip_confirmation)
	UiText.prepare_dialog(discard_dialog)
	add_child(discard_dialog)
	UiText.shade_behind(discard_dialog)
	_tooltip.hidden_when = func() -> bool: return discard_dialog.visible or get_viewport().gui_is_dragging()
	_tooltip.format = ItemCell.format_tooltip
	_tooltip.shown_elsewhere = ItemCell.is_item
	add_child(_tooltip)
	hide()


func open_rewards(
	model: CombatLoot, allies: Array[CombatUnit], drops: Array[Dictionary],
	is_final: bool, is_last_in_act: bool, lost_drops: int = 0, earned: int = 0
) -> void:
	if visible or not state.open(model, allies, drops, is_final, is_last_in_act, lost_drops):
		return
	gold_earned = earned
	_shown_ally = 0
	_skills_open = false
	_fold = ItemComparison.Detail.FOLDED
	show()
	refresh()
	# 거점에서 얻은 것을 끼는 정비는 `정비로 이동`을 두 번 눌러 지나치지 않게 가방부터 가리킨다.
	var bought: Control = find_child("BagItem0", true, false) as Control if last_in_act and not hub_next and not final_stage and drops.is_empty() else null
	(bought if bought != null else continue_button).grab_focus()


## 보상 없이 가방의 장비만 끼는 정비를 연다. `before_battle`은 마친 뒤 전투가 끈다.
func open_before_battle(model: CombatLoot, allies: Array[CombatUnit]) -> void:
	before_battle = true
	var no_rewards: Array[Dictionary] = []
	open_rewards(model, allies, no_rewards, false, false)


func advance() -> void:
	if not visible or discard_dialog.visible:
		return
	match state.request_continue():
		CombatPreparationState.ContinueOutcome.CONFIRM_FINISH:
			var lines: PackedStringArray = []
			_list_leftovers()
			var unassigned_potions: int = state.unassigned_bag_potion_count()
			if unassigned_potions > 0:
				lines.append(tr("가방의 물약 %d개: 물약 칸에 넣어야 사용 가능") % unassigned_potions)
			discard_dialog.title = tr("정비 종료 확인")
			discard_dialog.ok_button_text = tr("마치기")
			UiFrames.paint_button(discard_dialog.get_ok_button(), "button", 6)
			discard_dialog.dialog_text = "\n".join(lines)
			skip_confirmation.button_pressed = false
			skip_confirmation.show()
			_show_confirmation()
		CombatPreparationState.ContinueOutcome.BAG_SHORTAGE:
			_hide_discard()
			_show_bag_shortage()
		CombatPreparationState.ContinueOutcome.FINISHED:
			_hide_discard()
			hide()
			finished.emit()


## 쓰지 않은 강화와 포인트, 받지 않은 보상이 어디로 가는지. 잃는 것이 없음을 알린다.
func _list_leftovers() -> void:
	_clear(confirmation_rows)
	for unit: CombatUnit in state.units_with_leftovers():
		var counts: Array[Control] = [ItemComparison.face(unit), UiType.body(unit.get_short_name())]
		for left: Array in [[tr("주사위 강화"), unit.growth.usable_die_upgrades()], [tr("스킬 포인트"), unit.growth.usable_skill_points()]]:
			if left[1] > 0:
				counts.append(_dim(left[0]))
				counts.append(UiType.value(str(left[1])))
		_add_leftover(counts, tr("다음 정비로"))
	if not rewards.is_empty():
		_add_leftover([UiType.icon(item_icon(rewards[0], null), ItemComparison.FACE_SIDE), _dim(tr("받지 않은 보상")),
			UiType.value(str(rewards.size()))], tr("가방으로"), state.bag_shortage())


## 가방에 다 들어가지 않으면 가는 곳 대신 모자란 칸 수를 적는다. 이때 마치기는 정비를 끝내지 않는다.
func _add_leftover(parts: Array[Control], goes_to: String, missing: int = 0) -> void:
	var left: HBoxContainer = UiType.row(parts, 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var target: Label = UiType.body(goes_to if missing <= 0 else "! " + tr("가방 %d칸 부족") % missing)
	if missing > 0:
		target.add_theme_color_override("font_color", UiType.BAD_COLOR)
	# 화살표가 줄마다 같은 자리에 서게 한다.
	for words: String in [tr("다음 정비로"), tr("가방으로")]:
		target.custom_minimum_size.x = maxf(target.custom_minimum_size.x, UI_THEME.default_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	confirmation_rows.add_child(UiType.row([left, UiType.Glyph.new("then", UiType.DIM_COLOR), target], 6))


func _dim(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", DIM_COLOR)
	return label


func _show_confirmation() -> void:
	confirmation_text.text = discard_dialog.dialog_text
	confirmation_text.visible = not confirmation_text.text.is_empty()
	# 창 크기를 정하기 전에 이 폭에서 줄바꿈한 높이를 잰다.
	confirmation_text.size.x = CONFIRMATION_TEXT_WIDTH
	discard_dialog.exclusive = true
	discard_dialog.popup_centered(Vector2i(360, 120))
	# 연속 Enter 입력으로도 파괴적 결정을 확정하지 않게 돌아가기를 기본 선택한다.
	discard_dialog.get_cancel_button().grab_focus()


func request_discard(index: int) -> void:
	if not visible or discard_dialog.visible or not state.request_discard(index):
		return
	_clear(confirmation_rows)
	discard_dialog.title = tr("가방 아이템 버리기")
	discard_dialog.ok_button_text = tr("버리기")
	UiFrames.paint_button(discard_dialog.get_ok_button(), "button_danger", 6)
	discard_dialog.dialog_text = tr("%s\n1개를 버립니다. 되돌릴 수 없습니다.") % loot.describe(loot.bag[index])
	skip_confirmation.hide()
	_show_confirmation()


func confirm_action() -> void:
	if not discard_dialog.visible:
		return
	var skip_next: bool = skip_confirmation.button_pressed
	var outcome: CombatPreparationState.ConfirmOutcome = state.confirm_pending(skip_next)
	_hide_discard()
	match outcome:
		CombatPreparationState.ConfirmOutcome.FINISHED:
			hide()
			finished.emit()
		CombatPreparationState.ConfirmOutcome.BAG_SHORTAGE:
			_show_bag_shortage()
		CombatPreparationState.ConfirmOutcome.DISCARDED:
			refresh()
			continue_button.grab_focus()


func _hide_discard() -> void:
	# Godot 4.7.2 접근성이 제거 중인 exclusive child에 포커스를 보내지 않게 한다.
	discard_dialog.exclusive = false
	discard_dialog.hide()
	state.cancel_confirmation()


func _show_bag_shortage() -> void:
	var missing: int = state.bag_shortage()
	if missing <= 0:
		return
	bag_notice.text = tr_n("가방이 %d칸 부족합니다.\n아이템을 장착하거나, 물약 칸에 넣거나, 버리세요.",
		"가방이 %d칸 부족합니다.\n아이템을 장착하거나, 물약 칸에 넣거나, 버리세요.", missing) % missing
	potion_notice.hide()
	lost_notice.hide()
	bag_notice.show()
	continue_button.grab_focus()


## 화면을 다시 그리고 자동 저장을 알린다. 상태를 바꾼 동작과 화면 단계 전환에서만 부른다.
func refresh() -> void:
	state.clear_selection()
	bag_notice.hide()
	_render()
	changed.emit()


## 지금 상태로 모두 다시 그린다. 고른 칸은 그대로 두고, 없으면 먼저 볼 칸을 골라 설명 칸이 비지 않게 한다.
func _render() -> void:
	if not state.has_selection():
		_pick_first()
	_drag_targets.clear()
	_pointed = null
	for parent: Node in [tabs, unit_panel, content]:
		_clear(parent)
	_cells = ButtonGroup.new()
	_exits.clear()
	_shown_ally = clampi(_shown_ally, 0, maxi(party.size() - 1, 0))
	title_label.text = tr("정비")
	continue_button.text = (tr("전투 준비") if before_battle
		else tr("3막 졸업") if final_stage else tr("거점으로") if hub_next else tr("다음 막 시작") if last_in_act
		else tr("다음 스테이지"))
	# 확인 창을 껐을 때만 다시 켜는 버튼을 보인다.
	enable_button.visible = not state.confirm_finish
	_refresh_run_track()
	_render_tabs()
	_render_unit(_shown_ally)
	if _skills_open:
		_render_skills()
	else:
		_render_bag()
	var unassigned_potions: int = state.unassigned_bag_potion_count()
	# 가방이 모자란다는 안내는 탭을 바꿔도 남아 자리를 비울 때까지 보인다.
	potion_notice.visible = unassigned_potions > 0 and not bag_notice.visible
	potion_notice.text = tr("가방의 물약 %d개: 물약 칸에 넣어야 사용 가능") % unassigned_potions
	lost_notice.visible = lost_floor_items > 0 and not bag_notice.visible
	lost_notice.text = tr_n("줍지 않은 아이템 %d개가 사라졌습니다", "줍지 않은 아이템 %d개가 사라졌습니다", lost_floor_items) % lost_floor_items
	_press_selected()
	_link_side_focus()
	_render_detail()
	_mark_receivers()


## 기하 탐색은 오른쪽 끝의 장비와 능력치에서 위의 탭으로 빠지므로, 오른쪽 판의 첫 칸으로 직접 잇는다.
func _link_side_focus() -> void:
	var cells: Array[Node] = content.find_children("*", "Button", true, false)
	if cells.is_empty():
		return
	for node_name: String in ["Armor%d" % _shown_ally, "Ability_health"]:
		var edge: Control = unit_panel.find_child(node_name, true, false) as Control
		edge.focus_neighbor_right = edge.get_path_to(cells[0])
	if _skills_open:
		# 트리의 줄마다 왼쪽 끝에서 옆의 장비와 능력치로 나간다.
		for row: Array in [["Skill0", "Armor%d" % _shown_ally], ["Skill2", "Ability_health"], ["Skill4", "Ability_health"]]:
			var skill: Control = content.find_child(row[0], true, false) as Control
			skill.focus_neighbor_left = skill.get_path_to(unit_panel.find_child(row[1], true, false))


func _clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## 다시 그린 뒤에도 고른 칸이 눌린 채로 남게 한다.
func _press_selected() -> void:
	for control: Control in _drag_targets:
		if control is Button and control.has_meta("slot") and _slot_of(control) == [state.selected_kind, state.selected_index, state.selected_slot]:
			(control as Button).set_pressed_no_signal(true)
			return


func shown_unit() -> CombatUnit:
	return party[_shown_ally]


## 캐릭터 탭을 연다. 플레이어가 고른 가방의 아이템과 능력치는 두 캐릭터를 견줄 수 있게 남기고, 화면이 골라 둔 것은 그 캐릭터의 것으로 다시 고른다.
func show_ally(index: int) -> void:
	if not visible or discard_dialog.visible or index < 0 or index >= party.size():
		return
	if _auto_picked or state.selected_kind in ["weapon", "armor", "potion", "skill"]:
		state.clear_selection()
	_shown_ally = index
	_render()
	(tabs.get_child(index) as Control).grab_focus()


## 오른쪽에 가방이나 스킬 트리를 연다.
func show_skills(open: bool) -> void:
	if not visible or discard_dialog.visible:
		return
	if _auto_picked or state.selected_kind in (["reward", "bag"] if open else ["skill"]):
		state.clear_selection()
	_skills_open = open
	(content.get_parent() as ScrollContainer).scroll_vertical = 0
	_render()
	(find_child("SkillTab" if open else "BagTab", true, false) as Control).grab_focus()


func _render_tabs() -> void:
	for index: int in range(party.size()):
		var unit: CombatUnit = party[index]
		var down: bool = unit.hit_points <= 0
		var face: TextureRect = ItemComparison.face(unit)
		if down:
			face.modulate = CombatPreparationDetail.DOWN_TINT
		var parts: Array[Control] = [face, UiType.as_subject(UiType.subject(_short_name(unit)), DOWN_COLOR if down else GOLD_COLOR if index == _shown_ally else TEXT_COLOR)]
		if down:
			var state_label: Label = UiType.body(tr("전투 불능"))
			state_label.name = "Down%d" % index
			state_label.add_theme_color_override("font_color", DOWN_COLOR)
			state_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			parts.append(state_label)
		else:
			var bar: ProgressBar = _health_bar(unit)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			parts.append(bar)
		var unspent: int = unit.growth.usable_die_upgrades() + unit.growth.usable_skill_points()
		if unspent > 0:
			parts.append(_badge("Unspent%d" % index, unspent))
		var tab: Button = _tab("Tab%d" % index, 146.0, parts, index == _shown_ally)
		_drag_slot(tab, "ally", index)
		tab.pressed.connect(show_ally.bind(index))
	# 두 탭은 아래 두 패널의 왼쪽 끝에 맞춘다.
	var gap: Control = Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.x = maxf(UNIT_WIDTH + 7.0 - party.size() * 150.0 - 4.0, 0.0)
	tabs.add_child(gap)
	var bag_label: Label = UiType.as_subject(UiType.subject(tr("가방")), TEXT_COLOR if _skills_open else GOLD_COLOR)
	_tab("BagTab", 84.0, [bag_label], not _skills_open).pressed.connect(show_skills.bind(false))
	var skill_parts: Array[Control] = [UiType.as_subject(UiType.subject(tr("스킬")), GOLD_COLOR if _skills_open else TEXT_COLOR)]
	var points: int = shown_unit().growth.usable_skill_points()
	if points > 0:
		skill_parts.append(_badge("UnspentPoints", points))
	_tab("SkillTab", 84.0, skill_parts, _skills_open).pressed.connect(show_skills.bind(true))
	skill_count = UiType.row([_dim(tr("배운 스킬")), UiType.value("%d/%d" % [shown_unit().growth.skill_count(), CombatGrowth.SKILL_LIMIT])], 5)
	skill_count.name = "SkillCount"
	skill_count.visible = _skills_open
	var space: MarginContainer = MarginContainer.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.add_theme_constant_override("margin_left", 6)
	space.add_child(skill_count)
	tabs.add_child(space)


func _badge(node_name: String, count: int) -> CountBadge:
	var badge: CountBadge = CountBadge.new(count)
	badge.name = node_name
	return badge


## 탭 하나. 열린 탭은 밝은 틀이다.
func _tab(node_name: String, width: float, parts: Array[Control], open: bool) -> Button:
	var tab: Button = HoverTooltip.HoverButton.new()
	tab.name = node_name
	tab.custom_minimum_size = Vector2(width, 23.0)
	if open:
		for style: String in ["normal", "pressed"]:
			tab.add_theme_stylebox_override(style, UiFrames.box("button_hover"))
	var row: HBoxContainer = UiType.row(parts, 5)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4.0
	row.offset_right = -6.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab.add_child(row)
	tabs.add_child(tab)
	return tab


## 보상과 가방. 이름과 수 옆에 이번에 받은 골드와 가진 골드를 적는다.
func _render_bag() -> void:
	if not rewards.is_empty():
		var heading: HBoxContainer = _shelf_heading(tr("보상"), str(rewards.size()))
		if gold_earned > 0:
			_shelf_gold(heading, tr("받은 골드"), "GoldEarned").show_gain(gold_earned)
		var reward_grid: GridContainer = _grid(content, 7)
		for index: int in range(rewards.size()):
			var reward: Button = _cell(reward_grid, rewards[index], "", "Item%d" % index, true)
			_drag_slot(reward, "reward", index)
			reward.pressed.connect(func() -> void: select_cell("reward", index))
			if loot.bag.is_empty() and index + reward_grid.columns >= rewards.size():
				_exits.append(reward)
	_shelf_gold(_shelf_heading(tr("가방"), "%d/%d" % [loot.bag.size(), loot.bag_limit()]), tr("가진 골드"), "Gold").show_amount(loot.gold)
	var bag_grid: GridContainer = _grid(content, 6)
	for index: int in range(loot.bag_limit()):
		if index < loot.bag.size():
			var bag_cell: Button = _cell(bag_grid, loot.bag[index], "", "BagItem%d" % index)
			_drag_slot(bag_cell, "bag", index)
			bag_cell.pressed.connect(func() -> void: select_cell("bag", index))
			if index + bag_grid.columns >= loot.bag.size():
				_exits.append(bag_cell)
		else:
			var empty: Panel = Panel.new()
			empty.custom_minimum_size = Vector2(36, 36)
			empty.add_theme_stylebox_override("panel", _themed_panel_style("SlotInset", 0))
			bag_grid.add_child(empty)
			empty.name = "EmptyBag%d" % index
			_drag_slot(empty, "empty_bag", index)


func _shelf_heading(title: String, count: String) -> HBoxContainer:
	var label: Label = UiType.body(title)
	label.add_theme_color_override("font_color", GOLD_COLOR)
	var number: Label = UiType.value(count)
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading: HBoxContainer = UiType.row([label, number], 5)
	content.add_child(heading)
	return heading


## 제목 줄의 오른쪽 끝에 무슨 골드인지와 함께 적는다.
func _shelf_gold(heading: HBoxContainer, title: String, node_name: String) -> GoldAmount:
	var amount: GoldAmount = GoldAmount.new()
	amount.name = node_name
	_tooltip.attach(amount)
	heading.add_child(_dim(title))
	heading.add_child(amount)
	return amount


func _render_skills() -> void:
	var tree: CombatSkillTreeView = CombatSkillTreeView.new(shown_unit().growth, _tooltip, _cells)
	content.add_child(tree)
	for index: int in range(tree.cells.size()):
		var cell: Button = tree.cells[index]
		_watch_pointer(cell, "skill", index)
		cell.pressed.connect(select_cell.bind("skill", index))
		if index >= 4:
			_exits.append(cell)


## 지금 보는 캐릭터: 초상과 HP, 물약과 장비, 여섯 능력치 버튼.
func _render_unit(index: int) -> void:
	var unit: CombatUnit = party[index]
	var down: bool = unit.hit_points <= 0
	# 카드에 놓아도 이 캐릭터가 받는다.
	_drag_slot(unit_panel, "ally", index)
	var area: Control = Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	unit_panel.add_child(area)
	var portrait_well: Panel = Panel.new()
	portrait_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_well.position = Vector2(7, 7)
	portrait_well.size = Vector2(64, 64)
	portrait_well.add_theme_stylebox_override("panel", _themed_panel_style("SlotInset", 0))
	area.add_child(portrait_well)
	var portrait: TextureRect = UiType.icon(CombatUnit.portrait_texture(unit.get_art_id()), 64.0)
	portrait.position = portrait_well.position
	if down:
		portrait.modulate = CombatPreparationDetail.DOWN_TINT
	area.add_child(portrait)
	var recovery: String = _recovery_text(unit)
	if not recovery.is_empty():
		_add_recovery_band(area, recovery, index, portrait_well)
	var health: HBoxContainer = _card_stat("hp", "HP", "%d/%d" % [unit.hit_points, unit.get_max_hit_points()])
	health.name = "HealthRow%d" % index
	health.position = Vector2(CARD_TEXT_X, 5)
	area.add_child(health)
	var bar: ProgressBar = _health_bar(unit)
	bar.name = "Health%d" % index
	bar.position = Vector2(CARD_TEXT_X, 22)
	bar.size.x = HEALTH_BAR_WIDTH
	area.add_child(bar)
	var vitals: HBoxContainer = UiType.row([_card_stat("ac", "AC", str(unit.get_armor_class())),
		_card_stat("movement", tr("이동력"), str(unit.get_movement()))], 12)
	vitals.name = "Vitals%d" % index
	vitals.position = Vector2(CARD_TEXT_X, 29)
	area.add_child(vitals)
	for slot: int in range(2):
		var kind: String = "armor" if slot == 1 else "weapon"
		var item: Dictionary = unit.armor if slot == 1 else unit.weapon
		var cell: Button = _cell(area, item, unit.get_art_id(), ("Armor%d" if slot == 1 else "Weapon%d") % index)
		cell.position = Vector2(CARD_SLOT_X + slot * 42.0, 7)
		if item.is_empty():
			var fitting: Array = loot.item_ids(kind).filter(func(id: String) -> bool: return loot.suits(unit, id))
			_show_empty_slot(cell, ItemCell.icon(loot, loot.make_item(fitting[0]), unit.get_art_id()),
				tr("방어구 없음") if slot == 1 else tr("무기 없음"))
		_drag_slot(cell, kind, index)
		cell.pressed.connect(func() -> void: select_cell(kind, index))
		var kind_name: Label = UiType.note(tr("방어구") if slot == 1 else tr("무기"))
		kind_name.add_theme_color_override("font_color", DIM_COLOR)
		kind_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		area.add_child(kind_name)
		kind_name.position = cell.position + Vector2(-3, 37)
		kind_name.size.x = 42.0
	_render_potions(area, unit, index)
	for ability: int in range(CombatUnit.ABILITY_IDS.size()):
		var button: Button = _ability_button(unit, ability as CombatUnit.Ability)
		button.position = Vector2(7.0 + ability * ABILITY_STEP, 79.0)
		area.add_child(button)
		_exits.append(button)


func _health_bar(unit: CombatUnit) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = unit.get_max_hit_points()
	bar.value = unit.hit_points
	bar.add_theme_stylebox_override("background", UiFrames.bar("bar_trough"))
	bar.add_theme_stylebox_override("fill", UiFrames.bar("bar_fill_low" if bar.ratio <= 0.3 else "bar_fill"))
	bar.custom_minimum_size.y = 5
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bar


func _render_potions(area: Control, unit: CombatUnit, index: int) -> void:
	var potions: HBoxContainer = HBoxContainer.new()
	potions.position = Vector2(CARD_TEXT_X, 50)
	potions.add_theme_constant_override("separation", 2)
	area.add_child(potions)
	potions.name = "Potions%d" % index
	potions.mouse_filter = Control.MOUSE_FILTER_STOP
	# 물약 줄은 놓는 곳이다. 끌기는 채운 물약 칸에서만 시작한다.
	_drag_slot(potions, "potion", index)
	# 입력 20 논리px 칸에 16 논리px 그림. 같은 0.5배 규칙의 32px 원본을 쓴다(#362).
	for slot: int in range(loot.potion_limit()):
		var id: String = unit.potions[slot] if slot < unit.potions.size() else ""
		var cell: Button = _cell(potions, {}, "", "PotionSlot%d_%d" % [index, slot])
		cell.custom_minimum_size = Vector2(20, 20)
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_theme_constant_override("icon_max_width", 16)
		if id.is_empty():
			# 물약 그림을 흐리게만 하면 찬 칸으로 읽힌다. 색 없는 빈 병을 그대로 보인다.
			cell.icon = EMPTY_BOTTLE
			cell.tooltip_text = tr("빈 물약 칸")
		else:
			cell.icon = load(loot.pip_icon_path(id)) as Texture2D
			cell.tooltip_text = loot.describe(loot.make_item(id))
			cell.set_meta(ItemCell.TIP_META, ItemCell.tip(loot, loot.make_item(id)))
			ItemCell.put_detail(cell, loot, [loot.make_item(id)])
		_drag_slot(cell, "potion", index, slot)
		cell.pressed.connect(func() -> void: select_cell("potion", index, slot))


## 능력치 하나의 그림, 이름, 주사위. 강화할 수 있으면 초록 ▲가 붙는다. 누르면 아래 칸에서 강화를 고른다.
func _ability_button(unit: CombatUnit, ability: CombatUnit.Ability) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	button.name = "Ability_" + CombatUnit.ABILITY_IDS[ability]
	button.size = ABILITY_SIZE
	button.custom_minimum_size = ABILITY_SIZE
	button.toggle_mode = true
	button.button_group = _cells
	for style: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style, UiFrames.box("slot_selected"))
	var picture: TextureRect = UiType.icon(CombatUnit.ability_icon(ability), 24.0)
	picture.position = Vector2(ABILITY_SIZE.x / 2.0 - 12.0, 6)
	button.add_child(picture)
	var name_label: Label = UiType.body(CombatUnit.ability_name(ability))
	name_label.name = "Name"
	name_label.add_theme_color_override("font_color", CombatUnit.ability_text_color(ability))
	# 칸보다 긴 이름(영어)은 작은 글자로, 그래도 넘으면 앞 세 글자로 줄이고 호버 설명에 다 적는다.
	if name_label.get_combined_minimum_size().x > ABILITY_SIZE.x - 4.0:
		name_label.theme_type_variation = &"NoteLabel"
	if UI_THEME.get_font("font", "NoteLabel").get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > ABILITY_SIZE.x - 4.0:
		button.tooltip_text = name_label.text
		name_label.text = name_label.text.left(3)
		_tooltip.attach(button)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	button.add_child(name_label)
	name_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_label.offset_top = 33.0
	var die: Label = UiType.value("d%d" % unit.get_ability_sides(ability))
	die.name = "Die"
	die.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(die)
	die.position = Vector2(0, 49)
	die.size.x = ABILITY_SIZE.x
	# 그림 오른쪽에 위에서부터 강화할 수 있다는 ▲, 절대성공의 별, 장비가 더한 값을 세운다.
	var marks: VBoxContainer = UiType.column([], 1)
	marks.name = "Marks"
	marks.position = Vector2(35, 5)
	if unit.growth.can_upgrade_die(ability):
		var mark: UiType.Glyph = UiType.Glyph.new("up", UiType.GOOD_COLOR)
		mark.name = "Upgradable"
		marks.add_child(mark)
	for face: int in range(unit.get_absolute_faces(ability)):
		marks.add_child(UiType.Glyph.new("star", UiType.LIT_COLOR))
	var modifier: int = unit.get_ability_modifier(ability)
	if modifier != 0:
		var change: Label = UiType.note("%+d" % modifier)
		change.add_theme_color_override("font_color", CombatActionRules.GOOD_COLOR if modifier > 0 else CombatActionRules.BAD_COLOR)
		marks.add_child(change)
	button.add_child(marks)
	_watch_pointer(button, "ability", ability)
	# 능력치 버튼 위에 놓아도 이 캐릭터가 받는다.
	button.set_drag_forwarding(func(_point: Vector2) -> Variant: return null,
		func(_point: Vector2, data: Variant) -> bool: return can_drop_item(data, "ally", _shown_ally),
		func(_point: Vector2, data: Variant) -> void: _drop_item(data, "ally", _shown_ally))
	button.pressed.connect(select_cell.bind("ability", ability))
	return button


## 빈 장비 칸은 글자 대신 들어갈 물건의 흐린 그림으로 무엇을 끼우는 칸인지 알린다.
func _show_empty_slot(cell: Button, icon: Texture2D, tip: String) -> void:
	cell.icon = icon
	cell.tooltip_text = tip
	ItemCell.tint(cell, EMPTY_ICON_TINT)


## 그림, 작고 흐린 이름, 수.
## 이 캐릭터의 HP가 언제 가득 차는지. 쓰러졌거나, 막을 깨서 바로 다음에 차는 때만 말한다. 마지막 막에는 찰 일이 없다.
func _recovery_text(unit: CombatUnit) -> String:
	if before_battle or final_stage or (unit.hit_points > 0 and not (last_in_act and unit.hit_points < unit.get_max_hit_points())):
		return ""
	var next_act: int = (_next_stage_index() - 1) / CombatRunTrack.STAGES_PER_ACT + 2
	return "" if next_act > CombatRunTrack.ACT_COUNT else tr("%d막에 회복") % next_act


## 초상의 아래쪽을 덮는 띠. 쓰러진 캐릭터의 어두운 초상 위에서도 읽힌다.
func _add_recovery_band(parent: Control, text: String, index: int, well: Control) -> void:
	var band: PanelContainer = PanelContainer.new()
	band.name = "Recovery%d" % index
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ground: StyleBoxFlat = StyleBoxFlat.new()
	ground.bg_color = RECOVERY_GROUND
	band.add_theme_stylebox_override("panel", ground)
	var words: Label = UiType.note(text)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_color_override("font_color", UiType.GOOD_COLOR)
	band.add_child(words)
	# 테마의 글꼴로 폭을 재도록 붙인 다음에 크기를 정한다.
	parent.add_child(band)
	band.size = Vector2(well.size.x - 4, 14)
	band.position = well.position + Vector2((well.size.x - band.size.x) / 2.0, well.size.y - 16).round()


func _card_stat(icon: String, title: String, value: String) -> HBoxContainer:
	var name_label: Label = UiType.note(title)
	name_label.add_theme_color_override("font_color", UiType.DIM_COLOR)
	return UiType.row([UiType.icon(CombatUnit.stat_icon(icon), 12.0), name_label, UiType.body(value)], 3)


func select_cell(kind: String, index: int, slot: int = -1) -> void:
	if state.select_item(kind, index, slot):
		_auto_picked = false
		_fold = ItemComparison.Detail.FOLDED
		_render_detail()
		_mark_receivers()


## 아무것도 고르지 않았을 때 먼저 골라 둘 칸. 스킬 탭은 포인트를 쓸 수 있는 첫 스킬, 가방 탭은 첫 보상, 가방의 첫 아이템, 낀 장비의 순서다.
func _pick_first() -> void:
	var slots: Array[Array] = []
	if _skills_open:
		slots.append(["skill", _first_open_skill()])
	slots.append_array([["reward", 0], ["bag", 0], ["weapon", _shown_ally], ["armor", _shown_ally], ["ability", shown_unit().get_attack_ability()]])
	var first: Array = slots[slots.find_custom(func(slot: Array) -> bool:
		return slot[0] in ["ability", "skill"] or not state.item_at(slot[0], slot[1]).is_empty())]
	state.select_item(first[0], first[1])
	_auto_picked = true
	_fold = ItemComparison.Detail.FOLDED


## 스킬 탭을 열었을 때 먼저 보일 칸. 포인트를 쓸 수 있는 첫 스킬이고, 없으면 맨 위다.
func _first_open_skill() -> int:
	var growth: CombatGrowth = shown_unit().growth
	return maxi(growth.tree().skills.find_custom(growth.can_spend_on), 0)


## 설명 칸 안쪽의 폭.
func detail_width() -> float:
	return size.x - (SCREEN_MARGIN + PANEL_PADDING) * 2.0


func _slot_of(control: Control) -> Array:
	if not is_instance_valid(control) or not control.has_meta("slot"):
		return []
	return [control.get_meta("drop_kind"), control.get_meta("drop_index"), control.get_meta("slot")]


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or discard_dialog.visible or not HoverTooltip.is_detail_key(event) or (detail.find_child(ItemComparison.FOLD, true, false) == null and state.selected_kind != "skill"):
		return
	_fold = ItemComparison.Detail.OPEN if _fold == ItemComparison.Detail.FOLDED else ItemComparison.Detail.FOLDED
	_redraw_detail()
	get_viewport().set_input_as_handled()
	_reveal_focus()


## 설명이 자리보다 길면 모자란 만큼 위로 키운다. 캐릭터와 가방의 탭까지는 덮지 않는다.
func _fit_detail() -> void:
	var missing: float = detail.get_combined_minimum_size().y + DETAIL_PADDING * 2.0 - detail_slot.size.y
	detail_panel.offset_top = -clampf(missing, 0.0, MAIN_HEIGHT + LAYOUT_GAP)
	_hide_covered()


## 자란 설명에 걸친 칸은 중간에서 잘려 보이지 않게 통째로 감춘다.
func _hide_covered() -> void:
	var top: float = detail_slot.global_position.y + detail_panel.offset_top if detail_panel.offset_top < 0.0 else INF
	for parent: Node in unit_panel.get_children() + content.get_children():
		if parent is CombatSkillTreeView:
			(parent as CombatSkillTreeView).hide_below(top - (parent as CombatSkillTreeView).global_position.y)
			continue
		for part: Node in parent.get_children():
			if part is Control:
				CombatSkillTreeView.cover(part as Control, (part as Control).get_global_rect().end.y > top)


## 키보드로 고른 칸이 덮이면 포커스를 보이는 곳, 열린 탭으로 옮긴다. 설명의 버튼으로 옮기면 이어서 누른 Enter가 포인트를 쓴다.
func _reveal_focus() -> void:
	# 줄바꿈까지 끝나 패널의 높이가 정해진 뒤에 본다.
	await get_tree().process_frame
	if not is_inside_tree() or _fold != ItemComparison.Detail.OPEN or not _is_hidden(get_viewport().gui_get_focus_owner()):
		return
	(find_child("SkillTab" if _skills_open else "BagTab", true, false) as Button).grab_focus()


func _is_hidden(control: Control) -> bool:
	while control != null and is_ancestor_of(control):
		if control.modulate.a == 0.0:
			return true
		control = control.get_parent() as Control
	return false


## 펼친 설명이 덮은 칸으로 옮겨 가거나 아이템을 끌면 접는다.
func _fold_detail() -> void:
	if _fold == ItemComparison.Detail.OPEN:
		_fold = ItemComparison.Detail.FOLDED
		_redraw_detail()


## 같은 것을 다른 모양으로 다시 그린다. 포커스는 다시 그린 같은 버튼으로 돌려준다.
func _redraw_detail() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	var acting: String = str(focused.name) if focused != null and detail.is_ancestor_of(focused) else ""
	_render_detail()
	if not acting.is_empty():
		var again: Control = detail.find_child(acting, true, false) as Control
		(again if again != null else continue_button).grab_focus()


func _render_detail() -> void:
	(detail.get_parent() as ScrollContainer).scroll_vertical = 0
	_clear(detail)
	var frame: StyleBoxTexture = _themed_panel_style("HudPanel" if _auto_picked else "HudAccentFrame", PANEL_PADDING)
	# 위의 칸을 덮을 때 비치지 않게 안을 채운다.
	frame.draw_center = true
	frame.content_margin_top = DETAIL_PADDING
	frame.content_margin_bottom = DETAIL_PADDING
	detail_panel.add_theme_stylebox_override("panel", frame)
	var kind: String = state.selected_kind
	var index: int = state.selected_index
	var slot: int = state.selected_slot
	var view: CombatPreparationDetail = CombatPreparationDetail.new(self, _fold == ItemComparison.Detail.OPEN)
	match kind:
		"ability":
			view.show_ability(index as CombatUnit.Ability)
		"skill":
			view.show_skill(shown_unit().growth.tree().skills[index])
		_:
			view.show_item(kind, index, slot, state.item_at(kind, index, slot))
	detail.add_child(view.root)
	_link_detail_focus(view.actions)
	# 높이가 그대로여도 새로 그린 칸을 다시 감춘다.
	_fit_detail.call_deferred()


## 상세 패널은 왼쪽 아래라 16:9 창의 기하 탐색이 가방 칸에서 진행 버튼으로 건너뛰고,
## 떨어져 있는 버튼 사이에서는 위 캐릭터 카드로 빠진다(#272). 그래서 이웃을 직접 잇는다.
## 아래 끝 칸 → 첫 버튼 → 진행 버튼, 위로는 반대로 고른 칸까지. 좌우는 버튼 순서대로, 끝에서 멈춘다(#248 스킬 바와 같다).
## 동작이 없으면 기하 탐색에 맡긴다.
func _link_detail_focus(buttons: Array[Button]) -> void:
	var selected: BaseButton = _cells.get_pressed_button()
	continue_button.focus_neighbor_top = (NodePath() if buttons.is_empty()
		else continue_button.get_path_to(buttons[0]))
	for cell: Button in _exits:
		cell.focus_neighbor_bottom = NodePath() if buttons.is_empty() else cell.get_path_to(buttons[0])
	for index: int in range(buttons.size()):
		var button: Button = buttons[index]
		button.focus_neighbor_left = button.get_path_to(buttons[maxi(index - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(buttons[mini(index + 1, buttons.size() - 1)])
		button.focus_neighbor_top = button.get_path_to(selected) if selected else NodePath()
		button.focus_neighbor_bottom = button.get_path_to(continue_button)


## 다음에 갈 곳까지 온 길. 3막 전체를 보이고, 옆의 버튼까지 자리가 모자라면(주로 영어) 다음에 갈 막만 보인다.
func _refresh_run_track() -> void:
	var now: int = _next_stage_index()
	var whole: Array[int] = []
	whole.assign(range(1, CombatRunTrack.ACT_COUNT + 1))
	run_track.show_acts(whole, now)
	var header: Control = run_track.get_parent() as Control
	if size.x > 0.0 and header.get_combined_minimum_size().x > size.x - SCREEN_MARGIN * 2.0:
		run_track.show_acts([CombatRunTrack.named_act(whole, now)], now)


## 다음에 갈 스테이지(1막 첫 스테이지가 0). 이 화면은 이긴 뒤에 열리므로 진행이 가리키는 곳의 다음이다.
func _next_stage_index() -> int:
	var index: int = CombatRunTrack.ACT_COUNT * CombatRunTrack.STAGES_PER_ACT - 1 if final_stage else (
		CombatRunTrack.STAGES_PER_ACT - 1 if last_in_act else 0)
	var node: Node = get_parent()
	while node != null:
		var progress: Variant = node.get("progress")
		if progress is CombatActProgress:
			index = (progress as CombatActProgress).stage_index
			break
		node = node.get_parent()
	return index if before_battle else index + 1


func _receive_label(unit: CombatUnit, item: Dictionary) -> String:
	var item_kind: String = loot.kind_of(item)
	if item_kind == "potion":
		return tr("%s: %s 받기") % [_short_name(unit), loot.name_of(item)]
	var current: Dictionary = unit.weapon if item_kind == "weapon" else unit.armor
	return (tr("%s: 장착") if current.is_empty() else tr("%s: 교체")) % _short_name(unit)


## 이 캐릭터가 item을 받지 못하는 까닭. 받을 수 있으면 빈 글이다.
func receive_blocker(unit: CombatUnit, item: Dictionary, from_bag: bool) -> String:
	var requirement: String = loot.equip_requirement_blocker(unit, item)
	if not requirement.is_empty():
		return requirement
	if state.can_receive(party.find(unit), item, from_bag):
		return ""
	return tr("물약 칸이 가득 참") if loot.kind_of(item) == "potion" else tr("가방에 빈 칸 없음")


## 주사위 강화 하나를 쓴다. 되돌릴 수 없다.
func upgrade_die(ability: CombatUnit.Ability, choice: int = 0) -> void:
	_spend(func() -> bool: return state.upgrade_die(_shown_ally, ability, choice))


## 스킬 포인트 하나로 배우거나, 이미 배웠으면 강화한다. 되돌릴 수 없다.
func spend_point(skill: String) -> void:
	_spend(func() -> bool: return state.spend_point(_shown_ally, skill))


## 고른 칸을 그대로 두고 다시 그려, 바뀐 주사위와 스킬이 같은 자리에 보이게 한다.
func _spend(action: Callable) -> void:
	if not visible or discard_dialog.visible or Time.get_ticks_msec() - _last_spent < SPEND_GUARD_MSEC or not action.call():
		return
	_last_spent = Time.get_ticks_msec()
	_render()
	changed.emit()
	var kept: BaseButton = _cells.get_pressed_button()
	(kept if kept != null else continue_button).grab_focus()
	_reveal_focus()


func _process(delta: float) -> void:
	if not visible:
		return
	if not discard_dialog.visible:
		_scroll_detail(delta)
	if not get_viewport().gui_is_dragging():
		return
	var data: Variant = get_viewport().gui_get_drag_data()
	if not data is Dictionary or data.get("owner") != get_instance_id():
		return
	_show_drag_hint(data as Dictionary)


## 넘친 설명은 호버 설명처럼 Page Up·Page Down이나 오른쪽 스틱으로도 넘긴다.
func _scroll_detail(delta: float) -> void:
	_scroll_rest += Input.get_axis(&"description_up", &"description_down") * HoverTooltip.SCROLL_SPEED * delta / Engine.time_scale
	var step: int = int(_scroll_rest)
	_scroll_rest -= step
	# 값을 다시 적으면 두 손가락으로 1픽셀보다 적게 움직인 만큼이 잘리므로 움직일 때만 적는다.
	if step != 0:
		(detail.get_parent() as ScrollContainer).get_v_scroll_bar().value += step


func _show_drag_hint(data: Dictionary) -> void:
	hint_label.text = tr("놓을 수 없는 위치 · Esc: 취소")
	var control: Control = get_viewport().gui_get_hovered_control()
	while control != null and control not in _drag_targets:
		control = control.get_parent_control()
	if control == null:
		return
	var kind: String = control.get_meta("drop_kind")
	var index: int = control.get_meta("drop_index")
	if kind == "ability":
		kind = "ally"
		index = _shown_ally
	if not can_drop_item(data, kind, index):
		return
	if kind == "empty_bag":
		hint_label.text = tr("가방으로 해제") if data.kind == "armor" else tr("가방에 보관")
	elif data.kind == "potion":
		hint_label.text = tr("%s에게 %s 건네기") % [_short_name(party[index]), loot.name_of(data.item)]
	else:
		hint_label.text = _receive_label(party[index], data.item)
		var item_kind: String = loot.kind_of(data.item)
		if item_kind != "potion":
			var current: Dictionary = party[index].weapon if item_kind == "weapon" else party[index].armor
			if not current.is_empty():
				hint_label.text += tr(" · 기존 장비는 가방으로")


## 받거나 끼우는 버튼. 주고 나면 다음 아이템이 대신 골라져 같은 자리에 버튼이 서므로, 연타가 그것까지 주지 않게 막는다.
func press_receive(index: int, ally: int, from_bag: bool) -> void:
	if _auto_picked and Time.get_ticks_msec() - _last_received < SPEND_GUARD_MSEC:
		return
	_last_received = Time.get_ticks_msec()
	if from_bag:
		receive_from_bag(index, ally)
	else:
		receive_reward(index, ally)


func receive_reward(index: int, ally: int) -> void:
	if visible and not discard_dialog.visible and state.receive_reward(index, ally):
		refresh()
		continue_button.grab_focus()


func receive_from_bag(index: int, ally: int) -> void:
	if visible and not discard_dialog.visible and state.receive_from_bag(index, ally):
		refresh()
		continue_button.grab_focus()


func unequip_armor(ally: int) -> void:
	if visible and not discard_dialog.visible and state.unequip_armor(ally):
		refresh()
		continue_button.grab_focus()


func transfer_potion(source: int, target: int, slot: int = -1) -> void:
	if visible and not discard_dialog.visible and state.transfer_potion(source, target, slot):
		refresh()
		continue_button.grab_focus()


func _drag_slot(control: Control, kind: String, index: int, slot: int = -1) -> void:
	control.set_meta("drop_kind", kind)
	control.set_meta("drop_index", index)
	if control not in _drag_targets:
		_drag_targets.append(control)
	if control is Button and kind != "ally":
		_watch_pointer(control as Button, kind, index, slot)
	control.set_drag_forwarding(
		func(_point: Vector2) -> Variant: return begin_drag(control, kind, index, slot),
		func(_point: Vector2, data: Variant) -> bool: return can_drop_item(data, kind, index),
		func(_point: Vector2, data: Variant) -> void: _drop_item(data, kind, index))


## 누르면 고르는 칸. 마우스나 포커스가 닿으면 그 아이템을 받을 수 있는 곳만 밝힌다.
func _watch_pointer(control: Button, kind: String, index: int, slot: int = -1) -> void:
	control.set_meta("drop_kind", kind)
	control.set_meta("drop_index", index)
	control.set_meta("slot", slot)
	if control not in _drag_targets:
		_drag_targets.append(control)
	# 화면이 통째로 지워질 때도 포커스가 빠진다. 그 사이에 지우던 트리를 건드리지 않게 미룬다.
	var leave: Callable = func() -> void: _left.call_deferred(control.get_instance_id(), false)
	var unhover: Callable = func() -> void: _left.call_deferred(control.get_instance_id(), true)
	control.mouse_entered.connect(_point_at.bind(control))
	control.focus_entered.connect(func() -> void:
		if _is_hidden(control) or _slot_of(control) != [state.selected_kind, state.selected_index, state.selected_slot]:
			_fold_detail()
		_point_at(control))
	control.mouse_exited.connect(unhover)
	control.focus_exited.connect(leave)


## 가리키던 칸을 떠났다. 마우스가 떠나면 키보드 포커스가 남은 칸으로 돌아간다. 그 사이 다른 칸을 가리켰으면 그대로 둔다.
func _left(control_id: int, by_mouse: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_pointed) or _pointed.get_instance_id() != control_id:
		return
	var focused: Control = get_viewport().gui_get_focus_owner() if by_mouse else null
	_point_at(focused if focused is Button and focused in _drag_targets and focused.has_meta("slot") else null)


func _point_at(control: Control) -> void:
	_pointed = control
	_mark_receivers()


## 끌기 전에도 누가 받을 수 있는지 보이게, 가리키거나 고른 아이템을 끌 때와 같은 초록 테두리를 캐릭터 카드와 그 칸에 두른다.
## 가방이 가득 차 지금 장비와 바꿀 자리가 없어도 낄 수 있는 캐릭터는 보인다. 끄는 동안에는 놓을 수 있는 곳만 보인다.
func _mark_receivers() -> void:
	if not is_inside_tree() or get_viewport().gui_is_dragging():
		return
	var payload: Variant = null
	if is_instance_valid(_pointed):
		payload = state.create_drag_payload(get_instance_id(), _pointed.get_meta("drop_kind"), _pointed.get_meta("drop_index"),
			_pointed.get_meta("slot"))
	if payload == null and not _auto_picked:
		payload = state.create_drag_payload(get_instance_id(), state.selected_kind, state.selected_index, state.selected_slot)
	var worn_as: String = loot.kind_of(payload.item) if payload != null and payload.kind == "reward" else ""
	for control: Control in _drag_targets:
		var kind: String = control.get_meta("drop_kind")
		var index: int = control.get_meta("drop_index")
		var wearable: bool = (worn_as in ["weapon", "armor"] and kind in ["ally", worn_as]
			and loot.can_equip(party[index], payload.item))
		# 캐릭터 패널은 넓어서 끄는 동안에만 두른다. 고르는 동안에는 탭과 장비 칸이면 충분하다.
		_mark(control, control != unit_panel and (wearable or kind != "empty_bag" and can_drop_item(payload, kind, index)))


## 칸이나 카드의 테두리를 놓을 수 있는 자리의 초록으로 바꾸거나 되돌린다.
func _mark(control: Control, lit: bool) -> void:
	if not (control is Button or control is Panel or control is PanelContainer):
		return
	var key: String = "normal" if control is Button else "panel"
	if lit == control.has_meta("plain_style"):
		return
	if lit:
		control.set_meta("plain_style", control.get_theme_stylebox(key))
		control.add_theme_stylebox_override(key, UiFrames.box("slot_drop"))
	else:
		control.add_theme_stylebox_override(key, control.get_meta("plain_style"))
		control.remove_meta("plain_style")


func begin_drag(control: Control, kind: String, index: int, slot: int = -1) -> Variant:
	if not visible or discard_dialog.visible:
		return null
	var payload: Variant = state.create_drag_payload(get_instance_id(), kind, index, slot)
	if payload == null:
		return null
	var preview: TextureRect = TextureRect.new()
	preview.texture = item_icon((payload as Dictionary).item, null)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.custom_minimum_size = Vector2.ONE * CombatActionRules.ICON_SIZE
	preview.material = preload("res://scenes/combat/art/pixel_art.tres")
	control.set_drag_preview(preview)
	# 시작 때는 원본을 옮기지 않는다. 취소·잘못된 목적지는 아무것도 바꾸지 않는다.
	return payload


func can_drop_item(data: Variant, kind: String, index: int) -> bool:
	if not visible or discard_dialog.visible:
		return false
	return state.can_drop_payload(get_instance_id(), data, kind, index)


func _drop_item(data: Variant, kind: String, index: int) -> void:
	if not visible or discard_dialog.visible:
		return
	if state.apply_drop_payload(get_instance_id(), data, kind, index):
		refresh()
		continue_button.grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if not visible:
			state.close()
		return
	if what not in [NOTIFICATION_DRAG_BEGIN, NOTIFICATION_DRAG_END] or not is_inside_tree():
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		_fold_detail()
		# 아래 줄의 다른 안내는 끄는 동안만 자리를 내준다.
		for notice: Label in [lost_notice, bag_notice, potion_notice]:
			notice.modulate.a = 0.0
	else:
		for notice: Label in [lost_notice, bag_notice, potion_notice]:
			notice.modulate.a = 1.0
		hint_label.text = ""
	for control: Control in _drag_targets:
		_mark(control, what == NOTIFICATION_DRAG_BEGIN
			and can_drop_item(get_viewport().gui_get_drag_data(), control.get_meta("drop_kind"), control.get_meta("drop_index")))
	if what == NOTIFICATION_DRAG_END:
		_point_at(null)


func _short_name(unit: CombatUnit) -> String:
	return unit.get_short_name()


func item_icon(item: Dictionary, unit: CombatUnit) -> Texture2D:
	return ItemCell.icon(loot, item, unit.get_art_id() if unit != null else "")


## 아이템 칸. 받지 않은 보상(is_reward)은 금색 테두리다. 지금 보는 캐릭터가 낄 수 없는 장비는 붉은 칸에 `!`를 붙인다.
func _cell(parent: Node, item: Dictionary, unit_id: String, node_name: String, is_reward: bool = false) -> Button:
	var usable: bool = not unit_id.is_empty() or item.is_empty() or loot.kind_of(item) == "potion" or loot.can_equip(shown_unit(), item)
	var cell: Button = ItemCell.create(node_name, loot, item, _tooltip, _cells,
		"button_danger" if not usable else "slot_gold" if is_reward else "slot_inset", unit_id)
	if not usable:
		var mark: UiType.Glyph = UiType.Glyph.new("blocked", CombatUnit.OUTLINE_COLOR, UiType.BAD_COLOR)
		mark.name = "Unwearable"
		mark.position = Vector2(26, 3)
		cell.add_child(mark)
		# 고른 뒤에도 붉은 바탕이 남게 한다.
		var picked: StyleBoxFlat = StyleBoxFlat.new()
		picked.bg_color = UNFIT_COLOR
		picked.border_color = GOLD_COLOR
		picked.set_border_width_all(2)
		for style: String in ["pressed", "hover_pressed"]:
			cell.add_theme_stylebox_override(style, picked)
	parent.add_child(cell)
	return cell


func _grid(parent: Node, columns: int) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid


func _panel(parent: Node, _border: Color, padding: int = 6) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _themed_panel_style("HudPanel", padding))
	parent.add_child(panel)
	return panel


## 공용 테마의 패널 프레임(`HudPanel`·`HudAccentFrame`)에 이 칸의 안쪽 여백만 바꾼 것.
func _themed_panel_style(variation: String, padding: int) -> StyleBoxTexture:
	var style: StyleBoxTexture = UI_THEME.get_stylebox("panel", variation).duplicate() as StyleBoxTexture
	style.set_content_margin_all(padding)
	return style


## wrap이 거짓이면 한 줄 글자다. 고정 배치 카드 안에서는 줄바꿈 폭이 없어 한 줄로 쓴다.
func _label(parent: Node, text: String, font_color: Color = TEXT_COLOR, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiText.keep_words(label)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", font_color)
	parent.add_child(label)
	return label


func add_button(parent: Node, text: String, node_name: String) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	_tooltip.attach(button)
	button.name = node_name
	button.text = text
	parent.add_child(button)
	return button
