class_name UiType
extends RefCounted
## 글의 종류마다 정한 모양을 화면마다 똑같이 만든다. 크기와 색은 공용 테마의 라벨 변형이 갖는다(DESIGN.md 「글자의 위계」).
## 키와 마우스 조작은 글 대신 여기의 그림으로 보인다.

const HEADING_BAR_COLOR: Color = Color("e5a952")
const LINE_COLOR: Color = Color("3a4354")
const KEY_FACE_COLOR: Color = Color("2b3444")
const KEY_EDGE_COLOR: Color = Color("525e75")
const TEXT_COLOR: Color = Color("f2e9d8")
const LIT_COLOR: Color = Color("ffe59a")
const DIM_COLOR: Color = Color("9aa3b2")
const GOOD_COLOR: Color = Color("70c76d")
const BAD_COLOR: Color = Color("ff8a80")
const VALUE_COLOR: Color = Color("ffffff")
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")

## 조작 그림. #은 외곽선, .은 빈칸, o는 몸, L은 누르는 곳(밝은 노랑), d는 어두운 면, w는 화살표다.
const GLYPHS: Dictionary[String, Array] = {
	"mouse": ["..#######..", ".#ooo#ooo#.", "#oooo#oooo#", "#oooo#oooo#", "#oooo#oooo#", "###########",
		"#ooooooooo#", "#ooooooooo#", "#ooooooooo#", "#ooooooooo#", ".#ooooooo#.", "..#######.."],
	"mouse_left": ["..#######..", ".#LLL#ooo#.", "#LLLL#oooo#", "#LLLL#oooo#", "#LLLL#oooo#", "###########",
		"#ooooooooo#", "#ooooooooo#", "#ooooooooo#", "#ooooooooo#", ".#ooooooo#.", "..#######.."],
	"mouse_right": ["..#######..", ".#ooo#LLL#.", "#oooo#LLLL#", "#oooo#LLLL#", "#oooo#LLLL#", "###########",
		"#ooooooooo#", "#ooooooooo#", "#ooooooooo#", "#ooooooooo#", ".#ooooooo#.", "..#######.."],
	"mouse_wheel": ["..#######.......", ".#oo###oo#...w..", "#ooo#L#ooo#.www.", "#ooo#L#ooo#wwwww", "#ooo#L#ooo#.....", "#ooo###ooo#.....",
		"#ooooooooo#.....", "#ooooooooo#.....", "#ooooooooo#wwwww", "#ooooooooo#.www.", ".#ooooooo#...w..", "..#######......."],
	"mouse_drag": ["..#######...........", ".#oo###oo#.....w....", "#ooo#L#ooo#...www...", "#ooo#L#ooo#....w....", "#ooo#L#ooo#..w.w.w..", "#ooo###ooo#.wwwwwww.", "#ooooooooo#..w.w.w..", "#ooooooooo#....w....", "#ooooooooo#...www...", "#ooooooooo#....w....", ".#ooooooo#..........", "..#######..........."],
	"mouse_swipe": ["..#######.......", ".#ooooooo#...w..", "#oooLoLooo#.www.", "#oooLoLooo#wwwww", "#oooLoLooo#.....", "#ooooooooo#.....",
		"#ooooooooo#.....", "#ooooooooo#.....", "#ooooooooo#wwwww", "#ooooooooo#.www.", ".#ooooooo#...w..", "..#######......."],
	"mouse_pan": ["..#######..........", ".#ooooooo#.....w...", "#oooLoLooo#...www..", "#oooLoLooo#....w...", "#oooLoLooo#..w.w.w.", "#ooooooooo#.wwwwwww", "#ooooooooo#..w.w.w.", "#ooooooooo#....w...", "#ooooooooo#...www..", "#ooooooooo#....w...", ".#ooooooo#.........", "..#######.........."],
	"pad_pan": ["#############....w...", "#ooooooooooo#...www..", "#oooLLoLLooo#....w...", "#oooLLoLLooo#..w.w.w.", "#oooLLoLLooo#.wwwwwww", "#oooLLoLLooo#..w.w.w.", "#ooooooooooo#....w...", "#ooooooooooo#...www..", "#############....w..."],
	"pad_pinch": ["#################", "#ooooooooooowwwo#", "#ooooooooooooowo#", "#oooooooooLLoowo#", "#oooooooooLLoooo#",
		"#ooooLLooooooooo#", "#owooLLooooooooo#", "#owooooooooooooo#", "#owwwooooooooooo#", "#################"],
	"dpad": ["....####....", "....#oo#....", "....#oo#....", "....#oo#....", "#####oo#####", "#oooooooooo#", "#oooooooooo#",
		"#####oo#####", "....#oo#....", "....#oo#....", "....#oo#....", "....####...."],
	"warning": ["......#......", ".....#L#.....", ".....#L#.....", "....#LLL#....", "....#L#L#....", "...#LL#LL#...", "...#LL#LL#...",
		"..#LLL#LLL#..", "..#LLLLLLL#..", ".#LLLL#LLLL#.", ".#LLLLLLLLL#.", "#############"],
	"alert": ["ooo", "ooo", "ooo", ".o.", "...", "ooo"],
	"sword": ["......LLL", ".....LooL", "....LooL.", "LL.LooL..", "LoLooL...", ".LooL....", ".LoLoL...", "LoLLLoL..", "LLL.LLL.."],
	"up": [".........", "....o....", "...ooo...", "..ooooo..", ".ooooooo.", "ooooooooo"],
	"down": [".........", ".........", "ooooooooo", ".ooooooo.", "..ooooo..", "...ooo...", "....o...."],
	"die_failure": ["....###....", "..##ooo##..", "##ooooooo##", "#ooLoooLoo#", "#oooLoLooo#", "#ooooLoooo#", "#oooLoLooo#", "#ooLoooLoo#",
		"##ooooooo##", "..##ooo##..", "....###...."],
	"die_success": ["....###....", "..##ooo##..", "##oooLooo##", "#ooooLoooo#", "#ooLLLLLoo#", "#oooLLLooo#", "#oooLLLooo#", "#ooLoooLoo#",
		"##ooooooo##", "..##ooo##..", "....###...."],
	"star": ["...L...", "...L...", "LLLLLLL", ".LLLLL.", "..LLL..", ".LL.LL.", ".L...L."],
	"blocked": ["ooooooo", "ooooooo", "ooLLooo", "ooLLooo", "ooLLooo", "ooLLooo", "ooLLooo", "ooooooo", "ooLLooo", "ooLLooo", "ooooooo", "ooooooo"],
	"then": ["o...", "oo..", "ooo.", "oooo", "ooo.", "oo..", "o..."],
	"check": ["......oo", ".....ooo", "o...ooo.", "oo.ooo..", "ooooo...", ".ooo....", "..o....."],
	"hourglass": ["LLLLLLLLL", "LoooooooL", "LLoLLLoLL", ".LoooooL.", "..LoooL..", "...LoL...", "..LoLoL..", ".LoLoLoL.", "LLoooooLL", "LoooooooL", "LLLLLLLLL"],
}


