extends Node
## UI 효과음(#628). 장면에 들어오는 모든 버튼에 클릭·사용 불가 소리를 달고, ui_cancel 입력에 취소 소리를 낸다.
## UI 버스(SFX로 나간다)로 내보내므로 효과음 음량을 따른다. 입력을 소비하지 않는다.
## 마우스를 올리거나 키보드 포커스를 옮길 때는 소리를 내지 않는다. 카드나 초상을 훑으면 소리가 줄지어 나기 때문이다.
## 골드를 주고받는 버튼은 `press_cue` 메타에 `coins`를 적어 클릭 대신 동전 소리를 낸다.
## `jackpot`은 조개 동아리에서 조개를 땄을 때 그 화면이 직접 낸다.
## 소리마다 파일 하나를 높낮이를 바꾸지 않고 낸다. 같은 입력은 언제나 같은 소리다.

const AUDIO_DIR: String = "res://scenes/ui/audio/"
## 같은 소리를 겹쳐 내는 수의 상한(#631). 입력 하나에 소리 하나라 전투(4)보다 작게 둔다. 값은 사람이 듣고 조정한다.
const MAX_POLYPHONY: int = 2
const CUES: Dictionary = {
	&"ui_click": -10.0,
	&"ui_cancel": -10.0,
	&"ui_disabled": -10.0,
	&"coins": 0.0,
	&"jackpot": 0.0,
}

signal played(cue: StringName)

var _players: Dictionary[StringName, AudioStreamPlayer] = {}


func _ready() -> void:
	# 일시정지 메뉴(get_tree().paused)와 도움말도 이 소리를 내야 한다.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for cue: StringName in CUES:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = String(cue).to_pascal_case()
		player.stream = load(AUDIO_DIR + String(cue) + ".ogg") as AudioStream
		player.volume_db = float(CUES[cue])
		player.max_polyphony = MAX_POLYPHONY
		player.bus = GameSettings.BUS_UI
		add_child(player)
		_players[cue] = player
	get_tree().node_added.connect(_on_node_added)
	# 화면(설정·일시정지)이 _input에서 Esc를 소비해도 취소음이 나야 한다. 창 입력은 노드 전파보다 먼저 온다.
	get_tree().root.window_input.connect(_on_window_input)


func player(cue: StringName) -> AudioStreamPlayer:
	return _players.get(cue)


func play(cue: StringName) -> void:
	var sound: AudioStreamPlayer = _players.get(cue)
	if sound == null:
		return
	sound.play()
	played.emit(cue)


func _on_window_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		play(&"ui_cancel")


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button: BaseButton = node as BaseButton
		button.pressed.connect(_on_pressed.bind(button))
		button.gui_input.connect(_on_gui_input.bind(button))


func _on_pressed(button: BaseButton) -> void:
	play(button.get_meta(&"press_cue", &"ui_click"))


func _on_gui_input(event: InputEvent, button: BaseButton) -> void:
	if (button.disabled and event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		play(&"ui_disabled")
