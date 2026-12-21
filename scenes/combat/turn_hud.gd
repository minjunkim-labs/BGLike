class_name CombatTurnHud
extends Control
## 전투 화면(#910). 하단 1줄 스킬 독, 상단 3막 런 트랙·중앙 턴 순서·축소 유닛 카드, 우측 하단 접힘 로그를 배치한다.

signal unit_selected(unit: CombatUnit)
## 턴 순서 초상에 마우스가 올라가면 그 유닛, 떠나면 null(#556).
signal unit_hovered(unit: CombatUnit)
signal end_turn_requested
signal action_selected(action: String)
## 스킬 바 동작 칸에 마우스가 올라가면 그 동작, 떠나면 빈 문자열(#976).
signal action_hovered(action: String)
signal reaction_selected(use_reaction: bool)
signal restart_requested
signal start_battle_requested
## 상단 좌측 [T] 위협 토글 버튼을 누를 때 낸다(#910).
signal threat_toggled

# Space는 적 턴 가속 키다. 반응 확인 창의 포커스된 버튼을 누르지 않는다.
class SpaceBlocker extends Node:
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()


## 유닛 패널 능력치 1칸. 12 논리px 아이콘과 주사위를 보이고 호버·포커스로 능력치 이름을 띄운다(#795).
class AbilitySlot extends HBoxContainer:
	var ability: CombatUnit.Ability
	var icon_rect: TextureRect = TextureRect.new()
	var die_label: RichTextLabel = RichTextLabel.new()

	func _init(slot_ability: CombatUnit.Ability) -> void:
		ability = slot_ability
		name = "Ability_" + CombatUnit.ABILITY_IDS[ability]
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_constant_override("separation", 2)
		icon_rect.name = "Icon"
		icon_rect.texture = CombatUnit.ability_icon(ability)
		icon_rect.material = preload("res://scenes/combat/art/pixel_art.tres")
		icon_rect.custom_minimum_size = Vector2(CombatUnit.ABILITY_ICON_SIZE, CombatUnit.ABILITY_ICON_SIZE)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_rect)
		die_label.name = "Die"
		die_label.bbcode_enabled = true
		die_label.fit_content = true
		die_label.scroll_active = false
		die_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		die_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		die_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		die_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(die_label)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

	func _draw() -> void:
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), FOCUS_COLOR, false, 1.0)


## 하단 1줄 스킬 독 위쪽 경계 밖(+9px)에 자원 그룹별 2px 띠 패턴과 7px 도형 기호를 그린다(#910).
## 행동: 초록(#4ADE80) ● + 실선, 보조 행동: 호박(#F59E0B) ▲ + 점선, 반응: 보라(#A78BFA) ◆ + 짧은 점선.
class DockGroupHeader extends Control:
	var group_boxes: Array[HBoxContainer] = []
	var remaining: Array[int] = [1, 1, 1]
	var capacities: Array[int] = [1, 1, 1]
	var ally_turn: bool = true

	func _init() -> void:
		name = "DockHeader"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0.0, float(DOCK_HEADER_HEIGHT))

	func _draw() -> void:
		for index: int in range(mini(group_boxes.size(), 3)):
			var box: HBoxContainer = group_boxes[index]
			if not box.visible or box.size.x <= 0.0:
				continue
			var x0: float = box.global_position.x - global_position.x
			var w: float = box.size.x
			var base_color: Color = RESOURCE_COLORS[index]
			var active_group: bool = ally_turn and remaining[index] > 0
			var stripe_color: Color = base_color if active_group else base_color.darkened(0.55)
			if not ally_turn:
				stripe_color = Color("5a6270")
			var stripe_y: float = 7.0
			if index == 0:
				draw_rect(Rect2(x0, stripe_y, w, 2.0), stripe_color)
			elif index == 1:
				var cx: float = x0
				while cx < x0 + w:
					var seg: float = minf(6.0, x0 + w - cx)
					draw_rect(Rect2(cx, stripe_y, seg, 2.0), stripe_color)
					cx += 9.0
			else:
				var cx: float = x0
				while cx < x0 + w:
					var seg: float = minf(2.0, x0 + w - cx)
					draw_rect(Rect2(cx, stripe_y, seg, 2.0), stripe_color)
					cx += 4.0
			var cap: int = maxi(capacities[index], 1)
			var rem: int = clampi(remaining[index], 0, cap)
			var total_w: float = float(cap) * 6.0 + float(cap - 1) * 2.0
			var sx: float = x0 + (w - total_w) * 0.5
			var sym_color: Color = base_color if ally_turn else Color("888888")
			for pip: int in range(cap):
				var filled: bool = pip < rem
				var center: Vector2 = Vector2(sx + float(pip) * 8.0 + 3.0, 3.0)
				if index == 0:
					if filled:
						draw_circle(center, 3.0, sym_color)
					else:
						draw_arc(center, 2.5, 0.0, TAU, 12, sym_color, 1.0)
				elif index == 1:
					var tri: PackedVector2Array = PackedVector2Array([
						center + Vector2(0.0, -3.0),
						center + Vector2(3.0, 2.5),
						center + Vector2(-3.0, 2.5),
					])
					if filled:
						draw_colored_polygon(tri, sym_color)
					else:
						draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), sym_color, 1.0)
				else:
					var dia: PackedVector2Array = PackedVector2Array([
						center + Vector2(0.0, -3.0),
						center + Vector2(3.0, 0.0),
						center + Vector2(0.0, 3.0),
						center + Vector2(-3.0, 0.0),
					])
					if filled:
						draw_colored_polygon(dia, sym_color)
					else:
						draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), sym_color, 1.0)


## 확인 창 모양은 프로젝트 공용 테마에서 가져온다(#262).
const UI_THEME: Theme = preload("res://scenes/ui_theme.tres")
const DEFAULT_BUTTON_COLOR: Color = Color("223940")
const END_BUTTON_COLOR: Color = Color("926725")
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
const HOTKEY_OUTLINE_COLOR: Color = Color("090b0e")
## 어두운 석재 슬롯·패널 팔레트 토큰(#907·#909).
const DOCK_PANEL_BG: Color = Color("161a22")
const SLOT_FACE_ACTIVE: Color = Color("1f2530")
const SLOT_FACE_HOVER: Color = Color("2b3444")
const SLOT_FACE_PRESSED: Color = Color("12161d")
const SLOT_FACE_IDLE: Color = Color("1b1e26")
const SLOT_BORDER: Color = Color("3a4354")
const TEXT_PRIMARY: Color = Color("f2e9d8")
const TEXT_SECONDARY: Color = Color("9aa3b2")
const TEAM_ALLY_COLOR: Color = CombatUnit.TEAM_ALLY_COLOR
const TEAM_ENEMY_COLOR: Color = CombatUnit.TEAM_ENEMY_COLOR
## 하단 1줄 스킬 독 고정 픽셀 예산(#910).
const SLOT_SIZE: int = 28
const SLOT_GAP: int = 2
const GROUP_GAP: int = 6
const DOCK_PAD_X: int = 4
const DOCK_PAD_Y: int = 2
const DOCK_BODY_HEIGHT: int = 32
const DOCK_HEADER_HEIGHT: int = 9
const DOCK_TOTAL_HEIGHT: int = 41
const DOCK_SAFETY_GAP: int = 12
const DOCK_MAX_SLOTS: int = 16
const HOTKEY_MAX: int = 9
## 한 전투의 기록 상한(#962). 넘으면 오래된 줄부터 버린다.
const LOG_MAX_LINES: int = 200
## 접힌 기록(지난·이번 라운드)의 가장 낮은 줄 수. 두 라운드가 더 길면 펼친 높이까지 늘어난다.
const LOG_COLLAPSED_LINES: int = 3
## 펼친 기록(전체)의 위 끝. 펼친 유닛 정보의 아래 끝(y 218)과 겹치지 않는다.
const LOG_EXPANDED_TOP: float = -140.0
const LOG_SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
## 호버 설명의 왼쪽 여백·대상과의 간격. 640×360 기준 고정값이다(#555, #910). 최대 폭은 HoverTooltip.MAX_WIDTH다.
const TOOLTIP_LEFT: int = 8
const TOOLTIP_GAP: int = 4

