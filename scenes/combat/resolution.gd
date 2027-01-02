class_name CombatResolution
extends RefCounted
## 피해·회복·착지·전투 불능·내성굴림 등 전투 해결 커널과 공유 상태를 소유한다.

signal changed
signal logged(message: String)
signal feedback(unit: CombatUnit, text: String)
## 글자 대신 아이콘(와 짧은 수치)으로 뜨는 팝업. icon은 CombatPresentation.popup_texture가 읽는 이름이나 그림 경로다.
signal icon_feedback(unit: CombatUnit, icon: String, text: String)
signal healed(unit: CombatUnit, amount: int)
signal hit_landed
signal damaged(target: Object)
signal downed(unit: CombatUnit)
signal struck(attacker: CombatUnit, target: CombatUnit, cell: Vector2i, hit: bool)
signal status_applied(target: CombatUnit, kind: String)
signal status_ticked(unit: CombatUnit, kind: String, amount: int)
signal oil_ignited(cells: Array[Vector2i])
signal prop_impacted(cell: Vector2i, broken: bool)
## 유닛이 스스로 걷지 않고 옮겨졌다(밀치기·끌기·돌진·바위). 표시용이며 칸은 이미 바뀌어 있다. 도약처럼 연출이 먼저 옮긴 착지에서도 나온다.
signal displaced(unit: CombatUnit)
signal prop_raised(prop: CombatGrid.Prop)
signal acted(unit: CombatUnit, action: String)

## 피해 주사위를 굴리는 방식. HIGHER는 애기살(두 번 굴려 높은 값), SUM은 기본 공격의 절대성공(두 번 굴려 더함)이다.
enum DamageRoll { ONCE, HIGHER, SUM }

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
## 지금 주는 피해가 턴 시작 틱이면 그 상태(burn·poison). damaged를 받는 쪽이 소리를 고른다.
var ticking: String = ""
## 지금 주는 피해를 방어막이 다 막았는지. ticking처럼 damaged를 받는 쪽이 소리를 고른다.
var shielded: bool = false
## 마지막 내성굴림. 회전회오리처럼 시전자가 굴리지 않는 동작의 대상 굴림이다.
var last_save: CombatChecks.RollResult
var last_damage_rolls: Array[int] = []
var last_damage: int = 0
var revision: int = 0
## 이번 전투에서 쓰러진 유닛과 그 까닭 한 줄(`고철로봇-3000 · 회전회오리`, `독`). 패배 화면이 보인다. 저장하지 않으므로 이어하기 앞의 까닭은 없다.
var fallen_causes: Dictionary[CombatUnit, String] = {}
## 마지막 아군이 쓰러진 라운드. 턴 순서에서 빼면 라운드가 넘어갈 수 있어 빼기 전에 적는다. 없으면 0이다.
var fallen_round: int = 0
## 확정된 굴림(CombatDiceRoll)을 보인다. 없으면 연출 없이 넘어간다. 보일지는 훅이 정한다.
var roll_animation: Callable
## 전투 불능 시 시계 슬롯·장판 정리를 위해 소유자가 연결하는 훅.
var on_incapacitated: Callable
## 아홉 번째 목숨 부활 시 상태 이상·시계 슬롯 정리를 위해 소유자가 연결하는 훅.
var on_revived: Callable
## 물 칸 착지 시 화상 해제를 위해 소유자가 연결하는 훅.
var on_land_water: Callable
## 착지 시 장판 진입 효과를 적용하기 위해 소유자가 연결하는 훅.
var on_land_ground: Callable


func bump_revision() -> void:
	revision += 1
	fallen_causes.clear()
	fallen_round = 0


func is_same_combat(unit: CombatUnit, expected_revision: int) -> bool:
	return expected_revision == revision and is_instance_valid(unit) and unit in units


## 남은 적이 없거나 남은 아군이 없으면 전투가 끝난 상태다. 아군 소환수(돌멩이 요정)는 승패 판정에서 빠진다(마법사 문서).
func is_over() -> bool:
	var ally: bool = false
	var enemy: bool = false
	for unit: CombatUnit in units:
		if unit.hit_points > 0:
			ally = ally or unit.is_ally and not unit.is_summon()
			enemy = enemy or not unit.is_ally
	return not ally or not enemy


