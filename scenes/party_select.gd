class_name PartySelect
extends ColorRect
## 시작 전에 캐릭터 2명을 고르는 화면(#704, #911). 타이틀이 새 게임(플레이 가능 직업이 PARTY_SIZE명보다 많을 때)과
## 디버그 테스트 진입에서 연다.
## 파티 순서는 고른 순서와 무관하게 직업 목록 순서다(#704).

## 고른 파티로 시작한다. 새 게임이면 받는 쪽이 저장을 지우고, 테스트 진입이면 저장을 건드리지 않는다.
signal confirmed(party: Array[CombatUnit.Kind])
## 저장을 건드리지 않고 타이틀로 돌아간다.
signal canceled

const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const CARD_SIZE: Vector2 = Vector2(164, 212)
const DIM_COLOR: Color = Color("9aa3b2")
const GOLD_COLOR: Color = Color("e5a952")
const SKILL_ICON_SIZE: float = 16.0
## 포커스 고리와 카드 사이의 틈(논리 px).
const FOCUS_GAP: float = 3.0
const LOCKED_TINT: Color = Color("9999a6")

## 엔진 기본 툴팁 창 대신 설명 창을 쓰는 스킬 그림.
class SkillIcon extends TextureRect:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""


## 수치 하나. 올리면 그 수치의 뜻을 설명 창에 보인다.
class StatRow extends HBoxContainer:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""


## 직업 목록 순서의 카드. 카드의 `kind` 메타가 직업이다.
var cards: Array[Button] = []
var heading: Label = Label.new()
var hint: Label
var start_button: Button
var cancel_button: Button
var _card_row: HBoxContainer
var _tooltip: HoverTooltip = HoverTooltip.new()
## 스킬 설명의 수치를 읽을 직업별 새 유닛. 트리에 넣지 않는다.
var _samples: Dictionary[CombatUnit.Kind, CombatUnit] = {}


func _init() -> void:
	theme = UI_THEME
	color = UiFrames.SCREEN_DIM
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 버튼 아래 띠에 두 줄짜리 카드 설명이 들어갈 자리를 남긴다. 영어 스킬 이름은 한 줄을 넘는다.
	center.offset_bottom = -44
	add_child(center)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	center.add_child(layout)
	heading.name = "Heading"
	heading.add_theme_font_size_override("font_size", 24)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(heading)
	hint = Label.new()
	hint.name = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(hint)
	_card_row = HBoxContainer.new()
	_card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_row.add_theme_constant_override("separation", 8)
	layout.add_child(_card_row)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	layout.add_child(buttons)
	cancel_button = _button("Cancel", "")
	cancel_button.pressed.connect(cancel)
	buttons.add_child(cancel_button)
	start_button = _button("Start", "")
	start_button.theme_type_variation = &"AccentButton"
	start_button.pressed.connect(func() -> void: confirmed.emit(selected()))
	buttons.add_child(start_button)
	_tooltip.format = func(owner: Control) -> String: return HoverTooltip.headed(owner.tooltip_text)
	_tooltip.place = _tooltip_place
	_tooltip.card = func(target: Control, expanded: bool, room: float) -> CombatSkillCard:
		return CombatSkillCard.new(target.get_meta(HoverTooltip.SKILL_META), _sample_of(target.get_meta(&"owner_kind")), expanded, room)
	# 카드 설명은 낮은 띠에 들도록 한 줄로 길게, 스킬 설명은 기본 폭으로 편다.
	_tooltip.prepare = func(target: Control) -> void:
		_tooltip.max_width = INF if target.has_meta("kind") else HoverTooltip.MAX_WIDTH
	add_child(_tooltip)


