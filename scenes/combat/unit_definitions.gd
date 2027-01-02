class_name CombatUnitDefinitions
extends RefCounted
## 아군 직업과 몬스터의 고정 수치·특성·고유 동작 정의.

## 파티 인원. 직업이 늘어도 2인 체제다(#704).
const PARTY_SIZE: int = 2

## 정의의 art_id마다 화면에 보이는 이름과 소개. short_name이 없으면 name을 쓴다. 언어를 바꾸면 다시 번역하므로 정의와 따로 둔다.
static var _texts: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, Dictionary]:
	return {
	"warrior": {
		"name": TranslationServer.tr("아군 전사"),
		"short_name": TranslationServer.tr("전사"),
		"role": TranslationServer.tr("탱커"),
		"concept": TranslationServer.tr("정식 검술을 익힌 명예로운 귀족 지휘관"),
	},
	"archer": {
		"name": TranslationServer.tr("아군 궁수"),
		"short_name": TranslationServer.tr("궁수"),
		"role": TranslationServer.tr("딜러"),
		"concept": TranslationServer.tr("서툰 마법 화살을 쏘는 말괄량이 활잡이"),
	},
	"mage": {
		"name": TranslationServer.tr("아군 마법사"),
		"short_name": TranslationServer.tr("마법사"),
		"role": TranslationServer.tr("서포터"),
		"concept": TranslationServer.tr("지하 굴착 도시에서 쫓겨난 두더지 인간 측량사"),
	},
	"stone_fairy": {"name": TranslationServer.tr("돌멩이 요정")},
	"novice_barbarian": {"name": TranslationServer.tr("풋내기 야만인")},
	"novice_archer": {"name": TranslationServer.tr("풋내기 궁수")},
	"scrap_robot_1000": {"name": TranslationServer.tr("고철로봇-1000")},
	"scrap_robot_2000": {"name": TranslationServer.tr("고철로봇-2000")},
	"scrap_robot_3000": {"name": TranslationServer.tr("고철로봇-3000")},
	"spiderling": {"name": TranslationServer.tr("새끼 거미")},
	"mother_spider": {"name": TranslationServer.tr("엄마 거미")},
	"fog_spider": {"name": TranslationServer.tr("독안개 거미")},
})

