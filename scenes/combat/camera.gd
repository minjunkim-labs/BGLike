class_name CombatCamera
extends Camera2D
## 전투 맵 카메라(#393). 휠·트랙패드 집기로 확대/축소, 왼쪽·가운데 버튼 드래그·트랙패드 두 손가락·WASD로 이동, C로 되돌린다.
## 화면 위치는 저장하지 않는다. 스테이지를 만들거나 이어하기로 다시 열면 처음 배율의 맵 가운데로 돌아간다(docs/adr/0002).

## 확대 단계. 1.5배에서도 칸 끝이 화면 픽셀 경계에 남는다. 칸 끝의 맵 좌표가 모두 짝수라 1.5를 곱해도 정수다(docs/adr/0002, #1102).
const ZOOMS: Array[float] = [1.0, 1.5, 2.0, 3.0, 4.0]
## 전투를 열 때와 C로 되돌릴 때의 배율(#1119).
const START_ZOOM: float = 2.0
## 맵 기준점 F를 화면 가운데에서 위로 20 논리px에 둔다(#555, #618). 확대해도 화면에서 같은 거리다.
const FOCUS_OFFSET: Vector2 = Vector2(0, 20)
## WASD 이동 속도(논리 화면 px/초).
const PAN_SPEED: float = 240.0
## 왼쪽 버튼을 누른 채 이보다 멀리(논리 화면 px) 움직이면 클릭이 아니라 맵 끌기다. 트랙패드로 누를 때의 흔들림은 클릭으로 둔다.
const DRAG_THRESHOLD: float = 4.0
## 확대 단계로 다가가는 빠르기. 남은 배율이 초당 이 값의 지수 감쇠로 줄어 약 0.2초에 닿는다(실제 시간).
const ZOOM_RATE: float = 24.0
## 집기가 이 시간(초) 동안 멈추면 손을 뗀 것으로 보고 가까운 확대 단계에 맞춘다. 엔진은 집기의 끝을 알려 주지 않는다.
const PINCH_END: float = 0.15
## 이 배율만큼만 집어도 그 방향의 다음 단계로 간다. 가까운 단계로만 맞추면 짧게 집었을 때 제자리로 돌아간다.
const PINCH_NUDGE: float = 1.1
## Cmd·Ctrl을 누른 두 손가락 이동 1 논리 px의 확대 비율(자연로그). 집기가 없는 매직 마우스로도 확대한다.
const SCROLL_ZOOM: float = 0.01
## 행동 유닛의 칸을 두는 안전 영역(#1102)이 화면 끝에서 떨어진 거리(논리 화면 px). 유닛이 이 안에 들 만큼만 옮긴다.
## 앞의 값은 위아래 HUD가 덮는 높이고, _ZOOMED는 배율을 곱하는 맵 거리다(옆 칸 1.5개 폭, 유닛 키, 칸 반 높이 남짓).
const SAFE_SIDE_ZOOMED: float = 48.0
const SAFE_TOP: float = 75.0
const SAFE_TOP_ZOOMED: float = 28.0
const SAFE_BOTTOM: float = 60.0
const SAFE_BOTTOM_ZOOMED: float = 12.0
## 상대편 유닛이 보이는 영역(#1119)이 화면 끝에서 떨어진 거리. 뜻은 SAFE_*와 같고, 몸이 HUD 밖에 보이는 만큼만 잡아 더 넓다.
const SEEN_SIDE_ZOOMED: float = 24.0
const SEEN_TOP: float = 62.0
const SEEN_TOP_ZOOMED: float = 24.0
const SEEN_BOTTOM: float = 44.0
const SEEN_BOTTOM_ZOOMED: float = 8.0
## 유닛 정보 창 옆에 선 유닛의 몸 반 폭. 배율을 곱한다.
const CARD_SIDE_ZOOMED: float = 12.0
## 유닛이 이미 안전 영역 안이고 옮길 거리가 이보다 짧으면 그대로 둔다(논리 화면 px, 2배에서 칸 하나 반).
## 턴마다 화면이 조금씩 흔들리지 않게 한다. 옮기면 상대편이 더 보일 때는 옮긴다(#1119).
const FRAME_SLACK: float = 96.0
## 턴이 넘어올 때 행동 유닛이 보이는 자리로 옮기는 게임 시간(초). 전체 속도 계수(`PRESENTATION_SPEED`)를 적용하지 않는다(#516 2절).
const TURN_FOCUS_TIME: float = 0.4
## 잠깐 비추기(#1044)가 한 프레임에 줄이는 최대 시간(초).
const GLANCE_MAX_STEP: float = 0.1
## 이동 중 따라잡기: 남은 거리의 비율이 초당 이 값의 지수 감쇠로 줄어든다(게임 시간). 플레이로 조정하는 시작값이다(#516 2절).
const FOLLOW_RATE: float = 10.0
## 남은 화면 거리가 이보다 작으면 목표로 맞추고 멈춘다(논리 px).
const FOLLOW_SNAP: float = 1.0
## 화면 흔들림(#982) 한 칸의 기본 시간(초). 전체 속도 계수로 늘어나고 게임 시간을 따른다.
const SHAKE_STEP_TIME: float = 0.03
## 흔들림 칸마다 화면을 옮기는 방향. 세기(정수 논리 px)를 곱하고, 마지막 칸은 0이라 제자리로 돌아온다.
const SHAKE_PATTERN: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i.ZERO]

