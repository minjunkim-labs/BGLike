class_name TitleScreen
extends Control
## 타이틀 화면. 게임은 여기서 시작한다. `새 게임`은 1-1 전투, `이어하기`는 자동 저장한 자리로 간다 (#283, #284).
## 플레이 가능 직업이 파티 인원보다 많으면 `새 게임`은 캐릭터 선택 화면을 거친다 (#704).

## 전투·정비가 든 게임 장면. 검사도 이 장면을 직접 불러 전투부터 시작한다.
const GAME_SCENE: String = "res://scenes/game.tscn"
## 출처 화면에서 위아래 입력 한 번에 스크롤하는 거리(논리 px).
const SCROLL_STEP: int = 24
## 디버그 테스트 진입(#512)이 고르는 스테이지 수: 3막 × 3스테이지.
const DEBUG_STAGE_COUNT: int = 9
## 테스트 진입 목록에 적는 거점 시설의 이름. 개발자용이라 번역하지 않는다.
const DEBUG_FACILITY_NAMES: Dictionary[String, String] = {"shop": "상점", "shell_club": "조개 수집 동아리(도박)", "forge": "재련소"}  # NO_TRANSLATE

## 디버그 테스트 진입을 여는지. 출시(release) 빌드는 false라 메뉴를 만들지 않는다. 검사가 출시 빌드 차단을 확인하려고 바꾼다.
## Draft 묶음은 공식 편집기 실행 파일로 PCK를 열어 `is_debug_build()`가 true다. 그래서 묶음 preset의 기능 태그
## `verification_draft`로도 끈다 (#557, export_presets.cfg).
static var debug_entry: bool = OS.is_debug_build() and not OS.has_feature("verification_draft")

@onready var menu: VBoxContainer = %Menu
@onready var new_game_button: Button = %NewGame
@onready var continue_button: Button = %Continue
@onready var settings_button: Button = %Settings
@onready var settings: SettingsScreen = %SettingsScreen
@onready var help_button: Button = %HelpButton
@onready var help: HelpScreen = %Help
@onready var credits_button: Button = %CreditsButton
@onready var quit_button: Button = %Quit
@onready var credits: Control = %Credits
@onready var credits_scroll: ScrollContainer = %CreditsScroll
@onready var back_button: Button = %Back
@onready var notice: Label = %Notice
@onready var version_label: Label = %Version
@onready var overwrite: ConfirmationDialog = %Overwrite
## 캐릭터 선택 화면. 새 게임(플레이 가능 직업이 PARTY_SIZE보다 많을 때, #704, #952)과 테스트 진입이 연다.
var party_select: PartySelect = PartySelect.new()
## 디버그 빌드에서만 메뉴 끝에 만든다. 출시 빌드에서는 null이다.
var debug_stage: OptionButton
## 선택 화면에서 고른 파티로 할 일과, 취소하면 포커스를 돌려줄 버튼. `_open_party_select()`가 열 때마다 정한다.
## 새 게임은 저장을 지우고 테스트 진입은 저장을 건드리지 않으므로 둘을 섞지 않는다.
var _start_with_party: Callable = start_new_game
@onready var _party_opener: Control = new_game_button


## 화면에 보일 게임 버전. 출시 빌드는 build_release.py가 `application/config/version`을 채운다. 개발 실행은 비어 있어 `dev`다 (#902).
static func version_text() -> String:
	var raw: Variant = ProjectSettings.get_setting("application/config/version", "")
	var version: String = (str(raw) if raw != null else "").strip_edges()
	return version if not version.is_empty() else "dev"


