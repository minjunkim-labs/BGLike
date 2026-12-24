extends SceneTree
## CombatSnapshot과 CombatActProgress.is_valid_state의 직렬화·교차 불변식 검증·복원 적용을 장면 없이 검사한다.

const ScriptedDice = preload("res://tests/scripted_dice.gd")

var _failures: int = 0
var _checks: int = 0
var _created_units: Array[CombatUnit] = []


func _initialize() -> void:
	create_timer(30.0).timeout.connect(_on_timeout)
	_run.call_deferred()


func _on_timeout() -> void:
	push_error("Combat snapshot: test did not finish within 30 seconds")
	quit(1)


func _run() -> void:
	_test_act_progress_validation()
	_test_capture_and_valid_roundtrip()
	_test_cross_invariants()
	_test_replay_and_staging_invariants()
	_test_parse_save_and_preparation()
	_test_apply_combat_with_spawned_spiderling()
	_test_saved_field_schema()
	_test_party_validation()
	_test_rock_wall_props()
	await _test_stage_meta_and_party_kinds()
	for unit: CombatUnit in _created_units:
		unit.free()
	var dice_problems: Array[String] = ScriptedDice.finish()
	_check(dice_problems.is_empty(), "준비한 주사위 값을 요청대로 모두 굴림 " + str(dice_problems))
	print("Combat snapshot: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)


func _make_unit(kind: CombatUnit.Kind, is_ally: bool, cell: Vector2i) -> CombatUnit:
	var unit: CombatUnit = CombatUnit.new()
	unit.kind = kind
	unit.is_ally = is_ally
	unit.cell = cell
	unit.hit_points = unit.get_max_hit_points()
	unit.refill_turn_resources()
	_created_units.append(unit)
	return unit


func _fixture() -> Dictionary:
	var warrior: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(1, 2))
	var archer: CombatUnit = _make_unit(CombatUnit.Kind.ARCHER, true, Vector2i(1, 3))
	var enemy: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, false, Vector2i(5, 2))
	var units: Array[CombatUnit] = [warrior, archer, enemy]
	var turns: CombatTurns = CombatTurns.new()
	ScriptedDice.arrange_turns(turns, units, units)
	var actions: CombatActions = CombatActions.new()
	actions.initialize(units, turns)
	actions.grid.map_size = Vector2i(10, 10)
	actions.grid.trees = [Vector2i(4, 4)]
	actions.grid.blocked_cells = [Vector2i(4, 4)]
	var crate: CombatGrid.Prop = actions.create_prop(Vector2i(3, 3), "crate")
	var progress: CombatActProgress = CombatActProgress.new(9)
	var loot: CombatLoot = CombatLoot.new()
	var meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.new()
	meta.map_size = Vector2i(10, 10)
	meta.identities = [[warrior.kind, true], [archer.kind, true], [enemy.kind, false]]
	meta.tree_cells = [Vector2i(4, 4)]
	meta.crate_count = 1
	var lookup: Callable = func(_index: int) -> CombatSnapshot.StageMeta: return meta
	return {
		"units": units, "turns": turns, "actions": actions, "progress": progress,
		"loot": loot, "meta": meta, "lookup": lookup, "crate": crate,
	}


func _test_act_progress_validation() -> void:
	var loot: CombatLoot = CombatLoot.new()
	var valid: Dictionary = {"stage": 2, "rewarded": true, "rewards": [], "level": 1, "facilities": []}
	_check(CombatActProgress.is_valid_state(valid, 9, loot), "1막 마지막 스테이지 승리 후 레벨 1 허용")
	for case: Array in [[2, true, ["shop"], true], [2, false, ["shop"], false], [1, true, ["shop"], false], [8, true, ["shop"], true],
			[5, true, ["shop", "shop"], false], [2, true, ["forge"], true], [2, true, ["forge", "shop"], false], [5, true, ["forge", "shop"], true], [2, true, ["없는 시설"], false], [2, true, [1], false],
			[2, true, "shop", false], [2, true, null, false]]:
		var hub: Dictionary = {"stage": case[0], "rewarded": case[1], "rewards": [], "level": 0, "facilities": case[2]}
		_check(CombatActProgress.is_valid_state(hub, 9, loot) == case[3], "나온 거점 시설 저장 검사: %s" % [case])
	var unrewarded_level: Dictionary = valid.duplicate(true)
	unrewarded_level.rewarded = false
	_check(not CombatActProgress.is_valid_state(unrewarded_level, 9, loot), "막 마지막 스테이지 미승리 시 다음 레벨 거부")
	var over_level: Dictionary = valid.duplicate(true)
	over_level.level = 2
	_check(not CombatActProgress.is_valid_state(over_level, 9, loot), "깬 막 수를 넘는 레벨 거부")
	var bad_stage: Dictionary = valid.duplicate(true)
	bad_stage.stage = 9
	_check(not CombatActProgress.is_valid_state(bad_stage, 9, loot), "스테이지 범위 밖 거부")


