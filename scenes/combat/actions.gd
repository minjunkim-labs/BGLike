class_name CombatActions
extends RefCounted
## 아군과 적 AI가 함께 쓰는 동작 실행과 반응 대기.

## 바위 충돌 뒤 살아남은 대상의 민첩 내성 DC (환경요소 4장).
const ROCK_STUN_DC: int = CombatProps.ROCK_STUN_DC
const SCRAP_ROBOTS: Array[CombatUnit.Kind] = [CombatUnit.Kind.SCRAP_ROBOT_1000,
	CombatUnit.Kind.SCRAP_ROBOT_2000, CombatUnit.Kind.SCRAP_ROBOT_3000]
## 명예 회복: 자기 턴에 타격 명중 횟수를 세는 공격 동작.
const HONOR_RECOVERY_ACTIONS: Array[String] = ["attack", "sweep", "cross_slash", "steel_charge"]

signal changed
signal logged(message: String)
signal feedback(unit: CombatUnit, text: String)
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
## 공격이 대상에 닿았거나(hit) 빗나갔다. 표시용이다. 나무 상자는 target이 null이고 cell이 상자 칸이다.
signal struck(attacker: CombatUnit, target: CombatUnit, cell: Vector2i, hit: bool)
## 휩쓸기를 시작한 순간(#634). 표시용이며 첫 대상 공격보다 먼저 한 번 나온다.
signal swept(actor: CombatUnit, facing: Vector2i)
## 상태가 걸렸다(#635, 표시용). kind는 stun·burn·poison·fallen. 거부된 부여에서는 나오지 않는다.
signal status_applied(target: CombatUnit, kind: String)
## 턴 시작 화상·독 틱이 피해를 냈다(#635, 표시용). amount는 로그와 같은 굴린 값이다.
signal status_ticked(unit: CombatUnit, kind: String, amount: int)
## 기름이 점화되어 이어진 칸이 탔다(#635, 표시용). cells는 탄 기름 칸이다.
signal oil_ignited(cells: Array[Vector2i])
signal reaction_requested(kind: String, prompt: String)
signal reaction_decided(use_reaction: bool)

## 쓰러진 시전자의 턴 자리. anchor는 그 자리 바로 뒤의 유닛이고, anchor의 턴 시작 직전에 시전자의 유닛 효과를 줄인다.
## skip은 anchor의 다음 턴 시작 앞 자리를 이미 줄였다는 뜻이다(시전자가 자기 턴을 시작한 뒤 쓰러짐 등).
class ClockSlot extends RefCounted:
	var caster: CombatUnit
	var anchor: CombatUnit
	var skip: bool

	func _init(fallen: CombatUnit, next: CombatUnit, passed: bool) -> void:
		caster = fallen
		anchor = next
		skip = passed


var grid: CombatGrid = CombatGrid.new()
var units: Array[CombatUnit]:
	get:
		return grid.units
var turns: CombatTurns
var dice: CombatDice = CombatDice.new()
## 상자 드랍의 추첨 풀과 수치 범위를 정하는 막(1~3). 전투 장면이 스테이지마다 맞춘다.
var loot: CombatLoot = CombatLoot.new()
var act_number: int = 1
## 상자에서 떨어진 아이템과 이번 전투에서 주운 아이템.
var floor_loot: CombatFloorLoot = CombatFloorLoot.new()
var busy: bool = false
var pending_reactor: CombatUnit
var pending_kind: String = ""
## 지금 반사신경 확인 창이 묻는 후보 칸.
var pending_cells: Array[Vector2i] = []
var _reflex_cell: Vector2i = Vector2i(-1, -1)
var last_attack: CombatChecks.RollResult
## 마지막 내성굴림. 회전회오리처럼 시전자가 굴리지 않는 동작의 대상 굴림이다.
var last_save: CombatChecks.RollResult
var last_damage_rolls: Array[int] = []
var last_damage: int = 0
var movement_animation: Callable
var jump_animation: Callable
var attack_animation: Callable
## 빈 칸을 겨눈 화살 연출(actor, cell). 유닛을 겨누면 attack_animation을 쓴다. 없으면 연출 없이 넘어간다.
var cell_attack_animation: Callable
## 환경 오브젝트 공격 연출(actor, prop, roll). 없으면 연출 없이 넘어간다.
var prop_animation: Callable
## 확정된 굴림(CombatDiceRoll)을 보인다. 없으면 연출 없이 넘어간다. 보일지는 훅이 정한다.
var roll_animation: Callable
## 이번 적 턴에 아군이 답한 반응. 적 턴 중간 저장이 기록한다.
## 반사신경의 답은 고른 칸(Vector2i)이거나 false다.
var reaction_answers: Array = []
## 이어하기가 다시 실행하는 적 턴에서 묻지 않고 차례로 쓸 반응 답.
var replay_answers: Array = []
var grounds: CombatGrounds = CombatGrounds.new()
var props: CombatProps = CombatProps.new()
## 이번 전투에서 탄 나무 칸. CombatGrounds가 소유하며 기존 호출자 호환을 위해 위임한다.
var burned_trees: Array[Vector2i]:
	get:
		return grounds.burned_trees
	set(value):
		grounds.burned_trees = value
var _clock_slots: Array[ClockSlot] = []
## 턴 시작의 틱까지 처리했고 기간 감소는 아직인 유닛. 이 틱으로 쓰러지면 쓰러질 때 바로 줄인다.
var _pending_decrease: CombatUnit
var _revision: int = 0


func _init() -> void:
	grounds.bind(self)
	props.bind(self)


func initialize(combat_units: Array[CombatUnit], combat_turns: CombatTurns) -> void:
	_revision += 1
	if turns != null and turns.turn_started.is_connected(_on_turn_started):
		turns.turn_started.disconnect(_on_turn_started)
	# 소환과 전투 불능 이후에도 현재 유닛 배열을 그대로 조회한다.
	grid.units = combat_units
	grid.props.clear()
	floor_loot.clear()
	grounds.clear()
	_clock_slots.clear()
	turns = combat_turns
	turns.turn_started.connect(_on_turn_started)
	turns.stun_clears_on_turn_start = _clears_stun_on_turn_start
	dice.randomize()


## 이어하기용 상자·바위, 장판, 난수 상태. 유닛은 전투 유닛 목록의 번호로 적는다.
func save_state() -> Dictionary:
	var saved_props: Array = []
	for prop: CombatGrid.Prop in grid.props:
		saved_props.append([prop.kind, prop.cell, prop.hit_points])
	var ground_state: Dictionary = grounds.save_state(units)
	var slots: Array = _clock_slots.map(func(slot: ClockSlot) -> Array:
		return [units.find(slot.caster), units.find(slot.anchor), slot.skip])
	return {"props": saved_props, "floor_loot": floor_loot.save_state(), "grounds": ground_state.grounds, "clock_slots": slots, "dice": dice.state,
		"burned_trees": ground_state.burned_trees}


## save_state()의 값으로 되돌린다. initialize() 뒤에 부르고, is_valid_state()를 먼저 확인한다.
func load_state(data: Dictionary) -> void:
	grid.props.clear()
	for saved: Array in data.props:
		var prop: CombatGrid.Prop = CombatGrid.Prop.new(saved[1], saved[0])
		prop.hit_points = saved[2]
		grid.props.append(prop)
	floor_loot.load_state(data.floor_loot)
	grounds.load_state(data, units, grid)
	_clock_slots.clear()
	for saved: Array in data.clock_slots:
		_clock_slots.append(ClockSlot.new(units[saved[0]], units[saved[1]], saved[2]))
	dice.state = data.dice


## 저장 파일의 값을 load_state()에 넘겨도 되는지. count는 전투 유닛 수다.
static func is_valid_state(data: Variant, count: int, map_size: Vector2i, tree_cells: Array[Vector2i] = []) -> bool:
	var area: Rect2i = Rect2i(Vector2i.ZERO, map_size)
	if not (data is Dictionary and data.get("dice") is int and data.get("props") is Array
			and data.props.size() <= area.get_area() and data.get("clock_slots") is Array
			and data.clock_slots.size() <= count
			and CombatGrounds.is_valid_state(data, count, map_size, tree_cells)):
		return false
	var unit_index: Callable = func(index: Variant) -> bool: return index is int and index >= 0 and index < count
	return (data.props.all(func(saved: Variant) -> bool:
			return (saved is Array and saved.size() == 3 and saved[0] in ["crate", "rock"]
				and saved[1] is Vector2i and area.has_point(saved[1]) and saved[2] is int and saved[2] > 0
				and saved[2] <= 6))
		and data.clock_slots.all(func(saved: Variant) -> bool:
			return (saved is Array and saved.size() == 3 and unit_index.call(saved[0])
				and unit_index.call(saved[1]) and saved[0] != saved[1] and saved[2] is bool))
		and data.clock_slots.all(func(saved: Array) -> bool:
			return data.clock_slots.filter(func(other: Array) -> bool: return other[0] == saved[0]).size() == 1))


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


func can_attack_prop(actor: CombatUnit, prop: CombatGrid.Prop) -> bool:
	return props.can_attack(actor, prop)


func attack_prop(actor: CombatUnit, prop: CombatGrid.Prop) -> bool:
	return await props.attack(actor, prop, prop_animation)


## 부서진 상자 칸에 기존 드랍 풀의 아이템 1개를 떨어뜨린다. 보장·몬스터 드랍과 별도다 (환경요소 3-1).
func _drop_crate_item(cell: Vector2i) -> void:
	var allies: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally)
	var item: Dictionary = loot.roll_item(dice, act_number, allies)
	floor_loot.drop(cell, item)
	logged.emit(tr("나무 상자 파괴: %s 떨어짐") % CombatUnit.with_subject_particle(loot.name_of(item)))


## 살아서 도착한 아군이 그 칸의 아이템을 줍는다. 비용이 없고, 전투가 끝난 뒤에는 줍지 않는다 (환경요소 3-2).
func _pick_up(unit: CombatUnit) -> void:
	if not is_instance_valid(unit) or not unit.is_ally or unit.hit_points <= 0 or is_over():
		return
	var item: Dictionary = floor_loot.pick_up(unit.cell)
	if item.is_empty():
		return
	var item_name: String = loot.name_of(item)
	logged.emit(tr("%s: %s 획득") % [unit.get_display_name(), item_name])
	feedback.emit(unit, tr("%s 획득") % item_name)
	changed.emit()


## 아군이 cells에 도착하며 줍게 될 아이템 안내. 줍을 것이 없으면 빈 문자열이다 (환경요소 3-4).
func pickup_note(unit: CombatUnit, cells: Array[Vector2i]) -> String:
	if unit == null or not unit.is_ally:
		return ""
	var names: Array[String] = []
	for cell: Vector2i in cells:
		var item: Dictionary = floor_loot.item_at(cell)
		if not item.is_empty():
			names.append(loot.name_of(item))
	return tr("줍기: %s") % ", ".join(names) if not names.is_empty() else ""


func preview_rock(actor: CombatUnit, prop: CombatGrid.Prop) -> CombatProps.RockRoll:
	return props.preview_rock(actor, prop)


func rock_stun_risk(target: CombatUnit) -> bool:
	return props.rock_stun_risk(target)


func rock_collision_note(roll: CombatProps.RockRoll, target: CombatUnit) -> String:
	return props.rock_collision_note(roll, target)


