class_name CombatSkillMotion
extends Control
## 스킬 설명 창의 움직이는 작은 그림: 밀기, 끌기, 소환, 휩쓸기, 땅 파도, 점프, 피하기를 맵과 같은 마름모 칸 위에서 되풀이해 보인다.
## 파란 말은 시전자, 빨간 말은 상대, 주황 칸은 맞거나 옮겨지는 칸, 초록 칸은 소환하거나 시전자가 옮겨 가는 칸이다. 규칙과 수치는 글이 말한다.

const SKILLS: Array[String] = ["shove", "bow_bash", "steel_charge", "vine_pull", "stone_fairy", "rock_wall", "crust_wave", "sweep", "jump", "reflex", "moving_shot"]
## 한 번 도는 시간(초)과 초당 그림 수. 도트 그림이라 끊어 움직이고, 그림이 바뀔 때만 다시 그린다.
const LOOP: float = 2.4
const FPS: float = 12.0
const FLOOR_COLOR: Color = Color("2b3444")
const FLOOR_EDGE_COLOR: Color = Color("4a566b")
const HIT_COLOR: Color = Color("f59e0b")
const GOOD_COLOR: Color = Color("4ade80")
const ALLY_COLOR: Color = Color("3b82f6")
const ENEMY_COLOR: Color = Color("ef4444")
const STONE_COLOR: Color = Color("968c79")
const OUTLINE_COLOR: Color = Color("090b0e")
const SPARK_COLOR: Color = Color("ffe59a")
const VINE_COLORS: Array[Color] = [Color("5e7231"), Color("70c76d"), Color("70c76d")]
## 말 그림. #은 외곽선, o는 몸, h는 밝은 면, d는 어두운 면이다.
const PAWN: Array[String] = [
	"...#####...", "..#ohhoo#..", "..#ohooo#..", "..#ooood#..", "..#ooodd#..", "...#ood#...", "..#######..",
	".#ohoooood#", ".#ohoooood#", ".#oooooodd#", ".#oooooodd#", ".#oooooodd#", "..#ooodd#..", "...#####..."
]
const FAIRY: Array[String] = [
	"...#####...", "..#hhooo#..", ".#hoooood#.", ".#o##o##d#.", ".#o##o##d#.", ".#ooooood#.", ".#oooooddd#", "..#######.."
]
const WALL: Array[String] = [
	"..#########..", ".#hhoooooood#", "#hooooodoood#", "#hodooooooodd", "#hoooooooood#", "#oooodoooood#", "#hooooooodod#", "#hodooooooodd",
	"#hoooooooood#", "#ooooodooood#", "#hoooooooodd#", "#oodoooooddd#", ".###########."
]
## 말의 발이 칸 가운데보다 내려오는 높이.
const FOOT: float = 3.0

var _skill: String
var _half: Vector2 = Vector2(18.0, 9.0)
var _cells: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0)]
## 활 후려치기가 상대를 미는 칸 수.
var _push: int
var _origin: Vector2
var _time: float = 0.0


func _init(skill: String, actor: CombatUnit = null) -> void:
	_skill = skill
	_push = CombatActionRules.bash_distance(actor) if skill == "bow_bash" and actor != null else 1
	for far: int in range(2, _push + 1):
		_cells.append(Vector2i(1 + far, 0))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if skill == "sweep":
		_half = Vector2(14.0, 7.0)
		_cells = [Vector2i.ZERO]
		_cells.append_array(CombatSkillGuide.shape(skill, actor).cells)
	elif skill == "crust_wave":
		_half = Vector2(14.0, 7.0)
		_cells.append(Vector2i(3, 0))
	var bounds: Rect2 = Rect2(_at(Vector2.ZERO) - Vector2(PAWN[0].length() / 2.0, PAWN.size() - FOOT), Vector2(PAWN[0].length(), PAWN.size()))
	for cell: Vector2i in _cells:
		bounds = bounds.merge(Rect2(_at(cell) - _half, _half * 2.0))
	_origin = -bounds.position.floor()
	custom_minimum_size = bounds.size.ceil()


func _process(delta: float) -> void:
	show_at(_time + delta)


## 도는 시각을 정한다. 그림이 바뀌는 때에만 다시 그린다.
func show_at(time: float) -> void:
	var before: int = _frame()
	_time = fmod(time, LOOP)
	if _frame() != before:
		queue_redraw()


func _frame() -> int:
	return int(_time * FPS)


