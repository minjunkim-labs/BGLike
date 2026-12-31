class_name CombatPreparationDetail
extends RefCounted
## 정비 화면 아래의 설명 칸에 넣을 내용. 장비는 두 캐릭터의 비교, 능력치는 강화하면 바뀌는 값, 스킬은 효과와 강화를 세로줄로 나눠 나란히 보인다.
## 버튼은 actions에 방향키 순서대로 모은다. picked가 거짓이면 가리키기만 한 것이라 버튼 대신 고르는 법을 적는다.

const ROW_HEIGHT: float = 14.0
const ICON_WIDTH: float = 24.0
## 첫 칸(이름과 수치)과 캐릭터·주사위 칸의 폭.
const FACT_WIDTH: float = 150.0
const CHOICE_WIDTH: float = 112.0
const SKILL_WIDTH: float = 344.0
const SCROLL_WIDTH: float = 8.0
## `쓰는 곳`의 이름 하나가 이보다 길고 줄이 이보다 많으면 작은 글자로 적는다.
const USE_NAME_ROOM: float = 56.0
const USE_LINES: int = 3
## 스킬의 절대성공과 강화 줄이 이보다 길면 작은 글자로 적는다.
const GROWTH_ROOM: float = 170.0
const BUTTON_HEIGHT: float = 18.0
const DOWN_TINT: Color = Color("595959")
const UNKNOWN_TINT: Color = Color("8a939b")
const STAR_COLOR: Color = Color("533d29")
## 배우기와 강화하기 버튼의 폭.
const SPEND_WIDTH: float = 72.0

var root: HBoxContainer = UiType.row([], 9)
var actions: Array[Button] = []
var _screen: CombatPreparation
var _loot: CombatLoot
var _party: Array[CombatUnit]
var _picked: bool
var _open: bool


func _init(screen: CombatPreparation, picked: bool, open: bool) -> void:
	_screen = screen
	_loot = screen.loot
	_party = screen.party
	_picked = picked
	_open = open
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL


## 아이템 하나. owner_index가 0 이상이면 그 캐릭터가 가진 것이고, 아니면 보상이나 가방의 것이라 캐릭터마다 비교와 버튼을 세운다.
func show_item(kind: String, index: int, slot: int, item: Dictionary) -> void:
	var owner_index: int = -1 if kind in ["reward", "bag"] else index
	var owner_unit: CombatUnit = _party[owner_index] if owner_index >= 0 else null
	root.add_child(_picture(_screen.item_icon(item, owner_unit), CombatLoot.is_item_spent(item)))
	if item.is_empty():
		var empty: Label = UiType.subject(tr("빈 물약 칸") if kind == "potion" else tr("무기 없음") if kind == "weapon" else tr("방어구 없음"))
		empty.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		root.add_child(empty)
		return
	var equipment: bool = _loot.kind_of(item) in ["weapon", "armor"]
	var receivers: Array[CombatUnit] = []
	if owner_unit == null:
		receivers = _party
	var rows: Array[ItemComparison.Row] = ItemComparison.rows(_loot, item, receivers)
	root.add_child(_item_facts(item, rows, equipment and owner_unit == null))
	for ally: int in range(receivers.size()):
		_divide()
		root.add_child(_receiver(item, rows, ally, index, kind == "bag"))
	_divide()
	root.add_child(_item_effect(kind, index, slot, item, owner_index))


## 이름, 수치, 착용 조건.
func _item_facts(item: Dictionary, rows: Array[ItemComparison.Row], with_need: bool) -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	for row: ItemComparison.Row in rows:
		grid.add_child(UiType.icon(load(CombatLoot.stat_icon_path(row.stat)) as Texture2D, 12))
		grid.add_child(_line_label(UiType.body(CombatLoot.stat_label(row.stat)), UiType.DIM_COLOR))
		var value: HBoxContainer = UiType.row([_line_label(UiType.value(row.value), UiType.VALUE_COLOR)], 4)
		if row.bonus > 0:
			value.add_child(_line_label(UiType.note(tr("강화 +%d") % row.bonus), UiType.LIT_COLOR))
		grid.add_child(value)
	var title: Label = _title(_loot.name_of(item))
	if title.get_combined_minimum_size().x > FACT_WIDTH:
		# 영어의 긴 이름은 옆 칸을 밀지 않게 작은 글자로 적는다.
		title.theme_type_variation = &""
	var facts: VBoxContainer = UiType.column([title, grid], 0)
	facts.name = "Stats"
	facts.custom_minimum_size.x = FACT_WIDTH
	if with_need:
		var need: HBoxContainer = _need_line(item)
		if need != null:
			facts.add_child(need)
	return facts