## 맵 위에서 왼쪽 버튼을 끌지 않고 떼었다. 누른 맵 자리가 지금 화면에 있는 곳을 position으로 준다. battle.tscn이 Battle의 클릭 처리로 잇는다.
signal map_clicked(event: InputEventMouseButton)

## 맵 칸 좌표(소수)에서 맵 좌표로. 기준점을 맵 칸 범위 안에 묶을 때 쓴다.
var _grid: Transform2D
var _last_cell: Vector2
## 화면 기준점에 둘 맵 좌표. 반올림 전 값이라 느린 드래그도 잃지 않는다.
var _focus: Vector2
## 맵을 끌고 있는 버튼. 끌지 않으면 NONE이다.
var _drag_button: MouseButton = MOUSE_BUTTON_NONE
## 왼쪽 버튼을 누르고 아직 끌지 않은 동안의 누름 이벤트.
var _pressed: InputEventMouseButton
## 왼쪽 버튼을 누른 맵 자리. 떼기 전에 카메라가 움직여도 누를 때 본 칸을 고른다.
var _pressed_world: Vector2
## 다가가는 확대 단계(ZOOMS의 값). 움직이는 동안만 zoom과 다르다.
var _zoom_target: float = START_ZOOM
## 확대하는 동안 제자리에 두는 화면 자리(뷰포트 좌표).
var _zoom_point: Vector2
## 집기가 끝났다고 볼 때까지 남은 시간(초). 집기를 시작할 때 가려던 단계와 그때의 배율.
var _pinch_left: float = 0.0
var _pinch_from: float = START_ZOOM
var _pinch_start: float = START_ZOOM
## Cmd·Ctrl 쓸기로 확대하는 중이다. 쓸기의 관성이 남은 채 키를 떼도 이동으로 바뀌지 않는다.
var _scroll_zooming: bool = false
## 한 칸보다 작은 휠 값이 쌓인 양(줄). 한 줄이 되면 한 단계 바꾼다.
var _wheel_lines: float = 0.0
## 따라가는 행동 유닛(#516). null이면 따라가지 않는다.
var _followed: CombatUnit
## 따라가는 턴의 순환 번호. 혼자인 유닛은 다음 순환에도 같은 유닛으로 턴을 받으므로 유닛과 함께 본다.
var _followed_round: int = 0
## 턴이 시작될 때 상대편 유닛이 선 자리(맵 좌표). 그 턴 동안 바꾸지 않아 상대가 움직여도 화면이 다시 흔들리지 않는다(#1119).
var _rivals: Array[Vector2] = []
## 플레이어가 턴을 끝내 맵 가운데로 가는 중이다. 도착하거나 아군 차례가 되거나 플레이어가 화면을 움직이면 끝난다.
## 첫 적이 할 일 없이 바로 차례를 넘기면 다음 적의 차례에 이어서 간다.
var _centering: bool = false
## 플레이어가 화면을 직접 움직였다. 그 유닛의 턴이 끝날 때까지 따라잡기(2)를 끈다.
var _hand_moved: bool = false
## 턴 이동(1)의 진행. 시작 화면 기준점·끝 목표·처음 목표 점(바뀌면 유닛이 움직이기 시작한 것)·지난 시간.
var _turning: bool = false
var _turn_from: Vector2
var _turn_to: Vector2
var _turn_goal: Vector2
var _turn_elapsed: float = 0.0
## 이동 중 따라잡기(2)가 목표 자리에 닿기 전이다.
var _catching_up: bool = false
## 잠깐 비추기(#1044)가 끝날 때까지 남은 시간(초). 0보다 크면 따라가기보다 먼저다.
var _glance_left: float = 0.0
## 잠깐 비추기를 시작하기 전의 기준점. 턴이 넘어가 비추기를 멈추면 이 자리로 바로 돌아간다.
var _glance_home: Vector2
## 튜토리얼 안내 창이 덮는 아래 끝(화면 위에서 잰 논리 px, 없으면 0). 유닛이 그 아래에 보이게 위쪽 영역을 줄인다.
var top_covered: float = 0.0
## 행동 유닛의 정보 창이 덮는 자리(논리 화면 px, 없으면 빈 값). 능력치와 걸린 효과가 늘 보여 창이 커서, 유닛이 그 뒤로 들어가면 비켜 비춘다.
## 창의 크기는 턴이 넘어온 다음 프레임에 정해지므로, 턴 이동 중에 바뀌면 도착할 자리를 다시 잡는다.
var card: Rect2:
	set(value):
		if card == value:
			return
		card = value
		if _turning and _glance_left <= 0.0 and is_instance_valid(_followed):
			_turn_to = _framed_focus(_turn_goal)