## 아군 최대 HP 식의 기본값(능력치 기획서 4-9). 건강 주사위의 면 수에 더한다.
static var ally_base_hit_points: int = 14
## 아군의 abilities는 시작 주사위다(능력치 기획서 6-1). 순서는 CombatUnit.Ability와 같다. 올린 만큼은 CombatGrowth가 더한다.
static var ALLY_WARRIOR: Dictionary = {
	"abilities": [8, 4, 4, 4, 6, 8],
	## 직업의 기본 AC. 민첩이 가장 큰 궁수가 가장 단단하지 않게, 시작 AC를 전사 3, 궁수 2, 마법사 1로 맞춘다(능력치 기획서 4-3).
	"base_armor_class": 2,
	"art_id": "warrior",
	"attack_ability": CombatUnit.Ability.STRENGTH,
	"is_ranged": false,
	"direct_fire": false,
	"attack_range": 1,
	"movement": 3,
	"extra_reward": false,
	## 새 게임을 시작할 때 가진 스킬. 나머지는 정비에서 배운다(능력치 기획서 6-3). 순서와 강화는 skill_trees/의 직업별 파일에 있다.
	"starting_skills": ["sweep", "holy_veil"],
	"class_actions": [
		"sweep", "cross_slash", "steel_charge", "holy_veil", "battle_cry",
		"phalanx", "brawn", "counter"
	]
}
static var ALLY_ARCHER: Dictionary = {
	"abilities": [4, 8, 8, 4, 4, 6],
	"base_armor_class": -1,
	"art_id": "archer",
	"attack_ability": CombatUnit.Ability.FINESSE,
	"is_ranged": true,
	"direct_fire": true,
	## 화살이 떠나는 점. 오른쪽을 보는 attack/001 그림(64px)에서 두 화살의 촉이 겹치는 자리다.
	"arrow_point": Vector2(49, 25),
	"attack_range": 4,
	"movement": 4,
	"extra_reward": false,
	"starting_skills": ["aegisal", "firework_arrow"],
	"class_actions": [
		"aegisal", "bow_bash", "oil_throw", "trick_arrow",
		"firework_arrow", "reflex", "whistle", "stealth"
	]
}
## 마법사(docs/design/characters/mage.md). 기본 공격 쐐기돌은 공용 "attack"을 갖지 않고 칸을 겨누는 곡사다(basic_attack).
## attack_range는 쐐기돌의 최대 사거리와 같아 기회 공격(사거리 1 전용)을 못 쓰게 한다. lob_effect는 곡사 투사체 그림 폴더다.
static var ALLY_MAGE: Dictionary = {
	"abilities": [4, 4, 6, 8, 6, 6],
	"art_id": "mage",
	"attack_ability": CombatUnit.Ability.INTELLIGENCE,
	"is_ranged": true,
	"direct_fire": false,
	"attack_range": 3,
	"movement": 3,
	"extra_reward": false,
	"basic_attack": "keystone",
	"lob_effect": "keystone",
	## 쐐기돌이 떠나는 점. 오른쪽을 보는 그림(64px)에서 attack/002의 쐐기돌보다 조금 앞이다.
	"lob_point": Vector2(58, 8),
	"starting_skills": ["stone_armor", "rock_wall"],
	"class_actions": ["keystone", "rock_wall", "antlion", "sandstorm", "two_wells", "crust_wave", "stone_armor", "rock_sled", "stone_fairy"]
}
## 마법사가 부르는 소환수 돌멩이 요정(마법사 문서 「돌멩이 요정 (소환)」). 아군 편이지만 파티가 아니라서
## 몬스터처럼 고정 수치를 쓰고 장비와 무관하다. 동작은 이동과 근접 기본 공격(과 공용 기회 공격)이고, 공격이 절대성공이면 그 턴에 밀치기를 한 번 얻는다.
## 명중은 힘 d12(절대성공 1면) 고정이고, 최대 HP와 피해는 부른 마법사의 솜씨와 지능이 정한다(CombatUnit.summoner). max_hit_points는 마법사와
## 이어지기 전의 값이다. 힘 말고 다른 능력치는 기획이 정하지 않아 가장 작은 d4로 둔다(개발 결정, #955).
static var STONE_FAIRY: Dictionary = {
	"abilities": [12, 4, 4, 4, 4, 4], "defense_bonus": 0,
	"absolute_faces": {CombatUnit.Ability.STRENGTH: 1},
	"art_id": "stone_fairy",
	"max_hit_points": 6, "armor_class": 3,
	"attack_bonus": 0, "damage_bonus": 0, "attack_range": 1, "movement": 3,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"extra_reward": false,
	"actions": ["attack"]
}
static var NOVICE_BARBARIAN: Dictionary = {
	"abilities": [8, 6, 8, 4, 4, 4], "defense_bonus": 0,
	"art_id": "novice_barbarian",
	"max_hit_points": 20, "armor_class": 5,
	"movement": 4,
	"attack_bonus": 0, "damage_bonus": 1, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack", "second_wind"]
}
static var NOVICE_ARCHER: Dictionary = {
	"abilities": [4, 8, 8, 4, 4, 4], "defense_bonus": 0,
	"art_id": "novice_archer",
	"max_hit_points": 12, "armor_class": 5,
	"attack_bonus": 0, "damage_bonus": 0, "attack_range": 6,
	"attack_ability": CombatUnit.Ability.AGILITY, "is_ranged": true, "direct_fire": true,
	## 화살이 떠나는 점. 오른쪽을 보는 attack/000 그림(64px)에서 시위에 건 화살의 자리다.
	"arrow_point": Vector2(44, 22),
	"actions": ["attack", "disengage"]
}
static var SCRAP_ROBOT_1000: Dictionary = {
	"abilities": [10, 4, 8, 4, 12, 4], "defense_bonus": 3,
	"art_id": "scrap_robot_1000",
	"boss": true, "max_hit_points": 30, "armor_class": 5,
	"movement": 3,
	"attack_bonus": 0, "damage_bonus": 0, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack"]
}
static var SCRAP_ROBOT_2000: Dictionary = {
	"abilities": [12, 4, 8, 4, 12, 4], "defense_bonus": 4,
	"art_id": "scrap_robot_2000",
	"boss": true, "max_hit_points": 55, "armor_class": 6,
	"movement": 3,
	"attack_bonus": 1, "damage_bonus": 1, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack", "pull"]
}
static var SCRAP_ROBOT_3000: Dictionary = {
	"abilities": [12, 4, 8, 4, 12, 4], "defense_bonus": 5,
	"art_id": "scrap_robot_3000",
	"boss": true, "max_hit_points": 90, "armor_class": 7,
	"movement": 3,
	"attack_bonus": 2, "damage_bonus": 2, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack", "pull", "spin"]
}
static var SPIDERLING: Dictionary = {
	"abilities": [4, 4, 8, 4, 4, 4], "defense_bonus": 0,
	"art_id": "spiderling",
	"max_hit_points": 1, "poison_immune": true, "extra_reward": false,
	"movement": 5, "armor_class": 4,
	"attack_bonus": 3, "damage_bonus": 2, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack"]
}
static var MOTHER_SPIDER: Dictionary = {
	"abilities": [8, 6, 8, 4, 6, 8], "defense_bonus": 1,
	"art_id": "mother_spider",
	"max_hit_points": 24, "armor_class": 6, "poison_immune": true,
	"movement": 4,
	"attack_bonus": 1, "damage_bonus": 2, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack", "spawn"]
}
static var FOG_SPIDER: Dictionary = {
	"abilities": [6, 6, 8, 4, 4, 8], "defense_bonus": 0,
	"art_id": "fog_spider",
	"max_hit_points": 16, "armor_class": 5, "poison_immune": true,
	"movement": 4,
	"attack_bonus": 1, "damage_bonus": 2, "attack_range": 1,
	"attack_ability": CombatUnit.Ability.STRENGTH, "is_ranged": false, "direct_fire": false,
	"actions": ["attack", "fog"]
}

