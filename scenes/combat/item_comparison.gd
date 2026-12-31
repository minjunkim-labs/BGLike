class_name ItemComparison
extends RefCounted
## 장비의 수치표와, 캐릭터마다 지금 낀 장비와의 비교. 정비, 상점, 조개 수집 동아리, 재련소, 칸의 설명이 함께 쓴다.

## 설명 칸에서 효과의 조건과 예외를 보이는 방법. 접어 두거나, F로 펼쳤거나, 접을 수 없는 자리라 늘 보인다.
enum Detail { FOLDED, OPEN, ALWAYS }
## F로 펼칠 조건이 있을 때만 있는 줄의 이름.
const FOLD: String = "Fold"
const BETTER_COLOR: Color = Color("4ade80")
const WORSE_COLOR: Color = Color("ef4444")
const SAME_COLOR: Color = Color("9aa3b2")
## 비교하는 캐릭터 얼굴의 한 변(논리 px)과 서 있는 그림에서 얼굴이 시작하는 자리. 전신을 줄이면 누구인지 알아볼 수 없어 얼굴만 제 크기로 보인다.
const FACE_SIDE: int = 18
const FACES: Dictionary[String, Vector2i] = {"warrior": Vector2i(21, 6), "archer": Vector2i(24, 7), "mage": Vector2i(23, 11)}
## 이름 줄이 이보다 넓으면 효과를 이름 아래에 둔다.
const LONG_NAME: float = 150.0
## 수치 한 줄의 높이.
const ROW_HEIGHT: float = 14.0


## party 가운데 item을 쓰는 직업의 캐릭터. 주사위가 모자라 아직 끼지 못해도 견주어 보게 넣는다. 다른 직업의 유니크는 이미 낄 수 있을 때만 넣고, 물약에는 없다.
static func wearers(loot: CombatLoot, item: Dictionary, party: Array[CombatUnit]) -> Array[CombatUnit]:
	var units: Array[CombatUnit] = []
	if loot != null and loot.kind_of(item) in ["weapon", "armor"]:
		units.assign(party.filter(func(unit: CombatUnit) -> bool: return loot.suits(unit, item) or loot.can_equip(unit, item)))
	return units


## 수치표의 한 줄. 강화까지 더한 값과 그 가운데 강화로 오른 몫, 캐릭터마다 지금 낀 장비보다 얼마나 오르내리는지를 담는다.
class Row extends RefCounted:
	var stat: String
	var value: String
	## 강화로 오른 만큼. 최대 HP는 강화 1점에 2씩 오른다.
	var bonus: int
	## 캐릭터마다 오르내린 양의 글과 색.
	var changes: PackedStringArray = []
	var tones: PackedColorArray = []


## item을 units의 지금 장비와 견준 줄.
static func rows(loot: CombatLoot, item: Dictionary, units: Array[CombatUnit] = []) -> Array[Row]:
	var current: Array[Dictionary] = []
	for unit: CombatUnit in units:
		current.append(worn(loot, unit, item))
	return rows_against(item, current)


## item의 수치마다 한 줄. others의 아이템마다 견준 결과를 담고, 거기에만 있는 수치도 잃는 것으로 넣는다.
static func rows_against(item: Dictionary, others: Array[Dictionary] = []) -> Array[Row]:
	var after: Dictionary = CombatLoot.total_stats(item)
	var stats: Array[String] = CombatLoot.shown_stats(item)
	var before: Array[Dictionary] = []
	for other: Dictionary in others:
		before.append(CombatLoot.total_stats(other))
		for stat: String in _compared_stats(before[-1], after):
			if stat not in stats:
				stats.append(stat)
	var found: Array[Row] = []
	for stat: String in stats:
		var row: Row = Row.new()
		row.stat = stat
		row.value = _value_text(stat, int(after[stat])) if after.has(stat) else "–"
		row.bonus = CombatLoot.enhance_value(stat, CombatLoot.enhancement(item, stat))
		for worn_stats: Dictionary in before:
			var step: int = int(after.get(stat, 0)) - int(worn_stats.get(stat, 0))
			# 주사위는 면 수의 차이가 뜻을 갖지 않아 오르내림만 보인다.
			row.changes.append("=" if step == 0 else ("▲" if step > 0 else "▼") + ("" if stat == "heal_die" else str(absi(step))))
			row.tones.append(SAME_COLOR if step == 0 else BETTER_COLOR if step > 0 else WORSE_COLOR)
		found.append(row)
	return found


