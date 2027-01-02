class_name CombatSkillCard
extends VBoxContainer
## 스킬 설명 창의 내용. 접으면 이름·비용·핵심 효과 한 줄·수치·효과 모양만, 펼치면 조건과 예외까지 보인다.
## 용어 풀이는 전투의 고정한 창(pinned)에서는 밑줄 친 용어에 올릴 때 뜨고, 도움말에서는 규칙 아래에 적는다.
## 글과 수치는 CombatSkillGuide와 CombatActionRules에서 온다. HoverTooltip이 창 테두리와 자리를 맡는다.
## 트리에 들어가는 순간 room 폭에 맞춰 만들므로 그 프레임에 최종 크기를 잴 수 있다.

## 고정한 창의 `닫기`를 눌렀을 때.
signal close_pressed
## 고정한 창의 밑줄 친 용어에 마우스가 오르고 떠날 때. rect는 그 용어의 화면 자리다.
signal term_entered(term: String, rect: Rect2)
signal term_exited

## 트리에 넣기 전에 글 폭을 재므로 글마다 테마를 직접 준다.
const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
## 핵심 수치의 굵은 글꼴.
const BOLD_FONT: Font = preload("res://scenes/ui/fonts/value_font.tres")
const NOTE_FONT: Font = preload("res://scenes/ui/fonts/Galmuri9.ttf")
const NOTE_SIZE: int = 10
## compact의 접힌 설명이 스크롤 없이 들어가는 높이. 영어처럼 길어 넘치면 수치 줄을 보조 글로 낮춘다.
const COMPACT_HEIGHT: float = 110.0
## 수치와 규칙의 크기. 이름은 테마의 HeadingLabel(15), 용어 풀이와 안내는 NoteLabel(10)이다(DESIGN.md 「글자의 위계」).
const FONT_SIZE: int = 12
const KEYCAP_SIZE: int = 8
const FACT_ICON_SIZE: float = 12.0
const FACT_GAP: int = 10
const NAME_COLOR: Color = Color("e5a952")
const VALUE_COLOR: Color = Color.WHITE
const INTRO_COLOR: Color = Color("f2e9d8")
const LABEL_COLOR: Color = Color("9aa3b2")
const RULE_COLOR: Color = Color("d4cbbb")
const TERM_COLOR: Color = Color("9ef0e6")
const WARNING_COLOR: Color = Color("ffb454")
const REASON_COLOR: Color = Color("ffb3ab")
const MOVEMENT_COLOR: Color = Color("5cc8ff")
const LINE_COLOR: Color = Color("3a4354")
const ICON_FRAME_MARGIN: float = 2.0
## 이름이 창 위 테두리에 붙어 보이지 않게 두는 틈.
const NAME_TOP_GAP: float = 3.0
## 여닫는 키의 이름표. 컨트롤러는 위쪽 버튼(Y·△)이다.
const TOGGLE_KEY_LABEL: String = "F"
## 규칙 한 줄이 표의 한 행이라는 표시. 첫 행은 머리글이다.
const TABLE_MARK: String = " | "
## `조건: 결과` 줄에서 조건이 차지하는 가장 넓은 몫과 결과까지의 틈.
const MAX_CONDITION_SHARE: float = 0.45
const CONDITION_GAP: int = 6

## 키보드로 고른 용어의 바탕.
const MARK_OPEN: String = "[bgcolor=#533d29]"
const MARK_CLOSE: String = "[/bgcolor]"

static var _url: RegEx = RegEx.create_from_string("\\[url=(\\d+)\\]")
static var _tags: RegEx = RegEx.create_from_string("\\[[^\\]]*\\]")
static var _images: RegEx = RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")

var _actor: CombatUnit
var _skill: String
var _reason: String
var _units: Array[CombatUnit]
var _reach_note: String
var _expanded: bool
## 참이면 CombatPinnedCard에 고정한 내용이다. 트리에 넣기 전에 정한다.
var pinned: bool = false
## 참이면 고정한 창의 끝에 용어를 고르는 키를 적는다. 마우스로 연 창에는 적지 않는다.
var keyboard: bool = false
## 참이면 정비의 아래 칸처럼 낮은 자리에 맞춰 비용을 이름 옆에, 효과가 닿는 칸을 오른쪽 위에 두고 움직이는 그림과 여닫는 키를 뺀다. 트리에 넣기 전에 정한다.
var compact: bool = false
## 정비에서 펼쳤을 때 이름과 수치, 규칙, 용어 풀이를 두 칸에 나눠 놓는다. 트리에 넣기 전에 정한다.
enum Part { ALL, SUMMARY, RULES, TERMS }
var part: Part = Part.ALL
var _room: float
## 참이면 수치 줄을 보조 글로 적는다.
var _small_facts: bool = false
## 비용 줄의 자원 이름. 줄이 넘치면 모두 빼고 기호만 남긴다.
var _resource_names: Array[Label] = []


