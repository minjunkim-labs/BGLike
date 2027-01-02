extends SceneTree
const FramePixels = preload("res://tests/frame_pixels.gd")
const HubItems = preload("res://tests/hub_items.gd")
## 공용 테마(scenes/ui_theme.tres)의 글꼴·크기·버튼 상태 색(seam B), 화면 글자의 잘림·겹침(seam C),
## 글꼴 고지 파일(seam D)을 검사한다 (ui-theme, DESIGN.md).

const THEME_PATH: String = "res://scenes/ui_theme.tres"
const FONT_PATH: String = "res://scenes/ui/fonts/Galmuri11.ttf"
const FONT_IMPORT_PATH: String = "res://scenes/ui/fonts/Galmuri11.ttf.import"
const BOLD_FONT_PATH: String = "res://scenes/ui/fonts/Galmuri11-BoldDigits.ttf"
## 숫자와 로마자만 굵고 한글은 보통인 글꼴.
const VALUE_FONT_PATH: String = "res://scenes/ui/fonts/value_font.tres"
## Galmuri14를 그대로 쓰는 글꼴.
const NAME_FONT_PATH: String = "res://scenes/ui/fonts/name_font.tres"
const NOTE_FONT_PATH: String = "res://scenes/ui/fonts/Galmuri9.ttf"
## 테마 라벨 변형의 글꼴과 크기(DESIGN.md 「글자의 위계」). 그 밖의 라벨은 Galmuri11 12다.
const LABEL_LOOKS: Dictionary[StringName, Array] = {&"TitleLabel": [FONT_PATH, 18], &"HeadingLabel": [NAME_FONT_PATH, 15], &"ResultLabel": [FONT_PATH, 24], &"NoteLabel": [NOTE_FONT_PATH, 10], &"NoteText": [NOTE_FONT_PATH, 10],
	&"ValueLabel": [VALUE_FONT_PATH, 12], &"WarningLabel": [VALUE_FONT_PATH, 12]}
const LICENSE_PATH: String = "res://scenes/ui/fonts/LICENSE-Galmuri.txt"
const NOTICES_PATH: String = "res://THIRD_PARTY_NOTICES.md"
const FRAME_PATHS: Array[String] = [
	"res://scenes/ui/art/frames/panel.png",
	"res://scenes/ui/art/frames/accent_panel.png",
	"res://scenes/ui/art/frames/button.png",
	"res://scenes/ui/art/frames/button_hover.png",
	"res://scenes/ui/art/frames/button_pressed.png",
	"res://scenes/ui/art/frames/button_disabled.png",
	"res://scenes/ui/art/frames/slot_inset.png",
]
## Issue #518이 전후 비교로 적은 두 창. 논리 화면은 둘 다 640×360이다.
const TEXT_WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
const LOGICAL_SCREEN: Vector2 = Vector2(640, 360)
const PALETTE: Array[String] = ["0d0f14", "161a22", "171b24", "1f2530", "2b3444", "12161d", "1b1e26",
	"090b0e", "3a4354", "525e75", "10131a", "e5a952", "f2e9d8", "9aa3b2", "6e7787"]
## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다 (docs/adr/0003).
var directory: String = "user://tests/ui_theme/%d" % OS.get_process_id()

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
	var theme: Theme = load(THEME_PATH) as Theme
	_check(theme != null, "공용 테마를 불러옴")
	if theme == null:
		_finish()
		return
	_check_font(theme)
	_check_font_import(theme)
	_check_other_font_imports()
	_check_whole_scale()
	_check_button_states(theme)
	_check_panel(theme)
	_check_hud_variations(theme)
	_check_menu_theme(theme)
	_check_notices()
	await _check_tooltip_bounds(theme)
	await _check_text_layout()
	_finish()


## seam B: 기본 글꼴은 Galmuri11이고 기본 크기는 12다. 12px 격자 글꼴이라 12의 배수에서만 획 굵기가 고르다.
func _check_font(theme: Theme) -> void:
	_check(theme.default_font != null and theme.default_font.resource_path == FONT_PATH,
		"기본 글꼴은 Galmuri11")
	_check(theme.default_font_size == 12, "기본 글자 크기 12: %d" % theme.default_font_size)
	for variation: StringName in LABEL_LOOKS:
		var kind: String = "normal_" if variation == &"NoteText" else ""
		_check(theme.get_font(kind + "font", variation).resource_path == LABEL_LOOKS[variation][0]
			and theme.get_font_size(kind + "font_size", variation) == LABEL_LOOKS[variation][1], "%s의 글꼴과 크기" % variation)
	_check(not theme.has_color("font_shadow_color", "HeadingLabel") and not theme.has_constant("shadow_offset_x", "HeadingLabel"), "이름은 겹쳐 그리지 않음")
	var bold: Font = load(BOLD_FONT_PATH) as Font
	_check(bold.has_char("7".unicode_at(0)) and bold.has_char("A".unicode_at(0)) and not bold.has_char("새".unicode_at(0)) and not bold.has_char("ㄲ".unicode_at(0)),
		"굵은 글꼴에는 한글이 없음")
	_check((load(VALUE_FONT_PATH) as Font).has_char("새".unicode_at(0)) and (load(NAME_FONT_PATH) as FontVariation).variation_embolden == 0.0, "한글은 보통 굵기로 그림")


## 다른 글꼴도 보통 글꼴과 같은 import 설정이다(#1115).
func _check_other_font_imports() -> void:
	var plain: String = FileAccess.get_file_as_string(FONT_IMPORT_PATH)
	for path: String in [BOLD_FONT_PATH, "res://scenes/ui/fonts/Galmuri14.ttf", NOTE_FONT_PATH]:
		var other: String = FileAccess.get_file_as_string(path + ".import")
		_check(not other.is_empty() and other.substr(other.find("[params]")) == plain.substr(plain.find("[params]")), "글꼴 import 설정이 같음: " + path)


## 픽셀 글꼴 import. 가장자리만 부드럽게 해서 소수 창 배율에서도 획 굵기를 고르게 한다. 정수 배율에서는 끈 것과 같다(_check_whole_scale).
## 게임 글꼴에 없는 글자가 들어와도 빈칸이 되지 않게 system fallback은 유지한다. 화면 글에 그런 글자가 없는지는 readability_test가 본다.
func _check_font_import(theme: Theme) -> void:
	var text: String = FileAccess.get_file_as_string(FONT_IMPORT_PATH)
	_check(_import_value(text, "antialiasing") == "1",
		"import antialiasing=1: %s" % _import_value(text, "antialiasing"))
	_check(_import_value(text, "hinting") == "0",
		"import hinting=0: %s" % _import_value(text, "hinting"))
	_check(_import_value(text, "subpixel_positioning") == "0",
		"import subpixel_positioning=0: %s" % _import_value(text, "subpixel_positioning"))
	_check(_import_value(text, "allow_system_fallback") == "true",
		"import allow_system_fallback=true: %s" % _import_value(text, "allow_system_fallback"))
	var font: FontFile = theme.default_font as FontFile
	_check(font != null and font.antialiasing == TextServer.FONT_ANTIALIASING_GRAY,
		"불러온 글꼴은 회색 안티앨리어싱")
	_check(font != null and font.hinting == TextServer.HINTING_NONE, "불러온 글꼴은 힌팅 없음")
	_check(font != null and font.subpixel_positioning == TextServer.SUBPIXEL_POSITIONING_DISABLED,
		"불러온 글꼴은 서브픽셀 위치 없음")
	_check(font != null and font.allow_system_fallback, "불러온 글꼴은 system fallback을 유지")


## 창 배율이 정수면 도트의 경계가 화면 픽셀과 맞아, 가장자리를 부드럽게 해도 옅은 픽셀이 생기지 않는다.
## 제목 18은 3배 창에서 도트가 4.5px이라 뺀다(DESIGN.md 「글자」).
func _check_whole_scale() -> void:
	var server: TextServer = TextServerManager.get_primary_interface()
	for look: Array in [[FONT_PATH, 12], [NOTE_FONT_PATH, 10], [BOLD_FONT_PATH, 12], [FONT_PATH, 18], [FONT_PATH, 24]]:
		var font: RID = (load(look[0]) as FontFile).get_rids()[0]
		for scale: int in ([2, 4] if look[1] == 18 else [2, 3, 4]):
			var size: Vector2i = Vector2i((look[1] as int) * scale, 0)
			for letter: String in ("AC7" if look[0] == BOLD_FONT_PATH else "굴림칸7"):
				server.font_render_glyph(font, size, server.font_get_glyph_index(font, size.x, letter.unicode_at(0), 0))
			var soft: int = 0
			var solid: int = 0
			for page: int in range(server.font_get_texture_count(font, size)):
				var image: Image = server.font_get_texture_image(font, size, page)
				for y: int in range(image.get_height()):
					for x: int in range(image.get_width()):
						var alpha: float = image.get_pixel(x, y).a
						solid += int(alpha == 1.0)
						soft += int(alpha > 0.0 and alpha < 1.0)
			_check(solid > 0 and soft == 0, "%s %d의 %d배: 옅은 픽셀 %d개, 꽉 찬 픽셀 %d개" % [look[0].get_file(), look[1], scale, soft, solid])


func _import_value(text: String, key: String) -> String:
	for line: String in text.split("\n"):
		if line.begins_with(key + "="):
			return line.substr(key.length() + 1).strip_edges()
	return ""


