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
## 눈을 쓰는 앞면의 가운데(48칸 기준).
const NUMBER_CENTERS: Dictionary[int, Vector2] = {
	4: Vector2(21, 30), 6: Vector2(21, 27), 8: Vector2(25, 20), 10: Vector2(24, 24), 12: Vector2(24, 24), 20: Vector2(24, 25)
}
## 전투 숫자 팝업과 같은 도트 숫자(numbers_small.png의 plain 줄). 폭은 glyphs.json과 같다.
const DIGITS: Texture2D = preload("res://scenes/combat/art/popups/numbers_small.png")
const DIGIT_CELL: Vector2 = Vector2(11, 15)
const DIGIT_ROW: int = 2
const DIGIT_WIDTHS: Array[int] = [10, 8, 10, 10, 10, 10, 10, 10, 10, 10]

static var _textures: Dictionary[String, Texture2D] = {}


## 결과가 없으면 멈춘 주사위, 결과가 있으면 그 색의 테를 두른 주사위다. 절대실패에는 숫자 대신 ×가 그려져 있다.
static func resting(sides: int, result: String = "") -> Texture2D:
	return _load("d%d" % sides if result.is_empty() else "d%d_%s" % [sides, result])


static func rolling(sides: int, frame: int) -> Texture2D:
	return _load("d%d_rolling" % sides if frame == 0 else "d%d_rolling_%d" % [sides, frame])


## 면 수를 적은 작은 그림. 어떤 주사위인지만 알리는 자리에 쓴다.
static func badge(sides: int) -> Texture2D:
	return _load("d%d_badge" % sides)


## die는 주사위 그림을 놓은 48칸 자리다. 숫자가 아닌 글(×)은 그림에 이미 있어 쓰지 않는다.
static func draw_number(canvas: CanvasItem, sides: int, text: String, die: Vector2, tint: Color = Color.WHITE) -> void:
	if not text.is_valid_int():
		return
	# 글자끼리 테두리 한 줄을 나눠 쓴다.
	var width: float = 1.0
	for digit: String in text:
		width += DIGIT_WIDTHS[int(digit)] - 1
	var at: Vector2 = (die + NUMBER_CENTERS[sides] - Vector2(width, DIGIT_CELL.y - 1.0) * 0.5).round()
	for digit: String in text:
		var size: Vector2 = Vector2(DIGIT_WIDTHS[int(digit)], DIGIT_CELL.y)
		canvas.draw_texture_rect_region(DIGITS, Rect2(at, size), Rect2(Vector2(int(digit), DIGIT_ROW) * DIGIT_CELL, size), tint)
		at.x += size.x - 1.0


static func _load(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = load(DIR + file + ".png") as Texture2D
	return _textures[file]
