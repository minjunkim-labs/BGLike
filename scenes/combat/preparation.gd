class_name CombatPreparation
extends ColorRect
## 승리 뒤 정비. 드래그로 옮기거나 칸 선택·상세 버튼으로 같은 동작을 실행한다 (#345).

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
## 캐릭터 카드 안에서 글자 줄과 장비 칸이 시작하는 x(논리 px).
const CARD_TEXT_X: float = 80.0
const CARD_SLOT_X: float = 212.0
const ABILITY_WIDTH: float = 36.0
## 이름을 칸 안에 적을 수 있는 가장 긴 능력치 이름의 글자 수.
const ABILITY_NAME_LENGTH: int = 2
const HIT_POINTS_WIDTH: float = 38.0
## 회복할 막을 알리는 띠의 바탕.
const RECOVERY_GROUND: Color = Color(Color("090b0e"), 0.85)
const TEXT_COLOR: Color = Color("f2e9d8")
const DIM_COLOR: Color = Color("9aa3b2")
## 강조 단일 색(DESIGN.md의 「글자와 강조」, #911).
const GOLD_COLOR: Color = Color("e5a952")
const LINE_COLOR: Color = Color("3a4354")
const POSITIVE_COLOR: Color = Color("4ade80")
const DOWN_COLOR: Color = Color("ef4444")
const VOID_COLOR: Color = Color("0d0f14")
## 확인 창 글의 폭(논리 px). 640 화면 안에 들고, 가장 긴 유니크 설명도 몇 줄로 접힌다.
const CONFIRMATION_TEXT_WIDTH: float = 336.0
## 화면 가장자리 여백(논리 px).
const SCREEN_MARGIN: int = 6


## 정비 카드의 능력치 칸. 기본 툴팁 창 대신 공용 설명을 쓴다.
class AbilitySlot extends VBoxContainer:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""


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
var hub_next: bool = false
var title_label: Label
var run_track: CombatRunTrack = CombatRunTrack.new(true)
var hint_label: Label
var enable_button: Button
var cards: VBoxContainer
var menu_button: Button
## 받지 않은 보상과 공용 가방 칸.
var content: VBoxContainer
var detail_panel: PanelContainer
var detail: VBoxContainer
var continue_button: Button
var discard_dialog: ConfirmationDialog
var potion_notice: Label
var bag_notice: Label
var skip_confirmation: CheckBox
var confirmation_text: Label
var _cells: ButtonGroup
## 이번 승리로 받은 골드. 이미 가진 골드에 더해져 있고, 0이면 보이지 않는다(3막, #1165).
var gold_earned: int = 0
## 두 열의 맨 아래 줄 칸(가방 칸, 가방이 비면 보상 칸, 마지막 캐릭터의 물약 칸). 방향키 아래로 상세 패널의 동작 버튼에 간다(#272).
var _exits: Array[Button] = []
## 칸과 버튼의 설명. 호버와 키보드·컨트롤러 포커스에 스킬 바와 같은 모양·시점으로 띄운다(#274).
var _tooltip: HoverTooltip = HoverTooltip.new()
var _drag_targets: Array[Control] = []
## 마우스나 포커스가 놓인 아이템 칸. 비었으면 고른 칸을 대신 쓴다. 이 아이템을 받을 수 있는 캐릭터의 카드와 칸을 초록 테두리로 알린다.
var _pointed: Control
## _pointed를 마우스로 가리켰는지. 키보드로 옮기는 동안에는 고른 것의 버튼이 사라지지 않게 설명 칸을 고른 것에 둔다.
var _hovering: bool = false
## 마지막으로 가리킨 아이템의 자리([종류, 번호, 물약 칸]). 마우스가 떠나도 설명 칸이 비지 않게 한다.
var _last_pointed: Array = []
## 설명 칸에 지금 보이는 자리. 없으면 비어 있다.
var _shown_slot: Array = []
## 설명 칸에서 효과의 조건을 펼쳤는지.
var _fold: ItemComparison.Detail = ItemComparison.Detail.FOLDED
## 런 트랙이 3막 전체를 보이는지. 꺼지면 다음에 갈 막만 보인다.
var _whole_run: bool = true