## 진행 중인 흔들림의 세기(논리 px, 0이면 없음)와 지난 게임 시간.
var _shake_strength: int = 0
var _shake_elapsed: float = 0.0
## 지금 화면에 실제로 들어간 흔들림(논리 px). shake()를 부른 프레임에는 아직 화면이 옮겨지지 않아 shake_offset()과 다르고,
## 꽉 채우기의 소수 배율에서는 화면 픽셀에 맞춘 만큼 다르다.
var applied_shake: Vector2 = Vector2.ZERO


## 새 맵의 칸 범위로 처음 배율의 맵 가운데에 둔다.
func frame(map: TileMapLayer, map_size: Vector2i) -> void:
	var origin: Vector2 = map.map_to_local(Vector2i.ZERO)
	_grid = Transform2D(map.map_to_local(Vector2i.RIGHT) - origin, map.map_to_local(Vector2i.DOWN) - origin, origin)
	_last_cell = Vector2(map_size - Vector2i.ONE)
	_drag_button = MOUSE_BUTTON_NONE
	_pressed = null
	_followed = null
	_rivals.clear()
	_hand_moved = false
	_centering = false
	_stop_following()
	_glance_left = 0.0
	_shake_strength = 0
	# 창 크기가 바뀌면 화면 가운데가 0.5 논리 px 움직일 수 있어 원점을 다시 맞춘다.
	if not get_viewport().size_changed.is_connected(_apply):
		get_viewport().size_changed.connect(_apply)
	_home()


## C 키: 처음 배율과 맵 가운데로 되돌린다. 플레이어의 손 조작이라 따라가기를 멈춘다.
func reset() -> void:
	_take_over()
	_home()


func _home() -> void:
	zoom = Vector2.ONE * START_ZOOM
	_zoom_target = START_ZOOM
	_pinch_left = 0.0
	_wheel_lines = 0.0
	_focus = _map_center()
	_apply()


## 플레이어가 화면을 직접 움직이기 시작했다. 진행 중인 따라가기와 비추기를 멈춘다.
func _take_over() -> void:
	_hand_moved = true
	_centering = false
	_stop_following()
	_glance_left = 0.0


func pan(screen_delta: Vector2) -> void:
	_take_over()
	_focus += screen_delta / zoom.x
	_apply()


## screen_point(뷰포트 좌표) 아래의 맵 위치를 그대로 둔 채 확대 단계를 step만큼 바꾼다. 약 0.2초에 걸쳐 다가간다.
func zoom_at(screen_point: Vector2, step: int) -> void:
	_take_over()
	_zoom_target = ZOOMS[clampi(ZOOMS.find(_zoom_target) + step, 0, ZOOMS.size() - 1)]
	_zoom_point = screen_point
	_pinch_left = 0.0


## 집기: 손가락을 따라 factor만큼 바로 확대한다. 손을 떼면 확대 단계로 맞춘다.
func pinch(screen_point: Vector2, factor: float) -> void:
	_take_over()
	if _pinch_left <= 0.0:
		_pinch_from = _zoom_target
		_pinch_start = zoom.x
	_pinch_left = PINCH_END
	_zoom_point = screen_point
	_set_zoom(clampf(zoom.x * factor, ZOOMS[0], ZOOMS[-1]))
	_zoom_target = _settled_zoom()


## 다가가던 확대 단계에 바로 맞춘다. 멈춘 화면은 언제나 ZOOMS의 배율이다(docs/adr/0002).
func finish_zoom() -> void:
	_pinch_left = 0.0
	if zoom.x != _zoom_target:
		_set_zoom(_zoom_target)


