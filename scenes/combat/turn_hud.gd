class_name CombatTurnHud
extends Control
## 전투 화면(#910). 하단 1줄 스킬 독, 상단 3막 런 트랙·중앙 턴 순서·축소 유닛 카드, 우측 하단 접힘 로그를 배치한다.

signal unit_selected(unit: CombatUnit)
## 턴 순서 초상에 마우스가 올라가면 그 유닛, 떠나면 null(#556).
signal unit_hovered(unit: CombatUnit)
signal end_turn_requested
## 행동이 남은 채 턴을 끝내겠다고 확인했을 때.
signal end_turn_confirmed
## 집중을 끝내도 되는지 물은 답. 끝내기로 한 스킬이고, 취소하면 비어 있다.
signal concentration_answered(ended: Array)
signal action_selected(action: String)
## 스킬 바 동작 칸에 마우스가 올라가면 그 동작, 떠나면 빈 문자열(#976).
signal action_hovered(action: String)
signal reaction_selected(use_reaction: bool)
signal result_confirmed
signal start_battle_requested
## 상단 좌측 [T] 적 공격 범위 토글 버튼을 누를 때 낸다(#910).
signal threat_toggled
## `[Z] 이동 취소`를 눌렀을 때.
signal undo_requested
## `[Esc] 메뉴`를 눌렀을 때. 전투 화면이 Esc와 같은 규칙으로 일시정지 메뉴를 연다.
signal menu_requested

# Space는 적 턴 가속 키다. 반응·턴 종료 확인 창의 포커스된 버튼을 누르지 않는다.
class SpaceBlocker extends Node:
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()


## HP 막대에서 HP 뒤에 이어지는 방어막 구간. 맵 위 막대와 같은 색이고, HP 채움처럼 윗줄은 밝고 아랫줄은 어둡다.
class ShieldBar extends Control:
	var _fractions: Vector2 = Vector2.ZERO

	func _init() -> void:
		name = "Shield"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	## fractions는 CombatUnit.get_bar_fractions()의 (HP, 방어막) 비율이다.
	func show_shield(fractions: Vector2) -> void:
		_fractions = fractions
		queue_redraw()

	## 방어막 구간. 방어막이 없으면 빈 사각형이다. 조금만 남아도 1px은 보인다.
	func shield_rect() -> Rect2:
		if _fractions.y <= 0.0:
			return Rect2()
		var room: float = size.x - 2.0
		var from: float = minf(roundf(room * _fractions.x), room - 1.0)
		var to: float = maxf(roundf(room * (_fractions.x + _fractions.y)), from + 1.0)
		return Rect2(1.0 + from, 0.0, to - from, size.y)

	func _draw() -> void:
		var rect: Rect2 = shield_rect()
		if not rect.has_area():
			return
		draw_rect(rect, CombatUnit.SHIELD_COLOR)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1.0)), CombatUnit.SHIELD_COLOR.lightened(0.5))
		draw_rect(Rect2(rect.position.x, rect.end.y - 1.0, rect.size.x, 1.0), CombatUnit.SHIELD_COLOR.darkened(0.45))


