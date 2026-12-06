class_name CombatResolution
extends RefCounted
## 피해·회복·착지·전투 불능·상태 부여·내성굴림 등 전투 해결 커널과 공유 상태를 소유한다.

const POISON_DC: int = 4

signal changed
signal logged(message: String)
signal feedback(unit: CombatUnit, text: String)
signal healed(unit: CombatUnit, amount: int)
signal hit_landed
signal damaged(target: Object)
signal downed(unit: CombatUnit)
signal struck(attacker: CombatUnit, target: CombatUnit, cell: Vector2i, hit: bool)
signal status_applied(target: CombatUnit, kind: String)
signal oil_ignited(cells: Array[Vector2i])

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
## 마지막 내성굴림. 회전회오리처럼 시전자가 굴리지 않는 동작의 대상 굴림이다.
var last_save: CombatChecks.RollResult
var last_damage_rolls: Array[int] = []
var last_damage: int = 0
var revision: int = 0
## 확정된 굴림(CombatDiceRoll)을 보인다. 없으면 연출 없이 넘어간다. 보일지는 훅이 정한다.
var roll_animation: Callable
## 전투 불능 시 시계 슬롯·장판 정리를 위해 소유자가 연결하는 훅.
var on_incapacitated: Callable
## 기절 부여·부활 등으로 유닛 효과가 바뀔 때 시계 슬롯 정리를 위해 소유자가 연결하는 훅.
var on_effects_changed: Callable
## 착지 시 장판 진입 효과를 적용하기 위해 소유자가 연결하는 훅.
var on_land_ground: Callable


func bump_revision() -> void:
	revision += 1


func is_same_combat(unit: CombatUnit, expected_revision: int) -> bool:
	return expected_revision == revision and is_instance_valid(unit) and unit in units


## 남은 적이 없거나 남은 아군이 없으면 전투가 끝난 상태다.
func is_over() -> bool:
	var ally: bool = false
	var enemy: bool = false
	for unit: CombatUnit in units:
		if unit.hit_points > 0:
			ally = ally or unit.is_ally
			enemy = enemy or not unit.is_ally
	return not ally or not enemy


## 전투 불능 전환. 상태 이상, 턴 순서와 표시를 함께 정리한다.
func incapacitate(target: CombatUnit) -> void:
	var start_revision: int = revision
	target.hit_points = 0
	downed.emit(target)
	target.is_stunned = false
	target.status_effects.clear()
	target.clear_unit_effects()
	target.stealthed = false
	if on_incapacitated.is_valid():
		on_incapacitated.call(target)
	if not is_same_combat(target, start_revision):
		return
	if turns != null:
		turns.remove_unit(target)
	if not is_same_combat(target, start_revision):
		return
	target.visible = false


func apply_status(source: CombatUnit, target: CombatUnit, kind: String,
		dc: int = POISON_DC, allow_downed_source: bool = false) -> bool:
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
		if on_effects_changed.is_valid():
			on_effects_changed.call()
	else:
		if target.get_status_count(kind) >= 3:
			return false
		target.status_effects.append(CombatUnit.StatusEffect.new(kind, source, 2 if kind == "burn" else 4, dc))
	status_applied.emit(target, kind)
	changed.emit()
	return true


func apply_fallen(unit: CombatUnit) -> void:
	unit.fallen = true
	status_applied.emit(unit, "fallen")
	logged.emit(tr("%s 넘어짐") % unit.get_display_name())
	feedback.emit(unit, tr("넘어짐"))
	changed.emit()


## 독안개로 얻은 독 중첩은 기간이 없고(turns_left 0) 시전자가 쓰러져도 남는다.
func apply_fog_poison(source: CombatUnit, target: CombatUnit, dc: int) -> void:
	target.status_effects.append(CombatUnit.StatusEffect.new("poison", source, 0, dc))
	status_applied.emit(target, "poison")
	logged.emit(tr("%s 독안개: 독 부여") % target.get_display_name())
	feedback.emit(target, tr("독"))
	changed.emit()


## 유닛의 화상 중첩을 모두 지운다.
func remove_burns(unit: CombatUnit) -> void:
	for effect: CombatUnit.StatusEffect in unit.status_effects.duplicate():
		if effect.kind == "burn":
			unit.status_effects.erase(effect)


