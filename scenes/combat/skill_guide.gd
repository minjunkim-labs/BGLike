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


## 판정이 아니라 효과의 크기를 굴리는 능력치. CombatStatusClock과 CombatActions가 직접 굴린다.
const ROLLED_ABILITIES: Dictionary[String, CombatUnit.Ability] = {
	"holy_veil": CombatUnit.Ability.HEALTH, "battle_cry": CombatUnit.Ability.WILL, "trick_arrow": CombatUnit.Ability.INTELLIGENCE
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
## 스킬마다 짧은 설명의 첫 문장. 규칙과 수치는 적지 않는다.
static var INTROS: Dictionary[String, String]:
	get:
		return _intros.value()
static var _intros: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"attack": TranslationServer.tr("가까운 적을 검으로 벱니다."),
	"sweep": TranslationServer.tr("검을 크게 휘둘러 앞의 적을 모두 벱니다."),
	"cross_slash": TranslationServer.tr("한 적을 연달아 두 번 벱니다."),
	"steel_charge": TranslationServer.tr("들이받아 밀어내고 앞으로 나아갑니다."),
	"holy_veil": TranslationServer.tr("빛의 장막을 둘러 피해를 대신 받습니다."),
	"battle_cry": TranslationServer.tr("함성으로 모든 아군의 명중을 높입니다."),
	"shove": TranslationServer.tr("상대를 한 칸 밀어냅니다."),
	"jump": TranslationServer.tr("빈 바닥으로 뛰어오르거나 뛰어내립니다."),
	"opportunity": TranslationServer.tr("곁을 떠나는 적을 놓치지 않고 칩니다."),
	"counter": TranslationServer.tr("빗나간 적의 빈틈을 곧바로 되받아칩니다."),
	"trick_arrow": TranslationServer.tr("물일지 불일지, 쏴 봐야 아는 화살입니다."),
	"firework_arrow": TranslationServer.tr("터지는 화살로 넓은 곳을 휩씁니다."),
	"whistle": TranslationServer.tr("소리 나는 화살로 적의 정신을 흩트립니다."),
	"aegisal": TranslationServer.tr("짧은 화살로 다음 공격을 더 아프게 합니다."),
	"bow_bash": TranslationServer.tr("다가온 적을 활로 후려쳐 밀어냅니다."),
	"oil_throw": TranslationServer.tr("기름을 쏟아 미끄러운 바닥을 만듭니다."),
	"oil_bottle": TranslationServer.tr("기름을 쏟아 미끄러운 바닥을 만듭니다."),
	"stealth": TranslationServer.tr("몸을 숨겨 적의 눈에서 벗어납니다."),
	"reflex": TranslationServer.tr("맞기 직전에 옆 칸으로 몸을 뺍니다."),
	"keystone": TranslationServer.tr("쐐기돌을 높이 던져 엄폐 너머를 때립니다."),
	"rock_wall": TranslationServer.tr("땅을 밀어 올려 길과 시야를 막습니다."),
	"rock_wall_dismiss": TranslationServer.tr("세워 둔 벽을 무너뜨려 길을 엽니다."),
	"antlion": TranslationServer.tr("들어온 자를 붙잡는 모래 함정을 팝니다."),
	"rock_sled": TranslationServer.tr("발밑의 땅째로 아군을 실어 나릅니다."),
	"stone_armor": TranslationServer.tr("제자리를 지키는 아군을 돌로 감쌉니다."),
	"stone_fairy": TranslationServer.tr("땅속의 돌멩이 요정을 불러 함께 싸웁니다."),
	"potion": TranslationServer.tr("물약을 마셔 상처를 치료합니다."),
	"vine_pull": TranslationServer.tr("덩굴로 떨어진 적들을 곁으로 끌어옵니다."),
	"arrow_barrage": TranslationServer.tr("모아 둔 애기살을 한 적에게 쏟아붓습니다."),
	"phalanx": TranslationServer.tr("곁에 선 아군과 함께 서로를 지킵니다."),
	"brawn": TranslationServer.tr("달아나려는 적의 발을 힘으로 묶습니다."),
	"moving_shot": TranslationServer.tr("쏘고 나서 한 걸음 가볍게 물러납니다."),
	"mole_feet": TranslationServer.tr("모래와 기름에 발이 걸리지 않습니다.")
})
## 적 스킬의 규칙 줄(`조건: 결과`). 그 적이 늘 따르는 규칙(CombatEnemyAi)이고 이번 턴의 행동 예고가 아니다.
## 수치는 facts가 뒤에 붙인다.
static var ENEMY_RULES: Dictionary[String, String]:
	get:
		return _enemy_rules.value()
