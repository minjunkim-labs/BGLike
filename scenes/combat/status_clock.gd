class_name CombatStatusClock
extends RefCounted
## 상태 이상·잔류 효과·시계 슬롯 생명주기와 HUD/머리 위 상태 투영을 통합 관리한다.

const POISON_DC: int = 4
## 한 유닛에 쌓이는 독 중첩의 상한.
const POISON_LIMIT: int = 3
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
## 집중이 끝날 때 그 집중으로 유지하던 장판을 지운다. 시전자와 스킬을 받는다.
var _end_concentration_effects: Callable
## 지금 실행하는 명령에서 플레이어가 끝내기로 고른 집중(CombatActions.execute_command).
var chosen_break: Array = []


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
	end_all_concentrations(target, tr("전투 불능"))
	target.is_stunned = false
	target.status_effects.clear()
	target.clear_burn()
	target.clear_unit_effects()
	target.stealthed = false
	keep_clock_slot(target)


## 해제 정책 2: 아홉 번째 목숨 부활 시 상태 이상·기절·넘어짐·과부하·산만함을 지우고 시계 슬롯을 정리한다.
func on_revived(unit: CombatUnit) -> void:
	unit.status_effects.clear()
	unit.clear_burn()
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


## 해제 정책 4: 스테이지 시작 시 이전 전투의 상태 이상과 잔류 효과를 초기화한다.
static func clear_on_stage_start(unit: CombatUnit) -> void:
	unit.is_stunned = false
	unit.status_effects.clear()
	unit.clear_burn()
	unit.clear_unit_effects()
	unit.aegisal_left = 0
	unit.stealthed = false
	unit.fallen = false
	unit.oil_slipped = false
	unit.antlion_turns = 0
	unit.sandstorm_turns = 0


## 해제 정책 3b: 턴 시작 순서에 따라 시계 슬롯 처리 → 기절·넘어짐·은신 해제 → 과부하·장판·화상·독 틱 → 기간 감소 → 과부하 화상 부여.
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
	# 집중은 장판의 틱보다 먼저 줄인다. 살아 있는 시전자만 집중하므로 시계 슬롯이 없다.
	for skill: String in unit.concentrations():
		if unit.concentration_left(skill) == 1:
			end_concentration(unit, skill, tr("지속 시간 끝"))
			if not _resolution.is_same_combat(unit, start_revision):
				return
		else:
			unit.set(CombatActionRules.CONCENTRATION_COUNTERS[skill], unit.concentration_left(skill) - 1)
	if _clear_ground_entered.is_valid():
		_clear_ground_entered.call(unit)
	clear_burn_in_water(unit)
	if unit.overloaded and unit.hit_points > 0 and not _resolution.is_over():
		_resolution.damage(unit, CombatActionRules.OVERLOAD_SELF_DAMAGE)
		_resolution.logged.emit(tr("%s 과부하: 자기 피해 %d · HP %d") % [unit.get_display_name(), CombatActionRules.OVERLOAD_SELF_DAMAGE, unit.hit_points])
		_resolution.icon_feedback.emit(unit, "overload", str(CombatActionRules.OVERLOAD_SELF_DAMAGE))
	if _apply_ground_to_unit.is_valid():
		_apply_ground_to_unit.call(unit, false)
	_tick_burn(unit, start_revision)
	var poison_checked: bool = false
	for effect: CombatUnit.StatusEffect in unit.status_effects.duplicate():
		if unit.hit_points <= 0 or _resolution.is_over():
			break
		if effect not in unit.status_effects:
			continue
		if not poison_checked:
			poison_checked = true
			# 턴 시작 처리는 중간에 멈추지 않는다. 확정된 굴림을 보이기만 하고 기다리지 않는다.
			var saved: CombatChecks.RollResult = _resolution.perform_background_save(unit, CombatUnit.Ability.HEALTH, effect.dc)
			_resolution.log_save(unit, tr("독 제거 건강 내성굴림"), CombatUnit.Ability.HEALTH, saved, effect.dc,
				CombatActionRules.save_factors(unit, CombatUnit.Ability.HEALTH))
			# 실패는 뒤따르는 독 틱 팝업이 독 아이콘과 피해를 보인다.
			if saved.success:
				_resolution.icon_feedback.emit(unit, "poison_cleared", "")
			if unit.hit_points <= 0 or _resolution.is_over():
				break
			if effect not in unit.status_effects:
				continue
			if saved.success:
				unit.status_effects.erase(effect)
				continue
		_tick(unit, effect.kind, tr("독"), CombatActionRules.poison_tick_damage, start_revision)
	_pending_decrease = null
	# 틱으로 쓰러졌으면 이번 몫은 쓰러질 때 이미 줄였다.
	if start_revision == _resolution.revision and not _resolution.is_over() and unit.hit_points > 0:
		decrease_durations(unit)
	# 6-1의 7번: 자기 턴 시작의 처리를 모두 마친 뒤에 주변을 태운다.
	if (unit.overloaded and unit.kind in SCRAP_ROBOTS and _resolution.is_same_combat(unit, start_revision)
			and unit.hit_points > 0 and not _resolution.is_over()):
		_emit_overload_burn(unit, start_revision)
	if start_revision == _resolution.revision:
		_resolution.changed.emit()


