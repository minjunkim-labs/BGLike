class_name CombatSkillGuide
extends RefCounted
## 스킬 설명 창(CombatSkillCard)에 넣을 내용: 소개 한 줄, 수치, 효과 모양, 경고, 용어 풀이.
## 규칙 문장은 CombatActionRules.EFFECTS·PASSIVE_EFFECTS에 있다. 수치는 여기 facts 한 곳에서 만들고 CombatActionRules.details도 이것을 쓴다.


## 설명 창의 수치 하나. 접었을 때는 value, 펼쳤을 때와 평문 설명은 full을 쓴다.
## value가 비어 있으면 펼쳤을 때만, full이 비어 있으면(brief) 접었을 때만 보인다.
class Fact extends RefCounted:
	## 그림 파일 이름(CombatSkillGuide.FACT_ICONS). 비어 있으면 그림 없이 쓴다.
	var icon: String
	var label: String
	var value: String
	var full: String

	func _init(fact_icon: String, fact_label: String, short_value: String, full_value: String = "") -> void:
		icon = fact_icon
		label = fact_label
		value = short_value
		full = short_value if full_value.is_empty() else full_value

	## 접었을 때만 보이는 요약. 펼치면 규칙 문장이 같은 내용을 말한다.
	static func brief(fact_icon: String, fact_label: String, short_value: String) -> Fact:
		var fact: Fact = Fact.new(fact_icon, fact_label, short_value)
		fact.full = ""
		return fact

	func text() -> String:
		return TranslationServer.tr("%s: %s") % [label, full]


## 효과가 닿는 칸. 원점은 시전자(caster가 참) 또는 겨눈 칸이다.
class Shape extends RefCounted:
	var cells: Array[Vector2i]
	var caster: bool
	## 이로운 효과면 참. 해로운 효과와 색이 다르다.
	var good: bool

	func _init(shape_cells: Array[Vector2i], from_caster: bool = false, is_good: bool = false) -> void:
		cells = shape_cells
		caster = from_caster
		good = is_good


## 판정이 아니라 효과의 크기를 정하는 능력치. 장막과 함성은 굴리고, 바위벽의 내구도와 요정의 HP는 면 수를, 모래갑옷과 개미지옥은 주사위의 단계를 쓴다.
const SIZE_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"holy_veil": CombatUnit.Ability.HEALTH, "battle_cry": CombatUnit.Ability.WILL, "rock_wall": CombatUnit.Ability.FINESSE,
	"stone_armor": CombatUnit.Ability.WILL, "antlion": CombatUnit.Ability.WILL,
	"stone_fairy": CombatUnit.Ability.FINESSE
}
## 수치 앞의 12 논리px 그림.
const FACT_ICONS: Dictionary[String, String] = {
	"range": "res://scenes/combat/art/icons/stats/range.png", "attack": "res://scenes/combat/art/icons/stats/attack.png",
	"damage": "res://scenes/combat/art/icons/stats/damage.png", "hp": "res://scenes/combat/art/icons/stats/hp.png",
	"ac": "res://scenes/combat/art/icons/stats/ac.png", "movement": "res://scenes/combat/art/icons/stats/movement.png",
	"time": "res://scenes/combat/art/icons/stats/time.png", "area": "res://scenes/combat/art/icons/stats/area.png",
	"save": "res://scenes/combat/art/dice/d20.png",
	"fallen": "res://scenes/combat/art/icons/statuses/fallen.png",
	"distracted": "res://scenes/combat/art/icons/statuses/distracted.png",
	"burn": "res://scenes/combat/art/icons/statuses/burn.png"
}
## 스킬마다 핵심 효과 한 줄. 수치만 보면 아는 기본 공격과 회복 물약에는 없다. 조건과 예외는 고정한 설명의 규칙(CombatActionRules.EFFECTS)에 둔다.
static var INTROS: Dictionary[String, String]:
	get:
		return _intros.value()