func _on_turn_started(unit: CombatUnit) -> void:
	# 쓰러진 시전자의 자리는 이 유닛 바로 앞이라 이 유닛의 시작보다 먼저 줄인다.
	for slot: ClockSlot in _clock_slots.duplicate():
		if slot.anchor == unit:
			if slot.skip:
				slot.skip = false
			else:
				_tick_unit_effects(slot.caster)
	# 턴 시작 순서: ① 기절 해제 → ② 시작 시 발동 → ③ 시전자 기준 기간 감소 (전투 시스템 기획서 6-1).
	var revision: int = _revision
	_pending_decrease = unit
	# 넘어짐은 자기 실제 턴 시작에 비용과 굴림 없이 풀린다. 기름 1회 굴림도 이 턴을 위해 다시 연다 (궁수 문서).
	unit.fallen = false
	unit.oil_slipped = false
	if unit.stealthed:
		unit.stealthed = false
		logged.emit(tr("%s 은신 해제") % unit.get_display_name())
	_clear_stun_from(unit)
	grounds.clear_entered_for(unit)
	_clear_burn_in_water(unit)
	if unit.overloaded and unit.hit_points > 0 and not is_over():
		_damage(unit, CombatActionRules.OVERLOAD_SELF_DAMAGE)
		logged.emit(tr("%s 과부하: 자기 피해 %d · HP %d") % [unit.get_display_name(), CombatActionRules.OVERLOAD_SELF_DAMAGE, unit.hit_points])
		feedback.emit(unit, tr("과부하 %d") % CombatActionRules.OVERLOAD_SELF_DAMAGE)
	grounds.apply_to_unit(unit, false)
	var poison_checked: bool = false
	for effect: CombatUnit.StatusEffect in unit.status_effects.duplicate():
		if unit.hit_points <= 0 or is_over():
			break
		if effect not in unit.status_effects:
			continue
		var name: String = tr("화상") if effect.kind == "burn" else tr("독")
		if effect.kind == "poison" and not poison_checked:
			poison_checked = true
			var health_sides: int = unit.get_ability_sides(CombatUnit.Ability.HEALTH)
			var saved: CombatChecks.RollResult = CombatChecks.saving_throw(health_sides, unit.get_defense_bonus(),
				effect.dc, CombatActionRules.save_mode(unit, CombatUnit.Ability.HEALTH), dice, unit.get_ability_modifier(CombatUnit.Ability.HEALTH))
			# 턴 시작 처리는 중간에 멈추지 않는다. 확정된 굴림을 보이기만 하고 기다리지 않는다.
			_show_roll_in_background(CombatDiceRoll.save(unit, health_sides, saved, saved.added(), tr("DC"), effect.dc,
				CombatUnit.Ability.HEALTH))
			var poison_reason: String = _save_reason(unit, CombatUnit.Ability.HEALTH)
			logged.emit(tr("%s 독 제거(건강 내성%s): 건강 d%d %s %+d = %d / DC %d · %s") % [unit.get_display_name(),
				"" if poison_reason.is_empty() else " · " + poison_reason, health_sides, str(saved.rolls), saved.added(), saved.total, effect.dc, _save_outcome(saved)])
			# 실패는 뒤따르는 독 틱 팝업이 효과 이름을 보인다.
			if saved.success:
				feedback.emit(unit, tr("독 제거"))
			if unit.hit_points <= 0 or is_over():
				break
			if effect not in unit.status_effects:
				continue
			if saved.success:
				unit.status_effects.erase(effect)
				continue
		var amount: int = dice.roll(4) if effect.kind == "burn" else CombatActionRules.poison_tick_damage
		_damage(unit, amount)
		logged.emit(tr("%s %s: %d · HP %d") % [unit.get_display_name(), name, amount, unit.hit_points])
		feedback.emit(unit, "%s %d" % [name, amount])
		if revision == _revision and is_instance_valid(unit):
			status_ticked.emit(unit, effect.kind, amount)
	_pending_decrease = null
	# 틱으로 쓰러졌으면 이번 몫은 쓰러질 때 이미 줄였다.
	if revision == _revision and not is_over() and unit.hit_points > 0:
		_decrease_durations(unit)
	# 6-1의 7번: 기간 감소 뒤에 걸어 새 화상이 기간 2를 온전히 가진다.
	if unit.overloaded and unit.kind in SCRAP_ROBOTS and unit.hit_points > 0 and unit in units and not is_over():
		_emit_overload_burn(unit)
	changed.emit()


## 과부하 고철로봇이 반경 1(높이 차 1 이하)의 모든 유닛에게 판정 없이 화상 1중첩을 건다.
func _emit_overload_burn(robot: CombatUnit) -> void:
	for target: CombatUnit in units.duplicate():
		if target == robot or not grid.are_adjacent(robot.cell, target.cell) or is_over():
			continue
		if apply_status(robot, target, "burn"):
			logged.emit(tr("%s 과부하: %s 화상 부여") % [robot.get_display_name(), target.get_display_name()])
			feedback.emit(target, tr("화상"))


## unit이 시전자인 유닛 효과·상태 이상·장판의 기간을 1 줄이고 0이면 해제한다.
func _decrease_durations(unit: CombatUnit) -> void:
	_tick_unit_effects(unit)
	_clock_slots = _clock_slots.filter(func(slot: ClockSlot) -> bool: return _has_unit_effects(slot.caster))


## 시전자 기준 시계의 유닛 효과(기절, 성스러운 장막, 전투의 함성, 산만함, 화상, 기간이 있는 독)와 장판을 1턴 줄인다 (동작 유형 기획서 4-5).
func _tick_unit_effects(caster: CombatUnit) -> void:
	# 살아 있는 시전자의 기절은 턴 시작 1단계(6-1)에서 이미 풀린다. 시전자가 쓰러졌으면 시계 슬롯이 여기서 푼다(#359).
	if caster.hit_points <= 0:
		_clear_stun_from(caster)
	if caster.shield_turns > 0:
		caster.shield_turns -= 1
		if caster.shield_turns == 0:
			caster.shield_points = 0
			logged.emit(tr("%s 성스러운 장막 만료") % caster.get_display_name())
	var expired: Array[String] = []
	for target: CombatUnit in units:
		if target.battle_cry_source == caster and target.battle_cry_turns > 0:
			target.battle_cry_turns -= 1
			if target.battle_cry_turns == 0:
				target.battle_cry_bonus = 0
				target.battle_cry_source = null
				expired.append(target.get_display_name())
	if not expired.is_empty():
		logged.emit(tr("전투의 함성 만료: %s") % ", ".join(expired))
	var calmed: Array[String] = []
	for target: CombatUnit in units:
		if target.distracted_source == caster and target.distracted_turns > 0:
			target.distracted_turns -= 1
			if target.distracted_turns == 0:
				target.distracted_source = null
				calmed.append(target.get_display_name())
	if not calmed.is_empty():
		logged.emit(tr("산만함 만료: %s") % ", ".join(calmed))
	# 화상과 기간이 있는 독 상태 이상도 시전자가 쓰러졌어도 시계 슬롯으로 줄인다(#698, #359). 장판 만료 로그 전에 정리한다.
	for target: CombatUnit in units:
		for effect: CombatUnit.StatusEffect in target.status_effects.duplicate():
			if effect.source == caster and effect.turns_left > 0:
				effect.turns_left -= 1
				if effect.turns_left == 0:
					target.status_effects.erase(effect)
	# 불·독안개·기름 장판은 시전 순서대로 줄인다. 시전자가 쓰러졌어도 시계 슬롯이 이 길로 줄인다.
	grounds.tick_persistent(caster)


func _clear_stun_from(caster: CombatUnit) -> void:
	for target: CombatUnit in units:
		if target.stun_source == caster:
			target.is_stunned = false


func _clears_stun_on_turn_start(unit: CombatUnit) -> bool:
	return (unit.is_stunned and unit.stun_source != null
		and _clock_slots.any(func(slot: ClockSlot) -> bool:
			return slot.anchor == unit and not slot.skip and slot.caster == unit.stun_source))


func _has_unit_effects(caster: CombatUnit) -> bool:
	return (units.any(func(unit: CombatUnit) -> bool:
		return ((unit.hit_points > 0 and unit.is_stunned and unit.stun_source == caster)
			or unit.battle_cry_source == caster or unit.distracted_source == caster
			or unit.status_effects.any(func(effect: CombatUnit.StatusEffect) -> bool:
				return effect.source == caster and effect.turns_left > 0)))
		or grounds.has_persistent_for(caster))


func apply_status(source: CombatUnit, target: CombatUnit, kind: String,
	dc: int = CombatGrounds.POISON_DC, allow_downed_source: bool = false) -> bool:
	if (not is_instance_valid(source) or not is_instance_valid(target)
		or source not in units or target not in units or (not allow_downed_source and source.hit_points <= 0) or target.hit_points <= 0
		or kind not in ["stun", "burn", "poison"]
		or kind == "poison" and (dc < 1 or dc > CombatUnit.SAVED_INT_LIMIT)):
		return false
	if kind == "burn" and target.cell in grid.water_cells:
		return false
	if kind == "poison" and target.is_poison_immune():
		return false
	if kind == "stun":
		if target.is_boss():
			return false
		target.is_stunned = true
		target.stun_source = source
		_clock_slots = _clock_slots.filter(func(slot: ClockSlot) -> bool: return _has_unit_effects(slot.caster))
	else:
		if target.get_status_count(kind) >= 3:
			return false
		target.status_effects.append(CombatUnit.StatusEffect.new(kind, source, 2 if kind == "burn" else 4, dc))
	status_applied.emit(target, kind)
	changed.emit()
	return true


func oil_sites(center: Vector2i) -> Array[Vector2i]:
	return grounds.oil_sites(center)


func create_oil(source: CombatUnit, center: Vector2i) -> bool:
	return grounds.create_oil(source, center)


## 기름병 던지기(궁수 스킬, 보조 행동, 전투마다 1)와 기름병 아이템(물약 칸 1개, #576). 목표 칸 십자 5칸에 기름을 깐다.
func throw_oil(caster: CombatUnit, cell: Vector2i, action: String = "oil_throw") -> bool:
	if (action not in CombatActionRules.OIL_ACTIONS or not _can_act(caster) or not CombatActionRules.is_ready(caster, action)
		or not can_aim(caster, action, cell)):
		return false
	CombatActionRules.pay(caster, action)
	if action == "oil_bottle":
		logged.emit(tr("%s 기름병 사용") % caster.get_display_name())
	# 무빙샷 준비는 다른 동작을 실행하면 사라진다(궁수 문서).
	caster.moving_shot_ready = false
	return create_oil(caster, cell)


## 넘어진 유닛이 지금 일어날 수 있는지. 자기 턴에 남은 이동력이 일어서기 비용 이상이어야 한다.
func can_stand_up(actor: CombatUnit) -> bool:
	return (_can_move_now(actor) and actor.fallen
		and actor.movement_left >= CombatActionRules.standing_cost(actor.get_movement()))


## 넘어진 유닛이 일어난다. 비용은 최대 이동력의 절반(올림)이고 자기 턴에만 쓴다. 이동을 시도하면 먼저 이 비용을 낸다.
func stand_up(actor: CombatUnit) -> bool:
	if not can_stand_up(actor):
		return false
	var cost: int = CombatActionRules.standing_cost(actor.get_movement())
	actor.spend_movement(cost)
	actor.fallen = false
	logged.emit(tr("%s 일어남: 이동력 %d") % [actor.get_display_name(), cost])
	changed.emit()
	return true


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
	var revision: int = _revision
	target.hit_points = 0
	downed.emit(target)
	target.is_stunned = false
	target.status_effects.clear()
	target.clear_unit_effects()
	target.stealthed = false
	_keep_clock_slot(target)
	grounds.on_caster_incapacitated(target)
	if not _same_combat(target, revision):
		return
	turns.remove_unit(target)
	if not _same_combat(target, revision):
		return
	target.visible = false


## 쓰러지는 target의 턴 자리를 시계 슬롯으로 보관하고, target 바로 뒤에 걸린 슬롯을 그다음 유닛으로 옮긴다.
## 기절·화상·기간 있는 독도 시전자 전투 불능 뒤 시계 슬롯으로 유지한다 (동작 유형 기획서 4-5, #698, #359).
func _keep_clock_slot(target: CombatUnit) -> void:
	var next: CombatUnit = turns.next_unit(target)
	# next의 다음 턴 시작이 target 자리의 이번 순환 바로 뒤인지. next가 순서의 처음으로 돌면 다음 라운드 첫 시작이 그렇다.
	# 이미 시작한 유닛과 생성 라운드의 소환 유닛은 이번 순환에 다시 시작하지 않는다.
	var follows: bool = next != null and (turns.ordered_units.find(next) < turns.ordered_units.find(target)
		or not turns.is_turn_activated(next) and not turns.is_turn_finished(next))
	for slot: ClockSlot in _clock_slots.duplicate():
		if slot.caster == target or slot.anchor != target:
			continue
		if next == null:
			_clock_slots.erase(slot)
		else:
			slot.anchor = next
			# target이 이미 시작했는데 skip이 남았으면 줄인 몫은 target의 다음 라운드 시작 앞이고, next의 다음 시작도 그 뒤다.
			slot.skip = (slot.skip and turns.is_turn_activated(target)
				or _settle_clock_slot(slot.caster, slot.skip or turns.is_turn_activated(target), follows))
	if next != null and _has_unit_effects(target):
		# 자기 턴 시작의 틱으로 쓰러지면 다른 유닛이 이어 움직이기 전에 이번 몫(6-1 ⑥)을 줄인다.
		if target == _pending_decrease:
			_tick_unit_effects(target)
		var skip: bool = _settle_clock_slot(target, turns.is_turn_activated(target), follows)
		if _has_unit_effects(target):
			_clock_slots.append(ClockSlot.new(target, next, skip))
	_clock_slots = _clock_slots.filter(func(slot: ClockSlot) -> bool: return _has_unit_effects(slot.caster))