## seam B: 버튼 네 상태는 색을 직접 구운 StyleBoxTexture이고, 포커스는 #E5A952이다(#911).
func _check_button_states(theme: Theme) -> void:
	var expected: Dictionary = {
		"normal": "/button.png",
		"hover": "/button_hover.png",
		"pressed": "/button_pressed.png",
		"disabled": "/button_disabled.png",
	}
	for state: String in expected:
		var style: StyleBox = theme.get_stylebox(state, "Button")
		_check(style is StyleBoxTexture, "Button %s는 StyleBoxTexture" % state)
		if style is StyleBoxTexture:
			var tex_style: StyleBoxTexture = style as StyleBoxTexture
			_check(tex_style.texture != null and tex_style.texture.resource_path.ends_with(expected[state]),
				"Button %s 텍스처는 %s" % [state, expected[state]])
			_check(tex_style.modulate_color.is_equal_approx(Color.WHITE),
				"Button %s는 원본 PNG 색을 그대로 씀" % state)
	var focus: StyleBox = theme.get_stylebox("focus", "Button")
	_check(FramePixels.edge(focus).is_equal_approx(Color.html("e5a952")) and FramePixels.face(focus).a == 0.0,
		"포커스는 가운데가 빈 #E5A952 도트 테두리")
	_check(theme.get_color("font_color", "Button").is_equal_approx(Color.html("f2e9d8")),
		"버튼 본문 글자 #F2E9D8")
	_check(theme.get_color("font_disabled_color", "Button").is_equal_approx(Color.html("6e7787")),
		"버튼 비활성 글자 #6E7787")
	_check(theme.get_color("font_color", "Label").is_equal_approx(Color.html("f2e9d8")),
		"라벨 본문 글자 #F2E9D8")


## seam B: 패널 면은 어두운 석재 panel.png StyleBoxTexture이다(#911).
func _check_panel(theme: Theme) -> void:
	var panel: StyleBox = theme.get_stylebox("panel", "AcceptDialog")
	_check(panel is StyleBoxTexture, "대화상자 패널은 StyleBoxTexture")
	if panel is StyleBoxTexture:
		var tex_style: StyleBoxTexture = panel as StyleBoxTexture
		_check(tex_style.texture != null and tex_style.texture.resource_path.ends_with("/panel.png"),
			"대화상자 패널은 panel.png")
		_check(tex_style.modulate_color.is_equal_approx(Color.WHITE), "패널은 원본 PNG 색을 그대로 씀")
		_check(tex_style.texture_margin_left == 4.0, "9-slice 여백 4px")
	for path: String in FRAME_PATHS:
		_check(ResourceLoader.exists(path), "프레임 파일 있음: %s" % path)


## seam A: HUD 패널 변형, 리치 텍스트 본문색, 체크박스 색이 어두운 석재 UI 팔레트 안이다(#911).
func _check_hud_variations(theme: Theme) -> void:
	var panel: StyleBox = theme.get_stylebox("panel", "HudPanel")
	_check(panel is StyleBoxTexture, "HudPanel은 StyleBoxTexture")
	if panel is StyleBoxTexture:
		var texture: StyleBoxTexture = panel as StyleBoxTexture
		_check(texture.texture != null and texture.texture.resource_path.ends_with("/panel.png"), "HudPanel은 panel.png")
		_check(texture.modulate_color.is_equal_approx(Color.WHITE), "HudPanel은 원본 PNG 색을 그대로 씀")
		_check(texture.texture_margin_left == 4.0 and texture.get_content_margin(SIDE_LEFT) == 4.0
			and texture.get_content_margin(SIDE_TOP) == 3.0, "HudPanel 여백 4/3")
	var accent: StyleBox = theme.get_stylebox("panel", "HudAccentFrame")
	_check(accent is StyleBoxTexture, "HudAccentFrame은 StyleBoxTexture")
	if accent is StyleBoxTexture:
		var frame: StyleBoxTexture = accent as StyleBoxTexture
		_check(frame.texture != null and frame.texture.resource_path.ends_with("/accent_panel.png"),
			"HudAccentFrame은 accent_panel.png")
		_check(frame.modulate_color.is_equal_approx(Color.WHITE), "HudAccentFrame은 원본 PNG 색을 그대로 씀")
		_check(not frame.draw_center, "HudAccentFrame은 면을 칠하지 않음")
	var inset: StyleBox = theme.get_stylebox("panel", "SlotInset")
	_check(inset is StyleBoxTexture and (inset as StyleBoxTexture).texture.resource_path.ends_with("/slot_inset.png"),
		"SlotInset은 slot_inset.png")
	var accent_btn: StyleBox = theme.get_stylebox("normal", "AccentButton")
	_check(accent_btn is StyleBoxTexture and (accent_btn as StyleBoxTexture).texture.resource_path.ends_with("/accent_panel.png"),
		"AccentButton은 accent_panel.png")
	_check(theme.get_color("default_color", "RichTextLabel").is_equal_approx(Color.html("f2e9d8")),
		"리치 텍스트 본문 글자 #F2E9D8")
	for entry: Array in [["checked", "CheckBox", "check_on"], ["unchecked", "CheckBox", "check_off"], ["close", "Window", "close"]]:
		var icon: Texture2D = theme.get_icon(entry[0], entry[1])
		_check(icon != null and icon.resource_path == UiFrames.PATH % entry[2], "%s %s 아이콘은 도트 그림" % [entry[1], entry[0]])
		var image: Image = icon.get_image()
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				_check(pixel.a == 0.0 or pixel.to_html(false) in PALETTE,
					"%s 색이 팔레트 안: %s" % [entry[2], pixel.to_html()])


## seam B (#557, #911): 설정 패널 변형, 도트 슬라이더, 도움말 탭의 테마 값. 색은 어두운 석재 UI 팔레트 값이다.
func _check_menu_theme(theme: Theme) -> void:
	_check(theme.get_type_variation_base("MenuPanel") == &"PanelContainer", "MenuPanel의 기반은 PanelContainer")
	var panel: StyleBox = theme.get_stylebox("panel", "MenuPanel")
	_check(panel is StyleBoxTexture and (panel as StyleBoxTexture).texture.resource_path.ends_with("/panel.png")
		and (panel as StyleBoxTexture).modulate_color.is_equal_approx(Color.WHITE), "MenuPanel은 panel.png")
	_check(not theme.has_stylebox("panel", "PanelContainer"), "기본 PanelContainer 스타일은 바꾸지 않음")
	var slider_styles: Dictionary = {"slider": "12161d", "grabber_area": "533d29", "grabber_area_highlight": "e5a952"}
	for style_name: String in slider_styles:
		var style: StyleBox = theme.get_stylebox(style_name, "HSlider")
		_check(style is StyleBoxTexture and (style as StyleBoxTexture).texture.resource_path.ends_with("/slider_track.png")
			and (style as StyleBoxTexture).modulate_color.is_equal_approx(Color.html(slider_styles[style_name])),
			"HSlider %s는 slider_track.png, 색 #%s" % [style_name, slider_styles[style_name]])
	var grabbers: Dictionary = {"grabber": "slider_grabber.png", "grabber_highlight": "slider_grabber_highlight.png",
		"grabber_disabled": "slider_grabber.png"}
	for icon_name: String in grabbers:
		var icon: Texture2D = theme.get_icon(icon_name, "HSlider")
		_check(icon != null and icon.resource_path.ends_with("/" + grabbers[icon_name]),
			"HSlider %s 아이콘은 %s" % [icon_name, grabbers[icon_name]])
	var tabs: Dictionary = {"tab_unselected": "/button.png", "tab_hovered": "/button_hover.png", "tab_selected": "/button_hover.png"}
	for style_name: String in tabs:
		var style: StyleBox = theme.get_stylebox(style_name, "TabBar")
		_check(style is StyleBoxTexture and (style as StyleBoxTexture).texture.resource_path.ends_with(tabs[style_name])
			and (style as StyleBoxTexture).modulate_color.is_equal_approx(Color.WHITE),
			"TabBar %s는 %s" % [style_name, tabs[style_name]])
	_check(theme.get_color("font_selected_color", "TabBar").is_equal_approx(Color.html("e5a952")), "고른 탭 글자 #E5A952")
	_check(theme.get_color("font_unselected_color", "TabBar").is_equal_approx(Color.html("f2e9d8")), "고르지 않은 탭 글자 #F2E9D8")


## seam D: 글꼴 파일과 라이선스가 있고, THIRD_PARTY_NOTICES.md에 Galmuri 행과 OFL-1.1 표기가 있다.
func _check_notices() -> void:
	_check(FileAccess.file_exists(FONT_PATH), "Galmuri11.ttf가 있음")
	_check(FileAccess.file_exists(LICENSE_PATH), "LICENSE-Galmuri.txt가 있음")
	var notices: String = FileAccess.get_file_as_string(NOTICES_PATH)
	_check("`scenes/ui/fonts/Galmuri11.ttf`" in notices, "고지 문서에 Galmuri11 행")
	for path: String in [BOLD_FONT_PATH, "res://scenes/ui/fonts/Galmuri14.ttf", NOTE_FONT_PATH]:
		_check(FileAccess.file_exists(path) and "`%s`" % path.trim_prefix("res://") in notices, "글꼴과 고지 행: " + path)
	_check("SIL Open Font License 1.1" in notices, "고지 문서에 OFL 1.1 표기")
	_check("`scenes/ui/art/frames/panel.png`" in notices and "`button.png`" in notices,
		"고지 문서에 자체 제작 프레임 행")


