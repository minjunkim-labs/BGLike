class_name ForgeScreen
extends HubScreen
## 재련소 화면(#1168). 왼쪽에서 장비를, 오른쪽에서 굴릴 주사위를 고르고 아래 칸에서 재련하거나 분해한다.
## 굴리기 전에 파손, 유지, 성공을 확률로 보이고, 자세한 규칙은 올렸을 때만 보인다.

const BAG_COLUMNS: int = 6
const ROLLER_HEIGHT: float = 94.0
const PORTRAIT_SIDE: float = 24.0
const FOCUS_GAP: float = 2.0
## 고정을 켜고 꺼도 버튼의 자리가 그대로인 폭.
const HOLD_WIDTH: float = 48.0
const FATE_TONES: Array[Color] = [UiType.BAD_COLOR, UiType.TEXT_COLOR, UiType.GOOD_COLOR]
const VERDICT_WIDTH: float = 234.0
const RESULT_CARD_HEIGHT: float = 84.0
const CHOICE_HEIGHT: float = 22.0
const REFINE_SIZE: Vector2 = Vector2(166.0, 26.0)
const CONFIRMATION_TEXT_WIDTH: float = 336.0
## 성공과 파손은 주사위의 결과음 대신 대장간 소리를 낸다. 유지는 주사위의 실패음 그대로다.
const SUCCESS_SOUND: AudioStream = preload("res://scenes/combat/audio/forge_success.ogg")
const BREAK_SOUND: AudioStream = preload("res://scenes/combat/audio/forge_break.ogg")

var forge: ForgeRules
## 고른 장비의 자리. 없으면 빈 글과 -1이다.
var place: String = ""
var index: int = -1
## 이번 재련에서 지킬 수치.
var held: Array[String] = []
## 굴릴 캐릭터의 번호.
var roller: int = -1
## 방금 굴린 결과. 고르기를 마치거나 다른 장비를 고르면 비운다. 이어한 화면의 고르기에는 없다.
var last_roll: ForgeRules.Roll
## 굴린 장비의 굴리기 전 모습. 부서져 자리에서 사라진 뒤에도 보인다.
var rolled_item: Dictionary = {}
var stones: GoldAmount
var work: VBoxContainer
var die: HubDie
var dismantle_dialog: ConfirmationDialog
var dismantle_text: Label


func open(facility: HubRules) -> void:
	super(facility)
	forge = facility as ForgeRules
	if not forge.pending.is_empty():
		_choose_gear(forge.pending.place, forge.pending.index)
	else:
		_choose_default()


func _ready() -> void:
	stones = GoldAmount.new()
	stones.name = "RefiningStone"
	(stones.get_child(0) as TextureRect).texture = CombatUnit.stat_icon("refining_stone")
	stones.tooltip_text = tr("재련석\n장비를 분해하면 획득, 재련할 때 소모\n런이 끝나면 소멸")
	_build_dialog()
	super()
	# 이 화면에서 가장 중요한 버튼은 `재련`이다.
	leave_button.theme_type_variation = &""
	gold.add_sibling(stones)
	gold.get_parent().move_child(stones, gold.get_index())
	tooltip.attach(stones)
	tooltip.hidden_when = func() -> bool: return dismantle_dialog.visible
	# 주사위의 설명은 고르면 아래 칸에 보인다.
	tooltip.shown_elsewhere = func(target: Control) -> bool: return ItemCell.is_item(target) or target.name.begins_with("Roller_")
	tooltip.format = func(target: Control) -> String:
		return ItemCell.format_tooltip(target) if target.has_meta(ItemCell.TIP_META) else HoverTooltip.headed(target.tooltip_text)


func _title() -> String:
	return tr("재련소")


## 고른 장비 칸에서 시작한다. 연속 Enter로 값을 치르거나, 나빠진 결과를 받거나, 나가지 않는다.
func _first_focus() -> Control:
	var cell: Control = find_child(selected, true, false) as Control if not selected.is_empty() else null
	return cell if cell != null else body.find_child("Gear_*", true, false) as Control


