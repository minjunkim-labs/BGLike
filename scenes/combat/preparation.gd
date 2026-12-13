class_name CombatPreparation
extends ColorRect
## 보상 확인과 정비. 드래그로 옮기거나 칸 선택·상세 버튼으로 같은 동작을 실행한다 (#345).

signal finished
## 화면 단계·보상·가방·장비·물약이 바뀌어 다시 그린 뒤. 전투가 자동 저장한다(#282). 칸 선택과 확인 창은 바꾸지 않는다.
signal changed

## 확인 창 모양은 프로젝트 공용 테마에서 가져온다(#262).
const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const USED_ICON_TINT: Color = Color(0.6, 0.6, 0.6)
const TEXT_COLOR: Color = Color("f2e9d8")
const DIM_COLOR: Color = Color("9aa3b2")
## 포커스·강조 단일 색(docs/design/pixel-art.md UI·아트 개편 기준 #911).
const FOCUS_COLOR: Color = Color("e5a952")
const GOLD_COLOR: Color = Color("e5a952")
const SELECT_COLOR: Color = Color("e5a952")
const LINE_COLOR: Color = Color("3a4354")
const POSITIVE_COLOR: Color = Color("4ade80")
const DOWN_COLOR: Color = Color("ef4444")
const PANEL_COLOR: Color = Color("161a22")
const CELL_COLOR: Color = Color("171b24")
const HOVER_COLOR: Color = Color("2b3444")
const VOID_COLOR: Color = Color("0d0f14")
const UNIT_FRAME: String = "res://scenes/combat/art/units/%s/idle/right/000.png"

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
## 승리 때 줍지 않아 사라진 상자 아이템 수. 보상 확인 단계에서 알린다.
var lost_floor_items: int:
	get: return state.lost_floor_items
	set(value): state.lost_floor_items = value
var maintaining: bool:
	get: return state.maintaining
	set(value): state.maintaining = value
var final_stage: bool:
	get: return state.final_stage
	set(value): state.final_stage = value
var last_in_act: bool:
	get: return state.last_in_act
	set(value): state.last_in_act = value
var title_label: Label
var run_track_label: Label
var hint_label: Label
var enable_button: Button
var cards: VBoxContainer
## 받지 않은 보상과 공용 가방 칸.
var content: VBoxContainer
var detail_panel: PanelContainer
var detail: VBoxContainer
var continue_button: Button
var discard_dialog: ConfirmationDialog
var bag_notice: Label
var skip_confirmation: CheckBox
var confirmation_text: Label
var _cells: ButtonGroup
## 오른쪽 패널 맨 아래 줄의 칸(가방 칸, 가방이 비면 보상 칸). 방향키 아래로 상세 패널의 동작 버튼에 간다(#272).
var _exits: Array[Button] = []
## 칸과 버튼의 설명. 호버와 키보드·컨트롤러 포커스에 스킬 바와 같은 모양·시점으로 띄운다(#274).
var _tooltip: HoverTooltip = HoverTooltip.new()
var _drag_targets: Array[Control] = []