static var _enemy_rules: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"attack": TranslationServer.tr("대상: 닿는 아군 중 HP가 가장 낮은 쪽\n닿는 아군이 없으면: 가까운 아군에게 걸어가 닿으면 공격"),
	"second_wind": TranslationServer.tr("쓸 때: HP가 절반 이하이면 공격보다 먼저"),
	"disengage": TranslationServer.tr("쓸 때: 아군이 주변에 붙으면\n효과: 기회 공격을 받지 않고 물러난 뒤 쏨"),
	"spawn": TranslationServer.tr("쓸 때: 턴마다 공격 대신\n효과: 인접한 빈 칸에 새끼 거미 1마리\n빈 칸이 없거나 새끼 거미가 %d마리면: 공격함") % CombatActionRules.MAX_SPIDERLINGS,
	"pull": TranslationServer.tr("쓸 때: 공격보다 먼저\n대상: 사거리 안에서 가장 먼 아군\n사거리 안에 없으면: 걸어가서 닿으면 끌어옴\n효과: 옆으로 끌어옴\n끌려간 칸이 낭떠러지면: 낙사\n쓴 다음 턴: 쓸 수 없음"),
	"spin": TranslationServer.tr("쓸 때: 둘레 3×3칸, 높이 차 1 이하에 아군 2명 이상\n대상: 그 아군 모두"),
	"fog": TranslationServer.tr("쓸 때: 깔아 둔 독안개가 2곳보다 적으면\n대상: 가장 가까운 아군 쪽, 독안개 밖의 아군부터\n사거리 밖이면: 걸어가서 닿으면 깖\n깔릴 때·들어갈 때·안에서 턴을 시작할 때: 내성굴림")
})
## 적 스킬이 하는 일 한 줄. 공격은 이름과 수치로 충분하다.
static var ENEMY_EFFECTS: Dictionary[String, String]:
	get:
		return _enemy_effects.value()
static var _enemy_effects: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"second_wind": TranslationServer.tr("HP 절반 이하에서 회복"),
	"disengage": TranslationServer.tr("붙은 아군에게서 물러난 뒤 발사"),
	"spawn": TranslationServer.tr("인접한 빈 칸에 새끼 거미 1마리 소환"),
	"pull": TranslationServer.tr("가장 먼 아군을 끌어옴\n낭떠러지로 끌리면 낙사"),
	"spin": TranslationServer.tr("둘레 3×3칸의 아군 모두 공격"),
	"fog": TranslationServer.tr("3×3칸에 독안개 장판")
})
static var RANGED_ATTACK_INTRO: String:
	get:
		return TranslationServer.tr("멀리 있는 적에게 화살을 쏩니다.")
static var SUMMON_ATTACK_INTRO: String:
	get:
		return TranslationServer.tr("가까운 적을 온몸으로 들이받습니다.")
## 아군이나 자신까지 휘말리는 스킬의 경고. 짧은 설명에도 보인다.
static var WARNINGS: Dictionary[String, String]:
	get:
		return _warnings.value()