static var _intros: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"sweep": TranslationServer.tr("앞의 적을 모두 공격합니다."),
	"cross_slash": TranslationServer.tr("적 하나를 두 번 공격합니다."),
	"steel_charge": TranslationServer.tr("적을 1칸 밀치고 그 칸으로 전진합니다."),
	"holy_veil": TranslationServer.tr("피해를 흡수하는 방어막을 얻습니다."),
	"battle_cry": TranslationServer.tr("모든 아군의 명중을 높입니다."),
	"shove": TranslationServer.tr("대상을 1칸 밀칩니다."),
	"jump": TranslationServer.tr("빈 칸으로 점프합니다."),
	"opportunity": TranslationServer.tr("주변을 벗어나는 적을 공격합니다."),
	"counter": TranslationServer.tr("주변 적의 공격이 빗나가면 반격합니다."),
	"trick_arrow": TranslationServer.tr("주사위에 따라 물이나 화염 화살을 쏩니다."),
	"firework_arrow": TranslationServer.tr("폭발하는 화살로 3×3칸을 공격합니다."),
	"whistle": TranslationServer.tr("적의 명중과 내성을 불리하게 만듭니다."),
	"aegisal": TranslationServer.tr("다음 기본 공격의 피해를 높입니다."),
	"bow_bash": TranslationServer.tr("주변의 적을 공격하고 1칸 밀칩니다."),
	"oil_throw": TranslationServer.tr("밟으면 넘어지는 기름 장판을 깝니다."),
	"oil_bottle": TranslationServer.tr("밟으면 넘어지는 기름 장판을 깝니다."),
	"mana_potion": TranslationServer.tr("마법 슬롯 1칸을 회복합니다."),
	"poison_fog_bottle": TranslationServer.tr("독을 부여하는 안개를 깝니다."),
	"water_bottle": TranslationServer.tr("바닥을 물 칸으로 바꾸고 기름, 불, 화상을 지웁니다."),
	"stealth": TranslationServer.tr("적이 나를 대상으로 지정할 수 없습니다."),
	"reflex": TranslationServer.tr("명중한 공격을 피해 1칸 이동합니다."),
	"keystone": TranslationServer.tr("엄폐를 넘는 돌로 공격합니다."),
	"rock_wall": TranslationServer.tr("길과 시야를 막는 벽을 세웁니다. 이미 내 바위벽이 있는 칸에 쓰면 바위벽을 해제합니다."),
	"antlion": TranslationServer.tr("빠져나오기 힘든 모래 함정을 만듭니다."),
	"sandstorm": TranslationServer.tr("안에서 턴을 시작하면 피해를 주는 모래바람을 부릅니다."),
	"crust_wave": TranslationServer.tr("한 줄 3칸을 공격하고 2칸 밀칩니다."),
	"rock_sled": TranslationServer.tr("아군 1명을 빈 칸으로 옮깁니다."),
	"stone_armor": TranslationServer.tr("아군 1명의 AC를 올립니다."),
	"stone_fairy": TranslationServer.tr("함께 싸우는 돌멩이 요정을 소환합니다."),
	"vine_pull": TranslationServer.tr("2칸 떨어진 적을 모두 끌어옵니다."),
	"arrow_barrage": TranslationServer.tr("모은 애기살을 적 하나에게 쏩니다."),
	"phalanx": TranslationServer.tr("인접한 아군이 있으면 둘 다 AC가 오릅니다."),
	"brawn": TranslationServer.tr("기회 공격으로 적의 이동을 막습니다."),
	"moving_shot": TranslationServer.tr("원거리 공격 뒤 주변 빈 칸으로 이동합니다."),
	"two_wells": TranslationServer.tr("집중을 2개까지 유지합니다.")
})
## 적 스킬이 하는 일 한 줄. 공격은 이름과 수치로 충분하다.
static var ENEMY_EFFECTS: Dictionary[String, String]:
	get:
		return _enemy_effects.value()
static var _enemy_effects: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"second_wind": TranslationServer.tr("HP를 회복합니다."),
	"disengage": TranslationServer.tr("기회 공격을 받지 않고 물러난 뒤 공격합니다."),
	"spawn": TranslationServer.tr("인접한 빈 칸에 새끼 거미 1마리를 소환합니다."),
	"pull": TranslationServer.tr("아군 1명을 주변 칸이나 낭떠러지로 끌어옵니다."),
	"spin": TranslationServer.tr("자신을 둘러싼 3×3칸의 아군을 모두 공격합니다."),
	"fog": TranslationServer.tr("3×3칸에 독안개를 깝니다.")
})
## 적 스킬을 쓰는 조건과 대상(`조건: 결과`). 그 적이 늘 따르는 규칙(CombatEnemyAi)이고 이번 턴의 행동 예고가 아니다.
## 하는 일은 ENEMY_EFFECTS가, 수치는 facts가 말하므로 되풀이하지 않는다.
static var ENEMY_RULES: Dictionary[String, String]:
	get:
		return _enemy_rules.value()
static var _enemy_rules: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"attack": TranslationServer.tr("대상: 닿는 아군 중 HP가 가장 낮은 쪽\n없으면: 가까운 아군에게 이동 후, 닿으면 공격"),
	"second_wind": TranslationServer.tr("조건: HP 절반 이하\n순서: 공격보다 먼저"),
	"disengage": TranslationServer.tr("조건: 주변에 아군이 있음"),
	"spawn": TranslationServer.tr("조건: 매 턴 공격 대신\n빈 칸이 없거나 새끼 거미가 %d마리면: 공격") % CombatActionRules.MAX_SPIDERLINGS,
	"pull": TranslationServer.tr("순서: 공격보다 먼저\n대상: 사거리 안에서 가장 먼 아군\n없으면: 이동 후, 닿으면 사용\n쓴 다음 턴: 사용 불가\n낭떠러지로 끌리면: 낙사"),
	"spin": TranslationServer.tr("조건: 그 칸에 아군 2명 이상\n맞는 대상: 높이 ±1"),
	"fog": TranslationServer.tr("조건: 이 유닛이 깐 독안개가 2곳 미만\n대상: 가까운 아군, 독안개 밖부터\n멀면: 이동 후, 닿으면 사용\n내성굴림: 깔릴 때, 들어갈 때, 안에서 턴을 시작할 때")
})
## 아군이나 자신까지 휘말리는 스킬의 경고. 짧은 설명에도 보인다.
static var WARNINGS: Dictionary[String, String]:
	get:
		return _warnings.value()
static var _warnings: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"antlion": TranslationServer.tr("아군도 걸립니다."),
	"poison_fog_bottle": TranslationServer.tr("아군도 걸립니다."),
	"sandstorm": TranslationServer.tr("아군도 맞습니다."),
	"firework_arrow": TranslationServer.tr("아군과 자신도 맞습니다."),
	"crust_wave": TranslationServer.tr("아군도 맞고 밀립니다.")
})
## 규칙 표에서 그림과 색으로 구분하는 속성.
const WATER_COLOR: Color = Color("5cc8ff")
const FIRE_COLOR: Color = Color("ffb454")
static var ELEMENTS: Dictionary[String, Color]:
	get:
		return _elements.value()
static var _elements: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, Color]:
	return {TranslationServer.tr("물"): WATER_COLOR, TranslationServer.tr("화염"): FIRE_COLOR})