func _ready() -> void:
	# 이 노드는 CanvasLayer 아래라 테마를 상속받지 못한다. 정비 화면 전체가 공용 테마를 쓴다.
	theme = UI_THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = VOID_COLOR
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	margin.add_child(layout)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	layout.add_child(top)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 16)
	top.add_child(title_label)
	run_track_label = _label(top, "", GOLD_COLOR, false)
	run_track_label.name = "RunTrack"
	run_track_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_label = _label(top, "", DIM_COLOR, false)
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	enable_button = _button(top, tr("정비 종료 확인 다시 켜기"), "EnableConfirmation")
	enable_button.pressed.connect(func() -> void:
		state.enable_finish_confirmation()
		enable_button.disabled = true
		continue_button.grab_focus())
	var main: HBoxContainer = HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 6)
	layout.add_child(main)
	cards = VBoxContainer.new()
	cards.add_theme_constant_override("separation", 6)
	main.add_child(cards)
	var items: PanelContainer = _panel(main, LINE_COLOR)
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	items.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 4)
	scroll.add_child(content)
	detail_panel = _panel(layout, LINE_COLOR)
	detail_panel.custom_minimum_size.y = 74
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 2)
	detail_panel.add_child(detail)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(bottom)
	bag_notice = _label(bottom, "", TEXT_COLOR)
	bag_notice.name = "BagNotice"
	bag_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bag_notice.hide()
	continue_button = Button.new()
	continue_button.name = "Continue"
	continue_button.theme_type_variation = &"AccentButton"
	continue_button.custom_minimum_size = Vector2(132, 26)
	continue_button.pressed.connect(advance)
	bottom.add_child(continue_button)
	# 화면이 낮으면 상세의 예약 여백부터 줄이고, 실제 내용의 최소 높이는 보존한다.
	var fit_detail: Callable = func() -> void:
		var padding: int = margin.get_theme_constant("margin_top") + margin.get_theme_constant("margin_bottom")
		var others: float = layout.get_combined_minimum_size().y - detail_panel.get_combined_minimum_size().y
		detail_panel.custom_minimum_size.y = clampf(size.y - padding - others, 0.0, 74.0)
	resized.connect(fit_detail)
	layout.minimum_size_changed.connect(fit_detail)
	discard_dialog = ConfirmationDialog.new()
	discard_dialog.name = "Discard"
	discard_dialog.theme = UI_THEME
	discard_dialog.title = tr("정비 종료 확인")
	discard_dialog.ok_button_text = tr("마치기")
	discard_dialog.cancel_button_text = tr("돌아가기")
	discard_dialog.dialog_hide_on_ok = false
	discard_dialog.confirmed.connect(confirm_action)
	discard_dialog.canceled.connect(_hide_discard)
	discard_dialog.get_label().hide()
	var confirmation_content: VBoxContainer = VBoxContainer.new()
	discard_dialog.add_child(confirmation_content)
	confirmation_text = _label(confirmation_content, "", TEXT_COLOR, false)
	skip_confirmation = CheckBox.new()
	skip_confirmation.name = "SkipConfirmation"
	skip_confirmation.text = tr("더 이상 이 메시지를 띄우지 않음")
	confirmation_content.add_child(skip_confirmation)
	add_child(discard_dialog)
	_tooltip.hidden_when = func() -> bool: return discard_dialog.visible or get_viewport().gui_is_dragging()
	add_child(_tooltip)
	hide()


func open_rewards(
	model: CombatLoot, allies: Array[CombatUnit], drops: Array[Dictionary],
	is_final: bool, is_last_in_act: bool, is_maintaining: bool = false, lost_drops: int = 0
) -> void:
	if visible or not state.open(model, allies, drops, is_final, is_last_in_act, is_maintaining, lost_drops):
		return
	show()
	refresh()
	continue_button.grab_focus()


func advance() -> void:
	if not visible or discard_dialog.visible:
		return
	match state.request_continue():
		CombatPreparationState.ContinueOutcome.MAINTENANCE:
			refresh()
			continue_button.grab_focus()
		CombatPreparationState.ContinueOutcome.CONFIRM_FINISH:
			var lines: PackedStringArray = [tr("받지 않은 아이템이 있습니다.")]
			var unassigned_potions: int = state.unassigned_bag_potion_count()
			if unassigned_potions > 0:
				lines.append(tr("공용 가방에 물약 %d개가 남아 있습니다. 전투에서 쓰려면 캐릭터 물약 칸에 넣어 두세요.") % unassigned_potions)
			lines.append(tr("마치시겠습니까?"))
			discard_dialog.title = tr("정비 종료 확인")
			discard_dialog.ok_button_text = tr("마치기")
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
	discard_dialog.exclusive = true
	discard_dialog.popup_centered(Vector2i(360, 120))
	# 연속 Enter 입력으로도 파괴적 결정을 확정하지 않게 돌아가기를 기본 선택한다.
	discard_dialog.get_cancel_button().grab_focus()