## 스킬 독 위에 그룹마다 자원 기호와 이름을 적은 이름표를 세운다. 색을 몰라도 무엇을 쓰는 칸인지 읽힌다.
## 행동: 초록(#4ADE80) ●, 보조 행동: 호박(#F59E0B) ▲, 반응: 보라(#A78BFA) ◆, 마법 슬롯: 하늘(#67E8F9).
class DockGroupHeader extends Control:
	## 스킬 설명 창이 쓰는 자원별 7×6 도트 기호. 글자 하나가 1 논리 px이다(#980).
	const SYMBOLS: Array[Array] = [
		[".####..", "######.", "######.", "######.", "######.", ".####.."],
		["...#...", "..###..", "..###..", ".#####.", ".#####.", "#######"],
		["...#...", "..###..", ".#####.", ".#####.", "..###..", "...#..."],
	]
	## 이름표의 9×9 도트 기호. 남은 것은 채우고 쓴 것은 테두리만 그린다.
	const TAB_SYMBOLS: Array[Array] = [
		["...###...", ".#######.", ".#######.", "#########", "#########", "#########", ".#######.", ".#######.", "...###..."],
		["....#....", "....#....", "...###...", "...###...", "..#####..", "..#####..", ".#######.", ".#######.", "#########"],
		["....#....", "...###...", "..#####..", ".#######.", "#########", ".#######.", "..#####..", "...###...", "....#...."],
	]
	const SYMBOL_SIZE: int = 9
	const SYMBOL_STEP: int = 12
	## Galmuri11은 12px 격자 글꼴이라 12에서 획 굵기가 고르다.
	const TAB_FONT_SIZE: int = 12
	const TAB_PAD: int = 4
	const TAB_FACE: Color = Color("161a22")
	const SPENT_EDGE: Color = Color("3a4354")
	const SPENT_COLOR: Color = Color("6e7787")
	var group_boxes: Array[HBoxContainer] = []
	## tab_rects의 패시브 이름표 번호. 자원을 쓰지 않아 기호가 없고 띠가 회색이다.
	const PASSIVE_TAB: int = -2
	var spell_slots: Label
	var passives: Control
	var remaining: Array[int] = [1, 1, 1]
	var capacities: Array[int] = [1, 1, 1]
	var ally_turn: bool = true

	func _init() -> void:
		name = "DockHeader"
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(0.0, float(DOCK_HEADER_HEIGHT))

	## 이름표만 클릭을 막는다. 가려서 보이지 않는 칸이 눌리지 않게 하고, 이름표 사이의 빈 자리는 전장에 넘긴다.
	func _has_point(point: Vector2) -> bool:
		return tab_rects().values().any(func(rect: Rect2) -> bool: return rect.has_point(point))

	## 기호 count개와 이름을 담는 이름표 폭.
	func tab_width(text: String, count: int) -> float:
		var font: Font = get_theme_font("font", "Label")
		return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAB_FONT_SIZE).x) + float(count * SYMBOL_STEP + TAB_PAD * 2)

	## 지금 보이는 이름표의 자리. 칸보다 넓은 마지막 이름표는 독 오른쪽 끝에 맞추고, 앞 이름표와는 겹치지 않는다.
	func tab_rects() -> Dictionary[int, Rect2]:
		var rects: Dictionary[int, Rect2] = {}
		var end: float = 0.0
		if passives != null and passives.visible:
			rects[PASSIVE_TAB] = Rect2(_left_of(passives) - 1.0, 0.0, tab_width(tr("패시브"), 0), size.y + 1.0)
			end = rects[PASSIVE_TAB].end.x
		if spell_slots != null and spell_slots.visible:
			var spell_rect: Rect2 = Rect2(maxf(_left_of(spell_slots) - 1.0, end), 0.0, tab_width(tr("마법"), 0), size.y + 1.0)
			rects[-1] = spell_rect
			end = spell_rect.end.x
		var names: Array[String] = [tr("행동"), tr("보조 행동"), tr("반응")]
		for index: int in range(group_boxes.size()):
			var box: HBoxContainer = group_boxes[index]
			if not box.visible or box.size.x <= 0.0:
				continue
			var width: float = tab_width(names[index], maxi(capacities[index], 1))
			var x: float = maxf(minf(_left_of(box) - 1.0, size.x - width), end)
			rects[index] = Rect2(x, 0.0, width, size.y + 1.0)
			end = x + width
		return rects

	func _left_of(control: Control) -> float:
		return control.global_position.x - global_position.x

	func _draw() -> void:
		var names: Array[String] = [tr("행동"), tr("보조 행동"), tr("반응")]
		var rects: Dictionary[int, Rect2] = tab_rects()
		for index: int in rects:
			var rect: Rect2 = rects[index]
			if index == PASSIVE_TAB:
				_draw_tab(rect, tr("패시브"), 0, SPENT_EDGE, TEXT_PRIMARY)
				continue
			if index < 0:
				_draw_tab(rect, tr("마법"), 0, SPELL_SLOT_COLOR if ally_turn else SPENT_COLOR, TEXT_PRIMARY)
				continue
			var capacity: int = maxi(capacities[index], 1)
			var left: int = clampi(remaining[index], 0, capacity)
			var color: Color = RESOURCE_COLORS[index] if ally_turn and left > 0 else SPENT_COLOR
			_draw_tab(rect, names[index], capacity, color if left > 0 else SPENT_EDGE, TEXT_PRIMARY if left > 0 else SPENT_COLOR)
			for pip: int in range(capacity):
				draw_symbol(self, index, pip < left, rect.position + Vector2(TAB_PAD + pip * SYMBOL_STEP, 6.0), color)

	## 어두운 판과 위 2px 색 띠. 아래 테두리는 독 본체의 테두리와 겹친다.
	func _draw_tab(rect: Rect2, text: String, symbols: int, edge: Color, text_color: Color) -> void:
		draw_rect(rect, COST_OUTLINE_COLOR)
		draw_rect(rect.grow_individual(-1.0, -1.0, -1.0, 0.0), TAB_FACE)
		draw_rect(Rect2(rect.position + Vector2.ONE, Vector2(rect.size.x - 2.0, 2.0)), edge)
		draw_string(get_theme_font("font", "Label"), rect.position + Vector2(TAB_PAD + symbols * SYMBOL_STEP, 15.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TAB_FONT_SIZE, text_color)

	## 이름표의 자원 기호 하나를 item의 at 자리에 찍는다. 튜토리얼 안내 창도 같은 기호를 쓴다.
	static func draw_symbol(item: CanvasItem, resource: int, filled: bool, at: Vector2, color: Color) -> void:
		var rows: Array = TAB_SYMBOLS[resource]
		for y: int in range(SYMBOL_SIZE):
			for x: int in range(SYMBOL_SIZE):
				if rows[y][x] == "#" and (filled or _is_edge(rows, x, y)):
					item.draw_rect(Rect2(at + Vector2(x, y), Vector2.ONE), color)

	static func _is_edge(rows: Array, x: int, y: int) -> bool:
		return (x == 0 or y == 0 or x == SYMBOL_SIZE - 1 or y == SYMBOL_SIZE - 1
			or rows[y][x - 1] != "#" or rows[y][x + 1] != "#" or rows[y - 1][x] != "#" or rows[y + 1][x] != "#")


## 확인 창 모양은 프로젝트 공용 테마에서 가져온다(#262).
const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
## 강조·포커스 단일 색(#907·#909).
const FOCUS_COLOR: Color = Color("e5a952")
## 자원 그룹 색: 행동(#4ADE80), 보조 행동(#F59E0B), 반응(#A78BFA).
const RESOURCE_COLORS: Array[Color] = [Color("4ade80"), Color("f59e0b"), Color("a78bfa")]
## 행동·보조 행동·반응 기호(RESOURCE_COLORS와 같은 순서).
const COST_SYMBOLS: Array[String] = ["●", "▲", "◆"]
const COST_EMPTY_SYMBOLS: Array[String] = ["○", "△", "◇"]
const COST_OUTLINE_COLOR: Color = Color("090b0e")
## 마법 슬롯 기호와 색(마법사 문서 「마법 슬롯」 표시). 스킬 독의 슬롯 칸과 슬롯을 쓰는 버튼의 비용 기호가 같이 쓴다.
const SPELL_SLOT_SYMBOL: String = "★"
const SPELL_SLOT_EMPTY_SYMBOL: String = "☆"
const SPELL_SLOT_COLOR: Color = Color("67e8f9")
## 스킬 칸 단축키와 남은 횟수의 도트 숫자. 외곽선이 그림에 들어 있다(`draw_ui_frames.py`).
const SLOT_DIGITS: Font = preload("res://scenes/ui/art/frames/slot_digits.png")
const SLOT_DIGITS_SIZE: int = 8
const USES_COLOR: Color = Color("ffe59a")
const USES_EMPTY_COLOR: Color = Color("be5a64")
## 어두운 석재 슬롯·패널 팔레트 토큰(#907·#909).
const TEXT_PRIMARY: Color = Color("f2e9d8")
const TEXT_SECONDARY: Color = Color("9aa3b2")
const TEAM_ENEMY_COLOR: Color = CombatUnit.TEAM_ENEMY_COLOR
## 결과 창(#1083): 문장 그림·빛·글자 색·테두리를 결과마다 바꾼다. 그림은 `draw_result_art.py`가 찍는다.
const RESULT_ART: String = "res://scenes/ui/art/result/%s.png"
const RESULT_COLORS: Dictionary[String, Color] = {
	"victory": Color("e5a952"), "defeat": Color("be5a64"), "graduated": Color("ffe59a"),
}
const RESULT_MARGIN: Vector2 = Vector2(12, 14)
## 쓰러진 유닛 줄이 없을 때의 결과 창 높이와, 화면 가운데에서 창·문장·빛의 위 끝까지(battle.tscn의 자리).
const RESULT_HEIGHT: float = 112.0
const RESULT_TOP: float = -34.0
const EMBLEM_TOP: float = -69.0
const GLOW_TOP: float = -92.0
## 결과 창에 그림으로 보이는 아이템의 수. 넘으면 나머지를 `+n`으로 적는다.
const RESULT_ITEMS: int = 5
## 하단 1줄 스킬 독 고정 픽셀 예산(#910).
const SLOT_SIZE: int = 28
const SLOT_GAP: int = 2
const GROUP_GAP: int = 6
const DOCK_PAD_X: int = 4
const DOCK_PAD_Y: int = 2
const DOCK_BODY_HEIGHT: int = 32
const DOCK_HEADER_HEIGHT: int = 17
const DOCK_TOTAL_HEIGHT: int = 49
const DOCK_SAFETY_GAP: int = 12
const DOCK_MAX_SLOTS: int = 16
const HOTKEY_MAX: int = 9
## 한 전투의 기록 상한(#962). 넘으면 오래된 줄부터 버린다.
const LOG_MAX_LINES: int = 200
## 접힌 기록은 방금 일어난 일 두 개만 보여 맵과 유닛을 가리지 않는다. 긴 기록이 줄을 바꿔도 세 줄을 넘지 않는다.
const LOG_COLLAPSED_ENTRIES: int = 2
const LOG_COLLAPSED_LINES: int = 3
## 펼친 기록(전체)의 위 끝. 펼친 유닛 정보의 아래 끝(y 226)과 겹치지 않는다.
const LOG_EXPANDED_TOP: float = -134.0
const ENEMY_TURN_COLOR: Color = Color("ff8a80")
const LOG_SHADOW_COLOR: Color = Color(Color("090b0e"), 0.85)
## 기록 뒤의 어두운 판과 안쪽 여백. 밝은 지형이나 유닛 위에서도 글자가 4.5:1을 넘는다.
const LOG_FACE_COLOR: Color = Color("0d0f14e0")
const REFLEX_BANNER_TOP: float = 56.0
const LOG_WIDTH: float = 240.0
const REACTION_DIALOG_SIZE: Vector2i = Vector2i(280, 90)
## 묻는 창을 옮길 때 화면 끝에서 떨어뜨리는 거리.
const DIALOG_MARGIN: int = 8
const LOG_PADDING: Vector2 = Vector2(4.0, 2.0)
## 상세 창 왼쪽 끝과 화면 오른쪽 여백(논리 px).
const DETAILS_LEFT: float = 202.0
const DETAILS_MARGIN: float = 6.0
## 유닛 정보 칸에 보이는 얼굴의 한 변(논리 px).
const UNIT_CARD_FACE: int = 24
## 호버 설명의 왼쪽 여백·대상과의 간격. 640×360 기준 고정값이다(#555, #910). 최대 폭은 HoverTooltip.MAX_WIDTH, 스킬 설명 창은 CARD_MAX_WIDTH다.
const TOOLTIP_LEFT: int = 8
const TOOLTIP_GAP: int = 4
## 이동을 취소할 수 없을 때 버튼에 붙는 주사위 그림의 크기(논리 px).
const UNDO_DIE_SIZE: int = 16
## 이동을 취소하면 같은 자리에 일어나기 버튼이 나올 수 있다. 이 시간(밀리초) 안에 이어진 클릭은 받지 않는다.
const UNDO_CLICK_GUARD: int = 400
## 맵 설명과 가리킨 칸의 간격. 앞의 간격에 빈 자리가 없을 때만 다음 간격을 본다.
const UNIT_TIP_GAPS: Array[int] = [TOOLTIP_GAP, 28, 52]

var _shown_order: Array[CombatUnit] = []
## 순서 띠가 마지막으로 보여 준 현재 유닛. 차례가 바뀐 때만 띠를 움직이려고 기억한다.
var _shown_current: CombatUnit
## 스킬 설명을 고정할 수 있는 차례의 유닛. 바뀌면 고정을 푼다.
var _pin_turn: CombatUnit
## 유닛 정보 칸의 유닛과, 마우스가 머무는 동안 대신 보이는 유닛(peek_unit).
var _unit_shown: CombatUnit
var _peeked: CombatUnit
var _portraits: Dictionary[CombatUnit, Button] = {}
var _order_moves: Dictionary[CombatUnit, Vector2] = {}
var _order_tween: Tween
var _order_revision: int = 0
var _actions: Dictionary[String, Button] = {}
# 지금 보이는 모든 스킬 버튼(행동·보조·반응). 좌우 방향키·D-pad가 왼쪽부터 이 순서를 쓴다.
var _action_slots: Array[Button] = []
# 숫자 키 1~9에 묶이는 버튼(행동 + 보조 앞 9칸, 패시브·반응 제외).
var _hotkey_slots: Array[Button] = []
var _badges: Dictionary[String, Label] = {}
var _hotkeys: Dictionary[String, Label] = {}
var _costs: Dictionary[String, HBoxContainer] = {}
var _containers: Array[HBoxContainer] = []
var _dock_header: DockGroupHeader
var _dock_body: PanelContainer
var _dock_row: HBoxContainer
var _passive_group: HBoxContainer
# 스킬 독 맨 왼쪽의 패시브 칸(#457, #910). 숫자 키에서 제외한다.
var _passives: Dictionary[String, Button] = {}
## 마법사의 남은 마법 슬롯 칸(★★☆). 슬롯을 쓰는 스킬이 있는 유닛에게만 보인다.
var spell_slot_label: Label = Label.new()
var _passive_dots: Dictionary[String, Label] = {}
var _ability_slots: Array[CombatUnitCard.AbilitySlot] = []
## 유닛 정보의 수치 칸. 키는 CombatUnit.STAT_IDS다.
var stat_cells: Dictionary[String, CombatUnitCard.StatCell] = {}
var _titles: Array[Label] = []
## 기록에서 편 색으로 보일 유닛 이름.
var _log_names: Dictionary[String, Color] = {}
var _log_lines: Array[String] = []
## `_log_lines`를 색과 굵기로 꾸민 줄과, 거기서 굴림식을 뺀 줄. 펼친 기록과 접힌 기록이 쓴다.
var _log_details: Array[String] = []
var _log_results: Array[String] = []
## `_log_lines`와 같은 순서로 각 줄이 쌓인 라운드.
var _log_rounds: Array[int] = []
var _log_expanded: bool = false
var _log_hovered: bool = false
var _log_face: StyleBoxFlat = StyleBoxFlat.new()
## 기록 높이를 줄 높이의 배수로 맞춰 맨 윗줄이 반쯤 잘리지 않게 한다.
var _log_line_height: float = 13.0
var _turns: CombatTurns
var _stats_expanded: bool = true
## 전투 준비 화면에서만 쓰는 값. 맵을 둘러보는 때라 접어 두어, 오른쪽 위의 적을 가리지 않는다.
var _staging_expanded: bool = false
var _current_act: int = 1
var _current_stage: int = 1
var _current_round: int = 1
var _current_enemy_turn: bool = false
var _is_staging: bool = false
var _threat_active: bool = false
var _status_buttons: Array[Button] = []
var _status_shown: Array[Dictionary] = []
var _status_display_text: String = ""
## 유닛 정보 칸의 적 스킬 줄. 능력치를 접어 두어도 보인다.
var enemy_skill_row: HFlowContainer = HFlowContainer.new()
var _enemy_skill_tips: PackedStringArray = []
var _enemy_skill_buttons: Array[Button] = []
# 기본 툴팁 창 대신 같은 HUD의 최상단에 설명을 그린다.
var _tooltip: HoverTooltip = HoverTooltip.new()
## 스킬 버튼 설명을 지연 생성할 때 쓰는 마지막 refresh_actions의 상태(#840).
var _tip_actions: CombatActions
var _tip_actor: CombatUnit
## 고른 동작이 없는 기본 상태인지. 이때만 버튼 호버가 이동한 뒤 닿는 거리의 외곽선을 그린다(#976).
var _tip_default: bool = false
var _cover_tooltip: PanelContainer
## 겨눈 적 아래의 명중률 표. 보이는 동안 오른쪽 위 안내 줄은 숨긴다.
var aim_tag: CombatAimTag = CombatAimTag.new()
## 휩쓸기처럼 여러 적을 겨눌 때 적마다 붙는 작은 표.
var _chance_tags: Array[CombatAimTag] = []
## 쉰 유닛 위에 붙는 까닭(넘어짐·기절 등).
var note_tag: CombatAimTag = CombatAimTag.new()
## 겨눈 상자·바위벽의 남은 내구도. 유닛 카드 아래 안내 줄은 그대로 보인다.
var prop_tag: CombatAimTag = CombatAimTag.new()
var _showing_move: bool = false
var _cover_tooltip_label: Label
## 유닛 위 상태 아이콘 호버 설명(#963). 아이콘은 전장에 그리므로 battle이 그 화면 영역에 이 빈 Control을 옮기고,
## HUD 툴팁(HoverTooltip)과 같은 지연·모양으로 띄운다.
var _status_tip_anchor: Control = Control.new()
## 맵 위 유닛의 호버 설명을 HUD 설명(_tooltip)으로 띄우는 보이지 않는 대상.
var _unit_tip_anchor: Control = Control.new()
var _unit_tip_bodies: Array[Rect2] = []
## 맵 설명이 피할 고정 자리(Array[Rect2]를 돌려준다). 튜토리얼이 안내 창을 더한다.
var unit_tip_obstacles: Callable = panel_rects
## 지금 설명을 둔 자리의 번호(_beside_unit_tip_anchor의 차례).
var _unit_tip_place: int = 0
var _status_tooltip: HoverTooltip = HoverTooltip.new()
var _aiming: bool = false
var reaction_dialog: ConfirmationDialog = ConfirmationDialog.new()
## 확인 창의 글. 첫 줄에 두 유닛의 초상을 함께 그린다. dialog_text는 화면 읽기용으로 같은 글을 갖는다.
var _reaction_text: RichTextLabel = RichTextLabel.new()
## 확인 창 첫 줄에 초상으로 보이는 반응할 유닛과 그 상대. 모르면 비어 있다.
var _reaction_units: Array[CombatUnit] = []
## 반사신경 비모달 안내 배너(#824). 맵 클릭을 막지 않고 후보 칸 선택과 넘기기를 안내한다.
var reflex_banner: PanelContainer = PanelContainer.new()
var _reflex_prompt_label: Label = Label.new()
var _reflex_portrait: TextureRect = UiType.icon(null, 32.0)
## 반응이 처음 뜰 때만 질문 아래에 붙는 한 줄 설명.
var _reflex_lesson_label: Label = UiType.note("")
var reflex_skip_button: Button = Button.new()
## 기름에서 넘어진 아군이 자기 턴에 이동력을 내고 일어나는 버튼(#500 2a). 턴 종료 버튼 바로 위에 둔다.
var stand_button: Button = Button.new()
var undo_button: Button = HoverTooltip.HoverButton.new()
var _undo_clicked_at: int = -UNDO_CLICK_GUARD
## 상단 좌측 3막 런 트랙 배지와 [T] 적 공격 범위 토글 버튼(#910).
var top_left_badge: PanelContainer = PanelContainer.new()
## 왼쪽 위 칸 바로 아래의 가진 골드(#1165). 0이면 숨긴다. 첫 전투에 쓸 일 없는 숫자를 보이지 않는다.
var gold_badge: PanelContainer = PanelContainer.new()
var gold_amount: GoldAmount = GoldAmount.new()
var run_track: CombatRunTrack = CombatRunTrack.new()
## 런 트랙 옆의 `준비`·`N라운드`·`승리`·`패배`.
var round_state_label: Label = Label.new()
## 막이 시작될 때 잠깐 뜨는 막 이름과 스테이지 칸.
var act_card: CombatActCard = CombatActCard.new()
var threat_button: Button = HoverTooltip.HoverButton.new()
var menu_button: Button = Button.new()
## 결과 창의 어두운 막이 `menu_button`을 덮으므로, 막 위 같은 자리에 하나 더 둔다.
var result_menu_button: Button = Button.new()
var speed_hint: Label = Label.new()
## 상단 우측 유닛 정보의 초상·능력치 접기 버튼·접히는 능력치(#910).
var unit_portrait: TextureRect = TextureRect.new()
var _portrait_tile: PanelContainer = PanelContainer.new()
## 유닛 정보 칸의 얼굴 뒤에 까는 편 색 틀. 키는 아군인지다.
var _portrait_frames: Dictionary[bool, StyleBoxTexture] = {}
var stats_toggle_button: Button = Button.new()
var stats_details_box: VBoxContainer = VBoxContainer.new()
## 유닛 정보와 동작 안내 사이의 집중 칸.
var concentration_panel: CombatConcentrationPanel = CombatConcentrationPanel.new()
## 결과 창에 보이는 쓰러진 유닛과 까닭(_show_fallen).
var _fallen_box: VBoxContainer = VBoxContainer.new()
var _fallen_grid: GridContainer = GridContainer.new()
var _fallen_shown: Dictionary[CombatUnit, String] = {}
## 결과 창에 보이는 이번 전투로 얻은 것(show_gains).
var _gains_box: VBoxContainer = VBoxContainer.new()
var _gains_shown: Array = []
## 우측 하단 접힘 로그의 펼침 버튼(≡, #910).
var log_toggle_button: Button = Button.new()
## 전투 시작 전 지도 준비 하단 막대와 시작 버튼.
var staging_bar: HBoxContainer
var start_button: Button
## 유닛 패널의 AC와 팔랑크스 상태를 위치로 계산한다. 없으면 유닛 AC만 보인다.
var grid: CombatGrid
## 선 칸이 거는 효과를 유닛 정보에 보인다. 없으면 유닛에 걸린 것만 보인다.
var grounds: CombatGrounds

@onready var round_label: Label = $Round
@onready var progress_label: Label = $Progress
@onready var order_bar: HBoxContainer = $OrderScroll/OrderBar
@onready var unit_label: Label = $UnitDetails/UnitPanel/Info/CurrentUnit
@onready var ability_grid: GridContainer = $UnitDetails/UnitPanel/Info/Abilities
@onready var status_row: HFlowContainer = $UnitDetails/UnitPanel/Info/StatusRow
@onready var health_bar: ProgressBar = $UnitDetails/UnitPanel/Info/Health
## 유닛 정보 HP 막대의 방어막 구간.
var shield_bar: ShieldBar = ShieldBar.new()
@onready var end_button: Button = $EndTurn
## 행동이 남은 턴 종료를 한 번 더 묻는 창과 다시 묻지 않기 칸.
var end_turn_dialog: ConfirmationDialog = ConfirmationDialog.new()
var skip_end_turn_check: CheckBox = CheckBox.new()
var _end_turn_text: Label = Label.new()
## 집중이 끝나는 동작을 실행하기 전에 한 번 묻는 창.
var concentration_dialog: ConfirmationDialog = ConfirmationDialog.new()
var _concentration_rows: VBoxContainer = UiType.column([], 2)
## 창의 단추마다 끝낼 집중. 첫 단추는 확인 버튼이고, 끝내는 방법이 둘이면 두 번째 단추가 더 보인다.
var _concentration_choices: Array[Array] = []
var _second_choice: Button
@onready var preview_label: CombatActionNoteView = $UnitDetails/AttackPreview
@onready var action_bar: VBoxContainer = $Skills/Groups
@onready var message_label: RichTextLabel = $CombatLog/Message
@onready var result_label: Label = $Result/Panel/Contents/Outcome
@onready var result_button: Button = $Result/Panel/Contents/Confirm


## 고정 28px 슬롯 기준 독 본체 폭을 계산한다(#910).
static func dock_body_width(group_counts: Array[int]) -> int:
	var non_empty: int = 0
	var width: int = DOCK_PAD_X * 2
	for count: int in group_counts:
		if count <= 0:
			continue
		if non_empty > 0:
			width += GROUP_GAP
		width += count * SLOT_SIZE + maxi(count - 1, 0) * SLOT_GAP
		non_empty += 1
	return width


## 스킬 바에서 action을 고르는 버튼. 자리 번호가 아니라 동작 이름으로 찾는다.
func action_button(action: String) -> Button:
	return _actions[action]


func is_reaction_open() -> bool:
	return reaction_dialog.visible or reflex_banner.visible


func is_end_turn_open() -> bool:
	return end_turn_dialog.visible


## 턴 종료나 집중을 묻는 창이 열려 있는지.
func is_question_open() -> bool:
	return is_end_turn_open() or concentration_dialog.visible


func _build_concentration_dialog() -> void:
	concentration_dialog.name = "ConcentrationCheck"
	concentration_dialog.theme = UI_THEME
	concentration_dialog.cancel_button_text = tr("취소")
	concentration_dialog.dialog_hide_on_ok = false
	concentration_dialog.get_label().hide()
	concentration_dialog.add_child(_concentration_rows)
	concentration_dialog.add_child(SpaceBlocker.new())
	_second_choice = concentration_dialog.add_button("", true, "second")
	concentration_dialog.confirmed.connect(func() -> void: _answer_concentration(_concentration_choices[0]))
	concentration_dialog.custom_action.connect(func(_action: StringName) -> void: _answer_concentration(_concentration_choices[1]))
	concentration_dialog.canceled.connect(func() -> void: _answer_concentration([]))
	UiText.prepare_dialog(concentration_dialog)
	add_child(concentration_dialog)
	UiText.shade_behind(concentration_dialog)


## action을 실행하면 끝나는 집중을 알리고 한 번 묻는다. breaks는 CombatActionRules.concentration_breaks다.
## 끝내는 방법이 하나면 확인 하나로 끝나고, 둘이면 어느 것을 끝낼지 단추로 고른다.
func ask_concentration(actor: CombatUnit, action: String, breaks: Array[Array]) -> void:
	_concentration_choices = breaks
	var choosing: bool = breaks.size() > 1
	concentration_dialog.title = tr("끝낼 집중 선택") if choosing else tr("집중이 끝납니다")
	for child: Node in _concentration_rows.get_children():
		_concentration_rows.remove_child(child)
		child.queue_free()
	for choice: Array in breaks:
		for skill: String in choice:
			var turns: int = actor.concentration_left(skill)
			_concentration_rows.add_child(UiType.row([UiType.icon(CombatActionRules.icon_of(skill), 18.0),
				UiType.value(CombatActionRules.NAMES[skill]), UiType.body(tr("%d턴 남음") % turns)], 4))
	concentration_dialog.ok_button_text = (tr("%s 끝내기") % CombatActionRules.NAMES[breaks[0][0]] if choosing
		else tr("끝내고 이동") if action in CombatActionRules.MOVE_ACTIONS else tr("끝내고 사용"))
	_second_choice.visible = choosing
	if choosing:
		_second_choice.text = tr("%s 끝내기") % CombatActionRules.NAMES[breaks[1][0]]
	concentration_dialog.exclusive = true
	concentration_dialog.popup_centered(Vector2i(200, 60))
	# 대상을 누르던 손이 이어져 바로 확인되지 않게 `취소`를 기본 선택한다.
	concentration_dialog.get_cancel_button().grab_focus()


func _answer_concentration(ended: Array) -> void:
	concentration_dialog.exclusive = false
	concentration_dialog.hide()
	concentration_answered.emit(ended)


func _build_end_turn_dialog() -> void:
	end_turn_dialog.name = "EndTurnCheck"
	end_turn_dialog.theme = UI_THEME
	end_turn_dialog.title = tr("턴 종료 확인")
	end_turn_dialog.ok_button_text = tr("턴 종료")
	end_turn_dialog.cancel_button_text = tr("취소")
	end_turn_dialog.dialog_hide_on_ok = false
	end_turn_dialog.get_label().hide()
	var content: VBoxContainer = VBoxContainer.new()
	end_turn_dialog.add_child(content)
	end_turn_dialog.add_child(SpaceBlocker.new())
	content.add_child(_end_turn_text)
	skip_end_turn_check.text = tr("더 이상 이 메시지를 띄우지 않음")
	content.add_child(skip_end_turn_check)
	end_turn_dialog.confirmed.connect(_confirm_end_turn)
	end_turn_dialog.canceled.connect(_close_end_turn)
	UiText.prepare_dialog(end_turn_dialog)
	add_child(end_turn_dialog)
	UiText.shade_behind(end_turn_dialog)


## unit이 때릴 수 있는 적을 두고 턴을 끝내려 할 때 한 번 더 묻는다. 연속 Enter로 넘어가지 않게 `취소`를 기본 선택한다.
func ask_end_turn(unit: CombatUnit) -> void:
	_end_turn_text.text = tr("%s의 행동이 남았습니다.\n턴을 종료하시겠습니까?") % unit.get_display_name()
	skip_end_turn_check.button_pressed = false
	end_turn_dialog.exclusive = true
	end_turn_dialog.popup_centered(Vector2i(280, 100))
	end_turn_dialog.get_cancel_button().grab_focus()


func _close_end_turn() -> void:
	# 접근성이 제거 중인 exclusive child에 포커스를 보내지 않게 한다(PauseMenu와 같다).
	end_turn_dialog.exclusive = false
	end_turn_dialog.hide()


func _confirm_end_turn() -> void:
	if skip_end_turn_check.button_pressed:
		GameSettings.set_end_turn_check(false)
	_close_end_turn()
	end_turn_confirmed.emit()


func is_result_open() -> bool:
	return $Result.visible


func is_stats_expanded() -> bool:
	return _staging_expanded if _is_staging else _stats_expanded


func set_stats_expanded(expanded: bool) -> void:
	if _is_staging:
		_staging_expanded = expanded
	else:
		_stats_expanded = expanded
	_refresh_stats()


func _refresh_stats() -> void:
	var expanded: bool = is_stats_expanded()
	stats_details_box.visible = expanded
	stats_toggle_button.text = "▴" if expanded else "▾"
	stats_toggle_button.accessibility_name = tr("능력치 접기") if expanded else tr("능력치 펼치기")
	_fit_details()


func is_log_expanded() -> bool:
	return _log_expanded


func set_log_expanded(expanded: bool) -> void:
	_log_expanded = expanded
	_refresh_log_view()


func log_lines() -> Array[String]:
	return _log_lines.duplicate()


func is_threat_active() -> bool:
	return _threat_active


func set_threat_active(active: bool) -> void:
	_threat_active = active
	threat_button.text = tr("[T] 적 범위 켜짐") if active else tr("[T] 적 공격 범위")
	UiFrames.paint_button(threat_button, "button_danger" if active else "button", 2)
	# 늘 누를 수 있는 버튼이라 밝은 글자다. 흐린 글자는 꺼진 버튼처럼 보인다.
	threat_button.add_theme_color_override("font_color", TEXT_PRIMARY)
	threat_button.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	threat_button.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)


