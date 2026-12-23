extends Node
## 트랙패드 제스처와 휠의 값을 창에 들어오는 자리에서 한 번 고친다. 맵 카메라, 설명, 로그, 목록이 모두 같은 값을 받는다.
## Godot 4.8의 macOS는 두 손가락 이동을 화면 포인트 그대로 준다(4.7은 0.03배). 맥의 매직 마우스 쓸기도 같은 제스처로 온다.

## macOS에서 앞 휠 이벤트와 이 시간(밀리초)보다 떨어진 휠은 새로 한 칸 돌린 것으로 본다. 부드러운 스크롤은 이보다 촘촘히 온다.
const WHEEL_NOTCH_GAP: int = 30

## 테스트가 다른 운영체제에서 macOS의 값을 확인할 때 켠다.
var macos: bool = OS.has_feature("macos")
## 엔진은 제스처 이벤트 하나를 같은 객체로 두 번 보낸다(4.7.2, 4.8). 놓지 않고 들고 있어야 두 번째를 알아본다.
var _last_gesture: InputEventGesture
var _wheel_at: int = -WHEEL_NOTCH_GAP
var _wheel_frame: int = -1
var _wheel_button: MouseButton = MOUSE_BUTTON_NONE
## 새 한 칸을 한 줄로 올리며 미리 준 양. 이어 오는 작은 값에서 뺀다. 한 번 굴린 양이 불어나지 않는다.
var _wheel_debt: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().window_input.connect(_normalize)


func _normalize(event: InputEvent) -> void:
	if event is InputEventGesture:
		var echo: bool = event == _last_gesture
		_last_gesture = event
		if event is InputEventPanGesture:
			event.delta = Vector2.ZERO if echo else event.delta * _gesture_scale()
		elif event is InputEventMagnifyGesture and echo:
			event.factor = 1.0
	elif macos and event is InputEventMouseButton and event.pressed and event.button_index in [
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		event.factor = _wheel_lines(event.button_index, event.factor)


## macOS는 휠을 천천히 돌리면 한 칸을 0.1줄처럼 작게 준다. 따로 돌린 한 칸은 한 줄로 올린다.
## Windows와 Linux는 한 칸을 1로 주고, 잘게 나눠 주는 휠도 모두 더하면 1이라 고치지 않는다.
func _wheel_lines(button: MouseButton, factor: float) -> float:
	var now: int = Time.get_ticks_msec()
	var frame: int = Engine.get_process_frames()
	# 이벤트는 프레임마다 모아서 온다. 프레임이 길어도 바로 앞 프레임에 온 휠이면 이어진 것이다.
	var apart: bool = now - _wheel_at >= WHEEL_NOTCH_GAP and frame - _wheel_frame > 1
	var notch: bool = button != _wheel_button or apart
	_wheel_button = button
	_wheel_at = now
	_wheel_frame = frame
	if notch:
		_wheel_debt = maxf(0.0, 1.0 - factor)
		return factor + _wheel_debt
	var paid: float = minf(_wheel_debt, factor)
	_wheel_debt -= paid
	return factor - paid


## 제스처 이동량에 곱해 논리 화면 px로 바꾸는 값. 화면이 손가락과 같은 거리만큼 움직인다.
func _gesture_scale() -> Vector2:
	# macOS의 창 좌표는 포인트에 가장 큰 화면 배율을 곱한 픽셀이다. 다른 운영체제는 이동량을 이미 픽셀로 준다.
	var pixels: float = DisplayServer.screen_get_max_scale() if macos else 1.0
	return Vector2(pixels, pixels) / get_window().get_final_transform().get_scale()