## 쓰러진 자리의 이번 순환 몫을 맞추고 skip을 돌려준다. 이미 줄였으면(paid) next의 다음 시작이 바로 뒤일 때 건너뛴다.
## 아직이고 next의 다음 시작이 다음 순환이면 그 사이에 줄일 기회가 없으므로 지금 줄인다(같은 묶음에서 뒤 유닛을 먼저 조작함).
func _settle_clock_slot(caster: CombatUnit, paid: bool, follows: bool) -> bool:
	if not paid and not follows:
		_tick_unit_effects(caster)
	return paid and follows


## 전투 포기(#286). 남은 아군을 모두 전투 불능으로 만들어 전멸과 똑같이 패배한다.
func give_up() -> void:
	if is_over():
		return
	var allies: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool:
		return unit.is_ally and unit.hit_points > 0)
	# 먼저 모두 0으로 두어 전투를 끝낸다. 하나씩 빼다 시작된 다음 적 묶음의 턴 시작 효과(과부하·화상)가 들지 않는다.
	for unit: CombatUnit in allies:
		unit.hit_points = 0
	for unit: CombatUnit in allies:
		incapacitate(unit)
	logged.emit(tr("전투 포기"))
	changed.emit()


func is_over() -> bool:
	var ally: bool = false
	var enemy: bool = false
	for unit: CombatUnit in units:
		if unit.hit_points > 0:
			ally = ally or unit.is_ally
			enemy = enemy or not unit.is_ally
	return not ally or not enemy


## 이번 턴에 도착할 수 있는 칸과 이동 비용. 현재 칸과 점유 칸은 빠진다.
## 넘어진 유닛은 일어서기 비용을 뺀 이동력으로 걸을 수 있는 칸을 본다.
func reachable_cells(actor: CombatUnit) -> Dictionary[Vector2i, int]:
	if not _can_move_now(actor):
		return {}
	var budget: int = actor.movement_left - (CombatActionRules.standing_cost(actor.get_movement()) if actor.fallen else 0)
	if budget < 0:
		return {}
	return grid.reachable_cells(actor, budget)