func _test_capture_and_valid_roundtrip() -> void:
	var f: Dictionary = _fixture()
	var state: Dictionary = CombatSnapshot.capture_combat(
		f.progress, false, f.actions, f.loot, f.units, f.turns, f.units[0])
	_check(CombatSnapshot.is_valid_combat(state, 9, f.lookup, f.loot),
		"장면·템플릿 없이 캡처한 전투 상태 검증 통과")
	_check(state.gold == 0 and state.refining_stones == 0, "골드와 재련석을 전투 칸에 저장")
	var party: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]
	var sections: Dictionary = CombatSnapshot.capture_sections(state, party, false)
	_check(sections.keys() == ["combat", "party"] and sections.party == party, "정비 숨김 시 combat·party 섹션만 포함")
	var prep_sections: Dictionary = CombatSnapshot.capture_sections(state, party, true)
	_check(prep_sections.get("preparation") == {"maintaining": true}, "정비 표시 시 maintaining 저장")


## 저장·선택한 파티는 플레이 가능 직업 정확히 둘, 서로 다름, 직업 목록 순서다(#704).
func _test_party_validation() -> void:
	var warrior: CombatUnit.Kind = CombatUnit.Kind.WARRIOR
	var archer: CombatUnit.Kind = CombatUnit.Kind.ARCHER
	var mage: CombatUnit.Kind = CombatUnit.Kind.MAGE
	var test_class: CombatUnit.Kind = CombatUnit.Kind.FOG_SPIDER
	_check(CombatUnitDefinitions.playable_allies() == [warrior, archer, mage]
		and CombatUnitDefinitions.default_party() == [warrior, archer]
		and CombatUnitDefinitions.is_valid_party([warrior, archer]), "전사+궁수가 기본 파티")
	for bad: Variant in [null, [], [warrior], [warrior, warrior], [archer, warrior], [warrior, CombatUnit.Kind.SPIDERLING],
			[warrior, archer, archer], [0.0, 1.0], [false, true], ["0", "1"], {"kinds": [warrior, archer]}]:
		_check(not CombatUnitDefinitions.is_valid_party(bad), "잘못된 파티 거부: %s" % [bad])
	CombatUnitDefinitions.ALLY_DEFINITIONS[test_class] = CombatUnitDefinitions.ALLY_ARCHER
	_check(CombatUnitDefinitions.playable_allies() == [warrior, archer, mage, test_class]
		and CombatUnitDefinitions.default_party() == [warrior, archer]
		and CombatUnitDefinitions.is_valid_party([warrior, test_class]) and CombatUnitDefinitions.is_valid_party([archer, test_class])
		and not CombatUnitDefinitions.is_valid_party([test_class, warrior]), "새 직업은 정의에만 더하면 목록 끝에 들어감")
	CombatUnitDefinitions.ALLY_DEFINITIONS.erase(test_class)