## 집기를 멈춘 배율에서 갈 단계. 가장 가까운 단계이되, PINCH_NUDGE만큼 집었으면 적어도 한 단계는 바꾼다.
## 단계로 다가가던 중에 이어 집으면 집는 방향과 반대쪽 단계로는 가지 않는다.
func _settled_zoom() -> float:
	var nearest: float = ZOOMS[0]
	for level: float in ZOOMS:
		if absf(log(zoom.x / level)) < absf(log(zoom.x / nearest)):
			nearest = level
	var index: int = ZOOMS.find(_pinch_from)
	if zoom.x > _pinch_start:
		nearest = maxf(nearest, _pinch_from)
		if nearest == _pinch_from and zoom.x >= _pinch_from * PINCH_NUDGE:
			return ZOOMS[mini(index + 1, ZOOMS.size() - 1)]
	elif zoom.x < _pinch_start:
		nearest = minf(nearest, _pinch_from)
		if nearest == _pinch_from and zoom.x <= _pinch_from / PINCH_NUDGE:
			return ZOOMS[maxi(index - 1, 0)]
	return nearest


func _set_zoom(value: float) -> void:
	var from_focus: Vector2 = _zoom_point - (get_viewport_rect().size / 2.0 - FOCUS_OFFSET)
	var world: Vector2 = _focus + from_focus / zoom.x
	zoom = Vector2.ONE * value
	_focus = world - from_focus / value
	_apply()


## 확대를 실제 시간 delta초만큼 진행한다.
func _advance_zoom(delta: float) -> void:
	if _pinch_left > 0.0:
		_pinch_left -= delta
		return
	if zoom.x == _zoom_target:
		return
	var rest: float = log(zoom.x / _zoom_target) * exp(-ZOOM_RATE * delta)
	_set_zoom(_zoom_target if absf(rest) < 0.01 else _zoom_target * exp(rest))


## 플레이어가 턴을 끝냈다. 적에게 차례가 넘어가면 가까이 있어도 맵 가운데로 돌아간다.
func center_after_turn() -> void:
	_centering = true


## 따라갈 행동 유닛과 그 턴의 순환 번호(`CombatTurns.round_number`)를 알린다(#516 2절). 유닛이나 순환이 바뀔 때만 새로 시작한다:
## 손 조작 표시를 지우고, 화면이 유닛을 담는 자리(`_framed_focus`)와 다르면 턴 이동(1)을 연다.
## null(전투 시작 전·전투 끝·전투 불능)이면 따라가지 않고 진행 중인 따라가기도 멈춘다.
## units에서 살아 있는 상대편을 골라 가까운 순서로 화면에 함께 담는다(#1119).
func follow_turn(unit: CombatUnit, round_number: int, units: Array[CombatUnit] = []) -> void:
	if unit == _followed and round_number == _followed_round:
		return
	finish_zoom()
	_followed = unit
	_followed_round = round_number
	_rivals.clear()
	for other: CombatUnit in units:
		if unit != null and other.is_ally != unit.is_ally and other.hit_points > 0:
			_rivals.append(_surface_point(other))
	_hand_moved = false
	_centering = _centering and unit != null and not unit.is_ally
	if _glance_left > 0.0:
		if unit == null:
			# 전투가 끝나 행동 유닛이 없어져도 마지막 일격 비추기(#1044)는 그대로 둔다.
			return
		# 보스 등장 비추기 중에 턴이 넘어가면 비추기를 멈추고 비추기 전 자리로 바로 돌아간다.
		# 천천히 되돌아가면 그동안 뜬 다음 턴의 팝업이 움직이는 화면을 따라 HUD로 밀려 들어간다.
		_glance_left = 0.0
		_turning = false
		_focus = _glance_home
		_apply()
	_stop_following()
	# 창은 아직 앞 유닛의 크기다. 새 유닛의 크기는 다음 프레임에 들어온다.
	card = Rect2()
	if unit != null and (_centering or _off_frame()):
		_turning = true
		_turn_elapsed = 0.0
		_turn_from = _focus
		_turn_goal = _target_point()
		_turn_to = _framed_focus(_turn_goal)


## 다음 follow_turn()이 같은 유닛이어도 자리를 다시 잰다. 전투 도중 안내 창이 생겨 유닛을 가릴 수 있을 때 부른다.
func follow_again() -> void:
	_followed = null


## 유닛을 잠깐 비춘다(#1044 마지막 일격·보스 등장). 턴 이동과 같은 곡선으로 옮긴 뒤 hold초 머문다.
## 그동안 행동 유닛 따라가기는 쉰다. 픽셀 격자를 지키려고 확대는 바꾸지 않고 기준점만 옮긴다.
func glance_at(unit: CombatUnit, hold: float) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var point: Vector2 = (get_parent() as Node2D).to_local(unit.to_global(Vector2(0, unit.floor_offset_y)))
	finish_zoom()
	_catching_up = false
	_glance_home = _focus
	_turning = true
	_turn_elapsed = 0.0
	_turn_from = _focus
	_turn_goal = point
	_turn_to = _clamp_focus(point)
	_glance_left = TURN_FOCUS_TIME + hold