## 착용에 필요한 주사위와 무기 종류. 조건이 없으면 null이다. 지금 보는 캐릭터가 모자란 주사위에는 `!`를 붙이고 붉게 적는다.
func _need_line(item: Dictionary) -> HBoxContainer:
	var needed: Dictionary[CombatUnit.Ability, int] = _loot.requirements_of(item)
	var type_name: String = _loot.range_type_name(item)
	if needed.is_empty() and type_name.is_empty():
		return null
	var missing: Dictionary[CombatUnit.Ability, int] = _loot.missing_requirement(_screen.shown_unit().growth, item)
	var line: HBoxContainer = UiType.row([_line_label(UiType.body(tr("착용")), UiType.DIM_COLOR)], 6)
	line.name = "Need"
	for ability: CombatUnit.Ability in needed:
		line.add_child(_die_need(ability, needed[ability], missing.has(ability), needed.size() == 1))
	if needed.is_empty():
		var fits: bool = _loot.range_blocker(_screen.shown_unit(), item).is_empty()
		line.add_child(_line_label(UiType.body(type_name if fits else "! " + type_name), UiType.TEXT_COLOR if fits else UiType.BAD_COLOR))
	return line


func _die_need(ability: CombatUnit.Ability, sides: int, short: bool, with_name: bool) -> HBoxContainer:
	var color: Color = UiType.BAD_COLOR if short else UiType.VALUE_COLOR
	var parts: Array[Control] = []
	if short:
		parts.append(_line_label(UiType.value("!"), color))
	parts.append(UiType.icon(CombatUnit.ability_icon(ability), 12))
	if with_name:
		parts.append(_line_label(UiType.body(CombatUnit.ability_name(ability)), UiType.BAD_COLOR if short else CombatUnit.ability_text_color(ability)))
	parts.append(_line_label(UiType.value("d%d" % sides), color))
	return UiType.row(parts, 2)


## 캐릭터 하나의 비교와 주기 버튼. 열린 탭의 캐릭터가 아니어도 바로 줄 수 있다.
func _receiver(item: Dictionary, rows: Array[ItemComparison.Row], ally: int, index: int, from_bag: bool) -> Control:
	var unit: CombatUnit = _party[ally]
	var item_kind: String = _loot.kind_of(item)
	var face: TextureRect = ItemComparison.face(unit)
	if unit.hit_points <= 0:
		face.modulate = DOWN_TINT
	var name_label: Label = UiType.body(unit.get_short_name())
	name_label.add_theme_color_override("font_color", UiType.HEADING_BAR_COLOR if unit == _screen.shown_unit() else UiType.TEXT_COLOR)
	var top: HBoxContainer = UiType.row([face, name_label], 5)
	top.custom_minimum_size.y = ItemComparison.FACE_SIDE
	var body: VBoxContainer = UiType.column([], 0)
	body.name = "Compare%d" % ally
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var range_reason: String = _loot.range_blocker(unit, item)
	if item_kind == "potion":
		body.add_child(_indented(_line_label(UiType.body(tr("물약 %d/%d") % [unit.potions.size(), _loot.potion_limit()]), UiType.DIM_COLOR)))
	elif not range_reason.is_empty():
		# 무기 종류가 맞지 않으면 견줄 값이 없으므로 그 자리에 까닭을 적는다.
		body.add_child(_indented(_line_label(UiType.body("! " + tr("착용 조건")), UiType.BAD_COLOR)))
		body.add_child(_indented(_line_label(UiType.body(range_reason), UiType.BAD_COLOR)))
	else:
		var own_die: HBoxContainer = _own_die(unit, item)
		if own_die != null:
			top.add_child(own_die)
		for row: ItemComparison.Row in rows:
			body.add_child(_indented(_line_label(UiType.value(row.changes[ally]), row.tones[ally])))
	var column: VBoxContainer = UiType.column([top, body], 0)
	column.custom_minimum_size.x = CHOICE_WIDTH
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not _picked:
		return column
	var worn: Dictionary = unit.weapon if item_kind == "weapon" else unit.armor
	var button: Button = _act(column, tr("받기") if item_kind == "potion" else tr("장착") if worn.is_empty() else tr("교체"), "Ally%d" % ally)
	button.tooltip_text = _screen.receive_blocker(unit, item, from_bag)
	button.disabled = not button.tooltip_text.is_empty()
	button.pressed.connect(func() -> void:
		if from_bag:
			_screen.receive_from_bag(index, ally)
		else:
			_screen.receive_reward(index, ally))
	return column


