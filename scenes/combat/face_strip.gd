class_name CombatFaceStrip
extends Control
## 주사위의 면을 하나씩 늘어놓은 띠. 맞는 면은 밝고 빗나가는 면은 어둡다. 한 번 굴리는 일반 공격에서는 켜진 칸의 비율이 그대로 명중률이다.
## 두 번 굴리는 유리·불리에서는 같은 띠를 두 줄로 보인다. 유리하면 한 줄만, 불리하면 두 줄 모두 켜진 면이 나와야 맞는다.

const HIT_COLOR: Color = Color("70c76d")
const MISS_COLOR: Color = Color("3a4354")
const ABSOLUTE_COLOR: Color = Color("f4cf69")
const OUTLINE_COLOR: Color = Color("090b0e")
## 첫 면은 어떤 AC에도 빗나가는 절대실패라, 주사위 그림처럼 ×를 적는다.
const FAILURE_COLOR: Color = Color("9aa3b2")
const FAILURE_PIXELS: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]
const ROW_HEIGHT: float = 7.0
const ROW_GAP: float = 2.0
## 칸 하나의 가장 좁은 폭. 띠는 표의 폭을 채우고 칸은 똑같이 나눈다.
const MIN_FACE_WIDTH: float = 5.0

var faces: Array[CombatChecks.FaceResult] = []
var rows: int = 1


func _init(face_results: Array[CombatChecks.FaceResult], row_count: int = 1) -> void:
	faces = face_results
	rows = row_count
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(MIN_FACE_WIDTH * faces.size() + 1.0, rows * (ROW_HEIGHT + ROW_GAP) - ROW_GAP)


func face_width() -> float:
	return maxf(floorf((size.x - 1.0) / faces.size()), MIN_FACE_WIDTH)


func _draw() -> void:
	var width: float = face_width()
	for row: int in rows:
		var top: float = row * (ROW_HEIGHT + ROW_GAP)
		draw_rect(Rect2(0, top, width * faces.size() + 1.0, ROW_HEIGHT), OUTLINE_COLOR)
		for index: int in faces.size():
			var color: Color = MISS_COLOR
			if faces[index] == CombatChecks.FaceResult.HIT:
				color = HIT_COLOR
			elif faces[index] == CombatChecks.FaceResult.ABSOLUTE_HIT:
				color = ABSOLUTE_COLOR
			# 색에만 기대지 않게 빗나가는 면은 아래쪽 반만 찬다.
			var inset: float = 0.0 if faces[index] != CombatChecks.FaceResult.MISS or index == 0 else 2.0
			draw_rect(Rect2(index * width + 1.0, top + 1.0 + inset, width - 1.0, ROW_HEIGHT - 2.0 - inset), color)
		var middle: Vector2 = Vector2(floorf((width - 1.0) / 2.0) + 1.0, top + 3.0)
		for pixel: Vector2 in FAILURE_PIXELS:
			draw_rect(Rect2(middle + pixel, Vector2.ONE), FAILURE_COLOR)
