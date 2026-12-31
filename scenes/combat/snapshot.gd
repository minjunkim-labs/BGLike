class_name CombatSnapshot
extends RefCounted
## 전투·정비·거점 자동 저장 섹션의 조립, 신뢰 불가 데이터 검증, 복원 적용을 맡는다 (docs/adr/0003).


## 스테이지별 저장 검증에 필요한 최소 메타데이터. 장면 인스턴스화 없이 검증할 수 있다.
class StageMeta extends RefCounted:
	var map_size: Vector2i = Vector2i.ZERO
	var identities: Array = []
	var tree_cells: Array[Vector2i] = []
	var crate_count: int = 0

	static func from_stage(stage: CombatStage, party_kinds: Array[CombatUnit.Kind]) -> StageMeta:
		var meta: StageMeta = StageMeta.new()
		meta.map_size = stage.map_size
		meta.identities = party_kinds.map(func(kind: CombatUnit.Kind) -> Array: return [kind, true])
		var enemies: Node = stage.enemies.instantiate()
		for child: Node in enemies.get_children():
			meta.identities.append([(child as CombatUnit).kind, false])
		enemies.free()
		meta.tree_cells = stage.tree_cells() + stage.removed_tree_cells
		meta.crate_count = stage.crate_cells.size()
		return meta


## restore_save 검증 결과. 유효하면 전투 복원 뒤 정비 화면을 열지 여부를 함께 담는다.
class SavePlan extends RefCounted:
	var valid: bool = false
	var error_message: String = ""
	var combat: Dictionary = {}
	var open_preparation: bool = false
	## 거점 화면을 열고 있었으면 그 시설의 id와 진행. 시설이 아니면 id가 비어 있다 (#1166).
	var facility: String = ""
	var facility_state: Dictionary = {}


## apply_combat()가 복원한 뒤 전투 장면이 이어 받을 값.
class AppliedCombat extends RefCounted:
	var waiting_for_start: bool = false
	var last_ally: CombatUnit
	var replay_actions: int = 0


## 이어하기에 필요한 전투 상태 전체. Object 없이 GameSave에 그대로 쓸 수 있는 값이다.
static func capture_combat(progress: CombatActProgress, waiting_for_start: bool, actions: CombatActions,
		loot: CombatLoot, units: Array[CombatUnit], turns: CombatTurns, last_ally: CombatUnit) -> Dictionary:
	var state: Dictionary = progress.save_state()
	state["waiting_for_start"] = waiting_for_start
	state.merge(actions.save_state())
	state["bag"] = loot.bag
	state["gold"] = loot.gold
	state["refining_stones"] = loot.refining_stones
	state["earned_uniques"] = loot.earned_uniques
	state["units"] = units.map(func(unit: CombatUnit) -> Dictionary: return unit.save_state(units))
	state["turns"] = turns.save_state(units)
	state["last_ally"] = units.find(last_ally)
	return state.duplicate(true)


## GameSave.write()에 넘길 sections 딕셔너리를 조립한다. party는 새 게임에서 고른 직업 명단이다(#704).
## hub는 거점 화면이 열려 있을 때 그 시설의 진행이고, 닫혀 있으면 null이다. 어느 시설인지는 전투 칸의 facilities 끝에 있다.
static func capture_sections(combat_state: Dictionary, party: Array[CombatUnit.Kind], preparation_visible: bool,
		hub: Variant = null) -> Dictionary:
	var sections: Dictionary = {"combat": combat_state, "party": party.duplicate()}
	# 선택한 칸과 열린 확인 창은 저장하지 않는다. 이어하기는 같은 화면 단계에서 아무것도 고르지 않은 채 시작한다.
	if preparation_visible:
		# 보상 확인 단계가 있던 판과 같은 모양을 유지한다. 그 판의 `false` 저장도 정비 화면으로 이어한다.
		sections["preparation"] = {"maintaining": true}
	if hub is Dictionary:
		sections["hub"] = (hub as Dictionary).duplicate(true)
	return sections


## 저장 파일의 전투 섹션을 신뢰하지 않고 모든 하위 모듈·교차 불변식을 검증한다.
static func is_valid_combat(state: Variant, stage_count: int, stage_meta_lookup: Callable,
		loot: CombatLoot) -> bool:
	if not (state is Dictionary and state.get("waiting_for_start", false) is bool
			and CombatActProgress.is_valid_state(state, stage_count, loot)
			and state.get("units") is Array and state.get("last_ally") is int
			and _valid_items(state.get("bag"), loot) and state.bag.size() <= loot.bag_limit()
			and _valid_currency(state.get("gold")) and _valid_currency(state.get("refining_stones"))):
		return false
	if state.get("waiting_for_start", false) and state.rewarded:
		return false
	# 첫 판용 1-1은 적의 수가 달라 그 배치의 명단과 맞춰 본다(#900).
	var meta: StageMeta = (stage_meta_lookup.call(state.stage, true) if CombatActProgress.is_first_layout(state)
		else stage_meta_lookup.call(state.stage)) as StageMeta
	if meta == null:
		return false
	return _validate_combat_with_meta(state, meta, loot)


