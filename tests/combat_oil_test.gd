extends SceneTree
## 궁수 2a(#500)와 던지는 병(#1229): 기름 장판(생성·갱신·시전자 사후 유지), 점화와 속성 반응표, 미끌거림, 넘어짐, 기름병 던지기, 독안개 병, 물병, 저장.
## design.md의 「테스트할 seam」 목록만 다룬다.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var logs: Array[String] = []


const ScriptedDice = preload("res://tests/scripted_dice.gd")
const MonsterBaseline = preload("res://tests/monster_baseline.gd")

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("Combat oil: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


## 아군 궁수(3,4)·아군 전사(3,6), 적 전사(5,4)·적 궁수(7,4). 순서는 궁수, 전사, 적 전사, 적 궁수다.
func _fixture() -> Fixture:
	var f: Fixture = Fixture.new()
	var kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.ARCHER, CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR,
		CombatUnit.Kind.ARCHER]
	var cells: Array[Vector2i] = [Vector2i(3, 4), Vector2i(3, 6), Vector2i(5, 4), Vector2i(7, 4)]
	for index: int in range(4):
		var unit: CombatUnit = CombatUnit.new()
		unit.kind = kinds[index]
		unit.is_ally = index < 2
		unit.cell = cells[index]
		unit.hit_points = unit.get_max_hit_points()
		f.units.append(unit)
		_created.append(unit)
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(f.logs.append)
	return f


func _dice(values: Array[int], sides: Array[int]) -> ScriptedDice:
	return ScriptedDice.new(values, sides)


func _aim(action: String, cell: Vector2i) -> CombatActions.Command:
	var command: CombatActions.Command = CombatActions.Command.new()
	command.kind = CombatActions.Command.Kind.AIM
	command.action = action
	command.cell = cell
	return command


func _oil_cells(f: Fixture) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for ground: CombatGrounds.Ground in f.actions.get_grounds():
		if ground.kind == "oil":
			cells.append(ground.cell)
	return cells


func _grounds_of(f: Fixture, kind: String) -> int:
	return f.actions.get_grounds().filter(func(ground: CombatGrounds.Ground) -> bool: return ground.kind == kind).size()


## 한 칸짜리 기름 장판을 직접 둔다. 칸 하나만 필요한 검사에 쓴다.
func _single_oil(f: Fixture, cell: Vector2i, source: CombatUnit) -> void:
	f.actions.grounds.add(source, cell, "oil")


func _run() -> void:
	MonsterBaseline.learn_all_skills()
	_test_starting_range()
	MonsterBaseline.use_grown_dice()
	await _test_pure_rules()
	await _test_create_oil()
	await _test_ignite()
	await _test_touch_attribute()
	await _test_leaving_slip()
	await _test_entering_slip()
	await _test_forced_entry_slip()
	_test_slip_note()
	await _test_turn_start_release()
	await _test_fallen_limits_and_stand_up()
	_test_prone_has_available_action()
	await _test_fallen_agility_save()
	await _test_oil_clock()
	await _test_oil_throw()
	await _test_oil_bottle_item()
	await _test_fog_bottle()
	await _test_water_bottle()
	_test_water_rules()
	_test_bottle_save()
	await _test_fallen_fog()
	await _test_status_text()
	await _test_save()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat oil: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


## 반응표, 이어진 기름 칸, 3×3 모양(CombatGrounds)과 일어서기 비용(CombatActionRules).
func _test_pure_rules() -> void:
	_check(CombatGrounds.reaction("fire", "oil") == "ignite", "화염은 기름을 점화")
	_check(CombatGrounds.reaction("water", "oil") == "remove" and CombatGrounds.reaction("water", "burn") == "remove",
		"물은 기름과 불 장판을 지움")
	_check(CombatGrounds.reaction("fire", "burn") == "" and CombatGrounds.reaction("none", "oil") == ""
		and CombatGrounds.reaction("water", "fog") == "", "그 밖의 조합은 반응 없음")
	_check(CombatActionRules.standing_cost(6) == 3 and CombatActionRules.standing_cost(3) == 2 and CombatActionRules.standing_cost(5) == 3,
		"일어서기 비용은 최대 이동력의 절반을 올림")
	var square: Array[Vector2i] = CombatGrounds.square_cells(Vector2i(4, 4))
	_check(square.size() == 9 and square.all(func(cell: Vector2i) -> bool: return CombatGrid.distance(cell, Vector2i(4, 4)) <= 1),
		"병이 닿는 모양은 중심을 가운데로 한 3×3 9칸")
	var oil: Array[Vector2i] = [Vector2i(4, 4), Vector2i(4, 5), Vector2i(5, 5), Vector2i(7, 7)]
	var group: Array[Vector2i] = CombatGrounds.connected(Vector2i(4, 4), oil)
	_check(group.size() == 3 and Vector2i(7, 7) not in group and Vector2i(5, 5) in group,
		"점화 범위는 상하좌우로 이어진 기름 칸 전체")
	_check(CombatGrounds.connected(Vector2i(9, 9), oil).is_empty(), "기름이 아닌 칸은 이어진 범위가 없음")


