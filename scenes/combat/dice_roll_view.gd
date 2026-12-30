class_name CombatDiceRollView
extends Control
## 굴림 하나를 굴리는 유닛 머리 위의 주사위 그림으로 보인다. 기준값, 주사위의 면 수, 더할 값은 굴리기 전부터 보이고,
## 멈추면 나온 눈이 주사위 앞면에, 합계가 그 옆에, 판정 단어가 아래에 나온다. 유닛이 화면 밖이면 정해진 자리에 이름과 함께 보인다.
## 결과는 CombatChecks가 이미 확정했다. 머리 위가 HUD에 걸리거나 유닛이 쏘려는 참이면 유닛 옆에 둔다.

## 보이던 굴림이 닫혀 다음 차례로 넘어갔다.
signal _turn_passed

const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
## 굴림 소리는 갈래 3개와 높낮이 1/1.06~1.06배(#630). 결과음 둘은 성공·실패를 음정으로 알리므로 그대로다.
const ROLL_SOUND_VARIANTS: int = 3
const ROLL_SOUND_PITCH: float = 1.06
const SUCCESS_SOUND: AudioStream = preload("res://scenes/combat/audio/roll_success.ogg")
const FAILURE_SOUND: AudioStream = preload("res://scenes/combat/audio/roll_fail.ogg")
## 절대성공이면 성공 소리 대신 낸다.
const ABSOLUTE_SUCCESS_SOUND: AudioStream = preload("res://scenes/combat/audio/absolute_success.ogg")

## 굴림 하나의 시간. 매우 빠르게 끝나야 하며 정확한 값은 직접 플레이로 정한다.
const TUMBLE_TIME: float = 0.45
const HOLD_TIME: float = 0.8
## 명중굴림에서 절대성공·절대실패면이 나왔을 때 결과를 보이는 시간(#488, #727). 임시값이며 플레이 후 정한다.
## 내성굴림의 절대면은 강조만 두고 시간은 늘리지 않는다.
const ABSOLUTE_HIT_HOLD_TIME: float = 1.1
## 결과 표시가 끝난 뒤 사라지는 시간(#514). 임시값이며 플레이 후 정한다.
## 차례는 페이드를 기다리지 않고 넘기며, 다음 굴림이 오면 페이드를 끊는다.
const FADE_TIME: float = 0.3
const FACE_CHANGES: int = 8
## 결과 효과 전체 시간. HOLD_TIME보다 짧아 표시 시간·차례·페이드 시점을 바꾸지 않는다. 임시값이며 플레이 후 정한다(#626).
const EFFECT_TIME: float = 0.25
## 절대면의 불티와 파편은 더 오래 퍼진다. 그래도 HOLD_TIME보다 짧다.
const ABSOLUTE_EFFECT_TIME: float = 0.45
## 실패 흔들림 한 칸의 시간. +1, -1, +1, 0 논리px로 이어진다.
const SHAKE_STEP_TIME: float = 0.03
## 절대실패 내려앉음 시간.
const SINK_TIME: float = 0.06
## 성공한 주사위가 멈추며 한 번 튀는 높이(논리px)와 시간, 절대성공이 하얗게 번쩍이는 시간.
const POP: int = 2
const POP_TIME: float = 0.08
const FLASH_TIME: float = 0.07
const FLASH_TINT: Color = Color(2.2, 2.2, 2.2)
const SHAKE_PATTERN: Array[int] = [1, -1, 1, 0]
## 절대성공 불티가 나가는 반지름(논리px)과 방향(도, 위쪽 아홉 방향).
const SPARK_RADIUS_FROM: float = 24.0
const SPARK_RADIUS_TO: float = 38.0
const SPARK_DEGREES: Array[int] = [-180, -157, -135, -112, -90, -67, -45, -22, 0]
## 절대실패 파편의 출발점(주사위 가운데 기준 논리px)과 떨어지는 거리.
const SHARD_START: Array[Vector2i] = [Vector2i(-15, 12), Vector2i(-9, 18), Vector2i(0, 20), Vector2i(9, 18), Vector2i(15, 12)]
const SHARD_FALL: float = 9.0
const SHARD_COLOR: Color = Color("7a4a94")
## 불티와 파편 한 점의 크기.
const EFFECT_DOT: Vector2 = Vector2(2.0, 2.0)
## 굴리는 동안의 튐: 바닥에 닿는 때(초)와 그 앞에 떠오른 높이(논리px). 갈수록 낮아지고, 닿는 때는 굴림 소리의 틱
## (0.05초마다, 마지막은 0.40초의 큰 틱)에 맞췄다. 첫 튐은 던진 주사위가 떨어지는 반쪽만 보인다.
const BOUNCE_LANDINGS: Array[float] = [0.10, 0.25, 0.40]
const BOUNCE_HEIGHTS: Array[float] = [9.0, 8.0, 4.0]
## 사라지는 동안 위로 떠오르는 거리(논리px)와 한 칸 시간. 페이드(FADE_TIME)와 같은 Tween 안에서 돈다.
const LIFT_MAX: int = 2
const LIFT_STEP_TIME: float = 0.1
const PIXEL_ART: Material = preload("res://scenes/combat/art/pixel_art.tres")
const DIE_SIZE: float = DiceArt.SIDE
const DIE_SPACING: float = 2.0
## 능력치 아이콘 표시 크기(48 원본의 0.25배 = 12 논리px)와 면 수 글자와의 간격(#795).
const ABILITY_ICON_SIZE: float = float(CombatUnit.ABILITY_ICON_SIZE)
const ABILITY_ICON_GAP: float = 3.0
## 주사위 왼쪽 두 줄의 가운데 높이. 위는 기준값, 아래는 굴리는 능력치와 면 수(d20)다.
const TARGET_ROW_Y: float = 17.0
const SIDES_ROW_Y: float = 33.0
## 주사위 줄(48) 아래에 판정 단어 줄(12)을 둔 패널. 머리 위에서는 아랫변이 머리 점이다.
const WORD_ROW_Y: float = DIE_SIZE
const WORD_ROW_HEIGHT: float = 12.0
const PANEL_SIZE: Vector2 = Vector2(140.0, 60.0)
## 화면 밖 주사위 자리의 윗변. 턴 순서 막대(아랫변 y 49) 아래이고 맵 중앙 영역 C(y 128~)와 겹치지 않는다.
const OFFSCREEN_TOP: float = 64.0
## 머리 위 점: get_status_label_y()에서 위로 올리는 거리(맵 px). 상태 아이콘 줄 윗변(get_status_label_y() - 5)보다 9 위다.
const HEAD_RISE: float = 14.0
## 머리 위 점을 더 올리는 거리(논리 px). 1배 확대에서도 배경 패널이 상태 아이콘을 덮지 않는다.
const OVERHEAD_GAP: float = 8.0
const SIDE_LABEL_GAP: float = 3.0
const SIDE_LABEL_WIDTH: float = 60.0
const POINTER_SIZE: float = 5.0
const OUTLINE_SIZE: int = 2
## 주사위·글자 묶음을 감싸는 배경 패널 여백과 색(#727). 뒤의 바닥 무늬가 글자에 섞이지 않게 불투명하다.
const BACKDROP_PAD: Vector2 = Vector2(5.0, 3.0)
const BACKDROP_FILL: Color = Color("161a22")
const BACKDROP_BORDER: Color = Color(Color("525e75"), 0.9)
## 머리 위가 HUD에 걸리면 배경 패널을 유닛의 오른쪽이나 왼쪽에 둔다. 유닛 그림 가운데에서 이만큼(맵 px) 떨어뜨린다.
const BESIDE_GAP: float = 16.0
## 유닛 옆 패널의 윗변이 몸 가운데보다 이만큼(논리px) 넘게 내려가면 누구의 굴림인지 알기 어려워 정해진 자리로 보낸다.
const BESIDE_DROP: float = 24.0
## 정해진 자리도 가렸을 때 아래로 내려 보는 간격(논리px).
const OFFSCREEN_STEP: float = 8.0
const NEUTRAL_COLOR: Color = Color("f2e9d8")
const SUCCESS_COLOR: Color = CombatUnit.HEAL_COLOR
const FAILURE_COLOR: Color = CombatUnit.ENEMY_COLOR
const ABSOLUTE_COLOR: Color = Color("f4cf69")
const DISCARDED_ALPHA: float = 0.35
const SOUND_VOLUME_DB: float = -10.0
## 4배속에서는 다음 굴림이 앞 소리가 끝나기 전에 와서, 같은 소리를 겹쳐 재생한다(누적 규칙).
const SOUND_POLYPHONY: int = 4

