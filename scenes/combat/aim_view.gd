class_name CombatAimView
extends Node2D
## 겨눈 것을 보이는 도트 빛줄기와, 겨눈 유닛 머리 위의 겹화살표. 맵 좌표로 그린다.
## 줄기는 쏘는 손에서 옅게 시작해 맞을 몸으로 갈수록 굵고 밝아진다. 막히면 막는 것 앞에서 끊기고 ×로 끝나, 색을 못 봐도 알 수 있다.

## 그림 한 텍셀(논리 px). 유닛 그림과 같은 격자에 찍는다.
const TEXEL: float = 0.5
const ALLY_COLOR: Color = Color("ffe59a")
const ENEMY_COLOR: Color = Color("ef4444")
const TIP_COLOR: Color = Color("ffffff")
const OUTLINE_COLOR: Color = Color("090b0e")
const BLOCKED_COLOR: Color = Color("ef4444")
const MARK_COLOR: Color = Color("f59e0b")
## 줄기의 시작과 끝의 진하기. 이 비율을 지나면 두 텍셀로 굵어지고, 끝 쪽은 흰색으로 밝아진다.
const START_ALPHA: float = 0.3
## 곡사는 솟는 앞부분이 옅으면 쏘는 손과 끊겨 보인다.
const ARC_START_ALPHA: float = 0.65
const THICK_FROM: float = 0.25
const TIP_FROM: float = 0.72
const EDGE_ALPHA: float = 0.6
## 빛이 대상 쪽으로 흐르는 무늬: 간격과 길이(텍셀), 1초에 나아가는 텍셀, 그림이 바뀌는 횟수.
const FLOW_GAP: float = 48.0
const FLOW_LENGTH: float = 14.0
const FLOW_SPEED: float = 60.0
const FRAME_RATE: float = 12.0
## 겹화살표 하나의 줄마다 왼쪽·오른쪽으로 벌어진 텍셀. 위에서 아래로 좁아진다.
const CHEVRON_ROWS: int = 5
const CHEVRON_STEP: int = 4
## 머리 위 표시와 겹화살표 사이(논리 px).
const MARK_GAP: float = 2.0
const BOB_FRAMES: Array[int] = [0, 0, 0, 1, 2, 2, 2, 1]
const NO_MARK: Vector2 = Vector2.INF

var from: Vector2
var to: Vector2
## 곡사가 가운데에서 솟는 높이(논리 px). 직사는 0이다.
var rise: float = 0.0
## 막히는 곳(0~1). 막히지 않으면 1이다.
var stop: float = 1.0
var blocked: bool = false
var color: Color = ALLY_COLOR
## 줄기가 덮지 않고 비켜 가는 자리(유닛의 HP 바와 상태 아이콘).
var gaps: Array[Rect2] = []
## 겹화살표가 가리키는 곳(머리 위 표시의 꼭대기). 없으면 NO_MARK다.
var mark: Vector2 = NO_MARK
var _has_beam: bool = false
var _frame: int = 0


func _init() -> void:
	name = "AimView"
	z_index = 4
	hide()


## 겹화살표가 차지하는 높이(논리 px). 위아래로 움직이는 폭까지 센다.
static func mark_height() -> float:
	return MARK_GAP + (CHEVRON_ROWS + CHEVRON_STEP + 1 + 3) * TEXEL


func has_beam() -> bool:
	return visible and _has_beam


func clear() -> void:
	_has_beam = false
	blocked = false
	mark = NO_MARK
	hide()


func aim(start: Vector2, end: Vector2, tint: Color = ALLY_COLOR, arc: float = 0.0) -> void:
	from = start
	to = end
	rise = arc
	color = tint
	stop = 1.0
	blocked = false
	_has_beam = true
	_wake()


## 막는 것 앞에서 줄기를 끊는다.
func block_at(ratio: float) -> void:
	blocked = true
	stop = clampf(ratio, 0.0, 1.0)
	queue_redraw()


func mark_above(top: Vector2) -> void:
	mark = top
	_wake()


## 줄기가 ratio(0~1)에서 지나는 자리.
func point_at(ratio: float) -> Vector2:
	return CombatHitEffects.lob_point(from, to, ratio, rise)


func _wake() -> void:
	show()
	queue_redraw()


## 줄기를 다시 만들어도 흐름이 이어지도록 게임을 켠 뒤의 시간을 본다.
func _process(_delta: float) -> void:
	if not visible:
		return
	var frame: int = int(Time.get_ticks_msec() * FRAME_RATE / 1000.0)
	if frame != _frame:
		_frame = frame
		queue_redraw()