## 화상: 중첩마다 d4를 굴려 더한 피해를 한 번에 준다. 누가 붙였든 걸린 유닛의 턴 시작마다 1턴씩 줄고 한 번에 꺼진다(전투 시스템 기획서 6-3).
func _tick_burn(unit: CombatUnit, start_revision: int) -> void:
	if unit.burn_stacks == 0 or unit.hit_points <= 0 or not _resolution.is_same_combat(unit, start_revision) or _resolution.is_over():
		return
	var rolls: Array[int] = []
	for _stack: int in unit.burn_stacks:
		rolls.append(_resolution.dice.roll(CombatActionRules.BURN_SIDES))
	var amount: int = rolls.reduce(func(sum: int, roll: int) -> int: return sum + roll)
	# 피해를 받는 쪽이 전투를 바꿀 수 있으므로 시계를 먼저 줄인다.
	unit.burn_turns -= 1
	if unit.burn_turns == 0:
		unit.clear_burn()
	_tick(unit, "burn", tr("화상"), amount, start_revision, " (%s)" % " + ".join(rolls.map(str)) if rolls.size() > 1 else "")


## 턴 시작의 지속 피해 하나와 그 로그·팝업. detail은 로그의 피해 뒤에 붙는 굴림이다.
func _tick(unit: CombatUnit, kind: String, status_name: String, amount: int, start_revision: int, detail: String = "") -> void:
	_resolution.ticking = kind
	_resolution.damage(unit, amount, false, status_name)
	_resolution.logged.emit(tr("%s %s: %s · HP %d") % [unit.get_display_name(), status_name, str(amount) + detail, unit.hit_points])
	_resolution.icon_feedback.emit(unit, kind, str(amount))
	if start_revision == _resolution.revision and is_instance_valid(unit):
		_resolution.status_ticked.emit(unit, kind, amount)


## 과부하 고철로봇이 주변 8칸(높이 차 1 이하)의 모든 유닛에게 판정 없이 화상 1중첩을 건다.
func _emit_overload_burn(robot: CombatUnit, start_revision: int) -> void:
	for target: CombatUnit in _resolution.units.duplicate():
		if not _resolution.is_same_combat(robot, start_revision) or _resolution.is_over():
			return
		if target == robot or not _resolution.grid.are_surrounding(robot.cell, target.cell):
			continue
		if apply_status(robot, target, "burn"):
			if not _resolution.is_same_combat(robot, start_revision) or _resolution.is_over():
				return
			_resolution.logged.emit(tr("%s 과부하: %s 화상 부여") % [robot.get_display_name(), target.get_display_name()])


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


## 시전자 기준 시계의 유닛 효과(기절, 성스러운 장막, 전투의 함성, 산만함, 기간이 있는 독)와 장판을 1턴 줄인다 (동작 유형 기획서 4-5).
func tick_unit_effects(caster: CombatUnit) -> void:
	var units: Array[CombatUnit] = _resolution.units
	# 살아 있는 시전자의 기절은 턴 시작 1단계(6-1)에서 이미 풀린다. 시전자가 쓰러졌으면 시계 슬롯이 여기서 푼다(#359).
	if caster.hit_points <= 0:
		_clear_stun_from(caster)
	if caster.shield_turns > 0:
		caster.shield_turns -= 1
		if caster.shield_turns == 0:
			caster.shield_points = 0
			_resolution.logged.emit(tr("%s 성스러운 장막 종료") % caster.get_display_name())
	var expired: Array[String] = []
	for target: CombatUnit in units:
		if target.battle_cry_source == caster and target.battle_cry_turns > 0:
			target.battle_cry_turns -= 1
			if target.battle_cry_turns == 0:
				target.battle_cry_bonus = 0
				target.battle_cry_source = null
				expired.append(target.get_display_name())
	if not expired.is_empty():
		_resolution.logged.emit(tr("전투의 함성 종료: %s") % ", ".join(expired))
	var calmed: Array[String] = []
	for target: CombatUnit in units:
		if target.distracted_source == caster and target.distracted_turns > 0:
			target.distracted_turns -= 1
			if target.distracted_turns == 0:
				target.distracted_source = null
				calmed.append(target.get_display_name())
	if not calmed.is_empty():
		_resolution.logged.emit(tr("산만함 종료: %s") % ", ".join(calmed))
	# 기간이 있는 독도 시전자가 쓰러졌어도 시계 슬롯으로 줄인다(#698, #359). 장판 만료 로그 전에 정리한다.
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
## 기절과 기간 있는 독도 시전자 전투 불능 뒤 시계 슬롯으로 유지한다 (동작 유형 기획서 4-5, #698, #359).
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
	if kind == "burn":
		return apply_burn(target)
	if kind == "poison" and target.is_poison_immune():
		return false
	if kind == "stun":
		if target.is_boss():
			return false
		target.is_stunned = true
		target.stun_source = source
		prune_clock_slots()
		end_all_concentrations(target, tr("기절"))
	else:
		if target.get_status_count(kind) >= POISON_LIMIT:
			return false
		target.status_effects.append(CombatUnit.StatusEffect.new(kind, source, 4, dc))
	_resolution.status_applied.emit(target, kind)
	_resolution.changed.emit()
	return true