## 판정 단어의 등급. 합계와 기준값의 차이(여유)로 가르며 규칙 결과(성공/실패)는 바꾸지 않는다.
enum Grade {
	ABSOLUTE_SUCCESS,
	BIG_SUCCESS,
	SUCCESS,
	NARROW_SUCCESS,
	NARROW_FAILURE,
	FAILURE,
	BIG_FAILURE,
	ABSOLUTE_FAILURE,
}

## 여유가 이 값 이상이면 큰 성공, 이 값 이하(음수)면 큰 실패다.
const BIG_MARGIN: int = 5
## 성공의 여유가 이 값 이하면 아슬아슬한 성공, 실패의 여유가 이 값 이상(음수)이면 아슬아슬한 실패다.
const NARROW_SUCCESS_MARGIN: int = 1
const NARROW_FAILURE_MARGIN: int = -1
## 자리를 잴 때 합계 식에 넣는 가장 넓은 수. 게임의 가감·합계는 두 자리를 넘지 않는다.
const WIDEST: int = 88
## 절대면의 단어는 크기를 그대로 두고 굵은 글꼴로 쓴다. 특별함은 주사위 그림과 효과가 알린다.
const ABSOLUTE_WORD_FONT: Font = preload("res://scenes/ui/fonts/Galmuri11-Bold.ttf")


class Die extends RefCounted:
	var shown: String = ""
	var alpha: float = 1.0
	## 멈춘 그림의 결과(DiceArt.RESULTS). 비어 있으면 테가 없다.
	var result: String = ""
	## 판정에 쓰인 주사위. 유리·불리에서 버린 쪽은 흔들리거나 빛나지 않는다.
	var applied: bool = true


## 덮으면 안 되는 자리(화면 논리 좌표의 Array[Rect2]). 전투가 HUD 패널을 준다.
var obstacles: Callable = Callable()

