class_name CombatStatusClock
extends RefCounted
## 상태 이상·잔류 효과·시계 슬롯 생명주기와 HUD/머리 위 상태 투영을 통합 관리한다.

const POISON_DC: int = 4
const SCRAP_ROBOTS: Array[CombatUnit.Kind] = [CombatUnit.Kind.SCRAP_ROBOT_1000,
	CombatUnit.Kind.SCRAP_ROBOT_2000, CombatUnit.Kind.SCRAP_ROBOT_3000]
## 명예 회복: 자기 턴에 타격 명중 횟수를 세는 공격 동작.
const HONOR_RECOVERY_ACTIONS: Array[String] = ["attack", "sweep", "cross_slash", "steel_charge"]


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


var _resolution: CombatResolution
var _clock_slots: Array[ClockSlot] = []
## 턴 시작의 틱까지 처리했고 기간 감소는 아직인 유닛. 이 틱으로 쓰러지면 쓰러질 때 바로 줄인다.
var _pending_decrease: CombatUnit
var _clear_ground_entered: Callable
var _apply_ground_to_unit: Callable
var _tick_persistent_grounds: Callable
var _has_persistent_grounds: Callable
## 집중이 끝날 때 그 집중으로 유지하던 효과(개미지옥)를 지운다. 시전자를 받는다.
var _end_concentration_effects: Callable


func bind(resolution: CombatResolution, clear_ground_entered: Callable = Callable(),
		apply_ground_to_unit: Callable = Callable(), tick_persistent_grounds: Callable = Callable(),
		has_persistent_grounds: Callable = Callable(), end_concentration_effects: Callable = Callable()) -> void:
	_resolution = resolution
	_clear_ground_entered = clear_ground_entered
	_apply_ground_to_unit = apply_ground_to_unit
	_tick_persistent_grounds = tick_persistent_grounds
	_has_persistent_grounds = has_persistent_grounds
	_end_concentration_effects = end_concentration_effects


func clear() -> void:
	_clock_slots.clear()
	_pending_decrease = null


func save_slots(units: Array[CombatUnit]) -> Array:
	var saved: Array = []
	for slot: ClockSlot in _clock_slots:
		saved.append([units.find(slot.caster), units.find(slot.anchor), slot.skip])
	return saved


func load_slots(raw_slots: Array, units: Array[CombatUnit]) -> void:
	_clock_slots.clear()
	_pending_decrease = null
	for saved: Array in raw_slots:
		_clock_slots.append(ClockSlot.new(units[saved[0]], units[saved[1]], saved[2]))


static func is_valid_slots(raw_slots: Variant, count: int) -> bool:
	if not (raw_slots is Array and raw_slots.size() <= count):
		return false
	var unit_index: Callable = func(index: Variant) -> bool:
		return index is int and index >= 0 and index < count
	return (raw_slots.all(func(saved: Variant) -> bool:
			return (saved is Array and saved.size() == 3 and unit_index.call(saved[0])
				and unit_index.call(saved[1]) and saved[0] != saved[1] and saved[2] is bool))
		and raw_slots.all(func(saved: Array) -> bool:
			return raw_slots.filter(func(other: Array) -> bool: return other[0] == saved[0]).size() == 1))


static func is_valid_cross_state(clock_slots: Array, saved_units: Array, order: Array) -> bool:
	# 시계 슬롯은 쓰러진 시전자의 자리다. 시전자가 살아 있으면 두 번 줄고, 기준 유닛이 쓰러졌으면 줄지 않는다.
	for slot: Array in clock_slots:
		if slot[0] in order or slot[1] not in order:
			return false
	# 기절은 시전자의 차례나 쓰러진 시전자의 시계 슬롯이 와야 풀린다.
	for saved: Dictionary in saved_units:
		if saved.stunned and saved.hit_points > 0:
			var has_clock_slot: bool = clock_slots.any(func(slot: Array) -> bool: return slot[0] == saved.stun_source)
			if not has_clock_slot and (saved_units[saved.stun_source].hit_points <= 0
					or saved.stun_source not in order):
				return false
	return true


## 해제 정책 1: 전투 불능 시 대상의 상태·효과를 지우고 시전자 시계 슬롯을 보존한다.
func on_incapacitated(target: CombatUnit) -> void:
	end_concentration(target, tr("전투 불능"))
	target.is_stunned = false
	target.status_effects.clear()
	target.clear_unit_effects()
	target.stealthed = false
	keep_clock_slot(target)


## 해제 정책 2: 아홉 번째 목숨 부활 시 상태 이상·기절·넘어짐·과부하·산만함을 지우고 시계 슬롯을 정리한다.
func on_revived(unit: CombatUnit) -> void:
	unit.status_effects.clear()
	unit.is_stunned = false
	unit.stun_source = null
	unit.fallen = false
	unit.overloaded = false
	unit.distracted_turns = 0
	unit.distracted_source = null
	prune_clock_slots()