func _ready() -> void:
	version_label.text = version_text()
	# 다른 화면은 모닥불만 비추고, 메뉴에 딸린 글은 메뉴와 함께 숨긴다.
	menu.visibility_changed.connect(func() -> void: version_label.visible = menu.visible)
	credits.color = UiFrames.SCREEN_DIM
	(%EngineLicense as Label).text = Engine.get_license_text()
	_show_continue(has_save())
	GameMusic.play(get_tree(), GameMusic.CALM)
	# 설정은 게임 저장과 따로 보관하며 시작할 때 적용한다 (docs/adr/0003).
	GameSettings.apply(get_window())
	_update_texts()
	new_game_button.pressed.connect(_ask_new_game)
	continue_button.pressed.connect(continue_game)
	overwrite.confirmed.connect(func() -> void:
		_hide_overwrite()
		_choose_party())
	overwrite.canceled.connect(func() -> void:
		_hide_overwrite()
		new_game_button.grab_focus())
	overwrite.theme = theme
	UiText.prepare_dialog(overwrite)
	UiText.shade_behind(overwrite)
	UiFrames.paint_button(overwrite.get_ok_button(), "button_danger", 6)
	UiText.keep_words(self)
	party_select.theme = theme
	party_select.name = "PartySelect"
	party_select.hide()
	add_child(party_select)
	party_select.confirmed.connect(func(party: Array[CombatUnit.Kind]) -> void: _start_with_party.call(party))
	party_select.canceled.connect(func() -> void:
		menu.show()
		_party_opener.grab_focus())
	settings_button.pressed.connect(show_settings.bind(true))
	settings.closed.connect(show_settings.bind(false))
	help_button.pressed.connect(show_help.bind(true))
	help.closed.connect(show_help.bind(false))
	credits_button.pressed.connect(show_credits.bind(true))
	back_button.pressed.connect(show_credits.bind(false))
	quit_button.pressed.connect(get_tree().quit)
	if debug_entry:
		_add_debug_stage()
	(continue_button if continue_button.visible else new_game_button).grab_focus()


## 코드로 넣는 문구. 장면에 적은 문구는 엔진이 언어에 맞춰 다시 번역한다.
func _update_texts() -> void:
	var version: Dictionary = Engine.get_version_info()
	(%Engine as Label).text = tr("이 게임은 Godot Engine %d.%d.%d를 사용합니다. Godot Engine은 다음 MIT 라이선스를 따릅니다.") % [
		version.major, version.minor, version.patch]
	overwrite.ok_button_text = tr("새 게임")
	overwrite.cancel_button_text = tr("취소")
	_name_continue()
	_name_notice()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_texts()


## 이어할 저장이 있는지. 파일이 있어도 읽을 수 없으면(깨짐, 다른 형식 버전) 없는 것으로 본다 (docs/adr/0003).
func has_save() -> bool:
	return GameSave.has_save() and not GameSave.read().is_empty()


## 저장이 있으면 덮어쓰기를 먼저 묻는다. 창에 그 저장의 막·스테이지를 보인다 (#209 9번).
## 이전 버전의 저장은 이 버전에서 이어할 수 없어 묻지 않는다. 물으면 새 게임을 누를 때마다 오류처럼 보인다.
func _ask_new_game() -> void:
	if not GameSave.has_save() or GameSave.is_outdated():
		_choose_party()
		return
	overwrite.dialog_text = tr("%s\n이 저장을 지우고 새 게임을 시작하시겠습니까?") % GameSave.summary_text(GameSave.read())
	overwrite.exclusive = true
	overwrite.reset_size()
	overwrite.popup_centered(Vector2i(300, 0))
	# 저장을 지우는 결정이라 연속 Enter로 확정하지 않게 `취소`를 기본 선택한다.
	overwrite.get_cancel_button().grab_focus()


func _hide_overwrite() -> void:
	# Godot 4.7.2 접근성이 제거 중인 exclusive child에 포커스를 보내지 않게 한다(일시정지 메뉴와 같다).
	overwrite.exclusive = false
	overwrite.hide()