## 아무것도 고르지 않은 채 연다. 카드는 열 때마다 지금의 직업 정의로 다시 만든다.
func open() -> void:
	_tooltip.hide()
	_tooltip.unpin()
	heading.text = tr("캐릭터 선택")
	cancel_button.text = tr("취소")
	start_button.text = tr("시작")
	for card: Button in cards:
		card.free()
	cards.clear()
	for kind: CombatUnit.Kind in CombatUnitDefinitions.playable_allies():
		var card: Button = _card(kind)
		_card_row.add_child(card)
		cards.append(card)
	_update(false)
	show()
	cards[0].grab_focus()


## 고른 직업을 직업 목록 순서로 돌려준다.
func selected() -> Array[CombatUnit.Kind]:
	var party: Array[CombatUnit.Kind] = []
	for card: Button in cards:
		if card.button_pressed:
			party.append(card.get_meta("kind"))
	return party


## 카드 설명은 버튼 아래 빈 띠 가운데에 둔다. 카드 위에 두면 제목과 안내를 가린다(#1082).
## 스킬 아이콘 설명은 아이콘 바로 위에 둔다.
func _tooltip_place(target: Control, tooltip_size: Vector2) -> Vector2:
	if target.has_meta("kind"):
		return Vector2(
			get_global_rect().get_center().x - tooltip_size.x / 2.0,
			start_button.get_global_rect().end.y + 4)
	var rect: Rect2 = target.get_global_rect()
	return rect.position - Vector2(0, tooltip_size.y + 4)


func cancel() -> void:
	_tooltip.hide()
	_tooltip.unpin()
	hide()
	canceled.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


func _card(kind: CombatUnit.Kind) -> Button:
	var definition: Dictionary = CombatUnitDefinitions.ALLY_DEFINITIONS[kind]
	var card: Button = HoverTooltip.HoverButton.new()
	card.name = "Card%d" % kind
	card.set_meta("kind", kind)
	card.toggle_mode = true
	card.custom_minimum_size = CARD_SIZE
	card.tooltip_text = _class_skills_tooltip(definition)
	# 마우스로는 스킬 그림마다 설명이 뜨므로, 이름을 늘어놓은 글은 그림에 올릴 수 없는 키보드에만 보인다.
	_tooltip.attach(card, false)
	card.toggled.connect(_on_card_toggled.bind(card))
	var content: VBoxContainer = VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	# 왼쪽 위 모서리에 겹쳐 두어 고르기 전에 빈 줄이 남지 않는다.
	var badge: Label = _label("Badge", "", 0, Vector2(0, 13))
	badge.add_theme_color_override("font_color", GOLD_COLOR)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 6)
	card.add_child(badge)
	var portrait: TextureRect = TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = CombatUnit.portrait_texture(str(definition.get("art_id", "")))
	portrait.material = preload("res://scenes/combat/art/pixel_art.tres")
	portrait.custom_minimum_size = Vector2(64, 64)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(portrait)
	# 정의의 문구는 이미 번역했다.
	var name_label: Label = _label("Name", CombatUnitDefinitions.text_of(definition, "short_name"), 0)
	UiType.as_subject(name_label)
	content.add_child(name_label)
	var role_label: Label = _label("Role", "%s · %s" % [CombatUnitDefinitions.text_of(definition, "role"), _role_note(kind)], 0)
	content.add_child(role_label)
	content.add_child(_stats_grid(kind))
	var concept_label: Label = _label("Concept", HoverTooltip.join_words(CombatUnitDefinitions.text_of(definition, "concept")), 0, Vector2(148, 26))
	concept_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	concept_label.theme_type_variation = &"NoteLabel"
	content.add_child(concept_label)
	var skills_row: HFlowContainer = _skills_row(kind, definition)
	if skills_row.get_child_count() > 0:
		content.add_child(skills_row)
	else:
		skills_row.free()
	# 키보드·컨트롤러 포커스는 카드 바깥의 밝은 고리다. 금색 테두리는 고른 카드에만 쓴다.
	card.add_theme_stylebox_override("focus", _focus_ring())
	_apply_card_style(card, false)
	return card