## 생성, 갱신(같은 칸은 하나, 기간만 3), 물·막힌 칸 거부, 높이 차 밖 칸 제외.
func _test_create_oil() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	_check(f.actions.create_oil(archer, Vector2i(4, 4)), "기름병 던지기 장판 생성")
	_check(_grounds_of(f, "oil") == 9 and f.actions.get_grounds().all(func(ground: CombatGrounds.Ground) -> bool:
		return ground.kind != "oil" or (ground.turns_left == 3 and ground.source == archer)),
		"3×3 9칸에 3턴 기름, 시전자는 궁수")
	_check(f.units[0].status_effects.is_empty() and archer.fallen == false,
		"기름 생성은 점유 유닛에게 즉시 효과를 주지 않음")
	_check(f.actions.create_oil(f.units[1], Vector2i(4, 4)) and _grounds_of(f, "oil") == 9
		and f.actions.get_grounds()[0].source == archer, "같은 칸 갱신은 칸 하나를 유지하고 원 시전자를 유지")
	var w: Fixture = _fixture()
	w.actions.grid.water_cells = [Vector2i(4, 3)]
	_check(w.actions.create_oil(w.units[0], Vector2i(4, 3)) and _grounds_of(w, "oil") == 9
		and Vector2i(4, 3) in _oil_cells(w), "물 칸 중심에도 9칸 기름")
	var g: Fixture = _fixture()
	g.actions.grid.blocked_cells = [Vector2i(4, 3)]
	g.actions.grid.water_cells = [Vector2i(3, 4)]
	_check(g.actions.create_oil(g.units[0], Vector2i(4, 4)) and _grounds_of(g, "oil") == 8
		and Vector2i(3, 4) in _oil_cells(g) and Vector2i(4, 3) not in _oil_cells(g),
		"막힌 칸만 빼고 물 칸에는 기름")
	var p: Fixture = _fixture()
	p.actions.create_prop(Vector2i(4, 4), "crate")
	p.actions.create_prop(Vector2i(4, 5), "rock")
	_check(p.actions.oil_sites(Vector2i(4, 4)).size() == 7 and Vector2i(4, 4) not in p.actions.oil_sites(Vector2i(4, 4))
		and Vector2i(4, 5) not in p.actions.oil_sites(Vector2i(4, 4)), "oil_sites: 박스·바위 칸은 중심이어도 빠짐")
	_check(p.actions.create_oil(p.units[0], Vector2i(4, 4)) and _oil_cells(p).size() == 7
		and _oil_cells(p).all(func(cell: Vector2i) -> bool: return cell in p.actions.oil_sites(Vector2i(4, 4))),
		"소품 칸 중심이면 그 칸을 뺀 나머지에만 깔리고 oil_sites와 같음")
	var q: Fixture = _fixture()
	q.actions.grid.water_cells = [Vector2i(4, 4)]
	q.actions.grid.heights = {Vector2i(4, 5): 2}
	_check(q.actions.oil_sites(Vector2i(4, 4)).size() == 8 and Vector2i(4, 5) not in q.actions.oil_sites(Vector2i(4, 4))
		and q.actions.oil_sites(Vector2i(-1, 0)).is_empty(), "oil_sites: 물 칸 포함, 높이 차 2와 맵 밖 제외")
	var h: Fixture = _fixture()
	h.actions.grid.heights = {Vector2i(4, 5): 2}
	_check(h.actions.create_oil(h.units[0], Vector2i(4, 4)) and _grounds_of(h, "oil") == 8 and Vector2i(4, 5) not in _oil_cells(h),
		"높이 차 2 이상인 칸은 기름이 없음")
	_check(not h.actions.create_oil(h.units[0], Vector2i(-1, 0)), "맵 밖 중심은 거부")


## 점화: 이어진 기름 칸 전체가 타고, 그 칸 위 모든 유닛이 화상 2중첩, 물 칸을 제외한 불탄 칸에 불 장판 생성.
func _test_ignite() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	f.actions.create_oil(archer, Vector2i(4, 4))
	f.units[1].cell = Vector2i(4, 5)
	f.actions.create_ground(f.units[3], Vector2i(9, 9), "burn")
	_check(not f.actions.ignite(Vector2i(9, 9), archer) and _grounds_of(f, "oil") == 9,
		"기름이 없는 칸은 점화하지 않음")
	_check(f.actions.ignite(Vector2i(4, 4), archer) and _grounds_of(f, "oil") == 0,
		"점화하면 이어진 기름 칸이 모두 사라짐")
	_check([archer, f.units[1]].all(func(unit: CombatUnit) -> bool:
		return unit.burn_stacks == 2 and unit.burn_limit == 6 and unit.burn_turns == 3), "점화로 그 칸 위 유닛이 화상 2/6중첩 3턴")
	_check(_grounds_of(f, "burn") == 10,
		"점화한 기름 9칸에 불 장판이 생성되고 다른 칸의 기존 불 장판도 유지")
	var g: Fixture = _fixture()
	g.actions.create_oil(g.units[0], Vector2i(4, 4))
	g.actions.grid.water_cells = [Vector2i(3, 4)]
	g.actions.ignite(Vector2i(4, 4), g.units[0])
	_check(g.units[0].get_status_count("burn") == 0 and g.units[0].hit_points == g.units[0].get_max_hit_points(),
		"물 칸 위 유닛은 화상을 받지 않음")
	var w: Fixture = _fixture()
	w.actions.grid.water_cells = [Vector2i(4, 5)]
	w.actions.create_oil(w.units[0], Vector2i(4, 4))
	_check(Vector2i(4, 5) in _oil_cells(w) and w.actions.ignite(Vector2i(4, 4), w.units[0]) and _grounds_of(w, "oil") == 0,
		"물 칸의 기름도 이어진 기름과 함께 점화")
	_check(not w.actions.create_ground(w.units[0], Vector2i(4, 5), "burn") and _grounds_of(w, "burn") == 8
		and not w.actions.get_grounds().any(func(ground: CombatGrounds.Ground) -> bool: return ground.cell == Vector2i(4, 5)),
		"물 칸에는 불 장판이 생기지 않고 나머지 불탄 8칸에만 생김")
	# 불 장판이 기름 칸에 닿으면 점화하고 불탄 기름 칸에 불 장판을 남긴다.
	var h: Fixture = _fixture()
	h.actions.create_oil(h.units[0], Vector2i(4, 4))
	_check(h.actions.create_ground(h.units[3], Vector2i(4, 4), "burn") and _grounds_of(h, "oil") == 0
		and _grounds_of(h, "burn") == 9, "불 장판이 기름 칸에 생기면 점화하고 불탄 9칸에 불 장판이 남음")
	var k: Fixture = _fixture()
	k.actions.create_ground(k.units[3], Vector2i(4, 5), "burn")
	_check(k.actions.create_oil(k.units[0], Vector2i(4, 4)) and _grounds_of(k, "oil") == 0
		and _grounds_of(k, "burn") == 9, "불 장판 칸에 기름이 생기면 즉시 점화하고 불탄 9칸에 새 불 장판이 남음")
	await _test_fire_ground_supply_and_persistence()


## 실제 전투 경로(기름병 던지기 -> 화염 점화 -> 불 장판 생성 -> 진입 화상·물 속성 삭제·시전자 사후 유지).
func _test_fire_ground_supply_and_persistence() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(6, 4)
	_check(f.actions.throw_oil(archer, Vector2i(5, 4)), "기름병 던지기로 3×3 9칸 기름 장판 생성")
	# 장난스러운 화살(d6=5 화염)로 빈 기름 칸을 쏘아 점화한다.
	f.actions.dice = _dice([5], [6])
	_check(await f.actions.trick_arrow(archer, Vector2i(5, 4)) and _grounds_of(f, "oil") == 0
		and _grounds_of(f, "burn") == 9, "화염 속성 장난스러운 화살이 기름을 점화해 불 장판 9칸을 만듦")
	_check(f.logs.filter(func(message: String) -> bool: return "불 장판" in message or "→" in message) == ["%s 점화: 기름 9칸 → 불 9칸" % archer.get_display_name()],
		"점화는 사라진 기름과 생긴 불을 한 줄로 적음: " + str(f.logs))
	_check(enemy.get_status_count("burn") == 2, "점화 순간 기름 위 적은 화상 2중첩만 받고 불 장판 추가 화상은 없음")
	# 시전자가 쓰러져도 불 장판과 화상 상태 이상은 시계 슬롯으로 유지된다.
	f.actions.incapacitate(archer)
	_check(archer.hit_points == 0 and _grounds_of(f, "burn") == 9 and enemy.get_status_count("burn") == 2,
		"시전자 전투 불능 뒤에도 불 장판과 화상 상태 이상 유지")
	# 시전자가 쓰러진 뒤에도 다른 유닛이 살아 있는 불 장판에 들어가면 화상을 받는다.
	var walker: CombatUnit = f.turns.current_unit
	walker.cell = Vector2i(5, 6)
	walker.movement_left = 4
	f.actions.dice = _dice([], [])
	_check(await f.actions.move_to(walker, Vector2i(5, 5)) and walker.get_status_count("burn") == 1,
		"시전자 사후에도 살아 있는 불 장판 진입 시 화상 부여")
	# 쓰러진 시전자의 시계 슬롯이 두 번 지나면 불 장판이 만료된다.
	f.actions.dice = _dice([1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], [4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4])
	for turn: int in range(6):
		f.turns.end_turn()
	_check(_grounds_of(f, "burn") == 0 and f.logs.filter(func(message: String) -> bool: return "불 장판 종료" in message)
		== ["%s 불 장판 종료: 9칸" % archer.get_display_name()],
		"쓰러진 시전자의 시계 슬롯 두 번째 순서에 불 장판 만료, 로그는 한 줄: " + str(f.logs))


