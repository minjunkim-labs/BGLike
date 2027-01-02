class_name CombatActions
extends RefCounted
## 아군과 적 AI가 함께 쓰는 동작 실행과 반응 대기.

## 2클릭 또는 재선택, 혹은 즉시 실행으로 확정된 실행 명령.
class Command extends RefCounted:
	enum Kind { NONE, STAND_UP, SELF, MOVE, JUMP, MOVING_SHOT, AIM, FACING, TARGET, PROP, END_CONCENTRATION, EXTEND_CONCENTRATION }

	var kind: Kind = Kind.NONE
	var action: String = ""
	var cell: Vector2i = Vector2i(-1, -1)
	## 바위 썰매의 목적지 칸. cell은 옮길 아군의 칸이다. 다른 명령은 쓰지 않는다.
	var destination: Vector2i = Vector2i(-1, -1)
	var target: CombatUnit
	var prop: CombatGrid.Prop
	## 이 동작을 하려고 끝내기로 고른 집중. 확인 창에서 고르기 전에는 비어 있다.
	var ended_concentrations: Array = []

	func is_empty() -> bool:
		return kind == Kind.NONE


## 바위 충돌 뒤 살아남은 대상의 민첩 내성 DC (환경요소 4장).
const ROCK_STUN_DC: int = CombatProps.ROCK_STUN_DC
const SCRAP_ROBOTS: Array[CombatUnit.Kind] = CombatStatusClock.SCRAP_ROBOTS
## 명예 회복: 자기 턴에 타격 명중 횟수를 세는 공격 동작.
const HONOR_RECOVERY_ACTIONS: Array[String] = CombatStatusClock.HONOR_RECOVERY_ACTIONS

signal changed
signal logged(message: String)
signal feedback(unit: CombatUnit, text: String)
signal icon_feedback(unit: CombatUnit, icon: String, text: String)
signal healed(unit: CombatUnit, amount: int)
signal hit_landed
## 공격이 닿은 쪽(유닛, 나무 상자, 바위)의 소리용 신호(#628). 유닛·상자는 피해를 받을 때 hit_landed와 함께 낸다.
## 바위는 피해가 없지만 사물 공격에는 명중굴림이 없어 늘 닿으므로, 굴러가기 전에 때린 소리용으로 한 번 낸다.
signal damaged(target: Object)
## 명중굴림이 절대성공이었다(#628, 치명타 소리용).
signal critical_hit(target: CombatUnit)
## 전투 불능이 되었다(#628).
signal downed(unit: CombatUnit)
## 자기 대상 동작을 썼다(#628, 방어막·함성 소리용).
signal self_used(actor: CombatUnit, action: String)
## 소환수가 맵에 나타났을 때.
signal summoned(unit: CombatUnit)
## 공격이 대상에 닿았거나(hit) 빗나갔다. 표시용이다. 나무 상자는 target이 null이고 cell이 상자 칸이다.
signal struck(attacker: CombatUnit, target: CombatUnit, cell: Vector2i, hit: bool)
## 휩쓸기를 시작한 순간(#634). 표시용이며 첫 대상 공격보다 먼저 한 번 나온다.
signal swept(actor: CombatUnit, facing: Vector2i, around: bool, wide: bool)
## 상태가 걸렸다(#635, 표시용). kind는 stun·burn·poison·fallen. 거부된 부여에서는 나오지 않는다.
signal status_applied(target: CombatUnit, kind: String)
## 턴 시작 화상·독 틱이 피해를 냈다(#635, 표시용). amount는 로그와 같은 굴린 값이다.
signal status_ticked(unit: CombatUnit, kind: String, amount: int)
## 기름이 점화되어 이어진 칸이 탔다(#635, 표시용). cells는 탄 기름 칸이다.
signal oil_ignited(cells: Array[Vector2i])
## 폭죽 화살이 칸들에 닿아 터졌다.
signal exploded(cells: Array[Vector2i])
## 환경 오브젝트(나무 상자·바위)에 타격·이동·파괴 충격이 발생했다. 표시용이다.
signal prop_impacted(cell: Vector2i, broken: bool)
## 유닛이 스스로 걷지 않고 옮겨졌다. 표시용이다(CombatResolution.displaced).
signal displaced(unit: CombatUnit)
## 명중굴림의 휘두르기 연출이 없는 동작을 시작했다. 표시용이며 cell은 겨눈 칸이다.
signal gestured(actor: CombatUnit, cell: Vector2i, action: String)
## 바위벽이 땅에서 솟았다. 표시용이다.
signal prop_raised(prop: CombatGrid.Prop)
## 밀치기 성공(shove), 효시(whistle), 기름병(oil_throw·oil_bottle), 줍기(pick_up)가 일어난 순간. 소리용이다.
signal acted(unit: CombatUnit, action: String)
signal reaction_requested(kind: String, prompt: String)
signal reaction_decided(use_reaction: bool)

var resolution: CombatResolution = CombatResolution.new()
var grid: CombatGrid:
	get:
		return resolution.grid
	set(value):
		resolution.grid = value
var units: Array[CombatUnit]:
	get:
		return resolution.grid.units
var turns: CombatTurns:
	get:
		return resolution.turns
	set(value):
		resolution.turns = value
var dice: CombatDice:
	get:
		return resolution.dice
	set(value):
		resolution.dice = value
## 상자 드랍의 추첨 풀과 수치 범위를 정하는 막(1~3). 전투 장면이 스테이지마다 맞춘다.
var loot: CombatLoot:
	get:
		return resolution.loot
	set(value):
		resolution.loot = value
var act_number: int:
	get:
		return resolution.act_number
	set(value):
		resolution.act_number = value
## 상자에서 떨어진 아이템과 이번 전투에서 주운 아이템.
var floor_loot: CombatFloorLoot:
	get:
		return resolution.floor_loot
	set(value):
		resolution.floor_loot = value
var busy: bool:
	get:
		return resolution.busy
	set(value):
		resolution.busy = value
var pending_reactor: CombatUnit
## 기회 공격이나 반격을 받을 유닛. 반사신경이면 null이다.
var pending_target: CombatUnit
var pending_kind: String = ""
## 지금 반사신경 확인 창이 묻는 후보 칸.
var pending_cells: Array[Vector2i] = []
var _reflex_cell: Vector2i = Vector2i(-1, -1)
var last_attack: CombatChecks.RollResult
## 마지막 내성굴림. 회전회오리처럼 시전자가 굴리지 않는 동작의 대상 굴림이다.
var last_save: CombatChecks.RollResult:
	get:
		return resolution.last_save
	set(value):
		resolution.last_save = value
var last_damage_rolls: Array[int]:
	get:
		return resolution.last_damage_rolls
	set(value):
		resolution.last_damage_rolls = value
var last_damage: int:
	get:
		return resolution.last_damage
	set(value):
		resolution.last_damage = value
var movement_animation: Callable
var jump_animation: Callable
var attack_animation: Callable
## 마지막으로 시작한 공격 동작. 같은 활이라도 동작에 따라 곧게 날거나 휘어 난다(CombatCover.is_lobbed).
var performing_action: String = ""
## 원거리 유닛이 쏘지 않고 직접 때리는 동작(CombatActionRules.MELEE_ACTIONS)의 연출(actor, target). 없으면 attack_animation을 쓴다.
var bash_animation: Callable
## 명중굴림이 없는 반격의 연출(actor, target). 없으면 attack_animation을 쓴다.
var counter_animation: Callable
## 빈 칸을 겨눈 화살 연출(actor, cell). 유닛을 겨누면 attack_animation을 쓴다. 없으면 연출 없이 넘어간다.
var cell_attack_animation: Callable
## 지각 해일의 땅이 굽이쳐 나가는 연출(actor, cells). 물결이 줄 끝에 닿으면 돌아온다.
var wave_animation: Callable
## 환경 오브젝트 공격 연출(actor, prop, roll). 없으면 연출 없이 넘어간다.
var prop_animation: Callable
## 확정된 굴림(CombatDiceRoll)을 보인다. 없으면 연출 없이 넘어간다. 보일지는 훅이 정한다.
var roll_animation: Callable:
	get:
		return resolution.roll_animation
	set(value):
		resolution.roll_animation = value
## 이번 적 턴에 아군이 답한 반응. 적 턴 중간 저장이 기록한다.
## 반사신경의 답은 고른 칸(Vector2i)이거나 false다.
var reaction_answers: Array = []
## 이어하기가 다시 실행하는 적 턴에서 묻지 않고 차례로 쓸 반응 답.
var replay_answers: Array = []
var status_clock: CombatStatusClock = CombatStatusClock.new()
var grounds: CombatGrounds = CombatGrounds.new()
var props: CombatProps = CombatProps.new()
## 이번 전투에서 탄 나무 칸. CombatGrounds가 소유하며 기존 호출자 호환을 위해 위임한다.
var burned_trees: Array[Vector2i]:
	get:
		return grounds.burned_trees
	set(value):
		grounds.burned_trees = value


func _init() -> void:
	resolution.changed.connect(changed.emit)
	resolution.logged.connect(logged.emit)
	resolution.feedback.connect(feedback.emit)
	resolution.icon_feedback.connect(icon_feedback.emit)
	resolution.displaced.connect(displaced.emit)
	resolution.healed.connect(healed.emit)
	resolution.hit_landed.connect(hit_landed.emit)
	resolution.damaged.connect(damaged.emit)
	resolution.downed.connect(downed.emit)
	resolution.struck.connect(struck.emit)
	resolution.status_applied.connect(status_applied.emit)
	resolution.status_ticked.connect(status_ticked.emit)
	resolution.oil_ignited.connect(oil_ignited.emit)
	resolution.prop_impacted.connect(prop_impacted.emit)
	resolution.prop_raised.connect(prop_raised.emit)
	resolution.acted.connect(acted.emit)
	resolution.on_incapacitated = _on_resolution_incapacitated
	resolution.on_revived = status_clock.on_revived
	resolution.on_land_water = status_clock.clear_burn_in_water
	resolution.on_land_ground = grounds.apply_to_unit.bind(true)
	status_clock.bind(resolution, grounds.clear_entered_for, grounds.apply_to_unit,
		grounds.tick_persistent, grounds.has_persistent_for, grounds.remove_sand)
	grounds.bind(resolution, status_clock)
	props.bind(resolution, status_clock, _spend_aegisal, _arm_moving_shot)


func initialize(combat_units: Array[CombatUnit], combat_turns: CombatTurns) -> void:
	resolution.bump_revision()
	if turns != null and turns.turn_started.is_connected(status_clock.on_turn_started):
		turns.turn_started.disconnect(status_clock.on_turn_started)
	# 소환과 전투 불능 이후에도 현재 유닛 배열을 그대로 조회한다.
	grid.units = combat_units
	grid.props.clear()
	floor_loot.clear()
	grounds.clear()
	status_clock.clear()
	turns = combat_turns
	turns.turn_started.connect(status_clock.on_turn_started)
	turns.stun_clears_on_turn_start = status_clock.clears_stun_on_turn_start
	dice.randomize()


## 저장에서 되살린 소환수를 부른 마법사와 잇는다. 부른 순간에는 summon_stone_fairy가 잇는다.
func link_summons() -> void:
	for unit: CombatUnit in units:
		if unit.is_summon():
			unit.summoner = _summoner_of(unit)


## 전투 시작 버튼을 누른 순간의 장비 효과. 첫 턴 묶음이 움직이기 전에 한 번만 부르고, 이어하기에서는 부르지 않는다.
func apply_battle_start_effects() -> void:
	var start_revision: int = resolution.revision
	for unit: CombatUnit in units.duplicate():
		if not resolution.is_same_combat(unit, start_revision) or is_over():
			return
		status_clock.apply_obsidian_robe(unit)


## 이어하기용 상자·바위·바위벽, 장판, 난수 상태. 유닛은 전투 유닛 목록의 번호로 적는다.
## 오브젝트는 세운 순서대로 [종류, 칸, 내구도]이고, 바위벽은 시전자 번호를 넷째 값으로 더한다(가장 오래된 벽 규칙).
func save_state() -> Dictionary:
	var saved_props: Array = []
	for prop: CombatGrid.Prop in grid.props:
		saved_props.append([prop.kind, prop.cell, prop.hit_points] + ([units.find(prop.caster)] if prop.kind == "rock_wall" else []))
	var ground_state: Dictionary = grounds.save_state(units)
	return {"props": saved_props, "floor_loot": floor_loot.save_state(), "grounds": ground_state.grounds,
		"clock_slots": status_clock.save_slots(units), "dice": dice.state,
		"burned_trees": ground_state.burned_trees}


## save_state()의 값으로 되돌린다. initialize() 뒤에 부르고, is_valid_state()를 먼저 확인한다.
func load_state(data: Dictionary) -> void:
	grid.props.clear()
	for saved: Array in data.props:
		var prop: CombatGrid.Prop = CombatGrid.Prop.new(saved[1], saved[0])
		if prop.kind == "rock_wall":
			prop.caster = units[saved[3]]
		prop.hit_points = saved[2]
		grid.props.append(prop)
	floor_loot.load_state(data.floor_loot)
	grounds.load_state(data, units, grid)
	status_clock.load_slots(data.clock_slots, units)
	dice.state = data.dice


## 저장 파일의 값을 load_state()에 넘겨도 되는지. count는 전투 유닛 수다.
static func is_valid_state(data: Variant, count: int, map_size: Vector2i, tree_cells: Array[Vector2i] = []) -> bool:
	var area: Rect2i = Rect2i(Vector2i.ZERO, map_size)
	if not (data is Dictionary and data.get("dice") is int and data.get("props") is Array
			and data.props.size() <= area.get_area()
			and CombatStatusClock.is_valid_slots(data.get("clock_slots"), count)
			and CombatGrounds.is_valid_state(data, count, map_size, tree_cells)):
		return false
	var walls: Dictionary[int, int] = {}
	for saved: Variant in data.props:
		if not (saved is Array and saved.size() >= 3 and saved[0] in CombatProps.MAX_HIT_POINTS
				and saved.size() == (4 if saved[0] == "rock_wall" else 3)
				and saved[1] is Vector2i and area.has_point(saved[1]) and saved[2] is int and saved[2] > 0
				and saved[2] <= CombatProps.max_hit_points(saved[0])):
			return false
		if saved[0] == "rock_wall":
			if not (saved[3] is int and saved[3] >= 0 and saved[3] < count):
				return false
			walls[saved[3]] = walls.get(saved[3], 0) + 1
	return walls.values().all(func(walled: int) -> bool: return walled <= CombatProps.UPGRADED_MAX_WALLS)


func create_prop(cell: Vector2i, kind: String) -> CombatGrid.Prop:
	return props.create(cell, kind)


func get_props() -> Array[CombatGrid.Prop]:
	return props.all()


func cover_for_unit(actor: CombatUnit, target: CombatUnit, action: String = "attack",
	from_cell: Vector2i = Vector2i(-1, -1)) -> CombatCover.Result:
	if not CombatCover.is_direct_fire(actor, action):
		return CombatCover.Result.new()
	return CombatCover.check_unit(grid, actor, target, from_cell)


func cover_for_prop(actor: CombatUnit, prop: CombatGrid.Prop, action: String = "attack",
	from_cell: Vector2i = Vector2i(-1, -1)) -> CombatCover.Result:
	if not CombatCover.is_direct_fire(actor, action):
		return CombatCover.Result.new()
	return CombatCover.check_prop(grid, actor, prop, from_cell)


func cover_for_cell(actor: CombatUnit, cell: Vector2i, action: String,
	from_cell: Vector2i = Vector2i(-1, -1)) -> CombatCover.Result:
	if not CombatCover.is_direct_fire(actor, action):
		return CombatCover.Result.new()
	return CombatCover.check_cell(grid, actor, cell, from_cell)


func can_attack_prop(actor: CombatUnit, prop: CombatGrid.Prop, action: String = "attack") -> bool:
	return props.can_attack(actor, prop, action)


func attack_prop(actor: CombatUnit, prop: CombatGrid.Prop) -> bool:
	performing_action = "attack"
	return await props.attack(actor, prop, prop_animation)


## 아군이 cells에 도착하며 줍게 될 아이템 안내. 줍을 것이 없으면 빈 문자열이다 (환경요소 3-4).
func pickup_note(unit: CombatUnit, cells: Array[Vector2i]) -> String:
	return resolution.pickup_note(unit, cells)


func preview_rock(actor: CombatUnit, prop: CombatGrid.Prop) -> CombatProps.RockRoll:
	return props.preview_rock(actor, prop)


func rock_stun_risk(target: CombatUnit) -> bool:
	return props.rock_stun_risk(target)


func rock_collision_note(roll: CombatProps.RockRoll, target: CombatUnit) -> String:
	return props.rock_collision_note(roll, target)


func _on_resolution_incapacitated(target: CombatUnit) -> void:
	status_clock.on_incapacitated(target)
	grounds.on_caster_incapacitated(target)
	if is_victory():
		status_clock.clear_lasting_shields()


func apply_status(source: CombatUnit, target: CombatUnit, kind: String,
	dc: int = CombatStatusClock.POISON_DC, allow_downed_source: bool = false) -> bool:
	return status_clock.apply_status(source, target, kind, dc, allow_downed_source)


func oil_sites(center: Vector2i) -> Array[Vector2i]:
	return grounds.oil_sites(center)


func create_oil(source: CombatUnit, center: Vector2i) -> bool:
	return grounds.create_oil(source, center)


## 던지는 병 아이템(물약 칸 1개, 보조 행동). 누가 던지든 사거리와 넓이, 지속이 같다(#1229).
func throw_bottle(caster: CombatUnit, cell: Vector2i, action: String) -> bool:
	if action not in CombatActionRules.THROWN_BOTTLES or not _can_throw(caster, cell, action):
		return false
	# 깔릴 칸은 물약을 쓰기 전에 정한다.
	var area: Array[Vector2i] = aim_area(caster, action, cell)
	if not _start_throw(caster, action):
		return true
	match action:
		"oil_bottle":
			return create_oil(caster, cell)
		"water_bottle":
			return grounds.pour_water(caster, cell)
	grounds.place_fog(caster, cell, area, CombatActionRules.BOTTLE_FOG_DC, CombatGrounds.TURNS, CombatActionRules.BOTTLE_POISON_TURNS)
	return true


