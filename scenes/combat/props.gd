class_name CombatProps
extends RefCounted
## 환경 오브젝트(나무 상자·바위·바위벽) 생성, 공격 판정, 바위 굴리기 시뮬레이션과 미리보기를 맡는다.

## 바위 충돌 뒤 살아남은 대상의 민첩 내성 DC (환경요소 4장).
const ROCK_STUN_DC: int = 10
## 오브젝트 종류별 최대 내구도. 바위는 피해를 받지 않는다. 바위벽은 세운 마법사가 정하고(wall_durability), 여기 값은 그 상한이다.
const MAX_HIT_POINTS: Dictionary[String, int] = {"crate": 6, "rock": 6, "rock_wall": 20}
## 시전자 한 명이 동시에 세워 둘 수 있는 바위벽 수와 강화한 수. 넘치면 가장 오래된 벽이 사라진다.
const MAX_WALLS: int = 2
const UPGRADED_MAX_WALLS: int = 3


class RockStep extends RefCounted:
	var cell: Vector2i
	var target: CombatUnit
	var damage: int = 0
	var push: bool = false
	var push_cell: Vector2i
	var advance: bool = true
	var destroyed: bool = false
	var reason: String = ""


class RockRoll extends RefCounted:
	var direction: Vector2i = Vector2i.ZERO
	var cells: Array[Vector2i] = []
	var steps: Array[RockStep] = []
	var collisions: Array[CombatUnit] = []
	var stop_cell: Vector2i
	var destroyed: bool = false
	var reason: String = TranslationServer.tr("끝까지 굴러가 멈춤")


var _resolution: CombatResolution
var _status_clock: CombatStatusClock
var _spend_aegisal_hook: Callable
var _arm_moving_shot_hook: Callable


func bind(resolution: CombatResolution, status_clock: CombatStatusClock,
		spend_aegisal_hook: Callable = Callable(),
		arm_moving_shot_hook: Callable = Callable()) -> void:
	_resolution = resolution
	_status_clock = status_clock
	_spend_aegisal_hook = spend_aegisal_hook
	_arm_moving_shot_hook = arm_moving_shot_hook


static func max_hit_points(kind: String) -> int:
	return MAX_HIT_POINTS.get(kind, 6)


## caster가 세우는 바위벽의 내구도: 솜씨 주사위의 면 수(마법사 문서).
static func wall_durability(caster: CombatUnit) -> int:
	return caster.get_ability_sides(CombatUnit.Ability.FINESSE)


static func wall_limit(caster: CombatUnit) -> int:
	return UPGRADED_MAX_WALLS if caster.has_upgrade("rock_wall") else MAX_WALLS


func create(cell: Vector2i, kind: String) -> CombatGrid.Prop:
	var grid: CombatGrid = _resolution.grid
	if (kind not in MAX_HIT_POINTS or not grid.is_floor(cell) or grid.is_blocked(cell)
		or grid.unit_at(cell) != null or grid.prop_at(cell) != null):
		return null
	var prop: CombatGrid.Prop = CombatGrid.Prop.new(cell, kind)
	grid.props.append(prop)
	_resolution.changed.emit()
	return prop


func all() -> Array[CombatGrid.Prop]:
	var grid: CombatGrid = _resolution.grid
	return grid.props.duplicate()


## caster가 세운 바위벽. grid.props 순서가 세운 순서라 첫 원소가 가장 오래된 벽이다.
func walls_of(caster: CombatUnit) -> Array[CombatGrid.Prop]:
	return _resolution.grid.props.filter(func(prop: CombatGrid.Prop) -> bool:
		return prop.kind == "rock_wall" and prop.caster == caster and prop.hit_points > 0)


## 바위벽을 세운다. 시전자의 벽이 wall_limit을 넘으면 가장 오래된 벽을 없앤다. 칸 조건은 부른 쪽이 본다.
func place_wall(caster: CombatUnit, cell: Vector2i) -> CombatGrid.Prop:
	var wall: CombatGrid.Prop = create(cell, "rock_wall")
	if wall == null:
		return null
	wall.caster = caster
	_resolution.prop_raised.emit(wall)
	var walls: Array[CombatGrid.Prop] = walls_of(caster)
	while walls.size() > wall_limit(caster):
		remove(walls.pop_front())
	return wall


