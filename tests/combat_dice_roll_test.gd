extends SceneTree
## 주사위 굴림 연출: 어떤 굴림이 언제 훅에 전달되는지, 아군만 보이는지, 뷰가 결과를 정확히 보이는지.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var events: Array[String] = []
	var rolls: Array[CombatDiceRoll] = []


const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []
var _fixtures: Array[Fixture] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("Combat dice roll: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	_test_total_text()
	_test_textures()
	_test_rolling_frames()
	_test_numbers_stay_on_the_front_facet()
	_test_numbers_stand_in_the_middle()
	_test_bounce_height()
	_test_die_offset()
	_test_effect_pixels()
	_test_panel_placement()
	await _test_hit_roll_is_awaited_before_the_log()
	_test_poison_roll_does_not_block_the_turn()
	await _test_spin_save_is_awaited_before_damage()
	await _test_give_up_during_roll()
	await _test_give_up_during_spin_roll()
	_test_pull_save_does_not_block_the_action()
	await _test_rock_stun_save_is_presented()
	_test_values_without_presentation()
	await _test_scene()
	for f: Fixture in _fixtures:
		# 훅 람다가 픽스처를 붙잡고 있어 순환을 끊는다.
		f.actions.roll_animation = Callable()
		for connection: Dictionary in f.actions.logged.get_connections():
			f.actions.logged.disconnect(connection["callable"] as Callable)
		for connection: Dictionary in f.actions.reaction_requested.get_connections():
			f.actions.reaction_requested.disconnect(connection["callable"] as Callable)
	_fixtures.clear()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat dice roll: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)



func _test_total_text() -> void:
	var plus: CombatChecks.RollResult = _result([14], 14, 17, true)
	_check(CombatDiceRollView.total_text(plus, false) == "+ 3" and CombatDiceRollView.total_text(plus, true) == "14 + 3 = 17",
		"굴리는 동안은 더할 값만, 멈추면 14 + 3 = 17")
	_check(CombatDiceRollView.total_text(_result([11], 11, 9, false), true) == "11 - 2 = 9", "음수 보정은 11 - 2 = 9")
	for case: Array in [[CombatChecks.RollMode.NORMAL, "AC 7"], [CombatChecks.RollMode.ADVANTAGE, "AC 7 · 높은 눈"], [CombatChecks.RollMode.DISADVANTAGE, "AC 7 · 낮은 눈"]]:
		plus.mode = case[0]
		_check(CombatDiceRoll.hit(null, 20, plus, 3, 7).goal_text() == case[1], "두 번 굴리면 어느 눈을 쓰는지 적는다: %s" % case[1])
	var plain: CombatChecks.RollResult = _result([14], 14, 14, true)
	_check(CombatDiceRollView.total_text(plain, true).is_empty() and CombatDiceRollView.total_text(plain, false).is_empty(), "더할 값이 없으면 식을 적지 않는다")
	for face: CombatChecks.Face in [CombatChecks.Face.ABSOLUTE_SUCCESS, CombatChecks.Face.ABSOLUTE_FAILURE]:
		var absolute: CombatChecks.RollResult = _result([6], 6, 9, face == CombatChecks.Face.ABSOLUTE_SUCCESS, face)
		_check(CombatDiceRollView.total_text(absolute, true).is_empty() and CombatDiceRollView.total_text(absolute, false) == "+ 3",
			"절대면은 멈춘 뒤에만 합계를 비워, 굴리는 동안 결과를 알리지 않는다")


func _test_textures() -> void:
	for sides: int in CombatChecks.DIE_SIDES:
		for result: String in [""] + DiceArt.RESULTS:
			_check(DiceArt.resting(sides, result).get_size() == Vector2(48, 48), "d%d %s 그림은 48×48이다" % [sides, result])
		_check(DiceArt.badge(sides).get_size() == Vector2(24, 24), "d%d 면 수 그림은 24×24이다" % sides)
		_check(DiceArt.NUMBER_CENTERS.has(sides), "d%d의 눈을 쓸 자리가 있다" % sides)


## 나올 수 있는 모든 눈이 앞면 하나 안에 다 들어간다. 숫자와 그 검은 둘레가 면 사이의 어두운 이음선이나 그림 밖을 덮지 않아야 한다.
func _test_numbers_stay_on_the_front_facet() -> void:
	var digits: Image = DiceArt.DIGITS.get_image()
	for sides: int in CombatChecks.DIE_SIDES:
		var body: Image = DiceArt.resting(sides).get_image()
		var seams: Array[Color] = _darkest_colors(body)
		for face: int in range(2, sides + 1):
			var text: String = CombatChecks.face_text(sides, face)
			var at: Vector2i = DiceArt.number_rect(sides, text).position
			var covered: int = 0
			for digit: String in text:
				for y: int in range(DiceArt.DIGIT_CELL.y):
					for x: int in range(DiceArt.DIGIT_WIDTHS[int(digit)]):
						if digits.get_pixel(int(digit) * DiceArt.DIGIT_CELL.x + x, y).a > 0.0:
							var under: Color = body.get_pixelv(at + Vector2i(x, y))
							covered += int(under.a < 1.0 or under in seams)
				at.x += DiceArt.DIGIT_WIDTHS[int(digit)] - 1
			_check(covered == 0, "d%d의 %s이 앞면 안에 다 들어간다: 이음선이나 바깥을 %d칸 덮음" % [sides, text, covered])


## 눈이 주사위의 정중앙에 온다. ×는 scripts/test_draw_dice.py가 잰다. 폭이 다른 눈(1, 10, 11, 24)도 1칸 넘게 벗어나지 않는다.
## d4만 세 변에서 같은 거리인 점을 가운데로 본다. 삼각형은 높이의 절반에 두면 위로 치우쳐 보인다.
func _test_numbers_stand_in_the_middle() -> void:
	for sides: int in CombatChecks.DIE_SIDES:
		var body: Rect2i = DiceArt.resting(sides).get_image().get_used_rect()
		var middle: Vector2 = Vector2(body.position) + Vector2(body.size) * 0.5
		if sides == 4:
			var slope: float = Vector2(body.size.x * 0.5, body.size.y).length()
			middle.y = body.end.y - body.get_area() / (body.size.x + 2.0 * slope)
		for face: int in range(2, sides + 1):
			var text: String = CombatChecks.face_text(sides, face)
			var rect: Rect2i = DiceArt.number_rect(sides, text)
			var away: Vector2 = Vector2(rect.position) + Vector2(rect.size) * 0.5 - middle
			_check(maxf(absf(away.x), absf(away.y)) <= 1.0, "d%d의 %s이 정중앙에 있다: %s 벗어남" % [sides, text, away])


## 윤곽, 이음선, 이음선 옆의 그늘. 그림에서 가장 어두운 세 색이다.
func _darkest_colors(body: Image) -> Array[Color]:
	var colors: Array[Color] = []
	for y: int in range(body.get_height()):
		for x: int in range(body.get_width()):
			var color: Color = body.get_pixel(x, y)
			if color.a == 1.0 and color not in colors:
				colors.append(color)
	colors.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return colors.slice(0, 3)


func _test_panel_placement() -> void:
	var screen: Rect2 = Rect2(0, 0, 640, 360)
	var panel: Vector2 = CombatDiceRollView.panel_size(1, true)
	var above: Vector2 = CombatDiceRollView.panel_origin(Vector2(320.4, 200.6), panel, screen)
	_check(above == above.round() and absf(above.x + panel.x * 0.5 - 320.4) <= 0.5 and absf(above.y + panel.y - 200.6) <= 0.5
		and not CombatDiceRollView.is_offscreen(Vector2(320.4, 200.6), panel, screen),
		"머리 위 패널은 정수 논리 px이고 가운데가 유닛 x, 아랫변이 머리 점이다: " + str(above))
	var spot: Rect2 = Rect2(CombatDiceRollView.panel_origin(Vector2(-50, 200), panel, screen), panel)
	_check(CombatDiceRollView.is_offscreen(Vector2(-50, 200), panel, screen)
		and CombatDiceRollView.is_offscreen(Vector2(320, 5), panel, screen)
		and CombatDiceRollView.is_offscreen(Vector2(700, 200), panel, screen)
		and CombatDiceRollView.is_offscreen(Vector2.INF, panel, screen),
		"패널이 화면을 벗어나면 화면 밖이다")
	_check(CombatDiceRollView.panel_size(1, false).y == panel.y - CombatDiceRollView.SUM_ROW_HEIGHT
		and CombatDiceRollView.panel_size(2, true) == Vector2(2.0 * CombatDiceRollView.DIE_SIZE + CombatDiceRollView.DIE_SPACING, panel.y),
		"더할 값이 없으면 식 줄만큼 낮고, 주사위가 둘이면 그만큼 넓다")
	_check(CombatDiceRollView.is_offscreen(Vector2(320, 359), panel, screen, CombatDiceRollView.BACKDROP_PAD.y)
		and not CombatDiceRollView.is_offscreen(Vector2(320, 357), panel, screen, CombatDiceRollView.BACKDROP_PAD.y),
		"화면 밖 판정은 배경 패널의 아래 여백까지 본다")
	_check(screen.encloses(spot) and spot.position == spot.position.round()
		and absf(spot.get_center().x - 320.0) <= 0.5
		and spot.position.y - CombatDiceRollView.BACKDROP_PAD.y >= 49.0,
		"화면 밖 자리는 가운데 위, 턴 순서 막대(아랫변 y 49) 아래다: " + str(spot))