## target에 화상을 stacks만큼 쌓고 시계를 처음부터 다시 돌린다. 상한에 닿아 더 쌓이지 않아도 시계는 돌아간다.
## 기름불은 상한도 올린다(OIL_BURN_LIMIT). 불은 누가 붙여도 같으므로 시전자를 받지 않는다. 물 칸 위의 유닛은 타지 않는다.
func apply_burn(target: CombatUnit, stacks: int = 1, limit: int = CombatActionRules.BURN_LIMIT) -> bool:
	if (not is_instance_valid(target) or target not in _resolution.units or target.hit_points <= 0
			or _resolution.grid.is_water(target.cell)):
		return false
	target.burn_limit = maxi(target.burn_limit, limit)
	target.burn_stacks = mini(target.burn_stacks + stacks, target.burn_limit)
	target.burn_turns = CombatActionRules.BURN_TURNS
	_resolution.status_applied.emit(target, "burn")
	_resolution.changed.emit()
	return true


func apply_fallen(unit: CombatUnit) -> void:
	unit.fallen = true
	_resolution.status_applied.emit(unit, "fallen")
	_resolution.logged.emit(tr("%s 넘어짐") % unit.get_display_name())
	_resolution.changed.emit()


## 독안개로 얻은 독 중첩. turns가 0이면 기간이 없다(독안개 거미). 독안개 병의 독은 던진 유닛의 턴으로 줄고, 던진 유닛이 쓰러져도 남는다.
func apply_fog_poison(source: CombatUnit, target: CombatUnit, dc: int, turns: int = 0) -> void:
	target.status_effects.append(CombatUnit.StatusEffect.new("poison", source, turns, dc))
	_resolution.status_applied.emit(target, "poison")
	_resolution.logged.emit(tr("%s 독안개: 독 부여") % target.get_display_name())
	_resolution.changed.emit()


## 집중을 시작한다(마법사 문서 「집중」). 무엇을 하면 끝나는지는 CombatActionRules.concentration_breaks가 정한다.
func start_concentration(unit: CombatUnit, skill: String) -> void:
	unit.set(CombatActionRules.CONCENTRATION_COUNTERS[skill], CombatActionRules.CONCENTRATION_TURNS[skill])


## 집중 하나를 끝내고 그 장판을 바로 지운다. 유지하지 않는 스킬이면 아무것도 하지 않는다.
## 피해와 강제 이동은 집중을 끊지 않는다.
func end_concentration(unit: CombatUnit, skill: String, reason: String = "") -> void:
	if unit.concentration_left(skill) == 0:
		return
	var start_revision: int = _resolution.revision
	unit.set(CombatActionRules.CONCENTRATION_COUNTERS[skill], 0)
	_resolution.logged.emit(tr("%s 집중 종료: %s") % [unit.get_display_name(), CombatActionRules.NAMES[skill]]
		+ ("" if reason.is_empty() else " · " + reason))
	# 로그 관찰자가 전투를 바꿨으면 이전 전투의 장판을 건드리지 않는다.
	if not _resolution.is_same_combat(unit, start_revision):
		return
	if _end_concentration_effects.is_valid():
		_end_concentration_effects.call(unit, skill)
	_resolution.changed.emit()


## action을 시작하며 유지할 수 없는 집중을 끝낸다. 끝내는 방법이 둘이면 플레이어가 고른 것(chosen_break), 고르지 않았으면 첫 번째다.
func break_concentration(unit: CombatUnit, action: String) -> void:
	var choices: Array[Array] = CombatActionRules.concentration_breaks(unit, action)
	if choices.is_empty():
		return
	var start_revision: int = _resolution.revision
	for skill: String in (chosen_break if chosen_break in choices else choices[0]):
		if not _resolution.is_same_combat(unit, start_revision):
			return
		end_concentration(unit, skill)


## 전투 불능과 기절에서 유지하던 집중을 모두 끝낸다.
func end_all_concentrations(unit: CombatUnit, reason: String) -> void:
	var start_revision: int = _resolution.revision
	for skill: String in unit.concentrations():
		if not _resolution.is_same_combat(unit, start_revision):
			return
		end_concentration(unit, skill, reason)


func mark_oil_slipped(unit: CombatUnit) -> void:
	unit.oil_slipped = true


func clear_burn_in_water(unit: CombatUnit) -> void:
	if not _resolution.grid.is_water(unit.cell) or unit.burn_stacks == 0:
		return
	var start_revision: int = _resolution.revision
	unit.clear_burn()
	_resolution.changed.emit()
	if not _resolution.is_same_combat(unit, start_revision):
		return
	_resolution.logged.emit(tr("%s 물: 화상 해제") % unit.get_display_name())
	if not _resolution.is_same_combat(unit, start_revision):
		return
	_resolution.icon_feedback.emit(unit, "burn_cleared", "")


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


