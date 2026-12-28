class_name CombatCover
extends RefCounted
## 3차원 중심 선분 기반 전엄폐 판정(docs/design/combat/cover.md 4장, #358).
## 높이에 4를 곱한 정수 연산으로 스침 통과(z_line >= z_top)와 모서리 점 규칙을 오차 없이 판정한다.

const UNIT_HEIGHT_DEFAULT: int = 2
const UNIT_HEIGHT_SPIDERLING: int = 1
const OBJECT_HEIGHTS: Dictionary[String, int] = {
	"crate": 1,
	"rock": 2,
	"rock_wall": 2,
	"ruin_wall": 3,
	"tree": 3,
	"cottage": 4,
}
const DEFAULT_WALL_HEIGHT: int = 3
## 칸 가운데에 서 있고 가장자리가 비어 보이는 것. 선분이 가운데에서 BODY_RADIUS(칸의 0.4)보다 멀리 지나가면 막지 않는다.
## 벽·집·바위벽·높은 바닥은 칸을 꽉 채우므로 여기에 없다.
const ROUND_KINDS: Array[String] = ["crate", "rock", "tree", "enemy"]
## 반지름 0.4의 제곱(4/25). 정수로만 견주려고 분자와 분모로 둔다.
const BODY_RADIUS_SQUARED: Vector2i = Vector2i(4, 25)
const PIT_TOP4: int = -1000000
## 무엇을 들었든 엄폐에 막히는 원거리 동작(#1202). 앞의 넷은 겨누는 칸을, 효시는 띠 안의 적 하나하나를 본다.
const DIRECT_ACTIONS: Array[String] = ["trick_arrow", "firework_arrow", "oil_throw", "oil_bottle", "whistle"]


class Result extends RefCounted:
	## 0.0 = 통과, 1.0 = 전엄폐 막힘. 반엄폐 확장을 위해 정도(ratio)로 돌려준다.
	var blocked: bool = false
	var ratio: float = 0.0
	var blocking_cells: Array[Vector2i] = []
	var reason: String = ""
	## 선분 매개변수 [0.0, 1.0]에서 처음 막히는 위치. 통과면 1.0이다.
	var hit_t: float = 1.0


static func unit_height(unit: CombatUnit) -> int:
	if unit == null:
		return UNIT_HEIGHT_DEFAULT
	return UNIT_HEIGHT_SPIDERLING if unit.kind == CombatUnit.Kind.SPIDERLING else UNIT_HEIGHT_DEFAULT


static func object_height(kind: String) -> int:
	return OBJECT_HEIGHTS.get(kind, DEFAULT_WALL_HEIGHT)


## 엄폐에 막히는 동작인지. DIRECT_ACTIONS는 늘 막히고, 기본 공격("attack")과 애기살 퍼붓기("arrow_barrage")는 유닛 정의의 direct_fire를 따른다.
## 장착 무기의 direct_fire(바람 활)는 기본 공격만 바꾼다.
static func is_direct_fire(actor: CombatUnit, action: String) -> bool:
	if actor == null:
		return false
	if action in DIRECT_ACTIONS:
		return true
	if action not in ["attack", "arrow_barrage"]:
		return false
	var base: bool = CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally).get("direct_fire", false)
	return bool(CombatLoot.weapon_property(actor, "direct_fire", base)) if action == "attack" else base


static func floor_height(grid: CombatGrid, cell: Vector2i) -> int:
	if grid == null or grid.water_cells.has(cell):
		return 0
	return grid.height_at(cell)


static func check_unit(grid: CombatGrid, attacker: CombatUnit, target: CombatUnit,
		from_cell: Vector2i = Vector2i(-1, -1)) -> Result:
	if grid == null or attacker == null or target == null:
		return Result.new()
	var origin: Vector2i = attacker.cell if from_cell == Vector2i(-1, -1) else from_cell
	return evaluate(grid, origin, unit_height(attacker), target.cell, unit_height(target), attacker.is_ally)


static func check_prop(grid: CombatGrid, attacker: CombatUnit, prop: CombatGrid.Prop,
		from_cell: Vector2i = Vector2i(-1, -1)) -> Result:
	if grid == null or attacker == null or prop == null:
		return Result.new()
	var origin: Vector2i = attacker.cell if from_cell == Vector2i(-1, -1) else from_cell
	return evaluate(grid, origin, unit_height(attacker), prop.cell, object_height(prop.kind), attacker.is_ally)


