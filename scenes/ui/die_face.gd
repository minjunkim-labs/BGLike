class_name DieFace
extends Control
## 화면에 놓는 주사위 하나. 앞면에 눈을 쓴다.

var sides: int
## 앞면에 쓴 눈. 굴리는 동안과 절대실패면은 비어 보인다.
var number: String = ""
## 구르는 동안 튀어 오른 자리.
var hop: Vector2 = Vector2.ZERO
var _texture: Texture2D


func _init(die_sides: int, result: String = "", shown: String = "") -> void:
	sides = die_sides
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * DiceArt.SIDE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	material = UiType.PIXEL_ART
	show_result(result, shown)


## result가 비어 있으면 테가 없는 주사위다.
func show_result(result: String, shown: String) -> void:
	_texture = DiceArt.resting(sides, result)
	number = shown
	hop = Vector2.ZERO
	queue_redraw()


func show_rolling(frame: int, offset: Vector2) -> void:
	_texture = DiceArt.rolling(sides, frame)
	hop = offset
	number = ""
	queue_redraw()


func _draw() -> void:
	draw_texture(_texture, hop)
	DiceArt.draw_number(self, sides, number, hop)
