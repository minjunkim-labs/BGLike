class_name CombatChecks
extends RefCounted
## 판정 규칙. 주사위 생성기는 호출자가 주어 결과를 재현할 수 있다.

enum RollMode { NORMAL, ADVANTAGE, DISADVANTAGE }
## 절대면(능력치 기획서 4-11). 숫자로는 절대성공이 최댓값, 절대실패가 1이다.
enum Face { NORMAL, ABSOLUTE_SUCCESS, ABSOLUTE_FAILURE }


class RollResult extends RefCounted:
	var rolls: Array[int] = []
	var selected_roll: int = 0
	var total: int = 0
	var success: bool = false
	var face: Face = Face.NORMAL
	var mode: RollMode = RollMode.NORMAL

	## 합계와 고른 눈의 차이. 주사위 레벨, 장비의 능력치 가감, 굴림값 하한과 가산을 반영한 화면·로그의 "+n"이다.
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


## 굴림 하나에 붙은 유리·불리 요인 수를 비교한다. 같으면 일반이다 (4-7).
static func roll_mode(advantage_count: int, disadvantage_count: int) -> RollMode:
	if advantage_count > disadvantage_count:
		return RollMode.ADVANTAGE
	if disadvantage_count > advantage_count:
		return RollMode.DISADVANTAGE
	return RollMode.NORMAL


## 시작 상태의 절대성공면 수. d12 1개, d20 3개(시험용으로 최대치를 채움), 나머지는 없다.
static func absolute_success_faces(sides: int) -> int:
	return 3 if sides == 20 else (1 if sides == 12 else 0)


## 굴린 면(1~n)의 숫자 값. 가장 높은 일반면부터 절대성공면이 되어 최댓값으로 센다.
## `pawned`는 조개 수집 동아리에 맡긴 면이다(0이면 없음). 갚을 때까지 절대실패면과 같은 1이다 (골드와 거점 4-6).
## 주사위 레벨은 여기서 더하지 않는다. 호출자가 `modifier`(레벨 + 장비 가감)로 넘긴다 (#322, #477).
static func face_value(sides: int, face: int, pawned: int = 0) -> int:
	if face == pawned:
		return 1
	return sides if face > sides - absolute_success_faces(sides) else face


## 숫자 값의 면 종류. 절대성공면만 최댓값을, 절대실패면(첫 면과 맡긴 면)만 1을 가진다.
static func face_kind(sides: int, value: int) -> Face:
	if value == 1:
		return Face.ABSOLUTE_FAILURE
	if value == sides and absolute_success_faces(sides) > 0:
		return Face.ABSOLUTE_SUCCESS
	return Face.NORMAL


## 면 값 평균의 반올림(.5는 올림). AC·DC의 기반이다 (4-3). 주사위의 모양만 보며, 맡긴 면은 굴림이 아니므로 반영하지 않는다.
static func standard_value(sides: int) -> int:
	var total: int = 0
	for face: int in range(1, sides + 1):
		total += face_value(sides, face)
	return (2 * total + sides) / (2 * sides)


## 명중굴림: 절대면 외에는 공격 능력치 굴림값 + 명중 가산 + 전투의 함성 효과가 AC 이상이면 명중. 방어자는 굴리지 않는다.
static func hit_roll(sides: int, bonus: int, armor_class: int, mode: RollMode, dice: CombatDice,
		modifier: int = 0, pawned: int = 0) -> RollResult:
	return _roll_against(sides, bonus, armor_class, mode, dice, modifier, pawned)


## 내성굴림: 절대면 외에는 대상의 내성 능력치 굴림값 + 방어 가산이 DC 이상이면 성공. 시전자는 굴리지 않는다 (4-1).
static func saving_throw(sides: int, bonus: int, dc: int, mode: RollMode, dice: CombatDice,
		modifier: int = 0, pawned: int = 0) -> RollResult:
	return _roll_against(sides, bonus, dc, mode, dice, modifier, pawned)


## DC = max(1, max(1, 시전 능력치 표준값 + 주사위 레벨 + 장비의 해당 능력치 가감) + 명중 가산 + 스킬의 DC 보정).
## 대상의 내성 능력치와 무관하다 (4-3, 아이템 기획 폼 3장).
static func save_dc(sides: int, attack_bonus: int, dc_bonus: int = 0, modifier: int = 0) -> int:
	return maxi(1, maxi(1, standard_value(sides) + modifier) + attack_bonus + dc_bonus)