## 아군 둘(0·1)과 적 둘(2·3). 연출 훅은 사건 순서를 기록하고 한 프레임을 기다린다.
func _fixture() -> Fixture:
	var f: Fixture = Fixture.new()
	_fixtures.append(f)
	for index: int in range(4):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = CombatUnit.Kind.WARRIOR if index % 2 == 0 else CombatUnit.Kind.ARCHER
		unit.is_ally = index < 2
		unit.cell = [Vector2i(4, 4), Vector2i(3, 4), Vector2i(5, 4), Vector2i(7, 4)][index]
		unit.hit_points = unit.get_max_hit_points()
		f.units.append(unit)
		_created.append(unit)
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(func(message: String) -> void: f.events.append("log: " + message))
	f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
		f.rolls.append(roll)
		f.events.append("roll start")
		await process_frame
		f.events.append("roll end")
	return f


func _dice_for(expected: Array[int], sides: Array) -> ScriptedDice:
	var typed: Array[int] = []
	typed.assign(sides)
	return ScriptedDice.new(expected, typed)


## 굴림 프레임: 단계(8단계)마다 0→1→2→3→0으로 넘어간다.
func _test_rolling_frames() -> void:
	var cases: Array = [[0.0, 0], [0.06, 1], [0.12, 2], [0.17, 3], [0.23, 0], [0.29, 1], [0.45, 0], [9.0, 0]]
	for entry: Array in cases:
		_check(CombatDiceRollView.rolling_frame(entry[0]) == entry[1],
			"굴림 %.2f초의 프레임은 %d: %d" % [entry[0], entry[1], CombatDiceRollView.rolling_frame(entry[0])])
	for sides: int in CombatChecks.DIE_SIDES:
		var seen: Dictionary[PackedByteArray, bool] = {}
		for frame: int in range(4):
			var texture: Texture2D = DiceArt.rolling(sides, frame)
			_check(texture != null and texture.get_size() == Vector2(48, 48), "d%d 굴림 프레임 %d은 48×48이다" % [sides, frame])
			if texture != null:
				seen[texture.get_image().get_data()] = true
		_check(seen.size() == 4, "d%d 굴림 프레임 4장은 서로 다르다" % sides)


func _test_bounce_height() -> void:
	var peaks: Array[int] = []
	var from: float = 0.0
	for landing: float in CombatDiceRollView.BOUNCE_LANDINGS:
		var peak: int = 0
		for step: int in range(20):
			peak = maxi(peak, CombatDiceRollView.bounce_height(lerpf(from, landing, step / 20.0)))
		peaks.append(peak)
		_check(CombatDiceRollView.bounce_height(landing) == 0, "%.2f초에 바닥에 닿는다" % landing)
		from = landing
	_check(peaks[0] > peaks[1] and peaks[1] > peaks[2] and peaks[2] > 0, "튈수록 낮아진다: %s" % [peaks])
	_check(CombatDiceRollView.BOUNCE_LANDINGS[-1] < CombatDiceRollView.TUMBLE_TIME and CombatDiceRollView.bounce_height(CombatDiceRollView.TUMBLE_TIME) == 0,
		"결과가 나올 때는 바닥에 멈춰 있다")


func _test_die_offset() -> void:
	var success: CombatChecks.RollResult = _result([9], 9, 12, true)
	var failure: CombatChecks.RollResult = _result([3], 3, 6, false)
	var absolute_success: CombatChecks.RollResult = _result([24], 24, 27, true, CombatChecks.Face.ABSOLUTE_SUCCESS)
	var absolute_failure: CombatChecks.RollResult = _result([6], 6, 9, false, CombatChecks.Face.ABSOLUTE_FAILURE)
	var shake: Array = [[0.015, Vector2i(1, 0)], [0.045, Vector2i(-1, 0)], [0.075, Vector2i(1, 0)], [0.105, Vector2i.ZERO]]
	for entry: Array in shake:
		_check(CombatDiceRollView.die_offset(failure, entry[0]) == entry[1], "실패 흔들림 %.3f초" % entry[0])
	_check(CombatDiceRollView.die_offset(absolute_failure, 0.03) == Vector2i(0, 1)
		and CombatDiceRollView.die_offset(absolute_failure, 0.07) == Vector2i.ZERO,
		"절대실패는 1 논리px 내려앉았다 돌아온다")
	for result: CombatChecks.RollResult in [success, absolute_success]:
		_check(CombatDiceRollView.die_offset(result, 0.03) == Vector2i(0, -CombatDiceRollView.POP)
			and CombatDiceRollView.die_offset(result, CombatDiceRollView.POP_TIME + 0.01) == Vector2i.ZERO,
			"성공·절대성공은 한 번 튀고 흔들리지 않는다")
	for result: CombatChecks.RollResult in [success, failure, absolute_success, absolute_failure]:
		_check(CombatDiceRollView.die_offset(result, CombatDiceRollView.EFFECT_TIME + 0.01) == Vector2i.ZERO,
			"효과 시간이 지나면 모두 0이다")


func _test_effect_pixels() -> void:
	var normal: PackedVector2Array = CombatDiceRollView.effect_pixels(CombatChecks.Face.NORMAL, 0.05)
	_check(normal.is_empty(), "일반 면은 불티·파편이 없다")
	var sparks_start: PackedVector2Array = CombatDiceRollView.effect_pixels(CombatChecks.Face.ABSOLUTE_SUCCESS, 0.0)
	var sparks_late: PackedVector2Array = CombatDiceRollView.effect_pixels(CombatChecks.Face.ABSOLUTE_SUCCESS, 0.2)
	_check(sparks_start.size() == 9 and sparks_late.size() == 9, "절대성공은 불티 9개다")
	var integers: bool = true
	for point: Vector2 in sparks_late:
		integers = integers and point == point.round()
	_check(integers, "불티 좌표는 정수 논리 px다")
	_check(sparks_late[4].length() > sparks_start[4].length(),
		"불티는 시간이 지날수록 바깥으로 나간다")
	_check(sparks_start[4].y < 0.0, "가운데 불티는 주사위 위쪽으로 나간다")
	var shards_start: PackedVector2Array = CombatDiceRollView.effect_pixels(CombatChecks.Face.ABSOLUTE_FAILURE, 0.0)
	var shards_late: PackedVector2Array = CombatDiceRollView.effect_pixels(CombatChecks.Face.ABSOLUTE_FAILURE, 0.2)
	_check(shards_start.size() == 5 and shards_late.size() == 5 and shards_late[0].y - shards_start[0].y >= 2.0,
		"절대실패는 파편 5개가 아래로 떨어진다")
	for face: CombatChecks.Face in [CombatChecks.Face.ABSOLUTE_SUCCESS, CombatChecks.Face.ABSOLUTE_FAILURE]:
		_check(CombatDiceRollView.effect_pixels(face, CombatDiceRollView.ABSOLUTE_EFFECT_TIME + 0.01).is_empty(),
			"효과 시간이 지나면 불티·파편이 사라진다")


func _result(rolls: Array[int], selected: int, total: int, success: bool,
		face: CombatChecks.Face = CombatChecks.Face.NORMAL) -> CombatChecks.RollResult:
	var result: CombatChecks.RollResult = CombatChecks.RollResult.new()
	result.rolls = rolls
	# 면은 절대실패(1)인지만 화면에 드러나므로 나머지는 가장 낮은 일반면으로 채운다.
	result.faces.resize(rolls.size())
	result.faces.fill(1 if face == CombatChecks.Face.ABSOLUTE_FAILURE else 2)
	result.selected = rolls.find(selected)
	result.selected_roll = selected
	result.total = total
	result.success = success
	result.face = face
	if rolls.size() > 1:
		result.mode = CombatChecks.RollMode.ADVANTAGE
	return result


