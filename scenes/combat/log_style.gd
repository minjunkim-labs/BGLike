class_name CombatLogStyle
extends RefCounted
## 전투 기록 한 줄의 글자 모양. 누가 무엇을 했고 어떻게 됐는지는 밝게, 굴림식은 흐리게 보여 훑어 읽게 한다.
## 글은 바꾸지 않는다. 색을 보지 않아도 `명중`·`실패` 같은 낱말과 순서로 뜻이 남는다.

const ALLY_COLOR: Color = Color("8fb8ff")
const ENEMY_COLOR: Color = Color("ff8a80")
const NO_BREAK: String = "\u00a0"
const DIM_COLOR: Color = UiType.DIM_COLOR

## 굴림식: `· 힘 d20 4 + 0 = 4 (필요 AC 4)`처럼 줄 끝까지 이어지거나, 피해 뒤의 괄호다. 절대실패면이면 식 없이 `×`로 끝난다.
static var _check_formula: RegEx = RegEx.create_from_string(" · [^·]*(?: · [^·]*)*(?:= -?\\d+|×) \\([^()]*\\)$")
static var _short_ending: RegEx = RegEx.create_from_string("(?: · |, )([^·,()=]{1,16})$")
## `성스러운 장막: 건강 d12 [14] · 방어막 14`처럼 결과 앞에 오는 굴림식.
static var _roll_ahead: RegEx = RegEx.create_from_string("(?<=: )[^:·]* \\[\\d+\\] · ")
static var _damage_formula: RegEx = RegEx.create_from_string(" \\(.*\\)(?= · )")


## message를 BBCode로 바꾼다. names는 유닛의 표시 이름과 편 색이다. with_formula가 false면 굴림식을 뺀 결과만 적는다.
static func paint(message: String, names: Dictionary[String, Color], with_formula: bool = true) -> String:
	var line: String = _glued(message.replace("\n", " "))
	var found: RegExMatch = _check_formula.search(line)
	if found == null:
		found = _damage_formula.search(line)
	if found == null:
		found = _roll_ahead.search(line)
	if found == null:
		return _bright(line, names)
	return (_bright(line.substr(0, found.get_start()), names)
		+ ("[color=#%s]%s[/color]" % [DIM_COLOR.to_html(false), _escape(found.get_string())] if with_formula else "")
		+ _bright(line.substr(found.get_end()), {} as Dictionary[String, Color]))


## `남은 HP 16`이나 `남은 이동 1`처럼 수가 붙은 짧은 말이 줄 끝에서 갈라지지 않게, 그 안의 빈칸에서는 줄을 바꾸지 않는다.
static func _glued(line: String) -> String:
	var found: RegExMatch = _short_ending.search(line)
	return line if found == null else line.substr(0, found.get_start(1)) + found.get_string(1).replace(" ", NO_BREAK)


static func _bright(text: String, names: Dictionary[String, Color]) -> String:
	var painted: String = ""
	var rest: String = text
	# 적이 한 일은 뒤집어 칠한다. 적의 명중이 초록이면 나에게 좋은 일로 읽힌다.
	var by_enemy: bool = false
	for unit_name: String in names:
		if text.begins_with(unit_name):
			painted = "[color=#%s]%s[/color]" % [names[unit_name].to_html(false), _escape(unit_name)]
			rest = text.substr(unit_name.length())
			by_enemy = names[unit_name] == ENEMY_COLOR
			break
	rest = UiType.bold_numbers(_escape(rest))
	for word: Array in _outcomes(by_enemy):
		if rest.contains(": " + word[0]):
			rest = rest.replace(": " + word[0], ": [color=#%s][b]%s[/b][/color]" % [(word[1] as Color).to_html(false), word[0]])
			break
	return painted + CombatUnit.decorate_abilities(rest)


static func _outcomes(by_enemy: bool) -> Array[Array]:
	var hit: Color = UiType.BAD_COLOR if by_enemy else UiType.GOOD_COLOR
	var miss: Color = UiType.GOOD_COLOR if by_enemy else UiType.BAD_COLOR
	return [[TranslationServer.tr("명중"), hit], [TranslationServer.tr("성공"), hit],
		[TranslationServer.tr("빗나감"), miss], [TranslationServer.tr("실패"), miss]]


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
