class_name CombatUnitCard
extends RefCounted
## 전투 화면 오른쪽 위 유닛 정보의 조각들. 배치와 값은 CombatTurnHud가 정한다.
## 자주 보는 수는 그림과 값만 두고, 뜻은 올렸을 때의 설명이 맡는다.

const STATUS_ICON_SIDE: float = 16.0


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
