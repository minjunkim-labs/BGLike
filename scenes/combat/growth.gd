class_name CombatGrowth
extends RefCounted
## 아군 한 명이 한 런 동안 자란 만큼: 올린 주사위와 절대성공면, 배운 스킬과 강화, 아직 쓰지 않은 강화와 포인트(능력치 기획서 6-2, 6-3).
## 시작 주사위와 기본 스킬은 CombatUnitDefinitions에 있고 여기에는 더한 것만 둔다. 되돌리기는 없다.

## 패시브와 기본 스킬을 포함해 가질 수 있는 스킬 수.
const SKILL_LIMIT: int = 6
## d20에 둘 수 있는 절대성공면 수. d12는 하나까지다.
const ABSOLUTE_LIMIT: int = 3
const LARGEST_DIE: int = 20
## 절대성공면을 고를 수 있는 가장 작은 주사위.
const ABSOLUTE_DIE: int = 12

## 스킬을 배우거나 강화하지 못하는 까닭.
enum Blocker {
	NONE,
	## 아직 만들지 않은 스킬이나 강화.
	COMING,
	## 바로 위 스킬을 먼저 배워야 함.
	PARENT,
	## 스킬이 SKILL_LIMIT개.
	FULL,
	## 남은 포인트가 없음.
	POINT,
	## 이미 배웠거나 강화함.
	DONE
}


## 주사위 강화 하나를 쓴 뒤의 주사위.
class DieChoice extends RefCounted:
	var sides: int
	var absolutes: int

	func _init(die_sides: int, absolute_count: int) -> void:
		sides = die_sides
		absolutes = absolute_count


static var _trees: Dictionary[CombatUnit.Kind, CombatSkillTree] = {
	CombatUnit.Kind.WARRIOR: WarriorSkillTree.new(),
	CombatUnit.Kind.ARCHER: ArcherSkillTree.new(),
	CombatUnit.Kind.MAGE: MageSkillTree.new(),
}

## 누구의 성장인지. CombatUnit.growth가 꺼낼 때마다 맞춘다.
var kind: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
var is_ally: bool = true
## 시작 주사위에서 올린 단계. 순서는 CombatUnit.Ability와 같다.
var die_steps: Array[int] = [0, 0, 0, 0, 0, 0]
## 능력치마다 절대성공이 되는 면의 수.
var absolute_faces: Dictionary[CombatUnit.Ability, int] = {}
## 기본 스킬 말고 배운 스킬(배운 순서)과 강화한 스킬.
var learned: Array[String] = []
var upgraded: Array[String] = []
## 아직 쓰지 않은 주사위 강화와 스킬 포인트. 다음 정비로 넘어간다.
var die_upgrades: int = 0
var skill_points: int = 0


## 직업의 스킬 트리. 트리가 없는 유닛은 null이다.
static func tree_of(unit_kind: CombatUnit.Kind) -> CombatSkillTree:
	return _trees.get(unit_kind)


func tree() -> CombatSkillTree:
	return tree_of(kind) if is_ally else null


func _definition() -> Dictionary:
	return CombatUnitDefinitions.for_unit(kind, is_ally)


## 스테이지를 깬 보상. 전투 불능이어도 똑같이 받는다.
func earn(stages: int = 1) -> void:
	die_upgrades += stages
	skill_points += stages


## 지금 능력치 주사위의 면 수.
func sides(ability: CombatUnit.Ability) -> int:
	var starting: int = int(_definition()["abilities"][ability])
	if die_steps[ability] == 0:
		return starting
	return CombatChecks.DIE_SIDES[CombatChecks.DIE_SIDES.find(starting) + die_steps[ability]]


func absolutes(ability: CombatUnit.Ability) -> int:
	return absolute_faces.get(ability, 0)