## seam C: 테마를 쓰는 메뉴·설정·도움말·출처, 전투 HUD, 정비에서 글자가 잘리거나 서로 겹치지 않는다.
func _check_text_layout() -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	GameSettings.path = directory + "/settings.cfg"
	# 처음 여는 화면의 안내는 screen_guide_test.gd가 본다.
	GameSettings.set_tutorial(false)
	GameSave.autosave = false
	root.size = TEXT_WINDOWS[0]
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	var game: Node = (load(TitleScreen.GAME_SCENE) as PackedScene).instantiate()
	game.visible = false
	root.add_child(title)
	root.add_child(game)
	current_scene = title
	var battle: Node = game.get_node("Battle")
	battle.set_process(false)
	await process_frame
	await process_frame
	var hud: Control = battle.get_node("UI/TurnHud")
	var preparation: CombatPreparation = battle.get("preparation")
	var pause_menu: PauseMenu = battle.get("pause_menu")
	for size: Vector2i in TEXT_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		var screen: Rect2 = title.get_viewport_rect()
		_check(screen.size == LOGICAL_SCREEN, "%s: 논리 화면 %s" % [size, screen.size])
		_audit_text(title.menu, size, "메뉴")
		title.show_settings(true)
		await process_frame
		await process_frame
		_audit_text(title.settings, size, "설정")
		title.settings.close()
		title.show_help(true)
		await process_frame
		await process_frame
		for section: int in range(title.help.section_count()):
			title.help.show_section(section)
			await process_frame
			await process_frame
			_audit_text(title.help, size, "도움말 %d번 탭" % section)
		title.help.close()
		title.show_credits(true)
		await process_frame
		await process_frame
		_audit_text(title.credits, size, "출처")
		title.show_credits(false)
	_force_ally_turn(battle)
	for size: Vector2i in TEXT_WINDOWS:
		root.size = size
		title.visible = false
		game.visible = true
		preparation.hide()
		pause_menu.hide()
		await process_frame
		await process_frame
		_audit_text(hud, size, "전투 준비 HUD")
	battle.call("start_battle")
	await process_frame
	await process_frame
	for size: Vector2i in TEXT_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		_audit_text(hud, size, "전투 HUD")
	_check_hud_theme(hud)
	_check_team_colors(battle)
	await _check_tooltip_and_result(hud, battle)
	var loot: CombatLoot = battle.get("loot")
	var allies: Array[CombatUnit] = []
	allies.assign(battle.get("party"))
	var progress: CombatActProgress = battle.get("progress")
	var drops: Array[Dictionary] = []
	drops.assign(progress.rewards)
	preparation.open_rewards(loot, allies, drops, false, false)
	for size: Vector2i in TEXT_WINDOWS:
		root.size = size
		await process_frame
		await process_frame
		_audit_text(preparation, size, "정비")
	_check_font_audit(preparation, "정비")
	preparation.select_cell("weapon", 0)
	await process_frame
	_check(_panel_is(preparation.detail_panel, "HudAccentFrame"), "칸을 고른 상세 패널은 HudAccentFrame")
	_check_prep_focus(preparation)
	await _check_discard_dialog(preparation, loot)
	preparation.hide()
	await _check_shop(battle, loot)
	for size: Vector2i in TEXT_WINDOWS:
		root.size = size
		pause_menu.open(true)
		await process_frame
		await process_frame
		_audit_text(pause_menu.menu, size, "일시정지 메뉴")
		pause_menu.close()
	_check(pause_menu.theme == _theme() and pause_menu.confirm.theme == _theme()
		and title.settings.theme == _theme() and title.help.theme == _theme()
		and title.overwrite.theme == _theme() and title.party_select.theme == _theme(),
		"일시정지·설정·도움말·확인 창·파티 선택 모두 공용 테마 사용")
	for dialog: ConfirmationDialog in [pause_menu.confirm, title.overwrite, preparation.discard_dialog, hud.get("reaction_dialog")]:
		_check(dialog.canvas_item_default_texture_filter == Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST,
			"확인 창의 테두리·버튼 그림도 도트 그대로: %s" % dialog.name)
	root.size = TEXT_WINDOWS[0]
	pause_menu.open(true)
	pause_menu.give_up_button.pressed.emit()
	await process_frame
	_check(pause_menu.confirm.visible and not pause_menu.menu.visible, "확인 창 뒤로 일시정지 메뉴가 비치지 않음")
	_check(not _splits_word(pause_menu.confirm.get_label()), "포기 확인 창의 글이 단어 중간에서 줄을 바꾸지 않음")
	pause_menu.confirm.get_cancel_button().pressed.emit()
	_check(not pause_menu.confirm.visible and pause_menu.menu.visible, "확인 창을 닫으면 일시정지 메뉴로 돌아옴")
	pause_menu.close()
	title.visible = true
	game.visible = false
	await _check_party_select_theme(title)
	title.queue_free()
	game.queue_free()
	await process_frame
	GameSave.autosave = false
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)


func _click_center(control: Control) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = control.get_global_transform_with_canvas() * (control.size / 2.0)
		event.global_position = event.position
		control.get_viewport().push_input(event, true)
		await process_frame


