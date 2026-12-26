class_name ShopScreen
extends HubScreen
## 상점 화면(#1166). 왼쪽은 진열대와 흥정·감정, 오른쪽은 공용 가방이다. 칸이나 주사위를 고르면 아래 칸에 결과와 동작 버튼 하나가 나온다.

const CARD_WIDTH: float = 79.0
## 유니크는 이름이 길고 수치가 셋까지 있어 칸이 넓다.
const UNIQUE_CARD_WIDTH: float = 121.0
const GOODS_ICON: float = 48.0
const BAG_COLUMNS: int = 6
const REWARD_SIDE: float = 26.0
## 물건 그림 옆에 세우는, 낄 수 있는 아군의 초상.
const WEARER_SIDE: float = 16.0
## 진열대 나무판. 색은 DESIGN.md의 황동 면이다.
const PLANK_COLOR: Color = Color("533d29")
const PLANK_LIGHT_COLOR: Color = Color("6e5638")
const PLANK_DARK_COLOR: Color = Color("37281d")
const DIM_COLOR: Color = Color("9aa3b2")
## 산 물건이 있던 칸의 그림과 글.
const SOLD_TINT: Color = Color("8a939b")
const SOLD_TEXT_COLOR: Color = Color("6e7787")
const CARD_HEIGHT: float = 134.0
const DEALS: Array[String] = [ShopRules.HAGGLE, ShopRules.APPRAISE]

var shop: ShopRules:
	get: return rules as ShopRules
## 주사위가 구르는 동안에는 바뀐 값을 아직 보이지 않는다.
var _rolling: bool = false
var _die: HubDie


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


func _title() -> String:
	return tr("상점")