func _test_hit_roll_is_awaited_before_the_log() -> void:
	var f: Fixture = _fixture()
	var attacker: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	f.actions.dice = _dice_for([11, 4], ScriptedDice.attack_sides(attacker) + ScriptedDice.damage_sides(attacker))
	await f.actions.attack(attacker, target)
	_check(f.rolls.size() == 1, "명중과 피해를 굴려도 연출은 명중굴림 하나만 받는다: %d" % f.rolls.size())
	var roll: CombatDiceRoll = f.rolls[0]
	_check(roll.category == CombatDiceRoll.Category.HIT and roll.roller == attacker
		and roll.sides == attacker.get_ability_sides(attacker.get_attack_ability())
		and roll.bonus == attacker.get_attack_bonus() and roll.target_value == target.get_armor_class()
		and roll.result == f.actions.last_attack, "명중굴림은 확정된 결과와 AC·보정을 그대로 전달한다")
	var first_log: int = f.events.find_custom(func(event: String) -> bool: return event.begins_with("log: "))
	_check(f.events.find("roll end") != -1 and f.events.find("roll end") < first_log,
		"연출이 끝난 뒤에 공격 로그와 피해를 낸다: %s" % str(f.events))
	_check(target.hit_points < target.get_max_hit_points(), "연출을 기다려도 피해는 그대로 적용한다")


func _test_poison_roll_does_not_block_the_turn() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(f.units[1])
	f.actions.apply_status(f.units[1], target, "poison")
	var dc: int = target.status_effects[0].dc
	f.actions.dice = _dice_for([3], [4])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 11, "연출 훅이 기다려도 독 처리는 같은 시점에 끝난다")
	_check(f.rolls.size() == 1 and f.rolls[0].category == CombatDiceRoll.Category.SAVE
		and f.rolls[0].roller == target and f.rolls[0].target_value == dc
		and f.rolls[0].target_label == tr("DC") and f.rolls[0].sides == 4,
		"독 제거는 건강 내성굴림과 독 DC를 기준으로 전달한다")


## 회전회오리는 대상마다 내성굴림을 연출이 끝난 뒤 피해로 이어 간다 (#389 이관, dice-presentation.md 내성).
func _test_spin_save_is_awaited_before_damage() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	boss.begin_turn()
	f.turns.current_unit = boss
	f.units[1].cell = Vector2i(5, 3)
	# 전사 민첩 d8의 9는 DC 13에 실패하고 궁수 민첩 d12의 13은 성공한다 (#528).
	f.actions.dice = _dice_for([8, 10, 3, 3], [8, 12, 12, 12])
	_check(await f.actions.spin(boss), "회전회오리 실행")
	var saves: Array[CombatDiceRoll] = f.rolls[0].members if f.rolls.size() == 1 else []
	_check(saves.size() == 2 and saves.all(func(roll: CombatDiceRoll) -> bool:
			return roll.category == CombatDiceRoll.Category.SAVE and roll.target_label == tr("DC") and roll.target_value == 13)
		and saves[0].roller == f.units[0] and saves[0].sides == 8 and not saves[0].result.success
		and saves[1].roller == f.units[1] and saves[1].sides == 12 and saves[1].result.success,
		"회전회오리는 대상들의 민첩 내성굴림을 한 묶음으로 DC 기준과 함께 전달한다")
	var first_damage: int = -1
	for index: int in range(f.events.size()):
		if f.events[index].begins_with("log: ") and "피해" in f.events[index]:
			first_damage = index
			break
	_check(first_damage > f.events.find("roll end"), "회전회오리 피해는 묶음 내성굴림 연출이 끝난 뒤 나온다")


## 연출 중 일시정지 메뉴에서 전투를 포기하면 남은 굴림 결과를 적용하지 않는다.
func _test_give_up_during_roll() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.hit_points = 1
	f.units[3].hit_points = 0
	f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
		f.rolls.append(roll)
		f.actions.give_up()
		await process_frame
	f.actions.dice = _dice_for([15], ScriptedDice.attack_sides(f.units[0]))
	await f.actions.attack(f.units[0], target)
	_check(f.rolls.size() == 1 and target.hit_points == 1 and f.actions.last_damage == 0
		and f.actions.is_over() and not f.actions.is_victory(), "연출 중 전투를 포기하면 명중해도 피해와 승리를 적용하지 않는다")
	_check(not f.actions.busy, "명중 연출 중 포기한 뒤 동작 잠금을 푼다")


## 회전회오리 내성굴림 연출 중 포기하면 누구에게도 피해가 없고 동작 잠금이 풀린다.
func _test_give_up_during_spin_roll() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	boss.begin_turn()
	f.turns.current_unit = boss
	f.units[1].cell = Vector2i(5, 3)
	f.actions.roll_animation = func(roll: CombatDiceRoll) -> void:
		f.rolls.append(roll)
		f.actions.give_up()
		await process_frame
	# 두 대상의 내성은 연출 전에 함께 굴린다(#1224).
	f.actions.dice = _dice_for([1, 1], [8, 12])
	_check(await f.actions.spin(boss), "회전회오리 실행")
	_check(f.rolls.size() == 1 and f.actions.last_damage == 0
		and not f.events.any(func(event: String) -> bool: return "피해" in event),
		"연출 중 포기하면 회전회오리 피해를 적용하지 않는다: %s" % str(f.events))
	_check(f.actions.is_over() and not f.actions.is_victory() and boss.hit_points == 50, "포기는 패배로 끝난다")
	_check(not f.actions.busy, "회전회오리 연출 중 포기한 뒤 동작 잠금을 푼다")


## 만능팔은 동작이 바로 끝나는 동기 처리라 내성굴림을 기다리지 않는다.
func _test_pull_save_does_not_block_the_action() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	boss.cell = Vector2i(4, 4)
	boss.begin_turn()
	f.turns.current_unit = boss
	f.units[0].cell = Vector2i(1, 1)
	f.units[3].cell = Vector2i(0, 9)
	var target: CombatUnit = f.units[1]
	target.cell = Vector2i(7, 4)
	f.actions.dice = _dice_for([1], [6])
	_check(f.actions.pull(boss, target) and target.cell == Vector2i(5, 4), "만능팔 실행과 끌어오기")
	_check(f.rolls.size() == 1 and f.rolls[0].category == CombatDiceRoll.Category.SAVE
		and f.rolls[0].roller == target and f.rolls[0].target_label == tr("DC") and not f.rolls[0].result.success,
		"만능팔은 대상의 힘 내성굴림을 DC 기준으로 전달한다")
	_check(f.events.find("roll end") == -1, "만능팔 연출은 동작 처리를 멈추지 않는다")


## 바위 충돌 기절 내성굴림도 다른 내성처럼 연출 훅으로 간다. 기다리지 않고, 보스는 굴리지 않아 연출도 없다(#560).
func _test_rock_stun_save_is_presented() -> void:
	var agility: CombatUnit.Ability = CombatUnit.Ability.AGILITY
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(4, 6)
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([1], [target.get_ability_sides(agility)])
	_check(await f.actions.attack_prop(f.units[0], rock) and target.is_stunned, "바위 충돌 기절 전제: 내성 실패로 기절")
	_check(f.rolls.size() == 1 and f.rolls[0].category == CombatDiceRoll.Category.SAVE
		and f.rolls[0].roller == target and f.rolls[0].sides == target.get_ability_sides(agility)
		and f.rolls[0].target_label == tr("DC") and f.rolls[0].target_value == CombatActions.ROCK_STUN_DC
		and not f.rolls[0].result.success,
		"바위 기절 내성굴림을 DC 기준 내성 연출로 전달한다")
	_check(f.events.find("roll end") == -1, "바위 기절 연출은 바위 처리를 멈추지 않는다")
	var boss_fixture: Fixture = _fixture()
	var boss: CombatUnit = boss_fixture.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	boss.cell = Vector2i(4, 6)
	var boss_rock: CombatGrid.Prop = boss_fixture.actions.create_prop(Vector2i(4, 5), "rock")
	boss_fixture.actions.dice = _dice_for([], [])
	_check(await boss_fixture.actions.attack_prop(boss_fixture.units[0], boss_rock) and boss_fixture.rolls.is_empty(),
		"보스 대상은 굴리지 않아 연출도 없다")


func _test_values_without_presentation() -> void:
	var f: Fixture = _fixture()
	f.units[0].hit_points = 5
	f.units[0].potions.assign(["healing_potion"])
	f.actions.dice = _dice_for([1, 1], [4, 4])
	_check(f.actions.use_self(f.units[0], "potion") and f.units[0].hit_points == 5 + 1 + 1 + 2, "물약 회복 실행")
	_check(f.rolls.is_empty(), "회복 굴림은 연출하지 않는다")
	var bare: CombatActions = CombatActions.new()
	_check(not bare.roll_animation.is_valid(), "훅이 없으면 연출 없이 넘어간다")