## 해제 정책 3a: 묶음이 확정될 때 이번 턴형 효과(기회 공격 면제·명예 회복 타격 수)를 소멸한다.
static func on_group_confirmed(group: Array[CombatUnit]) -> void:
	for unit: CombatUnit in group:
		unit.disengaged = false
		unit.honor_recovery_hits = 0


## 해제 정책 4: 스테이지 시작·재시작 시 이전 전투의 상태 이상과 잔류 효과를 초기화한다.
static func clear_on_stage_start(unit: CombatUnit) -> void:
	unit.is_stunned = false
	unit.status_effects.clear()
	unit.clear_unit_effects()
	unit.aegisal_left = 0
	unit.stealthed = false
	unit.fallen = false
	unit.oil_slipped = false
	unit.concentration_turns = 0


## 해제 정책 3b: 턴 시작 순서에 따라 시계 슬롯 처리 → 기절·넘어짐·은신 해제 → 과부하·장판·화상/독 틱 → 기간 감소 → 과부하 화상 부여.
func on_turn_started(unit: CombatUnit) -> void:
	# 쓰러진 시전자의 자리는 이 유닛 바로 앞이라 이 유닛의 시작보다 먼저 줄인다.
	for slot: ClockSlot in _clock_slots.duplicate():
		if slot.anchor == unit:
			if slot.skip:
				slot.skip = false
			else:
				tick_unit_effects(slot.caster)
	# 턴 시작 순서: ① 기절 해제 → ② 시작 시 발동 → ③ 시전자 기준 기간 감소 (전투 시스템 기획서 6-1).
	var start_revision: int = _resolution.revision
	_pending_decrease = unit
	# 넘어짐은 자기 실제 턴 시작에 비용과 굴림 없이 풀린다. 기름 1회 굴림도 이 턴을 위해 다시 연다 (궁수 문서).
	unit.fallen = false
	unit.oil_slipped = false
	if unit.stealthed:
		unit.stealthed = false
		_resolution.logged.emit(tr("%s 은신 해제") % unit.get_display_name())
	_clear_stun_from(unit)
	# 집중은 시전한 턴 뒤 자기 턴 시작이 세 번 지나면 끝난다(기름 장판과 같은 시계). 살아 있는 시전자만 집중하므로 시계 슬롯이 없다.
	if unit.concentration_turns == 1:
		end_concentration(unit, tr("%d턴 지남") % CombatActionRules.CONCENTRATION_TURNS)
	elif unit.concentration_turns > 1:
		unit.concentration_turns -= 1
	if _clear_ground_entered.is_valid():
		_clear_ground_entered.call(unit)
	clear_burn_in_water(unit)
	if unit.overloaded and unit.hit_points > 0 and not _resolution.is_over():
		_resolution.damage(unit, CombatActionRules.OVERLOAD_SELF_DAMAGE)
		_resolution.logged.emit(tr("%s 과부하: 자기 피해 %d · HP %d") % [unit.get_display_name(), CombatActionRules.OVERLOAD_SELF_DAMAGE, unit.hit_points])
		_resolution.feedback.emit(unit, tr("과부하 %d") % CombatActionRules.OVERLOAD_SELF_DAMAGE)
	if _apply_ground_to_unit.is_valid():
		_apply_ground_to_unit.call(unit, false)
	var poison_checked: bool = false
	for effect: CombatUnit.StatusEffect in unit.status_effects.duplicate():
		if unit.hit_points <= 0 or _resolution.is_over():
			break
		if effect not in unit.status_effects:
			continue
		var status_name: String = tr("화상") if effect.kind == "burn" else tr("독")
		if effect.kind == "poison" and not poison_checked:
			poison_checked = true
			var health_sides: int = unit.get_ability_sides(CombatUnit.Ability.HEALTH)
			# 턴 시작 처리는 중간에 멈추지 않는다. 확정된 굴림을 보이기만 하고 기다리지 않는다.
			var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, effect.dc)
			var poison_reason: String = _resolution.save_reason(unit, CombatUnit.Ability.HEALTH)
			_resolution.logged.emit(tr("%s 독 제거(건강 내성%s): 건강 d%d %s %+d = %d / DC %d · %s") % [unit.get_display_name(),
				"" if poison_reason.is_empty() else " · " + poison_reason, health_sides, str(saved.rolls), saved.added(), saved.total, effect.dc, _resolution.save_outcome(saved)])
			# 실패는 뒤따르는 독 틱 팝업이 효과 이름을 보인다.
			if saved.success:
				_resolution.feedback.emit(unit, tr("독 제거"))
			if unit.hit_points <= 0 or _resolution.is_over():
				break
			if effect not in unit.status_effects:
				continue
			if saved.success:
				unit.status_effects.erase(effect)
				continue
		var amount: int = _resolution.dice.roll(4) if effect.kind == "burn" else CombatActionRules.poison_tick_damage
		_resolution.damage(unit, amount)
		_resolution.logged.emit(tr("%s %s: %d · HP %d") % [unit.get_display_name(), status_name, amount, unit.hit_points])
		_resolution.feedback.emit(unit, "%s %d" % [status_name, amount])
		if start_revision == _resolution.revision and is_instance_valid(unit):
			_resolution.status_ticked.emit(unit, effect.kind, amount)
	_pending_decrease = null
	# 틱으로 쓰러졌으면 이번 몫은 쓰러질 때 이미 줄였다.
	if start_revision == _resolution.revision and not _resolution.is_over() and unit.hit_points > 0:
		decrease_durations(unit)
	# 6-1의 7번: 기간 감소 뒤에 걸어 새 화상이 기간 2를 온전히 가진다.
	if (unit.overloaded and unit.kind in SCRAP_ROBOTS and _resolution.is_same_combat(unit, start_revision)
			and unit.hit_points > 0 and not _resolution.is_over()):
		_emit_overload_burn(unit, start_revision)
	if start_revision == _resolution.revision:
		_resolution.changed.emit()