## 모래갑옷은 대상이 이동력을 써서 이동을 시작하면 풀린다(마법사 문서). 강제 이동과 바위 썰매는 부르지 않는다.
func break_stone_armor(unit: CombatUnit) -> void:
	if unit.stone_armor_bonus > 0:
		unit.stone_armor_bonus = 0
		_resolution.logged.emit(tr("%s 모래갑옷 해제: 이동") % unit.get_display_name())


func break_stealth(actor: CombatUnit) -> void:
	if actor.stealthed:
		actor.stealthed = false
		_resolution.logged.emit(tr("%s 은신 해제") % actor.get_display_name())


func apply_holy_veil(actor: CombatUnit) -> void:
	# 건강 굴림값 = max(1, 눈 + 장비의 건강 가감). 기타 가산치는 더하지 않는다.
	var health_sides: int = actor.get_ability_sides(CombatUnit.Ability.HEALTH)
	var rolled: int = CombatChecks.damage_roll(health_sides, _resolution.dice, actor.get_ability_modifier(CombatUnit.Ability.HEALTH),
		actor.get_absolute_faces(CombatUnit.Ability.HEALTH))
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
	_resolution.icon_feedback.emit(actor, "shield", str(actor.shield_points))


## 흑요석 로브(유니크 아이템 3-6): 전투가 시작될 때 착용자가 지능 주사위를 한 번 굴려 눈만큼 방어막을 얻는다.
## 판정이 아니라 가감과 절대면의 성공·실패를 적용하지 않는다. 기간이 없어 shield_turns는 0이다.
func apply_obsidian_robe(unit: CombatUnit) -> void:
	if unit.hit_points <= 0 or not _resolution.loot.has_effect(unit, CombatLoot.OBSIDIAN_ROBE):
		return
	var sides: int = unit.get_ability_sides(CombatUnit.Ability.INTELLIGENCE)
	var start_revision: int = _resolution.revision
	var rolled: int = CombatChecks.damage_roll(sides, _resolution.dice, 0, unit.get_absolute_faces(CombatUnit.Ability.INTELLIGENCE))
	unit.shield_points = rolled
	unit.shield_turns = 0
	_resolution.logged.emit(tr("흑요석 로브: 방어막 d%d [%d] → +%d") % [sides, rolled, rolled])
	if not _resolution.is_same_combat(unit, start_revision):
		return
	_resolution.icon_feedback.emit(unit, "shield", str(rolled))


## 전투가 끝나면 기간 없는 방어막(흑요석 로브)이 사라진다. 정비에서 로브를 벗어도 남지 않는다.
func clear_lasting_shields() -> void:
	for unit: CombatUnit in _resolution.units:
		if unit.shield_turns == 0:
			unit.shield_points = 0


func apply_battle_cry(actor: CombatUnit) -> void:
	var will_sides: int = actor.get_ability_sides(CombatUnit.Ability.WILL)
	var absolutes: int = actor.get_absolute_faces(CombatUnit.Ability.WILL)
	var face: int = _resolution.dice.roll(will_sides)
	var bonus: int = maxi(1, CombatChecks.face_value(will_sides, face, absolutes) + actor.get_ability_modifier(CombatUnit.Ability.WILL))
	var absolute: bool = CombatChecks.face_kind(will_sides, face, absolutes) == CombatChecks.Face.ABSOLUTE_SUCCESS
	var turns: int = CombatActionRules.BATTLE_CRY_ABSOLUTE_TURNS if absolute else CombatActionRules.BATTLE_CRY_TURNS
	var damage: int = 0
	var roused: Array[CombatUnit] = []
	for unit: CombatUnit in _resolution.units:
		if unit.hit_points > 0 and unit.is_ally == actor.is_ally:
			unit.battle_cry_bonus = bonus
			unit.battle_cry_turns = turns
			unit.battle_cry_source = actor
			damage = unit.get_battle_cry_damage()
			roused.append(unit)
	for unit: CombatUnit in roused:
		_resolution.icon_feedback.emit(unit, "battle_cry", "+%d" % bonus)
	var effect: String = tr("아군 명중 +%d") % bonus + (", " + tr("피해 +%d") % damage if damage > 0 else "")
	_resolution.logged.emit(tr("%s 전투의 함성: %s [%s] · %s, %d턴") % [actor.get_display_name(),
		CombatResolution.rolled_die_text(actor, CombatUnit.Ability.WILL),
		"%d · %s" % [bonus, tr("절대성공")] if absolute else str(bonus), effect, turns])


func apply_distraction(actor: CombatUnit, target: CombatUnit) -> void:
	target.distracted_turns = CombatActionRules.DISTRACTION_TURNS
	target.distracted_source = actor
	_resolution.logged.emit(tr("%s: 산만함 %d턴") % [target.get_display_name(), CombatActionRules.DISTRACTION_TURNS])
	_resolution.status_applied.emit(target, "distracted")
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