## 속성 반응표를 칸에 적용: 화염은 기름을 점화, 물은 닿은 칸의 기름·불 장판만 지운다.
func _test_touch_attribute() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	f.actions.create_oil(archer, Vector2i(4, 4))
	f.actions.create_ground(f.units[3], Vector2i(9, 9), "burn")
	_check(f.actions.touch_attribute(Vector2i(4, 4), "water", archer) and _grounds_of(f, "oil") == 8,
		"물 속성은 닿은 칸의 기름만 지움(이웃 칸은 그대로)")
	_check(f.actions.touch_attribute(Vector2i(9, 9), "water", archer) and _grounds_of(f, "burn") == 0,
		"물 속성은 닿은 칸의 불 장판을 지움")
	_check(not f.actions.touch_attribute(Vector2i(9, 0), "fire", archer) and not f.actions.touch_attribute(Vector2i(3, 4), "none", archer),
		"반응이 없는 칸·속성은 아무것도 바꾸지 않음")
	_check(f.actions.touch_attribute(Vector2i(3, 4), "fire", archer) and _grounds_of(f, "oil") == 0
		and archer.get_status_count("burn") == 2, "화염 속성은 둘러 이어진 나머지 8칸을 모두 점화")


## 떠나기 굴림은 기회 공격보다 먼저 한다. 실패하면 이동이 취소되고 칸을 떠나지 않는다.
func _test_leaving_slip() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	_single_oil(f, Vector2i(3, 4), archer)
	f.actions.dice = _dice([1], [20])
	_check(await f.actions.move_to(archer, Vector2i(3, 2)) and archer.cell == Vector2i(3, 4)
		and archer.movement_left == 4 and archer.fallen and archer.oil_slipped,
		"떠나기 굴림 실패: 칸을 떠나지 않고 이동력도 쓰지 않으며 넘어짐")
	_check(f.logs.any(func(message: String) -> bool: return "넘어짐" in message), "넘어짐을 로그에 남김")
	# 떠나기 성공 뒤 다음 칸이 기름이어도 같은 턴에는 굴리지 않는다(기름 장판 전체에 1회).
	var g: Fixture = _fixture()
	var walker: CombatUnit = g.units[0]
	_single_oil(g, Vector2i(3, 4), walker)
	_single_oil(g, Vector2i(3, 3), walker)
	g.actions.dice = _dice([10], [20])
	_check(await g.actions.move_to(walker, Vector2i(3, 2)) and walker.cell == Vector2i(3, 2)
		and not walker.fallen and walker.movement_left == 2,
		"떠나기 성공은 이동을 진행하고, 이어서 기름 칸을 밟아도 두 번째로 굴리지 않음")
	# 주변의 적이 기회 공격을 할 수 있어도 떠나기 굴림을 먼저 하고, 실패하면 칸을 떠나지 않아 기회 공격이 없다.
	# 준비한 주사위는 미끌거림 1개뿐이라 기회 공격을 굴리면 주사위 부족으로 실패한다.
	var h: Fixture = _fixture()
	var leaver: CombatUnit = h.units[0]
	h.units[2].cell = Vector2i(4, 4)
	_single_oil(h, Vector2i(3, 4), leaver)
	h.actions.dice = _dice([1], [20])
	_check(await h.actions.move_to(leaver, Vector2i(3, 2)) and leaver.cell == Vector2i(3, 4) and leaver.fallen
		and h.units[2].reaction_left == 1, "주변에 적이 있어도 떠나기 굴림이 먼저이고, 실패하면 기회 공격이 없음")


## 들어가기 굴림: 실패하면 그 칸에서 넘어지고 이동은 그 칸에서 멈춘다. 걸음 1칸 비용은 쓴다.
func _test_entering_slip() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	_single_oil(f, Vector2i(3, 3), archer)
	f.actions.dice = _dice([1], [20])
	_check(await f.actions.move_to(archer, Vector2i(3, 2)) and archer.cell == Vector2i(3, 3)
		and archer.fallen and archer.movement_left == 3 and archer.oil_slipped,
		"들어가기 실패: 기름 칸에서 넘어지고 이동 정지, 걸음 1칸 비용")
	var g: Fixture = _fixture()
	_single_oil(g, Vector2i(3, 3), g.units[0])
	g.actions.dice = _dice([10], [20])
	_check(await g.actions.move_to(g.units[0], Vector2i(3, 2)) and g.units[0].cell == Vector2i(3, 2)
		and not g.units[0].fallen, "들어가기 성공은 이동을 계속함")
	_check(_oil_cells(g).size() == 1, "기름 칸 밖의 다른 기름은 그대로")


## 걷기 미리보기 안내: 이번 걷기에서 미끌거림을 굴리게 되면 실제 DC를 한 줄로 보인다.
func _test_slip_note() -> void:
	var expected: String = "기름 장판: 솜씨 내성 %d 이상" % CombatGrounds.SLIP_DC
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	var path: Array[Vector2i] = [Vector2i(3, 3), Vector2i(3, 2)]
	_check(f.actions.slip_note(archer, path).is_empty(), "기름이 없으면 안내 없음")
	_single_oil(f, Vector2i(3, 3), archer)
	_check(f.actions.slip_note(archer, path) == expected, "경로가 기름 칸에 들어가면 안내: " + f.actions.slip_note(archer, path))
	_check(f.actions.slip_note(archer, [Vector2i(2, 4), Vector2i(2, 5)]).is_empty(), "경로가 기름을 지나지 않으면 안내 없음")
	_check(f.actions.slip_note(archer, []).is_empty(), "빈 경로는 안내 없음")
	archer.oil_slipped = true
	_check(f.actions.slip_note(archer, path).is_empty(), "이번 턴에 이미 굴렸으면 안내 없음")
	var g: Fixture = _fixture()
	var walker: CombatUnit = g.units[0]
	_single_oil(g, walker.cell, walker)
	_check(g.actions.slip_note(walker, [Vector2i(3, 3), Vector2i(3, 2)]) == expected, "출발 칸이 기름이면 떠나기 안내")
	_single_oil(g, Vector2i(3, 3), walker)
	_check(g.actions.slip_note(walker, [Vector2i(3, 3), Vector2i(3, 2)]) == expected, "기름에서 기름으로 가도 한 줄")