func request_discard(index: int) -> void:
	if not visible or discard_dialog.visible or not state.request_discard(index):
		return
	discard_dialog.title = tr("가방 아이템 버리기")
	discard_dialog.ok_button_text = tr("버리기")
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
	bag_notice.text = tr_n("가방 공간이 %d칸 부족합니다.\n장착·물약 분배 또는 가방 아이템의 ‘버리기’로 공간을 확보합니다.",
		"가방 공간이 %d칸 부족합니다.\n장착·물약 분배 또는 가방 아이템의 ‘버리기’로 공간을 확보합니다.", missing) % missing
	bag_notice.show()
	continue_button.grab_focus()


func refresh() -> void:
	bag_notice.hide()
	_drag_targets.clear()
	for parent: Node in [cards, content]:
		for child: Node in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	_cells = ButtonGroup.new()
	_exits.clear()
	state.clear_selection()
	title_label.text = tr("정비") if maintaining else tr_n("보상 · %d개", "보상 · %d개", rewards.size()) % rewards.size()
	run_track_label.text = _run_track_text()
	hint_label.text = (tr("아이템을 끌거나, 선택 후 아래 버튼으로 옮깁니다.") if maintaining
		else tr("받은 보상을 확인합니다. 정비에서 캐릭터에게 나눠 줍니다."))
	continue_button.text = (tr("3막 졸업") if final_stage else tr("다음 막 시작") if last_in_act
		else tr("다음 스테이지")) if maintaining else tr("정비하기")
	enable_button.visible = maintaining
	enable_button.disabled = state.confirm_finish
	for index: int in range(party.size()):
		_render_card(index)
	if lost_floor_items > 0 and not maintaining:
		_label(content, tr_n("줍지 않은 아이템 %d개가 사라졌습니다", "줍지 않은 아이템 %d개가 사라졌습니다", lost_floor_items)
			% lost_floor_items, DIM_COLOR, false).name = "LostFloorItems"
	_label(content, tr_n("받지 않은 보상 %d개",
		"받지 않은 보상 %d개", rewards.size()) % rewards.size()
		if not rewards.is_empty() else tr("남은 보상 없음"), GOLD_COLOR, false)
	var reward_grid: GridContainer = _grid(content, 7)
	for index: int in range(rewards.size()):
		var reward: Button = _cell(reward_grid, rewards[index], "", "Item%d" % index, GOLD_COLOR)
		_drag_slot(reward, "reward", index)
		reward.pressed.connect(func() -> void: select_cell("reward", index))
		if loot.bag.is_empty() and index + reward_grid.columns >= rewards.size():
			_exits.append(reward)
	_label(content, tr("공용 가방 · %d/%d칸") % [loot.bag.size(), loot.bag_limit()])
	var bag_grid: GridContainer = _grid(content, 6)
	for index: int in range(loot.bag_limit()):
		if index < loot.bag.size():
			var bag_cell: Button = _cell(bag_grid, loot.bag[index], "", "BagItem%d" % index, LINE_COLOR)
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
	_label(content, tr("남은 보상은 정비를 마칠 때 공용 가방에 보관합니다."), DIM_COLOR)
	var unassigned_potions: int = state.unassigned_bag_potion_count()
	if unassigned_potions > 0:
		var notice: Label = _label(content,
			tr("공용 가방에 물약 %d개가 남아 있습니다. 전투에서 쓰려면 캐릭터 물약 칸에 넣어 두세요.") % unassigned_potions,
			GOLD_COLOR)
		notice.name = "UnassignedPotionNotice"
	_render_detail()
	# 상태를 바꾸는 동작과 화면 단계 전환만 다시 그린다.
	changed.emit()


