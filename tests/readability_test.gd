extends SceneTree
## 화면 글자가 읽을 수 있는 크기와 명암인지, 메뉴를 키보드만으로 다닐 수 있는지 검사한다 (DESIGN.md의 「읽기 기준」).
## 그림을 그리지 않고 테마 값과 프레임 PNG의 색으로 셈하므로 headless에서도 결과가 같다.

const FramePixels = preload("res://tests/frame_pixels.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
## Xbox 접근성 지침 101(PC): 1080p에서 글자 몸통이 18px 이상. 창이 작아져도 모니터의 픽셀은 그대로라 가장 작은 창에서도 이 값을 쓴다.
const MIN_BODY: float = 18.0
## 글꼴마다 획이 고른 크기와, 그 크기에서 한글 몸통의 높이. 이 크기의 배수로만 쓴다.
const FONT_BODIES: Dictionary[String, Array] = {"galmuri9.ttf": [10, 9.0], "galmuri11.ttf": [12, 11.0],
	"galmuri11-bold.ttf": [12, 11.0], "galmuri14.ttf": [15, 14.0]}
const BODY_PER_SIZE: float = 11.0 / 12.0
## 가장 작은 창 1280×720은 논리 화면 640×360의 2배다 (docs/adr/0002-resolution.md).
const SMALLEST_SCALE: float = 2.0
## 지침 102: 보통 글자 4.5:1, 큰 글자(1080p에서 36px 이상)와 지금 쓸 수 없는 글자 3:1.
const TEXT_RATIO: float = 4.5
const RELAXED_RATIO: float = 3.0
const LARGE_FONT_SIZE: int = 24
## 지침 113: 포커스가 보여야 한다. 테두리와 그 뒤의 명암비다.
const FOCUS_RATIO: float = 3.0
const SCREEN_COLOR: Color = Color("0d0f14")
const LOCALES: Array[String] = ["ko", "en"]
## 세 직업이 모두 나오는 두 조합.
const PARTIES: Array[Array] = [
	[CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER],
	[CombatUnit.Kind.MAGE, CombatUnit.Kind.WARRIOR],
]
## 글이 아닌 작은 기호. 이 글자로만 된 글은 크기를 재지 않는다. 단축키·횟수(도트 숫자)는 작은 창에서 12px이라 아직 기준에 못 미친다.
const SMALL_SYMBOLS: String = "0123456789×●▲◆★F"
## 판도 막도 없이 맵이나 그림 위에 놓인 글자나 그 부모: 적 차례의 배속 안내, 전투 준비 안내, 타이틀의 판 번호.
## 뒤의 색이 화면마다 달라 명암을 셈하지 않는다.
const NO_PANEL: Array[String] = ["SpeedHint", "Staging", "Version"]
## 단축키·횟수 글꼴은 그림에 외곽선이 찍혀 있다 (DESIGN.md의 「글자」).
const DIGIT_OUTLINE: Color = Color("090b0e")
## 알고 있는 미달과 지금 값. 이보다 나빠지면 실패한다. 고치면 줄을 지우고, 새로 더하지 않는다.
const KNOWN_LOW: Dictionary[String, float] = {
	"Hotkey": 2.9,  # 적 턴에 어두워진 단축키
	"Concept": 2.6,  # 두 명을 고른 뒤 어두워진 나머지 카드의 소개. 마우스를 올렸을 때
}

## DESIGN.md의 색 표와 글자 표에 적힌 값. 색은 소문자 rrggbb다.
var design: Dictionary[String, PackedStringArray] = {}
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
	_read_design()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		GameSettings.write("language", locale)
		await _check_menus(locale)
		await _check_forge(locale)
		for kinds: Array in PARTIES:
			await _check_battle(locale, kinds)
	for file: String in [GameSave.path, GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	print("Readability: %d checks, %d failures;" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 셈이 맞는지 답을 아는 값으로 먼저 본다.
func _check_ratio() -> void:
	_check(is_equal_approx(_ratio(Color.BLACK, Color.WHITE), 21.0), "검정과 흰색은 21:1")
	_check(is_equal_approx(_ratio(Color.RED, Color.RED), 1.0), "같은 색은 1:1")
	_check(absf(_ratio(Color("767676"), Color.WHITE) - 4.54) < 0.01, "#767676과 흰색은 4.54:1")


## 표의 줄은 `| 이름 | `#RRGGBB` |`, `| `12` |`, `| `Galmuri11.ttf` |` 꼴이다. 코드와 표의 대조는 scripts/check_design.py가 한다.
func _read_design() -> void:
	var text: String = FileAccess.get_file_as_string("res://DESIGN.md")
	for entry: Array in [["color", "(?m)^\\|[^|]+\\|\\s*`#([0-9A-Fa-f]{6})`"], ["size", "(?m)^\\|\\s*`(\\d+)`"], ["font", "(?m)^\\|\\s*`([\\w-]+\\.(?:ttf|png))`"]]:
		var values: PackedStringArray = []
		for found: RegExMatch in RegEx.create_from_string(entry[1]).search_all(text):
			values.append(found.get_string(1).to_lower())
		_check(not values.is_empty(), "DESIGN.md의 %s 표를 읽음" % entry[0])
		design[entry[0]] = values


func _check_menus(locale: String) -> void:
	var title: TitleScreen = (load("res://scenes/main.tscn") as PackedScene).instantiate() as TitleScreen
	root.add_child(title)
	current_scene = title
	await _settle()
	_audit(title.menu, locale + " 타이틀")
	_audit(title.version_label, locale + " 타이틀의 판 번호")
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
		_audit(title.help.sections[section], "%s 도움말 %d의 본문" % [locale, section])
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


func _check_battle(locale: String, kinds: Array) -> void:
	seed(7)
	var game: Node = (load(TitleScreen.GAME_SCENE) as PackedScene).instantiate()
	var battle: Node = game.get_node("Battle")
	(battle.get("party_kinds") as Array[CombatUnit.Kind]).assign(kinds)
	root.add_child(game)
	current_scene = game
	battle.set_process(false)
	await _settle()
	(battle.get("tutorial") as CombatTutorial).skip()
	await _settle()
	_audit(battle.get_node("UI/TurnHud"), locale + " 전투 준비")
	battle.call("start_battle")
	await _settle()
	var units: Array[CombatUnit] = []
	units.assign(battle.get("units"))
	var party: Array[CombatUnit] = []
	party.assign(battle.get("party"))
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud")
	# 지난 라운드의 줄은 흐려진다.
	for round_number: int in [1, 2, 3]:
		(battle.get("turns") as CombatTurns).round_number = round_number
		hud.add_log("Log")
	hud.set_log_expanded(true)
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
	for node: Node in hud.order_bar.find_children("*", "Button", true, false):
		var portrait: Button = node as Button
		_check((portrait.get_theme_stylebox("focus") as StyleBoxTexture).texture != (portrait.get_theme_stylebox("normal") as StyleBoxTexture).texture
			and _focus_ratio(portrait) >= FOCUS_RATIO, "%s 전투: 순서 초상의 포커스 표시가 보임" % locale)
	hud.set_threat_active(true)
	await _settle()
	_check(not hud.top_left_badge.get_global_rect().intersects((hud.get_node("OrderScroll") as Control).get_global_rect()),
		"%s 전투: 위협을 켜도 왼쪽 위 칸이 순서 띠와 겹치지 않음" % locale)
	hud.set_threat_active(false)
	hud.show_reaction("reflex", "Reflex")
	hud.stand_button.text = "Stand up"
	hud.stand_button.show()
	await _settle()
	_audit(hud.reflex_banner, locale + " 반사신경 안내")
	_audit(hud.stand_button, locale + " 일어나기")
	hud.hide_reaction()
	_check_dock_tabs()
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
		_check(hud.result_menu_button.visible != outcome[1], "%s 결과 %s: 메뉴 버튼은 졸업 화면에만 없음" % [locale, outcome])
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
	await _check_shop(battle, locale)
	await _check_shell_club(battle, locale)
	var pause_menu: PauseMenu = battle.get("pause_menu")
	pause_menu.open(true)
	await _settle()
	_audit(pause_menu.menu, locale + " 일시정지")
	await _check_keyboard(pause_menu.menu, locale + " 일시정지")
	pause_menu.close()
	game.queue_free()
	await process_frame


## 조개 수집 동아리(#1167)의 고르기 전, 판을 가리킨 때, 상품·주사위를 고른 때, 굴린 뒤와 정비의 면 되찾기.
func _check_shell_club(battle: Node, locale: String) -> void:
	battle.call("_open_hub", "shell_club")
	var screen: ShellClubScreen = battle.get("hub_screen")
	var party: Array[CombatUnit] = battle.get("party")
	await _settle()
	_audit(screen, locale + " 조개 수집 동아리")
	await _check_keyboard(screen, locale + " 조개 수집 동아리")
	screen.club.shells = 12
	for spot: Vector2i in [Vector2i(0, 0), Vector2i(3, 3), ShellClubRules.JACKPOT]:
		screen.board._point_at(spot)
		screen._use_spot(spot, true)
		await _settle()
		_audit(screen, "%s 조개 수집 동아리 %s" % [locale, spot])
	for cell: String in [ShellClubScreen.BUY, "Prize0", "Prize4", "Prize5", "Die1"]:
		screen.choose(cell)
		await _settle()
		_audit(screen, "%s 조개 수집 동아리 %s" % [locale, cell])
		await _check_keyboard(screen, "%s 조개 수집 동아리 %s" % [locale, cell])
	screen.club.pawn(party[0])
	screen.club.pawn(party[1])
	screen.board.locked = false
	screen._result = screen.club.roll()
	screen.selected = ""
	screen.refresh()
	await _settle()
	_audit(screen, locale + " 조개 수집 동아리에서 굴린 뒤")
	battle.call("_leave_hub")
	await _settle()
	var preparation: CombatPreparation = battle.get("preparation")
	_audit(preparation, locale + " 정비의 면 되찾기")
	await _check_keyboard(preparation, locale + " 정비의 면 되찾기")
	for ally: CombatUnit in party:
		ally.pawned_finesse_face = 0
	preparation.hide()


## 상점(#1166)의 고르기 전, 물건·가방·주사위를 고른 때, 살 수 없는 때, 굴린 뒤(이득과 손해).
func _check_shop(battle: Node, locale: String) -> void:
	battle.call("_open_hub", "shop")
	var shop: ShopScreen = battle.get("hub_screen")
	await _settle()
	_audit(shop, locale + " 상점")
	await _check_keyboard(shop, locale + " 상점")
	for cell: String in ["Stock0", "Stock2", "Stock3", "Bag0", "Haggle0", "Appraise1"]:
		shop.choose(cell)
		await _settle()
		_audit(shop, "%s 상점 %s" % [locale, cell])
		await _check_keyboard(shop, "%s 상점 %s" % [locale, cell])
	shop.rules.loot.gold = 1000
	shop.shop.buy(0)
	for face: int in [1, 2]:
		shop.shop.deal = ShopRules.HAGGLE if face == 1 else ShopRules.APPRAISE
		shop.shop.deal_ally = 0
		shop.shop.deal_face = face
		shop.choose("Stock1")
		await _settle()
		_audit(shop, "%s 상점에서 눈 %d을 굴린 뒤" % [locale, face])
	shop.shop.stock[2] = {}
	shop.refresh()
	await _settle()
	_audit(shop, locale + " 상점의 빈 유니크 칸")
	await _check_keyboard(shop, locale + " 상점의 빈 유니크 칸")
	battle.call("_leave_hub")
	(battle.get("preparation") as CombatPreparation).hide()


## 재련소의 굴리기 전, 결과 고르기, 파손(#1168).
func _check_forge(locale: String) -> void:
	var party: Array[CombatUnit] = []
	for kind: CombatUnit.Kind in [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]:
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = kind
		unit.is_ally = true
		unit.hit_points = unit.get_max_hit_points()
		party.append(unit)
	var loot: CombatLoot = CombatLoot.new()
	for value: int in [2, 3, 4]:
		loot.bag.append(loot.make_item("trial_weapon", {"attack_bonus": value, "damage_bonus": value}))
	loot.gold = 100
	loot.refining_stones = 6
	var forge: ForgeRules = ForgeRules.new()
	forge.enter(loot, party, ScriptedDice.new([12, 2, 1]), 1)
	var screen: ForgeScreen = ForgeScreen.new()
	screen.open(forge)
	root.add_child(screen)
	await _settle()
	_audit(screen, locale + " 재련소")
	await _check_keyboard(screen, locale + " 재련소")
	for step: String in ["재련 결과", "파손"]:
		screen.refine()
		_audit(screen, "%s 재련소 굴리는 중(%s)" % [locale, step])
		var limit: int = Time.get_ticks_msec() + 5000
		while screen.locked and Time.get_ticks_msec() < limit:
			await process_frame
		await _settle()
		_audit(screen, "%s 재련소 %s" % [locale, step])
		await _check_keyboard(screen, "%s 재련소 %s" % [locale, step])
		screen.resolve(true)
	screen.free()
	for unit: CombatUnit in party:
		unit.free()
	await process_frame


func _settle() -> void:
	await process_frame
	await process_frame


## top과 그 아래에 보이는 글자의 크기와 명암비를 잰다.
func _audit(top: Node, screen: String, unavailable: bool = false) -> void:
	var before: int = texts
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
		# 서식 있는 글은 보통·굵은 글자의 크기와 글꼴이 따로다.
		for kind: String in ["normal_", "bold_"] if control is RichTextLabel else [""]:
			var size: String = str(control.get_theme_font_size(kind + "font_size"))
			_check(size in design["size"], "%s: 글자 크기 %s가 DESIGN.md에 있음" % [where, size])
			var font: String = control.get_theme_font(kind + "font").resource_path.get_file().to_lower()
			_check(font in design["font"], "%s: 글꼴 %s가 DESIGN.md에 있음" % [where, font])
		# 아이템 칸의 강화 합계 `+n`도 같은 도트 숫자다.
		if not _is_symbol(text) and control is not CombatEnhanceBadge:
			var main_font: Font = control.get_theme_font("normal_font" if control is RichTextLabel else "font")
			var grid: Array = FONT_BODIES.get(main_font.resource_path.get_file().to_lower(), [1, 0.0])
			_check(font_size % (grid[0] as int) == 0, "%s: 글꼴의 획이 고른 크기 %d의 배수: %d" % [where, grid[0], font_size])
			_check(_missing_letters(main_font, text).is_empty(), "%s: 글꼴에 없는 글자 '%s'" % [where, _missing_letters(main_font, text)])
			var body: float = font_size / float(grid[0]) * (grid[1] as float) * SMALLEST_SCALE
			_check(body >= MIN_BODY, "%s: 1280×720 창에서 글자 몸통 %.0fpx < %.0fpx" % [where, body, MIN_BODY])
		# 굵은 글꼴이 없는 Galmuri14는 같은 색 그림자를 겹쳐 굵게 보인다. 색이 어긋나면 글자가 두 겹으로 보인다.
		if control is Label and control.theme_type_variation == &"HeadingLabel":
			_check(control.get_theme_color("font_shadow_color") == control.get_theme_color("font_color"), where + ": 겹친 그림자의 색이 글자색과 같음")
		var relaxed: bool = unavailable or font_size >= LARGE_FONT_SIZE or _is_unavailable(control)
		var needed: float = RELAXED_RATIO if relaxed else TEXT_RATIO
		if relaxed:
			needed = KNOWN_LOW.get(text if text in KNOWN_LOW else String(control.name), needed)
		for look: Array in _looks(control):
			_check((look[0] as Color).to_html(false) in design["color"], "%s: 글자색 #%s가 DESIGN.md에 있음" % [where, look[0].to_html(false)])
			var background: Color = _background(control, look[1], look[2])
			if background.a <= 0.0:
				_check(String(control.name) in NO_PANEL or String(control.get_parent().name) in NO_PANEL, "%s: 글자 뒤에 판이나 막이 있음" % where)
				continue
			# 비치는 판은 밝은 글자에 가장 나쁜 흰색이 뒤에 있다고 본다.
			background = Color.WHITE.blend(background)
			var shown: Color = background.blend(look[0] * _tint(control))
			var ratio: float = _ratio(shown, background)
			_check(ratio >= needed, "%s: 명암비 %.2f < %.1f (글자 #%s, 바탕 #%s)" % [where, ratio, needed,
				shown.to_html(false), background.to_html(false)])
	_check(texts > before, screen + ": 화면이 열려 글자가 보임")


## 스킬 묶음의 이름표는 노드가 아니라 그리기 함수로 찍혀 색과 크기 상수를 본다.
func _check_dock_tabs() -> void:
	_check(CombatTurnHud.DockGroupHeader.TAB_FONT_SIZE * BODY_PER_SIZE * SMALLEST_SCALE >= MIN_BODY, "스킬 묶음 이름표의 글자 크기")
	_check(_ratio(CombatTurnHud.TEXT_PRIMARY, CombatTurnHud.DockGroupHeader.TAB_FACE) >= TEXT_RATIO, "스킬 묶음 이름표의 명암비")
	_check(_ratio(CombatTurnHud.DockGroupHeader.SPENT_COLOR, CombatTurnHud.DockGroupHeader.TAB_FACE) >= RELAXED_RATIO, "다 쓴 스킬 묶음 이름표의 명암비")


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
	if control is RichTextLabel:
		return mini(control.get_theme_font_size("normal_font_size"), control.get_theme_font_size("bold_font_size"))
	return control.get_theme_font_size("font_size")


## 15와 10의 글꼴에 없어 운영체제 글꼴로 나올 글자. 12의 Galmuri11은 ⌛처럼 대신 나오는 글자를 이미 쓴다.
func _missing_letters(font: Font, text: String) -> String:
	var missing: String = ""
	if font.resource_path.get_file() in ["Galmuri14.ttf", "Galmuri9.ttf"]:
		for letter: String in text:
			var code: int = letter.unicode_at(0)
			# 줄바꿈과 낱말을 잇는 폭 0 글자는 보이지 않는다.
			if code > 32 and code not in [0x200B, 0x200D, 0x2060] and not font.has_char(code):
				missing += letter
	return missing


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


## 글자가 가질 수 있는 [글자색, 자기 판, 글자를 담은 버튼의 상태] 묶음. 판이 없으면 null이다.
func _looks(control: Control) -> Array[Array]:
	if control is TabBar:
		return [
			[control.get_theme_color("font_selected_color"), control.get_theme_stylebox("tab_selected"), "normal"],
			[control.get_theme_color("font_unselected_color"), control.get_theme_stylebox("tab_unselected"), "normal"],
			[control.get_theme_color("font_hovered_color"), control.get_theme_stylebox("tab_hovered"), "normal"],
		]
	if control is Button:
		if (control as Button).disabled:
			return [[control.get_theme_color("font_disabled_color"), control.get_theme_stylebox("disabled"), "normal"]]
		var states: Array[Array] = [
			[control.get_theme_color("font_color"), control.get_theme_stylebox("normal"), "normal"],
			[control.get_theme_color("font_focus_color"), control.get_theme_stylebox("normal"), "normal"],
			[control.get_theme_color("font_hover_color"), control.get_theme_stylebox("hover"), "normal"],
			[control.get_theme_color("font_pressed_color"), control.get_theme_stylebox("pressed"), "normal"],
		]
		if (control as Button).toggle_mode:
			states.append([control.get_theme_color("font_hover_pressed_color"), control.get_theme_stylebox("hover_pressed"), "normal"])
		return states
	var colors: Array[Color] = []
	var own: StyleBox = null
	if control is Label:
		colors.append(control.get_theme_color("font_color"))
		own = control.get_theme_stylebox("normal")
	else:
		colors.append(control.get_theme_color("default_color"))
		for found: RegExMatch in RegEx.create_from_string("\\[color=#([0-9a-fA-F]+)\\]").search_all((control as RichTextLabel).text):
			colors.append(Color(found.get_string(1)))
	var looks: Array[Array] = []
	for color: Color in colors:
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			looks.append([color, own, state])
	return looks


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
func _background(control: Control, own: StyleBox, state: String = "normal") -> Color:
	if control is Label:
		if control.get_theme_font("font").resource_path.ends_with("slot_digits.png"):
			return DIGIT_OUTLINE
		if control.get_theme_constant("outline_size") > 0:
			return control.get_theme_color("font_outline_color")
	var layers: Array[Color] = [_face(own) * _tint(control)]
	var node: Node = control.get_parent()
	while layers[-1].a < 0.999 and node is Control:
		layers.append(_panel_of(node as Control, state) * _tint(node as Control))
		node = node.get_parent()
	var result: Color = layers.pop_back()
	while not layers.is_empty():
		result = result.blend(layers.pop_back())
	return result


## 다른 글자의 뒤에 깔리는 판의 색. 버튼이면 state일 때의 판이다.
func _panel_of(control: Control, state: String) -> Color:
	if control is ColorRect:
		return (control as ColorRect).color
	if control is Button:
		return _face(control.get_theme_stylebox("disabled" if (control as Button).disabled else state))
	if control is PanelContainer or control is Panel:
		return _face(control.get_theme_stylebox("panel"))
	return Color.TRANSPARENT


func _face(style: StyleBox) -> Color:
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
			# 조개 판의 방향키는 판 안에서 자리를 옮기고 그때마다 설명 칸을 바꾼다. 판을 떠나는 길은 shell_club_screen_test가 본다.
			if from is ShellBoard and key != KEY_TAB:
				continue
			from.grab_focus()
			_press(key)
			var focused: Control = root.gui_get_focus_owner()
			if focused != null and focused not in reached:
				_check(top.is_ancestor_of(focused), "%s: 포커스가 화면 밖의 %s로 나가지 않음" % [screen, focused.name])
				reached.append(focused)
	for node: Node in top.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree() or not (control is BaseButton or control is Slider) \
				or control is BaseButton and (control as BaseButton).disabled:
			continue
		_check(control in reached, "%s: 키보드로 %s에 닿음" % [screen, control.name])
		_check(_focus_ratio(control) >= FOCUS_RATIO, "%s: %s의 포커스 표시가 보임" % [screen, control.name])
	first.grab_focus()


## 버튼은 포커스 테두리와 그 뒤, 슬라이더는 포커스일 때와 평상시 막대의 명암비.
func _focus_ratio(control: Control) -> float:
	if control is Slider:
		var track: Color = SCREEN_COLOR.blend(_face(control.get_theme_stylebox("slider")))
		return _ratio(track.blend(_face(control.get_theme_stylebox("grabber_area_highlight")) * _tint(control)),
			track.blend(_face(control.get_theme_stylebox("grabber_area")) * _tint(control)))
	var ring: StyleBoxTexture = control.get_theme_stylebox("focus") as StyleBoxTexture
	if ring == null:
		return 1.0
	var behind: Color = SCREEN_COLOR.blend(_background(control, null))
	return _ratio(behind.blend(FramePixels.edge(ring) * ring.modulate_color * _tint(control)), behind)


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
