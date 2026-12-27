class_name CombatEnemyAi
extends RefCounted
## 기획서 7장의 우선순위. 자원·판정·반응은 CombatActions가 실행한다.


class _TurnState extends RefCounted:
	var fell: bool = false


func play_turn(actor: CombatUnit, actions: CombatActions, pause: Callable = Callable()) -> void:
	if not _active(actor, actions):
		return
	var turn: _TurnState = _TurnState.new()
	if actor.is_boss():
		await _boss_turn(actor, actions, pause, turn)
	elif actor.kind == CombatUnit.Kind.MOTHER_SPIDER and actions.spawn_spiderling(actor):
		await _pause(pause)
		return
	elif actor.kind == CombatUnit.Kind.FOG_SPIDER:
		await _fog_spider_turn(actor, actions, pause, turn)
	elif actor.is_ranged_attack():
		await _archer_turn(actor, actions, pause, turn)
	else:
		await _warrior_turn(actor, actions, pause, null, turn)


func _boss_turn(actor: CombatUnit, actions: CombatActions, pause: Callable, turn: _TurnState) -> void:
	while _active(actor, actions) and actor.action_left > 0:
		if (CombatActionRules.belongs_to(actor, "spin")
			and actions.grid.opponents_in_area(actor, 1).filter(func(unit: CombatUnit) -> bool: return not unit.stealthed).size() >= 2
			and await actions.spin(actor)):
			await _pause(pause)
			continue
		if await _try_pull(actor, actions, pause, turn):
			continue
		if not _active(actor, actions):
			return
		var target: CombatUnit = _attack_target(actor, actions)
		var action_before: int = actor.action_left
		if target == null and await _break_wall(actor, actions, pause, turn):
			# 벽을 쳤으면 과부하의 남은 행동으로 계속한다. 못 쳤으면 더 나아갈 수 없다.
			if actor.action_left < action_before:
				continue
			return
		if target == null and not turn.fell:
			var destination: Vector2i = approach_cell(actor, actions)
			if destination != actor.cell:
				await _move_to(actor, actions, destination, turn)
				await _pause(pause)
		if not _active(actor, actions):
			return
		target = _attack_target(actor, actions)
		if target == null or not await actions.attack(actor, target):
			return
		await _pause(pause)


func _pull_target(actor: CombatUnit, actions: CombatActions, targets: Array[CombatUnit],
	from_cell: Vector2i = Vector2i(-1, -1)) -> CombatUnit:
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	var farthest: CombatUnit
	var farthest_distance: int = 0
	for target: CombatUnit in targets:
		var separation: int = CombatGrid.distance(origin, target.cell)
		if actions.can_target(actor, target, "pull", origin) and separation > farthest_distance:
			farthest = target
			farthest_distance = separation
	return farthest


func _pull_approach_cell(actor: CombatUnit, actions: CombatActions,
	targets: Array[CombatUnit]) -> Vector2i:
	var best: Vector2i = actor.cell
	var best_cost: int = actor.movement_left + 1
	var reachable: Dictionary[Vector2i, int] = _movement_cells(actor, actions)
	for cell: Vector2i in reachable:
		if reachable[cell] < best_cost and _pull_target(actor, actions, targets, cell) != null:
			best = cell
			best_cost = reachable[cell]
	return best


func _try_pull(actor: CombatUnit, actions: CombatActions, pause: Callable, turn: _TurnState) -> bool:
	if not CombatActionRules.is_ready(actor, "pull"):
		return false
	var targets: Array[CombatUnit] = []
	for candidate: CombatUnit in _targets(actor, actions):
		if not actions.grid.in_range(actor.cell, candidate.cell, 1, 0):
			targets.append(candidate)
	var target: CombatUnit = _pull_target(actor, actions, targets)
	if target == null and not turn.fell:
		var destination: Vector2i = _pull_approach_cell(actor, actions, targets)
		if destination != actor.cell:
			await _move_to(actor, actions, destination, turn)
			await _pause(pause)
	if not _active(actor, actions):
		return false
	target = _pull_target(actor, actions, targets)
	if target == null or not actions.pull(actor, target):
		return false
	await _pause(pause)
	return true


