class_name HelpPages
extends RefCounted
## 도움말의 조작·한 턴·주사위·유리와 불리·칸 탭. 규칙 하나를 작은 전투 장면이나 식 하나와 한두 줄로 보인다.
## 스킬마다 다른 규칙은 여기 적지 않는다. 스킬 탭이 전투와 같은 설명을 보인다(HelpSkills).

const GAP: int = 5
## 카드 테두리에서 안쪽 내용까지의 틈.
const CARD_PADDING: Vector2 = Vector2(6, 4)
## 칸 탭 장면의 머리 위 틈. 카드 여덟 장이 한 화면에 들도록 좁다.
const HEADROOM: float = 12.0
## 유리·불리 탭 장면의 머리 위 틈. 유닛과 상태 아이콘이 들어간다.
const HEAD: float = 30.0
const RESOURCE_SCALE: float = 2.0
const SKILL_ICON: String = "res://scenes/combat/art/icons/skills/%s.png"
const ITEM_ICON: String = "res://scenes/combat/art/icons/items/%s.png"
const DIE_ART: String = "res://scenes/combat/art/dice/d%d_%s.png"
const DIE_SIZE: float = 48.0


func controls() -> Control:
	var path: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 1)]
	# 이동력 3인 전사가 갈 수 있는 칸 전부다.
	var reach: Array[Vector2i] = []
	for index: int in range(12):
		if Vector2i(index % 4, index / 4) != path[0]:
			reach.append(Vector2i(index % 4, index / 4))
	var move: HelpPicture = HelpPicture.new(["gggg", "gggg", "gggg"], 12.0).tiles(reach, HelpPicture.MOVE_COLOR, 0.2).arrow(path).unit("warrior", Vector2i(0, 2)).unit("warrior", Vector2i(2, 1), false, false, 0.5)
	var hit: HelpPicture = HelpPicture.new(["gggg", "gggg", "gggg"], 12.0).tiles([Vector2i(2, 1)], HelpPicture.HIT_COLOR).unit(
		"spiderling", Vector2i(2, 1), true, true).unit("warrior", Vector2i(1, 2)).mark("85%", Vector2i(2, 1), Color("ffe59a"), 22.0)
	return UiType.column([
		_cards([
			_card(move, tr("이동"), [_click("mouse_right", tr("우클릭: 길 보기"), tr("한 번 더: 이동"))]),
			_card(hit, tr("공격·스킬·점프"), [_click("mouse_left", tr("좌클릭: 미리 보기"), tr("한 번 더: 실행"))], 0.5),
			_card(null, tr("맵 보기"), [_map_view()], 1.25),
			_card(null, tr("정비"), [_drag("sword", "warrior", tr("장착")), _drag("armor", "", tr("보관, 해제")),
				_drag("potion", "archer", tr("건네기")), _does([UiType.keycap("Esc")], tr("끌기 취소"))]),
		]),
		_two(
			_keys(tr("전투"), [
				[["1", "~", "9"], "", tr("스킬 고르기")],
				[["Tab"], "", tr("다음 아군 (Shift: 이전)")],
				[["Space"], "", tr("누르는 동안 적 턴 4배속")],
				[["T"], "", tr("칸마다 때릴 수 있는 적의 수")],
				[["W", "A", "S", "D"], "", tr("맵 옮기기")],
				[["C"], "", tr("맵을 처음 크기와 자리로")],
			]),
			_keys(tr("모든 화면"), [
				[["↑", "↓", "←", "→"], "dpad", tr("버튼 사이 옮기기")],
				[["Enter"], "A", tr("누르기")],
				[["F"], "Y", tr("스킬 설명 고정 (우클릭)")],
				[["PgUp", "PgDn"], "RS", tr("긴 설명 넘기기")],
				[["hover"], "", tr("버튼에 올려 두면 설명")],
				[["Esc"], "Start", tr("메뉴 열기 (전투·거점·정비)")],
				[["Esc"], "", tr("창 닫기, 반응 넘기기")],
			])),
	], GAP)