## 칸의 설명에 넣는 수치표(BBCode). units가 있으면 캐릭터마다 얼굴을 세우고 그 아래에 비교를 적는다. 보일 수치도 낄 캐릭터도 없으면 빈 글이다.
static func table(loot: CombatLoot, item: Dictionary, units: Array[CombatUnit] = []) -> String:
	var lines: Array[Row] = rows(loot, item, units)
	if lines.is_empty() and units.is_empty():
		return ""
	# 둘과 견주면 설명 창의 폭이 모자라 강화의 몫은 뺀다. 아이템을 고르면 설명 칸에 보인다.
	var enhanced: bool = units.size() < 2 and lines.any(func(row: Row) -> bool: return row.bonus > 0)
	var columns: int = 4 if enhanced else 3
	var cells: PackedStringArray = []
	if not units.is_empty():
		for column: int in range(columns):
			cells.append(_cell(""))
		for unit: CombatUnit in units:
			cells.append(_cell(_face_image(unit)))
	for row: Row in lines:
		cells.append(_cell("[img=12x12]%s[/img]" % CombatLoot.stat_icon_path(row.stat)))
		cells.append(_cell(_paint(CombatLoot.stat_label(row.stat), SAME_COLOR)))
		cells.append(_cell("[b]%s[/b]" % _paint(row.value, UiType.VALUE_COLOR)))
		if enhanced:
			cells.append(_cell(_paint(_enhanced_text(row), UiType.LIT_COLOR)))
		for index: int in range(units.size()):
			cells.append(_cell("[b]%s[/b]" % _paint(row.changes[index], row.tones[index])))
	return "[table=%d]%s[/table]" % [columns + units.size(), "".join(cells)]


## 설명 칸에 놓는 이름과 수치표. 이름과 얼굴이 첫 줄이고, 얼굴 바로 아래에 그 캐릭터의 비교가 선다. titled가 거짓이면 이름을 빼고, 둘 이상과 견줄 때만 누구의 비교인지 알 수 있게 얼굴 줄을 남긴다.
## needs면 마지막 줄에 필요한 주사위를 적고 얼굴 아래마다 지금 주사위를 세운다. 능력치 그림은 모두 같으면 줄 앞에, 캐릭터마다 다르면 주사위마다 둔다.
static func stat_panel(loot: CombatLoot, item: Dictionary, units: Array[CombatUnit] = [], titled: bool = true, needs: bool = false) -> HBoxContainer:
	var lines: Array[Row] = rows(loot, item, units)
	var enhanced: bool = lines.any(func(row: Row) -> bool: return row.bonus > 0)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4 if enhanced else 3
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	for row: Row in lines:
		grid.add_child(UiType.icon(load(CombatLoot.stat_icon_path(row.stat)) as Texture2D, 12))
		grid.add_child(_row_label(UiType.body(CombatLoot.stat_label(row.stat)), SAME_COLOR))
		grid.add_child(_row_label(UiType.value(row.value), UiType.VALUE_COLOR))
		if enhanced:
			grid.add_child(_row_label(UiType.body(_enhanced_text(row)), UiType.LIT_COLOR))
	var conditioned: bool = needs and not units.is_empty() and loot.wear_check(units[0], item).has_die()
	var shared: bool = false
	if conditioned:
		var ability: CombatUnit.Ability = loot.wear_check(units[0], item).ability
		shared = units.all(func(unit: CombatUnit) -> bool: return loot.wear_check(unit, item).ability == ability)
		grid.add_child(UiType.icon(CombatUnit.ability_icon(ability), 12) if shared else Control.new())
		grid.add_child(_row_label(UiType.body(TranslationServer.tr("필요")), SAME_COLOR))
		grid.add_child(_row_label(UiType.value("d%d" % loot.wear_check(units[0], item).needed_sides), UiType.VALUE_COLOR))
	var facts: VBoxContainer = UiType.column([grid], 0)
	var headed: bool = titled or units.size() > 1
	if headed:
		var head: Control = name_label(loot, item) if titled else Control.new()
		head.custom_minimum_size.y = FACE_SIDE
		facts.add_child(head)
		facts.move_child(grid, 1)
	var panel: HBoxContainer = UiType.row([facts], 6)
	panel.name = "Stats"
	for index: int in range(units.size()):
		var column: VBoxContainer = UiType.column([], 0)
		column.name = "Compare%d" % index
		if headed:
			column.add_child(face(units[index]))
		for row: Row in lines:
			column.add_child(_row_label(UiType.value(row.changes[index]), row.tones[index]))
		if conditioned:
			var check: CombatLoot.WearCheck = loot.wear_check(units[index], item)
			var current: HBoxContainer = UiType.row([
				_row_label(UiType.value("d%d" % check.current_sides), UiType.BAD_COLOR if check.lacks_die() else UiType.TEXT_COLOR)], 2)
			if not shared:
				current.add_child(UiType.icon(CombatUnit.ability_icon(check.ability), 12))
				current.move_child(current.get_child(-1), 0)
			if check.lacks_die():
				current.add_child(UiType.Glyph.new("alert", UiType.BAD_COLOR))
			column.add_child(current)
		panel.add_child(column)
	return panel