## 기름병 던지기(궁수 스킬, 보조 행동).
func throw_oil(caster: CombatUnit, cell: Vector2i) -> bool:
	if not _can_throw(caster, cell, "oil_throw"):
		return false
	return create_oil(caster, cell) if _start_throw(caster, "oil_throw") else true


func _can_throw(caster: CombatUnit, cell: Vector2i, action: String) -> bool:
	return status_clock.can_act(caster) and CombatActionRules.is_ready(caster, action) and can_aim(caster, action, cell)


## 비용을 내고 던졌음을 알린다. 알림을 받은 쪽이 전투를 새로 시작했으면 false라 새 전투에 장판을 깔지 않는다.
func _start_throw(caster: CombatUnit, action: String) -> bool:
	var start_revision: int = resolution.revision
	_pay(caster, action)
	if action in CombatActionRules.THROWN_BOTTLES:
		logged.emit(tr("%s %s 사용") % [caster.get_display_name(), CombatActionRules.NAMES[action]])
	# 무빙샷 준비는 다른 동작을 실행하면 사라진다(궁수 문서).
	caster.moving_shot_ready = false
	acted.emit(caster, action)
	return start_revision == resolution.revision


## 넘어진 유닛이 지금 일어날 수 있는지. 자기 턴에 남은 이동력이 일어서기 비용 이상이어야 한다.
func can_stand_up(actor: CombatUnit) -> bool:
	return status_clock.can_stand_up(actor)


## 넘어진 유닛이 일어난다. 비용은 최대 이동력의 절반(올림)이고 자기 턴에만 쓴다. 이동을 시도하면 먼저 이 비용을 낸다.
func stand_up(actor: CombatUnit) -> bool:
	return status_clock.stand_up(actor)


## 확정된 실행 명령을 단일 진입점으로 실행한다.
func execute_command(actor: CombatUnit, command: Command) -> bool:
	if not is_instance_valid(actor) or command == null or command.is_empty():
		return false
	status_clock.chosen_break = command.ended_concentrations
	match command.kind:
		Command.Kind.STAND_UP:
			return stand_up(actor)
		Command.Kind.END_CONCENTRATION:
			return end_concentration(actor, command.action)
		Command.Kind.EXTEND_CONCENTRATION:
			return extend_concentration(actor, command.action)
		Command.Kind.SELF:
			if command.action == "vine_pull":
				return await vine_pull(actor)
			return use_self(actor, command.action)
		Command.Kind.MOVE:
			return await move_to(actor, command.cell)
		Command.Kind.JUMP:
			return await jump_to(actor, command.cell)
		Command.Kind.MOVING_SHOT:
			return await moving_shot(actor, command.cell)
		Command.Kind.AIM:
			match command.action:
				"oil_throw":
					return throw_oil(actor, command.cell)
				"oil_bottle", "poison_fog_bottle", "water_bottle":
					return throw_bottle(actor, command.cell, command.action)
				"trick_arrow":
					return await trick_arrow(actor, command.cell)
				"firework_arrow":
					return await firework_arrow(actor, command.cell)
				"keystone":
					return await keystone(actor, command.cell)
				"rock_wall":
					return rock_wall(actor, command.cell)
				"antlion", "sandstorm":
					return cast_sand(actor, command.action, command.cell)
				"stone_armor":
					return stone_armor(actor, command.cell)
				"stone_fairy":
					return summon_stone_fairy(actor, command.cell)
				"rock_sled":
					return await rock_sled(actor, command.cell, command.destination)
			return false
		Command.Kind.FACING:
			match command.action:
				"sweep":
					return await sweep(actor, command.cell)
				"whistle":
					return await whistle(actor, command.cell)
				"crust_wave":
					return await crust_wave(actor, command.cell)
			return false
		Command.Kind.PROP:
			return await attack_prop(actor, command.prop)
		Command.Kind.TARGET:
			match command.action:
				"attack":
					return await attack(actor, command.target)
				"arrow_barrage":
					return await arrow_barrage(actor, command.target)
				"cross_slash":
					return await cross_slash(actor, command.target)
				"steel_charge":
					return await steel_charge(actor, command.target)
				"bow_bash":
					return await bow_bash(actor, command.target)
				"shove":
					return shove(actor, command.target)
			return false
	return false


func touch_attribute(cell: Vector2i, attribute: String, source: CombatUnit) -> bool:
	return grounds.touch_attribute(cell, attribute, source)


func ignite(cell: Vector2i, igniter: CombatUnit) -> bool:
	return grounds.ignite(cell, igniter)


func get_grounds() -> Array[CombatGrounds.Ground]:
	return grounds.all()


func create_ground(source: CombatUnit, cell: Vector2i, kind: String) -> bool:
	return grounds.create_ground(source, cell, kind)


## 남은 적이 없으면 승리다.
func is_victory() -> bool:
	for unit: CombatUnit in units:
		if not unit.is_ally and unit.hit_points > 0:
			return false
	return true


## 전투 불능 전환. 상태 이상, 턴 순서와 표시를 함께 정리한다.
func incapacitate(target: CombatUnit) -> void:
	resolution.incapacitate(target)


## 전투 포기(#286). 남은 아군을 모두 전투 불능으로 만들어 전멸과 똑같이 패배한다.
func give_up() -> void:
	if is_over():
		return
	# 아군 소환수는 전투가 끝날 때 전투 불능 연출 없이 사라진다(dismiss_summons).
	var allies: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool:
		return unit.is_ally and not unit.is_summon() and unit.hit_points > 0)
	# 먼저 모두 0으로 두어 전투를 끝낸다. 하나씩 빼다 시작된 다음 적 묶음의 턴 시작 효과(과부하·화상)가 들지 않는다.
	for unit: CombatUnit in allies:
		unit.hit_points = 0
	for unit: CombatUnit in allies:
		incapacitate(unit)
	logged.emit(tr("전투 포기"))
	changed.emit()


func is_over() -> bool:
	return resolution.is_over()


## 동작의 비용을 낸다. 유지한 채 할 수 없는 집중은 먼저 끝낸다.
func _pay(actor: CombatUnit, action: String) -> void:
	status_clock.break_concentration(actor, action)
	CombatActionRules.pay(actor, action)


## 이 명령을 실행하면 끝나는 집중. 끝내는 방법마다 스킬 목록 하나이고, 집중과 상관없는 명령이면 비어 있다.
func concentration_breaks(actor: CombatUnit, command: Command) -> Array[Array]:
	if command.kind in [Command.Kind.NONE, Command.Kind.STAND_UP, Command.Kind.END_CONCENTRATION, Command.Kind.EXTEND_CONCENTRATION]:
		return []
	return CombatActionRules.concentration_breaks(actor, command.action)


## 이번 턴에 도착할 수 있는 칸과 이동 비용. 현재 칸과 점유 칸은 빠진다.
## 넘어진 유닛은 일어서기 비용을 뺀 이동력으로 걸을 수 있는 칸을 본다. 집중하는 유닛은 집중을 끝내고 걷는다.
func reachable_cells(actor: CombatUnit) -> Dictionary[Vector2i, int]:
	if not status_clock.can_move_now(actor):
		return {}
	var budget: int = move_budget(actor)
	if budget < 0:
		return {}
	return grid.reachable_cells(actor, budget)


## 이번 이동에 쓸 수 있는 이동력. 넘어졌으면 일어서기 비용을 빼고, 개미지옥 칸에서 이동을 시작하면 그 절반(올림)이다(마법사 문서).
func move_budget(actor: CombatUnit) -> int:
	var budget: int = actor.movement_left - (CombatActionRules.standing_cost(actor.get_movement()) if actor.fallen else 0)
	return ceili(budget / 2.0) if budget > 0 and grounds.antlion_holds(actor) else budget


## 개미지옥 칸에서 이동(걷기·점프)을 시작하면 남은 이동력이 절반(올림)이 된다. 걸어 들어오는 도중에는 줄지 않는다.
func _sink_in_antlion(actor: CombatUnit) -> void:
	var kept: int = ceili(actor.movement_left / 2.0)
	if not grounds.antlion_holds(actor) or kept == actor.movement_left:
		return
	logged.emit(tr("%s 개미지옥: 이동력 %d → %d") % [actor.get_display_name(), actor.movement_left, kept])
	actor.movement_left = kept


