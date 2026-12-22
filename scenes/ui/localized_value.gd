class_name LocalizedValue
extends RefCounted
## 언어가 바뀌면 다시 만드는 값 (docs/adr/0001). 번역한 문구가 든 static 표와 문구에 기대는 정규식이 쓴다.
## 같은 언어에서는 처음 만든 값을 그대로 돌려준다.

var _build: Callable
var _locale: String = ""
var _value: Variant


func _init(build: Callable) -> void:
	_build = build


func value() -> Variant:
	var locale: String = TranslationServer.get_locale()
	if _locale != locale:
		_locale = locale
		_value = _build.call()
	return _value


## 한국어 원문을 보이는 중인지. 다른 언어의 번역이 없으면 원문이 그대로 나오므로 그때도 참이다.
static func is_source_language() -> bool:
	var translation: Translation = TranslationServer.get_translation_object(TranslationServer.get_locale())
	return translation == null or translation.locale.begins_with("ko")