## 오브젝트를 판에서 없앤다(바위벽 해제·밀려난 바위벽). 파괴 연출 신호를 낸다.
func remove(prop: CombatGrid.Prop) -> void:
	prop.hit_points = 0
	_resolution.grid.props.erase(prop)
	_resolution.prop_impacted.emit(prop.cell, true)
	_resolution.changed.emit()


## from_cell이 있으면 그 칸에 섰다고 보고 사거리와 사선을 본다(적 AI의 바위벽 공격 계획).
func can_attack(actor: CombatUnit, prop: CombatGrid.Prop, action: String = "attack",
		from_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	var grid: CombatGrid = _resolution.grid
	if (not is_instance_valid(actor) or _resolution.turns == null or actor not in _resolution.units
		or _status_clock == null or not _status_clock.can_act(actor)
		or _resolution.turns.is_turn_finished(actor)
		or not CombatActionRules.is_ready(actor, action)
		or prop == null or prop not in grid.props or prop.hit_points <= 0):
		return false
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	return (grid.in_range(origin, prop.cell, actor.get_attack_range())
		and (actor.get_attack_range() > 1 or grid.are_surrounding(origin, prop.cell))
		and not (CombatCover.is_direct_fire(actor, action) and CombatCover.check_prop(grid, actor, prop, origin).blocked))


func attack(actor: CombatUnit, prop: CombatGrid.Prop, animation: Callable = Callable(), action: String = "attack") -> bool:
	if not can_attack(actor, prop, action):
		return false
	var grid: CombatGrid = _resolution.grid
	var start_revision: int = _resolution.revision
	_resolution.busy = true
	if animation.is_valid():
		var roll: RockRoll = preview_rock(actor, prop) if prop.kind == "rock" else null
		var outcome: Variant = await animation.call(actor, prop, roll)
		if outcome is bool and not outcome:
			return false
	if start_revision != _resolution.revision:
		_resolution.busy = false
		return false
	if (prop not in grid.props or prop.hit_points <= 0 or not is_instance_valid(actor)
		or actor not in _resolution.units or actor.hit_points <= 0 or _resolution.is_over()):
		_resolution.busy = false
		_resolution.changed.emit()
		return false
	var origin: Vector2i = prop.cell
	actor.moving_shot_ready = false
	_status_clock.break_stealth(actor)
	_status_clock.break_concentration(actor, action)
	CombatActionRules.pay(actor, action)
	_resolution.last_damage_rolls.clear()
	# 나무 상자·바위 공격도 기본 공격이라 애기살 1발을 쓴다. 바위는 피해 굴림이 없다.
	var aegisal: bool = _spend_aegisal_hook.is_valid() and bool(_spend_aegisal_hook.call(actor, action))
	if prop.kind == "rock":
		_resolution.last_damage = 0
		_resolution.damaged.emit(prop)
		_roll_rock(actor, prop)
		if _arm_moving_shot_hook.is_valid():
			_arm_moving_shot_hook.call(actor)
		if start_revision == _resolution.revision:
			_resolution.prop_impacted.emit(prop.cell, prop.hit_points == 0)
			if prop.cell != origin and start_revision == _resolution.revision:
				_resolution.prop_impacted.emit(origin, false)
		_resolution.busy = false
		_resolution.changed.emit()
		return true
	var prop_ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, action)
	var roller: CombatUnit = CombatActionRules.damage_roller(actor)
	for roll: int in range(2 if aegisal else 1):
		_resolution.last_damage_rolls.append(CombatChecks.damage_roll(
			roller.get_ability_sides(prop_ability), _resolution.dice, roller.get_ability_modifier(prop_ability),
			roller.get_absolute_faces(prop_ability)))
	if (prop not in grid.props or not is_instance_valid(actor) or actor not in _resolution.units
		or actor.hit_points <= 0 or _resolution.is_over()):
		_resolution.busy = false
		_resolution.changed.emit()
		return false
	if CombatActionRules.is_halved(actor, action):
		_resolution.last_damage = CombatActionRules.halved_damage(actor, action, _resolution.last_damage_rolls[0])
	else:
		_resolution.last_damage = CombatActionRules.damage_bonus(actor, action)
		if aegisal:
			_resolution.last_damage += int(_resolution.last_damage_rolls.max())
		else:
			for rolled: int in _resolution.last_damage_rolls:
				_resolution.last_damage += rolled
		_resolution.last_damage = maxi(1, _resolution.last_damage)
	if _arm_moving_shot_hook.is_valid():
		_arm_moving_shot_hook.call(actor)
	prop.hit_points = maxi(0, prop.hit_points - _resolution.last_damage)
	if prop.hit_points == 0:
		grid.props.erase(prop)
	var message: String = (tr("%s 바위벽 공격: 피해 %d · 내구도 %d/%d%s") if prop.kind == "rock_wall"
		else tr("%s 나무 상자 공격: 피해 %d · 내구도 %d/%d%s")) % [
		actor.get_display_name(), _resolution.last_damage, prop.hit_points, prop.max_hit_points,
		tr(" · 파괴") if prop.hit_points == 0 else ""]
	_resolution.hit_landed.emit()
	_resolution.damaged.emit(prop)
	_resolution.struck.emit(actor, null, prop.cell, true)
	_resolution.logged.emit(message)
	# 명중 callback이 전투를 다시 시작했으면 지난 전투의 상자는 아이템을 떨어뜨리지 않는다. 바위벽은 드랍이 없다.
	if prop.hit_points == 0 and prop.kind == "crate" and start_revision == _resolution.revision:
		_resolution.drop_crate_item(prop.cell)
	if start_revision == _resolution.revision:
		_resolution.prop_impacted.emit(prop.cell, prop.hit_points == 0)
	_resolution.busy = false
	_resolution.changed.emit()
	return true


