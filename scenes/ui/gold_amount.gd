class_name GoldAmount
extends HBoxContainer
## 골드 아이콘과 수. 전투, 거점, 정비가 함께 쓴다(#1165).

const ICON_SIDE: float = 12.0

var number: Label = UiType.value("")


func _init() -> void:
	add_theme_constant_override("separation", 2)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(UiType.icon(CombatUnit.stat_icon("gold"), ICON_SIDE))
	add_child(number)
	# 아이콘의 뜻은 HoverTooltip이 보인다.
	tooltip_text = tr("골드\n런이 끝나면 사라집니다.")


## 기본 툴팁 창 대신 HoverTooltip을 쓴다.
func _get_tooltip(_at_position: Vector2) -> String:
	return ""


## 가진 골드.
func show_amount(amount: int) -> void:
	number.text = str(amount)
	number.remove_theme_color_override("font_color")


## 이번에 받은 골드. 색과 함께 `+`로 가진 골드와 구분한다.
func show_gain(amount: int) -> void:
	number.text = "+%d" % amount
	number.add_theme_color_override("font_color", UiType.LIT_COLOR)