## 펼친 설명에서 밑줄을 긋고 아래에 풀이를 붙이는 용어. 앞 용어의 풀이에 나온 뒤 용어도 풀이한다.
static var TERMS: Dictionary[String, String]:
	get:
		return _terms.value()
static var _terms: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	TranslationServer.tr("집중"): TranslationServer.tr("유지하는 동안 이동 불가. 두 우물이 없거나 2개를 유지하면 행동도 불가. 기절하면 종료, 피해를 받아도 유지"),
	TranslationServer.tr("산만함"): TranslationServer.tr("명중굴림과 내성굴림 불리"),
	TranslationServer.tr("곡사"): TranslationServer.tr("엄폐와 막힌 길을 넘어감"),
	TranslationServer.tr("가려진"): TranslationServer.tr("지형, 오브젝트, 적이 사이에 있음"),
	TranslationServer.tr("불리"): TranslationServer.tr("두 번 굴려 낮은 값 적용"),
	TranslationServer.tr("주변"): TranslationServer.tr("대각선을 포함한 8칸, 높이 ±1. 양쪽 벽 모서리에 막히면 닿지 않음"),
	TranslationServer.tr("인접"): TranslationServer.tr("대각선을 뺀 4칸"),
	TranslationServer.tr("화상"): TranslationServer.tr("턴 시작 시 중첩마다 피해 1d%d, %d턴 지속. 물에 들어가면 해제") % [CombatActionRules.BURN_SIDES, CombatActionRules.BURN_TURNS],
	"AC": TranslationServer.tr("명중굴림이 이 값 이상이면 명중"),
	TranslationServer.tr("내성굴림"): TranslationServer.tr("대상이 피하려고 굴림")
})


## 집중으로 유지하는 스킬을 고르기 전에 대가를 알린다. 짧은 설명에 보이고, 펼친 설명은 `집중`의 용어 풀이가 말한다.
## 전투에서 다른 집중을 유지하는 중이면 행동도 막힌다는 것과 더 쓰는 마법 슬롯을 알린다. 이긴 뒤의 정비에는 전투의 집중이 남아 있을 수 있어 보지 않는다.
static func concentration_warning(actor: CombatUnit, skill: String, in_battle: bool = true) -> String:
	var second: bool = in_battle and actor.concentrations().any(func(held: String) -> bool: return held != skill)
	var warning: String = (TranslationServer.tr("집중: 유지하는 동안 이동 불가") if CombatActionRules.belongs_to(actor, "two_wells") and not second
		else TranslationServer.tr("집중: 유지하는 동안 이동, 행동 불가"))
	if in_battle and CombatActionRules.second_concentration_slots(actor, skill) > 0:
		warning += "\n" + TranslationServer.tr("두 번째 집중: 마법 슬롯 1")
	return warning


## 강화한 값을 수치나 규칙 줄이 이미 보이는 스킬. 규칙에 같은 말을 되풀이하지 않는다.
const UPGRADES_IN_FACTS: Array[String] = ["sweep", "phalanx", "battle_cry",
	"aegisal", "firework_arrow", "bow_bash", "trick_arrow", "whistle", "stealth", "oil_throw", "reflex",
	"rock_wall", "crust_wave", "stone_fairy", "stone_armor", "antlion", "sandstorm"]


## 핵심 효과 한 줄. 없는 동작은 빈 글이다. 강화로 효과가 달라진 스킬은 달라진 효과를 적는다.
static func intro(skill: String, actor: CombatUnit = null) -> String:
	if actor != null and actor.has_upgrade(skill):
		match skill:
			"sweep":
				return TranslationServer.tr("주변의 적을 모두 공격합니다.")
			"trick_arrow":
				return TranslationServer.tr("화염 화살을 쏩니다.")
			"bow_bash":
				return TranslationServer.tr("주변의 적을 공격하고 2칸 밀칩니다.")
	return INTROS.get(skill, "")


## 핵심 효과와 규칙을 이은 평문. 설명 창 없이 읽는 글이 쓴다.
static func summary(actor: CombatUnit, skill: String) -> String:
	var lines: PackedStringArray = rules(actor, skill)
	if not intro(skill, actor).is_empty():
		lines.insert(0, intro(skill, actor))
	return plain("\n".join(lines))


## 펼친 설명의 규칙 문장. 한 줄이 규칙 하나다. 강화한 스킬은 강화 효과를, 절대성공이 나올 수 있으면 그 보너스를 덧붙인다.
static func rules(actor: CombatUnit, skill: String, growth: bool = true) -> PackedStringArray:
	var text: String = CombatActionRules.PASSIVE_EFFECTS.get(skill, "")
	if skill not in CombatActionRules.PASSIVES:
		text = CombatActionRules.effect(actor, skill)
	var lines: PackedStringArray = text.split("\n", false)
	# 강화하면 없어지는 대가다.
	if skill == "two_wells" and (actor == null or not growth or not actor.has_upgrade(skill)):
		lines.append(TranslationServer.tr("두 번째 집중: 마법 슬롯 1"))
	if actor == null or not growth:
		return lines
	var tree: CombatSkillTree = actor.growth.tree()
	if tree != null and actor.has_upgrade(skill) and skill not in UPGRADES_IN_FACTS:
		lines.append(TranslationServer.tr("강화: %s") % tree.upgrade_text(skill, actor))
	var bonus: String = CombatActionRules.absolute_bonus_text(actor, skill)
	# 돌멩이 요정은 마법사가 아니라 요정의 고정 주사위로 명중을 굴려, 절대성공면이 늘 있다.
	if not bonus.is_empty() and (skill == "stone_fairy"
			or actor.get_absolute_faces(SIZE_ABILITIES.get(skill, CombatActionRules.hit_ability(actor, skill))) > 0):
		lines.append(TranslationServer.tr("절대성공: %s") % bonus)
	return lines


