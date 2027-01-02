class_name ShopScreen
extends HubScreen
## 상점 화면(#1166). 왼쪽은 진열대와 흥정·감정, 오른쪽은 공용 가방과 아군이 장착한 장비다. 칸이나 주사위를 고르면 아래 칸에 결과와 동작 버튼 하나가 나온다.

const CARD_WIDTH: float = 79.0
## 유니크는 이름이 길고 수치가 셋까지 있어 칸이 넓다.
const UNIQUE_CARD_WIDTH: float = 121.0
const GOODS_ICON: float = 48.0
const BAG_COLUMNS: int = 6
## 진열대 나무판. 색은 DESIGN.md의 황동 면이다.
const PLANK_COLOR: Color = Color("533d29")
const PLANK_LIGHT_COLOR: Color = Color("6e5638")
const PLANK_DARK_COLOR: Color = Color("37281d")
const DIM_COLOR: Color = Color("9aa3b2")
## 산 물건이 있던 칸의 그림과 글.
const SOLD_TINT: Color = Color("8a939b")
const SOLD_TEXT_COLOR: Color = Color("6e7787")
const CARD_HEIGHT: float = 134.0
const CONFIRMATION_TEXT_WIDTH: float = 336.0
## 쓰러진 아군의 초상에 곱하는 색. 재련소와 같다.
const FALLEN_TINT: Color = Color("595959")
const DEALS: Array[String] = [ShopRules.HAGGLE, ShopRules.APPRAISE]

var shop: ShopRules:
	get: return rules as ShopRules
## 주사위가 구르는 동안에는 바뀐 값을 아직 보이지 않는다.
var _rolling: bool = false
var _die: HubDie
var sell_dialog: ConfirmationDialog
var _sell_text: Label
## 확인 창이 묻고 있는 장비의 아군과 종류.
var _asked: Array = []


## 물건을 올려 두는 나무판. 가운데 물건의 그림자까지 찍는다.
class Plank extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 6)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, 1), PLANK_LIGHT_COLOR)
		draw_rect(Rect2(0, 1, size.x, 3), PLANK_COLOR)
		draw_rect(Rect2(0, 4, size.x, 2), PLANK_DARK_COLOR)
		draw_rect(Rect2(roundf(size.x * 0.5) - 14, 0, 28, 1), PLANK_DARK_COLOR)


## 깎이거나 오르기 전의 값에 긋는 줄.
class OldPrice extends Label:
	func _draw() -> void:
		draw_rect(Rect2(-1, roundf(size.y * 0.5), size.x + 2, 1), get_theme_color("font_color"))


func _ready() -> void:
	_build_dialog()
	super()
	tooltip.hidden_when = func() -> bool: return sell_dialog.visible


func _title() -> String:
	return tr("상점")


func _first_focus() -> Control:
	# 산 칸은 고를 수 없다. 다 샀으면 첫 가방 칸이나 장착한 장비고, 그것도 없으면 `정비로 이동`이다.
	for index: int in range(shop.stock.size()):
		if not shop.sold[index] and not shop.stock[index].is_empty():
			return find_child("Stock%d" % index, true, false) as Control
	for cell_name: String in ["Bag0", "Worn_*"]:
		var cell: Control = body.find_child(cell_name, true, false) as Control
		if cell != null:
			return cell
	return null


func _fill_body() -> void:
	var goods: Array[Control] = []
	for index: int in range(shop.stock.size()):
		goods.append(_goods_card(index))
	var counter: PanelContainer = make_panel(false, 4)
	counter.add_child(UiType.row(goods, 2))
	var deals: PanelContainer = make_panel()
	deals.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deals.add_child(_deal_result() if shop.has_dealt() else _deal_choices())
	body.add_child(UiType.column([counter, deals]))
	var bag: PanelContainer = make_panel()
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.add_child(_bag_column())
	body.add_child(bag)