func _active(actor: CombatUnit, actions: CombatActions) -> bool:
	return (actor != null and not actor.is_ally and actor.hit_points > 0
		and not actor.is_stunned and not actor.fallen and actions.turns.current_unit == actor
		and not actions.busy and not actions.is_over())


func _pause(pause: Callable) -> void:
	if pause.is_valid():
		await pause.call()


func _warrior_turn(actor: CombatUnit, actions: CombatActions, pause: Callable, focus: CombatUnit,
	turn: _TurnState) -> void:
	if not _active(actor, actions):
		return
	if actor.hit_points * 2 <= actor.get_max_hit_points() and actions.can_use(actor, "second_wind"):
		actions.use_self(actor, "second_wind")
		await _pause(pause)
	if not _active(actor, actions):
		return
	var target: CombatUnit = _attack_target(actor, actions)
	if target == null and await _break_wall(actor, actions, pause, turn):
		return
	if target == null and not turn.fell:
		var destination: Vector2i = approach_cell(actor, actions, focus)
		if destination != actor.cell:
			await _move_to(actor, actions, destination, turn)
			await _pause(pause)
	if not _active(actor, actions):
		return
	target = _attack_target(actor, actions)
	if target == null or not await actions.attack(actor, target):
		return
	await _pause(pause)


## 독안개 거미: 유효한 시전이 2건 미만이면 독안개를 쓰고 그 턴은 끝난다. 아니면 가장 가까운 아군에게 가서 기본 공격한다.
func _fog_spider_turn(actor: CombatUnit, actions: CombatActions, pause: Callable, turn: _TurnState) -> void:
	if actions.fog_cast_count(actor) < 2 and CombatActionRules.is_ready(actor, "fog") and await _try_fog(actor, actions, pause, turn):
		return
	await _warrior_turn(actor, actions, pause, _walk_nearest(actor, actions)[0], turn)


func _try_fog(actor: CombatUnit, actions: CombatActions, pause: Callable, turn: _TurnState) -> bool:
	var plan: Array = _fog_plan(actor, actions)
	if plan.is_empty():
		return false
	if plan[0] != actor.cell and not turn.fell:
		await _move_to(actor, actions, plan[0], turn)
		await _pause(pause)
	if not _active(actor, actions) or not actions.cast_fog(actor, plan[1]):
		return false
	await _pause(pause)
	return true


## [걸어서 가장 가까운 아군, 그중 mark 칸 밖에 있는 아군]. 걷기 거리가 같으면 공통 규칙(HP 낮은 쪽, 배치 순서)이고, 없으면 null이다.
func _walk_nearest(actor: CombatUnit, actions: CombatActions, mark: Array[Vector2i] = []) -> Array:
	var costs: Dictionary[Vector2i, int] = actions.grid.walk_costs(actor.cell)
	var distances: Dictionary[CombatUnit, int] = {}
	var nearest: CombatUnit
	var nearest_free: CombatUnit
	for ally: CombatUnit in _targets(actor, actions):
		for neighbor: Vector2i in CombatGrid.surrounding_cells(ally.cell):
			if (costs.has(neighbor) and actions.grid.are_surrounding(neighbor, ally.cell)
				and costs[neighbor] + 1 < distances.get(ally, costs.size() + 2)):
				distances[ally] = costs[neighbor] + 1
		if not distances.has(ally):
			continue
		if nearest == null or distances[ally] < distances[nearest]:
			nearest = ally
		if ally.cell not in mark and (nearest_free == null or distances[ally] < distances[nearest_free]):
			nearest_free = ally
	return [nearest, nearest_free]


## [서는 칸, 지정 칸] 또는 시전할 수 없으면 빈 배열.
## 가장 가까운 아군은 걷기 경로 거리, 같으면 공통 규칙(HP 낮은 쪽, 배치 순서)이다.
func _fog_plan(actor: CombatUnit, actions: CombatActions) -> Array:
	var fog: Array[Vector2i] = actions.fog_cells()
	var found: Array = _walk_nearest(actor, actions, fog)
	var nearest: CombatUnit = found[0]
	var nearest_free: CombatUnit = found[1]
	var costs: Dictionary[Vector2i, int] = actions.grid.walk_costs(actor.cell)
	if nearest == null:
		return []
	var stands: Dictionary[Vector2i, int] = _movement_cells(actor, actions, false)
	stands[actor.cell] = 0
	if nearest_free != null:
		return _fog_plan_for_ally(actor, actions, nearest_free, actions.fog_cells(actor), stands)
	return _fog_plan_on_path(actor, actions, nearest, fog, stands, costs)


