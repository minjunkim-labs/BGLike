class_name HubFacilities
extends RefCounted
## 거점 시설 목록과 고르는 규칙(#1166). 막 사이마다 열린 시설 중 하나를 무작위로 고르고, 한 런에서 같은 시설은 다시 나오지 않는다.

## 시설 id마다 규칙과 화면. `open`이 거짓인 시설은 아직 만드는 중이라 뽑히지 않고, 저장에 있어도 읽지 않는다.
## 시설을 켤 때는 `rules`와 `screen`을 더하고 `open`을 참으로 바꾼다.
const FACILITIES: Dictionary[String, Dictionary] = {
	"shop": {"open": true, "rules": preload("res://scenes/hub/shop_rules.gd"), "screen": preload("res://scenes/hub/shop_screen.gd")},
	"shell_club": {"open": true, "rules": preload("res://scenes/hub/shell_club_rules.gd"), "screen": preload("res://scenes/hub/shell_club_screen.gd")},
	"forge": {"open": true, "rules": preload("res://scenes/hub/forge_rules.gd"), "screen": preload("res://scenes/hub/forge_screen.gd")},
}


static func is_open(id: Variant) -> bool:
	return id is String and FACILITIES.has(id) and FACILITIES[id].open


## 이번 런에 아직 나오지 않은 열린 시설.
static func left(visited: Array[String]) -> Array[String]:
	var ids: Array[String] = []
	for id: String in FACILITIES:
		if is_open(id) and id not in visited:
			ids.append(id)
	return ids


## 이번 런에 아직 나오지 않은 열린 시설 중 하나. 남은 시설이 없으면 빈 글이고, 그때는 거점 없이 다음 막으로 간다.
static func pick(visited: Array[String], dice: CombatDice) -> String:
	var ids: Array[String] = left(visited)
	return "" if ids.is_empty() else ids[dice.roll(ids.size()) - 1]


static func make_rules(id: String) -> HubRules:
	return FACILITIES[id].rules.new() as HubRules


static func make_screen(id: String) -> HubScreen:
	return FACILITIES[id].screen.new() as HubScreen
