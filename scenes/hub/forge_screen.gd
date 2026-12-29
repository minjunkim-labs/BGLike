class_name ForgeScreen
extends HubScreen
## 재련소 화면(#1168). 왼쪽에서 장비를, 오른쪽에서 굴릴 주사위를 고르고 아래 칸에서 재련하거나 분해한다.
## 굴리기 전에 파손 확률과 얻을 강화를 막대로 보이고, 자세한 규칙은 올렸을 때만 보인다.

const BAG_COLUMNS: int = 6
const ROLLER_HEIGHT: float = 96.0
const PORTRAIT_SIDE: float = 24.0
const FOCUS_GAP: float = 2.0
const STAT_NAME_WIDTH: float = 80.0
const VERDICT_WIDTH: float = 200.0
const CONFIRMATION_TEXT_WIDTH: float = 336.0
const STAT_ICONS: Dictionary[String, String] = {
	"attack_bonus": "attack", "damage_bonus": "damage", "defense_bonus": "ac", "max_hit_points": "hp"}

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
	stones.tooltip_text = tr("재련석\n장비를 분해해서 얻고 재련소에서만 씁니다. 런이 끝나면 사라집니다.")
	_build_dialog()
	super()
	gold.add_sibling(stones)
	gold.get_parent().move_child(stones, gold.get_index())
	tooltip.attach(stones)
	tooltip.hidden_when = func() -> bool: return dismantle_dialog.visible
	tooltip.format = func(target: Control) -> String:
		return ItemCell.format_tooltip(target) if target.has_meta(ItemCell.ITEM_META) else HoverTooltip.headed(target.tooltip_text)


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
	var gear: VBoxContainer = UiType.column([UiType.subject(tr("착용 장비"))], 4)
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
	gear.add_child(UiType.subject(tr("가방 장비")))
	var bag: GridContainer = GridContainer.new()
	bag.columns = BAG_COLUMNS
	bag.add_theme_constant_override("h_separation", 4)
	bag.add_theme_constant_override("v_separation", 4)
	bag.custom_minimum_size.x = BAG_COLUMNS * (ItemCell.SIDE + 4.0) - 4.0
	for slot: Array in forge.gear_slots():
		if slot[0] == "bag":
			bag.add_child(_gear_cell("bag", slot[1], null))
	if bag.get_child_count() == 0:
		gear.add_child(_dim(tr("가방에 장비가 없습니다.")))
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
		unit.get_art_id() if unit != null else "", unit)
	cell.set_pressed_no_signal(cell.name == selected)
	# 결과를 고르기 전에는 다른 장비로 옮기지 못한다.
	cell.disabled = not forge.pending.is_empty() and not cell.button_pressed
	cell.pressed.connect(select.bind(slot_place, slot_index))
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
	await die.roll_to(roll.face)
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


## 오른쪽 판. 굴리기 전에는 수치와 주사위, 굴린 뒤에는 새 수치와 결과다.
func _fill_work() -> void:
	_empty(work)
	die = null
	var item: Dictionary = _shown_item()
	if item.is_empty():
		work.add_child(_dim(tr("재련하거나 분해할 장비가 없습니다.") if forge.gear_slots().is_empty() else tr("장비를 고릅니다.")))
		return
	var stats: Array[String] = forge.loot.enhanceable_stats(item)
	if last_roll == null or locked or not last_roll.broken:
		var names: Array[Label] = []
		for stat: String in stats:
			names.append(_add_stat(item, stat, stats.size() > 1))
		# 두 줄의 값이 같은 자리에서 시작한다. 영어 이름은 능력치에 따라 길이가 다르다.
		var widest: float = STAT_NAME_WIDTH
		for stat_name: Label in names:
			widest = maxf(widest, stat_name.get_minimum_size().x)
		for stat_name: Label in names:
			stat_name.custom_minimum_size.x = widest
	if _has_result():
		_add_result()
	elif stats.is_empty():
		work.add_child(_dim(tr("올릴 수 있는 수치가 없어 분해만 할 수 있습니다.")))
	else:
		_add_rollers(stats)