func preview_rock(actor: CombatUnit, prop: CombatGrid.Prop) -> RockRoll:
	var roll: RockRoll = RockRoll.new()
	if (not is_instance_valid(actor) or prop == null or prop not in _resolution.grid.props
		or prop.kind != "rock" or prop.hit_points <= 0):
		roll.reason = tr("대상 없음")
		return roll
	var offset: Vector2i = prop.cell - actor.cell
	roll.direction = (Vector2i(signi(offset.x), 0) if absi(offset.x) >= absi(offset.y)
		else Vector2i(0, signi(offset.y)))
	if roll.direction == Vector2i.ZERO:
		roll.reason = tr("방향 없음")
		return roll
	return _trace_rock(prop, roll.direction, 3, [])


func _trace_rock(prop: CombatGrid.Prop, direction: Vector2i, limit: int,
		damaged: Array[CombatUnit]) -> RockRoll:
	var grid: CombatGrid = _resolution.grid
	var roll: RockRoll = RockRoll.new()
	roll.direction = direction
	var struck: Array[CombatUnit] = damaged.duplicate()
	var positions: Dictionary[CombatUnit, Vector2i] = {}
	var health: Dictionary[CombatUnit, int] = {}
	var revival_hp: Dictionary[CombatUnit, int] = {}
	for unit: CombatUnit in _resolution.units:
		if unit.hit_points > 0:
			positions[unit] = unit.cell
			# 방어막이 먼저 받으므로 HP + 방어막이 남아 있으면 버틴다. 낙사는 아래에서 0으로 둔다.
			health[unit] = unit.hit_points + unit.shield_points
			revival_hp[unit] = _resolution.loot.ninth_life_revival_hp(unit)
	var cell: Vector2i = prop.cell
	for index: int in range(limit):
		var step: RockStep = RockStep.new()
		var next: Vector2i = cell + direction
		step.cell = next
		roll.stop_cell = next
		if not grid.is_inside(next):
			step.advance = false
			step.reason = tr("맵 끝에서 멈춤")
		elif grid.is_blocked(next):
			step.advance = false
			step.reason = tr("오브젝트에 막혀 멈춤") if grid.prop_at(next) != null else tr("벽에 막혀 멈춤")
		elif grid.height_at(next) > grid.height_at(cell):
			step.advance = false
			step.reason = tr("오르막에서 멈춤")
		elif grid.pits.has(next) or grid.height_at(cell) - grid.height_at(next) >= 2:
			step.destroyed = true
			step.reason = tr("낭떠러지로 떨어져 사라짐") if grid.pits.has(next) else tr("높은 곳에서 떨어져 부서짐")
		else:
			for target: CombatUnit in positions:
				if positions[target] == next and health[target] > 0:
					step.target = target
					break
			if step.target != null:
				var target: CombatUnit = step.target
				if target not in struck:
					struck.append(target)
					step.damage = 4
					health[target] = _rock_health_after_damage(target, health[target], step.damage, revival_hp)
				if target not in roll.collisions:
					roll.collisions.append(target)
				if health[target] > 0:
					var destination: Vector2i = next + direction
					var blocked: bool = (not grid.is_inside(destination) or grid.is_blocked(destination)
						or grid.height_at(destination) > grid.height_at(next))
					for other: CombatUnit in positions:
						if other != target and health[other] > 0 and positions[other] == destination:
							blocked = true
					if target.is_push_immune():
						step.advance = false
						step.reason = tr("보스는 밀리지 않아 멈춤")
					elif blocked:
						step.advance = false
						step.reason = tr("앞 유닛이 밀릴 칸이 없어 멈춤")
					else:
						step.push = true
						step.push_cell = destination
						positions[target] = destination
						var fall: int = _resolution.fall_damage_from(target, next, destination)
						health[target] = (0 if grid.pits.has(destination)
							else _rock_health_after_damage(target, health[target], fall, revival_hp))
				if health[target] == 0:
					var side_alive: bool = false
					for other: CombatUnit in health:
						if other.is_ally == target.is_ally and health[other] > 0:
							side_alive = true
					if not side_alive:
						step.advance = false
						step.reason = tr("전투가 끝나 멈춤")
		roll.steps.append(step)
		if step.advance:
			roll.cells.append(next)
			cell = next
		if step.destroyed or not step.advance:
			roll.destroyed = step.destroyed
			roll.reason = step.reason
			break
	return roll


