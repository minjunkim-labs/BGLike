extends RefCounted
## 거점 화면의 넘침 검사가 함께 쓰는, 글이 가장 길어지는 아이템(#1189). 새 거점 화면의 넘침 검사도 여기서 만든다.
## 거점 장비의 수치를 견주는 표도 여기에 한 번만 둔다.

## 기획(게임 구조 4-4, 유니크 3장)의 표. 거점에서 얻은 장비의 수치마다 [1막 뒤, 2막 뒤]에 나올 수 있는 값이고, 다음 막의 범위다(#1201).
const GEAR_VALUES: Dictionary[String, Array] = {"attack_bonus": [[3, 4], [5, 6]], "damage_bonus": [[4, 5, 6], [7, 8, 9]],
	"defense_bonus": [[3, 4], [5, 6, 7]], "max_hit_points": [[5, 6, 7, 8], [9, 10, 11, 12, 13, 14]],
	"intelligence_modifier": [[3, 4], [4, 5, 6]], "heal_die": [[6, 8, 10], [8, 10, 12]], "barrage_cap": [[2, 3, 4], [2, 3, 4]]}


## 거점이 내놓는 가장 큰 수치. 거점은 2막 뒤까지만 열리고 다음 막의 수치로 굴리므로 3막의 가장 큰 수치다(#1201).
static func best(loot: CombatLoot, id: String) -> Dictionary:
	return _largest(loot, id, 3)


## 거점에 끼고 오는 장비가 재련소에서 절대성공까지 나온 것. 거점에 오기 전에 얻은 장비라 2막의 가장 큰 수치에서 올린다.
## 올릴 수 있는 수치가 모두 한계까지 오르고, 하나 더 오르는 수치는 마지막 것이다.
## 피해가 있는 무기는 피해가 +10으로 두 자리가 되어, 명중이 하나 더 오를 때보다 글이 길다. 올릴 수치가 없으면 그대로다.
static func refined(loot: CombatLoot, id: String) -> Dictionary:
	var item: Dictionary = _largest(loot, id, 2)
	var stats: Array[String] = loot.enhanceable_stats(item)
	var points: Dictionary[String, int] = {}
	for stat: String in stats:
		points[stat] = CombatLoot.ENHANCE_BONUS_LIMIT if stat == stats.back() else CombatLoot.ENHANCE_LIMIT
	return CombatLoot.with_enhancement(item, points)


static func _largest(loot: CombatLoot, id: String, act: int) -> Dictionary:
	var item: Dictionary = loot.make_item(id, {}, 2)
	var definition: Dictionary = loot.definition(id)
	for stat: String in definition["stats"]:
		item.stats[stat] = int(definition["stats"][stat][act - 1][1])
	for stat: String in definition.get("choice_stats", {}):
		item.stats[stat] = int(definition["choice_stats"][stat][act - 1].back())
	return item
