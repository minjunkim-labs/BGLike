extends SceneTree
## 실제 메인 장면에서 타이틀 버튼, 키보드·컨트롤러 조작, 설정·도움말·출처 화면과 새 게임 진입을 검사한다 (#283, #285, #287).

const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]
## 창별 논리 화면. headless 기본 창이 아니라 이 크기의 실제 창에서 배치를 본다 (#272).
const LOGICAL: Dictionary[Vector2i, Vector2] = {Vector2i(1280, 720): Vector2(640, 360),
	Vector2i(1920, 1080): Vector2(640, 360), Vector2i(1440, 900): Vector2(640, 400)}
## ADR 0002의 레이아웃 자동 검사 창(16:10 4배, 넓은 비율, 비정수 배율)과 세로로 긴 창.
const EXTRA_WINDOWS: Array[Vector2i] = [Vector2i(2560, 1600), Vector2i(2560, 1080), Vector2i(1366, 768), Vector2i(1280, 1440), Vector2i(1512, 1964)]
## 도움말에 적을 조작과 규칙. README·전투 기획서의 이름을 쓴다.
const HELP_TOPICS: Array[String] = ["우클릭", "좌클릭", "숫자 키 1~9", "방향키", "D-pad", "Enter", "Tab",
	"Space 누르고 있기", "Esc", "휠", "가운데 버튼 드래그", "WASD", "C:", "점프", "유리", "불리", "능력치 주사위와 AC", "건강", "반응", "기회 공격", "전사 스킬", "십자 베기", "강철 돌진", "성스러운 장막", "전투의 함성", "팔랑크스", "장난스러운 화살", "폭죽 화살", "은신", "효시", "산만함",
	"전투 시작 버튼", "정비:", "정비 버튼:", "물약 1개", "설명 보기",
	"마법사 스킬", "쐐기돌", "바위벽 해제", "개미지옥", "갈라진 대지", "바위 썰매", "돌갑옷", "두더지 발", "마법 슬롯", "집중"]
## 도움말 탭(#557): 탭 제목과 각 섹션이 담는 본문 노드. 본문 문구는 바꾸지 않고 묶기만 한다.
const HELP_SECTIONS: Array = [
	["마우스", ["Mouse1", "MouseJump", "Mouse2", "Mouse3", "Mouse4", "Mouse5", "MouseStart", "MouseTooltip", "MouseCamera"]],
	["키보드·컨트롤러", ["Keys1", "Keys2", "Keys3", "Keys4", "Keys5", "Keys6", "KeysCamera", "KeysThreat", "KeysDescription"]],
	["정비", ["MousePreparation", "MousePreparation2"]],
	["유리 / 불리", ["Advantage1", "Advantage2", "Advantage3"]],
	["능력치 주사위와 AC", ["Saves1", "Saves2"]],
	["반응", ["Reactions1", "Reactions2", "Reactions3", "Reactions4"]],
	["전사 스킬", ["Warrior1", "Warrior2"]],
	["궁수 스킬", ["Archer1", "Archer2", "Archer3"]],
	["마법사 스킬", ["Mage1", "Mage2", "MageSled", "Mage3"]],
]
## #209 6번: 이번 도움말에 넣지 않는 메커닉. 점프는 조작만 적고 높이 규칙은 적지 않는다.
## 물 칸의 명중굴림 불리는 #532 완료 조건대로 유리/불리 항목에 적는다. 물 칸 화상 규칙은 여전히 넣지 않는다.
## 아직 없는 마법사 스킬(돌멩이 요정 #955)도 넣지 않는다(#1023).
const HELP_EXCLUDED: Array[String] = ["높이", "낙하", "낭떠러지", "화상", "돌멩이 요정"]
## 출처 화면의 UI 글꼴 고지. THIRD_PARTY_NOTICES.md의 Galmuri 행과 같은 문구다 (ui-theme).
const FONT_NOTICE: String = "UI 글꼴: Galmuri11, Galmuri11 Bold v2.40.4 (Copyright © 2019–2025 Lee Minseo, SIL Open Font License 1.1)"
## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다 (docs/adr/0003).
var directory: String = "user://tests/title/%d" % OS.get_process_id()

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	GameSettings.path = directory + "/settings.cfg"
	await _check_continue_with_save()
	await _check_debug_entry()
	await _check_version()
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var title: TitleScreen = (load(main_scene) as PackedScene).instantiate() as TitleScreen
	_check(title != null, "메인 장면의 시작점은 타이틀 화면")
	if title == null:
		_finish()
		return
	root.size = WINDOWS[0]
	root.add_child(title)
	current_scene = title
	await process_frame
	var shown: Array = title.menu.get_children().filter(func(node: Node) -> bool:
		return node is Button and (node as Button).visible).map(func(button: Button) -> String:
			return button.text)
	var expected: Array = ["새 게임", "설정", "도움말", "출처", "종료"]
	if OS.is_debug_build():
		expected.append("테스트 진입 (디버그)")
	_check(shown == expected, "저장이 없을 때 타이틀 버튼: %s" % [shown])
	_check_logo(title)
	_check_backdrop(title)
	_check(not title.continue_button.visible and not title.has_save(), "저장이 없으면 이어하기를 숨김")
	_check(not title.settings_button.disabled, "설정 버튼을 누를 수 있음")
	_check(title.quit_button.pressed.is_connected(quit), "종료 버튼은 SceneTree.quit에 연결")
	_check(title.new_game_button.has_focus(), "시작 포커스는 새 게임")
	_check(not title.help.visible, "처음 실행할 때 도움말을 저절로 열지 않음")
	await _check_layout(title)
	await _check_settings(title)
	# 방향키로 도움말까지 내려가 Enter로 연다.
	var path: PackedStringArray = []
	while path.size() < 4 and not title.help_button.has_focus():
		await _tap(_action("ui_down"))
		var owner: Control = root.gui_get_focus_owner()
		path.append(owner.name if owner else "-")
	_check(title.help_button.has_focus(), "방향키 아래로 도움말 버튼: %s" % [path])
	await _check_help(title)
	await _tap(_action("ui_down"))
	_check(title.credits_button.has_focus(), "도움말 다음은 출처 버튼")
	await _tap(_action("ui_accept"))
	_check(title.credits.visible and not title.menu.visible and title.back_button.has_focus(),
		"Enter로 출처 화면을 열고 뒤로 버튼에 포커스")
	_check_notices(title)
	await _check_layout(title)
	# 컨트롤러 D-pad로 긴 고지문을 스크롤한다.
	await _tap(_joypad(JOY_BUTTON_DPAD_DOWN))
	var scrolled: int = title.credits_scroll.scroll_vertical
	_check(scrolled > 0 and title.back_button.has_focus(), "D-pad 아래로 출처 글 스크롤: %d" % scrolled)
	await _tap(_joypad(JOY_BUTTON_DPAD_UP))
	_check(title.credits_scroll.scroll_vertical < scrolled, "D-pad 위로 출처 글 되돌림")
	await _tap(_action("ui_cancel"))
	_check(not title.credits.visible and title.menu.visible and title.credits_button.has_focus(),
		"Esc로 출처 화면을 닫고 출처 버튼으로 포커스 복귀")
	await _tap(_action("ui_accept"))
	_check(title.credits.visible and title.back_button.has_focus(), "Enter로 출처 화면을 다시 엶")
	await _tap(_joypad(JOY_BUTTON_A))
	_check(not title.credits.visible and title.credits_button.has_focus(), "컨트롤러 A로 뒤로 버튼을 눌러 닫음")
	await _check_help_entry()
	# 새 게임은 캐릭터 2명을 고른 뒤 1막 1스테이지 전투로 간다.
	title.new_game_button.grab_focus()
	await _tap(_action("ui_accept"))
	_check(title.party_select.visible, "새 게임은 캐릭터 선택 화면을 엶")
	var firework: Control = title.party_select.find_child("Skill_firework_arrow", true, false) as Control
	_check(firework != null and "주사위 레벨과 솜씨 가감" in firework.tooltip_text and "%" not in firework.tooltip_text,
		"캐릭터 선택의 폭죽 화살은 수치 자리표시자 없이 피해 보정 원칙을 표시")
	title.party_select.cards[0].button_pressed = true
	title.party_select.cards[1].button_pressed = true
	title.party_select.start_button.pressed.emit()
	await process_frame
	var game: Node = current_scene
	_check(game != null and game.scene_file_path == TitleScreen.GAME_SCENE and not is_instance_valid(title),
		"새 게임은 타이틀을 닫고 게임 장면으로 바꿈")
	if game != null and game.has_node("Battle"):
		var battle: Node2D = game.get_node("Battle") as Node2D
		battle.set_process(false)
		var progress: CombatActProgress = battle.get("progress") as CombatActProgress
		_check(progress.stage_index == 0 and progress.act_number() == 1, "새 게임은 1막 1스테이지")
		var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
		_check((hud.get_node("Progress") as Label).text == "1막 · 1스테이지", "1-1 전투 화면")
	await _check_settings_kept()
	await _check_language()
	await _check_screen_fit()
	_finish()