var _roll: CombatDiceRoll
var _dice: Array[Die] = []
var _elapsed: float = 0.0
## 지금 굴림 프레임(0~3)과 멈춘 뒤 지난 시간, 사라지는 동안 떠오른 논리px. 화면에만 있다.
var _frame: int = 0
var _settled_elapsed: float = 0.0
var _lift: int = 0
var _tumbling: bool = false
var _selected: int = 0
## 패널 왼쪽 위(화면 논리 좌표)와 화면 밖 자리에 있는지. 굴리는 유닛을 따라 매 프레임 다시 정한다.
var _origin: Vector2 = Vector2.ZERO
var _offscreen: bool = false
## 유닛 옆에 두었는가. 머리 위가 가렸거나 쏘려는 유닛이다.
var _beside: bool = false
## 쏘려는 유닛이 겨눈 쪽의 반대편(1 오른쪽, -1 왼쪽). 쏘는 굴림이 아니면 0이다. 창이 사라지는 동안 유닛이 돌아서도 창은 자리를 지킨다.
var _behind: float = 0.0
## 옆에 둔 패널이 가리키는 몸 가운데(화면 논리 좌표).
var _body: Vector2 = Vector2.ZERO
var _head: Vector2 = Vector2.INF
var _summary_text: String = ""
## 어떤 결과가 나와도 모자라지 않은 배경 패널(패널 원점 기준). 자리는 이 크기로 정해, 굴리는 눈이나 결과 글자가 바뀌어도 옆으로 튀지 않는다.
var _reserved_rect: Rect2 = Rect2()
## 먼저 온 굴림부터 하나씩 보인다. _tickets는 받은 굴림 수, _serving은 지금 보이는 차례다.
var _tickets: int = 0
var _serving: int = 0
var _summary: Label
var _target: Label
var _sides: Label
var _total: Label
var _backdrop: Control
var _backdrop_rect: Rect2 = Rect2()
var _art: Control
var _pointer: Control
var _roll_player: AudioStreamPlayer
var _success_player: AudioStreamPlayer
var _failure_player: AudioStreamPlayer
var _absolute_player: AudioStreamPlayer
var _fade: Tween


func _ready() -> void:
	theme = UI_THEME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	hidden.connect(set_process.bind(false))
	_backdrop = _make_layer("Backdrop")
	_backdrop.draw.connect(_draw_backdrop)
	_art = _make_layer("Art")
	_art.material = PIXEL_ART
	_art.draw.connect(_draw_art)
	_pointer = _make_layer("Pointer")
	_pointer.draw.connect(_draw_pointer)
	_target = _make_label("Target", HORIZONTAL_ALIGNMENT_RIGHT)
	_sides = _make_label("Sides", HORIZONTAL_ALIGNMENT_RIGHT)
	_total = _make_label("Total", HORIZONTAL_ALIGNMENT_LEFT)
	_summary = _make_label("Summary", HORIZONTAL_ALIGNMENT_CENTER)
	_summary.size = Vector2(PANEL_SIZE.x, WORD_ROW_HEIGHT)
	_roll_player = _make_player("RollSound", SoundVariants.build(
		SoundVariants.variant_paths("res://scenes/combat/audio/", "dice_roll", ROLL_SOUND_VARIANTS), ROLL_SOUND_PITCH))
	_success_player = _make_player("SuccessSound", SUCCESS_SOUND)
	_failure_player = _make_player("FailureSound", FAILURE_SOUND)
	_absolute_player = _make_player("AbsoluteSuccessSound", ABSOLUTE_SUCCESS_SOUND)


## 굴리고 결과를 잠시 보인 뒤 페이드아웃한다. 앞 굴림이 보이는 중이면 그 결과가 닫힐 때까지 차례를 기다린다.
## 기다리지 않는 굴림(독 제거·만능팔)과 기다리는 굴림(명중·회전회오리)이 같은 차례 줄에 선다.
func play(roll: CombatDiceRoll) -> void:
	var ticket: int = _tickets
	_tickets += 1
	while ticket != _serving:
		await _turn_passed
	_begin(roll)
	await get_tree().create_timer(TUMBLE_TIME, false).timeout
	_settle()
	await get_tree().create_timer(hold_time(roll), false).timeout
	_fade = create_tween()
	_fade.set_parallel(true)
	_fade.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	_fade.tween_method(_set_lift, 0.0, FADE_TIME, FADE_TIME)
	_fade.chain().tween_callback(hide)
	_serving += 1
	_turn_passed.emit()


## 명중굴림의 절대성공·절대실패인가. 결과를 오래 보이고 배경음을 낮추는 굴림이다.
static func is_absolute_hit(roll: CombatDiceRoll) -> bool:
	return roll.category == CombatDiceRoll.Category.HIT and roll.result.face != CombatChecks.Face.NORMAL


## 결과가 멈출 때 배경음을 낮추는 굴림(#632). 내성굴림의 절대면은 낮추지 않는다.
static func ducks_music(roll: CombatDiceRoll) -> bool:
	return is_absolute_hit(roll)


## 결과를 보이는 시간. 명중굴림의 절대면만 늘린다.
static func hold_time(roll: CombatDiceRoll) -> float:
	if is_absolute_hit(roll):
		return ABSOLUTE_HIT_HOLD_TIME
	return HOLD_TIME


## 합계와 기준값의 차이. 양수면 기준을 넘긴 만큼이다.
static func margin(result: CombatChecks.RollResult, target_value: int) -> int:
	return result.total - target_value