func clear_burn_in_water(unit: CombatUnit) -> void:
	if unit.cell not in grid.water_cells or unit.get_status_count("burn") == 0:
		return
	var start_revision: int = revision
	remove_burns(unit)
	changed.emit()
	if not is_same_combat(unit, start_revision):
		return
	logged.emit(tr("%s 물: 화상 해제") % unit.get_display_name())
	if not is_same_combat(unit, start_revision):
		return
	feedback.emit(unit, tr("물: 화상 해제"))


func fall_damage(actor: CombatUnit, destination: Vector2i) -> int:
	return fall_damage_from(actor, actor.cell, destination)


func fall_damage_from(actor: CombatUnit, origin: Vector2i, destination: Vector2i) -> int:
	var drop: int = grid.height_at(origin) - grid.height_at(destination)
	return ceili((drop - 2) * actor.get_max_hit_points() * 0.15) if drop >= 3 else 0


## 부서진 상자 칸에 기존 드랍 풀의 아이템 1개를 떨어뜨린다. 보장·몬스터 드랍과 별도다 (환경요소 3-1).
func drop_crate_item(cell: Vector2i) -> void:
	var allies: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally)
	var item: Dictionary = loot.roll_item(dice, act_number, allies)
	floor_loot.drop(cell, item)
	logged.emit(tr("나무 상자 파괴: %s 떨어짐") % CombatUnit.with_subject_particle(loot.name_of(item)))


## 살아서 도착한 아군이 그 칸의 아이템을 줍는다. 비용이 없고, 전투가 끝난 뒤에는 줍지 않는다 (환경요소 3-2).
func pick_up(unit: CombatUnit) -> void:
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


func land(target: CombatUnit, destination: Vector2i) -> void:
	var start_revision: int = revision
	var amount: int = fall_damage(target, destination)
	target.cell = destination
	if grid.pits.has(destination):
		# 낙사는 피해가 아니라 전투 불능이라 방어막이 받지 않는다.
		damage(target, target.hit_points, true)
		if not is_same_combat(target, start_revision):
			return
		logged.emit(tr("%s 낙사: 전투 불능") % target.get_display_name())
		if not is_same_combat(target, start_revision):
			return
		feedback.emit(target, tr("낙사"))
		return
	clear_burn_in_water(target)
	if not is_same_combat(target, start_revision):
		return
	if amount > 0:
		damage(target, amount)
		if not is_same_combat(target, start_revision):
			return
		# 낙하 피드백 전에 착지 위치와 HP를 화면에 반영한다.
		changed.emit()
		if not is_same_combat(target, start_revision):
			return
		logged.emit(tr("%s 낙하 피해: %d · HP %d") % [target.get_display_name(), amount, target.hit_points])
		if not is_same_combat(target, start_revision):
			return
		feedback.emit(target, str(amount))
	if not is_same_combat(target, start_revision):
		return
	if on_land_ground.is_valid():
		on_land_ground.call(target)
	if is_same_combat(target, start_revision):
		pick_up(target)


## 방어막이 HP보다 먼저 모든 피해(공격, 화상·독, 낙하, 과부하)를 받는다. pierce는 낙사처럼 방어막을 지나친다.
func damage(target: CombatUnit, amount: int, pierce: bool = false) -> void:
	var start_revision: int = revision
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
		if not is_same_combat(target, start_revision):
			return
		if shattered:
			logged.emit(tr("%s 방어막 소멸(남은 %d)") % [target.get_display_name(), remaining_shield])
			if not is_same_combat(target, start_revision):
				return
	var before: int = target.hit_points
	target.hit_points = maxi(0, target.hit_points - amount)
	var lost_hp: bool = target.hit_points < before
	var revived: bool = lost_hp and target.hit_points == 0 and not pierce and _revive_with_ninth_life(target)
	if lost_hp or absorbed > 0:
		hit_landed.emit()
		damaged.emit(target)
	if not is_same_combat(target, start_revision):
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
	if on_effects_changed.is_valid():
		on_effects_changed.call()
	return true