func _fill_body() -> void:
	stones.show_amount(forge.loot.refining_stones)
	var list: PanelContainer = make_panel()
	body.add_child(list)
	var gear: VBoxContainer = UiType.column([make_step(1, tr("장비 선택")), _dim(tr("장착 중"))], 4)
	list.add_child(gear)
	var worn: HBoxContainer = UiType.row([], 4)
	for ally: int in range(forge.party.size()):
		var unit: CombatUnit = forge.party[ally]
		var portrait: TextureRect = UiType.icon(CombatUnit.portrait_texture(unit.get_art_id()), PORTRAIT_SIDE)
		portrait.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		if unit.hit_points <= 0:
			portrait.modulate = Color("595959")
		worn.add_child(portrait)
		for kind: String in ["weapon", "armor"]:
			worn.add_child(_gear_cell(kind, ally, unit))
	gear.add_child(worn)
	gear.add_child(_dim(tr("가방")))
	var bag: GridContainer = GridContainer.new()
	bag.columns = BAG_COLUMNS
	bag.add_theme_constant_override("h_separation", 4)
	bag.add_theme_constant_override("v_separation", 4)
	bag.custom_minimum_size.x = BAG_COLUMNS * (ItemCell.SIDE + 4.0) - 4.0
	for slot: Array in forge.gear_slots():
		if slot[0] == "bag":
			bag.add_child(_gear_cell("bag", slot[1], null))
	if bag.get_child_count() == 0:
		gear.add_child(_dim(tr("장비 없음")))
	gear.add_child(bag)
	var panel: PanelContainer = make_panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	work = UiType.column([], 4)
	panel.add_child(work)
	_fill_work()


func _gear_cell(slot_place: String, slot_index: int, unit: CombatUnit) -> Control:
	var item: Dictionary = forge.item_at(slot_place, slot_index)
	if item.is_empty():
		var empty: Panel = Panel.new()
		empty.custom_minimum_size = Vector2(ItemCell.SIDE, ItemCell.SIDE)
		empty.add_theme_stylebox_override("panel", UiFrames.box("slot_inset"))
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return empty
	var cell: Button = ItemCell.create(_cell_name(slot_place, slot_index), forge.loot, item, tooltip, cells, "slot_inset",
		unit.get_art_id() if unit != null else "")
	cell.set_pressed_no_signal(cell.name == selected)
	# 결과를 고르기 전에는 다른 장비로 옮기지 못한다.
	cell.disabled = not forge.pending.is_empty() and not cell.button_pressed
	cell.pressed.connect(select.bind(slot_place, slot_index))
	watch(cell)
	return cell


static func _cell_name(slot_place: String, slot_index: int) -> String:
	return "Gear_%s_%d" % [slot_place, slot_index]


## 굴리는 동안에는 다시 그리지 않는다. 구르던 주사위가 사라지면 굴림이 끝나지 않는다.
func refresh() -> void:
	if not locked:
		super()


func select(new_place: String, new_index: int) -> void:
	if locked:
		# 눌러도 고른 칸이 바뀌어 보이지 않게 한다.
		(find_child(selected, true, false) as Button).button_pressed = true
		return
	if forge.pending.is_empty():
		last_roll = null
		rolled_item = {}
		_choose_gear(new_place, new_index)
	refresh()


func _choose_gear(new_place: String, new_index: int) -> void:
	if place != new_place or index != new_index:
		held.clear()
	place = new_place
	index = new_index
	selected = _cell_name(place, index) if index >= 0 else ""


## 재련할 수 있는 첫 장비를 고른다. 화면을 열자마자 무엇을 하는 곳인지 보인다.
## 재련석이 모자라 분해부터 해야 하면 착용 장비보다 가방 장비를 먼저 고른다.
func _choose_default() -> void:
	var slots: Array[Array] = forge.gear_slots()
	if forge.loot.refining_stones < ForgeRules.STONE_COST:
		var bag: Array[Array] = slots.filter(func(slot: Array) -> bool: return slot[0] == "bag")
		slots = bag if not bag.is_empty() else slots
	_choose_gear("", -1)
	for slot: Array in slots:
		if index < 0 or not forge.loot.enhanceable_stats(forge.item_at(slot[0], slot[1])).is_empty():
			_choose_gear(slot[0], slot[1])
		if not forge.loot.enhanceable_stats(forge.item_at(place, index)).is_empty():
			return


## 지금 보이는 장비. 굴린 뒤 부서졌으면 굴리기 전의 모습이다.
func _shown_item() -> Dictionary:
	return rolled_item if not rolled_item.is_empty() else forge.item_at(place, index)


## 굴리는 동안과 부서진 뒤, 결과를 고르기 전. 이때는 주사위 대신 결과를 보인다.
func _has_result() -> bool:
	return last_roll != null or not forge.pending.is_empty()


