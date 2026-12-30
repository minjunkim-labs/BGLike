extends SceneTree
## 전투 자동 저장과 이어하기 (#281). 9개 스테이지를 같은 규칙의 입력으로 진행하며 저장한 모든 시점을
## 새 전투에 복원해 상태가 같은지, 이어서 같은 입력을 주면 같은 굴림과 상태가 이어지는지 검사한다.

## 스테이지마다 진행할 입력 단계 수. 보스 스테이지도 여러 라운드를 지난다.
const MonsterBaseline = preload("res://tests/monster_baseline.gd")
const MAX_STEPS: int = 140
const STAGE_COUNT: int = 9
## 저장 한 번(상태 수집과 파일 쓰기)의 허용 시간. 60fps 한 프레임이다.
const FRAME_USEC: int = 16_667
## 실제 연출을 켠 채로 빠르게 진행한다. 다시 실행이 연출만 바꾸는 상태(방향)도 같게 만드는지 본다.
const TIME_SCALE: float = 100.0
## 연출을 기다리는 프레임의 상한. 멈춘 전투가 검사를 끝없이 붙잡지 않게 한다.
const MAX_FRAMES: int = 20_000

## 여러 worktree가 같은 user://를 쓰므로 실행마다 폴더를 나눈다.
var directory: String = "user://tests/combat_save/%d" % OS.get_process_id()
var checks: int = 0
var failures: int = 0
var save_usec: Array[int] = []
## 스테이지마다 가장 빠른 저장 시간. 같은 저장을 되풀이하므로 이보다 느린 값은 기기 사정이 더해진 것이다.
var stage_best_usec: Array[int] = []
var save_bytes: Array[int] = []
## 아군이 반응에 답한 뒤 적 턴 중간에 저장한 스테이지 수.
var reaction_stages: int = 0
## CI는 스테이지를 나눠 동시에 돌린다(`-- 0/2`). 스테이지마다 시드와 전투가 따로라 나눠도 결과가 같다.
var shard: int = 0
var shard_count: int = 1


