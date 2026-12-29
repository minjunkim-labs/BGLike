class_name CombatUnitCard
extends RefCounted
## 전투 화면 오른쪽 위 유닛 정보의 조각들. 배치와 값은 CombatTurnHud가 정한다.
## 자주 보는 수는 그림과 값만 두고, 뜻은 올렸을 때의 설명이 맡는다.

const FOCUS_COLOR: Color = Color("e5a952")
const STAT_ICON_SIDE: float = 12.0
const DIE_SIDE: float = 24.0
const STATUS_ICON_SIDE: float = 16.0


## 그림 하나와 값 하나로 된 칸. 올리거나 포커스하면 HUD가 설명을 띄운다.
class StatCell extends HBoxContainer:
	var value_label: Label = Label.new()
	var extra_label: Label

	func _init(stat_id: String) -> void:
		name = "Stat_" + stat_id
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_constant_override("separation", 2)
		add_child(UiType.icon(CombatUnit.stat_icon(stat_id), STAT_ICON_SIDE))
		value_label.name = "Value"
		value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(value_label)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	## change는 이 값이 이로우면 양수, 해로우면 음수다. 색으로 알리고 값은 그대로 보인다.
	func show_value(text: String, tooltip: String, change: int = 0) -> void:
		value_label.text = text
		tooltip_text = tooltip
		accessibility_name = tooltip.get_slice("\n", 0)
		if change == 0:
			value_label.remove_theme_color_override("font_color")
		else:
			value_label.add_theme_color_override("font_color", CombatActionRules.GOOD_COLOR if change > 0 else CombatActionRules.BAD_COLOR)

	## 값 뒤에 다른 색으로 붙는 수. 비면 숨는다.
	func show_extra(text: String, color: Color) -> void:
		if extra_label == null:
			extra_label = Label.new()
			extra_label.name = "Extra"
			extra_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(extra_label)
		extra_label.text = text
		extra_label.visible = not text.is_empty()
		extra_label.add_theme_color_override("font_color", color)

	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

	func _draw() -> void:
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), FOCUS_COLOR, false, 1.0)


## 능력치 하나의 주사위 그림. 면의 수는 그림 위에, 능력치는 아래에 적는다. 장비와 레벨의 가감은 오른쪽 위에 붙는다.
class AbilitySlot extends VBoxContainer:
	var ability: CombatUnit.Ability
	var die_rect: TextureRect = UiType.icon(null, DIE_SIDE)
	var name_label: Label = Label.new()
	## 이름이 칸보다 넓은 언어에서 이름 대신 보이는 능력치 그림.
	var icon_rect: TextureRect
	var modifier_label: Label = Label.new()
	## 기본 공격에 쓰는 주사위의 칼 표시.
	var attack_mark: TextureRect = UiType.icon(CombatUnit.stat_icon("attack"), STAT_ICON_SIDE)

	func _init(slot_ability: CombatUnit.Ability) -> void:
		ability = slot_ability
		name = "Ability_" + CombatUnit.ABILITY_IDS[ability]
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size.x = DIE_SIDE
		add_theme_constant_override("separation", 0)
		die_rect.name = "Die"
		add_child(die_rect)
		name_label.name = "Name"
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", CombatUnit.ability_text_color(ability))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(name_label)
		icon_rect = UiType.icon(CombatUnit.ability_icon(ability), float(CombatUnit.ABILITY_ICON_SIZE))
		icon_rect.name = "Icon"
		add_child(icon_rect)
		modifier_label.name = "Modifier"
		modifier_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		modifier_label.add_theme_font_size_override("font_size", 10)
		modifier_label.add_theme_color_override("font_outline_color", Color("090b0e"))
		modifier_label.add_theme_constant_override("outline_size", 2)
		modifier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		modifier_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		modifier_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		die_rect.add_child(modifier_label)
		attack_mark.name = "AttackMark"
		attack_mark.position = Vector2(15.0, 13.0)
		die_rect.add_child(attack_mark)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func show_die(unit: CombatUnit) -> void:
		var sides: int = unit.get_ability_sides(ability)
		die_rect.texture = DiceArt.badge(sides)
		attack_mark.visible = ability == unit.get_attack_ability()
		var modifier: int = unit.get_equipment_modifier(ability) + unit.dice_level
		modifier_label.visible = modifier != 0
		modifier_label.text = "%+d" % modifier
		modifier_label.add_theme_color_override("font_color", CombatActionRules.GOOD_COLOR if modifier > 0 else CombatActionRules.BAD_COLOR)
		name_label.text = CombatUnit.ability_name(ability)
		name_label.visible = _names_fit(name_label.get_theme_font("font"))
		icon_rect.visible = not name_label.visible
		accessibility_name = CombatUnit.ability_text(unit, ability)
		tooltip_text = CombatSkillGuide.ability_tip(unit, ability)

	## 여섯 이름이 모두 칸에 들어가는 언어에서만 이름을 쓴다. 하나라도 넓으면 모두 그림으로 바꿔 줄이 고르다.
	static func _names_fit(font: Font) -> bool:
		return CombatUnit.ABILITY_NAMES.all(func(ability_name: String) -> bool:
			return font.get_string_size(ability_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= DIE_SIDE + 4.0)

	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

	func _draw() -> void:
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), FOCUS_COLOR, false, 1.0)