var _shown_order: Array[CombatUnit] = []
var _portraits: Dictionary[CombatUnit, Button] = {}
var _order_moves: Dictionary[CombatUnit, Vector2] = {}
var _order_tween: Tween
var _order_revision: int = 0
var _actions: Dictionary[String, Button] = {}
# 지금 보이는 모든 스킬 버튼(행동·보조·반응). 좌우 방향키·D-pad가 왼쪽부터 이 순서를 쓴다.
var _action_slots: Array[Button] = []
# 숫자 키 1~9에 묶이는 버튼(행동 + 보조 앞 9칸, 패시브·반응 제외).
var _hotkey_slots: Array[Button] = []
var _style_cache: Dictionary[String, StyleBox] = {}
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
var _ability_slots: Array[AbilitySlot] = []
var _titles: Array[Label] = []
var _log_lines: Array[String] = []
## `_log_lines`와 같은 순서로 각 줄이 쌓인 라운드.
var _log_rounds: Array[int] = []
var _log_expanded: bool = false
var _log_hovered: bool = false
## 기록 높이를 줄 높이의 배수로 맞춰 맨 윗줄이 반쯤 잘리지 않게 한다.
var _log_line_height: float = 13.0
var _turns: CombatTurns
var _stats_expanded: bool = false
var _current_act: int = 1
var _current_stage: int = 1
var _current_round: int = 1
var _current_enemy_turn: bool = false
var _is_staging: bool = false
var _threat_active: bool = false
var _status_buttons: Array[Button] = []
var _status_signature: Array[PackedStringArray] = []
var _status_display_text: String = ""
# 기본 툴팁 창 대신 같은 HUD의 최상단에 설명을 그린다.
var _tooltip: HoverTooltip = HoverTooltip.new()
## 스킬 버튼 설명을 지연 생성할 때 쓰는 마지막 refresh_actions의 상태(#840).
var _tip_actions: CombatActions
var _tip_actor: CombatUnit
var _cover_tooltip: PanelContainer
var _cover_tooltip_label: Label
## 유닛 위 상태 아이콘 호버 설명(#963). 아이콘은 전장에 그리므로 battle이 그 화면 영역에 이 빈 Control을 옮기고,
## HUD 툴팁(HoverTooltip)과 같은 지연·모양으로 띄운다.
var _status_tip_anchor: Control = Control.new()
var _status_tooltip: HoverTooltip = HoverTooltip.new()
var reaction_dialog: ConfirmationDialog = ConfirmationDialog.new()
## 반사신경 비모달 안내 배너(#824). 맵 클릭을 막지 않고 후보 칸 선택과 넘기기를 안내한다.
var reflex_banner: PanelContainer = PanelContainer.new()
var _reflex_prompt_label: Label = Label.new()
var reflex_skip_button: Button = Button.new()
## 기름에서 넘어진 아군이 자기 턴에 이동력을 내고 일어나는 버튼(#500 2a). 턴 종료 버튼 바로 위에 둔다.
var stand_button: Button = Button.new()
## 상단 좌측 3막 런 트랙 배지와 [T] 위협 토글 버튼(#910).
var top_left_badge: PanelContainer = PanelContainer.new()
var run_track_label: Label = Label.new()
var threat_button: Button = Button.new()
## 상단 중앙 턴 순서 아래의 꺼진 온보딩 힌트 슬롯(#900 대기 훅).
var onboarding_hint: PanelContainer = PanelContainer.new()
var onboarding_hint_label: Label = Label.new()
## 상단 우측 축소 유닛 카드의 초상·능력치 펼침 버튼·상세 블록(#910).
var unit_portrait: TextureRect = TextureRect.new()
var stats_toggle_button: Button = Button.new()
var stats_details_box: VBoxContainer = VBoxContainer.new()
## 우측 하단 접힘 로그의 펼침 버튼(≡, #910).
var log_toggle_button: Button = Button.new()
## 전투 시작 전 지도 준비 하단 막대와 시작 버튼.
var staging_bar: HBoxContainer
var start_button: Button
## 유닛 패널의 AC와 팔랑크스 상태를 위치로 계산한다. 없으면 유닛 AC만 보인다.
var grid: CombatGrid

@onready var round_label: Label = $Round
@onready var progress_label: Label = $Progress
@onready var order_bar: HBoxContainer = $OrderScroll/OrderBar
@onready var unit_label: Label = $UnitDetails/UnitPanel/Info/CurrentUnit
@onready var actor_label: Label = $UnitDetails/UnitPanel/Info/Actor
@onready var vitals_label: RichTextLabel = $UnitDetails/UnitPanel/Info/Vitals
@onready var ability_grid: GridContainer = $UnitDetails/UnitPanel/Info/Abilities
@onready var resource_label: RichTextLabel = $UnitDetails/UnitPanel/Info/Resources
@onready var status_row: HFlowContainer = $UnitDetails/UnitPanel/Info/StatusRow
@onready var health_bar: ProgressBar = $UnitDetails/UnitPanel/Info/Health
@onready var end_button: Button = $EndTurn
@onready var preview_label: Label = $UnitDetails/AttackPreview
@onready var action_bar: VBoxContainer = $Skills/Groups
@onready var message_label: RichTextLabel = $CombatLog/Message
@onready var result_label: Label = $Result/Panel/Contents/Outcome
@onready var restart_button: Button = $Result/Panel/Contents/Restart


## 3막 미니 런 트랙 문자열(1·2스테이지 원, 3스테이지 보스 마름모).
static func format_run_track(act: int, stage: int) -> String:
	var n1: String = "●" if stage >= 1 else "○"
	var n2: String = "●" if stage >= 2 else "○"
	var n3: String = "◆" if stage >= 3 else "◇"
	return TranslationServer.tr("%d막 %s-%s-%s") % [act, n1, n2, n3]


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


func is_reaction_open() -> bool:
	return reaction_dialog.visible or reflex_banner.visible


func is_result_open() -> bool:
	return $Result.visible


func is_stats_expanded() -> bool:
	return _stats_expanded


