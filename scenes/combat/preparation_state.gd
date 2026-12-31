class_name CombatPreparationState
extends RefCounted
## 승리 뒤 정비 화면의 도메인 상태와 아이템 이동·폐기·종료·선택·드래그 규칙.

enum ContinueOutcome { NONE, CONFIRM_FINISH, BAG_SHORTAGE, FINISHED }
enum ConfirmOutcome { NONE, DISCARDED, BAG_SHORTAGE, FINISHED }

var loot: CombatLoot
var party: Array[CombatUnit] = []
var rewards: Array[Dictionary] = []
## 승리 때 줍지 않아 사라진 상자 아이템 수. 정비 화면에서 알린다.
var lost_floor_items: int = 0
var active: bool = false
var final_stage: bool = false
var last_in_act: bool = false
## 마치면 거점 시설이 열리는지. 거점 뒤에 정비가 한 번 더 열린다.
var hub_next: bool = false
## 고른 칸: "reward"·"bag"·"weapon"·"armor"·"potion"과 보상·가방·캐릭터 번호, "ability"와 능력치, "skill"과 트리의 자리.
var selected_kind: String = ""
var selected_index: int = -1
## 고른 물약 칸 번호("potion"일 때만 뜻이 있다).
var selected_slot: int = -1
var confirm_finish: bool = true
var discard_index: int = -1
var confirming_finish: bool = false


func open(
	model: CombatLoot, allies: Array[CombatUnit], drops: Array[Dictionary],
	is_final: bool, is_last_in_act: bool, lost_drops: int = 0
) -> bool:
	if active or model == null:
		return false
	loot = model
	party = allies
	rewards = drops
	final_stage = is_final
	last_in_act = is_last_in_act
	lost_floor_items = lost_drops
	clear_selection()
	cancel_confirmation()
	active = true
	return true


func close() -> void:
	active = false
	clear_selection()
	cancel_confirmation()


func bag_limit() -> int:
	return loot.bag_limit() if loot != null else 0


func potion_limit() -> int:
	return loot.potion_limit() if loot != null else 0


func bag_shortage() -> int:
	if loot == null:
		return 0
	return maxi(0, loot.bag.size() + rewards.size() - bag_limit())


func unassigned_bag_potion_count() -> int:
	if loot == null:
		return 0
	var limit: int = potion_limit()
	var has_open_slot: bool = false
	for unit: CombatUnit in party:
		if unit.potions.size() < limit:
			has_open_slot = true
			break
	if not has_open_slot:
		return 0
	var count: int = 0
	for item: Dictionary in loot.bag:
		if loot.kind_of(item) == "potion":
			count += 1
	return count


func needs_finish_confirmation(enabled: bool) -> bool:
	return active and enabled and not (rewards.is_empty() and units_with_leftovers().is_empty())


## 쓸 곳이 있는데 쓰지 않은 강화나 포인트가 있는 캐릭터. 런이 끝나거나 거점 뒤에 정비가 또 열리면 알릴 것이 없다.
func units_with_leftovers() -> Array[CombatUnit]:
	var units: Array[CombatUnit] = []
	if not final_stage and not hub_next:
		units.assign(party.filter(func(unit: CombatUnit) -> bool: return unit.growth.usable_die_upgrades() + unit.growth.usable_skill_points() > 0))
	return units


func upgrade_die(ally: int, ability: CombatUnit.Ability, choice: int) -> bool:
	return active and not is_confirming() and ally >= 0 and ally < party.size() and party[ally].upgrade_die(ability, choice)


## 배우지 않은 스킬은 배우고, 배운 스킬은 강화한다.
func spend_point(ally: int, skill: String) -> bool:
	if not active or is_confirming() or ally < 0 or ally >= party.size():
		return false
	var growth: CombatGrowth = party[ally].growth
	return growth.upgrade_skill(skill) if growth.knows(skill) else growth.learn(skill)


func should_confirm_finish() -> bool:
	return needs_finish_confirmation(confirm_finish)


func is_confirming() -> bool:
	return confirming_finish or discard_index >= 0


func enable_finish_confirmation() -> void:
	confirm_finish = true