func refine() -> void:
	if locked:
		return
	var item: Dictionary = forge.item_at(place, index).duplicate(true)
	# 결과는 이 순간 정해져 저장된다. 주사위가 멈출 때까지는 부서진 것도 알리지 않으려고 장비 목록을 그대로 둔다.
	var roll: ForgeRules.Roll = forge.refine(place, index, roller, held)
	if roll == null:
		return
	last_roll = roll
	rolled_item = item
	locked = true
	leave_button.disabled = true
	gold.show_amount(forge.loot.gold)
	stones.show_amount(forge.loot.refining_stones)
	_fill_work()
	_redraw_detail()
	var outcome: HubDie.Outcome = _outcome(roll, item)
	await die.roll_to(roll.face, outcome, BREAK_SOUND if roll.broken else SUCCESS_SOUND if outcome == HubDie.Outcome.HIT else null)
	if not is_inside_tree():
		return
	locked = false
	if roll.broken:
		_choose_gear("", -1)
	else:
		rolled_item = {}
	refresh()
	# 구르는 동안 플레이어가 옮긴 포커스는 그대로 둔다.
	if get_viewport().gui_get_focus_owner() == null:
		focus_first()


func resolve(take: bool) -> void:
	if locked or forge.pending.is_empty():
		return
	forge.resolve(take)
	last_roll = null
	refresh()
	focus_first()


func request_dismantle() -> void:
	var item: Dictionary = forge.item_at(place, index)
	if locked or not forge.pending.is_empty() or not forge.is_gear(item):
		return
	dismantle_text.text = tr("%s\n분해하면 재련석 %d개를 얻습니다. 되돌릴 수 없습니다.") % [
		forge.loot.describe(item, _owner_unit()).get_slice("\n", 0), forge.dismantle_yield(item)]
	dismantle_text.size.x = CONFIRMATION_TEXT_WIDTH
	dismantle_dialog.exclusive = true
	dismantle_dialog.popup_centered(Vector2i(360, 100))
	# 연속 Enter로 장비를 잃지 않게 돌아가기를 먼저 고른다.
	dismantle_dialog.get_cancel_button().grab_focus()


func confirm_dismantle() -> void:
	if not dismantle_dialog.visible:
		return
	_hide_dialog()
	forge.dismantle(place, index)
	# 이어서 분해하기 쉽게 가방에서는 그 자리로 당겨진 장비를 고른다.
	var next: Array[Array] = forge.gear_slots().filter(func(slot: Array) -> bool:
		return place == "bag" and slot[0] == "bag" and slot[1] >= index)
	if next.is_empty():
		_choose_default()
	else:
		_choose_gear("bag", next[0][1])
	held.clear()
	refresh()
	focus_first()


func _hide_dialog() -> void:
	dismantle_dialog.exclusive = false
	dismantle_dialog.hide()


## 오른쪽 판. 굴리기 전에는 수치와 주사위, 굴린 뒤에는 결과와 고를 두 수치다.
func _fill_work() -> void:
	_empty(work)
	die = null
	var item: Dictionary = _shown_item()
	if item.is_empty():
		return
	if _has_result():
		_add_result(item)
	elif forge.loot.enhanceable_stats(item).is_empty():
		work.add_child(_dim(tr("재련 불가")))
	else:
		_add_stats(item)
		_add_rollers(item)


## 강화할 수 있는 수치마다 한 줄. 실제 수치, 강화가 찬 칸, 이번 재련에서 지키는 버튼이다.
## 아직 강화한 적이 없으면 빈 칸 셋은 뜻이 없어 보이지 않는다.
func _add_stats(item: Dictionary) -> void:
	var lines: Array[ItemComparison.Row] = _refinable_rows(item)
	var enhanced: bool = _points(item, forge.loot.enhanceable_stats(item)) > 0
	work.add_child(_stat_grid(lines, func(row: ItemComparison.Row) -> Array[Control]:
		var tail: Array[Control] = []
		if enhanced:
			tail.append_array([_dim_label(tr("강화")), ForgeMarks.Pips.new(CombatLoot.enhancement(item, row.stat))])
		if lines.size() > 1:
			tail.append(_hold_button(row.stat))
		return tail))


## 그림, 이름, 값을 세로로 맞춘 표. tail은 줄마다 끝에 붙일 것을 만든다. 모든 줄이 같은 수를 돌려준다.
func _stat_grid(lines: Array[ItemComparison.Row], tail: Callable) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	for row: ItemComparison.Row in lines:
		var parts: Array[Control] = [UiType.icon(load(CombatLoot.stat_icon_path(row.stat)) as Texture2D, 12.0),
			_dim_label(CombatLoot.stat_label(row.stat)), UiType.value(row.value)]
		parts.append_array(tail.call(row))
		grid.columns = parts.size()
		for part: Control in parts:
			grid.add_child(part)
	return grid