## 강화하면 될 수 있는 주사위. d12만 둘이고, 끝까지 키웠으면 비어 있다. 남은 강화가 있는지는 보지 않는다.
func die_choices(ability: CombatUnit.Ability) -> Array[DieChoice]:
	var now: int = sides(ability)
	var faces: int = absolutes(ability)
	var choices: Array[DieChoice] = []
	if now < LARGEST_DIE:
		choices.append(DieChoice.new(CombatChecks.DIE_SIDES[CombatChecks.DIE_SIDES.find(now) + 1], faces + 1 if now == ABSOLUTE_DIE else 0))
		if now == ABSOLUTE_DIE and faces == 0:
			choices.append(DieChoice.new(ABSOLUTE_DIE, 1))
	elif faces < ABSOLUTE_LIMIT:
		choices.append(DieChoice.new(LARGEST_DIE, faces + 1))
	return choices


func can_upgrade_die(ability: CombatUnit.Ability) -> bool:
	return die_upgrades > 0 and not die_choices(ability).is_empty()


## 강화 하나를 써서 die_choices()의 index번째 주사위로 바꾼다. 최대 HP를 맞추려면 CombatUnit.upgrade_die()를 부른다.
func upgrade_die(ability: CombatUnit.Ability, index: int = 0) -> bool:
	var choices: Array[DieChoice] = die_choices(ability)
	if die_upgrades <= 0 or index < 0 or index >= choices.size():
		return false
	if choices[index].sides != sides(ability):
		die_steps[ability] += 1
	if choices[index].absolutes > 0:
		absolute_faces[ability] = choices[index].absolutes
	die_upgrades -= 1
	return true


## 강화 하나를 쓴 뒤의 모습. 이 성장은 바꾸지 않는다.
func previewed(ability: CombatUnit.Ability, index: int) -> CombatGrowth:
	var copy: CombatGrowth = CombatGrowth.new()
	copy.kind = kind
	copy.is_ally = is_ally
	copy.die_steps = die_steps.duplicate()
	copy.absolute_faces = absolute_faces.duplicate()
	copy.die_upgrades = 1
	copy.upgrade_die(ability, index)
	return copy


func starting_skills() -> Array:
	return _definition().get("starting_skills", [])


## 이 직업 동작을 지금 쓸 수 있는지. 트리에 없는 동작(기본 공격, 두더지 발)은 배우지 않아도 가진다.
func knows(action: String) -> bool:
	var skill_tree: CombatSkillTree = tree()
	if skill_tree == null:
		return true
	var skill: String = skill_tree.companions.get(action, action)
	return skill not in skill_tree.skills or skill in starting_skills() or skill in learned


func is_upgraded(skill: String) -> bool:
	return skill in upgraded


## 트리에서 지금 가진 스킬 수.
func skill_count() -> int:
	return starting_skills().size() + learned.size()


## 만든 스킬인지. class_actions에 있으면 전투에서 동작한다.
func is_ready(skill: String) -> bool:
	return skill in _definition().get("class_actions", [])


## 먼저 배울 스킬. 없으면 빈 글이다. 아직 만들지 않은 스킬은 건너뛰고 그 위를 본다. 그러지 않으면 아래 스킬을 영영 못 배운다.
func missing_parent(skill: String) -> String:
	var parent: String = tree().parent_of(skill)
	while not parent.is_empty() and not is_ready(parent):
		parent = tree().parent_of(parent)
	return "" if parent.is_empty() or knows(parent) else parent


func learn_blocker(skill: String) -> Blocker:
	if knows(skill):
		return Blocker.DONE
	if not is_ready(skill):
		return Blocker.COMING
	if not missing_parent(skill).is_empty():
		return Blocker.PARENT
	if skill_count() >= SKILL_LIMIT:
		return Blocker.FULL
	return Blocker.POINT if skill_points <= 0 else Blocker.NONE


func upgrade_blocker(skill: String) -> Blocker:
	if is_upgraded(skill):
		return Blocker.DONE
	if skill not in tree().ready_upgrades:
		return Blocker.COMING
	if not knows(skill):
		return Blocker.PARENT
	return Blocker.POINT if skill_points <= 0 else Blocker.NONE