func _render_card(index: int) -> void:
	var unit: CombatUnit = party[index]
	var card: PanelContainer = _panel(cards, LINE_COLOR, 0)
	card.custom_minimum_size = Vector2(300, 97)
	_drag_slot(card, "ally", index)
	# 목업 좌표를 그대로 쓰려고 카드 안은 고정 배치한다.
	var area: Control = Control.new()
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(area)
	var portrait_well: Panel = Panel.new()
	portrait_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_well.position = Vector2(6, 4)
	portrait_well.size = Vector2(64, 64)
	portrait_well.add_theme_stylebox_override("panel", _themed_panel_style("SlotInset", 0))
	area.add_child(portrait_well)
	var portrait: TextureRect = TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture = load(UNIT_FRAME % unit.get_art_id()) as Texture2D
	portrait.material = preload("res://scenes/combat/art/pixel_art.tres")
	portrait.position = Vector2(6, 4)
	portrait.size = Vector2(64, 64)
	if unit.hit_points <= 0:
		portrait.modulate = Color(0.35, 0.35, 0.35)
	area.add_child(portrait)
	# 글자 줄은 카드 위 테두리와 아래 줄에 닿지 않게 13 논리px 간격으로 둔다(#964).
	var name_line: Label = _label(area, tr("%s  AC %d · 이동 %d") % [
		unit.get_display_name(), unit.get_armor_class(), unit.get_movement()], TEXT_COLOR, false)
	name_line.name = "Name%d" % index
	name_line.position = Vector2(76, 3)
	_fit_card_text(name_line)
	var hit_points: Label = _label(area, tr("HP %d / %d") % [unit.hit_points, unit.get_max_hit_points()],
		TEXT_COLOR, false)
	if unit.hit_points <= 0:
		hit_points.text = tr("HP %d / %d · 전투 불능") % [unit.hit_points, unit.get_max_hit_points()]
		hit_points.add_theme_color_override("font_color", DOWN_COLOR)
	hit_points.position = Vector2(76, 17)
	var bar: ColorRect = ColorRect.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.color = Color("10131a")
	bar.position = Vector2(76, 32)
	bar.size = Vector2(120, 4)
	area.add_child(bar)
	var hp_ratio: float = clampf(float(unit.hit_points) / unit.get_max_hit_points(), 0.0, 1.0)
	var fill: ColorRect = ColorRect.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.color = DOWN_COLOR if hp_ratio <= 0.3 else POSITIVE_COLOR
	fill.size = Vector2(120.0 * hp_ratio, 4)
	bar.add_child(fill)
	var stats: Label = _label(area, _equipment_text(unit.weapon, tr("무기 없음"), unit, true) + "\n"
		+ _equipment_text(unit.armor, tr("방어구 없음"), unit, true), DIM_COLOR, false)
	stats.name = "Equipment%d" % index
	stats.position = Vector2(76, 38)
	_fit_card_text(stats)
	for slot: int in range(2):
		var x: float = 214.0 + slot * 42.0
		var item: Dictionary = unit.armor if slot == 1 else unit.weapon
		var cell: Button = _cell(area, item, unit.get_art_id(), ("Armor%d" if slot == 1 else "Weapon%d") % index,
			LINE_COLOR, unit)
		cell.position = Vector2(x, 2)
		_drag_slot(cell, "armor" if slot == 1 else "weapon", index)
		cell.pressed.connect(func() -> void: select_cell("armor" if slot == 1 else "weapon", index))
		var caption: Label = _label(area, tr("방어구") if slot == 1 else tr("무기"), DIM_COLOR, false)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.size.x = 44
		caption.position = Vector2(x - 4, 37)
	var potions: HBoxContainer = HBoxContainer.new()
	potions.position = Vector2(6, 74)
	potions.add_theme_constant_override("separation", 2)
	area.add_child(potions)
	potions.name = "Potions%d" % index
	potions.mouse_filter = Control.MOUSE_FILTER_STOP
	# 물약 줄은 놓는 곳이다. 끌기는 채운 물약 칸에서만 시작한다.
	_drag_slot(potions, "potion", index)
	# 입력 20 논리px 칸에 16 논리px 그림. 같은 0.5배 규칙의 32px 원본을 쓴다(#362).
	for slot: int in range(loot.potion_limit()):
		var id: String = unit.potions[slot] if slot < unit.potions.size() else ""
		var cell: Button = _cell(potions, {}, "", "PotionSlot%d_%d" % [index, slot], LINE_COLOR)
		cell.custom_minimum_size = Vector2(20, 20)
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_theme_constant_override("icon_max_width", 16)
		if id.is_empty():
			cell.tooltip_text = tr("빈 물약 칸")
		else:
			cell.icon = load(loot.pip_icon_path(id)) as Texture2D
			cell.tooltip_text = loot.describe(loot.make_item(id))
		_drag_slot(cell, "potion", index, slot)
		cell.pressed.connect(func() -> void: select_cell("potion", index, slot))
	_label(potions, tr("물약 %d/%d") % [unit.potions.size(), loot.potion_limit()], DIM_COLOR, false).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var abilities_row: RichTextLabel = RichTextLabel.new()
	abilities_row.name = "Abilities%d" % index
	abilities_row.bbcode_enabled = true
	abilities_row.scroll_active = false
	abilities_row.autowrap_mode = TextServer.AUTOWRAP_OFF
	abilities_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	abilities_row.add_theme_constant_override("line_spacing", -2)
	abilities_row.position = Vector2(128, 68)
	abilities_row.size = Vector2(168, 28)
	var row1: PackedStringArray = []
	var row2: PackedStringArray = []
	for ab_idx: int in range(CombatUnit.ABILITY_IDS.size()):
		var ability: CombatUnit.Ability = ab_idx as CombatUnit.Ability
		var entry: String = "[img=12x12]%s[/img]%s" % [
			CombatUnit.ABILITY_ICON_DIR + CombatUnit.ABILITY_IDS[ability] + ".png",
			CombatActionRules.colorize(CombatUnit.ability_die_text(unit, ability)),
		]
		if ab_idx < 3:
			row1.append(entry)
		else:
			row2.append(entry)
	abilities_row.text = " ".join(row1) + "\n" + " ".join(row2)
	area.add_child(abilities_row)