## reason은 지금 쓸 수 없는 이유, reach_note는 맵에 함께 보이는 외곽선의 뜻이다.
func _init(skill: String, actor: CombatUnit, expanded: bool, room: float, reason: String = "", units: Array[CombatUnit] = [],
		reach_note: String = "") -> void:
	_skill = skill
	_actor = actor
	_expanded = expanded
	_room = room
	_reason = reason
	_units = units
	_reach_note = reach_note
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	custom_minimum_size.x = room


func _ready() -> void:
	if part == Part.RULES:
		_build_rules()
		return
	if part == Part.TERMS:
		_build_terms()
		return
	_build_header()
	if not _reason.is_empty():
		_build_reason()
	# 근접 기본 공격은 기회 공격과 같은 주변 8칸에 닿는다.
	var shape: CombatSkillGuide.Shape = CombatSkillGuide.shape("opportunity" if _skill == "attack" and _actor.get_attack_range() == 1 else _skill, _actor)
	var picture: Control = null
	if compact:
		_build_compact_top(ShapeView.new(shape) if shape != null else null)
	elif _skill in CombatSkillMotion.SKILLS:
		picture = CombatSkillMotion.new(_skill, _actor)
	elif shape != null:
		picture = ShapeView.new(shape)
	var intro: String = CombatSkillGuide.intro(_skill, _actor)
	if not intro.is_empty() and not compact:
		if picture != null and _shown_facts().is_empty():
			# 수치가 없으면 그림을 핵심 효과 옆에 둔다.
			var beside: HBoxContainer = _row(6)
			add_child(beside)
			var text: RichTextLabel = _paragraph(intro, INTRO_COLOR, _room - picture.custom_minimum_size.x - 6.0)
			text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			beside.add_child(text)
			beside.add_child(picture)
		else:
			add_child(_paragraph(intro, INTRO_COLOR, _room))
	_build_facts(picture)
	if part == Part.SUMMARY:
		return
	if _expanded:
		_build_rules()
		_build_reach_note()
		return
	if compact:
		if get_combined_minimum_size().y > COMPACT_HEIGHT and not _shown_facts().is_empty():
			get_child(-1).free()
			_small_facts = true
			_build_facts(null)
		# 정비는 경고를 배우기 버튼이 있는 오른쪽 칸에 적는다(CombatPreparationDetail).
		return
	if CombatSkillGuide.WARNINGS.has(_skill):
		add_child(_label("! " + CombatSkillGuide.WARNINGS[_skill], WARNING_COLOR))
	if _skill in CombatActionRules.CONCENTRATION_TURNS:
		for line: String in CombatSkillGuide.concentration_warning(_actor, _skill).split("\n"):
			add_child(_paragraph("! " + line, WARNING_COLOR, _room))
	_build_reach_note()


## 그림 옆에 이름과 핵심 효과를 두 줄로 쌓고 오른쪽 끝에 닿는 칸을 둔다. 아래의 수치 줄은 폭을 모두 쓴다.
func _build_compact_top(picture: ShapeView) -> void:
	var header: HBoxContainer = get_child(0) as HBoxContainer
	var words: VBoxContainer = header.get_child(-1) as VBoxContainer
	var width: float = _room
	for piece: Node in header.get_children():
		if piece != words:
			width -= (piece as Control).get_combined_minimum_size().x + 5.0
	if picture != null:
		width -= picture.custom_minimum_size.x + 5.0
		header.add_child(picture)
	if header.get_combined_minimum_size().x > _room:
		for resource: Label in _resource_names:
			resource.free()
	_resource_names.clear()
	if picture != null and header.get_combined_minimum_size().x > _room:
		# 좁은 칸에서 이름과 비용이 길면(영어) 그림을 뺀다. 접으면 다시 보인다.
		width += picture.custom_minimum_size.x + 5.0
		picture.free()
	var intro: String = CombatSkillGuide.intro(_skill, _actor)
	if not intro.is_empty():
		words.add_child(_paragraph(intro, INTRO_COLOR, width))