func _test_scene() -> void:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	(main.get_node("Battle") as Node2D).stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(main)
	main.get_node("Battle").set_process(false)
	main.get_node("Battle").call("start_battle")
	current_scene = main
	await process_frame
	var battle: Node2D = current_scene.get_node("Battle") as Node2D
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var view: CombatDiceRollView = battle.get("dice_view") as CombatDiceRollView
	var summary: Label = view.get_node("Summary") as Label
	var target: Label = view.get_node("Target") as Label
	var total: Label = view.get_node("Total") as Label
	_check(view != null and not view.visible and actions.roll_animation.is_valid(),
		"전투 장면은 숨겨진 주사위 뷰를 가지고 훅을 연결한다")
	var ally: CombatUnit = units.filter(func(unit: CombatUnit) -> bool: return unit.is_ally)[0]
	var enemy: CombatUnit = units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	var dice_state: int = actions.dice.state

	# 몬스터의 굴림은 보이지 않는다.
	var monster_roll: CombatDiceRoll = CombatDiceRoll.hit(enemy, 20, _result([9], 9, 12, true), 3, 12)
	await actions.roll_animation.call(monster_roll)
	_check(not view.visible, "몬스터의 명중굴림은 연출하지 않는다")
	monster_roll = CombatDiceRoll.save(enemy, 4, _result([3], 3, 3, false), 0, tr("DC"), 4)
	await actions.roll_animation.call(monster_roll)
	_check(not view.visible, "몬스터의 독 제거는 연출하지 않는다")

	# 이어하기로 다시 실행하는 중에는 아군이어도 보이지 않는다.
	battle.set("_replay_actions", 1)
	await actions.roll_animation.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	_check(not view.visible, "이어하기로 다시 실행하는 굴림은 연출하지 않는다")
	battle.set("_replay_actions", 0)

	# 아군의 명중굴림: 기준값을 먼저 보이고, 멈추면 합계와 색을 보인다.
	var hit: CombatDiceRoll = CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12)
	var finished: Array[bool] = [false]
	# 돌아온 그 순간의 상태. 때리거나 쏘기 시작할 때 결과 창은 또렷이 남아 있다.
	var shown_on_return: Array[bool] = [false]
	var play: Callable = func(roll: CombatDiceRoll) -> void:
		finished[0] = false
		await actions.roll_animation.call(roll)
		shown_on_return[0] = view.visible and view.modulate.a == 1.0 and not summary.text.is_empty()
		finished[0] = true
	play.call(hit)
	await process_frame
	_check(view.visible and target.text == "AC 12" and total.text == "+ 3" and summary.text == "" and not finished[0],
		"굴리는 동안 기준값과 더할 값이 먼저 보이고 판정 단어는 아직 없다: %s %s" % [target.text, total.text])
	_check((view.get("_dice") as Array)[0].shown == "", "굴리는 동안 주사위에는 눈이 없다")
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	_check(summary.text == tr("성공") and target.text == "AC 12"
		and summary.get_theme_color("font_color") == CombatDiceRollView.SUCCESS_COLOR,
		"멈추면 판정 단어를 성공 색으로 보인다: " + summary.text)
	_check(total.text == "9 + 3 = 12" and (view.get("_dice") as Array)[0].shown == "9" and total.get_theme_color("font_color") == CombatDiceRollView.SUCCESS_COLOR,
		"멈추면 주사위 앞면에 눈이, 아래에 식이 보인다: " + total.text)
	var origin: Vector2 = view.get("_origin")
	_check(not view.get("_offscreen") and view.get("_beside") and origin == origin.round(),
		"유닛이 화면 안이면 명중굴림은 유닛 옆 정수 위치에 둔다: " + str(origin))
	var backdrop_rect: Rect2 = view.get("_backdrop_rect")
	var panel_center: float = origin.x + (view.get("_panel") as Vector2).x * 0.5
	var rows: Array = [target, total, summary]
	_check(backdrop_rect.encloses(Rect2(origin, view.get("_panel"))) and absf(backdrop_rect.get_center().x - panel_center) <= 1.0
		and rows.all(func(label: Label) -> bool: return absf(label.position.x + label.size.x * 0.5 - panel_center) <= 1.0)
		and target.position.y < total.position.y and total.position.y < summary.position.y,
		"기준값, 주사위, 식, 판정 단어가 위에서 아래로 배경 패널 가운데에 놓인다(#727): " + str(backdrop_rect))
	_check((view.get_node("SuccessSound") as AudioStreamPlayer).playing
		and not (view.get_node("FailureSound") as AudioStreamPlayer).playing, "성공 결과음을 쓴다")
	for _frame: int in range(120):
		if finished[0]:
			break
		await process_frame
	_check(finished[0] and shown_on_return[0] and (view.get("_settled_elapsed") as float) < CombatDiceRollView.HOLD_TIME,
		"결과를 읽을 만큼만 멈추고 창이 또렷이 남은 채 대기하던 쪽에 돌려준다: %s %.2f초" % [shown_on_return, view.get("_settled_elapsed")])
	await create_timer(CombatDiceRollView.HOLD_TIME).timeout
	_check(view.visible and view.modulate.a == 1.0, "때리는 순간과 피해 숫자가 나온 뒤에도 결과 창이 남아 있다")

	# 실패. 앞 결과가 페이드아웃하는 중에 시작해 페이드를 끊는다. 이미 다 흐려졌어도 새 굴림은 불투명해야 한다.
	while view.modulate.a == 1.0 and view.visible:
		await process_frame
	var fade: Tween = view.get("_fade") as Tween
	play.call(CombatDiceRoll.save(ally, 8, _result([3], 3, 6, false), 3, tr("DC"), 8))
	await process_frame
	_check(view.visible and view.modulate.a == 1.0 and not fade.is_valid() and target.text == "8 이상",
		"페이드아웃 중에 다음 굴림이 오면 페이드를 끊고 바로 새 굴림을 보인다: %.2f" % view.modulate.a)
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	_check(view.visible and view.modulate.a == 1.0, "끊긴 페이드는 끝난 뒤에도 새 굴림을 숨기지 않는다")
	_check(summary.text.ends_with(tr("실패")) and target.text == "8 이상"
		and summary.get_theme_color("font_color") == CombatDiceRollView.FAILURE_COLOR
		and (view.get_node("FailureSound") as AudioStreamPlayer).playing,
		"기준에 못 미치면 실패 색과 실패 결과음을 쓴다: " + summary.text)
	await create_timer(CombatDiceRollView.HOLD_TIME + 0.1).timeout

	# 유리: 두 주사위를 함께 보이고 버려지는 쪽을 흐리게 한다.
	var advantage: CombatChecks.RollResult = _result([7, 15], 15, 18, true)
	play.call(CombatDiceRoll.hit(ally, 20, advantage, 3, 12))
	await process_frame
	_check((view.get("_dice") as Array).size() == 2, "유리·불리는 주사위 두 개를 함께 굴린다")
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	var dice: Array = view.get("_dice")
	_check(dice[0].alpha < dice[1].alpha and not dice[0].applied and dice[1].applied
		and dice[0].shown == "7" and dice[1].shown == "15" and dice[0].result == "" and dice[1].result == "success",
		"적용되는 쪽만 성공 색의 테를 두르고 버려지는 쪽은 테 없이 흐리게 한다")
	_check(total.text == "15 + 3 = 18", "버린 주사위의 눈은 합계 식에 넣지 않는다: " + total.text)
	var adv_backdrop: Rect2 = view.get("_backdrop_rect")
	_check(adv_backdrop.size.x >= 2.0 * CombatDiceRollView.DIE_SIZE + CombatDiceRollView.DIE_SPACING + 2.0 * CombatDiceRollView.BACKDROP_PAD.x
		and adv_backdrop.encloses(Rect2(view.get("_origin"), view.get("_panel"))),
		"유리·불리 주사위 2개와 합계도 배경 패널 안에 들어간다(#727): " + str(adv_backdrop))
	await create_timer(CombatDiceRollView.HOLD_TIME + 0.1).timeout
	# 절대실패와 가장 낮은 일반면은 숫자가 같다. 숫자가 아니라 고른 차례로 강조한다.
	var tied: CombatChecks.RollResult = _result([6, 6], 6, 9, true)
	tied.faces = [1, 2]
	tied.selected = 1
	play.call(CombatDiceRoll.hit(ally, 20, tied, 3, 5))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	dice = view.get("_dice")
	_check(not dice[0].applied and dice[1].applied and dice[0].shown == "×" and dice[1].shown == "6" and total.text == "6 + 3 = 9"
		and dice[0].result == "absolute_failure" and dice[1].result == "success",
		"숫자가 같아도 절대실패가 아닌 주사위를 강조한다: %s, %s, %s" % [dice[0].shown, dice[1].shown, total.text])
	await create_timer(CombatDiceRollView.HOLD_TIME + 0.1).timeout

	_check(GameMusic.duck_level(self) == 0.0, "보통 굴림과 내성굴림은 배경음을 낮추지 않는다")
	# 절대성공: 비교 대신 이름을 보이고 강조한다.
	play.call(CombatDiceRoll.hit(ally, 20, _result([24], 24, 27, true, CombatChecks.Face.ABSOLUTE_SUCCESS), 3, 30))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	_check(GameMusic.duck_level(self) < 0.0, "명중굴림의 절대성공이 멈추면 배경음을 낮춘다: %s" % GameMusic.duck_level(self))
	dice = view.get("_dice")
	_check(summary.text.ends_with(tr("절대성공")) and dice[0].result == "absolute_success" and dice[0].shown == "24" and total.text == "",
		"절대성공은 절대성공 그림과 굴린 눈만 보인다: " + summary.text + " / " + dice[0].shown)
	await create_timer(CombatDiceRollView.LINGER_TIME - 0.05).timeout
	_check(view.visible and view.modulate.a == 1.0, "명중굴림의 절대성공은 일반 표시 시간이 지나도 흐려지지 않고 보인다")
	await create_timer(CombatDiceRollView.ABSOLUTE_HIT_LINGER_TIME - CombatDiceRollView.LINGER_TIME + 0.05).timeout
	_check(view.modulate.a < 1.0, "명중굴림의 절대성공은 늘어난 표시 시간 뒤에 페이드아웃한다")

	play.call(CombatDiceRoll.hit(ally, 20, _result([6], 6, 9, false, CombatChecks.Face.ABSOLUTE_FAILURE), 3, 2))
	# 절대면 바로 뒤에 일반 굴림을 이어 붙여, 뒤 굴림이 늘어난 표시 시간만큼 기다리는지 본다.
	play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	dice = view.get("_dice")
	_check(summary.text.ends_with(tr("절대실패")) and dice[0].result == "absolute_failure" and dice[0].shown == "×" and total.text == "",
		"절대실패는 절대실패 그림과 ×만 보인다: " + summary.text + " / " + total.text)
	await create_timer(CombatDiceRollView.HOLD_TIME + 0.1).timeout
	_check(summary.text.ends_with(tr("절대실패")), "뒤 굴림은 절대면의 일반 표시 시간이 지나도 시작하지 않는다: " + summary.text)
	await create_timer(CombatDiceRollView.ABSOLUTE_HIT_HOLD_TIME - CombatDiceRollView.HOLD_TIME).timeout
	_check(summary.text == "" and (view.get_node("Target") as Label).text == "AC 12" and view.modulate.a == 1.0,
		"뒤 굴림은 늘어난 표시 시간이 끝난 뒤 페이드를 기다리지 않고 굴린다: " + summary.text)
	await create_timer(CombatDiceRollView.TUMBLE_TIME).timeout

	# 절대면 다음 일반 굴림은 그림 상태를 이어받지 않는다.
	dice = view.get("_dice")
	_check(dice[0].result == "success"
		and summary.text == tr("성공"),
		"절대면 다음 일반 굴림은 그림 상태를 이어받지 않는다: " + summary.text)
	await create_timer(CombatDiceRollView.HOLD_TIME + 0.1).timeout

	_test_grades()
	await _test_ability_icon_in_view(view, ally, play)
	await _test_overhead(battle, view, ally, play)
	await _test_animation(view, ally, play, finished)
	await _test_absolute_sound(view, ally, play, finished)
	await _test_overlapping_rolls(actions, view, ally, play, finished)
	await _test_skip(battle, view, ally, play, finished)

	_check(actions.dice.state == dice_state, "화면 연출은 게임의 주사위 순서와 저장 상태를 바꾸지 않는다")
	current_scene.queue_free()
	await process_frame