## 재련으로 바뀌는 수치만 담은 줄. others를 주면 그 아이템과 견준다.
func _refinable_rows(item: Dictionary, others: Array[Dictionary] = []) -> Array[ItemComparison.Row]:
	var stats: Array[String] = forge.loot.enhanceable_stats(item)
	return ItemComparison.rows_against(item, others).filter(func(row: ItemComparison.Row) -> bool: return row.stat in stats)


func _hold_button(stat: String) -> Button:
	var button: Button = make_button(tr("잠금 중") if stat in held else tr("수치 잠금"), "Hold_" + stat)
	button.custom_minimum_size.x = HOLD_WIDTH
	button.toggle_mode = true
	button.set_pressed_no_signal(stat in held)
	button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.tooltip_text = tr("수치 잠금\n이번 재련에서 이 수치는 바뀌지 않음\n파손은 막지 못함")
	UiFrames.put(button, "pressed", UiFrames.box("slot_gold", 6, 2))
	UiFrames.put(button, "hover_pressed", UiFrames.box("slot_gold_hover", 6, 2))
	button.add_theme_stylebox_override("focus", _focus_ring())
	button.toggled.connect(toggle_hold.bind(stat))
	return button


## 금색 테두리가 고른 것을 뜻하는 버튼의 포커스. 바깥에 밝은 테두리를 두른다.
func _focus_ring() -> StyleBoxTexture:
	var ring: StyleBoxTexture = UiFrames.box("focus_light").duplicate() as StyleBoxTexture
	ring.set_expand_margin_all(FOCUS_GAP)
	return ring


## 두 수치를 모두 고정하면 바뀔 것이 없으므로, 하나를 고정하면 다른 고정은 풀린다.
func toggle_hold(on: bool, stat: String) -> void:
	held.clear()
	if on:
		held.append(stat)
	refresh()


func _add_rollers(item: Dictionary) -> void:
	var stats: Array[String] = forge.loot.enhanceable_stats(item)
	work.add_child(make_step(2, tr("힘 주사위 선택")))
	var allies: Array[int] = forge.rollers()
	if roller not in allies:
		roller = allies.reduce(func(best: int, ally: int) -> int: return ally if _sides(ally) > _sides(best) else best) if not allies.is_empty() else -1
	work.add_child(UiType.row([ForgeMarks.FateMark.new(ForgeMarks.Fate.BROKEN), _dim_label(tr("파손되면 장비가 소멸합니다."))], 5))
	var line: HBoxContainer = UiType.row([], 6)
	work.add_child(line)
	var group: ButtonGroup = ButtonGroup.new()
	var now: int = _points(item, stats.filter(func(stat: String) -> bool: return stat not in held))
	for ally: int in allies:
		line.add_child(_roller_card(ally, _odds(ally, item), now, group))


func _odds(ally: int, item: Dictionary) -> ForgeRules.Odds:
	var count: int = forge.loot.enhanceable_stats(item).size()
	return ForgeRules.odds(_sides(ally), count, count - held.size(), forge.party[ally].get_absolute_faces(CombatUnit.Ability.STRENGTH))


func _sides(ally: int) -> int:
	return forge.party[ally].get_ability_sides(CombatUnit.Ability.STRENGTH)


## 강화 점수의 합. 굴린 결과가 전보다 나은지 견줄 때만 쓰고 화면에는 적지 않는다.
static func _points(item: Dictionary, stats: Array[String]) -> int:
	return stats.reduce(func(sum: int, stat: String) -> int: return sum + CombatLoot.enhancement(item, stat), 0)