## 도움말: Enter로 열고, 내용을 확인하고, D-pad로 끝까지 스크롤하고, Esc와 컨트롤러 A로 닫는다.
func _check_help(title: TitleScreen) -> void:
	var help: HelpScreen = title.help
	await _tap(_action("ui_accept"))
	_check(help.visible and not title.menu.visible and help.back_button.has_focus(),
		"Enter로 도움말을 열고 뒤로 버튼에 포커스")
	var text: String = "\n".join(help.scroll.find_children("*", "Label", true, false).map(
		func(label: Label) -> String: return label.text))
	for topic: String in HELP_TOPICS:
		_check(topic in text, "도움말에 %s" % topic)
	for formula: String in ["공격 능력치 굴림값 + 명중 가산", "주사위 눈 + 주사위 레벨 + 장비의 해당 능력치 가감",
			"민첩 표준값 + 주사위 레벨 + 장비의 민첩 가감", "내성 능력치 굴림값 + 방어 가산",
			"피해 능력치 굴림값 + 피해 보정", "민첩 d8 눈 + 주사위 레벨 + 장비의 민첩 가감"]:
		_check(formula in text, "도움말에 보정을 포함한 식: %s" % formula)
	_check("전투의 함성을 쓸 때 살아 있던 같은 편은 효과가 유지되는 동안 전사의 의지 굴림값도 더합니다" in text, "전투의 함성은 명중에만 추가")
	_check("내성도 절대성공면이면 반드시 성공하고 절대실패면이면 반드시 실패합니다" in text, "내성의 절대면 예외")
	for excluded: String in HELP_EXCLUDED:
		_check(excluded not in text, "도움말에 새 메커닉 %s를 넣지 않음" % excluded)
	_check_help_tabs(help)
	await _check_layout(title)
	# 오른쪽 방향키로 끝(마법사 스킬) 탭까지 간다. 끝에서 멈추고, 탭을 바꾸면 맨 위부터 읽는다.
	for step: int in range(HELP_SECTIONS.size() - 1):
		await _tap(_action("ui_right"))
	_check(help.tabs.current_tab == HELP_SECTIONS.size() - 1 and help.back_button.has_focus(), "오른쪽 방향키로 마지막 탭, 포커스는 뒤로 그대로")
	await _tap(_joypad(JOY_BUTTON_DPAD_RIGHT))
	_check(help.tabs.current_tab == HELP_SECTIONS.size() - 1, "마지막 탭에서 오른쪽은 멈춤")
	await _check_layout(title)
	# 1280×720에서 글이 화면보다 길어도 컨트롤러만으로 끝까지 읽는다.
	var bar: VScrollBar = help.scroll.get_v_scroll_bar()
	var bottom: int = int(bar.max_value - bar.page)
	_check(bottom > 0, "1280×720에서 마법사 스킬 탭은 스크롤이 필요한 길이: %d" % bottom)
	var taps: int = 0
	while help.scroll.scroll_vertical < bottom and taps < 100:
		await _tap(_joypad(JOY_BUTTON_DPAD_DOWN))
		taps += 1
	_check(help.scroll.scroll_vertical == bottom and help.back_button.has_focus(),
		"D-pad 아래로 도움말 끝까지 스크롤: %d/%d" % [help.scroll.scroll_vertical, bottom])
	await _tap(_action("ui_up"))
	_check(help.scroll.scroll_vertical < bottom, "위 방향키로 도움말 글 되돌림")
	await _tap(_action("ui_left"))
	_check(help.tabs.current_tab == HELP_SECTIONS.size() - 2 and help.scroll.scroll_vertical == 0, "왼쪽 방향키로 이전 탭, 맨 위부터")
	help.tabs.current_tab = 1
	_check(not help.sections[0].visible and help.sections[1].visible, "탭을 눌러도 그 섹션만 보임")
	await _tap(_action("ui_left"))
	await _tap(_joypad(JOY_BUTTON_DPAD_LEFT))
	_check(help.tabs.current_tab == 0, "첫 탭에서 왼쪽은 멈춤")
	await _tap(_action("ui_cancel"))
	_check(not help.visible and title.menu.visible and title.help_button.has_focus(),
		"Esc로 도움말을 닫고 도움말 버튼으로 포커스 복귀")
	await _tap(_action("ui_accept"))
	_check(help.visible and help.scroll.scroll_vertical == 0 and help.tabs.current_tab == 0
		and help.back_button.has_focus(), "다시 열면 첫 탭의 맨 위부터, 포커스는 뒤로")
	await _tap(_joypad(JOY_BUTTON_A))
	_check(not help.visible and title.help_button.has_focus(), "컨트롤러 A로 뒤로 버튼을 눌러 도움말을 닫음")


