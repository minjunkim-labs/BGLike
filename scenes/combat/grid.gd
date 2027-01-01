class_name CombatGrid
extends RefCounted
## 높이를 가진 바닥을 상하좌우와 대각선 8방향으로 연결한 사각 격자(docs/design/combat/diagonal.md).
## 인접(Bordering)은 상하좌우 4칸, 주변(Surrounding)은 대각선을 더한 8칸이다.

## 상하좌우. 바위가 구르는 방향도 이 넷이다.
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)
]
## 이동과 주변의 8방향. 같은 비용의 경로와 AI 선택은 이 순서(상하좌우 먼저, 대각 뒤)를 따른다.
const ALL_DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)
]
## 주변 8칸을 시계방향으로 돈 고리. 격자는 y가 아래로 커지므로 (x, y) → (-y, x)가 화면에서 시계방향 90도다.
const RING: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)
]

class Prop extends RefCounted:
	var cell: Vector2i
	var kind: String
	var hit_points: int = 6
	var max_hit_points: int = 6
	## 바위벽을 세운 마법사. 다른 오브젝트는 null이다. 정하면 내구도도 그 마법사의 것으로 가득 찬다.
	var caster: CombatUnit:
		set(value):
			caster = value
			if caster != null:
				max_hit_points = CombatProps.wall_durability(caster)
				hit_points = max_hit_points

	func _init(position: Vector2i, object_kind: String) -> void:
		cell = position
		kind = object_kind
		max_hit_points = CombatProps.max_hit_points(object_kind)
		hit_points = max_hit_points


var props: Array[Prop] = []
var units: Array[CombatUnit] = []
var map_size: Vector2i = Vector2i(10, 10)
var heights: Dictionary[Vector2i, int] = {}
var pits: Array[Vector2i] = []
var blocked_cells: Array[Vector2i] = []
## 맵에 처음부터 있는 물 칸. 물 칸의 규칙은 물병으로 만든 칸까지 보는 is_water()로 묻는다.
var water_cells: Array[Vector2i] = []
## 물병이 잠시 물로 바꾼 칸(#1229). CombatGrounds가 장판이 바뀔 때 맞춘다.
var poured_cells: Array[Vector2i] = []
## 개미지옥 장판 칸. CombatGrounds가 장판이 바뀔 때 맞추고, 그 칸에 선 공격자의 명중굴림이 불리다(마법사 문서).
var antlion_cells: Array[Vector2i] = []
## 개미지옥 칸을 혼자 깐 유닛. 자기 개미지옥은 자신에게 듣지 않는다. 여럿이 겹쳐 깐 칸은 null이다.
var antlion_owners: Dictionary[Vector2i, CombatUnit] = {}
## 서 있는 나무 칸. blocked_cells의 부분집합이고, 화염이 닿으면 둘 다에서 빠진다(환경요소 5장).
var trees: Array[Vector2i] = []
## 장식 칸의 종류(tree, ruin_wall, cottage). 비어 있으면 blocked_cells는 기본 벽(높이 3)으로 본다(#358).
var scenery_kinds: Dictionary[Vector2i, String] = {}


class Routes extends RefCounted:
	var parents: Dictionary[Vector2i, Vector2i] = {}
	var costs: Dictionary[Vector2i, int] = {}


## 지금 물 칸인지. 맵의 물 칸과 물병으로 만든 물 칸은 규칙이 같다.
func is_water(cell: Vector2i) -> bool:
	return cell in water_cells or cell in poured_cells


## 체비쇼프 거리. 이동 비용, 사거리, 영역이 모두 이 거리를 쓴다.
static func distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(b.x - a.x), absi(b.y - a.y))


## 두 칸 중심 사이 직선 거리의 제곱. 체비쇼프 거리가 같은 칸 가운데 눈으로 보기에 가까운 칸을 고를 때 쓴다.
static func straight_distance_squared(a: Vector2i, b: Vector2i) -> int:
	return (b - a).length_squared()