## now는 고정하지 않은 수치의 지금 강화다. 이 주사위로 재련하면 어떻게 되는지를 띠와 확률로 보인다.
func _roller_card(ally: int, odds: ForgeRules.Odds, now: int, group: ButtonGroup) -> Button:
	var unit: CombatUnit = forge.party[ally]
	var card: Button = make_button("", "Roller_%d" % ally)
	card.custom_minimum_size = Vector2(0.0, ROLLER_HEIGHT)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.accessibility_name = unit.get_short_name()
	card.toggle_mode = true
	card.button_group = group
	card.set_pressed_no_signal(ally == roller)
	for frame: Array in [["normal", "slot"], ["hover", "slot_hover"], ["pressed", "slot_gold"], ["hover_pressed", "slot_gold_hover"]]:
		card.add_theme_stylebox_override(frame[0], UiFrames.box(frame[1]))
	card.add_theme_stylebox_override("focus", _focus_ring())
	var unit_name: Label = UiType.body(unit.get_short_name())
	unit_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head: HBoxContainer = UiType.row([UiType.icon(CombatUnit.portrait_texture(unit.get_art_id()), PORTRAIT_SIDE), unit_name,
		UiType.icon(load(CombatUnit.ABILITY_ICON_DIR + "strength.png") as Texture2D, 12.0),
		UiType.icon(DiceArt.badge(odds.sides), DiceArt.BADGE_SIDE)])
	var percents: Array[int] = _fate_percents(odds, now)
	var fates: GridContainer = GridContainer.new()
	fates.columns = 3
	fates.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fates.add_theme_constant_override("h_separation", 5)
	fates.add_theme_constant_override("v_separation", 0)
	for fate: ForgeMarks.Fate in [ForgeMarks.Fate.BROKEN, ForgeMarks.Fate.SAME, ForgeMarks.Fate.BETTER]:
		var fate_name: Label = UiType.body(_fate_name(fate))
		fate_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var percent: Label = UiType.value("%d%%" % percents[fate])
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var tone: Color = FATE_TONES[fate] if percents[fate] > 0 else UiType.DIM_COLOR
		percent.add_theme_color_override("font_color", tone)
		for part: Control in [ForgeMarks.FateMark.new(fate), fate_name, percent]:
			fates.add_child(part)
	var lines: VBoxContainer = UiType.column([head, ForgeMarks.FateBar.new(percents), fates], 3)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	card.add_child(lines)
	card.tooltip_text = _odds_text(unit, odds)
	card.pressed.connect(func() -> void:
		roller = ally
		refresh_detail())
	return card


## 결과마다의 백분율. 반올림해도 셋을 더하면 100이다.
static func _fate_percents(odds: ForgeRules.Odds, now: int) -> Array[int]:
	var broken: int = roundi(odds.break_chance * 100.0)
	var better: int = mini(roundi(odds.better_chance(now) * 100.0), 100 - broken)
	return [broken, 100 - broken - better, better]


## 세 결과의 이름. 굴리기 전 카드와 결과 화면이 모두 여기서 가져온다.
func _fate_name(fate: ForgeMarks.Fate) -> String:
	return {ForgeMarks.Fate.BROKEN: tr("파손"), ForgeMarks.Fate.SAME: tr("유지"), ForgeMarks.Fate.BETTER: tr("성공")}[fate]


## 주사위의 규칙. 고른 주사위의 것을 첫 줄만 빼고 아래 칸에 보인다.
func _odds_text(unit: CombatUnit, odds: ForgeRules.Odds) -> String:
	var stats: Array[String] = forge.loot.enhanceable_stats(_shown_item())
	var most: int = mini(ForgeRules.total_of(CombatChecks.face_value(odds.sides, odds.sides - odds.absolutes)), CombatLoot.ENHANCE_LIMIT)
	var lines: PackedStringArray = [tr("%s의 힘 d%d") % [unit.get_short_name(), odds.sides]]
	var limits: PackedStringArray = []
	var highest: PackedStringArray = []
	for stat: String in stats:
		if stat not in held:
			limits.append("%s +%d" % [CombatLoot.stat_label(stat), CombatLoot.enhance_value(stat, most)])
			highest.append("%s +%d" % [CombatLoot.stat_label(stat), CombatLoot.enhance_value(stat, CombatLoot.ENHANCE_LIMIT)])
	if most == 0:
		lines.append(tr("강화 없음"))
	else:
		lines.append(tr("성공 시 최대 %s") % ", ".join(limits))
		if not held.is_empty():
			lines.append(tr("잠근 수치에 나온 강화는 버림"))
		elif stats.size() > 1:
			lines.append(tr("어느 쪽이 더 오를지는 무작위"))
	if odds.absolutes > 0:
		lines.append(tr("절대성공 면 %d개: %s 이상, 비용 환급") % [odds.absolutes, ", ".join(highest)])
	return "\n".join(lines)


## 전보다 강화가 늘었는지. 눈이 높아도 강화가 늘지 않았으면 성공으로 보이지 않는다. 비용을 돌려받는 절대성공은 늘 성공이다.
func _outcome(roll: ForgeRules.Roll, before: Dictionary) -> HubDie.Outcome:
	return HubDie.Outcome.HIT if roll.kind == CombatChecks.Face.ABSOLUTE_SUCCESS or _step(before, roll.enhance) > 0 else HubDie.Outcome.MISS


