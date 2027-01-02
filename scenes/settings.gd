class_name SettingsScreen
extends ColorRect
## 설정 화면: 마스터·배경음·효과음 음량, 창 모드, 화면 맞춤, 화면 흔들림(#982), 턴 종료 확인, 튜토리얼, 언어(#900). 바꾸는 즉시 설정 파일에 쓰고 적용한다 (#285).
## 타이틀과 일시정지 메뉴가 같은 장면을 자식으로 두고 open()으로 연다. 닫히면 closed를 보낸다.

signal closed

## 언어를 바꿀 수 있는지. 전투 화면과 지난 기록은 이미 만든 문구라 일시정지 메뉴에서는 끈다.
@export var can_change_language: bool = true

@onready var volume_slider: HSlider = %Volume
@onready var volume_label: Label = %VolumeValue
@onready var bgm_slider: HSlider = %BgmVolume
@onready var bgm_label: Label = %BgmVolumeValue
@onready var sfx_slider: HSlider = %SfxVolume
@onready var sfx_label: Label = %SfxVolumeValue
@onready var fullscreen_box: CheckBox = %Fullscreen
@onready var fill_box: CheckBox = %FillScreen
@onready var shake_box: CheckBox = %ScreenShake
@onready var end_turn_box: CheckBox = %EndTurnCheck
@onready var tutorial_box: CheckBox = %Tutorial
@onready var language_name: Label = %LanguageName
@onready var language_button: Button = %Language
@onready var back_button: Button = %Back


func _ready() -> void:
	theme = preload("res://scenes/ui_theme.tres")
	color = UiFrames.SCREEN_DIM
	volume_slider.step = GameSettings.VOLUME_STEP
	volume_slider.value_changed.connect(_on_volume_changed.bind(GameSettings.BUS_MASTER))
	for bus: StringName in [GameSettings.BUS_BGM, GameSettings.BUS_SFX]:
		_slider(bus).step = GameSettings.VOLUME_STEP
		_slider(bus).value_changed.connect(_on_volume_changed.bind(bus))
	fullscreen_box.toggled.connect(_on_fullscreen_toggled)
	fill_box.toggled.connect(_on_fill_toggled)
	shake_box.toggled.connect(_on_shake_toggled)
	end_turn_box.toggled.connect(GameSettings.set_end_turn_check)
	tutorial_box.toggled.connect(GameSettings.set_tutorial)
	language_button.pressed.connect(_on_language_pressed)
	back_button.pressed.connect(close)


func open() -> void:
	for bus: StringName in GameSettings.VOLUME_KEYS:
		var volume: int = GameSettings.volume(bus)
		_slider(bus).set_value_no_signal(volume)
		_show_volume(volume, bus)
	fullscreen_box.set_pressed_no_signal(GameSettings.fullscreen())
	# 쓰기에 실패했어도 적용된 값을 보인다.
	fill_box.set_pressed_no_signal(get_window().content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL)
	shake_box.set_pressed_no_signal(GameSettings.shake_enabled)
	end_turn_box.set_pressed_no_signal(GameSettings.end_turn_check_enabled)
	tutorial_box.set_pressed_no_signal(GameSettings.tutorial_enabled)
	_show_language()
	show()
	volume_slider.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _slider(bus: StringName) -> HSlider:
	match bus:
		GameSettings.BUS_BGM:
			return bgm_slider
		GameSettings.BUS_SFX:
			return sfx_slider
	return volume_slider


## 음소거 버튼이 없으므로 0은 글자로 알린다.
func _show_volume(value: int, bus: StringName) -> void:
	var label: Label = volume_label
	if bus == GameSettings.BUS_BGM:
		label = bgm_label
	elif bus == GameSettings.BUS_SFX:
		label = sfx_label
	label.text = tr("음소거") if value == 0 else "%d%%" % value


## 파일 쓰기에 실패해도(경고만 남김) 화면에 보인 값을 적용한다. 다음 실행에만 남지 않는다.
func _on_volume_changed(value: float, bus: StringName) -> void:
	_show_volume(int(value), bus)
	GameSettings.write(GameSettings.VOLUME_KEYS[bus], int(value))
	GameSettings.apply_volume(int(value), bus)


func _on_fullscreen_toggled(on: bool) -> void:
	GameSettings.write("fullscreen", on)
	GameSettings.apply_window_mode(on)


func _on_fill_toggled(on: bool) -> void:
	GameSettings.write("fill_screen", on)
	GameSettings.apply_screen_fit(get_window(), on)


func _on_shake_toggled(on: bool) -> void:
	GameSettings.write("screen_shake", on)
	GameSettings.shake_enabled = on


## 누를 때마다 다음 언어로 바꾼다. 화면의 문구는 엔진이 알리는 언어 변경에 맞춰 다시 쓴다.
func _on_language_pressed() -> void:
	var available: Array[String] = GameSettings.languages()
	var next: String = available[(available.find(TranslationServer.get_locale()) + 1) % available.size()]
	GameSettings.write("language", next)
	GameSettings.apply_language(next)


## 고를 언어가 하나뿐이면 칸을 숨기고 포커스가 튜토리얼에서 `뒤로`로 바로 간다.
func _show_language() -> void:
	var shown: bool = GameSettings.languages().size() > 1
	language_name.visible = shown
	language_button.visible = shown
	# 쓰기에 실패했어도 적용된 언어를 보인다. 타이틀이 시작할 때 이 목록의 언어로 맞춘다.
	language_button.text = GameSettings.LANGUAGE_NAMES.get(TranslationServer.get_locale(), "")
	language_button.tooltip_text = "" if can_change_language else tr("언어는 타이틀 화면의 설정에서 바꿉니다.")
	language_button.disabled = not can_change_language
	language_button.focus_mode = Control.FOCUS_ALL if can_change_language else Control.FOCUS_NONE
	var reachable: bool = shown and can_change_language
	var below: Control = language_button if reachable else back_button
	var above: Control = language_button if reachable else tutorial_box
	tutorial_box.focus_neighbor_bottom = tutorial_box.get_path_to(below)
	tutorial_box.focus_next = tutorial_box.focus_neighbor_bottom
	back_button.focus_neighbor_top = back_button.get_path_to(above)
	back_button.focus_previous = back_button.focus_neighbor_top


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		for bus: StringName in GameSettings.VOLUME_KEYS:
			_show_volume(int(_slider(bus).value), bus)
		_show_language()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
