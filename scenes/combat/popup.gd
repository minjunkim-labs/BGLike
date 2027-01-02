class_name CombatPopup
extends Control
## 유닛 위로 떠오르는 결과 팝업 하나(docs/design/pixel-art.md 팝업 숫자와 글자). 도트 숫자·글자와 아이콘을 그리고 종류마다 다르게 움직인 뒤 스스로 사라진다.
## 자리는 CombatPresentation이 정한다. 그림은 자기 자리에서 움직이고, 위로는 rise까지만 올라간다.

## HOLD초 동안 또렷하고 FADE초 동안 흐려진다.
const HOLD: float = 0.45
const FADE: float = 0.35
## 피해가 이 값 이상이면 큰 숫자와 별빛으로 보인다.
const BIG_DAMAGE: int = 10
## 그림은 유닛처럼 0.5배로 그린다.
const ART_SCALE: float = 0.5
const ICON_SIZE: float = 8.0
## 주운 아이템은 48×48 아이콘을 0.25배로 보인다.
const ITEM_SIZE: float = 12.0
## 낱말이 옆으로 비켜나는 거리. 자리를 잡을 때 양옆에 미리 비워 둔다.
const SLIDE: float = 3.0
## 큰 숫자가 찍히며 옆으로 커지는 자리. 양옆에 미리 비워 둔다.
const BIG_MARGIN: float = 3.0
## 배치가 팝업 둘레에 늘 비워 두는 여백(CombatPresentation.SpotSearch). 커지는 그림은 여기까지만 나간다.
const PADDING: float = 2.0
const FPS: float = 24.0
## 떠오르는 높이의 비율: 피해가 톡 튀는 높이와 회복이 떠오르는 높이.
const HOP: float = 0.6
const HEAL_RISE: float = 0.8
const FALL_DROP: float = 2.0
const SPACE_WIDTH: int = 5
const ART_DIR: String = "res://scenes/combat/art/popups/"
## 글자표(sheets): 시트마다 칸 크기(cell), 줄마다 색 종류(rows), 글자(chars)와 그림 폭(widths, 외곽선 포함). burst는 별빛의 칸 크기와 프레임 수다.
## draw_popup_glyphs.py가 그림과 함께 쓴다.
const GLYPHS: JSON = preload("res://scenes/combat/art/popups/glyphs.json")
## 글자표에 없는 문구는 게임 글꼴로 보인다.
const FALLBACK_FONT: Font = preload("res://scenes/ui/fonts/value_font.tres")

var text: String = ""
## 색과 움직임을 고르는 종류. 글자표의 rows 가운데 하나다.
var kind: String = "plain"
## 위로 움직일 수 있는 높이.
var rise: float = 8.0
## 빗나감·회피가 비켜나는 쪽. 오른쪽이 1이다.
var side: float = 1.0

var _time: float = 0.0
var _art: Node2D = Node2D.new()
var _art_size: Vector2 = Vector2.ZERO
var _margin: float = 0.0
var _glyphs: Array[Sprite2D] = []
var _burst: Sprite2D
var _starless: bool = false


## 아이콘과 문구로 종류를 고른다. words는 지금 언어의 낱말 → 종류다.
static func kind_of(value: String, icon: String, words: Dictionary[String, String]) -> String:
	if not icon.is_empty():
		return icon if icon in ["heal", "poison", "burn"] else "damage" if icon == "sandstorm" else "plain"
	if words.has(value):
		return words[value]
	if not value.is_valid_int():
		return "plain"
	return "big" if int(value) >= BIG_DAMAGE else "damage"


## value_kind 색의 글자가 든 시트 이름.
static func sheet_of(value_kind: String) -> String:
	for sheet: String in GLYPHS.data["sheets"]:
		if value_kind in GLYPHS.data["sheets"][sheet]["rows"]:
			return sheet
	return ""


## 모든 글자가 글자표에 있으면 true다. 영어 낱말은 대문자로 그린다.
static func has_glyphs(value: String, value_kind: String) -> bool:
	var chars: String = GLYPHS.data["sheets"][sheet_of(value_kind)]["chars"]
	for index: int in range(value.length()):
		if value[index] != " " and not chars.contains(value[index].to_upper()):
			return false
	return true