func _ready() -> void:
	# 이 노드는 CanvasLayer 아래라 테마를 상속받지 못한다. 정비 화면 전체가 공용 테마를 쓴다.
	theme = UI_THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = VOID_COLOR
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(margin)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 4)
	margin.add_child(layout)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	layout.add_child(top)
	title_label = Label.new()
	title_label.theme_type_variation = &"TitleLabel"
	top.add_child(title_label)
	run_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(run_track)
	# 다시 켜는 버튼이 함께 보여도 화면을 넓히지 않게, 긴 안내는 줄을 바꾼다. 한국어는 제목 높이 안의 두 줄이고, 영어는 드물게 세 줄이다.
	hint_label = _label(top, "", DIM_COLOR)
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	enable_button = _button(top, tr("정비를 마칠 때 다시 묻기"), "EnableConfirmation")
	enable_button.pressed.connect(func() -> void:
		state.enable_finish_confirmation()
		enable_button.hide()
		_refresh_run_track()
		continue_button.grab_focus())
	menu_button = _button(top, tr("[Esc] 메뉴"), "MenuButton")
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(menu_requested.emit)
	var main: HBoxContainer = HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 4)
	layout.add_child(main)
	cards = VBoxContainer.new()
	cards.add_theme_constant_override("separation", 4)
	main.add_child(cards)
	var items: PanelContainer = _panel(main, LINE_COLOR)
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	items.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)
	# 고른 것이 없으면 자리만 남기고 칸을 숨긴다.
	var detail_slot: MarginContainer = MarginContainer.new()
	detail_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_slot.custom_minimum_size.y = 80
	layout.add_child(detail_slot)
	detail_panel = _panel(detail_slot, LINE_COLOR)
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 2)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 낮은 화면에서 긴 글(영어)이 진행 버튼을 밀어내지 않게, 남는 높이를 넘으면 스크롤한다(#900).
	var detail_scroll: ScrollContainer = ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.follow_focus = true
	detail_scroll.add_child(detail)
	detail_panel.add_child(detail_scroll)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(bottom)
	bag_notice = _label(bottom, "", TEXT_COLOR)
	bag_notice.name = "BagNotice"
	bag_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bag_notice.hide()
	# 진행 버튼을 누르기 전에 눈에 띄도록 목록 끝이 아니라 버튼 옆에 둔다.
	potion_notice = _label(bottom, "", GOLD_COLOR)
	potion_notice.name = "UnassignedPotionNotice"
	potion_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	potion_notice.hide()
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.theme_type_variation = &"AccentButton"
	continue_button.custom_minimum_size = Vector2(132, 26)
	continue_button.pressed.connect(advance)
	bottom.add_child(continue_button)
	# 화면이 낮으면 상세의 예약 여백부터 줄인다. 긴 내용은 아래 여백까지 쓰고, 그래도 넘치면 스크롤한다.
	var fit_detail: Callable = func() -> void:
		var others: float = layout.get_combined_minimum_size().y - detail_slot.get_combined_minimum_size().y
		var room: float = maxf(size.y - margin.get_theme_constant("margin_top") - others, 0.0)
		var reserved: float = clampf(room - margin.get_theme_constant("margin_bottom"), 0.0, 80.0)
		var content_height: float = detail.get_combined_minimum_size().y + detail_panel.get_theme_stylebox("panel").get_minimum_size().y
		detail_slot.custom_minimum_size.y = minf(maxf(content_height, reserved), room)
	resized.connect(fit_detail)
	resized.connect(_refresh_run_track)
	layout.minimum_size_changed.connect(fit_detail)
	detail.minimum_size_changed.connect(fit_detail)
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
			var lines: PackedStringArray = [tr("받지 않은 아이템이 있습니다.")]
			var unassigned_potions: int = state.unassigned_bag_potion_count()
			if unassigned_potions > 0:
				lines.append(tr("가방의 물약 %d개: 물약 칸에 넣어야 사용 가능") % unassigned_potions)
			lines.append(tr("정비를 마치시겠습니까?"))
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


func _show_confirmation() -> void:
	confirmation_text.text = discard_dialog.dialog_text
	# 창 크기를 정하기 전에 이 폭에서 줄바꿈한 높이를 잰다.
	confirmation_text.size.x = CONFIRMATION_TEXT_WIDTH
	discard_dialog.exclusive = true
	discard_dialog.popup_centered(Vector2i(360, 120))
	# 연속 Enter 입력으로도 파괴적 결정을 확정하지 않게 돌아가기를 기본 선택한다.
	discard_dialog.get_cancel_button().grab_focus()


func request_discard(index: int) -> void:
	if not visible or discard_dialog.visible or not state.request_discard(index):
		return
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
	bag_notice.show()
	continue_button.grab_focus()


func refresh() -> void:
	bag_notice.hide()
	_drag_targets.clear()
	_pointed = null
	for parent: Node in [cards, content]:
		for child: Node in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	_cells = ButtonGroup.new()
	_exits.clear()
	state.clear_selection()
	title_label.text = tr("정비")
	hint_label.text = ""
	continue_button.text = (tr("전투 준비") if before_battle
		else tr("3막 졸업") if final_stage else tr("거점으로") if hub_next else tr("다음 막 시작") if last_in_act
		else tr("다음 스테이지"))
	# 확인 창을 껐을 때만 다시 켜는 버튼을 보인다.
	enable_button.visible = not state.confirm_finish
	_refresh_run_track()
	for index: int in range(party.size()):
		_render_card(index)
	if lost_floor_items > 0:
		_label(content, tr_n("줍지 않은 아이템 %d개가 사라졌습니다", "줍지 않은 아이템 %d개가 사라졌습니다", lost_floor_items)
			% lost_floor_items, DIM_COLOR, false).name = "LostFloorItems"
	var reward_grid: GridContainer
	if not rewards.is_empty():
		var reward_heading: HBoxContainer = _heading(tr_n("받지 않은 보상 %d개", "받지 않은 보상 %d개", rewards.size()) % rewards.size())
		if gold_earned > 0:
			_gold(reward_heading, "GoldEarned").show_gain(gold_earned)
		reward_grid = _grid(content, 7)
	for index: int in range(rewards.size()):
		var reward: Button = _cell(reward_grid, rewards[index], "", "Item%d" % index, true)
		ItemCell.compare_with(reward, loot, rewards[index], party, false)
		_drag_slot(reward, "reward", index)
		reward.pressed.connect(func() -> void: select_cell("reward", index))
		if loot.bag.is_empty() and index + reward_grid.columns >= rewards.size():
			_exits.append(reward)
	for cell: Node in find_child("Potions%d" % (party.size() - 1), true, false).get_children():
		_exits.append(cell as Button)
	_gold(_heading(tr("가방 %d/%d") % [loot.bag.size(), loot.bag_limit()]), "Gold").show_amount(loot.gold)
	var bag_grid: GridContainer = _grid(content, 6)
	for index: int in range(loot.bag_limit()):
		if index < loot.bag.size():
			var bag_cell: Button = _cell(bag_grid, loot.bag[index], "", "BagItem%d" % index)
			ItemCell.compare_with(bag_cell, loot, loot.bag[index], party, false)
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
	var unassigned_potions: int = state.unassigned_bag_potion_count()
	potion_notice.visible = unassigned_potions > 0
	if unassigned_potions > 0:
		potion_notice.text = tr("가방의 물약 %d개: 물약 칸에 넣어야 사용 가능") % unassigned_potions
	_render_detail()
	# 상태를 바꾸는 동작과 화면 단계 전환만 다시 그린다.
	changed.emit()


func _render_card(index: int) -> void:
	var unit: CombatUnit = party[index]
	var down: bool = unit.hit_points <= 0
	var card: PanelContainer = _panel(cards, LINE_COLOR, 0)
	card.custom_minimum_size = Vector2(300, 98)
	_drag_slot(card, "ally", index)
	# 목업 좌표를 그대로 쓰려고 카드 안은 고정 배치한다.
	var area: Control = Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(area)
	var portrait_well: Panel = Panel.new()
	portrait_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_well.position = Vector2(8, 6)
	portrait_well.size = Vector2(64, 64)
	portrait_well.add_theme_stylebox_override("panel", _themed_panel_style("SlotInset", 0))
	area.add_child(portrait_well)
	var portrait: TextureRect = TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture = CombatUnit.portrait_texture(unit.get_art_id())
	portrait.material = preload("res://scenes/combat/art/pixel_art.tres")
	portrait.position = portrait_well.position
	portrait.size = portrait_well.size
	if down:
		portrait.modulate = Color("595959")
	area.add_child(portrait)
	var recovery: String = _recovery_text(unit)
	if not recovery.is_empty():
		_add_recovery_band(area, recovery, index, portrait_well)
	var name_line: Label = _label(area, _short_name(unit), GOLD_COLOR, false)
	UiType.as_subject(name_line, DOWN_COLOR if down else GOLD_COLOR)
	name_line.name = "Name%d" % index
	name_line.position = Vector2(CARD_TEXT_X, 4)
	_fit_card_text(name_line)
	if down:
		# 이름과 한 글로 두면 영어에서 뒤가 잘린다. 작은 글자로 이름 뒤에 두고, 이름이 길면 이름을 줄인다.
		var state_line: Label = _label(area, tr("전투 불능"), DOWN_COLOR, false)
		state_line.name = "Down%d" % index
		var state_width: float = state_line.get_minimum_size().x
		name_line.size.x = minf(name_line.get_theme_font("font").get_string_size(name_line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_line.get_theme_font_size("font_size")).x + 1.0,
			CARD_SLOT_X - CARD_TEXT_X - 10.0 - state_width)
		state_line.position = Vector2(CARD_TEXT_X + name_line.size.x + 6.0, 7)
	# HP는 막대와 한 줄에, AC와 이동은 그 아래에 이름을 붙여 둔다.
	var bar: ProgressBar = ProgressBar.new()
	bar.name = "Health%d" % index
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = unit.get_max_hit_points()
	bar.value = unit.hit_points
	bar.add_theme_stylebox_override("background", UiFrames.bar("bar_trough"))
	bar.add_theme_stylebox_override("fill", UiFrames.bar("bar_fill_low" if bar.ratio <= 0.3 else "bar_fill"))
	bar.custom_minimum_size.y = 5
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var health: HBoxContainer = UiType.row([bar, _card_stat("hp", "HP", "%d/%d" % [unit.hit_points, unit.get_max_hit_points()])], 6)
	health.name = "HealthRow%d" % index
	health.position = Vector2(CARD_TEXT_X, 23)
	health.custom_minimum_size.x = CARD_SLOT_X - CARD_TEXT_X - 6.0
	# 두 캐릭터의 막대를 길이로 견줄 수 있게 수의 폭을 맞춘다.
	health.get_child(1).get_child(2).custom_minimum_size.x = HIT_POINTS_WIDTH
	area.add_child(health)
	var vitals: HBoxContainer = UiType.row([_card_stat("ac", "AC", str(unit.get_armor_class())),
		_card_stat("movement", tr("이동력"), str(unit.get_movement()))], 12)
	vitals.name = "Vitals%d" % index
	vitals.position = Vector2(CARD_TEXT_X, 39)
	area.add_child(vitals)
	var abilities: HBoxContainer = UiType.row([], 0)
	abilities.name = "Abilities%d" % index
	abilities.position = Vector2(CARD_TEXT_X, 58)
	for ability: int in range(CombatUnit.ABILITY_IDS.size()):
		abilities.add_child(_ability_slot(unit, ability as CombatUnit.Ability))
	area.add_child(abilities)
	for slot: int in range(2):
		var kind: String = "armor" if slot == 1 else "weapon"
		var item: Dictionary = unit.armor if slot == 1 else unit.weapon
		var cell: Button = _cell(area, item, unit.get_art_id(), ("Armor%d" if slot == 1 else "Weapon%d") % index)
		cell.position = Vector2(CARD_SLOT_X + slot * 42.0, 8)
		if item.is_empty():
			_show_empty_slot(cell, _icon(loot.make_item(loot.item_ids(kind)[0]), unit.get_art_id()),
				tr("방어구 없음") if slot == 1 else tr("무기 없음"))
		_drag_slot(cell, kind, index)
		cell.pressed.connect(func() -> void: select_cell(kind, index))
	var potions: HBoxContainer = HBoxContainer.new()
	potions.position = Vector2(8, 73)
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


## 능력치 하나. 위는 주사위와 가감, 아래는 전투의 유닛 정보와 같은 그림과 이름이다. 이름이 칸보다 넓은 언어에서는 이름을 빼고 올렸을 때 보인다.
func _ability_slot(unit: CombatUnit, ability: CombatUnit.Ability) -> Control:
	var die: HBoxContainer = UiType.row([UiType.body("d%d" % unit.get_ability_sides(ability))], 0)
	var modifier: int = unit.get_ability_modifier(ability)
	if modifier != 0:
		var change: Label = UiType.note("%+d" % modifier)
		change.add_theme_color_override("font_color", CombatActionRules.GOOD_COLOR if modifier > 0 else CombatActionRules.BAD_COLOR)
		die.add_child(change)
	var title: HBoxContainer = UiType.row([UiType.icon(CombatUnit.ability_icon(ability), 12.0)], 1)
	if CombatUnit.ABILITY_NAMES.all(func(text: String) -> bool: return text.length() <= ABILITY_NAME_LENGTH):
		var name_label: Label = UiType.note(CombatUnit.ability_name(ability))
		name_label.add_theme_color_override("font_color", CombatUnit.ability_text_color(ability))
		title.add_child(name_label)
	for part: Control in [die, title]:
		part.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var slot: AbilitySlot = AbilitySlot.new()
	slot.add_theme_constant_override("separation", 0)
	slot.add_child(die)
	slot.add_child(title)
	slot.name = "Ability_" + CombatUnit.ABILITY_IDS[ability]
	slot.custom_minimum_size.x = ABILITY_WIDTH
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.tooltip_text = CombatUnit.ability_text(unit, ability)
	_tooltip.attach(slot)
	return slot


func select_cell(kind: String, index: int, slot: int = -1) -> void:
	if state.select_item(kind, index, slot):
		_hovering = false
		_render_detail()
		_mark_receivers()


## 설명 칸에 보일 자리. 가리킨 아이템, 고른 칸, 마지막으로 가리킨 아이템, 첫 아이템의 순서다. 보일 것이 없으면 비어 있다.
func _slot_to_show() -> Array:
	var pointed: Array = _slot_of(_pointed)
	if (_hovering or not state.has_selection()) and not pointed.is_empty() and not state.item_at(pointed[0], pointed[1], pointed[2]).is_empty():
		return pointed
	if state.has_selection():
		return [state.selected_kind, state.selected_index, state.selected_slot]
	var slots: Array[Array] = []
	if not _last_pointed.is_empty():
		slots.append(_last_pointed)
	slots.append_array([["reward", 0, -1], ["bag", 0, -1]])
	for index: int in range(party.size()):
		slots.append_array([["weapon", index, -1], ["armor", index, -1], ["potion", index, 0]])
	for slot: Array in slots:
		if not state.item_at(slot[0], slot[1], slot[2]).is_empty():
			return slot
	return []


func _slot_of(control: Control) -> Array:
	if not is_instance_valid(control) or not control.has_meta("slot"):
		return []
	return [control.get_meta("drop_kind"), control.get_meta("drop_index"), control.get_meta("slot")]


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or discard_dialog.visible or not HoverTooltip.is_detail_key(event) or detail.find_child(ItemComparison.FOLD, true, false) == null:
		return
	_fold = ItemComparison.Detail.OPEN if _fold == ItemComparison.Detail.FOLDED else ItemComparison.Detail.FOLDED
	_render_detail()
	get_viewport().set_input_as_handled()


func _render_detail() -> void:
	(detail.get_parent() as ScrollContainer).scroll_vertical = 0
	for child: Node in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	_shown_slot = _slot_to_show()
	var picked: bool = _shown_slot == [state.selected_kind, state.selected_index, state.selected_slot]
	detail_panel.add_theme_stylebox_override("panel",
		_themed_panel_style("HudAccentFrame" if picked else "HudPanel", 6))
	detail_panel.visible = not _shown_slot.is_empty()
	if _shown_slot.is_empty():
		_link_detail_focus([])
		return
	var selected_kind: String = _shown_slot[0]
	var selected_index: int = _shown_slot[1]
	var selected_slot: int = _shown_slot[2]
	var owner_unit: CombatUnit = null if selected_kind in ["reward", "bag"] else party[selected_index]
	var item: Dictionary = state.item_at(selected_kind, selected_index, selected_slot)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	detail.add_child(row)
	var icon: TextureRect = TextureRect.new()
	icon.name = "DetailIcon"
	icon.custom_minimum_size = Vector2.ONE * CombatActionRules.ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.texture = _icon(item, owner_unit.get_art_id() if owner_unit else "")
	if CombatLoot.is_item_spent(item):
		icon.modulate = ItemCell.USED_ICON_TINT
	icon.material = preload("res://scenes/combat/art/pixel_art.tres")
	row.add_child(icon)
	# 왼쪽은 이름과 수치표, 오른쪽은 효과나 안내와 그 아래의 버튼이다.
	var party_compared: Array[CombatUnit] = []
	if selected_kind in ["reward", "bag"]:
		party_compared = ItemComparison.wearers(loot, item, party)
	if item.is_empty():
		var empty: Label = _label(row, tr("빈 물약 칸") if selected_kind == "potion"
			else tr("무기 없음") if selected_kind == "weapon" else tr("방어구 없음"), UiType.HEADING_BAR_COLOR, false)
		UiType.as_subject(empty)
	else:
		row.add_child(ItemComparison.stat_panel(loot, item, party_compared))
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	if not item.is_empty():
		info.add_child(ItemComparison.effect_block(loot, item, party if owner_unit == null else ([] as Array[CombatUnit]), _fold, false))
	if not picked:
		# 고르면 나오는 버튼 자리에 고르는 법을 둔다.
		var how: Label = UiType.body(tr("선택"))
		how.add_theme_color_override("font_color", DIM_COLOR)
		info.add_child(UiType.row([UiType.Glyph.new("mouse_left"), how], 5))
		_link_detail_focus([])
		return
	var actions: HFlowContainer = HFlowContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 2)
	# 되돌릴 수 없는 버리기는 장착 버튼과 떨어뜨려 줄의 오른쪽 끝에 둔다.
	var foot: HBoxContainer = UiType.row([actions], 8)
	var discard: Button
	match selected_kind:
		"reward", "bag":
			var from_bag: bool = selected_kind == "bag"
			for ally: int in range(party.size()):
				_receive_button(actions, item, selected_index, ally, from_bag)
			if from_bag:
				discard = _button(foot, tr("버리기"), "DiscardItem")
				discard.size_flags_vertical = Control.SIZE_SHRINK_END
				UiFrames.paint_button(discard, "button_danger", 6)
				discard.tooltip_text = tr("되돌릴 수 없음")
				var index: int = selected_index
				discard.pressed.connect(func() -> void: request_discard(index))
		"potion":
			if not item.is_empty():
				for target: int in range(party.size()):
					if target != selected_index:
						_transfer_button(actions, selected_index, selected_slot, target)
		"armor":
			var ally: int = selected_index
			var unequip: Button = _button(actions, tr("가방으로 해제"), "UnequipArmor%d" % ally)
			unequip.tooltip_text = loot.armor_unequip_blocker(owner_unit)
			unequip.disabled = not unequip.tooltip_text.is_empty()
			unequip.pressed.connect(func() -> void: unequip_armor(ally))
		"weapon":
			# 방어구에는 있는 버튼이 말없이 빠지지 않게, 끈 채로 두고 까닭은 가리킬 때 보인다.
			if not item.is_empty():
				var fixed: Button = _button(actions, tr("가방으로 해제"), "UnequipWeapon%d" % selected_index)
				fixed.tooltip_text = tr("무기는 해제 불가")
				fixed.disabled = true
	var buttons: Array[Button] = []
	if actions.get_child_count() > 0:
		info.add_child(foot)
		buttons.assign(actions.get_children().filter(func(child: Node) -> bool: return child is Button))
		if discard != null:
			buttons.append(discard)
	else:
		foot.free()
	_link_detail_focus(buttons)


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


