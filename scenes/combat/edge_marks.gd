class_name CombatEdgeMarks
extends Control
## 화면 밖이나 HUD 뒤에 있는 적을 화면 가장자리의 초상과 화살표로 알린다(#1119). 그림만 그리고 입력은 받지 않는다.

## 초상 칸의 한 변과 화살표가 칸 끝에서 나온 길이(논리 px).
const BOX: float = 22.0
const ARROW_GAP: float = 2.0
const ARROW: float = 6.0
## 표시를 두는 사각형이 화면 끝에서 떨어진 거리(논리 px). 위아래 HUD와 화살표 자리를 비운다.
const MARGIN_SIDE: float = 21.0
const MARGIN_TOP: float = 84.0
const MARGIN_BOTTOM: float = 74.0
## 이보다 가까운 표시는 하나로 묶고 수를 적는다(논리 px).
const MERGE: float = 28.0
## 초상은 도트 밀도를 지켜 원본 64 px 그림을 0.5배로 그린다. 칸보다 큰 그림은 머리부터 보인다.
const ART_SCALE: float = 0.5
const COLOR: Color = Color("ef4444")
## 몸이 얼마나 보이는지 재는 점의 수. 그림이 있는 영역을 가로세로로 이만큼 나눈다.
const BODY_SAMPLES: int = 8

## 전투가 화면을 갱신할 때마다 채운다. 전투가 끝나면 빈 목록이다.
var units: Array[CombatUnit] = []
var hud: CombatTurnHud
## 지금 그린 표시. 테스트도 읽는다. at은 논리 화면 px, side는 화살표 방향, count는 묶은 적의 수다.
var marks: Array[Dictionary] = []
## 그림 종류별로 그림이 있는 영역. 처음 쓸 때 한 번만 잰다.
var _used: Dictionary[String, Rect2] = {}


func _process(_delta: float) -> void:
	var found: Array[Dictionary] = _find_marks()
	if found == marks:
		return
	marks = found
	queue_redraw()


## 표시가 차지하는 자리(칸과 화살표, 논리 화면 px). 팝업이 피한다. shift는 맵이 화면에서 더 옮겨 갈 거리다.
func mark_rects(shift: Vector2 = Vector2.ZERO) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for mark: Dictionary in _find_marks(shift):
		var box: Rect2 = Rect2(mark["at"], Vector2.ZERO).grow(BOX / 2.0 + 1.0)
		rects.append(box.expand((mark["at"] as Vector2) + (mark["side"] as Vector2) * (BOX / 2.0 + ARROW_GAP + ARROW)))
	return rects


func _find_marks(shift: Vector2 = Vector2.ZERO) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var view: Rect2 = get_viewport_rect()
	var free: Rect2 = Rect2(MARGIN_SIDE, MARGIN_TOP,
		view.size.x - MARGIN_SIDE * 2.0, view.size.y - MARGIN_TOP - MARGIN_BOTTOM)
	var center: Vector2 = free.get_center()
	var panels: Array[Rect2] = _hud_panels()
	for unit: CombatUnit in units:
		if unit.is_ally or unit.hit_points <= 0 or not unit.visible:
			continue
		# 발밑 칸 가운데가 가려지면 머리가 조금 보여도 알린다.
		var foot: Vector2 = unit.get_global_transform_with_canvas() * Vector2(0, unit.floor_offset_y) + shift
		if view.has_point(foot) and not panels.any(func(panel: Rect2) -> bool: return panel.has_point(foot)):
			continue
		# 몸이 반 넘게 보이면 그림으로 충분하다. 초상이 그 몸을 가리지 않게 표시하지 않는다.
		if _seen_share(unit, view, panels, shift) > 0.5:
			continue
		# 화면 가운데에서 적 쪽으로 그은 선이 사각형 둘레와 만나는 자리.
		var way: Vector2 = foot - center
		var reach: Vector2 = way.abs() / (free.size / 2.0)
		var at: Vector2 = (center + way / maxf(maxf(reach.x, reach.y), 0.001)).round()
		var side: Vector2 = Vector2(signf(way.x), 0) if reach.x > reach.y else Vector2(0, signf(way.y))
		# 전투 로그·펼친 유닛 정보·고정한 스킬 설명처럼 여백보다 큰 패널과 겹치면 화살표까지 맵 쪽으로 비켜 놓는다.
		var room: float = BOX / 2.0 + ARROW_GAP + ARROW
		for panel: Rect2 in panels:
			if not Rect2(at, Vector2.ZERO).grow(room).intersects(panel):
				continue
			var y: float = ceilf(panel.end.y + room) if panel.get_center().y < center.y else floorf(panel.position.y - room)
			# 화면 높이를 거의 채운 패널은 위아래에 자리가 없으므로 옆으로 비킨다.
			if y >= free.position.y and y <= free.end.y:
				at.y = y
			else:
				at.x = ceilf(panel.end.x + room) if panel.get_center().x < center.x else floorf(panel.position.x - room)
		var merged: bool = false
		for mark: Dictionary in found:
			if (mark["at"] as Vector2).distance_to(at) < MERGE:
				mark["count"] += 1
				merged = true
				break
		if not merged:
			found.append({"art": unit.get_art_id(), "at": at, "side": side, "count": 1})
	return found


