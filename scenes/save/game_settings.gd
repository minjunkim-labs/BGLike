class_name GameSettings
extends RefCounted
## 설정 파일. 게임 저장과 다른 파일이라 새 게임·졸업·런 종료(GameSave.delete)가 지우지 않는다 (docs/adr/0003).

const SECTION: String = "settings"
## 마스터 음량(%)의 처음 값과 한 단계. 0은 음소거다 (#285).
const VOLUME_DEFAULT: int = 80
const VOLUME_STEP: int = 10
## 오디오 버스 (default_bus_layout.tres): BGM·SFX는 Master로, UI는 SFX로 보낸다 (#558).
const BUS_MASTER: StringName = &"Master"
const BUS_BGM: StringName = &"BGM"
const BUS_SFX: StringName = &"SFX"
const BUS_UI: StringName = &"UI"
## 음량을 따로 저장하는 버스의 설정 키. 배경음·효과음은 마스터가 이미 낮추므로 처음에는 100%다.
const VOLUME_KEYS: Dictionary = {
	BUS_MASTER: "master_volume",
	BUS_BGM: "bgm_volume",
	BUS_SFX: "sfx_volume",
}
const VOLUME_DEFAULTS: Dictionary = {
	BUS_MASTER: VOLUME_DEFAULT,
	BUS_BGM: 100,
	BUS_SFX: 100,
}

## 고를 수 있는 화면 언어와 그 언어로 적은 이름. 이 순서로 보인다 (docs/adr/0001).
const LANGUAGE_NAMES: Dictionary[String, String] = {
	"ko": "한국어",  # NO_TRANSLATE: 언어 이름은 그 언어로 적는다
	"en": "English",
}

## 테스트는 다른 경로로 바꾼다.
static var path: String = "user://settings.cfg"
## 적용한 화면 흔들림(#982). apply()와 설정 칸이 바꾸고, 파일 쓰기에 실패해도 이 값을 따른다.
static var shake_enabled: bool = true
## 적용한 턴 종료 확인. apply()와 설정 칸, 확인 창의 다시 묻지 않기가 바꾸고, 파일 쓰기에 실패해도 이 값을 따른다.
static var end_turn_check_enabled: bool = true
## 적용한 튜토리얼 켜고 끄기. 끄면 단계 안내와 처음 만날 때의 안내가 모두 나오지 않는다.
static var tutorial_enabled: bool = true
## 튜토리얼을 켜거나 끄거나 처음부터 다시 볼 때마다 오른다. 열려 있는 화면이 이 값이 바뀐 것을 보고 안내를 다시 고른다.
static var tutorial_revision: int = 0


## 저장한 값. 파일이 없거나 읽을 수 없거나 값의 타입이 fallback과 다르면 fallback이다.
static func read(key: String, fallback: Variant) -> Variant:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return fallback
	var value: Variant = config.get_value(SECTION, key, fallback)
	return value if typeof(value) == typeof(fallback) else fallback


## 다른 키는 그대로 두고 key만 바꾼다. 쓰기는 게임 저장과 같은 원자적 쓰기다.
static func write(key: String, value: Variant) -> Error:
	var config: ConfigFile = ConfigFile.new()
	config.load(path)  # 없거나 깨졌으면 빈 설정에서 시작한다.
	config.set_value(SECTION, key, value)
	return GameSave.write_atomic(path, config.encode_to_text().to_utf8_buffer())


## 저장한 버스 음량(%)(처음은 마스터). 손으로 고친 파일도 0–100의 한 단계 값으로 맞춘다.
static func volume(bus: StringName = BUS_MASTER) -> int:
	var fallback: int = VOLUME_DEFAULTS[bus]
	return snappedi(clampi(read(VOLUME_KEYS[bus], fallback), 0, 100), VOLUME_STEP)


static func fullscreen() -> bool:
	return read("fullscreen", false)


## 꽉 채우기. 처음은 켬이다(#1119). 끄면 정수 배율이라 창 크기에 따라 남는 자리가 검은 테두리가 된다 (docs/adr/0002).
static func fill_screen() -> bool:
	return read("fill_screen", true)


## 강한 타격의 화면 흔들림(#982). 처음은 켬이다.
static func screen_shake() -> bool:
	return read("screen_shake", true)