## 과부하 고철로봇이 반경 1(높이 차 1 이하)의 모든 유닛에게 판정 없이 화상 1중첩을 건다.
func _emit_overload_burn(robot: CombatUnit, start_revision: int) -> void:
	for target: CombatUnit in _resolution.units.duplicate():
		if not _resolution.is_same_combat(robot, start_revision) or _resolution.is_over():
			return
		if target == robot or not _resolution.grid.are_adjacent(robot.cell, target.cell):
			continue
		if apply_status(robot, target, "burn"):
			if not _resolution.is_same_combat(robot, start_revision) or _resolution.is_over():
				return
			_resolution.logged.emit(tr("%s 과부하: %s 화상 부여") % [robot.get_display_name(), target.get_display_name()])
			if not _resolution.is_same_combat(robot, start_revision) or _resolution.is_over():
				return
			_resolution.feedback.emit(target, tr("화상"))


## unit이 시전자인 유닛 효과·상태 이상·장판의 기간을 1 줄이고 0이면 해제한다.
func decrease_durations(unit: CombatUnit) -> void:
	tick_unit_effects(unit)
	prune_clock_slots()


func prune_clock_slots() -> void:
	var kept: Array[ClockSlot] = []
	for slot: ClockSlot in _clock_slots:
		if _has_unit_effects(slot.caster):
			kept.append(slot)
	_clock_slots = kept


## 시전자 기준 시계의 유닛 효과(기절, 성스러운 장막, 전투의 함성, 산만함, 화상, 기간이 있는 독)와 장판을 1턴 줄인다 (동작 유형 기획서 4-5).
func tick_unit_effects(caster: CombatUnit) -> void:
	var units: Array[CombatUnit] = _resolution.units
	# 살아 있는 시전자의 기절은 턴 시작 1단계(6-1)에서 이미 풀린다. 시전자가 쓰러졌으면 시계 슬롯이 여기서 푼다(#359).
	if caster.hit_points <= 0:
		_clear_stun_from(caster)
	if caster.shield_turns > 0:
		caster.shield_turns -= 1
		if caster.shield_turns == 0:
			caster.shield_points = 0
			_resolution.logged.emit(tr("%s 성스러운 장막 만료") % caster.get_display_name())
	var expired: Array[String] = []
	for target: CombatUnit in units:
		if target.battle_cry_source == caster and target.battle_cry_turns > 0:
			target.battle_cry_turns -= 1
			if target.battle_cry_turns == 0:
				target.battle_cry_bonus = 0
				target.battle_cry_source = null
				expired.append(target.get_display_name())
	if not expired.is_empty():
		_resolution.logged.emit(tr("전투의 함성 만료: %s") % ", ".join(expired))
	var calmed: Array[String] = []
	for target: CombatUnit in units:
		if target.distracted_source == caster and target.distracted_turns > 0:
			target.distracted_turns -= 1
			if target.distracted_turns == 0:
				target.distracted_source = null
				calmed.append(target.get_display_name())
	if not calmed.is_empty():
		_resolution.logged.emit(tr("산만함 만료: %s") % ", ".join(calmed))
	# 화상과 기간이 있는 독 상태 이상도 시전자가 쓰러졌어도 시계 슬롯으로 줄인다(#698, #359). 장판 만료 로그 전에 정리한다.
	for target: CombatUnit in units:
		for effect: CombatUnit.StatusEffect in target.status_effects.duplicate():
			if effect.source == caster and effect.turns_left > 0:
				effect.turns_left -= 1
				if effect.turns_left == 0:
					target.status_effects.erase(effect)
	# 불·독안개·기름 장판은 시전 순서대로 줄인다. 시전자가 쓰러졌어도 시계 슬롯이 이 길로 줄인다.
	if _tick_persistent_grounds.is_valid():
		_tick_persistent_grounds.call(caster)


func _clear_stun_from(caster: CombatUnit) -> void:
	for target: CombatUnit in _resolution.units:
		if target.stun_source == caster:
			target.is_stunned = false


func clears_stun_on_turn_start(unit: CombatUnit) -> bool:
	if not unit.is_stunned or unit.stun_source == null:
		return false
	for slot: ClockSlot in _clock_slots:
		if slot.anchor == unit and not slot.skip and slot.caster == unit.stun_source:
			return true
	return false