## 상태 칸의 갈래. 유닛 정보의 상태 칸이 이 순서로 묶어 보이고 왼쪽 띠의 색을 고른다. 특성은 늘 있거나 때를 기다리는 것이다.
enum Group { HARMFUL, HELPFUL, TRAIT }


## 상태 항목 하나. label은 초상 설명과 화면 읽기, name·turns·count는 그림 옆의 짧은 글, tooltip은 첫 줄이 제목인 설명이다.
## 설명은 HoverTooltip.layered로 두 층이다. 앞은 핵심 한두 줄, 뒤는 조건과 예외다. 그림 옆에 이미 보이는 수와 턴은 되풀이하지 않는다.
## turns가 0이면 기간이 없거나 턴으로 세지 않는다. icon은 CombatUnit.status_icon의 이름이다.
static func _entry(id: String, group: Group, label: String, name: String, tooltip: String,
		turns: int = 0, icon: String = "") -> Dictionary:
	return {"id": id, "group": group, "label": label, "name": name, "tooltip": tooltip, "turns": turns,
		"icon": id if icon.is_empty() else icon}


static func burn_entry(unit: CombatUnit) -> Dictionary:
	if unit.burn_stacks == 0:
		return {}
	var amount: String = "%d/%d" % [unit.burn_stacks, unit.burn_limit]
	var entry: Dictionary = _entry("burn", Group.HARMFUL, "%s %s · %s" % [TranslationServer.tr("화상"), amount, turns_text(unit.burn_turns)],
		TranslationServer.tr("화상"), HoverTooltip.layered(
			TranslationServer.tr("화상\n턴 시작 시 중첩당 피해 1d%d\n물 칸이나 물 속성에 닿으면 해제") % CombatActionRules.BURN_SIDES,
			TranslationServer.tr("새 화상: 지속 %d턴으로 갱신\n상한 %d중첩, 기름이 탈 때 위에 있었으면 %d중첩") % [
				CombatActionRules.BURN_TURNS, CombatActionRules.BURN_LIMIT, CombatActionRules.OIL_BURN_LIMIT]), unit.burn_turns)
	entry["count"] = unit.burn_stacks
	entry["limit"] = unit.burn_limit
	return entry


static func poison_entry(unit: CombatUnit) -> Dictionary:
	var count: int = unit.get_status_count("poison")
	if count == 0:
		return {}
	var indefinite: bool = false
	## 서로 다른 남은 턴.
	var turns_left: Array[int] = []
	var save_dc: int = POISON_DC
	var dc_found: bool = false
	for effect: CombatUnit.StatusEffect in unit.status_effects:
		if effect.kind != "poison":
			continue
		if effect.turns_left == 0:
			indefinite = true
		elif effect.turns_left not in turns_left:
			turns_left.append(effect.turns_left)
		if not dc_found and effect.dc > 0:
			save_dc = effect.dc
			dc_found = true
	turns_left.sort()
	turns_left.reverse()
	var details: PackedStringArray = [TranslationServer.tr("턴 시작 시 건강 내성(%d 이상) 성공: 1중첩 해제") % save_dc]
	var label: String = TranslationServer.tr("독%d") % count
	if indefinite:
		label += "(%s)" % TranslationServer.tr("기간 없음")
		details.append(TranslationServer.tr("지속 시간 제한 없음"))
	elif turns_left.size() > 1:
		# 그림 옆에는 가장 긴 턴만 보이므로, 중첩마다 다르면 나머지도 알린다.
		details.append(TranslationServer.tr("남은 턴: %s") % ", ".join(turns_left.map(str)))
	var entry: Dictionary = _entry("poison", Group.HARMFUL, label, TranslationServer.tr("독"),
		HoverTooltip.layered(TranslationServer.tr("독\n턴 시작 시 중첩당 피해 %d") % CombatActionRules.poison_tick_damage, "\n".join(details)),
		0 if indefinite else turns_left[0])
	entry["count"] = count
	return entry


## 상태 이름 옆에 붙는 중첩: 상한이 있으면 `4/6`, 없으면 2중첩부터 `×2`. 셀 것이 없으면 빈 글이다.
static func count_text(entry: Dictionary) -> String:
	if entry.has("limit"):
		return "%d/%d" % [entry["count"], entry["limit"]]
	return "×%d" % entry["count"] if entry.get("count", 1) > 1 else ""


## 개미지옥 칸에 선 유닛의 상태 항목. 유닛 정보 상태 줄과 유닛 위 호버 설명이 함께 쓴다(마법사 문서 「개미지옥」 표시).
static func antlion_entry(dc: int) -> Dictionary:
	return _entry("antlion", Group.HARMFUL, TranslationServer.tr("개미지옥"), TranslationServer.tr("개미지옥"),
		HoverTooltip.layered(TranslationServer.tr("개미지옥\n명중굴림 불리, 이동력 절반\n나갈 때 힘 내성(%d 이상), 실패 시 이동력 0") % dc,
			TranslationServer.tr("이동력은 이동을 시작할 때 절반(올림)\n강제 이동과 바위 썰매로 나갈 때는 판정 없음")))