## 미리보기에서는 같은 방어구가 충돌과 뒤이은 유한한 낙하 피해에 두 번 발동하지 않는다.
func _rock_health_after_damage(target: CombatUnit, health: int, damage: int,
		revival_hp: Dictionary[CombatUnit, int]) -> int:
	var remaining: int = maxi(0, health - damage)
	if remaining == 0:
		remaining = revival_hp[target]
		revival_hp[target] = 0
	return remaining


func _roll_rock(actor: CombatUnit, prop: CombatGrid.Prop) -> void:
	var direction: Vector2i = preview_rock(actor, prop).direction
	var struck: Array[CombatUnit] = []
	var impact_summary: String = ""
	## 충돌 피해를 받은 대상. 밀기 전에 기절 내성을 굴린다.
	var stun_target: CombatUnit = null
	for index: int in range(3):
		var origin: Vector2i = prop.cell
		if not _can_continue_rock(actor, prop, origin) or _resolution.is_over():
			return
		var step: RockStep = _trace_rock(prop, direction, 1, struck).steps[0]
		if step.target != null and step.damage > 0:
			var target: CombatUnit = step.target
			struck.append(target)
			_resolution.damage(target, step.damage, false, tr("바위 충돌"))
			stun_target = target
			if not _can_continue_rock(actor, prop, origin) or not is_instance_valid(target) or target not in _resolution.units:
				return
			impact_summary += (tr(" · 충돌: %s 피해 4") if impact_summary.is_empty() else tr(", %s 피해 4")) % target.get_display_name()
			_resolution.logged.emit(tr("%s 바위 충돌: 피해 4 · HP %d") % [target.get_display_name(), target.hit_points])
			if not _can_continue_rock(actor, prop, origin) or not is_instance_valid(target) or target not in _resolution.units:
				return
			if _resolution.is_over():
				_resolution.logged.emit(tr("바위: %s") % tr("전투가 끝나 멈춤") + impact_summary)
				return
			step = _trace_rock(prop, direction, 1, struck).steps[0]
			if step.damage > 0:
				return
		if stun_target != null:
			var stunned: CombatUnit = stun_target
			stun_target = null
			if stunned.hit_points > 0:
				_roll_rock_stun(actor, stunned)
				if not _can_continue_rock(actor, prop, origin) or not is_instance_valid(stunned) or stunned not in _resolution.units or _resolution.is_over():
					return
		if step.push:
			var target: CombatUnit = step.target
			_resolution.land(target, step.push_cell)
			if not _can_continue_rock(actor, prop, origin) or not is_instance_valid(target) or target not in _resolution.units:
				return
			if _resolution.is_over():
				_resolution.logged.emit(tr("바위: %s") % tr("전투가 끝나 멈춤") + impact_summary)
				return
			step = _trace_rock(prop, direction, 1, struck).steps[0]
			if step.damage > 0:
				return
		if step.advance:
			prop.cell = step.cell
		if step.destroyed:
			prop.hit_points = 0
			_resolution.grid.props.erase(prop)
		# 멈추거나 부서진 때만 적는다. 구르는 칸마다 적으면 같은 줄이 되풀이된다.
		if not step.reason.is_empty():
			_resolution.logged.emit(tr("바위: %s") % step.reason + impact_summary)
		if step.destroyed or not step.advance:
			return
		if not _can_continue_rock(actor, prop, step.cell) or _resolution.is_over():
			return
	_resolution.logged.emit(tr("바위: %s") % tr("끝까지 굴러가 멈춤") + impact_summary)