func _has_unit_effects(caster: CombatUnit) -> bool:
	for unit: CombatUnit in _resolution.units:
		if ((unit.hit_points > 0 and unit.is_stunned and unit.stun_source == caster)
				or unit.battle_cry_source == caster or unit.distracted_source == caster):
			return true
		for effect: CombatUnit.StatusEffect in unit.status_effects:
			if effect.source == caster and effect.turns_left > 0:
				return true
	return _has_persistent_grounds.is_valid() and bool(_has_persistent_grounds.call(caster))


## 쓰러지는 target의 턴 자리를 시계 슬롯으로 보관하고, target 바로 뒤에 걸린 슬롯을 그다음 유닛으로 옮긴다.
## 기절·화상·기간 있는 독도 시전자 전투 불능 뒤 시계 슬롯으로 유지한다 (동작 유형 기획서 4-5, #698, #359).
func keep_clock_slot(target: CombatUnit) -> void:
	var turns: CombatTurns = _resolution.turns
	if turns == null:
		prune_clock_slots()
		return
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
			tick_unit_effects(target)
		var skip: bool = _settle_clock_slot(target, turns.is_turn_activated(target), follows)
		if _has_unit_effects(target):
			_clock_slots.append(ClockSlot.new(target, next, skip))
	prune_clock_slots()


## 쓰러진 자리의 이번 순환 몫을 맞추고 skip을 돌려준다. 이미 줄였으면(paid) next의 다음 시작이 바로 뒤일 때 건너뛴다.
## 아직이고 next의 다음 시작이 다음 순환이면 그 사이에 줄일 기회가 없으므로 지금 줄인다(같은 묶음에서 뒤 유닛을 먼저 조작함).
func _settle_clock_slot(caster: CombatUnit, paid: bool, follows: bool) -> bool:
	if not paid and not follows:
		tick_unit_effects(caster)
	return paid and follows


## 새 유닛이 old_anchor 바로 앞에 삽입될 때, old_anchor에 걸린 시계 슬롯의 기준을 new_anchor로 옮긴다.
func reassign_anchor(old_anchor: CombatUnit, new_anchor: CombatUnit) -> void:
	for slot: ClockSlot in _clock_slots:
		if slot.anchor == old_anchor:
			slot.anchor = new_anchor


func apply_status(source: CombatUnit, target: CombatUnit, kind: String,
		dc: int = POISON_DC, allow_downed_source: bool = false) -> bool:
	var units: Array[CombatUnit] = _resolution.units
	if (not is_instance_valid(source) or not is_instance_valid(target)
		or source not in units or target not in units or (not allow_downed_source and source.hit_points <= 0) or target.hit_points <= 0
		or kind not in ["stun", "burn", "poison"]
		or kind == "poison" and (dc < 1 or dc > CombatUnit.SAVED_INT_LIMIT)):
		return false
	if kind == "burn" and target.cell in _resolution.grid.water_cells:
		return false
	if kind == "poison" and target.is_poison_immune():
		return false
	if kind == "stun":
		if target.is_boss():
			return false
		target.is_stunned = true
		target.stun_source = source
		prune_clock_slots()
		end_concentration(target, tr("기절"))
	else:
		if target.get_status_count(kind) >= 3:
			return false
		target.status_effects.append(CombatUnit.StatusEffect.new(kind, source, 2 if kind == "burn" else 4, dc))
	_resolution.status_applied.emit(target, kind)
	_resolution.changed.emit()
	return true


func apply_fallen(unit: CombatUnit) -> void:
	unit.fallen = true
	_resolution.status_applied.emit(unit, "fallen")
	_resolution.logged.emit(tr("%s 넘어짐") % unit.get_display_name())
	_resolution.feedback.emit(unit, tr("넘어짐"))
	_resolution.changed.emit()


## 독안개로 얻은 독 중첩은 기간이 없고(turns_left 0) 시전자가 쓰러져도 남는다.
func apply_fog_poison(source: CombatUnit, target: CombatUnit, dc: int) -> void:
	target.status_effects.append(CombatUnit.StatusEffect.new("poison", source, 0, dc))
	_resolution.status_applied.emit(target, "poison")
	_resolution.logged.emit(tr("%s 독안개: 독 부여") % target.get_display_name())
	_resolution.feedback.emit(target, tr("독"))
	_resolution.changed.emit()


## 집중을 시작한다(마법사 문서 「개미지옥」). 집중 중에는 행동·보조 행동·반응을 쓸 수 없다(CombatActionRules.shortfall).
func start_concentration(unit: CombatUnit) -> void:
	unit.concentration_turns = CombatActionRules.CONCENTRATION_TURNS


## 집중을 끝내고 그 집중의 효과를 바로 지운다. 이동 시도, 최대 턴, 전투 불능, 기절에서 부른다. 집중 중이 아니면 아무것도 하지 않는다.
## 피해는 집중을 끊지 않는다.
func end_concentration(unit: CombatUnit, reason: String) -> void:
	if unit.concentration_turns == 0:
		return
	unit.concentration_turns = 0
	_resolution.logged.emit(tr("%s 집중 끝: %s") % [unit.get_display_name(), reason])
	if _end_concentration_effects.is_valid():
		_end_concentration_effects.call(unit)
	_resolution.changed.emit()