func set_stats_expanded(expanded: bool) -> void:
	_stats_expanded = expanded
	stats_details_box.visible = expanded
	stats_toggle_button.text = tr("능력치 ▴") if expanded else tr("능력치 ▾")
	($UnitDetails as Control).reset_size()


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
	threat_button.text = tr("[T] 위협 ON") if active else tr("[T] 위협")
	var bg: Color = Color("4a1d24") if active else SLOT_FACE_ACTIVE
	var border: Color = TEAM_ENEMY_COLOR if active else SLOT_BORDER
	var hover_bg: Color = Color("5e262f") if active else SLOT_FACE_HOVER
	var normal_style: StyleBoxFlat = _shared_style(bg, border, 4)
	var hover_style: StyleBoxFlat = _shared_style(hover_bg, border, 4)
	var pressed_style: StyleBoxFlat = _shared_style(SLOT_FACE_PRESSED, border, 4)
	_set_style(threat_button, "normal", normal_style)
	_set_style(threat_button, "hover", hover_style)
	_set_style(threat_button, "pressed", pressed_style)
	threat_button.add_theme_color_override("font_color", TEXT_PRIMARY if active else TEXT_SECONDARY)
	threat_button.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
	threat_button.add_theme_color_override("font_pressed_color", TEXT_PRIMARY)


func set_staging(waiting: bool) -> void:
	_is_staging = waiting
	staging_bar.visible = waiting
	if waiting:
		round_label.text = tr("전투 준비")
	_refresh_run_track()
	$Skills.visible = not waiting
	$CombatLog.visible = not waiting
	end_button.visible = not waiting


func focus_start_battle() -> void:
	start_button.grab_focus()


func feedback_obstacles() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for panel: Control in [top_left_badge, $OrderScroll, $UnitDetails/UnitPanel, $Skills, $CombatLog, $EndTurn, stand_button, reflex_banner]:
		if panel.is_visible_in_tree():
			result.append(panel.get_global_rect())
	if preview_label.is_visible_in_tree() and not preview_label.text.is_empty():
		result.append(preview_label.get_global_rect())
	return result


func _ready() -> void:
	# 유닛 정보 패널의 HP 바는 초록이다. 맵 위 HP 바는 편 색이다(#1003).
	var health_fill: StyleBoxFlat = StyleBoxFlat.new()
	health_fill.bg_color = CombatUnit.HEAL_COLOR
	var health_back: StyleBoxFlat = StyleBoxFlat.new()
	health_back.bg_color = CombatUnit.OUTLINE_COLOR
	health_bar.add_theme_stylebox_override("fill", health_fill)
	health_bar.add_theme_stylebox_override("background", health_back)
	# 기존 Round·Progress 라벨은 하위 테스트 호환용으로 값을 유지하되 화면 표시는 상단 좌측 런 트랙 배지가 맡는다.
	round_label.visible = false
	progress_label.visible = false
	_build_top_left_badge()
	_configure_order_strip()
	_build_onboarding_hint()
	_configure_unit_card()
	_configure_end_and_stand()
	_configure_combat_log()
	# 호버 설명은 왼쪽 열(x 8, 최대 폭 240) 전용이다. 스킬·패시브는 독 위, 초상·상태는 상단 아래다(#555, #619, #910).
	# 능력치 칸과 "…"로 줄인 이름은 그 칸 바로 아래다(#964).
	_tooltip.place = func(target: Control, tooltip_size: Vector2) -> Vector2:
		var left: float = get_global_rect().position.x + TOOLTIP_LEFT
		if order_bar.is_ancestor_of(target) or status_row.is_ancestor_of(target):
			var top_end: float = maxf(
				($OrderScroll as Control).get_global_rect().end.y,
				top_left_badge.get_global_rect().end.y)
			return Vector2(left, top_end + TOOLTIP_GAP)
		if ability_grid.is_ancestor_of(target) or target == unit_label:
			var rect: Rect2 = target.get_global_rect()
			return Vector2(rect.position.x, rect.end.y + TOOLTIP_GAP)
		return Vector2(left, ($Skills as Control).get_global_rect().position.y - TOOLTIP_GAP - tooltip_size.y)
	_tooltip.hidden_when = func() -> bool: return is_reaction_open() or $Result.visible
	_tooltip.prepare = _build_stale_tooltip
	_tooltip.format = func(target: Control) -> String:
		_build_stale_tooltip(target)
		return target.get_meta(&"tooltip_bbcode") as String if target.has_meta(&"tooltip_bbcode") \
			else HoverTooltip.headed(target.tooltip_text)
	add_child(_tooltip)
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
	_status_tooltip.hidden_when = func() -> bool: return is_reaction_open() or $Result.visible
	_status_tooltip.format = func(target: Control) -> String: return target.get_meta(&"tooltip_bbcode", "") as String
	add_child(_status_tooltip)
	_status_tooltip.attach(_status_tip_anchor)
	end_button.pressed.connect(func() -> void: end_turn_requested.emit())
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	_build_staging()
	_build_ability_slots()
	_build_skill_dock()
	add_child(reaction_dialog)
	reaction_dialog.theme = UI_THEME
	reaction_dialog.add_child(SpaceBlocker.new())
	reaction_dialog.title = tr("반응")
	reaction_dialog.dialog_autowrap = true
	reaction_dialog.dialog_hide_on_ok = false
	reaction_dialog.confirmed.connect(_finish_reaction.bind(true))
	reaction_dialog.canceled.connect(_finish_reaction.bind(false))
	_build_reflex_banner()


## 상단 좌측: 미니 3막 런 트랙 + 라운드 배지와 클릭 가능한 [T] 위협 토글(#910).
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
	box.add_theme_constant_override("separation", 2)
	top_left_badge.add_child(box)
	run_track_label.name = "RunTrack"
	run_track_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	run_track_label.add_theme_color_override("font_color", TEXT_PRIMARY)
	box.add_child(run_track_label)
	threat_button.name = "ThreatToggle"
	threat_button.focus_mode = Control.FOCUS_NONE
	threat_button.custom_minimum_size = Vector2(0.0, 16.0)
	threat_button.pressed.connect(func() -> void: threat_toggled.emit())
	box.add_child(threat_button)
	add_child(top_left_badge)
	set_threat_active(false)
	_refresh_run_track()


func _refresh_run_track() -> void:
	var track: String = format_run_track(_current_act, _current_stage)
	if _is_staging:
		run_track_label.text = "%s · %s" % [track, tr("준비")]
	elif _current_enemy_turn:
		run_track_label.text = "%s · R%d · Space 4x" % [track, _current_round]
	else:
		run_track_label.text = "%s · R%d" % [track, _current_round]
	top_left_badge.reset_size()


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


## 상단 중앙 턴 순서 아래의 비차단 1줄 온보딩 힌트(#900).
func _build_onboarding_hint() -> void:
	onboarding_hint.name = "OnboardingHint"
	onboarding_hint.theme_type_variation = &"HudPanel"
	onboarding_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	onboarding_hint.offset_left = -138.0
	onboarding_hint.offset_right = 114.0
	onboarding_hint.offset_top = 54.0
	onboarding_hint.offset_bottom = 72.0
	onboarding_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	onboarding_hint.visible = false
	onboarding_hint.focus_mode = Control.FOCUS_NONE
	onboarding_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	onboarding_hint_label.name = "HintLabel"
	onboarding_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	onboarding_hint_label.focus_mode = Control.FOCUS_NONE
	onboarding_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	onboarding_hint_label.add_theme_color_override("font_color", TEXT_SECONDARY)
	onboarding_hint.add_child(onboarding_hint_label)
	add_child(onboarding_hint)