## 로고(#557): 임시 이름 BGLike의 도트 그림이 이름 글자를 대신한다.
func _check_logo(title: TitleScreen) -> void:
	var logo: TextureRect = title.menu.get_node_or_null("Logo") as TextureRect
	_check(logo != null and title.menu.get_node_or_null("Name") == null, "메뉴 맨 위는 Logo이고 Name 글자는 없음")
	if logo == null:
		return
	_check(logo.get_index() == 0 and logo.texture != null
		and logo.texture.resource_path == "res://scenes/ui/art/title/logo.png", "Logo는 메뉴의 첫 항목이고 logo.png")
	_check(logo.accessibility_name == "BGLike", "Logo의 접근성 이름은 임시 이름 BGLike")


## 배경: 밤의 모닥불가에 전사·궁수·마법사가 모인 장면. 전투와 같은 유닛 그림을 쓰고 시간에 따라 움직인다.
func _check_backdrop(title: TitleScreen) -> void:
	var backdrop: TitleBackdrop = title.get_child(0) as TitleBackdrop
	_check(backdrop != null and title.menu.get_index() > 0, "배경은 타이틀의 첫 자식이라 메뉴 뒤에 그려짐")
	if backdrop == null:
		return
	var units: Array = backdrop.heroes.map(func(hero: AnimatedSprite2D) -> String:
		return hero.sprite_frames.get_frame_texture("default", 0).resource_path.get_slice("/units/", 1))
	units.sort()
	_check(units == ["archer/idle/left/000.png", "mage/idle/left/000.png", "warrior/idle/right/000.png"],
		"전사는 오른쪽, 궁수·마법사는 왼쪽의 불을 봄: %s" % [units])
	var before: Dictionary[String, int] = _backdrop_frames(backdrop)
	var moved: Dictionary[String, bool] = {}
	backdrop.set_process(false)
	for step: int in range(10):
		backdrop._process(0.1)
		var now: Dictionary[String, int] = _backdrop_frames(backdrop)
		for id: String in now:
			if now[id] != before[id]:
				moved[id] = true
	backdrop.set_process(true)
	var frames: Array[int] = [-1, -1, -1]
	var together: int = 0
	for step: int in range(60):
		backdrop._process(1.0 / 60.0)
		var changed: int = 0
		for index: int in range(backdrop.heroes.size()):
			changed += int(frames[index] >= 0 and backdrop.heroes[index].frame != frames[index])
			frames[index] = backdrop.heroes[index].frame
		together = maxi(together, changed)
	_check(together == 1, "세 영웅의 대기 그림은 엇박으로 바뀜: 한 번에 %d명" % together)
	_check(moved.size() == 4, "1초 안에 불꽃과 세 영웅의 그림이 바뀜: %s" % [moved.keys()])


func _backdrop_frames(backdrop: TitleBackdrop) -> Dictionary[String, int]:
	var frames: Dictionary[String, int] = {"Flame": (backdrop.get_node("Flame") as Sprite2D).frame}
	for hero: AnimatedSprite2D in backdrop.heroes:
		frames[String(hero.name)] = hero.frame
	return frames


## 장면이 빈 곳 없이 화면을 덮고, 세 영웅이 화면 안에서 메뉴와 겹치지 않는다.
func _check_backdrop_fits(title: TitleScreen, size: Vector2i, screen: Rect2) -> void:
	var backdrop: TitleBackdrop = title.get_child(0) as TitleBackdrop
	if backdrop == null:
		return
	var scene: Rect2 = backdrop.get_global_transform() * TitleBackdrop.AREA
	_check(scene.encloses(screen), "%s: 배경이 화면을 모두 덮음: %s / %s" % [size, scene, screen])
	for hero: AnimatedSprite2D in backdrop.heroes:
		var image: Rect2 = Rect2(hero.sprite_frames.get_frame_texture("default", 0).get_image().get_used_rect())
		image.position += hero.offset
		var area: Rect2 = hero.get_global_transform() * image
		_check(screen.encloses(area), "%s: %s가 화면 안: %s" % [size, hero.name, area])
		_check(not area.intersects(title.menu.get_global_rect()), "%s: %s가 메뉴와 겹치지 않음: %s" % [size, hero.name, area])


## 도움말 탭(#557): 제목 순서, 섹션이 담는 본문 노드, 한 번에 한 섹션만 보임.
func _check_help_tabs(help: HelpScreen) -> void:
	_check(help.tabs.tab_count == HELP_SECTIONS.size() and help.sections.size() == HELP_SECTIONS.size(),
		"도움말 탭 %d개" % HELP_SECTIONS.size())
	for index: int in range(mini(help.sections.size(), HELP_SECTIONS.size())):
		var section: Control = help.sections[index]
		_check(help.tabs.get_tab_title(index) == HELP_SECTIONS[index][0], "탭 %d 제목: %s" % [index, HELP_SECTIONS[index][0]])
		var names: Array = []
		for child: Node in section.get_children():
			if child is Label and (child as Label).visible:
				names.append(String(child.name))
		_check(names == HELP_SECTIONS[index][1], "탭 %s의 본문 노드: %s" % [HELP_SECTIONS[index][0], names])
		_check(section.visible == (index == 0), "처음에는 첫 섹션만 보임: %d" % index)


## 일시정지 메뉴(#286)가 쓸 진입점: 도움말 장면만 넣고 `open()`을 부르면 게임을 멈춘 동안에도 읽고 닫는다.
func _check_help_entry() -> void:
	var help: HelpScreen = (load("res://scenes/help.tscn") as PackedScene).instantiate() as HelpScreen
	root.add_child(help)
	await process_frame
	var closed: Array[bool] = []
	help.closed.connect(func() -> void: closed.append(true))
	paused = true
	help.open()
	await process_frame
	_check(help.visible and help.back_button.has_focus() and help.theme != null, "도움말 장면만으로 열림, 공용 테마")
	await _tap(_joypad(JOY_BUTTON_DPAD_RIGHT))
	_check(help.tabs.current_tab == 1, "게임을 멈춘 동안에도 D-pad 오른쪽으로 탭 이동")
	for step: int in range(6):
		await _tap(_joypad(JOY_BUTTON_DPAD_RIGHT))
	await _tap(_joypad(JOY_BUTTON_DPAD_DOWN))
	_check(help.scroll.scroll_vertical > 0, "게임을 멈춘 동안에도 D-pad로 도움말 스크롤")
	await _tap(_action("ui_cancel"))
	_check(not help.visible and closed == [true], "게임을 멈춘 동안에도 Esc로 닫고 closed 신호")
	paused = false
	help.queue_free()
	await process_frame