## 적이 쓰는 동작. 유닛 정보 칸이 이 순서로 보인다. 아군이면 비어 있다.
static func enemy_skills(unit: CombatUnit) -> Array[String]:
	var skills: Array[String] = []
	if not unit.is_ally:
		skills.assign(CombatUnitDefinitions.for_unit(unit.kind, false)["actions"])
	return skills


## 화면에 적는 적 스킬 이름. 독안개는 아군 화면에 나올 일이 없어 NAMES에 없다.
static func enemy_skill_name(skill: String) -> String:
	return TranslationServer.tr("독안개") if skill == "fog" else CombatActionRules.NAMES[skill]


## 적 스킬의 호버 설명. 올리면 이름, 하는 일, 수치, 남은 횟수가, F를 누르면 언제 누구에게 쓰는지가 보인다.
static func enemy_tip(unit: CombatUnit, skill: String) -> String:
	var lines: Array[String] = [enemy_skill_name(skill)]
	if ENEMY_EFFECTS.has(skill):
		lines.append(ENEMY_EFFECTS[skill])
	for line: String in CombatActionRules.details(unit, skill).split("\n", false):
		# 자신에게 쓰는 스킬의 거리는 하는 일에 이미 들어 있다.
		if not line.ends_with(TranslationServer.tr("자신")):
			lines.append(line)
	if skill in CombatActionRules.USES_PER_ACT:
		lines.append(TranslationServer.tr("전투마다 %d회 · %d회 남음") % [CombatActionRules.full_uses(unit.growth, skill), CombatActionRules.uses_left(unit, skill)])
	return HoverTooltip.layered("\n".join(lines), ENEMY_RULES[skill])


## 능력치 칸의 설명. 올리면 주사위 이름, 나오는 눈, 가장 큰 쓰임 하나가, F를 누르면 나머지 쓰임과 절대실패가 보인다.
static func ability_tip(unit: CombatUnit, ability: CombatUnit.Ability) -> String:
	var sides: int = unit.get_ability_sides(ability)
	var uses: PackedStringArray = ability_uses(unit, ability)
	return HoverTooltip.layered("%s\n%s\n%s" % [CombatUnit.ability_text(unit, ability),
		TranslationServer.tr("주사위: %d~%d") % [CombatChecks.step(sides), CombatChecks.highest_value(sides)], uses[0]],
		"\n".join(uses.slice(1) + (PackedStringArray() if unit.get_absolute_faces(ability) == 0 else PackedStringArray([
			TranslationServer.tr("절대성공(%d면 중 %d면): 명중·내성 성공") % [sides, unit.get_absolute_faces(ability)]]))
			+ PackedStringArray([TranslationServer.tr("절대실패(%d면 중 1면): 명중·내성 실패") % sides])))


## 유닛이 능력치를 쓰는 곳. 한 줄이 `쓰임: 무엇`이다. 지금 가진 동작과 장비, 이 유닛이 받을 수 있는 내성굴림만 적는다.
static func ability_uses(unit: CombatUnit, ability: CombatUnit.Ability) -> PackedStringArray:
	var lines: PackedStringArray = []
	var basics: PackedStringArray = []
	if ability == CombatUnit.Ability.AGILITY:
		if not unit.has_fixed_stats():
			basics.append("AC")
		if unit.initiative_roll != 0:
			basics.append(TranslationServer.tr("차례 순서"))
	elif ability == CombatUnit.Ability.HEALTH and not unit.has_fixed_stats():
		basics.append(TranslationServer.tr("최대 HP"))
		if CombatActionRules.belongs_to(unit, "potion"):
			basics.append(CombatActionRules.name_of("potion"))
	if not basics.is_empty():
		lines.append(TranslationServer.tr("수치: %s") % ", ".join(basics))
	if ability == unit.get_attack_ability():
		lines.append(TranslationServer.tr("공격: 명중") if unit.is_summon() else TranslationServer.tr("공격: 명중과 피해"))
	var skills: PackedStringArray = []
	for action: String in CombatActionRules.NAMES:
		if CombatActionRules.belongs_to(unit, action) and _uses_ability(action, ability):
			skills.append(CombatActionRules.name_of(action, unit))
	if ability == CombatUnit.Ability.HEALTH:
		# 괴력의 사내는 기회 공격을 건강으로 굴리고, 팔랑크스의 AC는 건강 주사위를 따라간다.
		if CombatActionRules.belongs_to(unit, "brawn"):
			skills.append(CombatActionRules.name_of("opportunity"))
		if CombatActionRules.belongs_to(unit, "phalanx"):
			skills.append(CombatActionRules.name_of("phalanx", unit))
	if ability == CombatUnit.Ability.INTELLIGENCE and CombatLoot.is_obsidian_robe(unit.armor):
		skills.append(CombatLoot.new().name_of(unit.armor))
	if not skills.is_empty():
		lines.append(TranslationServer.tr("스킬: %s") % ", ".join(skills))
	var saves: PackedStringArray = _saves_with(unit, ability)
	if not saves.is_empty():
		lines.append(TranslationServer.tr("내성: %s") % ", ".join(saves))
	for action: String in CombatActionRules.AIM_ABILITIES:
		if CombatActionRules.AIM_ABILITIES[action] == ability and CombatActionRules.belongs_to(unit, action):
			lines.append(TranslationServer.tr("거리: %s") % CombatActionRules.name_of(action, unit))
	if lines.is_empty():
		lines.append(TranslationServer.tr("이 유닛은 쓰지 않음"))
	return lines