## 설명 칸에 놓는 아이템 하나. 왼쪽에 이름과 수치표, 오른쪽에 효과를 둔다.
## detail은 효과의 조건과 예외를 어떻게 보일지다. 폭이 좁은 자리는 short로 착용 조건을 수치표에 넣는다.
## 이름이 표보다 훨씬 길면 효과 글이 좁아지지 않게 효과를 이름 아래로 내린다. 혼자 끼는 장비는 얼굴을 이름 옆에 둔다.
static func summary(loot: CombatLoot, item: Dictionary, party: Array[CombatUnit] = [], detail: Detail = Detail.FOLDED, short: bool = false) -> BoxContainer:
	# 조건과 예외를 늘 펼치는 좁은 자리에서는 비교를 빼 효과 글에 폭을 준다. 비교는 받은 뒤에 가방에서 본다. 착용 조건은 수치표 아래에 짧게 둔다.
	var units: Array[CombatUnit] = []
	if detail != Detail.ALWAYS:
		units = wearers(loot, item, party)
	var effect: Control = effect_block(loot, item, party if not short else ([] as Array[CombatUnit]), detail)
	var title: Label = name_label(loot, item)
	var shown: BoxContainer
	if not units.is_empty() and title.get_minimum_size().x > LONG_NAME:
		shown = UiType.column([UiType.row([title, face(units[0])], 6) if units.size() == 1 else title,
			UiType.row([stat_panel(loot, item, units, false, short), effect], 10)], 0)
	else:
		title.free()
		var stats: HBoxContainer = stat_panel(loot, item, units, true, short)
		if detail == Detail.ALWAYS:
			stats.get_child(0).add_child(wear_conditions(loot, item, party, true))
		shown = UiType.row([stats, effect], 10)
	shown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return shown