## 설정 화면을 키보드와 컨트롤러로 열고 바꾸고 닫는다. 바꾼 값은 바로 설정 파일에 쓰고 적용한다.
func _check_settings(title: TitleScreen) -> void:
	var settings: SettingsScreen = title.settings
	await _tap(_action("ui_down"))
	_check(title.settings_button.has_focus(), "새 게임 아래가 설정 버튼")
	await _tap(_action("ui_accept"))
	_check(settings.visible and not title.menu.visible and settings.volume_slider.has_focus(),
		"Enter로 설정 화면을 열고 음량 슬라이더에 포커스")
	_check(settings.volume_slider.value == 80 and settings.volume_label.text == "80%", "처음 음량은 80%")
	_check(settings.bgm_slider.value == 100 and settings.bgm_label.text == "100%"
		and settings.sfx_slider.value == 100 and settings.sfx_label.text == "100%", "처음 배경음·효과음 음량은 100%")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(GameSettings.BUS_BGM)), 1.0)
		and is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(GameSettings.BUS_SFX)), 1.0),
		"시작할 때 배경음·효과음 버스에도 처음 음량을 적용")
	_check(not settings.fullscreen_box.button_pressed, "처음 창 모드는 창")
	_check(not ProjectSettings.get_setting("display/window/size/enable_toggle_fullscreen_shortcut"),
		"엔진의 전체 화면 단축키는 저장한 창 모드와 어긋나므로 끔")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.8), "시작할 때 처음 음량을 Master 버스에 적용")
	await _check_layout(title)
	_check_settings_panel(settings)
	# 왼쪽 방향키 한 번에 10%씩 줄어 0에서 멈춘다. 0이 음소거다.
	for step: int in range(9):
		await _tap(_action("ui_left"))
	_check(settings.volume_slider.value == 0 and settings.volume_slider.has_focus(), "왼쪽 방향키로 0까지, 0에서 멈춤")
	_check(settings.volume_label.text == "음소거" and AudioServer.get_bus_volume_linear(0) == 0.0
		and GameSettings.volume() == 0, "0은 음소거로 보이고 Master 버스를 끄고 파일에 씀")
	await _tap(_joypad(JOY_BUTTON_DPAD_RIGHT))
	_check(settings.volume_slider.value == 10 and GameSettings.volume() == 10
		and is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.1), "D-pad 오른쪽으로 10%")
	# 설정 파일을 쓸 수 없어도 화면에 보인 값과 Master 버스는 같다.
	var saved_path: String = GameSettings.path
	GameSettings.path = directory + "/missing/settings.cfg"
	await _tap(_action("ui_right"))
	_check(settings.volume_label.text == "20%" and is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.2),
		"쓰기 실패에도 보인 20%를 적용")
	GameSettings.path = saved_path
	await _tap(_action("ui_left"))
	await _tap(_action("ui_up"))
	_check(settings.volume_slider.has_focus(), "음량 위로는 포커스가 나가지 않음")
	await _tap(_joypad(JOY_BUTTON_DPAD_DOWN))
	_check(settings.bgm_slider.has_focus(), "D-pad 아래로 배경음 슬라이더")
	for step: int in range(3):
		await _tap(_action("ui_left"))
	var bgm_bus: int = AudioServer.get_bus_index(GameSettings.BUS_BGM)
	var sfx_bus: int = AudioServer.get_bus_index(GameSettings.BUS_SFX)
	_check(settings.bgm_slider.value == 70 and settings.bgm_label.text == "70%"
		and GameSettings.volume(GameSettings.BUS_BGM) == 70 and is_equal_approx(AudioServer.get_bus_volume_linear(bgm_bus), 0.7),
		"배경음 70%를 파일에 쓰고 BGM 버스에 적용")
	_check(GameSettings.volume() == 10 and is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.1)
		and GameSettings.volume(GameSettings.BUS_SFX) == 100 and is_equal_approx(AudioServer.get_bus_volume_linear(sfx_bus), 1.0),
		"배경음을 바꿔도 마스터·효과음은 그대로")
	await _tap(_action("ui_down"))
	_check(settings.sfx_slider.has_focus(), "아래로 효과음 슬라이더")
	for step: int in range(10):
		await _tap(_action("ui_left"))
	_check(settings.sfx_slider.value == 0 and settings.sfx_label.text == "음소거"
		and AudioServer.get_bus_volume_linear(sfx_bus) == 0.0 and GameSettings.volume(GameSettings.BUS_SFX) == 0,
		"효과음 0은 음소거로 보이고 SFX 버스를 끄고 파일에 씀")
	await _tap(_action("ui_right"))
	_check(settings.sfx_slider.value == 10 and is_equal_approx(AudioServer.get_bus_volume_linear(sfx_bus), 0.1)
		and is_equal_approx(AudioServer.get_bus_volume_linear(bgm_bus), 0.7), "효과음 10%, 배경음 버스는 그대로")
	await _tap(_action("ui_down"))
	_check(settings.fullscreen_box.has_focus(), "아래로 전체 화면 칸")
	await _tap(_joypad(JOY_BUTTON_A))
	_check(settings.fullscreen_box.button_pressed and GameSettings.fullscreen(), "컨트롤러 A로 전체 화면을 켜고 파일에 씀")
	await _tap(_action("ui_down"))
	_check(settings.fill_box.has_focus() and settings.fill_box.button_pressed, "아래로 화면 맞춤 칸, 처음은 켬")
	await _tap(_action("ui_accept"))
	_check(not settings.fill_box.button_pressed and not GameSettings.fill_screen()
		and root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER,
		"Enter로 꽉 채우기를 끄고 파일에 쓰고 적용")
	await _tap(_action("ui_down"))
	_check(settings.shake_box.has_focus() and settings.shake_box.button_pressed, "아래로 화면 흔들림 칸, 처음은 켬")
	await _tap(_action("ui_accept"))
	_check(not settings.shake_box.button_pressed and not GameSettings.screen_shake()
		and not GameSettings.shake_enabled, "Enter로 화면 흔들림을 끄고 파일에 쓰고 적용")
	await _tap(_action("ui_down"))
	await _tap(_action("ui_down"))
	_check(settings.back_button.has_focus(), "아래로 뒤로 버튼, 끝에서 멈춤")
	await _tap(_joypad(JOY_BUTTON_A))
	_check(not settings.visible and title.menu.visible and title.settings_button.has_focus(),
		"뒤로 버튼으로 닫고 설정 버튼으로 포커스 복귀")
	# 다시 열면 저장한 값을 보이고, Esc로 닫는다.
	await _tap(_action("ui_accept"))
	_check(settings.visible and settings.volume_slider.value == 10 and settings.fullscreen_box.button_pressed
		and not settings.fill_box.button_pressed and not settings.shake_box.button_pressed, "다시 열면 저장한 값")
	_check(settings.bgm_slider.value == 70 and settings.sfx_slider.value == 10
		and settings.bgm_label.text == "70%" and settings.sfx_label.text == "10%", "다시 열면 저장한 배경음·효과음 음량")
	await _tap(_action("ui_cancel"))
	_check(not settings.visible and title.settings_button.has_focus(), "Esc로 설정 화면을 닫음")
	title.new_game_button.grab_focus()