func set_staging(waiting: bool) -> void:
	if _is_staging != waiting:
		_is_staging = waiting
		_staging_expanded = false
		_refresh_stats()
	staging_bar.visible = waiting
	if not waiting:
		act_card.dismiss()
	if waiting:
		round_label.text = tr("전투 준비")
	_refresh_run_track()
	$Skills.visible = not waiting
	$CombatLog.visible = not waiting
	end_button.visible = not waiting


func focus_start_battle() -> void:
	start_button.grab_focus()


## 전투 팝업이 피하는 자리. 고정 패널과 지금 떠 있는 호버 설명이다. 둘 다 맵 위에 그려져 팝업을 가린다.
func feedback_obstacles() -> Array[Rect2]:
	var result: Array[Rect2] = panel_rects()
	for tip: Control in [_tooltip, _status_tooltip, _cover_tooltip, aim_tag, prop_tag, note_tag] + _chance_tags:
		if tip.is_visible_in_tree():
			result.append(tip.get_global_rect())
	return result


## 지금 보이는 고정 패널과 고정한 스킬 설명의 자리. 잠깐 뜨는 호버 설명은 넣지 않는다.
func panel_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for panel: Control in [top_left_badge, gold_badge, $OrderScroll, $UnitDetails/UnitPanel, concentration_panel, $Skills, $CombatLog, $EndTurn, undo_button, stand_button, reflex_banner, _tooltip.pinned]:
		if panel.is_visible_in_tree():
			result.append(panel.get_global_rect())
	if preview_label.is_visible_in_tree() and not preview_label.text.is_empty():
		result.append(preview_label.get_global_rect())
	return result


## 고정한 스킬 설명. 고정하지 않았으면 숨어 있다.
func pinned_card() -> Control:
	return _tooltip.pinned


## 화면의 point가 고정한 스킬 설명 위인지. 그 아래 맵의 호버 표시를 끄는 데 쓴다.
func is_over_pinned(point: Vector2) -> bool:
	return _tooltip.pinned.is_visible_in_tree() and _tooltip.pinned.get_global_rect().has_point(point)


## 화면의 point가 맵을 가린 패널 위인지. 스킬 독의 이름표 사이와 턴 순서 초상의 옆은 맵이 보이고 눌리므로 넣지 않는다.
func is_over_panel(point: Vector2) -> bool:
	if is_over_pinned(point) or dock_rects().any(func(rect: Rect2) -> bool: return rect.has_point(point)):
		return true
	var order: CombatTurnOrderScroll = $OrderScroll
	if order.is_visible_in_tree() and order.covers(order.get_global_transform().affine_inverse() * point):
		return true
	for panel: Control in [top_left_badge, gold_badge, $UnitDetails/UnitPanel, concentration_panel, $CombatLog, $EndTurn, undo_button, stand_button, reflex_banner]:
		if panel.is_visible_in_tree() and panel.get_global_rect().has_point(point):
			return true
	return false


## 자원 이름표(RESOURCE_COLORS의 순서)의 화면 자리. 보이지 않으면 빈 사각형이다.
func dock_tab_rect(resource: int) -> Rect2:
	var tab: Rect2 = _dock_header.tab_rects().get(resource, Rect2())
	return Rect2(_dock_header.global_position + tab.position, tab.size) if tab.has_area() else Rect2()


## 스킬 독이 실제로 가리는 자리. 이름표 사이는 비어 있어 전장이 보이고 눌린다.
func dock_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not ($Skills as Control).is_visible_in_tree():
		return rects
	rects.append(_dock_body.get_global_rect())
	for tab: Rect2 in _dock_header.tab_rects().values():
		rects.append(Rect2(_dock_header.global_position + tab.position, tab.size))
	return rects


func _ready() -> void:
	# 유닛 정보 패널의 HP 바는 초록이다. 맵 위 HP 바는 편 색이다(#1003).
	health_bar.add_theme_stylebox_override("fill", UiFrames.bar("bar_fill"))
	health_bar.add_theme_stylebox_override("background", UiFrames.bar("bar_trough"))
	# 기존 Round·Progress 라벨은 하위 테스트 호환용으로 값을 유지하되 화면 표시는 상단 좌측 런 트랙 배지가 맡는다.
	round_label.visible = false
	progress_label.visible = false
	_build_top_left_badge()
	_configure_order_strip()
	_configure_unit_card()
	_configure_end_and_stand()
	_configure_combat_log()
	aim_tag.obstacles = panel_rects
	add_child(aim_tag)
	note_tag.name = "NoteTag"
	note_tag.obstacles = panel_rects
	add_child(note_tag)
	prop_tag.name = "PropTag"
	prop_tag.obstacles = panel_rects
	add_child(prop_tag)
	# 호버 설명은 왼쪽 열(x 8, 최대 폭 240, 스킬 설명 창은 248) 전용이다. 스킬·패시브는 독 위, 초상은 상단 아래다(#555, #619, #910).
	# 유닛 정보 안의 수치·능력치·상태·적 스킬 설명은 그 칸 바로 아래다. "…"로 줄인 이름은 그 칸 바로 아래다(#964).
	_tooltip.place = func(target: Control, tooltip_size: Vector2) -> Vector2:
		var left: float = get_global_rect().position.x + TOOLTIP_LEFT
		if target == _unit_tip_anchor:
			return _beside_unit_tip_anchor(tooltip_size)
		if order_bar.is_ancestor_of(target):
			var top_end: float = maxf(
				($OrderScroll as Control).get_global_rect().end.y,
				top_left_badge.get_global_rect().end.y)
			return Vector2(left, top_end + TOOLTIP_GAP)
		if target == unit_label or target == gold_amount:
			var rect: Rect2 = (gold_badge if target == gold_amount else target).get_global_rect()
			return Vector2(rect.position.x, rect.end.y + TOOLTIP_GAP)
		if target == undo_button:
			var beside: Rect2 = undo_button.get_global_rect()
			return Vector2(minf(beside.position.x, get_global_rect().end.x - TOOLTIP_LEFT - tooltip_size.x), beside.position.y - TOOLTIP_GAP - tooltip_size.y)
		if target == threat_button:
			return Vector2(left, top_left_badge.get_global_rect().end.y + TOOLTIP_GAP)
		# 다른 수치나 상태를 덮지 않게 유닛 정보 바로 아래에 둔다.
		var card: Control = $UnitDetails/UnitPanel
		if card.is_ancestor_of(target):
			return Vector2(target.get_global_rect().position.x, card.get_global_rect().end.y + TOOLTIP_GAP)
		if concentration_panel.is_ancestor_of(target):
			return Vector2(concentration_panel.global_position.x - TOOLTIP_GAP - tooltip_size.x, target.global_position.y)
		return Vector2(left, ($Skills as Control).get_global_rect().position.y - TOOLTIP_GAP - tooltip_size.y)
	_tooltip.hidden_when = func() -> bool: return is_reaction_open() or is_question_open() or $Result.visible
	_tooltip.yields_when = func() -> bool: return _aiming and get_viewport().gui_get_hovered_control() == null
	_tooltip.key_taken = aim_tag.can_expand
	_tooltip.prepare = _build_stale_tooltip
	_tooltip.format = func(target: Control) -> String:
		if target == _unit_tip_anchor:
			return target.get_meta(&"tooltip_bbcode", "") as String
		_build_stale_tooltip(target)
		return _tooltip.headed_layers(target.tooltip_text)
	_tooltip.card = _skill_card
	add_child(_tooltip)
	_unit_tip_anchor.name = "UnitTipAnchor"
	_unit_tip_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_tip_anchor.focus_mode = Control.FOCUS_NONE
	add_child(_unit_tip_anchor)
	_tooltip.attach(_unit_tip_anchor)
	_cover_tooltip = PanelContainer.new()
	_cover_tooltip.name = "CoverTooltip"
	_cover_tooltip.theme_type_variation = &"HudPanel"
	_cover_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_tooltip.visible = false
	_cover_tooltip.z_index = 20
	_cover_tooltip_label = Label.new()
	_cover_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_tooltip_label.add_theme_color_override("font_color", Color("ff8a80"))
	_cover_tooltip.add_child(_cover_tooltip_label)
	add_child(_cover_tooltip)
	_status_tip_anchor.name = "StatusTipAnchor"
	_status_tip_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_tip_anchor.focus_mode = Control.FOCUS_NONE
	add_child(_status_tip_anchor)
	_status_tooltip.name = "StatusTooltip"
	_status_tooltip.hidden_when = func() -> bool: return is_reaction_open() or is_question_open() or $Result.visible
	_status_tooltip.format = func(target: Control) -> String: return target.get_meta(&"tooltip_bbcode", "") as String
	add_child(_status_tooltip)
	_status_tooltip.attach(_status_tip_anchor)
	end_button.pressed.connect(func() -> void: end_turn_requested.emit())
	result_button.pressed.connect(func() -> void: result_confirmed.emit())
	_build_fallen_box()
	_build_staging()
	_build_ability_slots()
	_build_skill_dock()
	add_child(reaction_dialog)
	reaction_dialog.theme = UI_THEME
	reaction_dialog.add_child(SpaceBlocker.new())
	reaction_dialog.dialog_autowrap = true
	reaction_dialog.get_label().hide()
	_reaction_text.bbcode_enabled = true
	_reaction_text.fit_content = true
	_reaction_text.add_theme_font_override("bold_font", CombatSkillCard.BOLD_FONT)
	_reaction_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 폭이 없으면 처음 열 때 한 글자씩 줄을 바꿔 창이 화면보다 길어진다.
	_reaction_text.custom_minimum_size.x = REACTION_DIALOG_SIZE.x - 20.0
	_reaction_text.size.x = _reaction_text.custom_minimum_size.x
	reaction_dialog.add_child(_reaction_text)
	reaction_dialog.dialog_hide_on_ok = false
	UiText.prepare_dialog(reaction_dialog)
	reaction_dialog.confirmed.connect(_finish_reaction.bind(true))
	reaction_dialog.canceled.connect(_finish_reaction.bind(false))
	_build_end_turn_dialog()
	_build_concentration_dialog()
	_build_reflex_banner()
	# 결과 창의 어두운 막이 코드로 붙인 배지·안내까지 모두 덮는다(#1083).
	move_child($Result, -1)


## 상단 좌측: 미니 3막 런 트랙 + 라운드 배지와 클릭 가능한 [T] 적 공격 범위 토글(#910).
func _build_top_left_badge() -> void:
	top_left_badge.name = "TopLeftBadge"
	top_left_badge.theme_type_variation = &"HudPanel"
	top_left_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_left_badge.offset_left = 6.0
	top_left_badge.offset_top = 6.0
	top_left_badge.offset_right = 6.0
	top_left_badge.offset_bottom = 6.0
	top_left_badge.grow_horizontal = Control.GROW_DIRECTION_END
	top_left_badge.grow_vertical = Control.GROW_DIRECTION_END
	var box: VBoxContainer = VBoxContainer.new()
	# 보스 칸이 글자 줄보다 1px 높다. 그만큼 줄 사이를 줄여 칸 전체의 높이를 지킨다.
	box.add_theme_constant_override("separation", 1)
	top_left_badge.add_child(box)
	var track_row: HBoxContainer = HBoxContainer.new()
	track_row.add_child(run_track)
	round_state_label.name = "RoundState"
	round_state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	round_state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	round_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	round_state_label.add_theme_color_override("font_color", TEXT_PRIMARY)
	track_row.add_child(round_state_label)
	box.add_child(track_row)
	threat_button.name = "ThreatToggle"
	threat_button.focus_mode = Control.FOCUS_NONE
	threat_button.custom_minimum_size = Vector2(0.0, 16.0)
	threat_button.pressed.connect(func() -> void: threat_toggled.emit())
	threat_button.tooltip_text = tr("적이 이동해 기본 공격할 수 있는 칸\n점프와 스킬은 제외")
	_tooltip.attach(threat_button)
	for button: Button in [menu_button, result_menu_button]:
		button.name = "MenuButton"
		button.text = tr("[Esc] 메뉴")
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0.0, 16.0)
		UiFrames.paint_button(button, "button", 2)
		button.add_theme_color_override("font_color", TEXT_PRIMARY)
		button.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
		button.pressed.connect(menu_requested.emit)
	$Result.add_child(result_menu_button)
	var tools: HBoxContainer = HBoxContainer.new()
	tools.add_theme_constant_override("separation", 2)
	threat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(threat_button)
	tools.add_child(menu_button)
	box.add_child(tools)
	tools.sort_children.connect(_place_result_menu)
	add_child(top_left_badge)
	gold_badge.name = "GoldBadge"
	gold_badge.theme_type_variation = &"HudPanel"
	gold_badge.add_child(gold_amount)
	gold_badge.hide()
	add_child(gold_badge)
	_tooltip.attach(gold_amount)
	add_child(act_card)
	set_threat_active(false)
	_refresh_run_track()


## 가진 골드. 화면을 갱신할 때마다 불리므로 같은 값이면 다시 그리지 않는다.
func show_gold(amount: int) -> void:
	if gold_amount.number.text == str(amount):
		return
	gold_badge.visible = amount > 0
	gold_amount.show_amount(amount)
	gold_badge.reset_size()
	gold_badge.position = top_left_badge.position + Vector2(0.0, top_left_badge.size.y + 2.0)


func _place_result_menu() -> void:
	result_menu_button.global_position = menu_button.global_position
	result_menu_button.size = menu_button.size


## 1막 첫 스테이지를 0으로 센 지금 스테이지.
func _stage_index() -> int:
	return (_current_act - 1) * CombatRunTrack.STAGES_PER_ACT + _current_stage - 1


func _refresh_run_track() -> void:
	run_track.show_acts([_current_act], _stage_index())
	round_state_label.text = tr("준비") if _is_staging else tr("%d라운드") % _current_round
	top_left_badge.reset_size()
	_refresh_turn_owner()


## 적 턴에는 잠긴 턴 종료 버튼이 누구의 턴인지 글로 알리고, 그 위에 빠르게 보는 키를 보인다.
func _refresh_turn_owner() -> void:
	var enemy_turn: bool = _current_enemy_turn and not _is_staging
	end_button.text = tr("적 턴") if enemy_turn else tr("턴 종료")
	if enemy_turn:
		end_button.add_theme_color_override("font_disabled_color", ENEMY_TURN_COLOR)
	else:
		end_button.remove_theme_color_override("font_disabled_color")
	speed_hint.text = tr("[Space] 빨리 보기")
	speed_hint.visible = enemy_turn


