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
## `_wall_entry`가 벽에 들지 않았음을 알리는 값.
const NO_ENTRY: Vector2i = Vector2i(-1, 1)
const DEFAULT_WALL_HEIGHT: int = 3
## 그림이 칸을 다 채우지 않는 것은 그려진 만큼만 가린다. 여기에도 무너진 벽에도 들지 않는 집·바위벽·높은 바닥은 칸 전체가 가린다.
## 칸 가운데에 선 둥근 것의 반지름(칸의 1/10). 나무는 잎이 화살보다 위에 있어 줄기와 뿌리만 본다.
const ROUND_RADII: Dictionary[String, int] = {"crate": 4, "rock": 4, "enemy": 4, "tree": 3}
## 무너진 벽은 칸을 가로로 가로지르는 얇은 벽이다. 벽 그림에 겹쳐 보이는 땅(벽과 그 뒤)만 가리고, 벽 앞과 화면 오른쪽 모서리의 땅은 비어 보인다.
## 가려진 땅은 칸 가운데를 (0, 0)으로 두었을 때 y < 1/10이고 x - y < 1/2인 곳이다. 둘 다 [x의 계수, y의 계수, 이보다 작아야 하는 값]이다.
const WALL_BOUNDS: Array[Vector3i] = [Vector3i(0, 10, 1), Vector3i(2, -2, 1)]
## 나란히 서면 그림이 맞닿아 그 사이로 쏠 수 없는 둥근 것. 나무 줄기 사이는 눈에 띄게 비어 있어 여기에 없다.
const TOUCHING_KINDS: Array[String] = ["crate", "rock", "enemy"]
const PIT_TOP4: int = -1000000
## 무엇을 들었든 엄폐에 막히는 원거리 동작(#1202). 화살과 병은 겨누는 칸을, 효시는 띠 안의 적 하나하나를 본다.
const DIRECT_ACTIONS: Array[String] = ["trick_arrow", "firework_arrow", "oil_throw", "oil_bottle", "poison_fog_bottle", "water_bottle", "whistle"]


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


## 엄폐 위로 넘겨 쏘는 곡사 동작인지. 쐐기돌과, 바람 활처럼 직사를 곡사로 바꾼 무기의 기본 공격이다.
static func is_lobbed(actor: CombatUnit, action: String) -> bool:
	if actor == null or is_direct_fire(actor, action):
		return false
	return action == "keystone" or (action == "attack"
		and bool(CombatUnitDefinitions.for_unit(actor.kind, actor.is_ally).get("direct_fire", false)))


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
			# 그려진 몸을 비껴 지나가면 바닥 높이만 본다. 맞닿아 선 둥근 것 두 개 사이로 지나가면 모서리 규칙처럼 막는다.
			var line: Vector2i = Vector2i(dx, dy)
			var offset: Vector2i = cell - origin
			var missed: bool = _misses_body(info, line, offset, p_prev, p_next, q)
			if missed:
				var side: int = signi(line.x * offset.y - line.y * offset.x)
				if (not grazed.is_empty() and info["kind"] in TOUCHING_KINDS and grazed[1] == -side
					and z_prev_q < top4 * q and z_prev_q < int(grazed[2]) * q):
					_block_pair(result, grazed[0], cell, grazed[3], info, z_prev_q, q)
					result.hit_t = float(p_prev) / float(q)
					return result
				grazed = [cell, side, top4, info] if info["kind"] in TOUCHING_KINDS else []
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
				if not missed:
					# 몸에 닿기 전에 바닥보다 낮아지면 땅에 먼저 막힌 것이다.
					var ground_t: float = INF
					if z_prev_q < floor4 * q:
						ground_t = float(p_prev) / float(q)
					elif dz4 < 0:
						ground_t = float(z_start4 - floor4) / float(-dz4)
					result.hit_t = minf(ground_t, maxf(result.hit_t, _body_entry(info, line, offset, p_prev, p_next, q)))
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
			if z_corner_q < _corner_top4(info_a, Vector2i(-sx, sy)) * q and z_corner_q < _corner_top4(info_b, Vector2i(sx, -sy)) * q:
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


## 선분이 칸 안에 그려진 몸을 비껴 지나가는지. 칸을 채우는 것이면 거짓이다. 딱 가장자리를 스치면 비껴간 것으로 본다.
static func _misses_body(info: Dictionary, line: Vector2i, offset: Vector2i, p_prev: int, p_next: int, q: int) -> bool:
	var kind: String = info["kind"]
	if ROUND_RADII.has(kind):
		# 가운데에서 선분까지의 거리는 |선분 × 칸| ÷ |선분|이다.
		var cross: int = line.x * offset.y - line.y * offset.x
		var radius: int = ROUND_RADII[kind]
		return cross * cross * 100 >= line.length_squared() * radius * radius
	if kind == "ruin_wall":
		return _wall_entry(line, offset, p_prev, p_next, q) == NO_ENTRY
	return false


## 선분이 칸 안(p_prev/q..p_next/q)에서 무너진 벽이 가리는 땅에 처음 드는 위치를 분수(분자, 분모)로 준다. 들지 않으면 NO_ENTRY다.
## 가장자리를 스치기만 하면 들지 않은 것이다.
static func _wall_entry(line: Vector2i, offset: Vector2i, p_prev: int, p_next: int, q: int) -> Vector2i:
	var from: Vector2i = Vector2i(p_prev, q)
	var to: Vector2i = Vector2i(p_next, q)
	for bound: Vector3i in WALL_BOUNDS:
		# 선분 매개변수 t에서 slope × t < room이어야 한다.
		var slope: int = bound.x * line.x + bound.y * line.y
		var room: int = bound.z + bound.x * offset.x + bound.y * offset.y
		if slope == 0:
			if room <= 0:
				return NO_ENTRY
		elif slope > 0:
			if room * to.y < to.x * slope:
				to = Vector2i(room, slope)
		elif -room * from.y > from.x * -slope:
			from = Vector2i(-room, -slope)
	return from if from.x * to.y < to.x * from.y else NO_ENTRY


## 선분이 그려진 몸에 처음 닿는 위치(선분 매개변수). 막히는 지점을 그릴 때만 쓴다. 칸을 채우는 것은 0이라 칸에 드는 곳이 그대로 남는다.
static func _body_entry(info: Dictionary, line: Vector2i, offset: Vector2i, p_prev: int, p_next: int, q: int) -> float:
	var kind: String = info["kind"]
	if ROUND_RADII.has(kind):
		var length: float = Vector2(line).length()
		var miss: float = float(line.x * offset.y - line.y * offset.x) / length
		var radius: float = ROUND_RADII[kind] / 10.0
		return (Vector2(line).dot(Vector2(offset)) / length - sqrt(maxf(0.0, radius * radius - miss * miss))) / length
	if kind == "ruin_wall":
		var entry: Vector2i = _wall_entry(line, offset, p_prev, p_next, q)
		return float(entry.x) / entry.y
	return 0.0


## 칸 모서리 점까지 닿는 윗면. 나무 줄기 둘레와, 무너진 벽의 뒤쪽 끝(-1, -1)이 아닌 모서리는 비어 있어 바닥 높이만 본다.
static func _corner_top4(info: Dictionary, corner: Vector2i) -> int:
	var kind: String = info["kind"]
	if (kind == "ruin_wall" and corner != Vector2i(-1, -1)) or (ROUND_RADII.has(kind) and kind not in TOUCHING_KINDS):
		return info["floor4"]
	return info["top4"]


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