func turn() -> Control:
	var leave: HelpPicture = HelpPicture.new(["gggg", "gggg", "gggg"]).tiles([Vector2i(1, 1)], HelpPicture.DANGER_COLOR).arrow(
		[Vector2i(1, 1), Vector2i(3, 1)]).unit("warrior", Vector2i(1, 1)).unit("spiderling", Vector2i(1, 2), true).mark("!", Vector2i(1, 1), Color("ffe59a"), 30.0)
	var counter: HelpPicture = HelpPicture.new(["gggg", "gggg", "gggg"]).tiles([Vector2i(2, 1)], HelpPicture.HIT_COLOR).unit(
		"spiderling", Vector2i(2, 1), true, true).unit("warrior", Vector2i(1, 1)).mark(tr("빗나감"), Vector2i(1, 1), Color("b4bcc8"), 30.0)
	var dodge: HelpPicture = HelpPicture.new(["gggg", "gggg", "gggg"]).unit("archer", Vector2i(1, 1), false, false, 0.4).arrow(
		[Vector2i(1, 1), Vector2i(1, 2)]).unit("spiderling", Vector2i(2, 1), true, true).unit("archer", Vector2i(1, 2))
	return UiType.column([
		UiType.heading(tr("턴마다 다시 차는 것")),
		_cards([
			_resource(-1, tr("이동력"), tr("한 칸에 1, 대각선도 1")),
			_resource(0, tr("행동"), tr("공격과 큰 스킬")),
			_resource(1, tr("보조 행동"), tr("점프, 물약, 작은 스킬")),
			_resource(2, tr("반응"), tr("남의 턴에 끼어들기")),
		]),
		UiType.row([UiType.icon(CombatUnit.portrait_texture("warrior"), 20.0), UiType.keycap("Tab"),
			UiType.icon(CombatUnit.portrait_texture("archer"), 20.0),
			UiType.wrapped(UiType.body(tr("순서가 이어진 아군은 마음대로 번갈아 움직입니다. 초상을 눌러도 바뀝니다.")))], GAP),
		UiType.heading(tr("반응: 턴마다 하나만")),
		_cards([
			_card(leave, tr("기회 공격"), [_line(tr("근접 상대의 주변을 스스로 벗어나면 공격받습니다."))], 1.0, tr("근접")),
			_card(counter, tr("반격"), [_line(tr("주변 적이 전사를 노리다 빗나가면 되받아칩니다."))], 1.0, tr("전사")),
			_card(dodge, tr("반사신경"), [_line(tr("맞기 직전에 이동력 1로 옆 칸에 피합니다."))], 1.0, tr("궁수")),
		]),
	], GAP)


func dice() -> Control:
	var standard: Array[Control] = []
	for sides: int in [4, 6, 8, 10, 12, 20]:
		var die: Control = _die(sides, "rolling", str(CombatChecks.standard_value(sides)))
		var cell: VBoxContainer = UiType.column([die, _centered(UiType.note("d%d" % sides)),
			_centered(UiType.note(tr("눈 %d~%d") % [CombatChecks.step(sides), CombatChecks.highest_value(sides)]))], 0)
		die.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		standard.append(cell)
	return UiType.column([
		_cards([
			_card(_equation(20, "success", 13, "+2", 15, "≥", "AC", tr("막는 수치"), 12), tr("명중: 때리는 쪽이 굴립니다"), []),
			_card(_equation(8, "failure", 5, "+1", 6, "<", "DC", tr("필요한 수치"), 10), tr("내성: 버티는 쪽이 굴립니다"), []),
		]),
		_cards([
			_card(_failure_face(), tr("언제나 실패"), [
				_line(tr("주사위마다 한 면이 ×입니다.")),
				_line(tr("피해에서는 가장 낮은 눈으로 셉니다."))]),
			_card(UiType.row(standard, 0), tr("AC와 DC: 굴리지 않고 정해진 표준값을 씁니다"), [
				_line(tr("AC = 민첩 표준값 + 레벨 + 장비")),
				_line(tr("스킬 DC = 쓰는 능력치 표준값 + 레벨 + 장비")),
				_line(tr("피해 굴림에는 유리와 불리가 없습니다."))], 1.6),
		]),
	], GAP)


