class_name HubDie
extends HBoxContainer
## 거점 시설에서 굴리는 주사위 하나(#1166). 전투와 같은 그림·소리·굴리는 시간을 쓴다.
## 눈은 규칙이 이미 정해 저장했고, 여기서는 보이기만 한다.

const DIE_SIDE: float = 48.0
const NUMBER_WIDTH: float = 30.0

## 멈춘 눈이 좋은 결과인지. 눈이 높아도 건 것을 못 맞혔으면 MISS다. 걸거나 노린 것이 없는 굴림만 PLAIN이다.
enum Outcome { PLAIN, HIT, MISS }

var sides: int
## 절대성공이 되는 면의 수.
var absolutes: int
## 멈춰 보이는 면. 0이면 아직 굴리지 않았다.
var value: int = 0
var _art: TextureRect
var _number: Label = UiType.number("")
var _visual_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(die_sides: int, absolute_faces: int = 0) -> void:
	sides = die_sides
	absolutes = absolute_faces
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	_art = UiType.icon(CombatDiceRollView.die_texture(sides, "rolling"), DIE_SIDE)
	# 굴리는 동안 한 자리와 두 자리 눈이 섞여도 옆의 글이 밀리지 않는다.
	_number.custom_minimum_size.x = NUMBER_WIDTH
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_art)
	add_child(_number)


## 굴림 없이 멈춘 면을 보인다. 이어한 화면이 쓴다.
func settle(face: int, outcome: Outcome = Outcome.PLAIN) -> void:
	value = face
	_number.text = CombatChecks.face_text(sides, face, absolutes)
	_number.add_theme_color_override("font_color", UiType.BAD_COLOR if face == 1
		else UiType.TEXT_COLOR if outcome == Outcome.MISS else UiType.LIT_COLOR)
	_art.texture = CombatDiceRollView.die_texture(sides, state_of(face, outcome))


## 굴리다가 face에서 멈춘다. 끝날 때까지 기다릴 수 있다.
func roll_to(face: int, outcome: Outcome = Outcome.PLAIN) -> void:
	_play(SoundVariants.build(SoundVariants.variant_paths("res://scenes/combat/audio/", "dice_roll",
		CombatDiceRollView.ROLL_SOUND_VARIANTS), CombatDiceRollView.ROLL_SOUND_PITCH))
	var last: int = -1
	var elapsed: float = 0.0
	while elapsed < CombatDiceRollView.TUMBLE_TIME:
		var step: int = CombatDiceRollView.rolling_step(elapsed)
		if step != last:
			last = step
			_number.text = CombatChecks.face_text(sides, _visual_rng.randi_range(1, sides))
			_art.texture = CombatDiceRollView.die_texture(sides, "rolling", CombatDiceRollView.rolling_frame(elapsed))
		await get_tree().process_frame
		if not is_inside_tree():
			return
		# 메뉴를 열어 게임이 멈춘 동안에는 주사위도 멈춘다.
		if not can_process():
			continue
		elapsed += get_process_delta_time()
	settle(face, outcome)
	_play(CombatDiceRollView.FAILURE_SOUND if sounds_like_failure(face, outcome) else CombatDiceRollView.SUCCESS_SOUND)


## 멈출 때 실패 소리를 낼지. 소리와 그림은 늘 같은 결과를 말한다.
static func sounds_like_failure(face: int, outcome: Outcome) -> bool:
	return face == 1 or outcome == Outcome.MISS


## 눈과 결과에 맞는 주사위 그림 이름. 절대성공 눈도 건 것을 못 맞혔으면 실패 그림이다.
func state_of(face: int, outcome: Outcome) -> String:
	match CombatChecks.face_kind(sides, face, absolutes):
		CombatChecks.Face.ABSOLUTE_FAILURE:
			return "absolute_failure"
		CombatChecks.Face.ABSOLUTE_SUCCESS:
			return "failure" if outcome == Outcome.MISS else "absolute_success"
	return "failure" if outcome == Outcome.MISS else "success"


func _play(stream: AudioStream) -> void:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = CombatDiceRollView.SOUND_VOLUME_DB
	player.bus = GameSettings.BUS_SFX
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()