## 굴린 지 elapsed초일 때의 굴림 프레임. 단계(FACE_CHANGES)마다 다음 그림으로 넘어간다.
static func rolling_frame(elapsed: float) -> int:
	return rolling_step(elapsed) % DiceArt.ROLLING_FRAMES


## 굴린 지 elapsed초일 때의 단계(0~FACE_CHANGES).
static func rolling_step(elapsed: float) -> int:
	return int(clampf(elapsed / TUMBLE_TIME, 0.0, 1.0) * FACE_CHANGES)


## 굴린 지 elapsed초일 때 바닥에서 뜬 높이(논리px). 마지막으로 닿은 뒤에는 0이다.
static func bounce_height(elapsed: float) -> int:
	var from: float = -BOUNCE_LANDINGS[0]
	for index: int in range(BOUNCE_LANDINGS.size()):
		var landing: float = BOUNCE_LANDINGS[index]
		if elapsed < landing:
			var along: float = (elapsed - from) / (landing - from)
			return roundi(BOUNCE_HEIGHTS[index] * 4.0 * along * (1.0 - along))
		from = landing
	return 0


## 멈춘 뒤 주사위의 움직임(논리px). 성공은 한 번 튀고, 실패는 가로로 흔들리고, 절대실패는 내려앉으며 EFFECT_TIME 뒤에는 0이다.
static func die_offset(result: CombatChecks.RollResult, settled_elapsed: float) -> Vector2i:
	if settled_elapsed < 0.0 or settled_elapsed >= EFFECT_TIME:
		return Vector2i.ZERO
	if result.face == CombatChecks.Face.ABSOLUTE_FAILURE:
		return Vector2i(0, 1 if settled_elapsed < SINK_TIME else 0)
	if result.face == CombatChecks.Face.ABSOLUTE_SUCCESS or result.success:
		return Vector2i(0, -POP if settled_elapsed < POP_TIME else 0)
	var index: int = int(settled_elapsed / SHAKE_STEP_TIME)
	return Vector2i(SHAKE_PATTERN[index] if index < SHAKE_PATTERN.size() else 0, 0)