## 문장 속의 수와 단위. d6 같은 주사위 이름과 색 코드는 뺀다.
static var _numbers: RegEx = RegEx.create_from_string("(?<![A-Za-z0-9#.+-])\\d+(\\.\\d+)?([~–/]\\d+)?(칸|턴|발|번|명|개|중첩|%)?(?![A-Za-z0-9])")  # NO_TRANSLATE


## 도트 그림 하나. body와 lit로 몸과 누르는 곳의 색을, dot으로 점 하나의 크기를 정한다.
class Glyph extends Control:
	var rows: Array
	var body: Color
	var lit: Color
	var dot: float

	func _init(name_of_glyph: String, body_color: Color = Color("525e75"), lit_color: Color = LIT_COLOR, dot_size: float = 1.0) -> void:
		dot = dot_size
		rows = GLYPHS[name_of_glyph]
		body = body_color
		lit = lit_color
		custom_minimum_size = Vector2((rows[0] as String).length(), rows.size()) * dot
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var paints: Dictionary[String, Color] = {"#": Color("b4bcc8"), "o": body, "L": lit, "w": LIT_COLOR}
		for y: int in range(rows.size()):
			var line: String = rows[y]
			for x: int in range(line.length()):
				if line[x] != ".":
					draw_rect(Rect2(x * dot, y * dot, dot, dot), paints[line[x]])


