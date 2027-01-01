class_name CombatDiceGroupTray
extends Control
## 여러 명이 함께 하는 내성굴림을 한 창에 보인다. 맨 위에 모두에게 같은 기준값, 그 아래에 한 명씩 얼굴·주사위·결과를 나란히 둔다.
## 화면에서 왼쪽에 선 유닛부터 놓아 얼굴이 같은 유닛도 자리로 구별한다. 시간·차례·소리는 CombatDiceRollView가 맡는다.

const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
const FACE: int = 24
const GOAL_HEIGHT: float = 16.0
const FACE_HEIGHT: float = FACE + 4.0
## 더할 값이 있는 유닛이 하나라도 있으면 모두에게 식 줄을 둔다.
const SUM_HEIGHT: float = 13.0
const WORD_HEIGHT: float = 13.0
const COLUMN: float = 54.0
## 이웃한 결과 말 사이의 틈.
const WORD_GAP: float = 5.0
## 화면 폭에 다 놓을 수 있는 가장 좁은 간격. 주사위끼리 조금 겹친다.
const NARROW_COLUMN: float = 40.0
const PAD: Vector2 = Vector2(6.0, 4.0)
## 창과 굴리는 유닛 사이, 창과 화면 끝 사이의 틈.
const GAP: float = 6.0
## 유닛 그림의 반폭(맵 px). 머리부터 발끝까지의 자리를 덮지 않으려고 쓴다.
const BODY_HALF: float = 18.0
const ICON_SIZE: float = float(CombatUnit.ABILITY_ICON_SIZE)
const ICON_GAP: float = 3.0

var _group: CombatDiceRoll
## 왼쪽에 선 유닛부터의 굴림.
var _rolls: Array[CombatDiceRoll] = []
var _goal: Label
var _sums: Array[Label] = []
var _words: Array[Label] = []
var _frame: int = 0
var _bounce: int = 0
## 멈춘 뒤 지난 시간. 구르는 동안은 음수다.
var _settled: float = -1.0
var _column: float = COLUMN
## 결과 말이 차지하는 줄 수. 영어의 `Absolute Failure`는 한 사람 자리보다 길어 두 줄로 나눈다.
var _word_lines: int = 1
var _rect: Rect2 = Rect2()


func _init() -> void:
	name = "Group"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	material = PIXEL_ART
	visible = false


## 굴리기 시작한다. make_label은 판정 창과 같은 모양의 라벨을 만든다(이름과 부모를 받는다).
func begin(group: CombatDiceRoll, make_label: Callable) -> void:
	_group = group
	_rolls = group.members.duplicate()
	_rolls.sort_custom(func(a: CombatDiceRoll, b: CombatDiceRoll) -> bool: return _ground(a.roller).x < _ground(b.roller).x)
	if _goal == null:
		_goal = make_label.call("Goal", self)
	while _words.size() < _rolls.size():
		_sums.append(make_label.call("Sum%d" % _sums.size(), self))
		var word: Label = make_label.call("Word%d" % _words.size(), self)
		word.add_theme_constant_override("line_spacing", int(WORD_HEIGHT - word.get_theme_font("font").get_height(word.get_theme_font_size("font_size"))))
		_words.append(word)
	_goal.text = group.goal_text()
	_goal.show()
	for index: int in range(_words.size()):
		_sums[index].visible = index < _rolls.size()
		_words[index].visible = index < _rolls.size()
		_words[index].text = ""
		if index < _rolls.size():
			_sums[index].text = sum_text(_rolls[index].result, false)
			_sums[index].add_theme_color_override("font_color", CombatDiceRollView.NEUTRAL_COLOR)
	_settled = -1.0
	_place_near_rollers()
	show()
	queue_redraw()


func settle() -> void:
	_settled = 0.0
	for index: int in range(_rolls.size()):
		var result: CombatChecks.RollResult = _rolls[index].result
		var color: Color = CombatDiceRollView.SUCCESS_COLOR if result.success else CombatDiceRollView.FAILURE_COLOR
		_sums[index].text = sum_text(result, true)
		_sums[index].add_theme_color_override("font_color", color)
		_words[index].text = _wrap(result_word(result))
		_words[index].add_theme_color_override("font_color",
			CombatDiceRollView.ABSOLUTE_COLOR if result.face == CombatChecks.Face.ABSOLUTE_SUCCESS else color)
	_place_labels()
	queue_redraw()


## 굴러가는 그림과 튀는 높이, 멈춘 뒤 지난 시간을 받아 다시 그린다.
func advance(frame: int, bounce: int, settled: float) -> void:
	_frame = frame
	_bounce = bounce
	if _settled >= 0.0:
		_settled = settled
	queue_redraw()


func clear() -> void:
	_group = null
	_rolls.clear()
	hide()


## 창의 자리(화면 논리 좌표).
func rect() -> Rect2:
	return _rect


## 저항했는지. 누가 굴렸든 `성공`이라 적으면 스킬이 성공했다는 말로 읽히므로 내성굴림의 말을 쓴다.
static func result_word(result: CombatChecks.RollResult) -> String:
	if result.face == CombatChecks.Face.NORMAL:
		return TranslationServer.tr("저항") if result.success else TranslationServer.tr("실패")
	return CombatDiceRollView.grade_word(CombatDiceRollView.grade(result))