## 설정 패널 프레임(#557): 내용이 MenuPanel 안에 있고, 틀을 씌워도 포커스 이웃이 그대로다.
func _check_settings_panel(settings: SettingsScreen) -> void:
	var panel: PanelContainer = settings.find_child("Panel", true, false) as PanelContainer
	_check(panel != null and panel.theme_type_variation == &"MenuPanel", "설정 내용은 MenuPanel 안에 있음")
	if panel != null:
		for name: String in ["Heading", "Grid", "Back"]:
			_check(panel.is_ancestor_of(settings.find_child(name)) and panel.get_global_rect().encloses(
				(settings.find_child(name) as Control).get_global_rect()), "패널이 %s를 감쌈" % name)
		_check(settings.get_global_rect().encloses(panel.get_global_rect()), "패널이 화면 안")
	var order: Array[Control] = [settings.volume_slider, settings.bgm_slider, settings.sfx_slider,
		settings.fullscreen_box, settings.fill_box, settings.shake_box, settings.language_button, settings.back_button]
	for index: int in range(1, order.size()):
		_check(order[index - 1].get_node(order[index - 1].focus_neighbor_bottom) == order[index]
			and order[index].get_node(order[index].focus_neighbor_top) == order[index - 1],
			"포커스 이웃: %s ↔ %s" % [order[index - 1].name, order[index].name])


## 언어(#900): 번역이 둘이면 칸이 나오고, 누르면 장면·코드·표의 문구가 함께 바뀌고 설정 파일에 남는다.
func _check_language() -> void:
	var locale_before: String = TranslationServer.get_locale()
	_check(GameSettings.languages() == (["ko", "en"] as Array[String]), "한국어와 영어를 고를 수 있음: %s" % [GameSettings.languages()])
	var english: Translation = TranslationServer.get_translation_object("en")
	TranslationServer.remove_translation(english)
	GameSettings.write("language", "")
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	var settings: SettingsScreen = title.settings
	settings.open()
	_check(not settings.language_button.visible and not settings.language_name.visible
		and TranslationServer.get_locale() == "ko", "번역이 한국어뿐이면 언어 칸을 숨기고 한국어로 시작")
	settings.close()
	TranslationServer.add_translation(english)
	for wanted: Array in [["ko_KR", "ko"], ["en_US", "en"], ["ja_JP", "en"]]:
		TranslationServer.set_locale(wanted[0])
		_check(GameSettings.language() == wanted[1], "고른 적이 없으면 %s에서 %s로 시작" % wanted)
	GameSettings.write("language", "fr")
	TranslationServer.set_locale("ko")
	_check(GameSettings.language() == "ko", "모르는 언어가 저장돼 있으면 무시")
	settings.open()
	_check(settings.language_button.visible and settings.language_button.text == "한국어", "번역이 둘이면 언어 칸이 나오고 지금 언어를 보임")
	settings.shake_box.grab_focus()
	await _tap(_action("ui_down"))
	_check(settings.language_button.has_focus(), "화면 흔들림 아래가 언어 칸")
	settings.volume_slider.value = 0
	await _tap(_action("ui_accept"))
	var barbarian: String = "풋내기 야만인"
	_check(settings.language_button.text == "English" and TranslationServer.get_locale() == "en" and GameSettings.language() == "en",
		"Enter로 영어로 바꾸고 파일에 씀")
	_check(settings.volume_label.text == "Muted" and title.overwrite.cancel_button_text == "Cancel"
		and title.help.tabs.atr(title.help.tabs.get_tab_title(0)) == "Mouse", "코드로 넣은 문구와 도움말 탭도 바뀜")
	_check(CombatActionRules.NAMES["sweep"] == "Sweep" and CombatLoot.STAT_NAMES["damage_bonus"] == "Damage"
		and TutorialContent.SKIP == "Skip" and TutorialContent.STEP_TITLES[TutorialContent.MOVE] == "Move"
		and CombatUnit.ABILITY_NAMES[0] == "Strength"
		and CombatUnitDefinitions.text_of(CombatUnitDefinitions.ALLY_WARRIOR, "short_name") == "Warrior", "이미 불러온 표도 영어")
	_check(CombatUnit.with_subject_particle(barbarian) == barbarian, "영어에서는 조사를 붙이지 않음")
	_check("[img" in CombatUnit.decorate_abilities("Strength save") and "[color" in CombatActionRules.colorize("Hit +1")
		and "[color" in CombatActionRules.colorize("each hit +1"),
		"영어 능력치·가감 표기에도 아이콘과 색")
	title.party_select.open()
	_check(title.party_select.heading.text == "Choose Characters" and title.party_select.cancel_button.text == "Cancel",
		"캐릭터 선택도 영어")
	title.party_select.cancel()
	title.menu.hide()
	await _check_layout(title)
	settings.language_button.grab_focus()
	await _tap(_action("ui_down"))
	_check(settings.back_button.has_focus(), "언어 아래가 뒤로 버튼")
	var paused: SettingsScreen = (load("res://scenes/pause_menu.tscn") as PackedScene).instantiate().get_node("SettingsScreen")
	paused.get_parent().hide()
	root.add_child(paused.get_parent())
	paused.open()
	_check(paused.language_button.visible and paused.language_button.disabled and not paused.language_button.tooltip_text.is_empty()
		and paused.shake_box.get_node(paused.shake_box.focus_neighbor_bottom) == paused.back_button,
		"일시정지 메뉴에서는 언어를 바꿀 수 없고 이유를 보임")
	paused.get_parent().queue_free()
	settings.language_button.grab_focus()
	await _tap(_action("ui_accept"))
	_check(TranslationServer.get_locale() == "ko" and CombatActionRules.NAMES["sweep"] == "휩쓸기"
		and CombatUnit.with_subject_particle(barbarian) == barbarian + "이", "다시 누르면 한국어")
	title.queue_free()
	await process_frame
	TranslationServer.set_locale(locale_before)