## 바위벽(#947)은 위치·내구도와 함께 시전자 번호를 저장하고, props 순서(세운 순서)로 가장 오래된 벽을 되살린다.
func _test_rock_wall_props() -> void:
	var f: Dictionary = _fixture()
	var actions: CombatActions = f.actions
	var caster: CombatUnit = f.units[1]
	actions.props.place_wall(caster, Vector2i(6, 6))
	var damaged: CombatGrid.Prop = actions.props.place_wall(caster, Vector2i(7, 7))
	damaged.hit_points = 3
	var state: Dictionary = CombatSnapshot.capture_combat(f.progress, false, actions, f.loot, f.units, f.turns, f.units[0])
	_check(state.props == [["crate", Vector2i(3, 3), 6], ["rock_wall", Vector2i(6, 6), 10, 1], ["rock_wall", Vector2i(7, 7), 3, 1]],
		"바위벽은 [종류, 칸, 내구도, 시전자 번호]로 세운 순서대로 저장: %s" % [state.props])
	_check(CombatSnapshot.is_valid_combat(state, 9, f.lookup, f.loot), "바위벽이 든 저장 검증 통과")
	var restored: Dictionary = _fixture()
	var restored_actions: CombatActions = restored.actions
	restored_actions.load_state(state)
	var walls: Array[CombatGrid.Prop] = restored_actions.props.walls_of(restored.units[1])
	_check(walls.size() == 2 and walls[0].cell == Vector2i(6, 6) and walls[1].hit_points == 3
		and walls[1].caster == restored.units[1] and restored_actions.save_state().props == state.props,
		"복원한 바위벽의 위치·내구도·시전자·순서가 같음")
	restored.turns.current_unit = restored.units[1]
	restored_actions.props.place_wall(restored.units[1], Vector2i(8, 8))
	_check(restored_actions.grid.prop_at(Vector2i(6, 6)) == null, "복원 뒤 세 번째 벽은 저장 순서상 가장 오래된 벽을 없앰")
	for bad: Array in [["rock_wall", Vector2i(6, 6), 11, 1], ["rock_wall", Vector2i(6, 6), 10], ["rock_wall", Vector2i(6, 6), 10, 3],
			["rock_wall", Vector2i(6, 6), 10, -1], ["crate", Vector2i(6, 6), 6, 1], ["crate", Vector2i(6, 6), 7]]:
		var broken: Dictionary = state.duplicate(true)
		broken.props[1] = bad
		_check(not CombatSnapshot.is_valid_combat(broken, 9, f.lookup, f.loot), "잘못된 오브젝트 저장 거부: %s" % [bad])
	var crowded: Dictionary = state.duplicate(true)
	crowded.props.append(["rock_wall", Vector2i(8, 8), 10, 1])
	_check(not CombatSnapshot.is_valid_combat(crowded, 9, f.lookup, f.loot), "한 시전자의 바위벽이 2개를 넘으면 거부")
	_check(GameSave.FORMAT_VERSION >= 22, "바위벽 저장은 형식 22부터")

func _test_cross_invariants() -> void:
	var f: Dictionary = _fixture()
	var base: Dictionary = CombatSnapshot.capture_combat(
		f.progress, false, f.actions, f.loot, f.units, f.turns, f.units[0])
	# 1. 턴 순서에 쓰러진 유닛 포함 거부
	var dead_in_order: Dictionary = base.duplicate(true)
	dead_in_order.units[2].hit_points = 0
	_check(not CombatSnapshot.is_valid_combat(dead_in_order, 9, f.lookup, f.loot),
		"쓰러진 유닛이 턴 순서에 남으면 거부")
	# 2. 시계 슬롯에 살아 있는 시전자 거부
	var alive_clock: Dictionary = base.duplicate(true)
	alive_clock.clock_slots = [[0, 1, false]]
	_check(not CombatSnapshot.is_valid_combat(alive_clock, 9, f.lookup, f.loot),
		"살아 있는 시전자의 시계 슬롯 거부")
	# 3. 시계 슬롯 없는 쓰러진 시전자의 기절 거부, 시계 슬롯이 있으면 허용
	var dead_stun_source: Dictionary = base.duplicate(true)
	dead_stun_source.units[2].hit_points = 0
	dead_stun_source.turns.order = [0, 1]
	dead_stun_source.units[0].stunned = true
	dead_stun_source.units[0].stun_source = 2
	_check(not CombatSnapshot.is_valid_combat(dead_stun_source, 9, f.lookup, f.loot),
		"시계 슬롯 없는 쓰러진 시전자의 기절 거부")
	var slotted_stun_source: Dictionary = dead_stun_source.duplicate(true)
	slotted_stun_source.clock_slots = [[2, 0, false]]
	_check(CombatSnapshot.is_valid_combat(slotted_stun_source, 9, f.lookup, f.loot),
		"시계 슬롯에 보관된 쓰러진 시전자의 기절 허용")
	# 4. 남은 상자 칸과 겹치는 바닥 아이템 거부
	var overlap_loot: Dictionary = base.duplicate(true)
	var potion: Dictionary = f.loot.roll_item(CombatDice.new(), 1)
	overlap_loot.floor_loot = {"drops": [[Vector2i(3, 3), potion]], "picked": []}
	_check(not CombatSnapshot.is_valid_combat(overlap_loot, 9, f.lookup, f.loot),
		"남은 상자 칸에 떨어진 바닥 아이템 거부")
	# 5. 적이 물약을 가진 저장 거부
	var enemy_potion: Dictionary = base.duplicate(true)
	enemy_potion.units[2].potions = ["healing_potion"]
	_check(not CombatSnapshot.is_valid_combat(enemy_potion, 9, f.lookup, f.loot),
		"적 유닛의 물약 보유 거부")
	# 6. last_ally가 적 인덱스면 거부
	var bad_last_ally: Dictionary = base.duplicate(true)
	bad_last_ally.last_ally = 2
	_check(not CombatSnapshot.is_valid_combat(bad_last_ally, 9, f.lookup, f.loot),
		"last_ally가 적을 가리키면 거부")


