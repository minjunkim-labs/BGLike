class_name CombatAimView
extends Node2D
## 겨눈 유닛 머리 위의 겹화살표와, 쏘아도 막힐 때 막는 것 앞까지만 이어지는 점줄. 맵 좌표로 그린다.
## 맞힐 수 있으면 줄을 긋지 않는다. 점줄과 ×는 유닛의 몸과 HP 바를 덮지 않는다.

## 그림 한 텍셀(논리 px). 유닛 그림과 같은 격자에 찍는다.
const TEXEL: float = 0.5
const DOT_COLOR: Color = Color("ffe59a")
const OUTLINE_COLOR: Color = Color("090b0e")
const DANGER_COLOR: Color = Color("ef4444")
const MARK_COLOR: Color = Color("f59e0b")
const EDGE_ALPHA: float = 0.6
## 점 하나의 크기와 점 사이의 간격(논리 px).
const DOT_SIZE: float = 1.0
const DOT_STEP: float = 3.0
## 점줄이 쏘는 손에서 떨어져 시작하는 거리와, 유닛의 윤곽에서 비우는 거리(논리 px).
const START_GAP: float = 4.0
const UNIT_MARGIN: float = 1.5
## ×의 가운데에서 끝까지(논리 px).
const CROSS_REACH: float = 2.5
## 막는 칸의 반 너비와 반 높이(논리 px). ×의 가운데는 이 마름모 안에 둔다.
const CELL_REACH: Vector2i = Vector2i(16, 8)
## 막는 칸 테두리의 절반 높이와 굵기(텍셀). 칸 그림이 64×32 텍셀이다.
const FENCE_ROWS: int = 16
const FENCE_WIDTH: int = 4
const FRAME_RATE: float = 12.0
## 겹화살표 하나의 줄마다 왼쪽·오른쪽으로 벌어진 텍셀. 위에서 아래로 좁아진다.
const CHEVRON_ROWS: int = 5
const CHEVRON_STEP: int = 4
## 머리 위 표시와 겹화살표 사이(논리 px).
const MARK_GAP: float = 2.0
const BOB_FRAMES: Array[int] = [0, 0, 0, 1, 2, 2, 2, 1]
const NO_MARK: Vector2 = Vector2.INF

## 점줄의 양 끝: 쏘는 손과, 막힌 자리.
var from: Vector2
var to: Vector2
## 덮지 않을 유닛들. 그리는 동안 지워질 수 있어 형을 적지 않는다.
var units: Array = []
## 막는 것이 선 칸들의 가운데(맵 좌표).
var fences: Array[Vector2] = []
## 겹화살표가 가리키는 곳(머리 위 표시의 꼭대기). 없으면 NO_MARK다.
var mark: Vector2 = NO_MARK
## 겹화살표 아래쪽의 색. 적이 아군을 노리면 빨강이다.
var mark_color: Color = MARK_COLOR
var blocked: bool = false
## 유닛마다 HP 바와 상태 아이콘이 지금 차지한 자리(맵 좌표).
var _gaps: Array[Rect2] = []
## 한 번 정한 ×의 자리. 유닛이 숨 쉴 때마다 옮겨 다니지 않게 다시 겨눌 때까지 둔다.
var _cross: Vector2 = NO_MARK
## ×의 자리를 이미 찾았는지. 빈자리가 없었어도(NO_MARK) 다시 훑지 않는다.
var _searched: bool = false
## 줄 위에 빈자리가 없어 ×를 막는 칸에 찍었는지. 이때는 점줄이 없다.
var _on_cell: bool = false
## ×를 정할 때 유닛들이 있던 자리. 밀려나는 유닛이 움직이면 ×를 다시 정한다.
var _places: PackedVector2Array = []
static var _cell_spots: Array[Vector2] = []
var _frame: int = 0


func _init() -> void:
	name = "AimView"
	z_index = 4
	hide()


## 겹화살표가 차지하는 높이(논리 px). 위아래로 움직이는 폭까지 센다.
static func mark_height() -> float:
	return MARK_GAP + (CHEVRON_ROWS + CHEVRON_STEP + 1 + 3) * TEXEL


func clear() -> void:
	blocked = false
	mark = NO_MARK
	fences.clear()
	hide()


## start에서 쏜 것이 막는 것(cells는 그 칸들의 가운데)에 닿는 end 앞에서 막힌다.
func block(start: Vector2, end: Vector2, cells: Array[Vector2]) -> void:
	from = start
	to = end
	fences = cells
	blocked = true
	_searched = false
	_wake()


func mark_above(top: Vector2) -> void:
	mark = top
	_wake()


func _wake() -> void:
	show()
	queue_redraw()


## 다시 겨눠도 겹화살표의 움직임이 이어지도록 게임을 켠 뒤의 시간을 본다.
func _process(_delta: float) -> void:
	if not visible:
		return
	var frame: int = int(Time.get_ticks_msec() * FRAME_RATE / 1000.0)
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if blocked:
		for dot: Rect2 in dots():
			draw_rect(dot.grow(TEXEL), Color(OUTLINE_COLOR, EDGE_ALPHA))
			draw_rect(dot, DOT_COLOR)
		for center: Vector2 in fences:
			_draw_fence(center)
		if cross_point() != NO_MARK:
			_draw_cross(cross_point())
	if mark != NO_MARK:
		_draw_mark()