## 전투 불능 전환. 상태 이상, 턴 순서와 표시를 함께 정리한다.
func incapacitate(target: CombatUnit) -> void:
	var start_revision: int = revision
	target.hit_points = 0
	downed.emit(target)
	if on_incapacitated.is_valid():
		on_incapacitated.call(target)
	if not is_same_combat(target, start_revision):
		return
	if turns != null:
		if target.is_ally:
			fallen_round = turns.round_number
		turns.remove_unit(target)
	if not is_same_combat(target, start_revision):
		return
	target.visible = false
	if is_over():
		dismiss_summons()


## 전투가 끝나면 아군 소환수가 사라진다(마법사 문서 돌멩이 요정). 전투 불능 연출과 기록 없이 판에서 뺀다.
func dismiss_summons() -> void:
	for unit: CombatUnit in units:
		if unit.is_summon() and unit.hit_points > 0:
			unit.hit_points = 0
			if on_incapacitated.is_valid():
				on_incapacitated.call(unit)
			if turns != null:
				turns.remove_unit(unit)
			unit.visible = false


func fall_damage(actor: CombatUnit, destination: Vector2i) -> int:
	return fall_damage_from(actor, actor.cell, destination)


func fall_damage_from(actor: CombatUnit, origin: Vector2i, destination: Vector2i) -> int:
	var drop: int = grid.height_at(origin) - grid.height_at(destination)
	return ceili((drop - 2) * actor.get_max_hit_points() * 0.15) if drop >= 3 else 0


## 부서진 상자 칸에 기존 드랍 풀의 아이템 1개를 떨어뜨린다. 보장·몬스터 드랍과 별도다 (환경요소 3-1).
func drop_crate_item(cell: Vector2i) -> void:
	var allies: Array[CombatUnit] = units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally and not unit.is_summon())
	var item: Dictionary = loot.roll_item(dice, act_number, allies)
	floor_loot.drop(cell, item)
	logged.emit(tr("나무 상자 파괴: %s 떨어짐") % CombatUnit.with_subject_particle(loot.name_of(item)))


## 살아서 도착한 아군이 그 칸의 아이템을 줍는다. 비용이 없고, 전투가 끝난 뒤에는 줍지 않는다 (환경요소 3-2).
func pick_up(unit: CombatUnit) -> void:
	# 아군 소환수는 줍지 않는다(개발 결정, #955).
	if not is_instance_valid(unit) or not unit.is_ally or unit.is_summon() or unit.hit_points <= 0 or is_over():
		return
	var item: Dictionary = floor_loot.pick_up(unit.cell)
	if item.is_empty():
		return
	var item_name: String = loot.name_of(item)
	logged.emit(tr("%s: %s 획득") % [unit.get_display_name(), item_name])
	icon_feedback.emit(unit, loot.icon_path(item), "")
	acted.emit(unit, "pick_up")
	changed.emit()


## 아군이 cells에 도착하며 줍게 될 아이템 안내. 줍을 것이 없으면 빈 문자열이다 (환경요소 3-4).
func pickup_note(unit: CombatUnit, cells: Array[Vector2i]) -> String:
	if unit == null or not unit.is_ally or unit.is_summon():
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
	displaced.emit(target)
	if not is_same_combat(target, start_revision):
		return
	if grid.pits.has(destination):
		# 낙사는 피해가 아니라 전투 불능이라 방어막이 받지 않는다.
		damage(target, target.hit_points, true, tr("낙사"))
		if not is_same_combat(target, start_revision):
			return
		logged.emit(tr("%s 낙사: 전투 불능") % target.get_display_name())
		if not is_same_combat(target, start_revision):
			return
		feedback.emit(target, tr("낙사"))
		return
	if on_land_water.is_valid():
		on_land_water.call(target)
	if not is_same_combat(target, start_revision):
		return
	if amount > 0:
		damage(target, amount, false, tr("낙하"))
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
## cause는 이 피해로 쓰러졌을 때 fallen_causes에 남길 까닭이다.
func damage(target: CombatUnit, amount: int, pierce: bool = false, cause: String = "") -> void:
	var start_revision: int = revision
	var absorbed: int = 0 if pierce else mini(target.shield_points, amount)
	if absorbed > 0:
		target.shield_points -= absorbed
		var remaining_shield: int = target.shield_points
		var shattered: bool = loot.shatters_shield_on_hit(target) and remaining_shield > 0
		if shattered:
			target.shield_points = 0
			target.shield_turns = 0
		elif target.shield_points == 0:
			target.shield_turns = 0
		amount -= absorbed
		logged.emit(tr("%s 방어막: 피해 %d 흡수 · 남은 방어막 %d") % [target.get_display_name(), absorbed, remaining_shield])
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
	shielded = absorbed > 0 and not lost_hp
	if lost_hp or absorbed > 0:
		hit_landed.emit()
		damaged.emit(target)
	# 이 피해로 쓰러지면 같은 호출 안에서 다음 유닛의 턴이 시작될 수 있어, 그 피해까지 틱으로 듣지 않게 먼저 비운다.
	ticking = ""
	shielded = false
	if not is_same_combat(target, start_revision):
		return
	if revived:
		logged.emit(tr("아홉 번째 목숨: %s 부활 · HP %d") % [target.get_display_name(), target.hit_points])
	elif target.hit_points == 0:
		if not cause.is_empty():
			fallen_causes[target] = cause
		incapacitate(target)