## 비차단 1줄 온보딩 힌트를 표시하거나 빈 문자열로 숨긴다(#900).
func set_onboarding_hint(text: String) -> void:
	onboarding_hint_label.text = text
	onboarding_hint.visible = not text.is_empty()
	if onboarding_hint.visible:
		onboarding_hint.reset_size()


## 상단 우측: 축소 유닛 카드(초상·이름·HP 바·AC·이동력 + 능력치 ▾ 펼침, #910).
func _configure_unit_card() -> void:
	var details: VBoxContainer = $UnitDetails as VBoxContainer
	details.anchor_left = 1.0
	details.anchor_right = 1.0
	details.anchor_top = 0.0
	details.anchor_bottom = 0.0
	details.offset_left = -200.0
	details.offset_right = -6.0
	details.offset_top = 6.0
	details.offset_bottom = 6.0
	details.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	details.grow_vertical = Control.GROW_DIRECTION_END
	var info: VBoxContainer = $UnitDetails/UnitPanel/Info as VBoxContainer
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.name = "HeaderRow"
	header_row.add_theme_constant_override("separation", 4)
	info.add_child(header_row)
	info.move_child(header_row, 0)
	unit_portrait.name = "Portrait"
	unit_portrait.material = preload("res://scenes/combat/art/pixel_art.tres")
	unit_portrait.custom_minimum_size = Vector2(24.0, 24.0)
	unit_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	unit_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	unit_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	unit_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_child(unit_portrait)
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
	unit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 긴 이름은 "…"로 줄이고 마우스를 올리면 전체 이름을 보인다(#964).
	unit_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tooltip.attach(unit_label)
	stats_toggle_button.name = "StatsToggle"
	stats_toggle_button.text = tr("능력치 ▾")
	stats_toggle_button.focus_mode = Control.FOCUS_NONE
	stats_toggle_button.custom_minimum_size = Vector2(0.0, 15.0)
	_set_style(stats_toggle_button, "normal", _shared_style(SLOT_FACE_ACTIVE, SLOT_BORDER, 3))
	_set_style(stats_toggle_button, "hover", _shared_style(SLOT_FACE_HOVER, FOCUS_COLOR, 3))
	_set_style(stats_toggle_button, "pressed", _shared_style(SLOT_FACE_PRESSED, FOCUS_COLOR, 3))
	stats_toggle_button.add_theme_color_override("font_color", TEXT_PRIMARY)
	stats_toggle_button.pressed.connect(func() -> void: set_stats_expanded(not _stats_expanded))
	title_row.add_child(stats_toggle_button)
	health_bar.reparent(header_right)
	vitals_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	stats_details_box.name = "StatsDetails"
	stats_details_box.add_theme_constant_override("separation", 2)
	stats_details_box.visible = false
	info.add_child(stats_details_box)
	actor_label.reparent(stats_details_box)
	ability_grid.reparent(stats_details_box)
	resource_label.reparent(stats_details_box)
	status_row.reparent(stats_details_box)
	details.reset_size()


## 우측 하단 턴 종료 버튼(독 본체와 같은 높이 32px)과 일어나기 버튼을 배치한다(#910).
func _configure_end_and_stand() -> void:
	end_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	end_button.offset_left = -86.0
	end_button.offset_right = -6.0
	end_button.offset_top = -38.0
	end_button.offset_bottom = -6.0
	end_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	end_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stand_button.name = "StandUp"
	stand_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	stand_button.offset_left = -124.0
	stand_button.offset_right = -6.0
	stand_button.offset_bottom = -42.0
	stand_button.offset_top = -64.0
	stand_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stand_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stand_button.visible = false
	stand_button.pressed.connect(func() -> void: action_selected.emit("stand_up"))
	add_child(stand_button)


## 우측 하단 턴 종료 위 테두리 없는 기록과 ≡ 펼침(#910, #962).
func _configure_combat_log() -> void:
	var log_panel: PanelContainer = $CombatLog as PanelContainer
	log_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	log_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	log_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	log_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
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
	_set_style(log_toggle_button, "normal", _shared_style(SLOT_FACE_ACTIVE, SLOT_BORDER, 2))
	_set_style(log_toggle_button, "hover", _shared_style(SLOT_FACE_HOVER, FOCUS_COLOR, 2))
	_set_style(log_toggle_button, "pressed", _shared_style(SLOT_FACE_PRESSED, FOCUS_COLOR, 2))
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
	var bottom: float = -68.0 if stand_button.visible else -51.0
	var max_lines: float = floorf((bottom - LOG_EXPANDED_TOP) / _log_line_height)
	# 마우스를 올리면 펼쳐져 접힌 칸은 휠로 스크롤할 수 없으므로, 접힌 칸을 두 라운드의 줄 수에 맞춘다.
	var lines: float = max_lines if open else clampf(
		ceilf(message_label.get_content_height() / _log_line_height), float(LOG_COLLAPSED_LINES), max_lines)
	var height: float = lines * _log_line_height
	# 접힌 기록은 판 없이 글자만 보이도록 스크롤 막대를 숨긴다.
	message_label.get_v_scroll_bar().modulate.a = 1.0 if open else 0.0
	# 최소 크기를 먼저 바꿔야 접을 때 이전 높이로 늘어난 채 남지 않는다.
	# 빈 패널은 여백이 없으므로 글자 칸과 ≡ 버튼(18, 간격 4)이 폭 226을 채운다.
	message_label.custom_minimum_size = Vector2(204.0, height)
	log_panel.offset_left = -232.0
	log_panel.offset_right = -6.0
	log_panel.offset_bottom = bottom
	log_panel.offset_top = bottom - height
	log_panel.reset_size()


## 접히면 지난·이번 라운드, 펼치면 전체 기록을 라운드 머리줄과 함께 보인다. 지난 라운드일수록 흐리다.
func _refresh_log_view() -> void:
	var open: bool = _log_expanded or _log_hovered
	var current: int = _log_round()
	var text: PackedStringArray = []
	var shown_round: int = -1
	for index: int in range(_log_lines.size()):
		var line_round: int = _log_rounds[index]
		if not open and line_round < current - 1:
			continue
		var faded: Color = TEXT_PRIMARY
		faded.a = maxf(0.5, 1.0 - 0.25 * float(current - line_round))
		if line_round != shown_round:
			shown_round = line_round
			text.append("[color=#%s]R%d[/color]" % [TEXT_SECONDARY.to_html(false), line_round])
		text.append("[color=#%s]%s[/color]" % [faded.to_html(), _log_lines[index]])
	message_label.text = "\n".join(text)
	_refresh_log_position()


## 반사신경 발동 시 맵 클릭을 막지 않는 비모달 안내 배너(#824).
func _build_reflex_banner() -> void:
	reflex_banner.name = "ReflexBanner"
	reflex_banner.theme_type_variation = &"HudPanel"
	reflex_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	reflex_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	reflex_banner.offset_top = 56.0
	reflex_banner.visible = false
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	reflex_banner.add_child(row)
	var text_box: VBoxContainer = VBoxContainer.new()
	text_box.add_theme_constant_override("separation", 1)
	row.add_child(text_box)
	_reflex_prompt_label.name = "Prompt"
	_reflex_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_reflex_prompt_label)
	var hint: Label = Label.new()
	hint.name = "Hint"
	hint.text = tr("이동할 칸을 클릭하거나 Esc로 넘깁니다.")
	hint.add_theme_color_override("font_color", Color("c5b29f"))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(hint)
	reflex_skip_button.name = "SkipReflex"
	reflex_skip_button.text = tr("넘기기")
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
	var hint: Label = Label.new()
	hint.text = tr("전투 준비 · 지형과 적을 확인하고 전투를 시작합니다.")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	staging_bar.add_child(hint)
	start_button = Button.new()
	start_button.name = "StartBattle"
	start_button.text = tr("전투 시작")
	start_button.custom_minimum_size.x = 96
	start_button.add_theme_font_size_override("font_size", 14)
	start_button.pressed.connect(func() -> void: start_battle_requested.emit())
	staging_bar.add_child(start_button)


