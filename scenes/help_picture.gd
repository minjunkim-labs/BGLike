class_name HelpPicture
extends Control
## 도움말의 작은 전투 장면. 맵과 같은 바닥·유닛·물체 그림을 맵의 1배 크기로 놓는다.
## `HelpPicture.new(["ggg", "gwg"]).unit("warrior", Vector2i(0, 1)).arrow([...])`처럼 이어 부르고, 부른 순서대로 겹쳐 그린다.

const HALF: Vector2 = Vector2(16, 8)
const FLOOR: Texture2D = preload("res://scenes/combat/art/terrain/floor_tiles.png")
## 바닥 글자가 쓰는 아틀라스 열(map.gd와 같다). h는 높이 2만큼 솟은 풀밭이다.
const COLUMNS: Dictionary[String, int] = {"g": 0, "h": 0, "w": 24}
const UNIT_ART: String = "res://scenes/combat/art/units/%s/idle/%s/%03d.png"
const PROP_ART: String = "res://scenes/combat/art/props/%s.png"
const STATUS_ART: String = "res://scenes/combat/art/icons/statuses/%s.png"
const MOVE_COLOR: Color = Color("3890eb")
const HIT_COLOR: Color = Color("f59e24")
const DANGER_COLOR: Color = Color("ff5a36")
const OIL_COLOR: Color = Color("241d16")
const ARROW_COLOR: Color = Color("f2e9d8")
const EDGE_COLOR: Color = Color("20222e")
const EARTH_COLOR: Color = Color("4a3a2c")
## 앞쪽 칸 아래로 보이는 땅의 두께.
const EARTH: float = 4.0
## h 칸이 솟은 높이.
const HILL: float = 16.0
## 유닛이 숨 쉬는 두 장 그림을 바꾸는 간격(초).
const IDLE_TIME: float = 0.6

var _rows: Array[String]
var _steps: Array[Callable] = []
var _origin: Vector2
var _bounds: Rect2
var _time: float = 0.0


## headroom은 맨 뒤 칸 위로 남길 높이다. 유닛이 맨 뒤 칸에 서면 넉넉히 준다.
func _init(rows: Array[String], headroom: float = 18.0) -> void:
	_rows = rows
	material = UiType.PIXEL_ART
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cell: Vector2i in _cells():
		var tile: Rect2 = Rect2(_at(cell) - HALF, HALF * 2.0)
		_bounds = tile if _bounds.size == Vector2.ZERO else _bounds.merge(tile)
	_bounds = _bounds.grow_individual(0.0, headroom, 0.0, EARTH)
	custom_minimum_size = _bounds.size
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _process(delta: float) -> void:
	var before: int = _frame()
	_time = fmod(_time + delta, IDLE_TIME * 2.0)
	if _frame() != before:
		queue_redraw()


## 칸에 색을 입힌다. 이동은 파랑, 대상은 주황처럼 전투 화면과 같은 색을 준다.
func tiles(cells: Array[Vector2i], color: Color, fill: float = 0.35) -> HelpPicture:
	return _then(func() -> void:
		for cell: Vector2i in cells:
			var points: PackedVector2Array = _diamond(cell, 1.0)
			draw_colored_polygon(points, Color(color, fill))
			points.append(points[0])
			draw_polyline(points, color, 1.0))


func oil(cells: Array[Vector2i]) -> HelpPicture:
	return _then(func() -> void:
		for cell: Vector2i in cells:
			draw_colored_polygon(_diamond(cell, 0.0), Color(OIL_COLOR, 0.8))
			for shine: Vector2 in [Vector2(-6, -2), Vector2(3, 1), Vector2(-2, 3)]:
				draw_rect(Rect2((_place(cell) + shine).floor(), Vector2(4, 1)), Color("8a7350")))


## 모든 칸을 개미지옥 구덩이의 가운데 쪽으로 덮는다.
func antlion() -> HelpPicture:
	return _then(func() -> void:
		for cell: Vector2i in _cells():
			var region: Rect2 = CombatGroundArt.antlion_region(cell, Vector2i.ZERO)
			draw_texture_rect_region(CombatGroundArt.ANTLION_PIT, Rect2(_place(cell) - HALF, HALF * 2.0), region))


func unit(art: String, cell: Vector2i, enemy: bool = false, left: bool = false, alpha: float = 1.0) -> HelpPicture:
	var frames: Array[Texture2D] = []
	for index: int in range(2):
		frames.append(load(UNIT_ART % [art, "left" if left else "right", index]) as Texture2D)
	return _then(func() -> void:
		var at: Vector2 = _place(cell)
		draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 24, Color(CombatUnit.TEAM_ENEMY_COLOR if enemy else CombatUnit.TEAM_ALLY_COLOR, alpha), 2.0)
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(frames[_frame()], Rect2(at - Vector2(16, 28), Vector2(32, 32)), false, Color(1, 1, 1, alpha)))


func prop(art: String, cell: Vector2i, alpha: float = 1.0) -> HelpPicture:
	var texture: Texture2D = load(PROP_ART % art) as Texture2D
	var area: Vector2 = texture.get_size() / 2.0
	return _then(func() -> void:
		draw_texture_rect(texture, Rect2(_place(cell) - Vector2(area.x / 2.0, area.y - 4.0), area), false, Color(1, 1, 1, alpha)))