## 아군이 영역에 드는 칸 중 자기 독안개와 겹침이 가장 적은 칸 (같으면 아군 칸, 그다음 거미에 가까운 칸).
func _fog_plan_for_ally(actor: CombatUnit, actions: CombatActions, ally: CombatUnit, mine: Array[Vector2i],
	stands: Dictionary[Vector2i, int]) -> Array:
	var best: Array = []
	var best_key: Array[int] = []
	for aim: Vector2i in [ally.cell] + CombatGrid.surrounding_cells(ally.cell):
		if ally.cell not in actions.aim_area(actor, "fog", aim):
			continue
		var stand: Vector2i = _fog_stand(actor, actions, aim, ally.cell, stands)
		if stand == Vector2i(-1, -1):
			continue
		var overlap: int = actions.aim_area(actor, "fog", aim).filter(func(cell: Vector2i) -> bool: return cell in mine).size()
		var key: Array[int] = [overlap, 0 if aim == ally.cell else 1, CombatGrid.distance(actor.cell, aim)]
		if best.is_empty() or key < best_key:
			best = [stand, aim]
			best_key = key
	return best


## 모든 아군이 독안개 위일 때: 가장 가까운 아군까지 걷는 경로 위 독안개 없는 칸 중 거미에서 가장 먼 칸.
## 영역은 겹칠 수 있으므로 자기 독안개와의 겹침이 적은 칸이 먼저이고, 같으면 더 먼 칸이다.
func _fog_plan_on_path(actor: CombatUnit, actions: CombatActions, ally: CombatUnit, fog: Array[Vector2i],
	stands: Dictionary[Vector2i, int], costs: Dictionary[Vector2i, int]) -> Array:
	var approach: Vector2i = actor.cell
	var approach_cost: int = -1
	for neighbor: Vector2i in CombatGrid.surrounding_cells(ally.cell):
		if (costs.has(neighbor) and actions.grid.are_surrounding(neighbor, ally.cell)
			and (approach_cost < 0 or costs[neighbor] < approach_cost)):
			approach = neighbor
			approach_cost = costs[neighbor]
	var path: Array[Vector2i] = [actor.cell]
	path.append_array(actions.grid.path_to(actor, approach))
	var best: Array = []
	var best_overlap: int = 0
	var mine: Array[Vector2i] = actions.fog_cells(actor)
	for index: int in range(path.size() - 1, -1, -1):
		var aim: Vector2i = path[index]
		if aim in fog:
			continue
		var stand: Vector2i = _fog_stand(actor, actions, aim, ally.cell, stands)
		if stand == Vector2i(-1, -1):
			continue
		var overlap: int = actions.aim_area(actor, "fog", aim).filter(func(cell: Vector2i) -> bool: return cell in mine).size()
		if best.is_empty() or overlap < best_overlap:
			best = [stand, aim]
			best_overlap = overlap
	return best


## aim을 사거리 안에 두는 가장 짧은 이동의 칸 (같으면 아군에게서 먼 칸). 없으면 (-1, -1).
func _fog_stand(actor: CombatUnit, actions: CombatActions, aim: Vector2i, ally_cell: Vector2i,
	stands: Dictionary[Vector2i, int]) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	for stand: Vector2i in stands:
		if not actions.can_aim(actor, "fog", aim, stand):
			continue
		if (best == Vector2i(-1, -1) or stands[stand] < stands[best]
			or stands[stand] == stands[best] and CombatGrid.distance(stand, ally_cell) > CombatGrid.distance(best, ally_cell)):
			best = stand
	return best