## 착용 조건과 효과 한 줄, 그 효과의 조건. 효과의 조건이 있으면 F로 펼치고 접는 것을 알린다. 적을 것이 없으면 숨는다.
## party를 주면 거점의 물건으로 보고 캐릭터마다 필요한 주사위와 지금 주사위를 함께 적는다. 정비 화면은 착용 조건을 따로 적어 주지 않는다.
static func effect_block(loot: CombatLoot, item: Dictionary, party: Array[CombatUnit], detail: Detail) -> Control:
	var effect: Label = UiType.wrapped(UiType.body(loot.effect_description_of(item)))
	effect.visible = not effect.text.is_empty()
	var block: VBoxContainer = UiType.column([effect], 2)
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.visible = effect.visible
	var conditions: VBoxContainer = wear_conditions(loot, item, party if detail != Detail.ALWAYS else ([] as Array[CombatUnit]))
	if conditions.get_child_count() > 0:
		block.add_child(conditions)
		block.move_child(conditions, 0)
		block.visible = true
	else:
		conditions.free()
	var rules: String = loot.effect_detail_of(item).replace("\n", " · ")
	if rules.is_empty():
		return block
	if detail == Detail.ALWAYS:
		effect.text += "\n" + rules
		return block
	if detail == Detail.OPEN:
		var more: Label = UiType.wrapped(UiType.note(rules))
		more.add_theme_color_override("font_color", UiType.DIM_COLOR)
		block.add_child(more)
	var act: Label = UiType.note(TranslationServer.tr("접기") if detail == Detail.OPEN else TranslationServer.tr("자세히"))
	act.add_theme_color_override("font_color", UiType.DIM_COLOR)
	var fold: HBoxContainer = UiType.row([UiType.keycap("F"), act], 4)
	fold.name = FOLD
	block.add_child(fold)
	return block


## 착용 조건. 캐릭터마다 한 줄이고, 주사위가 모자라면 `!`를 붙이고 붉게 적는다. 아무 직업도 못 쓰는 무기는 그 까닭만 적는다.
## 혼자 쓰는 장비는 옆의 비교에 얼굴이 있어 줄에서 뺀다. short면 능력치의 이름을 빼고 그림만 둔다.
static func wear_conditions(loot: CombatLoot, item: Dictionary, party: Array[CombatUnit], short: bool = false) -> VBoxContainer:
	var lines: VBoxContainer = UiType.column([], 0)
	lines.name = "Conditions"
	if party.is_empty() or loot.kind_of(item) not in ["weapon", "armor"]:
		return lines
	var units: Array[CombatUnit] = wearers(loot, item, party)
	if units.is_empty() and not short:
		var reason: Label = UiType.wrapped(UiType.body(loot.equip_requirement_blocker(party[0], item)))
		reason.add_theme_color_override("font_color", UiType.BAD_COLOR)
		lines.add_child(reason)
	for unit: CombatUnit in units:
		var check: CombatLoot.WearCheck = loot.wear_check(unit, item)
		if check.has_die():
			var line: HBoxContainer = _condition(check, short)
			if units.size() > 1:
				line.add_child(face(unit))
				line.move_child(line.get_child(-1), 0)
			lines.add_child(line)
			var current: Label = UiType.body(TranslationServer.tr("(지금 d%d)") % check.current_sides)
			current.add_theme_color_override("font_color", UiType.DIM_COLOR)
			line.add_child(current)
	return lines


## 착용 조건 한 줄: 능력치 그림과 필요한 주사위. short면 능력치 이름을 뺀다.
static func _condition(check: CombatLoot.WearCheck, short: bool) -> HBoxContainer:
	var line: HBoxContainer = UiType.row([], 4)
	if check.lacks_die():
		line.add_child(UiType.Glyph.new("alert", UiType.BAD_COLOR))
	line.add_child(UiType.icon(CombatUnit.ability_icon(check.ability), 12))
	var needed: Label = UiType.value("d%d" % check.needed_sides if short else needed_text(check))
	needed.add_theme_color_override("font_color", UiType.BAD_COLOR if check.lacks_die() else UiType.TEXT_COLOR)
	line.add_child(needed)
	return line


static func needed_text(check: CombatLoot.WearCheck) -> String:
	return TranslationServer.tr("%s d%d 필요") % [CombatUnit.ability_name(check.ability), check.needed_sides]


static func name_label(loot: CombatLoot, item: Dictionary) -> Label:
	var label: Label = UiType.subject(loot.name_of(item))
	label.custom_minimum_size.y = FACE_SIDE
	return label


static func _row_label(label: Label, color: Color) -> Label:
	label.custom_minimum_size.y = ROW_HEIGHT
	label.add_theme_color_override("font_color", color)
	return label


static func _enhanced_text(row: Row) -> String:
	return TranslationServer.tr("강화 +%d") % row.bonus if row.bonus > 0 else ""