## 주사위 아래의 짧은 식. 눈은 바로 위 주사위에 있어 되풀이하지 않는다. 더할 값이 없거나 절대면이면 비운다.
static func sum_text(result: CombatChecks.RollResult, is_settled: bool) -> String:
	var added: int = result.added()
	if added == 0 or (is_settled and result.face != CombatChecks.Face.NORMAL):
		return ""
	return "%+d = %d" % [added, result.total] if is_settled else "%+d" % added


## 한 사람 자리보다 긴 말은 띄어쓰기에서 줄을 바꾼다. 옆 사람의 결과와 겹치지 않는다.
func _wrap(word: String) -> String:
	return word.replace(" ", "\n") if _word_width(word) > COLUMN else word


func _word_width(word: String) -> float:
	return _words[0].get_theme_font("font").get_multiline_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1,
		_words[0].get_theme_font_size("font_size")).x


## 주사위 아래 글자 자리의 높이. 결과를 미리 알리지 않게 누가 절대면인지와 상관없이 가장 긴 말에 맞춘다. 절대면은 식을 비우므로 그 줄까지 쓴다.
func _text_height() -> float:
	return maxf((SUM_HEIGHT if _has_sums() else 0.0) + WORD_HEIGHT, WORD_HEIGHT * _word_lines)


func _ground(unit: CombatUnit) -> Vector2:
	if not is_instance_valid(unit) or not unit.is_inside_tree():
		return Vector2.ZERO
	return unit.get_global_transform_with_canvas() * Vector2(0.0, unit.floor_offset_y)


func _has_sums() -> bool:
	return _rolls.any(func(roll: CombatDiceRoll) -> bool: return roll.result.added() != 0)


func _size() -> Vector2:
	var icon: float = ICON_SIZE + ICON_GAP if _group.ability >= 0 else 0.0
	return Vector2(maxf(_column * _rolls.size(), _goal.get_minimum_size().x + icon),
		GOAL_HEIGHT + FACE_HEIGHT + DiceArt.SIDE + _text_height()) + PAD * 2.0


## 유닛이 화면에서 차지하는 자리. 화면에 없으면 비어 있다.
static func _body_rect(unit: CombatUnit) -> Rect2:
	if not is_instance_valid(unit) or not unit.is_inside_tree():
		return Rect2()
	var top: float = unit.floor_offset_y + unit.get_status_label_y()
	return unit.get_global_transform_with_canvas() * Rect2(-BODY_HALF, top, BODY_HALF * 2.0, unit.floor_offset_y + 8.0 - top)


## 굴리는 유닛들이 차지하는 자리.
func _rollers_rect() -> Rect2:
	var bounds: Rect2 = Rect2()
	for roll: CombatDiceRoll in _rolls:
		var body: Rect2 = _body_rect(roll.roller)
		if body.has_area():
			bounds = bounds.merge(body) if bounds.has_area() else body
	return bounds


## 굴리지 않는 유닛들의 자리. 스킬을 쓴 유닛이 여기에 든다.
func _bystander_rects() -> Array[Rect2]:
	var bodies: Array[Rect2] = []
	for node: Node in _rolls[0].roller.get_parent().get_children():
		var unit: CombatUnit = node as CombatUnit
		if unit != null and unit.hit_points > 0 and not _group.includes(unit):
			bodies.append(_body_rect(unit))
	return bodies


## 유닛들의 위, 아래, 오른쪽, 왼쪽. 먼저 가운데에 맞추고, 그래도 다른 유닛을 가리면 창의 절반만큼 비켜 본다.
static func _spots(bounds: Rect2, panel: Vector2) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	for shift: float in [0.0, 0.5, -0.5]:
		var center: Vector2 = bounds.get_center() + panel * (shift - 0.5)
		spots.append_array([Vector2(center.x, bounds.position.y - GAP - panel.y), Vector2(center.x, bounds.end.y + GAP),
			Vector2(bounds.end.x + GAP, center.y), Vector2(bounds.position.x - GAP - panel.x, center.y)])
	return spots