## 수치 한 줄을 더하고 그 이름을 돌려준다. 이름, 실제 수치, 강화 칸. 굴린 뒤에는 새 값을 화살표 뒤에 보인다.
func _add_stat(item: Dictionary, stat: String, can_hold: bool) -> Label:
	var line: HBoxContainer = UiType.row([UiType.icon(CombatUnit.stat_icon(STAT_ICONS[stat]), 12.0)], 6)
	line.name = "Stat_" + stat
	line.custom_minimum_size.y = 20.0
	work.add_child(line)
	var stat_name: Label = UiType.body(CombatLoot.stat_label(stat, _owner_unit()))
	stat_name.add_theme_color_override("font_color", UiType.DIM_COLOR)
	line.add_child(stat_name)
	var now: int = CombatLoot.enhancement(item, stat)
	_add_value(line, item, stat, now, UiType.VALUE_COLOR)
	if _has_result():
		if locked:
			return stat_name
		var next: int = forge.pending.enhance[stat]
		var tone: Color = UiType.GOOD_COLOR if next > now else UiType.BAD_COLOR if next < now else UiType.TEXT_COLOR
		line.add_child(UiType.Glyph.new("then", UiType.DIM_COLOR))
		_add_value(line, item, stat, next, tone)
		if next != now:
			line.add_child(UiType.Glyph.new("up" if next > now else "down", tone))
	elif can_hold:
		line.add_child(_hold_button(stat))
	return stat_name


func _add_value(line: HBoxContainer, item: Dictionary, stat: String, points: int, tone: Color) -> void:
	var value: Label = UiType.value("%+d" % (int(item.stats[stat]) + CombatLoot.enhance_value(stat, points)))
	value.add_theme_color_override("font_color", tone)
	value.custom_minimum_size.x = 26.0
	line.add_child(value)
	line.add_child(ForgeMarks.Pips.new(points))


func _hold_button(stat: String) -> Button:
	var button: Button = make_button(tr("고정"), "Hold_" + stat)
	button.toggle_mode = true
	button.set_pressed_no_signal(stat in held)
	button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.tooltip_text = tr("고정\n이번 재련에서 이 수치를 지킵니다. 이 수치가 받을 점수는 사라지고, 파손은 막지 못합니다.")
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


func _add_rollers(stats: Array[String]) -> void:
	work.add_child(UiType.subject(tr("굴릴 힘 주사위")))
	var allies: Array[int] = forge.rollers()
	if roller not in allies:
		roller = allies.reduce(func(best: int, ally: int) -> int: return ally if _sides(ally) > _sides(best) else best) if not allies.is_empty() else -1
	var line: HBoxContainer = UiType.row([], 6)
	work.add_child(line)
	var group: ButtonGroup = ButtonGroup.new()
	for ally: int in allies:
		line.add_child(_roller_card(ally, ForgeRules.odds(_sides(ally), stats.size(), stats.size() - held.size(),
			forge.party[ally].get_absolute_faces(CombatUnit.Ability.STRENGTH)), stats.size(), group))


func _sides(ally: int) -> int:
	return forge.party[ally].get_ability_sides(CombatUnit.Ability.STRENGTH)


func _roller_card(ally: int, odds: ForgeRules.Odds, stat_count: int, group: ButtonGroup) -> Button:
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
		UiType.icon(DiceArt.badge(odds.faces.size()), DiceArt.BADGE_SIDE)])
	var chance: Label = UiType.value(tr("파손 %d%%") % roundi(odds.break_chance * 100.0))
	chance.add_theme_color_override("font_color", UiType.BAD_COLOR)
	chance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gain: Label = UiType.value(tr("평균 +%.1f") % snappedf(odds.average, 0.1))
	gain.add_theme_color_override("font_color", UiType.GOOD_COLOR)
	var lines: VBoxContainer = UiType.column([head, ForgeMarks.FaceBars.new(odds), UiType.row([chance, gain])], 3)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	card.add_child(lines)
	card.tooltip_text = _odds_text(unit, odds, stat_count)
	card.pressed.connect(func() -> void: roller = ally)
	return card