## 상단 중앙: 축소 턴 순서 초상 띠(#910). 기존 왼쪽 위 배치와 구분선을 대체한다.
func _configure_order_strip() -> void:
	var scroll: ScrollContainer = $OrderScroll as ScrollContainer
	scroll.anchor_left = 0.5
	scroll.anchor_right = 0.5
	scroll.anchor_top = 0.0
	scroll.anchor_bottom = 0.0
	scroll.offset_left = -138.0
	scroll.offset_right = 114.0
	scroll.offset_top = 6.0
	scroll.offset_bottom = 50.0
	# 방향키로 가려진 초상에 가면 따라가서 포커스 표시가 보이게 한다.
	scroll.follow_focus = true
	order_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	order_bar.add_theme_constant_override("separation", 4)
	($OrderDivider as Control).visible = false
	# 기본 회색 8px 막대 대신 테마의 얇은 어두운 막대를 써서 바가 44 논리px를 넘지 않게 한다(#960).
	scroll.get_h_scroll_bar().theme_type_variation = &"OrderScrollBar"
	order_bar.sort_children.connect(_fit_order_strip.bind(scroll.offset_right))


## 초상이 넘치면 바 오른쪽 끝을 처음 다 들어가지 않는 초상 앞에서 끊어 반쯤 잘린 초상을 보이지 않는다(#960).
## 넘치지 않으면 원래 폭이다. 스크롤해서 보이는 중간 위치는 맞추지 않는다.
func _fit_order_strip(full_right: float) -> void:
	var scroll: Control = $OrderScroll as Control
	scroll.offset_right = scroll.offset_left + _order_strip_width(full_right - scroll.offset_left)


## 같은 묶음이면 초상 사이 틈까지, 다른 묶음이면 앞 묶음 테두리 끝까지 보이는 폭.
func _order_strip_width(limit: float) -> float:
	var edge: float = 0.0
	for panel: Control in order_bar.get_children():
		var box: HBoxContainer = panel.get_child(0) as HBoxContainer
		var style: StyleBox = panel.get_theme_stylebox("panel")
		var x: float = panel.position.x + style.get_margin(SIDE_LEFT)
		for button: Control in box.get_children():
			var end: float = x + button.get_combined_minimum_size().x
			if end > limit:
				return minf(limit, minf(x, edge))
			edge = end + style.get_margin(SIDE_RIGHT)
			x = end + box.get_theme_constant("separation")
	return limit


## 상단 우측 유닛 정보: 얼굴·이름·HP, 수치 두 줄, 능력치 두 줄, 걸린 효과, 적의 스킬(#910).
func _configure_unit_card() -> void:
	var details: VBoxContainer = $UnitDetails as VBoxContainer
	details.anchor_left = 1.0
	details.anchor_right = 1.0
	details.anchor_top = 0.0
	details.anchor_bottom = 0.0
	details.offset_left = -DETAILS_LEFT
	details.offset_right = -DETAILS_MARGIN
	details.offset_top = 6.0
	details.offset_bottom = 6.0
	details.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	details.grow_vertical = Control.GROW_DIRECTION_END
	# 유닛을 바꿔 볼 때마다 창의 크기가 달라지지 않게 폭을 고정한다. HP가 세 자리인 보스만 조금 더 넓다.
	($UnitDetails/UnitPanel as Control).custom_minimum_size.x = DETAILS_LEFT - DETAILS_MARGIN
	var info: VBoxContainer = $UnitDetails/UnitPanel/Info as VBoxContainer
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.name = "HeaderRow"
	header_row.add_theme_constant_override("separation", 4)
	info.add_child(header_row)
	info.move_child(header_row, 0)
	unit_portrait.name = "Portrait"
	unit_portrait.material = preload("res://scenes/combat/art/pixel_art.tres")
	unit_portrait.custom_minimum_size = Vector2.ONE * UNIT_CARD_FACE
	unit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	unit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	unit_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for is_ally: bool in [true, false]:
		# 틀은 얼굴 바깥 2 논리 px에 그려 이름과 HP의 자리를 밀지 않는다.
		_portrait_frames[is_ally] = UiFrames.box("portrait_ally" if is_ally else "portrait_enemy").duplicate() as StyleBoxTexture
		_portrait_frames[is_ally].set_expand_margin_all(2.0)
	_portrait_tile.name = "PortraitTile"
	_portrait_tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_tile.add_child(unit_portrait)
	header_row.add_child(_portrait_tile)
	var header_right: VBoxContainer = VBoxContainer.new()
	header_right.name = "HeaderRight"
	header_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_right.add_theme_constant_override("separation", 2)
	header_row.add_child(header_right)
	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.name = "TitleRow"
	title_row.add_theme_constant_override("separation", 4)
	header_right.add_child(title_row)
	unit_label.reparent(title_row)
	unit_label.theme_type_variation = &"ValueLabel"
	unit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 긴 이름은 "…"로 줄이고 마우스를 올리면 전체 이름을 보인다(#964).
	unit_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tooltip.attach(unit_label)
	stats_toggle_button.name = "StatsToggle"
	stats_toggle_button.focus_mode = Control.FOCUS_NONE
	stats_toggle_button.custom_minimum_size = Vector2(0.0, 15.0)
	UiFrames.paint_button(stats_toggle_button, "button", 4)
	stats_toggle_button.add_theme_color_override("font_color", TEXT_PRIMARY)
	stats_toggle_button.pressed.connect(func() -> void: set_stats_expanded(not is_stats_expanded()))
	title_row.add_child(stats_toggle_button)
	var stat_titles: Dictionary[String, String] = {"hp": "HP", "ac": "AC", "movement": tr("이동력"), "attack": tr("명중"), "range": tr("사거리")}
	for stat_id: String in CombatUnit.STAT_IDS:
		stat_cells[stat_id] = CombatUnitCard.StatCell.new(stat_id, stat_titles[stat_id])
		_tooltip.attach(stat_cells[stat_id])
	# HP 막대와 수를 한 줄에 둔다. 남은 양과 정확한 수를 한 번에 읽는다.
	var health_row: HBoxContainer = UiType.row([], 4)
	health_row.name = "HealthRow"
	header_right.add_child(health_row)
	health_bar.reparent(health_row)
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_row.add_child(stat_cells["hp"])
	health_bar.add_child(shield_bar)
	# 두 칸씩 두 줄이라 이름과 수가 세로로 맞는다.
	var stat_grid: GridContainer = GridContainer.new()
	stat_grid.name = "StatGrid"
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 4)
	stat_grid.add_theme_constant_override("v_separation", 0)
	for stat_id: String in ["ac", "attack", "movement", "range"]:
		stat_cells[stat_id].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_grid.add_child(stat_cells[stat_id])
	info.add_child(stat_grid)
	info.add_child(stats_details_box)
	enemy_skill_row.name = "EnemySkills"
	enemy_skill_row.add_theme_constant_override("h_separation", 2)
	enemy_skill_row.add_theme_constant_override("v_separation", 2)
	enemy_skill_row.hide()
	stats_details_box.name = "StatsDetails"
	stats_details_box.add_theme_constant_override("separation", 2)
	ability_grid.reparent(stats_details_box)
	# 걸린 효과와 적의 스킬은 능력치를 접어 두어도 보인다.
	info.move_child(status_row, -1)
	info.add_child(enemy_skill_row)
	_refresh_stats()
	concentration_panel.attach_tooltip = _tooltip.attach
	details.add_child(concentration_panel)
	details.move_child(concentration_panel, ($UnitDetails/UnitPanel as Control).get_index() + 1)
	details.resized.connect(_yield_log_to_details)
	details.reset_size()


## 우측 하단 턴 종료 버튼(독 본체와 같은 높이 32px)과 일어나기 버튼을 배치한다(#910).
func _configure_end_and_stand() -> void:
	end_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# 영어 "Enemy Turn"(85px)도 들어가는 폭이라 턴이 바뀌어도 버튼이 움직이지 않는다.
	end_button.offset_left = -92.0
	end_button.offset_right = -6.0
	end_button.offset_top = -38.0
	end_button.offset_bottom = -6.0
	end_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	end_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# 일어나기 버튼은 아군 턴에만 나오므로 적 턴에는 그 자리가 빈다.
	speed_hint.name = "SpeedHint"
	speed_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	speed_hint.offset_left = end_button.offset_left
	speed_hint.offset_right = end_button.offset_right
	speed_hint.offset_top = -56.0
	speed_hint.offset_bottom = -40.0
	speed_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_hint.add_theme_color_override("font_color", TEXT_PRIMARY)
	speed_hint.add_theme_color_override("font_shadow_color", LOG_SHADOW_COLOR)
	speed_hint.add_theme_constant_override("shadow_offset_x", 1)
	speed_hint.add_theme_constant_override("shadow_offset_y", 1)
	speed_hint.hide()
	add_child(speed_hint)
	_configure_undo()
	stand_button.name = "StandUp"
	stand_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	stand_button.offset_left = -124.0
	stand_button.offset_right = -6.0
	stand_button.offset_bottom = -42.0
	stand_button.offset_top = -64.0
	stand_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stand_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stand_button.visible = false
	stand_button.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - _undo_clicked_at >= UNDO_CLICK_GUARD:
			action_selected.emit("stand_up"))
	add_child(stand_button)


## 턴 종료 바로 위의 이동 취소. 취소할 이동이 있거나 주사위를 굴려 취소할 수 없게 된 바로 뒤에만 보인다.
## 스킬 독은 장비가 많으면 턴 종료 옆까지 길어져 옆에는 둘 수 없다.
func _configure_undo() -> void:
	undo_button.name = "UndoMove"
	undo_button.focus_mode = Control.FOCUS_NONE
	undo_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	undo_button.offset_left = end_button.offset_left
	undo_button.offset_right = end_button.offset_right
	undo_button.offset_bottom = -42.0
	undo_button.offset_top = -64.0
	undo_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	undo_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	undo_button.custom_minimum_size = Vector2(undo_button.offset_right - undo_button.offset_left, undo_button.offset_bottom - undo_button.offset_top)
	undo_button.add_theme_constant_override("icon_max_width", UNDO_DIE_SIZE)
	UiFrames.paint_button(undo_button, "button", 2)
	# 누를 수 없을 때는 까닭을 알리는 자리라 그림과 글이 읽혀야 한다.
	undo_button.add_theme_color_override("font_disabled_color", TEXT_SECONDARY)
	undo_button.add_theme_color_override("icon_disabled_color", Color.WHITE)
	# 소리는 단축키와 함께 전투 화면이 낸다.
	undo_button.set_meta(&"press_cue", &"")
	undo_button.pressed.connect(func() -> void:
		_undo_clicked_at = Time.get_ticks_msec()
		undo_requested.emit())
	undo_button.hide()
	add_child(undo_button)
	_tooltip.attach(undo_button)


## 이동 취소 버튼. locked면 주사위 그림으로 까닭을 보인다. 굴려서 넘어졌으면 그 자리에 일어나기 버튼이 나온다.
func show_undo(available: bool, locked: bool) -> void:
	undo_button.visible = (available or locked) and not stand_button.visible
	undo_button.disabled = locked
	undo_button.icon = DiceArt.badge(20) if locked else null
	undo_button.text = tr("취소 불가") if locked else tr("[Z] 이동 취소")
	undo_button.tooltip_text = (tr("취소 불가\n이동하며 주사위를 굴림") if locked
		else tr("이동 취소\n마지막 이동을 되돌림") + HoverTooltip.DETAIL_BREAK + tr("주사위 굴림, 공격, 스킬, 턴 종료 뒤에는 취소 불가"))
	undo_button.reset_size()
	_refresh_log_position()


## 우측 하단 턴 종료 위의 기록과 ≡ 펼침(#910, #962). 맵을 덜 가리게 틀 없이 어두운 판만 깐다.
func _configure_combat_log() -> void:
	var log_panel: PanelContainer = $CombatLog as PanelContainer
	# 능력치를 펼치고 상태가 많으면 유닛 카드가 기록까지 내려온다. 카드가 위에 있어야 상태 설명을 볼 수 있다.
	move_child($UnitDetails, log_panel.get_index())
	log_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log_face.bg_color = LOG_FACE_COLOR
	_log_face.content_margin_left = LOG_PADDING.x
	_log_face.content_margin_right = LOG_PADDING.x
	_log_face.content_margin_top = LOG_PADDING.y
	_log_face.content_margin_bottom = LOG_PADDING.y
	log_panel.add_theme_stylebox_override("panel", _log_face)
	log_panel.mouse_entered.connect(_set_log_hovered.bind(true))
	log_panel.mouse_exited.connect(_set_log_hovered.bind(false))
	var log_row: HBoxContainer = HBoxContainer.new()
	log_row.name = "LogRow"
	log_row.add_theme_constant_override("separation", 4)
	log_panel.add_child(log_row)
	message_label.reparent(log_row)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# 휠 스크롤을 받되 나머지 입력은 패널로 넘긴다.
	message_label.mouse_filter = Control.MOUSE_FILTER_PASS
	message_label.fit_content = false
	message_label.scroll_active = true
	message_label.scroll_following = true
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiText.keep_words(message_label)
	message_label.add_theme_font_override("bold_font", CombatSkillCard.BOLD_FONT)
	message_label.clip_contents = true
	message_label.add_theme_color_override("font_shadow_color", LOG_SHADOW_COLOR)
	message_label.add_theme_constant_override("shadow_offset_x", 1)
	message_label.add_theme_constant_override("shadow_offset_y", 1)
	_log_line_height = (message_label.get_theme_font("normal_font").get_height(message_label.get_theme_font_size("normal_font_size"))
		+ message_label.get_theme_constant("line_separation"))
	log_toggle_button.name = "LogToggle"
	log_toggle_button.text = "≡"
	log_toggle_button.accessibility_name = tr("전투 로그 펼치기")
	log_toggle_button.custom_minimum_size = Vector2(18.0, 18.0)
	log_toggle_button.size_flags_vertical = Control.SIZE_SHRINK_END
	log_toggle_button.focus_mode = Control.FOCUS_NONE
	UiFrames.paint_button(log_toggle_button, "button", 2)
	log_toggle_button.add_theme_color_override("font_color", TEXT_PRIMARY)
	log_toggle_button.pressed.connect(func() -> void: set_log_expanded(not _log_expanded))
	log_row.add_child(log_toggle_button)
	_refresh_log_view()


func _set_log_hovered(hovered: bool) -> void:
	if _log_hovered != hovered:
		_log_hovered = hovered
		_refresh_log_view()


func _log_round() -> int:
	return _turns.round_number if _turns != null else _current_round


func _refresh_log_position() -> void:
	var log_panel: PanelContainer = $CombatLog as PanelContainer
	var open: bool = _log_expanded or _log_hovered
	var bottom: float = -68.0 if stand_button.visible or undo_button.visible else -float(DOCK_TOTAL_HEIGHT) - 8.0
	var max_lines: float = floorf((bottom - LOG_EXPANDED_TOP) / _log_line_height)
	var height: float = max_lines * _log_line_height
	if not open:
		# 굵은 글자가 든 줄은 보통 줄보다 조금 높다. 그만큼 더해 윗줄이 잘리지 않게 한다.
		height = maxf(clampi(message_label.get_line_count(), 1, LOG_COLLAPSED_LINES) * _log_line_height, message_label.get_content_height())
	# 최소 크기를 먼저 바꿔야 접을 때 이전 높이로 늘어난 채 남지 않는다.
	# 판의 여백과 ≡ 버튼(18, 간격 4)을 뺀 폭을 글자 칸이 쓴다.
	message_label.custom_minimum_size = Vector2(LOG_WIDTH - LOG_PADDING.x * 2.0 - 22.0, height)
	# 기록이 없으면 판도 그리지 않는다.
	_log_face.draw_center = not _log_lines.is_empty()
	log_panel.offset_left = -LOG_WIDTH - 6.0
	log_panel.offset_right = -6.0
	log_panel.offset_bottom = bottom
	log_panel.offset_top = bottom - height - LOG_PADDING.y * 2.0
	log_panel.reset_size()
	_yield_log_to_details()


## 집중 칸과 조준 설명까지 쌓이면 유닛 카드 줄이 접힌 기록을 반쯤 덮는다. 잘린 글이 남지 않게 그동안 기록을 감춘다. 올리거나 펼치면 보인다.
func _yield_log_to_details() -> void:
	var log_panel: Control = $CombatLog as Control
	var covered: bool = ($UnitDetails as Control).get_global_rect().intersects(log_panel.get_global_rect())
	log_panel.modulate.a = 0.0 if covered and not _log_expanded and not _log_hovered else 1.0


