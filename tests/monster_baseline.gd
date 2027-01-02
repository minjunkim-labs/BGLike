extends RefCounted
## 몬스터 수치 튜닝(2026-11, #702) 이전의 몬스터 수치와 독 틱 피해, 그리고 검사용으로 정한 큰 아군 주사위와 최대 HP.
## 아군 값은 게임에 있던 값이 아니다. 기존 검사가 가정하는 HP(전사 11, 궁수 9)에 맞춰 건강 주사위와 기본 HP를 골랐다.
## 기존 회귀 검사는 판정·AI·장판 규칙을 검증하려고 이 값을 가정한다. `apply()`로 실제 정의를 이 값으로 되돌린 뒤 검사한다.
## AC도 그때 민첩 주사위로 계산하던 값으로 고정한다. 주사위 면이 바뀌어(#1221) 표준값이 달라졌다.
## 지금 쓰는 실제 값은 tests/combat_monster_stats_test.gd가 따로 검사한다.


static func _novice_barbarian() -> Dictionary:
	return {
		"abilities": [10, 6, 4, 4, 4, 4], "defense_bonus": 0,
		"art_id": "novice_barbarian", "max_hit_points": 12, "armor_class": 4,
		"attack_bonus": 3, "damage_bonus": 1, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack", "second_wind"]
	}


static func _novice_archer() -> Dictionary:
	return {
		"abilities": [4, 10, 4, 4, 4, 4], "defense_bonus": 0,
		"art_id": "novice_archer", "max_hit_points": 14, "armor_class": 6,
		"attack_bonus": 0, "damage_bonus": 1, "attack_range": 8,
		"attack_ability": CombatUnit.Ability.AGILITY, "is_ranged": true, "direct_fire": true,
		# 능력치가 아닌 연출 값이라 unit_definitions.gd와 같게 둔다(공격 그림의 화살 자리).
		"arrow_point": Vector2(44, 22),
		"actions": ["attack", "disengage"]
	}


static func _scrap_robot_1000() -> Dictionary:
	return {
		"abilities": [12, 4, 8, 4, 12, 4], "defense_bonus": 2,
		"art_id": "scrap_robot_1000", "boss": true, "max_hit_points": 40, "armor_class": 5,
		"movement": 6,
		"attack_bonus": 3, "damage_bonus": 2, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack"]
	}


static func _scrap_robot_2000() -> Dictionary:
	return {
		"abilities": [12, 4, 8, 4, 12, 4], "defense_bonus": 3,
		"art_id": "scrap_robot_2000", "boss": true, "max_hit_points": 45, "armor_class": 6,
		"movement": 6,
		"attack_bonus": 3, "damage_bonus": 2, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack", "pull"]
	}


static func _scrap_robot_3000() -> Dictionary:
	return {
		"abilities": [12, 4, 8, 4, 12, 4], "defense_bonus": 4,
		"art_id": "scrap_robot_3000", "boss": true, "max_hit_points": 50, "armor_class": 7,
		"movement": 6,
		"attack_bonus": 3, "damage_bonus": 2, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack", "pull", "spin"]
	}


static func _spiderling() -> Dictionary:
	return {
		"abilities": [4, 8, 4, 4, 4, 4], "defense_bonus": 0,
		"art_id": "spiderling", "max_hit_points": 1, "armor_class": 5,
		"poison_immune": true, "extra_reward": false,
		"attack_bonus": 3, "damage_bonus": 1, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack"]
	}


static func _mother_spider() -> Dictionary:
	return {
		"abilities": [8, 6, 4, 4, 6, 8], "defense_bonus": 1,
		"art_id": "mother_spider", "max_hit_points": 20, "armor_class": 5, "poison_immune": true,
		"movement": 6,
		"attack_bonus": 3, "damage_bonus": 2, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack", "spawn"]
	}


static func _fog_spider() -> Dictionary:
	return {
		"abilities": [6, 6, 4, 4, 4, 8], "defense_bonus": 0,
		"art_id": "fog_spider", "max_hit_points": 12, "armor_class": 4, "poison_immune": true,
		"movement": 6,
		"attack_bonus": 3, "damage_bonus": 1, "attack_range": 1,
		"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
		"actions": ["attack", "fog"]
	}


## 아군의 실제 시작 주사위. 착용 조건처럼 직업의 시작 주사위를 보는 규칙은 use_starting_dice()로 되돌리고 검사한다.
static var _starting_base_hit_points: int = 0
static var _starting_dice: Dictionary[CombatUnit.Kind, Array] = {}
static var _starting_armor_classes: Dictionary[CombatUnit.Kind, int] = {}
static var _starting_skills: Dictionary[CombatUnit.Kind, Array] = {}