## 새 게임은 설정 파일을 지우지 않는다. 게임을 다시 켠 것처럼 타이틀을 새로 열면 저장한 설정을 적용한다.
func _check_settings_kept() -> void:
	_check(GameSettings.volume() == 10 and GameSettings.fullscreen() and not GameSettings.fill_screen()
		and GameSettings.volume(GameSettings.BUS_BGM) == 70 and GameSettings.volume(GameSettings.BUS_SFX) == 10,
		"새 게임 뒤에도 설정 유지")
	AudioServer.set_bus_volume_linear(0, 1.0)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(GameSettings.BUS_BGM), 1.0)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(GameSettings.BUS_SFX), 1.0)
	GameSettings.apply_screen_fit(root, true)  # 저장한 값(끔)을 새 타이틀이 적용하는지 보려고 되돌린다.
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.1), "다시 시작하면 저장한 음량 10%를 적용")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(GameSettings.BUS_BGM)), 0.7)
		and is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(GameSettings.BUS_SFX)), 0.1),
		"다시 시작하면 저장한 배경음 70%·효과음 10%를 적용")
	_check(root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "다시 시작하면 저장한 화면 맞춤을 적용")
	_check(title.settings_button.visible, "다시 시작한 타이틀에서도 설정을 엶")
	title.queue_free()
	# 화면이 있는 실행(화면 밖 Docker 등)에서 창이 전체 화면으로 남지 않게 되돌린다.
	GameSettings.write("fullscreen", false)
	GameSettings.apply_window_mode(false)
	GameSettings.write("fill_screen", true)
	GameSettings.apply_screen_fit(root, true)
	GameSettings.write("screen_shake", true)
	GameSettings.shake_enabled = true
	await process_frame


## 꽉 채우기를 켜면 1440×900 창 전체를 그리고, 끄면 정수 배율이라 남는 자리가 생긴다 (docs/adr/0002).
func _check_screen_fit() -> void:
	root.size = Vector2i(1440, 900)
	GameSettings.write("fill_screen", true)
	GameSettings.apply_screen_fit(root, true)
	await process_frame
	await process_frame
	var drawn: Vector2 = root.get_visible_rect().size * root.get_stretch_transform().x.x
	_check(drawn.is_equal_approx(Vector2(root.size)), "꽉 채우기: 1440×900 창 전체를 그림 %s" % drawn)
	GameSettings.write("fill_screen", false)
	GameSettings.apply_screen_fit(root, false)
	await process_frame
	await process_frame
	drawn = root.get_visible_rect().size * root.get_stretch_transform().x.x
	_check(not drawn.is_equal_approx(Vector2(root.size)), "정수 배율: 1440×900에서 남는 자리가 있음 %s" % drawn)
	root.size = WINDOWS[0]
	await process_frame
	await process_frame


## 저장이 있으면 `새 게임` 다음에 `이어하기`가 보인다.
func _check_continue_with_save() -> void:
	_check(GameSave.write(1, 1, {}) == OK, "검사용 저장 쓰기")
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	_check(title.continue_button.visible and title.continue_button.get_index() == title.new_game_button.get_index() + 1,
		"저장이 있으면 새 게임 다음에 이어하기를 보임")
	title.queue_free()
	await process_frame
	GameSave.delete()


## 타이틀 구석 버전 표시 (#902): 설정이 있으면 그 값, 없으면 `dev`.
func _check_version() -> void:
	var key: String = "application/config/version"
	var original: Variant = ProjectSettings.get_setting(key, "")
	for expected: Array in [["", "dev"], ["  ", "dev"], ["v0.1.0", "v0.1.0"]]:
		ProjectSettings.set_setting(key, expected[0])
		var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
		root.add_child(title)
		await process_frame
		_check(TitleScreen.version_text() == expected[1] and title.version_label.text == expected[1]
			and title.version_label.visible and title.version_label.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED,
			"타이틀 버전 표시: '%s' -> '%s'" % [expected[0], expected[1]])
		title.queue_free()
		await process_frame
	ProjectSettings.set_setting(key, original)


## #512 디버그 테스트 진입: 고른 막·스테이지로 바로 가고, 사용자의 저장을 읽거나 쓰지 않고, 출시 빌드에서는 열리지 않는다.
func _check_debug_entry() -> void:
	_check(TitleScreen.debug_entry == (OS.is_debug_build() and not OS.has_feature("verification_draft")),
		"테스트 진입은 디버그 빌드에서만, Draft 묶음(verification_draft)에서는 꺼짐")
	var original: bool = TitleScreen.debug_entry
	# 출시 빌드: 메뉴를 만들지 않고 직접 불러도 전투를 열지 않는다.
	TitleScreen.debug_entry = false
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	_check(title.debug_stage == null and title.menu.find_child("DebugStage", false, false) == null,
		"출시 빌드는 테스트 진입 메뉴를 만들지 않음")
	title.start_debug_stage(6, CombatUnitDefinitions.default_party())
	await process_frame
	_check(is_instance_valid(title) and title.is_inside_tree() and root.get_children().all(func(node: Node) -> bool:
		return node.scene_file_path != TitleScreen.GAME_SCENE), "출시 빌드는 테스트 진입 호출을 무시")
	title.queue_free()
	await process_frame
	TitleScreen.debug_entry = true
	# 사용자의 저장이 있고 자동 저장이 켜진 뒤에 들어가도 저장 파일은 그대로다.
	_check(GameSave.write(2, 1, {}) == OK, "검사용 사용자 저장 쓰기")
	var before: PackedByteArray = FileAccess.get_file_as_bytes(GameSave.path)
	GameSave.autosave = true
	title = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	var picker: OptionButton = title.debug_stage
	_check(picker != null and picker.get_parent() == title.menu and picker.item_count == 10
		and picker.is_item_disabled(0) and picker.get_item_text(1) == "1-1" and picker.get_item_text(9) == "3-3",
		"디버그 빌드는 메뉴 끝에 1-1~3-3 테스트 진입")
	# 스테이지를 고르면 캐릭터를 고른다. 취소하면 저장과 메뉴가 그대로고 같은 스테이지를 다시 고를 수 있다.
	picker.select(7)
	picker.item_selected.emit(7)
	_check(title.party_select.visible and not title.menu.visible and is_instance_valid(title),
		"테스트 진입은 캐릭터 선택 화면을 엶")
	title.party_select.cancel()
	_check(title.menu.visible and picker.has_focus() and picker.selected == 0
		and FileAccess.get_file_as_bytes(GameSave.path) == before, "테스트 진입을 취소하면 메뉴로 돌아가고 저장은 그대로")
	# 새 게임도 시작하기 전에는 저장을 지우지 않는다.
	title.new_game_button.pressed.emit()
	title.overwrite.get_ok_button().pressed.emit()
	title.party_select.cancel()
	_check(title.new_game_button.has_focus() and FileAccess.get_file_as_bytes(GameSave.path) == before,
		"새 게임의 캐릭터 선택을 취소하면 새 게임 버튼으로 돌아가고 저장은 그대로")
	title.queue_free()
	await process_frame
	# 세 직업의 모든 조합을 막마다 하나씩 연다. 카드 번호는 직업 목록 순서다.
	for run: Array in [[0, [0, 1]], [4, [0, 2]], [8, [1, 2]]]:
		await _check_debug_run(run[0], run[1], before)
	await _check_new_game_after_debug_cancel()
	GameSave.delete()
	TitleScreen.debug_entry = original