func mark_oil_slipped(unit: CombatUnit) -> void:
	unit.oil_slipped = true


## 유닛의 화상 중첩을 모두 지운다.
func remove_burns(unit: CombatUnit) -> void:
	for effect: CombatUnit.StatusEffect in unit.status_effects.duplicate():
		if effect.kind == "burn":
			unit.status_effects.erase(effect)


func clear_burn_in_water(unit: CombatUnit) -> void:
	if unit.cell not in _resolution.grid.water_cells or unit.get_status_count("burn") == 0:
		return
	var start_revision: int = _resolution.revision
	remove_burns(unit)
	_resolution.changed.emit()
	if not _resolution.is_same_combat(unit, start_revision):
		return
	_resolution.logged.emit(tr("%s 물: 화상 해제") % unit.get_display_name())
	if not _resolution.is_same_combat(unit, start_revision):
		return
	_resolution.feedback.emit(unit, tr("물: 화상 해제"))


## 넘어진 유닛이 지금 일어날 수 있는지. 자기 턴에 남은 이동력이 일어서기 비용 이상이어야 한다.
func can_stand_up(actor: CombatUnit) -> bool:
	return (can_move_now(actor) and actor.fallen
		and actor.movement_left >= CombatActionRules.standing_cost(actor.get_movement()))


## 넘어진 유닛이 일어난다. 비용은 최대 이동력의 절반(올림)이고 자기 턴에만 쓴다. 이동을 시도하면 먼저 이 비용을 낸다.
func stand_up(actor: CombatUnit) -> bool:
	if not can_stand_up(actor):
		return false
	var cost: int = CombatActionRules.standing_cost(actor.get_movement())
	actor.spend_movement(cost)
	actor.fallen = false
	_resolution.logged.emit(tr("%s 일어남: 이동력 %d") % [actor.get_display_name(), cost])
	_resolution.changed.emit()
	return true


## 돌갑옷은 대상이 이동력을 써서 이동을 시작하면 풀린다(마법사 문서). 강제 이동과 바위 썰매는 부르지 않는다.
func break_stone_armor(unit: CombatUnit) -> void:
	if unit.stone_armored:
		unit.stone_armored = false
		_resolution.logged.emit(tr("%s 돌갑옷 해제: 이동") % unit.get_display_name())


func break_stealth(actor: CombatUnit) -> void:
	if actor.stealthed:
		actor.stealthed = false
		_resolution.logged.emit(tr("%s 은신 해제") % actor.get_display_name())


func apply_holy_veil(actor: CombatUnit) -> void:
	# 건강 굴림값 = max(1, 눈 + 주사위 레벨 + 장비의 건강 가감). 기타 가산치는 더하지 않는다.
	var health_sides: int = actor.get_ability_sides(CombatUnit.Ability.HEALTH)
	var rolled: int = CombatChecks.damage_roll(health_sides, _resolution.dice, actor.get_ability_modifier(CombatUnit.Ability.HEALTH))
	var had_shield: bool = actor.shield_points > 0
	var nolbu_granary: bool = _resolution.loot.stacks_shield_on_reapply(actor)
	if nolbu_granary:
		actor.shield_points = mini(actor.get_max_hit_points(), actor.shield_points + rolled)
	else:
		actor.shield_points = maxi(actor.shield_points, rolled)
	actor.shield_turns = CombatActionRules.SHIELD_TURNS
	if nolbu_granary and had_shield:
		_resolution.logged.emit(tr("%s 성스러운 장막 · 방어막 +%d → 합계 %d") % [actor.get_display_name(),
			rolled, actor.shield_points])
	else:
		_resolution.logged.emit(tr("%s 성스러운 장막: %s [%d] · 방어막 %d, %d턴") % [actor.get_display_name(),
			CombatResolution.rolled_die_text(actor, CombatUnit.Ability.HEALTH), rolled, actor.shield_points, actor.shield_turns])
	_resolution.feedback.emit(actor, tr("방어막 %d") % actor.shield_points)


## 흑요석 로브(유니크 아이템 3-6): 전투가 시작될 때 착용자가 지능 주사위를 한 번 굴려 눈만큼 방어막을 얻는다.
## 판정이 아니라 레벨·가감·절대면을 적용하지 않는다. 기간이 없어 shield_turns는 0이다.
func apply_obsidian_robe(unit: CombatUnit) -> void:
	if unit.hit_points <= 0 or not _resolution.loot.has_effect(unit, CombatLoot.OBSIDIAN_ROBE):
		return
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.INTELLIGENCE)
	var start_revision: int = _resolution.revision
	var rolled: int = _resolution.dice.roll(sides)
	unit.shield_points = rolled
	unit.shield_turns = 0
	_resolution.logged.emit(tr("흑요석 로브: 방어막 d%d [%d] → +%d") % [sides, rolled, rolled])
	if not _resolution.is_same_combat(unit, start_revision):
		return
	_resolution.feedback.emit(unit, tr("방어막 %d") % rolled)