## 강제 이동 착지는 진입 굴림만 한다(떠나기 없음).
func _test_forced_entry_slip() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	_single_oil(f, Vector2i(3, 4), archer)
	f.actions.dice = _dice([], [])
	f.actions.grounds.apply_to_unit(archer, false)
	_check(not archer.fallen and not archer.oil_slipped, "가만히 서 있는 것은 굴리지 않음")
	f.actions.dice = _dice([1], [20])
	f.actions.grounds.apply_to_unit(archer, true)
	_check(archer.fallen and archer.oil_slipped, "강제 이동으로 기름 칸에 들어가면 진입 굴림 실패 시 넘어짐")


## 자기 실제 턴 시작: 넘어짐 자동 해제(굴림·비용 없음)와 미끌거림 1회 기록 초기화. 기름 칸에 서 있어도 굴리지 않는다.
func _test_turn_start_release() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	_single_oil(f, Vector2i(3, 4), archer)
	archer.fallen = true
	archer.oil_slipped = true
	f.actions.dice = _dice([], [])
	f.actions.status_clock.on_turn_started(archer)
	_check(not archer.fallen and not archer.oil_slipped and archer.movement_left == 4,
		"자기 턴 시작에 넘어짐과 기름 기록을 비용 없이 해제")


## 넘어짐 중에는 행동·보조 행동·반응을 쓸 수 없고, 이동 시도는 일어서기 비용을 먼저 낸다.
func _test_fallen_limits_and_stand_up() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	archer.fallen = true
	_check(not f.actions.can_use(archer, "attack") and not f.actions.can_use(archer, "jump")
		and not f.actions.can_use(archer, "oil_throw") and not f.actions.status_clock.can_react(archer),
		"넘어짐: 행동·보조 행동·반응 불가")
	_check(f.actions.can_move(archer, Vector2i(3, 2)) and f.actions.reachable_cells(archer).size() > 0
		and f.actions.can_use(archer, "move"),
		"넘어짐에서도 이동 시도는 일어서기 비용(절반)을 내고 가능")
	archer.movement_left = 1
	_check(not f.actions.stand_up(archer) and archer.fallen and not f.actions.can_move(archer, Vector2i(3, 2))
		and not f.actions.can_use(archer, "move"),
		"이동력이 비용보다 적으면 일어나지 못하고 이동도 못함")
	archer.movement_left = 4
	_check(f.actions.stand_up(archer) and not archer.fallen and archer.movement_left == 2
		and f.actions.can_use(archer, "attack"), "일어서면 비용 2를 내고 행동을 다시 씀")
	var g: Fixture = _fixture()
	g.units[0].fallen = true
	g.actions.dice = _dice([], [])
	_check(await g.actions.move_to(g.units[0], Vector2i(3, 2)) and not g.units[0].fallen
		and g.units[0].cell == Vector2i(3, 2) and g.units[0].movement_left == 0,
		"이동 시도로 일어서면 비용 2를 먼저 내고 남은 이동력(2)으로 2칸 걸음")


## 넘어진 유닛은 남은 이동력이 일어서기 비용 이상이면 할 수 있는 동작이 있다(#560). 일어나기 조건과 같다.
func _test_prone_has_available_action() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	archer.fallen = true
	var cost: int = CombatActionRules.standing_cost(archer.get_movement())
	archer.movement_left = cost
	_check(f.actions.has_available_action(archer) and f.actions.can_stand_up(archer),
		"넘어진 궁수는 이동력이 비용과 같으면 할 수 있는 동작이 있다")
	archer.movement_left = cost - 1
	_check(not f.actions.has_available_action(archer) and not f.actions.can_stand_up(archer)
		and not f.actions.stand_up(archer) and archer.fallen,
		"이동력이 비용보다 1 적으면 할 수 있는 동작이 없다")
	archer.movement_left = cost
	archer.is_stunned = true
	_check(not f.actions.has_available_action(archer) and not f.actions.can_stand_up(archer),
		"기절한 넘어진 유닛은 일어날 수 없다")
	archer.is_stunned = false
	f.turns.current_unit = f.units[1]
	_check(not f.actions.has_available_action(archer) and not f.actions.can_stand_up(archer),
		"자기 턴이 아니면 일어날 수 없다")


## 넘어짐은 민첩 내성에만 불리(회전회오리). 다른 능력치는 그대로다.
func _test_fallen_agility_save() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[1]
	_check(CombatActionRules.save_mode(target, CombatUnit.Ability.AGILITY) == CombatChecks.RollMode.NORMAL,
		"넘어지지 않은 민첩 내성은 일반")
	target.fallen = true
	_check(CombatActionRules.save_mode(target, CombatUnit.Ability.AGILITY) == CombatChecks.RollMode.DISADVANTAGE
		and CombatActionRules.save_mode(target, CombatUnit.Ability.HEALTH) == CombatChecks.RollMode.NORMAL
		and CombatActionRules.save_mode(target, CombatUnit.Ability.STRENGTH) == CombatChecks.RollMode.NORMAL,
		"넘어짐은 민첩 내성에만 불리")


## 시전자가 쓰러져도 기름은 남고, 살아 있는 시전자의 턴 시작 틱으로는 줄지 않는다(시계 슬롯만 줄임).
func _test_oil_clock() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	f.actions.create_oil(archer, Vector2i(4, 4))
	# 살아 있는 시전자의 턴 시작 감소는 기름을 한 번만 줄인다(비-안개 루프에서 또 줄이지 않음).
	f.actions.status_clock.decrease_durations(archer)
	_check(f.actions.get_grounds().all(func(ground: CombatGrounds.Ground) -> bool:
		return ground.kind != "oil" or ground.turns_left == 2), "살아 있는 시전자의 턴 시작 감소는 기름을 한 번만 줄임")
	f.actions.resolution.damage(archer, archer.hit_points)
	_check(_grounds_of(f, "oil") == 9, "시전자가 쓰러져도 기름은 남음")
	f.actions.status_clock.tick_unit_effects(archer)
	_check(_grounds_of(f, "oil") == 9, "쓰러진 시전자의 시계 슬롯이 한 번 줄여도 아직 남음")
	f.actions.status_clock.tick_unit_effects(archer)
	_check(_grounds_of(f, "oil") == 0 and f.logs.any(func(message: String) -> bool: return "기름 장판 종료" in message),
		"시계 두 번째에 기름 장판이 사라짐(남은 기간 2)")


