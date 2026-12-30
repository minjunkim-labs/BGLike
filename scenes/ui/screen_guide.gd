class_name ScreenGuide
extends Control
## 정비나 거점 화면을 처음 열 때 누를 곳을 하나씩 짚는 안내. 문구와 짚을 곳은 `TutorialContent.GUIDES`가 갖는다.
## 조작을 막지 않으며, 짚은 곳을 직접 눌러도 다음으로 넘어간다.
## 짚을 곳을 노드 이름으로 매번 다시 찾아, 화면이 칸을 새로 만들거나 자리를 옮겨도 따라간다.

## 짚은 곳이 이만큼(프레임) 내내 없으면 다른 걸음을 찾는다. 화면이 칸을 새로 만들면 한두 프레임은 넓이가 0이다.
const LOST_FRAMES: int = 4
## 이번 실행에서 다 본 안내와 그때의 `GameSettings.tutorial_revision`. 자동 저장이 꺼진 테스트 진입은 설정 파일을 건드리지 않으므로 여기에만 적는다.
static var _finished: Dictionary[String, int] = {}

var id: String
var overlay: TutorialOverlay = TutorialOverlay.new()
## 이번에 보일 걸음의 번호들과 그중 지금 것. 보이지 않는 동안 _now는 -1이다.
var _due: Array[int] = []
var _now: int = -1
## 안내 창에 보이는 걸음. 창을 감추고 있으면 -1이다.
var _shown: int = -1
## 지금 걸음이 짚을 곳이 화면에 없는 채로 지난 프레임 수.
var _lost: int = 0
## 지금 걸음을 넘길 수 있는 곳에서 왼쪽 버튼을 누르기 시작했다. 그 밖의 곳에서 끌어다 놓은 것은 누름으로 치지 않는다.
var _pressed: bool = false
## 화면의 칸이 자리를 잡은 다음 프레임에 시작한다.
var _starting: bool = false
var _revision: int = GameSettings.tutorial_revision
## 안내가 끝나면 포커스를 돌려줄 칸의 이름. 화면이 칸을 새로 만들 수 있어 노드 대신 이름을 든다.
var _focus_back: String = ""


## screen이 열릴 때마다 부른다. 이미 봤거나 튜토리얼을 껐거나 안내가 없는 화면이면 아무것도 보이지 않는다.
static func open_on(screen: Control, guide_id: String) -> ScreenGuide:
	if not TutorialContent.GUIDES.has(guide_id):
		return null
	var guide: ScreenGuide = screen.get_node_or_null("ScreenGuide") as ScreenGuide
	if guide == null:
		guide = ScreenGuide.new(guide_id)
		screen.add_child(guide)
	guide.open()
	return guide


func _init(guide_id: String) -> void:
	id = guide_id
	name = "ScreenGuide"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.next_requested.connect(next)
	overlay.skip_requested.connect(finish)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	_close()
	_starting = is_due()


func is_due() -> bool:
	return GameSettings.tutorial_enabled and _finished.get(id, -1) != GameSettings.tutorial_revision and id not in GameSettings.tutorial_seen()


func is_showing() -> bool:
	return _now >= 0


func _start() -> void:
	_starting = false
	_due.assign(range(TutorialContent.GUIDES[id].size()).filter(func(index: int) -> bool: return target_rect(index).has_area()))
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and get_parent().is_ancestor_of(focused):
		_focus_back = String(focused.name)
	# 짚을 것이 아직 없으면(장비 없는 재련소) 본 것으로 치지 않고 다음에 열 때 보인다.
	if not _due.is_empty():
		next()


func next() -> void:
	_now += 1
	if _now >= _due.size():
		finish()
		return
	_lost = 0
	if target_rect(_due[_now]).has_area():
		_show_step()


func _show_step() -> void:
	_shown = _now
	overlay.show_guide(step().text, _now + 1, _due.size(), _spot(), step().beside and _only_first_target())
	overlay.next_button.grab_focus()


## 끝까지 봤거나 건너뛰었다.
func finish() -> void:
	_close()
	_finished[id] = GameSettings.tutorial_revision
	if GameSave.autosave:
		GameSettings.mark_tutorial_seen(id)


func _close() -> void:
	_now = -1
	_lost = 0
	_hide_panel()