func _archer_turn(actor: CombatUnit, actions: CombatActions, pause: Callable, turn: _TurnState) -> void:
	if _targets(actor, actions).any(func(target: CombatUnit) -> bool:
		return actions.grid.are_surrounding(actor.cell, target.cell)):
		# 주변을 떠나는 걸음은 기회 공격을 부르므로 이탈을 쓸 수 있을 때만 물러난다. 못 쓰면 제자리에서 쏜다(diagonal.md 1-6).
		var destination: Vector2i = _retreat(actor, actions)
		if destination != actor.cell and actions.can_use(actor, "disengage"):
			actions.use_self(actor, "disengage")
			await _pause(pause)
			if not _active(actor, actions):
				return
			await _move_to(actor, actions, destination, turn)
			await _pause(pause)
	if not _active(actor, actions):
		return
	var target: CombatUnit = _attack_target(actor, actions)
	if target == null and await _break_wall(actor, actions, pause, turn):
		return
	if target == null and not turn.fell:
		var destination: Vector2i = _direct_fire_move_cell(actor, actions)
		if destination != actor.cell:
			await _move_to(actor, actions, destination, turn)
			await _pause(pause)
	if not _active(actor, actions):
		return
	target = _attack_target(actor, actions)
	if target == null:
		return
	await actions.attack(actor, target)
	await _pause(pause)


## 바위벽 때문에만 모든 대상에게 닿는 길과 사선이 막혔으면 가장 가까운 막는 벽으로 가서 친다(마법사 문서 「적 AI의 바위벽 공격」).
## 그런 벽이 없으면 false이고, 있으면 이번 턴에 치지 못해도 true다(벽 쪽으로만 다가간다).
func _break_wall(actor: CombatUnit, actions: CombatActions, pause: Callable, turn: _TurnState) -> bool:
	var plan: Array = _wall_plan(actor, actions)
	if plan.is_empty():
		return false
	var wall: CombatGrid.Prop = plan[0]
	var stand: Vector2i = plan[1]
	if stand != actor.cell and not turn.fell:
		var reachable: Dictionary[Vector2i, int] = _movement_cells(actor, actions, false)
		var destination: Vector2i = stand if reachable.has(stand) else actor.cell
		if destination == actor.cell:
			var path: Array[Vector2i] = actions.grid.path_to(actor, stand)
			for index: int in range(mini(actor.movement_left, path.size()) - 1, -1, -1):
				if reachable.has(path[index]):
					destination = path[index]
					break
		if destination != actor.cell:
			await _move_to(actor, actions, destination, turn)
			await _pause(pause)
	if _active(actor, actions) and await actions.attack_prop(actor, wall):
		await _pause(pause)
	return true


## [벽, 서는 칸] 또는 빈 배열. 바위벽이 없으면 닿는 대상이 있을 때만 계획한다. 상자·바위·나무는 보지 않는다.
## 후보는 그 벽 하나만 치워도 닿는 벽이고, 그런 벽이 없으면(여러 벽이 함께 막음) 모든 바위벽이다.
## 후보 중 걸어서 칠 자리까지 가장 가까운 벽을 고른다. 같으면 먼저 세운 벽이다.
func _wall_plan(actor: CombatUnit, actions: CombatActions) -> Array:
	var walls: Array[CombatGrid.Prop] = actions.grid.props.filter(func(prop: CombatGrid.Prop) -> bool:
		return prop.kind == "rock_wall" and prop.hit_points > 0)
	if walls.is_empty() or _reaches(actor, actions) or not _reaches(actor, actions, walls):
		return []
	var blocking: Array[CombatGrid.Prop] = walls.filter(func(wall: CombatGrid.Prop) -> bool:
		var only: Array[CombatGrid.Prop] = [wall]
		return _reaches(actor, actions, only))
	if blocking.is_empty():
		blocking = walls
	var costs: Dictionary[Vector2i, int] = actions.grid.walk_costs(actor.cell)
	var best: Array = []
	for wall: CombatGrid.Prop in blocking:
		for cell: Vector2i in costs:
			if ((best.is_empty() or costs[cell] < costs[best[1]])
				and actions.props.can_attack(actor, wall, "attack", cell)):
				best = [wall, cell]
	return best