func cancel_confirmation() -> void:
	discard_index = -1
	confirming_finish = false


func select_item(kind: String, index: int, slot: int = -1) -> bool:
	if not active:
		return false
	selected_kind = kind
	selected_index = index
	selected_slot = slot
	return true


func clear_selection() -> void:
	selected_kind = ""
	selected_index = -1
	selected_slot = -1


func has_selection() -> bool:
	return not selected_kind.is_empty()


func selected_item() -> Dictionary:
	return item_at(selected_kind, selected_index, selected_slot)


func selected_owner() -> CombatUnit:
	if selected_kind in ["reward", "bag"] or selected_index < 0 or selected_index >= party.size():
		return null
	return party[selected_index]


func request_discard(index: int) -> bool:
	if not active or is_confirming() or loot == null or index < 0 or index >= loot.bag.size():
		return false
	discard_index = index
	return true


func request_continue() -> ContinueOutcome:
	if not active or is_confirming():
		return ContinueOutcome.NONE
	if should_confirm_finish():
		confirming_finish = true
		return ContinueOutcome.CONFIRM_FINISH
	if bag_shortage() > 0:
		return ContinueOutcome.BAG_SHORTAGE
	if finish():
		return ContinueOutcome.FINISHED
	return ContinueOutcome.NONE


func confirm_pending(skip_future_finish: bool = false) -> ConfirmOutcome:
	if not active:
		cancel_confirmation()
		return ConfirmOutcome.NONE
	if discard_index >= 0:
		var index: int = discard_index
		discard_index = -1
		return ConfirmOutcome.DISCARDED if discard_bag_item(index) else ConfirmOutcome.NONE
	if confirming_finish:
		confirming_finish = false
		if bag_shortage() > 0:
			return ConfirmOutcome.BAG_SHORTAGE
		if finish():
			if skip_future_finish:
				confirm_finish = false
			return ConfirmOutcome.FINISHED
	return ConfirmOutcome.NONE


func finish() -> bool:
	if not active or is_confirming() or loot == null or bag_shortage() > 0:
		return false
	loot.bag.append_array(rewards)
	rewards.clear()
	clear_selection()
	cancel_confirmation()
	active = false
	return true


## 이 캐릭터의 `slot`번 물약 칸의 물약류 아이템(`{id, stats}`). 빈 칸이면 빈 Dictionary다.
func slot_potion(unit: CombatUnit, slot: int) -> Dictionary:
	if loot == null or unit == null or slot < 0 or slot >= unit.potions.size():
		return {}
	var id: String = unit.potions[slot]
	return {} if loot.potion_definition(id).is_empty() else loot.make_item(id)


## 지정한 칸의 아이템. 범위를 벗어나거나 비어 있으면 빈 Dictionary다.
func item_at(kind: String, index: int, slot: int = -1) -> Dictionary:
	match kind:
		"reward":
			return rewards[index] if index >= 0 and index < rewards.size() else {}
		"bag":
			return loot.bag[index] if loot != null and index >= 0 and index < loot.bag.size() else {}
		"weapon":
			return party[index].weapon if index >= 0 and index < party.size() else {}
		"armor":
			return party[index].armor if index >= 0 and index < party.size() else {}
		"potion":
			return slot_potion(party[index], slot) if index >= 0 and index < party.size() else {}
	return {}


func can_receive(ally: int, item: Dictionary, from_bag: bool) -> bool:
	if loot == null or ally < 0 or ally >= party.size() or item.is_empty():
		return false
	var unit: CombatUnit = party[ally]
	if not loot.can_equip(unit, item):
		return false
	if from_bag:
		return unit.potions.size() < potion_limit() if loot.kind_of(item) == "potion" else true
	return loot.can_receive(unit, item)


func receive_reward(index: int, ally: int) -> bool:
	if not active or is_confirming() or loot == null or index < 0 or index >= rewards.size() \
		or ally < 0 or ally >= party.size():
		return false
	if not loot.receive(party[ally], rewards[index]):
		return false
	rewards.remove_at(index)
	return true


