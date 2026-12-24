class_name HelpScreen
extends ColorRect
## 조작과 규칙을 작은 전투 장면과 식으로 보이는 도움말 화면 (#287). 처음 실행할 때 저절로 열지 않는다.
## 탭 6개로 나뉘고 한 번에 한 탭만 보인다 (#557). 좌우 입력으로 탭을 옮긴다. 스킬 탭에서는 위아래 입력이 스킬을 고른다.
## 타이틀은 이 장면을 넣어 두고 `open()`을 부른다. 일시정지 메뉴(#286)도 같은 방법으로 연다.

## 닫혔을 때. 연 화면이 자기 버튼으로 포커스를 되돌린다.
signal closed

## 위아래 입력 한 번에 스크롤하는 거리(논리 px). 출처 화면과 같다.
const SCROLL_STEP: int = 24

@onready var scroll: ScrollContainer = %HelpScroll
@onready var back_button: Button = %HelpBack
## 본 튜토리얼 안내를 다음 1-1부터 다시 보이게 한다(#1095). 튜토리얼처럼 마우스나 Tab으로 고른다.
@onready var replay_button: Button = %HelpReplay
@onready var tabs: TabBar = %HelpTabs
## 탭과 같은 순서의 본문.
var sections: Array[Control] = []
var skills: HelpSkills


func _ready() -> void:
	theme = preload("res://scenes/ui_theme.tres")
	color = UiFrames.SCREEN_DIM
	back_button.pressed.connect(close)
	replay_button.pressed.connect(_replay_tutorial)
	tabs.tab_changed.connect(show_section)
	_build()


## 글을 코드로 만들므로 언어를 바꾸면 다시 만든다.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_build()


func _build() -> void:
	for section: Control in sections:
		section.free()
	var pages: HelpPages = HelpPages.new()
	skills = HelpSkills.new()
	sections = [pages.controls(), pages.turn(), pages.dice(), pages.odds(), pages.cells(), skills]
	var titles: PackedStringArray = [tr("조작"), tr("한 턴"), tr("주사위"), tr("유리·불리"), tr("칸"), tr("스킬")]
	tabs.tab_count = titles.size()
	for index: int in range(sections.size()):
		scroll.get_child(0).add_child(sections[index])
		tabs.set_tab_title(index, titles[index])
	UiText.keep_words(self)
	show_section(tabs.current_tab)


func open() -> void:
	show()
	show_section(0)
	_sync_replay()
	back_button.grab_focus()


func section_count() -> int:
	return sections.size()


## index번째 섹션만 보이고 맨 위부터 읽는다. 범위를 벗어나면 끝에서 멈춘다.
func show_section(index: int) -> void:
	index = clampi(index, 0, sections.size() - 1)
	if tabs.current_tab != index:
		tabs.current_tab = index
		return  # tab_changed가 다시 이 함수를 부른다.
	for position: int in range(sections.size()):
		sections[position].visible = position == index
	scroll.scroll_vertical = 0


func _replay_tutorial() -> void:
	if GameSettings.request_tutorial_replay() == OK:
		_sync_replay()
		back_button.grab_focus()


func _sync_replay() -> void:
	var waiting: bool = GameSettings.tutorial_replay()
	replay_button.text = tr("다음 1-1부터 다시 보입니다") if waiting else tr("튜토리얼 다시 보기")
	# 아직 본 안내가 없으면 다시 볼 것도 없다.
	replay_button.disabled = waiting or GameSettings.tutorial_seen().is_empty()


func close() -> void:
	hide()
	closed.emit()


## 처음 포커스는 `뒤로`다. 키보드·컨트롤러의 위아래 입력은 본문을 스크롤하거나 스킬을 고르고, 좌우 입력은 탭을 옮긴다.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("ui_left", true):
		show_section(tabs.current_tab - 1)
	elif event.is_action_pressed("ui_right", true):
		show_section(tabs.current_tab + 1)
	elif skills.visible and skills.is_toggle(event):
		skills.toggle()
	elif skills.visible and event.is_action_pressed("ui_down", true):
		skills.select(skills.selected + 1)
	elif skills.visible and event.is_action_pressed("ui_up", true):
		skills.select(skills.selected - 1)
	elif event.is_action_pressed("ui_down", true):
		scroll.scroll_vertical += SCROLL_STEP
	elif event.is_action_pressed("ui_up", true):
		scroll.scroll_vertical -= SCROLL_STEP
	else:
		return
	get_viewport().set_input_as_handled()