## 능력치 아이콘(#795): CombatDiceRoll.ability가 지정되면 기준값 왼쪽에 12 논리px 아이콘을 두고, 둘을 한 묶음으로 가운데에 맞춘다.
func _test_ability_icon_in_view(view: CombatDiceRollView, ally: CombatUnit, play: Callable) -> void:
	var target: Label = view.get_node("Target") as Label
	var roll: CombatDiceRoll = CombatDiceRoll.hit(ally, 20, _result([14], 14, 17, true), 3, 12, CombatUnit.Ability.STRENGTH)
	_check(roll.ability == CombatUnit.Ability.STRENGTH, "CombatDiceRoll.ability 필드에 능력치가 저장된다")
	play.call(roll)
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	var origin: Vector2 = view.get("_origin")
	var icon_rect: Rect2 = view.call("_ability_icon_rect", origin) as Rect2
	var text_width: float = target.get_minimum_size().x
	var text_left: float = target.position.x + (target.size.x - text_width) * 0.5
	_check(view.call("_ability_icon") == CombatUnit.ability_icon(CombatUnit.Ability.STRENGTH)
		and icon_rect.size == Vector2(12, 12) and icon_rect.end.x <= text_left
		and absf((icon_rect.position.x + text_left + text_width) * 0.5 - (origin.x + (view.get("_panel") as Vector2).x * 0.5)) <= 1.0
		and icon_rect.end.y <= origin.y + CombatDiceRollView.GOAL_ROW_HEIGHT
		and (view.get("_backdrop_rect") as Rect2).encloses(icon_rect),
		"기준값 왼쪽에 12 논리px 능력치 아이콘을 두고 함께 가운데에 맞춘다: icon=%s text=%s" % [icon_rect, text_left])
	await _until_hidden(view)


## 남아 있던 결과 창이 스스로 사라질 때까지 기다린다.
func _until_hidden(view: CombatDiceRollView) -> void:
	for _frame: int in range(1200):
		if not view.visible:
			return
		await process_frame
	_check(false, "결과 창이 스스로 사라지지 않는다")


