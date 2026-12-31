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
## 판정에 쓴 능력치(CombatUnit.Ability). 지정하지 않으면 -1이며 아이콘을 그리지 않는다(#795).
var ability: int = -1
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


func includes(unit: CombatUnit) -> bool:
	return roller == unit or members.any(func(member: CombatDiceRoll) -> bool: return member.roller == unit)


## 명중굴림. 면 열거 결과에 절대성공·절대실패가 담긴다.
static func hit(roller: CombatUnit, sides: int, result: CombatChecks.RollResult,
		bonus: int, armor_class: int, roll_ability: int = -1) -> CombatDiceRoll:
	return _create(Category.HIT, roller, sides, result, bonus, TranslationServer.tr("AC"), armor_class, roll_ability)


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
	if is_group():
		return goal
	match result.mode:
		CombatChecks.RollMode.ADVANTAGE:
			return goal + " · " + TranslationServer.tr("높은 눈")
		CombatChecks.RollMode.DISADVANTAGE:
			return goal + " · " + TranslationServer.tr("낮은 눈")
	return goal