func _revive_with_ninth_life(unit: CombatUnit) -> bool:
	var restored_hp: int = loot.consume_revival_armor(unit)
	if restored_hp <= 0:
		return false
	unit.hit_points = restored_hp
	if on_revived.is_valid():
		on_revived.call(unit)
	return true


## 피해·방어막·함성의 대괄호 안 값은 가감을 적용한 결과다. 눈과 구별하도록 가감이 있으면 화살표를 붙인다.
static func rolled_die_text(actor: CombatUnit, ability: CombatUnit.Ability) -> String:
	var die_text: String = CombatUnit.ability_text(actor, ability)
	if actor.get_ability_modifier(ability) != 0:
		return die_text + " →"
	return die_text


## 로그의 굴림식. 예: `힘 d20 14 + 0`. 두 번 굴려 하나를 골랐으면 `힘 d20 3, 14 중 14 + 0`처럼 고른 눈을 함께 적는다.
static func dice_text(die_text: String, rolls: Array[int], bonus: int, best_of_two: bool = false) -> String:
	if best_of_two:
		return _with_bonus("%s %s" % [die_text, _picked_text(rolls.map(str), str(rolls.max()))], bonus)
	return _with_bonus("%s %s" % [die_text, " + ".join(rolls.map(str))], bonus)


static func _picked_text(rolls: Array, picked: String) -> String:
	return TranslationServer.tr("%s 중 %s") % [", ".join(rolls), picked]


static func _with_bonus(text: String, bonus: int) -> String:
	return "%s %s %d" % [text, "-" if bonus < 0 else "+", absi(bonus)]


## 명중굴림과 내성굴림의 로그 식. 유리·불리가 붙으면 앞에 까닭을 적는다. 예: `불리: 산만함 · 힘 d20 3, 14 중 3 + 1 = 4`.
static func check_text(unit: CombatUnit, ability: CombatUnit.Ability, result: CombatChecks.RollResult,
		factors: CombatChecks.RollFactors) -> String:
	var rolled: String = result.selected_text()
	if result.rolls.size() > 1:
		rolled = _picked_text(range(result.rolls.size()).map(result.roll_text), rolled)
	var text: String = "%s d%d %s" % [CombatUnit.ability_name(ability), unit.get_ability_sides(ability), rolled]
	# 절대실패면에는 숫자가 없고 가산도 소용없어 식을 적지 않는다.
	if result.face != CombatChecks.Face.ABSOLUTE_FAILURE:
		text = "%s = %d" % [_with_bonus(text, result.added()), result.total]
	if factors.advantages.is_empty() and factors.disadvantages.is_empty():
		return text
	return CombatActionRules.roll_mode_text(result.mode, factors) + " · " + text


## 피해 로그 한 줄. 방어막이 막은 몫도 든 피해를 먼저 적고 굴림식은 괄호에 넣는다.
static func damage_text(target: CombatUnit, amount: int, formula: String) -> String:
	return TranslationServer.tr("%s에게 피해 %d (%s) · 남은 HP %d") % [target.get_display_name(), amount, formula, target.hit_points]


