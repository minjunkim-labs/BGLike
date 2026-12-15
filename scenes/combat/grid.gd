class_name CombatGrid
extends RefCounted
## 높이를 가진 바닥을 상하좌우4방향으로 연결한 사각 격자.

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)
]

class Prop extends RefCounted:
	var cell: Vector2i
	var kind: String
	var hit_points: int = 6
	## 바위벽을 세운 마법사. 다른 오브젝트는 null이다.
	var caster: CombatUnit

	func _init(position: Vector2i, object_kind: String) -> void:
		cell = position
		kind = object_kind
		hit_points = CombatProps.max_hit_points(object_kind)


var props: Array[Prop] = []
var units: Array[CombatUnit] = []
var map_size: Vector2i = Vector2i(10, 10)
var heights: Dictionary[Vector2i, int] = {}
var pits: Array[Vector2i] = []
var blocked_cells: Array[Vector2i] = []
var water_cells: Array[Vector2i] = []
## 개미지옥 장판 칸. CombatGrounds가 장판이 바뀔 때 맞추고, 그 칸에 선 공격자의 명중굴림이 불리다(마법사 문서).
var antlion_cells: Array[Vector2i] = []
## 서 있는 나무 칸. blocked_cells의 부분집합이고, 화염이 닿으면 둘 다에서 빠진다(환경요소 5장).
var trees: Array[Vector2i] = []
## 장식 칸의 종류(tree, ruin_wall, cottage). 비어 있으면 blocked_cells는 기본 벽(높이 3)으로 본다(#358).
var scenery_kinds: Dictionary[Vector2i, String] = {}


class Routes extends RefCounted:
	var parents: Dictionary[Vector2i, Vector2i] = {}
	var costs: Dictionary[Vector2i, int] = {}


static func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(b.x - a.x) + absi(b.y - a.y)


static func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in DIRECTIONS:
		result.append(cell + direction)
	return result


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


func are_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return distance(a, b) == 1 and absi(height_at(a) - height_at(b)) <= 1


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
			for next: Vector2i in neighbors(here):
				if (not is_floor(next) or is_blocked(next) or unit_at(next) != null
					or not are_adjacent(here, next)):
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


func jump_path(actor: CombatUnit, destination: Vector2i) -> Array[Vector2i]:
	if (actor == null or not is_floor(actor.cell) or is_blocked(actor.cell)
		or not is_floor(destination) or is_blocked(destination) or unit_at(destination) != null):
		return []
	if height_at(destination) > height_at(actor.cell) + 2:
		return []
	var separation: int = distance(actor.cell, destination)
	if separation == 1:
		return [destination]
	if separation != 2:
		return []
	for step: Vector2i in neighbors(actor.cell):
		if (not is_blocked(step) and distance(step, destination) == 1 and unit_at(step) == null
			and (pits.has(step) or height_at(step) <= height_at(actor.cell) + 1)):
			return [step, destination]
	return []


## budget이 음수면 남은 이동력을 쓴다. 넘어진 유닛이 일어서기 비용을 뺀 이동력으로 보는 칸에 쓴다.
func reachable_cells(actor: CombatUnit, budget: int = -1) -> Dictionary[Vector2i, int]:
	if actor == null:
		return {}
	var routes: Routes = _search(actor.cell, actor.movement_left if budget < 0 else budget)
	routes.costs.erase(actor.cell)
	return routes.costs


## origin에서 이동력과 상관없이 걸어서 닿는 칸까지의 걸음 수. 점유된 칸은 지나가지 못한다.
func walk_costs(origin: Vector2i) -> Dictionary[Vector2i, int]:
	return _search(origin, map_size.x * map_size.y).costs


func _search(origin: Vector2i, budget: int, destination: Vector2i = Vector2i(-1, -1)) -> Routes:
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
		for next: Vector2i in neighbors(here):
			if (is_floor(next) and not is_blocked(next) and not routes.parents.has(next) and unit_at(next) == null
				and absi(height_at(here) - height_at(next)) <= 1):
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
				and (bounds.y > 1 or are_adjacent(origin, target.cell))
				and (not check_cover or not CombatCover.is_direct_fire(actor, action)
					or not CombatCover.check_unit(self, actor, target, origin).blocked))
		CombatActionRules.RangeKind.ADJACENT:
			return are_adjacent(origin, target.cell) and (action != "shove" or can_shove(actor, target))
		CombatActionRules.RangeKind.FIXED:
			return in_range(origin, target.cell, bounds.y, bounds.x) and (action != "pull" or not pull_cells(actor, target, origin).is_empty())
		CombatActionRules.RangeKind.AIM:
			return in_range(origin, target.cell, bounds.y, bounds.x)
	return false


## 칸 조준으로 고를 수 있는 칸 (skill-types.md 5-2): 맵 안의 바닥이고 벽이 아니다. 높이·점유·상자·바위는 보지 않는다.
func is_aimable(cell: Vector2i, trees_open: bool = false) -> bool:
	return is_floor(cell) and not _is_wall_for(cell, trees_open)


## origin에서 맨해튼 거리 minimum~maximum인 고를 수 있는 칸. 장애물과 시야는 보지 않는다(곡사).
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