## 머리 위 표시: 유닛과 카메라를 따라가고, 유닛이 화면 밖이면 정해진 자리에 이름과 함께 보이며, 돌아오면 머리 위로 간다.
func _test_overhead(battle: Node2D, view: CombatDiceRollView, ally: CombatUnit, play: Callable) -> void:
	var camera: CombatCamera = battle.get("camera") as CombatCamera
	var summary: Label = view.get_node("Summary") as Label
	var screen: Rect2 = view.get_viewport_rect()
	# 머리 위가 턴 순서 띠에 걸리지 않게 조금 내려 세운다.
	var stood: Vector2 = ally.position
	ally.position += Vector2(0.0, 40.0)
	play.call(CombatDiceRoll.save(ally, 20, _result([9], 9, 12, true), 3, tr("DC"), 12))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	# 자리만 보는 검사라 결과 창이 그사이 사라지지 않게 잡아 둔다.
	view.set("_tumbling", true)
	var head: Vector2 = view.get("_head")
	var panel: Vector2 = view.get("_panel")
	_check(head.is_finite() and not view.get("_offscreen") and (view.call("_pointer_points") as PackedVector2Array).is_empty()
		and view.get("_origin") == CombatDiceRollView.panel_origin(head, panel, screen),
		"아군 내성굴림은 그 유닛의 머리 위 점에 패널을 둔다: " + str(head))
	camera.zoom_at(Vector2(100, 100), 1)
	camera.finish_zoom()
	await process_frame
	await process_frame
	var zoomed: Vector2 = view.get("_head")
	_check(zoomed != head and zoomed == ally.get_global_transform_with_canvas() * (
		Vector2(0.0, ally.floor_offset_y + ally.get_status_label_y() - CombatDiceRollView.HEAD_RISE)) - Vector2(0.0, CombatDiceRollView.OVERHEAD_GAP),
		"카메라를 확대하면 패널이 다시 유닛 머리 위로 따라간다: %s → %s" % [head, zoomed])
	camera.reset()
	await process_frame
	var home: Vector2 = ally.position
	ally.position = home + Vector2(5000.0, 0.0)
	await process_frame
	var spot: Vector2 = view.get("_origin")
	_check(view.get("_offscreen") == true
		and spot == CombatDiceRollView.panel_origin(Vector2.INF, panel, screen)
		and summary.text.begins_with(ally.get_display_name() + " · "),
		"유닛이 화면 밖이면 정해진 자리에 유닛 이름과 함께 보인다: %s %s" % [spot, summary.text])
	var saved_summary: String = view.get("_summary_text")
	view.call("_measure_reserved")
	_check(summary.get_theme_color("font_color") == CombatDiceRollView.NEUTRAL_COLOR,
		"자리를 재고 나면 글자색을 굴리는 모습으로 되돌린다")
	view.set("_offscreen", true)
	view.set("_summary_text", "아주 긴 판정 문구가 들어가는 경우  +12")
	await process_frame
	var off_backdrop: Rect2 = view.get("_backdrop_rect")
	_check(summary.size.x > panel.x
		and absf(summary.position.x + summary.size.x * 0.5 - (spot.x + panel.x * 0.5)) <= 1.0
		and off_backdrop.position.x <= summary.position.x
		and off_backdrop.end.x >= summary.position.x + summary.size.x,
		"패널보다 긴 요약 글자도 패널 가운데에 놓이고 배경 패널 안에 들어간다(#727): summary=%s/%s backdrop=%s"
			% [summary.position, summary.size, off_backdrop])
	view.set("_summary_text", saved_summary)
	ally.position = home
	await process_frame
	_check(view.get("_offscreen") == false and not summary.text.begins_with(ally.get_display_name() + " · ")
		and view.get("_origin") != spot, "카메라나 유닛이 돌아와 화면 안이 되면 다시 머리 위로 간다")
	var current_head: Vector2 = view.get("_head")
	var canvas_scale_y: float = maxf(0.001, absf(ally.get_global_transform_with_canvas().get_scale().y))
	ally.position = home + Vector2(0.0, (screen.end.y - 1.0 - current_head.y) / canvas_scale_y)
	await process_frame
	var bottom_backdrop: Rect2 = view.get("_backdrop_rect")
	_check(view.get("_offscreen") == true and screen.encloses(bottom_backdrop),
		"화면 하단 근처에서 배경 아래 여백이 잘리면 화면 밖 자리로 옮긴다(#727): screen=%s head=%s backdrop=%s"
			% [screen, view.get("_head"), bottom_backdrop])
	var canvas_scale_x: float = maxf(0.001, absf(ally.get_global_transform_with_canvas().get_scale().x))
	view.set("_summary_text", "아주 긴 판정 문구가 화면 왼쪽 경계를 넘는 경우  +12")
	ally.position = home + Vector2((screen.position.x + 100.0 - current_head.x) / canvas_scale_x, 0.0)
	await process_frame
	var resting: Vector2 = view.get("_origin")
	view.set("_lift", 1)
	await process_frame
	_check(view.get("_offscreen") == false and view.get("_origin") == resting and screen.encloses(view.get("_backdrop_rect")),
		"긴 요약이 머리 위에 안 들어가면 유닛 옆에 두고, 페이드 떠오름 중에도 그 자리를 유지한다(#727)")
	view.set("_lift", 0)
	view.set("_summary_text", saved_summary)
	ally.position = home
	await process_frame
	# 머리 위가 HUD에 걸리면 유닛 옆으로 비키고, HUD를 덮지 않는다.
	var usual: Callable = view.obstacles
	var over: Rect2 = view.get("_backdrop_rect")
	view.obstacles = func() -> Array[Rect2]: return [over] as Array[Rect2]
	await process_frame
	var beside: Rect2 = view.get("_backdrop_rect")
	_check(view.get("_offscreen") == false and not beside.intersects(over) and screen.encloses(beside)
		and (beside.position.x > current_head.x or beside.end.x < current_head.x),
		"머리 위가 가렸으면 판정 창을 유닛 옆에 둔다: over=%s beside=%s head=%s" % [over, beside, current_head])
	# 명중굴림은 근접이든 원거리든 겨눈 쪽의 반대편에 두어 맞는 대상과 피해 숫자, 날아가는 화살을 덮지 않는다. 내성굴림은 머리 위가 먼저다.
	var melee: CombatUnit.Kind = ally.kind
	var faced: bool = ally.facing_left
	var aimed: CombatDiceRoll = CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12)
	view.obstacles = usual
	for case: Array in [[melee, false, -1.0], [melee, true, 1.0], [CombatUnit.Kind.ARCHER, false, -1.0], [CombatUnit.Kind.ARCHER, true, 1.0]]:
		ally.kind = case[0]
		ally.facing_left = case[1]
		view.set("_behind", CombatDiceRollView._behind_side(aimed))
		await process_frame
		var side_box: Rect2 = view.get("_backdrop_rect")
		_check(view.get("_beside") and signf(side_box.get_center().x - current_head.x) == case[2],
			"판정 창이 서는 쪽(직업, 왼쪽을 봄, 기대): %s %s" % [case, side_box])
	_check(CombatDiceRollView._behind_side(view.get("_roll")) == 0.0, "내성굴림은 겨눈 쪽이 없다")
	# 창이 사라지는 동안 유닛이 돌아서도 창은 건너뛰지 않는다.
	ally.facing_left = false
	await process_frame
	var kept_box: Rect2 = view.get("_backdrop_rect")
	_check(kept_box.get_center().x > current_head.x, "굴린 뒤 유닛이 돌아서도 판정 창은 자리를 지킨다: %s" % kept_box)
	ally.kind = melee
	ally.facing_left = faced
	view.set("_behind", 0.0)
	await process_frame
	# 옆도 모두 가렸으면 정해진 자리로 가고, 그 자리도 가렸으면 아래로 내린다.
	var wall: Rect2 = Rect2(0, 0, screen.size.x, screen.size.y - 110.0)
	view.obstacles = func() -> Array[Rect2]: return [wall] as Array[Rect2]
	await process_frame
	var spot_rect: Rect2 = view.get("_backdrop_rect")
	_check(view.get("_offscreen") == true and not spot_rect.intersects(wall) and screen.encloses(spot_rect),
		"옆에도 자리가 없으면 비는 곳까지 내린 정해진 자리에 둔다: %s" % spot_rect)
	view.set("_tumbling", false)
	# 화면 오른쪽 끝이라 왼쪽에 둔 판정 창은 굴리는 눈과 결과 글자가 바뀌어도 옆으로 튀지 않는다.
	ally.facing_left = false
	view.obstacles = usual
	await _until_hidden(view)
	ally.position = home + Vector2((screen.end.x - 30.0 - current_head.x) / canvas_scale_x, 0.0)
	var spots: Dictionary[Vector2, bool] = {}
	var spans: Dictionary[Vector2, bool] = {}
	for result: CombatChecks.RollResult in [_result([14], 14, 17, true), _result([6], 6, 9, false, CombatChecks.Face.ABSOLUTE_FAILURE)]:
		play.call(CombatDiceRoll.hit(ally, 20, result, 3, 12))
		_check(summary.get_theme_color("font_color") == CombatDiceRollView.NEUTRAL_COLOR, "굴리는 동안 글자색은 결과를 알리지 않는다")
		while view.visible and view.modulate.a == 1.0:
			spots[view.get("_origin")] = true
			var shown: Rect2 = view.get("_backdrop_rect")
			spans[Vector2(shown.position.x, shown.end.x)] = true
			await process_frame
	_check(spots.size() == 1 and (spots.keys()[0] as Vector2).x < screen.end.x - 30.0 - (view.get("_panel") as Vector2).x * 0.5
		and screen.encloses(view.get("_backdrop_rect")), "옆에 둔 판정 창은 어떤 결과든 굴릴 때부터 한자리에 있다: %s" % [spots.keys()])
	var near: float = (view.get("_head") as Vector2).x - CombatDiceRollView.BESIDE_GAP * canvas_scale_x
	_check(spans.size() == 1 and absf((spans.keys()[0] as Vector2).y - near) <= 1.0,
		"옆에 둔 판정 창은 폭이 그대로이고 유닛 바로 옆에 붙어 있다: %s, 유닛 쪽 끝 %s" % [spans.keys(), near])
	# 굴림을 시작할 때 쏘는 유닛이 본 쪽으로 자리를 정한다.
	ally.position = home
	ally.kind = CombatUnit.Kind.ARCHER
	ally.facing_left = false
	play.call(CombatDiceRoll.hit(ally, 20, _result([14], 14, 17, true), 3, 12))
	await process_frame
	_check(view.get("_beside") == true and (view.get("_backdrop_rect") as Rect2).end.x < (view.get("_head") as Vector2).x,
		"궁수가 오른쪽으로 쏘면 판정 창은 왼쪽에 뜬다: %s" % view.get("_backdrop_rect"))
	await _until_hidden(view)
	ally.kind = melee
	ally.facing_left = faced
	# 실제 전투에서 위쪽 HUD 바로 아래에 선 유닛의 굴림은 HUD를 덮지 않는다. 장애물을 바꾸지 않아 전투 화면의 연결도 함께 본다.
	var hud: CombatTurnHud = battle.get("hud") as CombatTurnHud
	var bar: Rect2 = (hud.get_node("OrderScroll") as Control).get_global_rect()
	# 유닛 정보 창은 보이는 유닛에 따라 높이가 달라 판정 창을 더 내릴 수 있다. 여기서는 순서 바만 보려고 접는다.
	hud.set_stats_expanded(false)
	await process_frame
	ally.position = home + (Vector2(bar.get_center().x, bar.end.y + 4.0) - current_head) / Vector2(canvas_scale_x, canvas_scale_y)
	play.call(CombatDiceRoll.hit(ally, 20, _result([14], 14, 17, true), 3, 12))
	await process_frame
	await process_frame
	var points: PackedVector2Array = view.call("_pointer_points")
	var shown_box: Rect2 = view.get("_backdrop_rect")
	var unit_x: float = (view.get("_head") as Vector2).x
	_check(points.size() == 3 and absf(points[0].y - (view.get("_body") as Vector2).y) <= 1.0
		and signf(points[0].x - points[1].x) == signf(unit_x - shown_box.get_center().x),
		"옆에 둔 판정 창의 삼각형은 유닛 쪽 변에서 몸 가운데를 가리킨다: %s" % points)
	var clear: Rect2 = view.get("_backdrop_rect")
	_check(view.get("_beside") == true and hud.panel_rects().has(bar)
		and not hud.panel_rects().any(func(panel: Rect2) -> bool: return panel.intersects(clear)),
		"턴 순서 띠 아래 유닛의 판정 창은 HUD를 피해 옆에 뜬다: 창 %s, 띠 %s" % [clear, bar])
	await _until_hidden(view)
	# 가림막 바로 아래에 붙은 창이 사라지며 떠올라도 가림막을 덮지 않는다. 가장 높은 자리는 여유가 큰 성공이다.
	play.call(CombatDiceRoll.hit(ally, 20, _result([19], 19, 22, true), 3, 12))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	var lid: Rect2 = Rect2(0.0, 0.0, screen.size.x, (view.get("_body") as Vector2).y - 6.0)
	view.obstacles = func() -> Array[Rect2]: return [lid] as Array[Rect2]
	view.set("_lift", CombatDiceRollView.LIFT_MAX)
	await process_frame
	await process_frame
	var risen: Rect2 = view.get("_backdrop_rect")
	_check(view.get("_beside") == true and not risen.intersects(lid) and risen.position.y - lid.end.y <= 1.0,
		"가림막 아래에 붙은 판정 창은 떠올라도 가림막을 덮지 않는다: 창 %s, 가림막 %s" % [risen, lid])
	view.obstacles = usual
	await _until_hidden(view)
	play.call(CombatDiceRoll.hit(ally, 20, _result([6], 6, 9, false, CombatChecks.Face.ABSOLUTE_FAILURE), 3, 12))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	var ink_top: float = summary.position.y + (summary.size.y - summary.get_theme_font_size("font_size")) * 0.5
	_check(summary.text == CombatDiceRollView.grade_word(CombatDiceRollView.Grade.ABSOLUTE_FAILURE)
		and ink_top >= (view.get("_origin") as Vector2).y + CombatDiceRollView.GOAL_ROW_HEIGHT + CombatDiceRollView.DIE_SIZE - 1.0,
		"절대면의 글자는 주사위를 덮지 않음: 글자 윗변 %s" % ink_top)
	await _until_hidden(view)
	ally.position = stood
	await process_frame