## 역할 이름만으로 무엇을 하는지 모르는 사람을 위해 역할 뒤에 붙이는 말.
func _role_note(kind: CombatUnit.Kind) -> String:
	match kind:
		CombatUnit.Kind.WARRIOR:
			return tr("앞에서 버팀")
		CombatUnit.Kind.ARCHER:
			return tr("멀리서 쏨")
		CombatUnit.Kind.MAGE:
			return tr("땅과 바위를 부림")
	return ""


## 세 직업을 나란히 견줄 수치. 그림과 이름은 전투의 유닛 정보와 같다. 셋 가운데 가장 높은 값은 초록이다.
func _stats_grid(kind: CombatUnit.Kind) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.name = "Stats"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 0)
	var stats: Array[Array] = _stats_of(kind)
	for index: int in stats.size():
		var amount: int = stats[index][2]
		var best: bool = CombatUnitDefinitions.playable_allies().all(
			func(other: CombatUnit.Kind) -> bool: return amount >= int(_stats_of(other)[index][2]))
		var number: Label = UiType.value(str(amount))
		if best:
			number.add_theme_color_override("font_color", UiType.GOOD_COLOR)
		var title: Label = UiType.body(stats[index][1])
		var row: StatRow = StatRow.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_constant_override("separation", 3)
		for part: Control in [UiType.icon(CombatUnit.stat_icon(stats[index][0]), 12.0), title, number]:
			row.add_child(part)
		row.tooltip_text = "%s\n%s" % [stats[index][1], stats[index][3]]
		_tooltip.attach(row)
		grid.add_child(row)
	return grid


## 수치마다 그림, 이름, 값, 뜻.
func _stats_of(kind: CombatUnit.Kind) -> Array[Array]:
	var unit: CombatUnit = _sample_of(kind)
	return [["hp", "HP", unit.get_max_hit_points(), tr("0이 되면 쓰러집니다.")],
		["ac", "AC", unit.get_armor_class(), tr("적의 명중 굴림이 이 수보다 낮으면 빗나갑니다.")],
		["movement", tr("이동"), unit.get_movement(), tr("한 턴에 걸을 수 있는 칸 수입니다.")],
		["range", tr("사거리"), unit.get_attack_range(), tr("기본 공격이 닿는 칸 수입니다.")]]


func _focus_ring() -> StyleBoxTexture:
	var ring: StyleBoxTexture = UiFrames.box("focus_light").duplicate() as StyleBoxTexture
	ring.set_expand_margin_all(FOCUS_GAP)
	return ring


## 직업의 스킬과 패시브 그림을 모두 보인다. 올리면 그 스킬의 설명 창이 뜬다.
func _skills_row(kind: CombatUnit.Kind, definition: Dictionary) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "Skills"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	# 한 줄에 다섯 개씩이라 어느 직업이든 두 줄이고, 카드의 그림 높이가 같다.
	row.custom_minimum_size.x = 5 * SKILL_ICON_SIZE + 4 * 3
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("h_separation", 3)
	row.add_theme_constant_override("v_separation", 3)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var actions: Array = definition.get("class_actions", [])
	for action: Variant in actions:
		var action_id: String = str(action)
		var icon_tex: Texture2D = CombatActionRules.icon_of(action_id)
		if icon_tex == null:
			icon_tex = CombatActionRules.passive_icon_of(action_id)
		if icon_tex == null:
			continue
		var icon: SkillIcon = SkillIcon.new()
		icon.name = "Skill_%s" % action_id
		icon.texture = icon_tex
		icon.material = preload("res://scenes/combat/art/pixel_art.tres")
		icon.custom_minimum_size = Vector2.ONE * SKILL_ICON_SIZE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		icon.tooltip_text = _skill_tooltip(action_id, kind)
		icon.set_meta(HoverTooltip.SKILL_META, action_id)
		icon.set_meta(&"owner_kind", kind)
		_tooltip.attach(icon)
		row.add_child(icon)
	return row


