class_name PartySelect
extends ColorRect
## 새 게임에서 캐릭터 2명을 한 번 고르는 화면(#704). 플레이 가능 직업이 PARTY_SIZE명보다 많을 때만 타이틀이 연다.
## 파티 순서는 고른 순서와 무관하게 직업 목록 순서다(docs/planning/dev-request-party-select.md).

## 고른 파티로 새 게임을 시작한다. 저장은 받는 쪽이 지운다.
signal confirmed(party: Array[CombatUnit.Kind])
## 저장을 건드리지 않고 타이틀로 돌아간다.
signal canceled

const CARD_SIZE: Vector2 = Vector2(120, 150)
## 정비 화면 초상과 같은 대기 도트 첫 장.
const UNIT_FRAME: String = "res://scenes/combat/art/units/%s/idle/right/000.png"

## 직업 목록 순서의 카드. 카드의 `kind` 메타가 직업이다.
var cards: Array[Button] = []
var hint: Label
var start_button: Button
var cancel_button: Button
var _card_row: HBoxContainer


func _init() -> void:
	color = Color(0.04, 0.06, 0.08, 1)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	center.add_child(layout)
	var heading: Label = Label.new()
	heading.text = tr("캐릭터 선택")
	heading.add_theme_font_size_override("font_size", 16)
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
	cancel_button = _button("Cancel", tr("취소"))
	cancel_button.pressed.connect(cancel)
	buttons.add_child(cancel_button)
	start_button = _button("Start", tr("시작"))
	start_button.pressed.connect(func() -> void: confirmed.emit(selected()))
	buttons.add_child(start_button)


## 아무것도 고르지 않은 채 연다. 카드는 열 때마다 지금의 직업 정의로 다시 만든다.
func open() -> void:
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


func cancel() -> void:
	hide()
	canceled.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancel()


func _card(kind: CombatUnit.Kind) -> Button:
	var definition: Dictionary = CombatUnitDefinitions.ALLY_DEFINITIONS[kind]
	var card: Button = Button.new()
	card.name = "Card%d" % kind
	card.set_meta("kind", kind)
	card.toggle_mode = true
	card.custom_minimum_size = CARD_SIZE
	card.toggled.connect(_on_card_toggled.bind(card))
	var content: VBoxContainer = VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	var frame: String = UNIT_FRAME % definition.get("art_id", "")
	if ResourceLoader.exists(frame):
		var portrait: TextureRect = TextureRect.new()
		portrait.name = "Portrait"
		portrait.texture = load(frame) as Texture2D
		portrait.custom_minimum_size = Vector2(64, 64)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		content.add_child(portrait)
	else:
		# 도트가 오기 전 직업(예: 마법사, #705)은 같은 크기의 자리 표시를 보인다.
		content.add_child(_label("Placeholder", tr("도트 준비 중"), 10, Vector2(0, 64)))
	# 정의의 문구는 이미 번역했다.
	content.add_child(_label("Name", str(definition.get("short_name", definition.get("name", ""))), 0))
	content.add_child(_label("Role", str(definition.get("role", "")), 10))
	content.add_child(_label("Concept", str(definition.get("concept", "")), 10))
	return card


## 정확히 PARTY_SIZE명일 때만 시작한다. 한 명 더 누르면 바꾸지 않고 이유를 안내한다.
func _on_card_toggled(pressed: bool, card: Button) -> void:
	var over: bool = pressed and selected().size() > CombatUnitDefinitions.PARTY_SIZE
	if over:
		card.set_pressed_no_signal(false)
	_update(over)


func _update(over: bool) -> void:
	hint.text = (tr("이미 2명을 골랐습니다. 바꾸려면 고른 캐릭터를 먼저 해제하세요.") if over
		else tr("함께할 캐릭터 2명을 고르세요."))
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
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	return label