## 굴림·결과·사라짐 애니메이션(#626): 프레임이 넘어가고, 효과가 결과 표시 안에 끝나며, 떠오름은 정수이고,
## 4배속에서 같은 굴림이 약 1/4 시간에 끝난다.
func _test_animation(view: CombatDiceRollView, ally: CombatUnit, play: Callable, finished: Array[bool]) -> void:
	var frames: Dictionary[int, bool] = {}
	play.call(CombatDiceRoll.hit(ally, 20, _result([6], 6, 9, false), 3, 12))
	var started: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < int(CombatDiceRollView.TUMBLE_TIME * 1000.0) - 30:
		frames[view.get("_frame") as int] = true
		await process_frame
	_check(frames.size() > 1, "굴리는 동안 굴림 프레임이 넘어간다: " + str(frames.keys()))
	# 굴림이 멈추고 효과가 끝난 뒤, 결과 표시 시간이 끝나기 전.
	await create_timer(0.38).timeout
	var resting: Vector2 = view.get("_origin")
	await process_frame
	_check(view.get("_settled_elapsed") as float >= CombatDiceRollView.EFFECT_TIME
		and view.get("_origin") == resting
		and view.get("_lift") == 0 and view.modulate.a == 1.0,
		"효과가 끝나도 패널은 제자리에 있고 떠오르지 않는다")
	var lifts: Dictionary[int, bool] = {}
	for _frame: int in range(240):
		if finished[0]:
			break
		await process_frame
	started = Time.get_ticks_msec()
	while view.visible and Time.get_ticks_msec() - started < 3000:
		lifts[view.get("_lift") as int] = true
		await process_frame
	var all_in_range: bool = true
	for lift: int in lifts:
		all_in_range = all_in_range and lift >= 0 and lift <= CombatDiceRollView.LIFT_MAX
	_check(all_in_range and lifts.keys().max() == CombatDiceRollView.LIFT_MAX and not view.visible and view.get("_lift") == CombatDiceRollView.LIFT_MAX,
		"사라지는 동안 0~2 논리px 정수로 떠오르고 숨긴다: " + str(lifts.keys()))
	play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	while not (view.visible and view.modulate.a < 1.0):
		await process_frame
	# 페이드 중에 새 굴림이 오면 떠오름도 0으로 돌아온다.
	play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	await process_frame
	_check(view.get("_lift") == 0 and view.modulate.a == 1.0, "페이드를 끊는 새 굴림은 떠오름도 0으로 돌린다")
	await _until_hidden(view)
	# 4배속: 같은 굴림이 게임 시간으로 같은 길이이므로 실제 시간은 약 1/4이다.
	Engine.time_scale = 4.0
	var fast_frames: Dictionary[int, bool] = {}
	finished[0] = false
	play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	started = Time.get_ticks_msec()
	while not finished[0] and Time.get_ticks_msec() - started < 3000:
		fast_frames[view.get("_frame") as int] = true
		await process_frame
	var real_ms: int = Time.get_ticks_msec() - started
	Engine.time_scale = 1.0
	_check(finished[0] and real_ms < 500 and fast_frames.size() > 1,
		"4배속에서 한 굴림이 약 1/4 시간에 끝나고 프레임도 넘어간다: %d ms, 프레임 %s" % [real_ms, str(fast_frames.keys())])
	await _until_hidden(view)


## 클릭·Space·확인 키로 넘기기: 굴림을 기다리는 동안의 누름은 결과를 바로 보이고 때리게 할 뿐, 다음 명령이나 버튼으로 새지 않는다.
func _test_skip(battle: Node2D, view: CombatDiceRollView, ally: CombatUnit, play: Callable, finished: Array[bool]) -> void:
	var actions: CombatActions = battle.get("actions") as CombatActions
	var camera: CombatCamera = battle.get("camera") as CombatCamera
	var clicks: Array[int] = [0]
	camera.map_clicked.connect(func(_event: InputEventMouseButton) -> void: clicks[0] += 1)
	var press: Callable = func(event: InputEvent, pressed: bool) -> void:
		event.set("pressed", pressed)
		root.push_input(event)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(4.0, 200.0)
	click.global_position = click.position
	var space: InputEventKey = InputEventKey.new()
	space.keycode = KEY_SPACE
	var enter: InputEventKey = InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	for event: InputEvent in [click, space, enter]:
		var button: Button = Button.new()
		var pressed_count: Array[int] = [0]
		button.position = Vector2(600.0, 340.0)
		button.pressed.connect(func() -> void: pressed_count[0] += 1)
		view.get_parent().add_child(button)
		button.grab_focus()
		actions.busy = true
		play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
		await process_frame
		var started: int = Time.get_ticks_msec()
		press.call(event, true)
		press.call(event, false)
		while not finished[0] and Time.get_ticks_msec() - started < 3000:
			await process_frame
		var waited: int = Time.get_ticks_msec() - started
		_check(finished[0] and waited < int(CombatDiceRollView.TUMBLE_TIME * 1000.0) and view.visible and view.modulate.a == 1.0
			and not (view.get_node("Summary") as Label).text.is_empty(),
			"%s: 굴리는 중에 누르면 바로 결과가 나오고 때리며, 결과 창은 남는다: %d ms" % [event.as_text(), waited])
		_check(clicks[0] == 0 and pressed_count[0] == 0, "%s: 넘긴 누름은 맵 클릭이나 버튼으로 새지 않는다: %s %s" % [event.as_text(), clicks, pressed_count])
		actions.busy = false
		button.free()
		await _until_hidden(view)
	# 굴림이 끝난 뒤의 누름은 남은 창만 거두고 원래 쓰임으로 이어진다.
	play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	while not finished[0]:
		await process_frame
	press.call(click, true)
	press.call(click, false)
	await create_timer(CombatDiceRollView.FADE_TIME + 0.1).timeout
	_check(clicks[0] == 1 and not view.visible, "굴림이 끝난 뒤의 클릭은 결과 창을 거두고 맵에도 닿는다: %s" % [clicks])