## 진열한 물건 하나. 그림, 이름, 수치, 값을 위에서 아래로 보인다. 내놓을 유니크가 없으면 빈 진열대만 보인다.
func _goods_card(index: int) -> Button:
	var item: Dictionary = shop.stock[index]
	var node_name: String = "Stock%d" % index
	var card: Button = item_cell(node_name, item, "slot")
	card.icon = null
	ItemCell.compare_with(card, rules.loot, item, rules.party)
	card.custom_minimum_size = Vector2(UNIQUE_CARD_WIDTH if ShopRules.STOCK_KINDS[index] == ShopRules.UNIQUE else CARD_WIDTH, CARD_HEIGHT)
	var item_name: Label = UiType.wrapped(_dim(tr("유니크 없음")) if item.is_empty() else UiType.subject(rules.loot.name_of(item)))
	var picture: Control = UiType.icon(ItemCell.icon(rules.loot, item), GOODS_ICON)
	picture.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	var display: HBoxContainer = UiType.row([picture], 0)
	display.custom_minimum_size.y = GOODS_ICON
	var column: VBoxContainer = UiType.column([display, Plank.new(), item_name], 0)
	item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_name.add_theme_constant_override("line_spacing", -2)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 1)
	column.offset_bottom = -3.0
	card.add_child(column)
	if item.is_empty():
		card.disabled = true
		return card
	# 넓은 칸에서는 짧은 수치 둘이 한 줄에 선다.
	var stats: HFlowContainer = HFlowContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.alignment = FlowContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("h_separation", 6)
	stats.add_theme_constant_override("v_separation", 0)
	var keys: Array[String] = CombatLoot.shown_stats(item)
	var lines: Array[PackedStringArray] = rules.loot.stat_lines(item)
	for line: int in range(lines.size()):
		var amount: Label = UiType.value(lines[line][1])
		var tone: Color = ItemComparison.stat_color(rules.loot, rules.party, item, keys[line])
		amount.add_theme_color_override("font_color", tone)
		# 칸이 좁아 이름 대신 그림을 세운다. 이름은 칸의 설명과 아래 칸에 같은 그림과 함께 있다.
		var stat: HBoxContainer = UiType.row([UiType.icon(load(CombatLoot.stat_icon_path(keys[line])) as Texture2D, 12), amount], 2)
		# 이미 산 물건은 견줄 것이 없다.
		if tone != UiType.VALUE_COLOR and not shop.sold[index]:
			stat.add_child(UiType.Glyph.new("up" if tone == ItemComparison.BETTER_COLOR else "down", tone))
			# 아래 칸의 비교와 같은 수를 붙인다. 화살표만 있으면 옆의 수가 오른 만큼으로 읽힌다.
			var step: int = ItemComparison.shared_step(rules.loot, rules.party, item, keys[line])
			if step != 0:
				var amount_changed: Label = UiType.note(str(absi(step)))
				amount_changed.add_theme_color_override("font_color", tone)
				stat.add_child(amount_changed)
		stats.add_child(stat)
	column.add_child(stats)
	if rules.loot.kind_of(item) != "potion":
		display.add_child(_wearers(item))
		var edge: Control = Control.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.custom_minimum_size.x = 2.0
		display.add_child(edge)
	var room: Control = Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(room)
	if shop.sold[index]:
		card.disabled = true
		card.tooltip_text = ""
		(column.get_child(0) as Control).modulate = SOLD_TINT
		for stat_icon: Node in stats.find_children("*", "TextureRect", true, false):
			(stat_icon as TextureRect).modulate = SOLD_TINT
		UiType.as_subject(item_name, SOLD_TEXT_COLOR)
		for label: Node in column.find_children("*", "Label", true, false):
			(label as Label).add_theme_color_override("font_color", SOLD_TEXT_COLOR)
		column.add_child(_centered(_dim(tr("구매함"))))
	else:
		column.add_child(_centered(_price(_shown_buy_price(index), shop.base_price(item), "Price%d" % index,
			_shown_buy_price(index) <= rules.loot.gold)))
	return card