## 고를 직업이 파티 인원보다 많을 때만 선택 화면을 연다. 아니면 기본 파티(전사+궁수)로 바로 시작한다.
## 선택 화면의 `취소`는 저장을 지우지 않는다. `시작`을 확정할 때만 start_new_game()이 지운다.
func _choose_party() -> void:
	if CombatUnitDefinitions.playable_allies().size() <= CombatUnitDefinitions.PARTY_SIZE:
		start_new_game()
		return
	_open_party_select(start_new_game, new_game_button)


func _open_party_select(start: Callable, opener: Control) -> void:
	_start_with_party = start
	_party_opener = opener
	menu.hide()
	party_select.open()


## 저장을 지우고 처음 상태(빈 가방, 물약 0개)의 1-1 전투를 party로 연다. 그때부터 행동마다 자동 저장한다.
func start_new_game(party: Array[CombatUnit.Kind] = CombatUnitDefinitions.default_party()) -> void:
	GameSave.delete()
	_enter_game(_new_run.bind(0, party), true)


## 저장한 자리의 전투·보상·정비 화면을 연다. 저장이 맞지 않으면 타이틀에 남고 이어하기를 숨긴다.
## 장면을 트리에 넣기 전에 저장을 검증하고, 전투는 1-1을 만들지 않고 저장한 자리로 바로 들어간다 (docs/adr/0003).
func continue_game() -> void:
	# 복원 전에는 쓰지 않고, 실패하면 스위치를 끈 채 둔다.
	GameSave.autosave = false
	var sections: Variant = GameSave.read().get("sections")
	if not _enter_game(func(battle: Node) -> bool: return battle.call("configure_restore", sections), true):
		_show_continue(false)
		new_game_button.grab_focus()


## 게임 장면을 만들고 트리에 넣기 전에 configure로 전투 진입을 정한 뒤 현재 장면으로 바꾼다.
## configure는 전투 노드를 받아 진입을 정했으면 true다. false면 장면을 버리고 타이틀에 남는다.
## 진입을 정한 뒤에만 자동 저장 스위치를 autosave로 둔다.
func _enter_game(configure: Callable, autosave: bool) -> bool:
	var game: Node = (load(GAME_SCENE) as PackedScene).instantiate()
	if not configure.call(game.get_node("Battle")):
		game.free()
		return false
	GameSave.autosave = autosave
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	# 지워지는 프레임에 한 번 더 눌러 게임 장면을 둘 열지 않게 바로 숨긴다.
	hide()
	queue_free()
	return true


## 새 런 진입. 전투를 party로 stage_index 스테이지의 전투 준비부터 시작한다.
## test_loadout이면 유니크 장비가 든 가방으로 정비부터 열고, test_facility가 있으면 그 거점 시설부터 연다.
func _new_run(battle: Node, stage_index: int, party: Array[CombatUnit.Kind], test_loadout: bool = false,
		test_facility: String = "") -> bool:
	battle.set("party_kinds", party)
	battle.call("configure_new_run", stage_index, test_loadout, test_facility)
	return true


## 개발자용 메뉴라 번역하지 않는다. 첫 항목은 안내문이고 고를 수 없다.
func _add_debug_stage() -> void:
	debug_stage = OptionButton.new()
	debug_stage.name = "DebugStage"
	debug_stage.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	debug_stage.custom_minimum_size = Vector2(176, 20)
	debug_stage.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	debug_stage.add_item("테스트 진입 (디버그)")  # NO_TRANSLATE
	debug_stage.set_item_disabled(0, true)
	for index: int in range(DEBUG_STAGE_COUNT):
		var act: int = index / CombatActProgress.STAGES_PER_ACT + 1
		debug_stage.add_item("%d-%d" % [act, index % CombatActProgress.STAGES_PER_ACT + 1])
		debug_stage.set_item_metadata(-1, [index, ""])
	# 거점은 1막 뒤와 2막 뒤에 열린다. 마치면 다음 막의 첫 스테이지로 간다.
	for act: int in [1, 2]:
		for id: String in HubFacilities.FACILITIES:
			debug_stage.add_item("%d막 뒤 %s" % [act, DEBUG_FACILITY_NAMES.get(id, id)])  # NO_TRANSLATE
			debug_stage.set_item_metadata(-1, [act * CombatActProgress.STAGES_PER_ACT, id])
	debug_stage.select(0)
	debug_stage.item_selected.connect(func(item: int) -> void: _choose_debug_party(item))
	menu.add_child(debug_stage)