## 고른 물약 칸을 다른 캐릭터에게 넘기는 버튼과 받는 쪽 물약 칸 수.
func _transfer_button(parent: Node, source: int, slot: int, target: int) -> void:
	var button: Button = _button(parent, tr("%s에게 건네기") % _short_name(party[target]),
		"TransferSlot%d_%dTo%d" % [source, slot, target])
	button.tooltip_text = (tr("받는 캐릭터의 물약 칸이 가득 참")
		if party[target].potions.size() >= loot.potion_limit() else "")
	button.disabled = not button.tooltip_text.is_empty()
	button.pressed.connect(func() -> void: transfer_potion(source, target, slot))
	_label(parent, tr("물약 %d/%d") % [party[target].potions.size(), loot.potion_limit()], DIM_COLOR, false)


## 상세 패널의 장착·물약 받기 버튼. 지금 장비와의 비교는 옆의 수치표가 보인다.
func _receive_button(parent: Node, item: Dictionary, index: int, ally: int, from_bag: bool) -> void:
	var unit: CombatUnit = party[ally]
	var item_kind: String = loot.kind_of(item)
	var potion: bool = item_kind == "potion"
	var button: Button = _button(parent, _receive_label(unit, item),
		"Ally%d" % ally)
	var req_blocker: String = loot.equip_requirement_blocker(unit, item)
	if not req_blocker.is_empty():
		button.tooltip_text = req_blocker
		button.disabled = true
		_connect_receive(button, index, ally, from_bag)
		return
	var full: bool = not state.can_receive(ally, item, from_bag)
	button.tooltip_text = "" if not full else (tr("물약 칸이 가득 참") if potion
		else tr("가방에 빈 칸 없음"))
	button.disabled = full
	_connect_receive(button, index, ally, from_bag)
	if potion:
		_label(parent, tr("물약 %d/%d") % [unit.potions.size(), loot.potion_limit()], DIM_COLOR, false)