## 플레이 가능한 아군 직업. 이 순서가 직업 목록·파티의 고정 순서다. 새 직업은 여기에 더하면 선택 화면에 나온다(#704).
static var ALLY_DEFINITIONS: Dictionary[CombatUnit.Kind, Dictionary] = {
	CombatUnit.Kind.WARRIOR: ALLY_WARRIOR,
	CombatUnit.Kind.ARCHER: ALLY_ARCHER,
	CombatUnit.Kind.MAGE: ALLY_MAGE,
}
static var ENEMY_DEFINITIONS: Dictionary[CombatUnit.Kind, Dictionary] = {
	CombatUnit.Kind.WARRIOR: NOVICE_BARBARIAN,
	CombatUnit.Kind.ARCHER: NOVICE_ARCHER,
	CombatUnit.Kind.SPIDERLING: SPIDERLING,
	CombatUnit.Kind.MOTHER_SPIDER: MOTHER_SPIDER,
	CombatUnit.Kind.SCRAP_ROBOT_1000: SCRAP_ROBOT_1000,
	CombatUnit.Kind.SCRAP_ROBOT_2000: SCRAP_ROBOT_2000,
	CombatUnit.Kind.SCRAP_ROBOT_3000: SCRAP_ROBOT_3000,
	CombatUnit.Kind.FOG_SPIDER: FOG_SPIDER,
}


## 아군 소환수 정의. 파티 명단에는 들어가지 않는다.
static var SUMMON_DEFINITIONS: Dictionary[CombatUnit.Kind, Dictionary] = {
	CombatUnit.Kind.STONE_FAIRY: STONE_FAIRY,
}


## 아군 소환수 종류인지 돌려준다.
static func is_summon(kind: CombatUnit.Kind) -> bool:
	return SUMMON_DEFINITIONS.has(kind)


## 플레이 가능한 아군 직업인지 돌려준다.
static func is_playable_ally(kind: CombatUnit.Kind) -> bool:
	return ALLY_DEFINITIONS.has(kind)


## 플레이 가능한 아군 직업을 직업 목록 순서로 돌려준다.
static func playable_allies() -> Array[CombatUnit.Kind]:
	var kinds: Array[CombatUnit.Kind] = []
	kinds.assign(ALLY_DEFINITIONS.keys())
	return kinds


## 선택 화면을 거치지 않는 시작의 파티. 직업 목록의 앞 PARTY_SIZE명이다(전사+궁수).
static func default_party() -> Array[CombatUnit.Kind]:
	return playable_allies().slice(0, PARTY_SIZE)


## 파티 명단이 맞는지. 플레이 가능 직업 정확히 PARTY_SIZE명이 서로 다르고 직업 목록 순서다. 저장 값을 그대로 받는다.
static func is_valid_party(kinds: Variant) -> bool:
	# 배열 비교는 타입까지 같아야 참이라 실수·bool 값도 거른다.
	return kinds is Array and kinds.size() == PARTY_SIZE and kinds == playable_allies().filter(
		func(kind: CombatUnit.Kind) -> bool: return kind in kinds)


## 정의의 화면 문구. key는 name·short_name·role·concept이고, 없으면 빈 글이다.
static func text_of(definition: Dictionary, key: String) -> String:
	var texts: Dictionary = _texts.value()[definition["art_id"]]
	return texts.get(key, texts["name"] if key == "short_name" else "")


## 적 종류에 해당하는 몬스터 정의를 돌려준다.
static func for_kind(kind: CombatUnit.Kind) -> Dictionary:
	return ENEMY_DEFINITIONS.get(kind, NOVICE_BARBARIAN)


## 팀(is_ally)과 종류(kind)에 해당하는 유닛 정의를 돌려준다.
static func for_unit(kind: CombatUnit.Kind, is_ally: bool) -> Dictionary:
	if is_ally and is_playable_ally(kind):
		return ALLY_DEFINITIONS[kind]
	if is_ally and is_summon(kind):
		return SUMMON_DEFINITIONS[kind]
	return for_kind(kind)


## 아군 직업 고유 동작·패시브에 속하는지 돌려준다.
static func is_class_action(action: String) -> bool:
	for definition: Dictionary in ALLY_DEFINITIONS.values():
		if action in definition.get("class_actions", []):
			return true
	return false
