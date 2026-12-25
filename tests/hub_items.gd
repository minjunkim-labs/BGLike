extends RefCounted
## 거점 화면의 넘침 검사가 함께 쓰는, 글이 가장 길어지는 아이템(#1189). 새 거점 화면의 넘침 검사도 여기서 만든다.


## 거점은 2막 뒤까지만 열리므로 2막의 가장 큰 수치다.
static func best(loot: CombatLoot, id: String) -> Dictionary:
	var item: Dictionary = loot.make_item(id, {}, 2)
	var definition: Dictionary = loot.definition(id)
	for stat: String in definition["stats"]:
		item.stats[stat] = int(definition["stats"][stat][1][1])
	for stat: String in definition.get("choice_stats", {}):
		item.stats[stat] = int(definition["choice_stats"][stat][1].back())
	return item


## 재련소에서 절대성공까지 나온 best(). 올릴 수 있는 수치가 모두 한계까지, 첫 수치만 하나 더 오른다. 올릴 수치가 없으면 best()와 같다.
static func refined(loot: CombatLoot, id: String) -> Dictionary:
	var item: Dictionary = best(loot, id)
	var points: Dictionary[String, int] = {}
	for stat: String in loot.enhanceable_stats(item):
		points[stat] = CombatLoot.ENHANCE_BONUS_LIMIT if points.is_empty() else CombatLoot.ENHANCE_LIMIT
	return CombatLoot.with_enhancement(item, points)