## 다음에 갈 곳까지 온 길. 3막 전체를 보이고, 옆의 안내가 두 줄에 들지 않거나 버튼까지 자리가 모자라면(주로 영어) 다음에 갈 막만 보인다.
func _refresh_run_track() -> void:
	var now: int = _next_stage_index()
	var whole: Array[int] = []
	whole.assign(range(1, CombatRunTrack.ACT_COUNT + 1))
	run_track.show_acts(whole, now)
	_whole_run = _header_fits()
	if not _whole_run:
		run_track.show_acts([CombatRunTrack.named_act(whole, now)], now)


func _header_fits() -> bool:
	if size.x <= 0.0:
		return true
	var header: Control = run_track.get_parent() as Control
	var room: float = size.x - SCREEN_MARGIN * 2.0 - header.get_combined_minimum_size().x
	if hint_label.text.is_empty():
		return room >= 0.0
	# 폭이 0이면 TextParagraph가 줄을 바꾸지 않는다.
	if room < 1.0:
		return false
	# 안내 Label과 같은 언어와 줄바꿈 규칙으로 줄 수를 센다.
	var paragraph: TextParagraph = TextParagraph.new()
	paragraph.width = room
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(hint_label.text, hint_label.get_theme_font("font"), hint_label.get_theme_font_size("font_size"),
		hint_label.language)
	return paragraph.get_line_count() <= 2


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