## 지금 보이는 글. 글 안의 능력치 그림과 어절을 잇는 폭 0 글자는 뺀다. HoverTooltip.shown_text가 쓴다.
func shown_text() -> String:
	var lines: PackedStringArray = []
	for node: Node in find_children("*", "", true, false):
		if node is not RichTextLabel and node is not Label:
			continue
		# 여러 칸으로 나눈 규칙은 한 칸만 규칙 전체를 갖고 나머지는 비어 있다.
		var line: String = node.get_meta(&"plain_text") as String if node.has_meta(&"plain_text") else (node as Label).text
		if not line.is_empty():
			lines.append(line)
	return "\n".join(lines)


func _build_reach_note() -> void:
	if not _reach_note.is_empty():
		add_child(_note(_reach_note))


func _is_passive() -> bool:
	return _skill in CombatActionRules.PASSIVES


func _build_header() -> void:
	var header: HBoxContainer = _row(5)
	add_child(header)
	var icon: Texture2D = CombatActionRules.passive_icon_of(_skill) if _is_passive() else CombatActionRules.icon_of(_skill, _actor)
	if icon != null:
		var frame: PanelContainer = PanelContainer.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		frame.add_theme_stylebox_override("panel",
			UiFrames.box("slot" if _reason.is_empty() else "slot_idle", ICON_FRAME_MARGIN, ICON_FRAME_MARGIN))
		var picture: TextureRect = _picture(icon, CombatActionRules.ICON_SIZE)
		if not _reason.is_empty():
			picture.modulate = Color("8a939b")
		frame.add_child(picture)
		header.add_child(frame)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(column)
	var top_gap: Control = Control.new()
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_gap.custom_minimum_size.y = NAME_TOP_GAP
	column.add_child(top_gap)
	var title: String = CombatActionRules.skill_name(_skill, _actor.growth)
	var title_label: Label = _label(title, NAME_COLOR)
	title_label.theme_type_variation = &"HeadingLabel"
	title_label.remove_theme_font_size_override("font_size")
	var top: HBoxContainer = _row(3)
	column.add_child(top)
	top.add_child(title_label)
	if compact:
		var beside: HBoxContainer = _row(3)
		_build_cost(beside)
		top.add_theme_constant_override("separation", 8)
		top.add_child(beside)
		return
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var toggle: HBoxContainer = _row(3)
	top.add_child(toggle)
	if pinned:
		toggle.add_child(PinMark.new())
		_make_close_button(toggle)
	toggle.add_child(keycap(TOGGLE_KEY_LABEL))
	var hint: Label = _label(tr("닫기") if pinned else tr("접기") if _expanded else tr("자세히"), LABEL_COLOR)
	hint.theme_type_variation = &"NoteLabel"
	hint.remove_theme_font_size_override("font_size")
	toggle.add_child(hint)
	var cost: HBoxContainer = _row(3)
	column.add_child(cost)
	_build_cost(cost)
	# 이름이나 비용과 횟수가 길어도(영어) 창이 넓어지지 않게 한다. 자원 이름은 하나만 남으면 비용을 잘못 읽으므로 함께 뺀다.
	if header.get_combined_minimum_size().x > _room:
		hint.free()
	if header.get_combined_minimum_size().x > _room:
		for resource: Label in _resource_names:
			resource.free()
	_resource_names.clear()


## 키보드 없이 마우스만 쓰는 사람도 고정을 풀 수 있게 `F 닫기`를 누를 수 있다.
func _make_close_button(row: HBoxContainer) -> void:
	row.name = "Close"
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			row.accept_event()
			close_pressed.emit())
	row.mouse_entered.connect(func() -> void: row.modulate = Color(1.3, 1.3, 1.3))
	row.mouse_exited.connect(func() -> void: row.modulate = Color.WHITE)


