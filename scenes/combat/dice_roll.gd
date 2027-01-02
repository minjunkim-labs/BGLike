class_name CombatDiceRoll
extends RefCounted
## 화면에 보일 굴림 하나. 규칙은 CombatChecks가 이미 확정했고 연출은 이 값을 보이기만 한다.

## 연출이 있는 굴림 종류. 다른 굴림(피해·회복·이니셔티브·무작위 선택)은 연출하지 않는다.
enum Category { HIT, SAVE }

var category: Category
var roller: CombatUnit
var sides: int
var result: CombatChecks.RollResult
var bonus: int
## 기준값의 이름과 값. 명중은 AC, 내성굴림(독 제거·회전회오리·만능팔)은 DC다.
var target_label: String
var target_value: int
## 대상마다 기준값이 다르면 그 가운데 가장 큰 값. target_value가 가장 작은 값이다. 모두 같거나 대상이 하나면 0이거나 같은 값이다.
var highest_target: int = 0
## 판정에 쓴 능력치(CombatUnit.Ability). 지정하지 않으면 -1이며 아이콘을 그리지 않는다(#795).
var ability: int = -1
## 굴림 하나를 여러 대상과 견주는 굴림(휩쓸기)이면 대상마다의 결과. 이때 result는 화면에 보일 주사위와 전체 결과를 담는다.
var shared: Array[CombatChecks.RollResult] = []
## 여러 명이 함께 하는 굴림이면 한 명씩의 굴림. 이때 roller와 result는 비어 있다. 혼자 하는 굴림이면 비어 있다.
var members: Array[CombatDiceRoll] = []


## 여러 명이 함께 하는 내성굴림(광역 동작). 한 창에 함께 보인다. 기준값과 능력치는 모두 같다. 아군 혼자면 여느 내성굴림처럼 머리 위에 보인다.
static func together(rolls: Array[CombatDiceRoll]) -> CombatDiceRoll:
	if rolls.size() == 1 and rolls[0].roller.is_ally:
		return rolls[0]
	var group: CombatDiceRoll = CombatDiceRoll.new()
	group.category = Category.SAVE
	group.members = rolls
	group.target_label = rolls[0].target_label
	group.target_value = rolls[0].target_value
	group.ability = rolls[0].ability
	return group


func is_group() -> bool:
	return not members.is_empty()


## 화면에 보일 굴림인지. 몬스터 혼자 하는 굴림은 보이지 않는다. 함께 하는 굴림은 누가 걸렸는지 한눈에 보이게 몬스터도 보인다.
func is_shown() -> bool:
	return is_group() or roller.is_ally


## 판정에 쓴 주사위인지.
func uses_die(index: int) -> bool:
	return index == result.selected if shared.is_empty() else shared.any(func(roll: CombatChecks.RollResult) -> bool: return roll.selected == index)


## 대상마다 다른 주사위를 쓰는지.
func is_split() -> bool:
	return uses_die(0) and uses_die(1)


## 주사위 하나의 결과. 함께 쓴 대상 가운데 하나라도 맞았으면 성공이다.
func die_result(index: int) -> CombatChecks.RollResult:
	var found: CombatChecks.RollResult = result
	for roll: CombatChecks.RollResult in shared:
		if roll.selected == index and (found == result or roll.success):
			found = roll
	return found


## 몇 명에게 맞았는지. 모두 같은 결과면 빈 글이다.
func partial_text() -> String:
	var hits: int = shared.filter(func(roll: CombatChecks.RollResult) -> bool: return roll.success).size()
	return "" if hits == 0 or hits == shared.size() else TranslationServer.tr("%d/%d 명중") % [hits, shared.size()]


func includes(unit: CombatUnit) -> bool:
	return roller == unit or members.any(func(member: CombatDiceRoll) -> bool: return member.roller == unit)


