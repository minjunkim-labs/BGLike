class_name ForgeMarks
extends RefCounted
## 재련소 화면의 그림 조각. 재련하면 어떻게 되는지를 확률만큼 나눈 띠와 그 이름표, 강화가 찬 칸이다 (#1168).

enum Fate { BROKEN, SAME, BETTER }

const TONES: Dictionary[Fate, Color] = {Fate.BROKEN: Color("df6256"), Fate.SAME: Color("525e75"), Fate.BETTER: Color("70c76d")}
const INK: Color = Color("161a22")
const EMPTY_COLOR: Color = Color("3a4354")
const BONUS_COLOR: Color = Color("f4cf69")


## 색을 구분하지 못해도 알아보도록 파손은 금이 가고, 성공은 위를 향한 꺾쇠가 있고, 유지는 비어 있다.
static func _paint(canvas: Control, fate: Fate, area: Rect2) -> void:
	canvas.draw_rect(area, TONES[fate])
	if fate == Fate.BROKEN:
		var middle: float = area.position.x + floorf(area.size.x / 2.0)
		for y: int in range(int(area.size.y)):
			canvas.draw_rect(Rect2(middle + [-1.0, 0.0, 1.0, 0.0][(y / 2) % 4], area.position.y + y, 1.0, 1.0), INK)
	elif fate == Fate.BETTER and area.size.x >= 7.0:
		var top: float = area.position.y + floorf(area.size.y / 2.0) - 2.0
		var left: float = area.position.x + minf(1.0, floorf((area.size.x - 7.0) / 2.0))
		while left + 7.0 <= area.end.x:
			for x: int in range(7):
				canvas.draw_rect(Rect2(left + x, top + absi(x - 3), 1.0, 1.0), INK)
			left += 12.0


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
				draw_rect(cell, UiType.LIT_COLOR)
			else:
				draw_rect(cell, EMPTY_COLOR)
				draw_rect(cell.grow(-1.0), Color("171b24"))
		if points > CombatLoot.ENHANCE_LIMIT:
			var left: float = CombatLoot.ENHANCE_LIMIT * (SIDE + GAP)
			for y: int in range(int(SIDE)):
				var half: float = 3.0 - absf(y - 3.0)
				draw_rect(Rect2(left + 3.0 - half, y, half * 2.0 + 1.0, 1.0), BONUS_COLOR)


## 파손은 장비를 잃을, 유지는 지금보다 낫지 않아 이전 수치를 지킬, 성공은 지금보다 강해질 확률이다. 셋을 확률만큼 나눈 띠. 0%인 결과는 자리가 없고, 드문 결과도 한눈에 보이게 최소 폭을 준다.
class FateBar extends Control:
	const HEIGHT: float = 12.0
	const NARROWEST: float = 7.0
	var percents: Array[int]

	func _init(chances: Array[int]) -> void:
		percents = chances
		custom_minimum_size.y = HEIGHT
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## 칸마다의 폭. 칸 사이 1을 더하면 띠의 폭과 같다. 최소 폭으로 넘친 만큼은 가장 넓은 칸에서 뺀다.
	static func widths(chances: Array[int], total: float) -> Array[float]:
		var room: float = total - (chances.size() - chances.count(0) - 1)
		var result: Array[float] = []
		for percent: int in chances:
			result.append(0.0 if percent == 0 else maxf(roundf(room * percent / 100.0), NARROWEST))
		result[result.find(result.max())] += room - result.reduce(func(sum: float, width: float) -> float: return sum + width, 0.0)
		return result

	func _draw() -> void:
		var left: float = 0.0
		var parts: Array[float] = widths(percents, size.x)
		for fate: int in range(parts.size()):
			if parts[fate] > 0.0:
				ForgeMarks._paint(self, fate as Fate, Rect2(left, 0.0, parts[fate], HEIGHT))
				left += parts[fate] + 1.0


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