func _check_party_select_theme(title: TitleScreen) -> void:
	var select: PartySelect = title.party_select
	select.open()
	await process_frame
	await process_frame
	_check(select.start_button.theme_type_variation == &"AccentButton", "파티 선택 시작 버튼은 AccentButton")
	_check(select.find_child("RunTrack", true, false) == null, "파티 선택에는 진행 트랙이 없음")
	_check(select.hint.text.ends_with("(0/2)") and select.start_button.disabled, "아직 고르지 않았음을 수로 보임: %s" % select.hint.text)
	select.cards[0].button_pressed = true
	await process_frame
	_check(select.hint.text.ends_with("(1/2)") and select.start_button.disabled, "한 명을 고르면 수가 오름: %s" % select.hint.text)
	for card: Button in select.cards:
		var unit: CombatUnit = CombatUnit.new_ally(card.get_meta("kind"))
		var values: Array = (card.find_child("Stats", true, false) as Control).find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.theme_type_variation == &"ValueLabel").map(func(label: Label) -> String: return label.text)
		_check(values == [str(unit.get_max_hit_points()), str(unit.get_armor_class()), str(unit.get_movement()), str(unit.get_attack_range())],
			"카드의 수치는 그 직업의 새 유닛과 같음: %s" % [values])
		unit.free()
	var badge: Label = select.cards[0].find_child("Badge", true, false) as Label
	_check(badge != null and badge.text == "선택됨" and badge.is_visible_in_tree(), "고른 카드에 선택됨 배지 표시")
	_check(not (select.cards[1].find_child("BadgeRow", true, false) as Control).visible, "고르지 않은 카드에는 배지와 체크 그림이 없음")
	for card: Button in select.cards:
		var states: Array = ["pressed", "hover_pressed"] if card.button_pressed else ["normal", "hover"]
		var looks: Array = states.map(func(state: String) -> Array:
			var style: StyleBoxTexture = card.get_theme_stylebox(state) as StyleBoxTexture
			return [style.texture, style.modulate_color])
		_check(looks[0] != looks[1], "카드에 마우스를 올리면 고르기 전에도 뒤에도 달라 보임: %s" % card.name)
	_check(select.cards.all(func(card: Button) -> bool: return card.modulate == Color.WHITE), "한 명만 고르면 남은 카드도 밝음")
	select.cards[2].button_pressed = true
	_check(select.cards[1].modulate != Color.WHITE and select.cards[0].modulate == Color.WHITE and select.cards[2].modulate == Color.WHITE,
		"두 명을 다 고르면 남은 카드만 어두움")
	var ring: StyleBoxTexture = select.cards[0].get_theme_stylebox("focus") as StyleBoxTexture
	_check(ring.expand_margin_left > 0.0 and FramePixels.edge(ring) != FramePixels.edge(select.cards[0].get_theme_stylebox("normal")),
		"포커스는 카드 바깥 고리라 고른 카드의 금색 테두리와 구분됨")
	select.cards[2].button_pressed = false
	_check(select.cards[1].modulate == Color.WHITE, "선택을 풀면 남은 카드가 다시 밝음")
	var tooltip: HoverTooltip = select.get("_tooltip") as HoverTooltip
	var moved: InputEventMouseMotion = InputEventMouseMotion.new()
	var pressed_key: InputEventKey = InputEventKey.new()
	pressed_key.keycode = KEY_SHIFT
	tooltip._input(pressed_key)
	select.cards[0].grab_focus()
	select.cards[1].grab_focus()
	_check(tooltip.is_active(select.cards[1]), "키보드로 고른 카드에는 스킬 이름을 띄움")
	tooltip._input(moved)
	_check(not tooltip.is_active(), "마우스를 움직이면 이름만 늘어놓은 글은 사라짐")
	select.cards[0].grab_focus()
	select.cards[1].mouse_entered.emit()
	_check(not tooltip.is_active(), "마우스를 쓰는 동안에는 포커스나 카드 호버로 이름을 늘어놓지 않음")
	var portrait: Control = select.cards[0].find_child("Portrait", true, false) as Control
	portrait.mouse_entered.emit()
	_check(tooltip.is_active(portrait) and portrait.tooltip_text == "전사\n정식 검술을 익힌 명예로운 귀족 지휘관",
		"소개 글은 카드에 두지 않고 그림에 올리면 보임: %s" % portrait.tooltip_text)
	portrait.mouse_exited.emit()
	tooltip._input(pressed_key)
	_check(tooltip.is_active(select.cards[0]), "키보드로 돌아오면 포커스를 옮기지 않아도 고른 카드의 이름을 다시 띄움")
	# 카드에 포커스가 있어도 마우스로 띄운 스킬 설명은 F로 고정하고, 고정한 동안 카드의 이름이 끼어들지 않는다.
	var skill: Control = select.cards[1].find_child("Skill_bow_bash", true, false) as Control
	var unfold: InputEventKey = InputEventKey.new()
	unfold.physical_keycode = KEY_F
	unfold.pressed = true
	tooltip._input(moved)
	skill.mouse_entered.emit()
	tooltip._input(unfold)
	_check(tooltip.pinned.is_open_for(skill), "스킬 그림에 마우스를 올리고 F를 누르면 그 설명을 고정함")
	tooltip._input(moved)
	tooltip._input(pressed_key)
	_check(tooltip.pinned.is_open_for(skill) and not tooltip.is_active(), "고정한 동안 다른 키를 눌러도 카드의 이름을 띄우지 않음")
	tooltip._input(moved)
	tooltip._input(unfold)
	_check(not tooltip.pinned.is_open() and tooltip.is_active(skill), "다시 F를 누르면 마우스가 올라간 스킬의 요약으로 돌아감")
	# 고정한 채 다른 직업의 스킬에 올리고 창 크기를 바꿔도, 고정한 설명은 제 직업의 수치로 다시 만든다.
	tooltip._input(unfold)
	var numbers: String = tooltip.pinned.card.shown_text()
	skill.mouse_exited.emit()
	var other: Control = select.cards[0].find_children("Skill_*", "Control", true, false)[0] as Control
	other.mouse_entered.emit()
	tooltip.pinned.set("_shown_room", Vector2.ZERO)
	tooltip.pinned.call("_rebuild")
	_check(tooltip.pinned.is_open_for(skill) and tooltip.pinned.card.shown_text() == numbers,
		"다른 직업의 스킬에 올린 채 다시 만든 고정 설명도 제 직업의 수치: %s / %s" % [numbers, tooltip.pinned.card.shown_text()])
	other.mouse_exited.emit()
	tooltip.unpin()
	tooltip._input(moved)
	tooltip._input(pressed_key)
	# 영어 스킬 이름은 길어 카드 설명이 두 줄이 된다. 두 언어 모두 버튼 아래 띠에 들어야 한다.
	var locale: String = TranslationServer.get_locale()
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		select.open()
		await process_frame
		_check((select.heading.text == "Choose Characters") == (language == "en"), "파티 선택을 %s로 잼: %s" % [language, select.heading.text])
		# 영어 역할 이름이 길어 줄이 바뀌면 스킬 그림의 둘째 줄이 카드 아래로 나간다.
		for card: Button in select.cards:
			var content: Control = (card.find_child("Portrait", true, false) as Control).get_parent() as Control
			_check(content.get_combined_minimum_size().y <= card.size.y and Rect2(Vector2.ZERO, card.size).encloses(content.get_rect()),
				"파티 선택 카드의 내용이 카드 안에 들어감: %s %s %s / %s" % [language, card.name, content.get_rect(), card.size])
		for size: Vector2i in TEXT_WINDOWS:
			root.size = size
			for card: Button in select.cards:
				card.grab_focus()
				await create_timer(0.6).timeout
				_check(tooltip != null and tooltip.visible, "파티 선택 카드 키보드 포커스 시 스킬 툴팁 표시: %s %s %s" % [language, size, card.name])
				for covered: Control in [select.heading, select.hint, select.cancel_button, select.start_button]:
					_check(not tooltip.get_global_rect().intersects(covered.get_global_rect()),
						"파티 선택 카드 설명이 %s 가리지 않음: %s %s %s" % [covered.name, language, size, card.name])
				card.release_focus()
				tooltip._input(moved)
				var picture: Control = card.find_child("Portrait", true, false) as Control
				picture.mouse_entered.emit()
				await create_timer(0.6).timeout
				_check(tooltip.is_active(picture) and tooltip.visible, "캐릭터 그림에 올리면 소개 글 표시: %s %s %s" % [language, size, card.name])
				for covered: Control in [select.heading, select.hint, select.cancel_button, select.start_button]:
					_check(not tooltip.get_global_rect().intersects(covered.get_global_rect()),
						"소개 글이 %s 가리지 않음: %s %s %s" % [covered.name, language, size, card.name])
				picture.mouse_exited.emit()
				tooltip._input(pressed_key)
	TranslationServer.set_locale(locale)
	select.open()
	await process_frame
	await _click_center(select.cards[0].find_child("Portrait", true, false) as Control)
	_check(select.cards[0].button_pressed, "캐릭터 그림을 눌러도 카드를 고름")
	await _click_center(select.cards[0].find_child("Portrait", true, false) as Control)
	_check(not select.cards[0].button_pressed, "캐릭터 그림을 다시 누르면 해제")
	var skill_icon: Control = select.cards[0].find_child("Skill_*", true, false) as Control
	_check(skill_icon != null, "파티 선택 카드에 스킬 아이콘 존재")
	if skill_icon != null:
		skill_icon.mouse_entered.emit()
		await create_timer(0.6).timeout
		_check(tooltip != null and tooltip.visible, "파티 선택 스킬 아이콘 마우스 호버 시 툴팁 표시")
		skill_icon.mouse_exited.emit()
	select.cancel()


## 공백 없이 이어진 두 한글이 다른 줄에 놓였는가.
func _splits_word(label: Control) -> bool:
	var rich: RichTextLabel = label as RichTextLabel
	var text: String = rich.get_parsed_text() if rich != null else (label as Label).text
	var previous: int = -1
	for index: int in text.length():
		var code: int = text.unicode_at(index)
		if code == HoverTooltip.WORD_JOINER.unicode_at(0):
			continue
		if code < 0xAC00 or code > 0xD7A3:
			previous = -1
			continue
		if previous >= 0 and _text_line(label, previous) != _text_line(label, index):
			return true
		previous = index
	return false


func _text_line(label: Control, index: int) -> int:
	if label is RichTextLabel:
		return (label as RichTextLabel).get_character_line(index)
	return roundi((label as Label).get_character_bounds(index).position.y)


func _panel_is(panel: Control, variation: String) -> bool:
	var expected: StyleBoxTexture = _theme().get_stylebox("panel", variation) as StyleBoxTexture
	var actual: StyleBoxTexture = panel.get_theme_stylebox("panel") as StyleBoxTexture
	return expected != null and actual != null and actual.texture == expected.texture \
		and actual.modulate_color.is_equal_approx(expected.modulate_color) and actual.draw_center == expected.draw_center


func _theme() -> Theme:
	return load(THEME_PATH) as Theme


## #1003: 맵 위 HP 막대·발밑 마름모는 초상 띠와 같은 편 색이다. #1014부터 아군 그림도 밝히지 않고 원본 색으로 그린다.
func _check_team_colors(battle: Node) -> void:
	_check(FramePixels.ring(UiFrames.box("portrait_ally")) == CombatUnit.TEAM_ALLY_COLOR
		and FramePixels.ring(UiFrames.box("portrait_enemy")) == CombatUnit.TEAM_ENEMY_COLOR, "초상 띠와 맵 편 색이 같음")
	var seen: Dictionary[bool, bool] = {}
	for unit: CombatUnit in battle.get("units"):
		seen[unit.is_ally] = true
		_check(unit.get_team_color() == (CombatUnit.TEAM_ALLY_COLOR if unit.is_ally else CombatUnit.TEAM_ENEMY_COLOR),
			"편 색: %s" % unit.get_display_name())
		var sprite: AnimatedSprite2D = unit.get_node("Sprite") as AnimatedSprite2D
		var material: ShaderMaterial = sprite.material as ShaderMaterial
		var value: Variant = material.get_shader_parameter("lift") if material != null else -1.0
		var lift: float = 0.0 if value == null else float(value)
		_check(is_zero_approx(lift), "아군·적 모두 원본 색(lift 0): %s lift=%s" % [
			unit.get_display_name(), lift])
		var silhouette: Sprite2D = unit.get("_silhouette")
		if not unit.is_selected and not unit.is_previewed:
			var edge: Variant = (silhouette.material as ShaderMaterial).get_shader_parameter("outline_color")
			_check(edge == unit.get_team_color(), "가림 실루엣 테두리도 편 색: %s %s" % [unit.get_display_name(), edge])
	_check(seen.has(true) and seen.has(false), "아군·적이 모두 있는 전투에서 편 색 검사")