## 내성굴림 로그 한 줄. title은 무엇에 대한 굴림인지다. 예: `독안개 건강 내성굴림`.
func log_save(unit: CombatUnit, title: String, ability: CombatUnit.Ability, result: CombatChecks.RollResult, dc: int,
		factors: CombatChecks.RollFactors) -> void:
	logged.emit(tr("%s %s: %s · %s (%d 이상 필요)") % [unit.get_display_name(), title, save_outcome(result),
		check_text(unit, ability, result, factors), dc])


## 쓰러진 까닭: 누구의 무슨 동작인지.
static func cause_text(actor: CombatUnit, action: String) -> String:
	return "%s · %s" % [actor.get_display_name(), CombatActionRules.name_of(action, actor)]


## 피해는 명중·내성 굴림과 무관하게 피해 능력치 주사위를 새로 굴린다 (능력치 기획서 4-9).
func deal_damage(actor: CombatUnit, target: CombatUnit, action: String, halved: bool, rolling: DamageRoll = DamageRoll.ONCE) -> void:
	var damage_ability: CombatUnit.Ability = CombatActionRules.damage_ability(actor, action)
	var roller: CombatUnit = CombatActionRules.damage_roller(actor)
	last_damage_rolls.clear()
	for _roll: int in 1 if rolling == DamageRoll.ONCE else 2:
		last_damage_rolls.append(CombatChecks.damage_roll(roller.get_ability_sides(damage_ability), dice,
			roller.get_ability_modifier(damage_ability), roller.get_absolute_faces(damage_ability)))
	var rolled: int = last_damage_rolls.max() if rolling == DamageRoll.HIGHER else last_damage_rolls.reduce(func(sum: int, roll: int) -> int: return sum + roll)
	# 무기 피해는 주사위를 두 번 굴려도 한 번만 더한다.
	var damage_bonus: int = CombatActionRules.damage_bonus(actor, action)
	var halves: bool = CombatActionRules.is_halved(actor, action)
	if halves:
		# 휩쓸기·쐐기돌·돌멩이 요정: max(1, ⌈굴림값 ÷ 2⌉ + 기타 가산치). 굴림값에 장비의 피해 능력치 가감을 이미 반영했다.
		last_damage = CombatActionRules.halved_damage(actor, action, rolled)
	else:
		last_damage = maxi(1, rolled + damage_bonus)
		if halved:
			last_damage = CombatChecks.halve_damage(last_damage)
	var die_text: String = rolled_die_text(roller, damage_ability)
	# 턴 시작에 쓰러지면 damage() 안에서 다음 유닛의 턴이 시작되고, 같은 모래폭풍의 피해가 두 값을 덮어쓴다. 기록과 팝업은 이 대상의 값을 쓴다.
	var amount: int = last_damage
	var rolls: Array[int] = last_damage_rolls.duplicate()
	damage(target, amount, false, cause_text(actor, action))
	last_damage = amount
	last_damage_rolls = rolls
	if action == "arrow_barrage":
		# 퍼붓기는 발마다 명중 여부와 피해를 한 줄로 기록한다.
		pass
	else:
		var formula: String = dice_text(die_text, last_damage_rolls, damage_bonus, rolling == DamageRoll.HIGHER)
		if halves:
			formula = "%s · %s" % [CombatActionRules.NAMES[action], _with_bonus("%s %s ÷ 2 → %d" % [
				die_text, " + ".join(last_damage_rolls.map(str)), ceili(rolled / 2.0)], damage_bonus)]
		elif action == "counter":
			formula = (tr("반격, 피해 절반") if halved else tr("반격, 반드시 명중")) + " · " + formula
		elif rolling == DamageRoll.HIGHER:
			formula = tr("애기살") + " · " + formula
		elif halved:
			formula = tr("내성 성공으로 절반") + " · " + formula
		if rolling == DamageRoll.SUM:
			formula = tr("절대성공") + " · " + formula
		logged.emit(damage_text(target, last_damage, formula))
	if action == "sandstorm":
		# 시전자가 때린 것이 아니라 턴 시작에 장판이 준 피해다. 화상과 독처럼 그림을 붙여 무엇에 다쳤는지 보인다.
		icon_feedback.emit(target, action, str(last_damage))
	else:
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
	var saved: CombatChecks.RollResult = _saving_throw(unit, ability, dc)
	show_roll_in_background(_save_roll(unit, ability, saved, dc))
	return saved