## 적이 다음 턴에 기본 공격으로 닿을 수 있는 칸(#556). 이동력 전체로 걸어 설 수 있는 칸에서 기본 공격 거리 안의 바닥이다.
## 남은 이동력·행동 자원·도약·스킬 사거리·엄폐는 보지 않고 AI 행동도 예고하지 않는다.
func threat_cells(enemy: CombatUnit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if enemy == null or enemy.is_ally or enemy.hit_points <= 0 or enemy.stealthed:
		return result
	var stands: Array[Vector2i] = [enemy.cell]
	stands.append_array(grid.reachable_cells(enemy, enemy.get_movement()).keys())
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
				if not grid.are_adjacent(stand, cell):
					continue
				seen[cell] = true
				result.append(cell)
	return result


## 사거리 2 이상은 높이를 보지 않고 맨해튼 거리만 본다. 설 수 있는 칸 전체에서 한 번에 퍼지는 BFS로 거리 1..range인 바닥을 구한다.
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
			for direction: Vector2i in CombatGrid.DIRECTIONS:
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
	for direction: Vector2i in CombatGrid.DIRECTIONS:
		if standing.has(stand + direction):
			return true
	for other: Vector2i in stands:
		if other != stand and CombatGrid.in_range(stand, other, attack_range):
			return true
	return false


## 아군 기본 선택 상태에서 이동 가능 영역 너머로 기본 공격이 닿는 바깥 칸 목록(#761).
## 행동이 없거나 기절·넘어짐 등으로 기본 공격을 쓸 수 없으면 비어 있으며 엄폐(#358)는 반영하지 않는다.
func attack_reach_cells(actor: CombatUnit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if actor == null or not actor.is_ally or not _can_act(actor) or not CombatActionRules.is_ready(actor, "attack"):
		return result
	var movable: Dictionary[Vector2i, int] = reachable_cells(actor)
	var stands: Array[Vector2i] = [actor.cell]
	stands.append_array(movable.keys())
	var attack_range: int = actor.get_attack_range()
	var seen: Dictionary[Vector2i, bool] = {}
	for stand: Vector2i in stands:
		for x: int in range(-attack_range, attack_range + 1):
			for y: int in range(-attack_range, attack_range + 1):
				var cell: Vector2i = stand + Vector2i(x, y)
				if seen.has(cell) or cell == actor.cell or movable.has(cell):
					continue
				if not grid.is_floor(cell) or grid.is_wall(cell) or not CombatGrid.in_range(stand, cell, attack_range):
					continue
				if attack_range == 1 and not grid.are_adjacent(stand, cell):
					continue
				seen[cell] = true
				result.append(cell)
	return result


## 현재 위치에서 선택한 동작의 사거리(또는 대상·조준·방향·착지 가능) 칸 목록(#761).
## 엄폐(#358)는 반영하지 않는다.
func action_range_cells(actor: CombatUnit, action: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if actor == null or not _can_act(actor):
		return cells
	if action == "vine_pull":
		return vine_pull_area_cells(actor)
	match CombatActionRules.target_mode(action):
		CombatActionRules.TargetMode.TARGET_UNIT:
			return _range_cells_for(actor, action)
		CombatActionRules.TargetMode.AIM_CELL:
			return aim_cells(actor, action)
		CombatActionRules.TargetMode.FACING:
			for cell: Vector2i in CombatGrid.neighbors(actor.cell):
				if _can_face(actor, action, cell):
					cells.append(cell)
		CombatActionRules.TargetMode.MOVE:
			if action == "jump":
				cells.assign(jump_cells(actor).keys())
			elif action == "moving_shot":
				cells = moving_shot_cells(actor)
	return cells


func _range_cells_for(actor: CombatUnit, action: String) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var bounds: Vector2i = CombatActionRules.range_bounds(actor, action)
	var kind: CombatActionRules.RangeKind = CombatActionRules.range_kind(action)
	if kind == CombatActionRules.RangeKind.ADJACENT or (kind == CombatActionRules.RangeKind.WEAPON and bounds.y == 1):
		for cell: Vector2i in CombatGrid.neighbors(actor.cell):
			if grid.is_floor(cell) and not grid.is_wall(cell) and grid.are_adjacent(actor.cell, cell):
				cells.append(cell)
		return cells
	if bounds.y < 0:
		return cells
	for y: int in range(maxi(0, actor.cell.y - bounds.y), mini(grid.map_size.y, actor.cell.y + bounds.y + 1)):
		for x: int in range(maxi(0, actor.cell.x - bounds.y), mini(grid.map_size.x, actor.cell.x + bounds.y + 1)):
			var cell: Vector2i = Vector2i(x, y)
			if grid.is_floor(cell) and not grid.is_wall(cell) and CombatGrid.in_range(actor.cell, cell, bounds.y, bounds.x):
				cells.append(cell)
	return cells


func _can_face(actor: CombatUnit, action: String, cell: Vector2i) -> bool:
	return can_sweep(actor, cell) if action == "sweep" else can_whistle(actor, cell)


func can_move(actor: CombatUnit, destination: Vector2i) -> bool:
	return reachable_cells(actor).has(destination)


func jump_cells(actor: CombatUnit) -> Dictionary[Vector2i, int]:
	var cells: Dictionary[Vector2i, int] = {}
	if not _can_act(actor) or not CombatActionRules.is_ready(actor, "jump"):
		return cells
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			var destination: Vector2i = actor.cell + Vector2i(x, y)
			var path: Array[Vector2i] = grid.jump_path(actor, destination)
			if path.is_empty():
				continue
			var cost: int = path.size() + maxi(grid.height_at(destination) - grid.height_at(actor.cell), 0)
			if cost <= actor.movement_left:
				cells[destination] = cost
	return cells


func jump_to(actor: CombatUnit, destination: Vector2i) -> bool:
	var cells: Dictionary[Vector2i, int] = jump_cells(actor)
	if not cells.has(destination):
		return false
	busy = true
	actor.moving_shot_ready = false
	changed.emit()
	if not grounds.try_leave_oil(actor):
		# 떠나기에서 넘어지면 도약이 취소되고 비용은 쓰지 않는다 (궁수 문서).
		_finish()
		return true
	var origin: Vector2i = actor.cell
	for reactor: CombatUnit in jump_reactors(actor, destination):
		await _opportunity_attack(reactor, actor)
		if actor.hit_points <= 0 or actor.movement_left == 0 or is_over() or _dodged(actor, origin):
			break
	if actor.hit_points <= 0:
		# 기회 공격으로 쓰러져도 점프 비용은 소비한다 (#407 개발 결정).
		actor.spend_movement(cells[destination])
		CombatActionRules.pay(actor, "jump")
		_finish()
		return true
	# 반사신경으로 회피한 점프는 취소된다. 보조 행동은 쓰고 점프의 이동력은 쓰지 않는다(회피의 이동력 1만 쓴 상태).
	if _dodged(actor, origin):
		CombatActionRules.pay(actor, "jump")
		logged.emit(tr("%s 점프: 회피로 취소, 보조 행동1 소비") % actor.get_display_name())
		_finish()
		return true
	# 괴력의 사내로 멈춘 점프는 비용을 돌려주지 않고 출발 칸에 남는다 (전사 문서).
	if actor.movement_left == 0:
		CombatActionRules.pay(actor, "jump")
		logged.emit(tr("%s 점프: 이동 정지, 보조 행동1 소비") % actor.get_display_name())
		_finish()
		return true
	actor.spend_movement(cells[destination])
	CombatActionRules.pay(actor, "jump")
	# 반격으로 마지막 적이 쓰러지면 비용만 소비하고 착지하지 않는다 (#407 답 7번).
	if not is_over():
		if jump_animation.is_valid():
			await jump_animation.call(actor, destination)
		_land(actor, destination)
	logged.emit(tr("%s 점프: 이동 %d, 보조 행동1 · 남은 이동 %d") % [
		actor.get_display_name(), cells[destination], actor.movement_left])
	_finish()
	return true


func jump_reactors(actor: CombatUnit, destination: Vector2i) -> Array[CombatUnit]:
	var reactors: Array[CombatUnit] = []
	if actor == null or actor.disengaged or actor.stealthed:
		return reactors
	for reactor: CombatUnit in units:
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


## 걷기 이동 경로에서 기회 공격이 유발되는 이탈 칸 목록(#733). 중복 없이 경로 순서를 유지한다.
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
	return _fall_damage_from(actor, actor.cell, destination)


func _fall_damage_from(actor: CombatUnit, origin: Vector2i, destination: Vector2i) -> int:
	var drop: int = grid.height_at(origin) - grid.height_at(destination)
	return ceili((drop - 2) * actor.get_max_hit_points() * 0.15) if drop >= 3 else 0


# _land와 같은 순서로 밀린 착지 결과를 안내한다.
func shove_landing(target: CombatUnit, destination: Vector2i) -> String:
	if grid.pits.has(destination):
		return tr("낙사")
	var notes: Array[String] = []
	if destination in grid.water_cells and target.get_status_count("burn") > 0:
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


## 걷기·점프 도착 칸이 물이면 서기 전에 읽는 물 칸 화상 규칙(#503)과 명중굴림 불리(#532). 물이 아니면 빈 문자열이다.
func water_note(cell: Vector2i) -> String:
	if cell not in grid.water_cells:
		return ""
	return tr("물 칸: 화상 해제 · 새 화상 걸리지 않음") + "\n" + tr("물: 명중굴림 불리")


func rock_landing(roll: CombatProps.RockRoll, target: CombatUnit) -> String:
	return props.rock_landing(roll, target)


func can_target(actor: CombatUnit, target: CombatUnit, action: String,
	from_cell: Vector2i = Vector2i(-1, -1), check_cover: bool = true) -> bool:
	if (actor == null or target == null or target.hit_points <= 0
		or action not in CombatActionRules.UNIT_TARGET_ACTIONS
		or (actor.is_ally == target.is_ally and action != "shove")
		or (action == "arrow_barrage" and mini(actor.aegisal_left, _barrage_cap(actor)) < 2)
		or not CombatActionRules.is_ready(actor, action)
		or not grid.can_target(actor, target, action, from_cell, check_cover)):
		return false
	# 은신 유닛은 적이 지정할 수 없다. 같은 편(플레이어의 밀치기 등)은 막지 않는다.
	if target.stealthed and actor.is_ally != target.is_ally:
		return false
	return true


## 칸 조준 동작이 고를 수 있는 칸 목록. 칸 조준 항목이 없는 동작은 비어 있다.
func aim_cells(actor: CombatUnit, action: String, from_cell: Vector2i = Vector2i(-1, -1)) -> Array[Vector2i]:
	if actor == null or CombatActionRules.aim_range(actor, action) < 0:
		return []
	var cells: Array[Vector2i] = grid.aim_cells(actor.cell if from_cell == Vector2i(-1, -1) else from_cell,
		CombatActionRules.aim_range(actor, action), CombatActionRules.aim_min_range(action),
		action in CombatActionRules.FIRE_ACTIONS)
	if action in CombatActionRules.OIL_ACTIONS:
		# 깔릴 칸이 하나도 없는 목표는 고를 수 없다(자원만 쓰고 효과 없는 던지기를 막는다).
		cells = cells.filter(func(cell: Vector2i) -> bool: return not oil_sites(cell).is_empty())
	return cells


func can_aim(actor: CombatUnit, action: String, cell: Vector2i, from_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	return cell in aim_cells(actor, action, from_cell)


## 목표 칸 기준 영역: 반경 안에서 목표 칸 바닥과 높이 차 1 이하인 고를 수 있는 칸. 목표 칸이 유효하지 않으면 비어 있다.
func aim_area(actor: CombatUnit, action: String, cell: Vector2i) -> Array[Vector2i]:
	if actor == null or action not in CombatActionRules.AIM_RADII:
		return []
	if action in CombatActionRules.OIL_ACTIONS:
		return oil_sites(cell)
	return grid.area_cells(cell, CombatActionRules.AIM_RADII[action], false, action in CombatActionRules.FIRE_ACTIONS)


## 휩쓸기의 대상: facing을 정면으로 둔 반달 5칸의 살아 있는 적을 시계방향 순서로 준다. 아군은 맞지 않는다.
func sweep_targets(actor: CombatUnit, facing: Vector2i) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	for cell: Vector2i in grid.sweep_cells(actor.cell, facing):
		var unit: CombatUnit = grid.unit_at(cell)
		if unit != null and unit.is_ally != actor.is_ally:
			targets.append(unit)
	return targets


## 정면은 맵 안의 인접 4칸 중 하나다. 반달에 적이 없어도 고를 수 있다 (#407 답 5a, 9-3 "효과가 없을 때" 비활성의 예외).
func can_sweep(actor: CombatUnit, facing: Vector2i) -> bool:
	return (actor != null and CombatActionRules.is_ready(actor, "sweep")
		and CombatGrid.distance(actor.cell, facing) == 1 and grid.is_inside(facing))


## 휩쓸기 대상의 명중률. 반달의 대각선 칸은 기본 공격 사거리 밖이라 attack_preview의 chance를 쓰지 않는다.
func sweep_chance(actor: CombatUnit, target: CombatUnit) -> float:
	var preview: CombatChecks.AttackPreview = grid.attack_preview(actor, target)
	if not preview.blocked_reason.is_empty():
		return 0.0
	return CombatChecks.hit_chance(actor.get_ability_sides(actor.get_attack_ability()), actor.get_hit_bonus(),
		grid.armor_class(target), preview.mode, actor.get_ability_modifier(actor.get_attack_ability()))


func can_use(actor: CombatUnit, action: String) -> bool:
	# 넘어진 유닛도 이동을 시도하면 일어서기 비용을 내고 걷는다(전투 설계 넘어짐). reachable_cells가 그 비용을 본다.
	if action == "move":
		return not reachable_cells(actor).is_empty()
	if not _can_act(actor):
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
	if CombatActionRules.target_mode(action) == CombatActionRules.TargetMode.AIM_CELL:
		return CombatActionRules.is_ready(actor, action) and not aim_cells(actor, action).is_empty()
	match action:
		"sweep":
			for cell: Vector2i in CombatGrid.neighbors(actor.cell):
				if can_sweep(actor, cell):
					return true
		"whistle":
			for cell: Vector2i in CombatGrid.neighbors(actor.cell):
				if can_whistle(actor, cell):
					return true
		"spin":
			return CombatActionRules.is_ready(actor, action) and not grid.opponents_in_area(actor, 1).is_empty()
		"spawn":
			return (CombatActionRules.is_ready(actor, action)
				and actor in turns.ordered_units and not grid.empty_neighbors(actor.cell).is_empty()
				and living_spiderling_count() < CombatActionRules.MAX_SPIDERLINGS)
		"jump":
			return not jump_cells(actor).is_empty()
		"moving_shot":
			return not moving_shot_cells(actor).is_empty()
		"second_wind", "potion":
			return CombatActionRules.is_ready(actor, action) and actor.hit_points < actor.get_max_hit_points()
		"holy_veil", "aegisal", "stealth", "battle_cry":
			return CombatActionRules.is_ready(actor, action)
		"vine_pull":
			return (CombatActionRules.is_ready(actor, action)
				and not vine_pull_targets(actor).is_empty()
				and not vine_pull_open_adjacent_cells(actor).is_empty())
		"disengage":
			return CombatActionRules.is_ready(actor, action) and not actor.disengaged and actor.movement_left > 0
	return false


func has_available_action(actor: CombatUnit) -> bool:
	# 넘어진 유닛은 일어나기가 할 수 있는 동작이다(#560).
	if actor != null and actor.fallen:
		return can_stand_up(actor)
	if not _can_act(actor):
		return false
	if actor.movement_left > 0 and not reachable_cells(actor).is_empty():
		return true
	for group: Array in CombatActionRules.GROUPS.slice(0, 2):
		for action: String in group:
			if can_use(actor, action):
				return true
	return false


## 아군 조작 화면에 보일 사용 불가 이유. 빈 문자열이면 지금 쓸 수 있다.
func unavailable_reason(actor: CombatUnit, action: String) -> String:
	var resource: CombatUnit.TurnResource = CombatActionRules.resource_of(action)
	var reaction: bool = resource == CombatUnit.TurnResource.REACTION
	if is_over() or (busy and not reaction):
		return tr("전투 입력 잠금")
	if not reaction and (actor != turns.current_unit or not actor.is_ally):
		return tr("아군의 자기 턴에만 사용")
	var shortfall: CombatActionRules.Shortfall = CombatActionRules.shortfall(actor, action)
	if shortfall == CombatActionRules.Shortfall.USES:
		if action in CombatActionRules.POTION_ITEM:
			return tr("보유 물약 없음")
		return tr("이번 전투의 횟수를 모두 씀") if action in CombatActionRules.USES_PER_COMBAT else tr("이번 막의 횟수를 모두 씀")
	if shortfall == CombatActionRules.Shortfall.RESOURCE:
		return tr("자원을 이미 씀")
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
	if action == "arrow_barrage" and mini(actor.aegisal_left, _barrage_cap(actor)) < 2:
		if actor.aegisal_left < 2:
			return tr("애기살 2발 필요")
		return tr("넘어짐: 일어난 뒤에 쓸 수 있음") if actor.fallen else tr("사거리 또는 대상 조건을 확인")
	if action in ["second_wind", "potion"] and actor.hit_points == actor.get_max_hit_points():
		return tr("HP가 이미 최대")
	if actor.fallen:
		return tr("넘어짐: 일어난 뒤에 쓸 수 있음")
	if not can_use(actor, action):
		if action == "vine_pull" and shortfall == CombatActionRules.Shortfall.NONE:
			if vine_pull_targets(actor).is_empty():
				return tr("반경 2칸 안에 끌려올 적이 없음")
			if vine_pull_open_adjacent_cells(actor).is_empty():
				return tr("인접한 빈 칸이 없음")
		return tr("이동이 없거나 이미 효과 적용 중") if action == "disengage" else tr("사거리 또는 대상 조건을 확인")
	return ""


func move_to(actor: CombatUnit, destination: Vector2i) -> bool:
	if not can_move(actor, destination):
		return false
	# 넘어진 유닛은 걷기 시도에 일어서기 비용을 먼저 낸다 (궁수 문서).
	if actor.fallen and not stand_up(actor):
		return false
	var ground_cells: Array[Vector2i] = []
	if not actor.is_ally:
		ground_cells = grounds.hazard_cells_for(actor)
	var path: Array[Vector2i] = grid.path_to(actor, destination, ground_cells)
	busy = true
	actor.moving_shot_ready = false
	changed.emit()
	var moved: int = 0
	for index: int in range(path.size()):
		var step: Vector2i = path[index]
		if actor.hit_points <= 0 or is_over():
			break
		# 기름 칸을 떠나기 직전에 미끌거림을 먼저 굴린다. 실패하면 이동이 취소되어 칸을 떠나지 않으므로 기회 공격도 없다.
		if not grounds.try_leave_oil(actor):
			break
		var origin: Vector2i = actor.cell
		if not actor.disengaged and not actor.stealthed:
			for reactor: CombatUnit in units:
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
		_clear_burn_in_water(actor)
		grounds.apply_to_unit(actor, true)
		_pick_up(actor)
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
	if not _can_act(actor) or not can_target(actor, target, "attack"):
		return false
	busy = true
	actor.moving_shot_ready = false
	_break_stealth(actor)
	CombatActionRules.pay(actor, "attack")
	changed.emit()
	await _perform_attack(actor, target, "attack")
	_arm_moving_shot(actor)
	_finish()
	return true


func _barrage_cap(actor: CombatUnit) -> int:
	if actor == null:
		return 0
	return int(actor.weapon.get("stats", {}).get("barrage_cap", 0))


func arrow_barrage(actor: CombatUnit, target: CombatUnit) -> bool:
	if not _can_act(actor) or not can_target(actor, target, "arrow_barrage"):
		return false
	var shots: int = mini(actor.aegisal_left, _barrage_cap(actor))
	if shots < 2:
		return false
	var revision: int = _revision
	busy = true
	actor.moving_shot_ready = false
	CombatActionRules.pay(actor, "arrow_barrage")
	actor.aegisal_left -= shots
	logged.emit(tr("애기살 퍼붓기: %s → %s · %d발") % [actor.get_display_name(), target.get_display_name(), shots])
	if revision != _revision:
		return true
	if not _same_combat(actor, revision) or not _same_combat(target, revision):
		_finish()
		return true
	if not is_over():
		_break_stealth(actor)
	if revision != _revision:
		return true
	if not _same_combat(actor, revision) or not _same_combat(target, revision):
		_finish()
		return true
	if not is_over():
		changed.emit()
	var fired: int = 0
	for shot: int in range(shots):
		if revision != _revision:
			return true
		if not _same_combat(actor, revision) or not _same_combat(target, revision):
			_finish()
			return true
		if actor.hit_points <= 0 or target.hit_points <= 0 or is_over():
			break
		var hit: bool = await _perform_attack(actor, target, "arrow_barrage")
		if revision != _revision:
			return true
		if not _same_combat(actor, revision) or not _same_combat(target, revision):
			_finish()
			return true
		if (is_over() and not hit) or (not hit and (actor.hit_points <= 0 or target.hit_points <= 0)):
			break
		fired += 1
		if hit:
			logged.emit(tr("애기살 %d발째: 명중 · 피해 %d") % [fired, last_damage])
		else:
			logged.emit(tr("애기살 %d발째: 피해 없음") % fired)
	if revision != _revision:
		return true
	if not (is_over() and fired == 0):
		logged.emit(tr("애기살 퍼붓기 종료: %d발 발사 · %d발 소모") % [fired, shots])
	if revision != _revision:
		return true
	if _same_combat(actor, revision):
		_arm_moving_shot(actor)
	_finish()
	return true


## 피해를 주는 공격 동작을 쓰는 순간 은신이 풀린다. 빗나가도 풀린다 (궁수 문서 「은신」).
func _break_stealth(actor: CombatUnit) -> void:
	if actor.stealthed:
		actor.stealthed = false
		logged.emit(tr("%s 은신 해제") % actor.get_display_name())


## 무빙샷: 행동으로 한 원거리 공격(지금은 기본 공격)을 마친 뒤, 이번 턴 첫 공격이면 도약할 수 있다 (궁수 문서).
func _arm_moving_shot(actor: CombatUnit) -> void:
	if (not is_instance_valid(actor) or actor.hit_points <= 0 or not CombatActionRules.belongs_to(actor, "moving_shot")
			or actor.moving_shot_spent):
		return
	actor.moving_shot_spent = true
	actor.moving_shot_ready = not is_over()


## 무빙샷으로 도약할 수 있는 칸: 상하좌우 1칸의 막히지 않은 빈 바닥, 높이 차 1 이하.
func moving_shot_cells(actor: CombatUnit) -> Array[Vector2i]:
	if actor == null or not actor.moving_shot_ready or not _can_act(actor):
		return []
	return grid.empty_neighbors(actor.cell)


## 이동력을 쓰지 않고 기회 공격 없이 1칸 도약한다. 착지는 물 칸·장판을 평소대로 처리한다.
func moving_shot(actor: CombatUnit, cell: Vector2i) -> bool:
	if cell not in moving_shot_cells(actor):
		return false
	busy = true
	actor.moving_shot_ready = false
	changed.emit()
	# 무빙샷 도약도 기름 칸을 떠날 때 굴린다. 실패하면 도약이 취소된다.
	if not grounds.try_leave_oil(actor):
		_finish()
		return true
	if jump_animation.is_valid():
		await jump_animation.call(actor, cell)
	_land(actor, cell)
	logged.emit(tr("%s 무빙샷: %d, %d로 도약") % [actor.get_display_name(), cell.x, cell.y])
	_finish()
	return true


## 장난스러운 화살(궁수, 행동, 무제한): 칸을 겨눈다. 지능 d6 눈이 속성(1 삐끗, 2~3 물, 4~6 화염)과 피해를 정한다.
## 칸에 유닛이 있으면(아군 포함) 솜씨 명중굴림을 하고, 속성은 명중과 무관하게 칸에 닿는다. 유닛 효과(피해·화상·화상 제거)는 명중해야 한다.
func trick_arrow(actor: CombatUnit, cell: Vector2i) -> bool:
	if not _can_act(actor) or not CombatActionRules.is_ready(actor, "trick_arrow") or not can_aim(actor, "trick_arrow", cell):
		return false
	busy = true
	actor.moving_shot_ready = false
	_break_stealth(actor)
	CombatActionRules.pay(actor, "trick_arrow")
	changed.emit()
	var revision: int = _revision
	var sides: int = actor.get_ability_sides(CombatUnit.Ability.INTELLIGENCE)
	var face: int = CombatChecks.face_value(sides, dice.roll(sides))
	var attribute: String = CombatActionRules.trick_attribute(face)
	logged.emit(tr("%s 장난스러운 화살: 지능 d%d = %d · %s") % [actor.get_display_name(), sides, face,
		{"": tr("삐끗"), "water": tr("물"), "fire": tr("화염")}[attribute]])
	var target: CombatUnit = grid.unit_at(cell)
	if target != null and target.hit_points <= 0:
		target = null
	if target != null and attack_animation.is_valid():
		await attack_animation.call(actor, target)
	elif target == null and cell_attack_animation.is_valid():
		await cell_attack_animation.call(actor, cell)
	if revision != _revision or is_over():
		return true
	var hit: bool = false
	if target != null and target.hit_points > 0:
		hit = await _roll_hit(actor, target, "trick_arrow")
		if revision != _revision or is_over():
			return true
	# 속성은 명중과 무관하게 먼저 칸에 닿는다. 그다음 유닛 효과를 적용한다.
	if not attribute.is_empty():
		touch_attribute(cell, attribute, actor)
	if hit and is_instance_valid(target) and target.hit_points > 0:
		last_damage_rolls = [face]
		last_damage = face
		_damage(target, face)
		logged.emit(tr("%s 피해 (장난스러운 화살 굴림 값): %d · HP %d") % [target.get_display_name(), face, target.hit_points])
		feedback.emit(target, str(face))
		struck.emit(actor, target, target.cell, true)
		if revision == _revision and target.hit_points > 0:
			if attribute == "fire":
				apply_status(actor, target, "burn")
			elif attribute == "water":
				_remove_burns(target)
				changed.emit()
	if revision != _revision:
		return true
	_arm_moving_shot(actor)
	_finish()
	return true


## 폭죽 화살(궁수, 행동, 막당 1): 반경 1의 칸에 화염이 닿아 점화하고, 영역 안의 모든 유닛(아군·자신 포함)이 민첩 내성굴림을 한다.
## 피해는 솜씨 d20 두 번의 합 + 레벨 항(한 번만)이고 성공하면 절반이다. 화상은 주지 않는다.
func firework_arrow(actor: CombatUnit, cell: Vector2i) -> bool:
	if (not _can_act(actor) or not CombatActionRules.is_ready(actor, "firework_arrow")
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
	_break_stealth(actor)
	CombatActionRules.pay(actor, "firework_arrow")
	logged.emit(tr_n("%s 폭죽 화살: %d, %d · 대상 %d명 · DC %d", "%s 폭죽 화살: %d, %d · 대상 %d명 · DC %d", targets.size()) % [
		actor.get_display_name(), cell.x, cell.y, targets.size(), dc])
	changed.emit()
	var revision: int = _revision
	if cell_attack_animation.is_valid():
		await cell_attack_animation.call(actor, cell)
	if revision != _revision or is_over():
		return true
	for area_cell: Vector2i in area:
		touch_attribute(area_cell, "fire", actor)
	for target: CombatUnit in targets:
		if revision != _revision or is_over():
			return true
		if target.hit_points > 0 and target.cell in area:
			await _firework_hit(actor, target, dc)
	if revision != _revision:
		return true
	_arm_moving_shot(actor)
	_finish()
	return true


## 폭죽 화살 대상 하나: 민첩 내성굴림 뒤 솜씨 d20 두 번의 합 + 레벨 항(장비의 솜씨 가감, 한 번만). 성공하면 절반(내림, 최소 1).
func _firework_hit(actor: CombatUnit, target: CombatUnit, dc: int) -> void:
	last_attack = null
	last_damage = 0
	last_damage_rolls.clear()
	var saved: CombatChecks.RollResult = _roll_save(target, "firework_arrow", dc)
	await _show_roll(_save_roll(target, "firework_arrow", dc))
	if target.hit_points <= 0 or is_over():
		return
	var ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, "firework_arrow")
	var sides: int = actor.get_ability_sides(ability)
	for _roll: int in 2:
		last_damage_rolls.append(CombatChecks.damage_roll(sides, dice))
	var level_term: int = actor.get_ability_modifier(ability)
	var total: int = maxi(1, int(last_damage_rolls[0]) + int(last_damage_rolls[1]) + level_term)
	last_damage = CombatChecks.halve_damage(total) if saved.success else total
	_damage(target, last_damage)
	logged.emit(tr("%s 피해 (폭죽 화살%s): %s d%d %s %+d = %d%s · HP %d") % [target.get_display_name(),
		tr(" 내성 성공 절반") if saved.success else "", CombatUnit.ability_name(ability), sides, str(last_damage_rolls),
		level_term, total, (" → %d" % last_damage) if saved.success else "", target.hit_points])
	feedback.emit(target, str(last_damage))
	struck.emit(actor, target, target.cell, true)


## 활 후려치기: 보조 행동으로 인접한 적을 힘 d6 명중굴림·피해. 명중하고 대상이 살아 있으면 1칸 밀친다(내성 없음).
## 밀려날 칸이 막혔으면 피해만 준다. 밀침은 강철 돌진과 같은 착지(낙하·낭떠러지·장판)다.
func bow_bash(actor: CombatUnit, target: CombatUnit) -> bool:
	if not _can_act(actor) or not can_target(actor, target, "bow_bash"):
		return false
	busy = true
	actor.moving_shot_ready = false
	_break_stealth(actor)
	CombatActionRules.pay(actor, "bow_bash")
	changed.emit()
	if await _perform_attack(actor, target, "bow_bash") and not is_over() and target.hit_points > 0:
		if grid.can_shove(actor, target):
			_land(target, grid.push_destination(actor.cell, target.cell))
			logged.emit(tr("%s 활 후려치기: %s 1칸 밀침") % [actor.get_display_name(), target.get_display_name()])
		else:
			logged.emit(tr("%s 활 후려치기: 밀려날 칸이 막혀 피해만") % actor.get_display_name())
	_finish()
	return true


func spin(actor: CombatUnit) -> bool:
	if not can_use(actor, "spin"):
		return false
	var targets: Array[CombatUnit] = grid.opponents_in_area(actor, 1)
	# DC는 시전 때 한 번 정하고 모든 대상의 내성굴림에 쓴다 (동작 유형 기획서 4-2).
	var dc: int = CombatActionRules.save_dc(actor, "spin")
	busy = true
	CombatActionRules.pay(actor, "spin")
	logged.emit(tr_n("%s 회전회오리: 인접 대상 %d명 · DC %d", "%s 회전회오리: 인접 대상 %d명 · DC %d", targets.size()) % [
		actor.get_display_name(), targets.size(), dc])
	changed.emit()
	for target: CombatUnit in targets:
		if actor.hit_points <= 0 or actor.is_stunned or actor != turns.current_unit or is_over():
			break
		if target.hit_points > 0 and target.cell in grid.area_cells(actor.cell, 1):
			await _perform_save(actor, target, "spin", dc)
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
	var cells: Array[Vector2i] = grid.empty_neighbors(actor.cell)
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
	for slot: ClockSlot in _clock_slots:
		if slot.anchor == actor:
			slot.anchor = child
	CombatActionRules.pay(actor, "spawn")
	logged.emit(tr("%s 새끼 낳기: %s") % [actor.get_display_name(), child.cell])
	_finish()
	return true


func use_self(actor: CombatUnit, action: String) -> bool:
	if action == "vine_pull" or not can_use(actor, action) or action not in CombatActionRules.SELF_TARGET:
		return false
	actor.moving_shot_ready = false
	CombatActionRules.pay(actor, action)
	match action:
		"second_wind":
			_heal(actor, dice.roll(10) + 1, tr("숨 고르기"))
		"holy_veil":
			# 굴림값은 눈 + 주사위 레벨 + 능력치 가감이고 기타 가산치를 더하지 않는다.
			var health_sides: int = actor.get_ability_sides(CombatUnit.Ability.HEALTH)
			var rolled: int = CombatChecks.damage_roll(health_sides, dice, actor.get_ability_modifier(CombatUnit.Ability.HEALTH))
			var had_shield: bool = actor.shield_points > 0
			var nolbu_granary: bool = loot.has_effect(actor, "nolbu_granary")
			if nolbu_granary:
				actor.shield_points = mini(actor.get_max_hit_points(), actor.shield_points + rolled)
			else:
				actor.shield_points = maxi(actor.shield_points, rolled)
			actor.shield_turns = CombatActionRules.SHIELD_TURNS
			if nolbu_granary and had_shield:
				logged.emit(tr("%s 성스러운 장막 · 방어막 +%d → 합계 %d") % [actor.get_display_name(),
					rolled, actor.shield_points])
			else:
				logged.emit(tr("%s 성스러운 장막: 건강 d%d [%d] · 방어막 %d, %d턴") % [actor.get_display_name(),
					health_sides, rolled, actor.shield_points, actor.shield_turns])
			feedback.emit(actor, tr("방어막 %d") % actor.shield_points)
		"battle_cry":
			var will_sides: int = actor.get_ability_sides(CombatUnit.Ability.WILL)
			var bonus: int = CombatChecks.damage_roll(will_sides, dice, actor.get_ability_modifier(CombatUnit.Ability.WILL))
			for unit: CombatUnit in units:
				if unit.hit_points > 0 and unit.is_ally == actor.is_ally:
					unit.battle_cry_bonus = bonus
					unit.battle_cry_turns = CombatActionRules.BATTLE_CRY_TURNS
					unit.battle_cry_source = actor
					feedback.emit(unit, tr("명중 +%d") % bonus)
			logged.emit(tr("%s 전투의 함성: 의지 d%d [%d] · 아군 명중 +%d, %d턴") % [actor.get_display_name(),
				will_sides, bonus, bonus, CombatActionRules.BATTLE_CRY_TURNS])
		"stealth":
			actor.stealthed = true
			logged.emit(tr("%s 은신: 다음 턴 시작까지 적이 지정할 수 없음") % actor.get_display_name())
			feedback.emit(actor, tr("은신"))
		"aegisal":
			# 상한 없이 누적한다(궁수 문서). 기본 공격마다 1발을 쓴다.
			actor.aegisal_left += 2
			logged.emit(tr("%s 애기살 급조: 애기살 %d발") % [actor.get_display_name(), actor.aegisal_left])
			feedback.emit(actor, tr("애기살 %d발") % actor.aegisal_left)
		"disengage":
			actor.disengaged = true
			logged.emit(tr("%s 물러서며 쏘기: 이번 턴 이동은 기회 공격 제외") % actor.get_display_name())
		"potion":
			_heal(actor, dice.roll(4) + dice.roll(4) + 2, tr("물약"))
	self_used.emit(actor, action)
	changed.emit()
	return true


## 효시의 대상: 고른 방향의 세 줄 띠 안의 살아 있는 적. 전투 유닛 목록 순서다 (궁수 문서).
func whistle_targets(actor: CombatUnit, facing: Vector2i) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	var band: Array[Vector2i] = grid.band_cells(actor.cell, facing)
	for unit: CombatUnit in units:
		if unit.hit_points > 0 and unit.is_ally != actor.is_ally and unit.cell in band:
			targets.append(unit)
	return targets


## 방향은 맵 안의 인접 4칸 중 하나다. 띠 안에 적이 없어도 고를 수 있다 (휩쓸기·폭죽 화살과 같음, 개발 결정 #500).
func can_whistle(actor: CombatUnit, facing: Vector2i) -> bool:
	return (_can_act(actor) and CombatActionRules.is_ready(actor, "whistle")
		and CombatGrid.distance(actor.cell, facing) == 1 and grid.is_inside(facing))


## 효시(궁수, 행동, 전투마다 1): 세 줄 띠 안의 적이 의지 내성굴림(DC 11)을 하고, 실패하면 산만함 2턴을 받는다. 피해는 없다.
## 대상은 시전 때 정하고 전투 유닛 목록 순서로 한 명씩 굴린다. 무빙샷은 켜지 않는다.
func whistle(actor: CombatUnit, facing: Vector2i) -> bool:
	if not can_whistle(actor, facing):
		return false
	var targets: Array[CombatUnit] = whistle_targets(actor, facing)
	var dc: int = CombatActionRules.save_dc(actor, "whistle")
	busy = true
	actor.moving_shot_ready = false
	CombatActionRules.pay(actor, "whistle")
	logged.emit(tr_n("%s 효시: %d, %d 방향 · 대상 %d명 · DC %d", "%s 효시: %d, %d 방향 · 대상 %d명 · DC %d", targets.size()) % [
		actor.get_display_name(), facing.x, facing.y, targets.size(), dc])
	changed.emit()
	var revision: int = _revision
	for target: CombatUnit in targets:
		if revision != _revision or is_over():
			return true
		if target.hit_points <= 0:
			continue
		last_attack = null
		last_damage = 0
		last_damage_rolls.clear()
		var saved: CombatChecks.RollResult = _roll_save(target, "whistle", dc)
		await _show_roll(_save_roll(target, "whistle", dc))
		if revision != _revision or is_over():
			return true
		if target.hit_points <= 0:
			continue
		if saved.success:
			logged.emit(tr("%s: 버팀") % target.get_display_name())
			continue
		target.distracted_turns = CombatActionRules.DISTRACTION_TURNS
		target.distracted_source = actor
		logged.emit(tr("%s: 산만함 %d턴") % [target.get_display_name(), CombatActionRules.DISTRACTION_TURNS])
		feedback.emit(target, tr("산만함"))
		changed.emit()
	if revision != _revision:
		return true
	_finish()
	return true


## 휩쓸기: 행동을 써서 facing을 정면으로 둔 반달 5칸의 적을 시전 때 확정하고, 시계방향으로 한 명씩 명중굴림한다.
func sweep(actor: CombatUnit, facing: Vector2i) -> bool:
	if not _can_act(actor) or not can_sweep(actor, facing):
		return false
	var targets: Array[CombatUnit] = sweep_targets(actor, facing)
	busy = true
	CombatActionRules.pay(actor, "sweep")
	logged.emit(tr_n("%s 휩쓸기: 대상 %d명", "%s 휩쓸기: 대상 %d명", targets.size()) % [actor.get_display_name(), targets.size()])
	swept.emit(actor, facing)
	changed.emit()
	for target: CombatUnit in targets:
		if actor.hit_points <= 0 or is_over():
			break
		await _perform_attack(actor, target, "sweep")
	_finish()
	return true


## 십자 베기: 행동과 보조 행동을 모두 써서 같은 대상을 기본 공격 2회. 첫 타격으로 쓰러지면 둘째는 취소한다.
func cross_slash(actor: CombatUnit, target: CombatUnit) -> bool:
	if not _can_act(actor) or not can_target(actor, target, "cross_slash"):
		return false
	busy = true
	CombatActionRules.pay(actor, "cross_slash")
	logged.emit(tr("%s 십자 베기: %s") % [actor.get_display_name(), target.get_display_name()])
	changed.emit()
	for strike: int in range(2):
		if actor.hit_points <= 0 or is_over():
			break
		if target.hit_points <= 0:
			logged.emit(tr("십자 베기: 대상이 쓰러져 둘째 타격 취소"))
			break
		await _perform_attack(actor, target, "cross_slash")
	_finish()
	return true


## 강철 돌진: 보조 행동과 이동력 1을 써서 인접한 적을 공격한다. 명중하면 피해 뒤 1칸 밀고 빈 칸으로 1칸 전진한다.
## 피해로 쓰러지면 밀침 없이 대상이 있던 칸으로 전진한다. 밀려날 칸이 맵 밖·장벽·나무 상자·바위·유닛·더 높은 칸이면
## 피해만 준다. 전진은 기회 공격을 받지 않는다.
func steel_charge(actor: CombatUnit, target: CombatUnit) -> bool:
	if not _can_act(actor) or not can_target(actor, target, "steel_charge"):
		return false
	busy = true
	CombatActionRules.pay(actor, "steel_charge")
	changed.emit()
	var origin: Vector2i = target.cell
	if await _perform_attack(actor, target, "steel_charge") and not is_over():
		if target.hit_points <= 0:
			if actor.hit_points > 0 and grid.unit_at(origin) == null:
				_land(actor, origin)
				logged.emit(tr("%s 강철 돌진: 쓰러진 대상의 칸으로 전진") % actor.get_display_name())
		elif grid.can_shove(actor, target):
			_land(target, grid.push_destination(actor.cell, origin))
			if actor.hit_points > 0 and not is_over() and grid.unit_at(origin) == null:
				_land(actor, origin)
			logged.emit(tr("%s 강철 돌진: 밀치고 전진") % actor.get_display_name())
		else:
			logged.emit(tr("%s 강철 돌진: 밀려날 칸이 막혀 피해만") % actor.get_display_name())
	_finish()
	return true


## 고사리 갑주의 덩굴 끌기 영향 칸: 전사 중심 맨해튼 거리 2 이하의 모든 바닥(시야·중간 칸·높이 불문).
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


## 덩굴 끌기 대상: 반경 2칸 안의 비인접(맨해튼 거리 2) 살아 있는 적.
func vine_pull_targets(actor: CombatUnit) -> Array[CombatUnit]:
	var targets: Array[CombatUnit] = []
	if actor == null:
		return targets
	for unit: CombatUnit in units:
		if (unit.hit_points > 0 and unit.is_ally != actor.is_ally
				and CombatGrid.distance(actor.cell, unit.cell) == 2):
			targets.append(unit)
	return targets


## 덩굴 끌기의 전사 인접 빈 칸: 상하좌우 4방향 중 바닥이며 막히지 않고 점유 유닛이 없는 칸.
func vine_pull_open_adjacent_cells(actor: CombatUnit) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if actor == null:
		return cells
	for cell: Vector2i in CombatGrid.neighbors(actor.cell):
		if grid.is_floor(cell) and not grid.is_blocked(cell) and grid.unit_at(cell) == null:
			cells.append(cell)
	return cells


## 대상이 끌려올 수 있는 전사 인접 빈 칸(대상보다 높지 않은 칸 중 유클리드 거리가 가장 가까운 칸들).
func vine_pull_destinations(actor: CombatUnit, target: CombatUnit) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var best_dist_sq: int = 1 << 30
	var target_height: int = grid.height_at(target.cell)
	for cell: Vector2i in vine_pull_open_adjacent_cells(actor):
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


## 고사리 갑주 덩굴 끌기(보조 행동, 전투마다 1회): 반경 2칸 안의 비인접 적을 가까운 순으로 힘 내성굴림해 인접 빈 칸으로 끌어온다.
func vine_pull(actor: CombatUnit) -> bool:
	if not can_use(actor, "vine_pull"):
		return false
	var ordered: Array[CombatUnit] = _order_vine_pull_targets(actor, vine_pull_targets(actor))
	var dc: int = CombatActionRules.save_dc(actor, "vine_pull")
	var revision: int = _revision
	busy = true
	actor.moving_shot_ready = false
	CombatActionRules.pay(actor, "vine_pull")
	logged.emit(tr("%s 덩굴 끌기 (대상 %d명 · 힘 내성 DC %d)") % [actor.get_display_name(), ordered.size(), dc])
	if revision != _revision:
		return true
	changed.emit()
	for target: CombatUnit in ordered:
		if revision != _revision:
			return true
		if is_over():
			break
		if target.hit_points <= 0:
			continue
		if target.is_stunned:
			logged.emit(tr("%s 기절 — 내성 판정 없음") % target.get_display_name())
			if revision != _revision:
				return true
			if is_over():
				break
			if target.hit_points <= 0:
				continue
		else:
			last_attack = null
			last_damage = 0
			last_damage_rolls.clear()
			var saved: CombatChecks.RollResult = _roll_save(target, "vine_pull", dc)
			await _show_roll(_save_roll(target, "vine_pull", dc))
			if revision != _revision:
				return true
			if is_over():
				break
			if target.hit_points <= 0:
				continue
			if saved.success:
				logged.emit(tr("%s 버팀") % target.get_display_name())
				continue
		var dests: Array[Vector2i] = vine_pull_destinations(actor, target)
		if dests.is_empty():
			logged.emit(tr("%s 끌려올 칸 없음") % target.get_display_name())
		else:
			var chosen: Vector2i = dests[0] if dests.size() == 1 else dests[dice.roll(dests.size()) - 1]
			_land(target, chosen)
			if revision != _revision:
				return true
			if is_over():
				break
			logged.emit(tr("%s 끌려옴") % target.get_display_name())
			if revision != _revision:
				return true
			if is_over():
				break
			feedback.emit(target, tr("끌려옴"))
			if revision != _revision:
				return true
			if is_over():
				break
			changed.emit()
	if revision != _revision:
		return true
	self_used.emit(actor, "vine_pull")
	_finish()
	return true


func pull(actor: CombatUnit, target: CombatUnit) -> bool:
	if not _can_act(actor) or not can_target(actor, target, "pull"):
		return false
	CombatActionRules.pay(actor, "pull")
	last_attack = null
	var dc: int = CombatActionRules.save_dc(actor, "pull")
	logged.emit(tr("%s 만능팔: %s · DC %d") % [actor.get_display_name(), target.get_display_name(), dc])
	var pulled: bool = not _roll_save(target, "pull", dc).success
	_show_roll_in_background(_save_roll(target, "pull", dc))
	if pulled:
		var cells: Array[Vector2i] = grid.pull_cells(actor, target)
		_land(target, cells[0] if cells.size() == 1 else cells[dice.roll(cells.size()) - 1])
	logged.emit(tr("만능팔 %s") % (tr("성공") if pulled else tr("실패")))
	feedback.emit(target, tr("끌어옴") if pulled else tr("만능팔 저항"))
	changed.emit()
	return true


func shove(actor: CombatUnit, target: CombatUnit) -> bool:
	if not _can_act(actor) or not can_target(actor, target, "shove"):
		return false
	actor.moving_shot_ready = false
	CombatActionRules.pay(actor, "shove")
	last_attack = null
	last_save = null
	var won: bool = not CombatActionRules.shove_saves(actor, target)
	if not won:
		var dc: int = CombatActionRules.save_dc(actor, "shove")
		logged.emit(tr("%s 밀치기: %s · DC %d") % [actor.get_display_name(), target.get_display_name(), dc])
		won = not _roll_save(target, "shove", dc).success
	feedback.emit(target, tr("밀치기 성공") if won else tr("밀치기 실패"))
	if won:
		_land(target, grid.push_destination(actor.cell, target.cell))
	logged.emit(tr("밀치기 %s") % (tr("성공") if won else tr("실패")))
	changed.emit()
	return true


func resolve_reaction(use_reaction: bool) -> bool:
	if pending_reactor == null:
		return false
	# 중복 클릭은 같은 반응을 두 번 소비하지 않는다.
	var reactor: CombatUnit = pending_reactor
	pending_reactor = null
	# 칸 없이 참으로만 답한 반사신경은 첫 후보 칸으로 회피한다.
	if use_reaction and pending_kind == "reflex" and not pending_cells.is_empty():
		_reflex_cell = pending_cells[0]
	reaction_decided.emit(use_reaction and _can_react(reactor))
	return true


## 반사신경 확인 창에서 회피할 칸을 고른다. 후보 칸이 아니면 거부한다.
func resolve_reflex(cell: Vector2i) -> bool:
	if pending_reactor == null or pending_kind != "reflex" or cell not in pending_cells:
		return false
	var reactor: CombatUnit = pending_reactor
	pending_reactor = null
	_reflex_cell = cell
	reaction_decided.emit(_can_react(reactor))
	return true


## 반사신경으로 회피할 수 있는 칸: 반응과 이동력 1이 남은 아군 궁수의 상하좌우 빈 칸. 쓸 수 없으면 빈 목록이다.
func reflex_cells(unit: CombatUnit) -> Array[Vector2i]:
	if (unit == null or not CombatActionRules.is_ready(unit, "reflex") or not _can_react(unit) or is_over()):
		return []
	return grid.empty_neighbors(unit.cell)


## 반응(기회 공격·반격)을 쓸 수 있는 유닛. 넘어지면 반응도 못 쓴다 (궁수 문서).
func _can_react(reactor: CombatUnit) -> bool:
	return reactor.hit_points > 0 and not reactor.is_stunned and not reactor.fallen


## reactor가 actor의 이동·점프에 기회 공격으로 반응할 수 있는지.
func _can_opportunity(reactor: CombatUnit, actor: CombatUnit) -> bool:
	return (_can_react(reactor) and reactor.is_ally != actor.is_ally
		and CombatActionRules.is_ready(reactor, "opportunity"))


func _can_act(actor: CombatUnit) -> bool:
	return _can_move_now(actor) and not actor.fallen


## 넘어짐을 뺀 행동 가능 상태. 넘어진 유닛의 이동 시도가 일어서기 비용을 계산할 때 쓴다.
func _can_move_now(actor: CombatUnit) -> bool:
	return (actor != null and actor == turns.current_unit and actor.hit_points > 0
		and not actor.is_stunned and not busy and not is_over())


## 기회 공격을 반사신경으로 회피했는지. 회피로 옮겼거나(칸이 바뀜), 기름 이탈에 실패해 제자리에서 넘어졌으면 이동은 멈춘다.
func _dodged(actor: CombatUnit, origin: Vector2i) -> bool:
	return actor.cell != origin or actor.fallen


## 인접 칸을 벗어나려는 actor에게 reactor가 하는 기회 공격. 아군은 확인 창으로 묻는다.
## 괴력의 사내: 전사의 기회 공격이 명중하면 actor의 이동력을 즉시 0으로 만든다. 묶음 확정의 자원 회복으로 돌아온다.
func _opportunity_attack(reactor: CombatUnit, actor: CombatUnit) -> void:
	var brawn: bool = CombatActionRules.belongs_to(reactor, "brawn")
	var prompt: String = tr("%s 벗어납니다. 기회 공격할까요? (명중률 %.1f%%)") % [
		CombatUnit.with_subject_particle(actor.get_display_name()), grid.attack_preview(reactor, actor).chance * 100.0]
	if brawn:
		prompt += "\n" + tr("명중하면 이동을 멈춥니다.")
	if not await _ask_reaction(reactor, "opportunity", prompt):
		return
	CombatActionRules.pay(reactor, "opportunity")
	if not reactor.is_ally:
		logged.emit(tr("%s 기회 공격: 반응 사용") % reactor.get_display_name())
	if await _perform_attack(reactor, actor, "opportunity") and brawn and actor.hit_points > 0:
		actor.movement_left = 0
		logged.emit(tr("%s 괴력의 사내: %s 이동 정지") % [reactor.get_display_name(), actor.get_display_name()])
		feedback.emit(actor, tr("이동 정지"))


## 반격: reactor를 겨눈 인접한 attacker의 명중굴림이 빗나가면 반응을 써서 명중굴림 없이 피해를 준다 (전사 문서).
func _counter(reactor: CombatUnit, attacker: CombatUnit) -> void:
	if not (CombatActionRules.is_ready(reactor, "counter") and reactor.is_ally != attacker.is_ally
		and _can_react(reactor)
		and attacker.hit_points > 0 and grid.are_adjacent(reactor.cell, attacker.cell)):
		return
	var ability: CombatUnit.Ability = CombatActionRules.damage_ability(reactor, "counter")
	var prompt: String = tr("%s의 공격이 빗나갔습니다. 반격할까요? (반드시 명중, 피해 %s d%d + 레벨 + 기타 가산치)") % [
		attacker.get_display_name(), CombatUnit.ability_name(ability), reactor.get_ability_sides(ability)]
	if not await _ask_reaction(reactor, "counter", prompt):
		return
	CombatActionRules.pay(reactor, "counter")
	if attack_animation.is_valid():
		await attack_animation.call(reactor, attacker)
	if reactor.hit_points <= 0 or attacker.hit_points <= 0 or is_over():
		return
	_deal_damage(reactor, attacker, "counter", false)


func _ask_reaction(reactor: CombatUnit, kind: String, prompt: String, cells: Array[Vector2i] = []) -> bool:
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
		_emit_reaction.call_deferred(kind, prompt)
		accepted = await reaction_decided
	reaction_answers.append(_reflex_cell if accepted and kind == "reflex" else accepted)
	logged.emit("%s %s: %s" % [reactor.get_display_name(), CombatActionRules.NAMES[kind], tr("사용") if accepted else tr("넘기기")])
	pending_kind = ""
	pending_cells = []
	return accepted


## 명중이 확정된 공격을 반사신경으로 피한다. 피했으면 true(피해·부가 효과 없음).
func _reflex(target: CombatUnit, attacker: CombatUnit) -> bool:
	var revision: int = _revision
	var cells: Array[Vector2i] = reflex_cells(target)
	if cells.is_empty() or target.is_ally == attacker.is_ally:
		return false
	var prompt: String = tr("%s의 공격이 명중했습니다. 피할까요? (이동력 1 사용)") % attacker.get_display_name()
	if not await _ask_reaction(target, "reflex", prompt, cells):
		return false
	var cell: Vector2i = _reflex_cell
	if not _same_combat(target, revision) or target.hit_points <= 0 or is_over():
		return true
	CombatActionRules.pay(target, "reflex")
	feedback.emit(target, tr("회피"))
	if not _same_combat(target, revision) or target.hit_points <= 0 or is_over():
		return true
	# 기름 칸을 떠나기 직전에 미끌거림을 굴린다. 실패하면 회피는 성립하고 이동만 취소되어 그 자리에서 넘어진다.
	if not grounds.try_leave_oil(target):
		logged.emit(tr("%s 반사신경: 회피, 기름에 미끄러져 제자리에서 넘어짐") % target.get_display_name())
		return true
	if jump_animation.is_valid():
		await jump_animation.call(target, cell)
	if not _same_combat(target, revision) or target.hit_points <= 0 or is_over():
		return true
	logged.emit(tr("%s 반사신경: %d, %d로 회피") % [target.get_display_name(), cell.x, cell.y])
	_land(target, cell)
	return true


## 굴림 연출이 끝날 때까지 기다린다. 연출 훅이 없으면 바로 넘어간다.
func _show_roll(roll: CombatDiceRoll) -> void:
	if roll_animation.is_valid():
		await roll_animation.call(roll)


## 중간에 멈출 수 없는 처리(턴 시작 효과, AI가 기다리지 않고 부르는 만능팔)에서 기다리지 않고 보이기만 한다.
func _show_roll_in_background(roll: CombatDiceRoll) -> void:
	if roll_animation.is_valid():
		roll_animation.call(roll)


func _emit_reaction(kind: String, prompt: String) -> void:
	reaction_requested.emit(kind, prompt)


func _can_continue_attack(actor: CombatUnit, target: CombatUnit, revision: int) -> bool:
	return (_same_combat(actor, revision) and _same_combat(target, revision)
		and actor.hit_points > 0 and target.hit_points > 0 and not is_over())


## 명중굴림 공격 한 번. 명중해서 피해를 줬으면 true다.
func _perform_attack(actor: CombatUnit, target: CombatUnit, action: String) -> bool:
	var revision: int = _revision
	if attack_animation.is_valid():
		await attack_animation.call(actor, target)
	if not _can_continue_attack(actor, target, revision):
		return false
	# 애기살은 기본 공격마다 명중과 관계없이 1발을 쓴다(궁수 문서).
	var aegisal: bool = action == "arrow_barrage" or _spend_aegisal(actor, action)
	if not await _roll_hit(actor, target, action):
		return false
	if not _can_continue_attack(actor, target, revision):
		return false
	_deal_damage(actor, target, action, false, aegisal)
	if not _same_combat(actor, revision):
		return true
	_try_honor_recovery(actor, action)
	return true


## 명예 회복: 내 턴에 유닛을 공격 동작으로 두 번째 맞힌 직후 회복 주사위 눈만큼 회복한다(턴당 1회).
func _try_honor_recovery(actor: CombatUnit, action: String) -> void:
	if (not is_instance_valid(actor) or actor.hit_points <= 0 or turns == null or turns.current_unit != actor
			or action not in HONOR_RECOVERY_ACTIONS or not loot.has_effect(actor, "honor_recovery")):
		return
	actor.honor_recovery_hits += 1
	if actor.honor_recovery_hits != 2:
		return
	var heal_sides: int = int(actor.weapon.get("stats", {}).get("heal_die", 0))
	if heal_sides <= 0:
		return
	var rolled: int = dice.roll(heal_sides)
	var before: int = actor.hit_points
	actor.hit_points = mini(actor.get_max_hit_points(), actor.hit_points + rolled)
	var healed_amount: int = actor.hit_points - before
	logged.emit(tr("명예 회복: 회복 d%d [%d] → HP +%d") % [heal_sides, rolled, healed_amount])
	healed.emit(actor, healed_amount)


## 명중굴림 하나와 로그·빗나감 처리. 명중했으면 true다(피해는 호출자가 준다). 빗나가면 반격, 명중하면 반사신경 반응을 처리하고, 반사신경으로 피하면 false다.
func _roll_hit(actor: CombatUnit, target: CombatUnit, action: String) -> bool:
	var revision: int = _revision
	var attack_ability: CombatUnit.Ability = CombatActionRules.hit_ability(actor, action)
	var attack_sides: int = actor.get_ability_sides(attack_ability)
	last_damage = 0
	last_damage_rolls.clear()
	last_save = null
	var preview: CombatChecks.AttackPreview = grid.attack_preview(actor, target, action)
	var hit_bonus: int = actor.get_hit_bonus()
	var armor_class: int = grid.armor_class(target)
	last_attack = CombatChecks.hit_roll(attack_sides, hit_bonus, armor_class, preview.mode, dice,
		actor.get_ability_modifier(attack_ability))
	await _show_roll(CombatDiceRoll.hit(actor, attack_sides, last_attack, last_attack.added(), armor_class, attack_ability))
	# 연출 중 일시정지 메뉴에서 전투를 포기할 수 있다. 끝난 전투에 결과를 적용하지 않는다.
	if not _can_continue_attack(actor, target, revision):
		return false
	var outcome: String = tr("명중") if last_attack.success else tr("빗나감")
	if last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS:
		outcome = tr("명중(절대성공)")
	elif last_attack.face == CombatChecks.Face.ABSOLUTE_FAILURE:
		outcome = tr("빗나감(절대실패)")
	if action != "arrow_barrage":
		logged.emit(tr("%s 공격(%s): %s d%d %s %+d = %d / AC %d · %s") % [
			actor.get_display_name(), CombatActionRules.roll_mode_text(last_attack.mode, preview.factors), CombatUnit.ability_name(attack_ability), attack_sides,
			str(last_attack.rolls), last_attack.added(), last_attack.total, armor_class, outcome])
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


## 내성굴림 피해형 동작의 대상 하나. 대상이 시전 때 정한 DC에 내성굴림하고, 성공하면 피해가 절반이다 (4-1).
func _perform_save(actor: CombatUnit, target: CombatUnit, action: String, dc: int) -> void:
	if attack_animation.is_valid():
		await attack_animation.call(actor, target)
	if actor.hit_points <= 0 or target.hit_points <= 0 or is_over():
		return
	last_attack = null
	last_damage = 0
	last_damage_rolls.clear()
	var saved: CombatChecks.RollResult = _roll_save(target, action, dc)
	await _show_roll(_save_roll(target, action, dc))
	if actor.hit_points <= 0 or target.hit_points <= 0 or is_over():
		return
	_deal_damage(actor, target, action, saved.success)


## 대상이 동작의 내성 능력치로 DC에 내성굴림하고 로그를 남긴다. 결과는 last_save에도 둔다 (4-1).
func _roll_save(target: CombatUnit, action: String, dc: int) -> CombatChecks.RollResult:
	var ability: CombatUnit.Ability = CombatActionRules.SAVE_ABILITIES[action]
	var sides: int = target.get_ability_sides(ability)
	last_save = CombatChecks.saving_throw(sides, target.get_defense_bonus(), dc, CombatActionRules.save_mode(target, ability, action), dice,
		target.get_ability_modifier(ability))
	logged.emit(tr("%s %s 내성(%s): %s d%d %s %+d = %d / DC %d · %s") % [target.get_display_name(),
		CombatUnit.ability_name(ability), CombatActionRules.roll_mode_text(last_save.mode, CombatActionRules.save_factors(target, ability, action)),
		CombatUnit.ability_name(ability), sides,
		str(last_save.rolls), last_save.added(), last_save.total, dc, _save_outcome(last_save)])
	return last_save


## 방금 굴린 내성굴림(last_save)을 화면용 굴림으로 만든다. 기준값은 DC다.
func _save_roll(target: CombatUnit, action: String, dc: int) -> CombatDiceRoll:
	var ability: CombatUnit.Ability = CombatActionRules.SAVE_ABILITIES[action]
	var sides: int = target.get_ability_sides(ability)
	return CombatDiceRoll.save(target, sides, last_save, last_save.added(), tr("DC"), dc, ability)


## 피해는 명중·내성 굴림과 무관하게 피해 능력치 주사위를 새로 굴린다 (능력치 기획서 4-9).
func _deal_damage(actor: CombatUnit, target: CombatUnit, action: String, halved: bool, best_of_two: bool = false) -> void:
	var damage_ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, action)
	var damage_sides: int = actor.get_ability_sides(damage_ability)
	last_damage_rolls.append(CombatChecks.damage_roll(damage_sides, dice, actor.get_ability_modifier(damage_ability)))
	# 애기살: 피해 굴림을 두 번 해서 높은 값을 쓴다.
	if best_of_two:
		last_damage_rolls.append(CombatChecks.damage_roll(damage_sides, dice, actor.get_ability_modifier(damage_ability)))
	var damage_bonus: int = CombatActionRules.damage_bonus(actor, action)
	var rolled_total: int = damage_bonus + (int(last_damage_rolls.max()) if best_of_two else 0)
	if not best_of_two:
		for rolled: int in last_damage_rolls:
			rolled_total += rolled
	rolled_total = maxi(1, rolled_total)
	if action == "sweep":
		# 휩쓸기 고유 규칙: ⌈굴림값 ÷ 2⌉ + 기타 가산치. 굴림값은 눈 + 주사위 레벨이라 레벨을 따로 더하지 않는다.
		# #407 질문 4의 답(레벨은 한 번만, 전사 문서 휩쓸기)과 같은 식이다. 파티 레벨은 #477에서 오른다.
		last_damage = maxi(1, ceili(last_damage_rolls[0] / 2.0) + damage_bonus)
	else:
		last_damage = CombatChecks.halve_damage(rolled_total) if halved else rolled_total
	_damage(target, last_damage)
	if action == "arrow_barrage":
		# 퍼붓기는 발마다 명중 여부와 피해를 한 줄로 기록한다.
		pass
	elif action == "sweep":
		logged.emit(tr("%s 피해 (휩쓸기 ÷2 올림): %s d%d %s → %d %+d = %d · HP %d") % [target.get_display_name(),
			CombatUnit.ability_name(damage_ability), damage_sides, str(last_damage_rolls),
			ceili(last_damage_rolls[0] / 2.0), damage_bonus, last_damage, target.hit_points])
	elif action == "counter":
		logged.emit(tr("%s 피해 (반격, 반드시 명중): %s d%d %s %+d = %d · HP %d") % [target.get_display_name(),
			CombatUnit.ability_name(damage_ability), damage_sides, str(last_damage_rolls),
			damage_bonus, last_damage, target.hit_points])
	elif best_of_two:
		logged.emit(tr("%s 피해 (애기살, 높은 값): %s d%d %s %+d = %d · HP %d") % [target.get_display_name(),
			CombatUnit.ability_name(damage_ability), damage_sides, str(last_damage_rolls),
			damage_bonus, last_damage, target.hit_points])
	elif halved:
		logged.emit(tr("%s 피해 (내성 성공 절반): %s d%d %s %+d = %d → %d · HP %d") % [target.get_display_name(),
			CombatUnit.ability_name(damage_ability), damage_sides, str(last_damage_rolls),
			damage_bonus, rolled_total, last_damage, target.hit_points])
	else:
		logged.emit(tr("%s 피해: %s d%d %s %+d = %d · HP %d") % [target.get_display_name(),
			CombatUnit.ability_name(damage_ability), damage_sides, str(last_damage_rolls),
			damage_bonus, last_damage, target.hit_points])
	feedback.emit(target, str(last_damage))
	if is_instance_valid(target):
		struck.emit(actor, target, target.cell, true)


## 요인이 붙은 내성굴림의 이유 글(개발 결정, #500). 요인이 없으면 빈 문자열이라 기존 로그 문구가 그대로다.
func _save_reason(unit: CombatUnit, ability: CombatUnit.Ability) -> String:
	var factors: CombatChecks.RollFactors = CombatActionRules.save_factors(unit, ability)
	if factors.disadvantages.is_empty():
		return ""
	return CombatActionRules.roll_mode_text(factors.mode(), factors)


func _save_outcome(result: CombatChecks.RollResult) -> String:
	if result.face == CombatChecks.Face.ABSOLUTE_SUCCESS:
		return tr("성공(절대성공)")
	if result.face == CombatChecks.Face.ABSOLUTE_FAILURE:
		return tr("실패(절대실패)")
	return tr("성공") if result.success else tr("실패")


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
	CombatActionRules.pay(caster, "fog")
	grounds.place_fog(caster, cell, area, dc)
	return true


func fog_cast_count(caster: CombatUnit) -> int:
	return grounds.fog_cast_count(caster)


func fog_cells(caster: CombatUnit = null) -> Array[Vector2i]:
	return grounds.fog_cells(caster)


## 유닛의 화상 중첩을 모두 지운다.
func _remove_burns(unit: CombatUnit) -> void:
	for effect: CombatUnit.StatusEffect in unit.status_effects.duplicate():
		if effect.kind == "burn":
			unit.status_effects.erase(effect)


func _clear_burn_in_water(unit: CombatUnit) -> void:
	if unit.cell not in grid.water_cells or unit.get_status_count("burn") == 0:
		return
	var revision: int = _revision
	_remove_burns(unit)
	changed.emit()
	if not _same_combat(unit, revision):
		return
	logged.emit(tr("%s 물: 화상 해제") % unit.get_display_name())
	if not _same_combat(unit, revision):
		return
	feedback.emit(unit, tr("물: 화상 해제"))


func _land(target: CombatUnit, destination: Vector2i) -> void:
	var revision: int = _revision
	var amount: int = fall_damage(target, destination)
	target.cell = destination
	if grid.pits.has(destination):
		# 낙사는 피해가 아니라 전투 불능이라 방어막이 받지 않는다.
		_damage(target, target.hit_points, true)
		if not _same_combat(target, revision):
			return
		logged.emit(tr("%s 낙사: 전투 불능") % target.get_display_name())
		if not _same_combat(target, revision):
			return
		feedback.emit(target, tr("낙사"))
		return
	_clear_burn_in_water(target)
	if not _same_combat(target, revision):
		return
	if amount > 0:
		_damage(target, amount)
		if not _same_combat(target, revision):
			return
		# 낙하 피드백 전에 착지 위치와 HP를 화면에 반영한다.
		changed.emit()
		if not _same_combat(target, revision):
			return
		logged.emit(tr("%s 낙하 피해: %d · HP %d") % [target.get_display_name(), amount, target.hit_points])
		if not _same_combat(target, revision):
			return
		feedback.emit(target, str(amount))
	if not _same_combat(target, revision):
		return
	grounds.apply_to_unit(target, true)
	if _same_combat(target, revision):
		_pick_up(target)


## 방어막이 HP보다 먼저 모든 피해(공격, 화상·독, 낙하, 과부하)를 받는다. pierce는 낙사처럼 방어막을 지나친다.
func _damage(target: CombatUnit, amount: int, pierce: bool = false) -> void:
	var revision: int = _revision
	var absorbed: int = 0 if pierce else mini(target.shield_points, amount)
	if absorbed > 0:
		target.shield_points -= absorbed
		var remaining_shield: int = target.shield_points
		var shattered: bool = loot.has_effect(target, "nolbu_granary") and remaining_shield > 0
		if shattered:
			target.shield_points = 0
			target.shield_turns = 0
		elif target.shield_points == 0:
			target.shield_turns = 0
		amount -= absorbed
		logged.emit(tr("%s 방어막: %d 흡수 · 남은 방어막 %d") % [target.get_display_name(), absorbed, remaining_shield])
		if not _same_combat(target, revision):
			return
		if shattered:
			logged.emit(tr("%s 방어막 소멸(남은 %d)") % [target.get_display_name(), remaining_shield])
			if not _same_combat(target, revision):
				return
	var before: int = target.hit_points
	target.hit_points = maxi(0, target.hit_points - amount)
	var lost_hp: bool = target.hit_points < before
	var revived: bool = lost_hp and target.hit_points == 0 and not pierce and _revive_with_ninth_life(target)
	if lost_hp or absorbed > 0:
		hit_landed.emit()
		damaged.emit(target)
	if not _same_combat(target, revision):
		return
	if revived:
		logged.emit(tr("아홉 번째 목숨: %s 부활 · HP %d") % [target.get_display_name(), target.hit_points])
	elif target.hit_points == 0:
		incapacitate(target)


func _revive_with_ninth_life(unit: CombatUnit) -> bool:
	var restored_hp: int = loot.ninth_life_revival_hp(unit)
	if restored_hp == 0:
		return false
	unit.armor = unit.armor.duplicate(true)
	unit.armor["stats"]["used"] = 1
	unit.hit_points = restored_hp
	unit.status_effects.clear()
	unit.is_stunned = false
	unit.stun_source = null
	unit.fallen = false
	unit.overloaded = false
	unit.distracted_turns = 0
	unit.distracted_source = null
	_clock_slots = _clock_slots.filter(func(slot: ClockSlot) -> bool: return _has_unit_effects(slot.caster))
	return true


func _same_combat(unit: CombatUnit, revision: int) -> bool:
	return revision == _revision and is_instance_valid(unit) and unit in units


func _heal(actor: CombatUnit, amount: int, name: String) -> void:
	var before: int = actor.hit_points
	actor.hit_points = mini(actor.get_max_hit_points(), actor.hit_points + amount)
	logged.emit(tr("%s %s: HP +%d → %d") % [actor.get_display_name(), name, actor.hit_points - before, actor.hit_points])
	healed.emit(actor, actor.hit_points - before)


func _finish() -> void:
	busy = false
	changed.emit()
