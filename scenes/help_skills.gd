class_name HelpSkills
extends HBoxContainer
## 도움말의 스킬 탭. 직업마다 스킬 아이콘을 늘어놓고, 고른 스킬은 전투와 같은 설명 창(CombatSkillCard)으로 보인다.
## 설명을 여기서 따로 쓰지 않으므로 전투의 설명과 어긋나지 않는다. 수치는 장비가 없는 새 캐릭터의 값이다.

const COMMON: Array[String] = ["shove", "jump", "potion", "mana_potion", "oil_bottle", "poison_fog_bottle", "water_bottle"]
## 사거리가 1인 유닛만 하는 반응. 세 직업 중에는 전사뿐이고, 직업 스킬 목록에는 없다.
const EXTRA: Dictionary[CombatUnit.Kind, Array] = {CombatUnit.Kind.WARRIOR: ["opportunity"]}
const ICON_SIZE: float = 24.0
## 아이콘 열 개와 초상이 한 줄에 드는 폭.
const LIST_WIDTH: float = 336.0
const SCROLL_SPEED: float = 240.0

## 화면 순서대로 늘어놓은 스킬 버튼. 위아래 입력이 이 순서로 옮긴다.
var buttons: Array[Button] = []
var card: CombatSkillCard
var card_scroll: ScrollContainer = ScrollContainer.new()
var selected: int = 0
var expanded: bool = false
var _samples: Dictionary[CombatUnit.Kind, CombatUnit] = {}
var _panel: PanelContainer = PanelContainer.new()
var _scroll_rest: float = 0.0


func _init() -> void:
	add_theme_constant_override("separation", HelpPages.GAP)
	var list: VBoxContainer = UiType.column([], HelpPages.GAP)
	list.custom_minimum_size.x = LIST_WIDTH
	add_child(list)
	for kind: CombatUnit.Kind in CombatUnitDefinitions.playable_allies():
		var definition: Dictionary = CombatUnitDefinitions.for_unit(kind, true)
		var skills: Array = ["attack"] + (definition["class_actions"] as Array) + EXTRA.get(kind, [])
		if "keystone" in skills:
			skills.erase("attack")  # 쐐기돌이 마법사의 기본 공격이다.
		list.add_child(_group(CombatUnit.portrait_texture(str(definition["art_id"])), CombatUnitDefinitions.text_of(definition, "short_name"), kind, skills))
	list.add_child(_group(null, tr("모두 (수치는 전사 기준)"), CombatUnit.Kind.WARRIOR, COMMON))
	_panel.theme_type_variation = &"HudPanel"
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.gui_input.connect(_on_panel_input)
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel.add_child(card_scroll)
	add_child(_panel)


func _ready() -> void:
	_panel.resized.connect(_show_card, CONNECT_DEFERRED)
	select(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for unit: CombatUnit in _samples.values():
			unit.free()


func _process(delta: float) -> void:
	# 적 턴을 빨리 보는 중에 멈추고 도움말을 열어도 같은 속도로 움직인다.
	if is_visible_in_tree():
		_scroll_rest += Input.get_axis(&"description_up", &"description_down") * SCROLL_SPEED * delta / Engine.time_scale
		card_scroll.scroll_vertical += int(_scroll_rest)
		_scroll_rest -= int(_scroll_rest)


## index번째 스킬의 설명을 보인다. 끝에서 멈춘다.
func select(index: int) -> void:
	selected = clampi(index, 0, buttons.size() - 1)
	for position: int in range(buttons.size()):
		buttons[position].set_pressed_no_signal(position == selected)
		UiFrames.paint_button(buttons[position], "slot", 2.0)
		if position == selected:
			for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
				UiFrames.put(buttons[position], state, UiFrames.box("slot_selected", 2.0, 2.0))
	_show_card()


func toggle() -> void:
	expanded = not expanded
	_show_card()


## 설명을 여닫는 입력. 전투의 설명 창(HoverTooltip)과 같은 키다.
func is_toggle(event: InputEvent) -> bool:
	if not event.is_pressed() or event.is_echo():
		return false
	return (event is InputEventKey and event.physical_keycode == KEY_F
		or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y)


func _group(portrait: Texture2D, title: String, kind: CombatUnit.Kind, skills: Array) -> VBoxContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 2)
	flow.add_theme_constant_override("v_separation", 2)
	for skill: String in skills:
		flow.add_child(_skill_button(skill, kind))
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line: HBoxContainer = UiType.row([], 4)
	if portrait != null:
		line.add_child(UiType.icon(portrait, 32.0))
	line.add_child(flow)
	return UiType.column([UiType.heading(title), line], 3)


func _skill_button(skill: String, kind: CombatUnit.Kind) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	button.name = "Skill_" + skill
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(ICON_SIZE + 4.0, ICON_SIZE + 4.0)
	var texture: Texture2D = CombatActionRules.icon_of(skill, _sample(kind))
	var icon: TextureRect = UiType.icon(texture if texture != null else CombatActionRules.passive_icon_of(skill), ICON_SIZE)
	icon.position = Vector2(2, 2)
	icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	button.add_child(icon)
	button.set_meta(HoverTooltip.SKILL_META, skill)
	button.set_meta(&"owner_kind", kind)
	var index: int = buttons.size()
	button.pressed.connect(func() -> void: select(index))
	# 전투의 스킬 칸처럼 우클릭으로 자세한 설명을 여닫는다. 다른 스킬을 누르면 그 스킬의 자세한 설명을 연다.
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_RIGHT:
			if index != selected:
				expanded = false
				select(index)
			toggle()
			button.accept_event())
	buttons.append(button)
	return button


func _sample(kind: CombatUnit.Kind) -> CombatUnit:
	if not _samples.has(kind):
		_samples[kind] = CombatUnit.new_ally(kind)
	return _samples[kind]


func _show_card() -> void:
	if card != null:
		card.free()
		card = null
	var button: Button = buttons[selected]
	var kind: CombatUnit.Kind = button.get_meta(&"owner_kind")
	var room: float = _panel.size.x - _panel.get_theme_stylebox("panel").get_minimum_size().x - card_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	if room <= 0.0:
		return
	card = CombatSkillCard.new(button.get_meta(HoverTooltip.SKILL_META), _sample(kind), expanded, room)
	card_scroll.add_child(card)
	card_scroll.scroll_vertical = 0


## 마우스로는 설명 창을 눌러 펼치고 접는다.
func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_pressed() and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		toggle()
		accept_event()