## seam C·D: 패널은 HudPanel, HP 바는 초록, 스킬 버튼 포커스 테두리는 #E5A952.
func _check_hud_theme(hud: Control) -> void:
	_check_font_audit(hud, "전투 HUD")
	for path: String in ["TopLeftBadge", "UnitDetails/UnitPanel"]:
		_check(_panel_is(hud.get_node(path), "HudPanel"), "HudPanel 배경: %s" % path)
	var log_face: StyleBoxFlat = (hud.get_node("CombatLog") as Control).get_theme_stylebox("panel") as StyleBoxFlat
	_check(log_face.bg_color.a > 0.8 and log_face.corner_radius_top_left == 0, "전투 기록은 각진 어두운 판")
	var dock_body: PanelContainer = hud.get("_dock_body") as PanelContainer
	_check(dock_body != null and FramePixels.face(dock_body.get_theme_stylebox("panel")) == Color.html("161a22"),
		"1줄 스킬 독 본체는 석재 배경")
	var order_panel: PanelContainer = hud.get_node("OrderScroll/OrderBar").get_child(0) as PanelContainer
	_check(order_panel != null and _panel_is(order_panel, "HudPanel"), "순서 묶음 패널은 HudPanel")
	var bar: ProgressBar = hud.get("health_bar")
	_check(FramePixels.face(bar.get_theme_stylebox("fill")) == CombatUnit.HEAL_COLOR, "HP 바 채움은 초록(HEAL_COLOR)")
	_check(FramePixels.face(bar.get_theme_stylebox("background")) == Color.html("10131a"), "HP 바 바탕은 어두운 홈")
	_check(bar.size.y == 5.0 and bar.get_theme_stylebox("fill").get_minimum_size().y <= 5.0, "HP 바는 5 논리 px")
	var checked: int = 0
	for button: Button in (hud.get("_actions") as Dictionary).values():
		if not button.has_theme_stylebox_override("focus"):
			continue
		checked += 1
		_check(FramePixels.edge(button.get_theme_stylebox("focus")).is_equal_approx(CombatTurnHud.FOCUS_COLOR),
			"스킬 포커스 테두리 #E5A952")
	_check(checked > 0, "포커스 테두리를 확인한 스킬 버튼이 있음")
	var end_style: StyleBox = (hud.get("end_button") as Button).get_theme_stylebox("normal")
	_check(end_style is StyleBoxTexture, "턴 종료 버튼은 StyleBoxTexture")


## seam B: 보이는 글자 컨트롤은 라벨 변형의 글꼴과 크기를 쓰고, 변형이 없으면 Galmuri11 12이거나 허용 예외다.
func _check_font_audit(screen: Control, screen_name: String) -> void:
	var texts: Array[Control] = []
	_collect_text(screen, texts)
	for control: Control in texts:
		var font: Font = control.get_theme_font("normal_font" if control is RichTextLabel else "font")
		# 스킬 칸의 단축키와 남은 횟수만 도트 숫자 그림을 글꼴로 쓴다.
		var digits: bool = font == CombatTurnHud.SLOT_DIGITS and screen.has_node("Skills") \
			and screen.get_node("Skills").is_ancestor_of(control)
		var look: Array = LABEL_LOOKS.get(control.theme_type_variation, [FONT_PATH, 12])
		_check(font != null and (digits or font.resource_path == look[0]),
			"%s: 종류에 맞는 글꼴: %s (%s)" % [screen_name, _node_path(screen, control), _snippet(control)])
		var size: int = control.get_theme_font_size("normal_font_size" if control is RichTextLabel else "font_size")
		var exempt: bool = control.name == "StartBattle" \
			or screen.has_node("Skills") and screen.get_node("Skills").is_ancestor_of(control)
		if not exempt:
			_check(size == look[1], "%s: 글자 크기 %d: %s (%s) %d" % [
				screen_name, look[1], _node_path(screen, control), _snippet(control), size])


## 상점(#1166). 글이 가장 많은 때, 곧 가방이 가득 차고 보상이 많고 이름과 효과가 긴 물건을 고른 때를 두 언어로 본다.
func _check_shop(battle: Node, loot: CombatLoot) -> void:
	var kept: Array[Dictionary] = loot.bag.duplicate(true)
	var locale: String = TranslationServer.get_locale()
	var progress: CombatActProgress = battle.get("progress")
	var pending: Array[Dictionary] = progress.rewards.duplicate(true)
	loot.bag.clear()
	for id: String in ["ninth_life", "nolbu_granary", "groundwater_guide"]:
		loot.bag.append(loot.make_item(id, {"attack_bonus": 1, "damage_bonus": 1, "defense_bonus": 1, "max_hit_points": 2, "groundwater_cap": 2}))
	while loot.bag.size() < loot.bag_limit():
		loot.bag.append(loot.make_item("oil_bottle", {}, 2))
	while progress.rewards.size() < 10:
		progress.rewards.append(loot.make_item("healing_potion"))
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		battle.call("_open_hub", "shop")
		var shop: ShopScreen = battle.get("hub_screen")
		_check(shop.theme == _theme() and shop.leave_button.theme_type_variation == &"AccentButton", "상점도 공용 테마와 강조 버튼")
		# 진열은 무작위로 뽑으므로 네 칸을 모두 정한다(#1183).
		shop.shop.stock.assign([loot.make_item("shortbow", {"attack_bonus": 1, "damage_bonus": 1}),
			loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 2}),
			loot.make_item("honor_recovery", {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 6}), loot.make_item("oil_bottle")])
		var worn: Dictionary = shop.rules.party[0].weapon
		shop.rules.party[0].weapon = loot.make_item("honor_recovery", {"attack_bonus": 1, "damage_bonus": 1, "heal_die": 6})
		for cell: String in ["", "Stock0", "Stock2", "Stock3", "Bag0", "Bag1", "Bag2", "Worn_weapon_0", "Haggle1", "dealt"]:
			if cell == "dealt":
				shop.shop.deal = ShopRules.APPRAISE
				shop.shop.deal_ally = 1
				shop.shop.deal_face = 1
			else:
				shop.choose(cell)
			shop.refresh()
			for size: Vector2i in TEXT_WINDOWS:
				root.size = size
				await process_frame
				await process_frame
				_audit_text(shop, size, "%s 상점 %s" % [language, cell])
				_check(Rect2(Vector2.ZERO, shop.size).encloses(shop.leave_button.get_global_rect()) and shop.body.get_global_rect().end.x <= shop.size.x,
					"%s %s 상점 %s: 나가기와 본문이 화면 안" % [size, language, cell])
		shop.rules.party[0].weapon = worn
		await _check_shop_uniques(shop, loot, language)
		battle.call("_leave_hub")
		(battle.get("preparation") as CombatPreparation).hide()
	TranslationServer.set_locale(locale)
	loot.bag.assign(kept)
	progress.rewards.assign(pending)


## 유니크 칸(#1169, #1183): 어느 유니크든 이름·수치·값이 진열 칸 안에 들고, 고르면 견준 값과 효과가 스크롤 없이 다 보이며, 메뉴와 나가기 버튼을 밀어내지 않는다.
## 설명은 견줄 캐릭터와 지금 장비, 살 수 없는 이유에 따라 길어지므로 파티와 이유를 모두 바꿔 본다. 지금 장비는 재련해서 수치가 가장 긴 것이다(#1189).
func _check_shop_uniques(shop: ShopScreen, loot: CombatLoot, language: String) -> void:
	root.size = TEXT_WINDOWS[0]
	shop.shop.deal = ""
	var party: Array[CombatUnit] = shop.rules.party
	var bag: Array[Dictionary] = loot.bag.duplicate()
	var gold: int = loot.gold
	var allies: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER, CombatUnit.Kind.MAGE]:
		var unit: CombatUnit = CombatUnit.new_ally(kind)
		for id: String in loot.item_ids("weapon") + loot.item_ids("armor"):
			if not loot.is_unique(id) and loot.suits(unit, id):
				unit.set(loot.definition(id)["kind"], HubItems.refined(loot, id))
		allies.append(unit)
	for left_out: CombatUnit in allies:
		shop.rules.party = allies.filter(func(unit: CombatUnit) -> bool: return unit != left_out)
		for blocker: String in ["", "bag", "gold"]:
			loot.bag.assign(bag if blocker == "bag" else [])
			loot.gold = 0 if blocker == "gold" else 999
			for id: String in loot.item_ids().filter(loot.is_unique) + [""]:
				shop.shop.stock[2] = HubItems.best(loot, id) if not id.is_empty() else {}
				shop.selected = ""
				shop.refresh()
				shop.choose("Stock2" if not id.is_empty() else "")
				await process_frame
				await process_frame
				_check_shop_fit(shop, "%s 상점, %s 없는 파티, 막는 이유 '%s', %s" % [language, left_out.get_short_name(), blocker, id])
	# 거꾸로, 견준 값이 가장 긴 유니크를 낀 채 일반 무기를 골라도 똑같이 길다.
	allies[0].weapon = HubItems.refined(loot, "honor_recovery")
	shop.rules.party = [allies[0], allies[1]] as Array[CombatUnit]
	loot.bag.assign(bag)
	shop.shop.stock[0] = HubItems.best(loot, "trial_weapon")
	shop.refresh()
	shop.choose("Stock0")
	await process_frame
	await process_frame
	_check_shop_fit(shop, "%s 상점, 가방이 가득 찬 채 명예 회복을 끼고 철검" % language)
	# 방어구에서는 수치가 셋인 고사리 갑주를 수치 없는 아홉 번째 목숨으로 바꿀 때 견준 값이 가장 길다.
	allies[0].armor = HubItems.refined(loot, "bracken_armor")
	shop.shop.stock[2] = HubItems.best(loot, "ninth_life")
	for partner: CombatUnit in [allies[1], allies[2]]:
		shop.rules.party = [allies[0], partner] as Array[CombatUnit]
		shop.refresh()
		shop.choose("Stock2")
		await process_frame
		await process_frame
		_check_shop_fit(shop, "%s 상점, %s 함께 고사리 갑주를 끼고 아홉 번째 목숨" % [language, partner.get_short_name()])
	# 팔려고 고른 장비는 강화까지 수치마다 적는다(#1189).
	for id: String in loot.item_ids("weapon") + loot.item_ids("armor"):
		loot.bag.assign([HubItems.refined(loot, id)])
		shop.selected = ""
		shop.refresh()
		shop.choose("Bag0")
		await process_frame
		await process_frame
		_check_shop_fit(shop, "%s 상점, 재련한 %s 팔기" % [language, id])
	# 장착한 장비도 잃는 수치까지 모두 보인다.
	for id: String in loot.item_ids("weapon") + loot.item_ids("armor"):
		var kind: String = loot.definition(id)["kind"]
		allies[0].set(kind, HubItems.refined(loot, id))
		shop.rules.party = [allies[0], allies[1]] as Array[CombatUnit]
		shop.selected = ""
		shop.refresh()
		shop.choose("Worn_%s_0" % kind)
		await process_frame
		await process_frame
		_check_shop_fit(shop, "%s 상점, 장착한 %s 팔기" % [language, id])
	shop.rules.party = party
	loot.bag.assign(bag)
	loot.gold = gold
	for unit: CombatUnit in allies:
		unit.free()