## 판정 단어는 규칙의 성공/실패를 따르고, 크게 넘기거나 아깝게 모자라도 같다. 절대면만 따로 부른다.
func _test_grades() -> void:
	var cases: Array = [
		# [총합, 성공, 절대면, 기대 등급, 이름]
		[17, true, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.SUCCESS, "여유 +5"],
		[16, true, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.SUCCESS, "여유 +4"],
		[14, true, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.SUCCESS, "여유 +2"],
		[13, true, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.SUCCESS, "여유 +1"],
		[12, true, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.SUCCESS, "여유 0"],
		[11, false, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.FAILURE, "여유 -1"],
		[10, false, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.FAILURE, "여유 -2"],
		[8, false, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.FAILURE, "여유 -4"],
		[7, false, CombatChecks.Face.NORMAL, CombatDiceRollView.Grade.FAILURE, "여유 -5"],
		[3, true, CombatChecks.Face.ABSOLUTE_SUCCESS, CombatDiceRollView.Grade.ABSOLUTE_SUCCESS, "절대성공은 여유와 무관"],
		[40, false, CombatChecks.Face.ABSOLUTE_FAILURE, CombatDiceRollView.Grade.ABSOLUTE_FAILURE, "절대실패는 여유와 무관"],
	]
	for entry: Array in cases:
		var result: CombatChecks.RollResult = _result([entry[0] - 3], entry[0] - 3, entry[0], entry[1], entry[2])
		_check(CombatDiceRollView.grade(result) == entry[3], "등급: " + str(entry[4]))
	var absolute_result: CombatChecks.RollResult = _result([24], 24, 27, true, CombatChecks.Face.ABSOLUTE_SUCCESS)
	var normal_result: CombatChecks.RollResult = _result([9], 9, 12, true)
	var hit_absolute: CombatDiceRoll = CombatDiceRoll.hit(null, 20, absolute_result, 3, 30)
	var save_absolute: CombatDiceRoll = CombatDiceRoll.save(null, 20, absolute_result, 3, tr("DC"), 10)
	_check(CombatDiceRollView.hold_time(hit_absolute) == CombatDiceRollView.ABSOLUTE_HIT_HOLD_TIME
		and CombatDiceRollView.hold_time(CombatDiceRoll.hit(null, 20, normal_result, 3, 12)) == CombatDiceRollView.HOLD_TIME
		and CombatDiceRollView.hold_time(save_absolute) == CombatDiceRollView.HOLD_TIME
		and is_equal_approx(CombatDiceRollView.HOLD_TIME, 0.8)
		and is_equal_approx(CombatDiceRollView.ABSOLUTE_HIT_HOLD_TIME, 1.1)
		and is_equal_approx(CombatDiceRollView.release_time(hit_absolute), 0.45)
		and is_equal_approx(CombatDiceRollView.release_time(save_absolute), 0.3)
		and is_equal_approx(CombatDiceRollView.linger_time(hit_absolute), 1.9)
		and is_equal_approx(CombatDiceRollView.linger_time(save_absolute), 1.6),
		"때리기까지 0.3초(명중 절대면 0.45초), 다음 굴림이 와도 0.8초(1.1초), 없으면 1.6초(1.9초) 남는다. 명중굴림의 절대면만 늘어난다(#727)")
	var absolute_failure: CombatChecks.RollResult = _result([6], 6, 9, false, CombatChecks.Face.ABSOLUTE_FAILURE)
	_check(CombatDiceRollView.ducks_music(hit_absolute)
		and CombatDiceRollView.ducks_music(CombatDiceRoll.hit(null, 20, absolute_failure, 3, 2))
		and not CombatDiceRollView.ducks_music(CombatDiceRoll.hit(null, 20, normal_result, 3, 12))
		and not CombatDiceRollView.ducks_music(save_absolute),
		"배경음은 명중굴림의 절대성공·절대실패에서만 낮춘다")


## 절대성공과 절대실패는 보통 성공·실패 소리 대신 제 소리만 낸다.
func _test_absolute_sound(view: CombatDiceRollView, ally: CombatUnit, play: Callable, finished: Array[bool]) -> void:
	var names: Array[String] = ["SuccessSound", "FailureSound", "AbsoluteSuccessSound", "AbsoluteFailureSound"]
	for result: CombatChecks.RollResult in [_result([20], 20, 23, true, CombatChecks.Face.ABSOLUTE_SUCCESS),
			_result([1], 1, 4, false, CombatChecks.Face.ABSOLUTE_FAILURE)]:
		finished[0] = false
		play.call(CombatDiceRoll.hit(ally, 20, result, 3, 12))
		await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
		var playing: Array[String] = names.filter(func(each: String) -> bool: return (view.get_node(each) as AudioStreamPlayer).playing)
		_check(playing == ["AbsoluteSuccessSound" if result.success else "AbsoluteFailureSound"], "절대면은 제 소리만 낸다: %s" % [playing])
		while not finished[0]:
			await process_frame
		await _until_hidden(view)


## 기다리지 않는 독 제거 둘이 연달아 오고 기다리는 명중굴림이 뒤따라도, 먼저 온 굴림부터 결과를 끝까지 보인다.
## 기다리지 않는 쪽은 바로 돌아오고, 기다리는 쪽은 앞 굴림이 닫힌 뒤 자기 연출까지 마치고 돌아온다.
func _test_overlapping_rolls(actions: CombatActions, view: CombatDiceRollView, ally: CombatUnit,
		play: Callable, finished: Array[bool]) -> void:
	var summary: Label = view.get_node("Summary") as Label
	var target: Label = view.get_node("Target") as Label
	for player_name: String in ["RollSound", "SuccessSound", "FailureSound", "AbsoluteSuccessSound", "AbsoluteFailureSound"]:
		_check((view.get_node(player_name) as AudioStreamPlayer).max_polyphony > 1,
			"%s는 겹쳐 재생해 앞 소리를 끊지 않는다" % player_name)
		_check((view.get_node(player_name) as AudioStreamPlayer).bus == GameSettings.BUS_SFX,
			"%s는 SFX 버스로 나간다" % player_name)
	var roll_stream: AudioStreamRandomizer = (view.get_node("RollSound") as AudioStreamPlayer).stream as AudioStreamRandomizer
	_check(roll_stream != null and roll_stream.streams_count == 3 and is_equal_approx(roll_stream.random_pitch, 1.06)
		and roll_stream.playback_mode == AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,
		"굴림 소리는 갈래 3개·높낮이 1.06·반복 없이 고름")
	for player_name: String in ["SuccessSound", "FailureSound", "AbsoluteSuccessSound", "AbsoluteFailureSound"]:
		_check((view.get_node(player_name) as AudioStreamPlayer).stream is AudioStreamOggVorbis,
			"%s는 신호음이라 OGG 그대로" % player_name)
	var limits: Dictionary = {"RollSound": CombatDiceRollView.TUMBLE_TIME, "SuccessSound": CombatDiceRollView.HOLD_TIME,
		"FailureSound": CombatDiceRollView.HOLD_TIME}
	for player_name: String in limits:
		var length: float = SoundVariants.longest((view.get_node(player_name) as AudioStreamPlayer).stream)
		_check(length > 0.0 and length <= float(limits[player_name]),
			"%s는 비어 있지 않고 표시 시간(%.2f초) 안에 끝난다: %.3f초" % [player_name, limits[player_name], length])
	actions.roll_animation.call(CombatDiceRoll.save(ally, 4, _result([3], 3, 4, true), 1, tr("DC"), 3))
	actions.roll_animation.call(CombatDiceRoll.save(ally, 4, _result([1], 1, 1, false), 0, tr("DC"), 3))
	play.call(CombatDiceRoll.hit(ally, 20, _result([9], 9, 12, true), 3, 12))
	await create_timer(CombatDiceRollView.TUMBLE_TIME + 0.1).timeout
	_check(summary.text == tr("성공") and summary.get_theme_color("font_color") == CombatDiceRollView.SUCCESS_COLOR
		and (view.get_node("SuccessSound") as AudioStreamPlayer).playing,
		"뒤 굴림이 와도 첫 굴림의 결과 숫자·색·결과음이 나온다: " + summary.text)
	await create_timer(CombatDiceRollView.HOLD_TIME).timeout
	_check(view.visible and view.modulate.a == 1.0 and target.text == "3 이상" and summary.text == "",
		"첫 결과가 닫힌 뒤 페이드를 기다리지 않고 두 번째 굴림을 굴린다: " + summary.text)
	await create_timer(CombatDiceRollView.TUMBLE_TIME).timeout
	_check(summary.text.ends_with(tr("실패")) and summary.get_theme_color("font_color") == CombatDiceRollView.FAILURE_COLOR
		and (view.get_node("FailureSound") as AudioStreamPlayer).playing,
		"두 번째 굴림도 결과 숫자·색·결과음이 나온다: " + summary.text)
	await create_timer(CombatDiceRollView.HOLD_TIME).timeout
	_check(view.visible and target.text == "AC 12" and not finished[0],
		"기다리는 명중굴림은 앞 굴림들이 닫힌 뒤 차례로 굴리고 아직 돌아오지 않는다: " + summary.text)
	# 뒤따르는 굴림이 없어 여유를 더 둔다. 뷰의 마지막 타이머가 이 타이머보다 늦게 만들어진다.
	await create_timer(CombatDiceRollView.TUMBLE_TIME + CombatDiceRollView.HOLD_TIME + 0.1).timeout
	_check(finished[0] and view.visible and view.modulate.a == 1.0, "명중굴림은 결과를 읽을 만큼 멈춘 뒤 창이 사라지기를 기다리지 않고 돌아온다")
	await _until_hidden(view)
	_check(not view.visible and view.modulate.a == 0.0, "페이드아웃이 끝나면 주사위 뷰를 숨긴다")