## 잠깐 비추기가 진행 중인지.
func is_glancing() -> bool:
	return _glance_left > 0.0


## 화면을 strength 정수 논리 px로 짧게 흔든다(#982). 표시만 하고 전투 진행은 기다리지 않는다.
## 흔드는 중에 다시 오면 세기만 큰 쪽으로 두고 시간은 늘리지 않는다. 4배속에서 겹쳐도 계속 흔들리지 않는다.
func shake(strength: int) -> void:
	if strength <= 0 or not GameSettings.shake_enabled:
		return
	if _shake_strength == 0:
		_shake_elapsed = 0.0
	_shake_strength = maxi(_shake_strength, strength)


## 지금 흔들림이 화면을 옮긴 거리(논리 px). 끝나면 0이다.
func shake_offset() -> Vector2i:
	if _shake_strength == 0:
		return Vector2i.ZERO
	var index: int = int(_shake_elapsed / CombatPresentation.duration(SHAKE_STEP_TIME))
	return SHAKE_PATTERN[mini(index, SHAKE_PATTERN.size() - 1)] * _shake_strength


## 턴 이동(1)이 진행 중인지. 적 턴의 첫 행동 전 멈춤이 이것을 기다린다.
func is_turning() -> bool:
	return _turning


## 진행 중인 턴 이동(1)이 끝날 때까지 화면 속 맵이 옮겨 갈 거리(논리 화면 px). 없으면 0이다.
func turn_shift() -> Vector2:
	return (_focus - _turn_to) * zoom.x if _turning else Vector2.ZERO


## 따라가기를 delta(게임 시간 초)만큼 진행한다. 4배속에서는 delta가 4배라 같은 규칙이 실제로 더 빨리 돈다.
func advance(delta: float) -> void:
	_advance_shake(delta)
	if _glance_left > 0.0:
		# 마지막 일격의 느린 화면(Engine.time_scale < 1)에서도 실제 시간으로 옮긴다.
		var glance_delta: float = delta / Engine.time_scale if Engine.time_scale > 0.0 and Engine.time_scale < 1.0 else delta
		# 남은 시간은 실제로 흐른 만큼 줄여서, 느린 프레임에서도 함께 뜨는 이름표(게임 시간)와 같이 끝난다.
		_glance_left = maxf(0.0, _glance_left - glance_delta)
		if _turning:
			# 카메라 이동만 한 프레임 상한을 둔다. 프레임이 튀어도 비추기를 한 번에 건너뛰지 않는다(#799와 같은 값).
			_turn_elapsed += minf(glance_delta, GLANCE_MAX_STEP)
			var glance_ratio: float = clampf(_turn_elapsed / TURN_FOCUS_TIME, 0.0, 1.0)
			_focus = _turn_from.lerp(_turn_to, sin(glance_ratio * PI / 2.0))
			_turning = glance_ratio < 1.0
			_apply()
		if _glance_left > 0.0:
			return
		# 다 비췄으면 행동 유닛이 화면 밖일 때 다시 따라잡는다.
		_catching_up = is_instance_valid(_followed)
	if not is_instance_valid(_followed):
		_followed = null
		_stop_following()
		return
	var goal: Vector2 = _target_point()
	if _turning and not goal.is_equal_approx(_turn_goal):
		# 턴 이동 중 유닛이 움직이기 시작했다. 그 자리에서 멈추고 지금 카메라 위치에서 이어 따라잡는다.
		_turning = false
		_catching_up = true
	if _turning:
		_turn_elapsed += delta
		var ratio: float = clampf(_turn_elapsed / TURN_FOCUS_TIME, 0.0, 1.0)
		_focus = _turn_from.lerp(_turn_to, sin(ratio * PI / 2.0))
		_turning = ratio < 1.0
		_centering = _centering and _turning
		_apply()
		return
	if _hand_moved:
		return
	if not _catching_up and not _off_frame():
		return
	_catching_up = true
	var target: Vector2 = _framed_focus(goal)
	var remaining: Vector2 = target - _focus
	if remaining.length() * zoom.x < FOLLOW_SNAP:
		_catching_up = false
		if remaining != Vector2.ZERO:
			_focus = target
			_apply()
		return
	_focus += remaining * (1.0 - exp(-FOLLOW_RATE * delta))
	_apply()


func _advance_shake(delta: float) -> void:
	if _shake_strength == 0:
		return
	_shake_elapsed += delta
	if _shake_elapsed >= CombatPresentation.duration(SHAKE_STEP_TIME) * SHAKE_PATTERN.size():
		_shake_strength = 0
	_apply()


func _stop_following() -> void:
	_turning = false
	_catching_up = false


