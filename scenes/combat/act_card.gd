class_name CombatActCard
extends Control
## 막이 시작될 때 전투 준비 화면 가운데에 잠깐 띄우는 큰 막 문양. 입력을 받지 않고, 전투를 시작하면 바로 사라진다.

const FADE_IN: float = 0.2
const HOLD: float = 1.4
const FADE_OUT: float = 0.4
const BAND_COLOR: Color = Color("0d0f14e6")
const LINE_COLOR: Color = Color("e5a952")
## 띠는 화면 세로 가운데에 둔다(논리 px). 위의 순서 띠와 안내 창, 아래의 준비 막대와 떨어진 자리다.
const BAND_HEIGHT: float = 64.0
const BAND_HALF_WIDTH: float = 162.0
const BAND_FADE: float = 128.0
const LINE_HALF_WIDTH: float = 130.0

var _emblem: TextureRect = TextureRect.new()
var _title: Label = Label.new()
var _track: CombatRunTrack = CombatRunTrack.new(true)
var _tween: Tween


func _init() -> void:
	name = "ActCard"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	row.offset_top = -BAND_HEIGHT / 2.0
	row.offset_bottom = BAND_HEIGHT / 2.0
	add_child(row)
	# 64px 유닛과 달리 틀·글꼴처럼 1텍셀을 1 논리 px로 크게 보인다.
	_emblem.material = CombatRunTrack.PIXEL_ART
	_emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_emblem)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	row.add_child(column)
	_title.add_theme_font_size_override("font_size", 24)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_title)
	column.add_child(_track)


func play(act: int) -> void:
	dismiss()
	_emblem.texture = load(CombatRunTrack.EMBLEM % act) as Texture2D
	_title.text = tr("%d막") % act
	_track.show_acts([act], (act - 1) * CombatRunTrack.STAGES_PER_ACT, false)
	modulate.a = 0.0
	show()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, FADE_IN)
	_tween.tween_property(self, "modulate:a", 0.0, FADE_OUT).set_delay(HOLD)
	_tween.tween_callback(hide)


func dismiss() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	hide()


func _draw() -> void:
	var center: float = floorf(size.x / 2.0)
	var top: float = floorf((size.y - BAND_HEIGHT) / 2.0)
	var bottom: float = top + BAND_HEIGHT
	var clear: Color = Color(BAND_COLOR, 0.0)
	draw_rect(Rect2(center - BAND_HALF_WIDTH, top, BAND_HALF_WIDTH * 2.0, BAND_HEIGHT), BAND_COLOR)
	for side: float in [-1.0, 1.0]:
		var inner: float = center + BAND_HALF_WIDTH * side
		var outer: float = inner + BAND_FADE * side
		draw_polygon([Vector2(inner, top), Vector2(outer, top), Vector2(outer, bottom), Vector2(inner, bottom)],
			[BAND_COLOR, clear, clear, BAND_COLOR])
	for y: float in [top + 2.0, bottom - 3.0]:
		draw_rect(Rect2(center - LINE_HALF_WIDTH, y, LINE_HALF_WIDTH * 2.0, 1.0), LINE_COLOR)