## 내성에 성공한 피해형 효과의 피해. 절반을 내림하고 최소 1이다 (4-1).
static func halve_damage(amount: int) -> int:
	return maxi(1, amount / 2)


## 면 열거로 구한 실제 명중률. 유리/불리는 두 면의 모든 조합을 센다.
static func hit_chance(sides: int, bonus: int, armor_class: int, mode: RollMode, modifier: int = 0,
		pawned: int = 0) -> float:
	return _chance_against(sides, bonus, armor_class, mode, modifier, pawned)


## 면 열거로 구한 실제 내성 성공률 (4-10).
static func save_chance(sides: int, bonus: int, dc: int, mode: RollMode, modifier: int = 0,
		pawned: int = 0) -> float:
	return _chance_against(sides, bonus, dc, mode, modifier, pawned)


## 명중굴림과 내성굴림 모두 절대면 외에는 합계가 기준값 이상이면 성공한다.
static func _roll_against(sides: int, bonus: int, target: int, mode: RollMode, dice: CombatDice,
		modifier: int, pawned: int) -> RollResult:
	var result: RollResult = attack_roll(sides, bonus, mode, dice, modifier, pawned)
	result.face = face_kind(sides, result.selected_roll)
	result.success = _hits(result.face, result.total, target)
	return result


static func _chance_against(sides: int, bonus: int, target: int, mode: RollMode, modifier: int,
		pawned: int) -> float:
	assert(sides > 0)
	var hits: int = 0
	var second_faces: int = 1 if mode == RollMode.NORMAL else sides
	for first: int in range(1, sides + 1):
		for second: int in range(1, second_faces + 1):
			var value: int = face_value(sides, first, pawned)
			if mode != RollMode.NORMAL:
				var other: int = face_value(sides, second, pawned)
				value = maxi(value, other) if mode == RollMode.ADVANTAGE else mini(value, other)
			if _hits(face_kind(sides, value), maxi(1, value + modifier) + bonus, target):
				hits += 1
	return hits / float(sides * second_faces)


## 일반 피해 굴림값 = max(1, 새로 굴린 눈 + 주사위 레벨 + 장비의 피해 능력치 가감). 유리/불리는 적용하지 않는다 (4-9).
## 폭죽 화살은 modifier를 0으로 두고 호출자가 두 눈의 합에 레벨과 장비 가감을 한 번씩 더한다.
static func damage_roll(sides: int, dice: CombatDice, modifier: int = 0, pawned: int = 0) -> int:
	assert(sides > 0)
	return maxi(1, face_value(sides, dice.roll(sides), pawned) + modifier)


static func _hits(face: Face, total: int, target: int) -> bool:
	if face != Face.NORMAL:
		return face == Face.ABSOLUTE_SUCCESS
	return total >= target


## 능력치 주사위로 눈을 고른다(유리/불리면 두 번 굴림). 합계 = max(1, 고른 눈 + 주사위 레벨 + 장비의 해당 능력치 가감) + 가산.
## 기준값 비교는 호출자가 한다. 절대면은 가감과 무관하게 눈 기준이다.
static func attack_roll(sides: int, bonus: int, mode: RollMode, dice: CombatDice, modifier: int = 0,
		pawned: int = 0) -> RollResult:
	assert(sides > 0)
	var result: RollResult = _roll_die(sides, mode, dice, pawned)
	result.total = maxi(1, result.selected_roll + modifier) + bonus
	return result


static func _roll_die(sides: int, mode: RollMode, dice: CombatDice, pawned: int) -> RollResult:
	var result: RollResult = RollResult.new()
	result.mode = mode
	result.rolls.append(face_value(sides, dice.roll(sides), pawned))
	result.selected_roll = result.rolls[0]
	if mode != RollMode.NORMAL:
		result.rolls.append(face_value(sides, dice.roll(sides), pawned))
		result.selected_roll = (maxi(result.rolls[0], result.rolls[1])
			if mode == RollMode.ADVANTAGE else mini(result.rolls[0], result.rolls[1]))
	return result
