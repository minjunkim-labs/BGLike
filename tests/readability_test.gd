extends SceneTree
## 화면 글자가 읽을 수 있는 크기와 명암인지, 메뉴를 키보드만으로 다닐 수 있는지 검사한다 (docs/design/pixel-art.md의 「읽기 기준」).
## 그림을 그리지 않고 테마 값과 프레임 PNG의 색으로 셈하므로 headless에서도 결과가 같다.

const FramePixels = preload("res://tests/frame_pixels.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
## Xbox 접근성 지침 101(PC): 1080p에서 글자 몸통이 18px 이상. 창이 작아져도 모니터의 픽셀은 그대로라 가장 작은 창에서도 이 값을 쓴다.
const MIN_BODY: float = 18.0
## Galmuri11의 한글 몸통 높이. 12px 격자에 11px로 그려져 있다.
const BODY_PER_SIZE: float = 11.0 / 12.0
## 가장 작은 창 1280×720은 논리 화면 640×360의 2배다 (docs/adr/0002-resolution.md).
const SMALLEST_SCALE: float = 2.0
## 지침 102: 보통 글자 4.5:1, 큰 글자(1080p에서 36px 이상)와 지금 쓸 수 없는 글자 3:1.
const TEXT_RATIO: float = 4.5
const RELAXED_RATIO: float = 3.0
const LARGE_FONT_SIZE: int = 24
## 지침 113: 포커스가 보여야 한다. 테두리와 화면 바탕의 명암비다.
const FOCUS_RATIO: float = 3.0
const LOCALES: Array[String] = ["ko", "en"]
## 글이 아닌 작은 기호. 크기를 재지 않는다. 단축키·횟수(도트 숫자)는 작은 창에서 12px이라 아직 기준에 못 미친다.
const SMALL_SYMBOLS: String = "0123456789×●▲◆★F"
## 판 없이 맵이나 어두운 막 위에 놓인 글자. 뒤의 색이 화면마다 달라 명암을 셈하지 않는다.
const NO_PANEL: Array[String] = ["Message", "Heading"]
## 단축키·횟수 글꼴은 그림에 외곽선이 찍혀 있다 (docs/design/pixel-art.md의 UI).
const DIGIT_OUTLINE: Color = Color("090b0e")
## 알고 있는 미달과 지금 값. 이보다 나빠지면 실패한다. 고치면 줄을 지우고, 새로 더하지 않는다.
const KNOWN_LOW: Dictionary[String, float] = {
	"Hotkey": 2.7,  # 적 턴에 어두워진 단축키
	"▲": 2.0,  # 쓸 수 없는 스킬의 보조 행동 기호
	"Concept": 2.9,  # 두 명을 고른 뒤 어두워진 나머지 카드의 소개
}

var directory: String = "user://tests/readability/%d" % OS.get_process_id()
var checks: int = 0
var failures: int = 0
var texts: int = 0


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
	GameSave.autosave = false
	root.size = Vector2i(1280, 720)
	_check_ratio()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		GameSettings.write("language", locale)
		await _check_menus(locale)
		await _check_battle(locale)
	_check(texts > 300, "잰 글자가 너무 적음: %d" % texts)
	print("Readability: %d checks, %d failures;" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 셈이 맞는지 답을 아는 값으로 먼저 본다.
func _check_ratio() -> void:
	_check(is_equal_approx(_ratio(Color.BLACK, Color.WHITE), 21.0), "검정과 흰색은 21:1")
	_check(is_equal_approx(_ratio(Color.RED, Color.RED), 1.0), "같은 색은 1:1")
	_check(absf(_ratio(Color("767676"), Color.WHITE) - 4.54) < 0.01, "#767676과 흰색은 4.54:1")


func _check_menus(locale: String) -> void:
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	current_scene = title
	await _settle()
	_audit(title.menu, locale + " 타이틀")
	await _check_keyboard(title.menu, locale + " 타이틀")
	title.show_settings(true)
	await _settle()
	_audit(title.settings, locale + " 설정")
	await _check_keyboard(title.settings, locale + " 설정")
	title.settings.close()
	title.show_help(true)
	for section: int in range(title.help.section_count()):
		title.help.show_section(section)
		await _settle()
		_audit(title.help, "%s 도움말 %d" % [locale, section])
	title.help.close()
	title.show_credits(true)
	await _settle()
	_audit(title.credits, locale + " 출처")
	title.show_credits(false)
	title.menu.hide()
	title.party_select.open()
	await _settle()
	_audit(title.party_select, locale + " 캐릭터 선택")
	await _check_keyboard(title.party_select, locale + " 캐릭터 선택")
	title.party_select.cards[0].button_pressed = true
	title.party_select.cards[1].button_pressed = true
	await _settle()
	# 더 고를 수 없는 카드의 글자는 쓸 수 없는 글자로 본다.
	for card: Button in title.party_select.cards:
		_audit(card, locale + " 캐릭터를 다 고름", not card.button_pressed)
	title.queue_free()
	await process_frame


func _check_battle(locale: String) -> void:
	seed(7)
	var game: Node = (load(TitleScreen.GAME_SCENE) as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var battle: Node = game.get_node("Battle")
	battle.set_process(false)
	await _settle()
	(battle.get("tutorial") as CombatTutorial).skip()
	battle.call("start_battle")
	await _settle()
	var units: Array[CombatUnit] = []
	units.assign(battle.get("units"))
	var party: Array[CombatUnit] = []
	party.assign(battle.get("party"))
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud")
	hud.add_log("Log")
	for lead: CombatUnit in party + [units[units.size() - 1]]:
		var order: Array[CombatUnit] = [lead]
		for unit: CombatUnit in units:
			if unit != lead:
				order.append(unit)
		ScriptedDice.arrange_turns(battle.get("turns"), units, order)
		battle.call("_update_turn_ui")
		hud.show_unit(lead)
		hud.set_stats_expanded(true)
		await _settle()
		_audit(hud, "%s 전투 %s" % [locale, lead.get_display_name()])
	hud.set_stats_expanded(false)
	for ally: CombatUnit in party:
		for skill: String in CombatActionRules.NAMES.keys() + CombatActionRules.PASSIVES:
			if not CombatActionRules.belongs_to(ally, skill):
				continue
			for expanded: bool in [false, true]:
				var frame: PanelContainer = PanelContainer.new()
				frame.theme = hud.theme
				frame.theme_type_variation = &"HudPanel"
				frame.add_child(CombatSkillCard.new(skill, ally, expanded, 220.0, "", units))
				hud.add_child(frame)
				await process_frame
				_audit(frame, "%s 스킬 설명 %s" % [locale, skill])
				frame.free()
	for outcome: Array in [[true, false], [false, false], [true, true]]:
		hud.show_outcome(outcome[0])
		hud.show_result(outcome[0], outcome[1])
		await _settle()
		_audit(hud.get_node("Result"), locale + " 결과")
	hud.hide_result()
	var preparation: CombatPreparation = battle.get("preparation")
	var loot: CombatLoot = battle.get("loot")
	var rewards: Array[Dictionary] = [loot.make_item(loot.item_ids("weapon")[0]), loot.make_item(loot.item_ids("potion")[0])]
	loot.bag.append(loot.make_item(loot.item_ids("potion")[0]))
	preparation.open_rewards(loot, party, rewards, false, false)
	await _settle()
	_audit(preparation, locale + " 정비")
	preparation.select_cell("reward", 0)
	await _settle()
	_audit(preparation, locale + " 정비 아이템")
	await _check_keyboard(preparation, locale + " 정비")
	preparation.hide()
	var pause_menu: PauseMenu = battle.get("pause_menu")
	pause_menu.open(true)
	await _settle()
	_audit(pause_menu.menu, locale + " 일시정지")
	await _check_keyboard(pause_menu.menu, locale + " 일시정지")
	pause_menu.close()
	game.queue_free()
	await process_frame


func _settle() -> void:
	await process_frame
	await process_frame


## top과 그 아래에 보이는 글자의 크기와 명암비를 잰다.
func _audit(top: Node, screen: String, unavailable: bool = false) -> void:
	for node: Node in [top] + top.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var text: String = _text_of(control).strip_edges()
		if text.is_empty():
			continue
		texts += 1
		var where: String = "%s %s '%s'" % [screen, control.name, text.left(20).replace("\n", " ")]
		var font_size: int = _font_size(control)
		if not _is_symbol(text):
			var body: float = font_size * BODY_PER_SIZE * SMALLEST_SCALE
			_check(body >= MIN_BODY, "%s: 1280×720 창에서 글자 몸통 %.0fpx < %.0fpx" % [where, body, MIN_BODY])
		var background: Color = _background(control)
		if background.a < 1.0:
			_check(String(control.name) in NO_PANEL, "%s: 글자 뒤에 불투명한 판이 있음" % where)
			continue
		var relaxed: bool = unavailable or font_size >= LARGE_FONT_SIZE or _is_unavailable(control)
		var needed: float = RELAXED_RATIO if relaxed else TEXT_RATIO
		if relaxed:
			needed = KNOWN_LOW.get(text if text in KNOWN_LOW else String(control.name), needed)
		for color: Color in _text_colors(control):
			var shown: Color = background.blend(color * _tint(control))
			var ratio: float = _ratio(shown, background)
			_check(ratio >= needed, "%s: 명암비 %.2f < %.1f (글자 #%s, 바탕 #%s)" % [where, ratio, needed,
				shown.to_html(false), background.to_html(false)])


func _text_of(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is RichTextLabel:
		return (control as RichTextLabel).get_parsed_text()
	if control is Button:
		return (control as Button).text
	if control is TabBar:
		return (control as TabBar).get_tab_title(0)
	return ""


func _font_size(control: Control) -> int:
	return control.get_theme_font_size("normal_font_size" if control is RichTextLabel else "font_size")


func _is_symbol(text: String) -> bool:
	return Array(text.split("")).all(func(letter: String) -> bool: return letter in SMALL_SYMBOLS)


## 쓸 수 없는 버튼과 그 안에 놓인 글자.
func _is_unavailable(control: Control) -> bool:
	var node: Node = control
	while node is Control:
		if node is BaseButton and (node as BaseButton).disabled:
			return true
		node = node.get_parent()
	return false


func _text_colors(control: Control) -> Array[Color]:
	if control is Label:
		return [control.get_theme_color("font_color")]
	if control is TabBar:
		return [control.get_theme_color("font_selected_color"), control.get_theme_color("font_unselected_color")]
	if control is Button:
		var button: Button = control as Button
		if button.disabled:
			return [button.get_theme_color("font_disabled_color")]
		return [button.get_theme_color("font_color"), button.get_theme_color("font_focus_color")]
	var colors: Array[Color] = [control.get_theme_color("default_color")]
	for found: RegExMatch in RegEx.create_from_string("\\[color=#([0-9a-fA-F]{6})\\]").search_all((control as RichTextLabel).text):
		colors.append(Color(found.get_string(1)))
	return colors


## control과 조상이 곱하는 색.
func _tint(control: CanvasItem) -> Color:
	var tint: Color = control.self_modulate
	var node: Node = control
	while node is CanvasItem:
		tint *= (node as CanvasItem).modulate
		node = node.get_parent()
	return tint


## 글자에 맞닿은 색. 외곽선이 있으면 외곽선이고, 없으면 뒤의 판을 불투명한 판이 나올 때까지 겹친 색이다.
## 끝까지 비쳐 보이면 알파가 1보다 작다.
func _background(control: Control) -> Color:
	if control is Label:
		if control.get_theme_font("font").resource_path.ends_with("slot_digits.png"):
			return DIGIT_OUTLINE
		if control.get_theme_constant("outline_size") > 0:
			return control.get_theme_color("font_outline_color")
	var layers: Array[Color] = []
	var node: Node = control
	while node is Control:
		var face: Color = _face(node as Control)
		if face.a > 0.0:
			layers.append(face * _tint(node as Control))
			if layers[-1].a >= 0.999:
				break
		node = node.get_parent()
	if layers.is_empty():
		return Color.TRANSPARENT
	var result: Color = layers.pop_back()
	while not layers.is_empty():
		result = result.blend(layers.pop_back())
	return result


func _face(control: Control) -> Color:
	if control is ColorRect:
		return (control as ColorRect).color
	var style: StyleBox = null
	if control is TabBar:
		style = control.get_theme_stylebox("tab_selected")
	elif control is Button and not (control as Button).flat:
		style = control.get_theme_stylebox("disabled" if (control as Button).disabled else "normal")
	elif control is PanelContainer or control is Panel:
		style = control.get_theme_stylebox("panel")
	elif control is Label:
		style = control.get_theme_stylebox("normal")
	if style is StyleBoxTexture and (style as StyleBoxTexture).texture != null and (style as StyleBoxTexture).draw_center:
		return FramePixels.face(style) * (style as StyleBoxTexture).modulate_color
	if style is StyleBoxFlat and (style as StyleBoxFlat).draw_center:
		return (style as StyleBoxFlat).bg_color
	return Color.TRANSPARENT


## 처음 포커스에서 방향키와 Tab만 눌러 켜진 버튼·슬라이더에 모두 닿고, 닿은 곳마다 포커스 테두리가 보이는지 검사한다.
func _check_keyboard(top: Control, screen: String) -> void:
	var first: Control = root.gui_get_focus_owner()
	_check(first != null and (top == first or top.is_ancestor_of(first)), screen + ": 열자마자 포커스가 있음")
	if first == null:
		return
	var reached: Array[Control] = [first]
	var next: int = 0
	while next < reached.size():
		var from: Control = reached[next]
		next += 1
		for key: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_TAB]:
			# 슬라이더의 좌우는 값을 바꾼다.
			if from is Slider and key in [KEY_LEFT, KEY_RIGHT]:
				continue
			from.grab_focus()
			_press(key)
			var focused: Control = root.gui_get_focus_owner()
			if focused != null and focused not in reached:
				reached.append(focused)
	for node: Node in top.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or not (control is BaseButton or control is Slider) \
				or control is BaseButton and (control as BaseButton).disabled:
			continue
		_check(control in reached, "%s: 키보드로 %s에 닿음" % [screen, control.name])
		if control is BaseButton:
			var ring: StyleBox = control.get_theme_stylebox("focus")
			_check(ring is StyleBoxTexture and _ratio(FramePixels.edge(ring), Color("0d0f14")) >= FOCUS_RATIO,
				"%s: %s의 포커스 테두리가 보임" % [screen, control.name])
	first.grab_focus()


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


## WCAG 2 명암비. 지침 102도 같은 셈을 쓴다. Color는 sRGB 값을 담는다.
func _ratio(a: Color, b: Color) -> float:
	var first: float = _luminance(a) + 0.05
	var second: float = _luminance(b) + 0.05
	return maxf(first, second) / minf(first, second)


func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