## 때릴 수 있는 적을 두고 턴을 끝낼 때 한 번 더 묻기. 처음은 켬이다.
static func end_turn_check() -> bool:
	return read("end_turn_check", true)


static func set_end_turn_check(on: bool) -> void:
	write("end_turn_check", on)
	end_turn_check_enabled = on


## 이미 본 튜토리얼 단계와 한 줄 안내의 이름(#1095). 게임 저장 삭제와 무관하게 유지한다.
static func tutorial_seen() -> PackedStringArray:
	return read("tutorial_seen", PackedStringArray())


static func mark_tutorial_seen(id: String) -> Error:
	var seen: PackedStringArray = tutorial_seen()
	if id in seen:
		return OK
	seen.append(id)
	return write("tutorial_seen", seen)


## 튜토리얼을 보일지. 처음은 켬이다.
static func tutorial() -> bool:
	return read("tutorial", true)


## 켜면 이미 본 안내도 처음부터 다시 보인다. 다 본 사람이 켜도 아무 일이 없으면 고장으로 읽힌다.
static func set_tutorial(on: bool) -> void:
	write("tutorial", on)
	tutorial_enabled = on
	if on:
		reset_tutorial()
	tutorial_revision += 1


## 1-1을 이긴 적이 있는지. 없으면 새 1-1이 첫 판용 배치다(#900). 안내를 다시 봐도 이 기록은 지우지 않는다.
## 이 기록을 만들기 전에 이긴 사람은 승리 뒤에만 열리는 첫 정비 안내를 본 것으로 알아본다.
static func first_stage_won() -> bool:
	return read("first_stage_won", false) or TutorialContent.PREPARATION in tutorial_seen()


static func mark_first_stage_won() -> Error:
	return OK if read("first_stage_won", false) else write("first_stage_won", true)


## 본 것을 모두 지운다.
static func reset_tutorial() -> Error:
	# 이긴 기록을 옮겨 적지 못하면 본 것도 지우지 않는다.
	var error: Error = mark_first_stage_won() if first_stage_won() else OK
	return error if error != OK else write("tutorial_seen", PackedStringArray())


## 번역 파일이 등록된 언어. 하나뿐이면 설정 화면이 언어 칸을 숨긴다.
static func languages() -> Array[String]:
	var loaded: PackedStringArray = TranslationServer.get_loaded_locales()
	var found: Array[String] = []
	found.assign(LANGUAGE_NAMES.keys().filter(func(locale: String) -> bool: return locale in loaded))
	return found


## 화면 언어. 고른 적이 없으면 지금 언어(처음에는 OS 언어)를 따르고, 그 번역이 없으면 영어, 영어도 없으면 한국어다.
static func language() -> String:
	var available: Array[String] = languages()
	for locale: String in [read("language", ""), TranslationServer.get_locale().get_slice("_", 0), "en"]:
		if locale in available:
			return locale
	return "ko"


static func apply_language(locale: String) -> void:
	if TranslationServer.get_locale() != locale:
		TranslationServer.set_locale(locale)


## 저장한 값을 언어와 음량 버스, 창에 적용한다. 게임을 시작할 때(타이틀) 부른다.
static func apply(window: Window) -> void:
	apply_language(language())
	for bus: StringName in VOLUME_KEYS:
		apply_volume(volume(bus), bus)
	apply_window_mode(fullscreen())
	apply_screen_fit(window, fill_screen())
	shake_enabled = screen_shake()
	end_turn_check_enabled = end_turn_check()
	tutorial_enabled = tutorial()


static func apply_volume(percent: int, bus: StringName = BUS_MASTER) -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), percent / 100.0)


static func apply_window_mode(full_screen: bool) -> void:
	# 창 모드에서는 최대화·최소화한 창을 그대로 둔다.
	var full: bool = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full != full_screen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full_screen
			else DisplayServer.WINDOW_MODE_WINDOWED)


## 켜면 소수 배율로 창을 빈틈없이 채운다. 맵 카메라는 원점을 실제 화면 픽셀에 맞춘다 (docs/adr/0002).
static func apply_screen_fit(window: Window, fill: bool) -> void:
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if fill \
		else Window.CONTENT_SCALE_STRETCH_INTEGER