## 새 강화의 합이 전보다 얼마나 큰지.
func _step(before: Dictionary, enhance: Dictionary) -> int:
	return enhance.values().reduce(func(sum: int, points: int) -> int: return sum + points, 0) - _points(before, forge.loot.enhanceable_stats(before))


## 위에는 주사위 ▶ 결과의 이름, 아래에는 고를 두 수치. 이어한 화면에는 주사위가 없고 고르기만 남는다.
func _add_result(item: Dictionary) -> void:
	work.add_child(UiType.row([UiType.subject(tr("재련 결과")), _dim_label(forge.loot.name_of(item))], 8))
	if last_roll != null:
		die = HubDie.new(last_roll.sides, last_roll.absolutes)
		var words: VBoxContainer = UiType.column([], 0)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# 구르는 동안에도 말의 자리를 비워 두어 멈출 때 주사위가 옆으로 밀리지 않게 한다.
		words.custom_minimum_size.x = VERDICT_WIDTH
		var sides: Label = UiType.body("d%d" % die.sides)
		sides.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var rolled: VBoxContainer = UiType.column([die, sides], 0)
		rolled.alignment = BoxContainer.ALIGNMENT_CENTER
		var line: HBoxContainer = UiType.row([rolled, UiType.Glyph.new("then", UiType.DIM_COLOR), words], 10)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.size_flags_vertical = Control.SIZE_EXPAND_FILL
		work.add_child(line)
		if not locked:
			var outcome: HubDie.Outcome = _outcome(last_roll, item)
			die.settle(last_roll.face, outcome)
			_add_verdict(words, item)
	if last_roll != null and last_roll.broken and not locked:
		# 고를 수치가 없어도 자리를 비워 두어 주사위가 멈추면서 내려가지 않게 한다.
		var gone: Control = Control.new()
		gone.custom_minimum_size.y = RESULT_CARD_HEIGHT
		work.add_child(gone)
		return
	var others: Array[Dictionary] = [item]
	var before: PanelContainer = _result_card(tr("변화 없음") if not locked and _is_unchanged(item) else tr("이전 수치"), _stat_grid(_refinable_rows(item), _change_label))
	var choice: HBoxContainer = UiType.row([before], 6)
	work.add_child(choice)
	if locked:
		# 새 수치의 자리를 비워 두어 이전 수치가 멈출 때 움직이지 않게 한다.
		var room: Control = Control.new()
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_child(room)
		return
	if _is_unchanged(item):
		# 똑같은 두 벌 가운데 고르게 하지 않는다.
		_add_confirm(before.get_child(0) as VBoxContainer)
		return
	var next: Dictionary = CombatLoot.with_enhancement(item, forge.pending.enhance)
	var after: PanelContainer = _result_card(tr("새 수치"), _stat_grid(_refinable_rows(next, others), _change_label))
	choice.add_child(after)
	_add_choice(before.get_child(0) as VBoxContainer, after.get_child(0) as VBoxContainer, _step(item, forge.pending.enhance) > 0)


## 새 수치 줄 끝의 오르내림. 견주지 않은 줄에는 없고, 고정한 수치에는 고정했다고 적는다.
func _change_label(row: ItemComparison.Row) -> Array[Control]:
	var labels: Array[Control] = []
	if row.stat in held and not row.changes.is_empty():
		labels.append(_dim_label(tr("잠금")))
		return labels
	for index: int in range(row.changes.size()):
		var change: Label = UiType.value(row.changes[index])
		change.add_theme_color_override("font_color", row.tones[index])
		labels.append(change)
	return labels


## 고를 수치 한 벌. 이름과 수치표를 담고, 고르는 버튼은 맨 아래에 붙는다.
func _result_card(title: String, stats: GridContainer) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size.y = RESULT_CARD_HEIGHT
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiFrames.box("slot", 6, 4))
	var room: Control = Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(UiType.column([UiType.value(title), stats, room], 2))
	return card