func select_cell(kind: String, index: int, slot: int = -1) -> void:
	if state.select_item(kind, index, slot):
		_render_detail()


func _render_detail() -> void:
	for child: Node in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	detail_panel.add_theme_stylebox_override("panel",
		_themed_panel_style("HudAccentFrame" if state.has_selection() else "HudPanel", 6))
	if not state.has_selection():
		_label(detail, tr("칸을 클릭하면 여기에 아이템과 동작이 나옵니다. 방향키로 칸을 옮기고 Enter로 고릅니다.")
			if maintaining else tr("칸을 클릭하면 아이템 수치를 봅니다."), DIM_COLOR)
		_link_detail_focus([])
		return
	var selected_kind: String = state.selected_kind
	var selected_index: int = state.selected_index
	var selected_slot: int = state.selected_slot
	var owner_unit: CombatUnit = state.selected_owner()
	var item: Dictionary = state.selected_item()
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
		icon.modulate = USED_ICON_TINT
	icon.material = preload("res://scenes/combat/art/pixel_art.tres")
	row.add_child(icon)
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	_label(info, _equipment_text(item, tr("빈 물약 칸") if selected_kind == "potion"
		else tr("무기 없음") if selected_kind == "weapon" else tr("방어구 없음"), owner_unit))
	var action_bar: HBoxContainer = HBoxContainer.new()
	action_bar.add_theme_constant_override("separation", 8)
	var discard: Button
	var actions: HFlowContainer = HFlowContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 2)
	match selected_kind:
		"reward", "bag":
			var from_bag: bool = selected_kind == "bag"
			_label(info, ((tr("공용 가방 · 물약은 한 개씩 받습니다.") if loot.kind_of(item) == "potion" else tr("공용 가방 · 교체하면 기존 장비는 이 칸으로 옵니다.")) if from_bag
				else tr("받지 않은 보상 · 교체한 장비는 가방에 보관합니다.")) if maintaining
				else tr("정비하기를 누른 뒤 캐릭터에게 나눠 줍니다."), DIM_COLOR)
			if maintaining:
				for ally: int in range(party.size()):
					_receive_button(actions, item, selected_index, ally, from_bag)
				if from_bag:
					discard = _button(action_bar, tr("버리기"), "DiscardItem")
					discard.size_flags_vertical = Control.SIZE_SHRINK_END
					_style_button(discard, DOWN_COLOR)
					discard.tooltip_text = tr("가방에서 1개를 영구 제거합니다. 장비 교체·해제가 아닙니다.")
					var index: int = selected_index
					discard.pressed.connect(func() -> void: request_discard(index))
		"potion":
			if item.is_empty():
				_label(info, tr("보상·가방의 물약을 받으면 채워집니다."), DIM_COLOR)
			else:
				_label(info, (tr("%s의 물약 칸 · 넘기면 받는 캐릭터의 다음 빈 칸에 들어갑니다.") if maintaining
					else tr("%s의 물약 칸 · 정비에서 넘길 수 있습니다.")) % _short_name(owner_unit), DIM_COLOR)
				if maintaining:
					for target: int in range(party.size()):
						if target != selected_index:
							_transfer_button(actions, selected_index, selected_slot, target)
		"weapon":
			_label(info, tr("%s의 무기 · 무기는 해제할 수 없습니다.") % _short_name(owner_unit), DIM_COLOR)
		"armor":
			_label(info, (tr("%s의 방어구 · 해제하면 공용 가방 빈 칸에 보관합니다.") if maintaining
				else tr("%s의 방어구 · 정비에서 해제할 수 있습니다.")) % _short_name(owner_unit), DIM_COLOR)
			var ally: int = selected_index
			if maintaining:
				var unequip: Button = _button(actions, tr("가방으로 해제"), "UnequipArmor%d" % ally)
				unequip.tooltip_text = loot.armor_unequip_blocker(owner_unit)
				unequip.disabled = not unequip.tooltip_text.is_empty()
				unequip.pressed.connect(func() -> void: unequip_armor(ally))
	var buttons: Array[Button] = []
	if actions.get_child_count() > 0 or discard != null:
		if actions.get_child_count() > 0:
			action_bar.add_child(actions)
			action_bar.move_child(actions, 0)
			buttons.assign(actions.get_children().filter(func(child: Node) -> bool: return child is Button))
		else:
			actions.free()
		if discard != null:
			buttons.append(discard)
		detail.add_child(action_bar)
	else:
		actions.free()
		action_bar.free()
	_link_detail_focus(buttons)