## 스킬 규칙을 보는 검사는 배우는 순서와 상관없이 모든 스킬을 가진 아군을 쓴다(#1223).
static func learn_all_skills() -> void:
	for kind: CombatUnit.Kind in CombatUnitDefinitions.ALLY_DEFINITIONS:
		if not _starting_skills.has(kind):
			_starting_skills[kind] = CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["starting_skills"]
		var growth: CombatGrowth = CombatGrowth.new()
		growth.kind = kind
		CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["starting_skills"] = growth.tree().skills.filter(growth.is_ready)


## 실제 게임처럼 기본 스킬 2개로 시작한다.
static func use_starting_skills() -> void:
	for kind: CombatUnit.Kind in _starting_skills:
		CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["starting_skills"] = _starting_skills[kind]


## 아군의 주사위와 기본 최대 HP, 직업 기본 AC만 실제 시작 값으로 되돌린다. apply()가 바꾼 몬스터와 DC 보정은 그대로다.
## 이어지는 검사가 큰 주사위를 쓰면 use_grown_dice()를 다시 부른다.
static func use_starting_dice() -> void:
	if _starting_dice.is_empty():
		return
	CombatUnitDefinitions.ally_base_hit_points = _starting_base_hit_points
	for kind: CombatUnit.Kind in _starting_dice:
		CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["abilities"] = _starting_dice[kind]
		CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["base_armor_class"] = _starting_armor_classes[kind]


static func apply() -> void:
	CombatUnitDefinitions.NOVICE_BARBARIAN.clear()
	CombatUnitDefinitions.NOVICE_BARBARIAN.merge(_novice_barbarian())
	CombatUnitDefinitions.NOVICE_ARCHER.clear()
	CombatUnitDefinitions.NOVICE_ARCHER.merge(_novice_archer())
	CombatUnitDefinitions.SCRAP_ROBOT_1000.clear()
	CombatUnitDefinitions.SCRAP_ROBOT_1000.merge(_scrap_robot_1000())
	CombatUnitDefinitions.SCRAP_ROBOT_2000.clear()
	CombatUnitDefinitions.SCRAP_ROBOT_2000.merge(_scrap_robot_2000())
	CombatUnitDefinitions.SCRAP_ROBOT_3000.clear()
	CombatUnitDefinitions.SCRAP_ROBOT_3000.merge(_scrap_robot_3000())
	CombatUnitDefinitions.SPIDERLING.clear()
	CombatUnitDefinitions.SPIDERLING.merge(_spiderling())
	CombatUnitDefinitions.MOTHER_SPIDER.clear()
	CombatUnitDefinitions.MOTHER_SPIDER.merge(_mother_spider())
	CombatUnitDefinitions.FOG_SPIDER.clear()
	CombatUnitDefinitions.FOG_SPIDER.merge(_fog_spider())
	use_grown_dice()
	learn_all_skills()
	# 위 몬스터의 명중 가산은 낮추기 전 값이라 그만큼 메우는 DC 보정도 없다(#1222).
	CombatActionRules.DC_BONUSES.clear()
	CombatActionRules.poison_tick_damage = 1


## 아군만 자란 뒤의 큰 주사위로 고정한다. 면 수가 많아야 드러나는 규칙(사거리, 확률표)을 검사할 때 쓴다.
static func use_grown_dice() -> void:
	if _starting_dice.is_empty():
		_starting_base_hit_points = CombatUnitDefinitions.ally_base_hit_points
		for kind: CombatUnit.Kind in CombatUnitDefinitions.ALLY_DEFINITIONS:
			_starting_dice[kind] = CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["abilities"]
			_starting_armor_classes[kind] = CombatUnitDefinitions.ALLY_DEFINITIONS[kind].get("base_armor_class", 0)
	# 순서는 CombatUnit.Ability와 같다.
	CombatUnitDefinitions.ALLY_WARRIOR["abilities"] = [20, 8, 6, 4, 8, 12]
	CombatUnitDefinitions.ALLY_ARCHER["abilities"] = [6, 12, 20, 6, 4, 10]
	CombatUnitDefinitions.ALLY_MAGE["abilities"] = [4, 8, 10, 20, 8, 6]
	# 최대 HP를 기존 검사가 가정하는 전사 11, 궁수 9로 맞춘다(건강 면 수 - 1).
	CombatUnitDefinitions.ally_base_hit_points = -1
	# AC는 민첩 단계만으로 계산하던 기존 검사의 값에 맞춘다.
	for kind: CombatUnit.Kind in CombatUnitDefinitions.ALLY_DEFINITIONS:
		CombatUnitDefinitions.ALLY_DEFINITIONS[kind]["base_armor_class"] = 0