func _connect_receive(button: Button, index: int, ally: int, from_bag: bool) -> void:
	if from_bag:
		button.pressed.connect(func() -> void: receive_from_bag(index, ally))
	else:
		button.pressed.connect(func() -> void: receive_reward(index, ally))


func _receive_label(unit: CombatUnit, item: Dictionary) -> String:
	var item_kind: String = loot.kind_of(item)
	if item_kind == "potion":
		return tr("%s: %s 받기") % [_short_name(unit), loot.name_of(item)]
	var current: Dictionary = unit.weapon if item_kind == "weapon" else unit.armor
	return (tr("%s: 장착") if current.is_empty() else tr("%s: 교체")) % _short_name(unit)


func _process(_delta: float) -> void:
	if not visible or not get_viewport().gui_is_dragging():
		return
	var data: Variant = get_viewport().gui_get_drag_data()
	if not data is Dictionary or data.get("owner") != get_instance_id():
		return
	_show_drag_hint(data as Dictionary)
	# 끄는 동안에는 줄이기만 한다. 칸을 지날 때마다 넓혔다 좁히면 어지럽다. 놓으면 다시 넓힌다.
	if _whole_run and not _header_fits():
		_refresh_run_track()


func _show_drag_hint(data: Dictionary) -> void:
	hint_label.text = tr("놓을 수 없는 위치 · Esc: 취소")
	var control: Control = get_viewport().gui_get_hovered_control()
	while control != null and control not in _drag_targets:
		control = control.get_parent_control()
	if control == null:
		return
	var kind: String = control.get_meta("drop_kind")
	var index: int = control.get_meta("drop_index")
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
	_drag_targets.append(control)
	if control is Button:
		var point: Callable = func() -> void:
			_hovering = true
			_point_at(control)
		var focus: Callable = func() -> void:
			_hovering = false
			_point_at(control)
		var leave: Callable = func() -> void:
			if _pointed == control:
				_point_at(null)
		# 마우스가 떠나면 키보드 포커스가 남은 칸으로 돌아간다.
		var unhover: Callable = func() -> void:
			if _pointed == control:
				_hovering = false
				var focused: Control = get_viewport().gui_get_focus_owner()
				_point_at(focused if focused is Button and focused in _drag_targets else null)
		control.set_meta("slot", slot)
		control.mouse_entered.connect(point)
		control.focus_entered.connect(focus)
		control.mouse_exited.connect(unhover)
		control.focus_exited.connect(leave)
	control.set_drag_forwarding(
		func(_point: Vector2) -> Variant: return begin_drag(control, kind, index, slot),
		func(_point: Vector2, data: Variant) -> bool: return can_drop_item(data, kind, index),
		func(_point: Vector2, data: Variant) -> void: _drop_item(data, kind, index))