func _build_cost(row: HBoxContainer) -> void:
	if _is_passive():
		row.add_child(_label(tr("패시브"), LABEL_COLOR))
		return
	var marks: Array[int] = CombatActionRules.cost_marks(_skill)
	# 함께 적을 것이 많으면 한 줄에 들도록 짧게 적는다.
	var movement: String = {CombatActionRules.ExtraCost.MOVEMENT: "1",
		CombatActionRules.ExtraCost.JUMP_MOVEMENT: tr("칸 수만큼")}.get(
			CombatActionRules.EXTRA_COSTS.get(_skill, CombatActionRules.ExtraCost.NONE), "")
	var uses: String = _uses_text()
	var crowded: bool = marks.size() > 1 or not movement.is_empty() and not uses.is_empty()
	var names: Array[String] = [tr("행동"), tr("보조") if crowded else tr("보조 행동"), tr("반응")]
	for mark: int in marks:
		row.add_child(CostSymbol.new(mark))
		var resource: Label = _label(names[mark], CombatTurnHud.RESOURCE_COLORS[mark])
		row.add_child(resource)
		_resource_names.append(resource)
	if not movement.is_empty():
		row.add_child(_picture(load(CombatSkillGuide.FACT_ICONS["movement"]) as Texture2D, FACT_ICON_SIZE))
		row.add_child(_label(movement, MOVEMENT_COLOR))
	if not uses.is_empty():
		var empty: bool = CombatActionRules.uses_left(_actor, _skill) == 0
		var tone: Color = CombatActionRules.BAD_COLOR if empty else INTRO_COLOR
		if CombatActionRules.spends_slot(_actor, _skill) and not empty:
			tone = CombatTurnHud.SPELL_SLOT_COLOR
		row.add_child(_label(" " + uses, tone))


## 남은 횟수와 전체 횟수. 물약 개수는 칸의 숫자 배지가 보인다.
func _uses_text() -> String:
	if _skill in CombatActionRules.SPELL_SLOT_ACTIONS and not CombatActionRules.spends_slot(_actor, _skill):
		return tr("이번에는 슬롯 소모 없음")
	if _skill in CombatActionRules.SPELL_SLOT_ACTIONS:
		return "%s %s" % [CombatTurnHud.SPELL_SLOT_SYMBOL,
			tr("슬롯 1 (%d/%d)") % [_actor.spell_slots, CombatActionRules.SPELL_SLOTS]]
	var per_combat: bool = _skill in CombatActionRules.USES_PER_COMBAT
	if not per_combat and _skill not in CombatActionRules.USES_PER_ACT:
		return ""
	var amount: String = "%d/%d" % [CombatActionRules.uses_left(_actor, _skill), CombatActionRules.full_uses(_actor.growth, _skill)]
	return (tr("전투마다 %s") if per_combat else tr("막마다 %s")) % amount


func _build_reason() -> void:
	var strip: PanelContainer = PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("4a1d24")
	style.border_color = Color("be5a64")
	style.border_width_left = 2
	style.content_margin_left = 6.0
	style.content_margin_right = 4.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	strip.add_theme_stylebox_override("panel", style)
	strip.add_child(_paragraph(tr("지금 사용 불가: %s") % _reason, REASON_COLOR, _room - 10.0))
	add_child(strip)
	if not _expanded:
		# 짧은 설명에는 밑줄과 풀이가 없으므로, 이유에 나온 용어(집중)는 바로 아래에서 푼다.
		for term: String in CombatSkillGuide.terms_in(_reason):
			add_child(_note("%s %s" % [term, CombatSkillGuide.TERMS[term]]))


func _shown_facts() -> Array[CombatSkillGuide.Fact]:
	return CombatSkillGuide.facts(_actor, _skill, _units).filter(func(fact: CombatSkillGuide.Fact) -> bool:
		return not (fact.full if _expanded else fact.value).is_empty())


## 수치를 폭에 맞춰 여러 줄로 놓는다. 효과 그림(모양 또는 움직이는 그림)이 있으면 오른쪽에 둔다. 수치가 없는 패시브는 아무것도 놓지 않는다.
func _build_facts(picture: Control) -> void:
	var facts: Array[CombatSkillGuide.Fact] = _shown_facts()
	if facts.is_empty():
		return
	var both: HBoxContainer = _row(6)
	add_child(both)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 1)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	both.add_child(lines)
	var width: float = _room
	if picture != null:
		both.add_child(picture)
		width -= picture.custom_minimum_size.x + 6.0
	var line: HBoxContainer = null
	var used: float = 0.0
	for fact: CombatSkillGuide.Fact in facts:
		var entry: HBoxContainer = _row(3)
		if line == null:
			line = _row(FACT_GAP)
			lines.add_child(line)
		line.add_child(entry)
		_fill_fact(entry, fact, fact.full if _expanded else fact.value, width)
		var needed: float = entry.get_combined_minimum_size().x
		if used > 0.0 and used + FACT_GAP + needed > width:
			line = _row(FACT_GAP)
			lines.add_child(line)
			entry.reparent(line, false)
			used = 0.0
		used += needed + (FACT_GAP if used > 0.0 else 0.0)