## 모래폭풍 칸에 선 유닛의 상태 항목. damage는 턴 시작 피해의 범위다.
static func sandstorm_entry(damage: Vector2i) -> Dictionary:
	return _entry("sandstorm", Group.HARMFUL, TranslationServer.tr("모래폭풍"), TranslationServer.tr("모래폭풍"),
		HoverTooltip.layered(TranslationServer.tr("모래폭풍\n이 유닛의 턴 시작 시 피해 %d~%d") % [damage.x, damage.y],
			TranslationServer.tr("판정 없이 아군과 적 모두\n깔릴 때, 지나갈 때는 피해 없음")))


## 유지하는 집중. 둘이면 수를 보이고, 스킬마다 남은 턴을 적는다. 그림 옆의 턴은 먼저 끝나는 쪽이다.
static func concentration_entry(unit: CombatUnit) -> Dictionary:
	var held: Array[String] = unit.concentrations()
	var lines: PackedStringArray = [TranslationServer.tr("집중")]
	for skill: String in held:
		lines.append("%s · %s" % [CombatActionRules.NAMES[skill], TranslationServer.tr("%d턴 남음") % unit.concentration_left(skill)])
	lines.append(TranslationServer.tr("이동하면 종료") if CombatActionRules.can_act_while_concentrating(unit)
		else TranslationServer.tr("이동, 행동하면 종료"))
	var soonest: int = held.map(unit.concentration_left).min()
	var entry: Dictionary = _entry("concentration", Group.HARMFUL, TranslationServer.tr("집중 %d턴") % soonest, TranslationServer.tr("집중"),
		HoverTooltip.layered("\n".join(lines), TranslationServer.tr("기절, 전투 불능 시 모두 종료\n피해나 강제 이동으로는 끝나지 않음")), soonest)
	if held.size() > 1:
		entry["count"] = held.size()
	return entry