## 몸 그림이 화면과 HUD 사이로 보이는 몫(0~1). 대기 그림이 있는 영역 안의 점들이 보이는지로 어림한다.
func _seen_share(unit: CombatUnit, view: Rect2, panels: Array[Rect2], shift: Vector2) -> float:
	var canvas: Transform2D = unit.get_global_transform_with_canvas()
	var used: Rect2 = _used_rect(unit.get_art_id())
	var corner: Vector2 = ((used.position - CombatUnit.SPRITE_PIVOT) * CombatUnit.SPRITE_SCALE
		+ Vector2(0, unit.floor_offset_y + unit.body_offset_y))
	var step: Vector2 = used.size * CombatUnit.SPRITE_SCALE / BODY_SAMPLES
	var seen: int = 0
	for row: int in range(BODY_SAMPLES):
		for column: int in range(BODY_SAMPLES):
			var point: Vector2 = canvas * (corner + Vector2(column + 0.5, row + 0.5) * step) + shift
			if view.has_point(point) and not panels.any(func(panel: Rect2) -> bool: return panel.has_point(point)):
				seen += 1
	return seen / float(BODY_SAMPLES * BODY_SAMPLES)


static func _art(art_id: String) -> Texture2D:
	return load("res://scenes/combat/art/units/%s/idle/left/000.png" % art_id) as Texture2D


func _used_rect(art_id: String) -> Rect2:
	if not _used.has(art_id):
		_used[art_id] = Rect2(_art(art_id).get_image().get_used_rect())
	return _used[art_id]


## 지금 보이고 마우스를 막는 HUD의 자리.
func _hud_panels() -> Array[Rect2]:
	var panels: Array[Control] = [hud.stand_button, hud.undo_button, hud.pinned_card(), hud.concentration_panel]
	for path: String in ["TopLeftBadge", "GoldBadge", "OrderScroll", "UnitDetails/UnitPanel", "CombatLog", "EndTurn"]:
		panels.append(hud.get_node(path) as Control)
	var rects: Array[Rect2] = hud.dock_rects()
	for panel: Control in panels:
		if panel.is_visible_in_tree():
			rects.append(panel.get_global_rect())
	return rects


func _draw() -> void:
	for mark: Dictionary in marks:
		var box: Rect2 = Rect2((mark["at"] as Vector2) - Vector2.ONE * BOX / 2.0, Vector2.ONE * BOX)
		draw_style_box(UiFrames.box("portrait_enemy"), box)
		_draw_art(mark["art"], box.grow(-2.0))
		var side: Vector2 = mark["side"]
		var base: Vector2 = box.get_center() + side * (BOX / 2.0 + ARROW_GAP)
		var across: Vector2 = Vector2(side.y, side.x) * ARROW
		draw_colored_polygon(PackedVector2Array([base + side * ARROW, base + across, base - across]), COLOR)
		if mark["count"] > 1:
			var text: String = str(mark["count"])
			var font: Font = get_theme_default_font()
			var font_size: int = get_theme_default_font_size()
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var badge: Rect2 = Rect2(box.end - Vector2(width + 2.0, 12.0), Vector2(width + 3.0, 13.0))
			draw_rect(badge, CombatMap.OUTER_COLOR)
			draw_string(font, badge.position + Vector2(2.0, 11.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


## 그림이 있는 영역의 가운데를 칸 가운데에 맞춘다. 칸보다 큰 쪽은 가로는 가운데, 세로는 위를 남긴다.
func _draw_art(art_id: String, box: Rect2) -> void:
	var art: Texture2D = _art(art_id)
	var used: Rect2 = _used_rect(art_id)
	var size_in_art: Vector2 = box.size / ART_SCALE
	var from: Vector2 = (used.get_center() - size_in_art / 2.0).round()
	if used.size.y > size_in_art.y:
		from.y = used.position.y
	var region: Rect2 = Rect2(from, size_in_art).intersection(Rect2(Vector2.ZERO, art.get_size()))
	draw_texture_rect_region(art, Rect2(box.position + (region.position - from) * ART_SCALE, region.size * ART_SCALE), region)