## removed 오브젝트가 없다고 볼 때 걸어서 갈 수 있는 칸 중 한 곳에서 대상 하나라도 기본 공격할 수 있는가.
## 다른 유닛이 선 칸은 지나가지 못한다고 본다(walk_costs). 그 칸이 비기를 기다리지 않고 벽을 친다.
# shortcut: 점프로만 도는 우회로(구덩이·높이 2)는 우회로로 보지 않는다. 점프 우회가 필요한 맵이 생기면 jump_cells를 더한다.
func _reaches(actor: CombatUnit, actions: CombatActions, removed: Array[CombatGrid.Prop] = []) -> bool:
	var props: Array[CombatGrid.Prop] = actions.grid.props
	var saved: Array[CombatGrid.Prop] = props.duplicate()
	for prop: CombatGrid.Prop in removed:
		props.erase(prop)
	var costs: Dictionary[Vector2i, int] = actions.grid.walk_costs(actor.cell)
	var reached: bool = _targets(actor, actions).any(func(target: CombatUnit) -> bool:
		return costs.keys().any(func(cell: Vector2i) -> bool: return actions.grid.can_target(actor, target, "attack", cell)))
	props.assign(saved)
	return reached


func _movement_cells(actor: CombatUnit, actions: CombatActions, include_jump: bool = true) -> Dictionary[Vector2i, int]:
	var cells: Dictionary[Vector2i, int] = actions.reachable_cells(actor)
	if include_jump:
		var jumps: Dictionary[Vector2i, int] = actions.jump_cells(actor)
		for cell: Vector2i in jumps:
			if not cells.has(cell) and actions.fall_damage(actor, cell) == 0:
				cells[cell] = jumps[cell]
	return cells


func _move_to(actor: CombatUnit, actions: CombatActions, destination: Vector2i, turn: _TurnState) -> void:
	if actions.can_move(actor, destination):
		await actions.move_to(actor, destination)
	else:
		await actions.jump_to(actor, destination)
	if actor.fallen:
		turn.fell = true
		actions.stand_up(actor)


## 지정할 수 있는 상대. 은신 유닛은 후보에서 뺀다 (전투 기획서 7장).
func _targets(actor: CombatUnit, actions: CombatActions) -> Array[CombatUnit]:
	return _sorted_opponents(actor, actions, false)


## 살아 있는 상대. include_stealth면 은신 유닛도 담는다(후보가 은신뿐일 때 다가가는 이동에 쓴다).
## HP가 낮은 대상이 먼저, 같으면 배치 순서다.
func _sorted_opponents(actor: CombatUnit, actions: CombatActions, include_stealth: bool) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	for unit: CombatUnit in actions.units:
		if unit.hit_points > 0 and unit.is_ally != actor.is_ally and (include_stealth or not unit.stealthed):
			targets.append(unit)
	# HP가 같으면 배치 순서를 보존한다. HP가 낮은 대상을 우선한다.
	targets.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
		if a.hit_points != b.hit_points:
			return a.hit_points < b.hit_points
		return actions.units.find(a) < actions.units.find(b)
	)
	return targets


func _attack_target(actor: CombatUnit, actions: CombatActions) -> CombatUnit:
	for target: CombatUnit in _targets(actor, actions):
		if actions.can_target(actor, target, "attack"):
			return target
	return null