## 이 능력치를 굴리는 기본 공격과 트리의 스킬. 배우지 않은 스킬도 넣는다. 기본 공격과 같은 능력치로 명중을 굴리는 스킬도 함께 센다.
static func growth_uses(unit: CombatUnit, ability: CombatUnit.Ability) -> Array[String]:
	var found: Array[String] = []
	var attacks: bool = ability == unit.get_attack_ability()
	if attacks:
		found.append(CombatActionRules.basic_attack(unit))
	for skill: String in unit.growth.tree().skills:
		if unit.growth.is_ready(skill) and (_uses_ability(skill, ability) or attacks and _rolls_attack_ability(unit, skill)):
			found.append(skill)
	return found


# 명중이나 피해를 기본 공격의 능력치로 굴리는 스킬.
static func _rolls_attack_ability(unit: CombatUnit, skill: String) -> bool:
	return (skill not in SIZE_ABILITIES and skill not in CombatActionRules.CAST_ABILITIES and skill not in CombatActionRules.HIT_ABILITIES
		and facts(unit, skill).any(func(fact: Fact) -> bool: return fact.icon in ["attack", "damage"]))


# 공격 능력치를 그대로 쓰는 동작은 `공격` 줄에 들어 있어, 능력치를 따로 정한 동작만 센다.
static func _uses_ability(action: String, ability: CombatUnit.Ability) -> bool:
	return (CombatActionRules.CAST_ABILITIES.get(action, -1) == ability or CombatActionRules.DAMAGE_ABILITIES.get(action, -1) == ability
		or CombatActionRules.HIT_ABILITIES.get(action, -1) == ability or SIZE_ABILITIES.get(action, -1) == ability)


# 상대편이 거는 효과와 편을 가리지 않는 바닥만 적는다. 보스의 면역은 CombatGrounds·CombatProps와 같다.
static func _saves_with(unit: CombatUnit, ability: CombatUnit.Ability) -> PackedStringArray:
	var found: PackedStringArray = []
	for action: String in CombatActionRules.SAVE_ABILITIES:
		# 폭죽 화살과 지각 해일은 아군도 맞는다. 독안개는 아래의 독에 함께 적는다.
		var threatens: bool = action in ["firework_arrow", "crust_wave"] or (action in CombatActionRules.MONSTER_ONLY) == unit.is_ally
		var moves: bool = action in ["shove", "pull", "vine_pull", "crust_wave"]
		if (CombatActionRules.SAVE_ABILITIES[action] == ability and threatens and action != "fog"
				and not (moves and unit.is_push_immune())):
			found.append(CombatActionRules.NAMES[action])
	match ability:
		CombatUnit.Ability.STRENGTH:
			# 마법사는 자기 개미지옥에 붙잡히지 않는다.
			if not CombatActionRules.belongs_to(unit, "antlion"):
				found.append(CombatActionRules.NAMES["antlion"])
		CombatUnit.Ability.AGILITY:
			if not unit.is_boss():
				found.append(TranslationServer.tr("바위 충돌"))
		CombatUnit.Ability.FINESSE:
			if not unit.is_slip_immune():
				found.append(TranslationServer.tr("기름 장판"))
		CombatUnit.Ability.HEALTH:
			if not unit.is_poison_immune():
				found.append(TranslationServer.tr("독"))
	return found


## 설명 창 없이 읽는 평문. 표의 행은 머리글을 붙여 푼다.
static func plain(text: String) -> String:
	var lines: PackedStringArray = []
	var heading: PackedStringArray = []
	for line: String in text.split("\n"):
		if CombatSkillCard.TABLE_MARK not in line:
			lines.append(line)
			continue
		var cells: PackedStringArray = line.split(CombatSkillCard.TABLE_MARK)
		if heading.is_empty():
			heading = cells
			continue
		var parts: PackedStringArray = []
		for index: int in range(cells.size()):
			if cells[index] != "-":
				parts.append("%s %s" % [heading[index], cells[index]])
		lines.append(" · ".join(parts))
	return "\n".join(lines)


## 글에 나온 용어. TERMS 순서이고, 풀이에 나온 용어도 잇는다.
static func terms_in(text: String) -> Array[String]:
	var found: Array[String] = []
	for term: String in TERMS:
		if term_pattern(term).search(text) != null:
			found.append(term)
			text += "\n" + TERMS[term]
	return found


## 글에서 용어를 찾는 정규식. 영어 용어는 문장 안에서 소문자로 쓰므로 대소문자를 가리지 않는다.
## AC는 다른 낱말(attack) 속에서 찾지 않게 앞뒤 글자를 본다.
static func term_pattern(term: String) -> RegEx:
	return RegEx.create_from_string("(?<![A-Za-z])%s(?![A-Za-z])" % term if term == "AC" else "(?i)" + term)


## 효과가 한 칸보다 넓거나 주변 8칸에 닿는 스킬의 모양. 없으면 null이다. 강화한 휩쓸기는 주변 8칸이다.
static func shape(skill: String, actor: CombatUnit = null) -> Shape:
	match skill:
		"sweep":
			if actor != null and actor.has_upgrade(skill):
				return Shape.new(CombatGrid.surrounding_cells(Vector2i.ZERO), true)
			# 정면 반달: 앞 세 칸과 양옆 두 칸(CombatGrid.sweep_cells).
			var half: Array[Vector2i] = _block(1, 1, -1, 1)
			half.append_array([Vector2i.UP, Vector2i.DOWN])
			return Shape.new(half, true)
		"whistle":
			# 띠는 맵 끝까지 이어지지만 앞 세 칸만 그린다(CombatGrid.band_cells).
			return Shape.new(_block(1, 3, -1, 1), true)
		"crust_wave":
			return Shape.new(_block(1, CombatActionRules.CRUST_WAVE_LENGTH, 0, 0), true)
		"antlion", "sandstorm", "firework_arrow", "oil_throw", "oil_bottle", "poison_fog_bottle", "water_bottle":
			return Shape.new(_block(-1, 1, -1, 1))
		"cross_slash", "counter", "opportunity":
			return Shape.new(CombatGrid.surrounding_cells(Vector2i.ZERO), true)
		"phalanx":
			return Shape.new([Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN], true, true)
	return null