static func _validate_combat_with_meta(state: Dictionary, meta: StageMeta, loot: CombatLoot) -> bool:
	var identities: Array = meta.identities
	var saved_units: Array = state.units
	var count: int = saved_units.size()
	# 늘어나는 유닛은 새끼 거미와, 파티에 마법사가 있을 때의 돌멩이 요정뿐이고 한 칸에 하나다.
	if count < identities.size() or count > identities.size() + meta.map_size.x * meta.map_size.y:
		return false
	var fairy: Array = [CombatUnit.Kind.STONE_FAIRY, true]
	var fairies: int = 0
	var growths: Array[CombatGrowth] = []
	for index: int in range(count):
		var saved: Variant = saved_units[index]
		var identity: Array = identities[index] if index < identities.size() else [CombatUnit.Kind.SPIDERLING, false]
		if (index >= identities.size() and saved is Dictionary and [saved.get("kind"), saved.get("ally")] == fairy
				and [CombatUnit.Kind.MAGE, true] in identities):
			identity = fairy
			fairies += 1
		var growth: CombatGrowth = CombatUnit.saved_growth(saved, CombatActProgress.rewards_earned(state))
		if (growth == null or not CombatUnit.is_valid_state(saved, count, meta.map_size, growth) or [saved.kind, saved.ally] != identity
				or not loot.is_valid_equipment_for_unit(saved.weapon, "weapon", growth)
				or not loot.is_valid_equipment_for_unit(saved.armor, "armor", growth)
				or not loot.is_valid_potions(saved.potions) or not (saved.ally or saved.potions.is_empty())
				or identity == fairy and not (saved.weapon.is_empty() and saved.armor.is_empty() and saved.potions.is_empty())):
			return false
		growths.append(growth)
		var agility_sides: int = growth.sides(CombatUnit.Ability.AGILITY)
		# 옛 면(1~n)으로 굴린 저장도 받는다. d4만 옛 최댓값 4가 지금 3보다 크다(#1221).
		var highest_roll: int = maxi(agility_sides, CombatChecks.highest_value(agility_sides))
		# 생성한 새끼는 굴리지 않고 엄마 앞에 삽입되므로 원본 값 0을 보존한다.
		if saved.initiative_roll < (1 if index < identities.size() else 0) or saved.initiative_roll > highest_roll:
			return false
	# 쓰러진 요정도 스테이지가 끝날 때까지 남으므로, 요정은 마법사가 쓴 횟수까지 있고 살아 있는 것은 한 마리다.
	# 요정의 HP는 그 마법사의 솜씨 주사위 면 수를 넘지 않는다.
	if fairies > 0:
		var caster: int = identities.find([CombatUnit.Kind.MAGE, true])
		var called: Array = saved_units.filter(func(saved: Dictionary) -> bool: return [saved.kind, saved.ally] == fairy)
		var used: int = CombatActionRules.combat_uses(growths[caster], "stone_fairy") - int(saved_units[caster].get("stone_fairy_left", 1))
		if (fairies > used or called.filter(func(saved: Dictionary) -> bool: return saved.hit_points > 0).size() > 1
				or called.any(func(saved: Dictionary) -> bool: return saved.hit_points > growths[caster].sides(CombatUnit.Ability.FINESSE))):
			return false
	if not _valid_uniques(state, loot):
		return false
	if not (state.last_ally >= 0 and state.last_ally < count and saved_units[state.last_ally].ally
			and [saved_units[state.last_ally].kind, true] != fairy
			and CombatTurns.is_valid_state(state.get("turns"), count)
			and CombatActions.is_valid_state(state, count, meta.map_size, meta.tree_cells)):
		return false
	# 바위벽의 내구도와 개수는 세운 마법사의 솜씨 주사위와 강화가 정한다.
	var walls: Array = state.props.filter(func(saved: Array) -> bool: return saved[0] == "rock_wall")
	if not walls.all(func(saved: Array) -> bool:
			var grown: CombatGrowth = growths[saved[3]]
			var limit: int = CombatProps.UPGRADED_MAX_WALLS if grown.is_upgraded("rock_wall") else CombatProps.MAX_WALLS
			return (saved_units[saved[3]].ally and saved[2] <= grown.sides(CombatUnit.Ability.FINESSE)
				and walls.filter(func(other: Array) -> bool: return other[3] == saved[3]).size() <= limit)):
		return false
	# 떨어진·주운 아이템은 이 스테이지의 상자 수를 넘지 않고, 남은 상자 칸에 떨어져 있지 않다.
	var crates: Array = state.props.filter(func(saved: Array) -> bool: return saved[0] == "crate")
	if not (CombatFloorLoot.is_valid_state(state.get("floor_loot"), meta.map_size,
			maxi(0, meta.crate_count - crates.size()), loot.is_valid_drop)
			and crates.all(func(saved: Array) -> bool: return state.floor_loot.drops.all(
				func(drop: Array) -> bool: return drop[0] != saved[1]))):
		return false
	# 턴 순서는 살아 있는 유닛 전부다. 쓰러진 유닛이나 빠진 유닛이 있으면 턴이 끝없이 넘어가거나 멈춘다.
	var order: Array = state.turns.order
	var living: Array = range(count).filter(func(index: int) -> bool: return saved_units[index].hit_points > 0)
	if (order.size() != living.size() or not living.all(func(index: int) -> bool: return index in order)
			or not order.is_empty() and state.turns.current < 0):
		return false
	if not CombatStatusClock.is_valid_cross_state(state.clock_slots, saved_units, order):
		return false
	# 모래 장판은 시전자가 집중하는 동안만 있다(마법사 문서). 집중 상태는 유닛에, 장판은 장판 기록에 있다.
	for saved: Array in state.grounds:
		if (saved[2] in CombatGrounds.SAND_KINDS
				and (saved_units[saved[0]].get(CombatActionRules.CONCENTRATION_COUNTERS[saved[2]], 0) <= 0
				# 한 번 쓴 모래는 서로 다른 칸이고 3×3 안에 모두 들어간다.
				or state.grounds.any(func(other: Array) -> bool:
					var gap: Vector2i = (other[1] - saved[1]).abs()
					return (not is_same(other, saved) and other[0] == saved[0] and other[2] == saved[2]
						and (gap == Vector2i.ZERO or maxi(gap.x, gap.y) > 2))))):
			return false
	var replay: Variant = state.get("replay", {})
	if not (replay is Dictionary and replay.get("actions", 0) is int
			and replay.get("actions", 0) <= CombatUnit.SAVED_INT_LIMIT and replay.get("reactions", []) is Array
			and replay.get("reactions", []).size() <= CombatUnit.SAVED_INT_LIMIT
			# 반응 답은 bool이거나, 반사신경이 고른 지도 안의 칸이다.
			and replay.get("reactions", []).all(func(answer: Variant) -> bool:
				return answer is bool or answer is Vector2i and Rect2i(Vector2i.ZERO, meta.map_size).has_point(answer))
			and (replay.get("actions", 0) > 0 or replay.get("reactions", []).is_empty())):
		return false
	if state.get("waiting_for_start", false) and (state.turns.round != 1 or replay.get("actions", 0) != 0):
		return false
	if replay.get("actions", 0) == 0:
		return true
	# 적 턴 중간 저장은 살아 있는 적의 차례이고 양편이 남아 있을 때만 있다.
	var current: int = state.turns.current
	return (replay.actions > 0 and current >= 0 and not saved_units[current].ally
		and saved_units[current].hit_points > 0
		and saved_units.any(func(unit: Dictionary) -> bool: return unit.ally and unit.hit_points > 0))