## 착용 조건과 견줄 이 캐릭터의 지금 주사위. 모자란 것이 있으면 그것을 보인다.
func _own_die(unit: CombatUnit, item: Dictionary) -> HBoxContainer:
	var needed: Dictionary[CombatUnit.Ability, int] = _loot.requirements_of(item)
	if needed.is_empty():
		return null
	var missing: Dictionary[CombatUnit.Ability, int] = _loot.missing_requirement(unit.growth, item)
	var ability: CombatUnit.Ability = (needed if missing.is_empty() else missing).keys()[0]
	var die: HBoxContainer = _die_need(ability, unit.get_ability_sides(ability), not missing.is_empty(), false)
	die.name = "OwnDie"
	return die


## 효과와, 버리기·해제·건네기 버튼.
func _item_effect(kind: String, index: int, slot: int, item: Dictionary, owner_index: int) -> Control:
	var column: VBoxContainer = UiType.column([], 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var effect: Control = ItemComparison.effect_block(_loot, item, [] as Array[CombatUnit],
		ItemComparison.Detail.OPEN if _open else ItemComparison.Detail.FOLDED)
	effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(effect)
	effect.visible = true
	var foot: HBoxContainer = UiType.row([], 6)
	column.add_child(foot)
	var fold: Node = effect.find_child(ItemComparison.FOLD, true, false)
	if fold != null:
		fold.reparent(foot)
	if not _picked:
		foot.add_child(_how_to_pick())
		return column
	foot.alignment = BoxContainer.ALIGNMENT_END
	if fold != null:
		(fold as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	match kind:
		"bag":
			var discard: Button = _act(foot, tr("버리기"), "DiscardItem")
			UiFrames.paint_button(discard, "button_danger", 6)
			discard.tooltip_text = tr("되돌릴 수 없음")
			discard.pressed.connect(func() -> void: _screen.request_discard(index))
		"potion":
			for target: int in range(_party.size()):
				if target != owner_index:
					_add_transfer(foot, owner_index, slot, target)
		"armor":
			var unequip: Button = _act(foot, tr("가방으로 해제"), "UnequipArmor%d" % owner_index)
			unequip.tooltip_text = _loot.armor_unequip_blocker(_party[owner_index])
			unequip.disabled = not unequip.tooltip_text.is_empty()
			unequip.pressed.connect(func() -> void: _screen.unequip_armor(owner_index))
		"weapon":
			# 방어구에는 있는 버튼이 말없이 빠지지 않게, 끈 채로 두고 까닭은 가리킬 때 보인다.
			var fixed: Button = _act(foot, tr("가방으로 해제"), "UnequipWeapon%d" % owner_index)
			fixed.tooltip_text = tr("무기는 해제 불가")
			fixed.disabled = true
	return column


## 물약을 다른 캐릭터에게 넘기는 버튼과 받는 쪽 물약 칸 수.
func _add_transfer(parent: Node, source: int, slot: int, target: int) -> void:
	var room: Label = UiType.body(tr("물약 %d/%d") % [_party[target].potions.size(), _loot.potion_limit()])
	room.add_theme_color_override("font_color", UiType.DIM_COLOR)
	parent.add_child(room)
	var button: Button = _act(parent, tr("%s에게 건네기") % _party[target].get_short_name(), "TransferSlot%d_%dTo%d" % [source, slot, target])
	button.tooltip_text = tr("받는 캐릭터의 물약 칸이 가득 참") if _party[target].potions.size() >= _loot.potion_limit() else ""
	button.disabled = not button.tooltip_text.is_empty()
	button.pressed.connect(func() -> void: _screen.transfer_potion(source, target, slot))


## 능력치 하나의 지금 주사위와, 강화하면 될 주사위마다 바뀌는 값.
func show_ability(ability: CombatUnit.Ability) -> void:
	var unit: CombatUnit = _screen.shown_unit()
	var growth: CombatGrowth = unit.growth
	var choices: Array[CombatGrowth.DieChoice] = growth.die_choices(ability)
	root.add_child(_picture(CombatUnit.ability_icon(ability), false))
	var now: Array[DieFact] = _die_facts(unit, ability, growth.sides(ability), growth.absolutes(ability), unit.get_max_hit_points(), unit.get_armor_class())
	var title: HBoxContainer = UiType.row([_title(CombatUnit.ability_name(ability), CombatUnit.ability_text_color(ability))], 6)
	_add_die(title, growth.sides(ability), growth.absolutes(ability))
	var grid: GridContainer = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	for fact: DieFact in now:
		grid.add_child(_line_label(UiType.body(fact.label), UiType.DIM_COLOR))
		grid.add_child(_line_label(UiType.body(fact.text), UiType.TEXT_COLOR))
	var facts: VBoxContainer = UiType.column([title, grid], 1)
	facts.custom_minimum_size.x = FACT_WIDTH
	root.add_child(facts)
	for index: int in range(choices.size()):
		_divide()
		root.add_child(_die_choice(unit, ability, choices[index], index, now))
	if choices.is_empty():
		_divide()
		var full: Label = UiType.body(tr("강화 완료"))
		full.name = "FullyGrown"
		full.add_theme_color_override("font_color", UiType.LIT_COLOR)
		full.custom_minimum_size.x = CHOICE_WIDTH
		full.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		root.add_child(full)
	_divide()
	root.add_child(_uses(unit, ability))


## 주사위로 정해지는 값 하나. rank는 클수록 좋은 값이라 강화가 나아지게 하는지 가른다.
class DieFact extends RefCounted:
	var label: String
	var text: String
	var rank: float

	func _init(fact_label: String, fact_text: String, fact_rank: float) -> void:
		label = fact_label
		text = fact_text
		rank = fact_rank


## 눈, 절대성공, 절대실패에 건강은 최대 HP, 민첩은 AC를 더한다. 네 줄은 들어가지 않아 넘치면 절대실패를 뺀다.
func _die_facts(unit: CombatUnit, ability: CombatUnit.Ability, sides: int, absolutes: int, hit_points: int, armor_class: int) -> Array[DieFact]:
	var facts: Array[DieFact] = [DieFact.new(tr("눈"), "%d~%d" % [CombatChecks.step(sides), CombatChecks.highest_value(sides)], sides)]
	if unit.get_ability_sides(ability) >= CombatGrowth.ABSOLUTE_DIE:
		facts.append(DieFact.new(tr("절대성공"), "–" if absolutes == 0 else "%d%%" % roundi(100.0 * absolutes / sides), float(absolutes) / sides))
	var failure: DieFact = DieFact.new(tr("절대실패"), "%d%%" % roundi(100.0 / sides), -1.0 / sides)
	facts.append(failure)
	if ability == CombatUnit.Ability.HEALTH:
		facts.append(DieFact.new(tr("최대 HP"), str(hit_points), hit_points))
	elif ability == CombatUnit.Ability.AGILITY:
		facts.append(DieFact.new("AC", str(armor_class), armor_class))
	if facts.size() > 3:
		facts.erase(failure)
	return facts


func _die_choice(unit: CombatUnit, ability: CombatUnit.Ability, choice: CombatGrowth.DieChoice, index: int, now: Array[DieFact]) -> Control:
	var after: Vector2i = unit.preview_die(ability, index)
	var facts: Array[DieFact] = _die_facts(unit, ability, choice.sides, choice.absolutes, after.x, after.y)
	var arrow: UiType.Glyph = UiType.Glyph.new("then", UiType.DIM_COLOR)
	var top: HBoxContainer = UiType.row([arrow], 8)
	_add_die(top, choice.sides, choice.absolutes)
	var column: VBoxContainer = UiType.column([top], 1)
	column.name = "Choice%d" % index
	column.custom_minimum_size.x = CHOICE_WIDTH
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var values: VBoxContainer = UiType.column([], 0)
	values.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for line: int in range(facts.size()):
		values.add_child(_indented(_line_label(UiType.value(facts[line].text), ItemComparison.BETTER_COLOR if facts[line].rank > now[line].rank else UiType.TEXT_COLOR)))
	column.add_child(values)
	if not _picked:
		if index == 0:
			column.add_child(_how_to_pick())
		return column
	var grows: bool = choice.sides != unit.get_ability_sides(ability)
	var button: Button = _act(column, _upgrade_name(choice.sides) if grows else tr("절대성공 추가"), "UpgradeDie%d" % index)
	button.tooltip_text = tr("남은 주사위 강화 없음") if unit.growth.die_upgrades <= 0 else ""
	button.disabled = not button.tooltip_text.is_empty()
	button.pressed.connect(func() -> void: _screen.upgrade_die(ability, index))
	return column


## 숫자마다 뒤에 오는 조사가 달라 통째로 적는다.
func _upgrade_name(sides: int) -> String:
	match sides:
		6:
			return tr("d6으로 강화")
		8:
			return tr("d8로 강화")
		10:
			return tr("d10으로 강화")
		12:
			return tr("d12로 강화")
	return tr("d20으로 강화")


func _add_die(parent: Node, sides: int, absolutes: int) -> void:
	parent.add_child(UiType.icon(DiceArt.badge(sides), DiceArt.BADGE_SIDE))
	for face: int in range(absolutes):
		parent.add_child(UiType.Glyph.new("die_success", STAR_COLOR))


## 이 능력치를 굴리는 기본 공격과 스킬. 되돌릴 수 없는 강화라 고르기 전에 보인다. 아직 배우지 않은 것은 흐리다.
func _uses(unit: CombatUnit, ability: CombatUnit.Ability) -> Control:
	var column: VBoxContainer = UiType.column([], 0)
	column.name = "Uses"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading: Label = UiType.body(tr("쓰는 곳"))
	heading.add_theme_color_override("font_color", UiType.DIM_COLOR)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.custom_minimum_size.y = ItemComparison.FACE_SIDE
	column.add_child(UiType.row([heading, _fold_key()], 4))
	if _open:
		for line: String in CombatSkillGuide.ability_uses(unit, ability):
			var text: Label = UiType.wrapped(UiType.note(line))
			text.add_theme_color_override("font_color", UiType.DIM_COLOR)
			column.add_child(text)
		return column
	var skills: Array[String] = CombatSkillGuide.growth_uses(unit, ability)
	if skills.is_empty():
		var none: Label = UiType.body(tr("내성굴림"))
		column.add_child(none)
		return column
	var grid: HFlowContainer = HFlowContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	var names: Dictionary[String, String] = {}
	var longest: float = 0.0
	for skill: String in skills:
		names[skill] = tr("기본 공격") if skill == CombatActionRules.basic_attack(unit) else CombatActionRules.skill_name(skill, unit.growth)
		longest = maxf(longest, _width(names[skill]))
	# 영어처럼 이름이 길어 한 줄에 하나만 서면 작은 글자로 줄을 낮춘다.
	var small: bool = longest > USE_NAME_ROOM and skills.size() > USE_LINES
	for skill: String in skills:
		var known: bool = unit.growth.knows(skill)
		var basic: bool = skill == CombatActionRules.basic_attack(unit)
		var picture: TextureRect = UiType.icon(CombatActionRules.icon_of(skill, unit) if basic else CombatActionRules.skill_icon_of(skill, unit.growth.is_upgraded(skill)), 12)
		picture.self_modulate = Color.WHITE if known else UNKNOWN_TINT
		var label: Label = UiType.note(names[skill]) if small else UiType.body(names[skill])
		label.add_theme_color_override("font_color", UiType.TEXT_COLOR if known else UiType.DIM_COLOR)
		grid.add_child(UiType.row([picture, label], 4))
	column.add_child(grid)
	return column


## 스킬 하나. 왼쪽은 전투와 같은 설명, 오른쪽은 절대성공 보너스와 강화하면 달라지는 점, 배우기나 강화 버튼이다.
func show_skill(skill: String) -> void:
	var unit: CombatUnit = _screen.shown_unit()
	var growth: CombatGrowth = unit.growth
	var tree: CombatSkillTree = growth.tree()
	var left: ScrollContainer = ScrollContainer.new()
	left.name = "SkillWords"
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.custom_minimum_size.x = SKILL_WIDTH
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_skill_words(skill, unit) if growth.is_ready(skill) else _coming(skill, tree.coming_skill(skill)))
	root.add_child(left)
	_divide()
	var right: VBoxContainer = UiType.column([], 2)
	right.name = "Growth"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(right)
	var lines: GridContainer = GridContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.columns = 3
	lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("h_separation", 5)
	lines.add_theme_constant_override("v_separation", 3)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top: HBoxContainer = UiType.row([lines], 6)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(top)
	if growth.is_ready(skill):
		var fold: HBoxContainer = _fold_key()
		fold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top.add_child(fold)
	var upgradable: bool = skill in tree.ready_upgrades
	var upgrade_title: String = tr("강화 완료") if growth.is_upgraded(skill) else tr("스킬 강화")
	var upgrade: String = tree.upgrade_text(skill, unit) if upgradable else tr("준비 중")
	var bonus: String = CombatActionRules.absolute_bonus_text(unit, skill)
	# 두 줄이 함께 서는데 영어처럼 길어 접히면 버튼이 밀려나므로 작은 글자로 줄을 낮춘다.
	var small: bool = not bonus.is_empty() and growth.is_ready(skill) and (maxf(_width(tr("절대성공")), _width(upgrade_title))
		+ maxf(_width(bonus), _width(upgrade)) > GROWTH_ROOM)
	if not bonus.is_empty():
		_growth_line(lines, UiType.Glyph.new("die_success", STAR_COLOR), tr("절대성공"), bonus, true, small)
	var spark: CombatEnhanceBadge = CombatEnhanceBadge.new()
	spark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if growth.is_ready(skill):
		_growth_line(lines, spark, upgrade_title, upgrade, upgradable, small)
	else:
		spark.free()
	if not _open and growth.is_ready(skill):
		_add_warnings(right, skill, unit)
	var foot: HBoxContainer = UiType.row([], 8)
	foot.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(foot)
	var known: bool = growth.knows(skill)
	var blocker: CombatGrowth.Blocker = growth.upgrade_blocker(skill) if known else growth.learn_blocker(skill)
	# 아직 만들지 않았거나 이미 끝낸 것은 위의 글이 알린다.
	if blocker in [CombatGrowth.Blocker.DONE, CombatGrowth.Blocker.COMING]:
		return
	if not _picked:
		foot.add_child(_how_to_pick())
		return
	var reason: String = _spend_blocker(growth, skill, blocker)
	if not reason.is_empty():
		var why: Label = UiType.body("! " + reason)
		why.name = "SpendBlocker"
		why.add_theme_color_override("font_color", UiType.BAD_COLOR)
		foot.add_child(why)
	var button: Button = _act(foot, tr("강화하기") if known else tr("배우기"), "SpendPoint")
	button.custom_minimum_size.x = SPEND_WIDTH
	button.disabled = not reason.is_empty()
	button.tooltip_text = reason
	button.pressed.connect(func() -> void: _screen.spend_point(skill))


## 되돌릴 수 없는 배우기를 누르기 전에 아군 피해와 집중의 대가가 보이게 버튼 위에 적는다. 펼치면 왼쪽의 규칙에 있다.
func _add_warnings(parent: Control, skill: String, unit: CombatUnit) -> void:
	var warnings: Array[String] = []
	if CombatSkillGuide.WARNINGS.has(skill):
		warnings.append(CombatSkillGuide.WARNINGS[skill])
	if skill in CombatActionRules.CONCENTRATION_TURNS:
		warnings.append(CombatSkillGuide.concentration_warning(unit, skill, false))
	for index: int in range(warnings.size()):
		var line: Label = UiType.wrapped(UiType.note("! " + warnings[index]))
		line.name = "Warning%d" % index
		line.add_theme_color_override("font_color", CombatSkillCard.WARNING_COLOR)
		parent.add_child(line)


## 전투와 같은 이름, 비용, 효과, 수치. 효과가 닿는 칸은 이름 오른쪽에 그림으로 보인다.
func _skill_words(skill: String, unit: CombatUnit) -> Control:
	var card: CombatSkillCard = CombatSkillCard.new(skill, unit, _open, SKILL_WIDTH - SCROLL_WIDTH)
	card.compact = true
	card.add_theme_constant_override("separation", 0)
	return card


func _spend_blocker(growth: CombatGrowth, skill: String, blocker: CombatGrowth.Blocker) -> String:
	match blocker:
		CombatGrowth.Blocker.PARENT:
			return tr("%s 먼저") % CombatActionRules.skill_name(growth.missing_parent(skill), growth)
		CombatGrowth.Blocker.FULL:
			return tr("스킬은 %d개까지") % CombatGrowth.SKILL_LIMIT
		CombatGrowth.Blocker.POINT:
			return tr("스킬 포인트 없음")
	return ""


func _growth_line(grid: GridContainer, mark: Control, title: String, text: String, lit: bool, small: bool) -> void:
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(mark)
	var name_label: Label = UiType.note(title) if small else UiType.body(title)
	name_label.add_theme_color_override("font_color", UiType.LIT_COLOR)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_child(name_label)
	var body: Label = UiType.wrapped(UiType.note(text) if small else UiType.body(text))
	body.add_theme_color_override("font_color", UiType.TEXT_COLOR if lit else UiType.DIM_COLOR)
	grid.add_child(body)


## 본문 글자로 한 줄에 적었을 때의 폭.
func _width(text: String) -> float:
	return CombatSkillCard.UI_THEME.default_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x


## 아직 전투에 없는 스킬의 이름과 한 줄 소개.
func _coming(skill: String, words: PackedStringArray) -> Control:
	var icon: TextureRect = _picture(CombatActionRules.skill_icon_of(skill), false)
	icon.self_modulate = UNKNOWN_TINT
	var state: Label = UiType.body(tr("준비 중"))
	state.add_theme_color_override("font_color", UiType.DIM_COLOR)
	var texts: VBoxContainer = UiType.column([UiType.row([_title(words[0]), state], 8), UiType.wrapped(UiType.body(words[1]))], 2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line: HBoxContainer = UiType.row([icon, texts], 8)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


func _picture(texture: Texture2D, spent: bool) -> TextureRect:
	var icon: TextureRect = UiType.icon(texture, ICON_WIDTH)
	icon.name = "DetailIcon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if spent:
		icon.modulate = ItemCell.USED_ICON_TINT
	return icon


func _title(text: String, color: Color = UiType.HEADING_BAR_COLOR) -> Label:
	var label: Label = UiType.as_subject(UiType.subject(text), color)
	label.custom_minimum_size.y = ItemComparison.FACE_SIDE
	return label


func _line_label(label: Label, color: Color) -> Label:
	label.custom_minimum_size.y = ROW_HEIGHT
	label.add_theme_color_override("font_color", color)
	return label


## 얼굴이나 화살표 아래에 이름과 같은 자리에서 시작하는 줄.
func _indented(label: Label) -> Control:
	var gap: Control = Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.x = ItemComparison.FACE_SIDE
	return UiType.row([gap, label], 5)


func _divide() -> void:
	var line: ColorRect = ColorRect.new()
	line.color = UiType.LINE_COLOR
	line.custom_minimum_size.x = 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(line)


func _act(parent: Node, text: String, node_name: String) -> Button:
	var button: Button = _screen.add_button(parent, text, node_name)
	button.size_flags_vertical = Control.SIZE_SHRINK_END
	button.custom_minimum_size.y = BUTTON_HEIGHT
	actions.append(button)
	return button


## 고르면 나오는 버튼 자리에 두는, 고르는 법.
func _how_to_pick() -> Control:
	var how: Label = UiType.body(tr("선택"))
	how.add_theme_color_override("font_color", UiType.DIM_COLOR)
	return UiType.row([UiType.Glyph.new("mouse_left"), how], 5)


func _fold_key() -> HBoxContainer:
	var act: Label = UiType.note(tr("접기") if _open else tr("자세히"))
	act.add_theme_color_override("font_color", UiType.DIM_COLOR)
	var key: HBoxContainer = UiType.row([UiType.keycap("F"), act], 4)
	key.name = ItemComparison.FOLD
	return key