## 유닛에 걸린 효과를 해로운 것, 이로운 것, 특성의 순서로 모두 모은다. 유닛 정보와 초상 설명이 이 목록을 그대로 보인다.
## ground는 유닛이 선 칸이 거는 효과(CombatGrounds.effects_on)다. 유닛에 저장하지 않으므로 부르는 쪽이 알려 준다.
## phalanx와 phalanx_saves는 선 자리에서 받는 팔랑크스의 AC와 내성굴림 보너스다.
## sand는 시전자의 능력치로 값이 달라지는 개미지옥과 모래폭풍의 항목(CombatGrounds.sand_entries)이다.
static func status_entries(unit: CombatUnit, phalanx: int, ground: Array[String] = [], phalanx_saves: int = 0,
		sand: Array[Dictionary] = []) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if unit.is_stunned:
		entries.append(_entry("stun", Group.HARMFUL, TranslationServer.tr("기절"), TranslationServer.tr("기절"),
			HoverTooltip.layered(TranslationServer.tr("기절\n행동과 이동 불가\n이 유닛을 노린 명중굴림 유리"),
				TranslationServer.tr("보조 행동과 반응도 불가\n밀치기, 덩굴 끌기: 내성굴림 없음\n기절시킨 유닛의 다음 턴 시작 시 해제"))))
	if unit.fallen:
		var cost: int = CombatActionRules.standing_cost(unit.get_movement())
		entries.append(_entry("fallen", Group.HARMFUL, TranslationServer.tr("넘어짐"), TranslationServer.tr("넘어짐"),
			HoverTooltip.layered(TranslationServer.tr("넘어짐\n일어서기 전까지 행동 불가\n일어서기: 이동력 %d 소모") % cost,
				TranslationServer.tr("보조 행동과 반응도 불가\n민첩 내성 불리\n다음 턴 시작 시 해제"))))
	if not unit.concentrations().is_empty():
		entries.append(concentration_entry(unit))
	if unit.overloaded:
		entries.append(_overload_entry(unit))
	for periodic: Dictionary in [burn_entry(unit), poison_entry(unit)]:
		if not periodic.is_empty():
			entries.append(periodic)
	if unit.distracted_turns > 0:
		entries.append(_entry("distracted", Group.HARMFUL, TranslationServer.tr("산만함 %d턴") % unit.distracted_turns, TranslationServer.tr("산만함"),
			TranslationServer.tr("산만함\n명중굴림과 내성굴림 불리"), unit.distracted_turns))
	entries.append_array(sand)
	if "water" in ground:
		entries.append(_entry("water", Group.HARMFUL, TranslationServer.tr("물 칸"), TranslationServer.tr("물 칸"),
			HoverTooltip.layered(TranslationServer.tr("물 칸\n명중굴림 불리"), TranslationServer.tr("화상 면역"))))
	# 장판은 그 칸이 거는 상태의 그림을 쓴다.
	if "burn" in ground:
		entries.append(_entry("fire_ground", Group.HARMFUL, TranslationServer.tr("불 장판"), TranslationServer.tr("불 장판"),
			HoverTooltip.layered(TranslationServer.tr("불 장판\n진입, 안에서 턴 시작: 화상 1중첩"),
				TranslationServer.tr("진입 화상은 칸마다 턴당 1회")), 0, "burn"))
	if "fog" in ground:
		entries.append(_entry("fog", Group.HARMFUL, TranslationServer.tr("독안개"), TranslationServer.tr("독안개"),
			HoverTooltip.layered(TranslationServer.tr("독안개\n진입, 안에서 턴 시작: 건강 내성\n실패 시 독 1중첩"),
				TranslationServer.tr("진입 판정은 칸마다 턴당 1회")), 0, "poison"))
	if "oil" in ground:
		entries.append(_entry("oil", Group.HARMFUL, TranslationServer.tr("기름 장판"), TranslationServer.tr("기름 장판"),
			HoverTooltip.layered(TranslationServer.tr("기름 장판\n진입, 이탈: 솜씨 내성 %d 이상\n실패 시 넘어짐") % CombatGrounds.SLIP_DC,
				TranslationServer.tr("강제 이동과 바위 썰매로 나갈 때는 판정 없음\n판정은 턴당 1회")), 0, "fallen"))
	if unit.stealthed:
		entries.append(_entry("stealth", Group.HELPFUL, TranslationServer.tr("은신"), TranslationServer.tr("은신"),
			HoverTooltip.layered(TranslationServer.tr("은신\n적의 대상 지정 불가\n피해를 주는 공격 시 해제"),
				TranslationServer.tr("범위 공격과 장판은 적용\n다음 턴 시작 시 해제"))))
	if unit.shield_points > 0:
		entries.append(_shield_entry(unit))
	if unit.stone_armor_bonus > 0:
		entries.append(_entry("stone_armor", Group.HELPFUL, TranslationServer.tr("모래갑옷 AC +%d") % unit.stone_armor_bonus,
			TranslationServer.tr("AC +%d") % unit.stone_armor_bonus,
			HoverTooltip.layered(TranslationServer.tr("모래갑옷\n이동 시 해제"), TranslationServer.tr("이동력을 쓰지 않는 이동에는 유지"))))
	if unit.battle_cry_turns > 0:
		var cry: PackedStringArray = [TranslationServer.tr("전투의 함성"), TranslationServer.tr("모든 명중굴림 +%d") % unit.battle_cry_bonus]
		var cry_name: String = TranslationServer.tr("명중 +%d") % unit.battle_cry_bonus
		if unit.get_battle_cry_damage() > 0:
			cry.append(TranslationServer.tr("모든 공격 피해 +%d") % unit.get_battle_cry_damage())
			cry_name += ", " + TranslationServer.tr("피해 +%d") % unit.get_battle_cry_damage()
		entries.append(_entry("battle_cry", Group.HELPFUL,
			TranslationServer.tr("전투의 함성 %s (%d턴)") % [cry_name, unit.battle_cry_turns], cry_name, "\n".join(cry), unit.battle_cry_turns))
	if phalanx > 0:
		entries.append(_entry("phalanx", Group.HELPFUL, TranslationServer.tr("팔랑크스 AC +%d") % phalanx, TranslationServer.tr("AC +%d") % phalanx,
			HoverTooltip.layered(TranslationServer.tr("팔랑크스\n전사와 아군이 인접한 동안 AC +%d") % phalanx
				+ ("\n" + TranslationServer.tr("내성굴림 +%d") % phalanx_saves if phalanx_saves > 0 else ""),
				TranslationServer.tr("대각선 제외\n전사 기절 시 해제"))))
	if unit.aegisal_left > 0:
		entries.append(_entry("aegisal", Group.HELPFUL, TranslationServer.tr("애기살 %d발") % unit.aegisal_left, TranslationServer.tr("애기살 %d발") % unit.aegisal_left,
			HoverTooltip.layered(TranslationServer.tr("애기살\n기본 공격마다 1발 소모\n피해 주사위 2번 중 높은 값"),
				TranslationServer.tr("전투 종료 시 소멸"))))
	if unit.honor_recovery_hits == 1:
		entries.append(_entry("honor_recovery", Group.HELPFUL, TranslationServer.tr("명예 회복 1/2"), TranslationServer.tr("명예 회복 1/2"),
			TranslationServer.tr("명예 회복\n이번 턴에 한 번 더 명중 시 HP 회복"), 0, "heal"))
	if unit.disengaged:
		entries.append(_entry("disengaged", Group.HELPFUL, TranslationServer.tr("기회 공격 면제"), TranslationServer.tr("기회 공격 면제"),
			TranslationServer.tr("기회 공격 면제\n이번 턴에는 이동해도 기회 공격을 받지 않음")))
	entries.append_array(_trait_entries(unit))
	return entries