## 행동 유닛 칸 윗면 가운데 점(카메라와 같은 맵 좌표). 점프로 그림이 뜨는 높이(`body_offset_y`)는 넣지 않는다.
func _target_point() -> Vector2:
	return _surface_point(_followed)


func _surface_point(unit: CombatUnit) -> Vector2:
	return (get_parent() as Node2D).to_local(unit.to_global(Vector2(0, unit.floor_offset_y)))


## 지금 화면이 행동 유닛을 담는 자리에서 벗어났는지.
func _off_frame() -> bool:
	var point: Vector2 = _target_point()
	var target: Vector2 = _framed_focus(point)
	var remaining: float = (target - _focus).length() * zoom.x
	if remaining <= FRAME_SLACK and _outside_safe(point, _focus) == Vector2.ZERO and not _behind_card(point, _focus) \
			and _seen_rivals(_focus) >= _seen_rivals(target):
		return false
	return remaining >= FOLLOW_SNAP


## 행동 유닛의 칸(point)을 담는 기준점(#1102, #1119). 적이면 맵 가운데를 F에 두고, 아군이면 유닛을 F에 두되 맵이 화면보다 큰 만큼만 맵 가운데에서 벗어난다.
## 거기서 유닛이 안전 영역에 들 만큼 옮기고, 가까운 상대편부터 보이는 영역에 함께 들 만큼만 더 옮긴다.
## 상대편을 담으려고 유닛이 안전 영역을 벗어나도 보이는 영역에는 남긴다. 함께 담을 수 없는 상대는 건너뛴다.
## 유닛을 늘 F에 두면 맵 끝의 유닛에서 화면 절반이 맵 바깥이 되고 반대쪽 적이 화면 밖으로 나간다.
func _framed_focus(point: Vector2) -> Vector2:
	var center: Vector2 = _map_center()
	# 첫 칸~마지막 칸 가운데가 이루는 마름모의 반 크기.
	var reach: Vector2 = (_grid.x.abs() * _last_cell.x + _grid.y.abs() * _last_cell.y) / 2.0
	var spare: Vector2 = (reach - get_viewport_rect().size / 2.0 / zoom.x).max(Vector2.ZERO)
	# 적의 턴에는 맵 전체를 지켜보므로 맵 가운데를 떠나지 않고, 적이 안전 영역 밖일 때만 옮긴다.
	if not _followed.is_ally:
		spare = Vector2.ZERO
	var focus: Vector2 = center + (point - center).clamp(-spare, spare)
	focus += _outside_safe(point, focus) / zoom.x
	# 행동 유닛이 보이는 영역에 드는 기준점의 범위. 상대편을 하나씩 더할 때마다 좁아진다.
	var seen: Rect2 = _seen_area()
	var low: Vector2 = point - seen.end / zoom.x
	var high: Vector2 = point - seen.position / zoom.x
	var rivals: Array[Vector2] = _rivals.duplicate()
	rivals.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(point) < b.distance_squared_to(point))
	for rival: Vector2 in rivals:
		var rival_low: Vector2 = low.max(rival - seen.end / zoom.x)
		var rival_high: Vector2 = high.min(rival - seen.position / zoom.x)
		if rival_low.x <= rival_high.x and rival_low.y <= rival_high.y:
			low = rival_low
			high = rival_high
	return _beside_card(point, _clamp_focus(focus.clamp(low, high)))


## 기준점이 focus일 때 보이는 영역에 드는 상대편 수. 경계의 반올림 오차는 1 논리 px까지 받는다.
func _seen_rivals(focus: Vector2) -> int:
	var seen: Rect2 = _seen_area().grow(1.0)
	return _rivals.filter(func(rival: Vector2) -> bool: return seen.has_point((rival - focus) * zoom.x)).size()


## 기준점이 focus일 때 point가 안전 영역을 벗어난 거리(논리 화면 px). 안이면 0이다.
func _outside_safe(point: Vector2, focus: Vector2) -> Vector2:
	var safe: Rect2 = _safe_area()
	var from_anchor: Vector2 = (point - focus) * zoom.x
	return from_anchor - from_anchor.clamp(safe.position, safe.end)


## 기준점이 focus일 때 point에 선 유닛의 몸이 유닛 정보 창 뒤에 있는지.
func _behind_card(point: Vector2, focus: Vector2) -> bool:
	return _card_zone(Vector2(CARD_SIDE_ZOOMED, SEEN_TOP_ZOOMED)).has_point((point - focus) * zoom.x)