## 휩쓸기 (전사 문서): 인접한 facing 칸을 정면으로 둔 반달 5칸을 시계방향(왼쪽 옆 → 앞왼쪽 → 앞 → 앞오른쪽 → 오른쪽 옆)으로 준다.
## origin 바닥과 높이 차 1 이하인 칸만 넣고 맵 밖·낭떠러지·막힌 칸은 뺀다. 시야와 중간 칸은 보지 않는다.
## 정면은 맵 안의 인접 4칸 중 하나다.
func sweep_cells(origin: Vector2i, facing: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if distance(origin, facing) != 1 or not is_inside(facing):
		return cells
	var front: Vector2i = facing - origin
	# 격자는 y가 아래로 커지므로 (x, y) → (-y, x)가 화면에서 시계방향 90도다.
	var right: Vector2i = Vector2i(-front.y, front.x)
	for offset: Vector2i in [-right, front - right, front, front + right, right]:
		var cell: Vector2i = origin + offset
		if is_floor(cell) and not is_blocked(cell) and absi(height_at(origin) - height_at(cell)) <= 1:
			cells.append(cell)
	return cells


## 효시의 세 줄 띠 (궁수 문서): facing 방향의 바로 앞 칸부터 맵 끝까지의 줄과 그 줄 칸들의 양옆 칸. 궁수가 선 줄의 양옆은 뺀다.
## 높이·벽·낭떠러지는 보지 않는다(맵 안 칸이면 모두). facing은 맵 안의 인접 4칸 중 하나다. 순서는 앞에서 뒤로, 칸마다 왼쪽 옆 → 줄 → 오른쪽 옆이다.
func band_cells(origin: Vector2i, facing: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if distance(origin, facing) != 1 or not is_inside(facing):
		return cells
	var front: Vector2i = facing - origin
	var right: Vector2i = Vector2i(-front.y, front.x)
	var line: Vector2i = facing
	while is_inside(line):
		for offset: Vector2i in [-right, Vector2i.ZERO, right]:
			if is_inside(line + offset):
				cells.append(line + offset)
		line += front
	return cells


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


func leaves_reach(reactor: CombatUnit, origin: Vector2i, destination: Vector2i) -> bool:
	return are_adjacent(reactor.cell, origin) and not are_adjacent(reactor.cell, destination)


func empty_neighbors(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in neighbors(origin):
		if is_floor(cell) and not is_blocked(cell) and are_adjacent(origin, cell) and unit_at(cell) == null:
			cells.append(cell)
	return cells


func pull_cells(actor: CombatUnit, target: CombatUnit,
	from_cell: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	var cells: Array[Vector2i] = []
	var nearest: int = map_size.x + map_size.y
	for cell: Vector2i in neighbors(origin):
		var occupant: CombatUnit = unit_at(cell)
		if is_blocked(cell) or (occupant != null and occupant != actor):
			continue
		if not pits.has(cell) and (not are_adjacent(origin, cell) or height_at(cell) > height_at(target.cell)):
			continue
		var separation: int = distance(cell, target.cell)
		if separation < nearest:
			nearest = separation
			cells.clear()
		if separation == nearest:
			cells.append(cell)
	return cells


func can_shove(actor: CombatUnit, target: CombatUnit) -> bool:
	if actor == null or target == null or not are_adjacent(actor.cell, target.cell):
		return false
	var destination: Vector2i = push_destination(actor.cell, target.cell)
	return (not is_blocked(destination) and unit_at(destination) == null
		and (pits.has(destination) or height_at(destination) <= height_at(target.cell)))


func nearest_distance(cell: Vector2i, targets: Array[CombatUnit]) -> int:
	var nearest: int = map_size.x + map_size.y
	for target: CombatUnit in targets:
		nearest = mini(nearest, distance(cell, target.cell))
	return nearest


## 팔랑크스 (전사 문서): 기절하지 않은 전사와 인접한 같은 편 아군의 AC +1. 인접 아군이 있으면 전사도 +1.
## 위치로 바로 계산하는 상시 효과이고 중첩하지 않는다.
func phalanx_bonus(unit: CombatUnit) -> int:
	if unit == null or unit.hit_points <= 0:
		return 0
	for owner: CombatUnit in units:
		if (owner.hit_points <= 0 or owner.is_stunned or owner.is_ally != unit.is_ally
				or not CombatActionRules.belongs_to(owner, "phalanx")):
			continue
		for ally: CombatUnit in units:
			if (ally != owner and ally.hit_points > 0 and ally.is_ally == owner.is_ally
					and (unit == owner or unit == ally) and are_adjacent(owner.cell, ally.cell)):
				return 1
	return 0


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
			if not unit.is_stunned and are_adjacent(attacker.cell, unit.cell):
				disadvantages += 1
				preview.reasons.append(tr("옆에 적"))
				preview.factors.add_disadvantage(tr("옆에 적"))
				break
	# 물 험지(환경요소 6장): 굴림 순간 공격자가 선 칸만 본다. 근접·원거리·스킬·기회 공격 모두다.
	if attacker.cell in water_cells:
		disadvantages += 1
		preview.reasons.append(tr("물 위: 불리"))
		preview.factors.add_disadvantage(tr("물 위"))
	if attacker.cell in antlion_cells:
		disadvantages += 1
		preview.reasons.append(tr("개미지옥: 불리"))
		preview.factors.add_disadvantage(tr("개미지옥"))
	# 산만함(효시): 걸린 유닛의 모든 명중굴림에 불리 요인 하나 (능력치 기획서 4-7).
	if attacker.distracted_turns > 0:
		disadvantages += 1
		preview.reasons.append(tr("산만함"))
		preview.factors.add_disadvantage(tr("산만함"))
	preview.mode = CombatChecks.roll_mode(advantages, disadvantages)
	if preview.in_range and preview.blocked_reason.is_empty():
		var ability: CombatUnit.Ability = CombatActionRules.hit_ability(attacker, action)
		preview.chance = CombatChecks.hit_chance(attacker.get_ability_sides(ability),
			attacker.get_hit_bonus(), armor_class(target), preview.mode, attacker.get_ability_modifier(ability))
	return preview