func _test_replay_and_staging_invariants() -> void:
	var f: Dictionary = _fixture()
	var base: Dictionary = CombatSnapshot.capture_combat(
		f.progress, false, f.actions, f.loot, f.units, f.turns, f.units[0])
	# 아군 턴에는 replay.actions > 0 거부
	var ally_replay: Dictionary = base.duplicate(true)
	ally_replay["replay"] = {"actions": 1, "reactions": []}
	_check(not CombatSnapshot.is_valid_combat(ally_replay, 9, f.lookup, f.loot),
		"아군 턴의 적 리플레이 거부")
	# 적 턴에는 유효한 bool/맵 안 Vector2i 반응 답 허용, 맵 밖 Vector2i 거부
	var enemy_replay: Dictionary = base.duplicate(true)
	enemy_replay.turns = {"order": [0, 1, 2], "current": 2, "round": 1, "group": Vector2i(2, 2),
		"finished": [], "pending": [], "started": [2], "activated": [2], "deferred": []}
	enemy_replay["replay"] = {"actions": 1, "reactions": [true, Vector2i(2, 2)]}
	_check(CombatSnapshot.is_valid_combat(enemy_replay, 9, f.lookup, f.loot),
		"적 턴 리플레이와 맵 안 반사신경 답 허용")
	var oob_reaction: Dictionary = enemy_replay.duplicate(true)
	oob_reaction.replay.reactions = [Vector2i(99, 99)]
	_check(not CombatSnapshot.is_valid_combat(oob_reaction, 9, f.lookup, f.loot),
		"맵 밖 반사신경 반응 답 거부")
	# waiting_for_start와 rewarded 동시 참 거부, 라운드 2 거부
	var bad_staging: Dictionary = base.duplicate(true)
	bad_staging.waiting_for_start = true
	bad_staging.rewarded = true
	_check(not CombatSnapshot.is_valid_combat(bad_staging, 9, f.lookup, f.loot),
		"전투 준비 중 승리 기록 거부")
	var late_staging: Dictionary = base.duplicate(true)
	late_staging.waiting_for_start = true
	late_staging.turns.round = 2
	_check(not CombatSnapshot.is_valid_combat(late_staging, 9, f.lookup, f.loot),
		"2라운드 전투 준비 상태 거부")