static var _warnings: LocalizedValue = LocalizedValue.new(func() -> Dictionary[String, String]:
	return {
	"antlion": TranslationServer.tr("아군도 걸립니다."),
	"firework_arrow": TranslationServer.tr("아군과 자신도 맞습니다.")
})
## 집중으로 유지하는 스킬을 고르기 전에 대가를 알린다. 짧은 설명에 보이고, 펼친 설명은 `집중`의 용어 풀이가 말한다.
static var CONCENTRATION_WARNING: String:
	get:
		return TranslationServer.tr("집중 중 행동 불가, 이동하면 끝납니다.")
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
	TranslationServer.tr("집중"): TranslationServer.tr("행동, 보조 행동, 반응 불가. 이동이나 기절로 끝남. 피해로는 안 끝남"),
	TranslationServer.tr("산만함"): TranslationServer.tr("명중과 내성이 불리"),
	TranslationServer.tr("곡사"): TranslationServer.tr("높이 던져 엄폐와 막힌 길을 넘김"),
	TranslationServer.tr("불리"): TranslationServer.tr("두 번 굴려 낮은 값을 씀"),
	TranslationServer.tr("주변"): TranslationServer.tr("옆 8칸, 높이 차 1까지. 양쪽 벽 모서리에 막히면 닿지 않음"),
	TranslationServer.tr("인접"): TranslationServer.tr("대각선을 뺀 옆 4칸"),
	TranslationServer.tr("화상"): TranslationServer.tr("자기 턴이 시작될 때 중첩마다 피해. 물에 들어가면 풀림"),
	"AC": TranslationServer.tr("공격이 이 값 이상이면 맞음"),
	TranslationServer.tr("내성굴림"): TranslationServer.tr("DC 이상이면 버팀")
})


## 짧은 설명의 소개 문장. 소개가 없는 동작(몬스터 전용)은 빈 글이다.
static func intro(actor: CombatUnit, skill: String) -> String:
	if skill == "attack":
		if actor.get_attack_range() > 1:
			return RANGED_ATTACK_INTRO
		if actor.is_summon():
			return SUMMON_ATTACK_INTRO
	return INTROS.get(skill, "")


## 펼친 설명의 규칙 문장. 한 줄이 규칙 하나다.
static func rules(actor: CombatUnit, skill: String) -> PackedStringArray:
	var text: String = CombatActionRules.PASSIVE_EFFECTS.get(skill, "")
	if skill not in CombatActionRules.PASSIVES:
		text = CombatActionRules.effect(actor, skill)
	return text.split("\n", false)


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
		lines.append(TranslationServer.tr("전투마다 %d회 · %d회 남음") % [CombatActionRules.USES_PER_ACT[skill], CombatActionRules.uses_left(unit, skill)])
	return HoverTooltip.layered("\n".join(lines), ENEMY_RULES[skill])


## 능력치 칸의 설명. 올리면 주사위 이름, 나오는 눈, 가장 큰 쓰임 하나가, F를 누르면 나머지 쓰임이 보인다.
static func ability_tip(unit: CombatUnit, ability: CombatUnit.Ability) -> String:
	var sides: int = unit.get_ability_sides(ability)
	var uses: PackedStringArray = ability_uses(unit, ability)
	return HoverTooltip.layered("%s\n%s\n%s" % [CombatUnit.ability_text(unit, ability),
		TranslationServer.tr("눈: ×(절대실패), %d~%d") % [CombatChecks.step(sides), CombatChecks.highest_value(sides)], uses[0]],
		"\n".join(uses.slice(1)))


## 유닛이 능력치를 쓰는 곳. 한 줄이 `쓰임: 무엇`이다. 지금 가진 동작과 장비, 이 유닛이 받을 수 있는 내성굴림만 적는다.
static func ability_uses(unit: CombatUnit, ability: CombatUnit.Ability) -> PackedStringArray:
	var lines: PackedStringArray = []
	var definition: Dictionary = CombatUnitDefinitions.for_unit(unit.kind, unit.is_ally)
	var basics: PackedStringArray = []
	if ability == CombatUnit.Ability.AGILITY:
		if not (unit.has_fixed_stats() and definition.has("armor_class")):
			basics.append("AC")
		if unit.initiative_roll != 0:
			basics.append(TranslationServer.tr("차례 순서"))
	elif ability == CombatUnit.Ability.HEALTH and not unit.has_fixed_stats():
		basics.append(TranslationServer.tr("최대 HP"))
	if not basics.is_empty():
		lines.append(TranslationServer.tr("기본: %s") % ", ".join(basics))
	if ability == unit.get_attack_ability():
		lines.append(TranslationServer.tr("공격: 명중과 피해"))
	var skills: PackedStringArray = []
	for action: String in CombatActionRules.NAMES:
		if CombatActionRules.belongs_to(unit, action) and _uses_ability(action, ability):
			skills.append(CombatActionRules.NAMES[action])
	if ability == CombatUnit.Ability.INTELLIGENCE and CombatLoot.is_obsidian_robe(unit.armor):
		skills.append(CombatLoot.new().name_of(unit.armor))
	if not skills.is_empty():
		lines.append(TranslationServer.tr("스킬: %s") % ", ".join(skills))
	var saves: PackedStringArray = _saves_with(unit, ability)
	if not saves.is_empty():
		lines.append(TranslationServer.tr("내성: %s") % ", ".join(saves))
	if ability == CombatUnit.Ability.STRENGTH and CombatActionRules.belongs_to(unit, "oil_bottle"):
		lines.append(TranslationServer.tr("거리: 기름병 던지기"))
	if lines.is_empty():
		lines.append(TranslationServer.tr("쓰는 곳 없음"))
	return lines


