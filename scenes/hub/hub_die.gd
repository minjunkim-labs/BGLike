class_name HubDie
extends DieFace
## 거점 시설에서 굴리는 주사위 하나(#1166). 전투와 같은 그림·소리·굴리는 시간을 쓴다.
## 눈은 규칙이 이미 정해 저장했고, 여기서는 보이기만 한다.

## 멈춘 눈이 좋은 결과인지. 눈이 높아도 건 것을 못 맞혔으면 MISS다. 걸거나 노린 것이 없는 굴림만 PLAIN이다.
enum Outcome { PLAIN, HIT, MISS }

## 절대성공이 되는 면의 수.
var absolutes: int
## 멈춰 보이는 면. 0이면 아직 굴리지 않았다.
var value: int = 0


func _init(die_sides: int, absolute_faces: int = 0) -> void:
	super(die_sides)
	absolutes = absolute_faces


## 굴림 없이 멈춘 면을 보인다. 이어한 화면이 쓴다.
func settle(face: int, outcome: Outcome = Outcome.PLAIN) -> void:
	value = face
	show_result(state_of(face, outcome), CombatChecks.face_text(sides, face, absolutes))


## 굴리다가 face에서 멈춘다. 끝날 때까지 기다릴 수 있다. sound가 있으면 주사위의 결과음 대신 낸다.
func roll_to(face: int, outcome: Outcome = Outcome.PLAIN, sound: AudioStream = null) -> void:
	_play(SoundVariants.build(SoundVariants.variant_paths("res://scenes/combat/audio/", "dice_roll",
		CombatDiceRollView.ROLL_SOUND_VARIANTS), CombatDiceRollView.ROLL_SOUND_PITCH))
	var elapsed: float = 0.0
	while elapsed < CombatDiceRollView.TUMBLE_TIME:
		show_rolling(CombatDiceRollView.rolling_frame(elapsed), Vector2(0.0, -CombatDiceRollView.bounce_height(elapsed)))
		await get_tree().process_frame
		if not is_inside_tree():
			return
		# 메뉴를 열어 게임이 멈춘 동안에는 주사위도 멈춘다.
		if not can_process():
			continue
		elapsed += get_process_delta_time()
	settle(face, outcome)
	if sound != null:
		_play(sound, 0.0)
	else:
		_play(_result_sound(face, outcome))


func _result_sound(face: int, outcome: Outcome) -> AudioStream:
	if sounds_like_failure(face, outcome):
		return CombatDiceRollView.ABSOLUTE_FAILURE_SOUND if state_of(face, outcome) == "absolute_failure" else CombatDiceRollView.FAILURE_SOUND
	return CombatDiceRollView.ABSOLUTE_SUCCESS_SOUND if state_of(face, outcome) == "absolute_success" else CombatDiceRollView.SUCCESS_SOUND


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


func _play(stream: AudioStream, volume_db: float = CombatDiceRollView.SOUND_VOLUME_DB) -> void:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = GameSettings.BUS_SFX
	player.finished.connect(player.queue_free)
	# 결과가 나오는 순간 화면이 주사위를 새로 그리므로, 결과음이 끊기지 않게 시설 화면에 둔다. 화면을 떠나면 함께 멈춘다.
	var host: Node = self
	while host is not HubScreen and host.get_parent() is Control:
		host = host.get_parent()
	host.add_child(player)
	player.play()