## 여러 유닛의 내성굴림을 한 번에 하고 배경 연출 하나로 보인다. 로그와 결과의 처리는 부른 쪽이 한다. 결과는 유닛마다 하나다.
func perform_background_saves(targets: Array[CombatUnit], ability: CombatUnit.Ability, dc: int) -> Dictionary[CombatUnit, CombatChecks.RollResult]:
	var rolls: Array[CombatDiceRoll] = []
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = _roll_saves(targets, ability, dc, "", rolls)
	if not rolls.is_empty():
		show_roll_in_background(CombatDiceRoll.together(rolls))
	return saves


## 광역 동작의 대상들이 함께 하는 내성굴림. 모두 한 번에 굴려 한 창에 함께 보이고, 주사위가 멈춘 뒤 로그를 남기고 유닛마다의 결과를 돌려준다.
## 연출이 끝난 뒤 돌아오므로 부른 쪽은 전투가 그대로인지 다시 확인하고, 대상마다 결과를 적용한다.
func save_together(targets: Array[CombatUnit], action: String, dc: int) -> Dictionary[CombatUnit, CombatChecks.RollResult]:
	var ability: CombatUnit.Ability = CombatActionRules.SAVE_ABILITIES[action]
	var rolls: Array[CombatDiceRoll] = []
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = _roll_saves(targets, ability, dc, action, rolls)
	if rolls.is_empty():
		return saves
	var rolled_revision: int = revision
	await show_roll(CombatDiceRoll.together(rolls))
	for target: CombatUnit in saves:
		if rolled_revision != revision or is_over():
			break
		last_save = saves[target]
		_log_action_save(target, action, dc)
	return saves


## 대상마다 내성굴림을 하고 보일 굴림을 rolls에 모은다.
func _roll_saves(targets: Array[CombatUnit], ability: CombatUnit.Ability, dc: int, action: String,
		rolls: Array[CombatDiceRoll]) -> Dictionary[CombatUnit, CombatChecks.RollResult]:
	var saves: Dictionary[CombatUnit, CombatChecks.RollResult] = {}
	for target: CombatUnit in targets:
		saves[target] = _saving_throw(target, ability, dc, action)
		rolls.append(_save_roll(target, ability, saves[target], dc))
	return saves


func _saving_throw(unit: CombatUnit, ability: CombatUnit.Ability, dc: int, action: String = "") -> CombatChecks.RollResult:
	return CombatChecks.saving_throw(unit.get_ability_sides(ability), unit.get_defense_bonus() + grid.phalanx_save_bonus(unit), dc,
		CombatActionRules.save_mode(unit, ability, action), dice, unit.get_ability_modifier(ability), unit.get_absolute_faces(ability))


func _save_roll(unit: CombatUnit, ability: CombatUnit.Ability, saved: CombatChecks.RollResult, dc: int) -> CombatDiceRoll:
	return CombatDiceRoll.save(unit, unit.get_ability_sides(ability), saved, saved.added(), tr("DC"), dc, ability)


## 대상이 동작의 내성 능력치로 DC에 내성굴림하고 로그를 남긴다. 결과는 last_save에도 둔다 (4-1).
func roll_save(target: CombatUnit, action: String, dc: int) -> CombatChecks.RollResult:
	last_save = _saving_throw(target, CombatActionRules.SAVE_ABILITIES[action], dc, action)
	_log_action_save(target, action, dc)
	return last_save


func _log_action_save(target: CombatUnit, action: String, dc: int) -> void:
	var ability: CombatUnit.Ability = CombatActionRules.SAVE_ABILITIES[action]
	log_save(target, tr("%s 내성굴림") % CombatUnit.ability_name(ability), ability, last_save, dc,
		CombatActionRules.save_factors(target, ability, action))


## 방금 굴린 내성굴림(last_save)을 화면용 굴림으로 만든다. 기준값은 DC다.
func save_roll(target: CombatUnit, action: String, dc: int) -> CombatDiceRoll:
	return _save_roll(target, CombatActionRules.SAVE_ABILITIES[action], last_save, dc)


func save_outcome(result: CombatChecks.RollResult) -> String:
	if result.face == CombatChecks.Face.ABSOLUTE_SUCCESS:
		return tr("성공(절대성공)")
	if result.face == CombatChecks.Face.ABSOLUTE_FAILURE:
		return tr("실패(절대실패)")
	return tr("성공") if result.success else tr("실패")