static func _block(from_x: int, to_x: int, from_y: int, to_y: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x: int in range(from_x, to_x + 1):
		for y: int in range(from_y, to_y + 1):
			cells.append(Vector2i(x, y))
	return cells


## 스킬의 수치. 현재 장비의 명중·피해 보정을 반영한다. 비용과 횟수는 넣지 않는다(CombatActionRules.cost_text·act_uses_text).
## 회전회오리는 units 가운데 살아 있는 반대편 유닛마다 내성 성공률을 더한다.
static func facts(actor: CombatUnit, skill: String, units: Array[CombatUnit] = []) -> Array[Fact]:
	var found: Array[Fact] = []
	if skill in CombatActionRules.PASSIVES:
		return _passive_facts(actor, skill)
	var range_line: Fact = range_fact(actor, skill)
	if range_line != null:
		found.append(range_line)
	var damage: String = CombatActionRules.damage_value(actor, skill)
	match skill:
		"attack", "opportunity":
			found.append_array([_hit(actor, skill), _damage(_halved_damage(actor, skill), _halved_damage(actor, skill, TranslationServer.tr("(올림)")))
				if CombatActionRules.is_halved(actor, skill) else _damage(damage)])
		"cross_slash":
			found.append_array([_hit(actor, skill, TranslationServer.tr("%s, 1번 굴림")), _damage(TranslationServer.tr("%s × 2회") % damage)])
		"steel_charge", "bow_bash":
			found.append_array([_hit(actor, skill), _damage(damage)])
		"arrow_barrage":
			found.append_array([_hit(actor, skill, TranslationServer.tr("발마다 %s")), _damage(damage)])
		"sweep":
			found.append_array([_hit(actor, skill, TranslationServer.tr("%s, 1번 굴림")), _damage(_halved_damage(actor, skill), _halved_damage(actor, skill, TranslationServer.tr("(올림)")))])
		"keystone":
			found.append_array([_hit(actor, skill), _damage(_halved_damage(actor, skill), _halved_damage(actor, skill, TranslationServer.tr("(올림)")))])
		"counter":
			found.append_array([Fact.new("attack", TranslationServer.tr("판정"), TranslationServer.tr("반드시 명중")),
				_damage(CombatActionRules.counter_damage_text(actor))])
		"trick_arrow":
			var cry: int = actor.get_battle_cry_damage()
			found.append_array([_hit(actor, skill), _damage("d%d" % CombatActionRules.TRICK_ARROW_SIDES + ("" if cry == 0 else " %+d" % cry),
				TranslationServer.tr("d%d, 명중하면 나온 수만큼") % CombatActionRules.TRICK_ARROW_SIDES + ("" if cry == 0 else " %+d" % cry))])
		"firework_arrow":
			found.append_array([_save(actor, skill, TranslationServer.tr("성공하면 피해 절반")),
				_damage(CombatActionRules.firework_damage_text(actor))])
		"whistle":
			var distraction: String = TranslationServer.tr("산만함 %d턴") % CombatActionRules.DISTRACTION_TURNS
			found.append_array([_save(actor, skill),
				Fact.new("distracted", TranslationServer.tr("효과"), distraction, TranslationServer.tr("실패하면 %s, 피해 없음") % distraction)])
		"spin":
			found.append_array([_damage(damage), _save(actor, skill, TranslationServer.tr("성공하면 피해 절반"))])
			var chances: Array[String] = []
			for unit: CombatUnit in units:
				if unit.hit_points > 0 and unit.is_ally != actor.is_ally:
					chances.append(CombatActionRules.save_chance_text(actor, unit, skill))
			if not chances.is_empty():
				found.append(Fact.new("", TranslationServer.tr("내성 성공률"), "", " · ".join(chances)))
		"fog":
			found.append(_save(actor, skill, TranslationServer.tr("실패하면 독 1중첩")))
		"shove", "pull", "vine_pull":
			found.append(_save(actor, skill))
		"aegisal":
			found.append(Fact.new("damage", TranslationServer.tr("애기살"),
				TranslationServer.tr("+%d발 (지금 %d발)") % [CombatActionRules.aegisal_shots(actor), actor.aegisal_left]))
		"holy_veil":
			found.append_array([Fact.new("ac", TranslationServer.tr("방어막"), CombatUnit.ability_text(actor, CombatUnit.Ability.HEALTH)),
				_turns(CombatActionRules.SHIELD_TURNS)])
		"battle_cry":
			found.append_array([Fact.new("attack", TranslationServer.tr("명중 보너스"), CombatUnit.ability_text(actor, CombatUnit.Ability.WILL)),
				_turns(CombatActionRules.BATTLE_CRY_TURNS)])
			if actor.has_upgrade(skill):
				found.insert(found.size() - 1, Fact.new("damage", TranslationServer.tr("피해 보너스"),
					"+%d" % CombatChecks.step(actor.get_ability_sides(CombatUnit.Ability.WILL))))
		"second_wind":
			found.append(Fact.new("hp", TranslationServer.tr("회복"), "1d10+1"))
		"potion":
			found.append(Fact.new("hp", TranslationServer.tr("회복"), str(CombatActionRules.potion_heal(actor)),
				TranslationServer.tr("%d (건강 주사위의 면 수 + %d)") % [CombatActionRules.potion_heal(actor), CombatActionRules.POTION_HEAL_BONUS]))
		"jump":
			found.append(Fact.new("area", TranslationServer.tr("오르기"), TranslationServer.tr("높이 2까지")))
		"stealth":
			found.append(Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("다음 내 턴까지"), TranslationServer.tr("다음 내 턴 시작까지")))
		"oil_throw", "oil_bottle":
			found.append_array([Fact.new("fallen", TranslationServer.tr("저항"), TranslationServer.tr("대상의 %s") % (TranslationServer.tr("솜씨 %d 이상") % CombatGrounds.SLIP_DC),
				TranslationServer.tr("솜씨 %d 이상, 실패하면 넘어짐") % CombatGrounds.SLIP_DC), _turns(CombatGrounds.TURNS)])
		"poison_fog_bottle":
			var resisted: String = TranslationServer.tr("대상의 %s") % (TranslationServer.tr("건강 %d 이상") % CombatActionRules.BOTTLE_FOG_DC)
			found.append_array([Fact.new("save", TranslationServer.tr("저항"), resisted, resisted + ", " + TranslationServer.tr("실패하면 독 1중첩")),
				_turns(CombatGrounds.TURNS)])
		"water_bottle":
			found.append_array([_summary("attack", TranslationServer.tr("명중굴림 불리")), _turns(CombatGrounds.TURNS)])
		"rock_wall":
			found.append_array([Fact.new("hp", TranslationServer.tr("내구도"), str(CombatProps.wall_durability(actor)),
				TranslationServer.tr("%d (솜씨 주사위의 면 수)") % CombatProps.wall_durability(actor)), Fact.new("area", TranslationServer.tr("높이"), "2")])
		"antlion":
			found.append_array([_summary("fallen", TranslationServer.tr("명중굴림 불리 · 이동력 절반")),
				Fact.new("save", TranslationServer.tr("탈출"), TranslationServer.tr("힘 %d 이상") % CombatActionRules.antlion_dc(actor.get_ability_sides(CombatUnit.Ability.WILL))),
				_concentration(skill)])
		"sandstorm":
			found.append_array([_damage(_halved_damage(actor, skill), _halved_damage(actor, skill, TranslationServer.tr("(올림)"))), _concentration(skill)])
		"crust_wave":
			found.append_array([_damage(damage), _save(actor, skill, TranslationServer.tr("실패하면 기절"))])
		"rock_sled":
			found.append(Fact.new("movement", TranslationServer.tr("이동"),
				TranslationServer.tr("걸어서 %d칸 안") % CombatActionRules.ROCK_SLED_DISTANCE,
				TranslationServer.tr("걸어서 %d칸 안의 빈 칸") % CombatActionRules.ROCK_SLED_DISTANCE))
		"stone_armor":
			found.append_array([Fact.new("ac", TranslationServer.tr("효과"), "AC +%d" % CombatActionRules.stone_armor_bonus(actor),
				TranslationServer.tr("AC +%d (의지 d4·d6 +1, d8·d10 +2, d12·d20 +3)") % CombatActionRules.stone_armor_bonus(actor)),
				Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("대상이 이동할 때까지"))])
		"stone_fairy":
			var definition: Dictionary = CombatUnitDefinitions.STONE_FAIRY
			var body: String = "HP %d · AC %d" % [actor.get_ability_sides(CombatUnit.Ability.FINESSE), definition["armor_class"]]
			var damage_text: String = CombatUnit.ability_text(actor, CombatUnit.Ability.INTELLIGENCE)
			found.append_array([Fact.new("hp", TranslationServer.tr("소환수"), body,
					TranslationServer.tr("%s · 이동력 %d (HP는 솜씨 주사위의 면 수)") % [body, definition["movement"]]),
				Fact.new("attack", TranslationServer.tr("명중"), "%s d%d" % [CombatUnit.ability_name(CombatUnit.Ability.STRENGTH),
					definition["abilities"][CombatUnit.Ability.STRENGTH]]),
				_damage(TranslationServer.tr("%s 절반%s") % [damage_text, ""], TranslationServer.tr("%s 절반%s") % [damage_text, TranslationServer.tr("(올림)")])])
	# 퍼붓기는 남은 발수가 아니라 이번에 쏠 발수를 보인다.
	var shots: int = mini(actor.aegisal_left, CombatActionRules.barrage_cap(actor)) if skill == "arrow_barrage" else actor.aegisal_left
	if skill in ["attack", "arrow_barrage"] and shots > 0:
		found.append(Fact.new("damage", TranslationServer.tr("애기살"), TranslationServer.tr("%d발") % shots,
			TranslationServer.tr("%d발, 피해 굴림 2번 중 높은 값") % shots))
	return found