## 쏘는 손에서 × 앞까지의 점들. 유닛이 있는 자리는 뺀다.
func dots() -> Array[Rect2]:
	var result: Array[Rect2] = []
	_find_gaps()
	var cross: Vector2 = cross_point()
	if cross == NO_MARK or _on_cell:
		return result
	var length: float = from.distance_to(cross) - CROSS_REACH - DOT_SIZE
	var travelled: float = START_GAP
	while travelled <= length:
		var texel: Vector2 = (from.move_toward(cross, travelled) / TEXEL).floor()
		var dot: Rect2 = Rect2(texel * TEXEL, Vector2.ONE * DOT_SIZE)
		if not _is_covered(dot):
			result.append(dot)
		travelled += DOT_STEP
	return result


## ×를 찍을 자리. 몸과 HP 바를 덮지 않게 막힌 자리에서 쏘는 쪽으로 물러선다.
## 붙어 섰거나 화면에서 위아래로 겹쳐 빈자리가 없으면 막는 칸 안의 빈자리에 찍고, 그것도 없으면 NO_MARK다.
func cross_point() -> Vector2:
	var places: PackedVector2Array = []
	for unit: Variant in units:
		if is_instance_valid(unit):
			places.append((unit as CombatUnit).position)
	if _searched and places == _places:
		return _cross
	_searched = true
	_places = places
	_on_cell = false
	_find_gaps()
	var length: float = from.distance_to(to)
	while length > START_GAP:
		_cross = from.move_toward(to, length)
		if _is_clear(_cross):
			return _cross
		length -= 1.0
	_on_cell = true
	for center: Vector2 in fences:
		for offset: Vector2 in _spots():
			_cross = center + offset
			if _is_clear(_cross):
				return _cross
	_cross = NO_MARK
	return NO_MARK


## 칸 마름모 안의 자리들. 가운데에서 가까운 것부터다.
static func _spots() -> Array[Vector2]:
	if _cell_spots.is_empty():
		for y: int in range(-CELL_REACH.y, CELL_REACH.y + 1):
			for x: int in range(-CELL_REACH.x, CELL_REACH.x + 1):
				if absf(x) / CELL_REACH.x + absf(y) / CELL_REACH.y <= 1.0:
					_cell_spots.append(Vector2(x, y))
		_cell_spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
	return _cell_spots


## ×가 들어갈 만큼 비었는지.
func _is_clear(point: Vector2) -> bool:
	var box: Rect2 = Rect2(point, Vector2.ZERO).grow(CROSS_REACH)
	for corner: Vector2 in [box.position, point, box.end, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)] as Array[Vector2]:
		if _is_covered(Rect2(corner, Vector2.ZERO).grow(TEXEL)):
			return false
	return true


## 막는 것이 선 칸의 테두리. 물체의 그림 위에 그려 가려지지 않게 하고, 유닛은 덮지 않는다.
func _draw_fence(center: Vector2) -> void:
	for row: int in range(-FENCE_ROWS, FENCE_ROWS):
		var half: int = (FENCE_ROWS - (row if row >= 0 else -row - 1)) * 2
		for column: int in [-half, half - FENCE_WIDTH]:
			var texel: Vector2 = (center / TEXEL).floor() + Vector2(column, row)
			var piece: Rect2 = Rect2(texel * TEXEL, Vector2(FENCE_WIDTH, 1) * TEXEL)
			if not _is_covered(piece):
				draw_rect(piece, DANGER_COLOR)


func _find_gaps() -> void:
	_gaps.clear()
	for unit: Variant in units:
		if is_instance_valid(unit) and (unit as CombatUnit).hit_points > 0 and (unit as CombatUnit).visible:
			var rect: Rect2 = (unit as CombatUnit).overhead_rect()
			rect.position += (unit as CombatUnit).position
			_gaps.append(rect)


## 유닛의 몸이나 머리 위 표시가 있는 자리인지.
func _is_covered(rect: Rect2) -> bool:
	for gap: Rect2 in _gaps:
		if gap.intersects(rect):
			return true
	for unit: Variant in units:
		if is_instance_valid(unit) and (unit as CombatUnit).covers(rect.get_center(), UNIT_MARGIN):
			return true
	return false


## 막힌 자리의 ×.
func _draw_cross(at: Vector2) -> void:
	var center: Vector2i = Vector2i((at / TEXEL).floor())
	var texels: Array[Vector2i] = []
	for step: int in range(-3, 4):
		for side: int in [-1, 1]:
			texels.append(center + Vector2i(step, step * side))
			texels.append(center + Vector2i(step + 1, step * side))
	_draw_texels(texels, DANGER_COLOR)


func _draw_mark() -> void:
	var bob: int = BOB_FRAMES[_frame % BOB_FRAMES.size()]
	var tip: Vector2i = Vector2i((mark / TEXEL).floor()) - Vector2i(0, roundi(MARK_GAP / TEXEL) + bob)
	for layer: int in range(2):
		var texels: Array[Vector2i] = []
		for row: int in range(CHEVRON_ROWS):
			for side: int in [-1, 1]:
				for thick: int in range(2):
					texels.append(tip + Vector2i(side * row, -row - thick - layer * CHEVRON_STEP - layer))
		_draw_texels(texels, mark_color if layer == 0 else DOT_COLOR)


func _draw_texels(texels: Array[Vector2i], tint: Color) -> void:
	for texel: Vector2i in texels:
		draw_rect(Rect2(Vector2(texel - Vector2i.ONE) * TEXEL, Vector2.ONE * TEXEL * 3.0), OUTLINE_COLOR)
	for texel: Vector2i in texels:
		draw_rect(Rect2(Vector2(texel) * TEXEL, Vector2.ONE * TEXEL), tint)