func _sample_of(kind: CombatUnit.Kind) -> CombatUnit:
	if not _samples.has(kind):
		_samples[kind] = CombatUnit.new_ally(kind)
	return _samples[kind]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for unit: CombatUnit in _samples.values():
			unit.free()


## 설명 창과 같은 내용을 담은 평문. 화면에는 설명 창(CombatSkillCard)이 뜬다.
func _skill_tooltip(action_id: String, kind: CombatUnit.Kind) -> String:
	if CombatActionRules.NAMES.has(action_id):
		var title: String = CombatActionRules.NAMES[action_id]
		return "%s\n%s\n%s" % [title, CombatSkillGuide.plain(CombatActionRules.effect(_sample_of(kind), action_id)), CombatActionRules.details(_sample_of(kind), action_id)]
	if CombatActionRules.PASSIVE_NAMES.has(action_id):
		var title: String = CombatActionRules.PASSIVE_NAMES[action_id]
		var effect: String = str(CombatActionRules.PASSIVE_EFFECTS.get(action_id, ""))
		return title if effect.is_empty() else "%s\n%s" % [title, effect]
	return action_id


func _class_skills_tooltip(definition: Dictionary) -> String:
	var lines: PackedStringArray = [CombatUnitDefinitions.text_of(definition, "short_name")]
	var names: PackedStringArray = []
	for action: Variant in definition.get("class_actions", []):
		var action_id: String = str(action)
		if CombatActionRules.NAMES.has(action_id):
			names.append(CombatActionRules.NAMES[action_id])
		elif CombatActionRules.PASSIVE_NAMES.has(action_id):
			names.append(CombatActionRules.PASSIVE_NAMES[action_id])
	if not names.is_empty():
		lines.append(tr("스킬: %s") % ", ".join(names))
	return "\n".join(lines)


func _apply_card_style(card: Button, is_selected: bool) -> void:
	var badge: Label = card.find_child("Badge", true, false) as Label
	if badge != null:
		badge.text = "✓ " + tr("선택됨") if is_selected else ""
	if is_selected:
		var selected_style: StyleBoxTexture = UI_THEME.get_stylebox("normal", "AccentButton").duplicate() as StyleBoxTexture
		selected_style.modulate_color = Color(1.1, 1.1, 1.1, 1.0)
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			card.add_theme_stylebox_override(state, selected_style)
	else:
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			card.remove_theme_stylebox_override(state)
	# 두 명을 다 고르면 남은 카드를 어둡게 해 더 고를 수 없음을 보인다.
	var full: bool = selected().size() >= CombatUnitDefinitions.PARTY_SIZE
	card.modulate = LOCKED_TINT if full and not is_selected else Color.WHITE


## 정확히 PARTY_SIZE명일 때만 시작한다. 한 명 더 누르면 바꾸지 않고 이유를 안내한다.
func _on_card_toggled(pressed: bool, card: Button) -> void:
	var over: bool = pressed and selected().size() > CombatUnitDefinitions.PARTY_SIZE
	if over:
		card.set_pressed_no_signal(false)
	_update(over)


func _update(over: bool) -> void:
	for card: Button in cards:
		_apply_card_style(card, card.button_pressed)
	hint.text = (tr("이미 2명을 골랐습니다. 바꾸려면 고른 캐릭터를 먼저 해제해야 합니다.") if over
		else tr("함께할 캐릭터 2명을 고릅니다.") + " (%d/%d)" % [selected().size(), CombatUnitDefinitions.PARTY_SIZE])
	start_button.disabled = selected().size() != CombatUnitDefinitions.PARTY_SIZE


func _button(node_name: String, text: String) -> Button:
	var button: Button = Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(80, 20)
	return button


func _label(node_name: String, text: String, font_size: int, minimum: Vector2 = Vector2.ZERO) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text
	label.custom_minimum_size = minimum
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiText.keep_words(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	return label