## 굴리기 전에 본 세 이름 가운데 무엇이 되었는지 크게 적는다. 바뀐 수치는 아래의 두 칸이 보인다.
func _add_verdict(words: VBoxContainer, before: Dictionary) -> void:
	var fate: ForgeMarks.Fate = (ForgeMarks.Fate.BROKEN if last_roll.broken else ForgeMarks.Fate.BETTER if _step(before, last_roll.enhance) > 0
		else ForgeMarks.Fate.SAME)
	var absolute: bool = last_roll.kind == CombatChecks.Face.ABSOLUTE_SUCCESS
	var big: Label = UiType.number(tr("절대성공") if absolute else _fate_name(fate))
	big.add_theme_color_override("font_color", UiType.LIT_COLOR if absolute else FATE_TONES[fate])
	words.add_child(big)
	if last_roll.broken:
		var picture: TextureRect = UiType.icon(ItemCell.icon(forge.loot, before), CombatActionRules.ICON_SIZE)
		picture.modulate = Color("595959")
		words.add_child(UiType.row([picture, UiType.value(forge.loot.name_of(before))], 6))
	elif absolute:
		words.add_child(UiType.row([UiType.body(tr("비용 환급")), UiType.icon(CombatUnit.stat_icon("refining_stone"), 12.0), UiType.value("+%d" % ForgeRules.STONE_COST),
			UiType.icon(CombatUnit.stat_icon("gold"), 12.0), UiType.value("+%d" % ForgeRules.GOLD_COST)], 4))


## 아래 칸. 고른 장비의 이름과 효과, 드는 값과 동작 버튼이다.
func _fill_detail() -> void:
	leave_button.disabled = locked or not forge.pending.is_empty()
	leave_button.tooltip_text = tr("결과를 먼저 고르세요") if leave_button.disabled and not locked else ""
	var item: Dictionary = _shown_item()
	var shown: String = shown_cell()
	for slot: Array in forge.gear_slots():
		if shown == _cell_name(slot[0], slot[1]) and shown != selected and not locked and forge.pending.is_empty():
			_fill_peek(forge.item_at(slot[0], slot[1]))
			return
	# 굴린 결과가 나온 장비는 위의 결과 칸이 이미 보인다. 여기에는 지금 할 일만 남긴다.
	if item.is_empty() or _has_result():
		if not forge.pending.is_empty() and not locked:
			paint_panel(detail_panel, false)
			detail.add_child(UiType.row([UiType.icon(ItemCell.icon(forge.loot, item), CombatActionRules.ICON_SIZE),
				UiType.body(tr("수치가 그대로입니다.") if _is_unchanged(item) else tr("이전 수치와 새 수치 중 하나를 고르세요."))], 8))
		return
	paint_panel(detail_panel, true)
	var item_name: Label = UiType.subject(forge.loot.name_of(item))
	var stats: Array[String] = forge.loot.enhanceable_stats(item)
	var head: HBoxContainer = UiType.row([UiType.icon(ItemCell.icon(forge.loot, item), CombatActionRules.ICON_SIZE), item_name], 8)
	detail.add_child(head)
	head.add_child(_dismantle_button(item))
	if not stats.is_empty():
		_add_cost(item)


## 가리키기만 한 장비. 고르면 나오는 버튼 자리에 고르는 법을 둔다.
func _fill_peek(item: Dictionary) -> void:
	paint_panel(detail_panel, false)
	detail.add_child(UiType.row([UiType.icon(ItemCell.icon(forge.loot, item), CombatActionRules.ICON_SIZE),
		ItemComparison.summary(forge.loot, item, [], fold), make_pick_hint()], 8))


func _dismantle_button(item: Dictionary) -> Button:
	var button: Button = make_button("%s  +%d" % [tr("분해"), forge.dismantle_yield(item)], "Dismantle")
	button.icon = CombatUnit.stat_icon("refining_stone")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_constant_override("icon_max_width", 12)
	button.tooltip_text = tr("분해\n장비를 없애고 재련석 획득\n되돌릴 수 없음")
	UiFrames.paint_button(button, "button_danger", 6)
	button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.pressed.connect(request_dismantle)
	return button


## 값을 버튼 안에 적어, 가진 것으로 읽히거나 누른 뒤에 알게 되지 않는다. 하는 일과 막힌 까닭은 올렸을 때 보인다.
func _add_cost(item: Dictionary) -> void:
	var blocker: String = forge.refine_blocker(item)
	var button: Button = make_button("", "Refine")
	button.theme_type_variation = &"AccentButton"
	button.custom_minimum_size = REFINE_SIZE
	button.disabled = not blocker.is_empty() or roller < 0
	button.accessibility_name = tr("재련")
	button.tooltip_text = tr("재련\n강화를 새로 굴림")
	if forge.loot.refining_stones < ForgeRules.STONE_COST:
		button.tooltip_text = tr("재련석 부족\n장비를 분해하면 획득")
	elif not blocker.is_empty():
		button.tooltip_text = blocker
	button.pressed.connect(refine)
	var name_label: Label = UiType.value(tr("재련"))
	var tone: Color = UI_THEME.get_color("font_disabled_color", "Button") if button.disabled else UiType.VALUE_COLOR
	name_label.add_theme_color_override("font_color", tone)
	var content: HBoxContainer = UiType.row([name_label,
		_price("refining_stone", ForgeRules.STONE_COST, forge.loot.refining_stones, tone), _price("gold", ForgeRules.GOLD_COST, forge.loot.gold, tone)], 10)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(content)
	# 고른 주사위로 얼마나 강해지는지는 떠 있는 설명 대신 버튼 왼쪽에 둔다. 설명 창은 분해 버튼이나 경고를 가린다.
	var limits: Label = UiType.wrapped(_dim_label(""))
	limits.name = "Limits"
	limits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limits.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if roller >= 0:
		limits.text = "\n".join(_odds_text(forge.party[roller], _odds(roller, item)).split("\n").slice(1))
	var line: HBoxContainer = UiType.row([limits, make_step_mark(3), button], 6)
	detail.add_child(line)