## 유닛 패널의 2열 3줄 능력치 칸 6개를 만든다(#795, #824).
func _build_ability_slots() -> void:
	for index: int in range(CombatUnit.ABILITY_IDS.size()):
		var slot: AbilitySlot = AbilitySlot.new(index as CombatUnit.Ability)
		ability_grid.add_child(slot)
		_tooltip.attach(slot)
		_ability_slots.append(slot)


## 하단 1줄 스킬 독을 구성한다(#910).
## 바깥 $Skills는 투명 래퍼로 두고, 위에 9px 그룹 띠·기호(_dock_header)와 아래 32px 독 본체(_dock_body)를 쌓는다.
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
	action_bar.add_theme_constant_override("separation", 0)
	_dock_header = DockGroupHeader.new()
	action_bar.add_child(_dock_header)
	_dock_body = PanelContainer.new()
	_dock_body.name = "DockBody"
	var body_style: StyleBoxFlat = StyleBoxFlat.new()
	body_style.bg_color = DOCK_PANEL_BG
	body_style.border_color = SLOT_BORDER
	body_style.set_border_width_all(1)
	body_style.content_margin_left = DOCK_PAD_X
	body_style.content_margin_right = DOCK_PAD_X
	body_style.content_margin_top = DOCK_PAD_Y
	body_style.content_margin_bottom = DOCK_PAD_Y
	_dock_body.add_theme_stylebox_override("panel", body_style)
	action_bar.add_child(_dock_body)
	_dock_row = HBoxContainer.new()
	_dock_row.name = "DockRow"
	_dock_row.add_theme_constant_override("separation", GROUP_GAP)
	_dock_body.add_child(_dock_row)
	_passive_group = HBoxContainer.new()
	_passive_group.name = "PassiveGroup"
	_passive_group.add_theme_constant_override("separation", SLOT_GAP)
	_dock_row.add_child(_passive_group)
	_build_passives()
	spell_slot_label.name = "SpellSlots"
	spell_slot_label.add_theme_font_size_override("font_size", 10)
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
			_tooltip.attach(button)
			_actions[action] = button
			# 단축키 배지(1~9): 8px 글자에 1px #090B0E 외곽선(#910).
			var hotkey: Label = Label.new()
			hotkey.name = "Hotkey"
			hotkey.set_anchors_preset(Control.PRESET_TOP_LEFT)
			hotkey.offset_left = 1.0
			hotkey.offset_top = 0.0
			hotkey.add_theme_font_size_override("font_size", 8)
			hotkey.add_theme_color_override("font_color", TEXT_PRIMARY)
			hotkey.add_theme_color_override("font_outline_color", HOTKEY_OUTLINE_COLOR)
			hotkey.add_theme_constant_override("outline_size", 1)
			hotkey.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hotkey.visible = false
			button.add_child(hotkey)
			_hotkeys[action] = hotkey
			# 복합 비용 기호는 칸 오른쪽 아래에 표시한다(단일 비용은 위쪽 그룹 띠·기호가 대신한다).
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
			# 남은 횟수·물약 개수 배지는 오른쪽 위다.
			var badge: Label = Label.new()
			badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			badge.offset_right = -1.0
			badge.offset_top = 0.0
			badge.custom_minimum_size.x = 10.0
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.add_theme_font_size_override("font_size", 8)
			badge.add_theme_color_override("font_color", Color.WHITE)
			var badge_style: StyleBoxFlat = _button_style(Color("090b0e"), SLOT_BORDER, 1)
			badge_style.content_margin_top = 0
			badge_style.content_margin_bottom = 0
			badge.add_theme_stylebox_override("normal", badge_style)
			badge.reset_size()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(badge)
			_badges[action] = badge


## 독 맨 왼쪽의 패시브 칸(28×28 고정, 숫자 키 1~9에서 제외, #910).
func _build_passives() -> void:
	for passive: String in CombatActionRules.PASSIVES:
		var button: Button = HoverTooltip.HoverButton.new()
		button.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		button.icon = CombatActionRules.passive_icon_of(passive)
		if button.icon == null:
			button.text = CombatActionRules.PASSIVE_NAMES[passive].left(1)
			button.add_theme_font_size_override("font_size", 11)
		else:
			button.material = preload("res://scenes/combat/art/pixel_art.tres")
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_constant_override("icon_max_width", CombatActionRules.PASSIVE_ICON_SIZE)
			button.add_theme_color_override("icon_disabled_color", Color.WHITE)
		button.focus_mode = Control.FOCUS_NONE
		button.accessibility_name = CombatActionRules.PASSIVE_NAMES[passive]
		button.tooltip_text = CombatActionRules.PASSIVE_NAMES[passive] + "\n" + CombatActionRules.PASSIVE_EFFECTS[passive]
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
		var on: bool = (passive == "phalanx" and grid != null and grid.phalanx_bonus(shown) > 0
			or passive == "moving_shot" and shown.moving_shot_ready)
		button.disabled = passive == "moving_shot" and not on
		var style: StyleBoxFlat = _button_style(Color("2b3444") if on else SLOT_FACE_ACTIVE, FOCUS_COLOR if on else SLOT_BORDER, 2)
		if on:
			style.set_border_width_all(2)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", Color.WHITE)
		_passive_dots[passive].visible = on
	_passive_group.visible = any_visible