static func _shield_entry(unit: CombatUnit) -> Dictionary:
	var name: String = TranslationServer.tr("방어막 %d") % unit.shield_points
	var label: String = name
	var lines: PackedStringArray = [TranslationServer.tr("방어막"), TranslationServer.tr("HP보다 먼저 피해 흡수")]
	if CombatLoot.unit_shatters_shield_on_hit(unit):
		label = TranslationServer.tr("방어막 %d (%d턴 · 피격 소멸)") % [unit.shield_points, unit.shield_turns]
		lines.append(TranslationServer.tr("피해를 받으면 모두 소멸"))
	elif unit.shield_turns > 0:
		label = TranslationServer.tr("방어막 %d (%d턴)") % [unit.shield_points, unit.shield_turns]
	if unit.get_veil_hit_bonus() > 0:
		lines.append(TranslationServer.tr("명중 +%d") % unit.get_veil_hit_bonus())
	# 남은 턴은 그림 옆에 있다.
	var ending: String = "" if unit.shield_turns > 0 else TranslationServer.tr("전투 종료 시 소멸")
	return _entry("shield", Group.HELPFUL, label, name, HoverTooltip.layered("\n".join(lines), ending), unit.shield_turns)


## 과부하. 켜지기 전에는 조건을 특성으로 보이고(#503), id가 달라 머리 위에 뜨지 않는다. 켜지는 HP는 이름에 있다.
static func _overload_entry(unit: CombatUnit) -> Dictionary:
	var label: String = CombatActionRules.overload_status(unit)
	var name: String = TranslationServer.tr("과부하: 행동 2번") if unit.overloaded else TranslationServer.tr("HP %d 이하: 행동 2번") % unit.overload_threshold()
	var tooltip: String = HoverTooltip.layered("%s\n%s" % [name,
		TranslationServer.tr("턴마다 행동 2번\n턴 시작 시 피해 %d, 주변 모두 화상") % CombatActionRules.OVERLOAD_SELF_DAMAGE],
		TranslationServer.tr("화상: 판정 없이 1중첩, 아군과 적 모두\n물 칸: 화상 면역, 걸린 화상 해제"))
	if unit.overloaded:
		return _entry("overload", Group.HARMFUL, label, name, tooltip)
	return _entry("overload_wait", Group.TRAIT, label, name, tooltip, 0, "overload")


## 늘 있는 특성과 때를 기다리는 것.
static func _trait_entries(unit: CombatUnit) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if unit.is_boss() and not unit.overloaded:
		entries.append(_overload_entry(unit))
	if unit.pull_cooldown > 0:
		entries.append(_entry("cooldown", Group.TRAIT, TranslationServer.tr("만능팔 대기"), TranslationServer.tr("만능팔 대기"),
			HoverTooltip.layered(TranslationServer.tr("만능팔 대기\n끝나면 다시 사용 가능"),
				TranslationServer.tr("턴 시작 시 1 감소")), unit.pull_cooldown))
	if unit.is_poison_immune():
		entries.append(_entry("poison_immune", Group.TRAIT, TranslationServer.tr("독 면역"), TranslationServer.tr("독 면역"),
			TranslationServer.tr("독 면역\n독이 부여되지 않음"), 0, "poison_cleared"))
	if unit.is_boss() and unit.is_push_immune():
		entries.append(_entry("immune", Group.TRAIT, TranslationServer.tr("기절·밀림 면역"), TranslationServer.tr("기절·밀림 면역"),
			HoverTooltip.layered(TranslationServer.tr("기절·밀림 면역\n기절과 강제 이동 면역"), TranslationServer.tr("기름에 미끄러지지 않음"))))
	entries.append_array(CombatLoot.passive_status_entries(unit))
	return entries


## 상태 칸에서 이름 옆에 흐리게 붙는 남은 턴.
static func turns_text(turns: int) -> String:
	return TranslationServer.tr_n("%d턴", "%d턴", turns) % turns


## 맵의 상태 아이콘에 올렸을 때의 설명. 아이콘 옆에는 수와 턴이 없으므로 제목에 붙이고(`화상 4/6 · 3턴`), 핵심만 적는다.
static func map_tip(entry: Dictionary) -> String:
	var lines: PackedStringArray = HoverTooltip.brief_of(entry["tooltip"]).split("\n")
	var name: String = entry["name"]
	var title: String = name if name.begins_with(lines[0]) else "%s · %s" % [lines[0], name]
	if not count_text(entry).is_empty():
		title += " " + count_text(entry)
	if entry["turns"] > 0:
		title += " · " + turns_text(entry["turns"])
	lines[0] = title
	return "\n".join(lines)


## 유닛 위에 아이콘으로 보이는 상태(#963). status_entries 중 STATUS_ICON_ORDER에 있는 것만, 급한 것부터 그 순서다.
static func overhead_status_entries(unit: CombatUnit) -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	shown.assign(status_entries(unit, 0).filter(func(entry: Dictionary) -> bool:
		return CombatUnit.STATUS_ICON_ORDER.has(entry["id"])))
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return CombatUnit.STATUS_ICON_ORDER.find(a["id"]) < CombatUnit.STATUS_ICON_ORDER.find(b["id"]))
	return shown