## 직사 원거리 적(풋내기 궁수)의 엄폐 고려 이동 칸 선택(#358).
## 1) 이번 턴 이동 범위 안에 선분이 통하는 칸이 있는 대상을 가까운 순으로 골라 가장 짧은 이동 칸을 택한다.
## 2) 없으면 전체 맵에서 선분이 통하는 가장 가까운 걷기 경로 칸을 향해 이번 턴 이동력만큼 전진한다(왕복 방지).
## 3) 사격 가능한 칸으로 가는 경로 자체가 없으면 가장 가까운 대상과의 거리를 줄이는 칸으로 이동한다.
func _direct_fire_move_cell(actor: CombatUnit, actions: CombatActions) -> Vector2i:
	var targets: Array[CombatUnit] = _targets(actor, actions)
	if targets.is_empty():
		return approach_cell(actor, actions)
	var by_distance: Array[CombatUnit] = targets.duplicate()
	by_distance.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
		var da: int = CombatGrid.distance(actor.cell, a.cell)
		var db: int = CombatGrid.distance(actor.cell, b.cell)
		if da != db:
			return da < db
		if a.hit_points != b.hit_points:
			return a.hit_points < b.hit_points
		return actions.units.find(a) < actions.units.find(b))
	var reachable: Dictionary[Vector2i, int] = _movement_cells(actor, actions)
	# 1) 이번 턴 이동 범위 안에서 선분이 통하는 칸이 있는 가장 가까운 대상 우선.
	for candidate: CombatUnit in by_distance:
		var best: Vector2i = Vector2i(-1, -1)
		var best_cost: int = actor.movement_left + 1
		for x: int in range(actions.grid.map_size.x):
			for y: int in range(actions.grid.map_size.y):
				var cell: Vector2i = Vector2i(x, y)
				if not reachable.has(cell) or not actions.grid.can_target(actor, candidate, "attack", cell):
					continue
				var cost: int = reachable[cell]
				var drier: bool = best in actions.grid.water_cells and cell not in actions.grid.water_cells
				if best == Vector2i(-1, -1) or cost < best_cost or (cost == best_cost and drier):
					best = cell
					best_cost = cost
		if best != Vector2i(-1, -1):
			return _first_attack_cell(actor, actions, candidate, best)
	# 2) 여러 턴이 걸려도 사격 가능한 칸으로 가는 최단 걷기 경로를 따라 진행(매 턴 남은 걸음 수가 엄격히 감소).
	var walk: Dictionary[Vector2i, int] = actions.grid.walk_costs(actor.cell)
	var best_goal: Vector2i = Vector2i(-1, -1)
	var best_goal_steps: int = 1 << 20
	var best_goal_target_dist: int = 1 << 20
	for x: int in range(actions.grid.map_size.x):
		for y: int in range(actions.grid.map_size.y):
			var cell: Vector2i = Vector2i(x, y)
			if cell == actor.cell or not walk.has(cell):
				continue
			var steps: int = walk[cell]
			if steps > best_goal_steps:
				continue
			var hit_dist: int = 1 << 20
			for candidate: CombatUnit in by_distance:
				if actions.grid.can_target(actor, candidate, "attack", cell):
					hit_dist = mini(hit_dist, CombatGrid.distance(actor.cell, candidate.cell))
					break
			if hit_dist == (1 << 20):
				continue
			var drier: bool = best_goal in actions.grid.water_cells and cell not in actions.grid.water_cells
			if (best_goal == Vector2i(-1, -1) or steps < best_goal_steps
				or (steps == best_goal_steps and (hit_dist < best_goal_target_dist
					or (hit_dist == best_goal_target_dist and drier)))):
				best_goal = cell
				best_goal_steps = steps
				best_goal_target_dist = hit_dist
	if best_goal != Vector2i(-1, -1):
		var path: Array[Vector2i] = actions.grid.path_to(actor, best_goal)
		var limit: int = mini(actor.movement_left, path.size())
		for index: int in range(limit - 1, -1, -1):
			if reachable.has(path[index]):
				return path[index]
	# 3) 사격 가능한 칸으로 가는 경로 자체가 없으면 가장 가까운 대상과의 거리를 줄이는 칸으로 이동.
	var nearest: CombatUnit = by_distance[0]
	var current_gap: int = CombatGrid.distance(actor.cell, nearest.cell)
	var fallback: Vector2i = actor.cell
	var fallback_gap: int = current_gap
	var fallback_cost: int = 0
	var fallback_straight: int = CombatGrid.straight_distance_squared(actor.cell, nearest.cell)
	for x: int in range(actions.grid.map_size.x):
		for y: int in range(actions.grid.map_size.y):
			var cell: Vector2i = Vector2i(x, y)
			if not reachable.has(cell):
				continue
			var gap: int = CombatGrid.distance(cell, nearest.cell)
			var cost: int = reachable[cell]
			var straight: int = CombatGrid.straight_distance_squared(cell, nearest.cell)
			if gap < fallback_gap or (gap == fallback_gap and fallback != actor.cell
					and [cost, straight] < [fallback_cost, fallback_straight]):
				fallback = cell
				fallback_gap = gap
				fallback_cost = cost
				fallback_straight = straight
	return fallback