## 칸 위 머리 높이에 상태 아이콘을 띄운다. lift는 키에 맞춘 높이다.
func status(art: String, cell: Vector2i, lift: float = 42.0) -> HelpPicture:
	var texture: Texture2D = load(STATUS_ART % art) as Texture2D
	return _then(func() -> void:
		draw_texture(texture, (_place(cell) - Vector2(8, lift)).round()))


## 칸 사이를 잇는 화살표. dashed면 밀리거나 굴러가는 움직임이다.
func arrow(cells: Array[Vector2i], color: Color = ARROW_COLOR, dashed: bool = false) -> HelpPicture:
	return _then(func() -> void:
		var points: PackedVector2Array = []
		for cell: Vector2i in cells:
			points.append(_place(cell))
		var heading: Vector2 = (points[-1] - points[-2]).normalized()
		points[-1] -= heading * 3.0
		for paint: Array in [[Color(EDGE_COLOR, 0.85), 4.0], [color, 2.0]]:
			for index: int in range(points.size() - 1):
				if dashed:
					draw_dashed_line(points[index], points[index + 1], paint[0], paint[1], 4.0, false)
				else:
					draw_line(points[index], points[index + 1], paint[0], paint[1])
		var tip: Vector2 = points[-1] + heading * 4.0
		var side: Vector2 = Vector2(-heading.y, heading.x) * 5.0
		draw_colored_polygon(PackedVector2Array([tip + heading * 2.0, tip - heading * 7.0 + side * 1.3, tip - heading * 7.0 - side * 1.3]), EDGE_COLOR)
		draw_colored_polygon(PackedVector2Array([tip, tip - heading * 5.0 + side, tip - heading * 5.0 - side]), color))


## 칸 가운데의 가위표. 갈 수 없는 자리다.
func cross(cell: Vector2i) -> HelpPicture:
	return _then(func() -> void:
		var at: Vector2 = _place(cell)
		for paint: Array in [[EDGE_COLOR, 5.0], [DANGER_COLOR, 3.0]]:
			draw_line(at + Vector2(-6, -6), at + Vector2(6, 6), paint[0], paint[1])
			draw_line(at + Vector2(-6, 6), at + Vector2(6, -6), paint[0], paint[1]))


## 칸 위의 짧은 글자(숫자, 느낌표). 외곽선이 있어 어느 바닥에서도 읽힌다.
func mark(text: String, cell: Vector2i, color: Color = Color.WHITE, lift: float = 0.0) -> HelpPicture:
	return _then(func() -> void:
		var font: Font = get_theme_font("font", "ValueLabel")
		var at: Vector2 = (_place(cell) + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0, 5.0 - lift)).round()
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, EDGE_COLOR)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color))


func _then(step: Callable) -> HelpPicture:
	_steps.append(step)
	return self


func _draw() -> void:
	_origin = (Vector2((size.x - _bounds.size.x) / 2.0, size.y - _bounds.size.y) - _bounds.position).round()
	for cell: Vector2i in _cells():
		var at: Vector2 = _place(cell)
		var depth: Vector2 = Vector2(0, EARTH + _rise(cell))
		draw_colored_polygon(PackedVector2Array([at + Vector2(-HALF.x, 0), at + Vector2(0, HALF.y), at + Vector2(HALF.x, 0),
			at + Vector2(HALF.x, 0) + depth, at + Vector2(0, HALF.y) + depth, at + Vector2(-HALF.x, 0) + depth]), EARTH_COLOR)
		var column: int = COLUMNS[_rows[cell.y][cell.x]]
		var variants: int = 2 if column == COLUMNS["w"] else 4
		column += (cell.x + cell.y) % 2 + (2 * ((cell.x * 3 + cell.y) % 2) if variants == 4 else 0)
		draw_texture_rect_region(FLOOR, Rect2(_place(cell) - HALF, HALF * 2.0), Rect2(column * 64, 0, 64, 32))
	for step: Callable in _steps:
		step.call()


func _cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(_rows.size()):
		for x: int in range(_rows[y].length()):
			cells.append(Vector2i(x, y))
	return cells


func _frame() -> int:
	return int(_time / IDLE_TIME) % 2


func _at(cell: Vector2i) -> Vector2:
	return Vector2(cell.x - cell.y, cell.x + cell.y) * HALF


func _place(cell: Vector2i) -> Vector2:
	return _at(cell) + _origin - Vector2(0, _rise(cell))


func _rise(cell: Vector2i) -> float:
	return HILL if _rows[cell.y][cell.x] == "h" else 0.0


func _diamond(cell: Vector2i, inset: float) -> PackedVector2Array:
	var at: Vector2 = _place(cell)
	var half: Vector2 = HALF - Vector2(inset * 2.0, inset)
	return PackedVector2Array([at + Vector2(0, -half.y), at + Vector2(half.x, 0), at + Vector2(0, half.y), at + Vector2(-half.x, 0)])