static func face(unit: CombatUnit) -> TextureRect:
	var texture: AtlasTexture = AtlasTexture.new()
	texture.atlas = load(CombatUnit.PORTRAIT_FRAME % [unit.get_art_id(), "right"]) as Texture2D
	texture.region = Rect2(FACES[unit.get_art_id()], Vector2.ONE * FACE_SIDE)
	return UiType.icon(texture, FACE_SIDE)


## 글 속에 넣는 같은 얼굴(BBCode).
static func _face_image(unit: CombatUnit) -> String:
	var corner: Vector2i = FACES[unit.get_art_id()]
	return "[img=%dx%d region=%d,%d,%d,%d]%s[/img]" % [FACE_SIDE, FACE_SIDE, corner.x, corner.y, FACE_SIDE, FACE_SIDE,
		CombatUnit.PORTRAIT_FRAME % [unit.get_art_id(), "right"]]


static func _cell(content: String) -> String:
	return "[cell padding=0,0,8,0]%s[/cell]" % content


static func _paint(content: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), content]


static func _value_text(stat: String, value: int) -> String:
	if stat == "heal_die":
		return "d%d" % value
	return TranslationServer.tr("%d발") % value if stat == "barrage_cap" else "%+d" % value


## item을 끼면 바뀌는, 지금 낀 장비.
static func worn(loot: CombatLoot, unit: CombatUnit, item: Dictionary) -> Dictionary:
	return unit.weapon if loot.kind_of(item) == "weapon" else unit.armor


## 견줄 수치. 발수 상한은 각궁끼리 바꿀 때만 견준다. 다른 활에서 바꾸면 효과 설명이 발수를 알려 준다.
static func _compared_stats(current_stats: Dictionary, next_stats: Dictionary) -> Array:
	return current_stats.merged(next_stats).keys().filter(func(stat: String) -> bool:
		return (stat in CombatLoot.STAT_NAMES or stat == "heal_die"
			or stat == "barrage_cap" and current_stats.has(stat) and next_stats.has(stat)))


## item을 끼면 unit의 수치 가운데 오르는 것(x)과 내리는 것(y)의 개수. stat을 주면 그 수치만 센다.
static func changes(loot: CombatLoot, unit: CombatUnit, item: Dictionary, stat: String = "") -> Vector2i:
	var before: Dictionary = CombatLoot.total_stats(worn(loot, unit, item))
	var after: Dictionary = CombatLoot.total_stats(item)
	var count: Vector2i = Vector2i.ZERO
	for each: String in _compared_stats(before, after):
		if stat.is_empty() or each == stat:
			var step: int = signi(int(after.get(each, 0)) - int(before.get(each, 0)))
			count += Vector2i(int(step > 0), int(step < 0))
	return count


## 이 물건을 쓰는 캐릭터 모두에게 똑같이 바뀌는 만큼. 캐릭터마다 다르거나 주사위 면이라 셀 수 없으면 0이다.
static func shared_step(loot: CombatLoot, party: Array[CombatUnit], item: Dictionary, stat: String) -> int:
	if stat == "heal_die":
		return 0
	var steps: Array = wearers(loot, item, party).map(func(unit: CombatUnit) -> int:
		return int(CombatLoot.total_stats(item).get(stat, 0)) - int(CombatLoot.total_stats(worn(loot, unit, item)).get(stat, 0)))
	return 0 if steps.is_empty() or steps.any(func(step: int) -> bool: return step != steps[0]) else steps[0]


## 물건에 적힌 수치 하나의 색. 이 물건을 쓰는 캐릭터 모두에게 지금보다 낫거나 같으면 초록, 못하거나 같으면 빨강이다.
## 캐릭터마다 다르거나 모두 같거나 쓰는 캐릭터가 없으면 값의 색 그대로다.
static func stat_color(loot: CombatLoot, party: Array[CombatUnit], item: Dictionary, stat: String) -> Color:
	var total: Vector2i = Vector2i.ZERO
	for unit: CombatUnit in wearers(loot, item, party):
		total += changes(loot, unit, item, stat)
	if (total.x > 0) == (total.y > 0):
		return UiType.VALUE_COLOR
	return BETTER_COLOR if total.x > 0 else WORSE_COLOR