## 상세 패널은 왼쪽 아래라 16:9 창의 기하 탐색이 가방 칸에서 진행 버튼으로 건너뛰고,
## 수치 비교 글자로 벌어진 버튼 사이에서는 위 캐릭터 카드로 빠진다(#272). 그래서 이웃을 직접 잇는다.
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
	var button: Button = _button(parent, tr("%s에게 넘기기") % _short_name(party[target]),
		"TransferSlot%d_%dTo%d" % [source, slot, target])
	button.tooltip_text = (tr("받는 캐릭터의 물약이 가득 찼습니다.")
		if party[target].potions.size() >= loot.potion_limit() else "")
	button.disabled = not button.tooltip_text.is_empty()
	button.pressed.connect(func() -> void: transfer_potion(source, target, slot))
	_label(parent, tr("물약 %d/%d") % [party[target].potions.size(), loot.potion_limit()], DIM_COLOR, false)


## 상세 패널의 장착·물약 받기 버튼과 지금 장비 비교.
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
	button.tooltip_text = "" if not full else (tr("물약을 더 가질 수 없습니다.") if potion
		else tr("공용 가방에 빈 칸이 없어 지금 장비를 보관할 수 없습니다."))
	button.disabled = full
	_connect_receive(button, index, ally, from_bag)
	if potion:
		_label(parent, tr("물약 %d/%d") % [unit.potions.size(), loot.potion_limit()], DIM_COLOR, false)
	else:
		var current: Dictionary = (unit.weapon if item_kind == "weapon" else unit.armor).get("stats", {})
		var compare_badge: RichTextLabel = _comparison_badge(unit, current, item["stats"], ally)
		parent.add_child(compare_badge)