func _point_at(control: Control) -> void:
	_pointed = control
	_mark_receivers()
	if not is_inside_tree():
		return
	var pointed: Array = _slot_of(control)
	if not pointed.is_empty() and not state.item_at(pointed[0], pointed[1], pointed[2]).is_empty():
		_last_pointed = pointed
	if get_viewport().gui_is_dragging() or _slot_to_show() == _shown_slot:
		return
	_fold = ItemComparison.Detail.FOLDED
	var focused: Control = get_viewport().gui_get_focus_owner()
	var acting: bool = focused != null and detail.is_ancestor_of(focused)
	_render_detail()
	# 설명 칸의 버튼이 사라지므로 포커스는 고른 칸에 둔다.
	if acting and _cells.get_pressed_button() != null:
		_cells.get_pressed_button().grab_focus()


## 끌기 전에도 누가 받을 수 있는지 보이게, 가리키거나 고른 아이템을 끌 때와 같은 초록 테두리를 캐릭터 카드와 그 칸에 두른다.
## 가방이 가득 차 지금 장비와 바꿀 자리가 없어도 낄 수 있는 캐릭터는 보인다. 끄는 동안에는 놓을 수 있는 곳만 보인다.
func _mark_receivers() -> void:
	if not is_inside_tree() or get_viewport().gui_is_dragging():
		return
	var payload: Variant = null
	if is_instance_valid(_pointed):
		payload = state.create_drag_payload(get_instance_id(), _pointed.get_meta("drop_kind"), _pointed.get_meta("drop_index"),
			_pointed.get_meta("slot"))
	if payload == null and state.has_selection():
		payload = state.create_drag_payload(get_instance_id(), state.selected_kind, state.selected_index, state.selected_slot)
	var worn_as: String = loot.kind_of(payload.item) if payload != null and payload.kind == "reward" else ""
	for control: Control in _drag_targets:
		var kind: String = control.get_meta("drop_kind")
		var index: int = control.get_meta("drop_index")
		var wearable: bool = (worn_as in ["weapon", "armor"] and kind in ["ally", worn_as]
			and loot.can_equip(party[index], payload.item))
		_mark(control, wearable or kind != "empty_bag" and can_drop_item(payload, kind, index))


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
	preview.texture = _icon((payload as Dictionary).item, "")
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
		hint_label.set_meta("before_drag", hint_label.text)
	elif hint_label.has_meta("before_drag"):
		hint_label.text = hint_label.get_meta("before_drag")
		_refresh_run_track()
	for control: Control in _drag_targets:
		_mark(control, what == NOTIFICATION_DRAG_BEGIN
			and can_drop_item(get_viewport().gui_get_drag_data(), control.get_meta("drop_kind"), control.get_meta("drop_index")))
	if what == NOTIFICATION_DRAG_END:
		_point_at(null)