func _test_parse_save_and_preparation() -> void:
	var f: Dictionary = _fixture()
	var base: Dictionary = CombatSnapshot.capture_combat(
		f.progress, false, f.actions, f.loot, f.units, f.turns, f.units[0])
	# 전투 중 정비 섹션 거부
	var mid_prep: CombatSnapshot.SavePlan = CombatSnapshot.parse_save(
		{"combat": base, "preparation": {"maintaining": true}}, 9, f.lookup, f.loot)
	_check(not mid_prep.valid, "적이 살아 있는데 정비 섹션이 있으면 거부")
	# 승리 후 정비 섹션 허용
	var won: Dictionary = base.duplicate(true)
	won.rewarded = true
	won.units[2].hit_points = 0
	won.turns.order = [0, 1]
	var won_plan: CombatSnapshot.SavePlan = CombatSnapshot.parse_save(
		{"combat": won, "preparation": {"maintaining": true}}, 9, f.lookup, f.loot)
	_check(won_plan.valid and won_plan.open_preparation,
		"승리 후 정비 섹션은 정비 화면 열기로 파싱")
	# 옛 지도 준비 정비(before_battle)는 전투 준비 중일 때만 허용하고 정비 화면은 열지 않음
	var staging: Dictionary = base.duplicate(true)
	staging.waiting_for_start = true
	var legacy_plan: CombatSnapshot.SavePlan = CombatSnapshot.parse_save(
		{"combat": staging, "preparation": {"maintaining": true, "before_battle": true}}, 9, f.lookup, f.loot)
	_check(legacy_plan.valid and not legacy_plan.open_preparation,
		"옛 지도 준비 정비 저장은 정비 화면 없이 전투 준비로 이어함")


func _test_apply_combat_with_spawned_spiderling() -> void:
	var f: Dictionary = _fixture()
	var spiderling: CombatUnit = _make_unit(CombatUnit.Kind.SPIDERLING, false, Vector2i(6, 2))
	spiderling.initiative_roll = 0
	var with_child: Array[CombatUnit] = f.units.duplicate()
	with_child.append(spiderling)
	f.turns.load_state({"order": [0, 1, 2, 3], "current": 0, "round": 2, "group": Vector2i(0, 1),
		"finished": [], "pending": [], "started": [0, 1], "activated": [0], "deferred": []}, with_child)
	var state: Dictionary = CombatSnapshot.capture_combat(
		f.progress, false, f.actions, f.loot, with_child, f.turns, with_child[1])
	_check(CombatSnapshot.is_valid_combat(state, 9, f.lookup, f.loot),
		"소환된 새끼 거미(initiative_roll 0) 포함 상태 검증 통과")
	var target: Dictionary = _fixture()
	var synced: Array[int] = [0]
	var restored: CombatSnapshot.AppliedCombat = CombatSnapshot.apply_combat(
		state, target.progress, target.loot, target.units, target.actions, target.turns,
		func(saved: Dictionary) -> CombatUnit: return _make_unit(saved.kind, false, saved.cell),
		func() -> void: synced[0] += 1)
	_check(target.units.size() == 4 and target.units[3].kind == CombatUnit.Kind.SPIDERLING
		and synced[0] == 1 and restored.last_ally == target.units[1] and target.turns.round_number == 2,
		"apply_combat가 소환 유닛·레벨 동기화·last_ally·턴을 순서대로 복원")
	_check(not restored.waiting_for_start and restored.replay_actions == 0,
		"apply_combat 결과가 전투 준비 여부와 리플레이 행동 수를 담음")


## 정적 검증이 쓰는 SAVED_FIELDS 타입 표는 유닛 변수의 실제 타입과 같아야 한다. 변수 타입만 바꾸면 여기서 드러난다.
func _test_saved_field_schema() -> void:
	var unit: CombatUnit = _make_unit(CombatUnit.Kind.WARRIOR, true, Vector2i(1, 2))
	var mismatched: Array[String] = []
	for field: String in CombatUnit.SAVED_FIELDS:
		if typeof(unit.get(field)) != CombatUnit.SAVED_FIELDS[field]:
			mismatched.append(field)
	_check(mismatched.is_empty(), "SAVED_FIELDS 타입 표가 유닛 변수 타입과 같음: %s" % [mismatched])
	var saved: Dictionary = unit.save_state([unit])
	_check(CombatUnit.is_valid_state(saved, 1, Vector2i(10, 10)), "유닛 인스턴스 없이 저장한 유닛 상태 검증 통과")
	saved["facing_left"] = 1
	_check(not CombatUnit.is_valid_state(saved, 1, Vector2i(10, 10)), "SAVED_FIELDS 타입과 다른 값 거부")