## 이 스킬에 지금 포인트를 쓸 수 있는지. 안 배웠으면 배우기, 배웠으면 강화다.
func can_spend_on(skill: String) -> bool:
	return (upgrade_blocker(skill) if knows(skill) else learn_blocker(skill)) == Blocker.NONE


func learn(skill: String) -> bool:
	if tree() == null or learn_blocker(skill) != Blocker.NONE:
		return false
	learned.append(skill)
	skill_points -= 1
	return true


func upgrade_skill(skill: String) -> bool:
	if tree() == null or upgrade_blocker(skill) != Blocker.NONE:
		return false
	upgraded.append(skill)
	skill_points -= 1
	return true


## 지금 쓸 곳이 있는 주사위 강화. 여섯 능력치를 모두 끝까지 키웠으면 0이다.
func usable_die_upgrades() -> int:
	return die_upgrades if CombatUnit.Ability.values().any(can_upgrade_die) else 0


## 지금 쓸 곳이 있는 스킬 포인트. 배우거나 강화할 것이 없으면 남아 있어도 0이라 화면이 재촉하지 않는다.
func usable_skill_points() -> int:
	return skill_points if tree() != null and tree().skills.any(can_spend_on) else 0


func save_state() -> Dictionary:
	return {"die_steps": die_steps.duplicate(), "absolutes": CombatUnit.Ability.values().map(absolutes),
		"learned": learned.duplicate(), "upgraded": upgraded.duplicate(),
		"die_upgrades": die_upgrades, "skill_points": skill_points}


## 저장한 성장을 되살린다. 규칙으로 만들 수 없는 값이거나, 깬 스테이지 수(earned)보다 많이 받았으면 null이다.
static func restore(data: Variant, unit_kind: CombatUnit.Kind, earned: int) -> CombatGrowth:
	if not (data is Dictionary and data.size() == 6 and _is_counts(data.get("die_steps")) and _is_counts(data.get("absolutes"))
			and data.get("learned") is Array and data.get("upgraded") is Array
			and _is_count(data.get("die_upgrades")) and _is_count(data.get("skill_points"))):
		return null
	var growth: CombatGrowth = CombatGrowth.new()
	growth.kind = unit_kind
	var spent: int = 0
	for ability: int in CombatUnit.Ability.values():
		var steps: int = data.die_steps[ability]
		var faces: int = data.absolutes[ability]
		if CombatChecks.DIE_SIDES.find(int(growth._definition()["abilities"][ability])) + steps >= CombatChecks.DIE_SIDES.size():
			return null
		growth.die_steps[ability] = steps
		var now: int = growth.sides(ability)
		# d12에서 d20이 될 때는 절대성공면도 하나 생긴다.
		var became_largest: bool = now == LARGEST_DIE and steps > 0
		if faces > (ABSOLUTE_LIMIT if now == LARGEST_DIE else 1 if now == ABSOLUTE_DIE else 0) or became_largest and faces == 0:
			return null
		if faces > 0:
			growth.absolute_faces[ability] = faces
		spent += steps + faces - int(became_largest)
	if spent + data.die_upgrades > earned or data.learned.size() + data.upgraded.size() + data.skill_points > earned:
		return null
	# 배운 순서대로 다시 배워 순서, 개수, 겹침을 한 번에 확인한다.
	growth.skill_points = data.learned.size() + data.upgraded.size()
	for skill: Variant in data.learned:
		if not (skill is String and growth.learn(skill)):
			return null
	for skill: Variant in data.upgraded:
		if not (skill is String and growth.upgrade_skill(skill)):
			return null
	growth.die_upgrades = data.die_upgrades
	growth.skill_points = data.skill_points
	return growth


## 더하다 넘치지 않도록 다른 저장 정수처럼 위도 막는다.
static func _is_count(value: Variant) -> bool:
	return value is int and value >= 0 and value <= CombatUnit.SAVED_INT_LIMIT


static func _is_counts(value: Variant) -> bool:
	return value is Array and value.size() == CombatUnit.Ability.size() and value.all(_is_count)