func _first_focus() -> Control:
	# 산 칸은 고를 수 없다. 다 샀으면 첫 가방 칸이고, 그것도 없으면 `나가기`다.
	for index: int in range(shop.stock.size()):
		if not shop.sold[index] and not shop.stock[index].is_empty():
			return find_child("Stock%d" % index, true, false) as Control
	return find_child("Bag0", true, false) as Control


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
	var item_name: Label = UiType.wrapped(_dim(tr("내놓을 유니크가 없습니다.")) if item.is_empty() else UiType.subject(rules.loot.name_of(item)))
	var column: VBoxContainer = UiType.column([UiType.icon(ItemCell.icon(rules.loot, item), GOODS_ICON), Plank.new(), item_name], 0)
	(column.get_child(0) as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
		amount.add_theme_color_override("font_color", ItemComparison.stat_color(rules.loot, rules.party, item, keys[line]))
		stats.add_child(UiType.row([_dim(lines[line][0]), amount]))
	column.add_child(stats)
	card.add_child(_wearers(item))
	var room: Control = Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(room)
	if shop.sold[index]:
		card.disabled = true
		card.tooltip_text = ""
		(column.get_child(0) as Control).modulate = SOLD_TINT
		UiType.as_subject(item_name, SOLD_TEXT_COLOR)
		for label: Node in column.find_children("*", "Label", true, false):
			(label as Label).add_theme_color_override("font_color", SOLD_TEXT_COLOR)
		column.add_child(_centered(_dim(tr("구매함"))))
	else:
		column.add_child(_centered(_price(_shown_buy_price(index), shop.base_price(item), "Price%d" % index,
			_shown_buy_price(index) <= rules.loot.gold)))
	return card


## 물건 그림 옆에 낄 수 있는 아군의 초상을 세운다. 그 아래 화살표는 지금 장비보다 오르는 수치(▲)와 내리는 수치(▼)가 있는지다.
func _wearers(item: Dictionary) -> VBoxContainer:
	var stack: VBoxContainer = UiType.column([], 2)
	stack.name = "Wearers"
	if rules.loot.kind_of(item) != "potion":
		for unit: CombatUnit in rules.party:
			if rules.loot.can_equip(unit, item):
				var change: Vector2i = ItemComparison.changes(rules.loot, unit, item)
				var arrows: HBoxContainer = UiType.row([], 0)
				arrows.alignment = BoxContainer.ALIGNMENT_CENTER
				if change.x > 0:
					arrows.add_child(UiType.Glyph.new("up", ItemComparison.BETTER_COLOR))
				if change.y > 0:
					arrows.add_child(UiType.Glyph.new("down", ItemComparison.WORSE_COLOR))
				stack.add_child(UiType.column([UiType.icon(CombatUnit.portrait_texture(unit.get_art_id()), WEARER_SIDE), arrows], 0))
	stack.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
	return stack


## 흥정과 감정 줄. 아군마다 굴릴 지능 주사위를 고른다.
func _deal_choices() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 1 + rules.party.size()
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for kind: String in DEALS:
		var label: HBoxContainer = UiType.row([UiType.value(_deal_name(kind)), _dim(_deal_goal(kind))], 6)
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
	_die = HubDie.new(shop.die_sides(shop.deal_ally))
	var line: HBoxContainer = UiType.row([_die], 8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var words: VBoxContainer = UiType.column([UiType.row([UiType.value(_deal_name(shop.deal)),
		_dim(rules.party[shop.deal_ally].get_short_name())], 6)], 2)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(words)
	if _rolling:
		return line
	_die.settle(shop.deal_face)
	var gain: int = ShopRules.gain_percent(shop.die_sides(shop.deal_ally), shop.deal_face)
	var result: Label = UiType.subject(_percent_text(shop.deal, shop.buy_percent() + shop.sell_percent()))
	result.name = "DealResult"
	UiType.as_subject(result, UiType.GOOD_COLOR if gain > 0 else UiType.BAD_COLOR)
	words.add_child(result)
	return line


func _bag_column() -> Control:
	var loot: CombatLoot = rules.loot
	var legend: Label = _dim(tr("파는 값"))
	legend.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	var column: VBoxContainer = UiType.column([
		UiType.row([UiType.subject(tr("공용 가방 · %d/%d칸") % [loot.bag.size(), loot.bag_limit()]), legend,
			UiType.icon(CombatUnit.stat_icon("gold"), GoldAmount.ICON_SIDE)])], 2)
	var grid: GridContainer = GridContainer.new()
	grid.columns = BAG_COLUMNS
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	column.add_child(grid)
	for index: int in range(loot.bag_limit()):
		var price: Label = UiType.value("")
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var cell: Control
		if index < loot.bag.size():
			cell = item_cell("Bag%d" % index, loot.bag[index])
			ItemCell.compare_with(cell as Button, loot, loot.bag[index], rules.party)
			price.name = "SellPrice%d" % index
			price.text = str(_shown_sell_price(loot.bag[index]))
			_tint_price(price, _shown_sell_price(loot.bag[index]) - shop.base_sell_price(loot.bag[index]))
		else:
			cell = Panel.new()
			cell.custom_minimum_size = Vector2.ONE * ItemCell.SIDE
			cell.add_theme_stylebox_override("panel", UiFrames.box("slot_inset"))
		grid.add_child(UiType.column([cell, price], 0))
	if not rules.rewards.is_empty():
		var icons: HFlowContainer = HFlowContainer.new()
		icons.name = "Rewards"
		icons.add_theme_constant_override("h_separation", 2)
		icons.add_theme_constant_override("v_separation", 0)
		icons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# 사고팔 수 없지만 고르면 무엇인지 볼 수 있다. 이미 받을 것을 또 사지 않게 한다.
		for index: int in range(rules.rewards.size()):
			var cell: Button = item_cell("Reward%d" % index, rules.rewards[index])
			cell.custom_minimum_size = Vector2.ONE * REWARD_SIDE
			icons.add_child(cell)
		column.add_child(_dim(tr("정비에서 받을 보상")))
		column.add_child(icons)
	return column


func _fill_detail() -> void:
	paint_panel(detail_panel, not selected.is_empty())
	for index: int in range(shop.stock.size()):
		if selected == "Stock%d" % index:
			_fill_item(shop.stock[index], _buy_button(index), _buy_blocker(index))
			return
	for index: int in range(rules.loot.bag.size()):
		if selected == "Bag%d" % index:
			_fill_item(rules.loot.bag[index], _sell_button(index), "", false)
			return
	for index: int in range(rules.rewards.size()):
		if selected == "Reward%d" % index:
			_fill_item(rules.rewards[index], null, "")
			return
	if not shop.has_dealt():
		for kind: String in DEALS:
			for ally: int in range(rules.party.size()):
				if selected == _deal_cell(kind, ally):
					_fill_deal(kind, ally)
					return
	paint_panel(detail_panel, false)
	detail.add_child(_dim(tr("물건이나 주사위를 고릅니다.")))
	if not shop.has_dealt():
		detail.add_child(_dim(tr("흥정과 감정 중 하나를 한 번만 할 수 있습니다.")))


## 고른 아이템의 이름·수치·효과. 살 장비의 수치는 진열 칸에 있으므로 그 자리에 캐릭터마다 지금 장비와 견준 값을 보인다. 오른쪽에 동작 버튼과 쓸 수 없는 이유를 둔다.
## 보기만 하는 보상은 action이 null이다.
func _fill_item(item: Dictionary, action: Button, blocker: String, compare: bool = true) -> void:
	var loot: CombatLoot = rules.loot
	var texts: PackedStringArray = loot.describe(item).split("\n", true, 1)
	var title: PackedStringArray = texts[0].split(" · ", true, 1)
	var head: HFlowContainer = HFlowContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("h_separation", 12)
	head.add_theme_constant_override("v_separation", 2)
	head.add_child(UiType.subject(title[0]))
	var info: VBoxContainer = UiType.column([head], 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kind: String = loot.kind_of(item)
	var compares: bool = compare and kind != "potion"
	# 보상은 진열 칸이 없어 수치를 볼 곳이 여기뿐이다.
	if title.size() > 1 and (not compares or action == null):
		head.add_child(UiType.body(title[1]))
	if compares:
		for unit: CombatUnit in rules.party:
			if loot.can_equip(unit, item):
				head.add_child(UiType.row([_dim(unit.get_short_name()),
					ItemComparison.badge(loot, unit, ItemComparison.worn(loot, unit, item), item)], 6))
	if texts.size() > 1:
		info.add_child(UiType.wrapped(UiType.body(texts[1])))
	_place_detail(UiType.icon(ItemCell.icon(loot, item), CombatActionRules.ICON_SIZE), info, action, blocker)


## 흥정이나 감정의 눈마다 나올 결과. 굴리기 전에 모두 보인다.
func _fill_deal(kind: String, ally: int) -> void:
	var sides: int = shop.die_sides(ally)
	var info: VBoxContainer = UiType.column([UiType.row([UiType.subject(_deal_name(kind)),
		UiType.body(rules.party[ally].get_short_name())], 8)], 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 눈마다 바뀌는 값이 구매가인지 판매가인지는 앞에 한 번만 적는다.
	var outcomes: HBoxContainer = UiType.row([_dim(tr("구매가") if kind == ShopRules.HAGGLE else tr("판매가"))], 6)
	info.add_child(outcomes)
	outcomes.add_child(_outcome("1", _percent(_signed(kind, -ShopRules.FAILURE_PERCENT)), UiType.BAD_COLOR))
	var top: int = sides - CombatChecks.absolute_success_faces(sides)
	outcomes.add_child(_outcome(tr("%d~%d") % [2, top], tr("%+d ~ %+d%%") % [_signed(kind, 1), _signed(kind, top - 1)], UiType.GOOD_COLOR))
	if top < sides:
		var faces: String = str(sides) if top + 1 == sides else tr("%d~%d") % [top + 1, sides]
		outcomes.add_child(_outcome(faces, _percent(_signed(kind, ShopRules.CRITICAL_PERCENT)), UiType.LIT_COLOR))
	var roll: Button = make_button(tr("주사위 굴리기"), "Roll")
	roll.pressed.connect(_roll.bind(kind, ally))
	_place_detail(UiType.icon(CombatDiceRollView.die_texture(sides, "rolling"), GOODS_ICON), info, roll, "")


func _outcome(faces: String, result: String, tone: Color) -> Control:
	var words: Label = UiType.value(result)
	words.add_theme_color_override("font_color", tone)
	var chip: PanelContainer = PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UiFrames.box("slot_inset", 6, 3))
	chip.add_child(UiType.row([UiType.value(faces), UiType.Glyph.new("then"), words], 6))
	return chip


func _place_detail(picture: Control, info: Control, action: Button, blocker: String) -> void:
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if action == null:
		detail.add_child(UiType.row([picture, info], 8))
		return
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
		return tr("공용 가방에 빈 칸 없음")
	var short: int = shop.buy_price(index) - rules.loot.gold
	return tr("골드 %d 부족") % short if short > 0 else ""


func _sell_button(index: int) -> Button:
	var button: Button = _trade_button(tr("판매 %d") % shop.sell_price(rules.loot.bag[index]), "Sell")
	button.pressed.connect(func() -> void:
		if not locked and shop.sell(index):
			_after_trade("Bag%d" % mini(index, rules.loot.bag.size() - 1)))
	return button


func _trade_button(text: String, node_name: String) -> Button:
	var button: Button = make_button(text, node_name)
	button.icon = CombatUnit.stat_icon("gold")
	button.add_theme_constant_override("icon_max_width", int(GoldAmount.ICON_SIDE))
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


func _deal_cell(kind: String, ally: int) -> String:
	return "%s%d" % [kind.capitalize(), ally]


func _deal_name(kind: String) -> String:
	return tr("흥정") if kind == ShopRules.HAGGLE else tr("감정")


func _deal_goal(kind: String) -> String:
	return tr("싸게 사기") if kind == ShopRules.HAGGLE else tr("비싸게 팔기")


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