## 사거리(또는 대상) 수치. CombatActionRules의 range_kind·range_bounds·target_mode에서 만든다. 사거리가 없는 동작은 null이다.
static func range_fact(actor: CombatUnit, skill: String) -> Fact:
	var bounds: Vector2i = CombatActionRules.range_bounds(actor, skill)
	var cells: String = TranslationServer.tr("%d~%d칸") % [bounds.x, bounds.y]
	match skill:
		"sweep":
			return _range(TranslationServer.tr("주변 8칸") if actor.has_upgrade(skill) else TranslationServer.tr("정면 반달 5칸"))
		"whistle":
			return _range(TranslationServer.tr("한 방향 세 줄"), TranslationServer.tr("한 방향 세 줄, 맵 끝까지"))
		"crust_wave":
			return _range(TranslationServer.tr("한 줄 %d칸") % CombatActionRules.CRUST_WAVE_LENGTH,
				TranslationServer.tr("상하좌우 한 줄 %d칸, 높이 ±1") % CombatActionRules.CRUST_WAVE_LENGTH)
		"jump":
			return _range(TranslationServer.tr("%d~%d칸") % [1, 2], TranslationServer.tr("%d~%d칸의 빈 바닥") % [1, 2])
		"battle_cry":
			return Fact.new("range", TranslationServer.tr("대상"), "", TranslationServer.tr("모든 아군"))
		"vine_pull":
			return _range(TranslationServer.tr_n("%d칸", "%d칸", 2) % 2, TranslationServer.tr("%d칸(주변의 적 제외)") % 2)
		"rock_wall":
			return _range(cells, TranslationServer.tr("%s, 높이 ±1") % cells)
		"rock_sled":
			return Fact.new("range", TranslationServer.tr("대상"), TranslationServer.tr("아군 1명"), TranslationServer.tr("아군 1명(본인 포함), 거리 제한 없음"))
		"stone_armor":
			var allies: String = TranslationServer.tr("아군 %s") % cells
			return _range(allies, TranslationServer.tr("%s(본인 포함), 높이 ±1") % allies)
		"stone_fairy":
			return _range(cells, TranslationServer.tr("%s의 빈 칸, 높이 ±1") % cells)
		"antlion", "sandstorm":
			return _range(cells, TranslationServer.tr("%s 곡사, 범위 3×3") % cells)
		"oil_throw", "oil_bottle", "poison_fog_bottle", "water_bottle":
			return _range(cells, TranslationServer.tr("%s, 범위 3×3") % cells)
		"trick_arrow":
			return _range(cells)
		"firework_arrow":
			return _range(cells, TranslationServer.tr("%s, 범위 3×3") % cells)
	match CombatActionRules.range_kind(skill):
		CombatActionRules.RangeKind.WEAPON, CombatActionRules.RangeKind.ADJACENT:
			return _range(TranslationServer.tr("주변 1칸") if bounds.y == 1 else cells)
		CombatActionRules.RangeKind.FIXED:
			return _range(cells)
		CombatActionRules.RangeKind.AIM:
			if bounds.x == 0 and CombatActionRules.AIM_RADII.get(skill, 0) == 1:
				return _range(cells, TranslationServer.tr("%s 곡사, 범위 3×3") % cells)
			return _range(cells, TranslationServer.tr("%s 곡사") % cells)
	if CombatActionRules.target_mode(skill) == CombatActionRules.TargetMode.SELF or skill == "reflex":
		return _range("", TranslationServer.tr("자신"))
	return null