func _test_stage_meta_and_party_kinds() -> void:
	var stage: CombatStage = load("res://scenes/combat/stages/act1_stage1.tres") as CombatStage
	var enemies_node: Node = stage.enemies.instantiate()
	var enemy_count: int = enemies_node.get_child_count()
	enemies_node.free()
	var mirror_kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR]
	var default_kinds: Array[CombatUnit.Kind] = [CombatUnit.Kind.WARRIOR, CombatUnit.Kind.ARCHER]
	var mirror_meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.from_stage(stage, mirror_kinds)
	_check(mirror_meta.map_size == stage.map_size
		and mirror_meta.tree_cells == stage.tree_cells()
		and mirror_meta.crate_count == stage.crate_cells.size()
		and mirror_meta.identities.size() == 2 + enemy_count
		and mirror_meta.identities[0] == [CombatUnit.Kind.WARRIOR, true]
		and mirror_meta.identities[1] == [CombatUnit.Kind.WARRIOR, true],
		"StageMeta.from_stage가 전달한 party_kinds대로 아군 정체성을 기록")
	var default_meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.from_stage(stage, default_kinds)
	_check(default_meta.identities[0] == [CombatUnit.Kind.WARRIOR, true]
		and default_meta.identities[1] == [CombatUnit.Kind.ARCHER, true],
		"StageMeta.from_stage가 기본 파티 구성을 기록")

	# 비기본 파티 구성([WARRIOR, WARRIOR], [ARCHER, WARRIOR])으로 battle.tscn 동적 스폰·저장·복원 검증
	var scene: PackedScene = load("res://scenes/combat/battle.tscn") as PackedScene
	for party_kinds: Array[CombatUnit.Kind] in [
		[CombatUnit.Kind.WARRIOR, CombatUnit.Kind.WARRIOR] as Array[CombatUnit.Kind],
		[CombatUnit.Kind.ARCHER, CombatUnit.Kind.WARRIOR] as Array[CombatUnit.Kind],
	]:
		var battle: Node2D = scene.instantiate() as Node2D
		battle.set("party_kinds", party_kinds)
		root.add_child(battle)
		battle.set_process(false)
		battle.call("start_battle")
		await process_frame
		var party: Array[CombatUnit] = battle.get("party")
		var units_node: Node = battle.get_node("Units")
		var hud: CombatTurnHud = battle.get_node("UI/TurnHud") as CombatTurnHud
		var portraits: Dictionary = hud.get("_portraits")
		_check(party.size() == party_kinds.size()
			and party[0].kind == party_kinds[0] and party[1].kind == party_kinds[1]
			and party[0].is_ally and party[1].is_ally
			and party[0].get_parent() == units_node and party[1].get_parent() == units_node
			and party[0].cell == stage.ally_cells[0] and party[1].cell == stage.ally_cells[1],
			"battle이 party_kinds=%s 대로 아군을 $Units 아래에 동적 생성" % [party_kinds])
		_check((portraits[party[0]] as Button).text.is_empty()
			and (portraits[party[0]] as Button).accessibility_name == party[0].get_display_name()
			and (portraits[party[1]] as Button).text.is_empty()
			and (portraits[party[1]] as Button).accessibility_name == party[1].get_display_name(),
			"동적 생성 파티의 초상 접근성 이름이 각 직업과 일치")
		var state: Dictionary = battle.call("combat_state")
		_check(battle.call("restore_combat", state),
			"비기본 party_kinds=%s 전투 상태를 자신의 StageMeta로 복원" % [party_kinds])
		var mismatch_meta: CombatSnapshot.StageMeta = CombatSnapshot.StageMeta.from_stage(stage, default_kinds)
		_check(not CombatSnapshot.is_valid_combat(
			state, 9, func(_idx: int) -> CombatSnapshot.StageMeta: return mismatch_meta, battle.get("loot")),
			"다른 party_kinds의 StageMeta로는 저장을 거부")
		(battle.get("sounds") as CombatSounds).stop_all()
		battle.queue_free()
		await process_frame