func odds() -> Control:
	var field: Array[String] = ["gg", "gg"]
	var wet: Array[String] = ["gg", "ww"]
	var good: Array[Control] = [
		_reason(HelpPicture.new(field, HEAD).unit("novice_barbarian", Vector2i(1, 1), true).status("stun", Vector2i(1, 1)), tr("기절한 상대")),
		_reason(HelpPicture.new(["hg", "gg"], HEAD).unit("archer", Vector2i(0, 0)).unit("spiderling", Vector2i(1, 1), true, true), tr("높이 2 위에서 원거리")),
	]
	var bad: Array[Control] = [
		_reason(HelpPicture.new(field, HEAD).unit("spiderling", Vector2i(1, 0), true, true).unit("archer", Vector2i(0, 1)), tr("옆에 적 (기절 제외), 원거리")),
		_reason(HelpPicture.new(wet, HEAD).unit("warrior", Vector2i(0, 1)), tr("물 위에서 공격")),
		_reason(HelpPicture.new(field, HEAD).antlion().unit("warrior", Vector2i(1, 1)), tr("개미지옥에서 공격")),
		_reason(HelpPicture.new(field, HEAD).unit("warrior", Vector2i(1, 1)).status("distracted", Vector2i(1, 1)), tr("산만함: 공격과 내성")),
		_reason(HelpPicture.new(field, HEAD).unit("warrior", Vector2i(1, 1)).status("fallen", Vector2i(1, 1)), tr("넘어짐: 민첩 내성")),
	]
	var sides: HBoxContainer = _cards([
		_card(_pair(7, 14, true), tr("유리 ▲ 높은 값"), [_cards(good)], 2.0),
		_card(_pair(7, 14, false), tr("불리 ▼ 낮은 값"), [_cards(bad)], 5.0),
	])
	return UiType.column([
		UiType.heading(tr("두 번 굴려 하나를 고릅니다")),
		sides,
		_cards([_weigh(2, 1, tr("둘이 겹치면 많은 쪽을 따릅니다.")), _weigh(1, 1, tr("수가 같으면 한 번만 굴립니다."))]),
	], GAP)


func cells() -> Control:
	var around: Array[Vector2i] = CombatGrid.surrounding_cells(Vector2i(1, 1))
	var beside: Array[Vector2i] = CombatGrid.bordering_cells(Vector2i(1, 1))
	var puddle: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]
	var field: Array[String] = ["ggg", "ggg", "ggg"]
	return UiType.column([
		_cards([
			_card(HelpPicture.new(field, HEADROOM).tiles(around, HelpPicture.HIT_COLOR).unit("warrior", Vector2i(1, 1)),
				tr("주변 8칸"), [_line(tr("근접 공격이 닿는 칸"))]),
			_card(HelpPicture.new(field, HEADROOM).tiles(beside, UiType.GOOD_COLOR).unit("warrior", Vector2i(1, 1)),
				tr("인접 4칸"), [_line(tr("팔랑크스가 통하는 칸"))]),
			_card(HelpPicture.new(field, HEADROOM).arrow([Vector2i(0, 1), Vector2i(1, 0)]).prop("crate", Vector2i(0, 0)).unit("warrior", Vector2i(0, 1)),
				tr("모서리 지나기"), [_line(tr("한쪽만 막히면 대각선으로 지나갑니다."))]),
			_card(HelpPicture.new(field, HEADROOM).prop("crate", Vector2i(0, 0)).cross(Vector2i(1, 0)).unit("warrior", Vector2i(0, 1)).prop("rock", Vector2i(1, 1)),
				tr("막힌 모서리"), [_line(tr("양쪽이 막히면 못 지나갑니다."))]),
		]),
		_cards([
			_card(HelpPicture.new(["ggg", "gww", "gww"], HEADROOM).unit("spiderling", Vector2i(1, 0), true, true).unit("warrior", Vector2i(1, 1)).mark("▼", Vector2i(1, 1), UiType.BAD_COLOR, 30.0),
				tr("물"), [_line(tr("공격이 불리합니다. 마법사 고유 스킬은 쐐기돌만 됩니다."))]),
			_card(HelpPicture.new(field, HEADROOM).oil(puddle).unit("spiderling", Vector2i(1, 1), true).status("fallen", Vector2i(1, 1), 32.0),
				tr("기름"), [_line(tr("드나들 때 솜씨 굴림이 %d보다 낮으면 넘어집니다.") % CombatGrounds.SLIP_DC)]),
			_card(HelpPicture.new(["gggg", "gggg"], HEADROOM).unit("warrior", Vector2i(0, 0)).arrow([Vector2i(1, 0), Vector2i(2, 0)], HelpPicture.HIT_COLOR, true).prop(
				"rock", Vector2i(1, 0)).unit("novice_barbarian", Vector2i(3, 0), true, true).status("stun", Vector2i(3, 0)),
				tr("바위"), [_line(tr("치면 구릅니다. 맞고 민첩 굴림이 %d보다 낮으면 기절합니다.") % CombatProps.ROCK_STUN_DC)]),
			_card(HelpPicture.new(field, HEADROOM).prop("rock_wall", Vector2i(1, 0)).prop("crate", Vector2i(1, 2)),
				tr("상자와 바위벽"), [_line(tr("길을 막고, 기본 공격으로 부숩니다."))]),
		]),
	], GAP)