func _draw() -> void:
	var now: float = _frame() / FPS
	for cell: Vector2i in _cells:
		_draw_tile(cell, FLOOR_COLOR, FLOOR_EDGE_COLOR)
	match _skill:
		"shove":
			var lunge: float = sin(_progress(now, 0.5, 0.35) * PI) * 0.35
			_draw_tile(Vector2(2, 0), HIT_COLOR.darkened(0.45), HIT_COLOR)
			_draw_piece(Vector2(lunge, 0), PAWN, ALLY_COLOR)
			_draw_piece(Vector2(1.0 + _slide(now, 0.68, 0.3), 0), PAWN, ENEMY_COLOR)
			if now > 0.66 and now < 0.86:
				_draw_spark(Vector2(0.62, 0))
		"bow_bash", "steel_charge":
			var lunge: float = sin(_progress(now, 0.5, 0.35) * PI) * 0.35
			var follow: float = _slide(now, 1.0, 0.3) if _skill == "steel_charge" else 0.0
			for far: int in range(1, _push + 1):
				_draw_tile(Vector2(1 + far, 0), HIT_COLOR.darkened(0.45), HIT_COLOR)
			if _skill == "steel_charge":
				_draw_tile(Vector2(1, 0), GOOD_COLOR.darkened(0.6), GOOD_COLOR)
			_draw_piece(Vector2(maxf(lunge, follow), 0), PAWN, ALLY_COLOR)
			_draw_piece(Vector2(1.0 + _slide(now, 0.68, 0.3 * _push) * _push, 0), PAWN, ENEMY_COLOR)
			if now > 0.66 and now < 0.86:
				_draw_spark(Vector2(0.62, 0))
		"jump":
			var hop: float = _progress(now, 0.6, 0.5)
			_draw_tile(Vector2(2, 0), GOOD_COLOR.darkened(0.6), GOOD_COLOR)
			_draw_piece(Vector2(hop * 2.0, 0), PAWN, ALLY_COLOR, sin(hop * PI) * 9.0)
		"reflex":
			# 맞는 순간에 비켜선다.
			_draw_tile(Vector2.ZERO, GOOD_COLOR.darkened(0.6), GOOD_COLOR)
			_draw_piece(Vector2(1.0 - _slide(now, 0.66, 0.25), 0), PAWN, ALLY_COLOR)
			_draw_piece(Vector2(2.0 - sin(_progress(now, 0.5, 0.5) * PI) * 0.7, 0), PAWN, ENEMY_COLOR)
		"moving_shot":
			var step: float = _progress(now, 1.0, 0.35)
			_draw_tile(Vector2.ZERO, GOOD_COLOR.darkened(0.6), GOOD_COLOR)
			_draw_piece(Vector2(1.0 - step, 0), PAWN, ALLY_COLOR, sin(step * PI) * 5.0)
			_draw_piece(Vector2(2, 0), PAWN, ENEMY_COLOR)
			if now > 0.5 and now < 0.67:
				var arrow: Vector2 = (_at(Vector2(1.35, 0)) + _origin - Vector2(0, 7)).round()
				draw_rect(Rect2(arrow, Vector2(6, 1)), SPARK_COLOR)
			elif now >= 0.67 and now < 0.86:
				_draw_spark(Vector2(1.75, 0))
		"rock_wall":
			_draw_tile(Vector2(1, 0), GOOD_COLOR.darkened(0.6), GOOD_COLOR)
			_draw_piece(Vector2.ZERO, PAWN, ALLY_COLOR)
			_draw_piece(Vector2(1, 0), WALL, STONE_COLOR, 0.0, ceili(_progress(now, 0.6, 0.35) * WALL.size()))
			_draw_piece(Vector2(2, 0), PAWN, ENEMY_COLOR)
		"crust_wave":
			# 솟은 칸이 앞으로 지나가며 상대를 두 칸 싣고 간다.
			var crest: float = 0.5 + _progress(now, 0.5, 0.6) * 3.5
			for index: int in range(1, _cells.size()):
				var rise: float = maxf(0.0, 1.0 - absf(crest - index)) * 0.3 if now >= 0.5 else 0.0
				_draw_tile(Vector2(index - rise, -rise), HIT_COLOR if rise > 0.1 else HIT_COLOR.darkened(0.45), HIT_COLOR)
			_draw_piece(Vector2.ZERO, PAWN, ALLY_COLOR)
			_draw_piece(Vector2(1.0 + _progress(now, 0.6, 0.4) * 2.0, 0), PAWN, ENEMY_COLOR, sin(_progress(now, 0.6, 0.4) * PI) * 4.0)
		"vine_pull":
			var enemy: float = 2.0 - _slide(now, 0.85, 0.4)
			var reach: float = _slide(now, 0.4, 0.25)
			_draw_tile(Vector2(1, 0), HIT_COLOR.darkened(0.45), HIT_COLOR)
			_draw_piece(Vector2.ZERO, PAWN, ALLY_COLOR)
			_draw_piece(Vector2(enemy, 0), PAWN, ENEMY_COLOR)
			if reach > 0.0 and now < 1.55:
				_draw_vine(Vector2(0.3, 0), Vector2(0.3 + (enemy - 0.6) * reach, 0))
		"stone_fairy":
			_draw_tile(Vector2(2, 0), GOOD_COLOR.darkened(0.6), GOOD_COLOR)
			_draw_piece(Vector2.ZERO, PAWN, ALLY_COLOR)
			var rise: float = _progress(now, 0.8, 0.35)
			if rise > 0.0:
				_draw_piece(Vector2(2, 0), FAIRY, STONE_COLOR, sin(rise * PI) * 3.0, ceili(rise * FAIRY.size()))
		"sweep":
			# 모든 적이 한꺼번에 맞는다. 휘두르기 전에도 맞을 칸을 칠해, 어느 순간에 봐도 어디가 맞는지 읽힌다.
			var struck: bool = now >= 0.7 and now < 1.05
			for index: int in range(1, _cells.size()):
				_draw_tile(_cells[index], HIT_COLOR if struck else HIT_COLOR.darkened(0.45), HIT_COLOR)
			_draw_piece(Vector2.ZERO, PAWN, ALLY_COLOR)
		_:
			assert(false, "움직이는 그림이 없는 스킬: " + _skill)