## 유닛들의 위, 아래, 오른쪽, 왼쪽 가운데 다른 유닛을 가장 적게 가리는 곳에 둔다. 모두 막히면 화면 가운데 위의 정해진 자리다. 굴리는 동안과 결과를 보이는 동안 움직이지 않는다.
func _place_near_rollers() -> void:
	var screen: Rect2 = get_viewport_rect().grow(-GAP)
	# 나올 수 있는 가장 긴 말에 자리를 맞춘다. 굴리기 전에 정하므로 창의 크기가 결과를 미리 알리지 않는다.
	var widest: float = COLUMN
	_word_lines = 1
	for grade: CombatDiceRollView.Grade in [CombatDiceRollView.Grade.ABSOLUTE_SUCCESS, CombatDiceRollView.Grade.ABSOLUTE_FAILURE]:
		var word: String = _wrap(CombatDiceRollView.grade_word(grade))
		_word_lines = maxi(_word_lines, word.count("\n") + 1)
		widest = maxf(widest, _word_width(word) + WORD_GAP)
	_column = clampf((screen.size.x - PAD.x * 2.0) / _rolls.size(), NARROW_COLUMN, widest)
	var panel: Vector2 = _size()
	var bounds: Rect2 = _rollers_rect()
	var blocked: Array[Rect2] = (get_parent() as CombatDiceRollView).blocked_rects()
	_rect = Rect2(Vector2(screen.get_center().x - panel.x * 0.5, CombatDiceRollView.OFFSCREEN_TOP).round(), panel)
	if bounds.has_area():
		var bystanders: Array[Rect2] = _bystander_rects()
		var fewest: int = bystanders.size() + 1
		for spot: Vector2 in _spots(bounds, panel):
			# 가운데를 맞추느라 화면 끝에 걸리면 그만큼만 옮긴다. 유닛을 덮게 되면 다음 자리를 본다.
			var placed: Rect2 = Rect2(spot.clamp(screen.position, screen.end - panel).round(), panel)
			if placed.intersects(bounds) or blocked.any(func(area: Rect2) -> bool: return area.intersects(placed)):
				continue
			var hidden: int = bystanders.filter(func(body: Rect2) -> bool: return body.intersects(placed)).size()
			if hidden < fewest:
				fewest = hidden
				_rect = placed
	_place_labels()


func _column_left(index: int) -> float:
	return _rect.position.x + roundf((_rect.size.x - _column * _rolls.size()) * 0.5 + _column * index)


func _place_labels() -> void:
	var top: float = _rect.position.y + PAD.y
	var icon: float = ICON_SIZE + ICON_GAP if _group.ability >= 0 else 0.0
	_place(_goal, _rect.get_center().x + icon * 0.5, top, GOAL_HEIGHT)
	var die_end: float = top + GOAL_HEIGHT + FACE_HEIGHT + DiceArt.SIDE
	var sum_height: float = SUM_HEIGHT if _has_sums() else 0.0
	for index: int in range(_rolls.size()):
		var center: float = _column_left(index) + _column * 0.5
		_place(_sums[index], center, die_end, sum_height)
		# 두 줄짜리는 비어 있는 식 줄부터 쓴다.
		var lines: int = _words[index].text.count("\n") + 1
		_place(_words[index], center, die_end + (sum_height if lines == 1 else 0.0), WORD_HEIGHT * lines)


static func _place(label: Label, center: float, top: float, height: float) -> void:
	label.size = label.get_minimum_size()
	label.position = Vector2(roundf(center - label.size.x * 0.5), roundf(top + (height - label.size.y) * 0.5))


func _draw() -> void:
	if _group == null:
		return
	draw_rect(_rect, CombatDiceRollView.BACKDROP_FILL)
	draw_rect(_rect, CombatDiceRollView.BACKDROP_BORDER, false, 1.0)
	var top: float = _rect.position.y + PAD.y
	if _group.ability >= 0:
		draw_texture_rect(CombatUnit.ability_icon(_group.ability as CombatUnit.Ability),
			Rect2(Vector2(_goal.position.x - ICON_GAP - ICON_SIZE, roundf(top + (GOAL_HEIGHT - ICON_SIZE) * 0.5)), Vector2.ONE * ICON_SIZE), false)
	for index: int in range(_rolls.size()):
		_draw_roll(_rolls[index], Vector2(_column_left(index), top + GOAL_HEIGHT), index)


func _draw_roll(roll: CombatDiceRoll, at: Vector2, index: int) -> void:
	if not is_instance_valid(roll.roller):
		return
	var face: Rect2 = Rect2(Vector2(at.x + roundf((_column - FACE) * 0.5), at.y + 1.0), Vector2.ONE * FACE)
	draw_texture_rect(CombatUnit.face_texture(roll.roller.get_art_id(), not roll.roller.is_ally, FACE), face, false)
	draw_rect(face.grow(0.5), CombatUnit.TEAM_ALLY_COLOR if roll.roller.is_ally else CombatUnit.TEAM_ENEMY_COLOR, false, 1.0)
	var die: Vector2 = Vector2(at.x + roundf((_column - DiceArt.SIDE) * 0.5), at.y + FACE_HEIGHT)
	if _settled < 0.0:
		# 모두 같은 그림으로 구르면 하나를 복사한 것처럼 보여 한 장씩 어긋나게 돌린다.
		draw_texture(DiceArt.rolling(roll.sides, (_frame + index) % DiceArt.ROLLING_FRAMES), die - Vector2(0.0, _bounce))
		return
	var result: CombatChecks.RollResult = roll.result
	var absolute: bool = result.face != CombatChecks.Face.NORMAL
	die += Vector2(CombatDiceRollView.die_offset(result, _settled))
	draw_texture(DiceArt.resting(roll.sides, ("absolute_" if absolute else "") + ("success" if result.success else "failure")), die)
	DiceArt.draw_number(self, roll.sides, result.selected_text(), die)