func _check_shop_fit(shop: ShopScreen, when: String) -> void:
	for slot: int in range(shop.shop.stock.size()):
		var card: Button = shop.find_child("Stock%d" % slot, true, false) as Button
		var column: Control = card.get_child(card.get_child_count() - 1) as Control
		_check(Rect2(Vector2.ZERO, card.size).encloses(Rect2(column.position, column.size)),
			"%s: %d번 칸의 내용이 칸 안: %s, 칸 %s" % [when, slot, column.get_rect(), card.size])
	var room: float = (shop.detail.get_parent() as Control).size.y
	_check(shop.detail.size.y <= room, "%s: 설명이 스크롤 없이 보임: %s/%s" % [when, shop.detail.size.y, room])
	for button: Button in [shop.menu_button, shop.leave_button]:
		_check(Rect2(Vector2.ZERO, shop.size).encloses(button.get_global_rect()),
			"%s: %s 버튼이 화면 안: %s" % [when, button.name, button.get_global_rect()])


func _check_discard_dialog(preparation: CombatPreparation, loot: CombatLoot) -> void:
	var kept: Array[Dictionary] = loot.bag.duplicate()
	loot.bag.clear()
	for id: String in loot.item_ids():
		if loot.definition(id).get("unique", false):
			loot.bag.append(loot.make_item(id))
	_check(loot.bag.size() >= 9, "유니크 전부로 확인: %d개" % loot.bag.size())
	for language: String in ["ko", "en"]:
		TranslationServer.set_locale(language)
		for index: int in range(loot.bag.size()):
			preparation.request_discard(index)
			await process_frame
			await process_frame
			var dialog: ConfirmationDialog = preparation.discard_dialog
			var text: Label = preparation.confirmation_text
			var item: String = "%s %s" % [language, loot.bag[index]["id"]]
			_check(dialog.visible and preparation.get_viewport_rect().encloses(Rect2(dialog.position, dialog.size)),
				"긴 유니크 설명도 버리기 확인 창이 화면 안: %s %s" % [item, Rect2(dialog.position, dialog.size)])
			_check(text.get_line_count() == text.get_visible_line_count() and not _splits_word(text),
				"버리기 확인 창의 글이 모두 보이고 단어 중간에서 줄을 바꾸지 않음: %s" % item)
			dialog.get_cancel_button().pressed.emit()
			await process_frame
	TranslationServer.set_locale("ko")
	loot.bag.assign(kept)


func _check_prep_focus(preparation: CombatPreparation) -> void:
	var cell: Button = preparation.find_child("Weapon0", true, false) as Button
	_check(cell != null, "정비 무기 칸")
	if cell != null:
		_check(FramePixels.edge(cell.get_theme_stylebox("focus")).is_equal_approx(Color.html("e5a952")),
			"정비 칸 포커스 테두리 #E5A952")
	_check(preparation.continue_button.get_theme_stylebox("focus") == _theme().get_stylebox("focus", "Button"),
		"정비 일반 버튼은 테마 포커스")
	_check(preparation.continue_button.theme_type_variation == &"AccentButton",
		"정비 진행 버튼은 AccentButton")
	_check(preparation.find_child("RunTrack", true, false) == preparation.run_track and preparation.run_track.cells().size() == 9,
		"정비 헤더에 3막 전체의 스테이지 칸: %d" % preparation.run_track.cells().size())


## #964: 화면 네 모서리의 대상, 화면보다 넓고 높은 설명, place가 화면 밖을 돌려줘도 설명은 부모 안에 있고
## 최대 폭·높이를 넘지 않는다. 줄은 어절 사이에서만 나눈다. "…"로 줄인 글자만 전체 글을 띄운다.
func _check_tooltip_bounds(theme: Theme) -> void:
	# #986: 어절을 잇는 폭 0 글자는 BBCode 태그 안과 [img] 경로 안에 끼우지 않는다. 태그 안의 공백은 줄의 마지막 공백이 아니다.
	var joiner: String = HoverTooltip.WORD_JOINER
	var kept: Dictionary[String, Array] = {
		"[url=가 나]다라 마바[/url] [img=12x12]res://아 이.png[/img]사": ["[url=가 나]", "res://아 이.png"],
		"가 나[font s=1]다[/font]": ["[font s=1]"],
	}
	for text: String in kept:
		var joined: String = HoverTooltip.join_words(text)
		var intact: bool = joiner in joined and joined.replace(joiner, "") == text
		for part: String in kept[text]:
			intact = intact and part in joined
		_check(intact, "태그 안에는 폭 0 글자 없음: " + joined.uri_encode())
	_check(HoverTooltip.join_words("가 나[font s=1]다[/font]").begins_with("가 " + joiner),
		"태그 안 공백을 빼고 줄의 마지막 공백 뒤를 잇는다")
	# 짝 없는 괄호가 든 글도 어절을 잇고, 보이는 글은 그대로다(#986).
	var stray: RichTextLabel = RichTextLabel.new()
	stray.bbcode_enabled = true
	stray.text = HoverTooltip.join_words(CombatActionRules.colorize("공격 [반응]] 가운데 [나"))
	_check(stray.get_parsed_text().replace(joiner, "") == "공격 [반응]] 가운데 [나"
		and ("반%s응" % joiner) in stray.get_parsed_text() and ("가%s운%s데" % [joiner, joiner]) in stray.get_parsed_text(),
		"짝 없는 괄호가 있어도 어절 안에서 줄을 나누지 않음: " + stray.get_parsed_text().uri_encode())
	stray.free()
	for window: Vector2i in TEXT_WINDOWS:
		root.size = window
		var screen: Control = Control.new()
		screen.theme = theme
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(screen)
		var tooltip: HoverTooltip = HoverTooltip.new()
		screen.add_child(tooltip)
		var target: Button = HoverTooltip.HoverButton.new()
		screen.add_child(target)
		target.size = Vector2(36, 36)
		tooltip.attach(target)
		await process_frame
		var bounds: Rect2 = screen.get_global_rect().grow(-4)
		var wide: String = " ".join(_repeat("판정 없이 밀림을 확인합니다.", 12))
		var texts: Dictionary = {"짧은 설명": "확인", "넓은 설명": wide, "넓고 높은 설명": "\n".join(_repeat(wide, 20))}
		var places: Dictionary = {"기본 자리": Callable(), "화면 밖 자리": func(_t: Control, _s: Vector2) -> Vector2: return Vector2(-900, 900)}
		for place: String in places:
			tooltip.place = places[place]
			for text: String in texts:
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
					var label: String = "%s %s %s %s" % [window, place, text, corner]
					target.position = bounds.position + (bounds.size - target.size) * corner
					target.tooltip_text = texts[text]
					target.mouse_entered.emit()
					tooltip.call("_update")
					await process_frame
					tooltip.call("_update")
					var rect: Rect2 = tooltip.get_global_rect()
					_check(tooltip.visible and bounds.encloses(rect), "%s: 설명이 화면 안 %s / %s" % [label, rect, bounds])
					_check(rect.size.x <= HoverTooltip.MAX_WIDTH and rect.size.y <= HoverTooltip.MAX_HEIGHT,
						"%s: 설명이 최대 폭·높이 안 %s" % [label, rect.size])
					_check(_breaks_between_words(tooltip.get("_label") as RichTextLabel), "%s: 어절 사이에서만 줄바꿈" % label)
					target.mouse_exited.emit()
		# #986: 최대 높이를 넘는 설명은 대상 위에서 휠로 움직이고, 다시 호버하면 처음부터 보인다.
		target.position = bounds.get_center()
		target.tooltip_text = texts["넓고 높은 설명"]
		target.mouse_entered.emit()
		tooltip.call("_update")
		await process_frame
		var bar: VScrollBar = (tooltip.get("_label") as RichTextLabel).get_v_scroll_bar()
		var wheel: InputEventMouseButton = InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		# 대상 밖(포커스로 띄운 설명 등)의 휠은 받지 않고 지도 확대·로그에 넘긴다.
		wheel.position = target.get_global_transform_with_canvas() * (target.size + Vector2(8.0, 8.0))
		root.push_input(wheel, true)
		_check(bar.value == 0.0, "%s: 대상 밖 휠은 설명이 받지 않음" % window)
		wheel.position = target.get_global_transform_with_canvas() * (target.size / 2.0)
		root.push_input(wheel, true)
		_check(tooltip.visible and bar.value > 0.0, "%s: 넘친 설명은 휠로 스크롤: %s / %s" % [window, bar.value, bar.max_value])
		# 트랙패드 두 손가락도 같다. 1px보다 작은 이동도 모아서 움직인다.
		bar.value = 0.0
		var pan: InputEventPanGesture = InputEventPanGesture.new()
		pan.delta = Vector2(0.0, 0.25)
		pan.position = target.get_global_transform_with_canvas() * (target.size + Vector2(8.0, 8.0))
		root.push_input(pan, true)
		_check(bar.value == 0.0, "%s: 대상 밖 두 손가락 이동은 설명이 받지 않음" % window)
		pan.position = wheel.position
		for step: int in range(40):
			root.push_input(pan, true)
		_check(absf(bar.value - 10.0) <= 1.0, "%s: 넘친 설명은 두 손가락으로 같은 거리만큼 스크롤: %s" % [window, bar.value])
		target.mouse_exited.emit()
		target.mouse_entered.emit()
		_check(bar.value == 0.0, "%s: 다시 호버하면 설명 처음부터" % window)
		target.mouse_exited.emit()
		# #964 관찰: 스킬 설명 끝 어절이 혼자 다음 줄로 넘어갔다("확/인"). 마지막 두 어절은 함께 넘어간다.
		target.tooltip_text = "지금 사용 불가: 사거리 또는 대상 조건을 확인"
		target.mouse_entered.emit()
		tooltip.call("_update")
		var orphan: RichTextLabel = tooltip.get("_label") as RichTextLabel
		var last: Vector2i = orphan.get_line_range(orphan.get_line_count() - 1)
		_check(orphan.get_line_count() > 1 and " " in orphan.get_parsed_text().substr(last.x, last.y - last.x).strip_edges(),
			"%s: 줄바꿈한 설명의 마지막 줄은 두 어절 이상: %s" % [window, orphan.get_parsed_text()])
		target.mouse_exited.emit()
		var name_label: Label = Label.new()
		name_label.text = "아주 긴 이름의 유닛"
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		screen.add_child(name_label)
		name_label.size.x = 40.0
		tooltip.place = Callable()
		tooltip.attach(name_label)
		name_label.mouse_entered.emit()
		tooltip.call("_update")
		_check(name_label.mouse_filter == Control.MOUSE_FILTER_PASS and name_label.tooltip_text.is_empty() and tooltip.visible
			and tooltip.shown_text() == name_label.text,
			"%s: \"…\"로 줄인 이름은 호버에 전체 이름을 보이고 엔진 기본 툴팁은 쓰지 않음" % window)
		name_label.mouse_exited.emit()
		name_label.size.x = 200.0
		name_label.mouse_entered.emit()
		tooltip.call("_update")
		_check(not tooltip.visible, "%s: 줄이지 않은 이름은 호버 설명 없음" % window)
		screen.free()