## 테스트 진입으로 stage_index 스테이지를 연다. 유니크 가방의 정비 → 장착 → 같은 스테이지의 전투 순서와 저장 보존을 본다.
func _check_debug_run(stage_index: int, picks: Array, before: PackedByteArray) -> void:
	var act: int = stage_index / CombatActProgress.STAGES_PER_ACT + 1
	var place: String = "%d-%d %s" % [act, stage_index % CombatActProgress.STAGES_PER_ACT + 1, picks]
	GameSave.autosave = true
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	title.debug_stage.select(stage_index + 1)
	title.debug_stage.item_selected.emit(stage_index + 1)
	var kinds: Array[CombatUnit.Kind] = []
	for pick: int in picks:
		title.party_select.cards[pick].button_pressed = true
		kinds.append(CombatUnitDefinitions.playable_allies()[pick])
	title.party_select.start_button.pressed.emit()
	await process_frame
	var game: Node = current_scene
	_check(game != null and game.scene_file_path == TitleScreen.GAME_SCENE and not is_instance_valid(title),
		"%s: 테스트 진입은 타이틀을 닫고 게임 장면으로 바꿈" % place)
	if game == null or not game.has_node("Battle"):
		return
	var battle: Node2D = game.get_node("Battle") as Node2D
	var progress: CombatActProgress = battle.get("progress") as CombatActProgress
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var prep: CombatPreparation = battle.get("preparation") as CombatPreparation
	var loot: CombatLoot = battle.get("loot") as CombatLoot
	var party: Array[CombatUnit] = battle.get("party")
	_check(progress.stage_index == stage_index and battle.get("party_kinds") == kinds, "%s: 고른 스테이지와 파티" % place)
	_check(not GameSave.autosave, "%s: 자동 저장을 끔" % place)
	_check(prep.visible and prep.continue_button.has_focus() and prep.continue_button.text == "전투 준비" and not hud.visible,
		"%s: 전투보다 정비 화면이 먼저 열림" % place)
	var bag_ids: Array = loot.bag.map(func(item: Dictionary) -> String: return item["id"])
	var unique_ids: Array = loot.item_ids().filter(loot.is_unique)
	_check(bag_ids == unique_ids and bag_ids.size() <= loot.bag_limit(), "%s: 유니크를 하나씩 모두 가방에 넣음: %s" % [place, bag_ids])
	for item: Dictionary in loot.bag:
		_check(loot.is_valid_item(item) and _is_rolled_in_act(loot.definition(item["id"]), item["stats"], act),
			"%s: %s 수치가 %d막 범위: %s" % [place, item["id"], act, item["stats"]])
	battle.call("start_battle")
	_check(battle.get("waiting_for_start"), "%s: 정비 중에는 전투를 시작하지 않음" % place)
	# 낄 수 있는 유니크를 칸마다 차례로 낀다. 못 끼는 직업의 버튼은 꺼져 있다.
	for index: int in range(party.size()):
		for id: String in unique_ids:
			var at: int = loot.bag.find_custom(func(item: Dictionary) -> bool: return item["id"] == id)
			if at < 0:
				continue
			var wearable: bool = loot.can_equip(party[index], id)
			prep.select_cell("bag", at)
			var button: Button = prep.find_child("Ally%d" % index, true, false) as Button
			_check(button != null and button.disabled != wearable, "%s: %s 장착 버튼은 착용 조건대로" % [place, id])
			prep.receive_from_bag(at, index)
			var worn: Dictionary = party[index].weapon if loot.kind_of({"id": id}) == "weapon" else party[index].armor
			_check((worn.get("id", "") == id) == wearable, "%s: %s 착용 조건대로 장착" % [place, id])
		_check(loot.is_unique(party[index].weapon) and loot.is_unique(party[index].armor), "%s: 유니크 무기와 방어구를 낌" % place)
	var gear: Array = party.map(func(unit: CombatUnit) -> Array: return [unit.weapon, unit.armor])
	# 승리 뒤 정비처럼 Space로도 버튼을 누른다. 전투의 적 턴 가속 키가 가로채지 않는다.
	prep.continue_button.grab_focus()
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	await _tap(space)
	_check(not prep.visible and hud.visible and battle.get("waiting_for_start") and hud.start_button.has_focus()
		and progress.stage_index == stage_index
		and (hud.get_node("Progress") as Label).text == "%d막 · %d스테이지" % [act, progress.stage_in_act()],
		"%s: 정비를 마치면 같은 스테이지의 전투 준비" % place)
	_check(party.map(func(unit: CombatUnit) -> Array: return [unit.weapon, unit.armor]) == gear, "%s: 낀 장비를 유지" % place)
	for unit: CombatUnit in party:
		_check(unit.hit_points == unit.get_max_hit_points() and unit.spell_slots == CombatActionRules.max_spell_slots(unit)
			and unit.movement_left == unit.get_movement(), "%s: 낀 장비의 HP·마법 슬롯·이동으로 시작" % place)
	hud.start_button.pressed.emit()
	for frame: int in range(5):
		await process_frame
	_check(not battle.get("waiting_for_start"), "%s: 전투를 시작함" % place)
	_check(FileAccess.get_file_as_bytes(GameSave.path) == before, "%s: 사용자 저장을 바꾸지 않음" % place)
	# 이긴 뒤의 정비는 평소처럼 다음 스테이지로 간다.
	_check(not prep.before_battle, "%s: 전투 전 정비 표시는 한 번만" % place)
	game.queue_free()
	await process_frame


## 테스트 진입을 취소한 뒤의 새 게임은 1-1 전투를 빈 가방으로 열고 자동 저장을 켠다.
func _check_new_game_after_debug_cancel() -> void:
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	await process_frame
	title.debug_stage.select(9)
	title.debug_stage.item_selected.emit(9)
	title.party_select.cancel()
	title.new_game_button.pressed.emit()
	title.overwrite.get_ok_button().pressed.emit()
	title.party_select.cards[0].button_pressed = true
	title.party_select.cards[1].button_pressed = true
	title.party_select.start_button.pressed.emit()
	await process_frame
	var game: Node = current_scene
	var battle: Node2D = game.get_node("Battle") as Node2D
	_check((battle.get("progress") as CombatActProgress).stage_index == 0 and (battle.get("loot") as CombatLoot).bag.is_empty()
		and not (battle.get("preparation") as CombatPreparation).visible and GameSave.autosave,
		"테스트 진입을 취소한 뒤의 새 게임은 평소처럼 1-1부터 시작")
	game.queue_free()
	await process_frame
	GameSave.autosave = false