## 명중굴림. 면 열거 결과에 절대성공·절대실패가 담긴다.
static func hit(roller: CombatUnit, sides: int, result: CombatChecks.RollResult,
		bonus: int, armor_class: int, roll_ability: int = -1) -> CombatDiceRoll:
	return _create(Category.HIT, roller, sides, result, bonus, TranslationServer.tr("AC"), armor_class, roll_ability)


## 명중굴림 하나를 여러 대상의 AC와 견준다(휩쓸기). rolls와 armor_classes는 대상 순서다.
## 대상마다 유리·불리가 다르면 주사위 두 개를 저마다 쓰므로 둘 다 또렷이 보이고, 합계 식은 멈춰도 더할 값만 남긴다.
static func shared_hit(roller: CombatUnit, sides: int, rolls: Array[CombatChecks.RollResult], armor_classes: Array[int],
		roll_ability: int = -1) -> CombatDiceRoll:
	var shown: CombatChecks.RollResult = rolls[0]
	for roll: CombatChecks.RollResult in rolls:
		if roll.rolls.size() > shown.rolls.size():
			shown = roll
	var summary: CombatChecks.RollResult = CombatChecks.RollResult.new()
	summary.rolls = shown.rolls
	summary.faces = shown.faces
	summary.selected = rolls[0].selected
	summary.selected_roll = rolls[0].selected_roll
	summary.total = rolls[0].total
	summary.mode = rolls[0].mode if rolls.all(func(roll: CombatChecks.RollResult) -> bool: return roll.mode == rolls[0].mode) else CombatChecks.RollMode.NORMAL
	summary.success = rolls.any(func(roll: CombatChecks.RollResult) -> bool: return roll.success)
	for face: CombatChecks.Face in [CombatChecks.Face.ABSOLUTE_FAILURE, CombatChecks.Face.ABSOLUTE_SUCCESS]:
		if rolls.any(func(roll: CombatChecks.RollResult) -> bool: return roll.face == face) and (face == CombatChecks.Face.ABSOLUTE_SUCCESS or not summary.success):
			summary.face = face
	var roll: CombatDiceRoll = _create(Category.HIT, roller, sides, summary, summary.added(), TranslationServer.tr("AC"), armor_classes.min(), roll_ability)
	roll.shared = rolls
	roll.highest_target = armor_classes.max()
	return roll


## 기준값 이상이면 성공하는 내성굴림.
static func save(roller: CombatUnit, sides: int, result: CombatChecks.RollResult,
		bonus: int, target_label: String, target_value: int, roll_ability: int = -1) -> CombatDiceRoll:
	return _create(Category.SAVE, roller, sides, result, bonus, target_label, target_value, roll_ability)


static func _create(category: Category, roller: CombatUnit, sides: int, result: CombatChecks.RollResult,
		bonus: int, target_label: String, target_value: int, roll_ability: int = -1) -> CombatDiceRoll:
	var roll: CombatDiceRoll = CombatDiceRoll.new()
	roll.category = category
	roll.roller = roller
	roll.sides = sides
	roll.result = result
	roll.bonus = bonus
	roll.target_label = target_label
	roll.target_value = target_value
	roll.ability = roll_ability
	return roll


## 굴림이 넘어야 하는 값. 내성은 처음 보는 사람이 모르는 DC 대신 뜻을 적는다. 두 번 굴렸으면 어느 눈을 쓰는지 덧붙인다.
func goal_text() -> String:
	var goal: String = TranslationServer.tr("%d 이상") % target_value if category == Category.SAVE else "%s %d" % [target_label, target_value]
	if highest_target > target_value:
		goal += "~%d" % highest_target
	if is_group():
		return goal
	match result.mode:
		CombatChecks.RollMode.ADVANTAGE:
			return goal + " · " + TranslationServer.tr("높은 눈")
		CombatChecks.RollMode.DISADVANTAGE:
			return goal + " · " + TranslationServer.tr("낮은 눈")
	return goal