func _repeat(text: String, count: int) -> PackedStringArray:
	var parts: PackedStringArray = []
	for index: int in range(count):
		parts.append(text)
	return parts


# 자동 줄바꿈한 줄의 앞 글자가 공백이나 줄바꿈 바로 뒤에 있다(한글 어절 가운데서 나누지 않음).
func _breaks_between_words(label: RichTextLabel) -> bool:
	var text: String = label.get_parsed_text()
	for line: int in range(1, label.get_line_count()):
		var start: int = label.get_line_range(line).x
		if not text[start - 1] in [" ", "\n"]:
			push_error("%d번째 줄이 어절 가운데서 시작: %s|%s" % [line + 1, text.substr(maxi(start - 6, 0), 6), text.substr(start, 6)])
			return false
	return true


## seam E: 호버 설명과 결과 창에서도 글자가 잘리거나 겹치지 않는다.
func _check_tooltip_and_result(hud: Control, battle: Node) -> void:
	var buttons: Array = (hud.get("_actions") as Dictionary).values()
	var target: Button = null
	for button: Button in buttons:
		if button.is_visible_in_tree() and not button.tooltip_text.is_empty():
			target = button
			break
	_check(target != null, "호버 설명을 띄울 스킬 버튼")
	if target != null:
		target.grab_focus()
		await create_timer(0.7).timeout
		var tooltip: HoverTooltip = hud.get("_tooltip") as HoverTooltip
		_check(tooltip.visible, "호버 설명이 보임")
		_check(_panel_is(tooltip, "HudPanel"), "호버 설명 패널은 HudPanel")
		for size: Vector2i in TEXT_WINDOWS:
			root.size = size
			await process_frame
			await process_frame
			var texts: Array[Control] = []
			_collect_text(tooltip, texts)
			_check(texts.size() > 1, "%s 스킬 설명 창 글자 컨트롤" % size)
			for control: Control in texts:
				var reason: String = _clip_reason(control, _drawn_text_rect(control))
				_check(reason.is_empty(), "%s 호버 설명: 글자가 잘리지 않음 %s" % [size, reason])
				# 이름은 15, `자세히`는 10, 키 표시는 8이고 나머지는 12다.
				var is_label: bool = control is Label
				var font: Font = control.get_theme_font("font" if is_label else "normal_font")
				var font_size: int = control.get_theme_font_size("font_size" if is_label else "normal_font_size")
				var look: Array = LABEL_LOOKS.get(control.theme_type_variation, [FONT_PATH, 12])
				var is_name: bool = is_label and (control as Label).text in CombatActionRules.NAMES.values()
				_check(is_name == (control.theme_type_variation == &"HeadingLabel"), "호버 설명의 이름만 큰 글자: " + _snippet(control))
				var expected: int = 8 if is_label and (control as Label).text == CombatSkillCard.TOGGLE_KEY_LABEL else look[1]
				_check(font.resource_path == look[0] and font_size == expected,
					"호버 설명의 글꼴과 크기 %d: %s %d" % [expected, font.resource_path, font_size])
		target.release_focus()
	await _check_result_window(hud)


## #1083: 결과 창은 세 결과를 문장·글자 색·테두리로 구분하고, 어두운 막이 HUD 전체를 덮는다.
func _check_result_window(hud: Control) -> void:
	var result: Control = hud.get_node("Result")
	var panel: PanelContainer = result.get_node("Panel")
	var emblem: TextureRect = result.get_node("Emblem")
	var button: Button = hud.get("result_button")
	var emblems: Dictionary[String, bool] = {}
	var colors: Dictionary[Color, bool] = {}
	for outcome: Array in [["승리", true, false, "victory", "accent_panel"], ["패배", false, false, "defeat", "defeat_panel"],
			["3막 졸업", true, true, "graduated", "accent_panel"]]:
		hud.call("show_result", outcome[1], outcome[2])
		var title: Label = hud.get("result_label")
		_check(title.text == outcome[0] and emblem.texture.resource_path.get_file() == outcome[3] + ".png"
			and (result.get_node("Glow") as TextureRect).texture.resource_path.get_file() == outcome[3] + "_glow.png",
			"결과 창 글자와 문장: %s" % outcome[0])
		_check((panel.get_theme_stylebox("panel") as StyleBoxTexture).texture.resource_path.get_file() == outcome[4] + ".png",
			"결과 창 테두리: %s" % outcome[0])
		var where: String = (hud.get("progress_label") as Label).text + ("" if outcome[1] else " · 1라운드")
		_check((result.get_node("Panel/Contents/Stage") as Label).text == where
			and not (hud.get("progress_label") as Label).text.is_empty(), "결과 창에 막과 스테이지 표시: %s" % outcome[0])
		_check((result.get_node("Panel/Contents/Note") as Label).visible == (outcome[0] == "패배"), "패배에만 다음에 어떻게 되는지 알림: %s" % outcome[0])
		emblems[emblem.texture.resource_path] = true
		colors[title.get_theme_color("font_color")] = true
		for size: Vector2i in TEXT_WINDOWS:
			root.size = size
			await process_frame
			await process_frame
			_audit_text(result, size, "결과 창 " + outcome[0])
			_check(panel.size == Vector2(200, 128 if outcome[0] == "패배" else 112), "까닭과 얻은 것이 없으면 결과 창 크기가 그대로: %s %s" % [outcome[0], panel.size])
			var frame: Rect2 = panel.get_global_rect()
			var art: Rect2 = emblem.get_global_rect()
			_check(is_equal_approx(frame.get_center().x, art.get_center().x)
				and is_equal_approx(frame.get_center().x, button.get_global_rect().get_center().x)
				and art.end.y <= title.get_global_rect().position.y + 1.0 and frame.encloses(button.get_global_rect()),
				"%s 결과 창 %s: 문장·버튼이 창 가운데에 있고 글자와 겹치지 않음" % [size, outcome[0]])
	_check(emblems.size() == 3 and colors.size() == 3, "세 결과의 문장이 모두 다르고 글자 색도 모두 다름")
	_check_font_audit(result, "결과 창")
	_check(result.get_global_rect().encloses(hud.get_global_rect()) and result.get_index() == hud.get_child_count() - 1,
		"어두운 막이 HUD 전체를 덮고 맨 위에 있음")
	for sibling: Node in hud.get_children():
		if sibling is Control and sibling != result and (sibling as Control).visible:
			_check((sibling as Control).z_index <= result.z_index, "결과 창보다 위에 그리는 HUD 없음: " + sibling.name)
	hud.call("hide_result")