## 수치가 모두 그 막의 범위(`stats`)와 후보(`choice_stats`) 안인지. 아홉 번째 목숨의 사용 표시는 0이다.
func _is_rolled_in_act(definition: Dictionary, stats: Dictionary, act: int) -> bool:
	for stat: String in stats:
		var value: int = stats[stat]
		if definition["stats"].has(stat):
			var bounds: Array = definition["stats"][stat][act - 1]
			if value < int(bounds[0]) or value > int(bounds[1]):
				return false
		elif definition.get("choice_stats", {}).has(stat):
			if not (definition["choice_stats"][stat][act - 1] as Array).any(func(choice: Variant) -> bool: return int(choice) == value):
				return false
		elif stat != "used" or value != 0:
			return false
	return true


## 출처 화면은 SRD 5.1 표기를 THIRD_PARTY_NOTICES.md의 원문 그대로 보이고 엔진 라이선스 전문을 싣는다.
func _check_notices(title: TitleScreen) -> void:
	var srd: String = ""
	for line: String in FileAccess.get_file_as_string("res://THIRD_PARTY_NOTICES.md").split("\n"):
		if line.begins_with("> This work includes material taken from the System Reference Document 5.1"):
			srd = line.trim_prefix("> ")
	var notices: Control = title.credits_scroll.get_child(0) as Control
	_check(srd != "" and (notices.get_node("SrdNotice") as Label).text == srd, "SRD 5.1 CC-BY-4.0 표기 원문")
	var version: Dictionary = Engine.get_version_info()
	_check((notices.get_node("EngineLicense") as Label).text == Engine.get_license_text()
		and "Godot Engine %d.%d.%d" % [version.major, version.minor, version.patch]
		in (notices.get_node("Engine") as Label).text, "실행 중인 Godot Engine 버전과 MIT 라이선스 전문")
	for name: String in ["SrdNotice", "EngineLicense"]:
		_check((notices.get_node(name) as Node).auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED,
			"법적 고지문 %s은 번역하지 않음" % name)
	_check("Kenney" in (notices.get_node("Sound") as Label).text, "효과음 원본 표기")
	var music: String = (notices.get_node("Music") as Label).text
	_check(notices.get_node("MusicHeading") != null and notices.get_node("MusicHeading").get_index() == notices.get_node("Sound").get_index() + 1
		and notices.get_node("Music").get_index() == notices.get_node("MusicHeading").get_index() + 1, "배경음 절은 효과음 절 다음")
	var authors: Dictionary[String, int] = {"Juhani Junkala": 0, "BGLike": 0, "Kosmo The Cat": 0}
	for line: String in music.split("\n", false):
		for author: String in authors:
			if author in line:
				authors[author] += 1
				_check(("CC0" in line) == (author != "BGLike"), "외부 배경음만 곡 줄에 CC0 표기: %s" % line)
	_check(authors.values().min() == 1 and music.count("CC0") == 3, "배경음 작가 표기와 외부 세 곡의 CC0 표기")
	_check((notices.get_node("Font") as Label).text == FONT_NOTICE, "UI 글꼴 Galmuri11 고지 문구")
	var bug_report: String = (notices.get_node("BugReport") as Label).text
	_check(notices.get_node("BugReport").get_index() == notices.get_node("BugReportHeading").get_index() + 1
		and "itch.io" in bug_report and "게임 버전" in bug_report and "재현 방법" in bug_report, "버그 제보 안내 한 줄: 장소와 적을 것")


## ADR 0002의 여섯 창에서 타이틀, 설정, 도움말, 출처 화면이 논리 화면 안에 겹치지 않고 들어간다.
func _check_layout(title: TitleScreen) -> void:
	for size: Vector2i in WINDOWS + EXTRA_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = Rect2(Vector2.ZERO, title.get_viewport_rect().size)
		_check(root.size == size and screen.size == LOGICAL.get(size, screen.size),
			"%s: 창과 논리 화면 %s" % [size, screen.size])
		_check(title.get_global_rect() == screen, "%s: 타이틀이 논리 화면 전체를 채움" % size)
		var areas: Array[Control] = []
		if title.settings.visible:
			_check(title.settings.get_global_rect() == screen, "%s: 설정 화면이 논리 화면 전체를 채움" % size)
			var grid: Node = title.settings.find_child("Grid")
			areas = [title.settings.find_child("Heading") as Control, title.settings.back_button]
			areas.append_array(grid.get_children().filter(func(cell: Control) -> bool: return cell.visible))
		elif title.menu.visible:
			_check_backdrop_fits(title, size, screen)
			for node: Node in title.menu.get_children():
				if (node as Control).visible:
					areas.append(node as Control)
			areas.append(title.version_label)
		elif title.help.visible:
			_check(title.help.get_global_rect() == screen, "%s: 도움말이 논리 화면 전체를 채움" % size)
			areas = [title.help.find_child("Heading") as Control, title.help.tabs, title.help.scroll, title.help.back_button]
			_check(not title.help.tabs.get_offset_buttons_visible() and title.help.tabs.get_tab_rect(
				title.help.tabs.tab_count - 1).end.x <= title.help.tabs.size.x, "%s: 도움말 탭이 모두 한 줄에 들어감" % size)
			var topics: Control = title.help.scroll.get_child(0) as Control
			_check(topics.size.x <= title.help.scroll.size.x, "%s: 도움말 글이 가로로 넘치지 않음" % size)
		else:
			_check(title.credits.get_global_rect() == screen, "%s: 출처 화면이 논리 화면 전체를 채움" % size)
			areas = [title.credits.find_child("Heading") as Control, title.credits_scroll, title.back_button]
			var notices: Control = title.credits_scroll.get_child(0) as Control
			_check(notices.size.x <= title.credits_scroll.size.x, "%s: 출처 글이 가로로 넘치지 않음" % size)
		for index: int in range(areas.size()):
			var rect: Rect2 = areas[index].get_global_rect()
			_check(screen.encloses(rect), "%s: 화면 안: %s" % [size, areas[index].name])
			for other: Control in areas.slice(index + 1):
				_check(not rect.intersects(other.get_global_rect()),
					"%s: 겹치지 않음: %s, %s" % [size, areas[index].name, other.name])
	root.size = WINDOWS[0]
	await process_frame
	await process_frame


func _action(action: String) -> InputEventAction:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	return event


func _joypad(button: JoyButton) -> InputEventJoypadButton:
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.button_index = button
	return event


## 누름과 뗌을 한 프레임씩 보낸다.
func _tap(event: InputEvent) -> void:
	event.set("pressed", true)
	Input.parse_input_event(event)
	await process_frame
	event.set("pressed", false)
	Input.parse_input_event(event)
	await process_frame


func _finish() -> void:
	print("Title: %d checks, %d failures;" % [checks, failures])
	GameSave.autosave = false
	if current_scene:
		current_scene.queue_free()
	await process_frame
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	quit(0 if failures == 0 else 1)