## 물건 그림 옆에 이 물건을 쓰는 아군의 얼굴을 세운다. 얼굴 아래 화살표로 저마다 오르는 수치(▲)와 내리는 수치(▼)가 있는지 알린다.
## 주사위가 모자라 아직 끼지 못하면 화살표 대신 얼굴 앞에 붉은 `!`를 둔다. 필요한 주사위와 지금 주사위는 아래 칸에 있다.
## 바꾸면 잃는 수치는 이 물건에 줄이 없어 얼굴 아래의 ▼로만 보인다.
func _wearers(item: Dictionary) -> VBoxContainer:
	var stack: VBoxContainer = UiType.column([], 0)
	stack.name = "Wearers"
	stack.custom_minimum_size.x = ItemComparison.FACE_SIDE
	var units: Array[CombatUnit] = ItemComparison.wearers(rules.loot, item, rules.party)
	for unit: CombatUnit in units:
		var arrows: HBoxContainer = UiType.row([], 0)
		arrows.alignment = BoxContainer.ALIGNMENT_CENTER
		if not rules.loot.can_equip(unit, item):
			stack.add_child(UiType.row([UiType.Glyph.new("alert", UiType.BAD_COLOR), ItemComparison.face(unit)], 2))
			continue
		var change: Vector2i = ItemComparison.changes(rules.loot, unit, item)
		if change.x > 0:
			arrows.add_child(UiType.Glyph.new("up", ItemComparison.BETTER_COLOR))
		if change.y > 0:
			arrows.add_child(UiType.Glyph.new("down", ItemComparison.WORSE_COLOR))
		stack.add_child(UiType.column([ItemComparison.face(unit), arrows], 0))
	return stack


## 흥정과 감정 줄. 아군마다 굴릴 지능 주사위를 고른다.
func _deal_choices() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 1 + rules.party.size()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for kind: String in DEALS:
		var label: HBoxContainer = UiType.row([UiType.value(_deal_name(kind)), _dim(tr("구매가") if kind == ShopRules.HAGGLE else tr("판매가")),
			UiType.Glyph.new("down" if kind == ShopRules.HAGGLE else "up", UiType.DIM_COLOR)], 6)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		for ally: int in range(rules.party.size()):
			var unit: CombatUnit = rules.party[ally]
			var button: Button = make_button("%s d%d" % [unit.get_short_name(), shop.die_sides(ally)], _deal_cell(kind, ally))
			button.toggle_mode = true
			button.button_group = cells
			button.set_pressed_no_signal(selected == String(button.name))
			for state: String in ["pressed", "hover_pressed"]:
				button.add_theme_stylebox_override(state, UiFrames.box("slot_selected", 6, 2))
			button.icon = CombatUnit.ability_icon(CombatUnit.Ability.INTELLIGENCE)
			button.add_theme_constant_override("icon_max_width", int(GoldAmount.ICON_SIDE))
			button.disabled = not rules.can_roll(ally)
			if button.disabled:
				button.tooltip_text = tr("전투 불능")
			button.pressed.connect(choose.bind(String(button.name)))
			grid.add_child(button)
	return grid