## 올렸을 때 보이는 규칙. 면마다의 점수는 막대가 이미 보인다.
func _odds_text(unit: CombatUnit, odds: ForgeRules.Odds, stat_count: int) -> String:
	var sides: int = odds.faces.size()
	var absolute: int = odds.faces.count(ForgeRules.Odds.ABSOLUTE)
	var lowest: int = CombatChecks.step(sides)
	var highest: int = CombatChecks.face_value(sides, sides - absolute)
	var lines: PackedStringArray = [tr("%s의 힘 d%d") % [unit.get_short_name(), sides],
		tr("절대실패는 파손입니다. 장비가 사라집니다.")]
	if ForgeRules.total_of(highest) == 0:
		lines.append(tr("눈 %d~%d에서는 강화가 오르지 않습니다.") % [lowest, highest])
	else:
		lines.append((tr("눈 %d~%d에서는 높을수록 강화가 큽니다. %d~%d점을 두 수치에 무작위로 나눕니다.") if stat_count > 1
			else tr("눈 %d~%d에서는 높을수록 강화가 큽니다. %d~%d점을 받고 +3에서 멈춥니다.")) % [
				lowest, highest, ForgeRules.total_of(lowest), ForgeRules.total_of(highest)])
	if absolute > 0:
		lines.append((tr("절대성공 면은 %d개입니다. 이 수치가 +4가 되고 비용을 돌려받습니다.") if stat_count == 1
			else tr("절대성공 면은 %d개입니다. 모두 +3, 하나는 +4가 되고 비용을 돌려받습니다.") if held.is_empty()
			else tr("절대성공 면은 %d개입니다. 고정하지 않은 수치가 +3이나 +4가 되고 비용을 돌려받습니다.")) % absolute)
	return "\n".join(lines)