## 적이 다음 턴에 기본 공격으로 닿을 수 있는 칸(#556). 이동력 전체로 걸어 설 수 있는 칸에서 기본 공격 거리 안의 바닥이다.
## 남은 이동력·행동 자원·도약·스킬 사거리·엄폐는 보지 않고 AI 행동도 예고하지 않는다.
## vacated는 아군이 떠나면 비워질 칸이다. 적이 그 칸으로 들어오거나 지나올 수 있다고 본다.
func threat_cells(enemy: CombatUnit, vacated: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if enemy == null or enemy.is_ally or enemy.hit_points <= 0 or enemy.stealthed:
		return result
	var stands: Array[Vector2i] = [enemy.cell]
	stands.append_array(grid.reachable_cells(enemy, enemy.get_movement(), vacated).keys())
	return _cells_hit_from(enemy, stands)


## 적이 움직이지 않고 지금 선 칸에서 기본 공격으로 때릴 수 있는 칸.
func strike_cells(enemy: CombatUnit) -> Array[Vector2i]:
	if enemy == null or enemy.is_ally or enemy.hit_points <= 0 or enemy.stealthed:
		return []
	return _cells_hit_from(enemy, [enemy.cell])


## stands의 어느 칸에서든 기본 공격이 닿는 바닥 칸.
func _cells_hit_from(enemy: CombatUnit, stands: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var attack_range: int = enemy.get_attack_range()
	if attack_range >= 2:
		return _ranged_threat_cells(stands, attack_range)
	var seen: Dictionary[Vector2i, bool] = {}
	for stand: Vector2i in stands:
		for x: int in range(-attack_range, attack_range + 1):
			for y: int in range(-attack_range, attack_range + 1):
				var cell: Vector2i = stand + Vector2i(x, y)
				if seen.has(cell) or not grid.is_floor(cell) or not CombatGrid.in_range(stand, cell, attack_range):
					continue
				if not grid.are_surrounding(stand, cell):
					continue
				seen[cell] = true
				result.append(cell)
	return result


## 사거리 2 이상은 높이를 보지 않고 평면 거리만 본다. 설 수 있는 칸 전체에서 한 번에 퍼지는 BFS로 거리 1..range인 바닥을 구한다.
## 다른 설 칸이 사거리 안에 없는 설 칸은 자기 자신에게 닿지 않으므로(minimum 1) 뺀다.
func _ranged_threat_cells(stands: Array[Vector2i], attack_range: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var size: Vector2i = grid.map_size
	var distances: PackedInt32Array = PackedInt32Array()
	distances.resize(size.x * size.y)
	distances.fill(-1)
	var standing: Dictionary[Vector2i, bool] = {}
	var frontier: Array[Vector2i] = []
	for stand: Vector2i in stands:
		if not grid.is_inside(stand):
			continue
		standing[stand] = true
		distances[stand.y * size.x + stand.x] = 0
		frontier.append(stand)
	for depth: int in range(1, attack_range + 1):
		var next_frontier: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			for direction: Vector2i in CombatGrid.ALL_DIRECTIONS:
				var next: Vector2i = cell + direction
				if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y or distances[next.y * size.x + next.x] >= 0:
					continue
				distances[next.y * size.x + next.x] = depth
				next_frontier.append(next)
				if grid.is_floor(next):
					result.append(next)
		frontier = next_frontier
	for stand: Vector2i in stands:
		if grid.is_floor(stand) and _has_other_stand_within(stand, standing, stands, attack_range):
			result.append(stand)
	return result


func _has_other_stand_within(stand: Vector2i, standing: Dictionary[Vector2i, bool], stands: Array[Vector2i], attack_range: int) -> bool:
	for direction: Vector2i in CombatGrid.ALL_DIRECTIONS:
		if standing.has(stand + direction):
			return true
	for other: Vector2i in stands:
		if other != stand and CombatGrid.in_range(stand, other, attack_range):
			return true
	return false


## 아군이 이동한 뒤 action(기본은 기본 공격)의 최대 사거리 안에 드는 칸 전부(#761, #976, 대각 이동 문서 1-7).
## 설 수 있는 칸도 넣고, 사거리 2 이상이면 그 안의 벽·낭떠러지도 넣어 맵이 바깥 외곽선 한 줄로 그릴 수 있게 한다.
## 쓸 수 없는 동작, 이동·자기 대상 동작, 사거리가 없는 동작(효시)이면 비어 있다. 최소 사거리와 엄폐(#358)는 반영하지 않는다.
func attack_reach_cells(actor: CombatUnit, action: String = "attack") -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if actor == null or not actor.is_ally or not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, action):
		return result
	if CombatActionRules.target_mode(action) in [CombatActionRules.TargetMode.MOVE, CombatActionRules.TargetMode.SELF,
			CombatActionRules.TargetMode.NONE]:
		return result
	# 휩쓸기는 거리 범위가 없지만 주변 칸에서 정면을 고르므로 사거리 1로 본다. 효시는 제한이 없어 그리지 않는다.
	if action == "crust_wave":
		return _wave_reach_cells(actor)
	var attack_range: int = 1 if action == "sweep" else CombatActionRules.range_bounds(actor, action).y
	if attack_range < 1:
		return result
	var movable: Dictionary[Vector2i, int] = reachable_cells(actor)
	# 동작이 쓰는 이동력(강철 돌진)은 걸어갈 몫에서 뺀다.
	var walk_budget: int = move_budget(actor) - CombatActionRules.movement_cost(action)
	var seen: Dictionary[Vector2i, bool] = {actor.cell: true}
	for stand: Vector2i in movable:
		if movable[stand] <= walk_budget:
			seen[stand] = true
	for stand: Vector2i in seen.keys():
		for x: int in range(-attack_range, attack_range + 1):
			for y: int in range(-attack_range, attack_range + 1):
				var cell: Vector2i = stand + Vector2i(x, y)
				if not grid.is_inside(cell):
					continue
				if attack_range == 1 and (not grid.is_floor(cell) or grid.is_wall(cell) or not grid.are_surrounding(stand, cell)):
					continue
				seen[cell] = true
	result.assign(seen.keys())
	return result


## 아군이 이동력 spent를 들여 stand에 섰을 때 action으로 고를 수 있는 칸(엄폐 반영). 칸 하나를 가리키거나 골랐을 때만 부르므로 칸마다 엄폐를 본다.
## 걸어가면 쓸 수 없게 되는 동작, 이동·자기 대상 동작, 사거리가 없는 동작이면 비어 있다.
func reach_from(actor: CombatUnit, action: String, stand: Vector2i, spent: int = 0, travel: String = "move") -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	# 넘어졌어도 걸어가면 일어선다. 일어서기 비용은 move_budget이 뺀다.
	if (actor == null or not actor.is_ally
			or not (status_clock.can_act(actor) if stand == actor.cell else status_clock.can_move_now(actor))
			or not CombatActionRules.is_ready(actor, action)
			or (actor.movement_left if spent == 0 else move_budget(actor) - spent) < CombatActionRules.movement_cost(action)
			or actor.bonus_action_left < CombatActionRules.bonus_cost(action) + CombatActionRules.bonus_cost(travel)):
		return cells
	match CombatActionRules.target_mode(action):
		CombatActionRules.TargetMode.TARGET_UNIT:
			cells = _range_cells_for(actor, action, stand)
		CombatActionRules.TargetMode.AIM_CELL:
			if CombatActionRules.aim_range(actor, action) >= 0:
				cells = grid.aim_cells(stand, CombatActionRules.aim_range(actor, action), CombatActionRules.aim_min_range(action),
					action in CombatActionRules.FIRE_ACTIONS)
		CombatActionRules.TargetMode.FACING:
			if action == "sweep":
				cells = _adjacent_cells(stand)
			elif action == "crust_wave":
				cells = _wave_cells_around(stand)
	return cells.filter(func(cell: Vector2i) -> bool: return not cover_for_cell(actor, cell, action, stand).blocked)


## 현재 위치에서 선택한 동작의 사거리(또는 대상·조준·방향·착지 가능) 칸 목록(#761).
## 엄폐는 칸을 겨누는 동작에만 반영한다(#1202).
func action_range_cells(actor: CombatUnit, action: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if actor == null or not status_clock.can_act(actor):
		return cells
	if action == "vine_pull":
		return vine_pull_area_cells(actor)
	match CombatActionRules.target_mode(action):
		CombatActionRules.TargetMode.TARGET_UNIT:
			return _range_cells_for(actor, action, actor.cell)
		CombatActionRules.TargetMode.AIM_CELL:
			return aim_cells(actor, action)
		CombatActionRules.TargetMode.FACING:
			cells = facing_cells(actor, action)
		CombatActionRules.TargetMode.MOVE:
			if action == "jump":
				cells.assign(jump_cells(actor).keys())
			elif action == "moving_shot":
				cells = moving_shot_cells(actor)
	return cells


func _adjacent_cells(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in CombatGrid.surrounding_cells(origin):
		if grid.is_floor(cell) and not grid.is_wall(cell) and grid.are_surrounding(origin, cell):
			cells.append(cell)
	return cells


func _range_cells_for(actor: CombatUnit, action: String, origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var bounds: Vector2i = CombatActionRules.range_bounds(actor, action)
	var kind: CombatActionRules.RangeKind = CombatActionRules.range_kind(action)
	if kind == CombatActionRules.RangeKind.ADJACENT or (kind == CombatActionRules.RangeKind.WEAPON and bounds.y == 1):
		return _adjacent_cells(origin)
	if bounds.y < 0:
		return cells
	for y: int in range(maxi(0, origin.y - bounds.y), mini(grid.map_size.y, origin.y + bounds.y + 1)):
		for x: int in range(maxi(0, origin.x - bounds.y), mini(grid.map_size.x, origin.x + bounds.y + 1)):
			var cell: Vector2i = Vector2i(x, y)
			if grid.is_floor(cell) and not grid.is_wall(cell) and CombatGrid.in_range(origin, cell, bounds.y, bounds.x):
				cells.append(cell)
	return cells


## 방향 동작에서 방향으로 고를 수 있는 칸. 휩쓸기는 주변 8칸, 지각 해일은 상하좌우로 닿는 칸이고, 효시는 아무 칸이나 되므로 칸을 따로 표시하지 않는다.
func facing_cells(actor: CombatUnit, action: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if action == "sweep":
		cells.assign(CombatGrid.surrounding_cells(actor.cell).filter(func(cell: Vector2i) -> bool: return can_sweep(actor, cell)))
	elif action == "crust_wave" and CombatActionRules.is_ready(actor, action):
		cells = _wave_cells_around(actor.cell)
	return cells


## 지각 해일이 origin에서 네 방향으로 닿는 칸.
func _wave_cells_around(origin: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for direction: Vector2i in CombatGrid.DIRECTIONS:
		cells.append_array(grid.crust_wave_cells(origin, direction))
	return cells


## 이동한 뒤 지각 해일이 닿는 칸.
func _wave_reach_cells(actor: CombatUnit) -> Array[Vector2i]:
	var seen: Dictionary[Vector2i, bool] = {actor.cell: true}
	for stand: Vector2i in reachable_cells(actor).keys() + [actor.cell]:
		seen[stand] = true
		for cell: Vector2i in _wave_cells_around(stand):
			seen[cell] = true
	return seen.keys()


func can_move(actor: CombatUnit, destination: Vector2i) -> bool:
	return reachable_cells(actor).has(destination)


func jump_cells(actor: CombatUnit) -> Dictionary[Vector2i, int]:
	var cells: Dictionary[Vector2i, int] = {}
	if not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "jump"):
		return cells
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			var destination: Vector2i = actor.cell + Vector2i(x, y)
			var path: Array[Vector2i] = grid.jump_path(actor, destination)
			if path.is_empty():
				continue
			var cost: int = path.size() + maxi(grid.height_at(destination) - grid.height_at(actor.cell), 0)
			if cost <= move_budget(actor):
				cells[destination] = cost
	return cells


func jump_to(actor: CombatUnit, destination: Vector2i) -> bool:
	var cells: Dictionary[Vector2i, int] = jump_cells(actor)
	if not cells.has(destination):
		return false
	status_clock.break_concentration(actor, "jump")
	busy = true
	actor.moving_shot_ready = false
	status_clock.break_stone_armor(actor)
	changed.emit()
	_sink_in_antlion(actor)
	# 개미지옥 탈출에 실패하면 도약이 취소되고 그 턴의 이동력만 잃는다. 보조 행동은 쓰지 않는다.
	if not grounds.try_leave_antlion(actor) or not grounds.try_leave_oil(actor):
		# 떠나기에서 넘어지면 도약이 취소되고 비용은 쓰지 않는다 (궁수 문서).
		_finish()
		return true
	var origin: Vector2i = actor.cell
	for reactor: CombatUnit in jump_reactors(actor, destination):
		await _opportunity_attack(reactor, actor)
		if actor.hit_points <= 0 or actor.movement_left < cells[destination] or is_over() or _dodged(actor, origin):
			break
	if actor.hit_points <= 0:
		# 기회 공격으로 쓰러져도 점프 비용은 소비한다 (#407 개발 결정).
		actor.spend_movement(cells[destination])
		_pay(actor, "jump")
		_finish()
		return true
	# 반사신경으로 회피한 점프는 취소된다. 보조 행동은 쓰고 점프의 이동력은 쓰지 않는다(회피의 이동력 1만 쓴 상태).
	if _dodged(actor, origin):
		_pay(actor, "jump")
		logged.emit(tr("%s 점프: 회피로 취소, 보조 행동 1 소모") % actor.get_display_name())
		_finish()
		return true
	# 괴력의 사내로 멈춘 점프는 비용을 돌려주지 않고 출발 칸에 남는다 (전사 문서).
	if actor.movement_left == 0:
		_pay(actor, "jump")
		logged.emit(tr("%s 점프: 이동 정지, 보조 행동 1 소모") % actor.get_display_name())
		_finish()
		return true
	# 빗나간 괴력의 사내(강화)가 이동력을 반으로 줄여 점프 비용이 모자라면 뛰지 못한다. 남은 이동력은 그대로다.
	if actor.movement_left < cells[destination]:
		_pay(actor, "jump")
		logged.emit(tr("%s 점프: 이동력 부족, 보조 행동 1 소모") % actor.get_display_name())
		_finish()
		return true
	actor.spend_movement(cells[destination])
	_pay(actor, "jump")
	# 반격으로 마지막 적이 쓰러지면 비용만 소비하고 착지하지 않는다 (#407 답 7번).
	if not is_over():
		if jump_animation.is_valid():
			await jump_animation.call(actor, destination)
		resolution.land(actor, destination)
	logged.emit(tr("%s 점프: 이동 %d, 보조 행동 1 · 남은 이동 %d") % [
		actor.get_display_name(), cells[destination], actor.movement_left])
	_finish()
	return true


## 점프로 출발할 때 기회 공격을 하는 적 목록. 착지 칸이 여전히 그 적의 주변이면 발동하지 않는다.
func jump_reactors(actor: CombatUnit, destination: Vector2i) -> Array[CombatUnit]:
	var reactors: Array[CombatUnit] = []
	if actor == null or actor.disengaged or actor.stealthed:
		return reactors
	for reactor: CombatUnit in initiative_order(units):
		if _can_opportunity(reactor, actor) and grid.leaves_reach(reactor, actor.cell, destination):
			reactors.append(reactor)
	return reactors


## 걷기 이동 경로를 따라 한 칸씩 이동할 때 기회 공격을 유발하는 적 목록(#733).
## 실제 move_to와 같은 조건을 따르며, 경로 중 반응이 소모된 적은 중복 계산하지 않는다.
func move_reactors(actor: CombatUnit, path: Array[Vector2i]) -> Array[CombatUnit]:
	var reactors: Array[CombatUnit] = []
	var cells: Array[Vector2i] = []
	_collect_move_opportunity(actor, path, reactors, cells)
	return reactors


## 걷기 이동 경로에서 기회 공격이 유발되는 걸음의 출발 칸 목록(#733). 중복 없이 경로 순서를 유지한다.
func move_opportunity_cells(actor: CombatUnit, path: Array[Vector2i]) -> Array[Vector2i]:
	var reactors: Array[CombatUnit] = []
	var cells: Array[Vector2i] = []
	_collect_move_opportunity(actor, path, reactors, cells)
	return cells


func _collect_move_opportunity(actor: CombatUnit, path: Array[Vector2i],
		reactors: Array[CombatUnit], cells: Array[Vector2i]) -> void:
	if actor == null or path.is_empty() or actor.disengaged or actor.stealthed:
		return
	var remaining: Dictionary[CombatUnit, int] = {}
	for reactor: CombatUnit in units:
		if _can_opportunity(reactor, actor):
			remaining[reactor] = reactor.reaction_left
	if remaining.is_empty():
		return
	var current: Vector2i = actor.cell
	for step: Vector2i in path:
		for reactor: CombatUnit in units:
			var left: int = remaining.get(reactor, 0)
			if left > 0 and grid.leaves_reach(reactor, current, step):
				remaining[reactor] = left - 1
				if reactor not in reactors:
					reactors.append(reactor)
				if current not in cells:
					cells.append(current)
		current = step


## 기회 공격을 유발하는 반응자 목록의 안내 문구(#733). 반응자가 없으면 빈 문자열이다.
func opportunity_note(reactors: Array[CombatUnit]) -> String:
	if reactors.is_empty():
		return ""
	var count: int = reactors.size()
	var text: String = tr_n("기회 공격 %d명", "기회 공격 %d명", count) % count
	if reactors.any(func(reactor: CombatUnit) -> bool: return CombatActionRules.belongs_to(reactor, "brawn")):
		text += " · " + tr("이동 정지")
	return text


func fall_damage(actor: CombatUnit, destination: Vector2i) -> int:
	return resolution.fall_damage(actor, destination)


# resolution.land와 같은 순서로 밀린 착지 결과를 안내한다.
func shove_landing(target: CombatUnit, destination: Vector2i) -> String:
	if grid.pits.has(destination):
		return tr("낙사")
	var notes: Array[String] = []
	if grid.is_water(destination) and target.burn_stacks > 0:
		notes.append(tr("물: 화상 해제"))
	var fall: int = fall_damage(target, destination)
	if fall > 0:
		notes.append(tr("낙하 피해 %d") % fall)
	var pickup: String = pickup_note(target, [destination])
	if not pickup.is_empty():
		notes.append(pickup)
	return " · ".join(notes)


## 걷기 경로(출발 칸 제외)에서 미끌거림을 굴리게 되면 그 DC 안내. 굴림은 턴마다 한 번이라 안내도 한 줄이다.
## 출발 칸이 기름이면 떠나기, 경로에 기름 칸이 있으면 들어가기다. 이미 굴렸거나 기름을 지나지 않으면 빈 문자열이다.
func slip_note(unit: CombatUnit, path: Array[Vector2i]) -> String:
	return grounds.slip_note(unit, path)


## 출발 칸에서 떠나며 생기는 일의 안내: 개미지옥 이동력 절반·탈출 판정. 없으면 빈 문자열이다.
func leave_note(unit: CombatUnit) -> String:
	return tr("개미지옥: 이동력 절반 · 떠날 때 힘 내성 %d 이상") % grounds.antlion_dc_at(unit) if grounds.antlion_holds(unit) else ""


## 유닛이 없는 칸에 마우스를 올렸을 때 그 칸의 사물, 장판, 지형. 하나가 글 하나이고 첫 줄이 이름이다. 평지는 비어 있다.
## 예외와 횟수 규칙은 place_details()에 둔다.
func place_tips(cell: Vector2i) -> PackedStringArray:
	var tips: PackedStringArray = []
	var prop: CombatGrid.Prop = grid.prop_at(cell)
	if prop != null:
		var durability: String = "\n" + tr("내구도 %d/%d") % [prop.hit_points, prop.max_hit_points]
		match prop.kind:
			"crate":
				tips.append(tr("나무 상자\n기본 공격으로 부수면 아이템이 떨어짐") + durability)
			"rock":
				tips.append(tr("바위\n기본 공격으로 굴리기 (최대 3칸)"))
			"rock_wall":
				tips.append(tr("바위벽\n기본 공격으로 부술 수 있음") + durability)
	elif cell in grid.trees:
		tips.append(tr("나무\n불이 닿으면 소멸"))
	if cell in grid.pits:
		tips.append(tr("낭떠러지\n떨어지면 전투 불능"))
	if cell in grid.water_cells:
		tips.append(tr("물 칸") + "\n" + tr("명중굴림 불리 · 화상 해제"))
	return tips + grounds.place_tips(cell)


## place_tips()의 칸을 자세히 볼 때(F) 더 보이는 줄.
func place_details(cell: Vector2i) -> PackedStringArray:
	var details: PackedStringArray = []
	var prop: CombatGrid.Prop = grid.prop_at(cell)
	if prop != null and prop.kind == "rock":
		details.append(tr("충돌: 피해 4 · 1칸 밀림\n민첩 내성 %d 이상, 실패 시 기절") % ROCK_STUN_DC)
	if grid.is_water(cell):
		details.append(tr("물 칸: 화상 면역"))
	return details + grounds.place_details(cell)


## 걷기·점프 도착 칸이 물이면 서기 전에 읽는 물 칸 화상 규칙(#503)과 명중굴림 불리(#532). 물이 아니면 빈 문자열이다.
func water_note(cell: Vector2i) -> String:
	if not grid.is_water(cell):
		return ""
	return tr("물 칸: 화상 해제 · 화상 면역") + "\n" + tr("물: 명중굴림 불리")


func rock_landing(roll: CombatProps.RockRoll, target: CombatUnit) -> String:
	return props.rock_landing(roll, target)


func can_target(actor: CombatUnit, target: CombatUnit, action: String,
	from_cell: Vector2i = Vector2i(-1, -1), check_cover: bool = true) -> bool:
	if (actor == null or target == null or target.hit_points <= 0
		or action not in CombatActionRules.UNIT_TARGET_ACTIONS
		or (actor.is_ally == target.is_ally and action != "shove")
		or (action == "arrow_barrage" and mini(actor.aegisal_left, loot.barrage_cap_for(actor)) < 2)
		or not CombatActionRules.is_ready(actor, action)
		or not grid.can_target(actor, target, action, from_cell, check_cover)):
		return false
	# 은신 유닛은 적이 지정할 수 없다. 같은 편(플레이어의 밀치기 등)은 막지 않는다.
	if target.stealthed and actor.is_ally != target.is_ally:
		return false
	return true


## 칸 조준 동작이 고를 수 있는 칸 목록. 칸 조준 항목이 없는 동작은 비어 있다. 엄폐에 가려진 칸은 빠진다(#1202).
func aim_cells(actor: CombatUnit, action: String, from_cell: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	return open_aim_cells(actor, action, from_cell).filter(func(cell: Vector2i) -> bool:
		return not cover_for_cell(actor, cell, action, from_cell).blocked)


## 엄폐만 빼고 본 aim_cells. 가려져서 못 고르는 칸을 가려낼 때 쓴다.
func open_aim_cells(actor: CombatUnit, action: String, from_cell: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	if actor != null and action == "rock_sled":
		return _rock_sled_cells(actor)
	if actor == null or CombatActionRules.aim_range(actor, action) < 0:
		return []
	var cells: Array[Vector2i] = grid.aim_cells(actor.cell if from_cell == Vector2i(-1, -1) else from_cell,
		CombatActionRules.aim_range(actor, action), CombatActionRules.aim_min_range(action),
		action in CombatActionRules.FIRE_ACTIONS)
	if action in CombatActionRules.POURED_ACTIONS:
		# 깔릴 칸이 하나도 없는 목표는 고를 수 없다(자원만 쓰고 효과 없는 던지기를 막는다).
		cells = cells.filter(func(cell: Vector2i) -> bool: return not oil_sites(cell).is_empty())
	elif action == "keystone":
		cells = cells.filter(func(cell: Vector2i) -> bool: return keystone_target(actor, cell) != null)
	elif action == "rock_wall":
		var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
		# 행동이 남았으면 벽을 세울 칸을, 보조 행동이 남았으면 거리와 상관없이 해제할 내 벽을 고른다.
		var placing: bool = CombatActionRules.is_ready(actor, "rock_wall")
		cells = cells.filter(func(cell: Vector2i) -> bool: return placing and can_place_wall(origin, cell))
		if can_dismiss_walls(actor):
			for wall: CombatGrid.Prop in props.walls_of(actor):
				cells.append(wall.cell)
	elif action in CombatGrounds.SAND_KINDS:
		cells = cells.filter(func(cell: Vector2i) -> bool: return sand_reason(actor, action, cell, from_cell).is_empty())
	elif action == "stone_armor":
		cells = cells.filter(func(cell: Vector2i) -> bool: return stone_armor_reason(actor, cell, from_cell).is_empty())
	elif action == "stone_fairy":
		cells = cells.filter(func(cell: Vector2i) -> bool: return stone_fairy_reason(actor, cell, from_cell).is_empty())
	return cells


## 바위 썰매로 옮길 수 있는 아군 칸(마법사 문서: 본인 포함, 사거리 제한 없음). 옮겨 갈 빈 칸이 하나도 없는 아군은 빠진다.
func _rock_sled_cells(actor: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.is_ally == actor.is_ally and not rock_sled_destinations(unit).is_empty():
			cells.append(unit.cell)
	return cells


## 바위 썰매의 목적지: 대상이 지금 칸에서 일반 이동 규칙(높이 차 1 이하, 막힌 칸·다른 유닛 통과 불가)으로
## ROCK_SLED_DISTANCE걸음 안에 닿는 빈 칸. 점프는 하지 않고, 이동력과 장판은 보지 않는다.
func rock_sled_destinations(target: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if target == null or target.hit_points <= 0:
		return cells
	cells.assign(grid.reachable_cells(target, CombatActionRules.ROCK_SLED_DISTANCE).keys())
	return cells


## 모래갑옷 대상 칸으로 고를 수 없는 이유. 고를 수 있으면 빈 문자열이다(마법사 문서: 아군 0~3칸, 높이 차 1 이하, 중첩 없음).
func stone_armor_reason(actor: CombatUnit, cell: Vector2i, from_cell: Vector2i = Vector2i(-1, -1)) -> String:
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	var target: CombatUnit = actor if cell == origin else grid.unit_at(cell)
	if (not grid.is_aimable(cell) or not CombatGrid.in_range(origin, cell, CombatActionRules.aim_range(actor, "stone_armor"), 0)
			or target == null or target.hit_points <= 0 or target.is_ally != actor.is_ally):
		return tr("%d칸 안의 아군만 고를 수 있음") % CombatActionRules.aim_range(actor, "stone_armor")
	if absi(grid.height_at(origin) - grid.height_at(cell)) > 1:
		return tr("높이가 2 이상 차이 남")
	if target.stone_armor_bonus > 0:
		return tr("이미 모래갑옷이 걸려 있음")
	return ""


## 칸 조준 동작의 `사거리 a~b칸 밖`.
func out_of_range_text(actor: CombatUnit, action: String) -> String:
	return tr("사거리 %d~%d칸 밖") % [CombatActionRules.aim_min_range(action), CombatActionRules.aim_range(actor, action)]


## 개미지옥과 모래폭풍의 가운데 칸으로 고를 수 없는 이유. 고를 수 있으면 빈 문자열이다(마법사 문서: 높이 차 1 이하).
## 시전자는 자기 모래에 영향을 받지 않아 3×3에 시전자 칸이 들어가도 된다.
func sand_reason(actor: CombatUnit, action: String, cell: Vector2i, from_cell: Vector2i = Vector2i(-1, -1)) -> String:
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	if (not grid.is_aimable(cell) or not CombatGrid.in_range(origin, cell, CombatActionRules.aim_range(actor, action),
			CombatActionRules.aim_min_range(action))):
		return out_of_range_text(actor, action)
	if absi(grid.height_at(origin) - grid.height_at(cell)) > 1:
		return tr("높이가 2 이상 차이 남")
	if grounds.sand_sites(cell).is_empty():
		return tr("깔 수 있는 칸이 없음")
	return ""


func can_aim(actor: CombatUnit, action: String, cell: Vector2i, from_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	return cell in open_aim_cells(actor, action, from_cell) and not cover_for_cell(actor, cell, action, from_cell).blocked


## 목표 칸 기준 영역: 반경 안에서 목표 칸 바닥과 높이 차 1 이하인 고를 수 있는 칸. 목표 칸이 유효하지 않으면 비어 있다.
func aim_area(actor: CombatUnit, action: String, cell: Vector2i) -> Array[Vector2i]:
	if actor != null and action in CombatGrounds.SAND_KINDS:
		var sites: Array[Vector2i] = []
		if can_aim(actor, action, cell):
			sites = grounds.sand_sites(cell)
		return sites
	if actor == null or action not in CombatActionRules.AIM_RADII:
		return []
	if action in CombatActionRules.POURED_ACTIONS:
		return oil_sites(cell)
	return grid.area_cells(cell, CombatActionRules.AIM_RADII[action], false, action in CombatActionRules.FIRE_ACTIONS)


## 휩쓸기가 닿는 칸: facing을 정면으로 둔 반달 5칸, 강화하면 주변 8칸 모두. wide(절대성공)면 거리 2의 앞쪽 반달까지다.
func sweep_cells(actor: CombatUnit, facing: Vector2i, wide: bool = false) -> Array[Vector2i]:
	return grid.sweep_cells(actor.cell, facing, actor.has_upgrade("sweep"), wide)


## 휩쓸기의 대상: 닿는 칸의 살아 있는 적을 시계방향 순서로 준다. 아군은 맞지 않는다.
func sweep_targets(actor: CombatUnit, facing: Vector2i, wide: bool = false) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	for cell: Vector2i in sweep_cells(actor, facing, wide):
		var unit: CombatUnit = grid.unit_at(cell)
		if unit != null and unit.is_ally != actor.is_ally:
			targets.append(unit)
	return targets


## 정면은 맵 안의 주변 8칸 중 하나다. 반달에 적이 없어도 고를 수 있다 (#407 답 5a, 9-3 "효과가 없을 때" 비활성의 예외).
func can_sweep(actor: CombatUnit, facing: Vector2i) -> bool:
	return (actor != null and CombatActionRules.is_ready(actor, "sweep")
		and CombatGrid.distance(actor.cell, facing) == 1 and grid.is_inside(facing))


## 휩쓸기 대상의 명중 미리보기. 반달에는 모서리에 막힌 대각선 칸도 들어가 기본 공격 사거리 밖일 수 있으므로 사거리는 보지 않는다.
func sweep_preview(actor: CombatUnit, target: CombatUnit) -> CombatChecks.AttackPreview:
	var preview: CombatChecks.AttackPreview = grid.attack_preview(actor, target, "sweep")
	if preview.blocked_reason.is_empty():
		preview.in_range = true
		grid.fill_chances(preview, actor, CombatActionRules.hit_ability(actor, "sweep"))
		preview.absolute_bonus = CombatActionRules.absolute_bonus_text(actor, "sweep")
	return preview


func can_use(actor: CombatUnit, action: String) -> bool:
	# 넘어진 유닛도 이동을 시도하면 일어서기 비용을 내고 걷는다(전투 설계 넘어짐). reachable_cells가 그 비용을 본다.
	if action == "move":
		return not reachable_cells(actor).is_empty()
	if not status_clock.can_act(actor):
		return false
	if action in CombatActionRules.UNIT_TARGET_ACTIONS:
		for target: CombatUnit in units:
			if can_target(actor, target, action):
				return true
		if action == "attack":
			for prop: CombatGrid.Prop in grid.props:
				if can_attack_prop(actor, prop):
					return true
		return false
	if action == "rock_wall":
		return not aim_cells(actor, action).is_empty()
	if CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.AIM_CELL:
		return CombatActionRules.is_ready(actor, action) and open_aim_cells(actor, action).any(func(cell: Vector2i) -> bool:
			return not cover_for_cell(actor, cell, action).blocked)
	match action:
		"sweep":
			return not facing_cells(actor, action).is_empty()
		"whistle", "crust_wave":
			return CombatActionRules.is_ready(actor, action)
		"spin":
			return CombatActionRules.is_ready(actor, action) and not grid.opponents_in_area(actor, 1).is_empty()
		"spawn":
			return (CombatActionRules.is_ready(actor, action)
				and actor in turns.ordered_units and not grid.empty_bordering_cells(actor.cell).is_empty()
				and living_spiderling_count() < CombatActionRules.MAX_SPIDERLINGS)
		"jump":
			return not jump_cells(actor).is_empty()
		"moving_shot":
			return not moving_shot_cells(actor).is_empty()
		"second_wind", "potion":
			return CombatActionRules.is_ready(actor, action) and actor.hit_points < actor.get_max_hit_points()
		"mana_potion":
			return (CombatActionRules.is_ready(actor, action) and CombatActionRules.has_spell_slots(actor)
				and actor.spell_slots < CombatActionRules.SPELL_SLOTS)
		"holy_veil", "aegisal", "stealth", "battle_cry":
			return CombatActionRules.is_ready(actor, action)
		"vine_pull":
			return (CombatActionRules.is_ready(actor, action)
				and not vine_pull_targets(actor).is_empty()
				and not vine_pull_open_cells(actor).is_empty())
		"disengage":
			return CombatActionRules.is_ready(actor, action) and not actor.disengaged and actor.movement_left > 0
	return false


func has_available_action(actor: CombatUnit) -> bool:
	# 넘어진 유닛은 일어나기가 할 수 있는 동작이다(#560).
	if actor != null and actor.fallen:
		return can_stand_up(actor)
	if not status_clock.can_act(actor):
		return false
	# 집중을 끝내야 하는 일은 남은 할 일로 세지 않는다. 유지한 채 턴을 마치는 것이 보통이다.
	if (actor.movement_left > 0 and CombatActionRules.concentration_breaks(actor, "move").is_empty()
			and not reachable_cells(actor).is_empty()):
		return true
	for group: Array in CombatActionRules.GROUPS.slice(0, 2):
		for action: String in group:
			if CombatActionRules.concentration_breaks(actor, action).is_empty() and can_use(actor, action):
				return true
	return false


## 아군 조작 화면에 보일 사용 불가 이유. 빈 문자열이면 지금 쓸 수 있다.
func unavailable_reason(actor: CombatUnit, action: String) -> String:
	var resource: CombatUnit.TurnResource = CombatActionRules.resource_of(action)
	var reaction: bool = resource == CombatUnit.TurnResource.REACTION
	if is_over():
		return tr("전투가 끝남")
	# 적의 동작이 끝나도 아군은 쓸 수 없으므로 턴을 먼저 본다.
	if not reaction and (actor != turns.current_unit or not actor.is_ally):
		return tr("이 캐릭터의 턴에만 쓸 수 있음")
	if busy and not reaction:
		return tr("지금 동작이 끝날 때까지 쓸 수 없음")
	# 행동을 썼어도 보조 행동으로 내 바위벽을 해제할 수 있다.
	if action == "rock_wall" and can_use(actor, action):
		return ""
	var shortfall: CombatActionRules.Shortfall = CombatActionRules.shortfall(actor, action)
	if shortfall == CombatActionRules.Shortfall.CONCENTRATING:
		return CombatActionRules.concentration_block(actor, action)
	if shortfall == CombatActionRules.Shortfall.SPELL_SLOT:
		return tr("두 번째 집중: 마법 슬롯 1 필요")
	if shortfall == CombatActionRules.Shortfall.USES:
		if action in CombatActionRules.POTION_ITEM:
			return tr("보유 물약 없음")
		if action in CombatActionRules.SPELL_SLOT_ACTIONS:
			return tr("마법 슬롯을 모두 씀")
		return tr("이번 전투의 횟수를 모두 씀") if action in CombatActionRules.USES_PER_COMBAT else tr("이번 막의 횟수를 모두 씀")
	if shortfall == CombatActionRules.Shortfall.RESOURCE:
		if resource == CombatUnit.TurnResource.REACTION:
			return tr("반응을 이미 씀")
		# 십자 베기처럼 행동과 보조 행동을 함께 쓰는 동작은 모자란 쪽을 알린다.
		if resource == CombatUnit.TurnResource.BONUS_ACTION or actor.action_left > 0:
			return tr("보조 행동을 이미 씀")
		return tr("행동을 이미 씀")
	# 반응(반사신경)의 이동력은 전투 불능·기절·넘어짐 다음에 알린다.
	if shortfall == CombatActionRules.Shortfall.MOVEMENT and not reaction:
		return tr("이동력을 이미 씀")
	if reaction:
		if actor.hit_points <= 0:
			return tr("전투 불능")
		if actor.is_stunned:
			return tr("기절 상태")
		if actor.fallen:
			return tr("넘어짐: 일어난 뒤에 쓸 수 있음")
		if shortfall == CombatActionRules.Shortfall.MOVEMENT:
			return tr("이동력을 이미 씀")
		return ""
	if action == "arrow_barrage" and mini(actor.aegisal_left, loot.barrage_cap_for(actor)) < 2:
		if actor.aegisal_left < 2:
			return tr("애기살 2발 필요")
		return tr("넘어짐: 일어난 뒤에 쓸 수 있음") if actor.fallen else tr("고를 대상이나 칸이 없음")
	if action in ["second_wind", "potion"] and actor.hit_points == actor.get_max_hit_points():
		return tr("HP가 이미 최대")
	if action == "mana_potion" and not CombatActionRules.has_spell_slots(actor):
		return tr("마법사만 사용 가능")
	if action == "mana_potion" and actor.spell_slots >= CombatActionRules.SPELL_SLOTS:
		return tr("마법 슬롯이 이미 최대")
	if actor.fallen:
		return tr("넘어짐: 일어난 뒤에 쓸 수 있음")
	if not can_use(actor, action):
		if action == "vine_pull" and shortfall == CombatActionRules.Shortfall.NONE:
			if vine_pull_targets(actor).is_empty():
				if units.any(func(unit: CombatUnit) -> bool:
						return unit.hit_points > 0 and unit.is_push_immune() and CombatGrid.distance(actor.cell, unit.cell) == 2):
					return tr("보스는 끌려오지 않음")
				return tr("2칸 떨어진 곳에 끌려올 적이 없음")
			if vine_pull_open_cells(actor).is_empty():
				return tr("주변에 빈 칸이 없음")
		if action == "shove" and units.any(func(unit: CombatUnit) -> bool:
				return unit.hit_points > 0 and unit.is_push_immune() and grid.are_surrounding(actor.cell, unit.cell)):
			return tr("보스는 밀리지 않음")
		return tr("이동력이 없거나 이미 사용 중") if action == "disengage" else tr("고를 대상이나 칸이 없음")
	return ""


func move_to(actor: CombatUnit, destination: Vector2i) -> bool:
	if not can_move(actor, destination):
		return false
	status_clock.break_concentration(actor, "move")
	# 모래갑옷은 이동을 시작하면 사라진다.
	status_clock.break_stone_armor(actor)
	# 넘어진 유닛은 걷기 시도에 일어서기 비용을 먼저 낸다 (궁수 문서).
	if actor.fallen and not stand_up(actor):
		return false
	var ground_cells: Array[Vector2i] = []
	if not actor.is_ally:
		ground_cells = grounds.hazard_cells_for(actor)
	busy = true
	actor.moving_shot_ready = false
	changed.emit()
	# 장판을 피하는 우회는 남은 이동력까지 길어질 수 있어, 개미지옥이 이동력을 줄인 뒤에 경로를 정한다.
	_sink_in_antlion(actor)
	var path: Array[Vector2i] = grid.path_to(actor, destination, ground_cells)
	var moved: int = 0
	for index: int in range(path.size()):
		var step: Vector2i = path[index]
		if actor.hit_points <= 0 or is_over():
			break
		# 빗나간 괴력의 사내(강화)로 줄어든 이동력을 다 썼으면 다음 칸으로 떠나지 못하므로 기회 공격도 묻지 않는다.
		if moved > 0 and actor.movement_left == 0:
			break
		# 개미지옥 칸에서 시작한 이동은 출발 칸을 떠나기 직전에만 탈출을 굴린다. 걸어 들어온 칸에서는 굴리지 않는다.
		if index == 0 and not grounds.try_leave_antlion(actor):
			break
		# 기름 칸을 떠나기 직전에 미끌거림을 먼저 굴린다. 실패하면 이동이 취소되어 칸을 떠나지 않으므로 기회 공격도 없다.
		if not grounds.try_leave_oil(actor):
			break
		var origin: Vector2i = actor.cell
		if not actor.disengaged and not actor.stealthed:
			# 여럿이면 이니셔티브 순서로 하나씩 묻는다. 앞선 기회 공격으로 이동이 멈추면 남은 유닛은 묻지 않는다(#1025).
			for reactor: CombatUnit in initiative_order(units):
				if _can_opportunity(reactor, actor) and grid.leaves_reach(reactor, actor.cell, step):
					await _opportunity_attack(reactor, actor)
					if actor.hit_points <= 0 or actor.movement_left == 0 or is_over() or _dodged(actor, origin):
						break
		# 반격으로 마지막 적이 쓰러지면 전투가 끝나 더 걷지 않는다. 반사신경으로 회피했으면 회피 칸에서 멈춘다.
		if actor.hit_points <= 0 or actor.movement_left == 0 or is_over() or _dodged(actor, origin):
			break
		if movement_animation.is_valid():
			await movement_animation.call(actor, step)
		actor.spend_movement(1)
		actor.cell = step
		status_clock.clear_burn_in_water(actor)
		grounds.apply_to_unit(actor, true)
		resolution.pick_up(actor)
		moved += 1
		# 들어간 기름 칸에서 넘어졌으면 이동은 거기서 멈춘다.
		if actor.fallen:
			break
		# 마지막 칸의 알림은 _finish가 busy를 푼 뒤 한 번만 한다.
		if index < path.size() - 1:
			changed.emit()
	logged.emit(tr_n("%s 이동: %d칸, 남은 이동 %d", "%s 이동: %d칸, 남은 이동 %d", moved) % [actor.get_display_name(), moved, actor.movement_left])
	_finish()
	return true


func attack(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "attack"):
		return false
	busy = true
	actor.moving_shot_ready = false
	status_clock.break_stealth(actor)
	_pay(actor, "attack")
	changed.emit()
	await _perform_attack(actor, target, "attack")
	_arm_moving_shot(actor)
	_finish()
	return true


func arrow_barrage(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "arrow_barrage"):
		return false
	var shots: int = mini(actor.aegisal_left, loot.barrage_cap_for(actor))
	if shots < 2:
		return false
	var revision: int = resolution.revision
	busy = true
	actor.moving_shot_ready = false
	_pay(actor, "arrow_barrage")
	actor.aegisal_left -= shots
	logged.emit(tr("애기살 퍼붓기: %s → %s · %d발") % [actor.get_display_name(), target.get_display_name(), shots])
	if revision != resolution.revision:
		return true
	if not resolution.is_same_combat(actor, revision) or not resolution.is_same_combat(target, revision):
		_finish()
		return true
	if not is_over():
		status_clock.break_stealth(actor)
	if revision != resolution.revision:
		return true
	if not resolution.is_same_combat(actor, revision) or not resolution.is_same_combat(target, revision):
		_finish()
		return true
	if not is_over():
		changed.emit()
	var fired: int = 0
	for shot: int in range(shots):
		if revision != resolution.revision:
			return true
		if not resolution.is_same_combat(actor, revision) or not resolution.is_same_combat(target, revision):
			_finish()
			return true
		if actor.hit_points <= 0 or target.hit_points <= 0 or is_over():
			break
		var hit: bool = await _perform_attack(actor, target, "arrow_barrage")
		if revision != resolution.revision:
			return true
		if not resolution.is_same_combat(actor, revision) or not resolution.is_same_combat(target, revision):
			_finish()
			return true
		if (is_over() and not hit) or (not hit and (actor.hit_points <= 0 or target.hit_points <= 0)):
			break
		fired += 1
		if hit:
			logged.emit(tr("애기살 %d발째: 명중 · 피해 %d") % [fired, last_damage])
		else:
			logged.emit(tr("애기살 %d발째: 피해 없음") % fired)
	if revision != resolution.revision:
		return true
	if not (is_over() and fired == 0):
		logged.emit(tr("애기살 퍼붓기 종료: %d발 발사 · %d발 소모") % [fired, shots])
	if revision != resolution.revision:
		return true
	if resolution.is_same_combat(actor, revision):
		_arm_moving_shot(actor)
	_finish()
	return true


## 무빙샷: 행동으로 한 원거리 공격(지금은 기본 공격)을 마친 뒤, 이번 턴 첫 공격이면 도약할 수 있다 (궁수 문서).
func _arm_moving_shot(actor: CombatUnit) -> void:
	if (not is_instance_valid(actor) or actor.hit_points <= 0 or not CombatActionRules.belongs_to(actor, "moving_shot")
			or actor.moving_shot_spent):
		return
	actor.moving_shot_spent = true
	actor.moving_shot_ready = not is_over()


## 무빙샷으로 도약할 수 있는 칸: 주변 1칸의 막히지 않은 빈 바닥, 높이 차 1 이하.
func moving_shot_cells(actor: CombatUnit) -> Array[Vector2i]:
	if actor == null or not actor.moving_shot_ready or not status_clock.can_act(actor):
		return []
	return grid.empty_surrounding_cells(actor.cell)


## 이동력을 쓰지 않고 기회 공격 없이 1칸 도약한다. 착지는 물 칸·장판을 평소대로 처리한다.
func moving_shot(actor: CombatUnit, cell: Vector2i) -> bool:
	if cell not in moving_shot_cells(actor):
		return false
	busy = true
	actor.moving_shot_ready = false
	changed.emit()
	# 무빙샷 도약도 개미지옥·기름 칸을 떠날 때 굴린다. 실패하면 도약이 취소된다.
	if not grounds.try_leave_antlion(actor) or not grounds.try_leave_oil(actor):
		_finish()
		return true
	if jump_animation.is_valid():
		await jump_animation.call(actor, cell)
	resolution.land(actor, cell)
	logged.emit(tr("%s 무빙샷: 1칸 도약") % actor.get_display_name())
	_finish()
	return true


## 쐐기돌로 칠 수 있는 칸의 대상: 살아 있는 적 유닛(은신 제외)이나 환경 오브젝트(CombatGrid.Prop). 빈 칸과 아군은 null이다.
func keystone_target(actor: CombatUnit, cell: Vector2i) -> Object:
	var prop: CombatGrid.Prop = grid.prop_at(cell)
	if prop != null:
		return prop if prop.hit_points > 0 else null
	var unit: CombatUnit = grid.unit_at(cell)
	if unit != null and unit.hit_points > 0 and unit.is_ally != actor.is_ally and not unit.stealthed:
		return unit
	return null


## 쐐기돌(마법사 기본 공격, 행동): 칸을 겨눈 곡사. 유닛은 지능 명중굴림 대 AC, 피해는 max(1, ⌈지능 굴림값 ÷ 2⌉ + 피해 보정).
## 환경 오브젝트는 기본 공격과 같은 규칙이다.
## 엄폐를 보지 않고, 옆에 적이 있으면 원거리 불리(grid.attack_preview)다. 사거리가 1이 아니라 기회 공격은 없다.
func keystone(actor: CombatUnit, cell: Vector2i) -> bool:
	if (not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "keystone")
			or not can_aim(actor, "keystone", cell)):
		return false
	var target: Object = keystone_target(actor, cell)
	if target is CombatGrid.Prop:
		return await props.attack(actor, target as CombatGrid.Prop, prop_animation, "keystone")
	busy = true
	_pay(actor, "keystone")
	changed.emit()
	await _perform_attack(actor, target as CombatUnit, "keystone")
	_finish()
	return true


## 바위벽을 세울 수 있는 칸(마법사 문서 바위벽): 시전자 칸과 높이 차 1 이하이고 유닛·환경 오브젝트·장판이 없는 빈 땅(낭떠러지·물 아님).
## 사거리와 벽·맵 밖은 aim_cells가 먼저 거른다.
func can_place_wall(origin: Vector2i, cell: Vector2i) -> bool:
	return (grid.is_floor(cell) and not grid.is_blocked(cell) and grid.unit_at(cell) == null
		and not grid.is_water(cell) and absi(grid.height_at(cell) - grid.height_at(origin)) <= 1
		and not get_grounds().any(func(ground: CombatGrounds.Ground) -> bool: return ground.cell == cell))


## caster가 cell에 세운 바위벽. 없으면 null이다.
func own_wall_at(caster: CombatUnit, cell: Vector2i) -> CombatGrid.Prop:
	var prop: CombatGrid.Prop = grid.prop_at(cell)
	return prop if prop != null and prop.kind == "rock_wall" and prop.caster == caster else null


## 내 바위벽을 해제할 자원이 있는지. 따로 버튼이 없고 바위벽 스킬이 보조 행동으로 한다.
func can_dismiss_walls(actor: CombatUnit) -> bool:
	return CombatActionRules.belongs_to(actor, "rock_wall") and actor.bonus_action_left > 0


## 바위벽(마법사, 행동, 슬롯 0): 칸에 높이 2의 바위벽을 세운다. 한도를 넘으면 가장 오래된 벽이 사라진다.
## 이미 내 바위벽이 있는 칸에 쓰면 그 벽을 해제한다.
func rock_wall(actor: CombatUnit, cell: Vector2i) -> bool:
	if not status_clock.can_act(actor) or not can_aim(actor, "rock_wall", cell):
		return false
	var standing: CombatGrid.Prop = own_wall_at(actor, cell)
	if standing != null:
		return _dismiss_wall(actor, standing)
	_pay(actor, "rock_wall")
	gestured.emit(actor, cell, "rock_wall")
	actor.moving_shot_ready = false
	props.place_wall(actor, cell)
	logged.emit(tr("%s 바위벽: 세움") % actor.get_display_name())
	changed.emit()
	return true


## 바위벽 해제(보조 행동, 자기 턴): 내 바위벽 하나를 즉시 무너뜨린다. 사거리 제한이 없다.
func _dismiss_wall(actor: CombatUnit, wall: CombatGrid.Prop) -> bool:
	status_clock.break_concentration(actor, "rock_wall")
	actor.spend_resource(CombatUnit.TurnResource.BONUS_ACTION)
	gestured.emit(actor, wall.cell, "rock_wall")
	actor.moving_shot_ready = false
	props.remove(wall)
	logged.emit(tr("%s 바위벽: 해제") % actor.get_display_name())
	return true


## 바위벽 해제 미리보기: 벽이 사라지면 열리는 칸. paths는 살아 있는 유닛이 한 턴 이동력으로 새로 닿거나 더 짧게 닿는 칸,
## sights는 서로 반대편인 살아 있는 유닛 사이에서 엄폐(3차원 선분)가 풀리는 쌍의 두 유닛 칸이다.
func wall_openings(wall: CombatGrid.Prop) -> Dictionary:
	var openings: Dictionary = {"paths": [] as Array[Vector2i], "sights": [] as Array[Vector2i]}
	var index: int = grid.props.find(wall)
	if index < 0:
		return openings
	var living: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool: return unit.hit_points > 0)
	var before_paths: Array[Dictionary] = []
	var blocked_pairs: Array[Array] = []
	for unit: CombatUnit in living:
		before_paths.append(grid.reachable_cells(unit, unit.get_movement()))
		for other: CombatUnit in living:
			if other.is_ally != unit.is_ally and CombatCover.check_unit(grid, unit, other).blocked:
				blocked_pairs.append([unit, other])
	grid.props.remove_at(index)
	for unit_index: int in range(living.size()):
		var after: Dictionary[Vector2i, int] = grid.reachable_cells(living[unit_index], living[unit_index].get_movement())
		for cell: Vector2i in after:
			if after[cell] < before_paths[unit_index].get(cell, after[cell] + 1) and cell not in openings.paths:
				openings.paths.append(cell)
	for pair: Array in blocked_pairs:
		if not CombatCover.check_unit(grid, pair[0], pair[1]).blocked:
			for unit: CombatUnit in pair:
				if unit.cell not in openings.sights:
					openings.sights.append(unit.cell)
	grid.props.insert(index, wall)
	return openings


## 개미지옥과 모래폭풍(마법사, 행동): 3×3 장판을 깔고 집중을 시작한다. 집중이 끝나면 장판이 사라진다.
## 두 우물이 없으면 유지하던 집중이 끝나고, 있으면 함께 유지하며 마법 슬롯 1도 쓴다(CombatActionRules.pay).
func cast_sand(actor: CombatUnit, action: String, cell: Vector2i) -> bool:
	if (not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, action)
			or not can_aim(actor, action, cell)):
		return false
	_pay(actor, action)
	gestured.emit(actor, cell, action)
	# 장판이 남은 턴을 시전자의 집중에서 읽으므로 집중을 먼저 시작한다.
	status_clock.start_concentration(actor, action)
	grounds.place_sand(actor, cell, action)
	logged.emit(tr("%s 집중 시작: %s %d턴") % [actor.get_display_name(), CombatActionRules.NAMES[action],
		actor.concentration_left(action)])
	changed.emit()
	return true


## 집중 하나를 끝낸다(마법사 문서 「집중」). 자기 턴에 비용 없이 하고, 넘어져 있어도 된다.
func end_concentration(actor: CombatUnit, skill: String) -> bool:
	if not status_clock.can_move_now(actor) or skill not in actor.concentrations():
		return false
	status_clock.end_concentration(actor, skill)
	return true


## 집중을 1턴 늘리지 못하는 까닭. 늘릴 수 있으면 빈 글이다.
func extend_reason(actor: CombatUnit, skill: String) -> String:
	if not status_clock.can_move_now(actor) or skill not in actor.concentrations():
		return tr("이 캐릭터의 턴에만 쓸 수 있음")
	if skill not in CombatActionRules.EXTENDABLE_CONCENTRATIONS:
		return tr("늘릴 수 없음")
	if actor.concentration_left(skill) >= CombatActionRules.max_concentration_turns(skill):
		return tr("이번 턴에 이미 늘림")
	return tr("마법 슬롯을 모두 씀") if actor.spell_slots <= 0 else ""


## 집중을 1턴 늘린다(마법사 문서 「개미지옥」). 행동 없이 마법 슬롯 1만 쓰고, 다른 동작을 막는 집중 중에도 된다.
func extend_concentration(actor: CombatUnit, skill: String) -> bool:
	if not extend_reason(actor, skill).is_empty():
		return false
	actor.spell_slots -= 1
	actor.set(CombatActionRules.CONCENTRATION_COUNTERS[skill], actor.concentration_left(skill) + 1)
	logged.emit(tr("%s %s: 1턴 늘림 · 마법 슬롯 %d칸 남음") % [actor.get_display_name(), CombatActionRules.NAMES[skill], actor.spell_slots])
	changed.emit()
	return true


## 모래갑옷(마법사, 보조 행동, 전투마다 2회): 아군 한 명(본인 포함)의 AC를 대상이 이동하기 전까지 올린다.
func stone_armor(actor: CombatUnit, cell: Vector2i) -> bool:
	if (not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "stone_armor")
			or not can_aim(actor, "stone_armor", cell)):
		return false
	var target: CombatUnit = grid.unit_at(cell)
	_pay(actor, "stone_armor")
	gestured.emit(actor, cell, "stone_armor")
	target.stone_armor_bonus = CombatActionRules.stone_armor_bonus(actor)
	logged.emit(tr("%s 모래갑옷: %s AC +%d · %d회 남음") % [actor.get_display_name(), target.get_display_name(),
		target.stone_armor_bonus, actor.stone_armor_left])
	icon_feedback.emit(target, "stone_armor", "+%d" % target.stone_armor_bonus)
	changed.emit()
	return true


## 돌멩이 요정을 부를 칸으로 고를 수 없는 이유. 고를 수 있으면 빈 문자열이다(마법사 문서: 사거리 1~3의 빈 칸,
## 시전자 칸과 높이 차 1 이하, 새끼 거미와 같은 기준으로 낭떠러지·막힌 칸·환경 오브젝트 칸은 불가). 물 칸에도 부른다.
func stone_fairy_reason(actor: CombatUnit, cell: Vector2i, from_cell: Vector2i = Vector2i(-1, -1)) -> String:
	var origin: Vector2i = actor.cell if from_cell == Vector2i(-1, -1) else from_cell
	if living_stone_fairy(actor) != null:
		return tr("돌멩이 요정은 동시에 1마리")
	if (not grid.is_aimable(cell) or not CombatGrid.in_range(origin, cell, CombatActionRules.aim_range(actor, "stone_fairy"),
			CombatActionRules.aim_min_range("stone_fairy"))):
		return out_of_range_text(actor, "stone_fairy")
	if absi(grid.height_at(origin) - grid.height_at(cell)) > 1:
		return tr("높이가 2 이상 차이 남")
	if not grid.is_floor(cell) or grid.is_blocked(cell) or grid.unit_at(cell) != null:
		return tr("빈 칸이 아님")
	return ""


## 시전자 편에 살아 있는 돌멩이 요정. 없으면 null이다.
func living_stone_fairy(caster: CombatUnit) -> CombatUnit:
	for unit: CombatUnit in units:
		if unit.kind == CombatUnit.Kind.STONE_FAIRY and unit.is_summon() and unit.is_ally == caster.is_ally and unit.hit_points > 0:
			return unit
	return null


## 돌멩이 요정(마법사, 보조 행동·슬롯 0·전투마다 1회): 빈 칸에 소환수를 부른다. 소환수는 마법사 바로 뒤 순서의
## 같은 턴 묶음에 들어가고, 부른 라운드에도 바로 조종할 수 있다(개발 결정, #955). 이니셔티브는 굴리지 않는다.
func summon_stone_fairy(actor: CombatUnit, cell: Vector2i) -> bool:
	if (not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "stone_fairy")
			or not can_aim(actor, "stone_fairy", cell)):
		return false
	var fairy: CombatUnit = (preload("res://scenes/combat/unit.tscn") as PackedScene).instantiate() as CombatUnit
	fairy.kind = CombatUnit.Kind.STONE_FAIRY
	fairy.is_ally = actor.is_ally
	fairy.start_cell = cell
	fairy.cell = cell
	fairy.summoner = actor
	fairy.hit_points = fairy.get_max_hit_points()
	fairy.refill_turn_resources()
	if actor.get_parent() != null:
		actor.get_parent().add_child(fairy)
	units.append(fairy)
	if not turns.insert_after(fairy, actor):
		units.erase(fairy)
		fairy.free()
		return false
	_pay(actor, "stone_fairy")
	gestured.emit(actor, cell, "stone_fairy")
	logged.emit(tr("%s 돌멩이 요정: 소환") % actor.get_display_name())
	summoned.emit(fairy)
	changed.emit()
	return true


## 바위 썰매(마법사, 행동·마법 슬롯 1): 아군 한 명(본인 포함)을 목적지까지 옮긴다. 마법사 문서대로 이동이 아니라서
## 대상의 이동력을 쓰지 않고, 기회 공격·개미지옥과 기름의 이탈 판정을 건너뛰고, 옮겨지는 것으로는 모래갑옷과 집중이 끝나지 않는다.
## 지나는 칸의 장판·아이템은 건드리지 않고, 도착한 칸에서만 물·불·독안개·떨어진 아이템을 처리한다.
func rock_sled(actor: CombatUnit, cell: Vector2i, destination: Vector2i) -> bool:
	if (not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "rock_sled")
			or not can_aim(actor, "rock_sled", cell)):
		return false
	var target: CombatUnit = actor if cell == actor.cell else grid.unit_at(cell)
	if target == null or destination not in rock_sled_destinations(target):
		return false
	var path: Array[Vector2i] = grid.path_to(target, destination)
	if path.is_empty() or path.size() > CombatActionRules.ROCK_SLED_DISTANCE:
		return false
	# 알림을 받는 쪽이 전투를 다시 시작할 수 있으므로 알림보다 먼저 전투 세대를 잡고, 알림·연출·착지 처리 뒤마다 확인한다.
	var revision: int = resolution.revision
	busy = true
	actor.moving_shot_ready = false
	_pay(actor, "rock_sled")
	changed.emit()
	if not resolution.is_same_combat(target, revision):
		return true
	logged.emit(tr("%s 바위 썰매: %s 이동 · 마법 슬롯 %d칸 남음") % [
		actor.get_display_name(), target.get_display_name(), actor.spell_slots])
	for step: Vector2i in path:
		if not resolution.is_same_combat(target, revision):
			return true
		if movement_animation.is_valid():
			await movement_animation.call(target, step)
		if not resolution.is_same_combat(target, revision):
			return true
		target.cell = step
	# 땅을 띄워 옮기므로 도착한 기름 칸에서도 미끌거림을 굴리지 않는다. 불·독안개와 물, 떨어진 아이템은 걸어 들어온 것처럼 처리한다.
	status_clock.clear_burn_in_water(target)
	grounds.apply_to_unit(target, true, false)
	if not resolution.is_same_combat(target, revision):
		return true
	resolution.pick_up(target)
	if not resolution.is_same_combat(target, revision):
		return true
	_finish()
	return true


## 장난스러운 화살(궁수, 행동, 무제한): 칸을 겨눈다. d6 눈이 피해와 속성(CombatActionRules.trick_attribute)을 정한다.
## 칸에 유닛이 있으면(아군 포함) 민첩 명중굴림을 하고, 속성은 명중과 무관하게 칸에 닿는다. 유닛 효과(피해·화상·화상 제거)는 명중해야 한다.
func trick_arrow(actor: CombatUnit, cell: Vector2i) -> bool:
	if not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "trick_arrow") or not can_aim(actor, "trick_arrow", cell):
		return false
	busy = true
	actor.moving_shot_ready = false
	status_clock.break_stealth(actor)
	_pay(actor, "trick_arrow")
	changed.emit()
	var revision: int = resolution.revision
	# 속성을 정하는 주사위라 능력치와 상관없고, 면(4-11)도 1~6을 그대로 쓴다.
	var sides: int = CombatActionRules.TRICK_ARROW_SIDES
	var face: int = dice.roll(sides)
	var attribute: String = CombatActionRules.trick_attribute(actor, face)
	var arrow_name: String = CombatActionRules.name_of("trick_arrow", actor)
	logged.emit("%s %s: d%d = %d · %s" % [actor.get_display_name(), arrow_name, sides, face,
		{"": tr("삐끗"), "water": tr("물"), "fire": tr("화염")}[attribute]])
	var target: CombatUnit = grid.unit_at(cell)
	if target != null and target.hit_points <= 0:
		target = null
	performing_action = "trick_arrow"
	if target != null and attack_animation.is_valid():
		await attack_animation.call(actor, target)
	elif target == null and cell_attack_animation.is_valid():
		await cell_attack_animation.call(actor, cell)
	if revision != resolution.revision:
		return true
	if is_over():
		_finish()
		return true
	var hit: bool = false
	if target != null and target.hit_points > 0:
		hit = await _roll_hit(actor, target, "trick_arrow")
		if revision != resolution.revision:
			return true
		if is_over():
			_finish()
			return true
	# 속성은 명중과 무관하게 먼저 칸에 닿는다. 그다음 유닛 효과를 적용한다.
	if not attribute.is_empty():
		touch_attribute(cell, attribute, actor)
	if hit and is_instance_valid(target) and target.hit_points > 0:
		var bonus: int = CombatActionRules.damage_bonus(actor, "trick_arrow")
		last_damage_rolls = [face]
		last_damage = face + bonus
		resolution.damage(target, last_damage, false, CombatResolution.cause_text(actor, "trick_arrow"))
		logged.emit(CombatResolution.damage_text(target, last_damage, "%s · d%d %d%s" % [arrow_name, sides, face,
			"" if bonus == 0 else " + %d" % bonus]))
		feedback.emit(target, str(last_damage))
		struck.emit(actor, target, target.cell, true)
		if revision == resolution.revision and target.hit_points > 0:
			if attribute == "fire":
				apply_status(actor, target, "burn")
			elif attribute == "water":
				target.clear_burn()
				changed.emit()
	if revision != resolution.revision:
		return true
	_arm_moving_shot(actor)
	_finish()
	return true


## 폭죽 화살(궁수, 행동): 반경 1의 칸에 화염이 닿아 점화하고, 영역 안의 모든 유닛(아군·자신 포함)이 민첩 내성굴림을 한다.
## 피해는 솜씨 주사위 두 눈의 합에 장비의 솜씨 가감을 한 번 더한다. 내성에 성공하면 절반이다. 화상은 주지 않는다.
func firework_arrow(actor: CombatUnit, cell: Vector2i) -> bool:
	if (not status_clock.can_act(actor) or not CombatActionRules.is_ready(actor, "firework_arrow")
			or not can_aim(actor, "firework_arrow", cell)):
		return false
	var area: Array[Vector2i] = aim_area(actor, "firework_arrow", cell)
	if area.is_empty():
		return false
	var targets: Array[CombatUnit] = []
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.cell in area:
			targets.append(unit)
	var dc: int = CombatActionRules.save_dc(actor, "firework_arrow")
	busy = true
	actor.moving_shot_ready = false
	status_clock.break_stealth(actor)
	_pay(actor, "firework_arrow")
	logged.emit(tr_n("%s 폭죽 화살: 대상 %d명 · 내성 %d 이상", "%s 폭죽 화살: 대상 %d명 · 내성 %d 이상", targets.size()) % [
		actor.get_display_name(), targets.size(), dc])
	changed.emit()
	var revision: int = resolution.revision
	performing_action = "firework_arrow"
	if cell_attack_animation.is_valid():
		await cell_attack_animation.call(actor, cell)
	if revision != resolution.revision:
		return true
	if is_over():
		_finish()
		return true
	exploded.emit(area)
	acted.emit(actor, "firework_arrow")
	if revision != resolution.revision:
		return true
	for area_cell: Vector2i in area:
		if revision != resolution.revision or is_over():
			break
		touch_attribute(area_cell, "fire", actor)
	targets = targets.filter(func(target: CombatUnit) -> bool: return target.hit_points > 0 and target.cell in area)
	last_attack = null
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = await resolution.save_together(targets, "firework_arrow", dc)
	for target: CombatUnit in saves:
		if revision != resolution.revision or is_over():
			break
		if target.hit_points > 0:
			_firework_hit(actor, target, saves[target].success)
	if revision != resolution.revision:
		return true
	_arm_moving_shot(actor)
	_finish()
	return true


## 폭죽 화살 대상 하나의 피해 = max(1, 솜씨 주사위 두 눈의 합 + 장비의 솜씨 가감).
## 장비의 피해 보정은 더하지 않는다. 내성에 성공하면 절반(내림, 최소 1)이고, 전투의 함성(강화)의 피해는 그 뒤에 더한다.
func _firework_hit(actor: CombatUnit, target: CombatUnit, saved: bool) -> void:
	last_damage_rolls.clear()
	var ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, "firework_arrow")
	var sides: int = actor.get_ability_sides(ability)
	for _roll: int in 2:
		last_damage_rolls.append(CombatChecks.damage_roll(sides, dice, 0, actor.get_absolute_faces(ability)))
	var modifier: int = actor.get_ability_modifier(ability)
	var bonus: int = CombatActionRules.damage_bonus(actor, "firework_arrow")
	var total: int = maxi(1, int(last_damage_rolls[0]) + int(last_damage_rolls[1]) + modifier)
	last_damage = (CombatChecks.halve_damage(total) if saved else total) + bonus
	resolution.damage(target, last_damage, false, CombatResolution.cause_text(actor, "firework_arrow"))
	var note: String = CombatActionRules.NAMES["firework_arrow"] + (" · " + tr("내성 성공으로 절반") if saved else "")
	var formula: String = CombatResolution.dice_text("%s d%d" % [CombatUnit.ability_name(ability), sides], last_damage_rolls,
		modifier + (0 if saved else bonus))
	if saved and bonus != 0:
		formula += " → %d + %d" % [last_damage - bonus, bonus]
	logged.emit(CombatResolution.damage_text(target, last_damage, "%s · %s" % [note, formula]))
	feedback.emit(target, str(last_damage))
	struck.emit(actor, target, target.cell, true)


## 활 후려치기: 보조 행동으로 주변의 적을 솜씨 명중굴림·피해. 명중하고 대상이 살아 있으면 bash_distance칸까지 밀친다(내성 없음).
## 밀려날 칸이 막혔거나 보스면 피해만 준다. 밀침은 칸마다 강철 돌진과 같은 착지(낙하·낭떠러지·장판)다. 절대성공이면 밀린 뒤 넘어지고, 보스는 넘어지지 않는다.
func bow_bash(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "bow_bash"):
		return false
	busy = true
	actor.moving_shot_ready = false
	status_clock.break_stealth(actor)
	_pay(actor, "bow_bash")
	changed.emit()
	var revision: int = resolution.revision
	var landed: bool = await _perform_attack(actor, target, "bow_bash")
	if revision != resolution.revision:
		return true
	if landed and not is_over() and target.hit_points > 0:
		var knocks_down: bool = last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS and not target.is_boss()
		var path: Array[Vector2i] = grid.push_path(target, target.cell - actor.cell, CombatActionRules.bash_distance(actor))
		var pushed: int = 0
		for step: Vector2i in path:
			pushed += 1
			resolution.land(target, step)
			if not resolution.is_same_combat(target, revision) or target.hit_points <= 0 or is_over():
				break
		if revision != resolution.revision:
			return true
		if not resolution.is_same_combat(target, revision):
			_finish()
			return true
		if not path.is_empty():
			logged.emit(tr("%s 활 후려치기: %s %d칸 밀침") % [actor.get_display_name(), target.get_display_name(), pushed])
		else:
			logged.emit((tr("%s 활 후려치기: 보스는 밀리지 않아 피해만") if target.is_push_immune()
				else tr("%s 활 후려치기: 밀려날 칸이 막혀 피해만")) % actor.get_display_name())
		if revision != resolution.revision:
			return true
		if knocks_down and target.hit_points > 0 and not target.fallen and not is_over():
			status_clock.apply_fallen(target)
	_finish()
	return true


func spin(actor: CombatUnit) -> bool:
	if not can_use(actor, "spin"):
		return false
	var targets: Array[CombatUnit] = grid.opponents_in_area(actor, 1)
	# DC는 시전 때 한 번 정하고 모든 대상의 내성굴림에 쓴다 (동작 유형 기획서 4-2).
	var dc: int = CombatActionRules.save_dc(actor, "spin")
	busy = true
	_pay(actor, "spin")
	logged.emit(tr_n("%s 회전회오리: 대상 %d명 · 내성 %d 이상", "%s 회전회오리: 대상 %d명 · 내성 %d 이상", targets.size()) % [
		actor.get_display_name(), targets.size(), dc])
	changed.emit()
	var revision: int = resolution.revision
	# 한 번 돌며 모두를 친다. 몸은 첫 대상 쪽으로 휘두른다.
	if attack_animation.is_valid():
		await attack_animation.call(actor, targets[0])
	if revision != resolution.revision:
		return true
	last_attack = null
	if actor.hit_points > 0 and not is_over():
		var area: Array[Vector2i] = grid.area_cells(actor.cell, 1)
		targets = targets.filter(func(target: CombatUnit) -> bool: return target.hit_points > 0 and target.cell in area)
		var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = await resolution.save_together(targets, "spin", dc)
		for target: CombatUnit in saves:
			if revision != resolution.revision or actor.hit_points <= 0 or is_over():
				break
			if target.hit_points > 0:
				resolution.deal_damage(actor, target, "spin", saves[target].success)
	if revision != resolution.revision:
		return true
	_finish()
	return true


## 지금 살아 있는 적 새끼 거미 수. 엄마 거미의 새끼 낳기 상한(CombatActionRules.MAX_SPIDERLINGS)이 쓴다.
func living_spiderling_count() -> int:
	var count: int = 0
	for unit: CombatUnit in units:
		if not unit.is_ally and unit.kind == CombatUnit.Kind.SPIDERLING and unit.hit_points > 0:
			count += 1
	return count


func spawn_spiderling(actor: CombatUnit) -> bool:
	if not can_use(actor, "spawn"):
		return false
	var cells: Array[Vector2i] = grid.empty_bordering_cells(actor.cell)
	var child: CombatUnit = (preload("res://scenes/combat/unit.tscn") as PackedScene).instantiate() as CombatUnit
	child.kind = CombatUnit.Kind.SPIDERLING
	child.is_ally = false
	child.start_cell = cells[dice.roll(cells.size()) - 1]
	child.cell = child.start_cell
	child.hit_points = child.get_max_hit_points()
	busy = true
	if actor.get_parent() != null:
		actor.get_parent().add_child(child)
	units.append(child)
	if not turns.insert_before(child, actor):
		units.erase(child)
		child.free()
		busy = false
		return false
	# 새끼는 쓰러진 자리와 엄마 사이에 들어오므로 그 자리 바로 뒤가 된다.
	status_clock.reassign_anchor(actor, child)
	_pay(actor, "spawn")
	gestured.emit(actor, child.cell, "spawn")
	logged.emit(tr("%s: %s 1마리 소환") % [actor.get_display_name(), child.get_display_name()])
	_finish()
	return true


func use_self(actor: CombatUnit, action: String) -> bool:
	if action == "vine_pull" or not can_use(actor, action) or action not in CombatActionRules.SELF_TARGET:
		return false
	actor.moving_shot_ready = false
	_pay(actor, action)
	match action:
		"second_wind":
			resolution.heal(actor, dice.roll(10) + 1, tr("숨 고르기"))
		"holy_veil":
			status_clock.apply_holy_veil(actor)
		"battle_cry":
			status_clock.apply_battle_cry(actor)
		"stealth":
			actor.stealthed = true
			logged.emit(tr("%s 은신") % actor.get_display_name())
			resolution.status_applied.emit(actor, "stealth")
		"aegisal":
			# 상한 없이 누적한다(궁수 문서). 기본 공격마다 1발을 쓴다.
			actor.aegisal_left += CombatActionRules.aegisal_shots(actor)
			logged.emit(tr("%s 애기살 급조: 애기살 %d발") % [actor.get_display_name(), actor.aegisal_left])
			icon_feedback.emit(actor, "aegisal", str(actor.aegisal_left))
		"disengage":
			actor.disengaged = true
			logged.emit(tr("%s 물러서며 쏘기: 이번 턴 기회 공격 면제") % actor.get_display_name())
		"potion":
			resolution.heal(actor, CombatActionRules.potion_heal(actor), tr("물약"))
		"mana_potion":
			actor.spell_slots += 1
			logged.emit(tr("%s 마나 물약: 마법 슬롯 %d/%d") % [actor.get_display_name(), actor.spell_slots, CombatActionRules.SPELL_SLOTS])
			icon_feedback.emit(actor, CombatActionRules.ITEM_ICON_PATH % action, "+1")
	self_used.emit(actor, action)
	changed.emit()
	return true


## 효시의 대상: 겨눈 방향의 띠 안에서 엄폐에 가려지지 않은 살아 있는 적. 전투 유닛 목록 순서다 (궁수 문서).
func whistle_targets(actor: CombatUnit, facing: Vector2i) -> Array[CombatUnit]:
	return whistle_band_enemies(actor, facing).filter(func(unit: CombatUnit) -> bool:
		return not cover_for_unit(actor, unit, "whistle").blocked)


## 엄폐를 보지 않은, 띠 안의 살아 있는 적 전부.
func whistle_band_enemies(actor: CombatUnit, facing: Vector2i) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	var band: Array[Vector2i] = grid.band_cells(actor.cell, facing)
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.is_ally != actor.is_ally and unit.cell in band:
			targets.append(unit)
	return targets


## 방향은 궁수 칸을 뺀 맵 안의 아무 칸으로 정한다(임의 각도). 띠 안에 적이 없어도 고를 수 있다 (휩쓸기·폭죽 화살과 같음, 개발 결정 #500).
func can_whistle(actor: CombatUnit, facing: Vector2i) -> bool:
	return (status_clock.can_act(actor) and CombatActionRules.is_ready(actor, "whistle")
		and actor.cell != facing and grid.is_inside(facing))


## 효시(궁수, 행동): 겨눈 방향의 띠 안에서 가려지지 않은 적이 의지 내성굴림을 한다. 실패하면 산만함 2턴을 받는다. 피해는 없다.
## DC는 시전자의 솜씨로 계산한다.
## 대상은 시전 때 정하고 모두 한 번에 굴린다. 무빙샷은 켜지 않는다.
func whistle(actor: CombatUnit, facing: Vector2i) -> bool:
	if not can_whistle(actor, facing):
		return false
	var targets: Array[CombatUnit] = whistle_targets(actor, facing)
	var dc: int = CombatActionRules.save_dc(actor, "whistle")
	busy = true
	actor.moving_shot_ready = false
	_pay(actor, "whistle")
	var revision: int = resolution.revision
	gestured.emit(actor, facing, "whistle")
	acted.emit(actor, "whistle")
	logged.emit(tr_n("%s 효시: %s 방향 · 대상 %d명 · 내성 %d 이상", "%s 효시: %s 방향 · 대상 %d명 · 내성 %d 이상", targets.size()) % [
		actor.get_display_name(), CombatGrid.direction_name(facing - actor.cell), targets.size(), dc])
	changed.emit()
	last_attack = null
	last_damage = 0
	last_damage_rolls.clear()
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = await resolution.save_together(targets, "whistle", dc)
	for target: CombatUnit in saves:
		if revision != resolution.revision or is_over():
			break
		if target.hit_points <= 0:
			continue
		if saves[target].success:
			logged.emit(tr("%s: 저항") % target.get_display_name())
			continue
		status_clock.apply_distraction(actor, target)
	if revision != resolution.revision:
		return true
	_finish()
	return true


## 지각 해일에 맞은 유닛 하나가 밀리는 길. 밀리지 않으면 path가 비어 있다.
class WavePush extends RefCounted:
	var unit: CombatUnit
	var path: Array[Vector2i] = []
	## 막혀서 2칸을 다 가지 못했는지. 낭떠러지로 떨어지거나 밀리지 않는 보스는 아니다.
	var collided: bool = false
	## 모두 밀린 뒤의 자리에서 내성굴림에 더하는 팔랑크스 값.
	var save_bonus: int = 0


## 방향은 마법사 칸을 뺀 맵 안의 아무 칸으로 정하고 가장 가까운 상하좌우로 맞춘다. 맞을 유닛이 없어도 쓸 수 있다(휩쓸기·효시와 같음).
func can_crust_wave(actor: CombatUnit, facing: Vector2i) -> bool:
	return (status_clock.can_act(actor) and CombatActionRules.is_ready(actor, "crust_wave")
		and actor.cell != facing and grid.is_inside(facing))


## 지각 해일이 맞는 유닛. 마법사에게 가까운 순서이고 편을 가리지 않는다.
func crust_wave_targets(actor: CombatUnit, facing: Vector2i) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	for cell: Vector2i in grid.crust_wave_cells(actor.cell, CombatGrid.straight_direction(actor.cell, facing)):
		var unit: CombatUnit = grid.unit_at(cell)
		if unit != null:
			targets.append(unit)
	return targets


## 아무도 피해로 쓰러지지 않을 때 유닛마다 밀리는 길. 먼 쪽부터 밀린다.
func crust_wave_pushes(actor: CombatUnit, facing: Vector2i) -> Array[WavePush]:
	var pushes: Array[WavePush] = []
	var moved: Dictionary[CombatUnit, Vector2i] = {}
	var targets: Array[CombatUnit] = crust_wave_targets(actor, facing)
	targets.reverse()
	for unit: CombatUnit in targets:
		var push: WavePush = _wave_push(unit, CombatGrid.straight_direction(actor.cell, facing), moved)
		if not push.path.is_empty():
			moved[unit] = push.path[-1]
		pushes.append(push)
	for push: WavePush in pushes:
		push.save_bonus = grid.phalanx_save_bonus(push.unit, moved)
	return pushes


func _wave_push(unit: CombatUnit, direction: Vector2i, moved: Dictionary[CombatUnit, Vector2i] = {}) -> WavePush:
	var push: WavePush = WavePush.new()
	push.unit = unit
	push.path = grid.push_path(unit, direction, CombatActionRules.CRUST_WAVE_PUSH, moved)
	push.collided = (not unit.is_push_immune() and push.path.size() < CombatActionRules.CRUST_WAVE_PUSH
		and (push.path.is_empty() or not grid.pits.has(push.path[-1])))
	return push


## 지각 해일(마법사, 행동, 전투마다 1): 상하좌우 한 줄 3칸의 모두가 피해를 받고, 먼 쪽부터 최대 2칸 밀린다.
## 막혀서 2칸을 다 가지 못한 유닛은 민첩 내성굴림에 실패하면 1턴 기절한다. DC는 솜씨, 피해는 대상마다 따로 굴린 지능이다.
## 보스는 피해만 받고, 뒤의 유닛에게는 벽이 된다.
func crust_wave(actor: CombatUnit, facing: Vector2i) -> bool:
	if not can_crust_wave(actor, facing):
		return false
	var direction: Vector2i = CombatGrid.straight_direction(actor.cell, facing)
	var cells: Array[Vector2i] = grid.crust_wave_cells(actor.cell, direction)
	var targets: Array[CombatUnit] = crust_wave_targets(actor, facing)
	var dc: int = CombatActionRules.save_dc(actor, "crust_wave")
	busy = true
	_pay(actor, "crust_wave")
	var revision: int = resolution.revision
	gestured.emit(actor, actor.cell + direction, "crust_wave")
	acted.emit(actor, "crust_wave")
	logged.emit(tr_n("%s 지각 해일: %s 방향 · 대상 %d명 · 내성 %d 이상", "%s 지각 해일: %s 방향 · 대상 %d명 · 내성 %d 이상", targets.size()) % [
		actor.get_display_name(), CombatGrid.direction_name(direction), targets.size(), dc])
	changed.emit()
	last_attack = null
	if wave_animation.is_valid():
		await wave_animation.call(actor, cells)
	for target: CombatUnit in targets:
		if revision != resolution.revision or is_over():
			break
		resolution.deal_damage(actor, target, "crust_wave", false)
	if revision != resolution.revision:
		return true
	var collided: Array[CombatUnit] = []
	for index: int in range(targets.size() - 1, -1, -1):
		var target: CombatUnit = targets[index]
		if is_over():
			break
		if target.hit_points <= 0:
			continue
		var push: WavePush = _wave_push(target, direction)
		for cell: Vector2i in push.path:
			resolution.land(target, cell)
			if revision != resolution.revision:
				return true
			if target.hit_points <= 0 or is_over():
				break
		if push.collided and target.hit_points > 0:
			collided.push_front(target)
	changed.emit()
	if revision != resolution.revision:
		return true
	if not collided.is_empty() and not is_over():
		var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = await resolution.save_together(collided, "crust_wave", dc)
		for target: CombatUnit in saves:
			if revision != resolution.revision or is_over():
				break
			if target.hit_points <= 0:
				continue
			var stunned: bool = not saves[target].success and status_clock.apply_status(actor, target, "stun")
			logged.emit((tr("%s: 기절") if stunned else tr("%s: 저항")) % target.get_display_name())
	if revision != resolution.revision:
		return true
	_finish()
	return true


## 휩쓸기: 행동을 써서 facing을 정면으로 둔 반달 5칸(강화하면 주변 8칸)의 적을 벤다. 명중굴림은 한 번이고 모두의 AC와 견준다.
## 피해는 맞은 적마다 따로 굴려 한꺼번에 준다. 절대성공이면 거리가 두 배로 늘고, 늘어난 칸의 적은 AC와 관계없이 맞는다.
## 처음 닿는 칸에 적이 없으면 굴리지 않고 허공을 벤다.
func sweep(actor: CombatUnit, facing: Vector2i) -> bool:
	if not status_clock.can_act(actor) or not can_sweep(actor, facing):
		return false
	var targets: Array[CombatUnit] = sweep_targets(actor, facing)
	var revision: int = resolution.revision
	busy = true
	_pay(actor, "sweep")
	logged.emit(tr_n("%s 휩쓸기: 대상 %d명", "%s 휩쓸기: 대상 %d명", targets.size()) % [actor.get_display_name(), targets.size()])
	changed.emit()
	if targets.is_empty():
		swept.emit(actor, facing, actor.has_upgrade("sweep"), false)
	else:
		await _sweep_all(actor, facing, targets)
		if revision != resolution.revision:
			return true
	_finish()
	return true


func _sweep_all(actor: CombatUnit, facing: Vector2i, targets: Array[CombatUnit]) -> void:
	var revision: int = resolution.revision
	performing_action = "sweep"
	if attack_animation.is_valid():
		# 몸은 고른 방향에 가장 가까운 적 쪽으로 돌린다.
		var ahead: Array[CombatUnit] = targets.duplicate()
		ahead.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
			return a.cell.distance_squared_to(facing) < b.cell.distance_squared_to(facing))
		await attack_animation.call(actor, ahead[0])
	targets = targets.filter(func(target: CombatUnit) -> bool: return target.hit_points > 0)
	if revision != resolution.revision or actor.hit_points <= 0 or targets.is_empty() or is_over():
		return
	last_damage = 0
	last_damage_rolls.clear()
	last_save = null
	var ability: CombatUnit.Ability = CombatActionRules.hit_ability(actor, "sweep")
	var previews: Dictionary[CombatUnit, CombatChecks.AttackPreview] = {}
	var armor_classes: Array[int] = []
	var modes: Array[CombatChecks.RollMode] = []
	for target: CombatUnit in targets:
		previews[target] = sweep_preview(actor, target)
		armor_classes.append(previews[target].armor_class)
		modes.append(previews[target].mode)
	var rolls: Array[CombatChecks.RollResult] = CombatChecks.shared_hit_rolls(actor.get_ability_sides(ability), actor.get_hit_bonus(),
		armor_classes, modes, dice, actor.get_ability_modifier(ability), actor.get_absolute_faces(ability))
	var absolute: int = rolls.find_custom(func(roll: CombatChecks.RollResult) -> bool: return roll.face == CombatChecks.Face.ABSOLUTE_SUCCESS)
	swept.emit(actor, facing, actor.has_upgrade("sweep"), absolute >= 0)
	await resolution.show_roll(CombatDiceRoll.shared_hit(actor, actor.get_ability_sides(ability), rolls, armor_classes, ability))
	if revision != resolution.revision or actor.hit_points <= 0 or is_over():
		return
	if absolute >= 0:
		for target: CombatUnit in sweep_targets(actor, facing, true):
			if target not in targets:
				targets.append(target)
				rolls.append(rolls[absolute])
				previews[target] = sweep_preview(actor, target)
		critical_hit.emit(targets[absolute])
	for index: int in range(targets.size()):
		var target: CombatUnit = targets[index]
		last_attack = rolls[index]
		logged.emit(tr("%s → %s: %s · %s (필요 AC %d)") % [CombatActionRules.NAMES["sweep"], target.get_display_name(), _hit_outcome(last_attack),
			CombatResolution.check_text(actor, ability, last_attack, previews[target].factors), previews[target].armor_class])
		if revision != resolution.revision or is_over():
			return
	for index: int in range(targets.size()):
		var target: CombatUnit = targets[index]
		if revision != resolution.revision or is_over():
			return
		if target.hit_points <= 0:
			continue
		last_attack = rolls[index]
		if not last_attack.success:
			struck.emit(actor, target, target.cell, false)
			feedback.emit(target, tr("빗나감"))
			continue
		resolution.deal_damage(actor, target, "sweep", false)
		if revision == resolution.revision:
			status_clock.record_honor_recovery_hit(actor, "sweep")


## 십자 베기: 행동과 보조 행동을 모두 써서 한 번 명중굴림하고, 맞으면 피해를 두 번 준다. 첫 타격으로 쓰러지면 둘째는 취소한다.
## 이 스킬로 쓰러뜨리면 강화는 보조 행동을, 절대성공은 행동을 돌려준다.
func cross_slash(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "cross_slash"):
		return false
	busy = true
	_pay(actor, "cross_slash")
	logged.emit(tr("%s 십자 베기: %s") % [actor.get_display_name(), target.get_display_name()])
	changed.emit()
	var revision: int = resolution.revision
	if await _perform_attack(actor, target, "cross_slash") and revision == resolution.revision:
		var absolute: bool = last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS
		if target.hit_points <= 0:
			logged.emit(tr("십자 베기: 대상이 쓰러져 둘째 타격 취소"))
		elif actor.hit_points > 0 and not is_over():
			# 둘째 타격은 굴리지 않고 바로 이어 벤다.
			if attack_animation.is_valid():
				await (counter_animation if counter_animation.is_valid() else attack_animation).call(actor, target)
			if _can_continue_attack(actor, target, revision):
				resolution.deal_damage(actor, target, "cross_slash", false)
				if resolution.is_same_combat(actor, revision):
					status_clock.record_honor_recovery_hit(actor, "cross_slash")
		if revision == resolution.revision and target.hit_points <= 0:
			_refund_cross_slash(actor, absolute)
	if revision != resolution.revision:
		return true
	_finish()
	return true


func _refund_cross_slash(actor: CombatUnit, absolute: bool) -> void:
	if actor.hit_points <= 0 or is_over():
		return
	var refunds: PackedStringArray = []
	if absolute:
		actor.action_left += 1
		refunds.append(tr("행동 +1"))
		icon_feedback.emit(actor, "action", "+1")
	if actor.has_upgrade("cross_slash"):
		actor.bonus_action_left += 1
		refunds.append(tr("보조 행동 +1"))
		icon_feedback.emit(actor, "bonus_action", "+1")
	if refunds.is_empty():
		return
	logged.emit(tr("%s 십자 베기로 처치: %s") % [actor.get_display_name(), ", ".join(refunds)])


## 명중굴림의 결과를 로그에 적는 말.
func _hit_outcome(roll: CombatChecks.RollResult) -> String:
	match roll.face:
		CombatChecks.Face.ABSOLUTE_SUCCESS:
			return tr("명중(절대성공)")
		CombatChecks.Face.ABSOLUTE_FAILURE:
			return tr("빗나감(절대실패)")
	return tr("명중") if roll.success else tr("빗나감")


## 강철 돌진: 보조 행동과 이동력 1을 써서 주변의 적을 공격한다. 명중하면 피해 뒤 1칸 밀고 빈 칸으로 1칸 전진한다.
## 피해로 쓰러지면 밀침 없이 대상이 있던 칸으로 전진한다. 밀려날 칸이 벽 모서리에 막혔거나 맵 밖·장벽·나무 상자·바위·유닛·더 높은 칸이거나 보스면
## 피해만 준다. 전진은 기회 공격을 받지 않는다. 강화하면 맞은 대상이 1턴 기절한다(보스 제외).
func steel_charge(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "steel_charge"):
		return false
	busy = true
	_pay(actor, "steel_charge")
	changed.emit()
	var origin: Vector2i = target.cell
	if await _perform_attack(actor, target, "steel_charge") and not is_over():
		if target.hit_points <= 0:
			if actor.hit_points > 0 and grid.unit_at(origin) == null:
				resolution.land(actor, origin)
				status_clock.break_stone_armor(actor)
				logged.emit(tr("%s 강철 돌진: 쓰러진 대상의 칸으로 전진") % actor.get_display_name())
		elif grid.can_shove(actor, target):
			resolution.land(target, grid.push_destination(actor.cell, origin))
			if actor.hit_points > 0 and not is_over() and grid.unit_at(origin) == null:
				# 모래갑옷 해제 로그는 착지 뒤에 낸다. 로그 관찰자가 전투를 바꿔도 이전 전투의 칸으로 옮기지 않는다.
				resolution.land(actor, origin)
				status_clock.break_stone_armor(actor)
			logged.emit(tr("%s 강철 돌진: 밀치고 전진") % actor.get_display_name())
		else:
			logged.emit((tr("%s 강철 돌진: 보스는 밀리지 않아 피해만") if target.is_push_immune()
				else tr("%s 강철 돌진: 밀려날 칸이 막혀 피해만")) % actor.get_display_name())
		if (actor.has_upgrade("steel_charge") and target.hit_points > 0 and not is_over()
				and status_clock.apply_status(actor, target, "stun", CombatStatusClock.POISON_DC, true)):
			logged.emit(tr("%s: 기절") % target.get_display_name())
	_finish()
	return true


## 고사리 갑주의 덩굴 끌기 영향 칸: 전사 중심 거리 2 이하의 모든 바닥(시야·중간 칸·높이 불문).
func vine_pull_area_cells(actor: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if actor == null:
		return cells
	for y: int in range(maxi(0, actor.cell.y - 2), mini(grid.map_size.y, actor.cell.y + 3)):
		for x: int in range(maxi(0, actor.cell.x - 2), mini(grid.map_size.x, actor.cell.x + 3)):
			var cell: Vector2i = Vector2i(x, y)
			if CombatGrid.distance(actor.cell, cell) <= 2 and grid.is_floor(cell):
				cells.append(cell)
	return cells


## 덩굴 끌기 대상: 거리가 2인 고리 16칸의 살아 있는 적. 주변의 적은 이미 가까워 빼고, 보스는 끌려오지 않아 뺀다.
func vine_pull_targets(actor: CombatUnit) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	if actor == null:
		return targets
	for unit: CombatUnit in units:
		if (unit.hit_points > 0 and unit.is_ally != actor.is_ally and not unit.is_push_immune()
				and CombatGrid.distance(actor.cell, unit.cell) == 2):
			targets.append(unit)
	return targets


## 덩굴 끌기로 끌려올 전사 주변의 빈 칸: 벽 모서리에 막히지 않은 8방향 중 바닥이며 막히지 않고 점유 유닛이 없는 칸.
func vine_pull_open_cells(actor: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if actor == null:
		return cells
	for cell: Vector2i in CombatGrid.surrounding_cells(actor.cell):
		if (grid.is_floor(cell) and not grid.is_blocked(cell) and grid.unit_at(cell) == null
				and not grid.is_corner_blocked(actor.cell, cell)):
			cells.append(cell)
	return cells


## 대상이 끌려올 수 있는 전사 주변의 빈 칸(대상보다 높지 않은 칸 중 유클리드 거리가 가장 가까운 칸들).
func vine_pull_destinations(actor: CombatUnit, target: CombatUnit) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var best_dist_sq: int = 1 << 30
	var target_height: int = grid.height_at(target.cell)
	for cell: Vector2i in vine_pull_open_cells(actor):
		if grid.height_at(cell) > target_height:
			continue
		var delta: Vector2i = cell - target.cell
		var dist_sq: int = delta.x * delta.x + delta.y * delta.y
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best.clear()
		if dist_sq == best_dist_sq:
			best.append(cell)
	return best


func _order_vine_pull_targets(actor: CombatUnit, targets: Array[CombatUnit]) -> Array[CombatUnit]:
	var buckets: Dictionary[int, Array] = {}
	for target: CombatUnit in targets:
		var delta: Vector2i = target.cell - actor.cell
		var dist_sq: int = delta.x * delta.x + delta.y * delta.y
		if not buckets.has(dist_sq):
			buckets[dist_sq] = []
		buckets[dist_sq].append(target)
	var distances: Array[int] = []
	distances.assign(buckets.keys())
	distances.sort()
	var ordered: Array[CombatUnit] = []
	for dist_sq: int in distances:
		var bucket: Array = buckets[dist_sq]
		if bucket.size() > 1:
			for i: int in range(bucket.size() - 1, 0, -1):
				var swap_index: int = dice.roll(i + 1) - 1
				var temp: CombatUnit = bucket[i]
				bucket[i] = bucket[swap_index]
				bucket[swap_index] = temp
		for target: CombatUnit in bucket:
			ordered.append(target)
	return ordered


## 고사리 갑주 덩굴 끌기(보조 행동, 전투마다 1회): 2칸 떨어진 적을 가까운 순으로 힘 내성굴림해 주변의 빈 칸으로 끌어온다.
func vine_pull(actor: CombatUnit) -> bool:
	if not can_use(actor, "vine_pull"):
		return false
	var ordered: Array[CombatUnit] = _order_vine_pull_targets(actor, vine_pull_targets(actor))
	var dc: int = CombatActionRules.save_dc(actor, "vine_pull")
	var revision: int = resolution.revision
	busy = true
	actor.moving_shot_ready = false
	_pay(actor, "vine_pull")
	gestured.emit(actor, actor.cell, "vine_pull")
	logged.emit(tr("%s 덩굴 끌기 (대상 %d명 · 힘 내성 %d 이상)") % [actor.get_display_name(), ordered.size(), dc])
	if revision != resolution.revision:
		return true
	changed.emit()
	last_attack = null
	last_damage = 0
	last_damage_rolls.clear()
	# 굴림은 모두 함께 하고, 끌려오는 것은 가까운 적부터 차례로 한다.
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = await resolution.save_together(
		ordered.filter(func(target: CombatUnit) -> bool: return not target.is_stunned), "vine_pull", dc)
	for target: CombatUnit in ordered:
		if revision != resolution.revision:
			return true
		if is_over():
			break
		if target.hit_points <= 0:
			continue
		if not saves.has(target):
			logged.emit(tr("%s 기절: 내성굴림 없음") % target.get_display_name())
			if revision != resolution.revision:
				return true
			if is_over():
				break
			if target.hit_points <= 0:
				continue
		elif saves[target].success:
			logged.emit(tr("%s 저항") % target.get_display_name())
			continue
		var dests: Array[Vector2i] = vine_pull_destinations(actor, target)
		if dests.is_empty():
			logged.emit(tr("%s 끌려올 칸 없음") % target.get_display_name())
		else:
			var chosen: Vector2i = dests[0] if dests.size() == 1 else dests[dice.roll(dests.size()) - 1]
			resolution.land(target, chosen)
			if revision != resolution.revision:
				return true
			if is_over():
				break
			logged.emit(tr("%s 끌려옴") % target.get_display_name())
			if revision != resolution.revision:
				return true
			if is_over():
				break
			changed.emit()
	if revision != resolution.revision:
		return true
	self_used.emit(actor, "vine_pull")
	_finish()
	return true


func pull(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "pull"):
		return false
	_pay(actor, "pull")
	gestured.emit(actor, target.cell, "pull")
	last_attack = null
	var dc: int = CombatActionRules.save_dc(actor, "pull")
	logged.emit(tr("%s 만능팔: %s · 내성 %d 이상") % [actor.get_display_name(), target.get_display_name(), dc])
	var pulled: bool = not resolution.roll_save(target, "pull", dc).success
	resolution.show_roll_in_background(resolution.save_roll(target, "pull", dc))
	if pulled:
		var cells: Array[Vector2i] = grid.pull_cells(actor, target)
		resolution.land(target, cells[0] if cells.size() == 1 else cells[dice.roll(cells.size()) - 1])
	logged.emit(tr("만능팔: %s") % (tr("성공") if pulled else tr("실패")))
	if not pulled:
		feedback.emit(target, tr("저항"))
	changed.emit()
	return true


func shove(actor: CombatUnit, target: CombatUnit) -> bool:
	if not status_clock.can_act(actor) or not can_target(actor, target, "shove"):
		return false
	actor.moving_shot_ready = false
	_pay(actor, "shove")
	actor.bonus_shove = false
	gestured.emit(actor, target.cell, "shove")
	last_attack = null
	last_save = null
	var won: bool = not CombatActionRules.shove_saves(actor, target)
	if not won:
		var dc: int = CombatActionRules.save_dc(actor, "shove")
		logged.emit(tr("%s 밀치기: %s · 내성 %d 이상") % [actor.get_display_name(), target.get_display_name(), dc])
		won = not resolution.roll_save(target, "shove", dc).success
	if not won:
		feedback.emit(target, tr("저항"))
	if won:
		acted.emit(actor, "shove")
		resolution.land(target, grid.push_destination(actor.cell, target.cell))
	logged.emit(tr("밀치기: %s") % (tr("성공") if won else tr("실패")))
	changed.emit()
	return true


func resolve_reaction(use_reaction: bool) -> bool:
	if pending_reactor == null:
		return false
	# 중복 클릭은 같은 반응을 두 번 소비하지 않는다.
	var reactor: CombatUnit = pending_reactor
	pending_reactor = null
	pending_target = null
	# 칸 없이 참으로만 답한 반사신경은 첫 후보 칸으로 회피한다.
	if use_reaction and pending_kind == "reflex" and not pending_cells.is_empty():
		_reflex_cell = pending_cells[0]
	reaction_decided.emit(use_reaction and status_clock.can_react(reactor))
	return true


## 반사신경 확인 창에서 회피할 칸을 고른다. 후보 칸이 아니면 거부한다.
func resolve_reflex(cell: Vector2i) -> bool:
	if pending_reactor == null or pending_kind != "reflex" or cell not in pending_cells:
		return false
	var reactor: CombatUnit = pending_reactor
	pending_reactor = null
	pending_target = null
	_reflex_cell = cell
	reaction_decided.emit(status_clock.can_react(reactor))
	return true


## 반사신경으로 회피할 수 있는 칸: 반응과 이동력 1이 남은 아군 궁수의 주변 빈 칸. 쓸 수 없으면 빈 목록이다.
func reflex_cells(unit: CombatUnit) -> Array[Vector2i]:
	if (unit == null or not CombatActionRules.is_ready(unit, "reflex") or not status_clock.can_react(unit) or is_over()):
		return []
	return grid.empty_surrounding_cells(unit.cell)


## reactor가 actor의 이동·점프에 기회 공격으로 반응할 수 있는지.
## 유닛을 전투 시작 때 정한 이니셔티브 순서로 돌려준다(#1025: 한 이동에 기회 공격이 여럿이면 이 순서로 묻는다).
## 턴 순서 목록은 묶음이 끝을 넘으면 앞 묶음을 뒤로 옮기므로 쓰지 않는다. 굴리지 않은 아군 소환수는 부른 마법사 바로 뒤다.
func initiative_order(candidates: Array[CombatUnit]) -> Array[CombatUnit]:
	var ordered: Array[CombatUnit] = candidates.duplicate()
	# 소환수는 부른 마법사의 자리로 비교하고, 같은 자리면 마법사 바로 뒤다.
	var seats: Dictionary[CombatUnit, CombatUnit] = {}
	for unit: CombatUnit in ordered:
		seats[unit] = _summoner_of(unit) if unit.is_summon() else unit
	ordered.sort_custom(func(a: CombatUnit, b: CombatUnit) -> bool:
		var sa: CombatUnit = seats[a]
		var sb: CombatUnit = seats[b]
		# 같은 유닛끼리는 false여야 정렬 규칙(strict weak ordering)이 지켜진다.
		if sa == sb:
			return a != b and b.is_summon()
		if sa.get_initiative() != sb.get_initiative():
			return sa.get_initiative() > sb.get_initiative()
		var a_sides: int = sa.get_ability_sides(CombatUnit.Ability.AGILITY)
		var b_sides: int = sb.get_ability_sides(CombatUnit.Ability.AGILITY)
		if a_sides != b_sides:
			return a_sides > b_sides
		if sa.is_ally != sb.is_ally:
			return sa.is_ally
		return units.find(sa) < units.find(sb))
	return ordered


## 아군 소환수를 부른 마법사. 마법사가 없으면(옛 데이터 등) 소환수 자신이다.
func _summoner_of(summon: CombatUnit) -> CombatUnit:
	for unit: CombatUnit in units:
		if unit.is_ally == summon.is_ally and not unit.is_summon() and unit.kind == CombatUnit.Kind.MAGE:
			return unit
	return summon


func _can_opportunity(reactor: CombatUnit, actor: CombatUnit) -> bool:
	return (status_clock.can_react(reactor) and reactor.is_ally != actor.is_ally
		and CombatActionRules.is_ready(reactor, "opportunity"))


## 기회 공격을 반사신경으로 회피했는지. 회피로 옮겼거나(칸이 바뀜), 기름 이탈에 실패해 제자리에서 넘어졌으면 이동은 멈춘다.
func _dodged(actor: CombatUnit, origin: Vector2i) -> bool:
	return actor.cell != origin or actor.fallen


## 주변을 벗어나려는 actor에게 reactor가 하는 기회 공격. 아군은 확인 창으로 묻는다.
## 괴력의 사내: 전사는 기회 공격을 건강으로 굴리고, 명중하면 actor의 이동력을 즉시 0으로 만든다. 강화하면 빗나가도 절반(올림)으로 줄인다.
## 묶음 확정의 자원 회복으로 돌아온다.
func _opportunity_attack(reactor: CombatUnit, actor: CombatUnit) -> void:
	var brawn: bool = CombatActionRules.belongs_to(reactor, "brawn")
	var preview: CombatChecks.AttackPreview = grid.attack_preview(reactor, actor, "opportunity")
	var prompt: String = tr("명중 %s") % ("%d%%" % CombatAimTag.percent(preview.chance))
	if not (preview.factors.advantages.is_empty() and preview.factors.disadvantages.is_empty()):
		prompt += " · " + CombatActionRules.roll_mode_text(preview.mode, preview.factors)
	if brawn:
		prompt += "\n" + (tr("명중 시 이동 정지, 빗나가도 이동력 절반") if reactor.has_upgrade("brawn") else tr("명중 시 이동 정지"))
	if not await _ask_reaction(reactor, "opportunity", _versus(reactor, actor) + prompt + "\n" + _reaction_cost_note(), [], actor):
		return
	_pay(reactor, "opportunity")
	if not reactor.is_ally:
		logged.emit(tr("%s 기회 공격: 반응 사용") % reactor.get_display_name())
	var revision: int = resolution.revision
	var hit: bool = await _perform_attack(reactor, actor, "opportunity")
	if not brawn or not _can_continue_attack(reactor, actor, revision):
		return
	if not hit:
		# 1칸은 올림한 절반도 1칸이라 바뀌지 않는다.
		if reactor.has_upgrade("brawn") and last_attack != null and not last_attack.success and actor.movement_left > 1:
			actor.movement_left = ceili(actor.movement_left / 2.0)
			logged.emit(tr("%s 괴력의 사내: %s 이동력 절반, %d 남음") % [reactor.get_display_name(), actor.get_display_name(), actor.movement_left])
			icon_feedback.emit(actor, "slowed", "")
	else:
		actor.movement_left = 0
		logged.emit(tr("%s 괴력의 사내: %s 이동 정지") % [reactor.get_display_name(), actor.get_display_name()])
		icon_feedback.emit(actor, "halt", "")


## 반격: reactor를 겨눈 주변의 attacker의 명중굴림이 빗나가면 반응을 써서 명중굴림 없이 피해를 준다 (전사 문서).
## 강화하면 맞았을 때(was_hit)도 반격하고, 이때는 피해가 절반(내림, 최소 1)이다.
func _counter(reactor: CombatUnit, attacker: CombatUnit, was_hit: bool = false) -> void:
	if not (CombatActionRules.is_ready(reactor, "counter") and reactor.is_ally != attacker.is_ally
		and status_clock.can_react(reactor)
		and attacker.hit_points > 0 and grid.are_surrounding(reactor.cell, attacker.cell)):
		return
	var prompt: String = tr("반드시 명중 · 피해 %s") % CombatActionRules.counter_damage_text(reactor, was_hit)
	if not await _ask_reaction(reactor, "counter", _versus(reactor, attacker) + prompt + "\n" + _reaction_cost_note(), [], attacker):
		return
	_pay(reactor, "counter")
	if attack_animation.is_valid():
		await (counter_animation if counter_animation.is_valid() else attack_animation).call(reactor, attacker)
	if reactor.hit_points <= 0 or attacker.hit_points <= 0 or is_over():
		return
	resolution.deal_damage(reactor, attacker, "counter", was_hit)


## 반응 창의 첫 줄. 근접 아군이 둘 이상(소환수가 있을 때)이면 창이 차례로 뜨므로 누가 누구를 치는지 적는다(#1025).
func _versus(reactor: CombatUnit, target: CombatUnit) -> String:
	return "%s → %s\n" % [reactor.get_short_name(), target.get_short_name()]


## 기회 공격과 반격이 하나를 나눠 쓰므로, 지금 쓰면 언제 다시 쓰는지 알린다.
func _reaction_cost_note() -> String:
	return tr("반응 1 소모 · 내 턴이 끝나면 회복")


func _ask_reaction(reactor: CombatUnit, kind: String, prompt: String, cells: Array[Vector2i] = [], target: CombatUnit = null) -> bool:
	if not reactor.is_ally:
		return true
	var accepted: bool
	_reflex_cell = Vector2i(-1, -1)
	if not replay_answers.is_empty():
		var answer: Variant = replay_answers.pop_front()
		# 다시 실행: 반사신경만 후보 칸 안의 Vector2i를 쓰고, 그 밖의 답(옛 저장의 bool 포함)은 넘기기다.
		if kind == "reflex":
			accepted = answer is Vector2i and answer in cells
			if accepted:
				_reflex_cell = answer
		else:
			accepted = answer is bool and answer
	else:
		pending_reactor = reactor
		pending_kind = kind
		pending_cells = cells
		pending_target = target
		_emit_reaction.call_deferred(kind, prompt)
		accepted = await reaction_decided
	reaction_answers.append(_reflex_cell if accepted and kind == "reflex" else accepted)
	logged.emit("%s %s: %s" % [reactor.get_display_name(), CombatActionRules.NAMES[kind], tr("사용") if accepted else tr("넘기기")])
	pending_kind = ""
	pending_cells = []
	return accepted


## 명중이 확정된 공격을 반사신경으로 피한다. 피했으면 true(피해·부가 효과 없음).
func _reflex(target: CombatUnit, attacker: CombatUnit) -> bool:
	var revision: int = resolution.revision
	var cells: Array[Vector2i] = reflex_cells(target)
	if cells.is_empty() or target.is_ally == attacker.is_ally:
		return false
	var left: int = CombatActionRules.uses_left(target, "reflex")
	var prompt: String = tr("밝은 칸을 좌클릭하면 공격을 피합니다.\n이동력 1 소모 · 남은 횟수 %d → %d") % [left, left - 1]
	if not await _ask_reaction(target, "reflex", prompt, cells):
		return false
	var cell: Vector2i = _reflex_cell
	if not resolution.is_same_combat(target, revision) or target.hit_points <= 0 or is_over():
		return true
	_pay(target, "reflex")
	status_clock.break_stone_armor(target)
	feedback.emit(target, tr("회피"))
	if not resolution.is_same_combat(target, revision) or target.hit_points <= 0 or is_over():
		return true
	if not grounds.try_leave_antlion(target):
		logged.emit(tr("%s 반사신경: 회피, 개미지옥을 벗어나지 못해 제자리") % target.get_display_name())
		return true
	# 기름 칸을 떠나기 직전에 미끌거림을 굴린다. 실패하면 회피는 성립하고 이동만 취소되어 그 자리에서 넘어진다.
	if not grounds.try_leave_oil(target):
		logged.emit(tr("%s 반사신경: 회피, 기름에 미끄러져 제자리에서 넘어짐") % target.get_display_name())
		return true
	if jump_animation.is_valid():
		await jump_animation.call(target, cell)
	if not resolution.is_same_combat(target, revision) or target.hit_points <= 0 or is_over():
		return true
	logged.emit(tr("%s 반사신경: 주변 칸으로 회피") % target.get_display_name())
	resolution.land(target, cell)
	return true


func _emit_reaction(kind: String, prompt: String) -> void:
	reaction_requested.emit(kind, prompt)


func _can_continue_attack(actor: CombatUnit, target: CombatUnit, revision: int) -> bool:
	return (resolution.is_same_combat(actor, revision) and resolution.is_same_combat(target, revision)
		and actor.hit_points > 0 and target.hit_points > 0 and not is_over())


## 명중굴림 공격 한 번. 명중해서 피해를 줬으면 true다.
func _perform_attack(actor: CombatUnit, target: CombatUnit, action: String) -> bool:
	var revision: int = resolution.revision
	performing_action = action
	var animation: Callable = bash_animation if action in CombatActionRules.MELEE_ACTIONS and bash_animation.is_valid() else attack_animation
	if animation.is_valid():
		await animation.call(actor, target)
	if not _can_continue_attack(actor, target, revision):
		return false
	# 애기살은 기본 공격마다 명중과 관계없이 1발을 쓴다(궁수 문서).
	var aegisal: bool = action == "arrow_barrage" or _spend_aegisal(actor, action)
	if not await _roll_hit(actor, target, action):
		return false
	if not _can_continue_attack(actor, target, revision):
		return false
	var rolling: CombatResolution.DamageRoll = CombatResolution.DamageRoll.HIGHER if aegisal else CombatResolution.DamageRoll.ONCE
	if CombatActionRules.sums_two_damage_rolls(actor, action, last_attack):
		rolling = CombatResolution.DamageRoll.SUM
	resolution.deal_damage(actor, target, action, false, rolling)
	if not resolution.is_same_combat(actor, revision):
		return true
	# 돌멩이 요정의 절대성공 보너스. 기회 공격은 자기 턴이 아니라 받지 않는다.
	if action == "attack" and actor.is_summon() and last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS:
		actor.bonus_shove = true
		logged.emit(tr("%s 절대성공: 이번 턴에 밀치기 1번") % actor.get_display_name())
		changed.emit()
	status_clock.record_honor_recovery_hit(actor, action)
	if target.has_upgrade("counter") and _can_continue_attack(actor, target, revision):
		var hit: CombatChecks.RollResult = last_attack
		await _counter(target, actor, true)
		last_attack = hit
	return true


## 명중굴림 하나와 로그·빗나감 처리. 명중했으면 true다(피해는 호출자가 준다). 빗나가면 반격, 명중하면 반사신경 반응을 처리하고, 반사신경으로 피하면 false다.
func _roll_hit(actor: CombatUnit, target: CombatUnit, action: String) -> bool:
	var revision: int = resolution.revision
	var attack_ability: CombatUnit.Ability = CombatActionRules.hit_ability(actor, action)
	var attack_sides: int = actor.get_ability_sides(attack_ability)
	last_damage = 0
	last_damage_rolls.clear()
	last_save = null
	var preview: CombatChecks.AttackPreview = grid.attack_preview(actor, target, action)
	var hit_bonus: int = actor.get_hit_bonus()
	var armor_class: int = grid.armor_class(target)
	last_attack = CombatChecks.hit_roll(attack_sides, hit_bonus, armor_class, preview.mode, dice,
		actor.get_ability_modifier(attack_ability),
		actor.get_absolute_faces(attack_ability))
	await resolution.show_roll(CombatDiceRoll.hit(actor, attack_sides, last_attack, last_attack.added(), armor_class, attack_ability))
	# 연출 중 일시정지 메뉴에서 전투를 포기할 수 있다. 끝난 전투에 결과를 적용하지 않는다.
	if not _can_continue_attack(actor, target, revision):
		return false
	if action != "arrow_barrage":
		logged.emit(tr("%s 공격: %s · %s (필요 AC %d)") % [actor.get_display_name(), _hit_outcome(last_attack),
			CombatResolution.check_text(actor, attack_ability, last_attack, preview.factors), armor_class])
	if not _can_continue_attack(actor, target, revision):
		return false
	if last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS:
		critical_hit.emit(target)
		if not _can_continue_attack(actor, target, revision):
			return false
	if not last_attack.success:
		struck.emit(actor, target, target.cell, false)
		if not _can_continue_attack(actor, target, revision):
			return false
		feedback.emit(target, tr("빗나감"))
		if _can_continue_attack(actor, target, revision):
			await _counter(target, actor)
		return false
	if await _reflex(target, actor):
		return false
	return _can_continue_attack(actor, target, revision)


## 기본 공격이면 애기살 1발을 쓰고 썼는지 돌려준다. 남은 발수가 없거나 다른 동작이면 false다.
func _spend_aegisal(actor: CombatUnit, action: String) -> bool:
	if action != "attack" or actor.aegisal_left <= 0:
		return false
	actor.aegisal_left -= 1
	return true


## 독안개를 시전한다. 칸 조준으로 고른 cell 기준 영역(상자·바위 칸 포함)에 시전마다 칸당 기록 하나를 만들고,
## 시전 순간 영역 안의 유닛이 바로 굴린다(진입 1회로 소비).
func cast_fog(caster: CombatUnit, cell: Vector2i) -> bool:
	if (not is_instance_valid(caster) or caster not in units or caster.hit_points <= 0 or caster.fallen
			or not can_aim(caster, "fog", cell)):
		return false
	var area: Array[Vector2i] = aim_area(caster, "fog", cell)
	if area.is_empty():
		return false
	var dc: int = CombatActionRules.save_dc(caster, "fog")
	# 독안개는 AI가 고른 시전자에게 쓰는 기본 동작이라 직업 소속은 보지 않고 비용·자원만 확인한다.
	if not CombatActionRules.is_ready(caster, "fog", false):
		return false
	_pay(caster, "fog")
	gestured.emit(caster, cell, "fog")
	grounds.place_fog(caster, cell, area, dc)
	return true


func fog_cast_count(caster: CombatUnit) -> int:
	return grounds.fog_cast_count(caster)


func fog_cells(caster: CombatUnit = null) -> Array[Vector2i]:
	return grounds.fog_cells(caster)


func _finish() -> void:
	busy = false
	changed.emit()