## 굴린 뒤에는 고를 것이 없으므로 나온 눈과 바뀐 값만 보인다.
func _deal_result() -> Control:
	_die = HubDie.new(shop.die_sides(shop.deal_ally), shop.die_absolutes(shop.deal_ally))
	var line: HBoxContainer = UiType.row([_die], 8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var words: VBoxContainer = UiType.column([UiType.row([UiType.value(_deal_name(shop.deal)),
		_dim("%s d%d" % [rules.party[shop.deal_ally].get_short_name(), _die.sides])], 6)], 2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	if _rolling:
		return line
	_die.settle(shop.deal_face)
	var gain: int = shop.sell_percent() - shop.buy_percent()
	var result: Label = UiType.subject(_percent_text(shop.deal, shop.buy_percent() + shop.sell_percent()))
	result.name = "DealResult"
	UiType.as_subject(result, UiType.GOOD_COLOR if gain > 0 else UiType.BAD_COLOR if gain < 0 else UiType.VALUE_COLOR)
	words.add_child(result)
	return line


func _bag_column() -> Control:
	var loot: CombatLoot = rules.loot
	var legend: Label = _dim(tr("판매가"))
	legend.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	var column: VBoxContainer = UiType.column([
		UiType.row([UiType.subject(tr("가방 %d/%d") % [loot.bag.size(), loot.bag_limit()]), legend,
			UiType.icon(CombatUnit.stat_icon("gold"), GoldAmount.ICON_SIDE)])], 2)
	var grid: GridContainer = GridContainer.new()
	grid.columns = BAG_COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	column.add_child(grid)
	for index: int in range(loot.bag_limit()):
		var cell: Control
		var price: Label
		if index < loot.bag.size():
			cell = item_cell("Bag%d" % index, loot.bag[index])
			ItemCell.compare_with(cell as Button, loot, loot.bag[index], rules.party)
			price = _sell_tag(loot.bag[index])
			price.name = "SellPrice%d" % index
		else:
			cell = _empty_cell()
			price = _sell_tag({})
		grid.add_child(UiType.column([cell, price], 0))
	column.add_child(_dim(tr("장착 중")))
	column.add_child(_worn_row())
	return column


## 아군마다 초상과 장착한 무기·방어구. 가방 아래에 따로 두어 가방의 물건과 헷갈려 팔지 않게 한다.
func _worn_row() -> Control:
	var row: HBoxContainer = UiType.row([], 4)
	for ally: int in range(rules.party.size()):
		var unit: CombatUnit = rules.party[ally]
		var portrait: TextureRect = ItemComparison.face(unit)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		portrait.custom_minimum_size.y = ItemCell.SIDE
		if unit.hit_points <= 0:
			portrait.modulate = FALLEN_TINT
		row.add_child(portrait)
		for kind: String in ShopRules.WORN_KINDS:
			var item: Dictionary = shop.worn(ally, kind)
			var cell: Control = _empty_cell() if item.is_empty() else item_cell(_worn_cell(ally, kind), item)
			if cell is Button:
				(cell as Button).icon = ItemCell.icon(rules.loot, item, unit.get_art_id())
			row.add_child(UiType.column([cell, _sell_tag(item)], 0))
	return row


func _empty_cell() -> Panel:
	var cell: Panel = Panel.new()
	cell.custom_minimum_size = Vector2.ONE * ItemCell.SIDE
	cell.add_theme_stylebox_override("panel", UiFrames.box("slot_inset"))
	return cell


## 칸 아래의 판매가. 빈 칸이면 자리만 차지한다.
func _sell_tag(item: Dictionary) -> Label:
	var price: Label = UiType.value("")
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not item.is_empty():
		price.text = str(_shown_sell_price(item))
		_tint_price(price, _shown_sell_price(item) - shop.base_sell_price(item))
	return price


func _fill_detail() -> void:
	var shown: String = shown_cell()
	var picked: bool = shown == selected
	paint_panel(detail_panel, picked and not selected.is_empty())
	for index: int in range(shop.stock.size()):
		if shown == "Stock%d" % index and not shop.stock[index].is_empty() and not shop.sold[index]:
			_fill_item(shop.stock[index], _buy_button(index) if picked else make_pick_hint(), _buy_blocker(index) if picked else "")
			return
	for index: int in range(rules.loot.bag.size()):
		if shown == "Bag%d" % index:
			_fill_item(rules.loot.bag[index], _sell_button(index) if picked else make_pick_hint(), "")
			return
	for ally: int in range(rules.party.size()):
		for kind: String in ShopRules.WORN_KINDS:
			if shown == _worn_cell(ally, kind):
				_fill_worn(ally, kind, picked)
				return
	if not shop.has_dealt():
		for kind: String in DEALS:
			for ally: int in range(rules.party.size()):
				if selected == _deal_cell(kind, ally):
					_fill_deal(kind, ally)
					return
	paint_panel(detail_panel, false)


## 고른 아이템의 이름과 수치표, 효과. 수치표는 그 장비를 쓰는 캐릭터의 지금 장비와 견준다. 오른쪽에 동작 버튼과 쓸 수 없는 이유를 둔다.
func _fill_item(item: Dictionary, action: Control, blocker: String) -> void:
	_place_detail(UiType.icon(ItemCell.icon(rules.loot, item), CombatActionRules.ICON_SIZE),
		ItemComparison.summary(rules.loot, item, rules.party, fold), action, blocker)


## 장착한 장비. 얼굴로 누가 장착했는지, 수치마다 팔면 그 아군이 잃는 만큼을 `▼`로 보인다. 견줄 다른 장비가 없어 가방의 물건과 표가 다르다.
func _fill_worn(ally: int, kind: String, picked: bool) -> void:
	var unit: CombatUnit = rules.party[ally]
	var item: Dictionary = shop.worn(ally, kind)
	var grid: GridContainer = GridContainer.new()
	grid.name = "Losses"
	grid.columns = 4
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	# 빈 자리를 지금 장비와 견주면 수치마다 잃는 만큼이 나온다.
	var losses: Dictionary[String, ItemComparison.Row] = {}
	for row: ItemComparison.Row in ItemComparison.rows_against({}, [item]):
		losses[row.stat] = row
	for row: ItemComparison.Row in ItemComparison.rows_against(item):
		var lost: Label = UiType.value("")
		if losses.has(row.stat):
			lost.text = losses[row.stat].changes[0]
			lost.add_theme_color_override("font_color", losses[row.stat].tones[0])
		for part: Control in [UiType.icon(load(CombatLoot.stat_icon_path(row.stat)) as Texture2D, 12),
				_dim(CombatLoot.stat_label(row.stat)), UiType.value(row.value), lost]:
			grid.add_child(part)
	var facts: VBoxContainer = UiType.column([UiType.row([ItemComparison.name_label(rules.loot, item), ItemComparison.face(unit),
		_dim(tr("장착 중"))], 6), grid], 0)
	var info: HBoxContainer = UiType.row([facts, ItemComparison.effect_block(rules.loot, item, [], fold)], 10)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_place_detail(UiType.icon(ItemCell.icon(rules.loot, item, unit.get_art_id()), CombatActionRules.ICON_SIZE), info,
		_sell_worn_button(ally, kind) if picked else make_pick_hint(), "")


## 흥정이나 감정의 결과마다 확률과 바뀌는 값. 굴리기 전에 모두 보인다.
func _fill_deal(kind: String, ally: int) -> void:
	var sides: int = shop.die_sides(ally)
	var absolutes: int = shop.die_absolutes(ally)
	var info: VBoxContainer = UiType.column([UiType.row([UiType.subject(_deal_name(kind)),
		UiType.body(rules.party[ally].get_short_name()), _dim(tr("흥정·감정 중 1회"))], 8)], 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 바뀌는 값이 구매가인지 판매가인지는 앞에 한 번만 적는다.
	var outcomes: HBoxContainer = UiType.row([_dim(tr("구매가") if kind == ShopRules.HAGGLE else tr("판매가"))], 6)
	info.add_child(outcomes)
	outcomes.add_child(_outcome(sides, "absolute_failure", 1, _percent(_signed(kind, -ShopRules.FAILURE_PERCENT)), UiType.BAD_COLOR))
	var low: int = CombatChecks.step(sides)
	var top: int = CombatChecks.face_value(sides, sides - absolutes)
	outcomes.add_child(_outcome(sides, "success", sides - 1 - absolutes, tr("%s ~ %+d%%") % [
		"0" if low == 1 else "%+d" % _signed(kind, low - 1), _signed(kind, top - 1)], UiType.GOOD_COLOR))
	if absolutes > 0:
		outcomes.add_child(_outcome(sides, "absolute_success", absolutes, _percent(_signed(kind, ShopRules.CRITICAL_PERCENT)), UiType.LIT_COLOR))
	var roll: Button = make_button(tr("주사위 굴리기"), "Roll")
	roll.pressed.connect(_roll.bind(kind, ally))
	_place_detail(UiType.icon(DiceArt.resting(sides), GOODS_ICON), info, roll, "")


## 결과 하나. faces개의 면이 나올 확률과 그때 바뀌는 값이다. 결과의 종류는 주사위 그림이 알린다.
func _outcome(sides: int, state: String, faces: int, result: String, tone: Color) -> Control:
	var words: Label = UiType.value(result)
	words.add_theme_color_override("font_color", tone)
	var chip: PanelContainer = PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UiFrames.box("slot_inset", 6, 3))
	chip.add_child(UiType.row([UiType.icon(DiceArt.resting(sides, state), CombatActionRules.ICON_SIZE),
		UiType.value("%d%%" % roundi(faces * 100.0 / sides)), UiType.Glyph.new("then"), words], 6))
	return chip


func _place_detail(picture: Control, info: Control, action: Control, blocker: String) -> void:
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	action.size_flags_horizontal = Control.SIZE_SHRINK_END
	action.custom_minimum_size = Vector2(ACTION_WIDTH, 24)
	var side: VBoxContainer = UiType.column([action], 4)
	if not blocker.is_empty():
		side.add_child(make_blocker(blocker))
	detail.add_child(UiType.row([picture, info, side], 8))


func _buy_button(index: int) -> Button:
	var button: Button = _trade_button(tr("구매 %d") % shop.buy_price(index), "Buy")
	button.disabled = not shop.can_buy(index)
	button.pressed.connect(func() -> void:
		if not locked and shop.buy(index):
			_after_trade(""))
	return button


func _buy_blocker(index: int) -> String:
	if not shop.has_bag_room():
		return tr("가방에 빈 칸 없음")
	var short: int = shop.buy_price(index) - rules.loot.gold
	return tr("골드 %d 부족") % short if short > 0 else ""


func _sell_button(index: int) -> Button:
	var button: Button = _trade_button(tr("판매 %d") % shop.sell_price(rules.loot.bag[index]), "Sell")
	button.pressed.connect(func() -> void:
		if not locked and shop.sell(index):
			_after_trade("Bag%d" % mini(index, rules.loot.bag.size() - 1)))
	return button


## 지금 쓰는 장비를 잃는 일이라 위험 버튼이고, 확인 창을 거친다.
func _sell_worn_button(ally: int, kind: String) -> Button:
	var button: Button = _trade_button(tr("판매 %d") % shop.sell_price(shop.worn(ally, kind)), "Sell")
	UiFrames.paint_button(button, "button_danger", 6)
	button.pressed.connect(func() -> void:
		if not locked:
			_ask_sell_worn(ally, kind))
	return button


func _ask_sell_worn(ally: int, kind: String) -> void:
	var item: Dictionary = shop.worn(ally, kind)
	_asked = [ally, kind]
	_sell_text.text = tr("%s: %s\n판매하면 %d골드를 얻습니다. 되돌릴 수 없습니다.") % [
		rules.party[ally].get_short_name(), rules.loot.name_of(item), shop.sell_price(item)]
	_sell_text.size.x = CONFIRMATION_TEXT_WIDTH
	sell_dialog.exclusive = true
	sell_dialog.popup_centered(Vector2i(360, 100))
	# 연속 Enter로 쓰는 장비를 잃지 않게 돌아가기를 먼저 고른다.
	sell_dialog.get_cancel_button().grab_focus()


func confirm_sell_worn() -> void:
	if not sell_dialog.visible:
		return
	_hide_dialog()
	if shop.sell_worn(_asked[0], _asked[1]):
		_after_trade("")


func _hide_dialog() -> void:
	sell_dialog.exclusive = false
	sell_dialog.hide()


func _build_dialog() -> void:
	sell_dialog = ConfirmationDialog.new()
	sell_dialog.name = "SellDialog"
	sell_dialog.theme = UI_THEME
	sell_dialog.title = tr("장착 중인 장비 판매")
	sell_dialog.ok_button_text = tr("판매")
	sell_dialog.cancel_button_text = tr("돌아가기")
	sell_dialog.dialog_hide_on_ok = false
	sell_dialog.confirmed.connect(confirm_sell_worn)
	sell_dialog.canceled.connect(_hide_dialog)
	sell_dialog.get_label().hide()
	_sell_text = UiType.body("")
	_sell_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sell_text.custom_minimum_size.x = CONFIRMATION_TEXT_WIDTH
	sell_dialog.add_child(_sell_text)
	UiFrames.paint_button(sell_dialog.get_ok_button(), "button_danger", 6)
	UiText.prepare_dialog(sell_dialog)
	add_child(sell_dialog)
	UiText.shade_behind(sell_dialog)


func _trade_button(text: String, node_name: String) -> Button:
	var button: Button = make_button(text, node_name)
	button.icon = CombatUnit.stat_icon("gold")
	button.add_theme_constant_override("icon_max_width", int(GoldAmount.ICON_SIDE))
	button.set_meta(&"press_cue", &"coins")
	return button


## focus_name 칸에 포커스를 두고, 없으면 처음 자리에 둔다. 거래 뒤에는 아무것도 고르지 않은 상태로 돌아가 같은 버튼을 연달아 눌러 하나 더 팔지 않게 한다.
func _after_trade(focus_name: String) -> void:
	selected = ""
	refresh()
	var next: Control = find_child(focus_name, true, false) as Control if not focus_name.is_empty() else null
	if next != null:
		next.grab_focus()
	else:
		focus_first()


## 결과는 규칙이 먼저 정하고 저장한다. 굴리는 동안 꺼도 같은 결과로 이어진다.
func _roll(kind: String, ally: int) -> void:
	if locked or not shop.make_deal(kind, ally):
		return
	selected = ""
	locked = true
	_rolling = true
	refresh()
	await _die.roll_to(shop.deal_face)
	# 굴리는 동안 메뉴에서 타이틀로 나갔으면 다시 그릴 화면이 없다. 눈은 이미 저장했다.
	if not is_inside_tree():
		return
	locked = false
	_rolling = false
	refresh()


func _shown_buy_price(index: int) -> int:
	return shop.base_price(shop.stock[index]) if _rolling else shop.buy_price(index)


func _shown_sell_price(item: Dictionary) -> int:
	return shop.base_sell_price(item) if _rolling else shop.sell_price(item)


## 골드 그림과 값. 흥정으로 바뀌었으면 옛 값에 줄을 긋고 함께 보인다.
func _price(amount: int, usual: int, node_name: String, affordable: bool) -> HBoxContainer:
	var line: HBoxContainer = UiType.row([UiType.icon(CombatUnit.stat_icon("gold"), GoldAmount.ICON_SIDE)])
	if amount != usual:
		var old: OldPrice = OldPrice.new()
		old.text = str(usual)
		old.mouse_filter = Control.MOUSE_FILTER_IGNORE
		old.add_theme_color_override("font_color", DIM_COLOR)
		line.add_child(old)
	var number: Label = UiType.value(str(amount))
	number.name = node_name
	if affordable:
		_tint_price(number, usual - amount)
	else:
		number.add_theme_color_override("font_color", UiType.BAD_COLOR)
	line.add_child(number)
	return line


## 플레이어에게 이로워진 값은 초록, 불리해진 값은 빨강이다.
func _tint_price(label: Label, gain: int) -> void:
	if gain != 0:
		label.add_theme_color_override("font_color", UiType.GOOD_COLOR if gain > 0 else UiType.BAD_COLOR)


func _worn_cell(ally: int, kind: String) -> String:
	return "Worn_%s_%d" % [kind, ally]


func _deal_cell(kind: String, ally: int) -> String:
	return "%s%d" % [kind.capitalize(), ally]


func _deal_name(kind: String) -> String:
	return tr("흥정") if kind == ShopRules.HAGGLE else tr("감정")


## 이로운 쪽 비율을 구매가나 판매가에 더하는 부호로 바꾼다.
func _signed(kind: String, gain: int) -> int:
	return -gain if kind == ShopRules.HAGGLE else gain


func _percent(amount: int) -> String:
	return "%+d%%" % amount


func _percent_text(kind: String, amount: int) -> String:
	return (tr("구매가 %s") if kind == ShopRules.HAGGLE else tr("판매가 %s")) % _percent(amount)


func _dim(text: String) -> Label:
	var label: Label = UiType.body(text)
	label.add_theme_color_override("font_color", DIM_COLOR)
	return label


func _centered(control: Control) -> Control:
	if control is HBoxContainer:
		(control as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return control
