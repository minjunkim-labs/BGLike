class_name HubRules
extends RefCounted
## 거점 시설 한 곳을 한 번 방문하는 동안의 규칙과 진행. 화면은 HubScreen이 맡는다(#1166).
## 시설마다 이 클래스를 이어받는다. 저장할 값은 save_state()에만 있고, 골드·가방·장비·주사위는 전투 저장에 이미 있다.

## 확정한 거래나 굴림 뒤에 보낸다. 전투가 곧바로 저장해 불러오기로 되돌릴 수 없다.
signal committed

var loot: CombatLoot
## 쓰러진 아군도 들어 있다. 굴릴 수 있는지는 can_roll()로 본다.
var party: Array[CombatUnit] = []
## 전투와 같은 주사위다. 굴림 순서가 저장되므로 이어해도 같은 결과가 나온다.
var dice: CombatDice
## 막 깬 막(1 또는 2). 여기서 얻는 아이템의 얻은 막이라 사는 값, 판매가, 분해 재련석의 기준이다. 수치는 gear_act()로 굴린다.
var act: int = 1


func enter(model: CombatLoot, allies: Array[CombatUnit], act_dice: CombatDice, act_number: int) -> void:
	loot = model
	party = allies
	dice = act_dice
	act = act_number


## 처음 도착했을 때 한 번 부른다. 진열처럼 방문할 때 정하는 것을 굴린다. 이어하기에서는 부르지 않는다.
func begin() -> void:
	pass


## 이 방문의 진행. Object 없이 GameSave에 그대로 쓸 수 있는 값이다.
func save_state() -> Dictionary:
	return {}


## is_valid_state()를 통과한 값으로 되돌린다.
func load_state(_data: Dictionary) -> void:
	pass


## 저장 파일의 값을 믿지 않고 검사한다. enter() 전에 부르므로 필요한 것은 인자로 받는다.
## saved_party는 저장한 파티 유닛의 상태(`hit_points`, `kind` 등)이며 이미 검사한 값이다.
func is_valid_state(data: Dictionary, _catalog: CombatLoot, _act_number: int, _saved_party: Array) -> bool:
	return data.is_empty()


## 이 방문에 내놓은 유니크의 id마다 이미 얻었는지. 저장 검사가 is_valid_state()를 통과한 값을 이번 런의 기록과 맞춰 본다(#1169).
func unique_offers(_data: Dictionary) -> Dictionary[String, bool]:
	return {}


## 장비의 수치를 굴리는 막. 거점에서 얻은 장비는 다음 막에서 쓰므로 다음 막의 범위다(#1201). 거점은 2막 뒤까지만 있다.
func gear_act() -> int:
	return act + 1


## 유니크가 아닌 아이템 하나를 다음 막의 수치로 굴린다. upper_half면 범위의 위쪽 절반만 쓴다.
func draw_normal(kind: String, upper_half: bool = false) -> Dictionary:
	return _earned_here(loot.roll_normal(kind, dice, gear_act(), party, upper_half))


## 후보에서 유니크 하나를 뽑아 빼고 다음 막의 수치로 굴린다. 후보가 없으면 빈 Dictionary다.
func draw_unique(candidates: Array[String]) -> Dictionary:
	return {} if candidates.is_empty() else _earned_here(
		loot.roll_unique(candidates.pop_at(dice.roll(candidates.size()) - 1), dice, gear_act()))


## 얻은 막을 이 거점의 막으로 적는다. 굴린 막을 그대로 두면 값과 재련석까지 오른다.
func _earned_here(item: Dictionary) -> Dictionary:
	if not item.is_empty():
		item.act = act
	return item


## 쓰러진 아군의 주사위는 굴릴 수 없다.
func can_roll(ally: int) -> bool:
	return ally >= 0 and ally < party.size() and party[ally].hit_points > 0