## 전투 HUD 문구가 시드에 따라 바뀌지 않게 아군 턴으로 맞춘다.
func _force_ally_turn(battle: Node) -> void:
	var turns: CombatTurns = battle.get("turns")
	var units: Array[CombatUnit] = []
	units.assign(battle.get("units"))
	var dice: CombatDice = CombatDice.new()
	var guard: int = 0
	# RandomNumberGenerator는 생성 시 시각으로 시드된다. 검사 수가 실행마다 흔들리지 않게 1부터 고정한다.
	while (turns.current_unit == null or not turns.current_unit.is_ally) and guard < 30:
		guard += 1
		dice.seed = guard
		turns.start(units, dice)
	_check(turns.current_unit != null and turns.current_unit.is_ally, "전투 HUD 검사는 아군 턴")


func _audit_text(screen: Control, size: Vector2i, screen_name: String) -> void:
	_hide_tooltips(screen)
	var texts: Array[Control] = []
	_collect_text(screen, texts)
	_check(texts.size() >= 2, "%s %s: 글자 컨트롤 %d개를 검사" % [size, screen_name, texts.size()])
	var drawn: Array[Rect2] = []
	for control: Control in texts:
		var rect: Rect2 = _drawn_text_rect(control)
		var reason: String = _clip_reason(control, rect)
		_check(reason.is_empty(), "%s %s: 글자가 잘리지 않음: %s (%s) %s" % [
			size, screen_name, _node_path(screen, control), _snippet(control), reason])
		if (control is Label or control is RichTextLabel) and control.get("autowrap_mode") != TextServer.AUTOWRAP_OFF:
			_check(not _splits_word(control), "%s %s: 단어 중간에서 줄을 바꾸지 않음: %s (%s)" % [
				size, screen_name, _node_path(screen, control), _snippet(control)])
		drawn.append(rect)
	for index: int in range(texts.size()):
		for other: int in range(index + 1, texts.size()):
			if _nested(texts[index], texts[other]):
				continue
			var left: Rect2 = _overlap_rect(texts[index], drawn[index], texts[other])
			var right: Rect2 = _overlap_rect(texts[other], drawn[other], texts[index])
			if left.size.x <= 1.0 or left.size.y <= 1.0 or right.size.x <= 1.0 or right.size.y <= 1.0:
				continue
			_check(not left.grow(-0.5).intersects(right.grow(-0.5)),
				"%s %s: 글자가 겹치지 않음: %s (%s) / %s (%s)" % [
					size, screen_name, _node_path(screen, texts[index]), _snippet(texts[index]),
					_node_path(screen, texts[other]), _snippet(texts[other])])


func _hide_tooltips(node: Node) -> void:
	if node is HoverTooltip:
		(node as HoverTooltip).hide()
	for child: Node in node.get_children():
		_hide_tooltips(child)


func _collect_text(node: Node, into: Array[Control]) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	# 아직 열지 않은 Window(정비 확인 창 등)의 글자는 화면에 없다.
	if node is Window and node != root:
		return
	if (node is Label or node is RichTextLabel or node is BaseButton) and not _control_text(node as Control).is_empty():
		into.append(node as Control)
	for child: Node in node.get_children():
		_collect_text(child, into)


func _control_text(control: Control) -> String:
	var text: String = ""
	if control is RichTextLabel:
		text = (control as RichTextLabel).get_parsed_text()
	elif control is Label:
		text = (control as Label).text
	elif control is BaseButton:
		text = (control as BaseButton).text
	return text.strip_edges()


func _snippet(control: Control) -> String:
	var text: String = _control_text(control).replace("\n", " ")
	if text.length() > 24:
		text = text.left(24) + "…"
	return text


func _node_path(screen: Node, control: Node) -> String:
	return str(screen.get_path_to(control))


func _nested(a: Node, b: Node) -> bool:
	return a.is_ancestor_of(b) or b.is_ancestor_of(a)


## 스크롤 밖 글자는 접힌 내용이다. 스크롤 경계 너머의 컨트롤과 비교할 때만 보이는 부분으로 자른다.
func _overlap_rect(control: Control, drawn: Rect2, other: Control) -> Rect2:
	var scroll: ScrollContainer = _scroll_of(control)
	if scroll != null and scroll == _scroll_of(other):
		return drawn
	return _clip_to_scroll(control, drawn)


func _clip_to_scroll(control: Control, drawn: Rect2) -> Rect2:
	var rect: Rect2 = drawn
	var node: Node = control.get_parent()
	while node != null:
		if node is ScrollContainer:
			rect = rect.intersection((node as Control).get_global_rect())
		node = node.get_parent()
	return rect


func _scroll_of(control: Node) -> ScrollContainer:
	var node: Node = control.get_parent()
	while node != null:
		if node is ScrollContainer:
			return node as ScrollContainer
		node = node.get_parent()
	return null


## 실제로 칠해지는 글자 사각형. 칸이 글자보다 넓으면 여백은 겹침이 아니다.
## clip_text가 꺼진 한 줄 라벨은 칸 너비 밖으로 그린다.
func _drawn_text_rect(control: Control) -> Rect2:
	var rect: Rect2 = control.get_global_rect()
	if not control is Label:
		return rect
	var label: Label = control as Label
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	if font == null or label.text.is_empty() or rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return rect
	var width: float = 0.0
	var line_count: int = maxi(label.get_line_count(), 1)
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		for line: String in label.text.split("\n"):
			width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	else:
		width = minf(font.get_multiline_string_size(label.text, label.horizontal_alignment,
			rect.size.x, font_size).x, rect.size.x)
	var spacing: int = label.get_theme_constant("line_spacing")
	var height: float = font.get_height(font_size) * line_count + spacing * maxi(line_count - 1, 0)
	var glyph: Rect2 = Rect2(rect.position, Vector2(width, height))
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		glyph.position.x += (rect.size.x - width) * 0.5
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		glyph.position.x += rect.size.x - width
	if label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER:
		glyph.position.y += (rect.size.y - height) * 0.5
	elif label.vertical_alignment == VERTICAL_ALIGNMENT_BOTTOM:
		glyph.position.y += rect.size.y - height
	var clips: bool = label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING \
		or label.autowrap_mode != TextServer.AUTOWRAP_OFF
	if clips:
		glyph = glyph.intersection(rect)
	return glyph


## 비어 있으면 잘리지 않는다. 이유는 실패 메시지에 붙인다.
func _clip_reason(control: Control, drawn: Rect2) -> String:
	var screen: Rect2 = control.get_viewport_rect()
	var visible: Rect2 = _clip_to_scroll(control, drawn)
	if _scroll_of(control) == null and not screen.grow(1.0).encloses(drawn):
		return "화면 밖 %s" % drawn
	if _scroll_of(control) != null and visible.size.x <= 0.0 and visible.size.y <= 0.0 \
			and not screen.grow(1.0).encloses(drawn):
		return ""
	if control is Label:
		var label: Label = control as Label
		if label.get_line_count() > 0 and label.get_visible_line_count() < label.get_line_count():
			return "보이는 줄 %d / 전체 %d" % [label.get_visible_line_count(), label.get_line_count()]
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and (label.clip_text \
				or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			var font: Font = label.get_theme_font("font")
			var font_size: int = label.get_theme_font_size("font_size")
			if font != null and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
					> label.size.x + 1.0:
				return "가로로 잘림"
		if label.size.y <= 1.0 and label.get_line_count() > 0:
			return "높이가 0이라 글자가 안 보임"
	elif control is RichTextLabel:
		var rich: RichTextLabel = control as RichTextLabel
		if not rich.scroll_active and rich.get_content_height() > rich.size.y + 1.0:
			return "리치 텍스트 높이 %.0f > %.0f" % [rich.get_content_height(), rich.size.y]
	elif control is BaseButton:
		var minimum: Vector2 = control.get_combined_minimum_size()
		if control.size.x + 1.0 < minimum.x or control.size.y + 1.0 < minimum.y:
			return "버튼이 글자보다 작음 %s < %s" % [control.size, minimum]
		if control is Button and (control as Button).clip_text:
			var font: Font = control.get_theme_font("font")
			var font_size: int = control.get_theme_font_size("font_size")
			if font != null and font.get_string_size((control as Button).text, HORIZONTAL_ALIGNMENT_LEFT, -1,
					font_size).x > control.size.x + 1.0:
				return "버튼 글자 잘림"
	return ""


func _finish() -> void:
	print("UI theme: %d checks, %d failures;" % [checks, failures])
	quit(0 if failures == 0 else 1)