## 피해는 명중·내성 굴림과 무관하게 피해 능력치 주사위를 새로 굴린다 (능력치 기획서 4-9).
func deal_damage(actor: CombatUnit, target: CombatUnit, action: String, halved: bool, best_of_two: bool = false) -> void:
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
	damage(target, last_damage)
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


func heal(actor: CombatUnit, amount: int, label: String) -> void:
	var before: int = actor.hit_points
	actor.hit_points = mini(actor.get_max_hit_points(), actor.hit_points + amount)
	logged.emit(tr("%s %s: HP +%d → %d") % [actor.get_display_name(), label, actor.hit_points - before, actor.hit_points])
	healed.emit(actor, actor.hit_points - before)


## 굴림 연출이 끝날 때까지 기다린다. 연출 훅이 없으면 바로 넘어간다.
func show_roll(roll: CombatDiceRoll) -> void:
	if roll_animation.is_valid():
		await roll_animation.call(roll)


## 중간에 멈출 수 없는 처리(턴 시작 효과, AI가 기다리지 않고 부르는 만능팔)에서 기다리지 않고 보이기만 한다.
func show_roll_in_background(roll: CombatDiceRoll) -> void:
	if roll_animation.is_valid():
		roll_animation.call(roll)


## 내성굴림을 실행하고 배경 연출용 굴림을 보낸다.
func perform_background_save(unit: CombatUnit, ability: CombatUnit.Ability, dc: int) -> CombatChecks.RollResult:
	var sides: int = unit.get_ability_sides(ability)
	var saved: CombatChecks.RollResult = CombatChecks.saving_throw(sides, unit.get_defense_bonus(),
		dc, CombatActionRules.save_mode(unit, ability), dice, unit.get_ability_modifier(ability))
	show_roll_in_background(CombatDiceRoll.save(unit, sides, saved, saved.added(), tr("DC"), dc, ability))
	return saved


## 대상이 동작의 내성 능력치로 DC에 내성굴림하고 로그를 남긴다. 결과는 last_save에도 둔다 (4-1).
func roll_save(target: CombatUnit, action: String, dc: int) -> CombatChecks.RollResult:
	var ability: CombatUnit.Ability = CombatActionRules.SAVE_ABILITIES[action]
	var sides: int = target.get_ability_sides(ability)
	last_save = CombatChecks.saving_throw(sides, target.get_defense_bonus(), dc, CombatActionRules.save_mode(target, ability, action), dice,
		target.get_ability_modifier(ability))
	logged.emit(tr("%s %s 내성(%s): %s d%d %s %+d = %d / DC %d · %s") % [target.get_display_name(),
		CombatUnit.ability_name(ability), CombatActionRules.roll_mode_text(last_save.mode, CombatActionRules.save_factors(target, ability, action)),
		CombatUnit.ability_name(ability), sides,
		str(last_save.rolls), last_save.added(), last_save.total, dc, save_outcome(last_save)])
	return last_save


## 방금 굴린 내성굴림(last_save)을 화면용 굴림으로 만든다. 기준값은 DC다.
func save_roll(target: CombatUnit, action: String, dc: int) -> CombatDiceRoll:
	var ability: CombatUnit.Ability = CombatActionRules.SAVE_ABILITIES[action]
	var sides: int = target.get_ability_sides(ability)
	return CombatDiceRoll.save(target, sides, last_save, last_save.added(), tr("DC"), dc, ability)


## 요인이 붙은 내성굴림의 이유 글(개발 결정, #500). 요인이 없으면 빈 문자열이라 기존 로그 문구가 그대로다.
func save_reason(unit: CombatUnit, ability: CombatUnit.Ability) -> String:
	var factors: CombatChecks.RollFactors = CombatActionRules.save_factors(unit, ability)
	if factors.disadvantages.is_empty():
		return ""
	return CombatActionRules.roll_mode_text(factors.mode(), factors)


func save_outcome(result: CombatChecks.RollResult) -> String:
	if result.face == CombatChecks.Face.ABSOLUTE_SUCCESS:
		return tr("성공(절대성공)")
	if result.face == CombatChecks.Face.ABSOLUTE_FAILURE:
		return tr("실패(절대실패)")
	return tr("성공") if result.success else tr("실패")