# 공격 능력치를 그대로 쓰는 동작은 `공격` 줄에 들어 있어, 능력치를 따로 정한 동작만 센다.
static func _uses_ability(action: String, ability: CombatUnit.Ability) -> bool:
	return (CombatActionRules.CAST_ABILITIES.get(action, -1) == ability or CombatActionRules.DAMAGE_ABILITIES.get(action, -1) == ability
		or CombatActionRules.HIT_ABILITIES.get(action, -1) == ability or ROLLED_ABILITIES.get(action, -1) == ability)


# 상대편이 거는 효과와 편을 가리지 않는 바닥만 적는다. 보스와 두더지 발의 면역은 CombatGrounds·CombatProps와 같다.
static func _saves_with(unit: CombatUnit, ability: CombatUnit.Ability) -> PackedStringArray:
	var found: PackedStringArray = []
	for action: String in CombatActionRules.SAVE_ABILITIES:
		# 폭죽 화살은 아군도 맞는다. 독안개는 아래의 독에 함께 적는다.
		var threatens: bool = action == "firework_arrow" or (action in CombatActionRules.MONSTER_ONLY) == unit.is_ally
		var moves: bool = action in ["shove", "pull", "vine_pull"]
		if (CombatActionRules.SAVE_ABILITIES[action] == ability and threatens and action != "fog"
				and not (moves and unit.is_push_immune())):
			found.append(CombatActionRules.NAMES[action])
	match ability:
		CombatUnit.Ability.STRENGTH:
			if not unit.has_mole_feet():
				found.append(CombatActionRules.NAMES["antlion"])
		CombatUnit.Ability.AGILITY:
			if not unit.is_boss():
				found.append(TranslationServer.tr("구르는 바위"))
		CombatUnit.Ability.FINESSE:
			if not unit.is_slip_immune():
				found.append(TranslationServer.tr("기름 바닥"))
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


