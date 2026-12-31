class_name CombatChecks
extends RefCounted
## 판정 규칙. 주사위 생성기는 호출자가 주어 결과를 재현할 수 있다.

## 능력치 주사위의 모양. 순서가 곧 단계다.
const DIE_SIDES: Array[int] = [4, 6, 8, 10, 12, 20]

enum RollMode { NORMAL, ADVANTAGE, DISADVANTAGE }
## 절대면(능력치 기획서 4-11). 숫자로는 절대성공이 가장 높은 숫자, 절대실패가 가장 낮은 숫자다.
enum Face { NORMAL, ABSOLUTE_SUCCESS, ABSOLUTE_FAILURE }

## 숫자가 없는 절대실패면을 화면과 로그에 적는 글자.
const FAILURE_MARK: String = "×"


class RollResult extends RefCounted:
	## 굴린 눈의 숫자 값과 그 면. 절대실패와 가장 낮은 일반면은 숫자가 같아 면을 함께 둔다.
	var rolls: Array[int] = []
	var faces: Array[int] = []
	## 고른 굴림의 차례.
	var selected: int = 0
	var selected_roll: int = 0
	var total: int = 0
	var success: bool = false
	var face: Face = Face.NORMAL
	var mode: RollMode = RollMode.NORMAL

	## 굴림 하나의 눈을 적는 글. 절대실패면에는 숫자가 없다.
	func roll_text(index: int) -> String:
		return FAILURE_MARK if faces[index] == 1 else str(rolls[index])

	func selected_text() -> String:
		return roll_text(selected)

	## 합계와 고른 눈의 차이. 장비의 능력치 가감, 굴림값 하한과 가산을 반영한 화면·로그의 "+n"이다.
	func added() -> int:
		return total - selected_roll


## 굴림 하나에 붙은 유리·불리 요인의 이름. 같은 요인은 한 번만 넣고, 수를 비교해 방식을 정한다 (능력치 기획서 4-7).
class RollFactors extends RefCounted:
	var advantages: PackedStringArray = []
	var disadvantages: PackedStringArray = []

	func add_advantage(factor: String) -> void:
		if factor not in advantages:
			advantages.append(factor)

	func add_disadvantage(factor: String) -> void:
		if factor not in disadvantages:
			disadvantages.append(factor)

	func mode() -> RollMode:
		return CombatChecks.roll_mode(advantages.size(), disadvantages.size())


class AttackPreview extends RefCounted:
	var valid_target: bool = false
	var in_range: bool = false
	var chance: float = 0.0
	var mode: RollMode = RollMode.NORMAL
	var reasons: PackedStringArray = []
	## 이유 문구(reasons)와 별개로 요인의 이름을 유리·불리로 나눠 가진다. 로그가 쓴다.
	var factors: RollFactors = RollFactors.new()
	var blocked_reason: String = ""
	## 사거리 안처럼 보이는데 닿지 않는 이유(벽 모서리). 비어 있으면 화면이 `사거리 밖`으로 안내한다.
	var range_reason: String = ""
	## 명중률의 까닭. 대상의 AC와, 유리·불리가 없을 때의 명중률이다. chance와의 차이가 유리·불리의 몫이다.
	var armor_class: int = 0
	var base_chance: float = 0.0
	## 플레이어가 base_chance를 셈할 수 있는 수. 눈에 장비의 가감과 명중 가산을 모두 더한 굴림의 범위(절대실패면은 숫자가 없어 뺀다)와 주사위의 면 수다.
	var lowest_roll: int = 0
	var highest_roll: int = 0
	var sides: int = 0
	## 절대성공면의 수. AC와 관계없이 맞는다.
	var absolute_faces: int = 0
	## 절대성공이면 더 얻는 것 한 줄. 없으면 빈 글이다.
	var absolute_bonus: String = ""

	## 공격할 수 없거나 닿지 않아 굴리지 못하는 상태.
	func is_blocked() -> bool:
		return not valid_target or not blocked_reason.is_empty() or not in_range


## 굴림 하나에 붙은 유리·불리 요인 수를 비교한다. 같으면 일반이다 (4-7).
static func roll_mode(advantage_count: int, disadvantage_count: int) -> RollMode:
	if advantage_count > disadvantage_count:
		return RollMode.ADVANTAGE
	if disadvantage_count > advantage_count:
		return RollMode.DISADVANTAGE
	return RollMode.NORMAL


## 주사위 단계(1~6). 가장 낮은 숫자가 단계와 같아, 주사위가 커지면 낮은 숫자도 오른다 (4-11).
static func step(sides: int) -> int:
	assert(sides in DIE_SIDES)
	return DIE_SIDES.find(sides) + 1