## 접힌 기록은 글자만 보이도록 스크롤 막대를 숨긴다. 투명하게만 하면 글이 넘칠 때 막대가 글자 칸 폭을 차지하므로
## 폭도 없앤다(#986). scroll_active를 끄면 마지막 줄을 따라가지 않아 막대 자체는 둔다.
func _show_log_scroll_bar(shown: bool) -> void:
	var bar: VScrollBar = message_label.get_v_scroll_bar()
	bar.modulate.a = 1.0 if shown else 0.0
	if shown:
		bar.remove_theme_stylebox_override("scroll")
	elif not bar.has_theme_stylebox_override("scroll"):
		bar.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())


## 접히면 방금 일어난 일의 결과만, 펼치면 굴림식까지 전체 기록을 라운드 머리줄과 함께 보인다. 지난 라운드일수록 흐리다.
func _refresh_log_view() -> void:
	var open: bool = _log_expanded or _log_hovered
	_show_log_scroll_bar(open)
	if open:
		var text: PackedStringArray = []
		var shown_round: int = -1
		for index: int in range(_log_lines.size()):
			if _log_rounds[index] != shown_round:
				shown_round = _log_rounds[index]
				text.append("[color=#%s]%s[/color]" % [TEXT_SECONDARY.to_html(false), tr("%d라운드") % shown_round])
			text.append(_faded_log(index, _log_details))
		message_label.text = "\n".join(text)
	else:
		# 줄바꿈으로 칸을 넘으면 오래된 기록부터 통째로 뺀다. 한 기록을 가운데에서 자르지 않는다.
		for first: int in range(maxi(0, _log_lines.size() - LOG_COLLAPSED_ENTRIES), _log_lines.size() + 1):
			var recent: PackedStringArray = []
			for index: int in range(first, _log_lines.size()):
				recent.append(_faded_log(index, _log_results))
			message_label.text = "\n".join(recent)
			if first >= _log_lines.size() - 1 or message_label.get_line_count() <= LOG_COLLAPSED_LINES:
				break
	_refresh_log_position()


func _faded_log(index: int, source: Array[String]) -> String:
	var faded: Color = TEXT_PRIMARY
	faded.a = maxf(0.6, 1.0 - 0.25 * float(_log_round() - _log_rounds[index]))
	return "[color=#%s]%s[/color]" % [faded.to_html(), source[index]]


## 반사신경 발동 시 맵 클릭을 막지 않는 비모달 안내 배너(#824).
func _build_reflex_banner() -> void:
	reflex_banner.name = "ReflexBanner"
	reflex_banner.theme_type_variation = &"HudPanel"
	# 유닛 정보 칸의 바로 왼쪽에 붙인다. 가운데에 두면 긴 글이 그 칸을 가린다.
	reflex_banner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	reflex_banner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	reflex_banner.offset_right = ($UnitDetails as Control).offset_left - TOOLTIP_GAP
	reflex_banner.offset_left = reflex_banner.offset_right
	reflex_banner.offset_top = REFLEX_BANNER_TOP
	reflex_banner.visible = false
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	reflex_banner.add_child(row)
	_reflex_portrait.name = "Portrait"
	row.add_child(_reflex_portrait)
	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.add_theme_constant_override("separation", 1)
	row.add_child(text_box)
	_reflex_prompt_label.name = "Prompt"
	_reflex_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_reflex_prompt_label)
	_reflex_lesson_label.name = "Lesson"
	_reflex_lesson_label.hide()
	text_box.add_child(_reflex_lesson_label)
	reflex_skip_button.name = "SkipReflex"
	reflex_skip_button.text = tr("[Esc] 넘기기")
	reflex_skip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reflex_skip_button.pressed.connect(_finish_reaction.bind(false))
	row.add_child(reflex_skip_button)
	add_child(reflex_banner)


## 전투 시작 전 지도 확인용 하단 막대와 시작 버튼.
func _build_staging() -> void:
	staging_bar = HBoxContainer.new()
	staging_bar.name = "Staging"
	staging_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	staging_bar.offset_left = 8
	staging_bar.offset_right = -8
	staging_bar.offset_top = -58
	staging_bar.offset_bottom = -8
	staging_bar.add_theme_constant_override("separation", 8)
	staging_bar.visible = false
	add_child(staging_bar)
	staging_bar.alignment = BoxContainer.ALIGNMENT_END
	start_button = Button.new()
	start_button.name = "StartBattle"
	start_button.text = tr("전투 시작")
	start_button.custom_minimum_size.x = 96
	start_button.pressed.connect(func() -> void: start_battle_requested.emit())
	staging_bar.add_child(start_button)


## 유닛 정보의 능력치 6칸을 만든다(#795, #824).
func _build_ability_slots() -> void:
	for index: int in range(CombatUnit.ABILITY_IDS.size()):
		var slot: CombatUnitCard.AbilitySlot = CombatUnitCard.AbilitySlot.new(index as CombatUnit.Ability)
		ability_grid.add_child(slot)
		_tooltip.attach(slot)
		_ability_slots.append(slot)


## 하단 1줄 스킬 독을 구성한다(#910).
## 바깥 $Skills는 투명 래퍼로 두고, 위에 17px 이름표(_dock_header)와 아래 32px 독 본체(_dock_body)를 쌓는다.
func _build_skill_dock() -> void:
	var skills: PanelContainer = $Skills as PanelContainer
	skills.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	skills.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	skills.offset_left = 6.0
	skills.offset_right = 6.0
	skills.offset_bottom = -6.0
	skills.offset_top = -float(DOCK_TOTAL_HEIGHT) - 6.0
	skills.grow_horizontal = Control.GROW_DIRECTION_END
	skills.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# 이름표 사이의 빈 자리는 전장 클릭을 막지 않는다. 이름표와 독 본체, 버튼은 입력을 받는다.
	skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_bar.add_theme_constant_override("separation", 0)
	_dock_header = DockGroupHeader.new()
	_dock_header.spell_slots = spell_slot_label
	action_bar.add_child(_dock_header)
	_dock_body = PanelContainer.new()
	_dock_body.name = "DockBody"
	_dock_body.add_theme_stylebox_override("panel", UiFrames.box("dock", DOCK_PAD_X, DOCK_PAD_Y))
	action_bar.add_child(_dock_body)
	_dock_row = HBoxContainer.new()
	_dock_row.name = "DockRow"
	_dock_row.add_theme_constant_override("separation", GROUP_GAP)
	_dock_body.add_child(_dock_row)
	_passive_group = HBoxContainer.new()
	_passive_group.name = "PassiveGroup"
	_passive_group.add_theme_constant_override("separation", SLOT_GAP)
	_dock_row.add_child(_passive_group)
	_dock_header.passives = _passive_group
	_build_passives()
	spell_slot_label.name = "SpellSlots"
	spell_slot_label.add_theme_font_size_override("font_size", 12)
	spell_slot_label.add_theme_color_override("font_color", SPELL_SLOT_COLOR)
	spell_slot_label.add_theme_color_override("font_outline_color", COST_OUTLINE_COLOR)
	spell_slot_label.add_theme_constant_override("outline_size", 1)
	spell_slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spell_slot_label.visible = false
	_dock_row.add_child(spell_slot_label)
	_tooltip.attach(spell_slot_label)
	for index: int in range(CombatActionRules.GROUPS.size()):
		var group_box: HBoxContainer = HBoxContainer.new()
		group_box.name = "Group%d" % index
		group_box.add_theme_constant_override("separation", SLOT_GAP)
		_dock_row.add_child(group_box)
		_containers.append(group_box)
		_dock_header.group_boxes.append(group_box)
		# 접근성·회귀 검사용 숨김 제목 라벨(자원 기호 문자열 유지).
		var title: Label = Label.new()
		title.visible = false
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dock_header.add_child(title)
		_titles.append(title)
		for action: String in CombatActionRules.GROUPS[index]:
			var button: Button = HoverTooltip.HoverButton.new()
			button.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
			button.icon = CombatActionRules.icon_of(action)
			button.material = preload("res://scenes/combat/art/pixel_art.tres")
			button.add_theme_constant_override("icon_max_width", CombatActionRules.ICON_SIZE)
			button.add_theme_color_override("icon_disabled_color", Color("8a939b"))
			button.accessibility_name = CombatActionRules.NAMES[action]
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			# 반응은 표시용이다. 자기 턴의 입력에는 연결하지 않는다.
			if index != 2:
				button.pressed.connect(func() -> void: action_selected.emit(action))
				button.mouse_entered.connect(func() -> void: action_hovered.emit(action))
				button.mouse_exited.connect(func() -> void: action_hovered.emit(""))
			group_box.add_child(button)
			button.set_meta(HoverTooltip.SKILL_META, action)
			_tooltip.attach(button)
			_actions[action] = button
			# 단축키(1~9)는 왼쪽 위의 회색 숫자다. 남은 횟수(오른쪽 위 노란 ×n)와 색과 모양이 다르다.
			var hotkey: Label = _slot_digits()
			hotkey.name = "Hotkey"
			hotkey.set_anchors_preset(Control.PRESET_TOP_LEFT)
			hotkey.offset_left = 1.0
			hotkey.offset_top = 1.0
			hotkey.add_theme_color_override("font_color", TEXT_SECONDARY)
			hotkey.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hotkey.visible = false
			button.add_child(hotkey)
			_hotkeys[action] = hotkey
			# 이름표의 자원 말고 더 쓰는 자원만 칸 오른쪽 아래에 기호로 표시한다.
			var cost: HBoxContainer = HBoxContainer.new()
			cost.add_theme_constant_override("separation", 1)
			cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cost.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			cost.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			cost.grow_vertical = Control.GROW_DIRECTION_BEGIN
			cost.offset_left = -2
			cost.offset_right = -2
			cost.offset_top = -1
			cost.offset_bottom = -1
			var marks: Array[int] = CombatActionRules.cost_marks(action)
			marks.erase(index)
			# 마법 슬롯을 쓰는 스킬은 자원 기호 뒤에 슬롯 기호(-1)를 붙인다.
			if action in CombatActionRules.SPELL_SLOT_ACTIONS:
				marks.append(-1)
			for mark: int in marks:
				var symbol: Label = Label.new()
				symbol.text = SPELL_SLOT_SYMBOL if mark < 0 else COST_SYMBOLS[mark]
				symbol.add_theme_font_size_override("font_size", 8)
				symbol.add_theme_color_override("font_color", SPELL_SLOT_COLOR if mark < 0 else RESOURCE_COLORS[mark])
				symbol.add_theme_color_override("font_outline_color", COST_OUTLINE_COLOR)
				symbol.add_theme_constant_override("outline_size", 1)
				symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
				cost.add_child(symbol)
			button.add_child(cost)
			_costs[action] = cost
			# 남은 횟수·물약 개수는 오른쪽 위의 ×n이다.
			var badge: Label = _slot_digits()
			badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			badge.offset_left = -2.0
			badge.offset_right = -2.0
			badge.offset_top = 1.0
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(badge)
			_badges[action] = badge


func _slot_digits() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override("font", SLOT_DIGITS)
	label.add_theme_font_size_override("font_size", SLOT_DIGITS_SIZE)
	return label


## 독 맨 왼쪽의 패시브 칸(28×28 고정, 숫자 키 1~9에서 제외, #910).
func _build_passives() -> void:
	for passive: String in CombatActionRules.PASSIVES:
		var button: Button = HoverTooltip.HoverButton.new()
		button.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		button.icon = CombatActionRules.passive_icon_of(passive)
		if button.icon == null:
			button.text = CombatActionRules.PASSIVE_NAMES[passive].left(1)
			button.add_theme_font_size_override("font_size", 12)
		else:
			button.material = preload("res://scenes/combat/art/pixel_art.tres")
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			# 원본의 두 화소가 화면의 한 논리 px라 그림이 뭉개지지 않는다.
			button.add_theme_constant_override("icon_max_width", int(button.icon.get_width() / 2.0))
			button.add_theme_color_override("icon_disabled_color", Color.WHITE)
		button.focus_mode = Control.FOCUS_NONE
		button.accessibility_name = CombatActionRules.PASSIVE_NAMES[passive]
		button.set_meta(HoverTooltip.SKILL_META, passive)
		if passive == "moving_shot":
			button.pressed.connect(func() -> void: action_selected.emit("moving_shot"))
		_passive_group.add_child(button)
		_tooltip.attach(button)
		_passives[passive] = button
		var dot: Label = Label.new()
		dot.text = "●"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.add_theme_font_size_override("font_size", 6)
		dot.add_theme_color_override("font_color", FOCUS_COLOR)
		button.add_child(dot)
		dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		dot.position.y -= 2
		_passive_dots[passive] = dot


## 패시브 칸을 갱신한다. 팔랑크스는 아군이 인접해 실제로 적용되는 동안만 강조한다.
func _refresh_passives(shown: CombatUnit) -> void:
	var any_visible: bool = false
	for passive: String in CombatActionRules.PASSIVES:
		var button: Button = _passives[passive]
		button.visible = shown != null and CombatActionRules.belongs_to(shown, passive)
		if not button.visible:
			continue
		any_visible = true
		button.tooltip_text = CombatActionRules.PASSIVE_NAMES[passive] + "\n" + CombatSkillGuide.summary(shown, passive)
		var on: bool = (passive == "phalanx" and grid != null and grid.phalanx_bonus(shown) > 0
			or passive == "moving_shot" and shown.moving_shot_ready)
		button.disabled = passive == "moving_shot" and not on
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			UiFrames.put(button, state, UiFrames.box("slot_selected" if on else "slot", 2, 1))
		button.add_theme_color_override("font_color", Color.WHITE)
		_passive_dots[passive].visible = on
	_passive_group.visible = any_visible
	# 이름표가 칸보다 넓은 언어에서도 옆 이름표를 밀지 않게 한다.
	_passive_group.custom_minimum_size.x = _dock_header.tab_width(tr("패시브"), 0) - float(GROUP_GAP)


func _refresh_spell_slots(shown: CombatUnit) -> void:
	spell_slot_label.visible = shown != null and CombatActionRules.uses_spell_slots(shown)
	if not spell_slot_label.visible:
		return
	var slots: int = CombatActionRules.SPELL_SLOTS
	var left: int = clampi(shown.spell_slots, 0, slots)
	spell_slot_label.text = SPELL_SLOT_SYMBOL.repeat(left) + SPELL_SLOT_EMPTY_SYMBOL.repeat(slots - left)
	# 이름표가 별보다 넓은 언어에서도 옆 그룹의 이름표와 겹치지 않게 한다.
	spell_slot_label.custom_minimum_size.x = _dock_header.tab_width(tr("마법"), 0) - float(GROUP_GAP)
	# 가진 스킬이 슬롯을 쓰는 곳만 적는다.
	var costs: PackedStringArray = []
	if CombatActionRules.belongs_to(shown, "rock_sled"):
		costs.append(CombatActionRules.NAMES["rock_sled"])
	if CombatActionRules.belongs_to(shown, "antlion"):
		costs.append(tr("개미지옥 1턴 늘리기"))
	if CombatActionRules.belongs_to(shown, "two_wells") and not shown.has_upgrade("two_wells"):
		costs.append(tr("두 번째 집중"))
	spell_slot_label.tooltip_text = tr("마법 슬롯 %d/%d\n1칸 소모: %s\n전투 시작 시 %d칸 회복") % [
		left, slots, ", ".join(costs), CombatActionRules.spell_slot_recovery(shown)]


