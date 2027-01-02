class_name UiFrames
extends RefCounted
## `scenes/ui/art/frames/`의 도트 9-slice 그림을 칸·버튼·막대 면으로 쓴다(#980). 그림은 `draw_ui_frames.py`가 찍는다.
## 같은 그림·여백은 한 상자를 함께 쓴다. 갱신마다 다시 칠해도 새로 만들지 않는다(#836).

const PATH: String = "res://scenes/ui/art/frames/%s.png"
const TEXTURE_MARGIN: float = 4.0
## 메뉴 화면이 뒤의 장면(타이틀의 모닥불, 멈춘 전투)을 어둡게 비추는 막. 뒤가 흰색이어도 본문 글자가 4.5:1을 넘는 가장 옅은 값에 가깝다.
const SCREEN_DIM: Color = Color("0d0f14a8")
## 마우스를 올린 테두리의 밝기(lit). 어두운 면이라 공용 버튼의 1.1로는 보이지 않는다.
const LIT: Color = Color(1.7, 1.7, 1.7)

static var _boxes: Dictionary[String, StyleBoxTexture] = {}


## 이름이 frame인 그림의 상자. 여백은 안쪽 내용(글자·아이콘)까지의 거리다.
static func box(frame: String, margin_x: float = 0.0, margin_y: float = 0.0) -> StyleBoxTexture:
	var key: String = "%s:%s:%s" % [frame, margin_x, margin_y]
	if not _boxes.has(key):
		var style: StyleBoxTexture = StyleBoxTexture.new()
		style.texture = load(PATH % frame) as Texture2D
		style.set_texture_margin_all(TEXTURE_MARGIN)
		style.content_margin_left = margin_x
		style.content_margin_right = margin_x
		style.content_margin_top = margin_y
		style.content_margin_bottom = margin_y
		_boxes[key] = style
	return _boxes[key]


## 마우스를 올렸을 때의 같은 테두리. 테두리 색이 뜻을 가진 것(순서 초상, 고른 캐릭터 카드)은 색을 바꾸지 않고 밝게만 한다.
static func lit(frame: String, margin_x: float = 0.0, margin_y: float = 0.0) -> StyleBoxTexture:
	var key: String = "lit:%s:%s:%s" % [frame, margin_x, margin_y]
	if not _boxes.has(key):
		var style: StyleBoxTexture = box(frame, margin_x, margin_y).duplicate() as StyleBoxTexture
		style.modulate_color = LIT
		_boxes[key] = style
	return _boxes[key]


## 5 논리 px 체력 막대 조각(`bar_trough`·`bar_fill`·`bar_fill_low`). 채움은 바탕의 1px 외곽선 안에서만 자란다.
static func bar(piece: String) -> StyleBoxTexture:
	var key: String = "bar:" + piece
	if not _boxes.has(key):
		var style: StyleBoxTexture = StyleBoxTexture.new()
		style.texture = load(PATH % piece) as Texture2D
		style.set_texture_margin_all(1.0)
		style.set_content_margin_all(1.0)
		_boxes[key] = style
	return _boxes[key]


## 버튼 네 상태를 frame, frame_hover, frame_pressed 그림으로 칠한다. 비활성은 공용 `button_disabled`다.
static func paint_button(button: Button, frame: String, margin_x: float, margin_y: float = 2.0) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var piece: String = {"normal": frame, "hover": frame + "_hover", "disabled": "button_disabled"}.get(
			state, frame + "_pressed")
		put(button, state, box(piece, margin_x, margin_y))


## 이미 같은 상자면 덮어쓰지 않는다. 덮어쓸 때마다 크기를 다시 재므로 이동 중 끊김이 생긴다(#836).
static func put(control: Control, state: StringName, style: StyleBox) -> void:
	if control.has_theme_stylebox_override(state) and control.get_theme_stylebox(state) == style:
		return
	control.add_theme_stylebox_override(state, style)