## 기름병 던지기의 사거리는 민첩의 면 수 ÷ 2라 시작 주사위의 궁수(민첩 d8)가 4칸이고(#1222, #1225), 병 아이템은 늘 4칸이다(#1229).
func _test_starting_range() -> void:
	var f: Fixture = _fixture()
	_check(CombatActionRules.aim_range(f.units[0], "oil_throw") == 4 and CombatActionRules.aim_range(f.units[1], "oil_bottle") == 4,
		"시작 주사위의 기름병 사거리: 궁수의 스킬 4, 아이템 4")


## 기름병 던지기: 보조 행동, 전투마다 1, 사거리 = 민첩 면 수 ÷ 2(궁수 6), 직사, 3×3 9칸.
func _test_oil_throw() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	# 앞의 적이 (6, 4)를 가리지 않게 비켜 세운다(#1202).
	f.units[2].cell = Vector2i(5, 7)
	_check(CombatActionRules.belongs_to(archer, "oil_throw") and not CombatActionRules.belongs_to(f.units[3], "oil_throw"),
		"기름병 던지기는 궁수만 씀")
	archer.cell = Vector2i(2, 4)
	_check(f.actions.can_aim(archer, "oil_throw", Vector2i(8, 1)) and not f.actions.can_aim(archer, "oil_throw", Vector2i(9, 1))
		and f.actions.can_aim(archer, "oil_throw", Vector2i(3, 4)), "사거리 1~6(체비쇼프 거리, 대각선 포함)")
	archer.cell = Vector2i(3, 4)
	_check(not f.actions.can_aim(archer, "oil_throw", Vector2i(3, 4)) and not f.actions.throw_oil(archer, Vector2i(3, 4))
		and archer.bonus_action_left == 1 and archer.oil_throw_left == 1 and _grounds_of(f, "oil") == 0,
		"자기 칸(거리 0)은 고를 수 없고 던지면 거부되어 자원을 쓰지 않음")
	_check(f.actions.can_aim(archer, "fog", Vector2i(3, 4)), "독안개 조준은 거리 0도 그대로")
	_check(f.actions.throw_oil(archer, Vector2i(6, 4)) and _grounds_of(f, "oil") == 9 and archer.bonus_action_left == 0
		and archer.oil_throw_left == 0, "던지면 3×3 9칸 기름, 보조 행동 1과 전투 횟수 1 소비")
	_check(_oil_cells(f).all(func(cell: Vector2i) -> bool: return maxi(absi(cell.x - 6), absi(cell.y - 4)) <= 1), "목표 칸 둘레 3×3")
	archer.bonus_action_left = 1
	_check(not f.actions.can_use(archer, "oil_throw") and not f.actions.throw_oil(archer, Vector2i(3, 4)),
		"전투 횟수를 다 쓰면 다시 던질 수 없음")
	archer.begin_stage(false)
	_check(archer.oil_throw_left == 1, "새 전투가 시작되면 횟수가 회복")
	# 박스·바위 칸 목표: 고를 수 있고 그 칸만 빼고 깔리며 미리보기가 실제 칸과 같다. 깔릴 칸이 없는 목표는 뺀다.
	var h: Fixture = _fixture()
	var shooter: CombatUnit = h.units[0]
	h.actions.create_prop(Vector2i(5, 3), "crate")
	h.actions.create_prop(Vector2i(6, 3), "rock")
	h.actions.grid.water_cells = [Vector2i(5, 2)]
	var preview: Array[Vector2i] = h.actions.aim_area(shooter, "oil_throw", Vector2i(5, 3))
	_check(h.actions.can_aim(shooter, "oil_throw", Vector2i(5, 3)) and Vector2i(5, 3) not in preview
		and Vector2i(6, 3) not in preview and Vector2i(5, 2) in preview and preview.size() == 7,
		"소품 칸을 목표로 고를 수 있고 미리보기는 깔리는 칸만(소품 칸 빠짐, 물 칸 포함)")
	_check(h.actions.throw_oil(shooter, Vector2i(5, 3)) and _oil_cells(h).size() == preview.size()
		and _oil_cells(h).all(func(cell: Vector2i) -> bool: return cell in preview) and shooter.oil_throw_left == 0,
		"소품 칸 목표로 던지면 미리보기와 같은 칸에만 기름")
	var k: Fixture = _fixture()
	for cell: Vector2i in CombatGrounds.square_cells(Vector2i(5, 3)):
		if cell == Vector2i(5, 4):
			k.actions.grid.blocked_cells.append(cell)
		else:
			k.actions.create_prop(cell, "crate")
	_check(k.actions.oil_sites(Vector2i(5, 3)).is_empty() and not k.actions.can_aim(k.units[0], "oil_throw", Vector2i(5, 3))
		and not k.actions.throw_oil(k.units[0], Vector2i(5, 3)), "깔릴 칸이 없는 목표는 고를 수 없음")
	# 다른 동작을 실행하면 무빙샷 준비가 사라진다(궁수 문서).
	var g: Fixture = _fixture()
	g.units[0].moving_shot_ready = true
	g.units[2].cell = Vector2i(5, 7)
	_check(g.actions.throw_oil(g.units[0], Vector2i(6, 4)) and not g.units[0].moving_shot_ready,
		"기름병을 던지면 무빙샷 준비가 사라짐")