## 효과가 한 칸보다 넓거나 주변 8칸에 닿는 스킬의 모양. 없으면 null이다.
static func shape(skill: String) -> Shape:
	match skill:
		"sweep":
			# 정면 반달: 앞 세 칸과 양옆 두 칸(CombatGrid.sweep_cells).
			var half: Array[Vector2i] = _block(1, 1, -1, 1)
			half.append_array([Vector2i.UP, Vector2i.DOWN])
			return Shape.new(half, true)
		"whistle":
			# 띠는 맵 끝까지 이어지지만 앞 세 칸만 그린다(CombatGrid.band_cells).
			return Shape.new(_block(1, 3, -1, 1), true)
		"oil_throw", "oil_bottle":
			return Shape.new(CombatGrounds.cross_cells(Vector2i.ZERO))
		"antlion", "firework_arrow":
			return Shape.new(_block(-1, 1, -1, 1))
		"cross_slash", "steel_charge", "bow_bash", "counter", "opportunity":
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
		return _passive_facts(skill)
	var range_line: Fact = range_fact(actor, skill)
	if range_line != null:
		found.append(range_line)
	var damage: String = CombatActionRules.damage_value(actor, skill)
	match skill:
		"attack", "opportunity":
			found.append_array([_hit(actor, skill), _damage(damage)])
		"cross_slash":
			found.append_array([_hit(actor, skill), _damage(TranslationServer.tr("%s × 2회") % damage)])
		"steel_charge", "bow_bash":
			found.append_array([_hit(actor, skill), _damage(damage),
				_summary("movement", TranslationServer.tr("1칸 밀침"))])
		"arrow_barrage":
			found.append_array([_hit(actor, skill, TranslationServer.tr("발마다 %s")), _damage(damage)])
		"sweep":
			found.append_array([_hit(actor, skill, TranslationServer.tr("대상마다 %s")), _damage(_halved_damage(actor, skill))])
		"keystone":
			found.append_array([_hit(actor, skill), _damage(_halved_damage(actor, skill))])
		"counter":
			found.append_array([Fact.new("attack", TranslationServer.tr("판정"), TranslationServer.tr("반드시 명중")),
				_damage(CombatActionRules.counter_damage_text(actor))])
		"trick_arrow":
			found.append_array([_hit(actor, skill),
				_damage(TranslationServer.tr("지능 d%d") % actor.get_ability_sides(CombatUnit.Ability.INTELLIGENCE),
					TranslationServer.tr("지능 d%d, 명중하면 나온 눈만큼") % actor.get_ability_sides(CombatUnit.Ability.INTELLIGENCE)),
				_summary("burn", TranslationServer.tr("물 또는 화염"))])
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
			found.append(_save(actor, skill, TranslationServer.tr("성공하면 버팀")))
		"aegisal":
			found.append(Fact.new("damage", TranslationServer.tr("애기살"),
				TranslationServer.tr("+%d발 (지금 %d발)") % [CombatActionRules.AEGISAL_SHOTS, actor.aegisal_left]))
		"holy_veil":
			found.append_array([Fact.new("ac", TranslationServer.tr("방어막"), CombatUnit.ability_text(actor, CombatUnit.Ability.HEALTH)),
				_turns(CombatActionRules.SHIELD_TURNS)])
		"battle_cry":
			found.append_array([Fact.new("attack", TranslationServer.tr("명중 보너스"), CombatUnit.ability_text(actor, CombatUnit.Ability.WILL)),
				_turns(CombatActionRules.BATTLE_CRY_TURNS)])
		"second_wind":
			found.append(Fact.new("hp", TranslationServer.tr("회복"), "1d10+1"))
		"potion":
			found.append(Fact.new("hp", TranslationServer.tr("회복"), "2d4+2"))
		"reflex":
			found.append(Fact.brief("movement", TranslationServer.tr("이동"), TranslationServer.tr("주변 빈 칸")))
		"stealth":
			found.append(Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("다음 내 턴까지"), TranslationServer.tr("다음 내 턴 시작까지")))
		"oil_throw", "oil_bottle":
			found.append_array([Fact.new("fallen", TranslationServer.tr("내성"), TranslationServer.tr("솜씨 DC %d") % CombatGrounds.SLIP_DC,
				TranslationServer.tr("솜씨 DC %d, 실패하면 넘어짐") % CombatGrounds.SLIP_DC), _turns(CombatGrounds.TURNS)])
		"rock_wall":
			found.append_array([Fact.new("hp", TranslationServer.tr("내구도"), "10"), Fact.new("area", TranslationServer.tr("높이"), "2")])
		"antlion":
			found.append_array([_summary("fallen", TranslationServer.tr("명중 불리 · 이동 절반")),
				Fact.new("save", TranslationServer.tr("탈출"), TranslationServer.tr("힘 DC %d") % CombatGrounds.ESCAPE_DC), _concentration()])
		"rock_sled":
			found.append(Fact.new("movement", TranslationServer.tr("이동"),
				TranslationServer.tr("걸어서 %d칸 안") % CombatActionRules.ROCK_SLED_DISTANCE,
				TranslationServer.tr("걸어서 %d칸 안의 빈 칸") % CombatActionRules.ROCK_SLED_DISTANCE))
		"stone_armor":
			found.append_array([Fact.new("ac", TranslationServer.tr("효과"), "AC +%d" % CombatActionRules.STONE_ARMOR_BONUS),
				Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("대상이 이동할 때까지"))])
		"stone_fairy":
			found.append_array([Fact.new("hp", TranslationServer.tr("소환수"), "HP 10 · AC 5", TranslationServer.tr("HP 10 · AC 5 · 이동력 3")),
				_damage(TranslationServer.tr("힘 d4"))])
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
			return _range(TranslationServer.tr("정면 반달 5칸"))
		"whistle":
			return _range(TranslationServer.tr("한 방향 세 줄"), TranslationServer.tr("아무 방향의 세 줄 띠, 맵 끝까지"))
		"jump":
			return _range(TranslationServer.tr("%d~%d칸") % [1, 2], TranslationServer.tr("%d~%d칸의 빈 바닥") % [1, 2])
		"battle_cry":
			return Fact.new("range", TranslationServer.tr("대상"), "", TranslationServer.tr("모든 아군"))
		"vine_pull":
			return _range(TranslationServer.tr_n("%d칸", "%d칸", 2) % 2, TranslationServer.tr("%d칸(주변의 적 제외)") % 2)
		"rock_wall":
			return _range(cells, TranslationServer.tr("%s, 높이 차 1 이하") % cells)
		"rock_wall_dismiss":
			return Fact.new("range", TranslationServer.tr("대상"), TranslationServer.tr("내 바위벽"), TranslationServer.tr("내 바위벽, 거리 제한 없음"))
		"rock_sled":
			return Fact.new("range", TranslationServer.tr("대상"), TranslationServer.tr("아군 1명"), TranslationServer.tr("아군 1명(본인 포함), 거리 제한 없음"))
		"stone_armor":
			var allies: String = TranslationServer.tr("아군 %s") % cells
			return _range(allies, TranslationServer.tr("%s(본인 포함), 높이 차 1 이하") % allies)
		"stone_fairy":
			return _range(cells, TranslationServer.tr("%s의 빈 땅, 높이 차 1 이하") % cells)
		"antlion":
			return _range(cells, TranslationServer.tr("%s 곡사, 범위 3×3") % cells)
		"oil_throw", "oil_bottle":
			return _range(cells, TranslationServer.tr("%s, 십자 5칸") % cells)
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