## 가장 높은 숫자. 절대실패면 하나를 뺀 나머지 면이 단계부터 1씩 커진다.
static func highest_value(sides: int) -> int:
	return step(sides) + sides - 2


## 굴린 면(1~n)의 숫자 값. 첫 면은 절대실패라 가장 낮은 숫자로 세고, 가장 높은 면부터 `absolutes`개는 절대성공이라 가장 높은 숫자로 센다.
## 절대실패와 가장 낮은 일반면은 숫자가 같으므로 종류는 값이 아니라 면으로 가린다(`face_kind`).
## 장비의 능력치 가감은 여기서 더하지 않는다. 호출자가 `modifier`로 넘긴다 (#322).
static func face_value(sides: int, face: int, absolutes: int = 0) -> int:
	return highest_value(sides) if face > sides - absolutes else step(sides) + maxi(0, face - 2)


## 굴린 면의 종류. 절대성공면은 강화로만 생기므로 `absolutes`를 넘기지 않은 주사위에는 없다.
static func face_kind(sides: int, face: int, absolutes: int = 0) -> Face:
	if face == 1:
		return Face.ABSOLUTE_FAILURE
	return Face.ABSOLUTE_SUCCESS if face > sides - absolutes else Face.NORMAL


## 면에 적힌 글. 절대실패면에는 숫자가 없어 ×로 적는다.
static func face_text(sides: int, face: int, absolutes: int = 0) -> String:
	return FAILURE_MARK if face == 1 else str(face_value(sides, face, absolutes))


## 면 값 평균의 반올림(.5는 올림). DC의 기반이다 (4-3). 주사위의 모양만 본다.
## 절대성공면은 반올림한 평균을 바꾸지 않아 세지 않는다.
static func standard_value(sides: int) -> int:
	var total: int = 0
	for face: int in range(1, sides + 1):
		total += face_value(sides, face)
	return (2 * total + sides) / (2 * sides)


## 명중굴림: 절대면 외에는 공격 능력치 굴림값 + 명중 가산 + 전투의 함성 효과가 AC 이상이면 명중. 방어자는 굴리지 않는다.
static func hit_roll(sides: int, bonus: int, armor_class: int, mode: RollMode, dice: CombatDice,
		modifier: int = 0, absolutes: int = 0) -> RollResult:
	return _roll_against(sides, bonus, armor_class, mode, dice, modifier, absolutes)


## 한 번의 명중굴림을 여러 대상의 AC와 견준다(휩쓸기). 결과는 대상 순서이고 armor_classes와 modes의 길이가 같다.
## 유리·불리한 대상이 하나라도 있으면 주사위를 두 개 굴려, 유리한 대상은 큰 면, 불리한 대상은 작은 면, 나머지는 첫 번째 면을 쓴다.
static func shared_hit_rolls(sides: int, bonus: int, armor_classes: Array[int], modes: Array[RollMode], dice: CombatDice,
		modifier: int = 0, absolutes: int = 0) -> Array[RollResult]:
	var faces: Array[int] = [dice.roll(sides)]
	if modes.any(func(mode: RollMode) -> bool: return mode != RollMode.NORMAL):
		faces.append(dice.roll(sides))
	var results: Array[RollResult] = []
	for index: int in range(armor_classes.size()):
		var thrown: Array[int] = faces if modes[index] != RollMode.NORMAL else ([faces[0]] as Array[int])
		var result: RollResult = _pick(sides, thrown, modes[index], absolutes)
		_settle(result, sides, bonus, armor_classes[index], modifier, absolutes)
		results.append(result)
	return results


## 내성굴림: 절대면 외에는 대상의 내성 능력치 굴림값 + 방어 가산이 DC 이상이면 성공. 시전자는 굴리지 않는다 (4-1).
static func saving_throw(sides: int, bonus: int, dc: int, mode: RollMode, dice: CombatDice,
		modifier: int = 0, absolutes: int = 0) -> RollResult:
	return _roll_against(sides, bonus, dc, mode, dice, modifier, absolutes)


## DC = max(1, max(1, 시전 능력치 표준값 + 장비의 해당 능력치 가감) + 명중 가산 + 스킬의 DC 보정).
## 대상의 내성 능력치와 무관하다 (4-3, 아이템 기획 폼 3장).
static func save_dc(sides: int, attack_bonus: int, dc_bonus: int = 0, modifier: int = 0) -> int:
	return maxi(1, maxi(1, standard_value(sides) + modifier) + attack_bonus + dc_bonus)