## 스테이지나 거점을 고르면 캐릭터 선택 화면을 연다. 취소하면 같은 항목을 다시 고를 수 있게 안내문으로 되돌린다.
func _choose_debug_party(item: int) -> void:
	var entry: Array = debug_stage.get_item_metadata(item)
	debug_stage.select(0)
	_open_party_select(func(party: Array[CombatUnit.Kind]) -> void: start_debug_stage(entry[0], party, entry[1]), debug_stage)


## 고른 스테이지를 유니크 장비가 든 가방의 정비 화면부터 연다. 정비를 마치면 그 스테이지의 전투 준비로 간다.
## facility가 있으면 정비 앞에 그 거점 시설을 열고, 유니크 대신 일반 장비와 재화를 준다. 그때 index는 다음 막의 첫 스테이지다.
## 자동 저장을 꺼서 사용자의 저장 파일을 읽지도 쓰지도 않는다. 출시 빌드에서는 아무것도 하지 않는다.
func start_debug_stage(index: int, party: Array[CombatUnit.Kind], facility: String = "") -> void:
	if not debug_entry or index < 0 or index >= DEBUG_STAGE_COUNT:
		return
	_enter_game(_new_run.bind(index, party, true, facility), false)


## 파일은 있는데 이어할 수 없으면 그 이유를 짧게 보인다.
func _show_continue(can_continue: bool) -> void:
	continue_button.visible = can_continue
	_name_continue()
	_name_notice()
	notice.visible = GameSave.has_save() and not can_continue


## 이어하기 버튼에 어디까지 갔는지를 함께 적는다.
func _name_continue() -> void:
	var save: Dictionary = GameSave.read() if continue_button.visible else {}
	if not save.is_empty():
		continue_button.text = tr("이어하기 (%d막 %d스테이지)") % [save.act, save.stage]


## 이어하기가 없는 까닭. 게임을 바꿔서 그런 것과 파일이 깨진 것을 나눠 적는다.
func _name_notice() -> void:
	if GameSave.is_outdated():
		notice.text = tr("이전 버전의 저장이라\n이어할 수 없습니다.")
	elif GameSave.is_from_newer_game():
		notice.text = tr("더 최신 버전의 저장이라\n이어할 수 없습니다.")
	else:
		notice.text = tr("저장 파일을 읽을 수 없어\n게임을 이어서 할 수 없습니다.")


func show_settings(open: bool) -> void:
	menu.visible = not open
	if open:
		settings.open()
	else:
		settings_button.grab_focus()


func show_help(open: bool) -> void:
	menu.visible = not open
	if open:
		help.open()
	else:
		help_button.grab_focus()


func show_credits(open: bool) -> void:
	credits.visible = open
	menu.visible = not open
	if open:
		credits_scroll.scroll_vertical = 0
		back_button.grab_focus()
	else:
		credits_button.grab_focus()


## 출처 화면의 포커스는 `뒤로` 하나라 키보드·컨트롤러의 위아래 입력은 글을 스크롤한다.
func _input(event: InputEvent) -> void:
	if not credits.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		show_credits(false)
	elif event.is_action_pressed("ui_down", true):
		credits_scroll.scroll_vertical += SCROLL_STEP
	elif event.is_action_pressed("ui_up", true):
		credits_scroll.scroll_vertical -= SCROLL_STEP
	else:
		return
	get_viewport().set_input_as_handled()