## 같은 폭으로 나란히 놓는다. 한 줄의 장면은 높이를 맞춰 이름이 같은 줄에 온다.
func _cards(cards: Array[Control]) -> HBoxContainer:
	var pictures: Array[HelpPicture] = []
	for card: Control in cards:
		if card.get_child(0).get_child_count() > 0 and card.get_child(0).get_child(0) is HelpPicture:
			pictures.append(card.get_child(0).get_child(0) as HelpPicture)
	for picture: HelpPicture in pictures:
		for other: HelpPicture in pictures:
			picture.custom_minimum_size.y = maxf(picture.custom_minimum_size.y, other.custom_minimum_size.y)
	for card: Control in cards:
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.x = 1.0
	return UiType.row(cards, GAP)


## 그림, 이름, 짧은 줄들. 규칙 하나가 카드 하나다. user는 그 규칙을 쓰는 쪽이고, 이름 옆에 작게 적는다.
func _card(picture: Control, heading: String, lines: Array[Control], stretch: float = 1.0, user: String = "") -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_stretch_ratio = stretch
	panel.add_theme_stylebox_override("panel", UiFrames.box("slot_inset", CARD_PADDING.x, CARD_PADDING.y))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack: VBoxContainer = UiType.column([], 2)
	if picture != null:
		stack.add_child(picture)
	if not heading.is_empty():
		if user.is_empty():
			stack.add_child(UiType.wrapped(UiType.subject(heading)))
		else:
			stack.add_child(UiType.row([UiType.subject(heading), UiType.note(user)], 5))
	for line: Control in lines:
		stack.add_child(line)
	panel.add_child(stack)
	return panel


func _two(left: Control, right: Control) -> HBoxContainer:
	return _cards([left, right])


func _line(text: String) -> Label:
	return UiType.wrapped(UiType.body(text))


## 조작 그림과 그 뜻 한 줄.
func _does(signs: Array[Control], meaning: String) -> HBoxContainer:
	var line: HBoxContainer = UiType.row(signs, 2)
	line.add_child(UiType.wrapped(UiType.body(meaning)))
	line.add_theme_constant_override("separation", 5)
	return line


## 큰 마우스 그림과, 한 번 눌렀을 때와 한 번 더 눌렀을 때.
func _click(glyph: String, once: String, again: String) -> HBoxContainer:
	return UiType.row([_glyph(glyph, 2.0), UiType.column([UiType.body(once), UiType.body(again)], 1)], 6)


## 맵을 옮기고 확대하는 방법을 손에 든 기기마다 한 줄로 보인다.
func _map_view() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 6)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cell: Control in [Control.new(), UiType.note(tr("옮기기")), UiType.note(tr("크게·작게")),
			UiType.value(tr("마우스")), UiType.row([_glyph("mouse_left"), UiType.note("/"), _glyph("mouse_drag")], 1), _glyph("mouse_wheel"),
			UiType.value(tr("Mac 트랙패드")), _glyph("pad_pan"), _glyph("pad_pinch"),
			UiType.value("Magic Mouse"), _glyph("mouse_pan"), UiType.row([UiType.keycap("Cmd"), _glyph("mouse_swipe")], 2)]:
		grid.add_child(cell)
	return grid


## 유리와 불리의 수를 견주는 예.
func _weigh(good: int, bad: int, meaning: String) -> PanelContainer:
	var signs: Array[Control] = []
	for index: int in range(good):
		signs.append(UiType.Glyph.new("up", UiType.GOOD_COLOR, UiType.LIT_COLOR, 2.0))
	signs.append(UiType.value(">" if good > bad else "="))
	for index: int in range(bad):
		signs.append(UiType.Glyph.new("down", UiType.BAD_COLOR, UiType.LIT_COLOR, 2.0))
	return _card(null, "", [_does(signs, meaning)])


func _glyph(glyph: String, dot: float = 1.0) -> Control:
	return UiType.Glyph.new(glyph, UiType.KEY_EDGE_COLOR, UiType.LIT_COLOR, dot)


## 아이템을 끌어 놓는 그림. 받는 쪽이 비면 가방이다.
func _drag(item: String, target: String, meaning: String) -> HBoxContainer:
	var goal: Control
	if target.is_empty():
		goal = Panel.new()
		goal.add_theme_stylebox_override("panel", UiFrames.box("slot_inset"))
		goal.custom_minimum_size = Vector2(16, 16)
		goal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		goal = UiType.icon(CombatUnit.portrait_texture(target), 16.0)
	return _does([UiType.icon(load(ITEM_ICON % item) as Texture2D, 16.0), UiType.Glyph.new("then", UiType.DIM_COLOR), goal], meaning)


