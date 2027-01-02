extends SceneTree
## 동작의 정상 흐름, 자원·횟수, 반응 중단과 실제 두 번 클릭 경로.

class Fixture extends RefCounted:
	var units: Array[CombatUnit] = []
	var turns: CombatTurns = CombatTurns.new()
	var actions: CombatActions = CombatActions.new()
	var hits: Array[bool] = []
	var logs: Array[String] = []
	var strikes: Array[Dictionary] = []


const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const ScriptedDice = preload("res://tests/scripted_dice.gd")
const LargeMapBattle = preload("res://tests/large_map_battle.gd")
## 힘 d20은 가장 낮은 눈이 6이라 내구도 6인 상자를 늘 한 번에 부순다. 깎인 상자를 보는 검사는 힘 가감 -4로 피해를 줄인다.
const CRATE_ARMOR: Dictionary = {"kind": "armor", "stats": {"strength_modifier": -4}}

var _checks: int = 0
var _failures: int = 0
var _created: Array[CombatUnit] = []
var _fixtures: Array[Fixture] = []


func _initialize() -> void:
	MonsterBaseline.apply()
	# 턴을 바로 넘기는 검사라 턴 종료 확인을 끈다. 확인 창은 pause_test가 본다.
	GameSettings.end_turn_check_enabled = false
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("Combat actions: test timeout")
		quit(1)
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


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
	f.actions.hit_landed.connect(f.hits.append.bind(true))
	f.actions.logged.connect(f.logs.append)
	f.actions.struck.connect(func(attacker: CombatUnit, target: CombatUnit, cell: Vector2i, hit: bool) -> void:
		f.strikes.append({"attacker": attacker, "target": target, "cell": cell, "hit": hit}))
	return f


## 묻지 않는 적의 기회 공격은 창에 보일 상대를 남기지 않는다. 남으면 다음 스테이지에서 해제된 유닛을 가리킨다.
func _test_reaction_target_is_cleared() -> void:
	var f: Fixture = _fixture()
	f.units[2].reaction_left = 1
	# 빗나가면 전사가 반격할지 묻고 답을 기다린다. 이 검사는 답하지 않으므로 묻지 않게 한다.
	f.units[0].reaction_left = 0
	await f.actions._opportunity_attack(f.units[2], f.units[0])
	_check(f.actions.pending_target == null, "적의 기회 공격 뒤 pending_target이 비어 있음")
	f.units[0].reaction_left = 1
	var shown: Array = []
	f.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		shown.append(f.actions.pending_target)
		f.actions.resolve_reaction(false))
	await f.actions._opportunity_attack(f.units[0], f.units[2])
	_check(shown == [f.units[2]] and f.actions.pending_target == null, "아군의 기회 공격 창은 상대를 알고, 답하면 비움")


## 빈 칸에 마우스를 올렸을 때의 설명. 사물·장판·지형마다 이름과 하는 일을 적고 평지는 비운다.
func _test_place_tips() -> void:
	var f: Fixture = _fixture()
	var grid: CombatGrid = f.actions.grid
	var crate: CombatGrid.Prop = f.actions.props.create(Vector2i(1, 1), "crate")
	crate.hit_points = 2
	f.actions.props.create(Vector2i(2, 1), "rock")
	f.actions.props.create(Vector2i(3, 1), "rock_wall")
	grid.blocked_cells.append(Vector2i(1, 2))
	grid.trees.append(Vector2i(1, 2))
	grid.pits.append(Vector2i(2, 2))
	grid.water_cells.append(Vector2i(3, 2))
	for kind: String in ["burn", "oil", "antlion"]:
		f.actions.grounds.add(f.units[0], Vector2i(1, 3), kind, 13)
	f.units[0].antlion_turns = 1
	f.units[0].sandstorm_turns = 2
	f.actions.grounds.add(f.units[0], Vector2i(1, 4), "sandstorm")
	f.actions.grounds.add(f.units[0], Vector2i(2, 3), "fog", 10)
	var cases: Dictionary[Vector2i, Array] = {
		Vector2i(1, 1): ["나무 상자\n", "아이템", "내구도 2/6"], Vector2i(2, 1): ["바위\n", "굴리기"],
		Vector2i(3, 1): ["바위벽\n", "내구도 20/20"], Vector2i(1, 2): ["나무\n", "불이 닿으면"],
		Vector2i(2, 2): ["낭떠러지\n", "전투 불능"], Vector2i(3, 2): ["물 칸\n", "불리"],
		Vector2i(1, 3): ["불 장판 · 2턴 지속\n", "기름 장판 · 3턴 지속\n", "4 이상", "개미지옥 · 1턴 지속\n"],
		Vector2i(1, 4): ["모래폭풍 · 2턴 지속\n", "안에서 턴을 시작한 유닛: 피해"],
		Vector2i(2, 3): ["독안개 · 4턴 지속\n", "건강 내성"],
	}
	for cell: Vector2i in cases:
		var text: String = "\n".join(f.actions.place_tips(cell))
		_check(cases[cell].all(func(part: String) -> bool: return part in text), "%s 칸 설명에 %s: %s" % [cell, cases[cell], text])
	_check(f.actions.place_tips(Vector2i(8, 8)).is_empty() and f.actions.place_details(Vector2i(8, 8)).is_empty(), "평지에는 설명 없음")
	_check(Array(f.actions.place_details(Vector2i(1, 3))) == ["불 장판: 진입 화상은 칸마다 턴당 1회", "기름 장판: 판정은 턴당 1회",
		"기름 장판: 불이 닿으면 이어진 칸까지 불이 붙음", "개미지옥: 나갈 때 힘 내성 13 이상\n실패 시 이동력 모두 소모", "개미지옥: 깐 마법사에게는 영향 없음",
		"남은 턴: 깐 유닛의 턴이 올 때마다 1 감소"], "겹친 장판의 자세한 규칙: %s" % [f.actions.place_details(Vector2i(1, 3))])


func _dice_for(expected: Array[int], sides: Array, chances: Array[float] = []) -> ScriptedDice:
	var typed: Array[int] = []
	typed.assign(sides)
	return ScriptedDice.new(expected, typed, chances)


func _ability_sides(unit: CombatUnit) -> Array[int]:
	var sides: Array[int] = []
	for ability: CombatUnit.Ability in CombatUnit.Ability.values():
		sides.append(unit.get_ability_sides(ability))
	return sides


func _test_struck_signal() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	var before: int = target.hit_points
	f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(actor))
	await f.actions.attack(actor, target)
	_check(f.strikes.size() == 1 and f.strikes[0]["hit"] == false and f.strikes[0]["attacker"] == actor
		and f.strikes[0]["target"] == target and f.strikes[0]["cell"] == target.cell and target.hit_points == before,
		"빗나간 공격은 hit=false 한 번을 알린다")
	f.strikes.clear()
	actor.action_left = 1
	f.actions.dice = _dice_for([20, 1], ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
	await f.actions.attack(actor, target)
	_check(f.strikes.size() == 1 and f.strikes[0]["hit"] == true and f.strikes[0]["target"] == target
		and f.strikes[0]["cell"] == target.cell and target.hit_points < before,
		"명중한 공격은 피해와 함께 hit=true 한 번을 알린다")
	# 회전회오리: 대상마다 한 번, 내성 성공 절반 피해도 명중으로 본다.
	var g: Fixture = _fixture()
	var boss: CombatUnit = g.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	g.turns.current_unit = boss
	g.units[1].cell = Vector2i(5, 3)
	g.actions.dice = _dice_for([8, 10, 3, 3], [8, 12, 12, 12])
	await g.actions.spin(boss)
	_check(g.strikes.size() == 2 and g.strikes.all(func(strike: Dictionary) -> bool: return strike["hit"] == true)
		and g.strikes[0]["target"] == g.units[0] and g.strikes[1]["target"] == g.units[1],
		"내성형 피해는 대상마다 hit=true 한 번(절반 피해 포함)")
	# 나무 상자: 대상 유닛 없이 상자 칸.
	var h: Fixture = _fixture()
	var crate: CombatGrid.Prop = h.actions.create_prop(Vector2i(4, 5), "crate")
	h.units[0].armor = CRATE_ARMOR
	h.actions.dice = _dice_for([4], [20])
	await h.actions.attack_prop(h.units[0], crate)
	_check(h.strikes.size() == 1 and h.strikes[0]["target"] == null and h.strikes[0]["cell"] == Vector2i(4, 5)
		and h.strikes[0]["hit"] == true, "나무 상자 공격은 target=null과 상자 칸으로 알린다")
	# 공격이 아닌 피해(화상 틱)는 알리지 않는다.
	var k: Fixture = _fixture()
	var burned: CombatUnit = k.units[2]
	k.actions.apply_status(k.units[1], burned, "burn")
	k.actions.dice = _dice_for([3], [4])
	k.turns.end_turn()
	k.turns.end_turn()
	_check(burned.hit_points == 9 and k.strikes.is_empty(), "화상 틱 피해는 struck을 알리지 않는다")


# 소리용 신호(#628)가 실제 행동 경로에서 나는지 본다. 신호를 직접 emit하지 않는다.
func _test_sound_signals() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	var damaged: Array[Object] = []
	var criticals: Array[CombatUnit] = []
	var self_used: Array[String] = []
	f.actions.damaged.connect(damaged.append)
	f.actions.critical_hit.connect(criticals.append)
	f.actions.self_used.connect(func(_unit: CombatUnit, action: String) -> void: self_used.append(action))
	f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(actor))
	await f.actions.attack(actor, target)
	_check(damaged.is_empty() and criticals.is_empty(), "빗나간 공격은 damaged·critical_hit을 내지 않음")
	actor.action_left = 1
	f.actions.dice = _dice_for([15, 1], ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
	await f.actions.attack(actor, target)
	_check(damaged.size() == 1 and damaged[0] == target and criticals.is_empty(), "명중한 공격은 대상의 damaged 한 번, 치명타 아님: %s" % [damaged])
	damaged.clear()
	actor.action_left = 1
	actor.absolute_faces[CombatUnit.Ability.STRENGTH] = 3
	f.actions.dice = _dice_for([20, 1, 1],
		ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor) + ScriptedDice.damage_sides(actor))
	await f.actions.attack(actor, target)
	_check(damaged.size() == 1 and damaged[0] == target and criticals.size() == 1 and criticals[0] == target, "절대성공 명중은 critical_hit과 damaged: %s %s" % [damaged, criticals])
	damaged.clear()
	var h: Fixture = _fixture()
	var prop_hits: Array[Object] = []
	h.actions.damaged.connect(prop_hits.append)
	var crate: CombatGrid.Prop = h.actions.create_prop(Vector2i(4, 5), "crate")
	h.units[0].armor = CRATE_ARMOR
	h.actions.dice = _dice_for([4], [20])
	await h.actions.attack_prop(h.units[0], crate)
	_check(prop_hits.size() == 1 and prop_hits[0] == crate, "나무 상자 공격은 상자의 damaged: %s" % [prop_hits])
	prop_hits.clear()
	var rock_fixture: Fixture = _fixture()
	rock_fixture.actions.damaged.connect(prop_hits.append)
	var rock: CombatGrid.Prop = rock_fixture.actions.create_prop(Vector2i(4, 5), "rock")
	rock_fixture.actions.dice = _dice_for([], [])
	await rock_fixture.actions.attack_prop(rock_fixture.units[0], rock)
	# 사물 공격은 명중굴림이 없어 늘 닿는다. 바위는 피해 없이 굴러가지만 때린 소리는 난다.
	_check(prop_hits.size() == 1 and prop_hits[0] == rock, "바위 공격은 피해 없이도 맞은 소리용 damaged 한 번: %s" % [prop_hits])
	var s: Fixture = _fixture()
	s.actions.self_used.connect(func(_unit: CombatUnit, action: String) -> void: self_used.append(action))
	var warrior: CombatUnit = s.units[0]
	s.actions.dice = _dice_for([7], [12])
	s.actions.use_self(warrior, "holy_veil")
	ScriptedDice.start_turn(warrior)
	s.actions.dice = _dice_for([5], [8])
	s.actions.use_self(warrior, "battle_cry")
	_check(self_used.size() == 2 and self_used[0] == "holy_veil" and self_used[1] == "battle_cry", "자기 대상 동작은 self_used로 알림: %s" % [self_used])


func _test_subject_particle() -> void:
	var expected: Array[Array] = [
		[CombatUnitDefinitions.NOVICE_BARBARIAN, "풋내기 야만인이"], [CombatUnitDefinitions.NOVICE_ARCHER, "풋내기 궁수가"],
		[CombatUnitDefinitions.SCRAP_ROBOT_1000, "고철로봇-1000이"], [CombatUnitDefinitions.SCRAP_ROBOT_2000, "고철로봇-2000이"],
		[CombatUnitDefinitions.SCRAP_ROBOT_3000, "고철로봇-3000이"], [CombatUnitDefinitions.SPIDERLING, "새끼 거미가"],
		[CombatUnitDefinitions.MOTHER_SPIDER, "엄마 거미가"],
	]
	for pair: Array in expected:
		_check(CombatUnit.with_subject_particle(CombatUnitDefinitions.text_of(pair[0], "name")) == pair[1], "적 이름 주격 조사: " + pair[1])
	_check(CombatUnit.with_subject_particle("아군 전사") == "아군 전사가"
		and CombatUnit.with_subject_particle("아군 궁수") == "아군 궁수가", "아군 이름 주격 조사")
	for pair: Array in [["로봇-12", "로봇-12가"], ["로봇-5", "로봇-5가"], ["로봇-7", "로봇-7이"], ["Robot", "Robot(이)가"], ["", ""]]:
		_check(CombatUnit.with_subject_particle(pair[0]) == pair[1], "주격 조사 경계: " + pair[1])


func _test_belongs_to_class_definitions() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var archer: CombatUnit = f.units[1]
	var barbarian: CombatUnit = f.units[2]
	var novice_archer: CombatUnit = f.units[3]
	for action: String in CombatUnitDefinitions.ALLY_WARRIOR["class_actions"]:
		_check(CombatActionRules.belongs_to(warrior, action)
			and not CombatActionRules.belongs_to(archer, action)
			and not CombatActionRules.belongs_to(barbarian, action)
			and not CombatActionRules.belongs_to(novice_archer, action),
			"전사 class_actions 소속 일치: " + action)
	for action: String in CombatUnitDefinitions.ALLY_ARCHER["class_actions"]:
		_check(CombatActionRules.belongs_to(archer, action)
			and not CombatActionRules.belongs_to(warrior, action)
			and not CombatActionRules.belongs_to(barbarian, action)
			and not CombatActionRules.belongs_to(novice_archer, action),
			"궁수 class_actions 소속 일치: " + action)
	for common: String in ["attack", "shove", "potion", "mana_potion", "oil_bottle", "poison_fog_bottle", "water_bottle", "jump"]:
		_check(CombatActionRules.belongs_to(warrior, common) and CombatActionRules.belongs_to(archer, common),
			"아군 공용 동작 허용: " + common)
	_check(CombatActionRules.belongs_to(warrior, "opportunity") and not CombatActionRules.belongs_to(archer, "opportunity"),
		"기회 공격은 근접 아군만 허용")
	for denied: String in CombatActionRules.MONSTER_ONLY + ["mark", "shock", "unknown_skill"]:
		_check(not CombatActionRules.belongs_to(warrior, denied) and not CombatActionRules.belongs_to(archer, denied),
			"몬스터 전용·폐지·미정 동작 거부: " + denied)


func _test_rock_roll() -> void:
	var f: Fixture = _fixture()
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	_check(rock != null, "유효한 빈 바닥에 바위를 생성한다")
	if rock == null:
		return
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.attack_prop(f.units[0], rock) and rock.cell == Vector2i(4, 8)
		and f.units[0].action_left == 0 and f.actions.last_damage == 0,
		"기본 공격 행동 1로 바위를 공격자 반대 방향3칸 굴리며 주사위와 무기 피해를 쓰지 않는다")
	_check(not await f.actions.attack_prop(f.units[0], rock) and rock.cell == Vector2i(4, 8),
		"행동을 쓴 뒤 반복 바위 공격은 실행하지 않는다")


func _test_rock_geometry() -> void:
	for obstacle: String in ["wall", "crate", "rock", "up"]:
		var f: Fixture = _fixture()
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		if obstacle == "wall":
			f.actions.grid.blocked_cells = [Vector2i(4, 7)]
		elif obstacle == "up":
			f.actions.grid.heights[Vector2i(4, 7)] = 1
		else:
			f.actions.create_prop(Vector2i(4, 7), obstacle)
		var preview: RefCounted = f.actions.preview_rock(f.units[0], rock)
		_check(preview.get("cells") == [Vector2i(4, 6)] and rock.cell == Vector2i(4, 5)
			and f.units[0].action_left == 1, "순수 바위 경로 미리보기는 장애물 앞까지만 보여준다: " + obstacle)
		f.actions.dice = _dice_for([], [])
		_check(await f.actions.attack_prop(f.units[0], rock) and rock.cell == Vector2i(4, 6),
			"실제 바위는 미리보기와 같은 장애물 앞에서 멈춘다: " + obstacle)
	for hazard: String in ["pit", "drop"]:
		var f: Fixture = _fixture()
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		if hazard == "pit":
			f.actions.grid.pits = [Vector2i(4, 6)]
		else:
			f.actions.grid.heights[f.units[0].cell] = 2
			f.actions.grid.heights[rock.cell] = 2
		var preview: RefCounted = f.actions.preview_rock(f.units[0], rock)
		_check(preview.get("destroyed") and preview.get("cells") == [Vector2i(4, 6)],
			"낭떠러지와 한단계 높이차2 파괴를 미리 보여준다: " + hazard)
		f.actions.dice = _dice_for([], [])
		_check(await f.actions.attack_prop(f.units[0], rock) and f.actions.get_props().is_empty(),
			"바위는 유닛 충돌 전에 낭떠러지/높이차2에서 제거된다: " + hazard)
	var f: Fixture = _fixture()
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(5, 5), "rock")
	f.units[0].kind = CombatUnit.Kind.ARCHER
	f.units[0].cell = Vector2i(7, 6)
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.attack_prop(f.units[0], rock) and rock.cell == Vector2i(2, 5),
		"원거리 공격은 공격자에서 바위로 향한 큰축 음수 방향으로 굴린다")
	ScriptedDice.start_turn(f.units[0])
	f.units[0].cell = Vector2i(1, 4)
	rock.cell = Vector2i(2, 5)
	_check(f.actions.preview_rock(f.units[0], rock).get("direction") == Vector2i(1, 0),
		"대각선 거리의 두 축이 같으면 x축을 쓴다")
	rock.cell = Vector2i(9, 5)
	f.units[0].cell = Vector2i(8, 5)
	_check(await f.actions.attack_prop(f.units[0], rock) and rock.cell == Vector2i(9, 5),
		"맵 경계 앞의 유효한 바위 공격은 행동 1을 쓰고 제자리에 멈춘다")
	ScriptedDice.start_turn(f.units[0])
	f.units[0].cell = rock.cell
	_check(not await f.actions.attack_prop(f.units[0], rock) and f.units[0].action_left == 1,
		"공격자와 같은 칸의 바위는 방향을 만들지 않고 거부한다")


func _test_rock_collisions() -> void:
	for ally: bool in [false, true]:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[1] if ally else f.units[2]
		target.cell = Vector2i(4, 6)
		var before: int = target.hit_points
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		var preview: RefCounted = f.actions.preview_rock(f.units[0], rock)
		_check(preview.get("cells") == [Vector2i(4, 6), Vector2i(4, 7), Vector2i(4, 8)]
			and preview.get("collisions") == [target] and target.hit_points == before
			and target.cell == Vector2i(4, 6), "미리보기는 아군/적 충돌과 반복 밀기를 상태 변경 없이 예측한다")
		f.actions.dice = _dice_for([], []).then_seeded()
		_check(await f.actions.attack_prop(f.units[0], rock) and target.hit_points == before - 4
			and target.cell == Vector2i(4, 9) and rock.cell == Vector2i(4, 8) and f.hits.size() == 1,
			"아군과 적 모두 한 굴림에서4피해1회만 받고 최대3회 밀린다")
		_check(target.movement_left == target.get_movement() and target.action_left == 1 and target.reaction_left == 1,
			"바위의 강제 밀기는 대상 자원이나 기회 공격을 소비하지 않는다")
	for obstacle: String in ["wall", "unit", "crate", "rock", "up"]:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[2]
		target.cell = Vector2i(4, 6)
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		if obstacle == "wall":
			f.actions.grid.blocked_cells = [Vector2i(4, 7)]
		elif obstacle == "unit":
			f.units[3].cell = Vector2i(4, 7)
		elif obstacle == "up":
			f.actions.grid.heights[Vector2i(4, 7)] = 1
		else:
			f.actions.create_prop(Vector2i(4, 7), obstacle)
		f.actions.dice = _dice_for([], []).then_seeded()
		_check(await f.actions.attack_prop(f.units[0], rock) and target.hit_points == 8
			and target.cell == Vector2i(4, 6) and rock.cell == Vector2i(4, 5)
			and f.units[3].hit_points == 14, "밀 수 없으면 충돌 피해만 주고 대상 앞에서 멈추며 연쇄 밀지 않는다: " + obstacle)
	var f: Fixture = _fixture()
	f.units[2].cell = Vector2i(4, 6)
	f.units[2].hit_points = 4
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.attack_prop(f.units[0], rock) and f.units[2].hit_points == 0
		and rock.cell == Vector2i(4, 8), "충돌로 전투 불능이 된 대상의 빈칸으로 바위가 계속 굴러간다")
	f = _fixture()
	f.units[2].cell = Vector2i(4, 6)
	f.actions.grid.pits = [Vector2i(4, 7)]
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], []).then_seeded()
	_check(await f.actions.attack_prop(f.units[0], rock) and f.units[2].hit_points == 0
		and f.units[2].cell == Vector2i(4, 7) and f.actions.get_props().is_empty(),
		"대상을 낭떠러지로 민 뒤 바위도 다음 낭떠러지에서 소멸한다")
	f = _fixture()
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(4, 6)
	for cell: Vector2i in [f.units[0].cell, Vector2i(4, 5), target.cell]:
		f.actions.grid.heights[cell] = 3
	f.actions.grid.water_cells = [Vector2i(4, 7)]
	f.actions.apply_status(f.units[0], target, "burn")
	f.actions.create_ground(f.units[0], Vector2i(4, 7), "burn")
	f.actions.grounds.add(f.units[3], Vector2i(4, 7), "fog", 8)
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([1, 1], [6, 4]).then_seeded()
	_check(await f.actions.attack_prop(f.units[0], rock) and target.cell == Vector2i(4, 7)
		and target.hit_points == 6 and target.get_status_count("burn") == 0
		and target.get_status_count("poison") == 1 and f.actions.get_props().is_empty(),
		"바위 밀기는 기존 물→낙하2피해→장판 착지를 거치고 바위는 높이차3에서 먼저 파괴된다")
	f = _fixture()
	f.units[2].cell = Vector2i(4, 6)
	f.actions.grid.heights[f.units[0].cell] = 2
	f.actions.grid.heights[Vector2i(4, 5)] = 2
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.attack_prop(f.units[0], rock) and f.units[2].hit_points == 12
		and f.actions.get_props().is_empty(), "높이차2 파괴는 같은 칸의 유닛 충돌 피해보다 먼저 적용한다")


func _test_rock_interruptions() -> void:
	for pit: bool in [false, true]:
		var f: Fixture = _fixture()
		f.units[3].hit_points = 0
		f.units[2].cell = Vector2i(4, 6)
		f.units[2].hit_points = 5 if pit else 4
		if pit:
			f.actions.grid.pits = [Vector2i(4, 7)]
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		var preview: RefCounted = f.actions.preview_rock(f.units[0], rock)
		_check(preview.get("cells") == [] and preview.get("reason") == "전투가 끝나 멈춤",
			"미리보기도 충돌/낙사로 전투가 끝나면 남은 굴림을 예측하지 않는다")
		f.actions.dice = _dice_for([], []).then_seeded()
		_check(await f.actions.attack_prop(f.units[0], rock) and f.actions.is_over()
			and rock.cell == Vector2i(4, 5), "실제 충돌/낙사로 전투가 끝나면 바위의 남은 이동을 중단한다")
	for change: String in ["reset", "unit_remove", "rock_remove", "rock_move", "over"]:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[2]
		target.cell = Vector2i(4, 6)
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		var callback: Callable = func() -> void:
			match change:
				"reset":
					f.actions.initialize(f.units, f.turns)
					f.actions.create_prop(Vector2i(4, 5), "rock")
					target.cell = Vector2i(8, 8)
				"unit_remove":
					f.units.erase(target)
				"rock_remove":
					f.actions.grid.props.erase(rock)
				"rock_move":
					rock.cell = Vector2i(8, 8)
				"over":
					f.actions.incapacitate(target)
					f.actions.incapacitate(f.units[3])
		f.actions.hit_landed.connect(callback)
		f.actions.dice = _dice_for([], []).then_seeded()
		var executed: bool = await f.actions.attack_prop(f.units[0], rock)
		f.actions.hit_landed.disconnect(callback)
		_check(executed and not f.actions.busy and f.hits.size() == 1
			and rock.cell == (Vector2i(8, 8) if change == "rock_move" else Vector2i(4, 5)),
			"충돌 callback의 reset/유닛제거/물체제거·이동/종료는 남은 굴림을 중단한다: " + change)
		if change == "reset":
			var replacement: CombatGrid.Prop = f.actions.grid.prop_at(Vector2i(4, 5))
			_check(replacement != rock and replacement != null and replacement.hit_points == 6
				and target.cell == Vector2i(8, 8) and target.hit_points == 8,
				"초기화 callback의 새 바위나 바뀐 유닛에 지난 충돌을 다시 적용하지 않는다")
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(4, 6)
	for cell: Vector2i in [f.units[0].cell, Vector2i(4, 5), target.cell]:
		f.actions.grid.heights[cell] = 3
	f.actions.grid.water_cells = [Vector2i(4, 7)]
	f.actions.apply_status(f.units[0], target, "burn")
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	var reset: Array[bool] = [false]
	var callback: Callable = func() -> void:
		if reset[0] or target.cell != Vector2i(4, 7):
			return
		reset[0] = true
		f.actions.initialize(f.units, f.turns)
		target.cell = Vector2i(8, 8)
		target.hit_points = target.get_max_hit_points()
		f.actions.create_prop(Vector2i(1, 1), "rock")
		f.actions.create_ground(f.units[3], target.cell, "burn")
	f.actions.changed.connect(callback)
	f.actions.dice = _dice_for([], []).then_seeded()
	await f.actions.attack_prop(f.units[0], rock)
	f.actions.changed.disconnect(callback)
	_check(reset[0] and target.hit_points == 12 and target.get_status_count("burn") == 0
		and f.actions.get_props().size() == 1 and f.actions.grid.prop_at(Vector2i(1, 1)) != null,
		"물의 화상 해제 callback이 전투를 초기화하면 지난 낙하/새 장판을 적용하지 않는다")


func _test_rock_logs() -> void:
	var f: Fixture = _fixture()
	f.units[2].cell = Vector2i(4, 6)
	f.units[2].hit_points = 4
	f.units[3].hit_points = 0
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	var messages: Array[String] = []
	var record: Callable = func(message: String) -> void: messages.append(message)
	f.actions.logged.connect(record)
	f.actions.dice = _dice_for([], [])
	await f.actions.attack_prop(f.units[0], rock)
	_check("바위 충돌: 피해 4" in "\n".join(messages) and "전투가 끝나 멈춤" in messages[-1]
		and "피해 4" in messages[-1],
		"마지막 적을 쓰러뜨린 최종 정지 로그에도 충돌 피해 4를 남긴다")
	f.actions.logged.disconnect(record)
	f = _fixture()
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	messages.clear()
	f.actions.logged.connect(record)
	f.actions.dice = _dice_for([], [])
	await f.actions.attack_prop(f.units[0], rock)
	f.actions.logged.disconnect(record)
	_check(rock.cell == Vector2i(4, 8) and messages.filter(func(message: String) -> bool: return message.begins_with("바위")) == ["바위: 끝까지 굴러가 멈춤"],
		"3칸을 굴러도 칸마다 적지 않고 멈춘 줄 하나만 남긴다: " + str(messages))


func _test_rock_pit_reset_callbacks() -> void:
	for reset_at: String in ["turn_changed"]:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[2]
		target.cell = Vector2i(4, 6)
		f.actions.grid.pits = [Vector2i(4, 7)]
		var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
		var old_turns: CombatTurns = f.turns
		var reset_done: Array[bool] = [false]
		var stale: Array[String] = []
		var reset: Callable = func() -> void:
			if reset_done[0]:
				return
			reset_done[0] = true
			target.begin_stage(true)
			target.cell = Vector2i(8, 8)
			target.visible = true
			f.turns = CombatTurns.new()
			f.actions.initialize(f.units, f.turns)
			ScriptedDice.arrange_turns(f.turns, f.units, f.units)
			f.actions.create_prop(Vector2i(1, 1), "rock")
		var on_log: Callable = func(message: String) -> void:
			if reset_at == "ground_log" and "장판 해제" in message:
				reset.call()
			elif reset_done[0] and "낙사" in message:
				stale.append(message)
		var on_feedback: Callable = func(_unit: CombatUnit, text: String) -> void:
			if reset_done[0] and text == "낙사":
				stale.append(text)
		f.actions.logged.connect(on_log)
		f.actions.feedback.connect(on_feedback)
		if reset_at == "turn_changed":
			old_turns.changed.connect(reset)
		f.actions.dice = _dice_for([], []).then_seeded()
		await f.actions.attack_prop(f.units[0], rock)
		f.actions.logged.disconnect(on_log)
		f.actions.feedback.disconnect(on_feedback)
		if reset_at == "turn_changed":
			old_turns.changed.disconnect(reset)
		_check(reset_done[0] and target in f.turns.ordered_units and target.visible
			and target.hit_points == 12 and f.actions.grid.prop_at(Vector2i(1, 1)) != null,
			"낙사 중 초기화 callback 뒤 새 턴 목록/표시/바위를 보존한다: " + reset_at)
		_check(stale.is_empty() and rock.cell == Vector2i(4, 5),
			"낙사 중 초기화 callback 뒤 지난 낙사 로그/피드백/굴림을 중단한다: " + reset_at)


func _test_rock_landing_removal() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	var other: CombatUnit = f.units[3]
	target.cell = Vector2i(4, 6)
	other.cell = Vector2i(4, 8)
	f.actions.grid.water_cells = [Vector2i(4, 7)]
	f.actions.apply_status(f.units[0], target, "burn")
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	var removed: Array[bool] = [false]
	var callback: Callable = func() -> void:
		if not removed[0] and target.cell == Vector2i(4, 7):
			removed[0] = true
			f.units.erase(target)
	f.actions.changed.connect(callback)
	f.actions.dice = _dice_for([], []).then_seeded()
	await f.actions.attack_prop(f.units[0], rock)
	f.actions.changed.disconnect(callback)
	_check(removed[0] and target.hit_points == 8 and other.hit_points == 14
		and other.cell == Vector2i(4, 8) and rock.cell == Vector2i(4, 5) and f.hits.size() == 1,
		"착지의 화상 해제 callback이 대상을 제거하면 남은 굴림과 뒤 유닛 추가 피해를 중단한다")


func _test_rock_downhill_and_reentry() -> void:
	var f: Fixture = _fixture()
	f.actions.grid.heights[f.units[0].cell] = 2
	f.actions.grid.heights[Vector2i(4, 5)] = 2
	f.actions.grid.heights[Vector2i(4, 6)] = 1
	f.actions.grid.water_cells = [Vector2i(4, 7)]
	f.actions.create_ground(f.units[0], Vector2i(4, 6), "burn")
	f.actions.grounds.add(f.units[3], Vector2i(4, 7), "fog", 8)
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], [])
	_check(f.actions.preview_rock(f.units[0], rock).cells.size() == 3
		and await f.actions.attack_prop(f.units[0], rock) and rock.cell == Vector2i(4, 8)
		and rock.hit_points == 6 and f.actions.get_grounds().size() == 2,
		"높이 차1씩 내려가는 길과 물/장판은 바위를 바꾸지 않고3칸 진행을 허용한다")
	f = _fixture()
	f.units[2].cell = Vector2i(4, 6)
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	var attempts: Array[bool] = []
	var callback: Callable = func() -> void:
		ScriptedDice.start_turn(f.units[0])
		attempts.append(await f.actions.attack_prop(f.units[0], rock))
	f.actions.hit_landed.connect(callback)
	f.actions.dice = _dice_for([], []).then_seeded()
	await f.actions.attack_prop(f.units[0], rock)
	f.actions.hit_landed.disconnect(callback)
	_check(attempts == [false] and f.units[2].hit_points == 8 and f.hits.size() == 1,
		"충돌 기록은 callback 전에 남기고 자원을 다시 채운 재진입 호출도 busy로 막는다")
	f = _fixture()
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], [])
	f.units[0].is_stunned = true
	_check(not await f.actions.attack_prop(f.units[0], rock) and f.units[0].action_left == 1,
		"기절한 유닛은 바위 공격을 시작하지 않는다")
	f.units[0].is_stunned = false
	f.actions.busy = true
	_check(not await f.actions.attack_prop(f.units[0], rock), "바쁜 동안 바위 공격을 시작하지 않는다")
	f.actions.busy = false
	_check(not await f.actions.attack_prop(f.units[1], rock), "현재 조작자가 아니면 바위 공격을 시작하지 않는다")
	f.actions.initialize(f.units, f.turns)
	var replacement: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	_check(not await f.actions.attack_prop(f.units[0], rock) and replacement.cell == Vector2i(4, 5)
		and f.units[0].action_left == 1, "지난 전투 바위의 호출은 같은 칸의 새 바위를 굴리지 않는다")


func _test_rock_stun() -> void:
	var agility: CombatUnit.Ability = CombatUnit.Ability.AGILITY
	# 실패: 살아남은 풋내기 야만인은 민첩 d6의 절대실패면으로 DC 10에 실패해 기절하고, 시전자는 바위를 굴린 아군이다.
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(4, 6)
	var before: int = target.hit_points
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	_check(target.get_ability_modifier(agility) == 0 and target.get_defense_bonus() == 0,
		"기절 판정 전제: 풋내기 야만인의 장비 민첩 가감은 0이고 방어 가산도 0")
	# 바위는 3칸 굴러 대상을 3번 밀지만 내성굴림은 충돌 때 한 번만 굴린다. 준비값도 한 개뿐이다.
	f.actions.dice = _dice_for([1], [target.get_ability_sides(agility)])
	_check(await f.actions.attack_prop(f.units[0], rock) and target.is_stunned and target.stun_source == f.units[0]
		and target.hit_points == before - 4 and target.cell == Vector2i(4, 9),
		"살아남은 적은 민첩 내성에 실패하면 굴린 아군을 시전자로 기절하고 충돌 피해 뒤 밀린다")
	var name: String = target.get_display_name()
	var hit_index: int = f.logs.find("%s 바위 충돌: 피해 4 · HP %d" % [name, target.hit_points])
	var save_index: int = f.logs.find("%s 바위 충돌 민첩 내성굴림: 실패(절대실패) · 민첩 d%d × (10 이상 필요)" % [name, target.get_ability_sides(agility)])
	_check(hit_index >= 0 and save_index == hit_index + 1 and f.logs.find("%s: 기절" % name) == save_index + 1,
		"로그는 기존 충돌 줄 뒤에 민첩 내성 줄과 기절 결과 줄을 남긴다")
	# 기절 상태와 시전자는 유닛 저장에 그대로 실려 이어하기로 돌아온다.
	var saved: Dictionary = target.save_state(f.units)
	target.is_stunned = false
	target.stun_source = null
	target.load_state(saved, f.units)
	_check(target.is_stunned and target.stun_source == f.units[0],
		"기절 상태와 시전자는 저장 뒤에도 그대로 복원된다")

	# 아군이 바위에 쓰러지면 패배 화면에 보일 까닭을 남긴다.
	f = _fixture()
	f.units[1].cell = Vector2i(4, 6)
	f.units[1].hit_points = 1
	_check(await f.actions.attack_prop(f.units[0], f.actions.create_prop(Vector2i(4, 5), "rock"))
		and f.actions.resolution.fallen_causes == {f.units[1]: "바위 충돌"}, "바위에 쓰러진 까닭: %s" % f.actions.resolution.fallen_causes)

	# 성공: 풋내기 궁수는 민첩 d10의 눈 10이 DC 10과 같아 기절하지 않고, 같은 굴림의 밀기는 계속된다.
	f = _fixture()
	var archer: CombatUnit = f.units[3]
	archer.cell = Vector2i(4, 6)
	before = archer.hit_points
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	_check(archer.get_ability_modifier(agility) == 0 and archer.get_defense_bonus() == 0,
		"성공 판정 전제: 풋내기 궁수의 장비 민첩 가감은 0이고 방어 가산도 0")
	f.actions.dice = _dice_for([8], [archer.get_ability_sides(agility)])
	_check(await f.actions.attack_prop(f.units[0], rock) and not archer.is_stunned and archer.hit_points == before - 4
		and archer.cell == Vector2i(4, 9), "민첩 내성에 성공한 적은 기절하지 않고 충돌 피해 뒤 밀린다")
	_check(f.logs.find("%s: 저항" % archer.get_display_name()) >= 0,
		"민첩 내성 성공은 버팀 결과 줄을 남긴다")

	# 실패: 풋내기 궁수는 민첩 d10의 눈 9로 실패해 기절한다.
	f = _fixture()
	archer = f.units[3]
	archer.cell = Vector2i(4, 6)
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([7], [archer.get_ability_sides(agility)])
	_check(await f.actions.attack_prop(f.units[0], rock) and archer.is_stunned and archer.stun_source == f.units[0],
		"민첩 내성에 실패한 궁수는 굴린 아군을 시전자로 기절한다")

	# 아군: 굴린 유닛 옆의 아군도 똑같이 내성굴림을 하고, 실패하면 굴린 유닛을 시전자로 기절하며 기절 표시가 뜬다.
	f = _fixture()
	var ally: CombatUnit = f.units[1]
	ally.cell = Vector2i(4, 6)
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	var shown: Array[String] = []
	f.actions.resolution.status_applied.connect(func(unit: CombatUnit, kind: String) -> void:
		if unit == ally:
			shown.append(kind))
	f.actions.dice = _dice_for([1], [ally.get_ability_sides(agility)])
	_check(await f.actions.attack_prop(f.units[0], rock) and ally.is_stunned and ally.stun_source == f.units[0]
		and shown == ["stun"], "민첩 내성에 실패한 아군도 굴린 유닛을 시전자로 기절하고 기절 표시를 한 번 받는다")

	# 보스: 고철로봇은 기절 면역이라 내성굴림을 하지 않는다. 준비값이 없어 굴리면 실패로 남는다.
	f = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	boss.cell = Vector2i(4, 6)
	before = boss.hit_points
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.attack_prop(f.units[0], rock) and not boss.is_stunned and boss.hit_points == before - 4
		and boss.cell == Vector2i(4, 6) and rock.cell == Vector2i(4, 5),
		"보스는 충돌 피해만 받고 기절 내성굴림을 하지 않으며, 밀리지 않아 바위가 앞에서 멈춘다")

	# 충돌 피해로 쓰러진 대상은 내성굴림을 하지 않는다.
	f = _fixture()
	target = f.units[2]
	target.cell = Vector2i(4, 6)
	target.hit_points = 4
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.attack_prop(f.units[0], rock) and target.hit_points == 0 and not target.is_stunned,
		"충돌 피해로 쓰러진 대상은 내성굴림을 하지 않고 기절하지 않는다")


func _test_rock_stun_preview() -> void:
	# 미리보기 문구: 충돌 피해 뒤 살아남는 비보스에만 기절 위험을 붙이고 확률은 쓰지 않는다.
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.cell = Vector2i(4, 6)
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	var roll: CombatProps.RockRoll = f.actions.preview_rock(f.units[0], rock)
	var note: String = f.actions.rock_collision_note(roll, target)
	_check(note == "기절 위험" and "%" not in note, "살아남는 적 전사의 미리보기 문구는 확률 없이 기절 위험만 보인다")
	f.actions.grid.pits = [Vector2i(4, 7)]
	roll = f.actions.preview_rock(f.units[0], rock)
	_check(f.actions.rock_collision_note(roll, target) == "낙사 · 기절 위험",
		"밀려서 떨어지는 대상의 미리보기 문구는 낙사 뒤에 기절 위험을 붙인다")
	f = _fixture()
	target = f.units[2]
	target.cell = Vector2i(4, 6)
	target.hit_points = 4
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	roll = f.actions.preview_rock(f.units[0], rock)
	_check("기절 위험" not in f.actions.rock_collision_note(roll, target),
		"충돌 피해로 쓰러질 대상의 미리보기 문구에는 기절 위험을 붙이지 않는다")
	f = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	boss.cell = Vector2i(4, 6)
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	roll = f.actions.preview_rock(f.units[0], rock)
	_check("기절 위험" not in f.actions.rock_collision_note(roll, boss),
		"보스의 미리보기 문구에는 기절 위험을 붙이지 않는다")
	_check(roll.reason == "보스는 밀리지 않아 멈춤" and roll.cells.is_empty(), "바위 미리보기도 보스 앞에서 멈춘다: " + roll.reason)
	boss.hit_points = 4
	roll = f.actions.preview_rock(f.units[0], rock)
	_check(roll.cells.size() == 3 and not roll.destroyed, "충돌로 쓰러진 보스의 칸은 바위가 지나간다")


## 보스는 밀치기·강철 돌진·활 후려치기로 옮겨지지 않고 낭떠러지에도 떨어지지 않는다. 같은 자리의 일반 몬스터는 떨어진다(#1188).
func _test_boss_push_immunity() -> void:
	for boss_target: bool in [true, false]:
		for action: String in ["shove", "steel_charge", "bow_bash"]:
			var f: Fixture = _fixture()
			var actor: CombatUnit = f.units[0]
			var target: CombatUnit = f.units[2]
			var start: Vector2i = target.cell
			if action == "bow_bash":
				actor.kind = CombatUnit.Kind.ARCHER
			if boss_target:
				target.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
			target.hit_points = target.get_max_hit_points()
			f.actions.grid.pits = [Vector2i(6, 4)]
			ScriptedDice.start_turn(actor)
			var label: String = "%s %s" % ["보스" if boss_target else "일반 몬스터", action]
			if action == "shove":
				target.is_stunned = not boss_target
				_check(f.actions.can_target(actor, target, "shove") != boss_target, label + ": 대상 지정")
				if boss_target:
					# 밀 수 있는 아군도 곁에 없어야 버튼이 꺼지고 이유가 보인다.
					f.units[1].cell = Vector2i(0, 9)
					_check(not f.actions.can_use(actor, "shove")
						and f.actions.unavailable_reason(actor, "shove") == "보스는 밀리지 않음", label + ": 꺼진 이유")
				f.actions.shove(actor, target)
				_check((actor.bonus_action_left == 1) == boss_target, label + ": 보스에게는 보조 행동을 쓰지 않음")
			else:
				var sides: int = actor.get_ability_sides(CombatUnit.Ability.STRENGTH)
				if action == "bow_bash":
					sides = actor.get_ability_sides(CombatUnit.Ability.FINESSE)
				f.actions.dice = _dice_for([sides, 1], [sides, sides])
				await f.actions.call(action, actor, target)
				# 피해는 가장 낮은 눈이다. 전사의 힘 d20도 궁수의 솜씨 d20도 6이다.
				var damage: int = 6
				_check(not boss_target or (target.hit_points == target.get_max_hit_points() - damage and actor.cell == Vector2i(4, 4)),
					label + ": 보스는 피해만 받고 전사는 전진하지 않음 HP %d" % target.hit_points)
			_check((target.hit_points > 0 and target.cell == start) if boss_target else target.hit_points == 0,
				label + ": 보스는 제자리, 일반 몬스터는 낙사")
	# 강철 돌진으로 쓰러뜨린 보스의 칸으로는 전진한다.
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	var boss_cell: Vector2i = boss.cell
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 1
	ScriptedDice.start_turn(f.units[0])
	var sides: int = f.units[0].get_ability_sides(CombatUnit.Ability.STRENGTH)
	f.actions.dice = _dice_for([sides, 1], [sides, sides])
	await f.actions.steel_charge(f.units[0], boss)
	_check(boss.hit_points == 0 and f.units[0].cell == boss_cell, "강철 돌진으로 보스를 쓰러뜨리면 그 칸으로 전진")


func _test_rock_scene_input() -> void:
	var scene: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle: Node2D = scene.get_node("Battle") as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.crate_cells = []
	battle.stages[0] = stage
	root.add_child(scene)
	battle.set_process(false)
	battle.call("start_battle")
	# #624: 화면 좌표로 누르는 검사라 카메라가 행동 유닛을 따라 움직이지 않게 한다(따라가기는 combat_hud_camera_test가 본다).
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var units: Array[CombatUnit] = battle.get("units")
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var map: CombatMap = battle.get("map") as CombatMap
	var hud: CombatTurnHud = battle.get("hud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, units)
	units[1].cell = Vector2i(1, 2)
	# 밀치기를 허용하는 인접 적은 바위 그림을 가리지 않는 쪽에 둔다.
	units[2].cell = Vector2i(1, 5)
	var rock: CombatGrid.Prop = actions.create_prop(Vector2i(1, 3), "rock")
	var point: Vector2 = map.get_global_transform_with_canvas() * (map.map_to_surface(rock.cell) + Vector2(0, -7))
	await _click(point)
	_check(selection.preview_prop == rock and units[0].action_left == 1 and units[1].hit_points == 9,
		"실제 바위 몸통 첫 클릭은 비용/충돌 피해 없이 미리보기를 연다")
	_check(not hud.prop_tag.visible, "깎이지 않는 바위에는 내구도 이름표가 없다")
	_check("바위" in hud.preview_label.text and "아군 피해 4" in hud.preview_label.text
		and "좌클릭 한 번 더: 굴리기" in hud.preview_label.text and "오른쪽 위" in hud.preview_label.text
		and "앞 유닛이 밀릴 칸이 없어 멈춤" in hud.preview_label.text,
		"바위 안내는 같은 충돌규칙의 방향/경로/정지와 아군 피해 4를 표시한다")
	actions.grid.pits.append(Vector2i(1, 1))
	battle.call("_update_turn_ui")
	_check("아군 피해 4: %s · 낙사" % units[1].get_display_name() in hud.preview_label.text,
		"바위 안내의 충돌 대상 뒤에 밀려서 받는 낙사를 붙인다")
	actions.grid.pits.erase(Vector2i(1, 1))
	battle.call("_update_turn_ui")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(selection.preview_prop == null and rock.cell == Vector2i(1, 3), "바위 미리보기를 우클릭으로 취소한다")
	hud.action_selected.emit("shove")
	await _click(point)
	await _click(point)
	_check(units[0].action_left == 1 and units[1].hit_points == 9 and "기본 공격만" in hud.preview_label.text,
		"유닛 스킬로 바위 몸통을 재클릭해도 굴리지 않는다")
	hud.action_selected.emit("attack")
	actions.dice = _dice_for([], []).then_seeded()
	await _click(point)
	await _click(point)
	_check(units[0].action_left == 0 and units[1].hit_points == 5
		and units[1].cell == Vector2i(1, 0) and rock.cell == Vector2i(1, 1)
		and selection.preview_prop == null and "바위" in hud.message_label.text
		and "피해 4" in hud.message_label.get_parsed_text().replace("\u00a0", " "),
		"실제 바위 두번 클릭은 아군을 두번 밀고 경계 앞에 멈추며 최종HUD로그에 피해 4를 보존한다")
	point = map.get_global_transform_with_canvas() * (map.map_to_surface(rock.cell) + Vector2(0, -7))
	await _click(point)
	await _click(point)
	_check(units[1].hit_points == 5 and "행동 없음" in hud.preview_label.text,
		"이동한 바위를 반복 선택해도 행동이 없으면 추가 충돌을 실행하지 않는다")
	units[0].cell = Vector2i(1, 2)
	ScriptedDice.start_turn(units[0])
	hud.action_selected.emit("attack")
	actions.changed.emit()
	await _click(point)
	await _click(point)
	_check(units[1].hit_points == 1 and rock.cell == Vector2i(1, 1),
		"새 굴림은 같은 대상에 다시4피해를 줄 수 있으며 경계 밖으로 연쇄 밀지 않는다")
	scene.free()
	await process_frame


func _test_crate_creation() -> void:
	var f: Fixture = _fixture()
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	_check(crate != null and crate.cell == Vector2i(4, 5) and crate.hit_points == 6,
		"빈 바닥에 내구도6 나무 상자를 생성한다")
	_check(f.actions.get_props() == [crate] and f.units.size() == 4,
		"환경 오브젝트는 유닛 배열에 들어가지 않는다")
	var copy: Array = f.actions.get_props()
	copy.clear()
	_check(f.actions.get_props().size() == 1, "조회 배열 변경으로 상자가 사라지지 않는다")


func _test_crate_blocks_routes() -> void:
	var f: Fixture = _fixture()
	f.actions.create_prop(Vector2i(4, 5), "crate")
	_check(f.actions.grid.is_blocked(Vector2i(4, 5))
		and f.actions.grid.path_to(f.units[0], Vector2i(4, 5)).is_empty(),
		"나무 상자 칸은 걷기 목적지가 아니다")
	_check(f.actions.grid.jump_path(f.units[0], Vector2i(4, 5)).is_empty()
		and f.actions.grid.jump_path(f.units[0], Vector2i(4, 6)) == [Vector2i(5, 5), Vector2i(4, 6)],
		"나무 상자 칸에는 착지할 수 없고 점프는 상자를 피해 대각선 중간 칸을 건너뛴다")
	f.actions.create_prop(Vector2i(3, 5), "crate")
	f.actions.create_prop(Vector2i(5, 5), "crate")
	_check(f.actions.grid.jump_path(f.units[0], Vector2i(4, 6)).is_empty(),
		"중간 칸 후보 셋이 모두 나무 상자면 점프 통과를 막는다")
	f.actions.create_prop(Vector2i(6, 4), "crate")
	_check(not f.actions.grid.can_shove(f.units[0], f.units[2])
		and f.actions.grid.pull_cells(f.units[0], f.units[3]) == [Vector2i(5, 3)],
		"상자 칸으로 밀치거나 끌지 않는다")


func _test_crate_attack() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	actor.armor = CRATE_ARMOR
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	f.actions.dice = _dice_for([4], [20])
	_check(f.actions.can_attack_prop(actor, crate) and await f.actions.attack_prop(actor, crate),
		"기본 공격으로 주변 나무 상자를 자동 명중한다")
	_check(crate.hit_points == 2 and actor.action_left == 0 and actor.bonus_action_left == 1
		and actor.reaction_left == 1 and actor.movement_left == 3 and f.hits.size() == 1,
		"상자는 힘 d20 눈 8 - 4 = 4 피해를 받고 행동 1만 소비한다")
	_check(not await f.actions.attack_prop(actor, crate) and crate.hit_points == 2,
		"행동이 없으면 상자를 다시 공격하거나 주사위를 굴리지 않는다")
	ScriptedDice.start_turn(actor)
	f.actions.dice = _dice_for([4], [20]).then_seeded()
	_check(await f.actions.attack_prop(actor, crate) and crate.hit_points == 0
		and f.actions.get_props().is_empty() and f.actions.can_move(actor, Vector2i(4, 5)),
		"상자를 부수면 즉시 빈 칸이 되어 기존 이동 경로가 열린다")
	_check(not await f.actions.attack_prop(actor, crate) and f.units.size() == 4,
		"파괴한 상자는 재공격/드랍/유닛 변경을 만들지 않는다")
	var refs: Array[WeakRef] = _uninitialized_action_refs(actor)
	_check(refs[0].get_ref() == null and refs[1].get_ref() == null and refs[2].get_ref() == null,
		"CombatActions와 status_clock·grounds는 강한 순환 참조 없이 해제된다")


func _uninitialized_action_refs(actor: CombatUnit) -> Array[WeakRef]:
	var uninitialized: CombatActions = CombatActions.new()
	uninitialized.grid.units = [actor]
	var uninit_crate: CombatGrid.Prop = uninitialized.create_prop(Vector2i(4, 5), "crate")
	_check(not uninitialized.can_attack_prop(actor, uninit_crate),
		"turns가 null이면 상자 공격 가능 여부는 거짓이다")
	return [weakref(uninitialized), weakref(uninitialized.status_clock), weakref(uninitialized.grounds)]


func _test_status_clock() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var archer: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	warrior.is_stunned = true
	warrior.stun_source = enemy
	warrior.fallen = true
	warrior.stealthed = true
	f.actions.apply_status(enemy, warrior, "burn")
	var overhead: Array = warrior.get_status_icons().map(func(entry: Dictionary) -> String: return entry["id"])
	var layout: Array[Dictionary] = warrior.get_status_layout(warrior.get_status_icons())
	_check(overhead == ["stun", "fallen", "burn", "stealth"] and layout.size() == 3
		and layout[2].has("more") and layout[2]["entries"].map(func(entry: Dictionary) -> String: return entry["id"]) == ["burn", "stealth"],
		"머리 위 상태 아이콘은 해로운 상태부터 2개, 나머지는 점 셋 (#963): %s" % str(overhead))
	_check((layout[2]["rect"] as Rect2).end.x - (layout[0]["rect"] as Rect2).position.x <= 32.0,
		"상태 아이콘 줄은 칸 하나의 폭을 넘지 않아 옆 유닛의 아이콘을 덮지 않음")
	warrior.stealthed = false
	var three: Array[Dictionary] = warrior.get_status_layout(warrior.get_status_icons())
	_check(three.size() == 3 and not three[2].has("more"), "셋까지는 모두 아이콘으로 보임")
	warrior.stealthed = true
	var ink: Image = CombatUnit.STATUS_DIGITS.get_texture_image(0, Vector2i(CombatUnit.STATUS_DIGITS_SIZE, 0), 0)
	_check(Array("0123456789+".split("")).all(func(letter: String) -> bool: return CombatUnit.STATUS_DIGITS.has_char(letter.unicode_at(0)))
		and ink.get_size() == Vector2i(72, 8), "상태 숫자와 +는 도트 숫자 그림에 모두 있음: %s" % ink.get_size())
	var bar_top: float = warrior.floor_offset_y + warrior.get_status_label_y() + 4.0
	var cell: Vector2 = TextServerManager.get_primary_interface().font_get_glyph_offset(CombatUnit.STATUS_DIGITS.get_rids()[0], Vector2i(8, 0), 0x33)
	var drop: float = cell.y + ink.get_height()
	_check(drop == CombatUnit.STATUS_DIGITS_DROP and CombatUnit.status_digits_y(layout[2]["rect"]) + drop <= bar_top,
		"상태 숫자는 HP 바를 가리지 않음: 숫자 아랫변 %s, 바 윗변 %s" % [CombatUnit.status_digits_y(layout[2]["rect"]) + drop, bar_top])
	var hidden_slot: Dictionary = warrior.status_slot_at((layout[2]["rect"] as Rect2).get_center())
	var stun_slot: Dictionary = warrior.status_slot_at((layout[0]["rect"] as Rect2).get_center())
	_check(hidden_slot.has("more") and (hidden_slot["entries"][1]["tooltip"] as String).begins_with("은신")
		and (stun_slot["entries"][0]["tooltip"] as String).begins_with("기절")
		and warrior.status_slot_at(Vector2(0, 40)).is_empty(),
		"상태 아이콘 호버 대상: 아이콘은 그 상태, 점 셋은 숨은 상태")
	var entries: Array[Dictionary] = CombatStatusClock.status_entries(warrior, 1)
	_check(entries.any(func(e: Dictionary) -> bool: return e.get("label") == "기절")
		and entries.any(func(e: Dictionary) -> bool: return e.get("label") == "팔랑크스 AC +1"),
		"CombatStatusClock HUD 상태 항목 생성")
	# 다음 선택을 바꾸는 것만 머리 위에, 걸린 것은 모두 유닛 정보에 보인다.
	var full: CombatUnit = f.units[1]
	full.antlion_turns = 2
	full.stone_armor_bonus = 2
	full.pull_cooldown = 1
	full.honor_recovery_hits = 1
	var sand: Array[Dictionary] = [CombatStatusClock.antlion_entry(13), CombatStatusClock.sandstorm_entry(Vector2i(2, 5))]
	var panel: Array = CombatStatusClock.status_entries(full, 1, ["water"], 0, sand).map(func(e: Dictionary) -> String: return e["id"])
	_check(panel == ["concentration", "antlion", "sandstorm", "water", "stone_armor", "phalanx", "honor_recovery", "cooldown"],
		"유닛 정보는 해로운 것, 이로운 것, 특성의 순서로 모두 보인다: %s" % str(panel))
	_check(full.get_status_icons().map(func(e: Dictionary) -> String: return e["id"]) == ["concentration", "stone_armor"],
		"머리 위에는 집중과 모래갑옷만 보인다")
	for id: String in panel:
		var icons: Array = CombatStatusClock.status_entries(full, 1, ["water"], 0, sand).filter(func(e: Dictionary) -> bool: return e["id"] == id)
		_check(CombatUnit.status_icon(icons[0]["icon"]) != null, "%s의 그림이 있다" % id)
	full.clear_unit_effects()
	warrior.disengaged = true
	warrior.honor_recovery_hits = 2
	CombatStatusClock.on_group_confirmed([warrior])
	_check(not warrior.disengaged and warrior.honor_recovery_hits == 0,
		"묶음 확정 시 이번 턴형 효과 초기화")
	warrior.aegisal_left = 3
	warrior.oil_slipped = true
	CombatStatusClock.clear_on_stage_start(warrior)
	_check(not warrior.is_stunned and warrior.status_effects.is_empty() and warrior.aegisal_left == 0
		and not warrior.stealthed and not warrior.fallen and not warrior.oil_slipped,
		"스테이지 시작 시 상태·잔류 효과 초기화")
	_check(CombatStatusClock.is_valid_slots([[2, 0, false]], 4)
		and not CombatStatusClock.is_valid_slots([[2, 2, false]], 4)
		and not CombatStatusClock.is_valid_slots([[2, 0, false], [2, 1, true]], 4),
		"시계 슬롯 단독 검증")
	var saved_units: Array = [
		{"hit_points": 10, "stunned": true, "stun_source": 2},
		{"hit_points": 10, "stunned": false, "stun_source": -1},
		{"hit_points": 0, "stunned": false, "stun_source": -1},
	]
	_check(not CombatStatusClock.is_valid_cross_state([], saved_units, [0, 1])
		and CombatStatusClock.is_valid_cross_state([[2, 0, false]], saved_units, [0, 1])
		and not CombatStatusClock.is_valid_cross_state([[0, 1, false]], saved_units, [0, 1]),
		"시계 슬롯과 기절 출처 교차 검증")
	_check(archer.hit_points > 0, "유닛 fixture 유지")
	# 과부하 화상 부여 루프 중 전투가 재초기화되면 남은 대상에 화상이나 로그를 남기지 않고 중단한다.
	var r: Fixture = _fixture()
	var robot: CombatUnit = r.units[2]
	robot.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	robot.cell = Vector2i(4, 4)
	robot.hit_points = robot.overload_threshold()
	robot.overloaded = true
	r.units[0].cell = Vector2i(3, 4)
	r.units[1].cell = Vector2i(5, 4)
	r.actions.dice = _dice_for([], [])
	r.logs.clear()
	var triggered: Array[CombatUnit] = []
	var restart_on_burn: Callable = func(target: CombatUnit, kind: String) -> void:
		if kind == "burn":
			triggered.append(target)
			r.actions.initialize([r.units[3]], CombatTurns.new())
	r.actions.status_applied.connect(restart_on_burn)
	r.actions.status_clock.on_turn_started(robot)
	r.actions.status_applied.disconnect(restart_on_burn)
	_check(triggered == [r.units[0]] and r.units[0].get_status_count("burn") == 1
		and r.units[1].get_status_count("burn") == 0
		and not r.logs.any(func(line: String) -> bool: return "화상 부여" in line),
		"과부하 화상 부여 중 revision이 바뀌면 남은 대상 처리와 로그를 즉시 중단")


func _floor_item(f: Fixture, kind_index: int = 0) -> Dictionary:
	var dice: CombatDice = CombatDice.new()
	dice.seed = 40 + kind_index
	return f.actions.loot.roll_item(dice, 1)


func _test_crate_drop() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	# 피해 6으로 한 번에 부순다. 이어서 카테고리 1(무기), 무기 선택 1(철검), 무기 수치 1막 범위 공격 2·피해 3.
	f.actions.dice = _dice_for([2, 1, 1, 2, 3], [20, 56, 2, 2, 3])
	_check(await f.actions.attack_prop(actor, crate) and f.actions.get_props().is_empty(),
		"내구도 6 상자를 한 번에 부순다")
	var dropped: Dictionary = f.actions.floor_loot.item_at(Vector2i(4, 5))
	_check(f.actions.loot.kind_of(dropped) == "weapon" and dropped.get("stats") == {"attack_bonus": 2, "damage_bonus": 3}
		and f.actions.floor_loot.cells() == [Vector2i(4, 5)] and f.actions.floor_loot.picked.is_empty(),
		"부서지는 순간 기존 드랍 풀의 아이템 1개가 그 칸에 떨어진다")
	_check(f.logs.any(func(line: String) -> bool: return line.contains("나무 상자 파괴: 철검이 떨어짐")),
		"파괴 로그에 떨어진 종류를 적는다: " + str(f.logs))
	var partial: Fixture = _fixture()
	var other: CombatGrid.Prop = partial.actions.create_prop(Vector2i(4, 5), "crate")
	partial.units[0].armor = CRATE_ARMOR
	partial.actions.dice = _dice_for([4], [20])
	await partial.actions.attack_prop(partial.units[0], other)
	_check(partial.actions.floor_loot.cells().is_empty(), "부서지기 전에는 아이템이 떨어지지 않는다")
	# 막 번호가 수치 범위를 정한다.
	var third: Fixture = _fixture()
	third.actions.act_number = 3
	var rock_crate: CombatGrid.Prop = third.actions.create_prop(Vector2i(4, 5), "crate")
	third.actions.dice = _dice_for([2, 1, 1, 5, 7], [20, 56, 2, 6, 9])
	await third.actions.attack_prop(third.units[0], rock_crate)
	_check(third.actions.floor_loot.item_at(Vector2i(4, 5)).get("stats") == {"attack_bonus": 5, "damage_bonus": 7},
		"3막 상자는 3막 수치 범위로 굴린다")


func _test_floor_loot_pickup() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	f.units[2].cell = Vector2i(9, 0)
	f.units[3].cell = Vector2i(9, 1)
	var item: Dictionary = _floor_item(f)
	var skipped: Dictionary = _floor_item(f, 1)
	f.actions.floor_loot.drop(Vector2i(4, 6), item)
	f.actions.floor_loot.drop(Vector2i(4, 5), skipped)
	f.actions.dice = _dice_for([], [])
	# 걷기는 지나가는 칸도 줍고 이동력·행동을 더 쓰지 않는다. 더 쓰면 드러나도록 이동력을 1 남긴다.
	actor.movement_left = 4
	_check(await f.actions.move_to(actor, Vector2i(4, 7)) and actor.movement_left == 1
		and actor.action_left == 1 and actor.bonus_action_left == 1,
		"걷기: 이동 비용 3만 쓴다")
	_check(f.actions.floor_loot.picked == [skipped, item] and f.actions.floor_loot.cells().is_empty(),
		"걷기: 지나간 두 칸의 아이템을 모두 줍는다")
	_check(f.logs.any(func(line: String) -> bool: return line.contains("획득")), "획득 로그를 남긴다")
	# 점프는 건너뛴 칸을 줍지 않고 착지 칸만 줍는다.
	var j: Fixture = _fixture()
	j.units[2].cell = Vector2i(9, 0)
	j.units[3].cell = Vector2i(9, 1)
	var over: Dictionary = _floor_item(j)
	var landing: Dictionary = _floor_item(j, 1)
	j.actions.floor_loot.drop(Vector2i(4, 5), over)
	j.actions.floor_loot.drop(Vector2i(4, 6), landing)
	j.actions.dice = _dice_for([], [])
	_check(await j.actions.jump_to(j.units[0], Vector2i(4, 6)) and j.actions.floor_loot.picked == [landing]
		and j.actions.floor_loot.item_at(Vector2i(4, 5)) == over, "점프: 착지 칸만 줍고 건너뛴 칸은 줍지 않는다")
	# 적은 줍지 않고 아이템은 그대로 남는다.
	var e: Fixture = _fixture()
	e.units[0].cell = Vector2i(0, 0)
	e.units[1].cell = Vector2i(0, 1)
	e.units[3].cell = Vector2i(9, 1)
	var enemy_item: Dictionary = _floor_item(e)
	e.actions.floor_loot.drop(Vector2i(5, 5), enemy_item)
	ScriptedDice.arrange_turns(e.turns, e.units, [e.units[2]])
	e.actions.dice = _dice_for([], [])
	_check(await e.actions.move_to(e.units[2], Vector2i(5, 5)) and e.units[2].cell == Vector2i(5, 5)
		and e.actions.floor_loot.picked.is_empty() and e.actions.floor_loot.item_at(Vector2i(5, 5)) == enemy_item,
		"적이 아이템 칸에 서도 줍지 않고 아이템이 남는다")
	# 적이 떠난 뒤 아군이 도착하면 줍는다.
	e.units[2].cell = Vector2i(9, 0)
	e.units[0].cell = Vector2i(5, 4)
	ScriptedDice.arrange_turns(e.turns, e.units, [e.units[0]])
	_check(await e.actions.move_to(e.units[0], Vector2i(5, 5)) and e.actions.floor_loot.picked == [enemy_item],
		"적이 떠난 칸에 아군이 도착하면 줍는다")
	# 쓰러진 아군은 줍지 않는다: 기회 공격으로 쓰러지는 이동은 도착하지 못한다.
	var d: Fixture = _fixture()
	d.units[0].hit_points = 0
	d.actions.floor_loot.drop(Vector2i(4, 4), _floor_item(d))
	d.actions.resolution.pick_up(d.units[0])
	_check(d.actions.floor_loot.picked.is_empty(), "전투 불능 유닛은 줍지 않는다")
	# 전투가 끝난 뒤의 도착은 줍지 않는다.
	var o: Fixture = _fixture()
	o.units[2].hit_points = 0
	o.units[3].hit_points = 0
	o.actions.floor_loot.drop(Vector2i(4, 4), _floor_item(o))
	o.actions.resolution.pick_up(o.units[0])
	_check(o.actions.is_over() and o.actions.floor_loot.picked.is_empty(), "전투가 끝난 뒤에는 줍지 않는다")


func _test_floor_loot_forced_moves() -> void:
	# 밀치기: 같은 편 아군도 밀 수 있다. 도착 칸의 아이템은 밀린 아군이 줍는다.
	var f: Fixture = _fixture()
	f.units[2].cell = Vector2i(9, 0)
	f.units[3].cell = Vector2i(9, 1)
	var item: Dictionary = _floor_item(f)
	f.actions.floor_loot.drop(Vector2i(2, 4), item)
	f.actions.dice = _dice_for([], []).then_seeded()
	var pushed: bool = false
	for seed_value: int in range(1, 40):
		f.actions.dice = CombatDice.new()
		f.actions.dice.seed = seed_value
		f.units[1].cell = Vector2i(3, 4)
		ScriptedDice.start_turn(f.units[0])
		if f.actions.shove(f.units[0], f.units[1]) and f.units[1].cell == Vector2i(2, 4):
			pushed = true
			break
	_check(pushed and f.actions.floor_loot.picked == [item] and f.actions.floor_loot.cells().is_empty(),
		"밀치기 도착 칸의 아이템은 밀려난 아군이 줍는다")
	# 밀려난 적은 줍지 않는다.
	var e: Fixture = _fixture()
	e.units[3].cell = Vector2i(9, 1)
	e.actions.floor_loot.drop(Vector2i(6, 4), _floor_item(e))
	var shoved: bool = false
	for seed_value: int in range(1, 40):
		e.actions.dice = CombatDice.new()
		e.actions.dice.seed = seed_value
		e.units[2].cell = Vector2i(5, 4)
		ScriptedDice.start_turn(e.units[0])
		if e.actions.shove(e.units[0], e.units[2]) and e.units[2].cell == Vector2i(6, 4):
			shoved = true
			break
	_check(shoved and e.actions.floor_loot.picked.is_empty() and e.actions.floor_loot.cells() == [Vector2i(6, 4)],
		"밀려난 적은 아이템을 줍지 않는다")


func _test_crate_action_availability() -> void:
	var f: Fixture = _fixture()
	f.units[2].cell = Vector2i(9, 9)
	f.units[3].cell = Vector2i(8, 9)
	f.units[0].movement_left = 0
	f.actions.create_prop(Vector2i(4, 5), "crate")
	_check(f.actions.can_use(f.units[0], "attack") and f.actions.has_available_action(f.units[0]),
		"유닛 대상이 없어도 상자가 사거리 안이면 기본 공격을 사용할 수 있다")
	_check(not f.actions.can_use(f.units[0], "shock") and not f.actions.can_use(f.units[0], "mark"),
		"상자는 유닛 전용 스킬의 사용 가능 대상을 늘리지 않는다")


func _test_crate_stage() -> void:
	var scene: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle: Node2D = scene.get_node("Battle") as Node2D
	root.add_child(scene)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var actions: CombatActions = battle.get("actions") as CombatActions
	var units: Array[CombatUnit] = battle.get("units")
	var crate: CombatGrid.Prop = actions.grid.prop_at(Vector2i(4, 9))
	_check(crate != null and crate.hit_points == 6 and actions.get_props().size() == 2
		and units.size() == 8, "실제1막1스테이지는 아군2명·새끼 거미6마리와(4,9)의 상자/(9,8)의 바위로 시작한다")
	var rock: CombatGrid.Prop = actions.grid.prop_at(Vector2i(9, 8))
	_check(rock != null and rock.kind == "rock" and actions.grid.water_cells == [Vector2i(6, 4), Vector2i(7, 4)]
		and actions.grid.pits == [Vector2i(8, 4)] and actions.grid.height_at(Vector2i(0, 1)) == 1
		and actions.grid.height_at(Vector2i(0, 2)) == 2 and actions.grid.height_at(Vector2i(1, 4)) == 2,
		"실제 첫 전투에 승인한 바위/물/낭떠러지/높이1·2 대표지형을 배치한다")
	if crate != null:
		battle.call("_start_stage", true)
		var restored: CombatGrid.Prop = actions.grid.prop_at(Vector2i(4, 9))
		_check(restored != null and restored != crate and restored.hit_points == 6
			and actions.get_props().size() == 2 and actions.grid.prop_at(Vector2i(9, 8)) != rock,
			"스테이지를 새로 열면 상자와 바위의 초기 위치/상자 내구도를 새로 만든다")
	scene.free()
	await process_frame


func _test_crate_scene_input() -> void:
	var scene: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle: Node2D = scene.get_node("Battle") as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.crate_cells = [Vector2i(1, 3)]
	battle.stages[0] = stage
	root.add_child(scene)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var units: Array[CombatUnit] = battle.get("units")
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var map: CombatMap = battle.get("map") as CombatMap
	var hud: CombatTurnHud = battle.get("hud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, units)
	var crate: CombatGrid.Prop = actions.grid.prop_at(Vector2i(1, 3))
	var point: Vector2 = map.get_global_transform_with_canvas() * (map.map_to_surface(crate.cell) + Vector2(0, -7))
	var is_cracked: Callable = func() -> bool:
		return "crate_cracked" in (map.prop_marker(crate).get_node("Sprite") as Sprite2D).texture.resource_path
	var tag_text: Callable = func() -> String:
		return (hud.prop_tag.get_child(0) as RichTextLabel).get_parsed_text() if hud.prop_tag.visible else ""
	_check(tag_text.call() == "" and not is_cracked.call(), "겨누지 않은 온전한 상자에는 내구도 이름표와 금이 없다")
	await _click(point)
	_check(selection.preview_prop == crate and crate.hit_points == 6 and units[0].action_left == 1,
		"상자 몸통의 첫 좌클릭은 기본 공격 미리보기이며 피해와 비용이 없다")
	_check(tag_text.call() == "내구도 6/6" and not is_cracked.call(), "겨눈 상자 위에 내구도를 글자로 적는다: %s" % tag_text.call())
	_check(hud.preview_label.visible, "내구도 이름표가 떠도 피해 범위 안내 줄은 남는다")
	_check_prop_tag_place(hud, map, crate, units)
	_check("내구도" not in hud.preview_label.text and "6~24" in hud.preview_label.text,
		"상자 안내는 현재 피해 범위(힘 d20)를 표시하고, 이름표에 있는 내구도는 되풀이하지 않는다")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(selection.preview_prop == null and crate.hit_points == 6,
		"우클릭으로 상자 미리보기를 취소하며 막힌 칸으로 이동하지 않는다")
	_check(tag_text.call() == "", "우클릭으로 겨눔을 풀면 내구도 이름표가 사라진다")
	hud.action_selected.emit("attack")
	await _click(point)
	var aimed_tag: bool = tag_text.call() == "내구도 6/6"
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_1
	key.physical_keycode = KEY_1
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	key = key.duplicate() as InputEventKey
	key.pressed = false
	Input.parse_input_event(key)
	await process_frame
	_check(aimed_tag and selection.preview_prop == null and tag_text.call() == "",
		"숫자 키로 동작을 다시 골라 겨눔을 풀어도 내구도 이름표가 사라진다")
	units[2].cell = Vector2i(1, 5)
	actions.changed.emit()
	hud.action_selected.emit("shove")
	await _click(point)
	await _click(point)
	_check(crate.hit_points == 6 and units[0].action_left == 1 and "기본 공격만" in hud.preview_label.text,
		"유닛 스킬 선택 상태로 상자를 재클릭해도 실행하지 않는다")
	hud.action_selected.emit("attack")
	units[0].armor = CRATE_ARMOR
	actions.dice = _dice_for([4], [20])
	await _click(point)
	var tags_at_hit: Array[String] = [tag_text.call()]
	var note_hit: Callable = func(_prop: Object) -> void: tags_at_hit.append(tag_text.call())
	actions.damaged.connect(note_hit)
	await _click(point)
	actions.damaged.disconnect(note_hit)
	_check(tags_at_hit == (["내구도 6/6", ""] as Array[String]), "공격을 시작하면 옛 내구도 이름표가 타격 전에 사라진다: %s" % [tags_at_hit])
	_check(crate.hit_points == 2 and units[0].action_left == 0 and "내구도 2/6" in hud.message_label.get_parsed_text().replace("\u00a0", " "),
		"실제 상자 두번 클릭은 피해와 행동 소비를 로그에 반영한다")
	_check(selection.preview_prop == null and tag_text.call() == "" and is_cracked.call(), "깎인 상자는 겨누지 않아도 금이 가 있다")
	await _click(point)
	_check(tag_text.call() == "내구도 2/6" and is_cracked.call(), "깎인 상자를 겨누면 남은 내구도를 적는다: %s" % tag_text.call())
	await _click(point)
	_check(crate.hit_points == 2 and "행동 없음" in hud.preview_label.text,
		"행동이 없으면 상자 안내에서 사유를 표시하고 반복 실행을 막는다")
	ScriptedDice.start_turn(units[0])
	hud.action_selected.emit("attack")
	actions.dice = _dice_for([4], [20]).then_seeded()
	await _click(point)
	await _click(point)
	_check(actions.get_props().is_empty() and selection.preview_prop == null
		and "파괴" in hud.message_label.text and actions.can_move(units[0], Vector2i(1, 3)),
		"상자 파괴 후 대상 표시를 지우고 열린 길과 파괴 로그를 갱신한다")
	actions.create_prop(Vector2i(1, 3), "crate")
	await _click(point)
	actions.initialize(units, turns)
	actions.changed.emit()
	_check(selection.preview_prop == null and hud.preview_label.text.is_empty(),
		"외부 전투 초기화로 사라진 상자의 미리보기와 안내를 즉시 지운다")
	scene.free()
	await process_frame


## 내구도 이름표는 상자 바로 위에 있고, 뒤 칸 유닛의 HP 바를 덮을 자리면 아래로 내려간다. 화면과 패널 밖으로 나가지 않는다.
func _check_prop_tag_place(hud: CombatTurnHud, map: CombatMap, crate: CombatGrid.Prop, units: Array[CombatUnit]) -> void:
	var ends: PackedVector2Array = map.prop_ends(crate)
	hud.show_prop_durability(crate, map, [])
	var tag: Rect2 = hud.prop_tag.get_global_rect()
	_check(tag.end.y <= ends[1].y and ends[1].y - tag.end.y < 12.0 and absf(tag.get_center().x - ends[1].x) < tag.size.x * 0.5,
		"내구도 이름표는 상자 바로 위에 있다: %s / %s" % [tag, ends])
	var behind: CombatUnit = units[0]
	var place: Vector2 = behind.position
	# HP 바가 이름표 가운데에 오도록 유닛을 옮긴다.
	behind.position += (tag.get_center() - behind.bar_screen_rect().get_center()) / behind.get_global_transform_with_canvas().get_scale()
	hud.show_prop_durability(crate, map, units)
	tag = hud.prop_tag.get_global_rect()
	_check(tag.position.y >= ends[0].y and not tag.intersects(behind.bar_screen_rect()), "HP 바를 덮을 자리면 이름표가 상자 아래로 간다: %s" % tag)
	_check(hud.get_viewport_rect().encloses(tag) and hud.panel_rects().all(func(panel: Rect2) -> bool: return not panel.intersects(tag)),
		"내구도 이름표는 화면 안에 있고 고정 패널과 겹치지 않는다: %s" % tag)
	behind.position = place
	hud.show_prop_durability(crate, map, units)


func _test_crate_boundaries() -> void:
	var f: Fixture = _fixture()
	f.actions.grid.pits = [Vector2i(2, 2)]
	f.actions.grid.blocked_cells = [Vector2i(2, 3)]
	for cell: Vector2i in [Vector2i(-1, 0), Vector2i(10, 0), Vector2i(2, 2), Vector2i(2, 3), f.units[0].cell]:
		_check(f.actions.create_prop(cell, "crate") == null, "유효하지 않은 상자 시작 칸 거부: " + str(cell))
	_check(f.actions.create_prop(Vector2i(4, 5), "unknown") == null, "알 수 없는 환경 오브젝트 종류 거부")
	f.actions.grid.water_cells = [Vector2i(2, 4)]
	# 물 칸에는 불 장판이 생기지 않으므로(환경요소 6장) 독안개 장판을 깐다.
	f.actions.grounds.add(f.units[0], Vector2i(2, 4), "fog", 6)
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(2, 4), "crate")
	_check(crate != null and f.actions.get_grounds().size() == 1
		and f.actions.create_prop(Vector2i(2, 4), "crate") == null,
		"물과 기존 장판 위에 상자를 만들되 다른 물체와 겹치지 않는다")
	f.actions.initialize(f.units, f.turns)
	_check(f.actions.get_props().is_empty() and f.actions.get_grounds().is_empty(),
		"전투 초기화는 지난 물체와 장판을 남기지 않는다")
	var target: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	var actor: CombatUnit = f.units[0]
	f.actions.dice = _dice_for([], [])
	actor.is_stunned = true
	_check(not await f.actions.attack_prop(actor, target) and actor.action_left == 1, "기절한 유닛은 상자 공격 비용을 쓰지 않는다")
	actor.is_stunned = false
	f.actions.busy = true
	_check(not await f.actions.attack_prop(actor, target), "바쁜 동안 상자 공격 거부")
	f.actions.busy = false
	_check(not await f.actions.attack_prop(f.units[1], target), "현재 조작하지 않는 유닛의 상자 공격 거부")
	f.actions.grid.heights[target.cell] = 2
	_check(not await f.actions.attack_prop(actor, target) and target.hit_points == 6,
		"근접 공격은 높이 차2의 상자를 공격하지 않는다")
	actor.kind = CombatUnit.Kind.ARCHER
	actor.armor = {"kind": "armor", "stats": {"finesse_modifier": -4}}
	f.actions.dice = _dice_for([2], [20])
	_check(await f.actions.attack_prop(actor, target) and target.hit_points == 4,
		"원거리 공격은 높이 차2에서도 피해 2를 준다(솜씨 d20 눈 6 + 장비 솜씨 가감 -4 + 피해 보정 0)")
	ScriptedDice.start_turn(actor)
	f.actions.initialize(f.units, f.turns)
	var replacement: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	f.actions.dice = _dice_for([], [])
	_check(not await f.actions.attack_prop(actor, target) and replacement.hit_points == 6 and actor.action_left == 1,
		"같은 칸에 새 상자가 있어도 지난 전투의 대상을 재사용하지 않는다")
	var far: CombatGrid.Prop = f.actions.create_prop(Vector2i(9, 9), "crate")
	_check(not await f.actions.attack_prop(actor, far) and far.hit_points == 6 and actor.action_left == 1,
		"원거리 기본 공격도 현재 사거리 밖의 상자를 공격하지 않는다")
	_check(not await f.actions.attack_prop(null, replacement) and not await f.actions.attack_prop(actor, null),
		"유효하지 않은 행위자나 환경 오브젝트를 거부한다")


func _test_crate_ai_path() -> void:
	var f: Fixture = _fixture()
	var ally: CombatUnit = f.units[0]
	var enemy: CombatUnit = f.units[2]
	ally.cell = Vector2i(0, 0)
	enemy.cell = Vector2i(4, 0)
	enemy.kind = CombatUnit.Kind.SPIDERLING
	enemy.hit_points = 1
	f.units[1].hit_points = 0
	f.units[3].hit_points = 0
	f.actions.grid.map_size = Vector2i(5, 1)
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(2, 0), "crate")
	ScriptedDice.arrange_turns(f.turns, [enemy, ally], [enemy, ally])
	f.actions.dice = _dice_for([], [])
	var ai: CombatEnemyAi = CombatEnemyAi.new()
	await ai.play_turn(enemy, f.actions)
	_check(enemy.cell == Vector2i(3, 0) and enemy.action_left == 1 and crate.hit_points == 6,
		"기존 적 AI는 상자로 막힌 길을 통과하거나 상자를 공격하지 않는다")
	f.turns.end_turn()
	await f.actions.move_to(ally, Vector2i(1, 0))
	f.actions.dice = _dice_for([6], [20]).then_seeded()
	_check(await f.actions.attack_prop(ally, crate), "아군의 기본 공격으로 좁은 길의 상자를 부순다")
	f.turns.end_turn()
	# 빗나간 공격에 반격 창이 뜨지 않게 한다. 이 검사는 AI의 이동과 공격만 본다.
	ally.reaction_left = 0
	f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(enemy))
	await ai.play_turn(enemy, f.actions)
	_check(enemy.cell == Vector2i(2, 0) and enemy.action_left == 0 and ally.hit_points == 11,
		"기존 적 AI는 파괴 후 열린 상자 칸으로 이동하고 기존 유닛 공격을 실행한다")


func _test_crate_callback_reset() -> void:
	var f: Fixture = _fixture()
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	var reset: Callable = func() -> void:
		f.actions.initialize(f.units, f.turns)
		f.actions.create_prop(Vector2i(4, 5), "crate")
	f.actions.hit_landed.connect(reset)
	f.actions.dice = _dice_for([6], [20]).then_seeded()
	var executed: bool = await f.actions.attack_prop(f.units[0], crate)
	f.actions.hit_landed.disconnect(reset)
	var replacement: CombatGrid.Prop = f.actions.grid.prop_at(Vector2i(4, 5))
	_check(executed and crate.hit_points == 0 and replacement != null and replacement != crate
		and replacement.hit_points == 6 and not f.actions.busy and f.units[0].action_left == 0
		and f.actions.floor_loot.cells().is_empty(),
		"명중 callback의 전투 초기화는 새 상자에 지난 피해를 다시 적용하지 않고 지난 상자의 아이템도 떨어뜨리지 않는다")


func _test_prop_animation_hook() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var crate: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "crate")
	var observed: Array[Dictionary] = []
	f.actions.prop_animation = func(hook_actor: CombatUnit, hook_prop: CombatGrid.Prop, hook_roll: CombatProps.RockRoll) -> void:
		var reentry: bool = await f.actions.attack_prop(actor, crate)
		observed.append({
			"actor": hook_actor,
			"prop": hook_prop,
			"roll": hook_roll,
			"busy": f.actions.busy,
			"hp": crate.hit_points,
			"action_left": actor.action_left,
			"reentry": reentry,
		})
	actor.armor = CRATE_ARMOR
	f.actions.dice = _dice_for([4], [20])
	var ok: bool = await f.actions.attack_prop(actor, crate)
	f.actions.prop_animation = Callable()
	_check(ok and observed.size() == 1 and observed[0]["actor"] == actor and observed[0]["prop"] == crate
		and observed[0]["roll"] == null and observed[0]["busy"] and observed[0]["hp"] == 6
		and observed[0]["action_left"] == 1 and not observed[0]["reentry"]
		and crate.hit_points == 2 and actor.action_left == 0 and not f.actions.busy,
		"prop_animation 중에는 busy=true이고 자원과 체력이 유지되며 재진입이 막힌다")
	# 연출 도중 전투가 초기화되면 새 전투를 건드리지 않고 취소한다.
	var g: Fixture = _fixture()
	var g_actor: CombatUnit = g.units[0]
	var g_crate: CombatGrid.Prop = g.actions.create_prop(Vector2i(4, 5), "crate")
	g.actions.prop_animation = func(_a: CombatUnit, _p: CombatGrid.Prop, _r: CombatProps.RockRoll) -> void:
		g.actions.initialize(g.units, g.turns)
		g.actions.create_prop(Vector2i(4, 5), "crate")
	g.actions.dice = _dice_for([], [])
	var aborted: bool = await g.actions.attack_prop(g_actor, g_crate)
	g.actions.prop_animation = Callable()
	var replacement: CombatGrid.Prop = g.actions.grid.prop_at(Vector2i(4, 5))
	_check(not aborted and not g.actions.busy and g_actor.action_left == 1
		and g_crate.hit_points == 6 and replacement != null and replacement != g_crate
		and replacement.hit_points == 6,
		"prop_animation 중 전투가 초기화되면 공격을 중단하고 새 전투를 건드리지 않는다")


func _make_command(kind: CombatActions.Command.Kind, action: String = "", cell: Vector2i = Vector2i(-1, -1),
		target: CombatUnit = null, prop: CombatGrid.Prop = null) -> CombatActions.Command:
	var command: CombatActions.Command = CombatActions.Command.new()
	command.kind = kind
	command.action = action
	command.cell = cell
	command.target = target
	command.prop = prop
	return command


func _test_execute_command_dispatch() -> void:
	# 부정 가드: null actor, null command, Kind.NONE, 알 수 없는 동작 문자열
	var guard_f: Fixture = _fixture()
	var guard_actor: CombatUnit = guard_f.units[0]
	var guard_enemy: CombatUnit = guard_f.units[2]
	_check(not await guard_f.actions.execute_command(null, _make_command(CombatActions.Command.Kind.STAND_UP, "stand_up")),
		"execute_command: null 액터는 false")
	_check(not await guard_f.actions.execute_command(guard_actor, null),
		"execute_command: null 명령은 false")
	_check(not await guard_f.actions.execute_command(guard_actor, CombatActions.Command.new()),
		"execute_command: Kind.NONE 빈 명령은 false")
	_check(not await guard_f.actions.execute_command(guard_actor, _make_command(CombatActions.Command.Kind.SELF, "unknown_self")),
		"execute_command: 알 수 없는 SELF 동작은 false")
	_check(not await guard_f.actions.execute_command(guard_actor, _make_command(CombatActions.Command.Kind.AIM, "unknown_aim", Vector2i(4, 5))),
		"execute_command: 알 수 없는 AIM 동작은 false")
	_check(not await guard_f.actions.execute_command(guard_actor, _make_command(CombatActions.Command.Kind.FACING, "unknown_facing", Vector2i(5, 4))),
		"execute_command: 알 수 없는 FACING 동작은 false")
	_check(not await guard_f.actions.execute_command(guard_actor, _make_command(CombatActions.Command.Kind.TARGET, "unknown_target", Vector2i(-1, -1), guard_enemy)),
		"execute_command: 알 수 없는 TARGET 동작은 false")
	_check(guard_actor.action_left == 1 and guard_actor.bonus_action_left == 1 and guard_actor.movement_left == guard_actor.get_movement(),
		"execute_command: 거부된 명령들은 자원을 소비하지 않는다")

	# STAND_UP & SELF (sync holy_veil, async vine_pull) & MOVE & JUMP & FACING(sweep)
	var wf: Fixture = _fixture()
	var warrior: CombatUnit = wf.units[0]
	var w_enemy: CombatUnit = wf.units[2]
	warrior.fallen = true
	_check(await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.STAND_UP, "stand_up"))
		and not warrior.fallen, "execute_command: STAND_UP으로 일어남")
	_check(not await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.STAND_UP, "stand_up")),
		"execute_command: 이미 서 있는 유닛은 STAND_UP 반복 실행이 false")
	wf.actions.dice = _dice_for([4], [warrior.get_ability_sides(CombatUnit.Ability.HEALTH)])
	_check(await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.SELF, "holy_veil"))
		and warrior.shield_points > 0, "execute_command: SELF(holy_veil) 실행")
	warrior.bonus_action_left = 1
	warrior.armor = wf.actions.loot.make_item("bracken_armor", {"defense_bonus": 1, "max_hit_points": 2})
	w_enemy.cell = Vector2i(6, 4)
	wf.actions.dice = _dice_for([1], [w_enemy.get_ability_sides(CombatActionRules.SAVE_ABILITIES["vine_pull"])])
	_check(await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.SELF, "vine_pull"))
		and w_enemy.cell == Vector2i(5, 4), "execute_command: 비동기 SELF(vine_pull) 실행")
	w_enemy.reaction_left = 0
	_check(await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.MOVE, "move", Vector2i(4, 3)))
		and warrior.cell == Vector2i(4, 3), "execute_command: MOVE 실행")
	_check(not await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.MOVE, "move", Vector2i(9, 9))),
		"execute_command: 유효하지 않은 MOVE 목적지는 false")
	warrior.movement_left = warrior.get_movement()
	warrior.bonus_action_left = 1
	_check(await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.JUMP, "jump", Vector2i(4, 5)))
		and warrior.cell == Vector2i(4, 5), "execute_command: JUMP 실행")
	w_enemy.cell = Vector2i(5, 5)
	wf.actions.dice = _dice_for([20, 4], ScriptedDice.attack_sides(warrior) + ScriptedDice.damage_sides(warrior, "sweep"))
	_check(await wf.actions.execute_command(warrior, _make_command(CombatActions.Command.Kind.FACING, "sweep", Vector2i(5, 5)))
		and warrior.action_left == 0, "execute_command: FACING(sweep) 실행")

	# TARGET: attack, cross_slash, steel_charge, shove, prop
	var tf: Fixture = _fixture()
	var t_warrior: CombatUnit = tf.units[0]
	var t_enemy: CombatUnit = tf.units[2]
	tf.units[3].cell = Vector2i(9, 9)
	t_enemy.hit_points = 40
	tf.actions.dice = _dice_for([20, 2], ScriptedDice.attack_sides(t_warrior) + ScriptedDice.damage_sides(t_warrior))
	_check(await tf.actions.execute_command(t_warrior, _make_command(CombatActions.Command.Kind.TARGET, "attack", Vector2i(-1, -1), t_enemy))
		and t_enemy.hit_points < 40, "execute_command: TARGET(attack) 실행")
	t_warrior.action_left = 1
	t_warrior.bonus_action_left = 1
	var hp_before_cross: int = t_enemy.hit_points
	tf.actions.dice = _dice_for([20, 2, 2], ScriptedDice.attack_sides(t_warrior) + ScriptedDice.damage_sides(t_warrior) + ScriptedDice.damage_sides(t_warrior))
	_check(await tf.actions.execute_command(t_warrior, _make_command(CombatActions.Command.Kind.TARGET, "cross_slash", Vector2i(-1, -1), t_enemy))
		and t_enemy.hit_points < hp_before_cross, "execute_command: TARGET(cross_slash) 실행")
	t_warrior.bonus_action_left = 1
	tf.actions.dice = _dice_for([20, 2], ScriptedDice.attack_sides(t_warrior) + ScriptedDice.damage_sides(t_warrior, "steel_charge"))
	_check(await tf.actions.execute_command(t_warrior, _make_command(CombatActions.Command.Kind.TARGET, "steel_charge", Vector2i(-1, -1), t_enemy))
		and t_warrior.cell == Vector2i(5, 4) and t_enemy.cell == Vector2i(6, 4),
		"execute_command: TARGET(steel_charge) 실행")
	t_warrior.bonus_action_left = 1
	tf.actions.dice = _dice_for([1], [t_enemy.get_ability_sides(CombatActionRules.SAVE_ABILITIES["shove"])])
	_check(await tf.actions.execute_command(t_warrior, _make_command(CombatActions.Command.Kind.TARGET, "shove", Vector2i(-1, -1), t_enemy))
		and t_enemy.cell == Vector2i(7, 4), "execute_command: TARGET(shove) 실행")
	t_warrior.action_left = 1
	var crate: CombatGrid.Prop = tf.actions.create_prop(Vector2i(5, 5), "crate")
	t_warrior.armor = CRATE_ARMOR
	tf.actions.dice = _dice_for([3], ScriptedDice.damage_sides(t_warrior))
	_check(await tf.actions.execute_command(t_warrior, _make_command(CombatActions.Command.Kind.PROP, "attack", Vector2i(-1, -1), null, crate))
		and crate.hit_points < 6, "execute_command: PROP 실행")

	# Archer: attack -> MOVING_SHOT, AIM (oil_throw, trick_arrow, firework_arrow), FACING(whistle), TARGET (arrow_barrage, bow_bash)
	var af: Fixture = _fixture()
	var archer: CombatUnit = af.units[1]
	var a_enemy: CombatUnit = af.units[3]
	af.units[0].cell = Vector2i(0, 0)
	af.units[2].cell = Vector2i(9, 9)
	af.turns.select_unit(archer)
	archer.armor = af.actions.loot.make_item("wanderer_armor", {"defense_bonus": 1, "max_hit_points": 2})
	archer.weapon = af.actions.loot.make_item("oji_bow", {"attack_bonus": 1, "damage_bonus": 1, "barrage_cap": 2})
	archer.aegisal_left = 0
	a_enemy.cell = Vector2i(5, 4)
	a_enemy.hit_points = 40
	af.actions.dice = _dice_for([20, 2], ScriptedDice.attack_sides(archer) + ScriptedDice.damage_sides(archer))
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.TARGET, "attack", Vector2i(-1, -1), a_enemy))
		and archer.moving_shot_ready, "execute_command: 궁수 기본 공격 후 무빙샷 활성화")
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.MOVING_SHOT, "moving_shot", Vector2i(3, 5)))
		and archer.cell == Vector2i(3, 5) and not archer.moving_shot_ready,
		"execute_command: MOVING_SHOT 실행")
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.AIM, "oil_throw", Vector2i(5, 5)))
		and not af.actions.get_grounds().is_empty(), "execute_command: AIM(oil_throw) 실행")
	archer.action_left = 1
	af.actions.dice = _dice_for([1], [archer.get_ability_sides(CombatUnit.Ability.INTELLIGENCE)])
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.AIM, "trick_arrow", Vector2i(5, 6)))
		and archer.action_left == 0, "execute_command: AIM(trick_arrow) 실행")
	archer.action_left = 1
	var firework_ability: CombatUnit.Ability = CombatActionRules.damage_ability(archer, "firework_arrow")
	var fw_sides: int = archer.get_ability_sides(firework_ability)
	af.actions.dice = _dice_for([10, 2, 2], [a_enemy.get_ability_sides(CombatActionRules.SAVE_ABILITIES["firework_arrow"]), fw_sides, fw_sides])
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.AIM, "firework_arrow", Vector2i(5, 4)))
		and archer.action_left == 0, "execute_command: AIM(firework_arrow) 실행")
	archer.action_left = 1
	af.actions.dice = _dice_for([1], [a_enemy.get_ability_sides(CombatActionRules.SAVE_ABILITIES["whistle"])])
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.FACING, "whistle", Vector2i(4, 5)))
		and archer.action_left == 0, "execute_command: FACING(whistle) 실행")
	archer.action_left = 1
	archer.aegisal_left = 2
	var barrage_sides: Array[int] = (ScriptedDice.attack_sides(archer) + ScriptedDice.damage_sides(archer, "arrow_barrage")
		+ ScriptedDice.damage_sides(archer, "arrow_barrage"))
	af.actions.dice = _dice_for([20, 2, 2, 20, 2, 2], barrage_sides + barrage_sides)
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.TARGET, "arrow_barrage", Vector2i(-1, -1), a_enemy))
		and archer.aegisal_left == 0, "execute_command: TARGET(arrow_barrage) 실행")
	archer.bonus_action_left = 1
	a_enemy.cell = Vector2i(3, 6)
	a_enemy.hit_points = a_enemy.get_max_hit_points()
	var bash_hit_sides: int = archer.get_ability_sides(CombatActionRules.hit_ability(archer, "bow_bash"))
	var bash_dmg_sides: int = archer.get_ability_sides(CombatActionRules.damage_ability(archer, "bow_bash"))
	af.actions.dice = _dice_for([bash_hit_sides, 2], [bash_hit_sides, bash_dmg_sides])
	_check(await af.actions.execute_command(archer, _make_command(CombatActions.Command.Kind.TARGET, "bow_bash", Vector2i(-1, -1), a_enemy))
		and a_enemy.cell == Vector2i(3, 7), "execute_command: TARGET(bow_bash) 실행")


func _test_prop_impacted_signal() -> void:
	# 1. 나무 상자 타격(미파괴) 및 파괴
	var f1: Fixture = _fixture()
	var impacts1: Array[Dictionary] = []
	f1.actions.prop_impacted.connect(func(cell: Vector2i, broken: bool) -> void:
		impacts1.append({"cell": cell, "broken": broken}))
	var crate: CombatGrid.Prop = f1.actions.create_prop(Vector2i(4, 5), "crate")
	f1.units[0].armor = CRATE_ARMOR
	f1.actions.dice = _dice_for([3], ScriptedDice.damage_sides(f1.units[0]))
	await f1.actions.attack_prop(f1.units[0], crate)
	_check(impacts1.size() == 1 and impacts1[0]["cell"] == Vector2i(4, 5) and impacts1[0]["broken"] == false,
		"상자 타격(미파괴)은 (cell, false)를 한 번 낸다: %s" % [impacts1])
	impacts1.clear()
	f1.units[0].action_left = 1
	f1.actions.dice = _dice_for([6], ScriptedDice.damage_sides(f1.units[0])).then_seeded()
	await f1.actions.attack_prop(f1.units[0], crate)
	_check(crate.hit_points == 0 and impacts1.size() == 1 and impacts1[0]["cell"] == Vector2i(4, 5) and impacts1[0]["broken"] == true,
		"상자 파괴는 (cell, true)를 한 번 낸다: %s" % [impacts1])

	# 2. 바위 굴리기(origin -> dest)
	var f2: Fixture = _fixture()
	var impacts2: Array[Dictionary] = []
	f2.actions.prop_impacted.connect(func(cell: Vector2i, broken: bool) -> void:
		impacts2.append({"cell": cell, "broken": broken}))
	var rock2: CombatGrid.Prop = f2.actions.create_prop(Vector2i(4, 5), "rock")
	f2.actions.dice = _dice_for([], [])
	await f2.actions.attack_prop(f2.units[0], rock2)
	_check(rock2.cell == Vector2i(4, 8) and impacts2.size() == 2
		and impacts2[0] == {"cell": Vector2i(4, 8), "broken": false}
		and impacts2[1] == {"cell": Vector2i(4, 5), "broken": false},
		"이동한 바위는 도착 칸과 출발 칸에 broken=false 신호를 낸다: %s" % [impacts2])

	# 3. 제자리에서 막힌 바위(origin == dest)
	var f3: Fixture = _fixture()
	var impacts3: Array[Dictionary] = []
	f3.actions.prop_impacted.connect(func(cell: Vector2i, broken: bool) -> void:
		impacts3.append({"cell": cell, "broken": broken}))
	f3.actions.grid.blocked_cells.append(Vector2i(4, 6))
	var rock3: CombatGrid.Prop = f3.actions.create_prop(Vector2i(4, 5), "rock")
	f3.actions.dice = _dice_for([], [])
	await f3.actions.attack_prop(f3.units[0], rock3)
	_check(rock3.cell == Vector2i(4, 5) and impacts3.size() == 1
		and impacts3[0] == {"cell": Vector2i(4, 5), "broken": false},
		"막혀서 움직이지 못한 바위는 출발 칸에 한 번만 신호를 낸다: %s" % [impacts3])

	# 4. 낭떠러지로 파괴된 바위
	var f4: Fixture = _fixture()
	var impacts4: Array[Dictionary] = []
	f4.actions.prop_impacted.connect(func(cell: Vector2i, broken: bool) -> void:
		impacts4.append({"cell": cell, "broken": broken}))
	f4.actions.grid.pits.append(Vector2i(4, 6))
	var rock4: CombatGrid.Prop = f4.actions.create_prop(Vector2i(4, 5), "rock")
	f4.actions.dice = _dice_for([], [])
	await f4.actions.attack_prop(f4.units[0], rock4)
	_check(rock4.hit_points == 0 and impacts4.size() == 2
		and impacts4[0] == {"cell": Vector2i(4, 6), "broken": true}
		and impacts4[1] == {"cell": Vector2i(4, 5), "broken": false},
		"소멸한 바위는 소멸 칸(broken=true)과 출발 칸(broken=false)에 신호를 낸다: %s" % [impacts4])

	# 5. prop_animation false 반환 및 세대 변경 시 미방출
	var f5: Fixture = _fixture()
	var impacts5: Array[Dictionary] = []
	f5.actions.prop_impacted.connect(func(cell: Vector2i, broken: bool) -> void:
		impacts5.append({"cell": cell, "broken": broken}))
	var crate5: CombatGrid.Prop = f5.actions.create_prop(Vector2i(4, 5), "crate")
	f5.actions.prop_animation = func(_a: CombatUnit, _p: CombatGrid.Prop, _r: CombatProps.RockRoll) -> bool:
		return false
	f5.actions.dice = _dice_for([], [])
	var anim_aborted: bool = await f5.actions.attack_prop(f5.units[0], crate5)
	f5.actions.prop_animation = Callable()
	f5.actions.busy = false
	_check(not anim_aborted and impacts5.is_empty(), "prop_animation이 false로 중단되면 prop_impacted를 내지 않는다")
	f5.actions.prop_animation = func(_a: CombatUnit, _p: CombatGrid.Prop, _r: CombatProps.RockRoll) -> void:
		f5.actions.initialize(f5.units, f5.turns)
		f5.actions.create_prop(Vector2i(4, 5), "crate")
	var rev_aborted: bool = await f5.actions.attack_prop(f5.units[0], crate5)
	f5.actions.prop_animation = Callable()
	_check(not rev_aborted and impacts5.is_empty(), "연출 중 세대가 바뀌면 prop_impacted를 내지 않는다")


## 동작별 고정 비용 기대값. 점프의 이동력은 칸마다 달라 0이다.
class ActionCost extends RefCounted:
	var action: int
	var bonus_action: int
	var reaction: int
	var movement: int
	var limited_uses: bool

	func _init(action_cost: int, bonus_cost: int, reaction_cost: int, movement_cost: int, limited: bool) -> void:
		action = action_cost
		bonus_action = bonus_cost
		reaction = reaction_cost
		movement = movement_cost
		limited_uses = limited


func _expected_costs() -> Dictionary[String, ActionCost]:
	return {
		"attack": ActionCost.new(1, 0, 0, 0, false),
		"arrow_barrage": ActionCost.new(1, 0, 0, 0, true),
		"sweep": ActionCost.new(1, 0, 0, 0, false),
		"cross_slash": ActionCost.new(1, 1, 0, 0, true),
		"battle_cry": ActionCost.new(1, 0, 0, 0, true),
		"spawn": ActionCost.new(1, 0, 0, 0, false),
		"pull": ActionCost.new(1, 0, 0, 0, false),
		"spin": ActionCost.new(1, 0, 0, 0, false),
		"trick_arrow": ActionCost.new(1, 0, 0, 0, false),
		"firework_arrow": ActionCost.new(1, 0, 0, 0, true),
		"whistle": ActionCost.new(1, 0, 0, 0, true),
		"fog": ActionCost.new(1, 0, 0, 0, false),
		"keystone": ActionCost.new(1, 0, 0, 0, false),
		"rock_wall": ActionCost.new(1, 0, 0, 0, false),
		"antlion": ActionCost.new(1, 0, 0, 0, true),
		"sandstorm": ActionCost.new(1, 0, 0, 0, true),
		"rock_sled": ActionCost.new(1, 0, 0, 0, true),
		"holy_veil": ActionCost.new(0, 1, 0, 0, false),
		"steel_charge": ActionCost.new(0, 1, 0, 1, true),
		"vine_pull": ActionCost.new(0, 1, 0, 0, true),
		"crust_wave": ActionCost.new(1, 0, 0, 0, true),
		"stone_armor": ActionCost.new(0, 1, 0, 0, true),
		"stone_fairy": ActionCost.new(0, 1, 0, 0, true),
		"second_wind": ActionCost.new(0, 1, 0, 0, true),
		"aegisal": ActionCost.new(0, 1, 0, 0, false),
		"bow_bash": ActionCost.new(0, 1, 0, 0, false),
		"disengage": ActionCost.new(0, 1, 0, 0, true),
		"shove": ActionCost.new(0, 1, 0, 0, false),
		"jump": ActionCost.new(0, 1, 0, 0, false),
		"potion": ActionCost.new(0, 1, 0, 0, true),
		"mana_potion": ActionCost.new(0, 1, 0, 0, true),
		"oil_bottle": ActionCost.new(0, 1, 0, 0, true),
		"poison_fog_bottle": ActionCost.new(0, 1, 0, 0, true),
		"water_bottle": ActionCost.new(0, 1, 0, 0, true),
		"oil_throw": ActionCost.new(0, 1, 0, 0, true),
		"stealth": ActionCost.new(0, 1, 0, 0, true),
		"opportunity": ActionCost.new(0, 0, 1, 0, false),
		"counter": ActionCost.new(0, 0, 1, 0, false),
		"reflex": ActionCost.new(0, 0, 1, 1, true)
	}


# 동작 비용 표(#841): 모든 동작·유닛 종류에서 준비 판정과 지불이 위 고정 비용 표와 같다.
func _test_action_cost_table() -> void:
	var costs: Dictionary[String, ActionCost] = _expected_costs()
	var actions: Array[String] = ["fog"]
	for group: Array in CombatActionRules.GROUPS:
		actions.append_array(group)
	var covered: Dictionary[String, bool] = {}
	for kind: int in CombatUnit.Kind.values():
		for ally: bool in [true, false]:
			for action: String in actions:
				var unit: CombatUnit = _cost_unit(kind as CombatUnit.Kind, ally)
				var label: String = "%s(%s, %s)" % [action, CombatUnit.Kind.find_key(kind), "아군" if ally else "적"]
				var owned: bool = CombatActionRules.belongs_to(unit, action)
				var uses: int = CombatActionRules.uses_left(unit, action)
				var shortfall: CombatActionRules.Shortfall = CombatActionRules.shortfall(unit, action)
				_check(CombatActionRules.is_ready(unit, action) == (shortfall == CombatActionRules.Shortfall.NONE),
					"%s: is_ready는 부족 항목이 없을 때만 참" % label)
				if not owned:
					_check(shortfall != CombatActionRules.Shortfall.NONE, "%s: 직업에 없는 동작은 준비되지 않음" % label)
					continue
				if uses == 0:
					_check(shortfall == CombatActionRules.Shortfall.USES, "%s: 횟수가 없으면 USES" % label)
					continue
				_check(shortfall == CombatActionRules.Shortfall.NONE, "%s: 새 턴의 전체 자원이면 준비됨" % label)
				covered[action] = true
				# 기대 비용은 코드 정의를 읽지 않고 기획(9-3, 5-3)에서 옮긴 고정 표로 본다.
				var cost: ActionCost = costs[action]
				var before: Array[int] = [unit.action_left, unit.bonus_action_left, unit.reaction_left, unit.movement_left]
				CombatActionRules.pay(unit, action)
				_check([unit.action_left, unit.bonus_action_left, unit.reaction_left, unit.movement_left]
					== [before[0] - cost.action, before[1] - cost.bonus_action, before[2] - cost.reaction, before[3] - cost.movement],
					"%s: 지불한 행동·보조 행동·반응·이동력이 [%d, %d, %d, %d]" % [label, cost.action, cost.bonus_action, cost.reaction, cost.movement])
				_check(CombatActionRules.uses_left(unit, action) == (uses - 1 if cost.limited_uses else uses),
					"%s: 횟수 제한 동작만 횟수를 1 줄임" % label)
				if action == "pull":
					_check(unit.pull_cooldown == 2, "%s: 만능팔 지불은 쉬는 턴 2를 설정함" % label)
				var resource: CombatUnit.TurnResource = CombatActionRules.resource_of(action)
				var bonus: bool = cost.bonus_action == 1 and resource != CombatUnit.TurnResource.BONUS_ACTION
				# 하나씩 모자라게 만들면 그 항목을 알린다.
				var short: CombatUnit = _cost_unit(kind as CombatUnit.Kind, ally)
				short.set(["action_left", "bonus_action_left", "reaction_left"][resource], 0)
				_check(CombatActionRules.shortfall(short, action) == CombatActionRules.Shortfall.RESOURCE,
					"%s: 묶음 자원이 없으면 RESOURCE" % label)
				if bonus:
					short = _cost_unit(kind as CombatUnit.Kind, ally)
					short.bonus_action_left = 0
					_check(CombatActionRules.shortfall(short, action) == CombatActionRules.Shortfall.RESOURCE,
						"%s: 함께 쓰는 보조 행동이 없으면 RESOURCE" % label)
				if cost.movement > 0:
					short = _cost_unit(kind as CombatUnit.Kind, ally)
					short.movement_left = 0
					_check(CombatActionRules.shortfall(short, action) == CombatActionRules.Shortfall.MOVEMENT,
						"%s: 이동력이 없으면 MOVEMENT" % label)
				if action == "pull":
					short = _cost_unit(kind as CombatUnit.Kind, ally)
					short.pull_cooldown = 1
					_check(CombatActionRules.shortfall(short, action) == CombatActionRules.Shortfall.COOLDOWN,
						"%s: 쉬는 턴이면 COOLDOWN" % label)
	# 물약은 가방이 비어 횟수(USES)까지만 보고, 장비 부여 동작은 장착 시에만 보유한다.
	for action: String in costs:
		_check(covered.has(action) or action in CombatActionRules.POTION_ITEM or action in ["vine_pull", "arrow_barrage"], "동작 비용 표가 %s의 지불을 확인함" % action)
	for action: String in actions:
		_check(costs.has(action), "동작 비용 표에 %s가 있음" % action)


# 동작 사거리 표(#844): 모든 동작에서 사거리 칸(action_range_cells)이 대상 가능 칸을 포함한다.
func _test_action_range_superset_table() -> void:
	var all_actions: Array[String] = ["fog", "moving_shot"]
	for group: Array in CombatActionRules.GROUPS:
		all_actions.append_array(group)
	var archetypes: Array[Dictionary] = [
		{"kind": CombatUnit.Kind.WARRIOR, "ally": true},
		{"kind": CombatUnit.Kind.ARCHER, "ally": true},
		{"kind": CombatUnit.Kind.MAGE, "ally": true},
		{"kind": CombatUnit.Kind.SCRAP_ROBOT_3000, "ally": false},
		{"kind": CombatUnit.Kind.MOTHER_SPIDER, "ally": false},
		{"kind": CombatUnit.Kind.FOG_SPIDER, "ally": false},
		{"kind": CombatUnit.Kind.WARRIOR, "ally": false},
		{"kind": CombatUnit.Kind.ARCHER, "ally": false},
	]
	var covered: Dictionary[String, bool] = {}
	for spec: Dictionary in archetypes:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		var ally_target: CombatUnit = f.units[1]
		var enemy_target: CombatUnit = f.units[2]
		var spare: CombatUnit = f.units[3]
		actor.kind = spec["kind"] as CombatUnit.Kind
		actor.is_ally = spec["ally"] as bool
		if actor.is_ally and actor.kind == CombatUnit.Kind.WARRIOR:
			actor.armor = {"id": "bracken_armor"}
		elif actor.is_ally and actor.kind == CombatUnit.Kind.ARCHER:
			actor.armor = {"id": "wanderer_armor"}
			actor.weapon = {"id": "oji_bow", "stats": {"barrage_cap": 2}}
			actor.aegisal_left = 2
		actor.hit_points = actor.get_max_hit_points()
		actor.cell = Vector2i(4, 4)
		actor.potions.assign(CombatActionRules.POTION_ITEM.values())
		CombatActionRules.restore_uses(actor)
		CombatActionRules.restore_combat_uses(actor)
		ScriptedDice.start_turn(actor)
		actor.moving_shot_ready = CombatActionRules.belongs_to(actor, "moving_shot")
		ally_target.is_ally = actor.is_ally
		ally_target.cell = Vector2i(9, 9)
		enemy_target.is_ally = not actor.is_ally
		enemy_target.cell = Vector2i(9, 8)
		spare.is_ally = not actor.is_ally
		spare.cell = Vector2i(8, 9)
		# 높이 차 2, 낭떠러지, 벽, 나무를 섞어 지형 경계에서도 포함 관계를 본다.
		f.actions.grid.heights[Vector2i(4, 3)] = 2
		f.actions.grid.pits = [Vector2i(3, 4)]
		f.actions.grid.blocked_cells = [Vector2i(5, 5), Vector2i(6, 4)]
		f.actions.grid.trees = [Vector2i(6, 4)]
		f.turns.current_unit = actor
		for action: String in all_actions:
			var owned: bool = CombatActionRules.belongs_to(actor, action)
			if not owned:
				continue
			covered[action] = true
			# 쐐기돌은 적이 선 칸만 고를 수 있어서 사거리 안에 적을 둔다. 아래에서 다시 먼 칸으로 되돌린다.
			if action == "keystone":
				enemy_target.cell = Vector2i(4, 6)
			var range_cells: Array[Vector2i] = f.actions.action_range_cells(actor, action)
			var mode: CombatActionRules.TargetMode = CombatActionRules.target_mode(action)
			var label: String = "%s(%s, %s)" % [action, CombatUnit.Kind.find_key(actor.kind), "아군" if actor.is_ally else "적"]
			match mode:
				CombatActionRules.TargetMode.TARGET_UNIT:
					var targetable: int = 0
					var probe_targets: Array[CombatUnit] = [enemy_target]
					if action == "shove":
						probe_targets.append(ally_target)
					for y: int in range(f.actions.grid.map_size.y):
						for x: int in range(f.actions.grid.map_size.x):
							var cell: Vector2i = Vector2i(x, y)
							if cell == actor.cell or not f.actions.grid.is_floor(cell) or f.actions.grid.is_wall(cell):
								continue
							for probe: CombatUnit in probe_targets:
								var other: CombatUnit = ally_target if probe == enemy_target else enemy_target
								if cell == other.cell or cell == spare.cell:
									continue
								probe.cell = cell
								if f.actions.can_target(actor, probe, action):
									targetable += 1
									_check(cell in range_cells, "%s: 대상 가능 칸 %s는 사거리 칸에 포함됨" % [label, cell])
					enemy_target.cell = Vector2i(9, 8)
					ally_target.cell = Vector2i(9, 9)
					_check(targetable > 0, "%s: 최소 1개 이상의 대상 가능 칸을 검증함" % label)
				CombatActionRules.TargetMode.AIM_CELL:
					var aimable: int = 0
					for y: int in range(f.actions.grid.map_size.y):
						for x: int in range(f.actions.grid.map_size.x):
							var cell: Vector2i = Vector2i(x, y)
							if f.actions.can_aim(actor, action, cell):
								aimable += 1
								_check(cell in range_cells, "%s: 조준 가능 칸 %s는 사거리 칸에 포함됨" % [label, cell])
					_check(aimable > 0, "%s: 최소 1개 이상의 조준 가능 칸을 검증함" % label)
				CombatActionRules.TargetMode.FACING:
					var facings: int = 0
					for y: int in range(f.actions.grid.map_size.y):
						for x: int in range(f.actions.grid.map_size.x):
							var cell: Vector2i = Vector2i(x, y)
							var ok: bool = f.actions.can_sweep(actor, cell)
							if action == "whistle":
								ok = f.actions.can_whistle(actor, cell)
							elif action == "crust_wave":
								ok = f.actions.can_crust_wave(actor, cell)
							if ok:
								facings += 1
								if action == "sweep":
									_check(cell in range_cells, "%s: 방향 가능 칸 %s는 사거리 칸에 포함됨" % [label, cell])
					_check(facings > 0, "%s: 최소 1개 이상의 방향 가능 칸을 검증함" % label)
					# 효시는 궁수 칸을 뺀 맵 안 아무 칸이나 방향이 되고 사거리 제한이 없어 칸을 따로 표시하지 않는다.
					if action == "whistle":
						_check(range_cells.is_empty() and facings == f.actions.grid.map_size.x * f.actions.grid.map_size.y - 1,
							"%s: 궁수 칸을 뺀 맵 전체가 방향이고 사거리 칸 표시는 없음" % label)
				CombatActionRules.TargetMode.MOVE:
					var move_cells: Array[Vector2i] = []
					if action == "jump":
						move_cells.assign(f.actions.jump_cells(actor).keys())
					elif action == "moving_shot":
						move_cells = f.actions.moving_shot_cells(actor)
					for cell: Vector2i in move_cells:
						_check(cell in range_cells, "%s: 이동 가능 칸 %s는 사거리 칸에 포함됨" % [label, cell])
					_check(not move_cells.is_empty(), "%s: 최소 1개 이상의 이동 가능 칸을 검증함" % label)
				_:
					if action == "vine_pull":
						var pullable: int = 0
						for y: int in range(f.actions.grid.map_size.y):
							for x: int in range(f.actions.grid.map_size.x):
								var cell: Vector2i = Vector2i(x, y)
								if cell == actor.cell or not f.actions.grid.is_floor(cell) or f.actions.grid.is_wall(cell):
									continue
								if cell == ally_target.cell or cell == spare.cell:
									continue
								enemy_target.cell = cell
								if enemy_target in f.actions.vine_pull_targets(actor):
									pullable += 1
									_check(cell in range_cells, "%s: 끌기 대상 칸 %s는 사거리 칸에 포함됨" % [label, cell])
						enemy_target.cell = Vector2i(9, 8)
						_check(pullable > 0, "%s: 최소 1개 이상의 끌기 대상 칸을 검증함" % label)
					else:
						_check(range_cells.is_empty(), "%s: 비지정 동작은 사거리 칸이 비어 있음" % label)
			if mode != CombatActionRules.TargetMode.TARGET_UNIT:
				enemy_target.cell = Vector2i(5, 4)
				_check(not f.actions.can_target(actor, enemy_target, action),
					"%s: 유닛 대상 목록 밖 동작은 CombatActions.can_target이 거부함" % label)
				enemy_target.cell = Vector2i(9, 8)
			var detail: String = CombatActionRules.details(actor, action, f.units)
			if not detail.is_empty():
				_check(detail.split("\n")[0] == CombatActionRules.range_text(actor, action),
					"%s: details 첫 줄이 range_text와 일치함" % label)
	for action: String in all_actions:
		_check(covered.has(action), "사거리 포함 관계 표가 %s를 검증함" % action)
	# grid.can_target이 참을 주는 비유닛 동작(trick_arrow·spin·opportunity·counter)도 CombatActions.can_target은 직접 거부한다.
	var g: Fixture = _fixture()
	var warrior: CombatUnit = g.units[0]
	var archer: CombatUnit = g.units[1]
	var enemy: CombatUnit = g.units[2]
	_check(g.actions.grid.can_target(archer, enemy, "trick_arrow")
		and not g.actions.can_target(archer, enemy, "trick_arrow"),
		"trick_arrow는 grid.can_target이 참이어도 CombatActions.can_target은 거부함")
	_check(g.actions.grid.can_target(warrior, enemy, "opportunity")
		and not g.actions.can_target(warrior, enemy, "opportunity"),
		"opportunity는 grid.can_target이 참이어도 CombatActions.can_target은 거부함")
	_check(g.actions.grid.can_target(warrior, enemy, "counter")
		and not g.actions.can_target(warrior, enemy, "counter"),
		"counter는 grid.can_target이 참이어도 CombatActions.can_target은 거부함")
	_check(not g.actions.can_target(warrior, enemy, "unknown_action"),
		"정의에 없는 동작은 CombatActions.can_target이 거부함")
	# 독안개 준비 판정은 check_ownership=false로 비용·자원만 본다.
	_check(CombatActionRules.is_ready(archer, "fog", false) and not CombatActionRules.is_ready(archer, "fog"),
		"독안개는 check_ownership=false일 때만 비소유 유닛의 자원을 준비됨으로 판정함")
	archer.action_left = 0
	_check(not CombatActionRules.is_ready(archer, "fog", false),
		"독안개는 행동이 없으면 check_ownership=false여도 준비되지 않음")


func _cost_unit(kind: CombatUnit.Kind, ally: bool) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = ally
	unit.hit_points = unit.get_max_hit_points()
	CombatActionRules.restore_uses(unit)
	CombatActionRules.restore_combat_uses(unit)
	ScriptedDice.start_turn(unit)
	_created.append(unit)
	return unit


func _run() -> void:
	_test_action_cost_table()
	_test_action_range_superset_table()
	await _test_rock_roll()
	await _test_rock_geometry()
	await _test_rock_collisions()
	await _test_rock_interruptions()
	await _test_rock_logs()
	await _test_rock_pit_reset_callbacks()
	await _test_rock_landing_removal()
	await _test_rock_downhill_and_reentry()
	await _test_rock_stun()
	_test_rock_stun_preview()
	_test_place_tips()
	await _test_reaction_target_is_cleared()
	await _test_boss_push_immunity()
	await _test_rock_scene_input()
	_test_crate_creation()
	_test_crate_blocks_routes()
	await _test_crate_attack()
	_test_status_clock()
	await _test_crate_drop()
	await _test_floor_loot_pickup()
	_test_floor_loot_forced_moves()
	_test_crate_action_availability()
	await _test_crate_boundaries()
	await _test_crate_ai_path()
	await _test_crate_callback_reset()
	await _test_prop_animation_hook()
	await _test_execute_command_dispatch()
	await _test_prop_impacted_signal()
	_test_threat_cells()
	_test_threat_cells_match_reference()
	await _test_threat_cells_stages()
	_test_ally_range_cells()
	await _test_crate_stage()
	await _test_crate_scene_input()
	_test_novice_stats()
	_test_scrap_robot_stats()
	_test_scrap_robot_2000_stats()
	_test_scrap_robot_3000_stats()
	await _test_spin_attacks()
	_test_spin_height_availability()
	await _test_spin_height_targets()
	await _test_spin_height_recheck()
	_test_area_cells()
	_test_tile_aim()
	await _test_spin_reactions_and_reuse()
	await _test_spin_incapacitation()
	_test_pull_success()
	_test_pull_contest_and_cooldown()
	_test_pull_destinations()
	_test_scrap_robot_overload()
	_test_scrap_robot_overload_text()
	await _test_scrap_robot_overload_timing()
	_test_scrap_robot_turn_damage()
	_test_scrap_robot_overload_burn()
	await _test_spiderling_stats_and_damage()
	await _test_mother_stats_and_damage()
	_test_spawn_spiderling()
	_test_novice_uses()
	await _test_novice_damage()
	await _test_scrap_robot_stun_immunity()
	await _test_scrap_robot_opportunity()
	await _test_movement()
	await _test_move_changed_count()
	await _test_height_movement()
	_test_jump_path()
	_test_jump_height_path()
	_test_jump_routes()
	await _test_corner_rule()
	await _test_diagonal_walk()
	await _test_surrounding_opportunity()
	_test_jump_ring()
	_test_diagonal_shapes()
	_test_diagonal_shove()
	_test_blocked_cells()
	await _test_jump_cost_and_landing()
	await _test_jump_opportunity()
	await _test_height_adjacency()
	await _test_high_ground()
	_test_fall_damage()
	await _test_pit_movement()
	_test_pit_spawn()
	_test_pit_forced_movement()
	await _test_forced_move_landing_preview()
	await _test_height_opportunity()
	_test_height_shove()
	_test_height_pull()
	_test_height_spawn()
	_test_ally_shove()
	_test_grid_queries()
	_test_subject_particle()
	_test_belongs_to_class_definitions()
	await _test_struck_signal()
	await _test_sound_signals()
	await _test_square_rules()
	await _test_attacks()
	await _test_archer_balance()
	_test_self_actions()
	_test_shove()
	await _test_stun()
	await _test_stun_source_incapacitation()
	await _test_stunned_caster_expiry()
	await _test_deferred_stun_caster()
	await _test_stun_reapplication()
	await _test_stun_landing_incapacitation()
	await _test_finished_stun_removal()
	_test_burn_turn_start()
	_test_status_signals()
	_test_burn_clock()
	_test_burn_refresh_and_limit()
	_test_burn_oil_limit()
	_test_burn_save_values()
	_test_poison_tick()
	_test_status_fifo()
	_test_poison_save_oldest()
	_test_status_caster_incapacitation()
	_test_status_stage_reset()
	_test_poison_caster_duration()
	_test_status_lethal_tick()
	_test_common_stun_application()
	await _test_water_walk()
	_test_water_shove()
	_test_water_immunity()
	_test_water_turn_start()
	await _test_water_jump()
	_test_water_pull()
	_test_deferred_water_shove()
	_test_self_status_expiry()
	_test_status_removed_during_tick()
	_test_poison_removed_during_save()
	await _test_water_stage()
	_test_status_application_boundaries()
	_test_ground_creation()
	_test_fog_cast()
	_test_fog_cast_reset()
	_test_fog_clock()
	await _test_ground_walk_entry()
	_test_ground_start_and_expiry()
	_test_ground_cleanup()
	_test_ground_cleanup_observers()
	_test_ground_expiry_observers()
	await _test_ground_landings()
	await _test_ground_entry_reset()
	await _test_ground_rejected_entry()
	_test_deferred_ground_start()
	await _test_ground_entry_incapacitation()
	_test_ground_fifo()
	_test_self_ground_expiry()
	_test_ground_fall_and_water()
	await _test_ground_source_removed_during_entry()
	_test_ground_refresh_and_boundaries()
	await _test_reactions()
	await _test_own_turn_enemy_opportunity()
	_test_isometric_surface()
	await _test_scene_input()
	await _test_scene_ally_shove()
	await _test_height_scene_input()
	await _test_blocked_scene_input()
	await _test_jump_scene_input()
	await _test_jump_slip_note()
	await _test_jump_scene_animation()
	await _test_scene_fall_feedback()
	await _test_pit_scene_input()
	await _test_pit_scene_victory()
	await _test_isometric_unit_occlusion()
	await _test_terrain_hidden_unit_outline()
	await _test_scene_bow_bash()
	for f: Fixture in _fixtures:
		for connection: Dictionary in f.actions.reaction_requested.get_connections():
			f.actions.reaction_requested.disconnect(connection["callable"] as Callable)
		for connection: Dictionary in f.actions.feedback.get_connections():
			f.actions.feedback.disconnect(connection["callable"] as Callable)
		for connection: Dictionary in f.actions.icon_feedback.get_connections():
			f.actions.icon_feedback.disconnect(connection["callable"] as Callable)
	_fixtures.clear()
	for unit: CombatUnit in _created:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat actions: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_threat_cells() -> void:
	var f: Fixture = _fixture()
	var enemy: CombatUnit = f.units[2]
	enemy.cell = Vector2i(0, 0)
	f.units[0].cell = Vector2i(9, 9)
	f.units[1].cell = Vector2i(9, 8)
	f.units[3].cell = Vector2i(8, 9)
	var cells: Array[Vector2i] = f.actions.threat_cells(enemy)
	_check(Vector2i(7, 0) in cells and Vector2i(7, 7) in cells and Vector2i(0, 0) in cells
		and Vector2i(8, 0) not in cells and Vector2i(8, 1) not in cells,
		"이동력6·사거리1 적의 위협은 체비쇼프 거리 7까지 포함하고 8은 제외")
	var unique: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in cells:
		unique[cell] = true
	_check(unique.size() == cells.size(), "위협 칸은 중복이 없다")
	# 아군이 막고 선 길목을 떠나면 적이 그 칸으로 들어온다.
	f.units[0].cell = Vector2i(6, 6)
	_check(Vector2i(7, 7) not in f.actions.threat_cells(enemy) and Vector2i(7, 7) in f.actions.threat_cells(enemy, Vector2i(6, 6)),
		"아군이 떠날 칸을 비운 것으로 보면 그 칸에서 닿는 칸까지 위협")
	f.units[0].cell = Vector2i(9, 9)
	enemy.movement_left = 0
	_check(Vector2i(7, 0) in f.actions.threat_cells(enemy), "남은 이동력이 0이어도 전체 이동력으로 계산")
	enemy.movement_left = enemy.get_movement()
	var archer: CombatUnit = f.units[3]
	archer.cell = Vector2i(0, 0)
	enemy.cell = Vector2i(8, 9)
	archer.is_ally = false
	archer.kind = CombatUnit.Kind.ARCHER
	_check(Vector2i(9, 0) in f.actions.threat_cells(archer) and Vector2i(0, 9) in f.actions.threat_cells(archer),
		"적 궁수는 이동 6 + 사거리 8로 사거리 밖의 먼 칸까지 위협")
	var before_cell: Vector2i = archer.cell
	var before_move: int = archer.movement_left
	f.actions.threat_cells(archer)
	_check(archer.cell == before_cell and archer.movement_left == before_move, "위협 계산은 유닛의 칸·자원을 바꾸지 않는다")
	enemy.cell = Vector2i(0, 0)
	archer.cell = Vector2i(8, 9)
	f.actions.grid.heights[Vector2i(1, 0)] = 2
	f.actions.grid.heights[Vector2i(0, 1)] = 2
	f.actions.grid.heights[Vector2i(1, 1)] = 2
	var walled: Array[Vector2i] = f.actions.threat_cells(enemy)
	_check(walled.is_empty(), "높이 차 2로 걸을 수도 칠 수도 없으면 위협이 없다")
	f.actions.grid.heights.erase(Vector2i(1, 0))
	f.units[1].cell = Vector2i(1, 0)
	_check(f.actions.threat_cells(enemy) == [Vector2i(1, 0)],
		"다른 유닛 칸은 지나가지 못하지만 바로 옆이면 칠 수 있다")
	f.actions.grid.heights.clear()
	_check(f.actions.threat_cells(f.units[0]).is_empty(), "아군은 위협 범위가 없다")
	enemy.stealthed = true
	_check(f.actions.threat_cells(enemy).is_empty(), "은신 적은 위협 범위가 없다")
	enemy.stealthed = false
	enemy.hit_points = 0
	_check(f.actions.threat_cells(enemy).is_empty(), "쓰러진 적은 위협 범위가 없다")
	enemy.hit_points = enemy.get_max_hit_points()


## #840: 최적화 전 threat_cells를 그대로 옮긴 기준. 새 구현이 같은 칸 집합을 내는지 비교한다.
func _reference_threat_cells(actions: CombatActions, enemy: CombatUnit) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	if enemy == null or enemy.is_ally or enemy.hit_points <= 0 or enemy.stealthed:
		return result
	var stands: Array[Vector2i] = [enemy.cell]
	stands.append_array(actions.grid.reachable_cells(enemy, enemy.get_movement()).keys())
	var attack_range: int = enemy.get_attack_range()
	for stand: Vector2i in stands:
		for x: int in range(-attack_range, attack_range + 1):
			for y: int in range(-attack_range, attack_range + 1):
				var cell: Vector2i = stand + Vector2i(x, y)
				if result.has(cell) or not actions.grid.is_floor(cell) or not CombatGrid.in_range(stand, cell, attack_range):
					continue
				if attack_range == 1 and not actions.grid.are_surrounding(stand, cell):
					continue
				result[cell] = true
	return result


## 새 threat_cells가 기준과 같은 칸을 중복 없이 내는지. 같으면 비교한 칸 수를 돌려준다.
func _threat_matches(actions: CombatActions, enemy: CombatUnit, label: String) -> int:
	var expected: Dictionary[Vector2i, bool] = _reference_threat_cells(actions, enemy)
	var actual: Dictionary[Vector2i, bool] = {}
	var duplicates: int = 0
	for cell: Vector2i in actions.threat_cells(enemy):
		duplicates += 1 if actual.has(cell) else 0
		actual[cell] = true
	var same: bool = expected.size() == actual.size() and duplicates == 0
	for cell: Vector2i in expected:
		same = same and actual.has(cell)
	_check(same, "%s: 위협 칸이 기준과 같다(기준 %d칸, 새 %d칸, 중복 %d)" % [label, expected.size(), actual.size(), duplicates])
	return expected.size()


func _test_threat_cells_match_reference() -> void:
	var f: Fixture = _fixture()
	var melee: CombatUnit = f.units[2]
	var archer: CombatUnit = f.units[3]
	archer.is_ally = false
	archer.kind = CombatUnit.Kind.ARCHER
	var grid: CombatGrid = f.actions.grid
	var compared: int = 0
	# 벽·낭떠러지·높이 차 2가 섞인 판에서 사거리 1(근접)과 사거리 8(원거리 궁수)을 모두 비교한다.
	grid.blocked_cells = [Vector2i(3, 2), Vector2i(3, 3), Vector2i(4, 2), Vector2i(2, 5)]
	grid.pits = [Vector2i(5, 5), Vector2i(5, 6)]
	grid.heights = {Vector2i(6, 4): 2, Vector2i(6, 5): 1, Vector2i(7, 7): 3}
	f.units[0].cell = Vector2i(2, 2)
	f.units[1].cell = Vector2i(1, 2)
	for placement: Array in [[Vector2i(5, 4), Vector2i(7, 4)], [Vector2i(0, 0), Vector2i(9, 9)], [Vector2i(8, 1), Vector2i(0, 9)]]:
		melee.cell = placement[0]
		archer.cell = placement[1]
		_check(melee.get_attack_range() == 1 and archer.get_attack_range() >= 2, "비교 fixture: 근접 사거리 1, 궁수 사거리 2 이상")
		compared += _threat_matches(f.actions, melee, "근접 %s" % [placement])
		compared += _threat_matches(f.actions, archer, "원거리 %s" % [placement])
	# 사거리 8과 이동력 0(제자리) 경계.
	archer.cell = Vector2i(4, 4)
	archer.movement_left = 0
	compared += _threat_matches(f.actions, archer, "원거리 제자리")
	_check(compared > 0, "위협 칸 비교가 실제로 칸을 비교함")


## 9개 스테이지와 큰 맵의 모든 적에 대해 새 threat_cells와 occludes를 기준과 비교한다.
func _test_threat_cells_stages() -> void:
	var variants: Array = []
	for index: int in range(9):
		variants.append([index, false])
	variants.append([0, true])
	var ranged_seen: bool = false
	var freed_checked: bool = false
	for variant: Array in variants:
		var scene: Node = LargeMapBattle.instantiate_game() if variant[1] else (load("res://scenes/game.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		var battle: Node2D = scene.get_node("Battle") as Node2D
		battle.set_process(false)
		(battle.get("progress") as CombatActProgress).stage_index = variant[0]
		battle.call("_start_stage", true)
		await process_frame
		var actions: CombatActions = battle.get("actions") as CombatActions
		var units: Array[CombatUnit] = battle.get("units")
		for unit: CombatUnit in units:
			if unit.is_ally:
				continue
			ranged_seen = ranged_seen or unit.get_attack_range() >= 2
			_threat_matches(actions, unit, "스테이지 %d%s %s" % [variant[0], " 큰 맵" if variant[1] else "", unit.get_display_name()])
		_check_occlusion_matches_reference(battle.get("map") as CombatMap, "스테이지 %d%s" % [variant[0], " 큰 맵" if variant[1] else ""], 4 if variant[1] else 1)
		_check_unit_markers_reused(battle.get("map") as CombatMap, units, "스테이지 %d" % variant[0])
		if not freed_checked:
			# 시작 배치에서는 아무도 장식에 가려지지 않아서(#1011) 전사를 1-1 집 뒤 칸으로 옮겨 발밑 표시를 만든다.
			units[0].cell = Vector2i(6, 9)
			(battle.get("map") as CombatMap).reveal_units(units)
			freed_checked = _check_freed_unit_marker(battle, units, "스테이지 %d" % variant[0])
		scene.free()
		await process_frame
	_check(ranged_seen, "스테이지 비교에 사거리 2 이상 적이 포함됨")
	_check(freed_checked, "발밑 표시가 있는 스테이지에서 해제 유닛 회귀를 확인함")


## #840: 열 버킷을 쓰기 전 occludes를 그대로 옮긴 기준.
func _reference_occludes(map: CombatMap, unit_cell: Vector2i, point: Vector2) -> bool:
	for marker: Node2D in (map.get("_blocked_markers") as Array) + (map.get("_prop_markers") as Array):
		if marker.position.y > map.map_to_local(unit_cell).y and map.call("_art_contains", marker, point):
			return true
	var half_width: float = map.tile_set.tile_size.x / 2.0
	for cell: Vector2i in map.get_used_cells():
		if cell.x + cell.y > unit_cell.x + unit_cell.y and absf(point.x - map.map_to_local(cell).x) <= half_width:
			if map.contains_surface(cell, point) or map.call("_contains_sides", cell, point):
				return true
	return false


## 칸마다 윗면 중심과 가장자리 점에서 새 occludes가 기준과 같은지. 유닛 칸은 비교하는 칸 자신과 그 앞뒤 칸을 쓴다.
func _check_occlusion_matches_reference(map: CombatMap, label: String, cell_step: int) -> void:
	var cells: Array[Vector2i] = map.get_used_cells()
	var offsets: Array[Vector2] = [Vector2.ZERO, Vector2(0, -10), Vector2(9, -4), Vector2(-14, 6)]
	var mismatches: int = 0
	var occluded: int = 0
	var compared: int = 0
	for index: int in range(0, cells.size(), cell_step):
		var cell: Vector2i = cells[index]
		for unit_cell: Vector2i in [cell, cells[(index * 7 + 3) % cells.size()]]:
			for offset: Vector2 in offsets:
				var point: Vector2 = map.map_to_surface(cell) + offset
				var expected: bool = _reference_occludes(map, unit_cell, point)
				compared += 1
				occluded += 1 if expected else 0
				mismatches += 0 if map.occludes(unit_cell, point) == expected else 1
	_check(mismatches == 0 and compared > 0, "%s: occludes가 기준과 같다(비교 %d, 가림 %d, 불일치 %d)" % [label, compared, occluded, mismatches])


## 같은 상태로 reveal_units를 다시 불러도 발밑 표시 노드를 새로 만들지 않고 값도 같다.
func _check_unit_markers_reused(map: CombatMap, units: Array[CombatUnit], label: String) -> void:
	var first: Array[Node2D] = []
	first.assign(map.get("_unit_markers"))
	var children: int = map.get_child_count()
	var snapshot: Array = first.map(func(marker: Node2D) -> Array: return [marker.position, (marker as Line2D).default_color])
	map.reveal_units(units)
	var second: Array[Node2D] = []
	second.assign(map.get("_unit_markers"))
	var same_nodes: bool = second.size() == first.size()
	for index: int in range(mini(first.size(), second.size())):
		same_nodes = same_nodes and first[index] == second[index] and snapshot[index] == [second[index].position, (second[index] as Line2D).default_color]
	_check(same_nodes and map.get_child_count() == children, "%s: reveal_units 반복은 발밑 표시 노드를 재사용함(표시 %d개)" % [label, first.size()])
	for marker: Node2D in first:
		_check(marker.visible, "%s: _unit_markers에는 보이는 표시만 담김" % label)


## #840: 발밑 표시가 있는 유닛을 해제한 뒤 reveal_units([])·build_grid를 불러도 오류 없이 풀 노드를 비운다. 표시가 있는 스테이지가 없으면 false.
func _check_freed_unit_marker(battle: Node2D, units: Array[CombatUnit], label: String) -> bool:
	var map: CombatMap = battle.get("map") as CombatMap
	var pool: Dictionary = map.get("_unit_marker_pool")
	if pool.is_empty():
		return false
	var victim: CombatUnit = units[0]
	for unit: CombatUnit in units:
		if pool.has(unit.get_instance_id()):
			victim = unit
	var marker: Line2D = pool.get(victim.get_instance_id())
	_check(marker != null, "%s: 해제 전 유닛의 발밑 표시가 풀에 있음" % label)
	units.erase(victim)
	victim.free()
	map.reveal_units([])
	_check(pool.is_empty() and not is_instance_valid(marker), "%s: 유닛 해제 뒤 reveal_units([])가 풀 노드를 정리함" % label)
	map.build_grid((battle.get("actions") as CombatActions).grid, map.tile_set)
	_check((map.get("_unit_marker_pool") as Dictionary).is_empty(), "%s: build_grid 뒤에도 풀이 비어 있음" % label)
	return true


func _test_ally_range_cells() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	var archer: CombatUnit = f.units[1]
	var enemy: CombatUnit = f.units[2]
	warrior.cell = Vector2i(2, 2)
	warrior.movement_left = 2
	warrior.action_left = 1
	archer.cell = Vector2i(8, 8)
	enemy.cell = Vector2i(9, 9)
	f.units[3].cell = Vector2i(9, 8)
	f.actions.grid.blocked_cells = [Vector2i(5, 2)]
	f.actions.grid.props = [CombatGrid.Prop.new(Vector2i(2, 5), "crate")]
	var movable: Dictionary[Vector2i, int] = f.actions.reachable_cells(warrior)
	var reach: Array[Vector2i] = f.actions.attack_reach_cells(warrior)
	_check(Vector2i(2, 5) in reach and Vector2i(5, 3) in reach and not movable.has(Vector2i(5, 3)),
		"근접 아군 기본 공격 도달 윤곽은 이동 가능 칸 너머 사거리 1 바깥 칸과 상자 칸을 포함")
	_check(Vector2i(5, 2) not in reach, "막힌 벽 칸은 기본 공격 도달 윤곽에서 제외")
	_check(warrior.cell in reach and movable.keys().all(func(cell: Vector2i) -> bool: return cell in reach),
		"바깥 외곽선 한 줄을 그리도록 현재 칸과 이동 가능 파랑 칸도 도달 영역에 포함")
	var unique: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in reach:
		unique[cell] = true
	_check(unique.size() == reach.size(), "기본 공격 도달 윤곽 칸은 중복이 없다")
	f.actions.grid.heights[Vector2i(5, 3)] = 2
	_check(Vector2i(5, 3) not in f.actions.attack_reach_cells(warrior),
		"근접 기본 공격 도달 윤곽은 높이 차 2 이상 칸을 제외")
	f.actions.grid.heights.clear()
	f.actions.grid.blocked_cells.clear()
	f.actions.grid.props.clear()
	warrior.action_left = 0
	_check(f.actions.attack_reach_cells(warrior).is_empty(), "행동이 없으면 기본 공격 도달 윤곽 없음")
	warrior.action_left = 1
	warrior.is_stunned = true
	_check(f.actions.attack_reach_cells(warrior).is_empty(), "기절 상태면 기본 공격 도달 윤곽 없음")
	warrior.is_stunned = false
	warrior.fallen = true
	_check(f.actions.attack_reach_cells(warrior).is_empty(), "넘어진 상태면 기본 공격 도달 윤곽 없음")
	warrior.fallen = false
	warrior.movement_left = 0
	var zero_move_reach: Array[Vector2i] = f.actions.attack_reach_cells(warrior)
	_check(zero_move_reach.size() == 9 and Vector2i(3, 2) in zero_move_reach and Vector2i(3, 3) in zero_move_reach
		and Vector2i(4, 2) not in zero_move_reach and warrior.cell in zero_move_reach,
		"남은 이동력이 0이어도 행동이 있으면 현재 칸과 주변 8칸을 기본 공격 도달 영역으로 표시")
	_check(f.actions.attack_reach_cells(enemy).is_empty(), "적 유닛은 아군 기본 공격 도달 윤곽 계산 대상이 아님")
	_check(f.actions.attack_reach_cells(warrior, "cross_slash") == zero_move_reach,
		"주변 스킬 호버 도달 윤곽은 기본 공격(사거리 1)과 같은 칸(#976)")
	_check(f.actions.attack_reach_cells(warrior, "holy_veil").is_empty()
		and f.actions.attack_reach_cells(warrior, "jump").is_empty(),
		"자기 대상·이동 동작은 호버 도달 윤곽 없음(#976)")
	_check(f.actions.attack_reach_cells(warrior, "sweep") == zero_move_reach
		and f.actions.attack_reach_cells(warrior, "whistle").is_empty(),
		"휩쓸기 호버는 주변 칸 도달 윤곽, 사거리 제한 없는 효시는 없음(#976)")
	warrior.movement_left = 1
	warrior.bonus_action_left = 1
	warrior.steel_charge_left = 1
	# 이동력 1을 돌진에 남기면 설 수 있는 칸은 현재 칸뿐이라 3×3칸이고, 기본 공격은 한 칸 걸은 뒤라 5×5칸이다.
	_check(CombatActionRules.is_ready(warrior, "steel_charge")
		and f.actions.attack_reach_cells(warrior, "steel_charge") == zero_move_reach
		and f.actions.attack_reach_cells(warrior).size() == 25,
		"강철 돌진 호버는 돌진에 쓸 이동력을 남긴 칸에서만 도달 계산(#976)")
	warrior.movement_left = 0
	# 현재 위치 기준 선택 동작 사거리 계산
	var attack_range: Array[Vector2i] = f.actions.action_range_cells(warrior, "attack")
	_check(attack_range.size() == 8 and Vector2i(3, 2) in attack_range and Vector2i(3, 3) in attack_range
		and Vector2i(4, 2) not in attack_range and warrior.cell not in attack_range,
		"근접 기본 공격 선택 시 현재 위치 사거리 1 칸만 반환")
	var slash_range: Array[Vector2i] = f.actions.action_range_cells(warrior, "cross_slash")
	_check(slash_range == attack_range and f.actions.action_range_cells(warrior, "shove") == attack_range,
		"근접 스킬 선택 시 현재 위치 주변 칸만 반환")
	_check(f.actions.action_range_cells(warrior, "holy_veil").is_empty(),
		"자기 대상 스킬은 사거리 칸 없음")
	# 원거리 아군(궁수) 도달 윤곽 및 선택 동작 사거리
	f.turns.select_unit(archer)
	archer.cell = Vector2i(1, 1)
	archer.movement_left = 1
	archer.action_left = 1
	var archer_movable: Dictionary[Vector2i, int] = f.actions.reachable_cells(archer)
	var archer_reach: Array[Vector2i] = f.actions.attack_reach_cells(archer)
	_check(Vector2i(6, 1) in archer_reach and Vector2i(7, 1) not in archer_reach
		and archer.cell in archer_reach and archer_movable.keys().all(func(cell: Vector2i) -> bool: return cell in archer_reach),
		"궁수 기본 공격 도달 영역은 이동 1 + 사거리 4까지이고 현재 칸과 이동 가능 칸도 포함")
	var archer_attack: Array[Vector2i] = f.actions.action_range_cells(archer, "attack")
	_check(Vector2i(5, 1) in archer_attack and Vector2i(6, 1) not in archer_attack and archer.cell not in archer_attack,
		"궁수 기본 공격 명시 선택 시 현재 위치 사거리 1~4 칸만 반환")
	var bow_bash: Array[Vector2i] = f.actions.action_range_cells(archer, "bow_bash")
	_check(bow_bash.size() == 8 and Vector2i(2, 1) in bow_bash and Vector2i(2, 2) in bow_bash and Vector2i(3, 1) not in bow_bash,
		"활 후려치기 선택 시 현재 위치 주변 8칸만 반환")
	# 외곽선 안쪽이 비지 않도록 사거리 안의 벽·낭떠러지도 넣는다. 제자리 사거리 4는 맵 안 6×6칸이다.
	archer.movement_left = 0
	f.actions.grid.blocked_cells = [Vector2i(3, 1)]
	f.actions.grid.pits = [Vector2i(1, 3)]
	var walled_reach: Array[Vector2i] = f.actions.attack_reach_cells(archer)
	_check(walled_reach.size() == 36 and Vector2i(3, 1) in walled_reach and Vector2i(1, 3) in walled_reach,
		"궁수 기본 공격 도달 영역은 사거리 안의 벽과 낭떠러지도 포함")


func _test_scrap_robot_stats() -> void:
	var boss: CombatUnit = _fixture().units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	ScriptedDice.start_turn(boss)
	_check(boss.get_max_hit_points() == 40 and boss.get_defense_bonus() == 2
		and boss.get_attack_bonus() == 3 and boss.get_damage_bonus() == 2
		and ScriptedDice.damage_sides(boss) == [12] and boss.get_attack_range() == 1
		and boss.movement_left == 6,
		"고철로봇-1000 전투 수치는 모든 막에서 고정")
	_check(_ability_sides(boss) == [12, 4, 8, 4, 12, 4],
		"고철로봇-1000 능력치")
	_check(boss.is_boss() and boss.get_display_name() == "고철로봇-1000"
		and CombatActionRules.belongs_to(boss, "opportunity")
		and not CombatActionRules.belongs_to(boss, "second_wind")
		and not CombatActionRules.belongs_to(boss, "cross_slash"), "보스는 기본 공격과 기회 공격만 사용")


func _test_scrap_robot_2000_stats() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = boss.get_max_hit_points()
	ScriptedDice.start_turn(boss)
	_check(boss.is_boss() and boss.get_display_name() == "고철로봇-2000"
		and boss.get_max_hit_points() == 45 and boss.get_defense_bonus() == 3
		and boss.get_attack_bonus() == 3 and ScriptedDice.damage_sides(boss) == [12]
		and boss.get_damage_bonus() == 2 and boss.get_attack_range() == 1
		and boss.movement_left == 6
		and boss.can_drop_extra_reward(), "고철로봇-2000은 모든 막에서 HP45·방어 가산3와 공통 보스 수치")
	boss.hit_points = 23
	ScriptedDice.start_turn(boss)
	_check(not boss.overloaded and boss.action_left == 1, "2000은 HP23에서 과부하 없음")
	boss.hit_points = 22
	ScriptedDice.start_turn(boss)
	_check(boss.overloaded and boss.action_left == 2, "2000은 HP22에서 과부하와 행동2개")
	_check(CombatActionRules.belongs_to(boss, "pull")
		and CombatActionRules.belongs_to(boss, "opportunity")
		and not CombatActionRules.belongs_to(f.units[0], "pull")
		and not CombatActionRules.belongs_to(f.units[1], "pull"), "만능팔은 아군 스킬로 노출하지 않음")


func _test_scrap_robot_3000_stats() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = boss.get_max_hit_points()
	ScriptedDice.start_turn(boss)
	_check(boss.is_boss() and boss.get_display_name() == "고철로봇-3000"
		and boss.get_max_hit_points() == 50 and boss.get_defense_bonus() == 4
		and boss.get_attack_bonus() == 3 and ScriptedDice.damage_sides(boss) == [12]
		and boss.get_damage_bonus() == 2 and boss.get_attack_range() == 1
		and boss.movement_left == 6
		and boss.can_drop_extra_reward(), "고철로봇-3000은 모든 막에서 HP50·방어 가산4과 공통 보스 수치")
	boss.hit_points = 26
	ScriptedDice.start_turn(boss)
	_check(not boss.overloaded and boss.action_left == 1, "3000은 HP26에서 과부하 없음")
	boss.hit_points = 25
	ScriptedDice.start_turn(boss)
	_check(boss.overloaded and boss.action_left == 2, "3000은 HP25에서 과부하와 행동2개")
	_check(CombatActionRules.belongs_to(boss, "pull") and CombatActionRules.belongs_to(boss, "spin")
		and CombatActionRules.belongs_to(boss, "opportunity")
		and not CombatActionRules.belongs_to(f.units[0], "spin")
		and not CombatActionRules.belongs_to(f.units[1], "spin"), "3000의 만능팔·회전회오리·기회 공격 범위")


func _test_spin_attacks() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	f.turns.current_unit = boss
	f.units[1].cell = Vector2i(4, 3)  # 대각선. 회전회오리는 로봇을 둘러싼 3×3칸이다.
	# 소비 순서: 전사 민첩 d8·궁수 민첩 d12 내성을 함께 → 대상마다 힘 d12 피해(#1224). 시전자는 굴리지 않는다.
	f.actions.dice = _dice_for([8, 10, 3, 3], [8, 12, 12, 12])
	_check(await f.actions.spin(boss), "회전회오리 실행")
	_check(f.units[0].hit_points == 3 and f.units[1].hit_points == 5,
		"전사는 민첩 내성 9로 실패해 피해 6+2, 궁수는 13이 DC 13과 같아 성공해 피해 8의 절반 4")
	_check(f.actions.last_save.rolls == [13] and f.actions.last_attack == null
		and f.units[0].cell == Vector2i(4, 4) and f.units[1].cell == Vector2i(4, 3),
		"회전회오리는 명중굴림 없이 대상만 굴리고 대상을 밀어내지 않음")
	_check(boss.action_left == 0 and boss.bonus_action_left == 1 and boss.reaction_left == 1
		and boss.movement_left == 6 and not f.actions.busy, "여러 대상이어도 행동 1개만 소비하고 입력 잠금을 해제")


func _test_spin_height_availability() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	f.turns.current_unit = boss
	f.actions.grid.heights[f.units[0].cell] = 2
	_check(not f.actions.can_use(boss, "spin") and boss.action_left == 1,
		"높이 차이2인 대상만 주변에 있으면 회전회오리를 쓸 수 없고 행동을 보존")


func _test_spin_height_targets() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	f.turns.current_unit = boss
	f.units[0].reaction_left = 0
	f.units[1].cell = Vector2i(5, 3)
	f.actions.grid.heights = {f.units[0].cell: 2, f.units[1].cell: 1}
	var attacked: Array[CombatUnit] = []
	f.actions.attack_animation = func(_actor: CombatUnit, target: CombatUnit) -> void:
		attacked.append(target)
		await process_frame
	f.actions.dice = _dice_for([1, 1], [12, 12])
	_check(await f.actions.spin(boss) and attacked == [f.units[1]] and f.units[1].hit_points == 2
		and f.units[0].hit_points == 11 and boss.action_left == 0,
		"회전회오리는 높이1 대상만 실제 판정하고 높이2 대상·기존 유닛 순서·행동 1 소비를 보존")
	f.actions.attack_animation = Callable()


func _test_spin_height_recheck() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	ScriptedDice.start_turn(boss)
	f.turns.current_unit = boss
	f.units[0].reaction_left = 0
	f.units[1].cell = Vector2i(5, 3)
	var attacked: Array[CombatUnit] = []
	f.actions.attack_animation = func(_actor: CombatUnit, target: CombatUnit) -> void:
		attacked.append(target)
		f.actions.grid.heights[f.units[1].cell] = 2
		await process_frame
	f.actions.dice = _dice_for([1, 1], [8, 12])
	_check(await f.actions.spin(boss) and attacked == [f.units[0]]
		and f.units[0].hit_points == 4 and f.units[1].hit_points == 9,
		"첫 공격 대기 뒤 두 번째 대상의 높이가 바뀌면 주사위·피해 없이 제외")
	f.actions.attack_animation = Callable()


func _test_tile_aim() -> void:
	var f: Fixture = _fixture()
	var grid: CombatGrid = f.actions.grid
	var actor: CombatUnit = f.units[3]
	grid.map_size = Vector2i(12, 9)
	actor.cell = Vector2i(5, 4)
	_check(CombatActionRules.AIM_RANGES["fog"] == 4 and CombatActionRules.AIM_RADII["fog"] == 1, "독안개 칸 조준은 사거리 4·반경 1")
	_check(f.actions.can_aim(actor, "fog", actor.cell) and f.actions.can_aim(actor, "fog", Vector2i(9, 8))
		and not f.actions.can_aim(actor, "fog", Vector2i(10, 4)), "사거리 0(자기 칸)과 대각선 4는 고르고 5는 못 고름")
	_check(f.actions.aim_cells(actor, "fog").size() == 81, "체비쇼프 거리 0~4의 칸은 맵 안 9×9=81칸(12×9)")
	_check(f.actions.create_prop(Vector2i(6, 4), "crate") != null and f.actions.can_aim(actor, "fog", Vector2i(6, 4))
		and f.actions.can_aim(actor, "fog", f.units[0].cell), "상자와 유닛이 있는 칸도 고를 수 있음")
	grid.blocked_cells = [Vector2i(5, 3)]
	grid.pits = [Vector2i(5, 5)]
	grid.heights = {Vector2i(4, 4): 5}
	_check(not f.actions.can_aim(actor, "fog", Vector2i(5, 3)) and not f.actions.can_aim(actor, "fog", Vector2i(5, 5))
		and not f.actions.can_aim(actor, "fog", Vector2i(-1, 4)) and f.actions.can_aim(actor, "fog", Vector2i(4, 4)),
		"벽·낭떠러지·맵 밖은 제외하고 높이는 보지 않음")
	_check(f.actions.can_aim(actor, "fog", Vector2i(5, 1)), "중간 칸이 막혀도 곡사로 넘김")
	_check(not f.actions.can_aim(actor, "attack", actor.cell) and f.actions.aim_cells(actor, "attack").is_empty(),
		"칸 조준 항목이 없는 동작은 칸을 못 고름")
	grid.blocked_cells.clear()
	grid.pits.clear()
	grid.heights = {Vector2i(9, 5): 2, Vector2i(8, 4): 1}
	var area: Array[Vector2i] = f.actions.aim_area(actor, "fog", Vector2i(9, 4))
	_check(area.size() == 8 and Vector2i(9, 5) not in area and Vector2i(8, 4) in area and Vector2i(8, 3) in area,
		"반경 1은 3×3칸이고 높이 차 2 칸은 영역에서 제외")
	grid.pits = [Vector2i(9, 3)]
	_check(f.actions.create_prop(Vector2i(10, 4), "rock") != null
		and f.actions.aim_area(actor, "fog", Vector2i(9, 4)) == [Vector2i(8, 3), Vector2i(10, 3),
			Vector2i(8, 4), Vector2i(9, 4), Vector2i(10, 4), Vector2i(8, 5), Vector2i(10, 5)],
		"영역은 낭떠러지를 빼고 바위 칸을 포함")
	_check(f.actions.aim_area(actor, "fog", Vector2i(9, 3)).is_empty() and f.actions.aim_area(actor, "fog", Vector2i(-1, 4)).is_empty(),
		"고를 수 없는 칸의 영역은 비어 있음")


func _test_area_cells() -> void:
	var grid: CombatGrid = _fixture().actions.grid
	grid.map_size = Vector2i(3, 3)
	_check(grid.area_cells(Vector2i.ZERO, 1) == [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
		and grid.area_cells(Vector2i(1, 1), 1).size() == 9,
		"반경1은 대각선을 포함한 3×3칸이고 맵 모서리에서는 맵 안 칸만 포함")
	grid.heights = {Vector2i(1, 0): 1, Vector2i(0, 1): -1}
	_check(grid.area_cells(Vector2i.ZERO, 1).size() == 4,
		"영향 칸은 중심보다 높거나 낮아도 높이 차이1을 포함")
	grid.blocked_cells = [Vector2i(1, 0)]
	grid.pits = [Vector2i(0, 1)]
	_check(grid.area_cells(Vector2i.ZERO, 2) == [Vector2i.ZERO, Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1),
			Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
		"반경2는 막힌 칸과 낭떠러지를 제외하되 중간 칸을 따라 전파하지 않음")
	grid.heights = {Vector2i(2, 0): 2, Vector2i(0, 2): -2, Vector2i(1, 1): 1}
	_check(grid.area_cells(Vector2i.ZERO, 2) == [Vector2i.ZERO, Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)],
		"넓은 반경에서도 모든 영향 칸의 높이는 중심과 직접 비교")
	_check(grid.area_cells(Vector2i.ZERO, 0) == [Vector2i.ZERO]
		and grid.area_cells(Vector2i.ZERO, -1).is_empty(), "반경0은 중심만 포함하고 음의 반경은 거부")
	_check(grid.area_cells(Vector2i(-1, 0), 1).is_empty()
		and grid.area_cells(Vector2i(1, 0), 1).is_empty()
		and grid.area_cells(Vector2i(0, 1), 1).is_empty(), "맵 밖·막힌 칸·낭떠러지 중심은 빈 범위")
	_check(grid.in_range(Vector2i.ZERO, Vector2i(2, 0), 2),
		"일반 사거리는 범위 스킬의 높이 제한을 적용하지 않고 평면 거리를 유지")


func _test_spin_reactions_and_reuse() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 25
	ScriptedDice.start_turn(boss)
	f.turns.current_unit = boss
	f.units[1].cell = Vector2i(5, 3)
	# 피해가 가장 낮아도 5+2라 세 번 맞고도 남게 HP를 올린다.
	f.units[0].hit_points = 22
	f.units[1].hit_points = 20
	var prompts: Array[String] = []
	f.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		prompts.append(kind)
		f.actions.resolve_reaction(true)
	)
	f.actions.dice = _dice_for([5, 1, 1, 1], [8, 12, 12, 12])
	_check(await f.actions.spin(boss) and f.units[0].hit_points == 15 and f.units[1].hit_points == 13
		and prompts.is_empty() and f.units[0].reaction_left == 1,
		"내성굴림 피해에는 공격 굴림이 없어 반응을 묻지 않고 대상마다 독립 피해")
	f.actions.dice = _dice_for([8, 12, 1, 3], [8, 12, 12, 12])
	_check(await f.actions.spin(boss) and f.units[0].hit_points == 8 and f.units[1].hit_points == 9
		and prompts.is_empty() and boss.action_left == 0,
		"과부하 같은 턴에 다시 쓰며 전사 민첩 d8 최댓값 9는 DC 13 미만이라 실패해 피해 5+2, 궁수 최댓값 15는 성공해 피해 6+2의 절반")
	ScriptedDice.start_turn(boss)
	f.units[1].cell = Vector2i(9, 9)
	f.actions.dice = _dice_for([1, 1], [8, 12])
	_check(await f.actions.spin(boss) and f.units[0].hit_points == 1 and f.units[1].hit_points == 9
		and CombatActionRules.uses_left(boss, "spin") == -1,
		"다음 턴에도 횟수·대기 제한 없이 쓰며 사거리 밖 아군은 굴리지 않음")


func _test_spin_incapacitation() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	f.units[0].hit_points = 3
	f.units[1].cell = Vector2i(5, 3)
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[2], f.units[1], f.units[0], f.units[3]])
	f.actions.dice = _dice_for([1, 1, 1, 2], [8, 12, 12, 12])
	_check(await f.actions.spin(boss) and f.units[0].hit_points == 0
		and f.units[1].hit_points == 2 and boss.action_left == 0,
		"첫 대상 전투 불능 뒤 남은 대상 공격과 한 번 소비한 행동을 유지")
	var interrupted: Fixture = _fixture()
	boss = interrupted.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	boss.hit_points = 50
	interrupted.units[1].cell = Vector2i(5, 3)
	ScriptedDice.arrange_turns(interrupted.turns, interrupted.units, [interrupted.units[2], interrupted.units[1], interrupted.units[0], interrupted.units[3]])
	interrupted.actions.attack_animation = func(actor: CombatUnit, _target: CombatUnit) -> void:
		interrupted.actions.incapacitate(actor)
		await process_frame
	interrupted.actions.dice = _dice_for([], [])
	_check(await interrupted.actions.spin(boss) and boss.hit_points == 0
		and interrupted.units[0].hit_points == 11 and interrupted.units[1].hit_points == 9
		and not interrupted.actions.busy, "연출 대기 중 시전자가 전투 불능이면 대상 내성·피해 없이 중단하고 입력 잠금 해제")
	interrupted.actions.attack_animation = Callable()


func _test_pull_success() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	boss.cell = Vector2i(4, 4)
	ScriptedDice.start_turn(boss)
	f.turns.current_unit = boss
	f.units[0].cell = Vector2i(1, 1)
	var target: CombatUnit = f.units[1]
	target.cell = Vector2i(7, 4)
	var reactor: CombatUnit = f.units[3]
	reactor.kind = CombatUnit.Kind.WARRIOR
	reactor.cell = Vector2i(7, 3)
	_check(CombatGrid.distance(reactor.cell, target.cell) == 1,
		"만능팔 검사 대상은 다른 적의 기회 공격 위협 칸에서 시작")
	# 보스 옆 세로 세 칸 (5, 3)·(5, 4)·(5, 5)는 대상과의 거리가 모두 2지만, 직선 거리가 가장 가까운 정면 칸 (5, 4) 하나로 정해진다.
	f.actions.dice = _dice_for([1], [6])
	_check(f.actions.pull(boss, target), "거리3 만능팔 실행")
	_check(target.cell == Vector2i(5, 4) and target.hit_points == 9
		and target.movement_left == 4 and reactor.reaction_left == 1,
		"성공 시 대상에게 가장 가까운 주변 빈 칸으로 피해·이동력 소비·기회 공격 없이 끌어옴")
	_check(boss.action_left == 0 and boss.bonus_action_left == 1,
		"만능팔은 행동 하나만 소비")


func _test_pull_contest_and_cooldown() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 22
	boss.cell = Vector2i(4, 4)
	f.units[0].cell = Vector2i(1, 1)
	var target: CombatUnit = f.units[1]
	target.cell = Vector2i(7, 4)
	target.kind = CombatUnit.Kind.WARRIOR
	target.hit_points = 12
	f.units[3].cell = Vector2i(9, 9)
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[2], f.units[1], f.units[0], f.units[3]])
	_check(CombatActionRules.save_dc(boss, "pull") == 13, "만능팔 DC = 고철로봇 힘 d12 표준값 10 + 장비 힘 가감 0 + 명중 가산 3")
	f.actions.dice = _dice_for([9], [20])
	_check(f.actions.pull(boss, target) and target.cell == Vector2i(7, 4) and target.hit_points == 12,
		"전사는 힘 d20으로 내성굴림하고 DC와 같으면 성공해 위치·HP 유지")
	_check(f.logs.has("고철로봇-2000 만능팔: 아군 전사 · 내성 13 이상")
		and f.logs.has("아군 전사 힘 내성굴림: 성공 · 힘 d20 13 + 0 = 13 (13 이상 필요)") and f.logs.has("만능팔: 실패"),
		"만능팔 로그는 DC와 대상의 내성굴림 하나만 보임: " + str(f.logs))
	_check(boss.action_left == 1 and not f.actions.can_use(boss, "pull")
		and not f.actions.pull(boss, target), "실패해도 과부하 두 번째 행동으로 만능팔 재사용 불가")
	for turn: int in range(4):
		f.turns.end_turn()
	_check(f.turns.current_unit == boss and boss.action_left == 2
		and not f.actions.can_use(boss, "pull") and not f.actions.pull(boss, target),
		"다음 실제 보스 턴에는 만능팔을 쉬고 행동을 소비하지 않음")
	for turn: int in range(4):
		f.turns.end_turn()
	_check(f.turns.current_unit == boss and f.actions.can_use(boss, "pull"),
		"그다음 실제 보스 턴부터 만능팔 재사용 가능")
	target.kind = CombatUnit.Kind.ARCHER
	target.hit_points = 14
	f.actions.dice = _dice_for([6], [6])
	_check(f.actions.pull(boss, target) and target.cell == Vector2i(5, 4) and target.hit_points == 14,
		"궁수의 힘 d6 최댓값 6은 DC 13에 못 미쳐 끌림")
	# 끌려온 궁수는 과부하 고철로봇의 턴 시작 화상을 받는다. 그 굴림은 준비값 밖이라 seed로 잇는다 (#464).
	f.actions.dice = ScriptedDice.new([], []).then_seeded()
	for turn: int in range(8):
		f.turns.end_turn()
	target.kind = CombatUnit.Kind.WARRIOR
	target.hit_points = 12
	target.cell = Vector2i(7, 4)
	target.is_stunned = true
	f.actions.dice = _dice_for([9], [20])
	_check(f.turns.current_unit == boss and f.actions.pull(boss, target) and target.cell == Vector2i(7, 4)
		and f.actions.last_save.rolls == [13] and f.actions.last_attack == null,
		"만능팔에는 기절 대상의 자동 실패가 없어 기절한 전사도 내성굴림으로 버팀")


func _test_pull_destinations() -> void:
	for choice: int in [1, 2]:
		var f: Fixture = _fixture()
		var boss: CombatUnit = f.units[2]
		boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
		boss.hit_points = 45
		boss.cell = Vector2i(4, 4)
		f.turns.current_unit = boss
		f.units[0].cell = Vector2i(1, 1)
		f.units[1].cell = Vector2i(7, 4)
		f.units[3].cell = Vector2i(9, 9)
		# 일직선의 가장 가까운 칸이 막히면 그 양옆 대각선 칸이 대상과 같은 직선 거리다.
		f.actions.grid.blocked_cells = [Vector2i(5, 4)]
		f.actions.dice = _dice_for([1, choice], [6, 2])
		_check(f.actions.pull(boss, f.units[1])
			and f.units[1].cell == [Vector2i(5, 5), Vector2i(5, 3)][choice - 1],
			"대상에게 같은 거리인 주변 빈 칸 두 곳을 d2로 선택")
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.hit_points = 45
	boss.cell = Vector2i(4, 4)
	f.turns.current_unit = boss
	f.units[0].cell = Vector2i(1, 1)
	f.units[3].cell = Vector2i(9, 9)
	for distance: int in range(6):
		f.units[1].cell = Vector2i(4 + distance, 4)
		_check(f.actions.can_target(boss, f.units[1], "pull") == (distance in [2, 3]),
			"만능팔은 거리2~3만 대상")
	f.units[1].cell = Vector2i(6, 5)
	f.units[3].cell = Vector2i(5, 4)
	f.actions.dice = _dice_for([1], [6])
	_check(f.actions.pull(boss, f.units[1]) and f.units[1].cell == Vector2i(5, 5),
		"가장 가까운 한 칸이 차 있으면 남은 가까운 빈 칸을 선택")
	boss.begin_stage(false)
	f.units[1].cell = Vector2i(7, 4)
	for cell: Vector2i in CombatGrid.surrounding_cells(boss.cell):
		if f.actions.grid.unit_at(cell) != null:
			continue
		var blocker: CombatUnit = CombatUnit.new()
		blocker.is_ally = false
		blocker.cell = cell
		f.units.append(blocker)
		_created.append(blocker)
	f.actions.dice = _dice_for([], [])
	_check(not f.actions.can_use(boss, "pull") and not f.actions.pull(boss, f.units[1])
		and boss.action_left == 1, "주변 빈 칸이 없으면 판정·행동 소비 없이 만능팔 거부")


## #503: 과부하 조건·효과와 물 칸 규칙을 켜지기 전부터 읽는 문구.
func _test_scrap_robot_overload_text() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = boss.get_max_hit_points()
	_check(CombatActionRules.overload_status(boss) == "과부하 대기(HP 20 이하)", "켜지기 전 상태 줄에 과부하 조건")
	_check(CombatActionRules.overload_text(boss) == "과부하 (꺼짐)\nHP 20 이하: 발동\n턴마다: 행동 2번\n"
		+ "턴 시작: 자신은 피해 2, 주변의 모든 유닛은 화상 1중첩 (판정 없음)\n물 칸: 화상 해제, 화상 면역", "켜지기 전 호버에 과부하 조건·효과·물 칸 규칙")
	boss.hit_points = 20
	_check(CombatActionRules.overload_status(boss) == "과부하", "켜진 뒤 상태 줄은 과부하")
	_check(CombatActionRules.overload_text(boss).begins_with("과부하 (켜짐)\nHP 20 이하: 발동\n"),
		"켜진 뒤 호버는 켜짐 표시")
	for pair: Array in [[CombatUnit.Kind.SCRAP_ROBOT_2000, 22], [CombatUnit.Kind.SCRAP_ROBOT_3000, 25]]:
		var robot: CombatUnit = f.units[3]
		robot.kind = pair[0]
		robot.overloaded = false
		robot.hit_points = robot.get_max_hit_points()
		_check(CombatActionRules.overload_status(robot) == "과부하 대기(HP %d 이하)" % pair[1]
			and CombatActionRules.overload_text(robot).begins_with("과부하 (꺼짐)\nHP %d 이하: 발동\n" % pair[1]),
			"모델마다 과부하 조건 숫자: %d" % pair[1])
	for unit: CombatUnit in [f.units[0], f.units[1]]:
		_check(CombatActionRules.overload_status(unit).is_empty() and CombatActionRules.overload_text(unit).is_empty(),
			"고철로봇이 아니면 과부하 문구 없음")
	f.units[3].kind = CombatUnit.Kind.WARRIOR
	_check(CombatActionRules.overload_text(f.units[3]).is_empty(), "적 야만인도 과부하 문구 없음")


func _test_scrap_robot_overload() -> void:
	var boss: CombatUnit = _fixture().units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 21
	ScriptedDice.start_turn(boss)
	_check(boss.action_left == 1, "HP 21에서 과부하가 켜지지 않음")
	boss.hit_points = 20
	ScriptedDice.start_turn(boss)
	_check(boss.action_left == 2, "HP 20에서 턴 행동 2개")
	boss.spend_resource(CombatUnit.TurnResource.ACTION)
	boss.hit_points = 19
	_check(boss.action_left == 1, "추가 피해로 과부하 행동을 중복 지급하지 않음")
	boss.hit_points = 40
	ScriptedDice.start_turn(boss)
	_check(boss.action_left == 2, "회복해도 과부하가 전투 중 유지됨")


## 과부하의 추가 행동은 켜진 다음 자기 턴 시작부터 받는다 (개발 결정 #410).
func _test_scrap_robot_overload_timing() -> void:
	var own: Fixture = _fixture()
	var boss: CombatUnit = own.units[2]
	var warrior: CombatUnit = own.units[0]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 22
	ScriptedDice.arrange_turns(own.turns, own.units, [boss, own.units[3], warrior, own.units[1]])
	own.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void:
		own.actions.resolve_reaction(true))
	own.actions.dice = _dice_for([11, 5], ScriptedDice.attack_sides(warrior, 1, "opportunity") + ScriptedDice.damage_sides(warrior, "opportunity"))
	_check(await own.actions.move_to(boss, Vector2i(6, 4)), "보스가 자기 턴에 전사 옆에서 걸어 나감")
	_check(boss.hit_points <= 20 and boss.overloaded and boss.action_left == 1,
		"자기 턴 중 기회 공격으로 켜진 과부하는 그 턴에 행동을 더하지 않음")
	boss.spend_resource(CombatUnit.TurnResource.ACTION)
	own.turns.end_turn()
	own.turns.end_turn()
	own.turns.end_turn()
	own.turns.end_turn()
	_check(own.turns.current_unit == boss and boss.action_left == 2, "다음 자기 턴부터 행동 2개")
	var spent: CombatUnit = _fixture().units[2]
	spent.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	spent.hit_points = 40
	ScriptedDice.start_turn(spent)
	spent.spend_resource(CombatUnit.TurnResource.ACTION)
	spent.hit_points = 20
	_check(spent.overloaded and spent.action_left == 0, "행동을 쓴 뒤 켜진 과부하는 그 턴에 행동을 돌려주지 않음")
	var ally_turn: Fixture = _fixture()
	boss = ally_turn.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 21
	boss.reaction_left = 0
	ally_turn.actions.dice = _dice_for([15, 5],
		ScriptedDice.attack_sides(ally_turn.units[0]) + ScriptedDice.damage_sides(ally_turn.units[0]))
	_check(await ally_turn.actions.attack(ally_turn.units[0], boss), "아군 턴에 보스 공격")
	_check(boss.overloaded and boss.action_left == 1, "아군 턴에 켜진 과부하도 그 자리에서 행동을 더하지 않음")
	ally_turn.turns.end_turn()
	ally_turn.turns.end_turn()
	_check(ally_turn.turns.current_unit == boss and boss.action_left == 2, "아군 턴에 켜지면 바로 다음 보스 턴에 행동 2개")


func _test_scrap_robot_turn_damage() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 20
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[0], f.units[1], f.units[3], f.units[2]])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == f.units[3] and boss.hit_points == 20,
		"같은 적 묶음에 들어가도 실제 보스 순서 전에는 자기 피해 없음")
	f.turns.end_turn()
	_check(f.turns.current_unit == boss and boss.hit_points == 18 and boss.action_left == 2,
		"보스 실제 턴 시작에 자기 피해 2와 행동 2개")
	f.turns.remove_unit(f.units[3])
	_check(boss.hit_points == 18, "묶음 재계산으로 자기 피해를 중복 적용하지 않음")
	f.turns.end_turn()
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == boss and boss.hit_points == 16,
		"다음 라운드 자기 턴에 다시 자기 피해 2")
	for remaining_enemy: bool in [false, true]:
		var dying: Fixture = _fixture()
		var doomed: CombatUnit = dying.units[2]
		doomed.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
		doomed.hit_points = 2 if remaining_enemy else 1
		if not remaining_enemy:
			dying.actions.incapacitate(dying.units[3])
		var living: Array[CombatUnit] = dying.units.duplicate()
		var order: Array[CombatUnit] = [living[0], living[1], living[3], living[2]]
		if not remaining_enemy:
			living.erase(dying.units[3])
			order.erase(dying.units[3])
		ScriptedDice.arrange_turns(dying.turns, living, order)
		dying.turns.end_turn()
		dying.turns.end_turn()
		if remaining_enemy:
			dying.turns.end_turn()
		_check(doomed.hit_points == 0 and doomed not in dying.turns.ordered_units
			and not doomed.visible,
			"자기 피해 HP 0은 즉시 전투 불능·턴 제거")
		_check(dying.actions.is_victory() == not remaining_enemy
			and dying.actions.is_over() == not remaining_enemy,
			"다른 살아 있는 적이 없을 때만 승리")
		_check(not dying.actions.can_use(doomed, "attack")
			and dying.turns.current_unit != doomed, "전투 불능 보스는 그 턴과 이후 턴에 행동 불가")


## 과부하 고철로봇의 턴 시작 화상 방출: 반경 1(높이 차 1 이하), 판정 없음 (#464).
func _test_scrap_robot_overload_burn() -> void:
	for kind: CombatUnit.Kind in CombatActions.SCRAP_ROBOTS:
		var f: Fixture = _burn_fixture(kind, true)
		var boss: CombatUnit = f.units[2]
		var warrior: CombatUnit = f.units[0]
		f.actions.apply_status(boss, warrior, "burn")
		warrior.burn_turns = 2
		_start_boss_turn(f)
		_check(warrior.burn_stacks == 2 and warrior.burn_turns == 3, "방출한 화상은 쌓이고 3턴으로 갱신 (%d)" % kind)
		_check(f.units[1].get_status_count("burn") == 0 and f.units[3].get_status_count("burn") == 0
			and boss.get_status_count("burn") == 0, "반경 밖 유닛과 로봇 자신은 화상을 받지 않음")
		var before: Fixture = _burn_fixture(kind, false)
		_start_boss_turn(before)
		_check(before.units[0].get_status_count("burn") == 0, "과부하 전에는 방출 없음 (%d)" % kind)
	var capped: Fixture = _burn_fixture(CombatUnit.Kind.SCRAP_ROBOT_1000, true)
	for _i: int in range(3):
		capped.actions.apply_status(capped.units[2], capped.units[0], "burn")
	_start_boss_turn(capped)
	_check(capped.units[0].get_status_count("burn") == 3, "화상 상한 3을 넘지 않음")
	var tall: Fixture = _burn_fixture(CombatUnit.Kind.SCRAP_ROBOT_1000, true)
	tall.units[3].cell = Vector2i(5, 5)
	tall.actions.grid.heights[tall.units[0].cell] = 1
	tall.actions.grid.heights[tall.units[3].cell] = 2
	tall.units[1].cell = Vector2i(6, 3)
	_start_boss_turn(tall)
	_check(tall.units[1].get_status_count("burn") == 1, "방출은 대각선 주변 칸에도 닿음")
	_check(tall.units[0].get_status_count("burn") == 1 and tall.units[3].get_status_count("burn") == 0,
		"높이 차 1은 맞고 2는 맞지 않음")
	var wet: Fixture = _burn_fixture(CombatUnit.Kind.SCRAP_ROBOT_1000, true)
	wet.actions.grid.water_cells = [wet.units[0].cell]
	_start_boss_turn(wet)
	_check(wet.units[0].get_status_count("burn") == 0, "물 위 유닛은 화상을 받지 않음")


func _burn_fixture(kind: CombatUnit.Kind, overloaded: bool) -> Fixture:
	var f: Fixture = _fixture()
	f.actions.dice = ScriptedDice.new([], []).then_seeded()
	f.units[2].kind = kind
	f.units[2].hit_points = 10 if overloaded else f.units[2].get_max_hit_points()
	return f


## 보스 바로 앞 유닛까지 턴을 넘겨 보스의 실제 턴 시작을 일으킨다.
func _start_boss_turn(f: Fixture) -> void:
	ScriptedDice.arrange_turns(f.turns, f.units, [f.units[0], f.units[1], f.units[3], f.units[2]])
	for _i: int in range(3):
		f.turns.end_turn()


func _test_scrap_robot_stun_immunity() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 40
	boss.cell = Vector2i(6, 4)
	# 충격 화살을 없앤 뒤에도(#528) 기절 규칙과 보스 면역은 남는다.
	_check(not f.actions.apply_status(f.units[1], boss, "stun") and not boss.is_stunned
		and f.actions.apply_status(f.units[1], f.units[3], "stun") and f.units[3].is_stunned,
		"보스는 내성 굴림 없이 기절에 면역, 일반 몬스터는 기절")


func _test_scrap_robot_opportunity() -> void:
	var f: Fixture = _fixture()
	var boss: CombatUnit = f.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	boss.hit_points = 40
	f.actions.dice = _dice_for([11, 5], ScriptedDice.attack_sides(boss) + ScriptedDice.damage_sides(boss))
	_check(await f.actions.move_to(f.units[0], Vector2i(3, 5)), "보스 주변 칸에서 이동")
	_check(f.units[0].hit_points == 1 and boss.reaction_left == 0,
		"보스 기회 공격은 힘 d12 +3·피해 힘 d12+2로 반응을 소비")


func _test_novice_stats() -> void:
	var f: Fixture = _fixture()
	for index: int in [2, 3]:
		var enemy: CombatUnit = f.units[index]
		_check(enemy.get_max_hit_points() == (12 if index == 2 else 14)
			and enemy.get_defense_bonus() == 0
			and enemy.get_attack_bonus() == (3 if index == 2 else 0) and enemy.get_damage_bonus() == 1,
			"풋내기 HP·방어 가산·공격 가산·피해는 모든 막에서 고정")
		_check(_ability_sides(enemy) == ([10, 6, 4, 4, 4, 4] if index == 2 else [4, 10, 4, 4, 4, 4])
			and enemy.get_attack_range() == (1 if index == 2 else 8)
			and enemy.movement_left == 6, "풋내기 능력치·이동력·사거리")
	_check(CombatActionRules.belongs_to(f.units[2], "second_wind")
		and CombatActionRules.belongs_to(f.units[2], "opportunity")
		and not CombatActionRules.belongs_to(f.units[2], "cross_slash")
		and not CombatActionRules.belongs_to(f.units[2], "holy_veil"), "야만인은 숨 고르기와 기회 공격만 사용")
	_check(CombatActionRules.belongs_to(f.units[3], "disengage")
		and not CombatActionRules.belongs_to(f.units[3], "opportunity")
		and not CombatActionRules.belongs_to(f.units[3], "mark")
		and not CombatActionRules.belongs_to(f.units[3], "shock"), "풋내기 궁수는 물러서며 쏘기만 사용")
	_check(_ability_sides(f.units[0]) == [20, 8, 6, 4, 8, 12]
		and f.units[0].get_defense_bonus() == 0 and f.units[0].get_damage_bonus() == 0
		and _ability_sides(f.units[1]) == [6, 12, 20, 6, 4, 10]
		and f.units[1].get_defense_bonus() == 0 and f.units[1].get_damage_bonus() == 0,
		"아군 전사·궁수의 여섯 주사위와 피해 가산 0(궁수 #528)")


func _test_novice_damage() -> void:
	for index: int in [2, 3]:
		for maximum: bool in [false, true]:
			var f: Fixture = _fixture()
			var actor: CombatUnit = f.units[index]
			var target: CombatUnit = f.units[0]
			f.turns.end_turn()
			f.turns.end_turn()
			if index == 3:
				f.turns.end_turn()
			target.reaction_left = 0
			# 팔랑크스 AC +1이 붙지 않게 궁수를 전사에게서 떨어뜨린다.
			f.units[1].cell = Vector2i(1, 4)
			var attack_sides: int = actor.get_ability_sides(actor.get_attack_ability())
			f.actions.dice = _dice_for([attack_sides if maximum else 5, 2],
				ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
			_check(await f.actions.attack(actor, target), "풋내기 기본 공격 실행")
			_check(f.actions.last_attack.success and f.actions.last_damage == 5 and target.hit_points == 6
				and f.actions.last_damage_rolls == [4],
				"풋내기 피해는 명중굴림 최대 면에서도 공격 능력치 d10 한 번 +1")


func _test_spiderling_stats_and_damage() -> void:
	# 방어 가산 -1로 전사 AC를 5로 낮춘다. 힘 d4의 면 3은 눈 2라 2+3이 AC 5와 같아 명중하고, 면 4는 최댓값 3이다. 면 1은 절대실패면이다.
	for attack_roll: int in [3, 4]:
		var f: Fixture = _fixture()
		var spiderling: CombatUnit = f.units[2]
		spiderling.kind = CombatUnit.Kind.SPIDERLING
		_check(spiderling.get_max_hit_points() == 1 and spiderling.get_defense_bonus() == 0
			and spiderling.get_attack_bonus() == 3 and spiderling.get_damage_bonus() == 1
			and ScriptedDice.damage_sides(spiderling) == [4] and spiderling.get_attack_range() == 1
			and _ability_sides(spiderling) == [4, 8, 4, 4, 4, 4], "새끼 거미의 HP·방어·공격은 모든 막에서 고정")
		_check(spiderling.movement_left == 6, "새끼 거미의 능력치·이동력")
		for action: String in CombatActionRules.NAMES:
			_check(CombatActionRules.belongs_to(spiderling, action) == (action in ["attack", "jump", "opportunity"]),
				"새끼 거미는 기본 공격과 공용 점프·기회 공격만 사용 (#434): " + action)
		f.turns.end_turn()
		f.turns.end_turn()
		f.units[0].reaction_left = 0
		# 팔랑크스 AC +1이 붙지 않게 궁수를 전사에게서 떨어뜨린다.
		f.units[1].cell = Vector2i(1, 4)
		f.units[0].armor = {"kind": "armor", "stats": {"defense_bonus": -1}}
		f.actions.dice = _dice_for([attack_roll, 4], ScriptedDice.attack_sides(spiderling)
			+ ScriptedDice.damage_sides(spiderling))
		var logs: Array[String] = []
		f.actions.logged.connect(func(line: String) -> void: logs.append(line))
		_check(await f.actions.attack(spiderling, f.units[0]), "새끼 거미 기본 공격 실행")
		_check(f.actions.last_damage == 4 and f.units[0].hit_points == 7
			and f.actions.last_damage_rolls == [3], "새끼 거미는 AC와 같은 값·최댓값 명중 모두 힘 d4를 새로 굴려 피해 3+1")
		_check(logs[-1] == "%s에게 피해 4 (힘 d4 3 + 1) · 남은 HP 7" % f.units[0].get_display_name(),
			"새끼 거미 피해 로그는 힘 d4 굴림과 피해 보정: " + logs[-1])


func _test_mother_stats_and_damage() -> void:
	var f: Fixture = _fixture()
	var mother: CombatUnit = f.units[2]
	mother.kind = CombatUnit.Kind.MOTHER_SPIDER
	ScriptedDice.start_turn(mother)
	_check(mother.get_max_hit_points() == 20 and mother.get_defense_bonus() == 1
		and mother.get_attack_bonus() == 3 and mother.get_damage_bonus() == 2
		and ScriptedDice.damage_sides(mother) == [8] and mother.get_attack_range() == 1
		and mother.movement_left == 6,
		"엄마 거미의 HP·방어·공격·이동력은 모든 막에서 고정")
	_check(_ability_sides(mother) == [8, 6, 4, 4, 6, 8],
		"엄마 거미의 여섯 능력치 주사위")
	_check(CombatActionRules.belongs_to(mother, "opportunity")
		and not CombatActionRules.belongs_to(mother, "holy_veil"), "엄마 거미는 기회 공격을 하고 성스러운 장막은 하지 않음")
	f.turns.end_turn()
	f.turns.end_turn()
	f.units[0].reaction_left = 0
	f.actions.dice = _dice_for([8, 5], ScriptedDice.attack_sides(mother) + ScriptedDice.damage_sides(mother))
	_check(await f.actions.attack(mother, f.units[0]) and f.actions.last_damage == 8
		and f.units[0].hit_points == 3, "엄마 거미 기본 공격은 힘 d8+3와 피해 힘 d8+2 적용")


func _test_spawn_spiderling() -> void:
	var expected: Array[Vector2i] = [Vector2i(4, 5), Vector2i(3, 4), Vector2i(4, 3)]
	for choice: int in range(expected.size()):
		var f: Fixture = _fixture()
		var mother: CombatUnit = f.units[2]
		mother.kind = CombatUnit.Kind.MOTHER_SPIDER
		mother.refill_turn_resources()
		mother.cell = Vector2i(4, 4)
		f.units[0].cell = Vector2i(5, 4)
		f.units[1].cell = Vector2i(1, 4)
		f.units[3].cell = Vector2i(9, 9)
		f.turns.end_turn()
		f.turns.end_turn()
		f.actions.dice = _dice_for([choice + 1], [3])
		_check(f.actions.can_use(mother, "spawn") and f.actions.spawn_spiderling(mother),
			"엄마 거미는 점유 칸을 뺀 무작위 빈 칸에 새끼 낳기")
		var child: CombatUnit = f.units.back()
		_created.append(child)
		_check(f.units.size() == 5 and child.kind == CombatUnit.Kind.SPIDERLING
			and child.hit_points == 1 and child.cell == expected[choice] and not child.is_ally,
			"무작위 선택은 모든 인접 빈 칸을 포함하고 HP1 새끼를 생성")
		_check(mother.action_left == 0 and mother.bonus_action_left == 1
			and mother.movement_left == 6 and f.turns.current_unit == mother
			and f.turns.is_turn_finished(child), "새끼 낳기는 행동만 쓰고 새끼는 생성 라운드 대기")
		_check(f.actions.grid.unit_at(child.cell) == child and not f.actions.can_move(mother, child.cell)
			and f.actions.can_target(f.units[1], child, "attack"),
			"생성한 새끼를 기존 점유 칸·공격 대상 검사에 반영")
		_check(not f.actions.spawn_spiderling(mother) and f.units.size() == 5,
			"행동을 쓴 엄마는 같은 턴에 새끼를 다시 낳지 못함")
	var edge: Fixture = _fixture()
	var mother: CombatUnit = edge.units[2]
	mother.kind = CombatUnit.Kind.MOTHER_SPIDER
	mother.cell = Vector2i.ZERO
	edge.actions.grid.map_size = Vector2i(2, 2)
	edge.units[0].cell = Vector2i(1, 0)
	edge.units[1].cell = Vector2i(0, 1)
	edge.units[3].cell = Vector2i(9, 9)
	edge.turns.end_turn()
	edge.turns.end_turn()
	_check(not edge.actions.can_use(mother, "spawn") and not edge.actions.spawn_spiderling(mother)
		and mother.action_left == 1, "가장자리의 맵 안 인접 칸이 모두 점유되면 생성·비용 소비 없음")
	edge.units[1].cell = Vector2i(1, 1)
	mother.is_stunned = true
	_check(not edge.actions.can_use(mother, "spawn") and not edge.actions.spawn_spiderling(mother),
		"빈 칸이 있어도 기절한 엄마는 새끼 낳기 불가")
	mother.is_stunned = false
	edge.actions.dice = _dice_for([1], [1])
	_check(edge.actions.spawn_spiderling(mother), "빈 칸이 다시 생기면 새끼 낳기 가능")
	var child: CombatUnit = edge.units.back()
	_created.append(child)
	_check(child.cell == Vector2i(0, 1), "가장자리에서는 맵 밖 좌표를 생성 후보에서 제외")


func _test_novice_uses() -> void:
	var f: Fixture = _fixture()
	f.turns.end_turn()
	f.turns.end_turn()
	var barbarian: CombatUnit = f.units[2]
	barbarian.hit_points = 6
	f.actions.dice = _dice_for([10], [10])
	_check(f.actions.use_self(barbarian, "second_wind") and barbarian.hit_points == 12
		and barbarian.bonus_action_left == 0 and barbarian.second_wind_left == 0,
		"야만인 숨 고르기는1d10+1 회복을 최대 HP에 제한하고 보조 행동·횟수 소비")
	ScriptedDice.start_turn(barbarian)
	barbarian.hit_points = 6
	_check(not f.actions.can_use(barbarian, "second_wind"), "야만인은 다음 턴에도 숨 고르기 재사용 불가")
	f.turns.end_turn()
	var archer: CombatUnit = f.units[3]
	for use: int in range(2):
		ScriptedDice.start_turn(archer)
		_check(f.actions.use_self(archer, "disengage") and archer.disengage_left == 1 - use
			and archer.bonus_action_left == 0 and archer.action_left == 1
			and archer.movement_left == 6 and f.actions.last_attack == null,
			"풋내기 궁수 물러서며 쏘기는2회이며 공격·이동을 실행하지 않음")
	ScriptedDice.start_turn(archer)
	_check(not archer.disengaged and not f.actions.can_use(archer, "disengage"),
		"궁수는 다음 턴에 면제를 해제하고 소진한2회를 회복하지 않음")


func _test_movement() -> void:
	var f: Fixture = _fixture()
	for action: String in CombatActionRules.USE_COUNTERS:
		_check(CombatActionRules.USE_COUNTERS[action] in f.units[0],
			"동작 횟수 필드가 유닛에 있음: " + action)
	f.units[2].cell = Vector2i(9, 0)
	var actor: CombatUnit = f.units[0]
	_check(not f.actions.can_move(actor, actor.cell), "같은 칸 이동 거부")
	_check(not f.actions.can_move(actor, Vector2i(-1, 4)), "맵 밖 이동 거부")
	_check(not f.actions.can_move(actor, f.units[2].cell), "점유 칸 이동 거부")
	var reachable: Dictionary[Vector2i, int] = f.actions.reachable_cells(actor)
	var costs_match: bool = not reachable.is_empty()
	for cell: Vector2i in reachable:
		costs_match = costs_match and reachable[cell] == f.actions.grid.path_to(actor, cell).size() \
			and reachable[cell] <= actor.movement_left
	_check(costs_match and not reachable.has(actor.cell) and not reachable.has(f.units[2].cell),
		"도달 칸 비용은 최단 경로 길이이고 남은 이동 안")
	var all_listed: bool = true
	for x: int in range(f.actions.grid.map_size.x):
		for y: int in range(f.actions.grid.map_size.y):
			var path: Array[Vector2i] = f.actions.grid.path_to(actor, Vector2i(x, y))
			if not path.is_empty() and path.size() <= actor.movement_left:
				all_listed = all_listed and reachable.has(Vector2i(x, y))
	_check(all_listed, "남은 이동 안의 경로가 있는 칸은 모두 도달 칸")
	_check(CombatGrid.distance(Vector2i(4, 4), Vector2i(5, 5)) == 1 and CombatGrid.distance(Vector2i(4, 4), Vector2i(6, 5)) == 2,
		"짝수 행도 사각 대각선 거리는1이고 거리는 가로 차와 세로 차 중 큰 값")
	_check(CombatGrid.distance(Vector2i(4, 5), Vector2i(5, 6)) == 1
		and f.actions.grid.are_surrounding(Vector2i(4, 5), Vector2i(5, 6))
		and not f.actions.grid.are_bordering(Vector2i(4, 5), Vector2i(5, 6)),
		"홀수 행도 사각 대각선 거리는1이고 주변이지만 인접은 아님")
	_check(f.actions.grid.path_to(actor, Vector2i(5, 5)) == [Vector2i(5, 5)],
		"대각선은 바로1칸 이동")
	_check(f.actions.grid.path_to(actor, Vector2i(4, 6)).size() == 2, "8방향 이동 경로와 비용")
	_check(await f.actions.move_to(actor, Vector2i(4, 6)), "첫 이동 실행")
	_check(actor.cell == Vector2i(4, 6) and actor.movement_left == 1, "이동2 소비와 위치 갱신")
	_check(not f.actions.can_move(actor, Vector2i(0, 0)), "남은 이동을 넘는 경로 거부")
	f.units[1].cell = Vector2i(2, 2)
	_check(f.actions.grid.path_to(actor, Vector2i(2, 2)).is_empty(), "아군 점유 칸도 거부")
	# 전사의 이동력3에서 남은1칸으로 거부 검사를 먼저 하고 나눈 이동을 실행한다.
	actor.is_stunned = true
	_check(not f.actions.can_move(actor, Vector2i(4, 7)), "기절한 유닛 이동 거부")
	actor.is_stunned = false
	f.turns.select_unit(f.units[1])
	_check(not f.actions.can_move(actor, Vector2i(4, 7)), "현재 유닛이 아닌 이동 거부")
	f.turns.select_unit(actor)
	_check(await f.actions.move_to(actor, Vector2i(4, 7)), "이동을 나눠서 실행")
	_check(actor.movement_left == 0 and actor.action_left == 1 and actor.bonus_action_left == 1,
		"나눈 이동은 누적 비용만 쓰며 행동 자원은 유지")


## #840: 이동 한 번의 changed는 시작 1 + 중간 칸 + 끝 1이다. 마지막 칸은 _finish의 알림에 맡긴다.
func _test_move_changed_count() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	f.units[2].cell = Vector2i(9, 0)
	f.units[3].cell = Vector2i(9, 1)
	var changes: Array[int] = [0]
	f.actions.changed.connect(func() -> void: changes[0] += 1)
	var path: Array[Vector2i] = f.actions.grid.path_to(actor, Vector2i(4, 7))
	_check(path.size() == 3, "이동 알림 fixture: 3칸 경로")
	_check(await f.actions.move_to(actor, Vector2i(4, 7)) and actor.cell == Vector2i(4, 7), "3칸 이동 실행")
	_check(changes[0] == path.size() + 1, "N칸 이동의 changed는 N+1번: %d번" % changes[0])
	_check(not f.actions.busy, "이동이 끝난 마지막 알림은 busy가 풀린 상태")
	# 기름 칸을 떠나다 미끄러져 첫 칸도 못 가면 칸 알림이 없다: 시작 1 + 넘어짐 상태 1 + 끝 1이다.
	var slipper: CombatUnit = f.units[1]
	slipper.cell = Vector2i(1, 1)
	f.turns.select_unit(slipper)
	_check(f.actions.create_oil(f.units[0], slipper.cell), "미끌거림 fixture: 기름 장판")
	f.actions.dice = _dice_for([1], [slipper.get_ability_sides(CombatUnit.Ability.FINESSE)])
	changes[0] = 0
	_check(await f.actions.move_to(slipper, Vector2i(1, 3)) and slipper.fallen and slipper.cell == Vector2i(1, 1),
		"미끌거림 실패는 칸을 떠나지 못하고 넘어진다")
	_check(changes[0] == 3, "미끄러져 멈춘 이동은 칸 알림 없이 시작·넘어짐·끝 3번: %d번" % changes[0])


func _test_height_movement() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	actor.cell = Vector2i.ZERO
	f.actions.grid.map_size = Vector2i(3, 1)
	f.actions.grid.heights = {Vector2i(1, 0): 1, Vector2i(2, 0): 3}
	_check(f.actions.can_move(actor, Vector2i(1, 0)), "높이 차1의 주변 바닥으로 걷기 가능")
	_check(await f.actions.move_to(actor, Vector2i(1, 0)), "높이1 오르기 실행")
	_check(actor.cell == Vector2i(1, 0) and actor.movement_left == 2,
		"높이1 오르기는 이동1만 소비")
	_check(f.actions.grid.path_to(actor, Vector2i(2, 0)).is_empty()
		and not f.actions.can_move(actor, Vector2i(2, 0)), "높이 차2는 경로와 도달 칸에서 제외")
	_check(not await f.actions.move_to(actor, Vector2i(2, 0))
		and actor.cell == Vector2i(1, 0) and actor.movement_left == 2,
		"높이 차2 걷기 거부는 위치와 자원을 보존")
	f.actions.grid.heights[Vector2i(2, 0)] = 0
	_check(await f.actions.move_to(actor, Vector2i(2, 0))
		and actor.cell == Vector2i(2, 0) and actor.movement_left == 1,
		"높이1 내려가기도 이동1만 소비")
	_check(actor.action_left == 1 and actor.bonus_action_left == 1,
		"오르내리기는 행동과 보조 행동을 보존")


func _test_jump_cost_and_landing() -> void:
	for scenario: Array in [[0, 0, 2, true, 2, 0], [0, 2, 4, true, 4, 0],
		[0, 2, 3, false, 4, 0], [3, 0, 2, true, 2, 2]]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		var origin: Vector2i = actor.cell
		var destination: Vector2i = origin + Vector2i(0, 2)
		f.units[2].cell = Vector2i(9, 0)
		f.actions.grid.heights = {origin: scenario[0], destination: scenario[1]}
		actor.movement_left = scenario[2]
		var before: int = actor.hit_points
		var expected_cost: int = scenario[4]
		var cells: Dictionary[Vector2i, int] = f.actions.jump_cells(actor)
		_check(cells.has(destination) == scenario[3], "점프 도달 칸은 평면 거리와 상승 비용을 남은 이동과 비교")
		if scenario[3]:
			_check(cells.get(destination, -1) == expected_cost, "점프 미리보기 비용은 거리2와 양수 상승분의 합")
		f.actions.dice = _dice_for([], [])
		_check(await f.actions.jump_to(actor, destination) == scenario[3], "점프 실행도 같은 비용 조건 적용")
		_check(actor.cell == (destination if scenario[3] else origin)
			and actor.movement_left == (scenario[2] - expected_cost if scenario[3] else scenario[2])
			and actor.bonus_action_left == (0 if scenario[3] else 1) and actor.action_left == 1,
			"점프 성공만 이동과 보조 행동 1을 쓰고 행동은 보존")
		_check(actor.hit_points == before - scenario[5] and not f.actions.busy,
			"착지 차3부터 기존 고정 낙하 피해를 주사위 없이 적용하고 잠금 해제")
		_check(not await f.actions.jump_to(actor, origin) and actor.bonus_action_left == (0 if scenario[3] else 1),
			"보조 행동 소진 또는 같은 칸 점프 거부는 자원 보존")
	var denied: Fixture = _fixture()
	var actor: CombatUnit = denied.units[0]
	actor.bonus_action_left = 0
	_check(denied.actions.jump_cells(actor).is_empty() and not denied.actions.can_use(actor, "jump"),
		"보조 행동이 없으면 점프 버튼과 착지 후보 사용 불가")
	actor.bonus_action_left = 1
	_check(denied.actions.can_use(actor, "jump"), "빈 착지 칸과 자원이 있으면 점프 가능")
	actor.is_stunned = true
	_check(denied.actions.jump_cells(actor).is_empty() and not await denied.actions.jump_to(actor, Vector2i(4, 6)),
		"기절한 유닛은 점프 거부")
	_check(CombatActionRules.resource_of("jump") == CombatUnit.TurnResource.BONUS_ACTION
		and CombatActionRules.belongs_to(denied.units[2], "jump"), "점프는 적도 쓸 수 있는 공용 보조 행동")
	var killed: Fixture = _fixture()
	actor = killed.units[0]
	killed.units[2].cell = Vector2i(9, 0)
	killed.actions.grid.heights[actor.cell] = 3
	actor.hit_points = 1
	killed.actions.dice = _dice_for([], [])
	_check(await killed.actions.jump_to(actor, Vector2i(4, 6)) and actor.cell == Vector2i(4, 6)
		and actor.hit_points == 0 and actor.movement_left == 1 and actor.bonus_action_left == 0,
		"착지 낙하 전투 불능은 목적지에서 발생하고 이미 쓴 점프 비용은 복구하지 않음")
	_check(actor not in killed.turns.ordered_units and not actor.visible
		and killed.actions.grid.unit_at(Vector2i(4, 6)) == null, "점프 낙하 전투 불능도 턴·표시·점유 정리")


func _test_jump_opportunity() -> void:
	for scenario: Array in [[false, false], [true, false], [true, true]]:
		var f: Fixture = _fixture()
		_enemy_archer(f)
		var actor: CombatUnit = f.units[3]
		var origin: Vector2i = actor.cell
		var destination: Vector2i = Vector2i(7, 5)
		var asked: Array[String] = []
		if scenario[1]:
			actor.hit_points = 1
		f.actions.reaction_requested.connect(func(kind: String, prompt: String) -> void:
			asked.append(kind)
			_check(prompt.begins_with("전사 → 풋내기 궁수\n명중 "), "점프 기회 공격 확인 창에 누가 누구를 치는지: %s" % prompt)
			_check(actor.cell == origin and actor.movement_left == 6 and actor.bonus_action_left == 1,
				"점프 기회 공격은 출발과 비용 소비 전에 확인")
			_check(f.actions.busy and f.actions.jump_cells(actor).is_empty(), "점프 반응 대기 중 입력 잠금")
			f.actions.resolve_reaction(scenario[0])
		)
		var reactor: CombatUnit = f.units[0]
		f.actions.dice = (_dice_for([12, 1], ScriptedDice.attack_sides(reactor, 1, "opportunity") + ScriptedDice.damage_sides(reactor, "opportunity"))
			if scenario[1] else _dice_for([1], ScriptedDice.attack_sides(reactor, 1, "opportunity")) if scenario[0] else _dice_for([], []))
		_check(await f.actions.jump_to(actor, destination), "기회 공격을 포함한 점프 시도 처리")
		_check(asked == ["opportunity"]
			and (scenario[1] or f.units[0].reaction_left == (0 if scenario[0] else 1)),
			"출발 칸이 주변인 적에게 한 번만 기회 공격")
		_check(actor.cell == (origin if scenario[1] else destination)
			and actor.movement_left == 4 and actor.bonus_action_left == 0,
			"기회 공격 전투 불능은 원점에 남고, 전투 불능이든 생존이든 점프 비용 소비 (#407)")
		_check(not f.actions.busy and f.actions.pending_reactor == null, "점프 반응 종료 후 잠금 해제")
	# 반응자 칸, 착지 칸, 발동 여부: 공중 경로만 주변, 착지에서 처음 들어옴, 출발과 착지가 모두 주변(발동 안 함), 출발만 주변.
	for scenario: Array in [[Vector2i(6, 4), Vector2i(6, 2), false], [Vector2i(6, 3), Vector2i(6, 4), false],
		[Vector2i(5, 5), Vector2i(6, 4), false], [Vector2i(5, 5), Vector2i(5, 3), true]]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		f.units[1].cell = Vector2i.ZERO
		actor.reaction_left = 0
		f.units[2].cell = scenario[0]
		f.units[3].cell = Vector2i(9, 9)
		f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(f.units[2])) if scenario[2] else _dice_for([], [])
		_check(await f.actions.jump_to(actor, scenario[1]) and actor.cell == scenario[1]
			and f.units[2].reaction_left == (0 if scenario[2] else 1),
			"공중 경로나 착지만 주변이거나 착지가 여전히 주변이면 기회 공격이 없고, 주변을 벗어나면 있음: %s" % [scenario])


func _test_height_adjacency() -> void:
	for scenario: Array in [[1, true, CombatChecks.RollMode.DISADVANTAGE],
		[2, false, CombatChecks.RollMode.NORMAL]]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		f.actions.grid.heights[target.cell] = scenario[0]
		_check(f.actions.can_target(actor, target, "attack") == scenario[1]
			and f.actions.grid.attack_preview(actor, target).in_range == scenario[1],
			"근접 공격과 미리보기는 높이 차1까지만 주변")
		actor.kind = CombatUnit.Kind.ARCHER
		_check(f.actions.can_target(actor, target, "attack"),
			"원거리 공격 사거리는 높이 차를 제외한 평면 거리")
		_check(f.actions.grid.attack_preview(actor, target).mode == scenario[2],
			"원거리 주변 적 불리도 높이 차1까지만 적용")
		actor.kind = CombatUnit.Kind.WARRIOR
		if not scenario[1]:
			var hit_points: int = target.hit_points
			f.actions.dice = _dice_for([], [])
			_check(not await f.actions.attack(actor, target)
				and actor.action_left == 1 and target.hit_points == hit_points,
				"높이 차2 근접 공격 거부는 주사위·행동·대상HP를 보존")
	var ranged: Fixture = _fixture()
	var archer: CombatUnit = ranged.units[0]
	var target: CombatUnit = ranged.units[2]
	archer.kind = CombatUnit.Kind.ARCHER
	archer.cell = Vector2i(0, 0)
	target.cell = Vector2i(4, 0)
	ranged.actions.grid.heights = {Vector2i(2, 0): 20, target.cell: 10}
	_check(not ranged.actions.can_target(archer, target, "attack"),
		"더 높은 중간 바닥은 직사 원거리 공격을 막음(#358)")
	ranged.actions.grid.heights = {target.cell: 10}
	_check(ranged.actions.can_target(archer, target, "attack")
		and ranged.actions.grid.attack_preview(archer, target).in_range,
		"중간 장애물이 없으면 높은 대상도 평면 거리4 원거리 공격 허용(#528)")
	target.cell = Vector2i(5, 0)
	_check(not ranged.actions.can_target(archer, target, "attack")
		and not ranged.actions.grid.attack_preview(archer, target).in_range,
		"높이와 무관하게 평면 거리5 원거리 공격 거부")


func _test_high_ground() -> void:
	var f: Fixture = _fixture()
	var archer: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	archer.kind = CombatUnit.Kind.ARCHER
	target.cell = Vector2i(7, 4)
	f.units[3].cell = Vector2i(9, 9)
	for height: int in [1, 2, 3]:
		f.actions.grid.heights[archer.cell] = height
		var preview: CombatChecks.AttackPreview = f.actions.grid.attack_preview(archer, target)
		_check(preview.mode == (CombatChecks.RollMode.NORMAL if height == 1 else CombatChecks.RollMode.ADVANTAGE)
			and preview.reasons.has("고지대") == (height >= 2),
			"고지대 유리는 높이 차2부터 원거리 미리보기에 표시")
	f.actions.grid.heights[archer.cell] = 2
	f.actions.dice = _dice_for([3, 15, 1], ScriptedDice.attack_sides(archer, 2) + ScriptedDice.damage_sides(archer))
	await f.actions.attack(archer, target)
	_check(f.actions.last_attack.mode == CombatChecks.RollMode.ADVANTAGE
		and f.actions.last_attack.rolls == [7, 19] and archer.action_left == 0,
		"실제 고지대 원거리 공격은 두d20중큰값을 쓰고 행동 1 소비")
	f.units[3].cell = Vector2i(4, 5)
	f.actions.grid.heights[f.units[3].cell] = 1
	_check(f.actions.grid.attack_preview(archer, target).mode == CombatChecks.RollMode.NORMAL,
		"고지대 유리와 높이포함 주변 적 불리는 상쇄")
	target.is_stunned = true
	_check(f.actions.grid.attack_preview(archer, target).mode == CombatChecks.RollMode.ADVANTAGE,
		"고지대·기절 유리 두 개가 주변 적 불리 하나보다 많으면 유리")
	archer.kind = CombatUnit.Kind.WARRIOR
	target.is_stunned = false
	target.cell = Vector2i(5, 4)
	_check(f.actions.grid.attack_preview(archer, target).mode == CombatChecks.RollMode.NORMAL
		and not f.actions.grid.attack_preview(archer, target).in_range,
		"근접에는 고지대 유리를 주지 않고 높이 차2 공격도 계속 거부")


func _test_fall_damage() -> void:
	for scenario: Array in [[2, 7], [3, 5], [4, 3]]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		var drop: int = scenario[0]
		f.actions.grid.heights = {actor.cell: drop - 1, target.cell: drop}
		target.is_stunned = true
		target.hit_points = 7
		f.actions.dice = _dice_for([], [])
		_check(f.actions.shove(actor, target) and target.cell == Vector2i(6, 4)
			and target.hit_points == scenario[1] and actor.bonus_action_left == 0,
			"밀치기 낙하 차2무피해·차3최대HP12의15%올림2·차4올림4, 주사위 없음")
		_check(f.hits.size() == (0 if drop == 2 else 1), "실제 낙하 피해만 기존 피해 신호를 보냄")
	var killed: Fixture = _fixture()
	var target: CombatUnit = killed.units[2]
	killed.actions.grid.heights = {killed.units[0].cell: 2, target.cell: 3}
	target.is_stunned = true
	target.hit_points = 1
	killed.actions.dice = _dice_for([], [])
	_check(killed.actions.shove(killed.units[0], target) and target.hit_points == 0,
		"낙하 피해로 HP0이면 전투 불능")
	_check(target not in killed.turns.ordered_units and not target.visible
		and killed.actions.grid.unit_at(Vector2i(6, 4)) == null,
		"낙하 전투 불능은 턴·표시·점유를 기존 방식으로 정리")
	var pulled: Fixture = _fixture()
	var boss: CombatUnit = pulled.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.cell = Vector2i(4, 4)
	ScriptedDice.start_turn(boss)
	pulled.turns.current_unit = boss
	target = pulled.units[0]
	target.cell = Vector2i(7, 4)
	target.hit_points = 7
	pulled.units[3].cell = Vector2i(9, 9)
	pulled.actions.grid.heights[target.cell] = 3
	pulled.actions.dice = _dice_for([1], [20])  # 내성 실패
	_check(pulled.actions.pull(boss, target)
		and target.cell == Vector2i(5, 4) and target.hit_points == 5,
		"끌기 착지에도 같은 최대HP기준 고정 낙하 피해 적용")
	_check(boss.action_left == 0 and boss.pull_cooldown == 2,
		"끌기 내성과 착지 칸 선택 외 낙하 주사위 없이 기존 행동과 대기턴만 소비")


func _test_pit_movement() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	actor.cell = Vector2i.ZERO
	f.actions.grid.map_size = Vector2i(3, 1)
	f.actions.grid.pits = [Vector2i(1, 0)]
	f.actions.dice = _dice_for([], [])
	_check(not f.actions.can_move(actor, Vector2i(1, 0))
		and not f.actions.can_move(actor, Vector2i(2, 0))
		and f.actions.reachable_cells(actor).is_empty(),
		"낭떠러지는 걷기 목적지나 통과 경로가 될 수 없음")
	_check(not await f.actions.move_to(actor, Vector2i(1, 0))
		and actor.cell == Vector2i.ZERO and actor.movement_left == 3,
		"낭떠러지 걷기 거부는 위치·이동력·주사위를 보존")


func _test_pit_spawn() -> void:
	for available: bool in [false, true]:
		var f: Fixture = _fixture()
		var mother: CombatUnit = f.units[2]
		mother.kind = CombatUnit.Kind.MOTHER_SPIDER
		mother.cell = Vector2i.ZERO
		f.units[0].cell = Vector2i(9, 9)
		f.units[1].cell = Vector2i(9, 8)
		f.units[3].cell = Vector2i(8, 8)
		f.actions.grid.map_size = Vector2i(2, 2)
		f.actions.grid.pits = [Vector2i(1, 0)]
		if not available:
			f.actions.grid.pits.append(Vector2i(0, 1))
		f.turns.end_turn()
		f.turns.end_turn()
		f.actions.dice = _dice_for([1], [1]) if available else _dice_for([], [])
		_check(f.actions.can_use(mother, "spawn") == available
			and f.actions.spawn_spiderling(mother) == available,
			"소환 후보에서 낭떠러지를 제외하고 빈 바닥이 없으면 실행 거부")
		if f.units.size() > 4:
			_created.append(f.units.back())
		_check(f.units.size() == (5 if available else 4)
			and mother.action_left == (0 if available else 1),
			"낭떠러지뿐이면 소환·행동·주사위를 보존")
		if available:
			_check(f.units.back().cell == Vector2i(0, 1), "낭떠러지 옆의 유일한 빈 바닥에만 소환")


func _test_pit_forced_movement() -> void:
	for ally: bool in [false, true]:
		for height: int in [0, -2]:
			var f: Fixture = _fixture()
			var actor: CombatUnit = f.units[0]
			var target: CombatUnit = f.units[1 if ally else 2]
			if ally:
				f.units[2].cell = Vector2i(9, 9)
			target.cell = Vector2i(5, 4)
			target.is_stunned = not ally
			f.actions.grid.heights = {actor.cell: height, target.cell: height + 1}
			f.actions.grid.pits = [Vector2i(6, 4)]
			f.actions.dice = _dice_for([], [])
			_check(f.actions.shove(actor, target) and target.hit_points == 0
				and target.cell == Vector2i(6, 4) and actor.bonus_action_left == 0,
				"아군·적 모두 낭떠러지에 밀리면 바닥 높이 비교·낙하 주사위 없이 즉시 전투 불능")
			_check(target not in f.turns.ordered_units and not target.visible
				and f.actions.grid.unit_at(Vector2i(6, 4)) == null,
				"낙사도 턴·점유·표시를 함께 정리")
			_check(f.hits.size() == 1, "낙사도 HP 감소라 타격음을 한 번 재생")
	var pulled: Fixture = _fixture()
	var boss: CombatUnit = pulled.units[2]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	boss.cell = Vector2i(4, 4)
	ScriptedDice.start_turn(boss)
	pulled.turns.current_unit = boss
	var target: CombatUnit = pulled.units[0]
	target.cell = Vector2i(7, 4)
	pulled.units[3].cell = Vector2i(9, 9)
	pulled.actions.grid.heights = {boss.cell: -2, Vector2i(4, 5): -1}
	pulled.actions.grid.pits = [Vector2i(5, 4)]
	pulled.actions.dice = _dice_for([1], [20])
	_check(pulled.actions.grid.pull_cells(boss, target) == [Vector2i(5, 4)]
		and pulled.actions.pull(boss, target) and target.hit_points == 0,
		"끌기도 시전자 옆 낭떠러지의 없는 바닥 높이와 비교하지 않고 즉시 낙사")
	_check(pulled.hits.size() == 1, "끌기 낙사도 타격음을 한 번 재생")
	var last: Fixture = _fixture()
	last.actions.incapacitate(last.units[3])
	last.units[2].is_stunned = true
	last.actions.grid.pits = [Vector2i(6, 4)]
	last.actions.dice = _dice_for([], [])
	_check(last.actions.shove(last.units[0], last.units[2])
		and last.actions.is_over() and last.actions.is_victory(),
		"마지막 적의 낙사는 기존 전투 승리 결과로 연결")


func _test_forced_move_landing_preview() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.is_stunned = true
	_check(f.actions.shove_landing(target, Vector2i(6, 4)).is_empty(), "평지 밀치기 미리보기는 착지 결과를 붙이지 않는다")
	f.actions.grid.pits = [Vector2i(6, 4)]
	f.actions.dice = _dice_for([], [])
	_check(f.actions.shove_landing(target, Vector2i(6, 4)) == "낙사"
		and f.actions.shove(f.units[0], target) and target.hit_points == 0,
		"낭떠러지 옆 밀치기 미리보기는 실제 결과와 같은 낙사를 보인다")
	for burning: bool in [false, true]:
		f = _fixture()
		target = f.units[2]
		target.is_stunned = true
		f.actions.grid.heights = {f.units[0].cell: 3, target.cell: 3}
		if burning:
			f.actions.grid.water_cells = [Vector2i(6, 4)]
			f.actions.apply_status(f.units[0], target, "burn")
		var note: String = f.actions.shove_landing(target, Vector2i(6, 4))
		var before: int = target.hit_points
		f.actions.dice = _dice_for([], [])
		_check(f.actions.shove(f.units[0], target) and before > target.hit_points
			and note == ("물: 화상 해제 · " if burning else "") + "낙하 피해 %d" % (before - target.hit_points)
			and target.get_status_count("burn") == 0,
			"높이 차3 밀치기 미리보기는 실제 낙하 피해와 물의 화상 해제를 보인다")
	f = _fixture()
	target = f.units[2]
	target.cell = Vector2i(4, 6)
	f.actions.grid.pits = [Vector2i(4, 7)]
	var rock: CombatGrid.Prop = f.actions.create_prop(Vector2i(4, 5), "rock")
	var roll: CombatProps.RockRoll = f.actions.preview_rock(f.units[0], rock)
	f.actions.dice = _dice_for([], []).then_seeded()
	_check(f.actions.rock_landing(roll, target) == "낙사"
		and await f.actions.attack_prop(f.units[0], rock) and target.hit_points == 0,
		"바위가 대상을 낭떠러지로 밀면 미리보기에 실제와 같은 낙사를 보인다")
	f = _fixture()
	target = f.units[2]
	target.cell = Vector2i(4, 6)
	f.actions.grid.pits = [Vector2i(4, 8)]
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	roll = f.actions.preview_rock(f.units[0], rock)
	f.actions.dice = _dice_for([], []).then_seeded()
	_check(f.actions.rock_landing(roll, target) == "낙사"
		and await f.actions.attack_prop(f.units[0], rock) and target.hit_points == 0 and target.cell == Vector2i(4, 8),
		"바위의 두 번째 밀기가 낭떠러지로 떨어뜨려도 미리보기에 낙사를 보인다")
	f = _fixture()
	target = f.units[2]
	target.cell = Vector2i(4, 6)
	for cell: Vector2i in [f.units[0].cell, Vector2i(4, 5), target.cell]:
		f.actions.grid.heights[cell] = 3
	rock = f.actions.create_prop(Vector2i(4, 5), "rock")
	roll = f.actions.preview_rock(f.units[0], rock)
	var before: int = target.hit_points
	f.actions.dice = _dice_for([], []).then_seeded()
	_check(await f.actions.attack_prop(f.units[0], rock) and before - 4 > target.hit_points
		and f.actions.rock_landing(roll, target) == "낙하 피해 %d" % (before - 4 - target.hit_points),
		"바위 밀기 미리보기는 충돌 피해와 별도로 실제 낙하 피해를 보인다")


func _test_height_opportunity() -> void:
	for scenario: Array in [[1, 1], [2, 0]]:
		var f: Fixture = _fixture()
		_enemy_archer(f)
		var reactor: CombatUnit = f.units[0]
		var actor: CombatUnit = f.units[3]
		f.actions.grid.heights[reactor.cell] = scenario[0]
		f.actions.dice = _dice_for([], [])
		var prompts: Array[int] = [0]
		f.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
			if kind == "opportunity":
				prompts[0] += 1
			f.actions.resolve_reaction(false)
		)
		_check(await f.actions.move_to(actor, Vector2i(6, 4)), "높이가 다른 적 옆에서 실제 걷기")
		_check(prompts[0] == scenario[1], "기회 공격도 출발 높이 차1까지만 주변")
		_check(actor.cell == Vector2i(6, 4) and actor.movement_left == 5
			and reactor.reaction_left == 1, "기회 공격을 넘기거나 안 물으면 반응을 보존하고 이동1 소비")


func _test_height_shove() -> void:
	for scenario: Array in [[2, false, Vector2i(5, 4), 1],
		[1, true, Vector2i(6, 4), 0], [0, true, Vector2i(6, 4), 0]]:
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		target.is_stunned = true
		f.actions.grid.heights = {actor.cell: 1, target.cell: 1, Vector2i(6, 4): scenario[0]}
		f.actions.dice = _dice_for([], [])
		_check(f.actions.can_target(actor, target, "shove") == scenario[1],
			"밀치기는 대상보다 같은 높이나 낮은 착지 칸만 선택")
		_check(f.actions.shove(actor, target) == scenario[1], "높이를 확인한 밀치기 실제 실행")
		_check(target.cell == scenario[2] and actor.bonus_action_left == scenario[3],
			"밀치기 성공만 이동·보조 행동을 소비하고 거부는 보존")
	var separated: Fixture = _fixture()
	separated.actions.grid.heights[separated.units[2].cell] = 2
	_check(not separated.actions.can_target(separated.units[0], separated.units[2], "shove"),
		"밀치기 대상도 높이 차2이면 주변이 아님")


func _test_height_pull() -> void:
	for available: bool in [true, false]:
		var f: Fixture = _fixture()
		var boss: CombatUnit = f.units[2]
		boss.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
		boss.hit_points = 45
		boss.cell = Vector2i(4, 4)
		ScriptedDice.start_turn(boss)
		f.turns.current_unit = boss
		f.units[0].cell = Vector2i(1, 1)
		var target: CombatUnit = f.units[1]
		target.cell = Vector2i(7, 4)
		f.units[3].cell = Vector2i(9, 9)
		f.actions.grid.heights = {boss.cell: 3, target.cell: 2,
			Vector2i(5, 4): 1, Vector2i(4, 5): 2 if available else 3,
			Vector2i(3, 4): 4, Vector2i(4, 3): 3}
		var expected: Array[Vector2i] = []
		if available:
			expected.append(Vector2i(4, 5))
		_check(f.actions.grid.pull_cells(boss, target) == expected
			and f.actions.can_target(boss, target, "pull") == available,
			"끌기는 보스에 높이 포함 주변이고 대상보다 높지 않은 칸만 선택")
		f.actions.dice = _dice_for([1], [6]) if available else _dice_for([], [])
		_check(f.actions.pull(boss, target) == available, "높이 착지 조건에 따른 실제 만능팔 실행")
		_check(target.cell == (Vector2i(4, 5) if available else Vector2i(7, 4))
			and boss.action_left == (0 if available else 1)
			and boss.pull_cooldown == (2 if available else 0) and target.hit_points == 9,
			"끌기 성공만 행동·재사용 대기를 소비하고 거부는 보존")


func _test_height_spawn() -> void:
	for available: bool in [true, false]:
		var f: Fixture = _fixture()
		var mother: CombatUnit = f.units[2]
		mother.kind = CombatUnit.Kind.MOTHER_SPIDER
		mother.cell = Vector2i.ZERO
		f.units[0].cell = Vector2i(9, 9)
		f.units[1].cell = Vector2i(9, 8)
		f.units[3].cell = Vector2i(8, 8)
		f.actions.grid.map_size = Vector2i(2, 2)
		f.actions.grid.heights = {Vector2i(1, 0): 2, Vector2i(0, 1): 1 if available else 2}
		f.turns.end_turn()
		f.turns.end_turn()
		f.actions.dice = _dice_for([1], [1]) if available else _dice_for([], [])
		_check(f.actions.can_use(mother, "spawn") == available,
			"엄마 높이 차1의 빈 인접 바닥이 있을 때만 새끼 낳기 가능")
		_check(f.actions.spawn_spiderling(mother) == available, "높이 인접 조건에 따른 실제 새끼 낳기")
		if f.units.size() > 4:
			_created.append(f.units.back())
		_check(f.units.size() == (5 if available else 4)
			and mother.action_left == (0 if available else 1),
			"출생 칸이 없으면 생성과 행동 소비를 모두 거부")
		if available:
			_check(f.units.back().cell == Vector2i(0, 1) and f.turns.is_turn_finished(f.units.back()),
				"높이1 인접 칸에서 태어난 새끼는 생성 라운드에 대기")


func _test_ally_shove() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[1]
	target.cell = Vector2i(5, 4)
	f.units[2].cell = Vector2i(9, 0)
	f.actions.grid.heights = {actor.cell: 1, target.cell: 1}
	f.actions.dice = _dice_for([], [])
	_check(f.actions.can_target(actor, target, "shove"), "주변 아군도 밀치기 대상으로 선택 가능")
	_check(f.actions.shove(actor, target), "기절하지 않은 아군을 판정 없이 밀치기")
	_check(target.cell == Vector2i(6, 4) and actor.bonus_action_left == 0
		and actor.action_left == 1 and target.hit_points == 9 and target.movement_left == 4
		and target.bonus_action_left == 1 and target.reaction_left == 1,
		"아군 밀치기는 밀친 유닛의 보조 행동만 쓰고 대상 자원을 보존")


func _test_grid_queries() -> void:
	var f: Fixture = _fixture()
	var grid: CombatGrid = f.actions.grid
	grid.map_size = Vector2i(3, 3)
	var actor: CombatUnit = f.units[0]
	actor.cell = Vector2i.ZERO
	f.units[1].cell = Vector2i(0, 2)
	f.units[2].cell = Vector2i(2, 2)
	f.units[3].cell = Vector2i(2, 0)
	# (0, 0)에서 (2, 1)로 가는 2칸 경로는 (1, 0)을 지나거나 대각선 (1, 1)을 지난다. 상하좌우를 먼저 훑어 (1, 0)이 앞선다.
	var destination: Vector2i = Vector2i(2, 1)
	var first_path: Array[Vector2i] = [Vector2i(1, 0), destination]
	_check(grid.path_to(actor, destination) == first_path, "동률 경로는 상하좌우 먼저, 대각선 뒤의 이웃 순서를 따름")
	var blocker: CombatUnit = CombatUnit.new()
	blocker.cell = Vector2i(1, 0)
	_created.append(blocker)
	f.units.append(blocker)
	_check(grid.unit_at(blocker.cell) == blocker, "초기화 뒤 추가한 유닛도 같은 전투판에서 조회")
	var detour: Array[Vector2i] = [Vector2i(1, 1), destination]
	_check(grid.path_to(actor, destination) == detour
		and grid.reachable_cells(actor)[destination] == 2, "실시간 점유 변경을 경로·도달 비용에 함께 반영")
	blocker.hit_points = 0
	_check(grid.path_to(actor, destination) == first_path, "전투 불능은 점유 캐시 갱신 없이 경로에 반영")
	f.units.erase(blocker)
	var replacement: Array[CombatUnit] = [actor]
	f.actions.initialize(replacement, f.turns)
	_check(grid.unit_at(f.units[2].cell) == null and is_same(f.actions.units, replacement),
		"스테이지 교체는 새 유닛 배열 하나를 실행·전투판이 공유")
	actor.movement_left = 0
	_check(grid.reachable_cells(actor).is_empty() and not f.actions.can_move(actor, destination),
		"이동력이 없으면 도달 칸과 실행 모두 거부")
	_check(grid.path_to(null, destination).is_empty() and grid.reachable_cells(null).is_empty(),
		"유닛 없는 공간 질의는 빈 결과")


func _test_square_rules() -> void:
	# 행의 홀짝과 관계없이 주변 8칸과 그 방향의 다음 칸을 직접 정한다.
	var adjacent_rows: Array[Array] = [
		[Vector2i(5, 4), Vector2i(4, 5), Vector2i(3, 4), Vector2i(4, 3),
			Vector2i(5, 5), Vector2i(3, 5), Vector2i(3, 3), Vector2i(5, 3)],
		[Vector2i(5, 5), Vector2i(4, 6), Vector2i(3, 5), Vector2i(4, 4),
			Vector2i(5, 6), Vector2i(3, 6), Vector2i(3, 4), Vector2i(5, 4)]
	]
	var pushed_rows: Array[Array] = [
		[Vector2i(6, 4), Vector2i(4, 6), Vector2i(2, 4), Vector2i(4, 2),
			Vector2i(6, 6), Vector2i(2, 6), Vector2i(2, 2), Vector2i(6, 2)],
		[Vector2i(6, 5), Vector2i(4, 7), Vector2i(2, 5), Vector2i(4, 3),
			Vector2i(6, 7), Vector2i(2, 7), Vector2i(2, 3), Vector2i(6, 3)]
	]
	for row: int in range(2):
		var f: Fixture = _fixture()
		var actor: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		actor.cell = Vector2i(4, 4 + row)
		f.units[1].cell = Vector2i(0, 9)
		f.units[3].cell = Vector2i(9, 9)
		for index: int in range(8):
			var neighbor: Vector2i = adjacent_rows[row][index]
			var pushed: Vector2i = pushed_rows[row][index]
			target.cell = Vector2i(9, 0)
			_check(f.actions.grid.path_to(actor, neighbor).size() == 1,
				"두 행의8방향 이웃은 이동 비용1")
			target.cell = neighbor
			_check(f.actions.can_target(actor, target, "attack"), "8방향 근접 공격 가능")
			actor.kind = CombatUnit.Kind.ARCHER
			_check(f.actions.grid.attack_preview(actor, target).mode == CombatChecks.RollMode.DISADVANTAGE,
				"8방향 적은 원거리 불리")
			actor.kind = CombatUnit.Kind.WARRIOR
			_check(f.actions.grid.push_destination(actor.cell, target.cell) == pushed, "행이 바뀌어도 같은 사각 방향으로 밀치기")
			f.units[3].cell = pushed
			_check(not f.actions.can_target(actor, target, "shove"), "밀려날 칸 점유 시 선택 불가")
			f.units[3].cell = Vector2i(9, 9)
			target.is_stunned = true
			actor.bonus_action_left = 1
			_check(f.actions.shove(actor, target) and target.cell == pushed, "8방향 밀치기 실제 위치 일치")
			actor.bonus_action_left = 1
			target.is_stunned = false
			var opportunity: Fixture = _fixture()
			_enemy_archer(opportunity)
			opportunity.units[0].cell = actor.cell
			opportunity.units[1].cell = Vector2i(0, 9)
			opportunity.units[2].cell = Vector2i(9, 0)
			opportunity.units[3].cell = neighbor
			var prompts: Array[int] = [0]
			opportunity.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
				if kind == "opportunity":
					prompts[0] += 1
				opportunity.actions.resolve_reaction(false)
			)
			await opportunity.actions.move_to(opportunity.units[3], pushed)
			_check(prompts[0] == 1, "8방향 주변 칸에서 떠나면 기회 공격")
	var edge: Fixture = _fixture()
	edge.units[0].cell = Vector2i(0, 1)
	edge.units[2].cell = Vector2i(0, 0)
	_check(not edge.actions.can_target(edge.units[0], edge.units[2], "shove"), "밀려날 칸이 맵 밖이면 선택 불가")
	var ranged: Fixture = _fixture()
	ranged.units[0].kind = CombatUnit.Kind.ARCHER
	ScriptedDice.start_turn(ranged.units[0])
	ranged.units[0].cell = Vector2i(0, 0)
	ranged.units[2].cell = Vector2i(4, 4)
	_check(ranged.actions.can_target(ranged.units[0], ranged.units[2], "attack"), "대각선 평면 거리4 공격 가능(#528)")
	ranged.units[2].cell = Vector2i(5, 4)
	_check(not ranged.actions.can_target(ranged.units[0], ranged.units[2], "attack"), "평면 거리5 공격 불가")
	# 이동력 경계는 빈 칸 (0, 4)·(0, 5)로 본다.
	_check(ranged.actions.grid.path_to(ranged.units[0], Vector2i(0, 4)).size() == 4
		and ranged.actions.can_move(ranged.units[0], Vector2i(0, 4))
		and ranged.actions.grid.path_to(ranged.units[0], Vector2i(0, 5)).size() == 5
		and not ranged.actions.can_move(ranged.units[0], Vector2i(0, 5)), "이동력4 경계도 사각 최단 경로 기준")


func _test_attacks() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(actor))
	_check(await f.actions.attack(actor, target), "빗나간 공격도 실행 성공")
	_check(actor.action_left == 0 and target.hit_points == 12 and f.actions.last_damage == 0
		and f.actions.last_attack.face == CombatChecks.Face.ABSOLUTE_FAILURE,
		"절대실패면은 빗나가고 행동을 소비하며 피해 없음")
	_check(f.logs.any(func(line: String) -> bool: return "빗나감(절대실패) · 힘 d20 × (필요 AC 4)" in line),
		"절대실패 빗나감은 로그에 절대실패로 표시")
	_check(f.hits.is_empty(), "빗나감은 타격음을 요청하지 않음")
	_check(not await f.actions.attack(actor, target), "행동 없는 재공격 거부")
	actor.action_left = 1
	actor.absolute_faces[CombatUnit.Ability.STRENGTH] = 3
	f.actions.dice = _dice_for([20, 1, 2],
		ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor) + ScriptedDice.damage_sides(actor))
	_check(await f.actions.attack(actor, target), "최댓값 공격")
	_check(f.actions.last_damage_rolls == [6, 6] and f.actions.last_attack.rolls == [24]
		and f.actions.last_attack.face == CombatChecks.Face.ABSOLUTE_SUCCESS,
		"기본 공격의 절대성공은 피해 능력치 주사위를 두 번 굴림(#1224)")
	_check(f.logs.any(func(line: String) -> bool: return "명중(절대성공) · 힘 d20 24 + 0 = 24 (필요 AC 4)" in line)
		and not f.logs.any(func(line: String) -> bool: return "치명타" in line),
		"절대성공 명중은 로그에 절대성공으로 표시하고 치명타 문구 없음")
	var total: int = 0
	for rolled: int in f.actions.last_damage_rolls:
		total += rolled
	_check(f.actions.last_damage == total, "전사는 기본 피해 가산이 없어 최댓값에서도 피해 주사위만 더함")
	_check(target.hit_points == maxi(0, 12 - total), "피해와 HP0 하한")
	_check(f.hits.size() == 1, "최댓값 명중 타격음은 한 번")
	var killed: Fixture = _fixture()
	killed.units[2].hit_points = 1
	killed.actions.dice = _dice_for([11, 1], ScriptedDice.attack_sides(killed.units[0]) + ScriptedDice.damage_sides(killed.units[0]))
	await killed.actions.attack(killed.units[0], killed.units[2])
	_check(killed.units[2].hit_points == 0 and killed.units[2] not in killed.turns.ordered_units,
		"HP0은 즉시 전투 불능과 턴 순서 제거")
	_check(not killed.units[2].visible, "전투 불능 대상은 숨김")
	_check(not await killed.actions.attack(killed.units[0], killed.units[2]), "전투 불능 대상 재공격 거부")
	_check(killed.hits.size() == 1, "전투 불능 타격도 한 번 재생하고 거부한 공격은 무음")
	f.actions.resolution.damage(target, 0)
	_check(f.hits.size() == 1, "HP가 줄지 않으면 타격음을 요청하지 않음")
	var healed: Array = []
	f.actions.healed.connect(func(unit: CombatUnit, amount: int) -> void: healed.append([unit, amount]))
	f.actions.feedback.connect(func(unit: CombatUnit, text: String) -> void: healed.append([unit, text]))
	actor.hit_points -= 1
	f.actions.resolution.heal(actor, 1, "회복 검사")
	_check(f.hits.size() == 1, "회복은 타격음을 요청하지 않음")
	_check(healed == [[actor, 1]], "회복은 일반 팝업 없이 실제 회복량만 보냄: %s" % str(healed))


func _test_archer_balance() -> void:
	for actor_index: int in [1, 3]:
		for maximum: bool in [false, true]:
			var f: Fixture = _fixture()
			var actor: CombatUnit = f.units[actor_index]
			var target: CombatUnit = f.units[3 if actor_index == 1 else 1]
			if actor_index == 1:
				f.units[2].cell = Vector2i(5, 6)
				f.turns.select_unit(actor)
			else:
				_enemy_archer(f)
				actor.cell = Vector2i(7, 4)
				f.units[0].cell = Vector2i(9, 9)
				target.cell = Vector2i(3, 4)
			var attack_sides: int = 20 if actor.is_ally else 10
			# 눈 10은 아군 궁수 AC 10과 풋내기 궁수 AC 6 모두에 명중하는 최소 공통값이다. d20은 면 6, d10은 면 8이다.
			var attack_roll: int = attack_sides if maximum else (6 if actor.is_ally else 8)
			if not maximum:
				var max_hit_points: int = 9 if actor.is_ally else 14
				_check(actor.hit_points == max_hit_points and actor.get_max_hit_points() == max_hit_points,
					"아군 궁수의 시작·최대 HP는9, 적 궁수는14")
				_check(actor.get_ability_sides(actor.get_attack_ability()) == attack_sides
					and actor.get_attack_bonus() == 0,
					"아군 솜씨d20·풋내기 민첩d10은 피해 고정값과 별개")
			# 피해 주사위의 면 2: d20은 눈 6, d10은 눈 4다.
			var damage_roll: int = 6 if actor.is_ally else 4
			if actor.is_ally and maximum:
				actor.weapon = {"kind": "weapon", "stats": {"finesse_modifier": 2}}
				damage_roll = 6 + 2  # 눈 + 장비 솜씨 가감
			var logs: Array[String] = []
			f.actions.logged.connect(func(line: String) -> void: logs.append(line))
			# 적 궁수가 아군 궁수를 맞히면 반사신경 확인 창이 뜬다(#500). 이 검사는 피해식을 보므로 넘긴다.
			f.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void: f.actions.resolve_reaction(false))
			f.actions.dice = _dice_for([attack_roll, 2], ScriptedDice.attack_sides(actor) + ScriptedDice.damage_sides(actor))
			_check(await f.actions.attack(actor, target), "양쪽 궁수 기본 공격 실행")
			_check(f.hits.size() == 1, "아군·적 궁수 공격도 타격음 한 번")
			# 아군 궁수는 기본 피해 보정 0(#528), 풋내기 궁수는 +1 그대로다.
			var bonus: int = 0 if actor.is_ally else 1
			var total: int = damage_roll + bonus
			_check(f.actions.last_damage_rolls == [damage_roll] and f.actions.last_damage == total
				and target.hit_points == maxi(0, (14 if actor.is_ally else 9) - total),
				"궁수 피해는 장비 가감을 반영한 굴림값에 피해 보정을 한 번만 더함(아군 0, 풋내기 +1)")
			_check("에게 피해 %d (%s %d + %d) · 남은 HP %d" % [total,
				CombatResolution.rolled_die_text(actor, actor.get_attack_ability()), damage_roll, bonus, target.hit_points] in "\n".join(logs),
				"궁수 피해 로그도 고정값과 실제 HP를 표시")


func _test_self_actions() -> void:
	var f: Fixture = _fixture()
	var warrior: CombatUnit = f.units[0]
	warrior.hit_points = 1
	_check(not CombatActionRules.belongs_to(warrior, "second_wind") and not f.actions.can_use(warrior, "second_wind"),
		"아군 전사는 숨 고르기를 쓰지 않음")
	f.actions.dice = _dice_for([4], [12])
	_check(f.actions.use_self(warrior, "holy_veil"), "성스러운 장막 사용")
	_check(warrior.shield_points == 7 and warrior.shield_turns == 3 and warrior.hit_points == 1
		and warrior.bonus_action_left == 0 and warrior.action_left == 1,
		"건강 d12 굴림만큼 3턴 방어막을 얻고 보조 행동만 소비")
	ScriptedDice.start_turn(warrior)
	f.actions.dice = _dice_for([4], [8])
	_check(f.actions.use_self(warrior, "battle_cry"), "전투의 함성 사용")
	_check(warrior.action_left == 0 and warrior.bonus_action_left == 1 and warrior.battle_cry_left == 0
		and warrior.battle_cry_bonus == 5 and f.units[1].battle_cry_bonus == 5 and f.units[2].battle_cry_bonus == 0,
		"전투의 함성은 행동 1을 쓰고 모든 아군 명중굴림에 의지 d8 굴림값 5를 더한다(장비 의지 가감 0)")
	ScriptedDice.start_turn(warrior)
	_check(warrior.battle_cry_left == 0 and not f.actions.can_use(warrior, "battle_cry"),
		"자기 턴은 전투마다 횟수를 회복하지 않음")
	ScriptedDice.start_turn(warrior)
	warrior.armor = {"stats": {"max_hit_points": 20, "health_modifier": 3}}
	warrior.hit_points = 1
	warrior.potions.assign(["healing_potion"])
	# 회복량은 굴리지 않고 건강 주사위의 면 수 + 2다. 장비의 건강 가감은 더하지 않는다(#1229).
	f.actions.dice = _dice_for([], [])
	var healed: int = warrior.get_ability_sides(CombatUnit.Ability.HEALTH) + 2
	_check(healed == 14 and f.actions.use_self(warrior, "potion"), "물약 사용")
	_check(warrior.hit_points == 1 + healed and warrior.potions.size() == 0, "보유 물약 소비와 건강 d12 + 2 회복")
	ScriptedDice.start_turn(warrior)
	_check(not f.actions.use_self(warrior, "potion"), "물약 횟수 회복 없음")
	# #575: 기름병은 회복 물약의 개수에 들지 않고, 회복은 회복 물약 칸 하나만 비운다.
	warrior.hit_points = 1
	warrior.potions.assign(["oil_bottle"])
	_check(not f.actions.can_use(warrior, "potion") and f.actions.unavailable_reason(warrior, "potion") == tr("보유 물약 없음")
		and not f.actions.use_self(warrior, "potion") and warrior.potions == ["oil_bottle"], "기름병만 있으면 회복 물약을 쓸 수 없다")
	# 적의 동작이 끝나도 아군은 쓸 수 없으니, 바쁜 동안에도 턴이 먼저다.
	f.actions.busy = true
	_check(f.actions.unavailable_reason(warrior, "attack") == tr("지금 동작이 끝날 때까지 쓸 수 없음")
		and f.actions.unavailable_reason(f.units[1], "attack") == tr("이 캐릭터의 턴에만 쓸 수 있음"),
		"내 동작 중에만 곧 쓸 수 있다고 알린다")
	f.actions.busy = false
	warrior.potions.assign(["oil_bottle", "healing_potion", "healing_potion"])
	_check(f.actions.use_self(warrior, "potion") and warrior.hit_points == 1 + healed
		and warrior.potions == ["oil_bottle", "healing_potion"], "회복 물약 사용은 회복 물약 한 칸만 비움")
	warrior.potions.clear()
	f.turns.select_unit(f.units[1])
	var archer: CombatUnit = f.units[1]
	_check(not f.actions.use_self(archer, "disengage") and archer.bonus_action_left == 1,
		"아군 궁수는 물러서며 쏘기를 쓰지 않음(#528)")
	# 물러서며 쏘기는 풋내기 궁수의 스킬로 남는다.
	var novice: Fixture = _fixture()
	_enemy_archer(novice)
	var enemy_archer: CombatUnit = novice.units[3]
	_check(novice.actions.use_self(enemy_archer, "disengage"), "풋내기 궁수의 물러서며 쏘기 사용")
	_check(enemy_archer.disengaged and enemy_archer.disengage_left == 1 and enemy_archer.bonus_action_left == 0,
		"이번 턴 기회 공격 제외와 횟수 소비")
	ScriptedDice.start_turn(enemy_archer)
	_check(not enemy_archer.disengaged and enemy_archer.disengage_left == 1, "다음 턴 면제만 해제")
	archer.is_stunned = true
	archer.hit_points = 1
	_check(not f.actions.use_self(archer, "potion"), "기절 중 보조 행동 거부")


func _test_shove() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	actor.kind = CombatUnit.Kind.ARCHER
	# 힘 d10의 가장 낮은 눈이 4라 힘 가감 +1로 DC를 5로 올려 실패(4)와 성공(5)의 경계를 본다.
	actor.armor = {"kind": "armor", "stats": {"strength_modifier": 1}}
	_check(CombatActionRules.save_dc(actor, "shove") == 5 and target.get_ability_sides(CombatUnit.Ability.STRENGTH) == 10,
		"밀치기 DC = 시전자 힘 d6 표준값 4 + 장비 힘 가감 1 + 명중 가산 0, 대상은 힘 d10으로 내성")
	f.actions.dice = _dice_for([2], [10])
	_check(f.actions.shove(actor, target), "밀치기 실행")
	_check(target.cell == Vector2i(6, 4) and actor.bonus_action_left == 0, "대상이 내성에 실패하면 1칸 이동과 자원 소비")
	_check(f.logs.has("아군 궁수 밀치기: 풋내기 야만인 · 내성 5 이상")
		and f.logs.has("풋내기 야만인 힘 내성굴림: 실패 · 힘 d10 4 + 0 = 4 (5 이상 필요)") and f.logs.has("밀치기: 성공"),
		"밀치기 로그는 DC와 대상의 내성굴림 하나만 보임: " + str(f.logs))
	_check(target.reaction_left == 1, "강제 이동은 기회 공격 없음")
	actor.bonus_action_left = 1
	target.cell = Vector2i(5, 4)
	f.units[3].cell = Vector2i(6, 4)
	_check(not f.actions.shove(actor, target) and actor.bonus_action_left == 1, "막힌 밀림 칸은 선택·소비 거부")
	f.units[3].cell = Vector2i(7, 4)
	f.actions.dice = _dice_for([3], [10])
	f.actions.shove(actor, target)
	_check(target.cell == Vector2i(5, 4), "내성이 DC와 같으면 성공해 밀리지 않음")
	actor.bonus_action_left = 1
	target.is_stunned = true
	f.actions.shove(actor, target)
	_check(target.cell == Vector2i(6, 4), "기절 대상은 내성 없이 자동 실패해 밀림")
	actor.cell = Vector2i(8, 4)
	target.cell = Vector2i(9, 4)
	actor.bonus_action_left = 1
	_check(not f.actions.can_target(actor, target, "shove"), "맵 밖으로 밀어내기 거부")


func _test_stun_landing_incapacitation() -> void:
	for pit: bool in [false, true]:
		var f: Fixture = _fixture()
		var source: CombatUnit = f.units[1]
		var target: CombatUnit = f.units[2]
		f.turns.select_unit(source)
		target.reaction_left = 0
		f.actions.apply_status(source, target, "stun")
		if pit:
			f.actions.grid.pits.append(Vector2i(2, 4))
			f.turns.select_unit(f.units[0])
			_check(f.actions.shove(f.units[0], source), "아군 시전자를 낭떠러지로 밀치기")
		else:
			f.actions.grid.heights[source.cell] = 9
			_check(await f.actions.jump_to(source, Vector2i(3, 5)), "기절을 건 뒤 치명적인 낙하 점프")
		_check(source.hit_points == 0 and not source.visible and target.is_stunned
			and not f.actions.save_state().clock_slots.is_empty(),
			"시전자의 실제 착지 전투 불능 뒤에도 기절을 시계 슬롯으로 유지: " + str(pit))
		f.turns.end_turn()
		_check(target.is_stunned and f.turns.is_turn_finished(target) and f.turns.current_unit == f.units[3],
			"시전자 탈락 라운드에서 기절 대상은 차례를 건너뜀: " + str(pit))
		f.turns.end_turn()
		f.turns.end_turn()
		_check(not target.is_stunned and f.turns.current_unit == target
			and f.actions.save_state().clock_slots.is_empty(),
			"시계 슬롯이 시전자 자리에 닿으면 기절이 풀려 대상이 차례를 진행: " + str(pit))


func _test_finished_stun_removal() -> void:
	var f: Fixture = _fixture()
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(source)
	target.reaction_left = 0
	f.actions.apply_status(source, target, "stun")
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.is_turn_finished(target) and f.turns.current_unit == f.units[3],
		"시전자 탈락 전 이미 기절 대상의 차례를 건너뜀")
	f.actions.incapacitate(source)
	_check(target.is_stunned and f.turns.is_turn_finished(target)
		and f.turns.current_unit == f.units[3], "시전자 탈락 뒤에도 시계 슬롯 자리 전까지 기절 유지")
	f.turns.end_turn()
	f.turns.end_turn()
	_check(not target.is_stunned and f.turns.current_unit == target
		and f.actions.save_state().clock_slots.is_empty(), "기준 유닛인 대상의 다음 라운드 시작에 시계 슬롯이 기절을 해제")


func _test_stun_reapplication() -> void:
	var f: Fixture = _fixture()
	var first: CombatUnit = f.units[1]
	var latest: CombatUnit = f.units[0]
	var target: CombatUnit = f.units[2]
	latest.kind = CombatUnit.Kind.ARCHER
	latest.cell = Vector2i(2, 4)
	f.turns.select_unit(first)
	target.reaction_left = 0
	_check(f.actions.apply_status(first, target, "stun") and target.is_stunned and target.hit_points > 0,
		"첫 시전자의 기절")
	f.turns.select_unit(latest)
	_check(f.actions.apply_status(latest, target, "stun") and target.is_stunned and target.stun_source == latest,
		"기절 대상 재적용은 중첩 없이 최신 시전자로 갱신")
	f.actions.incapacitate(first)
	_check(target.is_stunned, "이전 시전자 전투 불능은 갱신된 기절을 해제하지 않음")
	f.turns.end_turn()
	_check(target.is_stunned and f.turns.is_turn_finished(target),
		"갱신된 기절도 대상 차례 종료로 풀리지 않음")
	f.turns.end_turn()
	_check(not target.is_stunned and f.turns.current_unit == latest,
		"최신 시전자의 다음 실제 턴 시작에 갱신된 기절 해제")


## 상태 이상 표시 신호(#635): 상태가 걸릴 때 status_applied, 화상·독 틱에서 status_ticked, 기름 점화에서 oil_ignited.
func _test_status_signals() -> void:
	var f: Fixture = _fixture()
	var applied: Array = []
	var ticked: Array = []
	var ignited: Array = []
	f.actions.status_applied.connect(func(target: CombatUnit, kind: String) -> void: applied.append([target, kind]))
	f.actions.status_ticked.connect(func(unit: CombatUnit, kind: String, amount: int) -> void: ticked.append([unit, kind, amount]))
	f.actions.oil_ignited.connect(func(cells: Array[Vector2i]) -> void: ignited.append(cells))
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[2]
	_check(f.actions.apply_status(source, target, "stun") and applied == [[target, "stun"]], "기절 부여는 status_applied(stun) 한 번")
	applied.clear()
	_check(f.actions.apply_status(source, target, "burn") and applied == [[target, "burn"]], "화상 부여는 status_applied(burn) 한 번")
	applied.clear()
	_check(f.actions.apply_status(source, target, "poison") and applied == [[target, "poison"]], "독 부여는 status_applied(poison) 한 번")
	applied.clear()
	var boss: CombatUnit = f.units[3]
	boss.kind = CombatUnit.Kind.SCRAP_ROBOT_3000
	_check(boss.is_boss() and not f.actions.apply_status(source, boss, "stun") and applied.is_empty(), "보스 기절 거부에서는 신호가 없다")
	var dry: CombatUnit = f.units[0]
	f.actions.apply_status(source, dry, "burn")
	f.actions.apply_status(source, dry, "burn")
	f.actions.apply_status(source, dry, "burn")
	applied.clear()
	_check(f.actions.apply_status(source, dry, "burn") and applied == [[dry, "burn"]] and dry.burn_stacks == 3,
		"상한에서도 화상 부여는 시계를 갱신하고 status_applied(burn)를 알린다")
	# 틱: 대상 실제 턴 시작에 화상 d4(3)와 독(건강 d4의 눈 3은 실패) 고정 1.
	f.actions.dice = _dice_for([3, 4], [4, 4])
	var hits_before: int = f.hits.size()
	f.turns.end_turn()
	f.turns.end_turn()
	var burn_ticks: Array = ticked.filter(func(entry: Array) -> bool: return entry[0] == target and entry[1] == "burn")
	var poison_ticks: Array = ticked.filter(func(entry: Array) -> bool: return entry[0] == target and entry[1] == "poison")
	_check(burn_ticks == [[target, "burn", 3]] and poison_ticks == [[target, "poison", 1]],
		"턴 시작 틱은 대상·종류·피해량으로 알린다: %s" % [ticked])
	_check(f.hits.size() - hits_before >= 2, "틱의 hit_landed는 그대로 나온다")
	# 독 내성 성공으로 지워진 독은 틱이 없다.
	var g: Fixture = _fixture()
	var g_ticks: Array = []
	g.actions.status_ticked.connect(func(unit: CombatUnit, kind: String, amount: int) -> void: g_ticks.append([unit, kind, amount]))
	g.actions.apply_status(g.units[1], g.units[2], "poison")
	# 건강 d4의 가장 높은 눈이 3이라 건강 가감 +1로 DC 4에 닿게 한다.
	g.units[2].armor = {"kind": "armor", "stats": {"health_modifier": 1}}
	g.actions.dice = _dice_for([4], [4])
	g.turns.end_turn()
	g.turns.end_turn()
	_check(g.units[2].get_status_count("poison") == 0 and g_ticks.is_empty(), "독 내성에 성공하면 틱 신호가 없다")
	# 독안개 내성 실패로 걸린 독도 알린다.
	var fog: Fixture = _fixture()
	var fog_applied: Array = []
	fog.actions.status_applied.connect(func(unit: CombatUnit, kind: String) -> void: fog_applied.append([unit, kind]))
	var walker: CombatUnit = fog.units[0]
	fog.actions.grounds.add(fog.units[3], walker.cell, "fog", 6)
	fog.actions.dice = _dice_for([1], [walker.get_ability_sides(CombatUnit.Ability.HEALTH)])
	fog.actions.grounds.apply_fog(walker, true)
	_check(walker.get_status_count("poison") == 1 and fog_applied == [[walker, "poison"]], "독안개 내성 실패는 status_applied(poison) 한 번")
	# 넘어짐: 기름 칸에서 솜씨 내성 실패.
	var h: Fixture = _fixture()
	var h_applied: Array = []
	h.actions.status_applied.connect(func(unit: CombatUnit, kind: String) -> void: h_applied.append([unit, kind]))
	var slipper: CombatUnit = h.units[0]
	_check(h.actions.create_oil(h.units[1], slipper.cell), "기름 장판을 깐다")
	h.actions.dice = _dice_for([1], [slipper.get_ability_sides(CombatUnit.Ability.FINESSE)])
	h.actions.grounds.apply_to_unit(slipper, true)
	_check(slipper.fallen and h_applied == [[slipper, "fallen"]], "미끌거림 실패는 status_applied(fallen) 한 번: %s" % [h_applied])
	# 점화: 이어진 기름 칸 목록으로 한 번. 기름이 없으면 없다.
	var i: Fixture = _fixture()
	var i_ignited: Array = []
	i.actions.oil_ignited.connect(func(cells: Array[Vector2i]) -> void: i_ignited.append(cells))
	_check(not i.actions.ignite(Vector2i(4, 4), i.units[1]) and i_ignited.is_empty(), "기름이 없는 칸의 점화는 신호가 없다")
	i.actions.create_oil(i.units[1], Vector2i(7, 7))
	var laid: Array[Vector2i] = i.actions.oil_sites(Vector2i(7, 7))
	_check(i.actions.ignite(laid[0], i.units[1]) and i_ignited.size() == 1 and i_ignited[0].size() == laid.size()
		and laid.all(func(cell: Vector2i) -> bool: return cell in i_ignited[0]), "점화는 이어진 기름 칸 전체로 oil_ignited 한 번")


func _test_burn_turn_start() -> void:
	var f: Fixture = _fixture()
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[2]
	_check(f.actions.apply_status(source, target, "burn"), "살아 있는 전투 유닛에게 화상 부여")
	_check(target.hit_points == 12, "화상 부여 순간에는 피해 없음")
	f.actions.dice = _dice_for([3], [4])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == target and target.hit_points == 9,
		"대상 실제 턴 시작에 화상1중첩은 d4 피해 한 번")
	f.turns.select_unit(f.units[3])
	f.turns.select_unit(target)
	_check(target.hit_points == 9, "묶음 재선택은 화상 틱을 반복하지 않음")


## 화상 시계(#1225): 누가 붙였든 걸린 유닛의 턴 시작마다 한 번 타고, 세 번 탄 뒤 모든 중첩이 함께 꺼진다.
func _test_burn_clock() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.hit_points = 40
	f.turns.select_unit(f.units[1])
	f.actions.apply_status(f.units[1], target, "burn")
	f.actions.apply_status(f.units[0], target, "burn")
	_check(target.burn_stacks == 2 and target.burn_turns == 3, "붙인 유닛이 달라도 한 시계 3턴")
	f.actions.incapacitate(f.units[1])
	f.actions.dice = _dice_for([1, 2, 3, 4, 1, 2], [4, 4, 4, 4, 4, 4])
	for expected: Array in [[37, 2], [30, 1], [27, 0]]:
		_next_turn_of(f, target)
		_check(target.hit_points == expected[0] and target.burn_turns == expected[1] and target.burn_stacks == (2 if expected[1] > 0 else 0),
			"중첩마다 d4, 세 번째에 모두 꺼짐: HP %d, %d중첩, %d턴" % [target.hit_points, target.burn_stacks, target.burn_turns])
	_next_turn_of(f, target)
	_check(target.hit_points == 27, "꺼진 뒤에는 타지 않음")


## 새 화상은 남은 턴을 3으로 되돌린다. 상한이라 쌓이지 않아도 되돌린다.
func _test_burn_refresh_and_limit() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.hit_points = 40
	f.turns.select_unit(f.units[1])
	for stacks: int in [1, 2, 3, 3]:
		target.burn_turns = mini(target.burn_turns, 1)
		_check(f.actions.apply_status(f.units[1], target, "burn") and target.burn_stacks == stacks and target.burn_turns == 3,
			"화상 %d중첩, 3턴으로 갱신" % stacks)
	var messages: Array[String] = []
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void:
		if unit == target:
			messages.append((icon + " " + text).strip_edges())
	)
	f.actions.dice = _dice_for([1, 2, 3], [4, 4, 4])
	_next_turn_of(f, target)
	_check(target.hit_points == 34 and messages == ["burn 6"], "3중첩의 피해는 더해서 한 번에: %s" % str(messages))
	_check(f.logs.any(func(line: String) -> bool: return "화상: 6 (1 + 2 + 3)" in line), "로그에는 굴림도 적음: " + str(f.logs))


## 기름이 탈 때 위에 있던 유닛은 2중첩이 붙고 꺼질 때까지 상한이 6이다. 물에 들어가면 상한도 3으로 돌아온다.
func _test_burn_oil_limit() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	target.hit_points = 40
	var clock: CombatStatusClock = f.actions.status_clock
	clock.apply_burn(target, 1)
	f.actions.grounds.add(f.units[1], target.cell, "oil")
	f.actions.ignite(target.cell, f.units[1])
	_check([target.burn_stacks, target.burn_limit, target.burn_turns] == [3, 6, 3], "점화는 2중첩을 더하고 상한을 6으로")
	for stacks: int in [4, 5, 6, 6]:
		clock.apply_burn(target)
		_check(target.burn_stacks == stacks and target.burn_limit == 6, "보통 화상도 6까지 쌓임: %d" % target.burn_stacks)
	_check(CombatStatusClock.burn_entry(target)["label"] == "화상 6/6 · 3턴", "표시: " + str(CombatStatusClock.burn_entry(target)["label"]))
	var water: Vector2i = target.cell + Vector2i(0, 1)
	f.actions.grid.water_cells = [water]
	target.cell = water
	clock.clear_burn_in_water(target)
	_check([target.burn_stacks, target.burn_limit, target.burn_turns] == [0, 3, 0], "물 칸은 화상을 끄고 상한도 3으로")
	_check(not clock.apply_burn(target) and target.burn_stacks == 0, "물 칸 위에서는 타지 않음")


## 저장의 화상: 있을 수 없는 중첩, 상한, 턴은 거부한다.
func _test_burn_save_values() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.actions.status_clock.apply_burn(target, 2, CombatActionRules.OIL_BURN_LIMIT)
	var saved: Dictionary = target.save_state(f.units)
	_check(CombatUnit.is_valid_state(saved, 4, Vector2i(10, 10)), "기름불 화상 저장")
	var copy: CombatUnit = f.units[3]
	copy.load_state(saved, f.units)
	_check([copy.burn_stacks, copy.burn_limit, copy.burn_turns] == [2, 6, 3], "중첩, 상한, 턴을 되돌림")
	for broken: Dictionary in [{"burn_stacks": 7}, {"burn_stacks": -1}, {"burn_stacks": 0}, {"burn_turns": 0}, {"burn_turns": 4},
			{"burn_limit": 5}, {"burn_limit": 3, "burn_stacks": 4}, {"burn_stacks": 0, "burn_turns": 0}, {"burn_turns": "3"}]:
		var bad: Dictionary = saved.duplicate(true)
		bad.merge(broken, true)
		_check(not CombatUnit.is_valid_state(bad, 4, Vector2i(10, 10)), "깨진 화상 거부: " + str(broken))


func _next_turn_of(f: Fixture, unit: CombatUnit) -> void:
	for _turn: int in f.units.size():
		f.turns.end_turn()
		if f.turns.current_unit == unit:
			return
	_check(false, "%s의 턴이 돌아옴" % unit.get_display_name())


func _test_poison_tick() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(f.units[1])
	_check(f.actions.apply_status(f.units[1], target, "poison"), "독 부여")
	f.actions.dice = _dice_for([4], [4])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 11, "건강 d4의 눈 3은 DC 4 미달이라 독 고정1 피해")
	# 독으로 쓰러지면 같은 호출 안에서 다음 턴이 시작된다. 소리를 고르는 ticking은 그 전에 비어야 한다.
	f = _fixture()
	target = f.units[2]
	target.hit_points = 1
	f.turns.select_unit(f.units[1])
	f.actions.apply_status(f.units[1], target, "poison")
	f.actions.dice = _dice_for([4], [4])
	var ticks: Array[String] = []
	f.actions.damaged.connect(func(_unit: Object) -> void: ticks.append(f.actions.resolution.ticking))
	f.actions.downed.connect(func(_unit: CombatUnit) -> void: ticks.append(f.actions.resolution.ticking))
	f.turns.end_turn()
	f.turns.end_turn()
	_check(ticks == ["poison", ""], "독 피해만 독으로 알리고 쓰러질 때는 비움: %s" % [ticks])


func _test_status_fifo() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(f.units[1])
	f.actions.apply_status(f.units[0], target, "burn")
	f.actions.apply_status(f.units[1], target, "poison")
	f.actions.apply_status(f.units[0], target, "burn")
	f.actions.apply_status(f.units[3], target, "poison")
	var messages: Array[String] = []
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void:
		if unit == target:
			messages.append((icon + " " + text).strip_edges())
	)
	f.actions.dice = _dice_for([2, 2, 3], [4, 4, 4])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 6 and messages == ["burn 4", "poison 1", "poison 1"],
		"화상이 먼저, 독은 부여 순서로: 첫 독 DC 4로 건강 내성 한 번만 굴리고 각 중첩 피해 %d %s" % [target.hit_points, str(messages)])


func _test_poison_save_oldest() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(f.units[1])
	f.actions.apply_status(f.units[3], target, "poison")
	f.actions.apply_status(f.units[1], target, "poison")
	f.actions.apply_status(f.units[1], target, "poison")
	_check(not f.actions.apply_status(f.units[1], target, "poison"), "독도 상한3 이후 거부")
	f.units[3].kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	# 건강 d4의 가장 높은 눈이 3이라 건강 가감 +1로 DC 4에 닿게 한다.
	target.armor = {"kind": "armor", "stats": {"health_modifier": 1}}
	f.actions.dice = _dice_for([4], [4])
	var messages: Array[String] = []
	var record: Callable = func(unit: CombatUnit, icon: String, text: String) -> void:
		if unit == target:
			messages.append((icon + " " + text).strip_edges())
	f.actions.icon_feedback.connect(record)
	f.turns.end_turn()
	f.turns.end_turn()
	f.actions.icon_feedback.disconnect(record)
	_check(target.hit_points == 10, "건강 3+1은 DC 4와 같아 성공: 가장 오래된 하나만 제거 후 두 틱")
	_check(messages == ["poison_cleared", "poison 1", "poison 1"], "제거 성공은 아이콘만, 남은 틱은 독 아이콘과 피해: %s" % str(messages))
	# 내성으로 없어진 시전자를 제거해도 남은 두 독은 그대로다.
	f.actions.incapacitate(f.units[3])
	f.actions.dice = _dice_for([3], [4])
	f.turns.end_turn()
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 8, "제거한 독의 다음 제거도 새 가장 오래된 독의 DC 4로 한 번만 판정")


func _test_status_caster_incapacitation() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.actions.apply_status(f.units[1], target, "burn")
	f.actions.apply_status(f.units[1], target, "poison")
	f.actions.incapacitate(f.units[1])
	_check(not f.actions.apply_status(f.units[1], target, "burn"), "전투 불능 시전자의 새 부여 거부")
	f.actions.dice = _dice_for([2, 1], [4, 4])
	f.turns.end_turn()
	_check(f.turns.current_unit == target and target.hit_points == 9
		and target.get_status_count("burn") == 1 and target.get_status_count("poison") == 1,
		"시전자 전투 불능 뒤에도 화상과 기간 있는 독이 이어짐")
	target.clear_burn()
	# 독은 남은 2·3번째 시전자 슬롯 동안 계속 틱한 뒤 4번째 슬롯 처리에서 만료한다.
	f.actions.dice = _dice_for([1, 1], [4, 4])
	for expected_hp: int in [8, 7, 7]:
		f.turns.end_turn()
		f.turns.end_turn()
		f.turns.end_turn()
		_check(target.hit_points == expected_hp, "쓰러진 시전자의 독은 시계 슬롯 기간 동안 틱: HP" + str(expected_hp))
	_check(target.get_status_count("poison") == 0 and f.actions.save_state().clock_slots.is_empty(),
		"쓰러진 시전자의 독 4턴이 끝나면 만료되고 시계 슬롯을 정리")


func _test_status_stage_reset() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.actions.apply_status(f.units[1], target, "burn")
	target.begin_stage(false)
	f.actions.dice = _dice_for([], [])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 12, "다음 스테이지는 지난 화상을 제거하고 틱 주사위를 굴리지 않음")


func _test_poison_caster_duration() -> void:
	var f: Fixture = _fixture()
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(source)
	f.actions.apply_status(source, target, "poison")
	f.actions.dice = _dice_for([1, 1, 1, 1], [4, 4, 4, 4])
	for expected_hp: int in [11, 10, 9, 8, 8]:
		f.turns.end_turn()
		f.turns.end_turn()
		_check(target.hit_points == expected_hp, "독은 네 번째 시전자 시작에 만료: HP" + str(expected_hp))
		f.turns.end_turn()
		f.turns.end_turn()
		f.turns.select_unit(source)


func _test_status_lethal_tick() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	target.hit_points = 2
	f.actions.apply_status(f.units[3], target, "burn")
	f.actions.apply_status(f.units[2], target, "poison")
	f.actions.dice = _dice_for([2], [4])
	ScriptedDice.arrange_turns(f.turns, f.units, f.units)
	_check(target.hit_points == 0 and not target.visible and f.turns.current_unit == f.units[1],
		"시작 화상으로 전투 불능이면 남은 독 내성/피해 없이 동료로 진행")


func _test_ground_creation() -> void:
	var f: Fixture = _fixture()
	var cell: Vector2i = f.units[0].cell
	_check(f.actions.create_ground(f.units[3], cell, "burn"), "점유 바닥에 불 장판 생성")
	_check(not f.actions.create_ground(f.units[2], cell, "poison"), "삭제된 독 장판은 거부")
	var grounds: Array = f.actions.get_grounds()
	_check(grounds.size() == 1 and grounds[0].kind == "burn" and grounds[0].turns_left == 2,
		"장판 조회는 불 장판 기간 2를 표시")
	_check(f.units[0].status_effects.is_empty(), "장판 생성은 점유 유닛에 즉시 부여하지 않음")
	_check(f.actions.create_ground(f.units[1], cell, "burn") and f.actions.get_grounds().size() == 1
		and f.actions.get_grounds()[0].source == f.units[3], "같은 불 장판 갱신은 원 시전자와 순서를 유지")
	f.actions.grid.blocked_cells = [Vector2i(1, 1)]
	f.actions.grid.pits = [Vector2i(2, 1)]
	for invalid: Vector2i in [Vector2i(-1, 0), Vector2i(1, 1), Vector2i(2, 1)]:
		_check(not f.actions.create_ground(f.units[3], invalid, "burn"), "바닥 없는 칸/막힌 칸은 장판 거부")
	_check(not f.actions.create_ground(f.units[3], cell, "ice"), "미정 종류는 거부")


func _test_ground_walk_entry() -> void:
	var f: Fixture = _fixture()
	# 이동력4인 궁수가 한 턴에 진입·재진입 경로를 모두 걷는다.
	var target: CombatUnit = f.units[1]
	f.turns.select_unit(target)
	f.actions.dice = _dice_for([], [])
	f.actions.create_ground(f.units[3], Vector2i(3, 5), "burn")
	f.actions.create_ground(f.units[3], Vector2i(3, 6), "burn")
	_check(await f.actions.move_to(target, Vector2i(3, 5)) and target.get_status_count("burn") == 1
		and target.hit_points == 9, "걷기 진입은 화상1개만 부여하고 즉시 피해/주사위 없음")
	await f.actions.move_to(target, Vector2i(3, 4))
	f.actions.create_ground(f.units[0], Vector2i(3, 5), "burn")
	await f.actions.move_to(target, Vector2i(3, 6))
	_check(target.get_status_count("burn") == 2
		and target.movement_left == 0 and target.hit_points == 9,
		"경로 중간 재진입/다른 시전자 갱신은 진입 제한 유지, 다른 칸 불 장판은 별도 부여")


func _fog_count(f: Fixture) -> int:
	return f.actions.get_grounds().filter(func(ground: CombatGrounds.Ground) -> bool: return ground.kind == "fog").size()


func _fog_rolls(f: Fixture) -> int:
	return f.logs.filter(func(message: String) -> bool: return "독안개 건강 내성굴림" in message).size()


func _test_fog_cast() -> void:
	var f: Fixture = _fixture()
	var caster: CombatUnit = f.units[3]
	var dc: int = CombatActionRules.save_dc(caster, "fog")
	_check(not f.actions.cast_fog(caster, Vector2i(0, 0)) and _fog_count(f) == 0, "사거리 밖 칸에는 시전할 수 없음")
	# (4,4)를 가운데로 한 3×3칸의 유닛 0·1·2가 유닛 순서대로 건강 주사위(d12, d10, d4)를 굴린다. DC는 2다.
	f.actions.dice = _dice_for([1, 8, 1], [12, 10, 4])
	_check(f.actions.cast_fog(caster, Vector2i(4, 4)), "독안개 시전")
	_check(not f.actions.cast_fog(caster, Vector2i(4, 4)) and _fog_count(f) == 9, "행동이 없으면 시전할 수 없음")
	_check(_fog_count(f) == 9 and f.actions.get_grounds().all(func(ground: CombatGrounds.Ground) -> bool:
		return ground.dc == dc and ground.turns_left == 4 and ground.source == caster), "칸마다 기록 하나, 시전 DC와 지속 4를 기록")
	_check(f.units[0].get_status_count("poison") == 1 and f.units[1].get_status_count("poison") == 0
		and f.units[2].get_status_count("poison") == 1, "시전 즉시 영역 안 유닛이 굴리고 실패하면 독 +1")
	_check(f.units[0].status_effects[0].turns_left == 0 and f.units[0].status_effects[0].dc == CombatGrounds.Ground.POISON_DC
		and "기간 없음" in str(CombatStatusClock.poison_entry(f.units[0]).get("label", "")), "독안개 중첩은 기간이 없고 제거 DC는 고정 4, 상태 줄에 기간 없음")
	_check(_fog_rolls(f) == 3, "시전 즉시 굴림 3번")
	# 같은 칸에 다시 시전하면 기록이 겹치고, 새 시전의 즉시 굴림은 칸 단위로 한 번이다.
	f.actions.dice = _dice_for([8, 8, 4], [12, 10, 4])
	caster.action_left = 1
	_check(f.actions.cast_fog(caster, Vector2i(4, 4)) and _fog_count(f) == 18 and _fog_rolls(f) == 6
		and f.units[0].get_status_count("poison") == 1, "겹친 시전도 칸당 굴림 한 번")
	_check(f.actions.get_grounds().all(func(ground: CombatGrounds.Ground) -> bool:
		return ground.cell not in [Vector2i(4, 4), Vector2i(5, 4)] or f.units[0] in ground.entered or f.units[2] in ground.entered),
		"굴린 유닛은 그 칸의 모든 기록에 진입이 남음")
	# 진입은 칸의 기록 전체에 한 번만 소비한다. 아직 들어선 적 없는 유닛은 한 번 굴리고 다시 굴리지 않는다.
	var walker: CombatUnit = f.units[3]
	walker.cell = Vector2i(4, 5)
	var before: int = _fog_rolls(f)
	f.actions.dice = _dice_for([4], [4])
	f.actions.grounds.apply_fog(walker, true)
	f.actions.grounds.apply_fog(walker, true)
	_check(_fog_rolls(f) == before + 1 and walker.get_status_count("poison") == 0, "같은 칸 진입은 기록이 겹쳐도 한 번만 굴림")
	# 턴 시작은 진입 기록과 무관하게 매번 굴린다.
	f.actions.dice = _dice_for([4], [4])
	f.actions.grounds.apply_fog(walker, false)
	_check(_fog_rolls(f) == before + 2, "그 위에서 턴을 시작하면 다시 굴림")
	# 저장·복원 왕복
	var state: Dictionary = f.actions.save_state()
	_check(CombatActions.is_valid_state(state, 4, Vector2i(10, 10)), "독안개 기록이 저장 검증을 통과")
	var g: Fixture = _fixture()
	g.actions.load_state(state)
	var unit_data: Dictionary = f.units[0].save_state(f.units)
	_check(CombatUnit.is_valid_state(unit_data, 4, Vector2i(10, 10)), "기간 없는 독 중첩이 유닛 저장 검증을 통과")
	g.units[0].load_state(unit_data, g.units)
	_check(_fog_count(g) == 18 and g.units[0].get_status_count("poison") == 1 and g.units[0].status_effects[0].turns_left == 0
		and g.actions.get_grounds()[0].dc == dc, "독안개 장판과 기간 없는 중첩이 복원됨")


func _test_fog_cast_reset() -> void:
	var f: Fixture = _fixture()
	var reset: Array[bool] = [false]
	var callback: Callable = func(message: String) -> void:
		if reset[0] or "독안개 건강 내성굴림" not in message:
			return
		reset[0] = true
		f.actions.initialize(f.units, f.turns)
	f.actions.logged.connect(callback)
	# 셋이 함께 굴린 뒤(#1224) 첫 결과를 알리는 순간 초기화하므로 남은 결과는 알리지도 적용하지도 않는다.
	f.actions.dice = _dice_for([1, 1, 1], [12, 10, 4])
	f.actions.cast_fog(f.units[3], Vector2i(4, 4))
	f.actions.logged.disconnect(callback)
	_check(reset[0] and _fog_rolls(f) == 1 and _fog_count(f) == 0
		and f.units.all(func(unit: CombatUnit) -> bool: return unit.get_status_count("poison") == 0),
		"독안개 굴림 callback이 전투를 초기화하면 지난 시전의 독과 남은 결과를 적용하지 않는다")


func _test_fog_clock() -> void:
	var f: Fixture = _fixture()
	var caster: CombatUnit = f.units[3]
	f.actions.dice = _dice_for([], [])
	_check(f.actions.cast_fog(caster, Vector2i(9, 4)) and _fog_count(f) == 6, "맵 가장자리 영역은 맵 안 2×3칸만")
	f.actions.incapacitate(caster)
	_check(caster.hit_points == 0 and _fog_count(f) == 6, "시전자가 쓰러져도 독안개는 남음")
	for index: int in range(11):
		f.turns.end_turn()
	_check(_fog_count(f) == 6, "쓰러진 시전자의 슬롯은 네 번째 순서 전에 지우지 않음")
	f.turns.end_turn()
	_check(_fog_count(f) == 0 and f.logs.any(func(message: String) -> bool: return "독안개 종료" in message),
		"쓰러진 시전자의 시계 슬롯이 네 번째 순서에 소멸")
	var h: Fixture = _fixture()
	h.actions.dice = _dice_for([], [])
	_check(h.actions.cast_fog(h.units[3], Vector2i(9, 4)), "살아 있는 시전자")
	for index: int in range(3):
		for turn: int in range(4):
			h.turns.end_turn()
	_check(_fog_count(h) == 6, "살아 있는 시전자는 세 순서 뒤에도 남음")
	for turn: int in range(4):
		h.turns.end_turn()
	_check(_fog_count(h) == 0, "살아 있는 시전자의 네 번째 순서 시작에 소멸")


func _test_ground_start_and_expiry() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.actions.create_ground(f.units[1], target.cell, "burn")
	f.actions.grounds.add(f.units[1], target.cell, "fog", 8)
	# 생성 순서(불 -> 독안개)대로 부여되므로 첫 턴은 독안개 내성 1, 화상 2, 독 제거 내성 1 순으로 소비한다.
	f.actions.dice = _dice_for([1, 2, 1, 1, 2, 1], [4, 4, 4, 4, 4, 4])
	f.turns.end_turn()
	_check(f.actions.get_grounds()[0].turns_left == 1 and f.actions.get_grounds()[1].turns_left == 3,
		"시전자의 실제 시작에 장판 기간 감소")
	f.turns.end_turn()
	_check(target.hit_points == 9 and target.get_status_count("burn") == 1
		and target.get_status_count("poison") == 1, "대상 실제 시작에 장판 부여 후 새 효과도 FIFO 틱")
	for index: int in range(4):
		f.turns.end_turn()
	_check(f.actions.get_grounds().size() == 1 and f.actions.get_grounds()[0].kind == "fog"
		and f.actions.get_grounds()[0].turns_left == 2 and target.get_status_count("burn") == 1,
		"시전자 두 번째 시작에 불 장판 만료, 뒤늦게 부여한 화상 자체의 기간은 보존")
	_check(target.hit_points == 5 and target.get_status_count("poison") == 2,
		"다음 실제 시작은 남은 화상/독과 장판의 새 독을 함께 처리")


func _test_ground_cleanup() -> void:
	var f: Fixture = _fixture()
	f.actions.dice = _dice_for([1], [4])
	f.actions.create_ground(f.units[0], f.units[1].cell, "burn")
	f.actions.create_ground(f.units[3], f.units[2].cell, "burn")
	f.actions.incapacitate(f.units[0])
	_check(f.actions.get_grounds().size() == 2,
		"현재 시전자 전투 불능 뒤에도 불 장판은 시계 슬롯으로 유지")
	_check(not f.actions.create_ground(f.units[0], Vector2i(0, 0), "burn"), "전투 불능 시전자는 새 장판 거부")
	f.actions.initialize(f.units, f.turns)
	_check(f.actions.get_grounds().is_empty(), "전투 재초기화는 이전 장판/진입 기록 정리")


func _test_ground_cleanup_observers() -> void:
	var f: Fixture = _fixture()
	f.actions.dice = _dice_for([1], [4])
	f.actions.create_ground(f.units[0], f.units[1].cell, "burn")
	f.actions.apply_status(f.units[0], f.units[2], "burn")
	f.actions.incapacitate(f.units[0])
	_check(f.actions.get_grounds().size() == 1 and f.units[2].get_status_count("burn") == 1,
		"시전자 전투 불능 뒤에도 불 장판과 화상 상태 이상이 유지됨")


func _test_ground_expiry_observers() -> void:
	var f: Fixture = _fixture()
	f.actions.create_ground(f.units[1], Vector2i.ZERO, "burn")
	f.actions.apply_status(f.units[1], f.units[2], "poison")
	f.units[2].status_effects[0].turns_left = 2
	f.actions.dice = _dice_for([1], [4])
	var observed: Array[int] = []
	var observer: Callable = func(message: String) -> void:
		if "장판 종료" in message:
			observed.append(f.units[2].get_status_count("poison"))
	f.actions.logged.connect(observer)
	for index: int in range(5):
		f.turns.end_turn()
	f.actions.logged.disconnect(observer)
	_check(observed == [0], "장판 만료 로그 전에 같은 시전자의 만료 상태 이상도 정리")


func _test_ground_landings() -> void:
	var jumping: Fixture = _fixture()
	jumping.units[2].reaction_left = 0
	jumping.actions.dice = _dice_for([1], [12])
	jumping.actions.create_ground(jumping.units[3], Vector2i(4, 5), "burn")
	jumping.actions.grounds.add(jumping.units[3], Vector2i(4, 6), "fog", 8)
	_check(await jumping.actions.jump_to(jumping.units[0], Vector2i(4, 6))
		and jumping.units[0].get_status_count("burn") == 0
		and jumping.units[0].get_status_count("poison") == 1, "점프는 공중 장판을 건너뛰고 착지 장판만 적용")
	var pushing: Fixture = _fixture()
	pushing.actions.dice = _dice_for([1], [10])
	pushing.actions.create_ground(pushing.units[3], Vector2i(2, 4), "burn")
	pushing.actions.grounds.add(pushing.units[3], Vector2i(2, 4), "fog", 8)
	_check(pushing.actions.shove(pushing.units[0], pushing.units[1])
		and pushing.units[1].get_status_count("burn") == 1
		and pushing.units[1].get_status_count("poison") == 1, "밀치기는 겹친 착지 장판을 둘 다 적용")
	var pulling: Fixture = _fixture()
	pulling.units[0].cell = Vector2i(2, 4)
	pulling.units[2].kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	pulling.actions.create_ground(pulling.units[3], Vector2i(4, 4), "burn")
	pulling.turns.end_turn()
	pulling.turns.end_turn()
	pulling.actions.dice = _dice_for([1], [20])  # 내성 실패
	_check(pulling.actions.pull(pulling.units[2], pulling.units[0])
		and pulling.units[0].get_status_count("burn") == 1, "끌기 착지도 장판 적용")


func _test_ground_entry_reset() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	f.units[2].cell = Vector2i(9, 9)
	f.actions.create_ground(f.units[3], Vector2i(4, 5), "burn")
	f.actions.dice = _dice_for([2], [4])
	await f.actions.move_to(target, Vector2i(4, 5))
	await f.actions.move_to(target, Vector2i(4, 4))
	for index: int in range(4):
		f.turns.end_turn()
	_check(target.hit_points == 9 and target.get_status_count("burn") == 1,
		"장판 밖 실제 시작은 기존 화상만 틱하고 진입 제한 초기화")
	f.turns.end_turn()
	_check(f.turns.select_unit(target) and target.hit_points == 9, "턴 종료 취소는 장판/틱 시작 반복 없음")
	await f.actions.move_to(target, Vector2i(4, 5))
	await f.actions.move_to(target, Vector2i(4, 4))
	await f.actions.move_to(target, Vector2i(4, 5))
	_check(target.get_status_count("burn") == 2 and target.hit_points == 9,
		"새 실제 턴의 첫 진입만 허용하고 종료 취소/재진입으로 반복하지 않음")


func _test_ground_rejected_entry() -> void:
	for capped: bool in [false, true]:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[0]
		f.units[2].reaction_left = 0
		f.actions.dice = _dice_for([], [])
		f.actions.create_ground(f.units[3], Vector2i(4, 5), "burn")
		if capped:
			for index: int in range(3):
				f.actions.apply_status(f.units[1], target, "burn")
			f.actions.grid.water_cells = [Vector2i(4, 6)]
		else:
			f.actions.grid.water_cells = [Vector2i(4, 5)]
		await f.actions.move_to(target, Vector2i(4, 5))
		await f.actions.move_to(target, Vector2i(4, 6))
		f.actions.grid.water_cells.clear()
		await f.actions.move_to(target, Vector2i(4, 5))
		_check(target.get_status_count("burn") == 0 and f.actions.get_grounds().size() == 1,
			"물/상한 거부도 진입 시도 소비, 물은 장판 자체를 없애지 않음: " + str(capped))


func _test_deferred_ground_start() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	var actor: CombatUnit = f.units[1]
	target.cell = Vector2i(3, 4)
	actor.cell = Vector2i(4, 4)
	var order: Array[CombatUnit] = [target, f.units[2], f.units[3], actor]
	ScriptedDice.arrange_turns(f.turns, f.units, order)
	f.actions.create_ground(f.units[2], Vector2i(2, 4), "burn")
	f.actions.dice = _dice_for([2, 3], [4, 4])
	for index: int in range(3):
		f.turns.end_turn()
	_check(f.turns.current_unit == actor and not f.turns.is_turn_started(target), "장판 사례의 동료는 경계 묶음에서 지연")
	_check(f.actions.shove(actor, target) and target.get_status_count("burn") == 1
		and target.hit_points == 11 and not f.turns.is_turn_started(target), "지연된 동료도 진입 시 부여하지만 틱은 대기")
	_check(f.turns.select_unit(target) and target.hit_points == 6 and target.get_status_count("burn") == 2,
		"처음 선택할 때 시작 부여와 FIFO 틱, 기존 진입과 시작은 별도")
	f.turns.select_unit(actor)
	f.turns.select_unit(target)
	f.turns.end_turn()
	_check(f.turns.select_unit(target) and target.hit_points == 6 and target.get_status_count("burn") == 2,
		"Tab에 쓰는 공개 선택/종료 취소는 지연된 시작의 장판을 반복하지 않음")


func _test_ground_entry_incapacitation() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	f.units[2].cell = Vector2i(5, 6)  # 출발 칸은 주변이 아니고 첫 걸음 (4, 5)부터 주변이다.
	f.actions.create_ground(f.units[3], Vector2i(4, 5), "burn")
	f.actions.dice = _dice_for([], [])
	var observer: Callable = func() -> void:
		if target.hit_points > 0 and target.get_status_count("burn") == 1:
			f.actions.incapacitate(target)
	f.actions.changed.connect(observer)
	await f.actions.move_to(target, Vector2i(4, 6))
	f.actions.changed.disconnect(observer)
	_check(target.hit_points == 0 and target.cell == Vector2i(4, 5)
		and target.status_effects.is_empty() and f.units[2].reaction_left == 1,
		"진입 부여 콜백의 전투 불능 뒤 남은 장판/이동/기회 공격과 굴림 중단")


func _test_ground_fifo() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.actions.grounds.add(f.units[3], target.cell, "fog", 8)
	f.actions.create_ground(f.units[1], target.cell, "burn")
	f.actions.dice = _dice_for([1, 1, 2], [4, 4, 4])
	var messages: Array[String] = []
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void:
		if unit == target:
			messages.append((icon + " " + text).strip_edges()))
	f.turns.end_turn()
	f.turns.end_turn()
	_check(messages.size() == 2 and messages[0].begins_with("burn ") and messages[1] == "poison 1",
		"겹친 독안개와 불 장판은 둘 다 걸고 화상, 독 순서로 피해: " + str(messages))


func _test_self_ground_expiry() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	target.hit_points = 9
	f.actions.create_ground(target, target.cell, "burn")
	f.actions.dice = _dice_for([1, 1, 1, 1, 1, 1, 1], [4, 4, 4, 4, 4, 4, 4])
	# 발동 먼저, 기간 감소 나중(#437): 기간 1이 남은 자기 장판도 소멸 전에 한 번 더 화상을 부여한다. 그때부터 두 번 더 탄다.
	var seen: Array[Array] = []
	for turn: int in range(4):
		_next_turn_of(f, target)
		seen.append([target.burn_stacks, target.burn_turns])
	_check(seen == [[1, 2], [2, 2], [2, 1], [0, 0]], "자기 장판은 틱 뒤에 만료, 화상은 마지막에 붙은 때부터 3턴: %s" % str(seen))
	_check(f.actions.get_grounds().is_empty(), "자기 장판 만료")


func _test_ground_fall_and_water() -> void:
	# 최대 HP9 궁수의 높이3 낙하 피해는 ceil(9 × 0.15) = 2다.
	for hp: int in [2, 3]:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[1]
		target.hit_points = hp
		f.actions.grid.heights = {f.units[0].cell: 3, target.cell: 3}
		f.actions.create_ground(f.units[3], Vector2i(2, 4), "burn")
		f.actions.dice = _dice_for([], [])
		_check(f.actions.shove(f.units[0], target) and target.hit_points == hp - 2
			and target.get_status_count("burn") == (1 if hp == 3 else 0),
			"낙하를 먼저 처리하고 살아남은 착지만 장판 부여: " + str(hp))
	var wet: Fixture = _fixture()
	var target: CombatUnit = wet.units[2]
	wet.actions.grid.water_cells = [target.cell]
	_check(not wet.actions.create_ground(wet.units[3], target.cell, "burn"), "물 칸에는 불 장판을 겹쳐 깔 수 없음")
	wet.actions.grounds.add(wet.units[3], target.cell, "fog", 8)
	wet.actions.dice = _dice_for([1, 1], [4, 4])
	wet.turns.end_turn()
	wet.turns.end_turn()
	_check(target.hit_points == 11 and target.get_status_count("burn") == 0
		and target.get_status_count("poison") == 1 and wet.actions.get_grounds().size() == 1,
		"물 위 장판 시작은 불 틱 없이 독안개만 적용하고 독안개 장판은 보존")


func _test_ground_source_removed_during_entry() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	f.units[2].reaction_left = 0
	f.actions.create_ground(f.units[3], Vector2i(4, 5), "burn")
	f.actions.dice = _dice_for([], [])
	var observer: Callable = func() -> void:
		if target.get_status_count("burn") == 1 and f.units[3].hit_points > 0:
			f.actions.incapacitate(f.units[3])
	f.actions.changed.connect(observer)
	await f.actions.move_to(target, Vector2i(4, 5))
	f.actions.changed.disconnect(observer)
	_check(target.get_status_count("burn") == 1 and f.actions.get_grounds().size() == 1,
		"진입 부여 콜백에서 시전자가 탈락해도 불 장판과 화상 상태 이상은 유지")


func _test_ground_refresh_and_boundaries() -> void:
	var f: Fixture = _fixture()
	f.actions.dice = _dice_for([], [])
	f.actions.create_ground(f.units[1], Vector2i.ZERO, "burn")
	f.turns.end_turn()
	_check(f.actions.get_grounds()[0].turns_left == 1, "갱신 전에 원 시전자 시계로 기간 감소")
	f.actions.create_ground(f.units[3], Vector2i.ZERO, "burn")
	_check(f.actions.get_grounds()[0].turns_left == 2 and f.actions.get_grounds()[0].source == f.units[1],
		"다른 시전자의 갱신은 기간만2로 복원하고 원 시전자 유지")
	f.actions.create_ground(f.units[1], Vector2i(0, 1), "burn")
	_check(f.actions.get_grounds().size() == 2, "인접 칸의 같은 종류는 별개 장판")
	var outsider: CombatUnit = CombatUnit.new()
	_created.append(outsider)
	_check(not f.actions.create_ground(outsider, Vector2i.ZERO, "burn")
		and not f.actions.create_ground(null, Vector2i.ZERO, "burn"), "외부/없는 시전자는 거부")


func _test_common_stun_application() -> void:
	var f: Fixture = _fixture()
	_check(f.actions.apply_status(f.units[1], f.units[2], "stun") and f.units[2].is_stunned,
		"공통 부여는 기존 기절도 지원")
	f.actions.incapacitate(f.units[1])
	_check(f.units[2].is_stunned and not f.actions.save_state().clock_slots.is_empty(),
		"공통 기절 부여도 시전자 전투 불능 뒤 시계 슬롯으로 유지")
	f.units[3].kind = CombatUnit.Kind.SCRAP_ROBOT_1000
	_check(not f.actions.apply_status(f.units[0], f.units[3], "stun") and not f.units[3].is_stunned,
		"공통 기절 부여도 기존 보스 면역 보존")


func _test_water_walk() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	f.units[2].reaction_left = 0
	f.actions.grid.water_cells = [Vector2i(4, 5)]
	f.actions.apply_status(f.units[3], target, "burn")
	_check(await f.actions.move_to(target, Vector2i(4, 6)), "물 칸을 지나 마른 땅까지 걷기")
	_check(target.get_status_count("burn") == 0 and target.hit_points == 11
		and target.movement_left == 1 and target.cell == Vector2i(4, 6),
		"걷는 중간 물 칸에서 화상 즉시 해제, 물의 추가 이동 비용/피해 없음")


func _test_water_shove() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[1]
	f.actions.grid.water_cells = [Vector2i(2, 4)]
	f.actions.apply_status(f.units[3], target, "burn")
	f.actions.apply_status(f.units[2], target, "poison")
	f.actions.dice = _dice_for([1], [10])
	_check(f.actions.shove(f.units[0], target), "동료를 물로 밀치기")
	_check(target.cell == Vector2i(2, 4) and target.get_status_count("burn") == 0
		and target.get_status_count("poison") == 1 and target.hit_points == 9,
		"물로 밀치기는 화상만 즉시 해제, 독/HP/대상 실제 턴 시작은 유지")
	_check(f.turns.select_unit(target) and target.hit_points == 8,
		"물에 밀린 동료를 처음 조작할 때 화상 없이 남은 독만 처리")


func _test_water_immunity() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	f.actions.grid.water_cells = [target.cell]
	_check(not f.actions.apply_status(f.units[3], target, "burn")
		and target.get_status_count("burn") == 0, "물 위 새 화상 부여 거부")
	_check(f.actions.apply_status(f.units[3], target, "poison")
		and target.get_status_count("poison") == 1, "물은 독 부여를 막지 않음")


func _test_water_turn_start() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.actions.apply_status(f.units[1], target, "burn")
	f.actions.grid.water_cells = [target.cell]
	f.actions.apply_status(f.units[3], target, "poison")
	f.actions.dice = _dice_for([1], [4])
	var messages: Array[String] = []
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, text: String) -> void:
		if unit == target:
			messages.append((icon + " " + text).strip_edges())
	)
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 11 and messages == ["burn_cleared", "poison 1"],
		"물 위 실제 시작은 화상 틱 전에 해제하고 독만 유지")


func _test_water_jump() -> void:
	var cases: Array[Dictionary] = [
		{"water": Vector2i(4, 5), "burns": 1}, {"water": Vector2i(4, 6), "burns": 0}]
	for example: Dictionary in cases:
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[0]
		f.units[2].reaction_left = 0
		f.actions.apply_status(f.units[3], target, "burn")
		f.actions.grid.water_cells = [example["water"]]
		f.actions.dice = _dice_for([], [])
		_check(await f.actions.jump_to(target, Vector2i(4, 6)), "물 통과/착지 점프 실행")
		_check(target.get_status_count("burn") == example["burns"] and target.hit_points == 11,
			"점프는 물 착지에서만 해제하고 공중 통과에는 적용하지 않음: " + str(example["water"]))


func _test_water_pull() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	var robot: CombatUnit = f.units[2]
	robot.kind = CombatUnit.Kind.SCRAP_ROBOT_2000
	target.cell = Vector2i(2, 4)
	f.actions.apply_status(f.units[1], target, "burn")
	f.actions.grid.water_cells = [Vector2i(4, 4)]
	f.turns.end_turn()
	f.turns.end_turn()
	f.actions.dice = _dice_for([1], [20])  # 내성 실패
	_check(f.actions.pull(robot, target) and target.cell == Vector2i(4, 4)
		and target.get_status_count("burn") == 0, "로봇의 실제 끌기 도착 물에서 화상 해제")


func _test_deferred_water_shove() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	var actor: CombatUnit = f.units[1]
	target.cell = Vector2i(3, 4)
	actor.cell = Vector2i(4, 4)
	var order: Array[CombatUnit] = [target, f.units[2], f.units[3], actor]
	ScriptedDice.arrange_turns(f.turns, f.units, order)
	f.turns.end_turn()
	f.actions.apply_status(f.units[2], target, "burn")
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == actor and not f.turns.is_turn_started(target),
		"라운드 경계로 합친 동료는 실제 턴 시작을 기다림")
	f.actions.grid.water_cells = [Vector2i(2, 4)]
	f.actions.dice = _dice_for([], [])
	_check(f.actions.shove(actor, target) and not f.turns.is_turn_started(target)
		and target.get_status_count("burn") == 0, "지연된 동료의 시작 전에 물로 밀어 화상 해제")
	_check(f.turns.select_unit(target) and target.hit_points == 11,
		"동료를 처음 조작해도 제거한 화상의 틱을 굴리지 않음")


func _test_self_status_expiry() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[0]
	f.actions.apply_status(target, target, "burn")
	f.actions.dice = _dice_for([2, 3], [4, 4])
	for expected_hp: int in [9, 6]:
		for index: int in range(4):
			f.turns.end_turn()
		_check(target.hit_points == expected_hp, "자기 시전자 효과도 틱 뒤에 기간 감소(#437): " + str(expected_hp))
	_check(target.status_effects.is_empty(), "기간 2 화상은 두 번 틱한 뒤 만료")


func _test_status_removed_during_tick() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(f.units[1])
	f.actions.apply_status(f.units[1], target, "burn")
	f.actions.apply_status(f.units[3], target, "poison")
	f.actions.icon_feedback.connect(func(unit: CombatUnit, icon: String, _text: String) -> void:
		if unit == target and icon == "burn":
			# 시전자 탈락은 독을 지우지 않지만, 콜백이 직접 제거한 뒤 효과는 실행하지 않는다.
			f.actions.incapacitate(f.units[3])
			target.status_effects = target.status_effects.filter(
				func(effect: CombatUnit.StatusEffect) -> bool: return effect.kind != "poison")
	)
	f.actions.dice = _dice_for([2], [4])
	f.turns.end_turn()
	f.turns.end_turn()
	_check(target.hit_points == 10, "앞 틱의 피드백 중 제거된 뒤 효과를 실행하지 않음")


func _test_poison_removed_during_save() -> void:
	for boundary: int in range(4):
		var f: Fixture = _fixture()
		var target: CombatUnit = f.units[2]
		f.turns.select_unit(f.units[1])
		f.actions.apply_status(f.units[1] if boundary in [0, 3] else f.units[3], target, "poison")
		var damage_messages: Array[String] = []
		# 제거 실패는 팝업이 없으므로 같은 시점의 제거 로그에서 끼어든다.
		var interrupt: Callable = func(message: String) -> void:
			if not message.begins_with("%s 독 제거" % target.get_display_name()):
				return
			if boundary == 0:
				f.actions.incapacitate(f.units[1])
			elif boundary == 1:
				f.actions.incapacitate(target)
			elif boundary == 2:
				f.actions.incapacitate(f.units[0])
				f.actions.incapacitate(f.units[1])
			else:
				target.status_effects.clear()
		var record: Callable = func(unit: CombatUnit, icon: String, text: String) -> void:
			if unit == target and icon == "poison":
				damage_messages.append(text)
		f.actions.logged.connect(interrupt)
		f.actions.icon_feedback.connect(record)
		f.actions.dice = _dice_for([1], [4])
		f.turns.end_turn()
		f.turns.end_turn()
		# 픽스처를 잡은 콜백이 순환 참조로 남지 않게 끊는다.
		f.actions.logged.disconnect(interrupt)
		f.actions.icon_feedback.disconnect(record)
		if boundary == 0:
			_check(target.hit_points == 11 and damage_messages == ["1"],
				"독 제거 로그 중 시전자가 탈락해도 독이 시계 슬롯으로 남아 피해를 줌")
		else:
			_check(target.hit_points == (0 if boundary == 1 else 12) and damage_messages.is_empty(),
				"독 제거 로그 중 대상 탈락·전투 종료·직접 제거 뒤 독 피해를 실행하지 않음: " + str(boundary))


func _test_water_stage() -> void:
	var scene: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var battle_scene: Node2D = scene.get_node("Battle") as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.water_cells = [Vector2i(4, 5), Vector2i(3, 4)]
	battle_scene.stages[0] = stage
	root.add_child(scene)
	battle_scene.set_process(false)
	await process_frame
	var scene_actions: CombatActions = battle_scene.get("actions") as CombatActions
	var map: CombatMap = battle_scene.get("map") as CombatMap
	_check(scene_actions.grid.water_cells == [Vector2i(4, 5), Vector2i(3, 4)],
		"스테이지의 물 칸을 실제 전투 격자에 전달")
	_check(map.surface_to_map(map.map_to_surface(Vector2i(4, 5))) == Vector2i(4, 5),
		"물 표시도 기존 아이소메트릭 바닥 좌표로 선택")
	stage.water_cells.append(Vector2i(9, 9))
	_check(scene_actions.grid.water_cells.size() == 2, "원본 스테이지 데이터 변경은 실행 중 격자를 바꾸지 않음")
	scene.free()
	await process_frame


func _test_status_application_boundaries() -> void:
	var f: Fixture = _fixture()
	var target: CombatUnit = f.units[2]
	var outsider: CombatUnit = CombatUnit.new()
	_created.append(outsider)
	_check(not f.actions.apply_status(null, target, "burn"), "없는 시전자의 효과 거부")
	_check(not f.actions.apply_status(outsider, target, "burn")
		and not f.actions.apply_status(f.units[0], outsider, "burn"), "전투 밖 시전자/대상 거부")
	_check(not f.actions.apply_status(f.units[0], target, "unknown")
		and target.get_status_count("burn") == 0, "알려지지 않은 상태는 대상 상태를 바꾸지 않음")
	f.actions.incapacitate(target)
	_check(not f.actions.apply_status(f.units[0], target, "poison"), "전투 불능 대상의 효과 거부")


func _test_deferred_stun_caster() -> void:
	var f: Fixture = _fixture()
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[3]
	f.turns.select_unit(source)
	target.reaction_left = 0
	f.actions.apply_status(source, target, "stun")
	var order: Array[CombatUnit] = [f.units[0], f.units[2], source, target]
	ScriptedDice.arrange_turns(f.turns, f.units, order)
	f.actions.incapacitate(f.units[2])
	_check(target.is_stunned and not f.turns.is_turn_started(source),
		"묶음 결합만으로 지연된 시전자의 효과를 만료하지 않음")
	f.turns.select_unit(f.units[0])
	_check(target.is_stunned, "동료 선택은 지연된 시전자 턴 시작이 아님")
	_check(f.turns.select_unit(source) and not target.is_stunned,
		"지연된 시전자를 처음 조작할 때 기절 만료")
	_check(f.actions.apply_status(source, target, "stun") and target.is_stunned,
		"시전자 턴 시작 뒤 새 기절 부여")
	f.turns.end_turn()
	_check(target.is_stunned and f.turns.select_unit(source) and target.is_stunned,
		"턴 종료 취소는 같은 시전자 턴의 기절을 다시 만료하지 않음")
	f.turns.select_unit(f.units[0])
	f.turns.select_unit(source)
	_check(target.is_stunned, "선택 전환을 반복해도 같은 턴 시작은 한 번")


func _test_stunned_caster_expiry() -> void:
	var f: Fixture = _fixture()
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[2]
	f.turns.select_unit(source)
	target.reaction_left = 0
	f.actions.apply_status(source, target, "stun")
	source.is_stunned = true
	f.turns.end_turn()
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == f.units[0] and target.is_stunned,
		"기절한 시전자의 실제 차례 전까지 대상 기절 유지")
	f.turns.end_turn()
	_check(not target.is_stunned and f.turns.current_unit == target,
		"기절한 시전자도 실제 턴 시작에 효과를 만료하고 대상은 정상 차례를 받음")
	_check(source.is_stunned and f.turns.is_turn_finished(source),
		"기절한 시전자는 시작 효과 처리 후 자기 차례만 건너뜀")


func _test_stun_source_incapacitation() -> void:
	var f: Fixture = _fixture()
	var source: CombatUnit = f.units[1]
	var target: CombatUnit = f.units[3]
	f.turns.select_unit(source)
	target.reaction_left = 0
	_check(f.actions.apply_status(source, target, "stun") and target.is_stunned,
		"시전자 탈락 사례의 기절")
	f.turns.end_turn()
	f.turns.end_turn()
	_check(f.turns.current_unit == f.units[2] and not f.turns.is_turn_finished(target),
		"같은 적 묶음의 기절 대상 차례는 아직 남음")
	f.actions.incapacitate(source)
	_check(target.is_stunned and f.actions.save_state().clock_slots == [[1, 2, false]],
		"시전자 전투 불능 시 기절을 즉시 해제하지 않고 시계 슬롯으로 유지")
	f.turns.end_turn()
	_check(target.is_stunned and f.turns.current_unit == f.units[0] and f.turns.round_number == 2,
		"유지된 기절 대상은 남은 1라운드 차례를 건너뛰고 2라운드로 넘어감")
	f.turns.end_turn()
	_check(not target.is_stunned and f.turns.current_unit == f.units[2]
		and f.actions.save_state().clock_slots.is_empty(),
		"기준 유닛의 다음 순환 시작에 시계 슬롯이 기절을 해제하고 슬롯을 정리")
	f.turns.end_turn()
	_check(f.turns.current_unit == target and not target.is_stunned,
		"기절이 풀린 대상은 2라운드 차례를 정상 진행")
	# [A0, A1, E0, T(E0에 기절), A2]에서 E0 탈락으로 T·A2가 지연 결합해도 T 차례 시작에 시계 슬롯이 기절을 먼저 푼다.
	var g: Fixture = _fixture()
	var a2: CombatUnit = CombatUnit.new()
	a2.kind = CombatUnit.Kind.ARCHER
	a2.is_ally = true
	a2.cell = Vector2i(1, 4)
	a2.hit_points = a2.get_max_hit_points()
	g.units.append(a2)
	_created.append(a2)
	var e1: CombatUnit = CombatUnit.new()
	e1.kind = CombatUnit.Kind.WARRIOR
	e1.is_ally = false
	e1.cell = Vector2i(8, 4)
	e1.hit_points = e1.get_max_hit_points()
	g.units.append(e1)
	_created.append(e1)
	var t_unit: CombatUnit = g.units[1]
	var e0: CombatUnit = g.units[2]
	g.units[3].is_ally = true
	g.actions.initialize(g.units, g.turns)
	ScriptedDice.arrange_turns(g.turns, g.units, [g.units[0], g.units[3], e0, t_unit, a2, e1])
	g.actions.apply_status(e0, t_unit, "stun")
	g.actions.incapacitate(e0)
	_check(t_unit.is_stunned and g.turns.current_unit == g.units[0], "E0 탈락 직후 아직 A1 전이라 T 기절 유지")
	g.turns.end_turn()
	_check(g.turns.current_unit == g.units[3] and t_unit.is_stunned, "A1 차례 동안에도 T 기절 유지")
	g.turns.end_turn()
	_check(g.turns.current_unit == t_unit and not t_unit.is_stunned
		and g.actions.save_state().clock_slots.is_empty(),
		"A1 종료 뒤 T가 A2보다 먼저 시계 슬롯으로 기절 해제되어 차례를 진행")
	# 쓰러진 시전자의 기절을 다른 시전자가 덮어쓰면 쓸모없는 옛 슬롯을 정리한다.
	var overwrite: Fixture = _fixture()
	overwrite.actions.apply_status(overwrite.units[2], overwrite.units[0], "stun")
	overwrite.actions.incapacitate(overwrite.units[2])
	_check(not overwrite.actions.save_state().clock_slots.is_empty(), "덮어쓰기 전 슬롯 존재")
	overwrite.actions.apply_status(overwrite.units[3], overwrite.units[0], "stun")
	_check(overwrite.actions.save_state().clock_slots.is_empty(), "새 시전자로 기절을 덮어쓰면 빈 옛 시계 슬롯 정리")
	# [E0, C, E1(기절), T(C에 기절), A]에서 E0가 C를 쓰러뜨려 E1·T가 지연되면, 두 번째 순회에서 E1 슬롯이 T 기절을 풀고 T 차례를 준다.
	var h: Fixture = _fixture()
	var e_extra: CombatUnit = CombatUnit.new()
	e_extra.kind = CombatUnit.Kind.WARRIOR
	e_extra.is_ally = false
	e_extra.cell = Vector2i(8, 4)
	e_extra.hit_points = e_extra.get_max_hit_points()
	h.units.append(e_extra)
	_created.append(e_extra)
	var c_ally: CombatUnit = h.units[0]
	var a_ally: CombatUnit = h.units[1]
	var e0_enemy: CombatUnit = h.units[2]
	var e1_enemy: CombatUnit = h.units[3]
	h.actions.initialize(h.units, h.turns)
	ScriptedDice.arrange_turns(h.turns, h.units, [e0_enemy, c_ally, e1_enemy, e_extra, a_ally])
	h.actions.apply_status(c_ally, e_extra, "stun")
	h.actions.apply_status(a_ally, e1_enemy, "stun")
	h.actions.incapacitate(c_ally)
	_check(e1_enemy.is_stunned and e_extra.is_stunned and h.turns.current_unit == e0_enemy,
		"E0 차례 동안 C 탈락 뒤 E1과 T 모두 기절 유지")
	h.turns.end_turn()
	_check(h.turns.current_unit == e_extra and not e_extra.is_stunned and e1_enemy.is_stunned
		and h.turns.is_turn_finished(e1_enemy) and h.actions.save_state().clock_slots.is_empty(),
		"지연된 E1의 시작에서 C 슬롯이 T 기절을 풀면 T가 차례를 잃지 않고 진행")


## 표식·충격 화살은 #528에서 없앴다. 기절 규칙은 남아 apply_status로 건다.
func _test_stun() -> void:
	var shock: Fixture = _fixture()
	_check(shock.units[1].get_ability_sides(CombatUnit.Ability.FINESSE) == 20, "아군 궁수는 솜씨d20")
	shock.turns.select_unit(shock.units[1])
	shock.units[2].reaction_left = 0
	_check(shock.actions.apply_status(shock.units[1], shock.units[2], "stun"), "기절 부여")
	_check(shock.units[2].is_stunned and shock.units[2].hit_points > 0, "별도 방어 굴림 없이 기절")
	shock.turns.end_turn()
	shock.turns.end_turn()
	_check(shock.turns.current_unit == shock.units[3] and shock.turns.is_turn_finished(shock.units[2]),
		"기절한 다음 턴은 자동으로 건너뜀")
	_check(shock.units[2].is_stunned, "대상 차례를 건너뛰어도 시전자 턴 전까지 기절 유지")
	shock.turns.end_turn()
	_check(shock.units[2].is_stunned, "다른 아군 턴 시작은 시전자의 기절을 해제하지 않음")
	shock.turns.select_unit(shock.units[1])
	_check(not shock.units[2].is_stunned, "기절 시전자의 실제 턴 시작에 기절 해제")
	# 풋내기 야만인 AC 4: 3은 1 낮아 빗나가고 4는 같아서 명중한다. 솜씨 d20의 가장 낮은 눈이 6이라 솜씨 가감 -4로 합계 3과 4를 만든다.
	for attack_roll: int in [3, 4]:
		var boundary: Fixture = _fixture()
		var archer: CombatUnit = boundary.units[1]
		boundary.turns.select_unit(archer)
		archer.armor = {"kind": "armor", "stats": {"finesse_modifier": -4}}
		boundary.units[2].reaction_left = 0
		boundary.actions.dice = (_dice_for([attack_roll, 4], ScriptedDice.attack_sides(archer) + ScriptedDice.damage_sides(archer))
			if attack_roll == 4 else _dice_for([attack_roll], ScriptedDice.attack_sides(archer)))
		await boundary.actions.attack(archer, boundary.units[2])
		_check(boundary.units[2].hit_points == (8 if attack_roll == 4 else 12),
			"AC보다 1 낮은 공격은 무효, AC와 같은 공격은 명중해 피해 적용")
	var waiting: Fixture = _fixture()
	waiting.units[1].is_stunned = true
	ScriptedDice.arrange_turns(waiting.turns, waiting.units, waiting.units)
	_check(waiting.turns.current_unit == waiting.units[0] and waiting.units[1].is_stunned,
		"두 번째 기절 유닛은 앞 유닛이 동작하는 동안 기절 유지")
	_check(not waiting.turns.select_unit(waiting.units[1]), "아직 건너뛰지 않은 기절 유닛 선택 거부")
	waiting.turns.remove_unit(waiting.units[3])
	_check(waiting.units[1].is_stunned, "다른 유닛 탈락의 묶음 재계산은 기절을 풀지 않음")
	waiting.turns.end_turn()
	_check(waiting.units[1].is_stunned and waiting.turns.is_turn_finished(waiting.units[1]),
		"두 번째 유닛 순서를 건너뛰어도 기절 유지")


func _enemy_archer(f: Fixture) -> void:
	f.units[0].cell = Vector2i(4, 4)
	f.units[1].cell = Vector2i(0, 0)
	f.units[2].cell = Vector2i(0, 9)
	f.units[3].cell = Vector2i(5, 4)
	f.turns.end_turn()
	f.turns.end_turn()
	f.turns.end_turn()


func _test_reactions() -> void:
	var f: Fixture = _fixture()
	_enemy_archer(f)
	var asked: Array[String] = []
	f.actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		asked.append(kind)
		_check(f.actions.busy and not f.actions.can_move(f.units[3], Vector2i(6, 4)), "반응 대기 중 새 동작 잠금")
		f.actions.resolve_reaction(true)
	)
	f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(f.units[0], 1, "opportunity"))
	await f.actions.move_to(f.units[3], Vector2i(6, 4))
	_check(asked == ["opportunity"] and f.units[0].reaction_left == 0, "아군 기회 공격은 물어보고 반응 소비")
	_check(f.units[3].cell == Vector2i(6, 4) and f.units[3].movement_left == 5, "빗나가면 이동 계속")
	_check(not f.actions.busy and f.actions.pending_reactor == null, "반응 종료 후 대기 해제")
	f.actions.dice = _dice_for([10, 4], ScriptedDice.attack_sides(f.units[3]) + ScriptedDice.damage_sides(f.units[3]))
	await f.actions.attack(f.units[3], f.units[0])
	_check(asked.size() == 1 and f.units[0].hit_points < 11,
		"공격에 맞아도 반응을 묻지 않고 피해 적용")
	var skip: Fixture = _fixture()
	_enemy_archer(skip)
	skip.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void: skip.actions.resolve_reaction(false))
	await skip.actions.move_to(skip.units[3], Vector2i(6, 4))
	_check(skip.units[0].reaction_left == 1 and skip.units[3].cell == Vector2i(6, 4), "넘기기는 반응을 쓰지 않음")
	# 받침으로 끝나는 이름도 확인 창 문구에 맞는 조사를 붙인다 (#415).
	var barbarian: Fixture = _fixture()
	barbarian.units[0].cell = Vector2i(4, 4)
	barbarian.units[1].cell = Vector2i(0, 0)
	barbarian.units[2].cell = Vector2i(5, 4)
	barbarian.units[3].cell = Vector2i(0, 9)
	barbarian.turns.end_turn()
	barbarian.turns.end_turn()
	var prompts: Array[String] = []
	barbarian.actions.reaction_requested.connect(func(_kind: String, prompt: String) -> void:
		prompts.append(prompt)
		barbarian.actions.resolve_reaction(false)
	)
	await barbarian.actions.move_to(barbarian.units[2], Vector2i(6, 4))
	_check(barbarian.turns.current_unit == barbarian.units[2] and prompts.size() == 1
		and prompts[0].begins_with("전사 → 풋내기 야만인\n명중 ")
		and prompts[0].ends_with("반응 1 소모 · 내 턴이 끝나면 회복"), "기회 공격 확인 창에 누가 누구를 치는지와 쓰는 것: %s" % [prompts])
	var ranged: Fixture = _fixture()
	_enemy_archer(ranged)
	ranged.units[0].kind = CombatUnit.Kind.ARCHER
	await ranged.actions.move_to(ranged.units[3], Vector2i(6, 4))
	_check(ranged.units[0].reaction_left == 1, "궁수는 기회 공격 불가")
	var retreat: Fixture = _fixture()
	_enemy_archer(retreat)
	retreat.actions.use_self(retreat.units[3], "disengage")
	await retreat.actions.move_to(retreat.units[3], Vector2i(6, 4))
	_check(retreat.units[0].reaction_left == 1, "물러서며 쏘기 이동은 반응 안 함")
	var dead: Fixture = _fixture()
	_enemy_archer(dead)
	dead.units[3].hit_points = 1
	dead.actions.reaction_requested.connect(func(_kind: String, _prompt: String) -> void: dead.actions.resolve_reaction(true))
	dead.actions.dice = _dice_for([12, 1], ScriptedDice.attack_sides(dead.units[0], 1, "opportunity") + ScriptedDice.damage_sides(dead.units[0], "opportunity"))
	await dead.actions.move_to(dead.units[3], Vector2i(6, 4))
	_check(dead.units[3].hit_points == 0 and dead.units[3].cell == Vector2i(5, 4)
		and dead.units[3].movement_left == 6, "기회 공격으로 탈락하면 움직이기 전 칸에서 이동 중단")
	_check(dead.hits.size() == 1, "기회 공격 피해도 타격음 한 번")
	var automatic: Fixture = _fixture()
	automatic.actions.dice = _dice_for([11, 2], ScriptedDice.attack_sides(automatic.units[0]) + ScriptedDice.damage_sides(automatic.units[0]))
	await automatic.actions.attack(automatic.units[0], automatic.units[2])
	_check(automatic.units[2].reaction_left == 1 and automatic.units[2].hit_points == 6,
		"야만인은 반응 없이 아군 피해를 받음")


## 자기 턴에 받는 적 기회 공격은 묻지 않고 바로 피해를 준다.
func _test_own_turn_enemy_opportunity() -> void:
	var scene: PackedScene = load("res://scenes/combat/battle.tscn") as PackedScene
	var battle: Node2D = scene.instantiate() as Node2D
	battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, units)
	units[0].cell = Vector2i(4, 4)
	units[1].cell = Vector2i(0, 0)
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(0, 9)
	battle.call("_update_turn_ui")
	_check(units[1].hit_points == 9 and units[3].hit_points == 14,
		"실제 장면의 아군 궁수 HP는9, 적 궁수 HP는14")
	var asked: Array[String] = []
	var respond: Callable = func(kind: String, _prompt: String) -> void:
		asked.append(kind)
		actions.resolve_reaction(false)
	actions.reaction_requested.connect(respond)
	actions.dice = _dice_for([5, 2], ScriptedDice.attack_sides(units[2]) + ScriptedDice.damage_sides(units[2]))
	_check(await actions.move_to(units[0], Vector2i(3, 4)), "자기 턴 기회 공격 후 이동 완료")
	await process_frame
	_check(asked.is_empty() and units[2].reaction_left == 0, "적 기회 공격은 자동이며 반응 소비")
	_check(units[0].hit_points == 6 and units[0].reaction_left == 1,
		"명중한 기회 공격은 묻지 않고 피해 4+1을 주며 아군 반응을 쓰지 않음")
	_check(units[0].cell == Vector2i(3, 4) and units[0].movement_left == 2
		and units[0].action_left == 1 and units[0].bonus_action_left == 1,
		"기회 공격 뒤 이동1만 소비하고 행동·보조 행동 유지")
	_check(not hud.reaction_dialog.visible and not actions.busy
		and actions.pending_reactor == null and not hud.end_button.disabled,
		"자기 턴 기회 공격 후 창 없이 입력 잠금 해제")
	actions.reaction_requested.disconnect(respond)
	battle.queue_free()
	await process_frame


func _test_isometric_surface() -> void:
	var map: CombatMap = CombatMap.new()
	var grid: CombatGrid = CombatGrid.new()
	map.build_grid(grid, load("res://scenes/combat/floor_tiles.tres") as TileSet)
	var origin: Vector2 = map.map_to_surface(Vector2i.ZERO)
	_check(map.map_to_surface(Vector2i(1, 0)) - origin == Vector2(16, 8)
		and map.map_to_surface(Vector2i(0, 1)) - origin == Vector2(-16, 8),
		"사각 논리 격자의 두 축은 화면에서32×16 마름모의 대각 방향")
	var cell: Vector2i = Vector2i(4, 4)
	var center: Vector2 = map.map_to_surface(cell)
	_check(map.surface_to_map(center) == cell
		and map.surface_to_map(center + Vector2(12, 6)) != cell,
		"마름모 중심은 해당 칸이고 바깥 모서리는 같은 칸으로 선택하지 않음")
	var matched: int = 0
	for y: int in range(10):
		for x: int in range(10):
			var target: Vector2i = Vector2i(x, y)
			if map.surface_to_map(map.map_to_surface(target)) == target:
				matched += 1
	_check(matched == 100, "평면100칸의 마름모 중심을 모두 올바른 논리 칸으로 선택")
	# #735: 앞 칸의 키 큰 장식(나무·집) 픽셀이 뒤 칸 마름모에 걸쳐도 뒤 칸 클릭을 가로채지 않는다.
	var scenery_stage: CombatStage = CombatStage.new()
	scenery_stage.scenery = {Vector2i(5, 5): "tree", Vector2i(2, 2): "cottage", Vector2i(6, 2): "ruin_wall"}
	var scenery_grid: CombatGrid = CombatGrid.new()
	scenery_grid.blocked_cells = scenery_stage.get_blocked_cells()
	var crate_prop: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(7, 2), "crate")
	var rock_prop: CombatGrid.Prop = CombatGrid.Prop.new(Vector2i(8, 2), "rock")
	map.build_grid(scenery_grid, load("res://scenes/combat/floor_tiles.tres") as TileSet, scenery_stage)
	map.show_props([crate_prop, rock_prop])
	_check(map.surface_to_map(map.map_to_surface(Vector2i(4, 4))) == Vector2i(4, 4),
		"앞 나무 스프라이트가 뒤 칸 마름모에 걸쳐도 뒤 칸 윗면 클릭은 뒤 칸을 돌려줌")
	_check(map.surface_to_map(map.map_to_surface(Vector2i(1, 1))) == Vector2i(1, 1),
		"앞 집 스프라이트가 뒤 칸 마름모에 걸쳐도 뒤 칸 윗면 클릭은 뒤 칸을 돌려줌")
	var half_tile: Vector2 = Vector2(map.tile_set.tile_size) / 2.0
	var outside_front: int = 0
	var checked_markers: Array[Node2D] = []
	checked_markers.append_array(map._blocked_markers)
	checked_markers.append_array(map._prop_markers)
	for marker: Node2D in checked_markers:
		var marker_cell: Vector2i = (marker.get_meta("prop") as CombatGrid.Prop).cell if marker.has_meta("prop") else marker.get_meta("cell") as Vector2i
		var sprite: Sprite2D = marker.get_node("Sprite") as Sprite2D
		var image: Image = sprite.texture.get_image()
		var rel_origin: Vector2 = marker.position + sprite.position - map.map_to_surface(marker_cell)
		for py: int in range(image.get_height()):
			for px: int in range(image.get_width()):
				if image.get_pixel(px, py).a <= 0.0:
					continue
				var rel: Vector2 = rel_origin + (Vector2(px, py) + sprite.offset) * sprite.scale
				if rel.y > half_tile.y - absf(rel.x) * (half_tile.y / half_tile.x):
					outside_front += 1
	_check(checked_markers.size() == 5 and outside_front == 0,
		"배치된 사물·장식 5종의 실제 픽셀이 자기 점유 마름모 앞쪽 변을 넘지 않음")
	map.free()


func _test_scene_input() -> void:
	var scene: PackedScene = load("res://scenes/combat/battle.tscn") as PackedScene
	var battle: Node2D = scene.instantiate() as Node2D
	battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var units: Array[CombatUnit] = battle.get("units")
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, units)
	var destination: Vector2i = Vector2i(1, 6)
	var screen: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(destination)
	await _click(screen, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == Vector2i(1, 4) and not ((battle.get("selection") as CombatSelection).preview_path as Array).is_empty(), "이동 첫 클릭은 미리보기")
	await _click(screen, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == destination and units[0].movement_left == 1, "이동 두 번째 클릭 실행")
	units[2].cell = Vector2i(2, 6)
	battle.call("_update_turn_ui")
	actions.dice = _dice_for([1], ScriptedDice.attack_sides(units[0]))
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(units[2].cell)
	await _click(point)
	_check(units[0].action_left == 1 and (battle.get("selection") as CombatSelection).preview_target == units[2], "공격 첫 클릭은 피해·자원 소비 없음")
	await _click(point)
	_check(units[0].action_left == 0 and units[2].hit_points == 12, "공격 두 번째 클릭과 빗나감 처리")
	actions.dice = _dice_for([4], [12])
	hud.action_selected.emit("holy_veil")
	_check(units[0].shield_points == 0 and units[0].bonus_action_left == 1, "자기 대상 동작 첫 클릭은 선택만")
	hud.action_selected.emit("holy_veil")
	_check(units[0].shield_points == 7 and units[0].bonus_action_left == 0, "자기 대상 동작 두 번째 클릭 실행")
	_check("성스러운 장막" in hud.message_label.text, "실행 결과 화면 피드백")
	turns.end_turn()
	turns.end_turn()
	_check(units[0].get_ability_sides(CombatUnit.Ability.STRENGTH) == 20
		and units[2].get_ability_sides(CombatUnit.Ability.STRENGTH) == 10,
		"실제 장면도 전사 힘d20과 풋내기 힘d10을 사용")
	actions.dice = _dice_for([1], ScriptedDice.attack_sides(units[0], 1, "opportunity"))
	actions.reaction_requested.connect(func(kind: String, _prompt: String) -> void:
		_check(kind == "opportunity" and hud.reaction_dialog.visible and hud.end_button.disabled
			and hud.reaction_dialog.get_ok_button().text == "공격",
			"실제 확인 창이 공격 버튼과 함께 뜨고 턴 종료가 잠김")
		hud.reaction_dialog.get_ok_button().pressed.emit()
	)
	_check(await actions.move_to(units[2], units[2].cell + Vector2i(1, 0)), "풋내기가 전사 주변 칸에서 벗어남")
	_check(units[0].reaction_left == 0 and actions.last_attack != null and actions.last_attack.faces == [1],
		"실제 확인 창의 공격 버튼이 반응 모델에 연결됨")
	_check(not hud.reaction_dialog.visible and not actions.busy, "확인 후 창과 입력 잠금 해제")
	battle.queue_free()
	await process_frame
	# 몸통에 가린 빈 칸과 겹친 유닛은 실제 입력으로 별도 확인한다.
	var overlap: Node2D = scene.instantiate() as Node2D
	overlap.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(overlap)
	overlap.set_process(false)
	overlap.call("start_battle")
	(overlap.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var overlap_units: Array[CombatUnit] = overlap.get("units")
	var overlap_turns: CombatTurns = overlap.get("turns") as CombatTurns
	var overlap_hud: CombatTurnHud = overlap.get_node("UI/TurnHud") as CombatTurnHud
	var overlap_map: TileMapLayer = overlap.get_node("Map") as TileMapLayer
	ScriptedDice.arrange_turns(overlap_turns, overlap_units, overlap_units)
	var hidden_cell: Vector2i = overlap_units[0].cell - Vector2i.ONE
	var hidden_local: Vector2 = overlap_map.map_to_surface(hidden_cell) + Vector2(5, 0)
	var hidden_screen: Vector2 = overlap_map.get_global_transform_with_canvas() * hidden_local
	_check(overlap_map.contains_surface(hidden_cell, hidden_local)
		and not overlap_map.contains_surface(overlap_units[0].cell, hidden_local),
		"빈 칸 입력점은 뒤 칸 마름모 안에 있고 앞 유닛 칸 마름모에는 포함되지 않음")
	await _click(hidden_screen, MOUSE_BUTTON_RIGHT)
	_check((overlap.get("selection") as CombatSelection).preview_cell == hidden_cell, "이동 모드에서 몸통 뒤 빈 마름모 칸 선택")
	await _click(hidden_screen, MOUSE_BUTTON_RIGHT)
	_check(overlap_units[0].cell == hidden_cell, "몸통에 가린 빈 칸 이동 실행")
	overlap_hud.action_selected.emit("attack")
	overlap_units[2].cell = Vector2i(4, 4)
	overlap_units[3].cell = Vector2i(5, 5)
	overlap.call("_update_turn_ui")
	# 평지에서 (5, 5) 유닛의 머리 픽셀이 (4, 4) 마름모에 걸쳐도, (4, 4) 마름모 클릭은 뒤 칸 유닛을 선택한다(#735).
	var rear_point: Vector2 = overlap_map.get_global_transform_with_canvas() * overlap_map.map_to_surface(overlap_units[2].cell)
	await _click(rear_point)
	_check((overlap.get("selection") as CombatSelection).preview_target == overlap_units[2],
		"앞 유닛 스프라이트가 뒤 칸 마름모에 걸쳐도 뒤 칸 마름모 클릭은 뒤 유닛을 선택")
	# 높은 앞 칸(높이 2)의 윗면 마름모가 뒤 칸(높이 0)과 겹치면 y-sort 앞쪽 유닛을 선택한다.
	var overlap_actions: CombatActions = overlap.get("actions") as CombatActions
	overlap_actions.grid.heights[Vector2i(5, 5)] = 2
	overlap_map.build_grid(overlap_actions.grid, overlap.stages[0].tile_set, overlap.stages[0])
	(overlap.get("selection") as CombatSelection).clear_preview()
	overlap.call("_update_turn_ui")
	var shared_local: Vector2 = overlap_map.map_to_surface(overlap_units[2].cell)
	_check(overlap_map.contains_surface(overlap_units[2].cell, shared_local)
		and overlap_map.contains_surface(overlap_units[3].cell, shared_local),
		"높이 2 앞 칸과 평지 뒤 칸의 윗면 마름모가 같은 화면 좌표를 공유")
	await _click(overlap_map.get_global_transform_with_canvas() * shared_local)
	_check((overlap.get("selection") as CombatSelection).preview_target == overlap_units[3],
		"겹친 윗면 마름모는 y-sort 앞쪽 유닛 선택")
	overlap.queue_free()
	await process_frame


func _test_scene_ally_shove() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var map: CombatMap = battle.get_node("Map") as CombatMap
	ScriptedDice.arrange_turns(turns, units, units)
	units[1].cell = Vector2i(2, 4)
	battle.call("_update_turn_ui")
	actions.dice = _dice_for([], [])
	hud.action_selected.emit("shove")
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(units[1].cell)
	await _click(point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[1]
		and units[0].bonus_action_left == 1 and turns.current_unit == units[0],
		"실제 아군 칸 첫 클릭은 조작 유닛을 바꾸지 않고 밀치기 미리보기")
	_check("밀치기 확률 100%\n밀치는 방향: 오른쪽 아래" in hud.preview_label.text, "아군 밀치기도 같은 방향 표시와 판정 없는 확률 안내")
	actions.grid.pits.append(Vector2i(3, 4))
	battle.call("_update_turn_ui")
	_check("밀치는 방향: 오른쪽 아래\n낙사" in hud.preview_label.text, "밀치기 안내는 방향 다음에 낙사를 경고한다")
	actions.grid.pits.erase(Vector2i(3, 4))
	battle.call("_update_turn_ui")
	await _click(point)
	_check(units[1].cell == Vector2i(3, 4) and units[0].bonus_action_left == 0
		and units[1].movement_left == 4 and turns.current_unit == units[0],
		"실제 아군 칸 두 번째 클릭은 무판정 밀치기를 실행")
	point = map.get_global_transform_with_canvas() * map.map_to_surface(units[1].cell)
	await _click(point)
	_check((battle.get("selection") as CombatSelection).preview_target == null
		and units[0].action_left == 1 and units[1].hit_points == 9,
		"기본 공격에서 아군 칸 클릭은 계속 공격을 취소")
	battle.queue_free()
	await process_frame


func _test_isometric_unit_occlusion() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.heights = {Vector2i(5, 5): 4}
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var map: CombatMap = battle.get_node("Map") as CombatMap
	units[1].cell = Vector2i(1, 4)
	units[2].cell = Vector2i(4, 4)
	ScriptedDice.arrange_turns(turns, units, units)
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(units[2].cell)
	await _click(point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[2]
		and units[1].action_left == 1 and units[2].hit_points == 12,
		"높은 지형에 몸통이 가려져도 사거리 안 적의 칸 마름모를 눌러 공격 미리보기")
	(battle.get("actions") as CombatActions).dice = _dice_for([1], ScriptedDice.attack_sides(units[1]))
	await _click(point)
	_check(units[1].action_left == 0 and units[2].hit_points == 12,
		"가린 적의 두 번째 클릭도 원거리 공격을 실행하고 행동 1 소비")
	(battle.get("actions") as CombatActions).grid.heights.clear()
	map.build_grid((battle.get("actions") as CombatActions).grid, stage.tile_set)
	ScriptedDice.arrange_turns(turns, units, units)
	turns.select_unit(units[1])
	(battle.get("selection") as CombatSelection).clear_preview()
	battle.call("_update_turn_ui")
	await _click(point)
	_check((battle.get("selection") as CombatSelection).preview_target == units[2]
		and units[1].action_left == 1 and units[2].hit_points == 12,
		"가리는 지형이 없어지면 같은 화면 위치의 유닛을 미리보기")
	battle.queue_free()
	await process_frame


func _test_terrain_hidden_unit_outline() -> void:
	# 종류, 앞 칸, 앞 칸 바닥 높이, 그림이 못 가리는 몸통 px. 바위·상자·오두막은 새끼 거미의 가장 바깥 다리 끝이 그림 밖으로 나온다(#912). 바위는 #959 재처리로 실루엣이 7px 줄어 1px 더 보인다. #1014 새 새끼 거미(몸통 122px)는 바위 뒤에서 15px, 나무 잎 틈으로 4px가 보인다.
	for config: Array in [["rock", Vector2i(6, 4), 1, 15], ["crate", Vector2i(6, 4), 1, 13],
			["ruin_wall", Vector2i(6, 4), 2, 0], ["tree", Vector2i(6, 4), 0, 4], ["cottage", Vector2i(5, 4), 1, 1]]:
		var kind: String = config[0]
		var front: Vector2i = config[1]
		var stage: CombatStage = (load("res://scenes/combat/stages/act2_stage1.tres") as CombatStage).duplicate() as CombatStage
		var heights: Dictionary[Vector2i, int] = stage.heights.duplicate()
		var scenery: Dictionary[Vector2i, String] = stage.scenery.duplicate()
		var footprint: Vector2i = CombatStage.SCENERY_SIZE.get(kind, Vector2i.ONE)
		for y: int in range(footprint.y):
			for x: int in range(footprint.x):
				heights[front + Vector2i(x, y)] = config[2]
		var props: Array[Vector2i] = [front]
		var none: Array[Vector2i] = []
		stage.heights = heights
		stage.rock_cells = props if kind == "rock" else none
		stage.crate_cells = props if kind == "crate" else none
		if CombatStage.SCENERY_SIZE.has(kind):
			scenery[front] = kind
		stage.scenery = scenery
		var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
		battle.stages[0] = stage
		root.add_child(battle)
		battle.set_process(false)
		battle.call("start_battle")
		(battle.get_node("Camera") as CombatCamera).set_process(false)
		await process_frame
		var units: Array[CombatUnit] = battle.get("units")
		var map: CombatMap = battle.get_node("Map") as CombatMap
		var actions: CombatActions = battle.get("actions") as CombatActions
		var selection: CombatSelection = battle.get("selection") as CombatSelection
		var archer: CombatUnit = units[1]
		var spider: CombatUnit = units[2]
		archer.cell = Vector2i(2, 3)
		spider.cell = Vector2i(5, 3)
		ScriptedDice.arrange_turns(battle.get("turns") as CombatTurns, [archer, spider], [archer, spider])
		battle.call("_update_turn_ui")
		await process_frame
		var sprite: AnimatedSprite2D = spider.get("_sprite") as AnimatedSprite2D
		var frame_image: Image = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_image()
		var body: Array[Vector2] = []
		var hidden: Array[Vector2] = []
		for y: int in range(-40, 8):
			for x: int in range(-24, 25):
				var point: Vector2 = Vector2(x, y)
				var pixel: Vector2i = Vector2i(((point - Vector2(0, spider.floor_offset_y + spider.body_offset_y))
					/ sprite.scale - sprite.offset).floor())
				if Rect2i(Vector2i.ZERO, frame_image.get_size()).has_point(pixel) and frame_image.get_pixelv(pixel).a > 0.0:
					body.append(point)
					if map.occludes(spider.cell, map.to_local(spider.to_global(point))):
						hidden.append(point)
		_check(spider.kind == CombatUnit.Kind.SPIDERLING and not body.is_empty()
			and hidden.size() >= body.size() - (config[3] as int), "%s 뒤 새끼 거미의 몸통이 가려짐" % kind)
		_check(spider.is_occluded and (spider.get("_silhouette") as Sprite2D).visible,
			"%s에 몸통이 가린 유닛은 팀색 윤곽을 표시" % kind)
		_check(((spider.get("_silhouette") as Sprite2D).material as ShaderMaterial).get_shader_parameter("fill_alpha") > 0.0
			and not (map.get("_unit_markers") as Array).is_empty(), "가린 몸통의 채움과 발밑 위치를 표시")
		var faded: bool = false
		for marker: Node2D in (map.get("_blocked_markers") as Array) + (map.get("_prop_markers") as Array):
			faded = faded or marker.modulate.a < 1.0
		_check(faded, "가리는 사물만 옅게 표시하고 지형은 윤곽·발밑으로 보완")
		if hidden.is_empty():
			battle.queue_free()
			await process_frame
			continue
		var click: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(spider.cell)
		await _click(click)
		_check(selection.preview_target == spider and selection.preview_prop == null and archer.action_left == 1,
			"%s에 가린 유닛 칸 마름모 첫 좌클릭은 공격 미리보기" % kind)
		actions.dice = _dice_for([1], ScriptedDice.attack_sides(archer))
		await _click(click)
		var placed: Array[CombatGrid.Prop] = actions.get_props()
		_check(archer.action_left == 0 and (placed.is_empty() or (placed[0].cell == front and placed[0].hit_points == 6)),
			"%s에 가린 유닛 칸 마름모 두 번째 좌클릭은 유닛 공격이며 사물은 그대로" % kind)
		if kind == "rock":
			await _check_rock_around_hidden_unit(battle, placed[0])
		battle.queue_free()
		await process_frame


func _check_rock_around_hidden_unit(battle: Node2D, rock: CombatGrid.Prop) -> void:
	var units: Array[CombatUnit] = battle.get("units")
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var actions: CombatActions = battle.get("actions") as CombatActions
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	var spider: CombatUnit = units[2]
	# 바위 칸(6, 4) 높이 1의 윗면 마름모 중 뒤 유닛 칸(5, 3)과 겹치지 않는 아래 절반을 누르면 바위를 선택한다.
	var rock_only: Vector2 = map.map_to_surface(rock.cell) + Vector2(0, 4)
	_check(map.prop_at_point(rock_only) == rock and not map.contains_surface(spider.cell, rock_only),
		"바위 칸 마름모의 앞쪽 영역은 뒤 유닛 칸과 겹치지 않음")
	selection.clear_preview()
	await _click(map.get_global_transform_with_canvas() * rock_only)
	_check(selection.preview_prop == rock, "가린 유닛 칸 밖의 바위 마름모는 계속 바위를 선택")
	# 두 칸 마름모가 겹치는 지점에서는 동작이 없는 가린 아군보다 앞 바위를 우선한다.
	var warrior: CombatUnit = units[0]
	spider.cell = Vector2i(9, 9)
	warrior.cell = Vector2i(5, 3)
	selection.clear_preview()
	battle.call("_update_turn_ui")
	var shared: Vector2 = map.map_to_surface(warrior.cell) + Vector2(0, 4)
	_check(warrior.is_occluded and not spider.is_occluded
		and map.contains_surface(warrior.cell, shared) and map.prop_at_point(shared) == rock,
		"바위 뒤로 옮긴 아군도 윤곽을 표시하고 겹침 지점은 두 칸 마름모에 모두 포함됨")
	await _click(map.get_global_transform_with_canvas() * shared)
	_check(selection.preview_prop == rock, "동작이 없는 가린 아군 칸보다 앞 바위 선택을 우선")
	actions.grid.props.erase(rock)
	battle.call("_update_turn_ui")
	_check(not warrior.is_occluded, "바위가 사라진 같은 화면 갱신에서 윤곽을 해제")


func _test_jump_path() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	_check(f.actions.grid.jump_path(actor, Vector2i(4, 6)) == [Vector2i(4, 5), Vector2i(4, 6)],
		"평지 점프는 출발에서2칸 떨어진 착지까지 선택한 경로를 공개 질의로 반환")


func _test_jump_height_path() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var destination: Vector2i = Vector2i(4, 6)
	var middle: Vector2i = Vector2i(4, 5)
	f.actions.grid.heights[destination] = 3
	_check(f.actions.grid.jump_path(actor, destination).is_empty(), "점프 착지 상승3은 금지")
	f.actions.grid.heights[destination] = 2
	_check(f.actions.grid.jump_path(actor, destination) == [middle, destination], "점프 착지 상승2는 허용")
	f.actions.grid.heights[destination] = 0
	f.actions.grid.heights[middle] = 2
	_check(f.actions.grid.jump_path(actor, destination) == [Vector2i(5, 5), destination],
		"중간 칸 하나가 상승2면 조건을 만족하는 다른 중간 칸으로 건너뜀")
	f.actions.grid.heights[Vector2i(3, 5)] = 2
	f.actions.grid.heights[Vector2i(5, 5)] = 2
	_check(f.actions.grid.jump_path(actor, destination).is_empty(), "점프 중간 바닥 후보가 모두 상승2면 최종Q12에 따라 금지")
	f.actions.grid.heights[middle] = 99
	f.actions.grid.pits = [middle]
	_check(f.actions.grid.jump_path(actor, destination) == [middle, destination],
		"중간 낭떠러지는 바닥 높이가 없으므로 가상 높이를 비교하지 않고 통과")
	f.actions.grid.pits = [destination]
	_check(f.actions.grid.jump_path(actor, destination).is_empty(), "낭떠러지에는 점프 착지 금지")


func _test_jump_routes() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	# (4, 4)에서 (5, 6)의 중간 칸 후보는 (4, 5)와 (5, 5) 둘이다.
	var destination: Vector2i = Vector2i(5, 6)
	f.units[2].cell = Vector2i(9, 0)
	_check(f.actions.grid.jump_path(actor, destination) == [Vector2i(4, 5), destination],
		"두 최단 경로가 열리면 상하좌우 먼저인 이웃 순서의 첫 경로 선택")
	f.actions.grid.blocked_cells = [Vector2i(4, 5)]
	_check(f.actions.grid.jump_path(actor, destination) == [Vector2i(5, 5), destination],
		"첫 경로가 막히면 두 번째 열린 경로 선택")
	f.actions.grid.blocked_cells.append(Vector2i(5, 5))
	_check(f.actions.grid.jump_path(actor, destination).is_empty(), "두 경로가 모두 막히면 점프 거부")
	f.actions.grid.blocked_cells.clear()
	f.units[1].cell = Vector2i(4, 5)
	_check(f.actions.grid.jump_path(actor, destination) == [Vector2i(5, 5), destination],
		"아군 점유 중간 칸은 건너뛰지 않고 다른 열린 경로 선택")
	f.units[1].hit_points = 0
	_check(f.actions.grid.jump_path(actor, destination) == [Vector2i(4, 5), destination],
		"전투 불능 유닛은 점프 중간 칸을 점유하지 않음")
	f.actions.grid.heights[Vector2i(5, 4)] = 2
	_check(f.actions.grid.jump_path(actor, Vector2i(5, 4)) == [Vector2i(5, 4)]
		and f.actions.jump_cells(actor).get(Vector2i(5, 4), -1) == 3,
		"옆 칸 높이2 점프는 중간 칸 없이 이동3 소비")
	_check(f.actions.grid.jump_path(actor, actor.cell).is_empty()
		and f.actions.grid.jump_path(actor, Vector2i(7, 4)).is_empty()
		and f.actions.grid.jump_path(actor, Vector2i(-1, 4)).is_empty(), "같은 칸·거리3·맵 밖 점프 거부")


## 대각 이동 검사용 판. 아군 전사(4, 4)만 두고 나머지는 구석으로 치운다.
func _open_fixture() -> Fixture:
	var f: Fixture = _fixture()
	f.units[1].cell = Vector2i(0, 9)
	f.units[2].cell = Vector2i(9, 0)
	f.units[3].cell = Vector2i(9, 9)
	return f


## 모서리 규칙(diagonal.md 1-1): 대각선 한 칸의 두 옆 칸이 모두 벽·물체일 때만 걷기와 근접 공격을 막는다. 유닛과 높이는 막지 않는다.
func _test_corner_rule() -> void:
	var destination: Vector2i = Vector2i(5, 5)
	# 가로 옆 칸 (5, 4), 세로 옆 칸 (4, 5), 통과 여부.
	for scenario: Array in [["", "", true], ["wall", "", true], ["", "wall", true], ["crate", "", true], ["", "rock_wall", true],
		["wall", "wall", false], ["wall", "crate", false], ["rock", "wall", false], ["rock_wall", "rock_wall", false],
		["unit", "unit", true], ["wall", "unit", true], ["unit", "crate", true], ["high", "high", true], ["wall", "high", true]]:
		var f: Fixture = _open_fixture()
		var grid: CombatGrid = f.actions.grid
		var actor: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		var bystanders: Array[CombatUnit] = [f.units[1], f.units[3]]
		for index: int in range(2):
			var side: Vector2i = [Vector2i(5, 4), Vector2i(4, 5)][index]
			match scenario[index]:
				"":
					pass
				"wall":
					grid.blocked_cells.append(side)
				"unit":
					bystanders[index].cell = side
				"high":
					grid.heights[side] = 9
				_:
					f.actions.create_prop(side, scenario[index])
		var opened: bool = scenario[2]
		var label: String = "%s" % [scenario]
		_check(grid.is_corner_blocked(actor.cell, destination) == not opened
			and grid.is_corner_blocked(destination, actor.cell) == not opened
			and grid.are_surrounding(actor.cell, destination) == opened, "두 옆 칸이 모두 벽·물체일 때만 양쪽에서 모서리가 막힘: " + label)
		_check(f.actions.reachable_cells(actor).get(destination, -1) == (1 if opened else 3)
			and grid.path_to(actor, destination).size() == (1 if opened else 3),
			"모서리가 열리면 대각선으로 1칸, 막히면 바깥으로 3칸 돌아 걷기: " + label)
		target.cell = destination
		var preview: CombatChecks.AttackPreview = grid.attack_preview(actor, target)
		_check(f.actions.can_target(actor, target, "attack") == opened and preview.in_range == opened
			and preview.range_reason == ("" if opened else "벽 모서리가 막힘") and grid.leaves_reach(target, actor.cell, actor.cell * 2 - destination) == opened,
			"모서리가 막히면 근접 공격과 기회 공격이 닿지 않고 이유를 안내함: " + label)
		var before: int = target.hit_points
		f.actions.dice = _dice_for([20, 1], [20, 20]) if opened else _dice_for([], [])
		_check(await f.actions.attack(actor, target) == opened and target.hit_points == before - (6 if opened else 0)
			and actor.action_left == (0 if opened else 1), "대각선 근접 공격 실행도 모서리 규칙을 따르고 거부는 행동을 보존: " + label)
	var crate: Fixture = _open_fixture()
	var prop: CombatGrid.Prop = crate.actions.create_prop(destination, "crate")
	crate.actions.grid.blocked_cells = [Vector2i(5, 4)]
	_check(crate.actions.can_attack_prop(crate.units[0], prop), "옆 칸 하나만 막힌 대각선 상자는 공격 가능")
	crate.actions.grid.blocked_cells.append(Vector2i(4, 5))
	_check(not crate.actions.can_attack_prop(crate.units[0], prop), "모서리가 막힌 대각선 상자는 공격 불가")


## 대각선 한 칸도 이동력 1이고, 같은 비용의 경로는 상하좌우를 먼저 훑은 쪽이 이긴다(diagonal.md 1-1).
func _test_diagonal_walk() -> void:
	var f: Fixture = _open_fixture()
	var grid: CombatGrid = f.actions.grid
	var actor: CombatUnit = f.units[0]
	var reachable: Dictionary[Vector2i, int] = f.actions.reachable_cells(actor)
	_check(reachable.size() == 48 and reachable[Vector2i(5, 5)] == 1 and reachable[Vector2i(7, 7)] == 3 and reachable[Vector2i(7, 5)] == 3
		and not reachable.has(Vector2i(8, 8)), "이동력3은 자기 칸을 뺀 7×7=48칸이고 대각선도 칸마다 이동1")
	for entry: Array in [[Vector2i(6, 5), Vector2i(5, 4)], [Vector2i(5, 6), Vector2i(4, 5)],
		[Vector2i(2, 5), Vector2i(3, 4)], [Vector2i(5, 2), Vector2i(4, 3)], [Vector2i(6, 6), Vector2i(5, 5)]]:
		_check(grid.path_to(actor, entry[0]) == [entry[1], entry[0]],
			"같은 비용이면 상하좌우 첫 걸음을 먼저, 대각선뿐이면 대각선으로 걸음: %s" % [entry])
	f.actions.dice = _dice_for([], [])
	_check(await f.actions.move_to(actor, Vector2i(6, 6)) and actor.cell == Vector2i(6, 6) and actor.movement_left == 1,
		"대각선 2칸 걷기는 이동2만 소비")


## 기회 공격(diagonal.md 1-2): 반응자의 주변을 벗어나는 걸음에만 발동하고, 주변 안에서 옮기거나 처음 들어올 때는 발동하지 않는다.
func _test_surrounding_opportunity() -> void:
	for scenario: Array in [[Vector2i(4, 4), Vector2i(4, 5), 0, "주변에서 다른 주변으로"], [Vector2i(4, 4), Vector2i(3, 4), 1, "상하좌우 주변에서 밖으로"],
		[Vector2i(4, 3), Vector2i(3, 2), 1, "대각선 주변에서 밖으로"], [Vector2i(3, 5), Vector2i(4, 5), 0, "밖에서 처음 주변으로"]]:
		var f: Fixture = _open_fixture()
		var actor: CombatUnit = f.units[0]
		var reactor: CombatUnit = f.units[2]
		actor.cell = scenario[0]
		actor.reaction_left = 0
		reactor.cell = Vector2i(5, 4)
		var expected: Array[Vector2i] = []
		if scenario[2] == 1:
			expected.append(scenario[0])
		_check(f.actions.move_opportunity_cells(actor, f.actions.grid.path_to(actor, scenario[1])) == expected,
			"기회 공격 경고는 벗어나는 걸음의 출발 칸에 표시: " + scenario[3])
		f.actions.dice = _dice_for([1], ScriptedDice.attack_sides(reactor)) if scenario[2] == 1 else _dice_for([], [])
		_check(await f.actions.move_to(actor, scenario[1]) and actor.cell == scenario[1]
			and reactor.reaction_left == 1 - scenario[2], "실제 걷기의 기회 공격도 벗어날 때만: " + scenario[3])
	var passing: Fixture = _open_fixture()
	passing.units[0].cell = Vector2i(3, 5)
	passing.units[2].cell = Vector2i(5, 4)
	var path: Array[Vector2i] = [Vector2i(4, 5), Vector2i(5, 5), Vector2i(5, 6)]
	_check(passing.actions.move_opportunity_cells(passing.units[0], path) == [Vector2i(5, 5)],
		"주변 칸을 지나가는 걷기는 마지막 주변 칸에 경고 표시")
	var cornered: Fixture = _open_fixture()
	cornered.units[2].cell = Vector2i(5, 5)
	cornered.actions.grid.blocked_cells = [Vector2i(5, 4), Vector2i(4, 5)]
	cornered.actions.dice = _dice_for([], [])
	_check(await cornered.actions.move_to(cornered.units[0], Vector2i(3, 4)) and cornered.units[2].reaction_left == 1,
		"벽 모서리로 막힌 대각선 적은 기회 공격을 하지 않음")


## 점프(diagonal.md 1-4): 거리 1의 8칸과 거리 2 고리 16칸에 착지하고, 대각선 구간에는 모서리 규칙을 적용한다.
func _test_jump_ring() -> void:
	var f: Fixture = _open_fixture()
	var grid: CombatGrid = f.actions.grid
	var actor: CombatUnit = f.units[0]
	var cells: Dictionary[Vector2i, int] = f.actions.jump_cells(actor)
	var counts: Array[int] = [0, 0, 0]
	for cell: Vector2i in cells:
		var separation: int = maxi(absi(cell.x - 4), absi(cell.y - 4))
		if separation in [1, 2] and cells[cell] == separation:
			counts[separation] += 1
	_check(counts == [0, 8, 16] and cells.size() == 24, "평지 점프는 거리1의 8칸과 거리2 고리 16칸이고 비용은 거리와 같음: %s" % [counts])
	grid.blocked_cells = [Vector2i(5, 4)]
	_check(grid.jump_path(actor, Vector2i(5, 5)) == [Vector2i(5, 5)] and grid.jump_path(actor, Vector2i(6, 6)) == [Vector2i(5, 5), Vector2i(6, 6)],
		"옆 칸 하나만 막히면 대각선 점프 가능")
	grid.blocked_cells = [Vector2i(5, 4), Vector2i(4, 5)]
	_check(grid.jump_path(actor, Vector2i(5, 5)).is_empty() and grid.jump_path(actor, Vector2i(6, 6)).is_empty()
		and not f.actions.jump_cells(actor).has(Vector2i(5, 5)), "출발 쪽 두 옆 칸이 모두 막히면 대각선 점프 불가")
	grid.blocked_cells = [Vector2i(6, 5), Vector2i(5, 6)]
	_check(grid.jump_path(actor, Vector2i(5, 5)) == [Vector2i(5, 5)] and grid.jump_path(actor, Vector2i(6, 6)).is_empty(),
		"착지 쪽 두 옆 칸이 모두 막혀도 그 대각선 구간으로는 점프 불가")


## 휩쓸기와 효시의 대각선 모양. 남동쪽 정면과 띠의 기본 모양은 전사·궁수 테스트가 본다.
func _test_diagonal_shapes() -> void:
	var grid: CombatGrid = _open_fixture().actions.grid
	var origin: Vector2i = Vector2i(4, 4)
	_check(grid.sweep_cells(origin, Vector2i(3, 5)) == [Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5), Vector2i(3, 4), Vector2i(3, 3)],
		"휩쓸기 남서 정면은 시계방향 5칸")
	_check(grid.sweep_cells(origin, Vector2i(3, 3)) == [Vector2i(3, 5), Vector2i(3, 4), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)],
		"휩쓸기 북서 정면은 시계방향 5칸")
	_check(grid.sweep_cells(origin, Vector2i(5, 3)) == [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(5, 4), Vector2i(5, 5)],
		"휩쓸기 북동 정면은 시계방향 5칸")
	grid.blocked_cells = [Vector2i(5, 4), Vector2i(4, 5)]
	_check(grid.sweep_cells(origin, Vector2i(5, 5)) == [Vector2i(5, 3), Vector2i(5, 5), Vector2i(3, 5)],
		"휩쓸기는 영역이라 모서리가 막힌 대각선 칸도 포함하고 막힌 칸만 뺌")
	grid.blocked_cells.clear()
	grid.map_size = Vector2i(8, 8)
	var archer: Vector2i = Vector2i(2, 2)
	# 대각선 세 줄: x − y가 0, 1, −1인 앞쪽 칸이 다섯씩이다.
	var diagonal: Array[Vector2i] = []
	for step: int in range(3, 8):
		diagonal.append_array([Vector2i(step, step), Vector2i(step, step - 1), Vector2i(step - 1, step)])
	_check(_same_cells(grid.band_cells(archer, Vector2i(3, 3)), diagonal) and diagonal.size() == 15,
		"효시 (1,1) 방향은 나란한 대각선 세 줄 15칸")
	for direction: Vector2i in CombatGrid.DIRECTIONS:
		var rows: Array[Vector2i] = []
		for step: int in range(1, 8):
			for side: int in [-1, 0, 1]:
				var cell: Vector2i = archer + direction * step + Vector2i(-direction.y, direction.x) * side
				if grid.is_inside(cell):
					rows.append(cell)
		_check(_same_cells(grid.band_cells(archer, archer + direction), rows), "효시 상하좌우 방향은 기존 3줄 띠: %s" % direction)
	# 규칙을 거리로 다시 셈한다: 겨눈 선에서 중심까지 1칸 이하이고 앞쪽인 칸.
	var mismatched: Array[Vector2i] = []
	var rays: int = 0
	for y: int in range(8):
		for x: int in range(8):
			var aim: Vector2i = Vector2i(x, y)
			if aim == archer:
				continue
			var heading: Vector2 = Vector2(aim - archer).normalized()
			var expected: Array[Vector2i] = []
			for cell_y: int in range(8):
				for cell_x: int in range(8):
					var gap: Vector2 = Vector2(cell_x, cell_y) - Vector2(archer)
					if gap.dot(heading) > 0.0001 and absf(gap.cross(heading)) <= 1.0001:
						expected.append(Vector2i(cell_x, cell_y))
			if not _same_cells(grid.band_cells(archer, aim), expected):
				mismatched.append(aim)
			var farther: Vector2i = archer + (aim - archer) * 2
			if grid.is_inside(farther):
				rays += 1
				_check(grid.band_cells(archer, farther) == grid.band_cells(archer, aim), "효시는 같은 선 위의 어느 칸을 눌러도 같은 띠: %s %s" % [aim, farther])
	_check(mismatched.is_empty() and rays > 0, "효시 띠는 모든 방향에서 겨눈 선 1칸 안의 앞쪽 칸: %s" % [mismatched])


func _same_cells(actual: Array[Vector2i], expected: Array[Vector2i]) -> bool:
	return actual.size() == expected.size() and expected.all(func(cell: Vector2i) -> bool: return cell in actual)


## 대각선 밀치기(diagonal.md 1-5): 대각선으로 밀고, 착지 칸 앞의 두 옆 칸이 모두 막히면 밀 수 없다.
func _test_diagonal_shove() -> void:
	for scenario: Array in [[[], true], [[Vector2i(6, 5)], true], [[Vector2i(5, 6)], true], [[Vector2i(6, 5), Vector2i(5, 6)], false]]:
		var f: Fixture = _open_fixture()
		var actor: CombatUnit = f.units[0]
		var target: CombatUnit = f.units[2]
		target.cell = Vector2i(5, 5)
		target.is_stunned = true
		f.actions.grid.blocked_cells.assign(scenario[0])
		f.actions.dice = _dice_for([], [])
		_check(f.actions.can_target(actor, target, "shove") == scenario[1] and f.actions.shove(actor, target) == scenario[1]
			and target.cell == (Vector2i(6, 6) if scenario[1] else Vector2i(5, 5)) and actor.bonus_action_left == (0 if scenario[1] else 1),
			"대각선 밀치기는 대각선으로 1칸 밀고, 착지 앞 두 옆 칸이 모두 막히면 거부하고 비용을 보존: %s" % [scenario])


func _test_blocked_cells() -> void:
	var f: Fixture = _fixture()
	var actor: CombatUnit = f.units[0]
	var middle: Vector2i = Vector2i(4, 5)
	var destination: Vector2i = Vector2i(4, 6)
	f.actions.grid.blocked_cells = [Vector2i(3, 5), middle, Vector2i(5, 5)]
	_check(f.actions.grid.jump_path(actor, destination).is_empty(), "중간 칸 후보가 모두 명시적 벽·장애물이면 점프 통과 금지")
	_check(not f.actions.can_move(actor, middle) and middle not in f.actions.grid.empty_bordering_cells(actor.cell),
		"막힌 칸은 걷기와 빈 인접 칸 질의에서도 제외")
	f.actions.grid.blocked_cells = [destination]
	_check(f.actions.grid.jump_path(actor, destination).is_empty()
		and f.actions.grid.path_to(actor, destination).is_empty(), "막힌 바닥에는 걷거나 점프 착지 금지")
	f.actions.grid.blocked_cells = [Vector2i(6, 4)]
	_check(not f.actions.grid.can_shove(actor, f.units[2]), "막힌 칸으로 밀치기 금지")
	f.actions.grid.blocked_cells = [Vector2i(4, 5), Vector2i(4, 3),
		Vector2i(5, 5), Vector2i(3, 5), Vector2i(3, 3), Vector2i(5, 3)]
	_check(f.actions.grid.pull_cells(actor, f.units[3]).is_empty(), "막힌 칸으로 끌기 금지")
	actor.kind = CombatUnit.Kind.MOTHER_SPIDER
	_check(not f.actions.can_use(actor, "spawn"), "점유 칸과 막힌 칸뿐이면 소환 거부")


func _test_jump_scene_input() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	var destination: Vector2i = Vector2i(1, 6)
	stage.pits = [Vector2i(1, 5)]
	stage.heights = {destination: 2}
	stage.blocked_cells = [Vector2i(2, 5)]
	# 비용4 점프는 이동력3인 전사 대신 이동력4인 궁수가 같은 출발 칸에서 한다.
	stage.ally_cells = [Vector2i(0, 5), Vector2i(1, 4)]
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var selection: CombatSelection = battle.get("selection") as CombatSelection
	ScriptedDice.arrange_turns(turns, units, [units[1], units[0], units[3], units[2]])
	var jumper: CombatUnit = units[1]
	turns.select_unit(jumper)
	actions.dice = _dice_for([], [])
	var button: Button = (hud.get("_actions") as Dictionary)["jump"] as Button
	_check(button.is_visible_in_tree() and not button.disabled, "실제 장면에 공용 점프 버튼 표시")
	button.pressed.emit()
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i(2, 5))
	await _click(point)
	_check(selection.selected_action == "jump" and selection.preview_path.is_empty()
		and jumper.movement_left == 4 and jumper.bonus_action_left == 1, "막힌 착지 클릭은 점프와 자원 보존")
	button.pressed.emit()
	point = map.get_global_transform_with_canvas() * map.map_to_surface(destination)
	await _click(point)
	_check(selection.selected_action == "jump" and selection.preview_path == [Vector2i(1, 5), destination]
		and jumper.cell == Vector2i(1, 4) and jumper.movement_left == 4,
		"첫 좌클릭은 낭떠러지를 넘는 선택 경로와 상승2 착지를 미리보기")
	_check(hud.preview_label.visible and hud.preview_label.text == "점프\n이동력 4\n좌클릭 한 번 더: 점프",
		"점프 미리보기는 비용만 보이고, 없는 기회 공격·낙하 위험은 적지 않음: " + hud.preview_label.text)
	await _click(map.get_global_transform_with_canvas() * map.map_to_surface(Vector2i.ZERO), MOUSE_BUTTON_RIGHT)
	_check(selection.selected_action == "move" and jumper.cell == Vector2i(1, 4)
		and jumper.movement_left == 4 and jumper.bonus_action_left == 1, "필드 우클릭은 점프를 그만두고 걸을 길을 보임, 비용 없음")
	button.pressed.emit()
	await _click(point)
	await _click(point)
	_check(jumper.cell == destination and jumper.movement_left == 0 and jumper.bonus_action_left == 0
		and selection.selected_action == "attack" and selection.preview_path.is_empty(),
		"같은 착지 두 번째 좌클릭은 점프 비용만 쓰고 기본 공격으로 복귀")
	_check(jumper.position + Vector2(0, jumper.floor_offset_y) == map.map_to_surface(destination),
		"점프 실행 후 표시한 발 위치는 착지 표면과 일치")
	battle.queue_free()
	await process_frame


## 점프 미리보기(#600): 출발 칸이나 착지 칸이 기름이면 걷기와 같은 미끌거림 안내를 보인다. 넘어가는 중간 칸은 굴리지 않아 안내하지 않는다.
func _test_jump_slip_note() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	var destination: Vector2i = Vector2i(1, 6)
	stage.pits = [Vector2i(1, 5)]
	stage.heights = {destination: 2}
	stage.blocked_cells = [Vector2i(2, 5)]
	stage.ally_cells = [Vector2i(0, 5), Vector2i(1, 4)]
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var jumper: CombatUnit = units[1]
	ScriptedDice.arrange_turns(turns, units, [units[1], units[0], units[3], units[2]])
	turns.select_unit(jumper)
	actions.dice = _dice_for([], [])
	var button: Button = (hud.get("_actions") as Dictionary)["jump"] as Button
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(destination)
	var note: String = "기름 장판: 솜씨 내성 %d 이상" % CombatGrounds.SLIP_DC
	var cases: Array = [
		["기름이 없으면", [], false, false],
		["착지 칸이 기름이면", [destination], false, true],
		["출발 칸이 기름이면", [jumper.cell], false, true],
		["넘어가는 중간 칸만 기름이면", [Vector2i(1, 5)], false, false],
		["이번 턴에 이미 굴렸으면", [destination], true, false]]
	for entry: Array in cases:
		actions.grounds.clear()
		for cell: Vector2i in entry[1]:
			actions.grounds.add(jumper, cell, "oil")
		jumper.oil_slipped = entry[2]
		button.pressed.emit()
		await _click(point)
		_check(hud.preview_label.visible and "점프\n이동력" in hud.preview_label.text
			and (note in hud.preview_label.text) == entry[3],
			"점프 미리보기: %s 미끌거림 안내 %s: %s" % [entry[0], "있음" if entry[3] else "없음", hud.preview_label.text])
	battle.queue_free()
	await process_frame


func _test_jump_scene_animation() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	var origin: Vector2i = Vector2i(4, 4)
	var destination: Vector2i = Vector2i(4, 6)
	stage.ally_cells = [origin, Vector2i.ZERO]
	stage.heights = {origin: 3, Vector2i(5, 4): 2}
	stage.pits = [Vector2i(4, 5)]
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var actor: CombatUnit = units[0]
	var actions: CombatActions = battle.get("actions") as CombatActions
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	var map: CombatMap = battle.get_node("Map") as CombatMap
	units[2].cell = Vector2i(5, 4)
	units[3].cell = Vector2i(9, 9)
	ScriptedDice.arrange_turns(turns, units, [units[1], units[0], units[3], units[2]])
	turns.select_unit(actor)
	# 빗나간 기회 공격에 반격 창이 뜨지 않게 한다. 이 검사는 점프 연출만 본다.
	actor.reaction_left = 0
	actions.dice = _dice_for([1], ScriptedDice.attack_sides(units[2]))
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(destination)
	((hud.get("_actions") as Dictionary)["jump"] as Button).pressed.emit()
	await _click(point)
	_check("기회 공격 1명" in hud.preview_label.text and "낙하 피해 2" in hud.preview_label.text,
		"점프 미리보기는 실제 출발 칸 주변 반응과 최대HP11의 낙하 피해2 표시")
	var before: int = actor.hit_points
	var finished: Array[bool] = [false]
	_jump_scene(actions, actor, destination, finished)
	_check(actions.busy and not actor.is_moving and actor.cell == origin
		and actor.movement_left == 3 and actor.bonus_action_left == 1,
		"기회 공격 연출 중에는 점프 비용과 논리 원점을 유지한다")
	for frame: int in range(600):
		if actor.is_moving or finished[0]:
			break
		await process_frame
	_check(actions.busy and actor.is_moving and actor.cell == origin
		and actor.movement_left == 1 and actor.bonus_action_left == 0 and actor.hit_points == before,
		"기회 공격 생존 후 비용을 먼저 쓰고 논리 원점에서 점프 연출, 착지 피해 대기")
	hud.end_button.pressed.emit()
	hud.unit_selected.emit(units[1])
	_check(turns.current_unit == actor and not actions.can_use(actor, "jump"), "점프 중 턴 종료·아군 전환·중복 실행 잠금")
	await process_frame
	await process_frame
	await process_frame
	_check(actor.body_offset_y < 0 and actor.cell == origin and actor.hit_points == before,
		"공중 연출 중 몸은 떠 있고 중간 칸의 낙하·착지 효과 없음")
	while not finished[0]:
		await process_frame
	_check(actor.cell == destination and actor.hit_points == before - 2 and not actions.busy
		and not actor.is_moving and actor.body_offset_y == 0.0
		and actor.position + Vector2(0, actor.floor_offset_y) == map.map_to_surface(destination),
		"착지 후에만 낙하 피해와 논리 칸을 적용하고 표시·잠금 복구")
	battle.queue_free()
	await process_frame


func _jump_scene(actions: CombatActions, actor: CombatUnit, destination: Vector2i, finished: Array[bool]) -> void:
	await actions.jump_to(actor, destination)
	finished[0] = true


func _test_height_scene_input() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.heights = {Vector2i(1, 4): 1, Vector2i(1, 5): 2, Vector2i(3, 5): 4}
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	ScriptedDice.arrange_turns(turns, units, units)
	_check(actions.grid.height_at(Vector2i(1, 4)) == 1
		and not actions.can_move(units[0], Vector2i(3, 5)), "실제 스테이지 높이가 걷기 판정에 연결")
	_check(units[0].position + Vector2(0, units[0].floor_offset_y) == map.map_to_local(Vector2i(1, 4)) - Vector2(0, 8),
		"높이1 유닛의 발은16px 바닥의 절반인8px 위에 표시")
	var destination: Vector2i = Vector2i(1, 5)
	var point: Vector2 = map.get_global_transform_with_canvas() * (map.map_to_local(destination) - Vector2(0, 16))
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_cell == destination
		and units[0].cell == Vector2i(1, 4) and units[0].movement_left == 3,
		"높이2 바닥의 실제 표면 첫 클릭은 올바른 칸을 미리보기")
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == destination and units[0].movement_left == 2
		and units[0].position + Vector2(0, units[0].floor_offset_y) == map.map_to_local(destination) - Vector2(0, 16),
		"높이 표면 두 번째 클릭은 이동1과 도착 표시 높이를 일치")
	point = map.get_global_transform_with_canvas() * (map.map_to_local(Vector2i(3, 5)) - Vector2(0, 32))
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_path.is_empty()
		and units[0].cell == destination and units[0].movement_left == 2,
		"높이 차2의 바닥 표면 클릭도 이동·자원 소비 거부")
	point = map.get_global_transform_with_canvas() * (map.map_to_local(Vector2i(2, 4)) - Vector2(0, 4))
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check((battle.get("selection") as CombatSelection).preview_path.is_empty()
		and units[0].cell == destination and units[0].movement_left == 2,
		"앞 칸의 높은 옆면을 눌러도 가려진 뒤 칸을 선택하거나 이동하지 않음")
	(battle.get("progress") as CombatActProgress).stage_index = 1
	battle.call("_start_stage", true)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	_check(actions.grid.heights == battle.stages[1].heights
		and units[0].position == map.map_to_local(units[0].cell),
		"다음 실제 스테이지의 높이로 교체하고 fixture 높이를 이어받지 않음")
	battle.queue_free()
	await process_frame


func _test_blocked_scene_input() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	var blocked: Vector2i = Vector2i(2, 4)
	stage.blocked_cells = [blocked]
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var map: CombatMap = battle.get_node("Map") as CombatMap
	ScriptedDice.arrange_turns(turns, units, units)
	_check(actions.grid.blocked_cells == [blocked] and actions.grid.is_floor(blocked)
		and map.get_used_cells().size() == 100, "실제 스테이지의 막힌 칸은 바닥을 유지하고 판정에 연결")
	_check(map.has_node("BlockedCell") and (map.get_node_or_null("BlockedCell") as Node2D).visible,
		"막힌 바닥은 낭떠러지와 구분할 수 있는 표시를 유지")
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(blocked)
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == Vector2i(1, 4) and units[0].movement_left == 3
		and (battle.get("selection") as CombatSelection).preview_path.is_empty(),
		"막힌 바닥의 두 번 우클릭은 이동·자원을 소비하지 않음")
	(battle.get("progress") as CombatActProgress).stage_index = 1
	battle.call("_start_stage", true)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	_check(actions.grid.blocked_cells == battle.stages[1].get_blocked_cells() and not actions.grid.is_blocked(blocked)
		and map.get_used_cells().size() == 196, "다음 스테이지는 막힌 칸 fixture를 이어받지 않음")
	_check(not map.has_node("BlockedCell"), "다음 스테이지에서 막힌 칸 표시 정리")
	battle.queue_free()
	await process_frame


func _test_scene_fall_feedback() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.ally_cells = [Vector2i(1, 4), Vector2i(2, 4)]
	stage.heights = {Vector2i(1, 4): 2, Vector2i(2, 4): 3}
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var map: CombatMap = battle.get_node("Map") as CombatMap
	ScriptedDice.arrange_turns(turns, units, [units[1], units[0], units[3], units[2]])
	turns.select_unit(units[0])
	actions.dice = _dice_for([], [])
	var feedback_feet: Array[Vector2] = []
	var presentation: CombatPresentation = battle.get("presentation") as CombatPresentation
	presentation.child_entered_tree.connect(func(node: Node) -> void:
		if node is CombatPopup:
			feedback_feet.append(units[1].position + Vector2(0, units[1].floor_offset_y)))
	_check(actions.shove(units[0], units[1]) and units[1].cell == Vector2i(3, 4)
		and units[1].hit_points == 7 and units[0].bonus_action_left == 0,
		"실제 장면의3칸 낙하는 최대HP9 기준 고정 피해2와 밀치기 비용을 적용")
	var from: Vector2 = units[1].position + Vector2(0, units[1].floor_offset_y)
	_check(presentation.is_gliding(units[1]) and from != map.map_to_surface(Vector2i(3, 4)) and feedback_feet.is_empty(),
		"밀린 유닛은 떠난 칸에서 미끄러져 내려가고, 닿기 전에는 낙하 피해를 띄우지 않음")
	for _frame: int in range(600):
		if not feedback_feet.is_empty():
			break
		await process_frame
	_check(feedback_feet == [map.map_to_surface(Vector2i(3, 4))] and not presentation.is_gliding(units[1]),
		"실제 낙하 피해 피드백은 착지 바닥의 유닛 위치에서 발생: %s" % [feedback_feet])
	battle.queue_free()
	await process_frame


func _test_pit_scene_input() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	var pit: Vector2i = Vector2i(2, 4)
	stage.pits = [pit]
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var map: TileMapLayer = battle.get_node("Map") as TileMapLayer
	ScriptedDice.arrange_turns(turns, units, units)
	_check(actions.grid.pits == [pit] and not actions.can_move(units[0], pit)
		and map.get_used_cells().size() == 99 and pit not in map.get_used_cells(),
		"실제 낭떠러지 스테이지는 바닥을 그리지 않고 걷기도 금지")
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_local(pit)
	await _click(point, MOUSE_BUTTON_RIGHT)
	await _click(point, MOUSE_BUTTON_RIGHT)
	_check(units[0].cell == Vector2i(1, 4) and units[0].movement_left == 3
		and (battle.get("selection") as CombatSelection).preview_path.is_empty(),
		"보이는 낭떠러지의 두 번 우클릭은 이동·자원을 소비하지 않음")
	(battle.get("progress") as CombatActProgress).stage_index = 1
	battle.call("_start_stage", true)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	_check(actions.grid.pits.is_empty() and map.get_used_cells().size() == 196,
		"다음 실제 스테이지는 낭떠러지 fixture를 이어받지 않고 평면이 아니어도 바닥196칸(14×14) 복귀")
	battle.queue_free()
	await process_frame


func _test_pit_scene_victory() -> void:
	var battle: Node2D = (load("res://scenes/combat/battle.tscn") as PackedScene).instantiate() as Node2D
	var stage: CombatStage = (load("res://scenes/combat/stage.tres") as CombatStage).duplicate() as CombatStage
	stage.ally_cells = [Vector2i(4, 4), Vector2i(3, 4)]
	stage.pits = [Vector2i(6, 4)]
	battle.stages[0] = stage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, units)
	units[2].cell = Vector2i(5, 4)
	units[2].is_stunned = true
	actions.incapacitate(units[3])
	battle.call("_update_turn_ui")
	# 무굴림 밀치기가 끝난 뒤 승리 보상에만 별도의 RNG를 쓴다.
	actions.dice = _dice_for([], [])
	var reward_dice: CombatDice = CombatDice.new()
	reward_dice.seed = 321
	var use_reward_dice: Callable = func(message: String) -> void:
		if message == "밀치기: 성공":
			actions.dice = reward_dice
	actions.logged.connect(use_reward_dice)
	hud.action_selected.emit("shove")
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(units[2].cell)
	await _click(point)
	await _click(point)
	_check(actions.is_victory() and units[2].hit_points == 0 and not units[2].visible
		and hud.get_node("Result").visible and "낙사" in "\n".join(hud.log_lines()),
		"기절시킨 마지막 적을 실제 HUD·몸통 입력으로 밀면 낙사 로그와 승리 결과 표시")
	actions.logged.disconnect(use_reward_dice)
	battle.queue_free()
	await process_frame


## 충격 화살(#528 삭제) 대신 활 후려치기의 실제 두 번 클릭 경로.
func _test_scene_bow_bash() -> void:
	var scene: PackedScene = load("res://scenes/combat/battle.tscn") as PackedScene
	var battle: Node2D = scene.instantiate() as Node2D
	battle.stages[0] = load("res://scenes/combat/stage.tres") as CombatStage
	root.add_child(battle)
	battle.set_process(false)
	battle.call("start_battle")
	(battle.get_node("Camera") as CombatCamera).set_process(false)
	await process_frame
	var units: Array[CombatUnit] = battle.get("units")
	var turns: CombatTurns = battle.get("turns") as CombatTurns
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
	ScriptedDice.arrange_turns(turns, units, units)
	units[1].cell = Vector2i(3, 4)
	units[3].cell = Vector2i(3, 5)
	turns.select_unit(units[1])
	battle.call("_update_turn_ui")
	var buttons: Dictionary = hud.get("_actions")
	var bash_button: Button = buttons["bow_bash"] as Button
	_check(bash_button.visible and not bash_button.disabled, "실제 장면의 활 후려치기 버튼 활성화")
	bash_button.pressed.emit()
	var before_miss: int = units[3].hit_points
	# 솜씨 d20의 첫 면은 절대실패라 빗나간다.
	actions.dice = _dice_for([1], [20])
	var map: CombatMap = battle.get_node("Map") as CombatMap
	var point: Vector2 = map.get_global_transform_with_canvas() * map.map_to_surface(units[3].cell)
	await _click(point)
	_check(units[1].bonus_action_left == 1 and units[1].action_left == 1, "활 후려치기 미리보기는 자원 유지")
	await _click(point)
	_check(units[1].bonus_action_left == 0 and units[1].action_left == 1
		and units[3].hit_points == before_miss and units[3].cell == Vector2i(3, 5),
		"실제 두 번째 클릭의 활 후려치기 빗나감은 보조 행동만 소비")
	_check(bash_button.disabled, "실행 후 활 후려치기 비활성화")
	battle.queue_free()
	await process_frame


func _click(point: Vector2, button_index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var battle: Node2D
	for child: Node in root.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Node2D and child.has_node("Map") and child.has_node("UI/TurnHud"):
			battle = child as Node2D
		else:
			battle = child.get_node_or_null("Battle") as Node2D
		if battle != null and not battle.is_queued_for_deletion():
			break
	if battle == null:
		_check(false, "포인터 검사의 활성 전투 장면이 존재한다")
		return
	var already_busy: bool = (battle.get("actions") as CombatActions).busy
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = root.get_final_transform() * point
	event.global_position = event.position
	event.button_index = button_index
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame
	var actions: CombatActions = battle.get("actions") as CombatActions
	var hud: CombatTurnHud = battle.get("hud") as CombatTurnHud
	for frame: int in range(600):
		var moving: bool = false
		for unit: CombatUnit in battle.get("units"):
			moving = moving or unit.is_moving
		if not moving and not battle.has_node("Arrow") and (not actions.busy or already_busy or hud.reaction_dialog.visible):
			return
		await process_frame
	_check(false, "포인터 입력 후 연출이 제한 시간 안에 끝나지 않음")