func _initialize() -> void:
	MonsterBaseline.apply()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty():
		var parts: PackedStringArray = args[0].split("/")
		var valid: bool = args.size() == 1 and parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int()
		shard = int(parts[0]) if valid else -1
		shard_count = int(parts[1]) if valid else 0
		if shard < 0 or shard >= shard_count:
			push_error("나눌 몫은 '번호/개수' 하나여야 함: %s" % " ".join(args))
			quit(1)
			return
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var previous_settings_path: String = GameSettings.path
	DirAccess.make_dir_recursive_absolute(directory)
	GameSave.path = directory + "/save.bin"
	GameSettings.path = directory + "/settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	# 1-1은 적이 많은 지금 배치로 돌린다. 첫 판용 배치의 저장은 combat_tutorial_test와 continue_test가 본다(#900).
	GameSettings.mark_first_stage_won()
	if shard == 0:
		await _test_autosave_switch()
	GameSave.autosave = true
	if shard == 0:
		await _test_format_state()
		await _test_party_level_state()
		await _test_oil_bottle_save()
		await _test_tree_save()
	for stage_index: int in range(STAGE_COUNT):
		if stage_index % shard_count == shard:
			await _test_stage(stage_index)
	# 흘려내기 제거(#423) 뒤 아군 반응은 기회 공격뿐이라 이 입력 규칙에서는 3-3에서만 생긴다.
	if (STAGE_COUNT - 1) % shard_count == shard:
		_check(reaction_stages >= 1, "아군 반응 답을 담은 적 턴 중간 저장을 복원함: %d" % reaction_stages)
	if shard == shard_count - 1:
		await _test_rejects_bad_saves()
	GameSave.autosave = false
	Engine.time_scale = 1.0
	GameSave.delete()
	for file: String in [GameSettings.path, GameSettings.path + ".tmp"]:
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(directory)
	GameSettings.path = previous_settings_path
	save_usec.sort()
	save_bytes.sort()
	if not save_usec.is_empty():
		var total: int = 0
		for usec: int in save_usec:
			total += usec
		print("Combat save cost: %d saves, avg %d us, median %d us, max %d us, size %d~%d bytes" % [
			save_usec.size(), total / save_usec.size(), save_usec[save_usec.size() / 2], save_usec.back(),
			save_bytes.front(), save_bytes.back()])
		# CI 기기의 디스크가 가끔 0.1초씩 멈추면 몇 번의 저장이 평균을 끌어올린다. 그래서 전체는 중앙값으로,
		# 한 스테이지만 느려진 경우는 스테이지별 가장 빠른 저장으로 판정한다.
		_check(save_usec[save_usec.size() / 2] < FRAME_USEC, "저장 비용의 중앙값이 한 프레임보다 짧음")
		_check(stage_best_usec.max() < FRAME_USEC,
			"모든 스테이지에서 가장 빠른 저장이 한 프레임보다 짧음: %s" % str(stage_best_usec))
	print("Combat save: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## 게임 장면 하나. 아군에게 장비·가방·물약을 주고 stage_index 스테이지를 새로 시작한다. -1이면 1-1 그대로 둔다.
func _battle(stage_index: int) -> Node2D:
	var main: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var battle: Node2D = main.get_node("Battle") as Node2D
	battle.set_process(false)
	battle.call("start_battle")
	if stage_index < 0:
		return battle
	var loot: CombatLoot = battle.get("loot")
	var party: Array[CombatUnit] = battle.get("party")
	var weapon: Dictionary = loot.make_item("trial_weapon", {"attack_bonus": 1, "damage_bonus": 2})
	var armor: Dictionary = loot.make_item("trial_armor", {"defense_bonus": 1, "max_hit_points": 3})
	loot.receive(party[0], weapon)
	loot.receive(party[1], armor)
	loot.bag.append(loot.make_item("healing_potion"))
	party[0].potions.assign(["healing_potion", "oil_bottle"])
	(battle.get("progress") as CombatActProgress).stage_index = stage_index
	battle.call("_start_stage", true)
	battle.call("start_battle")
	# 같은 시드로 이니셔티브와 굴림을 정해 검사가 늘 같은 진행을 거친다.
	var dice: CombatDice = CombatDice.new()
	dice.seed = 281 + stage_index
	(battle.get("turns") as CombatTurns).start(battle.get("units"), dice)
	(battle.get("actions") as CombatActions).dice.seed = 281 + stage_index
	# 지금 게임에는 장판을 만드는 적이 없다. 아군 발밑에 깔아 장판 위의 저장을 만든다.
	var actions: CombatActions = battle.get("actions")
	var source: CombatUnit = actions.units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	actions.grounds.add(source, party[0].cell, "fog", 8)
	_check(actions.create_ground(source, party[1].cell, "burn"), "검사용 장판 생성")
	return battle


func _free(battle: Node2D) -> void:
	battle.get_parent().queue_free()
	await process_frame


## 형식 3의 DC·장비·이니셔티브를 실제 상태에서 저장하고 그대로 복원한다.
func _test_format_state() -> void:
	var battle: Node2D = _battle(0)
	var actions: CombatActions = battle.get("actions")
	var party: Array[CombatUnit] = battle.get("party")
	var source: CombatUnit = actions.units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	_check(actions.apply_status(source, party[0], "poison") and actions.apply_status(source, party[1], "burn"),
		"형식 3 검사용 독·화상 부여")
	var state: Dictionary = battle.call("combat_state")
	_check(state.grounds.size() == 2 and state.grounds.all(func(ground: Array) -> bool:
		return ground.size() == 6 and ground[5] == (8 if ground[2] == "fog" else 0)),
		"장판은 여섯 값에 독안개 DC 8·화상 DC 0을 저장")
	_check(state.units[0].statuses == [["poison", actions.units.find(source), 4, 4]]
		and state.units[1].statuses == [["burn", actions.units.find(source), 2, 0]],
		"상태 이상은 부여한 장판의 독 DC 4·화상 DC 0을 저장")
	_check(state.units[1].armor.stats == {"defense_bonus": 1, "max_hit_points": 3}, "방어 장비는 방어 가산으로 저장")
	for index: int in range(actions.units.size()):
		var unit: CombatUnit = actions.units[index]
		_check(state.units[index].initiative_roll == unit.initiative_roll
			and unit.initiative_roll >= 1 and unit.initiative_roll <= CombatChecks.highest_value(unit.get_ability_sides(CombatUnit.Ability.AGILITY)),
			"주사위 레벨과 장비의 민첩 가감을 더하기 전 눈을 저장: %d" % index)
	var restored: Node2D = _battle(-1)
	_check(restored.call("restore_combat", state) and restored.call("combat_state") == state,
		"형식 3의 DC·장비·이니셔티브를 포함한 상태 왕복")
	for value: int in [1, 9]:
		state.units[0].initiative_roll = value
		_check(restored.call("restore_combat", state) and restored.call("combat_state") == state,
			"전사 민첩 d8의 저장 경계(1은 옛 주사위 면으로 진행하던 저장): %d" % value)
	state.units[1].initiative_roll = 15
	_check(restored.call("restore_combat", state) and restored.call("combat_state") == state,
		"궁수 민첩 d12의 유효한 저장 경계: 15")
	# 상자를 부수고 떨어진 아이템과 주운 아이템이 있는 상태(#529).
	var floor_state: Dictionary = state.duplicate(true)
	floor_state.props = floor_state.props.filter(func(saved: Array) -> bool: return saved[0] != "crate")
	var item: Dictionary = (battle.get("loot") as CombatLoot).roll_item(CombatDice.new(), 1)
	floor_state.floor_loot = {"drops": [[Vector2i(3, 4), item]], "picked": []}
	_check(restored.call("restore_combat", floor_state) and restored.call("combat_state") == floor_state
		and (restored.get("actions") as CombatActions).floor_loot.item_at(Vector2i(3, 4)) == item,
		"떨어진 아이템을 저장하고 그대로 복원")
	floor_state.floor_loot = {"drops": [], "picked": [item.duplicate(true)]}
	_check(restored.call("restore_combat", floor_state) and restored.call("combat_state") == floor_state
		and (restored.get("actions") as CombatActions).floor_loot.picked == [item]
		and (restored.get("actions") as CombatActions).floor_loot.cells().is_empty(),
		"주운 아이템을 저장하고 그대로 복원")
	state.props = [["crate", Vector2i(2, 1), 3], ["rock", Vector2i(4, 1), 6]]
	state.units[0].cell = Vector2i(3, 4)
	_check(restored.call("restore_combat", state) and restored.call("combat_state") == state,
		"재배치 전 저장의 물체 좌표·상자 HP와 새 초기 상자 칸의 유닛 위치를 그대로 복원")
	# 쓰러진 시전자의 기절도 시계 슬롯과 함께 저장·복원된다(#359).
	var stunned_battle: Node2D = _battle(0)
	var stunned_actions: CombatActions = stunned_battle.get("actions")
	var stunned_party: Array[CombatUnit] = stunned_battle.get("party")
	var stun_caster: CombatUnit = stunned_actions.units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	_check(stunned_actions.apply_status(stun_caster, stunned_party[0], "stun"), "저장 검사용 기절 부여")
	stunned_actions.incapacitate(stun_caster)
	var slotted_state: Dictionary = stunned_battle.call("combat_state")
	_check(stunned_party[0].is_stunned and not slotted_state.clock_slots.is_empty()
		and restored.call("restore_combat", slotted_state) and restored.call("combat_state") == slotted_state,
		"쓰러진 시전자의 기절과 시계 슬롯을 그대로 저장·복원")
	await _free(stunned_battle)
	await _free(restored)
	await _free(battle)


## 기름병 아이템을 쓰면 그 칸이 비고 저장에 남는다(#576). 형식은 칸마다 아이템 id 그대로다.
func _test_oil_bottle_save() -> void:
	var battle: Node2D = _battle(0)
	var actions: CombatActions = battle.get("actions")
	var party: Array[CombatUnit] = battle.get("party")
	party[0].potions.assign(["healing_potion", "oil_bottle"])
	var cell: Vector2i = actions.aim_cells(party[0], "oil_bottle").filter(func(target: Vector2i) -> bool:
		return actions.oil_sites(target).size() == 5)[0]
	(battle.get("turns") as CombatTurns).current_unit = party[0]
	party[0].bonus_action_left = 1
	_check(actions.throw_oil(party[0], cell, "oil_bottle"), "기름병 사용")
	var state: Dictionary = battle.call("combat_state")
	_check(state.units[0].potions == ["healing_potion"], "쓴 기름병 칸이 저장에서 빠짐")
	var restored: Node2D = _battle(-1)
	var restored_party: Array[CombatUnit] = restored.get("party")
	var restored_units: Array[CombatUnit] = restored.get("units")
	restored_party[0].load_state(state.units[0], restored_units)
	_check(restored_party[0].potions == ["healing_potion"], "유닛 저장을 되돌려도 기름병 칸은 빈 채로 남음")
	await _free(restored)
	await _free(battle)


## 파티 레벨(#477)은 전투 칸에 저장하고 이어하기가 아군에 다시 맞춘다. 복원이 HP를 다시 늘리지 않는다.
func _test_party_level_state() -> void:
	var battle: Node2D = _battle(3)
	var party: Array[CombatUnit] = battle.get("party")
	(battle.get("progress") as CombatActProgress).level = 1
	battle.call("_sync_party_level")
	party[0].hit_points = 9
	var state: Dictionary = battle.call("combat_state")
	_check(state.level == 1 and party[0].get_max_hit_points() == 17 and state.units[0].hit_points == 9,
		"전투 칸에 파티 레벨과 레벨 반영 HP를 저장")
	_check(GameSave.write(2, 1, {"combat": state}) == OK and GameSave.read().sections.combat.level == 1,
		"파일을 거쳐도 레벨을 보존")
	var restored: Node2D = _battle(-1)
	_check(restored.call("restore_combat", state) and restored.call("combat_state") == state,
		"레벨 1 상태 왕복")
	var restored_party: Array[CombatUnit] = restored.get("party")
	_check((restored.get("progress") as CombatActProgress).level == 1
		and restored_party.all(func(unit: CombatUnit) -> bool: return unit.dice_level == 1)
		and restored_party[0].hit_points == 9 and restored_party[0].get_max_hit_points() == 17,
		"복원은 모든 아군에 레벨 1을 맞추고 저장한 HP를 그대로 둠(다시 늘리지 않음)")
	_check(state.units[0].initiative_roll == party[0].initiative_roll
		and restored_party[0].get_initiative() == party[0].initiative_roll + 1,
		"민첩 가감이 없는 전사는 저장한 눈에 주사위 레벨 1을 한 번만 더한다")
	var lower: Dictionary = state.duplicate(true)
	lower.level = 0
	lower.units[0].hit_points = 4
	_check(restored.call("restore_combat", lower) and restored_party[0].dice_level == 0
		and restored_party[0].hit_points == 4, "레벨 0 저장을 복원하면 레벨이 내려가도 저장한 HP 그대로")
	await _free(restored)
	await _free(battle)


## 탄 나무(#529): 저장에 칸이 들어가고, 복원하면 나무 없는 바닥이며, 스테이지를 다시 깔면 나무가 돌아온다.
func _test_tree_save() -> void:
	var battle: Node2D = _battle(3)
	var actions: CombatActions = battle.get("actions")
	var trees: Array[Vector2i] = (battle.get("stages") as Array)[3].tree_cells()
	_check(trees.size() >= 2 and actions.grid.trees == trees, "2막 1스테이지에 나무가 있고 격자가 서 있는 나무로 가짐")
	var source: CombatUnit = actions.units.filter(func(unit: CombatUnit) -> bool: return not unit.is_ally)[0]
	_check(actions.touch_attribute(trees[0], "fire", source), "나무에 화염이 닿음")
	var state: Dictionary = battle.call("combat_state")
	_check(state.burned_trees == [trees[0]], "탄 나무를 전투 상태에 저장")
	var restored: Node2D = _battle(-1)
	_check(restored.call("restore_combat", state) and restored.call("combat_state") == state, "탄 나무를 포함한 상태 왕복")
	var grid: CombatGrid = (restored.get("actions") as CombatActions).grid
	_check(not grid.is_tree(trees[0]) and not grid.is_blocked(trees[0]) and grid.is_tree(trees[1]) and grid.is_blocked(trees[1]),
		"복원한 전투는 탄 나무만 열린 바닥")
	restored.call("_start_stage", true)
	grid = (restored.get("actions") as CombatActions).grid
	_check(grid.trees == trees and grid.is_blocked(trees[0]) and (restored.get("actions") as CombatActions).burned_trees.is_empty(),
		"전투를 다시 열면 나무가 초기 배치로 돌아옴")
	await _free(restored)
	await _free(battle)
	await _test_removed_tree_save()


## 지도에서 뺀 나무를 빼기 전에 태운 저장도 이어지고, 그 칸은 그냥 바닥이다.
func _test_removed_tree_save() -> void:
	var found: int = 0
	for index: int in range(9):
		var battle: Node2D = _battle(index)
		var stage: CombatStage = (battle.get("stages") as Array)[index]
		for cell: Vector2i in stage.removed_tree_cells:
			found += 1
			var state: Dictionary = battle.call("combat_state")
			state.burned_trees = [cell]
			var restored: Node2D = _battle(-1)
			_check(restored.call("restore_combat", state), "뺀 나무를 태운 저장도 복원: %d %s" % [index, cell])
			var actions: CombatActions = restored.get("actions")
			_check(actions.burned_trees.is_empty() and not actions.grid.is_tree(cell) and not actions.grid.is_blocked(cell),
				"뺀 나무 칸은 열린 바닥: %d %s" % [index, cell])
			await _free(restored)
		await _free(battle)
	_check(found == 3, "뺀 나무 세 칸을 모두 검사: %d" % found)


## 자동 저장마다 파일에서 다시 읽은 저장과 그 순간의 전투 상태를 모은다.
func _track(battle: Node2D) -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	battle.connect("autosaved", func() -> void:
		var save: Dictionary = GameSave.read()
		points.append({"save": save.get("sections", {}).get("combat", {}), "state": battle.call("combat_state"),
			"enemy_turn": battle.get("_enemy_turn_running")}))
	return points


## 한 단계 진행한다. 같은 상태에서는 늘 같은 입력을 주므로 원래 전투와 이어한 전투가 같은 입력을 받는다.
## 실제 게임처럼 저장할 프레임과 행동할 프레임을 나눈다. 연출 중인 적 턴은 한 프레임 기다리고 false다.
func _step(battle: Node2D, points: Array[Dictionary]) -> bool:
	var actions: CombatActions = battle.get("actions")
	var turns: CombatTurns = battle.get("turns")
	if actions.pending_reactor != null:
		# 반응 답은 난수 상태로 정해 받기와 넘기기를 모두 거친다.
		actions.resolve_reaction(actions.dice.state % 2 == 0)
		return true
	if battle.get("_enemy_turn_running"):
		await process_frame
		return false
	var saved: int = points.size()
	var actor: CombatUnit = turns.current_unit
	battle.call("_process", 0.0)
	# battle의 _process가 보통 속도로 되돌린다.
	Engine.time_scale = TIME_SCALE
	if (points.size() != saved or actions.is_over() or actor == null or not actor.is_ally
			or turns.current_unit != actor):
		return true
	for target: CombatUnit in actions.units:
		if target.hit_points <= 0 or target.is_ally:
			continue
		if actions.can_target(actor, target, "attack"):
			await actions.attack(actor, target)
			return true
	for heal: String in ["second_wind", "potion"]:
		if actor.hit_points * 2 <= actor.get_max_hit_points() and actions.can_use(actor, heal):
			actions.use_self(actor, heal)
			return true
	var cell: Vector2i = CombatEnemyAi.new().approach_cell(actor, actions)
	if cell != actor.cell and actions.can_move(actor, cell):
		await actions.move_to(actor, cell)
		return true
	battle.call("_end_turn")
	return true


func _test_stage(stage_index: int) -> void:
	var label: String = "%d-%d" % [stage_index / 3 + 1, stage_index % 3 + 1]
	var battle: Node2D = _battle(stage_index)
	var points: Array[Dictionary] = _track(battle)
	var base_count: int = (battle.get("units") as Array).size()
	var steps: int = 0
	var frames: int = 0
	while steps < MAX_STEPS and frames < MAX_FRAMES and not (battle.get("actions") as CombatActions).is_over():
		if await _step(battle, points):
			steps += 1
		else:
			frames += 1
	_check(frames < MAX_FRAMES, label + " 적 턴 연출이 끝남")
	battle.call("_process", 0.0)
	_measure(battle)
	await _free(battle)

	# 기획자가 정한 시점: 아군 턴, 적 턴 직후, 새끼 거미 생성 뒤, 장판 위. 적 턴 중간 저장도 따로 본다.
	var kinds: Dictionary[String, int] = {}
	for index: int in range(points.size()):
		var save: Dictionary = points[index].save
		var replay: int = save.get("replay", {}).get("actions", 0)
		if replay == 0:
			_check(save == points[index].state, "%s 저장 %d: 파일에서 읽은 저장이 그 순간의 상태와 같음" % [label, index])
		for kind: String in _kinds(points, index, base_count):
			if not kinds.has(kind):
				kinds[kind] = index
	var expected: Array[String] = ["ally_turn", "after_enemy_turn", "on_ground", "mid_enemy_turn"]
	if stage_index in [3, 6]:
		expected.append("after_spawn")
	for kind: String in expected:
		_check(kinds.has(kind), "%s %s 시점의 저장이 있음 (%s)" % [label, kind, kinds])
	if kinds.has("after_spawn"):
		var spawned: Dictionary = points[kinds.after_spawn].state.duplicate(true)
		_check(spawned.units[base_count].initiative_roll == 0, label + " 생성한 새끼는 이니셔티브를 굴리지 않음")
		var restored: Node2D = _battle(-1)
		for value: int in [0, 9]:
			spawned.units[base_count].initiative_roll = value
			_check(restored.call("restore_combat", spawned) and restored.call("combat_state") == spawned,
				"%s 생성한 새끼 민첩 d8의 유효한 저장 경계: %d" % [label, value])
		var before: Dictionary = restored.call("combat_state")
		for value: int in [-1, 10]:
			spawned.units[base_count].initiative_roll = value
			_check(not restored.call("restore_combat", spawned) and restored.call("combat_state") == before,
				"%s 생성한 새끼 이니셔티브 범위 밖 거부: %d" % [label, value])
		await _free(restored)
	print("%s: %d saves, first of each kind %s" % [label, points.size(), kinds])
	if kinds.has("reaction"):
		reaction_stages += 1

	for index: int in range(points.size()):
		var restored: Node2D = await _restore(points[index], "%s 저장 %d" % [label, index])
		if restored != null:
			await _free(restored)
	for kind: String in kinds:
		await _test_continuation(points, kinds[kind], "%s %s" % [label, kind])


func _kinds(points: Array[Dictionary], index: int, base_count: int) -> Array[String]:
	var kinds: Array[String] = []
	var save: Dictionary = points[index].save
	var state: Dictionary = points[index].state
	var units: Array = state.units
	var current: int = state.turns.current
	if index > 0 and units.size() > base_count and (points[index - 1].state.units as Array).size() < units.size():
		kinds.append("after_spawn")
	if save.has("replay"):
		kinds.append("mid_enemy_turn")
		if not save.replay.reactions.is_empty():
			kinds.append("reaction")
		return kinds
	if current >= 0 and units[current].ally:
		kinds.append("ally_turn")
	if index > 0 and points[index - 1].enemy_turn:
		kinds.append("after_enemy_turn")
	for ground: Array in state.grounds:
		if units.any(func(unit: Dictionary) -> bool: return unit.hit_points > 0 and unit.cell == ground[1]):
			kinds.append("on_ground")
			break
	return kinds


## 새 게임 장면에 저장을 복원한다. 적 턴 중간 저장은 다음 프레임에 끝낸 행동까지 연출 없이
## 바로 다시 실행해 같은 프레임 안에 저장 시점의 상태에 닿는다.
func _restore(point: Dictionary, label: String) -> Node2D:
	var battle: Node2D = _battle(-1)
	var points: Array[Dictionary] = _track(battle)
	if not battle.call("restore_combat", point.save):
		_check(false, label + " 복원 실패")
		await _free(battle)
		return null
	var current: CombatUnit = (battle.get("turns") as CombatTurns).current_unit
	if current != null and not current.is_ally:
		# 아군은 자기 묶음을 확정할 때 이미 채웠으므로 적 턴 저장에서도 이동력·행동·보조 행동이 가득 차 있다(3-3).
		for unit: CombatUnit in battle.get("units"):
			if unit.is_ally and unit.hit_points > 0:
				# 이번 적 턴에 반사신경(반응 1, 이동력 1 소비)을 쓴 아군만 이동력이 1 모자라도 된다.
				var reflexed: bool = unit.reaction_left == 0 and unit.movement_left == unit.get_movement() - 1
				_check((unit.movement_left == unit.get_movement() or reflexed)
					and unit.action_left == unit.action_capacity
					and unit.bonus_action_left == unit.bonus_action_capacity,
					label + " 적 턴 저장에서 아군 자원이 가득 찬 상태로 복원")
	if point.save.get("replay", {}).get("actions", 0) == 0:
		_check(battle.call("combat_state") == point.state, label + " 복원한 상태가 저장한 순간과 같음")
		return battle
	battle.call("_process", 0.0)
	_check(not points.is_empty() and points[0].state == point.state,
		label + " 적 턴 중간 저장은 끝낸 적 행동까지 연출 없이 다시 실행해 같은 상태에 닿음")
	_check(not points.is_empty() and points[0].save == point.save, label + " 다시 실행한 순간의 저장이 같음")
	return battle


## 복원한 전투에 같은 입력을 이어서 주면 원래 전투와 같은 저장·상태(같은 굴림)가 차례로 나온다.
func _test_continuation(original: Array[Dictionary], from: int, label: String) -> void:
	var point: Dictionary = original[from]
	var battle: Node2D = _battle(-1)
	var points: Array[Dictionary] = _track(battle)
	if not battle.call("restore_combat", point.save):
		_check(false, label + " 이어하기 복원 실패")
		await _free(battle)
		return
	# 적 턴 중간 저장은 다시 실행한 순간에 같은 저장을 한 번 더 쓴다.
	var first: int = from if point.save.has("replay") else from + 1
	var expected: Array[Dictionary] = original.slice(first)
	var guard: int = 0
	var frames: int = 0
	while points.size() < expected.size() and guard < MAX_STEPS * 4 and frames < MAX_FRAMES:
		if await _step(battle, points):
			guard += 1
		else:
			frames += 1
	var matched: bool = points.size() >= expected.size()
	for index: int in range(mini(points.size(), expected.size())):
		if points[index].save != expected[index].save or points[index].state != expected[index].state:
			matched = false
			_check(false, "%s 이어하기 %d번째 저장부터 원래 전투와 다름" % [label, index])
			break
	_check(matched, "%s 이어한 전투가 원래 전투와 같은 굴림·상태로 %d번 저장" % [label, expected.size()])
	await _free(battle)


## 자동 저장 한 번과 같은 일(상태 수집, 파일 쓰기)의 시간을 잰다.
func _measure(battle: Node2D) -> void:
	var best: int = -1
	for repeat: int in range(10):
		var started: int = Time.get_ticks_usec()
		GameSave.write(1, 1, {"combat": battle.call("combat_state")})
		var elapsed: int = Time.get_ticks_usec() - started
		save_usec.append(elapsed)
		best = elapsed if best < 0 else mini(best, elapsed)
	stage_best_usec.append(best)
	save_bytes.append(FileAccess.get_file_as_bytes(GameSave.path).size())


## 자동 저장이 꺼져 있으면 행동해도 사용자의 저장 파일을 만들지 않는다.
func _test_autosave_switch() -> void:
	GameSave.delete()
	var battle: Node2D = _battle(-1)
	var points: Array[Dictionary] = _track(battle)
	for step: int in range(6):
		await _step(battle, points)
	_check(points.is_empty() and not GameSave.has_save(), "자동 저장이 꺼져 있으면 저장하지 않음")
	await _free(battle)


## 고친 저장은 읽을 수 없는 저장이다. 전투를 바꾸지 않고 false를 돌려준다.
func _test_rejects_bad_saves() -> void:
	var source: Node2D = _battle(3)
	var points: Array[Dictionary] = _track(source)
	for step: int in range(12):
		await _step(source, points)
	var stages: Array = source.get("stages")
	await _free(source)
	var good: Dictionary = points.back().save
	# 중복 검사는 그 스테이지의 실제 나무 칸으로 한다. 나무가 아닌 칸이면 다른 조건에서 먼저 거부된다.
	var tree: Vector2i = (stages[good.stage] as CombatStage).tree_cells()[0]
	var enemy: int = (good.units as Array).find_custom(func(unit: Dictionary) -> bool: return not unit.ally)
	var cases: Dictionary[String, Callable] = {
		"파티 레벨이 없음": func(state: Dictionary) -> void: state.erase("level"),
		"음수 파티 레벨": func(state: Dictionary) -> void: state.level = -1,
		"파티 레벨이 정수가 아님": func(state: Dictionary) -> void: state.level = 1.0,
		"깬 막 수보다 큰 파티 레벨": func(state: Dictionary) -> void: state.level = 2,
		"골드가 없음": func(state: Dictionary) -> void: state.erase("gold"),
		"음수 골드": func(state: Dictionary) -> void: state.gold = -1,
		"골드가 정수가 아님": func(state: Dictionary) -> void: state.gold = 25.0,
		"한도 밖 골드": func(state: Dictionary) -> void: state.gold = 1 << 60,
		"재련석이 없음": func(state: Dictionary) -> void: state.erase("refining_stones"),
		"음수 재련석": func(state: Dictionary) -> void: state.refining_stones = -1,
		"스테이지 번호 밖": func(state: Dictionary) -> void: state.stage = 9,
		"유닛 칸이 지도 밖": func(state: Dictionary) -> void: state.units[0].cell = Vector2i(99, 0),
		"유닛 변수 타입이 다름": func(state: Dictionary) -> void: state.units[0].action_left = 1.0,
		"초기 전사 이니셔티브가 0": func(state: Dictionary) -> void: state.units[0].initiative_roll = 0,
		"전사 민첩 d8 밖 이니셔티브": func(state: Dictionary) -> void: state.units[0].initiative_roll = 10,
		"궁수 민첩 d12 밖 이니셔티브": func(state: Dictionary) -> void: state.units[1].initiative_roll = 16,
		"초기 새끼 거미 이니셔티브가 0": func(state: Dictionary) -> void: state.units[enemy].initiative_roll = 0,
		"새끼 거미 민첩 d8 밖 이니셔티브": func(state: Dictionary) -> void: state.units[enemy].initiative_roll = 10,
		"기본 배치와 다른 적 종류": func(state: Dictionary) -> void: state.units[enemy].kind = CombatUnit.Kind.SCRAP_ROBOT_3000,
		"새끼 거미가 아닌 늘어난 유닛": func(state: Dictionary) -> void:
			var extra: Dictionary = state.units[enemy].duplicate(true)
			extra.kind = CombatUnit.Kind.MOTHER_SPIDER
			state.units.append(extra),
		"모르는 상태 이상": func(state: Dictionary) -> void: state.units[0].statuses = [["curse", 0, 1, 0]],
		"독 DC가 정수가 아님": func(state: Dictionary) -> void: state.units[0].statuses = [["poison", 0, 1, 4.0]],
		"독 DC가 없음": func(state: Dictionary) -> void: state.units[0].statuses = [["poison", 0, 1, 0]],
		"한도 밖 독 DC": func(state: Dictionary) -> void: state.units[0].statuses = [["poison", 0, 1, 1 << 60]],
		"턴 순서의 중복 유닛": func(state: Dictionary) -> void: state.turns.order.append(state.turns.order[0]),
		"묶음 범위 밖": func(state: Dictionary) -> void: state.turns.group = Vector2i(0, 99),
		"탄 나무 칸이 없음": func(state: Dictionary) -> void: state.erase("burned_trees"),
		"탄 나무 칸이 배열이 아님": func(state: Dictionary) -> void: state.burned_trees = "tree",
		"나무가 아닌 탄 칸": func(state: Dictionary) -> void: state.burned_trees = [Vector2i(0, 0)],
		"탄 칸이 Vector2i가 아님": func(state: Dictionary) -> void: state.burned_trees = [[1, 1]],
		"중복한 탄 나무": func(state: Dictionary) -> void:
			state.burned_trees = [tree, tree],
		"모르는 물체": func(state: Dictionary) -> void: state.props.append(["bomb", Vector2i.ZERO, 1]),
		"장판의 유닛 번호 밖": func(state: Dictionary) -> void: state.grounds.append([99, Vector2i.ZERO, "burn", 2, [], 0]),
		"이전 형식의 장판": func(state: Dictionary) -> void: state.grounds.append([0, Vector2i.ZERO, "burn", 2, []]),
		"장판 DC가 정수가 아님": func(state: Dictionary) -> void: state.grounds.append([0, Vector2i.ZERO, "fog", 4, [], 4.0]),
		"장판 독안개 DC가 없음": func(state: Dictionary) -> void: state.grounds.append([0, Vector2i.ZERO, "fog", 4, [], 0]),
		"한도 밖 장판 DC": func(state: Dictionary) -> void: state.grounds.append([0, Vector2i.ZERO, "fog", 4, [], 1 << 60]),
		"삭제된 독 장판": func(state: Dictionary) -> void: state.grounds.append([0, Vector2i.ZERO, "poison", 4, [], 4]),
		"불 장판 기간 초과": func(state: Dictionary) -> void: state.grounds.append([0, Vector2i.ZERO, "burn", 3, [], 0]),
		"난수 상태가 정수가 아님": func(state: Dictionary) -> void: state.dice = "seed",
		"아이콘 경로를 바꾼 아이템": func(state: Dictionary) -> void: state.bag[0].icon = "../../../../project",
		"수치가 정수가 아닌 장비": func(state: Dictionary) -> void: state.units[0].weapon.stats.attack_bonus = [1],
		"물약 칸이 없음": func(state: Dictionary) -> void: state.units[0].erase("potions"),
		"물약 칸이 배열이 아님": func(state: Dictionary) -> void: state.units[0].potions = "oil_bottle",
		"한도보다 많은 물약 칸": func(state: Dictionary) -> void: state.units[0].potions = ["oil_bottle", "oil_bottle", "oil_bottle", "oil_bottle"],
		"모르는 물약 종류": func(state: Dictionary) -> void: state.units[0].potions = ["독약"],
		"물약이 아닌 아이템 종류": func(state: Dictionary) -> void: state.units[0].potions = ["trial_weapon"],
		"문자열이 아닌 물약 칸": func(state: Dictionary) -> void: state.units[0].potions = [1],
		"적이 가진 물약": func(state: Dictionary) -> void: state.units[enemy].potions = ["oil_bottle"],
		"무기 칸의 방어구": func(state: Dictionary) -> void: state.units[0].weapon = state.units[1].armor.duplicate(true),
		"아군 차례의 적 턴 다시 실행": func(state: Dictionary) -> void:
			state.turns.current = 0
			state.replay = {"actions": 1, "reactions": []},
		"반응 답이 bool이 아님": func(state: Dictionary) -> void: state.replay = {"actions": 0, "reactions": [1]},
		"마지막 아군이 적": func(state: Dictionary) -> void: state.last_ally = enemy,
		"끝나지 않는 행동 수": func(state: Dictionary) -> void: state.units[enemy].action_left = 1 << 40,
		"한도 밖 HP": func(state: Dictionary) -> void: state.units[0].hit_points = 1 << 60,
		"한도 밖 장비 수치": func(state: Dictionary) -> void: state.units[1].armor.stats.defense_bonus = 1 << 60,
		"시전자 없는 기절": func(state: Dictionary) -> void:
			state.units[0].stunned = true
			state.units[0].stun_source = -1,
		"시계 슬롯 없는 쓰러진 시전자의 기절": func(state: Dictionary) -> void:
			var target_unit: int = state.turns.order[0] if state.turns.order[0] != enemy else state.turns.order[1]
			state.units[target_unit].stunned = true
			state.units[target_unit].stun_source = enemy
			state.units[enemy].hit_points = 0
			state.turns.order.erase(enemy)
			if state.turns.current == enemy:
				state.turns.current = target_unit
				if state.units[target_unit].ally:
					state.replay = {"actions": 0, "reactions": []}
			var cur_idx: int = state.turns.order.find(state.turns.current)
			state.turns.group = Vector2i(cur_idx, cur_idx)
			for key: String in ["finished", "pending", "started", "activated", "deferred"]:
				state.turns[key].erase(enemy),
		"끝난 전투의 적 턴 다시 실행": func(state: Dictionary) -> void:
			for unit: Dictionary in state.units:
				if unit.ally:
					unit.hit_points = 0
			state.turns.current = state.turns.order[state.turns.order.find_custom(
				func(index: int) -> bool: return not state.units[index].ally)]
			state.replay = {"actions": 1, "reactions": []},
		"너무 많은 다시 실행": func(state: Dictionary) -> void: state.replay = {"actions": 1 << 40, "reactions": []},
		"가방 한도 초과": func(state: Dictionary) -> void:
			for index: int in range(20):
				state.bag.append(state.bag[0].duplicate(true)),
		"턴 순서의 쓰러진 유닛": func(state: Dictionary) -> void: state.units[state.turns.order[0]].hit_points = 0,
		"턴 순서에 없는 살아 있는 유닛": func(state: Dictionary) -> void:
			state.turns.order.remove_at(state.turns.order.size() - 1),
		"현재 유닛 없음": func(state: Dictionary) -> void: state.turns.current = -1,
		"살아 있는 시전자의 시계 슬롯": func(state: Dictionary) -> void:
			state.clock_slots = [[state.turns.order[0], state.turns.order[1], false]],
		"쓰러진 기준 유닛의 시계 슬롯": func(state: Dictionary) -> void:
			var caster: int = state.turns.order.pop_back()
			var anchor: int = state.turns.order.pop_back()
			state.units[caster].hit_points = 0
			state.units[anchor].hit_points = 0
			state.clock_slots = [[caster, anchor, false]],
		"다시 실행 없는 반응 답": func(state: Dictionary) -> void: state.replay = {"actions": 0, "reactions": [true]},
		"묶음 밖의 현재 유닛": func(state: Dictionary) -> void:
			state.turns.group = Vector2i(0, 0)
			state.turns.current = state.turns.order[1],
		"유닛 목록이 없음": func(state: Dictionary) -> void: state.erase("units"),
		"떨어진 아이템 칸이 없음": func(state: Dictionary) -> void: state.erase("floor_loot"),
		"상자가 남았는데 떨어진 아이템": func(state: Dictionary) -> void:
			state.floor_loot = {"drops": [[Vector2i(0, 0), state.bag[0].duplicate(true)]], "picked": []},
		"상자 수보다 많이 주운 아이템": func(state: Dictionary) -> void:
			state.props = state.props.filter(func(saved: Array) -> bool: return saved[0] != "crate")
			state.floor_loot = {"drops": [], "picked": [state.bag[0].duplicate(true), state.bag[0].duplicate(true)]},
		"지도 밖에 떨어진 아이템": func(state: Dictionary) -> void:
			state.props = state.props.filter(func(saved: Array) -> bool: return saved[0] != "crate")
			state.floor_loot = {"drops": [[Vector2i(99, 0), state.bag[0].duplicate(true)]], "picked": []},
		"가짜 아이템을 주움": func(state: Dictionary) -> void:
			state.props = state.props.filter(func(saved: Array) -> bool: return saved[0] != "crate")
			state.floor_loot = {"drops": [], "picked": [{"name": "가짜", "kind": "weapon", "stats": {}}]},
	}
	var battle: Node2D = _battle(-1)
	var burned: Dictionary = good.duplicate(true)
	burned.burned_trees = [tree]
	_check(battle.call("restore_combat", burned), "실제 나무 칸 하나를 태운 저장은 복원")
	# 옛 면(1~n)으로 굴린 d4의 4는 지금 최댓값 3보다 크지만 진행하던 저장이라 받는다(#1221). 실제 새끼 거미의 민첩은 d4다.
	var spider: Array = CombatUnitDefinitions.for_unit(good.units[enemy].kind, false)["abilities"]
	var agility: int = spider[CombatUnit.Ability.AGILITY]
	spider[CombatUnit.Ability.AGILITY] = 4
	for value: int in [3, 4, 5]:
		var old: Dictionary = good.duplicate(true)
		for unit: Dictionary in old.units:
			if unit.kind == good.units[enemy].kind:
				unit.initiative_roll = value
		_check(battle.call("restore_combat", old) == (value <= 4), "민첩 d4 적의 이니셔티브 %d인 저장" % value)
	spider[CombatUnit.Ability.AGILITY] = agility
	_check(battle.call("restore_combat", good), "고치지 않은 저장은 복원")
	var before: Dictionary = battle.call("combat_state")
	for name: String in cases:
		var state: Dictionary = good.duplicate(true)
		cases[name].call(state)
		_check(not battle.call("restore_combat", state), "읽을 수 없는 저장 거부: " + name)
		_check(battle.call("combat_state") == before, "거부한 저장은 전투를 바꾸지 않음: " + name)
	await _free(battle)