func _refresh_spell_slots(shown: CombatUnit) -> void:
	spell_slot_label.visible = shown != null and CombatActionRules.SPELL_SLOT_ACTIONS.any(
		func(action: String) -> bool: return CombatActionRules.belongs_to(shown, action))
	if not spell_slot_label.visible:
		return
	var left: int = clampi(shown.spell_slots, 0, CombatActionRules.SPELL_SLOTS)
	spell_slot_label.text = SPELL_SLOT_SYMBOL.repeat(left) + SPELL_SLOT_EMPTY_SYMBOL.repeat(CombatActionRules.SPELL_SLOTS - left)
	spell_slot_label.tooltip_text = tr("마법 슬롯 %d/%d\n개미지옥·갈라진 대지·바위 썰매가 1칸씩 씁니다. 막이 시작될 때 가득 찹니다.") % [
		left, CombatActionRules.SPELL_SLOTS]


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
	_refresh_passives(shown)
	_refresh_spell_slots(shown)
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
		_titles[index].modulate = Color.WHITE if ally_turn else Color("888888")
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
					_hotkeys[action].modulate = Color.WHITE if ally_turn else Color("888888")
				button.tooltip_text = CombatActionRules.NAMES[action]
				button.set_meta(&"tooltip_stale_action", action)
				button.remove_meta(&"tooltip_bbcode")
			var active: bool = ally_turn and not locked and actions.can_use(actor, action)
			# 반응은 횟수나 자원을 다 써도 자기 턴에는 켜진 표시로 남는다.
			button.disabled = (not ally_turn or locked) if index == 2 else not active
			var face: Color = SLOT_FACE_ACTIVE if not button.disabled else SLOT_FACE_IDLE
			var hover_face: Color = SLOT_FACE_HOVER if not button.disabled else SLOT_FACE_IDLE
			var pressed_face: Color = SLOT_FACE_PRESSED if not button.disabled else SLOT_FACE_IDLE
			var border: Color = FOCUS_COLOR if selected == action and active else SLOT_BORDER
			_set_style(button, "normal", _shared_style(face, border, 2))
			_set_style(button, "hover", _shared_style(hover_face, border, 2))
			_set_style(button, "pressed", _shared_style(pressed_face, border, 2))
			_set_style(button, "disabled", _shared_style(SLOT_FACE_IDLE, SLOT_BORDER, 2))
			_set_style(button, "focus", _shared_style(face, FOCUS_COLOR, 2, false))
			var uses: int = CombatActionRules.uses_left(shown, action)
			_badges[action].visible = uses >= 0
			_badges[action].text = str(uses)
			_badges[action].reset_size()
			_costs[action].reset_size()
			_badges[action].modulate = Color.WHITE if ally_turn else Color("888888")
			_costs[action].modulate = Color.WHITE if not button.disabled else Color("666666")
			# 단일 비용은 위쪽 그룹 띠·기호가 보여 주므로 복합 비용만 칸 안에 남긴다(#910).
			_costs[action].visible = _costs[action].get_child_count() > 1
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


## 호버 설명의 이름 뒤 세 부분. 효과, 쓸 수 없을 때만 그 이유, 사거리~횟수 세부 순서다(#620).
func _detail_parts(actions: CombatActions, actor: CombatUnit, action: String) -> Array[String]:
	var reason: String = actions.unavailable_reason(actor, action)
	return [CombatActionRules.effect(actor, action),
		"" if reason.is_empty() else tr("지금 사용 불가: %s") % reason,
		CombatActionRules.details(actor, action, actions.units)]


## 스킬 버튼의 호버 설명 평문. 갱신 뒤 처음 읽을 때 만들고, 다음 갱신까지 그대로 쓴다.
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
	var parts: Array[String] = _detail_parts(_tip_actions, _tip_actor, action)
	target.tooltip_text = CombatActionRules.NAMES[action] + "\n" + _details_text(parts)
	target.set_meta(&"tooltip_bbcode", _tooltip_text(action, parts))


func action_details(actions: CombatActions, actor: CombatUnit, action: String) -> String:
	if actor == null:
		return ""
	return _details_text(_detail_parts(actions, actor, action))


static func _details_text(parts: Array[String]) -> String:
	var lines: Array[String] = []
	for part: String in parts:
		if not part.is_empty():
			lines.append(part)
	return "\n".join(lines)


## action_details에 이름을 붙이고 줄 역할별로 칠한 BBCode. 태그를 뺀 글은 이름 + action_details와 같다.
func action_tooltip(actions: CombatActions, actor: CombatUnit, action: String) -> String:
	if actor == null:
		return ""
	return _tooltip_text(action, _detail_parts(actions, actor, action))


static func _tooltip_text(action: String, parts: Array[String]) -> String:
	var colors: Array[Color] = [HoverTooltip.BODY_COLOR, CombatActionRules.BAD_COLOR, HoverTooltip.DETAIL_COLOR]
	var lines: Array[String] = [HoverTooltip.paint(CombatActionRules.NAMES[action], HoverTooltip.TITLE_COLOR)]
	for index: int in range(parts.size()):
		if not parts[index].is_empty():
			lines.append(HoverTooltip.paint(parts[index], colors[index]))
	return "\n".join(lines)


func add_log(message: String) -> void:
	_log_lines.append(CombatUnit.decorate_abilities(message.replace("\n", " ").replace("[", "[lb]")))
	_log_rounds.append(_log_round())
	while _log_lines.size() > LOG_MAX_LINES:
		_log_lines.pop_front()
		_log_rounds.pop_front()
	_refresh_log_view()


func show_reaction(kind: String, prompt: String, _cells: Array[Vector2i] = []) -> void:
	if kind == "reflex":
		hide_reaction()
		_reflex_prompt_label.text = prompt
		reflex_banner.visible = true
		return
	reflex_banner.visible = false
	reaction_dialog.dialog_text = prompt
	reaction_dialog.get_ok_button().text = tr("반격") if kind == "counter" else tr("공격")
	reaction_dialog.get_ok_button().visible = true
	reaction_dialog.get_cancel_button().text = tr("넘기기")
	reaction_dialog.exclusive = true
	reaction_dialog.popup_centered(Vector2i(360, 110))


func hide_reaction() -> void:
	# Godot 4.7.2 접근성은 창 제거 중에도 exclusive child에 포커스를 전달한다.
	reaction_dialog.exclusive = false
	reaction_dialog.hide()
	reflex_banner.visible = false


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
	_log_rounds.clear()
	_turns = null
	_refresh_log_view()
	restart_button.show()


func show_result(victory: bool, graduated: bool = false, locked: bool = false) -> void:
	hide_reaction()
	var complete: bool = victory and graduated
	result_label.text = tr("3막 졸업") if complete else tr("승리") if victory else tr("패배")
	restart_button.text = tr("타이틀로") if complete else tr("보상 확인") if victory else tr("이 막 다시 시작")
	$Result.show()
	restart_button.grab_focus()
	restart_button.disabled = locked


func hide_result() -> void:
	$Result.hide()


func show_outcome(victory: bool) -> void:
	round_label.text = tr("승리") if victory else tr("패배")
	run_track_label.text = "%s · %s" % [format_run_track(_current_act, _current_stage), tr("승리") if victory else tr("패배")]
	top_left_badge.reset_size()


## 표식·밀치기처럼 명중률 대신 보일 대상 안내.
func show_target_note(text: String) -> void:
	preview_label.text = text


func show_move_mode(showing_move: bool) -> void:
	preview_label.visible = not showing_move


func show_cover_reason(reason: String, screen_position: Vector2 = Vector2.INF) -> void:
	if _cover_tooltip == null or reason.is_empty():
		hide_cover_reason()
		return
	_cover_tooltip_label.text = reason
	_cover_tooltip.reset_size()
	var tip_size: Vector2 = _cover_tooltip.get_combined_minimum_size()
	var view_size: Vector2 = get_viewport_rect().size
	var pos: Vector2 = screen_position + Vector2(10, -tip_size.y - 6) if screen_position != Vector2.INF else Vector2(8, 8)
	pos.x = clampf(pos.x, 4.0, maxf(4.0, view_size.x - tip_size.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, view_size.y - tip_size.y - 4.0))
	_cover_tooltip.position = pos
	_cover_tooltip.visible = true


func hide_cover_reason() -> void:
	if _cover_tooltip != null:
		_cover_tooltip.visible = false