## 그림을 만들고 차지하는 크기(size)를 정한다.
func setup(value: String, value_kind: String, icon: Texture2D = null) -> void:
	text = value
	kind = value_kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.name = "Art"
	add_child(_art)
	var left: float = 0.0
	var tall: float = 0.0
	if icon != null:
		tall = ICON_SIZE if icon.get_width() == 16 else ITEM_SIZE
		left = tall + (0.0 if text.is_empty() else 1.0)
	if has_glyphs(text, kind):
		left = _add_glyphs(left)
	else:
		left = _add_fallback(left)
	for glyph: Sprite2D in _glyphs:
		tall = maxf(tall, glyph.region_rect.size.y * ART_SCALE)
	for glyph: Sprite2D in _glyphs:
		glyph.position.y = tall - glyph.region_rect.size.y * ART_SCALE
	if has_node("Art/Fallback"):
		tall = maxf(tall, (get_node("Art/Fallback") as Control).size.y)
	if icon != null:
		var sprite: Sprite2D = _sprite(icon)
		sprite.name = "Icon"
		sprite.centered = true
		var extent: float = ICON_SIZE if icon.get_width() == 16 else ITEM_SIZE
		sprite.scale = Vector2.ONE * extent / icon.get_width()
		sprite.position = Vector2(extent / 2.0, _snap((tall - (0.0 if text.is_empty() else 0.5)) / 2.0))
	_art_size = Vector2(left, tall)
	if kind == "big":
		_burst = _sprite(load(ART_DIR + "burst.png") as Texture2D)
		_burst.name = "Burst"
		_burst.region_enabled = true
		_burst.centered = true
		_burst.position = _art_size / 2.0
		_art.move_child(_burst, 0)
	_margin = SLIDE if kind in ["miss", "dodge"] else (BIG_MARGIN if kind == "big" else 0.0)
	size = _art_size + Vector2(_margin * 2.0, 0)


## 그림이 자기 자리 위로 떠오르는 높이. 같은 대상의 다음 팝업은 여기에 여백(PADDING)을 더해 띄운다. 작은 숫자가 찍히며 커지는 몫은 그 여백이 받아 준다.
func reach() -> float:
	return rise if kind == "big" else (rise * HEAL_RISE if kind == "heal" else rise * HOP)


## 큰 피해 뒤의 별빛이 숫자를 가운데에 두고 차지하는 크기. 별빛이 없으면 0이다.
func star_size() -> Vector2:
	return Vector2(GLYPHS.data["burst"]["cell"][0], GLYPHS.data["burst"]["cell"][1]) * ART_SCALE if _burst != null and not _starless else Vector2.ZERO


## 떠오르는 동안 지나는 자리 전체(부모 좌표).
func path_rect() -> Rect2:
	return Rect2(position - Vector2(0, rise), size + Vector2(0, rise))


## 지금 그림이 차지하는 자리(부모 좌표). 별빛은 넣지 않는다.
func drawn_rect() -> Rect2:
	return Rect2(position + art_rect().position, art_rect().size)


## 지금 보이는 별빛의 자리(부모 좌표). 보이지 않으면 빈 Rect2다.
func star_rect() -> Rect2:
	return Rect2(position + (size - star_size()) / 2.0, star_size()) if _burst != null and _burst.visible else Rect2()


func drop_star() -> void:
	_starless = true
	if _burst != null:
		_burst.hide()


## 자리를 다시 찾을 때, 아직 터지는 중이면 별빛도 다시 본다.
func restore_star() -> void:
	_starless = _burst == null or int(_time * FPS) >= int(GLYPHS.data["burst"]["frames"])


## 뜬 지 몇 프레임 안 됐는지.
func is_new() -> bool:
	return _time < 0.1


## 지금 그림이 차지하는 자리(팝업 좌표). 별빛은 넣지 않는다.
func art_rect() -> Rect2:
	return Rect2(_art.position, _art_size * _art.scale)


func _process(delta: float) -> void:
	_time += delta
	if _time >= HOLD + FADE:
		queue_free()
		return
	pose()


func _sprite(texture: Texture2D) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.material = CombatHitEffects.PIXEL_ART
	sprite.centered = false
	sprite.scale = Vector2.ONE * ART_SCALE
	_art.add_child(sprite)
	return sprite


## 글자 그림을 left부터 놓고 오른쪽 끝을 돌려준다. 숫자는 이웃 외곽선 1px을 겹친다.
func _add_glyphs(left: float) -> float:
	var sheet: String = sheet_of(kind)
	var table: Dictionary = GLYPHS.data["sheets"][sheet]
	var texture: Texture2D = load("%s%s.png" % [ART_DIR, sheet]) as Texture2D
	var cell: Vector2 = Vector2(table["cell"][0], table["cell"][1])
	var row: int = (table["rows"] as Array).find(kind)
	for index: int in range(text.length()):
		if text[index] == " ":
			left += SPACE_WIDTH * ART_SCALE
			continue
		var column: int = str(table["chars"]).find(text[index].to_upper())
		var width: float = table["widths"][column]
		var glyph: Sprite2D = _sprite(texture)
		glyph.region_enabled = true
		glyph.region_rect = Rect2(column * cell.x, row * cell.y, width, cell.y - 1)
		glyph.position.x = left
		_glyphs.append(glyph)
		left += (width - (0.0 if sheet == "letters" or index == text.length() - 1 else 1.0)) * ART_SCALE
	return left