## 굴린 주사위와 그 뜻. 이어한 화면에는 주사위가 없고 고르기만 남는다.
func _add_result() -> void:
	work.add_child(UiType.subject(tr("재련 결과")))
	if last_roll == null:
		return
	die = HubDie.new(last_roll.sides, last_roll.absolutes)
	var words: VBoxContainer = UiType.column([], 2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 구르는 동안에도 말의 자리를 비워 두어 멈출 때 주사위가 옆으로 밀리지 않게 한다.
	words.custom_minimum_size.x = VERDICT_WIDTH
	var sides: Label = UiType.body("d%d" % die.sides)
	sides.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rolled: VBoxContainer = UiType.column([die, sides], 0)
	rolled.alignment = BoxContainer.ALIGNMENT_CENTER
	var line: HBoxContainer = UiType.row([rolled, words], 16)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	work.add_child(line)
	if not locked:
		die.settle(last_roll.face)
		_add_verdict(words)


## 핵심 한 마디를 크게, 그 뜻을 한 줄로 적는다.
func _add_verdict(words: VBoxContainer) -> void:
	var total: int = ForgeRules.total_of(last_roll.value)
	var head: String = tr("강화 %d점") % total
	var meaning: String = ""
	var tone: Color = UiType.LIT_COLOR if total > 0 else UiType.TEXT_COLOR
	match last_roll.kind:
		CombatChecks.Face.NORMAL:
			var lost: int = total
			for stat: String in last_roll.enhance:
				lost -= 0 if stat in held else int(last_roll.enhance[stat])
			if lost > 0:
				# 고정한 수치의 몫과 +3을 넘은 몫을 함께 센다.
				meaning = tr("나머지 %d점은 사라졌습니다.") % lost
		CombatChecks.Face.ABSOLUTE_FAILURE:
			head = tr("파손")
			meaning = tr("장비가 부서져 사라졌습니다.")
			tone = UiType.BAD_COLOR
		CombatChecks.Face.ABSOLUTE_SUCCESS:
			head = tr("절대성공")
			meaning = tr("비용을 돌려받았습니다.")
			tone = ForgeMarks.BONUS_COLOR
	var big: Label = UiType.number(head)
	big.add_theme_color_override("font_color", tone)
	words.add_child(big)
	if not meaning.is_empty():
		words.add_child(UiType.wrapped(UiType.body(meaning)))


## 아래 칸. 고른 장비의 이름과 효과, 드는 값과 동작 버튼이다.
func _fill_detail() -> void:
	leave_button.disabled = locked or not forge.pending.is_empty()
	leave_button.tooltip_text = tr("재련 결과를 고르지 않음") if leave_button.disabled else ""
	var item: Dictionary = _shown_item()
	var gone: bool = last_roll != null and last_roll.broken and not locked
	paint_panel(detail_panel, not item.is_empty() and not gone)
	if item.is_empty():
		return
	var item_name: Label = UiType.subject(forge.loot.name_of(item))
	var stats: Array[String] = forge.loot.enhanceable_stats(item)
	var head: HBoxContainer = UiType.row([UiType.icon(ItemCell.icon(forge.loot, item), CombatActionRules.ICON_SIZE), item_name], 8)
	detail.add_child(head)
	if gone:
		(head.get_child(0) as Control).modulate = Color("595959")
		return
	if not stats.is_empty():
		var points: int = 0
		for stat: String in stats:
			points += CombatLoot.enhancement(item, stat)
		# 주사위의 평균과 견줄 지금의 강화 합계.
		var total: Label = UiType.value(tr("강화 +%d") % points)
		total.add_theme_color_override("font_color", UiType.LIT_COLOR if points > 0 else UiType.DIM_COLOR)
		head.add_child(total)
	if _has_result():
		if not locked and not forge.pending.is_empty():
			_add_choice()
		return
	head.add_child(_dismantle_button(item))
	if not stats.is_empty():
		_add_cost(item)


func _dismantle_button(item: Dictionary) -> Button:
	var button: Button = make_button("%s  +%d" % [tr("분해"), forge.dismantle_yield(item)], "Dismantle")
	button.icon = CombatUnit.stat_icon("refining_stone")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_constant_override("icon_max_width", 12)
	button.tooltip_text = tr("분해\n장비를 없애고 재련석을 얻습니다. 되돌릴 수 없습니다.")
	UiFrames.paint_button(button, "button_danger", 6)
	button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	button.pressed.connect(request_dismantle)
	return button


func _add_cost(item: Dictionary) -> void:
	var blocker: String = forge.refine_blocker(item)
	var button: Button = make_button(tr("재련"), "Refine")
	button.custom_minimum_size = Vector2(132.0, 26.0)
	button.disabled = not blocker.is_empty() or roller < 0
	button.tooltip_text = blocker if not blocker.is_empty() else tr("재련\n강화 점수를 새로 굴립니다. 결과를 보고 새 수치를 받거나 이전 수치를 지킵니다.")
	button.pressed.connect(refine)
	var hint: Label = _dim(tr("장비를 분해하면 재련석을 얻습니다.") if forge.loot.refining_stones < ForgeRules.STONE_COST else "")
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 값은 가진 것으로 읽히지 않게 누를 버튼 바로 옆에 둔다.
	detail.add_child(UiType.row([hint, _price("refining_stone", ForgeRules.STONE_COST, forge.loot.refining_stones),
		_price("gold", ForgeRules.GOLD_COST, forge.loot.gold), button], 10))


## 드는 값. 모자라면 빨강이고 가진 수를 함께 보인다.
func _price(icon: String, cost: int, owned: int) -> HBoxContainer:
	var short: bool = owned < cost
	var number: Label = UiType.value("%d/%d" % [owned, cost] if short else str(cost))
	number.add_theme_color_override("font_color", UiType.BAD_COLOR if short else UiType.VALUE_COLOR)
	return UiType.row([UiType.icon(CombatUnit.stat_icon(icon), 12.0), number], 2)


func _add_choice() -> void:
	var keep: Button = make_button(tr("이전 수치 유지"), "Keep")
	# 절대성공은 비용을 이미 돌려받았고, 이어한 화면은 무엇이 나왔는지 모른다.
	keep.tooltip_text = (tr("이전 수치 유지\n장비는 그대로입니다. 비용은 돌려받지 않습니다.")
		if last_roll != null and last_roll.kind == CombatChecks.Face.NORMAL else tr("이전 수치 유지\n장비는 그대로입니다."))
	keep.pressed.connect(resolve.bind(false))
	var take: Button = make_button(tr("새 수치 받기"), "Take")
	take.pressed.connect(resolve.bind(true))
	for button: Button in [keep, take]:
		button.custom_minimum_size = Vector2(132.0, 26.0)
	var choice: HBoxContainer = UiType.row([keep, take], 8)
	choice.alignment = BoxContainer.ALIGNMENT_END
	detail.add_child(choice)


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
	var label: Label = UiType.wrapped(UiType.body(text))
	label.add_theme_color_override("font_color", UiType.DIM_COLOR)
	return label