## 공격 사거리까지 가장 짧게 가는 칸. 못 닿으면 가장 가까운 대상에 가장 가까운 칸이다.
func approach_cell(actor: CombatUnit, actions: CombatActions, focus: CombatUnit = null) -> Vector2i:
	var targets: Array[CombatUnit] = _targets(actor, actions)
	# 후보가 은신 유닛뿐이면 공격은 하지 않지만 그쪽으로 다가가는 이동은 한다 (궁수 문서 「은신」).
	if targets.is_empty():
		targets = _sorted_opponents(actor, actions, true)
	if targets.is_empty():
		return actor.cell
	var target: CombatUnit = targets[0]
	for candidate: CombatUnit in targets:
		if CombatGrid.distance(actor.cell, candidate.cell) < CombatGrid.distance(actor.cell, target.cell):
			target = candidate
	# 바위벽이 서 있을 때 평면 거리로 다가가면 벽 앞에 멈춰 선다. 걸어서 닿는 대상을 골라 걷기 거리로 돌아간다(마법사 문서 「적 AI의 바위벽 공격」).
	var walled: CombatUnit = _walkable_target(actor, actions, targets, target) if focus == null else null
	if focus != null:
		target = focus
	elif walled != null:
		target = walled
	# focus나 바위벽이 있으면 벽을 돌아가는 걷기 거리로 가까운 칸을 고른다. 없으면 평면 거리다.
	var by_walk: bool = focus != null or walled != null
	var walk: Dictionary[Vector2i, int] = {}
	if by_walk:
		walk = actions.grid.walk_costs(target.cell)
	var gap: Callable = func(cell: Vector2i) -> int:
		if not by_walk:
			return CombatGrid.distance(cell, target.cell)
		var steps: int = walk.get(cell, 1 << 20)
		for neighbor: Vector2i in CombatGrid.surrounding_cells(cell):
			if actions.grid.are_surrounding(cell, neighbor):
				steps = mini(steps, walk.get(neighbor, 1 << 20) + 1)
		return steps
	var best: Vector2i = actor.cell
	var best_distance: int = gap.call(best)
	var best_cost: int = 0
	# 체비쇼프 거리는 같은 값의 칸이 많아 못 닿을 때 옆으로 새어 보인다. 거리와 비용이 같으면 대상과 직선으로 가까운 칸을 고른다.
	var best_straight: int = CombatGrid.straight_distance_squared(best, target.cell)
	var reachable: Dictionary[Vector2i, int] = _movement_cells(actor, actions)
	for x: int in range(actions.grid.map_size.x):
		for y: int in range(actions.grid.map_size.y):
			var cell: Vector2i = Vector2i(x, y)
			if not reachable.has(cell):
				continue
			var separation: int = gap.call(cell)
			var cost: int = reachable[cell]
			# 사거리까지 가장 짧게 이동한다. 못 닿으면 가장 가까운 칸을 쓴다.
			var reaches: bool = actions.grid.can_target(actor, target, "attack", cell)
			var best_reaches: bool = actions.grid.can_target(actor, target, "attack", best)
			# 공격 칸의 이동 비용이 같으면 물 위 불리(환경요소 6장)가 없는 칸을 고른다.
			var dry: int = 1 if cell in actions.grid.water_cells else 0
			var best_dry: int = 1 if best in actions.grid.water_cells else 0
			var straight: int = CombatGrid.straight_distance_squared(cell, target.cell)
			# 공격 자리: 이동 비용 → 물 위가 아닌 칸 → 지금 자리에서 가까운 칸 → 맵 순서(diagonal.md 1-6).
			var better: bool = ([cost, dry, CombatGrid.distance(actor.cell, cell)]
				< [best_cost, best_dry, CombatGrid.distance(actor.cell, best)])
			if ((reaches and not best_reaches) or (reaches and best_reaches and better)
				or (not reaches and not best_reaches
					and [separation, cost, straight] < [best_distance, best_cost, best_straight])):
				best = cell
				best_distance = separation
				best_cost = cost
				best_straight = straight
	return _first_attack_cell(actor, actions, target, best)


