class_name DiceArt
extends RefCounted
## 주사위 그림 한 벌. 면 수마다 다면체의 모양과 재질이 다르고, 나온 눈은 앞면 위에 쓴다.
## 그림은 scenes/combat/art/sources/dice/draw_dice.py가 만든다. 화면에 놓을 때는 DieFace를 쓴다.

const DIR: String = "res://scenes/combat/art/dice/"
## 그림의 한 변(논리 px). 1 텍셀이 1 논리 px이다.
const SIDE: float = 48.0
const BADGE_SIDE: float = 24.0
const RESULTS: Array[String] = ["success", "failure", "absolute_success", "absolute_failure"]
const ROLLING_FRAMES: int = 4
## 눈의 가운데를 두는 자리(48칸 기준). 앞의 것은 한 자리, 뒤의 것은 두 자리 숫자다. 숫자가 앞면 안에 다 들어가고
## 모서리 선에 닿지 않는 자리를 draw_dice.py의 앞면에서 골랐다. 두 자리 눈이 나오지 않는 주사위에는 하나뿐이다.
const NUMBER_CENTERS: Dictionary[int, Array] = {
	4: [Vector2i(24, 30)], 6: [Vector2i(21, 29)], 8: [Vector2i(24, 22)],
	10: [Vector2i(24, 23), Vector2i(24, 24)], 12: [Vector2i(24, 25), Vector2i(24, 25)], 20: [Vector2i(24, 26), Vector2i(24, 27)],
}
## 앞면에 쓰는 도트 숫자. 0부터 9까지 한 칸씩이고, 칸의 왼쪽부터 폭만큼 그린다.
## 밝은 앞면(d20)에서도 읽히게 숫자 둘레를 한 텍셀 더 어둡게 두르고 숫자의 아래쪽 그늘을 밝힌다.
const DIGITS: Texture2D = preload("res://scenes/combat/art/dice/digits.png")
const DIGIT_CELL: Vector2i = Vector2i(8, 11)
const DIGIT_WIDTHS: Array[int] = [8, 5, 8, 8, 8, 8, 8, 8, 8, 8]
const DIGIT_EDGE_COLOR: Color = Color("090b0e")
const DIGIT_LIGHT: Color = Color(1.35, 1.35, 1.35)
const DIGIT_EDGE: Array[Vector2] = [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0),
	Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)]

static var _textures: Dictionary[String, Texture2D] = {}


## 결과가 없으면 멈춘 주사위, 결과가 있으면 그 색의 테를 두른 주사위다. 절대실패에는 숫자 대신 ×가 그려져 있다.
static func resting(sides: int, result: String = "") -> Texture2D:
	return _load("d%d" % sides if result.is_empty() else "d%d_%s" % [sides, result])


static func rolling(sides: int, frame: int) -> Texture2D:
	return _load("d%d_rolling" % sides if frame == 0 else "d%d_rolling_%d" % [sides, frame])


## 면 수를 적은 작은 그림. 어떤 주사위인지만 알리는 자리에 쓴다.
static func badge(sides: int) -> Texture2D:
	return _load("d%d_badge" % sides)


## 숫자를 그릴 칸(48칸 기준). 글자끼리 테두리 한 줄을 나눠 쓴다.
static func number_rect(sides: int, text: String) -> Rect2i:
	var width: int = 1
	for digit: String in text:
		width += DIGIT_WIDTHS[int(digit)] - 1
	var centers: Array = NUMBER_CENTERS[sides]
	var center: Vector2i = centers[mini(text.length(), centers.size()) - 1]
	return Rect2i(center.x - width / 2, center.y - DIGIT_CELL.y / 2, width, DIGIT_CELL.y)


## die는 주사위 그림을 놓은 48칸 자리다. 숫자가 아닌 글(×)은 그림에 이미 있어 쓰지 않는다.
static func draw_number(canvas: CanvasItem, sides: int, text: String, die: Vector2, tint: Color = Color.WHITE) -> void:
	if not text.is_valid_int():
		return
	var at: Vector2 = die + Vector2(number_rect(sides, text).position)
	for edge: Vector2 in DIGIT_EDGE:
		_draw_digits(canvas, text, at + edge, Color(DIGIT_EDGE_COLOR, tint.a))
	_draw_digits(canvas, text, at, tint * DIGIT_LIGHT)


static func _draw_digits(canvas: CanvasItem, text: String, at: Vector2, tint: Color) -> void:
	for digit: String in text:
		var size: Vector2 = Vector2(DIGIT_WIDTHS[int(digit)], DIGIT_CELL.y)
		canvas.draw_texture_rect_region(DIGITS, Rect2(at, size), Rect2(Vector2(int(digit) * DIGIT_CELL.x, 0), size), tint)
		at.x += size.x - 1.0


static func _load(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(DIR + file + ".png") as Texture2D
	return _textures[file]