func _draw() -> void:
	if _has_beam:
		_draw_beam()
	if mark != NO_MARK:
		_draw_mark()


func _draw_beam() -> void:
	var span: Vector2 = to - from
	var steps: int = maxi(1, ceili((maxf(absf(span.x), absf(span.y)) + rise * 4.0) / TEXEL))
	var wide: Vector2i = Vector2i(0, 1) if absf(span.x) >= absf(span.y) else Vector2i(1, 0)
	var flow: float = float(_frame) / FRAME_RATE * FLOW_SPEED
	var spared: Array[Rect2] = gaps.duplicate()
	if mark != NO_MARK:
		spared.append(Rect2(mark - Vector2(CHEVRON_ROWS * TEXEL, mark_height()), Vector2(CHEVRON_ROWS * 2.0 * TEXEL, mark_height())))
	# [텍셀 네모, 색]. 어두운 테두리를 모두 깐 다음 줄기를 얹는다.
	var body: Array[Array] = []
	var last: Vector2i = Vector2i.MAX
	var count: int = maxi(1, floori(steps * stop))
	for index: int in range(count + 1):
		var texel: Vector2i = Vector2i((point_at(float(index) / steps) / TEXEL).floor())
		if texel == last:
			continue
		last = texel
		# 끊긴 줄기도 끊긴 자리로 갈수록 밝아진다.
		var ratio: float = float(index) / count
		var size: Vector2i = Vector2i.ONE + (wide if ratio >= THICK_FROM else Vector2i.ZERO)
		var rect: Rect2 = Rect2(Vector2(texel) * TEXEL, Vector2(size) * TEXEL)
		if spared.any(func(gap: Rect2) -> bool: return gap.intersects(rect)):
			continue
		var alpha: float = lerpf(START_ALPHA if rise == 0.0 else ARC_START_ALPHA, 1.0, smoothstep(0.0, 0.6, ratio))
		var tint: Color = color.lerp(TIP_COLOR, smoothstep(TIP_FROM, 1.0, ratio) * 0.7)
		# 흐르는 빛은 앞이 밝고 뒤로 갈수록 스러진다.
		var glow: float = 1.0 - fposmod(flow - index, FLOW_GAP) / FLOW_LENGTH
		if glow > 0.0:
			tint = tint.lerp(TIP_COLOR, glow * 0.7)
			alpha = minf(1.0, alpha + glow * 0.3)
		body.append([rect, Color(tint, alpha)])
	for part: Array in body:
		draw_rect((part[0] as Rect2).grow(TEXEL), Color(OUTLINE_COLOR, (part[1] as Color).a * EDGE_ALPHA))
	for part: Array in body:
		draw_rect(part[0], part[1])
	if blocked:
		_draw_cross(point_at(stop))


## 막힌 자리의 ×.
func _draw_cross(at: Vector2) -> void:
	var center: Vector2i = Vector2i((at / TEXEL).floor())
	var texels: Array[Vector2i] = []
	for step: int in range(-3, 4):
		for side: int in [-1, 1]:
			texels.append(center + Vector2i(step, step * side))
			texels.append(center + Vector2i(step + 1, step * side))
	_draw_texels(texels, BLOCKED_COLOR)


func _draw_mark() -> void:
	var bob: int = BOB_FRAMES[_frame % BOB_FRAMES.size()]
	var tip: Vector2i = Vector2i((mark / TEXEL).floor()) - Vector2i(0, roundi(MARK_GAP / TEXEL) + bob)
	for layer: int in range(2):
		var texels: Array[Vector2i] = []
		for row: int in range(CHEVRON_ROWS):
			for side: int in [-1, 1]:
				for thick: int in range(2):
					texels.append(tip + Vector2i(side * row, -row - thick - layer * CHEVRON_STEP - layer))
		_draw_texels(texels, MARK_COLOR if layer == 0 else ALLY_COLOR)


func _draw_texels(texels: Array[Vector2i], tint: Color) -> void:
	for texel: Vector2i in texels:
		draw_rect(Rect2(Vector2(texel - Vector2i.ONE) * TEXEL, Vector2.ONE * TEXEL * 3.0), OUTLINE_COLOR)
	for texel: Vector2i in texels:
		draw_rect(Rect2(Vector2(texel) * TEXEL, Vector2.ONE * TEXEL), tint)
