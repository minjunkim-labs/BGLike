class_name ForgeMarks
extends RefCounted
## 재련소 화면의 그림 조각. 재련하면 어떻게 되는지를 확률만큼 나눈 띠와 그 이름표다 (#1168).

enum Fate { BROKEN, SAME, BETTER }

const TONES: Dictionary[Fate, Color] = {Fate.BROKEN: Color("df6256"), Fate.SAME: Color("525e75"), Fate.BETTER: Color("70c76d")}
const INK: Color = Color("161a22")


## 색을 구분하지 못해도 알아보도록 부서짐은 금이 가고, 좋아짐은 위를 향한 꺾쇠가 있고, 그대로는 비어 있다.
static func _paint(canvas: Control, fate: Fate, area: Rect2) -> void:
	canvas.draw_rect(area, TONES[fate])
	if fate == Fate.BROKEN:
		var middle: float = area.position.x + floorf(area.size.x / 2.0)
		for y: int in range(int(area.size.y)):
			canvas.draw_rect(Rect2(middle + [-1.0, 0.0, 1.0, 0.0][(y / 2) % 4], area.position.y + y, 1.0, 1.0), INK)
	elif fate == Fate.BETTER:
		var top: float = area.position.y + floorf(area.size.y / 2.0) - 2.0
		var left: float = area.position.x + 1.0
		while left + 7.0 <= area.end.x:
			for x: int in range(7):
				canvas.draw_rect(Rect2(left + x, top + absi(x - 3), 1.0, 1.0), INK)
			left += 12.0


## 부서짐은 장비를 잃을, 그대로는 지금보다 낫지 않아 이전 수치를 지킬, 좋아짐은 지금보다 강해질 확률이다. 셋을 확률만큼 나눈 띠. 0%인 결과는 자리가 없고, 드문 결과도 한눈에 보이게 최소 폭을 준다.
class FateBar extends Control:
	const HEIGHT: float = 12.0
	const NARROWEST: float = 5.0
	var percents: Array[int]

	func _init(chances: Array[int]) -> void:
		percents = chances
		custom_minimum_size.y = HEIGHT
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var left: float = 0.0
		var shown: Array = percents.filter(func(percent: int) -> bool: return percent > 0)
		var room: float = size.x - (shown.size() - 1)
		for fate: int in range(percents.size()):
			if percents[fate] == 0:
				continue
			var width: float = maxf(roundf(room * percents[fate] / 100.0), NARROWEST)
			ForgeMarks._paint(self, fate as Fate, Rect2(left, 0.0, minf(width, size.x - left), HEIGHT))
			left += width + 1.0


## 띠의 한 칸과 같은 색과 무늬의 작은 조각. 이름 앞에 붙는다.
class FateMark extends Control:
	var fate: Fate

	func _init(shown_fate: Fate) -> void:
		fate = shown_fate
		custom_minimum_size = Vector2(9.0, 9.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		ForgeMarks._paint(self, fate, Rect2(Vector2.ZERO, custom_minimum_size))