static func _passive_facts(actor: CombatUnit, skill: String) -> Array[Fact]:
	match skill:
		"phalanx":
			var bonus: int = CombatActionRules.phalanx_value(actor)
			return [Fact.new("ac", TranslationServer.tr("효과"), TranslationServer.tr("AC·내성굴림 +%d") % bonus if actor.has_upgrade(skill) else "AC +%d" % bonus),
				_range("", TranslationServer.tr("인접 1칸"))]
	return []


static func _range(value: String, full: String = "") -> Fact:
	return Fact.new("range", TranslationServer.tr("사거리"), value, full)


## 명중굴림. 명중 가산은 있을 때만 적는다. 펼치면 detail(%s 자리에 굴림이 들어간다)로 적는다.
static func _hit(actor: CombatUnit, skill: String, detail: String = "%s") -> Fact:
	var ability: String = CombatUnit.ability_text(actor, CombatActionRules.hit_ability(actor, skill))
	var bonus: int = actor.get_hit_bonus()
	var roll: String = ability if bonus == 0 else "%s %+d" % [ability, bonus]
	return Fact.new("attack", TranslationServer.tr("명중"), roll, detail % roll)


static func _damage(value: String, full: String = "") -> Fact:
	return Fact.new("damage", TranslationServer.tr("피해"), value, full)


static func _halved_damage(actor: CombatUnit, skill: String, rounding: String = "") -> String:
	var bonus: int = CombatActionRules.damage_bonus(actor, skill)
	return TranslationServer.tr("%s 절반%s") % [CombatUnit.ability_text(CombatActionRules.damage_roller(actor), CombatActionRules.damage_ability(actor, skill)),
		rounding + ("" if bonus == 0 else " %+d" % bonus)]


## 대상의 내성굴림. 펼치면 성공했을 때의 결과를 덧붙인다.
static func _save(actor: CombatUnit, skill: String, on_success: String = "") -> Fact:
	var short_text: String = TranslationServer.tr("%s %d 이상") % [CombatUnit.ability_name(CombatActionRules.SAVE_ABILITIES[skill]), CombatActionRules.save_dc(actor, skill)]
	return Fact.new("save", TranslationServer.tr("저항"), TranslationServer.tr("대상의 %s") % short_text,
		TranslationServer.tr("대상의 %s") % short_text + ("" if on_success.is_empty() else ", " + on_success))


static func _summary(icon: String, value: String) -> Fact:
	return Fact.brief(icon, TranslationServer.tr("효과"), value)


static func _turns(turns: int) -> Fact:
	return Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr_n("%d턴", "%d턴", turns) % turns)


static func _concentration(skill: String) -> Fact:
	return Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("집중 %d턴") % CombatActionRules.CONCENTRATION_TURNS[skill])