## 내성에 성공한 피해형 효과의 피해. 절반을 내림하고 최소 1이다 (4-1).
static func halve_damage(amount: int) -> int:
	return maxi(1, amount / 2)


## 면 열거로 구한 실제 명중률. 유리/불리는 두 면의 모든 조합을 센다.
static func hit_chance(sides: int, bonus: int, armor_class: int, mode: RollMode, modifier: int = 0,
		absolutes: int = 0) -> float:
	return _chance_against(sides, bonus, armor_class, mode, modifier, absolutes)


## 면 열거로 구한 실제 내성 성공률 (4-10).
static func save_chance(sides: int, bonus: int, dc: int, mode: RollMode, modifier: int = 0,
		absolutes: int = 0) -> float:
	return _chance_against(sides, bonus, dc, mode, modifier, absolutes)


## 명중굴림과 내성굴림 모두 절대면 외에는 합계가 기준값 이상이면 성공한다.
static func _roll_against(sides: int, bonus: int, target: int, mode: RollMode, dice: CombatDice,
		modifier: int, absolutes: int) -> RollResult:
	var result: RollResult = _roll_die(sides, mode, dice, absolutes)
	_settle(result, sides, bonus, target, modifier, absolutes)
	return result


## 고른 눈으로 합계와 성패를 정한다.
static func _settle(result: RollResult, sides: int, bonus: int, target: int, modifier: int, absolutes: int) -> void:
	result.total = maxi(1, result.selected_roll + modifier) + bonus
	result.face = face_kind(sides, result.faces[result.selected], absolutes)
	result.success = _hits(result.face, result.total, target)


static func _chance_against(sides: int, bonus: int, target: int, mode: RollMode, modifier: int,
		absolutes: int) -> float:
	assert(sides > 0)
	var hits: int = 0
	var second_faces: int = 1 if mode == RollMode.NORMAL else sides
	for first: int in range(1, sides + 1):
		for second: int in range(1, second_faces + 1):
			var face: int = first
			if mode != RollMode.NORMAL:
				face = maxi(first, second) if mode == RollMode.ADVANTAGE else mini(first, second)
			if _hits(face_kind(sides, face, absolutes), maxi(1, face_value(sides, face, absolutes) + modifier) + bonus, target):
				hits += 1
	return hits / float(sides * second_faces)


## 일반 피해 굴림값 = max(1, 새로 굴린 눈 + 장비의 피해 능력치 가감). 유리/불리는 적용하지 않는다 (4-9).
## 폭죽 화살은 modifier를 0으로 두고 호출자가 두 눈의 합에 장비 가감을 한 번 더한다.
static func damage_roll(sides: int, dice: CombatDice, modifier: int = 0, absolutes: int = 0) -> int:
	assert(sides > 0)
	return maxi(1, face_value(sides, dice.roll(sides), absolutes) + modifier)


static func _hits(face: Face, total: int, target: int) -> bool:
	if face != Face.NORMAL:
		return face == Face.ABSOLUTE_SUCCESS
	return total >= target


## 능력치 주사위로 눈을 고른다(유리/불리면 두 번 굴림). 합계 = max(1, 고른 눈 + 장비의 해당 능력치 가감) + 가산.
## 기준값 비교는 호출자가 한다. 절대면은 가감과 무관하게 눈 기준이다.
static func attack_roll(sides: int, bonus: int, mode: RollMode, dice: CombatDice, modifier: int = 0,
		absolutes: int = 0) -> RollResult:
	assert(sides > 0)
	var result: RollResult = _roll_die(sides, mode, dice, absolutes)
	result.total = maxi(1, result.selected_roll + modifier) + bonus
	return result


## 유리면 높은 면을, 불리면 낮은 면을 고른다. 숫자가 같으면 절대실패보다 일반면이, 일반면보다 절대성공면이 높다.
static func _roll_die(sides: int, mode: RollMode, dice: CombatDice, absolutes: int) -> RollResult:
	var faces: Array[int] = [dice.roll(sides)]
	if mode != RollMode.NORMAL:
		faces.append(dice.roll(sides))
	return _pick(sides, faces, mode, absolutes)


static func _pick(sides: int, faces: Array[int], mode: RollMode, absolutes: int) -> RollResult:
	var result: RollResult = RollResult.new()
	result.mode = mode
	for face: int in faces:
		result.faces.append(face)
		result.rolls.append(face_value(sides, face, absolutes))
	if mode != RollMode.NORMAL:
		result.selected = result.faces.find(result.faces.max() if mode == RollMode.ADVANTAGE else result.faces.min())
	result.selected_roll = result.rolls[result.selected]
	return result