## 안내 창을 감추고, 창이 가졌던 포커스를 화면에 돌려준다.
func _hide_panel() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var returns: bool = overlay.panel.visible and (focused == null or is_ancestor_of(focused))
	overlay.hide_all()
	_shown = -1
	if not returns:
		return
	var back: Control = get_parent().find_child(_focus_back, true, false) as Control if not _focus_back.is_empty() else null
	if back == null or not back.is_visible_in_tree() or back.focus_mode != Control.FOCUS_ALL:
		back = (get_parent() as Control).find_next_valid_focus()
	if back != null:
		back.grab_focus()


func step() -> TutorialContent.GuideStep:
	return TutorialContent.GUIDES[id][_due[_now]]


func _spot() -> TutorialOverlay.Spot:
	var spot: TutorialOverlay.Spot = TutorialOverlay.Spot.new()
	spot.rect = target_rect(_due[_now]).grow(1.0)
	spot.pressed_here = true
	return spot


## 짚는 것이 첫 이름의 칸뿐인지. 가방 칸까지 짚으면 옆의 빈 칸이 놓을 곳이라 창으로 덮지 않는다.
func _only_first_target() -> bool:
	return Array(step().targets.slice(1)).all(func(pattern: String) -> bool:
		return get_parent().find_children(pattern, "Control", true, false).all(func(node: Node) -> bool: return not (node as Control).is_visible_in_tree()))


## index번째 걸음이 짚는 칸들을 모두 감싸는 사각형. 화면에 없으면 넓이가 0이다.
func target_rect(index: int) -> Rect2:
	var area: Rect2 = Rect2()
	for pattern: String in (TutorialContent.GUIDES[id][index] as TutorialContent.GuideStep).targets:
		for node: Node in get_parent().find_children(pattern, "Control", true, false):
			var control: Control = node as Control
			if control.is_visible_in_tree() and not is_ancestor_of(control):
				area = control.get_global_rect() if not area.has_area() else area.merge(control.get_global_rect())
	return Rect2((area.position - global_position).round(), area.size.round())


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _revision != GameSettings.tutorial_revision:
		# 일시정지 메뉴의 설정이나 도움말에서 끄거나 다시 켰다.
		_revision = GameSettings.tutorial_revision
		open()
	elif _starting:
		_start()
	elif is_showing():
		_follow_target()


## 짚은 곳이 옮겨 가면 따라가고, 사라졌으면 짚을 수 있는 다음 걸음으로 간다. 그런 걸음도 없으면 창을 감추고 기다린다.
func _follow_target() -> void:
	if target_rect(_due[_now]).has_area():
		_lost = 0
		if _shown == _now:
			overlay.set_spots([_spot()])
		else:
			_show_step()
		return
	_lost += 1
	if _lost < LOST_FRAMES:
		return
	if _shown >= 0:
		_hide_panel()
	for index: int in range(_now + 1, _due.size()):
		if target_rect(_due[index]).has_area():
			_now = index
			return


## 짚은 곳을 직접 누르면 그 누름이 처리된 뒤 다음을 짚는다. 마지막 걸음에서는 다른 곳을 눌러도 끝낸다. 남은 창이 방금 고른 것의 설명을 가리지 않는다.
## 더블클릭의 둘째 누름은 세지 않는다. 방금 나온 다음 걸음을 읽기 전에 닫지 않는다.
func _input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or not is_showing() or not is_visible_in_tree():
		return
	var at: Vector2 = click.position - global_position
	var on_panel: bool = overlay.panel.visible and overlay.panel.get_rect().has_point(at)
	var last: bool = overlay.panel.visible and _now == _due.size() - 1
	var inside: bool = not on_panel and not click.double_click and (last or target_rect(_due[_now]).has_point(at))
	if not click.pressed and _pressed and inside:
		(func() -> void:
			if is_showing():
				next()).call_deferred()
	_pressed = click.pressed and inside


## 짚을 곳이 다시 나오기 전에 화면을 나갔으면 본 것으로 친다. 남은 걸음 때문에 처음부터 되풀이하지 않는다.
func _exit_tree() -> void:
	if _lost >= LOST_FRAMES and _revision == GameSettings.tutorial_revision:
		finish()
