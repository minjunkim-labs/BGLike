class_name ForgeMarks
extends RefCounted
## 재련소 화면의 그림 조각. 강화 점수 칸과 주사위 면마다의 결과 막대다 (#1168).

const EMPTY_COLOR: Color = Color("3a4354")
const LIT_COLOR: Color = Color("ffe59a")
const BONUS_COLOR: Color = Color("f4cf69")
const GAIN_COLOR: Color = Color("70c76d")
const BREAK_COLOR: Color = Color("df6256")


## 강화 점수 0~3을 채운 칸 셋으로 보인다. 절대성공의 +4는 마름모 하나가 더 붙는다.
class Pips extends Control:
	const SIDE: float = 7.0
	const GAP: float = 2.0
	var points: int

	func _init(count: int) -> void:
		points = count
		custom_minimum_size = Vector2((SIDE + GAP) * CombatLoot.ENHANCE_BONUS_LIMIT, SIDE)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for index: int in range(CombatLoot.ENHANCE_LIMIT):
			var cell: Rect2 = Rect2(index * (SIDE + GAP), 0.0, SIDE, SIDE)
			if index < points:
				draw_rect(cell, LIT_COLOR)
			else:
				draw_rect(cell, EMPTY_COLOR)
				draw_rect(cell.grow(-1.0), Color("171b24"))
		if points > CombatLoot.ENHANCE_LIMIT:
			var left: float = CombatLoot.ENHANCE_LIMIT * (SIDE + GAP)
			for y: int in range(int(SIDE)):
				var half: float = 3.0 - absf(y - 3.0)
				draw_rect(Rect2(left + 3.0 - half, y, half * 2.0 + 1.0, 1.0), BONUS_COLOR)


## 주사위의 면마다 막대 하나. 높을수록 많이 오르고, 꽉 찬 빨강은 파손, 꽉 찬 금색은 절대성공이다.
## 막대의 폭이 곧 확률이라, 굴리기 전에 위험과 이득을 한눈에 견준다.
class FaceBars extends Control:
	const HEIGHT: float = 34.0
	const STEP: float = 5.0
	const FLAT: float = 1.0
	var faces: Array[int]

	func _init(odds: ForgeRules.Odds) -> void:
		faces = odds.faces
		custom_minimum_size = Vector2(faces.size() * 4.0, HEIGHT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var step: float = size.x / faces.size()
		for index: int in range(faces.size()):
			var left: float = roundf(index * step)
			var width: float = roundf((index + 1) * step) - left - 1.0
			var total: int = faces[index]
			var special: bool = total < 0 or total == ForgeRules.Odds.ABSOLUTE
			var tall: float = HEIGHT if special else FLAT + total * STEP
			var tone: Color = BREAK_COLOR if total < 0 else BONUS_COLOR if special else GAIN_COLOR if total > 0 else Color("525e75")
			draw_rect(Rect2(left, HEIGHT - tall, width, tall), tone)
			if total < 0:
				# 색을 구분하지 못해도 파손을 알도록 가운데를 비스듬히 갈라 놓는다.
				for y: int in range(int(HEIGHT)):
					var crack: float = width * 0.5 + [0.0, 1.0, 2.0, 1.0][(y / 2) % 4] - 1.0
					draw_rect(Rect2(left + floorf(crack), y, 1.0, 1.0), Color("161a22"))