## GameSave.read()의 sections(combat + 선택적 preparation·hub)를 검증하고 복원 계획을 돌려준다.
static func parse_save(sections: Variant, stage_count: int, stage_meta_lookup: Callable,
		loot: CombatLoot) -> SavePlan:
	var plan: SavePlan = SavePlan.new()
	var combat: Variant = sections.get("combat") if sections is Dictionary else null
	var screen: Variant = sections.get("preparation", {}) if sections is Dictionary else null
	if not (screen is Dictionary and combat is Dictionary
			and is_valid_combat(combat, stage_count, stage_meta_lookup, loot)):
		plan.error_message = "저장을 읽을 수 없음"  # NO_TRANSLATE: push_warning 디버그 문구
		return plan
	# #345의 지도 준비 정비 화면 저장(`before_battle`)은 #395 뒤에 만들지 않는다. 그 화면의 변경은 이미 combat에 있어
	# 같은 지도 준비로 이어한다.
	var before_battle: bool = screen.get("before_battle") is bool and screen.before_battle
	if not screen.is_empty():
		var valid: bool = screen.get("maintaining") is bool
		if before_battle:
			valid = valid and screen.size() == 2 and screen.maintaining and combat.get("waiting_for_start", false)
		else:
			valid = valid and screen.keys() == ["maintaining"] and combat.rewarded
			valid = valid and combat.units.all(func(unit: Dictionary) -> bool: return unit.ally or unit.hit_points <= 0)
		if not valid:
			plan.error_message = "저장한 정비 단계가 전투 상태와 맞지 않음"  # NO_TRANSLATE: push_warning 디버그 문구
			return plan
	var hub: Variant = sections.get("hub")
	if hub != null:
		if not (screen.is_empty() and _is_valid_hub(hub, combat, loot, stage_count)):
			plan.error_message = "저장한 거점 시설이 전투 상태와 맞지 않음"  # NO_TRANSLATE: push_warning 디버그 문구
			return plan
		plan.facility = combat.facilities.back()
		plan.facility_state = hub
	plan.valid = true
	plan.combat = combat
	plan.open_preparation = not screen.is_empty() and not before_battle
	return plan


