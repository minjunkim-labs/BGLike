class_name CombatActionNote
extends RefCounted
## 동작을 고른 동안의 안내. 무엇을 골랐는지(title), 지금 알아야 할 수치(facts), 조심할 것(warnings), 다음에 누를 것(step)을 나눠 담는다.
## 화면에는 CombatActionNoteView가 보이고, text()는 같은 내용을 한 줄에 하나씩 적은 평문이다.
## 동작이 쓰는 자원과 스킬 규칙은 스킬 바와 스킬 설명 창이 보이므로 여기에 되풀이하지 않는다.

var title: String = ""
## 그림을 앞에 붙일 동작. 없으면 비어 있다.
var action: String = ""
var facts: Array[String] = []
## facts 가운데 뒤따르는 줄의 이름. 흐리게 보인다.
var heads: Array[String] = []
var warnings: Array[String] = []
## 누를 마우스 버튼. 누를 것이 없으면 MOUSE_BUTTON_NONE이다.
var button: MouseButton = MOUSE_BUTTON_NONE
## 아직 고르지 않았으면 고를 칸이나 대상, 골랐으면 다시 눌러 할 일.
var step: String = ""
## 이미 골라서 같은 곳을 한 번 더 누르면 실행하는지.
var confirms: bool = false


static func of(for_action: String) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.new()
	note.action = for_action
	note.title = CombatActionRules.NAMES[for_action]
	return note


static func plain(line: String) -> CombatActionNote:
	var note: CombatActionNote = CombatActionNote.new()
	if not line.is_empty():
		note.facts.assign(line.split("\n"))
	return note


## 고를 칸이나 대상을 알린다.
func pick(what: String, with: MouseButton = MOUSE_BUTTON_LEFT) -> CombatActionNote:
	button = with
	step = what
	confirms = false
	return self


## 같은 곳을 한 번 더 누르면 할 일을 알린다.
func confirm(what: String, with: MouseButton = MOUSE_BUTTON_LEFT) -> CombatActionNote:
	button = with
	step = what
	confirms = true
	return self


func fact(line: String) -> CombatActionNote:
	if not line.is_empty():
		facts.append(line)
	return self


## 아래 줄들이 무엇의 수치인지 알리는 이름.
func head(line: String) -> CombatActionNote:
	heads.append(line)
	return fact(line)


func warn(line: String) -> CombatActionNote:
	if not line.is_empty():
		warnings.append(line)
	return self


## 누를 버튼 뒤에 붙는 말.
func step_label() -> String:
	return TranslationServer.tr("한 번 더: %s") % step if confirms else step


func text() -> String:
	var lines: Array[String] = []
	if not title.is_empty():
		lines.append(title)
	lines.append_array(facts)
	lines.append_array(warnings)
	if not step.is_empty():
		match button:
			MOUSE_BUTTON_LEFT:
				lines.append(TranslationServer.tr("좌클릭 %s") % step_label())
			MOUSE_BUTTON_RIGHT:
				lines.append(TranslationServer.tr("우클릭 %s") % step_label())
			_:
				lines.append(step_label())
	return "\n".join(lines)