## 상태 아이콘 칸(screen_rect, 화면 좌표)의 설명들을 띄운다. 설명마다 첫 줄을 강조한다(HUD 툴팁과 같은 색).
func show_status_tip(tips: PackedStringArray, screen_rect: Rect2) -> void:
	var text: String = "\n".join(tips)
	if _status_tip_anchor.tooltip_text == text and _status_tip_anchor.get_global_rect() == screen_rect:
		return
	hide_status_tip()
	_status_tip_anchor.global_position = screen_rect.position
	_status_tip_anchor.size = screen_rect.size
	_status_tip_anchor.tooltip_text = text
	_status_tip_anchor.set_meta(&"tooltip_bbcode", "\n".join(Array(tips).map(
		func(tip: String) -> String: return HoverTooltip.headed(tip))))
	_status_tip_anchor.mouse_entered.emit()


func hide_status_tip() -> void:
	if not _status_tip_anchor.tooltip_text.is_empty():
		_status_tip_anchor.mouse_exited.emit()
		_status_tip_anchor.tooltip_text = ""


## 지금 띄웠거나 띄우려고 기다리는 상태 아이콘 설명. 없으면 빈 글이다.
func status_tip_text() -> String:
	return _status_tip_anchor.tooltip_text


func refresh(turns: CombatTurns, has_available_action: bool) -> void:
	preview_label.text = ""
	if _shown_order != turns.ordered_units:
		for unit: CombatUnit in _shown_order:
			if unit not in turns.ordered_units or (_order_tween != null and _order_tween.is_running()):
				prepare_order_rotation(_shown_order)
				break
		_build_portraits(turns)
	var current: CombatUnit = turns.current_unit
	end_button.disabled = current == null
	if current == null:
		round_label.text = tr("턴 종료")
		unit_label.text = tr("유닛 없음")
		unit_portrait.texture = null
		vitals_label.text = ""
		ability_grid.visible = false
		resource_label.text = ""
		_clear_status_row()
		actor_label.text = ""
		return
	_turns = turns
	if _current_round != turns.round_number:
		_current_round = turns.round_number
		_refresh_log_view()
	_current_enemy_turn = not current.is_ally
	round_label.text = tr("라운드 %d · %s") % [turns.round_number, tr("아군 턴 묶음") if current.is_ally else tr("적 턴 묶음 · Space: 빠르게")]
	_refresh_run_track()
	actor_label.text = (tr("조작: %s") if current.is_ally else tr("진행: %s")) % current.get_display_name()
	show_unit(current)
	for unit: CombatUnit in _portraits:
		var button: Button = _portraits[unit]
		button.text = ""
		button.accessibility_name = unit.get_display_name()
		if unit.initiative_roll == 0:
			button.tooltip_text = tr("%s: 엄마 거미 바로 앞 순서\n생성한 라운드에는 행동하지 않습니다.") % unit.get_display_name()
		else:
			button.tooltip_text = tr("%s: %s = %d") % [
				unit.get_display_name(), CombatUnit.ability_text(unit, CombatUnit.Ability.AGILITY), unit.get_initiative()]
		# 고철로봇은 켜지기 전부터 과부하 조건·효과와 물 칸 규칙을 읽는다(#503).
		var overload: String = CombatActionRules.overload_text(unit)
		if not overload.is_empty():
			button.tooltip_text += "\n" + overload
		var in_group: bool = unit in turns.get_current_group()
		(button.get_node("PendingTurn") as Control).visible = (
			in_group and not turns.is_turn_started(unit) and not turns.is_turn_finished(unit))
		button.disabled = false
		var team_color: Color = TEAM_ALLY_COLOR if unit.is_ally else TEAM_ENEMY_COLOR
		var bg_color: Color = team_color.darkened(0.65)
		if turns.is_turn_finished(unit):
			bg_color = Color("4a4a4a")
		var border: Color = team_color
		if in_group:
			border = TEXT_PRIMARY
		if unit == current:
			border = FOCUS_COLOR
		var border_w: int = 2 if unit == current else 1
		for state: String in ["normal", "disabled", "hover", "pressed", "focus"]:
			_set_style(button, state, _shared_style(bg_color, border, 2, true, border_w))
	var end_color: Color = DEFAULT_BUTTON_COLOR if has_available_action else END_BUTTON_COLOR
	# 남은 동작이 없으면 테마 버튼 프레임에 강조 색만 입힌다. 있으면 테마 색 그대로다.
	for state: String in ["normal", "hover", "pressed"]:
		var key: String = "end:%s:%s" % [state, has_available_action]
		if not _style_cache.has(key):
			var end_style: StyleBoxTexture = UI_THEME.get_stylebox(state, "Button").duplicate() as StyleBoxTexture
			if not has_available_action:
				end_style.modulate_color = end_color.lightened(0.12) if state == "hover" \
					else end_color.darkened(0.12) if state == "pressed" else end_color
			_style_cache[key] = end_style
		_set_style(end_button, state, _style_cache[key])


## 유닛 패널 상태 줄의 현재 표시 문자열("상태: 없음" 또는 "상태: ...").
func status_text() -> String:
	return _status_display_text


## 유닛 패널 상태 줄에 표시 중인 개별 상태 호버 버튼 목록. 상태가 없으면 비어 있다(#796).
func status_buttons() -> Array[Button]:
	return _status_buttons.duplicate()


func _clear_status_row() -> void:
	for child: Node in status_row.get_children():
		child.free()
	_status_buttons.clear()
	_status_signature.clear()
	_status_display_text = ""