## 드는 값. 모자라면 빨강이고 가진 수를 함께 보인다.
func _price(icon: String, cost: int, owned: int, tone: Color) -> HBoxContainer:
	var short: bool = owned < cost
	var number: Label = UiType.value("%d/%d" % [owned, cost] if short else str(cost))
	number.add_theme_color_override("font_color", UiType.BAD_COLOR if short else tone)
	return UiType.row([UiType.icon(CombatUnit.stat_icon(icon), 12.0), number], 2)


## 고르는 버튼 둘. 더 나은 쪽을 금색으로 두드러지게 한다.
func _add_choice(before: VBoxContainer, after: VBoxContainer, better: bool) -> void:
	var keep: Button = make_button(tr("이전 수치로"), "Keep")
	# 절대성공은 비용을 이미 돌려받았고, 이어한 화면은 무엇이 나왔는지 모른다.
	keep.tooltip_text = tr("비용 환급 없음") if last_roll != null and last_roll.kind == CombatChecks.Face.NORMAL else ""
	keep.pressed.connect(resolve.bind(false))
	before.add_child(keep)
	var take: Button = make_button(tr("새 수치로"), "Take")
	take.pressed.connect(resolve.bind(true))
	after.add_child(take)
	(take if better else keep).theme_type_variation = &"AccentButton"
	for button: Button in [keep, take]:
		button.custom_minimum_size.y = CHOICE_HEIGHT
		button.add_theme_stylebox_override("focus", _focus_ring())


## 굴린 결과가 지금 강화와 똑같은지. 고를 것이 없다.
func _is_unchanged(item: Dictionary) -> bool:
	return forge.loot.enhanceable_stats(item).all(func(stat: String) -> bool:
		return CombatLoot.enhancement(item, stat) == int(forge.pending.enhance.get(stat, 0)))


func _add_confirm(card: VBoxContainer) -> void:
	var confirm: Button = make_button(tr("확인"), "Keep")
	confirm.pressed.connect(resolve.bind(false))
	confirm.theme_type_variation = &"AccentButton"
	confirm.custom_minimum_size.y = CHOICE_HEIGHT
	confirm.add_theme_stylebox_override("focus", _focus_ring())
	card.add_child(confirm)


func _owner_unit() -> CombatUnit:
	return forge.party[index] if place in ["weapon", "armor"] and index >= 0 else null


func _build_dialog() -> void:
	dismantle_dialog = ConfirmationDialog.new()
	dismantle_dialog.name = "DismantleDialog"
	dismantle_dialog.theme = UI_THEME
	dismantle_dialog.title = tr("장비 분해")
	dismantle_dialog.ok_button_text = tr("분해")
	dismantle_dialog.cancel_button_text = tr("돌아가기")
	dismantle_dialog.dialog_hide_on_ok = false
	dismantle_dialog.confirmed.connect(confirm_dismantle)
	dismantle_dialog.canceled.connect(_hide_dialog)
	dismantle_dialog.get_label().hide()
	dismantle_text = UiType.body("")
	dismantle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dismantle_text.custom_minimum_size.x = CONFIRMATION_TEXT_WIDTH
	dismantle_dialog.add_child(dismantle_text)
	UiFrames.paint_button(dismantle_dialog.get_ok_button(), "button_danger", 6)
	UiText.prepare_dialog(dismantle_dialog)
	add_child(dismantle_dialog)
	UiText.shade_behind(dismantle_dialog)


func _dim(text: String) -> Label:
	return UiType.wrapped(_dim_label(text))


## 줄을 바꾸지 않는 흐린 글.
func _dim_label(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", UiType.DIM_COLOR)
	return label