func _can_continue_rock(actor: CombatUnit, prop: CombatGrid.Prop, cell: Vector2i) -> bool:
	return (prop in _resolution.grid.props and prop.hit_points > 0 and prop.cell == cell and is_instance_valid(actor)
		and actor in _resolution.units and actor.hit_points > 0 and _resolution.turns.current_unit == actor)


## 바위에 부딪혀 살아남은 대상의 민첩 내성굴림(DC ROCK_STUN_DC). 실패하면 굴린 유닛을 시전자로 기절시킨다. 보스는 면역이라 굴리지 않는다 (환경요소 4장).
func _roll_rock_stun(actor: CombatUnit, target: CombatUnit) -> void:
	if target.is_boss():
		return
	var ability: CombatUnit.Ability = CombatUnit.Ability.AGILITY
	var saved: CombatChecks.RollResult = _resolution.perform_background_save(target, ability, ROCK_STUN_DC)
	var factors: CombatChecks.RollFactors = CombatActionRules.save_factors(target, ability)
	var stunned: bool = not saved.success and _status_clock.apply_status(actor, target, "stun")
	_resolution.log_save(target, tr("바위 충돌 민첩 내성굴림"), ability, saved, ROCK_STUN_DC, factors)
	_resolution.logged.emit((tr("%s: 기절") if stunned else tr("%s: 저항")) % target.get_display_name())


## 미리보기용: 충돌 피해 뒤에도 살아 있는 비보스 대상인지. 방어막이 먼저 흡수한다 (CombatResolution.damage와 같은 순서).
func rock_stun_risk(target: CombatUnit) -> bool:
	return (not target.is_boss() and (target.hit_points + target.shield_points > 4
		or _resolution.loot.ninth_life_revival_hp(target) > 0))


## 바위 미리보기의 충돌 대상 뒤 문구: 밀려서 받는 낙하·낙사와 기절 위험.
func rock_collision_note(roll: RockRoll, target: CombatUnit) -> String:
	var note: String = rock_landing(roll, target)
	if rock_stun_risk(target):
		note += (" · " if not note.is_empty() else "") + tr("기절 위험")
	return note


# _trace_rock이 예측한 밀기마다 같은 낙하 계산을 더한다.
func rock_landing(roll: RockRoll, target: CombatUnit) -> String:
	var grid: CombatGrid = _resolution.grid
	var fall: int = 0
	var landing: Array[Vector2i] = []
	for step: RockStep in roll.steps:
		if step.push and step.target == target:
			if grid.pits.has(step.push_cell):
				return tr("낙사")
			fall += _resolution.fall_damage_from(target, step.cell, step.push_cell)
			landing.append(step.push_cell)
	var notes: Array[String] = []
	if fall > 0:
		notes.append(tr("낙하 피해 %d") % fall)
	var pickup: String = _resolution.pickup_note(target, landing)
	if not pickup.is_empty():
		notes.append(pickup)
	return " · ".join(notes)