## 장비 비교 결과를 대상 캐릭터 이름과 의미 색(+ 초록 / - 빨강) 배지로 만든다(#911).
func _comparison_badge(unit: CombatUnit, current_stats: Dictionary, next_stats: Dictionary, ally: int) -> RichTextLabel:
	var parts: PackedStringArray = []
	for stat: String in current_stats.merged(next_stats):
		if stat not in CombatLoot.STAT_NAMES and stat != "heal_die":
			continue
		var label_text: String = CombatLoot.stat_label(stat, unit)
		if stat == "heal_die":
			var prev_die: int = int(current_stats.get(stat, 0))
			var next_die: int = int(next_stats.get(stat, 0))
			var sign_suffix: String = " (+)" if next_die > prev_die else " (-)" if next_die < prev_die else ""
			var entry: String = "%s %s→%s%s" % [label_text,
				"d%d" % prev_die if prev_die > 0 else "0",
				"d%d" % next_die if next_die > 0 else "0",
				sign_suffix]
			var tone: Color = POSITIVE_COLOR if next_die > prev_die else DOWN_COLOR if next_die < prev_die else DIM_COLOR
			parts.append("[color=#%s]%s[/color]" % [tone.to_html(false), entry])
		else:
			var prev_val: int = int(current_stats.get(stat, 0))
			var next_val: int = int(next_stats.get(stat, 0))
			var delta: int = next_val - prev_val
			var delta_suffix: String = " (%+d)" % delta if delta != 0 else ""
			var entry: String = "%s %+d→%+d%s" % [label_text, prev_val, next_val, delta_suffix]
			var tone: Color = POSITIVE_COLOR if delta > 0 else DOWN_COLOR if delta < 0 else DIM_COLOR
			parts.append("[color=#%s]%s[/color]" % [tone.to_html(false), entry])
	var badge: RichTextLabel = RichTextLabel.new()
	badge.name = "CompareAlly%d" % ally
	badge.bbcode_enabled = true
	badge.fit_content = true
	badge.scroll_active = false
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var summary: String = " · ".join(parts) if not parts.is_empty() else tr("변화 없음")
	badge.text = "[color=#%s]%s:[/color] %s" % [DIM_COLOR.to_html(false), _short_name(unit), summary]
	return badge


## 현재 막·스테이지 진행을 3단계 트랙(1막 ●-○-◇, 보스 클리어 시 ●-●-◆)으로 표시한다(#911).
func _run_track_text() -> String:
	var act: int = 3 if final_stage else 1
	var stage: int = 3 if (final_stage or last_in_act) else 1
	var node: Node = get_parent()
	while node != null:
		var prog: Variant = node.get("progress")
		if prog is CombatActProgress:
			act = (prog as CombatActProgress).act_number()
			stage = (prog as CombatActProgress).stage_in_act()
			break
		node = node.get_parent()
	var s1: String = "●" if stage >= 1 else "○"
	var s2: String = "●" if stage >= 2 else "○"
	var s3: String = "◆" if stage >= 3 else "◇"
	return "%s %s-%s-%s" % [tr("%d막") % act, s1, s2, s3]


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
		hint_label.text = tr("%s에게 %s 넘기기") % [_short_name(party[index]), loot.name_of(data.item)]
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
	control.set_drag_forwarding(
		func(_point: Vector2) -> Variant: return begin_drag(control, kind, index, slot),
		func(_point: Vector2, data: Variant) -> bool: return can_drop_item(data, kind, index),
		func(_point: Vector2, data: Variant) -> void: _drop_item(data, kind, index))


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
	for control: Control in _drag_targets:
		if control is Button or control is Panel or control is PanelContainer:
			var key: String = "normal" if control is Button else "panel"
			if what == NOTIFICATION_DRAG_BEGIN:
				control.set_meta("drag_style", control.get_theme_stylebox(key))
				if can_drop_item(get_viewport().gui_get_drag_data(), control.get_meta("drop_kind"), control.get_meta("drop_index")):
					control.add_theme_stylebox_override(key, _style(POSITIVE_COLOR, 0, 2, HOVER_COLOR))
			elif control.has_meta("drag_style"):
				control.add_theme_stylebox_override(key, control.get_meta("drag_style"))