func _short_name(unit: CombatUnit) -> String:
	return unit.get_short_name()


func _icon(item: Dictionary, unit_id: String) -> Texture2D:
	return ItemCell.icon(loot, item, unit_id)


## 아이템 칸. 받지 않은 보상(is_reward)은 금색 테두리다.
func _cell(parent: Node, item: Dictionary, unit_id: String, node_name: String, is_reward: bool = false) -> Button:
	var cell: Button = ItemCell.create(node_name, loot, item, _tooltip, _cells,
		"slot_gold" if is_reward else "slot_inset", unit_id)
	parent.add_child(cell)
	return cell


## 오른쪽 패널의 소제목 줄. 오른쪽 끝에 골드를 둘 수 있다.
func _heading(text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	content.add_child(row)
	UiType.as_subject(_label(row, text))
	return row


func _gold(row: HBoxContainer, node_name: String) -> GoldAmount:
	var gold: GoldAmount = GoldAmount.new()
	gold.name = node_name
	row.add_child(gold)
	_tooltip.attach(gold)
	return gold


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


## 카드 글자는 장비 칸 앞에서 끝난다. 넘치면 "…"로 줄이고 마우스를 올리면 전체 글을 보인다(#964).
func _fit_card_text(label: Label) -> void:
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size.x = CARD_SLOT_X - CARD_TEXT_X - 4.0
	_tooltip.attach(label)


func _button(parent: Node, text: String, node_name: String) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	_tooltip.attach(button)
	button.name = node_name
	button.text = text
	parent.add_child(button)
	return button