static func _passive_facts(skill: String) -> Array[Fact]:
	match skill:
		"phalanx":
			return [_summary("ac", "AC +1"), _range("", TranslationServer.tr("인접 1칸"))]
		"brawn":
			return [_summary("movement", TranslationServer.tr("이동력 0"))]
		"moving_shot":
			return [Fact.brief("movement", TranslationServer.tr("도약"), TranslationServer.tr_n("%d칸", "%d칸", 1) % 1)]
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


static func _halved_damage(actor: CombatUnit, skill: String) -> String:
	var bonus: int = CombatActionRules.damage_bonus(actor, skill)
	return TranslationServer.tr("%s ÷2 올림%s") % [CombatUnit.ability_text(actor, CombatActionRules.damage_ability(actor, skill)),
		"" if bonus == 0 else " %+d" % bonus]


## 대상의 내성굴림. 펼치면 성공했을 때의 결과를 덧붙인다.
static func _save(actor: CombatUnit, skill: String, on_success: String = "") -> Fact:
	var short_text: String = "%s DC %d" % [CombatUnit.ability_name(CombatActionRules.SAVE_ABILITIES[skill]), CombatActionRules.save_dc(actor, skill)]
	return Fact.new("save", TranslationServer.tr("내성"), short_text,
		TranslationServer.tr("대상의 %s") % short_text + ("" if on_success.is_empty() else ", " + on_success))


static func _summary(icon: String, value: String) -> Fact:
	return Fact.brief(icon, TranslationServer.tr("효과"), value)


static func _turns(turns: int) -> Fact:
	return Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("%d턴") % turns)


static func _concentration() -> Fact:
	return Fact.new("time", TranslationServer.tr("지속"), TranslationServer.tr("집중 최대 %d턴") % CombatActionRules.CONCENTRATION_TURNS)