func _short_name(unit: CombatUnit) -> String:
	return unit.get_short_name()


func _equipment_text(item: Dictionary, empty: String, owner: CombatUnit = null, first_line_only: bool = false) -> String:
	if item.is_empty() or loot == null:
		return empty
	var text: String = loot.describe(item, owner)
	return text.split("\n")[0] if first_line_only else text


func _icon(item: Dictionary, unit_id: String) -> Texture2D:
	if loot == null:
		return null
	var path: String = loot.icon_path(item, unit_id)
	return null if path.is_empty() else load(path) as Texture2D


## 아이템 칸. 고르면 파란 테두리가 남는다.
func _cell(parent: Node, item: Dictionary, unit_id: String, node_name: String, border: Color, owner: CombatUnit = null) -> Button:
	var cell: Button = HoverTooltip.HoverButton.new()
	_tooltip.attach(cell)
	cell.name = node_name
	cell.custom_minimum_size = Vector2(36, 36)
	cell.toggle_mode = true
	cell.button_group = _cells
	cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_theme_constant_override("icon_max_width", CombatActionRules.ICON_SIZE)
	cell.icon = _icon(item, unit_id)
	if CombatLoot.is_item_spent(item):
		for icon_color: String in ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color"]:
			cell.add_theme_color_override(icon_color, USED_ICON_TINT)
	cell.material = preload("res://scenes/combat/art/pixel_art.tres")
	if not item.is_empty() and loot != null:
		cell.tooltip_text = loot.describe(item, owner)
	for state: String in ["normal", "hover", "disabled"]:
		cell.add_theme_stylebox_override(state,
			_style(border.lightened(0.25) if state == "hover" else border, 0, 1,
				HOVER_COLOR if state == "hover" else CELL_COLOR))
	for state: String in ["pressed", "hover_pressed"]:
		cell.add_theme_stylebox_override(state, _style(SELECT_COLOR, 0, 2, HOVER_COLOR))
	var focus: StyleBoxFlat = _style(FOCUS_COLOR, 0)
	focus.draw_center = false
	cell.add_theme_stylebox_override("focus", focus)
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


func _style(border: Color, padding: int, width: int = 1, background: Color = PANEL_COLOR) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(padding)
	return style


## wrap이 거짓이면 한 줄 글자다. 고정 배치 카드 안에서는 줄바꿈 폭이 없어 한 줄로 쓴다.
func _label(parent: Node, text: String, font_color: Color = TEXT_COLOR, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", font_color)
	parent.add_child(label)
	return label


## 카드 글자는 x 76에서 장비 칸 앞(x 212)까지 쓴다. 넘치면 "…"로 줄이고 마우스를 올리면 전체 글을 보인다(#964).
func _fit_card_text(label: Label) -> void:
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size.x = 136.0
	_tooltip.attach(label)


func _button(parent: Node, text: String, node_name: String) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	_tooltip.attach(button)
	button.name = node_name
	button.text = text
	parent.add_child(button)
	return button


## 목업의 낮은 버튼. 기본 테마보다 위아래 여백이 작아 캐릭터 카드 한 줄에 들어간다.
func _style_button(button: Button, border: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = _style(border.lightened(0.3) if state.begins_with("hover") else border, 0, 1,
			HOVER_COLOR if state.begins_with("hover") else Color("1f2530") if state != "disabled" else Color("1b1e26"))
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		if state == "focus":
			style.draw_center = false
			style.border_color = FOCUS_COLOR
		elif state == "disabled":
			style.border_color = LINE_COLOR
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_disabled_color", Color("6e7787"))