func store_reward(index: int) -> bool:
	if not active or is_confirming() or loot == null or index < 0 or index >= rewards.size() \
		or loot.bag.size() >= bag_limit():
		return false
	loot.bag.append(rewards.pop_at(index))
	return true


func receive_from_bag(index: int, ally: int) -> bool:
	if not active or is_confirming() or loot == null or ally < 0 or ally >= party.size():
		return false
	return loot.receive_from_bag(party[ally], index)


func unequip_armor(ally: int) -> bool:
	if not active or is_confirming() or loot == null or ally < 0 or ally >= party.size():
		return false
	return loot.unequip_armor(party[ally])


func transfer_potion(source: int, target: int, slot: int = -1) -> bool:
	if not active or is_confirming() or loot == null or source < 0 or source >= party.size() \
		or target < 0 or target >= party.size():
		return false
	return loot.transfer_potion(party[source], party[target], slot)


func discard_bag_item(index: int) -> bool:
	if not active or is_confirming() or loot == null or index < 0 or index >= loot.bag.size():
		return false
	loot.bag.remove_at(index)
	return true


func can_drop(
	source_kind: String, source_index: int, source_item: Dictionary,
	target_kind: String, target_index: int, source_slot: Variant = -1
) -> bool:
	if not active or is_confirming() or loot == null:
		return false
	if source_kind in ["reward", "bag"]:
		var items: Array[Dictionary] = rewards if source_kind == "reward" else loot.bag
		if source_index < 0 or source_index >= items.size() or source_item != items[source_index]:
			return false
		var item: Dictionary = items[source_index]
		if target_kind == "empty_bag":
			return source_kind == "reward" and loot.bag.size() < bag_limit()
		return target_kind in [loot.kind_of(item), "ally"] \
			and can_receive(target_index, item, source_kind == "bag")
	if source_index < 0 or source_index >= party.size():
		return false
	if source_kind == "armor":
		return target_kind == "empty_bag" and source_item == party[source_index].armor \
			and loot.armor_unequip_blocker(party[source_index]).is_empty()
	# 끌기 시작 때의 칸이 그대로 그 물약일 때만 넘긴다.
	return (source_kind == "potion" and target_kind in ["potion", "ally"]
		and target_index >= 0 and target_index < party.size()
		and source_slot is int and source_item == slot_potion(party[source_index], source_slot)
		and not source_item.is_empty()
		and source_index != target_index
		and party[target_index].potions.size() < potion_limit())


func apply_drop(
	source_kind: String, source_index: int, source_item: Dictionary,
	target_kind: String, target_index: int, source_slot: Variant = -1
) -> bool:
	if not can_drop(source_kind, source_index, source_item, target_kind, target_index, source_slot):
		return false
	match source_kind:
		"reward":
			return store_reward(source_index) if target_kind == "empty_bag" else receive_reward(source_index, target_index)
		"bag":
			return receive_from_bag(source_index, target_index)
		"armor":
			return unequip_armor(source_index)
		"potion":
			return transfer_potion(source_index, target_index, int(source_slot))
	return false


func create_drag_payload(owner_id: int, kind: String, index: int, slot: int = -1) -> Variant:
	if not active or is_confirming() or kind == "weapon":
		return null
	var item: Dictionary = item_at(kind, index, slot)
	if item.is_empty():
		return null
	return {"owner": owner_id, "kind": kind, "index": index, "slot": slot, "item": item.duplicate(true)}


func can_drop_payload(owner_id: int, data: Variant, target_kind: String, target_index: int) -> bool:
	if not active or is_confirming() or not data is Dictionary \
		or data.get("owner") != owner_id or not data.get("index") is int \
		or not data.get("kind") is String or not data.get("item") is Dictionary:
		return false
	return can_drop(data.kind, data.index, data.item, target_kind, target_index, data.get("slot"))


func apply_drop_payload(owner_id: int, data: Variant, target_kind: String, target_index: int) -> bool:
	if not can_drop_payload(owner_id, data, target_kind, target_index):
		return false
	return apply_drop(data.kind, data.index, data.item, target_kind, target_index, data.get("slot"))