## 칸을 겨누는 동작의 판정(#1202). 끝 높이는 그 칸에 있는 유닛이나 물체의 것이고, 빈 칸은 키 2인 유닛이 선 것으로 본다(cover.md 2-1).
static func check_cell(grid: CombatGrid, attacker: CombatUnit, cell: Vector2i,
		from_cell: Vector2i = Vector2i(-1, -1)) -> Result:
	if grid == null or attacker == null:
		return Result.new()
	var origin: Vector2i = attacker.cell if from_cell == Vector2i(-1, -1) else from_cell
	return evaluate(grid, origin, unit_height(attacker), cell, _aimed_height(grid, cell), attacker.is_ally)


static func _aimed_height(grid: CombatGrid, cell: Vector2i) -> int:
	var prop: CombatGrid.Prop = grid.prop_at(cell)
	if prop != null:
		return object_height(prop.kind)
	return OBJECT_HEIGHTS["tree"] if grid.is_tree(cell) else unit_height(grid.unit_at(cell))


## 공격자(origin, attacker_height)에서 대상(target_cell, target_height)까지의 3차원 선분 엄폐 판정.
static func evaluate(grid: CombatGrid, origin: Vector2i, attacker_height: int,
		target_cell: Vector2i, target_height: int, attacker_is_ally: bool) -> Result:
	var result: Result = Result.new()
	if grid == null or origin == target_cell:
		return result
	var dx: int = target_cell.x - origin.x
	var dy: int = target_cell.y - origin.y
	var adx: int = absi(dx)
	var ady: int = absi(dy)
	var sx: int = signi(dx)
	var sy: int = signi(dy)
	var z_start4: int = floor_height(grid, origin) * 4 + attacker_height * 3
	var z_end4: int = floor_height(grid, target_cell) * 4 + target_height * 2
	var dz4: int = z_end4 - z_start4
	var q: int = 2 * maxi(1, adx) * maxi(1, ady)
	var step_x: int = q / (2 * adx) if adx > 0 else q
	var step_y: int = q / (2 * ady) if ady > 0 else q
	var k: int = 0
	var m: int = 0
	var cx: int = origin.x
	var cy: int = origin.y
	var p_prev: int = 0
	# 바로 앞 칸에서 비껴 지나간 둥근 것. [칸, 선분의 어느 쪽인지(±1), 윗면, 정보]이고 없으면 비어 있다.
	var grazed: Array = []
	while true:
		var px: int = (2 * k + 1) * step_x if k < adx else q
		var py: int = (2 * m + 1) * step_y if m < ady else q
		var p_next: int = mini(px, py)
		var cell: Vector2i = Vector2i(cx, cy)
		if cell != origin and cell != target_cell:
			var info: Dictionary = _cell_blocker(grid, cell, attacker_is_ally)
			var top4: int = info["top4"]
			var floor4: int = info["floor4"]
			var z_prev_q: int = z_start4 * q + dz4 * p_prev
			var z_next_q: int = z_start4 * q + dz4 * p_next
			# 둥근 것을 비껴 지나가면 몸은 막지 않고 바닥 높이만 본다. 양옆의 두 개 사이로 지나가면 모서리 규칙처럼 막는다.
			var side: int = _missed_side(info, Vector2i(dx, dy), cell - origin)
			if side != 0:
				if (not grazed.is_empty() and grazed[1] == -side
					and z_prev_q < top4 * q and z_prev_q < int(grazed[2]) * q):
					_block_pair(result, grazed[0], cell, grazed[3], info, z_prev_q, q)
					result.hit_t = float(p_prev) / float(q)
					return result
				grazed = [cell, side, top4, info]
				top4 = floor4
			else:
				grazed = []
			if z_prev_q < top4 * q or z_next_q < top4 * q:
				result.blocked = true
				result.ratio = 1.0
				result.blocking_cells = [cell]
				var min_z_q: int = mini(z_prev_q, z_next_q)
				result.reason = _reason_for(info, min_z_q < floor4 * q)
				if z_prev_q < top4 * q or dz4 == 0:
					result.hit_t = float(p_prev) / float(q)
				else:
					result.hit_t = clampf(float(z_start4 - top4) / float(-dz4), float(p_prev) / float(q), float(p_next) / float(q))
				return result
		if p_next == q:
			break
		if px == py:
			# 정확히 칸 모서리 점을 지남: 닿기만 하는 두 칸이 둘 다 막혀야 막힘.
			var side_a: Vector2i = Vector2i(cx + sx, cy)
			var side_b: Vector2i = Vector2i(cx, cy + sy)
			var info_a: Dictionary = _cell_blocker(grid, side_a, attacker_is_ally)
			var info_b: Dictionary = _cell_blocker(grid, side_b, attacker_is_ally)
			var z_corner_q: int = z_start4 * q + dz4 * p_next
			if z_corner_q < int(info_a["top4"]) * q and z_corner_q < int(info_b["top4"]) * q:
				_block_pair(result, side_a, side_b, info_a, info_b, z_corner_q, q)
				result.hit_t = float(p_next) / float(q)
				return result
			grazed = []
			cx += sx
			cy += sy
			k += 1
			m += 1
		elif px < py:
			cx += sx
			k += 1
		else:
			cy += sy
			m += 1
		p_prev = p_next
	return result