## 기름병 아이템(#576, #1229): 누가 던지든 사거리 4칸이고, 물약 칸 하나를 쓰고 스킬 횟수는 건드리지 않는다.
func _test_oil_bottle_item() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	var warrior: CombatUnit = f.units[1]
	for bottle: String in CombatActionRules.THROWN_BOTTLES:
		_check(f.units.slice(0, 2).all(func(unit: CombatUnit) -> bool:
			return CombatActionRules.range_bounds(unit, bottle) == Vector2i(1, 4)), "던지는 병은 누가 던지든 사거리 1~4: " + bottle)
	_check(CombatActionRules.belongs_to(archer, "oil_bottle") and CombatActionRules.belongs_to(warrior, "oil_bottle")
		and not CombatActionRules.belongs_to(f.units[2], "oil_bottle") and not CombatActionRules.belongs_to(f.units[3], "oil_bottle"),
		"기름병 아이템은 아군 둘 다 쓰고 적은 쓰지 않음")
	warrior.potions.assign(["oil_bottle", "healing_potion", "oil_bottle"])
	f.turns.current_unit = warrior
	_check(CombatActionRules.uses_left(warrior, "oil_bottle") == 2 and CombatActionRules.uses_left(warrior, "potion") == 1
		and CombatActionRules.uses_left(archer, "oil_bottle") == 0, "남은 수는 그 종류의 칸 수")
	_check(not f.actions.can_use(archer, "oil_bottle") and not f.actions.throw_bottle(archer, Vector2i(6, 4), "oil_bottle")
		and archer.bonus_action_left == 1 and _grounds_of(f, "oil") == 0, "기름병이 없으면 쓸 수 없고 자원을 쓰지 않음")
	f.actions.grid.map_size = Vector2i(16, 16)
	_check(f.actions.can_aim(warrior, "oil_bottle", Vector2i(7, 6)) and f.actions.can_aim(warrior, "oil_bottle", Vector2i(7, 10))
		and not f.actions.can_aim(warrior, "oil_bottle", Vector2i(8, 6)), "사거리 4(체비쇼프 거리)")
	_check(f.actions.throw_bottle(warrior, Vector2i(7, 6), "oil_bottle") and _grounds_of(f, "oil") == 9 and warrior.bonus_action_left == 0
		and warrior.potions == ["oil_bottle", "healing_potion"] and warrior.oil_throw_left == 1,
		"전사가 4칸 거리에 던지면 3×3 9칸, 보조 행동 1과 기름병 한 칸만 소비")
	warrior.bonus_action_left = 1
	_check(not f.actions.throw_bottle(warrior, Vector2i(3, 6), "oil_bottle") and warrior.potions == ["oil_bottle", "healing_potion"]
		and not f.actions.can_aim(warrior, "oil_bottle", Vector2i(3, 6)), "자기 칸은 던질 수 없고 거부하면 아무것도 쓰지 않음")
	_check(not f.actions.throw_bottle(warrior, Vector2i(7, 6), "potion"), "병 동작이 아니면 거부")
	var g: Fixture = _fixture()
	var shooter: CombatUnit = g.units[0]
	shooter.potions.assign(["oil_bottle"])
	g.units[2].cell = Vector2i(5, 7)
	_check(g.actions.throw_oil(shooter, Vector2i(6, 4)) and shooter.oil_throw_left == 0 and shooter.potions == ["oil_bottle"],
		"스킬 던지기는 물약 칸을 쓰지 않음")
	shooter.bonus_action_left = 1
	_check(g.actions.can_use(shooter, "oil_bottle") and g.actions.throw_bottle(shooter, Vector2i(5, 3), "oil_bottle")
		and shooter.potions.is_empty() and shooter.oil_throw_left == 0, "스킬을 쓴 뒤에도 아이템은 쓸 수 있고 스킬 횟수는 그대로")
	var h: Fixture = _fixture()
	h.units[0].moving_shot_ready = true
	h.units[0].potions.assign(["oil_bottle"])
	h.units[2].cell = Vector2i(5, 7)
	_check(h.actions.throw_bottle(h.units[0], Vector2i(6, 4), "oil_bottle") and not h.units[0].moving_shot_ready
		and h.units[0].oil_throw_left == 1, "아이템 던지기도 무빙샷 준비를 지우고 스킬 횟수는 그대로")
	var k: Fixture = _fixture()
	k.units[0].potions.assign(["oil_bottle"])
	for cell: Vector2i in CombatGrounds.square_cells(Vector2i(5, 3)):
		if cell == Vector2i(5, 4):
			k.actions.grid.blocked_cells.append(cell)
		else:
			k.actions.create_prop(cell, "crate")
	_check(not k.actions.can_aim(k.units[0], "oil_bottle", Vector2i(5, 3))
		and not k.actions.throw_bottle(k.units[0], Vector2i(5, 3), "oil_bottle") and k.units[0].potions == ["oil_bottle"],
		"깔릴 칸이 없는 목표는 고를 수 없음")


## 독안개 병: 3×3에 3턴 독안개. 건강 내성 DC는 던진 사람과 상관없이 6이고, 이 독은 3턴 뒤 저절로 사라진다.
func _test_fog_bottle() -> void:
	for resisted: int in [5, 6]:
		var f: Fixture = _fixture()
		var archer: CombatUnit = f.units[0]
		# 독안개는 편을 가리지 않는다. 건강 주사위가 큰 아군 전사를 가운데에 세운다.
		var victim: CombatUnit = f.units[1]
		f.units[2].cell = Vector2i(9, 9)
		victim.cell = Vector2i(5, 4)
		archer.potions.assign(["poison_fog_bottle", "healing_potion"])
		archer.moving_shot_ready = true
		var sides: int = victim.get_ability_sides(CombatUnit.Ability.HEALTH)
		var rolled: int = range(2, sides + 1).filter(func(face: int) -> bool: return CombatChecks.face_value(sides, face) == resisted)[0]
		var preview: Array[Vector2i] = f.actions.aim_area(archer, "poison_fog_bottle", victim.cell)
		f.actions.dice = _dice([rolled], [sides])
		_check(await f.actions.execute_command(archer, _aim("poison_fog_bottle", victim.cell)), "독안개 병을 던진다")
		_check(archer.bonus_action_left == 0 and archer.action_left == 1 and archer.potions == ["healing_potion"] and not archer.moving_shot_ready,
			"보조 행동과 독안개 병 한 칸만 쓴다")
		var fogs: Array[CombatGrounds.Ground] = f.actions.get_grounds()
		_check(fogs.size() == 9 and fogs.all(func(ground: CombatGrounds.Ground) -> bool:
			return ground.kind == "fog" and ground.turns_left == 3 and ground.dc == 6 and ground.source == archer and ground.cell in preview),
			"미리 본 9칸에 3턴, DC 6 독안개")
		_check(victim.get_status_count("poison") == (1 if resisted < 6 else 0), "건강 내성 %d: 6 미만이면 독 1중첩" % resisted)
		if resisted == 5:
			var poison: CombatUnit.StatusEffect = victim.status_effects[0]
			_check(poison.turns_left == 3 and poison.dc == CombatGrounds.POISON_DC, "병의 독은 3턴이고 제거 DC는 거미의 독과 같다")
			_check("기간 없음" not in str(CombatStatusClock.poison_entry(victim)), "독 설명에 기간이 보인다")
		for turn: int in range(1, 4):
			_check(_grounds_of(f, "fog") == 9, "던진 유닛의 턴이 %d번 오기 전에는 독안개가 남는다" % turn)
			f.actions.status_clock.decrease_durations(archer)
			_check(victim.get_status_count("poison") == (1 if resisted < 6 and turn < 3 else 0), "병의 독은 3턴째에 사라진다: %d턴" % turn)
		_check(_grounds_of(f, "fog") == 0, "독안개도 3턴 뒤 사라진다")
	# 미리보기: 독에 면역인 거미는 대상에서 빼고, 아군이 걸리면 경고한다.
	var p: Fixture = _fixture()
	p.units[1].cell = Vector2i(5, 4)
	p.units[2].kind = CombatUnit.Kind.SPIDERLING
	p.units[2].cell = Vector2i(5, 5)
	p.units[3].cell = Vector2i(9, 9)
	p.units[0].potions.assign(["poison_fog_bottle"])
	var selection: CombatSelection = CombatSelection.new()
	selection.choose_action(p.units[0], p.actions, "poison_fog_bottle")
	selection.choose_aim(p.units[0], p.actions, Vector2i(5, 4))
	var note: String = selection.build_preview(p.units[0], p.actions, p.units).target_note
	_check(note == "독안개 병\n3×3칸, 3턴\n대상: 아군 전사\n아군도 걸림\n좌클릭 한 번 더: 던지기", "독안개 병의 미리보기: " + note)
	# 던졌다는 알림에서 전투가 새로 시작되면 새 전투에는 아무것도 깔지 않는다.
	for action: String in CombatActionRules.THROWN_BOTTLES + (["oil_throw"] as Array[String]):
		var r: Fixture = _fixture()
		r.units[0].potions.assign([action])
		r.units[0].oil_throw_left = 1
		r.actions.acted.connect(func(_unit: CombatUnit, _action: String) -> void: r.actions.resolution.bump_revision())
		_check(r.actions.throw_oil(r.units[0], Vector2i(5, 4)) if action == "oil_throw" else r.actions.throw_bottle(r.units[0], Vector2i(5, 4), action),
			"%s: 던진다" % action)
		_check(r.actions.get_grounds().is_empty(), "%s: 새 전투에 장판을 깔지 않는다" % action)
	# 먼저 깔린 독안개로 굴리면 독의 기간도 그 독안개를 따른다. 거미의 독에는 기간이 없다.
	var g: Fixture = _fixture()
	var target: CombatUnit = g.units[1]
	g.units[2].cell = Vector2i(9, 9)
	target.cell = Vector2i(5, 4)
	g.actions.grounds.add(g.units[3], target.cell, "fog", 9)
	g.units[0].potions.assign(["poison_fog_bottle"])
	g.actions.dice = _dice([2], [target.get_ability_sides(CombatUnit.Ability.HEALTH)])
	_check(g.actions.throw_bottle(g.units[0], target.cell, "poison_fog_bottle") and target.status_effects.size() == 1
		and target.status_effects[0].turns_left == 0, "거미의 독안개와 겹친 칸은 먼저 깔린 DC와 독을 쓴다")