## 유닛이 유닛 정보 창 뒤에 있으면 왼쪽이나 아래 가운데 덜 옮기는 쪽으로 빼낸 기준점.
## 맵 끝이라 몸을 다 빼낼 수 없으면 발밑만이라도 빼내고, 그것도 안 되면 그대로다.
func _beside_card(point: Vector2, focus: Vector2) -> Vector2:
	if not _behind_card(point, focus):
		return focus
	var spot: Vector2 = (point - focus) * zoom.x
	var seen: Rect2 = _seen_area().grow(1.0)
	for body: Vector2 in [Vector2(CARD_SIDE_ZOOMED, SEEN_TOP_ZOOMED), Vector2.ZERO]:
		var zone: Rect2 = _card_zone(body)
		if not zone.has_point(spot):
			break
		var moves: Array[Vector2] = [Vector2(zone.position.x - 1.0 - spot.x, 0.0), Vector2(0.0, zone.end.y + 1.0 - spot.y)]
		moves.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared())
		for move: Vector2 in moves:
			var moved: Vector2 = _clamp_focus(focus - move / zoom.x)
			var landed: Vector2 = (point - moved) * zoom.x
			if not zone.has_point(landed) and seen.has_point(landed):
				return moved
	return focus


## 유닛의 발밑이 들어가면 몸이 유닛 정보 창에 가리는 자리. body는 배율을 곱할 몸의 반 폭과 키다. 기준점 F가 원점인 논리 화면 px다.
func _card_zone(body: Vector2) -> Rect2:
	if not card.has_area():
		return Rect2()
	var reach: Vector2 = body * zoom.x
	return Rect2(card.position - get_viewport_rect().size / 2.0 + FOCUS_OFFSET - Vector2(reach.x, 0.0), card.size + Vector2(reach.x * 2.0, reach.y))


## 행동 유닛의 칸을 두는 안전 영역. 기준점 F가 원점인 논리 화면 px다.
func _safe_area() -> Rect2:
	return _area(SAFE_SIDE_ZOOMED, SAFE_TOP + SAFE_TOP_ZOOMED * zoom.x, SAFE_BOTTOM + SAFE_BOTTOM_ZOOMED * zoom.x)


## 상대편의 칸을 담으려는 보이는 영역. 기준점 F가 원점인 논리 화면 px다.
func _seen_area() -> Rect2:
	return _area(SEEN_SIDE_ZOOMED, SEEN_TOP + SEEN_TOP_ZOOMED * zoom.x, SEEN_BOTTOM + SEEN_BOTTOM_ZOOMED * zoom.x)


## 크게 확대해 영역이 뒤집히면 F에 붙인다.
func _area(side_zoomed: float, top: float, bottom: float) -> Rect2:
	var view: Vector2 = get_viewport_rect().size
	var anchor: Vector2 = view / 2.0 - FOCUS_OFFSET
	var low: Vector2 = Vector2(side_zoomed * zoom.x, top).min(anchor)
	var high: Vector2 = Vector2(view.x - side_zoomed * zoom.x, view.y - bottom).max(anchor)
	if top_covered > 0.0:
		low.y = maxf(low.y, top_covered + SEEN_TOP_ZOOMED * zoom.x)
	high.y = maxf(high.y, low.y)
	return Rect2(low - anchor, high - low)


func _map_center() -> Vector2:
	return _grid * (_last_cell / 2.0)


## 기준점이 맵 칸 범위를 벗어나지 않게 묶는다.
func _clamp_focus(point: Vector2) -> Vector2:
	return _grid * (_grid.affine_inverse() * point).clamp(Vector2.ZERO, _last_cell)


func _apply() -> void:
	# 기준점이 맵 칸 범위를 벗어나지 않아 화면에 늘 맵이 남는다.
	_focus = _clamp_focus(_focus)
	offset = FOCUS_OFFSET / zoom.x
	# 화면 원점을 화면 픽셀에 맞춘다. 정수 창 배율과 ZOOMS의 확대에서 칸 경계가 화면 픽셀 경계에 놓인다.
	var center: Vector2 = get_viewport_rect().size / 2.0
	var step: Vector2 = _origin_step()
	var still: Vector2 = center - (_focus + offset) * zoom.x
	var origin: Vector2 = ((still + Vector2(shake_offset())) / step).round() * step
	applied_shake = origin - (still / step).round() * step
	position = (center - origin) / zoom.x - offset
	force_update_scroll()


## 화면 원점을 맞추는 간격(논리 px). 정수 창 배율에서는 1이고, 꽉 채우기의 소수 배율에서는 실제 화면 픽셀 하나다(#1119).
## 원점이 화면 픽셀 사이에 놓이면 맵을 옮길 때마다 도트 경계가 다르게 섞여 떨린다.
## 논리 화면 크기가 정수라 가로와 세로의 창 배율이 조금 다를 수 있어 축마다 잰다.
func _origin_step() -> Vector2:
	var window_scale: Vector2 = get_viewport().get_stretch_transform().get_scale()
	return Vector2(
		1.0 if is_equal_approx(window_scale.x, roundf(window_scale.x)) else 1.0 / window_scale.x,
		1.0 if is_equal_approx(window_scale.y, roundf(window_scale.y)) else 1.0 / window_scale.y)


