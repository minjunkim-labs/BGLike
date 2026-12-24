class_name GoldAmount
extends HBoxContainer
## 골드 아이콘과 수. 전투와 정비가 함께 쓰고, 거점 시설의 가격표도 이것을 쓴다(#1165).

const ICON_SIDE: float = 12.0
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
## 이번에 받은 골드. DESIGN.md의 `밝은 강조`다.
const GAIN_COLOR: Color = Color("ffe59a")

var number: Label = UiType.value("")


func _init() -> void:
	add_theme_constant_override("separation", 2)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon: TextureRect = TextureRect.new()
	icon.texture = CombatUnit.stat_icon("gold")
	icon.material = PIXEL_ART
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2.ONE * ICON_SIDE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	number.name = "Number"
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(number)
	# 아이콘의 뜻은 HoverTooltip이 보인다.
	tooltip_text = TranslationServer.tr("골드\n런이 끝나면 사라집니다.")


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
	number.add_theme_color_override("font_color", GAIN_COLOR)