## 걸린 효과 하나. 왼쪽 띠의 색이 해로움·이로움·특성을 가르고, 그림 옆에 값과 남은 턴을 적는다. 눌러도 아무 일도 하지 않는다.
class StatusChip extends HoverTooltip.HoverButton:
	const STRIPES: Dictionary[CombatStatusClock.Group, Color] = {
		CombatStatusClock.Group.HARMFUL: Color("df6256"),
		CombatStatusClock.Group.HELPFUL: Color("70c76d"),
		CombatStatusClock.Group.TRAIT: Color("525e75"),
	}
	var id: String

	func _init(entry: Dictionary) -> void:
		id = entry["id"]
		name = "Status_" + id
		tooltip_text = entry["tooltip"]
		accessibility_name = entry["label"]
		focus_mode = Control.FOCUS_ALL
		UiFrames.paint_button(self, "button", 4)
		add_theme_stylebox_override("focus", UiFrames.box("focus", 4, 2))
		var row: HBoxContainer = UiType.row([UiType.icon(CombatUnit.status_icon(entry["icon"]), STATUS_ICON_SIDE)], 3)
		row.position = Vector2(5.0, 1.0)
		var group: CombatStatusClock.Group = entry["group"]
		# 특성은 늘 그대로라 그림만 둔다. 이름은 올렸을 때 보인다.
		if group != CombatStatusClock.Group.TRAIT:
			var count: int = entry.get("count", 1)
			row.add_child(_text(entry["name"] if count == 1 else "%s ×%d" % [entry["name"], count], UiType.TEXT_COLOR))
		if entry["turns"] > 0:
			row.add_child(_text(CombatStatusClock.turns_text(entry["turns"]), UiType.DIM_COLOR))
		if entry.get("spent", false):
			row.modulate.a = 0.4
		add_child(row)
		var stripe: ColorRect = ColorRect.new()
		stripe.name = "Stripe"
		stripe.color = STRIPES[group]
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.position = Vector2(2.0, 2.0)
		add_child(stripe)
		# 글꼴은 트리에 들어온 뒤 정해지므로 그때 글의 크기에 맞춘다.
		var fit: Callable = func() -> void:
			row.reset_size()
			custom_minimum_size = row.size + Vector2(9.0, 2.0)
			stripe.size = Vector2(2.0, custom_minimum_size.y - 4.0)
		row.minimum_size_changed.connect(fit)
		row.ready.connect(fit)

	static func _text(text: String, color: Color) -> Label:
		var label: Label = Label.new()
		label.text = text
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", color)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return label