func _process(delta: float) -> void:
	var direction: Vector2 = Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	if direction != Vector2.ZERO:
		# 적 턴 가속(Engine.time_scale)과 관계없이 같은 속도로 움직인다.
		pan(direction.normalized() * PAN_SPEED * delta / Engine.time_scale)
	_advance_zoom(delta / Engine.time_scale)
	advance(delta)


## 누르고 아직 떼지 않은 맵 클릭을 버린다. 누른 사이에 반응을 묻기 시작하면 그 클릭이 답이 되지 않게 한다.
func drop_press() -> void:
	_pressed = null


func _notification(what: int) -> void:
	# 일시정지하면 확대가 멈추고 버튼을 떼는 이벤트도 오지 않는다. 단계 사이의 배율과 누름을 남기지 않는다.
	if what == NOTIFICATION_PAUSED:
		finish_zoom()
		drop_press()
		_drag_button = MOUSE_BUTTON_NONE


func _input(event: InputEvent) -> void:
	# 드래그는 HUD 위를 지나거나 HUD 위에서 놓아도 이어서 받는다.
	var button: MouseButton = MOUSE_BUTTON_LEFT if _pressed != null else _drag_button
	if button == MOUSE_BUTTON_NONE:
		return
	if event is InputEventMouseMotion:
		# 일시정지 중이나 창 밖에서 버튼을 떼면 그 이벤트가 오지 않는다. 이동 이벤트의 버튼 상태로 끝낸다.
		if event.button_mask & (1 << (button - 1)) == 0:
			_pressed = null
			_drag_button = MOUSE_BUTTON_NONE
		elif _pressed == null:
			pan(-event.relative)
		elif event.position.distance_to(_pressed.position) > DRAG_THRESHOLD:
			# 누른 자리부터 옮겨 맵이 포인터에서 뒤처지지 않는다.
			pan(_pressed.position - event.position)
			_pressed = null
			_drag_button = MOUSE_BUTTON_LEFT
	elif event is InputEventMouseButton and event.button_index == button and not event.pressed:
		var click: InputEventMouseButton = _pressed
		_pressed = null
		_drag_button = MOUSE_BUTTON_NONE
		if click != null:
			click.position = get_canvas_transform() * _pressed_world
			map_clicked.emit(click)


## HUD가 받지 않은 입력만 쓴다. 패널은 휠·제스처를 소비하지 않으므로 HUD 위의 입력은 직접 거른다.
func _unhandled_input(event: InputEvent) -> void:
	if ((event is InputEventMouseButton and event.pressed or event is InputEventGesture)
			and get_viewport().gui_get_hovered_control() != null):
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				_wheel(event)
			MOUSE_BUTTON_MIDDLE:
				_pressed = null
				_drag_button = MOUSE_BUTTON_MIDDLE
			MOUSE_BUTTON_LEFT:
				# 맵 클릭은 끌기와 가르려고 뗄 때 알린다.
				_drag_button = MOUSE_BUTTON_NONE
				_pressed = event.duplicate() as InputEventMouseButton
				_pressed_world = get_canvas_transform().affine_inverse() * event.position
			_:
				return
	elif event is InputEventPanGesture:
		# 두 번째로 온 같은 제스처는 PointerInput이 0으로 만든다.
		if event.delta != Vector2.ZERO:
			_scroll_zooming = event.ctrl_pressed or event.meta_pressed or (_scroll_zooming and _pinch_left > 0.0)
			if _scroll_zooming:
				pinch(event.position, exp(-event.delta.y * SCROLL_ZOOM))
			else:
				pan(event.delta)
	elif event is InputEventMagnifyGesture:
		if event.factor > 0.0 and event.factor != 1.0:
			pinch(event.position, event.factor)
	elif event is InputEventKey and event.physical_keycode == KEY_C and event.pressed and not event.echo \
			and not event.is_command_or_control_pressed():
		reset()
	else:
		return
	get_viewport().set_input_as_handled()


## 휠 한 칸(한 줄)은 한 단계다. 한 칸을 잘게 나눠 주는 휠과 트랙패드는 한 줄이 쌓일 때 바꾼다.
func _wheel(event: InputEventMouseButton) -> void:
	var direction: int = 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
	# 방향을 바꾸면 반대쪽으로 쌓인 양은 버린다.
	_wheel_lines = direction * event.factor + (_wheel_lines if _wheel_lines * direction > 0.0 else 0.0)
	if absf(_wheel_lines) < 0.999:
		return
	_wheel_lines = 0.0
	zoom_at(event.position, direction)