## 전투가 끝나면 기간 없는 방어막(흑요석 로브)이 사라진다. 정비에서 로브를 벗어도 남지 않는다.
func clear_lasting_shields() -> void:
	for unit: CombatUnit in _resolution.units:
		if unit.shield_turns == 0:
			unit.shield_points = 0


func apply_battle_cry(actor: CombatUnit) -> void:
	var will_sides: int = actor.get_ability_sides(CombatUnit.Ability.WILL)
	var bonus: int = CombatChecks.damage_roll(will_sides, _resolution.dice, actor.get_ability_modifier(CombatUnit.Ability.WILL))
	for unit: CombatUnit in _resolution.units:
		if unit.hit_points > 0 and unit.is_ally == actor.is_ally:
			unit.battle_cry_bonus = bonus
			unit.battle_cry_turns = CombatActionRules.BATTLE_CRY_TURNS
			unit.battle_cry_source = actor
			_resolution.feedback.emit(unit, tr("명중 +%d") % bonus)
	_resolution.logged.emit(tr("%s 전투의 함성: %s [%d] · 아군 명중 +%d, %d턴") % [actor.get_display_name(),
		CombatResolution.rolled_die_text(actor, CombatUnit.Ability.WILL), bonus, bonus, CombatActionRules.BATTLE_CRY_TURNS])


func apply_distraction(actor: CombatUnit, target: CombatUnit) -> void:
	target.distracted_turns = CombatActionRules.DISTRACTION_TURNS
	target.distracted_source = actor
	_resolution.logged.emit(tr("%s: 산만함 %d턴") % [target.get_display_name(), CombatActionRules.DISTRACTION_TURNS])
	_resolution.feedback.emit(target, tr("산만함"))
	_resolution.changed.emit()


## 명예 회복: 내 턴에 유닛을 공격 동작으로 두 번째 맞힌 직후 회복 주사위 눈만큼 회복한다(턴당 1회).
func record_honor_recovery_hit(actor: CombatUnit, action: String) -> void:
	if (not is_instance_valid(actor) or actor.hit_points <= 0 or _resolution.turns == null
			or _resolution.turns.current_unit != actor
			or action not in HONOR_RECOVERY_ACTIONS):
		return
	var heal_sides: int = _resolution.loot.honor_recovery_heal_die(actor)
	if heal_sides <= 0:
		return
	actor.honor_recovery_hits += 1
	if actor.honor_recovery_hits != 2:
		return
	var rolled: int = _resolution.dice.roll(heal_sides)
	var before: int = actor.hit_points
	actor.hit_points = mini(actor.get_max_hit_points(), actor.hit_points + rolled)
	var healed_amount: int = actor.hit_points - before
	_resolution.logged.emit(tr("명예 회복: 회복 d%d [%d] → HP +%d") % [heal_sides, rolled, healed_amount])
	_resolution.healed.emit(actor, healed_amount)


## 반응(기회 공격·반격)을 쓸 수 있는 유닛. 넘어지면 반응도 못 쓴다 (궁수 문서).
func can_react(reactor: CombatUnit) -> bool:
	return reactor.hit_points > 0 and not reactor.is_stunned and not reactor.fallen


func can_act(actor: CombatUnit) -> bool:
	return can_move_now(actor) and not actor.fallen


## 넘어짐을 뺀 행동 가능 상태. 넘어진 유닛의 이동 시도가 일어서기 비용을 계산할 때 쓴다.
func can_move_now(actor: CombatUnit) -> bool:
	return (actor != null and _resolution.turns != null and actor == _resolution.turns.current_unit
		and actor.hit_points > 0 and not actor.is_stunned and not _resolution.busy and not _resolution.is_over())


static func periodic_status_entry(unit: CombatUnit, kind_name: String) -> Dictionary:
	var count: int = unit.get_status_count(kind_name)
	if count <= 0:
		return {}
	var indefinite: bool = false
	var max_turns: int = 0
	var save_dc: int = POISON_DC
	var dc_found: bool = false
	for effect: CombatUnit.StatusEffect in unit.status_effects:
		if effect.kind != kind_name:
			continue
		if effect.turns_left == 0:
			indefinite = true
		else:
			max_turns = maxi(max_turns, effect.turns_left)
		if kind_name == "poison" and not dc_found and effect.dc > 0:
			save_dc = effect.dc
			dc_found = true
	if kind_name == "burn":
		var burn_label: String = "%s%d" % [TranslationServer.tr("화상"), count]
		var burn_heading: String = (
			TranslationServer.tr("화상 %d중첩 (최대 %d턴)") % [count, max_turns]
			if max_turns > 0
			else TranslationServer.tr("화상 %d중첩") % count
		)
		return {
			"id": kind_name,
			"count": count,
			"label": burn_label,
			"tooltip": burn_heading + "\n" + TranslationServer.tr("내 턴이 시작될 때 중첩마다 피해를 1d4 받습니다.\n물 칸에 들어가거나 물 속성에 닿으면 모두 풀립니다.")
		}
	var label: String = "%s%d" % [TranslationServer.tr("독"), count]
	var heading: String
	if indefinite:
		label += "(%s)" % TranslationServer.tr("기간 없음")
		heading = TranslationServer.tr("독 %d중첩 (기간 없음)") % count
	else:
		heading = TranslationServer.tr("독 %d중첩 (최대 %d턴)") % [count, max_turns]
	return {
		"id": kind_name,
		"count": count,
		"label": label,
		"tooltip": heading + "\n" + TranslationServer.tr("내 턴이 시작될 때 중첩마다 피해를 %d 받습니다.\n내 턴이 시작될 때 건강 내성굴림(DC %d)에 성공하면 첫 독 중첩 1개가 풀립니다.") % [CombatActionRules.poison_tick_damage, save_dc]
	}