## 거점은 막의 마지막 스테이지를 이긴 뒤에만 열린다. 전투 칸은 이미 검증했다.
static func _is_valid_hub(hub: Variant, combat: Dictionary, loot: CombatLoot, stage_count: int) -> bool:
	if not (hub is Dictionary and combat.rewarded and not combat.facilities.is_empty()
			and combat.stage % CombatActProgress.STAGES_PER_ACT == CombatActProgress.STAGES_PER_ACT - 1 and combat.stage < stage_count - 1
			and combat.units.all(func(unit: Dictionary) -> bool: return unit.ally or unit.hit_points <= 0)):
		return false
	var saved_party: Array = combat.units.filter(func(unit: Dictionary) -> bool:
		return unit.ally and unit.kind != CombatUnit.Kind.STONE_FAIRY)
	var rules: HubRules = HubFacilities.make_rules(combat.facilities.back())
	if not rules.is_valid_state(hub, loot, combat.stage / CombatActProgress.STAGES_PER_ACT + 1, saved_party):
		return false
	# 이미 얻은 유니크를 내놓거나, 얻었다는 유니크가 기록에 없으면 같은 유니크를 두 번 얻을 수 있다.
	var offers: Dictionary[String, bool] = rules.unique_offers(hub)
	return offers.keys().all(func(id: String) -> bool: return offers[id] == (id in combat.earned_uniques))


## 검증된 전투 상태를 progress·loot·units·actions·turns에 순서대로 복원한다.
static func apply_combat(state: Dictionary, progress: CombatActProgress, loot: CombatLoot,
		units: Array[CombatUnit], actions: CombatActions, turns: CombatTurns,
		spawn_enemy: Callable) -> AppliedCombat:
	progress.load_state(state)
	loot.bag.assign(state.bag)
	loot.gold = state.gold
	loot.refining_stones = state.refining_stones
	loot.earned_uniques.assign(state.earned_uniques)
	for saved: Dictionary in state.units.slice(units.size()):
		units.append(spawn_enemy.call(saved) as CombatUnit)
	for index: int in range(units.size()):
		units[index].load_state(state.units[index], units)
	actions.link_summons()
	actions.load_state(state)
	turns.load_state(state.turns, units)
	var replay: Dictionary = state.get("replay", {})
	actions.replay_answers.assign(replay.get("reactions", []))
	var applied: AppliedCombat = AppliedCombat.new()
	applied.waiting_for_start = state.get("waiting_for_start", false)
	applied.last_ally = units[state.last_ally]
	applied.replay_actions = replay.get("actions", 0)
	return applied


static func _valid_items(items: Variant, loot: CombatLoot) -> bool:
	return items is Array and (items as Array).all(loot.is_valid_item)


## 유니크는 거점에서만, 한 런에 하나씩만 얻는다(#1169). 얻은 유니크의 기록은 서로 다르고, 가방과 장비의 유니크는
## 그 기록에 하나씩만 있다. 팔거나 버린 유니크는 기록에만 남는다.
static func _valid_uniques(state: Dictionary, loot: CombatLoot) -> bool:
	var earned: Variant = state.get("earned_uniques")
	if not (earned is Array and earned.all(func(id: Variant) -> bool:
			return id is String and loot.is_unique(id) and earned.count(id) == 1)):
		return false
	# 저장한 빈 배열의 원소 타입은 무엇이든 될 수 있으므로, 타입 없는 배열에 모은다.
	var held: Array = []
	held.append_array(state.bag)
	for unit: Dictionary in state.units:
		held.append_array([unit.weapon, unit.armor])
	var ids: Array = held.filter(loot.is_unique).map(func(item: Dictionary) -> String: return item.id)
	return ids.all(func(id: String) -> bool: return id in earned and ids.count(id) == 1)


## 재화는 음수가 될 수 없다. 거점 시설에서 벌고 쓰므로 지금 스테이지로 상한을 계산하지 않는다 (#1165).
static func _valid_currency(amount: Variant) -> bool:
	return amount is int and amount >= 0 and amount <= CombatLoot.CURRENCY_LIMIT