## 물병: 3×3에서 기름과 불을 지우고 화상을 풀며, 3턴 동안 물 칸이 되었다가 원래 바닥으로 돌아온다.
func _test_water_bottle() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	var grid: CombatGrid = f.actions.grid
	var center: Vector2i = enemy.cell
	grid.water_cells = [Vector2i(6, 5)]
	f.actions.create_prop(Vector2i(4, 3), "crate")
	for cell: Vector2i in [Vector2i(5, 3), Vector2i(6, 5), Vector2i(8, 8)]:
		f.actions.grounds.add(archer, cell, "oil")
	f.actions.grounds.add(archer, Vector2i(5, 5), "burn")
	f.actions.grounds.add(archer, center, "fog", 6)
	f.actions.status_clock.apply_burn(enemy, 2)
	f.actions.status_clock.apply_burn(f.units[3])
	archer.potions.assign(["water_bottle", "water_bottle"])
	f.actions.dice = _dice([], [])
	_check(f.actions.throw_bottle(archer, center, "water_bottle") and archer.potions == ["water_bottle"] and archer.bonus_action_left == 0,
		"물병은 보조 행동과 병 한 칸을 쓴다")
	_check(_oil_cells(f) == [Vector2i(8, 8)] and _grounds_of(f, "burn") == 0 and _grounds_of(f, "fog") == 1,
		"범위 안의 기름과 불만 사라지고 독안개와 범위 밖의 기름은 남는다")
	_check(enemy.burn_stacks == 0 and f.units[3].burn_stacks == 1, "범위 안 유닛의 화상만 풀린다")
	_check(_grounds_of(f, "water") == 7 and grid.is_water(Vector2i(5, 3)) and grid.is_water(Vector2i(6, 5)) and not grid.is_water(Vector2i(4, 3))
		and grid.water_cells == [Vector2i(6, 5)], "상자 칸은 물이 되지 않고 맵의 물 칸 목록은 그대로다")
	_check(grid.attack_preview(enemy, archer).mode == CombatChecks.RollMode.DISADVANTAGE, "물 칸이 된 자리에서 공격하면 불리하다")
	_check(not f.actions.status_clock.apply_burn(enemy) and not f.actions.create_ground(archer, Vector2i(5, 5), "burn"), "물 칸에서는 화상도 불 장판도 생기지 않는다")
	f.actions.status_clock.decrease_durations(archer)
	archer.bonus_action_left = 1
	_check(f.actions.throw_bottle(archer, center, "water_bottle") and _grounds_of(f, "water") == 7
		and f.actions.get_grounds().all(func(ground: CombatGrounds.Ground) -> bool: return ground.kind != "water" or ground.turns_left == 3),
		"다시 부으면 겹치지 않고 3턴으로 돌아간다")
	# 던진 유닛이 쓰러져도 시계 슬롯으로 줄어든다.
	f.actions.incapacitate(archer)
	for turn: int in range(3):
		_check(grid.is_water(Vector2i(5, 3)), "3턴이 지나기 전에는 물 칸이다: %d" % turn)
		f.actions.grounds.tick_persistent(archer)
	_check(not grid.is_water(Vector2i(5, 3)) and grid.is_water(Vector2i(6, 5)) and grid.poured_cells.is_empty(),
		"3턴 뒤 원래 바닥으로 돌아오고 맵의 물 칸은 남는다")
	_check(f.actions.create_ground(f.units[3], Vector2i(5, 5), "burn"), "원래 바닥으로 돌아온 칸에는 불이 붙는다")


## 물병으로 만든 물 칸은 맵의 물 칸과 같은 안내를 보이고, 길을 막거나 피할 장판으로 세지 않는다.
func _test_water_rules() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	f.actions.grounds.add(f.units[1], archer.cell, "water")
	f.actions.grounds.add(f.units[1], Vector2i(3, 3), "water")
	_check(f.actions.grounds.effects_on(archer) == (["water"] as Array[String]), "유닛 정보에 물 칸이 한 번 보인다")
	_check(f.actions.grounds.hazard_cells_for(f.units[2]).is_empty(), "물 칸은 적이 피해 갈 장판이 아니다")
	_check("\n".join(f.actions.place_tips(Vector2i(3, 3))) == "물 칸 · 3턴 지속\n명중굴림 불리 · 화상 해제"
		and f.actions.place_details(Vector2i(3, 3)) == PackedStringArray(["남은 턴: 깐 유닛의 턴이 올 때마다 1 감소", "물 칸: 화상 면역"]), "칸 안내에 남은 턴과 물 칸 규칙이 보인다")
	_check("화상 면역" in f.actions.water_note(Vector2i(3, 3)) and not f.actions.can_place_wall(archer.cell, Vector2i(3, 3)),
		"도착 안내가 보이고 바위벽은 세우지 못한다")
	f.actions.grounds.clear()
	_check(not f.actions.grid.is_water(archer.cell), "전투가 바뀌면 물 칸도 사라진다")