## 선분이 둥근 것의 가운데에서 반지름 이상 떨어져 지나가면 그것이 선분의 어느 쪽에 있는지(±1). 몸에 닿거나 칸을 채우는 것이면 0이다.
## 가운데에서 선분까지의 거리는 |선분 × 칸| ÷ |선분|이고, 딱 반지름이면 스치는 것이라 비껴간 것으로 본다.
static func _missed_side(info: Dictionary, line: Vector2i, offset: Vector2i) -> int:
	if info["kind"] not in ROUND_KINDS:
		return 0
	var cross: int = line.x * offset.y - line.y * offset.x
	if cross * cross * BODY_RADIUS_SQUARED.y < line.length_squared() * BODY_RADIUS_SQUARED.x:
		return 0
	return signi(cross)


## 두 칸이 함께 막음. 앞 칸(가로, 세로 순)의 이름을 이유로 쓴다.
static func _block_pair(result: Result, a: Vector2i, b: Vector2i, info_a: Dictionary, info_b: Dictionary,
		z_q: int, q: int) -> void:
	result.blocked = true
	result.ratio = 1.0
	var a_first: bool = a.x < b.x if a.x != b.x else a.y < b.y
	var cells: Array[Vector2i] = [a, b]
	if not a_first:
		cells.reverse()
	result.blocking_cells = cells
	var first_info: Dictionary = info_a if a_first else info_b
	result.reason = _reason_for(first_info, z_q < int(first_info["floor4"]) * q)


static func _cell_blocker(grid: CombatGrid, cell: Vector2i, attacker_is_ally: bool) -> Dictionary:
	if not grid.is_inside(cell) or grid.pits.has(cell):
		return {"top4": PIT_TOP4, "floor4": PIT_TOP4, "kind": "pit"}
	var base: int = floor_height(grid, cell)
	var extra: int = 0
	var kind: String = "terrain"
	if grid.blocked_cells.has(cell):
		if grid.trees.has(cell):
			extra = OBJECT_HEIGHTS["tree"]
			kind = "tree"
		elif grid.scenery_kinds.has(cell):
			kind = grid.scenery_kinds[cell]
			extra = object_height(kind)
		else:
			extra = DEFAULT_WALL_HEIGHT
			kind = "ruin_wall"
	else:
		var prop: CombatGrid.Prop = grid.prop_at(cell)
		if prop != null:
			kind = prop.kind
			extra = object_height(prop.kind)
		else:
			var unit: CombatUnit = grid.unit_at(cell)
			if unit != null and unit.is_ally != attacker_is_ally:
				kind = "enemy"
				extra = unit_height(unit)
	return {"top4": (base + extra) * 4, "floor4": base * 4, "kind": kind}


static func _reason_for(info: Dictionary, blocked_by_terrain: bool) -> String:
	if blocked_by_terrain:
		return TranslationServer.tr("지형에 가려짐")
	match str(info.get("kind", "terrain")):
		"crate":
			return TranslationServer.tr("나무 상자에 가려짐")
		"rock":
			return TranslationServer.tr("바위에 가려짐")
		"rock_wall":
			return TranslationServer.tr("바위벽에 가려짐")
		"tree":
			return TranslationServer.tr("나무에 가려짐")
		"cottage":
			return TranslationServer.tr("집에 가려짐")
		"ruin_wall":
			return TranslationServer.tr("벽에 가려짐")
		"enemy":
			return TranslationServer.tr("적에게 가려짐")
		_:
			return TranslationServer.tr("지형에 가려짐")