## 절대면의 불티(절대성공)·파편(절대실패) 위치. 주사위 가운데 기준 정수 논리px이고 ABSOLUTE_EFFECT_TIME 뒤에는 비어 있다.
static func effect_pixels(face: CombatChecks.Face, settled_elapsed: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if settled_elapsed < 0.0 or settled_elapsed >= ABSOLUTE_EFFECT_TIME:
		return points
	var progress: float = settled_elapsed / ABSOLUTE_EFFECT_TIME
	match face:
		CombatChecks.Face.ABSOLUTE_SUCCESS:
			# 빠르게 튀어 나가 느려진다. 하나 걸러 덜 나가 고른 고리로 보이지 않는다.
			var out: float = 1.0 - (1.0 - progress) * (1.0 - progress)
			for index: int in range(SPARK_DEGREES.size()):
				var radius: float = lerpf(SPARK_RADIUS_FROM, SPARK_RADIUS_TO - 6.0 * (index % 2), out)
				points.append((Vector2.from_angle(deg_to_rad(SPARK_DEGREES[index])) * radius).round())
		CombatChecks.Face.ABSOLUTE_FAILURE:
			for start: Vector2i in SHARD_START:
				points.append(Vector2(start.x, start.y + roundf(SHARD_FALL * progress * progress)))
	return points


## 판정 단어의 등급. 절대면은 기준값과 상관없고, 나머지는 규칙의 성공/실패를 따라 여유로 세분한다.
## 여유의 부호가 규칙 결과와 어긋나도(성공인데 여유가 음수 등) 규칙을 따른다.
static func grade(result: CombatChecks.RollResult, target_value: int) -> Grade:
	match result.face:
		CombatChecks.Face.ABSOLUTE_SUCCESS:
			return Grade.ABSOLUTE_SUCCESS
		CombatChecks.Face.ABSOLUTE_FAILURE:
			return Grade.ABSOLUTE_FAILURE
	var gap: int = margin(result, target_value)
	if result.success:
		if gap >= BIG_MARGIN:
			return Grade.BIG_SUCCESS
		return Grade.NARROW_SUCCESS if gap <= NARROW_SUCCESS_MARGIN else Grade.SUCCESS
	if gap <= -BIG_MARGIN:
		return Grade.BIG_FAILURE
	return Grade.NARROW_FAILURE if gap >= NARROW_FAILURE_MARGIN else Grade.FAILURE


## 판정 단어. 명중이든 내성이든 같은 말을 쓴다.
static func grade_word(value: Grade) -> String:
	match value:
		Grade.ABSOLUTE_SUCCESS:
			return TranslationServer.tr("절대성공")
		Grade.BIG_SUCCESS:
			return TranslationServer.tr("큰 성공")
		Grade.SUCCESS:
			return TranslationServer.tr("성공")
		Grade.NARROW_SUCCESS:
			return TranslationServer.tr("간신히 성공")
		Grade.NARROW_FAILURE:
			return TranslationServer.tr("아깝게 실패")
		Grade.FAILURE:
			return TranslationServer.tr("실패")
		Grade.BIG_FAILURE:
			return TranslationServer.tr("큰 실패")
		_:
			return TranslationServer.tr("절대실패")


## 주사위 오른쪽의 글. 굴리는 동안은 더할 값만, 멈추면 합계까지 보여 주사위의 눈부터 `14 + 3 = 17`로 읽힌다.
## 절대면은 합계가 뜻이 없어 멈추면 비운다.
static func total_text(result: CombatChecks.RollResult, settled: bool) -> String:
	if settled and result.face != CombatChecks.Face.NORMAL:
		return ""
	var added: int = result.added()
	var text: String = "%s %d" % ["-" if added < 0 else "+", absi(added)]
	return "%s = %d" % [text, result.total] if settled else text


## 패널 왼쪽 위. head는 굴리는 유닛 머리 위 점(화면 논리 좌표)이고 패널 아랫변 가운데가 된다.
## 패널이 화면을 벗어나면 화면 밖 자리(가운데 위, 턴 순서 막대 아래)다. 모두 정수 논리 px이다.
static func panel_origin(head: Vector2, panel: Vector2, screen: Rect2) -> Vector2:
	if is_offscreen(head, panel, screen):
		return Vector2(roundf(screen.position.x + (screen.size.x - panel.x) * 0.5), OFFSCREEN_TOP)
	return (head - Vector2(panel.x * 0.5, panel.y)).round()


## 화면 안에 있어야 하는 폭. 양옆의 글자와 배경 패널 여백(#727)은 패널 밖까지 나가므로 그 폭을 더한다.
static func footprint(dice_count: int) -> Vector2:
	var group: float = dice_count * DIE_SIZE + maxi(0, dice_count - 1) * DIE_SPACING
	return Vector2(maxf(PANEL_SIZE.x, group + 2.0 * (SIDE_LABEL_GAP + SIDE_LABEL_WIDTH)) + 2.0 * BACKDROP_PAD.x,
		PANEL_SIZE.y + 2.0 * BACKDROP_PAD.y)


static func is_offscreen(head: Vector2, panel: Vector2, screen: Rect2, bottom_margin: float = 0.0) -> bool:
	if not head.is_finite():
		return true
	return not screen.encloses(Rect2((head - Vector2(panel.x * 0.5, panel.y - bottom_margin)).round(), panel))


func _make_player(player_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = player_name
	player.stream = stream
	player.volume_db = SOUND_VOLUME_DB
	player.bus = GameSettings.BUS_SFX
	player.max_polyphony = SOUND_POLYPHONY
	add_child(player)
	return player


func _make_layer(layer_name: String) -> Control:
	var layer: Control = Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	return layer


func _make_label(label_name: String, alignment: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = alignment
	label.add_theme_color_override("font_outline_color", CombatUnit.OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	add_child(label)
	return label


func _begin(roll: CombatDiceRoll) -> void:
	if _fade != null:
		_fade.kill()
	modulate.a = 1.0
	_roll = roll
	_dice.clear()
	for index: int in range(roll.result.rolls.size()):
		_dice.append(Die.new())
	_selected = roll.result.selected
	_elapsed = 0.0
	_frame = 0
	_settled_elapsed = 0.0
	_lift = 0
	_tumbling = true
	_behind = _behind_side(roll)
	_reserved_rect = _measure_reserved()
	_target.text = "%s %d" % [roll.target_label, roll.target_value]
	_target.add_theme_color_override("font_color", NEUTRAL_COLOR)
	_sides.text = "d%d" % roll.sides
	_total.text = total_text(roll.result, false)
	_total.add_theme_color_override("font_color", NEUTRAL_COLOR)
	_summary_text = ""
	_summary.text = ""
	visible = true
	set_process(true)
	_update_layout()
	_roll_player.play()
	_art.queue_redraw()


## 나올 수 있는 모든 결과의 글자를 잠깐 놓아 보고 가장 넓은 자리를 잰다. 이번 결과만 재면 창의 자리가 결과를 미리 알린다.
## 부른 쪽(_begin)이 글자를 굴리는 모습으로 다시 채운다.
func _measure_reserved() -> Rect2:
	_offscreen = false
	_target.text = "%s %d" % [_roll.target_label, _roll.target_value]
	_sides.text = "d%d" % _roll.sides
	_total.text = "+ %d = %d" % [WIDEST, WIDEST]
	var rect: Rect2 = Rect2()
	for value: Grade in Grade.values():
		var absolute: bool = value in [Grade.ABSOLUTE_SUCCESS, Grade.ABSOLUTE_FAILURE]
		_style_word(absolute, NEUTRAL_COLOR)
		_summary_text = grade_word(value)
		var laid: Rect2 = _layout_elements(Vector2.ZERO)
		rect = laid if rect.size == Vector2.ZERO else rect.merge(laid)
	# 굵은 글꼴이나 앞 굴림의 색이 남으면 굴리는 동안 보이는 유닛 이름이 결과처럼 보인다.
	_style_word(false, NEUTRAL_COLOR)
	return rect


func _style_word(absolute: bool, color: Color) -> void:
	_summary.add_theme_color_override("font_color", color)
	if absolute:
		_summary.add_theme_font_override("font", ABSOLUTE_WORD_FONT)
	else:
		_summary.remove_theme_font_override("font")


func _process(delta: float) -> void:
	if _roll == null:
		return
	if _tumbling:
		_elapsed += delta
		_frame = rolling_frame(_elapsed)
	else:
		_settled_elapsed += delta
	_update_layout()


## 사라지는 동안 위로 떠오른 논리px. 정수 단계로만 움직여 텍셀이 정수 화면 px에 놓인다.
func _set_lift(elapsed: float) -> void:
	_lift = mini(LIFT_MAX, int(elapsed / LIFT_STEP_TIME))


func _settle() -> void:
	_tumbling = false
	_settled_elapsed = 0.0
	var result: CombatChecks.RollResult = _roll.result
	var color: Color = SUCCESS_COLOR if result.success else FAILURE_COLOR
	var absolute: bool = result.face != CombatChecks.Face.NORMAL
	for index: int in range(_dice.size()):
		var die: Die = _dice[index]
		die.shown = result.roll_text(index)
		die.applied = index == _selected
		if die.applied:
			die.result = ("absolute_" if absolute else "") + ("success" if result.success else "failure")
		else:
			# 버린 주사위는 결과의 색을 받지 않는다. 절대실패면에는 숫자가 없으므로 ×가 있는 그림을 쓴다.
			die.result = "absolute_failure" if die.shown == CombatChecks.FAILURE_MARK else ""
			die.alpha = DISCARDED_ALPHA
	_total.text = total_text(result, true)
	_total.add_theme_color_override("font_color", color)
	_summary_text = grade_word(grade(result, _roll.target_value))
	_style_word(absolute, ABSOLUTE_COLOR if absolute and result.success else color)
	(_failure_player if not result.success else _absolute_player if absolute else _success_player).play()
	if ducks_music(_roll):
		GameMusic.duck(get_tree())
	_update_layout()
	_art.queue_redraw()


## 굴리는 유닛 머리 위 점(화면 논리 좌표). 유닛이 없거나 장면 밖이면 INF다.
func _head_point() -> Vector2:
	var roller: CombatUnit = _roll.roller
	if roller == null or not is_instance_valid(roller) or not roller.is_inside_tree():
		return Vector2.INF
	var local: Vector2 = Vector2(0.0, roller.floor_offset_y + roller.get_status_label_y() - HEAD_RISE)
	return roller.get_global_transform_with_canvas() * local - Vector2(0.0, OVERHEAD_GAP)


static func _behind_side(roll: CombatDiceRoll) -> float:
	var shooting: bool = (roll.category == CombatDiceRoll.Category.HIT and is_instance_valid(roll.roller)
		and roll.roller.is_ranged_attack())
	return 0.0 if not shooting else (1.0 if roll.roller.facing_left else -1.0)


## 굴리는 유닛을 따라 패널을 옮긴다. 화면 밖이면 정해진 자리에 두고 유닛 이름과 방향을 더한다.
func _update_layout() -> void:
	if _roll == null:
		return
	_head = _head_point()
	var screen: Rect2 = get_viewport_rect()
	var blocked: Array[Rect2] = _blocked_rects()
	# 쏘려는 유닛은 머리 위보다 겨눈 쪽의 반대편을 먼저 본다. 결과가 나온 뒤 날아갈 투사체와 대상을 덮지 않는다.
	_beside = _behind != 0.0 and _place_beside(screen, blocked, [_behind])
	if not _beside:
		_place(screen, blocked)
	if _beside:
		# 굴리는 동안과 멈춘 뒤에 창의 폭이 같아야 유닛 바로 옆에 붙어 있고 옆으로 흔들리지 않는다.
		var claimed: Rect2 = _claimed_rect()
		_backdrop_rect.position.x = claimed.position.x
		_backdrop_rect.size.x = claimed.size.x
	_backdrop.queue_redraw()
	_art.queue_redraw()
	_pointer.queue_redraw()


## 머리 위, 유닛 옆, 화면의 정해진 자리 순으로 비는 곳에 둔다.
func _place(screen: Rect2, blocked: Array[Rect2]) -> void:
	_offscreen = is_offscreen(_head, footprint(_dice.size()), screen, BACKDROP_PAD.y)
	_origin = panel_origin(Vector2.INF if _offscreen else _head, PANEL_SIZE, screen)
	_backdrop_rect = _layout_elements(_origin - Vector2(0.0, _lift))
	var overhead: bool = not _offscreen and _fits(screen, blocked)
	_beside = not overhead and _place_beside(screen, blocked, [1.0, -1.0])
	_offscreen = not overhead and not _beside
	if _offscreen:
		_origin = panel_origin(Vector2.INF, PANEL_SIZE, screen)
		_backdrop_rect = _layout_elements(_origin - Vector2(0.0, _lift))
		_clear_offscreen_spot(screen, blocked)


func _blocked_rects() -> Array[Rect2]:
	var none: Array[Rect2] = []
	return obstacles.call() as Array[Rect2] if obstacles.is_valid() else none


## 떠오르기 전의 배경 패널. 어떤 결과가 나와도 모자라지 않은 자리와 사라지며 떠오를 자리까지 더한다.
func _claimed_rect() -> Rect2:
	return Rect2(_backdrop_rect.position + Vector2(0.0, _lift), _backdrop_rect.size).merge(
		Rect2(_reserved_rect.position + _origin, _reserved_rect.size)).grow_side(SIDE_TOP, LIFT_MAX)


## 화면 안에 있고 HUD를 덮지 않는가.
func _fits(screen: Rect2, blocked: Array[Rect2]) -> bool:
	var rect: Rect2 = _claimed_rect()
	return screen.encloses(rect) and not blocked.any(func(area: Rect2) -> bool: return area.intersects(rect))


## 유닛의 옆에서 sides 순서(1 오른쪽, -1 왼쪽)로 비는 쪽에 둔다. 모두 안 되거나 유닛이 화면 밖이면 false다. 몸 높이 가운데에 맞추고, HUD에 걸리면 그 아래로 내린다.
func _place_beside(screen: Rect2, blocked: Array[Rect2], sides: Array[float]) -> bool:
	if not _head.is_finite():
		return false
	_offscreen = false
	var roller: CombatUnit = _roll.roller
	var canvas: Transform2D = roller.get_global_transform_with_canvas()
	var body: Vector2 = canvas * Vector2(0.0, roller.floor_offset_y - BESIDE_GAP)
	if not screen.has_point(body):
		return false
	_body = body
	var gap: float = BESIDE_GAP * absf(canvas.get_scale().x)
	for side: float in sides:
		_origin = (body - PANEL_SIZE * 0.5).round()
		_backdrop_rect = _layout_elements(_origin - Vector2(0.0, _lift))
		var rect: Rect2 = _claimed_rect()
		var shift: float = roundf(body.x + side * gap - (rect.position.x if side > 0.0 else rect.end.x))
		_origin.x += shift
		rect.position.x += shift
		for _pass: int in range(blocked.size()):
			for area: Rect2 in blocked:
				if area.intersects(rect):
					var drop: float = ceilf(area.end.y - rect.position.y)
					rect.position.y += drop
					_origin.y += drop
		_backdrop_rect = _layout_elements(_origin - Vector2(0.0, _lift))
		if _fits(screen, blocked) and _origin.y - body.y <= BESIDE_DROP:
			return true
	return false


## 정해진 자리도 HUD에 걸리면 비는 데까지 아래로 내린다. 빈 데가 없으면 정해진 자리에 그대로 둔다.
func _clear_offscreen_spot(screen: Rect2, blocked: Array[Rect2]) -> void:
	var home: Vector2 = _origin
	while not _fits(screen, blocked):
		_origin.y += OFFSCREEN_STEP
		if _origin.y + PANEL_SIZE.y > screen.end.y:
			_origin = home
			break
		_backdrop_rect = _layout_elements(_origin - Vector2(0.0, _lift))
	_backdrop_rect = _layout_elements(_origin - Vector2(0.0, _lift))


func _ability_icon() -> Texture2D:
	if _roll == null or _roll.ability < 0 or _roll.ability >= CombatUnit.ABILITY_IDS.size():
		return null
	return CombatUnit.ability_icon(_roll.ability as CombatUnit.Ability)


## 면 수 글자의 왼쪽.
func _ability_icon_rect(base: Vector2, left: float) -> Rect2:
	return Rect2(Vector2(roundf(left - SIDE_LABEL_GAP - _text_width(_sides) - ABILITY_ICON_GAP - ABILITY_ICON_SIZE),
		roundf(base.y + SIDES_ROW_Y - ABILITY_ICON_SIZE * 0.5)), Vector2.ONE * ABILITY_ICON_SIZE)


func _layout_elements(base: Vector2) -> Rect2:
	var group: float = _group_width()
	var left: float = base.x + PANEL_SIZE.x * 0.5 - group * 0.5
	for row: Array in [[_target, TARGET_ROW_Y], [_sides, SIDES_ROW_Y]]:
		var label: Label = row[0]
		label.size.x = SIDE_LABEL_WIDTH
		label.position = Vector2(roundf(left - SIDE_LABEL_GAP - SIDE_LABEL_WIDTH), roundf(base.y + row[1] - label.size.y * 0.5))
	_total.position = Vector2(roundf(left + group + SIDE_LABEL_GAP), roundf(base.y + (DIE_SIZE - _total.size.y) * 0.5))
	var word: String = _summary_text
	if _offscreen and _roll.roller != null and is_instance_valid(_roll.roller):
		var owner_name: String = _roll.roller.get_display_name()
		word = owner_name if word.is_empty() else "%s · %s" % [owner_name, word]
	_summary.text = word
	var summary_width: float = _text_width(_summary)
	var summary_box_width: float = maxf(PANEL_SIZE.x, ceilf(summary_width))
	var summary_box_height: float = maxf(WORD_ROW_HEIGHT, ceilf(_summary.get_minimum_size().y))
	_summary.size = Vector2(summary_box_width, summary_box_height)
	_summary.position = Vector2(roundf(base.x + (PANEL_SIZE.x - summary_box_width) * 0.5),
		roundf(base.y + WORD_ROW_Y + (WORD_ROW_HEIGHT - summary_box_height) * 0.5))
	return _compute_backdrop_rect(base, left, group, summary_width)


func _text_width(label: Label) -> float:
	if label.text.is_empty():
		return 0.0
	return maxf(label.get_minimum_size().x, label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x)


## 주사위와 양옆의 글·아이콘·판정 단어 줄을 모두 감싸는 배경 패널 사각형(정수 논리 px, #727, #795).
func _compute_backdrop_rect(base: Vector2, left: float, group: float, summary_width: float) -> Rect2:
	var min_x: float = left - SIDE_LABEL_GAP - maxf(_text_width(_target), _text_width(_sides))
	if _ability_icon() != null:
		min_x = minf(min_x, _ability_icon_rect(base, left).position.x)
	var max_x: float = left + group + SIDE_LABEL_GAP + _text_width(_total)
	var min_y: float = base.y
	var max_y: float = base.y + DIE_SIZE
	if not _summary.text.is_empty():
		var summary_left: float = _summary.position.x + (_summary.size.x - summary_width) * 0.5
		min_x = minf(min_x, summary_left)
		max_x = maxf(max_x, summary_left + summary_width)
		max_y = maxf(max_y, maxf(base.y + PANEL_SIZE.y, _summary.position.y + _summary.size.y))
	var top_left: Vector2 = Vector2(floorf(min_x - BACKDROP_PAD.x), floorf(min_y - BACKDROP_PAD.y))
	var bottom_right: Vector2 = Vector2(ceilf(max_x + BACKDROP_PAD.x), ceilf(max_y + BACKDROP_PAD.y))
	return Rect2(top_left, bottom_right - top_left)


func _draw_backdrop() -> void:
	if _roll == null or _dice.is_empty() or _backdrop_rect.size == Vector2.ZERO:
		return
	_backdrop.draw_rect(_backdrop_rect, BACKDROP_FILL, true)
	_backdrop.draw_rect(_backdrop_rect, BACKDROP_BORDER, false, 1.0)


func _group_width() -> float:
	return _dice.size() * DIE_SIZE + maxi(0, _dice.size() - 1) * DIE_SPACING


func _draw_art() -> void:
	if _roll == null or _dice.is_empty():
		return
	var base: Vector2 = _origin - Vector2(0.0, _lift)
	var left: float = base.x + PANEL_SIZE.x * 0.5 - _group_width() * 0.5
	var icon: Texture2D = _ability_icon()
	if icon != null:
		_art.draw_texture_rect(icon, _ability_icon_rect(base, left), false)
	var offset: Vector2 = Vector2(0, -bounce_height(_elapsed)) if _tumbling else Vector2(die_offset(_roll.result, _settled_elapsed))
	for index: int in range(_dice.size()):
		var die: Die = _dice[index]
		var at: Vector2 = Vector2(left + index * (DIE_SIZE + DIE_SPACING), base.y)
		if _tumbling:
			_art.draw_texture(DiceArt.rolling(_roll.sides, _frame), at + offset)
			continue
		# 멈춘 뒤 흔들림·내려앉음은 적용한 주사위만 받는다.
		if die.applied:
			at += offset
		var tint: Color = Color(1.0, 1.0, 1.0, die.alpha)
		if die.result == "absolute_success" and _settled_elapsed < FLASH_TIME:
			tint = FLASH_TINT
		_art.draw_texture(DiceArt.resting(_roll.sides, die.result), at, tint)
		DiceArt.draw_number(_art, _roll.sides, die.shown, at, tint)
		if die.applied:
			_draw_effect(at + Vector2.ONE * DIE_SIZE * 0.5)


## 절대면의 불티(금색)·파편(보라)을 주사위 둘레에 찍고 효과가 끝나갈수록 흐리게 한다.
func _draw_effect(center: Vector2) -> void:
	var face: CombatChecks.Face = _roll.result.face
	var color: Color = ABSOLUTE_COLOR if face == CombatChecks.Face.ABSOLUTE_SUCCESS else SHARD_COLOR
	color.a = 1.0 - _settled_elapsed / ABSOLUTE_EFFECT_TIME
	for point: Vector2 in effect_pixels(face, _settled_elapsed):
		_art.draw_rect(Rect2(center + point - EFFECT_DOT * 0.5, EFFECT_DOT), color)


func _draw_pointer() -> void:
	var points: PackedVector2Array = _pointer_points()
	if not points.is_empty():
		_pointer.draw_colored_polygon(points, NEUTRAL_COLOR)


## 화면 밖이거나 유닛 옆에 둔 패널에서 굴리는 유닛 쪽을 가리키는 작은 삼각형. 첫 점이 끝이다. 머리 위에 있으면 비어 있다.
func _pointer_points() -> PackedVector2Array:
	if _roll == null or not (_offscreen or _beside) or not _head.is_finite():
		return PackedVector2Array()
	var box: Rect2 = _backdrop_rect if _backdrop_rect.size != Vector2.ZERO else Rect2(_origin, PANEL_SIZE)
	var direction: Vector2
	var base: Vector2
	if _beside:
		# 몸 바로 옆이라 유닛 쪽 변에서 옆을 가리킨다. 머리 쪽을 가리키면 위를 향해 어긋나 보인다.
		direction = Vector2.RIGHT if _body.x > box.get_center().x else Vector2.LEFT
		base = Vector2((box.end.x + 1.0) if direction.x > 0.0 else (box.position.x - 1.0),
			clampf(_body.y, box.position.y + POINTER_SIZE, box.end.y - POINTER_SIZE))
	else:
		var center: Vector2 = box.get_center()
		direction = (_head - center).normalized()
		if direction == Vector2.ZERO:
			return PackedVector2Array()
		var half: Vector2 = box.size * 0.5
		var reach: float = minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
		base = center + direction * (reach + 1.0)
	var side: Vector2 = direction.orthogonal() * POINTER_SIZE * 0.6
	return PackedVector2Array([base + direction * POINTER_SIZE, base + side, base - side])