## 저장: 물 칸과 병의 독안개가 기간과 함께 되돌아오고, 규칙에 없는 값은 거부한다.
func _test_bottle_save() -> void:
	var f: Fixture = _fixture()
	f.actions.grounds.add(f.units[0], Vector2i(5, 5), "water")
	var fog: CombatGrounds.Ground = f.actions.grounds.add(f.units[0], Vector2i(6, 6), "fog", 6)
	fog.turns_left = 3
	fog.poison_turns = 3
	var state: Dictionary = f.actions.save_state()
	_check(CombatActions.is_valid_state(state, 4, Vector2i(10, 10)), "물 칸과 병의 독안개 저장은 유효")
	var g: Fixture = _fixture()
	g.actions.load_state(state)
	_check(g.actions.save_state() == state and g.actions.grid.poured_cells == [Vector2i(5, 5)] and g.actions.get_grounds()[1].poison_turns == 3,
		"물 칸과 독의 기간이 되돌아온다")
	for change: Array in [[0, 3, 4], [0, 5, 4], [0, 4, [1]], [0, 6, 3], [1, 3, 4], [1, 6, 2], [1, 6, -1], [1, 6, 3.0]]:
		var broken: Dictionary = state.duplicate(true)
		broken.grounds[change[0]][change[1]] = change[2]
		_check(not CombatActions.is_valid_state(broken, 4, Vector2i(10, 10)), "규칙에 없는 장판 값은 거부: %s" % [change])
	# 거미의 독안개처럼 4턴 남은 칸도 독의 기간이 숫자가 아니면 오류 없이 거부한다.
	var mistyped: Dictionary = state.duplicate(true)
	mistyped.grounds[1][3] = 4
	mistyped.grounds[1][6] = "0"
	_check(not CombatActions.is_valid_state(mistyped, 4, Vector2i(10, 10)), "독의 기간이 글자면 거부")
	var short_entry: Dictionary = state.duplicate(true)
	short_entry.grounds[0].pop_back()
	_check(not CombatActions.is_valid_state(short_entry, 4, Vector2i(10, 10)), "독의 기간이 없는 옛 장판은 거부")


## 넘어진 독안개 거미는 독안개를 시전하지 못한다(넘어짐은 행동 불가).
func _test_fallen_fog() -> void:
	var f: Fixture = _fixture()
	var spider: CombatUnit = f.units[2]
	spider.kind = CombatUnit.Kind.FOG_SPIDER
	spider.fallen = true
	f.actions.dice = _dice([], [])
	_check(not f.actions.cast_fog(spider, Vector2i(3, 4)) and spider.action_left == 1,
		"넘어진 독안개 거미는 독안개를 시전하지 않고 행동도 쓰지 않음")


## 넘어짐은 유닛 상태 줄에 보인다.
func _test_status_text() -> void:
	var f: Fixture = _fixture()
	f.units[0].fallen = true
	_check(f.units[0].get_status_icons().any(func(entry: Dictionary) -> bool: return entry["id"] == "fallen"),
		"넘어짐을 상태 아이콘으로 보임")
	# 선 칸이 거는 것은 유닛 정보에만 보이고, 면역인 유닛에게는 보이지 않는다.
	var archer: CombatUnit = f.units[0]
	for kind: String in ["burn", "fog", "oil"]:
		f.actions.grounds.add(archer, archer.cell, kind)
	var under: Array[String] = f.actions.grounds.effects_on(archer)
	var shown: Array = CombatStatusClock.status_entries(archer, 0, under).map(func(entry: Dictionary) -> String: return entry["id"])
	_check(shown == ["fallen", "fire_ground", "fog", "oil"], "유닛 정보에 선 칸의 불, 독안개, 기름: %s" % str(shown))
	_check(archer.get_status_icons().size() == 1, "선 칸의 장판은 머리 위에 띄우지 않음")
	var robot: CombatUnit = CombatUnit.new()
	robot.is_ally = false
	robot.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	robot.cell = archer.cell
	_check(f.actions.grounds.effects_on(robot) == (["burn", "fog"] as Array[String]), "보스는 기름에 미끄러지지 않아 기름을 보이지 않음")
	robot.free()


## 저장: 기름 장판, 넘어짐, 미끌거림 기록, 기름병 횟수가 왕복하고, 기름 DC가 4가 아니면 거부한다.
func _test_save() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	f.actions.create_oil(archer, Vector2i(4, 4))
	archer.fallen = true
	archer.oil_slipped = true
	archer.oil_throw_left = 0
	var state: Dictionary = f.actions.save_state()
	var unit_data: Dictionary = archer.save_state(f.units)
	_check(unit_data.get("fallen") == true and unit_data.get("oil_slipped") == true and unit_data.get("oil_throw_left") == 0,
		"유닛 저장에 넘어짐·미끌거림·기름병 횟수가 들어감")
	_check(CombatActions.is_valid_state(state, 4, Vector2i(10, 10)) and archer.is_valid_state(unit_data, 4, Vector2i(10, 10)),
		"기름 장판과 넘어짐 저장은 유효")
	var g: Fixture = _fixture()
	g.actions.load_state(state)
	g.units[0].load_state(unit_data, g.units)
	_check(_grounds_of(g, "oil") == 9 and g.units[0].fallen and g.units[0].oil_slipped and g.units[0].oil_throw_left == 0,
		"저장 값을 되돌리면 기름 장판과 유닛 상태가 같음")
	var broken: Dictionary = state.duplicate(true)
	broken.grounds[0][5] = 3
	_check(not CombatActions.is_valid_state(broken, 4, Vector2i(10, 10)), "기름 장판의 DC가 4가 아니면 거부")
	var long_oil: Dictionary = state.duplicate(true)
	long_oil.grounds[0][3] = 4
	_check(not CombatActions.is_valid_state(long_oil, 4, Vector2i(10, 10)), "기름 장판의 기간이 3을 넘으면 거부(ADR 0003)")
	var kind_broken: Dictionary = state.duplicate(true)
	kind_broken.grounds[0][2] = "ice"
	_check(not CombatActions.is_valid_state(kind_broken, 4, Vector2i(10, 10)), "알 수 없는 장판 종류는 거부")