## 개미지옥 칸에 선 유닛의 상태 항목. 유닛 정보 상태 줄과 유닛 위 호버 설명이 함께 쓴다(마법사 문서 「개미지옥」 표시).
static func antlion_entry(unit: CombatUnit) -> Dictionary:
	return {
		"id": "antlion",
		"label": TranslationServer.tr("개미지옥"),
		"tooltip": TranslationServer.tr("개미지옥\n명중굴림이 불리합니다.\n두더지 발이 있어 이동 제약은 받지 않습니다.") if unit.has_mole_feet()
			else TranslationServer.tr("개미지옥\n명중굴림이 불리합니다.\n이 칸에서 이동을 시작하면 이동력이 절반(올림)이 됩니다.\n떠나려면 힘 내성(DC %d)에 성공해야 합니다. 실패하면 그 턴의 이동력을 모두 잃습니다.") % CombatGrounds.ESCAPE_DC
	}


## in_antlion은 유닛이 개미지옥 칸에 서 있는지다. 장판 위의 효과라 유닛에 저장하지 않으므로 부르는 쪽이 격자에서 알려 준다.
static func status_entries(unit: CombatUnit, phalanx: int, in_antlion: bool = false) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if unit.concentration_turns > 0:
		entries.append({
			"id": "concentration",
			"label": TranslationServer.tr("집중 %d턴") % unit.concentration_turns,
			"tooltip": TranslationServer.tr("집중 %d턴\n행동·보조 행동·반응을 쓸 수 없습니다.\n이동하려 하거나 기절·전투 불능이 되면 끝나고 개미지옥·갈라진 대지가 사라집니다.\n피해를 받아도 풀리지 않습니다.") % unit.concentration_turns
		})
	if in_antlion:
		entries.append(antlion_entry(unit))
	if unit.stone_armored:
		entries.append({
			"id": "stone_armor",
			"label": TranslationServer.tr("돌갑옷"),
			"tooltip": TranslationServer.tr("돌갑옷\nAC가 %d 오릅니다.\n이동력을 써서 이동하면 사라집니다. 밀침 같은 강제 이동으로는 사라지지 않습니다.") % CombatActionRules.STONE_ARMOR_BONUS
		})
	if unit.is_stunned:
		entries.append({
			"id": "stun",
			"label": TranslationServer.tr("기절"),
			"tooltip": TranslationServer.tr("기절\n행동·이동·반응을 쓸 수 없고 나를 겨눈 공격이 유리합니다.\n시전자의 다음 턴 시작에 풀립니다.")
		})
	if unit.fallen:
		var cost: int = CombatActionRules.standing_cost(unit.get_movement())
		entries.append({
			"id": "fallen",
			"label": TranslationServer.tr("넘어짐"),
			"tooltip": TranslationServer.tr("넘어짐\n행동·보조 행동·반응을 쓸 수 없고 민첩 내성굴림이 불리합니다.\n이동력 %d로 일어서거나 다음 내 턴 시작에 풀립니다.") % cost
		})
	if unit.stealthed:
		entries.append({
			"id": "stealth",
			"label": TranslationServer.tr("은신"),
			"tooltip": TranslationServer.tr("은신\n적이 공격·스킬 대상으로 지정할 수 없습니다. 범위·장판은 맞습니다.\n피해를 주는 공격을 쓰거나 다음 내 턴 시작에 풀립니다.")
		})
	for kind_name: String in ["burn", "poison"]:
		var periodic: Dictionary = periodic_status_entry(unit, kind_name)
		if not periodic.is_empty():
			entries.append(periodic)
	# 켜지기 전에는 과부하 조건을 보인다(#503). 호버 설명은 기존 overload_text()를 재사용한다(#796).
	var overload: String = CombatActionRules.overload_status(unit)
	if not overload.is_empty():
		var overload_tip: String = CombatActionRules.overload_text(unit)
		if overload_tip.is_empty():
			overload_tip = TranslationServer.tr("과부하\n턴마다 행동을 2번 합니다.\n턴이 시작될 때 피해를 %d 받습니다.") % CombatActionRules.OVERLOAD_SELF_DAMAGE
		entries.append({"label": overload, "tooltip": overload_tip})
	if unit.is_boss():
		entries.append({
			"label": TranslationServer.tr("기절 면역"),
			"tooltip": TranslationServer.tr("기절 면역\n기절 상태에 걸리지 않습니다.")
		})
	if unit.pull_cooldown > 0:
		entries.append({
			"label": TranslationServer.tr("만능팔 대기"),
			"tooltip": TranslationServer.tr("만능팔 대기\n대기 중이라 만능팔을 쓸 수 없습니다.\n다음 내 턴 시작마다 대기가 줄어듭니다.")
		})
	if unit.aegisal_left > 0:
		entries.append({
			"label": TranslationServer.tr("애기살 %d발") % unit.aegisal_left,
			"tooltip": TranslationServer.tr("애기살 %d발\n기본 공격마다 1발을 쓰고 피해 주사위를 2번 굴려 높은 값을 씁니다.\n전투가 끝나면 사라집니다.") % unit.aegisal_left
		})
	if unit.disengaged:
		entries.append({
			"label": TranslationServer.tr("기회 공격 면제"),
			"tooltip": TranslationServer.tr("기회 공격 면제\n이번 턴의 남은 이동에서 기회 공격을 받지 않습니다.\n이번 턴 묶음이 끝나면 풀립니다.")
		})
	if unit.shield_points > 0:
		var nolbu_shield: bool = CombatLoot.unit_shatters_shield_on_hit(unit)
		var shield_label: String = (
			TranslationServer.tr("방어막 %d (%d턴 · 피격 소멸)")
			if nolbu_shield
			else TranslationServer.tr("방어막 %d (%d턴)")
		) % [unit.shield_points, unit.shield_turns]
		var shield_tip: String = (
			TranslationServer.tr("방어막 %d (%d턴)\nHP보다 먼저 모든 피해를 최대 %d까지 대신 받습니다.\n피해를 받으면 방어막이 깎인 뒤 남은 방어막이 전부 사라집니다.\n%d턴이 지나면 사라집니다.")
			if nolbu_shield
			else TranslationServer.tr("방어막 %d (%d턴)\nHP보다 먼저 모든 피해를 최대 %d까지 대신 받습니다.\n피해를 모두 흡수하거나 %d턴이 지나면 사라집니다.")
		) % [unit.shield_points, unit.shield_turns, unit.shield_points, unit.shield_turns]
		if unit.shield_turns == 0:
			shield_label = TranslationServer.tr("방어막 %d") % unit.shield_points
			shield_tip = TranslationServer.tr("방어막 %d\nHP보다 먼저 모든 피해를 최대 %d까지 대신 받습니다.\n피해를 모두 흡수하거나 전투가 끝나면 사라집니다.") % [
				unit.shield_points, unit.shield_points]
		entries.append({
			"id": "shield",
			"label": shield_label,
			"tooltip": shield_tip
		})
	if unit.battle_cry_turns > 0:
		entries.append({
			"id": "battle_cry",
			"label": TranslationServer.tr("전투의 함성 명중 +%d (%d턴)") % [unit.battle_cry_bonus, unit.battle_cry_turns],
			"tooltip": TranslationServer.tr("전투의 함성 명중 +%d (%d턴)\n모든 명중굴림에 +%d를 더합니다.\n%d턴이 지나면 사라집니다.") % [
				unit.battle_cry_bonus, unit.battle_cry_turns, unit.battle_cry_bonus, unit.battle_cry_turns]
		})
	if unit.distracted_turns > 0:
		entries.append({
			"id": "distracted",
			"label": TranslationServer.tr("산만함 %d턴") % unit.distracted_turns,
			"tooltip": TranslationServer.tr("산만함 %d턴\n내성굴림과 명중굴림이 불리합니다.\n시전자의 턴이 시작될 때마다 1턴 줄어듭니다.") % unit.distracted_turns
		})
	if phalanx > 0:
		var phalanx_detail: String = (
			TranslationServer.tr("인접한 아군이 있어 AC가 %d 오릅니다. 효과는 중첩되지 않습니다.") % phalanx
			if (CombatActionRules.belongs_to(unit, "phalanx") and not unit.is_stunned)
			else TranslationServer.tr("인접한 전사 덕분에 AC가 %d 오릅니다. 효과는 중첩되지 않습니다.") % phalanx
		)
		entries.append({
			"label": TranslationServer.tr("팔랑크스 AC +%d") % phalanx,
			"tooltip": TranslationServer.tr("팔랑크스 AC +%d\n%s\n인접에서 벗어나면 바로 사라집니다.") % [phalanx, phalanx_detail]
		})
	entries.append_array(CombatLoot.passive_status_entries(unit))
	return entries


## 유닛 위에 아이콘으로 보이는 상태(#963). status_entries 중 아이콘이 있는 것만, 해로운 상태부터 STATUS_ICON_ORDER 순서다.
static func overhead_status_entries(unit: CombatUnit) -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	shown.assign(status_entries(unit, 0).filter(func(entry: Dictionary) -> bool:
		return CombatUnit.STATUS_ICON_ORDER.has(entry.get("id", ""))))
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return CombatUnit.STATUS_ICON_ORDER.find(a["id"]) < CombatUnit.STATUS_ICON_ORDER.find(b["id"]))
	return shown