## start에서 시작해 duration 동안 0에서 1로 가는 값.
static func _progress(now: float, start: float, duration: float) -> float:
	return clampf((now - start) / duration, 0.0, 1.0)


## 빠르게 출발해 느려지는 _progress.
static func _slide(now: float, start: float, duration: float) -> float:
	return ease(_progress(now, start, duration), 0.5)


func _at(cell: Vector2) -> Vector2:
	return Vector2(cell.x - cell.y, cell.x + cell.y) * _half


## 마름모 칸 하나. 줄 높이는 0.5 논리px라 두 배 화면에서 한 픽셀이다.
func _draw_tile(cell: Vector2, color: Color, edge: Color) -> void:
	var at: Vector2 = _at(cell) + _origin
	var rows: int = int(_half.y * 4.0) - 2
	for row: int in range(rows):
		var width: float = mini(row, rows - 1 - row) * 2.0 + 1.0
		var y: float = at.y - _half.y + 0.5 + row * 0.5
		draw_rect(Rect2(at.x - width / 2.0, y, width, 0.5), color)
		draw_rect(Rect2(at.x - width / 2.0, y, 1.0, 0.5), edge)
		draw_rect(Rect2(at.x + width / 2.0 - 1.0, y, 1.0, 0.5), edge)


## 말 하나. lift만큼 띄우고, rows가 있으면 위에서 그만큼만 바닥에 붙여 그린다(땅에서 솟는 모습).
func _draw_piece(cell: Vector2, art: Array[String], color: Color, lift: float = 0.0, rows: int = -1) -> void:
	var at: Vector2 = (_at(cell) + _origin - Vector2(art[0].length() / 2.0, art.size() - FOOT + lift)).round()
	var shown: int = art.size() if rows < 0 else rows
	var paints: Dictionary[String, Color] = {"#": OUTLINE_COLOR, "o": color, "h": color.lightened(0.45), "d": color.darkened(0.3)}
	for y: int in range(shown):
		for x: int in range(art[y].length()):
			if art[y][x] != ".":
				draw_rect(Rect2(at.x + x, at.y + y + art.size() - shown, 1.0, 1.0), paints[art[y][x]])


func _draw_spark(cell: Vector2) -> void:
	var at: Vector2 = (_at(cell) + _origin - Vector2(0, 7)).round()
	for ray: Vector2 in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 5), Vector2(5, 5), Vector2(0, -7), Vector2(0, 7)]:
		draw_rect(Rect2(at + ray, Vector2(2, 2)), SPARK_COLOR)
		draw_rect(Rect2(at + (ray * 0.6).round(), Vector2(2, 2)), SPARK_COLOR)


func _draw_vine(from: Vector2, to: Vector2) -> void:
	var start: Vector2 = _at(from) + _origin - Vector2(0, 6)
	var end: Vector2 = _at(to) + _origin - Vector2(0, 6)
	var steps: int = maxi(1, int(start.distance_to(end)))
	for step: int in range(steps + 1):
		draw_rect(Rect2(start.lerp(end, float(step) / steps).round(), Vector2(1, 2)), VINE_COLORS[step % VINE_COLORS.size()])