static func body(text: String) -> Label:
	return _label(text, &"")


static func title(text: String) -> Label:
	return _label(text, &"TitleLabel")


## 거점에서 굴린 결과 한마디처럼 그 화면에 하나뿐인 글. 화면 제목과 같은 크기에 결과의 색을 입힌다.
static func outcome(text: String, color: Color) -> Label:
	var label: Label = title(text)
	label.add_theme_color_override("font_color", color)
	return label


static func value(text: String) -> Label:
	return _label(text, &"ValueLabel")


## 스킬·아이템·유닛의 이름처럼 그 칸이 무엇인지 알리는 글. 막대와 줄이 없는 소제목이다.
static func subject(text: String) -> Label:
	return _label(text, &"HeadingLabel")


## 이미 만든 라벨을 이름 글로 바꾼다.
static func as_subject(label: Label, color: Color = HEADING_BAR_COLOR) -> Label:
	label.theme_type_variation = &"HeadingLabel"
	label.add_theme_color_override("font_color", color)
	return label


static func note(text: String) -> Label:
	return _label(text, &"NoteLabel")


## BBCode 글 속의 수와 단위를 굵은 흰색으로 띄운다. RichTextLabel에 쓴다.
static func bold_numbers(bbcode: String) -> String:
	return _numbers.sub(bbcode, "[color=#%s][b]$0[/b][/color]" % VALUE_COLOR.to_html(false), true)


## 소제목. 왼쪽 금색 막대와 오른쪽으로 뻗는 줄이 구역의 시작을 알린다.
static func heading(text: String) -> HBoxContainer:
	var line: HBoxContainer = row([], 5)
	var bar: ColorRect = _rect(HEADING_BAR_COLOR, Vector2(3, 14))
	line.add_child(bar)
	line.add_child(subject(text))
	var rule: ColorRect = _rect(LINE_COLOR, Vector2(0, 1))
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(rule)
	return line


## 경고. 색만으로 구분하지 않게 세모 표시를 함께 둔다.
static func warning(text: String) -> HBoxContainer:
	return row([Glyph.new("warning", KEY_FACE_COLOR, Color("ffb454")), _label(text, &"WarningLabel")], 4)


## 키보드 키 하나. 컨트롤러 버튼은 round_cap을 켠다.
static func keycap(text: String, round_cap: bool = false) -> PanelContainer:
	var cap: PanelContainer = PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = KEY_FACE_COLOR
	style.border_color = KEY_EDGE_COLOR
	style.set_border_width_all(1)
	style.border_width_bottom = 2
	style.content_margin_left = 4.0
	style.content_margin_right = 3.0
	style.content_margin_bottom = 1.0
	if round_cap:
		style.set_corner_radius_all(7)
		style.anti_aliasing = false
	cap.add_theme_stylebox_override("panel", style)
	var label: Label = value(text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = 6.0
	cap.add_child(label)
	return cap


## 그림 파일 하나를 size 크기로 보인다.
static func icon(texture: Texture2D, size: float) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.material = PIXEL_ART
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func row(items: Array[Control], gap: int = 4) -> HBoxContainer:
	var line: HBoxContainer = HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", gap)
	for item: Control in items:
		line.add_child(item)
	return line


static func column(items: Array[Control], gap: int = 4) -> VBoxContainer:
	var stack: VBoxContainer = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", gap)
	for item: Control in items:
		stack.add_child(item)
	return stack


## 남는 폭에서 낱말 사이로 줄을 바꾼다.
static func wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.language = UiText.PHRASE_BREAKS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _rect(color: Color, size: Vector2) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = color
	rect.custom_minimum_size = size
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
