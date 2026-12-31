class_name CombatActProgress
extends RefCounted
## 3막 진행. 스테이지 승리에 따라 정비 단계 보상과 3막 졸업을 정한다. 지면 런이 끝나 진행이 남지 않는다 (#1164).

const STAGES_PER_ACT: int = 3
## 막마다 스테이지 하나를 깰 때 받는 골드(#1165). 3막 뒤에는 거점이 없어 받지 않는다. 최종 튜닝 전의 임시 수치다.
const STAGE_GOLD: Array[int] = [25, 35, 0]

var stage_count: int
var stage_index: int = 0
var graduated: bool = false
## 1-1을 첫 판용 배치로 열었는지(#900). 새로 시작할 때 정하고, 이어하기는 저장한 값을 따른다.
var first_layout: bool = false
## 이번 런에서 열린 거점 시설의 id를 나온 순서로. 같은 시설을 다시 뽑지 않고, 거점 화면의 저장은 마지막 시설의 것이다(#1166).
var facilities: Array[String] = []
## 이번 스테이지의 드랍. 승리를 처음 기록할 때 한 번만 굴린다.
var rewards: Array[Dictionary] = []
var _victory_recorded: bool = false
## 이번 스테이지를 깬 뒤의 거점을 이미 열었는지. 저장에는 따로 적지 않고 나온 시설의 수로 안다.
var hub_visited: bool = false


func _init(count: int) -> void:
	stage_count = count


func act_number() -> int:
	return stage_index / STAGES_PER_ACT + 1


func stage_in_act() -> int:
	return stage_index % STAGES_PER_ACT + 1


func is_final_stage() -> bool:
	return stage_index == stage_count - 1


func is_last_in_act() -> bool:
	return stage_in_act() == STAGES_PER_ACT


## 정비를 마치면 거점이 열리는지. 1막과 2막의 마지막 스테이지 뒤에 한 번만 열리고, 3막 뒤에는 바로 졸업이다.
func opens_hub() -> bool:
	return is_last_in_act() and not is_final_stage() and not hub_visited


## 막의 첫 스테이지는 HP, 전투 불능, 스킬 횟수를 회복한다.
func starts_act() -> bool:
	return stage_in_act() == 1


## 이 스테이지를 깨면 받는 골드.
func stage_gold() -> int:
	return STAGE_GOLD[act_number() - 1]


func begin_stage() -> void:
	rewards.clear()
	_victory_recorded = false
	hub_visited = false


## picked는 이번 전투에서 주운 상자 아이템이다. 굴린 드랍 뒤에 합산한다. 골드와 party의 주사위 강화·스킬 포인트도 여기서 한 번만 더한다.
## 마지막 스테이지 뒤에는 쓸 곳이 없어 강화와 포인트를 주지 않는다.
func record_victory(loot: CombatLoot, monster_count: int, dice: CombatDice,
		picked: Array[Dictionary] = [], party: Array[CombatUnit] = []) -> void:
	if _victory_recorded:
		return
	rewards = loot.roll_rewards(monster_count, dice, act_number(), party)
	rewards.append_array(picked.duplicate(true))
	loot.earn_gold(stage_gold())
	if not is_final_stage():
		for unit: CombatUnit in party:
			unit.growth.earn()
	_victory_recorded = true


func save_state() -> Dictionary:
	return {"stage": stage_index, "rewards": rewards, "rewarded": _victory_recorded,
		"first_layout": first_layout, "facilities": facilities}


## 이어하기. 승리 뒤에 저장했다면 굴린 드랍을 그대로 쓰고 다시 굴리지 않는다.
func load_state(data: Dictionary) -> void:
	stage_index = data.stage
	first_layout = is_first_layout(data)
	graduated = false
	rewards.assign(data.rewards)
	_victory_recorded = data.rewarded
	facilities.assign(data.facilities)
	# 막 하나에 시설 하나라, 깬 막의 수만큼 나왔으면 이번 거점은 이미 지났거나 지금 열려 있다.
	hub_visited = _victory_recorded and is_last_in_act() and facilities.size() >= act_number()


## 저장한 전투가 첫 판용 1-1 배치인지. 이 칸이 없는 옛 저장은 지금 배치다.
static func is_first_layout(data: Dictionary) -> bool:
	return data.get("first_layout", false)


## 저장한 진행까지 캐릭터마다 받은 주사위 강화의 수. 스킬 포인트도 같다. 마지막 스테이지를 이겨도 더 받지 않지만, 넘지 않는지만 보므로 가르지 않는다.
static func rewards_earned(data: Dictionary) -> int:
	return data.stage + int(data.rewarded)


static func is_valid_state(data: Variant, count: int, loot: CombatLoot) -> bool:
	if not (data is Dictionary and data.get("stage") is int and data.stage >= 0 and data.stage < count
			and data.get("rewarded") is bool and data.get("rewards") is Array
			and (data.rewards as Array).all(loot.is_valid_drop)
			and data.rewards.size() <= CombatUnit.SAVED_INT_LIMIT):
		return false
	if data.get("first_layout", false) is not bool or data.get("first_layout", false) and data.stage != 0:
		return false
	# 막의 마지막 스테이지는 승리를 기록한 뒤에 깬 것으로 센다 (#477).
	var acts_cleared: int = (data.stage / STAGES_PER_ACT
		+ (1 if data.rewarded and data.stage % STAGES_PER_ACT == STAGES_PER_ACT - 1 else 0))
	# 거점은 막 하나에 많아야 하나이고 3막 뒤에는 없다. 나올 수 있는 시설이 모자란 막은 거점 없이 지난다 (#1166).
	return (data.get("facilities") is Array and data.facilities.size() <= mini(acts_cleared, count / STAGES_PER_ACT - 1)
			and data.facilities.all(HubFacilities.is_open)
			and data.facilities.all(func(id: String) -> bool: return data.facilities.count(id) == 1))


## 정비 단계를 마친 뒤 다음 스테이지로 간다. 마지막 스테이지면 3막 졸업이다.
func advance() -> void:
	if is_final_stage():
		graduated = true
	else:
		stage_index += 1