func refresh_actions(actions: CombatActions, selected: String, last_ally: CombatUnit) -> void:
	var actor: CombatUnit = actions.turns.current_unit
	var shown: CombatUnit = actor if actor != null and actor.is_ally else last_ally
	var ally_turn: bool = actor != null and actor.is_ally
	var locked: bool = actions.busy or actions.is_over()
	var names: Array[String] = [tr("행동"), tr("보조 행동"), tr("반응")]
	_action_slots.clear()
	_hotkey_slots.clear()
	_tip_actions = actions
	_tip_actor = shown
	_tip_default = selected.is_empty()
	_refresh_passives(shown)
	_refresh_spell_slots(shown)
	concentration_panel.show_for(actor, actions, not locked)
	stand_button.visible = ally_turn and actor.fallen and not locked
	if stand_button.visible:
		var cost: int = CombatActionRules.standing_cost(actor.get_movement())
		stand_button.text = tr("일어나기 · 이동력 %d") % cost
		stand_button.disabled = actor.movement_left < cost
	_refresh_log_position()
	_dock_header.ally_turn = ally_turn
	for index: int in range(_containers.size()):
		if shown == null:
			_containers[index].visible = false
			continue
		var amounts: Array[int] = [shown.action_left, shown.bonus_action_left, shown.reaction_left]
		var capacities: Array[int] = [shown.action_capacity, shown.bonus_action_capacity, shown.reaction_capacity]
		var remaining: int = clampi(amounts[index], 0, capacities[index])
		_dock_header.remaining[index] = remaining
		_dock_header.capacities[index] = capacities[index]
		_titles[index].text = "%s %s" % [names[index],
			COST_SYMBOLS[index].repeat(remaining) + COST_EMPTY_SYMBOLS[index].repeat(capacities[index] - remaining)]
		_titles[index].modulate = Color.WHITE if ally_turn else Color("8a939b")
		var visible_count: int = 0
		for action: String in CombatActionRules.GROUPS[index]:
			var button: Button = _actions[action]
			# 물약류는 가진 종류만 보인다. 없는 종류는 꺼진 버튼이 아니라 숨긴다(#576).
			button.visible = (CombatActionRules.belongs_to(shown, action)
				and not (action in CombatActionRules.POTION_ITEM and CombatActionRules.uses_left(shown, action) == 0))
			button.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
			_hotkeys[action].visible = false
			if button.visible:
				visible_count += 1
				_action_slots.append(button)
				if index < 2 and _hotkey_slots.size() < HOTKEY_MAX:
					_hotkey_slots.append(button)
					_hotkeys[action].text = str(_hotkey_slots.size())
					_hotkeys[action].visible = true
					_hotkeys[action].modulate = Color.WHITE if ally_turn else Color("8a939b")
				button.icon = CombatActionRules.icon_of(action, shown)
				button.accessibility_name = CombatActionRules.name_of(action, shown)
				button.tooltip_text = button.accessibility_name
				button.set_meta(&"tooltip_stale_action", action)
			var active: bool = ally_turn and not locked and actions.can_use(actor, action)
			var uses: int = CombatActionRules.uses_left(shown, action)
			# 반응은 자기 턴에 누를 수 없지만, 적 턴에 쓸 수 있는지는 켜짐과 꺼짐으로 보인다.
			button.disabled = (not ally_turn or locked or not CombatActionRules.is_ready(shown, action)) if index == 2 else not active
			var frame: String = "slot_idle" if button.disabled else "slot_gold" if selected == action else "slot"
			UiFrames.put(button, "normal", UiFrames.box(frame, 2, 1))
			UiFrames.put(button, "hover", UiFrames.box(frame if button.disabled else frame + "_hover", 2, 1))
			UiFrames.put(button, "pressed", UiFrames.box(frame if button.disabled else "slot_pressed", 2, 1))
			UiFrames.put(button, "disabled", UiFrames.box("slot_idle", 2, 1))
			UiFrames.put(button, "focus", UiFrames.box("focus", 2, 1))
			# 마법 슬롯을 쓰는 스킬의 남은 횟수는 「마법」 이름표 아래 별과 같은 값이라 되풀이하지 않는다.
			_badges[action].visible = uses >= 0 and action not in CombatActionRules.SPELL_SLOT_ACTIONS
			_badges[action].text = "×%d" % uses
			_badges[action].add_theme_color_override("font_color", USES_COLOR if uses > 0 else USES_EMPTY_COLOR)
			_badges[action].reset_size()
			_costs[action].reset_size()
			_badges[action].modulate = Color.WHITE if ally_turn else Color("8a939b")
			_costs[action].modulate = Color.WHITE if not button.disabled else Color("8a939b")
			# 슬롯을 쓰지 않는 차례(강화한 바위 썰매의 첫 번째)에는 슬롯 기호를 뗀다. 슬롯 기호는 맨 뒤다.
			if action in CombatActionRules.SPELL_SLOT_ACTIONS:
				(_costs[action].get_child(-1) as Control).visible = CombatActionRules.spends_slot(shown, action)
			_costs[action].visible = _costs[action].get_child_count() > 0
		_containers[index].visible = visible_count > 0
	# 좌우 방향키·D-pad는 스킬 독의 모든 보이는 버튼(10번째 이후 보조·반응 포함)을 옮긴다.
	for index: int in range(_action_slots.size()):
		var button: Button = _action_slots[index]
		button.focus_neighbor_left = button.get_path_to(_action_slots[maxi(index - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(_action_slots[mini(index + 1, _action_slots.size() - 1)])
	end_button.disabled = not ally_turn or locked
	for button: Button in _portraits.values():
		button.disabled = button.disabled or locked
	($Skills as Control).reset_size()
	_dock_header.queue_redraw()
	_dock_header.queue_redraw.call_deferred()


## 숫자 키(press=true)는 행동·보조 앞 9칸(_hotkey_slots)만 고르고, 방향키 진입(press=false)은 _action_slots를 쓴다(#910).
func focus_action_slot(slot: int, press: bool) -> void:
	var pool: Array[Button] = _hotkey_slots if press else _action_slots
	if slot < 0 or slot >= pool.size():
		return
	var button: Button = pool[slot]
	button.grab_focus()
	if press and not button.disabled:
		button.pressed.emit()


## 스킬 버튼의 설명 평문. 화면에는 같은 내용을 CombatSkillCard로 보이고, 이 글은 접근성과 설명을 다시 만들 때를 아는 데 쓴다. 갱신 뒤 처음 읽을 때 만들고, 다음 갱신까지 그대로 쓴다.
func action_tooltip_text(action: String) -> String:
	var button: Button = _actions[action]
	_build_stale_tooltip(button)
	return button.tooltip_text


func _build_stale_tooltip(target: Control) -> void:
	if not target.has_meta(&"tooltip_stale_action"):
		return
	var action: String = target.get_meta(&"tooltip_stale_action") as String
	target.remove_meta(&"tooltip_stale_action")
	if _tip_actions == null or not is_instance_valid(_tip_actor):
		return
	target.tooltip_text = CombatActionRules.name_of(action, _tip_actor) + "\n" + action_details(_tip_actions, _tip_actor, action)
	var reach_note: String = _reach_note(action)
	if not reach_note.is_empty():
		target.tooltip_text += "\n" + reach_note


## 스킬·패시브 칸의 설명 창 내용(HoverTooltip.card).
func _skill_card(target: Control, expanded: bool, room: float) -> CombatSkillCard:
	if _tip_actions == null or not is_instance_valid(_tip_actor):
		return null
	var skill: String = target.get_meta(HoverTooltip.SKILL_META)
	var reason: String = "" if skill in CombatActionRules.PASSIVES else _tip_actions.unavailable_reason(_tip_actor, skill)
	# 고정한 창은 마우스가 칸을 떠나도 남는다. 그때는 맵에 외곽선이 없으므로 그 뜻도 적지 않는다.
	return CombatSkillCard.new(skill, _tip_actor, expanded, room, reason, _tip_actions.units, "" if expanded else _reach_note(skill))


## 버튼에 마우스를 올린 동안 맵에 그리는 외곽선이 지금 자리가 아니라 이동한 뒤의 거리임을 알리는 글. 외곽선이 없는 동작이면 비어 있다.
func _reach_note(skill: String) -> String:
	if not _tip_default or skill in CombatActionRules.PASSIVES or _tip_actions.attack_reach_cells(_tip_actor, skill).is_empty():
		return ""
	return tr("주황색: 이동하면 닿는 곳")


## 이름 뒤의 설명 평문. 효과, 쓸 수 없을 때만 그 이유, 사거리~횟수 세부, 용어 풀이 순서다(#620, #1115).
func action_details(actions: CombatActions, actor: CombatUnit, action: String) -> String:
	if actor == null:
		return ""
	var reason: String = actions.unavailable_reason(actor, action)
	var lines: Array[String] = []
	for part: String in [CombatSkillGuide.summary(actor, action), "" if reason.is_empty() else tr("지금 사용 불가: %s") % reason,
			CombatActionRules.details(actor, action, actions.units)]:
		if not part.is_empty():
			lines.append(part)
	for term: String in CombatSkillGuide.terms_in("\n".join(lines)):
		lines.append("%s: %s" % [term, CombatSkillGuide.TERMS[term]])
	return "\n".join(lines)


func add_log(message: String) -> void:
	_log_lines.append(message.replace("\n", " "))
	_log_details.append(CombatLogStyle.paint(message, _log_names))
	_log_results.append(_broken_at_dot(CombatLogStyle.paint(message, _log_names, false)))
	_log_rounds.append(_log_round())
	while _log_lines.size() > LOG_MAX_LINES:
		_log_lines.pop_front()
		_log_details.pop_front()
		_log_results.pop_front()
		_log_rounds.pop_front()
	_refresh_log_view()


## 한 줄에 다 들어가지 않는 기록은 마지막 ` · `에서 줄을 바꾼다. 가운뎃점이 줄 끝에 홀로 남지 않는다.
func _broken_at_dot(line: String) -> String:
	message_label.text = line
	var dot: int = line.rfind(" · ")
	return line if dot < 0 or message_label.get_line_count() < 2 else line.substr(0, dot) + "\n" + line.substr(dot + 3)


## reactor와 target이 있으면 창의 첫 줄(`이름 → 이름`)에 두 유닛의 초상을 함께 보인다.
func show_reaction(kind: String, prompt: String, _cells: Array[Vector2i] = [], reactor: CombatUnit = null, target: CombatUnit = null) -> void:
	_reaction_units.clear()
	if reactor != null and target != null:
		_reaction_units.assign([reactor, target])
	_reflex_lesson_label.hide()
	if kind == "reflex":
		hide_reaction()
		_reflex_prompt_label.text = prompt
		_reflex_portrait.visible = reactor != null
		_reflex_portrait.texture = CombatUnit.portrait_texture(reactor.get_art_id()) if reactor != null else null
		reflex_banner.visible = true
		_place_reflex_banner(reactor)
		# 반응을 고르는 동안에는 컨트롤러 Start처럼 메뉴를 열지 않는다. Esc는 반응을 넘긴다.
		menu_button.disabled = true
		return
	reflex_banner.visible = false
	reaction_dialog.title = tr("반격하시겠습니까?") if kind == "counter" else tr("기회 공격하시겠습니까?")
	_set_reaction_text(prompt)
	reaction_dialog.get_ok_button().text = tr("반격") if kind == "counter" else tr("공격")
	reaction_dialog.get_ok_button().visible = true
	reaction_dialog.get_cancel_button().text = tr("넘기기")
	reaction_dialog.exclusive = true
	reaction_dialog.popup_centered(REACTION_DIALOG_SIZE)
	reaction_dialog.position = _clear_of_fighters(Rect2i(reaction_dialog.position, reaction_dialog.size))


## 배너는 위쪽에 둔다. 피할 유닛과 옆 칸이 그 뒤에 있으면 아래 기록 칸의 왼쪽으로 내린다.
func _place_reflex_banner(reactor: CombatUnit) -> void:
	var size_needed: Vector2 = reflex_banner.get_combined_minimum_size()
	var view: Vector2 = get_viewport().get_visible_rect().size
	var right: float = ($UnitDetails as Control).offset_left - TOOLTIP_GAP
	var top: float = REFLEX_BANNER_TOP
	if reactor != null and reactor.is_inside_tree():
		var around: Rect2 = reactor.get_global_transform_with_canvas() * Rect2(-64, reactor.floor_offset_y - 48, 128, 80)
		if around.intersects(Rect2(Vector2(view.x + right - size_needed.x, top), size_needed)):
			right = -LOG_WIDTH - 6.0 - TOOLTIP_GAP
			top = view.y - DOCK_TOTAL_HEIGHT - 8.0 - size_needed.y
	# 아래에 두면 글이 늘어날 때 위로 자란다. 아래의 행동 칸을 덮지 않는다.
	var below: bool = top != REFLEX_BANNER_TOP
	reflex_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN if below else Control.GROW_DIRECTION_END
	if below:
		top += size_needed.y
	reflex_banner.offset_right = right
	reflex_banner.offset_left = right
	reflex_banner.offset_top = top
	reflex_banner.offset_bottom = top
	reflex_banner.reset_size()


## 반격과 기회 공격을 묻는 창이 싸우는 두 유닛을 덜 가리는 자리. 가운데에서 가까운 자리부터 본다.
func _clear_of_fighters(window: Rect2i) -> Vector2i:
	var view: Vector2i = Vector2i(get_viewport().get_visible_rect().size)
	var title: int = reaction_dialog.get_theme_constant("title_height", "Window")
	var room: Rect2i = Rect2i(DIALOG_MARGIN, DIALOG_MARGIN + title, view.x - window.size.x - DIALOG_MARGIN * 2, view.y - window.size.y - DIALOG_MARGIN * 2 - title)
	var best: Vector2i = window.position
	var least: float = INF
	for spot: Vector2i in [window.position, Vector2i(window.position.x, room.end.y), Vector2i(window.position.x, room.position.y),
			Vector2i(room.position.x, window.position.y), Vector2i(room.end.x, window.position.y),
			Vector2i(room.position.x, room.end.y), Vector2i(room.end.x, room.end.y), Vector2i(room.position.x, room.position.y)]:
		var shown: Rect2 = Rect2(spot - Vector2i(0, title), window.size + Vector2i(0, title))
		var hidden: float = 0.0
		for unit: CombatUnit in _reaction_units:
			var body: Rect2 = unit.get_global_transform_with_canvas() * Rect2(-16, unit.floor_offset_y - 48, 32, 54)
			hidden += shown.intersection(body).get_area()
		if hidden < least:
			least = hidden
			best = spot
	return best


func hide_reaction() -> void:
	# Godot 4.7.2 접근성은 창 제거 중에도 exclusive child에 포커스를 전달한다.
	reaction_dialog.exclusive = false
	reaction_dialog.hide()
	reflex_banner.visible = false
	menu_button.disabled = false


## 처음 뜬 반응이 언제 회복하는지 반사신경 배너에 한 줄로 알린다. 반격과 기회 공격은 질문 창이 늘 같은 말을 하므로 더하지 않는다.
func explain_reaction(lesson: String) -> void:
	if reflex_banner.visible:
		_reflex_lesson_label.text = lesson
		_reflex_lesson_label.show()


func _set_reaction_text(text: String) -> void:
	reaction_dialog.dialog_text = text
	var lines: PackedStringArray = text.split("\n")
	_reaction_text.clear()
	_reaction_text.push_paragraph(HORIZONTAL_ALIGNMENT_CENTER)
	if not _reaction_units.is_empty():
		for unit: CombatUnit in _reaction_units:
			if unit != _reaction_units[0]:
				_reaction_text.append_text("  →  ")
			_reaction_text.add_image(CombatUnit.portrait_texture(unit.get_art_id()), 32, 32)
			_reaction_text.append_text("\u00a0[b]%s[/b]" % HoverTooltip.paint(unit.get_short_name().replace(" ", "\u00a0"), HoverTooltip.BODY_COLOR))
		_reaction_text.append_text("\n")
		lines = lines.slice(1)
	_reaction_text.append_text(UiType.bold_numbers(HoverTooltip.paint("\n".join(lines), HoverTooltip.BODY_COLOR)))


func _hide_reaction() -> void:
	hide_reaction()


func _finish_reaction(use_reaction: bool) -> void:
	hide_reaction()
	reaction_selected.emit(use_reaction)


func begin_stage(act: int, stage: int) -> void:
	_order_revision += 1
	if _order_tween != null:
		_order_tween.kill()
	_order_moves.clear()
	_shown_order.clear()
	_current_act = act
	_current_stage = stage
	_current_round = 1
	_current_enemy_turn = false
	progress_label.text = tr("%d막 · %d스테이지") % [act, stage]
	_refresh_run_track()
	$Result.hide()
	hide_reaction()
	_log_lines.clear()
	_log_details.clear()
	_log_results.clear()
	_log_rounds.clear()
	_turns = null
	_refresh_log_view()
	result_button.show()


## 전멸했으면 fallen에 쓰러진 파티와 그 까닭을 담는다. 전투 포기는 비워 둔다.
func show_result(victory: bool, graduated: bool = false, locked: bool = false,
	fallen: Dictionary[CombatUnit, String] = {}, lost_round: int = _current_round) -> void:
	hide_reaction()
	var complete: bool = victory and graduated
	var outcome: String = "graduated" if complete else "victory" if victory else "defeat"
	result_label.text = tr("3막 졸업") if complete else tr("승리") if victory else tr("패배")
	# 전투가 끝난 뒤 갱신마다 불리므로 같은 색이면 덮어쓰지 않는다(#836).
	if result_label.get_theme_color("font_color") != RESULT_COLORS[outcome]:
		result_label.add_theme_color_override("font_color", RESULT_COLORS[outcome])
	($Result/Panel/Contents/Stage as Label).text = progress_label.text if victory else "%s · %s" % [
		progress_label.text, tr("%d라운드") % lost_round]
	_show_fallen(fallen)
	# 전멸·전투 포기는 진행이 남지 않는다(#1164).
	var note: Label = $Result/Panel/Contents/Note as Label
	note.visible = not victory
	note.text = tr("1막부터 다시 시작합니다.")
	UiFrames.put($Result/Panel as PanelContainer, "panel",
		UiFrames.box("accent_panel" if victory else "defeat_panel", RESULT_MARGIN.x, RESULT_MARGIN.y))
	($Result/Emblem as TextureRect).texture = load(RESULT_ART % outcome) as Texture2D
	($Result/Glow as TextureRect).texture = load(RESULT_ART % (outcome + "_glow")) as Texture2D
	result_button.text = tr("보상 확인") if victory and not complete else tr("타이틀로")
	# 졸업 화면에는 `타이틀로`만 둔다.
	result_menu_button.visible = not complete
	_place_result_menu()
	$Result.show()
	_center_result()
	result_button.grab_focus()
	result_button.disabled = locked


func _build_fallen_box() -> void:
	($Result/Panel as Control).custom_minimum_size = ($Result/Panel as Control).size
	_fallen_box.name = "Fallen"
	_fallen_box.hide()
	_fallen_grid.columns = 3
	_fallen_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fallen_grid.add_theme_constant_override("h_separation", 8)
	_fallen_grid.add_theme_constant_override("v_separation", 0)
	_fallen_box.add_child(_fallen_grid)
	$Result/Panel/Contents.add_child(_fallen_box)
	$Result/Panel/Contents.move_child(_fallen_box, $Result/Panel/Contents/Stage.get_index() + 1)
	_gains_box.name = "Gains"
	_gains_box.add_theme_constant_override("separation", 3)
	_gains_box.hide()
	$Result/Panel/Contents.add_child(_gains_box)
	$Result/Panel/Contents.move_child(_gains_box, $Result/Panel/Contents/Stage.get_index() + 1)


## 결과 창의 쓰러진 유닛 줄: 초상, 이름, 까닭. 같은 내용이면 다시 만들지 않는다.
func _show_fallen(fallen: Dictionary[CombatUnit, String]) -> void:
	if fallen == _fallen_shown:
		return
	_fallen_shown = fallen.duplicate()
	for child: Node in _fallen_grid.get_children():
		child.free()
	for unit: CombatUnit in fallen:
		var portrait: TextureRect = TextureRect.new()
		portrait.texture = CombatUnit.portrait_texture(unit.get_art_id())
		portrait.material = UiType.PIXEL_ART
		portrait.custom_minimum_size = Vector2(24.0, 24.0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_fallen_grid.add_child(portrait)
		var unit_name: Label = Label.new()
		unit_name.text = unit.get_display_name()
		unit_name.theme_type_variation = &"ValueLabel"
		_fallen_grid.add_child(unit_name)
		var cause: Label = Label.new()
		cause.text = fallen[unit]
		cause.add_theme_color_override("font_color", UiType.DIM_COLOR)
		_fallen_grid.add_child(cause)
	_fallen_box.visible = not fallen.is_empty()


## 결과 창에 이번 전투로 얻은 골드와 아이템, 캐릭터마다 받은 주사위 강화와 스킬 포인트를 그림과 숫자로 보인다. show_result()보다 먼저 부른다.
func show_gains(gold: int, items: Array[Texture2D], grown: Array[CombatUnit] = []) -> void:
	var gains: Array = [gold, items, grown]
	if gains == _gains_shown:
		return
	_gains_shown = [gold, items.duplicate(), grown.duplicate()]
	for child: Node in _gains_box.get_children():
		_gains_box.remove_child(child)
		child.free()
	var got: Array[Control] = []
	if gold > 0:
		var amount: GoldAmount = GoldAmount.new()
		amount.show_gain(gold)
		got.append(amount)
	for texture: Texture2D in items.slice(0, RESULT_ITEMS):
		got.append(UiType.icon(texture, CombatActionRules.ICON_SIZE))
	if items.size() > RESULT_ITEMS:
		got.append(UiType.value("+%d" % (items.size() - RESULT_ITEMS)))
	if not got.is_empty():
		_gains_box.add_child(UiType.row(got, 6))
	if not grown.is_empty():
		_gains_box.add_child(_growth_gains(grown))
	for line: Node in _gains_box.get_children():
		(line as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gains_box.visible = _gains_box.get_child_count() > 0


## 받은 캐릭터의 얼굴 옆에 정비에서 쓸 강화와 포인트를 적는다. 한 스테이지에 하나씩이다(#1223).
func _growth_gains(grown: Array[CombatUnit]) -> HBoxContainer:
	var faces: Array[Control] = []
	for unit: CombatUnit in grown:
		faces.append(ItemComparison.face(unit))
	var line: HBoxContainer = UiType.row([UiType.row(faces, 2)], 8)
	line.name = "GrowthGains"
	line.add_child(UiType.row([UiType.Glyph.new("up", UiType.GOOD_COLOR), UiType.body(tr("주사위 강화")), UiType.value("+1")], 4))
	line.add_child(UiType.row([UiType.Glyph.new("star", UiType.LIT_COLOR), UiType.body(tr("스킬 포인트")), UiType.value("+1")], 4))
	return line


## 얻은 것이나 쓰러진 유닛 줄만큼 창이 아래로 길어지면 그 절반을 문장과 함께 위로 올려 가운데에 둔다.
func _center_result() -> void:
	var panel: Control = $Result/Panel
	panel.reset_size()
	var lift: float = maxf(floorf((panel.size.y - RESULT_HEIGHT) / 2.0), 0.0)
	panel.position = Vector2(floorf((size.x - panel.size.x) / 2.0), size.y / 2.0 + RESULT_TOP - lift)
	($Result/Emblem as Control).position.y = size.y / 2.0 + EMBLEM_TOP - lift
	($Result/Glow as Control).position.y = size.y / 2.0 + GLOW_TOP - lift


func hide_result() -> void:
	$Result.hide()


func show_outcome(victory: bool) -> void:
	round_label.text = tr("승리") if victory else tr("패배")
	run_track.show_acts([_current_act], _stage_index() + int(victory))
	round_state_label.text = tr("승리") if victory else tr("패배")
	top_left_badge.reset_size()


## 표식·밀치기처럼 명중률 대신 보일 대상 안내.
func show_target_note(note: CombatActionNote) -> void:
	aim_tag.clear()
	preview_label.show_note(note)
	_refresh_preview_place()


## 겨눈 상자·바위벽의 남은 내구도를 물체 위에 적는다. prop이 없거나 깎이지 않는 바위면 숨긴다. units의 HP 바를 덮으면 물체 아래로 간다.
func show_prop_durability(prop: CombatGrid.Prop, map: CombatMap, units: Array[CombatUnit]) -> void:
	if prop == null or prop.kind == "rock":
		prop_tag.clear()
	else:
		prop_tag.bars = func() -> Array[Rect2]:
			var rects: Array[Rect2] = []
			for unit: CombatUnit in units:
				if is_instance_valid(unit) and unit.is_visible_in_tree():
					rects.append(unit.bar_screen_rect())
			return rects
		prop_tag.show_durability(prop.hit_points, prop.max_hit_points, map.prop_ends.bind(prop))


func show_move_mode(showing_move: bool) -> void:
	_showing_move = showing_move
	if showing_move:
		aim_tag.clear()
	_refresh_preview_place()


func _refresh_preview_place() -> void:
	preview_label.visible = not _showing_move and not aim_tag.visible and not preview_label.text.is_empty()


## 막힌 까닭. to_left면 마우스 왼쪽에 둔다. 쏘는 쪽에 두면 막힌 점줄을 덮는다.
func show_cover_reason(reason: String, screen_position: Vector2 = Vector2.INF, to_left: bool = false) -> void:
	if _cover_tooltip == null or reason.is_empty():
		hide_cover_reason()
		return
	_cover_tooltip_label.text = reason
	_cover_tooltip.reset_size()
	var tip_size: Vector2 = _cover_tooltip.get_combined_minimum_size()
	var view_size: Vector2 = get_viewport_rect().size
	var pos: Vector2 = screen_position + Vector2(-10 - tip_size.x if to_left else 10.0, -tip_size.y - 6) if screen_position != Vector2.INF else Vector2(8, 8)
	pos.x = clampf(pos.x, 4.0, maxf(4.0, view_size.x - tip_size.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, view_size.y - tip_size.y - 4.0))
	_cover_tooltip.position = pos
	_cover_tooltip.visible = true


func hide_cover_reason() -> void:
	if _cover_tooltip != null:
		_cover_tooltip.visible = false


## 상태 아이콘 칸(screen_rect, 화면 좌표)의 설명들을 띄운다. 설명마다 첫 줄을 강조한다(HUD 툴팁과 같은 색).
## in_place면 이미 떴거나 기다리는 설명을 숨기지 않고 글과 자리만 바꾼다. 마우스는 그대로인데 상태나 화면이 바뀐 경우다(#986).
## 그런 설명이 없으면 새로 띄운다.
func show_status_tip(tips: PackedStringArray, screen_rect: Rect2, in_place: bool = false) -> void:
	var text: String = "\n".join(tips)
	if _status_tip_anchor.tooltip_text == text and _status_tip_anchor.get_global_rect() == screen_rect:
		return
	var keep: bool = in_place and not _status_tip_anchor.tooltip_text.is_empty()
	if not keep:
		hide_status_tip()
	_status_tip_anchor.global_position = screen_rect.position
	_status_tip_anchor.size = screen_rect.size
	_status_tip_anchor.tooltip_text = text
	_status_tip_anchor.set_meta(&"tooltip_bbcode", "\n".join(Array(tips).map(HoverTooltip.headed)))
	if not keep:
		_status_tip_anchor.mouse_entered.emit()


func hide_status_tip() -> void:
	if not _status_tip_anchor.tooltip_text.is_empty():
		_status_tip_anchor.mouse_exited.emit()
		_status_tip_anchor.tooltip_text = ""


## 반응 안내나 결과 창이 상태 아이콘 설명을 가리는지.
func is_status_tip_blocked() -> bool:
	return _status_tooltip.hidden_when.call()


## 지금 띄웠거나 띄우려고 기다리는 상태 아이콘 설명. 없으면 빈 글이다.
func status_tip_text() -> String:
	return _status_tip_anchor.tooltip_text


## 동작을 골라 겨누는 중인지. 그동안 마우스가 맵 위에 있으면 설명이 대상을 가리지 않게 물러난다.
func set_aiming(aiming: bool) -> void:
	_aiming = aiming
	if aiming:
		hide_unit_tip()
		hide_status_tip()


func is_aiming() -> bool:
	return _aiming


## 맵 위 유닛이나 칸(화면 자리 spot)에 마우스를 올렸을 때의 설명. 그 옆에 띄우고 spot과 bodies(유닛들의 화면 자리)를 가리지 않는다.
## tips는 하나가 글 하나이고 첫 줄이 이름이다. details는 F를 누르면 그 아래에 펼친다.
## 키보드·컨트롤러로 연 버튼 설명은 빼앗지 않는다. 창이나 버튼 설명에 가려 사라졌으면 다시 부를 때 새로 띄운다.
func show_unit_tip(tips: PackedStringArray, details: PackedStringArray, spot: Rect2, bodies: Array[Rect2]) -> void:
	var text: String = "\n".join(tips)
	_unit_tip_anchor.global_position = spot.position
	_unit_tip_anchor.size = spot.size
	_unit_tip_bodies = bodies
	if _tooltip.is_active() and (_unit_tip_anchor.tooltip_text == text or not _tooltip.is_active(_unit_tip_anchor)):
		return
	hide_unit_tip()
	_unit_tip_anchor.tooltip_text = text
	_unit_tip_anchor.set_meta(&"tooltip_bbcode", "\n".join(Array(tips).map(
		func(tip: String) -> String: return HoverTooltip.headed(tip))))
	_unit_tip_anchor.set_meta(HoverTooltip.DETAIL_META, UiType.bold_numbers(HoverTooltip.paint("\n".join(details), HoverTooltip.BODY_COLOR)))
	_unit_tip_anchor.mouse_entered.emit()


## 가리킨 곳의 아래, 위, 오른쪽, 왼쪽 가운데 고정 패널과 유닛을 덮지 않는 첫 자리. 가운데를 먼저 보고 양 끝에 맞춘 자리를 본다.
## 바로 옆에 빈 자리가 없으면 조금 더 떨어진 자리를 본다.
## 모두 무언가를 덮으면 가리킨 곳, 패널, 유닛의 차례로 덜 덮는 자리다. 유닛이 지나가도 설명이 옮겨 다니지 않게, 지금 자리가 비어 있으면 그대로 둔다.
func _beside_unit_tip_anchor(tip_size: Vector2) -> Vector2:
	var spot: Rect2 = _unit_tip_anchor.get_global_rect()
	var room: Rect2 = _tooltip.room()
	var slack: Vector2 = spot.size - tip_size
	var places: Array[Vector2] = []
	for gap: int in UNIT_TIP_GAPS:
		for along: float in [0.5, 0.0, 1.0]:
			places.append(Vector2(spot.position.x + slack.x * along, spot.end.y + gap))
			places.append(Vector2(spot.position.x + slack.x * along, spot.position.y - gap - tip_size.y))
			places.append(Vector2(spot.end.x + gap, spot.position.y + slack.y * along))
			places.append(Vector2(spot.position.x - gap - tip_size.x, spot.position.y + slack.y * along))
	var panels: Array[Rect2] = unit_tip_obstacles.call()
	var best: int = -1
	var best_cost: float = INF
	for index: int in [_unit_tip_place] + range(places.size()):
		var at: Vector2 = places[index].clamp(room.position, (room.end - tip_size).max(room.position)).round()
		places[index] = at
		var rect: Rect2 = Rect2(at, tip_size)
		var cost: float = 10000.0 * float(rect.intersects(spot))
		for panel: Rect2 in panels:
			cost += 100.0 * float(rect.intersects(panel))
		for body: Rect2 in _unit_tip_bodies:
			cost += float(rect.intersects(body))
		if cost < best_cost:
			best_cost = cost
			best = index
		if cost == 0.0:
			break
	_unit_tip_place = best
	return places[best]


func hide_unit_tip() -> void:
	_unit_tip_place = 0
	if not _unit_tip_anchor.tooltip_text.is_empty():
		_unit_tip_anchor.mouse_exited.emit()
		_unit_tip_anchor.tooltip_text = ""


## 지금 띄웠거나 띄우려고 기다리는 유닛 호버 설명. 없으면 빈 글이다.
func unit_tip_text() -> String:
	return _unit_tip_anchor.tooltip_text


func refresh(turns: CombatTurns, has_available_action: bool) -> void:
	for unit: CombatUnit in turns.ordered_units:
		_log_names[unit.get_display_name()] = CombatLogStyle.ALLY_COLOR if unit.is_ally else CombatLogStyle.ENEMY_COLOR
	preview_label.text = ""
	_clear_chances()
	_refresh_preview_place()
	if _shown_order != turns.ordered_units:
		for unit: CombatUnit in _shown_order:
			if unit not in turns.ordered_units or (_order_tween != null and _order_tween.is_running()):
				prepare_order_rotation(_shown_order)
				break
		_build_portraits(turns)
	var current: CombatUnit = turns.current_unit
	# 고정한 설명은 그 유닛의 수치라, 차례가 넘어가거나 다른 아군으로 바꾸면 닫는다.
	if current != _pin_turn:
		_pin_turn = current
		_tooltip.unpin()
	end_button.disabled = current == null
	if current == null:
		round_label.text = tr("턴 종료")
		unit_label.text = tr("유닛 없음")
		_portrait_tile.hide()
		for cell: CombatUnitCard.StatCell in stat_cells.values():
			cell.hide()
		ability_grid.visible = false
		_clear_status_row()
		return
	_turns = turns
	if _current_round != turns.round_number:
		_current_round = turns.round_number
		_refresh_log_view()
	_current_enemy_turn = not current.is_ally
	round_label.text = tr("라운드 %d · %s") % [turns.round_number, tr("아군 턴 묶음") if current.is_ally else tr("적 턴 묶음 · Space: 빠르게")]
	_refresh_run_track()
	if current != _shown_current:
		_shown_current = current
		_scroll_to_current()
	show_unit(current)
	for unit: CombatUnit in _portraits:
		var button: Button = _portraits[unit]
		button.text = ""
		button.accessibility_name = unit.get_display_name()
		button.tooltip_text = _portrait_tip(unit)
		var in_group: bool = unit in turns.get_current_group()
		(button.get_node("PendingTurn") as Control).visible = (
			in_group and not turns.is_turn_started(unit) and not turns.is_turn_finished(unit))
		button.disabled = false
		# 면은 편이나 끝난 턴을, 테두리는 편·현재 묶음·조작 중을 뜻한다.
		var team: String = "ally" if unit.is_ally else "enemy"
		var finished: bool = turns.is_turn_finished(unit)
		var frame: String = "portrait_%s_done" % team if finished else "portrait_%s" % team
		if unit == current or in_group:
			frame = "portrait_%s_%s" % ["done" if finished else team, "current" if unit == current else "group"]
		for state: String in ["normal", "disabled", "pressed"]:
			UiFrames.put(button, state, UiFrames.box(frame, 2, 1))
		UiFrames.put(button, "hover", UiFrames.lit(frame, 2, 1))
	# 남은 동작이 없으면 턴 종료를 누를 차례라 황동색 프레임으로 바꾼다. 있으면 보통 버튼이다.
	UiFrames.paint_button(end_button, "button" if has_available_action else "button_prompt", 6)


## 순서 초상의 설명. 이름·HP·상태는 같은 때에 오른쪽 유닛 정보 칸에 보이므로 되풀이하지 않는다. 없으면 설명을 띄우지 않는다.
## 고철로봇만 켜지기 전부터 과부하의 조건과 효과, 물 칸 규칙을 읽는다(#503).
func _portrait_tip(unit: CombatUnit) -> String:
	return CombatActionRules.overload_text(unit)


func _ground_effects(unit: CombatUnit) -> Array[String]:
	var effects: Array[String] = []
	if grounds != null:
		effects = grounds.effects_on(unit)
	return effects


## 유닛 정보에 보이는 상태의 이름을 이은 글. 걸린 것이 없으면 비어 있다.
func status_text() -> String:
	return _status_display_text


## 유닛 패널 상태 줄에 표시 중인 개별 상태 호버 버튼 목록. 상태가 없으면 비어 있다(#796).
func status_buttons() -> Array[Button]:
	return _status_buttons.duplicate()


func _clear_status_row() -> void:
	for chip: Button in _status_buttons:
		chip.free()
	_status_buttons.clear()
	_status_shown = []
	_status_display_text = ""


func _make_tip_button(label: String, tooltip: String) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	button.text = label
	button.tooltip_text = tooltip
	button.accessibility_name = label
	button.focus_mode = Control.FOCUS_ALL
	UiFrames.paint_button(button, "button", 4)
	button.add_theme_stylebox_override("focus", UiFrames.box("focus", 4, 2))
	_tooltip.attach(button)
	return button


func _rebuild_status_row(entries: Array[Dictionary]) -> void:
	if entries != _status_shown:
		_clear_status_row()
		_status_shown = entries
		_add_status_chips(entries)
	status_row.visible = status_row.get_child_count() > 0
	_status_display_text = ", ".join(entries.map(func(entry: Dictionary) -> String: return entry["label"]))


## 적의 특성은 늘 있는 것이라 스킬 옆에 두고, 상태 줄에는 지금 걸린 것만 둔다. 아군의 특성은 상태 줄 끝에 온다.
func _add_status_chips(entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		var chip: CombatUnitCard.StatusChip = CombatUnitCard.StatusChip.new(entry)
		_tooltip.attach(chip)
		var beside_skills: bool = enemy_skill_row.visible and entry["group"] == CombatStatusClock.Group.TRAIT
		(enemy_skill_row if beside_skills else status_row).add_child(chip)
		_status_buttons.append(chip)


## 적이면 가진 스킬을 이름 버튼으로 보이고, 올리면 누구를 노리고 얼마나 아픈지 알린다. 같은 내용이면 다시 만들지 않는다.
func _rebuild_enemy_skills(unit: CombatUnit) -> void:
	var skills: Array[String] = CombatSkillGuide.enemy_skills(unit)
	var tips: PackedStringArray = []
	for skill: String in skills:
		tips.append(CombatSkillGuide.enemy_tip(unit, skill))
	enemy_skill_row.visible = not skills.is_empty()
	if tips == _enemy_skill_tips:
		return
	_enemy_skill_tips = tips
	for button: Button in _enemy_skill_buttons:
		button.free()
	_enemy_skill_buttons.clear()
	for index: int in skills.size():
		var button: Button = _make_tip_button(CombatSkillGuide.enemy_skill_name(skills[index]), tips[index])
		enemy_skill_row.add_child(button)
		enemy_skill_row.move_child(button, index)
		_enemy_skill_buttons.append(button)


## 마우스가 머무는 유닛을 유닛 정보 칸에 잠깐 보인다. null이면 원래 보이던 유닛으로 돌아간다.
func peek_unit(unit: CombatUnit) -> void:
	if _peeked == unit:
		return
	_peeked = unit
	if is_instance_valid(_unit_shown):
		show_unit(_unit_shown)


## 유닛 정보 창이 지금 그 유닛을 보이는지.
func shows(unit: CombatUnit) -> bool:
	return unit != null and _unit_shown == unit and not is_instance_valid(_peeked)


## 유닛 정보 창이 덮는 자리.
func card_rect() -> Rect2:
	return ($UnitDetails/UnitPanel as Control).get_global_rect()


func show_unit(shown: CombatUnit) -> void:
	_unit_shown = shown
	var unit: CombatUnit = _peeked if is_instance_valid(_peeked) and _peeked.hit_points > 0 else shown
	unit_label.text = unit.get_display_name()
	unit_portrait.texture = CombatUnit.face_texture(unit.get_art_id(), not unit.is_ally, UNIT_CARD_FACE)
	UiFrames.put(_portrait_tile, "panel", _portrait_frames[unit.is_ally])
	_portrait_tile.show()
	# 방어막이 있으면 머리 위 막대와 같은 비율로 HP 뒤에 이어 붙인다.
	health_bar.max_value = maxi(unit.get_max_hit_points(), unit.hit_points + unit.shield_points)
	health_bar.value = unit.hit_points
	shield_bar.show_shield(unit.get_bar_fractions())
	var phalanx: int = grid.phalanx_bonus(unit) if grid != null else 0
	_show_stats(unit, phalanx)
	ability_grid.visible = true
	for index: int in range(_ability_slots.size()):
		_ability_slots[index].show_die(unit)
	_rebuild_enemy_skills(unit)
	_rebuild_status_row(CombatStatusClock.status_entries(unit, phalanx, _ground_effects(unit),
		grid.phalanx_save_bonus(unit) if grid != null else 0,
		grounds.sand_entries(unit) if grounds != null else ([] as Array[Dictionary])))
	_fit_details()


## 수치 칸의 값과 설명. 걸린 효과로 달라진 값은 초록이다. 장비로 달라진 값은 늘 그 값이라 칠하지 않는다.
func _show_stats(unit: CombatUnit, phalanx: int) -> void:
	for cell: CombatUnitCard.StatCell in stat_cells.values():
		cell.show()
	var health: String = "%d/%d" % [unit.hit_points, unit.get_max_hit_points()]
	var shielded: bool = unit.shield_points > 0
	stat_cells["hp"].show_value(health, "HP\n%s" % tr("0이 되면 전투 불능") + ("\n" + tr("하늘색: 방어막, HP보다 먼저 피해 흡수") if shielded else ""))
	stat_cells["hp"].show_extra("+%d" % unit.shield_points if shielded else "", CombatUnit.SHIELD_COLOR)
	if shielded:
		stat_cells["hp"].accessibility_name += ", " + tr("방어막 %d") % unit.shield_points
	stat_cells["ac"].show_value(str(unit.get_armor_class() + phalanx), "AC\n%s" % tr("명중굴림이 이보다 낮으면 빗나감"),
		phalanx > 0 or unit.stone_armor_bonus > 0)
	stat_cells["movement"].show_value("%d/%d" % [unit.movement_left, unit.get_movement()], "%s\n%s" % [tr("이동력"), tr("남은 칸 / 한 턴에 이동할 수 있는 칸")])
	stat_cells["attack"].show_value("%+d" % unit.get_hit_bonus(), "%s\n%s" % [tr("명중"), tr("명중굴림에 더하는 값")],
		unit.battle_cry_bonus > 0 or unit.get_veil_hit_bonus() > 0)
	var reach: int = unit.get_attack_range()
	stat_cells["range"].show_value(tr_n("%d칸", "%d칸", reach) % reach, "%s\n%s" % [tr("사거리"), tr("기본 공격이 닿는 거리")])


## 유닛 정보의 수치 칸을 한 줄로 이은 글.
func stats_text() -> String:
	return ", ".join(stat_cells.values().map(func(cell: CombatUnitCard.StatCell) -> String: return cell.accessibility_name))


## 상세 창을 내용 크기로 줄인다. 왼쪽 끝은 늘 같은 자리이고, 긴 언어로 화면 오른쪽 여백을 넘을 때만 넘친 만큼 왼쪽으로 민다.
func _fit_details() -> void:
	var details: Control = $UnitDetails
	details.reset_size()
	details.position.x = minf(size.x - DETAILS_LEFT, size.x - DETAILS_MARGIN - details.size.x)


func show_attack_preview(target: CombatUnit, preview: CombatChecks.AttackPreview) -> void:
	show_unit(target)
	var mode_text: String = tr("일반")
	if preview.mode == CombatChecks.RollMode.ADVANTAGE:
		mode_text = tr("유리")
	elif preview.mode == CombatChecks.RollMode.DISADVANTAGE:
		mode_text = tr("불리")
	elif preview.reasons.size() >= 2:
		mode_text = tr("유리/불리 상쇄")
	var detail: String = ""
	if not preview.valid_target:
		detail = tr("공격할 수 없는 대상")
	elif not preview.blocked_reason.is_empty():
		detail = preview.blocked_reason
	elif not preview.in_range:
		detail = tr("사거리 밖") if preview.range_reason.is_empty() else preview.range_reason
	elif not preview.reasons.is_empty():
		detail = ", ".join(preview.reasons)
	# 표를 띄우지 못하는 화면과 검사가 읽도록 같은 내용을 글로도 남긴다.
	preview_label.text = tr("명중률 %.1f%% · %s") % [preview.chance * 100.0, mode_text] + ("" if detail.is_empty() else "\n" + detail)
	aim_tag.show_for(target, preview, detail)
	_refresh_preview_place()


## 유닛 정보 아래의 안내와 함께, 겨눈 유닛 옆에 명중률을 붙인다. 하나면 까닭까지, 여럿이면 저마다 확률만 보인다.
func show_chances(chances: Dictionary[CombatUnit, CombatChecks.AttackPreview]) -> void:
	if chances.size() == 1:
		var target: CombatUnit = chances.keys()[0]
		aim_tag.show_for(target, chances[target], "")
		return
	for target: CombatUnit in chances:
		var tag: CombatAimTag = CombatAimTag.new()
		tag.obstacles = panel_rects
		add_child(tag)
		# 겨눈 적의 표와 같은 층이라 창과 설명이 위에 그려진다.
		move_child(tag, aim_tag.get_index())
		tag.show_chance(target, chances[target])
		_chance_tags.append(tag)


## 지각 해일에 밀리는 유닛마다 위에 결과를 붙인다: 낙사 같은 한마디와, 부딪히면 기절 그림과 확률. show_chances의 표와 함께 지운다.
func show_push_results(notes: Dictionary[CombatUnit, String], stuns: Dictionary[CombatUnit, float]) -> void:
	var units: Array[CombatUnit] = notes.keys()
	units.append_array(stuns.keys().filter(func(unit: CombatUnit) -> bool: return not notes.has(unit)))
	# 화면 아래쪽 유닛부터 놓아, 겹치는 표가 위로 비켜선다.
	units.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool: return a.global_position.y > b.global_position.y)
	for unit: CombatUnit in units:
		var tag: CombatAimTag = CombatAimTag.new()
		tag.obstacles = panel_rects
		tag.placed = _chance_tags.duplicate()
		add_child(tag)
		move_child(tag, aim_tag.get_index())
		tag.show_push(unit, notes.get(unit, ""), stuns.get(unit, 0.0))
		_chance_tags.append(tag)


func _clear_chances() -> void:
	aim_tag.clear()
	for tag: CombatAimTag in _chance_tags:
		tag.free()
	_chance_tags.clear()


func prepare_order_rotation(units: Array[CombatUnit]) -> void:
	for unit: CombatUnit in units:
		if unit in _portraits and unit not in _order_moves:
			_order_moves[unit] = _portraits[unit].global_position


func _build_portraits(turns: CombatTurns) -> void:
	_order_revision += 1
	if _order_tween != null:
		_order_tween.kill()
	for child: Node in order_bar.get_children():
		child.free()
	# 커서 밑 초상 버튼을 free하면 mouse_exited가 오지 않는다. 낡은 호버를 풀어 위협 범위가 남지 않게 한다(#556).
	unit_hovered.emit(null)
	_portraits.clear()
	_shown_order = turns.ordered_units.duplicate()
	_shown_current = null
	for group: Array in turns.get_turn_groups():
		var panel: PanelContainer = PanelContainer.new()
		# 묶음 배경만 낮춰 결과·정비 화면의 기존 표시 순서를 유지한다.
		panel.z_index = -1
		# 이동 중 초상을 덮는 다른 묶음의 빈 배경은 클릭을 받지 않는다.
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.theme_type_variation = &"HudPanel"
		var box: HBoxContainer = HBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		panel.add_child(box)
		order_bar.add_child(panel)
		for unit: CombatUnit in group:
			var button: Button = HoverTooltip.HoverButton.new()
			# 이동 중에도 초상이 다른 묶음의 배경 위에 보이게 한다.
			button.z_index = 1
			button.custom_minimum_size = Vector2(36, 36)
			button.icon = CombatUnit.face_texture(unit.get_art_id(), not unit.is_ally)
			button.material = preload("res://scenes/combat/art/pixel_art.tres")
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_stylebox_override("focus", _portrait_focus())
			button.add_theme_color_override("font_disabled_color", Color("9aa3b2"))
			button.accessibility_name = unit.get_display_name()
			button.pressed.connect(func() -> void: unit_selected.emit(unit))
			button.mouse_entered.connect(func() -> void: unit_hovered.emit(unit))
			button.mouse_exited.connect(func() -> void: unit_hovered.emit(null))
			box.add_child(button)
			# 적 초상 오른쪽 위의 작은 칼(#910). 색 없이도 아군·적을 구분한다. 반응 기호 ◆와 헷갈리지 않는 모양이다.
			var enemy_notch: UiType.Glyph = UiType.Glyph.new("sword", TEXT_PRIMARY, COST_OUTLINE_COLOR)
			enemy_notch.name = "EnemyNotch"
			enemy_notch.visible = not unit.is_ally
			button.add_child(enemy_notch)
			# 오프셋까지 최소 크기로 잡아야 칼이 카드 왼쪽 바깥으로 늘어나지 않는다(#960). 2px은 현재 차례 테두리 두께다.
			enemy_notch.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
			enemy_notch.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			# 모래시계 글자(U+231B)는 게임 글꼴에 없어 운영체제마다 다르게 나오므로 그림으로 그린다.
			var pending: UiType.Glyph = UiType.Glyph.new("hourglass", TEXT_PRIMARY, COST_OUTLINE_COLOR)
			pending.name = "PendingTurn"
			button.add_child(pending)
			pending.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
			_tooltip.attach(button)
			_portraits[unit] = button
	if not _order_moves.is_empty():
		var positions: Dictionary[CombatUnit, Vector2] = _order_moves.duplicate()
		_animate_order_rotation(positions, _order_revision)


## 휠이나 방향키로 옮긴 띠가 현재 차례를 가린 채 남지 않게 한다. 초상을 고르는 중이면 그대로 둔다.
func _scroll_to_current() -> void:
	await get_tree().process_frame
	if is_inside_tree() and _order_tween != null and _order_tween.is_running():
		await _order_tween.finished
	if not is_inside_tree() or not is_instance_valid(_shown_current) or _shown_current not in _portraits:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused == null or not order_bar.is_ancestor_of(focused):
		($OrderScroll as ScrollContainer).ensure_control_visible(_portraits[_shown_current])


## 초상의 금색 테두리는 지금 조작 중을 뜻해서, 포커스는 캐릭터 선택처럼 밝은 테두리를 초상 바깥에 두른다.
func _portrait_focus() -> StyleBoxTexture:
	var ring: StyleBoxTexture = UiFrames.box("focus_light", 2, 1).duplicate() as StyleBoxTexture
	ring.set_expand_margin_all(2.0)
	return ring


func _animate_order_rotation(positions: Dictionary[CombatUnit, Vector2], revision: int) -> void:
	await get_tree().process_frame
	if not is_inside_tree() or revision != _order_revision:
		return
	_order_moves.clear()
	_order_tween = create_tween().set_parallel(true)
	for unit: CombatUnit in positions:
		if unit not in _portraits:
			continue
		var button: Button = _portraits[unit]
		var destination: Vector2 = button.position
		button.position += positions[unit] - button.global_position
		_order_tween.tween_property(button, "position", destination, 0.25).set_trans(
			Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