func _add_fallback(left: float) -> float:
	var label: Label = Label.new()
	label.name = "Fallback"
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FALLBACK_FONT)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", CombatUnit.WEAPON_COLOR)
	label.add_theme_color_override("font_outline_color", CombatUnit.OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", 2)
	_art.add_child(label)
	label.size = label.get_combined_minimum_size()
	label.position.x = left
	return left + label.size.x


static func _snap(value: float) -> float:
	return roundf(value / ART_SCALE) * ART_SCALE


## 지금 시각의 자리·크기·밝기. 자리·rise·side를 정한 뒤 한 번 불러 첫 화면부터 맞게 보인다.
func pose() -> void:
	var fade: float = clampf((_time - HOLD) / FADE, 0.0, 1.0)
	var offset: Vector2 = Vector2.ZERO
	var zoom: float = 1.0
	var flash: bool = false
	match kind:
		"damage", "plain":
			# 하얗게 번쩍이며 크게 찍히고, 톡 튀어 올랐다가 내려앉는다.
			zoom = 1.5 if _time < 0.034 else (1.25 if _time < 0.067 else 1.0)
			flash = _time < 0.05
			offset.y = -sin(clampf(_time / 0.2, 0.0, 1.0) * PI) * rise * HOP - fade * fade * rise * 0.4
		"big":
			zoom = 1.7 if _time < 0.034 else (1.35 if _time < 0.067 else (1.1 if _time < 0.1 else 1.0))
			flash = _time < 0.067
			offset = Vector2(0.0 if _time > 0.24 else (1.0 if int(_time * FPS) % 2 == 0 else -1.0), -fade * fade * rise * 0.4)
		"miss", "dodge":
			# 피한 몸의 잔상과 같은 쪽으로 미끄러진다.
			var slide: float = 1.0 - pow(1.0 - clampf(_time / 0.3, 0.0, 1.0), 3.0)
			offset.x = side * SLIDE * (slide * 1.7 - 1.0 + fade * 0.3)
		"resist", "fall":
			zoom = 1.25 if _time < 0.05 else 1.0
			offset.y = fade * fade * FALL_DROP if kind == "fall" else 0.0
		"heal":
			offset.y = -rise * HEAL_RISE * (1.0 - pow(1.0 - _time / (HOLD + FADE), 2.0))
		"poison":
			offset.y = -minf(rise, 2.0) * (1.0 - clampf(_time / 0.6, 0.0, 1.0))
		"burn":
			offset = Vector2(0.5 if int(_time * 12.0) % 2 == 0 and _time < 0.4 else 0.0, -rise * 0.6 * _time / (HOLD + FADE))
	# 커지는 순간에도 비워 둔 높이와 폭을 넘지 않는다.
	zoom = minf(zoom, 1.0 + maxf(0.0, rise + offset.y) / maxf(1.0, _art_size.y))
	zoom = minf(zoom, 1.0 + maxf(0.0, _margin + PADDING - absf(offset.x)) * 2.0 / maxf(1.0, _art_size.x))
	# 아래 가운데를 붙잡고 커진다.
	var foot: Vector2 = Vector2(_art_size.x / 2.0, _art_size.y)
	_art.scale = Vector2.ONE * zoom
	_art.position = foot - foot * zoom + Vector2(_snap(_margin + offset.x), _snap(offset.y))
	modulate.a = 1.0 - clampf((fade - 0.35) / 0.65, 0.0, 1.0)
	for glyph: Sprite2D in _glyphs:
		glyph.modulate = Color(4, 4, 4) if flash else Color.WHITE
	if _burst != null:
		# 별빛은 숫자를 따라 커지거나 움직이지 않는다. 비워 둔 자리(star_size) 밖의 유닛을 덮지 않는다.
		_burst.scale = Vector2.ONE * ART_SCALE / zoom
		_burst.position = (size / 2.0 - _art.position) / zoom
		var burst: Dictionary = GLYPHS.data["burst"]
		var cell: Vector2 = Vector2(burst["cell"][0], burst["cell"][1])
		var frame: int = int(_time * FPS)
		_burst.visible = frame < int(burst["frames"]) and not _starless
		_burst.region_rect = Rect2(Vector2(cell.x * mini(frame, int(burst["frames"]) - 1), 0), cell)