## 상하좌우 4칸.
static func bordering_cells(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in DIRECTIONS:
		result.append(cell + direction)
	return result


## 대각선을 포함한 8칸. 높이와 모서리는 보지 않는다(are_surrounding이 본다).
static func surrounding_cells(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in ALL_DIRECTIONS:
		result.append(cell + direction)
	return result


## 화면에서 본 방향의 이름. 아이소메트릭이라 격자의 오른쪽은 화면의 오른쪽 아래다. 여덟 방향이 아니면 화면에서 가장 가까운 방향이다.
static func direction_name(offset: Vector2i) -> String:
	if offset == Vector2i.ZERO:
		return TranslationServer.tr("방향 없음")
	var names: Array[String] = [
		TranslationServer.tr("오른쪽 아래"), TranslationServer.tr("아래"), TranslationServer.tr("왼쪽 아래"), TranslationServer.tr("왼쪽"),
		TranslationServer.tr("왼쪽 위"), TranslationServer.tr("위"), TranslationServer.tr("오른쪽 위"), TranslationServer.tr("오른쪽"),
	]
	var aim: float = _screen_angle(offset)
	var nearest: Vector2i = ALL_DIRECTIONS[0]
	for direction: Vector2i in ALL_DIRECTIONS:
		if absf(angle_difference(aim, _screen_angle(direction))) < absf(angle_difference(aim, _screen_angle(nearest))):
			nearest = direction
	return names[posmod(roundi(Vector2(nearest).angle() / (PI / 4.0)), names.size())]


## 칸 사이의 방향을 화면에 그린 각도. 칸의 두 축은 화면에서 가로와 세로가 2대 1인 대각선이다.
static func _screen_angle(offset: Vector2i) -> float:
	return Vector2(offset.x - offset.y, (offset.x + offset.y) / 2.0).angle()


static func push_destination(origin: Vector2i, target: Vector2i) -> Vector2i:
	return target * 2 - origin


func unit_at(cell: Vector2i) -> CombatUnit:
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.cell == cell:
			return unit
	return null


func prop_at(cell: Vector2i) -> Prop:
	for prop: Prop in props:
		if prop.hit_points > 0 and prop.cell == cell:
			return prop
	return null


func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < map_size.x and cell.y < map_size.y


func height_at(cell: Vector2i) -> int:
	return heights.get(cell, 0)


func is_floor(cell: Vector2i) -> bool:
	return is_inside(cell) and not pits.has(cell)


func is_blocked(cell: Vector2i) -> bool:
	return is_wall(cell) or prop_at(cell) != null


func is_wall(cell: Vector2i) -> bool:
	return not is_inside(cell) or blocked_cells.has(cell)


func is_tree(cell: Vector2i) -> bool:
	return trees.has(cell)


## 나무를 태운다. 서 있는 나무가 아니면 false다. 그 칸은 원래 높이의 열린 바닥이 된다.
func burn_tree(cell: Vector2i) -> bool:
	if not trees.has(cell):
		return false
	trees.erase(cell)
	blocked_cells.erase(cell)
	scenery_kinds.erase(cell)
	return true


## trees_open이면 서 있는 나무를 벽으로 보지 않는다. 화염 동작의 목표·영역 계산이 쓴다.
func _is_wall_for(cell: Vector2i, trees_open: bool) -> bool:
	return not is_inside(cell) or (blocked_cells.has(cell) and not (trees_open and trees.has(cell)))


## 인접: 상하좌우 1칸이면서 높이 차 1 이하. 대각선을 빼는 규칙(팔랑크스, 새끼 낳기)이 쓴다.
func are_bordering(a: Vector2i, b: Vector2i) -> bool:
	return (b - a) in DIRECTIONS and absi(height_at(a) - height_at(b)) <= 1


## 주변: 대각선을 포함한 1칸이면서 높이 차 1 이하이고 벽 모서리에 막히지 않음. 걷기, 근접 공격, 기회 공격, 반격이 쓴다.
func are_surrounding(a: Vector2i, b: Vector2i) -> bool:
	return distance(a, b) == 1 and absi(height_at(a) - height_at(b)) <= 1 and not is_corner_blocked(a, b)


## 대각선 한 칸의 두 옆 칸(가로 칸, 세로 칸)이 모두 벽이나 물체로 막혔는지. 유닛과 높이는 막지 않는다.
func is_corner_blocked(from: Vector2i, to: Vector2i) -> bool:
	return (absi(to.x - from.x) == 1 and absi(to.y - from.y) == 1
		and is_blocked(Vector2i(to.x, from.y)) and is_blocked(Vector2i(from.x, to.y)))


func path_to(actor: CombatUnit, destination: Vector2i, grounds: Array[Vector2i] = []) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if actor == null or not is_floor(destination) or is_blocked(destination) or unit_at(destination) != null:
		return path
	if not grounds.is_empty():
		return _path_avoiding_grounds(actor, destination, grounds)
	var routes: Routes = _search(actor.cell, map_size.x * map_size.y, destination)
	if not routes.parents.has(destination):
		return path
	var cursor: Vector2i = destination
	while cursor != actor.cell:
		path.push_front(cursor)
		cursor = routes.parents[cursor]
	return path


func _path_avoiding_grounds(actor: CombatUnit, destination: Vector2i, grounds: Array[Vector2i]) -> Array[Vector2i]:
	var layers: Array[Routes] = [Routes.new()]
	if is_blocked(actor.cell):
		return []
	layers[0].costs[actor.cell] = 0
	var best_depth: int = -1
	var best_cost: int = actor.movement_left + 1
	# 같은 칸도 남은 이동력이 다르면 이후에 고를 수 있는 우회 경로가 다르다.
	for depth: int in range(1, mini(actor.movement_left, map_size.x * map_size.y - 1) + 1):
		var layer: Routes = Routes.new()
		layers.append(layer)
		for here: Vector2i in layers[depth - 1].costs:
			for next: Vector2i in surrounding_cells(here):
				if (not is_floor(next) or is_blocked(next) or unit_at(next) != null
					or not are_surrounding(here, next)):
					continue
				var cost: int = layers[depth - 1].costs[here] + (1 if next in grounds else 0)
				if cost < layer.costs.get(next, best_cost + 1):
					layer.costs[next] = cost
					layer.parents[next] = here
		if layer.costs.has(destination) and layer.costs[destination] < best_cost:
			best_cost = layer.costs[destination]
			best_depth = depth
			if best_cost == 0:
				break
	var path: Array[Vector2i] = []
	var cursor: Vector2i = destination
	for depth: int in range(best_depth, 0, -1):
		path.push_front(cursor)
		cursor = layers[depth].parents[cursor]
	return path


## 착지 칸은 1~2칸 거리다. 거리 2는 출발 칸과 착지 칸 모두의 옆(대각선 포함)인 중간 칸을 하나 건너뛴다.
## 대각선으로 뛰는 구간에는 걷기와 같은 모서리 규칙을 적용한다.
func jump_path(actor: CombatUnit, destination: Vector2i) -> Array[Vector2i]:
	if (actor == null or not is_floor(actor.cell) or is_blocked(actor.cell)
		or not is_floor(destination) or is_blocked(destination) or unit_at(destination) != null):
		return []
	if height_at(destination) > height_at(actor.cell) + 2:
		return []
	var separation: int = distance(actor.cell, destination)
	if separation == 1 and not is_corner_blocked(actor.cell, destination):
		return [destination]
	if separation != 2:
		return []
	for step: Vector2i in surrounding_cells(actor.cell):
		if (not is_blocked(step) and distance(step, destination) == 1 and unit_at(step) == null
			and not is_corner_blocked(actor.cell, step) and not is_corner_blocked(step, destination)
			and (pits.has(step) or height_at(step) <= height_at(actor.cell) + 1)):
			return [step, destination]
	return []


## budget이 음수면 남은 이동력을 쓴다. 넘어진 유닛이 일어서기 비용을 뺀 이동력으로 보는 칸에 쓴다.
## vacated는 곧 비워질 칸이다. 거기 선 유닛을 없는 것으로 본다.
func reachable_cells(actor: CombatUnit, budget: int = -1, vacated: Vector2i = Vector2i(-1, -1)) -> Dictionary[Vector2i, int]:
	if actor == null:
		return {}
	var routes: Routes = _search(actor.cell, actor.movement_left if budget < 0 else budget, Vector2i(-1, -1), vacated)
	routes.costs.erase(actor.cell)
	return routes.costs


## origin에서 이동력과 상관없이 걸어서 닿는 칸까지의 걸음 수. 점유된 칸은 지나가지 못한다.
func walk_costs(origin: Vector2i) -> Dictionary[Vector2i, int]:
	return _search(origin, map_size.x * map_size.y).costs


func _search(origin: Vector2i, budget: int, destination: Vector2i = Vector2i(-1, -1), vacated: Vector2i = Vector2i(-1, -1)) -> Routes:
	var routes: Routes = Routes.new()
	if is_blocked(origin):
		return routes
	routes.parents[origin] = origin
	routes.costs[origin] = 0
	var frontier: Array[Vector2i] = [origin]
	var index: int = 0
	while index < frontier.size() and not routes.parents.has(destination):
		var here: Vector2i = frontier[index]
		index += 1
		var cost: int = routes.costs[here] + 1
		if cost > budget:
			continue
		# 이웃 순서는 같은 비용의 경로와 AI 선택을 결정한다.
		for direction: Vector2i in ALL_DIRECTIONS:
			var next: Vector2i = here + direction
			if (not routes.parents.has(next) and is_floor(next) and not is_blocked(next) and (next == vacated or unit_at(next) == null)
				and are_surrounding(here, next)):
				routes.parents[next] = here
				routes.costs[next] = cost
				frontier.append(next)
	return routes


static func in_range(origin: Vector2i, target: Vector2i, maximum: int, minimum: int = 1) -> bool:
	var separation: int = distance(origin, target)
	return separation >= minimum and separation <= maximum


func can_target(actor: CombatUnit, target: CombatUnit, action: String,
	from_cell: Vector2i = Vector2i(-1, -1), check_cover: bool = true) -> bool:
	if actor == null or target == null:
		return false
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	var bounds: Vector2i = CombatActionRules.range_bounds(actor, action)
	match CombatActionRules.range_kind(action):
		CombatActionRules.RangeKind.WEAPON:
			return (in_range(origin, target.cell, bounds.y, bounds.x)
				and (bounds.y > 1 or are_surrounding(origin, target.cell))
				and (not check_cover or not CombatCover.is_direct_fire(actor, action)
					or not CombatCover.check_unit(self, actor, target, origin).blocked))
		CombatActionRules.RangeKind.ADJACENT:
			return are_surrounding(origin, target.cell) and (action != "shove" or can_shove(actor, target, origin))
		CombatActionRules.RangeKind.FIXED:
			return in_range(origin, target.cell, bounds.y, bounds.x) and (action != "pull" or not pull_cells(actor, target, origin).is_empty())
		CombatActionRules.RangeKind.AIM:
			return in_range(origin, target.cell, bounds.y, bounds.x)
	return false


## 칸 조준으로 고를 수 있는 칸 (skill-types.md 5-2): 맵 안의 바닥이고 벽이 아니다. 높이·점유·상자·바위는 보지 않는다.
func is_aimable(cell: Vector2i, trees_open: bool = false) -> bool:
	return is_floor(cell) and not _is_wall_for(cell, trees_open)


## origin에서 거리 minimum~maximum인 고를 수 있는 칸. 장애물과 엄폐는 보지 않는다(CombatActions.aim_cells가 뺀다).
func aim_cells(origin: Vector2i, maximum: int, minimum: int = 0, trees_open: bool = false) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(maxi(0, origin.y - maximum), mini(map_size.y, origin.y + maximum + 1)):
		for x: int in range(maxi(0, origin.x - maximum), mini(map_size.x, origin.x + maximum + 1)):
			var cell: Vector2i = Vector2i(x, y)
			if in_range(origin, cell, maximum, minimum) and is_aimable(cell, trees_open):
				cells.append(cell)
	return cells


## props_block가 false면 상자·바위 칸도 영역에 넣는다. 칸 조준 영역이 쓴다.
func area_cells(center: Vector2i, radius: int, props_block: bool = true, trees_open: bool = false) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var blocks: Callable = is_blocked if props_block else func(cell: Vector2i) -> bool: return _is_wall_for(cell, trees_open)
	if radius < 0 or not is_floor(center) or blocks.call(center):
		return cells
	for y: int in range(maxi(0, center.y - radius), mini(map_size.y, center.y + radius + 1)):
		for x: int in range(maxi(0, center.x - radius), mini(map_size.x, center.x + radius + 1)):
			var cell: Vector2i = Vector2i(x, y)
			if (distance(center, cell) <= radius and is_floor(cell) and not blocks.call(cell)
				and absi(height_at(center) - height_at(cell)) <= 1):
				cells.append(cell)
	return cells


## 휩쓸기 (전사 문서): 주변 8칸의 고리에서 facing 칸과 그 좌우 2칸씩 이어진 반달 5칸을 시계방향으로 준다.
## around(강화)면 고리 8칸을 모두, wide(절대성공)면 그 뒤에 거리 2인 고리의 앞쪽 반달 9칸을 더한다.
## origin 바닥과 높이 차 1 이하인 칸만 넣고 맵 밖·낭떠러지·막힌 칸은 뺀다. 시야, 중간 칸, 벽 모서리는 보지 않는다.
## 정면은 맵 안의 주변 8칸 중 하나다.
func sweep_cells(origin: Vector2i, facing: Vector2i, around: bool = false, wide: bool = false) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if distance(origin, facing) != 1 or not is_inside(facing):
		return cells
	for step: Vector2i in sweep_steps(facing - origin, around, wide):
		var cell: Vector2i = origin + step
		if is_floor(cell) and not is_blocked(cell) and absi(height_at(origin) - height_at(cell)) <= 1:
			cells.append(cell)
	return cells


## 정면이 toward일 때 휩쓸기가 닿는 칸까지의 걸음. 지형은 보지 않는다.
static func sweep_steps(toward: Vector2i, around: bool = false, wide: bool = false) -> Array[Vector2i]:
	var steps: Array[Vector2i] = []
	var front: int = RING.find(toward)
	for turn: int in range(-2, 6 if around else 3):
		steps.append(RING[posmod(front + turn, RING.size())])
	if wide:
		# 거리 2인 고리의 16칸은 RING의 칸을 두 배로 늘린 자리와 그 사이의 자리가 번갈아 온다.
		for turn: int in range(-4, 5):
			var half: int = posmod(front * 2 + turn, RING.size() * 2)
			steps.append(RING[half / 2] + RING[(half + 1) / 2 % RING.size()])
	return steps


## 효시의 띠 (diagonal.md 2장): origin에서 aim으로 겨눈 선에서 중심까지의 거리가 1칸 이하인 앞쪽의 맵 안 칸. 맵 끝까지 이어진다.
## aim은 목표 지점이 아니라 방향만 정한다. 높이·벽·낭떠러지는 보지 않는다. 정수로만 셈해 반올림과 동점이 없다.
func band_cells(origin: Vector2i, aim: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if aim == origin or not is_inside(aim):
		return cells
	var line: Vector2i = aim - origin
	for y: int in range(map_size.y):
		for x: int in range(map_size.x):
			var gap: Vector2i = Vector2i(x, y) - origin
			var cross: int = gap.x * line.y - gap.y * line.x
			if gap.x * line.x + gap.y * line.y > 0 and cross * cross <= line.length_squared():
				cells.append(Vector2i(x, y))
	return cells


## origin에서 aim 쪽에 가장 가까운 상하좌우 방향. 두 축이 같으면 가로다. 같은 칸이면 (0, 0)이다.
static func straight_direction(origin: Vector2i, aim: Vector2i) -> Vector2i:
	var gap: Vector2i = aim - origin
	return Vector2i(signi(gap.x), 0) if absi(gap.x) >= absi(gap.y) else Vector2i(0, signi(gap.y))


## 지각 해일이 지나는 칸 (마법사 문서): origin 바로 앞부터 한 줄. 벽·오브젝트나 origin과 높이 차가 2 이상인 칸 앞에서 멈춘다.
## 낭떠러지는 길이를 쓰지만 결과에서는 뺀다.
func crust_wave_cells(origin: Vector2i, direction: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if direction not in DIRECTIONS:
		return cells
	for step: int in range(1, CombatActionRules.CRUST_WAVE_LENGTH + 1):
		var cell: Vector2i = origin + direction * step
		if is_blocked(cell):
			break
		if pits.has(cell):
			continue
		if absi(height_at(origin) - height_at(cell)) > 1:
			break
		cells.append(cell)
	return cells


## target이 주변 칸 쪽인 direction으로 최대 limit칸 밀리며 지나는 칸. 벽·벽 모서리·오브젝트·유닛·오르막 앞에서 멈추고 낭떠러지에서 끝난다.
## moved는 미리보기에서 먼저 옮긴 유닛의 칸이다. 낭떠러지로 떨어진 유닛은 자리를 비운다.
func push_path(target: CombatUnit, direction: Vector2i, limit: int, moved: Dictionary[CombatUnit, Vector2i] = {}) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if target.is_push_immune():
		return path
	var cell: Vector2i = moved.get(target, target.cell)
	for _step: int in range(limit):
		var next: Vector2i = cell + direction
		if not _is_open_slide(cell, next):
			break
		if units.any(func(unit: CombatUnit) -> bool:
				return unit != target and unit.hit_points > 0 and moved.get(unit, unit.cell) == next and not pits.has(next)):
			break
		path.append(next)
		if pits.has(next):
			break
		cell = next
	return path


func opponents_in_area(actor: CombatUnit, radius: int) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	if actor == null:
		return targets
	var cells: Array[Vector2i] = area_cells(actor.cell, radius)
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.is_ally != actor.is_ally and unit.cell in cells:
			targets.append(unit)
	return targets


func opponents_in_range(actor: CombatUnit, maximum: int) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if (unit.hit_points > 0 and unit.is_ally != actor.is_ally
			and in_range(actor.cell, unit.cell, maximum)):
			targets.append(unit)
	return targets


## origin에서 destination으로 스스로 옮기면 reactor의 기회 공격을 부르는지. 근접이 닿는 주변을 벗어날 때만 부른다(diagonal.md 1-2).
func leaves_reach(reactor: CombatUnit, origin: Vector2i, destination: Vector2i) -> bool:
	return are_surrounding(reactor.cell, origin) and not are_surrounding(reactor.cell, destination)


## 한 칸 움직여 설 수 있는 주변의 빈 칸(무빙샷).
func empty_surrounding_cells(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in surrounding_cells(origin):
		if is_floor(cell) and not is_blocked(cell) and are_surrounding(origin, cell) and unit_at(cell) == null:
			cells.append(cell)
	return cells


## 상하좌우의 빈 칸(새끼 낳기).
func empty_bordering_cells(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in bordering_cells(origin):
		if is_floor(cell) and not is_blocked(cell) and are_bordering(origin, cell) and unit_at(cell) == null:
			cells.append(cell)
	return cells


func pull_cells(actor: CombatUnit, target: CombatUnit,
	from_cell: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	var cells: Array[Vector2i] = []
	var nearest: int = map_size.length_squared()
	for cell: Vector2i in surrounding_cells(origin):
		var occupant: CombatUnit = unit_at(cell)
		if is_blocked(cell) or is_corner_blocked(origin, cell) or (occupant != null and occupant != actor):
			continue
		if not pits.has(cell) and (not are_surrounding(origin, cell) or height_at(cell) > height_at(target.cell)):
			continue
		var separation: int = straight_distance_squared(cell, target.cell)
		if separation < nearest:
			nearest = separation
			cells.clear()
		if separation == nearest:
			cells.append(cell)
	return cells


## from_cell을 주면 그 칸에 가서 미는 것으로 본다. 떠난 자리는 비어 있으므로 그리로도 밀 수 있다.
func can_shove(actor: CombatUnit, target: CombatUnit, from_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if actor == null or target == null:
		return false
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	if target.is_push_immune() or not are_surrounding(origin, target.cell):
		return false
	var destination: Vector2i = push_destination(origin, target.cell)
	return unit_at(destination) in [null, actor] and _is_open_slide(target.cell, destination)


## 밀린 유닛이 from에서 주변 칸 to로 갈 수 있는 지형인지. 막힌 칸, 벽 모서리, 더 높은 칸이면 멈춘다. to의 유닛은 보지 않는다.
func _is_open_slide(from: Vector2i, to: Vector2i) -> bool:
	return (not is_blocked(to) and not is_corner_blocked(from, to)
		and (pits.has(to) or height_at(to) <= height_at(from)))


func nearest_distance(cell: Vector2i, targets: Array[CombatUnit]) -> int:
	var nearest: int = map_size.x + map_size.y
	for target: CombatUnit in targets:
		nearest = mini(nearest, distance(cell, target.cell))
	return nearest


## 팔랑크스 (전사 문서): 기절하지 않은 전사와 인접한(상하좌우) 같은 편 아군의 AC가 오른다. 인접 아군이 있으면 전사도 같은 값을 받는다.
## 위치로 바로 계산하는 상시 효과이고 중첩하지 않는다. 값은 전사의 건강 주사위가 정한다.
func phalanx_bonus(unit: CombatUnit) -> int:
	var owner: CombatUnit = phalanx_owner(unit)
	return 0 if owner == null else CombatActionRules.phalanx_value(owner)


## 강화한 팔랑크스가 내성굴림에 더하는 값.
func phalanx_save_bonus(unit: CombatUnit, moved: Dictionary[CombatUnit, Vector2i] = {}) -> int:
	var owner: CombatUnit = phalanx_owner(unit, moved)
	return CombatActionRules.phalanx_value(owner) if owner != null and owner.has_upgrade("phalanx") else 0


## unit에게 팔랑크스를 주고 있는 전사. 없으면 null이다. moved는 아직 옮기지 않은 유닛이 가 있을 칸이고, 낭떠러지면 없는 것으로 본다.
func phalanx_owner(unit: CombatUnit, moved: Dictionary[CombatUnit, Vector2i] = {}) -> CombatUnit:
	if unit == null or unit.hit_points <= 0:
		return null
	for owner: CombatUnit in units:
		var owner_cell: Vector2i = moved.get(owner, owner.cell)
		if (owner.hit_points <= 0 or owner.is_stunned or owner.is_ally != unit.is_ally or pits.has(owner_cell)
				or not CombatActionRules.belongs_to(owner, "phalanx")):
			continue
		for ally: CombatUnit in units:
			var ally_cell: Vector2i = moved.get(ally, ally.cell)
			if (ally != owner and ally.hit_points > 0 and ally.is_ally == owner.is_ally and not pits.has(ally_cell)
					and (unit == owner or unit == ally) and are_bordering(owner_cell, ally_cell)):
				return owner
	return null


## unit이 남이 깐 개미지옥 위에 있는지. 마법사는 자기 개미지옥에 영향을 받지 않는다(마법사 문서).
func antlion_hinders(unit: CombatUnit) -> bool:
	return unit.cell in antlion_cells and antlion_owners.get(unit.cell) != unit


## 지금 위치의 AC. 유닛 AC에 팔랑크스를 더한다.
func armor_class(unit: CombatUnit) -> int:
	return unit.get_armor_class() + phalanx_bonus(unit)


## action의 명중 미리보기. 명중 능력치와 사거리는 동작을 따르고, 근접 동작(활 후려치기)은 원거리 요인을 받지 않는다.
func attack_preview(attacker: CombatUnit, target: CombatUnit, action: String = "attack") -> CombatChecks.AttackPreview:
	var preview: CombatChecks.AttackPreview = CombatChecks.AttackPreview.new()
	if (attacker == null or target == null or (attacker.is_ally == target.is_ally and action != "trick_arrow")
		or attacker.hit_points <= 0 or target.hit_points <= 0):
		return preview
	preview.valid_target = true
	if attacker.is_stunned:
		preview.blocked_reason = tr("기절하여 공격 불가")
	# 기회 공격·휩쓸기·십자 베기·반격은 기본 공격과 같은 사거리 판정을 쓴다.
	preview.in_range = can_target(attacker, target,
		action if action in CombatActionRules.MELEE_ACTIONS or action in ["trick_arrow", "arrow_barrage", "keystone"] else "attack")
	if (not preview.in_range and distance(attacker.cell, target.cell) == 1
			and is_corner_blocked(attacker.cell, target.cell)):
		preview.range_reason = tr("벽 모서리가 막힘")
	var ranged: bool = attacker.is_ranged_attack() and action not in CombatActionRules.MELEE_ACTIONS
	var advantages: int = 0
	var disadvantages: int = 0
	if target.is_stunned:
		advantages += 1
		preview.reasons.append(tr("기절한 대상"))
		preview.factors.add_advantage(tr("기절한 대상"))
	if ranged and height_at(attacker.cell) - height_at(target.cell) >= 2:
		advantages += 1
		preview.reasons.append(tr("고지대"))
		preview.factors.add_advantage(tr("고지대"))
	if ranged:
		for unit: CombatUnit in opponents_in_range(attacker, 1):
			if not unit.is_stunned and are_surrounding(attacker.cell, unit.cell):
				disadvantages += 1
				preview.reasons.append(tr("주변 적"))
				preview.factors.add_disadvantage(tr("주변 적"))
				break
	# 물 험지(환경요소 6장): 굴림 순간 공격자가 선 칸만 본다. 근접·원거리·스킬·기회 공격 모두다.
	if is_water(attacker.cell):
		disadvantages += 1
		preview.reasons.append(tr("물 위: 불리"))
		preview.factors.add_disadvantage(tr("물 위"))
	if antlion_hinders(attacker):
		disadvantages += 1
		preview.reasons.append(tr("개미지옥: 불리"))
		preview.factors.add_disadvantage(tr("개미지옥"))
	# 산만함(효시): 걸린 유닛의 모든 명중굴림에 불리 요인 하나 (능력치 기획서 4-7).
	if attacker.distracted_turns > 0:
		disadvantages += 1
		preview.reasons.append(tr("산만함"))
		preview.factors.add_disadvantage(tr("산만함"))
	preview.mode = CombatChecks.roll_mode(advantages, disadvantages)
	preview.armor_class = armor_class(target)
	if preview.in_range and preview.blocked_reason.is_empty():
		fill_chances(preview, attacker, CombatActionRules.hit_ability(attacker, action))
		preview.absolute_bonus = CombatActionRules.absolute_bonus_text(attacker, action, target)
	return preview


## 유리·불리를 넣은 명중률과 뺀 명중률, 그것을 셈할 수 있는 굴림의 범위와 면 수.
func fill_chances(preview: CombatChecks.AttackPreview, attacker: CombatUnit, ability: CombatUnit.Ability) -> void:
	var sides: int = attacker.get_ability_sides(ability)
	var bonus: int = attacker.get_hit_bonus()
	var modifier: int = attacker.get_ability_modifier(ability)
	var absolutes: int = attacker.get_absolute_faces(ability)
	preview.base_chance = CombatChecks.hit_chance(sides, bonus, preview.armor_class, CombatChecks.RollMode.NORMAL, modifier, absolutes)
	preview.chance = CombatChecks.hit_chance(sides, bonus, preview.armor_class, preview.mode, modifier, absolutes)
	preview.lowest_roll = maxi(1, CombatChecks.step(sides) + modifier) + bonus
	preview.highest_roll = maxi(1, CombatChecks.highest_value(sides) + modifier) + bonus
	preview.sides = sides
	preview.absolute_faces = absolutes