func _fill_fact(entry: HBoxContainer, fact: CombatSkillGuide.Fact, value: String, width: float) -> void:
	if not fact.icon.is_empty():
		var picture: TextureRect = _picture(load(CombatSkillGuide.FACT_ICONS[fact.icon]) as Texture2D, FACT_ICON_SIZE)
		picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		entry.add_child(picture)
	var label: Label = _label(fact.label, LABEL_COLOR, NOTE_SIZE if _small_facts else FONT_SIZE)
	if _small_facts:
		label.add_theme_font_override("font", NOTE_FONT)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	entry.add_child(label)
	var room: float = width - entry.get_combined_minimum_size().x - 3.0
	var text: RichTextLabel = _paragraph(value, VALUE_COLOR, room, true, true)
	entry.add_child(text)
	# 남는 폭보다 짧은 값은 글 폭만큼만 차지해 다음 수치가 옆에 붙는다.
	var natural: float = ceilf(float(text.get_content_width()))
	if text.get_line_count() == 1 and natural < room:
		text.custom_minimum_size.x = natural + 1.0
		text.size.x = natural + 1.0


## 펼친 설명: 구분선, 규칙 문장, 용어 풀이.
func _build_rules() -> void:
	# 정비는 강화와 절대성공을 오른쪽 칸에 적는다(CombatPreparationDetail).
	var rules: PackedStringArray = CombatSkillGuide.rules(_actor, _skill, not compact)
	if not rules.is_empty() and part != Part.RULES:
		var divider: ColorRect = ColorRect.new()
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		divider.color = LINE_COLOR
		divider.custom_minimum_size.y = 1.0
		add_child(divider)
	var list: VBoxContainer = VBoxContainer.new()
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_theme_constant_override("separation", 1)
	add_child(list)
	# 이어진 `조건: 결과` 줄은 조건의 폭을 맞춰 결과가 한 줄로 서게 한다.
	var names: float = 0.0
	for rule: String in rules:
		if ": " in rule and TABLE_MARK not in rule:
			names = maxf(names, UI_THEME.default_font.get_string_size(rule.get_slice(": ", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	names = minf(ceilf(names) + 2.0, _room * MAX_CONDITION_SHARE)
	var table: GridContainer = null
	for rule: String in rules:
		if TABLE_MARK in rule:
			if table == null:
				table = _build_table(rule.count(TABLE_MARK) + 1)
				list.add_child(table)
				_add_table_row(table, rule, true)
			else:
				_add_table_row(table, rule, false)
			continue
		if rule == CombatSkillGuide.WARNINGS.get(_skill, ""):
			list.add_child(_paragraph("! " + rule, WARNING_COLOR, _room, false))
			continue
		if ": " in rule:
			var pair: HBoxContainer = _row(CONDITION_GAP)
			list.add_child(pair)
			var split: int = rule.find(": ")
			var condition: RichTextLabel = _paragraph(rule.left(split), LABEL_COLOR, names)
			condition.set_meta(&"plain_text", "")
			pair.add_child(condition)
			var result: RichTextLabel = _paragraph(rule.substr(split + 2), RULE_COLOR, _room - names - CONDITION_GAP, true, false, true)
			result.set_meta(&"plain_text", rule)
			pair.add_child(result)
			continue
		var row: HBoxContainer = _row(3)
		list.add_child(row)
		var dot: Label = _label("·", NAME_COLOR)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(dot)
		row.add_child(_paragraph(rule, RULE_COLOR, _room - dot.get_combined_minimum_size().x - 3.0, true, false, true))
	if pinned:
		if keyboard and not term_order().is_empty():
			var keys: HBoxContainer = _row(2)
			for key: String in ["↑", "↓"]:
				keys.add_child(keycap(key))
			var help: Label = _label(tr("용어 뜻 보기"), LABEL_COLOR)
			help.theme_type_variation = &"NoteLabel"
			help.remove_theme_font_size_override("font_size")
			keys.add_child(help)
			add_child(keys)
		return
	if part != Part.RULES:
		_build_terms()


func _build_terms() -> void:
	var seen: String = CombatSkillGuide.intro(_skill, _actor) + "\n" + "\n".join(CombatSkillGuide.rules(_actor, _skill, not compact)) + "\n" + _reason
	if not _is_passive():
		for fact: CombatSkillGuide.Fact in CombatSkillGuide.facts(_actor, _skill, _units):
			seen += "\n" + fact.full
	# 용어는 밑줄과 색으로 풀이와 구분되므로 쌍점을 쓰지 않는다.
	var terms: VBoxContainer = VBoxContainer.new()
	terms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	terms.add_theme_constant_override("separation", 1)
	for term: String in CombatSkillGuide.terms_in(seen):
		terms.add_child(_note("%s %s" % [term, CombatSkillGuide.TERMS[term]]))
	if terms.get_child_count() > 0:
		add_child(terms)
	else:
		terms.free()


## 주사위 눈처럼 경우가 셋 이상이고 결과도 여러 가지인 규칙의 표.
func _build_table(columns: int) -> GridContainer:
	var table: GridContainer = GridContainer.new()
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.columns = columns
	table.add_theme_constant_override("h_separation", 4)
	table.add_theme_constant_override("v_separation", 2)
	return table


func _add_table_row(table: GridContainer, rule: String, heading: bool) -> void:
	var cells: PackedStringArray = rule.split(TABLE_MARK)
	for index: int in range(cells.size()):
		if index == 0 and not heading:
			var chip: PanelContainer = keycap(cells[index], FONT_SIZE)
			chip.get_child(0).set_meta(&"plain_text", rule)
			table.add_child(chip)
			continue
		var cell: HBoxContainer = _row(2)
		table.add_child(cell)
		var color: Color = LABEL_COLOR if heading else RULE_COLOR
		if index == 1 and CombatSkillGuide.ELEMENTS.has(cells[index]):
			color = CombatSkillGuide.ELEMENTS[cells[index]]
			cell.add_child(ElementMark.new(color))
		var natural: float = UI_THEME.default_font.get_string_size(cells[index], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var label: RichTextLabel = _paragraph(cells[index], color, ceilf(natural) + 1.0, not heading)
		label.set_meta(&"plain_text", rule if index == 0 else "")
		cell.add_child(label)


static func _row(separation: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	return row


static func _label(text: String, color: Color, font_size: int = FONT_SIZE) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme = UI_THEME
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	return label


static func _picture(texture: Texture2D, side: float) -> TextureRect:
	var picture: TextureRect = TextureRect.new()
	picture.texture = texture
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2(side, side)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.material = preload("res://scenes/combat/art/pixel_art.tres")
	return picture


## width에서 줄바꿈하는 글. 수치 가감 색(#457)과 능력치 아이콘·색(#824)을 입히고, 펼친 설명은 mark_terms가 참이면 용어에 밑줄을 긋는다.
## strong이면 첫 쉼표나 괄호 앞(값)만 굵게 쓴다. 뒤는 조건을 덧붙인 말이다. numbers면 문장 속의 수와 단위를 굵게 쓴다.
func _paragraph(text: String, color: Color, width: float, mark_terms: bool = true, strong: bool = false,
		numbers: bool = false) -> RichTextLabel:
	var painted: String = CombatActionRules.colorize(text)
	if numbers:
		painted = UiType.bold_numbers(painted)
	painted = CombatUnit.decorate_abilities(painted)
	if _expanded and mark_terms:
		var terms: Array[String] = CombatSkillGuide.TERMS.keys()
		for index: int in range(terms.size()):
			var marked: String = "[u][color=#%s]$0[/color][/u]" % TERM_COLOR.to_html(false)
			# 태그에는 번호를 적는다. 용어를 적으면 뒤 용어의 정규식이 태그 속에서도 찾는다.
			painted = CombatSkillGuide.term_pattern(terms[index]).sub(painted, "[url=%d]%s[/url]" % [index, marked] if pinned else marked, true)
	if strong:
		var end: int = painted.length()
		for stop: String in [", ", "("]:
			if stop in painted:
				end = mini(end, painted.find(stop))
		painted = "[b]%s[/b]%s" % [painted.left(end), painted.substr(end)]
	var label: RichTextLabel = RichTextLabel.new()
	label.theme = UI_THEME
	label.bbcode_enabled = true
	label.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	label.add_theme_font_size_override("bold_font_size", FONT_SIZE)
	label.add_theme_font_override("bold_font", BOLD_FONT)
	if _small_facts:
		for style: String in ["normal", "bold"]:
			label.add_theme_font_override(style + "_font", NOTE_FONT)
			label.add_theme_font_size_override(style + "_font_size", NOTE_SIZE)
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.add_theme_color_override("default_color", color)
	# 끝 두 어절을 붙여 외톨이 줄을 막되, 붙인 폭이 칸보다 넓으면 낱말 가운데가 잘리므로 붙이지 않는다.
	var tail: PackedStringArray = text.rsplit(" ", true, 2)
	var tail_text: String = " ".join(tail.slice(maxi(0, tail.size() - 2)))
	label.text = HoverTooltip.join_words(painted,
		BOLD_FONT.get_string_size(tail_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x < width - FACT_ICON_SIZE)
	label.set_meta(&"plain_text", text)
	if "[url=" in label.text:
		# 밑줄은 용어 표시가 이미 긋는다. 휠과 클릭은 창(CombatPinnedCard)에 넘긴다.
		label.meta_underlined = false
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.meta_hover_started.connect(func(index: Variant) -> void:
			term_entered.emit(term_at(int(index)), term_rect(label, int(index), label.get_local_mouse_position())))
		label.meta_hover_ended.connect(func(_index: Variant) -> void: term_exited.emit())
	label.custom_minimum_size.x = width
	# 컨테이너가 배치하기 전에 이 폭에서 높이를 잰다.
	label.size.x = width
	return label


static func term_at(index: int) -> String:
	return CombatSkillGuide.TERMS.keys()[index]


## 밑줄 친 용어의 번호를 위에서부터 한 번씩 늘어놓은 것. 키보드와 컨트롤러가 이 순서로 고른다.
func term_order() -> Array[int]:
	var found: Array[int] = []
	for label: Node in find_children("*", "RichTextLabel", true, false):
		for hit: RegExMatch in _url.search_all((label as RichTextLabel).text):
			if hit.get_string(1).to_int() not in found:
				found.append(hit.get_string(1).to_int())
	return found


## 키보드로 고른 용어의 첫 자리에 바탕을 깔고 그 화면 자리를 돌려준다. index가 -1이면 바탕만 지운다.
func mark_term(index: int) -> Rect2:
	var rect: Rect2 = Rect2()
	for node: Node in find_children("*", "RichTextLabel", true, false):
		var label: RichTextLabel = node
		if MARK_OPEN in label.text:
			label.text = label.text.replace(MARK_OPEN, "").replace(MARK_CLOSE, "")
	if index < 0:
		return rect
	var opening: String = "[url=%d]" % index
	for node: Node in find_children("*", "RichTextLabel", true, false):
		var label: RichTextLabel = node
		var from: int = label.text.find(opening)
		if from < 0:
			continue
		rect = term_rect(label, index)
		var to: int = label.text.find("[/url]", from)
		label.text = label.text.left(from) + opening + MARK_OPEN + label.text.substr(from + opening.length(), to - from - opening.length()) + MARK_CLOSE + label.text.substr(to)
		return rect
	return rect


## 용어의 화면 자리. 같은 용어가 여러 번 나오면 near(label 좌표)에 가장 가까운 것이다.
static func term_rect(label: RichTextLabel, index: int, near: Vector2 = Vector2.ZERO) -> Rect2:
	var best: Rect2 = Rect2()
	var opening: String = "[url=%d]" % index
	var font: Font = label.get_theme_font("normal_font")
	var from: int = label.text.find(opening)
	while from >= 0:
		# 그림은 글자 한 자리로 센다.
		var before: String = _tags.sub(_images.sub(label.text.left(from), "\uFFFC", true), "", true)
		var word: String = _tags.sub(label.text.substr(from, label.text.find("[/url]", from) - from), "", true)
		var line: int = label.get_character_line(before.length())
		var start: String = before.substr(label.get_line_range(line).x)
		var x: float = font.get_string_size(start.replace("\uFFFC", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + start.count("\uFFFC") * FACT_ICON_SIZE
		var rect: Rect2 = Rect2(x, label.get_line_offset(line), font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x, label.get_line_height(line))
		if best.size == Vector2.ZERO or rect.get_center().distance_to(near) < best.get_center().distance_to(near):
			best = rect
		from = label.text.find(opening, from + 1)
	return Rect2(label.global_position + best.position, best.size)


## 용어 풀이와 맵 표시의 뜻처럼, 모를 때만 찾아 읽는 글.
func _note(text: String) -> RichTextLabel:
	var label: RichTextLabel = _paragraph(text, LABEL_COLOR, _room)
	label.theme_type_variation = &"NoteText"
	label.remove_theme_font_size_override("normal_font_size")
	return label


static func keycap(text: String, font_size: int = KEYCAP_SIZE) -> PanelContainer:
	var cap: PanelContainer = PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("2b3444")
	style.border_color = Color("525e75")
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.content_margin_left = 3.0
	style.content_margin_right = 2.0
	style.content_margin_bottom = 1.0
	cap.add_theme_stylebox_override("panel", style)
	var label: Label = _label(text, INTRO_COLOR, font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(label)
	return cap


## 고정한 창의 핀 그림. 금색 테두리와 함께, 마우스를 떼도 남는 창임을 알린다.
class PinMark extends Control:
	const ROWS: Array[String] = ["..###..", "..###..", "..###..", ".#####.", "#######", "...#...", "...#...", "...#..."]

	func _init() -> void:
		custom_minimum_size = Vector2(9, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		for y: int in range(ROWS.size()):
			for x: int in range(7):
				if ROWS[y][x] == "#":
					draw_rect(Rect2(x, y, 1, 1), NAME_COLOR)


## 비용 자원의 7×6 도트 기호. 스킬 독 이름표의 기호와 모양과 색이 같다.
class CostSymbol extends Control:
	var _resource: int

	func _init(resource: int) -> void:
		_resource = resource
		custom_minimum_size = Vector2(7, 6)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var rows: Array = CombatTurnHud.DockGroupHeader.SYMBOLS[_resource]
		for y: int in range(rows.size()):
			for x: int in range(7):
				if rows[y][x] == "#":
					draw_rect(Rect2(x, y, 1, 1), CombatTurnHud.RESOURCE_COLORS[_resource])


## 속성(물, 화염)의 9×10 도트 그림. 물은 방울, 화염은 불꽃이라 색을 못 가려도 구분된다.
class ElementMark extends Control:
	const DROP: Array[String] = ["....#....", "....#....", "...###...", "..#####..", ".#######.", ".#+#####.", ".#+#####.", ".##+####.", "..#####.."]
	const FLAME: Array[String] = ["...#.....", "...##....", ".#.###...", ".##.###..", ".######.#", "####+####", "###+++###", ".##+++##.", "..#+++#.."]
	var _color: Color

	func _init(color: Color) -> void:
		_color = color
		custom_minimum_size = Vector2(10, 10)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var rows: Array[String] = DROP if _color == CombatSkillGuide.WATER_COLOR else FLAME
		for y: int in range(rows.size()):
			for x: int in range(9):
				if rows[y][x] != ".":
					draw_rect(Rect2(x, y, 1, 1), _color if rows[y][x] == "#" else _color.lerp(Color.WHITE, 0.6))


## 효과 모양. 맵과 같은 마름모 칸으로, 파랑은 시전자, 주황은 맞는 칸, 초록은 이로운 칸, 어두운 칸은 둘레 바닥이다.
class ShapeView extends Control:
	const HALF: Vector2 = Vector2(7.0, 3.5)
	const HIT_COLOR: Color = Color("f59e0b")
	const GOOD_COLOR: Color = Color("4ade80")
	const CASTER_COLOR: Color = Color("3b82f6")
	const FLOOR_COLOR: Color = Color("2b3444")
	## 마름모 한 칸의 줄 폭. 줄 높이는 0.5 논리px라 두 배 화면에서 한 픽셀이다.
	const ROWS: Array[float] = [1.0, 3.0, 5.0, 7.0, 9.0, 11.0, 11.0, 9.0, 7.0, 5.0, 3.0, 1.0]

	var _colors: Dictionary[Vector2i, Color] = {}
	var _origin: Vector2

	func _init(shape: CombatSkillGuide.Shape) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var painted: Dictionary[Vector2i, Color] = {}
		for cell: Vector2i in shape.cells:
			painted[cell] = GOOD_COLOR if shape.good else HIT_COLOR
		if shape.caster:
			painted[Vector2i.ZERO] = CASTER_COLOR
		var bounds: Rect2 = Rect2(_at(painted.keys()[0]), HALF * 2.0)
		for cell: Vector2i in painted:
			for near: Vector2i in [cell] + CombatGrid.bordering_cells(cell):
				_colors[near] = painted.get(near, FLOOR_COLOR)
				bounds = bounds.merge(Rect2(_at(near), HALF * 2.0))
		_origin = -bounds.position
		custom_minimum_size = bounds.size.ceil()

	func _draw() -> void:
		for cell: Vector2i in _colors:
			var at: Vector2 = _at(cell) + _origin
			for row: int in range(ROWS.size()):
				draw_rect(Rect2(at.x + HALF.x - ROWS[row] / 2.0, at.y + 0.5 + row * 0.5, ROWS[row], 0.5), _colors[cell])

	static func _at(cell: Vector2i) -> Vector2:
		return Vector2(cell.x - cell.y, cell.x + cell.y) * HALF