## 바위벽이 있을 때 주변 칸까지의 걷기 거리가 가장 짧은 대상. 바위벽이 없거나, 평면 거리로 가장 가까운 nearest를 이번 턴에
## (점프로라도) 칠 수 있거나, 걸어서 닿는 대상이 없으면 null이다.
## 평면 거리로 고르면 돌아가는 도중에 다른 대상이 가까워져 왕복할 수 있다. 같은 거리면 앞선 대상이다.
func _walkable_target(actor: CombatUnit, actions: CombatActions, targets: Array[CombatUnit], nearest: CombatUnit) -> CombatUnit:
	var grid: CombatGrid = actions.grid
	if not grid.props.any(func(prop: CombatGrid.Prop) -> bool: return prop.kind == "rock_wall" and prop.hit_points > 0):
		return null
	if _movement_cells(actor, actions).keys().any(func(cell: Vector2i) -> bool:
		return grid.can_target(actor, nearest, "attack", cell)):
		return null
	var costs: Dictionary[Vector2i, int] = grid.walk_costs(actor.cell)
	var best: CombatUnit
	var best_steps: int = 1 << 20
	for candidate: CombatUnit in targets:
		for cell: Vector2i in CombatGrid.surrounding_cells(candidate.cell):
			if costs.get(cell, best_steps) < best_steps and grid.are_surrounding(cell, candidate.cell):
				best = candidate
				best_steps = costs[cell]
	return best


## destination까지 실제로 걷는 길(move_to처럼 장판을 피함)이 대상을 칠 수 있는 칸을 먼저 지나면 그 칸에서 멈춘다.
## 장판을 돌아가는 길은 고른 칸보다 가까운 공격 자리를 지나칠 수 있다. 장판·물 위의 칸은 destination도 그럴 때만 고른다.
func _first_attack_cell(actor: CombatUnit, actions: CombatActions, target: CombatUnit, destination: Vector2i) -> Vector2i:
	var hazards: Array[Vector2i] = actions.grounds.hazard_cells_for(actor)
	if (hazards.is_empty() or not actions.can_move(actor, destination)
		or not actions.grid.can_target(actor, target, "attack", destination)):
		return destination
	var water: Array[Vector2i] = actions.grid.water_cells
	for cell: Vector2i in actions.grid.path_to(actor, destination, hazards):
		# 개미지옥에서 출발하면 이동력이 절반이라, 우회로 위의 칸이 이동력 밖일 수 있다.
		if (actions.can_move(actor, cell) and actions.grid.can_target(actor, target, "attack", cell)
			and (cell not in hazards or destination in hazards) and (cell not in water or destination in water)):
			return cell
	return destination


## 주변의 위협에서 모두 벗어나는 가장 짧은 걷기. 이탈과 점프는 둘 다 보조 행동이라 함께 쓰지 못하므로 점프는 보지 않는다.
func _retreat(actor: CombatUnit, actions: CombatActions) -> Vector2i:
	var targets: Array[CombatUnit] = _targets(actor, actions)
	var best: Vector2i = actor.cell
	var best_cost: int = actor.movement_left + 1
	var reachable: Dictionary[Vector2i, int] = _movement_cells(actor, actions, false)
	# 같은 비용이면 물이 아닌 칸(그 칸에서 쏜다), 그다음 맵 순서상 앞 칸이다.
	for x: int in range(actions.grid.map_size.x):
		for y: int in range(actions.grid.map_size.y):
			var cell: Vector2i = Vector2i(x, y)
			if not reachable.has(cell) or targets.any(func(target: CombatUnit) -> bool:
				return actions.grid.are_surrounding(cell, target.cell)):
				continue
			var cost: int = reachable[cell]
			if (cost < best_cost or cost == best_cost and best in actions.grid.water_cells
					and cell not in actions.grid.water_cells):
				best = cell
				best_cost = cost
	return best