func _status_button_style(color: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = _button_style(color, border, 3)
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


func _make_status_button(label: String, tooltip: String) -> Button:
	var button: Button = HoverTooltip.HoverButton.new()
	button.text = label
	button.tooltip_text = tooltip
	button.accessibility_name = label
	button.focus_mode = Control.FOCUS_ALL
	var normal: StyleBoxFlat = _status_button_style(SLOT_FACE_ACTIVE, SLOT_BORDER)
	var hover: StyleBoxFlat = _status_button_style(SLOT_FACE_HOVER, FOCUS_COLOR)
	var focus: StyleBoxFlat = _status_button_style(SLOT_FACE_ACTIVE, FOCUS_COLOR)
	focus.draw_center = false
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", focus)
	var colored: String = CombatActionRules.colorize(label)
	if colored != label.replace("[", "[lb]"):
		# 수치 가감(+/-)이 있는 상태 항목은 초록·빨강 색(#457)을 유지하면서 버튼 크기는 text로 맞춘다.
		var transparent: Color = Color(0.0, 0.0, 0.0, 0.0)
		for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(color_name, transparent)
		var rich: RichTextLabel = RichTextLabel.new()
		rich.name = "ColoredLabel"
		rich.bbcode_enabled = true
		rich.scroll_active = false
		rich.autowrap_mode = TextServer.AUTOWRAP_OFF
		rich.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rich.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rich.set_anchors_preset(Control.PRESET_FULL_RECT)
		rich.offset_left = 3
		rich.offset_right = -3
		rich.text = colored
		button.add_child(rich)
	_tooltip.attach(button)
	return button


func _rebuild_status_row(entries: Array[Dictionary]) -> void:
	var labels: Array[String] = []
	var signature: Array[PackedStringArray] = []
	for entry: Dictionary in entries:
		var label: String = entry["label"] as String
		var tooltip: String = entry["tooltip"] as String
		labels.append(label)
		signature.append(PackedStringArray([label, tooltip]))
	_status_display_text = tr("상태: %s") % (tr("없음") if labels.is_empty() else ", ".join(labels))
	if status_row.get_child_count() > 0 and signature == _status_signature:
		return
	for child: Node in status_row.get_children():
		child.free()
	_status_buttons.clear()
	_status_signature = signature
	var prefix: Label = Label.new()
	prefix.text = tr("상태:")
	prefix.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(prefix)
	if entries.is_empty():
		var none_label: Label = Label.new()
		none_label.text = tr("없음")
		none_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		none_label.focus_mode = Control.FOCUS_NONE
		status_row.add_child(none_label)
		return
	for entry: Dictionary in entries:
		var button: Button = _make_status_button(entry["label"] as String, entry["tooltip"] as String)
		status_row.add_child(button)
		_status_buttons.append(button)


func show_unit(unit: CombatUnit) -> void:
	unit_label.text = unit.get_display_name()
	unit_portrait.texture = load("res://scenes/combat/art/units/%s/idle/%s/000.png" % [
		unit.get_art_id(), "right" if unit.is_ally else "left"]) as Texture2D
	health_bar.max_value = unit.get_max_hit_points()
	health_bar.value = unit.hit_points
	var phalanx: int = grid.phalanx_bonus(unit) if grid != null else 0
	vitals_label.text = "[img=12x12]%s[/img] %s  [img=12x12]%s[/img] %s  [img=12x12]%s[/img] %d/%d" % [
		CombatUnit.stat_icon_path("hp"),
		tr("HP %d / %d") % [unit.hit_points, unit.get_max_hit_points()],
		CombatUnit.stat_icon_path("ac"),
		tr("AC %d") % (unit.get_armor_class() + phalanx),
		CombatUnit.stat_icon_path("movement"),
		unit.movement_left,
		unit.get_movement(),
	]
	ability_grid.visible = true
	for index: int in range(_ability_slots.size()):
		var ability: CombatUnit.Ability = index as CombatUnit.Ability
		var slot: AbilitySlot = _ability_slots[index]
		var die: String = CombatUnit.ability_die_text(unit, ability)
		slot.die_label.text = "[color=#%s]%s[/color] %s" % [
			CombatUnit.ability_text_color(ability).to_html(false),
			CombatUnit.ability_name(ability),
			CombatActionRules.colorize(die),
		]
		slot.tooltip_text = "%s · %s" % [CombatUnit.ability_name(ability), die]
		slot.accessibility_name = CombatUnit.ability_text(unit, ability)
	resource_label.text = "[img=12x12]%s[/img] %s · [img=12x12]%s[/img] %s · [img=12x12]%s[/img] %s" % [
		CombatUnit.stat_icon_path("attack"),
		CombatActionRules.colorize(tr("공격 %+d") % unit.get_attack_bonus()),
		CombatUnit.stat_icon_path("range"),
		tr("사거리 %d칸") % unit.get_attack_range(),
		CombatUnit.stat_icon_path("movement"),
		tr("이동 %d/%d") % [unit.movement_left, unit.get_movement()],
	]
	_rebuild_status_row(CombatStatusClock.status_entries(unit, phalanx, grid != null and unit.cell in grid.antlion_cells))
	($UnitDetails as Control).reset_size()


func show_attack_preview(target: CombatUnit, preview: CombatChecks.AttackPreview) -> void:
	show_unit(target)
	var mode_text: String = tr("일반")
	if preview.mode == CombatChecks.RollMode.ADVANTAGE:
		mode_text = tr("유리")
	elif preview.mode == CombatChecks.RollMode.DISADVANTAGE:
		mode_text = tr("불리")
	elif preview.reasons.size() >= 2:
		mode_text = tr("유리/불리 상쇄")
	preview_label.text = tr("명중률 %.1f%% · %s") % [preview.chance * 100.0, mode_text]
	if not preview.valid_target:
		preview_label.text += "\n" + tr("공격할 수 없는 대상")
	elif not preview.blocked_reason.is_empty():
		preview_label.text += "\n" + preview.blocked_reason
	elif not preview.in_range:
		preview_label.text += "\n" + tr("사거리 밖")
	elif not preview.reasons.is_empty():
		preview_label.text += "\n" + ", ".join(preview.reasons)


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
			button.icon = load("res://scenes/combat/art/units/%s/idle/%s/000.png" % [
				unit.get_art_id(), "right" if unit.is_ally else "left"]) as Texture2D
			button.material = preload("res://scenes/combat/art/pixel_art.tres")
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_constant_override("icon_max_width", 32)
			button.add_theme_color_override("font_disabled_color", Color("b5bdc4"))
			button.accessibility_name = unit.get_display_name()
			button.pressed.connect(func() -> void: unit_selected.emit(unit))
			button.mouse_entered.connect(func() -> void: unit_hovered.emit(unit))
			button.mouse_exited.connect(func() -> void: unit_hovered.emit(null))
			box.add_child(button)
			# 적 초상 우측 상단 붉은 ◆ 노치 배지(#910). 색 없이도 아군·적을 구분한다.
			var enemy_notch: Label = Label.new()
			enemy_notch.name = "EnemyNotch"
			enemy_notch.text = "◆"
			enemy_notch.visible = not unit.is_ally
			enemy_notch.add_theme_font_size_override("font_size", 8)
			enemy_notch.add_theme_color_override("font_color", TEAM_ENEMY_COLOR)
			enemy_notch.add_theme_color_override("font_outline_color", COST_OUTLINE_COLOR)
			enemy_notch.add_theme_constant_override("outline_size", 1)
			enemy_notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(enemy_notch)
			# 오프셋까지 최소 크기로 잡아야 ◆가 카드 왼쪽 바깥으로 늘어나지 않는다(#960). 2px은 현재 차례 테두리 두께다.
			enemy_notch.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 2)
			enemy_notch.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			var pending: Label = Label.new()
			pending.name = "PendingTurn"
			pending.text = "⌛"
			pending.mouse_filter = Control.MOUSE_FILTER_IGNORE
			button.add_child(pending)
			pending.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			pending.offset_left = -15
			pending.offset_top = -16
			pending.offset_right = -1
			pending.offset_bottom = -1
			_tooltip.attach(button)
			_portraits[unit] = button
	if not _order_moves.is_empty():
		var positions: Dictionary[CombatUnit, Vector2] = _order_moves.duplicate()
		_animate_order_rotation(positions, _order_revision)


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


## 갱신마다 다시 칠하는 버튼 면(#836). 같은 색 조합은 한 상자를 함께 쓰고, 이미 같은 상자면 덮어쓰지 않는다.
func _shared_style(color: Color, border: Color = SLOT_BORDER, margin: int = 4, draw_center: bool = true,
		border_width: int = 1) -> StyleBoxFlat:
	var key: String = "flat:%s:%s:%d:%s:%d" % [color.to_html(), border.to_html(), margin, draw_center, border_width]
	if not _style_cache.has(key):
		var style: StyleBoxFlat = _button_style(color, border, margin)
		style.draw_center = draw_center
		style.set_border_width_all(border_width)
		_style_cache[key] = style
	return _style_cache[key]


static func _set_style(control: Control, state: StringName, style: StyleBox) -> void:
	if control.has_theme_stylebox_override(state) and control.get_theme_stylebox(state) == style:
		return
	control.add_theme_stylebox_override(state, style)


func _button_style(color: Color, border: Color = SLOT_BORDER, margin: int = 4) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.content_margin_left = margin
	style.content_margin_right = margin
	return style