## 키보드 키, 컨트롤러 버튼, 뜻을 세 열로 맞춘 표. 줄은 [키들, 컨트롤러, 뜻]이다.
func _keys(heading: String, entries: Array[Array]) -> VBoxContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: Array in entries:
		var keys: Array[Control] = []
		for key: String in entry[0]:
			keys.append(UiType.note(key) if key == "~" else _glyph("mouse") if key == "hover" else UiType.keycap(key))
		grid.add_child(UiType.row(keys, 1))
		var pad: String = entry[1]
		if pad.is_empty():
			grid.add_child(Control.new())
		else:
			grid.add_child(_glyph(pad) if UiType.GLYPHS.has(pad) else UiType.keycap(pad, true))
		grid.add_child(UiType.wrapped(UiType.body(entry[2])))
	return UiType.column([UiType.heading(heading), grid], 3)


## 자원 하나. 스킬 바와 같은 기호를 크게 보인다. index가 음수면 이동력이다.
func _resource(index: int, heading: String, meaning: String) -> PanelContainer:
	var symbol: Control
	if index < 0:
		symbol = UiType.icon(CombatUnit.stat_icon("movement"), 16.0)
	else:
		symbol = Control.new()
		symbol.custom_minimum_size = Vector2(16, 16)
		symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		symbol.draw.connect(func() -> void:
			symbol.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * RESOURCE_SCALE)
			CombatTurnHud.DockGroupHeader.draw_symbol(symbol, index, true, Vector2.ZERO, CombatTurnHud.RESOURCE_COLORS[index]))
	var panel: PanelContainer = _card(null, heading, [_line(meaning)])
	var stack: Node = panel.get_child(0)
	var name_label: Node = stack.get_child(0)
	stack.remove_child(name_label)
	var top: HBoxContainer = UiType.row([symbol, name_label], 5)
	stack.add_child(top)
	stack.move_child(top, 0)
	return panel


## 굴림 식. 전투의 판정 창처럼 주사위 그림 위에 눈을 쓰고, 수마다 아래에 무엇인지 적는다.
func _equation(sides: int, face: String, rolled: int, bonus: String, total: int, compare: String, goal_name: String, goal_meaning: String, goal: int) -> HBoxContainer:
	var won: bool = compare == "≥"
	var result: Label = UiType.number(str(total))
	result.add_theme_color_override("font_color", UiType.GOOD_COLOR if won else UiType.BAD_COLOR)
	var verdict: Label = UiType.value(tr("명중") if won else tr("실패"))
	verdict.add_theme_color_override("font_color", UiType.GOOD_COLOR if won else UiType.BAD_COLOR)
	var line: HBoxContainer = UiType.row([_named(_die(sides, face, str(rolled)), tr("굴린 눈")), _named(UiType.number(bonus), tr("더하는 값")), _named(UiType.number("="), ""),
		_named(result, tr("합")), _named(UiType.number(compare), ""), _named(UiType.number(str(goal)), "%s %s" % [goal_name, goal_meaning]), _named(verdict, "")], 6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	return line


## 수나 그림과 그 아래의 이름표. 이름이 없어도 자리를 남겨 한 줄의 수가 나란하다.
func _named(item: Control, meaning: String) -> VBoxContainer:
	item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	item.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	return UiType.column([item, _centered(UiType.note(meaning))], 0)


## 두 번 굴린 주사위. 쓰지 않는 쪽은 흐리다.
func _pair(low: int, high: int, keeps_high: bool) -> HBoxContainer:
	var lower: Control = _die(20, "failure" if not keeps_high else "rolling", str(low))
	var higher: Control = _die(20, "success" if keeps_high else "rolling", str(high))
	(lower if keeps_high else higher).modulate.a = 0.55
	var line: HBoxContainer = UiType.row([lower, higher], 4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	return line


func _failure_face() -> HBoxContainer:
	var line: HBoxContainer = UiType.row([_die(20, "absolute_failure", CombatChecks.FAILURE_MARK)], 4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	return line


func _die(sides: int, face: String, rolled: String) -> Control:
	var die: TextureRect = UiType.icon(load(DIE_ART % [sides, face]) as Texture2D, DIE_SIZE)
	var label: Label = UiType.value(rolled)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_outline_color", HelpPicture.EDGE_COLOR)
	label.add_theme_constant_override("outline_size", 4)
	die.add_child(label)
	return die


## 유리나 불리가 붙는 까닭 하나. 작은 장면과 그 아래 한마디다.
func _reason(picture: HelpPicture, meaning: String) -> VBoxContainer:
	return UiType.column([picture, _centered(UiType.wrapped(UiType.body(meaning)))], 2)


func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
